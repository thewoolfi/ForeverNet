-- Crafting-material badge and the bank material list on the home page.
local F,U=ForeverNet,ForeverNet.UI
local C=F.Catalog
U.Status() -- build the window so the widgets the badge attaches to exist
assert(U.body and U.body.CreateTexture)

-- A known recipe makes its reagents crafting materials; anything else is not.
F.localProfile.recipes['spell:testbadge']={name='Test badge',output='item:9500',quantity=1,
    profession='skill:202',blueprint=false,reagents={['item:9501']=2,['item:9502']=1},stations={}}
C.InvalidateMaterials()
assert(C.IsCraftMaterial('item:9501'))
assert(C.IsCraftMaterial('item:9502'))
assert(not C.IsCraftMaterial('item:9503'))
-- Only real item keys qualify; pseudo keys and malformed input never match.
assert(not C.IsCraftMaterial('spell:testbadge'))
assert(not C.IsCraftMaterial('custom:gear'))
assert(not C.IsCraftMaterial(nil))
assert(not C.IsCraftMaterial(9501))

-- The cache must not outlive the data, even when a caller forgets to clear it.
F.localProfile.recipes['spell:testbadge2']={name='Test badge 2',output='item:9504',quantity=1,
    profession='skill:202',blueprint=false,reagents={['item:9503']=1},stations={}}
F.Touch()
assert(C.IsCraftMaterial('item:9503'))
-- Dropping the recipe again has to be reflected as well.
F.localProfile.recipes['spell:testbadge2']=nil
C.InvalidateMaterials()
assert(not C.IsCraftMaterial('item:9503'))

-- The rule is deliberately narrow: the badge means "a craft consumes this". The
-- client's item class alone is not enough, because it also covers items nobody
-- crafts with.
local itemClasses={[2589]=7,[4359]=7,[6948]=15,[118]=0,[19019]=2,[2447]=5}
C_Item=C_Item or {}
local savedInstant=C_Item.GetItemInfoInstant
C_Item.GetItemInfoInstant=function(id) return id,'Trade Goods','', '', 134, itemClasses[id], itemClasses[id] end
C.InvalidateMaterials()

-- Reagent families are recognised as a family.
assert(C.IsReagentFamily('item:2589'), 'trade goods are not a reagent family')
assert(C.IsReagentFamily('item:2447'), 'reagents are not a reagent family')
assert(not C.IsReagentFamily('item:6948'), 'a miscellaneous item counts as a reagent family')
assert(not C.IsReagentFamily('item:19019'), 'a weapon counts as a reagent family')

-- Vendor junk (quality 0 / poor) must NEVER be craft materials or show badges.
assert(not C.IsCraftMaterial('item:7073'), 'Broken Fang (grey junk) was marked as material')
assert(not C.IsCraftMaterial('item:7074'), 'Chipped Claw (grey junk) was marked as material')
assert(not C.IsCraftMaterial('item:2590'), 'Forest Spider Webbing was marked as material')
assert(not C.IsCraftMaterial('item:4361'), 'Bent Copper Tube was marked as material')

-- Item with quality 0 reported via API is rejected even if in a recipe
local savedQuality=C_Item.GetItemQualityByID
C_Item.GetItemQualityByID=function(id) if id==99999 then return 0 end return nil end
F.localProfile.recipes['spell:junktest']={name='JunkTest',output='item:9500',quantity=1,
    profession='skill:202',blueprint=false,reagents={['item:99999']=1},stations={}}
C.InvalidateMaterials()
assert(not C.IsCraftMaterial('item:99999'), 'quality 0 item in recipe must not be marked as material')
F.localProfile.recipes['spell:junktest']=nil
C_Item.GetItemQualityByID=savedQuality
C.InvalidateMaterials()

-- Known materials are marked even with nothing scanned.
assert(C.IsCraftMaterial('item:2589'), 'a bundled material was not marked')
assert(C.IsCraftMaterial('item:4359'), 'a bundled material was not marked')
assert(C.IsCraftMaterial('item:1210'), 'Shadowgem was not marked')
-- Reagent and trade good families are marked for all professions, even with no recipes scanned.
assert(C.IsCraftMaterial('item:2447'), 'a reagent-family item was not marked')
assert(not C.IsCraftMaterial('item:6948'), 'a miscellaneous item was marked')
assert(not C.IsCraftMaterial('item:19019'), 'a weapon was marked')

