<!-- maszyna: 83DJ -->
# Środowisko systemowe użytkownika

> Twarde fakty o maszynie. Czytać PRZED diagnozą — to NIE jest standardowy Linux.
> Aktualizować, gdy coś się zmieni (nowy sprzęt, migracja, zmiana dystrybucji).

## TA maszyna (sprawdzone 2026-12-31)
- **Lenovo Yoga 7 2-in-1 14IML9 (83DJ)**, Core Ultra 5 125H, 16 GB RAM, **jedyny GPU: Intel Arc
  (Meteor Lake)** — sterownik Mesa, brak NVIDIA. KDE Plasma na Wayland. Obraz: `bazzite:stable`.
- **Dyski:** `nvme0n1p6` btrfs 112 GB = system, `/var`, `/var/home` (bywa pełny w ~90%);
  `nvme0n1p3` 262 GB = `/var/mnt/ai`; `nvme0n1p5` = `/boot`. Szczegóły: `CASES/dysk/dysk.md`.
- **Steam:** natywny; `~/.local/share/Steam` to dowiązanie do `/var/mnt/ai/przeniesione/…`.
  Druga biblioteka: dysk USB `ADATA SE880` w `/run/media/…` — bywa odłączony.
- **Zegar:** `chronyd` włączony, RTC w UTC, czas zsynchronizowany.
- Wpisy oznaczone **[inny laptop]** pochodzą z maszyny AMD 780M + RTX 4060M. Mechanizm może się
  przydać, ale sprzętu, partycji i ścieżek z tych wpisów tu nie ma.
- Linia `<!-- maszyna: … -->` na górze to model z `/sys/class/dmi/id/product_name`; porównują ją
  `stan-sesji.sh` i `setup.sh`. Zmieniać dopiero po przepisaniu tej sekcji.

## System operacyjny
- **Dystrybucja:** Fedora Atomic / **Bazzite** (immutable, ostree-based).
- Kernel z serii `7.x` ogc, Fedora 45 (2026-12: `7.3.9-ogc1.1.fc45`).
- Powłoka: **zsh** (uwaga: `LINES`, `COLUMNS` to zmienne specjalne; puste globy powodują błąd `no matches found` — używać `command`/pętli zamiast surowych globów).
- **`/home` → symlink do `/var/home`** (typowe dla Fedora Atomic). Ścieżki użytkownika: `/var/home/marcintora` == `/home/marcintora`.

## Konsekwencje immutable OS
- Bazowy system tylko do odczytu → software instaluje się przez **Flatpak**, `rpm-ostree`, toolbox/distrobox, homebrew, cargo, npm-global itd. (wszystkie obecne w home).
- Nie zakładać `apt`/`dnf install` na żywo w bazie — sprawdzić kontekst.
- **`df /` ZAWSZE pokazuje 100% i to jest normalne — nie diagnozować tego jako braku miejsca.**
  KIEDY: każdy odczyt zajętości dysku na tej maszynie. CO ZROBIĆ: liczyć wyłącznie `/var`
  i `/var/home`; `/` pomijać. DLACZEGO: `/` to **composefs overlay, 55 MB, zamontowany `ro`** —
  obraz ostree, w którym „zajęte = całość" z definicji; realne dane leżą na btrfs
  `/dev/nvme0n1p6` (subwoluminy `/var` i `/home`). KOSZT pomyłki: fałszywy trop „dysk pełny"
  na starcie każdej diagnozy. ŹRÓDŁO: obserwacja 2026-08-07 przy budowie `stan-sesji.sh`
  (skrypt dawał z tego powodu fałszywy alarm; poprawiony filtrem na `ro` i pseudo-fs).
- `rpm-ostree status` podaje datę deploymentu w nawiasie przy `Version:`
  (`44.20260802 (2026-08-02T04:07:43Z)`), a **nie** w polu `Timestamp:` — istotne przy
  porównywaniu „czy był restart po aktualizacji".

