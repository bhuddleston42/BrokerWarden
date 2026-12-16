local _, B = ...
local legacy = "BrokerWarden"
local api = C_AddOns
local function metadata(field)
    if not (api and api.GetAddOnMetadata) then return end
    local ok, value = pcall(api.GetAddOnMetadata, legacy, field)
    if ok then return value end
end

-- Only the manifest shipped with this update may load the old save. Never
-- start a second broker display or steal a running copy's slash commands.
local importer = metadata("X-BrokerSteward-Import") == "1"
if not importer and (metadata("Title") or api and api.IsAddOnLoaded and api.IsAddOnLoaded(legacy)) then
    B.conflict = true
    print("Broker Steward found an older Broker Warden installation. Replace both folders with the ones from the same update, then restart WoW.")
    return
end

local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for k, v in pairs(value) do result[k] = copy(v) end
    return result
end

-- Apply each rename only after that provider has actually upgraded. A
-- character can have different providers enabled, or load one much later.
local previous = {
    ["Mail Steward"]="Daylight Outgoing Mail",
    ["Guide Steward"]="Forever Guide",
    ["Bag Steward"]="BagSteward",
    ["Happy Camper"]="Happy Camper LDB",
}
local function move(t,old,new)
    if not t or t[old]==nil then return end
    if t[new]==nil then t[new]=t[old] end
    t[old]=nil
end
local function rename(db,old,new)
    for _,field in ipairs({"mode","format","full","limit","moreBar"}) do
        move(db[field],old,new)
    end
    for _,bar in ipairs(db.bars or {}) do
        move(bar.pins,old,new)
        local at,exists
        for i,name in ipairs(bar.order or {}) do
            if name==old then at=i elseif name==new then exists=true end
        end
        if at then
            if exists then table.remove(bar.order,at) else bar.order[at]=new end
        end
    end
end
local migrated={}
function B.ResetMigrations() migrated={} end
function B.MigrateBroker(db,ldb,name)
    local old=previous[name]
    if old and not migrated[name] and not ldb:GetDataObjectByName(old) then
        rename(db,old,name)
        migrated[name]=true
    end
    return old
end

function B.OpenSettings(forge)
    -- Called only after our own per-character SavedVariables have loaded.
    if type(BrokerStewardDB) == "table" then return BrokerStewardDB end
    if importer then
        if not api.IsAddOnLoaded(legacy) then
            local ok, loaded, reason = pcall(api.LoadAddOn, legacy)
            if not ok or not loaded then
                -- Keep the destination unset. A disabled importer or failed
                -- load must not turn an empty layout into the permanent one.
                if reason ~= "DISABLED" then
                    print("Broker Steward could not load the settings importer. Check that it is enabled and reload to retry.")
                end
                return
            end
        end
        if type(BrokerWardenDB) == "table" then
            BrokerStewardDB = copy(BrokerWardenDB)
        end
    end
    BrokerStewardDB = BrokerStewardDB or {off = not forge}
    return BrokerStewardDB
end
