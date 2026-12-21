local F,A,M=ForeverNet,ForeverNet.Auction,ForeverNet.Market
local queries,pages,hooks=0,0,{}
local ready=true
local offers={{itemID=2318,quantity=4,unitPrice=1000,numOwnerItems=1,containsAccountItem=false},
    {itemID=2318,quantity=5,unitPrice=1200,numOwnerItems=0,containsAccountItem=false}}
local complete=false
C_AuctionHouse={
    GetItemKeyInfo=function(key) return {itemID=key.itemID,isCommodity=true,isEquipment=key.itemID==900,isPet=false} end,
    IsThrottledMessageSystemReady=function() return ready end,
    SendSearchQuery=function(key) queries=queries+1; if hooks.SendSearchQuery then hooks.SendSearchQuery() end end,
    GetNumCommoditySearchResults=function() return #offers end,
    HasFullCommoditySearchResults=function() return complete end,
    GetCommoditySearchResultInfo=function(_,i) return offers[i] end,
    RequestMoreCommoditySearchResults=function() pages=pages+1; return false end,
}
-- C_AuctionHouse post-hooks are recorded by name (the API mock calls them); a hook on
-- a frame method wraps it the way the client does: original first, then the hook.
function hooksecurefunc(target,name,fn)
    if target==C_AuctionHouse then hooks[name]=fn; return end
    local original=target[name]
    target[name]=function(...) original(...); fn(...) end
