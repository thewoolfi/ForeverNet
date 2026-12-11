local F,N=ForeverNet,ForeverNet.Net
F.db.settings.sharing=true; F.db.settings.autoSync=false
N.queue={}; N.followupProfiles={}; N.pendingSync=nil; N.pendingPublish=nil
local sends,restricted,code=0,false,11
C_ChatInfo.SendAddonMessage=function() sends=sends+1; return code end
assert(N.Publish('GUILD')); local count=#N.queue
N.Tick(1); assert(N.paused and #N.queue==count and N.lastError==F.L('NET_LOCKDOWN'))
local notices=#chatMessages
for i=1,100 do N.Tick(.25) end
assert(#chatMessages==notices and #N.queue==count)
C_ChatInfo.InChatMessagingLockdown=function() return restricted end
C_ChatInfo.AreOutgoingAddonChatMessagesRestricted=function() return restricted end
restricted=true; code=0; local before=sends
N.elapsed=0; N.Tick(.25)
assert(sends==before+1 and #N.queue==count-1)
N.Diagnostics(); assert(chatMessages[#chatMessages-4]:find('AreOutgoingAddonChatMessagesRestricted = true',1,true))
assert(not N.paused and not N.lastError and N.stats.sent>=1)
-- Restart even a partially delivered logical profile after receiver TTL.
N.queue={}; F.localProfile.recipes={}
for i=1,10 do F.localProfile.recipes['r'..i]={name='Recipe '..i,output='item:'..i,quantity=1,profession='p',blueprint=false,reagents={},stations={}} end
assert(N.Publish('GUILD')); count=#N.queue
local token=N.queue[1].text:match('^1|([^|]+)')
N.elapsed=0; N.Tick(.25); assert(#N.queue==count-1)
code=11; N.Tick(.25); assert(N.paused)
clock=clock+200; code=0; N.elapsed=0; N.Tick(.25)
assert(#N.queue==count-1 and N.queue[1].text:match('^1|([^|]+)')~=token)
assert(N.queue[1].text:find('|2|',1,true))
code=11; N.elapsed=0; N.Tick(.25); assert(N.paused)

-- An active addon-comms restriction (encounter, keystone, rated PvP, restricted
-- map) is waited out without a single send attempt and without chat notices.
Enum=Enum or {}; Enum.AddOnRestrictionType=Enum.AddOnRestrictionType or {Combat=0,Encounter=1,ChallengeMode=2,PvPMatch=3,Map=4,Chat=5}
local chatRestricted=true
C_RestrictedActions={IsAddOnRestrictionActive=function(kind) return kind==Enum.AddOnRestrictionType.Chat and chatRestricted end}
code=0; local queued=#N.queue; local attemptsBefore=sends; notices=#chatMessages
for i=1,200 do clock=clock+1; N.elapsed=0; N.Tick(.25) end
assert(sends==attemptsBefore and #N.queue==queued and N.paused and N.lastError==F.L('NET_LOCKDOWN'))
assert(#chatMessages==notices and N.stats.restrictedWaits>=200)
-- The version channel waits too, keeping its retry budget for later.
local V=F.Updates; local versionSends=0
local savedSend=C_ChatInfo.SendAddonMessage
C_ChatInfo.SendAddonMessage=function(prefix) if prefix==V.prefix then versionSends=versionSends+1 end; sends=sends+1; return code end
V.pending,V.lastSent={},{}; assert(V.CheckNow())
for i=1,40 do V.Tick(1) end
assert(versionSends==0 and V.pending.GUILD and V.pending.GUILD.attempts==0)
-- When the restriction ends, both queues continue on their own.
chatRestricted=false
for i=1,queued+4 do clock=clock+1; N.elapsed=0; N.Tick(.25) end
V.Tick(1)
assert(#N.queue==0 and not N.paused and not N.lastError and versionSends==1 and not V.pending.GUILD)
C_ChatInfo.SendAddonMessage=savedSend; C_RestrictedActions=nil
assert(N.Publish('GUILD'))
F.db.settings.sharing=false; N.Tick(.25); assert(#N.queue==0 and not N.paused and not N.lastError)
