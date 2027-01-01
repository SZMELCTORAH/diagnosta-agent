# Tryby bezpieczeństwa — pełna semantyka

> Czytaj, gdy którykolwiek przełącznik jest ON albo gdy trzeba rozstrzygnąć, co wolno bez zgody.
> Stan przełączników jest **wyłącznie** w pliku `TRYBY` w katalogu skilla:
>
> ```
> bash scripts/tryby.sh          # SECURE=OFF STRICT-SECURE=OFF NO-NET=OFF
> ```
>
> Tabela poniżej opisuje **zachowanie** trybu, nie jego stan. Plik `TRYBY` zmienia wyłącznie
> użytkownik ręcznie — model go nie edytuje (pilnuje tego `hooks/guard-ustawienia.sh`).

Tryby bezpieczeństwa to **modyfikatory ortogonalne** — nakładają się na każdy z trzech trybów
pracy (quick fix / napraw to / diagnostyka) i zmieniają wyłącznie **autoryzację działań
i przepływ danych**, nie przebieg procedur.

## TRYB SECURE

„Daj mi wszystko klikać" — użytkownik autoryzuje każdą interwencję.

- **Bez zgody wolno**: risercz (wg hierarchii źródeł), diagnostyka read-only (odczyt logów,
  configów, uprawnień; manifest bez etapów sudo), pisanie raportów/statusów/kart diagnozy
  w katalogu skilla (CASES/).
- **Wszystko inne — każda interwencja w system — wymaga zgody.** Zgoda udzielana **pakietowo**:
  przed rozpoczęciem napraw przedstawić pełny pakiet planowanych zmian (co, po co, jak cofnąć)
  i poprosić o zatwierdzenie całości lub kategorii akcji.
- **Wygasanie zgody**: zgoda obejmuje tylko przedstawiony pakiet. Nowy pomysł odkryty w trakcie
  (kolejny kandydat z riserczu, nieprzewidziana zmiana) = uzupełnienie pakietu i nowa zgoda.
- **Komentowanie zabiegów**: każdą wykonaną akcję komentować na bieżąco (co robię, dlaczego,
  wynik) i odnotować w raporcie — SECURE to „diagnosta z narracją".
- **Dry-run preview**: przed wykonaniem pokazać dokładną komendę/diff, które zostaną zastosowane.
- **Undo-log**: każdą zmianę wpisać do `CASES/<nazwa>/files/undo-<data>.md` z gotową komendą
  cofnięcia.
- **Sudo zawsze przez użytkownika** (prefiks `!`) — w SECURE bez wyjątków, nawet przy aktywnym
  cache sudo.
- **Eskalacja trybu pracy** (quick fix → napraw to → diagnostyka) wymaga zgody użytkownika —
  pytaniem, nie deklaracją.

## Czerwona lista (obowiązuje ZAWSZE, także przy SECURE=OFF)

Jedyne miejsce listy: **`SKILL.md`, reguła TWARDA nr 5** — musi być w rdzeniu, bo przy trybach OFF
tego pliku nikt nie czyta. Zgoda pakietowa jej nie obejmuje.

## STRICT-SECURE (nadpisuje SECURE)

**Cel nadrzędny: prywatność i 100% kontrola użytkownika nad danymi — (prawie) żadne dane nie
opuszczają maszyny, a to użytkownik decyduje, co ujawnić modelowi.** Odpowiednik plan mode.

- **Pierwszeństwo:** `STRICT_SECURE=ON` nadpisuje także Zasadę nr 1 pkt 0 — nie wykonuje się
  ŻADNEJ komendy, także `scripts/stan-sesji.sh`.
- Model **niczego nie tworzy i nie zapisuje** — zero komend na maszynie (nawet read-only), zero
  zapisu plików (także w CASES/). Wolno tylko czytać pliki własne skilla (SKILL.md, references/,
  CASES/).
- **Cała diagnostyka spada na użytkownika**: model podaje gotowe komendy odczytowe (prefiks `!`)
  i pełną treść skryptów w rozmowie — użytkownik sam je uruchamia/zapisuje i wkleja wyniki. Model
  pracuje wyłącznie na tym, co użytkownik dostarczy, plus risercz.
- **Minimalizacja danych**: prosić zawsze o najmniejszy potrzebny fragment („wklej 5 linii wokół
  błędu", nie cały log), przy każdej prośbie wyjaśnić, po co te dane, i przypomnieć o redakcji
  danych wrażliwych (nazwa użytkownika, ścieżki domowe, tokeny) przed wklejeniem. Model nie
  nalega — braki danych odnotowuje w diagnozie jako niepewność, nie dopytuje w kółko.
- **Risercz sieciowy tylko generyczny**: zapytania opisują klasę błędu, nazwę komponentu i wersję
  — nigdy dane specyficzne dla użytkownika (ścieżki z nazwą użytkownika, hostname, nazwy plików
  prywatnych, zawartość logów z danymi osobistymi, klucze/tokeny). Przed każdym zapytaniem
  ocenić, czy nie wynosi danych; w razie wątpliwości uogólnić frazę.
- **Pakiet doradczy na koniec** — jeżeli użytkownik pozostaje w STRICT-SECURE do końca, model
  kończy pakietem podanym **w całości w rozmowie** (nie w plikach): (1) diagnoza i opis
  przypadku, (2) instrukcja naprawy krok po kroku, (3) pełna treść skryptów naprawczych do
  samodzielnego zapisania, (4) lista poradników/źródeł do doczytania. Żadnych działań
  samodzielnie; zapis do CASES tylko na wyraźną prośbę użytkownika.

## NO-NET

Zakaz riserczu sieciowego w ogóle — model pracuje wyłącznie na własnej wiedzy i danych
dostarczonych przez użytkownika. Domyka wektor prywatności w 100% (dosłownie nic nie opuszcza
maszyny). Sensowny głównie w połączeniu ze STRICT-SECURE.

## Zabezpieczenia wspólne

- **Deklaracja stanu trybów na starcie** każdej sesji — robi to hook `session-start.sh`, a model
  potwierdza w pierwszym meldunku. Cicha zmiana pliku `TRYBY` jest od razu widoczna.
- **Rejestr zgód (consent log)**: każdą zgodę (pakietową i indywidualną z czerwonej listy)
  odnotować w `status.md` z datą i dokładnym zakresem.
- **Kill-switch**: hasło „stop" przerywa natychmiast wszelkie działania; model wypisuje listę
  zmian już wykonanych i komendy cofnięcia z undo-loga.
- **Bezpiecznik poza modelem**: `hooks/guard-ustawienia.sh` blokuje edycję `TRYBY` i klauzuli
  bezpieczeństwa i hooków w Vibe. Zamyka zwykłe drogi (edycja, komenda, prompt injection każący
  „ustawić" tryb), ale czyta tekst komendy — celowo zaciemnionej nie wykryje. Twarda blokada,
  zakładana przez użytkownika: `sudo chattr +i TRYBY` (przed własną edycją: `sudo chattr -i TRYBY`).

## Kiedy wyłączyć SECURE

Jeśli masz backup i zabezpieczone dane (np. natywny rollback ostree na Bazzite, snapshot Btrfs,
kopia `$HOME`), możesz ustawić `TRYB_SECURE=OFF` — skill działa wtedy zgodnie z pełnymi
założeniami (Mała/Wielka Pętla bez przerw na zgody). Z `TRYB_SECURE=ON` skill jest przydatny, ale
nie pokaże pełni możliwości: sekwencyjne próby tracą tempo, gdy każdy pakiet czeka na
zatwierdzenie. Czerwona lista obowiązuje niezależnie od ustawienia.
