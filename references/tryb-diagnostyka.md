# Tryb diagnostyka — pełna procedura (Wielka Pętla)

> Czytać przed rozpoczęciem trybu diagnostyka. Ten tryb jest dla problemów poważnych,
> nawracających lub o niejasnej genezie — tam, gdzie samo rozpoznanie jest zadaniem,
> a naprawa „na ślepo" grozi pogorszeniem stanu.

Rytm trybu: **rozpoznanie → karta diagnozy → decyzja użytkownika o charakterze działań →
decyzja użytkownika o teorii → naprawa → (wyczerpanie teorii) → Wielka Pętla: powrót do rozpoznania.**

Żadna zmiana w systemie nie następuje przed zamknięciem karty diagnozy i dwiema decyzjami użytkownika.
Wyjątek: odczyty i nieinwazyjna telemetria (logi, manifesty, kopie do `files/`) — te są częścią rozpoznania.

## Faza 1: Rozpoznanie i karta diagnozy (DATA-diagnoza.md)

Utworzyć `CASES/<nazwa>/DATA-diagnoza.md` według szablonu z końca tego pliku. Karta to case study —
ma być kompletna ZANIM padnie pierwsze pytanie do użytkownika. Zawartość obowiązkowa:

1. **Stan ogólny i historia** — kontekst instalacji i urządzenia: co to za instalacja (wersje,
   pochodzenie, modyfikacje), co się z nią działo (aktualizacje, wcześniejsze naprawy z `status.md`
   i raportów, zmiany sprzętu/systemu), od kiedy problem występuje i co się zmieniło tuż przed.
   Przy problemach systemowych: świeży manifest (`scripts/manifest-all.sh`).
   Obowiązkowy element karty: **wypełniona tabela drabiny z KROKU 0** (SKILL.md) — każdy
   szczebel z wynikiem „wykonano / wykluczono + dlaczego". Objaw rozlany na wiele komponentów,
   wracający po naprawach warstwowych albo świeżo poaktualizacyjny = najpierw środowisko,
   nie komponent (antywzorzec #6; lekcja: CASES/stray).
   Drugi obowiązkowy element, gdy w `files/` istnieje backup sprzed regresji: **diff vs backup
   jako pierwszy krok rozpoznania**, przed riserczem zewnętrznym (lekcja: fallout3 2026-07-19).
2. **Mechanizm problemu** — dokładne opracowanie: co go powoduje, jaka jest geneza i mechanizm
   powstawania. Kluczowe zestawienie: **jak funkcja MA działać według dokumentacji** (znaleźć i
   zacytować dokumentację — Context7, oficjalne docs, man) **vs jak faktycznie działa** (dowody:
   logi, komunikaty, obserwacje). Rozjazd między tymi dwoma opisami to serce diagnozy.
3. **Teorie przyczyn** — możliwe wytłumaczenia X, Y, Z…: każda z opisem mechanizmu
   („jeśli X prawdziwe, to objaw powstaje tak:…"), dowodami za/przeciw, oceną prawdopodobieństwa
   i listą działań naprawczych (x1, x2, x3…) z oczekiwanym wynikiem każdego działania.
4. **Podobne zgłaszane problemy** — risercz według `references/zrodla-risercz.md`: kto zgłaszał
   podobny objaw, na jakiej wersji/konfiguracji, co u niego pomogło. Każde znalezisko: URL + data +
   wersja, i do której teorii pasuje.

Kartę przedstawić użytkownikowi w streszczeniu (mechanizm + teorie), z odesłaniem do pliku.

## Faza 2: ASK USER #1 — ogólny charakter działań

Zdefiniować nie tylko plan napraw, ale **ogólny charakter możliwych działań** — i dać go do wyboru
użytkownikowi (AskUserQuestion). Standardowe opcje (dostosować do przypadku):

- **Naprawa właściwa** — próbujemy naprawić ten błąd według teorii z karty (najwięcej nauki,
  najdłużej, wynik niepewny).
- **Przywrócenie działającej wersji** — rollback do ostatniego znanego dobrego stanu
  (backup z `files/`, rpm-ostree rollback, downgrade wersji…) — szybkie, ale przyczyna zostaje niezbadana.
- **Reinstalacja bez zabawy** — czysta instalacja komponentu/aplikacji od zera — najpewniejsze
  przywrócenie działania, kasuje kontekst i lokalne modyfikacje (wskazać, co trzeba zbackupować).

Każdą opcję opisać z konsekwencjami (czas, ryzyko, co tracimy/zyskujemy) i zarekomendować jedną.
Dla opcji radykalnych (reinstalacja, pełny reset) policzyć wcześniej **rachunek scenariusza
radykalnego** (`references/antywzorce.md`, sekcja „Scenariusz radykalny"): sygnały, że reinstall
pomoże/nie pomoże, koszt odtworzenia i przenośność personalizacji, oraz odpowiedź na „co jeśli
nie pomoże?" — i ten rachunek pokazać użytkownikowi w opisie opcji, nie samą etykietę.
Jeśli użytkownik wybrał rollback lub reinstalację — wykonać je jako plan kroków z backupami i
dowodami (wspólny szkielet), odnotować w karcie, że przyczyna pozostała niezbadana, raport, koniec.

## Faza 3: ASK USER #2 — wybór teorii

Przy naprawie właściwej: przedstawić teorie z kartami działań i dać wybór (AskUserQuestion):

- **Teoria X** → działania x1, x2, x3
- **Teoria Y** → działania y1, y2, y3
- **Teoria Z** → działania z1, z2, z3

Rekomendować teorię o najlepszym stosunku prawdopodobieństwa do kosztu/ryzyka działań.

## Faza 4: Naprawa

Wykonywać działania wybranej teorii po kolei (x1 → x2 → x3), według wspólnego szkieletu:
backup przed zmianą, jedna zmienna naraz, weryfikacja dowodem, nieudane zmiany cofać.
Wynik każdego działania dopisywać do karty (sekcja „Przebieg napraw").

- Działanie potwierdza teorię i naprawia problem → raport, żniwa wiedzy, status; kartę zamknąć
  wnioskiem (która teoria była prawdziwa i skąd to wiemy).
- Działania teorii wyczerpane bez skutku → teoria sfalsyfikowana (odnotować w karcie).
  Wrócić do Fazy 3: krótkie ASK USER o kolejną teorię (lub kontynuować za zgodą wyrażoną wcześniej,
  np. „testuj kolejne teorie sam").

## Faza 5: Wielka Pętla

Po wyczerpaniu działań **wszystkich** teorii nie dokładać kolejnych łatek ad hoc. Wrócić na początek
i **weryfikować od nowa założenia**:

1. Ponownie przejść kartę diagnozy punkt po punkcie: co przyjęto za pewnik bez dowodu?
   (np. „config jest czytany", „to ta wersja biblioteki", „problem jest lokalny"). Każde niesprawdzone
   założenie sprawdzić dowodem.
2. Uwzględnić wszystko, czego nauczyły sfalsyfikowane teorie — one zawężają przestrzeń przyczyn.
   **Spojrzeć poziom wyżej:** jeśli sfalsyfikowane teorie leżały w jednej–dwóch rodzinach przyczyn
   (tabela w `references/antywzorce.md`), nowe teorie budować świadomie z INNYCH rodzin — w tym
   z poziomu środowiska (runtime, sterownik, system, aktualizacje) i drabiny ruchów globalnych.
   Wielokrotnie sfalsyfikowane teorie komponentowe to klasyczny sygnał, że przyczyna jest
   strukturalna (lekcja: CASES/stray — naprawą był `flatpak update` + restart, nie kolejny Proton).
3. Zaktualizować DATA-diagnoza.md (nowa iteracja — dopisać sekcję „Iteracja N", nie kasować historii:
   sfalsyfikowane teorie to dokumentacja).
4. Zbudować nowe teorie i wrócić do Fazy 2/3 (decyzje użytkownika) — po nieudanej iteracji charakter
   działań może się zmienić (np. rollback staje się rozsądniejszy niż dalsza naprawa).

Wielka Pętla vs Mała Pętla: Mała Pętla („napraw to") wraca do **wyszukiwania kolejnych rozwiązań**
przy niezmienionych założeniach; Wielka Pętla wraca do **weryfikacji samych założeń** i przebudowy teorii.

## Szablon DATA-diagnoza.md

```markdown
# Diagnoza: <nazwa-przypadku> — <temat problemu>

**Data otwarcia:** RRRR-MM-DD | **Tryb:** diagnostyka | **Iteracja:** 1
**Objaw (jedno zdanie):**

## 1. Stan ogólny i historia
### Instalacja i kontekst
- (komponenty, wersje, pochodzenie, modyfikacje)
### Historia urządzenia/instalacji
- (aktualizacje, wcześniejsze naprawy, zmiany przed wystąpieniem problemu)
### Od kiedy i w jakich warunkach występuje
-

## 2. Mechanizm problemu
### Jak MA działać (wg dokumentacji)
- (źródło + cytat/parafraza)
### Jak faktycznie działa (dowody)
- (logi, komunikaty, obserwacje — z datami)
### Rozjazd / geneza
- (gdzie mechanizm zawodzi i dlaczego objaw wygląda tak, a nie inaczej)

## 3. Teorie przyczyn
### Teoria X: <nazwa>  [prawdopodobieństwo: wysokie/średnie/niskie]
- Mechanizm: jeśli prawdziwa, objaw powstaje tak: …
- Za: … | Przeciw: …
- Działania: x1 (oczekiwany wynik…), x2 (…), x3 (…)
### Teoria Y: …
### Teoria Z: …

## 4. Podobne zgłaszane problemy
| Źródło (URL) | Data | Wersja/konfig | Co pomogło | Pasuje do teorii |
|---|---|---|---|---|

## 5. Charakter działań (decyzja użytkownika #1)
- Opcje przedstawione: naprawa / rollback / reinstalacja (+ konsekwencje)
- **Wybrano:** … (data)

## 6. Przebieg napraw (decyzje #2 i wyniki)
| Data | Teoria | Działanie | Wynik / dowód | Status teorii |
|---|---|---|---|---|

## 7. Wniosek
- (która teoria prawdziwa i skąd to wiemy / albo: iteracja zamknięta bez rozwiązania → Iteracja N+1)

---
## Iteracja 2 (jeśli Wielka Pętla)
### Zweryfikowane założenia z iteracji 1
- (założenie → jak sprawdzono → wynik)
### Nowe teorie
…
```
