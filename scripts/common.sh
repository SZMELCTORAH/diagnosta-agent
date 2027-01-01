#!/bin/bash

# common.sh — wspólne funkcje i zmienne dla skryptów manifestu (manifest-1-system.sh … manifest-4-extras.sh)
#
# WERSJA: 0.1.0
# Ten plik jest SOURCE'owany, nie uruchamiany bezpośrednio.
#
# Udostępnia:
#   HOME_DIR                 — katalog domowy użytkownika (fallback: /var/home/marcintora)
#   dump_config              — zrzut pliku konfiguracyjnego do bloku kodu (pierwsza istniejąca ścieżka wygrywa)
#   dump_config_head         — jak wyżej, ale tylko pierwsze N linii (dla dużych plików)
#   list_paths_under         — listing drzewa katalogu do zadanej głębokości
#   pidy_wine                — PID-y prawdziwych procesów Wine/Proton
#   steam_root               — katalog używanego klienta Steam (natywny/Flatpak)

# ── HOME_DIR ──
# Na Fedora Atomic /home to symlink do /var/home — oba warianty wskazują to samo.
if [ -n "${HOME:-}" ] && [ -d "$HOME" ]; then
    HOME_DIR="$HOME"
else
    HOME_DIR="/var/home/marcintora"
fi

# dump_config "Tytuł" "język-bloku" ścieżka1 [ścieżka2 ...]
# Wypisuje sekcję markdown z zawartością pierwszej istniejącej ścieżki.
# Kolejne ścieżki działają jako fallback (np. $HOME vs /var/home).
dump_config() {
    local title="$1" lang="$2"
    shift 2
    echo "### $title"
    echo ""
    local path found=""
    for path in "$@"; do
        if [ -f "$path" ]; then
            found="$path"
            break
        fi
    done
    if [ -n "$found" ]; then
        echo "Ścieżka: \`$found\`"
        echo ""
        echo "\`\`\`$lang"
        cat "$found" 2>/dev/null || echo "(odczyt niemożliwy)"
        echo '```'
    else
        echo "*Plik nie znaleziony (sprawdzono: $*)*"
    fi
    echo ""
}

# dump_config_head "Tytuł" "język-bloku" N ścieżka1 [ścieżka2 ...]
# Jak dump_config, ale obcina do pierwszych N linii z adnotacją o obcięciu.
dump_config_head() {
    local title="$1" lang="$2" max_lines="$3"
    shift 3
    echo "### $title"
    echo ""
    local path found=""
    for path in "$@"; do
        if [ -f "$path" ]; then
            found="$path"
            break
        fi
    done
    if [ -n "$found" ]; then
        local total
        total=$(wc -l < "$found" 2>/dev/null || echo 0)
        echo "Ścieżka: \`$found\`"
        if [ "$total" -gt "$max_lines" ]; then
            echo ""
            echo "*Plik ma $total linii — pokazano pierwsze $max_lines.*"
        fi
        echo ""
        echo "\`\`\`$lang"
        head -"$max_lines" "$found" 2>/dev/null || echo "(odczyt niemożliwy)"
        echo '```'
    else
        echo "*Plik nie znaleziony (sprawdzono: $*)*"
    fi
    echo ""
}

# list_paths_under "Tytuł" katalog maxdepth
# Listing ścieżek (katalogi + pliki) do zadanej głębokości, posortowany.
list_paths_under() {
    local title="$1" dir="$2" depth="${3:-3}"
    echo "### $title"
    echo ""
    if [ -d "$dir" ]; then
        echo '```'
        find "$dir" -maxdepth "$depth" 2>/dev/null | LC_ALL=C sort | head -300
        echo '```'
    else
        echo "*Katalog \`$dir\` nie istnieje*"
    fi
    echo ""
}


# ── Procesy Wine/Proton ──
# pidy_wine — PID-y prawdziwych procesów Wine/Proton, po jednym w linii.
# Rozpoznaje po PROGRAMIE (argv[0] / exe), nie po dowolnym słowie w wierszu poleceń: wzorzec
# „proton" łapał `rclone mount proton-kod:` i `sweep-wine.sh --kill` ubiłby Proton Drive (2026-12-31).
pidy_wine() {
    local pid a0 exe reszta
    local -a argv
    while read -r pid; do
        argv=()
        mapfile -t -d '' argv 2>/dev/null < "/proc/$pid/cmdline" || continue
        [[ "${#argv[@]}" -gt 0 ]] || continue
        a0="${argv[0]##*/}"
        exe="$(readlink "/proc/$pid/exe" 2>/dev/null)"; exe="${exe% (deleted)}"; exe="${exe##*/}"
        reszta="${argv[*]:1}"
        if [[ "$a0" =~ ^(wineserver|wine|wine64|wine-preloader|wine64-preloader|wineboot|umu-run)$ \
           || "$exe" =~ ^(wineserver|wine|wine64|wine-preloader|wine64-preloader)$ \
           || "${argv[0]}" =~ ^[A-Za-z]:\\ ]]; then
            echo "$pid"
        elif [[ "$a0" == python* && "${argv[1]:-}" =~ /(proton|umu-run)$ ]]; then
            echo "$pid"
        elif [[ "$a0" =~ ^(pressure-vessel.*|pv-adverb|pv-bwrap|srt-bwrap)$ && "$reszta" =~ /proton\ (run|waitforexitandrun|runinprefix) ]]; then
            echo "$pid"      # kontener z grą; kontener samego klienta Steam (steamwebhelper) pomijamy
        fi
    done < <(pgrep -f 'wine|umu-run|pressure-vessel|pv-adverb|pv-bwrap|srt-bwrap|/proton|\.exe|^[A-Za-z]:\\' 2>/dev/null)
    return 0
}

# ── Katalog Steam ──
# steam_root — natywny albo Flatpak; gdy są oba, ten z nowszymi logami. Pusto, gdy brak.
steam_root() {
    local k naj="" naj_ts=-1 ts
    for k in "$HOME/.local/share/Steam" "$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam"; do
        [[ -d "$k" ]] || continue
        ts="$(stat -L -c %Y "$k/logs" 2>/dev/null || echo 0)"
        (( ts > naj_ts )) && { naj="$k"; naj_ts="$ts"; }
    done
    [[ -n "$naj" ]] && readlink -f "$naj"
    return 0
}
