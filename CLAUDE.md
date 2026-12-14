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

- Push auf einen Zweig `ideen/**` → Workflow „Prüfen“ (`pruefen.yml`): nur Build + Tests, keine Veröffentlichung.
- Push auf `main` → Workflow „App bauen“: XcodeGen → Build → Unit-Tests → unsignierte IPA → Release `app` (nur bei grünen Tests)
  → Screenshots (dürfen scheitern, kleines Gerät nur 5 Bilder per `ONLY`) → Release `screenshots`.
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

- Stil (v1.0, nach Design-Vorlage des Nutzers): schwarzer Grund, pastelliger **Mint → Lavendel-Verlauf** als Marke
  (`Theme.brandGradient`, `brandGradientHorizontal`, `Theme.mint` #9EF0DA, `Theme.lavender` #C6C2F8). Kein Neon, kein Glow,
  keine farbigen Schatten – nur `.black`-Schatten für schwebende Elemente.
- Farben nur aus `Theme`: Grund #000000 (hell #F2F2F7), Karten #1A1A1E (hell weiß), `cardRaised` #2A2A30;
  `accent` = Mint für Text/Symbole (hell: Petrol #0F7F6C), `accentFill` für Flächen, `accent2` = Lavendel;
  Streak #FF8A3D, Gold für PRs; Protein blau, Kohlenhydrate gelb, Fett pink, Wasser cyan – überall identisch.
- **Verlaufs-Karte** `.highlightCard()` (bzw. `.card(highlighted:)`) für das Wichtigste eines Bildschirms (Heute-Training,
  heutiger Plantag, Wochenvolumen, laufendes Training). Darin gilt das helle Farbschema (dunkle Schrift) und
  `\.isOnHighlight == true`: Haupt-Button wird schwarze Kapsel, Zeilen/Chips `Theme.onHighlightSurface`, Overline dunkel.
- Haupt-Buttons `.buttonStyle(.primary)` = Verlaufs-Kapsel mit schwarzer Schrift (auf Verlaufs-Karten schwarz/weiß),
  Nebenaktionen `.secondary` = graue Kapsel.
- Kennzahl-Kacheln `StatTile` sind hell (weiß, `surface: Theme.mint` oder `Theme.lavender`) mit dunkler Schrift.
- Tab-Leiste: Verlaufs-Kapsel, dunkle Symbole ohne Beschriftung (Punkt unter aktivem Tab), schwarzes rundes „+“.
- Typo: Texte in SF Pro, Überschriften **heavy + kursiv** (`.screenTitle`, `.cardTitle`, `.sectionTitle`, `.heroTitle`;
  Navigationstitel kursiv über `UINavigationBar.appearance()` in `GymTrackerApp`). Zahlen `Font.number(_:)` (SF Pro Rounded, monospaced).
- Normale Karten über `.card()` (flach, ohne Rand).
- Tippflächen ≥ 56 pt (`Metrics.minTap`), Haupt-Buttons `.buttonStyle(.primary)`.
- Jede Aktion bekommt Animation + Haptik (`Haptics`). Alle Animationen respektieren „Bewegung reduzieren“.
- Leere Zustände immer mit `EmptyStateView` (Symbol + Text + nächster Schritt).
- Bausteine: Körperfigur (`BodyFigure`/`BodyMapPair`, eigene Zeichnung in `Components/BodyMap.swift`), Muskelgruppen-Kreise, Übungs-Vorschaubilder (`BodyThumbnail`),
  große Zahlen mit Balken (`BigStatBars`), schwebende Tab-Leiste mit „+“ (`App/FloatingTabBar.swift`).
- Tab-Inhalte brauchen `.floatingTabBarInset()`, sonst verschwindet der untere Teil unter der Leiste.
- Profil ist kein Tab-Knopf mehr, sondern wird über den Avatar im Dashboard geöffnet.
- Dark Mode ist Standard, Light Mode muss sauber aussehen.

## Launch-Argumente (für Screenshots/Tests)

`-demoData` (In-Memory-Store mit Beispieldaten), `-initialTab heute|training|ernaehrung|fortschritt|profil|showcase|schnell|essen|live|einrichtung|koerper|abzeichen|galerie|rueckblick|uebung|rekorde|muskel|ernaehrungsverlauf|verlauf|check|koerperverlauf|foto|health|bewertung|creatin` (schnell = „+“-Blatt, essen = Lebensmittelsuche, live = laufendes Training, einrichtung = Erststart-Assistent, koerper = 3D-Körper im Vollbild, abzeichen = Abzeichen-Feier, galerie = alle Abzeichen, rueckblick = Monatsrückblick, uebung = Verlauf Bankdrücken, rekorde = Übungen & Rekorde, muskel = Detailseite Brust, ernaehrungsverlauf = Ernährung im Rückblick, verlauf = Aktivitäten-Verlauf, check = Gesundheits-Check, koerperverlauf = Körper-Verlauf mit 3D-Körper, foto = Foto-Modus mit Beispiel-Etikett, health = Apple-Health-Seite, bewertung = Mengen-Ansicht „Schoko-Müsli“ mit Muskelaufbau-Bewertung, Tipps und Drehrad, creatin = Heute bei der Creatin-Karte, plaene = „Meine Pläne“, ablauf = Heute mit Ablauf-Warnung (App läuft in 20 h ab), aufwaermen = Oberkörper A frisch gestartet mit Scheiben/Aufwärmsätzen/Notiz, deload = Heute mit Deload-Vorschlag, pause = türkiser Pausen-Bildschirm nach dem ersten Satz, auswaerts = „Döner Kebab“ schätzen (Spanne, Extra-Soße, Handregeln), abschluss = Training komplett abgehakt → Zusammenfassung mit Statistik, statistik = Trainings-Statistik),
`-appearance dark|light|system`, `-scrollToBottom YES`.

## Phasenplan (angepasst)

1. ✅ Grundgerüst: XcodeGen-Projekt, SwiftData-Modelle, Tabs, CI
2. ✅ Design-System + Showcase (wartet auf Freigabe)
3. Körperkarte (17 Regionen, Live/Session/Woche/Gesamt, Detailseite) – teilweise: 3D-Körper (v0.6), Figur, Woche/Gesamt-Heatmap,
   Muskel-Tippen, Vernachlässigt-Hinweis, Detailseite mit Erholungsstatus (v0.9); offen: Live/Session
4. ✅ (v0.5) Training: Übungsbibliothek (`ExerciseLibrary.all` = `core` ~97 für den Plan-Generator + `extended` ~87 in `ExerciseLibraryExtended.swift`; `candidates()` nutzt nur `core`), Einrichtung + Plan-Generator
   (`PlanGenerator`), Plan-Editor, Live-Training (`Features/Workout`), Pausentimer mit Mitteilung, Zusammenfassung
   mit Rekorden/XP, Verlauf; doppelte Progression (`Progression`). Laufendes Training liegt als `WorkoutSession`
   mit `endDate == nil` im Speicher und lässt sich fortsetzen (`WorkoutCoordinator`).
5. ✅ (v1.3) Health-Brücke per Kurzbefehl – siehe Punkt 14; offen: HF/kcal der Watch-Trainings ans Training hängen
6. ~~Watch-App~~ entfällt (siehe oben)
7. ✅ (v0.4) Ernährung: Zielrechner (Mifflin-St Jeor), Mahlzeiten-Log, ~50 Grundnahrungsmittel, Favoriten,
   Barcode-Scanner, eigene Lebensmittel; Körpermaße erfassen
8. ✅ (v0.7) Motivation, nach Vorbild Apple Fitness / Duolingo / Strava: Wochen-Serie mit Jokern (`StreakEngine`),
   ~40 Abzeichen mit Medaillen (`BadgeEngine`, `MedalView`), Monats-Challenge (+10 % zu den Vormonaten),
   Trends (13 vs. 52 Wochen), Monatsrückblick als Story (`RecapView`) zum Teilen, Konfetti, lokale Erinnerungen
   (`Reminders`), Training teilen. Alles wird aus den Trainings berechnet (`MotivationSnapshot`), nichts gespeichert
   außer „gesehene Abzeichen“ (UserDefaults). Die SwiftData-Modelle `Streak`/`Achievement` sind ungenutzt (bleiben fürs Schema).
   Offen: Fortschrittsfotos
9. ✅ (v0.8) Datensicherung + Wasser per Scanner + ruhigeres Design:
   - Alle Daten liegen dauerhaft in SwiftData (Trainings/Sätze, Mahlzeiten, Wasser, Körpermaße, Profil, Pläne).
   - `Support/Backup.swift`: JSON-Sicherung (`BackupFile`, Übungen per `key`), Export/Wiederherstellen in Profil › Datensicherung
     (`fileExporter`/`fileImporter`, z. B. iCloud Drive). `AutoBackup`: beim Verlassen der App Tagesdatei in
     Documents/Sicherungen (14 Tage), sichtbar in der Dateien-App (`UIFileSharingEnabled`). Vor einem Wiederherstellen
     wird der aktuelle Stand extra gesichert.
   - `DataStore.makeContainer`: Speicher, der nicht aufgeht (z. B. kaputte Migration), wird nach Documents/Defekt-… verschoben,
     danach Angebot, die letzte automatische Sicherung zurückzuspielen. Neue Modell-Felder immer mit Standardwert anlegen!
   - Scanner/Mengen-Ansicht: bei Getränken Auswahl „Essen / Wasser / Beides“ (`DrinkMode`, pro Produkt gemerkt in
     `FoodItem.drinkModeRaw`). „Wasser“ legt einen `WaterEntry` an (Wasser-Ring), keine Kalorien.
10. ✅ (v0.9) Fortschritt sichtbar machen – reine Logik in `Support/ProgressEngines.swift` (`SessionLog`/`SetLog` als
    SwiftData-freie Kopie der Trainings, getestet in `ProgressEngineTests`):
    - `ExerciseHistoryEngine`: Verlauf je Übung (`ExerciseHistory`/`ExerciseDay`), Rekorde werden aus dem Verlauf
      berechnet (Hauptkennzahl 1RM nach Epley bzw. Wdh. bei Körpergewicht), nicht aus `SetEntry.isPersonalRecord`.
      Ansicht `ExerciseDetailView(exerciseKey:)` (Diagramm 1RM/Gewicht/Volumen/Wdh., 3M/6M/1J/Alle, Bestwerte, alle Trainings),
      `RecordsView` (alle Übungen + neue Rekorde). Erreichbar aus Fortschritt, Übungsbibliothek, Trainingsdetails, Live-Training (…-Menü).
    - `BodyTrend`: 7-Tage-Durchschnitt, Veränderung 30 Tage, Tempo/Woche; Karte „Körper“ in Fortschritt (Gewicht, Umfänge, KFA).
    - `NutritionHistory`: Durchschnitte, Ziel-Treffer, Wochenwerte, Makro-Anteile → `NutritionHistoryView`
      (Ernährung › Diagramm-Knopf oben rechts, Fortschritt › Ernährung).
    - `MuscleInsights`: Erholung (72/48/36 h je Muskelgröße, ×0,75 bei < 4 Sätzen, ×1,25 bei > 8) und Sätze pro Woche
      (Ziel 10–20) → `MuscleDetailView` (aus Körperkarte, Muskelliste, 3D-Vollbild).
11. ✅ (v1.0 Beta) Teststart: `BetaSmokeTests` spielt einen echten Erststart ohne Demo-Daten durch (Grunddaten, Plan für
    alle Ausrüstungen, Training starten/abschließen/Rekorde, Verwerfen, Essen/Wasser, Ziele, Sicherung → neues Gerät).
    Beim Verlassen der App wird sofort gespeichert (`scenePhase` ≠ active). Neues Design Mint → Lavendel (siehe Design-Regeln).
12. ✅ (v1.1) Verlauf & Gesundheits-Check (Wünsche aus dem Beta-Test):
    - `Support/ActivityLog.swift` + `Features/History/ActivityHistoryView.swift`: alle Einträge der letzten 30 Tage
      (Essen, Wasser, Trainings, Körpermessungen) wie Bank-Umsätze nach Tagen mit Tagessumme; Filter-Chips; Antippen/Wischen
      → Rückfrage (Alert) → zurücksetzen (löschen; bei Trainings auch Sätze + XP). „Auswählen“ für viele Einträge
      (ganzer Tag / alle gefilterten). Erreichbar: Heute › „Letzte Aktivitäten“, Ernährung (Uhr-Symbol), Profil.
    - `Support/HealthCheck.swift` (`HealthCheck.evaluate`, getestet in `HealthCheckTests`): bewertet BMI (WHO, bei niedrigem
      KFA nicht abwerten), Körperfett (ACE), Taille/Größe (< 0,5), Gewichtsverlauf je Ziel, Blutdruck (ESC/ESH), Ruhepuls,
      Ernährung der letzten 14 Tage vs. Ziele (ab 3 Tagen), Trainings/Woche (WHO ≥ 2). Ampel gut/okay/Hinweis + Punkte 0–100,
      empfohlene Ziele (`recommendedGoals`, Abweichung > 5 % → Vorschlag). Ansicht `HealthCheckView` („Dein Check“) mit
      Übernehmen/Anpassen (`GoalsEditorView`). Keine Diagnose – Hinweis im Bildschirm.
    - `BodyMeasurement` hat neu `systolic`/`diastolic`/`restingHeartRate` (optional; auch in der Sicherung).
    - Einrichtung: Schritt „Alltag“ (Aktivität) + neuer Schritt „Deine Tagesziele“ (empfohlen, anpassbar, BMI-Einordnung).
13. ✅ (v1.2) Rückgängig, Coach, Körper-Verlauf, Foto-Modus:
    - `Support/UndoCenter.swift`: nach Wasser/Essen kurz „Rückgängig“ über der Tab-Leiste (Wasser-Serien zusammengefasst,
      Warnung ab 6 l/Tag bzw. 2000 kcal/Eintrag). In `RootView` als Environment, optional gelesen (`UndoCenter?`).
    - `Support/PlateauDetector.swift` + `Features/Progress/PlateauViews.swift`: Stillstand (3 Trainings ohne Bestwert) bzw.
      sinkende Leistung (< 93 % vom Bestwert) mit konkreten Tipps; in Übungsdetail und Fortschritt › „Coach-Hinweise“, auch im Check.
    - `Support/BodyProgress.swift` (`BodyProgressEngine`, getestet in `BodyProgressTests`): Monat für Monat Gewicht → Magermasse/Fett.
      Start-KFA gemessen oder Deurenberg; Muskelzuwachs gedeckelt (Aragon: 1,25/0,75/0,4 % KG pro Monat, Frauen ½, nur mit
      Training ab 13 Einheiten/Monat voll), Abnahme 10 % (mit) bzw. 25 % (ohne Krafttraining) aus Magermasse, FFMI-Grenze 25/21,5,
      Prognose 3 Monate (±1 %/Monat). `BodyShape` → `Body3DView(shape:)`: Geometrie-Shader schiebt Muskeln/Haut entlang der
      Normalen (Meter, echt oder ×5). Ansicht `BodyProgressView` (Fortschritt › „Körper-Verlauf“).
    - Foto-Modus (`Support/FoodPhoto.swift` rein/testbar, `Support/FoodPhotoAnalyzer.swift` mit Vision, `Features/Nutrition/PhotoFoodView.swift`):
      Texterkennung → `NutritionLabelParser` (pro 100 g/ml, Portion), sonst `VNClassifyImageRequest` → `FoodPhotoMatcher`
      (Grundnahrungsmittel + ~40 Gerichte mit Portion), sonst Rückfrage „Was ist das?“ mit Suche/Anlegen. Alles auf dem Gerät.
      Einstieg: Essen hinzufügen › „Foto“, „+“ › „Essen fotografieren“. `SampleLabel` zeichnet ein Etikett für Screenshot/Test.
14. ✅ (v1.3) Health-Brücke per Kurzbefehl (statt HealthKit):
    - Modell `HealthDay` (ein Eintrag pro Tag: Schritte, aktive/Ruhe-kcal, Ruhepuls, HRV, Schlaf h). Gewicht/KFA/Blutdruck werden
      `BodyMeasurement` mit `sourceRaw = "health"` (eine pro Tag, keine Dopplung zu gleicher eigener Messung).
    - Empfang: App-Intent `SendHealthDataIntent` („Gesundheitsdaten an Gym Tracker senden“, `Support/HealthIntents.swift`, läuft ohne
      die App zu öffnen, Speicher über `DataStore.shared`) und Link `gymtracker://health?schritte=…&schlaf=…` (`onOpenURL` in `RootView`).
    - `Support/HealthImport.swift` (getestet in `HealthImportTests`): Listen → Summe/Durchschnitt, Plausibilitätsgrenzen,
      Schlaf-Einheit erkannt (> 1440 = Sekunden, > 24 = Minuten, sonst Stunden; > 16 h verworfen), Zahlen mit Komma/Tausenderpunkt.
      `HealthSummary` = Ø 7 Tage (Schritte ohne heute).
    - Ansicht `HealthDataView` („Apple Health“: Status, Werte, 14-Tage-Diagramme, Schritt-für-Schritt-Anleitung für Kurzbefehl +
      Automation). Erreichbar: Heute › Karte „Apple Health“, Profil, Check. Gesundheits-Check: neue Kategorie „Schlaf & Alltag“
      (Schlaf 7–9 h, Schritte ≥ 8.000), Ruhepuls aus Health. Sicherung enthält `healthDays` (optional).
15. ✅ (v1.4) Muskelaufbau-Bewertung, Creatin, Drehrad (Wünsche des Nutzers):
    - `Support/MuscleFoodRating.swift` (getestet in `MuscleFoodRatingTests`): Note Schwach/Okay/Gut/Sehr gut (0–100) pro Lebensmittel:
      70 Punkte Protein (Dichte g/100 kcal, voll ab 10, und Menge pro 100 g, voll ab 15 g bzw. 6 g/100 ml bei Getränken; der kleinere Wert zählt),
      30 Punkte Energiequelle (Fett-Anteil > 35 % zieht ab, Fett + Zucker/Stärke halbiert, Zucker/zuckrige Getränke = 0). Kalorienfreies wird nicht bewertet.
      Karte „Muskelaufbau“ in `FoodAmountView` (nach Scan/Suche/Foto). Tipps nur auf Knopfdruck („Besser machen?“, nur bei Okay/Schwach):
      eiweißreiche Ergänzung aus dem Katalog (süß: Skyr/Quark/Whey, herzhaft: Hähnchen/Thunfisch/Hüttenkäse/Eier; mit Note der ganzen Mahlzeit,
      „Dazu“ trägt sie beim Speichern mit ein), halbe Menge, Tausch-Tipp. Nichts wird aufgedrängt.
    - Creatin (`Support/Creatine.swift`, getestet in `CreatineTests`): Creatin-Produkte = Name enthält creatin/kreatin/creapure oder
      `FoodItem.creatineFlag` (Schalter im Lebensmittel-Editor). Eingetragen als `MealEntry` (0 kcal, kein Wasser-Modus). Tagesdosis
      `@AppStorage(Creatine.doseKey)` (Standard 5 g, 90 % reichen). Heute-Karte `CreatineCard`: Ring, Wochenpunkte, Serie, „Eingenommen“
      (zuletzt benutztes Produkt oder „Creatin Monohydrat“), Menü Dosis/Dose scannen. Scan ohne Nährwerte → Creatin wird direkt übernommen.
    - `RulerDial` (DesignSystem/Components): waagerechtes Drehrad mit Rastung + Haptik je 1 g/ml; in der Mengen-Ansicht über „Individuell“.
    - Heute zeigt die Apple-Health-Karte nur noch, wenn Daten angekommen sind (Einrichtung weiter über Profil).
16. ✅ (v1.5) Ablauf-Erinnerung, eigene Pläne, mehr Übungen:
    - `Support/AppExpiry.swift` (getestet in `AppExpiryTests`): liest `ExpirationDate` aus `embedded.mobileprovision`; Mitteilungen am Vortag 18 Uhr
      und 3 h vorher; `ExpiryBanner` auf Heute ab 48 h (mit „Jetzt sichern“), Profil zeigt „App gültig bis“.
    - Mehrere Pläne, einer aktiv (= auf Heute). `Support/PlanLibrary.swift` (anlegen, aktivieren, duplizieren, löschen, Training als Plan speichern),
      `Features/Training/PlansView.swift` („Meine Pläne“ + `PlanEditorView`), `SaveAsPlanButton` (Zusammenfassung freies Training, Trainingsdetails).
    - `Support/PlanSchedule.swift` (getestet in `PlanScheduleTests`): Tage mit Wochentagen wie bisher; Tage ohne Wochentage = flexibel, reihum
      (nach dem zuletzt trainierten der nächste) → Heute zeigt „Als Nächstes“.
    - Eigene Übungen im Übungs-Picker (`CustomExerciseEditorView`, key `custom_<uuid>`).
17. ✅ (v1.6) Mahlzeiten wiederholen, Scheiben-Rechner, Übungsnotizen, Deload:
    - `MealTemplate`/`MealTemplateItem` (neue Modelle) + `Support/MealRepeat.swift` (getestet in `MealRepeatTests`): „Wie gestern“ (ohne Creatin)
      und gespeicherte Mahlzeiten. Ernährung › Mahlzeit: Chips bei leerer Mahlzeit + „…“-Menü (speichern/eintragen); Essen hinzufügen › „Gespeicherte Mahlzeiten“.
    - `Support/GymMath.swift` (getestet in `GymMathTests`): `PlateCalculator` (Scheiben je Seite, Stange per `@AppStorage(barWeightKg)`),
      `WarmupPlanner` (Stange ×10, dann ~40/60/80 %), `Deload` (Vorschlag ab 6 harten Wochen am Stück bzw. 4 + ≥ 2 Stillstände; Woche = ½ Sätze, −10 % Gewicht;
      Zustand in UserDefaults `deloadUntil`/`deloadSnoozedUntil`/`deloadLastEnd`). `WorkoutSession.isDeload` – zählt nicht für Vorschläge/Stillstand.
      Live-Training: Scheiben-Zeile (Langhantel), aufklappbare Aufwärmsätze (nur Grundübungen, nicht gespeichert), Deload-Hinweis.
      Heute: `DeloadCard` (Vorschlag/aktiv), Training-Menü: Deload starten/beenden.
    - `Exercise.userNote`: Notiz je Übung (Live-Training …-Menü, Info-Blatt). Sicherung: `exerciseNotes`, `mealTemplates`, `Session.isDeload` (optional).
18. ✅ (v1.7) Icon-Set des Nutzers (3 Bögen à 12 Illustrationen: Abzeichen, Ernährung, Training): freigestellt (Hintergrund-Verlauf
    per Polynom geschätzt → Alpha) nach `Assets.xcassets/Illustrations/<badge|food|gym>_<name>`. `Illustration` + `IllustrationTile`
    (`DesignSystem/Components/Illustration.swift`, immer auf dunkler Kachel `Theme.illustrationTile`, weil die Bilder für dunklen Grund gemacht sind).
    `FoodIllustration` ordnet Lebensmittel per Name zu (getestet in `IllustrationTests`). Eingesetzt: Lebensmittel-Zeilen, Einträge, gespeicherte
    Mahlzeiten, Wasser-/Creatin-/Health-Karte, Abzeichen-Kategorien (`Badge.Category.illustration`), Einrichtung „Wo trainierst du?“.
19. ✅ (v1.8) Wünsche aus dem Alltag:
    - Pause: `Support/RestAdvisor.swift` (getestet in `RestAdvisorTests`): Standard 2:00 (`@AppStorage(restBaseSeconds)`), angepasst
      (schwere Grundübung bis 6 Wdh. +1 min, Isolation −30 s, ab 15 Wdh. −45 s, Halteübung −30 s, Deload −30 s; 45 s–5 min). Automatik abschaltbar
      (`restAutoAdjust`, dann Pause aus dem Plan). Profil › „Pause zwischen Sätzen“. Nach jedem Satz `RestOverlay` im Vollbild in `Theme.rest` (Türkis):
      „Zeit für eine Pause“, Countdown-Ring, Grund, „Als Nächstes“, ±15 s, Überspringen, Verkleinern → `RestTimerBar` (Antippen = wieder groß).
    - Getränke: `FoodItem.suggestedDrinkMode` – Getränke mit Kalorien standardmäßig „Beides“ (Essen + Wasser), gespeichertes „Essen“ wird bei Getränken ignoriert.
      Open Food Facts erkennt Getränke zusätzlich über `product_quantity_unit`, `categories_tags` (ohne Pulver) und den Namen (`looksLikeDrink`);
      Mengen wie „6 x 0,5 l“. Früher gescannte Produkte werden im Hintergrund nachgeprüft; Mengen-Ansicht: „Das ist ein Getränk“.
    - Auswärts essen: `Support/EatingOut.swift` (getestet in `EatingOutTests`): ~75 Restaurant-Gerichte in 9 Küchen (Durchschnitt pro Portion,
      kcal passt zu Makros ±12 %), Portion Hälfte/Klein/Normal/Groß, Extras (Soße, Pommes, Brot, Nachtisch), Spanne ±20 % (fettig ±30 %, Getränke ±10 %),
      Handregeln. Angelegt als `FoodItem` mit Marke „Auswärts (geschätzt)“. Ansichten `EatingOutView`/`EatingOutDishView`; Einstieg: Essen hinzufügen ›
      „Auswärts gegessen“ und im Foto-Modus „Im Restaurant gegessen?“ (passende Gerichte zum Foto-Vorschlag).
    - Statistik: `Support/WorkoutStats.swift` (getestet in `WorkoutStatsTests`): `SessionLog` hat neu `duration` + `restTimes` (Abstände 15 s–10 min).
      `WorkoutStatsEngine.stats` vergleicht jede Übung mit dem letzten Training, das sie enthielt (1RM bzw. Wdh./Sekunden, ±1 % = gleich),
      Muskelverteilung (Sätze je Gruppe), Volumen je Übung, Ø Satzabstand, kg/min. `overview`: besser/schwächer je Training, Wochen, Wochentage, Highlights.
      Ansichten (`Features/Progress/WorkoutStatsViews.swift`): `SessionStatsSection` (in der Zusammenfassung nach dem Training und `SessionStatsView`
      aus den Trainingsdetails), `StatsOverviewView` (Fortschritt › „Trainings-Statistik“, Training › Verlauf › „Statistik“) mit Kreis-, Balken-
      und Liniendiagrammen.
