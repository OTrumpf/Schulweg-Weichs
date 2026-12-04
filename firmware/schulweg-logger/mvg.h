// Antwort der MVG-Verbindungssuche (www.mvg.de/api/bgw-pt/v3/routes)
// in Conn-Strukturen umsetzen. Nur ArduinoJson, sonst keine
// Arduino-Abhängigkeit (am PC testbar).
#pragma once
#include <ArduinoJson.h>
#include "tracker.h"

namespace mvg {

// Filter, damit nur benötigte Felder in den Speicher kommen
// (die Antwort enthält u.a. lange Polylinien für die Karte).
void buildFilter(JsonDocument &filter);

// Eine Verbindung (Element des Antwort-Arrays) umsetzen.
// false, wenn sie kein Fahrzeug enthält oder unlesbar ist.
bool parseConnection(JsonObjectConst c, uint8_t dir, Conn &out);

// URL für die Suche ab Zeitpunkt t (Unix-Sekunden UTC)
void routesUrl(char *buf, size_t len, const char *from, const char *to, uint32_t t, const char *types);

}  // namespace mvg
