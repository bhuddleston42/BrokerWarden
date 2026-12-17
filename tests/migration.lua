local root = arg[1] or "."
local function loadImporter(kind, legacy, current)
    local calls = 0
    C_AddOns = {
        GetAddOnMetadata=function(_, key)
            if kind=="absent" then return end
            if key=="Title" then return "Previous display" end
            if kind~="old" and key=="X-BrokerSteward-Import" then return "1" end
        end,
        IsAddOnLoaded=function()return kind=="loaded" end,
        LoadAddOn=function(name)
            assert(name=="BrokerWarden")
            calls=calls+1
            if kind=="disabled" then return nil,"DISABLED" end
            if kind=="error" then error("unavailable") end
            BrokerWardenDB=legacy
            return true
        end
    }
    BrokerStewardDB=current
    BrokerWardenDB=kind=="loaded" and legacy or nil
    local B={}
    assert(loadfile(root.."/Migrate.lua"))("BrokerSteward",B)
    return B,function()return calls end
end

local old={off=false,bars={{pins={Gold="Right"},order={"Bags","Gold"},name="Anchor",x=.25,y=.75}},
    mode={Bags=1},format={Bags="Text"},limit={Bags=92},moreBar={Gold=1}}
local function equal(a,b)
    if type(a)~="table" then assert(a==b) return end
    assert(type(b)=="table" and a~=b)
    for k,v in pairs(a) do equal(v,b[k]) end
    for k in pairs(b) do assert(a[k]~=nil) end
end
local function checkCopy(source)
    local B,calls=loadImporter("import",source)
    local db=B.OpenSettings(false)
    equal(source,db)
    assert(calls()==1 and BrokerStewardDB==db)
    db.off=not db.off
    assert(db.off~=source.off)
    B,calls=loadImporter("import",source,db)
    assert(B.OpenSettings(true)==db and calls()==0)
    assert(loadImporter("loaded",source).OpenSettings(false).off==source.off)
end
checkCopy(old)
local renamed={["Daylight Outgoing Mail"]="Mail Steward",["Forever Guide"]="Guide Steward",
    BagSteward="Bag Steward",["Happy Camper LDB"]="Happy Camper"}
