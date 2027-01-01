#!/usr/bin/env bash
# manifest-diff.sh — porównanie dwóch katalogów manifestu systemowego (baseline vs stan nowy).
# Podsumowanie zmian na stdout; pełne diffy do plików w katalogu wyjściowym.
#
# Użycie: bash manifest-diff.sh <katalog-baseline> <katalog-nowy> [katalog-wyjściowy]
#   domyślne wyjście: <katalog-nowy>/diff-vs-<nazwa-baseline>/
#
# Uwaga: manifesty zawierają znaczniki czasu (nagłówki z datą, journalctl, procesy),
# więc diff nigdy nie będzie pusty — interesują nas sekcje pakietów, usług i configów.
set -euo pipefail

OLD="${1:-}"; NEW="${2:-}"
if [[ ! -d "$OLD" || ! -d "$NEW" ]]; then
    echo "Użycie: manifest-diff.sh <katalog-baseline> <katalog-nowy> [katalog-wyjściowy]" >&2
    exit 1
fi
OUT="${3:-$NEW/diff-vs-$(basename "$OLD")}"
mkdir -p "$OUT"

echo "=== Diff manifestów: $(basename "$OLD") → $(basename "$NEW") ==="
for f in manifest.md appendix.md varia.md extras.md; do
    if [[ ! -f "$OLD/$f" && ! -f "$NEW/$f" ]]; then
        continue
    elif [[ ! -f "$OLD/$f" ]]; then
        echo "$f: brak w baseline (nowy plik)"
    elif [[ ! -f "$NEW/$f" ]]; then
        echo "$f: brak w nowym manifeście"
    elif diff -q "$OLD/$f" "$NEW/$f" >/dev/null; then
        echo "$f: identyczny"
    else
        diff -u "$OLD/$f" "$NEW/$f" > "$OUT/diff-$f" || true
        added="$(grep -c '^+[^+]' "$OUT/diff-$f" || true)"
        removed="$(grep -c '^-[^-]' "$OUT/diff-$f" || true)"
        echo "$f: +$added / -$removed linii → $OUT/diff-$f"
    fi
done
echo "Pełne diffy w: $OUT"
