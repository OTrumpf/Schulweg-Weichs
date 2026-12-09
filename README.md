# MVV-Schulweg

Live-Seite für den täglichen Schulweg mit dem MVV: S-Bahn und Bus von Dachau Hauptbahnhof zur Realschule Weichs (und zurück). Die Seite zeigt immer die beste Verbindung samt Alternativen, Umstiege, Fußwege, Verspätungen und eine Karte.

**Aufrufen:** https://otrumpf.github.io/MVV-Schulweg/ (Safari auf iPhone/iPad, aber auch jeder andere Browser am Handy oder Computer). Über „Zum Home-Bildschirm“ lässt sich die Seite wie eine App ablegen (Symbol: `apple-touch-icon.png`).

## Funktionen

- **Richtung:** „Zur Schule“ und „Nach Hause“. Mo–Fr bis 10 Uhr wird automatisch „Zur Schule“ gewählt, danach „Nach Hause“ (am Wochenende „Zur Schule“ nur von 4 bis 10 Uhr).
- **Zeitpunkt:** „Jetzt“, „Schulbeginn“ oder „Schulende“ (Vorgaben 7:55 und 12:45, einstellbar).
- **Ansichten:** „Beste Verbindung“, „Zeitplan“ (Gantt-Darstellung) und „Alle Verbindungen“.
- **Echtzeit:** Abfahrts- und Ankunftszeiten mit Verspätung. Die tatsächliche Zeit steht in Rot, die Planzeit daneben. Ohne Echtzeitmeldung steht „Fahrplan“. Die Seite aktualisiert sich jede Minute, solange sie offen ist.
- **Umsteigeplan:** Bus- und Bahnlinien mit Richtungspfeilen, Fußwege mit Entfernung.
- **Karte:** OpenStreetMap mit Linienverlauf, Fußweg und Umsteigepunkten; die Daten-Boxen erscheinen beim Antippen, der eigene Standort (GPS) lässt sich einblenden.
- **Abfahrtsdatum:** Liegt eine Fahrt nicht heute, steht das Datum oben rechts an der Karte (z. B. „Di., 1. Dez.“).
- **Hell/Dunkel:** folgt der Systemeinstellung.

Berücksichtigt werden die S2 (Dachau – Vierkirchen-Esterhofen und Dachau – Markt Indersdorf) sowie die Anschlussbusse (u. a. 708/708V, 729, 772V, 785, 727V).

## Einstellungen (Zahnrad)

Die Einstellungen haben vier Tabs und werden nur auf dem jeweiligen Gerät im Browser gespeichert (localStorage, Schlüssel `schulweg-settings-dev`; beim ersten Start werden vorhandene Werte aus `schulweg-settings` übernommen). „Vorgaben“ setzt den jeweiligen Tab zurück.

- **Schulweg:** bis zu 3 Start- und 3 Ziel-Haltestellen, gesucht in der MVV-Fahrplanauskunft. „Zur Schule“ fährt vom Start zum Ziel, „Nach Hause“ zurück. Gibt es mehrere Punkte, wechselt man über das Auswahlfeld in der Überschrift.
- **Zeiten:** Schulbeginn und Schulende sowie die Vorlaufzeiten. Vorgabe „Zur Schule“: Verbindungen ab 110 min vor Schulbeginn (also ab 6:05); „Nach Hause“: ab 15 min vor Schulende (ab 12:30).
- **DB-Vergleich:** siehe unten.
- **QR-Code** (Symbol): zeigt den Link zur Seite als QR-Code, um sie schnell auf ein anderes Gerät zu übertragen.

## Datenquellen

- **MVG-Schnittstelle** `https://www.mvg.de/api/bgw-pt/v3` (Routen, Abfahrten, Haltestellensuche). Sie ist inoffiziell, erlaubt aber Browser-Anfragen (CORS) und ist nur für private Nutzung gedacht. Die MVV-EFA-Schnittstelle hat kein CORS und wird nicht verwendet.
- **Karte:** OpenStreetMap-Kacheln und Leaflet (cdnjs). Der QR-Code wird mit „qrcode-generator“ (MIT) direkt in der Seite erzeugt.
- **DB OpenBoards** (optional), siehe unten.

## DB-Vergleich einrichten (optional)

Der Vergleich gleicht die S-Bahn-Abschnitte mit der DB-Schnittstelle **OpenBoards** (DB InfraGO) ab. DB-Zeiten erscheinen nur, wenn sie von den MVV-Daten abweichen. OpenBoards liefert nur Bahnverkehr, Busse werden nicht verglichen. Die Haltestellen werden über ihre DHID (z. B. `de:09174:6800` für Dachau Bf) aus der MVG-Antwort abgefragt.

1. Im [DB API Marketplace](https://developers.deutschebahn.com/db-api-marketplace/apis/product/open-boards) anmelden, eine Anwendung anlegen und OpenBoards mit dem Plan **Free** abonnieren. Man erhält Client-ID und Client-Secret.
2. **Variante A:** Client-ID und Client-Secret in den Einstellungen unter „DB-Vergleich“ eintragen und „DB-Zeiten der S-Bahn abgleichen“ aktivieren. Die DB erlaubt Browser-Anfragen; die Schlüssel liegen dann nur im localStorage des Geräts.
3. **Variante B:** `db-proxy/worker.js` als Cloudflare Worker anlegen, `DB_CLIENT_ID`, `DB_API_KEY` (Client-Secret) und optional `ALLOW_ORIGIN=https://otrumpf.github.io` als Secrets setzen und die Worker-Adresse unter „Proxy-Adresse“ eintragen. Dann bleiben die Schlüssel ganz aus dem Browser.

## Lokal starten

Als `file://` geöffnet blockiert der MVG-Server die Abfrage. Auf dem Mac startet `Schulweg starten.command` (Doppelklick) einen lokalen Server mit Python und öffnet http://localhost:8765/index.html in Safari. Zum Beenden Ctrl+C oder das Terminal schließen.

## Dateien

| Datei | Zweck |
| --- | --- |
| `index.html` | die komplette Seite (HTML, CSS, JavaScript in einer Datei) |
| `index-dev.html` | identische Kopie, Entwicklungsvariante unter `…/MVV-Schulweg/index-dev.html`; Änderungen werden hier zuerst gemacht |
| `db-proxy/worker.js` | optionaler Cloudflare-Worker-Proxy für OpenBoards |
| `Schulweg starten.command` | lokaler Start auf dem Mac |
| `icon.svg`, `apple-touch-icon.png` | Symbole für Browser und Home-Bildschirm |

## Hosting

Die Seite wird über GitHub Pages aus dem Branch `main` ausgeliefert (Einstellungen → Pages). Änderungen laufen über Branch und Pull Request.
