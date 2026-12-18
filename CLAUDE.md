# Minutnik

Apka iOS (SwiftUI, iOS 17+): odtwarzacz kroków ćwiczeń (zestaw → grupy → fazy z czasami), pierwszy zestaw PRM;
dźwięk w tle przez background audio. Stan: lista zestawów → ekran odtwarzacza (grupa, faza, instrukcje, haptyka), sygnały w tle. Apka nie zapisuje historii sesji (start kasuje stary `historia.json`, PWA klucz `minutnik.historia`). Rozpoznanie: `docs/research/`.
Wzorzec projektu: apka Thread Cam (tam nic nie zmieniamy).

## Środowisko
- Kopia źródeł: remote `origin` = prywatne `mdeperas/minutnik-zrodla` (`git push origin --all`); publiczne `mdeperas/minutnik` dostaje tylko PWA przez `bin/publikuj`, kodu tam nie pushujemy. `lokalne/` jest poza gitem i poza kopią.

- Darmowe Apple ID (Personal Team, ID w `lokalne/podpis.xcconfig`): brak iCloud capability, App Groups niepewne,
  najwyżej 3 apki na telefonie (Thread Cam + Minutnik), podpis ważny 7 dni od pobrania profilu, niezależnie od Thread Cam.
- Projekt Xcode generuje `xcodegen` z `project.yml`; `Minutnik.xcodeproj/` i `build/` są w `.gitignore`.
- Prywatne wartości żyją tylko w `lokalne/` (w `.gitignore`; wzór w `lokalne.example/`, raz po klonie `cp -R lokalne.example lokalne`):
  `srodowisko.sh` (ID iPhone'a), `podpis.xcconfig` (Team ID, przez `Minutnik.xcconfig`), `zakazane.txt` (frazy, które nie mogą wyjść publicznie; linia `!fraza` = wyjątek wycinany przed sprawdzeniem, np. login `!mdeperas`),
  `prm-ksiazka.json` (teksty PRM z książki, źródło) i `zestawy.json` (z niego `bin/generuj-zestawy`), `o-cwiczeniu.json` (ekran „O ćwiczeniu” w apce, blisko książki; wzór formatu w `lokalne.example/`). Bez `lokalne/` testy i build na symulatorze idą na `web/zestawy-publiczne.json`.
- Publiczna kopia: `bin/przygotuj-publiczne [katalog]` (domyślnie `/Volumes/Main Drive Nowy/Repositories/minutnik-publiczne`) robi z HEAD nowe repo z jednym commitem,
  bez `docs/research/`, i sprawdza je `bin/sprawdz-publiczne.ts` (prywatne wartości z `lokalne/`, e-mail z gita, `$HOME`, frazy 5 słów z `lokalne/o-cwiczeniu.json`).
  Historia tego repo zostaje prywatna; publikujemy tylko tę kopię.
- Publikacja: publiczne repo `mdeperas/minutnik`, strona `https://mdeperas.github.io/minutnik/`. Workflow `.github/workflows/pages.yml`
  (push na master publicznego repo): `npm ci` → `npm test` → `npm run e2e` (WebKit) → build → deploy Pages; czerwony test = brak deployu.
  Aktualizacja: commit tutaj, potem `bin/publikuj` (bramki web lokalnie, świeża kopia z `bin/przygotuj-publiczne`, jej drzewo jako nowy commit
  na klonie publicznego repo, ponowne `sprawdz-publiczne.ts`, zwykły push bez force; historia prywatna nie wychodzi). Autor commitów publicznych:
  `PUBLICZNY_AUTOR` w `lokalne/srodowisko.sh` (adres noreply GitHuba). Przebieg: `gh run watch -R mdeperas/minutnik`.
- Testy: `xcodegen generate -q && xcodebuild test -project Minutnik.xcodeproj -scheme Minutnik -destination 'platform=iOS Simulator,name=Minutnik iPhone 18 Pro' -derivedDataPath build`
- Własny symulator „Minutnik iPhone 18 Pro” (iPhone 18 Pro, iOS 27.2; brak → `xcrun simctl create 'Minutnik iPhone 18 Pro' com.apple.CoreSimulator.SimDeviceType.iPhone-18-Pro com.apple.CoreSimulator.SimRuntime.iOS-27-2`).
  Nie używaj wspólnego „iPhone 18 Pro” ani „ThreadCam iPhone 18 Pro”: równoległe E2E na jednym symulatorze przejmują sobie ekran.
- Przed serią przebiegów `xcrun simctl boot 'Minutnik iPhone 18 Pro'`; na koniec `xcrun simctl shutdown 'Minutnik iPhone 18 Pro'`, jeśli był wyłączony.
- Dwa schematy: `Minutnik` = bramka commitu (unit + integracja, limit 30 s); `MinutnikE2E` = UI-testy na symulatorze
  (`MinutnikUITests`), bramka merge'a razem z commitu (limit 5 min). E2E nie trafia do schematu `Minutnik`.
- E2E: `xcodegen generate -q && xcodebuild test -project Minutnik.xcodeproj -scheme MinutnikE2E -destination 'platform=iOS Simulator,name=Minutnik iPhone 18 Pro' -derivedDataPath build`
- Tryb e2e: argument `-e2e` (`-e2e-off` wyłącza), zapamiętany w defaults `e2e` także na start z ikony.
  Podróbki granic w `SimulatedEnvironment`: bez ekranu startu (`AppEnvironment.launchSky` = 0), zegar przyspieszony (`MINUTNIK_E2E_TIME_SCALE` w `launchEnvironment`, zapamiętany w defaults `e2e`), dźwięk i powiadomienia nagrywające wywołania.
- Ryciny: źródło prawdy `grafika/ryciny/` (`mapa.json` grupa → stan). Generator rysunków `grafika/generator/gen.py` (bazy w `zrodla/`, nadpisuje `grafika/ryciny/`).
  Apka: `xcodegen` (`preGenCommand`) odpala `bin/ryciny-do-apki` → `Minutnik/Ryciny.xcassets` (w `.gitignore`, wektory, kolor fazy wpieczony: napięcie = obwód napinania, rozluźnienie = szałwia z `web/src/wyglad.ts`; łuki o zerowym promieniu zamienione na linie, bo CoreSVG ich nie czyta).
  Wybór: `FigureCatalog`. PWA: `web/src/ryciny.ts` (`?raw` w buildzie, wyróżnienie przez `color`).
- Mapa ścieżek i testów: `docs/COVERAGE.md`.
- Muzyka w tle: pliki `web/public/muzyka/*.m4a` (apka bierze je jako zasoby przez `project.yml`), generator `muzyka/generuj.py`, licencje `muzyka/ŹRÓDŁA.md`. PWA nie wkłada ich do precache (cache `minutnik-muzyka` na żądanie).

## PWA (`web/`)

- Vite + czysty TypeScript, bez frameworka i bez zależności w runtime; dev: `vite`, `typescript`, `vitest`, `@playwright/test`.
  `node_modules/`, `dist/` i wyniki Playwrighta są w `web/.gitignore`. Raz po klonie: `cd web && npm ci && npx playwright install webkit`.
- Bramka commitu (Vitest, limit 30 s): `cd web && npm test`. Bramka merge'a, razem z commitu (Playwright, WebKit + profil iPhone 15,
  limit 5 min, sam buduje i stawia `vite preview` na porcie 4173): `cd web && npm run e2e`. Build: `npm run build` → `web/dist/` (`base` `/minutnik/` pod Pages).
