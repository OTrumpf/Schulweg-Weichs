# Schulweg-Logger (NodeMCU ESP8266)

Der NodeMCU läuft dauerhaft am Netzteil, fragt an Schultagen die MVG-Verbindungssuche ab und speichert die tatsächlichen Verspätungen der Fahrten Dachau Bahnhof ↔ Weichs, Realschule im Flash. Die macOS-App liest das Log über WLAN aus. Format und API: [log-format.md](log-format.md).

## Einrichtung

1. `firmware/schulweg-logger/secrets.example.h` nach `secrets.h` kopieren und WLAN-Name und Passwort eintragen. `secrets.h` ist in `.gitignore`.
2. Bauen und flashen, eine der beiden Varianten:
   - **PlatformIO:** im Ordner `firmware/` `pio run -t upload`, danach `pio device monitor`.
   - **Arduino-IDE:** `firmware/schulweg-logger/schulweg-logger.ino` öffnen, Board „NodeMCU 1.0 (ESP-12E Module)“, Flash Size „4MB (FS:2MB OTA:~1019KB)“, Bibliothek **ArduinoJson 7** installieren, hochladen.
3. Im seriellen Monitor (115200 Baud) erscheinen IP-Adresse und „Zeit per NTP gestellt“. Danach im Browser `http://schulweg.local` öffnen.
4. `http://schulweg.local/test?dir=hin` zeigt sofort eine Live-Abfrage. Kommen dort Verbindungen, läuft alles.

Spätere Updates gehen ohne USB über `http://schulweg.local/update` (Benutzer `admin`, Passwort `schulweg`, änderbar in `secrets.h`). Die `.bin` liegt nach `pio run` unter `firmware/.pio/build/nodemcuv2/firmware.bin`. Das Log bleibt dabei erhalten.

## Wie die Aufzeichnung funktioniert

- **Schultag:** Montag bis Freitag, kein bayerischer Feiertag (Neujahr, Hl. Drei Könige, Karfreitag, Ostermontag, 1. Mai, Christi Himmelfahrt, Pfingstmontag, Fronleichnam, Mariä Himmelfahrt, 3. Oktober, Allerheiligen, Weihnachten), nicht Buß- und Bettag, nicht in den Ferien. Feiertage berechnet die Firmware selbst, die Ferien stehen in einer Liste.
- **Fenster:** 06:00–08:00 Richtung Schule, 12:30–14:00 Richtung Dachau, nach der geplanten Abfahrt des ersten Fahrzeugs. Die Abfragen laufen bis 60 Minuten nach Fensterende weiter, damit auch die letzte Fahrt bis zur Ankunft beobachtet wird.
- **Abfrage:** alle 3 Minuten `www.mvg.de/api/bgw-pt/v3/routes` (dieselbe Quelle wie die Schulweg-Seite `index.html`), Suchbeginn 30 Minuten in der Vergangenheit. So bleibt eine Fahrt nach der Abfahrt noch im Blick und die Ankunftsverspätung wird erfasst.
- **Verfolgung:** Jede Verbindung wird über ihre `cid` (Linie@Planabfahrt je Fahrzeug) wiedererkannt. Die Firmware hält bis zu 10 Verbindungen im RAM und schreibt eine Abschlusszeile je Fahrzeug-Leg, sobald die Verbindung 5 Minuten nach der Ist-Ankunft ist oder 12 Minuten nicht mehr gemeldet wurde. Echtzeitwerte, die in einer späteren Abfrage fehlen, werden nicht mit „Fahrplan“ überschrieben.
- **Zeit:** NTP mit Zeitzone Europe/Berlin inklusive Sommerzeit. Vor dem ersten NTP-Abgleich wird nichts aufgezeichnet.

Alle Werte (Haltestellen, Fenster, Intervall, Nachlauf) stehen in `firmware/schulweg-logger/config.h`.

## Ferienliste pflegen

Die Startliste (Bayern bis Sommer 2028, Stand 11/2026) steht in `config.h`. Zur Laufzeit gilt `/ferien.txt` im Flash. Ändern ohne neu zu flashen:

```sh
curl http://schulweg.local/ferien                      # ansehen
curl --data-binary @ferien.txt http://schulweg.local/ferien   # ersetzen
```

Eine Zeile je Zeitraum, beide Tage inklusive, `#` für Kommentare. Einzelne freie Tage (z. B. beweglicher Ferientag der Schule) als ein Datum:

```
2027-02-08 2027-02-12 Fasching
2027-05-07 beweglicher Ferientag
```

**Bitte die Liste einmal mit dem Schulkalender der Realschule Weichs abgleichen**, denn bewegliche Ferientage kennt nur die Schule.

## Speicher

- LittleFS mit 2 MB auf dem 4-MB-Flash des NodeMCU. Das Log darf 80 % davon nutzen, danach werden die ältesten 32-KB-Blöcke gelöscht (Ringpuffer).
- Eine Zeile hat rund 330 Bytes. Bei etwa 5 Verbindungen mit durchschnittlich 1,5 Fahrzeugen je Fenster sind das etwa 5 KB pro Schultag, also knapp 1 MB pro Schuljahr. Der Speicher reicht damit für gut anderthalb Schuljahre, auch ohne Auslesen.
- Mit `LOG_CHANGES true` kommen Zwischenstände dazu, das kostet etwa das Drei- bis Fünffache.
- Der ESP8266 hat kein echtes EEPROM. Die Arduino-„EEPROM“-Bibliothek nutzt auch nur 4 KB Flash, deshalb LittleFS.

## Tests

Die plattformunabhängige Logik (ISO-Zeiten, Feiertage/Ferien, Auswertung der MVG-Antwort, Verfolgung und Logzeilen) hat PC-Tests:

```sh
cd firmware && pio pkg install    # holt ArduinoJson nach .pio/libdeps
cd test && make
```

## Bekannte Grenzen und Ideen

- Die MVG-Schnittstelle ist inoffiziell. Ändert sie ihr Format, meldet `/status` `last_err` und im Log steht ein `err`-Ereignis.
- TLS-Zertifikate werden nicht geprüft (`setInsecure`), es werden nur öffentliche Fahrplandaten gelesen.
- Gibt es länger kein WLAN, fehlen die Daten dieser Zeit, die App sieht das an fehlenden Tagen bzw. `err`-Zeilen.
- Idee: zusätzlich die Abfahrtstafel (`/departures`) loggen, um Ausfälle auch bei Verbindungen zu sehen, die die Suche nicht mehr anbietet.
- Idee: Status-LED oder kleines Display mit der nächsten Abfahrt und Verspätung.
