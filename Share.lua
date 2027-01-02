local _, ns = ...

-- Telling people about a streak. Two separate ways: the player posts a line to
-- party or guild chat themselves, or Loreforge quietly lets other Loreforge
-- players in the group and guild know when a new look is reached, and swaps
-- bests for the Hall of Fame (Records.lua). The second never touches chat
-- channels, so nobody without the addon sees anything.
local HC = ns.HammerCore
local Share = {}
ns.Share = Share

Share.PREFIX = "LoreforgeS1"
Share.LOWEST = 10
local REPEAT = 60       -- the same news by party and guild is said once
local SENDER_GAP = 5    -- seconds between lines from one player
local HOME, INSTANCE = LE_PARTY_CATEGORY_HOME or 1, LE_PARTY_CATEGORY_INSTANCE or 2

local function readable(value) return not (issecretvalue and issecretvalue(value)) end
local function grouped(kind) return IsInGroup and IsInGroup(kind) and true or false end
local function guilded() return IsInGuild and IsInGuild() and true or false end
local function now() return GetTime and GetTime() or 0 end

-- ── Posting to chat ────────────────────────────────────────────────────────

-- best is "new" for a record just set, or "saved" for the one on file.
function Share.Line(streak, best)
    local _, spec = ns.Flair.StreakTier(streak)
    return "Loreforge: " .. (best == "saved" and "my best is " or "") .. streak .. " lore questions right in a row"
        .. (best == "new" and ", a new best" or "")
        .. "." .. (spec and (" " .. spec.label .. "!") or "")
end

function Share.Enabled() return ns.db.shareButton ~= false end

-- Always from the player's own click.
function Share.Post(channel, text)
    if ns.Restricted() then HC.Print("Chat is locked right now. Try again after the fight."); return false end
    local send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
    if type(send) ~= "function" then return false end
    local ok = pcall(send, text, channel)
    return ok
end

-- A titled pair of choices for one line of text.
local function choices(items, title, text)
    local instance = grouped(INSTANCE)
    items[#items + 1] = { text = title, title = true }
    items[#items + 1] = { text = instance and "Instance group" or "Party", disabled = not (text and (instance or grouped(HOME))),
        func = function() Share.Post(instance and "INSTANCE_CHAT" or "PARTY", text) end }
    items[#items + 1] = { text = "Guild", disabled = not (text and guilded()), func = function() Share.Post("GUILD", text) end }
    return items
end

function Share.Items(streak, best)
    return choices({}, "Share " .. streak .. " in a row", Share.Line(streak, best))
end

-- From a Hall of Fame card: that record, or the lot. No anchor opens the menu
-- at the cursor.
function Share.OpenRecords(anchor, kind)
    local text = Share.Enabled() and ns.Records.Line(kind)
    if not text then return end
    local items = choices({}, ns.Records.KINDS[kind].name, text)
    return HC.Menu:Open(choices(items, "All my bests", ns.Records.AllLine()), anchor)
end

-- From History: one finished game.
function Share.OpenGame(anchor, entry)
    local text, title = nil, nil
    if Share.Enabled() and entry then text, title = ns.HistoryLine(entry) end
    if not text then return end
    return HC.Menu:Open(choices({}, title, text), anchor)
end

-- The small share mark on cards and games.
function Share.Icon(parent, open, hint)
    local T = HC.Theme
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(24, 24)
    b.icon = b:CreateTexture(nil, "OVERLAY")
    b.icon:SetSize(15, 15); b.icon:SetPoint("CENTER")
    b.icon:SetTexture("Interface\\AddOns\\Loreforge\\Textures\\share")
    b.icon:SetVertexColor(T.Unpack("muted"))
    b:SetScript("OnEnter", function(self)
        self.icon:SetVertexColor(T.Unpack("accent"))
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Share", T.Unpack("accent"))
        GameTooltip:AddLine(hint, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self)
        self.icon:SetVertexColor(T.Unpack("muted"))
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    b:SetScript("OnClick", open)
    return b
end

function Share.Open(anchor, streak, best)
    streak = tonumber(streak) or 0
    if not Share.Enabled() or streak < 1 then return end
    return HC.Menu:Open(Share.Items(streak, best), anchor)
end

-- ── Loreforge to Loreforge ─────────────────────────────────────────────────

local function tierAt(streak)
    local tier, spec = ns.Flair.StreakTier(streak)
    if spec and spec.at == streak and streak >= Share.LOWEST then return tier, spec end
end

local function announce(streak, channel)
    local send = C_ChatInfo and C_ChatInfo.SendAddonMessage
    if type(send) == "function" then pcall(send, Share.PREFIX, "S:" .. streak, channel) end
end

-- Called on every right answer outside Party games; only a new look is news.
function Share.Reached(streak)
    local to = ns.db.shareStreaks
    if to == "NONE" or not tierAt(streak) or streak < (ns.db.shareFrom or Share.LOWEST) or ns.Restricted() then return false end
    if to ~= "GUILD" then
        if grouped(INSTANCE) then announce(streak, "INSTANCE_CHAT")
        elseif grouped(HOME) then announce(streak, IsInRaid and IsInRaid(HOME) and "RAID" or "PARTY") end
    end
    if to ~= "GROUP" and guilded() then announce(streak, "GUILD") end
    return true
end

local heard = {}
function Share.Receive(prefix, text, channel, sender)
    if not (readable(prefix) and readable(text) and readable(channel) and readable(sender)) then return end
    if prefix ~= Share.PREFIX or type(text) ~= "string" or type(sender) ~= "string" then return end
    if channel ~= "PARTY" and channel ~= "RAID" and channel ~= "INSTANCE_CHAT" and channel ~= "GUILD" then return end
    if text:sub(1, 2) == "R1" then return ns.Records.Receive(text, channel, sender) end
    if ns.db.showStreaks == false then return end
    local streak = tonumber(text:match("^S:(%d%d%d?)$"))
    local _, spec = tierAt(streak)
    if not spec then return end
    local key, full = ns.Identity(sender)
    local me = ns.Person("player")
    if not key or (me and me.key == key) then return end
    if C_FriendList and C_FriendList.IsIgnored and C_FriendList.IsIgnored(sender) then return end
    local last = heard[key]
    if last and (now() - last.at < SENDER_GAP or (last.streak == streak and now() - last.at < REPEAT)) then return end
    heard[key] = { at = now(), streak = streak }
    HC.Print("|T" .. spec.icon .. ":14:14:0:0:64:64:5:59:5:59|t " .. ns.DisplayName(full) .. " has " .. streak
        .. " right in a row. " .. spec.label .. "!")
    return true
end

function Share.Initialise()
    local register = C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix
    if type(register) ~= "function" or not pcall(register, Share.PREFIX) then return end
    local events = CreateFrame("Frame")
    Share.events = events
    events:RegisterEvent("CHAT_MSG_ADDON")
    events:SetScript("OnEvent", function(_, _, ...) Share.Receive(...) end)
end
