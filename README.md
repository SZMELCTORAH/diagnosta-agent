# Diagnosta — dokumentacja użytkownika

> Ten plik jest dokumentacją **dla człowieka**. Instrukcją wykonawczą dla modelu jest `SKILL.md` — to tam mieszkają procedury i przełączniki bezpieczeństwa.

## Czym jest diagnosta

Skill do systematycznej diagnostyki i naprawy Twojego systemu (Fedora Atomic/Bazzite, Flatpak, Proton, Wine) oraz aplikacji i gier — działa w Vibe i innych CLI obsługujących standard Agent Skills. Dwie idee fundamentalne:

- **Trwała pamięć przypadków (CASES)** — każdy problem ma własny katalog ze statusem, wiedzą i plikami roboczymi. Naprawa przeżywa restart sesji; następnego dnia pytasz „na czym stanęliśmy ze zotero?" i praca toczy się dalej.
- **Dowód > założenie** — każda zmiana jest weryfikowana realnym dowodem (md5, rozmiar, wynik komendy), backupowana przed nadpisaniem i opisana tak, żeby dało się ją cofnąć.

## Szybki start

| Chcesz | Powiedz |
|--------|---------|
| naprawić coś konkretnego | „napraw X", „X nie działa", „X crashuje" |
| wprowadzić znaną zmianę | „zmień X", „dodaj flagę Y" |
| pełną diagnozę poważnego problemu | „diagnostyka X" |
| wznowić wcześniejszą pracę | „na czym stanęliśmy z X?" |
| przenieść skill na nową maszynę | „diagnosta setup" |
| **natychmiast przerwać wszystko** | **„stop"** — kill-switch: model przerywa działania i wypisuje wykonane zmiany + komendy cofnięcia |

Na starcie sesji skill deklaruje tryb pracy i aktywne tryby bezpieczeństwa, np. „działam w trybie napraw-to, SECURE=ON".

## Trzy tryby pracy

Tryby różnią się jednym: ile procedury poprzedza pierwszą zmianę w systemie.

| Tryb | Kiedy | Risercz | Pętla |
|------|-------|---------|-------|
| **Quick fix** | konkretna, znana zmiana | nie | brak |
| **Napraw to** | typowy problem do naprawienia | tak | Mała Pętla: rozpoznanie → risercz → sekwencyjne próby → risercz… |
| **Diagnostyka** | problem poważny, nawracający, o niejasnej genezie | tak, pogłębiony | Wielka Pętla: karta diagnozy (`DATA-diagnoza.md`) → teorie przyczyn → decyzje użytkownika → naprawa → rewizja założeń |

Ścieżka eskalacji: quick fix → (nie działa) → napraw to → (2–3 obiegi bez postępu) → diagnostyka. Możesz też wejść od razu w wyższy tryb, nazywając go wprost.

## Tryby bezpieczeństwa

Trzy przełączniki w pliku **`TRYBY`** w katalogu skilla — to jedyne źródło ich aktualnego stanu (README go nie duplikuje, żeby się nie rozjeżdżały). Zapis:

```
TRYB_SECURE=ON
STRICT_SECURE=OFF
NO_NET=OFF
```

Zmienia je **wyłącznie użytkownik, ręcznie** (plik ma tryb 600 i jest poza gitem). Model go nie edytuje i nie zmienia trybów poleceniem w rozmowie — w Vibe pilnuje tego hook `hooks/guard-ustawienia.sh`, który **blokuje** zwykłe próby. Hook czyta tekst komendy, nie jest piaskownicą; pewną blokadę daje `sudo chattr +i TRYBY`. Brak pliku lub nieczytelna wartość oznacza tryb ostrożniejszy (ON). Stan odczytasz jedną komendą:

```
bash scripts/tryby.sh        # SECURE=OFF STRICT-SECURE=OFF NO-NET=OFF
```

Tryby bezpieczeństwa są **nakładką** na tryby pracy — nie zmieniają procedur (pętle, raporty, CASES działają tak samo), zmieniają tylko to, kto autoryzuje zmiany i jakie dane wypływają.

### TRYB SECURE — „daj mi wszystko klikać"

