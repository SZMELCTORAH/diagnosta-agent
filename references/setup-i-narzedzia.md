# Setup i narzędzia skilla

> Treść wyprowadzona z SKILL.md (2026-08-06), bo używa się jej rzadko: setup raz na maszynę,
> skrypty na żądanie. Czytać, gdy: „diagnosta setup", potrzeba manifestu/baseline'u,
> pisanie skryptu naprawczego.

## Setup — pierwsze uruchomienie na nowej maszynie / instancji

Skill jest przenośny (cały katalog `diagnosta/` z CASES i references), ale **wiedza o środowisku
jest maszyno-specyficzna**. Po przeniesieniu na inną instancję CLI lub inną Fedorę,
PRZED pierwszą diagnozą wykonać setup (hasło użytkownika: „diagnosta setup"; wykonać też
z własnej inicjatywy, gdy `references/system-environment.md` nie zgadza się z obserwowaną maszyną):

1. `bash scripts/setup.sh` — sprawdza kompletność plików skilla, wykrywa środowisko
   (dystrybucja, immutable, DE, powłoka) i sygnalizuje rozjazd między maszyną
   a `system-environment.md`.
2. Wygenerować świeży manifest: `bash scripts/manifest-all.sh CASES/fedora/files/manifest-<data>/`
   (etapy z sudo — użytkownik przez prefiks `!`).
3. Na podstawie manifestu **przepisać `references/system-environment.md`** tak, by opisywał TĘ
   maszynę (stary opis to fakty o poprzedniej — nie diagnozować według nich).
4. Jeśli brak `CASES/fedora` — założyć (`scripts/new_case.sh`). Przeniesione CASES zweryfikować:
   czy dotyczą tej maszyny (odnotować w ich `status.md`).
5. Dopisać do pamięci globalnej używanego CLI (jeśli ją ma) wskaźnik, że skill i CASES istnieją.

Bez wykonanego setupu nie ufać żadnym „twardym faktom" z references — zweryfikować je najpierw.

### Jedna kopia skilla, nie pięć

Skill mieszka w `~/.agents/skills/diagnosta/` (na tej maszynie; standard Agent Skills — katalog
skilli używanego CLI). Katalog jest jednocześnie kodem i bazą danych (CASES), więc każda kopia
rozgałęzia pamięć przypadków. Lekcja z 2026-08-06: istniało 6 kopii; kanoniczna „zapomniała"
naprawę BF3 z 10.07 i trzy narzędzia (`list_cases.sh`, `manifest-diff.sh`, `testy-presyjne.md`),
które powstały w kopii bocznej. Inne narzędzia AI podpinać **dowiązaniem symbolicznym**, nigdy
kopią: `ln -s ~/.agents/skills/diagnosta <katalog-skilli-innego-CLI>/diagnosta`.

## Inwentarz maszyny (manifest) — NIE narzędzie diagnostyczne

> [!WARNING]
> **Manifest służy do inwentaryzacji i przygotowania do reinstalacji, nie do diagnozowania.**
> Pomiar 2026-08-06: przez miesiąc pracy skrypty manifestu (`manifest-1-system.sh`…`manifest-4-extras.sh`, `manifest-all.sh`
> — 1 630 linii, 79% kodu skryptowego skilla) **nie zostały wywołane ani razu**. Jedyne
> uruchomienie w historii: 2026-07-13, dla problemu z klawiszami FnLock, wynik 784 KB (≈200 tys.
> tokenów). Przyczyny są strukturalne, nie wynikają z zaniedbania:
> 1. **błąd kategorii** — `manifest-4-extras.sh` zrzuca zakładki Firefoksa, Obsidiana i układ pulpitu;
>    nic z tego nie odpowiada na pytanie „dlaczego ta gra nie startuje";
> 2. **wyjścia nie wolno wczytać do kontekstu** — a narzędzie, którego wyniku nie da się
>    przeczytać, nie jest narzędziem diagnostycznym;
> 3. **wymaga sudo** — tarcie w chwili, gdy trzeba działać szybko.
>
> **Do diagnozy służy `baseline.sh`** (celowany, kilkanaście pozycji, czytelny).
> Manifest wywoływać świadomie i tylko wtedy, gdy celem jest inwentarz: przed reinstalacją
> systemu, przy migracji na nową maszynę, jako pełna kopia stanu „przed dużą operacją".

