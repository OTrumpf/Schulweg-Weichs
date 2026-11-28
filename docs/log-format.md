# Logformat und HTTP-API des Schulweg-Loggers (v1)

Verbindliche Schnittstelle zwischen der Firmware (`firmware/`) und der macOS-App.
Änderungen nur hier und mit neuer Versionsnummer `v`.

## Grundsätze

- **JSON Lines**, UTF-8, eine Zeile = ein JSON-Objekt, Zeilenende `\n`.
- Alle Zeitpunkte sind **Unix-Sekunden (UTC)**. Ortszeit (Europe/Berlin) rechnet die App.
- Verspätungen sind **ganze Minuten**. Ist-Zeit = Plan + Verspätung × 60.
- `null` bei einer Verspätung heißt: keine Echtzeitdaten, nur Fahrplan.
- Die Datei wird nur angehängt, älteste Zeile zuerst. Ist der Speicher voll, löscht die Firmware die ältesten Blöcke (je 32 KB).
- Unbekannte Felder ignorieren, damit spätere Erweiterungen nicht stören.

## Zeilenarten

### 1. Fahrt-Zeile (ein Fahrzeug-Abschnitt einer Verbindung)

Pro Verbindung gibt es eine Zeile je Fahrzeug-Leg (S-Bahn, Bus …). Fußwege sind keine eigenen Zeilen, sondern stecken in `walk` des folgenden Legs.

```json
{"v":1,"ts":1796104000,"dir":"hin","cid":"S2@1796104320|701@1796105280","leg":1,"legs":2,"line":"701","type":"REGIONAL_BUS","dest":"Weichs","from":"Röhrmoos, Bahnhof","to":"Weichs, Realschule","dp":1796105280,"dd":null,"ap":1796106600,"ad":null,"rt":0,"cx":0,"walk":3,"pl":"A","fin":1}
```

| Feld | Typ | Bedeutung |
|---|---|---|
| `v` | int | Formatversion, aktuell `1` |
| `ts` | int | Zeitpunkt der Messung (letzte Abfrage, in der die Verbindung gesehen wurde) |
| `dir` | string | `"hin"` = Dachau Bahnhof → Weichs, Realschule; `"rueck"` = umgekehrt |
| `cid` | string | Verbindungs-ID: `Linie@geplanteAbfahrt` aller Fahrzeug-Legs, mit `\|` verbunden. Stabil über alle Abfragen, eindeutig zusammen mit `dir` |
| `leg` | int | Index des Fahrzeug-Legs, ab 0 |
| `legs` | int | Anzahl Fahrzeug-Legs der Verbindung (1 = direkt, 2 = ein Umstieg …) |
| `line` | string | Linie, z. B. `"S2"`, `"701"` |
| `type` | string | Verkehrsmittel laut MVG: `SBAHN`, `BUS`, `REGIONAL_BUS`, `BAHN`, `UBAHN`, `TRAM` … |
| `dest` | string | Fahrtziel der Linie (kann gekürzt sein) |
| `from` | string | Einstiegshaltestelle |
| `to` | string | Ausstiegshaltestelle |
| `dp` | int | geplante Abfahrt an `from` |
| `dd` | int/null | Abfahrtsverspätung in Minuten |
| `ap` | int | geplante Ankunft an `to` |
| `ad` | int/null | Ankunftsverspätung in Minuten |
| `rt` | 0/1 | 1 = Echtzeitdaten lagen vor |
| `cx` | 0/1 | 1 = dieser Abschnitt fällt aus |
| `walk` | int | Fußweg in Minuten vor diesem Leg (beim Umstieg: vom vorigen Ausstieg hierher) |
| `pl` | string | Gleis/Steig der Abfahrt, `""` wenn unbekannt |
| `fin` | 1 | nur vorhanden bei der **Abschlusszeile**: Verbindung angekommen oder nicht mehr gemeldet |

Namen sind auf 31 Bytes (`from`, `to`), 23 Bytes (`dest`) und 9 Bytes (`line`) gekürzt.

**Auswertung:** Pro (`dir`, `cid`, `leg`) zählt die **letzte** Zeile als Endstand. Standardmäßig schreibt die Firmware ohnehin nur die Abschlusszeile (`fin:1`). Mit `LOG_CHANGES true` in `config.h` kommen vorher Zwischenstände dazu, immer wenn sich `dd`, `ad`, `cx`, `rt` oder `pl` ändern.

