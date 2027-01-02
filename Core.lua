local addonName, ns = ...
local HC = ns.HammerCore
local function partyReport()
    if not (ns.Party and ns.Party.Report) then return "" end
    local ok, report = pcall(ns.Party.Report)
    return "\n\n" .. (ok and report or ("Party diagnostics failed: " .. tostring(report)))
end
ns.DEFAULTS = { rounds = 1, perRound = 15, seconds = 20, channel = "PARTY", difficulty = "mixed", replayRecords = true,
    autoMode = true, questionGap = 5, idleLimit = 3, readyCheck = true, readySeconds = 30, hostParticipates = true,
    compactChoices = false, hostAutoMinimise = true, questionArt = true, roundIntro = true, sound = true, hostScale = 1, playerScale = 1,
    windowOpacity = 1, storybook = true, livelyAnimations = true, tavernBanter = true, streakFlair = true,
    shareButton = true, shareStreaks = "ALL", shareFrom = 10, showStreaks = true,
    setupTab = "game", seasonBoost = 3, seasonHide = true }
-- Setup ranges. The engine and Party protocol accept wider values from older
-- clients; the setup controls offer what makes a sensible game.
ns.LIMITS = { rounds = { 1, 10, 1 }, perRound = { 1, 50, 1 }, seconds = { 5, 60, 5 }, questionGap = { 3, 30, 1 },
    idleLimit = { 0, 10, 1 }, readySeconds = { 5, 60, 5 } }
-- Where the player left a window, as its top left corner. Place goes back
-- there, or to the spot given when it hasn't been moved.
function ns.SavePlace(key, frame)
    local left, top = frame:GetLeft(), frame:GetTop()
    if type(left) == "number" and type(top) == "number" then ns.db[key] = { left, top } end
end
function ns.Place(key, frame, ...)
    local at = ns.db[key]
    frame:ClearAllPoints()
    if type(at) == "table" and type(at[1]) == "number" and type(at[2]) == "number" then
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", at[1], at[2])
    else
        frame:SetPoint(...)
    end
end

HC:Init({
    name = "Loreforge", command = "loreforge", aliases = { "lf" }, savedVariable = "LoreforgeDB",
    icon = "Interface\\Icons\\INV_Misc_Book_09", db = function() return ns.db end,
    -- Painted window themes; the player picks in the settings footer.
    skins = { default = "ivy" },
    whatsNew = ns.WHATS_NEW,
    -- Flight challenge and the takeoff prompt; LibTaxiData is a dependency.
    flights = true,
    resetSettings = function()
        local records, serial = ns.db.records, ns.db.gameSerial
        LoreforgeDB = { records = records, gameSerial = serial, matches = ns.db.matches, partySerial = ns.db.partySerial,
            lastParty = ns.db.lastParty, pendingMatches = ns.db.pendingMatches, games = ns.db.games, activeGame = ns.db.activeGame,
            quickBests = ns.db.quickBests, runs = ns.db.runs, missedByMatch = ns.db.missedByMatch,
            sharedRecords = ns.db.sharedRecords, recordsAsked = ns.db.recordsAsked, daily = ns.db.daily, dailySchedule = ns.db.dailySchedule }
        ReloadUI()
    end,
    clientLabel = function() return ns.era == "classic" and "WoW Forever" or "Retail" end,
    diagnostics = function() return "Client: " .. tostring(ns.era) .. "\nQuestions: " .. #HC.QUIZ
        .. "\nGame: " .. (ns.game and ns.game.phase or "not loaded")
        .. "\nPacing: " .. (ns.game and ns.game.config and ns.game.config.autoMode and "Auto-advance" or "Host-paced")
        .. "\nDelivery: " .. (ns.game and ns.game.config and ns.game.config.manualSend and "Click-to-send fallback" or "Automatic")
        .. "\nChannel: " .. (ns.game and ns.game.config and ns.game.config.channel or ns.db.channel)
        .. "\nHost status: " .. (ns.game and ns.game.reason or "Ready")
        .. "\nLast unmatched quiz sender: " .. (ns.lastUnmatched or "None")
        .. (ns.Quick and ("\n" .. ns.Quick.Report()) or "")
        .. partyReport() end,
    status = function() return ns.game and ("Game: " .. ns.game.phase) or "Ready to host" end,
    troubleshooting = function(panel, y) return ns.Probe.Troubleshooting(panel, y) end,
    about = { note = "AT THE TAVERN", action = "Open the book", tips = {
        "Have you considered reading the quest text?", "The real loot was knowing who dropped it.",
        "Someone in this party has memorised every boss line.", "The Headless Horseman has requested a rematch." } },
    railButton = { label = "Back to game", run = function() HC.Settings:Hide(); ns.OpenMain() end },
    -- Left-click: the window, or Quick play when solo if that's the setting.
    -- The label is read as the tooltip opens, so it follows the setting.
    minimap = { leftClick = function() ns.MinimapLeftClick() end,
        leftClickLabel = setmetatable({}, { __tostring = function()
            return ns.SoloLeftClickQuick() and "Quick play" or "open Loreforge"
        end }),
        -- After HammerCore's "Loreforge settings": Hall of Fame, the daily
        -- and the Quick play modes.
        menu = function() return ns.QuickCard and ns.QuickCard.MenuItems() or {} end },
    visibilityMinimap = function(panel, y)
        local _
        _, y = HC.UI.Dropdown(panel, "Minimap left-click when solo", "What a click on the minimap button opens when you're not in a group.", y,
            { "WINDOW", "QUICK" }, { "Loreforge window", "Quick play" },
            function() return ns.db.soloLeftClick end, function(value) ns.db.soloLeftClick = value end,
            nil, nil, 140)
        return y
    end,
})
ns.DEFAULTS.soloLeftClick = "WINDOW"

