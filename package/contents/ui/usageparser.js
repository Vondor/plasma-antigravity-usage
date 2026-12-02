// SPDX-FileCopyrightText: 2026 Fabian Drywa
// SPDX-License-Identifier: GPL-3.0-or-later

.pragma library

var SEVEN_DAYS_MS = 7 * 24 * 60 * 60 * 1000;
var TREND_DEDUP_WINDOW_MS = 15 * 60 * 1000;
var TREND_MAX_POINTS = 168;
var NON_GEMINI_PATTERN = /(claude|gpt|codex|openai|anthropic)/i;

function clampPct(value) {
    if (value === null || value === undefined || value === "") {
        return null;
    }
    var num = Number(value);
    if (!isFinite(num)) {
        return null;
    }
    if (num < 0) {
        return 0;
    }
    if (num > 100) {
        return 100;
    }
    return num;
}

function usedPctFromRemaining(remainingPct) {
    var clamped = clampPct(remainingPct);
    if (clamped === null) {
        return null;
    }
    return clampPct(100 - clamped);
}

function displayPct(remainingPct, showRemaining) {
    var clamped = clampPct(remainingPct);
    if (clamped === null) {
        return null;
    }
    return showRemaining ? clamped : clampPct(100 - clamped);
}

function normalizeIsoString(value) {
    if (typeof value !== "string") {
        return "";
    }
    var trimmed = value.trim();
    if (trimmed === "") {
        return "";
    }
    var parsed = Date.parse(trimmed);
    if (!isFinite(parsed)) {
        return "";
    }
    return trimmed;
}

function isAllowedGeminiPool(pool) {
    if (!pool || typeof pool !== "object") {
        return false;
    }
    var idText = typeof pool.id === "string" ? pool.id : "";
    var labelText = typeof pool.label === "string" ? pool.label : "";
    var combined = (idText + " " + labelText).toLowerCase();
    if (combined.indexOf("gemini") === -1) {
        return false;
    }
    if (NON_GEMINI_PATTERN.test(combined)) {
        return false;
    }
    return true;
}

function normalizePool(rawPool) {
    if (!isAllowedGeminiPool(rawPool)) {
        return null;
    }

    var fiveHourRaw = rawPool.five_hour_remaining_pct !== undefined
        ? rawPool.five_hour_remaining_pct
        : rawPool.fiveHourRemainingPct;
    var weeklyRaw = rawPool.weekly_remaining_pct !== undefined
        ? rawPool.weekly_remaining_pct
        : rawPool.weeklyRemainingPct;
    var fiveHourResetRaw = rawPool.five_hour_reset_at !== undefined
        ? rawPool.five_hour_reset_at
        : rawPool.fiveHourResetAt;
    var weeklyResetRaw = rawPool.weekly_reset_at !== undefined
        ? rawPool.weekly_reset_at
        : rawPool.weeklyResetAt;

    var fiveHourRem = clampPct(fiveHourRaw);
    var weeklyRem = clampPct(weeklyRaw);

    var idStr = typeof rawPool.id === "string" ? rawPool.id.trim() : "";
    var labelStr = typeof rawPool.label === "string" ? rawPool.label.trim() : "";
    if (labelStr === "") {
        labelStr = idStr || "Gemini";
    }
    if (idStr === "") {
        idStr = labelStr.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");
    }

    return {
        id: idStr,
        label: labelStr,
        fiveHourRemainingPct: fiveHourRem,
        fiveHourUsedPct: usedPctFromRemaining(fiveHourRem),
        fiveHourResetAt: normalizeIsoString(fiveHourResetRaw),
        weeklyRemainingPct: weeklyRem,
        weeklyUsedPct: usedPctFromRemaining(weeklyRem),
        weeklyResetAt: normalizeIsoString(weeklyResetRaw)
    };
}

function makeErrorResult(source, fetchedAt, code, message) {
    return {
        ok: false,
        source: source || "",
        fetchedAt: fetchedAt || "",
        errorCode: code || "parse_error",
        errorMessage: message || "Unable to read usage data",
        primaryPool: null,
        extraPools: [],
        allPools: []
    };
}

