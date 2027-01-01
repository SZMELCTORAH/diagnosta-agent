#!/usr/bin/env bash
# szablon-fix.sh — szkielet skryptu naprawczego diagnosty.
#
# PO CO: skrypt z wbudowanym backupem, weryfikacją i cofnięciem liczy się jako JEDNA zmiana
# (jedna karta zmiany) i jest jedynym artefaktem naprawy, który przeżywa sesję.
#
# UŻYCIE:
#   bash napraw-cos.sh              # dry-run (DOMYŚLNIE — nic nie zmienia, tylko pokazuje)
#   bash napraw-cos.sh --apply      # wykonanie; błąd lub nieudana weryfikacja = samoczynne cofnięcie
#   bash napraw-cos.sh --check      # tylko weryfikacja (kod 0 = stan docelowy)
#   bash napraw-cos.sh --undo       # cofnięcie ostatniego niecofniętego --apply TEGO skryptu
#
# KODY WYJŚCIA: 0 = udało się; 1 = nie udało się (także gdy zmiany zostały poprawnie cofnięte).
#
# KONWENCJA: kopiować do CASES/<nazwa>/files/ jako `napraw-<co>.sh` i zostawić na stałe.
# Wypełnić trzy miejsca: TARGETS, sprawdz_stan, napraw.

set -euo pipefail

# ── Konfiguracja przypadku ────────────────────────────────────────────────────
CASE_NAME="PRZYKŁAD"                                  # nazwa case'a (katalog w CASES/)

# WSZYSTKO, co skrypt zmienia ALBO tworzy: pliki, katalogi, dowiązania. Ścieżki absolutne.
# Pozycja, której przed naprawą nie było, przy cofaniu znika. Czego tu nie ma, tego --undo nie cofnie.
TARGETS=(
    "$HOME/.config/przyklad/config.ini"
)

# Kod 0 = stan docelowy osiągnięty. To jest DOWÓD naprawy — podmienić na realną weryfikację.
sprawdz_stan() {
    # grep -q '^csmt=3$' "$HOME/.config/przyklad/config.ini"
    return 1
}

# Kroki naprawy; run "opis" komenda… dopisuje krok do logu. Dry-run tej funkcji NIE wywołuje.
napraw() {
    run "ustawiam csmt=3 w config.ini" \
        sed -i 's/^csmt=.*/csmt=3/' "$HOME/.config/przyklad/config.ini"
}

# ── Szkielet (bez zmian) ──────────────────────────────────────────────────────
JA="$(basename "${BASH_SOURCE[0]}" .sh)"
CASE_DIR="${CASE_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
TS="$(date +%Y%m%d-%H%M%S-%N)"
BACKUP_DIR="$CASE_DIR/backup-$JA-$TS"                 # nazwa skryptu w środku: nie cofamy cudzych zmian
LOG=""
MODE="${1:---dry-run}"
case "$MODE" in
    --apply|--check|--undo|--dry-run) MODE="${MODE#--}" ;;
    *) echo "Nieznana opcja: $1" >&2; exit 2 ;;
esac
[[ "$MODE" == apply || "$MODE" == undo ]] && LOG="$CASE_DIR/$JA-$TS.log"

log()  { printf '%s\n' "$*" >&2; [[ -z "$LOG" ]] || printf '%s\n' "$*" >> "$LOG"; }
run() { log "[WYKONUJĘ] $1"; shift; "$@"; }   # run <opis> <komenda...>
istnieje() { [[ -e "$1" || -L "$1" ]]; }

