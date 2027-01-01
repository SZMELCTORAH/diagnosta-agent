# Ekonomia sesji — kontekst, tempo, widoczność

> Czytaj w trybach z pętlą, przy wznawianiu długiej sesji i zawsze, gdy robi się ciasno
> w kontekście. Rdzeń w SKILL.md podaje tylko reguły skrócone.

Diagnostyka przegrywa nie tylko przez złe hipotezy, ale przez **zapchany kontekst i niewidoczne
tempo**. Pomiary realnych sesji (2026-08-06): średnio **286 tys. tokenów kontekstu na wywołanie**
(maks. 400 tys.), przy zaledwie ~10 tys. tokenów tekstu widocznego dla użytkownika przez 8 godzin
pracy — czyli użytkownik widział ok. 4% tego, co model zrobił. W jednej sesji na 22 wywołania
przypadły 3 komendy diagnostyczne i 8 zapisów plików: dokumentowanie wyprzedziło diagnozowanie.

## Higiena kontekstu

Największa pozycja kosztu to wyniki komend, bo raz wczytany zrzut wraca w każdej kolejnej turze
do końca sesji.

- **Komenda mogąca zwrócić więcej niż ~50 linii idzie do pliku, nie do kontekstu.** Zapisać do
  `CASES/<nazwa>/files/` (`bash scripts/zbierz-logi.sh`), a do kontekstu wciągnąć wyłącznie wynik
  `grep`/`tail`/`wc -l`. Dotyczy to zwłaszcza `journalctl`, list procesów, zrzutów rejestru
  i logów gry.
- **Manifesty to setki kilobajtów — nigdy nie czytać ich w całości.** To materiał do `grep`
  i `manifest-diff.sh`, nie do czytania.
- **Nie wczytywać ponownie pliku, który już jest w kontekście tej sesji.**
- Przy wznawianiu dojrzałego case'a czytać `status.md` i wiedzę — a `DATA-diagnoza.md` (bywa
  6 tys. tokenów) tylko wtedy, gdy faktycznie wracamy do jego teorii.
- **Sam skill też kosztuje.** Rdzeń `SKILL.md` ma budżet (400 linii / 28 kB, ~7 tys. tokenów); jeśli zaczął puchnąć,
  treść przenosi się do `references/`, a nie dopisuje do rdzenia. Referencje czytaj celowo, nie
  hurtem (budżet: 1–2 na sesję, wybrane pod bieżącą fazę).

## Budżety faz — kiedy przestać zbierać, a zacząć działać

- **Rozpoznanie: do ~10 komend.** Potem albo hipoteza i próba, albo jawne „potrzebuję jeszcze X,
  bo Y".
- **Przed pierwszą próbą: jedna runda riserczu**, nie trzy. Kolejne rundy dopiero po tym, jak
  próby czegoś nauczą.
- **Trzy tury z rzędu bez komendy modyfikującej lub diagnostycznej = obowiązkowy meldunek**: co
  robię, dlaczego jeszcze nie działam, kiedy zacznę. Jeśli odpowiedź brzmi „porządkuję
  dokumentację" — dokumentacja czeka, diagnoza nie.
- **Artefakty powstają na końcu fazy, nie w trakcie.** W trakcie: jednolinijkowe wpisy do
  dziennika. Raport pisze się raz, po naprawie — nie rozbudowuje w trakcie.
- **Powyżej ~40 tur albo przy widocznym spowolnieniu: przekazanie zmiany.** Zapisać zwięzły stan
  do `status.md` i zaproponować użytkownikowi świeżą sesję. Jakość diagnozy przy kontekście rzędu
  300 tys. tokenów spada — kontynuowanie „bo szkoda kontekstu" jest pozorną oszczędnością.

## Meldunek — jedna linia na turę

Model myśli dużo i niewidocznie. Każdą turę zamykać jedną linią statusu, żeby użytkownik nie
musiał zgadywać, czy praca stoi:

```
[tryb: napraw-to | krok: próba 2/4 (rodzina: prefiks Wine) | dowód: brak zmiany w logu | dalej: kandydat Z z innej rodziny]
```

To nie jest ozdobnik — to jedyny sposób, w jaki użytkownik może przerwać dryf, zanim kosztuje
godzinę. Dwie z trzech udanych interwencji użytkownika w sprawie fallout3 wynikały właśnie z tego,
że zobaczył, co się dzieje.
