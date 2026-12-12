const express = require("express");
const {
  db
} = require("../firebase");
const {
  generateUniqueCode,
  hashCode,
  verifyCode,
} = require("../services/uniqueCodeService");
const tokenStore = require("../services/tokenStoreService");
const {
  checkLock,
  recordFailedAttempt,
  resetAttempts,
} = require("../services/rateLimiterService");
const {
  getLockerOperatingStatus,
} = require("../services/operatingHoursService");

const router = express.Router();

// GET /api/lockers/:id/status?token=xxx
router.get("/:id/status", async (req, res) => {
  const {
    id: lockerId
  } = req.params;
  const {
    token
  } = req.query;

  if (!token) {
    return res.status(400).json({
      status: "error",
      code: "TOKEN_MISSING",
      message: "Token QR wajib disertakan",
    });
  }

  try {
    const lockerDoc = await db.collection("lockers").doc(lockerId).get();
    if (!lockerDoc.exists) {
      return res
        .status(404)
        .json({
          status: "error",
          message: "LOCKER_NOT_FOUND"
        });
    }

    if (!tokenStore.isTokenValid(lockerId, token)) {
      return res.status(400).json({
        status: "error",
        code: "TOKEN_EXPIRED",
        message: "QR sudah kedaluwarsa, silakan scan ulang",
      });
    }

    const locker = lockerDoc.data();
    const operatingHours = await getLockerOperatingStatus(
      db,
      lockerId,
      new Date(),
    );
    const activeRental =
      locker.status === "occupied" && locker.currentRentalId
          ? await db.collection("rentals").doc(locker.currentRentalId).get()
          : null;
    const hasActiveRental =
      activeRental?.exists &&
      ["active", "pending_end"].includes(activeRental.data().status);

    return res.status(200).json({
      locker_id: lockerId,
      status: locker.status,
      operating_hours: {
          ...operatingHours,
          can_rent: operatingHours.mode === "open" && locker.status === "empty",
          can_end_active_rental:
              operatingHours.mode === "closed" && hasActiveRental,
      },
    });
  } catch (err) {
    console.error(err);
    return res.status(500).json({
      status: "error",
      message: "SERVER_ERROR"
    });
  }
});

// POST /api/lockers/:id/rent
router.post("/:id/rent", async (req, res) => {
  const {
    id: lockerId
  } = req.params;
  const {
    nama,
    no_hp,
    token
  } = req.body;

  if (!nama || !no_hp || !token) {
    return res
      .status(400)
      .json({
        status: "error",
        message: "Data kurang lengkap"
      });
  }

  // Validasi token dari in-memory store SEBELUM masuk transaction
  if (!tokenStore.isTokenValid(lockerId, token)) {
    return res.status(400).json({
      status: "error",
      code: "TOKEN_EXPIRED",
      message: "QR sudah kedaluwarsa, silakan scan ulang",
    });
  }

  const lockerRef = db.collection("lockers").doc(lockerId);

  try {
    const result = await db.runTransaction(async (tx) => {
      const lockerDoc = await tx.get(lockerRef);
      if (!lockerDoc.exists) throw new Error("LOCKER_NOT_FOUND");

      const locker = lockerDoc.data();
      const operatingHours = await getLockerOperatingStatus(
        db,
        lockerId,
        new Date(),
        tx,
      );
      if (operatingHours.mode === "closed") {
        throw new Error("OUTSIDE_OPERATING_HOURS");
      }

      if (locker.status !== "empty") throw new Error("LOCKER_NOT_EMPTY");

      const uniqueCode = generateUniqueCode();
      const uniqueCodeHash = hashCode(uniqueCode);

      const rentalRef = db.collection("rentals").doc();
      const startedAt = new Date();

      tx.set(rentalRef, {
        rentalId: rentalRef.id,
        lockerId,
        nama,
        noHp: no_hp,
        uniqueCodeHash,
        status: "active",
        startedAt,
        endedAt: null,
        totalDurationSeconds: null,
        accessAction: null,
        lastAccessAt: null,
      });

      tx.update(lockerRef, {
        status: "occupied",
        currentRentalId: rentalRef.id,
        qrTokenFrozen: true,
        unlockedSince: startedAt,
        pendingCommand: "unlock",
        pendingEnd: false,
      });

      return {
        rental_id: rentalRef.id,
        unique_code: uniqueCode,
        started_at: startedAt.toISOString(),
      };
    });

    // Update in-memory store setelah transaksi sukses
    tokenStore.setStatus(lockerId, "occupied");
    tokenStore.setFrozen(lockerId, true);

    return res.status(200).json({
      status: "ok",
      ...result
    });
  } catch (err) {
    const code = err.message;

    if (code === "LOCKER_NOT_FOUND") {
      return res.status(404).json({
        status: "error",
        message: code
      });
    }
    if (code === "LOCKER_NOT_EMPTY") {
      return res
        .status(409)
        .json({
          status: "error",
          message: "Locker sudah terisi"
        });
    }
    if (code === "OUTSIDE_OPERATING_HOURS") {
      return res.status(403).json({
        status: "error",
        code,
        message: "Locker tidak dapat disewa di luar jam operasional",
      });
    }

    console.error(err);
    return res.status(500).json({
      status: "error",
      message: "SERVER_ERROR"
    });
  }
});

