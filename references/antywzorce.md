# Antywzorce i bezpieczniki procesu

> Czytać przy wejściu w tryb „napraw to" lub diagnostyka (Zasada nr 1). To lekcje z realnych
> przypadków (fallout3, stray, battlefield) + feedback użytkownika z 2026-07-19. Nie zastępują
> procedur — łatają typowe sposoby, w jakie model psuje ich wykonanie. Aktualizować w ramach
> żniw wiedzy, gdy nowy przypadek ujawni kolejny wzorzec (dobry lub zły).

## Złe wzorce (każdy z bezpiecznikiem)

### 1. Dryf quick fixu — inercja jednej ścieżki
Jak wygląda: model wybiera quick fix, pierwsza zmiana nie działa, więc improwizuje kolejne
„znane" poprawki bez riserczu i bez zmiany trybu; z każdą iteracją problem jest mniej
zrozumiały, a poprawki mniej dopasowane, aż urywa się odpowiedź.
**Bezpiecznik:** quick fix = dokładnie JEDNA zaplanowana zmiana (+ co najwyżej jedna oczywista
korekta tej samej zmiany, np. literówka w ścieżce). Druga nieudana próba lub jakakolwiek
niespodzianka = STOP, deklaracja zmiany trybu na „napraw to", risercz od zera. W quick fixie
NIE WOLNO wprowadzać zmian, których nie było w deklaracji.

### 2. Małżeństwo z hipotezą — jeden pakiet rozwiązań do skutku
Jak wygląda: wszystkie kolejne próby pochodzą z tej samej rodziny przyczyn, mimo że kolejne
porażki ją osłabiają. Przykłady: stray iter. 1 (validate SLR sniper → validate SLR 4.0 →
Proton 11 → GE-Proton — cztery ruchy z rodziny „narzędzie/runtime", a przyczyną było środowisko
Flatpaka); fallout3 iter. 1 (wszystko kręciło się wokół DLL winetricks, x2 wstrzymane i porzucone).
**Bezpiecznik:** po DWÓCH nieudanych próbach z tej samej rodziny przyczyn trzecia próba MUSI
pochodzić z innej rodziny (albo pętla wraca do riserczu z frazami spoza dotychczasowej teorii).
Lista kandydatów w Małej Pętli ma od początku zawierać rozwiązania z co najmniej dwóch rodzin.

Rodziny przyczyn (ściąga do klasyfikowania kandydatów):
| Rodzina | Przykłady |
|---|---|
| pliki aplikacji/gry | brakujący/uszkodzony plik, zła wersja, validate |
| konfiguracja aplikacji | INI/prefs/config, save, cache aplikacji |
| prefiks Wine | rejestr, DLL overrides, wersja Windows |
| narzędzie kompatybilności | build Protona/Wine, launch options |
| runtime/kontener | SLR, pressure-vessel, runtime Flatpaka, sandbox |
| sterownik/GPU | wersja sterownika, ICD, kolejność adapterów |
| system | zaległe aktualizacje, brak restartu, usługi, uprawnienia |
| warstwa zarządzająca | menedżer modów/launcher/deploy cofający zmiany |
| polityki bezpieczeństwa | sandbox Flatpaka, Mixed Content, SELinux |
| sieć/usługi zewnętrzne | serwery, konta, DRM, chmura |

### 3. Risercz potwierdzający („na odwal się")
Jak wygląda: 2–3 wyszukania sformułowane tak, by potwierdzić z góry przyjętą hipotezę; wyniki
lądują w tabelce bez wniosków; wszystkie źródła „pasują do teorii X" (fallout3 iter. 1 —
dosłownie tak wyglądała tabela podobnych problemów).
**Bezpiecznik:** po KAŻDEJ rundzie riserczu, zanim cokolwiek zostanie zmienione w systemie,
spisać **wnioski z riserczu** (2–4 zdania): co znaleziono, czego NIE znaleziono, które hipotezy
to wzmacnia, a które osłabia. Minimum jedno zapytanie ma być **kontr-zapytaniem** (fraza po
objawie/komunikacie, bez słów kluczowych własnej teorii) i minimum jedno znalezisko ma dotyczyć
innej rodziny przyczyn niż faworyzowana. Risercz służy falsyfikacji, nie potwierdzaniu.

