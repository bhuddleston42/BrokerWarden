local root=arg[1] or "."
local function loadPart(file,W)
    assert(loadfile(root.."/"..file))("BrokerSteward",W)
end
strmatch=string.match
local loggedIn=false
function IsLoggedIn() return loggedIn end
local startup
function CreateFrame()
    return {RegisterEvent=function() end,SetScript=function(_,_,fn) startup=fn end}
end
C_Timer={After=function(_,fn) fn() end}
local id,player="first","A"
function UnitGUID() return id end
function UnitName() return player end
function GetRealmName() return "Realm" end
function InCombatLockdown() return false end
local reloads=0
function ReloadUI() reloads=reloads+1 end
local function embed()
    LibStub=nil
    SlashCmdList={}
    loadPart("Libs/LibStub.lua")
    loadPart("Libs/StewardProfiles.lua")
end
embed()
SLASH_TEST1="/Rl"
startup()
assert(not SlashCmdList.STEWARDRELOAD)
SLASH_TEST1=nil
loggedIn=true
hash_EmoteTokenList={["/RL"]=true}
embed()
assert(not SlashCmdList.STEWARDRELOAD)
hash_EmoteTokenList=nil
embed()
local handler=assert(SlashCmdList.STEWARDRELOAD)
loadPart("Libs/StewardProfiles.lua")
assert(handler==SlashCmdList.STEWARDRELOAD)
handler()
assert(reloads==1)
local W={}
loadPart("Migrate.lua",W)
loadPart("Profiles.lua",W)
local t={off=true,unrelated=1,bars={{pins={A="Left"},order={"A","B"}},{pins={}},{pins={}}},
    mode={A=2},format={A="Text"},full={A=false},limit={A=42},moreBar={}}
local function open(db)
    W.OpenProfiles(db,function() end)
    return assert(W.profiles)
end
local m=open(t)
local name,initial=m:Current()
assert(name=="A - Realm" and rawget(t,"bars")==nil and t.bars==initial.bars)
assert(initial.off==nil and initial.unrelated==nil and t.off and t.unrelated==1)
assert(m:Change("rename",nil,"B - Realm"))
id,player="second","B"
local db=m.options.defaults()
db.off=false
local other=open(db)
assert(other:Current()=="B - Realm (2)")
assert(other:Change("copy","B - Realm"))
db.bars[1].order[1]="changed"
db.bars[1].pins.A="Center"
assert(t.bars[1].order[1]=="A" and t.bars[1].pins.A=="Left" and not db.off)
assert(other:Change("select","B - Realm"))
assert(other:Change("rename",nil,"Shared"))
assert(m:Current()=="Shared" and other:Count("Shared")==2)
assert(not other:Change("new",nil," shared "))
assert(not other:Change("rename",nil,"|cffffffff"))
assert(other:Change("duplicate",nil,"Independent"))
assert(not other:Change("delete","Shared"))
assert(other:Change("delete","B - Realm (2)"))
assert(other:Change("reset") and not next(db.mode) and not db.off)
assert(other:Change("select","Shared"))
assert(other:Change("copy","Independent"))
assert(other:Count("Shared")==2)
local function clone(v)
    if type(v)~="table" then return v end
    local t={}
    for k,value in pairs(v) do t[k]=clone(value) end
    return t
end
local buffer
C_EncodingUtil={
    SerializeCBOR=function(t) buffer=clone(t) return "bytes" end,
    EncodeBase64=function(b) assert(b=="bytes") return "encoded" end,
    DecodeBase64=function(s) assert(s=="encoded") return "bytes" end,
    DeserializeCBOR=function(b) assert(b=="bytes") return clone(buffer) end,
}
local code=assert(other:Encode())
assert(other:Change("import",nil,"Imported",code) and other:Current()=="Imported")
assert(not other:Decode(code.."bad") and not other:Decode("Other!1!encoded"))
assert(not other:Decode(string.rep("z",65537)))
for _,edit in ipairs({
    function(t) t.off=false end,
    function(t) t.bars[3]=nil end,
    function(t) t.bars[1].pins.A="wrong" end,
    function(t) t.bars[2].name="Anchor" end,
    function(t) t.bars[3].x=0/0 end,
    function(t) t.mode.X=10 end,
    function(t) t.full.A="false" end,
    function(t) t.bars[1].order={[9]="A"} end,
}) do
    code=assert(other:Encode())
    edit(buffer)
    assert(not other:Change("import",nil,"Bad",code) and other:Current()=="Imported")
