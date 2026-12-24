local addon,W=...
local F,L=ForeverForge,LibStub("LibDataBroker-1.1")
local M,widgets,theme
local logo=[[Interface\AddOns\BrokerSteward\Icon.tga]]
local function loaded(name)
    return C_AddOns and C_AddOns.IsAddOnLoaded(name)
end
local forge=F and F.Media and F.Widgets and F.Registry and loaded("ForeverForge_UI")
local function styling()
    if forge then
        local m=F.Media
        local k=F.Config:GetStore("ui"):Get("look","suite")
        return m,F.Widgets,"Forge",m.skins and m.skins[k] and k or m.look
    end
    local d=DaylightUI and DaylightUI.API
    if not (d and d.major==1 and d.Text and d.Skin and d.Colors and d.Accent) then d=nil end
    local e=not d and EllesmereUI
    local style=d and "Daylight" or e and "EUI" or "Blizzard"
    local m,w={},{}
    local ink=d and d.Colors() or {}
    local accent={1,.82,.24}
    local font=STANDARD_TEXT_FONT or [[Fonts\FRIZQT__.TTF]]
    local flags=""
    if d then
        accent={d.Accent()}
        font=d.Font and d.Font() or font
    elseif e then
        local c=e.ELLESMERE_GREEN or {r=.05,g=.82,b=.62}
        accent=e.GetAccentColor and {e.GetAccentColor()} or {c.r,c.g,c.b}
        font=e.GetFontPath and e.GetFontPath() or font
        flags=e.GetFontOutlineFlag and e.GetFontOutlineFlag() or ""
    end
    local palette={text=ink.TEXT or {1,.97,.9},textMuted=ink.LABEL or {.78,.74,.66},
        accent=accent,inset=d and {.15,.15,.17} or {.045,.043,.046}}
    function m:Palette() return palette end
    function m:Label(parent,text,role,size,color)
        local fs
        if d then
            fs=d.Text(parent,role=="display" and "head" or size<13 and "small" or "body","LEFT")
        else
            fs=parent:CreateFontString(nil,"OVERLAY")
            if not fs:SetFont(font,size,flags) then fs:SetFontObject(GameFontNormal) end
            fs:SetShadowOffset(1,-1)
        end
        fs:SetText(text)
        fs:SetWordWrap(false)
        fs:SetTextColor(unpack(role=="display" and accent or color or palette.text))
        return fs
    end
    function m:CreatePanel(parent,variant)
        local inset=variant=="inset"
        if d then
            d.Skin(parent,{window=not inset,bgAlpha=.98,noBevel=inset})
        elseif e then
            local bg=parent:CreateTexture(nil,"BACKGROUND")
            bg:SetAllPoints()
            bg:SetColorTexture(.035,.035,.04,inset and .85 or .96)
            if e.PP and e.PP.CreateBorder then e.PP.CreateBorder(parent,0,0,0,.95,1,"BORDER",1) end
            local edge=parent:CreateTexture(nil,"BORDER")
            edge:SetPoint("TOPLEFT",1,-1)
            edge:SetPoint("TOPRIGHT",-1,-1)
            edge:SetHeight(1)
            edge:SetColorTexture(accent[1],accent[2],accent[3],.9)
        else
            parent:SetBackdrop({bgFile=[[Interface\Buttons\WHITE8X8]],edgeFile=[[Interface\Tooltips\UI-Tooltip-Border]],
                edgeSize=inset and 9 or 14,insets={left=3,right=3,top=3,bottom=3}})
            parent:SetBackdropColor(.045,.035,.025,.97)
            parent:SetBackdropBorderColor(.88,.74,.5,1)
        end
    end
    function w:Toggle(parent,changed)
        local b=CreateFrame("CheckButton",nil,parent)
        b:SetSize(24,24)
        b:SetNormalTexture([[Interface\Buttons\UI-CheckBox-Up]])
        b:SetHighlightTexture([[Interface\Buttons\UI-CheckBox-Highlight]])
        b:SetCheckedTexture([[Interface\Buttons\UI-CheckBox-Check]])
        b:SetScript("OnClick",function(self) changed(self:GetChecked() and true or false) end)
        return b
    end
    function w:EditBox(parent,opts)
        local h=CreateFrame("Frame",nil,parent,"BackdropTemplate")
        h:SetSize(opts.width,opts.height)
        m:CreatePanel(h,"inset")
        local box=CreateFrame("EditBox",nil,h)
        box:SetPoint("TOPLEFT",6,0)
        box:SetPoint("BOTTOMRIGHT",-6,0)
        box:SetAutoFocus(false)
        box:SetFontObject(GameFontHighlightSmall)
        local hint=m:Label(h,"","body",12,palette.textMuted)
        hint:SetPoint("LEFT",6,0)
        box:SetScript("OnTextChanged",function(self) hint:SetShown(self:GetText()=="") end)
        box:SetScript("OnEnterPressed",opts.onEnter)
        h.editBox=box
        function h:SetPlaceholder(t) hint:SetText(t) end
        function h:GetText() return box:GetText() end
        function h:SetText(t) box:SetText(t) hint:SetShown(t=="") end
        function h:Focus() box:SetFocus() box:HighlightText() end
        return h
    end
    return m,w,style
end
local db,look,pal,panel,dirty,ready
local page,tab,which=1,"More",1
local all,visible,sorted={},{},{}
local function position(bar,name)
    local c=bar.config
    return c.pins[name] or c.defaultPosition or (bar.index>1 and c.name and "Spread" or "Auto")
end
local widths,tracked={},{}
local function defaultLimit(name)
    return (name=="BagSteward" or name=="Bag Steward") and 90 or 172
end
local function fullText(name)
    if db.full[name]~=nil then return db.full[name] end
    return name=="GPS" or name=="BE..GPS" or name=="GPS (BE)" or name=="GPS [BE]"
        or name=="GPS (Broker_Everything)" or name=="GPS [Broker_Everything]"
end
local function titleFor(name,o)
    local text=tostring(o.label or ""):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):match("^%s*(.-)%s*$")
    return text~="" and text or name
end
local function captionFor(e)
    local o=e.obj
    local value=o.text or o.value
    if value=="" then value=nil end
    return tostring(value or e.title),value
end
-- Measure the same rendered text as the bar, including embedded art and
-- colour escapes. Keep a little slack for ticking counters and coordinates.
local function measure(e)
    local name=e.name
    local caption=captionFor(e)
    panel.measure:SetText(caption)
    local need=math.ceil(panel.measure:GetStringWidth())
    local limit=fullText(name) and math.huge or db.limit[name] or defaultLimit(name)
    e.naturalWidth=need
    -- Short readouts already have icon and button padding. Reclaim space
    -- immediately when a counter shrinks, even after a longer status label.
    if need<34 then return math.min(limit,math.max(8,need+3)) end
    local old=widths[name]
    if old and old<=limit and (need>=limit and old==limit or
        need<=old and old-need<24) then return old end
    return math.min(limit,math.max(44,need+10))
end
W.bars={}
local function report(err) print("|cffffae57Broker Steward|r  "..tostring(err)) end
local function call(fn,...)
    if type(fn)=="function" then
        local ok,err=pcall(fn,...)
        if not ok then report(err) end
    end
end
function W.label(parent,text,size,color)
    return M:Label(parent,text,"body",size,color or pal.text,nil,look)
