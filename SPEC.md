# Gym Tracker App – Projekt-Spezifikation für Claude Code


## Projektüberblick & Ziele

Wir bauen eine persönliche Fitness-App für iPhone und Apple Watch, die Trainingsplan, Ernährung und Fortschritt an einem Ort bündelt und Daten der Apple Watch automatisch über Apple Health (HealthKit) einliest. Die App ist nur für einen Nutzer gedacht (mich), kein Account-System, kein Server.

**Ziele der App**

- Einen festen Trainingsplan (Split, Übungen, Sätze, Wiederholungen) vorgeben und im Gym Satz für Satz abhaken.
- Ernährung tracken: Kalorien, Protein, Kohlenhydrate, Fett, Wasser – gegen ein Tagesziel.
- Fortschritt sichtbar machen: Gewichte pro Übung, Volumen, persönliche Rekorde, Körpergewicht, Körpermaße, Fotos.
- Apple-Watch-Daten (Herzfrequenz, Kalorien, Trainingsdauer, Schritte, Schlaf, Ruhepuls) automatisch übernehmen.
- Training direkt von der Watch aus führen, ohne das iPhone in der Hand.
- Motivation durch Streaks, Wochenziele, Meilensteine und einen Vorher-Nachher-Vergleich.

**Nicht im Umfang (Version 1)**

- Keine Social-Features, kein Login, keine Cloud-Synchronisation außer iCloud.
- Keine Barcode-Scanner-Lebensmitteldatenbank (kann in einer späteren Phase kommen).

## Technische Grundentscheidung

Die App wird nativ in Swift mit SwiftUI gebaut – als iOS-App mit einer eigenen watchOS-App. Nur so gibt es Zugriff auf HealthKit (Herzfrequenz, Kalorien usw.) und eine echte Apple-Watch-App; eine Web-App oder ein Browser-Tool kann diese Daten nicht lesen.

| Baustein | Technologie |
|---|---|
| UI iPhone + Watch | SwiftUI |
| Lokale Datenspeicherung | SwiftData (mit optionaler iCloud-Sync über CloudKit) |
| Gesundheitsdaten | HealthKit |
| Live-Training auf der Watch | HKWorkoutSession + HKLiveWorkoutBuilder |
| Sync iPhone ↔ Watch | WatchConnectivity (bzw. gemeinsamer SwiftData-Store über App Group / CloudKit) |
| Diagramme | Swift Charts |
| Widgets / Komplikationen | WidgetKit |
| Benachrichtigungen | UserNotifications (Trainings- und Wasser-Erinnerungen) |
| Mindestversion | iOS 17 / watchOS 10 (besser: aktuelle Versionen) |

**Einrichtung (übernimmt Claude Code)**

Claude Code richtet das Projekt selbst ein, baut es über das Terminal (xcodebuild), testet im Simulator und installiert die App per `xcrun devicectl` auf iPhone und Watch. Nur diese Schritte erledige ich einmalig selbst, weil Apple sie an meine Person bindet:

- Xcode aus dem App Store installieren (Claude Code kann prüfen, ob es da ist, und den Rest einrichten).
- Einmal in Xcode mit meiner Apple-ID anmelden (Einstellungen → Accounts), damit die App signiert werden kann.
- Auf iPhone und Watch den Entwicklermodus aktivieren und dem Mac vertrauen.
- Entscheiden: kostenlose Apple-ID (App muss ca. alle 7 Tage neu installiert werden, Claude Code kann das jeweils erledigen) oder Apple Developer Program (kostenpflichtig, kein Ablauf).

## Features nach Modulen

Die iPhone-App hat fünf Tabs: Heute, Training, Ernährung, Fortschritt, Profil.

### 1. Heute (Dashboard)

- Begrüßung mit heutigem Plan: welcher Trainingstag (z. B. „Push“) oder Ruhetag.
- Ringe/Balken für Kalorien, Protein und Wasser gegen das Tagesziel.
- Watch-Daten des Tages: Schritte, aktive Kalorien, Ruhepuls, Schlaf der letzten Nacht.
- Streak: Trainingstage in Folge bzw. erfüllte Wochenziele in Folge.
- Wochenübersicht: 7 Punkte, welche Trainings erledigt sind.
- Button „Training starten“.

### 2. Training

