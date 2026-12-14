#!/usr/bin/env bash
# Macht Screenshots aller Hauptbildschirme im Simulator (mit Demo-Daten).
# Aufruf: screenshots.sh <Pfad zur .app> <Simulator-UDID> <Ausgabeordner> <Präfix>
set -euo pipefail

APP="$1"
UDID="$2"
OUT="$3"
PREFIX="$4"
BUNDLE_ID="de.gymtracker.app"

mkdir -p "$OUT"
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b
xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3 || true
xcrun simctl install "$UDID" "$APP"

# ONLY="01-heute 05-fortschritt" → nur diese Bilder (spart Zeit auf dem zweiten Gerät).
shot() {
  local name="$1"; shift
  if [ -n "${ONLY:-}" ] && [[ " $ONLY " != *" $name "* ]]; then return 0; fi
  xcrun simctl launch --terminate-running-process "$UDID" "$BUNDLE_ID" \
    -demoData -AppleLanguages "(de)" -AppleLocale de_DE "$@" >/dev/null
  sleep "${WAIT:-14}"
  xcrun simctl io "$UDID" screenshot "$OUT/${PREFIX}-${name}.png" >/dev/null
  echo "Screenshot: ${PREFIX}-${name}.png"
}

# Aufwärmen: Der erste Start im frischen Simulator ist sehr langsam (Shader, Caches).
xcrun simctl launch --terminate-running-process "$UDID" "$BUNDLE_ID" -demoData -initialTab fortschritt >/dev/null || true
sleep 25

shot 01-heute           -initialTab heute -appearance dark
shot 02-heute-unten     -initialTab heute -appearance dark -scrollToBottom YES
shot 03-training        -initialTab training -appearance dark
shot 04-ernaehrung      -initialTab ernaehrung -appearance dark
shot 05-fortschritt     -initialTab fortschritt -appearance dark
shot 06-profil          -initialTab profil -appearance dark
shot 07-showcase        -initialTab showcase -appearance dark
shot 08-heute-hell      -initialTab heute -appearance light
shot 09-showcase-hell   -initialTab showcase -appearance light
shot 10-fortschritt-unten -initialTab fortschritt -appearance dark -scrollToBottom YES
shot 11-schnell         -initialTab schnell -appearance dark
shot 12-training-hell   -initialTab training -appearance light
shot 13-essen           -initialTab essen -appearance dark
shot 14-profil-unten    -initialTab profil -appearance dark -scrollToBottom YES
WAIT=16 shot 15-live            -initialTab live -appearance dark
WAIT=16 shot 16-einrichtung     -initialTab einrichtung -appearance dark
WAIT=16 shot 17-koerper         -initialTab koerper -appearance dark
WAIT=16 shot 18-abzeichen       -initialTab abzeichen -appearance dark
WAIT=16 shot 19-galerie         -initialTab galerie -appearance dark
WAIT=16 shot 20-rueckblick      -initialTab rueckblick -appearance dark
WAIT=16 shot 21-uebung         -initialTab uebung -appearance dark
WAIT=16 shot 22-rekorde        -initialTab rekorde -appearance dark
WAIT=18 shot 23-muskel         -initialTab muskel -appearance dark
WAIT=16 shot 24-ernaehrungsverlauf -initialTab ernaehrungsverlauf -appearance dark
WAIT=16 shot 25-verlauf        -initialTab verlauf -appearance dark
WAIT=16 shot 26-check          -initialTab check -appearance dark
WAIT=18 shot 27-koerperverlauf  -initialTab koerperverlauf -appearance dark
WAIT=18 shot 28-foto           -initialTab foto -appearance dark
WAIT=18 shot 29-koerperverlauf-unten -initialTab koerperverlauf -appearance dark -scrollToBottom YES
WAIT=16 shot 30-health        -initialTab health -appearance dark
WAIT=16 shot 31-health-unten  -initialTab health -appearance dark -scrollToBottom YES
WAIT=16 shot 32-bewertung      -initialTab bewertung -appearance dark
WAIT=16 shot 33-bewertung-unten -initialTab bewertung -appearance dark -scrollToBottom YES
WAIT=14 shot 34-creatin        -initialTab creatin -appearance dark
WAIT=16 shot 35-plaene         -initialTab plaene -appearance dark
WAIT=14 shot 36-ablauf         -initialTab ablauf -appearance dark
WAIT=18 shot 37-aufwaermen      -initialTab aufwaermen -appearance dark
WAIT=16 shot 38-deload          -initialTab deload -appearance dark
WAIT=14 shot 39-ernaehrung-unten -initialTab ernaehrung -appearance dark -scrollToBottom YES
WAIT=18 shot 40-pause           -initialTab pause -appearance dark
WAIT=16 shot 41-auswaerts       -initialTab auswaerts -appearance dark
WAIT=20 shot 42-abschluss       -initialTab abschluss -appearance dark
WAIT=16 shot 43-statistik       -initialTab statistik -appearance dark
WAIT=16 shot 44-statistik-unten -initialTab statistik -appearance dark -scrollToBottom YES

xcrun simctl shutdown "$UDID" || true
