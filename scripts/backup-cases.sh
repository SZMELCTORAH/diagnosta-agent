#!/usr/bin/env bash
# backup-cases.sh — kopia pamięci przypadków poza repozytorium.
#
# PO CO: CASES/ jest w .gitignore (dane prywatne), więc 4,5 MB pamięci — najcenniejsza część
# skilla — nie miało żadnej kopii. Jeden `rm` w CASES/<case> kasował miesiące wiedzy.
#
# CO ROBI: pakuje CASES/ do $HOME/.local/share/diagnosta-backups/cases-<data>.tar.gz,
# pomijając pliki większe niż LIMIT_MB (bajty, nie wiedza) i pliki sekretów. Przechowuje
# ostatnie KOPIE_MAX archiwów. Dołącza plik TRYBY.
#
# UWAGA: domyślny cel leży na TYM SAMYM dysku — chroni przed skasowaniem, nie przed awarią.
# Inny cel: DIAGNOSTA_BACKUP_DIR=/ścieżka bash scripts/backup-cases.sh --apply
#
# UŻYCIE:
#   bash scripts/backup-cases.sh              # dry-run: co weszłoby do archiwum
#   bash scripts/backup-cases.sh --apply      # tworzy archiwum
#   bash scripts/backup-cases.sh --list       # istniejące archiwa

set -uo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CEL="${DIAGNOSTA_BACKUP_DIR:-$HOME/.local/share/diagnosta-backups}"
LIMIT_MB=20
KOPIE_MAX=10
TRYB="${1:-dry-run}"

umask 077                       # archiwum zawiera prywatne logi i configi
mkdir -p "$CEL"

if [[ "$TRYB" == "--list" ]]; then
    ls -lh "$CEL"/cases-*.tar.gz 2>/dev/null || echo "Brak archiwów w $CEL"
    exit 0
fi

PLIKI="$(mktemp)"
DUZE="$(mktemp)"
trap 'rm -f "$PLIKI" "$DUZE"' EXIT

cd "$SKILL_DIR" || exit 1
{ [[ -f TRYBY ]] && printf 'TRYBY\0'
  find CASES -type f \
    ! -name '.env' ! -name '*.iso' ! -name '*.AppImage' \
    ! -iname '*.token' ! -iname '*.pem' ! -iname '*.kdbx' ! -iname 'credentials*' ! -iname 'rclone.conf*' ! -name 'id_*' \
    -size -"${LIMIT_MB}"M -print0; } > "$PLIKI" 2>/dev/null
find "$SKILL_DIR/CASES" -type f -size +"${LIMIT_MB}"M -printf '%s %p\n' 2>/dev/null | sort -rn > "$DUZE" || true

ILE="$(tr -dc '\0' < "$PLIKI" | wc -c)"
ROZMIAR="$(du -ch --files0-from="$PLIKI" 2>/dev/null | tail -1 | cut -f1)"
echo "Plików do archiwum: $ILE (razem ~${ROZMIAR:-?}), limit pojedynczego pliku: ${LIMIT_MB} MB"
if [[ -s "$DUZE" ]]; then
    echo "Pominięte (za duże, ${LIMIT_MB} MB+):"
    awk '{printf "  %8.1f MB  %s\n", $1/1048576, $2}' "$DUZE"
fi

if [[ "$TRYB" != "--apply" ]]; then
    echo
    echo "DRY-RUN. Wykonanie: bash scripts/backup-cases.sh --apply"
    exit 0
fi

ARCHIWUM="$CEL/cases-$(date +%Y%m%d-%H%M%S).tar.gz"
if tar -czf "$ARCHIWUM" --null -T "$PLIKI"; then
    echo "Zapisano: $ARCHIWUM ($(du -h "$ARCHIWUM" | cut -f1))"
else
    echo "BŁĄD: nie udało się utworzyć archiwum" >&2
    exit 1
fi

# Prune: zostaw KOPIE_MAX najnowszych
mapfile -t STARE < <(ls -1t "$CEL"/cases-*.tar.gz 2>/dev/null | tail -n +$((KOPIE_MAX+1)))
for s in "${STARE[@]:-}"; do
    [[ -n "$s" ]] || continue
    rm -f "$s" && echo "Usunięto starą kopię: $(basename "$s")"
done
