local _, ns = ...

-- Two stores behind the History and Hall of Fame tabs:
--   runs    every finished solo game (flights, campfires, streaks and so on)
--   shared  other Loreforge players' bests, swapped quietly by addon message
-- Both are kept per client, beside the hosted and Party games.
local Records = {}
ns.Records = Records

local MAX_MISSED, MAX_PLAYERS, MAX_LENGTHS, MAX_NAME = 25, 200, 4, 32
local GAP = { GROUP = 30, GUILD = 120 }   -- least seconds between sends to one place
local SENDER_GAP = 5
local ASK_AGAIN = 600                     -- a reload this soon doesn't ask the guild again
local HOME, INSTANCE = LE_PARTY_CATEGORY_HOME or 1, LE_PARTY_CATEGORY_INSTANCE or 2

for key, value in pairs({ shareRecords = "ALL", showRecords = true, forgetPlayers = 90,
    historyKeep = 200, historyMissed = true }) do ns.DEFAULTS[key] = value end
Records.KEEP = { 100, 200, 500 }
Records.FORGET = { 30, 90, 0 }

local function readable(value) return not (issecretvalue and issecretvalue(value)) end
local function now() return GetTime and GetTime() or 0 end
local function stamp() return (GetServerTime and GetServerTime()) or (time and time()) or 0 end
local function random(n) return math.random and math.random(n) or 1 end
local function grouped(kind) return IsInGroup and IsInGroup(kind) and true or false end

local function store(name)
    if type(ns.db[name]) ~= "table" then ns.db[name] = {} end
    if type(ns.db[name][ns.era]) ~= "table" then ns.db[name][ns.era] = {} end
    return ns.db[name][ns.era]
end
function Records.Runs() return store("runs") end
function Records.Shared() return store("sharedRecords") end

-- ── Solo games ─────────────────────────────────────────────────────────────

function Records.Keep() return tonumber(ns.db.historyKeep) or 200 end

-- Adds a missed question to a list, when missed questions are kept.
function Records.Miss(list, question, answer)
    if ns.db.historyMissed == false or not question or not answer then return list end
    list = list or {}
    if #list < MAX_MISSED then list[#list + 1] = { q = question, a = answer } end
    return list
end

-- A run from Quick play, once, if anything was answered.
function Records.Log(s)
    if not s or s.logged or (s.answered or 0) < 1 then return false end
    s.logged = true
    local run = { mode = s.mode, at = stamp(), correct = s.correct, answered = s.answered,
        best = s.mode == "daily" and s.streak or s.bestStreak, length = s.length, missed = s.missed,
        new = (s.newBest or (s.summary and s.summary.newBest)) and true or nil,
        ended = s.endedOn, zone = s.zone, setup = s.setup }
    if s.mode == "flight" then
        run.from, run.to = s.flight and s.flight.from, s.flight and s.flight.to
        run.seconds = math.max(0, math.floor(now() - ((s.flight and s.flight.start) or s.started)))
    end
    local runs = Records.Runs()
    s.run = run
    table.insert(runs, 1, run)
    while #runs > Records.Keep() do table.remove(runs) end
    if ns.RefreshHost then ns.RefreshHost() end
    return true
end

-- What you missed in Party games someone else hosts. Gathered as each answer
-- is revealed, and kept under the match once it finishes.
local guest
function Records.GuestReveal(model, choice)
    if type(model) ~= "table" or not model.joined or type(model.id) ~= "string" then return end
    if not guest or guest.id ~= model.id then guest = { id = model.id, seen = {} } end
    local correct = tonumber(model.correct)
    if correct and model.index and not guest.seen[model.index] then
        guest.seen[model.index] = true
        local answer = model.correctText or (type(model.choices) == "table" and model.choices[correct])
        if choice ~= correct then guest.missed = Records.Miss(guest.missed, model.question, answer) end
    end
    if model.state == "finished" and guest.missed and not guest.saved then
        guest.saved = true
        local list = store("missedByMatch")
        table.insert(list, 1, { id = model.id, missed = guest.missed })
        while #list > Records.Keep() do table.remove(list) end
    end