- Model bez pytania prowadzi tylko: risercz, diagnostykę read-only (odczyt logów/configów) i pisanie raportów w katalogu skilla.
- **Każda interwencja w system wymaga Twojej zgody.** Zgoda jest **pakietowa**: przed naprawą dostajesz pełny pakiet planowanych zmian (co, po co, jak cofnąć) i zatwierdzasz całość albo wybrane kategorie.
- **Zgoda wygasa wraz z pakietem** — nowy pomysł odkryty w trakcie to uzupełnienie pakietu i nowa zgoda, nie samowolka.
- Każdy zabieg jest **komentowany na bieżąco** (co robię, dlaczego, wynik) i trafia do raportu.
- Przed wykonaniem widzisz **dokładną komendę/diff** (dry-run preview).
- Każda zmiana ląduje w **undo-logu** (`CASES/<nazwa>/files/undo-<data>.md`) z gotową komendą cofnięcia.
- **Sudo zawsze uruchamiasz Ty** (komenda z prefiksem `!`, którą wklejasz i wykonujesz sam), a eskalacja trybu pracy wymaga Twojej zgody.
- Zgody są **rejestrowane** w `status.md` case'a (consent log: data + zakres).

### CZERWONA LISTA — obowiązuje zawsze, nawet przy SECURE=OFF

Akcje nieodwracalne pytają o **indywidualną zgodę tuż przed wykonaniem**, niezależnie od wszystkiego: usuwanie plików bez backupu, `rpm-ostree rebase/rollback/reset`, operacje na partycjach, bootloader, masowe `rm -rf`/`chmod -R` poza katalogiem case'a, rejestr Wine bez backupu prefiksu, wyłączanie usług systemowych.

### STRICT-SECURE — pełna kontrola nad danymi

Filozofia: **100% kontroli użytkownika nad danymi. To Ty decydujesz, co ujawnić modelowi, a (prawie) żadne dane nie opuszczają maszyny.**

- Model **niczego nie tworzy, nie zapisuje i nie uruchamia** — zero komend na maszynie (nawet odczytowych), zero zapisu plików (także w CASES). Czyta tylko własne pliki skilla.
- **Cała diagnostyka spada na Ciebie**: model podaje gotowe komendy (`!`) i pełną treść skryptów w rozmowie — Ty je uruchamiasz i wklejasz wyniki (to, co uznasz za stosowne).
- **Minimalizacja danych**: model prosi o najmniejszy potrzebny fragment, tłumaczy po co, i przypomina o zredagowaniu danych wrażliwych przed wklejeniem. Nie nalega — braki traktuje jako niepewność diagnozy.
- **Risercz tylko generyczny**: zapytania sieciowe opisują klasę błędu i wersje komponentów, nigdy Twoje ścieżki, hostname, nazwy plików ani zawartość logów z danymi osobistymi.
- Jeśli zostaniesz w STRICT-SECURE do końca, dostajesz **pakiet doradczy w całości w rozmowie**: diagnozę i opis przypadku, instrukcję naprawy krok po kroku, pełną treść skryptów do samodzielnego zapisania oraz listę poradników do doczytania. Model nie wykonuje nic sam.

To tryb „konsultanta zewnętrznego" — odpowiednik plan mode.

### NO-NET

Całkowity zakaz riserczu sieciowego — model pracuje wyłącznie na własnej wiedzy i tym, co dostarczysz. W połączeniu ze STRICT-SECURE domyka prywatność w 100%: dosłownie nic nie opuszcza maszyny.

### Kiedy wyłączyć SECURE?

Jeśli masz **backup i zabezpieczone dane** (natywny rollback ostree na Bazzite, snapshot Btrfs, kopia `$HOME`) — możesz od razu ustawić `TRYB SECURE=OFF`. Skill działa wtedy zgodnie z pełnymi założeniami: Mała i Wielka Pętla toczą się bez przerw na zgody, a sekwencyjne próby rozwiązań nie tracą tempa. Z SECURE=ON skill jest przydatny, ale nie pokaże pełni możliwości. Czerwona lista chroni Cię niezależnie od ustawienia.

## Struktura katalogów

```
diagnosta/
├── SKILL.md            instrukcja dla modelu + KLAUZULA BEZPIECZEŃSTWA (pierwsze linie)
├── README.md           ten plik
├── references/         wiedza pomocnicza
│   ├── pierwsza-pomoc.md       ⭐ DLA CIEBIE: co zrobić przed wezwaniem skilla, czego nie robić samemu
│   ├── system-environment.md   twarde fakty o TEJ maszynie (maszyno-specyficzne!)
│   ├── tryb-diagnostyka.md     pełna procedura Wielkiej Pętli + szablon karty diagnozy
│   ├── antywzorce.md           bezpieczniki procesu — typowe sposoby, w jakie diagnoza dryfuje
│   ├── multiproblem.md         protokół MULTI (kilka problemów naraz) + karta zmiany
│   ├── zrodla-risercz.md       hierarchia źródeł riserczu + techniki wyszukiwania
│   ├── setup-i-narzedzia.md    setup na nowej maszynie, manifesty, narzędzia pomocnicze
│   └── testy-presyjne.md       metodologia sprawdzania, czy skill realnie zmienia zachowanie
├── scripts/            skrypty skilla (manifest, setup, new_case, szablon-fix…)
└── CASES/              rejestr przypadków
    └── <nazwa>/        np. zotero, siec-wifi, fedora
        ├── status.md            ŻYWY stan: co zrobione, co dalej, incydenty, consent log
        ├── <nazwa>.md           WIEDZA: fakty, ścieżki, pułapki, URL-e z riserczu
        ├── DATA-diagnoza.md     karta diagnozy (tylko tryb diagnostyka)
        ├── manifest-stanu.md    stan znany-dobry (case dojrzały)
        ├── PIERWSZA-POMOC.md    ⭐ DLA CIEBIE: instrukcja dla tego konkretnego przypadku
        ├── raport-<data>-*.md   raporty zakończonych napraw
        └── files/               mody, patche, backupy, logi, skrypty naprawcze, undo-logi
```

