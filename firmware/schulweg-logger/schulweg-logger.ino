// Schulweg-Logger für NodeMCU ESP8266
// Zeichnet an Schultagen die Echtzeit-Verspätungen der Verbindungen
// Dachau Bahnhof <-> Weichs, Realschule auf und speichert sie im Flash.
// Auslesen per WLAN: http://schulweg.local/log  (Format: docs/log-format.md)

#include <ESP8266WiFi.h>
#include <ESP8266WiFiMulti.h>
#include <ESP8266WebServer.h>
#include <ESP8266HTTPUpdateServer.h>
#include <ESP8266mDNS.h>
#include <ESP8266HTTPClient.h>
#include <WiFiClientSecureBearSSL.h>
#include <LittleFS.h>
#include <ArduinoJson.h>
#include <time.h>

#include "config.h"
#if __has_include("secrets.h")
#include "secrets.h"
#endif
#ifndef WIFI_SSID
#error "WLAN fehlt: secrets.example.h nach secrets.h kopieren und ausfuellen (oder -DWIFI_SSID=... setzen)"
#endif
#ifndef WIFI_PASS
#define WIFI_PASS ""
#endif
#ifndef WIFI_SSID2
#define WIFI_SSID2 ""
#endif
#ifndef WIFI_PASS2
#define WIFI_PASS2 ""
#endif
#ifndef OTA_USER
#define OTA_USER "admin"
#endif
#ifndef OTA_PASS
#define OTA_PASS "schulweg"
#endif

#include "timeutil.h"
#include "schoolcal.h"
#include "tracker.h"
#include "mvg.h"
#include "logstore.h"

// ---------------------------------------------------------------
struct Window {
  uint8_t dir;
  uint16_t start, end;   // Minuten ab Mitternacht
  const char *from, *to;
};
static const Window WINDOWS[] = {
    {DIR_HIN, WIN_HIN_START, WIN_HIN_END, STOP_HOME_ID, STOP_SCHOOL_ID},
    {DIR_RUECK, WIN_RUECK_START, WIN_RUECK_END, STOP_SCHOOL_ID, STOP_HOME_ID},
};
static const int N_WINDOWS = sizeof(WINDOWS) / sizeof(WINDOWS[0]);

// Steht hier oben, weil PlatformIO/Arduino Funktionsprototypen an den
// Anfang der .ino-Datei setzt.
typedef void (*ConnFn)(const Conn &c, void *ctx);

ESP8266WiFiMulti wifiMulti;
ESP8266WebServer server(80);
ESP8266HTTPUpdateServer updater;

static void emitLine(const char *line, void *) {
  if (!logstore::append(line)) Serial.println(F("Log: Schreiben fehlgeschlagen"));
  Serial.println(line);
}
Tracker tracker(emitLine, nullptr, LOG_CHANGES, FINALIZE_AFTER_ARRIVAL_MIN, FINALIZE_UNSEEN_MIN);

// Laufzeitstatus
static bool timeValid = false, bootLogged = false;
static uint32_t lastPoll[N_WINDOWS] = {0};
static uint32_t lastOk = 0, lastErrAt = 0, polls = 0, pollErrors = 0;
static bool errLogged = false;
static char lastErr[64] = "";
static int8_t activeWindow = -1;
static int lastConnCount = 0;

// ---------------------------------------------------------------
// Zeit
static uint32_t nowUtc() { return (uint32_t)time(nullptr); }

static bool localTm(uint32_t t, struct tm &out) {
  time_t tt = (time_t)t;
  return localtime_r(&tt, &out) != nullptr;
}

static bool todayIsSchoolDay(const struct tm &lt) {
  return schoolcal::isSchoolDay(lt.tm_year + 1900, lt.tm_mon + 1, lt.tm_mday);
}

static int currentWindow(uint32_t now) {
  struct tm lt;
  if (!localTm(now, lt) || !todayIsSchoolDay(lt)) return -1;
  int minute = lt.tm_hour * 60 + lt.tm_min;
  for (int i = 0; i < N_WINDOWS; i++)
    if (minute >= WINDOWS[i].start && minute < WINDOWS[i].end + WIN_TAIL_MIN) return i;
  return -1;
}

// Geplante Abfahrt des ersten Fahrzeugs heute im Fenster?
static bool inWindow(const Window &w, uint32_t dp, uint32_t now) {
  struct tm a, b;
  if (!localTm(dp, a) || !localTm(now, b)) return false;
  if (a.tm_yday != b.tm_yday || a.tm_year != b.tm_year) return false;
  int m = a.tm_hour * 60 + a.tm_min;
  return m >= w.start && m <= w.end;
}

