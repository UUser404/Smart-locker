#include "backend_poller.h"
#include "config.h"
#include "door_sensor.h"
#include "lock_control.h"
#include "tft_render.h"
#include "wifi_client.h"
#include <Arduino.h>
#include <WiFi.h>
#include <esp_mac.h>
#include <esp_task_wdt.h>

#include <Preferences.h>

#include "door_cycle.h"
#include "rental_display.h"
static TaskHandle_t networkTask;
static QueueHandle_t unlockQueue;
static SemaphoreHandle_t displayMutex;
static TaskHandle_t displayTask;
static Preferences history;
static String ack[NUM_LOCKERS];
static portMUX_TYPE guard = portMUX_INITIALIZER_UNLOCKED;

static Hardware state[NUM_LOCKERS] = {};
static PollResult latest;
static uint32_t resetGeneration = 0, resetClosedAt = 0;
static uint32_t closeCount[NUM_LOCKERS];

static void runHardware(void *) {
  uint32_t started[NUM_LOCKERS] = {};
  esp_task_wdt_add(nullptr);
  while (true) {
    esp_task_wdt_reset();
    int idx;
    while (xQueueReceive(unlockQueue, &idx, 0) == pdTRUE) {
      if (!lock_is_unlocked(idx) && !state[idx].open) {
        started[idx] = millis();
        lock_open(idx);
        Serial.printf("[%lu] Relay %d ON\n", (unsigned long)started[idx], idx);
      }
    }
    for (int i = 0; i < ACTIVE_LOCKERS; ++i) {
#if ENABLE_DOOR_SENSOR
      int edge = door_check_transition(i);
#else
      int edge = 0;
#endif
      if (shouldRelock(lock_is_unlocked(i), edge, millis(), started[i])) {
        lock_lock(i);
        Serial.printf("[%lu] Relay %d OFF setelah %lu ms\n", millis(), i, millis()-started[i]);
      }
      bool on = lock_is_unlocked(i);
      portENTER_CRITICAL(&guard);
      state[i].on = on;
      if (edge) {
        state[i].open = edge == 1;
        ++state[i].transitions;
        if (edge == -1) ++state[i].closes;
      }
      portEXIT_CRITICAL(&guard);
      if (edge) {
        xTaskNotifyGive(networkTask);
        Serial.printf("[%lu] [Door] Locker %d: %s\n", millis(), i,
                      edge == 1 ? "TERBUKA" : "TERTUTUP");
      }
    }
    vTaskDelay(pdMS_TO_TICKS(10));
  }
}

String lastRenderedToken[NUM_LOCKERS]; // token terbaru dari backend
String lastDrawnToken[NUM_LOCKERS];    // token yang sudah tergambar di TFT
String lastRenderedNextOpen[NUM_LOCKERS];
bool operatingClosedRendered[NUM_LOCKERS] = {false};
bool redrawDisplay[NUM_LOCKERS] = {false};

int nextTftToRender = 0;
static void render(const PollResult &sync) {
  // Update token terbaru
  // ============================================================
  for (int i = 0; i < ACTIVE_LOCKERS; i++)
  {
    if (sync.qrTokens[i].length() > 0 &&
        sync.qrTokens[i] != lastRenderedToken[i])
    {
      Serial.printf("[QR] Locker %d: URL baru\n", i);
      lastRenderedToken[i] = sync.qrTokens[i];
    }
  }

#if ENABLE_TFT
  for (int i = 0; i < ACTIVE_LOCKERS; i++)
  {
    if (redrawDisplay[i])
    {
      // A door edge only invalidates the image. Never pulse RES here.
      if (sync.operatingOpen[i] && !sync.qrTokens[i].length())
        continue;
      Serial.printf("[TFT] Locker %d: redraw tanpa reset\n", i);
      lastDrawnToken[i] = "";
      operatingClosedRendered[i] = false;
      redrawDisplay[i] = false;
    }
    if (!sync.operatingOpen[i])
    {
      if (!operatingClosedRendered[i] ||
          sync.nextOpenAt[i] != lastRenderedNextOpen[i])
      {
        tft_render_operating_closed(i, sync.nextOpenAt[i].c_str());
        lastRenderedNextOpen[i] = sync.nextOpenAt[i];
        operatingClosedRendered[i] = true;
        lastDrawnToken[i] = "";
      }
      continue;
    }

    if (operatingClosedRendered[i])
    {
      operatingClosedRendered[i] = false;
      lastRenderedNextOpen[i] = "";
      lastDrawnToken[i] = "";
    }
  }

  // Gambar ulang saat token berubah atau cache tampilan dibatalkan,
  // maksimal 1 TFT per siklus sync supaya loop tidak lama terblokir.
  for (int n = 0; n < ACTIVE_LOCKERS; n++)
  {
    int idx = (nextTftToRender + n) % ACTIVE_LOCKERS;
    if (!sync.operatingOpen[idx] || redrawDisplay[idx])
      continue;
    if (lastRenderedToken[idx].length() > 0 &&
        lastRenderedToken[idx] != lastDrawnToken[idx])
    {
      if (tft_render_qr(idx, lastRenderedToken[idx].c_str()))
        lastDrawnToken[idx] = lastRenderedToken[idx];
      nextTftToRender = (idx + 1) % ACTIVE_LOCKERS;
      break;
    }
  }
#endif
}

