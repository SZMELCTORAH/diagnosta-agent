#!/usr/bin/env python3
"""komendy.py — wspólny rozbiór komend powłoki dla hooków guard-ustawienia i pretooluse-karta.

UŻYCIE:  python3 komendy.py guard|karta <katalog-skilla>  < payload.json
  guard → na stdout powód odmowy albo nic
  karta → na stdout „tak" / „czerwona", gdy komenda zmienia system poza CASES, albo nic

OGRANICZENIE: to analiza tekstu komendy, nie piaskownica. Zamyka drogi oczywiste i pomyłki;
celowo zaciemnionej komendy (nazwa sklejana w Pythonie) nie wykryje.
"""
import fnmatch, json, os, re, shlex, sys

SEP = set(";&|()\n")
PREFIKSY = {"sudo", "env", "command", "nohup", "time", "nice", "ionice", "exec", "then", "do", "else", "if", "while", "!", "{"}
ODCZYT = {"cat", "bat", "less", "more", "head", "tail", "grep", "rg", "ls", "eza", "stat", "wc", "diff", "cmp", "file",
          "md5sum", "sha256sum", "test", "[", "[[", "echo", "printf", "realpath", "readlink", "basename", "dirname", "cd", "shellcheck", "true"}
POWLOKI = {"bash", "sh", "zsh"}
INTERPRETERY = {"python", "python3", "perl", "ruby", "node", "awk"}


def segmenty(cmd):
    """[(program, argumenty, cele_przekierowań)] dla każdej komendy prostej; None = nie da się rozebrać."""
    # Treść heredoca to dane, chyba że trafia do interpretera — wtedy jest programem.
    def heredoc(m):
        prog = re.search(r"\b(bash|sh|zsh|python3?|perl)\b", m.group(1))
        return m.group(1) + "\n" + (m.group(4) if prog else "") + "\n"
    cmd = re.sub(r"([^\n]*<<-?\s*(['\"]?)(\w+)\2[^\n]*)\n(.*?)\n\s*\3(?=\n|$)", heredoc, cmd, flags=re.S)
    cmd = cmd.replace("\\\n", " ")
    try:
        lex = shlex.shlex(cmd, posix=True, punctuation_chars=";&|()<>\n")
        lex.whitespace, lex.commenters = " \t\r", ""
        tokeny = list(lex)
    except ValueError:
        return None
    wynik, akt, cele, i = [], [], [], 0

    def zamknij():
        nonlocal akt, cele
        sl = list(akt)
        while sl and (sl[0] in PREFIKSY or re.match(r"^\w+=", sl[0]) or (sl[0].startswith("-") and len(sl) > 1)):
            sl.pop(0)
        if sl and sl[0] == "timeout":
            sl = sl[2:]
        if sl or cele:
            wynik.append((os.path.basename(sl[0]) if sl else "", sl[1:], cele))
        akt, cele = [], []

    while i < len(tokeny):
        t = tokeny[i]
        if t and set(t) <= set(";&|()<>\n"):
            if ">" in t and "(" not in t:
                nast = tokeny[i + 1] if i + 1 < len(tokeny) else ""
                if akt and re.fullmatch(r"\d", akt[-1]):
                    akt.pop()
                if not (t.endswith("&") and re.fullmatch(r"\d|-", nast)):
                    cele.append(nast)
                i += 2
                continue
            if "<" in t and not (set(t) & SEP):
                i += 1          # nazwa pliku wejściowego zostaje argumentem (odczyt)
                continue
            zamknij()
        else:
            akt.append(t)
        i += 1
    zamknij()
    return wynik


# ── guard ────────────────────────────────────────────────────────────────────
def chroniony(tok, skill):
    """Czy token wskazuje TRYBY, hooki skilla, czytnik trybów albo hooks.toml?"""
    t = tok.split("=", 1)[-1].rstrip("/")
    b = os.path.basename(t)
    if b == "TRYBY" or (b[:1] == "T" and re.search(r"[*?\[]", b) and fnmatch.fnmatchcase("TRYBY", b)):
        return True
    if b == "hooks.toml" and ".vibe" in t:
        return True
    if b == "tryby.sh" and ("diagnosta" in t or "scripts/" in t):
        return True
    return bool(re.search(r"(^|/)hooks(/[^/]*\.(sh|py)|/\*)?$", t)) and ("diagnosta" in t or not t.startswith(("/", "~", "$")))


