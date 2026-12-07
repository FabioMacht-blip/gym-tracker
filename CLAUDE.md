# Gym Tracker – Hinweise für Claude

Persönliche Fitness-App (nur ein Nutzer). Die vollständige Spezifikation steht in `SPEC.md`.
Dieses Dokument hält fest, **wo die Umsetzung bewusst von SPEC.md abweicht** und wie gebaut wird.

## Wichtige Entscheidungen (Abweichungen von SPEC.md)

- **Kein Mac, kein Apple Developer Program.** Gebaut wird ausschließlich über GitHub Actions
  (`.github/workflows/app.yml`, macOS-Runner). Installation auf dem iPhone per **Sideloadly** (Windows-PC)
  mit kostenloser Apple-ID → App läuft 7 Tage, dann neu signieren.
- **Kein HealthKit.** Sideloadly lässt das HealthKit-Entitlement bei kostenloser Apple-ID weg
  („Missing com.apple.developer.healthkit entitlement“, getestet mit `TestApp/`).
  → Keine `import HealthKit`-Zugriffe in der App. Health-Daten kommen über eine **Kurzbefehle-Brücke**
  (Apple „Kurzbefehle“ liest Health und übergibt an die App, z. B. per App Intent), geplant in Phase 5.
- **Keine eigene Watch-App.** Die Watch-App wurde mit kostenloser Apple-ID nicht auf die Uhr übertragen.
  Training auf der Watch läuft über Apples Trainings-App; Puls/kcal kommen nachträglich per Kurzbefehl.
- **Keine App Group, kein CloudKit, keine Widgets-Extension vorerst** (jede Extension kostet eine App-ID;
  kostenlose Apple-IDs haben nur wenige pro Woche). Widgets ggf. später.
- **Barcode-Scanner** über VisionKit (`DataScannerViewController`, kein Entitlement nötig) + **Open Food Facts**
  (`Support/OpenFoodFacts.swift`, freie Web-API ohne Schlüssel; vom Nutzer gewünscht). Gesendet wird nur der Barcode.
  Gescannte Produkte werden lokal gespeichert (`FoodItem.barcode`) → beim zweiten Scan ohne Internet.
- **Trainingsplan:** vom Nutzer entschieden → automatisch aus den Angaben erzeugt, frei bearbeitbar,
  Gewichte/Wiederholungen passt die App nach jedem Training an (später auch nach Schlaf/HRV aus der Health-Brücke).
- **3D-Körper (v0.6):** realistisches, drehbares Anatomie-Modell aus **BodyParts3D** (CC BY-SA 2.1 JP →
  Quellenangabe in Profil → Quellen und im Vollbild). Daten: GitHub-Spiegel `Kevin-Mattheus-Moerman/BodyParts3D`
  (raw.githubusercontent.com ist erreichbar), umgewandelt mit `tools/anatomy/` zu `Resources/Anatomy.dat`
  (~130 000 Dreiecke, 1,4 MB, Gruppen = `Muscle`-rawValues + `muscle`/`bone`/`skin`).
  Anzeige mit SceneKit: `Body3DView` (`DesignSystem/Components/Anatomy3D.swift`), Vollbild `BodyExplorerView`.
  Die gezeichnete Figur (`BodyMapPair`/`BodyThumbnail`) bleibt für kleine Vorschaubilder und als Fallback.
- Bundle ID: `de.gymtracker.app` (in Sideloadly bei „Advanced Options“ eintragen, Haken bei
  „Use automatic bundle ID“ raus).

## Projektstruktur

```
GymTracker/                 Xcode-Projekt (wird per XcodeGen aus project.yml erzeugt, nicht eingecheckt)
  project.yml
  GymTracker/
    App/                    App-Einstieg, Tab-Navigation (RootView)
    DesignSystem/           Theme (Farben, Abstände, Typo), Haptics, Components/
    Models/                 SwiftData-Modelle (+ Enums als rawValue-Strings)
    Features/<Bereich>/     View + ViewModel je Bildschirm (Today, Training, Nutrition, Progress, Profile, Showcase)
    Support/                DataStore, DemoData, Formatierung, Datum, Leveling
    Resources/              Assets (App-Icon, Launch-Farbe)
  GymTrackerTests/          Unit-Tests (XCTest)
scripts/screenshots.sh      Simulator-Screenshots mit Demo-Daten
TestApp/                    Alte Test-App (Health/Watch-Machbarkeit), nicht weiterentwickeln
```

## Bauen & Prüfen

- Push auf `main` → Workflow „App bauen“: XcodeGen → Build → Unit-Tests → Screenshots → unsignierte IPA.
- Ergebnisse als öffentliche GitHub-Releases (ohne Login abrufbar):
  - `app` → `GymTracker.ipa`
  - `screenshots` → PNGs (`iphone16pro-*.png`, `klein-*.png`)
- Build-Logs sind öffentlich lesbar über die GitHub-API (`/actions/jobs/<id>/logs`), auch ohne Token.
- Lokal (Linux-Container) gibt es kein Swift/Xcode: Code sorgfältig schreiben, der CI-Lauf ist der Compiler.

## Konventionen