- „O ćwiczeniu”: PWA czyta `web/o-cwiczeniu-publiczne.json` (streszczenie własnymi słowami, `dekodujTekst` w `src/oCwiczeniu.ts`); apka dostaje przy buildzie `lokalne/o-cwiczeniu.json`, bez niego wariant publiczny (`bin/zestawy-do-apki`). Przewija się tylko ten ekran, chyba że tekst jest duży (ekran niższy niż 35rem, `@container strona` na `html` w `styl.css`): wtedy lista i sesja też się przewijają. `sprawdz-publiczne.ts` szuka fraz z `lokalne/o-cwiczeniu.json`.
- Zestawy: PWA importuje w buildzie `web/zestawy-publiczne.json` (kopia 1:1 `lokalne/zestawy.json`) przez alias `virtual:zestawy` (`vite.config.ts`);
  tak idzie też do deployu. Inny plik tylko do lokalnej próby: `MINUTNIK_ZESTAWY=<ścieżka> npm run build`.
  Polecenia ćwiczeń w PWA = teksty z apki iOS (user ma zgodę na użycie, 19.11.2026).
  Zgodność struktury z oryginałem: `bin/sprawdz-wariant-zestawow` (po każdym `bin/generuj-zestawy`).
  Format sprawdza `dekodujKatalog` (`web/src/katalog.ts`) według `docs/format-zestawu.md`.
