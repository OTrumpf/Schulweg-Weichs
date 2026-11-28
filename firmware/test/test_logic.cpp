// Tests der plattformunabhängigen Logik am PC:
//   cd firmware/test && make     (braucht g++ und ArduinoJson im Include-Pfad)
#include <ArduinoJson.h>
#include <cstdio>
#include <cstring>
#include <string>
#include <vector>
#include "../schulweg-logger/timeutil.h"
#include "../schulweg-logger/schoolcal.h"
#include "../schulweg-logger/tracker.h"
#include "../schulweg-logger/mvg.h"
#include "../schulweg-logger/config.h"

static int fails = 0, checks = 0;
#define CHECK(c) do { checks++; if (!(c)) { fails++; printf("FEHLER %s:%d: %s\n", __FILE__, __LINE__, #c); } } while (0)

static std::vector<std::string> lines;
static void collect(const char *l, void *) { lines.push_back(l); }

static void testTime() {
  CHECK(parseIso8601("1970-01-01T00:00:00Z") == 0);  // 0 = Fehlerwert, Grenzfall
  CHECK(parseIso8601("2026-12-01T06:52:00+01:00") == 1796104320UL);
  CHECK(parseIso8601("2026-12-01T05:52:00Z") == 1796104320UL);
  CHECK(parseIso8601("2026-12-01T05:52:00.000Z") == 1796104320UL);
  CHECK(parseIso8601("2026-07-01T07:00:00+02:00") == parseIso8601("2026-07-01T05:00:00Z"));
  CHECK(parseIso8601("Unsinn") == 0);
  char b[32];
  formatIsoUtc(1796104320UL, b, sizeof b);
  CHECK(strcmp(b, "2026-12-01T05:52:00.000Z") == 0);
  CHECK(weekdayFromDays(daysFromCivil(2026, 11, 28)) == 6);  // Samstag
  int y; unsigned m, d;
  civilFromDays(easterSunday(2027), y, m, d);
  CHECK(y == 2027 && m == 3 && d == 28);
  civilFromDays(easterSunday(2026), y, m, d);
  CHECK(m == 4 && d == 5);
}

static void testCalendar() {
  CHECK(schoolcal::loadRanges(DEFAULT_FERIEN) == 13);
  CHECK(schoolcal::loadRanges("2026-01-01 Unsinn\nkaputt") == -1);
  CHECK(schoolcal::rangeCount() == 13);  // alte Liste bleibt
  CHECK(schoolcal::isSchoolDay(2026, 12, 1));    // Di
  CHECK(!schoolcal::isSchoolDay(2026, 11, 28));  // Sa
  CHECK(!schoolcal::isSchoolDay(2026, 11, 18));  // Buß- und Bettag
  CHECK(schoolcal::isSchoolDay(2026, 11, 17));
  CHECK(!schoolcal::isSchoolDay(2026, 11, 4));   // Herbstferien
  CHECK(!schoolcal::isSchoolDay(2027, 1, 8));    // Weihnachtsferien letzter Tag
  CHECK(schoolcal::isSchoolDay(2027, 1, 11));
  CHECK(!schoolcal::isSchoolDay(2027, 5, 6));    // Christi Himmelfahrt
  CHECK(!schoolcal::isSchoolDay(2027, 5, 27));   // Fronleichnam (Pfingstferien)
  CHECK(schoolcal::isSchoolDay(2027, 10, 1));     // Fr, Schultag
  CHECK(!schoolcal::isSchoolDay(2027, 3, 26));   // Karfreitag/Osterferien
  CHECK(schoolcal::loadRanges("# Test\n2026-12-02\n\n2026-12-03 2026-12-04 x\n") == 2);
  CHECK(!schoolcal::isSchoolDay(2026, 12, 2));
  CHECK(!schoolcal::isSchoolDay(2026, 12, 4));
  CHECK(schoolcal::isSchoolDay(2026, 12, 7));
  schoolcal::loadRanges(DEFAULT_FERIEN);
}