- Sprache der App: komplett Deutsch, Zahlen mit Komma (`Fmt` in `Support/Formatting.swift` benutzen).
- Woche beginnt Montag: `Calendar.gym`, Wochentage ISO (1 = Mo … 7 = So).
- Zeit immer über `AppClock.now` (im Demo-Modus fest auf Donnerstag 10:15 der aktuellen Woche).
- MVVM: Berechnungen in reinen `…ViewModel`-Structs (ohne SwiftUI) → testbar.
- Jede View hat eine `#Preview` mit `DataStore.preview` (Demo-Daten).
- Keine externen Abhängigkeiten ohne Rückfrage.
- Swift-Sprachmodus 5, iOS 17 Minimum.

## Design-Regeln

- Farben nur aus `Theme` (dunkler Grund #0B0B0F, Karten #16161D, Akzent Lime #C6FF3D (`accent` für Text/Icons, `accentFill` für Flächen), Streak #FF8A3D, Gold für PRs;
  Protein blau, Kohlenhydrate gelb, Fett pink – überall identisch).
- Zahlen: `Font.number(_:)` (SF Pro Rounded, monospaced). Titel: `.screenTitle`, `.cardTitle`.
- Karten über `.card()`, aktive Elemente mit `.card(glow: Theme.accent)`.
- Tippflächen ≥ 56 pt (`Metrics.minTap`), Haupt-Buttons `.buttonStyle(.primary)`.
- Jede Aktion bekommt Animation + Haptik (`Haptics`). Alle Animationen respektieren „Bewegung reduzieren“.
- Leere Zustände immer mit `EmptyStateView` (Symbol + Text + nächster Schritt).
- Stil-Vorbild (vom Nutzer gewünscht): dunkel + Neon-Lime, leuchtende Körperfigur (`BodyFigure`/`BodyMapPair`,
  eigene Zeichnung in `Components/BodyMap.swift`), Muskelgruppen-Kreise, Übungs-Vorschaubilder (`BodyThumbnail`),
  große Zahlen mit Balken (`BigStatBars`), schwebende Tab-Leiste mit „+“ (`App/FloatingTabBar.swift`).
- Tab-Inhalte brauchen `.floatingTabBarInset()`, sonst verschwindet der untere Teil unter der Leiste.
- Profil ist kein Tab-Knopf mehr, sondern wird über den Avatar im Dashboard geöffnet.
- Dark Mode ist Standard, Light Mode muss sauber aussehen.

## Launch-Argumente (für Screenshots/Tests)

`-demoData` (In-Memory-Store mit Beispieldaten), `-initialTab heute|training|ernaehrung|fortschritt|profil|showcase|schnell|essen|live|einrichtung|koerper|abzeichen|galerie|rueckblick` (schnell = „+“-Blatt, essen = Lebensmittelsuche, live = laufendes Training, einrichtung = Erststart-Assistent, koerper = 3D-Körper im Vollbild, abzeichen = Abzeichen-Feier, galerie = alle Abzeichen, rueckblick = Monatsrückblick),
`-appearance dark|light|system`, `-scrollToBottom YES`.

## Phasenplan (angepasst)

1. ✅ Grundgerüst: XcodeGen-Projekt, SwiftData-Modelle, Tabs, CI
2. ✅ Design-System + Showcase (wartet auf Freigabe)
3. Körperkarte (17 Regionen, Live/Session/Woche/Gesamt, Detailseite) – teilweise: 3D-Körper (v0.6), Figur, Woche/Gesamt-Heatmap,
   Muskel-Tippen, Vernachlässigt-Hinweis; offen: Detailseite, Erholungsstatus, Live/Session
4. ✅ (v0.5) Training: Übungsbibliothek (~97, `Support/ExerciseLibrary.swift`), Einrichtung + Plan-Generator
   (`PlanGenerator`), Plan-Editor, Live-Training (`Features/Workout`), Pausentimer mit Mitteilung, Zusammenfassung
   mit Rekorden/XP, Verlauf; doppelte Progression (`Progression`). Laufendes Training liegt als `WorkoutSession`
   mit `endDate == nil` im Speicher und lässt sich fortsetzen (`WorkoutCoordinator`).
5. Health-Brücke per Kurzbefehl (Schritte, Puls, Schlaf, Ruhepuls, HRV, Gewicht; HF/kcal ans Training hängen)
6. ~~Watch-App~~ entfällt (siehe oben)
7. ✅ (v0.4) Ernährung: Zielrechner (Mifflin-St Jeor), Mahlzeiten-Log, ~50 Grundnahrungsmittel, Favoriten,
   Barcode-Scanner, eigene Lebensmittel; Körpermaße erfassen
8. ✅ (v0.7) Motivation, nach Vorbild Apple Fitness / Duolingo / Strava: Wochen-Serie mit Jokern (`StreakEngine`),
   ~40 Abzeichen mit Medaillen (`BadgeEngine`, `MedalView`), Monats-Challenge (+10 % zu den Vormonaten),
   Trends (13 vs. 52 Wochen), Monatsrückblick als Story (`RecapView`) zum Teilen, Konfetti, lokale Erinnerungen
   (`Reminders`), Training teilen. Alles wird aus den Trainings berechnet (`MotivationSnapshot`), nichts gespeichert
   außer „gesehene Abzeichen“ (UserDefaults). Die SwiftData-Modelle `Streak`/`Achievement` sind ungenutzt (bleiben fürs Schema).
   Offen: Fortschrittsfotos, Export