## Flatpak — kluczowe pułapki
- Aplikacje Flatpak działają w **sandbox** z ograniczonym dostępem do FS. Domyślnie **nie widzą** dowolnych ścieżek w `~/.config`, `~/.local` itd.
- Sprawdzanie uprawnień: `flatpak info --show-permissions <app-id>` (sekcja `filesystems=`).
- Nadawanie dostępu: `flatpak override --user --filesystem=<ścieżka> <app-id>` (override trwały: `~/.local/share/flatpak/overrides/<app-id>`).
- **Symlinki wskazujące poza sandbox = martwe dla apki**, nawet jeśli w terminalu działają. To częsta ukryta przyczyna „mod/plugin się nie ładuje".
- Test widoczności z wnętrza sandbox: `flatpak run --command=sh <app-id> -c 'test -r "<ścieżka>" && echo OK || echo BLOK'`.

## Steam / Proton / Wine
- **Steam jest NATYWNY (Bazzite), nie Flatpak** — stan potwierdzony 2026-08-21 (przypadek `tropico3`).
  Uruchamiany przez `/usr/bin/bazzite-steam` → `~/.local/share/Steam/steam.sh`; root biblioteki:
  **`/var/home/marcintora/.local/share/Steam/`**. Sprawdzenie w jednej komendzie:
  `ps -eo args | grep -m1 steam.sh`. KONSEKWENCJA: pułapki sandboxu Flatpaka (niewidoczne symlinki,
  `flatpak override --filesystem`) **nie dotyczą gier Steam** — nie tracić na nie czasu.
  Wpis Flatpakowy `com.valvesoftware.Steam` bywa nadal zainstalowany obok — przed diagnozą ustalić,
  KTÓRY klient faktycznie działa, bo mają osobne biblioteki i osobne prefiksy.
- Biblioteki gier: `.../steamapps/common/<Gra>/`; prefiksy Proton: `.../steamapps/compatdata/<appid>/pfx/`.
- **protontricks** jako Flatpak: `com.github.Matoking.protontricks` (v1.14+). Uruchamianie exe w prefiksie: `flatpak run com.github.Matoking.protontricks --no-bwrap launch <appid> "<ścieżka.exe>"`. Flaga `--no-bwrap` omija historyczne crashe bwrap.
- **DXVK:** Proton renderuje DirectX przez DXVK (Vulkan). DLL overrides typu `d3d9/d3d8/d3dcompiler = native` (Windowsowe) potrafią rozwalić renderer → „failed to initialize renderer". Standard/polecane = **`builtin`** (własne Protona/DXVK), NIE native. Sprawdzać w `pfx/user.reg` sekcja `[Software\\Wine\\DllOverrides]`.
- Rejestr Wine edytować tylko przy zamkniętej grze/wineserverze (`pgrep -f <exe>` pusty), z backupem `user.reg`.
- **Steam Linux Runtime (sniper, appid 1628350)** to kontener pressure-vessel wspólny dla WSZYSTKICH gier Proton. Gdy gra pada natychmiast na każdym Protonie (loop procesów, exit -1), sprawdzić journal pod `pressure-vessel-wrap: E: Could not create copy` — uszkodzony SLR naprawia się `steam://validate/1628350`, a weryfikuje bez GUI: `flatpak run --command=sh com.valvesoftware.Steam -c '~/.local/share/Steam/steamapps/common/SteamLinuxRuntime_sniper/run -- /bin/echo OK'` (przypadek: CASES/stray, 2026-07-19).
- Dodatkowe biblioteki Steam bywają poza domem — sprawdzać `libraryfolders.vdf`, nie tylko domyślne steamapps.
- **Kaskada „brak plików w runtime" (ld.so.cache → libc.so.6) na Flatpak-Steam** = zwykle uszkodzony **runtime Flatpaka** (`org.freedesktop.Platform` + rozszerzenia GL), nie pojedynczy SLR/Proton. Objaw: gry Proton padają niezależnie od wybranego Protona i runtime'u SLR; crash `wine: error while loading shared libraries: libc.so.6` z ścieżką `/run/parent/.../libc.so.6`. NAPRAWA U ŹRÓDŁA: zamknąć Steama → `flatpak update` (ew. `flatpak repair --user`) → start. Walidacje pojedynczych SLR łatają tylko warstwy. (przypadek: CASES/stray, 2026-07-19, po przerwanej aktualizacji systemu.)
- Wine jest **case-insensitive** dla ścieżek DOS (np. `FOSE\Plugins` znajdzie katalog `fose/plugins`).
- **[inny laptop] Hybryda GPU (AMD 780M iGPU + RTX 4060M):** kolejność urządzeń Vulkan w sandboksie potrafi się ZMIENIĆ po `flatpak update` (Mesa/loader w runtime) — gry DX9/DXVK biorą wtedy adapter 0 = iGPU. Stare gry Bethesdy dodatkowo walidują `sD3DDevice` vs adapter 0 i przy rozjeździe cicho się zamykają (respawn launchera). FIX per gra: `DXVK_FILTER_DEVICE_NAME="<nazwa GPU>" %command%` w opcjach startowych Steam. (przypadek: CASES/fallout3, 2026-07-19)
- **`timeout N proton run ...` NIE ubija procesów Wine** — gra/wineserver żyją dalej; sprawdzać `pgrep` NA HOŚCIE (nowa instancja flatpaka ma osobny PID namespace i nic nie zobaczy). Po direct-runach Protona zawsze posprzątać.
- **Analiza logów Protona:** przed grepowaniem `steam-<appid>.log` sprawdzić **mtime** — PROTON_LOG w direct-runie bywa ignorowany/pisze gdzie indziej i łatwo analizować STARY log jako świeży. Rejestr Wine per-klucz ma timestampy (`system.reg`/`user.reg`, liczba po nazwie sekcji) — świetne do datowania zmian.
- **Ścieżki w rejestrze prefiksu zależą od kontekstu uruchomienia** (sandbox: `Z:\home\...\.local\share\Steam\...`; host/protontricks --no-bwrap: `Z:\var\home\...\.var\app\...`; po migracji prefiksu na nowszego Protona dochodzi dysk `S:` = biblioteka steamapps). Wpisy typu „Installed Path" robione w jednym kontekście bywają martwe w drugim.

