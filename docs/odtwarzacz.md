# Odtwarzacz sesji (`SessionPlayer`)

Czysty typ (`Minutnik/Player/SessionPlayer.swift`), bez zegara, dźwięku i timerów. Każda akcja dostaje `now: Date`
i zwraca listę zdarzeń; granice (chapter 4+) tylko wołają `tick(now:)` i reagują na zdarzenia.

Kroki = fazy zestawu spłaszczone po kolei (grupa × faza, czas z `czasS`), a przed każdą grupą poza pierwszą (i poza
pustą) **podgląd grupy**: krok 5 s bez fazy (`phaseIndex == nil` / `faza: null`, `PlayerStep.previewSeconds` / `podgladMs`). Zegar: początek fazy (`startedAt`),
nie sumowanie ticków — koniec fazy = `startedAt + czas`, następna startuje dokładnie tam (bez dryfu).

## Stany

| Stan | Dane |
|---|---|
| gotowy (`ready`) | — |
| trwa (`running`) | krok, początek fazy |
| pauza (`paused`) | krok, ile fazy już minęło |
| zakończony (`finished`) | — |
| przerwany (`stopped`) | — |

## Przejścia

| Z | Akcja | Do | Zdarzenia |
|---|---|---|---|
| gotowy | `start` | trwa, krok 0 od `now` | `phaseStarted(0, now)` (pusty zestaw → zakończony, `sessionFinished`) |
| trwa | `tick`, przed końcem fazy | bez zmian | — |
| trwa | `tick`, po końcu fazy | trwa, następny krok od **końca** poprzedniego | `phaseStarted(k+1, koniec)` |
| trwa | `tick`, po końcu ostatniej | zakończony | `phaseStarted…`, `sessionFinished(koniec)` |
| trwa | `tick` po długim tle (np. 3 min) | trwa w fazie, w której wypada `now` | `phaseStarted` za każdą przeskoczoną fazę z jej planowym czasem; ewentualnie `sessionFinished` |
| trwa | `pause` | pauza (`pause`, `goTo`, `stop` najpierw nadrabiają jak `tick`) | zdarzenia nadrabiania |
| pauza | `resume` | trwa, początek = `now − minęło` | — |
| trwa / pauza | `stop` | przerwany | `sessionStopped(now)` |
| inne pary | dowolna | bez zmian | — |

| trwa / pauza | `goTo(group:)` / `idzDo(grupa)` | trwa, krok wejścia grupy od `now` (pauza zdjęta): podgląd grupy, a dla pierwszej grupy jej 1. faza | nadrabianie + `phaseStarted(wejście, now)` |
| dowolny | `goTo` poza zakresem grup (np. −1, liczba grup) albo na pustą grupę | bez zmian | — |

`start` tylko z gotowego; nowa sesja = nowy `SessionPlayer`.

## Podgląd grupy i zajawka (etap 1 karuzeli)

- Podgląd jest zwykłym krokiem osi czasu: kończy się sam po 5 s i grupa rusza z planowego końca (bez dryfu), więc działa
  przy zablokowanym ekranie tak samo jak fazy. Pauza, nadrabianie, `upcomingPhaseEnds`, „Zostało” sesji liczą go jak każdy krok.
- Ekran podglądu: nagłówek z nazwą i „Grupa N z M” nadchodzącej grupy, pierścień „NASTĘPNE” z odliczaniem do startu (bez skali i oddechu),
  rycina napięcia grupy, instrukcje jej 1. fazy, linia „Ćwiczenie m:ss · stuknij, by wstrzymać”. Stuknięcie = zwykła pauza (tylko gdy trwa podgląd).
- Zajawka: w ostatniej fazie grupy, po której idzie podgląd, linia „Następne: <grupa> · m:ss” (czas całej grupy).
  Ostatnia grupa i ekran przed startem — bez zajawki (`upcomingGroup(after:)` / `grupaZajawki`).
- Sygnały: wejście w podgląd = osobny ton (`.groupPreview` / `podglad`, 523 Hz); odliczanie 3-2-1 **nie** gra przed wejściem w podgląd
  (`countsDown(beforeLeaving:)` / `odliczaPrzedKoncem`), gra w podglądzie przed startem grupy. Haptyka tak samo (podwójne stuknięcie na wejściu,
  odliczanie tylko przed fazą, w podglądzie bez oddechu).
- Powiadomienia: baner „Następne: <grupa>” na wejściu w podgląd; koniec podglądu bez osobnego banera (grupa już zapowiedziana).
- Muzyka gra w podglądzie jak w fazie (stan „trwa”).
- `goTo`/`idzDo` pod przyszłą karuzelę (etapy 2–3).

## Karuzela grup w PWA (etap 2)

