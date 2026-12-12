// Onkyo Control bridge for ESP32.
//
// - Joins your Wi-Fi (first boot: join the "Onkyo-Bridge" network to set it up)
// - Finds the receiver by eISCP UDP broadcast, keeps one TCP link to it
// - Serves the Onkyo Control webapp from LittleFS at http://onkyo-bridge.local
// - WebSocket /ws relays ISCP commands (same protocol as the Dart bridge)
// - GET /api/cmd/PWR01 for shortcuts and automations
// - Optional "Spotify trigger" input: when the Spotify ESP32's amp pin goes
//   high, powers the receiver on and switches to the configured input.

#include <Arduino.h>
#include <ArduinoJson.h>
#include <AsyncTCP.h>
#include <ESPAsyncWebServer.h>
#include <ESPmDNS.h>
#include <LittleFS.h>
#include <Preferences.h>
#include <WiFi.h>
#include <WiFiUdp.h>

#include "eiscp.h"
#include "setup_page.h"
#include "voice.h"
#include "wifi_setup.h"

static AsyncWebServer server(80);
static AsyncWebSocket ws("/ws");
static Preferences prefs;
// Shared state is touched by both the web server task and loop(); guard it.
static SemaphoreHandle_t txLock = xSemaphoreCreateMutex();

// ---- Settings (persisted in NVS) ----
struct Config {
  String receiver;      // Fixed receiver IP; empty = auto-discover.
  String spotifyInput;  // SLI code for the trigger, e.g. "03". Empty = off.
  int triggerPin = 27;  // GPIO wired to the Spotify board's amp pin.
  bool powerOffOnStop = false;  // Standby after Spotify stops for 10 min.
  // Sinric Pro (Alexa / Google Assistant). Empty = voice control off.
  String sinricKey, sinricSecret, sinricDevice;
  int voiceVolumeCap = 60;
} cfg;

static void loadConfig() {
  prefs.begin("bridge", true);
  cfg.receiver = prefs.getString("receiver", "");
  cfg.spotifyInput = prefs.getString("spotify", "");
  cfg.triggerPin = prefs.getInt("pin", 27);
  cfg.powerOffOnStop = prefs.getBool("autooff", false);
  cfg.sinricKey = prefs.getString("sKey", "");
  cfg.sinricSecret = prefs.getString("sSecret", "");
  cfg.sinricDevice = prefs.getString("sDevice", "");
  cfg.voiceVolumeCap = prefs.getInt("vCap", 60);
  prefs.end();
}

static void saveConfig() {
  prefs.begin("bridge", false);
  prefs.putString("receiver", cfg.receiver);
  prefs.putString("spotify", cfg.spotifyInput);
  prefs.putInt("pin", cfg.triggerPin);
  prefs.putBool("autooff", cfg.powerOffOnStop);
  prefs.putString("sKey", cfg.sinricKey);
  prefs.putString("sSecret", cfg.sinricSecret);
  prefs.putString("sDevice", cfg.sinricDevice);
  prefs.putInt("vCap", cfg.voiceVolumeCap);
  prefs.end();
}

// ---- Discovery ----
struct Found { String host, model; };
static std::vector<Found> discovered;

static volatile bool scanRequested = true;  // Scan once at boot.
static uint32_t restartAt = 0;

static void discover(uint32_t waitMs = 1500) {
  WiFiUDP udp;
  if (!udp.begin(0)) return;
  uint8_t pkt[64];
  size_t n = eiscp::encode("ECNQSTN", pkt, sizeof(pkt), 'x');
  IPAddress bcast = WiFi.broadcastIP();
  for (int i = 0; i < 2; i++) {
    udp.beginPacket(bcast, eiscp::kPort);
    udp.write(pkt, n);
    udp.endPacket();
    udp.beginPacket(IPAddress(255, 255, 255, 255), eiscp::kPort);
    udp.write(pkt, n);
    udp.endPacket();
  }
  std::vector<Found> out;
  uint32_t until = millis() + waitMs;
  uint8_t buf[256];
  while ((int32_t)(until - millis()) > 0) {
    int len = udp.parsePacket();
    if (len > 0) {
      len = udp.read(buf, sizeof(buf));
      String host = udp.remoteIP().toString();
      eiscp::Decoder d;
      d.feed(buf, len, [&](const String& m) {
        if (!m.startsWith("ECN")) return;
        String model = m.substring(3, m.indexOf('/'));
        for (auto& f : out) if (f.host == host) return;
        out.push_back({host, model});
      });
    }
    delay(10);
  }
  udp.stop();
  xSemaphoreTake(txLock, portMAX_DELAY);
  discovered = out;
  xSemaphoreGive(txLock);
}

