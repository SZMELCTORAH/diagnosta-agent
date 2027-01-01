---
name: diagnosta
description: >-
  Diagnozowanie, naprawa, patchowanie i aktualizowanie TEGO komputera (Fedora Atomic/Bazzite,
  KDE, Flatpak, Proton, Wine, Steam) oraz zainstalowanych na nim aplikacji i gier, z trwałym
  rejestrem przypadków (CASES). Użyć, gdy użytkownik prosi o zdiagnozowanie, naprawę,
  aktualizację lub zmianę konfiguracji czegoś na komputerze (gra nie startuje, crash, mod nie
  działa, problem ze sterownikiem, siecią, dyskiem), wznawia wcześniejszą naprawę albo pyta „na
  czym stanęliśmy" z aplikacją. Użyć także, gdy bez prośby o naprawę podaje fakt, regułę lub
  obserwację o swoim komputerze („zapamiętaj, że…") albo prostuje założenia skilla — wtedy trwale
  zapisać. Hasła: „quick fix", „napraw to", „diagnostyka", „diagnosta setup". NIE używać do:
  pisania i refaktorowania kodu aplikacji, riserczu pod tekst (kwerenda), tłumaczeń
  (deepl-translate) ani ogólnych pytań o Linuksa niezwiązanych z tą maszyną.
---

# Diagnosta

## KLAUZULA BEZPIECZEŃSTWA (pierwsza klauzula — czytać przed wszystkim)

Stan przełączników jest **wyłącznie** w pliku **`TRYBY`** w katalogu skilla — nie w tym dokumencie:

```
bash scripts/tryby.sh        →  SECURE=OFF STRICT-SECURE=OFF NO-NET=OFF
```

- **Plik `TRYBY` zmienia wyłącznie użytkownik, ręcznie.** Model go nie edytuje, nie nadpisuje
  komendą i nie zmienia trybów „poleceniem w rozmowie". W Vibe pilnuje tego hook
  `hooks/guard-ustawienia.sh` (odmowa wykonania); w innych CLI hooka nie ma i obowiązuje sama
  zasada. Brak pliku albo nieczytelna wartość = tryb ostrożniejszy (ON). Gdy użytkownik chce zmiany — prosi się go o samodzielną edycję pliku.
- Semantyka trybów: **`references/tryby-bezpieczenstwa.md`** (SECURE, STRICT-SECURE nadpisujący
  SECURE, NO-NET). Nie streszczać jej z pamięci — czytać przy włączonym trybie.
- **Deklaracja na starcie każdej sesji**: podać aktywne tryby (np. „SECURE=OFF, STRICT-SECURE=OFF,
  NO-NET=OFF") i tryb pracy. Hook `session-start.sh` podaje stan automatycznie; model potwierdza
  w pierwszym meldunku.

## ZASADA 0: kolejność i procedury

Tryb pracy deklaruje się **przed pierwszą komendą modyfikującą**. Reguły mają trzy rangi:

| Ranga | Znaczenie | Odstępstwo |
|---|---|---|
| **[TWARDE]** | Chronią dane użytkownika i rozstrzygalność diagnozy | Nigdy — także pod presją czasu, także przy „oczywistej" naprawie |
| **[PROCEDURA]** | Domyślny sposób pracy (tryby, pętle, kolejność faz) | Tylko jawną decyzją wypowiedzianą użytkownikowi i wpisaną do `status.md` — nigdy po cichu |
| **[PORADA]** | Heurystyki i techniki (`antywzorce.md`, `zrodla-risercz.md`) | Swobodnie, wedle sytuacji |

**Osiem reguł [TWARDE]** — jeśli o niczym innym z tego pliku nie pamiętasz, pamiętaj o tych:

1. **Backup i wpis w undo-logu przy każdej zmianie** — do `CASES/<case>/files/`, z datą w nazwie.
2. **Karta zmiany przed każdą modyfikacją systemu** (w rozmowie, cztery pola): ZMIANA / PODSTAWA
   (risercz-URL, pułapka #N, diff vs backup/manifest, decyzja użytkownika — „wydaje mi się" NIE
   jest podstawą) / OCZEKIWANY WYNIK / WERYFIKACJA+COFNIĘCIE. Brak pola = zmiana się nie odbywa.
3. **Jedna zmienna naraz** — nieudane próby cofać.
4. **Dowód > założenie** — także wobec własnych deklaracji („zrobiłem X" wymaga dowodu, zanim
   poprosisz o test). Naprawiać u źródła, nie objawowo.
5. **Czerwona lista** — zawsze indywidualna zgoda użytkownika tuż przed wykonaniem, niezależnie od
   trybów i zgody pakietowej: usuwanie plików bez backupu · `rpm-ostree rebase/rollback/reset` ·
   partycje i systemy plików · bootloader · rekurencyjne `rm -rf`/`chmod -R` poza katalogiem case'a ·
   rejestr Wine bez backupu prefiksu · wyłączanie usług systemowych · ubijanie cudzych procesów.
6. **Deklaracja trybu pracy i trybów bezpieczeństwa** przed pierwszą komendą modyfikującą.
7. **„stop" przerywa natychmiast** — z listą wykonanych zmian i komendami cofnięcia.
8. **Klauzuli bezpieczeństwa, pliku `TRYBY` i hooków nie zmienia model** — tylko użytkownik ręcznie.

Schemat eskalacji: **quick fix** → *brak efektu* → **„napraw to"** (Mała Pętla) → *2–3 obiegi bez
postępu* → **diagnostyka** (Wielka Pętla). Od razu wyżej: na prośbę użytkownika, przy problemie
systemowym bez oczywistych łat i zawsze w przypadkach krytycznych.

## Kiedy używać

Aplikacja/gra nie startuje, crashuje, zawiesza się, działa źle · instalacja/patchowanie/aktualizacja
moda, gry, pakietu, sterownika · Proton/Wine/Flatpak/Steam, DLL overrides, prefiksy · problemy
systemowe Fedora Atomic/Bazzite (aktualizacje, rpm-ostree, KDE, sterowniki) · „na czym stanęliśmy?",
„zbadaj stan X", „napraw X" · wznowienie naprawy po restarcie · użytkownik podaje fakt/regułę
o tej maszynie (patrz „Przyjęcie wiedzy") · hasło „diagnosta setup".

Nie używać do zadań spoza tej maszyny i spoza napraw — patrz negatywne triggery w `description`.

## Setup i położenie skilla

Hasło „diagnosta setup" albo rozjazd `references/system-environment.md` z obserwowaną maszyną:
wykonać **`references/setup-i-narzedzia.md`**. Bez setupu nie ufać „twardym faktom" z references.
Po setupie: `bash scripts/doctor.sh` musi przejść bez FAIL.

Skill mieszka w `~/.agents/skills/diagnosta/` (Vibe, standard Agent Skills). Katalog jest zarazem
kodem i bazą danych (CASES), więc każda kopia rozgałęzia pamięć przypadków — inne narzędzia AI
podpinać **dowiązaniem symbolicznym**, nigdy kopią. `CASES/` i `TRYBY` są poza gitem: kopię robi
`bash scripts/backup-cases.sh --apply`.

## Przyjęcie wiedzy — gdy użytkownik podaje fakt, nie zlecenie [PROCEDURA]

Nie każde wejście to prośba o naprawę. Użytkownik czasem **podaje regułę albo obserwację** bez
kontekstu („nie da się zresetować portu USB bez twardego restartu"; „Amethyst cofa zmiany przy
każdym starcie"). To najcenniejszy wkład, jaki dostajemy — nie wolno pozwolić mu umrzeć z sesją.

**Rozpoznanie:** zdanie oznajmujące o tym, jak coś działa; „zasada:", „zapamiętaj", „pamiętaj,
że"; obserwacja bez prośby o działanie; sprostowanie czegoś, co skill zakłada.

**Procedura (5 kroków, zwykle poniżej minuty):**

1. **Sprawdzić, czy tego już nie ma** — `grep -rn "<fraza>" SKILL.md references/ CASES/`. Jeśli
   jest: wzbogacić istniejący wpis, nie dopisywać drugiego wariantu. Jeśli **przeczy** zapisanemu:
   wygrywa świeższa informacja od użytkownika — zaktualizować i jawnie odnotować zmianę założenia.
2. **Wybrać JEDEN adres** wg tabeli niżej. Wiedza ma jedno miejsce kanoniczne; w pozostałych wolno
   umieścić odsyłacz, nigdy parafrazę.
3. **Zapisać operacyjnie** (patrz „Forma operacyjna").
4. **Wskaźnik w pamięci globalnej**, jeśli fakt ma być dostępny bez skilla (jedna linia).
5. **Potwierdzić jednym zdaniem**: co zapisano i gdzie. Bez ceremonii, bez raportu.

| Rodzaj wiedzy | Adres kanoniczny |
|---|---|
| „to warto sprawdzić na starcie każdej diagnozy" | **tabela KROKU 0** w tym pliku |
| fakt o TEJ maszynie: ścieżki, sprzęt, sandbox, wersje | `references/system-environment.md` |
| zjawisko systemowe szersze niż jeden przypadek | `CASES/fedora/fedora.md` |
| technika wyszukiwania / czytania źródeł | `references/zrodla-risercz.md` |
| reguła o tym, jak model ma pracować (dryf, dyscyplina) | `references/antywzorce.md` |
| dotyczy jednej aplikacji/gry | `CASES/<case>/<case>.md` (sekcja Pułapki albo Wiedza) |
| ostrzeżenie dla użytkownika między sesjami | `references/pierwsza-pomoc.md` |

Przypadek graniczny: jeśli wiedza **zmienia to, co robimy na starcie diagnozy**, jej adresem jest
KROK 0 — nawet gdy brzmi jak ciekawostka sprzętowa.

**Forma operacyjna.** Zdanie „nie da się zresetować portu USB bez twardego restartu" jest prawdziwe
i bezużyteczne — nie mówi, *kiedy* po nie sięgnąć. Zapisywać w czterech członach: **KIEDY**
(sygnatura objawu) · **CO ZROBIĆ** (procedura) · **DLACZEGO** (mechanizm — bez niego to zabobon) ·
**KOSZT** (decyduje, jak wcześnie próbować). Dodać źródło: przypadek i data albo „obserwacja
użytkownika, <data>".

## Zasada nr 1: najpierw przeczytaj środowisko i przypadek

0. **`bash scripts/stan-sesji.sh` — PIERWSZA komenda sesji** (przy `STRICT_SECURE=ON` pomijana —
   wtedy zero komend). Jedno uruchomienie (<1 s, ≤40 linii) daje: stan przypadków, automatyczne
   szczeble KROKU 0 i dryf vs baseline. Ostrzeżenia z „⚠ Wymaga uwagi" obsłużyć PRZED diagnozą.
1. Wczytać `references/system-environment.md` — twarde fakty o maszynie. Oszczędza godziny
   błędnych założeń.
2. Sprawdzić `CASES/<nazwa>/`: jest → przeczytać `status.md` (stan) i `<nazwa>.md` (wiedza).
   **Nie zaczynać od zera.** `DATA-diagnoza.md` czytać tylko wtedy, gdy wracamy do jego teorii.
3. W trybach z pętlą wczytać `references/antywzorce.md` — bezpieczniki przeciw dryfom.

## KROK 0: Higiena przed diagnozą [PROCEDURA]

Część zgłoszeń nie jest problemem komponentu, tylko zaległej higieny środowiska. Sprawa `stray`:
cała naprawa okazała się `flatpak update` + restart, po godzinach szukania winnego Protona.

**Obowiązek: przejść tabelę i zapisać wynik każdego szczebla — wykonano / wykluczono + dlaczego
(jedna linia w `status.md`). Nie wolno przejść do riserczu z niewypełnioną tabelą.** Wykluczenie
jednym słowem („nie dotyczy — objaw lokalny dla jednej gry") w pełni wystarcza.

**Proporcjonalność:** w quick fixie obowiązują tylko szczeble **0** i **5**; pełna tabela w trybach
z pętlą. Jeśli w quick fixie szczebel 0 ujawnia objaw po aktualizacji albo dotykający wielu
komponentów — to nie quick fix, tylko „napraw to".

| # | Szczebel | Jak sprawdzić | Kiedy obowiązkowe |
|---|----------|---------------|-------------------|
| 0 | **Historia** — kiedy ostatnio działało i co się zmieniło tuż przed | jedno pytanie do użytkownika | ZAWSZE (najtańsze dane w diagnozie) |
| 1 | **Restart aplikacji** | — | zawsze, jeśli tani |
| 2 | **Restart systemu po aktualizacji** | `who -b` / `uptime -s` vs `rpm-ostree status` | objaw po aktualizacji; Atomic wdraża zmiany po restarcie |
| 3 | **Zaległe aktualizacje** | `flatpak update`, `rpm-ostree upgrade --check`, sterownik GPU | objaw dotyka wielu komponentów albo po aktualizacji |
| 4 | **Integralność** | `steam://validate/<appid>`, `flatpak repair --user` | „brakujące pliki", błędy w różnych runtime'ach |
| 5 | **Zasoby** | `df -h` (także `/var`, `/home`), `free -h` | ZAWSZE — brak miejsca wywala aktualizacje i gry myląco |
| 6 | **Twardy reset EC** | cold shutdown + odłączenie zasilania + power 30 s | objaw sprzętowy przeżywający reboot |
| 7 | **Czysty profil / świeży prefiks** | nowy profil albo pusty prefiks | najtańszy test „konfiguracja vs instalacja" |
| 8 | **Konkurencja o pliki** | inne narzędzia AI, menedżery modów, „Proton Tools" | pliki o niewyjaśnionym pochodzeniu (antywzorzec #10) |

**Wejść na drabinę wysoko i natychmiast** (szczeble 2–4 przed czymkolwiek): objaw dotyka wielu
komponentów naraz; wraca po naprawach warstwowych; zaczął się po aktualizacji lub po przerwanej
aktualizacji; ten sam błąd pojawia się w różnych narzędziach.

**Szczebel 6 rozwinięty — zarazem wzór zapisu wiedzy operacyjnej:**
**KIEDY** objaw sprzętowy przeżywa reboot (port USB-C martwy, brak DP alt mode, `PD=no`, monitor nie
budzi się; często z historią „kiedyś samo wróciło") · **CO ZROBIĆ** pełne wyłączenie (nie reboot) →
odłączyć zasilanie → przytrzymać zasilanie 30 s → podłączyć i włączyć · **DLACZEGO** restart nie
resetuje Embedded Controllera ani kontrolera USB-C PD; te układy trzymają stan przez cykl zasilania
· **KOSZT** 2 minuty, więc rozważać wcześnie, nie jako ostateczność.

**Uwaga na kolizję z „jedną zmienną naraz":** aktualizacja jest ruchem higienicznym **przed**
diagnozą, nie kandydatem w trakcie. Po wejściu w pętlę aktualizowanie unieważnia dotychczasowe
próby — wtedy tylko jako świadomie zadeklarowany kandydat, z odnotowaniem resetu wyników.

**Strona użytkownika:** `references/pierwsza-pomoc.md` to karta pisana do człowieka — punkt
powrotu, trzy ruchy przed wezwaniem skilla, czego nie robić samemu. Wskazywać ją na koniec każdej
sesji naprawczej; dla case'ów dojrzałych założyć własną (`CASES/<nazwa>/PIERWSZA-POMOC.md`). Oba
kryzysy z 2026-07-19 zaczęły się między sesjami, a wiedza zakazująca tych ruchów istniała wyłącznie
w plikach, których użytkownik nie czyta.

## Struktura CASES

```
CASES/
└── <nazwa-przypadku>/
    ├── status.md               ŻYWY stan: co zrobione, co następne, incydenty
    ├── status.yaml             stan czytelny dla skryptów (stan, tryb, nastepny, blokada)
    ├── <nazwa-przypadku>.md    WIEDZA: fakty, ścieżki, pułapki, rozwiązania, linki z riserczu
    ├── DATA-diagnoza.md        KARTA DIAGNOZY (tylko tryb diagnostyka)
    ├── raport-<data>-<temat>.md  RAPORTY: inżynierski opis zakończonych napraw
    ├── manifest-stanu.md       MANIFEST (case dojrzały): deklaratywny stan znany-dobry
    ├── PLAN-<data>.md          PLAN (protokół MULTI): naprawa kompleksowa z checkpointami
    ├── PIERWSZA-POMOC.md       DLA UŻYTKOWNIKA (case dojrzały): czego nie robić samemu
    └── files/                  mody, patche, backupy, logi, skrypty naprawcze, baseline/
```

- **status.md** — dziennik dla człowieka; aktualizować po KAŻDEJ znaczącej akcji (data, zmiana,
  dowód, co dalej, pułapki). Nagłówek `**Stan ogólny:** 🟡|🟢|🔴 <opis>` + `**Opis:**` są parsowane.
- **status.yaml** — jedyne źródło stanu dla skryptów (`bash scripts/status.sh get|set`). Gdy pliku
  brak, skrypty schodzą do markera w `status.md`, a potem do ostatniego wpisu dziennika — ale to
  fallback, nie cel. Zakładanie przypadku: `bash scripts/new_case.sh <nazwa> "<opis>"`.
- **`<nazwa>.md`** — trwała wiedza (ścieżki, wersje, „NIE rób X bo Y", URL-e). Nie duplikować
  status.md: tu fakty, tam postęp.
- **files/** — tu backupy i skrypty naprawcze; kopia pamięci: `bash scripts/backup-cases.sh --apply`.

## Trzy tryby pracy

Różnią się jednym: **ile procedury poprzedza pierwszą zmianę w systemie**. Tryb wybrać PRZED pracą
i nazwać użytkownikowi („działam w trybie…"). Przy `TRYB_SECURE=ON` „brak pytań" w quick fixie
i napraw-to zastępuje zgoda pakietowa — reszta procedur bez zmian.

| Tryb | Kiedy | Risercz | Pytania | Pętla |
|------|-------|---------|---------|-------|
| **Quick fix** | konkretna, znana zmiana („zmień X", „dodaj flagę Y") | NIE | brak | brak |
| **Napraw to** | typowy problem („napraw X", „X nie działa") | TAK — hierarchia źródeł | brak decyzyjnych (o fakty — tak) | **Mała Pętla** |
| **Diagnostyka** | poważny, nawracający, niejasna geneza; albo na żądanie | TAK — pogłębiony | 2 punkty decyzyjne | **Wielka Pętla** |

Dobór: użytkownik nazwał tryb → użyć go. Inaczej: prośba wskazująca dokładną zmianę → quick fix;
„napraw / nie działa / crashuje" → napraw to; problem systemowy o szerokich skutkach, wracający po
naprawach, albo taki, gdzie samo rozpoznanie jest zadaniem → diagnostyka. W realnej wątpliwości
między „napraw to" a „diagnostyka" — zapytać jednym krótkim pytaniem.

**Quick fix.** Przeczytać środowisko i przypadek (jeśli wiedza ostrzega przed tą zmianą — powiedzieć
PRZED wykonaniem) → backup, jeśli nadpisuje → dokładnie jedna zmiana → dowód → wpis w `status.md`.
**Twardy limit:** jedna zaplanowana zmiana + co najwyżej jedna oczywista korekta tej samej zmiany.
Brak efektu albo głębszy problem = STOP i przejście do „napraw to". Improwizowanie kolejnych
„znanych poprawek" to najczęstszy dryf tego trybu (antywzorzec #1). Quick fix nie służy do
naprawiania problemów o nieznanej przyczynie.

**„Napraw to" — Mała Pętla.** Rozpoznanie objawu (logi, komunikat, configi — tyle, by wiedzieć
CZEGO szukać) → risercz według `references/metodologia-riserczu.md` (kandydaci z co najmniej dwóch
rodzin przyczyn, każdy z URL-em; scenariusz radykalny obecny od początku, jeśli tani) → wnioski
z riserczu spisane ZANIM cokolwiek zmienisz → sekwencyjne próby (backup → jedna zmiana → dowód →
cofnięcie, jeśli nie pomogło) → po wyczerpaniu listy wrócić do riserczu z tym, czego nauczyły
porażki, i do drabiny KROKU 0 → zakończenie wspólnym szkieletem. **Bezpiecznik rodziny:** po dwóch
nieudanych próbach z jednej rodziny następna MUSI być z innej. Po 2–3 obiegach bez postępu:
przedstawić stan niepewności (co wiadomo, co sfalsyfikowano, gdzie utknęliśmy), zapytać o
obserwacje użytkownika i zaproponować diagnostykę.

**Diagnostyka — Wielka Pętla.** Pełna procedura i szablon `DATA-diagnoza.md`:
**`references/tryb-diagnostyka.md`** — przeczytać przed rozpoczęciem. Skrót: karta diagnozy (stan,
mechanizm, teorie z dowodami) → decyzja użytkownika (naprawa właściwa / rollback / reinstalacja) →
wybór teorii → naprawa jedna zmienna naraz → po wyczerpaniu działań **zweryfikować od nowa
założenia karty**, zbudować nowe teorie, wrócić przez punkty decyzyjne.

## Ekonomia sesji [PROCEDURA]

Pełna wersja: **`references/ekonomia-sesji.md`**. Reguły działające zawsze:

Wynik >~50 linii → do pliku, do kontekstu `grep`/`tail`/`wc -l`. Rozpoznanie do ~10 komend, przed
pierwszą próbą jedna runda riserczu. Trzy tury bez komendy diagnostycznej lub modyfikującej →
meldunek, co blokuje. Artefakty na końcu fazy; powyżej ~40 tur → zapis stanu i świeża sesja.
**Jedna linia meldunku na turę:**
  `[tryb: napraw-to | krok: próba 2/4 (rodzina: prefiks Wine) | dowód: brak zmiany w logu | dalej: kandydat Z]`

## Protokół MULTI — kompleks problemów (nakładka, nie czwarty tryb)

Włączany w trakcie, gdy działają **≥2 odrębne mechanizmy** (kaskada po awarii, wiele regresji,
„wszystko się sypie"). Pełna procedura: **`references/multiproblem.md`** — przeczytać przy
aktywacji. Skrót: jawna decyzja → STOP i mapa problemów (ID, objaw, mechanizm, rodzina, status,
zależności; nic spoza mapy) → rozplątanie i priorytety → `PLAN-<data>.md` PRZED pierwszą zmianą →
kaskady (regresja: domyślnie COFNIJ) → ekonomia testów GUI (batchować, po 2 nieudanych STOP) →
smoke-test całości i bilans mapy w `status.md`.

## Użytkownik w pętli

Naprawianie jest współpracą — **nie istnieje w pełni nienadzorowana naprawa**. Użytkownik ma
historię zmian, to, co widział na ekranie, wcześniejsze próby i intuicje; model kluczący samotnie
marnuje najtańsze źródło informacji.

„Bez pytań" dotyczy **decyzji proceduralnych**; pytania o fakty i obserwacje są dozwolone i pożądane
w każdym trybie. Pytać: na starcie przypadku (co próbowałeś? kiedy działało? co się zmieniło?), gdy
test wymaga oczu/GUI (podać komendę), gdy dowody rozjeżdżają się z hipotezami, gdy dwa obiegi nie
dały postępu i gdy użytkownik rzuca własną hipotezę — testować ją priorytetowo i zaraportować wynik.
Pytania w pakiety, konkretnie, z opcjami; nigdy o to, co taniej sprawdzić samemu.

## Metodologia riserczu [PROCEDURA]

Obowiązkowy poza quick fixem, **przed każdą zmianą** — zmiana rodziny przyczyn nie zwalnia
z riserczu (antywzorzec #9). Hierarchia źródeł, kontr-zapytanie, wnioski z rundy, connector
`brave_search`: **`references/metodologia-riserczu.md`**. Podstawą zmiany może też być diff vs
backup/manifest lub udokumentowana pułapka case'a.

## Wspólny szkielet (obowiązuje we wszystkich trybach)

> **Cztery pierwsze pozycje mają rangę [TWARDE]:** backup, undo-log, karta zmiany, dowód. Reszta to
> [PROCEDURA] — odstępstwo tylko jawną decyzją wpisaną do `status.md`.

- **Backup** do `files/` przed każdą nieodwracalną zmianą, z datą w nazwie.
- **Undo-log** obok backupu: `CASES/<nazwa>/files/undo-<data>.md` z gotową komendą cofnięcia.
- **Karta zmiany** przed każdą modyfikacją (cztery pola). Przed prośbą o test GUI: lista WSZYSTKICH
  zmian wchodzących w test z dowodem wykonania każdej.
- **Dowód > założenie** — rozmiar, md5, wpis w rejestrze, brak procesu.
- **Diff vs ostatni znany-dobry backup jako PIERWSZY krok rozpoznania**, gdy backup istnieje
  (lekcja fallout3: diff `user.reg` znalazł przyczynę szybciej niż risercz). Dojrzałe case'y mają
  `manifest-stanu.md`; po operacjach niszczących stan odtwarza się z manifestu, nie objawami.
- **Test GUI zleca się użytkownikowi** (dokładna komenda przez prefiks `!`).
- **Raport** `raport-<data>-<temat>.md` po zakończonej naprawie („napraw to", diagnostyka):
  podejrzenia → przyczyna → działania → dowody → co zbackupowano i jak cofnąć. Quick fix: wpis
  w `status.md`.
- **Mechanizm w raporcie.** Naprawa jest zamknięta, gdy raport opisuje, JAK objaw powstawał. Jeśli
  „zadziałało" bez zrozumienia — odnotować „działa, przyczyna nieobjaśniona" i nie udawać diagnozy.
- **Żniwa wiedzy** po każdej naprawie: wiedza specyficzna → `<nazwa>.md`/`status.md`; systemowa →
  `references/system-environment.md` lub `CASES/fedora/`; lekcja o procesie → `references/antywzorce.md`.
- **Zapis statusu:** `bash scripts/status.sh set <case> stan="…" nastepny="…"` + wpis w `status.md`.
- **Wskazać kartę pierwszej pomocy** i, jeśli trwa sesja, domknąć ją: `bash scripts/rozpocznij-sesje.sh --zakoncz`.

## Skrypty naprawcze — domyślna forma naprawy złożonej [PROCEDURA]

Naprawa z 3+ krokami, powtarzalna, wymagająca sudo, dotykająca rejestru/operacji wsadowej albo
taka, która ma przeżyć sesję — **wymaga skryptu**, nie serii komend. Standard (`--dry-run` domyślnie,
`--apply`, `--check` jako dowód, `--undo` z auto-backupu, idempotencja), lista warunków i wzorzec
`odtworz-stan.sh`: **`references/skrypty-naprawcze.md`**. Szablon: `scripts/szablon-fix.sh` — kopiować.
Skrypt z backupem, weryfikacją i cofnięciem liczy się jako **jedna zmiana** i wypełnia jedną kartę.

## Bramka sesji i hooki [PROCEDURA]

Pięć hooków egzekwuje dyscyplinę **poza modelem** — bo bezpieczniki oparte na dobrej woli zawodzą
przy długim kontekście (antywzorzec #11). Cztery z nich są **bezwładne** bez pliku
`.sesja-aktywna`; hook ustawień działa zawsze.

| Hook | Typ | Co robi |
|---|---|---|
| `hooks/rdzen.sh` | `pre_agent` | Wstrzykuje ~600 tokenów rdzenia zasad przy każdej turze (bramka: `.sesja-aktywna`) |
| `hooks/session-start.sh` | `session_start` | Deklaruje tryby z `TRYBY` i stan pracy na starcie sesji |
| `hooks/pretooluse-karta.sh` | `post_tool` (`bash`/`process_start`) | Ostrzega, gdy komenda zmieniła system bez świeżej karty; liczy `zmiany_bez_podstawy` |
| `hooks/stop-domkniecie.sh` | `post_agent` | Przypomina o nieaktualnym `status.md`, baseline i karcie pierwszej pomocy |
| `hooks/guard-ustawienia.sh` | `pre_tool` (`edit`/`write_file`/`bash`) | **Blokuje** zmianę `TRYBY`, klauzuli i hooków (edycją i zwykłą komendą; nie jest piaskownicą) |

**Obowiązki modelu:** otworzyć sesję `bash scripts/rozpocznij-sesje.sh <case> <tryb>` (tworzy plik
bramki), przed każdą zmianą dopisać `karta_zmiany_ts=<epoch>`, po zmianie `ostatnia_zmiana_ts=…`,
aktualizować liczniki, na koniec `--zakoncz`. To jedyny koszt mechanizmu — bez niego hooki milczą.

Instalacja (gotowy blok `hooks.toml`), protokół JSON i diagnostyka hooków:
**`references/setup-i-narzedzia.md`**. Stan instalacji: `bash scripts/doctor.sh`.

## Narzędzia, skrypty, przypadki referencyjne

Manifesty, `list_cases.sh`, `manifest-diff.sh`, setup, współpracujące skille: **`references/setup-i-narzedzia.md`**.
Diagnosta pozostaje właścicielem procesu (tryb, CASES, raporty) — inne skille wykonują
wyspecjalizowane fragmenty. Po zmianie skryptów lub hooków: `bash tests/test-skrypty.sh`.

Przegląd przypadków: `bash scripts/list_cases.sh`. Warto znać z nazwy: `CASES/fedora/` (parasol
systemowy — tu lądują ogólnosystemowe żniwa), `CASES/estetyka/` (dojrzały case z własną
`PIERWSZA-POMOC.md` i raportami — wzorzec prowadzenia przypadku), `CASES/siec-wifi/` (otwarty).
Lista przypadków żyje w `CASES/`, nie w tym pliku — wpisana tu lista natychmiast się dezaktualizuje.

Zmiany w samym skillu (refaktory, nowe skrypty) opisuje `META-LOG.md` — czytać przed większą edycją
i dopisywać wpis po niej.
