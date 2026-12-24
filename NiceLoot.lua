-- Nice Loot! - NiceLoot.lua
-- Every good drop gets its moment: a chime and a small popup, glowing in the
-- item's colour, for green / blue / epic loot and for anything valuable.
-- Works everywhere you loot: corpses, chests, herbs, ore, fishing.
--
-- by Belorelian <Order of the Lightforged>

local ADDON, ns = ...
NiceLoot = ns -- global handle, handy for /dump NiceLoot.db

ns.version = "1.0.4"
local BD = BackdropTemplateMixin and "BackdropTemplate" or nil
ns.BD = BD

local GREY = "ff9a968c"
local QUALITY = { [0] = "ff9d9d9d", "ffffffff", "ff1eff00", "ff0070dd", "ffa335ee", "ffff8000", "ffe6cc80" }
local LINK_QUALITY = { ["9d9d9d"] = 0, ["ffffff"] = 1, ["1eff00"] = 2, ["0070dd"] = 3, ["a335ee"] = 4, ["ff8000"] = 5, ["e6cc80"] = 6 }

local DEFAULTS = {
    quality = 2,       -- popup for this quality and better: 2 green, 3 blue, 4 epic, 0 off
    value = -1,        -- popup for anything worth at least this much copper (0 = off, -1 = by your level)
    sound = true,      -- chimes and the coin sound
    chat = false,      -- also a line in chat
    useAH = true,      -- use Auctionator prices when known
    scale = 1,
    point = nil,       -- where the popups appear (saved when you move them)
}

----------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------
function ns.Color(hex, text) return "|c" .. hex .. tostring(text) .. "|r" end
function ns.QualityHex(q) return QUALITY[q or 1] or QUALITY[1] end
function ns.Print(msg) print("|cff1eff00Nice Loot!|r " .. msg) end

local function QualityFromLink(link)
    local hex = link and link:match("|c%x%x(%x%x%x%x%x%x)")
    return hex and LINK_QUALITY[hex:lower()] or nil
end

local function GetInfo(x)
    if C_Item and C_Item.GetItemInfo then return C_Item.GetItemInfo(x) end
    if GetItemInfo then return GetItemInfo(x) end
end

local function ItemIcon(id)
    local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
    if not icon and GetItemIcon then icon = GetItemIcon(id) end
    if not icon then icon = select(10, GetInfo(id)) end
    return icon or 134400
end

function ns.FormatMoney(copper)
    copper = math.floor(copper or 0)
    local g, s, c = math.floor(copper / 10000), math.floor((copper % 10000) / 100), copper % 100
    local G, S, C = "|cffffd700g|r", "|cffc7c7cfs|r", "|cffeda55fc|r"
    if g > 0 then return (BreakUpLargeNumbers and BreakUpLargeNumbers(g) or tostring(g)) .. G .. " " .. s .. S end
    if s > 0 then return s .. S .. " " .. c .. C end
    return c .. C
end

-- Vendor price and, if Auctionator is installed, its auction price (copper each)
function ns.Prices(link, id)
    local vendor = select(11, GetInfo(link or id)) or 0
    local ah
    local api = ns.db.useAH and Auctionator and Auctionator.API and Auctionator.API.v1
    if api then
        local ok, v
        if link and api.GetAuctionPriceByItemLink then
            ok, v = pcall(api.GetAuctionPriceByItemLink, ADDON, link)
            if ok and type(v) == "number" then ah = v end
        end
        if not ah and api.GetAuctionPriceByItemID then
            ok, v = pcall(api.GetAuctionPriceByItemID, ADDON, id)
            if ok and type(v) == "number" then ah = v end
        end
    end
    return vendor, ah
end

----------------------------------------------------------------
-- Sounds
----------------------------------------------------------------
local CHIMES = {
    [2] = { { "MAP_PING" }, 3175 },                                       -- green: soft ping
    [3] = { { "UI_EPICLOOT_TOAST", "MAP_PING" }, 31578 },                  -- blue: loot-toast chime
    [4] = { { "UI_LEGENDARY_LOOT_TOAST", "UI_EPICLOOT_TOAST" }, 63971 },   -- epic and up: big toast
}
local lastSound, lastSoundQ = 0, -1