// ---------------------------------------------------------------
// Ereignisse ins Log
static void logEvent(const char *ev, const char *msg) {
  char buf[200];
  if (Tracker::formatEvent(buf, sizeof buf, nowUtc(), ev, msg)) emitLine(buf, nullptr);
}

static void setError(const char *msg) {
  strlcpy(lastErr, msg, sizeof lastErr);
  lastErrAt = nowUtc();
  pollErrors++;
  Serial.printf("Fehler: %s\n", msg);
  if (!errLogged) {  // nur der erste Fehler einer Serie kommt ins Log
    logEvent("err", msg);
    errLogged = true;
  }
}

// ---------------------------------------------------------------
// MVG-Abfrage
static int8_t mflnOk = -1;  // unterstützt der Server kleinere TLS-Puffer?

static bool fetchRoutes(const Window &w, uint32_t at, ConnFn fn, void *ctx) {
  if (WiFi.status() != WL_CONNECTED) { setError("kein WLAN"); return false; }
  static char url[320];
  mvg::routesUrl(url, sizeof url, w.from, w.to, at, TRANSPORT_TYPES);

  std::unique_ptr<BearSSL::WiFiClientSecure> client(new BearSSL::WiFiClientSecure);
  client->setInsecure();  // nur lesende Abfrage öffentlicher Fahrplandaten
  if (mflnOk < 0) mflnOk = client->probeMaxFragmentLength("www.mvg.de", 443, 4096) ? 1 : 0;
  if (mflnOk == 1) client->setBufferSizes(4096, 1024);
  else client->setBufferSizes(16384, 1024);
  client->setTimeout(15000);

  HTTPClient http;
  http.useHTTP10(true);  // kein Chunked-Encoding, damit der Stream direkt lesbar ist
  http.setTimeout(15000);
  http.setUserAgent(F("schulweg-logger/" FW_VERSION));
  if (!http.begin(*client, url)) { setError("http.begin"); return false; }
  http.addHeader(F("Accept"), F("application/json"));
  int code = http.GET();
  if (code != HTTP_CODE_OK) {
    char m[48];
    snprintf(m, sizeof m, "HTTP %d", code);
    http.end();
    setError(m);
    return false;
  }

  JsonDocument filter;
  mvg::buildFilter(filter);
  JsonDocument doc;
  DeserializationError e = deserializeJson(doc, http.getStream(), DeserializationOption::Filter(filter));
  http.end();
  if (e) {
    char m[48];
    snprintf(m, sizeof m, "JSON %s", e.c_str());
    setError(m);
    return false;
  }
  JsonArrayConst arr = doc.as<JsonArrayConst>();
  static Conn c;  // nicht auf den kleinen Stack (4 KB)
  int n = 0;
  for (JsonObjectConst o : arr) {
    if (mvg::parseConnection(o, w.dir, c)) { fn(c, ctx); n++; }
  }
  lastConnCount = n;
  return true;
}

struct PollCtx { const Window *w; uint32_t now; int used; };
static void onPollConn(const Conn &c, void *p) {
  PollCtx *pc = (PollCtx *)p;
  if (!inWindow(*pc->w, c.legs[0].dp, pc->now)) return;
  tracker.observe(c, pc->now);
  pc->used++;
}

static void poll(int wi) {
  const Window &w = WINDOWS[wi];
  uint32_t now = nowUtc();
  lastPoll[wi] = now;
  polls++;
  if (STATUS_LED_PIN >= 0) digitalWrite(STATUS_LED_PIN, LOW);
  PollCtx ctx{&w, now, 0};
  bool ok = fetchRoutes(w, now - QUERY_BACK_MIN * 60, onPollConn, &ctx);
  if (STATUS_LED_PIN >= 0) digitalWrite(STATUS_LED_PIN, HIGH);
  if (ok) {
    lastOk = now;
    if (errLogged) logEvent("ok", nullptr);
    errLogged = false;
    lastErr[0] = 0;
  }
  Serial.printf("Abfrage %s: %s, %d im Fenster, %d verfolgt, Heap %u\n", dirName(w.dir),
                ok ? "ok" : lastErr, ctx.used, tracker.active(), ESP.getFreeHeap());
}

// ---------------------------------------------------------------
// Ferienliste
static String ferienText;
static void loadFerien() {
  File f = LittleFS.open("/ferien.txt", "r");
  if (f) { ferienText = f.readString(); f.close(); }
  if (!f || schoolcal::loadRanges(ferienText.c_str()) < 0) {
    ferienText = DEFAULT_FERIEN;
    schoolcal::loadRanges(ferienText.c_str());
  }
}

