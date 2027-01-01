#!/usr/bin/env bash
# tryby.sh — jedyny czytnik przełączników bezpieczeństwa (plik TRYBY w katalogu skilla).
#
# PO CO: przełączniki muszą mieć jedno źródło prawdy czytane przez wszystkie skrypty
# i hooki. Wcześniej żyły w prozie pierwszej klauzuli SKILL.md, czyli model mógł je
# „ustawić" edycją własnej instrukcji.
#
# UŻYCIE:
#   bash scripts/tryby.sh            # „SECURE=OFF STRICT-SECURE=OFF NO-NET=OFF"
#   bash scripts/tryby.sh --export   # linie TRYB_SECURE=… do eval
#   bash scripts/tryby.sh --strict   # kod 0 = STRICT-SECURE=ON (sesja bez komend)
#   bash scripts/tryby.sh --ensure   # utwórz TRYBY z wartościami OFF (tylko setup)
#
# W RAZIE WĄTPLIWOŚCI — OSTROŻNIEJ: brak pliku albo brak wpisu = SECURE=ON; wartość nie do
# odczytania = ON dla tego przełącznika. Zawsze z ostrzeżeniem na stderr. Wielkość liter, spacje,
# komentarz po wartości i dawne nazwy („TRYB SECURE", „STRICT-SECURE", „NO-NET") są przyjmowane.

set -uo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PLIK="$SKILL_DIR/TRYBY"
TRYB_SECURE=ON
STRICT_SECURE=OFF
NO_NET=OFF

wczytaj() {
    [[ -f "$PLIK" ]] || return 1
    local k v linia
    for k in TRYB_SECURE STRICT_SECURE NO_NET; do
        linia="$(grep -iE "^[[:space:]]*${k/_/[ _-]}[[:space:]]*=" "$PLIK" 2>/dev/null | tail -1)"
        if [[ -z "$linia" ]]; then
            echo "UWAGA: w TRYBY brak wpisu $k — przyjmuję ${!k}" >&2; continue
        fi
        v="${linia#*=}"; v="${v%%#*}"; v="$(tr -d '[:space:]"' <<< "$v")"; v="${v^^}"
        if [[ "$v" != ON && "$v" != OFF ]]; then
            echo "UWAGA: TRYBY: nieczytelna wartość $k („$v”) — przyjmuję ON" >&2; v=ON
        fi
        printf -v "$k" '%s' "$v"
    done
    return 0
}

utworz() {
    [[ -f "$PLIK" ]] && { echo "TRYBY już istnieje: $PLIK" >&2; return 0; }
    cat > "$PLIK" <<'EOF'
# Diagnosta — przełączniki bezpieczeństwa. JEDYNE źródło ich aktualnego stanu.
#
# Zmienia WYŁĄCZNIE użytkownik, ręcznie, w edytorze. Model tego pliku nie edytuje.
# W Vibe pilnuje tego hook hooks/guard-ustawienia.sh; twarda blokada: sudo chattr +i TRYBY
#
# Wartości: ON | OFF. STRICT_SECURE=ON nadpisuje TRYB_SECURE.
# NO_NET=ON zakazuje riserczu sieciowego w ogóle.
# Semantyka trybów: references/tryby-bezpieczenstwa.md

TRYB_SECURE=OFF
STRICT_SECURE=OFF
NO_NET=OFF

# Data ostatniej świadomej zmiany (wpisuje użytkownik):
EOF
    chmod 600 "$PLIK"
    echo "Utworzono $PLIK (OFF/OFF/OFF, tryb 600)." >&2
}

case "${1:-}" in
    --ensure) utworz; exit 0 ;;
esac

wczytaj || echo "UWAGA: brak pliku $PLIK — przyjmuję SECURE=ON (plik zakłada użytkownik: bash scripts/tryby.sh --ensure)" >&2

case "${1:-}" in
    --export) printf 'TRYB_SECURE=%s\nSTRICT_SECURE=%s\nNO_NET=%s\n' "$TRYB_SECURE" "$STRICT_SECURE" "$NO_NET" ;;
    --strict) [[ "$STRICT_SECURE" == "ON" ]] ;;
    --nonet)  [[ "$NO_NET" == "ON" ]] ;;
    *)        printf 'SECURE=%s STRICT-SECURE=%s NO-NET=%s\n' "$TRYB_SECURE" "$STRICT_SECURE" "$NO_NET" ;;
esac
