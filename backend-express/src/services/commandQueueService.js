const COMMAND_TTL_MS = 15000;
const tokenStore = require("./tokenStoreService");
const {
    getLockerOperatingStatus,
} = require("./operatingHoursService");

// Ambil semua perintah pending dari locker-locker di satu controller
async function consumeCommands(db, controllerId, context = {}) {
    const snapshot = context.snapshot || await db
        .collection("lockers")
        .where("controllerId", "==", controllerId)
        .get();

    const commands = [];
    const batch = db.batch();
    let hasUpdates = false;

    const commandChecks = [];
    snapshot.forEach((doc) => {
        const locker = doc.data();
        if (["unlock", "emergency_unlock"].includes(locker.pendingCommand)) {
            commandChecks.push({ doc, locker });
        }
    });

    for (const {
        doc,
        locker
    } of commandChecks) {
        const index = locker.lockerIndex;
        const device = context.devices?.get(index);
        if (context.devices && !device) continue;
        const operatingHours = context.hours?.[index] || await getLockerOperatingStatus(db, doc.id);
        // Only devices advertising ACK support receive retryable commands.
        const reliable = typeof device?.ack === "string";
        const issued = locker.unlockedSince?.toMillis?.();
        const id = reliable ? doc.id + "-" + issued + "-" + locker.pendingCommand : null;
        const validMs = COMMAND_TTL_MS - Math.max(0, Date.now() - issued);
        const expired = reliable && (!Number.isFinite(validMs) || validMs <= 0);
        const clear = () => {
            const args = [doc.ref, { pendingCommand: null }];
            if (doc.updateTime) args.push({ lastUpdateTime: doc.updateTime });
            batch.update(...args);
            hasUpdates = true;
        };
        if (expired || (reliable && device.ack === id)) {
            clear();
            continue;
        }
        const allowActiveRentalEnd =
            operatingHours.mode === "closed" &&
            locker.pendingEnd === true &&
            Boolean(locker.currentRentalId);
        const isEmergencyCommand = locker.pendingCommand === "emergency_unlock";

        if (
            operatingHours.mode === "open" ||
            allowActiveRentalEnd ||
            isEmergencyCommand
        ) {
            commands.push({
                locker_index: locker.lockerIndex,
                action: "unlock",
                pulse_hold: true,
                ...(reliable ? { command_id: id, valid_ms: validMs } : {}),
            });
            if (!reliable) clear();
        } else {
            clear();
        }
    }

    if (hasUpdates) {
        await batch.commit();
    }

    return commands;
}

// Kumpulkan token QR untuk semua locker di satu controller
async function collectQrTokens(db, controllerId) {
    const tokens = {};
    const all = tokenStore.getAll();
    const configuredBaseUrl = process.env.WEB_BASE_URL;
    if (!configuredBaseUrl || !configuredBaseUrl.trim()) {
        throw new Error("WEB_BASE_URL environment variable is required");
    }

    let webBaseUrl;
    try {
        const parsedBaseUrl = new URL(configuredBaseUrl);
        if (!["http:", "https:"].includes(parsedBaseUrl.protocol) ||
            parsedBaseUrl.search || parsedBaseUrl.hash || parsedBaseUrl.username ||
            parsedBaseUrl.password) {
            throw new Error();
        }
        webBaseUrl = parsedBaseUrl.toString().replace(/\/+$/, "");
    } catch (err) {
        throw new Error("WEB_BASE_URL must be an absolute HTTP(S) URL without query or fragment");
    }

    for (const [lockerId, locker] of Object.entries(all)) {
        if (locker.controllerId === controllerId) {
            const latestToken = tokenStore.getLatestToken(lockerId);

            if (latestToken) {
                const fullUrl =
                    `${webBaseUrl}/${encodeURIComponent(lockerId)}?token=${encodeURIComponent(latestToken)}`;
                tokens[String(locker.lockerIndex)] = fullUrl;
            } else {
                tokens[String(locker.lockerIndex)] = null;
            }
        }
    }

    return tokens;
}

// Cukup satu module.exports
module.exports = {
    consumeCommands,
    collectQrTokens,
};