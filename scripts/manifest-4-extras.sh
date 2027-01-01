#!/bin/bash

# Skrypt generujący manifest — etap 1.1+ (extras)
# Konfiguracje narzędzi AI, repozytoria RPM/DNF, Firefox, pulpit (jak Save Desktop, bez Flatpaków),
# Obsidian, Zed, konta synchronizacji edytorów oraz ściąga na twardą reinstalację.
# Generuje plik extras.md w bieżącym katalogu.
#
# WERSJA: 1.1.1
#
# UŻYCIE:
#   bash manifest-4-extras.sh
#
# WYMAGANIA:
#   - common.sh (source'owany — dump_config, dump_config_head, list_paths_under, HOME_DIR)
#   - Opcjonalnie: python3, jq, dejsonlz4
#
# UWAGI:
#   - Nie zrzuca plików zwykle zawierających sekrety (.env, .credentials.json itd.).
#   - Bardzo duże pliki (np. CLAUDE.md) są obcinane z informacją w nagłówku.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/common.sh"

echo "Generowanie extras.md (wersja 1.1)..."

# ── Funkcje lokalne (specyficzne dla extras) ──

# Firefox: konto Sync wyłącznie z prefs.js (bez signedInUser.json — zawiera tokeny)
ff_prefs_sync_lines() {
    local prefs="$1"
    if [ ! -f "$prefs" ]; then
        echo "(brak prefs.js)"
        return
    fi
    grep -E 'user_pref\("(services\.sync\.|identity\.fxaccounts)' "$prefs" 2>/dev/null \
        | grep -v 'lastSignedInUserHash\|telemetry\.sanitized' \
        | head -40 || true
}

# Katalogi .obsidian w vaultach — maxdepth + prune katalogów hałaśliwych
obsidian_find_vault_configs() {
    find "$HOME_DIR" -maxdepth 6 \
        \( -name node_modules -o -name .git -o -name .cache -o -name .venv \) -prune -o \
        -type d       -name '.obsidian' -print 2>/dev/null | head -20
}

# Firefox: zakładki — wyekstrahowane żeby zredukować zagnieżdżenie
ff_dump_bookmarks() {
    local profile_dir="$1"
    if [ -f "$profile_dir/places.sqlite" ]; then
        python3 - "$profile_dir/places.sqlite" <<'PY'
import sqlite3, sys
path = sys.argv[1]
try:
    con = sqlite3.connect(f"file:{path}?mode=ro", uri=True)
    q = """SELECT b.title, p.url FROM moz_bookmarks b
           JOIN moz_places p ON b.fk = p.id
           WHERE b.type = 1 AND p.url NOT LIKE 'place:%'
           ORDER BY COALESCE(b.title, ''), p.url"""
    for title, url in con.execute(q):
        t = (title or "").strip() or "(bez tytułu)"
        print(f"{t} | {url}")
    con.close()
except Exception as e:
    print("Błąd odczytu places.sqlite:", e)
PY
    elif [ -d "$profile_dir/bookmarkbackups" ] && command -v dejsonlz4 &>/dev/null; then
        local latest_bk
        latest_bk=$(ls -t "$profile_dir/bookmarkbackups/"*.jsonlz4 2>/dev/null | head -1)
        if [ -n "$latest_bk" ]; then
            echo "Źródło: $(basename "$latest_bk")"
            dejsonlz4 "$latest_bk" 2>/dev/null | python3 -c "
import sys, json
data = json.load(sys.stdin)
def show(node, depth=0):
    if node.get('type') == 'text/x-moz-place':
        print('  ' * depth + '- ' + (node.get('title') or '') + ' | ' + (node.get('uri') or ''))
    for ch in node.get('children', []):
        if ch.get('type') == 'text/x-moz-place-container':
            print('  ' * depth + '# ' + (ch.get('title') or ''))
        show(ch, depth + (1 if ch.get('type') == 'text/x-moz-place-container' else 0))
show(data)
" 2>/dev/null || echo "Nie udało się sparsować kopii zakładek."
        else
            echo "(brak kopii .jsonlz4)"
        fi
    else
        echo "(brak places.sqlite i znanego fallbacku dejsonlz4)"
    fi
}

