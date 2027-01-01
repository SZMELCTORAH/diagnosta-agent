#!/usr/bin/env bash
# doctor.sh — samotest skilla: czy diagnosta działa tak, jak sam twierdzi.
#
# PO CO: skill obiecywał rzeczy, których nikt nie sprawdzał — hooki nie były zainstalowane,
# baseline'y nie istniały, klucz Brave leżał w formacie, którego nic nie czyta. Każde takie
# „twierdzenie bez wykonania" wraca jako cicha awaria w środku naprawy. Ten skrypt jest
# pojedynczym pytaniem: czy fundamenty są na miejscu?
#
# UŻYCIE: bash scripts/doctor.sh        # kod wyjścia 1, jeśli jest choć jeden FAIL

set -uo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FAIL=0; WARN=0; OK=0

ok()   { printf '  OK    %s\n' "$1"; OK=$((OK+1)); }
warn() { printf '  WARN  %s\n' "$1"; WARN=$((WARN+1)); }
fail() { printf '  FAIL  %s\n' "$1"; FAIL=$((FAIL+1)); }

echo "=== DIAGNOSTA — doctor | $(date '+%Y-%m-%d %H:%M') ==="

# ── 1. Przełączniki ─────────────────────────────────────────────────────────
echo
echo "## Przełączniki (TRYBY)"
if [[ -f "$SKILL_DIR/TRYBY" ]]; then
    ok "TRYBY istnieje: $(bash "$SKILL_DIR/scripts/tryby.sh" 2>/dev/null)"
    uprawnienia="$(stat -c %a "$SKILL_DIR/TRYBY")"
    [[ "$uprawnienia" == "600" ]] && ok "uprawnienia 600" || warn "uprawnienia $uprawnienia (oczekiwane 600)"
    problem="$(bash "$SKILL_DIR/scripts/tryby.sh" 2>&1 >/dev/null)"
    [[ -z "$problem" ]] && ok "wszystkie trzy przełączniki czytelne" || fail "$problem"
else
    fail "brak pliku TRYBY — utwórz: bash scripts/tryby.sh --ensure"
fi

# ── 2. Hooki ────────────────────────────────────────────────────────────────
echo
echo "## Hooki"
HOOKI_ZAINSTALOWANE=0
for plik in "$HOME/.vibe/hooks.toml" ".vibe/hooks.toml"; do
    [[ -f "$plik" ]] || continue
    n="$(grep -c '^name = "diagnosta-' "$plik" 2>/dev/null || echo 0)"
    [[ "$n" -gt 0 ]] && { ok "$plik: wpisów diagnosta: $n"; HOOKI_ZAINSTALOWANE=$((HOOKI_ZAINSTALOWANE+n)); }
done
[[ "$HOOKI_ZAINSTALOWANE" -eq 0 ]] && warn 'hooki niezainstalowane — bezpieczniki działają wtedy tylko w modelu (sekcja „Bramka sesji i hooki” w SKILL.md)'
[[ "$HOOKI_ZAINSTALOWANE" -ge 5 ]] || [[ "$HOOKI_ZAINSTALOWANE" -eq 0 ]] || warn "oczekiwano 5 wpisów diagnosta, jest $HOOKI_ZAINSTALOWANE"
for h in "$SKILL_DIR"/hooks/*.sh; do
    [[ -f "$h" ]] || continue
    [[ -x "$h" ]] && ok "hook $(basename "$h") wykonywalny" || fail "hook $(basename "$h") bez bitu x"
done

# ── 3. Bramka sesji ─────────────────────────────────────────────────────────
echo
echo "## Bramka sesji"
FLAGA="$SKILL_DIR/.sesja-aktywna"
if [[ -f "$FLAGA" ]]; then
    start="$(grep -m1 '^started_ts=' "$FLAGA" | cut -d= -f2)"
    wiek=$(( ( $(date +%s) - ${start:-$(date +%s)} ) / 3600 ))
    if (( wiek > 24 )); then
        warn ".sesja-aktywna ma ${wiek} h — prawdopodobnie pozostałość po przerwanej sesji"
    else
        ok "sesja naprawcza otwarta ($(grep -m1 '^case=' "$FLAGA" | cut -d= -f2), ${wiek} h)"
    fi
else
    ok "brak aktywnej sesji (hooki bramkowane milczą)"
fi

# ── 4. Przypadki ────────────────────────────────────────────────────────────
echo
echo "## Przypadki"
BEZ_STANU=(); BEZ_BASELINE=(); RAZEM=0
for d in "$SKILL_DIR/CASES"/*/; do
    RAZEM=$((RAZEM+1))
    n="$(basename "$d")"
    if [[ ! -f "$d/status.yaml" ]] && ! grep -q '^\*\*Stan ogólny:\*\*' "$d/status.md" 2>/dev/null; then
        BEZ_STANU+=("$n")
    fi
    compgen -G "$d/files/baseline/stan-*.txt" >/dev/null || BEZ_BASELINE+=("$n")
