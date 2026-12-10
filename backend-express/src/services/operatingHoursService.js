const {
    Timestamp,
} = require("firebase-admin/firestore");

const TIMEZONE = "Asia/Jakarta";
const MINUTES_PER_DAY = 24 * 60;
const DAY_NAMES = [
    "Minggu",
    "Senin",
    "Selasa",
    "Rabu",
    "Kamis",
    "Jumat",
    "Sabtu",
];

function createTwentyFourHourSchedule() {
    return {
        mode: "24_7",
        timezone: TIMEZONE,
        rules: DAY_NAMES.map((_, dayOfWeek) => ({
            dayOfWeek,
            enabled: true,
            openMinute: 0,
            closeMinute: MINUTES_PER_DAY,
            crossesMidnight: false,
        })),
    };
}

function normalizeSchedule(input) {
    const mode = input?.mode === "custom" ? "custom" : "24_7";
    if (mode === "24_7") {
        return createTwentyFourHourSchedule();
    }

    if (!Array.isArray(input?.rules) || input.rules.length !== 7) {
        throw new Error("OPERATING_HOURS_RULES_INVALID");
    }

    const rulesByDay = new Map();
    for (const rule of input.rules) {
        if (
            !Number.isInteger(rule.dayOfWeek) ||
            rule.dayOfWeek < 0 ||
            rule.dayOfWeek > 6 ||
            rulesByDay.has(rule.dayOfWeek) ||
            typeof rule.enabled !== "boolean" ||
            !Number.isInteger(rule.openMinute) ||
            !Number.isInteger(rule.closeMinute) ||
            typeof rule.crossesMidnight !== "boolean" ||
            rule.openMinute < 0 ||
            rule.openMinute >= MINUTES_PER_DAY ||
            rule.closeMinute < 0 ||
            rule.closeMinute >= MINUTES_PER_DAY
        ) {
            throw new Error("OPERATING_HOURS_RULES_INVALID");
        }

        rulesByDay.set(rule.dayOfWeek, {
            dayOfWeek: rule.dayOfWeek,
            enabled: rule.enabled,
            openMinute: rule.openMinute,
            closeMinute: rule.closeMinute,
            crossesMidnight: rule.crossesMidnight,
        });
    }

    if (rulesByDay.size !== 7) {
        throw new Error("OPERATING_HOURS_RULES_INVALID");
    }

    const rules = Array.from(rulesByDay.values()).sort(
        (a, b) => a.dayOfWeek - b.dayOfWeek,
    );

    for (const rule of rules) {
        if (!rule.enabled) continue;
        if (
            (!rule.crossesMidnight && rule.closeMinute <= rule.openMinute) ||
            (rule.crossesMidnight && rule.closeMinute >= rule.openMinute)
        ) {
            throw new Error("OPERATING_HOURS_RULES_INVALID");
        }
    }

    const intervals = rules
        .filter((rule) => rule.enabled)
        .flatMap((rule) => {
            const start = rule.dayOfWeek * MINUTES_PER_DAY + rule.openMinute;
            const duration =
                rule.closeMinute +
                (rule.crossesMidnight ? MINUTES_PER_DAY : 0) -
                rule.openMinute;
            return [
                { start, end: start + duration },
                { start: start + 7 * MINUTES_PER_DAY, end: start + duration + 7 * MINUTES_PER_DAY },
            ];
        })
        .sort((a, b) => a.start - b.start);

    for (let index = 1; index < intervals.length; index++) {
        if (intervals[index].start < intervals[index - 1].end) {
            throw new Error("OPERATING_HOURS_RULES_INVALID");
        }
    }

    return {
        mode,
        timezone: TIMEZONE,
        rules,
    };
}

function serializeSchedule(data, lockerId) {
    const normalized = normalizeSchedule(data);
    return {
        locker_id: lockerId,
        mode: normalized.mode,
        timezone: normalized.timezone,
        rules: normalized.rules,
        updated_at: data?.updatedAt?.toDate
            ? data.updatedAt.toDate().toISOString()
            : data?.updatedAt instanceof Date
                ? data.updatedAt.toISOString()
                : null,
        updated_by: data?.updatedBy || null,
    };
}

async function getSchedule(db, lockerId, transaction = null) {
    const scheduleRef = db.collection("operating_hours").doc(lockerId);
    const snapshot = transaction
        ? await transaction.get(scheduleRef)
        : await scheduleRef.get();
    if (!snapshot.exists) {
        return {
            locker_id: lockerId,
            ...createTwentyFourHourSchedule(),
            updated_at: null,
            updated_by: null,
        };
    }

    return serializeSchedule(snapshot.data(), lockerId);
}