### 4. Wiedza z treningu wygrywa ze znaleziskami
Jak wygląda: model „wie", jak coś działa, więc pomija albo zniekształca to, co znalazł;
wyszukane rozwiązania traktuje jako ozdobnik.
**Bezpiecznik:** świeże, datowane źródło dotyczące właściwej wersji > wiedza z treningu.
Gdy znalezisko przeczy założeniu (także zapisanemu w CASES/references) — wygrywa znalezisko:
zaktualizować kartę/wiedzę i JAWNIE odnotować zmianę założenia. Dobry wzorzec do naśladowania:
fallout3-muzyka (2026-07-06), gdzie risercz LAV/GStreamer wszedł na stałe do pułapek #8–#10.

### 5. Brute force bez mechanizmu
Jak wygląda: kolejne coraz mocniejsze ruchy (reset, podmiana, reinstalacja fragmentów) bez
umiejętności powiedzenia, JAK objaw powstaje; naprawa czasem „siada", ale przyczyna do końca
nieobjaśniona.
**Bezpiecznik:** przed trzecią próbą w pętli umieć wypowiedzieć jedno zdanie mechanizmu
(„objaw powstaje tak: …") albo wrócić do rozpoznania/riserczu. Raport końcowy bez opisanego
mechanizmu przyczyny = naprawa niezakończona (odnotować jawnie „działa, przyczyna nieobjaśniona").

### 6. Ślepota na poziom środowiska (patrzenie tylko w komponent)
Jak wygląda: model grzebie w komponencie (gra, prefiks, narzędzie), choć sygnały wskazują
poziom wyżej. Stray: kaskada „brak plików" w RÓŻNYCH runtime'ach = uszkodzone środowisko
Flatpaka; naprawą było `flatpak update` + restart (wykonane przez użytkownika, nie model).
Battlefield: „joining server" naprawiła polityka przeglądarki (Mixed Content), nie pliki gry.
**Bezpiecznik — drabina ruchów globalnych.** Kanon: **SKILL.md → „KROK 0: Higiena przed
diagnozą"** (pełna tabela ze szczeblami 0–8 i sygnałami obowiązkowej wspinaczki). Tu tylko
reguła pętli: drabinę przechodzi się na starcie pętli **i ponownie między obiegami**, jawnie
odnotowując przy każdym szczeblu „wykonano / wykluczono + dlaczego". Sygnały, że trzeba wejść
wysoko natychmiast: objaw dotyka wielu komponentów naraz; wraca po naprawach warstwowych;
zaczął się po aktualizacji lub przerwanej aktualizacji; ten sam błąd w różnych narzędziach.

### 7. Samotny model — użytkownik poza pętlą
Jak wygląda: model kluczy kolejne obiegi bez postępu, nie ujawniając stanu niepewności;
użytkownik nie wie, że proces stoi, choć często ma pod ręką kluczową obserwację (battlefield:
Mixed Content znalazł user; stray: update→restart wykonał user; fallout3: Teorię V podał user).
**Bezpiecznik:** po dwóch obiegach bez mierzalnego postępu spisać krótki stan: co wiadomo,
co sfalsyfikowano, gdzie jest niepewność — i zapytać użytkownika o jego obserwacje/pomysły,
zanim ruszy kolejny obieg. Hipotezy użytkownika testować priorytetowo i raportować ich wynik
wprost. Naprawianie jest współpracą — nie ma „nienadzorowanego naprawiania".

## Scenariusz radykalny (reinstall / czysta kopia) — rachunek, nie odruch

Propozycja „skasuj wszystko i zainstaluj od nowa" nie jest ani ostatecznością, ani wygodną
ucieczką — to kandydat jak każdy inny i wymaga przemyślenia TYM SAMYM rachunkiem, zanim padnie:

1. **Czy są sygnały, że reinstall pomoże?** ZA: przyczyna zawężona do plików/konfiguracji
   komponentu; świeża instalacja u innych działa; walidacja wykrywa różnice. PRZECIW: objaw
   środowiskowy (wiele komponentów, wraca po naprawach, zaczął się po aktualizacji) — reinstall
   komponentu nic nie da, a skasuje kontekst; wtedy reinstall może nie być opcją aż do końca.
2. **Koszt odtworzenia:** ile trwa czysta działająca kopia i co da się przenieść (save'y, mody,
   ustawienia, prefiks)? Uwaga: przeniesienie spersonalizowanych plików potrafi przenieść też
   problem — jeśli przyczyna może siedzieć w przenoszonym elemencie, przenosić etapami.
3. **„A co jeżeli reinstall NIE pomoże?"** — zadać sobie to pytanie ZAWSZE. Jeśli odpowiedź
   brzmi „wracamy do zera, tylko bez kontekstu" — scenariusz traci atrakcyjność. Jeśli
   „przynajmniej sfalsyfikujemy całe rodziny plików/konfiguracji" — zyskuje: reinstall bywa
   najtańszym eksperymentem falsyfikującym.
4. **Reinstall na starcie jest atrakcyjny**, gdy czysta kopia to minuty (np. ~8 min pobierania),
   personalizacja jest przenośna, a alternatywą są testy w ciemno (brak dokumentacji, odniesień,
   analogii, analiz). Wtedy przedstawić go użytkownikowi OD RAZU jako opcję z rachunkiem —
   zamiast godzin ślepych prób. Odwrotnie: instalacja mocno spersonalizowana (dziesiątki modów,
   ręczne patche) + niejasna przyczyna = rachunek zwykle na „nie".

Rachunek (sygnały za/przeciw, koszt, odpowiedź na „co jeśli nie pomoże") przedstawiać
użytkownikowi razem z opcją. Czerwona lista obowiązuje: kasowanie bez backupu zawsze za
indywidualną zgodą.

### 8. Dryf pod-problemów wewnątrz jednej deklaracji trybu (nowość: fallout3, 2026-07-19 wieczór)
Jak wygląda: sesja zaczyna się poprawną deklaracją trybu diagnostyka dla problemu A. W trakcie
naprawy problemu A ujawnia się problem B (inny mechanizm, np. skażenie prefiksu przez zewnętrzną
akcję usera), a po naprawie B — problem C (np. wydajność). Model kontynuuje "w tym samym trybie",
ale bez jawnego zamknięcia poprzedniego pod-problemu i otwarcia nowej Fazy 1 dla kolejnego — traci
się struktura (karta diagnozy rośnie chaotycznie, trudno odróżnić który dowód dotyczy którego
mechanizmu), a dyscyplina riserczu/dowodu słabnie z każdym kolejnym pod-problemem.
**Bezpiecznik:** gdy nowy objaw ma WYRAŹNIE inny mechanizm niż dotychczasowy (nie jest kolejną
iteracją tej samej Wielkiej Pętli, tylko osobnym zjawiskiem) — jawnie to nazwać ("to nowy
pod-problem w ramach tej sesji"), dodać nową sekcję w DATA-diagnoza.md z własnym numerem/nagłówkiem
(nie mieszać dowodów), i rozważyć skrócone przejście przez Fazę 1 (rozpoznanie) nawet jeśli
pomijamy formalne ASK USER przy oczywistej kontynuacji tej samej sesji.

### 9. Utrata dyscypliny riserczu mimo formalnej zmiany "rodziny przyczyn" (fallout3, 2026-07-19)
Jak wygląda: bezpiecznik #2 mówi "po dwóch nieudanych próbach z tej samej rodziny — trzecia z
innej rodziny", co model spełnia LITERALNIE (FSR→logging→vsync→fullscreen to różne rodziny), ale
bez robienia riserczu MIĘDZY tymi próbami — czyli formalnie różne rodziny, ale wciąż zgadywanie,
nie testowanie kandydatów z konkretnego źródła. User musiał to przerwać wprost ("działasz metodą
losowych zmian bez uzasadnienia"). Dopiero interwencja usera wymusiła risercz (WebSearch), który
w ciągu jednej rundy dał trafny, zewnętrznie potwierdzony trop.
**Bezpiecznik uzupełniający do #2:** zmiana rodziny NIE zwalnia z riserczu — risercz obowiązuje
przed KAŻDĄ zmianą w trybach "napraw to"/diagnostyka, niezależnie od tego, czy to pierwsza czy
czwarta próba w danym pod-problemie. Sam fakt zmiany rodziny bez riserczu to wciąż antywzorzec #3
w przebraniu.

### 10. Nieufność wobec plików o niejasnym pochodzeniu w środowisku wielu narzędzi AI (fallout3, 2026-07-19)
Nowe zjawisko: maszyna usera ma zainstalowanych kilkanaście różnych narzędzi/agentów AI z
potencjalnym dostępem do plików projektu (Cursor, Continue, Codex, Gemini/Antigravity CLI i inne —
patrz `~/.agents/skills/diagnosta` obok `~/.cursor`, `~/.continue`, `~/.codex`, `~/.gemini` itd.
w home usera). Znaleziono plik (`dxvk.conf`) z fabrykowanym komentarzem podpisanym "Diagnosta",
którego nie było w żadnym zapisie tego case'a — user potwierdził, że też go świadomie nie tworzył.
Pochodzenie pozostało nieustalone.
**Bezpiecznik:** plik konfiguracyjny/systemowy o nietypowej, niewyjaśnionej treści BEZ śladu w
CASES/status.md — traktować jako potencjalnie z niekontrolowanego źródła (inne narzędzie AI z
dostępem do plików, poradnik, przypadkowa wklejka). Nie ufać mu automatycznie nawet jeśli
"wygląda profesjonalnie" albo podszywa się pod ten skill. Zawsze zapytać usera o pochodzenie
PRZED oceną technicznej treści, i jawnie odnotować brak ustalonego autorstwa w raporcie/karcie —
to sygnał do ostrożności przy każdej kolejnej naprawie na tej maszynie, nie tylko przy tym pliku.

### 11. Dryf z rozcieńczenia kontekstu (pomiar 2026-08-06)
Jak wygląda: sesja zaczyna się poprawnie — tryb zadeklarowany, zasady wczytane — a po godzinie
model odchodzi od procedury „bez powodu": nie pod wpływem riserczu ani nowego dowodu, tylko
w trakcie analizy. Użytkownik odbiera to jako kaprys.
Mechanizm (zmierzony na realnych sesjach): średni kontekst wywołania **286 tys. tokenów**
(maks. 400 tys.). Zasady wczytane w turze pierwszej stanowią pod koniec sesji ok. 3% materiału
i konkurują z 5-tysięcznymi zrzutami procesów i logów. To nie jest wybór modelu — to funkcja
długości sesji.
**Bezpiecznik:** higiena kontekstu (duże wyniki komend do plików, nie do kontekstu —
`references/ekonomia-sesji.md`); przy dłuższej sesji ponowne przeczytanie sekcji „Rangi reguł" i KROKU 0
przed każdym nowym obiegiem pętli (mały koszt, przywraca zasady na wierzch); powyżej ~40 tur
przekazanie zmiany do świeżej sesji zamiast ciągnięcia „bo szkoda kontekstu".

### 12. Ceremonia zamiast diagnozy (pomiar 2026-08-06)
Jak wygląda: model produkuje dziesiątki tysięcy tokenów, a użytkownik nie widzi żadnego
działania — ani analizy w bashu, ani próby naprawy. Wygląda jak zawieszenie. Faktycznie model
wypełnia artefakty: kartę diagnozy, mapę problemów, plan, karty zmiany, wnioski z riserczu,
undo-log, raport, żniwa. W jednej zmierzonej sesji na 22 wywołania API przypadły **3 komendy
diagnostyczne i 8 zapisów plików**.
Przyczyna nie leży w modelu, tylko w tym, że skill wymagał ośmiu artefaktów, a nie miał ani
jednego budżetu na fazę. Dokumentowanie było jedyną czynnością jawnie nakazaną.
**Bezpiecznik:** budżety faz (rozpoznanie ~10 komend; jedna runda riserczu przed pierwszą
próbą); artefakty powstają na KOŃCU fazy, w trakcie tylko jednolinijkowe wpisy do dziennika;
**trzy tury bez komendy diagnostycznej lub modyfikującej = obowiązkowe wyjaśnienie
użytkownikowi**, co się dzieje i kiedy zacznie się działanie. Jeśli odpowiedź brzmi
„porządkuję dokumentację" — dokumentacja czeka, diagnoza nie.

### 13. Unikanie skryptu mimo formalnej zgody (analiza 2026-08-06)
Jak wygląda: model rozbija naprawę wielokrokową na serię pojedynczych komend, nawet gdy skrypt
byłby wyraźnie lepszy — i nawet gdy skill formalnie na skrypty pozwala. Po sesji nie zostaje
nic wykonywalnego; po operacji niszczącej stan odtwarza się objawami (fallout3: `csmt=3`
i `renderer=vulkan` nie figurowały w ŻADNYM zapisie case'a).
Przyczyna to nie ostrożność, tylko **kolizja reguł**: „jedna zmienna naraz" i „karta zmiany
przed każdą zmianą" powtórzone wielokrotnie i oznaczone jako bezwzględne, a zgoda na skrypty
— jedno zdanie bez rangi. Rachunek zawsze wychodził na pojedynczą komendę.
**Bezpiecznik (rozstrzygnięcie):** skrypt z wbudowanym backupem, weryfikacją (`--check`)
i cofnięciem (`--undo`) **liczy się jako JEDNA zmiana i wypełnia JEDNĄ kartę zmiany**.
Przy naprawie o 3+ krokach, wymagającej powtórzenia, sudo, formatu binarnego albo mającej
przeżyć sesję — skrypt jest formą WYMAGANĄ, nie opcjonalną (`references/skrypty-naprawcze.md`).

## Dobre wzorce (utrwalać)

- **Risercz, który zmienia zasady działania** — znaleziska wchodzą do pułapek/wiedzy i
  modyfikują dalsze postępowanie (fallout3-muzyka → pułapki #8–#10; battlefield → NPAPI/user.js).
- **Twarde fakty ponad narrację** — mtime plików, kody wyjścia, żywe procesy i timestampy
  rejestru rozstrzygają lepiej niż logi „chyba z tego uruchomienia"; zawsze sprawdzić mtime logu
  przed jego analizą (fallout3 2026-07-19: errata z nocnym logiem).
- **Jedna zmienna naraz + cofanie nieudanych prób** — jedyny sposób, by wiedzieć, co pomogło.
- **Dokumentowanie sfalsyfikowanych teorii** — sfalsyfikowana teoria zawęża przestrzeń
  i jest dorobkiem iteracji, nie porażką (stray: iteracja 2 wskazała właściwy kierunek).
- **Snapshot/reflink przed ryzykowną pracą** — tani punkt powrotu (battlefield: 64 GB prefiks
  ea-app w <1 s na btrfs).
- **Drabina ruchów globalnych ma szczebel poniżej restartu: twardy reset EC** (fedora-monitory,
  2026-07-25). Kanon wraz z mechanizmem i kosztem: **SKILL.md → KROK 0, szczebel 6**.
  Lekcja procesowa: objaw odporny na restart nie znaczy „ograniczenie platformy" — znaczy, że
  drabina ma szczebel niżej, niż sięgnęliśmy.
- **Zanim test zostanie uznany za sfalsyfikowany — sprawdzić, czy w ogóle się odbył** (fedora-monitory,
  2026-07-25): user zgłosił „nie pomogło" po procedurze wymagającej wyłączenia maszyny, a `who -b`
  pokazał ten sam boot — procedura nie była wykonana. Twardy fakt (boot time, mtime) przed
  odhaczeniem wyniku testu; „nie pomogło" bez śladu wykonania to nie falsyfikacja.
- **Nie ogłaszać „platform limit / nigdy nie działało" bez pytania usera o historię** (fedora-monitory,
  2026-07-25): model uznał brak DP alt mode za trwałe ograniczenie platformy; user jednym zdaniem
  („działało większość czasu tym samym kablem") zamienił diagnozę w regresję i otworzył drogę do
  naprawy. Rozróżnienie regresja vs brak wsparcia wymaga wiedzy usera — to pytanie zadawać PRZED
  zamknięciem wątku jako „niewykonalny".
- **Diff przeciwko backupowi sprzed regresji > risercz zewnętrzny, gdy taki backup istnieje**
  (fallout3, 2026-07-19: znaleziono brakujący `csmt`/`renderer` w rejestrze przez porównanie
  starego, działającego `user.reg` z backupu sprzed chaosu, z nowym, świeżym prefiksem — dowód
  bezpośredni, silniejszy i szybszy niż jakikolwiek poradnik). Jeśli w `files/` jest backup stanu
  sprzed pojawienia się objawu — PIERWSZYM krokiem rozpoznania powinien być diff, nie risercz
  zewnętrzny. Ta technika zasługuje na wejście do Fazy 1 procedury diagnostyki jako standardowy
  krok, gdy backup jest dostępny.
