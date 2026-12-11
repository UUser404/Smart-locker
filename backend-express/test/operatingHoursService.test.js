const test = require("node:test");
const assert = require("node:assert/strict");
const {
    createTwentyFourHourSchedule,
    normalizeSchedule,
    evaluateSchedule,
} = require("../src/services/operatingHoursService");

function customSchedule() {
    const rules = Array.from({ length: 7 }, (_, dayOfWeek) => ({
        dayOfWeek,
        enabled: dayOfWeek >= 1 && dayOfWeek <= 5,
        openMinute: 8 * 60,
        closeMinute: 17 * 60,
        crossesMidnight: false,
    }));
    return normalizeSchedule({ mode: "custom", rules });
}

test("24/7 schedules are open at every time", () => {
    const status = evaluateSchedule(
        createTwentyFourHourSchedule(),
        new Date("2026-12-13T17:00:00Z"),
    );
    assert.deepEqual(status, {
        mode: "open",
        timezone: "Asia/Jakarta",
        next_open_at: null,
    });
});

test("custom schedule uses Asia/Jakarta and returns next opening", () => {
    const status = evaluateSchedule(
        customSchedule(),
        new Date("2026-12-13T17:00:00Z"),
    );
    assert.equal(status.mode, "closed");
    assert.equal(status.next_open_at, "2026-12-14T01:00:00.000Z");
});

test("overnight schedule remains open after midnight", () => {
    const rules = Array.from({ length: 7 }, (_, dayOfWeek) => ({
        dayOfWeek,
        enabled: dayOfWeek === 1,
        openMinute: 20 * 60,
        closeMinute: 2 * 60,
        crossesMidnight: true,
    }));
    const schedule = normalizeSchedule({ mode: "custom", rules });
    const status = evaluateSchedule(
        schedule,
        new Date("2026-12-07T18:00:00Z"),
    );
    assert.equal(status.mode, "open");
    assert.equal(status.next_open_at, null);
});

test("invalid overlapping or malformed rule sets are rejected", () => {
    const rules = Array.from({ length: 7 }, (_, dayOfWeek) => ({
        dayOfWeek,
        enabled: true,
        openMinute: 17 * 60,
        closeMinute: 8 * 60,
        crossesMidnight: false,
    }));

    assert.throws(
        () => normalizeSchedule({ mode: "custom", rules }),
        /OPERATING_HOURS_RULES_INVALID/,
    );
});

test("overnight rules cannot overlap the next day's schedule", () => {
    const rules = Array.from({ length: 7 }, (_, dayOfWeek) => ({
        dayOfWeek,
        enabled: dayOfWeek === 1 || dayOfWeek === 2,
        openMinute: dayOfWeek === 1 ? 20 * 60 : 1 * 60,
        closeMinute: dayOfWeek === 1 ? 2 * 60 : 3 * 60,
        crossesMidnight: dayOfWeek === 1,
    }));

    assert.throws(
        () => normalizeSchedule({ mode: "custom", rules }),
        /OPERATING_HOURS_RULES_INVALID/,
    );
});
