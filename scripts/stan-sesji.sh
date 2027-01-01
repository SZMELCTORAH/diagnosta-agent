#!/usr/bin/env bash
# stan-sesji.sh — sonda otwarcia sesji diagnosty.
#
# PO CO: jedna komenda zamiast rytuału odczytów kosztującego ~25 tys. tokenów.
# Automatyzuje szczeble KROKU 0, które da się sprawdzić bez pytania użytkownika,
# i pokazuje stan przypadków. Wyjście ma się zmieścić w kilkudziesięciu liniach —
# to jest sonda, nie manifest.
#
# UŻYCIE:
#   bash stan-sesji.sh            # pełna sonda
#   bash stan-sesji.sh <case>     # dodatkowo: dryf baseline dla wskazanego przypadku
#
# BEZ sudo, bez sieci, bez zmian w systemie. Cel: poniżej 3 sekund.

set -uo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CASES_DIR="$SKILL_DIR/CASES"
CASE_ARG="${1:-}"
WARN=()
# shellcheck source=lib-status.sh
source "$SKILL_DIR/scripts/lib-status.sh"
# shellcheck source=common.sh
source "$SKILL_DIR/scripts/common.sh"

# krótki timeout dla komend, które potrafią wisieć na demonie
t() { timeout 4 "$@" 2>/dev/null; }

echo "=== DIAGNOSTA — sonda otwarcia | $(date '+%Y-%m-%d %H:%M') ==="
echo "Tryby bezpieczeństwa: $(bash "$SKILL_DIR/scripts/tryby.sh" 2>/dev/null || echo '?')"
if bash "$SKILL_DIR/scripts/tryby.sh" --strict >/dev/null 2>&1; then
    echo "⚠ STRICT-SECURE=ON: w tym trybie sonda NIE powinna być uruchamiana (zero komend na maszynie)."
    echo "  Przerwij i podaj użytkownikowi komendy do samodzielnego wykonania — references/tryby-bezpieczenstwa.md"
    exit 0
fi

# Szablon obserwacji dla aktywnego przypadku. To jeszcze NIE baseline: listę musi uzupełnić model.
if [[ -f "$SKILL_DIR/.sesja-aktywna" ]]; then
    AKTYWNY="$(grep -m1 '^case=' "$SKILL_DIR/.sesja-aktywna" 2>/dev/null | cut -d= -f2-)"
    if [[ -n "$AKTYWNY" && -d "$CASES_DIR/$AKTYWNY" && ! -f "$CASES_DIR/$AKTYWNY/files/baseline/obserwuj.txt" ]]; then
        bash "$SKILL_DIR/scripts/baseline.sh" "$AKTYWNY" >/dev/null 2>&1 \
            && echo "Baseline: utworzono PUSTY szablon dla $AKTYWNY — uzupełnić files/baseline/obserwuj.txt i uruchomić baseline.sh."
    fi
fi

# Czy „twarde fakty" opisują tę maszynę? (2026-12-31: opisywały inny laptop)
model="$(cat /sys/class/dmi/id/product_name 2>/dev/null)"
opisany="$(grep -m1 -oP '^<!-- maszyna: \K.*(?= -->)' "$SKILL_DIR/references/system-environment.md" 2>/dev/null)"
if [[ -n "$model" && "$model" != "$opisany" ]]; then
    WARN+=("references/system-environment.md opisuje maszynę „${opisany:-nieoznaczoną}”, a ta to „$model” — nie ufać faktom o sprzęcie i dyskach.")
fi