done
ok "przypadków: $RAZEM"
if [[ ${#BEZ_STANU[@]} -gt 0 ]]; then
    warn "bez czytelnego stanu (${#BEZ_STANU[@]}): ${BEZ_STANU[*]} — bash scripts/normalize-cases.sh --apply"
else
    ok "każdy przypadek ma stan czytelny dla skryptów"
fi
if [[ ${#BEZ_BASELINE[@]} -gt 0 ]]; then
    warn "bez baseline (${#BEZ_BASELINE[@]}/${RAZEM}): dryf między sesjami nie będzie wykrywany (bash scripts/baseline.sh <case>)"
else
    ok "każdy przypadek ma baseline"
fi

# ── 5. Skrypty ──────────────────────────────────────────────────────────────
echo
echo "## Skrypty"
BLAD_SYNTAKS=0
for s in "$SKILL_DIR"/scripts/*.sh "$SKILL_DIR"/hooks/*.sh; do
    [[ -f "$s" ]] || continue
    bash -n "$s" 2>/dev/null || { BLAD_SYNTAKS=$((BLAD_SYNTAKS+1)); echo "     błąd składni: $(basename "$s")"; }
done
[[ "$BLAD_SYNTAKS" -eq 0 ]] && ok "składnia bash: $(ls "$SKILL_DIR"/scripts/*.sh "$SKILL_DIR"/hooks/*.sh | wc -l) plików bez błędu" \
                            || fail "błędy składni w $BLAD_SYNTAKS plikach (bash scripts/lint.sh)"
bity=0
for s in "$SKILL_DIR"/scripts/*.sh "$SKILL_DIR"/hooks/*.sh; do [[ -x "$s" ]] || bity=$((bity+1)); done
[[ "$bity" -eq 0 ]] && ok "wszystkie skrypty wykonywalne" || warn "$bity skryptów bez bitu x (bash scripts/lint.sh --fix)"

# ── 6. Sekrety ──────────────────────────────────────────────────────────────
echo
echo "## Sekrety"
if [[ -f "$SKILL_DIR/.env" ]]; then
    if grep -q '^BRAVE_API_KEY=' "$SKILL_DIR/.env"; then
        warn ".env zawiera BRAVE_API_KEY w plaintext — rozważ connector brave_search i usunięcie pliku"
    else
        warn ".env istnieje, ale nie w formacie KLUCZ=wartość (nic go nie czyta); sekret leży w plaintext — zrotuj i usuń"
    fi
else
    ok "brak .env w katalogu skilla"
fi

# ── 7. Budżet rdzenia ───────────────────────────────────────────────────────
echo
echo "## Budżet kontekstu"
LINIE="$(wc -l < "$SKILL_DIR/SKILL.md")"
BAJTY="$(wc -c < "$SKILL_DIR/SKILL.md")"
# Szacunek, nie pomiar: brak tokenizera offline. 3 znaki/token to konserwatywne
# założenie dla polskiego (dla angielskiego bywa 4). Dokładna liczba wymaga tokenizera.
ZNAKI="$(wc -m < "$SKILL_DIR/SKILL.md")"
TOK=$(( ZNAKI / 30 * 10 ))
(( LINIE <= 400 && BAJTY <= 28000 )) && ok "SKILL.md: $LINIE linii, ~${TOK} tok szacunkowo (limit 400 / 28 kB)" \
                                     || warn "SKILL.md: $LINIE linii, ~${TOK} tok szacunkowo — przenieś treść do references/"
REFY="$(ls -1 "$SKILL_DIR"/references/*.md 2>/dev/null | wc -l)"
ok "referencji: $REFY (czytać celowo, 1–2 na sesję)"

# ── 8. Odsyłacze ────────────────────────────────────────────────────────────
echo
echo "## Odsyłacze"
BRAK=""
for r in $(grep -ohE 'references/[a-z0-9-]+\.md' "$SKILL_DIR/SKILL.md" "$SKILL_DIR"/references/*.md 2>/dev/null | sort -u); do
    [[ -f "$SKILL_DIR/$r" ]] || BRAK+=" $r"
done
[[ -z "$BRAK" ]] && ok "wszystkie odsyłacze references/ istnieją" || fail "martwe odsyłacze:$BRAK"

# ── 9. Repozytorium ─────────────────────────────────────────────────────────
echo
echo "## Repozytorium"
if git -C "$SKILL_DIR" rev-parse --git-dir >/dev/null 2>&1; then
    BRUDNE="$(git -C "$SKILL_DIR" status --porcelain | wc -l)"
    [[ "$BRUDNE" -eq 0 ]] && ok "czysto (wszystko zacommitowane)" \
                          || warn "$BRUDNE niezacommitowanych zmian — skill ewoluuje poza historią"
    OSTATNI_KOPIA="$(ls -1t "$HOME/.local/share/diagnosta-backups"/cases-*.tar.gz 2>/dev/null | head -1)"
    if [[ -n "$OSTATNI_KOPIA" ]]; then
        DNI=$(( ( $(date +%s) - $(stat -c %Y "$OSTATNI_KOPIA") ) / 86400 ))
        (( DNI <= 14 )) && ok "kopia CASES sprzed $DNI dni" || warn "kopia CASES ma $DNI dni — bash scripts/backup-cases.sh --apply"
    else
        warn "brak kopii CASES (poza gitem) — bash scripts/backup-cases.sh --apply"
    fi
else
    warn "katalog skilla nie jest repozytorium git — brak historii zmian"
fi

echo
echo "=== Wynik: OK $OK | WARN $WARN | FAIL $FAIL ==="
[[ "$FAIL" -eq 0 ]] || exit 1