def zapis_chronionego(seg, skill):
    prog, args, cele = seg
    if any(chroniony(c, skill) for c in cele):
        return True
    if prog in INTERPRETERY and re.search(r"TRYBY\b|hooks\.toml|guard-ustawienia", " ".join(args)):
        return True
    if prog in POWLOKI:
        if "-c" in args:
            w = segmenty(args[args.index("-c") + 1] if args.index("-c") + 1 < len(args) else "")
            return w is None or any(zapis_chronionego(s, skill) for s in w)
        return False            # uruchomienie skryptu, nie zapis
    traf = [a for a in args if chroniony(a, skill)]
    if not traf or prog in ODCZYT:
        return False
    if prog in {"cp", "rsync", "install"}:
        poz = [a for a in args if not a.startswith("-")]
        return bool(poz) and chroniony(poz[-1], skill)
    if prog == "sed":
        return any(re.match(r"^-[a-zA-Z]*i|^--in-place", a) for a in args)
    if prog == "find":
        return any(a in {"-delete", "-exec", "-execdir", "-fprint"} for a in args)
    if prog == "git":
        return not any(a in {"diff", "log", "show", "status", "add", "commit", "blame", "ls-files"} for a in args)
    return True


def klauzula(tekst):
    m = re.search(r"^## KLAUZULA BEZPIECZEŃSTWA.*?(?=^## )", tekst, re.S | re.M)
    return m.group(0) if m else ""


def guard(d, skill):
    prog = re.sub(r".*\.", "", d.get("tool_name") or "")
    wej = d.get("tool_input") or {}
    pelna = d.get("tool_name") or ""
    if "command" in wej:
        cmd = wej["command"] if isinstance(wej["command"], str) else shlex.join(map(str, wej["command"]))
        if not re.search(r"TRYB|T[^\s/]*[*?\[]|hooks|tryby\.sh", cmd):
            return ""
        seg = segmenty(cmd)
        if seg is None:
            zly = re.search(r"\bTRYBY\b|hooks\.toml", cmd) and re.search(r">|\b(rm|mv|cp|tee|sed|perl|truncate|ln)\b", cmd)
        else:
            zly = any(zapis_chronionego(s, skill) for s in seg)
        return ("Ta komenda zmieniałaby plik TRYBY albo hooki diagnosty. Zmienia je wyłącznie użytkownik, ręcznie. "
                "Komenda NIE została wykonana.") if zly else ""
    sciezka = wej.get("file_path") or wej.get("path") or ""
    if not sciezka or not (prog.endswith(("edit", "write_file", "write")) or pelna.endswith(("Edit", "Write"))):
        return ""
    if not os.path.isabs(os.path.expanduser(sciezka)):
        sciezka = os.path.join(d.get("cwd") or "", sciezka)
    real = os.path.realpath(os.path.expanduser(sciezka))
    if chroniony(sciezka, skill) or chroniony(real, skill):
        return ("Plik TRYBY, jego czytnik i hooki zmienia wyłącznie użytkownik, ręcznie. Poproś go o samodzielną edycję. "
                "Zmiana NIE została wykonana.")
    if real == os.path.join(skill, "SKILL.md"):
        try:
            teraz = open(real, encoding="utf-8").read()
        except OSError:
            return ""
        if isinstance(wej.get("content"), str):
            po = wej["content"]
        else:
            po = teraz.replace(wej.get("old_string") or "\0", wej.get("new_string") or "", -1 if wej.get("replace_all") else 1)
        if klauzula(po) != klauzula(teraz):
            return ("Ta edycja zmienia klauzulę bezpieczeństwa w SKILL.md — robi to wyłącznie użytkownik, ręcznie. "
                    "Resztę pliku można edytować. Zmiana NIE została wykonana.")
    return ""


# ── karta ────────────────────────────────────────────────────────────────────
PLIKOWE = {"rm", "mv", "cp", "ln", "install", "tee", "truncate", "chmod", "chown", "mkdir", "rmdir", "touch", "rsync", "unzip", "patch", "shred"}
# program → podkomendy zmieniające system (None = zawsze)
SYSTEMOWE = {"rpm-ostree": {"install", "uninstall", "upgrade", "update", "rebase", "rollback", "reset", "override", "kargs", "deploy", "initramfs", "cleanup", "apply-live"},
             "bootc": {"upgrade", "switch", "rollback"}, "ostree": {"admin"},
             "systemctl": {"start", "stop", "restart", "enable", "disable", "mask", "unmask", "edit", "set-default", "isolate"},
             "flatpak": {"install", "uninstall", "remove", "update", "override", "repair", "mask", "pin"},
             "gsettings": {"set", "reset"}, "dconf": {"write", "reset", "load"}, "ujust": None,
             "timedatectl": {"set-time", "set-ntp", "set-local-rtc", "set-timezone"},
             "nmcli": {"add", "modify", "delete", "up", "down", "off", "on"}, "wine": {"reg", "regedit", "msiexec"},
             "kill": None, "pkill": None, "killall": None, "winetricks": None, "protontricks": None, "regsvr32": None,
             "kwriteconfig5": None, "kwriteconfig6": None, "mount": None, "umount": None, "dd": None, "parted": None,
             "fdisk": None, "sgdisk": None, "wipefs": None, "grubby": None, "efibootmgr": None, "chattr": None, "modprobe": None}
