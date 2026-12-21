-- Profession links in chat that the game cannot open (WoW Forever layers): the game's
-- own window first, then the network profile, then a direct addon-whisper request.
local F,T,N,U=ForeverNet,ForeverNet.TradeLinks,ForeverNet.Net,ForeverNet.UI
assert(T.frame and EventRegistry.callbacks['ChatFrame.OnHyperlinkClick'][1].owner==T, 'click read from the chat frame event')
F.db.settings.sharing=true; F.db.settings.autoSync=false
N.queue={}; N.available=true; N.buffers={}
local myGUID,bobGUID,carlGUID='Player-93-0000000A','Player-93-0000000B','Player-93-0000000C'
function UnitGUID(unit) return unit=='player' and myGUID or nil end
local modified=false
function IsModifiedClick() return modified end
local professions={[165]={professionID=165,parentProfessionID=0},[171]={professionID=171,parentProfessionID=0},
    [2830]={professionID=2830,parentProfessionID=165}}
C_TradeSkillUI=C_TradeSkillUI or {}
C_TradeSkillUI.GetProfessionInfoBySkillLineID=function(id) return professions[id] or {professionID=0} end
local linkedNow=false
C_TradeSkillUI.IsTradeSkillLinked=function() return linkedNow end
local guidNames={[bobGUID]={'Bob','Realm'}}
function GetPlayerInfoByGUID(guid) local n=guidNames[guid]; if n then return 'Warrior','WARRIOR','Human','Human',2,n[1],n[2] end end
local function linkOf(guid,skill) return 'trade:'..guid..':2108:'..(skill or 165) end
local function line(guid,skill) return '|cffffd000|H'..linkOf(guid,skill)..'|h[Leatherworking]|h|r' end
local function click(link,button) EventRegistry:TriggerEvent('ChatFrame.OnHyperlinkClick',{},link,'[Leatherworking]',button or 'LeftButton') end
-- CHAT_MSG_* payload: text, sender, then arg3..arg11, and the sender GUID as arg12.
local function chat(event,text,sender,guid) T.frame.scripts.OnEvent(T.frame,event,text,sender,'','','','',0,0,'',0,1,guid) end
local function said(key,...)
    local text=string.format(F.L(key),...)
    for i=#chatMessages,math.max(1,#chatMessages-2),-1 do
        if chatMessages[i]:find(text,1,true) then return true end
    end
    return false
end
-- Answers can span several queued parts; count the first part of each.
local function answers(target)
    local n=0
    for _,m in ipairs(N.queue) do
        if m.kind=='TRADE' and m.channel=='WHISPER' and (not target or m.target==target) and m.text:match('^1|[^|]+|1|') then n=n+1 end
    end
    return n
end
local function decode(msg)
    return F.Codec.Decode(table.concat(msg.transfer.parts))
end

