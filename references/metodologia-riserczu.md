# Metodologia riserczu

> Czytaj przy pierwszej rundzie riserczu w sesji. Skrót reguł jest w rdzeniu SKILL.md.

Risercz jest obowiązkowy w trybach „napraw to" i diagnostyka, **przed każdą zmianą, nie tylko
przed pierwszą**. Jego celem jest zrozumienie **mechanizmu** usterki i wyselekcjonowanie
kandydatów sprawdzonych przez społeczność — nie potwierdzenie własnego pomysłu.

## Hierarchia źródeł i mechanika wyszukiwania

Kolejność: **dokumentacja → issue trackery projektu → fora i społeczności dystrybucji (ProtonDB,
r/linux_gaming, Universal Blue) → bazy troubleshootingu i poradniki**. Pełne tabele źródeł per
dziedzina, techniki zapytań, wychodzenie poza standardowy wachlarz i zasady czytania wyników:
**`references/zrodla-risercz.md`** — czytać przy pierwszej rundzie riserczu w sesji.

Gdy standardowe źródła nie dają odpowiedzi, szukać dalej, nie szerzej tym samym: poradniki
moddingowe, YouTube, archiwa forów i Discordów, archive.org, wyszukiwanie w kodzie źródłowym
(skąd pochodzi komunikat), changelogi wydań przy podejrzeniu regresji.

## Wnioski i falsyfikacja (obowiązkowa część każdej rundy riserczu)

Risercz bez wniosków się nie liczy. Każdą rundę wyszukiwań zamyka krótka synteza (2–4 zdania,
w rozmowie i w dokumencie roboczym case'a): **co znaleziono, czego NIE znaleziono, które hipotezy
to wzmacnia, a które osłabia**. Dopiero po niej wolno zmieniać system. Zasady jakości:

- Risercz służy **falsyfikacji**, nie potwierdzaniu — min. jedno zapytanie to kontr-zapytanie
  (sam objaw/komunikat, bez słów kluczowych faworyzowanej teorii), a wyniki wspierające inne
  rodziny przyczyn raportować, nie pomijać.
- **Świeże, datowane znalezisko dotyczące właściwej wersji wygrywa z wiedzą z treningu.** Gdy
  znalezisko przeczy założeniu (także zapisanemu w CASES/references) — zaktualizować wiedzę
  i jawnie odnotować zmianę założenia.
- Dwa–trzy wyszukania „pod tezę" to antywzorzec #3 (`references/antywzorce.md`) — sygnał, że
  runda jest do powtórzenia.

## Wzmocnienie wyszukiwania

- **Domyślnie: connector `brave_search`**, jeśli jest dostępny w sesji. Zapytania formułować jak
  w hierarchii źródeł (nazwa komponentu + wersja + dokładny komunikat). Connector nie wymaga
  klucza w plikach i nie zostawia sekretu na dysku.
- **Plik `.env` w katalogu skilla nie jest już źródłem klucza.** Poprzednia instrukcja („jeśli
  w `.env` jest `BRAVE_API_KEY`…") była martwa: plik miał format, którego nic nie czytało, a klucz
  leżał w plaintext. Jeśli klucz jest potrzebny do własnego skryptu — trzymać go w menedżerze
  haseł, eksportować przez `export BRAVE_API_KEY=…` w sesji powłoki i nie zapisywać na dysku.
- **`NO_NET=ON` unieważnia oba powyższe** — zero zapytań sieciowych, praca na wiedzy własnej
  i danych od użytkownika.
