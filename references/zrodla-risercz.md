# Źródła riserczu internetowego

> Gdzie szukać przyczyn, znanych błędów i rozwiązań. Risercz to obowiązkowa część planu naprawy
> (patrz `references/metodologia-riserczu.md`): z niego pochodzą hipotezy przyczyn i opis podobnych kejsów.
> Zawsze notować w planie: skąd pochodzi informacja + data + czy dotyczy naszej wersji/dystrybucji.

## Zasady riserczu

- **Szukać po dokładnym komunikacie błędu** (w cudzysłowie), potem po objawie + technologia ("game X crash on launch proton").
- **Filtrować po świeżości** — rozwiązania dla Proton 7 czy Fedory 38 bywają nieaktualne albo szkodliwe.
- **Preferować źródła z dowodami** (logi, commity, odpowiedzi maintainerów) nad "u mnie działa".
- **Zapisywać URL-e znalezisk** w `CASES/<nazwa>/<nazwa>.md` — risercz nie może przepadać między sesjami.
- Uwaga na specyfikę użytkownika: **Bazzite (immutable) + Flatpak** — wiele porad z forów zakłada
  klasyczną Fedorę/Arch i `dnf install` w bazie; tłumaczyć na rpm-ostree/Flatpak/distrobox.
- **Każdą rundę zamykają pisemne wnioski** i co najmniej jedno kontr-zapytanie — patrz
  `references/metodologia-riserczu.md` („Wnioski i falsyfikacja") i `antywzorce.md` #3. Risercz bez wniosków się nie liczy.

## Mechanika wyszukiwania — know-how

### Porządek pracy: od objawu do mechanizmu
Kolejność pytań, na które risercz ma odpowiedzieć (w tej kolejności, nie na skróty):
1. **Co ten błąd/objaw ZNACZY?** (dokumentacja, kod źródłowy, opis stałej błędu — np. `0xc0000135` = STATUS_DLL_NOT_FOUND)
2. **Kto go miał?** (trackery, fora — z jaką wersją/konfiguracją)
3. **Co u nich pomogło?** (kandydaci z URL-ami)
4. **Dlaczego to działa?** (mechanizm — bez tego kandydat jest zgadywanką)

### Techniki zapytań
- **Najsilniejsze tokeny** to unikaty z logów: kody błędów (`0xc0000135`), nazwy funkcji
  (`init_ntdll_so_funcs`), nazwy plików (`ld.so.cache`), dokładne frazy w cudzysłowie.
  Zapytanie z takim tokenem bije każde opisowe.
- **Angielski przede wszystkim** (masa materiału technicznego), ale frazy polskie też próbować —
  poradniki konsumenckie i wątki PL czasem trafiają lepiej.
- **Operatory**: `site:github.com "fraza"`, `site:reddit.com`, `intitle:`, minus-słowa
  (`-windows` przy problemach linuksowych), wersja w zapytaniu i bez niej.
- **Schodzenie ze szczegółowości**: zero wyników → zdejmować najbardziej specyficzne człony
  po jednym (ścieżki, wersje, nazwy własne), aż coś się pojawi; potem zawężać z powrotem.
- **Synonimy objawu**: crash / exits / closes / won't launch / black screen / bounces back /
  silent exit — różne społeczności nazywają to samo inaczej; przejść 2–3 warianty.
- **Zapytania naiwne są legalne i bywają najlepsze**: „jak naprawić X", „X nie działa po
  aktualizacji", „X wont launch fix". Nie wstydzić się „google: jak rozwiązać X" — poradnik
  konsumencki potrafi zawierać rozwiązanie, którego nie ma na trackerach.

### Wychodzenie poza standardowy wachlarz
Gdy tabele źródeł poniżej nie wystarczają, korzystać z CAŁEGO wachlarza i szerzej:
- **YouTube** — tutoriale i troubleshooting (tytuły/opisy indeksowane przez wyszukiwarki);
- **wyszukiwarki forów i Discordów** (wiele serwerów ma publiczne archiwa/indeksy), stare fora
  przez `site:`;
- **archive.org / cache** — martwe linki ze starych wątków wciąż bywają najlepszym źródłem;
- **przeszukiwanie kodu źródłowego** (GitHub code search, grep.app) — gdy trzeba zrozumieć
  MECHANIZM: skąd pochodzi komunikat, co sprawdza funkcja, kiedy program wychodzi;
- **changelogi i diffy wydań** — przy podejrzeniu regresji po aktualizacji (co zmieniono między
  wersją działającą a zepsutą).

### Czytanie wyników i koniec rundy
- O wartości wyniku decydują: **data, wersja, podobieństwo konfiguracji** — nie pozycja na liście.
  Jedna odpowiedź maintainera > dziesięć „u mnie działa".
- **Ustalenia negatywne też są wynikiem** („nikt nie zgłasza X na wersji Y") — zapisywać je we
  wnioskach, bo zawężają przestrzeń przyczyn.
- **Kiedy przerwać**: gdy dwie kolejne serie zapytań nie wnoszą nic nowego — wrócić do pętli
  z tym, co jest, spisać wnioski i testować; risercz w kółko to też forma inercji.

## Gry i modding

| Źródło | Co tam znaleźć |
|--------|----------------|
| **ProtonDB** (protondb.com) | Raporty użytkowników per gra: która wersja Protona działa, launch options, tweaki. Pierwszy przystanek przy "gra nie startuje na Steam/Proton". Szukać raportów z podobnym sprzętem (NVIDIA). |
| **PCGamingWiki** (pcgamingwiki.com) | Encyklopedia per gra: znane błędy, fixy, pliki configów, ścieżki save'ów, mody niezbędne (np. patche społeczności). Bardzo rzetelne, dobrze utrzymane. |
| **Nexus Mods** (forum + strony modów) | Modding gier Bethesda i innych: opisy modów, sekcja Posts/Bugs pod każdym modem (znane konflikty, wymagania wersji), forum per gra. Sprawdzać zakładkę "Requirements" i komentarze o Linux/Proton. |
| **Steam Community** (dyskusje per gra + Steam for Linux) | Wątki o crashach i workaroundach; sekcja "Steam for Linux" dla problemów klienta. Jakość zmienna — weryfikować. |
| **r/linux_gaming** (reddit) | Aktualne problemy sterowniki/Proton/anti-cheat; dobre do zjawisk świeżych (regresja po aktualizacji). |
| **WineHQ AppDB + Bugzilla** (appdb.winehq.org) | Kompatybilność apek Windows poza Steam (Wine czyste); bugi Wine z analizami deweloperów. |
| **GitHub: ValveSoftware/Proton (issues)** | Oficjalny tracker Proton — jeden issue per gra; workaroundy od społeczności i Valve. Szukać po nazwie gry. |
| **GitHub: GloriousEggroll/proton-ge-custom** | Proton-GE/TKG: changelogi (co naprawiono dla której gry), issues. Użytkownik używa TKG — sprawdzać tu regresje wersji. |
| **Lutris (forum + GitHub)** | Skrypty instalacyjne i problemy gier spoza Steam (EA App, GOG); por. case battlefield. |
| **STEP / community patch wiki** (np. TES/Fallout) | Przewodniki moddingu Bethesda: load order, kompatybilność, narzędzia (xEdit, script extendery). |

## System (Fedora Atomic / Bazzite / Linux)

| Źródło | Co tam znaleźć |
|--------|----------------|
| **Bazzite docs + Universal Blue forum** (docs.bazzite.gg, universal-blue.discourse.group) | Dokumentacja i forum DOKŁADNIE tej dystrybucji: ujw (bazzite-specific narzędzia), znane problemy obrazów, jak instalować software poprawnie na immutable. Pierwszy przystanek dla problemów systemowych. |
| **Ask Fedora / Fedora Discussion** (discussion.fedoraproject.org) | Problemy Fedory (w tym Atomic/Silverblue/Kinoite): rpm-ostree, SELinux, aktualizacje. Odpowiadają też maintainerzy. |
| **Arch Wiki** (wiki.archlinux.org) | Najlepsza dokumentacja techniczna Linuksa w ogóle — mechanizmy (systemd, PipeWire, NVIDIA, Wine) opisane uniwersalnie. Uwaga: komendy instalacyjne to pacman — tłumaczyć na kontekst Bazzite. |
| **Fedora/Red Hat Bugzilla** (bugzilla.redhat.com) | Zgłoszone bugi pakietów Fedory; sprawdzać, czy problem jest znany i czy jest errata. |
| **GitHub issues konkretnego projektu** | Dla każdego narzędzia (flatpak, Amethyst, protontricks, DXVK…) tracker projektu = najświeższa wiedza o bugach i wersjach z fixem. Szukać: `repo:X "komunikat błędu"`. |
| **Flatpak docs + Flathub (github/flathub/<app>)** | Sandbox, portale, uprawnienia; issues per aplikacja Flathub (np. Steam Flatpak ma własny tracker z pułapkami sandboxu). |
| **Unix & Linux SE / Super User / Stack Overflow** | Pytania techniczne ogólne (shell, systemd, uprawnienia, sieć). SO raczej do programowania/skryptów. Sprawdzać daty i głosy. |
| **KDE (bugs.kde.org, discuss.kde.org)** | Problemy Plasmy (użytkownik ma KDE): kwin, kwallet, ustawienia pulpitu. |
| **journalctl + koji/bodhi** (bodhi.fedoraproject.org) | Gdy podejrzenie regresji po aktualizacji: sprawdzić changelog pakietu i czy jest nowsza wersja w testing. |
| **r/Fedora, r/kde, r/bazzite** | Świeże zjawiska po aktualizacjach; szybkie potwierdzenie "czy tylko u mnie". |

## Kiedy które

- **Gra na Steam nie działa** → ProtonDB → PCGamingWiki → GitHub Proton issues → r/linux_gaming.
- **Mod nie działa** → strona moda na Nexusie (Posts/Bugs) → forum Nexus per gra → STEP/wiki → case'y własne (CASES/).
- **Problem systemowy Bazzite** → docs.bazzite.gg → Universal Blue forum → Ask Fedora → Arch Wiki (mechanizm) → Bugzilla.
- **Konkretne narzędzie się psuje** → GitHub issues projektu (najpierw!) → dopiero potem fora ogólne.
- **Komunikat błędu bez tropów** → wyszukiwarka z frazą w cudzysłowie + `site:github.com` / `site:reddit.com`.
