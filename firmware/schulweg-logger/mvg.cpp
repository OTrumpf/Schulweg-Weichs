#include "mvg.h"
#include "timeutil.h"
#include <stdio.h>
#include <string.h>

namespace mvg {

void buildFilter(JsonDocument &filter) {
  filter.clear();
  JsonObject p = filter[0]["parts"][0].to<JsonObject>();
  p["line"]["label"] = true;
  p["line"]["transportType"] = true;
  p["line"]["destination"] = true;
  p["from"]["name"] = true;
  p["from"]["plannedDeparture"] = true;
  p["from"]["departureDelayInMinutes"] = true;
  p["from"]["platform"] = true;
  p["from"]["isCancelled"] = true;
  p["to"]["name"] = true;
  p["to"]["plannedDeparture"] = true;
  p["to"]["plannedArrival"] = true;
  p["to"]["arrivalDelayInMinutes"] = true;
  p["realTime"] = true;
  p["isCancelled"] = true;
}

static void copyStr(char *dst, size_t len, JsonVariantConst v) {
  dst[0] = 0;
  if (v.is<const char *>()) {
    const char *s = v.as<const char *>();
    // UTF-8 nicht mitten im Zeichen abschneiden
    size_t n = strlen(s);
    if (n >= len) {
      n = len - 1;
      while (n > 0 && ((unsigned char)s[n] & 0xC0) == 0x80) n--;
    }
    memcpy(dst, s, n);
    dst[n] = 0;
  } else if (v.is<long>()) {
    snprintf(dst, len, "%ld", v.as<long>());
  }
}

static int16_t delayOf(JsonVariantConst v, bool rt) {
  if (v.is<int>()) return (int16_t)v.as<int>();
  return rt ? 0 : DELAY_NULL;  // wie index.html: Echtzeit ohne Angabe = pünktlich
}

bool parseConnection(JsonObjectConst c, uint8_t dir, Conn &out) {
  memset(&out, 0, sizeof(out));
  out.dir = dir;
  JsonArrayConst parts = c["parts"];
  if (parts.isNull()) return false;
  uint32_t walk = 0;
  for (JsonObjectConst p : parts) {
    const char *type = p["line"]["transportType"] | "";
    uint32_t dp = parseIso8601(p["from"]["plannedDeparture"] | "");
    const char *apS = p["to"]["plannedArrival"] | (const char *)nullptr;
    if (!apS) apS = p["to"]["plannedDeparture"] | "";
    uint32_t ap = parseIso8601(apS);
    if (strcmp(type, "PEDESTRIAN") == 0) {
      if (ap > dp) walk += (ap - dp + 59) / 60;
      continue;
    }
    if (!dp) return false;
    if (out.n >= MAX_LEGS) return false;
    Leg &l = out.legs[out.n++];
    copyStr(l.line, sizeof l.line, p["line"]["label"]);
    copyStr(l.type, sizeof l.type, p["line"]["transportType"]);
    copyStr(l.dest, sizeof l.dest, p["line"]["destination"]);
    copyStr(l.from, sizeof l.from, p["from"]["name"]);
    copyStr(l.to, sizeof l.to, p["to"]["name"]);
    copyStr(l.pl, sizeof l.pl, p["from"]["platform"]);
    l.dp = dp;
    l.ap = ap ? ap : dp;
    l.rt = p["realTime"] | false;
    l.dd = delayOf(p["from"]["departureDelayInMinutes"], l.rt);
    l.ad = delayOf(p["to"]["arrivalDelayInMinutes"], false);
    if (l.ad == DELAY_NULL && l.rt) l.ad = l.dd;  // wie index.html
    l.cx = (p["isCancelled"] | false) || (p["from"]["isCancelled"] | false);
    l.walk = walk > 255 ? 255 : (uint8_t)walk;
    walk = 0;
  }
  if (!out.n) return false;
  out.buildCid();
  return true;
}

void routesUrl(char *buf, size_t len, const char *from, const char *to, uint32_t t, const char *types) {
  char iso[32];
  formatIsoUtc(t, iso, sizeof iso);
  // ':' in IDs und Zeit wird von der API auch unkodiert akzeptiert,
  // wir kodieren trotzdem sauber.
  auto enc = [](const char *s, char *o, size_t n) {
    size_t k = 0;
    for (; *s && k + 4 < n; s++) {
      if (*s == ':') { memcpy(o + k, "%3A", 3); k += 3; }
      else o[k++] = *s;
    }
    o[k] = 0;
  };
  char ef[40], et[40], ei[48];
  enc(from, ef, sizeof ef);
  enc(to, et, sizeof et);
  enc(iso, ei, sizeof ei);
  snprintf(buf, len,
           "https://www.mvg.de/api/bgw-pt/v3/routes?originStationGlobalId=%s"
           "&destinationStationGlobalId=%s&routingDateTime=%s"
           "&routingDateTimeIsArrival=false&transportTypes=%s",
           ef, et, ei, types);
}

}  // namespace mvg
