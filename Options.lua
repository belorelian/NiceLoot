-- Nice Loot! - Options.lua
-- A small settings window (/niceloot).

local ADDON, ns = ...
local BD = ns.BD

-- The settings live on one "content" frame that is shown either in its own
-- small window (/niceloot) or on the Nice Loot! page of the game's
-- Options > AddOns list.
local dlg = CreateFrame("Frame", "NiceLootOptions", UIParent, BD)
dlg:SetSize(360, 398)
dlg:SetPoint("CENTER")
dlg:SetFrameStrata("DIALOG")
dlg:SetToplevel(true)
dlg:SetMovable(true)
dlg:EnableMouse(true)
dlg:SetClampedToScreen(true)
dlg:RegisterForDrag("LeftButton")
dlg:SetScript("OnDragStart", dlg.StartMoving)
dlg:SetScript("OnDragStop", dlg.StopMovingOrSizing)
dlg:Hide()
tinsert(UISpecialFrames, "NiceLootOptions")
if dlg.SetBackdrop then
    dlg:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 } })
end

local f = CreateFrame("Frame", nil, dlg)
f:SetSize(360, 398)
f:SetPoint("TOPLEFT")

local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOP", 0, -18)
title:SetText("|cff1eff00Nice|r |cff0070ddLoot|r|cffa335ee!|r")
local sub = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
sub:SetPoint("TOP", title, "BOTTOM", 0, -3)
sub:SetText("v" .. ns.version .. "  -  by Belorelian <Order of the Lightforged>")

local okClose, close = pcall(CreateFrame, "Button", nil, dlg, "UIPanelCloseButton")
if okClose and close then close:SetPoint("TOPRIGHT", -6, -6) end

local controls = {}
local y = -60

local function Heading(text)
    local h = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h:SetPoint("TOPLEFT", 24, y)
    h:SetText(text)
    y = y - 20
    return h
end

local function Button(parent, text, w, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w, 22)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    return b
end

