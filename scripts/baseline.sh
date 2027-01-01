#!/usr/bin/env bash
# baseline.sh — mały, celowany punkt odniesienia per przypadek.
#
# PO CO: odpowiedź na pytanie „co się zmieniło od ostatniej wizyty" w kilka sekund,
# zamiast archeologii po mtime. Postulat postmortemu 2026-07-19 (pkt 2.2) — ale w formie,
# która mieści się w kontekście: zapisujemy HASHE i krótkie wypisy, nie zawartość.
#
# To NIE jest manifest systemowy (manifest-1-system.sh…manifest-4-extras.sh). Manifest zrzuca całą maszynę do
# setek kilobajtów i służy do inwentaryzacji/reinstalacji. Baseline pilnuje kilkunastu
# rzeczy istotnych dla JEDNEGO przypadku i nadaje się do czytania.
#
# UŻYCIE:
#   bash baseline.sh <case>              # zrzut nowego baseline'u (koniec sesji)
#   bash baseline.sh <case> --diff       # co się zmieniło od ostatniego zrzutu
#   bash baseline.sh <case> --diff --quiet   # tylko zmiany, bez nagłówków (dla stan-sesji.sh)
#   bash baseline.sh <case> --edit       # pokaż, co jest obserwowane (plik obserwacji)
#
# CO JEST OBSERWOWANE: lista w CASES/<case>/files/baseline/obserwuj.txt — jedna pozycja
# na linię, tworzona przy pierwszym uruchomieniu i uzupełniana ręcznie w miarę poznawania
# przypadku. Składnia linii:
#   plik    <ścieżka>                  → md5 pliku
#   katalog <ścieżka>                  → liczba plików + md5 listy nazw
#   rejestr <ścieżka-user.reg> <sekcja>→ md5 sekcji rejestru Wine
#   komenda <opis> :: <komenda>        → md5 wyjścia komendy (np. lista wersji, opcje startowe)

set -uo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CASE="${1:-}"
MODE="${2:-snapshot}"
QUIET=0
[[ "${3:-}" == "--quiet" || "${2:-}" == "--quiet" ]] && QUIET=1

if [[ -z "$CASE" ]]; then
    echo "Użycie: baseline.sh <case> [--diff|--edit] [--quiet]" >&2
    echo "Dostępne przypadki: $(ls -1 "$SKILL_DIR/CASES" 2>/dev/null | tr '\n' ' ')" >&2
    exit 2
fi

CASE_DIR="$SKILL_DIR/CASES/$CASE"
[[ -d "$CASE_DIR" ]] || { echo "Brak przypadku: $CASE_DIR" >&2; exit 1; }
BL_DIR="$CASE_DIR/files/baseline"
OBS="$BL_DIR/obserwuj.txt"
CUR="$BL_DIR/stan-$(date +%Y%m%d-%H%M%S).txt"

if [[ "$MODE" == "--diff" && ! -f "$OBS" ]]; then
    [[ "$QUIET" -eq 0 ]] && echo "Brak baseline'u dla „$CASE” — najpierw: bash baseline.sh $CASE"
    exit 0      # --diff niczego nie zakłada
fi
mkdir -p "$BL_DIR"

# ── Plik obserwacji: szkielet przy pierwszym uruchomieniu ────────────────────
if [[ ! -f "$OBS" ]]; then
    cat > "$OBS" <<EOF
