local _,F=...
local U,C,T=F.UI,F.Catalog,F.Theme
local function who(owner) return owner==F.me and F.L('YOU') or owner end
local function text(parent,size,gold)
    local region=parent:CreateFontString(nil,'OVERLAY',gold and 'GameFontNormal' or 'GameFontHighlightSmall')
    T.Text(region,gold,size); region:SetJustifyH('LEFT'); region:SetWordWrap(true)
    return region
end
local function tip(widget,title,detail,item)
    T.BindItemTooltip(widget,item,title,detail)
end
function U.HideGraphics()
    for _,group in ipairs({U.visualStats or {},U.visualTiles or {}}) do
        for _,widget in ipairs(group) do
            widget:Hide()
            if widget.icon then U.HideBadge(widget.icon) end
        end
    end
end
function U.ShortPrice(item,quantity)
    if not F.Market.Number(quantity,0,10000) then return '?' end
    local q=F.Market.Quote(item,math.max(1,quantity))
    if quantity==0 then return F.Market.Money(0) end
    if q.status~='known' then return '?' end
    return F.Market.Money(q.cost)..((q.stale or q.partial or q.approximate or q.remaining>0) and ' *' or '')
end
function U.ShortBudget(missing)
    local b=F.Market.Budget(missing)
    if b.unknown>0 and b.cost==0 then return '?' end
    return F.Market.Money(b.cost)..((b.uncovered>0 or b.stale>0 or b.partial>0 or b.approximate) and ' *' or '')
