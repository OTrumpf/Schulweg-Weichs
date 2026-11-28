#include "timeutil.h"
#include <stdio.h>

// Algorithmen nach Howard Hinnant (chrono-compatible low-level date algorithms)
int32_t daysFromCivil(int y, unsigned m, unsigned d) {
  y -= m <= 2;
  const int era = (y >= 0 ? y : y - 399) / 400;
  const unsigned yoe = (unsigned)(y - era * 400);
  const unsigned doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) / 5 + d - 1;
  const unsigned doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
  return era * 146097 + (int32_t)doe - 719468;
}

void civilFromDays(int32_t z, int &y, unsigned &m, unsigned &d) {
  z += 719468;
  const int era = (z >= 0 ? z : z - 146096) / 146097;
  const unsigned doe = (unsigned)(z - era * 146097);
  const unsigned yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
  y = (int)yoe + era * 400;
  const unsigned doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
  const unsigned mp = (5 * doy + 2) / 153;
  d = doy - (153 * mp + 2) / 5 + 1;
  m = mp < 10 ? mp + 3 : mp - 9;
  y += (m <= 2);
}

int weekdayFromDays(int32_t z) {
  return (int)(z >= -4 ? (z + 4) % 7 : (z + 5) % 7 + 6);
}

static bool digits(const char *s, int n, int &out) {
  out = 0;
  for (int i = 0; i < n; i++) {
    if (s[i] < '0' || s[i] > '9') return false;
    out = out * 10 + (s[i] - '0');
  }
  return true;
}

uint32_t parseIso8601(const char *s) {
  if (!s) return 0;
  int Y, M, D, h, mi, se = 0;
  if (!digits(s, 4, Y) || s[4] != '-' || !digits(s + 5, 2, M) || s[7] != '-' ||
      !digits(s + 8, 2, D) || (s[10] != 'T' && s[10] != ' ') ||
      !digits(s + 11, 2, h) || s[13] != ':' || !digits(s + 14, 2, mi))
    return 0;
  const char *p = s + 16;
  if (*p == ':') {
    if (!digits(p + 1, 2, se)) return 0;
    p += 3;
  }
  if (*p == '.') {  // Sekundenbruchteile überspringen
    p++;
    while (*p >= '0' && *p <= '9') p++;
  }
  long offset = 0;  // Sekunden östlich von UTC
  if (*p == '+' || *p == '-') {
    int oh, om = 0;
    if (!digits(p + 1, 2, oh)) return 0;
    const char *q = p + 3;
    if (*q == ':') q++;
    if (*q >= '0' && *q <= '9') digits(q, 2, om);
    offset = (oh * 3600L + om * 60L) * (*p == '-' ? -1 : 1);
  }
  // 'Z' oder Ende: UTC
  if (M < 1 || M > 12 || D < 1 || D > 31 || h > 23 || mi > 59 || se > 60) return 0;
  long long t = (long long)daysFromCivil(Y, M, D) * 86400LL + h * 3600L + mi * 60L + se - offset;
  return t > 0 ? (uint32_t)t : 0;
}

void formatIsoUtc(uint32_t t, char *buf, size_t len) {
  int y;
  unsigned m, d;
  civilFromDays((int32_t)(t / 86400), y, m, d);
  uint32_t s = t % 86400;
  snprintf(buf, len, "%04d-%02u-%02uT%02u:%02u:%02u.000Z", y, m, d,
           (unsigned)(s / 3600), (unsigned)(s / 60 % 60), (unsigned)(s % 60));
}

int32_t easterSunday(int year) {
  int a = year % 19, b = year / 100, c = year % 100, d = b / 4, e = b % 4;
  int f = (b + 8) / 25, g = (b - f + 1) / 3, h = (19 * a + b - d - g + 15) % 30;
  int i = c / 4, k = c % 4, l = (32 + 2 * e + 2 * i - h - k) % 7;
  int m = (a + 11 * h + 22 * l) / 451;
  int month = (h + l - 7 * m + 114) / 31, day = (h + l - 7 * m + 114) % 31 + 1;
  return daysFromCivil(year, month, day);
}
