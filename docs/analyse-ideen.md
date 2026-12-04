# Analyse-Ideen Schulweg Weichs

Stand: 28.11.2026. ✅ = in der macOS-App umgesetzt, 💡 = Idee für später.

## Pünktlichkeit
* ✅ Pünktlichkeitsquote je Richtung (Grenze einstellbar, Standard ≤ 3 min)
* ✅ Ø, Median, 90 %-Wert und Maximum der Ankunftsverspätung
* ✅ Verspätung aus Fahrgastsicht: bei verpasstem Anschluss zählt die Ankunft mit dem nächsten erreichbaren Fahrzeug
* ✅ „Zu spät zur Schule“: planmäßig bis 07:50 ankommende Fahrten, die tatsächlich später kamen
* 💡 Empfehlung „späteste sichere Abfahrt“: früheste Verbindung, die an z.B. 95 % der Tage vor 07:50 ankommt
* 💡 Vergleich Direktbus vs. S-Bahn + Bus (Zuverlässigkeit gegen Fahrzeit)

## Umstiege
* ✅ Soll- und Ist-Puffer je Umstieg nach Abzug des Fußwegs
* ✅ Quote knapp / verpasst je Umstiegspunkt und Linienpaar
* ✅ Streudiagramm Zubringer-Verspätung gegen Puffer (ab welcher Verspätung reißt der Anschluss?)
* ✅ Ersatzanschluss und Zeitverlust bei verpasstem Umstieg
* 💡 Wartet der Bus auf die S-Bahn? Erkennbar, wenn die Abfahrtsverspätung des Anschlusses mit der Zubringer-Verspätung steigt (Korrelation)
* 💡 Kritische Zubringer-Verspätung schätzen: kleinste Verspätung, bei der der Anschluss in > 50 % der Fälle verloren geht

## Trends
* ✅ Wochentag, Abfahrtszeit (10/15/30 min), Kalenderwoche, Heatmap Wochentag × Uhrzeit
* ✅ Linien und Einstiegshalte
* 💡 Wetter (z.B. Regen/Schnee über Open-Meteo) gegen Verspätung
* 💡 Ferien- und Feiertagskalender Bayern automatisch ausblenden
* 💡 Vergleich Schuljahr / Halbjahr, Wirkung von Fahrplanwechseln (Dezember)

## Ausfälle
* ✅ Quote, nach Wochentag, Liste mit betroffenen Linien
* 💡 Störungsmeldungen der MVG (Infos/Messages) mitloggen und anzeigen

## Datenqualität
* ✅ Anzahl Messungen je Teilstück, erste/letzte Messung, vollständig/unvollständig
* ✅ Geräte-Ereignisse (Neustarts, Fehler)
* 💡 Lücken erkennen: Schultage ohne Messungen oder mit auffällig wenigen Abfragen