end
function U.ShowVisualStats(entries,offset)
    U.visualStats=U.visualStats or {}
    local y=offset or 0
    local width=(434-(#entries-1)*8)/math.max(1,#entries)
    local height=58
    for i,entry in ipairs(entries) do
        local card=U.visualStats[i]
        if not card then
            card=CreateFrame('Frame',nil,U.body,'BackdropTemplate'); T.Skin(card,true); card:EnableMouse(true)
            card.icon=card:CreateTexture(nil,'ARTWORK'); card.icon:SetSize(20,20); card.icon:SetPoint('TOPLEFT',8,-9)
            card.value=text(card,16,true); card.value:SetPoint('TOPLEFT',34,-8)
            card.caption=text(card,12); card.caption:SetPoint('TOPLEFT',8,-32)
            U.visualStats[i]=card
        end
        card:ClearAllPoints(); card:SetPoint('TOPLEFT',(i-1)*(width+8),-y); card:SetWidth(width)
        card.value:SetWidth(width-42); card.value:SetHeight(0); card.value:SetText(entry.value)
        card.icon:SetTexture(entry.icon); card.caption:SetWidth(width-16); card.caption:SetHeight(0); card.caption:SetText(entry.title)
        if entry.item then U.MaterialBadge(card.icon,entry.item) else U.MaterialBadge(card.icon,nil) end
        local valueHeight=card.value:GetStringHeight()
        card.caption:ClearAllPoints(); card.caption:SetPoint('TOPLEFT',8,-(valueHeight+14))
        height=math.max(height,valueHeight+card.caption:GetStringHeight()+22)
        T.Color(card.value,entry.tone or 'heading'); tip(card,entry.item and C.ItemName(entry.item) or entry.title,entry.hint,entry.item); card:Show()
    end
    for i=#entries+1,#U.visualStats do
        U.visualStats[i]:Hide()
        if U.visualStats[i].icon then U.HideBadge(U.visualStats[i].icon) end
    end
    for i=1,#entries do U.visualStats[i]:SetHeight(height) end
    U.bodyText:Hide(); U.body:SetHeight(math.max(240,y+height+16))
    return y+height+10
end
-- Crafting-material badge. A small hammer in the top-right corner of an item icon
-- marks items that professions consume: the client's own item class, a bundled list
-- and the known recipes decide, so a player who has scanned nothing still sees every
-- trade good and reagent. Every icon surface calls U.MaterialBadge after it sets the
-- item texture.
--
-- Rules, each one fixing a reported problem:
--  * The badge is a small frame on the icon's own button. It takes that button's
--    strata and level, so windows and tooltips above the bags cover it, and it moves,
--    scrolls, clips and hides together with the button. No screen-wide overlay.
--  * Nothing is written into Blizzard tables or frames' Lua fields: badges are found
--    through a weak map, and Blizzard methods are only read, never driven.
--  * Bags and bank refresh from secure post-hooks on the client's own redraw methods
--    (UpdateItems, Refresh). No timers, no OnUpdate polling, no sweep per bag event.
U.BADGE_ICON='Interface\\Icons\\INV_Hammer_20'
U.BADGE_BORDER_COLOR={0.92, 0.78, 0.20, 0.92}
U.BADGE_BORDER_OFFSET=2
U.BADGE_MASK='Interface\\CharacterFrame\\TempPortraitAlphaMask'
U.MAX_BAG_SLOTS=400
U.badges=setmetatable({},{__mode='k'})
function U.BadgesEnabled()
    return not (F.db and F.db.settings and F.db.settings.materialBadges == false)
end
function U.BadgeOf(icon) return icon and U.badges[icon] end
function U.BadgeShown(icon)
    local badge=U.BadgeOf(icon)
    return badge~=nil and badge:IsShown()==true
end
local function roundMask(frame,texture)
    if not frame.CreateMaskTexture or not texture.AddMaskTexture then return end
    local mask=frame:CreateMaskTexture()
    if not mask then return end
    if mask.SetTexture then mask:SetTexture(U.BADGE_MASK,'CLAMPTOBLACKADDITIVE','CLAMPTOBLACKADDITIVE') end
    if mask.SetAllPoints then mask:SetAllPoints(texture) end
    texture:AddMaskTexture(mask); texture.mask=mask
end
local function createBadge(icon)
    local owner=icon.GetParent and icon:GetParent()
    if type(owner)~='table' or not owner.CreateTexture or not owner.GetFrameLevel then return nil end
    local badge=CreateFrame('Frame',nil,owner)
    badge:Hide()
    badge.border=badge:CreateTexture(nil,'OVERLAY',nil,6)
    badge.hammer=badge:CreateTexture(nil,'OVERLAY',nil,7)
    badge.hammer:SetTexture(U.BADGE_ICON); badge.hammer:SetTexCoord(.07,.93,.07,.93)
    badge.hammer:SetAllPoints(badge)
    local offset=U.BADGE_BORDER_OFFSET or 2
    badge.border:SetPoint('TOPLEFT',badge,'TOPLEFT',-offset,offset)
    badge.border:SetPoint('BOTTOMRIGHT',badge,'BOTTOMRIGHT',offset,-offset)
    local c=U.BADGE_BORDER_COLOR
    badge.border:SetColorTexture(c[1],c[2],c[3],c[4] or 1)
    roundMask(badge,badge.border); roundMask(badge,badge.hammer)
    badge.icon=icon
    U.badges[icon]=badge
    return badge
end
function U.HideBadge(icon)
    local badge=U.BadgeOf(icon)
    if badge then badge:Hide() end
end
function U.MaterialBadge(icon,item)
    if type(icon)~='table' then return end
    local show=item~=nil and U.BadgesEnabled() and F.Catalog.IsCraftMaterial(item)
    local badge=U.badges[icon]
    if not show then
        if badge then badge:Hide() end
        return
    end
    badge=badge or createBadge(icon)
    if not badge then return end
    local owner=badge:GetParent()
    -- Re-read every time: pooled Blizzard buttons change level between uses.
    if owner and owner.GetFrameLevel then badge:SetFrameLevel((owner:GetFrameLevel() or 0)+3) end
    local width=icon.GetWidth and icon:GetWidth()
    if type(width)~='number' or width<=0 then width=30 end
    local size=math.max(8,math.min(13,width*0.42))
    -- Anchored to the icon once; bag redraws happen often, re-anchoring is not needed.
    if badge.size~=size then
        badge:ClearAllPoints()
        badge:SetSize(size,size)
        badge:SetPoint('TOPRIGHT',icon,'TOPRIGHT',1,-1)
        badge.size=size
    end
    badge:Show()
end
-- Container frames that hold bag item buttons: the combined bag and the numbered
-- per-bag frames.
function U.BagContainers()
    local found,seen={},{}
    local function add(frame)
        if type(frame)~='table' or seen[frame] then return end
        seen[frame]=true; found[#found+1]=frame
    end
    add(_G.ContainerFrameCombinedBags)
    local total=math.max(NUM_CONTAINER_FRAMES or 0, NUM_TOTAL_BAG_FRAMES or 0, 14)
    for index=1,total do add(_G['ContainerFrame'..index]) end
    return found
end
local function iconOf(button)
    if type(button)~='table' then return nil end
    return button.icon or button.Icon or button.IconTexture
end
-- One slot: the item comes from the read-only container API, junk never qualifies.
function U.SlotBadge(button,bagID,slotID)
    local icon=iconOf(button)
    if not icon then return end
    local item
    if U.BadgesEnabled() and type(bagID)=='number' and type(slotID)=='number' then
        local get=C_Container and C_Container.GetContainerItemInfo
        if get then
            local ok,info=pcall(get,bagID,slotID)
            if ok and type(info)=='table' and type(info.itemID)=='number' and info.quality~=0 then
                item='item:'..info.itemID
            end
        end
    end
    U.MaterialBadge(icon,item)
end
-- Buttons of one container, through the client's own read-only iterator when it
-- exists, otherwise its Items table or ItemN children. Always bounded.
function U.ContainerButtons(container)
    local buttons={}
    if type(container)~='table' then return buttons end
    if container.EnumerateValidItems then
        local ok=pcall(function()
            for _,button in container:EnumerateValidItems() do
                if #buttons>=U.MAX_BAG_SLOTS then break end
                buttons[#buttons+1]=button
            end
        end)
        if ok and #buttons>0 then return buttons end
        buttons={}
    end
    if type(container.Items)=='table' then
        for index=1,U.MAX_BAG_SLOTS do
            local button=container.Items[index]
            if button==nil then break end
            buttons[#buttons+1]=button
        end
        return buttons
    end
    local name=container.GetName and container:GetName()
    for index=1,math.min(container.size or 36,U.MAX_BAG_SLOTS) do
        local button=container['Item'..index] or (name and _G[name..'Item'..index])
        if button then buttons[#buttons+1]=button end
    end
    return buttons
end
local function bagAndSlot(button,container)
    local bagID,slotID
    if button.GetBagID then local ok,value=pcall(button.GetBagID,button); if ok then bagID=value end end
    if type(bagID)~='number' and container and container.GetID then
        local ok,value=pcall(container.GetID,container); if ok then bagID=value end
    end
    if button.GetID then local ok,value=pcall(button.GetID,button); if ok then slotID=value end end
    return bagID,slotID
end
-- Hidden containers are skipped, not cleared: the combined bag and the per-bag frames
-- can list the same buttons, and a badge on a hidden button is hidden with it anyway.
function U.RefreshContainer(container)
    if type(container)~='table' then return end
    if container.IsShown and not container:IsShown() then return end
    for _,button in ipairs(U.ContainerButtons(container)) do
        U.SlotBadge(button,bagAndSlot(button,container))
    end
end
function U.BankPanel()
    return _G.BankPanel or (_G.BankFrame and _G.BankFrame.BankPanel)
end
local function bankButtonSlot(button)
    local bagID,slotID
    if button.GetBankTabID then local ok,value=pcall(button.GetBankTabID,button); if ok then bagID=value end end
    if button.GetContainerSlotID then local ok,value=pcall(button.GetContainerSlotID,button); if ok then slotID=value end end
    return bagID,slotID
end
U.hookedBankButtons=setmetatable({},{__mode='k'})
local function watchBankButton(button)
    if U.hookedBankButtons[button] or type(button.Refresh)~='function' or not hooksecurefunc then return end
    U.hookedBankButtons[button]=true
    hooksecurefunc(button,'Refresh',function(self) U.SlotBadge(self,bankButtonSlot(self)) end)
end
function U.RefreshBankBadges()
    local panel=U.BankPanel()
    if type(panel)~='table' or not panel.EnumerateValidItems then return end
    pcall(function()
        local count=0
        for button in panel:EnumerateValidItems() do
            count=count+1; if count>U.MAX_BAG_SLOTS then break end
            if type(button)=='table' then
                watchBankButton(button)
                U.SlotBadge(button,bankButtonSlot(button))
            end
        end
    end)
end
-- Secure post-hooks on the client's redraw methods. hooksecurefunc leaves the
-- original untouched and runs our code after it, so Blizzard keeps its secure state.
U.hookedContainers=setmetatable({},{__mode='k'})
function U.HookBagContainers()
    if not hooksecurefunc then return end
    for _,container in ipairs(U.BagContainers()) do
        if not U.hookedContainers[container] and type(container.UpdateItems)=='function' then
            U.hookedContainers[container]=true
            hooksecurefunc(container,'UpdateItems',function(self) U.RefreshContainer(self) end)
        end
    end
    local panel=U.BankPanel()
    if type(panel)=='table' and not U.bankPanelHooked then
        for _,method in ipairs({'GenerateItemSlotsForSelectedTab','RefreshAllItemsForSelectedTab'}) do
            if type(panel[method])=='function' then
                U.bankPanelHooked=true
                hooksecurefunc(panel,method,function() U.RefreshBankBadges() end)
            end
        end
    end
end
-- Full refresh: settings toggle and the slash command. Bag and bank redraws keep the
-- badges current on their own after this.
function U.BagBadges()
    U.HookBagContainers()
    for _,container in ipairs(U.BagContainers()) do U.RefreshContainer(container) end
    U.RefreshBankBadges()
end
function U.UpdateBadges()
    if not U.BadgesEnabled() then
        for _,badge in pairs(U.badges) do badge:Hide() end
        return
    end
    U.BagBadges()
end
function U.BadgeReport()
    local hooked,shown=0,0
    for _ in pairs(U.hookedContainers) do hooked=hooked+1 end
    for _,badge in pairs(U.badges) do if badge:IsShown() then shown=shown+1 end end
    F.Print('badges: enabled='..tostring(U.BadgesEnabled())..' / containers hooked='..hooked..
        ' / bank hooked='..tostring(U.bankPanelHooked==true)..' / shown='..shown)
end
function U.ShowVisualTiles(entries,offset)
    U.visualTiles=U.visualTiles or {}
    for _,tile in ipairs(U.visualTiles) do
        tile:Hide()
        if tile.icon then U.HideBadge(tile.icon) end
    end
    local y=offset or 0
    for start=1,#entries,2 do
        local height,pair=64,{}
        for i=start,math.min(start+1,#entries) do
            local entry=entries[i]
            local tile=U.visualTiles[i]
            if not tile then
                tile=CreateFrame('Button',nil,U.body,'BackdropTemplate'); T.Skin(tile,true); tile:SetWidth(212)
                tile.icon=tile:CreateTexture(nil,'ARTWORK'); tile.icon:SetSize(36,36); tile.icon:SetPoint('TOPLEFT',8,-8)
                tile.title=text(tile,12,true); tile.title:SetPoint('TOPLEFT',52,-8); tile.title:SetWidth(152)
                tile.detail=text(tile,12); tile.detail:SetWidth(152)
                tile.track=tile:CreateTexture(nil,'BACKGROUND'); tile.track:SetColorTexture(.22,.19,.14,1)
                tile.track:SetHeight(4); tile.track:SetPoint('BOTTOMLEFT',8,8); tile.track:SetWidth(196)
                tile.fill=tile:CreateTexture(nil,'ARTWORK'); tile.fill:SetHeight(4); tile.fill:SetPoint('BOTTOMLEFT',8,8)
                tile:SetScript('OnClick',function(self) if self.entry.run then T.HideTooltip(); self.entry.run() end end)
                U.visualTiles[i]=tile
            end
            tile.entry=entry; tile:ClearAllPoints(); tile:SetPoint('TOPLEFT',(i-start)*222,-y)
            tile.icon:SetTexture(entry.icon or C.Icon(entry.item)); tile.title:SetHeight(0); tile.title:SetText(C.Safe(entry.title))
            U.MaterialBadge(tile.icon,entry.item)
            tile.detail:ClearAllPoints(); tile.detail:SetPoint('TOPLEFT',52,-(12+tile.title:GetStringHeight()))
            tile.detail:SetHeight(0); tile.detail:SetText(C.Safe(entry.text or ''))
            height=math.max(height,tile.title:GetStringHeight()+tile.detail:GetStringHeight()+32)
            local tone=entry.tone or 'muted'; local color=T.colors[tone] or T.colors.muted
            if T.IsNeon() then
                tile:SetBackdropColor(0.040, 0.065, 0.105, 0.98)
                tile:SetBackdropBorderColor(0.094, 0.145, 0.210, 0.85)
                tile.track:SetColorTexture(0.060, 0.095, 0.150, 1.0)
            else
                tile:SetBackdropBorderColor(.22,.20,.17,1)
                tile.track:SetColorTexture(.22,.19,.14,1)
            end
            T.Color(tile.detail,tone)
            local progress=entry.maximum and entry.maximum>0
            tile.track:SetShown(not not progress); tile.fill:SetShown(not not progress and (entry.current or 0)>0)
            if progress then
                tile.fill:SetWidth(math.max(1,196*math.min(1,(entry.current or 0)/entry.maximum)))
                if T.IsNeon() then
                    tile.fill:SetColorTexture(0.0, 0.80, 1.0, 1.0)
                else
                    tile.fill:SetColorTexture(color[1],color[2],color[3],1)
                end
            end
            tip(tile,entry.title,entry.hint,entry.item); tile:Show(); pair[#pair+1]=tile
        end
        for _,tile in ipairs(pair) do tile:SetHeight(height) end
        y=y+height+8
    end
    U.bodyText:Hide(); U.body:SetHeight(math.max(240,y+8)); return y
end
-- Each reagent retains its own name/count tooltip. No links to secure bag buttons.
function U.DrawIngredients(row,reagents,top)
    row.ingredients=row.ingredients or {}
    for _,widget in ipairs(row.ingredients) do widget:Hide() end
    local keys=F.Keys(reagents or {})
    local y,height=top,0
    for i,item in ipairs(keys) do
        if i>1 and (i-1)%7==0 then y=y+height+4; height=0 end
        local widget=row.ingredients[i]
        if not widget then
            widget=CreateFrame('Frame',nil,row); widget:SetSize(54,46); widget:EnableMouse(true)
            widget.icon=widget:CreateTexture(nil,'ARTWORK'); widget.icon:SetSize(26,26); widget.icon:SetPoint('TOPLEFT',14,0)
            widget.count=text(widget,12); widget.count:SetPoint('TOPLEFT',0,-28); widget.count:SetWidth(54); widget.count:SetJustifyH('CENTER')
            row.ingredients[i]=widget
        end
        widget:ClearAllPoints(); widget:SetPoint('TOPLEFT',10+((i-1)%7)*59,-y)
        widget.icon:SetTexture(C.Icon(item)); widget.count:SetText(tostring(reagents[item]))
        U.MaterialBadge(widget.icon,item)
        widget:SetHeight(28+widget.count:GetStringHeight()+4); height=math.max(height,widget:GetHeight())
        tip(widget,C.ItemName(item),'x'..reagents[item],item); widget:Show()
    end
    return #keys>0 and y+height+4 or top
end
function U.ToggleVisual(key)
    U.visualExpanded=U.visualExpanded or {}
    U.visualExpanded[key]=not U.visualExpanded[key]
    local position=U.details:GetVerticalScroll() or 0
    U.RenderSelection(); U.LayoutDetails()
    U.details:SetVerticalScroll(math.min(position,U.details:GetVerticalScrollRange()))
end
function U.NextCraft(plan)
    for i,step in ipairs(plan.steps) do
        if step.owner==F.me then
            local ready=true
            for item,quantity in pairs(step.reagents) do if F.Adapter.ItemCount(item)<quantity then ready=false; break end end
            if ready then return i end
        end
    end
end
function U.RenderRecipe(entry)
    local r,qty=entry.recipe,U.Quantity()
    if not F.Integer(qty,1,10000) then U.Show(F.L('QUANTITY_ERROR'),entry.title); return end
    local owned=F.Adapter.StockCount(entry.item)
    local batches=math.ceil(math.max(0,qty-owned)/r.quantity)
    U.Show('',entry.title,who(entry.owner))
    U.detailItem=entry.item; U.hero:SetTexture(C.Icon(entry.item)); U.MaterialBadge(U.hero,entry.item)
    U.crafter:SetText(F.L('CHANGE_CRAFTER')); U.crafter:SetShown(#entry.providers>1)
    U.crafter:SetScript('OnEnter',function(self)
        local names,seen={},{}
        for _,p in ipairs(U.selectedEntry.providers) do if not seen[p.owner] then seen[p.owner]=true; names[#names+1]=who(p.owner) end end
        T.ShowTooltip(self,F.L('AVAILABLE_CRAFTERS'),table.concat(names,' / '))
    end)
    U.crafter:SetScript('OnLeave',T.HideTooltip)
    U.enqueue:SetText(F.L('QUEUE_ADD')); U.enqueue:Show()
    local y=U.ShowVisualStats({
        {item=entry.item,title=F.L('VIS_TARGET'),value=tostring(qty),icon=C.Icon(entry.item)},
        {title=F.L('VIS_OWNED'),value=tostring(owned),icon='Interface\\Icons\\INV_Misc_Bag_08',tone=owned>=qty and 'good' or 'muted'},
        {title=F.L('VIS_CRAFTS'),value=tostring(batches),icon='Interface\\Icons\\Trade_Engineering',hint=string.format(F.L('RECIPE_OVERVIEW'),qty,owned,r.quantity,batches)},
    })
    local tiles={}
    for _,item in ipairs(F.Keys(r.reagents)) do
        local needed=r.reagents[item]*batches; local have=F.Adapter.StockCount(item)
        local shortage=math.max(0,needed-have)
        tiles[#tiles+1]={item=item,title=C.ItemName(item),current=math.min(have,needed),maximum=needed,
            text=have..' / '..needed..(shortage>0 and '  '..U.ShortPrice(item,shortage) or ''),tone=have>=needed and 'good' or 'missing',
            hint=string.format(F.L('MATERIAL_CARD'),F.Adapter.ItemCount(item),F.Bank.Count(item),needed)..
                (shortage>0 and '\n'..U.PriceText(item,shortage) or ''),
            run=function() U.FindCrafters(item,math.max(1,shortage)) end}
    end
    y=U.ShowVisualTiles(tiles,y)
    local notes={}
    if #tiles==0 then notes[#notes+1]={title=F.L('NO_REAGENTS')} end
    for _,station in ipairs(F.Keys(r.stations)) do notes[#notes+1]={title=F.L('CAMP')..station,tone='missing'} end
    if r.blueprint then notes[#notes+1]={title=F.L('FILTER_BLUEPRINT'),tone='blueprint'} end
    if #notes>0 then U.ShowSourceRows(notes,y) end
end
function U.RenderHome()
    local plan=F.Queue.Build()
    U.Show('',F.me,(UnitClass and UnitClass('player') or '?')..'  '..(UnitLevel and UnitLevel('player') or 0))
    if SetPortraitTexture then SetPortraitTexture(U.hero,'player') end
    local tiles={}
    local peers=math.max(0,#F.Keys(F.Profiles())-1)
    local channel=F.Net.Channel()
    local ready=0
    for _,state in ipairs(plan.goalStates) do if state.ready then ready=ready+1 end end
    tiles[#tiles+1]={title=F.L('PAGE_queue'),icon='Interface\\Icons\\INV_Misc_Note_05',
        text=string.format(F.L('VIS_QUEUE_MINI'),#plan.goals,#F.Keys(plan.missing)),hint=string.format(F.L('QUEUE_SUMMARY'),#plan.goals,ready,#F.Keys(plan.missing)),
        run=function() U.Navigate('queue') end}
    tiles[#tiles+1]={title=F.L('PAGE_network'),icon='Interface\\Icons\\INV_Misc_GroupLooking',
        text=tostring(peers),tone=channel and F.db.settings.sharing and 'good' or 'muted',
        hint=F.L('NETWORK_CHANNEL')..(channel and F.L('CHANNEL_'..channel) or F.L('NETWORK_NO_CHANNEL'))..(F.Net.lastError and '\n'..F.Net.lastError or ''),
        run=function() U.Navigate('network') end}
    local y=U.ShowVisualTiles(tiles)
    local notes=U.BankNotes()
    if next(F.localProfile.professions)==nil then
        table.insert(notes,1,{title=F.L('START_SCAN'),actions={{text=F.L('Сканировать'),run=function() F.Command('scan') end}}})
    end
    U.ShowSourceRows(notes,y)
end

-- "Bank materials" card. Collapsed it shows the snapshot age and how many
-- crafting materials are stored; expanding it lists those materials with their
-- amounts, so the counts come from the saved snapshot and stay private.
U.MAX_BANK_MATERIAL_ROWS=12
function U.BankNotes()
    local notes={}
    local materials=F.Bank.Materials()
    local card={title=F.L('BANK_SECTION'),icon='Interface\\Icons\\INV_Misc_Bag_08',
        text=F.Bank.Status()..'\n'..string.format(F.L('BANK_MATERIAL_LIST'),#materials),
        hint=F.L('BANK_REMINDER'),visual=true,key='bank/materials'}
    notes[#notes+1]=card
    if not (U.visualExpanded and U.visualExpanded['bank/materials']) then return notes end
    if #materials==0 then
        notes[#notes+1]={title=F.L('BANK_MATERIAL_EMPTY'),tone='muted'}
        return notes
    end
    for index,material in ipairs(materials) do
        if index>U.MAX_BANK_MATERIAL_ROWS then
            notes[#notes+1]={title='+'..(#materials-U.MAX_BANK_MATERIAL_ROWS),tone='muted'}
            break
        end
        notes[#notes+1]={title=C.ItemName(material.item),text='x'..material.count,item=material.item,tone='text'}
    end
    return notes
end

function U.RenderPlan()
    local p=U.planData
    U.recipeOptionsRendered={}
    U.Show('',C.ItemName(p.target)..' x'..p.quantity,F.L(p.complete and (#p.steps>0 and 'VIS_READY' or 'VIS_OWNED') or 'VIS_GET'),p.complete and 'good' or 'missing')
    U.detailItem=p.target; U.hero:SetTexture(C.Icon(p.target)); U.MaterialBadge(U.hero,p.target)
    local y=U.ShowVisualStats({
        {title=F.L('VIS_GET'),value=tostring(#F.Keys(p.missing)),icon='Interface\\Icons\\INV_Misc_Bag_08',tone=next(p.missing) and 'missing' or 'good'},
        {title=F.L('VIS_CRAFTS'),value=tostring(#p.steps),icon='Interface\\Icons\\Trade_Engineering'},
        {title=F.L('VIS_COST'),value=U.ShortBudget(p.missing),icon='Interface\\Icons\\INV_Misc_Coin_01',hint=U.BudgetText(p.missing)},
    })
    local rows={}
    if next(p.missing) then rows[#rows+1]={section=true,title=F.L('VIS_GET')} end
    for _,item in ipairs(F.Keys(p.missing)) do
        local id,m=item,p.materials and p.materials[item]
        local reason=p.missingReasons[item]
        local hint=F.L('MISSING_REASON_'..reason)..('\n'..U.PriceText(item,p.missing[item]))
        local actions={}
        local source
        if m then
            for _,candidate in ipairs(m.alternatives) do if candidate.ready then source=candidate; break end end
        end
        if source and id~=p.target then
            local owner,recipeID=source.owner,source.recipeID
            local batches=math.ceil(math.max(0,m.quantity-m.stock)/source.recipe.quantity)
            local inputs={}
            for reagent,count in pairs(source.recipe.reagents) do inputs[#inputs+1]=C.ItemName(reagent)..' x'..(count*batches) end
            hint=hint..'\n'..F.L('CHAIN_OR_MAKE')..'\n'..table.concat(inputs,', ')
            actions[#actions+1]={text=string.format(F.L('CHAIN_MAKE_BUTTON'),math.max(0,m.quantity-m.stock)),run=function() U.ChooseSource(id,{owner=owner,recipeID=recipeID}) end}
        end
        if m and id~=p.target and #m.alternatives>0 then
            actions[#actions+1]={text=F.L('VIS_SOURCES'),run=function() U.OpenSources(id) end}
        end
        rows[#rows+1]={key='get/'..id,visual=true,item=id,title=C.ItemName(id)..' x'..p.missing[id],tone='missing',
            text=U.ShortPrice(id,p.missing[id])..
                ((reason=='camp' or reason=='source' or reason=='cycle' or reason=='limit') and '\n'..F.L('MISSING_REASON_'..reason) or ''),hint=hint,actions=actions}
        if m then U.AddRecipeOptions(rows,id,m) end
    end
    if #p.steps>0 then rows[#rows+1]={section=true,title=F.L('VIS_MAKE')} end
    local nextCraft=U.NextCraft(p)
    for i,step in ipairs(p.steps) do
        local id,m=step.item,p.materials and p.materials[step.item]
        local actions={}
        if m and id~=p.target then
            actions[#actions+1]={text=string.format(F.L('CHAIN_GET_BUTTON'),math.max(0,m.quantity-m.stock)),run=function() U.ChooseSource(id,'external') end}
            if #m.alternatives>1 then actions[#actions+1]={text=F.L('VIS_SOURCES'),run=function() U.OpenSources(id) end} end
        end
        local hint=F.L('MANUAL_CRAFT')
        for _,station in ipairs(F.Keys(step.stations)) do hint=hint..'\n'..F.L('CAMP')..station..': '..who(step.stations[station]) end
        rows[#rows+1]={key='make/'..i,visual=true,item=id,title=i..'. '..C.ItemName(id,step.name)..' x'..step.quantity,
            text=who(step.owner)..(i==nextCraft and '  /  '..F.L('VIS_READY') or ''),tone=i==nextCraft and 'good' or nil,reagents=step.reagents,hint=hint,actions=actions}
        if m then U.AddRecipeOptions(rows,id,m) end
    end
    if #p.steps==0 and p.complete then rows[#rows+1]={title=F.L('ALREADY_OWNED'),tone='good'} end
    if #p.warnings>0 then rows[#rows+1]={title=F.L('PLAN_NEEDS'),text=F.L('PLAN_CYCLE_WARNING'),tone='missing'} end
    rows[#rows+1]={section=true,title=F.L('VIS_DETAILS'),actions={{text=U.planDetails and '-' or '+',run=function() U.planDetails=not U.planDetails; U.RenderSelection(); U.LayoutDetails() end}}}
    if U.planDetails then
        for _,item in ipairs(F.Keys(p.supplied)) do
            local bags=p.bagSupplied and p.bagSupplied[item] or p.supplied[item]
            rows[#rows+1]={item=item,title=C.ItemName(item)..' x'..p.supplied[item],text=string.format(F.L('STOCK_CARD'),bags,p.supplied[item]-bags),tone='good'}
        end
        if F.db.settings.useBank~=false then rows[#rows+1]={title=F.L('BANK_SECTION'),text=F.Bank.Status()..'\n'..F.L('BANK_REMINDER')} end
        rows[#rows+1]={text=F.L('MANUAL_CRAFT')}
    end
    U.ShowSourceRows(rows,y)
end