- Standardy jak w apce: bez komentarzy, logika bez DOM w czystych modułach z testem Vitest (`src/*.test.ts`), widok cienki;
  granice (zegar, dźwięk, wake lock, storage) wchodzą jednym punktem, podróbki e2e przez ten punkt, w widoku bez `if e2e`.
  Każdy nowy test raz celowo psujemy.
- Sesja: `Odtwarzacz` (`web/src/odtwarzacz.ts`, port `SessionPlayer`, reguły w `docs/odtwarzacz.md`, czas w ms z zewnątrz) i `wygladFazy` (`web/src/wyglad.ts`, port `PhaseLook`).
  Testy logiki na własnych małych zestawach, nie na treści PRM (PWA dostanie inny wariant tekstów).
- PWA offline: `vite.config.ts` po buildzie dopisuje `dist/sw.js` (`src/precache.ts`: lista plików builda, cache `minutnik-<wersja>-<skrót listy plików>`, wersja = `git rev-parse --short HEAD` albo `MINUTNIK_WERSJA`).
  Nowy SW przejmuje stronę od razu (`skipWaiting` + `clients.claim`), a `Aktualizacja` (`src/aktualizacja.ts`) przeładowuje ją tylko poza sesją. Stary cache znika od razu, więc bundle zostaje jednym plikiem JS/CSS bez leniwych chunków.
  Ikony: źródło `web/ikona.svg`, PNG w `web/public/` z `bin/generuj-ikony` (render WebKitem Playwrighta). Ścieżka `/minutnik/` bez zmian.
- Wygląd PWA: dwie palety, „Noc” (domyślna, indygo z gwiazdami jak niebo w liga-braci) i „Świt” (brzoskwinia → lawenda, słońce, chmury); wybór „Wygląd: Noc / Świt” na starcie,
  zapamiętany w `localStorage` `minutnik.wyglad` (`magazynWygladu`; skrypt w `<head>` `index.html` ustawia `data-paleta` przed pierwszą klatką). Kolory etapów, tekstu, kart i przycisków żyją tylko w `:root` / `:root[data-paleta='swit']` w `styl.css`
  (hexy jak w apce iOS); kontrast napisów ≥ 4,5:1 na niebie i kartach sprawdza `src/kontrast.test.ts` (czyta `styl.css`). Etap → kolor/obrys/ćwiartka: `wygladEtapu` (`wyglad.ts`):
  wdech lawendowy, oba „Trzymaj” złote z obrysem pola, wydech miętowy (też rozluźnienie bez oddechu: przed Startem, podgląd), napinanie turkusowe (ryciny bez zmian); `.sesja[data-kolor]` + `@property --kolor` przenika 1,2 s.
  Niebo (`.niebo` w `index.html`) rusza tylko `opacity`/`transform`; reduced-motion = gwiazdy i chmury stoją; ukryta karta = `data-uspione` pauzuje animacje. Ekran ładowania `.ladowanie` (gwiazdozbiór) znika po pierwszym renderze `main.ts`.
  Zrzuty etapów obu palet: `MINUTNIK_ZRZUTY_WYGLADU=<katalog> npx playwright test e2e/wyglad.spec.ts`.
- Granice PWA: `srodowisko.ts` (zegar, klatka, reduced-motion, widoczność, tryb standalone, rejestracja service workera, Web Audio, Wake Lock, ustawienia w `localStorage`, kasowanie starej historii). Podróbki e2e: `window.__minutnikPodrobki` ustawiane tylko przez `page.addInitScript` (`web/e2e/podrobki.ts`: tempo zegara, nagrywanie sygnałów i Wake Lock); adres strony niczego nie przełącza.

## Odnowienie podpisu co 7 dni