-- A recipe that consumes a non-trade-good item marks it as a material.
F.localProfile.recipes['spell:uses']={name='Uses',output='item:9500',quantity=1,
    profession='skill:202',blueprint=false,reagents={['item:118']=1},stations={}}
C.InvalidateMaterials()
assert(C.IsCraftMaterial('item:118'), 'a consumed non-trade item was not marked')
F.localProfile.recipes['spell:uses']=nil
C.InvalidateMaterials()
assert(not C.IsCraftMaterial('item:118'), 'a consumed non-trade item stayed marked after removal')

-- A client without the class API falls back to the rest of the rule quietly.
C_Item.GetItemInfoInstant=nil
C.InvalidateMaterials()
assert(not C.ItemUsedForProfessions('item:2589'))
assert(not C.ItemUsedForProfessions(nil))
assert(not C.ItemUsedForProfessions('custom:gear'))
assert(C.IsCraftMaterial('item:2589'), 'the bundled list stopped working without the API')
C_Item.GetItemInfoInstant=savedInstant
C.InvalidateMaterials()

-- A recipe output is craftable stock only when it is also a reagent-family item, so
-- ordinary crafted gear is never marked. 4455 is a reagent-family item, 4456 is a
-- weapon; both are produced by a recipe below.
itemClasses[4455]=7; itemClasses[4456]=2
F.localProfile.recipes['spell:output']={name='Out',output='item:4455',quantity=1,
    profession='skill:202',blueprint=false,reagents={},stations={}}
F.localProfile.recipes['spell:gear']={name='Gear',output='item:4456',quantity=1,
    profession='skill:202',blueprint=false,reagents={},stations={}}
F.Touch()
C.InvalidateMaterials()
assert(C.KnownRecipeOutput('item:4455'), 'the fixture recipe output is not visible')
assert(C.KnownRecipeOutput('item:4456'), 'the fixture recipe output is not visible')
assert(not C.IsCraftMaterial('item:4456'), 'crafted equipment was marked as a material')
F.localProfile.recipes['spell:output']=nil
F.localProfile.recipes['spell:gear']=nil
F.Touch()
C.InvalidateMaterials()

-- The badge is a small frame on the icon's own button. It takes that button's strata
-- and level (windows and tooltips above the bags cover it), and it moves, clips and
-- hides together with the button. There is no screen-wide overlay any more.
local holder=CreateFrame('Frame',nil,UIParent); holder:SetFrameLevel(7)
local icon=holder:CreateTexture(nil,'ARTWORK'); icon:SetSize(32,32); icon:SetPoint('TOPLEFT',0,0)
U.MaterialBadge(icon,'item:9501')
local badge=U.BadgeOf(icon)
assert(badge and badge:IsShown() and U.BadgeShown(icon))
assert(badge:GetParent()==holder, 'badge is not on the icon owner')
assert(badge:GetFrameLevel()==holder:GetFrameLevel()+3, 'badge is not just above its owner')
assert(badge.strata==nil, 'badge forces its own strata instead of inheriting the owner')
assert(U.BadgeLayer==nil and U.badgeLayer==nil, 'a screen-wide overlay still exists')
assert(rawget(icon,'foreverNetBadge')==nil, 'a field was written into the icon object')
assert(badge.hammer.texture==U.BADGE_ICON)
assert(badge.width>0 and badge.width<=13)
-- The badge sits inside the icon's top-right corner, anchored to the icon region.
local point,relativeTo,relativePoint,offsetX,offsetY=badge:GetPoint(1)
assert(point=='TOPRIGHT' and relativeTo==icon and relativePoint=='TOPRIGHT', 'badge is not anchored to the icon corner')
assert(offsetX==1 and offsetY==-1, 'badge offsets do not place it inside the corner')
assert(badge:GetWidth()<icon:GetWidth(), 'badge is not smaller than the icon')
local bpoint1,_,_,boffsetX1,boffsetY1=badge.border:GetPoint(1)
local bpoint2,_,_,boffsetX2,boffsetY2=badge.border:GetPoint(2)
assert((bpoint1=='TOPLEFT' and boffsetX1==-2 and boffsetY1==2) or (bpoint2=='TOPLEFT' and boffsetX2==-2 and boffsetY2==2),
    'badge border TOPLEFT offset is not -2, 2')