- **Trainingsplan-Editor:** Split anlegen (z. B. Push/Pull/Legs, Ober-/Unterkörper, Ganzkörper), Wochentage zuordnen, pro Tag Übungen mit Ziel-Sätzen, Ziel-Wiederholungen (z. B. 8–12) und Pausenzeit.
- **Übungsbibliothek:** ca. 80 vorinstallierte Übungen mit Name, Muskelgruppe, Equipment, kurzer Ausführungsbeschreibung; eigene Übungen hinzufügbar.
- **Live-Training:** Übung für Übung, Satz für Satz Gewicht + Wiederholungen eintragen und abhaken. Vorschlagswerte aus dem letzten Training werden vorausgefüllt.
- **Pausentimer** startet automatisch nach jedem Satz, mit Vibration/Ton.
- **Progressive Overload-Hinweis:** Wenn alle Sätze das obere Wiederholungsziel erreichen, schlägt die App beim nächsten Mal +2,5 kg (bzw. +1 kg bei Isolationsübungen) vor.
- Optional pro Satz: RPE (1–10), Notiz.
- Nach dem Training: Zusammenfassung mit Dauer, Volumen (Gewicht × Wdh.), neuen Rekorden, Ø- und Max-Herzfrequenz und Kalorien aus HealthKit.
- **Verlauf:** Liste aller vergangenen Trainings, antippbar mit allen Details.

### 3. Ernährung

- Tagesziele für Kalorien, Protein, Kohlenhydrate, Fett und Wasser (im Profil einstellbar, mit Rechner auf Basis von Gewicht, Größe, Alter, Aktivität und Ziel).
- Mahlzeiten loggen (Frühstück, Mittag, Abend, Snacks) mit Lebensmittel, Menge in g, Makros.
- Eigene Lebensmittel- und Rezeptdatenbank, „Favoriten“ und „Zuletzt verwendet“ für schnelles Eintragen.
- Wasser-Schnelltaste (+250 ml / +500 ml).
- Optional: Nährwerte nach Apple Health schreiben.

### 4. Fortschritt

- Diagramm pro Übung: bestes Gewicht, geschätztes 1RM, Volumen über Zeit.
- Persönliche Rekorde (PR) als Liste mit Datum.
- Körpergewicht (manuell oder aus Health/smarter Waage) mit 7-Tage-Durchschnittslinie.
- Körpermaße (Brust, Arm, Taille, Bein) mit Verlauf.
- Fortschrittsfotos mit Datum, Vorher-Nachher-Vergleich nebeneinander (Fotos bleiben lokal auf dem Gerät).
- Wochen- und Monatsstatistik: Anzahl Trainings, Gesamtvolumen, trainierte Muskelgruppen (Heatmap), Ø-Kalorien, Ø-Protein.
- Meilensteine/Abzeichen: z. B. erstes Training, 10/50/100 Trainings, 4 Wochen Streak, neuer PR.

### 5. Profil & Einstellungen

- Körperdaten, Ziel (Muskelaufbau / Fettabbau / Rekomposition), Einheiten (kg).
- HealthKit-Berechtigungen verwalten.
- Erinnerungen (Trainingstage, Wasser).
- Datenexport als CSV/JSON und Backup.

### 6. Körperkarte (Kern-Feature)

Eine anatomische Körperfigur (Vorder- und Rückseite, umschaltbar oder nebeneinander) zeigt jederzeit, welche Muskeln gerade, diese Woche und insgesamt trainiert wurden. Sie ist das visuelle Herz der App und taucht in Training, Dashboard, Fortschritt und auf der Watch auf.

**Muskelregionen (ca. 17, jeweils eigene antippbare Fläche)**

Brust, vordere Schulter, seitliche Schulter, hintere Schulter, Bizeps, Trizeps, Unterarme, Bauch, seitliche Bauchmuskeln, Trapez/oberer Rücken, Latissimus, unterer Rücken, Gesäß, Quadrizeps, Beinbeuger, Adduktoren, Waden.

Jede Übung ist Muskeln zugeordnet: primär (zählt 1 Satz) und sekundär (zählt 0,5 Sätze). Beispiel Bankdrücken: primär Brust, sekundär vordere Schulter und Trizeps.

**Vier Ansichten**