- Wszystkie nazwy i ścieżki skryptów (bundle, schemat, expiry, logi): `bin/lib.sh`, i tylko tam; ID iPhone'a czyta z `lokalne/srodowisko.sh`.
  Wyjątek: plist LaunchAgenta to szablon z `__REPO__`/`__HOME__` (launchd nie czyta `lib.sh`).
- `bin/install.sh` instaluje z profilem, który już leży na Macu — **nie przedłuża** 7 dni.
- `bin/renew.sh` przedłuża: odkłada profil `com.md4ps.minutnik`, czeka aż Xcode (GUI) pobierze nowy,
  instaluje i wypisuje nową datę. Wymaga iPhone'a na kablu i Xcode z zalogowanym kontem (Xcode 27 gubi konto:
  po 60 s bez profilu zaloguj Apple ID w Settings → Accounts i uruchom ponownie). Renew Thread Cam w tej samej sesji Xcode.
- `bin/przypomnij-podpisy` + `bin/com.md4ps.podpisy.remind.plist` (LaunchAgent, 9:00 i 14:00 oraz przy załadowaniu): **wspólny** przypominacz
  podpisów apek iOS (Minutnik i Bak „Rytm pracy”; lista `apki` w skrypcie), jedno powiadomienie na apkę, gdy do wygaśnięcia zostało ≤ 36 h
  albo brak pliku `~/Library/Application Support/<apka>/expiry` (próba: `REMIND_HOURS=100000 bin/przypomnij-podpisy`; log w `~/Library/Logs/Podpisy/remind.log`).
  Instalacja/po zmianie plista: `bin/zainstaluj-przypomnienie` (wstawia ścieżki repo i `$HOME` w szablon, zakłada katalog logów, zdejmuje stare
  `com.md4ps.minutnik.remind` i `com.md4ps.bak.remind`, `launchctl bootstrap`). Datę Minutnika zapisuje `install.sh` do
  `~/Library/Application Support/Minutnik/expiry`.

## Logi z telefonu

- Apka loguje przez `Log` (`os.Logger`, subsystem `com.md4ps.minutnik`, kategorie `navigation`, `session`, `sound`), poziom `.notice`/`.error`
  (`.info` na iOS nie trafia do `log collect`).
- `bin/logs.sh [minuty]` (domyślnie 30): iPhone na kablu, **wymaga `sudo`**; bez terminala hasło w okienku macOS
  (`bin/askpass.sh`, `sudo -A`); wynik w `~/Library/Logs/Minutnik/phone-<data>.log`.

## Standardy

- Bez komentarzy w kodzie; nazwy mają mówić same.
- Logika bez UIKit/AVFoundation żyje w czystych typach i ma test jednostkowy. Widoki są cienkie.
- Zachowanie modelu testujemy integracyjnie (`*IntegrationTests`): prawdziwy model, podrobione tylko granice
  (zegar, dźwięk, zdarzenia sesji audio, powiadomienia, defaults). Każdy nowy test raz celowo psujemy (`strategia-testow`).
- Dźwięk: `AVAudioSession` `.playback` + `.mixWithOthers`, tryb tła `audio`; sygnały całej sesji planowane z góry na osi
  czasu audio (`ToneSignalPlayer.plan`), Timer tylko odświeża ekran. Szczegóły i uzasadnienie: `docs/odtwarzacz.md`.
- Granice (zegar, dźwięk, defaults, pliki) wchodzą jednym punktem: `AppEnvironment` w `MinutnikApp`. Podróbki e2e
  (`SimulatedEnvironment`) tylko pod `#if targetEnvironment(simulator)`: `install.sh` buduje Debug na telefon,
  więc `#if DEBUG` ich nie odcina. W widokach i modelu bez `if e2e`.
- Teksty UI po polsku, krótkie.
- Commit po polsku, tytuł ≤ 72 znaki, w treści „dlaczego”.

## Przed code review

1. Testy na symulatorze zielone (komenda wyżej).
2. Zmiana dotyka UI, dźwięku albo zegara → także schemat `MinutnikE2E` zielony na symulatorze.
3. `mattpocock-skills:code-review` od `origin/master` (Standards = ta sekcja, Spec = cel zmiany z czatu).

## Przed pushem

1. Uwagi z code review poprawione albo świadomie odłożone (zapisane w commicie lub w czacie).
2. Testy zielone po poprawkach.
3. Zmiana dotyka dźwięku, tła albo zegara → `bin/install.sh` i lista ręczna niżej na telefonie,
   raz na końcu (kroki z oczekiwanym wynikiem, user odpisuje ✅/❌).
