#!/usr/bin/env bash
# setup.sh — bootstrap skilla diagnosta na nowej maszynie / nowej instancji CLI.
#
# UŻYCIE:
#   bash scripts/setup.sh          # audyt kompletności + środowiska; NICZEGO nie zmienia
#   bash scripts/setup.sh --init   # dodatkowo zakłada TRYBY (OFF/OFF/OFF, tryb 600)
#
# Raportuje:
#   1. Kompletność plików skilla
#   2. Środowisko (dystrybucja, immutable, HOME, pulpit)
#   3. Dostępność narzędzi (wymagane i opcjonalne)
#   4. Przełączniki bezpieczeństwa (TRYBY) i hooki
#   5. Kroki do wykonania dalej
#
# Po przeniesieniu na inną maszynę references/system-environment.md OPISUJE STARĄ MASZYNĘ —
# setup wykrywa rozjazd i każe go przepisać na podstawie świeżego manifestu.

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
INIT=0
[[ "${1:-}" == "--init" ]] && INIT=1

ok()   { echo "  [OK]   $*"; }
warn() { echo "  [!!]   $*"; }
info() { echo "  [i]    $*"; }

echo "=== DIAGNOSTA SETUP — $(date '+%Y-%m-%d %H:%M') ==="
echo "Katalog skilla: $SKILL_DIR"
echo ""

# ── 1. Kompletność skilla ──
echo "## 1. Kompletność plików skilla"
MISSING=0
for f in SKILL.md README.md META-LOG.md .gitignore \
         scripts/tryby.sh scripts/common.sh scripts/new_case.sh scripts/rozpocznij-sesje.sh \
         scripts/manifest-all.sh scripts/manifest-1-system.sh scripts/manifest-2-dotfiles.sh \
         scripts/manifest-3-varia.sh scripts/manifest-4-extras.sh scripts/manifest-diff.sh \
         scripts/szablon-fix.sh scripts/stan-sesji.sh scripts/baseline.sh scripts/lib-status.sh \
         scripts/status.sh scripts/normalize-cases.sh scripts/doctor.sh scripts/backup-cases.sh \
         scripts/lint.sh scripts/sweep-wine.sh scripts/zbierz-logi.sh scripts/list_cases.sh \
         hooks/rdzen.sh hooks/session-start.sh hooks/pretooluse-karta.sh \
         hooks/stop-domkniecie.sh hooks/guard-ustawienia.sh hooks/komendy.py tests/test-skrypty.sh \
         references/system-environment.md references/zrodla-risercz.md \
         references/tryb-diagnostyka.md references/antywzorce.md references/multiproblem.md \
         references/pierwsza-pomoc.md references/setup-i-narzedzia.md \
         references/tryby-bezpieczenstwa.md references/ekonomia-sesji.md \
         references/metodologia-riserczu.md references/skrypty-naprawcze.md; do
    if [ -e "$SKILL_DIR/$f" ]; then
        ok "$f"
    else
        warn "BRAK: $f"
        MISSING=1
    fi
done
if [ -d "$SKILL_DIR/CASES" ]; then
    ok "CASES/ ($(find "$SKILL_DIR/CASES" -mindepth 1 -maxdepth 1 -type d | wc -l) przypadków)"
else
    warn "BRAK katalogu CASES/ — utworzyć i założyć przypadek 'fedora' (new_case.sh)"
    MISSING=1
fi
echo ""

# ── 2. Wykrycie środowiska ──
echo "## 2. Środowisko tej maszyny"
if [ -f /etc/os-release ]; then
    . /etc/os-release
    info "OS: ${PRETTY_NAME:-${NAME:-nieznany}} (ID=${ID:-?}, VARIANT_ID=${VARIANT_ID:-?})"
else
    warn "Brak /etc/os-release"
fi
info "Kernel: $(uname -r)"
if command -v rpm-ostree &>/dev/null || [ -d /ostree ]; then
    info "System IMMUTABLE (ostree/rpm-ostree obecne) — instalacje: Flatpak/rpm-ostree/distrobox"
else
    warn "Brak rpm-ostree — to NIE jest system Atomic; zweryfikować założenia w system-environment.md"
fi
if [ -L /home ]; then
    info "/home → $(readlink /home) (symlink, typowe dla Fedora Atomic)"
else
    info "/home jest zwykłym katalogiem"
fi
info "Powłoka użytkownika: ${SHELL:-nieznana}"
info "Pulpit: ${XDG_CURRENT_DESKTOP:-nieznany} (sesja: ${XDG_SESSION_TYPE:-?})"
info "Użytkownik/HOME: $(id -un) / $HOME"

