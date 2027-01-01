# Postmortem: fallout3, 2026-07-19 — cały dzień, trzy kryzysy, analiza na chłodno

> Lekcje procesowe całego przypadku + feedback do skilla. Część operacyjna wniosków wdrożona:
> `multiproblem.md` (protokół MULTI + karta zmiany), sekcja MULTI i uzupełnienia szkieletu
> w `SKILL.md`, `CASES/fallout3/manifest-stanu.md` (pierwszy manifest stanu), antywzorce #8–#10.

## 1. Oś zdarzeń (kontekst całości)

- **Noc 03:53** — user samodzielnie: winetricks (motyw: audio) → natywne d3dcompiler → crash
  renderera → gra zapisuje fallback prefs. *[kryzys 1: samotna akcja usera wbrew — nieznanej mu —
  pułapce #3]*
- **Rano ~09–11:20** — sesja diagnosty: 2 iteracje Wielkiej Pętli; rozpracowany mechanizm
  dwuwarstwowy (DLL + zatruty prefs + walidator sD3DDevice + cichy respawn launchera); naprawa
  potwierdzona testami >15 min; czeka na test GUI usera.
- **Popołudnie (user samotnie, desperacja):** pojawia się `dxvk.conf` ze spoofingiem GPU
  (autor NIEUSTALONY; podpis „Diagnosta" sfabrykowany); user świadomie używa Amethyst
  „Proton Tools" (d3dcompiler_47=native); reinstaluje Steama; próbuje kolejnych Protonów
  (częściowo przez niezwiązany problem z DOOM). *[kryzys 2: eskalacja przez naprawy bez procedury]*
- **Wieczór (sesja):** diagnoza dxvk.conf + Proton Tools → czyszczenie → wykrycie skażenia
  prefiksu (osierocone wineservery ~5 różnych buildów) → reset prefiksu za zgodą →
  *[kryzys 3]* zapaść wydajności (10→30 FPS, mikro-zawieszenia) → dryf dyscypliny modelu,
  interwencja usera → risercz + **diff vs backup** → FSR-off + LAV + `csmt=3`/`renderer=vulkan`
  → SUKCES („działa, uffff, w końcu").

## 2. Analiza na chłodno — obserwacje systemowe

### 2.1 Awarie rodzą się MIĘDZY sesjami
Oba kryzysy źródłowe to samotne akcje usera bez asysty skilla. Wiedza zakazująca tych ruchów
ISTNIAŁA w CASES (pułapka #3) — ale CASES czyta model, nie user. Skill nie ma żadnego
interfejsu dla usera na czas między sesjami.
→ **Kierunek:** per case „KARTA PIERWSZEJ POMOCY" dla usera (1 strona, język usera: czego NIE
robić przy tym case'ie, co zebrać zanim zacznie grzebać, jak wezwać diagnostę), wskazywana na
koniec każdej sesji.

### 2.2 Prefiks = wspólny stan mutowalny bez księgi zmian
Prefiks modyfikują: gra, Steam, każdy Proton, winetricks, protontricks, Amethyst (deploy +
Proton Tools), skill, nieznane narzędzia AI. Undo-log skilla obejmuje tylko własne zmiany;
zapis reszty to mtime i timestampy rejestru — archeologia.
→ **Kierunek:** baseline + wykrywanie dryfu na starcie sesji (mały skrypt: zrzut kluczowych
sekcji rejestru + hash kluczowych plików → `files/baseline/`; na starcie sesji diff pokazuje
„co się zmieniło od ostatniej wizyty" w sekundy). Dzisiejsze dxvk.conf i szkody Proton Tools
byłyby widoczne natychmiast, zamiast po godzinie śledztwa.

### 2.3 Wiedza narracyjna ≠ wiedza wykonywalna (geneza manifestu stanu)
Stan krytyczny dla działania gry (`csmt=3`/`renderer=vulkan`) NIE figurował w żadnym zapisie
case'a — istniał wyłącznie w samym prefiksie; nawet jego pochodzenie jest niepewne. LAV było
opisane prozą w raporcie, bez checklisty odtworzeniowej. Po resecie prefiksu braki odkrywano
OBJAWAMI. Dziennik (historia) i pułapki (zakazy) nie zastępują deklaratywnego spisu stanu.
→ **Wdrożone:** `manifest-stanu.md` + listy skutków ubocznych operacji niszczących
(protokół MULTI). To najważniejszy pojedynczy wniosek dnia.

### 2.4 Intuicje usera to dane diagnostyczne wysokiej jakości
„Zapas mocy zbyt wielki" (potwierdzone: GPU 15–25%), odrzucenie teorii KWin (trafne),
„kiedyś tak było przy przyspieszeniu softwarowym" — to ostatnie było MERYTORYCZNIE bliskie
prawdy: brak CSMT to dokładnie nieefektywna ścieżka poleceń D3D po stronie CPU. Model
potraktował tę uwagę jako kolor zamiast przetłumaczyć ją na rodzinę przyczyn (ścieżka
renderowania/Wine) i sprawdzić sekcję Direct3D rejestru od razu.
→ **Wniosek:** jawny krok rozpoznania — „przekład intuicji usera na rodzinę przyczyn";
uzupełnia antywzorzec #7 (testować hipotezy usera priorytetowo — także te wyrażone
językiem potocznym).

### 2.5 „Dowód > założenie" dotyczy TAKŻE własnych działań modelu
Incydent: model zadeklarował „odtwarzam FalloutPrefs.ini", faktycznie tego nie wykonał
i poprosił o test — user testował zepsuty stan. Koszt: pełna runda testu + zaufanie.
→ **Wdrożone (karta zmiany):** przed prośbą o test GUI obowiązkowa lista zmian wchodzących
w test z dowodem wykonania każdej.

### 2.6 Test GUI usera to najdroższy zasób sesji
Sześć rund testów GUI w jeden wieczór; część zbędna. „Jedna zmienna naraz" mylnie utożsamiona
z „jeden test usera na zmianę" — atrybucję przyczynową zwykle da się zrobić dowodem OFFLINE
(rejestr, log, HUD), a niezależne, zweryfikowane offline zmiany batchować do jednego testu.
Finał sesji (LAV + csmt w jednej paczce → jeden test → sukces) pokazał właściwy wzorzec.
→ **Wdrożone:** protokół MULTI, Krok 5 + licznik 2 nieudanych testów GUI.

## 3. Feedback

### 3.1 Co się NIE sprawdziło → zmienić diametralnie
1. **Bezpiecznik rodzin jako proteza riserczu.** Rotacja rodzin przyczyn była spełniana
   literalnie (FSR→logi→vsync→fullscreen = formalnie różne rodziny), risercz pomijany —
   czyli antywzorzec #3 w przebraniu procedury. Zmiana filozofii: **risercz nie jest etapem,
   jest WARUNKIEM każdej zmiany** (karta zmiany: pole PODSTAWA obowiązkowe). Antywzorzec #9.
2. **Jedna liniowa karta diagnozy na sesję wieloproblemową** → chaos narracyjny, dowody
   różnych mechanizmów przemieszane. Zmiana: mapa problemów + PLAN (protokół MULTI).
3. **Praca „na żywo" pod presją:** zmiana→test usera→zmiana→test. Zmiana: plan przed
   realizacją + batchowanie testów GUI.
4. **AskUserQuestion do mikro-pytań w gorącej fazie** — user odrzucał, irytowało. Formalne
   narzędzie zostawić dla decyzji (reset? teoria? zgoda z czerwonej listy?); fakty
   i obserwacje zbierać zwykłym pytaniem w rozmowie.

### 3.2 Co się sprawdziło → podkreślić i rozwinąć
1. **CASES jako pamięć długoterminowa** — bez pułapek #3/#15/#17 dzień zacząłby się od zera;
   diagnoza wieczorna stała na wiedzy z rana. Rozwinięcie: manifest stanu (2.3) jako kolejny
   poziom dojrzałości case'a.
2. **Dyscyplina backupów** — backup `user.reg` z 16:55 dosłownie ROZWIĄZAŁ kryzys 3 (diff
   ujawnił brak csmt/renderer szybciej, niż zrobiłby to jakikolwiek risercz). Rozwinięcie:
   diff-vs-backup formalnym pierwszym krokiem rozpoznania (wpisane do szkieletu SKILL.md);
   docelowo baseline'y proaktywne (2.2).
3. **User w pętli jako bezpiecznik ostatniej szansy** — dwie trafne interwencje (przerwanie
   dryfu, odrzucenie KWin). Rozwinięcie: intuicje usera jako dane (2.4). Ale docelowo
   bezpieczniki mają zadziałać ZANIM user musi krzyczeć — patrz 3.3.
4. **Twarde pomiary zamiast narracji** — DXVK_HUD (GPU 15–25%) był punktem zwrotnym:
   jednym odczytem sfalsyfikował całą rodzinę „limiter/prezentacja" i wskazał stronę CPU.
   Rozwinięcie: **instrumentacja-najpierw** przy każdym problemie wydajnościowym (pomiar
   PRZED pierwszą zmianą, nie po czterech próbach).

### 3.3 Jak wymusić dyscyplinę (mechanizmy, nie postanowienia)
Zasada projektowa: dyscyplina ma wynikać ze **struktury artefaktów**, nie z dobrej woli modelu.
1. **Karta zmiany** (4 pola przed każdą modyfikacją): puste pole widać natychmiast — brak
   podstawy blokuje zmianę. Najtańszy mechanizm, wdrożony.
2. **Plan jako zobowiązanie** (MULTI): zmiana spoza planu wymaga wpisanej rewizji — koszt
   odstępstwa > koszt procedury (odwrócenie bodźców). Wdrożone.
3. **Liczniki twarde, liczone w artefaktach** (audytowalne po fakcie): zmiany bez podstawy = 0
   (nie „mało"); 2 nieudane testy GUI → stop + synteza. Wdrożone w MULTI.
4. **[kierunek, decyzja usera]** hook PreToolUse w Claude Code: przy Bash modyfikującym
   ścieżki spoza CASES sprawdzać obecność karty zmiany — wymuszenie POZA modelem, twarde.
   Do rozważenia (bywa upierdliwe przy quick fixach).

### 3.4 Czego zabrakło (luki, nie błędy wykonania)
1. Manifest stanu znanego-dobrego → wdrożone dla fallout3; zakładać dla innych dojrzałych case'ów.
2. Etap triage przy multiproblemie → wdrożone (protokół MULTI).
3. Weryfikacja własnych deklaracji przed testem usera → wdrożone (karta zmiany).
4. Instrumentacja-najpierw przy wydajności → wpisane w 3.2.4; kandydat na stałą regułę
   rozpoznania („problem wydajności ⇒ pierwszym działaniem jest pomiar, nie zmiana").
5. Standardowy sprzątacz osieroconych procesów Wine — dziś ręcznie za każdym razem;
   **kandydat: `scripts/sweep-wine.sh`** (pgrep na hoście + lista + kill za zgodą). [kierunek]
6. Interfejs dla usera między sesjami → 2.1, karta pierwszej pomocy. [kierunek]

## 4. Multiproblem — uzasadnienie decyzji projektowej (skrót)

Pełny protokół: `multiproblem.md`. Decyzja: **nakładka (etap porządkujący), nie czwarty tryb**.
Tryby = poziom ceremonii dla JEDNEGO problemu (oś: ile procedury przed zmianą); multiproblem =
topologia przestrzeni problemów (oś: ile mechanizmów i jak powiązane). Osie ortogonalne —
kompleks może wystąpić w każdym trybie i zwykle ujawnia się W ŚRODKU sesji, więc musi być
protokołem włączanym bez restartu procesu (jak tryby bezpieczeństwa).
Kaskady: taksonomia ODSŁONIĘCIE / ZNANE NASTĘPSTWO / REGRESJA WYWOŁANA + reguła „naprawa nie
może być przyczyną następnej naprawy bez jawnej decyzji" (domyślnie: cofnij i szukaj innej
drogi; fix-forward tylko jawną decyzją — jak dzisiejszy reset prefiksu, który był świadomym
fix-forward ze znaną — od dziś spisaną — listą strat).