// Only the display task touches the panel after setup.
static bool manualResetRequested() {
  static const char command[] = "TFT_RESET";
  static size_t matched = 0;
  while (Serial.available()) {
    const int c = Serial.read();
    if (c == '\r' || c == '\n') {
      bool complete = matched == sizeof(command) - 1;
      matched = 0;
      if (complete) return true;
    } else if (matched < sizeof(command) - 1 && c == command[matched]) {
      ++matched;
    } else {
      matched = sizeof(command);
    }
  }
  return false;
}

static void runDisplay(void *) {
  uint32_t handled = 0;
  uint32_t seen[NUM_LOCKERS] = {};
  while (true) {
    bool updated = ulTaskNotifyTake(pdTRUE, pdMS_TO_TICKS(100)) > 0;
    bool reset = manualResetRequested();
    if (!updated && !reset) continue;
    xSemaphoreTake(displayMutex, portMAX_DELAY);
    PollResult frame = latest;
    for (int i = 0; i < ACTIVE_LOCKERS; ++i) {
      if (seen[i] != closeCount[i]) redrawDisplay[i] = true;
      seen[i] = closeCount[i];
    }
    bool automatic = handled != resetGeneration;
    handled = resetGeneration;
    uint32_t closedAt = resetClosedAt;
    xSemaphoreGive(displayMutex);
    if (automatic) {
      uint32_t wait = settleDelay(millis(), closedAt);
      if (wait) vTaskDelay(pdMS_TO_TICKS(wait));
      portENTER_CRITICAL(&guard);
      bool idle = !state[0].on && !state[0].open && state[0].closes == seen[0];
      portEXIT_CRITICAL(&guard);
      automatic = idle && frame.operatingOpen[0] && frame.qrTokens[0].length();
    }
    if ((reset || automatic) && ACTIVE_LOCKERS == 1 && ENABLE_TFT && frame.success) {
      Serial.println(automatic ? "[TFT] Reset ST7789 setelah sewa selesai"
                               : "[TFT] Reset manual ST7789");
      tft_recover(0);
      lastDrawnToken[0] = "";
      operatingClosedRendered[0] = false;
      redrawDisplay[0] = false;
    }
    if (frame.success) render(frame);
  }
}

// SETUP
// ============================================================
void setup()
{
  Serial.begin(115200);
  delay(1000);

  // Pastikan WiFi STA aktif lebih dulu agar MAC address langsung terbaca
  // meskipun wifi_init() belum dijalankan atau gagal konek.
  WiFi.mode(WIFI_STA);

  Serial.println();
  Serial.println("================================");
  Serial.print("MAC Address : ");
  Serial.println(wifi_get_mac());
  Serial.println("Smart Locker Firmware v3.3 (TFT rental recovery)");
  Serial.println("================================");
  Serial.printf("[Sys] Build mode: %s\n", BUILD_MODE == BUILD_MODE_PRODUCTION
                                              ? "PRODUCTION"
                                              : "DEVELOPMENT");
  Serial.printf("[Sys] Active lockers: %d\n", ACTIVE_LOCKERS);

  pinMode(STATUS_LED_PIN, OUTPUT);

  // Pastikan semua relay OFF (terkunci) sebelum urusan WiFi yang bisa lama
  lock_init();

  if (!wifi_init())
  {
    Serial.println("[Sys] WiFi gagal. Restart...");
    delay(3000);
    ESP.restart();
  }

#if ENABLE_DOOR_SENSOR
  door_init();
#endif

#if ENABLE_TFT
  Serial.println("[Sys] Init TFT...");
  tft_init();
#endif

  // Init WDT
  esp_task_wdt_init(WDT_TIMEOUT_SEC, true);
  esp_task_wdt_add(NULL);
  Serial.printf("[Sys] Watchdog aktif: %d detik\n", WDT_TIMEOUT_SEC);


  networkTask = xTaskGetCurrentTaskHandle();
  unlockQueue = xQueueCreate(NUM_LOCKERS, sizeof(int));
  displayMutex = xSemaphoreCreateMutex();
  if (!unlockQueue || !displayMutex || !history.begin("locker", false)) ESP.restart();
  for (int i = 0; i < ACTIVE_LOCKERS; ++i) {
#if ENABLE_DOOR_SENSOR
    state[i].open = door_is_open(i);
#endif
    ack[i] = history.getString(String(i).c_str(), "");
  }
  if (xTaskCreate(runHardware, "relay", 4096, nullptr, 4, nullptr) != pdPASS ||
      xTaskCreate(runDisplay, "tft", 8192, nullptr, 1, &displayTask) != pdPASS)
    ESP.restart();
}

