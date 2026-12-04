# macOS-App „Schulweg Analyse“ – Design

Stand: 28.11.2026

## Ziel

Das Log des NodeMCU (ESP8266, Aufzeichnung an Schultagen 06:00–08:00 und 12:30–14:00) einlesen,
dauerhaft lokal sichern und die Pünktlichkeit der Verbindungen Dachau Bf ⇄ Weichs Realschule
inklusive der Umstiegszeiten auswerten. Zusätzlich den NodeMCU direkt aus der App programmieren.

## Datenfluss

```
NodeMCU  ──GET /log?since=…──▶  LogParser ──▶ HistoryStore (historie.json, entdoppelt)
Datei    ──Import──────────────▶     │
                                     ▼
                         TripBuilder (letzte Messung je Leg = Endwert)
                                     ▼
                         Trips + Transfers ──▶ Stats ──▶ SwiftUI/Charts, CSV
```

* **Abruf:** inkrementell mit `since` = letzte bekannte Messung − 1 h (Überlappung wird entdoppelt).
  „Alles neu abrufen“ holt das ganze Log. Vor „Log löschen“ wird immer erst alles gesichert.
* **Gerät finden:** Bonjour `_schulweg._tcp`, Auflösung zur IP über eine kurze TCP-Verbindung;
  manuell `schulweg.local` oder IP.
* **Entdoppeln:** Schlüssel `dir:cid#leg@ts`.

## Auswertungslogik

* **Endwert je Teilstück:** die zeitlich letzte Zeile je (Richtung, cid, leg). Die Firmware schreibt nur
  bei Änderungen plus eine Abschlusszeile, daher ist das der beste Wert. Fehlt in der letzten Zeile ein Wert,
  wird der letzte bekannte übernommen. Zusätzlich: Anzahl Messungen, erste/letzte Messung, max. Abfahrtsverspätung.
* **Umstiegspuffer:** `Abfahrt(Anschluss) − Ankunft(Zubringer) − Fußweg`, jeweils Soll und Ist.
  Ist < 0 min → verpasst, < 2 min → knapp (beides einstellbar). Ausfall eines Legs → unbekannt.
* **Verpasster Anschluss:** Die App sucht im Log die nächste nicht ausgefallene Fahrt vom Umstiegshalt zum
  selben Ziel am selben Tag, die nach Ankunft + Fußweg abfährt. Deren Ankunft ist die
  **effektive Ankunft**; daraus ergibt sich die **Verspätung aus Fahrgastsicht**. Das funktioniert, weil die
  Firmware mehrere Verbindungen im Zeitfenster mitschreibt.
* **Pünktlich:** Verspätung aus Fahrgastsicht ≤ 3 min (einstellbar). Ausfälle zählen separat.
* **Zu spät zur Schule (Hinfahrt):** Fahrten, die laut Plan bis 07:50 ankommen, tatsächlich aber später.
* **Verbindungsmuster:** geplante Abfahrtszeit + Linienfolge („07:12 S2 → 704“), fasst dieselbe Verbindung über Tage zusammen.
* **Zeitzone:** alle Tages- und Uhrzeitberechnungen in Europe/Berlin.

## Programmieren des NodeMCU

`Flasher` startet externe Werkzeuge per `Process` (App ist nicht sandboxed) und zeigt die Ausgabe live:
PlatformIO (`pio run -e nodemcuv2 -t upload --upload-port …`, WLAN-Daten als `PLATFORMIO_BUILD_FLAGS`,
shell-sicher gequotet), esptool (`write_flash 0x0`, 921600 → Fallback 115200) oder OTA per Multipart-POST an
`/update` mit Basic Auth. Das WLAN-Passwort wird nicht gespeichert.

## Technik

* Swift Package, macOS 14+, SwiftUI + Swift Charts, keine Fremdabhängigkeiten.
* `SchulwegCore` ohne UI und testbar; `SchulwegApp` ist die Oberfläche.
* `scripts/make-app.sh` baut ein .app-Bundle mit `NSLocalNetworkUsageDescription`, `NSBonjourServices`
  und `NSAllowsLocalNetworking` (nötig für HTTP ins lokale Netz), ad hoc signiert.
* CI: `.github/workflows/macos-app.yml` baut, testet und lädt die App als Artefakt hoch.

## Offene Punkte / Ideen

Siehe `analyse-ideen.md`.