local function PlayChime(q)
    local def = CHIMES[math.min(q, 4)]
    if not def or not PlaySound then return end
    local id
    for _, name in ipairs(def[1]) do
        if SOUNDKIT and SOUNDKIT[name] then id = SOUNDKIT[name]; break end
    end
    local ok, willPlay = pcall(PlaySound, id or def[2], "SFX")
    if (not ok or willPlay == false) and q >= 3 then
        pcall(PlaySound, (SOUNDKIT and SOUNDKIT.MAP_PING) or 3175, "SFX")
    end
end

local function PlayCoins()
    if not PlaySound then return end
    pcall(PlaySound, (SOUNDKIT and SOUNDKIT.LOOT_WINDOW_COIN_SOUND) or 120, "SFX")
    if C_Timer then C_Timer.After(0.15, function() pcall(PlaySound, (SOUNDKIT and SOUNDKIT.MAP_PING) or 3175, "SFX") end) end
end

-- One sound per loot window: the best find wins (quality 1 = a valuable find)
local function Sound(q, valuable)
    if not ns.db.sound then return end
    local rank = valuable and 1 or q
    local now = GetTime()
    if now - lastSound < 0.8 and rank <= lastSoundQ then return end
    lastSound, lastSoundQ = now, rank
    if valuable then PlayCoins() else PlayChime(q) end
end
ns.PlayChime, ns.PlayCoins = PlayChime, PlayCoins

----------------------------------------------------------------
-- Where the popups appear (drag it with /niceloot move)
----------------------------------------------------------------
local anchor = CreateFrame("Frame", "NiceLootAnchor", UIParent, BD)
anchor:SetSize(390, 78)
anchor:SetPoint("TOP", UIParent, "TOP", 0, -150)
anchor:SetMovable(true)
anchor:SetClampedToScreen(true)
anchor:RegisterForDrag("LeftButton")
anchor:SetScript("OnDragStart", anchor.StartMoving)
anchor:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    ns.db.point = { p, rp, x, y }
end)
if anchor.SetBackdrop then
    anchor:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
    anchor:SetBackdropColor(0.1, 0.3, 0.1, 0.7)
    anchor:SetBackdropBorderColor(0.12, 1, 0, 1)
end
local anchorText = anchor:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
anchorText:SetPoint("CENTER")
anchorText:SetText("Nice Loot! popups appear here\n|cff9a968cDrag to move - /niceloot move again to lock|r")
anchor:EnableMouse(false)
anchor:SetAlpha(0)

function ns.SetMoving(on)
    ns.moving = on
    anchor:EnableMouse(on)
    anchor:SetAlpha(on and 1 or 0)
    ns.Print(on and "drag the green box to where you want the popups, then type /niceloot move again." or "popup position saved.")
end

function ns.ResetPosition()
    ns.db.point = nil
    anchor:ClearAllPoints()
    anchor:SetPoint("TOP", UIParent, "TOP", 0, -150)
end

----------------------------------------------------------------
-- The popups
----------------------------------------------------------------
local TOASTS, TW, TH = {}, 390, 78
local MAX_TOASTS = 4
local HEAD = { [2] = "Nice drop!", [3] = "Rare drop!", [4] = "Epic drop!", [5] = "Legendary drop!", [6] = "Heirloom!" }
local HOLD_FOR = { [2] = 4.5, [3] = 6, [4] = 8, [5] = 10, [6] = 10 }

local function RGB(hex)
    return tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255, tonumber(hex:sub(7, 8), 16) / 255
end

local function Text(parent, font)
    local t = parent:CreateFontString(nil, "OVERLAY", font)
    t:SetJustifyH("LEFT")
    if t.SetWordWrap then t:SetWordWrap(false) end
    return t
end

