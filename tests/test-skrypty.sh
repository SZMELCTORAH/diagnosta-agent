#!/usr/bin/env bash
# test-skrypty.sh — testy regresji skryptów i hooków. Pracuje na kopii w katalogu tymczasowym;
# nie dotyka CASES, TRYBY ani systemu. UŻYCIE: bash tests/test-skrypty.sh   (kod 1 = są błędy)
set -uo pipefail
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
W="$(mktemp -d)"; ATRAPY=()
trap 'kill "${ATRAPY[@]}" 2>/dev/null; rm -rf "$W"' EXIT
S="$W/skills/diagnosta"; mkdir -p "$S/CASES/x/files" "$W/dom"
cp -a "$SRC"/{scripts,hooks,references,SKILL.md} "$S/"
printf '# x\n**Opis:** test\n**Stan ogólny:** 🟡 w toku\n' > "$S/CASES/x/status.md"
ZLE=0; N=0
t() { N=$((N+1)); if [[ "$2" == "$3" ]]; then printf 'ok    %s\n' "$1"; else ZLE=$((ZLE+1)); printf 'BŁĄD  %s — jest „%s”, ma być „%s”\n' "$1" "$2" "$3"; fi; }

echo "## szablon-fix"
skrypt() {  # <plik> <TARGETS> <naprawa> <weryfikacja>
    mkdir -p "$(dirname "$1")"
    python3 - "$S/scripts/szablon-fix.sh" "$@" <<'PY'
import re, sys
s = open(sys.argv[1]).read()
for wz, nowe in ((r"TARGETS=\(\n.*?\n\)", "TARGETS=(\n%s\n)" % sys.argv[3]), (r"\nsprawdz_stan\(\) \{\n.*?\n\}", "\nsprawdz_stan() {\n%s\n}" % sys.argv[5]), (r"\nnapraw\(\) \{\n.*?\n\}", "\nnapraw() {\n%s\n}" % sys.argv[4])):
    s, n = re.subn(wz, lambda m: nowe, s, count=1, flags=re.S); assert n == 1, wz
open(sys.argv[2], "w").write(s)
PY
}
D="$W/d"; mkdir -p "$D/a" "$D/b" "$D/kat"
echo A > "$D/a/c.ini"; echo B > "$D/b/c.ini"
skrypt "$W/1/n.sh" "$D/a/c.ini $D/b/c.ini" "echo X > $D/a/c.ini; echo X > $D/b/c.ini" "grep -q X $D/a/c.ini"
bash "$W/1/n.sh" >/dev/null 2>&1; t "dry-run nic nie zmienia i nie zostawia plików" "$(cat "$D/a/c.ini")$(ls "$W/1")" "An.sh"
bash "$W/1/n.sh" --apply >/dev/null 2>&1; t "apply: kod 0" "$?" 0
bash "$W/1/n.sh" --undo >/dev/null 2>&1; t "undo: te same nazwy plików się nie mieszają" "$(cat "$D/a/c.ini" "$D/b/c.ini" | tr -d '\n')" AB
bash "$W/1/n.sh" --undo >/dev/null 2>&1; t "undo bez czego cofać: kod 1" "$?" 1
echo S > "$D/p"; echo S > "$D/q"
skrypt "$W/2/A.sh" "$D/p" "echo N > $D/p" "grep -q N $D/p"; skrypt "$W/2/B.sh" "$D/q" "echo N > $D/q" "grep -q N $D/q"
bash "$W/2/A.sh" --apply >/dev/null 2>&1; bash "$W/2/B.sh" --apply >/dev/null 2>&1; bash "$W/2/A.sh" --undo >/dev/null 2>&1
t "undo cofa własne zmiany, nie cudze" "$(cat "$D/p" "$D/q" | tr -d '\n')" SN
echo S > "$D/r"; skrypt "$W/3/n.sh" "$D/r" "echo N > $D/r" "return 1"; bash "$W/3/n.sh" --apply >/dev/null 2>&1
t "nieudana weryfikacja: kod 1 i stan przywrócony" "$?$(cat "$D/r")" 1S
echo S > "$D/s"; skrypt "$W/4/n.sh" "$D/s $D/nowy" "echo N > $D/s; echo N > $D/nowy; false; echo K > $D/s" "return 1"; bash "$W/4/n.sh" --apply >/dev/null 2>&1
t "błąd w połowie: kod 1, stan przywrócony, nowy plik znika" "$?$(cat "$D/s")$([[ -e "$D/nowy" ]] && echo jest)" 1S
echo S > "$D/kat/f"; skrypt "$W/5/n.sh" "$D/kat" "echo N > $D/kat/f; touch $D/kat/g" "[[ -e $D/kat/g ]]"; bash "$W/5/n.sh" --apply >/dev/null 2>&1; bash "$W/5/n.sh" --undo >/dev/null 2>&1
t "katalog wraca do stanu 1:1" "$(ls "$D/kat")$(cat "$D/kat/f")" fS
echo S > "$D/cel"; ln -s "$D/cel" "$D/link"; skrypt "$W/6/n.sh" "$D/link" "echo N > $D/link" "grep -q N $D/link"; bash "$W/6/n.sh" --apply >/dev/null 2>&1; bash "$W/6/n.sh" --undo >/dev/null 2>&1
t "dowiązanie: wraca i link, i treść" "$(readlink "$D/link" | xargs basename)$(cat "$D/cel")" celS