function parseUsagePayload(rawText) {
    if (typeof rawText !== "string" || rawText.trim() === "") {
        return makeErrorResult("", "", "empty_output", "No usage data returned");
    }

    var payload;
    try {
        payload = JSON.parse(rawText);
    } catch (e) {
        return makeErrorResult("", "", "invalid_json", "Invalid usage JSON payload");
    }

    if (!payload || typeof payload !== "object" || Array.isArray(payload)) {
        return makeErrorResult("", "", "invalid_payload", "Usage payload must be a JSON object");
    }

    var source = typeof payload.source === "string" ? payload.source.trim() : "";
    var fetchedAt = normalizeIsoString(payload.fetched_at !== undefined ? payload.fetched_at : payload.fetchedAt);

    if (payload.schema_version !== 1) {
        return makeErrorResult(source, fetchedAt, "unsupported_schema", "Unsupported usage payload schema version");
    }

    // Handle structured error payloads emitted by fetch_usage.sh.
    if (payload.error !== undefined && payload.error !== null && payload.error !== "") {
        if (typeof payload.error === "object") {
            return makeErrorResult(
                source,
                fetchedAt,
                typeof payload.error.code === "string" && payload.error.code.trim() !== ""
                    ? payload.error.code.trim()
                    : "fetch_error",
                typeof payload.error.message === "string" && payload.error.message.trim() !== ""
                    ? payload.error.message.trim()
                    : "Usage fetch reported an error"
            );
        }
        return makeErrorResult(source, fetchedAt, "fetch_error", String(payload.error));
    }

    if (typeof payload.error_code === "string" && payload.error_code.trim() !== "") {
        return makeErrorResult(
            source,
            fetchedAt,
            payload.error_code.trim(),
            typeof payload.error_message === "string" && payload.error_message.trim() !== ""
                ? payload.error_message.trim()
                : payload.error_code.trim()
        );
    }

    if (payload.ok === false) {
        return makeErrorResult(source, fetchedAt, "fetch_error", "Usage fetch failed");
    }

    if (!Array.isArray(payload.pools)) {
        return makeErrorResult(source, fetchedAt, "invalid_pools", "Usage payload is missing a pools array");
    }

    var allPools = [];
    for (var i = 0; i < payload.pools.length; i++) {
        var normalized = normalizePool(payload.pools[i]);
        if (normalized !== null) {
            allPools.push(normalized);
        }
    }

    if (allPools.length === 0) {
        return makeErrorResult(source, fetchedAt, "no_gemini_pools", "No Gemini quota pools found");
    }

    var primaryIndex = 0;
    for (var j = 0; j < allPools.length; j++) {
        var idLower = allPools[j].id.toLowerCase();
        var labelLower = allPools[j].label.toLowerCase();
        if (idLower === "gemini-models" || labelLower === "gemini models") {
            primaryIndex = j;
            break;
        }
    }

    var primaryPool = allPools[primaryIndex];
    var extraPools = [];
    for (var k = 0; k < allPools.length; k++) {
        if (k !== primaryIndex) {
            extraPools.push(allPools[k]);
        }
    }

    return {
        ok: true,
        source: source,
        fetchedAt: fetchedAt,
        errorCode: "",
        errorMessage: "",
        primaryPool: primaryPool,
        extraPools: extraPools,
        allPools: allPools
    };
}

function formatResetCountdown(isoStr, nowMs) {
    if (typeof isoStr !== "string" || isoStr.trim() === "") {
        return "";
    }
    var targetMs = Date.parse(isoStr.trim());
    if (!isFinite(targetMs)) {
        return "";
    }
    var now = (typeof nowMs === "number" && isFinite(nowMs)) ? nowMs : Date.now();
    var diff = targetMs - now;
    if (diff <= 0) {
        return "";
    }
    if (diff < 60000) {
        return "< 1m";
    }

    var totalMinutes = Math.floor(diff / 60000);
    var totalHours = Math.floor(totalMinutes / 60);
    if (totalHours >= 24) {
        var days = Math.floor(totalHours / 24);
        var remHours = totalHours % 24;
        return remHours > 0 ? (days + "d " + remHours + "h") : (days + "d");
    }
    if (totalHours > 0) {
        var remMinutes = totalMinutes % 60;
        return remMinutes > 0 ? (totalHours + "h " + remMinutes + "m") : (totalHours + "h");
    }
    return totalMinutes + "m";
}

