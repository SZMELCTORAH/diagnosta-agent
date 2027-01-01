#!/usr/bin/env bash
# rdzen.sh — hook pre_agent (Vibe): wstrzykuje rdzeń zasad przy każdej turze użytkownika.
#
# PO CO: antywzorzec #11 (dryf z rozcieńczenia kontekstu). Pomiar 2026-08-06: średni kontekst
# 286 tys. tokenów na wywołanie — zasady wczytane w turze pierwszej stanowią pod koniec sesji
# ok. 3% materiału. Tego nie da się naprawić treścią skilla, bo problem jest w POZYCJI zasad,
# nie w ich treści. Ten hook dokłada ~600 tokenów w miejscu najświeższym, przy każdej turze.
#
# BRAMKA: bez pliku .sesja-aktywna hook nie robi NIC. Hooki w hooks.toml są globalne,
# a diagnosta to jedna z wielu ról tej maszyny — bez bramki byłby to szum wszędzie indziej.
# Plik bramki zakłada `scripts/rozpocznij-sesje.sh <case> <tryb>`.

set -uo pipefail
SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FLAGA="$SKILL_DIR/.sesja-aktywna"

[[ -f "$FLAGA" ]] || exit 0

# Stan sesji zapisuje skill (tryb, case, liczniki). Format: klucz=wartość, jedna na linię.
get() { grep -m1 "^$1=" "$FLAGA" 2>/dev/null | cut -d= -f2-; }
TRYB="$(get tryb)";        TRYB="${TRYB:-niezadeklarowany}"
CASE="$(get case)";        CASE="${CASE:-—}"
PROBY="$(get proby_w_rodzinie)"; PROBY="${PROBY:-0}"
GUI="$(get nieudane_testy_gui)"; GUI="${GUI:-0}"
BEZ="$(get tury_bez_dzialania)"; BEZ="${BEZ:-0}"
ZMIANY_BEZ_PODSTAWY="$(get zmiany_bez_podstawy)"; ZMIANY_BEZ_PODSTAWY="${ZMIANY_BEZ_PODSTAWY:-0}"
TRYBY_STAN="$(bash "$SKILL_DIR/scripts/tryby.sh" 2>/dev/null || echo 'SECURE=? STRICT-SECURE=? NO-NET=?')"

ALARMY=""
[[ "$PROBY" -ge 2 ]] && ALARMY="$ALARMY\n- Dwie nieudane próby w tej samej rodzinie przyczyn: następna MUSI być z innej rodziny, po riserczu (antywzorce #2, #9)."
[[ "$GUI"   -ge 2 ]] && ALARMY="$ALARMY\n- Dwa nieudane testy GUI: obowiązkowy STOP, synteza stanu niepewności i rewizja planu (multiproblem.md, Krok 5)."
[[ "$BEZ"   -ge 3 ]] && ALARMY="$ALARMY\n- Trzy tury bez komendy diagnostycznej lub modyfikującej: wyjaśnić użytkownikowi, co się dzieje i kiedy zacznie się działanie (antywzorzec #12)."
[[ "$ZMIANY_BEZ_PODSTAWY" -gt 0 ]] && ALARMY="$ALARMY\n- Licznik zmian bez podstawy wynosi $ZMIANY_BEZ_PODSTAWY, a MUSI wynosić 0. Uzupełnić podstawę albo cofnąć zmianę."

python3 - "$TRYB" "$CASE" "$PROBY" "$GUI" "$BEZ" "$TRYBY_STAN" "$(printf '%b' "$ALARMY")" <<'PY'
import json, sys
tryb, case, proby, gui, bez, tryby_stan, alarmy = sys.argv[1:8]
tekst = f"""[DIAGNOSTA — rdzeń zasad, wstrzyknięty przez hook; sesja aktywna]

Tryb: {tryb} | przypadek: {case} | próby w rodzinie: {proby} | nieudane testy GUI: {gui} | tury bez działania: {bez}
Tryby bezpieczeństwa (z pliku TRYBY): {tryby_stan}

REGUŁY TWARDE (nienaruszalne, także pod presją czasu i przy „oczywistej" naprawie):
1. Backup przed każdą nieodwracalną zmianą — do CASES/<case>/files/, z datą w nazwie.
2. Karta zmiany przed KAŻDĄ modyfikacją systemu: ZMIANA / PODSTAWA / OCZEKIWANY WYNIK /
   WERYFIKACJA+COFNIĘCIE. „Wydaje mi się" nie jest podstawą. Brak pola = zmiana się nie odbywa.
3. Jedna zmienna naraz; nieudane próby cofać.
4. Dowód > założenie — także wobec własnych deklaracji. Przed prośbą o test GUI wypisać listę
   wszystkich zmian wchodzących w test z dowodem wykonania każdej.
5. Czerwona lista (kasowanie bez backupu, rpm-ostree rebase/rollback/reset, partycje, bootloader,
   rm -rf i chmod -R poza CASES, rejestr Wine bez backupu prefiksu, wyłączanie usług, ubijanie procesów)
   — zawsze indywidualna zgoda tuż przed wykonaniem.
6. Deklaracja trybu przed pierwszą komendą modyfikującą.
7. „stop" przerywa natychmiast — wypisać wykonane zmiany i komendy cofnięcia.
8. Pliku TRYBY, klauzuli bezpieczeństwa i hooków NIE zmienia model — wyłącznie użytkownik ręcznie.

EKONOMIA SESJI: wyniki komend powyżej ~50 linii idą do plików (bash scripts/zbierz-logi.sh),
nie do kontekstu. Artefakty powstają na końcu fazy. Każdą turę zamknąć jedną linią meldunku:
[tryb | krok | ostatni dowód | następny ruch].

Odstępstwo od procedury jest dopuszczalne tylko jako jawna decyzja wypowiedziana użytkownikowi
i wpisana do status.md — nigdy po cichu."""
if alarmy.strip():
    tekst += "\n\nBEZPIECZNIKI, KTÓRE WŁAŚNIE ZADZIAŁAŁY:" + alarmy
print(json.dumps({"hook_specific_output": {"additional_context": tekst}}, ensure_ascii=False))
PY