-- A row of buttons where one is selected
local function Choice(choices, get, set)
    local row = {}
    local x = 24
    local w = math.floor((360 - 48 - (#choices - 1) * 4) / #choices)
    for i, c in ipairs(choices) do
        local b = Button(f, c[2], w, function() set(c[1]); for _, ctl in ipairs(controls) do ctl() end end)
        b:SetPoint("TOPLEFT", x + (i - 1) * (w + 4), y)
        row[i] = { b = b, v = c[1] }
    end
    controls[#controls + 1] = function()
        local cur = get()
        for _, r in ipairs(row) do
            local on = r.v == cur
            if on then r.b:LockHighlight() else r.b:UnlockHighlight() end
            local fs = r.b:GetFontString()
            if fs then fs:SetTextColor(on and 1 or 0.85, on and 0.82 or 0.82, on and 0 or 0.82) end
        end
    end
    y = y - 32
end

local function Check(text, get, set, tip)
    local ok, c = pcall(CreateFrame, "CheckButton", nil, f, "UICheckButtonTemplate")
    if not ok then return end
    c:SetSize(24, 24)
    c:SetPoint("TOPLEFT", 20, y + 2)
    local label = (type(c.Text) == "table" and c.Text) or (type(c.text) == "table" and c.text)
        or c:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:ClearAllPoints()
    label:SetPoint("LEFT", c, "RIGHT", 4, 1)
    label:SetFontObject("GameFontHighlight")
    label:SetText(text)
    c:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
    if tip then
        c:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(text, 1, 1, 1)
            GameTooltip:AddLine(tip, nil, nil, nil, true)
            GameTooltip:Show()
        end)
        c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    controls[#controls + 1] = function() c:SetChecked(get() and true or false) end
    y = y - 26
end

local function Opt(key) return function() return ns.db[key] end end
local function SetOpt(key) return function(v) ns.db[key] = v end end

Heading("Popup for loot of this quality")
Choice({ { 2, "|cff1eff00Green+|r" }, { 3, "|cff0070ddBlue+|r" }, { 4, "|cffa335eeEpic+|r" }, { 0, "Off" } }, Opt("quality"), SetOpt("quality"))

Heading("Popup for loot worth at least")
Choice({ { -1, "By level" }, { 2000, "20s" }, { 10000, "1g" }, { 0, "Off" } },
    function() local v = ns.db.value; if v == nil or v < 0 then return -1 end; return v end, SetOpt("value"))
do
    local note = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    note:SetPoint("TOPLEFT", 24, y + 4)
    note:SetWidth(312)
    note:SetJustifyH("LEFT")
    note:SetText("By level: 1s up to level 9, 3s at 10, 7s at 20, 12s at 30, 20s at 40, 35s at 50, 50s at 55, 1g at 60.")
    y = y - 26
end

y = y - 4
Check("Sounds", Opt("sound"), SetOpt("sound"), "A chime for green, blue and epic loot, and a coin sound for valuable loot.")
Check("Use Auctionator prices", Opt("useAH"), SetOpt("useAH"), "Values items at Auctionator's last scanned price where it knows one, otherwise at the vendor price.")
Check("Also a line in chat", Opt("chat"), SetOpt("chat"), "Prints each nice find in chat too, so you have a record.")

y = y - 6
Heading("Popup size")
Choice({ { 0.8, "80%" }, { 1, "100%" }, { 1.2, "120%" }, { 1.4, "140%" } }, Opt("scale"), function(v) ns.db.scale = v; ns.Layout() end)

local preview = Button(f, "Preview", 100, function() ns.Preview() end)
preview:SetPoint("BOTTOMLEFT", 24, 22)
local move = Button(f, "Move popups", 108, function() ns.SetMoving(not ns.moving) end)
move:SetPoint("BOTTOM", 0, 22)
local reset = Button(f, "Reset", 100, function() ns.ResetPosition(); ns.Print("popup position reset.") end)
reset:SetPoint("BOTTOMRIGHT", -24, 22)

local function Refresh() for _, c in ipairs(controls) do c() end end
f:SetScript("OnShow", Refresh)

local function Host(parent)
    f:SetParent(parent)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    f:Show()
    Refresh()
end
dlg:SetScript("OnShow", function(self) Host(self) end)

-- A page in the game's Options > AddOns list
local panel = CreateFrame("Frame", "NiceLootOptionsPanel")
panel.name = "Nice Loot!"
panel:Hide()
panel:SetScript("OnShow", function(self) Host(self) end)
local category
if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
    local ok, cat = pcall(Settings.RegisterCanvasLayoutCategory, panel, "Nice Loot!")
    if ok and cat then
        category = cat
        pcall(Settings.RegisterAddOnCategory, cat)
    end
elseif InterfaceOptions_AddCategory then
    pcall(InterfaceOptions_AddCategory, panel)
end
ns.settingsCategory = category

function ns.ToggleOptions()
    if dlg:IsShown() then dlg:Hide() else dlg:Show() end
end

function ns.OpenGameOptions()
    if category and Settings and Settings.OpenToCategory then
        local id = category.GetID and category:GetID() or category.ID
        if pcall(Settings.OpenToCategory, id) then return end
    end
    ns.ToggleOptions()
end

-- The AddOns button on the minimap (addon compartment), if the game has one
function NiceLoot_OnAddonCompartmentClick(_, button)
    if button == "RightButton" then ns.Preview() else ns.ToggleOptions() end
end
function NiceLoot_OnAddonCompartmentEnter(_, frame)
    GameTooltip:SetOwner(frame, "ANCHOR_LEFT")
    GameTooltip:SetText("|cff1eff00Nice|r |cff0070ddLoot|r|cffa335ee!|r", 1, 1, 1)
    GameTooltip:AddLine("Left-click: settings", 0.91, 0.69, 0.30)
    GameTooltip:AddLine("Right-click: preview the popups", 0.91, 0.69, 0.30)
    GameTooltip:Show()
end
function NiceLoot_OnAddonCompartmentLeave() GameTooltip:Hide() end
