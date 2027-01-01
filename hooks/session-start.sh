#!/usr/bin/env bash
# session-start.sh — hook session_start (Vibe): deklaruje tryby bezpieczeństwa i stan pracy.
#
# PO CO: deklaracja trybów na starcie sesji była obowiązkiem modelu, czyli bezpiecznikiem
# honorowym — a właśnie ta deklaracja jest najtańszym sposobem, w jaki użytkownik zauważa
# cichą zmianę przełączników. Hook robi to niezależnie od tego, czy model pamięta.
#
# BRAMKA: milczy wszędzie tam, gdzie diagnosta nie jest w użyciu — odpala się tylko, gdy
# sesja startuje w katalogu skilla albo gdy istnieje plik .sesja-aktywna (trwa naprawa).
#
# Wyjście: additional_context (niewidoczny dla użytkownika, trafia do modelu przed pierwszą
# odpowiedzią) + system_message (jedna linia w rozmowie, widoczna).

set -uo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
FLAGA="$SKILL_DIR/.sesja-aktywna"
WEJSCIE="$(cat)"

CWD="$(printf '%s' "$WEJSCIE" | python3 -c '
import json, sys
try: print(json.load(sys.stdin).get("cwd") or "")
except Exception: print("")' 2>/dev/null)"

W_KATALOGU=0
# /home i /var/home to to samo miejsce, a Vibe podaje ścieżkę fizyczną — porównujemy rozwinięte
CWD="$(realpath -m "${CWD:-/}")"
case "$CWD/" in "$SKILL_DIR"/*) W_KATALOGU=1 ;; esac
[[ "$W_KATALOGU" == "1" || -f "$FLAGA" ]] || exit 0

TRYBY="$(bash "$SKILL_DIR/scripts/tryby.sh" 2>/dev/null || echo 'SECURE=? STRICT-SECURE=? NO-NET=?')"
OSTRZEZENIA=""

PROBLEM="$(bash "$SKILL_DIR/scripts/tryby.sh" 2>&1 >/dev/null)"
[[ -z "$PROBLEM" ]] || OSTRZEZENIA+="\n- $PROBLEM"

if [[ -f "$FLAGA" ]]; then
    CASE="$(grep -m1 '^case=' "$FLAGA" | cut -d= -f2-)"
    TRYB="$(grep -m1 '^tryb=' "$FLAGA" | cut -d= -f2-)"
    START="$(grep -m1 '^started_ts=' "$FLAGA" | cut -d= -f2-)"
    WIEK=$(( ( $(date +%s) - ${START:-$(date +%s)} ) / 3600 ))
    (( WIEK > 24 )) && OSTRZEZENIA+="\n- Plik .sesja-aktywna ma ${WIEK} h — może być pozostałością po przerwanej sesji. Sprawdzić i ewentualnie usunąć."
    STAN_CASE="aktywna naprawa: $CASE (tryb: ${TRYB:-?})"
else
    STAN_CASE="brak aktywnej naprawy (brak .sesja-aktywna)"
fi

OTWARTE="$(bash "$SKILL_DIR/scripts/list_cases.sh" 2>/dev/null | grep -c '^== .*\(🟡\|🔴\)')"

python3 - "$TRYBY" "$STAN_CASE" "$OTWARTE" "$(printf '%b' "$OSTRZEZENIA")" <<'PY'
import json, sys
tryby, stan, otwarte, ostrzezenia = sys.argv[1:5]
tekst = (
    "[DIAGNOSTA — start sesji]\n"
    f"Tryby bezpieczeństwa (z pliku TRYBY): {tryby}\n"
    f"Stan: {stan}. Przypadki otwarte: {otwarte}.\n"
    "Obowiązki startowe: (1) potwierdź tryby w pierwszym meldunku, (2) zadeklaruj tryb pracy, "
    "zanim wykonasz pierwszą komendę modyfikującą, (3) jeśli startujesz naprawę — "
    "`bash scripts/rozpocznij-sesje.sh <case> <tryb>`, potem `bash scripts/stan-sesji.sh`."
)
if ostrzezenia.strip():
    tekst += "\n\nWYMAGA UWAGI:" + ostrzezenia
print(json.dumps({
    "hook_specific_output": {"additional_context": tekst},
    "system_message": f"diagnosta: {tryby} | {stan}",
}, ensure_ascii=False))
PY