ENV_MD="$SKILL_DIR/references/system-environment.md"
if [ -f "$ENV_MD" ]; then
    MODEL="$(cat /sys/class/dmi/id/product_name 2>/dev/null)"
    OPISANY="$(grep -m1 -oP '^<!-- maszyna: \K.*(?= -->)' "$ENV_MD")"
    if [ -n "$MODEL" ] && [ "$MODEL" = "$OPISANY" ]; then
        ok "system-environment.md opisuje tę maszynę ($MODEL)"
    else
        warn "system-environment.md opisuje „${OPISANY:-nieoznaczoną}”, a ta maszyna to „${MODEL:-?}” — przepisać i ustawić linię <!-- maszyna: … -->"
    fi
fi
echo ""

# ── 3. Narzędzia ──
echo "## 3. Narzędzia wymagane/używane przez skill"
echo "  Wymagane:"
for t in bash git curl python3 findmnt tar; do
    command -v "$t" &>/dev/null && ok "$t ($(command -v "$t"))" || warn "BRAK: $t"
done
echo "  Opcjonalne (braki = pominięte sekcje):"
for t in shellcheck flatpak rpm-ostree jq 7z gh procs macchina dust tokei nmcli firewall-cmd \
         kwallet-query fc-list gsettings dejsonlz4 restic; do
    command -v "$t" &>/dev/null && ok "$t" || info "brak: $t"
done
echo ""

# ── 4. Przełączniki i hooki ──
echo "## 4. Przełączniki bezpieczeństwa i hooki"
if [ -f "$SKILL_DIR/TRYBY" ]; then
    ok "TRYBY: $(bash "$SKILL_DIR/scripts/tryby.sh" 2>/dev/null)"
    [ "$(stat -c %a "$SKILL_DIR/TRYBY")" = "600" ] && ok "uprawnienia 600" || warn "oczekiwano 600: chmod 600 TRYBY"
elif [ "$INIT" = "1" ]; then
    bash "$SKILL_DIR/scripts/tryby.sh" --ensure && ok "TRYBY utworzony (OFF/OFF/OFF)"
else
    warn "brak pliku TRYBY — utworzyć: bash scripts/tryby.sh --ensure (albo setup.sh --init)"
fi

HOOKI=0
for h in "$HOME/.vibe/hooks.toml" "$SKILL_DIR/../../.vibe/hooks.toml" ".vibe/hooks.toml"; do
    [ -f "$h" ] || continue
    n="$(grep -c '^name = "diagnosta-' "$h" 2>/dev/null || echo 0)"
    [ "$n" -gt 0 ] && { ok "$h: wpisów diagnosta: $n"; HOOKI=$((HOOKI+n)); }
done
if [ "$HOOKI" -eq 0 ]; then
    warn 'hooki niezainstalowane — wpisy w ~/.vibe/hooks.toml: patrz SKILL.md, sekcja „Bramka sesji i hooki”'
else
    [ "$HOOKI" -ge 5 ] || warn "oczekiwano 5 wpisów diagnosta, jest $HOOKI"
fi
echo ""

# ── 5. Co dalej ──
echo "## 5. Co dalej"
echo "  1. Świeży manifest: bash scripts/manifest-all.sh CASES/fedora/files/manifest-\$(date +%F)/"
echo "     (etapy z sudo uruchamia użytkownik przez prefiks '!')"
echo "  2. Na jego podstawie PRZEPISAĆ references/system-environment.md pod TĘ maszynę."
echo "  3. Jeśli brak CASES/fedora: scripts/new_case.sh fedora \"Przypadek-parasol systemu\"."
echo "  4. Zweryfikować, które CASES dotyczą tej maszyny — odnotować w ich status.md."
echo "  5. Migracja stanów: bash scripts/normalize-cases.sh --apply"
echo "  6. Kopia pamięci: bash scripts/backup-cases.sh --apply"
echo "  7. Bramka jakości: bash scripts/lint.sh && bash scripts/doctor.sh"
echo "  8. Dopisać wskaźnik do pamięci globalnej CLI, że skill i CASES istnieją."
echo ""
if [ "$MISSING" -eq 1 ]; then
    echo "WYNIK: NIEKOMPLETNY — uzupełnić braki z sekcji 1 przed użyciem skilla."
    exit 1
else
    echo "WYNIK: skill kompletny. Wykonać kroki z sekcji 5."
fi
