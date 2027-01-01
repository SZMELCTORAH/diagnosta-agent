#!/bin/bash

# Skrypt generujący manifest systemowy
# Generuje jeden plik manifest.md ze wszystkimi informacjami o systemie
#
# STATUS: DZIAŁA - wszystkie funkcje zaimplementowane i przetestowane
# WERSJA: 0.2.0
#
# UŻYCIE:
#   bash manifest-1-system.sh
#   → generuje manifest.md w bieżącym katalogu
#
# WYMAGANIA:
#   - common.sh (source'owany)
#   - sudo (dla rpm-ostree status, firewall-cmd)
#   - Opcjonalnie: flatpak, cargo, podman, distrobox, toolbox, procs, nmcli
#
# SEKCJE:
# 1. Pakiety (rpm-ostree, flatpak, cargo, uv pip, pnpm, podman, distrobox, toolbox)
# 2. Informacje systemowe (hostnamectl, timedatectl, localectl)
# 3. systemctl (status, list-units, list-sockets, szczegółowe właściwości)
# 4. Procesy i zmienne środowiskowe (top 40 procesów w tabeli markdown, env)
# 5. Sieć podstawowa (ip, routing, DNS, firewall, nmcli)
# 6. Czas logowania (systemd-analyze)
# 7. Logi i swap (journalctl, swapon, free)
#
# UWAGI:
#   - Sekrety w zmiennych środowiskowych są automatycznie filtrowane
#   - Brakujące narzędzia są pomijane z komunikatem
#   - HOME_DIR pochodzi z common.sh

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

echo "Generowanie manifestu systemowego..."

