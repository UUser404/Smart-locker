const {
    generateToken
} = require("./qrTokenService");

const TOKEN_VALIDITY_MS = 60 * 1000; // token valid 60 detik
const MAX_TOKEN_HISTORY = 15; // simpan maksimal 15 token terakhir

// In-memory store
// Format: { [lockerId]: { status, frozen, lockerIndex, controllerId, qrTokens: [] } }
const store = {};

function initLocker(lockerId, {
    status,
    frozen,
    lockerIndex,
    controllerId
}) {
    const existing = store[lockerId] || {};

    let newStatus;
    if (status !== undefined && status !== null) {
        newStatus = status;
    } else if (existing.status !== undefined && existing.status !== null) {
        newStatus = existing.status;
    } else {
        newStatus = "empty";
    }

    let newFrozen;
    if (frozen !== undefined && frozen !== null) {
        newFrozen = frozen;
    } else if (existing.frozen !== undefined && existing.frozen !== null) {
        newFrozen = existing.frozen;
    } else {
        newFrozen = false;
    }

    let newLockerIndex;
    if (lockerIndex !== undefined && lockerIndex !== null) {
        newLockerIndex = lockerIndex;
    } else if (existing.lockerIndex !== undefined && existing.lockerIndex !== null) {
        newLockerIndex = existing.lockerIndex;
    } else {
        newLockerIndex = null;
    }

    let newControllerId;
    if (controllerId !== undefined && controllerId !== null) {
        newControllerId = controllerId;
    } else if (existing.controllerId !== undefined && existing.controllerId !== null) {
        newControllerId = existing.controllerId;
    } else {
        newControllerId = null;
    }

    store[lockerId] = {
        status: newStatus,
        frozen: newFrozen,
        lockerIndex: newLockerIndex,
        controllerId: newControllerId,
        qrTokens: existing.qrTokens || [],
    };
    // Restart during a rental: restore a scannable token without rotating it.
    const current = store[lockerId];
    if (current.frozen && current.status === "occupied" && !current.qrTokens.length)
        current.qrTokens.push(createToken(Date.now()));
}

function setStatus(lockerId, status) {
    if (!store[lockerId]) return;
    store[lockerId].status = status;
}

function setFrozen(lockerId, frozen) {
    if (!store[lockerId]) {
        // Kalau belum ada di memory, inisialisasi default dulu
        store[lockerId] = {
            status: "empty",
            frozen: false,
            qrTokens: []
        };
    }
    const locker = store[lockerId];
    locker.frozen = frozen;
    if (!frozen && locker.status === "empty") {
        locker.qrTokens = [];
        rotate(lockerId);
    }
}

function createToken(now) {
    return { token: generateToken(), generatedAt: now, expiresAt: now + TOKEN_VALIDITY_MS };
}

function rotate(lockerId) {
    const locker = store[lockerId];
    if (!locker) return false;
    if (locker.status !== "empty") return false;
    if (locker.frozen) return false;

    const now = Date.now();
    const newToken = createToken(now);
    const cleaned = locker.qrTokens.filter((t) => t.expiresAt > now);
    cleaned.push(newToken);

    locker.qrTokens =
        cleaned.length > MAX_TOKEN_HISTORY ?
        cleaned.slice(cleaned.length - MAX_TOKEN_HISTORY) :
        cleaned;

    return true;
}

function rotateAll() {
    let count = 0;
    for (const lockerId of Object.keys(store)) {
        if (rotate(lockerId)) count++;
    }
    return count;
}

function getLatestToken(lockerId) {
    const locker = store[lockerId];
    if (!locker) return null;

    // Jika sedang dibekukan (occupied), 
    // kembalikan token terakhir tanpa peduli expired
    if (locker.frozen === true) {
        return locker.qrTokens.length > 0 ? locker.qrTokens[locker.qrTokens.length - 1].token : null;
    }

    const now = Date.now();
    const valid = locker.qrTokens.filter((t) => t.expiresAt > now);
    return valid.length > 0 ? valid[valid.length - 1].token : null;
}

function isTokenValid(lockerId, token) {
    const locker = store[lockerId];
    if (!locker) return false;

    // Jika locker sedang dibekukan (occupied), 
    // abaikan waktu kadaluarsa (expiresAt).
    if (locker.frozen === true) {
        return locker.qrTokens.some((t) => t.token === token);
    }

    // Jika tidak dibekukan (empty), terapkan aturan 60 detik seperti biasa
    const now = Date.now();
    return locker.qrTokens.some((t) => t.token === token && t.expiresAt > now);
}

function getAll() {
    return store;
}

module.exports = {
    initLocker,
    setStatus,
    setFrozen,
    rotate,
    rotateAll,
    getLatestToken,
    isTokenValid,
    getAll,
};