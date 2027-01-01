#!/usr/bin/env bash
# zbierz-logi.sh — zebranie logów do plików, podsumowanie do kontekstu.
#
# PO CO: egzekwuje regułę „higiena kontekstu" (SKILL.md → Ekonomia sesji) narzędziem,
# a nie apelem. Pomiar 2026-08-06: wyniki komend to była największa pozycja kosztu kontekstu
# (35 845 tokenów w jednej sesji), bo raz wczytany zrzut wraca w KAŻDEJ następnej turze.
# Tu pełne logi lądują na dysku, a do rozmowy trafia kilkanaście linii.
#
# UŻYCIE:
#   bash zbierz-logi.sh <case> [appid]
#
# ZAWSZE podaje mtime każdego logu — bo analiza starego logu jako świeżego to udokumentowana
# pułapka tego środowiska (system-environment.md; errata fallout3 2026-07-19).

set -uo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CASE="${1:-}"
APPID="${2:-}"

[[ -z "$CASE" ]] && { echo "Użycie: zbierz-logi.sh <case> [appid]" >&2; exit 2; }
CASE_DIR="$SKILL_DIR/CASES/$CASE"
[[ -d "$CASE_DIR" ]] || { echo "Brak przypadku: $CASE_DIR" >&2; exit 1; }

OUT="$CASE_DIR/files/logi-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$OUT"
# shellcheck source=common.sh
source "$SKILL_DIR/scripts/common.sh"
STEAM="$(steam_root)"     # natywny albo Flatpak — wykrywany, nie wpisany na stałe

wiek() {  # wiek pliku w czytelnej formie — kluczowe przy ocenie świeżości logu
    local f="$1" s
    s=$(( $(date +%s) - $(stat -c %Y "$f" 2>/dev/null || echo 0) ))
    if   (( s < 120 ))  ; then echo "${s}s temu"
    elif (( s < 7200 )) ; then echo "$((s/60))min temu"
    elif (( s < 172800 )); then echo "$((s/3600))h temu"
    else echo "$((s/86400)) dni temu"; fi
}

echo "=== Zbieranie logów: $CASE | $(date '+%Y-%m-%d %H:%M') ==="
echo

# ── journalctl tego bootu ────────────────────────────────────────────────────
journalctl -b --no-pager > "$OUT/journal-boot.txt" 2>/dev/null
journalctl -b -p err --no-pager > "$OUT/journal-bledy.txt" 2>/dev/null
nerr=$(grep -c . "$OUT/journal-bledy.txt" 2>/dev/null); nerr=${nerr:-0}
echo "journal (ten boot): $(wc -l < "$OUT/journal-boot.txt") linii, w tym $nerr o priorytecie error"

# ── logi Steam / Proton ──────────────────────────────────────────────────────
# UWAGA: kopiujemy z -a (zachowanie mtime). Zwykłe `cp` ustawia datę na teraz i NISZCZY
# jedyną informację o świeżości logu — a analiza starego logu jako świeżego to udokumentowana
# pułapka tego środowiska (błąd wykryty przy pierwszym uruchomieniu, 2026-08-07).
if [[ -n "$STEAM" && -d "$STEAM/logs" ]]; then
    echo "Steam: $STEAM"
    cp -a "$STEAM/logs" "$OUT/steam-logs" 2>/dev/null
    echo "Steam logs: skopiowane ($(find "$OUT/steam-logs" -type f | wc -l) plików, daty zachowane)"