Zestaw skryptów zrzucających pełny stan komputera do plików markdown:

| Skrypt | Wyjście | Zawartość | sudo |
|--------|---------|-----------|------|
| `manifest-1-system.sh` | `manifest.md` | pakiety (rpm-ostree, flatpak, cargo, pnpm…), systemd, procesy, env (sekrety filtrowane), sieć, czas bootu, journalctl (błędy/ostrzeżenia), swap/ZRAM | tak |
| `manifest-2-dotfiles.sh` | `appendix.md` | dotfiles (.bashrc/.zshrc/.gitconfig), configi z .config (Claude, aichat, VSCode/Cursor), kwallet (tylko nazwy wpisów) | nie |
| `manifest-3-varia.sh` | `varia.md` | dyski (df, lsblk, LVM/Btrfs/LUKS, fstab), sprzęt (macchina), KDE Plasma, procesy rozszerzone, wersje narzędzi dev, SSH/GPG (tylko publiczne), systemd --user | tak |
| `manifest-4-extras.sh` | `extras.md` | repozytoria RPM/DNF, narzędzia AI (~/.claude, ~/.vibe…), Firefox (Sync/rozszerzenia/zakładki), Obsidian, Zed, pulpit KDE, ściąga do reinstalacji | nie |

- Wszystkie source'ują `scripts/common.sh` (HOME_DIR, `dump_config*`, `list_paths_under`) —
  musi istnieć obok nich.
- Wrapper `scripts/manifest-all.sh [katalog-docelowy]` uruchamia wszystkie cztery i podsumowuje wyniki.
- Skrypty świadomie **filtrują sekrety** (env, tokeny, .env, signedInUser.json) — nie „ulepszać"
  ich o zrzucanie wartości wrażliwych.
- Etapy z sudo uruchamiać przez użytkownika (prefiks `!`) albo z aktywnym cache sudo.