end

function Records.MissedIn(id)
    for _, entry in ipairs(store("missedByMatch")) do if entry.id == id then return entry.missed end end
end

function Records.ClearHistory()
    for _, name in ipairs({ "runs", "missedByMatch", "games" }) do
        local list = store(name)
        for i = #list, 1, -1 do list[i] = nil end
    end
    if ns.Party and ns.Party.ClearHistory then ns.Party.ClearHistory() end
end

-- ── Your own bests ─────────────────────────────────────────────────────────

Records.KINDS = {
    streak = { name = "Best streak", icon = "Interface\\Icons\\Spell_Fire_Fire" },
    lightning = { name = "Lightning", icon = "Interface\\Icons\\Spell_Nature_Lightning" },
    flight = { name = "Flight", icon = "Interface\\Icons\\Ability_Mount_Gryphon_01" },
    camping = { name = "Campfire", icon = "Interface\\Icons\\Spell_Fire_Fire" },
    daily = { name = "Daily streak", icon = "Interface\\Icons\\INV_Misc_Note_06" },
    games = { name = "Games", icon = "Interface\\Icons\\INV_Crown_01" },
}
function Records.Order()
    if ns.Campfire and ns.Campfire.Supported() then return { "streak", "lightning", "flight", "camping", "daily", "games" } end
    return { "streak", "lightning", "flight", "daily", "games" }
end

-- "Ratchet, The Barrens" is just Ratchet here.
function Records.Place(name)
    if type(name) ~= "string" then return nil end
    name = name:gsub(",.*$", ""):gsub("[|;:%c]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if #name > MAX_NAME then
        name = name:sub(1, MAX_NAME + 1)
        -- Never cut through a character.
        while #name > MAX_NAME or (name:byte(-1) or 0) >= 128 do
            local last = name:byte(-1)
            name = name:sub(1, -2)
            if last >= 192 or last < 128 then break end
        end
    end
    return name ~= "" and name or nil
end

function Records.Mine()
    local bests = ns.Quick and ns.db.quickBests and ns.Quick.Bests() or {}
    local mine = { streak = bests.streak, flight = bests.flight, camping = bests.camping,
        lightning = type(bests.lightning) == "table" and bests.lightning or {} }
    if ns.Quick and ns.Daily then
        local state = ns.Daily.State()
        if (state.best or 0) > 0 then mine.daily = { value = ns.Daily.Streak(), best = ns.Daily.Best(), at = state.bestAt } end
    end
    return mine
end

-- One kind's record out of a set: Lightning only compares the same length.
function Records.Pick(set, kind)
    if kind == "lightning" then return set.lightning and set.lightning[tostring(ns.db.qpLightning or 60)] end
    return set[kind]
end

-- Your hosted games on this client: wins, games.
function Records.Hosted()
    local self = ns.Person and ns.Person("player")
    local record = self and ns.db.records[ns.era][self.key]
    if type(record) ~= "table" then return 0, 0 end
    return tonumber(record.wins) or 0, tonumber(record.games) or 0
end

-- ── The leaderboards ───────────────────────────────────────────────────────

-- { key, name, value, record, from, heard, mine, rank }, best first.
-- filter: "ALL", "PARTY" or "GUILD"; you're always on it.
function Records.Board(kind, filter)
    local rows = {}
    local self = ns.Person and ns.Person("player")
    local own = Records.Pick(Records.Mine(), kind)
    if own and (tonumber(own.value) or 0) >= (kind == "daily" and 0 or 1) then
        rows[1] = { key = self and self.key or "", name = self and self.name or "You", value = own.value, record = own, from = "You", mine = true }
    end
    if ns.db.showRecords ~= false then
        Records.Prune()
        for key, player in pairs(Records.Shared()) do
            local record = Records.Pick(player.records, kind)
            local fits = filter == "PARTY" and player.party or filter == "GUILD" and player.guild
                or (filter ~= "PARTY" and filter ~= "GUILD")
            if record and fits and not (self and key == self.key) then
                rows[#rows + 1] = { key = key, name = player.name, value = record.value, record = record, heard = player.heard,
                    from = player.party and player.guild and "Party, Guild" or player.guild and "Guild" or "Party" }
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.value ~= b.value then return a.value > b.value end
        local best, other = a.record.best or 0, b.record.best or 0
        if best ~= other then return best > other end
        if (a.mine or false) ~= (b.mine or false) then return a.mine == true end
        return a.key < b.key
    end)
    local rank, previous = 0, nil
    for i, row in ipairs(rows) do
        if row.value ~= previous then rank, previous = i, row.value end
        row.rank = rank
    end
    return rows