// ---- Receiver link (one shared TCP connection) ----
static AsyncClient* rx = nullptr;
static eiscp::Decoder rxDecoder;
static String rxHost;
static bool rxConnected = false;
static uint32_t nextConnectAt = 0;
static std::vector<String> outbox;  // Commands waiting for the connection.
static std::vector<String> inbox;   // Receiver messages for loop() (voice state).

static void broadcastStatus() {
  JsonDocument j;
  j["connected"] = rxConnected;
  j["host"] = rxHost;
  String s;
  serializeJson(j, s);
  ws.textAll(s);
}

static void sendRaw(const String& cmd) {
  uint8_t pkt[128];
  size_t n = eiscp::encode(cmd, pkt, sizeof(pkt));
  if (n && rx && rxConnected && rx->canSend()) {
    rx->add((const char*)pkt, n);
    rx->send();
  }
}


static void sendToReceiver(const String& cmd) {
  xSemaphoreTake(txLock, portMAX_DELAY);
  if (rxConnected) {
    sendRaw(cmd);
  } else if (outbox.size() < 16) {
    outbox.push_back(cmd);
    nextConnectAt = 0;  // Try now.
  }
  xSemaphoreGive(txLock);
}

static String resolveHost() {
  if (cfg.receiver.length()) return cfg.receiver;
  if (rxHost.length()) return rxHost;
  discover();
  return discovered.empty() ? String() : discovered[0].host;
}

static void connectReceiver() {
  if (rx || WiFi.status() != WL_CONNECTED) return;
  String host = resolveHost();
  if (!host.length()) {
    nextConnectAt = millis() + 10000;
    return;
  }
  rxHost = host;
  rx = new AsyncClient();
  rx->setNoDelay(true);
  rx->onConnect([](void*, AsyncClient*) {
    rxConnected = true;
    Serial.printf("Connected to receiver %s\n", rxHost.c_str());
    broadcastStatus();
    xSemaphoreTake(txLock, portMAX_DELAY);
    for (auto& c : outbox) sendRaw(c);
    outbox.clear();
    xSemaphoreGive(txLock);
  });
  rx->onData([](void*, AsyncClient*, void* data, size_t len) {
    rxDecoder.feed((const uint8_t*)data, len, [](const String& m) {
      ws.textAll(m);
      xSemaphoreTake(txLock, portMAX_DELAY);
      if (inbox.size() < 32) inbox.push_back(m);
      xSemaphoreGive(txLock);
    });
  });
  auto drop = [](void*, AsyncClient* c) {
    rxConnected = false;
    nextConnectAt = millis() + 3000;
    broadcastStatus();
  };
  rx->onDisconnect(drop);
  rx->onError([](void*, AsyncClient*, int8_t err) {
    Serial.printf("Receiver error %d\n", err);
  });
  rx->onTimeout([](void*, AsyncClient* c, uint32_t) { c->close(); });
  if (!rx->connect(host.c_str(), eiscp::kPort)) {
    delete rx;
    rx = nullptr;
    nextConnectAt = millis() + 5000;
  }
}

static void serviceReceiver() {
  // Free a closed client from the main loop (never inside its callbacks).
  if (rx && !rxConnected && rx->disconnected() && millis() > nextConnectAt) {
    delete rx;
    rx = nullptr;
  }
  if (!rx && (int32_t)(millis() - nextConnectAt) >= 0) connectReceiver();
}

// ---- WebSocket ----
static void onWs(AsyncWebSocket*, AsyncWebSocketClient* client, AwsEventType type,
                 void* arg, uint8_t* data, size_t len) {
  if (type == WS_EVT_CONNECT) {
    nextConnectAt = 0;
    return;
  }
  if (type != WS_EVT_DATA) return;
  auto* info = (AwsFrameInfo*)arg;
  if (!info->final || info->index != 0 || info->len != len || info->opcode != WS_TEXT) return;
  String msg((const char*)data, len);
  if (msg.startsWith("{")) {
    // Hello: {"host": "..."} — the bridge uses its own configured receiver,
    // but honours a host the app asks for if none is configured.
    JsonDocument j;
    if (!deserializeJson(j, msg) && j["host"].is<const char*>() && !cfg.receiver.length()) {
      String h = j["host"].as<String>();
      if (h.length() && h != rxHost && rx) rx->close();
      rxHost = h;
    }
    JsonDocument r;
    r["connected"] = rxConnected;
    r["host"] = rxHost;
    String s;
    serializeJson(r, s);
    if (rxConnected) client->text(s);
    // If not connected yet, the status broadcast on connect answers it.
    return;
  }
  if (eiscp::validCommand(msg)) sendToReceiver(msg);
}

