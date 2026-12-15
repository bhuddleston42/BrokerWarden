local _, W = ...
local min,max,abs = math.min,math.max,math.abs
local function rect(f)
    if not f or (f.IsForbidden and f:IsForbidden()) or not f:IsVisible() then return end
    local x,y,w,h = f:GetRect()
    if not x or not y or not w or not h or w < 24 or h < 7 then return end
    local scale = f:GetEffectiveScale()/UIParent:GetEffectiveScale()
    return x*scale,y*scale,w*scale,h*scale
end

-- Forge origins are one pixel. Use the visible children, including unnamed
-- secure unit frames. Never parent or anchor a secure frame to our widgets.
local function bounds(name)
    local f = _G[name]
    if not name:match("^ForeverForgeUIGroup_") then return rect(f) end
    if not f or not f:IsVisible() then return end
    local l,b,r,t
    for _,child in ipairs({f:GetChildren()}) do
        local x,y,w,h = rect(child)
        if x then
            l,b = min(l or x,x), min(b or y,y)
            r,t = max(r or x+w,x+w), max(t or y+h,y+h)
        end
    end
    if l then return l,b,r-l,t-b end
end

local function target(name)
    local ok,x,y,w,h = pcall(bounds,name)
    if ok and x and w>=72 and w<UIParent:GetWidth()*.98 and h<UIParent:GetHeight()*.9 then
        return x,y,w,h
    end
end

local function candidates()
    local list = {}
    local ok,children=pcall(function() return {UIParent:GetChildren()} end)
    for _,f in ipairs(ok and children or {}) do
        if not (f.IsForbidden and f:IsForbidden()) then
            local n = f:GetName()
            if n and _G[n]==f and not n:match("^BrokerSteward")
                and not n:find("Tooltip") and not n:find("DropDown") and not n:find("Mover")
                and target(n) then list[n]=true end
        end
    end
    if not ok then
        for n in pairs(_G) do
            if type(n)=="string" and n:match("^ForeverForgeUIGroup_") and target(n) then list[n]=true end
        end
    end
    for _,n in ipairs({"Minimap","ChatFrame1","PlayerFrame","TargetFrame","ObjectiveTrackerFrame"}) do
        if target(n) then list[n]=true end
    end
    return list
end

local function dock(name,side,height)
    local x,y,w,h = target(name)
    if not x then return end
    local bottom = side=="above" and (y+h+3) or (y-height-3)
    if bottom<0 or bottom+height>UIParent:GetHeight() then return end
    return x+w/2,bottom,max(160,w)
end

local function nearest(bar)
    if IsShiftKeyDown() then return end
    local x,y = GetCursorPosition()
    local s = UIParent:GetEffectiveScale()
    x,y = x/s,y/s
    local best,score
    for n in pairs(bar.candidates) do
        local l,b,w,h = target(n)
        if l and x>=l-10 and x<=l+w+10 then
            for _,side in ipairs({"above","below"}) do
                local d = abs(y-(side=="above" and b+h or b))
                local cx,by,width = dock(n,side,bar:GetHeight())
                if cx and d<=22 and (not score or d<score) then
                    best,score={name=n,side=side,x=cx,y=by,width=width},d
                end
            end
        end
    end
    return best
end

local function position(bar)
    local p = bar.config
    if p.name then
        local x,y,w = dock(p.name,p.side,bar:GetHeight())
        if x then return x,y,w end
    end
    -- Leave the top-center guide arrow clear on fresh Daylight/EUI layouts.
    if W.leftStart and not p.x and not p.y and not p.name then
        local width=p.width or min(bar.index==1 and 920 or 380,UIParent:GetWidth()*.44)
        return 10+width/2, UIParent:GetHeight()-bar:GetHeight()-8-(bar.index-1)*65, width
    end
    return (p.x or .5)*UIParent:GetWidth(), p.y and p.y*UIParent:GetHeight()
        or UIParent:GetHeight()-bar:GetHeight()-5-(bar.index-1)*65, p.width or (bar.index==1 and 920 or 380)
end

function W.place(bar)
    if bar.dragging then return end
    local x,y,w = position(bar)
    w = min(w,UIParent:GetWidth()-8)
    x = max(w/2+4,min(x,UIParent:GetWidth()-w/2-4))
    y = max(2,min(y,UIParent:GetHeight()-bar:GetHeight()-2))
    if bar.cx==x and bar.by==y and bar.span==w then return end
    bar.cx,bar.by,bar.span=x,y,w
    bar:ClearAllPoints()
    bar:SetWidth(w)
    bar:SetPoint("BOTTOM",UIParent,"BOTTOMLEFT",x,y)
    return true
end

local preview
function W.movable(bar,handle)
    bar:SetMovable(true)
    bar:SetClampedToScreen(true)
    if bar.SetDontSavePosition then bar:SetDontSavePosition(true) end
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart",function()
        if InCombatLockdown() then return end
        W.close()
        GameTooltip:Hide()
        bar.candidates=candidates()
        bar.dragging=true
        bar:StartMoving()
        if not preview then
            preview=CreateFrame("Frame",nil,UIParent)
            preview:SetFrameStrata("TOOLTIP")
            preview:SetClampedToScreen(true)
            local fill=preview:CreateTexture(nil,"BACKGROUND")
            fill:SetAllPoints()
            fill:SetColorTexture(.035,.13,.15,.94)
            preview.label=W.label(preview,"",13,W.pal.accent)
            preview.label:SetPoint("CENTER")
            preview.label:SetWordWrap(false)
        end
        bar:SetScript("OnUpdate",function(self,elapsed)
            self.wait=(self.wait or 0)-elapsed
            if self.wait>0 then return end
            self.wait=.04
            local p=nearest(self)
            preview:Hide()
            if not p then return end
            preview:SetSize(p.width,self:GetHeight())
            preview:ClearAllPoints()
            preview:SetPoint("BOTTOM",UIParent,"BOTTOMLEFT",p.x,p.y)
            preview.label:SetWidth(p.width-8)
            preview.label:SetText(p.side.."  "..p.name:gsub("^ForeverForgeUIGroup_",""))
            preview:Show()
        end)
    end)
    local function stop()
        if not bar.dragging then return end
        bar:StopMovingOrSizing()
        bar:SetScript("OnUpdate",nil)
        preview:Hide()
        local p=nearest(bar)
        bar.dragging,bar.candidates,bar.cx=nil,nil,nil
        local cfg=bar.config
        cfg.name,cfg.side=p and p.name,p and p.side
        cfg.x=bar:GetCenter()/UIParent:GetWidth()
        cfg.y=bar:GetBottom()/UIParent:GetHeight()
        W.render()
    end
    handle:SetScript("OnDragStop",stop)
    bar:SetScript("OnHide",stop)
end

-- Sample only saved targets. This follows Forge move mode, including scale
-- changes, without touching the other addon's frame tree or scripts.
function W.follow()
    for _,bar in ipairs(W.bars) do
        if bar:IsShown() and bar.config.name and W.place(bar) then W.render() return end
    end
end