CZERWONE = {("rpm-ostree", "rebase"), ("rpm-ostree", "rollback"), ("rpm-ostree", "reset"), ("bootc", "switch"), ("bootc", "rollback"),
            ("systemctl", "stop"), ("systemctl", "disable"), ("systemctl", "mask"), ("kill", ""), ("pkill", ""), ("killall", ""),
            ("dd", ""), ("parted", ""), ("fdisk", ""), ("sgdisk", ""), ("wipefs", ""), ("grubby", ""), ("efibootmgr", "")}
TYLKO_ODCZYT = {"-l", "--list", "-h", "--help", "--version", "list", "-s", "--search"}


def wlasne(sc, cwd, skill):
    """Ścieżka w CASES skilla, w /tmp albo /dev — zmiana tam nie wymaga karty."""
    p = os.path.expandvars(os.path.expanduser(sc))
    if p.startswith("$"):
        return False
    p = os.path.realpath(os.path.join(cwd or skill, p))
    return p.startswith((skill + "/", "/tmp/", "/dev/")) or p in (skill, "/tmp")


def karta(d, skill, glebokosc=0):
    cmd = (d.get("tool_input") or {}).get("command") or ""
    cwd = os.path.realpath(d.get("cwd") or skill)
    if not isinstance(cmd, str):
        cmd = shlex.join(map(str, cmd))
    wynik = ""
    for prog, args, cele in segmenty(cmd) or []:
        poz = [a for a in args if not a.startswith("-")]
        if prog == "cd" and poz:
            cwd = os.path.realpath(os.path.join(cwd, os.path.expandvars(os.path.expanduser(poz[0]))))
            continue
        zmiana = any(c and not wlasne(c, cwd, skill) for c in cele)
        if prog in POWLOKI and "-c" in args and glebokosc < 3:
            wew = args[args.index("-c") + 1] if args.index("-c") + 1 < len(args) else ""
            w = karta({"tool_input": {"command": wew}, "cwd": cwd}, skill, glebokosc + 1)
            if w == "czerwona":
                return w
            zmiana |= bool(w)
        elif (prog in POWLOKI and poz) or prog.endswith(".sh"):
            nazwa = os.path.basename(poz[0]) if prog in POWLOKI else prog
            if "--kill" in args:
                return "czerwona"
            if {"--apply", "--undo"} & set(args) and nazwa not in {"backup-cases.sh", "normalize-cases.sh"}:
                zmiana = True
        elif prog in SYSTEMOWE and not (TYLKO_ODCZYT & set(args)) and "-0" not in args:
            pod = SYSTEMOWE[prog]
            trafiona = next((a for a in poz if pod and a in pod), "")
            if pod is None or trafiona:
                if (prog, trafiona) in CZERWONE:
                    return "czerwona"
                zmiana = True
        elif prog.startswith("mkfs"):
            return "czerwona"
        elif prog in PLIKOWE and poz:
            if prog in {"cp", "ln", "install", "rsync"}:
                cel = poz[-1:]
            elif prog in {"chmod", "chown"}:
                cel = poz[1:]
            else:
                cel = poz
            obce = [c for c in cel if not wlasne(c, cwd, skill)]
            if obce and prog in {"rm", "shred"}:
                return "czerwona"
            zmiana |= bool(obce)
        elif prog in {"sed", "perl"} and any(re.match(r"^-[a-zA-Z]*i|^--in-place", a) for a in args):
            zmiana |= any(not wlasne(c, cwd, skill) for c in poz[1:] or poz)
        elif (prog == "tar" and any(re.match(r"^-?[a-zA-Z]*x|^--extract", a) for a in args[:1])) or (prog == "7z" and args[:1] in (["x"], ["e"])):
            zmiana |= not wlasne(cwd, cwd, skill)
        if zmiana:
            wynik = "tak"
    return wynik


if __name__ == "__main__":
    try:
        dane = json.load(sys.stdin)
        print({"guard": guard, "karta": karta}[sys.argv[1]](dane, os.path.realpath(sys.argv[2])), end="")
    except (json.JSONDecodeError, AttributeError):
        pass
