#!/bin/bash

# Skrypt generujący manifest - trzeci etap (varia)
# Generuje plik varia.md z rozszerzonymi informacjami o systemie
#
# STATUS: DZIAŁA - wszystkie funkcje zaimplementowane i przetestowane
# WERSJA: 0.2.0
#
# UŻYCIE:
#   bash manifest-3-varia.sh
#   → generuje varia.md w bieżącym katalogu
#
# WYMAGANIA:
#   - common.sh (source'owany)
#   - sudo (dla LVM, Btrfs, LUKS)
#   - Opcjonalnie: macchina, tokei, dust, python3, gpg, kwallet-query
#
# SEKCJE:
# 1. Analiza dysków (df, lsblk, dust/du, LVM, Btrfs, LUKS, fstab)
# 2. macchina (diagnostyka sprzętowa)
# 3. KDE Plasma (konfiguracja — limit 500 linii na plik)
# 4. tokei (statystyki kodu)
# 5. Procesy rozszerzone (top CPU/RAM, zombie, autostart)
# 6. Narzędzia deweloperskie (języki + CLI tools)
# 7. VSCode/Cursor extensions
# 8. Git config
# 9. Firefox — *przeniesione do extras.md (manifest-4-extras.sh)*
# 10. Konta i integracje (SSH, GPG, Git)
# 11. Usługi użytkownika (systemd --user)
#
# UWAGI:
#   - Pliki KDE są ograniczone do pierwszych 500 linii (aby uniknąć ogromnych plików)
#   - macchina automatycznie usuwa kolory ANSI (--no-color lub sed fallback)
#   - Sieć podstawowa jest w manifest.md (manifest-1-system.sh) — tutaj nie duplikujemy
#   - Firefox: patrz manifest-4-extras.sh / extras.md
#   - HOME_DIR pochodzi z common.sh

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

TOKEI_PATH="${TOKEI_PATH:-$HOME_DIR/kod}"

echo "Zbieranie danych varia..."

