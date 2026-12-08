// Datums- und Zeithilfen ohne Arduino-Abhängigkeit (auch am PC testbar)
#pragma once
#include <stdint.h>
#include <stddef.h>

// Tage seit 1970-01-01 für ein Datum im gregorianischen Kalender
int32_t daysFromCivil(int y, unsigned m, unsigned d);
// Umkehrung: Tage seit 1970-01-01 -> Datum
void civilFromDays(int32_t z, int &y, unsigned &m, unsigned &d);
// Wochentag 0=So .. 6=Sa
int weekdayFromDays(int32_t z);

// ISO-8601 wie "2026-12-01T06:52:00+01:00", "...Z" oder "...12:00.000Z"
// in Unix-Sekunden (UTC). Liefert 0 bei Fehler.
uint32_t parseIso8601(const char *s);

// Unix-Sekunden (UTC) -> "YYYY-MM-DDTHH:MM:SS.000Z"
void formatIsoUtc(uint32_t t, char *buf, size_t len);

// Ostersonntag (Tage seit 1970) nach Gauß/Anonymous-Algorithmus
int32_t easterSunday(int year);