async function listSchedules(db) {
    const lockersSnapshot = await db.collection("lockers").get();
    const schedulesSnapshot = await db.collection("operating_hours").get();
    const scheduleByLocker = new Map(
        schedulesSnapshot.docs.map((doc) => [doc.id, doc.data()]),
    );

    return lockersSnapshot.docs
        .map((doc) => {
            const locker = doc.data();
            const saved = scheduleByLocker.get(doc.id);
            const schedule = serializeSchedule(
                saved || createTwentyFourHourSchedule(),
                doc.id,
            );
            return {
                ...schedule,
                operating_status: evaluateSchedule(schedule),
                controller_id: locker.controllerId || null,
                locker_index: Number.isInteger(locker.lockerIndex)
                    ? locker.lockerIndex
                    : null,
            };
        })
        .sort((a, b) => a.locker_id.localeCompare(b.locker_id));
}

async function updateSchedule(db, lockerId, input, actor) {
    const normalized = normalizeSchedule(input);
    const updatedAt = Timestamp.now();
    const data = {
        ...normalized,
        updatedAt,
        updatedBy: actor?.username || null,
    };

    await db.collection("operating_hours").doc(lockerId).set(data);

    return {
        ...serializeSchedule(data, lockerId),
        controller_id: null,
    };
}

function getJakartaParts(date) {
    const parts = new Intl.DateTimeFormat("en-US", {
        timeZone: TIMEZONE,
        weekday: "short",
        hour: "2-digit",
        minute: "2-digit",
        hourCycle: "h23",
        year: "numeric",
        month: "2-digit",
        day: "2-digit",
    }).formatToParts(date);

    const values = Object.fromEntries(
        parts.filter((part) => part.type !== "literal").map((part) => [part.type, part.value]),
    );
    const weekdayMap = {
        Sun: 0,
        Mon: 1,
        Tue: 2,
        Wed: 3,
        Thu: 4,
        Fri: 5,
        Sat: 6,
    };

    return {
        dayOfWeek: weekdayMap[values.weekday],
        minuteOfDay: Number(values.hour) * 60 + Number(values.minute),
        year: Number(values.year),
        month: Number(values.month),
        day: Number(values.day),
    };
}

function isWithinRule(dayOfWeek, minuteOfDay, rule) {
    if (!rule?.enabled) return false;
    if (rule.crossesMidnight) {
        return (
            (dayOfWeek === rule.dayOfWeek && minuteOfDay >= rule.openMinute) ||
            (dayOfWeek === (rule.dayOfWeek + 1) % 7 &&
                minuteOfDay < rule.closeMinute)
        );
    }
    return (
        dayOfWeek === rule.dayOfWeek &&
        minuteOfDay >= rule.openMinute &&
        minuteOfDay < rule.closeMinute
    );
}

function getNextOpenAt(schedule, now) {
    if (schedule.mode === "24_7") return null;

    const parts = getJakartaParts(now);
    const candidates = [];

    for (let offset = 0; offset <= 7; offset++) {
        const dayOfWeek = (parts.dayOfWeek + offset) % 7;
        const rule = schedule.rules.find((item) => item.dayOfWeek === dayOfWeek);
        if (!rule?.enabled) continue;

        let candidateMinute = rule.openMinute;
        if (offset === 0 && parts.minuteOfDay >= candidateMinute) continue;
        candidates.push({
            offset,
            minute: candidateMinute,
        });
    }

    if (candidates.length === 0) return null;

    const next = candidates[0];
    const nextDate = new Date(Date.UTC(
        parts.year,
        parts.month - 1,
        parts.day + next.offset,
        Math.floor(next.minute / 60),
        next.minute % 60,
    ));
    nextDate.setUTCMinutes(nextDate.getUTCMinutes() - 7 * 60);
    return nextDate.toISOString();
}

function evaluateSchedule(schedule, now = new Date()) {
    if (schedule.mode === "24_7") {
        return {
            mode: "open",
            timezone: TIMEZONE,
            next_open_at: null,
        };
    }

    const parts = getJakartaParts(now);
    const currentRule = schedule.rules.find(
        (rule) => rule.dayOfWeek === parts.dayOfWeek,
    );
    const previousRule = schedule.rules.find(
        (rule) => rule.dayOfWeek === (parts.dayOfWeek + 6) % 7,
    );

    const open =
        isWithinRule(parts.dayOfWeek, parts.minuteOfDay, currentRule) ||
        (previousRule?.crossesMidnight &&
            isWithinRule(parts.dayOfWeek, parts.minuteOfDay, previousRule));

    return {
        mode: open ? "open" : "closed",
        timezone: TIMEZONE,
        next_open_at: open ? null : getNextOpenAt(schedule, now),
    };
}

async function getLockerOperatingStatus(
    db,
    lockerId,
    now = new Date(),
    transaction = null,
) {
    const schedule = await getSchedule(db, lockerId, transaction);
    return evaluateSchedule(schedule, now);
}

module.exports = {
    TIMEZONE,
    createTwentyFourHourSchedule,
    normalizeSchedule,
    getSchedule,
    listSchedules,
    updateSchedule,
    evaluateSchedule,
    getLockerOperatingStatus,
};
