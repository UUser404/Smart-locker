#include "../../src/rental_display.h"
#include <cassert>
#include <cstdio>

int main() {
  RentalDisplay r;
  assert(!r.shouldCheck(1, 0, true, true)); // idle switch
  r.unlock(1);
  assert(!r.shouldCheck(1, 2, true, true)); // not closed yet
  assert(!r.shouldCheck(2, 10, true, false)); // same URL
  assert(r.shouldCheck(2, 20, true, true));
  r.confirm(false); // occupied / continue
  assert(r.generation == 0);
  assert(!r.shouldCheck(2, 30, true, true));

  r.unlock(2);
  assert(!r.shouldCheck(3, 50, true, false));
  assert(r.shouldCheck(3, 70, true, true)); // failed GET, retry
  assert(r.shouldCheck(3, 90, true, true));
  assert(settleDelay(90, r.closedAt) == 460);
  assert(settleDelay(550, r.closedAt) == 0);
  assert(settleDelay(700, r.closedAt) == 0);
  r.confirm(true);
  assert(!r.shouldCheck(3, 700, true, true));
  r.confirm(true);
  assert(r.generation == 1);
  r.unlock(3);
  assert(!r.shouldCheck(4, 900, false, true)); // reopened / energized
  r.unlock(4);
  assert(!r.shouldCheck(5, 1000, true, false));
  assert(!r.shouldCheck(5, 16000, true, true)); // timeout
  r.unlock(5);
  assert(!r.shouldCheck(7, 17000, true, true)); // extra switch cycle
  r.unlock(7);
  assert(r.shouldCheck(8, UINT32_MAX - 99, true, true));
  assert(settleDelay(100, r.closedAt) == 300);
  r.confirm(true);
  assert(r.generation == 2);
  puts("Rental display tests passed");
}
