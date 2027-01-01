# META-LOG — zmiany w samym skillu diagnosta

> Ten plik opisuje **zmiany w narzędziu**, nie w naprawianych systemach. Wpisy odwrotnie
> chronologiczne (najnowsze na górze). Czytać przed większą edycją skilla; dopisywać wpis po niej.
> Naprawy systemu i aplikacji opisują `CASES/<nazwa>/raport-*.md` — nie tutaj.

## 2026-12-31 (wieczór) — poprawki po przeglądzie refaktoru

**Kontekst.** Sprawdzenie deklaracji wpisu niżej na kopii skilla. Część nie działała tak, jak ją opisano,
a błędy skryptów naprawczych sprzed refaktoru zostały. Dowód poprawek: `bash tests/test-skrypty.sh`
(89 testów na kopii tymczasowej). Zmiany **niezacommitowane** — commit należy do użytkownika.

| Obszar | Było | Jest |
|---|---|---|
| `sweep-wine.sh`, sonda | wzorzec `proton` łapał `rclone mount proton-kod:`; `--kill` ubiłby Proton Drive | rozpoznanie po programie (`pidy_wine` w `common.sh`) |
| `szablon-fix.sh` | „COFNIĘTE" bez przywrócenia, mieszanie plików o tej samej nazwie i backupów różnych skryptów, brak cofania po błędzie w połowie, kod 0 po porażce, dry-run wykonywał kroki bez `run()` | backup po pełnej ścieżce i per skrypt, cofanie przy każdym przerwaniu, porównanie po cofnięciu, kod 1 przy porażce, dry-run tylko wypisuje |
| `description` | negatywne triggery wydłużyły opis do 1207 znaków; Vibe odrzuca skill powyżej 1024 | poniżej limitu, pilnuje `lint.sh` |
| Czerwona lista | przeniesiona do referencji czytanej przy trybie ON | z powrotem w rdzeniu (reguła 5), jedyne miejsce |
| `guard-ustawienia.sh` | przepuszczał `rm`, `sed -E -i`, `perl`, `process_start`, edycję zdania klauzuli i hooków; blokował odczyt | rozbiór komendy w `hooks/komendy.py`; **nie jest piaskownicą** (twardo: `sudo chattr +i TRYBY`) |
| `pretooluse-karta.sh` | ostrzegał przy `2>/dev/null`, milczał przy `rebase`, `disable`, `winetricks` | rozróżnia odczyt, zmianę i czerwoną listę |
| `tryby.sh` | `TRYB_SECURE = ON` czytane jako OFF; brak pliku = OFF | tolerancyjny zapis; wątpliwość = ON |
| `session-start.sh` | milczał, bo `/home` ≠ `/var/home` | porównuje ścieżki rozwinięte |
| Auto-baseline | pusty szablon zgłaszany jako baseline „bez zmian" | sonda, doctor i hook mówią wprost, że jest pusty |
| Sonda, szczebel 2–3 | oba testy restartu nie mogły zadziałać | `rpm-ostree status --json` |
| `zbierz-logi.sh` | tylko Steam Flatpak | wykrywa używanego klienta |
| `baseline.sh` | `eval` wywracał się na `Program Files (x86)`; sekcje ze spacją | bez `eval`; brak sekcji zgłaszany |
| `status.sh`, migracja | `\|` psuł odczyt, pola nie dało się wyczyścić, dawny zapis „Stan: …" ginął, mtime nadpisany | naprawione; stany `dysk`, `tropico3`, `estetyka` i daty odtworzone |
| `backup-cases.sh` | tokeny w archiwum, prawa 644, bez `TRYBY` | tokeny pominięte, 600, z `TRYBY` |
| `system-environment.md` | fakty o innym laptopie jako „twarde" | opis tej maszyny, stare wpisy oznaczone **[inny laptop]**, znacznik modelu sprawdzany przez sondę i setup |

