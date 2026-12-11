const express = require("express");
const {
    db,
} = require("../firebase");
const {
    requireAuth,
    requireRole,
} = require("../middleware/authMiddleware");
const {
    listSchedules,
    updateSchedule,
    evaluateSchedule,
} = require("../services/operatingHoursService");
const {
    Timestamp,
} = require("firebase-admin/firestore");

const router = express.Router();

router.get(
    "/",
    requireAuth,
    requireRole("admin"),
    async (_req, res) => {
        try {
            const schedules = await listSchedules(db);
            return res.status(200).json({ schedules });
        } catch (err) {
            console.error("[operating-hours] list error:", err);
            return res.status(500).json({
                status: "error",
                message: "SERVER_ERROR",
            });
        }
    },
);

router.put(
    "/:lockerId",
    requireAuth,
    requireRole("admin"),
    async (req, res) => {
        const {
            lockerId,
        } = req.params;

        try {
            const lockerDoc = await db.collection("lockers").doc(lockerId).get();
            if (!lockerDoc.exists) {
                return res.status(404).json({
                    status: "error",
                    message: "LOCKER_NOT_FOUND",
                });
            }

            const schedule = await updateSchedule(db, lockerId, req.body, req.user);
            const locker = lockerDoc.data();
            schedule.controller_id = locker.controllerId || null;
            schedule.locker_index = Number.isInteger(locker.lockerIndex)
                ? locker.lockerIndex
                : null;
            schedule.operating_status = evaluateSchedule(schedule);

            await db.collection("audit_logs").add({
                action: "operating_hours_updated",
                lockerId,
                requestedBy: req.user.username,
                requestedByName: req.user.nama,
                role: req.user.role,
                result: "updated",
                occurredAt: Timestamp.now(),
            });

            return res.status(200).json({ schedule });
        } catch (err) {
            if (err.message === "OPERATING_HOURS_RULES_INVALID") {
                return res.status(400).json({
                    status: "error",
                    code: "OPERATING_HOURS_RULES_INVALID",
                    message: "Pengaturan jam operasional tidak valid",
                });
            }

            console.error("[operating-hours] update error:", err);
            return res.status(500).json({
                status: "error",
                message: "SERVER_ERROR",
            });
        }
    },
);

module.exports = router;
