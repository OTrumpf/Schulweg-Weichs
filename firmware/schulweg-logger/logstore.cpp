#include "logstore.h"
#include <LittleFS.h>
#include "config.h"

namespace logstore {

static uint32_t firstSeg = 0, lastSeg = 0;  // 0 = keine Segmente
static uint32_t totalBytes = 0, totalRecords = 0, droppedSegs = 0;
static uint32_t lastSegBytes = 0;

static String segName(uint32_t i) {
  char b[24];
  snprintf(b, sizeof b, "/log/%08lu.jl", (unsigned long)i);
  return String(b);
}

static uint32_t countLines(File &f) {
  uint32_t n = 0;
  uint8_t buf[256];
  while (f.available()) {
    int r = f.read(buf, sizeof buf);
    if (r <= 0) break;
    for (int i = 0; i < r; i++) n += buf[i] == '\n';
  }
  return n;
}

bool begin() {
  if (!LittleFS.begin()) {
    Serial.println(F("LittleFS: formatiere ..."));
    if (!LittleFS.format() || !LittleFS.begin()) return false;
  }
  LittleFS.mkdir("/log");
  firstSeg = lastSeg = 0;
  totalBytes = totalRecords = 0;
  Dir d = LittleFS.openDir("/log");
  while (d.next()) {
    uint32_t idx = strtoul(d.fileName().c_str(), nullptr, 10);
    if (!idx) continue;
    if (!firstSeg || idx < firstSeg) firstSeg = idx;
    if (idx > lastSeg) lastSeg = idx;
    File f = d.openFile("r");
    totalBytes += f.size();
    totalRecords += countLines(f);
    if (idx == lastSeg) lastSegBytes = f.size();
    f.close();
  }
  if (lastSeg) {
    File f = LittleFS.open(segName(lastSeg), "r");
    lastSegBytes = f ? f.size() : 0;
  }
  return true;
}

static void dropOldest() {
  if (!firstSeg || firstSeg == lastSeg) return;
  String n = segName(firstSeg);
  File f = LittleFS.open(n, "r");
  if (f) {
    totalBytes -= f.size();
    totalRecords -= countLines(f);
    f.close();
  }
  LittleFS.remove(n);
  droppedSegs++;
  firstSeg++;
  // Lücken (z.B. nach manuellem Löschen) überspringen
  while (firstSeg < lastSeg && !LittleFS.exists(segName(firstSeg))) firstSeg++;
}

static void enforceBudget() {
  FSInfo info;
  LittleFS.info(info);
  const uint32_t budget = (uint32_t)((uint64_t)info.totalBytes * LOG_MAX_FS_PERCENT / 100);
  while (firstSeg && firstSeg != lastSeg) {
    LittleFS.info(info);
    if (totalBytes + LOG_SEGMENT_BYTES <= budget && info.usedBytes + 2 * LOG_SEGMENT_BYTES < info.totalBytes) break;
    dropOldest();
  }
}

bool append(const char *line) {
  size_t len = strlen(line);
  if (!lastSeg || lastSegBytes + len + 1 > LOG_SEGMENT_BYTES) {
    lastSeg = lastSeg ? lastSeg + 1 : 1;
    if (!firstSeg) firstSeg = lastSeg;
    lastSegBytes = 0;
    enforceBudget();
  }
  File f = LittleFS.open(segName(lastSeg), "a");
  if (!f) return false;
  size_t w = f.write((const uint8_t *)line, len);
  w += f.write('\n');
  f.close();
  lastSegBytes += w;
  totalBytes += w;
  if (w == len + 1) totalRecords++;
  return w == len + 1;
}

void clear() {
  Dir d = LittleFS.openDir("/log");
  while (d.next()) LittleFS.remove(String("/log/") + d.fileName());
  firstSeg = lastSeg = 0;
  totalBytes = totalRecords = lastSegBytes = 0;
}

static uint32_t lineTs(const char *l) {
  const char *p = strstr(l, "\"ts\":");
  return p ? strtoul(p + 5, nullptr, 10) : 0;
}

void dump(uint32_t since, WriteFn write, void *ctx) {
  if (!firstSeg) return;
  static char line[640];
  for (uint32_t i = firstSeg; i <= lastSeg; i++) {
    File f = LittleFS.open(segName(i), "r");
    if (!f) continue;
    if (!since) {  // ganze Datei in Blöcken
      char buf[512];
      while (f.available()) {
        int r = f.read((uint8_t *)buf, sizeof buf);
        if (r <= 0) break;
        if (!write(buf, r, ctx)) { f.close(); return; }
      }
    } else {       // zeilenweise filtern
      size_t n = 0;
      while (f.available()) {
        int c = f.read();
        if (c < 0) break;
        if (n < sizeof(line) - 2) line[n++] = (char)c;
        if (c == '\n') {
          line[n] = 0;
          if (lineTs(line) >= since && !write(line, n, ctx)) { f.close(); return; }
          n = 0;
        }
      }
    }
    f.close();
    yield();
  }
}

uint32_t bytes() { return totalBytes; }
uint32_t records() { return totalRecords; }
uint32_t segments() { return firstSeg ? lastSeg - firstSeg + 1 : 0; }
uint32_t fsTotal() { FSInfo i; LittleFS.info(i); return i.totalBytes; }
uint32_t fsUsed() { FSInfo i; LittleFS.info(i); return i.usedBytes; }
uint32_t dropped() { return droppedSegs; }

}  // namespace logstore
