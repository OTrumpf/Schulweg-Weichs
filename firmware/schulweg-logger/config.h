// Schulweg-Logger: Einstellungen
// ---------------------------------------------------------------
// WLAN-Zugang und OTA-Passwort stehen in secrets.h (nicht im Git).
// Vorlage: secrets.example.h nach secrets.h kopieren und ausfüllen.
#pragma once

#define FW_VERSION "1.0.0"

// Hostname im WLAN: http://schulweg.local
#define HOSTNAME "schulweg"

// Zeitzone Europe/Berlin inkl. Sommerzeit (POSIX-TZ-String)
#define TZ_INFO "CET-1CEST,M3.5.0,M10.5.0/3"
#define NTP_SERVER_1 "de.pool.ntp.org"
#define NTP_SERVER_2 "pool.ntp.org"

// ---------------------------------------------------------------
// Haltestellen (globale IDs wie in index.html bzw. www.mvg.de)
// ---------------------------------------------------------------
#define STOP_HOME_ID     "de:09174:6800"   // Dachau Bahnhof
#define STOP_SCHOOL_ID   "de:09174:7324"   // Weichs, Realschule

// Verkehrsmittel für die Verbindungssuche
#define TRANSPORT_TYPES  "SBAHN,REGIONAL_BUS,BUS"

// ---------------------------------------------------------------
// Aufzeichnungsfenster (Minuten ab Mitternacht, Ortszeit)
// Es zählt die geplante Abfahrt des ersten Fahrzeugs der Verbindung.
// ---------------------------------------------------------------
#define WIN_HIN_START    (6 * 60)          // 06:00
#define WIN_HIN_END      (8 * 60)          // 08:00
#define WIN_RUECK_START  (12 * 60 + 30)    // 12:30
#define WIN_RUECK_END    (14 * 60)         // 14:00

// Nach Fensterende weiter abfragen, damit die letzten Fahrten bis zur
// Ankunft beobachtet werden (Minuten).
#define WIN_TAIL_MIN     60

// Abfrageintervall während eines Fensters (Sekunden)
#define POLL_INTERVAL_S  180

// Die Suche startet so viele Minuten vor "jetzt", damit gerade
// abgefahrene Verbindungen weiter beobachtet werden (Ankunftsverspätung).
#define QUERY_BACK_MIN   30

// Eine Verbindung gilt als abgeschlossen, wenn die Ist-Ankunft so lange
// vorbei ist oder sie so lange nicht mehr in den Ergebnissen auftaucht.
#define FINALIZE_AFTER_ARRIVAL_MIN 5
#define FINALIZE_UNSEEN_MIN        12

// true: zusätzlich jede Änderung von Verspätung/Ausfall/Gleis loggen.
// false (Standard): nur der Endstand je Fahrt, spart Speicher.
#define LOG_CHANGES      false

// ---------------------------------------------------------------
// Log-Speicher (LittleFS im Flash, Ringpuffer aus Segmenten)
// ---------------------------------------------------------------
#define LOG_SEGMENT_BYTES   (32 * 1024)
// Älteste Segmente löschen, sobald das Log diesen Anteil des
// Dateisystems überschreitet (Prozent).
#define LOG_MAX_FS_PERCENT  80

// ---------------------------------------------------------------
// Schulferien Bayern (schulfreie Zeiträume, jeweils inklusive).
// Gesetzliche Feiertage in Bayern und Buß- und Bettag berechnet die
// Firmware selbst. Diese Liste ist nur der Startwert: zur Laufzeit
// gilt /ferien.txt im Flash, änderbar per HTTP (siehe docs).
// Quelle: Bayerisches Kultusministerium, Stand 11/2026, bitte prüfen.
// ---------------------------------------------------------------
#define DEFAULT_FERIEN \
  "2026-08-03 2026-09-14 Sommer\n" \
  "2026-11-02 2026-11-06 Herbst\n" \
  "2026-12-24 2027-01-08 Weihnachten\n" \
  "2027-02-08 2027-02-12 Fasching\n" \
  "2027-03-22 2027-04-02 Ostern\n" \
  "2027-05-18 2027-05-28 Pfingsten\n" \
  "2027-08-02 2027-09-13 Sommer\n" \
  "2027-11-02 2027-11-05 Herbst\n" \
  "2027-12-24 2028-01-07 Weihnachten\n" \
  "2028-02-28 2028-03-03 Fasching\n" \
  "2028-04-10 2028-04-21 Ostern\n" \
  "2028-06-06 2028-06-16 Pfingsten\n" \
  "2028-07-31 2028-09-11 Sommer\n"

// Status-LED (NodeMCU: GPIO2, aktiv LOW). -1 = aus.
#define STATUS_LED_PIN   2