end

-- Forget players not heard from in a while, and keep the store small.
function Records.Prune()
    local players, days = Records.Shared(), tonumber(ns.db.forgetPlayers) or 90
    local list, oldest = {}, days > 0 and stamp() - days * 86400 or nil
    for key, player in pairs(players) do
        if type(player) ~= "table" or type(player.records) ~= "table" or type(player.name) ~= "string"
            or (oldest and (tonumber(player.heard) or 0) < oldest) then players[key] = nil
        else list[#list + 1] = key end
    end
    if #list > MAX_PLAYERS then
        table.sort(list, function(a, b) return (players[a].heard or 0) > (players[b].heard or 0) end)
        for i = MAX_PLAYERS + 1, #list do players[list[i]] = nil end
    end
end

function Records.ClearShared()
    local players = Records.Shared()
    for key in pairs(players) do players[key] = nil end
end

-- ── Lines for chat ─────────────────────────────────────────────────────────

function Records.Line(kind)
    if kind == "games" then
        local wins, games = Records.Hosted()
        if games < 1 then return nil end
        return "Loreforge: " .. wins .. (wins == 1 and " win" or " wins") .. " from " .. games
            .. (games == 1 and " game" or " games") .. " hosted."
    end
    local record = Records.Pick(Records.Mine(), kind)
    local value = record and (kind == "daily" and record.best or record.value)
    if not value or value < 1 then return nil end
    if kind == "streak" then return ns.Share.Line(value, "saved") end
    if kind == "lightning" then return "Loreforge: my best Lightning is " .. value .. " right in " .. (record.length or ns.db.qpLightning) .. " seconds." end
    if kind == "camping" then return "Loreforge: my best campfire is " .. value .. " right." end
    if kind == "daily" then return "Loreforge: my best daily streak is " .. value .. (value == 1 and " day." or " days.") end
    local from, to = Records.Place(record.from), Records.Place(record.to)
    return "Loreforge: my best flight is " .. value .. " right" .. (from and to and (", " .. from .. " to " .. to) or "") .. "."
end

function Records.AllLine()
    local mine, parts = Records.Mine(), {}
    local function add(kind, text)
        local record = Records.Pick(mine, kind)
        if record and (record.value or 0) > 0 then parts[#parts + 1] = (text:gsub("#", tostring(record.value))) end
    end
    add("streak", "# in a row")
    add("lightning", "# in " .. (ns.db.qpLightning or 60) .. "s Lightning")
    add("flight", "# on a flight")
    add("camping", "# at a campfire")
    local daily = mine.daily and mine.daily.value or 0
    add("daily", "# " .. (daily == 1 and "day" or "days") .. " running")
    return #parts > 0 and ("Loreforge bests: " .. table.concat(parts, ", ") .. ".") or nil
end

-- ── Swapping bests ─────────────────────────────────────────────────────────
-- One message holds everything: "R1:" and then a part per record,
--   s<value>:<when>   l<length>:<value>:<when>   f<value>:<when>:<from>:<to>
--   c<value>:<when>   d<streak>:<best>:<when>
-- "R1?" is the same and asks whoever hears it to send theirs. Older versions
-- ignore both.

function Records.Encode(mine)
    local parts = {}
    local function at(record) return math.floor(tonumber(record.at) or 0) end
    if mine.streak then parts[#parts + 1] = "s" .. mine.streak.value .. ":" .. at(mine.streak) end
    local lengths = {}
    for length, record in pairs(mine.lightning or {}) do
        if type(record) == "table" and tonumber(length) then lengths[#lengths + 1] = length end
    end
    -- The length you play now, then the usual minute, then whatever fits.
    local playing = tostring(ns.db.qpLightning or 60)
    local function weight(length) return length == playing and 2 or length == "60" and 1 or 0 end
    table.sort(lengths, function(a, b)
        if weight(a) ~= weight(b) then return weight(a) > weight(b) end
        return tonumber(a) < tonumber(b)
    end)
    for i = 1, math.min(MAX_LENGTHS, #lengths) do
        local record = mine.lightning[lengths[i]]
        parts[#parts + 1] = "l" .. lengths[i] .. ":" .. record.value .. ":" .. at(record)
    end
    if mine.flight then
        parts[#parts + 1] = "f" .. mine.flight.value .. ":" .. at(mine.flight) .. ":"
            .. (Records.Place(mine.flight.from) or "") .. ":" .. (Records.Place(mine.flight.to) or "")
    end
    if mine.camping then parts[#parts + 1] = "c" .. mine.camping.value .. ":" .. at(mine.camping) end
    if mine.daily then parts[#parts + 1] = "d" .. mine.daily.value .. ":" .. mine.daily.best .. ":" .. at(mine.daily) end
    return table.concat(parts, ";")
end

function Records.Decode(body)
    local out, any = { lightning = {} }, false
    local latest = stamp() + 86400
    local function number(text, low, high)
        local value = type(text) == "string" and #text <= 10 and text:match("^%d+$") and tonumber(text)
        return value and value >= low and value <= high and value or nil
    end
    for part in body:gmatch("[^;]+") do
        local kind, rest = part:sub(1, 1), part:sub(2)
        local f = {}
        for field in (rest .. ":"):gmatch("([^:]*):") do f[#f + 1] = field end
        if kind == "s" or kind == "c" or kind == "f" then
            local value, at = number(f[1], 1, 9999), number(f[2], 0, latest)
            if value and at then
                local record = { value = value, at = at }
                if kind == "f" then record.from, record.to = Records.Place(f[3]), Records.Place(f[4]) end
                out[kind == "s" and "streak" or kind == "c" and "camping" or "flight"] = record
                any = true
            end
        elseif kind == "l" then
            local length, value, at = number(f[1], 30, 180), number(f[2], 1, 999), number(f[3], 0, latest)
            if length and value and at then
                out.lightning[tostring(length)] = { value = value, at = at, length = length }; any = true
            end
        elseif kind == "d" then
            local value, best, at = number(f[1], 0, 9999), number(f[2], 1, 9999), number(f[3], 0, latest)
            if value and best and at and value <= best then out.daily = { value = value, best = best, at = at }; any = true end
        end
    end
    return any and out or nil
end

local sent, pending, asking = {}, {}, {}

local function allowed(kind)
    local to = ns.db.shareRecords
    if to == "NONE" or (to == "GROUP" and kind == "GUILD") or (to == "GUILD" and kind == "GROUP") then return nil end
    if kind == "GUILD" then return IsInGuild and IsInGuild() and "GUILD" or nil end
    if grouped(INSTANCE) then return "INSTANCE_CHAT" end
    if grouped(HOME) then return IsInRaid and IsInRaid(HOME) and "RAID" or "PARTY" end
end

local schedule
local function fire(kind, due)
    if pending[kind] ~= due then return end
    pending[kind] = nil
    local channel = allowed(kind)
    if not channel then asking[kind] = nil; return end
    if ns.Restricted() then schedule(kind, 30); return end
    local ask = asking[kind] and ns.db.showRecords ~= false
    local body = Records.Encode(Records.Mine())
    asking[kind] = nil
    if body == "" and not ask then return end
    sent[kind] = now()
    local send = C_ChatInfo and C_ChatInfo.SendAddonMessage
    if type(send) == "function" then pcall(send, ns.Share.PREFIX, "R1" .. (ask and "?" or ":") .. body, channel) end
end

-- Sends after a delay, never more often than the gap, folding repeats into one.
schedule = function(kind, delay)
    if ns.db.shareRecords == "NONE" or not (C_Timer and C_Timer.After) then return end
    local due = now() + delay
    if sent[kind] then due = math.max(due, sent[kind] + GAP[kind]) end
    if pending[kind] and pending[kind] <= due then return end
    pending[kind] = due
    C_Timer.After(math.max(0.1, due - now()), function() fire(kind, due) end)
end

-- A best moved: tell people soon, once it has settled.
function Records.Changed()
    schedule("GROUP", 8)
    schedule("GUILD", 10)
end

-- An alt or a renamed character carries the same bests to the second.
local function samePlayer(a, b)
    local function same(x, y) return x and y and x.at > 0 and x.value == y.value and x.at == y.at end
    if same(a.streak, b.streak) or same(a.flight, b.flight) or same(a.camping, b.camping) then return true end
    for length, record in pairs(a.lightning) do if same(record, b.lightning and b.lightning[length]) then return true end end
    return false
end

local heard = {}
-- From Share.Receive, which has checked the channel and that it's readable.
function Records.Receive(text, channel, sender)
    local mark, body = text:match("^R1([:?])(.*)$")
    if not mark then return false end
    local key, full = ns.Identity(sender)
    local me = ns.Person("player")
    if not key or (me and me.key == key) then return false end
    if C_FriendList and C_FriendList.IsIgnored and C_FriendList.IsIgnored(sender) then return false end
    local kind = channel == "GUILD" and "GUILD" or "GROUP"
    if mark == "?" then schedule(kind, 2 + random(kind == "GUILD" and 20 or 4)) end
    local last = heard[key .. kind]
    if last and now() - last < SENDER_GAP then return false end
    heard[key .. kind] = now()
    if ns.db.showRecords == false then return false end
    local records = Records.Decode(body)
    if not records then return false end
    local players = Records.Shared()
    local player = players[key] or {}
    for other, known in pairs(players) do
        if other ~= key and type(known.records) == "table" and samePlayer(records, known.records) then
            player.party, player.guild = player.party or known.party, player.guild or known.guild
            players[other] = nil
        end
    end
    player.name, player.records, player.heard = full, records, stamp()
    player[kind == "GUILD" and "guild" or "party"] = true
    players[key] = player
    Records.Prune()
    if ns.RefreshHost then ns.RefreshHost() end
    return true
end

local inGroup
local function groupChanged()
    local is = grouped(HOME) or grouped(INSTANCE)
    if is and not inGroup then asking.GROUP = true; schedule("GROUP", 2 + random(3)) end
    inGroup = is
end

function Records.Initialise()
    local db, D = ns.db, ns.DEFAULTS
    local function oneOf(key, list)
        for _, value in ipairs(list) do if db[key] == value then return end end
        db[key] = D[key]
    end
    oneOf("historyKeep", Records.KEEP); oneOf("forgetPlayers", Records.FORGET)
    oneOf("shareRecords", { "ALL", "GROUP", "GUILD", "NONE" })
    Records.Runs(); Records.Prune()
    local events = CreateFrame("Frame")
    Records.events = events
    for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "PLAYER_LOGOUT" }) do events:RegisterEvent(event) end
    events:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_LOGOUT" then
            -- A reload or logout still counts what was answered.
            if ns.Quick then Records.Log(ns.Quick.state) end
            return
        end
        if event == "PLAYER_ENTERING_WORLD" and not Records.greeted then
            Records.greeted = true
            local asked = store("recordsAsked")
            if stamp() - (tonumber(asked.at) or 0) > ASK_AGAIN then asked.at = stamp(); asking.GUILD = true end
            schedule("GUILD", 15 + random(10))
        end
        groupChanged()
    end)
end
