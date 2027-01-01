#!/usr/bin/env bash
# lib-status.sh — jedno miejsce czytania stanu przypadku. Plik ŹRÓDŁOWANY, nie uruchamiany.
#
# PO CO: trzy skrypty (stan-sesji.sh, list_cases.sh, status.sh) czytały stan prozy status.md
# każdy po swojemu, więc 7 z 16 przypadków nie miało markera i sonda pokazywała „⚪ brak
# markera" zamiast stanu. Jedna funkcja = jedna semantyka, z jawną kolejnością źródeł.
#
# Kolejność źródeł: status.yaml (maszynowy) → marker **Stan ogólny:** w status.md → ostatni
# wpis dziennika akcji (podpowiedź, nie stan).
#
# Wyjście: STAN, ZRODLO, NASTEPNY, OPIS rozdzielone znakiem $RS_STATUS (nie „|" — ten bywa w treści)

RS_STATUS=$'\x1f'

yaml_get() {  # <plik> <klucz>
    grep -m1 "^$2:" "$1" 2>/dev/null | cut -d: -f2- \
        | sed 's/^[[:space:]]*//; s/^"//; s/"[[:space:]]*$//; s/\\"/"/g'
}

status_przypadku() {  # <katalog-przypadku> 
    local d="${1%/}"
    local y="$d/status.yaml" st="$d/status.md"
    local stan="" zrodlo="brak" nastepny="" opis=""

    if [[ -f "$st" ]]; then
        opis="$(grep -m1 '^\*\*Opis:\*\*' "$st" 2>/dev/null | sed 's/^\*\*Opis:\*\* *//')"
    fi

    if [[ -f "$y" ]]; then
        stan="$(yaml_get "$y" stan)"
        nastepny="$(yaml_get "$y" nastepny)"
        [[ -n "$stan" ]] && zrodlo="yaml"
    fi

    if [[ -z "$stan" && -f "$st" ]]; then
        stan="$(grep -m1 '^\*\*Stan ogólny:\*\*' "$st" 2>/dev/null | sed 's/^\*\*Stan ogólny:\*\* *//')"
        [[ -n "$stan" ]] && zrodlo="md"
    fi

    if [[ -z "$stan" && -f "$st" ]]; then
        local wpis
        wpis="$(awk '/^## Dziennik akcji/{f=1;next} f&&/^## /{exit} f&&/^\|/{n++; if(n>2) last=$0} END{print last}' "$st" 2>/dev/null)"
        if [[ -n "$wpis" ]]; then
            stan="⚪ brak statusu — ostatni wpis: $(printf '%s' "$wpis" | cut -c1-60)"
        fi
    fi

    [[ -f "$st" ]] || stan="${stan:-⚪ brak status.md}"

    printf '%s\x1f%s\x1f%s\x1f%s\n' "$stan" "$zrodlo" "$nastepny" "$opis"
}
