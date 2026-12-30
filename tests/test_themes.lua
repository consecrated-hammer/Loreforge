-- Changing the theme: a window on screen keeps its look, the next one opens in
-- the new theme, and changing back returns the first ones.
package.path = './tests/hammercore/?.lua;' .. package.path
local wow = require('wow')
local function eq(a, b, why) assert(a == b, why .. ': ' .. tostring(a) .. ' ~= ' .. tostring(b)) end

for _, toc in ipairs({ 'Loreforge.toc', 'Loreforge_Camelot.toc' }) do
    wow.Install({ Loreforge = { Version = '1.6.0' } })
    LoreforgeDB = { hammerCore = { skin = 'ivy' } }
    local now, combat = 100, false
    GetTime = function() return now end
    GetServerTime = function() return 1762740000 + now end
    date = os.date
    InCombatLockdown = function() return combat end
    GetBuildInfo = function() return '', '', '', toc:find('Camelot') and 16001 or 120105 end
    WOW_PROJECT_ID, WOW_PROJECT_MAINLINE = 1, 1
    GetNormalizedRealmName = function() return 'Realm' end
    UnitFullName = function(unit) if unit == 'player' then return 'Guest', 'Realm' end end
    GetUnitName = function(unit) return (UnitFullName(unit)) end
    UnitGUID = function(unit) return unit .. '-GUID' end
    IsInGroup = function() return false end
    IsInRaid = function() return false end
    GetNumSubgroupMembers = function() return 0 end
    GetNumGroupMembers = function() return 1 end
    IsTitleKnown = function() return false end
    UnitOnTaxi = function() return false end
    C_Timer = nil
    RegisterStateDriver, UnregisterStateDriver = function() end, function() end
    assert(loadfile('tests/transport-libs.lua'))()()
    local ns = wow.LoadHammerCore('Libs/HammerCore', 'Loreforge')
    for file in assert(io.open(toc)):read('*a'):gmatch('([^\r\n]+)') do
        if file:match('^[%w]+%.lua$') then assert(loadfile(file))('Loreforge', ns) end
    end
    local loader
    for _, f in ipairs(wow.frames) do if f.scripts.OnEvent then loader = f end end
    loader.scripts.OnEvent(loader, 'ADDON_LOADED', 'Loreforge')
    local HC = ns.HammerCore
    local label = toc .. ': '

    -- The host window.
    ns.OpenHost('play')
    local host = ns.hostFrame
    assert(host.hcSkin, label .. 'the host window is painted')
    ns.SetWindowOpacity(0.7)
    eq(host.hcSkin.board[1].alpha, 0.7, label .. 'its board follows Window opacity')
    eq(host.alpha, nil, label .. 'and its text stays solid')
    HC.Skin.Choose('forge')
    eq(ns.hostFrame, host, label .. 'an open host window keeps its look')
    assert(host:IsShown(), label .. 'and stays open')
    host:Hide()
    combat = true
    HC.Skin.CatchUp(ns)
    eq(ns.hostFrame, host, label .. 'nothing is rebuilt in combat')
    combat = false
    ns.OpenHost('play')
    local second = ns.hostFrame
    assert(second ~= host and second:IsShown() and not host:IsShown(), label .. 'the next one is in the new theme')
    eq(_G.LoreforgeHostTable, second, label .. 'under the same name')
    second:Hide()
    HC.Skin.Choose('ivy')
    ns.OpenHost('play')
    eq(ns.hostFrame, host, label .. 'changing back returns the first')
    host:Hide()

    -- The player window.
    local P = ns.Player
    P.Initialise()
    ns.Party.RequestSync = function() end
    local function quiz(id)
        P.Render({ id = id, state = 'accepting', host = 'Host-Realm', joined = true, me = 'guest-realm', rows = {},
            config = { rounds = 1, perRound = 3, seconds = 20, difficulty = 'mixed', categories = 'Lore' },
            index = 1, round = 1, totalQuestions = 3, attempt = 1, question = 'Who?', choices = { 'A', 'B', 'C', 'D' },
            deadline = now + 20, answeredCount = 0 })
    end
    quiz('one')
    local player = P.frame
    assert(player:IsShown() and player.hcSkin, label .. 'the player window is painted')
    assert(not player.lfParchment:IsShown(), label .. 'with no parchment over its board')
    HC.Skin.Choose('forge')
    quiz('one')
    eq(P.frame, player, label .. 'a quiz on screen keeps its look')
    P.Hide()
    if P.restore then P.restore:Hide() end
    HC.Skin.CatchUp(P)
    quiz('two'); P.Show()
    assert(P.frame ~= player and P.frame:IsShown(), label .. 'the next quiz is in the new theme')
    eq(P.frame.question:GetText(), 'Who?', label .. 'with its question')
    P.Hide()

    -- The quick play card.
    local Card = ns.QuickCard
    Card.Show('quick')
    local card = Card.frame
    assert(card:IsShown() and card.hcSkin, label .. 'the card is painted')
    HC.Skin.Choose('ivy')
    eq(Card.frame, card, label .. 'a card on screen keeps its look')
    Card.Hide()
    Card.Show('quick')
    assert(Card.frame ~= card and Card.frame:IsShown() and not card:IsShown(), label .. 'the next card is in the new theme')
    Card.Hide()

    -- Every page in every theme.
    HC.Settings:Show()
    for _, key in ipairs(HC.Skin.ORDER) do
        eq(HC.Skin.Choose(key), true, label .. key)
        for _, spec in ipairs(HC.Settings.order) do
            HC.Settings:Show(spec.name)
            for _, tab in ipairs(HC.Settings.pages[spec.name].tabs or {}) do HC.Settings:Show(spec.name, tab) end
        end
        eq(next(HC.Settings.errors), nil, label .. key .. ' builds every page')
    end
end
io.write('loreforge theme tests passed\n')