// ---- Spotify trigger ----
static bool lastTrigger = false;
static uint32_t triggerChangedAt = 0;
static bool triggerStable = false;

static void serviceTrigger() {
  if (!cfg.spotifyInput.length() || cfg.triggerPin < 0) return;
  bool now = digitalRead(cfg.triggerPin) == HIGH;
  if (now != lastTrigger) {
    lastTrigger = now;
    triggerChangedAt = millis();
  }
  if (now != triggerStable) {
    uint32_t held = millis() - triggerChangedAt;
    if (now && held > 300) {
      triggerStable = true;
      Serial.println("Spotify started: switching receiver");
      sendToReceiver("PWR01");
      sendToReceiver("SLI" + cfg.spotifyInput);
    } else if (!now && held > (cfg.powerOffOnStop ? 600000UL : 300UL)) {
      triggerStable = false;
      if (cfg.powerOffOnStop) sendToReceiver("PWR00");
    }
  }
}

// ---- HTTP ----
static void sendJson(AsyncWebServerRequest* req, JsonDocument& j) {
  String s;
  serializeJson(j, s);
  auto* r = req->beginResponse(200, "application/json", s);
  r->addHeader("Access-Control-Allow-Origin", "*");
  req->send(r);
}

static void setupHttp() {
  ws.onEvent(onWs);
  server.addHandler(&ws);

  // Returns the last scan's results and starts a new scan in the background
  // (the web server task must not block). Call again after ~2 s for fresh results.
  server.on("/api/discover", HTTP_GET, [](AsyncWebServerRequest* req) {
    scanRequested = true;
    JsonDocument j;
    JsonArray a = j.to<JsonArray>();
    xSemaphoreTake(txLock, portMAX_DELAY);
    auto list = discovered;
    xSemaphoreGive(txLock);
    for (auto& f : list) {
      JsonObject o = a.add<JsonObject>();
      o["model"] = f.model;
      o["port"] = eiscp::kPort;
      o["region"] = "";
      o["id"] = "";
      o["host"] = f.host;
    }
    sendJson(req, j);
  });

  server.on("/api/config", HTTP_GET, [](AsyncWebServerRequest* req) {
    JsonDocument j;
    j["receiver"] = cfg.receiver;
    j["connectedTo"] = rxHost;
    j["connected"] = rxConnected;
    j["spotifyInput"] = cfg.spotifyInput;
    j["triggerPin"] = cfg.triggerPin;
    j["powerOffOnStop"] = cfg.powerOffOnStop;
    j["trigger"] = digitalRead(cfg.triggerPin) == HIGH;
    j["sinricKey"] = cfg.sinricKey;
    j["sinricSecretSet"] = cfg.sinricSecret.length() > 0;  // Never echo the secret.
    j["sinricDevice"] = cfg.sinricDevice;
    j["voiceVolumeCap"] = cfg.voiceVolumeCap;
    j["voiceConnected"] = voiceConnected();
    sendJson(req, j);
  });

  server.on("/api/config", HTTP_POST, [](AsyncWebServerRequest* req) {
    if (req->hasParam("receiver", true)) cfg.receiver = req->getParam("receiver", true)->value();
    String oldSpotify = cfg.spotifyInput;
    if (req->hasParam("spotifyInput", true)) cfg.spotifyInput = req->getParam("spotifyInput", true)->value();
    if (req->hasParam("triggerPin", true)) cfg.triggerPin = req->getParam("triggerPin", true)->value().toInt();
    cfg.powerOffOnStop = req->hasParam("powerOffOnStop", true);
    bool voiceChanged = false;
    auto setStr = [&](const char* name, String& field) {
      if (!req->hasParam(name, true)) return;
      String v = req->getParam(name, true)->value();
      v.trim();
      if (v != field) { field = v; voiceChanged = true; }
    };
    setStr("sinricKey", cfg.sinricKey);
    setStr("sinricDevice", cfg.sinricDevice);
    // An empty secret field means "keep the saved one".
    if (req->hasParam("sinricSecret", true) && req->getParam("sinricSecret", true)->value().length()) {
      setStr("sinricSecret", cfg.sinricSecret);
    }
    if (req->hasParam("voiceVolumeCap", true))
      cfg.voiceVolumeCap = constrain(req->getParam("voiceVolumeCap", true)->value().toInt(), 0, 100);
    cfg.receiver.trim();
    cfg.spotifyInput.trim();
    cfg.spotifyInput.toUpperCase();
    saveConfig();
    pinMode(cfg.triggerPin, INPUT_PULLDOWN);
    if (rx) rx->close();
    rxHost = "";
    req->redirect("/setup?saved=1");
    if (cfg.spotifyInput != oldSpotify && cfg.sinricKey.length()) voiceChanged = true;
    if (voiceChanged) restartAt = millis() + 1500;  // Sinric Pro starts once; reboot to apply.
  });

  server.on("/setup", HTTP_GET, [](AsyncWebServerRequest* req) {
    req->send(200, "text/html", kSetupPage);
  });

  // The webapp (gzipped files uploaded with "pio run -t uploadfs").
  server.serveStatic("/", LittleFS, "/").setDefaultFile("index.html").setCacheControl("max-age=600");
  server.onNotFound([](AsyncWebServerRequest* req) {
    // GET /api/cmd/PWR01 -> {"sent":"PWR01"}
    const String prefix = "/api/cmd/";
    if (req->method() == HTTP_GET && req->url().startsWith(prefix)) {
      String cmd = req->url().substring(prefix.length());
      cmd.replace("%20", " ");
      if (!eiscp::validCommand(cmd)) {
        req->send(400, "text/plain", "bad command");
        return;
      }
      sendToReceiver(cmd);
      JsonDocument j;
      j["sent"] = cmd;
      j["connected"] = rxConnected;
      sendJson(req, j);
      return;
    }
    if (req->method() == HTTP_OPTIONS) {
      auto* r = req->beginResponse(204);
      r->addHeader("Access-Control-Allow-Origin", "*");
      req->send(r);
      return;
    }
    if (!LittleFS.exists("/index.html") && !LittleFS.exists("/index.html.gz")) {
      req->redirect("/setup");
      return;
    }
    req->send(404, "text/plain", "Not found");
  });
  server.begin();
}