4. `git push`.

## Ręcznie na telefonie (czego symulator nie sprawdzi)

Jedna lista do zbiorczej próby, po kolei; przy każdym punkcie odpisz ✅/❌. Live Activity nie ma w MVP
(rozszerzenie zajęłoby ostatni slot apki na darmowym koncie), więc nie jest sprawdzana.

- M1 Start: `bin/install.sh` → ikona „Minutnik” na telefonie → apka startuje, widać „Minutnik” i wersję z commitem.
  Oczekiwane: przy pierwszym starcie pytanie o powiadomienia → „Pozwól”; Thread Cam dalej startuje z ikony.
- M2 Tło (na liście dotknij „PRM” → „Start”):
  - a) zablokuj ekran zaraz po „Start” → sygnał każdej fazy słychać na zablokowanym telefonie, na końcu trzy tony;
    przy końcu każdej fazy cichy baner z nazwą następnej fazy, na końcu „Koniec sesji” (dźwięk daje tylko apka);
  - b) przełącznik wyciszenia włączony → sygnały dalej słychać;
  - c) muzyka w Spotify/Muzyce, potem „Start” → muzyka gra dalej w tej samej głośności, sygnały na jej tle;
    po końcu albo „Przerwij” muzyka gra bez zmian;
  - d) połączenie telefoniczne (albo Siri) w trakcie fazy → sesja w pauzie („Wznów”); po rozłączeniu sama rusza,
    „Zostało” liczy od miejsca przerwania, sygnały wracają w rytmie;
  - e) słuchawki w trakcie sesji, potem wyjęcie → pauza bez samoczynnego wznowienia; „Wznów” → sygnały wracają;
  - f) „Pauza”, potem blokada ekranu na dłużej niż faza → cisza, żadnego sygnału ani banera; „Wznów” → sygnały
    i banery wracają od bieżącej fazy; „Przerwij” → żadnych kolejnych banerów. Z muzyką: po „Pauza” muzyka cichnie i staje,
    „Wznów” → muzyka i sygnały wracają; 30 min pauzy z zablokowanym ekranem → bateria jak w spoczynku;
  - g) „Start”, zaraz potem zabij apkę z przełącznika i otwórz ją ponownie → przez kolejne minuty żadnego baneru z tej sesji.
- M3 Odtwarzacz: przy każdej nowej fazie (też po przesunięciu do innej grupy) podwójne stuknięcie wibracji, w rozluźnieniu stuknięcie co 4 s,
  przy 3-2-1 mocne stuknięcia, na końcu sesji trzy; wszystko przy grających sygnałach (Core Haptics `playsHapticsOnly`); przy zablokowanym ekranie telefon nie wibruje, po odblokowaniu bez nadrobionych stuknięć;
  w sesji nie ma „Wróć”, gest od lewej krawędzi nic nie robi; w trakcie nie ma „Przerwij” (pod „Pauza” puste miejsce, stuknięcie tam nic nie robi),
  „Pauza” → w tym samym miejscu „Wznów”, pod nim „Przerwij” → „Wróć do listy” wraca do listy;
  w rozluźnieniu duży pierścień oddechu (Wdech/Trzymaj/Wydech/Trzymaj, 4-3-2-1), pod nim mały licznik fazy;
  instrukcje fazy czytelne bez przewijania przy domyślnej czcionce.
- M5 Wygląd: lista, „O ćwiczeniu” i sesja na gwiezdnym tle „Noc” (indygo, smugi z górnych rogów, rzadkie gwiazdy, kilkanaście
  łagodnie migoczących — bez błysków); w sesji pierścień od góry ubywa zgodnie z zegarem, przy napinaniu turkusowy (cyfry i „NAPINANIE”),
  przy rozluźnieniu miętowy; pierścień płynnie się kurczy przy napinaniu i rośnie przy rozluźnieniu, a z Reduce Motion stoi (ubywa tylko obwód).
  Pole oddechu: „Wdech” lawendowe, „Trzymaj” złote z jasnym obrysem pola (pełne i puste), „Wydech” miętowe; kolor przenika się ~1 s
  (także z Reduce Motion), poświata za polem w tym samym kolorze; wokół pola 4 ćwiartki, bieżąca świeci.
  Przy starcie fazy, podglądu i po przesunięciu pierścień (i mały licznik w rozluźnieniu) stoi od razu pełny — nie napełnia się, nie kręci, nie przenika; od razu ubywa.
