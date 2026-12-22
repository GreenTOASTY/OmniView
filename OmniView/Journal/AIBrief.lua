local _,ns=...
-- P6.5 AI export in the game: the journal as compact text for language models (format OMNIVIEW-AI/1).
-- Export filter and profiles are separate from the recording filter. The text is built in small
-- steps across frames, so the game never stalls. Optional pseudonymization (off by default) replaces
-- names of players and guilds and player GUIDs by stable labels; own free texts are left out then.
-- Data that the Companion has archived is not in the game any more; the header says so.
local X={FORMAT="OMNIVIEW-AI/1",VERSION=4,BATCH=250,FRAME_MS=6,PART_MIN=2,PART_MAX=999,
    IDLE_MS=12,    -- R4-208: per frame outside of combat, while the player waits for the export page
    BUILD_NOW=30}  -- more parts than this are counted at once and only written when the player asks for them
ns.AIBrief=X
local K=ns.Catalog

-- Settings ------------------------------------------------------------------------------------------
X.TOPICS={"gold","loot","progress","combat","meter","world","social","messages","addons","technical"}
-- R4-155 (owner 18.12.2026): "wieso zum teufel wird wenn man all topics ausgewählt hat nicht alles ausgewählt",
-- "dem spieler muss einleuchten welches profil welche informationen hergibt". No hidden size rule any more:
-- every source belongs to the topic of its category, some also to a neighbouring topic (links). The list is
-- exactly the sources of the ticked topics plus the boxes changed by hand.
local TOPICS={
    gold={categories={"economy"},links={"price.external","auction.seen"}},
    loot={categories={"items"},links={"combat.kill","craft.seen","price.external"}},
    progress={categories={"character","quests"},links={}},
    combat={categories={"combat"},links={"player.aura","player.cast","cooldown.start","player.life","item.ammo"}},
    meter={categories={"meter"},links={}},
    world={categories={"world"},links={}},
    social={categories={"social"},links={"combat.player","combat.presence"}},
    messages={categories={"notices"},links={"loot.message"}},
    addons={categories={"addons"},links={"price.external","combat.meter"}},
    technical={categories={"system"},links={}},
}
for _,topic in pairs(TOPICS) do
    topic.kinds={}
    for _,kind in ipairs(topic.links) do if K.types[kind] then topic.kinds[kind]=true end end
    for kind,entry in pairs(K.types) do
        local category=entry.category
        while category do
            for _,wanted in ipairs(topic.categories) do if category==wanted then topic.kinds[kind]=true end end
            category=K.categories[category] and K.categories[category].parent
        end
    end
end
-- names as on the export page, for the table of contents in the export
X.TOPIC_NAMES={gold={"Gold & Handel","Gold & trade"},loot={"Beute & Farmen","Loot & farming"},
    progress={"Fortschritt","Progress"},combat={"Kampf & PvP","Combat & PvP"},meter={"Schadensmesser","Damage meter"},world={"Wege & Welt","Travel & world"},
    social={"Chat & Mitspieler","Chat & players"},messages={"Spielmeldungen","Game messages"},
    addons={"Andere Add-ons","Other add-ons"},technical={"Technik","Technical"}}
function X.topicOf(kind)
    for _,id in ipairs(X.TOPICS) do if TOPICS[id].kinds[kind] then return id end end
end
-- the starting choice: every topic but the technical raw data
X.DEFAULT_TOPICS={gold=true,loot=true,progress=true,combat=true,world=true,social=true,messages=true,addons=true}
-- Block 30: the game event sources that left Technik belong to their topic, but the preset leaves them out (each
-- holds every value the game sent and is large, as Technik was); clicking the topic or the box takes them in.
X.PRESET_OFF={}
for kind in pairs(ns.EventStream and ns.EventStream.FAMILY or {}) do X.PRESET_OFF[K.kind(kind)]=true end
for kind in pairs(ns.StateTopics and ns.StateTopics.kinds or {}) do X.PRESET_OFF[K.kind(kind)]=true end
X.BYTE_LIMIT=20000
local selectionRevision=0
local multipartSerial=0

function X.allTopicsSelected(topics)
    if type(topics)~="table" then return false end
    for _,id in ipairs(X.TOPICS) do
        if topics[id]~=true then return false end
    end
    return true
end

function X.settings()
    OmniViewDB=OmniViewDB or {}
    local s=OmniViewDB.aiBrief
    if type(s)~="table" then
        s={pseudonymize=false}
        OmniViewDB.aiBrief=s
    end
    if s.version~=X.VERSION then
        s.version=X.VERSION
        s.target,s.custom,s.range,s.from,s.to,s.fit,s.ratio,s.copyLimit=nil,nil,nil,nil,nil,nil,nil,nil
        -- R4-154/R4-155: detail level and the size-based preset are gone; old choices must not stay hidden
        s.profile,s.sources,s.topicSources,s.topics=nil,nil,nil,nil
    end
    if type(s.sources)~="table" then s.sources=nil end
    return s
end

-- Column units in @type lines; the format field "profile" stays for readers of older exports.
function X.profile() return "detailed" end

-- the ticked topics (nil in the settings = the starting choice)
function X.topics()
    local t=X.settings().topics
    if type(t)=="table" then return t end
    local copy={}
    for id,on in pairs(X.DEFAULT_TOPICS) do copy[id]=on end
    return copy
end