function formatRelativeAge(isoOrMs, nowMs) {
    var ts;
    if (typeof isoOrMs === "number") {
        ts = isoOrMs;
    } else if (typeof isoOrMs === "string" && isoOrMs.trim() !== "") {
        ts = Date.parse(isoOrMs.trim());
    } else {
        return "";
    }
    if (!isFinite(ts) || ts <= 0) {
        return "";
    }

    var now = (typeof nowMs === "number" && isFinite(nowMs)) ? nowMs : Date.now();
    var diff = now - ts;
    if (diff < 60000) {
        return "Just now";
    }
    var minutes = Math.floor(diff / 60000);
    if (minutes < 60) {
        return minutes + "m ago";
    }
    var hours = Math.floor(minutes / 60);
    if (hours < 24) {
        return hours + "h ago";
    }
    var days = Math.floor(hours / 24);
    return days + "d ago";
}

function elapsedWindowPct(resetIsoStr, windowMs, nowMs) {
    if (typeof resetIsoStr !== "string" || resetIsoStr.trim() === "" || !(windowMs > 0)) {
        return -1;
    }
    var resetMs = Date.parse(resetIsoStr.trim());
    if (!isFinite(resetMs)) {
        return -1;
    }
    var now = (typeof nowMs === "number" && isFinite(nowMs)) ? nowMs : Date.now();
    var remainingMs = resetMs - now;
    if (remainingMs <= 0) {
        return 100;
    }
    if (remainingMs >= windowMs) {
        return 0;
    }
    return clampPct(((windowMs - remainingMs) / windowMs) * 100);
}

function sanitizeHistoryList(historyArray) {
    if (!Array.isArray(historyArray)) {
        return [];
    }
    var out = [];
    for (var i = 0; i < historyArray.length; i++) {
        var entry = historyArray[i];
        if (!entry || typeof entry !== "object") {
            continue;
        }
        var ts = Number(entry.t);
        if (!isFinite(ts) || ts <= 0) {
            continue;
        }
        var fiveH = clampPct(entry.fiveHourRemainingPct);
        var weekly = clampPct(entry.weeklyRemainingPct);
        if (fiveH === null && weekly === null) {
            continue;
        }
        out.push({
            t: ts,
            fiveHourRemainingPct: fiveH,
            weeklyRemainingPct: weekly
        });
    }
    out.sort(function(a, b) { return a.t - b.t; });
    if (out.length > TREND_MAX_POINTS) {
        out = out.slice(out.length - TREND_MAX_POINTS);
    }
    return out;
}

function appendTrendPoint(historyArray, fetchedAtIso, primaryFiveHourPct, primaryWeeklyPct) {
    var points = sanitizeHistoryList(historyArray);
    var ts = typeof fetchedAtIso === "number"
        ? fetchedAtIso
        : (typeof fetchedAtIso === "string" && fetchedAtIso.trim() !== "" ? Date.parse(fetchedAtIso.trim()) : NaN);

    if (!isFinite(ts) || ts <= 0) {
        return points;
    }

    var fiveH = clampPct(primaryFiveHourPct);
    var weekly = clampPct(primaryWeeklyPct);
    if (fiveH === null && weekly === null) {
        return points;
    }

    var newPoint = {
        t: ts,
        fiveHourRemainingPct: fiveH,
        weeklyRemainingPct: weekly
    };

    var cutoff = ts - SEVEN_DAYS_MS;
    var pruned = [];
    var merged = false;
    for (var i = 0; i < points.length; i++) {
        var existing = points[i];
        if (existing.t < cutoff || existing.t > ts + 300000) {
            continue;
        }
        if (!merged && Math.abs(ts - existing.t) < TREND_DEDUP_WINDOW_MS) {
            pruned.push(newPoint);
            merged = true;
        } else {
            pruned.push(existing);
        }
    }

    if (!merged) {
        pruned.push(newPoint);
    }

    pruned.sort(function(a, b) { return a.t - b.t; });
    if (pruned.length > TREND_MAX_POINTS) {
        pruned = pruned.slice(pruned.length - TREND_MAX_POINTS);
    }
    return pruned;
}

function parseHistoryJson(raw) {
    if (typeof raw !== "string" || raw.trim() === "") {
        return [];
    }
    try {
        var parsed = JSON.parse(raw);
        return sanitizeHistoryList(parsed);
    } catch (e) {
        return [];
    }
}

function serializeHistoryJson(points) {
    return JSON.stringify(sanitizeHistoryList(points));
}
