// Verbindungen über mehrere Abfragen verfolgen und Logzeilen erzeugen.
// Ohne Arduino-Abhängigkeit, damit die Logik am PC getestet werden kann.
#pragma once
#include <stdint.h>
#include <stddef.h>

const int16_t DELAY_NULL = -32768;  // keine Echtzeit -> null im Log
const int MAX_LEGS = 4;             // Fahrzeug-Legs je Verbindung
const int MAX_CONN = 10;            // gleichzeitig verfolgte Verbindungen

enum Direction : uint8_t { DIR_HIN = 0, DIR_RUECK = 1 };
const char *dirName(uint8_t dir);

struct Leg {
  char line[10];
  char type[14];
  char dest[24];
  char from[32];
  char to[32];
  char pl[8];
  uint32_t dp, ap;   // geplante Abfahrt/Ankunft (Unix-Sekunden UTC)
  int16_t dd, ad;    // Verspätung Minuten oder DELAY_NULL
  bool rt, cx;       // Echtzeit vorhanden, Ausfall
  uint8_t walk;      // Fußweg-Minuten vor diesem Leg
};

struct Conn {
  char cid[80];
  uint8_t dir;
  uint8_t n;         // Anzahl Fahrzeug-Legs
  Leg legs[MAX_LEGS];
  void buildCid();   // "S2@1764563820|791@1764565200"
  uint32_t arrivalReal() const;
};

// Eine Logzeile ohne abschließendes '\n'
typedef void (*EmitFn)(const char *line, void *ctx);

class Tracker {
 public:
  Tracker(EmitFn emit, void *ctx, bool logChanges, uint16_t finAfterArrMin, uint16_t finUnseenMin);
  // Neue Beobachtung einer Verbindung einpflegen
  void observe(const Conn &c, uint32_t now);
  // Abgeschlossene Verbindungen loggen und freigeben
  void sweep(uint32_t now);
  // Alles Offene als abgeschlossen loggen (z.B. Ende des Tages)
  void flushAll(uint32_t now);
  int active() const;

  // Logzeile formatieren; liefert Länge (0 bei zu kleinem Puffer)
  static size_t formatLeg(char *buf, size_t len, const Conn &c, int leg, uint32_t ts, bool fin);
  static size_t formatEvent(char *buf, size_t len, uint32_t ts, const char *ev, const char *msg);

 private:
  struct Slot {
    bool used;
    Conn c;
    uint32_t firstSeen, lastSeen;
    int16_t wdd[MAX_LEGS], wad[MAX_LEGS];
    bool wcx[MAX_LEGS], wrt[MAX_LEGS], written[MAX_LEGS];
    char wpl[MAX_LEGS][8];
  };
  Slot slots_[MAX_CONN];
  EmitFn emit_;
  void *ctx_;
  bool logChanges_;
  uint32_t finArr_, finUnseen_;
  void emitLeg(Slot &s, int leg, uint32_t ts, bool fin);
  void finalize(Slot &s, uint32_t now);
};
