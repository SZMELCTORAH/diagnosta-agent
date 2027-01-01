#!/usr/bin/env bash
# lint.sh — bramka jakości dla skryptów i struktury skilla.
#
# PO CO: 2,6 tys. linii basha bez żadnego testu składni to najsłabszy technicznie fragment
# skilla — literówka w hooku wychodzi dopiero w środku naprawy, a martwy odsyłacz w SKILL.md
# nigdy. Ten skrypt jest tani i uruchamiany przed każdym commitem.
#
# UŻYCIE:
#   bash scripts/lint.sh          # składnia + shellcheck (jeśli jest) + struktura
#   bash scripts/lint.sh --fix    # dodatkowo nadaje bit x skryptom, które go nie mają

set -uo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FIX=0
[[ "${1:-}" == "--fix" ]] && FIX=1
BLEDY=0; OSTRZEZENIA=0

zle()   { printf '  BŁĄD     %s\n' "$1"; BLEDY=$((BLEDY+1)); }
uwaga() { printf '  UWAGA    %s\n' "$1"; OSTRZEZENIA=$((OSTRZEZENIA+1)); }
ok()    { printf '  ok       %s\n' "$1"; }

echo "=== LINT skilla diagnosta ==="

echo
echo "## Składnia bash"
for s in "$SKILL_DIR"/scripts/*.sh "$SKILL_DIR"/hooks/*.sh; do
    [[ -f "$s" ]] || continue
    if ! bash -n "$s" 2>/tmp/diagnosta-lint.$$; then
        zle "składnia: $(basename "$s") — $(head -2 /tmp/diagnosta-lint.$$ | tr '\n' ' ')"
    fi
done
rm -f /tmp/diagnosta-lint.$$
[[ "$BLEDY" -eq 0 ]] && ok "wszystkie pliki .sh parsują się"

echo
echo "## shellcheck"
if command -v shellcheck >/dev/null 2>&1; then
    if shellcheck -S warning -x "$SKILL_DIR"/scripts/*.sh "$SKILL_DIR"/hooks/*.sh >/tmp/diagnosta-sc.$$ 2>&1; then
        ok "shellcheck: czysto (poziom warning)"
    else
        uwaga "shellcheck zgłasza problemy:"
        head -20 /tmp/diagnosta-sc.$$ | sed 's/^/           /'
    fi
    rm -f /tmp/diagnosta-sc.$$
else
    uwaga "shellcheck nie zainstalowany (na Bazzite: rpm-ostree install ShellCheck) — zostaje bash -n"
fi

echo
echo "## Bity wykonania"
for s in "$SKILL_DIR"/scripts/*.sh "$SKILL_DIR"/hooks/*.sh; do
    [[ -f "$s" ]] || continue
    if [[ ! -x "$s" ]]; then
        if [[ "$FIX" == "1" ]]; then
            chmod +x "$s" && ok "nadano x: $(basename "$s")"
        else
            uwaga "brak bitu x: $(basename "$s") (napraw: --fix)"
        fi
    fi
done

echo
echo "## Frontmatter SKILL.md"
if head -1 "$SKILL_DIR/SKILL.md" | grep -q '^---$' \
   && grep -q '^name: diagnosta$' "$SKILL_DIR/SKILL.md" \
   && grep -q '^description:' "$SKILL_DIR/SKILL.md"; then
    ok "name + description obecne"
else
    zle "frontmatter SKILL.md niekompletny (name/description)"
fi
if grep -q '^description:' "$SKILL_DIR/SKILL.md" && grep -q 'NIE używać do' "$SKILL_DIR/SKILL.md"; then
    ok "description ma negatywne triggery"
else
    uwaga "description bez negatywnych triggerów — skill będzie łapał zadania sąsiednie"
fi
# Vibe odrzuca CAŁY skill, gdy opis ma ponad 1024 znaki — po cichu, wpisem w logu (2026-12-31).
DL="$(python3 -c '
import re, sys
m = re.search(r"^description:[ ]*(?:>-?\n)?((?:.*\n)(?:  .*\n)*)", open(sys.argv[1], encoding="utf-8").read(), re.M)
print(len(" ".join(m.group(1).split())) if m else 0)' "$SKILL_DIR/SKILL.md")"
(( DL > 0 && DL <= 1024 )) && ok "description: $DL znaków (limit 1024)" || zle "description: $DL znaków — ponad 1024 Vibe nie załaduje skilla"

echo
echo "## Odsyłacze"
MARTWE=""
for r in $(grep -ohE 'references/[a-z0-9-]+\.md|scripts/[a-z0-9-]+\.sh' "$SKILL_DIR/SKILL.md" "$SKILL_DIR"/references/*.md "$SKILL_DIR/README.md" 2>/dev/null | sort -u); do
    [[ -f "$SKILL_DIR/$r" ]] || MARTWE+=" $r"
done
[[ -z "$MARTWE" ]] && ok "wszystkie odsyłacze do references/ i scripts/ istnieją" || zle "martwe odsyłacze:$MARTWE"

SIEROTY=""
for f in "$SKILL_DIR"/references/*.md; do
    b="references/$(basename "$f")"
    grep -rq "$b" "$SKILL_DIR/SKILL.md" "$SKILL_DIR"/references/*.md "$SKILL_DIR/README.md" 2>/dev/null || SIEROTY+=" $(basename "$f")"
done
[[ -z "$SIEROTY" ]] && ok "żadna referencja nie jest sierotą" || uwaga "referencje bez odsyłacza:$SIEROTY"

echo
echo "## Budżet rdzenia"
LINIE="$(wc -l < "$SKILL_DIR/SKILL.md")"; BAJTY="$(wc -c < "$SKILL_DIR/SKILL.md")"
ZNAKI="$(wc -m < "$SKILL_DIR/SKILL.md")"   # tokenów nie zmierzymy bez tokenizera: 3 znaki/token (PL)
TOK=$(( ZNAKI / 30 * 10 ))
if (( LINIE <= 400 && BAJTY <= 28000 )); then
    ok "SKILL.md: $LINIE linii, $BAJTY B, ~$TOK tok szacunkowo"
else
    uwaga "SKILL.md puchnie: $LINIE linii, ~$TOK tok szacunkowo (limit 400 / 28 kB)"
fi

echo
echo "=== Błędy: $BLEDY | Uwagi: $OSTRZEZENIA ==="
[[ "$BLEDY" -eq 0 ]] || exit 1
