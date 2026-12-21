local _,F=...
F.Auction={pending={},cooldown=0}
local A,M=F.Auction,F.Market
local function call(name,...)
    local fn=C_AuctionHouse and C_AuctionHouse[name]
    if not fn then return nil end
    local ok,value=pcall(fn,...)
    if ok then return value end
end
function A.Key(id)
    return {itemID=id,itemLevel=0,itemSuffix=0,battlePetSpeciesID=0}
end
-- Put the item name into the native search box and let the player press Enter.
-- Nothing in the auction house window is driven from here: no display mode,
-- category or search call. Changing those from addon code taints the window's
-- state, and the client then blocks secure actions that read it later (using an
-- item from the bags was the reported symptom).
function A.Search(item)
    local frame=AuctionHouseFrame
    local id=type(item)=='string' and tonumber(item:match('^item:(%d+)$'))
    if not id or not M.Number(id,1,2147483647) then return false,F.L('MARKET_API_UNAVAILABLE') end
    if not A.open or not frame or not frame:IsShown() then return false,F.L('TRACK_AH_CLOSED') end
    local bar=frame.SearchBar
    local box=bar and bar.SearchBox
    if not box or not box.SetText then return false,F.L('MARKET_API_UNAVAILABLE') end
    local getInfo=C_Item and C_Item.GetItemInfo or GetItemInfo
    local ok,name=false,nil
    if getInfo then ok,name=pcall(getInfo,id) end
    if not ok or type(name)~='string' or name=='' then return false,F.L('TRACK_LOADING') end
    A.Cancel()
    A.SetPanelShown(false)
    if bar.IsVisible and not bar:IsVisible() then return false,F.L('TRACK_OPEN_BUY_TAB') end
    box:SetText(name)
    if box.SetFocus then box:SetFocus() end
    return true,F.L('TRACK_SEARCH_READY')
end
local function sameKey(a,b)
    if type(a)~='table' or type(b)~='table' then return false end
    for _,field in ipairs({'itemID','itemLevel','itemSuffix','battlePetSpeciesID'}) do
        if a[field]~=b[field] then return false end
    end
    return true
end
local function state(key)
    A.status=key; F.UI.DataChanged()
    if A.panel and A.panel:IsShown() then A.Render() end
end
function A.Cancel(reason)
    A.pending={}; A.active=nil; A.running=false; state(reason or 'MARKET_STOPPED')