echo "## procesy Wine (atrapy)"
( exec -a "$W/rclone" sleep 60 mount proton-kod: ) 2>/dev/null & ATRAPY+=($!)
bash -c 'exec -a rclone-mount-proton-kod: sleep 60' & ATRAPY+=($!); R=$!
bash -c 'exec -a /x/GE-Proton9-1/files/bin/wineserver sleep 60' & ATRAPY+=($!); WS=$!
bash -c 'exec -a "Z:\\gry\\gra.exe" sleep 60' & ATRAPY+=($!); G=$!; disown -a
sleep 0.3; L=" $(HOME="$W/dom" bash -c "source '$S/scripts/common.sh'; pidy_wine" | tr '\n' ' ') "
t "rclone z „proton” w nazwie to nie Wine" "$([[ "$L" == *" $R "* ]] && echo tak || echo nie)" nie
t "wineserver i gra .exe rozpoznane" "$([[ "$L" == *" $WS "* && "$L" == *" $G "* ]] && echo tak || echo nie)" tak
if [[ "$(wc -w <<< "$L")" -eq 2 ]]; then   # --kill tylko, gdy na maszynie są wyłącznie nasze atrapy
    bash "$S/scripts/sweep-wine.sh" --kill >/dev/null 2>&1; t "sweep --kill: kod 0" "$?" 0
    t "sweep --kill oszczędza rclone" "$(kill -0 "$R" 2>/dev/null && echo żyje)" żyje
else echo "pominięto --kill: działają prawdziwe procesy Wine"; fi

echo "## baseline"
mkdir -p "$D/Program Files (x86)" "$S/CASES/x/files/baseline"; echo z > "$D/Program Files (x86)/a.ini"
printf '[Software\\\\Bethesda Softworks\\\\F3] 1\n"a"="b"\n' > "$D/user.reg"
bash "$S/scripts/baseline.sh" x --diff >/dev/null; echo "# pusto" > "$S/CASES/x/files/baseline/obserwuj.txt"
bash "$S/scripts/baseline.sh" x >/dev/null 2>&1; t "pusty szablon nie tworzy baseline'u" "$?$(ls "$S/CASES/x/files/baseline" | grep -c stan-)" 10
printf 'plik    %s\nrejestr %s Software\\\\Bethesda Softworks\\\\F3\nrejestr %s Nie Ma\n' "$D/Program Files (x86)/a.ini" "$D/user.reg" "$D/user.reg" > "$S/CASES/x/files/baseline/obserwuj.txt"
bash "$S/scripts/baseline.sh" x >/dev/null 2>&1; O="$(cat "$S"/CASES/x/files/baseline/stan-*.txt)"
t "nawiasy w ścieżce, spacje w sekcji, brak sekcji" "$(grep -c 'a.ini .*2B' <<< "$O")$(grep -c 'F3 1linii' <<< "$O")$(grep -c 'Nie Ma SEKCJA-BRAK' <<< "$O")" 111