local function MakeToast(i)
    local t = CreateFrame("Button", "NiceLootToast" .. i, UIParent, BD)
    t:SetSize(TW, TH)
    t:SetFrameStrata("HIGH")
    t:SetClampedToScreen(true)
    if t.SetBackdrop then
        t:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
        t:SetBackdropColor(0.03, 0.03, 0.04, 0.94)
    end
    t.glow = t:CreateTexture(nil, "BACKGROUND", nil, 1)
    t.glow:SetPoint("TOPLEFT", 3, -3)
    t.glow:SetPoint("BOTTOMRIGHT", -3, 3)
    t.glow:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
    t.glow:SetBlendMode("ADD")
    t.band = t:CreateTexture(nil, "ARTWORK")
    t.band:SetPoint("TOPLEFT", 4, -4)
    t.band:SetPoint("BOTTOMLEFT", 4, 4)
    t.band:SetWidth(4)
    -- item icon with a thin border
    t.iconBorder = t:CreateTexture(nil, "ARTWORK")
    t.iconBorder:SetSize(56, 56)
    t.iconBorder:SetPoint("LEFT", 15, 0)
    t.icon = t:CreateTexture(nil, "OVERLAY")
    t.icon:SetPoint("TOPLEFT", t.iconBorder, "TOPLEFT", 1, -1)
    t.icon:SetPoint("BOTTOMRIGHT", t.iconBorder, "BOTTOMRIGHT", -1, 1)
    t.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    t.qty = t:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
    t.qty:SetPoint("BOTTOMRIGHT", t.iconBorder, "BOTTOMRIGHT", -2, 2)
    t.head = Text(t, "GameFontNormal")
    t.head:SetPoint("TOPLEFT", t.iconBorder, "TOPRIGHT", 12, 0)
    t.head:SetPoint("RIGHT", -12, 0)
    t.name = Text(t, "GameFontNormalLarge")
    t.name:SetPoint("TOPLEFT", t.head, "BOTTOMLEFT", 0, -3)
    t.name:SetPoint("RIGHT", -12, 0)
    t.value = Text(t, "GameFontHighlight")
    t.value:SetPoint("TOPLEFT", t.name, "BOTTOMLEFT", 0, -3)
    t.value:SetPoint("RIGHT", -12, 0)
    t:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    t:SetScript("OnClick", function(self, button)
        if button == "LeftButton" and self.link and IsModifiedClick and IsModifiedClick("CHATLINK") then
            if ChatEdit_InsertLink and ChatEdit_InsertLink(self.link) then return end
            if ChatFrame_OpenChat then ChatFrame_OpenChat(self.link) end
            return
        end
        self:Hide()
    end)
    t:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetHyperlink(self.link or ("item:" .. self.itemId))
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Shift-click: link it in chat.  Click: close.", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    t:SetScript("OnLeave", function() GameTooltip:Hide() end)
    t:SetScript("OnUpdate", function(self, el)
        self.t = self.t + el
        local tt = self.t
        local scale = ns.db.scale or 1
        if tt < 0.25 then
            local p = tt / 0.25
            self:SetAlpha(p)
            self:SetScale((0.85 + 0.15 * p) * scale)
        elseif not self.fading then
            self:SetAlpha(1); self:SetScale(scale)
        end
        -- a soft pulse in the item's colour for the first two seconds
        local pulse = tt < 2 and (0.5 + 0.5 * math.sin(tt * 6)) or 0.25
        self.glow:SetAlpha(0.10 + 0.22 * pulse)
        if tt > self.hold and not self:IsMouseOver() then self.fading = (self.fading or 0) + el end
        if self.fading then
            if self:IsMouseOver() then self.fading = nil; self.t = self.hold - 1.5
            else
                local a = 1 - self.fading / 0.8
                if a <= 0 then self:Hide() else self:SetAlpha(a) end
            end
        end
    end)
    t:SetScript("OnHide", function(self) self.shownAt = nil; ns.Layout() end)
    t:Hide()
    return t