# Co obserwować w przypadku „$CASE" — jedna pozycja na linię.
# Uzupełniać w miarę poznawania przypadku: każdy plik, który raz okazał się istotny,
# powinien tu trafić. Puste linie i linie z # są ignorowane.
#
# plik    <ścieżka>
# katalog <ścieżka>
# rejestr <ścieżka-do-user.reg> <NazwaSekcji>
# komenda <opis> :: <komenda>
#
# Przykłady (odkomentować/dopasować):
# plik    \$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam/steamapps/compatdata/22300/pfx/user.reg
# rejestr \$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam/steamapps/compatdata/22300/pfx/user.reg Software\\\\Wine\\\\DllOverrides
# komenda wersje-proton :: ls -1 \$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam/compatibilitytools.d
EOF
    [[ "$QUIET" -eq 0 ]] && echo "Utworzono szkielet obserwacji: $OBS"
    [[ "$QUIET" -eq 0 ]] && echo "Uzupełnij go pozycjami istotnymi dla tego przypadku, potem uruchom ponownie."
    [[ "$MODE" == "--edit" ]] && cat "$OBS"
    exit 0
fi

[[ "$MODE" == "--edit" ]] && { cat "$OBS"; exit 0; }

# ── Zbieranie stanu ──────────────────────────────────────────────────────────
# Rozwija ~ i $HOME BEZ eval: ścieżki prefiksów zawierają nawiasy („Program Files (x86)"),
# na których eval się wywracał, a pozycja była raportowana jako BRAK.
sciezka() {
    local p="$1"
    p="${p/#\~/$HOME}"; p="${p//\$\{HOME\}/$HOME}"; p="${p//\$HOME/$HOME}"
    printf '%s' "$p"
}
zbierz() {
    while IFS= read -r line; do
        # Komentarzem jest TYLKO linia zaczynająca się od # — nie wolno obcinać w środku,
        # bo komendy zawierają # we wzorcach grepa (błąd wykryty 2026-08-07: cicho ucinał
        # `grep '^[^#]*FSR'` i zapisywał pusty wynik jako poprawny stan).
        line="$(echo "$line" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
        [[ -z "$line" || "${line:0:1}" == "#" ]] && continue
        typ="$(echo "$line" | awk '{print $1}')"
        case "$typ" in
            plik)
                p="$(sciezka "$(sed -E 's/^[a-z]+[[:space:]]+//' <<< "$line")")"
                if [[ -f "$p" ]]; then
                    echo "plik $p $(md5sum "$p" 2>/dev/null | cut -c1-12) $(stat -c%s "$p")B"
                else
                    echo "plik $p BRAK"
                fi ;;
            katalog)
                p="$(sciezka "$(sed -E 's/^[a-z]+[[:space:]]+//' <<< "$line")")"
                if [[ -d "$p" ]]; then
                    # UWAGA: liczymy też dowiązania. Menedżery modów (Amethyst) wdrażają
                    # zawartość symlinkami — samo `-type f` pokazywało „0 plików" w katalogu
                    # pełnym wtyczek (błąd wykryty 2026-08-07).
                    n=$(find "$p" \( -type f -o -type l \) 2>/dev/null | wc -l)
                    nl=$(find "$p" -type l 2>/dev/null | wc -l)
                    h=$(find "$p" -printf '%P\n' 2>/dev/null | LC_ALL=C sort | md5sum | cut -c1-12)
                    echo "katalog $p ${n}poz(${nl}link) $h"
                else
                    echo "katalog $p BRAK"
                fi ;;
            rejestr)
                # ścieżka kończy się na .reg, reszta to sekcja — obie mogą zawierać spacje
                reszta="$(sed -E 's/^rejestr[[:space:]]+//' <<< "$line")"
                p="$(sciezka "${reszta%%.reg *}.reg")"
                sec="$(sed -E 's/^[[:space:]]+//' <<< "${reszta#*.reg }")"
                if [[ -f "$p" ]]; then
                    # sekcję przekazujemy przez ENVIRON, bo `awk -v` interpretuje \\ jako \
                    # i wtedy [Software\\Wine\\Direct3D] nigdy się nie dopasuje
                    h=$(SEC="[$sec]" awk 'index($0,ENVIRON["SEC"])==1{f=1;next} f&&/^\[/{exit} f' "$p" 2>/dev/null | md5sum | cut -c1-12)
                    n=$(SEC="[$sec]" awk 'index($0,ENVIRON["SEC"])==1{f=1;next} f&&/^\[/{exit} f' "$p" 2>/dev/null | grep -c .)
                    if SEC="[$sec]" awk 'index($0,ENVIRON["SEC"])==1{f=1} END{exit !f}' "$p" 2>/dev/null; then
                        echo "rejestr $(basename "$p"):$sec ${n}linii $h"
                    else
                        echo "rejestr $(basename "$p"):$sec SEKCJA-BRAK"
                    fi
                else
                    echo "rejestr $p BRAK"
                fi ;;
            komenda)
                opis="$(echo "$line" | sed 's/^komenda[[:space:]]*//;s/[[:space:]]*::.*//')"
                cmd="$(echo "$line" | sed 's/.*::[[:space:]]*//')"
                out="$(timeout 10 bash -c "$cmd" 2>/dev/null)"
                if [[ -z "$out" ]]; then
                    # puste wyjście = komenda nie zadziałała albo nic nie znalazła.
                    # Zapisujemy to JAWNIE — inaczej zepsuta obserwacja wiecznie raportuje
                    # „bez zmian" i baseline cicho przestaje pilnować tej pozycji.
                    echo "komenda $opis PUSTE-sprawdz-obserwuj.txt"
                else
                    echo "komenda $opis $(echo "$out" | md5sum | cut -c1-12)"
                fi
                ;;
        esac
    done < "$OBS"
}