// ---------------------------------------------------------------
// Webserver
static bool sendChunk(const char *d, size_t n, void *) {
  if (!server.client().connected()) return false;
  server.sendContent(d, n);
  return true;
}

static void addStatus(JsonDocument &j) {
  uint32_t now = nowUtc();
  j["fw"] = FW_VERSION;
  j["time"] = timeValid ? now : 0;
  char iso[32];
  formatIsoUtc(now, iso, sizeof iso);
  j["time_iso"] = timeValid ? iso : "";
  j["uptime"] = millis() / 1000;
  j["bytes"] = logstore::bytes();
  j["records"] = logstore::records();
  j["segments"] = logstore::segments();
  j["fs_total"] = logstore::fsTotal();
  j["fs_used"] = logstore::fsUsed();
  j["free"] = logstore::fsTotal() - logstore::fsUsed();
  j["dropped_segments"] = logstore::dropped();
  j["wifi"] = WiFi.SSID();
  j["rssi"] = WiFi.RSSI();
  j["ip"] = WiFi.localIP().toString();
  j["heap"] = ESP.getFreeHeap();
  struct tm lt;
  bool school = timeValid && localTm(now, lt) && todayIsSchoolDay(lt);
  j["schoolday"] = school;
  j["recording"] = activeWindow >= 0;
  j["window"] = activeWindow >= 0 ? dirName(WINDOWS[activeWindow].dir) : "";
  j["tracked"] = tracker.active();
  j["polls"] = polls;
  j["poll_errors"] = pollErrors;
  j["last_ok"] = lastOk;
  j["last_err"] = lastErr;
  j["last_err_at"] = lastErrAt;
  j["ferien_ranges"] = schoolcal::rangeCount();
}

static void handleStatus() {
  JsonDocument j;
  addStatus(j);
  String out;
  serializeJson(j, out);
  server.send(200, F("application/json"), out);
}

static void handleLog() {
  uint32_t since = server.hasArg("since") ? strtoul(server.arg("since").c_str(), nullptr, 10) : 0;
  server.setContentLength(CONTENT_LENGTH_UNKNOWN);
  server.sendHeader(F("Cache-Control"), F("no-store"));
  server.send(200, F("text/plain; charset=utf-8"), "");
  logstore::dump(since, sendChunk, nullptr);
  server.sendContent("");  // Ende der Chunks
}

static void handleClear() {
  // Offene Verbindungen bleiben im Speicher und werden nach dem Löschen
  // ganz normal abgeschlossen und geloggt.
  logstore::clear();
  logEvent("clear", nullptr);
  server.send(200, F("application/json"), F("{\"ok\":true}"));
}

static void handleFerienGet() { server.send(200, F("text/plain; charset=utf-8"), ferienText); }

static void handleFerienPost() {
  String body = server.arg("plain");
  int n = schoolcal::loadRanges(body.c_str());
  if (n < 0) {
    schoolcal::loadRanges(ferienText.c_str());
    server.send(400, F("text/plain; charset=utf-8"), F("Syntaxfehler, Liste unveraendert\n"));
    return;
  }
  File f = LittleFS.open("/ferien.txt", "w");
  if (f) { f.print(body); f.close(); }
  ferienText = body;
  server.send(200, F("text/plain; charset=utf-8"), String(n) + " Zeitraeume gespeichert\n");
}

// Testabfrage ohne Log: /test?dir=hin|rueck
struct TestCtx { JsonArray arr; };
static void onTestConn(const Conn &c, void *p) {
  JsonObject o = ((TestCtx *)p)->arr.add<JsonObject>();
  o["cid"] = c.cid;
  JsonArray legs = o["legs"].to<JsonArray>();
  for (int i = 0; i < c.n; i++) {
    static char buf[512];
    if (Tracker::formatLeg(buf, sizeof buf, c, i, nowUtc(), false)) legs.add(serialized(String(buf)));
  }
}
static void handleTest() {
  int wi = server.arg("dir") == "rueck" ? 1 : 0;
  JsonDocument j;
  TestCtx ctx{j["connections"].to<JsonArray>()};
  bool ok = fetchRoutes(WINDOWS[wi], nowUtc(), onTestConn, &ctx);
  j["ok"] = ok;
  if (!ok) j["error"] = lastErr;
  String out;
  serializeJson(j, out);
  server.send(ok ? 200 : 502, F("application/json"), out);
}