end
local function button(parent,w,h,text,action)
    local b=CreateFrame("Button",nil,parent)
    b:SetSize(w,h)
    b:RegisterForClicks("AnyUp")
    local hl=b:CreateTexture(nil,"HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(pal.accent[1],pal.accent[2],pal.accent[3],.18)
    if text then
        b.title=W.label(b,text,13,pal.accent)
        b.title:SetPoint("CENTER")
    end
    b:SetScript("OnClick",action)
    return b
end
local function tip(b)
    GameTooltip:SetOwner(b,b:GetTop()>UIParent:GetHeight()/2 and "ANCHOR_BOTTOM" or "ANCHOR_TOP")
end
local function leave(b)
    if b.hover then
        b.hover=nil
        call(b.entry.obj.OnLeave,b)
        if GameTooltip:IsOwned(b) then GameTooltip:Hide() end
    end
end
local drag,marker
-- Daylight identifies a group member by its settings scope and path. Give
-- each bar its own plugin key but read the same settings as a native area.
-- Daylight then handles mouseover in both directions, combat and the delay.
local fadeAPI,fadeView
local function fadeChoices()
    local keys,labels,areas={"off","main"},{off="Off",main="Follow main bar"},{}
    local native={}
    for _,area in ipairs(fadeAPI.FadeAreas()) do
        if area.scope and area.path and not area.key:match("^plugin%.BrokerSteward%.") then
            native[#native+1]=area
            if area.key=="ActionBars.main" then areas.main=area end
        end
    end
    -- Group numbers are local to a Daylight profile. A saved name must
    -- never select an unrelated group with the same number in another UI.
    for _,g in ipairs(fadeAPI.GetSetting("general","fadeGroups") or {}) do
        if type(g.name)=="string" and g.name~="" and type(g.members)=="table" and type(g.fade)=="table" then
            local key="group:"..g.name
            for _,area in ipairs(native) do
                if g.members[area.scope..":"..area.path] then
                    if not areas[key] then
                        keys[#keys+1]=key
                        labels[key]=g.name
                        areas[key]=area
                    end
                    if area==areas.main then labels.main="Follow main bar ("..g.name..")" end
                end
            end
        end
    end
    return keys,labels,areas
end
local function bindFade(bar,area)
    local id=area and (area.scope..":"..area.path)
    if bar.fadeSource==id then return end
    -- Re-register the same key with no frames to release a previous binding.
    local frames=area and {bar} or {}
    local ok=fadeView.RegisterFade({
        key="bar"..bar.index,scope=area and area.scope,path=area and area.path,
        frames=function() return frames end,
        wake=function()
            return area~=nil and bar:IsShown() and (bar.dragging or drag~=nil or
                (panel:IsShown() and (which==bar.index or panel.configuring)))
        end,
    })
    if ok then bar.fadeSource=id end
    if not area or not ok then bar:SetAlpha(1) end
end
local function syncFades()
    if not fadeView or not ready then return end
    local _,labels,areas=fadeChoices()
    for i,bar in ipairs(W.bars) do
        local key=bar.config.daylightFade or "off"
        bindFade(bar,areas[key])
        local text=labels[key] or (key:sub(7).." (unavailable)")
        if key=="main" and not areas.main then text="Main bar unavailable" end
        if bar.fadeButton then bar.fadeButton.title:SetText(text.."  >") end
        if i==which then
            local short=key=="main" and (areas.main and "Main bar" or "Unavailable") or text
            panel.fade.title:SetText("Fade: "..short.."  >")
        end
    end
end
local function pickFade(owner,i)
    local keys,labels=fadeChoices()
    local cfg=W.bars[i].config
    fadeAPI.Menu(owner,keys,labels,cfg.daylightFade or "off",function(key)
        if W.bars[i].config~=cfg or not labels[key] then return end
        cfg.daylightFade=key~="off" and key or nil
        syncFades()
    end,240)
end
local function initFades()
    local api=theme=="Daylight" and DaylightUI.API
    if not (api and api.For and api.FadeAreas and api.Menu and api.GetSetting) then return end
    local view=api.For(addon)
    if not (view and view.RegisterFade) then return end
    fadeAPI,fadeView=api,view
    if view.On then
        view.On("SettingChanged",function(scope,path)
            if scope=="general" and path=="fadeGroups" then syncFades() end
        end)
        view.On("StyleChanged",syncFades)
    end
end
local function barList(index)
    local list,positions={},{}
    for i,name in ipairs(db.bars[index].order or {}) do positions[name]=i end
    for _,e in ipairs(sorted) do
        if e.mode==index or (index==1 and e.mode=="Auto") then
            list[#list+1]=e
            e.position=positions[e.name] or math.huge
            e.autoIndex=#list
        end
    end
    if next(positions) then
        table.sort(list,function(a,b)
            if a.position==b.position then return a.autoIndex<b.autoIndex end
            return a.position<b.position
        end)
    end
    return list
end

-- Insert before a named neighbor, retaining the slots of temporarily absent
-- providers. An empty target has no neighbor and accepts the first broker.
local function insertAt(name,index,before,pin)
    if InCombatLockdown() then return end
    local cfg=db.bars[index]
    if pin then cfg.pins[name]=pin end
    if name==before then
        -- Already next in the saved order, but previously in another group.
        if pin then W.render() end
        return
    end
    local order,known={},{}
    for _,n in ipairs(cfg.order or {}) do
        if n~=name then order[#order+1]=n known[n]=true end
    end
    for _,e in ipairs(W.bars[index].entries) do
        if e.name~=name and not known[e.name] then order[#order+1]=e.name end
    end
    local at=#order+1
    for i,n in ipairs(order) do if n==before then at=i break end end
    table.insert(order,at,name)
    cfg.order=order
    db.moreBar[name]=nil
    if not (index==1 and (db.mode[name] or "Auto")=="Auto") then db.mode[name]=index end
    panel.editing=nil
    W.render()
end

local function targetSlot()
    local x,y=GetCursorPosition()
    local scale=UIParent:GetEffectiveScale()
    x,y=x/scale,y/scale
    for i,bar in ipairs(W.bars) do
        if bar:IsShown() then
            local left,bottom,width,height=bar:GetRect()
            if left and x>=left and x<=left+width and y>=bottom and y<=bottom+height then
                local line=height>36 and y<bottom+height/2 and 2 or 1
                local nearest,distance,slot=nil,math.huge,1
                local col=x-left
                for _,b in ipairs(bar.pool) do
                    if not b:IsShown() then break end
                    if b.line>line then break end
                    if b.line==line then
                        -- A gap belongs to the closer edge. Use the physical
                        -- neighbor for placement and its logical slot for order.
                        local d=math.max(0,b.col-col,col-b.col-b:GetWidth())
                        if d<distance then nearest,distance=b,d end
                    else
                        slot=b.slot+1
                    end
                end
                if not nearest then
                    return bar,bar.entries[slot] and bar.entries[slot].name,35,line
                end
                local pin=position(bar,nearest.entry.name)
                local w=nearest:GetWidth()
                if col<nearest.col+w/2 then
                    return bar,nearest.entry.name,nearest.col,line,pin
                end
                local after=bar.entries[nearest.slot+1]
                return bar,after and after.name,nearest.col+w+1,line,pin
            end
        end
    end
end
local function showTarget()
    local bar,_,x,line,pin=targetSlot()
    if not bar or InCombatLockdown() then marker:Hide() return end
    marker:ClearAllPoints()
    marker:SetPoint("TOPLEFT",bar,"TOPLEFT",x-2,-5-(line-1)*26)
    marker.hint:SetText(pin or "")
    marker.hint:ClearAllPoints()
    if bar:GetTop()+24>UIParent:GetHeight() then
        marker.hint:SetPoint("TOP",marker,"BOTTOM",0,-3)
    else
        marker.hint:SetPoint("BOTTOM",marker,"TOP",0,3)
    end
    marker:Show()
end
local function stopDrag(b,drop)
    if drag~=b then return end
    b:SetScript("OnUpdate",nil)
    marker:Hide()
    drag=nil
    local name=b.dragName
    b.dragName=nil
    if drop and not db.off and not InCombatLockdown() then
        local bar,before,_,_,pin=targetSlot()
        if bar then insertAt(name,bar.index,before,pin) end
    end
end
local function broker(parent)
    local b=button(parent,26,24,nil,function(self,key)
        if not self.dragged then call(self.entry.obj.OnClick,self,key) end
    end)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnMouseDown",function(self) self.dragged=nil end)
    b:SetScript("OnDragStart",function(self)
        self.dragged=true
        if drag or InCombatLockdown() or (not parent.pool and not panel.configuring) then return end
        drag,self.dragName=self,self.entry.name
        leave(self)
        if not marker then
            marker=CreateFrame("Frame",nil,UIParent)
            marker:SetFrameStrata("TOOLTIP")
            marker:SetSize(3,26)
            marker.hint=W.label(marker,"",13,pal.accent)
            local fill=marker:CreateTexture(nil,"OVERLAY")
            fill:SetAllPoints()
            fill:SetColorTexture(pal.accent[1],pal.accent[2],pal.accent[3],1)
        end
        self:SetScript("OnUpdate",showTarget)
        showTarget()
    end)
    b:SetScript("OnDragStop",function(self) stopDrag(self,true) end)
    b.icon=b:CreateTexture(nil,"ARTWORK")
    b.icon:SetSize(18,18)
    b.icon:SetPoint("LEFT",4,0)
    -- Scale only the caption (including inline textures), never the icon,
    -- mouse target or drag coordinates.
    b.readout=CreateFrame("Frame",nil,b)
    b.readout:SetAllPoints(b)
    b.text=W.label(b.readout,"",13)
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(false)
    b:SetScript("OnEnter",function(self)
        if drag then return end
        local e=self.entry
        self.hover=true
        if e.obj.OnEnter then call(e.obj.OnEnter,self)
        else
            tip(self)
            if e.obj.OnTooltipShow then call(e.obj.OnTooltipShow,GameTooltip)
            else
                GameTooltip:AddLine(e.title)
                if e.obj.text then GameTooltip:AddLine(tostring(e.obj.text),1,1,1,true) end
            end
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave",leave)
    b:SetScript("OnHide",function(self) stopDrag(self,false) leave(self) end)
    b:SetScript("OnMouseWheel",function(self,d) call(self.entry.obj.OnMouseWheel,self,d) end)
    return b
end
local function paint(b,e,full)
    if b.entry and b.entry.name~=e.name then leave(b) end
    b.entry=e
    local o=e.obj
    local showIcon=full or e.icon
    b.icon:SetShown(showIcon)
    if showIcon then
        b.icon:SetTexture(o.icon or 134400)
        if type(o.iconCoords)=="table" and #o.iconCoords>=4 then b.icon:SetTexCoord(unpack(o.iconCoords))
        else b.icon:SetTexCoord(.05,.95,.05,.95) end
        b.icon:SetVertexColor(o.iconR or 1,o.iconG or 1,o.iconB or 1)
    end
    local scale=not full and e.captionScale or 1
    b.readout:SetScale(scale)
    b.text:ClearAllPoints()
    b.text:SetPoint("LEFT",(showIcon and (full or e.text) and 26 or 4)/scale,0)
    b.text:SetPoint("RIGHT",-4/scale,0)
    b.text:SetShown(full or e.text)
    local caption,value=captionFor(e)
    if full then
        caption=e.title..(e.text and value and value~=e.name and value~=e.title and ("  ·  "..tostring(value)) or "")
    end
    if not full and e.splitSource==caption then caption=e.splitCaption end
    b.text:SetText(caption)
    b:EnableMouseWheel(type(o.OnMouseWheel)=="function")
    b:Show()
end
local function collect()
    all={}
    local titles={}
    for name,o in L:DataObjectIterator() do
        local old=W.MigrateBroker(db,L,name)
        local kind=o.type or (o.text and "data source" or "launcher")
        local mode=db.mode[name] or "Auto"
        local defaultText=kind~="launcher"
        local text=db.format[name]=="Text" or (db.format[name]~="Icon" and defaultText)
        local e={name=name,obj=o,mode=mode,text=text,icon=not text or o.icon~=nil}
        e.title=titleFor(name,o)
        e.old=old
        e.sort=e.title:lower()
        titles[e.sort]=(titles[e.sort] or 0)+1
        -- Changing a label shouldn't promote or demote a broker.
        e.rank=type(mode)=="number" and 0 or (defaultText and 1 or 2)
        all[#all+1]=e
    end
    for _,e in ipairs(all) do
        if titles[e.sort]>1 and e.title~=e.name then e.title=e.title.." ("..e.name..")" end
    end
    table.sort(all,function(a,b)
        if a.sort==b.sort then return a.name<b.name end
        return a.sort<b.sort
    end)
    sorted={}
    for i,e in ipairs(all) do sorted[i]=e end
    table.sort(sorted,function(a,b)
        if a.rank~=b.rank then return a.rank<b.rank end
        return a.name<b.name
    end)
end
local function availableBar()
    for i=2,3 do
        if not W.bars[i]:IsShown() then return i end
    end
end
local function showPage()
    panel.choices:Hide()
    panel.sizing:Hide()
    local edit=panel.configuring
    local bar=W.bars[which]
    local overflow=bar.overflow
    if edit and tab=="More" and not panel.editing then panel.editing=overflow end
    local ordering=tab=="Order"
    local list=ordering and bar.entries or tab=="More" and (panel.editing or overflow)
        or tab=="Bar" and bar.members or all
    local total=#list
    local query=panel.query
    local indices
    if query and query~="" then
        local matches={}
        indices={}
        for index,e in ipairs(list) do
            if e.name:lower():find(query,1,true) or e.sort:find(query,1,true)
                or (e.old and e.old:lower():find(query,1,true)) then
                matches[#matches+1]=e
                indices[#matches]=index
            end
        end
        list=matches
    end
    local pages=math.max(1,math.ceil(#list/panel.limit))
    page=math.max(1,math.min(page,pages))
    local width=math.min(edit and 624 or 330,UIParent:GetWidth()-12)
    local paging=pages>1
    local rows=math.max(1,math.min(panel.limit,total))
    panel:SetSize(width,(edit and 176 or (total>panel.limit and 114 or 84))+26*rows)
    panel.search:SetWidth(width-(edit and 176 or 80))
    panel.clearSearch:SetShown((panel.search.editBox:GetText() or "")~="")
    local scope=tab=="Manage" and "All brokers" or tab=="More" and ("Bar "..which.." overflow") or ("Bar "..which)
    panel.header:SetText(edit and ("Broker Steward   /   "..scope) or scope)
    panel.toggle:SetChecked(edit,true)
    for _,control in ipairs(panel.controls) do control:SetShown(edit) end
    panel.prev:SetShown(paging)
    panel.next:SetShown(paging)
    panel.count:SetShown(paging)
    local free=availableBar()
    panel.add.title:SetText(free and "+ Add bar" or "3 of 3 bars")
    panel.add:SetEnabled(free~=nil)
    panel.remove:SetShown(edit and tab~="Manage" and which>1 and W.bars[which].empty:IsShown())
    panel.rowsButton:SetShown(edit and tab~="Manage")
    if panel.fade then panel.fade:SetShown(edit and tab~="Manage") end
    panel.reset:SetShown(edit and tab~="Manage")
    panel.order:SetShown(edit and tab~="Manage")
    panel.swap.title:SetText(tab=="Manage" and ("Bar "..which) or "Manage all")
    panel.align.title:SetText("Position all  >")
    panel.align:SetShown(edit and tab=="Bar")
    panel.thisBar:SetShown(edit and tab=="More")
    panel.order.title:SetText(ordering and "Done" or "Reorder")
    panel.autoOrder:SetShown(ordering and db.bars[which].order~=nil)
    for _,label in ipairs(panel.columns) do label:SetShown(edit and not ordering) end
    panel.orderLabel:SetShown(ordering)
    panel.count:SetText(page.." / "..pages)
    panel.rowsButton.title:SetText(db.bars[which].rows==2 and "2 rows" or "1 row")
    panel.empty:SetShown(#list==0)
    if #list==0 then
        panel.empty:ClearAllPoints()
        panel.empty:SetPoint("TOPLEFT",16,edit and -127 or -76)
    end
    panel.empty:SetText(indices and "No matching brokers." or ordering and "Drag a broker onto this bar." or tab=="More" and "Everything fits on this bar."
        or tab=="Bar" and "Drag a broker here or choose Manage all." or "No brokers to show.")
    panel.prev:SetEnabled(page>1)
    panel.next:SetEnabled(page<pages)
    for i,row in ipairs(panel.lines) do
        local e=list[(page-1)*panel.limit+i]
        row:SetShown(e~=nil)
        if e then
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT",11,-(edit and 122 or 71)-(i-1)*26)
            row:SetWidth(width-22)
            row.plugin:SetWidth(width-(ordering and 328 or edit and 360 or 22))
            row.pin:SetShown(edit and not ordering and e.mode~="More" and e.mode~="Hidden")
            local owner=type(e.mode)=="number" and e.mode or 1
            row.pin.title:SetText(position(W.bars[owner],e.name).."  >")
            row.spill:SetShown(ordering and not visible[e.name])
            row.mode:SetShown(edit and not ordering)
            row.format:SetShown(edit and not ordering)
            row.sizeButton:SetShown(edit and not ordering and e.text)
            row.index=(page-1)*panel.limit+i
            if indices then row.index=indices[row.index] end
            for _,control in ipairs(row.steps) do
                control:SetShown(ordering)
                control:SetEnabled(control.delta<0 and row.index>1 or control.delta>0 and row.index<total)
            end
            row.sizeButton.title:SetText(fullText(e.name) and "Full  >" or "Ellipsis  >")
            paint(row.plugin,e,true)
            local dest=type(e.mode)=="number" and ("Bar "..e.mode) or e.mode
            if e.mode=="More" and tab=="Manage" then dest="More "..(db.moreBar[e.name] or 1) end
            row.mode.title:SetText(dest.."  >")
            row.format.title:SetText(e.text and "Hide text" or "Show text")
        end
    end
end
function W.close() panel:Hide() end
local function open(i,mode,edit)
    edit=edit~=false
    if panel:IsShown() and which==i and tab==mode and panel.configuring==edit then W.close() return end
    which,tab,page=i,mode,1
    syncFades()
    panel.configuring=edit
    panel.editing=nil
    panel.search.editBox:SetText("")
    panel.search.editBox:ClearFocus()
    local bar=W.bars[i]
    panel:ClearAllPoints()
    if bar:GetBottom()>UIParent:GetHeight()/2 then panel:SetPoint("TOP",bar,"BOTTOM",0,-4)
    else panel:SetPoint("BOTTOM",bar,"TOP",0,4) end
    showPage()
    panel:Show()
end
local modes={"Auto",1,2,3,"More","Hidden"}
local function choose(row,position)
    panel.sizing:Hide()
    local menu=panel.choices
    menu.name=row and row.plugin.entry.name
    local mode=row and row.plugin.entry.mode
    menu.owner=not row and which or position and (type(mode)=="number" and mode or 1) or nil
    for _,b in pairs(menu.options) do b:SetShown(not position) end
    for _,b in pairs(menu.positions) do b:SetShown(position==true) end
    menu.options.More.title:SetText("More "..which)
    menu:ClearAllPoints()
    if row then menu:SetPoint("TOPLEFT",row,"TOPLEFT",0,0)
    else menu:SetPoint("BOTTOMLEFT",panel,"BOTTOMLEFT",11,8) end
    menu:Show()
    GameTooltip:Hide()
end
local function layoutOptions(row)
    local s=panel.sizing
    panel.choices:Hide()
    s.name=row.plugin.entry.name
    s.input:SetPlaceholder(tostring(defaultLimit(s.name)))
    s.input:SetText(tostring(db.limit[s.name] or ""))
    s:ClearAllPoints()
    s:SetPoint("TOPLEFT",row,"TOPLEFT",0,0)
    s:Show()
    GameTooltip:Hide()
end
local function makeSizing(width)
    local s=CreateFrame("Frame",nil,panel)
    panel.sizing=s
    s:SetFrameLevel(panel:GetFrameLevel()+5)
    s:SetSize(width-22,26)
    s:EnableMouse(true)
    local fill=s:CreateTexture(nil,"BACKGROUND")
    fill:SetAllPoints()
    local bg=pal.inset or pal.panel
    fill:SetColorTexture(bg[1],bg[2],bg[3],1)
    local function save(full)
        local text=s.input:GetText()
        local limit=tonumber(text)
        if not full and text~="" and (not limit or limit<24 or limit>9999) then
            report("Enter a width from 24 to 9999 or leave it blank for automatic sizing.")
            s.input:Focus()
            return
        end
        if tab=="More" and not panel.editing then panel.editing=W.bars[which].overflow end
        if not full then db.limit[s.name]=limit end
        db.full[s.name]=full
        widths[s.name]=nil
        s:Hide()
        W.render()
    end
    s.full=button(s,78,24,"Use full",function() save(true) end)
    s.full:SetPoint("LEFT",2,0)
    W.label(s,"Max width",12,pal.textMuted):SetPoint("LEFT",102,0)
    s.input=widgets:EditBox(s,{width=68,height=23,onEnter=function() save(false) end})
    s.input:SetPoint("LEFT",182,0)
    s.input.editBox:SetNumeric(true)
    s.input.editBox:SetMaxLetters(4)
    s.input.editBox:SetScript("OnEscapePressed",function() s:Hide() end)
    s:SetScript("OnHide",function() s.input.editBox:ClearFocus() end)
    s.ellipsis=button(s,117,24,"Use ellipsis",function() save(false) end)
    s.ellipsis:SetPoint("LEFT",256,0)
    button(s,30,24,"X",function() s:Hide() end):SetPoint("RIGHT")
    s:Hide()
end
local function makePanel()
    panel=CreateFrame("Frame","BrokerStewardDrawer",UIParent,"BackdropTemplate")
    panel:Hide()
    panel:SetFrameStrata("DIALOG")
    panel:EnableMouse(true)
    panel:SetClampedToScreen(true)
    panel.limit=math.max(3,math.min(12,math.floor((UIParent:GetHeight()-242)/26)))
    local width=math.min(624,UIParent:GetWidth()-12)
    panel:SetSize(width,146+26*panel.limit)
    M:CreatePanel(panel,"panel",nil,look)
    panel.header=M:Label(panel,"","display",15,pal.text,nil,look)
    panel.header:SetPoint("TOPLEFT",15,-14)
    panel.search=widgets:EditBox(panel,{width=250,height=24})
    panel.search:SetPoint("TOPLEFT",11,-40)
    panel.search:SetPlaceholder("Search brokers")
    local input=panel.search.editBox
    local function clearSearch()
        input:SetText("")
        input:ClearFocus()
    end
    panel.clearSearch=button(panel,54,24,"Clear",clearSearch)
    panel.clearSearch:SetPoint("TOPRIGHT",-11,-40)
    input:HookScript("OnTextChanged",function(self)
        panel.query=(self:GetText() or ""):match("^%s*(.-)%s*$"):lower()
        page=1
        if panel:IsShown() then showPage() end
    end)
    input:SetScript("OnEscapePressed",clearSearch)
    input:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    button(panel,28,26,"X",W.close):SetPoint("TOPRIGHT",-7,-6)
    local function configure(on)
        panel.configuring=on
        if not on then
            panel.editing=nil
            if tab~="More" then tab,page=#W.bars[which].overflow>0 and "More" or "Bar",1 end
        end
        showPage()
    end
    panel.toggle=widgets:Toggle(panel,configure)
    panel.toggle:SetPoint("TOPRIGHT",-116,-8)
    local label=button(panel,78,26,"Configure",function() configure(not panel.configuring) end)
    label:SetPoint("TOPRIGHT",-37,-7)
    panel.swap=button(panel,100,25,"",function()
        panel.editing=nil
        tab=tab=="Manage" and "Bar" or "Manage"
        page=1
        showPage()
    end)
    panel.swap:SetPoint("TOPRIGHT",-10,-67)
    panel.add=button(panel,94,25,"+ Add bar",function()
        local i=availableBar()
        if not i then return end
        db.bars[i].created=true
        W.render()
        open(i,"Bar")
    end)
    panel.add:SetPoint("TOPLEFT",10,-67)
    panel.remove=button(panel,130,25,"Remove empty bar",function()
        if which==1 or not W.bars[which].empty:IsShown() then return end
        db.bars[which].created=nil
        W.close()
        W.render()
        open(1,"Bar")
    end)
    panel.remove:SetPoint("TOPLEFT",108,-67)
    panel.rowsButton=button(panel,64,24,"",function()
        local c=db.bars[which]
        c.rows=c.rows==2 and 1 or 2
        W.render()
    end)
    panel.rowsButton:SetPoint("BOTTOMLEFT",10,9)
    panel.reset=button(panel,84,24,"Reset dock",function()
        local c=db.bars[which]
        c.name,c.side,c.x,c.y=nil,nil,nil,nil
        W.close()
        W.render()
    end)
    panel.reset:SetPoint("BOTTOMLEFT",78,9)
    panel.order=button(panel,84,24,"Reorder",function()
        panel.editing=nil
        tab,page=tab=="Order" and "Bar" or "Order",1
        showPage()
    end)
    panel.order:SetPoint("TOPRIGHT",-114,-67)
    panel.autoOrder=button(panel,104,24,"Reset order",function()
        if InCombatLockdown() then return end
        db.bars[which].order=nil
        W.render()
    end)
    panel.autoOrder:SetPoint("BOTTOMLEFT",170,9)
    panel.align=button(panel,132,24,"",function()
        choose(nil,true)
    end)
    panel.align:SetPoint("BOTTOMLEFT",170,9)
    if fadeView then
        panel.fade=button(panel,166,24,"",function(self) pickFade(self,which) end)
        panel.fade:SetPoint("TOPLEFT",242,-67)
        panel.fade.title:SetWidth(162)
        panel.fade.title:SetWordWrap(false)
    end
    panel.thisBar=button(panel,86,24,"This bar",function()
        tab,page,panel.editing="Bar",1,nil
        showPage()
    end)
    panel.thisBar:SetPoint("BOTTOMLEFT",305,9)
    panel.count=W.label(panel,"",12)
    panel.count:SetPoint("BOTTOMRIGHT",-56,15)
    panel.prev=button(panel,40,24,"<",function() page=page-1 showPage() end)
    panel.prev:SetPoint("BOTTOMRIGHT",-100,9)
    panel.next=button(panel,40,24,">",function() page=page+1 showPage() end)
    panel.next:SetPoint("BOTTOMRIGHT",-9,9)
    panel:EnableMouseWheel(true)
    panel:SetScript("OnMouseWheel",function(_,d) page=page-d showPage() end)
    panel.empty=W.label(panel,"Everything fits on the bars.",13,pal.textMuted)
    local brokerLabel=W.label(panel,"Open broker",12,pal.textMuted)
    local textLabel=W.label(panel,"Bar text",12,pal.textMuted)
    local moveLabel=W.label(panel,"Move to",12,pal.textMuted)
    brokerLabel:SetPoint("TOPLEFT",16,-104)
    textLabel:SetPoint("TOPRIGHT",-202,-104)
    local sizeLabel=W.label(panel,"Width",12,pal.textMuted)
    sizeLabel:SetPoint("TOPRIGHT",-116,-104)
    local pinLabel=W.label(panel,"Position",12,pal.textMuted)
    pinLabel:SetPoint("TOPRIGHT",-285,-104)
    moveLabel:SetPoint("TOPRIGHT",-27,-104)
    panel.orderLabel=W.label(panel,"Bar order including overflow  ·  Drag a broker onto any bar",12,pal.textMuted)
    panel.orderLabel:SetPoint("TOPLEFT",16,-104)
    panel.columns={brokerLabel,textLabel,moveLabel,sizeLabel,pinLabel}
    panel.profiles=button(panel,90,24,"Profiles",function() W.ShowProfiles() end)
    panel.profiles:SetPoint("TOPRIGHT",-71,-40)
    panel.controls={panel.profiles,panel.add,panel.swap,panel.rowsButton,panel.reset,panel.order,brokerLabel,textLabel,moveLabel,sizeLabel,pinLabel}
    panel.lines={}
    for i=1,panel.limit do
        local row=CreateFrame("Frame",nil,panel)
        panel.lines[i]=row
        row:SetSize(width-22,26)
        row:SetPoint("TOPLEFT",11,-92-(i-1)*26)
        row.plugin=broker(row)
        row.plugin:SetWidth(width-196)
        row.plugin:SetPoint("LEFT")
        row.spill=W.label(row,"More",12,pal.textMuted)
        row.spill:SetPoint("RIGHT",-261,0)
        row.steps={}
        for j,caption in ipairs({"First","Up","Down","Last"}) do
            local delta=({-math.huge,-1,1,math.huge})[j]
            local step=button(row,61,24,caption,function()
                local entries=W.bars[which].entries
                local from=row.index
                local to=math.max(1,math.min(#entries,from+delta))
                if from==to or InCombatLockdown() then return end
                local neighbor=entries[to+(to>from and 1 or 0)]
                if not panel.query or panel.query=="" then page=math.ceil(to/panel.limit) end
                insertAt(row.plugin.entry.name,which,neighbor and neighbor.name)
            end)
            step.delta=delta
            step:SetPoint("RIGHT",(j-4)*64,0)
            row.steps[j]=step
        end
        row.mode=button(row,76,24,"",function() choose(row) end)
        row.mode:SetPoint("RIGHT")
        row.mode:SetScript("OnEnter",function(b)
            tip(b)
            GameTooltip:AddLine("Move "..row.plugin.entry.title)
            GameTooltip:AddLine("Choose a bar, send to overflow or hide this broker.",1,1,1,true)
            GameTooltip:AddLine("Auto fills Bar 1. More "..which.." keeps it in Bar "..which.."'s overflow.",1,1,1,true)
            GameTooltip:Show()
        end)
        row.mode:SetScript("OnLeave",function() GameTooltip:Hide() end)
        row.format=button(row,90,24,"",function()
            local e=row.plugin.entry
            -- A narrower label may let this item fit on its bar. Keep this
            -- list's membership until the user switches views or reopens.
            if tab=="More" and not panel.editing then panel.editing=W.bars[which].overflow end
            db.format[e.name]=e.text and "Icon" or "Text"
            W.render()
        end)
        row.format:SetPoint("RIGHT",-167,0)
        row.pin=button(row,76,24,"",function() choose(row,true) end)
        row.pin:SetPoint("RIGHT",-258,0)
        row.pin:SetScript("OnEnter",function(b)
            tip(b)
            GameTooltip:AddLine("Position on this bar")
            GameTooltip:AddLine("Left, Center and Right reserve space first. Auto fills gaps. Spread shares extra space.",1,1,1,true)
            GameTooltip:Show()
        end)
        row.pin:SetScript("OnLeave",function() GameTooltip:Hide() end)
        row.sizeButton=button(row,86,24,"",function() layoutOptions(row) end)
        row.sizeButton:SetPoint("RIGHT",-79,0)
        row.sizeButton:SetScript("OnEnter",function(b)
            local name=row.plugin.entry.name
            tip(b)
            GameTooltip:AddLine(row.plugin.entry.title)
            GameTooltip:AddLine(fullText(name) and "Fits the live text up to the bar width." or
                ("Ellipsis after "..(db.limit[name] or defaultLimit(name)).." UI units."),1,1,1,true)
            GameTooltip:AddLine("Leave the width blank for the default.",1,1,1,true)
            GameTooltip:Show()
        end)
        row.sizeButton:SetScript("OnLeave",function() GameTooltip:Hide() end)
    end
    makeSizing(width)
    -- One inline chooser keeps the destination list inside the drawer, even
    -- on the bottom row. A refresh dismisses it before recycling the rows.
    local menu=CreateFrame("Frame",nil,panel)
    panel.choices=menu
    menu:SetSize(width-22,26)
    menu:SetFrameLevel(panel:GetFrameLevel()+5)
    menu:EnableMouse(true)
    local fill=menu:CreateTexture(nil,"BACKGROUND")
    fill:SetAllPoints()
    local bg=pal.inset or pal.panel
    fill:SetColorTexture(bg[1],bg[2],bg[3],1)
    menu.options={}
    local cell=(width-52)/#modes
    for i,opt in ipairs(modes) do
        local dest=opt
        local choice=button(menu,cell,26,type(dest)=="number" and ("Bar "..dest) or dest,function()
            panel.editing=nil
            db.moreBar[menu.name]=dest=="More" and which or nil
            db.mode[menu.name]=dest
            menu:Hide()
            W.render()
        end)
        choice:SetPoint("LEFT",(i-1)*cell,0)
        menu.options[dest]=choice
    end
    menu.positions={}
    for j,position in ipairs({"Auto","Left","Center","Right","Spread"}) do
        local pin=position
        local choice=button(menu,(width-52)/5,26,pin,function()
            local c=db.bars[menu.owner]
            if menu.name then c.pins[menu.name]=pin
            else c.defaultPosition,c.pins=pin,{} end
            menu:Hide()
            W.render()
        end)
        choice:SetPoint("LEFT",(j-1)*(width-52)/5,0)
        menu.positions[pin]=choice
    end
    button(menu,30,26,"X",function() menu:Hide() end):SetPoint("RIGHT")
    menu:Hide()
    table.insert(UISpecialFrames,"BrokerStewardDrawer")
end
local function makeBar(i)
    local bar=CreateFrame("Frame","BrokerStewardBar"..i,UIParent,"BackdropTemplate")
    bar:Hide()
    bar:SetFrameStrata("MEDIUM")
    bar.index,bar.config,bar.pool=i,db.bars[i],{}
    M:CreatePanel(bar,"panel",nil,look)
    local handle=button(bar,29,26,nil,function() open(i,"Bar") end)
    handle:SetPoint("LEFT",4,0)
    local mark=handle:CreateTexture(nil,"ARTWORK")
    mark:SetSize(21,21)
    mark:SetPoint("CENTER")
    mark:SetTexture(logo)
    handle:SetScript("OnEnter",function(b)
        tip(b)
        GameTooltip:AddLine("Broker Steward   /   Bar "..i.."   /   "..theme)
        GameTooltip:AddLine("Click to manage brokers.",1,1,1,true)
        GameTooltip:AddLine("Drag a broker to reorder or change bars.",1,1,1,true)
        GameTooltip:AddLine("Drag to dock above or below a frame.",1,1,1,true)
        GameTooltip:AddLine("Shift-drag to move freely.",1,1,1,true)
        if bar.config.name then GameTooltip:AddLine(bar.config.side.." "..bar.config.name) end
        GameTooltip:Show()
    end)
    handle:SetScript("OnLeave",function() GameTooltip:Hide() end)
    bar.handle=handle
    bar.empty=W.label(bar,"Bar "..i.."  ·  Choose a broker under Move to",12,pal.textMuted)
    bar.empty:SetPoint("LEFT",36,0)
    bar.empty:SetPoint("RIGHT",-69,0)
    bar.empty:SetWordWrap(false)
    W.movable(bar,handle)
    bar.more=button(bar,64,26,"",function() open(i,#bar.overflow>0 and "More" or "Bar",false) end)
    bar.more:SetPoint("RIGHT",-4,0)
    W.bars[i]=bar
end
-- Work from the actual uncapped glyph and texture widths. Leave room for
-- pixel rounding on both sides. Respect a manually chosen ellipsis limit.
local function compactPair(a,b,span)
    local function dimensions(item)
        local e=item.entry
        if not e.text then return item.w,0 end
        e.tight=true
        local need=e.naturalWidth
        if not fullText(e.name) and (db.limit[e.name] or db.full[e.name]==false) then
            need=math.min(need,db.limit[e.name] or defaultLimit(e.name))
        end
        return (e.icon and 30 or 8)+5,math.max(8,need)
    end
    local ap,aw=dimensions(a)
    local bp,bw=dimensions(b)
    local available=span-35-5-1-ap-bp
    local scale=math.min(1,available/math.max(1,aw+bw))
    local split,source,caption
    if scale<.83 then
        -- Stack paired amounts inside the existing bar when shrinking
        -- further would hurt readability. Keep each texture tag intact.
        local e=aw>bw and a.entry or b.entry
        if e.text and (aw>bw and aw or bw)==e.naturalWidth then
            source=captionFor(e)
            local first,second=source:match("^(.-|t), (|T.+)$")
            if first and not source:find("\n",1,true) then
                panel.measure:SetText(first)
                local w=panel.measure:GetStringWidth()
                panel.measure:SetText(second)
                w=math.ceil(math.max(w,panel.measure:GetStringWidth()))
                if aw>bw then aw=w else bw=w end
                split,caption=e,first.."\n"..second
                scale=math.min(.90,available/math.max(1,aw+bw))
            end
        end
    end
    if scale<.75 then return end
    if split then split.splitSource,split.splitCaption=source,caption end
    a.entry.captionScale,b.entry.captionScale=scale,scale
    a.row,a.x,a.w=1,35,ap+math.floor(aw*scale)
    b.row,b.w=1,bp+math.floor(bw*scale)
    b.x=span-5-b.w
    return {a,b}
end

-- Anchor groups use the actual bar midpoint and the two usable edges.
-- Flowing brokers can use either gap without pushing an anchor out of place.
local function pack(bar,rows)
    local groups={Left={},Center={},Right={},flow={}}
    local placed,gaps={},{}
    local span=bar.span
    local fit=not bar.config.name and not bar.config.width and rows==1 and #bar.entries>0
    for slot,e in ipairs(bar.entries) do
        bar.members[slot]=e
        if e.text then
            tracked[e.name]=e
            widths[e.name]=measure(e)
        end
        local pin=position(bar,e.name)
        local group=groups[pin] or groups.flow
        local cap=span-(pin=="Center" and 138 or 105)
        local w=e.text and math.max(e.icon and 38 or 16,math.min(cap,widths[e.name]+(e.icon and 30 or 8))) or 27
        group[#group+1]={entry=e,slot=slot,w=w,pin=pin}
        if pin~="Auto" and pin~="Left" then fit=false end
    end
    -- On a narrow dock a pair of edge readouts can use the redundant List
    -- space. The shield still opens this bar. Never cover an overflow button.
    if bar.config.name and rows==1 and #bar.entries==2 and #groups.Left==1 and #groups.Right==1 then
        local a,b=groups.Left[1],groups.Right[1]
        if a.w+1+b.w>span-104 then
            local forced=false
            for _,e in ipairs(all) do
                if e.mode=="More" and (db.moreBar[e.name] or 1)==bar.index then forced=true break end
            end
            if not forced then
                local pair=compactPair(a,b,span)
                if pair then return pair,span,true end
            end
        end
    end
    local function place(item,row,x)
        item.row,item.x=row,x
        placed[#placed+1]=item
    end
    local center,left,right=1,1,1
    for row=1,rows do
        local lo,hi=35,span-69
        local start,total=center,-1
        while groups.Center[center] and total+1+groups.Center[center].w<=span-138 do
            total=total+1+groups.Center[center].w
            center=center+1
        end
        local mid=math.floor((span-total)/2+.5)
        local x=mid
        for i=start,center-1 do
            local item=groups.Center[i]
            place(item,row,x)
            x=x+item.w+1
        end
        local split=center>start
        local limit=split and mid-1 or hi
        while groups.Left[left] and lo+groups.Left[left].w<=limit do
            local item=groups.Left[left]
            place(item,row,lo)
            lo,left=lo+item.w+1,left+1
        end
        local floor=split and x or lo
        local first=right
        while groups.Right[right] and hi-groups.Right[right].w>=floor do
            hi=hi-groups.Right[right].w-1
            right=right+1
        end
        local rx=hi+1
        for i=first,right-1 do
            local item=groups.Right[i]
            place(item,row,rx)
            rx=rx+item.w+1
        end
        local function gap(a,b)
            if b>a then gaps[#gaps+1]={row=row,x=a,stop=b,spread=0} end
        end
        if split then gap(lo,mid-1) gap(x,hi) else gap(lo,hi) end
    end
    local cursor=1
    for _,item in ipairs(groups.flow) do
        local found=false
        for i=cursor,#gaps do
            local g=gaps[i]
            if g.x+item.w<=g.stop then
                if item.pin=="Spread" then g.spread=g.spread+1 end
                item.offset=g.spread
                g[#g+1]=item
                place(item,g.row,g.x)
                g.x=g.x+item.w+1
                cursor,found=i,true
                break
            end
        end
        if not found and bar.config.order then break end
    end
    for _,g in ipairs(gaps) do
        local step=(g.stop-g.x+1)/(g.spread+1)
        for _,item in ipairs(g) do item.x=item.x+math.floor(item.offset*step+.5) end
    end
    table.sort(placed,function(a,b)
        if a.row==b.row then return a.x<b.x end
        return a.row<b.row
    end)
    local last=placed[#placed]
    if fit and last then span=math.min(span,math.max(200,last.x+last.w+70)) end
    return placed,span
end

function W.render()
    if not ready or db.off then return end
    collect()
    if panel.editing and panel:IsShown() then
        local byName={}
        for _,e in ipairs(all) do byName[e.name]=e end
        for i,e in ipairs(panel.editing) do panel.editing[i]=byName[e.name] or e end
    end
    visible,tracked={},{}
    for i,bar in ipairs(W.bars) do
        local rows=bar.config.rows==2 and 2 or 1
        bar:SetHeight(10+rows*26)
        W.place(bar)
        bar.entries=barList(i)
        bar.members,bar.overflow={},{}
        local layout,fit,compact=pack(bar,rows)
        bar.more:SetShown(not compact)
        local used=#layout
        for k,item in ipairs(layout) do
            local b=bar.pool[k] or broker(bar)
            bar.pool[k]=b
            b.col,b.line,b.slot=item.x,item.row,item.slot
            b:SetWidth(item.w)
            paint(b,item.entry,false)
            visible[item.entry.name]=b
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT",b.col,-6-(b.line-1)*26)
        end
        -- Keep the launcher alphabetical even when the bar is manually ordered.
        for _,e in ipairs(all) do
            local more=e.mode=="More" and (db.moreBar[e.name] or 1)==i
            if more then bar.members[#bar.members+1]=e end
            if not visible[e.name] and (more or e.mode==i or (i==1 and e.mode=="Auto")) then
                bar.overflow[#bar.overflow+1]=e
            end
        end
        for k=used+1,#bar.pool do bar.pool[k]:Hide() end
        if not bar.dragging then bar:SetWidth(fit) end
        bar.empty:SetShown(#bar.members==0)
        local shown=#bar.members>0 or i==1 or bar.config.created==true
        if not shown and i==which then W.close() end
        bar:SetShown(shown)
        bar.more.title:SetText(#bar.overflow>0 and ("+"..#bar.overflow.."  >") or "List  >")
    end
    if panel:IsShown() and not panel.sizing:IsShown() and not panel.choices:IsShown() then showPage() end
end
local function activate()
    if InCombatLockdown() then W.pending=true return end
    W.pending=nil
    if db.off then
        W.close()
        for _,bar in ipairs(W.bars) do bar:Hide() end
    else
        W.render()
    end
end
local function refresh()
    if dirty or db.off then return end
    dirty=true
    C_Timer.After(.1,function() dirty=nil if not db.off then activate() end end)
end
local resizing
local function queueResize()
    if resizing then return end
    resizing=true
    C_Timer.After(.12,function()
        resizing=nil
        W.render()
    end)
end
local function applyProfile()
    W.close()
    panel.editing=nil
    visible,tracked,widths={},{},{}
    for i,bar in ipairs(W.bars) do
        bar.config=db.bars[i]
        bar.cx,bar.by,bar.span=nil,nil,nil
    end
    syncFades()
    if W.updateOptions then W.updateOptions() end
    activate()
end
local function ensureProfiles()
    if W.profiles then return end
    if not W.OpenProfiles then
        return "Profiles.lua did not load. Check that the Broker Steward update is complete."
    end
    local reason=W.OpenProfiles(db,applyProfile)
    if ready and W.profiles then applyProfile() end
    return reason
end
function W.ShowProfiles()
    local reason=ensureProfiles()
    if not W.profiles then report(reason) return end
    W.close()
    W.profiles:Show()
end
local function command(msg)
    msg=(msg or ""):lower():match("^%s*(.-)%s*$")
    if not ready then return end
    if msg=="profiles" then W.ShowProfiles() return end
    if msg~="" and msg~="reset" and msg~="on" and msg~="off" then
        report("/brokersteward  |  on  |  off  |  reset  |  profiles")
        return
    end
    if msg=="reset" then
        for _,c in ipairs(db.bars) do c.name,c.side,c.x,c.y=nil,nil,nil,nil end
        W.close()
    end
    db.visibilityChecked=true
    db.off=msg=="off"
    activate()
    if msg=="" and not W.pending then open(1,"Manage") end
    if W.pending then report("Display change queued until combat ends.") end
end
local function registerOptions()
    if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
    local page=CreateFrame("Frame")
    local function line(font,y,text)
        local label=page:CreateFontString(nil,"ARTWORK",font)
        label:SetPoint("TOPLEFT",page,"TOPLEFT",18,y)
        label:SetText(text)
        return label
    end
    line("GameFontNormalLarge",-20,"Broker Steward")
    local state=line("GameFontHighlight",-58,"")
    local function update()
        local name=W.profiles and W.profiles:Current()
        state:SetText((db.off and "Broker bars are off" or "Broker bars are on")..(name and "   /   "..name or ""))
    end
    W.updateOptions=update
    page:SetScript("OnShow",update)
    local function action(label,x,cmd,y)
        local b=CreateFrame("Button",nil,page,"UIPanelButtonTemplate")
        b:SetSize(144,26)
        b:SetPoint("TOPLEFT",page,"TOPLEFT",x,y or -88)
        b:SetText(label)
        b:SetScript("OnClick",function()
            if (cmd=="" or cmd=="profiles") and not InCombatLockdown() and SettingsPanel and SettingsPanel:IsShown() then
                HideUIPanel(SettingsPanel)
            end
            command(cmd)
            update()
        end)
    end
    action("Manage bars",18,"")
    action("Turn off",172,"off")
    action("Reset positions",326,"reset")
    line("GameFontHighlight",-136,"Manage bars turns the display on. Reset positions also turns it on.")
    line("GameFontHighlight",-160,"Drag the shield to dock a bar. Shift-drag to place it freely.")
    line("GameFontHighlight",-184,"Click the shield to add bars, move brokers or change their text.")
    action("Profiles",18,"profiles",-222)
    if W.ShowWhatsNew then
        local news=CreateFrame("Button",nil,page,"UIPanelButtonTemplate")
        news:SetSize(144,26)
        news:SetPoint("TOPLEFT",172,-222)
        news:SetText("What's New")
        news:SetScript("OnClick",W.ShowWhatsNew)
    end
    line("GameFontHighlight",-254,"Copy a layout or share a profile across characters.")
    if fadeView then
        line("GameFontNormal",-292,"Daylight fade groups")
        line("GameFontHighlight",-314,"Follow the main action bar or choose a group. Off keeps the bar visible.")
        for i,bar in ipairs(W.bars) do
            local y=-342-30*(i-1)
            line("GameFontHighlight",y-6,"Bar "..i)
            local pick=button(page,310,25,"",function(self) pickFade(self,i) end)
            pick:SetPoint("TOPLEFT",page,"TOPLEFT",74,y)
            pick.title:SetWidth(302)
            pick.title:SetWordWrap(false)
            bar.fadeButton=pick
        end
    end
    Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(page,"Broker Steward"))
end
SLASH_BROKERSTEWARD1="/brokersteward"
SLASH_BROKERSTEWARD2="/brokerwarden"
SlashCmdList.BROKERSTEWARD=command
local function alias()
    if W.previousDisplay then
        SlashCmdList.BROKERWARDEN=command
        if SLASH_BROKERWARDENSHORT1=="/bw" then
            SlashCmdList.BROKERWARDENSHORT=command
            return
        end
    end
    for _,key in ipairs({"hash_SlashCmdList","hash_EmoteTokenList","hash_ChatTypeInfoList"}) do
        if _G[key] and _G[key]["/BW"] then return end
    end
    for k,v in pairs(_G) do
        if type(k)=="string" and (k:match("^SLASH_") or k:match("^EMOTE%d+_CMD%d+$"))
            and type(v)=="string" and not (issecretvalue and issecretvalue(v)) and v:lower()=="/bw" then return end
    end
    SLASH_BROKERSTEWARDSHORT1="/bw"
    SlashCmdList.BROKERSTEWARDSHORT=command
end
local events=CreateFrame("Frame")
for _,event in ipairs({"ADDON_LOADED","PLAYER_LOGIN","PLAYER_REGEN_ENABLED","DISPLAY_SIZE_CHANGED","UI_SCALE_CHANGED"}) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent",function(_,event,name)
    if event=="ADDON_LOADED" and name==addon then
        db=W.OpenSettings()
        if not db then return end
        db.bars,db.mode,db.format=db.bars or {{},{},{}},db.mode or {},db.format or {}
        db.full,db.limit=db.full or {},db.limit or {}
        db.moreBar=db.moreBar or {}
        for _,c in ipairs(db.bars) do
            c.pins=c.pins or {}
            c.defaultPosition,c.align=c.defaultPosition or c.align,nil
        end
        if forge then F.Registry:Register("brokersteward",{name="Broker Steward",version="0.4.2",order=51,addonName=addon,
            schema={{name="Broker bars",key="bars",options={
                {key="manage",type="action",name="Place and organize brokers",text="MANAGE",width=105,
                 desc="Click the Broker Steward shield to manage a bar. Drag it to dock above or below a frame. Shift-drag moves freely.",
                 onClick=function() command("") end},
                {key="off",type="action",name="Turn off Broker Steward",text="TURN OFF",width=105,
                 desc="Hides all bars. Click Manage to turn Broker Steward back on.",
                 onClick=function() command("off") end},
                {key="profiles",type="action",name="Profiles",text="PROFILES",width=105,
                 desc="Copy a layout or share a profile across characters.",
                 onClick=function() command("profiles") end},
            }}}}) end
    elseif event=="PLAYER_LOGIN" and db then
        C_Timer.After(0,function()
            ensureProfiles()
            alias()
            M,widgets,theme,look=styling()
            W.leftStart=theme=="Daylight" or theme=="EUI"
            pal=M:Palette(look)
            W.pal=pal
            initFades()
            makePanel()
            panel.measure=W.label(panel,"",13)
            panel.measure:Hide()
            for i=1,3 do makeBar(i) end
            ready=true
            if not W.profiles and W.OpenProfiles then C_Timer.After(2,ensureProfiles) end
            registerOptions()
            syncFades()
            L.RegisterCallback(W,"LibDataBroker_DataObjectCreated",refresh)
            L.RegisterCallback(W,"LibDataBroker_AttributeChanged",function(_,n,key)
                if db.off then return end
                local b=visible[n]
                local e=tracked[n]
                if key=="label" then refresh() return end
                if e and (key=="text" or key=="value") and (e.tight or measure(e)~=widths[n]) then
                    queueResize()
                end
                if key=="type" or (key=="icon" and b and not b.entry.icon) then refresh()
                elseif b then paint(b,b.entry,false) end
                if panel:IsShown() then
                    for _,row in ipairs(panel.lines) do
                        if row:IsShown() and row.plugin.entry.name==n then paint(row.plugin,row.plugin.entry,true) end
                    end
                end
            end)
            C_Timer.NewTicker(.35,function() if not db.off then W.follow() end end)
            activate()
            -- Give startup fonts and brokers one settled layout even if a
            -- provider never publishes another attribute after login.
            C_Timer.After(1,function() if not db.off and not W.pending then W.render() end end)
        end)
    elseif ready and event=="PLAYER_REGEN_ENABLED" and W.pending then activate()
    elseif ready and (event=="DISPLAY_SIZE_CHANGED" or event=="UI_SCALE_CHANGED") then refresh() end
end)