-- Not in a party or raid.
function ns.Solo()
    return not ((IsInGroup and IsInGroup()) or (IsInRaid and IsInRaid()))
end
function ns.SoloLeftClickQuick()
    return ns.db ~= nil and ns.db.soloLeftClick == "QUICK" and ns.Solo()
end
function ns.MinimapLeftClick()
    if ns.SoloLeftClickQuick() and ns.QuickCard then ns.QuickCard.Toggle() else ns.OpenMain() end
end
-- Loreforge's main action is the game table; settings remain a separate command.
HC.Commands.byName[""].help = "Open Loreforge, or the Party game you joined"
HC.Commands.byName[""].run = function() ns.OpenMain() end
function ns.OpenMain(tab)
    if not tab and ns.Party and ns.Party.client and (ns.Party.client.joined or ns.Party.client.model.state == "invitation") and ns.Party.client.model.state~="finished"
        and ns.Party.client.model.state~="stopped" and ns.Player then
        ns.Party.viewHistory=false;ns.Player.Render(ns.Party.client.model);ns.Player.Show()
    else ns.OpenHost(tab) end
end

-- Window opacity: the body fill of every Loreforge window, solid by default.
-- Snaps to 5% steps from 50% to 100%; nil for anything unreadable.
local MIN_WINDOW_OPACITY, MAX_WINDOW_OPACITY = 0.5, 1
local function windowOpacity(value)
    value = tonumber(value)
    if not value or value ~= value then return nil end
    value = math.floor(value * 20 + 0.5) / 20
    return math.max(MIN_WINDOW_OPACITY, math.min(MAX_WINDOW_OPACITY, value))
end
function ns.GetWindowOpacity()
    return windowOpacity(ns.db and ns.db.windowOpacity) or ns.DEFAULTS.windowOpacity
end
function ns.SetWindowOpacity(value)
    value = windowOpacity(value)
    if not ns.db or not value then return false end
    ns.db.windowOpacity = value
    if ns.ApplyWindowOpacity then ns.ApplyWindowOpacity() end
    return true
end

-- Short interface sounds, all optional. Kit IDs are shared by Retail and
-- Forever; a missing PlaySound or kit is ignored.
local SOUNDS = { invite = 880, question = 875, tick = 856, correct = 878, wrong = 846, win = 888, finish = 851 }
function ns.Sound(kind)
    if not ns.db or ns.db.sound == false or type(PlaySound) ~= "function" or not SOUNDS[kind] then return end
    pcall(PlaySound, SOUNDS[kind], "SFX")
end

