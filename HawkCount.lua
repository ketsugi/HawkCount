local _, ns = ...
local Core = ns.Core
local L = ns.L

local NUM_TOTEMS = MAX_TOTEMS or 4
local TICK = 0.25
local tracker = Core.New()
local overlays = {}
local hawkButtons = {}
local dirty = true
local errored = false
local db = { size = Core.DEFAULT_SIZE, corner = Core.DEFAULT_CORNER, flash = true }
local FLAGS = "OUTLINE"
local GLOW_TEXTURE = "Interface\\Buttons\\UI-ActionButton-Border"
local GLOW_SCALE = 1.7

local function Secret(v)
    return issecretvalue ~= nil and issecretvalue(v)
end

local function Plain(v)
    return v ~= nil and not Secret(v)
end

local function SafeCall(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok and not errored then
        errored = true
        print("|cffff5555" .. L["HawkCount error:"] .. "|r " .. tostring(err))
    end
end

local function IsHunter()
    return select(2, UnitClass("player")) == "HUNTER"
end

local hawkIcons
local function HawkIcons()
    if hawkIcons then return hawkIcons end
    local found, all = {}, true
    for id in pairs(Core.HAWK_IDS) do
        local ok, tex = pcall(function() return C_Spell.GetSpellTexture(id) end)
        if ok and Plain(tex) then found[tex] = true else all = false end
    end
    if all then hawkIcons = found end
    return found
end

local function IsHawkTotem(name, icon)
    if Plain(icon) and HawkIcons()[icon] then return true end
    return Plain(name) and Core.IsHawkName(name)
end

-- nil when the game hides the slot (secret values in combat), false when it is empty
local function ReadTotem(slot)
    local ok, have, name, start, dur, icon = pcall(GetTotemInfo, slot)
    if not ok or Secret(have) then return nil end
    if not have then return false end
    if Secret(name) or Secret(start) or Secret(dur) or Secret(icon) then return nil end
    return true, name, start, dur, icon
end

local function CurrentCount()
    local now = GetTime()
    Core.Reconcile(tracker, Core.Scan(ReadTotem, IsHawkTotem, now, NUM_TOTEMS, Core.DURATION), now)
    return Core.Count(tracker, now)
end

local BUTTON_NAMES = {}
do
    local bars = {
        { "ActionButton", 12 }, { "MultiBarBottomLeftButton", 12 }, { "MultiBarBottomRightButton", 12 },
        { "MultiBarRightButton", 12 }, { "MultiBarLeftButton", 12 }, { "MultiBar5Button", 12 },
        { "MultiBar6Button", 12 }, { "MultiBar7Button", 12 }, { "EABButton", 200 },
    }
    for _, bar in ipairs(bars) do
        for i = 1, bar[2] do BUTTON_NAMES[#BUTTON_NAMES + 1] = bar[1] .. i end
    end
end

local function ActionOf(btn)
    local action = btn.action
    if type(action) ~= "number" then
        local ok, v = pcall(btn.GetAttribute, btn, "action")
        action = ok and v or nil
    end
    return type(action) == "number" and action or nil
end

local function HoldsHawk(action)
    local ok, kind, id = pcall(GetActionInfo, action)
    if not ok or not Plain(kind) or not Plain(id) then return false end
    if kind == "spell" then return Core.IsHawkSpell(id) end
    if kind == "macro" then
        local getSpell = (C_Macro and C_Macro.GetMacroSpell) or GetMacroSpell
        local ok2, spellID = pcall(getSpell, id)
        return ok2 and Plain(spellID) and Core.IsHawkSpell(spellID)
    end
    return false
end

local function DefaultFont()
    local ok, path = pcall(function() return (NumberFontNormal:GetFont()) end)
    return (ok and type(path) == "string") and path or "Fonts\\FRIZQT__.TTF"
end

local function ApplyStyle(fs)
    local size = Core.ClampSize(db.size)
    if db.font then
        local ok, result = pcall(fs.SetFont, fs, db.font, size, FLAGS)
        if ok and result ~= false then return end
    end
    fs:SetFont(DefaultFont(), size, FLAGS)
end

local function ApplyCorner(o)
    local corner = Core.ValidCorner(db.corner)
    local x, y = Core.CornerOffset(corner)
    o.text:ClearAllPoints()
    o.text:SetPoint(corner, o, corner, x, y)
end

local function Restyle()
    for _, o in pairs(overlays) do
        ApplyStyle(o.text)
        ApplyCorner(o)
    end
end

local function SharedMedia()
    return LibStub and LibStub("LibSharedMedia-3.0", true)
end

function ns.GetStyle()
    return db.font, Core.ClampSize(db.size)
end

function ns.SetSize(v)
    db.size = Core.ClampSize(v)
    Restyle()
end

function ns.GetCorner()
    return Core.ValidCorner(db.corner)
end

function ns.SetCorner(point)
    db.corner = Core.ValidCorner(point)
    Restyle()
end

function ns.SetFont(path)
    db.font = path
    Restyle()
end

function ns.FontChoices()
    local lsm = SharedMedia()
    if lsm then
        local ok, names = pcall(lsm.List, lsm, "font")
        if ok and type(names) == "table" then
            return Core.BuildFontList(names, function(n) return lsm:Fetch("font", n, true) end)
        end
    end
    return Core.BuildFontList(nil, nil)
end

local function AddGlow(o)
    o.glow = o:CreateTexture(nil, "ARTWORK")
    o.glow:SetPoint("CENTER", o, "CENTER", 0, 0)
    o.glow:SetTexture(GLOW_TEXTURE)
    o.glow:SetBlendMode("ADD")
    o.glow:SetVertexColor(1, 0.3, 0)
    o.glow:Hide()
    o.pulse = o.glow:CreateAnimationGroup()
    local fade = o.pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.2)
    fade:SetDuration(0.4)
    o.pulse:SetLooping("BOUNCE")
end

local function Overlay(btn)
    local o = overlays[btn]
    if o then return o end
    o = CreateFrame("Frame", nil, btn)
    o:SetAllPoints(btn)
    o:SetFrameLevel(btn:GetFrameLevel() + 10)
    AddGlow(o)
    o.text = o:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    ApplyStyle(o.text)
    ApplyCorner(o)
    overlays[btn] = o
    return o
end

local function SetFlashing(o, on)
    if o.flashing == on then
        -- the client may stop an animation behind our back, e.g. when the button is hidden
        if on and not o.pulse:IsPlaying() then o.pulse:Play() end
        return
    end
    o.flashing = on
    if on then
        local size = o:GetParent():GetWidth() * GLOW_SCALE
        o.glow:SetSize(size, size)
        o.glow:Show()
        o.pulse:Play()
    else
        o.pulse:Stop()
        o.glow:Hide()
    end
end

local function Discover()
    local found = {}
    for _, name in ipairs(BUTTON_NAMES) do
        local btn = _G[name]
        if btn then
            local action = ActionOf(btn)
            if action and HoldsHawk(action) then found[btn] = true end
        end
    end
    hawkButtons = found
    for btn, o in pairs(overlays) do
        if not found[btn] then
            SetFlashing(o, false)
            o:Hide()
        end
    end
end

local function Apply(count, expiring)
    for btn in pairs(hawkButtons) do
        local o = Overlay(btn)
        SetFlashing(o, expiring)
        if count > 0 then
            o.text:SetText(count)
            o:Show()
        else
            o:Hide()
        end
    end
end

local function Tick()
    if not IsHunter() then return end
    if dirty then
        dirty = false
        Discover()
    end
    local count = CurrentCount()
    Apply(count, db.flash and Core.Expiring(tracker, GetTime()))
end

function ns.GetFlash()
    return db.flash
end

function ns.SetFlash(on)
    db.flash = on and true or false
    Tick()
end

local function MarkDirty()
    dirty = true
end

local events = CreateFrame("Frame")
for _, event in ipairs({
    "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED",
    "UPDATE_BONUS_ACTIONBAR", "SPELLS_CHANGED", "PLAYER_DEAD", "PLAYER_TOTEM_UPDATE",
}) do
    pcall(events.RegisterEvent, events, event)
end
events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")

events:SetScript("OnEvent", function(_, event, ...)
    SafeCall(function(...)
        if event == "ADDON_LOADED" then
            if (...) ~= "HawkCount" then return end
            HawkCountDB = type(HawkCountDB) == "table" and HawkCountDB or {}
            db = HawkCountDB
            db.size = Core.ClampSize(db.size)
            db.corner = Core.ValidCorner(db.corner)
            db.flash = db.flash ~= false
            if ns.BuildOptions then SafeCall(ns.BuildOptions) end
            Restyle()
        elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
            local _, _, spellID = ...
            if Plain(spellID) and Core.IsHawkSpell(spellID) then
                Core.Cast(tracker, GetTime(), Core.DURATION)
                Tick()
            end
        elseif event == "PLAYER_TOTEM_UPDATE" then
            Tick()
        elseif event == "PLAYER_DEAD" then
            Core.Clear(tracker)
            Tick()
        else
            MarkDirty()
            if event == "PLAYER_ENTERING_WORLD" then
                C_Timer.After(3, MarkDirty)
            end
        end
    end, ...)
end)

local driver = CreateFrame("Frame")
local elapsed = 0
driver:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + dt
    if elapsed < TICK then return end
    elapsed = 0
    SafeCall(Tick)
end)

