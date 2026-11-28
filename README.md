# Narzędziownia SimplyChat

Narzędzia, które SimplyChat uruchamia, gdy w rozmowie potrzebuje czegoś, czego jego serwer nie
umie albo nie powinien robić (serwer celowo nie ma powłoki — trzyma klucze i bazę).
Każde narzędzie działa na **GitHub Actions w tym repo**. Repo jest **publiczne**, więc przebiegi
są **darmowe i bez limitu minut**.

## Narzędzia

| Nazwa | Dane | Wynik |
|---|---|---|
| `python` | kod Pythona | wyjście programu (do 20 000 znaków, limit 120 s) |
| `strona` | adres http(s) | tytuł i widoczny tekst strony po wyrenderowaniu JavaScriptu |
| `sesja` | JSON `{repo, ref, token, url, sessionId, sessionToken}` | jedna maszyna na całe zadanie: repo i zależności raz, potem polecenia z serwera SimplyChat w sekundach; `tester` bez sieci po instalacji |
| `testy` | JSON `{repo, ref, token, command}` | darmowa piaskownica: klon repo (token tylko do odczytu), `npm ci`, check/test/build, ogony logów |

Obcy kod (Python, testy cudzego repo) działa jako użytkownik `tester` bez sudo i bez zapisu do
katalogu roboczego, więc nie dosięgnie klucza używanego w kroku „oddaj wynik”.

Workflow: `.github/workflows/narzedzie.yml` (wejścia `narzedzie`, `dane`, `zlecenie`).
Wynik jest w logu kroku „oddaj wynik” między `===WYNIK===` a `===KONIEC===`, jako JSON
`{ "ok": true|false, "wynik": "..." }` — zaszyfrowany, gdy jest klucz.

## Prywatność — ważne

Repo jest publiczne: **logi przebiegów i wejścia workflow widzi każdy**. Dlatego:

1. Wygeneruj klucz (64 znaki hex), np. `openssl rand -hex 32`.
2. Dodaj go jako sekret repo: Settings → Secrets and variables → Actions → New repository secret,
   nazwa `NARZEDZIOWNIA_KLUCZ`.
3. Ten sam klucz dodaj w sekretach SimplyChat (Replit) pod tą samą nazwą.

Z kluczem dane i wyniki są szyfrowane AES-256-GCM (`narzedzia/szyfr.mjs`). **Bez klucza
wszystko idzie jawnie i jest publiczne** — tak wolno tylko przy ręcznych próbach.

## Dodanie narzędzia

1. Skrypt `narzedzia/<nazwa>.mjs`: czyta plik danych (`process.argv[2]`), wypisuje JSON
   `{ok, wynik}`, zawsze kończy się kodem 0.
2. Nazwa do listy `options` i krok `if: inputs.narzedzie == '<nazwa>'` w `narzedzie.yml`.
3. Test w `narzedzia/narzedzia.test.mjs`, `npm test`.

## Obejrzyj film (dla aplikacji filmiki)

Osobny workflow `.github/workflows/obejrzyj-film.yml` (uruchamiany wypchnięciem gałęzi `zlecenia-filmow/<nazwa>` z plikiem `zlecenie-filmu.txt` = link): pobiera film z YouTube tylko do
pamięci przebiegu i zapisuje na gałęzi `wyniki-filmow/<zlecenie>` kontaktówkę klatek, dźwięk i `info.json`
(długość, miejsca dużych zmian obrazu). Wideo nie jest zapisywane. Link i wyniki są publiczne.

## Podgląd filmu (dla aplikacji filmiki)

`.github/workflows/podglad-filmu.yml`: przeglądarka (Playwright) otwiera link YouTube, odtwarza film bez dźwięku i co sekundę
robi zrzut odtwarzacza. Uruchamianie: gałąź `zlecenia-podglad/<nazwa>` z plikiem `zlecenie-filmu.txt`; wyniki na `wyniki-podglad/<nazwa>`.

## Oglądacz (Termux na telefonie, dla filmiki)

`ogladacz/instaluj.sh` + `ogladacz/ogladacz.sh`: telefon z domowym internetem pobiera film na chwilę, robi kontaktówki,
listę cięć i dźwięk, wysyła je do prywatnego repo filmiki (gałąź `ogladacz-wyniki`) i kasuje film. Zlecenia: gałąź
`ogladacz-zlecenia` w filmiki (plik `zlecenie.txt`: „id link”). Token tylko na telefonie.