void loop() {
  static unsigned long last = 0;
  static DoorReport report[NUM_LOCKERS];
  static uint32_t closed[NUM_LOCKERS] = {};
  static RentalDisplay recovery;
  static String unlockQr;
  static bool urgent = true;
  esp_task_wdt_reset();
  unsigned long elapsed = millis() - last;
  if (!urgent && elapsed < POLL_INTERVAL_MS)
    ulTaskNotifyTake(pdTRUE, pdMS_TO_TICKS(POLL_INTERVAL_MS - elapsed));
  urgent = false;
  if (!wifi_check_and_reconnect()) return;
  esp_task_wdt_reset();
  last = millis();
  digitalWrite(STATUS_LED_PIN, !digitalRead(STATUS_LED_PIN));
  Hardware sample[NUM_LOCKERS];
  portENTER_CRITICAL(&guard);
  memcpy(sample, state, sizeof(state));
  portEXIT_CRITICAL(&guard);
  bool open[NUM_LOCKERS] = {}, on[NUM_LOCKERS] = {};
  for (int i = 0; i < ACTIVE_LOCKERS; ++i) {
    // Preserve a complete open-close cycle even during a blocking TLS request.
    open[i] = report[i].next(sample[i]);
    on[i] = sample[i].on;
  }
  PollResult sync = backend_sync(open, on, ack);
  Serial.printf("[Sync] %s (%lu ms)\n", sync.success ? "OK" : "gagal", millis()-last);
  if (!sync.success) { delay(250); return; }
  for (int i = 0; i < ACTIVE_LOCKERS; ++i) {
    if (report[i].accept(sample[i], open[i])) urgent = true;
    else if (!open[i]) closed[i] = sample[i].closes;
    if (!sync.hasCommand[i]) continue;
    // Reject a delayed response even if the server was fast when it sent it.
    if (sync.commandId[i].length() && millis() - last >= sync.validMs[i]) continue;
    const String &id = sync.commandId[i];
    if (id.length() && id == ack[i]) continue;
    if (id.length() && !history.putString(String(i).c_str(), id)) continue;
    if (xQueueSend(unlockQueue, &i, pdMS_TO_TICKS(100)) == pdTRUE) {
      if (ACTIVE_LOCKERS == 1 && ENABLE_TFT) {
        recovery.unlock(sample[i].closes);
        unlockQr = sync.qrTokens[i];
      }
      ack[i] = id;
      urgent = true;
    }
  }
  if (recovery.shouldCheck(closed[0], millis(),
                           !open[0] && !on[0] && sync.operatingOpen[0],
                           sync.qrTokens[0].length() && sync.qrTokens[0] != unlockQr)) {
    bool empty = false;
    esp_task_wdt_reset();
    if (backend_locker_empty(sync.qrTokens[0], empty)) {
      recovery.confirm(empty);
      Serial.println(empty ? "[TFT] Backend: empty" : "[TFT] Sewa masih aktif");
    } else {
      Serial.println("[TFT] Status belum terkonfirmasi, tunggu sync berikutnya");
    }
  }
  xSemaphoreTake(displayMutex, portMAX_DELAY);
  resetGeneration = recovery.generation;
  resetClosedAt = recovery.closedAt;
  latest = sync;
  memcpy(closeCount, closed, sizeof(closed));
  xSemaphoreGive(displayMutex);
  xTaskNotifyGive(displayTask);
}
