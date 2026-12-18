const express = require("express");
const lockerStateStore = require("../services/lockerStateStore");
const {
    requireDeviceAuth
} = require("../middleware/deviceAuthMiddleware");
const {
    db
} = require("../firebase");
const {
    consumeCommands,
    collectQrTokens,
} = require("../services/commandQueueService");
const tokenStore = require("../services/tokenStoreService");
const {
    recordControllerHeartbeat
} = require("../services/controllerStatusService");
const {
    Timestamp
} = require("firebase-admin/firestore");
const {
    getLockerOperatingStatus,
} = require("../services/operatingHoursService");

const router = express.Router();
const lastHeartbeat = new Map();
async function syncHeartbeat(controllerId) {
    const now = Date.now();
    if (now - (lastHeartbeat.get(controllerId) || 0) < 5000) return;
    await recordControllerHeartbeat(db, controllerId);
    lastHeartbeat.set(controllerId, now);
}

// GET /api/firmware/:controllerId/poll
router.get("/:controllerId/poll", requireDeviceAuth, async (req, res) => {
    const {
        controllerId
    } = req.params;

    try {
        const commands = await consumeCommands(db, controllerId);
        const qr_tokens = await collectQrTokens(db, controllerId);
        const operating_hours = {};
        const lockerSnapshot = await db
            .collection("lockers")
            .where("controllerId", "==", controllerId)
            .get();
        for (const doc of lockerSnapshot.docs) {
            const locker = doc.data();
            operating_hours[String(locker.lockerIndex)] =
                await getLockerOperatingStatus(db, doc.id);
        }
        await recordControllerHeartbeat(db, controllerId);

        return res.status(200).json({
            commands,
            qr_tokens,
            operating_hours,
        });
    } catch (err) {
        console.error(err);
        return res.status(500).json({
            status: "error",
            message: "SERVER_ERROR"
        });
    }
});

// POST /api/firmware/:controllerId/report
router.post("/:controllerId/report", requireDeviceAuth, async (req, res) => {
    const {
        controllerId
    } = req.params;
    const {
        locker_index,
        event
    } = req.body;

    if (locker_index === undefined || !event) {
        return res
            .status(400)
            .json({
                status: "error",
                message: "Data kurang lengkap"
            });
    }
    if (!["opened", "closed"].includes(event)) {
        return res.status(400).json({
            status: "error",
            message: "EVENT_INVALID"
        });
    }

    try {
        const lockerSnap = await db
            .collection("lockers")
            .where("controllerId", "==", controllerId)
            .where("lockerIndex", "==", locker_index)
            .limit(1)
            .get();

        if (lockerSnap.empty) {
            return res
                .status(404)
                .json({
                    status: "error",
                    message: "LOCKER_NOT_FOUND"
                });
        }

        const lockerRef = lockerSnap.docs[0].ref;
        const lockerId = lockerSnap.docs[0].id;
        const locker = lockerSnap.docs[0].data();

        // Event opened: cukup catat timestamp
        if (event === "opened") {
            await lockerRef.update({
                unlockedSince: Timestamp.now()
            });
            await recordControllerHeartbeat(db, controllerId);
            return res.status(200).json({
                status: "ok"
            });
        }

        // Event closed: finalisasi atau re-lock
        if (locker.pendingEnd === true && locker.currentRentalId) {
            // Finalisasi sesi
            const rentalRef = db.collection("rentals").doc(locker.currentRentalId);
            const rentalDoc = await rentalRef.get();
            const rental = rentalDoc.data();

            const startedAt = rental.startedAt.toDate();
            const endedAt = new Date();
            const totalDurationSeconds = Math.floor(
                (endedAt.getTime() - startedAt.getTime()) / 1000
            );

            await rentalRef.update({
                status: "completed",
                endedAt: Timestamp.fromDate(endedAt),
                totalDurationSeconds,
            });

            await lockerRef.update({
                status: "empty",
                currentRentalId: null,
                qrTokenFrozen: false,
                unlockedSince: null,
                pendingCommand: null,
                pendingEnd: false,
            });

            // === Update in-memory token store ===
            tokenStore.setStatus(lockerId, "empty");
            tokenStore.setFrozen(lockerId, false);

            console.log(
                `[firmware] sesi ${rentalRef.id} selesai, ${totalDurationSeconds}s`
            );
        } else {
            // Cukup kunci lagi, sesi tetap jalan
            await lockerRef.update({
                unlockedSince: null,
                pendingCommand: null,
            });
            // Status locker tetap occupied, tidak ada perubahan token store
        }

        await recordControllerHeartbeat(db, controllerId);
        return res.status(200).json({
            status: "ok"
        });
    } catch (err) {
        console.error(err);
        return res.status(500).json({
            status: "error",
            message: "SERVER_ERROR"
        });
    }
});

