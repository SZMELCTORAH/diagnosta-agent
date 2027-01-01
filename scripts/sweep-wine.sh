#!/usr/bin/env bash
# sweep-wine.sh — inwentarz i sprzątanie osieroconych procesów Wine/Proton.
#
# PO CO: postmortem 2026-07-19, pkt 3.4/5 — „standardowy sprzątacz osieroconych procesów Wine;
# dziś ręcznie za każdym razem". Sprawa fallout3 straciła godziny na skażeniu prefiksu przez
# wineservery z ~5 różnych buildów działające jednocześnie.
#
# WAŻNE (system-environment.md): procesy trzeba liczyć NA HOŚCIE. Nowa instancja Flatpaka
# ma osobny PID namespace i nie zobaczy niczego. `timeout N proton run ...` NIE ubija Wine.
#
# UŻYCIE:
#   bash sweep-wine.sh              # tylko LISTUJE (domyślnie — nic nie ubija)
#   bash sweep-wine.sh --kill       # ubija wineservery i procesy potomne
#   bash sweep-wine.sh --kill --force   # jak wyżej, ale SIGKILL od razu
#
# CZERWONA LISTA: --kill to ubijanie procesów. Wymaga indywidualnej zgody użytkownika
# tuż przed wykonaniem, niezależnie od ustawień trybów bezpieczeństwa.
# Przed użyciem upewnić się, że gra nie ma niezapisanego stanu.

set -uo pipefail

KILL=0; FORCE=0
for a in "$@"; do
    case "$a" in
        --kill)  KILL=1 ;;
        --force) FORCE=1 ;;
        -h|--help) sed -n '2,20p' "$0"; exit 0 ;;
        *) echo "Nieznana opcja: $a" >&2; exit 2 ;;
    esac
done

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=common.sh
source "$SKILL_DIR/scripts/common.sh"

# PID-y samych wineserverów
wineservery() { local p; for p in $(pidy_wine); do
    [[ "$(tr '\0' '\n' < "/proc/$p/cmdline" 2>/dev/null | head -1)" == *wineserver* ]] && echo "$p"; done; return 0; }

echo "=== Procesy Wine/Proton na hoście | $(date '+%Y-%m-%d %H:%M') ==="

mapfile -t PIDS < <(pidy_wine)
if [[ "${#PIDS[@]}" -eq 0 ]]; then
    echo "  Brak procesów Wine/Proton. Czysto."
    exit 0
fi

echo
printf '  %-8s %-6s %-9s %s\n' PID PPID CZAS KOMENDA
BUILDY=""; PREFIKSY=""
for pid in "${PIDS[@]}"; do
    [[ -r "/proc/$pid/cmdline" ]] || continue
    cmd="$(tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null)"
    [[ -z "$cmd" ]] && continue
    ppid="$(awk '/^PPid:/{print $2}' "/proc/$pid/status" 2>/dev/null)"
    czas="$(ps -o etime= -p "$pid" 2>/dev/null | tr -d ' ')"
    printf '  %-8s %-6s %-9s %s\n' "$pid" "${ppid:-?}" "${czas:-?}" "$(echo "$cmd" | cut -c1-90)"

    # build Protona z ścieżki
    b="$(echo "$cmd" | grep -oE '(GE-Proton[0-9A-Za-z.\-]*|Proton[ -][0-9A-Za-z.\-]*|proton_[0-9]+|[Tt][Kk][Gg][A-Za-z0-9.\-]*)' | head -1)"
    [[ -n "$b" ]] && BUILDY+="$b"$'\n'
    # prefiks z WINEPREFIX albo ze ścieżki compatdata
    p="$(tr '\0' '\n' < "/proc/$pid/environ" 2>/dev/null | grep -m1 '^WINEPREFIX=' | cut -d= -f2-)"
    [[ -z "$p" ]] && p="$(echo "$cmd" | grep -oE '/[^ ]*compatdata/[0-9]+' | head -1)"
    [[ -n "$p" ]] && PREFIKSY+="$p"$'\n'
done

BUILDY_U="$(echo "$BUILDY" | grep -v '^$' | sort -u)"
PREFIKSY_U="$(echo "$PREFIKSY" | grep -v '^$' | sort -u)"
NB=$(echo "$BUILDY_U" | grep -c . || true)

echo
echo "## Podsumowanie"
echo "  procesów: ${#PIDS[@]}"
if [[ "$NB" -gt 0 ]]; then
    echo "  buildy:   $(echo "$BUILDY_U" | tr '\n' ' ')"
    if [[ "$NB" -gt 1 ]]; then
        echo
        echo "  ⚠ WINESERVERY Z RÓŻNYCH BUILDÓW NARAZ ($NB)."
        echo "    To sygnatura skażenia prefiksu — dokładnie ten stan zdiagnozowano"
        echo "    w fallout3 2026-07-19 po wielokrotnym przełączaniu Compatibility Tool w Steam."
        echo "    Jeden prefiks obsługiwany przez kilka buildów Wine potrafi dawać objawy"
        echo "    nie do wyjaśnienia na poziomie gry."
    fi
fi
[[ -n "$PREFIKSY_U" ]] && echo "  prefiksy: $(echo "$PREFIKSY_U" | tr '\n' ' ')"

if [[ "$KILL" -eq 0 ]]; then
    echo
    echo "  (tryb listowania — nic nie ubito. Sprzątanie: bash sweep-wine.sh --kill)"
    exit 0
fi

# ── Ubijanie ─────────────────────────────────────────────────────────────────
echo
echo "## Sprzątanie"
echo "  UWAGA: to jest akcja z czerwonej listy. Zakładam, że zgoda została udzielona."

# najpierw grzecznie wineserverom (zamykają sesję i zapisują rejestr)
mapfile -t WS < <(wineservery)
if [[ "${#WS[@]}" -gt 0 ]]; then
    if [[ "$FORCE" -eq 1 ]]; then
        echo "  SIGKILL do wineserverów: ${WS[*]}"
        kill -9 "${WS[@]}" 2>/dev/null
    else
        echo "  SIGTERM do wineserverów: ${WS[*]} (czekam 5 s na czyste zamknięcie rejestru)"
        kill -TERM "${WS[@]}" 2>/dev/null
        for _ in {1..5}; do
            sleep 1
            [[ -n "$(wineservery)" ]] || break
        done
        mapfile -t WS2 < <(wineservery)
        if [[ "${#WS2[@]}" -gt 0 ]]; then
            echo "  oporne — SIGKILL: ${WS2[*]}"
            kill -9 "${WS2[@]}" 2>/dev/null
        fi
    fi
fi

# reszta
sleep 1
mapfile -t REST < <(pidy_wine)
if [[ "${#REST[@]}" -gt 0 ]]; then
    echo "  pozostałe procesy — SIGKILL: ${REST[*]}"
    kill -9 "${REST[@]}" 2>/dev/null
fi

sleep 1
POZOSTALO="$(pidy_wine | wc -l)"
echo
if [[ "$POZOSTALO" -eq 0 ]]; then
    echo "  DOWÓD: brak procesów Wine/Proton — czysto."
else
    echo "  ⚠ DOWÓD: nadal $POZOSTALO procesów. Sprawdzić ręcznie: bash scripts/sweep-wine.sh"
    exit 1
fi
