#pragma once
#include <stdint.h>

// One candidate per unlock. Ignore ordinary switch edges and idle rotations.
struct RentalDisplay {
  uint32_t generation = 0;
  uint32_t initialClose = 0;
  uint32_t closedAt = 0;
  bool armed = false;
  bool checking = false;

  void unlock(uint32_t closes) {
    initialClose = closes;
    armed = true;
    checking = false;
  }

  bool shouldCheck(uint32_t closes, uint32_t now, bool idle, bool freshQr) {
    if (!armed || closes == initialClose) return false;
    if (!checking) {
      closedAt = now;
      checking = true;
    }
    if (!idle || closes - initialClose != 1 || now - closedAt >= 15000) {
      armed = false;
      return false;
    }
    return freshQr;
  }

  void confirm(bool empty) {
    if (armed && checking && empty) ++generation;
    armed = false;
  }
};

inline uint32_t settleDelay(uint32_t now, uint32_t closedAt) {
  const uint32_t elapsed = now - closedAt;
  return elapsed < 500 ? 500 - elapsed : 0;
}