# Pozycje do backupu: dowiązanie zapisujemy razem z plikiem, na który wskazuje.
pozycje() {
    local t
    for t in "${TARGETS[@]}"; do
        [[ "$t" == /* ]] || { log "BŁĄD: ścieżka nie jest absolutna: $t"; return 1; }
        printf '%s\0' "$t"
        if [[ -L "$t" ]]; then printf '%s\0' "$(readlink -m "$t")"; fi
    done
}

zrob_backup() {
    local f lista; lista="$(mktemp)"
    pozycje > "$lista"
    mkdir -p "$BACKUP_DIR/pliki"
    while IFS= read -r -d '' f; do
        if istnieje "$f"; then
            mkdir -p "$BACKUP_DIR/pliki$(dirname "$f")"      # pełna ścieżka: te same nazwy się nie mieszają
            cp -a "$f" "$BACKUP_DIR/pliki$f"
            printf 'byl\t%s\0' "$f" >> "$BACKUP_DIR/spis"
            log "  backup: $f"
        else
            printf 'brak\t%s\0' "$f" >> "$BACKUP_DIR/spis"
            log "  backup: $f — nie istnieje (przy cofaniu zniknie)"
        fi
    done < "$lista"
    rm -f "$lista"
}

# cofnij <katalog-backupu> — bieżące wersje odkłada na bok, niczego nie kasuje.
cofnij() {
    local b="$1" wpis stan f n=0 zle=0 bok
    [[ -s "$b/spis" ]] || { log "BŁĄD: backup bez spisu: $b"; return 1; }
    bok="$b/sprzed-cofniecia-$(date +%s%N)"
    while IFS= read -r -d '' wpis; do
        stan="${wpis%%$'\t'*}"; f="${wpis#*$'\t'}"
        if istnieje "$f"; then
            mkdir -p "$bok$(dirname "$f")" && mv "$f" "$bok$f" || { log "  NIE COFNIĘTO: $f"; zle=1; continue; }
        fi
        if [[ "$stan" == byl ]]; then
            if mkdir -p "$(dirname "$f")" && cp -a "$b/pliki$f" "$f" && diff -r --no-dereference "$b/pliki$f" "$f" >/dev/null; then
                log "  przywrócono: $f"
            else log "  NIE COFNIĘTO: $f"; zle=1; continue; fi
        else log "  usunięto utworzone: $f"; fi
        n=$((n+1))
    done < "$b/spis"
    [[ "$zle" -eq 0 ]] || { log "COFNIĘCIE NIEPEŁNE — ręcznie z: $b"; return 1; }
    touch "$b/COFNIETE"
    log "COFNIĘTE i sprawdzone: $n pozycji."
}

W_TOKU=0
na_wyjsciu() {
    local kod=$?
    [[ "$W_TOKU" -eq 1 ]] || exit "$kod"
    set +e; W_TOKU=0
    log "PRZERWANE w trakcie naprawy (kod $kod) — cofam."
    cofnij "$BACKUP_DIR"
    exit 1
}

log "=== $JA: $CASE_NAME | tryb: $MODE | $(date '+%Y-%m-%d %H:%M:%S') ==="
case "$MODE" in
    check)
        if sprawdz_stan; then log "STAN DOCELOWY: tak"; exit 0; else log "STAN DOCELOWY: nie"; exit 1; fi ;;
    undo)
        ostatni=""
        for b in "$CASE_DIR/backup-$JA-"[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-*/; do
            [[ -d "$b" && ! -e "$b/COFNIETE" ]] && ostatni="${b%/}"
        done
        [[ -n "$ostatni" ]] || { log "Nie ma czego cofać: brak niecofniętego backupu skryptu $JA."; exit 1; }
        log "cofam z: $ostatni"
        if cofnij "$ostatni"; then exit 0; else exit 1; fi ;;
esac

if sprawdz_stan; then log "Stan jest już docelowy — nie robię nic."; exit 0; fi
if [[ "$MODE" == dry-run ]]; then
    printf '[DRY-RUN] backup: %s\n' "${TARGETS[@]}" >&2
    # Wypisujemy treść kroków zamiast je wołać: krok bez run() wykonałby się naprawdę.
    log "[DRY-RUN] kroki:"; declare -f napraw | sed '1,2d;$d' >&2
    log "(dry-run — nic nie zmieniono. Wykonanie: --apply)"
    exit 0
fi

zrob_backup
trap na_wyjsciu EXIT
trap 'exit 130' INT; trap 'exit 143' TERM HUP
W_TOKU=1
napraw
if sprawdz_stan; then
    W_TOKU=0
    log "WYNIK: naprawa potwierdzona (sprawdz_stan = 0). Cofnięcie: bash $JA.sh --undo"
    exit 0
fi
log "WYNIK: NIEPOWODZENIE — weryfikacja nie przeszła."
exit 1