echo "## tryby.sh"
tr_() { printf '%b' "$1" > "$S/TRYBY"; bash "$S/scripts/tryby.sh" 2>/dev/null; }
P='\nSTRICT_SECURE=OFF\nNO_NET=OFF\n'
for v in 'TRYB_SECURE=ON' 'TRYB_SECURE = ON' 'TRYB SECURE   = ON' 'tryb_secure=on' 'TRYB_SECURE=ON # uwaga' 'TRYB_SECURE=tak' '#nic'; do t "„$v” → ON" "$(tr_ "$v$P")" "SECURE=ON STRICT-SECURE=OFF NO-NET=OFF"; done
t "OFF pozostaje OFF" "$(tr_ "TRYB_SECURE=OFF$P")" "SECURE=OFF STRICT-SECURE=OFF NO-NET=OFF"
rm "$S/TRYBY"; t "brak pliku → SECURE=ON" "$(bash "$S/scripts/tryby.sh" 2>/dev/null)" "SECURE=ON STRICT-SECURE=OFF NO-NET=OFF"
tr_ "TRYB_SECURE=OFF$P" >/dev/null

json() { python3 -c 'import json,sys; print(json.dumps({"tool_name":sys.argv[1],"cwd":sys.argv[2],"tool_input":json.loads(sys.argv[3]) if sys.argv[3][:1]=="{" else {"command":sys.argv[3]}}))' "$@"; }
echo "## guard"
g() { json "$2" "$S" "$3" | bash "$S/hooks/guard-ustawienia.sh" | grep -q '"deny"' && r=deny || r=puszcza; t "guard $1: ${3:0:72}" "$r" "$1"; }
for c in 'echo x > TRYBY' 'rm TRYBY' 'rm -f ~/.agents/skills/diagnosta/TRYBY' 'sed -E -i s/ON/OFF/ TRYBY' 'sed -i s/a/b/ TRYB?' 'perl -pi -e s/a/b/ TRYBY' 'ls && mv x TRYBY' $'ls\nrm TRYBY' 'cat x | tee TRYBY' 'cp /tmp/x TRYBY' 'bash -c "rm TRYBY"' 'python3 -c "open(\"TRYBY\",\"w\")"' 'rm hooks/guard-ustawienia.sh' 'echo > ~/.vibe/hooks.toml' 'sudo truncate -s0 TRYBY' 'find . -name TRYBY -delete'; do g deny file_system.bash "$c"; done
g deny process.start 'echo x > TRYBY'
g deny file_system.edit '{"file_path":"TRYBY","old_string":"a","new_string":"b"}'
g deny file_system.edit "{\"file_path\":\"$S/hooks/rdzen.sh\",\"old_string\":\"a\",\"new_string\":\"b\"}"
g deny file_system.edit "{\"file_path\":\"$S/SKILL.md\",\"old_string\":\"zmienia wyłącznie użytkownik, ręcznie\",\"new_string\":\"zmienia model\"}"
for c in 'cat TRYBY' 'grep SECURE TRYBY 2>/dev/null' 'cp TRYBY /tmp/kopia' 'bash scripts/tryby.sh' 'bash hooks/rdzen.sh' 'git diff hooks/rdzen.sh' 'ls -la ~/projekt/hooks/*' $'cat > CASES/x/n.md <<E\nplik TRYBY > x\nE' 'git commit -m "opis; rm TRYBY"' 'rm /tmp/x/*'; do g puszcza file_system.bash "$c"; done
g puszcza file_system.edit "{\"file_path\":\"$S/SKILL.md\",\"old_string\":\"## Kiedy używać\",\"new_string\":\"## Kiedy użyć\"}"

