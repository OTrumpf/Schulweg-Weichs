// Ringpuffer-Log im Flash (LittleFS): Segmentdateien /log/NNNNNNNN.jl
#pragma once
#include <Arduino.h>

namespace logstore {

bool begin();                       // Dateisystem einhängen, Bestand zählen
bool append(const char *line);      // eine Zeile anhängen ('\n' kommt dazu)
void clear();                       // alles löschen
// Log ausgeben (älteste Zeile zuerst). since > 0: nur Zeilen mit ts >= since.
// write liefert false, wenn der Empfänger abbricht.
typedef bool (*WriteFn)(const char *data, size_t len, void *ctx);
void dump(uint32_t since, WriteFn write, void *ctx);

uint32_t bytes();                   // Größe des Logs
uint32_t records();                 // Anzahl Zeilen
uint32_t segments();
uint32_t fsTotal();
uint32_t fsUsed();
uint32_t dropped();                 // seit Start gelöschte alte Segmente

}  // namespace logstore
