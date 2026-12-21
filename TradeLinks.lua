local _,F=...
-- Profession links in chat (|Htrade:...|h).
-- WoW Forever's server opens a linked profession only when both players are on the
-- same layer; otherwise a click does nothing (Blizzard forum "Profession Linking",
-- WoW Forever Bug Report, open since 2026-11). The click only asks the server
-- (SetItemRef -> ItemRefTooltip -> C_TooltipInfo.GetHyperlink) and the window opens on
-- its TRADE_SKILL_SHOW answer, so there is nothing to repair on the client.
-- When the game's window does not open, ForeverNet shows the linked profession from
-- its own network: a profile it already has, or one asked from the linker by an addon
-- whisper. The linker answers only for a profession it linked in chat within the last
-- hour (or to its guild and group) and sends only that profession.
-- Nothing here touches Blizzard frames: the click comes from the chat frame's own
-- EventRegistry event (callbacks run through securecallfunction); everything else is
-- our own frame, game events and addon messages.
F.TradeLinks={asks={},linked={},senders={},answers={},answeredAt={},
    stats={clicks=0,native=0,shown=0,asked=0,answered=0,received=0,unanswered=0}}
local T=F.TradeLinks
T.NATIVE_WAIT=1.5     -- Seconds the game's own window gets before ForeverNet steps in.
T.ASK_WAIT=10         -- Seconds for the first part of an answer.
T.ASK_STALL=20        -- Seconds without a new part before an answer is given up.
T.LINK_TTL=3600       -- A profession we linked in chat is answered for an hour.
T.SENDER_TTL=1800     -- How long the chat sender of a profession link is remembered.
T.SENDER_LIMIT=200
T.ANSWER_COOLDOWN=60  -- One answer per requester and profession per minute,
T.ANSWER_BUDGET=6     -- and at most this many answers
T.ANSWER_WINDOW=300   -- in five minutes.
T.MAX_SKILLS=8
T.CHAT_EVENTS={'CHAT_MSG_SAY','CHAT_MSG_YELL','CHAT_MSG_GUILD','CHAT_MSG_OFFICER','CHAT_MSG_PARTY',
    'CHAT_MSG_PARTY_LEADER','CHAT_MSG_RAID','CHAT_MSG_RAID_LEADER','CHAT_MSG_INSTANCE_CHAT',
    'CHAT_MSG_INSTANCE_CHAT_LEADER','CHAT_MSG_CHANNEL','CHAT_MSG_WHISPER','CHAT_MSG_WHISPER_INFORM',
    'CHAT_MSG_COMMUNITIES_CHANNEL'}
local GUID_PATTERN='^Player%-%d+%-%x+$'

-- Chat text, names and GUIDs can be secret values (Forever hides chat from addons in
-- instances); they are never inspected.
local function secret(...)
    if not issecretvalue then return false end
    for i=1,select('#',...) do if issecretvalue((select(i,...))) then return true end end
    return false
end
local function playerGUID(value)
    return type(value)=='string' and not secret(value) and value:match(GUID_PATTERN) and value or nil
end
T.GUID=playerGUID
function T.PlayerGUID()
    if not UnitGUID then return nil end
    local ok,value=pcall(UnitGUID,'player')
    return ok and playerGUID(value) or nil
end