end
-- The client's nine-slice util: our panel borrows the inset layout for itself.
local nineSliceCalls={}
NineSliceUtil={GetLayout=function(name) return name=='InsetFrameTemplate' and {TopLeftCorner={atlas='UI-Frame-InnerTopLeft'}} or nil end,
    ApplyLayout=function(container,layout) nineSliceCalls[#nineSliceCalls+1]={container=container,layout=layout} end}
AuctionHouseFrameDisplayMode={Buy={'Browse'},Sell={'SellFrame'},Auctions={'AuctionsFrame'}}
SOUNDKIT={IG_CHARACTER_INFO_TAB=841}; tabSounds=0
function PlaySound(id) if id==841 then tabSounds=tabSounds+1 end end
AuctionHouseFrame=CreateFrame('Frame'); local frame=AuctionHouseFrame
frame.MoneyFrameInset=CreateFrame('Frame',nil,frame); frame.MoneyFrameInset:SetHeight(24)
frame.MoneyFrameBorder=CreateFrame('Frame',nil,frame); frame.MoneyFrameBorder:SetHeight(19)
-- The window's own tabs (PanelTabButtonTemplate via the display-mode tab template),
-- its selected tab and title, drawn the way the client draws them.
for _=1,3 do CreateFrame('Button',nil,frame,'PanelTabButtonTemplate') end
frame.tabsForDisplayMode={}
frame.TitleContainer={TitleText=frame:CreateFontString()}
local nativeTabFor={}
local nativeTitles={}
local function nativeSelect(index)
    frame.selectedTab=index
    for i=1,3 do
        local tab,on=frame.Tabs[i],i==index
        for _,key in ipairs({'Left','Middle','Right'}) do tab[key]:SetShown(not on); tab[key..'Active']:SetShown(on) end
        if on then tab:Disable() else tab:Enable() end
    end
end
nativeSelect(1); frame.TitleContainer.TitleText:SetText('Browse')
local setNumTabs=0
function PanelTemplates_SetNumTabs(f,count) setNumTabs=setNumTabs+1; f.numTabs=count end


nativeTabFor[AuctionHouseFrameDisplayMode.Buy],nativeTitles[AuctionHouseFrameDisplayMode.Buy]=1,'Browse'
nativeTabFor[AuctionHouseFrameDisplayMode.Sell],nativeTitles[AuctionHouseFrameDisplayMode.Sell]=2,'Sell'
nativeTabFor[AuctionHouseFrameDisplayMode.Auctions],nativeTitles[AuctionHouseFrameDisplayMode.Auctions]=3,'Auctions'
function frame:SetDisplayMode(mode)
    self.mode=mode
    for _,group in pairs(AuctionHouseFrameDisplayMode) do
        for _,child in ipairs(group) do
            local panel=self[child]
            if panel then
                if mode==group then panel:Show(); if panel.scripts.OnShow then panel.scripts.OnShow(panel) end
                else panel:Hide(); if panel.scripts.OnHide then panel.scripts.OnHide(panel) end end
            end
        end
    end
    -- As the client: modes with a tab select it and retitle the window; others leave both.
    if nativeTabFor[mode] then nativeSelect(nativeTabFor[mode]); self.TitleContainer.TitleText:SetText(nativeTitles[mode]) end
end
-- Restart registration against an API appearing after the test client loaded.
A.frame=nil; A.Start(); A.open=true
-- The native window is left exactly as the client built it: no addon entry in its
-- display modes or tab list (SetDisplayMode walks the former, tab updates the
-- latter, and either one taints the auction house and the windows after it).
assert(#frame.Tabs==3 and frame.numTabs==nil and setNumTabs==0 and next(frame.tabsForDisplayMode)==nil)
assert(AuctionHouseFrameDisplayMode.ForeverNet==nil and frame.ForeverNetPanel==nil)
for _,mode in pairs(AuctionHouseFrameDisplayMode) do for _,child in ipairs(mode) do assert(child~='ForeverNetPanel') end end
-- Our tab uses the game's own tab art, parented to our holder: the template's
-- parentArray fills holder.Tabs, never the window's list.
assert(A.tab and A.tab.template=='PanelTabButtonTemplate' and A.tab:GetText()=='FN' and A.TAB_LABEL=='FN')
assert(A.tab.parent==A.holder and A.holder.parent==frame and A.holder.Tabs[1]==A.tab and #A.holder.Tabs==1)
for _,native in ipairs(frame.Tabs) do assert(native~=A.tab) end
local tabPoint,tabAnchor,tabRelative,_,tabY=A.tab:GetPoint(1)
assert(tabPoint=='TOPLEFT' and tabAnchor==frame.Tabs[3] and tabRelative=='TOPRIGHT' and tabY==0,
    'our tab must sit in the native tab row, after the last native tab')
assert(A.tab:GetWidth()>=A.TAB_MIN_WIDTH and A.tab:GetWidth()>=A.tab:GetFontString():GetUnboundedStringWidth()+20)
assert(A.tab.Left:IsShown() and not A.tab.LeftActive:IsShown())
-- Native look in every addon style: no addon skin, flat buttons or theme scroll bar.
for _,style in ipairs({'modern','neon','classic'}) do
    F.Theme.SetStyle(style); A.Render()
    -- A plain frame (not InsetFrameTemplate, which takes its parent's level) with the
    -- inset art on itself, so it lies over the auction house content.
    assert(A.panel.template==nil and not F.Theme.skins[A.panel] and A.panel.backdrop==nil)
    assert(A.panel.Bg and A.panel.Bg.texture==A.INSET_BACKGROUND and A.panel.Bg:GetDrawLayer()=='BACKGROUND')
    assert(#nineSliceCalls==1 and nineSliceCalls[1].container==A.panel and nineSliceCalls[1].layout.TopLeftCorner)
    for _,b in ipairs({A.scanButton,A.stopButton,A.marketButton,A.closeButton}) do
        assert(b.template=='UIPanelButtonTemplate' and not F.Theme.buttons[b] and b.flatFill==nil)
    end
    assert(not F.Theme.buttons[A.tab] and A.tab.flatFill==nil and A.scroll.ScrollBar.neonTrack==nil)
    assert(F.Theme.fonts[A.title].native and F.Theme.fonts[A.description].native)
    -- Client face and size exactly as the templates give them (no addon minimum size).
    local face,size=A.title:GetFont(); assert(face=='Fonts\\FRIZQT__.TTF' and size==16, 'client title font kept')
    face,size=A.description:GetFont(); assert(face=='Fonts\\FRIZQT__.TTF' and size==12)
    face,size=A.progress:GetFont(); assert(face=='Fonts\\FRIZQT__.TTF' and size==10)
    -- The tab label keeps the client's own tab fonts, like the native tabs next to it.
    local tabLabel=A.tab:GetFontString(); assert(F.Theme.fonts[tabLabel]==nil)
    face,size=tabLabel:GetFont(); assert(face=='Fonts\\FRIZQT__.TTF' and size==10, 'tab text like the native tabs')
    -- Buttons use private copies of their state fonts: client face/size/colour, never GameFont* edits.
    for _,b in ipairs({A.scanButton,A.stopButton,A.marketButton,A.closeButton}) do
        for state,base in pairs({Normal=GameFontNormal,Highlight=GameFontHighlight,Disabled=GameFontDisable}) do
            local font=b['Get'..state..'FontObject'](b)
            assert(font~=base and font.baseFont==base and F.Theme.fonts[font].native and font:GetFont()=='Fonts\\FRIZQT__.TTF')
        end
    end
    assert(A.title.point[2]>=A.TITLE_INDENT, 'title clears the window portrait')
end
F.Theme.SetStyle('modern')
F.db.settings.locale='zhCN'; A.Render()
assert(A.title:GetFont()==F.Theme.fontFiles.zhCN, 'CJK text still gets a CJK font')
assert(select(2,A.title:GetFont())==16 and select(2,A.progress:GetFont())==10, 'CJK face at the client size')
assert(A.scanButton:GetNormalFontObject():GetFont()==F.Theme.fontFiles.zhCN and A.scanButton:GetHighlightFontObject():GetFont()==F.Theme.fontFiles.zhCN)
assert(GameFontNormal:GetFont()=='Fonts\\FRIZQT__.TTF', 'shared client fonts untouched')
F.db.settings.locale=nil; F.Theme.RefreshFonts(); A.Render()
assert(A.title:GetFont()=='Fonts\\FRIZQT__.TTF' and A.scanButton:GetNormalFontObject():GetFont()=='Fonts\\FRIZQT__.TTF')
A.Attach(); assert(#frame.Tabs==3)
-- Our tab switches the way a native tab does, without driving the window: our panel
-- shows, our tab is drawn selected (disabled, as the client's selected tab is), the
-- window's selected tab is drawn deselected and clickable, the title reads ForeverNet.
local buyTab,sellTab,title=frame.Tabs[1],frame.Tabs[2],frame.TitleContainer.TitleText
assert(buyTab.LeftActive:IsShown() and not buyTab:IsEnabled() and A.tab:IsEnabled())
A.tab.scripts.OnClick(); assert(A.panel:IsShown() and frame.mode==nil and tabSounds==1, 'native tab click sound')
assert(A.tab.LeftActive:IsShown() and A.tab.MiddleActive:IsShown() and not A.tab.Left:IsShown(), 'selected tab art')
assert(not A.tab:IsEnabled() and A.tab:GetDisabledFontObject()==GameFontHighlightSmall, 'selected like a native tab')
assert(buyTab.Left:IsShown() and not buyTab.LeftActive:IsShown() and buyTab:IsEnabled(), 'window tab drawn deselected, clickable')
local labelPoint=buyTab:GetFontString().points.CENTER; assert(labelPoint[2]==buyTab and labelPoint[5]==2, 'deselected text offset')
assert(title:GetText()=='ForeverNet')
assert(frame.selectedTab==1 and frame.numTabs==nil and setNumTabs==0 and frame.mode==nil, 'window state itself untouched')
A.tab.scripts.OnClick(); assert(A.panel:IsShown() and tabSounds==1) -- A selected tab does nothing.
-- Closing our panel draws the window's own selection and title back.
A.closeButton.scripts.OnClick(); assert(not A.panel:IsShown() and frame.mode==nil)
assert(A.tab.Left:IsShown() and not A.tab.LeftActive:IsShown() and A.tab:IsEnabled())
assert(buyTab.LeftActive:IsShown() and not buyTab:IsEnabled() and title:GetText()=='Browse')
-- A click on the window's tab switches back through the client's own code (the
-- tab's OnClick runs SetDisplayMode): the secure post-hook hides our panel.
A.tab.scripts.OnClick(); assert(A.panel:IsShown() and tabSounds==2)
frame:SetDisplayMode(AuctionHouseFrameDisplayMode.Buy)
assert(frame.mode==AuctionHouseFrameDisplayMode.Buy and not A.panel:IsShown())
assert(buyTab.LeftActive:IsShown() and not buyTab:IsEnabled() and title:GetText()=='Browse' and A.tab:IsEnabled())
-- Another window tab: the client selects and titles it; nothing of ours is drawn over that.
A.tab.scripts.OnClick(); frame:SetDisplayMode(AuctionHouseFrameDisplayMode.Sell)
assert(not A.panel:IsShown() and frame.selectedTab==2 and sellTab.LeftActive:IsShown() and not buyTab.LeftActive:IsShown())
assert(title:GetText()=='Sell')
-- A mode without a tab (an item's buy view) leaves tabs and title to us: drawn back.
A.tab.scripts.OnClick(); assert(not sellTab.LeftActive:IsShown() and title:GetText()=='ForeverNet')
frame:SetDisplayMode({'ItemBuyFrame'})
assert(not A.panel:IsShown() and sellTab.LeftActive:IsShown() and not sellTab:IsEnabled() and title:GetText()=='Sell')
frame:SetDisplayMode(AuctionHouseFrameDisplayMode.Buy)
A.tab.scripts.OnClick(); assert(A.panel:IsShown() and frame.mode==AuctionHouseFrameDisplayMode.Buy)
assert(A.panel:GetFrameLevel()>frame:GetFrameLevel()+10, 'panel must lie over the native content')
-- The panel reaches down to the money row, where the native content ends (2 px over
-- the money border, the top of the money inset): no strip of native list edges above the gold.
assert(A.panel.points.BOTTOMRIGHT[3]==27, 'panel bottom meets the money row')
-- Bottom bar right of the gold, level with the money inset: the window's own
-- background, taking the mouse (an item's native buyout/bid row reaches that band).
local foot=A.foot
assert(foot and foot.parent==A.panel and foot.mouseEnabled==true)
assert(foot.points.TOPRIGHT[2]==A.panel and foot.points.TOPRIGHT[3]=='BOTTOMRIGHT')
assert(foot.points.BOTTOMLEFT[2]==frame.MoneyFrameInset and foot.points.BOTTOMLEFT[3]=='BOTTOMRIGHT')
assert(foot.Bg.texture==A.FRAME_BACKGROUND and foot.Bg:GetDrawLayer()=='BACKGROUND')
assert(A.closeButton.parent==foot and A.progress.parent==foot)
A.closeButton.scripts.OnClick(); assert(not A.panel:IsShown())
A.tab.scripts.OnClick(); assert(A.panel:IsShown())
for _,style in ipairs({'classic','modern'}) do
    F.Theme.SetStyle(style); A.Render()
    assert(A.panel.points.BOTTOMRIGHT[3]==27 and frame.MoneyFrameInset:IsShown())
    frame.MoneyFrameInset:SetHeight(48); A.Render(); assert(A.panel.points.BOTTOMRIGHT[3]==51) -- Never over the gold.
    frame.MoneyFrameInset:SetHeight(24)
    frame.MoneyFrameBorder:SetHeight(40); A.Render(); assert(A.panel.points.BOTTOMRIGHT[3]==48)
    frame.MoneyFrameBorder:SetHeight(19); frame.MoneyFrameBorder:SetPoint('BOTTOMLEFT',frame,'BOTTOMLEFT',5,10)
    A.Render(); assert(A.panel.points.BOTTOMRIGHT[3]==31, 'follows where the client puts the money border')
    frame.MoneyFrameBorder:ClearAllPoints(); A.Render(); assert(A.panel.points.BOTTOMRIGHT[3]==27)
end
assert(A.Scan({'item:2318','item:2318'})); assert(#A.pending==1)
ready=false; A.Tick(1); assert(queries==0)
ready=true; A.Tick(1); assert(queries==1)
A.frame.scripts.OnEvent(A.frame,'COMMODITY_SEARCH_RESULTS_RECEIVED')
assert(M.Quote('item:2318',8).cost==9000 and M.Quote('item:2318',8).partial)
A.Tick(2); assert(pages==1 and A.active.sent and not A.active.more)
complete=true; A.frame.scripts.OnEvent(A.frame,'COMMODITY_SEARCH_RESULTS_ADDED',2318)
assert(not A.running and not M.Quote('item:2318',8).partial)
assert(A.Scan({'item:2318'})); A.Tick(2)
C_AuctionHouse.SendSearchQuery(A.Key(1)); assert(not A.running and A.status=='MARKET_INTERRUPTED')
assert(A.Scan({'item:2318'})); A.Tick(2)
frame:SetDisplayMode(AuctionHouseFrameDisplayMode.Buy); assert(not A.running)
assert(not A.Scan({'item:2318'}))
A.tab.scripts.OnClick()
assert(A.Scan({'item:900'})); A.Tick(1); assert(not A.running and A.skipped==1 and not M.data.snapshots['item:900'])
assert(A.Scan({'item:2318'})); A.Tick(1)
A.frame.scripts.OnEvent(A.frame,'AUCTION_HOUSE_CLOSED'); assert(not A.running and #A.pending==0 and not A.panel:IsShown())
A.open=true; A.tab.scripts.OnClick(); assert(A.Scan({'item:2318'}))
for i=1,150 do A.Tick(1) end
assert(not A.running and A.skipped==1) -- Bounded retries, no infinite loading.
-- Bid-only / own lots / different item variants never become buyout prices.
C_AuctionHouse.GetItemKeyInfo=function(key) return {itemID=key.itemID,isCommodity=false,isEquipment=false,isPet=false} end
local key=A.Key(200)
local lots={{itemKey=key,quantity=2,buyoutAmount=600,containsOwnerItem=false,containsAccountItem=false},
    {itemKey=key,quantity=9,buyoutAmount=1,containsOwnerItem=true},
    {itemKey=key,quantity=1,buyoutAmount=nil,containsOwnerItem=false},
    {itemKey={itemID=200,itemLevel=30,itemSuffix=0,battlePetSpeciesID=0},quantity=1,buyoutAmount=1}}
C_AuctionHouse.GetNumItemSearchResults=function() return #lots end
C_AuctionHouse.HasFullItemSearchResults=function() return true end
C_AuctionHouse.GetItemSearchResultInfo=function(_,i) return lots[i] end
A.Read(200,false,key)
local quote=M.Quote('item:200',1); assert(quote.cost==600 and quote.bought==2 and quote.partial)
offers[1].unitPrice='secret'; A.Read(2318,true,A.Key(2318))
assert(M.data.snapshots['item:2318'].complete==false)
-- A tab added by another addon stays where it is; our button goes after it and the
-- tab list is not touched. Hidden native tabs are skipped when placing it.
local otherFrame=CreateFrame('Frame'); otherFrame.Tabs={CreateFrame('Button'),CreateFrame('Button'),CreateFrame('Button')}
otherFrame.tabsForDisplayMode={}; otherFrame.SetDisplayMode=function(self,mode) self.mode=mode end
local thirdParty=CreateFrame('Button',nil,otherFrame,'AuctionHouseFrameDisplayModeTabTemplate')
thirdParty.displayMode={'ThirdPartyPanel'}; otherFrame.tabsForDisplayMode[thirdParty.displayMode]=4
AuctionHouseFrame=otherFrame; A.panel=nil; A.Attach()
assert(#otherFrame.Tabs==4 and otherFrame.Tabs[4]==thirdParty and otherFrame.tabsForDisplayMode[thirdParty.displayMode]==4)
local _,anchor=A.tab:GetPoint(1); assert(anchor==thirdParty)
thirdParty:Hide(); A.PositionTab(); _,anchor=A.tab:GetPoint(1); assert(anchor==otherFrame.Tabs[3])
thirdParty:Show(); A.frame.scripts.OnEvent(A.frame,'AUCTION_HOUSE_SHOW')
_,anchor=A.tab:GetPoint(1); assert(anchor==thirdParty and A.open and not A.panel:IsShown())
-- A tab another addon adds later (ForeverTrading waits 0.4 s after the window opens)
-- is picked up while the window is open: ours moves after it instead of covering it.
local lateTab=CreateFrame('Button',nil,otherFrame,'AuctionHouseFrameDisplayModeTabTemplate')
A.holder.scripts.OnUpdate(A.holder,0.1); _,anchor=A.tab:GetPoint(1); assert(anchor==thirdParty) -- Throttled.
A.holder.scripts.OnUpdate(A.holder,0.2); _,anchor=A.tab:GetPoint(1); assert(anchor==lateTab)
local placed=A.tab.point; A.holder.scripts.OnUpdate(A.holder,1); assert(A.tab.point==placed) -- No needless re-anchoring.
lateTab:Hide(); A.holder.scripts.OnUpdate(A.holder,1); _,anchor=A.tab:GetPoint(1); assert(anchor==thirdParty)
lateTab:Show(); A.holder.scripts.OnUpdate(A.holder,1); _,anchor=A.tab:GetPoint(1); assert(anchor==lateTab)
assert(#otherFrame.Tabs==5 and otherFrame.Tabs[5]==lateTab)
for _,native in ipairs(otherFrame.Tabs) do assert(native~=A.tab) end
A.Attach(); assert(#otherFrame.Tabs==5 and A.holder.Tabs[1]==A.tab)
-- A client without the money inset: the bar starts where that inset would end.
A.Render(); assert(A.foot.points.BOTTOMLEFT[2]==otherFrame and A.foot.points.BOTTOMLEFT[4]==A.MONEY_INSET_RIGHT)
-- Tabs other addons keep in lists of their own, as ours is: ForeverTrading's tab in its
-- holder, LibAHTab's (TradeSkillMaster, Auctionator) in its root frame. They anchor after
-- the last native tab; ours goes after them, not on top of them (FN over FT, 2026-12-21).
local function placement() A.holder.scripts.OnUpdate(A.holder,1); local _,to=A.tab:GetPoint(1); return to end
assert(placement()==lateTab)
local ftHolder=CreateFrame('Frame',nil,otherFrame)
local ftTab=CreateFrame('Button','ForeverTradingAHTab',ftHolder,'PanelTabButtonTemplate')
ftTab:SetText('FT'); ftTab:SetWidth(70); ftTab:SetPoint('TOPLEFT',lateTab,'TOPRIGHT',3,0)
assert(ftHolder.Tabs[1]==ftTab and #otherFrame.Tabs==5)
assert(placement()==ftTab, 'after the private ForeverTrading tab, not on top of it')
local tabPointAfterFT=A.tab.points.TOPLEFT; assert(tabPointAfterFT[3]=='TOPRIGHT' and tabPointAfterFT[4]==3)
ftTab:Hide(); assert(placement()==lateTab, 'a hidden addon tab is skipped')
local root=CreateFrame('Frame',nil,otherFrame); root:SetSize(10,10); root:SetPoint('TOPLEFT',lateTab,'TOPRIGHT')
local tsmTab=CreateFrame('Button','LibAHFrame-1.0-TSM',root,'AuctionHouseFrameDisplayModeTabTemplate')
tsmTab:SetPoint('TOPLEFT',root,'TOPLEFT',3,0); tsmTab:SetWidth(80)
local auctionatorTab=CreateFrame('Button','LibAHFrame-1.0-Auctionator',root,'AuctionHouseFrameDisplayModeTabTemplate')
auctionatorTab:SetPoint('TOPLEFT',tsmTab,'TOPRIGHT',3,0); auctionatorTab:SetWidth(90)
assert(placement()==auctionatorTab, 'after the last LibAHTab tab')
-- Two rows from the same native tab: after the one reaching furthest right.
ftTab:Show(); ftTab:SetWidth(200); assert(placement()==ftTab)
ftTab:SetWidth(70); assert(placement()==auctionatorTab)
-- Never anchored to a tab placed after ours (a loop), to a tab outside the row, to a
-- plain button, or to a tab inside a big frame (only small holders are looked into).
local after=CreateFrame('Button',nil,CreateFrame('Frame',nil,otherFrame),'PanelTabButtonTemplate')
after:SetPoint('TOPLEFT',A.tab,'TOPRIGHT',3,0); after:SetWidth(500)
local corner=CreateFrame('Button',nil,CreateFrame('Frame',nil,otherFrame),'PanelTabButtonTemplate')
corner:SetPoint('TOPRIGHT',otherFrame,'BOTTOMRIGHT',-4,2); corner:SetWidth(900)
local plain=CreateFrame('Button',nil,otherFrame,'UIPanelButtonTemplate'); plain:SetPoint('TOPLEFT',auctionatorTab,'TOPRIGHT',3,0); plain:SetWidth(999)
local big=CreateFrame('Frame',nil,otherFrame); for _=1,A.HOLDER_CHILDREN do CreateFrame('Frame',nil,big) end
local buried=CreateFrame('Button',nil,big,'PanelTabButtonTemplate'); buried:SetPoint('TOPLEFT',auctionatorTab,'TOPRIGHT',3,0); buried:SetWidth(999)
assert(placement()==auctionatorTab and A.tab.points.TOPLEFT[2]==auctionatorTab)
-- Read only: their lists and anchors are as they made them.
assert(#otherFrame.Tabs==5 and #ftHolder.Tabs==1 and #root.Tabs==2 and ftTab.points.TOPLEFT[2]==lateTab and auctionatorTab.points.TOPLEFT[2]==tsmTab)
-- The short label's whole name is in our tooltip.
A.tab.scripts.OnEnter(A.tab)
assert(F.Theme.tooltipOwner==A.tab and F.Theme.tooltip:IsShown())
local named=false
for _,tipLine in ipairs(F.Theme.tooltip.tooltipLines) do if tipLine:GetText()=='ForeverNet' then named=true end end
assert(named, 'tooltip names ForeverNet')
A.tab.scripts.OnLeave(A.tab); assert(not F.Theme.tooltip:IsShown() and F.Theme.tooltipOwner==nil)
-- Long translated controls/progress must not overlap or use hard-coded widths.
for _,locale in ipairs(F.LocaleOrder) do
    F.db.settings.locale=locale
    for _,width in ipairs({600,800}) do
        A.panel:SetWidth(width); A.status=nil; A.total=nil; A.Render()
        local y=-A.scanButton.point[3]
        assert(y>=12+A.description:GetStringHeight())
        assert(A.progress:GetText()=='' and A.results:GetWidth()==width-48)
        local maxHeight=0
        for _,b in ipairs({A.scanButton,A.stopButton,A.marketButton}) do
            assert(b:GetHeight()>=b.measure:GetStringHeight()+8)
            assert(b.point[2]+b:GetWidth()<=width-14)
            maxHeight=math.max(maxHeight,b:GetHeight())
        end
        assert(-A.scroll.points.TOPLEFT[3]>=y+maxHeight+10)
        -- The close button sits at the right of the bottom bar, its label on one line.
        local close=A.closeButton
        assert(close.points.RIGHT[2]==A.foot and close:GetHeight()==22)
        assert(close:GetWidth()>=math.max(A.CLOSE_MIN_WIDTH,close.measure:GetUnboundedStringWidth()+40))
        -- Progress runs on one line between the bar's left edge and the close button.
        A.status='MARKET_INTERRUPTED'; A.total=12; A.finished=3; A.skipped=1; A.Render()
        assert(A.progress.points.LEFT[2]==A.foot and A.progress.points.RIGHT[2]==close)
        assert(A.progress:GetText():find(F.L('MARKET_INTERRUPTED'),1,true) and A.progress:GetText():find('3/12',1,true))
    end
end
A.status,A.total,A.finished,A.skipped=nil,nil,nil,nil

-- An empty-deficit targeted scan includes the independent market watch list
-- and old recipe bookmarks once each, without starting a real scan here.
local savedScan,savedBuild=A.Scan,F.Queue.Build
F.Queue.Build=function() return {missing={}} end
F.db.favorites.market={['item:700']=true,['item:701']=true}
F.db.favorites.recipes={['item:700']=true,['item:702']=true}
local scanned
A.Scan=function(items) scanned=items; return true end
A.scanButton.scripts.OnClick()
assert(#scanned==3 and scanned[1]=='item:700' and scanned[2]=='item:701' and scanned[3]=='item:702')
A.Scan,F.Queue.Build=savedScan,savedBuild

-- Our auction results keep each item independently hoverable at narrow widths.
local tooltip=F.Theme
mockItemTooltips={[2318]={{'Leather'},{'Native item description'}}}
F.Queue.Build=function() return {missing={['item:2318']=3}} end
A.panel:Show()
for _,style in ipairs({'modern','classic'}) do
    tooltip.SetStyle(style)
    for _,locale in ipairs(F.LocaleOrder) do
        F.db.settings.locale=locale; A.panel:SetWidth(380); A.Render()
        local row=A.resultRows[1]
        assert(row:IsVisible() and row:GetHeight()>=row.text:GetStringHeight())
        assert(row.text:GetWidth()+38<=row:GetWidth() and not A.results:IsShown())
        row.scripts.OnEnter(row); assert(tooltip.itemHover.id==2318 and tooltip.tooltip:NumLines()>=4)
        local native=false
        for _,line in ipairs(tooltip.tooltip.tooltipLines) do if line:GetText()=='Native item description' then native=true end end
        assert(native)
    end
end
F.Queue.Build=function() return {missing={}} end
A.Render(); assert(not A.resultRows[1]:IsShown() and A.results:IsShown() and not tooltip.itemHover)
F.Queue.Build=savedBuild

-- The market page's scan action opens our own panel and leaves the native window
-- alone: no display-mode call (1.3.1 left one behind with a nil mode, which hid the
-- panel, so the scan always stopped, and drove the native window from addon code).
local U=F.UI
U.Ensure(); U.qty:SetText('2')
local savedRows,captured=U.ShowSourceRows,nil
U.ShowSourceRows=function(rows) captured=rows; return 0 end
U.selectedEntry={item='item:2318',title='Leather'}; U.RenderMarket()
U.ShowSourceRows=savedRows; U.selectedEntry=nil
local scanAction
for _,row in ipairs(captured or {}) do
    for _,action in ipairs(row.actions or {}) do if action.text==F.L('MARKET_SCAN') then scanAction=action end end
end
assert(scanAction and scanAction.enabled==true, 'market scan action must be offered while the auction house is open')
local nativeMode,displayCalls=AuctionHouseFrame.mode,0
local nativeSetDisplayMode=AuctionHouseFrame.SetDisplayMode
AuctionHouseFrame.SetDisplayMode=function(...) displayCalls=displayCalls+1; return nativeSetDisplayMode(...) end
local scannedWithPanel
A.Scan=function(items) scannedWithPanel=A.panel:IsShown() and items[1]; return true end
A.panel:Hide(); scanAction.run()
assert(scannedWithPanel=='item:2318' and A.panel:IsShown())
assert(displayCalls==0 and AuctionHouseFrame.mode==nativeMode and AuctionHouseFrameDisplayMode.ForeverNet==nil)
A.Scan,AuctionHouseFrame.SetDisplayMode=savedScan,nativeSetDisplayMode