end

function ns.Layout()
    local list = {}
    for _, t in ipairs(TOASTS) do if t:IsShown() and t.shownAt then list[#list + 1] = t end end
    table.sort(list, function(a, b) return a.shownAt > b.shownAt end)
    local scale = ns.db and ns.db.scale or 1
    for i, t in ipairs(list) do
        t:ClearAllPoints()
        t:SetPoint("TOP", anchor, "TOP", 0, -((i - 1) * (TH + 6)) / scale)
    end
end

function ns.ShowToast(q, id, link, qty, valuable)
    qty = qty or 1
    -- Same item again within a few seconds: add to its count
    for _, t in ipairs(TOASTS) do
        if t:IsShown() and t.itemId == id and t.shownAt and GetTime() - t.shownAt < 4 then
            t.count = t.count + qty
            t.qty:SetText(t.count > 1 and t.count or "")
            t:Refresh()
            t.t = math.min(t.t, 0.3)
            return
        end
    end
    local slot
    for i = 1, MAX_TOASTS do
        TOASTS[i] = TOASTS[i] or MakeToast(i)
        if not TOASTS[i]:IsShown() then slot = TOASTS[i]; break end
    end
    if not slot then -- all busy: reuse the oldest
        slot = TOASTS[1]
        for _, t in ipairs(TOASTS) do if (t.shownAt or 0) < (slot.shownAt or 0) then slot = t end end
    end
    local t = slot
    q = math.max(0, math.min(q or 1, 6))
    local r, g, b = RGB(QUALITY[q] or QUALITY[1])
    t.itemId, t.link, t.count, t.valuable = id, link, qty, valuable
    t.icon:SetTexture(ItemIcon(id))
    t.qty:SetText(t.count > 1 and t.count or "")
    if valuable then
        t.head:SetText(ns.Color("ffffd100", "Valuable loot!"))
        r, g, b = 1, 0.82, 0
    else
        t.head:SetText(ns.Color(QUALITY[q], HEAD[q] or HEAD[2]))
    end
    t.name:SetText(link or ("item:" .. id))
    function t:Refresh()
        local vendor, ah = ns.Prices(self.link, self.itemId)
        local each = ah or vendor or 0
        if each > 0 then
            self.value:SetText(ns.Color(GREY, "Worth ") .. ns.FormatMoney(each * self.count) ..
                ns.Color(GREY, ah and "  (auction)" or "  (vendor)"))
        else
            self.value:SetText(ns.Color(GREY, "No known price"))
        end
    end
    t:Refresh()
    if t.SetBackdropBorderColor then t:SetBackdropBorderColor(r, g, b, 1) end
    t.glow:SetVertexColor(r, g, b)
    t.band:SetColorTexture(r, g, b, 1)
    t.iconBorder:SetColorTexture(r, g, b, 1)
    t.t, t.fading, t.hold = 0, nil, math.max(HOLD_FOR[q] or 4.5, valuable and 5 or 0)
    t.shownAt = GetTime()
    t:SetScale(ns.db.scale or 1)
    t:SetAlpha(0)
    t:Show()
    ns.Layout()
end

----------------------------------------------------------------
-- Deciding what's nice
----------------------------------------------------------------
-- Items PlunderLog is tracking get PlunderLog's own big celebration instead
local function TrackedElsewhere(id)
    local pl = rawget(_G, "PlunderLog")
    return type(pl) == "table" and type(pl.IsTracked) == "function" and pl.db and pl.IsTracked(id) or false
end

-- What counts as "valuable" grows with your level (copper). Level 40: 20 silver.
local VALUE_BY_LEVEL = {
    { 9, 100 },      -- level 1-9:   1 silver
    { 19, 300 },     -- level 10-19: 3 silver
    { 29, 700 },     -- level 20-29: 7 silver
    { 39, 1200 },    -- level 30-39: 12 silver
    { 49, 2000 },    -- level 40-49: 20 silver
    { 54, 3500 },    -- level 50-54: 35 silver
    { 59, 5000 },    -- level 55-59: 50 silver
    { 999, 10000 },  -- level 60:    1 gold
}
local function LevelValue(level)
    level = tonumber(level) or (UnitLevel and UnitLevel("player")) or 1
    for _, row in ipairs(VALUE_BY_LEVEL) do if level <= row[1] then return row[2] end end
    return 10000
end
ns.LevelValue = LevelValue
function ns.ValueThreshold()
    local v = ns.db and ns.db.value
    if v == nil or v < 0 then return LevelValue() end
    return v
end

function ns.OnLooted(id, link, qty, q)
    if not id or not ns.db then return end
    if TrackedElsewhere(id) then return end
    q = q or select(3, GetInfo(link or id)) or QualityFromLink(link) or 1
    local minQ = ns.db.quality or 2
    local byQuality = minQ > 0 and q >= minQ
    local byValue = false
    local vmin = ns.ValueThreshold()
    if vmin > 0 then
        local vendor, ah = ns.Prices(link, id)
        byValue = ((ah or vendor or 0) * (qty or 1)) >= vmin
    end
    if not (byQuality or byValue) then return end
    local valuable = byValue and not byQuality
    Sound(q, valuable)
    ns.ShowToast(q, id, link, qty, valuable)
    if ns.db.chat then
        local vendor, ah = ns.Prices(link, id)
        local each = ah or vendor or 0
        ns.Print((link or "?") .. ((qty or 1) > 1 and (" x" .. qty) or "") ..
            (each > 0 and (" - worth " .. ns.FormatMoney(each * (qty or 1))) or ""))
    end
end

----------------------------------------------------------------
-- Watching the loot window (works for corpses, chests, gathering, fishing)
----------------------------------------------------------------
local snapshot

local function TakeSnapshot()
    if snapshot then return end
    snapshot = {}
    local n = GetNumLootItems and GetNumLootItems() or 0
    for slot = 1, n do
        local isItem = true
        if GetLootSlotType and LOOT_SLOT_ITEM then isItem = GetLootSlotType(slot) == LOOT_SLOT_ITEM end
        if isItem then
            local link = GetLootSlotLink and GetLootSlotLink(slot)
            local id = link and tonumber(link:match("item:(%d+)"))
            if id then
                local _, _, qty, _, quality = GetLootSlotInfo(slot)
                snapshot[slot] = { id = id, link = link, qty = (qty and qty > 0) and qty or 1, q = quality }
            end
        end
    end
end

----------------------------------------------------------------
-- Groups: loot you win with Need / Greed, from the master looter or round robin
-- never passes through your own loot window. The game announces it in chat
-- ("You receive loot: [item]"), so Nice Loot! listens for that too.
-- Solo, items from your loot window are shown right away and the chat line
-- that follows is skipped, so nothing shows twice.
----------------------------------------------------------------
local recentWindow = {}   -- { id, t } pickups already shown from the loot window

local function InGroup()
    return (IsInRaid and IsInRaid()) or (IsInGroup and IsInGroup()) or (GetNumGroupMembers and (GetNumGroupMembers() or 0) > 0) or false
end
ns.InGroup = InGroup

local function ToPattern(fmt)
    if type(fmt) ~= "string" then return nil end
    local p = fmt:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
    p = p:gsub("%%%%s", "(.+)"):gsub("%%%%d", "(%%d+)")
    return "^" .. p .. "$"
end
local LOOT_MULTI = ToPattern(LOOT_ITEM_SELF_MULTIPLE or "You receive loot: %sx%d.")
local LOOT_ONE = ToPattern(LOOT_ITEM_SELF or "You receive loot: %s.")

local issecret = rawget(_G, "issecretvalue")
function ns.OnLootMessage(msg)
    if type(msg) ~= "string" or (issecret and issecret(msg)) then return end
    local link, qty = msg:match(LOOT_MULTI)
    if not link then link = msg:match(LOOT_ONE) end
    if not link then return end
    local id = tonumber(link:match("item:(%d+)"))
    if not id then return end
    qty = tonumber(qty) or 1
    local function check()
        local now = GetTime()
        for i = #recentWindow, 1, -1 do
            local w = recentWindow[i]
            if now - w.t > 5 then table.remove(recentWindow, i)
            elseif w.id == id then table.remove(recentWindow, i); return end   -- already shown
        end
        if snapshot and not InGroup() then
            for _, e in pairs(snapshot) do if e.id == id and not e.done then e.done = true; break end end
        end
        ns.OnLooted(id, link, qty)
    end
    if C_Timer then C_Timer.After(1, check) else check() end
end

----------------------------------------------------------------
-- Preview
----------------------------------------------------------------
function ns.Preview()
    local demo = {
        { 2, 2589 }, { 3, 4306 }, { 4, 14047 }, { 1, 4338, 20, true },
    }
    for i, d in ipairs(demo) do
        local function show()
            local link = select(2, GetInfo(d[2]))
            if d[4] then if ns.db.sound then PlayCoins() end else if ns.db.sound then PlayChime(d[1]) end end
            ns.ShowToast(d[1], d[2], link, d[3] or 1, d[4])
        end
        if C_Timer and i > 1 then C_Timer.After((i - 1) * 0.9, show) else show() end
    end
end

----------------------------------------------------------------
-- Events
----------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("LOOT_OPENED")
ev:RegisterEvent("LOOT_SLOT_CLEARED")
ev:RegisterEvent("LOOT_CLOSED")
pcall(ev.RegisterEvent, ev, "LOOT_READY")
pcall(ev.RegisterEvent, ev, "CHAT_MSG_LOOT")   -- loot won in groups

ev:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        NiceLootDB = NiceLootDB or {}
        for k, v in pairs(DEFAULTS) do if NiceLootDB[k] == nil then NiceLootDB[k] = v end end
        -- 1.0.4: valuable loot scales with your level (the old fixed default was 20s)
        if not NiceLootDB.valueFix then
            if NiceLootDB.value == 2000 then NiceLootDB.value = -1 end
            NiceLootDB.valueFix = true
        end
        ns.db = NiceLootDB
        local p = ns.db.point
        if p then anchor:ClearAllPoints(); anchor:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
        if ns.OnInit then ns.OnInit() end
    elseif not ns.db then
        return
    elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
        TakeSnapshot()
    elseif event == "LOOT_SLOT_CLEARED" then
        local e = snapshot and snapshot[arg1]
        -- In a group the item may have gone to someone else (rolls, round robin):
        -- there the "You receive loot" chat line decides.
        if e and not e.done and not InGroup() then
            e.done = true
            recentWindow[#recentWindow + 1] = { id = e.id, t = GetTime() }
            ns.OnLooted(e.id, e.link, e.qty, e.q)
        end
    elseif event == "LOOT_CLOSED" then
        snapshot = nil
    elseif event == "CHAT_MSG_LOOT" then
        local ok = pcall(ns.OnLootMessage, arg1)   -- never let a chat line cause an error popup
    end
end)

----------------------------------------------------------------
-- Slash commands
----------------------------------------------------------------
SLASH_NICELOOT1 = "/niceloot"
SLASH_NICELOOT2 = "/nl"
SlashCmdList.NICELOOT = function(msg)
    if not ns.db then return end
    local cmd = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if cmd == "test" or cmd == "preview" then
        ns.Preview()
    elseif cmd == "move" then
        ns.SetMoving(not ns.moving)
    elseif cmd == "reset" then
        ns.ResetPosition(); ns.Print("popup position reset.")
    elseif cmd == "help" or cmd == "?" then
        ns.Print("commands:")
        print("  /niceloot - open the settings")
        print("  /niceloot test - preview the popups")
        print("  /niceloot move - move where the popups appear")
        print("  /niceloot reset - put them back at the top of the screen")
    else
        if ns.ToggleOptions then ns.ToggleOptions() end
    end
end
