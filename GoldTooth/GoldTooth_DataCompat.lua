-- GoldTooth_DataCompat.lua
-- Drop-in compatibility helpers for Gold Tooth Suite:
--   1. Event timestamp normalization (`t` -> `ts`) for GoldToothDB.stats.events
--   2. Safe character-key handling for trailing-hyphen keys (e.g. "Leeroy-", "Mankrik-")
-- Preserves full forward compatibility with existing SavedVariables.

GoldTooth = GoldTooth or {}
GoldTooth.Events = GoldTooth.Events or {}

local Events = GoldTooth.Events

---------------------------------------------------------------------------
-- 1. Event Timestamp Helpers (`t` -> `ts`)
---------------------------------------------------------------------------

-- Safe reader: always returns a numeric timestamp (ts -> t -> 0)
function Events.GetTimestamp(entry)
    if type(entry) ~= "table" then
        return 0
    end
    return entry.ts or entry.t or 0
end

-- Idempotent migration: copies legacy `t` to `ts` without dropping history.
-- Leave stripLegacyKey = false during soak testing; pass true only after
-- older builds no longer read `e.t`.
function Events.MigrateTimestamps(db, stripLegacyKey)
    local stats = db and db.stats
    local events = stats and stats.events
    if type(events) ~= "table" then
        return 0
    end

    local migrated = 0
    for i = 1, #events do
        local entry = events[i]
        if type(entry) == "table" then
            if entry.ts == nil and entry.t ~= nil then
                entry.ts = entry.t
                migrated = migrated + 1
            end
            if stripLegacyKey and entry.ts ~= nil and entry.t ~= nil then
                entry.t = nil
            end
        end
    end

    stats.schemaFlags = stats.schemaFlags or {}
    stats.schemaFlags.eventsTSNormalized = true
    return migrated
end

-- Write-side helper: standardizes all new event rows on `ts`
function Events.Append(db, kind, amount, ts)
    if type(db) ~= "table" then
        return nil
    end

    db.stats = db.stats or {}
    db.stats.events = db.stats.events or {}

    local entry = {
        ts = ts or (time and time() or 0),
        kind = kind,
        amount = amount,
    }

    db.stats.events[#db.stats.events + 1] = entry
    return entry
end

---------------------------------------------------------------------------
-- 2. Character-Key Helpers (Trailing-Hyphen Safe)
---------------------------------------------------------------------------

-- Normalizes character keys without assuming a non-empty realm after "-".
--   "Leeroy-"                -> "Leeroy" (or "Leeroy-<fallbackRealm>" if provided)
--   "Leeroy-SomeRealm"       -> "Leeroy-SomeRealm"
--   "Leeroy"                 -> "Leeroy"
function GoldTooth.NormalizeCharKey(charKey, fallbackRealm)
    if type(charKey) ~= "string" then
        return "Unknown"
    end

    local key = charKey:match("^%s*(.-)%s*$")
    if key == "" then
        return "Unknown"
    end

    local name, realm = key:match("^([^%-]+)%-(.*)$")
    if name then
        realm = realm:match("^%s*(.-)%s*$")
        if realm == "" then
            if type(fallbackRealm) == "string" and fallbackRealm ~= "" then
                return name .. "-" .. fallbackRealm:gsub("%s+", "")
            end
            return name
        end
        return name .. "-" .. realm
    end

    return key
end

-- Display helper for UI labels and dropdowns (never leaves a trailing "-")
function GoldTooth.FormatCharDisplay(charKey)
    if type(charKey) ~= "string" or charKey == "" then
        return "Unknown"
    end
    local cleaned = charKey:gsub("%-%s*$", "")
    return cleaned ~= "" and cleaned or "Unknown"
end

-- Filter/comparison helper: treats "Leeroy", "Leeroy-", and normalized keys consistently
function GoldTooth.CharKeysMatch(a, b)
    if a == b then
        return true
    end
    return GoldTooth.NormalizeCharKey(a) == GoldTooth.NormalizeCharKey(b)
end
