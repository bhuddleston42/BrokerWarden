local addon,W=...
local keys={"bars","mode","format","full","limit","moreBar"}
local function defaults()
    return {bars={{pins={}},{pins={}},{pins={}}},mode={},format={},full={},limit={},moreBar={}}
end

-- Validate imported data only. Existing installs may still have older fields.
local positions={Auto=true,Left=true,Right=true,Center=true,Spread=true}
local fields={x=true,y=true,name=true,side=true,created=true,width=true,rows=true,daylightFade=true,
    pins=true,defaultPosition=true,order=true}
local function between(x,a,b) return type(x)=="number" and x>=a and x<=b end
local function broker(s) return type(s)=="string" and #s>0 and #s<=256 and not s:find("%c") end
local function index(i) return i==1 or i==2 or i==3 end
local function map(t,check)
    if type(t)~="table" then return false end
    for k,v in pairs(t) do if not broker(k) or not check(v) then return false end end
    return true
end
local function position(v) return positions[v]==true end
local function validate(t)
    if type(t)~="table" then return false end
    local allowed=defaults()
    for k in pairs(t) do if not allowed[k] then return false end end
    if type(t.bars)~="table" or #t.bars~=3 then return false end
    for i,b in pairs(t.bars) do
        if not index(i) or type(b)~="table" then return false end
        for k in pairs(b) do if not fields[k] then return false end end
        if not map(b.pins,position)
            or (b.x~=nil and not between(b.x,-1,2)) or (b.y~=nil and not between(b.y,-1,2))
            or (b.width~=nil and not between(b.width,72,9999))
            or (b.rows~=nil and b.rows~=1 and b.rows~=2)
            or (b.created~=nil and type(b.created)~="boolean")
            or (b.daylightFade~=nil and b.daylightFade~="main" and
                not (broker(b.daylightFade) and b.daylightFade:match("^group:.+")))
            or (b.defaultPosition~=nil and not position(b.defaultPosition))
            or (b.name~=nil and (not broker(b.name) or not b.name:match("^[%w_]+$")))
            or ((b.name~=nil or b.side~=nil) and b.side~="above" and b.side~="below") then return false end
        if b.order~=nil then
            if type(b.order)~="table" then return false end
            local n=0
            for k,v in pairs(b.order) do
                if not between(k,1,#b.order) or k%1~=0 or not broker(v) then return false end
                n=n+1
            end
            if n~=#b.order then return false end
        end
    end
    for i=1,3 do if not t.bars[i] then return false end end
    return map(t.mode,function(v) return index(v) or v=="Auto" or v=="More" or v=="Hidden" end)
        and map(t.format,function(v) return v=="Icon" or v=="Text" end)
        and map(t.full,function(v) return type(v)=="boolean" end)
        and map(t.limit,function(v) return between(v,24,9999) end)
        and map(t.moreBar,index)
end

-- Before 0.3.1 a first login outside Forge wrote off=true even if the
-- player never touched the display. Recognize only the original empty shape.
local function untouched(value,template)
    if type(value)~="table" then return false end
    for key in pairs(value) do if not template[key] then return false end end
    for key,child in pairs(template) do
        if not untouched(value[key],child) then return false end
    end
    return true
end
local function recoverVisibility(db,m,library)
    if db.visibilityChecked or db.pendingImport then return end
    local name,layout=m:Current()
    if db.off==true and m:Count(name)==1 and untouched(layout,defaults()) then
        -- Ask the profile library for the original generated name, including
        -- realm and ruleset. Never rename or modify the active profile.
        local original=library:Open({},nil,m.options)
        if not original then return end
        if name==original:Current() then
            local empty=W.NoLegacyLayout()
            if empty==nil then return end
            if empty then db.off=false end
        end
    end
    db.visibilityChecked=true
end

function W.OpenProfiles(db,onChange)
    local library=LibStub("StewardProfiles-1.0",true)
    -- This file and the account save were introduced in the same manifest.
    -- An older file list cannot run this adapter. A custom tag is unnecessary.
    if not library then return "The profile library did not load. Check the Broker Steward installation." end
    local seed={}
    for _,k in ipairs(keys) do seed[k]=db[k] end
    local function bind(name,layout)
        -- Only raw character fields (such as off) are serialized here.
        -- All nested bar edits now go directly to the active account profile.
        setmetatable(db,{__index=layout})
        W.ResetMigrations()
    end
    local store=BrokerStewardProfilesDB or {}
    local m,reason=library:Open(store,seed,{
        key=addon,title="Broker Steward",prefix="BrokerSteward!1!",validate=validate,defaults=defaults,
        note="Bars, positions and broker preferences transfer. On/off stays per character.",
        changed=function(name,layout) bind(name,layout) onChange(name) end,
    })
    if not m then return reason or "Could not open the account profile data." end
    BrokerStewardProfilesDB=store
    for _,k in ipairs(keys) do db[k]=nil end
    bind(m:Current())
    W.profiles=m
    recoverVisibility(db,m,library)
    if W.recoveredLayout then
        local old=W.recoveredLayout
        local recovered=defaults()
        for _,key in ipairs(keys) do
            if key~="bars" and old[key] then recovered[key]=old[key] end
        end
        for i,bar in ipairs(recovered.bars) do
            bar=old.bars[i] or bar
            bar.pins=bar.pins or {}
            bar.defaultPosition,bar.align=bar.defaultPosition or bar.align,nil
            recovered.bars[i]=bar
        end
        local base="Imported bars"
        local name,n=base,1
        while m:Exists(name) do
            n=n+1
            name=base.." ("..n..")"
        end
        store.profiles[name]=recovered
        db.pendingImport,W.recoveredLayout=nil,nil
        print("Broker Steward recovered your earlier bars in Profiles under "..name..".")
    end
end
