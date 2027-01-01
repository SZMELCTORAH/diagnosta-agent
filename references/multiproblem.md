# Protokół MULTI — kompleks problemów

> Nakładka na tryby pracy (jak tryby bezpieczeństwa), NIE czwarty tryb. Czytać przy aktywacji.
> Geneza: fallout3, 2026-07-19 — trzy odrębne mechanizmy w jednej sesji (nawrót crasha →
> skażony prefiks → zapaść wydajności) rozjechały liniową procedurę diagnostyki.
> Postmortem: `postmortem-2026-07-19-fallout3.md`.

## Dlaczego nakładka, a nie czwarty tryb

Trzy tryby pracy różnią się **ilością ceremonii przed pierwszą zmianą** — to oś „jak ostrożnie".
Multiproblem to inna oś: **topologia przestrzeni problemów** — „ile mechanizmów i jak powiązane".
Osie są ortogonalne: kompleks problemów może się ujawnić w każdym trybie, zwykle W TRAKCIE
sesji (nie na starcie), więc musi być protokołem włączanym z środka pracy bez restartu procesu.
Czwarty tryb dublowałby kryteria wejścia diagnostyki i nie rozwiązywałby problemu, dla którego
powstaje: utraty struktury, gdy problemów robi się kilka.

## Czym jest multiproblem (a czym nie jest)

- Kolejne iteracje Wielkiej Pętli nad JEDNYM mechanizmem ≠ multiproblem.
- Multiproblem = w sprawie działają **≥2 odrębne mechanizmy** (różne rodziny przyczyn, różne
  naprawy, często różne objawy).
- Typowe źródła: kaskada (awaria/naprawa A pociąga B); wiele regresji po jednym wydarzeniu
  (reset, reinstalacja, przerwana aktualizacja); długa przerwa, w której stan zmieniał się
  bez nadzoru.

## Sygnały aktywacji (którykolwiek → włączyć protokół i ZADEKLAROWAĆ to userowi)

1. W trakcie naprawy pojawia się nowy objaw o wyraźnie INNYM mechanizmie.
2. Naprawa potwierdzona dowodem, a objaw „wraca" w innej postaci.
3. User zgłasza kilka dolegliwości naraz / „wszystko się sypie".
4. W tle zaszło wydarzenie o szerokich skutkach (reinstalacja, reset, seria zmian usera).

## Krok 1: STOP i mapa problemów

**Nie naprawia się niczego, czego nie ma na mapie.** Mapa = tabela w karcie diagnozy
(lub w PLAN.md, patrz Krok 4):

| ID | Objaw | Podejrzewany mechanizm | Rodzina | Status | Zależności |
|----|-------|------------------------|---------|--------|------------|

Statusy: `OTWARTY` / `W TOKU` / `ZAMKNIĘTY (dowód: …)` / `OCZEKIWANE-NASTĘPSTWO` / `ODŁOŻONY (powód)`.

Każdy nowy objaw w trakcie sesji przechodzi najpierw przez akt rejestracji na mapie — z jawną
decyzją: **nowy problem czy przejaw już zarejestrowanego?** Ten jeden rytuał zapobiega
niezauważonemu ześlizgnięciu się w nowy problem bez triage'u (antywzorzec #8).

## Krok 2: Rozplątanie — zależności

Dla każdej pary problemów określić: `NIEZALEŻNE` / `A-POWODUJE-B` / `A-MASKUJE-B` /
`WSPÓLNY-KORZEŃ`.
- `A-MASKUJE-B` (np. gra nie startuje → problemu wydajności nie widać): B dostaje status
  OCZEKIWANE-NASTĘPSTWO z warunkiem wejścia „po zamknięciu A" — jego pojawienie się po
  naprawie A to POSTĘP zgodny z planem, nie porażka naprawy A.