// POST /api/lockers/:id/access
router.post("/:id/access", async (req, res) => {
  const {
    id: lockerId
  } = req.params;
  const {
    code,
    action
  } = req.body;

  if (!code || !action) {
    return res
      .status(400)
      .json({
        status: "error",
        message: "Data kurang lengkap"
      });
  }
  if (!["continue", "end"].includes(action)) {
    return res.status(400).json({
      status: "error",
      message: "ACTION_INVALID"
    });
  }

  // Cek rate limit
  const lockStatus = await checkLock(lockerId);
  if (lockStatus.locked) {
    return res.status(429).json({
      status: "error",
      message: "Terlalu banyak percobaan, coba lagi nanti",
    });
  }

  const lockerRef = db.collection("lockers").doc(lockerId);

  try {
    const result = await db.runTransaction(async (tx) => {
      const lockerDoc = await tx.get(lockerRef);
      if (!lockerDoc.exists) throw new Error("LOCKER_NOT_FOUND");

      const locker = lockerDoc.data();
      // Izinkan akses jika status occupied ATAU needs_attention
      if (locker.status !== "occupied" && locker.status !== "needs_attention") {
        throw new Error("LOCKER_NOT_OCCUPIED");
      }
      if (!locker.currentRentalId) throw new Error("NO_ACTIVE_RENTAL");

      const rentalRef = db.collection("rentals").doc(locker.currentRentalId);
      const rentalDoc = await tx.get(rentalRef);
      if (!rentalDoc.exists) throw new Error("RENTAL_NOT_FOUND");

      const rental = rentalDoc.data();
      if (!verifyCode(code, rental.uniqueCodeHash)) {
        throw new Error("INVALID_CODE");
      }

      const operatingHours = await getLockerOperatingStatus(
        db,
        lockerId,
        new Date(),
        tx,
      );
      if (operatingHours.mode === "closed" && action !== "end") {
        throw new Error("OUTSIDE_OPERATING_HOURS");
      }

      const now = new Date();

      if (action === "continue") {
        tx.update(lockerRef, {
          pendingCommand: "unlock",
          unlockedSince: now,
        });
        tx.update(rentalRef, {
          lastAccessAt: now,
          accessAction: "continue",
        });
      } else {
        tx.update(lockerRef, {
          pendingCommand: "unlock",
          unlockedSince: now,
          pendingEnd: true,
        });
        tx.update(rentalRef, {
          lastAccessAt: now,
          accessAction: "end",
          status: "pending_end",
        });
      }

      return {
        action,
        unlocked: true
      };
    });

    await resetAttempts(lockerId);
    return res.status(200).json({
      status: "ok",
      ...result
    });
  } catch (err) {
    const code = err.message;

    if (code === "OUTSIDE_OPERATING_HOURS") {
      return res.status(403).json({
        status: "error",
        code,
        message: "Akses lanjut sewa tidak tersedia di luar jam operasional",
      });
    }

    if (code === "INVALID_CODE") {
      const attempt = await recordFailedAttempt(lockerId);
      if (attempt.locked) {
        return res.status(429).json({
          status: "error",
          message: "Terlalu banyak percobaan, locker dikunci sementara",
        });
      }

      return res
        .status(400)
        .json({
          status: "error",
          message: "Kode tidak valid"
        });
    }

    if (code === "LOCKER_NOT_FOUND" || code === "RENTAL_NOT_FOUND") {
      return res.status(404).json({
        status: "error",
        message: code
      });
    }
    if (code === "LOCKER_NOT_OCCUPIED" || code === "NO_ACTIVE_RENTAL") {
      return res.status(409).json({
        status: "error",
        message: code
      });
    }

    console.error(err);
    return res.status(500).json({
      status: "error",
      message: "SERVER_ERROR"
    });
  }
});

module.exports = router;