**Umstiegszeit** zwischen Leg *i* und *i+1* derselben Verbindung:

- geplant: `dp[i+1] − ap[i]` (Sekunden), davon Fußweg `walk[i+1]` Minuten
- tatsächlich: `(dp[i+1] + dd[i+1]·60) − (ap[i] + ad[i]·60)`
- Puffer = tatsächliche Umstiegszeit − Fußweg. Unter 0 heißt: Anschluss verpasst (wenn kein Ausfall vorliegt).

Welche Verbindungen geloggt werden: an Schultagen alle, deren **erstes Fahrzeug planmäßig** zwischen 06:00 und 08:00 (hin) bzw. 12:30 und 14:00 (rück) abfährt, inklusive beider Grenzen.

### 2. Ereignis-Zeile

Zeilen mit `ev` statt `cid` sind Betriebsereignisse. Für die Pünktlichkeit ignorieren, gerne als Hinweis anzeigen (z. B. Lücken durch Stromausfall).

```json
{"v":1,"ts":1796100000,"ev":"boot","msg":"Power On"}
{"v":1,"ts":1796101000,"ev":"err","msg":"HTTP -1"}
{"v":1,"ts":1796101180,"ev":"ok"}
{"v":1,"ts":1796102000,"ev":"clear"}
```

| `ev` | Bedeutung |
|---|---|
| `boot` | Neustart, `msg` = Grund laut ESP |
| `err` | erste fehlgeschlagene Abfrage einer Serie (WLAN, HTTP, JSON), `msg` = Grund |
| `ok` | Abfragen laufen nach einem `err` wieder |
| `clear` | Log wurde per `/clear` gelöscht (erste Zeile danach) |

## HTTP-API

Gerät im WLAN: `http://schulweg.local` (mDNS), Port 80. Bonjour-Dienste `_http._tcp` und `_schulweg._tcp`.

| Methode | Pfad | Antwort |
|---|---|---|
| GET | `/log` | `text/plain; charset=utf-8`, das ganze Log als JSON Lines, älteste zuerst (Chunked Transfer) |
| GET | `/log?since=<ts>` | nur Zeilen mit `ts >= since` |
| GET | `/status` | JSON, siehe unten |
| POST | `/clear` | löscht das Log, Antwort `{"ok":true}` |
| GET | `/ferien` | aktuelle Liste schulfreier Zeiträume (Text) |
| POST | `/ferien` | neue Liste als Body (`text/plain`), Format siehe `docs/firmware.md`; 400 bei Syntaxfehler |
| GET | `/test?dir=hin\|rueck` | Live-Abfrage jetzt, ohne zu loggen, zum Prüfen der Verbindung |
| GET/POST | `/update` | Firmware-Update im Browser oder per `multipart/form-data`, Feld `firmware`, Basic Auth (`OTA_USER`/`OTA_PASS`, Standard `admin`/`schulweg`) |
| GET | `/` | kleine Statusseite |

`GET /status`:

```json
{"fw":"1.0.0","time":1796104000,"time_iso":"2026-12-01T05:46:40.000Z","uptime":3600,
 "bytes":18234,"records":80,"segments":1,"fs_total":2072576,"fs_used":40960,"free":2031616,"dropped_segments":0,
 "wifi":"MeinWLAN","rssi":-61,"ip":"192.168.1.50","heap":21000,
 "schoolday":true,"recording":true,"window":"hin","tracked":5,
 "polls":12,"poll_errors":0,"last_ok":1796103900,"last_err":"","last_err_at":0,"ferien_ranges":13}
```

`time` ist 0, solange die Uhr noch nicht per NTP gestellt ist. `recording` ist true, solange ein Abfragefenster läuft (inklusive 60 Minuten Nachlauf), `window` ist dann `"hin"` oder `"rueck"`.

## Seriell (USB, 115200 Baud)

Befehle mit Zeilenende: `status` (JSON), `log` (Log zwischen `--- LOG BEGIN ---` und `--- LOG END ---`), `clear`. Jede neue Logzeile wird zusätzlich seriell ausgegeben.