| Ansicht | Was sie zeigt | Wo |
|---|---|---|
| Live | Die Muskeln der aktuellen Übung leuchten in der Akzentfarbe und pulsieren sanft; primär kräftig, sekundär halbtransparent. Mit jedem erledigten Satz füllt sich die Region etwas mehr. | Live-Training (iPhone + Watch) |
| Heute / Session | Alle Muskeln, die in diesem Training belastet wurden, als Abschlussbild der Zusammenfassung. Teilbar als Bild. | Trainingszusammenfassung |
| Woche (Heatmap) | Sätze pro Muskel in den letzten 7 Tagen, Farbskala von grau (0) über kühl (1–5) bis voll leuchtend (10+). Hinweis auf vernachlässigte Muskeln (z. B. „Beinbeuger diese Woche erst 2 Sätze“). | Dashboard, Fortschritt |
| Gesamt (Overall-Map) | Lebenslange Entwicklung jedes Muskels: jede Region hat ein eigenes Level (1–50) nach kumulierten Sätzen und Volumen. Neue Regionen werden beim ersten Training „freigeschaltet“. Ziel: irgendwann ein komplett ausgebauter Körper. | Fortschritt, Profil |

**Zusätzlich**

- Erholungsstatus pro Muskel: frisch (grün), in Erholung (gelb, < 48 h), gerade belastet (rot, < 24 h). Hilft bei der Wahl des nächsten Trainings.
- Balance-Anzeige: Drücken vs. Ziehen, Ober- vs. Unterkörper, Vorder- vs. Rückseite.
- Muskel antippen → Detailseite mit Level, Sätzen dieser Woche, Verlauf, Top-Übungen und persönlichen Rekorden für diesen Muskel.
- Zeitraffer-Animation: wie sich die Overall-Map seit dem ersten Training aufgebaut hat (Wochen als Slider oder abspielbar).
- Die Körperfigur ist eine eigene, stilisierte Grafik (kein kopiertes Bild aus anderen Apps), umgesetzt als SwiftUI-Shapes mit einem Pfad pro Region, damit Farben und Animationen einzeln steuerbar sind.

## Datenmodell (SwiftData)

Alle Daten liegen lokal in SwiftData und werden zwischen iPhone und Watch synchronisiert. Vorschlag für die Modelle:

| Modell | Wichtige Felder |
|---|---|
| UserProfile | Name, Geburtsdatum, Größe (cm), Geschlecht, Ziel, Aktivitätslevel, Kalorien-/Makroziele, Wasserziel (ml) |
| Exercise | Name, Muskelgruppe (primär/sekundär), Equipment, Beschreibung, istEigene |
| WorkoutPlan | Name (z. B. „PPL“), aktiv (Bool), Liste von PlanDays |
| PlanDay | Name („Push“), Wochentage, Reihenfolge, Liste von PlannedExercises |
| PlannedExercise | Exercise, Ziel-Sätze, Wdh.-Bereich (min/max), Pausenzeit (s), Reihenfolge |
| WorkoutSession | Datum, Start/Ende, PlanDay, Notiz, HealthKit-Workout-UUID, Ø/Max-HF, kcal |
| SetEntry | WorkoutSession, Exercise, Satznummer, Gewicht (kg), Wdh., RPE, erledigt, istPR |
| FoodItem | Name, kcal/100 g, Protein/KH/Fett pro 100 g, Favorit |
| MealEntry | Datum, Mahlzeit-Typ, FoodItem, Menge (g) |
| WaterEntry | Datum/Uhrzeit, Menge (ml) |
| BodyMeasurement | Datum, Gewicht, Brust, Arm, Taille, Bein (cm) |
| ProgressPhoto | Datum, Bilddatei (lokal), Pose (vorne/seitlich/hinten) |
| Achievement | Typ, Datum erreicht |

**Zusätzliche Modelle für Körperkarte und Motivation**

| Modell | Wichtige Felder |
|---|---|
| MuscleRegion | Schlüssel (z. B. chest), Name, Seite (vorne/hinten), Level, kumulierte Sätze, kumuliertes Volumen, freigeschaltet am |
| ExerciseMuscle | Exercise, MuscleRegion, Rolle (primär = 1,0 / sekundär = 0,5) |
| Streak | Typ (Woche, Plan, Protein, Wasser), aktuelle Länge, Rekord, Joker übrig |
| XPEvent | Datum, Quelle (Satz, Training, PR, Ziel, Schlaf), Punkte |
| Achievement | Schlüssel, Kategorie, Stufe (Bronze–Platin), Fortschritt, erreicht am |
| WeeklyRecap | Woche, berechnete Kennzahlen, gesehen (Bool) |

Geschätztes 1RM nach Epley-Formel: Gewicht × (1 + Wdh. / 30).

## HealthKit-Integration

Die App liest die Watch-Daten aus Apple Health und schreibt eigene Trainings dorthin zurück, damit Aktivitätsringe und Fitness-App korrekt bleiben. Berechtigungen werden beim ersten Start mit klarer Erklärung abgefragt.