local ldb={GetDataObjectByName=function(self,key) return self[key] end}
local function checkPositions(source)
    local B=loadImporter("import",source)
    local db=B.OpenSettings(false)
    for from,to in pairs(renamed) do
        B.MigrateBroker(db,ldb,to)
        B.MigrateBroker(db,ldb,to)
        local function moved(before,after)
            if not before then return end
            local want=before[to]
            if want==nil then want=before[from] end
            assert(after[from]==nil and after[to]==want)
        end
        for _,key in ipairs({"mode","format","full","limit","moreBar"}) do moved(source[key],db[key]) end
        for i,bar in ipairs(source.bars or {}) do moved(bar.pins,db.bars[i].pins) end
    end
    for i,bar in ipairs(source.bars or {}) do
        local have,expected={},{}
        for _,key in ipairs(bar.order or {}) do have[key]=true end
        for _,key in ipairs(bar.order or {}) do
            if not have[renamed[key]] then expected[#expected+1]=renamed[key] or key end
        end
        equal(expected,db.bars[i].order or {})
    end
    assert(db.off==source.off)
end
checkPositions({off=false,bars={{order={"Daylight Outgoing Mail","GPS","Forever Guide","Mail Steward"},
    pins={BagSteward="Left"}},{order={"Happy Camper LDB","Daylight Outgoing Mail"}}},
    mode={["Daylight Outgoing Mail"]="More"},moreBar={["Daylight Outgoing Mail"]=2},
    format={["Forever Guide"]="Icon"},limit={BagSteward=80,["Bag Steward"]=100},
    full={BagSteward=true,["Bag Steward"]=false,["Happy Camper LDB"]=false}})
local delayed=loadImporter("absent")
local waiting={mode={BagSteward="Hidden"}}
ldb.BagSteward={}
delayed.MigrateBroker(waiting,ldb,"Bag Steward")
assert(waiting.mode.BagSteward=="Hidden")
ldb.BagSteward=nil
delayed.MigrateBroker(waiting,ldb,"Bag Steward")
assert(waiting.mode["Bag Steward"]=="Hidden" and waiting.mode.BagSteward==nil)
assert(not loadImporter("absent").OpenSettings(false).off)
assert(not loadImporter("absent").OpenSettings(true).off)
assert(not loadImporter("import").OpenSettings(false).off)
-- The original addon can be absent, disabled, or already loaded through OptionalDeps.
local disabled,loads=loadImporter("old",old)
assert(not disabled.OpenSettings().off and loads()==0)
local function running(previous,current)
    local B,calls=loadImporter("old",previous,current)
    C_AddOns.IsAddOnLoaded=function(name) return name=="BrokerWarden" end
    BrokerWardenDB=previous
    SLASH_BROKERWARDEN1="/brokerwarden"
    SlashCmdList={BROKERWARDEN=function() end}
    local result=B.OpenSettings()
    assert(calls()==0 and B.previousDisplay and previous.off)
    assert(B.OpenSettings()==result)
    return result,B
end
local original={off=false,bars={{pins={Gold="Right"}}}}
local adopted=running(original)
assert(not adopted.off and not BrokerWardenDB.off and adopted.bars[1].pins.Gold=="Right")
adopted.bars[1].pins.Gold="Left"
assert(BrokerWardenDB.bars[1].pins.Gold=="Right")
local live={off=false,bars={{x=.6}}}
assert(running({off=true,bars={{x=.2}}},live)==live and live.bars[1].x==.6)
local pending={off=false,pendingImport=true}
local resumed,bridge=running({off=false,bars={{x=.4}}},pending)
assert(resumed==pending and bridge.recoveredLayout.bars[1].x==.4)
assert(not loadImporter("absent",nil,pending).OpenSettings().pendingImport)
SlashCmdList=nil
SLASH_BROKERWARDEN1=nil
for _,kind in ipairs({"disabled","error"}) do
    local fresh=loadImporter(kind,old).OpenSettings(false)
    assert(fresh==BrokerStewardDB and not fresh.off and fresh.pendingImport)
    local later=loadImporter("import",old,fresh)
    assert(later.OpenSettings()==fresh and later.recoveredLayout.bars[1].x==.25)
    local saved={off=true}
    assert(loadImporter(kind,old,saved).OpenSettings()==saved and saved.off)
end
-- A preset disabled the data reader. Load only the marked manifest on this character.
local B=loadImporter("disabled",old)
local enabled=false
function UnitGUID() return "fixture" end
function C_AddOns.GetAddOnEnableState(_,id) assert(id=="fixture") return 0 end
function C_AddOns.EnableAddOn(n,id) assert(n=="BrokerWarden" and id=="fixture") enabled=true end
function C_AddOns.DisableAddOn(n,id) assert(n=="BrokerWarden" and id=="fixture") enabled=false end
function C_AddOns.LoadAddOn()
    if not enabled then return nil,"DISABLED" end
    BrokerWardenDB=old
    return true
end
equal(old,B.OpenSettings())
assert(not enabled)
BrokerStewardDB=nil
function C_AddOns.LoadAddOn()
    if not enabled then return nil,"DISABLED" end
    error("reader failure")
end
assert(B.OpenSettings().pendingImport and not enabled)
-- Optional real per-character fixtures are read in isolation, never written.
for i=2,#arg do
    local chunk=assert(loadfile(arg[i]))
    local env={}
    setfenv(chunk,env)
    chunk()
    if env.BrokerWardenDB then
        checkCopy(env.BrokerWardenDB)
        checkPositions(env.BrokerWardenDB)
    else
        assert(loadImporter("import",nil).OpenSettings(false).off==false)
    end
end
print("PASS settings migration, fresh installs, existing edits, disabled/failed importer and optional predecessor", #arg-1, "character fixtures")

assert(loadImporter("import",nil).NoLegacyLayout()==true)
assert(loadImporter("import",old).NoLegacyLayout()==false)
assert(loadImporter("error").NoLegacyLayout()==nil)
