#!/usr/bin/env bash
# list_cases.sh — indeks przypadków: stan, opis, następny krok, najnowszy wpis dziennika.
# Odpowiada na „na czym stanęliśmy?" jedną komendą, zamiast ręcznej listy w SKILL.md.
#
# Stan czyta z status.yaml, a gdy go brak — z markera w status.md i ostatniego wpisu
# dziennika (wspólna funkcja: scripts/lib-status.sh).
#
# Użycie: bash scripts/list_cases.sh [--tylko-otwarte]

set -uo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CASES_DIR="$SKILL_DIR/CASES"
# shellcheck source=lib-status.sh
source "$SKILL_DIR/scripts/lib-status.sh"

[[ -d "$CASES_DIR" ]] || { echo "Brak katalogu CASES: $CASES_DIR" >&2; exit 1; }

TYLKO_OTWARTE=0
[[ "${1:-}" == "--tylko-otwarte" ]] && TYLKO_OTWARTE=1
otwarte=0

for dir in "$CASES_DIR"/*/; do
    name="$(basename "$dir")"
    st="$dir/status.md"
    if [[ ! -f "$st" ]]; then
        echo "== $name — BRAK status.md (załóż: bash scripts/new_case.sh $name \"<opis>\")"
        echo ""
        continue
    fi
    IFS="$RS_STATUS" read -r stan zrodlo nastepny opis < <(status_przypadku "$dir")
    [[ "$stan" == *"🟡"* || "$stan" == *"🔴"* ]] && otwarte=$((otwarte+1))
    if [[ "$TYLKO_OTWARTE" == "1" && "$stan" != *"🟡"* && "$stan" != *"🔴"* ]]; then
        continue
    fi
    # najnowszy wpis = OSTATNI wiersz danych tabeli „Dziennik akcji"
    # (konwencja plików status.md: chronologicznie, nowe na dole — nie na górze)
    wpis="$(awk '/^## Dziennik akcji/{f=1;next} f&&/^## /{exit} f&&/^\|/{n++; if(n>2) last=$0} END{print last}' "$st")"
    [[ -z "$stan" ]] && stan="⚪ brak statusu"
    echo "== $name — $stan  [źródło: $zrodlo]"
    [[ -n "$opis" ]] && echo "   Opis: $opis"
    [[ -n "$nastepny" ]] && echo "   Następny krok: $nastepny"
    [[ -n "$wpis" ]] && echo "   Ostatni wpis: $wpis"
    echo ""
done

echo "→ otwartych (🟡/🔴): $otwarte    (sonda startowa: bash scripts/stan-sesji.sh)"
