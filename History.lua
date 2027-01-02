local _, ns = ...
local HC = ns.HammerCore
local UI, T = HC.UI, HC.Theme

-- History and Hall of Fame tabs. History lists every finished game on this
-- client: games you hosted in any channel, Party games you joined, and solo
-- runs (flights, campfires, streaks and so on). The Hall of Fame compares
-- your bests with other Loreforge players', and keeps the hosted game records.
-- Records.lua holds the data; this file draws it.

local DETAIL_ROWS, FAME_ROWS, BARS = 10, 200, 10
local TOP, GAP = -58, 8
local MEDALS = { { 1, 0.82, 0.2 }, { 0.82, 0.84, 0.88 }, { 0.85, 0.55, 0.3 } }
ns.MEDALS = MEDALS

local function label(parent, font, role, width)
    local fs = UI.FontString(parent, font or "GameFontHighlight", role or "text")
    fs:SetJustifyH("LEFT")
    if width then fs:SetWidth(width) end
    if fs.SetWordWrap then fs:SetWordWrap(false) end
    return fs
end

local function ordinal(n)
    local tail = n % 100
    if tail >= 11 and tail <= 13 then return n .. "th" end
    return n .. (({ "st", "nd", "rd" })[n % 10] or "th")
end
ns.Ordinal = ordinal

local function at(format, stamp)
    return type(stamp) == "number" and stamp > 0 and date and date(format, stamp) or nil
end
local function stamp() return (GetServerTime and GetServerTime()) or (time and time()) or 0 end
-- "28 Dec", with the year once it's an old one.
local function short(when)
    local text = at("%d %b", when)
    if not text then return nil end
    text = text:gsub("^0", "")
    return stamp() - when > 300 * 86400 and (text .. " " .. at("%Y", when)) or text
end
local function clock(when) return at("%H:%M", when) or "?" end
-- Whole days ago by the calendar, not by the hour.
local function daysAgo(when)
    local today, then_ = date("*t", stamp()), date("*t", when)
    if not time or type(today) ~= "table" or type(then_) ~= "table" then return math.floor((stamp() - when) / 86400) end
    return math.floor((time({ year = today.year, month = today.month, day = today.day, hour = 12 })
        - time({ year = then_.year, month = then_.month, day = then_.day, hour = 12 })) / 86400 + 0.5)
end
local function dayName(when)
    if type(when) ~= "number" or not date then return "Some time ago" end
    local ago = daysAgo(when)
    return ago <= 0 and "Today" or ago == 1 and "Yesterday" or (at("%a ", when) .. short(when))
end
local function heardText(when)
    if type(when) ~= "number" then return "" end
    local ago = daysAgo(when)
    if ago <= 0 then return "Today" elseif ago == 1 then return "Yesterday"
    elseif ago < 14 then return ago .. " days ago" end
    return math.floor(ago / 7) .. " weeks ago"
end
local function percent(right, of) return of > 0 and (math.floor(right / of * 100 + 0.5) .. "%") or "-" end

local function me() return ns.Person and ns.Person("player") end

-- Shared ranks: equal totals share a place.
local function ranked(rows)
    local rank, previous = 0, nil
    for i, row in ipairs(rows) do
        if row.total ~= previous then rank, previous = i, row.total end
        row.rank = row.rank and row.rank > 0 and row.rank or rank
    end
    return rows
end