- `WSPÓLNY-KORZEŃ`: naprawiać korzeń, nie liście (por. drabina ruchów globalnych,
  antywzorzec #6).

## Krok 3: Priorytety

1. Najpierw to, co przywraca **obserwowalność** (bez startu gry nie zmierzysz FPS;
   bez logów nie zdiagnozujesz crasha).
2. Potem to, co **odblokowuje** inne naprawy (zależności z Kroku 2).
3. Przy równych: odwracalne i tanie przed kosztownymi.
4. Problemy ODŁOŻONE — jawnie i z powodem w mapie, nigdy „zapomniane".

## Krok 4: Plan przed realizacją (scenariusz)

Przy ≥2 aktywnych problemach albo każdej operacji złożonej (reset, migracja, seria powiązanych
zmian) spisać **PLAN do `CASES/<nazwa>/PLAN-<data>.md` PRZED pierwszą zmianą**:

- kolejność kroków; dla każdego: **cel / warunek wejścia / działania / dowód wyjścia
  (kryterium zamknięcia) / rollback / skutki uboczne do sprawdzenia po**;
- checkpointy testu GUI usera (drogie — batchować, Krok 5);
- dla operacji niszczących: lista strat wg manifestu stanu (patrz niżej) + procedura odtworzenia.

**Egzekucja: trzymać się planu.** Każde odstępstwo = wpisana do pliku rewizja planu (co i
dlaczego się zmienia) — nie improwizacja. To odwrócenie bodźców: koszt biurokratyczny
odstępstwa ma być wyższy niż koszt trzymania się procedury. Zmiana bez pokrycia w planie
lub rewizji nie ma prawa się wydarzyć.

## Krok 5: Ekonomia testów — offline przed GUI

„Jedna zmienna naraz" dotyczy PRÓB, nie testów usera. Rozróżniać:
- **weryfikacja OFFLINE** (grep rejestru/configów, mtime, log, HUD, md5, pgrep) — tania;
  wykonywana po KAŻDEJ zmianie, zawsze;
- **test GUI usera** — najdroższy zasób sesji; batchować niezależne, zweryfikowane offline
  zmiany do jednego testu; **licznik twardy: po 2 nieudanych testach GUI → obowiązkowy stop,
  synteza stanu niepewności i risercz/rewizja planu** (bezpiecznik #7 liczony w testach GUI,
  nie w teoriach — teoria „nowa" nie zeruje licznika).

## Krok 6: Kaskady — gdy naprawa rodzi problem

Taksonomia i domyślne reakcje:

1. **ODSŁONIĘCIE** — B istniał wcześniej, A go maskował. Normalne; dobry plan to przewiduje
   („po naprawie startu: pełny smoke-test, nie tylko start").
2. **ZNANE NASTĘPSTWO** — operacja typu X ma udokumentowane skutki uboczne (np. reset
   prefiksu gubi rejestracje COM i tweaki rejestru). Prowadzić w manifeście stanu case'a
   **listy skutków ubocznych operacji dużych** i po operacji ODTWARZAĆ stan z checklisty,
   zamiast odkrywać braki objawami.
3. **REGRESJA WYWOŁANA** — naprawa A stworzyła nowy problem B. Reakcja domyślna: **COFNIJ A**
   (od tego jest undo-log) i szukaj innej drogi; „fix-forward" (naprawianie B na wierzchu A)
   wyłącznie jawną decyzją z uzasadnieniem wpisanym do planu (przykład uzasadnionego
   fix-forward: reset prefiksu — świadoma operacja z znaną listą strat).

**Reguła nadrzędna: naprawa nie może stać się przyczyną następnej naprawy bez jawnej decyzji.**

## Manifest stanu docelowego (per case)

Dojrzały case (wiele napraw, spersonalizowany stan) utrzymuje `CASES/<nazwa>/manifest-stanu.md`:
**deklaratywny spis stanu znanego-dobrego** — klucze rejestru, pliki, wpisy configów, wersje,
opcje startowe — każdy element z komendą weryfikacji. Dziennik (historia) i pułapki (zakazy)
NIE zastępują manifestu: po operacji niszczącej stan odtwarza się z manifestu jak z checklisty,
a nie archeologią objawów. Aktualizować po każdej zmianie konfiguracji.
(Geneza: fallout3 — `csmt=3`/`renderer=vulkan`, krytyczne dla wydajności, nie figurowały
w ŻADNYM zapisie; po resecie prefiksu ich brak znaleziono dopiero diffem vs stary backup.)

## Mierniki sesji MULTI

- problemy: otwarte / zamknięte (z dowodem) / oczekiwane następstwa — bilans w mapie;
- jeśli przez 2 checkpointy otwiera się ≥ tyle problemów, ile się zamyka → stop, mapa
  przedstawiona userowi (nie kolejne próby);
- zmiany bez podstawy (patrz karta zmiany): licznik MUSI wynosić **0**;
- testy GUI usera: minimalizować batchowaniem; 2 nieudane → stop (Krok 5).

## Zakończenie: smoke-test całości

Sesja MULTI kończy się checklistą **pełnej funkcjonalności** (dla gry np.: start, wczytanie
save'a, FPS w grze, dźwięk/muzyka, kluczowe wcześniejsze fixy), nie testem ostatniego objawu.
Wynik do status.md; pozycje niesprawdzone wypisać JAWNIE jako otwarte — „naprawione" bez
smoke-testu to status „działa częściowo zweryfikowane".

---

## Karta zmiany — rytuał dyscypliny (obowiązuje TAKŻE poza MULTI, w każdej pętli)

Przed każdą zmianą w systemie wypisać w rozmowie 4 pola:

- **ZMIANA:** co dokładnie zostanie zrobione;
- **PODSTAWA:** źródło — risercz (URL), pułapka #N z case'a, diff vs backup/manifest, decyzja
  usera. „Wydaje mi się" / „zwykle pomaga" NIE jest podstawą;
- **OCZEKIWANY WYNIK:** co konkretnie ma się zmienić (obserwowalnie);
- **WERYFIKACJA + COFNIĘCIE:** jak sprawdzę (offline, jeśli się da) i jak wycofam.

Brak któregokolwiek pola = zmiana nie ma prawa się wydarzyć — wrócić do riserczu/planu.
Przed prośbą o test GUI usera: wypisać listę WSZYSTKICH zmian wchodzących w ten test wraz
z dowodem wykonania każdej (grep/mtime/md5) — prośba o test bez tej listy to błąd proceduralny
(lekcja: fallout3 2026-07-19, test na niewykonanej zmianie).
