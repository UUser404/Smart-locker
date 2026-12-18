const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const path = require("node:path");
const store = require("../src/services/tokenStoreService");
const { consumeCommands } = require("../src/services/commandQueueService");

test("restart restores frozen QR and ending immediately replaces it", () => {
    const id = "locker-test";
    store.initLocker(id, { status: "occupied", frozen: true });
    const token = store.getLatestToken(id);
    assert.ok(token);
    assert.ok(store.isTokenValid(id, token));
    assert.equal(store.rotate(id), false);
    store.setStatus(id, "empty");
    store.setFrozen(id, false);
    assert.ok(store.getLatestToken(id));
    assert.equal(store.isTokenValid(id, token), false);
});

function fixture(age = 0) {
    const issued = Date.now() - age;
    const cleared = [];
    const device = { ack: "" };
    const doc = { id: "l", ref: "ref", updateTime: 12,
        data: () => ({ lockerIndex: 0, pendingCommand: "unlock",
            unlockedSince: { toMillis: () => issued } }) };
    const db = { batch: () => ({
        update: (...args) => cleared.push(args), commit: async () => {},
    }) };
    const context = { snapshot: [doc], devices: new Map([[0, device]]),
        hours: { 0: { mode: "open" } } };
    return { device, cleared, context, poll: () => consumeCommands(db, "c", context) };
}

test("lost response retries same ID until acknowledged", async () => {
    const f = fixture();
    const first = await f.poll();
    assert.ok(first[0].command_id);
    const [retry] = await f.poll();
    assert.equal(retry.command_id, first[0].command_id);
    assert.ok(retry.valid_ms <= first[0].valid_ms && retry.valid_ms > 0);
    assert.equal(f.cleared.length, 0);
    f.device.ack = first[0].command_id;
    assert.deepEqual(await f.poll(), []);
    assert.deepEqual(f.cleared, [["ref", { pendingCommand: null }, { lastUpdateTime: 12 }]]);
});
test("stale unlock expires and absent devices retain their commands", async () => {
    const f = fixture(16000);
    f.context.devices.clear();
    assert.deepEqual(await f.poll(), []);
    assert.equal(f.cleared.length, 0);
    f.context.devices.set(0, f.device);
    assert.deepEqual(await f.poll(), []);
    assert.equal(f.cleared.length, 1);
});

for (const action of ["end", "continue"]) {
    test("customer double click sends one " + action, async () => {
        const base = path.resolve(__dirname, "../../mprojectapp/web/public");
        const js = fs.readFileSync(path.join(base, "script.js"), "utf8");
        const html = fs.readFileSync(path.join(base, "index.html"), "utf8");
        assert.ok(html.includes('type="submit" value="' + action + '"'));
        const start = js.indexOf('document.getElementById("form-access").addEventListener');
        const source = js.slice(start, js.indexOf("// SESSION PERSISTENCE", start));
        const calls = [], screens = [];
        let submit;
        const form = { dataset: {}, addEventListener: (_, fn) => { submit = fn; } };
        vm.runInNewContext(source, {
            document: { getElementById: id => id === "form-access" ? form : { value: "ABCDEFGH" } },
            state: { lockerId: "l" }, kApiBaseUrl: "/api",
            fetchWithTimeout: async (url, options) => {
                calls.push([url, JSON.parse(options.body)]);
                return { ok: true };
            },
            loadSession: () => null, readResponseJson: async () => ({}),
            showScreen: id => screens.push(id),
        });
        const event = { preventDefault() {}, target: form, submitter: { value: action } };
        await Promise.all([submit(event), submit(event)]);
        assert.deepEqual(calls, [["/api/lockers/l/access", { code: "ABCDEFGH", action }]]);
        assert.deepEqual(screens, [action === "end" ? "screen-session-ending" : "screen-session-active"]);
    });
}

test("sync completes rental and returns a fresh QR on the same close", async t => {
    const { Timestamp } = require("firebase-admin/firestore");
    const id = "demo-close";
    const locker = { controllerId: "c", lockerIndex: 0, status: "occupied",
        currentRentalId: "r", pendingEnd: true, unlockedSince: Timestamp.now() };
    const rental = { status: "pending_end", startedAt: Timestamp.now() };
    const rows = { lockers: locker, rentals: rental };
    const snapshot = { docs: [{ id, updateTime: Timestamp.now(),
        ref: { update: async patch => Object.assign(locker, patch) },
        data: () => ({ ...locker }) }],
        forEach(fn) { this.docs.forEach(fn); } };
    const db = {
        collection(name) {
            return {
                where: () => ({ get: async () => snapshot }),
                doc: () => ({ name, get: async () => ({ exists: false }), set: async () => {} }),
            };
        },
        batch: () => ({}),
        runTransaction: fn => fn({
            get: async ref => ({ data: () => ({ ...rows[ref.name] }) }),
            update: (ref, patch) => Object.assign(rows[ref.name], patch),
        }),
    };
    const key = require.resolve("../src/firebase");
    const previous = require.cache[key];
    const base = process.env.WEB_BASE_URL;
    t.after(() => {
        if (previous) require.cache[key] = previous;
        else delete require.cache[key];
        if (base === undefined) delete process.env.WEB_BASE_URL;
        else process.env.WEB_BASE_URL = base;
    });
    require.cache[key] = { exports: { db }, loaded: true };
    process.env.WEB_BASE_URL = "https://example.test";
    const router = require("../src/routes/firmware");
    const sync = router.stack.find(layer => layer.route?.path.endsWith("/sync")).route.stack.at(-1).handle;
    store.initLocker(id, { ...locker, frozen: true });
    const old = store.getLatestToken(id);
    async function send(open) {
        const req = { params: { controllerId: "c" },
            body: { lockers: [{ index: 0, door_open: open, ack: "" }] } };
        return sync(req, { status(code) { assert.equal(code, 200); return this; }, json: value => value });
    }
    await send(true);
    assert.equal(locker.doorOpen, true);
    // Simulate loss of all in-memory door history between syncs.
    delete require("../src/services/lockerStateStore").getAll()[id];
    const result = await send(false);
    assert.equal(locker.doorOpen, false);
    assert.equal(locker.status, "empty");
    assert.equal(rental.status, "completed");
    assert.deepEqual(result.commands, []);
    assert.ok(result.qr_tokens["0"].endsWith("?token=" + store.getLatestToken(id)));
    assert.notEqual(store.getLatestToken(id), old);
    const ended = rental.endedAt;
    await send(false);
    assert.equal(rental.endedAt, ended);
});
