#!/usr/bin/env bash
# rozpocznij-sesje.sh — otwiera sesję naprawczą: tworzy plik bramki .sesja-aktywna.
#
# PO CO: wcześniej model uzupełniał ten plik ręcznie, więc albo o nim zapominał (hooki
# stawały się bezwładne), albo wpisywał liczniki z sufitu. Jedna komenda, jeden format.
#
# UŻYCIE:
#   bash scripts/rozpocznij-sesje.sh <case> <quick-fix|napraw-to|diagnostyka>
#   bash scripts/rozpocznij-sesje.sh --zakoncz     # usuwa plik (koniec sesji)
#   bash scripts/rozpocznij-sesje.sh --pokaz       # pokazuje bieżący stan
#
# Skrypt NIE tworzy przypadku — od tego jest new_case.sh. Waliduje, czy katalog istnieje.

set -euo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FLAGA="$SKILL_DIR/.sesja-aktywna"

case "${1:-}" in
    --zakoncz)
        [[ -f "$FLAGA" ]] || { echo "Brak aktywnej sesji."; exit 0; }
        rm -f "$FLAGA"
        echo "Sesja zamknięta (usunięto .sesja-aktywna)."
        exit 0
        ;;
    --pokaz)
        [[ -f "$FLAGA" ]] && cat "$FLAGA" || echo "Brak aktywnej sesji."
        exit 0
        ;;
esac

CASE_ARG="${1:-}"
TRYB="${2:-}"
TRYBY_DOZWOLONE="quick-fix napraw-to diagnostyka"

if [[ -z "$CASE_ARG" || -z "$TRYB" ]]; then
    echo "Użycie: rozpocznij-sesje.sh <case> <$(echo $TRYBY_DOZWOLONE | tr ' ' '|')>" >&2
    exit 1
fi
if [[ ! -d "$SKILL_DIR/CASES/$CASE_ARG" ]]; then
    echo "Brak przypadku: CASES/$CASE_ARG. Załóż go: bash scripts/new_case.sh $CASE_ARG \"<opis>\"" >&2
    exit 1
fi
if [[ " $TRYBY_DOZWOLONE " != *" $TRYB "* ]]; then
    echo "Nieznany tryb: $TRYB. Dozwolone: $TRYBY_DOZWOLONE" >&2
    exit 1
fi

cat > "$FLAGA" <<EOF
case=$CASE_ARG
tryb=$TRYB
started_ts=$(date +%s)
proby_w_rodzinie=0
nieudane_testy_gui=0
tury_bez_dzialania=0
zmiany_bez_podstawy=0
EOF

echo "Sesja naprawcza otwarta: $CASE_ARG / $TRYB"
echo "  tryby bezpieczeństwa: $(bash "$SKILL_DIR/scripts/tryby.sh" 2>/dev/null)"
echo "  plik bramki: .sesja-aktywna (usunąć na koniec: bash scripts/rozpocznij-sesje.sh --zakoncz)"
echo "  pierwsza komenda sesji: bash scripts/stan-sesji.sh $CASE_ARG"
