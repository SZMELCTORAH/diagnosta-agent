# Skrypty naprawcze — domyślna forma naprawy złożonej

> Czytaj, gdy naprawa ma więcej niż dwa kroki, wymaga sudo albo ma przeżyć sesję.
> Szablon: `scripts/szablon-fix.sh` — kopiować, nie pisać od zera.

Skrypt naprawczy nie jest ostatecznością ani fanaberią — dla napraw wielokrokowych jest **formą
domyślną**. Powód jest twardy: to jedyny artefakt naprawy, który przeżywa sesję. Lekcja fallout3
(postmortem, pkt 2.3): stan krytyczny dla działania gry (`csmt=3`/`renderer=vulkan`) istniał
wyłącznie w prefiksie, w żadnym zapisie case'a — po resecie prefiksu odtwarzano go **objawami**,
nie checklistą.

## Kiedy skrypt jest WYMAGANY (nie „dozwolony")

1. naprawa ma **3 lub więcej kroków**;
2. trzeba ją będzie **powtórzyć** po tym, jak coś ją cofnie (menedżer modów, deploy, reset prefiksu,
   aktualizacja);
3. wymaga **sudo** — i tak wykonuje ją użytkownik, więc lepiej, żeby dostał sprawdzony artefakt niż
   listę komend do przeklejania;
4. dotyczy **formatu binarnego, rejestru albo operacji wsadowej** (load order, masowa zmiana
   plików);
5. ma **przeżyć sesję** — czyli wchodzi do stanu znanego-dobrego case'a.

> **Skrypt z wbudowanym backupem, weryfikacją i cofnięciem liczy się jako JEDNA zmiana i wypełnia
> JEDNĄ kartę zmiany.** Nie łamie reguły „jedna zmienna naraz" — bo jest jedną, atomową,
> odwracalną interwencją, którą weryfikuje własny `--check`. To rozstrzygnięcie usuwa realną
> kolizję, przez którą model domyślnie wybierał serię pojedynczych komend i nie zostawiał po sobie
> nic wykonywalnego.

## Standard skryptu

- `set -euo pipefail`; **domyślnie `--dry-run`**, wykonanie dopiero na `--apply`;
- `--check` — sama weryfikacja, kod wyjścia 0 = stan docelowy (to jest DOWÓD naprawy);
- `--undo` — cofnięcie z automatycznego backupu; przy nieudanej weryfikacji skrypt cofa się sam;
- idempotentny — ponowne uruchomienie na naprawionym stanie nie robi nic;
- zapisany w `CASES/<nazwa>/files/` jako `napraw-<co>.sh` i **zostawiony na stałe** — jest częścią
  dokumentacji naprawy;
- pokazany i objaśniony użytkownikowi przed uruchomieniem (w `TRYB_SECURE=ON`: dry-run preview
  obowiązkowo).

## `odtworz-stan.sh` dla case'ów dojrzałych

`manifest-stanu.md` opisuje stan znany-dobry prozą; jego wykonywalny odpowiednik (`--check`
weryfikuje wszystkie pozycje, `--apply` odtwarza) zamienia checklistę w narzędzie. Po każdej
operacji niszczącej stan odtwarza się jednym uruchomieniem, zamiast odkrywać braki objawami.

Przy złożonych skryptach — jeśli są zainstalowane w używanym CLI — korzystać z wyspecjalizowanych
skilli/agentów do skryptów bash (lista: `references/setup-i-narzedzia.md`). Przed commitem
uruchamiać `bash scripts/lint.sh` (składnia + shellcheck, jeśli jest).