-- for the tooltips: the sources of a topic, sorted by their label
function X.topicKinds(id)
    local list={}
    for kind in pairs(TOPICS[id] and TOPICS[id].kinds or {}) do list[#list+1]=kind end
    table.sort(list)
    return list
end

-- R4-154: own number of parts; nil = as many as needed
function X.partCount()
    local n=X.settings().parts
    if type(n)=="number" and n>=X.PART_MIN and n<=X.PART_MAX then return math.floor(n) end
end
-- R4-156 (owner 18.12.2026): with fewer parts than needed the user picks what stays in:
-- "end" keeps the newest data (default), "start" keeps the oldest of the chosen period.
function X.partsFrom()
    return X.settings().partsFrom=="start" and "start" or "end"
end
function X.setPartsFrom(side)
    local s=X.settings()
    side=side=="start" and "start" or nil
    if s.partsFrom~=side then
        s.partsFrom=side
        selectionRevision,X.lastFit=selectionRevision+1,nil
    end
end
function X.setPartCount(n)
    local s=X.settings()
    if n~=nil then n=math.max(X.PART_MIN,math.min(X.PART_MAX,math.floor(tonumber(n) or X.PART_MIN))) end
    if s.parts~=n then
        s.parts=n
        selectionRevision,X.lastFit=selectionRevision+1,nil
    end
end

function X.selection()
    local s=X.settings()
    local selected={}
    for id,on in pairs(X.topics()) do
        if on==true and TOPICS[id] then
            -- a topic of the preset (not clicked yet) leaves the large event sources out
            local preset=s.topics==nil
            for kind in pairs(TOPICS[id].kinds) do
                if not (preset and X.PRESET_OFF[kind]) then selected[kind]=true end
            end
        end
    end
    for kind,on in pairs(s.sources or {}) do
        if K.types[kind] then selected[kind]=on==true or nil end
    end
    return selected
end

-- single boxes in the list; they stay until their topic is clicked or the choice is reset
function X.setSources(kinds,on)
    local s=X.settings()
    s.sources=s.sources or {}
    for _,kind in ipairs(kinds) do
        if K.types[kind] then s.sources[kind]=on==true end
    end
    s.parts=nil
    selectionRevision,X.lastFit=selectionRevision+1,nil
end

function X.customSources()
    local s=X.settings()
    return s.topics~=nil or (s.sources~=nil and next(s.sources)~=nil)
end

function X.resetSources()
    local s=X.settings()
    if X.customSources() then
        s.topics,s.sources=nil,nil
        s.parts=nil
        selectionRevision,X.lastFit=selectionRevision+1,nil
    end
end

-- A topic switches exactly its own sources; sources another ticked topic also holds stay in.
function X.setTopic(id,on)
    if not TOPICS[id] then return end
    local s=X.settings()
    local topics=X.topics()
    -- leaving the preset: the large event sources of the other topics stay out as single boxes
    if s.topics==nil then
        s.sources=s.sources or {}
        for kind in pairs(X.PRESET_OFF) do
            if s.sources[kind]==nil and K.types[kind] then s.sources[kind]=false end
        end
    end
    topics[id]=on==true or nil
    s.topics=topics
    for kind in pairs(TOPICS[id].kinds) do
        if s.sources then s.sources[kind]=nil end
    end
    s.parts=nil
    selectionRevision,X.lastFit=selectionRevision+1,nil
end

-- R4-156 (owner 18.12.2026, "dann schon eher option b für den leicht export", single lines stay): the
-- sources of a story about the play time. Measured on real data: about 40 KB of text per hour of play,
-- against about 7 MB for all sources. The choice is shown as plain ticks in the list.
X.LIGHT={"session.started","session.ended","identity.actor","journal.recording","coverage.gap",
    "quest.state","quest.objective","quest.removal","quest.text","npc.gossip",
    "economy.baseline","economy.delta","economy.receipt","economy.invoice","economy.mail","economy.mailorigin","economy.auction","economy.trade","economy.gap",
    "world.zone","world.explored","world.loading","player.bind","travel.taxinodes",
    "combat.target","combat.kill","combat.killer","combat.state","player.life","encounter.state","duel.state","pvp.match",
    "player.cast","player.xp","progress.change","achievement.earned","player.played",
    "item.lootsource","item.batch","item.detail","item.lootposition","item.lootkind"}
function X.setLight()
    local s=X.settings()
    s.topics,s.sources={}, {}
    for _,kind in ipairs(X.LIGHT) do if K.types[kind] then s.sources[kind]=true end end
    s.parts=nil
    selectionRevision,X.lastFit=selectionRevision+1,nil
end
function X.isLight()
    local s=X.settings()
    if type(s.topics)~="table" or next(s.topics)~=nil then return false end
    local n=0
    for kind,on in pairs(s.sources or {}) do if on~=true then return false end n=n+1 end
    for _,kind in ipairs(X.LIGHT) do if K.types[kind] and not (s.sources or {})[kind] then return false end end
    return n>0
end

function X.setAllTopics(on)
    local s=X.settings()
    s.topics={}
    if on then
        for _,id in ipairs(X.TOPICS) do s.topics[id]=true end
    end
    s.sources=nil
    s.parts=nil
    selectionRevision,X.lastFit=selectionRevision+1,nil
end

function X.period()
    local period=X.settings().period
    if type(period)=="table" and type(period.from)=="number" and type(period.to)=="number" and
        period.from>=0 and period.from<=period.to and period.to<4102444800 then
        return period.from,period.to
    end
end

function X.setPeriod(from,to)
    if from~=nil and not (type(from)=="number" and type(to)=="number" and
        from>=0 and from<=to and to<4102444800) then return false end
    X.settings().period=from and {from=from,to=to} or nil
    -- R4-156: a new period starts with as many parts as it needs
    X.settings().parts=nil
    selectionRevision,X.lastFit=selectionRevision+1,nil
    return true
end

-- R4-153 (owner 18.12.2026): "zwischen erkannten sitzungen wählen können ... an und abwählbar gemeinsam
-- kombinierbar ... optimierbutton dann von diesen ausgewählten sitzungen des größtmöglichen zeitraum nehmen".
-- A session is one login; the list comes from the statistics (first and last row per session and day).
function X.sessionList(max)
    local St=ns.JournalStats
    local d=St and St.data and St.data()
    local byId,list={},{}
    for _,bucket in pairs(d and d.days or {}) do
        for id,span in pairs(bucket.sessions or {}) do
            local e=byId[id]
            if not e then e={id=id,from=span[1],to=span[2]}; byId[id]=e; list[#list+1]=e
            else e.from,e.to=math.min(e.from,span[1]),math.max(e.to,span[2]) end
        end
    end
    local J=ns.ReloadedJournal
    local store=J and J.store
    local base=store and store.base or 0
    -- R4-174 (owner 19.12.2026): "wo sind meine ganzen sessions hin?" The statistics start anew with a merged journal
    -- and know only what is in the save file. The login rows of archived sessions stay pinned in the store; their
    -- first and last time come with the Companion's receipt (ns.ArchivedSessions, Companion 81).
    local stream=store and store.data and store.data.stream
    local receipt=ns.ArchiveReceipt
    local known=type(ns.ArchivedSessions)=="table" and ns.ArchivedSessions.stream==stream and ns.ArchivedSessions.spans or nil
    local archive=type(receipt)=="table" and receipt.stream==stream
    for seq,kind in pairs(store and store.contextKinds or {}) do
        if kind=="session.started@1" and not byId[seq] and (seq>base or archive) then
            local row=store:Get(seq)
            if row and row.observedAt then
                local e={id=seq,from=row.observedAt}
                byId[seq]=e; list[#list+1]=e
            end
        end
    end
    for i=#list,1,-1 do
        local e=list[i]
        e.archived=e.id<=base
        local span=e.archived and type(known)=="table" and known[e.id]
        if type(span)=="table" and type(span[1])=="number" and type(span[2])=="number" then
            e.from,e.to=math.min(e.from,span[1]),math.max(e.to or span[2],span[2])
        elseif type(known)=="table" and e.id<=(ns.ArchivedSessions.through or 0) and not e.to then
            table.remove(list,i) -- removed from the archive by the player
        end
    end
    table.sort(list,function(a,b) if a.from~=b.from then return a.from>b.from end return a.id>b.id end)
    for i,e in ipairs(list) do
        -- end not known yet: it lies before the next login, enough for the period of an order
        if not e.to then e.guess,e.to=true,math.max(e.from,list[i-1] and list[i-1].from or e.from+86400) end
    end
    while max and #list>max do list[#list]=nil end
    for _,e in ipairs(list) do
        local ok,row=pcall(function() return store and store:Get(e.id) end)
        if ok and row and row.type=="session.started@1" then
            e.actor=J and J.Character and J:Character(row.actor) or row.actor
            if row.observedAt and row.observedAt<e.from then e.from=row.observedAt end
        end
        local f=e.actor and J and J.alias and J.alias[e.actor]
        e.name=f and f.name or nil
    end
    return list
end

function X.sessions()
    local ids=X.settings().sessions
    if type(ids)~="table" or #ids==0 then return nil end
    local set={}
    for _,id in ipairs(ids) do if type(id)=="number" then set[id]=true end end
    return next(set) and set or nil
end

-- R4-174: chosen sessions whose rows have (partly) left the save file.
function X.archivedChosen()
    local store=ns.ReloadedJournal and ns.ReloadedJournal.store
    local archived,all=0,0
    for id in pairs(X.sessions() or {}) do
        all=all+1
        if store and id<=store.base then archived=archived+1 end
    end
    return archived,all
end

-- R4-174 (owner 19.12.2026): "die sollen alle aufgeführt werden ... mit der info dass sie aus dem archiv geladen
-- werden müssen". A view of the store that also reads the rows of chosen archived sessions from the local history
-- add-on (Workspace/History.lua). Without such a choice it is the store itself. Rows the history no longer holds
-- are counted and named, never left out silently.
local archiveView
X.ARCHIVE_CACHE=16 -- opened archive segments while an export is made
function X.reader(store,fresh)
    local H=ns.WorkspaceHistory
    local base=store.base or 0
    if base==0 or not H or not H.through or X.archivedChosen()==0 then archiveView=nil; return store end
    local key=tostring(store)..":"..base..":"..selectionRevision
    if archiveView and archiveView.key==key and not fresh then return archiveView end
    archiveView=nil
    local through=H.through(store.data and store.data.stream)
    if not through then return store end
    local spans=type(ns.ArchivedSessions)=="table" and ns.ArchivedSessions.stream==store.data.stream and ns.ArchivedSessions.spans or {}
    local starts={}
    for seq,kind in pairs(store.contextKinds) do if kind=="session.started@1" then starts[#starts+1]=seq end end
    table.sort(starts)
    local ranges={}
    for i,id in ipairs(starts) do
        if X.sessions()[id] then
            local last=type(spans[id])=="table" and type(spans[id][3])=="number" and spans[id][3] or (starts[i+1] or base+1)-1
            ranges[#ranges+1]={id,math.min(last,base)}
        end
    end
    local at=1
    local view={key=key,archive=true,lost=0}
    local seen,tries={},{}
    -- asked with rising numbers, so the last range is nearly always the right one
    local lowest,highest=ranges[1] and ranges[1][1] or 0,ranges[1] and ranges[#ranges][2] or -1
    function view.holds(seq)
        if seq<lowest or seq>highest or store.pinned[seq] then return false end
        local r=ranges[at]
        if r and seq>=r[1] and seq<=r[2] then return true end
        for i,e in ipairs(ranges) do if seq>=e[1] and seq<=e[2] then at=i; return true end end
        return false
    end
    function view:NeedsDecode(seq)
        if not view.holds(seq) then return store:NeedsDecode(seq) end
        if seq>through or (tries[seq] or 0)>2 then return false end
        return H.NeedsDecode(seq,true)
    end
    function view:Prefetch(seq,pause)
        if not view.holds(seq) then return store:Prefetch(seq,pause) end
        tries[seq]=(tries[seq] or 0)+1
        return H.Prefetch(seq,pause,true)
    end
    function view:Get(seq)
        if not view.holds(seq) then return store:Get(seq) end
        local row=seq<=through and H.Get(seq) or nil
        if row and store.schemas[row.type] then return row end
        if not seen[seq] then seen[seq]=true; view.lost=view.lost+1 end
        return nil
    end
    archiveView=setmetatable(view,{__index=store})
    return archiveView
end
function X.archiveReady()
    local store=ns.ReloadedJournal and ns.ReloadedJournal.store
    return store~=nil and X.reader(store).archive==true
end

-- ids: chosen sessions (nil or empty = all). The period follows the chosen sessions.
function X.setSessions(ids,spans)
    local s=X.settings()
    local list={}
    for _,id in ipairs(ids or {}) do if type(id)=="number" then list[#list+1]=id end end
    table.sort(list)
    s.sessions=#list>0 and list or nil
    s.parts=nil
    if spans and #list>0 then
        local lo,hi
        for _,id in ipairs(list) do
            local span=spans[id]
            if span then lo,hi=math.min(lo or span.from,span.from),math.max(hi or span.to,span.to) end
        end
        if lo then X.setPeriod(lo,hi) end
    elseif not s.sessions then
        X.setPeriod()
    end
    selectionRevision,X.lastFit=selectionRevision+1,nil
end

function X.setPseudonymize(on)
    local s=X.settings()
    on=on==true
    if (s.pseudonymize==true)~=on then
        s.pseudonymize=on
        selectionRevision,X.lastFit=selectionRevision+1,nil
    end
end

function X.previewKey()
    local store=ns.ReloadedJournal and ns.ReloadedJournal.store
    local stats=ns.JournalStats
    return table.concat({tostring(store),store and store.size or 0,store and store.base or 0,
        selectionRevision,tostring(X.archivedChosen()>0 and type(InCombatLockdown)=="function" and InCombatLockdown() or false),
        tostring(stats and stats.ready),ns.Locale and ns.Locale.lang() or "de"},":")
end

function X.setMultipart(on)
    local s=X.settings()
    on=on==true
    if (s.multipart==true)~=on then
        s.multipart=on
        -- R4-156: ticking the box shows the number of parts the whole choice needs
        if on then s.parts=nil end
        selectionRevision,X.lastFit=selectionRevision+1,nil
    end
end

-- Pseudonymization -----------------------------------------------------------------------------------
-- Fields holding names of other players, per type (same list as tools/session_export.py).
X.NAME_FIELDS={["combat.player@1"]={"name"},["combat.player@2"]={"name"},["combat.killer@1"]={"name"},["group.member@1"]={"name"},
    ["combat.meter@1"]={"names"},["guild.member@1"]={"name"},["friend.member@1"]={"name"},
    ["loot.message@1"]={"player"},["craft.seen@1"]={"player"},["who.result@1"]={"names"},
    ["inspect.gear@1"]={"name"},["ignore.list@1"]={"names"},["auction.seen@1"]={"sellers"},
    ["loot.rollresult@1"]={"winner","players"},["group.listing@1"]={"leaders"},
    ["loot.rollresult@2"]={"winner","players"},["loot.message@2"]={"player"},["loot.message@3"]={"player"},["craft.seen@2"]={"player"},["craft.seen@3"]={"player"},["craft.others@1"]={"players"},
    ["group.readycheck@1"]={"name"},["duel.state@1"]={"opponent"},
    ["economy.mail@1"]={"sender","recipient"},["economy.trade@1"]={"partner"},
    ["identity.observed@1"]={"name"},["pvp.match@1"]={"names"},
    -- R4-49 (0.2.16)
    ["chat.message@1"]={"sender","target"},["social.request@1"]={"name"},["mail.pending@1"]={"senders"},
    ["guild.event@1"]={"player","target"},["hardcore.death@1"]={"name"}}
X.DROP_FIELDS={["character.macros@1"]={bodies=true},["friend.member@1"]={note=true},["event.raw@1"]={args=true},["event.block@1"]={dict=true},["state.block@1"]={dict=true},["state.raw@1"]={values=true},["combat.damagemeter@1"]={values=true},["combat.damagemeter@2"]={keys=true}}
for kind in pairs(ns.EventStream and ns.EventStream.FAMILY or {}) do X.DROP_FIELDS[kind]={args=true,dict=true} end
for kind in pairs(ns.StateTopics and ns.StateTopics.kinds or {}) do X.DROP_FIELDS[kind]={values=true,dict=true} end
X.NOTICE_NAMES={RANDOM_ROLL_RESULT={1},DUEL_WINNER={1,2},DUEL_WINNER_RETREAT={1,2},DUEL_WINNER_KNOCKOUT={1,2},
    ERR_JOINED_GROUP_S={1},ERR_LEFT_GROUP_S={1},ERR_ALREADY_IN_GROUP_S={1},ERR_INVITE_PLAYER_S={1},
    ERR_DECLINE_GROUP_S={1},ERR_NEW_LEADER_S={1},ERR_INVITED_TO_GROUP_SS={1,2},ERR_RAID_MEMBER_ADDED_S={1},
    ERR_RAID_MEMBER_REMOVED_S={1},ERR_INITIATE_TRADE_S={1},ERR_PLAYER_DIED_S={1},ERR_FRIEND_ADDED_S={1},
    ERR_FRIEND_REMOVED_S={1},ERR_FRIEND_ONLINE_SS={1,2},ERR_FRIEND_OFFLINE_S={1},ERR_IGNORE_ADDED_S={1},
    ERR_IGNORE_REMOVED_S={1},ERR_DUEL_REQUESTED_S={1},ERR_TRADE_REQUEST_S={1},READY_CHECK_MESSAGE={1},
    -- finding 11.12.2026 (export enhanced.46): names of strangers in these lines stayed readable
    ERR_INVITED_ALREADY_IN_GROUP_SS={1,2},OPEN_LOCK_OTHER={1},SPELLDISMISSPETOTHER={1,2},
    FEEDPET_LOG_THIRDPERSON={1,2},ERR_PLAYER_BUSY_S={1},ERR_SUGGEST_INVITE_PLAYER_S={1},
    ERR_CHAT_PLAYER_NOT_FOUND_S={1},DRUNK_MESSAGE_OTHER1={1},DRUNK_MESSAGE_OTHER2={1},
    DRUNK_MESSAGE_OTHER3={1},DRUNK_MESSAGE_OTHER4={1}}
-- Targets of own casts are players, creatures or objects: known players become their label, known
-- creatures stay, anything else becomes "Ziel-N". They never feed the free-text replacement, which
-- turned creature names inside NPC lines into "Spieler-N" (finding 11.12.2026).
X.TARGET_FIELDS={["player.casttarget@1"]="target"}
-- Words of the game world that are never replaced inside texts, even if a unit carried that name.
X.WORLD_WORDS={Horde=1,Allianz=1,Alliance=1}
-- Fields that describe the game world; an exact coincidence with a player name stays there.
X.STRUCTURAL={race=1,races=1,realm=1,realms=1,faction=1,class=1,classes=1,zone=1,zones=1,subzone=1,instanceName=1,
    creatureType=1,family=1,spell_name=1,extra_name=1,item=1,items=1,atlas=1,format=1,channel=1,kind=1,
    state=1,event=1,type=1,src_role=1,dst_role=1,miss=1}
X.GUILD_FIELDS={guild=1,guilds=1}
-- Game content written by the game: only own names are replaced there (finding 11.12.2026: quest titles
-- became "Spieler-N" because a player's name equalled a common word).
X.CONTENT_TEXT={title=1,questTitles=1,text=1,objective=1,objectives=1,itemName=1}
-- In rows about other players the second name part of UnitName is personal on Forever (51 different
-- values for 53 group members, 11.12.2026): replaced like a name.
X.PERSON_REALM={realm=1,realms=1}

-- QA-014: replacement names in the language of the text they stand in. "Player-" is taken by GUIDs.
X.LABELS={de={own="Charakter-",player="Spieler-",guid="Spieler-GUID-",guild="Gilde-",target="Ziel-"},
    en={own="Character-",player="Person-",guid="Person-GUID-",guild="Guild-",target="Target-"}}
local function newPseudonyms(lang)
    local word=X.LABELS[lang=="de" and "de" or "en"]
    local p={names={},guilds={},guids={},realms={},npcs={},targets={},
        count={player=0,own=0,guild=0,guid=0,realm=0,target=0}}
    function p.own(name)
        if type(name)=="string" and name~="" and not p.names[name] then
            p.count.own=p.count.own+1
            p.names[name]=word.own..p.count.own
        end
    end
    function p.player(name)
        if type(name)=="string" and name~="" and not p.names[name] then
            -- "Name-Realm", "Name Surname" (Forever) and "Name" are the same person
            local base=name:match("^([^%-%s]+)[%-%s]")
            if base and p.names[base] then p.names[name]=p.names[base]; return end
            p.count.player=p.count.player+1
            p.names[name]=word.player..p.count.player
            if base and not p.names[base] then p.names[base]=p.names[name] end
        end
    end
    function p.guild(name)
        if type(name)=="string" and name~="" and not p.guilds[name] then
            p.count.guild=p.count.guild+1
            p.guilds[name]=word.guild..p.count.guild
        end
    end
    local function guid(g)
        if not p.guids[g] then p.count.guid=p.count.guid+1; p.guids[g]=word.guid..p.count.guid end
        return p.guids[g]
    end
    local function wordChar(c) return c~="" and (c:find("[%w_]")~=nil or c:byte()>=128) end
    function p.alias(name,label)
        if type(name)=="string" and name~="" and not p.names[name] then p.names[name]=label end
    end
    function p.target(value)
        if p.names[value] then return p.names[value] end
        if p.npcs[value] then return value end
        if not p.targets[value] then p.count.target=p.count.target+1; p.targets[value]=word.target..p.count.target end
        return p.targets[value]
    end
    function p.realm(value)
        if not p.realms[value] then p.count.realm=p.count.realm+1; p.realms[value]="Realm-"..p.count.realm end
        return p.realms[value]
    end
    -- whole names inside a text, longest first; ownOnly limits it to own character names
    local function replaceNames(value,ownOnly)
        local word="[%w_\128-\255]+"
        if not p.first then
            local first,other={},{}
            for name,label in pairs(p.names) do
                if #name>=3 and not X.WORLD_WORDS[name] and not (p.npcs[name] and label:find(word.player,1,true)==1) then
                    local token=name:match("^"..word)
                    local bucket
                    if token then
                        first[token]=first[token] or {}
                        bucket=first[token]
                    else
                        bucket=other
                    end
                    bucket[#bucket+1]=name
                end
            end
            for _,bucket in pairs(first) do table.sort(bucket,function(a,b) return #a>#b end) end
            table.sort(other,function(a,b) return #a>#b end)
            p.first,p.other=first,other
        end
        local parts,pos,scan={},1,1
        while scan<=#value do
            local a,b=value:find(word,scan)
            if not a then break end
            local bucket=p.first[value:sub(a,b)]
            scan=b+1
            if bucket then
                for _,name in ipairs(bucket) do
                    local last=a+#name-1
                    local label=p.names[name]
                    if (not ownOnly or label:find("^Charakter%-")) and value:sub(a,last)==name
                        and not wordChar(value:sub(last+1,last+1)) then
                        parts[#parts+1]=value:sub(pos,a-1)
                        parts[#parts+1]=label
                        scan,pos=last+1,last+1
                        break
                    end
                end
            end
        end
        if #parts>0 then parts[#parts+1]=value:sub(pos); value=table.concat(parts) end
        -- Older observations may contain an unusual initial punctuation character.
        for _,name in ipairs(p.other) do
            local label=p.names[name]
            if not ownOnly or label:find("^Charakter%-") then
                local at=1
                while true do
                    local a,b=value:find(name,at,true)
                    if not a then break end
                    if not wordChar(value:sub(a-1,a-1)) and not wordChar(value:sub(b+1,b+1)) then
                        value=value:sub(1,a-1)..label..value:sub(b+1)
                        at=a+#label
                    else at=b+1 end
                end
            end
        end
        return value
    end
    function p.text(value,ownOnly)
        value=value:gsub("Player%-%d+%-%x+",guid)
        if not value:find("|Hitem:",1,true) then return replaceNames(value,ownOnly) end
        local parts,pos={},1
        while true do
            local a,b,display=value:find("|Hitem:%d+[^|]*|h(%[[^|%]]*%])|h",pos)
            if not a then break end
            local label=b-#display-1
            parts[#parts+1]=replaceNames(value:sub(pos,label-1),ownOnly)
            parts[#parts+1]=display.."|h"
            pos=b+1
        end
        parts[#parts+1]=replaceNames(value:sub(pos),ownOnly)
        return table.concat(parts)
    end
    function p.value(field,value,kind)
        if type(value)=="table" then
            local out={}
            for i=1,#value do out[i]=p.value(field,value[i],kind) end
            return out
        end
        if type(value)~="string" or value=="" then return value end
        if kind and X.TARGET_FIELDS[kind]==field then return p.target(value) end
        if kind and X.NAME_FIELDS[kind] and X.PERSON_REALM[field] then return p.realm(value) end
        if X.GUILD_FIELDS[field] and p.guilds[value] then return p.guilds[value] end
        if X.CONTENT_TEXT[field] then return p.text(value,true) end
        if not X.STRUCTURAL[field] and p.names[value] then return p.names[value] end
        if X.STRUCTURAL[field] then return (value:gsub("Player%-%d+%-%x+",guid)) end
        return p.text(value)
    end
    return p
end

local function collect(p,row)
    local f=row.fields
    if row.type=="identity.actor@1" then p.own(f.name); return end
    for _,field in ipairs(X.NAME_FIELDS[row.type] or {}) do
        local v=f[field]
        if type(v)=="table" then for i=1,#v do p.player(v[i]) end else p.player(v) end
    end
    -- Forever shows "Name Surname" in client lines; the surname arrives as `realm`
    if X.NAME_FIELDS[row.type] and type(f.name)=="string" and type(f.realm)=="string" and f.realm~="" then
        p.alias(f.name.." "..f.realm,p.names[f.name])
    end
    if row.type=="combat.kill@1" and type(f.name)=="string" then p.npcs[f.name]=true end
    if (row.type=="game.notice@2" or row.type=="game.notice@1") and type(f.channel)=="string"
        and f.channel:find("^monster") and type(f.sender)=="string" then p.npcs[f.sender]=true end
    if row.type=="game.notice@2" and type(f.values)=="table" then
        for _,i in ipairs(X.NOTICE_NAMES[f.format] or {}) do p.player(f.values[i]) end
    end
    for field in pairs(X.GUILD_FIELDS) do
        local v=f[field]
        if type(v)=="table" then for i=1,#v do p.guild(v[i]) end elseif v then p.guild(v) end
    end
end

-- Text encoding ---------------------------------------------------------------------------------------
-- WoW markup is reduced: colors removed, links as [Name]<item:123> (type and first ID only).
-- QA-133: what is left of it, and control characters from raw messages of other add-ons, would reach the edit box
-- and the clipboard: the separator of raw values and a lone "|" become "¦", the rest is dropped.
local function markup(s)
    if not s:find("[|%z\1-\8\11\12\14-\31\127]") then return s end -- nearly every text
    s=s:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|cn[%w_]+:",""):gsub("|r","")
    s=s:gsub("|H(%a+):(%-?%d*)[^|]*|h(.-)|h",function(kind,id,text)
        if id~="" then return text.."<"..kind..":"..id..">" end
        return text
    end)
    s=s:gsub("|T[^|]*|t",""):gsub("|A[^|]*|a","")
    -- a running number, stored as the moment it counts from or to (Journal/StateStream.lua, CLOCKS)
    s=s:gsub("\5([udUD])(%d+)",function(way,at)
        return (way:lower()=="u" and "since" or "until")..(way:lower()==way and "" or "_ms")..":"..at
    end)
    if s:find("[|%z\1-\8\11\12\14-\31\127]") then s=s:gsub("[|\31]","¦"):gsub("[%z\1-\8\11\12\14-\31\127]","") end
    return s
end
-- A Lua string can contain bytes from the client that are not valid UTF-8.
-- Repair only the copy sent to the clipboard. The recorded event stays byte-for-byte intact.
local function continuation(v) return v and v>=128 and v<=191 end
local function utf8Text(s)
    local parts,last,pos={},1,1
    while true do
        local first=s:find("[\128-\255]",pos)
        if not first then break end
        local lead,b,c,d=s:byte(first,first+3)
        local n
        if lead>=194 and lead<=223 and continuation(b) then n=2
        elseif lead>=224 and lead<=239 and continuation(b) and continuation(c)
            and (lead~=224 or b>=160) and (lead~=237 or b<=159) then n=3
        elseif lead>=240 and lead<=244 and continuation(b) and continuation(c) and continuation(d)
            and (lead~=240 or b>=144) and (lead~=244 or b<=143) then n=4 end
        if n then
            pos=first+n
        else
            parts[#parts+1]=s:sub(last,first-1)
            parts[#parts+1]="�"
            pos,last=first+1,first+1
        end
    end
    if last==1 then return s end
    parts[#parts+1]=s:sub(last)
    return table.concat(parts)
end

function X.cleanText(s)
    return utf8Text(markup(s))
end

local function escape(s,inList)
    if not s:find("[\\\t\r\n\128-\255%$%[%],]") then return s end -- nearly every text
    s=utf8Text(s):gsub("\\","\\\\"):gsub("\t","\\t"):gsub("\r",""):gsub("\n","\\n")
    if inList then s=s:gsub(",","\\,"):gsub("%]","\\]") end
    if s:sub(1,1)=="$" or s:sub(1,1)=="[" then s="\\"..s end
    return s
end
local function number(v)
    if v==math.floor(v) and v>-1e15 and v<1e15 then return string.format("%.0f",v) end -- R4-208: the game refuses %d beyond 2^31
    local s=string.format("%.6g",v)
    if tonumber(s)~=v then s=string.format("%.17g",v) end
    return s
end

local function newWriter(plain)
    local w={parts={},bytes=0,dict={},dictCount=0,seen={}}
    function w.add(s) w.parts[#w.parts+1]=s; w.bytes=w.bytes+#s end
    -- Repeated longer strings are defined once ($n=text) and referenced afterwards ($n).
    -- plain: no abbreviations, for records split over several parts
    function w.str(s,inList)
        s=markup(s)
        if #s>=8 and not plain then
            local id=w.dict[s]
            if id then return "$"..id end
            if w.seen[s] then
                w.dictCount=w.dictCount+1
                w.dict[s]=w.dictCount
                return "$"..w.dictCount.."="..escape(s,inList)
            end
            w.seen[s]=true
        end
        return escape(s,inList)
    end
    function w.value(v,inList)
        local t=type(v)
        if v==nil then return "" end
        if t=="boolean" then return v and "T" or "F" end
        if t=="number" then return number(v) end
        if t=="string" then return w.str(v,inList) end
        if t=="table" then
            local out={}
            for i=1,#v do out[i]=w.value(v[i],true) end
            return "["..table.concat(out,",").."]"
        end
        return ""
    end
    return w
end

local function iso(at) return (date or os.date)("%Y-%m-%d %H:%M:%S",at) end

local HELP={
    de={"OmniView-Export für KI-Auswertung. Aufbau: Kopfzeilen mit @, danach eine Zeile je Ereignis.",
        "@type <Kürzel> <Typ> <Name> : <Feld>(<Einheit>) … beschreibt die Spalten eines Kürzels.",
        "Ereigniszeile: <Kürzel> TAB <+Sekunden seit dem vorigen Ereignis> TAB <Feld 1> TAB <Feld 2> …",
        "@time setzt die absolute Zeit, @session und @actor wechseln Sitzung und Charakter.",
        "@actor im Kopf nennt die eigene, aufzeichnende Figur des Nutzers („ich“) mit Nummer, Name, Realm, Fraktion und Spieler-ID. Alle Zeilen nach „@actor <Nummer>“ stammen von dieser Figur.",
        "@sessioninfo nennt jede Sitzung (ein Einloggen): Figur, Einloggzeit und erste und letzte exportierte Zeile. Zwischen zwei Sitzungen war der Nutzer ausgeloggt oder auf einer anderen Figur. Diese Zeit fehlt nicht, es gab nichts aufzuzeichnen. Werte nur die Zeit innerhalb der Sitzungen als Spielzeit.",
        "Werte: leer = nicht vorhanden, T/F = ja/nein, [a,b] = Liste, $n=Text definiert eine Abkürzung, $n verwendet sie, ¦ trennt Werte in Rohmeldungen.",
        "Kupferbeträge: 10000 Kupfer = 1 Gold. <item:123> = Item-ID, <spell:123> = Zauber-ID.",
        "@coverage nennt deaktivierte Datentypen oder Chatkanäle ab diesem Zeitpunkt. optional=off heißt, dass nur Pflichtdaten aufgezeichnet wurden. Ziehe aus fehlenden Ereignissen keine Schlüsse.",
        "Ordne Name und Volk nur über dieselbe Spieler-ID (guid) zu. Bei verschiedenen Volknamen zur selben ID nenne die Abweichung. Wenn kein Volk erfasst ist, sage „unbekannt“. Namen, Klasse, Ausrüstung und benachbarte Zeilen sind kein Nachweis für das Volk.",
        "since:<Unix-Sekunden> und until:<Unix-Sekunden> in Antworten des Spiels: eine laufende Uhr. Ihr Wert zu einer Zeit ist diese Zeit minus since oder until minus diese Zeit (since_ms, until_ms: dasselbe in Millisekunden).",
        "Die letzte Zeile ist @end. Fehlt sie, wurde der Text beim Einfügen abgeschnitten: sag das dem Nutzer, bevor du auswertest.",
        "Aussehen: inspect.look und group.look nennen Volk und Geschlecht je guid. combat.player nennt Volk, Klasse und (ab 0.2.73) Geschlecht, einmal je Spieler und Sitzung; combat.presence nennt bei jeder Begegnung nur die guid. Frisur, Haarfarbe und Gesicht anderer Spieler gibt das Spiel Add-ons nicht; sie fehlen in jedem Export, auch eine Glatze ist daraus nicht zu erkennen. inspect.gear und chat.message verknüpfen die guid mit dem beobachteten Namen. In chat.message ist sender der Verfasser, nicht die eigene Figur aus @actor.",
        "Ausrüstung: inspect.gear ordnet slots[i] den getragenen Itemlinks links[i] zu. In inspect.look stehen gegebenenfalls eigene Quellen-IDs für die Erscheinung. Behandle sie getrennt von den Item-IDs der Ausrüstung."},
    en={"OmniView export for AI analysis. Layout: header lines start with @, then one line per event.",
        "@type <alias> <type> <name> : <field>(<unit>) … describes the columns of an alias.",
        "Event line: <alias> TAB <+seconds since the previous event> TAB <field 1> TAB <field 2> …",
        "@time sets the absolute time, @session and @actor switch session and character.",
        "@actor in the header names the user's own recording character (\"I\") with number, name, realm, faction and player GUID. All rows after \"@actor <number>\" were recorded by that character.",
        "@sessioninfo lists each session (one login): character, login time, first and last exported row. Between two sessions the user was logged out or on another character. That time is not missing data, there was nothing to record. Count only time inside sessions as play time.",
        "Values: empty = not present, T/F = yes/no, [a,b] = list, $n=text defines an abbreviation, $n uses it, ¦ separates values in raw messages.",
        "Copper amounts: 10000 copper = 1 gold. <item:123> = item ID, <spell:123> = spell ID.",
        "@coverage lists disabled event types or chat channels from that time. optional=off means only essential events were recorded. Do not draw conclusions from missing events.",
        "Match names and races by the same player GUID. If race values disagree for that GUID, report the discrepancy. If no race was recorded, say unknown. Names, classes, gear and adjacent rows do not establish race.",
        "since:<Unix seconds> and until:<Unix seconds> in answers of the game: a running clock; its value at any time is that time minus since, or until minus that time (since_ms, until_ms: the same in milliseconds).",
        "The last line is @end. If it is missing, the text was cut off when pasted: tell the user before you analyse.",
        "Appearance: inspect.look and group.look give race and sex per GUID. combat.player gives race, class and (since 0.2.73) sex, once per player and session; combat.presence only names the guid at each encounter. The game does not give add-ons the hairstyle, hair color or face of other players; no export contains them, so baldness cannot be told either. inspect.gear and chat.message link that GUID to an observed name. In chat.message, sender is the author, not the own character from @actor.",
        "Gear: inspect.gear pairs slots[i] with the worn item links in links[i]. inspect.look can record separate appearance source IDs. Keep them separate from worn item IDs."},
}

function X.shortenedLine(lang)
    return "@shortened "..(lang=="de" and "Der Export wurde auf einen passenden Teil des gewählten Zeitraums begrenzt (siehe period)."
        or "The export was fitted to part of the selected period (see period).")
end

function X.rawSize(v)
    if type(v)=="string" then return #v end
    if type(v)~="table" then return v==nil and 0 or 4 end
    local n=2
    for _,x in pairs(v) do n=n+1+X.rawSize(x) end
    return n
end

-- R4-155 (owner 18.12.2026: "was für skipped alter, wo ist da wieder die vollständigkeit"): a record may fill
-- a whole message except the room for the explanations. Larger records are split into pieces in the
-- multipart export and only left out of a single message (the page then points to parts).
X.HEAD_ROOM=4000
local function lineLimit(_,limit)
    return math.floor(math.max(limit*0.5,limit-X.HEAD_ROOM))
end

local function rowSize(store,row,pseudo)
    local drop=pseudo and X.DROP_FIELDS[row.type]
    local bytes=0
    for _,field in ipairs(store.schemas[row.type].fields) do
        local name=field.name
        if not (drop and drop[name]) and not (row.type=="journal.recording@1" and name=="off") then
            bytes=bytes+X.rawSize(row.fields[name])
        end
    end
    return bytes
end

local function inTimeOrder(a,b)
    return a.at<b.at or (a.at==b.at and a.seq<b.seq)
end

local function coverageLine(row,selected)
    local off={}
    for _,id in ipairs(type(row.fields.off)=="table" and row.fields.off or {}) do
        local kind=type(id)=="string" and id:match("^chat%.message:.+$") and "chat.message" or id
        if selected[kind] then off[#off+1]=id end
    end
    return (row.fields.all==false and " optional=off" or "").." off="..table.concat(off,",")..(type(row.fields.reason)=="string" and row.fields.reason:match(" precision:[%w%.=,]+") or "")
end
X.LOOK_TYPES={["combat.player"]=true,["combat.presence"]=true,["group.member"]=true,["group.look"]=true,["inspect.gear"]=true,["inspect.look"]=true}

-- Only emitted events contribute. Names and race observations are joined by GUID, never by row position.
local IDENTITY_ROWS={
    ["inspect.gear@1"]="name",["inspect.look@1"]="race",["group.member@1"]="name",
    ["group.look@1"]="race",["combat.player@1"]="name",["combat.player@2"]="name",["chat.message@1"]="sender",
}
local function noteIdentity(people,row)
    local field=IDENTITY_ROWS[row.type]
    if not field then return end
    local f=row.fields
    local guid,value=f.guid,f[field]
    if type(guid)~="string" or not guid:match("^Player%-%d+%-%x+$") or type(value)~="string" or value=="" then return end
    local person=people[guid]
    if not person then
        person={guid=guid}
        people[guid]=person
    end
    if f.race and f.race~="" then
        person.races=person.races or {}
        person.races[f.race]=true
        person.observed=row.observedAt
    end
    if field~="race" and (field=="sender" or not person.fromChat) then
        person.name,person.fromChat=value,field=="sender"
    end
end

-- R4-183: a player's details are stored once per session. Whoever was met before the chosen period would stand in the
-- export as a bare GUID; their details go into the header, as long as there is room.
local function metLines(met,described,p,lang,room)
    local known=ns.WorkspaceProvider and ns.WorkspaceProvider.state and ns.WorkspaceProvider.state.players or {}
    local list,left={},0
    for guid in pairs(met) do
        if not described[guid] then
            if known[guid] and known[guid].race then list[#list+1]=guid else left=left+1 end
        end
    end
    if #list==0 then return {},0 end
    table.sort(list)
    local lines={lang=="de" and "# @met: Spieler aus combat.presence, die schon vor diesem Zeitraum erfasst wurden: Spieler-ID, Name, Volk, Geschlecht (2 männlich, 3 weiblich), Klasse, Stufe."
        or "# @met: players of combat.presence recorded before this period: player GUID, name, race, sex (2 male, 3 female), class, level."}
    local note=lang=="de" and "# @met unvollständig: Für weitere %d Spieler war kein Platz. Ein kürzerer Zeitraum oder mehrere Teile nennen auch sie."
        or "# @met incomplete: no room for %d more players. A shorter period or several parts name them too."
    room=room-#lines[1]-#note-12
    if room<0 then return {},#list end
    for i,guid in ipairs(list) do
        local k=known[guid]
        local name=k.name
        if p then name=name and p.names[name] or "" end
        local line=table.concat({"@met",escape(markup(p and p.value("guid",guid,"inspect.look@1") or guid)),escape(markup(name or "")),
            escape(markup(k.race)),tostring(k.sex or ""),tostring(k.class or ""),tostring(k.level or "")},"\t")
        if #line+1>room then lines[#lines+1]=note:format(#list-i+1); break end
        room=room-#line-1
        lines[#lines+1]=line
    end
    return lines,left
end

-- R4-152: the export must say who "I" am and that time between logins is not missing data.
local function actorLines(store,order,p,lang)
    if #order==0 then return {} end
    local J=ns.ReloadedJournal
    local lines,seen={},{}
    lines[1]=lang=="de" and "# @actor: Nummer, Name, Realm, Fraktion, Spieler-ID der eigenen Figur."
        or "# @actor: number, name, realm, faction, player GUID of the own character."
    for _,info in ipairs(order) do
        local id=info.actor
        if id~=nil and not seen[id] then
            seen[id]=true
            local f=J and J.alias and J.alias[id]
            if not f and type(id)=="number" then
                local row=store:Get(id)
                f=row and row.type=="identity.actor@1" and row.fields
            end
            f=f or {}
            local name,realm,guid=f.name,f.realm,f.guid
            if p then
                name=name and (p.names[name] or p.value("name",name)) or nil
                realm=realm and p.realm(realm) or nil
                guid=guid and p.value("guid",guid,"inspect.look@1") or nil
            end
            lines[#lines+1]=table.concat({"@actor",tostring(id),escape(markup(name or "?")),escape(markup(realm or "")),
                escape(markup(f.faction or "")),escape(markup(guid or ""))},"\t")
        end
    end
    lines[#lines+1]=lang=="de" and "# @sessioninfo: Sitzung, Figur, Einloggzeit, erste und letzte exportierte Zeile."
        or "# @sessioninfo: session, character, login time, first and last exported row."
    for _,info in ipairs(order) do
        local login
        if type(info.id)=="number" then
            local row=store:Get(info.id)
            login=row and row.type=="session.started@1" and row.observedAt
        end
        lines[#lines+1]=table.concat({"@sessioninfo",tostring(info.id),tostring(info.actor),
            login and iso(login) or "?",iso(info.first),iso(info.last)},"\t")
    end
    return lines
end

local function playerLines(people,p)
    local ranked={}
    for _,person in pairs(people) do
        if person.name and person.races and (not p or p.names[person.name]) then ranked[#ranked+1]=person end
    end
    table.sort(ranked,function(a,b)
        if a.observed~=b.observed then return a.observed>b.observed end
        return a.guid<b.guid
    end)
    local lines={}
    for i=1,math.min(12,#ranked) do
        local person=ranked[i]
        local races={}
        for race in pairs(person.races) do races[#races+1]=race end
        table.sort(races)
        local guid,name=person.guid,person.name
        if p then
            guid=p.value("guid",guid,"inspect.look@1")
            name=p.names[name]
        end
        local line=table.concat({"@player",escape(markup(guid)),escape(markup(name)),
            escape(markup(table.concat(races," / ")))}, "\t")
        lines[#lines+1]=line
    end
    return lines
end

-- Milliseconds of one frame the export may use: more while the player looks at the page outside of combat.
local function frameMs()
    return type(InCombatLockdown)=="function" and not InCombatLockdown() and X.IDLE_MS or X.FRAME_MS
end
-- One frame of background work: with a clock until frameMs() is used up, otherwise a fixed row count.
local function frameBudget(async)
    local clock=async and type(debugprofilestop)=="function" and debugprofilestop
    if not clock then
        local left=X.BATCH
        return function() left=left-1; return left>=0 end
    end
    local begin,n,ms=clock(),0,frameMs()
    return function()
        n=n+1
        return n%16~=0 or clock()-begin<ms
    end
end

-- Packed journal segments cost 30 ms and more to open. Opens them over several frames instead:
-- ready(seq) is false while the segment of this row is still being opened.
local function segmentGate(store,async)
    local clock=async and store.NeedsDecode and type(debugprofilestop)=="function" and debugprofilestop
    local opener,deadline
    return function(seq)
        if not clock then return true end
        if not opener then
            if not store:NeedsDecode(seq) then return true end
            opener=coroutine.create(function()
                store:Prefetch(seq,function() if clock()>=deadline then coroutine.yield() end end)
            end)
        end
        deadline=clock()+frameMs()
        local ok,err=coroutine.resume(opener)
        if not ok then
            opener=nil
            if store.archive then return true end -- a damaged archive segment: its rows count as missing
            error(err,0)
        end
        if coroutine.status(opener)~="dead" then return false end
        opener=nil
        -- an archived row may need a second segment (the bulky part of raw rows)
        return not (store.archive and store:NeedsDecode(seq))
    end
end

-- Uses the same encoder for measuring a candidate and writing the final export.
-- Without sync the work is spread over frames with C_Timer.
function X.run(options)
    options=options or {}
    local J=ns.ReloadedJournal
    local store=J and J.store
    if not store then return nil,"journal" end
    store=X.reader(store)
    if X.running or (X.fitting and not options.window) then return nil,"running" end
    local s=X.settings()
    local lang=options.lang or (ns.Locale and ns.Locale.lang()) or "de"
    local fit=options.window
    local from,to=X.period()
    local now=options.now or time()
    local lo,hi=fit and fit.lo or from,fit and fit.hi or math.min(to or now,now)
    local fromSeq,toSeq=fit and fit.fromSeq,fit and fit.toSeq
    local limit=options.limit or X.BYTE_LIMIT
    local profile=X.profile()
    local maxLine=options.maxLine or lineLimit(profile,limit)
    -- R4-154: parts of one export share their column aliases; each alias is explained once, where it first appears
    local shared=options.types
    local used,usedOrder={},{}
    local selected=options.selected or X.selection()
    local omitted,counts={},{}
    local pseudo=s.pseudonymize==true
    local p=options.names or (pseudo and newPseudonyms(lang) or nil)
    if options.names and not options.keepAliases then
        p.guids,p.targets,p.realms={},{},{}
        p.count.guid,p.count.target,p.count.realm=0,0,0
    end
    local w=newWriter()
    local body={}
    local aliases,aliasCount,typeLines={},0,{}
    local rows,lastAt,session,actor=0,nil,nil,nil
    local coverage,people={},{}
    local met,described={},{}
    local sessions,sessionOrder={},{}
    local only=options.sessions or X.sessions()
    local priorCoverage
    local first,last
    local candidates=options.candidates
    local seq,stop=0,candidates and #candidates or store.size
    local phase=pseudo and not candidates and "names" or "rows"
    local bodyBytes=0
    X.running=true

    local function visible(n) return n>store.base or store.pinned[n] or (store.archive and store.holds(n)) end
    local function inRange(at,index)
        if not at or at>hi or (at==hi and toSeq and index>toSeq) then return false end
        return not lo or at>lo or (at==lo and (not fromSeq or index>=fromSeq))
    end
    local function typeLine(key,a)
        local entry=K.entry(key)
        local cols={}
        for _,f in ipairs(store.schemas[key].fields) do
            local meta=profile~="compact" and K.field(key,f.name)
            if not (pseudo and X.DROP_FIELDS[key] and X.DROP_FIELDS[key][f.name]) then
                cols[#cols+1]=f.name..(meta and "("..(lang=="de" and meta[1] or meta[2])..")" or "")
            end
        end
        return "@type "..a.." "..key.." "..(entry and (lang=="de" and entry.de or entry.en) or key).." : "..table.concat(cols," ")
    end
    local function alias(key)
        if shared then
            local a=shared.map[key]
            if not a then
                shared.n=shared.n+1
                a="t"..shared.n
                shared.map[key]=a
            end
            if not used[key] then used[key]=true; usedOrder[#usedOrder+1]=key end
            return a
        end
        local a=aliases[key]
        if a then return a end
        aliasCount=aliasCount+1
        a="t"..aliasCount
        aliases[key]=a
        typeLines[#typeLines+1]=typeLine(key,a)
        return a
    end
    local lineBytes=0
    local function put(line) body[#body+1]=line; lineBytes=lineBytes+#line+1 end
    local function lineOf(row,delta,writer)
        local key=row.type
        local out={alias(key),delta}
        local drop=pseudo and X.DROP_FIELDS[key]
        for _,f in ipairs(store.schemas[key].fields) do
            if not (drop and drop[f.name]) then
                local v=row.fields[f.name]
                -- @coverage already says this
                if key=="journal.recording@1" and f.name=="off" then v=nil end
                if p and f.name=="sender" and type(row.fields.channel)=="string" and row.fields.channel:find("^monster") then
                    -- speakers of creature lines are creatures, even if a player carries the same name
                elseif p then
                    v=p.value(f.name,v,key)
                    if key=="game.notice@2" and f.name=="values" and type(v)=="table" then
                        for _,i in ipairs(X.NOTICE_NAMES[row.fields.format] or {}) do
                            if type(v[i])=="string" then v[i]=p.names[v[i]] or v[i] end
                        end
                    end
                end
                out[#out+1]=writer.value(v)
            end
        end
        while #out>2 and out[#out]=="" do out[#out]=nil end
        return table.concat(out,"\t")
    end
    -- R4-155: piece k of a record too large for one part. Every piece builds the same full line (no
    -- abbreviations, +0 after its own @time) and cuts it at the same UTF-8 safe places.
    local function pieceOf(row,c)
        local line=lineOf(row,"+0",newWriter(true))
        local from,to=1,0
        for k=1,c.piece do
            from=to+1
            -- the last planned piece takes the rest, so an estimate that was too low loses nothing
            to=(c.pieces and k==c.pieces) and #line or math.min(#line,to+c.chunk)
            -- cut after a space or tab when one is near, so no word is split; else at a UTF-8 boundary
            if to<#line then
                local floor=to-math.floor(c.chunk/5)
                local at=to
                while at>floor and at>from and not line:sub(at,at):find("[ \t]") do at=at-1 end
                if at>floor and at>from then to=at end
            end
            while to<#line and to>=from do
                local b=line:byte(to+1)
                if b<128 or b>=192 then break end
                to=to-1
            end
        end
        if from>#line then return nil end
        return "@cont "..c.seq.." "..c.piece..(to>=#line and " end" or "").."\t"..line:sub(from,to)
    end
    local function emitRow(row,c)
        local key=row.type
        local at=row.observedAt
        local piece=c and c.piece
        if piece and piece>1 then
            local text=pieceOf(row,c)
            if text then put(text); bodyBytes=bodyBytes+#text+1 end
            return
        end
        if not piece and rowSize(store,row,pseudo)>maxLine then
            local kind=K.kind(key)
            omitted[kind]=(omitted[kind] or 0)+1
            return
        end
        local newSession=row.session~=session
        if newSession then
            session=row.session
            put("@session "..tostring(session))
        end
        local who=ns.ReloadedJournal and ns.ReloadedJournal.Character and ns.ReloadedJournal:Character(row.actor) or row.actor
        if who~=actor then
            actor=who
            put("@actor "..tostring(actor))
        end
        local info=sessions[session]
        if not info then
            info={id=session,actor=actor,first=at}
            sessions[session]=info
            sessionOrder[#sessionOrder+1]=info
        end
        info.last,info.actor=at,actor
        -- a new login always restates the clock, so the gap before it reads as logged out
        if piece or newSession or not lastAt or at<lastAt or at-lastAt>3600 then
            put("@time "..iso(at))
            lastAt=at
        end
        local line=piece and pieceOf(row,c) or lineOf(row,"+"..number(at-lastAt),w)
        lastAt=at
        put(line)
        noteIdentity(people,row)
        if key=="combat.presence@1" then met[row.fields.guid]=true
        elseif key=="combat.player@1" or key=="combat.player@2" then described[row.fields.guid]=true end
        bodyBytes=bodyBytes+#line+1
        rows=rows+1
        local kind=K.kind(key)
        counts[kind]=(counts[kind] or 0)+1
        first=first or at
        last=at
    end

    local function finish()
        if bodyBytes>limit+(options.slack or 0) then return nil,"too-large" end
        local head={X.FORMAT}
        -- the last two lines explain the look of group members and are only useful with such rows
        local help=HELP[lang] or HELP.en
        if shared then
            -- only types new in this part; earlier parts already defined the others
            local keys={}
            for _,key in ipairs(usedOrder) do if not shared.used[key] then keys[#keys+1]=key end end
            table.sort(keys,function(a,b) return tonumber(shared.map[a]:sub(2))<tonumber(shared.map[b]:sub(2)) end)
            typeLines,aliases,aliasCount={},{},#keys
            for _,key in ipairs(keys) do
                aliases[key]=shared.map[key]
                typeLines[#typeLines+1]=typeLine(key,shared.map[key])
            end
            -- @meta counts the types this part uses, also those defined in earlier parts
            aliasCount=#usedOrder
        end
        local looks=false
        for key in pairs(aliases) do looks=looks or X.LOOK_TYPES[K.kind(key)]==true end
        if not options.brief then
            for i,line in ipairs(help) do if looks or i<=#help-2 then head[#head+1]="# "..line end end
            if shared then
                head[#head+1]=lang=="de"
                    and "# @cont <seq> <Nummer> [end] TAB <Text>: Stück eines Eintrags, der für einen Teil zu groß ist. Hänge die Texte gleicher <seq> in Nummernfolge lückenlos aneinander (auch über Teile hinweg); das Ergebnis ist eine normale Ereigniszeile und zählt als ein Ereignis. „end“ markiert das letzte Stück. Der Schnitt liegt an einem Leerzeichen und ist kein Datenverlust."
                    or "# @cont <seq> <number> [end] TAB <text>: piece of a record too large for one part. Join the texts of the same <seq> in number order (also across parts); the result is one normal event line and counts as one event. \"end\" marks the last piece. The cut lies at a space and loses no data."
            end
        end
        local queries=aliases["state.raw@1"]
        for key in pairs(aliases) do queries=queries or key:find("^query%.") end
        if queries and not options.brief then
            head[#head+1]=lang=="de"
                and "# state.raw und query.* mit reason „same:<Abfrage>@<seq>“ und leeren values: Die Antwort ist genau die letzte frühere Antwort der genannten Abfrage (Zeile mit diesem name); sie wurde nur einmal gespeichert. Die seq ist die interne Nummer dieses Eintrags."
                or "# state.raw and query.* with reason \"same:<query>@<seq>\" and empty values: the answer is exactly the latest earlier answer of that query (the row with this name); it was stored once. The seq is that record's internal number."
        end
        if aliases["combat.damagemeter@2"] and not options.brief then
            head[#head+1]=lang=="de"
                and "# combat.damagemeter@2: Antwort des Schadensmessers als Einzelmengen. name = Abfrage[Kampf oder Sitzungsart, Messart, Teilnehmer]. keys = feste Teile der Einträge (Zauber, Kreatur, Spieler), \\2 steht für eine Zahl; \\4r.i = fester Teil i aus der Zeile from[r]. base = Zeile, deren Stand hier geändert wird; ihre Nummerierung läuft weiter. data = „Nummer:totalAmount,übrige Zahlen in der Reihenfolge des festen Teils“, nur Geändertes; 0 = Werte um die Liste. Leer heißt: amountPerSecond = totalAmount/seconds, amount = totalAmount, sonst 0; um die Liste maxAmount = größte, totalAmount = Summe, durationSeconds = seconds."
                or "# combat.damagemeter@2: answer of the damage meter as single amounts. name = query[fight or session type, meter type, participant]. keys = fixed parts of the entries (spell, creature, player), \\2 stands for a number; \\4r.i = fixed part i of row from[r]. base = row whose state is changed here; its numbering goes on. data = \"number:totalAmount,other numbers in the order of the fixed part\", only what changed; 0 = values around the list. Empty means: amountPerSecond = totalAmount/seconds, amount = totalAmount, else 0; around the list maxAmount = largest, totalAmount = sum, durationSeconds = seconds."
        end
        local version=ns.constants and ns.constants.VERSION or "?"
        head[#head+1]="@meta addon="..tostring(version).." created="..iso(options.now or time())
            .." profile="..profile.." period="..iso(lo or first or hi).."…"..iso(hi)
            .." rows="..rows.." types="..aliasCount.." pseudonymized="..(pseudo and "yes" or "no")
        if fit and fit.cut then head[#head+1]=X.shortenedLine(lang) end
        if store.base>0 then
            head[#head+1]="@archived "..store.base.." "..(lang=="de"
                and "ältere Ereignisse sind vom Companion archiviert und nur über dessen Export enthalten"
                or "older events are archived by the Companion and only included in its export")
        end
        if store.archive then
            head[#head+1]="@archive missing="..store.lost.." "..(lang=="de"
                and "gewählte Sitzungen aus dem Archiv im Spiel geladen. Laufwege können dort weniger Punkte haben und ohne Blickrichtung, Leben und Energie sein. missing = Einträge dieser Sitzungen, die nur noch der Companion hat."
                or "chosen sessions were loaded from the archive in the game. Movement there may have fewer points and no facing, health and power. missing = records of these sessions that only the Companion still has.")
        end
        local left,skipped={},0
        for kind,n in pairs(omitted) do
            left[#left+1]=kind.."="..n
            skipped=skipped+n
        end
        table.sort(left)
        if #left>0 then
            head[#head+1]="@omitted "..table.concat(left,",").." "..(lang=="de" and "(Größenlimit pro Datensatz im Textexport)"
                or "(text export size limit per record)")
        end
        table.sort(coverage,inTimeOrder)
        if priorCoverage then table.insert(coverage,1,priorCoverage) end
        local coarse,said
        for _,c in ipairs(coverage) do
            -- R4-185: explained only where somebody chose it; it would cost every other export the room
            if c.line:find(" precision:",1,true) and not coarse then
                coarse=true
                head[#head+1]=lang=="de" and "# precision in @coverage nennt gröbere Einstellungen des Spielers (Positionen, Begegnungen, Abfragen je Thema): Dort fehlen Zwischenstände."
                    or "# precision in @coverage names coarser settings of the player (positions, encounters, queries per topic): values in between are missing there."
            end
            if c.line~=said then head[#head+1]="@coverage "..iso(c.at)..c.line; said=c.line end
        end
        for _,line in ipairs(actorLines(store,sessionOrder,p,lang)) do
            if not (options.brief and line:sub(1,2)=="# ") then head[#head+1]=line end
        end
        -- R4-159 (owner 18.12.2026): "dann sagt die KI mir … was ich noch für topics in omniview einzeln
        -- nachimportieren soll": what else holds data in this period, by topic, with count and size
        if options.index and not options.brief then
            local byTopic,order={},{}
            for kind,e in pairs(options.index) do
                local id=X.topicOf(kind) or "technical"
                if not byTopic[id] then byTopic[id]={}; end
                local entry=K.types[kind]
                byTopic[id][#byTopic[id]+1]={name=entry and (lang=="de" and entry.de or entry.en) or kind,n=e.n,kb=math.max(1,math.floor(e.b/1000+0.5))}
            end
            for _,id in ipairs(X.TOPICS) do if byTopic[id] then order[#order+1]=id end end
            if #order>0 then
                head[#head+1]=lang=="de"
                    and "# @index <Thema> TAB <Quelle (Einträge, Größe)>, …: Daten im gewählten Zeitraum (dem ganzen, auch wenn dieser Export gekürzt ist), die NICHT in diesem Export stehen, geordnet nach den Themen in OmniView. Erfinde keine Inhalte daraus. Braucht eine Frage diese Daten, sag dem Nutzer genau: In OmniView links „KI-Export“ öffnen, das Thema anhaken oder die Quelle über „Quellen suchen“ einzeln anhaken, denselben Zeitraum wählen, bei Bedarf „In mehrere Teile aufteilen“, exportieren und hier einfügen. Schätze aus der Größe, wie viele Nachrichten das werden (etwa 20–35 KB je Nachricht im Gastchat)."
                    or "# @index <topic> TAB <source (entries, size)>, …: data of the chosen period (all of it, even if this export is shortened) that is NOT in this export, sorted by the topics in OmniView. Do not invent its content. If a question needs it, tell the user exactly: in OmniView open \"AI export\" on the left, tick the topic or tick the source alone via \"Search sources\", choose the same period, use \"Split into multiple parts\" if needed, export and paste it here. Estimate the number of messages from the size (about 20–35 KB per message in a guest chat)."
                for _,id in ipairs(order) do
                    local list=byTopic[id]
                    table.sort(list,function(a,b) if a.kb~=b.kb then return a.kb>b.kb end return a.name<b.name end)
                    local cells={}
                    for i,e in ipairs(list) do cells[i]=e.name.." ("..e.n..", "..e.kb.." KB)" end
                    local names=X.TOPIC_NAMES[id]
                    head[#head+1]="@index\t"..(lang=="de" and names[1] or names[2]).."\t"..table.concat(cells,", ")
                end
            end
        end
        local players=playerLines(people,p)
        -- the player list is data of this part; only its explanation stays in part 1
        if #players>0 and not options.brief then
            head[#head+1]=lang=="de" and "# @player: Spieler-ID, beobachteter Name, beobachtetes Volk (bei mehreren Werten mit /)."
                or "# @player: player GUID, observed name, observed race (multiple observations separated by /)."
        end
        for _,line in ipairs(players) do head[#head+1]=line end
        local top=table.concat(head,"\n").."\n"..(#typeLines>0 and table.concat(typeLines,"\n").."\n" or "").."@data\n"
        if options.measureOnly then
            -- only the size counts here; joining up to 4 MB for every try cost a 45 ms frame
            local size=#top+math.max(0,lineBytes-1)+6
            if size>limit then return nil,"too-large",size end
            local info={rows=rows,bytes=size,types=aliasCount,from=first,to=last,pseudonymized=pseudo,dictionary=w.dictCount}
            return nil,info
        end
        if selected["combat.player"] then
            local extra=metLines(met,described,p,lang,limit-#top-lineBytes-8)
            if #extra>0 then top=top:sub(1,-7)..table.concat(extra,"\n").."\n@data\n" end
        end
        local text=top..table.concat(body,"\n").."\n@end\n"
        if #text>limit then return nil,"too-large",#text end
        local info={rows=rows,bytes=#text,types=aliasCount,from=first,to=last,pseudonymized=pseudo,
            dictionary=w.dictCount,skipped=skipped,omitted=omitted,counts=counts,used=used}
        if ns.Diag and not options.quiet then
            ns.Diag.info("export","AI export rows=%d bytes=%d profile=%s pseudonymized=%s",rows,#text,profile,tostring(pseudo))
        end
        return text,info
    end

    local function fail(reason,bytes)
        X.running=false
        if options.onError then options.onError(reason,bytes) end
        return nil,reason
    end
    local function complete()
        local ok,output,info,bytes=pcall(finish)
        if not ok then return fail(output) end
        if type(info)=="string" then return fail(info,bytes) end
        X.running=false
        if options.onDone then options.onDone(output,info) end
        return output,info
    end

    local ready=segmentGate(store,not options.sync)
    local function step()
        if options.cancelled and options.cancelled() then return true,"changed" end
        local more=frameBudget(not options.sync)
        while more() do
            seq=seq+1
            if seq>stop then
                if phase=="names" then phase="rows"; seq=0
                else return true end
            elseif candidates or visible(seq) then
                local c=candidates and candidates[seq]
                local row
                local index=c and c.seq or seq
                if not c or (c.at>=lo and c.at<=hi) or c.coverage then
                    if not ready(index) then seq=seq-1; return false end
                    row=store:Get(index)
                end
                if row then
                    if phase=="names" then
                        collect(p,row)
                    else
                        local inside=inRange(row.observedAt,index)
                        if row.type=="journal.recording@1" and row.observedAt then
                            local at=row.observedAt
                            if inside or (lo and at<=lo) then
                                local setting={at=at,seq=index,line=coverageLine(row,selected)}
                                if inside then coverage[#coverage+1]=setting
                                elseif not priorCoverage or inTimeOrder(priorCoverage,setting) then priorCoverage=setting end
                            end
                        end
                        local kind=K.kind(row.type)
                        if inside and selected[kind] and (not only or only[row.session]) then
                            emitRow(row,c)
                            if bodyBytes>limit+(options.slack or 0) then return true end
                        end
                    end
                end
            end
        end
        return false
    end

    if options.sync or not (C_Timer and C_Timer.After) then
        local ok,err=pcall(function()
            local done,reason=step()
            while not done do done,reason=step() end
            return reason
        end)
        if not ok or err then return fail(err) end
        return complete()
    end
    local function tick()
        local ok,done,reason=pcall(step)
        if not ok then fail(done)
        elseif reason then fail(reason)
        elseif done then complete()
        else C_Timer.After(0,tick) end
    end
    C_Timer.After(0,tick)
    return true
end

-- Check the whole selection first. Only the explicit optimize action searches subperiods.
-- R4-208: how long a value is as text, without building it (only plans the parts; the encoder decides)
local function textSize(v)
    local t=type(v)
    if t=="number" then
        if v~=math.floor(v) then return 8 end
        local n=v<0 and 2 or 1
        v=math.abs(v)
        while v>=10 and n<17 do v=v/10; n=n+1 end
        return n
    end
    if t=="string" then
        if v:find("[|\\\t\n\1-\31]") then return #escape(markup(v)) end
        return #v
    end
    if t=="boolean" then return 1 end
    if t~="table" then return 0 end
    local n=1
    for i=1,#v do n=n+1+textSize(v[i]) end
    return math.max(2,n)
end
-- What a row weighs does not depend on the choice: measured once while the export page is open, so ticking a topic or
-- another period counts again in an instant. Rows never change; new ones are simply added.
local scan
function X.forgetScan() scan=nil end
local function scanOf(store,key)
    if not scan or scan.key~=key then scan={key=key,at={},type={},session={},weight={},raw={}} end
    return scan
end
-- Stops a running calculation (the page then counts again from what is already known).
function X.cancel()
    selectionRevision,X.lastFit=selectionRevision+1,nil
end
-- full: also write the parts of a very large choice; without it only their number is given (fit.estimate)
function X.prepare(now,onDone,limit,optimize,multipart,full)
    if X.running or X.fitting then return nil,"running" end
    local live=ns.ReloadedJournal and ns.ReloadedJournal.store
    if not live then return nil,"journal" end
    -- data add-ons must not be opened in combat
    if X.archivedChosen()>0 and type(InCombatLockdown)=="function" and InCombatLockdown() then return nil,"combat" end
    local store=X.reader(live,true)
    now=now or time()
    local s=X.settings()
    X.lastFit=nil
    local profile,pseudo=X.profile(),s.pseudonymize
    local wanted=multipart and X.partCount() or nil
    local selected=X.selection()
    local statsReady=ns.JournalStats and ns.JournalStats.ready
    local revision=selectionRevision
    local from,to=X.period()
    local only=X.sessions()
    local explicit=to~=nil
    to=math.min(to or now,now)
    local lang=ns.Locale and ns.Locale.lang() or "de"
    limit=limit or X.BYTE_LIMIT
    local maxLine=lineLimit(profile,limit)
    local partNote=lang=="de"
        and "# Mehrteiliger Export. Zähle jeden Teil nur einmal. Nutze pro Teil dieselbe Auswertung und führe die Zwischenergebnisse nach dem letzten Teil zusammen. Fehlt @end, bitte um erneutes Einfügen."
        or "# Multipart export. Count each part once. Use the same analysis for each part and combine the intermediate results after the last part. If @end is missing, ask for that part again."
    local laterNote=lang=="de"
        and "# Teil %d von %d, nur Daten. Die Erklärungen stehen in Teil 1; Kürzel (@type) aus früheren Teilen gelten weiter."
        or "# Part %d of %d, data only. The explanations are in part 1; aliases (@type) from earlier parts still apply."
    local partLimit=limit-#partNote-100
    local names=pseudo and newPseudonyms(lang) or nil
    local timeline,settings={},{}
    -- R4-159: sources with data in the period that are not chosen, for the table of contents
    local inventory,kinds={},{}
    local seq,stop,base=0,store.size,store.base
    local async=onDone and C_Timer and C_Timer.After
    local ready=segmentGate(store,async)
    local result,reason
    X.fitting=true
    X.progress={phase="count",done=0,total=1}
    if store.archive then
        store.oldCache,ns.WorkspaceHistory.CACHE=ns.WorkspaceHistory.CACHE,X.ARCHIVE_CACHE
    end

    local function done(window,err)
        if store.archive then
            local H=ns.WorkspaceHistory
            H.CACHE=store.oldCache or H.CACHE
            H.forget()
            if window then window.archive,window.lost=true,store.lost end
        end
        X.fitting,X.progress=false,nil
        X.lastFit=window
        result,reason=window,err
        if onDone then onDone(window,err) end
    end
    local function changed()
        return not ns.ReloadedJournal or ns.ReloadedJournal.store~=live or live.base~=base or live.size<stop
            or (ns.JournalStats and ns.JournalStats.ready)~=statsReady
            or selectionRevision~=revision or X.profile()~=profile or s.pseudonymize~=pseudo or (ns.Locale and ns.Locale.lang()~=lang)
    end
    local function weight(row)
        if not multipart and rowSize(store,row,pseudo)>maxLine then return 0 end
        local drop=pseudo and X.DROP_FIELDS[row.type]
        local bytes,tail=8,0
        for _,field in ipairs(store.schemas[row.type].fields) do
            local name=field.name
            if not (drop and drop[name]) then
                local value=row.fields[name]
                if row.type=="journal.recording@1" and name=="off" then value=nil end
                local size=textSize(value)
                if size==0 then tail=tail+1 else bytes,tail=bytes+tail+size+1,0 end
            end
        end
        return bytes
    end
    local function firstAtOrAfter(list,at,seq)
        local a,b=1,#list+1
        while a<b do
            local m=math.floor((a+b)/2)
            local item=list[m]
            if item.at<at or (item.at==at and seq and item.seq<seq) then a=m+1 else b=m end
        end
        return a
    end
    local function encode(window,callback,extra)
        if changed() then done(nil,"changed"); return end
        local candidates={}
        if window.units then
            for _,unit in ipairs(window.units) do candidates[#candidates+1]=unit end
        else
            local first=firstAtOrAfter(timeline,window.lo,window.fromSeq)
            local after=window.toSeq and firstAtOrAfter(timeline,window.hi,window.toSeq+1) or firstAtOrAfter(timeline,window.hi+1)
            for i=first,after-1 do
                candidates[#candidates+1]=timeline[i]
            end
        end
        local start=firstAtOrAfter(settings,window.lo,window.fromSeq)
        local stop=window.toSeq and firstAtOrAfter(settings,window.hi,window.toSeq+1) or firstAtOrAfter(settings,window.hi+1)
        -- Only recording changes can supply context from before the chosen period.
        for i=math.max(1,start-1),stop-1 do
            local item=settings[i]
            if i<start or not selected["journal.recording"] then
                candidates[#candidates+1]=item
            end
        end
        table.sort(candidates,function(a,b) return a.seq<b.seq or (a.seq==b.seq and (a.piece or 0)<(b.piece or 0)) end)
        X.run({now=now,lang=lang,sync=not async,window=window,sessions=only,limit=multipart and partLimit or limit,index=inventory,
            maxLine=maxLine,names=names,keepAliases=multipart,quiet=multipart,candidates=candidates,selected=selected,cancelled=changed,
            types=extra and extra.types,brief=extra and extra.brief,
            onDone=function(output,info)
                if changed() then done(nil,"changed"); return end
                if info.rows==0 and not multipart then callback(nil,info.skipped>0 and "too-large" or "empty"); return end
                window.rows,window.bytes,window.skipped,window.counts=info.rows,info.bytes,info.skipped,info.counts
                window.omitted,window.used=info.omitted,info.used
                window.output=output
                callback(window)
            end,
            onError=function(err) if changed() then done(nil,"changed") else callback(nil,err) end end})
    end
    -- R4-154 (owner 18.12.2026): explanations once, the other parts only data; the number of parts may be chosen.
    -- Part 1 carries the explanations, later parts only the column types that are new in them. With a chosen
    -- number the rows are spread evenly; when the parts cannot hold all, the oldest rows stay out (the newest
    -- matter most, part 1 says @shortened) and the split starts again further on.
    local function split(whole)
        -- R4-155: records larger than a piece become several units with the same row; nothing is left out
        local chunk=math.max(800,math.floor((partLimit-X.HEAD_ROOM)*0.9))
        local units,events={},timeline
        for _,event in ipairs(timeline) do
            if event.bytes>chunk then
                local n=math.ceil(event.bytes*1.3/chunk)+1
                for k=1,n do
                    units[#units+1]={at=event.at,seq=event.seq,session=event.session,bytes=chunk,piece=k,pieces=n,chunk=chunk,whole=event.bytes}
                end
            else
                units[#units+1]=event
            end
        end
        local timeline=units
        local total=#timeline
        local cap=math.max(1,partLimit-1600)
        local weights={[0]=0}
        for i,event in ipairs(timeline) do weights[i]=weights[i-1]+event.bytes end
        -- R4-208: thousands of parts were written only to show their number
        local about=math.ceil(weights[total]/(partLimit*0.93))
        if not wanted and not full and about>X.BUILD_NOW then
            whole.estimate,whole.rows,whole.bytes,whole.skipped,whole.omitted=about,#events,weights[total],0,{}
            whole.counts=kinds
            done(whole)
            return
        end
        X.progress={phase="build",done=0,total=math.max(1,wanted and math.min(wanted*cap,weights[total]) or weights[total])}
        -- A record that does not fit although it was measured: smaller pieces, or one more piece at its end.
        local function resplit(i)
            local u=timeline[i]
            local fresh={}
            local last=i
            if not u.piece or u.piece==1 then
                local size,c=u.whole or u.bytes,u.chunk and math.floor(u.chunk/2) or chunk
                if c<400 then return false end
                while timeline[last+1] and timeline[last+1].seq==u.seq do last=last+1 end
                local n=math.ceil(size*1.3/c)+1
                for k=1,n do fresh[k]={at=u.at,seq=u.seq,session=u.session,bytes=c,piece=k,pieces=n,chunk=c,whole=size} end
            elseif u.piece==u.pieces then
                for k=u.piece,u.piece+1 do
                    fresh[#fresh+1]={at=u.at,seq=u.seq,session=u.session,bytes=u.chunk,piece=k,pieces=u.piece+1,chunk=u.chunk,whole=u.whole}
                end
            else return false end
            local rest={}
            for k=last+1,total do rest[#rest+1]=timeline[k] end
            for k,v in ipairs(fresh) do timeline[i+k-1]=v end
            for k,v in ipairs(rest) do timeline[i+#fresh+k-1]=v end
            for k=i+#fresh+#rest,total do timeline[k]=nil end
            total=i+#fresh+#rest-1
            for k=i,total do weights[k]=weights[k-1]+timeline[k].bytes end
            return true
        end
        local start,attempt=1,0
        local keepStart=X.partsFrom()=="start"
        if wanted and not keepStart and weights[total]>wanted*cap*0.95 then
            local keep=wanted*cap*0.9
            start=total
            while start>1 and weights[total]-weights[start-2]<=keep do start=start-1 end
        end
        local parts,counts,omitted,types,left,rows,skipped,bytes
        local function reset()
            parts,counts,omitted={},{},{}
            types={map={},n=0,used={}}
            left,rows,skipped,bytes=start,0,0,0
        end
        reset()
        local function finishParts()
            if rows==0 then done(nil,skipped>0 and "too-large" or "empty"); return end
            multipartSerial=multipartSerial+1
            for i,part in ipairs(parts) do
                if #parts>1 then
                    local note=i==1 and partNote or laterNote:format(i,#parts)
                    local insert=string.format("@part %d/%d batch=%d-%d\n",i,#parts,now,multipartSerial)..note.."\n"
                    local first=assert(part.output:find("\n",1,true))
                    part.output=part.output:sub(1,first)..insert..part.output:sub(first+1)
                end
                part.bytes=#part.output
                bytes=bytes+part.bytes
            end
            whole.parts,whole.rows,whole.skipped,whole.bytes,whole.counts=parts,rows,skipped,bytes,counts
            whole.omitted=omitted
            if start>1 then
                -- the chosen number was too small: about this many parts would hold the whole period
                local held=weights[total]-weights[start-1]
                whole.cut,whole.lo=true,parts[1].lo
                whole.needed=#parts+math.ceil(weights[start-1]/math.max(1,held/#parts))
            elseif left<=total then
                -- keep the start: the newest rows stay out, part 1 says so afterwards
                local held=weights[left-1]
                whole.cut,whole.hi=true,parts[#parts].hi
                whole.needed=#parts+math.ceil((weights[total]-weights[left-1])/math.max(1,held/#parts))
                local first=parts[1]
                local meta=first.output:find("\n@meta [^\n]*\n")
                if meta then
                    local stop=first.output:find("\n",meta+1,true)
                    first.output=first.output:sub(1,stop)..X.shortenedLine(lang).."\n"..first.output:sub(stop+1)
                    bytes=bytes-first.bytes+#first.output
                    first.bytes=#first.output
                    whole.bytes=bytes
                end
            end
            if ns.Diag then ns.Diag.info("export","AI export parts=%d rows=%d bytes=%d profile=%s",#parts,rows,bytes,profile) end
            done(whole)
        end
        local nextPart
        local function evenBudget()
            local leftParts=wanted and wanted-#parts
            local budget=cap
            if leftParts then budget=math.min(cap,math.ceil((weights[total]-weights[left-1])/leftParts)) end
            return budget
        end
        local function reach(budget)
            local right=left
            while right<total and weights[right+1]-weights[left-1]<=budget do right=right+1 end
            return right
        end
        -- bytes of data per estimated weight, and the room a part has for data
        local function rate(part,right)
            local measured=weights[right]-weights[left-1]
            local body=part.output:find("\n@data\n",1,true)
            local data=body and #part.output-body-6 or part.bytes
            return measured,data,body
        end
        local try
        local function accept(part,right,opening)
            parts[#parts+1]=part
            rows,skipped=rows+part.rows,skipped+part.skipped
            for kind,n in pairs(part.counts) do counts[kind]=(counts[kind] or 0)+n end
            for kind,n in pairs(part.omitted) do omitted[kind]=(omitted[kind] or 0)+n end
            for key in pairs(part.used or {}) do types.used[key]=true end
            -- Calibrate the next guess from the bytes that actually reached the encoder.
            -- Only the data lines count: part 1 also holds the explanations, later parts a short head.
            local measured,data,body=rate(part,right)
            local head=(not opening and body) and body+150 or 700
            if measured>0 and data>0 and right<total then
                local target=measured*(partLimit*0.97-head)/data
                cap=math.floor(math.max(cap*0.6,math.min(cap*2,target)))
            end
            left=right+1
            if X.progress then X.progress.done=weights[right]-weights[start-1] end
            if async then async(0,nextPart) end
        end
        -- fallback: a smaller part 1 that already fits, kept if the measured larger one does not
        try=function(right,fallback)
            local first,tail=timeline[left],timeline[right]
            local opening=#parts==0
            local list={}
            for i=left,right do list[#list+1]=timeline[i] end
            local window={lo=first.at,hi=tail.at,fromSeq=first.seq,toSeq=tail.seq,cut=(opening and start>1) or nil,units=list}
            encode(window,function(part,err)
                if not part then
                    if fallback and err=="too-large" then accept(fallback.part,fallback.right,opening); return end
                    if err=="too-large" and right>left then
                        cap=math.max(1,math.min(cap,(weights[right]-weights[left-1])*0.8))
                        try(math.floor((left+right)/2))
                        return
                    end
                    if err=="too-large" and resplit(left) then try(left); return end
                    done(nil,err)
                    return
                end
                -- part 1 comes from a first guess; with much room left it is measured once and filled up
                if opening and not fallback and right<total and part.bytes<partLimit*0.85 then
                    local measured,data,body=rate(part,right)
                    if measured>0 and data>0 and body then
                        local grown=math.floor(math.min(measured*(partLimit*0.97-body-6)/data,cap*3))
                        local leftParts=wanted and wanted-#parts
                        if leftParts then grown=math.min(grown,math.ceil((weights[total]-weights[left-1])/leftParts)) end
                        local further=reach(grown)
                        if further>right then try(further,{part=part,right=right}); return end
                    end
                end
                accept(part,right,opening)
            end,{types=types,brief=not opening})
        end
        nextPart=function()
            if left>total then finishParts(); return end
            local leftParts=wanted and wanted-#parts
            if leftParts==0 and keepStart then finishParts(); return end
            if leftParts==0 then
                -- rows are left over: begin later by about that much, the newest rows must be in
                attempt=attempt+1
                local over=(weights[total]-weights[left-1])*(attempt>=3 and 1.5 or 1)
                local old=start
                start=start+1
                while start<total and weights[start-1]-weights[old-1]<over do start=start+1 end
                reset()
                if async then async(0,nextPart) end
                return
            end
            try(reach(evenBudget()))
        end
        if async then nextPart()
        else while X.fitting do nextPart() end end
    end
    local function search()
        local buckets={}
        -- Aggregate each timestamp so a suggested time never hides records from the same second.
        for _,event in ipairs(timeline) do
            if event.bytes>0 then
                local last=buckets[#buckets]
                if not last or last.at~=event.at then
                    last={at=event.at,bytes=0,session=event.session}
                    buckets[#buckets+1]=last
                end
                last.bytes=last.bytes+event.bytes
            end
        end
        local n=#buckets
        if n==0 then done(nil,"too-large"); return end
        -- R4-152: the measure is play time, not clock time. A window across a logout once won with half a
        -- minute before it and one second after it, because the ten offline hours counted as "longest".
        -- Pauses inside a session count up to five minutes, time between sessions not at all.
        local played,first,last={[1]=0},{},{}
        for k=2,n do
            local a,b=buckets[k-1],buckets[k]
            played[k]=played[k-1]+((a.session==b.session) and math.min(b.at-a.at,300) or 0)
        end
        for k=1,n do
            local s=buckets[k].session
            first[s]=first[s] or k
            last[s]=k
        end
        local logins={[1]=1}
        for k=2,n do logins[k]=logins[k-1]+((buckets[k].session==buckets[k-1].session) and 0 or 1) end
        -- play time in steps of about ten percent: nearly equal windows count as equal, then the one with fewer
        -- logins wins (no half minute on the other side of a logout), then the latest
        local function span(w) return math.floor(math.log(played[w.j]-played[w.i]+1)/math.log(1.1)) end
        local function better(a,b)
            if not b then return true end
            local x,y=span(a),span(b)
            if x~=y then return x>y end
            local u,v=logins[a.j]-logins[a.i],logins[b.j]-logins[b.i]
            if u~=v then return u<v end
            if a.hi~=b.hi then return a.hi>b.hi end
            return a.lo<b.lo
        end
        local exhaustive=n<=24
        local choices,seen={},{}
        local function add(i,j)
            local key=i..":"..j
            if not seen[key] then
                seen[key]=true
                choices[#choices+1]={lo=buckets[i].at,hi=buckets[j].at,cut=true,i=i,j=j}
            end
        end
        -- A linear sweep at several budget estimates nominates windows throughout the selected time.
        -- Compression and headers depend on the window, so only the real encoder can approve one.
        if exhaustive then
            for i=1,n do for j=i,n do add(i,j) end end
        else
            for _,factor in ipairs({0.52,0.68,0.83,1,1.19,1.48}) do
                local best,left,bytes={},1,0
                local budget=math.max(limit*0.16,(limit-1300)*factor)
                for right,bucket in ipairs(buckets) do
                    bytes=bytes+bucket.bytes
                    while left<right and bytes>budget do bytes=bytes-buckets[left].bytes; left=left+1 end
                    local part=math.min(8,math.floor((right-1)*8/n)+1)
                    local prior=best[part]
                    if not prior or played[right]-played[left]>=played[prior[2]]-played[prior[1]] then
                        best[part]={left,right}
                    end
                end
                for _,pair in pairs(best) do add(pair[1],pair[2]) end
            end
            add(n,n)
        end
        table.sort(choices,better)
        local best,index=nil,0
        local function refine(side,low,high)
            if low>high then
                if side=="left" then refine("right",best.j+1,only and n or last[buckets[best.j].session] or n) else done(best) end
                return
            end
            local index=math.floor((low+high)/2)
            local i,j=best.i,best.j
            if side=="left" then i=index else j=index end
            encode({lo=buckets[i].at,hi=buckets[j].at,cut=true,i=i,j=j},function(fit,err)
                if err and err~="too-large" and err~="empty" then done(nil,err); return end
                if fit then best=fit end
                if (fit~=nil)==(side=="left") then refine(side,low,index-1)
                else refine(side,index+1,high) end
            end)
        end
        local function trial()
            index=index+1
            local candidate=choices[index]
            if not candidate then
                -- chosen sessions may be combined; without a choice the window stays in the sessions it touches
                if best then refine("left",only and 1 or first[buckets[best.i].session] or 1,best.i-1) else done(nil,"too-large") end
                return
            end
            encode(candidate,function(fit,err)
                if err and err~="too-large" and err~="empty" then done(nil,err); return end
                if fit and exhaustive then done(fit); return end
                if fit and better(fit,best) then best=fit end
                trial()
            end)
        end
        trial()
    end
    local function finish()
        if #timeline==0 then done(nil,"empty"); return end
        table.sort(timeline,inTimeOrder)
        table.sort(settings,inTimeOrder)
        local whole={lo=from or timeline[1].at,hi=explicit and to or timeline[#timeline].at}
        if multipart then split(whole); return end
        encode(whole,function(fit,err)
            if fit or err~="too-large" or not optimize then done(fit,err); return end
            search()
        end)
    end
    local known=scanOf(store,table.concat({tostring(live),store.archive and store.key or "",tostring(pseudo),tostring(multipart and true or maxLine)},":"))
    local function collectBatch()
        if changed() then done(nil,"changed"); return true end
        local more=frameBudget(async)
        while seq<stop and more() do
            local i=seq+1
            if i>base or store.pinned[i] or (store.archive and store.holds(i)) then
                -- known from an earlier count; names for the pseudonyms have to be read from every row
                local row
                local at,rowType,rowSession=known.at[i],known.type[i],known.session[i]
                if names or rowType==nil then
                    if not ready(i) then return false end
                    row=store:Get(i)
                    if row then
                        at,rowType,rowSession=row.observedAt,row.type,row.session
                        known.at[i],known.type[i],known.session[i]=at,rowType,rowSession
                    end
                end
                if rowType and at and at<=to then
                    local isSetting=rowType=="journal.recording@1"
                    local kind=K.kind(rowType)
                    local inside=(not from or at>=from) and (not only or only[rowSession])
                    local chosen,other=inside and selected[kind],inside and not selected[kind] and not isSetting
                    -- first everything that may have to wait for a segment, then the lists
                    local sizes=chosen and (optimize or multipart) and known.weight or other and known.raw or nil
                    local size=sizes and sizes[i]
                    if sizes and not size then
                        if not row then
                            if not ready(i) then return false end
                            row=store:Get(i)
                        end
                        size=row and (other and rowSize(store,row,pseudo) or not other and weight(row)) or 0
                        sizes[i]=size
                    end
                    if names then collect(names,row) end
                    local event={at=at,seq=i,coverage=isSetting,session=rowSession}
                    if isSetting then settings[#settings+1]=event end
                    if other then
                        local e=inventory[kind]
                        if not e then e={n=0,b=0}; inventory[kind]=e end
                        e.n,e.b=e.n+1,e.b+size
                    elseif chosen then
                        event.bytes=size
                        kinds[kind]=(kinds[kind] or 0)+1
                        timeline[#timeline+1]=event
                    end
                elseif rowType and names then collect(names,row) end
            end
            seq=i
        end
        X.progress.done,X.progress.total=math.max(0,seq-base),math.max(1,stop-base)
        if seq<stop then return false end
        finish()
        return true
    end
    local function tick()
        local ok,finished=pcall(collectBatch)
        if not ok then done(nil,finished)
        elseif not finished then async(0,tick) end
    end
    if async then async(0,tick); return true end
    while not collectBatch() do end
    return result,reason
end

function X.optimize(now,onDone,limit)
    local callback=onDone and function(fit,err) onDone(fit,err,fit and fit.output) end
    return X.prepare(now,callback,limit,true)
end

-- Extended export through the Companion: the order is kept in SavedVariables (written by the game
-- at the next reload or logout) and read by the Companion. Nothing leaves the game otherwise.
X.DOWNLOAD=ns.constants.COMPANION_URL
-- R4-163 (owner 18.12.2026): "eine .sql export aus dem spiel heruas zu erzeugen". output "sqlite" asks the
-- Companion for its SQLite database of the period instead of the text export; older Companions ignore it.
function X.queueJob(now,output)
    now=now or time()
    local s=X.settings()
    OmniViewDB.exportJobs=type(OmniViewDB.exportJobs)=="table" and OmniViewDB.exportJobs or {}
    local include={}
    for kind in pairs(X.selection()) do include[#include+1]=kind end
    table.sort(include)
    local from,to=X.period()
    local job={id=tostring(now),created=now,format=X.FORMAT,profile=X.profile(),
        types=include,fromAt=from,toAt=to or now,pseudonymize=s.pseudonymize==true,state="open",
        sessions=nil,output=output=="sqlite" and "sqlite" or nil,
        compat=ns.constants and ns.constants.COMPAT or nil}
    if type(s.sessions)=="table" then
        job.sessions={}
        for i,id in ipairs(s.sessions) do job.sessions[i]=id end
    end
    local jobs=OmniViewDB.exportJobs
    local ids={}
    for _,old in ipairs(jobs) do ids[old.id]=true end
    local n=1
    while ids[job.id] do n=n+1; job.id=tostring(job.created).."-"..n end
    jobs[#jobs+1]=job
    while #jobs>10 do table.remove(jobs,1) end
    if ns.Diag then ns.Diag.info("export","companion order %s queued (%d types)",job.id,#include) end
    return job
end