- M9 Ekran startu i „Świt”: start z ikony → ~1,5 s gwiazdozbiór zapala się po kolei, „Minutnik”, potem płynnie lista (stuknięcie zamyka
  ekran startu, nie uruchamia niczego pod spodem); z Reduce Motion gwiazdozbiór stoi zapalony, gwiazdy nie migoczą. Na liście „Wygląd: Noc / Świt” → „Świt”: jasne
  brzoskwiniowo-lawendowe tło ze słońcem w rogu i dwiema wolno płynącymi chmurami, wszystkie napisy czytelne (także „Trzymaj” złote
  i „Wydech” na polu), pasek nawigacji ciemnym tekstem; po zabiciu apki „Świt” zostaje; z powrotem „Noc”.
  Bateria: sesja 10 min z zablokowanym ekranem → zużycie jak przed zmianą (gwiazdy stoją w tle).
- M6 Muzyka: na starcie „Muzyka: Kosmos” → „Start” → muzyka gra ciszej niż sygnały, tiki 3-2-1 słychać; zablokuj ekran → muzyka i sygnały grają dalej;
  „Pauza” → muzyka płynnie cichnie, „Wznów” → wraca; ikona nuty u góry → wycisza; na końcu muzyka wygasa; pętla po 2,5 min bez kliku;
  po zabiciu apki wybór „Kosmos” zostaje. To samo raz z „Synthwave” i z „Las” (ptaki i strumień). Ikona nuty: wyciszona = szara nuta przekreślona, jak w PWA.
- M7 Podgląd grupy: w „Rozluźnieniu” pod ryciną „Następne: <grupa> · 1:00”; na końcu rozluźnienia bez tików 3-2-1, za to jeden niski ton
  i ekran „NASTĘPNE” z nazwą grupy i odliczaniem 5 s, potem tiki 3-2-1 i grupa rusza sama; to samo przy zablokowanym ekranie z zamkniętymi oczami
  (baner „Następne: <grupa>”); stuknięcie w podgląd → pauza, „Wznów” → odliczanie od miejsca pauzy; w „Powrót” (ostatnia grupa) zajawki nie ma.
- M8 Karuzela: w sesji nie ma „Pomiń”; pod kartą kropki (15, bieżąca biała), na krawędziach blade chevrony. Przesuń kartę w lewo → karta idzie za palcem,
  po puszczeniu wyjeżdża, wjeżdża następna grupa na ekranie „NASTĘPNE” (ton, podwójne stuknięcie), kropka przeskakuje; w prawo → poprzednia grupa.
  Krótkie przesunięcie (mniej niż ćwierć ekranu, wolno) → karta wraca, grupa ta sama; szybki krótki rzut → przechodzi. Na „Wstęp” w prawo i na „Powrót”
  w lewo karta tylko lekko się wychyla i wraca, chevronu z tej strony nie ma. W pauzie przesunięcie → grupa rusza (pauza zdjęta).
  Stuknięcia dalej działają: rycina się powiększa, w podglądzie stuknięcie = pauza. VoiceOver: na kropkach „Ćwiczenie, 3 z 15”, przesunięcie w górę/dół
  zmienia grupę, w rotorze akcje „Następne”/„Poprzednie”. Reduce Motion: grupa zmienia się bez przesuwania karty.
- M10 Duży tekst: Ustawienia → Dostępność → Ekran i wielkość tekstu → Większy tekst, suwak na maksimum → lista przewija się do wersji,
  „Muzyka” i „Wygląd” zawijają przyciski pod nazwą, karta zestawu ma „Start ›” pod nazwą, nic nie wychodzi za ekran; z powrotem domyślna czcionka.


## Ręcznie na iPhonie: PWA (czego Playwright nie sprawdzi)

Po `bin/publikuj` i zielonym przebiegu, Safari na iPhonie; przy każdym punkcie ✅/❌.

