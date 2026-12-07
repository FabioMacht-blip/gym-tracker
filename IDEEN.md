# Ideen für v1.2 (Zweig `ideen/v1.2`, noch nicht in der App)

Fertig programmiert und getestet, aber **nicht** in `main`. Erst nach deinem Go wird der Zweig übernommen
und eine neue App-Datei gebaut.

## 1. „Rückgängig“ direkt nach dem Eintragen ✅ Code fertig

**Problem aus dem Test:** Mehrfaches Tippen auf „+250 ml“ ergab 26,8 l Wasser.

- Nach jedem Wasser- oder Essens-Eintrag erscheint über der Tab-Leiste kurz ein Hinweis mit **„Rückgängig“**
  (6 Sekunden, nach unten wischen schließt ihn).
- Schnell hintereinander getippte Wasser-Einträge werden zusammengefasst („+750 ml Wasser · 3×“).
  Ein Tipp auf „Rückgängig“ nimmt alle zusammen zurück.
- **Plausibilitäts-Warnung:** ab 6 l Wasser am Tag („Schon 6,5 l heute – vertippt?“) oder ab 2.000 kcal in einem
  Eintrag („Menge richtig?“). Der Hinweis wird dann gelb und bleibt länger stehen.
- Dateien: `Support/UndoCenter.swift` (neu), eingebunden in `RootView`, „Heute“, „Ernährung“, „+“-Blatt und
  die Mengen-Ansicht.

## 2. Stillstand erkennen – Coach-Hinweise ✅ Code fertig

**Warum wichtig:** Die App misst viel, sagt aber nicht, wenn eine Übung feststeckt. Genau dann geben viele auf.

- `PlateauDetector` prüft jede Übung: **3 Trainings ohne neuen Bestwert** gilt als Stillstand.
  Liegen die letzten 3 Trainings mehr als 7 % unter dem Bestwert, gilt die Leistung als **sinkend**.
  Geprüft wird nur, wenn die Übung mindestens 5-mal und zuletzt innerhalb von 3 Wochen trainiert wurde.
- Konkrete Tipps je nach Fall:
  - **Stillstand mit Gewicht:** anderer Wiederholungsbereich, kleinere Steigerung, Deload-Woche.
  - **Stillstand mit Körpergewicht:** kürzere Pausen, schwerere Variante, langsamer ablassen.
  - **Leistung sinkt:** Erholung prüfen (Schlaf, Kalorien), leichtere Woche einlegen.
- **Wo das zu sehen ist:**
  - Fortschritt › neue Karte „Coach-Hinweise“.
  - Übungsseite: Hinweis-Karte mit den nummerierten Tipps.
  - „Dein Check“ › Training: neue Bewertung „Kraft-Fortschritt“.
- Dateien: `Support/PlateauDetector.swift`, `Features/Progress/PlateauViews.swift`, Tests in `PlateauDetectorTests`.

## 3. Gesundheitswerte automatisch per Kurzbefehl – nur Idee, noch kein Code

**Warum:** Blutdruck, Ruhepuls, Gewicht, Schritte und Schlaf stehen schon in Apple Health (z. B. von der Watch
oder einer Waage). Direkt lesen darf die App das mit der kostenlosen Apple-ID nicht (kein HealthKit).

**Plan:**
- Die App bekommt eine Aktion für die Kurzbefehle-App („Gesundheitswerte an Gym Tracker senden“, App Intent,
  braucht kein Entitlement).
- Ein fertiger Kurzbefehl liest die Werte aus Health und übergibt sie, z. B. jeden Morgen per Automation.
- „Dein Check“ und die Karte „Heute“ füllen sich dann von selbst.

**Aufwand:** mittel. Das muss auf deinem iPhone getestet werden (Kurzbefehle laufen nicht im Simulator).
Ich würde es als eigenen Schritt nach v1.2 machen.
