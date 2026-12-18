#pragma once
#include <stdint.h>

constexpr uint32_t HOLD_MS = 10000;

inline bool shouldRelock(bool on, int edge, uint32_t now, uint32_t started) {
  return on && (edge == -1 || uint32_t(now - started) >= HOLD_MS);
}

struct Hardware {
  bool open, on;
  uint32_t transitions, closes;
};

// The hardware task can observe both edges during a single HTTP request.
// Only advance the cursor after a successful sync, including on retries.
struct DoorReport {
  bool lastOpen = false;
  uint32_t sent = 0;

  bool next(const Hardware &sample) const {
    if (sample.transitions - sent >= 2 && sample.open == lastOpen)
      return !lastOpen;
    return sample.open;
  }

  bool accept(const Hardware &sample, bool reported) {
    lastOpen = reported;
    const bool pending = reported != sample.open;
    sent = sample.transitions - (pending ? 1u : 0u);
    return pending;
  }
};
