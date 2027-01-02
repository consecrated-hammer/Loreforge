-- Solo game history, shared bests and the two pages that show them.
package.path = "./tests/hammercore/?.lua;" .. package.path
local wow = require("wow")
local function eq(a, b, why) assert(a == b, why .. ": " .. tostring(a) .. " ~= " .. tostring(b)) end
local function has(text, needle, why) assert(tostring(text):find(needle, 1, true), why .. ": " .. tostring(text)) end

local timers, sent, said, guild, party = {}, {}, {}, true, false
local clock, combat, taxi, hooks, titles, era
local function load(options)
    options = options or {}
    era = options.era or "retail"
    local toc = era == "classic" and "Loreforge_Camelot.toc" or "Loreforge.toc"
    wow.Install({ Loreforge = { Version = "1.2.0" } })
    LoreforgeDB = options.saved
    clock, combat, taxi, hooks, titles = 100, false, false, {}, options.titles or {}
    GetTime = function() return clock end
    GetServerTime = function() return 1762740000 + clock end
    date = os.date
    InCombatLockdown = function() return combat end
    GetBuildInfo = function() return "version", "build", "date", era == "classic" and 16001 or 120105 end
    WOW_PROJECT_ID, WOW_PROJECT_MAINLINE = 1, 1
    GetNormalizedRealmName = function() return "Realm" end
    UnitFullName = function(unit) return unit == "player" and "Host" or nil, "Realm" end
    GetUnitName = function(unit) return (UnitFullName(unit)) end
    UnitGUID = function(unit) return unit == "player" and "hostGUID" or nil end
    IsInRaid = function() return false end
    GetNumSubgroupMembers = function() return 0 end
    RegisterStateDriver = function() end
    UnregisterStateDriver = function() end
    IsTitleKnown = function(id) return titles[id] == true end
    if options.noTitles then IsTitleKnown = nil end
    -- Flight paths: Booty Bay (slot 1, node 19) straight to Orgrimmar (slot 2, node 23).
    UnitOnTaxi = function() return taxi end
    hooksecurefunc = function(name, fn) hooks[name] = fn end
    TakeTaxiNode = function() end
    TaxiRequestEarlyLanding = function() end
    timers, sent, said = {}, {}, {}
    C_Timer = { After = function(delay, fn) timers[#timers + 1] = { at = clock + delay, fn = fn } end }
    C_ChatInfo = { RegisterAddonMessagePrefix = function() return true end,
        SendAddonMessage = function(prefix, text, channel) sent[#sent + 1] = { prefix = prefix, text = text, channel = channel } end,
        SendChatMessage = function(text, channel) said[#said + 1] = channel .. "|" .. text end }
    IsInGuild = function() return guild end
    IsInGroup = function(kind) return party and (kind or 1) == 1 end
    GetTaxiMapID = function() return 1 end
    C_TaxiMap = { GetAllTaxiNodes = function() return { { slotIndex = 1, nodeID = 19 }, { slotIndex = 2, nodeID = 23 } } end }
    NumTaxiNodes = function() return 2 end
    TaxiNodeName = function(slot) return slot == 1 and "Booty Bay" or "Orgrimmar" end
    TaxiNodeGetType = function(slot) return slot == 1 and "CURRENT" or "REACHABLE" end
    GetNumRoutes = function() return 1 end
    TaxiGetNodeSlot = function(slot, _, source) return source and 1 or slot end
    LibTaxiData_API = { GetOutgoingPaths = function(node)
        return node == 19 and { { toNodeID = 23, distanceYards = options.yards or 3040 } } or {}
    end }
    assert(loadfile('tests/transport-libs.lua'))()()
    -- The transport stubs replace hooksecurefunc; keep ours for the taxi hooks.
    hooksecurefunc = function(name, fn) hooks[name] = fn end
    local ns = wow.LoadHammerCore("Libs/HammerCore", "Loreforge")
    for file in assert(io.open(toc)):read("*a"):gmatch("([^\r\n]+)") do
        if file:match("^[%w]+%.lua$") then assert(loadfile(file))("Loreforge", ns) end
    end
    local loader
    for _, f in ipairs(wow.frames) do if f.scripts.OnEvent then loader = f end end
    loader.scripts.OnEvent(loader, "ADDON_LOADED", "Loreforge")
    return ns
end

local function tick(ns, seconds)
    clock = clock + (seconds or 0)
    ns.QuickCard.Update(1)
end

local function answer(ns, right)
    local q = ns.Quick.state.question
    local index = right and q.correct or (q.correct % 4 + 1)
    ns.QuickCard.frame.answers[index].scripts.OnClick(ns.QuickCard.frame.answers[index])
    return index
end


local function stampNow() return 1762740000 + clock end
-- Runs every timer due in the next few seconds.
local function pass(seconds)
    local target = clock + seconds
    while true do
        local index
        for i, t in ipairs(timers) do if t.at <= target and (not index or t.at < timers[index].at) then index = i end end
        if not index then break end
        local t = table.remove(timers, index)
        clock = math.max(clock, t.at)
        t.fn()
    end
    clock = target
end
local function world(ns) ns.Records.events.scripts.OnEvent(ns.Records.events, "PLAYER_ENTERING_WORLD") end
local function hear(ns, text, sender, channel) ns.Share.Receive("LoreforgeS1", text, channel or "GUILD", sender or "Tansy-Realm") end
local function records(text) local n = 0; for _, m in ipairs(sent) do if m.text:find(text or "^R1") then n = n + 1 end end return n end

-- Every solo run is kept once, with what was missed.
for _, which in ipairs({ "retail", "classic" }) do
    local ns = load({ era = which })
    ns.QuickCard.Show("streak")
    answer(ns, true); tick(ns, 2.1)
    local q = ns.Quick.state.question
    local wanted, text = q.choices[q.correct], q.text
    answer(ns, false); tick(ns, 2.6)
    local runs = ns.Records.Runs()
    eq(#runs, 1, "one run for one game")
    eq(runs[1].mode, "streak", "its mode"); eq(runs[1].best, 1, "its streak"); eq(runs[1].new, true, "the first is a best")
    eq(runs[1].missed[1].q, text, "the question missed"); eq(runs[1].missed[1].a, wanted, "and its answer")
    eq(type(runs[1].ended), "string", "what it ended on")
    ns.Quick.Close(); eq(#runs, 1, "closing afterwards doesn't repeat it")
    ns.Quick.Start("quick"); ns.Quick.Close(); eq(#runs, 1, "nothing answered, nothing kept")
    ns.db.historyMissed = false
    ns.QuickCard.Show("quick"); answer(ns, false); ns.Quick.Close()
    eq(#runs, 2, "a stopped run with an answer is kept"); eq(runs[1].mode, "quick", "newest first")
    eq(runs[1].missed, nil, "misses only when they're wanted")
    has(runs[1].setup, "difficulty", "what it drew from")
    ns.QuickCard.Show("lightning"); tick(ns, 4); answer(ns, true)
    ns.Records.events.scripts.OnEvent(ns.Records.events, "PLAYER_LOGOUT")
    eq(runs[1].mode, "lightning", "logging out keeps the run in progress"); eq(runs[1].length, ns.db.qpLightning, "and its length")
    ns.db.historyKeep = 100
    for _ = 1, 130 do ns.Records.Log({ mode = "quick", correct = 1, answered = 2, bestStreak = 1, started = 0 }) end
    eq(#runs, 100, "history stays at its limit"); eq(#ns.HistoryEntries(), 100, "and so does the list")
    ns.Records.ClearHistory(); eq(#ns.HistoryEntries(), 0, "clearing empties it")
    eq(ns.Quick.Bests().streak.value, 1, "but keeps bests")
    eq(#ns.Records.Order(), which == "classic" and 6 or 5, "campfires only on Forever")
end

-- A full message survives the trip, stays within one addon message, and junk doesn't.
do
    local ns = load()
    local R = ns.Records
    local at = 1762000000
    local bests = ns.Quick.Bests()
    bests.streak = { value = 37, at = at }
    bests.flight = { value = 19, at = at, from = "Ratchet, The Barrens", to = "Everlook; Winter|cffspring:" }
    bests.camping, bests.lightning = { value = 11, at = at }, {}
    for _, length in ipairs({ 30, 60, 90, 120, 180 }) do bests.lightning[tostring(length)] = { value = length / 5, at = at, length = length } end
    local body = R.Encode(R.Mine())
    assert(#body < 250, "one message")
    local out = R.Decode(body)
    eq(out.streak.value, 37, "streak"); eq(out.camping.at, at, "date"); eq(out.flight.from, "Ratchet", "short place")
    eq(out.flight.to, "Everlook Wintercffspring", "nothing that could draw a link")
    eq(out.lightning["60"].value, 12, "Lightning by length")
    local long = R.Place(string.rep("\195\169", 40))
    assert(#long <= 32 and #long % 2 == 0, "long names aren't cut through a letter")
    for _, bad in ipairs({ "", "s", "s0:1", "s-4:1", "s99999:1", "s5:99999999999", "l10:5:1", "d9:3:1", "x5:1", "s5", ";;;", "s1e3:5" }) do
        eq(R.Decode(bad), nil, "junk is dropped: " .. bad)
    end
    eq(R.Line("flight"), "Loreforge: my best flight is 19 right, Ratchet to Everlook Wintercffspring.", "flight line")
    eq(R.Line("lightning"), "Loreforge: my best Lightning is 12 right in 60 seconds.", "Lightning line")
    eq(R.Line("games"), nil, "no hosted games, no line")
    eq(R.AllLine(), "Loreforge bests: 37 in a row, 12 in 60s Lightning, 19 on a flight, 11 at a campfire.", "everything in a line")
end

-- Who hears what, and how often.
do
    guild, party = true, false
    local ns = load()
    local R = ns.Records
    world(ns); pass(60)
    eq(records("^R1%?"), 1, "says hello to the guild once"); eq(sent[1].channel, "GUILD", "in the guild")
    sent = {}; world(ns); pass(300); eq(records(), 0, "zoning says nothing")
    ns.Quick.Bests().streak = { value = 20, at = stampNow() }
    for _ = 1, 10 do R.Changed() end
    pass(300); eq(records(), 1, "a run of bests is one message")
    sent = {}; for i = 1, 20 do hear(ns, "R1?s5:5", "Player" .. i .. "-Realm") end
    pass(30); eq(records(), 1, "twenty hellos get one answer")
    sent = {}; for i = 1, 20 do hear(ns, "R1?s5:5", "Later" .. i .. "-Realm") end
    pass(60); eq(records(), 0, "never sooner than the gap"); pass(120); eq(records(), 1, "but it still answers")
    party = true; sent = {}; R.events.scripts.OnEvent(R.events, "GROUP_ROSTER_UPDATE"); pass(10)
    eq(records("^R1%?"), 1, "joining a group swaps bests"); eq(sent[1].channel, "PARTY", "with the group")
    sent = {}; R.events.scripts.OnEvent(R.events, "GROUP_ROSTER_UPDATE"); pass(60); eq(records(), 0, "once per group")
    ns.db.shareRecords = "GUILD"; R.Changed(); pass(300)
    for _, m in ipairs(sent) do eq(m.channel, "GUILD", "guild only") end
    ns.db.shareRecords = "NONE"; sent = {}; R.Changed(); hear(ns, "R1?s5:5", "New-Realm"); pass(600)
    eq(records(), 0, "off says nothing at all")
    ns.db.shareRecords = "ALL"; local restricted = ns.Restricted; ns.Restricted = function() return true end
    R.Changed(); pass(200); eq(records(), 0, "waits while messages are locked")
    ns.Restricted = restricted; pass(60); assert(records() > 0, "and sends after")
    party = false
end

-- Hearing other players.
do
    local ns = load()
    local R = ns.Records
    hear(ns, "R1:s37:1000;d3:9:1000", "Tansy-Realm"); clock = clock + 10
    hear(ns, "R1:s37:1000", "Tansy-Realm", "PARTY")
    hear(ns, "R1:s52:1000", "Host-Realm"); hear(ns, "R1:s1:5", "Whisper-Realm", "WHISPER")
    local players = R.Shared()
    local n = 0; for _ in pairs(players) do n = n + 1 end
    eq(n, 1, "one player, never yourself")
    local board = R.Board("streak", "ALL")
    eq(board[1].from, "Party, Guild", "heard both ways"); eq(#R.Board("streak", "PARTY"), 1, "party filter")
    eq(#R.Board("daily", "ALL"), 0, "the newest message is the whole truth")
    clock = clock + 10; hear(ns, "R1:s30:1000", "Pipkin-Realm")
    clock = clock + 10; hear(ns, "R1:s30:900", "Alt-Realm")
    ns.Quick.Bests().streak = { value = 30, at = 5 }
    board = R.Board("streak", "GUILD")
    eq(#board, 4, "you're on every board"); eq(board[2].mine, true, "you lead a tie"); eq(board[2].rank, 2, "ranks")
    eq(board[4].rank, 2, "ties share a place"); eq(#R.Board("streak", "PARTY"), 2, "party is just the party")
    hear(ns, "R1:s30:1000", "Pipkinalt-Realm"); eq(#R.Board("streak", "ALL"), 4, "an alt replaces its twin")
    ns.db.showRecords = false; hear(ns, "R1:s99:5", "Later-Realm"); eq(#R.Board("streak", "ALL"), 1, "only you when theirs are off")
    ns.db.showRecords = true; eq(#R.Board("streak", "ALL"), 4, "nothing was kept meanwhile")
    clock = clock + 91 * 86400; eq(#R.Board("streak", "ALL"), 1, "forgotten after 90 days")
    ns.db.forgetPlayers = 0
    for i = 1, 260 do hear(ns, "R1:s" .. i .. ":5" .. i, "P" .. i .. "-Realm"); clock = clock + 1 end
    eq(#R.Board("streak", "ALL"), 201, "a busy guild stays at 200"); R.ClearShared(); eq(#R.Board("streak", "ALL"), 1, "cleared")
end

-- The pages.
do
    local ns = load({ era = "classic" })
    local R = ns.Records
    ns.Quick.Bests().streak = { value = 37, at = stampNow() }
    hear(ns, "R1:s52:" .. stampNow() .. ";f16:1000:Ratchet:Everlook", "Bramble-Realm")
    SlashCmdList.LOREFORGE("records")
    local f = ns.hostFrame.records
    eq(f.bests[1].detail.text, "2nd of 2", "the card gives your place")
    eq(f.rows[1].cells[2].text, "Bramble", "the leader"); eq(f.rows[1].cells[6].text, "Today", "last heard")
    eq(f.rows[2].cells[5].text, "You", "and you"); has(f.rows[2].cells[4].text, "Felfire", "the badge")
    wow.Click(f.bests[3]); has(f.rows[1].cells[4].text, "Ratchet to Everlook", "the flight board names the route")
    eq(f.leaderboardHeading.text, "Flight leaderboard", "its heading")
    eq(f.bests[3].value.text, "-", "no flight of yours")
    local menu
    ns.HammerCore.Menu.Open = function(_, items) menu = items end
    wow.Click(f.bests[1].share)
    eq(menu[1].text, "Best streak", "this record"); eq(menu[4].text, "All my bests", "or all of them")
    menu[3].func(); eq(said[1], "GUILD|Loreforge: my best is 37 lore questions right in a row. Felfire!", "shared")
    menu = nil; wow.Click(f.bests[1], "RightButton"); eq(menu[1].text, "Best streak", "right-click shares too")
    menu = nil; wow.Click(f.bests[3], "RightButton"); eq(menu, nil, "nothing to share, no menu")
    eq(f.bests[3].share:IsShown(), false, "and no icon"); eq(f.bests[1].share:IsShown(), true, "one where there is")

    for day = 1, 120 do
        for i, mode in ipairs({ "flight", "camping", "daily", "lightning" }) do
            table.insert(R.Runs(), { mode = mode, at = stampNow() - day * 86400 - i * 60, correct = mode == "daily" and 1 or day % 9 + 1,
                answered = mode == "daily" and 1 or 12, best = 3, length = mode == "lightning" and 60 or nil, from = "Ratchet", to = "Everlook", seconds = 468,
                missed = { { q = "Q", a = "A" } } })
        end
    end
    ns.db.historyKeep = 500
    SlashCmdList.LOREFORGE("history")
    local h = ns.hostFrame.history
    eq(#h.chips, 8, "a chip for each kind"); eq(h.chips[1].Text.text, "All 480", "with its count"); eq(h.chips[3].Text.text, "Flights 120", "per kind")
    eq(h.days[1].text, "Yesterday", "grouped by day")
    assert(#h.entries < 20, "only what fits is drawn")
    wow.Click(h.chips[3])
    eq(h.entries[1].Text.text, "Ratchet to Everlook", "flights only"); has(h.entries[1].sub.text, "Flight, 7m 48s", "how long it took")
    has(h.entries[1].tag.text, " of 120", "its place among flights")
    eq(h.detail.recent.title.text, "Your last 10 flights", "the recent ones"); eq(h.detail.away.title.text, "The one that got away", "what was missed")
    eq(h.detail.missed[1].a.text, "A", "with its answer")
    menu = nil; wow.Click(h.entries[2], "RightButton"); eq(menu[1].text, "Ratchet to Everlook", "a past game shares")
    eq(h.selected, h.entries[2].id, "and is picked"); menu[3].func()
    eq(said[2], "GUILD|Loreforge: 3 of 12 right on a flight, Ratchet to Everlook.", "its line")
    menu = nil; wow.Click(h.detail.share); eq(#menu, 3, "so does the icon")
    ns.db.shareButton = false; h.Refresh(); eq(h.detail.share:IsShown(), false, "off hides it")
    menu = nil; wow.Click(h.entries[2], "RightButton"); eq(menu, nil, "and the right-click"); ns.db.shareButton = true
    h.scroll.GetVerticalScroll = function() return 5000 end
    h.scroll.bar:SetValue(5000)
    assert(h.entries[1]:IsShown() and h.entries[1].id ~= R.Runs()[1], "scrolling deals out later games")
    wow.Click(h.entries[2]); eq(h.selected, h.entries[2].id, "picking one further down")
    wow.Click(h.chips[2]); assert(h.empty:IsShown() and not h.detail.box:IsShown(), "an empty filter says so")
end

-- What each kind of game says, and the way to both pages from a result.
do
    local ns = load({ era = "classic" })
    local function says(run) return (ns.HistoryLine({ kind = "run", date = 1, run = run })) end
    eq(says({ mode = "streak", best = 12, correct = 12, answered = 13, new = true }), ns.Share.Line(12, "new"), "streak")
    eq(says({ mode = "streak", best = 0, correct = 0, answered = 1 }), nil, "no streak, nothing to say")
    eq(says({ mode = "camping", correct = 3, answered = 4, zone = "Winterspring" }), "Loreforge: 3 of 4 right at a campfire in Winterspring.", "campfire")
    eq(says({ mode = "lightning", correct = 9, answered = 12, length = 60, new = true }), "Loreforge: 9 of 12 right in 60 seconds of Lightning, a new best.", "Lightning")
    eq(says({ mode = "daily", correct = 1, answered = 1, best = 1 }), "Loreforge: daily question right, 1 day running.", "daily")
    eq(says({ mode = "quick", correct = 1, answered = 2 }), "Loreforge: 1 of 2 right in Quick play.", "Quick play")
    local rows = { { key = "ann-realm", name = "Ann-Realm", total = 6 }, { key = ns.Person("player").key, name = "Host", total = 4 } }
    local game = { channel = "GUILD", rounds = 1, perRound = 10, rows = rows }
    eq(ns.HistoryLine({ kind = "hosted", date = 1, game = game }), "Loreforge: 2nd of 2 in a Guild game, 4 of 10 right.", "a game you played")
    table.remove(rows)
    eq(ns.HistoryLine({ kind = "hosted", date = 1, game = game }), "Loreforge: Ann won a Guild game.", "one you only hosted")

    ns.QuickCard.Show("streak")
    local card = ns.QuickCard.frame
    eq(card.toHistory:IsShown(), false, "no links mid-question")
    answer(ns, true); tick(ns, 2.1); answer(ns, false); tick(ns, 2.6)
    assert(card.toHistory:IsShown() and card.toFame:IsShown(), "the result links to both")
    wow.Click(card.toHistory)
    local host = ns.hostFrame
    assert(host.history:IsShown() and host.history.selected == ns.Quick.state.run, "History opens on this game")
    eq(host.history.filter, "streak", "among its kind")
    wow.Click(card.toFame); assert(host.records:IsShown(), "and the Hall of Fame"); eq(host.records.kind, "streak", "on its record")
    ns.QuickCard.Show("lightning"); wow.Click(card.fame); eq(host.records.kind, "lightning", "the crown works mid-game")
end

-- The real menu and chat line, not stand-ins.
do
    local ns = load()
    ns.Quick.Bests().streak = { value = 12, at = stampNow() }
    assert(ns.Share.Open(wow.CreateFrame("Frame"), 12), "the streak menu opens")
    hear(ns, "S:30", "Ann-Realm")
    has(table.concat(wow.printed, "\n"), "30 right in a row", "another player's streak is announced")
end

-- Settings: each resets with its own page, and clearing asks first.
do
    local ns = load()
    local S = ns.HammerCore.Settings
    for key, value in pairs({ shareRecords = "ALL", showRecords = true, forgetPlayers = 90, historyKeep = 200, historyMissed = true }) do
        eq(ns.db[key], value, key .. " default")
    end
    S:Show("Interface", "Sharing"); S:Show("Games and records")
    local old = ns.db.sharedRecords
    hear(ns, "R1:s30:5", "Ann-Realm"); ns.Records.Log({ mode = "quick", correct = 1, answered = 1, bestStreak = 1, started = 0 })
    ns.db.historyKeep = "junk"; ns.Records.Initialise(); eq(ns.db.historyKeep, 200, "a bad value goes back to the default")
    eq(ns.db.sharedRecords, old, "shared bests stay put")
end
print("records: all passed")