{
    echo "# MANIFEST SYSTEMOWY"
    echo ""

    # ── 1. PAKIETY ──
    echo "## Pakiety"
    echo ""
    echo "### rpm-ostree status"
    echo '```'
    sudo rpm-ostree status
    echo '```'
    echo ""
    if command -v rpm-ostree &>/dev/null; then
        echo "### rpm-ostree status --json"
        echo '```json'
        sudo rpm-ostree status --json 2>/dev/null || echo "rpm-ostree --json: niedostępne"
        echo '```'
        echo ""
    fi
    echo "### flatpak list"
    echo '```'
    flatpak list 2>/dev/null || echo "flatpak nie jest dostępne"
    echo '```'
    echo ""
    if command -v flatpak &>/dev/null; then
        echo "### flatpak list --columns=application,version,origin"
        echo '```'
        flatpak list --columns=application,version,origin 2>/dev/null || echo "flatpak --columns: niedostępne"
        echo '```'
        echo ""
    fi
    echo ""
    echo "### cargo install --list"
    echo '```'
    cargo install --list 2>/dev/null || echo "cargo nie jest dostępne"
    echo '```'
    echo ""
    echo "### uv pip list"
    echo '```'
    uv pip list 2>/dev/null || echo "uv nie jest dostępne"
    echo '```'
    echo ""
    echo "### pnpm list -g"
    echo '```'
    pnpm list -g 2>/dev/null || echo "pnpm nie jest dostępne"
    echo '```'
    echo ""
    echo "### podman info"
    echo '```'
    podman info 2>/dev/null || echo "podman nie jest dostępne"
    echo '```'
    echo ""
    echo "### distrobox ls"
    echo '```'
    distrobox ls 2>/dev/null || echo "distrobox nie jest dostępne"
    echo '```'
    echo ""
    echo "### toolbox list"
    echo '```'
    toolbox list 2>/dev/null || echo "toolbox nie jest dostępne"
    echo '```'
    echo ""
    echo "---"
    echo ""

    # ── 2. INFORMACJE SYSTEMOWE ──
    echo "## Informacje systemowe"
    echo ""
    echo "### hostnamectl"
    echo '```'
    hostnamectl
    echo '```'
    echo ""
    echo "### timedatectl"
    echo '```'
    timedatectl
    echo '```'
    echo ""
    echo "### localectl"
    echo '```'
    localectl
    echo '```'
    echo ""
    echo "---"
    echo ""

    # ── 3. SYSTEMCTL ──
    echo "## Systemctl"
    echo ""
    echo "### systemctl status"
    echo '```'
    systemctl status --no-pager
    echo '```'
    echo ""
    echo "### systemctl list-units"
    echo '```'
    systemctl list-units --no-pager
    echo '```'
    echo ""
    echo "### systemctl list-sockets"
    echo '```'
    systemctl list-sockets --no-pager
    echo '```'
    echo ""
    echo "### Szczegółowe właściwości jednostek systemd"
    echo ""
    echo "| Jednostka | LoadState | ActiveState | UnitFileState | DropInPaths | SourcePath | LimitNOFILE | LimitNPROC | SELinuxContext |"
    echo "|-----------|-----------|-------------|---------------|-------------|------------|-------------|------------|----------------|"
    systemctl list-units --no-pager --type=service --state=active 2>/dev/null | awk 'NR>1 && NF>0 {print $1}' | head -20 | while read -r unit; do
        if [ -n "$unit" ]; then
            id=$(systemctl show -p Id --value "$unit" 2>/dev/null || echo "N/A")
            load=$(systemctl show -p LoadState --value "$unit" 2>/dev/null || echo "N/A")
            active=$(systemctl show -p ActiveState --value "$unit" 2>/dev/null || echo "N/A")
            file_state=$(systemctl show -p UnitFileState --value "$unit" 2>/dev/null || echo "N/A")
            dropins=$(systemctl show -p DropInPaths --value "$unit" 2>/dev/null | tr '\n' ';' | head -c 50 || echo "N/A")
            source=$(systemctl show -p SourcePath --value "$unit" 2>/dev/null | head -c 50 || echo "N/A")
            limit_nofile=$(systemctl show -p LimitNOFILE --value "$unit" 2>/dev/null || echo "N/A")
            limit_nproc=$(systemctl show -p LimitNPROC --value "$unit" 2>/dev/null || echo "N/A")
            selinux=$(systemctl show -p SELinuxContext --value "$unit" 2>/dev/null | head -c 30 || echo "N/A")
            printf "| %s | %s | %s | %s | %s | %s | %s | %s | %s |\n" "$id" "$load" "$active" "$file_state" "$dropins" "$source" "$limit_nofile" "$limit_nproc" "$selinux"
        fi
    done
    echo ""
    echo "### Zmienne środowiskowe jednostek (przykłady)"
    echo ""
    systemctl list-units --no-pager --type=service --state=active 2>/dev/null | awk 'NR>1 && NF>0 {print $1}' | head -10 | while read -r unit; do
        if [ -n "$unit" ]; then
            env_vars=$(systemctl show -p Environment --value "$unit" 2>/dev/null)
            env_files=$(systemctl show -p EnvironmentFiles --value "$unit" 2>/dev/null)
            if [ -n "$env_vars" ] || [ -n "$env_files" ]; then
                echo "#### $unit"
                if [ -n "$env_vars" ]; then
                    echo "Environment:"
                    echo '```'
                    echo "$env_vars" | grep -v -iE "KEY|TOKEN|SECRET|PASSWORD|PASS|CRED|AUTH" || echo "(filtrowane sekrety)"
                    echo '```'
                fi
                if [ -n "$env_files" ]; then
                    echo "EnvironmentFiles:"
                    echo '```'
                    echo "$env_files"
                    echo '```'
                fi
                echo ""
            fi
        fi
    done
    echo "---"
    echo ""

    # ── 4. PROCESY I ZMIENNE ŚRODOWISKOWE ──
    echo "## Procesy i zmienne środowiskowe"
    echo ""
    echo "### Top 40 procesów (sortowane po pamięci)"
    echo ""
    echo "| PID | CPU [%] | MEM [%] | Command |"
    echo "|-----|---------|---------|---------|"
    if command -v procs &>/dev/null; then
        procs --sortd mem --no-header | head -n 40 | awk '{
            pid = $1
            cpu = $4
            mem = $5
            cmd = ""
            for (i = 9; i <= NF; i++) {
                if (i > 9) cmd = cmd " "
                cmd = cmd $i
            }
            if (cmd != "") {
                first_space = index(cmd, " ")
                path_part = cmd
                args_part = ""
                if (first_space > 0) {
                    path_part = substr(cmd, 1, first_space - 1)
                    args_part = substr(cmd, first_space)
                }
                last_slash = 0
                for (i = length(path_part); i > 0; i--) {
                    if (substr(path_part, i, 1) == "/") {
                        last_slash = i
                        break
                    }
                }
                if (last_slash > 0) {
                    path_part = substr(path_part, last_slash + 1)
                }
                cmd = path_part args_part
                if (length(cmd) > 80) {
                    cmd = substr(cmd, 1, 77) "..."
                }
            }
            printf "| %-6s | %-7s | %-7s | %s |\n", pid, cpu, mem, cmd
        }'
    elif command -v ps &>/dev/null; then
        # Fallback na ps aux jeśli procs nie jest dostępne
        ps aux --sort=-%mem | head -n 41 | tail -n 40 | awk '{
            pid = $2
            cpu = $3
            mem = $4
            cmd = ""
            for (i = 11; i <= NF; i++) {
                if (i > 11) cmd = cmd " "
                cmd = cmd $i
            }
            if (length(cmd) > 80) {
                cmd = substr(cmd, 1, 77) "..."
            }
            printf "| %-6s | %-7s | %-7s | %s |\n", pid, cpu, mem, cmd
        }'
    else
        echo "| N/A | N/A | N/A | Brak narzędzi do wyświetlenia procesów (procs/ps) |"
    fi
    echo ""
    echo "---"
    echo ""
    echo "### Zmienne środowiskowe"
    echo '```'
    env | grep -v -iE "KEY|TOKEN|SECRET|PASSWORD|PASS|CRED|AUTH|API_KEY|PRIVATE|PRIV_KEY" | sort
    echo '```'
    echo ""
    echo "---"
    echo ""

    # ── 5. SIEĆ PODSTAWOWA ──
    echo "## Sieć podstawowa"
    echo ""
    if command -v ip &>/dev/null; then
        echo "### ip addr"
        echo '```'
        ip addr 2>/dev/null || echo "ip addr: niedostępne"
        echo '```'
        echo ""
        echo "### ip route"
        echo '```'
        ip route 2>/dev/null || echo "ip route: niedostępne"
        echo '```'
        echo ""
    fi
    if command -v resolvectl &>/dev/null; then
        echo "### resolvectl status"
        echo '```'
        resolvectl status 2>/dev/null || echo "resolvectl: niedostępne"
        echo '```'
        echo ""
    fi
    if systemctl is-active --quiet firewalld 2>/dev/null; then
        echo "### firewall-cmd --list-all"
        echo '```'
        sudo firewall-cmd --list-all 2>/dev/null || echo "firewall-cmd: niedostępne"
        echo '```'
        echo ""
    fi
    if command -v nmcli &>/dev/null; then
        echo "### nmcli connection show"
        echo '```'
        nmcli connection show 2>/dev/null || echo "nmcli: niedostępne"
        echo '```'
        echo ""
    fi
    echo "---"
    echo ""

    # ── 6. CZAS LOGOWANIA ──
    echo "## Czas logowania"
    echo ""
    echo "### systemd-analyze"
    echo '```'
    systemd-analyze
    echo '```'
    echo ""
    echo "### systemd-analyze critical-chain"
    echo '```'
    systemd-analyze critical-chain --no-pager 2>/dev/null || echo "systemd-analyze critical-chain: niedostępne"
    echo '```'
    echo ""
    echo "### systemd-analyze has-tpm2"
    echo '```'
    systemd-analyze has-tpm2
    echo '```'
    echo ""
    echo "---"
    echo ""

    # ── 7. LOGI I SWAP/ZRAM ──
    echo "## Logi i swap/ZRAM"
    echo ""
    echo "### Ostatnie 200 wpisów z dziennika systemowego"
    echo '```'
    journalctl -n 200 --no-pager
    echo '```'
    echo ""
    echo "---"
    echo ""
    echo "### Ostatnie błędy (priority >= 3)"
    echo '```'
    journalctl -p err -n 50 --no-pager 2>/dev/null || echo "Brak błędów lub brak dostępu"
    echo '```'
    echo ""
    echo "---"
    echo ""
    echo "### Ostatnie ostrzeżenia (priority >= 4)"
    echo '```'
    journalctl -p warning -n 50 --no-pager 2>/dev/null || echo "Brak ostrzeżeń lub brak dostępu"
    echo '```'
    echo ""
    echo "---"
    echo ""
    echo "### Informacje o swap/ZRAM"
    echo ""
    echo "#### swapon --show"
    echo '```'
    swapon --show
    echo '```'
    echo ""
    echo "#### free -h"
    echo '```'
    free -h
    echo '```'
    echo ""
    echo "---"
    echo "*Wygenerowano: $(date '+%Y-%m-%d %H:%M:%S')*"

} > manifest.md

echo "Manifest wygenerowany pomyślnie!"
echo "Plik: manifest.md"
