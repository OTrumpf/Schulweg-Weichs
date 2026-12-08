#include "schoolcal.h"
#include "timeutil.h"
#include <string.h>

namespace schoolcal {

struct Range { int32_t from, to; };
static Range ranges[MAX_RANGES];
static int nRanges = 0;

static bool parseDate(const char *s, int32_t &out) {
  int v[3] = {0, 0, 0};
  const int len[3] = {4, 2, 2};
  for (int k = 0; k < 3; k++) {
    for (int i = 0; i < len[k]; i++, s++) {
      if (*s < '0' || *s > '9') return false;
      v[k] = v[k] * 10 + (*s - '0');
    }
    if (k < 2 && *s++ != '-') return false;
  }
  if (v[1] < 1 || v[1] > 12 || v[2] < 1 || v[2] > 31) return false;
  out = daysFromCivil(v[0], v[1], v[2]);
  return true;
}

int loadRanges(const char *text) {
  Range tmp[MAX_RANGES];
  int n = 0;
  const char *p = text;
  while (p && *p) {
    const char *eol = strchr(p, '\n');
    const char *end = eol ? eol : p + strlen(p);
    while (p < end && (*p == ' ' || *p == '\t' || *p == '\r')) p++;
    if (p < end && *p != '#') {
      if (end - p < 10) return -1;
      Range r;
      if (!parseDate(p, r.from)) return -1;
      r.to = r.from;
      const char *q = p + 10;
      while (q < end && (*q == ' ' || *q == '\t')) q++;
      if (end - q >= 10 && q[0] >= '0' && q[0] <= '9') {
        if (!parseDate(q, r.to)) return -1;
      }
      if (r.to < r.from || n >= MAX_RANGES) return -1;
      tmp[n++] = r;
    }
    p = eol ? eol + 1 : nullptr;
  }
  memcpy(ranges, tmp, sizeof(Range) * n);
  nRanges = n;
  return n;
}

int rangeCount() { return nRanges; }

bool isBavarianHoliday(int y, unsigned m, unsigned d, const char **name) {
  struct Fixed { unsigned m, d; const char *n; };
  static const Fixed fixed[] = {
      {1, 1, "Neujahr"},          {1, 6, "Heilige Drei Koenige"},
      {5, 1, "Tag der Arbeit"},   {8, 15, "Mariae Himmelfahrt"},
      {10, 3, "Tag der Deutschen Einheit"}, {11, 1, "Allerheiligen"},
      {12, 25, "1. Weihnachtstag"}, {12, 26, "2. Weihnachtstag"}};
  for (const Fixed &f : fixed)
    if (f.m == m && f.d == d) { if (name) *name = f.n; return true; }

  const int32_t day = daysFromCivil(y, m, d);
  const int32_t e = easterSunday(y);
  struct Mov { int off; const char *n; };
  static const Mov mov[] = {{-2, "Karfreitag"}, {1, "Ostermontag"},
                            {39, "Christi Himmelfahrt"}, {50, "Pfingstmontag"},
                            {60, "Fronleichnam"}};
  for (const Mov &mv : mov)
    if (day == e + mv.off) { if (name) *name = mv.n; return true; }

  // Buß- und Bettag: Mittwoch zwischen 16. und 22. November (schulfrei)
  if (m == 11 && d >= 16 && d <= 22 && weekdayFromDays(day) == 3) {
    if (name) *name = "Buss- und Bettag";
    return true;
  }
  return false;
}

bool inFerien(int32_t days) {
  for (int i = 0; i < nRanges; i++)
    if (days >= ranges[i].from && days <= ranges[i].to) return true;
  return false;
}

bool isSchoolDay(int y, unsigned m, unsigned d) {
  const int32_t day = daysFromCivil(y, m, d);
  const int wd = weekdayFromDays(day);
  if (wd == 0 || wd == 6) return false;
  if (isBavarianHoliday(y, m, d)) return false;
  return !inFerien(day);
}

}  // namespace schoolcal