**Przypadki.** Z dwóch pobocznych kopii skilla skopiowano 8 przypadków (`antigravity`, `przeniesienie-ai`,
`skyrim`, `yazi`, `battlefield`, `claude-desktop`, `fallout3`, `steam`), a do `fedora` scalono wiedzę i dziennik
z lipca. `fallout3` to stan z 10.07 — bez kryzysu z 19.07.

**Sprostowania do wpisu niżej:** pkt 5 (baseline `antigravity` pochodził z września), pkt 9 (kopia zawierała token),
pkt 12 (zakres blokady).

## 2026-12-31 — refaktor po przeglądzie: 14 punktów (P0/P1/P2)

**Kontekst.** Przegląd skilla wykazał rozdźwięk między deklaracjami a stanem wdrożenia: klauzula
bezpieczeństwa była mechanizmem honorowym i jednocześnie instrukcją, jak wyłączyć własne
ograniczenia; hooki istniały, ale nie były zainstalowane (`~/.vibe/hooks.toml` nie istniało);
baseline'y nigdy nie powstały, więc „dryf od ostatniej wizyty" nie zadziałał ani raz; konwencja
`**Stan ogólny:**` nie była przestrzegana w 7 z 16 przypadków; klucz Brave leżał w `.env` w formacie,
którego nic nie czyta; 15/16 przypadków nie miało kopii poza gitem. Do tego rdzeń `SKILL.md` miał
53 kB (~14,7 tys. tokenów) przy doktrynie własnej sekcji „Ekonomia sesji", która każe oszczędzać
kontekst.

### Co zrobiono — punkty 1–14