## Gry ze Steam: dodatki instalowane jako osobna aplikacja
- **KIEDY:** dodatek/expansion ma własny appid i własny `installdir`, a po kliknięciu Play proces
  żyje 2–5 sekund i cicho wraca do Steama — na KAŻDEJ wersji Protona.
- **CO ZROBIĆ:** przed obwinianiem Protona sparsować **tablicę importów** exe dodatku i porównać
  z zawartością jego katalogu (`strings -a <exe> | grep -iE '^[A-Za-z0-9_-]+\\.dll$' | sort -u`).
  Brakujący statyczny import = przyczyna. Uzupełnić z katalogu podstawki twardymi dowiązaniami
  (`ln`, ten sam FS = 0 bajtów), bez nadpisywania plików własnych dodatku. Sprawdzić też
  `<appid>_install.vdf` w katalogu dodatku — sekcja `delete files` mówi, czego wnosić NIE wolno.
- **DLACZEGO:** stare dodatki (2009–2011) projektowo instalowały się DO katalogu podstawki i dzielą
  z nią biblioteki oraz assety. Współczesny Steam daje im osobny `installdir`, więc depot dodatku
  jest z definicji niekompletny. Statyczny import ubija proces w loaderze — przed inicjalizacją
  Wine, więc żadna zmiana warstwy zgodności nie ma na to wpływu. Objaw występuje też na Windowsie.
- **KOSZT:** 2 minuty rozpoznania, sekundy naprawy. Sprawdzać WCZEŚNIE — przed rundą prób z Protonami.
- **ŹRÓDŁO:** `CASES/tropico3`, 2026-08-21 (Tropico 3: Absolute Power, appid 57600).

## Narzędzia dostępne w systemie
- `curl`, `7z` (7-Zip 26.x), `python3`, `git`.
- **ncdu 2.9.1** — statyczna binarka z `dev.yorhel.nl`, w `~/.local/bin/ncdu` (NIE warstwa
  rpm-ostree, sprawdzone 2027-01-01). Obsługuje format binarny (`-O`, od 2.6) i JSON (`-o`).
  Wywołanie dla roota: pełna ścieżka (`sudo ~/.local/bin/ncdu /`) — `sudo` nie widzi `~/.local/bin`.
- `gh` (GitHub CLI) — bywa NIEzalogowany; sprawdzić `gh auth status`.
- Steam, Lutris, ea-app (por. przypadki gier).