| Datentyp | Lesen | Schreiben | Verwendung |
|---|---|---|---|
| Herzfrequenz | ja | (durch Workout) | Live-HF beim Training, Ø/Max pro Session |
| Aktive Energie (kcal) | ja | ja | Kalorien pro Training und pro Tag |
| Ruheenergie | ja | – | Gesamtumsatz für Ernährungsziel |
| Workouts (Krafttraining) | ja | ja | Training wird als „Traditionelles Krafttraining“ gespeichert |
| Schritte | ja | – | Dashboard |
| Ruhepuls | ja | – | Erholungs-Indikator |
| Herzfrequenzvariabilität (HRV) | ja | – | Erholungs-Indikator |
| Schlafanalyse | ja | – | Schlafdauer letzte Nacht |
| Körpergewicht | ja | ja | Gewichtsverlauf |
| Körperfettanteil | ja | – | Falls smarte Waage vorhanden |
| Ernährung (kcal, Protein, KH, Fett, Wasser) | – | ja (optional) | Ernährungslog in Health spiegeln |

**Anforderungen an die Umsetzung**

- HealthKit-Capability für iOS- und Watch-Target aktivieren, Texte für NSHealthShareUsageDescription und NSHealthUpdateUsageDescription auf Deutsch.
- Ein zentraler HealthKitManager (Service-Klasse) mit async/await-Abfragen.
- Training auf der Watch über HKWorkoutSession, damit HF im Sekundentakt kommt und die Watch-Sensoren aktiv bleiben.
- Wird ein Training nur auf dem iPhone geloggt, werden HF/kcal nachträglich aus dem passenden Zeitraum gelesen.
- Wenn eine Berechtigung fehlt, funktioniert die App trotzdem; die betroffene Karte zeigt einen Hinweis.

## Apple-Watch-App

Auf der Watch läuft das Training komplett, das iPhone kann im Spind bleiben. Alles, was auf der Watch geloggt wird, erscheint danach automatisch in der iPhone-App.

**Design auf der Watch**

- Gleiche Farbwelt wie auf dem iPhone, schwarzer Grund, Akzentgrün.
- Kompakte Live-Körperkarte (Vorder- oder Rückseite je nach Übung) mit leuchtenden Zielmuskeln.
- Satz erledigt: kräftige Haptik + kurze Füll-Animation; neuer PR: Gold-Animation direkt am Handgelenk.
- Streak und Level in der Komplikation sichtbar.

**Funktionen**

- Startbildschirm: heutiger Trainingstag + großer „Start“-Button; an Ruhetagen Auswahl eines beliebigen Plan-Tags.
- Live-Ansicht während des Trainings (horizontal wischbar):
  - Seite 1: aktuelle Übung, Satz X von Y, Gewicht und Wdh. (vorausgefüllt, per Digital Crown änderbar), Button „Satz erledigt“.
  - Seite 2: Live-Herzfrequenz mit Zonenfarbe, Kalorien, verstrichene Zeit.
  - Seite 3: Pause / Beenden / Übung überspringen.

- Pausentimer nach jedem Satz mit Countdown und haptischem Signal am Ende.
- Am Ende: Zusammenfassung (Dauer, kcal, Ø-HF, Anzahl Sätze, neue PRs) und Speichern in HealthKit.
- Wasser-Schnelleintrag (+250 ml).
- Komplikation fürs Zifferblatt: nächster Trainingstag bzw. Streak; zweite Komplikation für Protein-Fortschritt des Tages.
- Große Buttons und Schrift, nutzbar mit verschwitzten Fingern; Always-On-Darstellung im Training unterstützt.

**Sync**

- Trainingsplan und letzte Gewichte werden vom iPhone auf die Watch übertragen, damit die Watch auch ohne iPhone in der Nähe funktioniert.
- Fertige Trainings gehen von der Watch zurück aufs iPhone (WatchConnectivity, mit Warteschlange falls keine Verbindung).

## Design (gleichwertig mit der Funktion)

Das Design hat die gleiche Priorität wie die Funktion: Jede Ansicht muss auf einen Blick helfen und gleichzeitig Lust aufs nächste Training machen. Qualitätsmaßstab ist eine Premium-App aus dem App Store (Niveau Apple Fitness, Strava, Duolingo bei Motivation), nicht ein Formular mit Zahlen.

### Designprinzipien

