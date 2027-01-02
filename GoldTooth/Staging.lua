local _, addon = ...
GoldTooth = GoldTooth or addon or {}
GoldTooth.Staging = {}

local Staging = GoldTooth.Staging
local DEFAULT_MAX_ENTRIES = 250

-- Initialize the gated staging bucket without touching existing gold history
local function EnsureDB()
    GoldToothDB = GoldToothDB or {}
    if type(GoldToothDB.staging) ~= "table" then
        GoldToothDB.staging = {
            schemaVersion = 1,
            enabled = false,
            maxEntries = DEFAULT_MAX_ENTRIES,
            buckets = {},
        }
    end
    local s = GoldToothDB.staging
    if type(s.buckets) ~= "table" then
        s.buckets = {}
    end
    if type(s.maxEntries) ~= "number" or s.maxEntries < 1 then
        s.maxEntries = DEFAULT_MAX_ENTRIES
    end
    return s
end

function Staging.IsEnabled()
    return EnsureDB().enabled == true
end

function Staging.SetEnabled(state)
    local s = EnsureDB()
    s.enabled = (state == true)
    return s.enabled
end

-- Read a bucket table (creates it lazily if missing)
function Staging.Pull(bucketName)
    if type(bucketName) ~= "string" or bucketName == "" then
        return nil
    end
    local s = EnsureDB()
    if type(s.buckets[bucketName]) ~= "table" then
        s.buckets[bucketName] = {}
    end
    return s.buckets[bucketName]
end

-- Append an entry only when staging is enabled, capping length to prevent bloat
function Staging.AppendCapped(bucketName, entry, customMax)
    if not Staging.IsEnabled() then
        return false
    end
    local bucket = Staging.Pull(bucketName)
    if not bucket then
        return false
    end
    local limit = (type(customMax) == "number" and customMax >= 1) and customMax or EnsureDB().maxEntries
    table.insert(bucket, entry)
    while #bucket > limit do
        table.remove(bucket, 1)
    end
    return true
end

function Staging.ClearBucket(bucketName)
    local s = EnsureDB()
    if bucketName then
        s.buckets[bucketName] = {}
    else
        s.buckets = {}
    end
end

-- Low-risk probe: character, realm, and copper snapshot
function Staging.ProbeSnapshot()
    return Staging.AppendCapped("snapshots", {
        ts     = time(),
        char   = UnitName("player") or "Unknown",
        realm  = GetRealmName() or "Unknown",
        copper = GetMoney() or 0,
    })
end

-- Low-risk probe: lightweight session heartbeat
function Staging.ProbeHeartbeat()
    return Staging.AppendCapped("heartbeat", {
        ts   = time(),
        zone = GetZoneText() or "",
    })
end