assert((bpoint1=='BOTTOMRIGHT' and boffsetX1==2 and boffsetY1==-2) or (bpoint2=='BOTTOMRIGHT' and boffsetX2==2 and boffsetY2==-2),
    'badge border BOTTOMRIGHT offset is not 2, -2')
local cr,cg,cb,ca=badge.border:GetColorTexture()
assert(cr==0.92 and cg==0.78 and cb==0.20 and ca==0.92, 'badge border color is not soft yellow')
assert(badge.border.mask and badge.border.mask.texture==U.BADGE_MASK, 'badge border missing rounded mask')
assert(badge.hammer.mask and badge.hammer.mask.texture==U.BADGE_MASK, 'badge icon missing rounded mask')
U.MaterialBadge(icon,'item:9503'); assert(not U.BadgeShown(icon))
U.MaterialBadge(icon,nil); assert(not U.BadgeShown(icon))
-- Hiding the owner hides the badge with it, without any polling.
U.MaterialBadge(icon,'item:9501'); holder:Hide(); assert(not badge:IsVisible()); holder:Show(); assert(badge:IsVisible())
-- Icons whose owner cannot host a frame simply go without a badge.
U.MaterialBadge(setmetatable({},{__index=function() return nil end}),'item:9501')
-- An icon without layout yet still gets a corner badge of the default size.
local unsized=CreateFrame('Frame',nil,U.body)
local unsizedIcon=unsized:CreateTexture(nil,'ARTWORK')
U.MaterialBadge(unsizedIcon,'item:9501')
assert(U.BadgeShown(unsizedIcon) and U.BadgeOf(unsizedIcon).width<=13)
-- In our scroll lists the badge belongs to the row, so the scroll frame clips it.
local scrollHolder=CreateFrame('Frame',nil,U.body)
local scrollIcon=scrollHolder:CreateTexture(nil,'ARTWORK'); scrollIcon:SetSize(32,32)
U.MaterialBadge(scrollIcon,'item:9501'); assert(U.BadgeOf(scrollIcon):GetParent()==scrollHolder)