1. **Fortschritt immer sichtbar.** Jeder Bildschirm zeigt, wie weit ich bin: Ringe, Balken, Levels, die Körperkarte.
2. **Belohnung sofort.** Jede Aktion (Satz abgehakt, Wasser getrunken, Training beendet) bekommt eine kleine Animation und Haptik.
3. **Gym-tauglich.** Ein Satz ist mit höchstens zwei Taps geloggt, Tippflächen mindestens 56 pt hoch, lesbar aus Armeslänge.
4. **Eine Sache pro Moment.** Im Training nur die aktuelle Übung groß, alles andere tritt zurück.
5. **Ruhig statt bunt.** Dunkler Grund, eine Akzentfarbe, Farbe nur dort, wo sie etwas bedeutet.

### Visuelle Identität

| Element | Vorgabe (Startvorschlag, darf verfeinert werden) |
|---|---|
| Hintergrund | Tiefes Schwarz/Anthrazit (ca. #0B0B0F), Karten leicht heller (ca. #16161D) |
| Akzentfarbe | Elektrisches Grün (ca. #3DFF8F) für Aktion, Fortschritt, aktive Muskeln |
| Zweitakzent | Warmes Orange (ca. #FF8A3D) für Streaks und Feuer-Symbol |
| Rekord / PR | Gold-Verlauf für PRs und Abzeichen |
| Makros | Protein blau, Kohlenhydrate gelb, Fett pink – überall identisch |
| Erholung | Grün / Gelb / Rot (frisch, in Erholung, belastet) |
| Typografie | SF Pro Rounded für Zahlen (groß, fett, monospaced Ziffern), SF Pro für Text |
| Formen | Karten mit 20–24 pt Eckenradius, feine Glas-/Material-Effekte, dezente Glow-Effekte nur auf aktiven Elementen |
| Icons | SF Symbols, einheitlich in Strichstärke |
| Modus | Dark Mode Standard, Light Mode sauber unterstützt |

### Bewegung & Haptik

- Satz abhaken: Checkmark-Animation, kurzer Haptik-Tick, Muskelregion auf der Körperkarte füllt sich.
- Neuer PR: Gold-Glow, Konfetti, kräftige Haptik, Text „Neuer Rekord!“ mit altem vs. neuem Wert.
- Ringe und Balken laufen beim Öffnen animiert auf ihren Wert.
- Zahlen zählen hoch (z. B. Volumen nach dem Training).
- Streak-Flamme flackert leicht und wächst mit der Streak-Länge.
- Übergänge mit matchedGeometryEffect (z. B. Übungskarte → Detailansicht).
- Optional: kurze Sounds, abschaltbar. Alle Animationen respektieren „Bewegung reduzieren“.

### Schlüsselbildschirme im Detail

**Onboarding (erster Start)**

- 4–5 animierte Seiten: Ziel wählen, Körperdaten, Trainingstage, Health-Freigabe mit Erklärung, Plan wird „gebaut“ (Ladeanimation).
- Abschluss: leere Körperkarte mit dem Satz „Lass uns das hier zum Leuchten bringen.“

**Heute (Dashboard)**

- Oben: Begrüßung mit Tageszeit, Streak-Flamme mit Zahl, Level-Badge.
- Hero-Karte: heutiges Training (Name, Dauer, Mini-Körperkarte der Zielmuskeln) mit großem Start-Button; am Ruhetag stattdessen Erholungsstatus und Tipp.
- Ringe: Kalorien, Protein, Wasser – im Stil der Aktivitätsringe.
- Health-Karte: Schlaf, Ruhepuls, HRV, Schritte, daraus ein „Bereitschafts-Score“ (0–100) mit Farbe.
- Wochenleiste mit 7 Tagen und erledigten Trainings.
- Rotierende Motivationskarte: nächstes Abzeichen, das fast erreicht ist („Noch 2 Trainings bis ‘Eiserner Monat’“).

**Live-Training**

- Oben die Live-Körperkarte, darunter die aktuelle Übung riesig mit Satz-Kacheln.
- Satz-Kachel: Gewicht und Wdh. vorausgefüllt, „letztes Mal“ klein daneben, Tap = erledigt.
- Pausentimer als großer Kreis, der sich leert; zusätzlich als Live Activity auf Sperrbildschirm und Dynamic Island.
- Live-Herzfrequenz der Watch als kleiner pulsierender Wert in der Ecke.
- Fortschrittsbalken für das ganze Training oben.

**Trainingszusammenfassung**

- Vollbild-Feier: Dauer, Volumen, kcal, Ø-HF als hochzählende Zahlen.
- Session-Körperkarte, neue PRs als Gold-Karten, gewonnene XP und Level-Fortschritt.
- HF-Verlauf als Diagramm mit Zonen.
- „Teilen“ erzeugt ein schönes Story-Bild (Körperkarte + Kennzahlen).

**Fortschritt**

- Oben die Overall-Körperkarte mit Umschalter Woche / Gesamt.
- Darunter Karten: Kraftentwicklung der Hauptübungen, Körpergewicht mit Trendlinie, Vorher-Nachher-Fotos mit Schieberegler.
- „Seit du angefangen hast“-Karte: z. B. Bankdrücken +15 kg, Ruhepuls −4 bpm, 62 Trainings.

**Abzeichen-Galerie**

- Raster mit allen Abzeichen; erreichte farbig und glänzend, offene als Silhouette mit Fortschrittsbalken.
- Antippen öffnet 3D-artige, drehbare Medaille mit Datum.

**Leere Zustände**

- Kein leerer Bildschirm ohne Hinweis: immer eine Illustration und ein konkreter nächster Schritt.

### Widgets & System

- Home-Screen-Widgets: Streak + nächstes Training (klein), Wochen-Körperkarte (mittel), Ringe des Tages (klein).
- Sperrbildschirm-Widget: Streak.
- Live Activity / Dynamic Island: Pausentimer und aktuelle Übung.

### Qualitätssicherung Design

- Claude Code baut zuerst ein Design-System (Farben, Schriften, Abstände, Karten, Buttons, Ringe, Körperkarte) und eine interne „Showcase“-Ansicht mit allen Komponenten.
- Nach jeder Phase macht Claude Code Simulator-Screenshots aller neuen Bildschirme, prüft sie selbst kritisch und zeigt sie mir.
- Lesbarkeit in Dark und Light Mode, auf kleinem und großem iPhone und mit großer Schrift prüfen.
- Sprache komplett Deutsch, Zahlen mit Komma (62,5 kg); App-Name und App-Icon schlägt Claude Code in 3 Varianten vor.

## Motivation & Gamification

Die App soll süchtig nach Fortschritt machen, aber nie bestrafen: Ruhetage sind Teil des Plans und brechen keine Streak.

### Streaks

- **Wochen-Streak (Haupt-Streak):** Wochen in Folge, in denen mein Trainingsziel (z. B. 4 Trainings) erfüllt wurde.
- **Plan-Streak:** geplante Trainingstage in Folge erledigt; Ruhetage zählen nicht dagegen.
- **Nebenstreaks:** Proteinziel erreicht, Wasserziel erreicht.
- **Streak-Schutz:** 1 „Joker“ pro Monat, z. B. bei Krankheit.
- Erinnerung am Abend, wenn die Streak in Gefahr ist (abschaltbar).

### XP & Level

- XP für erledigte Sätze, beendete Trainings, neue PRs, erreichte Ernährungs- und Wasserziele, gute Schlafnacht.
- Gesamt-Level mit Titeln (z. B. Rookie → Stammgast → Athlet → Biest → Legende).
- Zusätzlich Muskel-Level pro Region auf der Körperkarte.

### Abzeichen (mit Stufen Bronze / Silber / Gold / Platin)

| Kategorie | Beispiele |
|---|---|
| Konstanz | Erstes Training, 10 / 50 / 100 / 250 Trainings, 4 / 12 / 26 / 52 Wochen Streak |
| Kraft | Erster PR, 100 kg bewegt in einem Satz, Körpergewicht auf der Bank, 1 / 10 / 100 Tonnen Gesamtvolumen |
| Körperkarte | Alle Regionen freigeschaltet, jede Region Level 10, ausgeglichene Woche (alle Muskeln ≥ 6 Sätze) |
| Ernährung | 7 / 30 Tage Proteinziel in Folge, 30 Tage Wasserziel |
| Health (Watch) | 7 Nächte ≥ 7 h Schlaf, 10.000 Schritte an 30 Tagen, Ruhepuls seit Start gesunken, 60 Min. in Herzfrequenzzone 3+ in einer Woche |
| Besondere | Frühaufsteher (Training vor 7 Uhr), Wochenend-Krieger, Comeback nach Pause, Jahrestag |

### Wiederkehrende Highlights

- **Wochenrückblick (Sonntag):** Story-Ansicht im Stil eines Jahresrückblicks: Trainings, Volumen, PRs, Körperkarte der Woche, Schlaf und Ruhepuls im Vergleich zur Vorwoche.
- **Monatsrückblick:** größere Version mit Vorher-Nachher-Vergleich und Overall-Map-Zeitraffer.
- **Wochen-Challenges:** 1–2 automatisch gewählte Aufgaben, z. B. „Beinbeuger auf 8 Sätze bringen“ (aus der Heatmap abgeleitet).
- **Erkenntnisse aus Health-Daten:** z. B. „Nach Nächten mit ≥ 7 h Schlaf ist dein Volumen im Schnitt höher“ (nur wenn genug Daten vorliegen).

## Startinhalte: Trainingsplan & Ernährung

Die App wird mit einem fertigen Standardplan ausgeliefert, der in der App jederzeit änderbar ist. Vorschlag für ca. 4 Monate Trainingserfahrung: Ober-/Unterkörper-Split, 4 Tage pro Woche.

**Meine Angaben (bitte ausfüllen, bevor es an Claude Code geht)**

| Angabe | Wert |
|---|---|
| Alter |  |
| Größe (cm) |  |
| Aktuelles Gewicht (kg) |  |
| Ziel (Muskelaufbau / Fettabbau / Rekomposition) |  |
| Trainingstage pro Woche |  |
| Bevorzugte Wochentage |  |
| Verfügbares Equipment (Studio komplett?) |  |
| Einschränkungen / Verletzungen |  |

**Standardplan Ober-/Unterkörper (Mo, Di, Do, Fr)**

| Tag | Übung | Sätze × Wdh. | Pause |
|---|---|---|---|
| Oberkörper A | Bankdrücken | 3 × 6–8 | 2–3 min |
| Oberkörper A | Rudern am Kabel | 3 × 8–10 | 2 min |
| Oberkörper A | Schulterdrücken Kurzhantel | 3 × 8–10 | 2 min |
| Oberkörper A | Latzug | 3 × 8–12 | 2 min |
| Oberkörper A | Seitheben | 3 × 12–15 | 1 min |
| Oberkörper A | Trizeps am Kabel | 2 × 10–12 | 1 min |
| Unterkörper A | Kniebeuge | 3 × 6–8 | 2–3 min |
| Unterkörper A | Rumänisches Kreuzheben | 3 × 8–10 | 2 min |
| Unterkörper A | Beinpresse | 3 × 10–12 | 2 min |
| Unterkörper A | Beinbeuger | 3 × 10–12 | 1,5 min |
| Unterkörper A | Wadenheben | 3 × 12–15 | 1 min |
| Oberkörper B | Schrägbankdrücken Kurzhantel | 3 × 8–10 | 2 min |
| Oberkörper B | Klimmzüge (ggf. unterstützt) | 3 × 6–10 | 2 min |
| Oberkörper B | Kurzhantelrudern einarmig | 3 × 8–10 | 1,5 min |
| Oberkörper B | Butterfly / Kabelzug | 3 × 10–12 | 1,5 min |
| Oberkörper B | Bizepscurls | 3 × 10–12 | 1 min |
| Oberkörper B | Face Pulls | 2 × 12–15 | 1 min |
| Unterkörper B | Kreuzheben | 3 × 5 | 3 min |
| Unterkörper B | Bulgarian Split Squat | 3 × 8–10 | 1,5 min |
| Unterkörper B | Beinstrecker | 3 × 10–12 | 1,5 min |
| Unterkörper B | Hip Thrust | 3 × 8–12 | 2 min |
| Unterkörper B | Plank / Bauchmaschine | 3 × 30–45 s | 1 min |

Progression: Erreichst du in allen Sätzen das obere Ende der Wiederholungen, kommt beim nächsten Mal etwas Gewicht drauf (siehe Progressive-Overload-Hinweis). Alle 6–8 Wochen eine leichtere Woche (Deload) einplanen.

**Ernährungsziele (Berechnung in der App)**

- Grundumsatz nach Mifflin-St Jeor, multipliziert mit Aktivitätsfaktor = Erhaltungskalorien; alternativ aus HealthKit (aktive + Ruheenergie, Ø der letzten 14 Tage).
- Muskelaufbau: Erhaltung + ca. 250–300 kcal. Fettabbau: Erhaltung − ca. 300–500 kcal. Rekomposition: etwa Erhaltung.
- Protein: ca. 1,6–2,0 g pro kg Körpergewicht. Fett: ca. 0,8–1 g/kg. Rest als Kohlenhydrate.
- Wasser: Startwert ca. 35 ml pro kg Körpergewicht, an Trainingstagen etwas mehr.
- Alle Werte sind Startpunkte; die App zeigt nach 2–3 Wochen anhand des Gewichtstrends, ob nachjustiert werden sollte.

## Umsetzung in Phasen

Claude Code baut die App in acht Phasen. Nach jeder Phase baut und testet Claude Code selbst (Simulator + Gerät), zeigt mir Screenshots und wartet auf mein OK.

1. **Einrichtung & Grundgerüst:** Xcode-Projekt mit iOS-, watchOS- und Widget-Target, App Group, HealthKit-Capability, SwiftData-Modelle, Tab-Navigation, Build- und Installationsskript.
  - Fertig, wenn: App startet auf iPhone und Watch.

2. **Design-System:** Farben, Typografie, Abstände, Karten, Buttons, Ringe, Animationen, Haptik-Helfer, Showcase-Ansicht.
  - Fertig, wenn: Showcase sieht in Dark und Light Mode hochwertig aus und ich habe die Richtung freigegeben.

3. **Körperkarte:** eigene Vorder-/Rückseiten-Grafik mit 17 Regionen, Muskel-Zuordnung aller Übungen, Live-, Session-, Wochen- und Gesamtansicht, Detailseite pro Muskel.
  - Fertig, wenn: alle vier Ansichten mit Beispieldaten animiert laufen.

4. **Training auf dem iPhone:** Übungsbibliothek, Plan-Editor, Live-Training mit Körperkarte, Pausentimer + Live Activity, Zusammenfassung, Verlauf, Standardplan.
  - Fertig, wenn: ein komplettes Training geloggt, gefeiert und im Verlauf angezeigt wird.

5. **HealthKit:** Berechtigungen, HealthKitManager, Dashboard-Daten, Bereitschafts-Score, Trainings mit HF/kcal anreichern und als Workout speichern.
  - Fertig, wenn: echte Watch-Daten im Dashboard und in der Zusammenfassung erscheinen.

6. **Apple-Watch-App:** Workout-Session, Live-Ansicht mit Mini-Körperkarte, Digital-Crown-Eingabe, Pausentimer, Sync, Komplikationen.
  - Fertig, wenn: ein Training komplett auf der Watch läuft und danach auf dem iPhone auftaucht.

7. **Ernährung:** Zielrechner, Mahlzeiten-Log, Wasser, Favoriten, Ringe, optional Schreiben nach Health.
  - Fertig, wenn: ein Tag mit Mahlzeiten und Wasser vollständig gegen das Ziel angezeigt wird.

8. **Motivation & Fortschritt:** Streaks mit Joker, XP und Level, Abzeichen-Galerie, Wochen-/Monatsrückblick, Challenges, Fortschrittsdiagramme, Fotos, Widgets, Erinnerungen, Export.
  - Fertig, wenn: ein neuer PR, ein Level-Up und ein Abzeichen sichtbar gefeiert werden.


**Qualitätsregeln für Claude Code**

- MVVM-Struktur, eine Datei pro View/ViewModel, sprechende Namen.
- Unit-Tests für Berechnungen (1RM, Volumen, Kalorienziele, Progressionslogik, Streaks).
- SwiftUI-Previews mit Beispieldaten für jede Ansicht.
- Keine externen Abhängigkeiten ohne Rückfrage.
- Eine README mit Schritt-für-Schritt-Anleitung zum Bauen und Installieren auf iPhone und Watch.

## Start-Prompt für Claude Code

Dieses Dokument als Markdown exportieren, als `SPEC.md` in einen leeren Projektordner auf dem Mac legen und Claude Code dort mit folgendem Text starten:

```
Lies SPEC.md vollständig. Das ist die Spezifikation für meine persönliche Gym-Tracker-App (iOS + watchOS, SwiftUI, SwiftData, HealthKit).

Wichtig: Design hat die gleiche Priorität wie Funktion. Die App soll hochwertig und motivierend wirken (Premium-App-Niveau). Die Körperkarte und das Motivationssystem (Streaks, XP, Abzeichen, Rückblicke) sind Kern-Features.

1. Fasse kurz zusammen, was du verstanden hast, und stelle mir alle offenen Fragen auf einmal.
2. Prüfe meine Umgebung (Xcode, Simulatoren, angeschlossene Geräte, Signierung) und sag mir genau, was ich ggf. einmal selbst tun muss.
3. Lege eine CLAUDE.md mit Architektur, Konventionen, Design-Regeln und Phasenplan an.
4. Arbeite Phase für Phase gemäß SPEC.md. Baue und installiere selbst (xcodebuild, Simulator, xcrun devicectl). Nach jeder Phase: Screenshots der neuen Bildschirme, kritische Selbstprüfung des Designs, kurze Zusammenfassung, dann auf mein OK warten.

Alle Texte in der App auf Deutsch. Keine externen Pakete ohne Rückfrage.
```

