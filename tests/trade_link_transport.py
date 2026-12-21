"""Two Forever players on different layers: a profession link posted in a channel, a click
the game cannot answer, an addon-whisper request and the answer, end to end."""
def run_trade_link_transport_tests(client):
    setup = '''
        NameUtil={GetUnmodifiedUnitFullName=function() end}
        function GetRealmName() return 'Classic Beta PvE 2' end
        function GetNormalizedRealmName() return 'ClassicBetaPvE2' end
        function UnitNameUnmodified(unit)
            if unit=='player' then return playerName,'Alchemist' end
        end
        function UnitFullName(unit) return UnitNameUnmodified(unit) end
        function GetNumGroupMembers() return 0 end
        function IsInGroup() return false end
        function IsInRaid() return false end
        function IsInGuild() return false end
        function IsModifiedClick() return false end
        C_TradeSkillUI={GetProfessionInfoBySkillLineID=function(id)
            return id==171 and {professionID=171,parentProfessionID=0} or {professionID=0} end,
            IsTradeSkillLinked=function() return false end}
    '''
    names = {'Alice': 'AliceAlchemist-ClassicBetaPvE2', 'Bob': 'BobAlchemist-ClassicBetaPvE2'}
    guids = {'Alice': 'Player-93-0A11CE00', 'Bob': 'Player-93-0B0B0000'}
    clients = {}
    whispers = []
    for name in ('Alice', 'Bob'):
        lua = client(name, setup)
        lua.globals().myGUID = guids[name]
        lua.execute('''
            local F=ForeverNet
            function UnitGUID(unit) return unit=='player' and myGUID or nil end
            F.RefreshIdentityAliases()
            F.db.settings.sharing=true; F.db.settings.autoSync=false
            F.Net.available=true
        ''')
        def send(prefix, text, channel, target=None, sender=name):
            # Only whispers travel here: the players share no guild or group.
            assert channel == 'WHISPER', channel
            whispers.append((sender, target))
            for other, lua_other in clients.items():
                if names[other] == target:
                    frame = lua_other.globals().frames[1]
                    frame.scripts.OnEvent(frame, 'CHAT_MSG_ADDON', prefix, text, channel, names[sender])
            return 0
        lua.globals().C_ChatInfo.SendAddonMessage = send
        clients[name] = lua
    alice, bob = clients['Alice'], clients['Bob']
    alice.execute('''
        local F=ForeverNet
        F.localProfile.professions={['skill:171']=150,['skill:165']=90}
        F.localProfile.recipes={
            ['spell:100']={name='Potion',output='item:200',quantity=1,profession='skill:171',blueprint=false,reagents={['item:765']=1},stations={}},
            ['spell:101']={name='Elixir',output='item:201',quantity=1,profession='skill:171',blueprint=false,reagents={},stations={}},
            ['spell:102']={name='Belt',output='item:202',quantity=1,profession='skill:165',blueprint=false,reagents={},stations={}}}
    ''')
    # Alice posts her Alchemy link in a channel: every client gets the chat line (hers
    # as the echo of her own message), with her chat name and GUID.
    link = 'trade:' + guids['Alice'] + ':2259:171'
    text = 'WTS potions |cffffd000|H' + link + '|h[Alchemy]|h|r'
    for lua in clients.values():
        lua.globals().chatLine = text
        lua.globals().chatSender = names['Alice']
        lua.globals().chatGUID = guids['Alice']
        lua.execute('''
            local T=ForeverNet.TradeLinks
            T.frame.scripts.OnEvent(T.frame,'CHAT_MSG_CHANNEL',chatLine,chatSender,'','','','',0,0,'',0,1,chatGUID)
        ''')
    assert alice.execute("return ForeverNet.TradeLinks.RecentlyLinked('skill:171')")
    assert not alice.execute("return ForeverNet.TradeLinks.RecentlyLinked('skill:165')")
    assert bob.execute("return ForeverNet.TradeLinks.senders[chatGUID].name") == names['Alice']
    # Bob clicks it; on another layer the game never answers.
    bob.globals().clickLink = link
    bob.execute("EventRegistry:TriggerEvent('ChatFrame.OnHyperlinkClick',{},clickLink,'[Alchemy]','LeftButton')")
    elapsed = 0
    def tick(count):
        nonlocal elapsed
        for _ in range(count):
            elapsed += 1
            for lua in clients.values():
                lua.globals().clock = 1800000000 + elapsed // 4
                lua.globals().frames[1].scripts.OnUpdate(lua.globals().frames[1], .25)
                lua.execute('local T=ForeverNet.TradeLinks; if T.frame.scripts.OnUpdate then T.frame.scripts.OnUpdate(T.frame,.25) end')
    tick(400)
    assert whispers[0] == ('Bob', names['Alice']), whispers[:1]
    assert any(sender == 'Alice' and target == names['Bob'] for sender, target in whispers), 'Alice answered by whisper'
    bob.execute('''
        local F,T,U=ForeverNet,ForeverNet.TradeLinks,ForeverNet.UI
        local profile=F.db.profiles['Alice-Alchemist']
        assert(profile and profile.linked and profile.guid==chatGUID, 'stored under the canonical Forever identity')
        assert(profile.professions['skill:171']==150 and profile.recipes['spell:100'] and profile.recipes['spell:101'])
        assert(not profile.recipes['spell:102'] and not profile.professions['skill:165'], 'only the linked profession')
        assert(U.page=='network' and U.selectionKey=='Alice-Alchemist' and U.profileCollapsed['Alice-Alchemist']['skill:171']==false)
        assert(T.stats.asked==1 and T.stats.received==1 and not next(T.asks))
        local said=false
        for _,line in ipairs(chatMessages) do if line:find(string.format(F.L('TRADE_LINK_RECEIVED'),'Alice-Alchemist'),1,true) then said=true end end
        assert(said)
        -- The next click opens it straight away, without another request.
        local before=#F.Net.queue
        EventRegistry:TriggerEvent('ChatFrame.OnHyperlinkClick',{},clickLink,'[Alchemy]','LeftButton')
        T.Tick(2); assert(T.stats.shown==1 and #F.Net.queue==before)
    ''')
    alice.execute('assert(ForeverNet.TradeLinks.stats.answered==1)')
    # A profession Alice did not link is not answered.
    count = len(whispers)
    bob.globals().clickLink = 'trade:' + guids['Alice'] + ':2108:165'
    bob.execute('''
        local T=ForeverNet.TradeLinks
        EventRegistry:TriggerEvent('ChatFrame.OnHyperlinkClick',{},clickLink,'[Leatherworking]','LeftButton')
    ''')
    tick(120)
    assert [w for w in whispers[count:] if w[0] == 'Alice'] == [], 'no answer for an unlinked profession'
    bob.execute('''
        local F,T=ForeverNet,ForeverNet.TradeLinks
        assert(T.stats.unanswered==1 and not F.db.profiles['Alice-Alchemist'].professions['skill:165'])
    ''')
    print('PASS profession link across Forever layers: channel link with compact chat name, game silent, addon-whisper request to the poster, answer only for the linked profession, canonical First-Surname profile, view opened and reused, unlinked profession unanswered')
