<p align="center">
  <img src="apple-touch-icon.png" alt="App-Symbol von MVV-Schulweg" width="120">
</p>

<h1 align="center">MVV-Schulweg</h1>

<p align="center">
  Live-Abfahrten, Umstiege und Verspätungen für den täglichen Weg im MVV-Gebiet.<br>
  Als Web-App für iPhone, iPad und jeden anderen Browser.
</p>

<p align="center">
  <img src="docs/screenshots/beste-verbindung.png" alt="Beste Verbindung mit Umstiegsplan und Karte" width="300">
</p>

MVV-Schulweg zeigt dir, wie du von einer Haltestelle zur nächsten kommst: S-Bahn, Bus und Fußwege, mit Umstiegen, Verspätungen und einer Karte. Die Seite wählt automatisch die beste Verbindung aus und zeigt alle Alternativen daneben. Du siehst sofort, ob ein Anschluss passt oder gefährdet ist.

Ursprünglich entstand die Seite für den Schulweg von Dachau Hauptbahnhof zur Realschule Weichs. Start und Ziel sind aber frei wählbar: Du kannst jede Haltestelle im MVV-Gebiet eintragen, auch mehrere (siehe [Einstellungen](#einstellungen)). Die beiden Haltestellen aus der Ursprungsidee sind lediglich die Vorgabe.

**Aufrufen:** https://otrumpf.github.io/MVV-Schulweg/

Die Seite läuft in Safari auf iPhone und iPad, aber auch in jedem anderen Browser am Handy oder Computer. Eine Installation ist nicht nötig. Über „Zum Home-Bildschirm“ in Safari legst du die Seite wie eine App ab und erhältst das Symbol oben.

## So benutzt du die Seite

### 1. Richtung und Zeitpunkt wählen

Oben legst du fest, wohin es geht und wann du losfahren oder ankommen möchtest:

- **Zur Schule** fährt vom Start zum Ziel, **Nach Hause** in die Gegenrichtung. Die Beschriftung hängt von der [Art des Wegs](#einstellungen) ab (Schulweg, Arbeitsweg oder Pendeln). Die Seite wählt die Richtung beim Öffnen selbst: Mo–Fr bis 10 Uhr „Zur Schule“, danach „Nach Hause“. Am Wochenende gilt „Zur Schule“ nur von 4 bis 10 Uhr.
- **Jetzt** zeigt die nächsten Verbindungen ab sofort, dazu Fahrten, die gerade unterwegs sind. Die angezeigte beste Verbindung bleibt nach der Abfahrt bis zur Ankunft stehen („unterwegs, Ankunft in … min“); mit **Später** wechselst du zur nächsten Fahrt. **Schulbeginn** und **Schulende** zeigen die Verbindungen für den nächsten Schultag (Vorgaben 7:55 und 12:45 Uhr, einstellbar).

Mit **Aktualisieren** lädst du die Daten sofort neu. Sonst aktualisiert sich die Seite jede Minute, solange sie offen ist.

### 2. Die beste Verbindung ansehen

Der Tab **Beste Verbindung** zeigt die empfohlene Fahrt: Abfahrt und Ankunft, Dauer, Umstiege und den Hinweis „Anschluss passt“ oder „Anschluss gefährdet“. Darunter folgt der Umsteigeplan mit Linien, Gleisen und Fußwegen sowie eine Karte mit dem Linienverlauf. Mit **Früher** und **Später** blätterst du zu anderen Fahrten.

Gibt es an einem Umstieg weitere Anschlüsse, steht unter der geplanten Verbindung ein Auswahlfeld. Wählst du dort eine andere Fahrt, passen sich alle folgenden Abschnitte, Zeiten und die Karte an.

Verspätungen erkennst du an der Farbe: Die tatsächliche Zeit steht in Rot, die Planzeit daneben. Ohne Echtzeitmeldung steht „Fahrplan“.

Der farbige senkrechte Balken neben den Abfahrtszeiten zeigt den Fortschritt: Bist du gerade unterwegs, wandert ein Punkt auf dem Balken mit und markiert, wie viel der Fahrzeit schon verstrichen ist. Der zurückgelegte Teil wird blasser dargestellt.

Ein Tipp auf die Umstiegszeit klappt eine Karte des Umstiegs auf. Fußwege sind überall mit einem Fußgänger-Symbol und ihrer Dauer markiert.

### 3. Alle Verbindungen vergleichen

Der Tab **Alle Verbindungen** listet jede passende Fahrt mit Umstiegen und Verspätungen. Die empfohlene Fahrt ist grün umrandet. Jede Teilstrecke wird zusätzlich einzeln abgefragt. So stehen auch Fahrten in der Liste und im Zeitplan, die die MVG-Verbindungssuche weglässt, weil eine spätere genauso früh ankommt. Ausgefallene S-Bahnen und Busse stehen als „Fällt aus“ mit durchgestrichener Zeit an ihrer Stelle in der Liste. Ist der [DB-Vergleich](#db-vergleich-einrichten-optional) eingerichtet, zählen auch S-Bahn-Ausfälle, die nur die DB meldet: Die Verbindung gilt als Ausfall und wird nicht mehr empfohlen.

<p align="center">
  <img src="docs/screenshots/alle-verbindungen.png" alt="Liste aller Verbindungen" width="300">
</p>

Der Tab **Zeitplan** stellt dieselben Fahrten als Zeitstrahl dar. So erkennst du auf einen Blick, wie lange Fahrten und Wartezeiten dauern und wo Verspätungen (rote Striche) einen Anschluss gefährden. Auf dem Handy wischst du seitlich, um den Zeitstrahl zu verschieben.

<p align="center">
  <img src="docs/screenshots/zeitplan.png" alt="Zeitplan als Zeitstrahl" width="620">
</p>

> Die Screenshots zeigen Beispieldaten und wurden zu Dokumentationszwecken erstellt. Die Live-Seite zeigt immer die aktuellen Daten.

## Funktionen

- **Beste Verbindung mit Alternativen:** Die Seite wählt die passende Fahrt automatisch aus und zeigt die übrigen daneben.
- **Echtzeit:** Abfahrts- und Ankunftszeiten mit Verspätung. Ohne Echtzeitmeldung steht „Fahrplan“.
- **Anschlusswahl:** weitere und spätere Anschlüsse je Umstieg als Auswahlfeld.
- **Ausfälle:** entfallene Fahrten aus den Abfahrtstafeln der Einstiegshalte.
- **Umstiegsprüfung:** Die Seite warnt, wenn ein Anschluss knapp ist oder verpasst würde.
- **Umsteigeplan:** Umstiegszeit mit Fußweg und Puffer, aufklappbare Karte des Umstiegs; Bus- und Bahnlinien mit Richtungspfeilen und Gleisen, Fußwege mit Entfernung.
- **Fortschrittsanzeige:** Ein mitlaufender Punkt auf dem Linienbalken zeigt, wie weit die aktuelle Fahrt schon ist.
- **Abgefahren/angekommen (S-Bahn):** Mit eingerichtetem DB-Vergleich steht bei S-Bahnen „abgefahren“ bzw. „angekommen“ mit der tatsächlichen Zeit, sobald die DB das meldet. Der Fortschrittspunkt nutzt dann diese Zeiten statt der Prognose.
- **Schulweg, Arbeitsweg oder Pendeln:** Die Art des Wegs bestimmt die Beschriftung der Buttons („Zur Schule“/„Nach Hause“, „Zur Arbeit“/„Nach Hause“ oder „Hin“/„Zurück“).
- **Karte:** OpenStreetMap mit Linienverlauf, Fußweg und Umstiegspunkten. Die Daten erscheinen beim Antippen, der eigene Standort (GPS) lässt sich einblenden.
- **Wetter (nur beste Verbindung):** An jeder Einstiegsstation steht das Wetter zur Abfahrtszeit, am Ziel zur Ankunftszeit, z. B. „🌧️ 3° · 70 %“ (Symbol, Temperatur, Regenwahrscheinlichkeit ab 20 %). Am Rechner zeigt der Mauszeiger darüber die Details (Niederschlag in mm).
- **Abfahrtsdatum:** Liegt eine Fahrt nicht heute, steht das Datum oben rechts an der Karte (z. B. „Di., 1. Dez.“).
- **Mehrere Start- und Zielpunkte:** bis zu drei je Seite, Wechsel per Auswahlfeld in der Überschrift.
- **Hell/Dunkel:** folgt der Systemeinstellung.

## Einstellungen

Das Zahnrad oben rechts öffnet die Einstellungen. Sie werden nur auf dem jeweiligen Gerät im Browser gespeichert. „Vorgaben“ setzt den geöffneten Tab zurück.

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/einstellungen-schulweg.png" alt="Einstellungen: Schulweg" width="230"></td>
    <td align="center"><img src="docs/screenshots/einstellungen-zeiten.png" alt="Einstellungen: Zeiten" width="230"></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/einstellungen-db.png" alt="Einstellungen: DB-Vergleich" width="230"></td>
    <td align="center"><img src="docs/screenshots/einstellungen-qr.png" alt="Einstellungen: QR-Code" width="230"></td>
  </tr>
</table>

- **Schulweg** (bzw. **Arbeitsweg** oder **Pendeln**): Zuerst wählst du die Art des Wegs. Sie erscheint als Name dieses Tabs und im Browser-Titel und bestimmt die Beschriftungen: „Zur Schule“/„Nach Hause“ mit Schulbeginn und Schulende, „Zur Arbeit“/„Nach Hause“ mit Arbeitsbeginn und Arbeitsende, oder „Hin“/„Zurück“ mit Beginn und Ende. Darunter legst du Start und Ziel fest, jeweils bis zu drei Haltestellen. Gib den Namen ein und wähle die Haltestelle aus der Vorschlagsliste. Es werden nur Haltestellen der MVV-Fahrplanauskunft angeboten. Gibt es mehrere Punkte, wechselst du über das Auswahlfeld in der Überschrift.
- **Zeiten:** Schulbeginn und Schulende (bzw. Arbeitsbeginn/-ende, Beginn/Ende) sowie die Vorlaufzeiten. Vorgabe „Zur Schule“: Verbindungen ab 110 Minuten vor Schulbeginn (also ab 6:05 Uhr). „Nach Hause“: ab 15 Minuten vor Schulende (ab 12:30 Uhr).
- **DB-Vergleich:** gleicht S-Bahn-Zeiten mit der Deutschen Bahn ab, siehe [DB-Vergleich einrichten](#db-vergleich-einrichten-optional).
- **QR-Code** (Symbol rechts): zeigt den Link zur Seite als QR-Code, damit du sie schnell auf ein anderes Gerät überträgst.
- **Info** (Symbol „i“ ganz rechts): Hinweise zu Datenquellen, Aktualisierung und Gewähr sowie der Seitenstand.

## Datenquellen

- **MVG-Schnittstelle** `https://www.mvg.de/api/bgw-pt/v3` für Verbindungen, Abfahrten und die Haltestellensuche. Sie ist inoffiziell, erlaubt aber Browser-Anfragen (CORS) und ist nur für die private Nutzung gedacht. Die MVV-EFA-Schnittstelle erlaubt keine Browser-Anfragen und wird deshalb nicht verwendet.
- **Karte:** OpenStreetMap-Kacheln und Leaflet (cdnjs). Der QR-Code wird mit „qrcode-generator“ (MIT) direkt in der Seite erzeugt.
- **Wetter:** [Open-Meteo](https://open-meteo.com) (ohne Schlüssel, CORS offen, frei für nicht-kommerzielle Nutzung), Vorhersage im 15-Minuten-Raster für die Koordinaten der Stationen. Die Werte werden 30 Minuten zwischengespeichert.
- **DB OpenBoards** (optional), siehe unten.

Verspätungen sind Prognosen der Verkehrsunternehmen. Alle Angaben ohne Gewähr, im Zweifel gilt die Auskunft auf [mvv-muenchen.de](https://www.mvv-muenchen.de/).

## DB-Vergleich einrichten (optional)

Der Vergleich gleicht die S-Bahn-Abschnitte mit der DB-Schnittstelle **OpenBoards** (DB InfraGO) ab. DB-Zeiten erscheinen nur, wenn sie von den MVV-Daten abweichen. Meldet die DB eine Abfahrt oder Ankunft als tatsächlich erfolgt (`timeType` = `REAL`), zeigt die Seite „abgefahren“ bzw. „angekommen“ mit der Ist-Zeit; die MVG-Schnittstelle kennt diese Information nicht. OpenBoards liefert nur Bahnverkehr, Busse werden nicht verglichen. Die Haltestellen werden über ihre DHID (z. B. `de:09174:6800` für Dachau Bf) aus der MVG-Antwort abgefragt.

1. Im [DB API Marketplace](https://developers.deutschebahn.com/db-api-marketplace/apis/product/open-boards) anmelden, eine Anwendung anlegen und OpenBoards mit dem Plan **Free** abonnieren. Du erhältst eine Client-ID und ein Client-Secret.
2. **Variante A (einfach):** Client-ID und Client-Secret in den Einstellungen unter „DB-Vergleich“ eintragen und „DB-Zeiten der S-Bahn abgleichen“ aktivieren. Die DB erlaubt Browser-Anfragen. Die Schlüssel liegen dann nur im Browser des Geräts.
3. **Variante B (mit Proxy, nicht getestet):** `db-proxy/worker.js` als Cloudflare Worker anlegen, `DB_CLIENT_ID`, `DB_API_KEY` (Client-Secret) und optional `ALLOW_ORIGIN=https://otrumpf.github.io` als Secrets setzen und die Worker-Adresse unter „Proxy-Adresse“ eintragen. Dann bleiben die Schlüssel ganz aus dem Browser. Diese Variante wurde bisher nicht getestet.

## Lokal starten

Als `file://` geöffnet blockiert der MVG-Server die Abfrage. Auf dem Mac startet `Schulweg starten.command` (Doppelklick) einen lokalen Server mit Python und öffnet http://localhost:8765/index.html in Safari. Zum Beenden Ctrl+C drücken oder das Terminal schließen.

## Dateien

| Datei | Zweck |
| --- | --- |
| `index.html` | die komplette Seite (HTML, CSS und JavaScript in einer Datei) |
| `db-proxy/worker.js` | optionaler Cloudflare-Worker-Proxy für OpenBoards (nicht getestet) |
| `Schulweg starten.command` | lokaler Start auf dem Mac |
| `icon.svg`, `apple-touch-icon.png` | Symbole für Browser und Home-Bildschirm |
| `docs/screenshots/` | Bilder für diese Anleitung |

## Hosting

Die Seite wird über GitHub Pages aus dem Branch `main` ausgeliefert (Einstellungen → Pages). Änderungen laufen über Branch und Pull Request.
