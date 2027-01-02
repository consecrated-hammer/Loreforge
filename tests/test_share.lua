local function eq(a, b, why) assert(a == b, why .. ": " .. tostring(a) .. " ~= " .. tostring(b)) end
local clock, printed, sent, said, groups, guild, raid, locked = 100, {}, {}, {}, {}, false, false, false
GetTime = function() return clock end
IsInGroup = function(kind) return groups[kind or 1] end
IsInRaid = function() return raid end
IsInGuild = function() return guild end
local secret = {}
issecretvalue = function(v) return v == secret end
C_ChatInfo = {
    SendAddonMessage = function(prefix, text, channel) sent[#sent + 1] = prefix .. "|" .. text .. "|" .. channel end,
    SendChatMessage = function(text, channel) said[#said + 1] = channel .. "|" .. text end,
}
local menu
local tiers = { { at = 3, label = "On fire" }, { at = 10, label = "Unstoppable" }, { at = 30, label = "Felfire" }, { at = 100, label = "Legendary" } }
for _, t in ipairs(tiers) do t.icon = "icon" .. t.at end
local ns = { HammerCore = { Print = function(s) printed[#printed + 1] = s end, Menu = { Open = function(_, items) menu = items; return true end } },
    db = { shareButton = true, shareStreaks = "ALL", shareFrom = 10, showStreaks = true },
    Restricted = function() return locked end,
    Person = function() return { key = "me-realm" } end,
    Identity = function(name) return name:lower(), name end,
    DisplayName = function(name) return name end,
    Flair = { StreakTier = function(n)
        n = tonumber(n) or 0
        local index, spec = 0, nil
        for i, t in ipairs(tiers) do if n >= t.at then index, spec = i, t end end
        return index, spec
    end } }
assert(loadfile("Share.lua"))("Loreforge", ns)
local S = ns.Share

-- Chat is only ever posted from a menu choice, to a channel you're in.
eq(S.Line(37), "Loreforge: 37 lore questions right in a row. Felfire!", "plain line")
eq(S.Line(37, "new"), "Loreforge: 37 lore questions right in a row, a new best. Felfire!", "new best line")
eq(S.Line(37, "saved"), "Loreforge: my best is 37 lore questions right in a row. Felfire!", "saved best line")
S.Open({}, 37)
assert(menu[2].disabled and menu[3].disabled, "nowhere to share when solo")
groups[1], guild = true, true
S.Open({}, 37)
assert(not menu[2].disabled and not menu[3].disabled, "party and guild on offer")
eq(#said, 0, "opening the menu posts nothing")
menu[2].func(); menu[3].func()
assert(said[1]:match("^PARTY|") and said[2]:match("^GUILD|"), "each goes to its own channel")
groups[2] = true; S.Open({}, 37); menu[2].func()
assert(said[3]:match("^INSTANCE_CHAT|"), "instance groups use instance chat")
groups[2] = nil
locked = true; menu[3].func(); eq(#said, 3, "nothing posts while chat is locked"); locked = false
menu = nil; S.Open({}, 0); eq(menu, nil, "no streak, no menu")
ns.db.shareButton = false; S.Open({}, 37); eq(menu, nil, "off means off"); ns.db.shareButton = true

-- Streak news: new looks only, from the chosen streak, to the chosen people.
local function reached(n) sent = {}; S.Reached(n); return #sent end
eq(reached(3), 0, "3 is too small to tell"); eq(reached(11), 0, "11 isn't a new look")
eq(reached(10), 2, "10 goes to party and guild")
eq(sent[1], "LoreforgeS1|S:10|PARTY", "party message"); eq(sent[2], "LoreforgeS1|S:10|GUILD", "guild message")
raid = true; reached(10); eq(sent[1], "LoreforgeS1|S:10|RAID", "raids use the raid channel"); raid = false
ns.db.shareStreaks = "GUILD"; eq(reached(30), 1, "guild only"); ns.db.shareStreaks = "GROUP"; eq(reached(30), 1, "party only")
eq(sent[1], "LoreforgeS1|S:30|PARTY", "and it's the party")
ns.db.shareStreaks = "NONE"; eq(reached(30), 0, "off"); ns.db.shareStreaks = "ALL"
ns.db.shareFrom = 30; eq(reached(10), 0, "below the chosen streak"); eq(reached(30), 2, "at it"); ns.db.shareFrom = 10
locked = true; eq(reached(30), 0, "restricted"); locked = false

-- Hearing it: one quiet line, however many ways it arrives, and no junk.
local function hear(text, sender, channel, prefix) printed = {}; S.Receive(prefix or S.PREFIX, text, channel or "GUILD", sender or "Ann-Realm"); return #printed end
eq(hear("S:30", nil, "PARTY"), 1, "a line for a new look")
assert(printed[1]:find("Ann%-Realm has 30 right in a row. Felfire!"), "says who and what")
eq(hear("S:30"), 0, "the guild copy is dropped")
clock = clock + 6; eq(hear("S:30"), 0, "still the same news"); eq(hear("S:100"), 1, "the next look is news")
eq(hear("S:10"), 0, "no flooding"); eq(hear("S:10", "Bob-Realm"), 1, "someone else is fine")
clock = clock + 100
for _, bad in ipairs({ "S:31", "S:3", "S:9999", "S:", "X:30", "S:30 |Hlink|h", secret }) do eq(hear(bad), 0, "junk is ignored") end
eq(hear("S:30", "Me-Realm"), 0, "never your own"); eq(hear("S:30", nil, "WHISPER"), 0, "no whispers")
eq(hear("S:30", nil, nil, "LoreforgeP2"), 0, "other messages are left alone")
C_FriendList = { IsIgnored = function(name) return name == "Ann-Realm" end }
eq(hear("S:30"), 0, "ignored players stay ignored"); C_FriendList = nil
ns.db.showStreaks = false; eq(hear("S:30"), 0, "off"); ns.db.showStreaks = true
print("share: all passed")