## Menedżery aplikacji/modów (uwaga na auto-deploy)
- **[inny laptop] Amethyst Mod Manager** (MO2-podobny) do gier Bethesda: `~/.config/AmethystModManager/`. Deploy przez **symlinki** (patrz pułapka Flatpak wyżej). Ma opcje typu `script_extender_swap` w `paths.json`, które przy każdym starcie mogą **cofać ręczne naprawy** — szukać takich mechanizmów, gdy naprawa „sama się psuje".
- Ogólna zasada: jeśli zmiana znika po restarcie apki, winny jest zwykle auto-deploy/auto-restore menedżera — naprawiać w konfiguracji menedżera, nie ręcznie w plikach docelowych.

## [inny laptop] Zegar systemowy — potrafi rozjechać się o 2 godziny i udawać inne awarie
- **Maszyna jest dual-boot z Windows** (`nvme0n1p3 ntfs Windows-SSD`), więc RTC trzyma **czas
  lokalny** (`RTC in local TZ: yes`) — Windows tak go ustawia przy każdym uruchomieniu.
- **Ani `chronyd`, ani `systemd-timesyncd` nie były włączone** (oba `disabled`, stan 2026-08-15),
  więc nikt tego rozjazdu nie korygował. Efekt: system chodził **2 h do przodu**
  (system UTC 15:05 przy rzeczywistym 13:05).
- **PUŁAPKA:** `timedatectl set-time` **wyłącza NTP** — systemd nie pozwala na ręczne ustawienie
  czasu przy włączonej synchronizacji. Każda „ręczna naprawa zegara" gasi więc jedyny mechanizm,
  który mógłby utrzymać czas poprawnym. Objaw wraca po restarcie i wygląda na losowy.
- **KIEDY podejrzewać:** `rclone` (i inne narzędzia gadające z API) wypisuje
  `NOTICE: Time may be set wrong - time from "<host>" is 1h59m... different from this computer`;
  błędy kryptograficzne przy uploadzie (`Could not verify the nodeKey was used for encrypting`);
  pliki z przyszłymi datami; `--update`/`rsync -u` podejmujące bezsensowne decyzje.
- **SPRAWDZENIE (bez sudo):** `timedatectl` → szukać `System clock synchronized: yes`;
  porównanie z niezależnym źródłem: `curl -sI https://www.google.com | grep -i '^date:'` vs `date -u`.
- **NAPRAWA (sudo):** `sudo systemctl enable --now chronyd && sudo timedatectl set-ntp true`.
  Docelowo, gdyby wracało: `sudo timedatectl set-local-rtc 0 --adjust-system-clock`
  + `RealTimeIsUniversal=1` (DWORD) w rejestrze Windows.
- **DLACZEGO TO WAŻNE POZA ZEGAREM:** mtime plików zapisanych przy złym zegarze zostaje przesunięty
  na trwałe. Każdy backup i każda synchronizacja oparta na datach (`rclone --update`, `rsync -u`,
  `find -newer`) podejmuje wtedy decyzje na fałszywych danych. Przy backupie z 2026-08-15
  na szczęście nic nie zostało nadpisane (katalog `_wersje` pozostał pusty), ale to był łut szczęścia.

## Chmury i montowania sieciowe
- **`~/proton-kod` = Proton Drive przez rclone FUSE**, montowany usługą użytkownika
  `rclone-proton-kod.service`; `rclone` w `~/.local/bin/` (nie z rpm-ostree). Remote `proton-kod:`
  typu `protondrive` — nazwa dowolna, nadana przy `rclone config`.
  Pułapki i poprawny zestaw flag: `CASES/dysk/dysk.md` pkt 9–12.
- **Google Drive w KDE (`kio-gdrive`) NIE DZIAŁA i nie da się tego naprawić lokalnie** — Google
  odebrał projektowi KDE autoryzację do Drive API. Nie diagnozować od zera; szczegóły i sposób
  potwierdzenia w jednym odczycie: `CASES/dysk/dysk.md` pkt 13.
- Do montowania czegokolwiek sieciowego unitem: `After=nss-lookup.target` obowiązkowo —
  `network-online.target` nie gwarantuje resolvera i usługa pada na `server misbehaving`.

## Powiązane przypadki
Aktualna lista: `bash scripts/list_cases.sh`.