POPRZEDNI="$(ls -1 "$BL_DIR"/stan-*.txt 2>/dev/null | tail -1)"

if [[ "$MODE" == "--diff" ]]; then
    if [[ -z "$POPRZEDNI" ]]; then
        [[ "$QUIET" -eq 0 ]] && echo "Brak wcześniejszego baseline'u dla „$CASE” — najpierw: bash baseline.sh $CASE"
        exit 0
    fi
    TMP="$(mktemp)"; zbierz > "$TMP"
    if diff -q "$POPRZEDNI" "$TMP" >/dev/null 2>&1; then
        [[ "$QUIET" -eq 0 ]] && echo "„$CASE”: bez zmian od $(basename "$POPRZEDNI" | sed 's/stan-//;s/\.txt//')"
    else
        [[ "$QUIET" -eq 0 ]] && echo "„$CASE”: ZMIANY od $(basename "$POPRZEDNI" | sed 's/stan-//;s/\.txt//'):"
        diff "$POPRZEDNI" "$TMP" | grep -E '^[<>]' | sed 's/^</  było: /;s/^>/  jest: /'
    fi
    rm -f "$TMP"
    exit 0
fi

# ── Zrzut ────────────────────────────────────────────────────────────────────
zbierz > "$CUR"
n=$(grep -c . "$CUR")
if [[ "$n" -eq 0 ]]; then      # pusty zrzut raportowałby „bez zmian" na zawsze
    rm -f "$CUR"
    echo "BŁĄD: obserwuj.txt nie ma żadnej pozycji — baseline NIE powstał. Uzupełnić: ${OBS#"$SKILL_DIR/"}" >&2
    exit 1
fi
echo "Baseline „$CASE”: $n pozycji → ${CUR#"$SKILL_DIR/"}"
brak=$(grep -c 'BRAK' "$CUR" || true)
[[ "$brak" -gt 0 ]] && echo "  ⚠ $brak pozycji nie istnieje na dysku — sprawdzić obserwuj.txt"
if [[ -n "$POPRZEDNI" ]] && ! diff -q "$POPRZEDNI" "$CUR" >/dev/null 2>&1; then
    echo "  Zmiany względem poprzedniego zrzutu:"
    diff "$POPRZEDNI" "$CUR" | grep -E '^[<>]' | sed 's/^</    było: /;s/^>/    jest: /'
fi
# trzymamy 10 ostatnich zrzutów
ls -1 "$BL_DIR"/stan-*.txt 2>/dev/null | head -n -10 | xargs -r rm -f