void setup() {
  Serial.begin(115200);
  loadConfig();
  pinMode(cfg.triggerPin, INPUT_PULLDOWN);
  LittleFS.begin(true);

  WiFi.setHostname("onkyo-bridge");
  if (!connectWifi("Onkyo-Bridge")) ESP.restart();
  WiFi.setSleep(false);  // Lower latency for remote control.

  MDNS.begin("onkyo-bridge");
  MDNS.addService("http", "tcp", 80);
  setupHttp();
  VoiceConfig vcfg;
  vcfg.appKey = cfg.sinricKey;
  vcfg.appSecret = cfg.sinricSecret;
  vcfg.deviceId = cfg.sinricDevice;
  vcfg.spotifyInput = cfg.spotifyInput;
  vcfg.volumeCap = cfg.voiceVolumeCap;
  voiceBegin(vcfg, [](const String& c) { sendToReceiver(c); });
  Serial.printf("Ready: http://onkyo-bridge.local  (http://%s)\n", WiFi.localIP().toString().c_str());
}

void loop() {
  static uint32_t lastScan = 0;
  if (scanRequested || millis() - lastScan > 300000UL) {
    scanRequested = false;
    lastScan = millis();
    discover();
  }
  serviceReceiver();
  serviceTrigger();
  // Hand receiver updates to the voice integration from this task only.
  xSemaphoreTake(txLock, portMAX_DELAY);
  std::vector<String> msgs;
  msgs.swap(inbox);
  xSemaphoreGive(txLock);
  for (auto& m : msgs) voiceOnReceiverMessage(m);
  voiceHandle();
  if (restartAt && (int32_t)(millis() - restartAt) >= 0) ESP.restart();
  ws.cleanupClients();
  if (WiFi.status() != WL_CONNECTED) {
    static uint32_t since = millis();
    if (millis() - since > 60000) ESP.restart();
  }
  delay(5);
}
