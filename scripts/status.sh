#!/usr/bin/env bash
# status.sh — maszynowy stan przypadku (status.yaml): odczyt i zapis jedną komendą.
#
# PO CO: stan przypadku trzymany wyłącznie prozą („**Stan ogólny:** 🟡 w toku") jest
# niedeterministyczny dla skryptów — 7 z 16 przypadków nie miało markera i sonda pokazywała
# „brak statusu". status.yaml jest dla skryptów, status.md pozostaje dla człowieka.
#
# UŻYCIE:
#   bash scripts/status.sh get <case>                 # wszystkie pola
#   bash scripts/status.sh get <case> stan            # jedno pole
#   bash scripts/status.sh set <case> stan="🟡 w toku" nastepny="risercz DLL" tryb="napraw-to"
#   bash scripts/status.sh list                       # stan wszystkich przypadków
#
# `set` scala podane pola z istniejącymi — nie kasuje reszty.

set -uo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=lib-status.sh
source "$SKILL_DIR/scripts/lib-status.sh"

# `zmieniono` dopisujemy zawsze na końcu — nie należy do pól przenoszonych z pliku.
POLA=(stan tryb nastepny blokada opis)

sprawdz_case() {
    [[ -n "${1:-}" ]] || { echo "Podaj nazwę przypadku." >&2; exit 2; }
    [[ -d "$SKILL_DIR/CASES/$1" ]] || {
        echo "Brak przypadku: CASES/$1 (dostępne: $(ls -1 "$SKILL_DIR/CASES" | tr '\n' ' '))" >&2
        exit 2
    }
}

case "${1:-}" in
    get)
        sprawdz_case "${2:-}"
        y="$SKILL_DIR/CASES/$2/status.yaml"
        pole="${3:-}"
        if [[ ! -f "$y" ]]; then
            echo "(brak status.yaml — fallback z status.md)" >&2
            IFS="$RS_STATUS" read -r stan zrodlo nastepny opis < <(status_przypadku "$SKILL_DIR/CASES/$2")
            [[ "$pole" == "nastepny" ]] && { echo "$nastepny"; exit 0; }
            [[ "$pole" == "opis" ]] && { echo "$opis"; exit 0; }
            printf 'stan: %s\nzrodlo: %s\nnastepny: %s\nopis: %s\n' "$stan" "$zrodlo" "$nastepny" "$opis"
            exit 0
        fi
        if [[ -n "$pole" ]]; then yaml_get "$y" "$pole"; else cat "$y"; fi
        ;;

    set)
        sprawdz_case "${2:-}"
        CASE_DIR="$SKILL_DIR/CASES/$2"
        y="$CASE_DIR/status.yaml"
        declare -A NOWE=()
        for arg in "${@:3}"; do
            k="${arg%%=*}"; v="${arg#*=}"
            [[ "$arg" == *=* ]] || { echo "Pole bez wartości: $arg" >&2; exit 2; }
            if [[ ! " ${POLA[*]} " == *" $k "* ]]; then
                echo "Nieznane pole: $k (dozwolone: ${POLA[*]})" >&2; exit 2
            fi
            NOWE["$k"]="$v"
        done
        [[ ${#NOWE[@]} -gt 0 ]] || { echo "Nic do zapisania (podaj pole=wartość)." >&2; exit 2; }

        TMP="$(mktemp "$CASE_DIR/.status.XXXXXX")"     # ten sam system plików = zapis atomowy
        {
            for p in "${POLA[@]}"; do
                if [[ -v "NOWE[$p]" ]]; then      # także pusta wartość: `nastepny=` czyści pole
                    printf '%s: "%s"\n' "$p" "${NOWE[$p]//\"/\\\"}"
                elif [[ -f "$y" ]]; then
                    v="$(yaml_get "$y" "$p")"
                    [[ -n "$v" ]] && printf '%s: "%s"\n' "$p" "${v//\"/\\\"}"
                fi
            done
            printf 'zmieniono: "%s"\n' "$(date -Iseconds)"
        } > "$TMP"
        if [[ ! -s "$TMP" ]]; then
            echo "BŁĄD: pusty wynik — status.yaml NIE został zmieniony" >&2
            rm -f "$TMP"; exit 1
        fi
        mv "$TMP" "$y"
        echo "Zapisano: $y"
        cat "$y"
        ;;

    list)
        for d in "$SKILL_DIR/CASES"/*/; do
            n="$(basename "$d")"
            IFS="$RS_STATUS" read -r stan zrodlo nastepny opis < <(status_przypadku "$d")
            printf '%-20s %-40s %s\n' "$n" "${stan:-?}" "${nastepny:+→ $nastepny}"
        done
        ;;

    *)
        sed -n '9,14p' "${BASH_SOURCE[0]}"
        exit 1
        ;;
esac