> [!WARNING]
> Manifest to setki kilobajtów. **Nigdy nie wczytywać go do kontekstu w całości** — to jest
> plik do `grep`/`diff`, nie do czytania (patrz `references/ekonomia-sesji.md`, „Higiena kontekstu").
> Jeden manifest wczytany wprost potrafi zjeść więcej kontekstu niż cała reszta sesji.

## Pozostałe narzędzia

| Skrypt | Do czego | Kiedy wywoływany |
|--------|----------|------------------|
| **`stan-sesji.sh [case]`** | sonda otwarcia: stan przypadków + automatyczne szczeble KROKU 0 + dryf vs baseline. ≤40 linii, <1 s, bez sudo | **PIERWSZA komenda każdej sesji** (Zasada nr 1, punkt 0) |
| **`baseline.sh <case> [--diff\|--edit]`** | celowany punkt odniesienia: hashe plików, sekcji rejestru i wyjść komend istotnych dla przypadku. `--diff` = co się zmieniło od ostatniej wizyty | zrzut na końcu sesji, diff na starcie następnej (automatycznie przez `stan-sesji.sh`) |
| **`sweep-wine.sh [--kill]`** | inwentarz procesów Wine/Proton na hoście, wykrywa wineservery z różnych buildów (sygnatura skażenia prefiksu). Domyślnie tylko listuje | KROK 0 przy czymkolwiek Wine/Proton; przed każdą próbą uruchomienia gry |
| **`zbierz-logi.sh <case> [appid]`** | logi do plików, do kontekstu ~20 linii: top błędów + znane sygnatury środowiska z oceną świeżości | zamiast ręcznego `journalctl`/`cat` logu — zawsze, gdy potrzebne są logi |
| `list_cases.sh` | indeks przypadków: stan, opis, najnowszy wpis dziennika | „na czym stanęliśmy?" |
| `new_case.sh <nazwa> "<opis>"` | założenie nowego przypadku (szkielet status.md + wiedza + files/) | nowy problem bez istniejącego case'a |
| `szablon-fix.sh` | szkielet skryptu naprawczego (`--dry-run`/`--apply`/`--check`/`--undo`) | kopiować przy każdej naprawie o 3+ krokach |
| `manifest-diff.sh <stary> <nowy>` | porównanie dwóch **manifestów** (inwentarz) | tylko przy pracy z manifestami |
| **`tryby.sh [--export\|--strict\|--ensure]`** | jedyny czytnik przełączników z pliku `TRYBY`; brak pliku lub nieczytelna wartość = ON (ostrożniej) | start sesji, każdy hook i skrypt |
| **`rozpocznij-sesje.sh <case> <tryb>`** | otwiera sesję naprawczą: tworzy `.sesja-aktywna` (bramka hooków). `--zakoncz`, `--pokaz` | start i koniec każdej naprawy — bez tego hooki milczą |
| **`status.sh get\|set <case>`** | maszynowy stan przypadku (`status.yaml`): `stan`, `tryb`, `nastepny`, `blokada` | po każdej znaczącej akcji zamiast tylko prozy w status.md |
| **`normalize-cases.sh [--apply]`** | migracja starych przypadków do konwencji (marker + `status.yaml`), nie zgaduje stanu | raz po aktualizacji skilla, potem gdy doctor zgłasza braki |
| **`doctor.sh`** | samotest: przełączniki, hooki, baseline, składnia, sekrety, budżet rdzenia, odsyłacze, git | po setupie i po każdej większej zmianie w skillu |
| **`backup-cases.sh [--apply\|--list]`** | kopia `CASES/` poza repo (`~/.local/share/diagnosta-backups`), bez plików >20 MB | okresowo i przed operacjami ryzykownymi |
| **`lint.sh [--fix]`** | bramka jakości: `bash -n`, shellcheck (jeśli jest), bity x, frontmatter, martwe odsyłacze | przed każdym commitem w repo skilla |
| **`tests/test-skrypty.sh`** | testy regresji skryptów i hooków na kopii tymczasowej | po każdej zmianie w `scripts/` lub `hooks/` |
| `setup.sh [--init]` | bootstrap/sanity-check skilla; `--init` zakłada `TRYBY` | „diagnosta setup", nowa maszyna |

### Jak działa `baseline.sh`

Obserwacje trzyma `CASES/<case>/files/baseline/obserwuj.txt` — jedna pozycja na linię:
`plik <ścieżka>`, `katalog <ścieżka>`, `rejestr <user.reg> <Sekcja>`, `komenda <opis> :: <komenda>`.
Zrzuty (`stan-<data>.txt`) zawierają **hashe, nie zawartość**, więc są czytelne i tanie.
Trzymane jest 10 ostatnich. Pierwsze uruchomienie tworzy tylko szablon — dopóki lista jest pusta,
baseline NIE istnieje i skrypty mówią to wprost. Przykład wypełnienia:
`CASES/antigravity/files/baseline/obserwuj.txt`; dla gier warto obserwować sekcje rejestru
(Direct3D, DllOverrides), hashe INI, katalog wtyczek i opcje uruchamiania Steam.

Pułapki wykryte przy budowie (2026-08-07) — nie odtwarzać ich w kolejnych skryptach:
- **`find -type f` nie liczy dowiązań**, a menedżery modów wdrażają zawartość symlinkami —
  katalog pełen wtyczek pokazywał „0 plików";
- **ścieżki są case-sensitive po stronie Linuksa**, choć Wine jest case-insensitive:
  `Data/FOSE/Plugins` ≠ `Data/fose/plugins`;
- komenda zwracająca pustkę jest zapisywana jako `PUSTE-sprawdz-obserwuj.txt`, bo zepsuta
  obserwacja w ciszy raportowałaby „bez zmian" na zawsze.

## Inne skille i agenci jako narzędzia warsztatu

- **shell-scripting** (agenci `bash-pro`/`posix-shell-pro`, skille `bash-defensive-patterns`,
  `shellcheck-configuration`) — przy pisaniu złożonych skryptów naprawczych, **jeśli są
  zainstalowane** w używanym CLI (na tej maszynie: nie).
- **superpowers:systematic-debugging** — gdy diagnostyka grzęźnie; wymusza dyscyplinę hipoteza→test.
- **desktop-commander:computer-health-check** — szybki przegląd zdrowia systemu.
- Skille wyszukiwania/dokumentacji (WebSearch, Context7) — do riserczu.

Zasada: diagnosta pozostaje właścicielem procesu (tryb, CASES, raporty) — inne skille wykonują
wyspecjalizowane fragmenty.

## Hooki diagnosta — instalacja i protokół

Pięć hooków egzekwuje dyscyplinę poza modelem. Cztery są bezwładne bez pliku `.sesja-aktywna`
(zakłada go `scripts/rozpocznij-sesje.sh`); `guard-ustawienia` działa zawsze.

| Hook | Typ (Vibe) | Rola |
|---|---|---|
| `rdzen.sh` | `pre_agent`, match `main` | Wstrzykuje ~600 tokenów rdzenia zasad przy każdej turze |
| `session-start.sh` | `session_start` | Deklaruje tryby z `TRYBY` + stan pracy na starcie sesji |
| `pretooluse-karta.sh` | `post_tool`, match `re:bash|process_start` | Ostrzega o zmianie systemu bez świeżej karty; liczy `zmiany_bez_podstawy` |
| `stop-domkniecie.sh` | `post_agent`, match `main` | Przypomina o `status.md`/`status.yaml`, baseline i karcie pierwszej pomocy |
| `guard-ustawienia.sh` | `pre_tool`, match `re:edit|write_file|bash|process_start` | **Blokuje** zmianę `TRYBY`, klauzuli i hooków; rozbiór komend: `hooks/komendy.py` |

Instalacja — poziom użytkownika, `~/.vibe/hooks.toml` (po zmianie zrestartować sesję):

```toml
[[hooks]]
name = "diagnosta-rdzen"
type = "pre_agent"
match = "main"
command = "bash ~/.agents/skills/diagnosta/hooks/rdzen.sh"
timeout = 5

[[hooks]]
name = "diagnosta-start"
type = "session_start"
command = "bash ~/.agents/skills/diagnosta/hooks/session-start.sh"
timeout = 5

[[hooks]]
name = "diagnosta-karta-zmiany"
type = "post_tool"
match = "re:bash|process_start"
command = "bash ~/.agents/skills/diagnosta/hooks/pretooluse-karta.sh"
timeout = 5

[[hooks]]
name = "diagnosta-domkniecie"
type = "post_agent"
match = "main"
command = "bash ~/.agents/skills/diagnosta/hooks/stop-domkniecie.sh"
timeout = 5

[[hooks]]
name = "diagnosta-guard"
type = "pre_tool"
match = "re:edit|write_file|bash|process_start"
command = "bash ~/.agents/skills/diagnosta/hooks/guard-ustawienia.sh"
timeout = 5
```

Protokół: skrypt dostaje na stdin JSON (`hook_event_name`, `session_id`, `parent_session_id`,
`cwd`, `tool_name`, `tool_input`) i odpowiada JSON-em na stdout — `decision` + `reason` przy
blokadzie, `hook_specific_output.additional_context` przy wstrzyknięciu tekstu. Wyjście puste =
brak akcji. Hooki w Vibe żyją w `hooks.toml` (osobno od `config.toml`) i ładują się przy starcie
sesji. Stan instalacji i test: `bash scripts/doctor.sh` oraz `bash scripts/lint.sh`.

Wyłączenie: usunąć wpisy `diagnosta-*` z `hooks.toml` i zrestartować sesję. Skill działa dalej —
tracą moc wyłącznie bezpieczniki egzekwowane poza modelem.