static void handleRoot() {
  String s = F("<!doctype html><meta charset=utf-8><meta name=viewport content='width=device-width'>"
               "<title>Schulweg-Logger</title><body style='font-family:sans-serif;max-width:40em;margin:1em auto;padding:0 1em'>"
               "<h1>Schulweg-Logger</h1><pre id=s>…</pre><p>"
               "<a href=/log>Log (JSON Lines)</a> · <a href=/status>Status</a> · "
               "<a href=/test?dir=hin>Test hin</a> · <a href=/test?dir=rueck>Test rück</a> · "
               "<a href=/ferien>Ferien</a> · <a href=/update>Firmware-Update</a></p>"
               "<script>fetch('/status').then(r=>r.json()).then(j=>s.textContent=JSON.stringify(j,null,1))</script>");
  server.send(200, F("text/html; charset=utf-8"), s);
}

static void setupWeb() {
  server.on("/", HTTP_GET, handleRoot);
  server.on("/status", HTTP_GET, handleStatus);
  server.on("/log", HTTP_GET, handleLog);
  server.on("/clear", HTTP_POST, handleClear);
  server.on("/ferien", HTTP_GET, handleFerienGet);
  server.on("/ferien", HTTP_POST, handleFerienPost);
  server.on("/test", HTTP_GET, handleTest);
  server.onNotFound([] { server.send(404, F("text/plain"), F("nicht gefunden\n")); });
  updater.setup(&server, "/update", OTA_USER, OTA_PASS);
  server.begin();
}

// ---------------------------------------------------------------
// Serielle Befehle (115200 Baud): status, log, clear, help
static void handleSerial() {
  static String cmd;
  while (Serial.available()) {
    char ch = Serial.read();
    if (ch != '\n' && ch != '\r') { if (cmd.length() < 32) cmd += ch; continue; }
    cmd.trim();
    if (cmd == "status") {
      JsonDocument j;
      addStatus(j);
      serializeJsonPretty(j, Serial);
      Serial.println();
    } else if (cmd == "log") {
      Serial.println(F("--- LOG BEGIN ---"));
      logstore::dump(0, [](const char *d, size_t n, void *) { Serial.write(d, n); return true; }, nullptr);
      Serial.println(F("--- LOG END ---"));
    } else if (cmd == "clear") {
      logstore::clear();
      Serial.println(F("Log geloescht"));
    } else if (cmd.length()) {
      Serial.println(F("Befehle: status, log, clear"));
    }
    cmd = "";
  }
}

// ---------------------------------------------------------------
void setup() {
  Serial.begin(115200);
  delay(200);
  Serial.printf("\nSchulweg-Logger %s\n", FW_VERSION);
  if (STATUS_LED_PIN >= 0) { pinMode(STATUS_LED_PIN, OUTPUT); digitalWrite(STATUS_LED_PIN, HIGH); }

  if (!logstore::begin()) Serial.println(F("LittleFS nicht verfuegbar!"));
  Serial.printf("Log: %u Zeilen, %u Bytes\n", logstore::records(), logstore::bytes());
  loadFerien();

  WiFi.mode(WIFI_STA);
  WiFi.hostname(HOSTNAME);
  WiFi.persistent(false);
  WiFi.setAutoReconnect(true);
  wifiMulti.addAP(WIFI_SSID, WIFI_PASS);
  if (strlen(WIFI_SSID2)) wifiMulti.addAP(WIFI_SSID2, WIFI_PASS2);

  configTime(TZ_INFO, NTP_SERVER_1, NTP_SERVER_2);
  setupWeb();
}

void loop() {
  static bool wasConnected = false;
  static uint32_t lastTick = 0;

  bool connected = wifiMulti.run(5000) == WL_CONNECTED;
  if (connected && !wasConnected) {
    Serial.printf("WLAN %s, IP %s\n", WiFi.SSID().c_str(), WiFi.localIP().toString().c_str());
    MDNS.end();
    if (MDNS.begin(HOSTNAME)) {
      MDNS.addService("http", "tcp", 80);
      MDNS.addService("schulweg", "tcp", 80);
    }
  }
  wasConnected = connected;

  server.handleClient();
  MDNS.update();
  handleSerial();

  if (millis() - lastTick < 1000) return;
  lastTick = millis();

  uint32_t now = nowUtc();
  if (!timeValid && now > 1700000000UL) {
    timeValid = true;
    Serial.println(F("Zeit per NTP gestellt"));
  }
  if (!timeValid) return;
  if (!bootLogged) {
    logEvent("boot", ESP.getResetReason().c_str());
    bootLogged = true;
  }

  activeWindow = currentWindow(now);
  if (activeWindow >= 0 && connected && now - lastPoll[activeWindow] >= POLL_INTERVAL_S) poll(activeWindow);
  tracker.sweep(now);
}