// Antwort im Aufbau von www.mvg.de/api/bgw-pt/v3/routes (gekürzt)
static const char *SAMPLE = R"([
 {"uniqueId":1,"parts":[
   {"from":{"name":"Dachau Bahnhof","plannedDeparture":"2026-12-01T06:52:00+01:00","departureDelayInMinutes":2,"platform":3,"latitude":48.2,"longitude":11.4},
    "to":{"name":"Röhrmoos","plannedDeparture":"2026-12-01T06:58:00+01:00","arrivalDelayInMinutes":3},
    "line":{"label":"S2","transportType":"SBAHN","destination":"Petershausen"},
    "pathPolyline":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa","realTime":true,"isCancelled":false},
   {"from":{"name":"Röhrmoos","plannedDeparture":"2026-12-01T06:58:00+01:00"},
    "to":{"name":"Röhrmoos, Bahnhof","plannedDeparture":"2026-12-01T07:01:00+01:00"},
    "line":{"label":"Fussweg","transportType":"PEDESTRIAN","destination":""}},
   {"from":{"name":"Röhrmoos, Bahnhof","plannedDeparture":"2026-12-01T07:08:00+01:00","platform":"A"},
    "to":{"name":"Weichs, Realschule","plannedDeparture":"2026-12-01T07:30:00+01:00"},
    "line":{"label":"701","transportType":"REGIONAL_BUS","destination":"Weichs \"Mitte\""},
    "realTime":false}
 ]},
 {"parts":[
   {"from":{"name":"Dachau Bahnhof","plannedDeparture":"2026-12-01T07:10:00+01:00","departureDelayInMinutes":0},
    "to":{"name":"Weichs, Realschule","plannedDeparture":"2026-12-01T07:40:00+01:00","arrivalDelayInMinutes":5},
    "line":{"label":"X201","transportType":"REGIONAL_BUS","destination":"Weichs"},
    "realTime":true,"isCancelled":true}
 ]}
])";