{
    echo "# VARIA — ROZSZERZONY MANIFEST"
    echo ""

    # ── 1. ANALIZA DYSKÓW ──
    echo "## 1. Analiza dysków"
    echo ""
    echo "### df -h"
    echo '```'
    df -h
    echo '```'
    echo ""
    echo "### lsblk"
    echo '```'
    lsblk -f
    echo '```'
    echo ""
    if command -v dust &>/dev/null; then
        echo "### dust (top katalogi)"
        echo '```'
        dust -n 20 "$HOME_DIR" 2>/dev/null || echo "dust: błąd"
        echo '```'
    elif command -v du &>/dev/null; then
        echo "### du (top 20 katalogów w HOME)"
        echo '```'
        du -h --max-depth=2 "$HOME_DIR" 2>/dev/null | sort -rh | head -20
        echo '```'
    fi
    echo ""
    if command -v pvs &>/dev/null && command -v vgs &>/dev/null && command -v lvs &>/dev/null; then
        echo "### LVM — Physical Volumes"
        echo '```'
        sudo pvs 2>/dev/null || echo "LVM: brak lub brak uprawnień"
        echo '```'
        echo ""
        echo "### LVM — Volume Groups"
        echo '```'
        sudo vgs 2>/dev/null || echo "LVM: brak lub brak uprawnień"
        echo '```'
        echo ""
        echo "### LVM — Logical Volumes"
        echo '```'
        sudo lvs 2>/dev/null || echo "LVM: brak lub brak uprawnień"
        echo '```'
        echo ""
    fi
    if command -v btrfs &>/dev/null; then
        echo "### Btrfs subvolumes"
        echo '```'
        sudo btrfs subvolume list / 2>/dev/null | head -20 || echo "Btrfs: brak lub brak uprawnień"
        echo '```'
        echo ""
    fi
    if command -v cryptsetup &>/dev/null; then
        echo "### LUKS encryption status"
        echo '```'
        lsblk -o NAME,TYPE,FSTYPE,MOUNTPOINT,UUID 2>/dev/null | grep -i luks || echo "LUKS: brak zaszyfrowanych wolumenów"
        echo '```'
        echo ""
        for dev in $(lsblk -o NAME,TYPE,FSTYPE -n | grep -i luks | awk '{print $1}' | head -5); do
            if [ -n "$dev" ] && [ -e "/dev/$dev" ]; then
                echo "#### Status dla $dev"
                echo '```'
                sudo cryptsetup status "$dev" 2>/dev/null || echo "cryptsetup status: niedostępne"
                echo '```'
                echo ""
            fi
        done
    fi
    if [ -f /etc/fstab ]; then
        echo "### /etc/fstab"
        echo '```'
        cat /etc/fstab
        echo '```'
        echo ""
    fi
    echo "---"
    echo ""

    # ── 2. MACCHINA ──
    echo "## 2. macchina — diagnostyka sprzętowa"
    echo ""
    if command -v macchina &>/dev/null; then
        echo '```'
        macchina --no-color 2>/dev/null || macchina 2>/dev/null | sed 's/\x1B\[[0-9;]*m//g' || echo "macchina: błąd wykonania"
        echo '```'
    else
        echo "*macchina nie jest zainstalowane*"
    fi
    echo ""
    echo "---"
    echo ""

    # ── 3. KDE PLASMA SNAPSHOT ──
    echo "## 3. KDE Plasma — konfiguracja"
    echo ""
    KDE_CONFIG="$HOME_DIR/.config"
    for kde_file in "plasmashellrc" "kwinrc" "kdeglobals" "kglobalshortcutsrc"; do
        if [ -f "$KDE_CONFIG/$kde_file" ]; then
            line_count=$(wc -l < "$KDE_CONFIG/$kde_file" 2>/dev/null || echo "0")
            echo "### $kde_file"
            if [ "$line_count" -gt 500 ]; then
                echo "*Plik zawiera $line_count linii — pokazano pierwsze 500*"
            fi
            echo ""
            echo '```ini'
            head -500 "$KDE_CONFIG/$kde_file"
            echo '```'
            echo ""
        fi
    done
    if [ ! -f "$KDE_CONFIG/plasmashellrc" ] && [ ! -f "$KDE_CONFIG/kwinrc" ]; then
        echo "*Brak plików konfiguracyjnych KDE Plasma*"
        echo ""
    fi
    echo "---"
    echo ""

    # ── 4. TOKEI ──
    echo "## 4. tokei — statystyki kodu"
    echo ""
    if command -v tokei &>/dev/null; then
        echo "Ścieżka: \`$TOKEI_PATH\`"
        echo ""
        echo '```'
        tokei "$TOKEI_PATH" 2>/dev/null || echo "tokei: błąd (sprawdź czy \`$TOKEI_PATH\` istnieje)"
        echo '```'
    else
        echo "*tokei nie jest zainstalowane*"
    fi
    echo ""
    echo "---"
    echo ""

    # ── 5. PROCESY ROZSZERZONE ──
    echo "## 5. Procesy rozszerzone"
    echo ""
    if command -v ps &>/dev/null; then
        echo "### Top 10 procesów — CPU"
        echo '```'
        ps aux --sort=-%cpu 2>/dev/null | head -11 || echo "ps: niedostępne"
        echo '```'
        echo ""
        echo "### Top 10 procesów — RAM"
        echo '```'
        ps aux --sort=-%mem 2>/dev/null | head -11 || echo "ps: niedostępne"
        echo '```'
        echo ""
        echo "### Procesy zombie"
        echo '```'
        zombie_count=$(ps aux 2>/dev/null | grep -c ' Z ' || echo "0")
        echo "Liczba procesów zombie: $zombie_count"
        if [ "$zombie_count" -gt 0 ]; then
            ps aux 2>/dev/null | grep ' Z ' || echo "Brak szczegółów"
        fi
        echo '```'
        echo ""
    fi
    echo "### Autostart aplikacji (systemd --user)"
    echo '```'
    systemctl --user list-unit-files --type=service --state=enabled 2>/dev/null | grep enabled || echo "Brak włączonych usług użytkownika"
    echo '```'
    echo ""
    echo "---"
    echo ""

    # ── 6. NARZĘDZIA DEWELOPERSKIE ──
    echo "## 6. Narzędzia deweloperskie"
    echo ""
    echo "### Języki programowania"
    echo ""
    echo "| Narzędzie | Wersja |"
    echo "|-----------|--------|"
    for tool in python3 node rustc java javac ruby perl lua; do
        if command -v "$tool" &>/dev/null; then
            ver=$("$tool" --version 2>&1 | head -1)
            echo "| $tool | $ver |"
        fi
    done
    # go używa "go version" zamiast "go --version"
    if command -v go &>/dev/null; then
        ver=$(go version 2>&1 | head -1)
        echo "| go | $ver |"
    fi
    echo ""
    echo "### Narzędzia CLI"
    echo ""
    echo "| Narzędzie | Wersja |"
    echo "|-----------|--------|"
    for tool in jq fzf rg bat fd eza zoxide delta starship tmux htop btop atuin zsh fish; do
        if command -v "$tool" &>/dev/null; then
            ver=$("$tool" --version 2>&1 | head -1)
            echo "| $tool | $ver |"
        fi
    done
    echo ""
    echo "---"
    echo ""

    # ── 7. VSCODE/CURSOR EXTENSIONS ──
    echo "## 7. VSCode / Cursor — rozszerzenia"
    echo ""
    if command -v cursor &>/dev/null; then
        echo "### Cursor extensions"
        echo '```'
        cursor --list-extensions 2>/dev/null || echo "cursor: nie udało się pobrać listy"
        echo '```'
    elif command -v code &>/dev/null; then
        echo "### VSCode extensions"
        echo '```'
        code --list-extensions 2>/dev/null || echo "code: nie udało się pobrać listy"
        echo '```'
    else
        echo "*Ani code ani cursor nie znalezione*"
    fi
    echo ""
    echo "---"
    echo ""

    # ── 8. GIT CONFIG ──
    echo "## 8. Git config"
    echo ""
    echo '```gitconfig'
    git config --global --list 2>/dev/null || echo "git config: brak konfiguracji"
    echo '```'
    echo ""
    echo "---"
    echo ""

    # ── 9. FIREFOX ──
    echo "## 9. Firefox"
    echo ""
    echo "Szczegóły profilu, **lista rozszerzeń**, **zakładki** oraz **konto synchronizacji Firefox** są zbierane w pliku **extras.md** (skrypt \`manifest-4-extras.sh\`), aby nie duplikować danych i utrzymać varia.md w czytelnej postaci."
    echo ""
    echo "---"
    echo ""

    # ── 10. KONTA I INTEGRACJE ──
    echo "## 10. Konta i integracje"
    echo ""
    echo "### Klucze SSH publiczne"
    echo '```'
    if [ -d "$HOME_DIR/.ssh" ]; then
        cat "$HOME_DIR/.ssh"/*.pub 2>/dev/null || echo "Brak kluczy SSH publicznych"
    else
        echo "Katalog .ssh nie istnieje"
    fi
    echo '```'
    echo ""
    if command -v gpg &>/dev/null; then
        echo "### GPG keys"
        echo '```'
        gpg --list-keys --keyid-format=long 2>/dev/null || echo "GPG: brak kluczy lub błąd"
        echo '```'
        echo ""
    fi
    echo "### Git user/email"
    echo '```'
    git_user=$(git config --global user.name 2>/dev/null || echo "N/A")
    git_email=$(git config --global user.email 2>/dev/null || echo "N/A")
    echo "user.name: $git_user"
    echo "user.email: $git_email"
    echo '```'
    echo ""
    echo "---"
    echo ""

    # ── 11. USŁUGI UŻYTKOWNIKA SYSTEMD ──
    echo "## 11. Usługi użytkownika (systemd --user)"
    echo ""
    echo '```'
    systemctl --user list-units --no-pager 2>/dev/null || echo "systemctl --user: brak dostępu"
    echo '```'
    echo ""
    echo "---"
    echo "*Wygenerowano: $(date '+%Y-%m-%d %H:%M:%S')*"
} > varia.md

echo "Plik varia.md wygenerowany pomyślnie!"
