-- Traffic budget: the network must not turn into a broadcast storm in a guild.
local F,N,V=ForeverNet,ForeverNet.Net,ForeverNet.Updates
F.db.settings.sharing=true; F.db.settings.autoSync=true; F.db.settings.syncInterval=60
N.queue={}; N.followupProfiles={}; N.pendingSync=nil; N.pendingPublish=nil; N.pendingRefresh=nil
-- Timers run when the test says so, so delays and cooldowns are real.
local timers={}
C_Timer.After=function(delay,callback) timers[#timers+1]={due=clock+delay,run=callback} end
local function runTimers()
    local index=1
    while timers[index] do
        if timers[index].due<=clock then local t=table.remove(timers,index); t.run() else index=index+1 end
    end
end
local snapshots=0
local realSnapshot=N.Snapshot
N.Snapshot=function(channel) snapshots=snapshots+1; return true end
local tokens=0
local function hello(sender)
    local payload=F.Codec.Encode({kind='HELLO',data={version=F.version}})
    tokens=tokens+1
    N.Receive(N.prefix,'1|'..clock..'.'..tokens..'|1|1|'..payload,'GUILD',sender..'-Realm')
end
-- Five members log in within a few seconds: one reply serves all of them...
for i=1,5 do hello('Member'..i); clock=clock+1 end
clock=clock+4; runTimers()
assert(snapshots==1, 'one broadcast must answer HELLOs that arrive together, got '..snapshots)
-- ...and a later arrival inside the cooldown is answered once, after it.
-- A sender repeating its HELLO within 30 seconds is not counted again.
hello('Late'); clock=clock+1; hello('Late'); hello('Later'); runTimers(); assert(snapshots==1)
clock=clock+N.HELLO_COOLDOWN+4; runTimers()
assert(snapshots==2, 'arrivals during the cooldown must share one delayed reply')
clock=clock+60; runTimers(); assert(snapshots==2 and #timers==0)
N.Snapshot=realSnapshot

-- Periodic refresh sends no HELLO and nothing at all while the profile is unchanged.
local sent={}
C_ChatInfo.SendAddonMessage=function(prefix,text,channel) sent[#sent+1]={prefix=prefix,text=text,channel=channel}; return 0 end
N.queue={}; N.published={}; N.lastHello=nil
-- Already settled in the guild: no arrival sync pending.
N.activeChannel,N.sharingState,N.autoState,N.pendingSync='GUILD',true,true,nil
assert(N.Publish('GUILD')); while #N.queue>0 do N.elapsed=0; N.Tick(.25) end
local kinds=function()
    local found={}
    for _,msg in ipairs(N.queue) do found[msg.kind]=(found[msg.kind] or 0)+1 end
    return found
end
assert(N.pendingSync==nil)
N.autoElapsed=0; local before=#sent
for i=1,4*65 do clock=clock+.25; N.Tick(.25) end
assert(#sent==before and #N.queue==0, 'an unchanged profile was resent before the keepalive')
-- A changed profile goes out on the next periodic check, as PROFILE only.
F.localProfile.rev=F.localProfile.rev+1
N.autoElapsed=N.Interval(); N.elapsed=-10; N.Tick(.25)
local queued=kinds(); assert(queued.PROFILE and not queued.HELLO, 'periodic refresh must not send HELLO')
while #N.queue>0 do N.elapsed=0; N.Tick(.25) end
-- Keepalive: before peers would mark the profile stale, it is republished.
assert(N.KEEPALIVE<F.PEER_TTL)
clock=clock+N.KEEPALIVE+1; N.autoElapsed=N.Interval(); N.elapsed=-10; N.Tick(.25)
queued=kinds(); assert(queued.PROFILE and not queued.HELLO)
while #N.queue>0 do N.elapsed=0; N.Tick(.25) end

-- Arriving in a channel greets it; returning soon after does not greet again.
assert(N.ArrivalSync('GUILD')); queued=kinds(); assert(queued.HELLO==1)
while #N.queue>0 do N.elapsed=0; N.Tick(.25) end
assert(N.ArrivalSync('GUILD')); queued=kinds(); assert(not queued.HELLO, 'returning to a channel re-greeted it')
clock=clock+N.REHELLO+1
assert(N.ArrivalSync('GUILD')); queued=kinds(); assert(queued.HELLO==1)
N.queue={}

-- Loading screens and roster churn do not schedule full syncs any more.
N.pendingSync=nil
for _,event in ipairs({'PLAYER_ENTERING_WORLD','GROUP_ROSTER_UPDATE','PLAYER_GUILD_UPDATE'}) do
    for i=1,10 do frames[1].scripts.OnEvent(frames[1],event) end
end
assert(N.pendingSync==nil, 'a loading screen or roster update scheduled a full sync')
-- The version is announced once per channel per session, not per loading screen.
V.pending,V.lastSent,V.announced={},{},{}
local versions=0
C_ChatInfo.SendAddonMessage=function(prefix) if prefix==V.prefix then versions=versions+1 end; return 0 end
V.ScheduleAll(0); for i=1,30 do V.Tick(1) end
assert(versions==1)
for i=1,5 do frames[1].scripts.OnEvent(frames[1],'PLAYER_ENTERING_WORLD'); for j=1,15 do V.Tick(1) end end
assert(versions==1, 'loading screens re-announced the version')
assert(V.CheckNow()); for i=1,15 do V.Tick(1) end
assert(versions==2, 'an explicit check must still announce')

-- Losing a group with messages queued for it is shown in the window, not in chat.
local notices=#chatMessages
N.queue={{channel='PARTY',kind='PROFILE',text='1|x|1|1|y'}}
N.elapsed=0; N.Tick(.25)
assert(#N.queue==0 and N.lastError==F.L('NET_CHANNEL_LOST') and #chatMessages==notices)
F.db.settings.sharing=false; N.Tick(.25)