local function Debug()
    local now = GetTime()
    print("|cffFFAD38HawkCount debug|r  count=" .. Core.Count(tracker, now) .. "  totems proven=" .. tostring(tracker.proven))
    for slot = 1, NUM_TOTEMS do
        local have, name, start, dur, icon = ReadTotem(slot)
        local line
        if have == nil then
            line = "unreadable (secret)"
        elseif not have then
            line = "empty"
        else
            line = ("%s  icon=%s  left=%s  hawk=%s"):format(tostring(name), tostring(icon),
                (type(start) == "number" and type(dur) == "number") and ("%.1f"):format(start + dur - now) or "?",
                tostring(IsHawkTotem(name, icon)))
        end
        print("  totem " .. slot .. ": " .. line)
    end
    for i, e in ipairs(tracker.exps) do
        print(("  tracked hawk %d: %.1fs left"):format(i, e - now))
    end
    local n = 0
    for btn in pairs(hawkButtons) do
        n = n + 1
        print("  button: " .. tostring(btn:GetName()) .. " (action " .. tostring(ActionOf(btn)) .. ")")
    end
    if n == 0 then print("  no action button holds Summon Hawk") end
end

SLASH_HAWKCOUNT1 = "/hawkcount"
SlashCmdList.HAWKCOUNT = function(input)
    local cmd = (input or ""):lower():match("^%s*(%S*)")
    if cmd == "debug" then
        SafeCall(Debug)
    elseif cmd == "config" or cmd == "options" then
        if ns.OpenOptions then SafeCall(ns.OpenOptions) end
    else
        print(L["HawkCount: shows active Summon Hawks on your Summon Hawk buttons. /hawkcount config for font, size, corner and flashing, /hawkcount debug for diagnostics."])
    end
end
