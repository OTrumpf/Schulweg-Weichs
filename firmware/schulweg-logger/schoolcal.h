// Schultag-Kalender Bayern (ohne Arduino-Abhängigkeit)
#pragma once
#include <stdint.h>

namespace schoolcal {

const int MAX_RANGES = 48;

// Ferienliste aus Text laden. Eine Zeile je Zeitraum:
//   "YYYY-MM-DD YYYY-MM-DD optionaler Kommentar"  (beide Tage inklusive)
//   "YYYY-MM-DD"                                   (einzelner freier Tag)
// Zeilen mit '#' am Anfang und Leerzeilen werden ignoriert.
// Liefert die Anzahl übernommener Zeiträume, -1 bei Syntaxfehler (dann
// bleibt die alte Liste aktiv).
int loadRanges(const char *text);
int rangeCount();

// Gesetzlicher Feiertag in Bayern (inkl. Mariä Himmelfahrt) oder
// schulfreier Buß- und Bettag. Name in *name, falls gewünscht.
bool isBavarianHoliday(int y, unsigned m, unsigned d, const char **name = nullptr);
bool inFerien(int32_t days);

// Mo–Fr, kein Feiertag, keine Ferien
bool isSchoolDay(int y, unsigned m, unsigned d);

}  // namespace schoolcal