- W1 Instalacja: Safari → `https://mdeperas.github.io/minutnik/` → Udostępnij → „Dodaj do ekranu początkowego” → ikona „Minutnik” z rysunkiem, nie zrzut strony.
- W2 Pełny ekran: start z ikony → bez paska Safari, niebo (indygo) pod paskiem stanu i przy dolnej krawędzi; na liście wersja z commitem.
- W3 Ekran nie gaśnie: PRM → „Start”, telefon odłożony na 2 min → ekran świeci, sesja idzie (auto-blokada np. 30 s).
- W4 Sygnały: ton przy każdej nowej fazie, na końcu sesji sygnał końca; przełącznik wyciszenia włączony → zapisz, czy słychać (Web Audio może milknąć).
- W5 Nadrabianie: w sesji wyjście do innej apki na ~3 fazy i powrót → licznik we właściwej fazie, **jeden** sygnał; w tle cisza, bez powiadomień.
- W6 Przerwij: w trakcie sesji pod „Pauza” puste miejsce (stuknięcie nic nie robi); „Pauza” → „Wznów” w tym samym miejscu, pod nim „Przerwij” → „Przerwano”.
- W7 Offline: tryb samolotowy, zamknięcie i start z ikony → lista i sesja działają.
- W9 Muzyka: „Muzyka: Synthwave” → „Start” → muzyka gra (ekran włączony) pod sygnałami; „Pauza” wycisza płynnie; przycisk z nutą wycisza (nuta przekreślona);
  po pierwszym odtworzeniu tryb samolotowy → ta sama ścieżka dalej gra.
- W10 Podgląd grupy: jak M7 przy włączonym ekranie (ton podglądu, „NASTĘPNE” 5 s, sam start grupy, stuknięcie = pauza).
- W11 Karuzela: w sesji nie ma „Pomiń”; u góry kropki (bieżąca dłuższa), przy brzegach ekranu wąskie krawędzie sąsiednich kart i strzałki ‹ ›.
  Przeciągnij palcem w lewo → karta jedzie za palcem, widać nazwę następnej grupy → po puszczeniu jej podgląd „NASTĘPNE” z tonem; w prawo → poprzednia grupa.
  Krótkie, wolne przeciągnięcie → karta wraca, podgląd się nie wstrzymuje; szybkie machnięcie → przejście. Przewijanie instrukcji w pionie dalej działa.
  Na „Wstęp” w prawo / na „Powrót” w lewo → karta tylko lekko ustępuje i wraca, strzałki w tę stronę brak. W pauzie przeciągnięcie → nowa grupa rusza (pauza zdjęta, „Przerwij” znika).
  Na początku każdej fazy pierścień od razu pełny, bez napełniania; ubywa tylko z czasem.
- W12 Wygląd: przy starcie z ikony na chwilę gwiazdozbiór „Minutnik”, potem lista; tło „Noc” z gwiazdami, kilka powoli migocze (bez błysków).
  W sesji kółko oddechu zmienia kolor płynnie: Wdech lawendowy, Trzymaj złoty z jasnym obrysem, Wydech miętowy; napinanie turkusowe; ćwiartka bieżącego etapu na pierścieniu świeci.
  Na liście „Wygląd: Świt” → jasne tło ze słońcem i chmurami, napisy czytelne; zamknięcie z przełącznika i start z ikony → od razu Świt (bez mignięcia Nocy),
  zegar i bateria na pasku stanu czytelne (ciemniejszy pas u góry). Ustawienia → Dostępność → Ruch → Ogranicz ruch: gwiazdy i chmury stoją, kółko nie rośnie, kolory dalej przenikają.
  Sesja 15 min z włączonym ekranem → telefon nie grzeje się wyraźnie bardziej niż przed zmianą (zapisz % baterii przed i po).
- W13 Duży tekst: Safari → aA → tekst 200% (albo Ustawienia → Safari → powiększenie strony) → lista przewija się; w sesji instrukcje da się doczytać przewijając ekran, Pauza/Przerwij pod pierścieniem, nie na nim.
- W8 Aktualizacja: po nowym `bin/publikuj` start z ikony → po chwili nowa wersja na liście bez ręcznego odświeżania;
  publikacja w trakcie sesji → sesja nie przeładowuje się, nowa wersja dopiero po jej końcu; wybrany wygląd i muzyka zostają.