| # | Punkt | Realizacja | Dowód |
|---|-------|-----------|-------|
| 1 | Przełączniki poza plikiem instrukcji | nowy plik `TRYBY` (OFF/OFF/OFF, `chmod 600`, w `.gitignore`); jedyny czytnik `scripts/tryby.sh` (`--export`, `--strict`, `--ensure`); klauzula w `SKILL.md` tylko odsyła | `bash scripts/tryby.sh` → `SECURE=OFF STRICT-SECURE=OFF NO-NET=OFF`; doctor: format 3/3, uprawnienia 600 |
| 2 | Hooki zainstalowane + nowy `session_start` | `~/.vibe/hooks.toml` z 5 wpisami `diagnosta-*`; nowy `hooks/session-start.sh` (deklaracja trybów + stan pracy, bramka: cwd skilla albo `.sesja-aktywna`); nowy `scripts/rozpocznij-sesje.sh` zamiast ręcznego wpisywania `.sesja-aktywna` | doctor: `wpisów diagnosta: 5`; smoke-test `session_start` zwraca `additional_context` + `system_message`; poza katalogiem skilla — pusto |
| 3 | Samotest | `scripts/doctor.sh`: 9 sekcji (przełączniki, hooki, bramka, przypadki, składnia, sekrety, budżet rdzenia, odsyłacze, repo), kod wyjścia 1 przy FAIL | `OK 18 / WARN 3 / FAIL 0` |
| 4 | Migracja konwencji statusu | `scripts/lib-status.sh` (wspólny odczyt: `status.yaml` → marker → ostatni wpis) + `scripts/normalize-cases.sh` (domyślnie dry-run); migracja **16/16** przypadków, bez zgadywania stanu (wpis „⚪ nieustalony — potwierdzić") | `normalize-cases.sh --apply` → „Zmigrowano: 16"; doctor: „każdy przypadek ma stan czytelny dla skryptów" |
| 5 | Auto-baseline | `stan-sesji.sh` zakłada baseline dla aktywnego przypadku, gdy go brak (nie dla wszystkich 16 — to byłby koszt bez decyzji) | baseline istnieje dla `antigravity`; dryf liczony; pozostałe 15 czeka na pierwszy kontakt (doctor ostrzega) |
| 6 | Rozbicie `SKILL.md` | 520 → 354 linie, 53 049 → 24 688 B. Tokenów nie mierzyłem tokenizerem — szacunek przy 3 znakach/token: **~16,8 → ~7,8 tys.**, spadek ~53% (niezależny od przyjętego stosunku); nowe referencje: `tryby-bezpieczenstwa.md`, `ekonomia-sesji.md`, `metodologia-riserczu.md`, `skrypty-naprawcze.md` (+ blok hooków w `setup-i-narzedzia.md`) | `doctor` i `lint`: budżet 400 linii / 28 kB — w normie; oba podają tokeny jako szacunek |
| 7 | Usunięcie sekcji `## Instrukcje` | treść zdeduplikowana do rang, trybów i wspólnego szkieletu; odrębna sekcja nie istnieje | `grep '^## Instrukcje' SKILL.md` — brak |
| 8 | Nazwy skryptów manifestu | `bash.sh…bash4.sh` → `manifest-1-system.sh`, `-2-dotfiles`, `-3-varia`, `-4-extras`; `manifest.sh` → `manifest-all.sh` (wejście); odsyłacze w README, `setup.sh`, `setup-i-narzedzia.md`, `tryb-diagnostyka.md` | `grep -rn 'bash[0-9]*\.sh'` — brak trafień poza `CASES/` (archiwum) |
| 9 | Kopia pamięci przypadków | `scripts/backup-cases.sh`: tar.gz do `~/.local/share/diagnosta-backups`, pomija pliki >20 MB i sekrety, trzyma 10 kopii; domyślnie dry-run | `--apply` → `cases-20261231-181756.tar.gz` (1,2 MB, 231 plików, 7,6 MB źródła) |
| 10 | `status.yaml` jako stan maszynowy | `scripts/status.sh get\|set <case>` (scalanie pól, walidacja pól, zapis atomowy); `new_case.sh` zakłada yaml od razu; `list_cases.sh` i `stan-sesji.sh` czytają yaml, nie prozę | round-trip: `set dysk stan=… nastepny=…` → `get` zwraca wartości; `list` pokazuje źródło `yaml` |
| 11 | Brave bez `.env` | risercz: domyślnie connector `brave_search`; usunięta instrukcja o `BRAVE_API_KEY` z `.env` w katalogu roboczym; `doctor` wykrywa sekret w plaintext | `references/metodologia-riserczu.md` sekcja „Wzmocnienie wyszukiwania"; doctor: WARN o `.env` |
| 12 | Blokada zmiany bezpieczników | `hooks/guard-ustawienia.sh` (`pre_tool`): odmawia edycji `TRYBY`, zapisu `SKILL.md` zawierającego klauzulę i nadpisania `TRYBY` komendą; zwykłe edycje `SKILL.md` przechodzą | smoke-testy A–E: TRYBY → `deny`, klauzula → `deny`, `echo … > TRYBY` → `deny`, zwykła edycja i `ls` → pusto |
| 13 | Negatywne triggery | `description` w `SKILL.md`: „NIE używać do: pisania/refaktorowania kodu aplikacji, riserczu pod tekst (kwerenda), tłumaczeń (deepl-translate), ogólnych pytań o Linuksa" | `lint.sh`: „description ma negatywne triggery" |
| 14 | Bramka jakości | `scripts/lint.sh`: `bash -n` wszystkich 28 plików, shellcheck (jeśli jest), bity x z `--fix`, frontmatter, martwe odsyłacze, sieroty w `references/`, budżet rdzenia | `Błędy: 0 | Uwagi: 2` (shellcheck niezainstalowany; 2 referencje celowo bez odsyłacza) |

### Zmiany towarzyszące (wynikające z powyższych, nieosobne punkty)

- `scripts/setup.sh`: lista kompletności 43 plików (było 26), `--init` zakłada `TRYBY`, sekcja 4
  sprawdza przełączniki i hooki.
- `hooks/stop-domkniecie.sh`: dodatkowy warunek świeżości `status.yaml` (obok `status.md`).
- `hooks/rdzen.sh`: reguła 8 mówi o `TRYBY` i hookach, wiersz stanu podaje tryby bezpieczeństwa.
- `scripts/list_cases.sh`: `--tylko-otwarte`, następny krok z `status.yaml`, wspólny czytnik stanu.
- `README.md`: przełączniki w `TRYBY` (nie w klauzuli), 5 hooków, tabela nowych skryptów, FAQ.
- `.gitignore`: `TRYBY`, `__pycache__/` (obok `CASES/`, `.env`, `.sesja-aktywna`).

### Decyzje i odstępstwa — jawne

1. **Budżet rdzenia: 400 linii / 28 kB** (~7 tys. tokenów), nie 150–200 linii z pierwotnej propozycji.
   Decyzja użytkownika w trakcie pracy: 400 linii może zostać, bez dalszej rewolucji. Osiągnięte
   354 linie / 24,7 kB. Progi w `doctor.sh` i `lint.sh` ustawione na 400 / 28 kB.
2. **Hooki zainstalowane na poziomie użytkownika** (`~/.vibe/hooks.toml`), bo skill jest globalny.
   Efekt: aktywna dopiero po restarcie sesji Vibe — w tej sesji nie działają.
3. **`session-start.sh` nie tworzy `.sesja-aktywna`** (pierwotny pomysł). Automatyczne tworzenie
   bramki włączyłoby pozostałe hooki w każdym projekcie tej maszyny. Zamiast tego jedna komenda:
   `scripts/rozpocznij-sesje.sh <case> <tryb>`.
4. **Guard blokuje przepisanie całego `SKILL.md`** (każdy pełny zapis zawiera klauzulę). To celowe:
   zwykłe, punktowe edycje przechodzą, więc żniwa wiedzy działają, a „przepisz skill i wyłącz
   secure" — nie.
5. **`normalize-cases.sh` nie zgaduje stanu.** Wpisuje „⚪ nieustalony — potwierdzić", bo wymyślony
   stan jest gorszy od jego braku (fałszywy fakt trafia do decyzji diagnostycznych).
6. **Zacommitowano wcześniejszą, niezacommitowaną zmianę użytkownika** w
   `references/system-environment.md` (Steam natywny, pułapka dodatków Steam z osobnym
   `installdir`) — osobny commit, treść nietknięta.
7. **`.env` nietknięty.** Sekret nadal leży na dysku; usunięcie i rotacja to decyzja użytkownika
   (dane uwierzytelniające, nie plik skilla).

### Weryfikacja (wykonane komendy i wyniki)

```
bash scripts/doctor.sh          → OK 18 | WARN 3 | FAIL 0
bash scripts/lint.sh            → Błędy: 0 | Uwagi: 2
bash scripts/normalize-cases.sh --apply   → Zmigrowano: 16
bash scripts/backup-cases.sh --apply      → cases-20261231-181756.tar.gz (1,2 MB)
bash scripts/stan-sesji.sh      → 16 przypadków, tryby w nagłówku, dryf liczony
bash scripts/status.sh list     → stan wszystkich 16 z yaml/md
smoke-testy hooków (A–E)        → deny dla TRYBY/klauzuli/`echo > TRYBY`, pusto dla zwykłych
```

Trzy WARN w `doctor` są zamierzone i mają właściciela: baseline dla 15 nieaktywnych przypadków
(koszt bez decyzji), sekret w `.env` (decyzja użytkownika), niezacommitowane zmiany w chwili
uruchomienia.

### Otwarte / do decyzji użytkownika

- **Zrotować klucz Brave** i zdecydować, czy `.env` ma zniknąć (domyślna droga: connector, bez klucza).
- **ShellCheck** niezainstalowany (`rpm-ostree install ShellCheck`) — `lint.sh` działa wtedy pełniej.
- **15 przypadków bez baseline** — założy się automatycznie przy pierwszym otwarciu sesji naprawczej
  dla danego case'a; ręcznie: `bash scripts/baseline.sh <case>`.
- **Hooki wymagają restartu sesji Vibe**, żeby zaczęły działać.
- `references/postmortem-2026-07-19-fallout3.md` i `references/testy-presyjne.md` nie mają odsyłacza
  w rdzeniu (lint to zgłasza) — celowo: pierwszy jest archiwum, drugi materiałem do testów presyjnych.