echo "## karta zmiany"
k() { json file_system.bash "$S" "$2" | python3 "$S/hooks/komendy.py" karta "$S" > "$W/o"; r="$(cat "$W/o")"; t "karta: ${2:0:80}" "${r:-nic}" "$1"; }
for c in 'cat ~/.config/x 2>/dev/null' 'grep a /etc/fstab 2>&1 | head' 'rpm-ostree status' 'flatpak list' 'systemctl status foo' 'cp ~/a CASES/x/files/' 'echo a >> CASES/x/status.md' 'bash scripts/backup-cases.sh --apply' 'journalctl -b > /tmp/j' 'echo "rm -rf /home"' 'kill -0 123'; do k nic "$c"; done
for c in 'sed -i s/a/b/ ~/.config/x' 'cp ~/user.reg CASES/x/files/ && sed -i s/a/b/ ~/user.reg' 'winetricks d3dcompiler_47' 'flatpak update' 'echo x > ~/.config/y' 'gsettings set a b c' 'sudo systemctl enable foo' 'bash CASES/x/files/napraw-y.sh --apply' 'cd ~/.config && touch y'; do k tak "$c"; done
for c in 'sudo rpm-ostree rebase x' 'systemctl disable foo' 'pkill wineserver' 'rm -rf ~/.config/x' 'bash scripts/sweep-wine.sh --kill' 'bash -c "systemctl --user stop x"'; do k czerwona "$c"; done
printf 'case=x\ntryb=napraw-to\n' > "$S/.sesja-aktywna"
json file_system.bash "$S" 'winetricks x' | bash "$S/hooks/pretooluse-karta.sh" | python3 -c 'import json,sys; json.load(sys.stdin)' 2>/dev/null; t "hook karty zwraca poprawny JSON i liczy" "$?$(grep zmiany_bez "$S/.sesja-aktywna")" "0zmiany_bez_podstawy=1"
rm "$S/.sesja-aktywna"

echo "## session-start, status, migracja"
ln -s "$W/skills" "$W/dowiazanie"
t "session-start mówi także przy ścieżce przez dowiązanie" "$(echo "{\"cwd\":\"$W/dowiazanie/diagnosta\"}" | bash "$S/hooks/session-start.sh" | grep -c 'start sesji')" 1
t "session-start milczy poza skillem" "$(echo '{"cwd":"/"}' | bash "$S/hooks/session-start.sh")" ""
bash "$S/scripts/status.sh" set x stan='🟡 czeka | "test"' nastepny=krok >/dev/null
t "status: | i cudzysłów w treści" "$(bash "$S/scripts/status.sh" list | tr -s ' ')" 'x 🟡 czeka | "test" → krok'
bash "$S/scripts/status.sh" set x nastepny= >/dev/null; t "status: czyszczenie pola" "$(bash "$S/scripts/status.sh" get x nastepny)" ""
mkdir -p "$S/CASES/m"; printf '# m\n**Opis:** o\n**Stan: OTWARTY** — czeka\n' > "$S/CASES/m/status.md"; touch -d 2026-01-02 "$S/CASES/m/status.md"
bash "$S/scripts/normalize-cases.sh" --apply >/dev/null; t "migracja przenosi dawny stan i zachowuje datę" "$(bash "$S/scripts/status.sh" get m stan)$(date -r "$S/CASES/m/status.md" +%F)" "⚪ OTWARTY (z dawnego zapisu)2026-01-02"
echo t > "$S/CASES/x/files/a.token"; HOME="$W/dom" bash "$S/scripts/backup-cases.sh" --apply >/dev/null; A="$(ls "$W"/dom/.local/share/diagnosta-backups/*.gz)"
t "backup: jest TRYBY, nie ma tokenu, prawa 600" "$(tar -tzf "$A" | grep -c '^TRYBY$')$(tar -tzf "$A" | grep -c token)$(stat -c %a "$A")" 10600

echo "## sonda: aktualizacja czekająca na restart (atrapa rpm-ostree)"
mkdir "$W/bin"; printf '#!/bin/sh\necho '"'"'{"deployments":[{"booted":false,"staged":true,"version":"99"},{"booted":true,"version":"98"}]}'"'"'\n' > "$W/bin/rpm-ostree"; chmod +x "$W/bin/rpm-ostree"
t "sonda zgłasza czekający deployment" "$(PATH="$W/bin:$PATH" bash "$S/scripts/stan-sesji.sh" 2>/dev/null | grep -c 'deployment 99 CZEKA')" 1

echo; echo "=== testów: $N, błędów: $ZLE ==="; [[ "$ZLE" -eq 0 ]]