static void testParseAndTrack() {
  JsonDocument filter, doc;
  mvg::buildFilter(filter);
  DeserializationError e = deserializeJson(doc, SAMPLE, DeserializationOption::Filter(filter));
  CHECK(!e);
  JsonArrayConst arr = doc.as<JsonArrayConst>();
  CHECK(arr.size() == 2);
  CHECK(arr[0]["parts"][0]["pathPolyline"].isNull());  // vom Filter entfernt

  Conn a, b;
  CHECK(mvg::parseConnection(arr[0], DIR_HIN, a));
  CHECK(mvg::parseConnection(arr[1], DIR_HIN, b));
  CHECK(a.n == 2);
  CHECK(strcmp(a.cid, "S2@1796104320|701@1796105280") == 0);
  CHECK(a.legs[0].dd == 2 && a.legs[0].ad == 3 && a.legs[0].rt);
  CHECK(strcmp(a.legs[0].pl, "3") == 0);
  CHECK(a.legs[1].walk == 3);
  CHECK(a.legs[1].dd == DELAY_NULL && a.legs[1].ad == DELAY_NULL && !a.legs[1].rt);
  CHECK(strcmp(a.legs[1].pl, "A") == 0);
  CHECK(b.n == 1 && b.legs[0].cx && b.legs[0].ad == 5);
  CHECK(b.arrivalReal() == parseIso8601("2026-12-01T07:45:00+01:00"));

  char buf[512];
  CHECK(Tracker::formatLeg(buf, sizeof buf, a, 1, 1796104000UL, true) > 0);
  JsonDocument lj;
  CHECK(!deserializeJson(lj, buf));  // gültiges JSON trotz Anführungszeichen im Ziel
  CHECK(strcmp(lj["dest"] | "", "Weichs \"Mitte\"") == 0);
  CHECK(lj["dd"].isNull() && lj["fin"] == 1 && lj["walk"] == 3 && lj["legs"] == 2);
  CHECK(strcmp(lj["dir"] | "", "hin") == 0);
  printf("Beispielzeile: %s\n", buf);

  // Nur Endstand loggen
  lines.clear();
  Tracker t(collect, nullptr, false, 5, 12);
  uint32_t t0 = parseIso8601("2026-12-01T06:40:00+01:00");
  t.observe(a, t0);
  t.observe(b, t0);
  CHECK(t.active() == 2 && lines.empty());
  Conn a2 = a;
  a2.legs[0].dd = 4;
  a2.legs[1].rt = true; a2.legs[1].dd = 1; a2.legs[1].ad = 1;
  t.observe(a2, t0 + 180);
  Conn a3 = a2;  // spätere Abfrage ohne Echtzeit darf Werte nicht löschen
  a3.legs[1].rt = false; a3.legs[1].dd = DELAY_NULL; a3.legs[1].ad = DELAY_NULL;
  t.observe(a3, t0 + 360);
  t.sweep(t0 + 400);
  CHECK(lines.empty());
  // a: Ankunft 07:31 real (+5 min Karenz); b: Ankunft 07:45 real, zuletzt um 07:30 gesehen
  uint32_t t1 = parseIso8601("2026-12-01T07:30:00+01:00");
  t.observe(b, t1);
  t.sweep(parseIso8601("2026-12-01T07:37:00+01:00"));
  CHECK(lines.size() == 2);  // a mit 2 Legs
  CHECK(t.active() == 1);
  JsonDocument f;
  deserializeJson(f, lines[1]);
  CHECK(f["dd"] == 1 && f["ad"] == 1 && f["rt"] == 1 && f["fin"] == 1);
  deserializeJson(f, lines[0]);
  CHECK(f["dd"] == 4 && f["ts"] == t0 + 360);
  // b nicht mehr gesehen -> 12 min nach letzter Sichtung abgeschlossen
  lines.clear();
  t.sweep(t1 + 11 * 60);
  CHECK(lines.empty());
  t.sweep(t1 + 12 * 60);
  CHECK(lines.size() == 1 && t.active() == 0);
  deserializeJson(f, lines[0]);
  CHECK(f["cx"] == 1);

  // Mit Änderungsprotokoll
  lines.clear();
  Tracker tc(collect, nullptr, true, 5, 12);
  tc.observe(a, t0);
  CHECK(lines.size() == 2);
  tc.observe(a, t0 + 180);
  CHECK(lines.size() == 2);  // unverändert -> nichts
  tc.observe(a2, t0 + 360);
  CHECK(lines.size() == 4);
  tc.flushAll(t0 + 400);
  CHECK(lines.size() == 6 && tc.active() == 0);

  // Volle Tabelle: älteste wird abgeschlossen
  lines.clear();
  Tracker tf(collect, nullptr, false, 5, 12);
  for (int i = 0; i < MAX_CONN + 2; i++) {
    Conn c = b;
    c.legs[0].dp += i * 600;
    c.buildCid();
    tf.observe(c, t0);
  }
  CHECK(tf.active() == MAX_CONN && lines.size() == 2);

  // Event-Zeile
  CHECK(Tracker::formatEvent(buf, sizeof buf, 123, "err", "HTTP -1") > 0);
  CHECK(strcmp(buf, "{\"v\":1,\"ts\":123,\"ev\":\"err\",\"msg\":\"HTTP -1\"}") == 0);

  char url[320];
  mvg::routesUrl(url, sizeof url, "de:09174:6800", "de:09174:7324", 1796104320UL, "SBAHN,BUS");
  CHECK(strstr(url, "originStationGlobalId=de%3A09174%3A6800") != nullptr);
  CHECK(strstr(url, "routingDateTime=2026-12-01T05%3A52%3A00.000Z") != nullptr);
}

int main() {
  testTime();
  testCalendar();
  testParseAndTrack();
  printf("%d von %d Prüfungen ok\n", checks - fails, checks);
  return fails ? 1 : 0;
}
