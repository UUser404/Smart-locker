#include "../../src/door_cycle.h"
#include <cassert>
#include <cstdio>

int main() {
  assert(!shouldRelock(false, -1, 0, 0));
  assert(!shouldRelock(true, 1, 9999, 0));
  assert(shouldRelock(true, -1, 50, 0));
  assert(shouldRelock(true, 0, 10000, 0));
  const uint32_t start = UINT32_MAX - 5;
  assert(!shouldRelock(true, 0, 9993, start));
  assert(shouldRelock(true, 0, 9994, start));

  DoorReport report;
  Hardware shut = {false, false, 2, 1};
  assert(report.next(shut));
  assert(report.next(shut)); // request failed, retry open
  assert(report.accept(shut, true));
  assert(!report.next(shut));
  assert(!report.accept(shut, false));
  assert(!report.next(shut)); // holding closed cannot create another edge

  Hardware opened = {true, false, 3, 1};
  assert(report.next(opened));
  assert(!report.accept(opened, true));
  Hardware reopened = {true, false, 5, 2};
  assert(!report.next(reopened));
  assert(report.accept(reopened, false));
  assert(report.next(reopened));
  assert(!report.accept(reopened, true));

  DoorReport rapid;
  assert(rapid.accept(shut, true));
  assert(!rapid.next(opened)); // reopened before close sync was sent
  assert(rapid.accept(opened, false));
  assert(rapid.next(opened));
  std::puts("Door cycle tests passed");
}