# ── Generowanie extras.md ──

{
    echo "# EXTRAS — MANIFEST 1.1 (AI, RPM, Firefox, pulpit, Obsidian, Zed, reinstalacja)"
    echo ""
    echo "Wygenerowano: $(date '+%Y-%m-%d %H:%M:%S') · host: $(hostname 2>/dev/null || hostnamectl --hostname 2>/dev/null || echo nieznany)"
    echo ""
    echo "---"
    echo ""

    echo "## Repozytoria i źródła pakietów (RPM / DNF / ostree)"
    echo ""

    echo "### Pliki w /etc/yum.repos.d/"
    echo ""
    if [ -d /etc/yum.repos.d ]; then
        echo '```'
        ls -la /etc/yum.repos.d/ 2>/dev/null || echo "brak listingu"
        echo '```'
        echo ""
        _saved_nullglob=$(shopt -p nullglob)
        shopt -s nullglob
        for repo in /etc/yum.repos.d/*.repo; do
            echo "#### $(basename "$repo")"
            echo ""
            echo '```ini'
            cat "$repo" 2>/dev/null || echo "(odczyt niemożliwy)"
            echo '```'
            echo ""
        done
        eval "$_saved_nullglob"
    else
        echo "*Brak katalogu /etc/yum.repos.d*"
        echo ""
    fi

    echo "### dnf repolist (jeśli dostępne)"
    echo ""
    echo '```'
    if command -v dnf &>/dev/null; then
        dnf repolist all 2>/dev/null || dnf repolist 2>/dev/null || echo "dnf: błąd"
    elif command -v dnf5 &>/dev/null; then
        dnf5 repolist all 2>/dev/null || dnf5 repolist 2>/dev/null || echo "dnf5: błąd"
    else
        echo "(dnf/dnf5 nie znaleziono w PATH — typowe dla minimalnego środowiska lub obrazu kontenera)"
    fi
    echo '```'
    echo ""

    echo "### rpm-ostree — status (wymaga często sudo)"
    echo ""
    echo '```'
    if command -v rpm-ostree &>/dev/null; then
        sudo rpm-ostree status 2>/dev/null || rpm-ostree status 2>/dev/null || echo "rpm-ostree status: brak uprawnień lub błąd"
    else
        echo "rpm-ostree nie zainstalowane"
    fi
    echo '```'
    echo ""

    echo "### Zainstalowane pakiety rpm dla repozytiów systemowych (skrót)"
    echo ""
    echo '```'
    rpm -qa 'fedora-repos*' 'rpmfusion-*-release' 'google-chrome*' 'brave-browser*' 2>/dev/null | LC_ALL=C sort | head -80
    echo '```'
    echo ""

    echo "---"
    echo ""

    echo "## Mistral Vibe (\`~/.vibe\`)"
    echo ""
    dump_config "vibe — config.toml" "toml" "$HOME_DIR/.vibe/config.toml"
    dump_config "vibe — trusted_folders.toml" "toml" "$HOME_DIR/.vibe/trusted_folders.toml"
    echo "### vibe — .env"
    echo ""
    if [ -f "$HOME_DIR/.vibe/.env" ]; then
        echo "*Pominięto zrzut \`.env\` (sekrety). Po reinstalacji odtwórz zmienne ręcznie lub z menedżera haseł.*"
    else
        echo "*Brak pliku .env*"
    fi
    echo ""

    echo "---"
    echo ""

    echo "## Mistral Code / IDE (\`~/.mistralcode\`)"
    echo ""
    dump_config "mistralcode — config.json" "json" "$HOME_DIR/.mistralcode/config.json"
    dump_config "mistralcode — .mistralcoderc.json" "json" "$HOME_DIR/.mistralcode/.mistralcoderc.json"
    dump_config "mistralcode — .mistralcodeignore" "gitignore" "$HOME_DIR/.mistralcode/.mistralcodeignore"

    echo "---"
    echo ""

    echo "## Claude Code (\`~/.claude\`)"
    echo ""
    dump_config "Claude Code — settings.json" "json" "$HOME_DIR/.claude/settings.json"
    dump_config "Claude Code — settings.local.json" "json" "$HOME_DIR/.claude/settings.local.json"
    dump_config_head "Claude Code — CLAUDE.md (pamięć globalna)" "markdown" 400 "$HOME_DIR/.claude/CLAUDE.md"
    dump_config "Claude Code — known_marketplaces.json" "json" "$HOME_DIR/.claude/plugins/known_marketplaces.json"
    dump_config "Claude Code — installed_plugins.json" "json" "$HOME_DIR/.claude/plugins/installed_plugins.json"

    echo "### Claude Code — pliki uwierzytelniające"
    echo ""
    echo "*\`.credentials.json\` i podobne pliki z tokenami są celowo pomijane. Odtworzenie logowania po reinstalacji: ponowne \`claude login\` / konfiguracja OAuth według dokumentacji.*"
    echo ""

    list_paths_under "Claude Code — drzewo \`commands\` (maxdepth 4)" "$HOME_DIR/.claude/commands" 4
    list_paths_under "Claude Code — drzewo \`skills\` (maxdepth 4)" "$HOME_DIR/.claude/skills" 4
    echo "### Claude Code — struktura \`plugins\` (pominięto katalog \`cache\`)"
    echo ""
    if [ -d "$HOME_DIR/.claude/plugins" ]; then
        echo '```'
        find "$HOME_DIR/.claude/plugins" \( -path '*/cache' -o -path '*/cache/*' \) -prune -o -print 2>/dev/null | LC_ALL=C sort | head -400
        echo '```'
        echo ""
    else
        echo "*Katalog \`~/.claude/plugins\` nie istnieje*"
        echo ""
    fi

    echo "---"
    echo ""

    echo "## Cursor"
    echo ""
    dump_config "Cursor — User/settings.json" "json" "$HOME_DIR/.config/Cursor/User/settings.json"
    dump_config "Cursor — User/keybindings.json" "json" "$HOME_DIR/.config/Cursor/User/keybindings.json"
    dump_config "Cursor — argv.json (\`~/.cursor\`)" "json" "$HOME_DIR/.cursor/argv.json"
    echo "### Cursor — lista rozszerzeń (CLI)"
    echo ""
    echo '```'
    if command -v cursor &>/dev/null; then
        cursor --list-extensions 2>/dev/null || echo "cursor --list-extensions: błąd"
    else
        echo "(binarka \`cursor\` nie w PATH)"
    fi
    echo '```'
    echo ""

    echo "### Cursor — konto / synchronizacja (tylko identyfikator)"
    echo ""
    echo '```'
    python3 - <<'PY' 2>/dev/null || echo "(python3: błąd odczytu state.vscdb)"
import os, sqlite3
home = os.path.expanduser("~")
db = os.path.join(home, ".config/Cursor/User/globalStorage/state.vscdb")
if not os.path.isfile(db):
    print("Brak pliku state.vscdb dla Cursor.")
else:
    con = sqlite3.connect(f"file:{db}?mode=ro", uri=True)
    try:
        def one(k):
            row = con.execute("SELECT value FROM ItemTable WHERE key=?", (k,)).fetchone()
            return row[0] if row else None
        email = one("cursorAuth/cachedEmail")
        su = one("cursorAuth/cachedSignUpType")
        print("Plik:", db)
        print("cursorAuth/cachedEmail:", email or "(brak)")
        print("cursorAuth/cachedSignUpType:", su or "(brak)")
        raw = one("cursorAuth/accessToken")
        print("cursorAuth/accessToken:", "(obecny — wartość pominięta)" if raw else "(brak)")
    finally:
        con.close()
PY
    echo '```'
    echo ""

    echo "### Visual Studio Code — konto / synchronizacja (tylko identyfikator)"
    echo ""
    echo '```'
    python3 - <<'PY' 2>/dev/null || echo "(python3: błąd)"
import os, sqlite3
home = os.path.expanduser("~")
candidates = [
    os.path.join(home, ".config/Code/User/globalStorage/state.vscdb"),
    os.path.join(home, ".config/VSCodium/User/globalStorage/state.vscdb"),
]
db = next((p for p in candidates if os.path.isfile(p)), None)
if not db:
    print("Brak pliku state.vscdb dla VS Code / VSCodium (edytor może nie być używany).")
else:
    con = sqlite3.connect(f"file:{db}?mode=ro", uri=True)
    print("Plik:", db)
    interesting = []
    for (key,) in con.execute("SELECT key FROM ItemTable"):
        kl = key.lower()
        if any(s in kl for s in ("auth", "account", "login", "github", "microsoft")):
            interesting.append(key)
    for key in sorted(set(interesting))[:80]:
        val = con.execute("SELECT value FROM ItemTable WHERE key=?", (key,)).fetchone()
        if not val:
            continue
        v = val[0]
        if isinstance(v, bytes):
            try:
                v = v.decode("utf-8", "replace")
            except Exception:
                v = str(v)
        if len(v) > 220:
            v = v[:220] + "…"
        if any(s in key.lower() for s in ("token", "secret", "password", "accesstoken", "refreshtoken")):
            v = "(wartość wrażliwa — pominięta)"
        print(f"{key}: {v}")
    con.close()
PY
    echo '```'
    echo ""
    echo "*Jeśli lista jest pusta, konto nie jest zapisane w bazie lub używasz wyłącznie Cursor (patrz wyżej).*"
    echo ""

    echo "---"
    echo ""

    echo "## Google Antigravity"
    echo ""
    dump_config "Antigravity — User/settings.json" "json" "$HOME_DIR/.config/Antigravity/User/settings.json"
    echo "### Antigravity — languagepacks.json (krótki)"
    echo ""
    if [ -f "$HOME_DIR/.config/Antigravity/languagepacks.json" ]; then
        echo '```json'
        cat "$HOME_DIR/.config/Antigravity/languagepacks.json"
        echo '```'
    else
        echo "*Brak pliku*"
    fi
    echo ""

    echo "---"
    echo ""

    echo "## Obsidian — konfiguracja globalna i pluginy (vaulty)"
    echo ""
    echo "### Aplikacja — katalog konfiguracji (natywna instalacja)"
    echo ""
    OBS_CFG="$HOME_DIR/.config/obsidian"
    if [ -d "$OBS_CFG" ]; then
        echo '```'
        ls -la "$OBS_CFG" 2>/dev/null
        echo '```'
        echo ""
        for obs_f in id.json obsidian.json; do
            if [ -f "$OBS_CFG/$obs_f" ]; then
                dump_config_head "Obsidian — .config/obsidian/$obs_f" "json" 200 "$OBS_CFG/$obs_f"
            fi
        done
    else
        echo "*Brak \`~/.config/obsidian\` (np. wyłącznie Flatpak — patrz niżej)*"
        echo ""
    fi

    echo "### Aplikacja — Flatpak (md.obsidian.Obsidian)"
    echo ""
    OBS_FP="$HOME_DIR/.var/app/md.obsidian.Obsidian/config/obsidian"
    if [ -d "$OBS_FP" ]; then
        echo '```'
        ls -la "$OBS_FP" 2>/dev/null
        echo '```'
        echo ""
        for obs_f in id.json obsidian.json; do
            if [ -f "$OBS_FP/$obs_f" ]; then
                dump_config_head "Obsidian (Flatpak) — $obs_f" "json" 200 "$OBS_FP/$obs_f"
            fi
        done
    else
        echo "*Brak katalogu konfiguracji Flatpak Obsidian*"
        echo ""
    fi

    echo "### Vaulty — \`.obsidian\` (app, pluginy społeczności, listy)"
    echo ""
    vault_cfgs=$(obsidian_find_vault_configs || true)
    if [ -z "$vault_cfgs" ]; then
        echo "*Nie znaleziono katalogów \`.obsidian\` w ~ (do głębokości 6, poza typowymi gałęziami prune).*"
        echo ""
    else
        while IFS= read -r ODIR; do
            [ -n "$ODIR" ] || continue
            VROOT="$(dirname "$ODIR")"
            echo "#### Vault: \`$VROOT\`"
            echo ""
            for f in app.json appearance.json community-plugins.json core-plugins.json hotkeys.json; do
                if [ -f "$ODIR/$f" ]; then
                    dump_config_head "— \`$f\`" "json" 250 "$ODIR/$f"
                fi
            done
            if [ -d "$ODIR/plugins" ]; then
                echo "##### Pluginy zainstalowane (manifest.json)"
                echo ""
                echo '```'
                _saved_nullglob=$(shopt -p nullglob)
                shopt -s nullglob
                for manifest in "$ODIR/plugins"/*/manifest.json; do
                    [ -f "$manifest" ] || continue
                    plug_dir=$(basename "$(dirname "$manifest")")
                    echo "=== $plug_dir ==="
                    if command -v jq &>/dev/null; then
                        jq -r '"\\(.name) (\\(.version)) — \\(.id // .name)"' "$manifest" 2>/dev/null || head -25 "$manifest"
                    else
                        head -30 "$manifest"
                    fi
                done
                eval "$_saved_nullglob"
                echo '```'
                echo ""
            fi
            if [ -d "$ODIR/themes" ]; then
                echo "##### Motywy (\`themes/\`)"
                echo ""
                echo '```'
                ls -la "$ODIR/themes" 2>/dev/null | head -40
                echo '```'
                echo ""
            fi
        done <<< "$vault_cfgs"
    fi

    echo "---"
    echo ""

    echo "## Zed — ustawienia, mapowanie klawiszy, rozszerzenia"
    echo ""
    ZED_CFG="$HOME_DIR/.config/zed"
    dump_config "Zed — settings.json" "json" "$ZED_CFG/settings.json"
    dump_config "Zed — keymap.json" "json" "$ZED_CFG/keymap.json"
    dump_config_head "Zed — .zed_settings (opcjonalny plik)" "json" 120 "$ZED_CFG/.zed_settings"

    echo "### Zed — pozostałe pliki w \`~/.config/zed\`"
    echo ""
    if [ -d "$ZED_CFG" ]; then
        echo '```'
        find "$ZED_CFG" -maxdepth 1 -type f 2>/dev/null | LC_ALL=C sort
        echo '```'
        echo ""
    else
        echo "*Brak \`~/.config/zed\`*"
        echo ""
    fi

    echo "### Zed — rozszerzenia (\`~/.local/share/zed/extensions\` oraz extension.toml)"
    echo ""
    ZED_EXT="$HOME_DIR/.local/share/zed/extensions"
    if [ -d "$ZED_EXT" ]; then
        echo "Katalog: \`$ZED_EXT\`"
        echo ""
        echo '```'
        ls -la "$ZED_EXT" 2>/dev/null | head -60
        echo '---'
        _saved_nullglob=$(shopt -p nullglob)
        shopt -s nullglob
        for ext_dir in "$ZED_EXT"/*; do
            [ -d "$ext_dir" ] || continue
            tom="$ext_dir/extension.toml"
            arch=$(basename "$ext_dir")
            if [ -f "$tom" ]; then
                echo "[$arch]"
                head -45 "$tom"
                echo "---"
            elif [ -f "$ext_dir/manifest.json" ]; then
                echo "[$arch] manifest.json"
                head -35 "$ext_dir/manifest.json"
                echo "---"
            fi
        done
        eval "$_saved_nullglob"
        echo '```'
    else
        echo "*Brak katalogu rozszerzeń Zed (edytor nieużywany lub inna ścieżka instalacji).*"
        echo ""
    fi

    echo "### Zed — wersja CLI (jeśli w PATH)"
    echo ""
    echo '```'
    if command -v zed &>/dev/null; then
        zed --version 2>/dev/null || zed -v 2>/dev/null || echo "zed: brak flagi --version"
    else
        echo "(polecenie \`zed\` nie w PATH)"
    fi
    echo '```'
    echo ""

    echo "---"
    echo ""

    echo "## Firefox — profile, synchronizacja, rozszerzenia, zakładki"
    echo ""
    FF_BASE="$HOME_DIR/.mozilla/firefox"
    if [ ! -d "$FF_BASE" ]; then
        echo "*Katalog \`~/.mozilla/firefox\` nie istnieje*"
        echo ""
    else
        echo "### profiles.ini"
        echo ""
        echo '```ini'
        if [ -f "$FF_BASE/profiles.ini" ]; then
            cat "$FF_BASE/profiles.ini"
        else
            echo "(brak profiles.ini)"
        fi
        echo '```'
        echo ""

        for profile_dir in "$FF_BASE"/*; do
            [ -d "$profile_dir" ] || continue
            case "$(basename "$profile_dir")" in
                Crash\ Reports|PendingPings) continue ;;
            esac
            [ -f "$profile_dir/prefs.js" ] || [ -f "$profile_dir/extensions.json" ] || [ -f "$profile_dir/places.sqlite" ] || continue

            pname="$(basename "$profile_dir")"
            echo "### Profil: \`$pname\`"
            echo ""

            echo "#### Firefox Sync — wpisy prefs.js (bez pliku signedInUser.json)"
            echo ""
            echo "*Adres e-mail Sync i ustawienia konta są odczytywane z \`prefs.js\` — **nie** zrzucamy \`signedInUser.json\` (tokeny OAuth).*"
            echo ""
            echo '```'
            ff_prefs_sync_lines "$profile_dir/prefs.js"
            echo '```'
            echo ""

            echo "#### Rozszerzenia (lista czytelna)"
            echo ""
            echo '```'
            if [ -f "$profile_dir/extensions.json" ]; then
                python3 - "$profile_dir/extensions.json" <<'PY'
import json, sys
path = sys.argv[1]
with open(path, encoding="utf-8") as f:
    data = json.load(f)
rows = []
for a in data.get("addons", []):
    if a.get("type") != "extension":
        continue
    aid = a.get("id", "")
    dl = a.get("defaultLocale") or {}
    name = dl.get("name") or aid
    ver = a.get("version", "")
    dis = bool(a.get("userDisabled") or a.get("appDisabled"))
    rows.append((name, aid, ver, dis))
rows.sort(key=lambda r: r[0].lower())
for name, aid, ver, dis in rows:
    flag = " (wył.)" if dis else ""
    print(f"- {name}{flag}  |  {aid}  |  {ver}")
PY
            else
                echo "(brak extensions.json)"
            fi
            echo '```'
            echo ""

            echo "#### Zakładki (tytuł + URL)"
            echo ""
            echo '```'
            ff_dump_bookmarks "$profile_dir"
            echo '```'
            echo ""

            if [ -f "$profile_dir/containers.json" ]; then
                echo "#### Kontenery Multi-Account (\`containers.json\`)"
                echo ""
                echo '```json'
                head -120 "$profile_dir/containers.json" 2>/dev/null
                echo '```'
                echo ""
            fi
        done
    fi

    echo "---"
    echo ""

    echo "## Pulpit — zrzut inspirowany Save Desktop (bez Flatpaków)"
    echo ""
    echo "Celem jest **inwentaryzacja** ustawień pulpitu i katalogów podobna w intencji do aplikacji Save Desktop, lecz wykonywana zwykłymi narzędziami shell — **bez** odtwarzania modułu Flatpak z eksportu Save Desktop i **bez** kopiowania całych drzew motywów (np. całych katalogów \`.themes\`)."
    echo ""
    SAVEDESKTOP_DIR="$SCRIPT_DIR/savedesktop"
    echo "### Eksport Save Desktop w repozytorium (referencja)"
    echo ""
    if [ -d "$SAVEDESKTOP_DIR" ]; then
        echo "Ścieżka: \`$SAVEDESKTOP_DIR\`"
        echo ""
        echo '```'
        echo "Podkatalogi:"
        find "$SAVEDESKTOP_DIR" -mindepth 1 -maxdepth 1 -printf '%f\n' 2>/dev/null | LC_ALL=C sort
        fc=$(find "$SAVEDESKTOP_DIR" -type f 2>/dev/null | wc -l)
        echo "Liczba plików (rekurencyjnie): $fc"
        du -sh "$SAVEDESKTOP_DIR" 2>/dev/null || true
        echo '```'
        echo ""
        echo "*Powyższe to **statyczny** eksport z programu Save Desktop; skrypt runtime nie modyfikuje tego katalogu.*"
    else
        echo "*Brak katalogu \`savedesktop\` obok skryptów — utwórz eksport Save Desktop lub pomiń tę sekcję.*"
    fi
    echo ""
    echo "### Bieżące środowisko sesji"
    echo ""
    echo '```'
    echo "XDG_CURRENT_DESKTOP=${XDG_CURRENT_DESKTOP:-}"
    echo "DESKTOP_SESSION=${DESKTOP_SESSION:-}"
    echo "XDG_SESSION_DESKTOP=${XDG_SESSION_DESKTOP:-}"
    echo "KDE_FULL_SESSION=${KDE_FULL_SESSION:-}"
    echo "KDE_SESSION_VERSION=${KDE_SESSION_VERSION:-}"
    echo '```'
    echo ""
    echo "### Autostart (\`~/.config/autostart\`)"
    echo ""
    if [ -d "$HOME_DIR/.config/autostart" ]; then
        echo '```'
        ls -la "$HOME_DIR/.config/autostart" 2>/dev/null
        echo '---'
        _saved_nullglob=$(shopt -p nullglob)
        shopt -s nullglob
        for desktop in "$HOME_DIR/.config/autostart"/*.desktop; do
            [ -f "$desktop" ] || continue
            echo ">>> $(basename "$desktop")"
            head -40 "$desktop"
            echo '---'
        done
        eval "$_saved_nullglob"
        echo '```'
    else
        echo "*Brak katalogu autostart*"
    fi
    echo ""
    echo "### Motywy, ikony, czcionki użytkownika (tylko listing ścieżek)"
    echo ""
    echo '```'
    for dir in \
        "$HOME_DIR/.themes" \
        "$HOME_DIR/.icons" \
        "$HOME_DIR/.local/share/themes" \
        "$HOME_DIR/.local/share/icons" \
        "$HOME_DIR/.local/share/fonts" \
        "$HOME_DIR/.fonts" \
        "$HOME_DIR/.local/share/plasma" \
        "$HOME_DIR/.local/share/aurorae" \
        "$HOME_DIR/.local/share/color-schemes"; do
        if [ -d "$dir" ]; then
            echo "== $dir =="
            du -sh "$dir" 2>/dev/null
            find "$dir" -mindepth 1 -maxdepth 2 \( -type d -o -type f \) 2>/dev/null | LC_ALL=C sort | head -60
            echo ""
        fi
    done
    echo '```'
    echo ""
    echo "### Tapeta / tło (skróty z konfiguracji KDE — jeśli istnieją)"
    echo ""
    echo '```'
    grep -h "Image=" "$HOME_DIR/.config/plasma-org.kde.plasma.desktop-appletsrc" 2>/dev/null | head -15 || echo "(brak wpisów Image= lub pliku)"
    grep -h "WallpaperImage=" "$HOME_DIR/.config/plasmarc" 2>/dev/null | head -5 || true
    echo '```'
    echo ""
    echo "### Czcionki widziane przez fontconfig (skrót)"
    echo ""
    echo '```'
    if command -v fc-list &>/dev/null; then
        fc-list : family 2>/dev/null | sort -u | head -50
    else
        echo "(fc-list niedostępne)"
    fi
    echo '```'
    echo ""
    echo "### GNOME: tło pulpitu (gsettings, jeśli dostępne)"
    echo ""
    echo '```'
    if command -v gsettings &>/dev/null; then
        gsettings get org.gnome.desktop.background picture-uri 2>/dev/null || echo "(gsettings: schemat niedostępny — to nie GNOME lub brak sesji)"
    else
        echo "(gsettings niedostępne)"
    fi
    echo '```'
    echo ""

    echo "---"
    echo ""

    cat << 'CHEATSHEET'
## Ściąga: twarda reinstalacja (Fedora / Silverblue — ogólny szkic)

Niniejszy plik **nie zastępuje** pełnego backupu danych. Zarchiwizuj przede wszystkim katalog domowy, klucze SSH, konfiguracje, bazy i projekty.

1. **Przed formatowaniem:** weryfikacja `manifest-all.sh` (pełny zestaw: `manifest.md`, `appendix.md`, `varia.md`, `extras.md`); eksport listy pakietów (`rpm -qa` / flatpak); zapis `/etc/fstab`, `/etc/crypttab`, układu LVM/Btrfs z `varia.md`.
2. **Repozytoria:** odtworzenie plików z sekcji `/etc/yum.repos.d/` powyżej; COPR i repozytoria stron trzecich zwykle wymagają ponownego dodania według instrukcji dystrybutora (URL w plikach `.repo`).
3. **rpm-ostree:** po instalacji obrazu bazowego — `rpm-ostree install` dla warstw, ewentualnie `rebase`; porównanie z zapisanym `rpm-ostree status`.
4. **Narzędzia AI:** przywrócenie katalogów `~/.vibe` (bez wrzucania starego `.env` — ustaw świeże sekrety), `~/.mistralcode`, `~/.claude` (bez `.credentials.json`), `~/.config/Cursor`, `~/.cursor`, `~/.config/Antigravity`; ponowna autoryzacja w Claude / MCP.
5. **Cursor / VS Code:** import ustawień z zrzutów JSON; lista rozszerzeń może posłużyć do `cursor --install-extension id`.
6. **Sekrety:** KWallet / menedżer haseł / SSO — wpisy nie są w tym manifeście w wartościach; odtwórz ręcznie.
7. **SSH i GPG:** klucze prywatne z bezpiecznej kopii (`~/.ssh`, `~/.gnupg`); publiczne są w `varia.md`.
8. **Firefox / pulpit:** w `extras.md` — konto Sync (z `prefs.js`), zakładki, rozszerzenia; zrzut pulpitu (autostart, motywy) oraz ewentualny katalog `savedesktop/` jako referencja.
9. **Obsidian / Zed:** w `extras.md` — `~/.config/obsidian` lub Flatpak, pliki `.obsidian` w vaultach (pluginy, motywy), `~/.config/zed` oraz `~/.local/share/zed/extensions`.

---

CHEATSHEET
    echo "*Koniec extras.md*"
} > extras.md

echo "Plik extras.md wygenerowany pomyślnie!"