-- Hosted, Party and solo games, newest first, one entry per game.
function ns.HistoryEntries()
    local list, seen = {}, {}
    for _, game in ipairs(ns.db.games[ns.era] or {}) do
        if type(game) == "table" then
            if game.partyId then seen[game.partyId] = true end
            list[#list + 1] = { kind = "hosted", date = game.date, game = game }
        end
    end
    if ns.Party and ns.Party.SavedResults then
        for _, result in ipairs(ns.Party.SavedResults()) do
            if not seen[result.id] then list[#list + 1] = { kind = "party", date = result.date, result = result } end
        end
    end
    for _, run in ipairs(ns.Records.Runs()) do
        if type(run) == "table" then list[#list + 1] = { kind = "run", date = run.at, run = run } end
    end
    table.sort(list, function(a, b) return (tonumber(a.date) or 0) > (tonumber(b.date) or 0) end)
    while #list > ns.Records.Keep() do table.remove(list) end
    return list
end

-- ── What each game looks like ──────────────────────────────────────────────

local FILTERS = { { "all", "All" }, { "group", "Group games" }, { "flight", "Flights" }, { "camping", "Campfires" },
    { "streak", "Streaks" }, { "lightning", "Lightning" }, { "quick", "Quick play" }, { "daily", "Daily" } }
local LOOKS = {
    group = { icon = "Interface\\Icons\\INV_Crown_01" },
    flight = { icon = "Interface\\Icons\\Ability_Mount_Gryphon_01", many = "flights" },
    camping = { icon = "Interface\\Icons\\Spell_Fire_Fire", many = "campfires", title = "Campfire challenge" },
    streak = { icon = "Interface\\Icons\\Spell_Fire_Fire", many = "streaks", title = "Streak" },
    lightning = { icon = "Interface\\Icons\\Spell_Nature_Lightning", many = "Lightning games", title = "Lightning" },
    quick = { icon = "Interface\\Icons\\INV_Misc_Book_09", many = "Quick play games", title = "Quick play" },
    daily = { icon = "Interface\\Icons\\INV_Misc_Note_06", title = "Daily question" },
}

local function kindOf(entry) return entry.kind == "run" and entry.run.mode or "group" end
-- The saved table itself, so a selection survives new games and filters.
local function idOf(entry) return entry.run or entry.game or entry.result.id end
local function valueOf(run) return tonumber(run.mode == "streak" and run.best or run.correct) or 0 end
-- Runs worth comparing: same kind, and the same length for Lightning.
local function alike(a, b) return a.mode == b.mode and (a.mode ~= "lightning" or a.length == b.length) end

local function gameLength(rounds, perRound)
    rounds, perRound = tonumber(rounds), tonumber(perRound)
    if not rounds or not perRound or rounds < 1 or perRound < 1 then return "Length not recorded" end
    if rounds == 1 then return perRound .. (perRound == 1 and " question" or " questions"), perRound end
    return rounds .. " rounds of " .. perRound, rounds * perRound
end

local function duration(seconds)
    seconds = tonumber(seconds)
    if not seconds then return nil end
    return seconds < 60 and seconds .. "s" or math.floor(seconds / 60) .. "m " .. seconds % 60 .. "s"
end

local function describeRun(run)
    local look = LOOKS[run.mode] or LOOKS.quick
    local out = { icon = look.icon, title = look.title, missed = run.missed, run = run,
        right = tonumber(run.correct) or 0, of = tonumber(run.answered) or 0, best = tonumber(run.best) or 0 }
    out.score = out.right .. " of " .. out.of
    if run.mode == "flight" then
        local from, to = ns.Records.Place(run.from), ns.Records.Place(run.to)
        out.title = from and to and (from .. " to " .. to) or "Flight"
        local took = duration(run.seconds)
        out.info = took and ("Flight, " .. took) or "Flight"
    elseif run.mode == "camping" then out.info = run.zone or "By the fire"
    elseif run.mode == "lightning" then out.info = (run.length or 60) .. " seconds"
    elseif run.mode == "streak" then
        out.info = run.ended and ("Ended on " .. run.ended) or "Stopped while ahead"
        out.score = out.best .. " in a row"
        local _, spec = ns.Flair.StreakTier(out.best)
        if spec then out.icon = spec.icon end
    elseif run.mode == "daily" then
        out.score = out.right > 0 and "Right" or "Wrong"
        out.info = out.right > 0 and ("Right, " .. out.best .. (out.best == 1 and " day" or " days") .. " running") or "Streak over"
        out.bestLabel = "days running"
    else out.info = run.setup or "Endless" end
    return out
end

-- A hosted or Party game, with its standings.
local function describeGroup(entry)
    local self = me()
    local rows, out = {}, { icon = LOOKS.group.icon, rows = {} }
    local source = entry.game or entry.result
    for _, row in ipairs(type(source.rows) == "table" and source.rows or {}) do
        rows[#rows + 1] = { key = row.key, name = row.name, total = row.total or 0, bestStreak = row.bestStreak,
            rank = entry.result and row.rank or nil }
    end
    if entry.game then
        local channel = ns.Game.CHANNELS[source.channel]
        out.title = (source.practice and "Practice" or channel and channel.label or "Chat") .. " game"
        out.length, out.of = gameLength(source.rounds, source.perRound)
        out.players, out.host, out.missed = source.players or #rows, "you", source.missed
    else
        out.title = "Party game"
        out.length, out.of = gameLength(source.config and source.config.rounds, source.config and source.config.perRound)
        out.players, out.host = #rows, ns.DisplayName(tostring(source.host))
        out.missed = ns.Records.MissedIn(source.id)
    end
    ranked(rows)
    local names, mine = {}, nil
    for _, row in ipairs(rows) do
        row.mine = self and row.key == self.key
        if row.mine then mine = row end
        if row.total > 0 and row.total == rows[1].total then names[#names + 1] = ns.DisplayName(row.name) end
        out.rows[#out.rows + 1] = row
    end
    local outcome = #names > 1 and ("Shared win: " .. #names .. " players") or names[1] and ("Winner: " .. names[1]) or "No correct answers"
    out.winnerLine = #names > 0 and ((#names > 1 and "Shared win: " or "Winner: ") .. table.concat(names, ", ")) or outcome
    out.won, out.winners, out.winner = #names > 0, #names, names[1]
    out.info = (mine and ("Hosted by " .. out.host) or outcome) .. ", " .. out.length
    if mine then
        out.right, out.best = mine.total, tonumber(mine.bestStreak)
        out.score = out.of and (mine.total .. " of " .. out.of) or (mine.total .. " right")
        out.tag = ordinal(mine.rank) .. " of " .. math.max(out.players, #rows)
    end
    return out
end

local function describe(entry) return entry.kind == "run" and describeRun(entry.run) or describeGroup(entry) end

-- A finished game as one line of chat, and its name for the menu.
function ns.HistoryLine(entry)
    local d = describe(entry)
    local score = d.right and (d.of and (d.right .. " of " .. d.of .. " right") or (d.right .. " right"))
    if d.run then
        local run, text = d.run, nil
        if run.mode == "streak" then return d.best > 0 and ns.Share.Line(d.best, run.new and "new") or nil, d.title end
        if run.mode == "daily" then
            return d.right > 0 and ("Loreforge: daily question right, " .. d.best .. (d.best == 1 and " day" or " days") .. " running.")
                or "Loreforge: the daily question got me this time.", d.title
        elseif run.mode == "flight" then text = score .. " on a flight" .. (d.title ~= "Flight" and (", " .. d.title) or "")
        elseif run.mode == "camping" then
            local zone = ns.Records.Place(run.zone)
            text = score .. " at a campfire" .. (zone and (" in " .. zone) or "")
        elseif run.mode == "lightning" then text = score .. " in " .. (run.length or 60) .. " seconds of Lightning"
        else text = score .. " in Quick play" end
        return "Loreforge: " .. text .. (run.new and ", a new best." or "."), d.title
    end
    local game = (d.title:find("^[AEIOU]") and "an " or "a ") .. d.title
    if score then return "Loreforge: " .. (d.players > 1 and d.tag and (d.tag .. " in " .. game .. ", " .. score) or (score .. " in " .. game)) .. ".", d.title end
    if d.winners == 1 then return "Loreforge: " .. d.winner .. " won " .. game .. ".", d.title end
    return d.winners > 1 and ("Loreforge: " .. d.winners .. " players shared the win in " .. game .. ".") or nil, d.title
end

-- "New best", or the place among games like it.
local function tagOf(run, runs)
    if run.new then return "New best" end
    if run.mode == "daily" then return nil end
    local place, of, value = 1, 0, valueOf(run)
    for _, other in ipairs(runs) do
        if alike(run, other) then
            of = of + 1
            if valueOf(other) > value then place = place + 1 end
        end
    end
    return of > 1 and (ordinal(place) .. " of " .. of) or nil
end

local function choose(button, on)
    T.Border(button, on and "selected" or "edge")
    if button.Text then T.Text(button.Text, on and "selected" or "text") end
end

-- A button only as wide as its words.
local function chip(parent)
    local b = UI.Button(parent, 60, 28)
    b.Fit = function(self, text)
        self:SetText(text)
        local width = self.Text.GetStringWidth and self.Text:GetStringWidth()
        if type(width) ~= "number" or width <= 0 or (issecretvalue and issecretvalue(width)) then width = #text * 7 end
        self:SetWidth(math.ceil(width) + 20)
    end
    return b
end

-- ── History ────────────────────────────────────────────────────────────────

local ENTRY, DAY, DETAIL = 47, 24, 372

function ns.BuildHistory(host)
    local L = ns.HostLayout
    local view = CreateFrame("Frame", nil, host)
    view:SetAllPoints()
    view.filter = "all"
    view.empty = label(view, "GameFontHighlight", "muted", 500)
    view.empty:SetPoint("TOPLEFT", 18, TOP - 48)

    view.chips = {}
    local previous
    for _, spec in ipairs(FILTERS) do
        if spec[1] ~= "camping" or (ns.Campfire and ns.Campfire.Supported()) then
            local b = chip(view)
            b.key, b.name = spec[1], spec[2]
            if previous then b:SetPoint("LEFT", previous, "RIGHT", 6, 0) else b:SetPoint("TOPLEFT", 18, TOP) end
            b:SetScript("OnClick", function(self)
                view.filter = self.key
                view.scroll.bar:SetValue(0)
                view.Refresh()
            end)
            view.chips[#view.chips + 1], previous = b, b
        end
    end

    local top, height = TOP - 38, L.height + TOP - 38 - 18
    local listWidth = L.width - 36 - DETAIL - 24
    local scroll, list, setHeight = ns.ScrollArea(view, 18, top, listWidth, height)
    view.scroll, view.list, view.entries, view.days = scroll, list, {}, {}
    -- Only what fits is drawn; scrolling deals the same buttons out again.
    local pool = math.ceil(height / (ENTRY + 4)) + 2
    for i = 1, pool do
        local b = UI.Button(list, listWidth, ENTRY)
        b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(30, 30); b.icon:SetPoint("LEFT", 9, 0)
        b.Text:ClearAllPoints(); b.Text:SetPoint("TOPLEFT", 49, -8); b.Text:SetJustifyH("LEFT"); b.Text:SetWidth(listWidth - 155)
        if b.Text.SetWordWrap then b.Text:SetWordWrap(false) end
        b.sub = label(b, "GameFontHighlightSmall", "muted", listWidth - 145); b.sub:SetPoint("TOPLEFT", 49, -26)
        b.score = label(b, "GameFontNormal", "flavour", 100); b.score:SetPoint("TOPRIGHT", -10, -8); b.score:SetJustifyH("RIGHT")
        b.tag = label(b, "GameFontHighlightSmall", "accent", 90); b.tag:SetPoint("TOPRIGHT", -10, -26); b.tag:SetJustifyH("RIGHT")
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnClick", function(self, button)
            view.selected = self.id; view.Refresh()
            if button == "RightButton" then ns.Share.OpenGame(nil, view.chosen) end
        end)
        view.entries[i] = b
        view.days[i] = label(list, "GameFontHighlightSmall", "accent", listWidth)
    end

    local box = CreateFrame("Frame", nil, view, "BackdropTemplate")
    box:SetPoint("TOPLEFT", L.width - 18 - DETAIL, top); box:SetSize(DETAIL, height)
    T.Surface(box, "raised", "edge")
    local inner = DETAIL - 32
    local detailScroll, detail, setDetail = ns.ScrollArea(box, 14, -12, inner, height - 24)
    view.detail, detail.box = detail, box
    local function wrapped(font, role)
        local fs = label(detail, font, role, inner)
        if fs.SetWordWrap then fs:SetWordWrap(true) end
        return fs
    end
    detail.title, detail.sub = wrapped("GameFontNormalLarge", "flavour"), wrapped("GameFontHighlightSmall", "muted")
    detail.title:SetWidth(inner - 30)
    detail.share = ns.Share.Icon(detail, function(self) ns.Share.OpenGame(self, view.chosen) end,
        "Post this game to party or guild chat. Right-clicking a game in the list works too.")
    detail.share:SetPoint("TOPLEFT", inner - 24, 0)
    detail.stats = {}
    for i = 1, 3 do
        local value, name = label(detail, "GameFontNormalHuge", "accent", 105), label(detail, "GameFontHighlightSmall", "muted", 110)
        name:SetPoint("TOPLEFT", value, "BOTTOMLEFT", 0, -2)
        detail.stats[i] = { value = value, name = name }
    end
    detail.mine = wrapped("GameFontHighlight", "muted")
    local function section()
        local s = { line = T.Fill(detail:CreateTexture(nil, "ARTWORK"), "edge"), title = label(detail, "GameFontNormal", "flavour", inner) }
        s.line:SetSize(inner, 1)
        return s
    end
    detail.standings, detail.recent, detail.away = section(), section(), section()
    detail.winner = wrapped("GameFontHighlight", "accent")
    detail.rows, detail.bars, detail.missed = {}, {}, {}
    for i = 1, DETAIL_ROWS do
        local row = CreateFrame("Frame", nil, detail)
        row:SetSize(inner, 20)
        row.name = label(row, "GameFontHighlight", "text", inner - 80); row.name:SetPoint("LEFT", 0, 0)
        row.score = label(row, "GameFontHighlightSmall", "muted", 70); row.score:SetPoint("RIGHT", 0, 0); row.score:SetJustifyH("RIGHT")
        detail.rows[i] = row
    end
    for i = 1, BARS do
        local bar = CreateFrame("Frame", nil, detail)
        bar.fill = bar:CreateTexture(nil, "ARTWORK"); bar.fill:SetAllPoints()
        bar.value = label(bar, "GameFontHighlightSmall", "text", 30)
        bar.value:SetPoint("BOTTOM", bar, "TOP", 0, 2); bar.value:SetJustifyH("CENTER")
        detail.bars[i] = bar
    end

    local function drawDetail(entry)
        local d = describe(entry)
        local y = 0
        local function put(fs, text, gap)
            fs:SetText(text); fs:Show(); fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", 0, -y)
            y = y + math.ceil(fs:GetStringHeight() or 14) + (gap or 4)
        end
        local function open(s, text)
            y = y + 8
            s.line:ClearAllPoints(); s.line:SetPoint("TOPLEFT", 0, -y); s.line:Show()
            y = y + 10
            put(s.title, text, 6)
        end
        for _, s in ipairs({ detail.standings, detail.recent, detail.away }) do s.line:Hide(); s.title:Hide() end
        put(detail.title, d.title)
        detail.share:SetShown(ns.Share.Enabled() and ns.HistoryLine(entry) ~= nil)
        put(detail.sub, dayName(entry.date) .. ", " .. clock(entry.date) .. " · " .. d.info, 12)
        if d.right then
            local figures = { { tostring(d.right), d.of and ("right of " .. d.of) or "right" }, { d.of and percent(d.right, d.of) or "-", "accuracy" },
                { d.best and tostring(d.best) or "-", d.bestLabel or "best streak" } }
            for i, stat in ipairs(detail.stats) do
                stat.value:ClearAllPoints(); stat.value:SetPoint("TOPLEFT", (i - 1) * 114, -y)
                stat.value:SetText(figures[i][1]); stat.name:SetText(figures[i][2]); stat.value:Show(); stat.name:Show()
            end
            y = y + 40
            detail.mine:Hide()
        else
            for _, stat in ipairs(detail.stats) do stat.value:Hide(); stat.name:Hide() end
            put(detail.mine, "You didn't play in this game.")
        end

        if d.rows then
            open(detail.standings, "Standings")
            put(detail.winner, (d.won and "|TInterface\\Icons\\INV_Crown_01:16|t " or "") .. d.winnerLine, 6)
        else detail.winner:Hide() end
        for i, row in ipairs(detail.rows) do
            local data = d.rows and d.rows[i]
            row:SetShown(data ~= nil)
            if data then
                row:ClearAllPoints(); row:SetPoint("TOPLEFT", 0, -y); y = y + 21
                row.name:SetText(data.rank .. ".  " .. ns.DisplayName(data.name) .. (data.mine and " (you)" or ""))
                local medal = data.total > 0 and MEDALS[data.rank]
                if data.mine then T.Text(row.name, "selected")
                elseif medal then row.name:SetTextColor(medal[1], medal[2], medal[3]) else T.Text(row.name, "text") end
                row.score:SetText(data.total .. (data.total == 1 and " pt" or " pts"))
            end
        end

        -- The last few like it, oldest on the left.
        local like, many = {}, d.run and LOOKS[d.run.mode] and LOOKS[d.run.mode].many
        if many then
            for _, run in ipairs(ns.Records.Runs()) do
                if #like < BARS and alike(d.run, run) then table.insert(like, 1, run) end
            end
        end
        if #like < 2 then like = {} end
        if #like > 0 then
            open(detail.recent, "Your last " .. #like .. " " .. many)
            local most = 1
            for _, run in ipairs(like) do most = math.max(most, valueOf(run)) end
            for i, run in ipairs(like) do
                local bar, this = detail.bars[i], run == d.run
                bar:ClearAllPoints(); bar:SetPoint("BOTTOMLEFT", detail, "TOPLEFT", (i - 1) * 34, -(y + 66))
                bar:SetSize(29, math.max(2, math.floor(valueOf(run) / most * 50)))
                T.Fill(bar.fill, this and "selected" or "edge")
                bar.value:SetText(tostring(valueOf(run))); T.Text(bar.value, this and "selected" or "muted")
            end
            y = y + 72
        end
        for i, bar in ipairs(detail.bars) do bar:SetShown(like[i] ~= nil) end

        local missed = type(d.missed) == "table" and d.missed or {}
        if #missed > 0 then open(detail.away, #missed == 1 and "The one that got away" or "The ones that got away") end
        for i = 1, math.max(#missed, #detail.missed) do
            local line = detail.missed[i]
            if not line then
                line = { q = wrapped("GameFontHighlight", "text"), a = wrapped("GameFontHighlight", "text") }
                line.a:SetTextColor(0.56, 0.77, 0.42)
                detail.missed[i] = line
            end
            if missed[i] then put(line.q, missed[i].q, 2); put(line.a, missed[i].a, 10) else line.q:Hide(); line.a:Hide() end
        end
        setDetail(y, view.drawn == idOf(entry))
        view.drawn = idOf(entry)
    end

    local items, runs = {}, {}
    local function bind()
        if InCombatLockdown() then return end
        local from = scroll:GetVerticalScroll() or 0
        local shown, days = 0, 0
        for _, item in ipairs(items) do
            if item.y + item.h > from and item.y < from + height then
                if item.day then
                    days = days + 1
                    local fs = view.days[days]
                    if fs then fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", 2, -item.y - 7); fs:SetText(item.day); fs:Show() end
                elseif shown < pool then
                    shown = shown + 1
                    local b, d = view.entries[shown], describe(item.entry)
                    local tag = d.tag or d.run and tagOf(d.run, runs)
                    b.id = idOf(item.entry)
                    b:ClearAllPoints(); b:SetPoint("TOPLEFT", 0, -item.y); b:Show()
                    b.icon:SetTexture(d.icon); b:SetText(d.title)
                    b.sub:SetText(clock(item.entry.date) .. " · " .. d.info)
                    b.score:SetText(d.score or ""); b.tag:SetText(tag or "")
                    if tag == "New best" then b.tag:SetTextColor(1, 0.82, 0.2) else T.Text(b.tag, "muted") end
                    choose(b, b.id == view.selected)
                end
            end
        end
        for i = shown + 1, pool do view.entries[i]:Hide() end
        for i = days + 1, pool do view.days[i]:Hide() end
    end
    scroll.bar:HookScript("OnValueChanged", bind)

    view.Refresh = function()
        local entries, counts = ns.HistoryEntries(), {}
        runs = ns.Records.Runs()
        for _, entry in ipairs(entries) do counts[kindOf(entry)] = (counts[kindOf(entry)] or 0) + 1 end
        counts.all = #entries
        for _, b in ipairs(view.chips) do
            b:Fit(b.name .. " " .. (counts[b.key] or 0))
            choose(b, b.key == view.filter)
        end
        items = {}
        local y, day, first, chosen = 0, nil, nil, nil
        for _, entry in ipairs(entries) do
            if view.filter == "all" or kindOf(entry) == view.filter then
                local name = dayName(entry.date)
                if name ~= day then
                    day = name
                    items[#items + 1] = { day = name, y = y, h = DAY }; y = y + DAY
                end
                items[#items + 1] = { entry = entry, y = y, h = ENTRY }; y = y + ENTRY + 4
                first = first or entry
                if idOf(entry) == view.selected then chosen = entry end
            end
        end
        chosen = chosen or first
        view.selected, view.chosen = chosen and idOf(chosen), chosen
        view.empty:SetShown(not chosen)
        view.empty:SetText(#entries == 0 and "No finished games yet. Play one and it shows up here." or "None of these yet.")
        box:SetShown(chosen ~= nil)
        setHeight(y, true)
        bind()
        if chosen then drawDetail(chosen) end
    end
    view:Hide()
    return view
end

-- ── Hall of Fame ───────────────────────────────────────────────────────────

local BOARD = { { 10, 44 }, { 56, 190 }, { 256, 110 }, { 372, 268 }, { 650, 104 }, { 762, 110 } }
local HOSTED = { { 10, 300 }, { 330, 70 }, { 430, 70 }, { 530, 80 }, { 630, 90 }, { 740, 120 } }
local LAST_COLUMN = { streak = "Badge and date", flight = "Route and date", daily = "Record" }

-- Where and when a record was set.
local function recordDetail(kind, record)
    if not record then return "" end
    if kind == "daily" then return "Best " .. (record.best or record.value) end
    local when, what = short(record.at), nil
    if kind == "streak" then
        local _, spec = ns.Flair.StreakTier(record.value)
        what = spec and spec.label
    elseif kind == "flight" then
        local from, to = ns.Records.Place(record.from), ns.Records.Place(record.to)
        what = from and to and (from .. " to " .. to)
    end
    return what and when and (what .. ", " .. when) or what or when or ""
end

local function hostedRows()
    local rows = {}
    for key, record in pairs(ns.db.records[ns.era]) do
        if type(record) == "table" then rows[#rows + 1] = { key = key, record = record } end
    end
    table.sort(rows, ns.RecordOrder)
    return rows
end

function ns.BuildRecords(host)
    local L = ns.HostLayout
    local view = CreateFrame("Frame", nil, host)
    view:SetAllPoints()
    view.kind, view.filter = "streak", "ALL"

    -- A card for each record; picking one opens its leaderboard.
    view.bests = {}
    view.Pick = function(kind) view.kind = kind; view.bar:SetValue(0); view.Refresh() end
    local order = ns.Records.Order()
    local width = math.floor((L.width - 36 - GAP * (#order - 1)) / #order)
    for index, kind in ipairs(order) do
        local cell = CreateFrame("Button", nil, view, "BackdropTemplate")
        cell:SetSize(width, 100)
        cell:SetPoint("TOPLEFT", 18 + (index - 1) * (width + GAP), TOP)
        T.Surface(cell, "raised", "edge")
        cell.icon = cell:CreateTexture(nil, "ARTWORK")
        cell.icon:SetSize(26, 26); cell.icon:SetPoint("TOPLEFT", 10, -10)
        cell.icon:SetTexture(ns.Records.KINDS[kind].icon)
        cell.text = label(cell, "GameFontHighlight", "text", width - 50); cell.text:SetPoint("TOPLEFT", 43, -16)
        cell.value = label(cell, "GameFontNormalHuge", "accent", width - 20); cell.value:SetPoint("TOPLEFT", 10, -45)
        cell.detail = label(cell, "GameFontHighlightSmall", "muted", width - 42); cell.detail:SetPoint("TOPLEFT", 10, -76)
        cell.mode = kind
        cell:SetScript("OnEnter", function(self)
            local best = ns.Quick and ns.Quick.BestLine(kind)
            if not (best and GameTooltip) then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(best.text, T.Unpack("accent"))
            for _, line in ipairs(best.detail or {}) do GameTooltip:AddLine(line, 1, 1, 1, true) end
            GameTooltip:Show()
        end)
        cell:SetScript("OnLeave", function(self)
            if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        end)
        cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        cell:SetScript("OnClick", function(_, button)
            if button == "RightButton" then ns.Share.OpenRecords(nil, kind); return end
            view.Pick(kind)
        end)
        cell.share = ns.Share.Icon(cell, function(self) ns.Share.OpenRecords(self, kind) end,
            "Post this record to party or guild chat. Right-clicking the card works too.")
        cell.share:SetPoint("BOTTOMRIGHT", -5, 5)
        view.bests[index] = cell
    end

    local row = TOP - 110
    view.leaderboardHeading = label(view, "GameFontNormalLarge", "flavour", 400)
    view.leaderboardHeading:SetPoint("TOPLEFT", 18, row - 7)
    view.filters = {}
    for i, spec in ipairs({ { "GUILD", "Guild" }, { "PARTY", "Party" }, { "ALL", "All" } }) do
        local b = UI.Button(view, 64, 28)
        b:SetPoint("TOPRIGHT", -18 - (i - 1) * 70, row)
        b:SetText(spec[2]); b.key = spec[1]
        b:SetScript("OnClick", function(self) view.filter = self.key; view.bar:SetValue(0); view.Refresh() end)
        view.filters[i] = b
    end

    view.heads = {}
    for c = 1, 6 do view.heads[c] = label(view, "GameFontHighlightSmall", "muted", 100) end
    local listTop = row - 58
    local scroll, list, setHeight = ns.ScrollArea(view, 18, listTop, L.width - 46, L.height + listTop - 58)
    view.bar = scroll.bar
    view.rows = {}
    local function line(i)
        if view.rows[i] then return view.rows[i] end
        local r = CreateFrame("Frame", nil, list)
        r:SetSize(L.width - 46, 30); r:SetPoint("TOPLEFT", 0, -(i - 1) * 30)
        r.band = T.Fill(r:CreateTexture(nil, "BACKGROUND"), "raised"); r.band:SetAllPoints()
        r.edge = T.Fill(r:CreateTexture(nil, "BORDER"), "selected")
        r.edge:SetPoint("TOPLEFT"); r.edge:SetPoint("BOTTOMLEFT"); r.edge:SetWidth(2)
        r.cells = {}
        for c = 1, 6 do r.cells[c] = label(r, "GameFontHighlight", "muted", 100) end
        view.rows[i] = r
        return r
    end
    view.empty = label(view, "GameFontHighlight", "muted", 640)
    view.copy = UI.Button(view, 150, 30)
    view.copy:SetPoint("BOTTOMLEFT", 18, 16); view.copy:SetText("Copy as text")
    view.copy:SetScript("OnClick", ns.ShowRecords)
    view.sub = label(view, "GameFontHighlightSmall", "muted", 560)
    view.sub:SetPoint("LEFT", view.copy, "RIGHT", 14, 0)

    local function drawCards(hosted)
        local self = me()
        for _, cell in ipairs(view.bests) do
            local kind = cell.mode
            local name, value, place, of, detail = ns.Records.KINDS[kind].name, nil, nil, 0, nil
            if kind == "games" then
                local wins, games = ns.Records.Hosted()
                value = games > 0 and (wins .. (wins == 1 and " win" or " wins")) or nil
                of = #hosted
                for i, entry in ipairs(hosted) do if self and entry.key == self.key then place = i end end
                detail = games > 0 and (games .. (games == 1 and " game" or " games")) or "None yet"
            else
                local board = ns.Records.Board(kind, "ALL")
                of = #board
                for _, entry in ipairs(board) do
                    if entry.mine then place, value, detail = entry.rank, tostring(entry.value), kind == "flight" and short(entry.record.at) or recordDetail(kind, entry.record) end
                end
                if kind == "daily" then value = value or "0" end
                if kind == "lightning" then
                    name = name .. " " .. (ns.db.qpLightning or 60) .. "s"
                    detail = detail or ("None at " .. (ns.db.qpLightning or 60) .. "s yet")
                elseif kind == "streak" then
                    local _, spec = ns.Flair.StreakTier(tonumber(value))
                    cell.icon:SetTexture(spec and spec.icon or ns.Records.KINDS.streak.icon)
                end
            end
            cell.share:SetShown(ns.Share.Enabled() and ns.Records.Line(kind) ~= nil)
            cell.text:SetText(name)
            cell.value:SetText(value or "-")
            local first = place == 1 and of > 1
            cell.detail:SetText(place and of > 1 and (ordinal(place) .. " of " .. of) or detail or "None yet")
            if first then cell.detail:SetTextColor(MEDALS[1][1], MEDALS[1][2], MEDALS[1][3]) else T.Text(cell.detail, "muted") end
            T.Border(cell, kind == view.kind and "selected" or "edge")
        end
    end

    view.Refresh = function()
        local hosted, self = hostedRows(), me()
        local kind = view.kind
        local games = kind == "games"
        drawCards(hosted)
        view.leaderboardHeading:SetText(games and "Games you hosted" or (ns.Records.KINDS[kind].name .. " leaderboard"))
        for i, b in ipairs(view.filters) do
            b:SetShown(not games)
            choose(b, b.key == view.filter)
        end
        local columns = games and HOSTED or BOARD
        local names = games and { "Player", "Wins", "Games", "Correct", "Accuracy", "Best streak" }
            or { "", "Player", kind == "lightning" and ("Right in " .. (ns.db.qpLightning or 60) .. "s") or ns.Records.KINDS[kind].name,
                LAST_COLUMN[kind] or "Date", "From", "Last heard" }
        for c, head in ipairs(view.heads) do
            head:ClearAllPoints(); head:SetPoint("TOPLEFT", 18 + columns[c][1], row - 38)
            head:SetWidth(columns[c][2]); head:SetText(names[c])
        end
        local rows = games and hosted or ns.Records.Board(kind, view.filter)
        local shown = math.min(#rows, FAME_ROWS)
        for i = 1, shown do
            local r, data = line(i), rows[i]
            local rank, mine, values = i, data.mine, nil
            if games then
                local p = data.record
                mine = self and data.key == self.key
                local correct = tonumber(p.correct) or 0
                values = { i .. ".  " .. ns.DisplayName(p.name or data.key), tostring(p.wins or 0), tostring(p.games or 0),
                    tostring(correct), percent(correct, tonumber(p.answered) or 0), tostring(p.bestStreak or 0) }
            else
                rank = data.rank
                values = { tostring(rank), ns.DisplayName(data.name), tostring(data.value), recordDetail(kind, data.record),
                    data.from, data.mine and "" or heardText(data.heard) }
            end
            for c, cell in ipairs(r.cells) do
                cell:ClearAllPoints(); cell:SetPoint("LEFT", columns[c][1], 0); cell:SetWidth(columns[c][2]); cell:SetText(values[c])
                T.Text(cell, "muted")
            end
            local nameCell, scoreCell = r.cells[games and 1 or 2], r.cells[games and 2 or 3]
            T.Text(nameCell, mine and "selected" or "text"); T.Text(scoreCell, "accent")
            local medal = MEDALS[rank]
            if medal and (not games or (tonumber(data.record.wins) or 0) > 0) and not (games and mine) then
                r.cells[1]:SetTextColor(medal[1], medal[2], medal[3])
            end
            r.band:SetShown(mine or i % 2 == 0); r.edge:SetShown(mine == true)
            r:Show()
        end
        for i = shown + 1, #view.rows do view.rows[i]:Hide() end
        setHeight(shown * 30, true)
        -- A line under a short board says how it fills up.
        local hint
        if games then hint = shown == 0 and "Host a game and everyone who plays lands here."
        elseif shown == 0 then hint = "Nothing here yet. Play a round and yours goes up first."
        elseif shown == 1 and rows[1].mine and ns.db.showRecords ~= false then
            hint = "Other Loreforge players in your party and guild show up here."
        end
        view.empty:SetShown(hint ~= nil); view.empty:SetText(hint or "")
        view.empty:ClearAllPoints(); view.empty:SetPoint("TOPLEFT", 28, listTop - shown * 30 - 12)
        view.sub:SetText(games and "Everyone who has played in games hosted on this account." or "")
        view.copy:SetShown(games)
    end
    view:Hide()
    return view
end

-- Straight to one game, or to one record, from wherever it was played.
function ns.OpenHistoryAt(run)
    ns.OpenHost("history")
    local view = ns.hostFrame and ns.hostFrame.history
    if not view or InCombatLockdown() or not run then return end
    view.filter, view.selected = run.mode, run
    view.scroll.bar:SetValue(0); view.Refresh()
end

function ns.OpenRecordAt(kind)
    ns.OpenHost("records")
    local view = ns.hostFrame and ns.hostFrame.records
    if not view or InCombatLockdown() then return end
    view.Pick(ns.Records.KINDS[kind] and kind or "streak")
end
