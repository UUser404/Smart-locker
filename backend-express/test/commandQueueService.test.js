const test = require("node:test");
const assert = require("node:assert/strict");
const {
    consumeCommands,
} = require("../src/services/commandQueueService");

function createDb(locker) {
    const updates = [];
    let committed = false;
    const closedSchedule = {
        mode: "custom",
        timezone: "Asia/Jakarta",
        rules: Array.from({ length: 7 }, (_, dayOfWeek) => ({
            dayOfWeek,
            enabled: false,
            openMinute: 8 * 60,
            closeMinute: 17 * 60,
            crossesMidnight: false,
        })),
    };

    const db = {
        collection(name) {
            if (name === "lockers") {
                return {
                    where() {
                        return {
                            async get() {
                                return {
                                    forEach(callback) {
                                        callback({
                                            id: "locker_01",
                                            ref: { id: "locker_01" },
                                            data: () => locker,
                                        });
                                    },
                                };
                            },
                        };
                    },
                };
            }
            if (name === "operating_hours") {
                return {
                    doc(id) {
                        assert.equal(id, "locker_01");
                        return {
                            async get() {
                                return {
                                    exists: true,
                                    data: () => closedSchedule,
                                };
                            },
                        };
                    },
                };
            }
            throw new Error(`Unexpected collection ${name}`);
        },
        batch() {
            return {
                update(ref, data) {
                    updates.push({ ref, data });
                },
                async commit() {
                    committed = true;
                },
            };
        },
    };

    return {
        db,
        updates,
        isCommitted: () => committed,
    };
}

test("outside hours cancel pending unlocks that are not end-session requests", async () => {
    const fake = createDb({
        lockerIndex: 0,
        pendingCommand: "unlock",
        pendingEnd: false,
        currentRentalId: "rental_01",
    });

    const commands = await consumeCommands(fake.db, "esp32_01");

    assert.deepEqual(commands, []);
    assert.deepEqual(fake.updates, [{
        ref: { id: "locker_01" },
        data: { pendingCommand: null },
    }]);
    assert.equal(fake.isCommitted(), true);
});

test("outside hours allow the final unlock for an active rental", async () => {
    const fake = createDb({
        lockerIndex: 0,
        pendingCommand: "unlock",
        pendingEnd: true,
        currentRentalId: "rental_01",
    });

    const commands = await consumeCommands(fake.db, "esp32_01");

    assert.deepEqual(commands, [{
        locker_index: 0,
        action: "unlock",
        pulse_hold: true,
    }]);
    assert.equal(fake.isCommitted(), true);
});

test("outside hours allow an authorized emergency unlock", async () => {
    const fake = createDb({
        lockerIndex: 0,
        pendingCommand: "emergency_unlock",
        pendingEnd: false,
        currentRentalId: "rental_01",
    });

    const commands = await consumeCommands(fake.db, "esp32_01");

    assert.deepEqual(commands, [{
        locker_index: 0,
        action: "unlock",
        pulse_hold: true,
    }]);
    assert.deepEqual(fake.updates, [{
        ref: { id: "locker_01" },
        data: { pendingCommand: null },
    }]);
    assert.equal(fake.isCommitted(), true);
});