-- Key bindings (Bindings.xml): answer the open question in whichever window
-- is in front, the joined Party game first.
BINDING_HEADER_LOREFORGE = "Loreforge"
for i = 1, 4 do _G["BINDING_NAME_LOREFORGE_ANSWER" .. i] = "Answer " .. i end
function LoreforgeAnswer(index)
    local model = ns.Player and ns.Player.model
    if model and model.joined and model.state == "accepting" then ns.Player.Choose(index); return end
    local g = ns.game
    if g and g.phase == "accepting" and g.config and g.config.hostParticipates then ns.SubmitHostAnswer(tostring(index)); return end
    if ns.QuickCard and ns.QuickCard.Accepting() then ns.Quick.Answer(index) end
end
BINDING_NAME_LOREFORGE_QUICKPLAY = "Quick play"
function LoreforgeQuickPlay() if ns.QuickCard then ns.QuickCard.Toggle() end end
function ns.AnswerKey(index)
    local key = GetBindingKey and GetBindingKey("LOREFORGE_ANSWER" .. index)
    return type(key) == "string" and key ~= "" and key or nil
end
local loginMessage = HC.LoginMessage
HC.LoginMessage = function(coloured) return (loginMessage(coloured):gsub(" for settings,", " for Host game,")) end
HC.Commands:Add({ name = "settings", section = "Core", help = "Open general addon settings", run = function() HC.Settings:Show() end })
HC.Commands:Add({ name = "host", section = "Trivia", help = "Open game setup", run = function() ns.OpenHost("play") end })
HC.Commands:Add({ name = "records", section = "Trivia", help = "Open the Hall of Fame", run = function() ns.OpenHost("records") end })
HC.Commands:Add({ name = "quick", section = "Trivia", help = "Open or close Quick play", run = function() ns.QuickCard.Toggle() end })
HC.Commands:Add({ name = "daily", section = "Trivia", help = "Open today's daily question", run = function() ns.QuickCard.Show("daily") end })

