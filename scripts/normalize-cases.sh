#!/usr/bin/env bash
# normalize-cases.sh — migracja statusów przypadków do konwencji, którą skrypty potrafią czytać.
#
# PO CO: konwencja „**Stan ogólny:**" i status.yaml powstały później niż większość przypadków.
# Efekt: 7 z 16 case'ów nie miało markera, a sonda pokazywała „brak statusu" zamiast stanu.
# Konwencja bez migracji to dług, nie standard.
#
# CO ROBI:
#   1. Dopisuje brakujący marker `**Stan ogólny:** ⚪ nieustalony — potwierdzić` do status.md.
#      Jeśli plik ma stan w starszej formie („**Stan: …**", „**Stan:** …"), przepisuje go dosłownie.
#      NIE zgaduje stanu — wpisuje jawnie „nieustalony", żeby nikt nie czytał go jako faktu.
#   2. Zakłada status.yaml z tego, co da się odczytać (marker, opis, mtime).
#   3. Nie rusza przypadków, które już mają jedno i drugie.
#
# UŻYCIE:
#   bash scripts/normalize-cases.sh            # dry-run: co by zrobił
#   bash scripts/normalize-cases.sh --apply    # wykonuje

set -uo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APPLY=0
[[ "${1:-}" == "--apply" ]] && APPLY=1

zmian=0
for d in "$SKILL_DIR/CASES"/*/; do
    n="$(basename "$d")"
    st="$d/status.md"
    y="$d/status.yaml"
    zrobione=""

    if [[ ! -f "$st" ]]; then
        echo "  $n: BRAK status.md — pomijam (załóż: new_case.sh)"
        continue
    fi

    if ! grep -q '^\*\*Stan ogólny:\*\*' "$st"; then
        zrobione+="marker "
        if [[ "$APPLY" == "1" ]]; then
            mtime="$(stat -c %y "$st")"
            python3 - "$st" <<'PY'
import io, re, sys
p = sys.argv[1]
linie = io.open(p, encoding="utf-8").read().split("\n")
m = re.search(r"\*\*Stan:\s*(?:\*\*\s*)?(.+?)(?:\*\*|$)", "\n".join(linie[:25]), re.M)
MARKER = "**Stan ogólny:** " + (f"⚪ {m.group(1).strip()} (z dawnego zapisu)" if m else "⚪ nieustalony — potwierdzić przy najbliższej wizycie")
out, wstawiono = [], False
for l in linie:
    out.append(l)
    if not wstawiono and (l.startswith("**Opis:**") or l.startswith("**Założono:**")):
        out.append(MARKER)
        wstawiono = True
if not wstawiono:                      # brak kotwicy: po pierwszym nagłówku
    out = []
    for i, l in enumerate(linie):
        out.append(l)
        if i == 0 and l.startswith("# "):
            out.append("")
            out.append(MARKER)
            wstawiono = True
if not wstawiono:
    out = [MARKER, ""] + linie
io.open(p, "w", encoding="utf-8").write("\n".join(out))
PY
            touch -d "$mtime" "$st"      # migracja to nie wizyta: data ostatniego zapisu zostaje
        fi
    fi

    if [[ ! -f "$y" ]]; then
        zrobione+="status.yaml "
        if [[ "$APPLY" == "1" ]]; then
            stan="$(grep -m1 '^\*\*Stan ogólny:\*\*' "$st" | sed 's/^\*\*Stan ogólny:\*\* *//')"
            opis="$(grep -m1 '^\*\*Opis:\*\*' "$st" | sed 's/^\*\*Opis:\*\* *//')"
            data="$(stat -c %y "$st" | cut -d' ' -f1)"
            {
                printf 'stan: "%s"\n' "${stan:-⚪ nieustalony}"
                printf 'opis: "%s"\n' "${opis:-}"
                printf 'tryb: ""\n'
                printf 'nastepny: ""\n'
                printf 'blokada: ""\n'
                printf 'zmieniono: "%sT00:00:00 (migracja z %s)"\n' "$data" "$n"
            } > "$y"
        fi
    fi

    if [[ -n "$zrobione" ]]; then
        zmian=$((zmian+1))
        echo "  $n: + $zrobione"
    fi
done

if [[ "$zmian" -eq 0 ]]; then
    echo "Wszystkie przypadki zgodne z konwencją."
elif [[ "$APPLY" == "0" ]]; then
    echo
    echo "DRY-RUN: $zmian przypadków do migracji. Wykonanie: bash scripts/normalize-cases.sh --apply"
else
    echo
    echo "Zmigrowano: $zmian. Stan potwierdź przy najbliższej wizycie w każdym przypadku:"
    echo "  bash scripts/status.sh set <case> stan=\"🟡 w toku\" nastepny=\"<krok>\""
fi