-- Parsing by field shape; base and expansion skill lines both become profile keys.
local parsed=T.Parse(linkOf(bobGUID,2830))
assert(parsed and parsed.guid==bobGUID and #parsed.numbers==2 and parsed.numbers[2]==2830)
assert(T.Parse(line(bobGUID)).guid==bobGUID)
assert(not T.Parse('item:2318') and not T.Parse('trade:2108:165') and not T.Parse('trade:'..bobGUID) and not T.Parse(nil))
local keys=T.SkillKeys(parsed); assert(#keys==2 and keys[1]=='skill:165' and keys[2]=='skill:2830')
local api=C_TradeSkillUI.GetProfessionInfoBySkillLineID; C_TradeSkillUI.GetProfessionInfoBySkillLineID=nil
keys=T.SkillKeys(T.Parse(linkOf(bobGUID))); assert(keys[1]=='skill:165' and keys[2]=='skill:2108')
C_TradeSkillUI.GetProfessionInfoBySkillLineID=api

-- A network profile announcing its GUID.
local function bobProfile(extra)
    local p={rev=3,seen=clock,professions={['skill:165']=200,['skill:171']=50},recipes={
        ['spell:1']={name='Jerkin',output='item:2300',quantity=1,profession='skill:165',blueprint=false,reagents={['item:2318']=4},stations={}},
        ['spell:2']={name='Potion',output='item:118',quantity=1,profession='skill:171',blueprint=false,reagents={},stations={}}},camps={}}
    for k,v in pairs(extra or {}) do p[k]=v end
    return p
end
F.db.profiles['Bob-Realm']=bobProfile({guid=bobGUID})

-- 1. The game opens the linked profession itself (same layer): ForeverNet stays out.
local before=#chatMessages
click(linkOf(bobGUID)); assert(T.pending and T.awake and T.frame.scripts.OnUpdate)
linkedNow=true; T.frame.scripts.OnEvent(T.frame,'TRADE_SKILL_SHOW')
assert(not T.pending and T.stats.native==1)
T.Tick(5); assert(#chatMessages==before and not T.awake and T.frame.scripts.OnUpdate==nil)
linkedNow=false
-- The player's own (unlinked) profession window is not the game's answer.
click(linkOf(bobGUID)); T.frame.scripts.OnEvent(T.frame,'TRADE_SKILL_SHOW'); assert(T.pending)

-- 2. It does not: after a moment the network profile opens with that profession.
T.Tick(1); assert(T.pending)
T.Tick(.6); assert(not T.pending and said('TRADE_LINK_SHOWN','Bob-Realm'))
assert(U.page=='network' and U.selectionKey=='Bob-Realm' and U.frame:IsShown())
assert(U.profileCollapsed['Bob-Realm']['skill:165']==false and U.profileCollapsed['Bob-Realm']['skill:171']==true)
assert(T.stats.shown==1 and not T.awake)
-- An expansion skill line of the same profession finds the base-profession recipes.
click(linkOf(bobGUID,2830)); T.Tick(2); assert(said('TRADE_LINK_SHOWN','Bob-Realm') and T.stats.shown==2)
-- Older profiles without a GUID are found through the name of the GUID.
F.db.profiles['Bob-Realm']=bobProfile(); click(linkOf(bobGUID)); T.Tick(2); assert(T.stats.shown==3)
-- A profile without that profession does not count.
click(linkOf(bobGUID,333)); T.Tick(2); assert(T.stats.shown==3 and said('TRADE_LINK_NO_TARGET'))

-- 3. Ignored: own links, other buttons, modified clicks, other link types, secret values.
T.pending=nil
click(linkOf(myGUID)); assert(not T.pending)
click(linkOf(bobGUID),'RightButton'); assert(not T.pending)
modified=true; click(linkOf(bobGUID)); assert(not T.pending); modified=false
click('item:2318'); assert(not T.pending)
local secretLink=linkOf(bobGUID)..':9'
issecretvalue=function(v) return v==secretLink end
click(secretLink); assert(not T.pending)
chat('CHAT_MSG_CHANNEL',secretLink,'BobSmith-Realm',bobGUID); assert(not T.senders[bobGUID])
issecretvalue=nil

-- 4. No profile: the player is told why and how ForeverNet can help.
F.db.profiles['Bob-Realm']=nil
F.db.settings.sharing=false
click(linkOf(bobGUID)); T.Tick(2); assert(said('TRADE_LINK_SHARE_OFF','Bob-Realm'))
F.db.settings.sharing=true
click(linkOf(bobGUID)); T.Tick(2); assert(said('TRADE_LINK_NO_TARGET'))
-- The chat line that carried the link names the whisper target (its sender GUID
-- must be the link's); a repost by someone else does not.
chat('CHAT_MSG_CHANNEL','WTS '..line(bobGUID),'BobSmith-Realm',bobGUID)
assert(T.senders[bobGUID].name=='BobSmith-Realm')
chat('CHAT_MSG_CHANNEL','look '..line(bobGUID),'Carl-Realm',carlGUID)
assert(T.senders[bobGUID].name=='BobSmith-Realm' and not T.senders[carlGUID])
-- Addon messages blocked by the client: no request now.
Enum=Enum or {}; Enum.AddOnRestrictionType={Chat=1}
C_RestrictedActions={IsAddOnRestrictionActive=function() return true end}
click(linkOf(bobGUID)); T.Tick(2); assert(said('TRADE_LINK_RESTRICTED','BobSmith-Realm') and #N.queue==0)
C_RestrictedActions=nil

-- 5. A direct request: one whisper to the poster, asking for that profession only.
click(linkOf(bobGUID)); T.Tick(2)
assert(said('TRADE_LINK_ASKING','BobSmith-Realm') and T.stats.asked==1)
local ask=N.queue[1]
assert(#N.queue==1 and ask.channel=='WHISPER' and ask.target=='BobSmith-Realm' and ask.kind=='TRADE_ASK' and ask.urgent)
local request=decode(ask); assert(request.kind=='TRADE_ASK' and request.data.skills['skill:165']==true and request.data.version==F.version)
local sent={}
C_ChatInfo.SendAddonMessage=function(prefix,text,channel,target) sent[#sent+1]={prefix,text,channel,target}; return 0 end
N.elapsed=1; N.Tick(1); assert(#sent==1 and sent[1][3]=='WHISPER' and sent[1][4]=='BobSmith-Realm' and #N.queue==0)
-- Clicking again while the answer is on its way sends no second request.
click(linkOf(bobGUID)); T.Tick(2); assert(#N.queue==0 and T.stats.asked==1)
assert(N.ChannelAvailable('WHISPER'))
-- No answer: given up after ASK_WAIT with an explanation.
T.Tick(7); assert(next(T.asks))
T.Tick(1.1); assert(not next(T.asks) and said('TRADE_LINK_NO_ANSWER','BobSmith-Realm') and T.stats.unanswered==1)
-- Parts of a long answer keep the request alive; a stalled one is given up.
click(linkOf(bobGUID)); T.Tick(2); N.queue={}
T.Tick(9); N.buffers['BobSmith-Realm:WHISPER:1.1']={total=9,chunks={},count=1,created=clock}
T.Tick(2); assert(next(T.asks))
N.buffers['BobSmith-Realm:WHISPER:1.1'].count=2; T.Tick(15); assert(next(T.asks))
T.Tick(T.ASK_STALL); assert(not next(T.asks)); N.buffers={}

-- 6. The answer: only for a pending request, only the asked profession.
local function answer(skill,recipes,extra)
    local data={skill=skill,rank=210,rev=7,characterName='BobSmith-Realm',guid=bobGUID,addonVersion=F.version,recipes=recipes}
    for k,v in pairs(extra or {}) do data[k]=v end
    return data
end
local jerkin={['spell:1']={name='Jerkin',output='item:2300',quantity=1,profession='skill:165',blueprint=false,reagents={['item:2318']=4},stations={}}}
T.Receive('TRADE',answer('skill:165',jerkin),'BobSmith-Realm','BobSmith-Realm')
assert(not F.db.profiles['BobSmith-Realm'], 'unsolicited answer ignored')
click(linkOf(bobGUID)); T.Tick(2); N.queue={}
T.Receive('TRADE',answer('skill:171',{}),'BobSmith-Realm','BobSmith-Realm'); assert(not F.db.profiles['BobSmith-Realm'] and next(T.asks))
local mixed=F.Copy(jerkin); mixed['spell:9']={name='Other',output='item:9',quantity=1,profession='skill:171',blueprint=false,reagents={},stations={}}
T.Receive('TRADE',answer('skill:165',mixed),'BobSmith-Realm','BobSmith-Realm'); assert(not F.db.profiles['BobSmith-Realm'] and next(T.asks))
T.Receive('TRADE',answer('skill:165',jerkin),'BobSmith-Realm','BobSmith-Realm')
local stored=F.db.profiles['BobSmith-Realm']
assert(stored and stored.linked and stored.guid==bobGUID and stored.professions['skill:165']==210 and stored.recipes['spell:1'])
assert(not next(T.asks) and T.stats.received==1 and said('TRADE_LINK_RECEIVED','BobSmith-Realm'))
assert(U.page=='network' and U.selectionKey=='BobSmith-Realm' and U.profileCollapsed['BobSmith-Realm']['skill:165']==false)
-- Marked in the network list; found by its GUID on the next click without a request.
U.Navigate('network')
local entry; for _,e in ipairs(U.entries) do if e.owner=='BobSmith-Realm' then entry=e end end
assert(entry and entry.subtitle:find(F.L('PROFILE_FROM_LINK'),1,true))
click(linkOf(bobGUID)); T.Tick(2); assert(said('TRADE_LINK_SHOWN','BobSmith-Realm') and #N.queue==0)
-- A second profession merges into the same profile.
local potion={['spell:2']={name='Potion',output='item:118',quantity=1,profession='skill:171',blueprint=false,reagents={},stations={}}}
assert(T.Store('BobSmith-Realm','skill:171',{rev=7,seen=clock,professions={['skill:171']=80},recipes=potion,camps={}},answer('skill:171',potion)))
stored=F.db.profiles['BobSmith-Realm']; assert(stored.recipes['spell:1'] and stored.recipes['spell:2'] and stored.professions['skill:165']==210)
-- A real network profile of the same player later replaces it as usual; a linked one
-- expires like any peer profile.
clock=clock+F.PEER_TTL+1; assert(not F.Profiles()['BobSmith-Realm'])

-- 7. Answering: a profession we linked within the hour, or our guild/group; only that
-- profession; one answer per requester and profession per minute; six per five minutes.
F.localProfile.professions={['skill:165']=150,['skill:171']=40}
F.localProfile.recipes={
    ['spell:11']={name='Belt',output='item:4243',quantity=1,profession='skill:165',blueprint=false,reagents={['item:2318']=6},stations={}},
    ['spell:12']={name='Boots',output='item:2307',quantity=1,profession='skill:165',blueprint=false,reagents={['item:2318']=7},stations={}},
    ['spell:13']={name='Elixir',output='item:2454',quantity=1,profession='skill:171',blueprint=false,reagents={},stations={}}}
N.queue={}
local function askFor(skill,requester) T.Receive('TRADE_ASK',{skills={[skill]=true}},requester,requester) end
askFor('skill:165','Zed-Realm'); assert(#N.queue==0, 'not linked and not a member')
chat('CHAT_MSG_GUILD','my '..line(myGUID),'Me-Realm',myGUID); assert(T.RecentlyLinked('skill:165') and not T.RecentlyLinked('skill:171'))
askFor('skill:171','Zed-Realm'); assert(#N.queue==0, 'only the linked profession')
askFor('skill:165','Zed-Realm')
assert(answers('Zed-Realm')==1 and answers()==1 and N.queue[1].urgent)
local reply=decode(N.queue[1]).data
assert(reply.skill=='skill:165' and reply.rank==150 and reply.guid==myGUID and reply.characterName==F.me)
assert(reply.recipes['spell:11'] and reply.recipes['spell:12'] and not reply.recipes['spell:13'])
askFor('skill:165','Zed-Realm'); assert(answers()==1, 'cooldown per requester and profession')
for i=1,5 do askFor('skill:165','Req'..i..'-Realm') end
assert(answers()==6 and T.stats.answered==6)
askFor('skill:165','Req6-Realm'); assert(answers()==6, 'answer budget')
clock=clock+T.ANSWER_WINDOW; N.queue={}
askFor('skill:165','Req6-Realm'); assert(answers()==1)
askFor('skill:999','Req7-Realm'); askFor('skill:165','Req8-Realm'); assert(answers()==2 and answers('Req8-Realm')==1)
local many={}; for i=1,T.MAX_SKILLS do many['skill:'..(500+i)]=true end; many['skill:165']=true
N.queue={}; T.Receive('TRADE_ASK',{skills=many},'Req9-Realm','Req9-Realm'); assert(answers()==0, 'too many professions asked')
many['skill:508']=nil; T.Receive('TRADE_ASK',{skills=many},'Req9-Realm','Req9-Realm'); assert(answers()==1)
clock=clock+T.LINK_TTL+1; N.queue={}
askFor('skill:165','Late-Realm'); assert(answers()==0, 'link older than an hour')
-- Members are answered without a link: a fresh network peer, the guild roster.
F.db.profiles['Peer-Realm']=bobProfile(); askFor('skill:171','Peer-Realm'); assert(answers('Peer-Realm')==1)
local inGuild=IsInGuild
function IsInGuild() return true end
function GetNumGuildMembers() return 1 end
function GetGuildRosterInfo(i) return i==1 and 'Guildie-Realm' or nil end
askFor('skill:171','Guildie-Realm'); assert(answers('Guildie-Realm')==1)
IsInGuild,GetNumGuildMembers,GetGuildRosterInfo=inGuild,nil,nil
F.db.settings.sharing=false; askFor('skill:165','Peer-Realm'); assert(answers()==2)
F.db.settings.sharing=true

-- 8. Transport: whispers carry only these two kinds; other traffic stays on the
-- guild/group channel. Published profiles announce the GUID.
assert(not N.Whisper('PROFILE',{},'Zed-Realm') and not N.Whisper('TRADE_ASK',{},'Zed Realm') and not N.Whisper('TRADE_ASK',{},''))
local serial=0
local function deliver(kind,data,channel,sender)
    local payload=F.Codec.Encode({kind=kind,data=data}); local total=math.ceil(#payload/200)
    serial=serial+1
    for i=1,total do N.Receive(N.prefix,'1|77.'..serial..'|'..i..'|'..total..'|'..payload:sub((i-1)*200+1,i*200),channel,sender) end
end
F.db.profiles['Mallory-Realm']=nil
deliver('PROFILE',bobProfile(),'WHISPER','Mallory-Realm'); assert(not F.db.profiles['Mallory-Realm'])
N.queue={}; T.answeredAt={}; T.answers={}
chat('CHAT_MSG_GUILD','my '..line(myGUID),'Me-Realm',myGUID)
deliver('TRADE_ASK',{skills={['skill:165']=true}},'WHISPER','Whisperer-Realm')
assert(answers()==1 and answers('Whisperer-Realm')==1)
N.queue={}; assert(N.Publish('GUILD'))
local published=decode(N.queue[1]); assert(published.kind=='PROFILE' and published.data.guid==myGUID)
N.queue={}
-- Diagnostics report the counters.
assert(T.Diagnostics():find('clicks = ',1,true))
