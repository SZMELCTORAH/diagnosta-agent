#!/bin/bash

# Skrypt generujący manifest - drugi etap
# Zbiera pliki konfiguracyjne (dotfiles) do appendixu
# Generuje plik appendix.md z treścią plików konfiguracyjnych
#
# STATUS: DZIAŁA - wszystkie funkcje zaimplementowane i przetestowane
# WERSJA: 0.1.0 (10/10)
#
# UŻYCIE:
#   bash manifest-2-dotfiles.sh
#   → generuje appendix.md w bieżącym katalogu
#
# WYMAGANIA:
#   - Brak specjalnych uprawnień (tylko odczyt plików użytkownika)
#   - Opcjonalnie: kwallet-query (dla sekcji kwallet)
#
# SEKCJE:
# 1. Pliki podstawowe (.bashrc, .zshrc, .profile, .gitconfig)
# 2. Pliki z .config (Claude Desktop, aichat config + roles)
# 3. Dodatkowe pliki (fish, starship, tmux, VSCode/Cursor settings)
# 4. Kwallet/Keyring (tylko nazwy wpisów, bez wartości)
#
# UWAGI:
#   - Funkcja dump_config() automatycznie obsługuje wiele ścieżek (fallback)
#   - Kwallet eksportuje tylko nazwy wpisów (bezpieczeństwo)
#   - HOME_DIR jest automatycznie wykrywany (fallback: /var/home/marcintora)

echo "Zbieranie plików konfiguracyjnych..."

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

{
    echo "# APPENDIX — PLIKI KONFIGURACYJNE"
    echo ""
    echo "## Pliki podstawowe z katalogu domowego"
    echo ""

    dump_config ".bashrc" "bash" "$HOME_DIR/.bashrc"
    dump_config ".zshrc" "zsh" "$HOME_DIR/.zshrc"
    dump_config ".profile" "bash" "$HOME_DIR/.profile"
    dump_config ".gitconfig" "gitconfig" "$HOME_DIR/.gitconfig"

    echo "---"
    echo ""
    echo "## Pliki konfiguracyjne z .config"
    echo ""

    dump_config "Claude Desktop Config" "json" \
        "$HOME_DIR/.config/Claude/claude_desktop_config.json" \
        "/var/home/marcintora/.config/Claude/claude_desktop_config.json"

    dump_config "aichat config.yaml" "yaml" \
        "$HOME_DIR/.config/aichat/config.yaml" \
        "/var/home/marcintora/.config/aichat/config.yaml"

    # aichat roles — iteracja po plikach
    AICHAT_ROLES=""
    for candidate in "$HOME_DIR/.config/aichat/roles" "/var/home/marcintora/.config/aichat/roles"; do
        if [ -d "$candidate" ]; then
            AICHAT_ROLES="$candidate"
            break
        fi
    done

    if [ -n "$AICHAT_ROLES" ]; then
        echo "### aichat roles"
        echo ""
        for role_file in "$AICHAT_ROLES"/*; do
            if [ -f "$role_file" ]; then
                echo "#### $(basename "$role_file")"
                echo ""
                echo '```yaml'
                cat "$role_file"
                echo '```'
                echo ""
            fi
        done
    else
        echo "### aichat roles"
        echo "*Katalog roles nie znaleziony*"
        echo ""
    fi

    echo "---"
    echo ""
    echo "## Dodatkowe pliki konfiguracyjne"
    echo ""

    if command -v fish &>/dev/null; then
        dump_config "fish config.fish" "fish" \
            "$HOME_DIR/.config/fish/config.fish" \
            "/var/home/marcintora/.config/fish/config.fish"
    fi

    if command -v starship &>/dev/null; then
        dump_config "starship.toml" "toml" \
            "$HOME_DIR/.config/starship.toml" \
            "/var/home/marcintora/.config/starship.toml"
    fi

    if command -v tmux &>/dev/null; then
        dump_config ".tmux.conf" "conf" \
            "$HOME_DIR/.tmux.conf" \
            "/var/home/marcintora/.tmux.conf"
    fi

    dump_config "VSCode settings.json" "json" \
        "$HOME_DIR/.config/Code/User/settings.json" \
        "/var/home/marcintora/.config/Code/User/settings.json"

    dump_config "Cursor settings.json" "json" \
        "$HOME_DIR/.config/Cursor/User/settings.json" \
        "/var/home/marcintora/.config/Cursor/User/settings.json"

    echo "---"
    echo ""
    echo "## Kwallet/Keyring (tylko nazwy wpisów)"
    echo ""

    if command -v kwallet-query &>/dev/null; then
        echo "### Lista walletów"
        echo '```'
        kwallet-query -l 2>/dev/null || echo "kwallet-query: niedostępne"
        echo '```'
        echo ""
        echo "### Wpisy w walletach (tylko nazwy)"
        echo ""
        kwallet-query -l 2>/dev/null | while read -r wallet; do
            if [ -n "$wallet" ]; then
                echo "#### Wallet: $wallet"
                echo '```'
                kwallet-query -f "$wallet" -l 2>/dev/null | awk '{print $1}' || echo "Brak wpisów"
                echo '```'
                echo ""
            fi
        done
    else
        echo "*kwallet-query nie jest dostępne*"
        echo ""
    fi

    echo "---"
    echo ""
    echo "## Pozostałe pliki konfiguracyjne"
    echo ""

    dump_config ".claude.json" "json" \
        "$HOME_DIR/.claude.json" \
        "/var/home/marcintora/.claude.json"

    echo "---"
    echo "*Wygenerowano: $(date '+%Y-%m-%d %H:%M:%S')*"
} > appendix.md

echo "Plik appendix.md wygenerowany pomyślnie!"
