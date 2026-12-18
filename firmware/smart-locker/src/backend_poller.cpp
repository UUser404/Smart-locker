#include "backend_poller.h"
#include "config.h"
#include <HTTPClient.h>
#include <WiFiClientSecure.h>

static WiFiClientSecure client;
static HTTPClient http;

PollResult backend_sync(const bool doorOpen[NUM_LOCKERS],
                        const bool solenoidOn[NUM_LOCKERS], const String ack[NUM_LOCKERS]) {
  PollResult result;
  result.success = false;
  result.httpCode = -1;
  for (int i = 0; i < NUM_LOCKERS; i++) {
    result.hasCommand[i] = false;
    result.qrTokens[i] = "";
    result.operatingOpen[i] = true;
    result.nextOpenAt[i] = "";
  }

  // Build URL
  String url =
      String(BACKEND_BASE_URL) + "/firmware/" + CONTROLLER_ID + "/sync";

  // Build body
  JsonDocument doc;
  JsonArray arr = doc["lockers"].to<JsonArray>();
  for (int i = 0; i < ACTIVE_LOCKERS; i++) {
    JsonObject o = arr.add<JsonObject>();
    o["ack"] = ack[i];
    o["index"] = i;
    o["door_open"] = doorOpen[i];
    o["solenoid_on"] = solenoidOn[i];
  }
  String payload;
  serializeJson(doc, payload);

  // HTTPS
  client.setInsecure();
  client.setHandshakeTimeout(5);

  http.setTimeout(HTTP_TIMEOUT_MS);
  http.setConnectTimeout(4000);
  http.setReuse(true);

  if (!http.begin(client, url)) {
    Serial.println("[Sync] Gagal init HTTP.");
    return result;
  }

  http.addHeader("X-Device-Token", DEVICE_TOKEN);
  http.addHeader("Content-Type", "application/json");

  int httpCode = http.POST(payload);
  result.httpCode = httpCode;

  if (httpCode != 200) {
    if (httpCode > 0) {
      Serial.printf("[Sync] HTTP %d: %s\n", httpCode, http.getString().c_str());
    } else {
      Serial.printf("[Sync] Error: %s\n", http.errorToString(httpCode).c_str());
    }
    client.stop();
    http.end();
    return result;
  }

  String response = http.getString();
  http.end();

  JsonDocument respDoc;
  DeserializationError err = deserializeJson(respDoc, response);
  if (err) {
    Serial.printf("[Sync] JSON parse error: %s\n", err.c_str());
    return result;
  }

  // Parse commands
  JsonArray cmds = respDoc["commands"].as<JsonArray>();
  for (JsonObject cmd : cmds) {
    int idx = cmd["locker_index"] | -1;
    if (idx >= 0 && idx < NUM_LOCKERS) {
      result.hasCommand[idx] = cmd["action"] == "unlock";
      result.validMs[idx] = cmd["valid_ms"] | 15000UL;
      result.commandId[idx] = cmd["command_id"] | "";
    }
  }

  // Parse qr_tokens
  JsonObject tokens = respDoc["qr_tokens"].as<JsonObject>();
  for (int i = 0; i < NUM_LOCKERS; i++) {
    String key = String(i);
    if (tokens[key].is<const char *>()) {
      result.qrTokens[i] = tokens[key].as<const char *>();
    }
  }

  JsonObject operatingHours = respDoc["operating_hours"].as<JsonObject>();
  for (int i = 0; i < NUM_LOCKERS; i++) {
    String key = String(i);
    JsonObject status = operatingHours[key].as<JsonObject>();
    if (status.isNull())
      continue;

    const char *mode = status["mode"] | "open";
    result.operatingOpen[i] = strcmp(mode, "closed") != 0;
    if (status["next_open_at"].is<const char *>()) {
      result.nextOpenAt[i] = status["next_open_at"].as<const char *>();
    }
  }

  result.success = true;
  return result;
}
bool backend_locker_empty(const String &qrUrl, bool &empty) {
  // Reuse the backend TLS connection. Never send a request to a QR-supplied host.
  int query = qrUrl.indexOf("?token=");
  if (query < 1 || query + 7 >= (int)qrUrl.length()) return false;
  int slash = qrUrl.lastIndexOf('/', query);
  if (slash < 0 || slash + 1 == query) return false;
  String id = qrUrl.substring(slash + 1, query);
  String token = qrUrl.substring(query + 7);
  for (const String &part : {id, token}) {
    for (unsigned i = 0; i < part.length(); ++i) {
      char ch = part[i];
      if (!isalnum((unsigned char)ch) && ch != '_' && ch != '-') return false;
    }
  }
  String url = String(BACKEND_BASE_URL) + "/lockers/" + id + "/status?token=" + token;
  if (!http.begin(client, url)) return false;
  http.setTimeout(3000);
  int code = http.GET();
  String body = code == 200 ? http.getString() : String();
  if (code != 200) client.stop();
  http.end();
  http.setTimeout(HTTP_TIMEOUT_MS);
  JsonDocument data;
  if (code != 200 || deserializeJson(data, body) ||
      id != (data["locker_id"] | "") || !data["status"].is<const char *>()) return false;
  empty = data["status"] == "empty";
  return true;
}
