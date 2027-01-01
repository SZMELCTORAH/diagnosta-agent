# Karta pierwszej pomocy — dla użytkownika

> Jedyny plik tego skilla pisany **do człowieka, nie do modelu**. Geneza: postmortem
> 2026-07-19, pkt 2.1 — „awarie rodzą się MIĘDZY sesjami". Wiedza zakazująca feralnych
> ruchów istniała w CASES, ale CASES czyta model, nie użytkownik.
>
> Model: wskazywać tę kartę na końcu każdej sesji naprawczej i zakładać jej wersję
> per case (`CASES/<nazwa>/PIERWSZA-POMOC.md`) dla case'ów dojrzałych.

## Zanim zaczniesz grzebać sam

**1. Zrób punkt powrotu.** To jedna komenda i ratuje całe wieczory:
- Bazzite/Fedora Atomic: system i tak trzyma poprzedni deployment (`rpm-ostree status` —
  rollback dostępny), ale `$HOME` NIE jest chroniony.
- Prefiks Wine / katalog gry na btrfs: `cp -a --reflink=always <katalog> <katalog>.snapshot-<data>`
  — zajmuje ~0 bajtów i trwa sekundę (sprawdzone na prefiksie 64 GB).

**2. Zapisz, co zrobiłeś.** Dosłownie trzy linijki w notatniku: co kliknąłeś, o której,
co się zmieniło. To najcenniejsze dane diagnostyczne, jakie istnieją — logi tego nie mają.
Bez tego następna sesja zaczyna od archeologii.

**3. Nie puszczaj dwóch „naprawiaczy" naraz.** Menedżery modów, „Proton Tools", skrypty
z forów i inne narzędzia AI potrafią modyfikować ten sam prefiks. Jeśli w trakcie diagnozy
zadziała coś jeszcze, dowody przestają cokolwiek znaczyć — a model będzie tropił ślad,
którego nie ma. (Lekcja: `dxvk.conf` z podpisem „Diagnosta", którego nikt nie stworzył.)

**4. Nie aktualizuj w trakcie diagnozy.** Aktualizacja PRZED sesją: tak, obowiązkowo (niżej).
Aktualizacja W ŚRODKU: zmienia zmienną w trakcie eksperymentu i unieważnia dotychczasowe próby.

## Trzy ruchy, które warto wykonać przed wezwaniem skilla

Załatwiają zaskakująco dużą część zgłoszeń i kosztują kilka minut. Wykonaj je i **powiedz,
że je wykonałeś** — inaczej model zrobi je jeszcze raz.

1. **Pełny restart systemu**, zwłaszcza jeśli od ostatniej aktualizacji go nie było.
   Na Fedorze Atomic aktualizacja „wchodzi" dopiero po restarcie.
2. **Zaległe aktualizacje:** `flatpak update`, `rpm-ostree upgrade`, sterownik GPU.
   (Sprawa `stray`: całą naprawą okazał się `flatpak update` + restart.)
3. **Integralność plików:** dla gier Steam `steam://validate/<appid>`, dla Flatpaka
   `flatpak repair --user`. (Sprawa `stray`: uszkodzony SLR sniper.)

Jeśli objaw sprzętowy przeżywa restart (port nie działa, monitor nie wstaje) — jest jeszcze
szczebel niżej: **twardy reset EC** — wyłączenie, odłączenie zasilania, przytrzymanie
przycisku zasilania 30 s. Reboot NIE resetuje Embedded Controllera.

## Czego NIE robić

- **Nie usuwaj plików „na czuja"** — zwłaszcza save'ów, prefiksów i configów. Jeśli coś ma
  zniknąć, najpierw skopiuj (`cp`), nie przenoś.
- **Nie instaluj bibliotek przez winetricks „bo ktoś napisał na forum"** — natywne DLL potrafią
  wysypać renderer, a gra zapisze wtedy zepsute ustawienia, które przeżyją naprawę.
  (Kryzys 1 z 19.07 zaczął się dokładnie tak.)
- **Nie reinstaluj jako pierwszego ruchu.** Reinstalacja bywa dobrym rozwiązaniem, ale kasuje
  kontekst — czyli dowody. Jeśli o niej myślisz, powiedz to modelowi: jest na to policzalny
  rachunek (koszt odtworzenia vs szansa powodzenia).
- **Nie testuj dwóch zmian naraz** — po sukcesie nie będzie wiadomo, która pomogła, a to znaczy,
  że po następnej awarii zaczynamy od zera.

## Jak wezwać skilla, żeby było szybko

Powiedz trzy rzeczy — to skraca rozpoznanie o kilkanaście minut:

1. **Co się dzieje** (jeden konkret: „Steam startuje, znika po 2 sekundach", nie „nie działa").
2. **Kiedy ostatnio działało** i co się zmieniło pomiędzy (aktualizacja? nowy mod? nic?).
3. **Co już próbowałeś** — także rzeczy, które nie pomogły. Zwłaszcza te.

Jeśli wracasz do sprawy z poprzedniej sesji, wystarczy: „na czym stanęliśmy z <nazwa>".

## Kiedy przerwać sesję

Powiedz **„stop"** — to natychmiast zatrzymuje wszelkie działania, a model wypisuje listę
zmian już wykonanych wraz z komendami cofnięcia. Używaj bez skrupułów, zwłaszcza gdy widzisz,
że model zaczyna zgadywać zamiast sprawdzać. Twoje przerwanie dwa razy uratowało sesję fallout3.