end
assert(other:Change("select","Shared"))
id,player="first","Renamed"
local reload=open({off=true})
assert(reload:Current()=="Shared" and reload:Count("Shared")==2)
assert(not LibStub("StewardProfiles-1.0"):Open({version=2},{},m.options))
-- A Forever character can have a surname and no realm at all.
local lib=LibStub("StewardProfiles-1.0")
local account={}
GetRealmName=function() return "" end
RegionalUniqueNamesEnabled=function() return true end
UnitName=function() return "Test","Family" end
local first=assert(lib:Open(account,nil,m.options))
assert(first:Current()=="Test Family")
id="other"
local second=assert(lib:Open(account,nil,m.options))
assert(second:Current()=="Test Family (2)")
UnitName=function() return nil end
GetRealmName=function() return nil end
assert(lib:Open(account,nil,m.options):Current()=="Test Family (2)")
id="another"
assert(lib:Open(account,nil,m.options):Current()=="My profile")
id="late"
UnitFullName=function() return "Third","Family" end
assert(lib:Open(account,nil,m.options):Current()=="Third Family")
id=nil
assert(not lib:Open(account,nil,m.options))
assert(#first:List()==4)
Enum={GameRule={HardcoreRuleset=1,PvPRuleset=2,RPRuleset=3}}
local flags={}
C_GameRules={IsGameRuleActive=function(k) return flags[k] end}
GetRealmName=function() return "" end
local modes={}
for _,case in ipairs({
    {false,false,false,"PvE"}, {false,true,false,"PvP"}, {true,true,true,"Hardcore"},
    {false,false,true,"RP"}, {false,true,true,"RPvP"},
}) do
    flags=case
    id=case[4]
    local m=assert(lib:Open(modes,nil,first.options))
    assert(m:Current()=="Third Family - "..id)
    assert(m:Count(m:Current())==1)
end
assert(#first:List()==4)
flags={}
id="PvE"
local original=assert(lib:Open(modes,nil,first.options))
assert(original:Current()=="Third Family - PvE")
assert(original:Change("rename",nil,"Custom layout"))
flags={false,false,false}
assert(lib:Open(modes,nil,first.options):Current()=="Custom layout")
id="unavailable"
C_GameRules.IsGameRuleActive=function() error("unavailable") end
assert(lib:Open(modes,nil,first.options):Current()=="Third Family")
print("PASS PvE, PvP, Hardcore, RP, RPvP, custom names and missing rule data")
print("PASS profile migration, alias collisions, independent copies, sharing, rename, re-login and transfer validation")

-- An old fresh install saved only off=true and the generated empty profile.
id="blank"
UnitName=function() return "Example","Family" end
local function previous(edit,flags,legacyEmpty)
    local layout=m.options.defaults()
    BrokerStewardProfilesDB={}
    local test=assert(lib:Open(BrokerStewardProfilesDB,layout,m.options))
    if edit then edit(test,select(2,test:Current())) end
    W.NoLegacyLayout=function() return legacyEmpty end
    local character=flags or {off=true}
    open(character)
    return character
end
local repaired=previous(nil,nil,true)
assert(not repaired.off and repaired.visibilityChecked)
repaired.off=true
open(repaired)
assert(repaired.off)
assert(previous(nil,{off=true,visibilityChecked=true},true).off)
assert(previous(nil,{off=true,pendingImport=true},true).off)
assert(previous(nil,nil,false).off)
local waiting=previous(nil,nil,nil)
assert(waiting.off and not waiting.visibilityChecked)
W.NoLegacyLayout=function() return true end
open(waiting)
assert(not waiting.off)
assert(previous(function(_,l) l.bars[1].x=.5 end,nil,true).off)
assert(previous(function(_,l) l.mode.Gold="Hidden" end,nil,true).off)
assert(previous(function(model) model.store.assignments.second=model:Current() end,nil,true).off)
assert(previous(function(model) assert(model:Change("rename",nil,"Custom")) end,nil,true).off)
print("PASS automatic recovery of old blank defaults and protection of prior choices")