-- trade:<playerGUID>:<spellID>:<skillLineID> in current clients. Fields are read by
-- shape, so another field order or an extra field in a later build still parses.
function T.Parse(link)
    if type(link)~='string' or secret(link) then return nil end
    local body=link:match('^trade:([^|]+)$') or link:match('|Htrade:([^|]+)|h')
    if not body then return nil end
    local result={numbers={}}
    for field in (body..':'):gmatch('([^:]*):') do
        if field:match(GUID_PATTERN) then result.guid=result.guid or field
        elseif field:match('^%d+$') and #field<=10 then
            local n=tonumber(field)
            if F.Integer(n,1,2147483647) then result.numbers[#result.numbers+1]=n end
        end
    end
    if not result.guid or #result.numbers==0 then return nil end
    return result
end
local function professionInfo(id)
    local api=C_TradeSkillUI
    if not api or not api.GetProfessionInfoBySkillLineID then return nil end
    local ok,info=pcall(api.GetProfessionInfoBySkillLineID,id)
    if ok and type(info)=='table' and not secret(info.professionID) and info.professionID==id then return info end
end
-- Profile keys a link can stand for: 'skill:<id>' of its profession and of the base
-- profession (profiles are keyed by the base, see Adapters). The client tells which
-- number is a skill line; without that API every number is a candidate.
function T.SkillKeys(parsed)
    local keys,seen={},{}
    local function add(id)
        if F.Integer(id,1,2147483647) and not seen[id] and #keys<T.MAX_SKILLS then seen[id]=true; keys[#keys+1]='skill:'..id end
    end
    for i=#parsed.numbers,1,-1 do
        local id=parsed.numbers[i]
        local info=professionInfo(id)
        if info then
            local parent=info.parentProfessionID
            if not secret(parent) then add(parent) end
            add(id)
        end
    end
    if #keys==0 then for i=#parsed.numbers,1,-1 do add(parsed.numbers[i]) end end
    return keys
end
function T.GUIDName(id)
    if not GetPlayerInfoByGUID or not playerGUID(id) then return nil end
    local ok,_,_,_,_,_,name,realm=pcall(GetPlayerInfoByGUID,id)
    if not ok or secret(name,realm) or type(name)~='string' or name=='' then return nil end
    if type(realm)=='string' and realm~='' then return name..'-'..realm end
    return name
end

-- Who a link belongs to, as ForeverNet profile keys: the GUID a profile announces,
-- the chat sender who posted the link, the client's name for the GUID.
function T.Candidates(guid)
    local list,seen={},{}
    local function add(owner)
        if type(owner)=='string' and owner~='' and not seen[owner] and not F.IsSelf(owner) then
            seen[owner]=true; list[#list+1]=owner
        end
    end
    local profiles=F.Profiles()
    for _,owner in ipairs(F.Keys(profiles)) do
        if profiles[owner].guid==guid then add(owner) end
    end
    local sender=T.senders[guid]
    if sender then add(F.Identity(sender.name,false)) end
    local name=T.GUIDName(guid)
    if name then add(F.Identity(name,false)) end
    return list
end
-- The first of keys this profile has recipes for.
function T.Match(profile,keys)
    if type(profile)~='table' or type(profile.professions)~='table' or type(profile.recipes)~='table' then return nil end
    for _,key in ipairs(keys) do
        if profile.professions[key] then
            for _,recipe in pairs(profile.recipes) do
                if recipe.profession==key then return key end
            end
        end
    end
end
function T.Find(guid,keys)
    local profiles=F.Profiles()
    for _,owner in ipairs(T.Candidates(guid)) do
        local key=T.Match(profiles[owner],keys)
        if key then return owner,key end
    end
end
function T.Name(guid)
    local candidates=T.Candidates(guid)
    return candidates[1] or '?'
end

local function wake()
    if T.frame and not T.awake then
        T.awake=true
        T.frame:SetScript('OnUpdate',function(_,elapsed) T.Tick(elapsed) end)
    end
end
-- A plain left click on a profession link of another player. The game asks its server
-- first; ForeverNet waits a moment for that answer before it steps in.
function T.OnHyperlinkClick(_,_,link,_,button)
    if secret(link,button) then return end
    if button~=nil and button~='LeftButton' then return end
    if IsModifiedClick and IsModifiedClick() then return end
    local parsed=T.Parse(link)
    if not parsed or parsed.guid==T.PlayerGUID() then return end
    T.stats.clicks=T.stats.clicks+1
    T.pending={guid=parsed.guid,keys=T.SkillKeys(parsed),wait=T.NATIVE_WAIT}
    wake()
end
-- The game's own viewer answered: a linked profession is shown.
function T.NativeLinked()
    local api=C_TradeSkillUI
    if api and api.IsTradeSkillLinked then
        local ok,linked=pcall(api.IsTradeSkillLinked)
        if ok and not secret(linked) then return linked and true or false end
    end
    return true -- No way to tell: any trade skill window counts as the game's answer.
end

function T.Fallback(pending)
    local owner,key=T.Find(pending.guid,pending.keys)
    if owner then
        T.stats.shown=T.stats.shown+1
        F.Print(string.format(F.L('TRADE_LINK_SHOWN'),owner))
        F.UI.ShowLinkedProfession(owner,key)
        return
    end
    local name=T.Name(pending.guid)
    local sender=T.senders[pending.guid]
    if not F.db.settings.sharing then F.Print(string.format(F.L('TRADE_LINK_SHARE_OFF'),name)); return end
    if not sender then F.Print(F.L('TRADE_LINK_NO_TARGET')); return end
    if F.Net.Restricted() then F.Print(string.format(F.L('TRADE_LINK_RESTRICTED'),name)); return end
    if T.asks[F.Identity(sender.name,false)] then return end -- Already asked; the answer is on its way.
    local ok,why=T.Ask(pending,sender.name,name)
    if ok then F.Print(string.format(F.L('TRADE_LINK_ASKING'),name)) else F.Print(why) end
end
function T.Ask(pending,target,name)
    local skills={}
    for _,key in ipairs(pending.keys) do skills[key]=true end
    local ok,why=F.Net.Whisper('TRADE_ASK',{skills=skills,version=F.version},target)
    if not ok then return false,why end
    T.asks[F.Identity(target,false)]={target=target,name=name,keys=pending.keys,guid=pending.guid,wait=T.ASK_WAIT,parts=0}
    T.stats.asked=T.stats.asked+1
    wake()
    return true
end
-- Parts of an answer arriving from this player (the transfer buffer of our network).
local function received(identity)
    local best=0
    for key,buffer in pairs(F.Net.buffers) do
        local sender=key:match('^(.-):WHISPER:')
        if sender and F.Identity(sender,false)==identity then best=math.max(best,buffer.count or 0) end
    end
    return best
end
function T.Tick(elapsed)
    -- Requests already on their way first, so one made in this tick keeps its full wait.
    for _,identity in ipairs(F.Keys(T.asks)) do
        local ask=T.asks[identity]
        local parts=received(identity)
        if parts>ask.parts then ask.parts=parts; ask.wait=T.ASK_STALL end
        ask.wait=ask.wait-elapsed
        if ask.wait<=0 then
            T.asks[identity]=nil; T.stats.unanswered=T.stats.unanswered+1
            F.Print(string.format(F.L('TRADE_LINK_NO_ANSWER'),ask.name))
        end
    end
    local pending=T.pending
    if pending then
        pending.wait=pending.wait-elapsed
        if pending.wait<=0 then T.pending=nil; T.Fallback(pending) end
    end
    if not T.pending and not next(T.asks) and T.frame then
        T.awake=false; T.frame:SetScript('OnUpdate',nil)
    end
end

-- Chat lines with profession links: remember who posted another player's link (the
-- whisper target for a request) and which of our professions we linked ourselves.
function T.Chat(_,text,sender,...)
    if type(text)~='string' or secret(text) or not text:find('|Htrade:',1,true) then return end
    local guid=select(10,...) -- arg12 of CHAT_MSG_*: the sender's GUID.
    local me,now=T.PlayerGUID(),F.Now()
    for link in text:gmatch('|H(trade:[^|]+)|h') do
        local parsed=T.Parse(link)
        if parsed and me and parsed.guid==me then
            for _,key in ipairs(T.SkillKeys(parsed)) do T.linked[key]=now end
        elseif parsed and type(sender)=='string' and sender~='' and not secret(sender) and playerGUID(guid)==parsed.guid then
            T.senders[parsed.guid]={name=sender,at=now}
        end
    end
    local count=0
    for id,entry in pairs(T.senders) do
        if now-entry.at>T.SENDER_TTL then T.senders[id]=nil else count=count+1 end
    end
    if count>T.SENDER_LIMIT then
        local oldest
        for id,entry in pairs(T.senders) do if not oldest or entry.at<T.senders[oldest].at then oldest=id end end
        T.senders[oldest]=nil
    end
end
function T.Event(event,...)
    if event=='TRADE_SKILL_SHOW' or event=='TRADE_SKILL_DATA_SOURCE_CHANGED' then
        if T.pending and T.NativeLinked() then T.pending=nil; T.stats.native=T.stats.native+1 end
    else T.Chat(event,...) end
end

-- Answering a request: only a profession we have recipes for, linked by us in chat
-- within LINK_TTL or asked by our guild/group; only that profession; rate limited.
function T.OwnProfession(skills)
    if type(skills)~='table' then return nil end
    local count=0
    for key in pairs(skills) do
        count=count+1
        if count>T.MAX_SKILLS or type(key)~='string' then return nil end
    end
    local profile=F.localProfile
    for _,key in ipairs(F.Keys(skills)) do
        if skills[key]==true and F.ID(key) and profile.professions[key] then
            for _,recipe in pairs(profile.recipes) do
                if recipe.profession==key then return key end
            end
        end
    end
end
function T.RecentlyLinked(key)
    local at=T.linked[key]
    return at~=nil and F.Now()-at<=T.LINK_TTL
end
local function homeCategory()
    return (Enum and Enum.PartyCategory and Enum.PartyCategory.Home) or LE_PARTY_CATEGORY_HOME or 1
end
function T.IsMember(identity)
    local home=homeCategory()
    local raid=IsInRaid and IsInRaid(home)
    local count=GetNumGroupMembers and GetNumGroupMembers(home) or 0
    for i=1,math.min(count,40) do
        local unit=(raid and 'raid' or 'party')..i
        if F.UnitIdentity(unit)==identity then return true end
    end
    if IsInGuild and IsInGuild() and GetNumGuildMembers and GetGuildRosterInfo then
        local total=GetNumGuildMembers() or 0
        for i=1,math.min(total,1000) do
            local name=GetGuildRosterInfo(i)
            if type(name)=='string' and not secret(name) and F.Identity(name,false)==identity then return true end
        end
    end
    local profile=F.db.profiles[identity]
    return profile~=nil and not profile.linked and not F.ProfileStale(profile)
end
function T.Payload(key)
    local profile,recipes=F.localProfile,{}
    for id,recipe in pairs(profile.recipes) do
        if recipe.profession==key then recipes[id]=F.Copy(recipe) end
    end
    return {skill=key,rank=profile.professions[key],recipes=recipes,rev=profile.rev,
        characterName=F.me,guid=T.PlayerGUID(),addonVersion=F.version}
end
function T.Answer(data,sender,transport)
    if type(data)~='table' or not F.db.settings.sharing then return end
    local key=T.OwnProfession(data.skills)
    if not key or not (T.RecentlyLinked(key) or T.IsMember(sender)) then return end
    local now=F.Now()
    for id,at in pairs(T.answeredAt) do if now-at>=T.ANSWER_COOLDOWN then T.answeredAt[id]=nil end end
    local id=sender..'|'..key
    if T.answeredAt[id] then return end
    local recent={}
    for _,at in ipairs(T.answers) do if now-at<T.ANSWER_WINDOW then recent[#recent+1]=at end end
    T.answers=recent
    if #recent>=T.ANSWER_BUDGET then return end
    if F.Net.Whisper('TRADE',T.Payload(key),transport) then
        T.answeredAt[id]=now; T.answers[#T.answers+1]=now; T.stats.answered=T.stats.answered+1
    end
end

-- Keep an answered profession as a network profile marked as coming from a chat link:
-- merged into a profile we already have, otherwise a new one that expires like any
-- peer profile (PEER_TTL) unless it is a favourite.
function T.Store(owner,key,incoming,data)
    F.Prune()
    local previous,profile=F.db.profiles[owner]
    if previous then
        profile=F.Copy(previous)
        for id,recipe in pairs(profile.recipes) do
            if recipe.profession==key then profile.recipes[id]=nil end
        end
        for id,recipe in pairs(incoming.recipes) do profile.recipes[id]=recipe end
        profile.professions[key]=incoming.professions[key]
        if previous.linked then profile.seen=incoming.seen; profile.rev=math.max(previous.rev or 0,incoming.rev) end
    else
        if #F.Keys(F.db.profiles)>=100 then return false end
        profile=incoming; profile.linked=true
    end
    if F.Text(data.characterName) then profile.characterName=data.characterName end
    profile.guid=playerGUID(data.guid) or profile.guid
    if F.Text(data.addonVersion) then profile.addonVersion=data.addonVersion end
    if not F.ValidProfile(profile) then return false end
    F.db.profiles[owner]=profile
    if F.Catalog and F.Catalog.InvalidateMaterials then F.Catalog.InvalidateMaterials() end
    F.UI.DataChanged()
    return true
end
function T.Accept(data,sender,transport)
    local identity=F.Identity(transport,false)
    local ask=T.asks[identity]
    if not ask or type(data)~='table' or type(data.recipes)~='table' then return end
    local key,wanted=data.skill,false
    for _,candidate in ipairs(ask.keys) do if candidate==key then wanted=true end end
    if not wanted then return end
    for _,recipe in pairs(data.recipes) do
        if type(recipe)~='table' or recipe.profession~=key then return end
    end
    local incoming={rev=data.rev,seen=F.Now(),professions={[key]=data.rank},recipes=data.recipes,camps={}}
    if not F.ValidProfile(incoming) then return end
    T.asks[identity]=nil
    local owner=F.Identity(F.ResolveSender(sender,data.characterName) or sender)
    if F.IsSelf(owner) then return end
    if F.Updates and F.Updates.Observe and F.Text(data.addonVersion) then F.Updates.Observe(data.addonVersion,owner) end
    if not T.Store(owner,key,incoming,data) then F.Print(F.L('TRADE_LINK_FULL')); return end
    T.stats.received=T.stats.received+1
    F.Print(string.format(F.L('TRADE_LINK_RECEIVED'),owner))
    F.UI.ShowLinkedProfession(owner,key)
end
function T.Receive(kind,data,sender,transport)
    if kind=='TRADE_ASK' then T.Answer(data,sender,transport)
    elseif kind=='TRADE' then T.Accept(data,sender,transport) end
end
function T.Diagnostics()
    local s=T.stats
    return 'Profession links: clicks = '..s.clicks..' / opened by the game = '..s.native..' / shown from ForeverNet = '..s.shown..
        ' / asked = '..s.asked..' / received = '..s.received..' / no answer = '..s.unanswered..' / answered = '..s.answered
end
function T.Start()
    if T.frame then return end
    local frame=CreateFrame('Frame'); T.frame=frame
    for _,event in ipairs(T.CHAT_EVENTS) do frame:RegisterEvent(event) end
    frame:RegisterEvent('TRADE_SKILL_SHOW'); frame:RegisterEvent('TRADE_SKILL_DATA_SOURCE_CHANGED')
    frame:SetScript('OnEvent',function(_,event,...) T.Event(event,...) end)
    if EventRegistry and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback('ChatFrame.OnHyperlinkClick',T.OnHyperlinkClick,T)
    end
end
