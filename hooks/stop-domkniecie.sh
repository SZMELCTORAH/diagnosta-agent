#!/usr/bin/env bash
# stop-domkniecie.sh — hook post_agent (Vibe): kontrola domknięcia tury sesji naprawczej.
#
# PO CO: realny tryb awarii tego skilla to „naprawione, ale niezapisane" — wiedza ginie
# między sesjami, a następna zaczyna od archeologii (postmortem 2026-07-19, pkt 2.1 i 2.3).
# Ten hook sprawdza trzy rzeczy na końcu tury i przypomina o brakach.
#
# BRAMKA: bez .sesja-aktywna nie robi nic.
# NIE blokuje sesji — przy brakach zwraca decision=deny z opisem, co daje modelowi dodatkową
# turę (retry) na domknięcie; po wyczerpaniu budżetu retry odpowiedź jest akceptowana.

set -uo pipefail
SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FLAGA="$SKILL_DIR/.sesja-aktywna"

cat >/dev/null   # wejście hooka nas nie interesuje
[[ -f "$FLAGA" ]] || exit 0

CASE="$(grep -m1 '^case=' "$FLAGA" 2>/dev/null | cut -d= -f2-)"
[[ -z "$CASE" || ! -d "$SKILL_DIR/CASES/$CASE" ]] && exit 0
CASE_DIR="$SKILL_DIR/CASES/$CASE"
BRAKI=""

# 1. Czy status.md jest młodszy niż ostatnia zmiana w systemie?
OST_ZMIANA="$(grep -m1 '^ostatnia_zmiana_ts=' "$FLAGA" 2>/dev/null | cut -d= -f2)"
if [[ -n "${OST_ZMIANA:-}" ]]; then
    ST_TS=$(stat -c %Y "$CASE_DIR/status.md" 2>/dev/null || echo 0)
    (( ST_TS < OST_ZMIANA )) && BRAKI="$BRAKI\n- status.md NIE był aktualizowany po ostatniej zmianie w systemie. Dopisać: data, co zmieniono, dowód, co dalej."
fi

# 2. Czy baseline został odświeżony? (dryf między sesjami — postmortem 2.2)
if compgen -G "$CASE_DIR/files/baseline/stan-*.txt" >/dev/null; then
    NAJ=$(ls -1t "$CASE_DIR/files/baseline"/stan-*.txt 2>/dev/null | head -1)
    if [[ -n "$NAJ" ]]; then
        WIEK=$(( ($(date +%s) - $(stat -c %Y "$NAJ")) / 3600 ))
        (( WIEK > 12 )) && BRAKI="$BRAKI\n- Baseline przypadku ma $WIEK h. Odświeżyć: bash scripts/baseline.sh $CASE — inaczej następna sesja nie wykryje dryfu."
    fi
else
    BRAKI="$BRAKI\n- Przypadek nie ma baseline'u. Założyć: bash scripts/baseline.sh $CASE."
fi

# 2b. status.yaml (maszynowy stan) — świeżość jak status.md
if [[ -n "${OST_ZMIANA:-}" && -f "$CASE_DIR/status.yaml" ]]; then
    Y_TS=$(stat -c %Y "$CASE_DIR/status.yaml" 2>/dev/null || echo 0)
    (( Y_TS < OST_ZMIANA )) && BRAKI="$BRAKI\n- status.yaml nieaktualny — zapisać stan: bash scripts/status.sh set $CASE stan=\"…\" nastepny=\"…\""
fi

# 3. Czy wskazano kartę pierwszej pomocy? (awarie rodzą się MIĘDZY sesjami)
grep -q '^wskazano_pierwsza_pomoc=1' "$FLAGA" 2>/dev/null || \
    BRAKI="$BRAKI\n- Nie wskazano użytkownikowi karty pierwszej pomocy (references/pierwsza-pomoc.md): czego nie robić samemu do następnej sesji."

[[ -z "$BRAKI" ]] && exit 0

python3 -c '
import json,sys
print(json.dumps({"decision":"deny","reason":
"[DIAGNOSTA — kontrola domknięcia tury] Zostały braki:"+sys.argv[1]+
"\n\nTo nie blokuje sesji — to prośba o domknięcie braków w dodatkowej turze. Każdy z nich "
"oznacza wiedzę, która zginie między sesjami. Domknąć albo jawnie powiedzieć użytkownikowi, "
"co zostaje otwarte."}, ensure_ascii=False))' "$(printf '%b' "$BRAKI")"
exit 0