- PWA nie ma „Pomiń”: między grupami (ćwiczeniami) przechodzi się gestem. Przeciągnięcie w lewo = następna grupa, w prawo = poprzednia;
  cel to sąsiednia niepusta grupa (`sasiedniaGrupa`, `web/src/karuzela.ts`), a ruch idzie przez `idzDo`, więc ląduje na podglądzie grupy
  (pierwsza grupa: jej 1. faza) i zdejmuje pauzę. W obrębie grupy fazy biegną same.
- Gest (`web/src/gestKaruzeli.ts`, pointer events, działa też myszą): karta jedzie za palcem dopiero po 8 px w poziomie (pion zostaje dla przewijania);
  przejście, gdy przesunięcie ≥ ¼ szerokości albo machnięcie ≥ 0,4 px/ms na ≥ 24 px w tę samą stronę (`kierunekPrzesuniecia`), inaczej karta wraca.
  Na pierwszej/ostatniej grupie karta stawia opór (¼ ruchu). Kliknięcie po przeciągnięciu jest tłumione, żeby gest w podglądzie nie wstrzymywał sesji.
- Krokowość: kropki pod nazwą zestawu (jedna na niepustą grupę), krawędzie kart sąsiadów przy brzegach ekranu z nazwą grupy w trakcie gestu,
  subtelne strzałki ‹ › (przyciski „Poprzednie ćwiczenie”/„Następne ćwiczenie” dla czytnika), klawisze ← →. Brak sąsiada = brak strzałki i krawędzi.
- Przed Startem i po końcu karuzela stoi (`idzDo` działa tylko w trwa/pauza). Reduced motion: przejście bez przesuwu taśmy.
- Pasek fazy (obwód pierścienia) nie ma przejścia CSS na `stroke-dashoffset`: od pierwszej klatki fazy ma właściwą wartość, ubywa tylko z upływem czasu
  (test `sesja.spec.ts`). Obrót pierścienia przy zmianie fazy zostaje (sygnał „kątem oka”), nie zmienia wartości paska.

## Karuzela grup (iOS)

- Zamiast „Pomiń” przesunięcie karty: w lewo = następna grupa, w prawo = poprzednia; ląduje przez `goTo` na podglądzie grupy
  (pierwsza grupa: jej 1. faza), z sygnałem „teraz” i zdjętą pauzą. `skip`/`pomin` usunięte z modelu i z obu odtwarzaczy (2026-12-18).
- `GroupCarousel` (czysty typ): kolejność grup z kroków (puste pominięte, podgląd należy do swojej grupy), pozycja „N z M”, sąsiedzi.
  Na pierwszej grupie nie ma „poprzedniej”, na ostatniej „następnej”.
- `GroupSwipe`: karta idzie za palcem; przejście, gdy przesunięcie ≥ ¼ szerokości albo rzut (przewidywany koniec) ≥ ½ w tę samą stronę,
  a ruch jest bardziej poziomy niż pionowy; inaczej karta wraca. W stronę, w którą się nie da, karta idzie z oporem (¼ ruchu palca).
- Widok: kropki pod kartą (bieżąca biała), blade chevrony na krawędziach tylko tam, gdzie jest sąsiad. Animacja: karta wyjeżdża, grupa się zmienia,
  nowa wjeżdża z drugiej strony; z Reduce Motion zmiana bez przesuwania.
- Dostępność: kropki to element „Ćwiczenie, N z M”, regulowany (przesunięcie palcem w górę/dół w VoiceOver) i z akcjami „Następne”/„Poprzednie”;
  klawiatura: ← / →.
- Pierścienie (fazy, podglądu, oddechu, mały licznik) pojawiają się od razu z właściwą wartością — bez przenikania, obrotu i animacji wejścia
  (`appearsAtOnce`: `.id` + `.transaction { $0.animation = nil }`); animuje się tylko upływ czasu. Przesunięcie: grupa docelowa ustalona przy puszczeniu palca, kolejny gest czeka do końca animacji.

## Wyjścia dla granic

- Zdarzenia niosą planowy czas (`at`). Nadrabianie oddaje wszystkie przeskoczone fazy — granica decyduje, czy grać
  dźwięk (np. tylko gdy `at` jest blisko `now`, jak „cicho” w pierwowzorze).
- `upcomingPhaseEnds()` — końce wszystkich pozostałych faz (oś czasu) do zaplanowania sygnałów/powiadomień z góry;
  w pauzie puste (po `resume` plan liczy się od nowa).
- `remainingInPhase(now:)`, `remainingInSession(now:)` — w pauzie zamrożone.

## Dźwięk w tle (chapter 5)

