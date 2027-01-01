#!/usr/bin/env bash
# Zakłada nowy przypadek diagnosty: CASES/<nazwa>/{status.md,<nazwa>.md,files/}
# Użycie: new_case.sh <nazwa-przypadku> "<jednozdaniowy opis>"
set -euo pipefail

NAME="${1:-}"
DESC="${2:-}"
if [[ -z "$NAME" ]]; then
  echo "Użycie: new_case.sh <nazwa-przypadku> \"<opis>\"" >&2
  exit 1
fi

# Katalog CASES względem tego skryptu (scripts/ -> ../CASES)
SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CASE_DIR="$SKILL_DIR/CASES/$NAME"

if [[ -d "$CASE_DIR" ]]; then
  echo "Przypadek już istnieje: $CASE_DIR — przeczytaj status.md zamiast zakładać nowy." >&2
  exit 2
fi

DATE="$(date +%Y-%m-%d)"
mkdir -p "$CASE_DIR/files"

cat > "$CASE_DIR/status.md" <<EOF
# Status: $NAME

> ŻYWY dziennik. Aktualizować po KAŻDEJ znaczącej akcji. Daty bezwzględne.

**Opis:** ${DESC:-<uzupełnić>}
**Założono:** $DATE
**Stan ogólny:** 🟡 w toku

## Co zrobione
- [ ] (pierwsza akcja + dowód)

## Co następne
- [ ] (kolejny krok)

## Dziennik akcji
| Data | Akcja | Dowód / wynik |
|------|-------|---------------|

## Incydenty / pułapki
| Objaw | Przyczyna | Rozwiązanie |
|-------|-----------|-------------|

## Backupy (w files/)
-
EOF

cat > "$CASE_DIR/$NAME.md" <<EOF
# Wiedza: $NAME

> Trwałe fakty o tym przypadku. NIE duplikować status.md — tu fakty, tam postęp.

**Opis:** ${DESC:-<uzupełnić>}

## Ścieżki
-

## Wersje / komponenty
-

## Wymagania i zależności
-

## Pułapki (NIE rób X, bo Y)
-

## Sprawdzone rozwiązania
-

## Komendy diagnostyczne
\`\`\`bash
\`\`\`
EOF

cat > "$CASE_DIR/status.yaml" <<EOF
stan: "🟡 w toku"
opis: "${DESC:-<uzupełnić>}"
tryb: "quick-fix"
nastepny: ""
blokada: ""
zmieniono: "$(date -Iseconds)"
EOF

echo "Utworzono przypadek: $CASE_DIR"
echo "  - status.md (dziennik dla człowieka)"
echo "  - status.yaml (stan czytelny dla skryptów; zmiana: bash scripts/status.sh set $NAME stan=\"…\")"
echo "  - $NAME.md"
echo "  - files/"