end
function A.Read(id,commodity,key)
    local offers,valid={},true
    local count=call(commodity and 'GetNumCommoditySearchResults' or 'GetNumItemSearchResults',commodity and id or key)
    if not M.Number(count,0,1000000) then return end
    local complete=call(commodity and 'HasFullCommoditySearchResults' or 'HasFullItemSearchResults',commodity and id or key)==true
    local info=call('GetItemKeyInfo',key or A.Key(id))
    -- Inventory/plans have item IDs, not gear variants. Do not price arbitrary
    -- equipment levels/suffixes as the player's exact item.
    if not info or info.isEquipment~=false or info.isPet~=false then return end
    for i=1,math.min(count,M.MAX_OFFERS) do
        local row=call(commodity and 'GetCommoditySearchResultInfo' or 'GetItemSearchResultInfo',commodity and id or key,i)
        if type(row)~='table' or not M.Number(row.quantity,1,1000000) then valid=false
        elseif commodity then
            if row.itemID~=id or not M.Number(row.unitPrice,1,9007199254740991) or not M.Number(row.numOwnerItems,0,row.quantity) then valid=false
            elseif row.containsAccountItem~=true then
                local quantity=row.quantity-row.numOwnerItems
                if quantity>0 then offers[#offers+1]={quantity=quantity,price=row.unitPrice} end
            end
        elseif sameKey(row.itemKey,key) then
            if row.containsOwnerItem~=true and row.containsAccountItem~=true and row.buyoutAmount~=nil then
                if M.Number(row.buyoutAmount,1,9007199254740991) then offers[#offers+1]={quantity=row.quantity,price=row.buyoutAmount}
                elseif not M.Number(row.buyoutAmount,0,0) then valid=false end
            end
        else valid=false end
    end
    complete=complete and valid and count<=M.MAX_OFFERS
    if not valid and #offers==0 then return end
    M.Save('item:'..id,offers,commodity,complete)
    return complete,count>=M.MAX_OFFERS
end
function A.Scan(items)
    if not A.open or not A.panel or not A.panel:IsShown() then return false,F.L('MARKET_AT_AH') end
    if not C_AuctionHouse or not C_AuctionHouse.SendSearchQuery or not C_AuctionHouse.GetItemKeyInfo or not C_AuctionHouse.IsThrottledMessageSystemReady then return false,F.L('MARKET_UNSUPPORTED') end
    A.Cancel()
    local unique={}
    for _,item in ipairs(items) do
        local id=type(item)=='string' and tonumber(item:match('^item:(%d+)$'))
        if M.Number(id,1,2147483647) and not unique[id] and #A.pending<100 then
            unique[id]=true; A.pending[#A.pending+1]={id=id,key=A.Key(id),retries=0}
        end
    end
    A.total=#A.pending; A.finished=0; A.skipped=0; A.running=#A.pending>0; A.cooldown=0
    state(A.running and 'MARKET_SCANNING' or 'MARKET_NO_TARGETS')
    return A.running
end
local function nextItem(skipped)
    A.finished=(A.finished or 0)+1
    if skipped then A.skipped=(A.skipped or 0)+1 end
    A.active=nil
    if #A.pending==0 then A.running=false; state('MARKET_FINISHED') else state('MARKET_SCANNING') end
end
function A.Results(id,commodity,key)
    local active=A.active
    local matches=active and active.sent and active.id==id and active.commodity==commodity and (commodity or sameKey(active.key,key))
    local complete,capped=A.Read(id,commodity,key or A.Key(id))
    if matches then
        if complete or capped then nextItem()
        else active.more=true; active.waited=0 end
    end
    if A.panel and A.panel:IsShown() then A.Render() end
end
local function send(name,...)
    local fn=C_AuctionHouse and C_AuctionHouse[name]
    if not fn then return false end
    A.ours=true; local ok,value=pcall(fn,...); A.ours=false
    A.cooldown=2 -- At most 30 queries/page requests per minute, plus native API readiness.
    -- RequestMore* returns hasFullResults: false means an unfinished page
    -- request, not an API rejection. Search APIs have no return value.
    return ok,value
end
function A.Tick(elapsed)
    if not A.running then return end
    if not A.open or not A.panel or not A.panel:IsShown() then A.Cancel(); return end
    A.cooldown=math.max(0,A.cooldown-elapsed)
    if not A.active then A.active=table.remove(A.pending,1) end
    local active=A.active; if not active then return end
    active.waited=(active.waited or 0)+elapsed
    if active.waited>15 then
        active.retries=active.retries+1; active.waited=0; active.sent=false; active.more=nil
        if active.retries>2 then nextItem(true); return end
    end
    if A.cooldown>0 or call('IsThrottledMessageSystemReady')~=true then return end
    if not active.sent then
        local info=call('GetItemKeyInfo',active.key)
        if not info then return end
        if info.isEquipment~=false or info.isPet~=false or type(info.isCommodity)~='boolean' then nextItem(true); return end
        active.commodity=info.isCommodity; active.sent=true; active.waited=0
        if not send('SendSearchQuery',active.key,{},true) then active.sent=false; active.waited=15 end
    elseif active.more then
        active.more=nil; active.waited=0
        local ok,full=send(active.commodity and 'RequestMoreCommoditySearchResults' or 'RequestMoreItemSearchResults',active.commodity and active.id or active.key)
        if not ok then
            active.sent=false; active.waited=15
        elseif full==true and A.active==active then
            A.Results(active.id,active.commodity,active.key)
        end
    end
end
-- Everything on the auction house keeps the game's own look in every addon style:
-- Blizzard fonts, buttons, tab and inset art. Only CJK text gets a CJK font.
local function text(parent,width,x,y,fontObject)
    local label=parent:CreateFontString(nil,'OVERLAY',fontObject or 'GameFontHighlight')
    label:SetPoint('TOPLEFT',x,y); label:SetWidth(width); label:SetJustifyH('LEFT'); label:SetWordWrap(true)
    F.Theme.NativeFont(label); return label
end

function A.Render()
    if not A.panel or not A.title then return end
    A.LayoutPanel()
    F.Theme.RefreshFonts()
    A.title:SetText('ForeverNet')
    A.description:SetText(F.L('MARKET_SCAN_HELP'))
    A.scanButton:SetText(F.L('MARKET_SCAN')); A.scanButton:SetEnabled(A.open and not A.running)
    A.stopButton:SetText(F.L('CANCEL')); A.stopButton:SetEnabled(not not A.running)
    A.marketButton:SetText(F.L('PAGE_market'))
    A.closeButton:SetText(F.L('CLOSE'))
    A.progress:SetText((A.status and F.L(A.status) or '')..(A.total and ' '..string.format(F.L('MARKET_PROGRESS'),A.finished or 0,A.total,A.skipped or 0) or ''))
    local width=math.max(340,A.panel:GetWidth()>0 and A.panel:GetWidth() or 768)
    -- The window portrait overlaps the panel's top-left corner: the title starts after it.
    A.title:SetWidth(width-14-A.TITLE_INDENT); A.title:SetHeight(0)
    A.title:ClearAllPoints(); A.title:SetPoint('TOPLEFT',A.TITLE_INDENT,-12)
    A.description:SetWidth(width-28); A.description:SetHeight(0)
    A.description:ClearAllPoints(); A.description:SetPoint('TOPLEFT',14,-(12+A.title:GetStringHeight()+6))
    local y=12+A.title:GetStringHeight()+6+A.description:GetStringHeight()+10
    local controlWidth=(width-44)/3
    local height=0
    for i,b in ipairs({A.scanButton,A.stopButton,A.marketButton}) do
        b:ClearAllPoints(); b:SetPoint('TOPLEFT',14+(i-1)*(controlWidth+8),-y)
        height=math.max(height,F.Theme.FitButton(b,controlWidth))
    end
    y=y+height+10
    -- Bottom bar: the close button at the right, the scan progress on one line left of it.
    local close=A.closeButton
    close:SetSize(math.max(A.CLOSE_MIN_WIDTH,F.Theme.ButtonWidth(close)+20),22)
    close:ClearAllPoints(); close:SetPoint('RIGHT',A.foot,'RIGHT',-4,0)
    A.progress:ClearAllPoints(); A.progress:SetPoint('LEFT',A.foot,'LEFT',10,0); A.progress:SetPoint('RIGHT',close,'LEFT',-10,0)
    A.scroll:ClearAllPoints(); A.scroll:SetPoint('TOPLEFT',14,-y); A.scroll:SetPoint('BOTTOMRIGHT',-28,14)
    A.scrollChild:SetWidth(width-42); A.results:SetWidth(width-48)
    local plan=F.Queue.Build(); local items=F.Keys(plan.missing)
    A.resultRows=A.resultRows or {}
    for _,row in ipairs(A.resultRows) do row:Hide() end
    local top=0
    for i,item in ipairs(items) do
        local row=A.resultRows[i]
        if not row then
            row=CreateFrame('Frame',nil,A.scrollChild)
            row.icon=row:CreateTexture(nil,'ARTWORK'); row.icon:SetSize(28,28); row.icon:SetPoint('TOPLEFT',0,-2)
            row.text=text(row,680,38,0); A.resultRows[i]=row
        end
        row:ClearAllPoints(); row:SetPoint('TOPLEFT',0,-top); row:SetWidth(width-48)
        row.icon:SetTexture(F.Catalog.Icon(item)); row.text:SetWidth(width-86); row.text:SetHeight(0)
        F.UI.MaterialBadge(row.icon,item)
        local price=F.UI.PriceText(item,plan.missing[item])
        row.text:SetText(F.Catalog.Safe(F.Catalog.ItemName(item)..' x'..plan.missing[item]..'\n'..price))
        F.Theme.BindItemTooltip(row,item,F.Catalog.ItemName(item),price)
        local rowHeight=math.max(32,row.text:GetStringHeight()); row:SetHeight(rowHeight); row:Show(); top=top+rowHeight+10
    end
    A.results:SetText(F.L('MARKET_NO_TARGETS')); A.results:SetShown(#items==0)
    A.scrollChild:SetHeight(math.max(300,#items>0 and top+10 or A.results:GetStringHeight()+20))
end
-- Where the native content ends: 2 px above the money border, as the Sell and
-- Auctions content do (Blizzard_AuctionHouseFrame.xml), which is also the top of
-- MoneyFrameInset - 27 px above the window bottom in the client's layout. Stopping
-- any higher leaves a strip of the native lists' bottom edges showing above the gold.
function A.PanelBottom(frame)
    local bottom=27
    local border=frame.MoneyFrameBorder
    if border then
        local point,_,relative,_,y=border:GetPoint(1)
        local fromBottom=type(point)=='string' and point:find('^BOTTOM') and (relative==nil or tostring(relative):find('^BOTTOM'))
        bottom=(fromBottom and tonumber(y) or 6)+border:GetHeight()+2
    end
    local inset=frame.MoneyFrameInset
    if inset then bottom=math.max(bottom,3+inset:GetHeight()) end
    return bottom
end
function A.LayoutPanel()
    if not A.panel or not A.host then return end
    -- The panel lies over the native content, which stays in its current mode
    -- underneath. It covers everything below the title bar down to the money row.
    local frame=A.host
    A.panel:ClearAllPoints(); A.panel:SetPoint('TOPLEFT',6,-26); A.panel:SetPoint('BOTTOMRIGHT',-6,A.PanelBottom(frame))
    -- The bottom bar fills the band right of the gold, level with the money inset:
    -- some native views reach into it (an item's buyout/bid row) and would show there.
    local foot=A.foot
    if foot then
        foot:ClearAllPoints(); foot:SetPoint('TOPRIGHT',A.panel,'BOTTOMRIGHT',0,0)
        if frame.MoneyFrameInset then foot:SetPoint('BOTTOMLEFT',frame.MoneyFrameInset,'BOTTOMRIGHT',0,0)
        else foot:SetPoint('BOTTOMLEFT',frame,'BOTTOMLEFT',A.MONEY_INSET_RIGHT,3) end
    end
    A.panel:SetFrameLevel(frame:GetFrameLevel()+40)
end
-- Our tab sits after the last native tab and looks like one, but it is not one of
-- the window's tabs: tab templates add themselves to their parent's Tabs list, and
-- SetDisplayMode walks every entry of AuctionHouseFrameDisplayMode. An addon entry in
-- either taints the auction house, and through it every window shown after it (the
-- bank included). So the tab's parent is our own holder frame: the template's
-- parentArray fills holder.Tabs, the window's list stays as the client built it, and
-- selection is drawn by our own code (no PanelTemplates_* calls).
A.TITLE_INDENT=58
A.TAB_PADDING,A.TAB_MIN_WIDTH=20,70
-- A short label: the row of tabs has room for few (ForeverTrading's is "FT"); the
-- whole name is in the tab's tooltip and in the window title while it is chosen.
A.TAB_LABEL='FN'
A.HOLDER_CHILDREN=12 -- Small frames in the window are looked into for tabs (holders).
-- Other addons may add their auction tabs later (ForeverTrading waits 0.4 s after
-- the window opens), so the anchor is re-checked while the window is open.
A.TAB_RECHECK=0.25
A.INSET_BACKGROUND='Interface\\FrameGeneral\\UI-Background-Marble'
-- The auction window's own background (PortraitFrameTexturedBaseTemplate), used for
-- the bottom bar so it reads as the window itself, like the native bottom-right actions.
A.FRAME_BACKGROUND='Interface\\FrameGeneral\\UI-Background-Rock'
A.MONEY_INSET_RIGHT=167 -- MoneyFrameInset's right edge, if the client has no such inset.
A.CLOSE_MIN_WIDTH=100
function A.SizeTab()
    local tab=A.tab
    if not tab then return end
    local label=tab:GetFontString()
    if label then label:SetWidth(0) end
    local sides=(tab.Left and tab.Left:GetWidth() or 0)+(tab.Right and tab.Right:GetWidth() or 0)
    local width=(label and label:GetUnboundedStringWidth() or 70)+20+A.TAB_PADDING
    tab:SetWidth(math.max(width,sides,A.TAB_MIN_WIDTH))
end
-- Draws a tab selected or not exactly as the client's PanelTemplates_SelectTab and
-- PanelTemplates_DeselectTab do, but with widget calls only: no client tab function
-- runs from here and no field of any tab is written. A selected tab is disabled, as
-- in the client: it neither glows nor reacts until another tab is chosen.
function A.DrawTab(tab,selected)
    if not tab then return end
    for _,key in ipairs({'Left','Middle','Right'}) do
        if tab[key] then tab[key]:SetShown(not selected) end
        if tab[key..'Active'] then tab[key..'Active']:SetShown(selected) end
    end
    local label=tab.Text or (tab.GetFontString and tab:GetFontString())
    if label then
        local x=selected and (tab.selectedTextX or 0) or (tab.deselectedTextX or 0)
        local y=selected and (tab.selectedTextY or -3) or (tab.deselectedTextY or 2)
        label:SetPoint('CENTER',tab,'CENTER',x,y)
    end
    if selected then
        if GameFontHighlightSmall and tab.SetDisabledFontObject then tab:SetDisabledFontObject(GameFontHighlightSmall) end
        if tab.Disable then tab:Disable() end
    elseif tab.Enable then tab:Enable() end
end
function A.SetTabSelected(selected) A.DrawTab(A.tab,selected) end
-- Switching to our tab looks like a native switch without driving the window: the
-- window's selected tab is drawn deselected and becomes clickable (a click on it
-- switches back through the client's own code), and the title reads ForeverNet.
-- Widget calls only; the client re-derives both on its next display-mode change,
-- and closing our panel any other way draws its own selection back.
A.WINDOW_TITLE='ForeverNet'
function A.TitleText(frame)
    local container=frame and frame.TitleContainer
    local title=container and container.TitleText
    if title and title.GetText and title.SetText then return title end
end
function A.CoverNativeSelection()
    local frame=A.host
    if not frame then return end
    if type(frame.Tabs)=='table' then
        for _,native in ipairs(frame.Tabs) do
            if native~=A.tab and native.LeftActive and native.LeftActive:IsShown() then A.DrawTab(native,false) end
        end
    end
    local title=A.TitleText(frame)
    if title then
        local current=title:GetText()
        if current~=A.WINDOW_TITLE then A.nativeTitle=current end
        title:SetText(A.WINDOW_TITLE)
    end
end
function A.RestoreNativeSelection()
    local frame=A.host
    if not frame then return end
    local index=frame.selectedTab
    local native=type(index)=='number' and type(frame.Tabs)=='table' and frame.Tabs[index]
    -- After a native tab click the client has drawn it already; only ours is undone.
    if native and native~=A.tab and native.LeftActive and not native.LeftActive:IsShown() then A.DrawTab(native,true) end
    local title=A.TitleText(frame)
    if title and A.nativeTitle and title:GetText()==A.WINDOW_TITLE then title:SetText(A.nativeTitle) end
    A.nativeTitle=nil
end
-- Tabs other addons put in the row but keep in lists of their own, as ours is (a tab
-- template joins its parent's Tabs list; the window's own list must stay untouched):
-- ForeverTrading's tab in its holder, LibAHTab's tabs (TradeSkillMaster, Auctionator)
-- in its root frame. They are found as visible frames with the game's tab art among
-- the window's children or the children of a small holder in it, anchored - directly
-- or through their holder - to a native tab. Read only: GetChildren, GetPoint and
-- IsVisible; nothing of theirs is called or written.
local function frameChildren(frame)
    local ok,list=pcall(function() return {frame:GetChildren()} end)
    return ok and list or {}
end
local function anchorTargets(frame)
    local list={}
    local ok,count=pcall(frame.GetNumPoints,frame)
    if not ok or type(count)~='number' then return list end
    for i=1,math.min(count,8) do
        local okPoint,_,relative=pcall(frame.GetPoint,frame,i)
        if okPoint and type(relative)=='table' then list[#list+1]=relative end
    end
    return list
end
local function dependsOn(frame,targets,depth)
    if depth>12 then return false end
    for _,relative in ipairs(anchorTargets(frame)) do
        if targets[relative] or dependsOn(relative,targets,depth+1) then return true end
    end
    return false
end
local function tabArt(frame)
    return frame.GetObjectType and frame:GetObjectType()=='Button' and frame.Left~=nil and frame.Right~=nil and frame.LeftActive~=nil
end
local function rightEdge(frame)
    local ok,right=pcall(frame.GetRight,frame)
    if ok and type(right)=='number' and not (issecretvalue and issecretvalue(right)) then return right end
    return -math.huge
end
function A.AddonTabs()
    local frame,found=A.host,{}
    if not frame then return found end
    local natives,mine={},{}
    for _,native in ipairs(type(frame.Tabs)=='table' and frame.Tabs or {}) do natives[native]=true end
    for _,own in ipairs({A.tab,A.holder,A.panel}) do mine[own]=true end
    local function consider(candidate)
        if natives[candidate] or mine[candidate] then return end
        local ok,usable=pcall(function()
            return tabArt(candidate) and candidate:IsVisible() and dependsOn(candidate,natives,0)
                -- One anchored after ours is after us: anchoring to it would make a loop.
                and not dependsOn(candidate,{[A.tab]=true},0)
        end)
        if ok and usable then found[#found+1]=candidate end
    end
    for _,child in ipairs(frameChildren(frame)) do
        if not mine[child] then
            consider(child)
            local ok,count=pcall(child.GetNumChildren,child)
            if ok and type(count)=='number' and count>0 and count<=A.HOLDER_CHILDREN then
                for _,grandchild in ipairs(frameChildren(child)) do consider(grandchild) end
            end
        end
    end
    return found
end
-- The last addon tab in the row: one no other found tab is anchored after (with
-- several such, the one reaching furthest right).
function A.LastAddonTab()
    local found=A.AddonTabs()
    local best,bestRight
    for _,candidate in ipairs(found) do
        local last=true
        for _,other in ipairs(found) do
            if other~=candidate and dependsOn(other,{[candidate]=true},0) then last=false; break end
        end
        local right=rightEdge(candidate)
        if last and (not best or right>bestRight) then best,bestRight=candidate,right end
    end
    return best
end
function A.TabAnchor()
    local frame,last=A.host,nil
    if frame and type(frame.Tabs)=='table' then
        for _,native in ipairs(frame.Tabs) do
            if native~=A.tab and native.IsShown and native:IsShown() then last=native end
        end
    end
    return A.LastAddonTab() or last
end
function A.PositionTab()
    local frame,tab=A.host,A.tab
    if not frame or not tab then return end
    local last=A.TabAnchor()
    A.tabAnchor=last or false
    tab:ClearAllPoints()
    if last then tab:SetPoint('TOPLEFT',last,'TOPRIGHT',3,0)
    else tab:SetPoint('TOPLEFT',frame,'BOTTOMLEFT',20,2) end
    tab:SetText(A.TAB_LABEL)
    A.SetTabSelected(A.panel and A.panel:IsShown() or false); A.SizeTab()
end
function A.SetPanelShown(shown)
    if not A.panel then return end
    if shown then A.panel:Show() else A.panel:Hide() end
    A.SetTabSelected(shown and true or false)
    if shown then A.CoverNativeSelection() else A.RestoreNativeSelection() end
end
-- The inset look of Blizzard windows, drawn on the panel itself. Not the
-- InsetFrameTemplate: it uses its parent's frame level, which would put the panel
-- in the same layer as the auction house content instead of over it.
function A.SkinPanel(panel)
    local background=panel:CreateTexture(nil,'BACKGROUND',nil,-5)
    background:SetTexture(A.INSET_BACKGROUND,'REPEAT','REPEAT')
    if background.SetHorizTile then background:SetHorizTile(true); background:SetVertTile(true) end
    background:SetAllPoints(); panel.Bg=background
    -- The client's own layout util lays the border pieces out as textures of the
    -- panel; it touches nothing but the panel. Without it the panel stays borderless.
    local layout=NineSliceUtil and NineSliceUtil.GetLayout and NineSliceUtil.GetLayout('InsetFrameTemplate')
    if layout then pcall(NineSliceUtil.ApplyLayout,panel,layout) end
end
function A.Attach()
    local frame=AuctionHouseFrame
    if A.panel or not frame then return end
    local panel=CreateFrame('Frame',nil,frame)
    A.SkinPanel(panel); panel:EnableMouse(true)
    if panel.EnableMouseWheel then panel:EnableMouseWheel(true) end
    panel:Hide()
    A.panel,A.host=panel,frame; A.LayoutPanel()
    local holder=CreateFrame('Frame',nil,frame)
    holder:SetAllPoints(frame)
    holder.tabPadding,holder.minTabWidth=A.TAB_PADDING,A.TAB_MIN_WIDTH -- Read by the template's own resize.
    local tab=CreateFrame('Button',nil,holder,'PanelTabButtonTemplate')
    tab:SetScript('OnClick',function()
        if A.panel:IsShown() then return end -- Selected: like a native tab, nothing to do.
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) end
        A.SetPanelShown(true)
    end)
    -- The short label's whole name and what the tab is for, in our own tooltip frame.
    tab:HookScript('OnEnter',function(self) F.Theme.ShowTooltip(self,A.WINDOW_TITLE,F.L('MARKET_SCAN_HELP')) end)
    tab:HookScript('OnLeave',function() F.Theme.HideTooltip() end)
    A.holder,A.tab=holder,tab; A.PositionTab()
    -- The holder is shown only with the auction house, so this costs nothing elsewhere.
    local elapsedSinceCheck=0
    holder:SetScript('OnUpdate',function(_,elapsed)
        elapsedSinceCheck=elapsedSinceCheck+(elapsed or 0)
        if elapsedSinceCheck<A.TAB_RECHECK then return end
        elapsedSinceCheck=0
        if (A.TabAnchor() or false)~=A.tabAnchor then A.PositionTab() end
    end)
    -- A native tab click shows that tab's content; our panel steps aside. This is a
    -- secure post-hook: the native method runs unchanged and first.
    if hooksecurefunc and type(frame.SetDisplayMode)=='function' then
        hooksecurefunc(frame,'SetDisplayMode',function() A.SetPanelShown(false) end)
    end
    A.title=text(panel,700,A.TITLE_INDENT,-12,'GameFontNormalLarge')
    A.description=text(panel,730,14,-36)
    local function control(x,width,action)
        local b=CreateFrame('Button',nil,panel,'UIPanelButtonTemplate'); b:SetPoint('TOPLEFT',x,-70); b:SetSize(width,24)
        F.Theme.NativeButtonFonts(b); b:SetScript('OnClick',action); return b
    end
    A.scanButton=control(14,270,function()
        local items=F.Keys(F.Queue.Build().missing)
        if #items==0 then
            local favorites=F.Copy(F.db.favorites.recipes)
            for item in pairs(F.db.favorites.market) do favorites[item]=true end
            items=F.Keys(favorites)
        end
        local _,why=A.Scan(items); if why then F.Print(why) end
    end)
    A.stopButton=control(296,160,function() A.Cancel() end)
    A.marketButton=control(468,270,function() F.UI.Navigate('market') end)
    -- Bottom bar right of the gold: the window's own background, opaque and taking the
    -- mouse, so nothing of the native view under the panel shows or reacts there.
    local foot=CreateFrame('Frame',nil,panel); A.foot=foot
    local footBackground=foot:CreateTexture(nil,'BACKGROUND',nil,-6)
    footBackground:SetTexture(A.FRAME_BACKGROUND,'REPEAT','REPEAT')
    if footBackground.SetHorizTile then footBackground:SetHorizTile(true); footBackground:SetVertTile(true) end
    footBackground:SetAllPoints(); foot.Bg=footBackground; foot:EnableMouse(true)
    A.closeButton=CreateFrame('Button',nil,foot,'UIPanelButtonTemplate'); F.Theme.NativeButtonFonts(A.closeButton)
    A.closeButton:SetScript('OnClick',function() A.SetPanelShown(false) end)
    A.progress=text(foot,400,10,0,'GameFontHighlightSmall'); A.progress:SetWordWrap(false)
    local scroll=CreateFrame('ScrollFrame',nil,panel); A.scroll=scroll
    scroll:EnableMouseWheel(true); scroll:SetPoint('TOPLEFT',14,-140); scroll:SetPoint('BOTTOMRIGHT',-28,14)
    local bar=CreateFrame('EventFrame',nil,panel,'MinimalScrollBar')
    bar:SetPoint('TOPLEFT',scroll,'TOPRIGHT',10,0); bar:SetPoint('BOTTOMLEFT',scroll,'BOTTOMRIGHT',10,0)
    ScrollUtil.InitScrollFrameWithScrollBar(scroll,bar); scroll.ScrollBar=bar
    A.scrollChild=CreateFrame('Frame',nil,scroll); A.scrollChild:SetSize(700,300); scroll:SetScrollChild(A.scrollChild)
    A.results=text(A.scrollChild,694,0,0)
    panel:SetScript('OnShow',function() A.Render() end)
    panel:SetScript('OnSizeChanged',function() A.Render() end)
    panel:SetScript('OnHide',function() if A.running then A.Cancel() end end)
end
function A.Start()
    if A.frame then return end
    local frame=CreateFrame('Frame'); A.frame=frame
    for _,event in ipairs({'ADDON_LOADED','AUCTION_HOUSE_SHOW','AUCTION_HOUSE_CLOSED','COMMODITY_SEARCH_RESULTS_RECEIVED',
        'COMMODITY_SEARCH_RESULTS_ADDED','COMMODITY_SEARCH_RESULTS_UPDATED','ITEM_SEARCH_RESULTS_UPDATED','ITEM_SEARCH_RESULTS_ADDED','AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED'}) do frame:RegisterEvent(event) end
    frame:SetScript('OnEvent',function(_,event,arg)
        if event=='ADDON_LOADED' then A.Attach()
        elseif event=='AUCTION_HOUSE_SHOW' then
            A.open=true; A.Attach(); A.SetPanelShown(false)
            -- Other addons add their tabs on the same event; place ours after them.
            C_Timer.After(0,function() A.PositionTab() end)
        elseif event=='AUCTION_HOUSE_CLOSED' then A.open=false; A.Cancel(); A.SetPanelShown(false)
        elseif event=='AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED' and A.active then A.active.waited=15
        elseif event=='COMMODITY_SEARCH_RESULTS_RECEIVED' then
            if A.active and A.active.commodity then A.Results(A.active.id,true,A.active.key) end
        elseif event:find('COMMODITY_SEARCH_RESULTS_',1,true) and M.Number(arg,1,2147483647) then A.Results(arg,true,A.Key(arg))
        elseif event:find('ITEM_SEARCH_RESULTS_',1,true) and type(arg)=='table' then A.Results(arg.itemID,false,arg) end
    end)
    frame:SetScript('OnUpdate',function(_,elapsed) A.Tick(elapsed) end)
    -- A secure post-hook leaves the native API intact and yields when the
    -- player/another addon searches. Never fight over auction result buffers.
    if hooksecurefunc and C_AuctionHouse then
        for _,name in ipairs({'SendSearchQuery','SendSellSearchQuery','SendBrowseQuery','ReplicateItems'}) do
            if C_AuctionHouse[name] then
                hooksecurefunc(C_AuctionHouse,name,function() if A.running and not A.ours then A.Cancel('MARKET_INTERRUPTED') end end)
            end
        end
    end
    A.Attach()
end