- `SessionModel` przy start/wznów/przesunięciu oddaje `ToneSignalPlayer.plan` całą oś: sygnał bieżącej fazy „teraz” (tylko start/przesunięcie)
  i sygnał na każdy koniec fazy z `upcomingPhaseEnds()`. Gracz zamienia daty na `AVAudioTime(hostTime:)` i robi
  `AVAudioPlayerNode.scheduleBuffer(_:at:)` — sygnały grają z osi audio, nie z tyknięć Timera. Tyknięcia tylko odświeżają ekran
  i wykrywają koniec sesji: co 0,25 s przy aktywnej scenie, co 1 s poza nią (`SessionModel.sceneChanged` ze `scenePhase`), bo wtedy nic nie rysują. Pauza/przerwij → `cancelPlan`; koniec/przerwij/pauza → `endSession` (silnik i sesja audio gasną
  3 s po ostatnim sygnale, `notifyOthersOnDeactivation`), bo pauza z aktywnym silnikiem trzymałaby apkę żywą w tle godzinami.
  Wznów planuje od nowa i `plan` sam włącza sesję i silnik. Wyjątek: pauza od przerwania (telefon, Siri) zostawia sesję
  systemowi, żeby `shouldResume` mógł ją wznowić; koniec przerwania bez wznowienia → `endSession`.
  Muzyka przy głośności 0 (pauza, wyciszenie) po wygaszeniu dostaje `pause()`, nie gra cicho dalej; powrót głośności → `play()`.
- Sesja audio: `.playback` (gra mimo przełącznika wyciszenia i w tle z `UIBackgroundModes: audio`) + `.mixWithOthers`.
  Nie `.duckOthers`: ściszenie trwa, dopóki sesja jest aktywna, czyli całe ~26 min; włączanie sesji tylko na czas sygnału
  wymagałoby aktywacji w tle przed każdym sygnałem (z tyknięcia Timera), a cel to jedna aktywacja na sesję.
  Źródło: https://developer.apple.com/documentation/avfaudio/avaudiosession/categoryoptions-swift.struct/duckothers
- Podtrzymanie w tle: osobnej ciszy nie dokładamy. Silnik `AVAudioEngine` działa przez całą sesję, a węzeł gracza
  między zaplanowanymi buforami renderuje ciszę na wyjście — z punktu widzenia systemu apka cały czas gra. Źródło:
  https://developer.apple.com/documentation/avfoundation/configuring-your-app-for-media-playback (tryb `audio` + aktywna
  sesja `.playback` = granie w tle) *(wniosek: render ciszy przez działający silnik liczy się jako granie; sprawdza M2)*.
- Gdy `plan` albo zmiana konfiguracji nie zdoła włączyć sesji lub silnika (np. tuż po rozmowie), `ToneSignalPlayer` ponawia po 1, 2, 4 i 8 s
  i planuje sygnały, które jeszcze nie minęły; nowy plan, pauza i koniec sesji przerywają ponawianie. W tle bez aktywnej sesji audio
  system usypia apkę, więc ponowienie po czasie może nie ruszyć: powrót na ekran w trakcie sesji woła `restoreIfSilent` (włącza od nowa, gdy silnik stoi).
  Komunikatu „Brak dźwięku” w UI nie ma.
- Zmiana konfiguracji silnika (np. podłączenie słuchawek) zatrzymuje silnik → `ToneSignalPlayer` startuje go i planuje
  pozostałe sygnały od nowa.
- Przerwania i trasa (`SystemAudioSessionEvents`): przerwanie → `pause`; koniec przerwania z `shouldResume` → `resume`
  (tylko jeśli pauzę zrobiło przerwanie); `oldDeviceUnavailable` (wyjęte słuchawki) → `pause` bez wznawiania.
  https://developer.apple.com/documentation/avfaudio/handling-audio-interruptions ;
  https://developer.apple.com/documentation/avfaudio/responding-to-audio-route-changes
- Powiadomienia: zgoda pytana przy starcie apki (ekran zestawów), banery bez dźwięku — dźwięk daje tylko apka, bez dublowania.
  Planowane z osi końców faz przy start/wznów/przesunięciu (tytuł = następna faza, na końcu „Koniec sesji”), kasowane przy pauzie,
  przerwaniu i przerwij (naturalny koniec ich nie kasuje: tyknięcie tuż po końcu zdjęłoby baner „Koniec sesji”, zanim system go pokaże), a także przy starcie apki (`AppEnvironment.cancelAlertsOfKilledSession` w `MinutnikApp.init`):
  sesja żyje tylko w pamięci, więc po zabiciu apki banery zabitej sesji nie mają do czego wracać; PRM ma 27 faz i 14 podglądów (banery tylko na końcach faz), poniżej limitu 64.
- Live Activity: odłożona. Wymaga rozszerzenia widgetu (osobne App ID `com.md4ps.minutnik.widget`); na darmowym koncie
  rozszerzenia liczą się do limitu 3 apek (wg AltStore, niepotwierdzone przez Apple), więc zajęłoby ostatni wolny slot.
  Decyzja 2026-11-19: pominięta w MVP.
