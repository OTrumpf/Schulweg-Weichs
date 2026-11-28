# Schulweg Analyse (macOS-App)

Liest das Verspätungs-Log des NodeMCU (ESP8266) und wertet die Pünktlichkeit des Schulwegs
Dachau Bahnhof ⇄ Weichs, Realschule aus – inklusive Umstiegszeiten und verpasster Anschlüsse.
Zusätzlich kann die App den NodeMCU programmieren (USB oder WLAN).

## Starten

Voraussetzung: macOS 14 (Sonoma) oder neuer und Xcode bzw. die Command Line Tools (`xcode-select --install`).

```bash
cd macos-app
swift run                    # startet die App direkt
./scripts/make-app.sh        # baut "build/Schulweg Analyse.app" zum Doppelklicken
open "build/Schulweg Analyse.app"
```

Alternativ `Package.swift` in Xcode öffnen und ⌘R drücken. Jeder Push baut die App zusätzlich per
GitHub Actions; das fertige App-Bundle liegt dort als Artefakt „Schulweg-Analyse-App“.

Zum Ausprobieren ohne Gerät: **Importieren** → `Beispieldaten/beispiel-log.jsonl` (fiktive Daten,
erzeugt mit `scripts/beispieldaten.py`).

## Funktionen

| Bereich | Inhalt |
|---|---|
| Übersicht | Pünktlichkeitsquote, Ø/Median/90 %-Verspätung, Ausfälle, verpasste und knappe Anschlüsse, „zu spät zur Schule“, Verteilung, Verlauf je Schultag, problematischste Verbindungen |
| Verbindungen | Statistik je wiederkehrender Verbindung (z.B. „07:12 S2 → 704“) mit Tagesverlauf und Umstiegen |
| Umstiege | Je Umstiegspunkt: Soll-/Ist-Puffer nach Fußweg, Minimum, Quote knapp/verpasst, Zubringer-Verspätung vs. Puffer, Liste aller Problemfälle |
| Trends | Wochentag, Abfahrtszeit (10/15/30 min), Kalenderwoche, Heatmap Wochentag × Uhrzeit |
| Linien | Abfahrts-/Ankunftsverspätung je Linie und Einstiegshalt |
| Ausfälle | Quote, nach Wochentag, Liste |
| Alle Fahrten | Tabelle mit Filter „nur Probleme“ und Detailansicht aller Teilstücke und Messungen |
| Gerät & Daten | Bonjour-Suche (`_schulweg._tcp`), Abruf per IP/`schulweg.local`, Gerätestatus, Log löschen, **NodeMCU programmieren**, lokale Historie, Geräte-Ereignisse |

Export (Menü/Toolbar): Verbindungen, Umstiege und Teilstücke als CSV (Semikolon, UTF-8), Rohdaten als JSON Lines.
Einstellungen (⌘,): Pünktlichkeitsgrenze, Schulbeginn-Grenze, Schwellen für knappe/verpasste Umstiege.

Die Historie liegt unter `~/Library/Application Support/SchulwegAnalyse/historie.json`. Neue Abrufe werden
dazugemischt (ohne Duplikate), das Log auf dem Gerät kann also jederzeit gelöscht werden.

## NodeMCU programmieren

Button in der Toolbar oder unter „Gerät & Daten“. Drei Wege:

1. **Bauen + USB (PlatformIO):** baut `firmware/` (Umgebung `nodemcuv2`) und lädt per USB hoch.
   WLAN-Name/-Passwort und OTA-Zugang werden als Build-Flags übergeben (`WIFI_SSID`, `WIFI_PASS`,
   `OTA_USER`, `OTA_PASS`); leer lassen, wenn `secrets.h` gepflegt ist. Benötigt `brew install platformio`.
2. **Fertige .bin per USB:** schreibt `firmware.bin` mit esptool an 0x0. Benötigt `brew install esptool`
   (oder eine PlatformIO-Installation, deren esptool mitbenutzt wird).
3. **Per WLAN (OTA):** POST an `http://schulweg.local/update` (Standard-Zugang admin/schulweg), optional vorher neu bauen.

Für USB braucht der NodeMCU ggf. den CH340-/CP210x-Treiber; der Port erscheint als `/dev/cu.usbserial-…`
oder `/dev/cu.wchusbserial…`.

## Aufbau

```
Sources/SchulwegCore   Parser, Auswertung, CSV, Historie, HTTP/OTA – ohne UI, mit Tests
Sources/SchulwegApp    SwiftUI-Oberfläche (Swift Charts), Bonjour, Flasher
Tests/                 XCTest
```

Das Log-Format ist in `../docs/log-format.md` beschrieben. Abweichende Feldnamen lassen sich in
`LogParser.aliases` ergänzen. Mehr zu Design und Kennzahlen: `../docs/macos-app-design.md`,
`../docs/analyse-ideen.md`.