fi
if [[ -n "$APPID" && -n "$STEAM" ]]; then
    for f in "$STEAM/steamapps/compatdata/$APPID"/*.log "$HOME"/steam-"$APPID".log "$STEAM"/steam-"$APPID".log; do
        [[ -f "$f" ]] || continue
        cp -a "$f" "$OUT/" 2>/dev/null
        echo "PROTON_LOG $(basename "$f"): $(wc -l < "$f") linii, zmieniany $(wiek "$f")"
    done
fi

# ── Lutris ───────────────────────────────────────────────────────────────────
for f in "$HOME/.local/share/lutris/lutris.log" "$HOME/.cache/lutris/lutris.log"; do
    [[ -f "$f" ]] || continue
    cp -a "$f" "$OUT/" 2>/dev/null
    echo "Lutris: $(wc -l < "$f") linii, zmieniany $(wiek "$f")"
done

# ── Podsumowanie DO KONTEKSTU (to jedyne, co model ma czytać) ────────────────
echo
echo "## Najczęstsze błędy z journala tego bootu (top 10 wzorców)"
sed -E 's/[0-9]{2}:[0-9]{2}:[0-9]{2}//; s/\b[0-9]{3,}\b/N/g; s/^[A-Za-z]{3} [0-9]{1,2} //' \
    "$OUT/journal-bledy.txt" 2>/dev/null \
  | sed -E 's/^[^ ]+ [^:]+: //' | sort | uniq -c | sort -rn | head -10 | sed 's/^/  /'

echo
echo "## Sygnatury znane z tego środowiska"
echo "   (ŚWIEŻE = data w pasującej linii nie starsza niż ostatni start systemu; reszta to historia, nie trop)"
BOOT_TS=$(date -d "$(uptime -s)" +%s 2>/dev/null || echo 0)
znalezione=0
while IFS='|' read -r wzor opis; do
    mapfile -t pliki < <(grep -ril "$wzor" "$OUT" 2>/dev/null)
    [[ "${#pliki[@]}" -eq 0 ]] && continue
    znalezione=1
    n=$(grep -ric "$wzor" "$OUT" 2>/dev/null | awk -F: '{s+=$2} END{print s+0}')

    # Świeżość liczymy z DATY W PASUJĄCEJ LINII, nie z mtime pliku: log dopisywany
    # (console-linux.txt) ma zawsze dzisiejszą datę, choć wpisy bywają sprzed tygodni.
    # Trafienie w journal-*.txt jest świeże z definicji — to journal TEGO bootu.
    if printf '%s\n' "${pliki[@]}" | grep -q '/journal-'; then
        echo "  ⚠ ŚWIEŻE [$n×] $opis  (journal tego bootu)"
        continue
    fi
    maxdata=$(grep -rhi "$wzor" "$OUT" 2>/dev/null | grep -oE '20[0-9]{2}-[0-9]{2}-[0-9]{2}' | sort | tail -1)
    if [[ -n "$maxdata" ]]; then
        bootdata=$(date -d "@$BOOT_TS" '+%Y-%m-%d' 2>/dev/null)
        if [[ "$maxdata" > "$bootdata" || "$maxdata" == "$bootdata" ]]; then
            echo "  ⚠ ŚWIEŻE [$n×, ostatnio $maxdata] $opis"
        else
            echo "  · historyczne [$n×, ostatnio $maxdata] $opis"
            echo "      → sprzed tego bootu ($bootdata); NIE traktować jako tropu bez świeżego objawu"
        fi
    else
        najnowszy=$(printf '%s\n' "${pliki[@]}" | xargs -r stat -c '%Y %n' 2>/dev/null | sort -rn | head -1)
        echo "  ? [$n×] $opis  (brak dat w liniach; plik zmieniany $(date -d "@${najnowszy%% *}" '+%Y-%m-%d' 2>/dev/null) — ocenić ręcznie)"
    fi
done <<'SYGNATURY'
pressure-vessel-wrap.*Could not create copy|uszkodzony Steam Linux Runtime → steam://validate/1628350 (CASES/stray)
error while loading shared libraries: libc|uszkodzony runtime Flatpaka → flatpak update + restart, NIE kolejny Proton (CASES/stray)
failed to initialize renderer|DLL override d3d* = native rozwala renderer → builtin (CASES/fallout3, pułapka #3)
INVALID_PASSWORD|EA App i gra w osobnych kontenerach → uruchamiać jedną sesją (CASES/battlefield)
Mixed Content|przeglądarka blokuje HTTPS→HTTP localhost → prefy w user.js (CASES/battlefield)
wineserver: could not save registry|prefiks zajęty/osierocone procesy → bash scripts/sweep-wine.sh
No space left on device|brak miejsca — sprawdzić /var i /var/home (NIE / — to composefs, zawsze 100%)
SYGNATURY
[[ "$znalezione" -eq 0 ]] && echo "  (żadnej znanej sygnatury — to nie znaczy, że jest czysto)"

echo
echo "## Pełne logi (NIE wczytywać w całości — grepować)"
echo "  ${OUT#"$SKILL_DIR/"}/  ($(du -sh "$OUT" | cut -f1))"
echo "  np.: grep -n 'fraza' ${OUT#"$SKILL_DIR/"}/journal-boot.txt | head -20"

# retencja: zbiory logów są duże (dziesiątki MB) — trzymamy 3 najnowsze na przypadek
stare=$(ls -1dt "$CASE_DIR/files"/logi-* 2>/dev/null | tail -n +4)
if [[ -n "$stare" ]]; then
    echo "$stare" | xargs -r rm -rf
    echo "  (usunięto starsze zbiory logów, zostawiono 3 najnowsze)"
fi