# ── Przypadki ────────────────────────────────────────────────────────────────
echo
echo "## Przypadki"
otwarte=0
if [[ -d "$CASES_DIR" ]]; then
    for dir in "$CASES_DIR"/*/; do
        [[ -d "$dir" ]] || continue
        name="$(basename "$dir")"
        st="$dir/status.md"
        if [[ ! -f "$st" ]]; then
            printf '  %-16s BRAK status.md\n' "$name"; continue
        fi
        IFS="$RS_STATUS" read -r stan zrodlo nastepny opis < <(status_przypadku "$dir")
        # tylko pierwsze zdanie — stany bywają akapitami
        krotki="$(printf '%s' "$stan" | cut -c1-70)"
        [[ "${#stan}" -gt 70 ]] && krotki="$krotki…"
        [[ "$zrodlo" == "brak" ]] && krotki="$krotki (bez konwencji: normalize-cases.sh)"
        mod="$(date -r "$st" '+%m-%d' 2>/dev/null)"
        printf '  %-18s %s  [%s, ost. zapis %s]\n' "$name" "${krotki:-?}" "$zrodlo" "$mod"
        [[ "$stan" == *"🟡"* || "$stan" == *"🔴"* ]] && otwarte=$((otwarte+1))
    done
fi
echo "  → otwartych: $otwarte    (szczegóły: bash scripts/list_cases.sh)"

# ── KROK 0: szczeble sprawdzalne automatycznie ───────────────────────────────
echo
echo "## KROK 0 — szczeble automatyczne"

# [2] restart po aktualizacji: deployment stojący na liście PRZED uruchomionym czeka na restart.
# Tylko --json: zwykły `rpm-ostree status` nie wypisuje pola Staged, a data przy Version to data
# zbudowania obrazu, zawsze wcześniejsza niż boot — oba dawne testy nie mogły zadziałać.
boot="$(uptime -s 2>/dev/null)"
czeka="$(timeout 10 rpm-ostree status --json 2>/dev/null | python3 -c '
import json, sys
try: d = json.load(sys.stdin)["deployments"]
except Exception: print("?"); sys.exit()
i = next((n for n, x in enumerate(d) if x.get("booted")), 0)
print(d[0].get("version") or "nowy" if i > 0 else "")' 2>/dev/null)"
case "$czeka" in
    "")  echo "  [2] restart:      boot $boot, żaden deployment nie czeka — OK" ;;
    "?") echo "  [2] restart:      boot $boot (rpm-ostree niedostępny — nie ustalono)" ;;
    *)   echo "  [2] restart:      ⚠ deployment $czeka CZEKA na restart (boot $boot)"
         WARN+=("Aktualizacja ostree ($czeka) nie weszła w życie — brak restartu. To szczebel 2 drabiny.") ;;
esac

# [3] jak dawno flatpak był aktualizowany (bez sieci — po mtime repo)
for repo in "$HOME/.local/share/flatpak/repo" /var/lib/flatpak/repo; do
    if [[ -d "$repo" ]]; then
        dni=$(( ( $(date +%s) - $(stat -c %Y "$repo" 2>/dev/null || echo 0) ) / 86400 ))
        skad=$([[ "$repo" == /var/* ]] && echo system || echo user)
        if (( dni > 14 )); then
            echo "  [3] flatpak/$skad:  ostatnia zmiana repo $dni dni temu  ⚠"
            WARN+=("Flatpak ($skad) nie ruszany od $dni dni — rozważyć 'flatpak update' (szczebel 3).")
        else
            echo "  [3] flatpak/$skad:  ostatnia zmiana repo $dni dni temu"
        fi
    fi
done

# [5] zasoby — TYLKO zapisywalne, realne systemy plików.
# Na Fedora Atomic `/` to composefs (55 MB, read-only) i ZAWSZE pokazuje 100% —
# liczenie go dawało fałszywy alarm (2026-08-07).
linia=""
seen=""
while read -r src tgt fstyp opts; do
    case "$fstyp" in composefs|overlay|squashfs|tmpfs|devtmpfs|ramfs) continue ;; esac
    [[ ",$opts," == *",ro,"* ]] && continue
    src="${src%%\[*}"                            # btrfs: /dev/x[/subwolumin] → /dev/x
    [[ "$seen" == *"|$src|"* ]] && continue     # ta sama partycja pod kilkoma punktami
    seen="$seen|$src|"
    read -r pct avail < <(df -h --output=pcent,avail "$tgt" 2>/dev/null | tail -1)
    linia+="$tgt $pct ($avail wolne)  "
    availG="$(df -BG --output=avail "$tgt" 2>/dev/null | tail -1 | tr -dc '0-9')"
    if [[ "${pct%\%}" -ge 90 && "${availG:-999}" -lt 15 ]]; then
        WARN+=("Mało miejsca na $tgt ($pct, ${availG}G wolne) — brak miejsca wywala aktualizacje i gry w sposób mylący.")
    fi
    # findmnt nie przyjmuje wielu punktów montowania naraz — filtrujemy pełną listę
done < <(findmnt -rno SOURCE,TARGET,FSTYPE,OPTIONS 2>/dev/null | awk '$2=="/"||$2=="/var"||$2=="/var/home"||$2=="/home"||$2=="/sysroot"||$2 ~ "^/(var/mnt|run/media)/"')
echo "  [5] dysk:         ${linia:-(nie ustalono)}"
echo "  [5] pamięć:       $(free -h 2>/dev/null | awk '/^Mem:/{print "RAM "$2", wolne "$7}')  $(free -h 2>/dev/null | awk '/^Swap:/{print "swap "$3"/"$2}')"

# [1] osierocone procesy Wine/Proton (na HOŚCIE — patrz system-environment.md)
wine_pidy="$(pidy_wine | paste -sd, )"
wine_n="$(tr ',' '\n' <<< "$wine_pidy" | grep -c .)"
if [[ "$wine_n" -gt 0 ]]; then
    builds="$(ps -ww -o args= -p "$wine_pidy" 2>/dev/null | grep wineserver | grep -oE '(GE-)?Proton[^/ ]*|TKG[^/ ]*' | sort -u | tr '\n' ' ')"
    echo "  [1] procesy Wine: $wine_n aktywnych ${builds:+(buildy: $builds)}"
    [[ -n "$builds" && $(echo "$builds" | wc -w) -gt 1 ]] && WARN+=("Wineservery z RÓŻNYCH buildów naraz — objaw skażenia prefiksu (lekcja fallout3). Sprawdzić: bash scripts/sweep-wine.sh")
else
    echo "  [1] procesy Wine: brak"
fi

# ── Dryf vs baseline ─────────────────────────────────────────────────────────
echo
echo "## Dryf od ostatniej wizyty"
found_bl=0
for dir in "$CASES_DIR"/*/; do
    name="$(basename "$dir")"
    [[ -n "$CASE_ARG" && "$name" != "$CASE_ARG" ]] && continue
    bl="$dir/files/baseline"
    [[ -d "$bl" ]] || continue
    found_bl=1
    if ! compgen -G "$bl/stan-*.txt" >/dev/null || [[ ! -s "$(ls -1 "$bl"/stan-*.txt | tail -1)" ]]; then
        echo "  $name: ⚠ baseline PUSTY — niczego nie pilnuje (uzupełnić obserwuj.txt, potem baseline.sh $name)"
        continue
    fi
    out="$(bash "$SKILL_DIR/scripts/baseline.sh" "$name" --diff --quiet 2>/dev/null)"
    if [[ -z "$out" ]]; then
        echo "  $name: bez zmian"
    else
        echo "  $name: ZMIANY —"
        echo "$out" | sed 's/^/     /' | head -12
        WARN+=("Stan case'a $name zmienił się od ostatniej sesji — sprawdzić PRZED diagnozowaniem objawu.")
    fi
done
[[ "$found_bl" -eq 0 ]] && echo "  (brak baseline'ów — założyć: bash scripts/baseline.sh <case>)"

# ── Ostrzeżenia ──────────────────────────────────────────────────────────────
if [[ "${#WARN[@]}" -gt 0 ]]; then
    echo
    echo "## ⚠ Wymaga uwagi PRZED diagnozą"
    for w in "${WARN[@]}"; do echo "  - $w"; done
fi

echo
echo "Pozostałe szczeble KROKU 0 (0: historia, 4: integralność, 6: reset EC, 7: czysty profil,"
echo "8: konkurencja o pliki) wymagają rozmowy z użytkownikiem albo działania — patrz SKILL.md."