> [!IMPORTANT]
> Skill mieszka w `~/.agents/skills/diagnosta/` (na tej maszynie; standard Agent Skills — katalog
> skilli używanego CLI). Katalog jest zarazem instrukcją i bazą danych (CASES), więc każda kopia
> rozgałęzia pamięć przypadków — sprawdzone na własnej skórze 2026-08-06 (6 kopii, kanoniczna
> „zapomniała" naprawę BF3 i trzy narzędzia). Inne narzędzia AI podpinaj **dowiązaniem symbolicznym**,
> nigdy kopią: `ln -s ~/.agents/skills/diagnosta <katalog-skilli-innego-CLI>/diagnosta`.

## Skrypty

| Skrypt | Co robi | sudo |
|--------|---------|------|
| `scripts/manifest-all.sh [katalog]` | wrapper: uruchamia manifest-1-system.sh…manifest-4-extras.sh, pełny snapshot stanu systemu | częściowo |
| `scripts/manifest-1-system.sh` | pakiety, systemd, procesy, env, sieć, journalctl → `manifest.md` | tak |
| `scripts/manifest-2-dotfiles.sh` | dotfiles i configi z `.config` → `appendix.md` | nie |
| `scripts/manifest-3-varia.sh` | dyski, sprzęt, KDE, wersje narzędzi → `varia.md` | tak |
| `scripts/manifest-4-extras.sh` | repozytoria, narzędzia AI, Firefox, ściąga reinstalacji → `extras.md` | nie |
| `scripts/setup.sh [--init]` | sanity-check skilla i wykrycie środowiska; `--init` zakłada `TRYBY` | nie |
| **`scripts/tryby.sh`** | odczyt przełączników z `TRYBY` (`--export`, `--strict`, `--ensure`) | nie |
| **`scripts/rozpocznij-sesje.sh <case> <tryb>`** | otwiera/zamyka sesję naprawczą (bramka hooków); `--zakoncz`, `--pokaz` | nie |
| **`scripts/status.sh get\|set <case>`** | maszynowy stan przypadku (`status.yaml`): `stan`, `tryb`, `nastepny`, `blokada` | nie |
| **`scripts/normalize-cases.sh [--apply]`** | migracja starych przypadków do konwencji (marker + `status.yaml`), bez zgadywania stanu | nie |
| **`scripts/doctor.sh`** | samotest: przełączniki, hooki, baseline, składnia, sekrety, budżet rdzenia, odsyłacze, git | nie |
| **`scripts/backup-cases.sh [--apply\|--list]`** | kopia `CASES/` poza repo (`~/.local/share/diagnosta-backups`) | nie |
| **`scripts/lint.sh [--fix]`** | bramka jakości: `bash -n`, shellcheck, bity x, frontmatter, martwe odsyłacze | nie |
| `scripts/new_case.sh <nazwa> "<opis>"` | zakłada nowy katalog przypadku | nie |
| `scripts/list_cases.sh` | indeks przypadków: stan, opis, ostatni wpis — „na czym stanęliśmy?" | nie |
| `scripts/manifest-diff.sh <stary> <nowy>` | porównanie dwóch manifestów (inwentarz) | nie |
| `scripts/szablon-fix.sh` | szkielet skryptu naprawczego (`--dry-run`/`--apply`/`--check`/`--undo`) | nie |
| **`scripts/stan-sesji.sh`** | sonda otwarcia sesji: stan przypadków, higiena systemu, dryf od ostatniej wizyty. Możesz uruchomić sam, żeby zobaczyć, jak stoi maszyna | nie |
| **`scripts/baseline.sh <case>`** | zapamiętanie stanu przypadku; `--diff` pokazuje, co się zmieniło od ostatniej sesji | nie |
| **`scripts/sweep-wine.sh`** | pokazuje działające procesy Wine/Proton i ostrzega, gdy działają z różnych wersji naraz; `--kill` sprząta | nie |
| **`scripts/zbierz-logi.sh <case>`** | zbiera logi do plików i pokazuje krótkie podsumowanie zamiast zalewać rozmowę | nie |

## Hooki (wymagają jednorazowego włączenia)

Pięć hooków pilnuje dyscypliny poza modelem. Cztery są **bezwładne, dopóki nie trwa sesja
diagnosty** — bramką jest plik `.sesja-aktywna` (`bash scripts/rozpocznij-sesje.sh <case> <tryb>`).
Piąty, `guard-ustawienia`, działa zawsze — to on blokuje zmianę `TRYBY` i klauzuli bezpieczeństwa.

| Hook | Zdarzenie | Co robi |
|---|---|---|
| `hooks/rdzen.sh` | `pre_agent` | dokłada ~600 tokenów rdzenia zasad przy każdej turze — lekarstwo na to, że w długiej sesji model gubi własne reguły |
| `hooks/session-start.sh` | `session_start` | deklaruje tryby bezpieczeństwa i stan pracy, zanim padnie pierwsze słowo |
| `hooks/pretooluse-karta.sh` | `post_tool` (bash) | **ostrzega** (nie blokuje), gdy komenda zmienia system bez karty zmiany; prowadzi licznik |
| `hooks/stop-domkniecie.sh` | `post_agent` | na koniec tury sprawdza, czy status jest zapisany, baseline odświeżony i czy dostałeś kartę pierwszej pomocy |
| `hooks/guard-ustawienia.sh` | `pre_tool` | **blokuje** zmianę `TRYBY`, klauzuli bezpieczeństwa i hooków (tylko Vibe) |

Włączenie: gotowy fragment `hooks.toml` jest w `references/setup-i-narzedzia.md` (sekcja „Hooki
diagnosta — instalacja i protokół") — wklejasz do `~/.vibe/hooks.toml` i **restartujesz sesję**.
Stan instalacji sprawdzisz: `bash scripts/doctor.sh`. Wyłączenie: usunąć wpisy `diagnosta-*`
i zrestartować.

Skrypty manifestu **filtrują sekrety** (env, tokeny, .env). Etapy z sudo uruchamiaj sam przez prefiks `!`.

## Przenośność — nowa maszyna

Skill przenosi się w całości (katalog `diagnosta/` z CASES), ale wiedza o środowisku jest maszyno-specyficzna. Po przeniesieniu powiedz **„diagnosta setup"**: skill sprawdzi kompletność plików, wygeneruje świeży manifest, przepisze `references/system-environment.md` pod nową maszynę i zweryfikuje, które CASES jej dotyczą.

## FAQ / typowe scenariusze

**Gra nie startuje.** Powiedz „napraw <gra>". Skill wejdzie w tryb napraw-to: rozpozna objaw, poszuka rozwiązań (ProtonDB, trackery, fora), przedstawi pakiet zmian do zatwierdzenia (SECURE=ON) i będzie próbował kandydatów po kolei, jedna zmienna naraz.

**Chcę tylko diagnozę, żadnych zmian i pełną kontrolę nad danymi.** Ustaw `STRICT_SECURE=ON` w pliku `TRYBY` (albo powiedz „diagnosta: ustawiam STRICT-SECURE", a skill poda gotową komendę do wykonania przez Ciebie). Model poprowadzi Cię przez diagnostykę (Ty uruchamiasz komendy), a na końcu dostaniesz kompletny pakiet doradczy do samodzielnego wykonania.

**Jak cofnąć naprawę?** Zajrzyj do `CASES/<nazwa>/files/undo-<data>.md` — każda zmiana ma tam gotową komendę cofnięcia; backupy leżą obok w `files/`. Możesz też powiedzieć „stop" w trakcie — dostaniesz listę zmian i komendy cofnięcia od razu.

**Jak wyłączyć tryb secure?** Otwórz plik `TRYBY` i ustaw `TRYB_SECURE=OFF` — samodzielnie, w edytorze. Model tego pliku nie zmieni (blokada w hooku). Rób to, gdy masz backup/snapshot. Czerwona lista działa dalej.

**Skill grzebie mi w systemie bez pytania?** Przy SECURE=ON — nie powinien; każda interwencja poza riserczem i odczytem wymaga zatwierdzonego pakietu. Jeśli widzisz inaczej, przerwij („stop") i sprawdź, czy plik `TRYBY` nadal ma `TRYB_SECURE=ON` — stan trybów jest deklarowany na starcie sesji właśnie po to, żebyś to widział.