// ============================================================
// POST /api/firmware/:controllerId/sync
// Gabungan /poll + /report dalam 1 request
// Request body: { lockers: [{ index, door_open, solenoid_on }, ...] }
// ============================================================
router.post("/:controllerId/sync", requireDeviceAuth, async (req, res) => {
    const {
        controllerId
    } = req.params;
    const {
        lockers
    } = req.body;

    if (!Array.isArray(lockers)) {
        return res.status(400).json({
            status: "error",
            message: "lockers array wajib"
        });
    }

    try {
        // Ambil semua locker yang terdaftar untuk controller ini
        const snapshot = await db
            .collection("lockers")
            .where("controllerId", "==", controllerId)
            .get();

        const devices = new Map();
        for (const item of lockers) {
            if (!Number.isInteger(item?.index) || typeof item.door_open !== "boolean" ||
                devices.has(item.index)) {
                return res.status(400).json({ status: "error", message: "INVALID_LOCKER_STATE" });
            }
            devices.set(item.index, item);
        }
        for (const doc of snapshot.docs) {
            const locker = doc.data();
            const index = locker.lockerIndex;
            const item = devices.get(index);
            if (!item) continue;
            const open = item.door_open;
            if ((locker.doorOpen === true) !== open) {
                if (open) {
                    await doc.ref.update({ doorOpen: true }, { lastUpdateTime: doc.updateTime });
                } else {
                    await handleDoorClosed(doc.id, locker);
                }
                console.log("[sync]", doc.id, open ? "terbuka" : "tertutup");
                // Re-read commands on the next cycle after changing this document.
                devices.delete(index);
            }
            lockerStateStore.update(doc.id, { doorOpen: open, solenoidOn: !!item.solenoid_on });
        }

        const operating_hours = {};
        await Promise.all([
            syncHeartbeat(controllerId),
            ...snapshot.docs.map(async doc => {
                const index = doc.data().lockerIndex;
                operating_hours[index] = await getLockerOperatingStatus(db, doc.id);
            }),
        ]);
        const qr_tokens = await collectQrTokens(db, controllerId);
        const commands = await consumeCommands(db, controllerId, {
            snapshot, devices, hours: operating_hours,
        });

        return res.status(200).json({
            commands,
            qr_tokens,
            operating_hours,
        });
    } catch (err) {
        console.error("[sync] error:", err);
        return res.status(500).json({
            status: "error",
            message: "SERVER_ERROR"
        });
    }
});

/// Helper: proses event door closed
async function handleDoorClosed(lockerId, locker) {
    const lockerRef = db.collection("lockers").doc(lockerId);
    const completed = await db.runTransaction(async tx => {
        const current = (await tx.get(lockerRef)).data();
        // Avoid clearing a newer request that arrived during this sync.
        if (!current.doorOpen || current.currentRentalId !== locker.currentRentalId ||
            current.unlockedSince?.toMillis() !== locker.unlockedSince?.toMillis()) return false;
        const ending = current.pendingEnd === true && !!current.currentRentalId;
        if (ending) {
            const ref = db.collection("rentals").doc(current.currentRentalId);
            const rental = (await tx.get(ref)).data();
            if (!rental) throw new Error("RENTAL_NOT_FOUND");
            const endedAt = Timestamp.now();
            tx.update(ref, {
                status: "completed", endedAt,
                totalDurationSeconds: Math.floor((endedAt.toMillis() - rental.startedAt.toMillis()) / 1000),
            });
        }
        tx.update(lockerRef, {
            doorOpen: false, unlockedSince: null, pendingCommand: null,
            ...(ending ? { status: "empty", currentRentalId: null,
                qrTokenFrozen: false, pendingEnd: false } : {}),
        });
        return ending;
    });
    if (completed) {
        tokenStore.setStatus(lockerId, "empty");
        tokenStore.setFrozen(lockerId, false);
    }
}

module.exports = router;
