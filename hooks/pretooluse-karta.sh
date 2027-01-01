#!/usr/bin/env bash
# pretooluse-karta.sh — hook post_tool na bash/process_start (Vibe): OSTRZEGA, nie blokuje.
#
# W Vibe ostrzeżenie dla modelu da się dokleić dopiero PO wykonaniu narzędzia
# (additional_context jest wspierane na post_tool, nie na pre_tool) — stąd typ post_tool.
#
# PO CO: postmortem 2026-07-19, pkt 3.3 — „liczniki twarde, liczone w artefaktach:
# zmiany bez podstawy = 0 (nie »mało«)". Dziś nikt tego nie liczy. Ten hook liczy.
# Świadomie NIE blokuje: ten sam postmortem ostrzegał, że twarda blokada „bywa upierdliwa
# przy quick fixach". Ostrzeżenie daje audyt bez tarcia.
#
# BRAMKA: bez .sesja-aktywna nie robi nic.
# Kartę zmiany model zapisuje do .sesja-aktywna jako `karta_zmiany_ts=<epoch>` — świeża
# to taka sprzed mniej niż 10 minut.

set -uo pipefail
SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
FLAGA="$SKILL_DIR/.sesja-aktywna"

WEJSCIE="$(cat)"
[[ -f "$FLAGA" ]] || exit 0

# Pomijamy wywołania z subagentów (parent_session_id != null) — licznik jest wspólny dla sesji.
PARENT="$(printf '%s' "$WEJSCIE" | python3 -c 'import json,sys
try: print(json.load(sys.stdin).get("parent_session_id") or "")
except Exception: print("")' 2>/dev/null)"
[[ -n "$PARENT" ]] && exit 0

# Rozbiór komendy (co zmienia system, a co tylko czyta): hooks/komendy.py
RODZAJ="$(printf '%s' "$WEJSCIE" | python3 "$SKILL_DIR/hooks/komendy.py" karta "$SKILL_DIR" 2>/dev/null)"
[[ -z "$RODZAJ" ]] && exit 0
CZERWONA=""
[[ "$RODZAJ" == czerwona ]] && CZERWONA="To akcja z CZERWONEJ LISTY: wymagała indywidualnej zgody tuż przed wykonaniem. Jeśli jej nie było — powiedz o tym użytkownikowi teraz. "

TERAZ=$(date +%s)
KARTA=$(grep -m1 '^karta_zmiany_ts=' "$FLAGA" 2>/dev/null | cut -d= -f2)
WIEK=$(( TERAZ - ${KARTA:-0} ))

if [[ -z "${KARTA:-}" || "$WIEK" -gt 600 || -n "$CZERWONA" ]]; then
    BRAK_KARTY=0; [[ -z "${KARTA:-}" || "$WIEK" -gt 600 ]] && BRAK_KARTY=1
    # zwiększ licznik zmian bez podstawy
    N=$(grep -m1 '^zmiany_bez_podstawy=' "$FLAGA" 2>/dev/null | cut -d= -f2); N=${N:-0}
    N=$((N+BRAK_KARTY))
    if grep -q '^zmiany_bez_podstawy=' "$FLAGA" 2>/dev/null; then
        sed -i "s/^zmiany_bez_podstawy=.*/zmiany_bez_podstawy=$N/" "$FLAGA"
    else
        echo "zmiany_bez_podstawy=$N" >> "$FLAGA"
    fi
    python3 -c '
import json,sys
n=sys.argv[1]; cz=sys.argv[2]; brak=sys.argv[3]=="1"
if not brak:
    print(json.dumps({"hook_specific_output":{"additional_context":"[DIAGNOSTA] "+cz}}, ensure_ascii=False)); sys.exit()
print(json.dumps({"hook_specific_output":{"additional_context":
"[DIAGNOSTA — bezpiecznik karty zmiany] "+cz+"Ta komenda modyfikowała system POZA katalogiem skilla, "
"a w tej sesji nie odnotowano świeżej karty zmiany (ostatnie 10 minut). "
"Licznik zmian bez podstawy: "+n+" — wg multiproblem.md MUSI wynosić 0. "
"Odnotuj kartę zmiany retrospektywnie (cztery pola: ZMIANA / PODSTAWA (risercz-URL, pułapka #N, "
"diff vs backup, decyzja użytkownika) / OCZEKIWANY WYNIK / WERYFIKACJA+COFNIĘCIE) i wpisz "
"karta_zmiany_ts w pliku sesji. Komenda NIE została zablokowana — to ostrzeżenie."}}, ensure_ascii=False))' "$N" "$CZERWONA" "$BRAK_KARTY"
fi
exit 0
