local F,A=ForeverNet,ForeverNet.Auction
local ready=true
C_AuctionHouse={IsThrottledMessageSystemReady=function() return ready end}
local frame=CreateFrame('Frame'); AuctionHouseFrame=frame
-- Anything that drives the native window from addon code taints it. Count every
-- such call: the lookup must never make one.
local driven=0
local categories={selected='armor',SetSelectedCategory=function(self,category) driven=driven+1; self.selected=category end}
function frame:GetCategoriesList() driven=driven+1; return categories end
AuctionHouseFrameDisplayMode={Buy={'Browse'}}
function frame:SetDisplayMode(mode) driven=driven+1; self.mode=mode end
frame.SearchBar=CreateFrame('Frame',nil,frame)
frame.SearchBar.SetSearchText=function() driven=driven+1 end
frame.SearchBar.StartSearch=function() driven=driven+1 end
frame.SearchBar.SearchBox=CreateFrame('EditBox',nil,frame.SearchBar)
local box=frame.SearchBar.SearchBox
C_Item={GetItemInfo=function(id) if id==2318 then return 'Thin Leather' end end}
local ok,why=A.Search('item:2318'); assert(not ok and why==F.L('TRACK_AH_CLOSED')) -- Auction closed.
A.open=true; frame:Hide(); assert(not A.Search('item:2318') and box:GetText()=='')
frame:Show()
A.running=true; A.pending={'item:1'}
assert(not A.Search('demo:ore') and A.running)
ok,why=A.Search('item:999'); assert(not ok and why==F.L('TRACK_LOADING') and A.running and box:GetText()=='') -- Loading names never search an ID or fallback label.
-- On another native tab the search bar is hidden: ask the player, switch nothing.
frame.SearchBar:Hide()
ok,why=A.Search('item:2318'); assert(not ok and why==F.L('TRACK_OPEN_BUY_TAB') and box:GetText()=='')
assert(not A.running and #A.pending==0) -- Our own scanner yields to the player's lookup.
frame.SearchBar:Show()
ok,why=A.Search('item:2318')
assert(ok and why==F.L('TRACK_SEARCH_READY') and box:GetText()=='Thin Leather' and box.focused)
assert(driven==0 and frame.mode==nil and categories.selected=='armor', 'the native auction window was driven')
-- Our panel steps aside so the native results are visible.
A.Attach(); A.SetPanelShown(true); assert(A.panel:IsShown())
assert(A.Search('item:2318') and not A.panel:IsShown() and driven==0)
-- Without the native search box there is nothing safe to fill in.
frame.SearchBar.SearchBox=nil; ok,why=A.Search('item:2318'); assert(not ok and why==F.L('MARKET_API_UNAVAILABLE'))
for _,locale in ipairs(F.LocaleOrder) do
    F.db.settings.locale=locale
    for _,key in ipairs({'TRACK_SEARCH_READY','TRACK_OPEN_BUY_TAB'}) do assert(F.L(key)~=key and F.L(key)~='') end
end
F.db.settings.locale=nil