-- The welcome window: a new install sees every row, an update only the rows
-- new since the release it last had. HammerCore adds /lf setup, "Setup on
-- new features" and Run setup again on Visibility.
HC.Welcome:Register({
    banner = "Interface\\AddOns\\Loreforge\\Textures\\welcome-banner.tga",
    bannerSize = { 1024, 256 },
    tagline = "You read the quest text, right?",
    intro = "Host trivia for your party, raid or guild, or play on your own with Quick play.",
    update = "New in 1.3: Quick play, questions on flights and a daily question. Try /lf quick, or right-click the minimap button.",
    rows = {
        { key = "flights", label = "On a flight", since = "1.3.0",
            subtext = "A few questions to pass the time on a taxi.",
            choices = {
                { value = "OFFER", label = "Ask me", sub = "Offer at takeoff",
                    tip = "When you take a flight, a small prompt asks if you'd like some questions. Say no and it leaves you alone until the next flight." },
                { value = "START", label = "Auto-start", sub = "Starts by itself",
                    tip = "Flights long enough for a few questions start a Flight challenge straight away: answer as many as you can before you land." },
                { value = "NONE", label = "Off", sub = "No questions",
                    tip = "Flights stay quiet. You can still start Quick play yourself." },
            },
            get = function() return ns.db and ns.db.qpOnFlights end,
            set = function(value)
                ns.db.qpOnFlights = value
                if ns.QuickCard and ns.QuickCard.RefreshOptions then ns.QuickCard.RefreshOptions() end
            end },
        { key = "daily", label = "Daily question", since = "1.3.0",
            subtext = "A new question every day. Keep your streak going.",
            choices = {
                { value = "on", label = "On", sub = "Offer it at login",
                    tip = "A question pops up once a day when you log in. Answer it right to keep your streak going." },
                { value = "off", label = "Off", sub = "Find it in the menu",
                    tip = "No login prompt. The daily question is still in the minimap menu and on the Play tab." },
            },
            -- The row is the login offer; On also turns the daily back on.
            get = function() return ns.db and ns.db.dailyOffer ~= false and ns.db.dailyOn ~= false and "on" or "off" end,
            set = function(value)
                ns.db.dailyOffer = value == "on"
                if value == "on" then ns.db.dailyOn = true end
                if ns.RefreshHost then ns.RefreshHost() end
            end },
    },
    footer = "You can change these in settings.",
})
local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, loaded)
    if loaded ~= addonName then return end
    if type(LoreforgeDB) ~= "table" then LoreforgeDB = {} end
    ns.db = LoreforgeDB
    local newChannel = ns.db.channel == nil
    -- Rounds used to only divide the game up; now they're themed, so an old
    -- 3 x 5 game becomes a plain 15.
    if ns.db.rounds and ns.db.perRound and not ns.db.themedRoundsMigrated and ns.db.rounds > 1 then
        ns.db.perRound, ns.db.rounds = math.min(50, ns.db.rounds * ns.db.perRound), 1
    end
    ns.db.themedRoundsMigrated = true
    for key, value in pairs(ns.DEFAULTS) do if type(ns.db[key]) ~= type(value) then ns.db[key] = value end end
    -- Auto-advance became the default in 1.1.0; saves from before it held
    -- the old default (off), so turn it on once.
    if ns.db.autoModeVersion ~= 1 then
        ns.db.autoMode, ns.db.autoModeVersion = true, 1
    end
    -- Restore the separate-choice layout on upgrade from the compact default.
    if ns.db.choiceLayoutVersion ~= 1 then
        ns.db.compactChoices, ns.db.choiceLayoutVersion = false, 1
    end
    if ns.db.startCountdownVersion ~= 1 then
        if ns.db.readySeconds == 10 then ns.db.readySeconds = 30 end
        ns.db.startCountdownVersion = 1
    end
    if type(ns.db.categories) ~= "table" then ns.db.categories = {} end
    for _, category in ipairs(ns.Game.CATEGORIES) do
        if ns.db.categories[category[1]] == nil then ns.db.categories[category[1]] = true end
    end
    -- Values from older, wider ranges are clamped to the setup range rather
    -- than reset, so a 20-round host keeps the longest game on offer.
    for key, spec in pairs(ns.LIMITS) do
        local value = ns.db[key]
        if value ~= value then ns.db[key] = ns.DEFAULTS[key]
        else ns.db[key] = math.max(spec[1], math.min(spec[2], math.floor(value))) end
    end
    for _, key in ipairs({ "hostScale", "playerScale" }) do
        local value = ns.db[key]
        if value ~= value or value < 0.7 or value > 1.5 then ns.db[key] = 1 end
    end
    ns.db.windowOpacity = windowOpacity(ns.db.windowOpacity) or ns.DEFAULTS.windowOpacity
    if type(ns.db.games) ~= "table" then ns.db.games = {} end
    if type(ns.db.activeGame) ~= "table" then ns.db.activeGame = nil end
    if not ns.Game.CHANNELS[ns.db.channel] then ns.db.channel = "PARTY" end
    if newChannel then ns.db.channel = ns.SuggestChannel() end
    if ns.db.difficulty ~= "mixed" and ns.db.difficulty ~= "easy" and ns.db.difficulty ~= "hard" then ns.db.difficulty = "mixed" end
    if type(ns.db.records) ~= "table" then ns.db.records = {} end
    ns.era = WOW_PROJECT_ID == (WOW_PROJECT_MAINLINE or 1) and "retail" or "classic"
    local interface = select(4, GetBuildInfo())
    if type(interface) == "number" and interface >= 16000 and interface < 17000 then ns.era = "classic" end
    if type(ns.db.records[ns.era]) ~= "table" then ns.db.records[ns.era] = {} end
    if type(ns.db.games[ns.era]) ~= "table" then ns.db.games[ns.era] = {} end
    -- A game still marked active at load was cut short by a reload or
    -- disconnect; setup offers to post where it got to.
    local interrupted = ns.db.activeGame
    ns.interrupted = interrupted and interrupted.era == ns.era and interrupted or nil
    ns.game = ns.Game.New(HC.QUIZ, GetTime, nil, ns.db.records[ns.era])
    ns.InitialiseHost()
    ns.Probe.Initialise()
    ns.Party.Initialise()
    ns.Share.Initialise()
    ns.Records.Initialise()
    ns.Player.Initialise()
    if ns.Quick then ns.Quick.Initialise() end
    if ns.Daily then ns.Daily.Initialise() end
    local partyEvent = ns.game.onEvent
    ns.game.onEvent = function(event)
        if partyEvent then partyEvent(event) end
        ns.HostEvent(event)
    end
    HC:Start()
    if ns.Campfire then ns.Campfire.Initialise() end
    self:UnregisterEvent("ADDON_LOADED")
end)
