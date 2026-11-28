#include "tracker.h"
#include <stdio.h>
#include <string.h>

const char *dirName(uint8_t dir) { return dir == DIR_RUECK ? "rueck" : "hin"; }

void Conn::buildCid() {
  size_t pos = 0;
  cid[0] = 0;
  for (int i = 0; i < n && pos < sizeof(cid); i++) {
    int w = snprintf(cid + pos, sizeof(cid) - pos, "%s%s@%lu", i ? "|" : "", legs[i].line,
                     (unsigned long)legs[i].dp);
    if (w < 0) break;
    pos += (size_t)w;
  }
}

uint32_t Conn::arrivalReal() const {
  if (!n) return 0;
  const Leg &l = legs[n - 1];
  int d = l.ad != DELAY_NULL ? l.ad : (l.dd != DELAY_NULL ? l.dd : 0);
  return l.ap + (int32_t)d * 60;
}

// --- JSON-Ausgabe ---------------------------------------------------------
namespace {
struct Out {
  char *b;
  size_t len, pos;
  bool ok;
  void raw(const char *s) {
    while (*s) ch(*s++);
  }
  void ch(char c) {
    if (pos + 1 < len) b[pos++] = c;
    else ok = false;
  }
  void str(const char *s) {
    ch('"');
    for (; *s; s++) {
      unsigned char c = (unsigned char)*s;
      if (c == '"' || c == '\\') { ch('\\'); ch((char)c); }
      else if (c < 0x20) { char t[8]; snprintf(t, sizeof t, "\\u%04x", c); raw(t); }
      else ch((char)c);
    }
    ch('"');
  }
  void num(long v) { char t[16]; snprintf(t, sizeof t, "%ld", v); raw(t); }
  void key(const char *k) { ch(','); ch('"'); raw(k); ch('"'); ch(':'); }
  void delay(int16_t d) { if (d == DELAY_NULL) raw("null"); else num(d); }
};
}  // namespace

size_t Tracker::formatLeg(char *buf, size_t len, const Conn &c, int i, uint32_t ts, bool fin) {
  const Leg &l = c.legs[i];
  Out o{buf, len, 0, true};
  o.raw("{\"v\":1");
  o.key("ts"); o.num((long)ts);
  o.key("dir"); o.str(dirName(c.dir));
  o.key("cid"); o.str(c.cid);
  o.key("leg"); o.num(i);
  o.key("legs"); o.num(c.n);
  o.key("line"); o.str(l.line);
  o.key("type"); o.str(l.type);
  o.key("dest"); o.str(l.dest);
  o.key("from"); o.str(l.from);
  o.key("to"); o.str(l.to);
  o.key("dp"); o.num((long)l.dp);
  o.key("dd"); o.delay(l.dd);
  o.key("ap"); o.num((long)l.ap);
  o.key("ad"); o.delay(l.ad);
  o.key("rt"); o.num(l.rt ? 1 : 0);
  o.key("cx"); o.num(l.cx ? 1 : 0);
  o.key("walk"); o.num(l.walk);
  o.key("pl"); o.str(l.pl);
  if (fin) { o.key("fin"); o.num(1); }
  o.ch('}');
  if (!o.ok) return 0;
  buf[o.pos] = 0;
  return o.pos;
}

size_t Tracker::formatEvent(char *buf, size_t len, uint32_t ts, const char *ev, const char *msg) {
  Out o{buf, len, 0, true};
  o.raw("{\"v\":1");
  o.key("ts"); o.num((long)ts);
  o.key("ev"); o.str(ev);
  if (msg && *msg) { o.key("msg"); o.str(msg); }
  o.ch('}');
  if (!o.ok) return 0;
  buf[o.pos] = 0;
  return o.pos;
}

// --- Verfolgung -------------------------------------------------------------
Tracker::Tracker(EmitFn emit, void *ctx, bool logChanges, uint16_t finAfterArrMin, uint16_t finUnseenMin)
    : emit_(emit), ctx_(ctx), logChanges_(logChanges),
      finArr_(finAfterArrMin * 60UL), finUnseen_(finUnseenMin * 60UL) {
  memset(slots_, 0, sizeof(slots_));
}

int Tracker::active() const {
  int n = 0;
  for (const Slot &s : slots_) n += s.used;
  return n;
}

void Tracker::emitLeg(Slot &s, int i, uint32_t ts, bool fin) {
  static char buf[512];  // nicht auf den Stack
  if (formatLeg(buf, sizeof buf, s.c, i, ts, fin)) emit_(buf, ctx_);
  const Leg &l = s.c.legs[i];
  s.wdd[i] = l.dd;
  s.wad[i] = l.ad;
  s.wcx[i] = l.cx;
  s.wrt[i] = l.rt;
  memcpy(s.wpl[i], l.pl, sizeof s.wpl[i]);
  s.written[i] = true;
}

void Tracker::finalize(Slot &s, uint32_t now) {
  for (int i = 0; i < s.c.n; i++) emitLeg(s, i, s.lastSeen ? s.lastSeen : now, true);
  s.used = false;
}

void Tracker::observe(const Conn &c, uint32_t now) {
  Slot *slot = nullptr;
  for (Slot &s : slots_)
    if (s.used && s.c.dir == c.dir && strcmp(s.c.cid, c.cid) == 0) { slot = &s; break; }

  if (!slot) {
    for (Slot &s : slots_)
      if (!s.used) { slot = &s; break; }
    if (!slot) {  // voll: älteste Verbindung abschließen
      Slot *oldest = &slots_[0];
      for (Slot &s : slots_)
        if (s.c.legs[0].dp < oldest->c.legs[0].dp) oldest = &s;
      finalize(*oldest, now);
      slot = oldest;
    }
    memset(slot, 0, sizeof(Slot));
    slot->used = true;
    slot->firstSeen = now;
  }

  // Fehlende Echtzeit in einer späteren Abfrage soll einen bekannten
  // Wert nicht überschreiben.
  static Conn merged;  // nicht auf den Stack
  merged = c;
  for (int i = 0; i < merged.n && i < slot->c.n; i++) {
    Leg &nl = merged.legs[i];
    const Leg &ol = slot->c.legs[i];
    if (nl.dd == DELAY_NULL && ol.dd != DELAY_NULL) nl.dd = ol.dd;
    if (nl.ad == DELAY_NULL && ol.ad != DELAY_NULL) nl.ad = ol.ad;
    nl.rt = nl.rt || ol.rt;
    nl.cx = nl.cx || ol.cx;
  }
  slot->c = merged;
  slot->lastSeen = now;

  if (logChanges_) {
    for (int i = 0; i < slot->c.n; i++) {
      const Leg &l = slot->c.legs[i];
      bool changed = !slot->written[i] || l.dd != slot->wdd[i] || l.ad != slot->wad[i] ||
                     l.cx != slot->wcx[i] || l.rt != slot->wrt[i] || strcmp(l.pl, slot->wpl[i]) != 0;
      if (changed) emitLeg(*slot, i, now, false);
    }
  }
}

void Tracker::sweep(uint32_t now) {
  for (Slot &s : slots_) {
    if (!s.used) continue;
    bool arrived = now >= s.c.arrivalReal() + finArr_;
    bool unseen = now >= s.lastSeen + finUnseen_;
    if (arrived || unseen) finalize(s, now);
  }
}

void Tracker::flushAll(uint32_t now) {
  for (Slot &s : slots_)
    if (s.used) finalize(s, now);
}