-- The bank list keeps crafting materials only, largest amount first.
F.db.banks=F.db.banks or {}
F.db.banks[F.me]={seen=F.Now(),items={['item:9501']=4,['item:9502']=40,['item:9503']=7}}
assert(F.Bank.Count('item:9501')==4)
local materials=F.Bank.Materials()
assert(#materials==2)
assert(materials[1].item=='item:9502' and materials[1].count==40)
assert(materials[2].item=='item:9501' and materials[2].count==4)
assert(F.Bank.MaterialCount()==2)

-- Collapsed the card reports the snapshot age and the material count; expanded
-- it adds one row per material, capped so a full bank cannot flood the page.
U.visualExpanded=U.visualExpanded or {}
U.visualExpanded['bank/materials']=nil
local collapsed=U.BankNotes()
assert(#collapsed==1)
assert(collapsed[1].title==F.L('BANK_SECTION') and collapsed[1].visual and collapsed[1].hint)
assert(collapsed[1].text:find((F.L('BANK_MATERIAL_LIST'):gsub('%%d','2')),1,true))
U.visualExpanded['bank/materials']=true
local expanded=U.BankNotes()
assert(#expanded==3)
assert(expanded[2].item=='item:9502' and expanded[2].text=='x40')
assert(expanded[3].item=='item:9501' and expanded[3].text=='x4')
for i=2,#expanded do assert(expanded[i].item) end

-- The new strings must reach F.Locales for every language. Building them into a
-- private table instead used to make F.L return the raw key name on screen.
local previousLocale=F.db.settings.locale
for _,locale in ipairs(F.LocaleOrder or F.Keys(F.Locales)) do
    if F.Locales[locale] then
        for _,key in ipairs({'BANK_MATERIAL_LIST','BANK_MATERIAL_EMPTY','BANK_EXPAND','BANK_COLLAPSE'}) do
            local value=F.Locales[locale][key]
            assert(type(value)=='string' and value~='' and value~=key,
                'missing translation '..key..' for '..locale)
        end
        assert(F.Locales[locale].BANK_MATERIAL_LIST:find('%d',1,true),
            'bank material count lost its placeholder for '..locale)
    end
end
F.db.settings.locale='ruRU'
assert(F.L('BANK_MATERIAL_LIST'):find('банке',1,true))
assert(F.L('BANK_EXPAND')~='BANK_EXPAND' and F.L('BANK_COLLAPSE')~='BANK_COLLAPSE')
F.db.settings.locale='enUS'
assert(F.L('BANK_MATERIAL_LIST'):find('bank',1,true))
F.db.settings.locale=previousLocale

-- An expanded card with nothing stored says so instead of listing nothing.
F.db.banks[F.me]={seen=F.Now(),items={['item:9503']=1}}
local empty=U.BankNotes()
assert(#empty==2 and empty[2].title==F.L('BANK_MATERIAL_EMPTY'))
U.visualExpanded['bank/materials']=nil

-- The cap keeps the page readable when many materials are stored.
local many={}
for index=1,40 do many['item:'..(9600+index)]=index end
F.db.banks[F.me]={seen=F.Now(),items=many}
F.localProfile.recipes['spell:bulk']={name='Bulk',output='item:9700',quantity=1,
    profession='skill:202',blueprint=false,reagents=many,stations={}}
C.InvalidateMaterials()
U.visualExpanded['bank/materials']=true
local capped=U.BankNotes()
assert(#capped==1+U.MAX_BANK_MATERIAL_ROWS+1)
assert(capped[#capped].title=='+'..(40-U.MAX_BANK_MATERIAL_ROWS))
U.visualExpanded['bank/materials']=nil
F.localProfile.recipes['spell:bulk']=nil
F.localProfile.recipes['spell:testbadge']=nil
C.InvalidateMaterials()
F.db.banks[F.me]=nil

-- Bags: a secure post-hook on each container's own UpdateItems redraw keeps badges
-- current. The mock wraps a method the way the client does: original, then hook.
local hookCalls={}
function hooksecurefunc(target,name,fn)
    if type(target)=='string' then target,name,fn=_G,target,name end
    local original=target[name]
    assert(type(original)=='function','hooked a missing method '..tostring(name))
    hookCalls[#hookCalls+1]=name
    target[name]=function(...) local a,b,c=original(...); fn(...); return a,b,c end
end
C_Container=C_Container or {}
-- The bank block above removed the recipe that makes item:9501 a crafting material.
F.localProfile.recipes['spell:testbadge']={name='Test badge',output='item:9500',quantity=1,
    profession='skill:202',blueprint=false,reagents={['item:9501']=2,['item:9502']=1},stations={}}
C.InvalidateMaterials()
assert(C.IsCraftMaterial('item:9501'))

local combined=CreateFrame('Frame','ContainerFrameCombinedBags',UIParent)
local bagButton=CreateFrame('Button',nil,combined)
bagButton.icon=bagButton:CreateTexture(nil,'ARTWORK'); bagButton.icon:SetSize(36,36)
bagButton.GetBagID=function() return 0 end
bagButton.GetID=function() return 1 end
combined.Items={bagButton}
local redraws=0
function combined:UpdateItems() redraws=redraws+1 end -- the client's own redraw
local contents={itemID=9501,stackCount=3}
C_Container.GetContainerItemInfo=function() return contents end
U.HookBagContainers()
combined:UpdateItems()
assert(redraws==1 and U.BadgeShown(bagButton.icon), 'badge missing after the client redraw')
U.HookBagContainers(); combined:UpdateItems(); assert(redraws==2)
local updateHooks=0
for _,name in ipairs(hookCalls) do if name=='UpdateItems' then updateHooks=updateHooks+1 end end
assert(updateHooks==1, 'a container was hooked more than once')
assert(U.BadgeOf(bagButton.icon):GetParent()==bagButton, 'bag badge is not on the slot button')
-- The badge follows the slot: other items, grey junk and an emptied slot lose it.
contents={itemID=88888,stackCount=1}; combined:UpdateItems(); assert(not U.BadgeShown(bagButton.icon))
contents={itemID=9501,quality=0,stackCount=1}; combined:UpdateItems(); assert(not U.BadgeShown(bagButton.icon))
contents=nil; combined:UpdateItems(); assert(not U.BadgeShown(bagButton.icon))
contents={itemID=9501,stackCount=3}; combined:UpdateItems(); assert(U.BadgeShown(bagButton.icon))
-- Bag, bank and item-data events no longer sweep anything themselves.
local swept=0
local savedRefresh,savedBank=U.RefreshContainer,U.RefreshBankBadges
U.RefreshContainer=function(...) swept=swept+1; return savedRefresh(...) end
U.RefreshBankBadges=function(...) swept=swept+1; return savedBank(...) end
for _,event in ipairs({'BAG_UPDATE_DELAYED','BAG_CONTAINER_UPDATE','PLAYERBANKSLOTS_CHANGED','BANK_TABS_CHANGED'}) do F.Bank.Event(event) end
for i=1,50 do frames[1].scripts.OnEvent(frames[1],'GET_ITEM_INFO_RECEIVED',9501,true) end
assert(swept==0, 'an event swept bags; only the client redraw may')
U.RefreshContainer,U.RefreshBankBadges=savedRefresh,savedBank
-- A full refresh (settings toggle, /fn badges) reaches every container through the
-- client's read-only iterator, skipping iconless buttons and empty containers.
local numbered=CreateFrame('Frame','ContainerFrame1',UIParent)
local good=CreateFrame('Button',nil,numbered)
good.icon=good:CreateTexture(nil,'ARTWORK'); good.icon:SetSize(36,36)
good.GetBagID=function() return 1 end; good.GetID=function() return 2 end
local noIcon=CreateFrame('Button',nil,numbered)
noIcon.GetBagID=function() return 1 end; noIcon.GetID=function() return 3 end
function numbered:EnumerateValidItems()
    local list,i={noIcon,good},0
    return function() i=i+1; if list[i] then return i,list[i] end end
end
local weird=CreateFrame('Frame','ContainerFrame2',UIParent); weird.Items={}
U.BagBadges(); assert(U.BadgeShown(good.icon), 'the numbered container was not refreshed')
-- A closed container hides its badges together with its buttons.
numbered:Hide(); U.BagBadges(); assert(not U.BadgeOf(good.icon):IsVisible(), 'a closed container showed badges')
numbered:Show(); U.BagBadges(); assert(U.BadgeShown(good.icon) and U.BadgeOf(good.icon):IsVisible())
-- The combined bag and a hidden per-bag frame can list the same button. Refreshing
-- the hidden frame must not clear the badge the visible one just drew.
local shared=CreateFrame('Frame','ContainerFrame4',UIParent); shared.Items={good}; shared:Hide()
U.BagBadges(); assert(U.BadgeShown(good.icon), 'a hidden container cleared a shared button badge')
ContainerFrame4=nil
-- Classic-style container: no Items table and no GetBagID; bag from the parent id.
local classicBag=CreateFrame('Frame','ContainerFrame3',UIParent)
classicBag:SetID(2); classicBag.size=16
local classicBtn=CreateFrame('Button','ContainerFrame3Item1',classicBag)
classicBtn:SetID(1)
classicBtn.icon=classicBtn:CreateTexture(nil,'ARTWORK'); classicBtn.icon:SetSize(36,36)
classicBag.Item1=classicBtn
C_Container.GetContainerItemInfo=function(b,s) if b==2 and s==1 then return {itemID=9501,stackCount=2} end end
U.BagBadges(); assert(U.BadgeShown(classicBtn.icon), 'classic container button missing badge')
classicBag:Hide(); U.BagBadges(); assert(not U.BadgeOf(classicBtn.icon):IsVisible())
ContainerFrame3=nil; ContainerFrame3Item1=nil
-- The refresh is bounded, so a huge container cannot lock up the client.
local huge=CreateFrame('Frame','ContainerFrame1',UIParent)
huge.Items={}
for index=1,U.MAX_BAG_SLOTS+50 do
    local button=CreateFrame('Button',nil,huge)
    button.icon=button:CreateTexture(nil,'ARTWORK'); button.icon:SetSize(36,36)
    button.GetBagID=function() return 1 end
    button.GetID=function() return index end
    huge.Items[index]=button
end
C_Container.GetContainerItemInfo=function() return {itemID=9501,stackCount=1} end
U.BagBadges()
assert(U.BadgeShown(huge.Items[1].icon) and U.BadgeOf(huge.Items[U.MAX_BAG_SLOTS+1].icon)==nil)
-- No containers or no container API at all stays quiet.
ContainerFrameCombinedBags=nil; ContainerFrame1=nil; ContainerFrame2=nil
NUM_CONTAINER_FRAMES=nil
U.BagBadges()
local savedApi=C_Container.GetContainerItemInfo
C_Container.GetContainerItemInfo=nil; U.BagBadges(); C_Container.GetContainerItemInfo=savedApi

-- Bank: pooled BankPanel buttons. Each button's own Refresh gets a post-hook when the
-- panel generates or refreshes its slots, so reused buttons follow their new slot.
local bankFrame=CreateFrame('Frame','BankFrame',UIParent)
local panel=CreateFrame('Frame',nil,bankFrame); bankFrame.BankPanel=panel
local activeButtons={}
function panel:EnumerateValidItems() local i=0; return function() i=i+1; return activeButtons[i] end end
function panel:GenerateItemSlotsForSelectedTab() for _,b in ipairs(activeButtons) do b:Refresh() end end
function panel:RefreshAllItemsForSelectedTab() for _,b in ipairs(activeButtons) do b:Refresh() end end
local function bankButton(tab,slot)
    local b=CreateFrame('Button',nil,panel)
    b.icon=b:CreateTexture(nil,'ARTWORK'); b.icon:SetSize(36,36)
    b.tab,b.slot,b.refreshes=tab,slot,0
    b.GetBankTabID=function(self) return self.tab end
    b.GetContainerSlotID=function(self) return self.slot end
    b.Refresh=function(self) self.refreshes=self.refreshes+1 end
    return b
end
local bankSlots={}
C_Container.GetContainerItemInfo=function(bag,slot) return bankSlots[bag..':'..slot] end
bankSlots['6:1']={itemID=1210,stackCount=2} -- Shadowgem, a bundled material
local slotA=bankButton(6,1); activeButtons={slotA}
U.bankPanelHooked=nil; U.HookBagContainers()
panel:GenerateItemSlotsForSelectedTab()
assert(U.BadgeShown(slotA.icon), 'bank badge missing after the panel generated its slots')
assert(U.BadgeOf(slotA.icon):GetParent()==slotA, 'bank badge is not on the bank button')
bankSlots['6:1']=nil; slotA:Refresh(); assert(not U.BadgeShown(slotA.icon), 'bank badge stayed on an emptied slot')
-- Page switch: the pooled button now shows another slot.
bankSlots['7:5']={itemID=9501,stackCount=1}; slotA.tab,slotA.slot=7,5; slotA:Refresh()
assert(U.BadgeShown(slotA.icon), 'a reused bank button kept the previous slot state')
panel:GenerateItemSlotsForSelectedTab(); panel:RefreshAllItemsForSelectedTab()
local refreshHooks=0
for _,name in ipairs(hookCalls) do if name=='Refresh' then refreshHooks=refreshHooks+1 end end
assert(refreshHooks==1, 'a bank button was hooked more than once')
-- Opening or closing the bank schedules the stock scan only.
F.Bank.Event('BANKFRAME_OPENED'); F.Bank.Event('BANKFRAME_CLOSED')
BankFrame=nil

-- The expand control carries a word, not a bare symbol, and flips its label.
local collapsedText=F.L('BANK_EXPAND')
local expandedText=F.L('BANK_COLLAPSE')
assert(collapsedText~='BANK_EXPAND' and expandedText~='BANK_COLLAPSE')
assert(collapsedText~=expandedText)
U.visualExpanded=U.visualExpanded or {}
U.visualExpanded['bank/materials']=nil
U.RenderHome()
local checked=0
for _,row in ipairs(U.sourceRows or {}) do
    if row.more and row.more.expandKey then
        assert(row.more:GetText()==F.L(row.more.expandKey))
        assert(row.more:GetText()~='+' and row.more:GetText()~='-')
        checked=checked+1
    end
end
assert(checked>0, 'no expandable row rendered on the home page')
U.visualExpanded['bank/materials']=true
U.RenderHome()
for _,row in ipairs(U.sourceRows or {}) do
    if row.more and row.more.expandKey=='BANK_COLLAPSE' then
        assert(row.more:GetText()==F.L('BANK_COLLAPSE'))
    end
end
U.visualExpanded['bank/materials']=nil

-- The diagnostic summary runs without errors.
U.BadgeReport()

-- Every icon gets its own badge; nothing is pooled or shared between icons.
local badgeIcons={}
for index=1,210 do
    local f=CreateFrame('Frame',nil,U.body)
    f:SetSize(32,32)
    local ic=f:CreateTexture(nil,'ARTWORK'); ic:SetSize(32,32)
    badgeIcons[index]=ic
    U.MaterialBadge(ic,'item:9501')
end
assert(U.BadgeOf(badgeIcons[200])~=U.BadgeOf(badgeIcons[201]) and U.BadgeOf(badgeIcons[201])~=U.BadgeOf(badgeIcons[202]))
assert(U.BadgeShown(badgeIcons[200]) and U.BadgeShown(badgeIcons[201]))


-- Setting to toggle material badges on and off
F.Settings.Open()
local badgeCheck=F.Settings.checks[8]
assert(badgeCheck and badgeCheck.key=='materialBadges', 'checkbox 8 is not materialBadges')
assert(badgeCheck.locale=='SETTING_MATERIAL_BADGES', 'checkbox 8 has wrong locale key')
assert(badgeCheck:GetChecked(), 'badge setting should be checked by default')
assert(U.BadgesEnabled(), 'badges should be enabled by default')

-- Unchecking hides badges in UI and prevents drawing
badgeCheck:SetChecked(false); badgeCheck.scripts.OnClick(badgeCheck)
assert(F.db.settings.materialBadges==false)
assert(not U.BadgesEnabled())
local testIcon=CreateFrame('Frame',nil,UIParent):CreateTexture(nil,'ARTWORK'); testIcon:SetSize(32,32)
U.MaterialBadge(testIcon,'item:9501')
assert(not U.BadgeShown(testIcon), 'badge drawn while setting disabled')

-- Slash command /fn badges on / off
F.Command('badges on')
assert(F.db.settings.materialBadges==true and U.BadgesEnabled())
assert(badgeCheck:GetChecked(), 'settings checkbox did not reflect badges on')
U.MaterialBadge(testIcon,'item:9501')
assert(U.BadgeShown(testIcon), 'badge missing after badges on')

F.Command('badges off')
assert(F.db.settings.materialBadges==false and not U.BadgesEnabled())
assert(not badgeCheck:GetChecked(), 'settings checkbox did not reflect badges off')
assert(not U.BadgeShown(testIcon), 'badge not hidden after badges off')

-- Re-enabling via checkbox restores badges
badgeCheck:SetChecked(true); badgeCheck.scripts.OnClick(badgeCheck)
assert(F.db.settings.materialBadges==true and U.BadgesEnabled())
U.MaterialBadge(testIcon,'item:9501')
assert(U.BadgeShown(testIcon), 'badge not shown after re-enabling setting')

-- Tooltip on hover
badgeCheck.scripts.OnEnter(badgeCheck)
assert(F.Theme.tooltip and F.Theme.tooltip.title:GetText()==F.L('SETTING_MATERIAL_BADGES'))
badgeCheck.scripts.OnLeave(badgeCheck)

