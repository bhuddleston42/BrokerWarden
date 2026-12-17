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

-- Only the marked, data-only reader is eligible. A preset may have disabled
-- it. Preserve that choice and never change the account-wide enabled state.
local function readLegacy()
    if api.IsAddOnLoaded(legacy) then return true end
    local loaded,reason=api.LoadAddOn(legacy)
    if loaded or reason~="DISABLED" then return loaded end
    local id=UnitGUID and UnitGUID("player")
    if type(id)~="string" or (issecretvalue and issecretvalue(id)) or id==""
        or (InCombatLockdown and InCombatLockdown()) or not api.EnableAddOn
        or not api.DisableAddOn or not api.GetAddOnEnableState
        or api.GetAddOnEnableState(legacy,id)~=0 then return false end
    local ok,result=pcall(function()
        api.EnableAddOn(legacy,id)
        return api.LoadAddOn(legacy)
    end)
    api.DisableAddOn(legacy,id)
    return ok and result
end

-- Check the old per-character save only for an unclaimed default layout.
-- An unreadable save is unknown. Retry next login rather than overwriting it.
function B.NoLegacyLayout()
    if not importer then return true end
    local ok,loaded=pcall(readLegacy)
    if ok and loaded then return BrokerWardenDB==nil end
end

function B.OpenSettings()
    -- Called only after our own per-character SavedVariables have loaded.
    local current = type(BrokerStewardDB) == "table" and BrokerStewardDB or nil
    if current and not current.pendingImport then return current end
    if importer then
        local ok,loaded=pcall(readLegacy)
        if not ok or not loaded then
            BrokerStewardDB=current or {off=false,pendingImport=true}
            return BrokerStewardDB
        end
        if current then
            -- After a deferred import, keep the player's active layout intact.
            if type(BrokerWardenDB) == "table" and type(BrokerWardenDB.bars) == "table" then
                B.recoveredLayout = copy(BrokerWardenDB)
            else
                current.pendingImport = nil
            end
            return current
        elseif type(BrokerWardenDB) == "table" then
            BrokerStewardDB = copy(BrokerWardenDB)
        end
    end
    BrokerStewardDB = current or BrokerStewardDB or {off=false}
    return BrokerStewardDB
end
