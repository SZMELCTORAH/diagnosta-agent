#!/bin/bash

# manifest-all.sh — wrapper uruchamiający pełny zestaw skryptów manifestu systemowego
#
# WERSJA: 0.1.0
#
# UŻYCIE:
#   bash manifest-all.sh [katalog-docelowy]
#   → generuje manifest.md, appendix.md, varia.md, extras.md
#     w katalogu docelowym (domyślnie: bieżący katalog)
#
# UWAGI:
#   - manifest-1-system.sh i manifest-3-varia.sh używają sudo (rpm-ostree, firewall-cmd, LVM/Btrfs/LUKS)
#     — uruchamiać w interaktywnym terminalu albo z aktywnym cache sudo.
#   - Każdy etap jest niezależny; błąd jednego nie przerywa pozostałych.

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT_DIR="${1:-$PWD}"

mkdir -p "$OUT_DIR"
cd "$OUT_DIR" || exit 1

echo "=== Manifest systemowy → $OUT_DIR ==="
FAILED=""

for stage in manifest-1-system.sh manifest-2-dotfiles.sh manifest-3-varia.sh manifest-4-extras.sh; do
    echo ""
    echo "--- Etap: $stage ---"
    if ! bash "$SCRIPT_DIR/$stage"; then
        echo "!!! $stage zakończył się błędem — kontynuuję pozostałe etapy."
        FAILED="$FAILED $stage"
    fi
done

echo ""
echo "=== Podsumowanie ==="
for f in manifest.md appendix.md varia.md extras.md; do
    if [ -f "$OUT_DIR/$f" ]; then
        echo "OK   $f ($(wc -l < "$OUT_DIR/$f") linii)"
    else
        echo "BRAK $f"
    fi
done
if [ -n "$FAILED" ]; then
    echo "Etapy z błędami:$FAILED"
    exit 1
fi
