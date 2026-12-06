# Gym Test – Test-App

Kleine Test-App, um zu prüfen, ob die kostenlose Installation (ohne Mac, ohne Apple Developer Program) alles kann, was der Gym Tracker braucht:

1. Zugriff auf Apple Health (Schritte, Puls, Kalorien, Trainings)
2. Eine Watch-App, die ein Krafttraining mit Live-Puls aufzeichnet
3. Übertragung des Trainings von der Watch aufs iPhone

## So kommt die App aufs iPhone (Windows-PC)

### Einmalig vorbereiten

1. **iTunes** für Windows installieren, und zwar die Version **direkt von apple.com**, nicht aus dem Microsoft Store. Sideloadly braucht die Treiber daraus.
2. **Sideloadly** von https://sideloadly.io herunterladen und installieren.
3. iPhone per Kabel an den PC anschließen, entsperren und „Diesem Computer vertrauen“ antippen.

### App installieren

1. Die neueste `GymTest.ipa` herunterladen: im GitHub-Repository rechts unter **Releases → Test-App**.
2. Sideloadly öffnen und die `GymTest.ipa` ins Fenster ziehen.
3. Oben dein iPhone auswählen und bei **Apple ID** deine normale Apple-ID eintragen.
4. Auf **Start** klicken und die Apple-ID-Passwortabfrage bestätigen (ggf. mit Zwei-Faktor-Code).
5. Auf dem iPhone: **Einstellungen → Allgemein → VPN & Geräteverwaltung →** deine Apple-ID → **Vertrauen**.
6. Beim ersten Mal ggf. **Einstellungen → Datenschutz & Sicherheit → Entwicklermodus** einschalten (iPhone startet neu).

### Watch-App

Nach der Installation auf der Watch die Watch-App öffnen und unter **Verfügbare Apps** bei „Gym Test“ auf **Installieren** tippen. Falls sie dort nicht auftaucht, notieren und Bescheid geben.

## Was testen

| Schritt | Erwartung |
|---|---|
| iPhone: „Health-Zugriff erlauben“ | Apple-Health-Dialog erscheint, alles erlauben → Status „erfolgreich ✅“ |
| iPhone: Abschnitt 2 | Schritte, Puls, Ruhepuls von heute werden angezeigt |
| iPhone: Abschnitt 4 | „Watch gekoppelt: Ja“, „Watch-App installiert: Ja“ |
| Watch: „Training starten“ | Puls erscheint nach einigen Sekunden, Zeit läuft |
| Watch: nach 1–2 min „Beenden“ | „Watch-Training gespeichert ✅“ |
| iPhone: nach unten ziehen | Training erscheint unter „Letzte Trainings“ und in Abschnitt 4 |

Wenn irgendwo eine Fehlermeldung kommt: Screenshot machen und schicken.

## Alle 7 Tage

Mit kostenloser Apple-ID läuft die App 7 Tage. Danach in Sideloadly einfach erneut auf **Start** klicken (gleiche IPA). Die Daten bleiben erhalten.
