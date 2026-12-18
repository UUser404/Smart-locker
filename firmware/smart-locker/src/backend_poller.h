#ifndef BACKEND_POLLER_H
#define BACKEND_POLLER_H

#include "config.h"
#include <Arduino.h>
#include <ArduinoJson.h>

struct PollResult {
  bool success;
  int httpCode;
  bool hasCommand[NUM_LOCKERS];
  unsigned long validMs[NUM_LOCKERS] = {};
  String commandId[NUM_LOCKERS];
  String qrTokens[NUM_LOCKERS];
  bool operatingOpen[NUM_LOCKERS];
  String nextOpenAt[NUM_LOCKERS];
};

// Kirim state locker + terima commands + qr_tokens
// lockers: array state per locker (door_open, solenoid_on)
PollResult backend_sync(const bool doorOpen[NUM_LOCKERS],
                        const bool solenoidOn[NUM_LOCKERS], const String ack[NUM_LOCKERS]);

#endif
// Return false on transport errors, expired tokens or malformed responses.
bool backend_locker_empty(const String &qrUrl, bool &empty);
