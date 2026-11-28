local passed, failed = 0, 0

local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
    else
        failed = failed + 1
        print("FAIL: " .. name .. "\n  " .. tostring(err))
    end
end

local function eq(actual, expected, msg)
    if actual ~= expected then
        error((msg or "values differ") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end

local HAWK = 1293241
local ARCANE = 3044
local SECRET = {}

local function newEnv(opts)
    opts = opts or {}
    local env = { now = 1000, frames = {}, printed = {}, timers = {}, actions = {}, totems = {}, macros = {}, secret = false }
    local G = setmetatable({}, { __index = _G })
    env.G = G
    G._G = G

    local permissive = {
        __index = function(_, k)
            if type(k) == "string" and k:match("^[A-Z]") then return function() end end
        end,
    }

    local function fontString()
        local fs = setmetatable({ shown = true }, permissive)
        function fs:SetFont(path, size, flags)
            if env.badFonts and env.badFonts[path] then return false end
            self.font, self.size, self.flags = path, size, flags
            return true
        end
        function fs:SetPoint(point, rel, relPoint, x, y) self.point = { point, rel, relPoint, x, y } end
        function fs:ClearAllPoints() self.point = nil end
        function fs:SetText(t) self.text = t end
        function fs:SetFontObject(o) self.fontObject = o end
        function fs:GetText() return self.text end
        function fs:SetTextColor() end
        function fs:Show() self.shown = true end
        function fs:Hide() self.shown = false end
        return fs
    end

    local function frame(name, parent, kind)
        local f = setmetatable({ name = name, parent = parent, kind = kind, scripts = {}, events = {}, shown = true, level = 1 }, permissive)
        if kind == "Slider" then
            f.isSlider = true
            function f:SetMinMaxValues(lo, hi) self.min, self.max = lo, hi end
            function f:SetValue(v)
                self.value = v
                if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, v) end
            end
            function f:GetValue() return self.value end
            function f:Init(value, lo, hi, steps, formatters)
                self.value, self.min, self.max, self.steps, self.formatters = value, lo, hi, steps, formatters
            end
            function f:RegisterCallback(event, fn) self.callbacks = self.callbacks or {}; self.callbacks[event] = fn end
        end
        if kind == "DropdownButton" then
            function f:SetupMenu(fn) self.menuFn = fn; self:GenerateMenu() end
            function f:GenerateMenu() self.root = env.newRoot(); self.menuFn(self, self.root) end
        end
        function f:SetScript(k, fn) self.scripts[k] = fn end
        function f:GetScript(k) return self.scripts[k] end
        function f:RegisterEvent(e)
            if opts.unknownEvents and opts.unknownEvents[e] then error("Attempt to register unknown event \"" .. e .. "\"") end
            self.events[e] = true
        end
        function f:RegisterUnitEvent(e, ...)
            self.events[e] = true
            self.units = self.units or {}
            self.units[e] = {}
            for i = 1, select("#", ...) do self.units[e][(select(i, ...))] = true end
        end
        function f:UnregisterEvent(e) self.events[e] = nil end
        function f:SetAllPoints() end
        function f:SetPoint() end
        function f:SetFrameLevel(l) self.level = l end
        function f:GetFrameLevel() return self.level end
        function f:SetFrameStrata() end
        function f:EnableMouse() end
        function f:Show() self.shown = true end
        function f:Hide() self.shown = false end
        function f:IsShown() return self.shown end
        function f:GetName() return self.name end
        function f:GetAttribute(k) return self.attrs and self.attrs[k] end
        function f:CreateFontString()
            self.fs = fontString()
            self.strings = self.strings or {}
            self.strings[#self.strings + 1] = self.fs
            return self.fs
        end
        function f:CreateTexture()
            local tex = setmetatable({ shown = true, plays = 0, playing = false }, permissive)
            function tex:Show() self.shown = true end
            function tex:Hide() self.shown = false end
            function tex:SetTexture(path) self.path = path end
            function tex:SetSize(w, h) self.width, self.height = w, h end
            function tex:CreateAnimationGroup()
                local group = setmetatable({}, permissive)
                function group:CreateAnimation() return setmetatable({}, permissive) end
                function group:Play() tex.playing = true; tex.plays = tex.plays + 1 end
                function group:Stop() tex.playing = false end
                function group:IsPlaying() return tex.playing end
                return group
            end
            self.textures = self.textures or {}
            self.textures[#self.textures + 1] = tex
            return tex
        end
        function f:GetWidth() return self.width or 36 end
        function f:GetParent() return self.parent end
        if kind == "CheckButton" then
            function f:SetChecked(v) self.checked = v and true or false end
            function f:GetChecked() return self.checked end
        end
        return f
    end

    function G.CreateFrame(kind, name, parent)
        local f = frame(name, parent, kind)
        env.frames[#env.frames + 1] = f
        if name then G[name] = f end
        return f
    end

    function env.addButton(name, action)
        local b = frame(name)
        b.action = action
        G[name] = b
        return b
    end

    G.UIParent = frame("UIParent")
    G.NumberFontNormal = { GetFont = function() return "Fonts\\ARIALN.TTF", 14, "OUTLINE" end }
    env.settingsCalls = { open = {}, registered = {}, addon = {} }
    env.previewFonts = {}
    function env.newRoot()
        local root = { entries = {} }
        function root:SetScrollMode(n) self.scroll = n end
        function root:CreateRadio(text, isSelected, setSelected, data)
            local entry = { text = text, isSelected = isSelected, setSelected = setSelected, data = data, initializers = {} }
            function entry:AddInitializer(fn) self.initializers[#self.initializers + 1] = fn end
            self.entries[#self.entries + 1] = entry
            return entry
        end
        return root
    end
    function env.initEntry(entry, button)
        button = button or { fontString = fontString() }
        for _, fn in ipairs(entry.initializers) do fn(button) end
        return button
    end
    function env.dropdown(i)
        local n = 0
        for _, f in ipairs(env.frames) do
            if f.kind == "DropdownButton" then
                n = n + 1
                if n == i then return f end
            end
        end
    end
    function env.slider()
        for _, f in ipairs(env.frames) do
            if f.kind == "Slider" then return f end
        end
    end
    G.CreateFont = function(name)
        local font = { name = name }
        function font:SetFont(path, size, flags)
            if env.badFonts and env.badFonts[path] then error("bad font") end
            self.path, self.size, self.flags = path, size, flags
        end
        function font:SetTextColor() end
        env.previewFonts[#env.previewFonts + 1] = font
        return font
    end
    G.Settings = {
        RegisterCanvasLayoutCategory = function(panel, name)
            local cat = { panel = panel, name = name, GetID = function() return 77 end }
            env.settingsCalls.registered[#env.settingsCalls.registered + 1] = cat
            return cat
        end,
        RegisterAddOnCategory = function(cat) env.settingsCalls.addon[#env.settingsCalls.addon + 1] = cat end,
        OpenToCategory = function(id) env.settingsCalls.open[#env.settingsCalls.open + 1] = id end,
    }
    G.MinimalSliderWithSteppersMixin = { Label = { Right = 1 }, Event = { OnValueChanged = "OnValueChanged" } }
    G.CreateMinimalSliderFormatter = function(position, fn) return { position = position, fn = fn } end
    G.LibStub = function(name)
        if name == "LibSharedMedia-3.0" then return env.lsm end
    end
    G.GetTime = function() return env.now end
    G.issecretvalue = function(v) return v == SECRET end
    G.MAX_TOTEMS = 4
    G.InCombatLockdown = function() return false end
    G.UnitClass = function() return opts.class or "Hunter", opts.classToken or "HUNTER" end
    G.C_Spell = { GetSpellTexture = function(id) return 900000 + (id % 10) end }
    G.C_Timer = { After = function(d, fn) env.timers[#env.timers + 1] = { d = d, fn = fn } end }
    G.GetActionInfo = function(a)
        if env.actionError and env.actionError[a] then error("boom") end
        local x = env.actions[a]
        if x then return x[1], x[2] end
    end
    G.GetMacroSpell = function(i) return env.macros[i] end
    G.GetTotemInfo = function(slot)
        if env.secret then return SECRET, SECRET, SECRET, SECRET, SECRET end
        local t = env.totems[slot]
        if not t then return false, "", 0, 0, nil end
        return true, t.name, t.start, t.dur, t.icon
    end
    G.SlashCmdList = {}
    G.print = function(...)
        local parts = {}
        for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
        env.printed[#env.printed + 1] = table.concat(parts, " ")
    end

    local ns = {}
    for _, file in ipairs({ "Locales/enUS.lua", "Core.lua", "HawkCount.lua", "Options.lua" }) do
        local chunk = assert(loadfile(file))
        setfenv(chunk, G)
        chunk("HawkCount", ns)
        if file == "Locales/enUS.lua" then
            for key, value in pairs(opts.strings or {}) do ns.L[key] = value end
        end
    end
    env.ns = ns

    function env.fire(event, ...)
        for _, f in ipairs(env.frames) do
            local filter = f.units and f.units[event]
            if f.events[event] and f.scripts.OnEvent and (not filter or filter[(...)]) then
                f.scripts.OnEvent(f, event, ...)
            end
        end
    end

    function env.tick(dt)
        for _, f in ipairs(env.frames) do
            if f.scripts.OnUpdate then f.scripts.OnUpdate(f, dt or 0.3) end
        end
    end

    function env.advance(sec)
        env.now = env.now + sec
        env.tick(0.3)
    end

    function env.cast(id)
        env.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", id or HAWK)
    end

    function env.display(btn)
        for _, f in ipairs(env.frames) do
            if f.parent == btn and f.fs then return f.shown and f.fs.shown and f.fs.text or nil end
        end
    end

    function env.overlayFS(btn)
        for _, f in ipairs(env.frames) do
            if f.parent == btn and f.fs then return f.fs end
        end
    end

    function env.hasOverlay(btn)
        for _, f in ipairs(env.frames) do
            if f.parent == btn and f.fs then return true end
        end
        return false
    end

    return env
end

local function login(opts, setup)
    local env = newEnv(opts)
    if setup then setup(env) end
    env.fire("ADDON_LOADED", "HawkCount")
    env.fire("PLAYER_ENTERING_WORLD")
    env.tick(0.3)
    return env
end

test("shouldLoadAndRegisterItsEvents", function()
    local env = login()
    local seen = {}
    for _, f in ipairs(env.frames) do
        for e in pairs(f.events) do seen[e] = true end
    end
    eq(seen.UNIT_SPELLCAST_SUCCEEDED, true)
    eq(seen.PLAYER_TOTEM_UPDATE, true)
    eq(seen.ACTIONBAR_SLOT_CHANGED, true)
end)

test("shouldLoadEvenWhenAnEventDoesNotExistOnTheClient", function()
    local env = login({ unknownEvents = { UPDATE_BONUS_ACTIONBAR = true } })
    eq(env.frames[1] ~= nil, true)
end)

test("shouldShowNothingBeforeAnyHawkIsSummoned", function()
    local env = login(nil, function(e)
        e.actions[1] = { "spell", HAWK }
        e.addButton("ActionButton1", 1)
    end)
    eq(env.display(env.G.ActionButton1), nil)
end)

test("shouldShowTheCountOnlyOnTheHawkButton", function()
    local env = login(nil, function(e)
        e.actions[1] = { "spell", HAWK }
        e.actions[2] = { "spell", ARCANE }
        e.addButton("ActionButton1", 1)
        e.addButton("ActionButton2", 2)
    end)
    env.cast()
    env.tick()
    eq(env.display(env.G.ActionButton1), 1)
    eq(env.hasOverlay(env.G.ActionButton2), false)
end)

test("shouldCountUpToTwoAndNoFurther", function()
    local env = login(nil, function(e)
        e.actions[1] = { "spell", HAWK }
        e.addButton("ActionButton1", 1)
    end)
    env.cast(); env.advance(6)
    env.cast(); env.tick()
    eq(env.display(env.G.ActionButton1), 2)
    env.advance(6)
    env.cast(); env.tick()
    eq(env.display(env.G.ActionButton1), 2)
end)

test("shouldHideTheNumberWhenTheHawksExpire", function()
    local env = login(nil, function(e)
        e.actions[1] = { "spell", HAWK }
        e.addButton("ActionButton1", 1)
    end)
    env.cast(); env.tick()
    eq(env.display(env.G.ActionButton1), 1)
    env.advance(19)
    eq(env.display(env.G.ActionButton1), nil)
end)

test("shouldIgnoreOtherSpellCasts", function()
    local env = login(nil, function(e)
        e.actions[1] = { "spell", HAWK }
        e.addButton("ActionButton1", 1)
    end)
    env.cast(ARCANE); env.tick()
    eq(env.display(env.G.ActionButton1), nil)
end)

test("shouldIgnoreCastsFromOtherUnits", function()
    local env = login(nil, function(e)
        e.actions[1] = { "spell", HAWK }
        e.addButton("ActionButton1", 1)
    end)
    env.fire("UNIT_SPELLCAST_SUCCEEDED", "target", "guid", HAWK)
    env.tick()
    eq(env.display(env.G.ActionButton1), nil)
end)

test("shouldFindEllesmereButtons", function()
    local env = login(nil, function(e)
        e.actions[5] = { "spell", HAWK }
        e.addButton("EABButton5", 5)
    end)
    env.cast(); env.tick()
    eq(env.display(env.G.EABButton5), 1)
end)

test("shouldFindEveryBlizzardBarButton", function()
    local env = login(nil, function(e)
        e.actions[61] = { "spell", HAWK }
        e.addButton("MultiBarBottomLeftButton3", 61)
    end)
    env.cast(); env.tick()
    eq(env.display(env.G.MultiBarBottomLeftButton3), 1)
end)

test("shouldShowOnEveryButtonHoldingHawk", function()
    local env = login(nil, function(e)
        e.actions[1] = { "spell", HAWK }
        e.actions[2] = { "spell", 1293527 }
        e.addButton("ActionButton1", 1)
        e.addButton("EABButton9", 2)
    end)
    env.cast(); env.tick()
    eq(env.display(env.G.ActionButton1), 1)
    eq(env.display(env.G.EABButton9), 1)
end)

test("shouldFollowTheHawkWhenItMovesToAnotherSlot", function()
    local env = login(nil, function(e)
        e.actions[1] = { "spell", HAWK }
        e.addButton("ActionButton1", 1)
        e.addButton("ActionButton2", 2)
    end)
    env.cast(); env.tick()
    eq(env.display(env.G.ActionButton1), 1)
    env.actions[1] = nil
    env.actions[2] = { "spell", HAWK }
    env.fire("ACTIONBAR_SLOT_CHANGED", 1)
    env.tick()
    eq(env.display(env.G.ActionButton1), nil)
    eq(env.display(env.G.ActionButton2), 1)
end)

test("shouldFindHawkInsideAMacroSlot", function()
    local env = login(nil, function(e)
        e.actions[1] = { "macro", 7 }
        e.macros[7] = HAWK
        e.addButton("ActionButton1", 1)
    end)
    env.cast(); env.tick()
    eq(env.display(env.G.ActionButton1), 1)
end)

test("shouldSurviveAnActionSlotThatErrors", function()
    local env = login(nil, function(e)
        e.actionError = { [1] = true }
        e.actions[2] = { "spell", HAWK }
        e.addButton("ActionButton1", 1)
        e.addButton("ActionButton2", 2)
    end)
    env.cast(); env.tick()
    eq(env.display(env.G.ActionButton2), 1)
end)

test("shouldReadTheCountFromTotemSlotsAfterAReload", function()
    local env = login(nil, function(e)
        e.actions[1] = { "spell", HAWK }
        e.addButton("ActionButton1", 1)
        e.totems[1] = { name = "Hawk", start = e.now - 5, dur = 18, icon = 900001 }
    end)
    env.fire("PLAYER_TOTEM_UPDATE", 1)
    env.tick()
    eq(env.display(env.G.ActionButton1), 1)
end)

test("shouldRecogniseAHawkTotemByItsIcon", function()
    local env = login(nil, function(e)
        e.actions[1] = { "spell", HAWK }
        e.addButton("ActionButton1", 1)
        e.totems[2] = { name = "Habicht", start = e.now - 2, dur = 18, icon = 900001 }
    end)
    env.fire("PLAYER_TOTEM_UPDATE", 2)
    env.tick()
    eq(env.display(env.G.ActionButton1), 1)
end)

test("shouldDropAHawkThatLeavesItsTotemSlot", function()
    local env = login(nil, function(e)
        e.actions[1] = { "spell", HAWK }
        e.addButton("ActionButton1", 1)
    end)
    env.cast()
    env.totems[1] = { name = "Hawk", start = env.now, dur = 18, icon = 900001 }
    env.fire("PLAYER_TOTEM_UPDATE", 1)
    env.advance(5)
    eq(env.display(env.G.ActionButton1), 1)
    env.totems[1] = nil
    env.fire("PLAYER_TOTEM_UPDATE", 1)
    env.tick()
    eq(env.display(env.G.ActionButton1), nil)
end)

test("shouldKeepCountingFromCastsWhenTotemsAreHiddenInCombat", function()
    local env = login(nil, function(e)
        e.actions[1] = { "spell", HAWK }
        e.addButton("ActionButton1", 1)
    end)
    env.secret = true
    env.cast(); env.advance(6)
    env.cast(); env.tick()
    eq(env.display(env.G.ActionButton1), 2)
    env.advance(13)
    eq(env.display(env.G.ActionButton1), 1)
end)

test("shouldNotZeroTheCountWhenHawksNeverAppearInTotemSlots", function()
    local env = login(nil, function(e)
        e.actions[1] = { "spell", HAWK }
        e.addButton("ActionButton1", 1)
    end)
    env.cast()
    env.advance(3)
    env.fire("PLAYER_TOTEM_UPDATE", 1)
    env.advance(3)
    eq(env.display(env.G.ActionButton1), 1)
end)

test("shouldClearTheCountOnDeath", function()
    local env = login(nil, function(e)
        e.actions[1] = { "spell", HAWK }
        e.addButton("ActionButton1", 1)
    end)
    env.cast(); env.tick()
    env.fire("PLAYER_DEAD")
    env.tick()
    eq(env.display(env.G.ActionButton1), nil)
end)

test("shouldDoNothingForNonHunters", function()
    local env = login({ class = "Mage", classToken = "MAGE" }, function(e)
        e.actions[1] = { "spell", HAWK }
        e.addButton("ActionButton1", 1)
    end)
    env.cast(); env.tick()
    eq(env.hasOverlay(env.G.ActionButton1), false)
end)

test("shouldPickUpButtonsCreatedAfterLogin", function()
    local env = login()
    env.actions[5] = { "spell", HAWK }
    env.addButton("EABButton5", 5)
    for _, t in ipairs(env.timers) do t.fn() end
    env.cast(); env.tick()
    eq(env.display(env.G.EABButton5), 1)
end)

test("shouldPrintDebugInformation", function()
    local env = login(nil, function(e)
        e.actions[1] = { "spell", HAWK }
        e.addButton("ActionButton1", 1)
        e.totems[1] = { name = "Hawk", start = e.now - 5, dur = 18, icon = 900001 }
    end)
    env.cast()
    env.G.SlashCmdList.HAWKCOUNT("debug")
    local text = table.concat(env.printed, "\n")
    eq(text:find("ActionButton1", 1, true) ~= nil, true, "lists the button")
    eq(text:find("totem", 1, true) ~= nil, true, "lists the totem scan")
end)

local function hawkButton(e)
    e.actions[1] = { "spell", HAWK }
    e.addButton("ActionButton1", 1)
end

local function lsmWith(names, paths)
    return {
        List = function() return names end,
        Fetch = function(_, _, n) return paths[n] end,
    }
end

test("shouldCreateDefaultSettingsOnFirstLoad", function()
    local env = login(nil, hawkButton)
    eq(type(env.G.HawkCountDB), "table")
    eq(env.G.HawkCountDB.font, nil)
    eq(env.G.HawkCountDB.size, 14)
end)

test("shouldUseTheGameFontAtTheDefaultSizeByDefault", function()
    local env = login(nil, hawkButton)
    env.cast(); env.tick()
    local fs = env.overlayFS(env.G.ActionButton1)
    eq(fs.font, "Fonts\\ARIALN.TTF")
    eq(fs.size, 14)
    eq(fs.flags, "OUTLINE")
end)

test("shouldApplyTheSavedFontAndSize", function()
    local env = login(nil, function(e)
        hawkButton(e)
        e.G.HawkCountDB = { font = "Fonts\\MORPHEUS.TTF", size = 22 }
    end)
    env.cast(); env.tick()
    local fs = env.overlayFS(env.G.ActionButton1)
    eq(fs.font, "Fonts\\MORPHEUS.TTF")
    eq(fs.size, 22)
end)

test("shouldResizeExistingOverlaysWhenTheSizeChanges", function()
    local env = login(nil, hawkButton)
    env.cast(); env.tick()
    env.ns.SetSize(26)
    eq(env.overlayFS(env.G.ActionButton1).size, 26)
    eq(env.G.HawkCountDB.size, 26)
end)

test("shouldClampTheSizeItSaves", function()
    local env = login(nil, hawkButton)
    env.ns.SetSize(500)
    eq(env.G.HawkCountDB.size, 40)
end)

test("shouldChangeTheFontOnExistingOverlays", function()
    local env = login(nil, hawkButton)
    env.cast(); env.tick()
    env.ns.SetFont("Fonts\\SKURRI.TTF")
    eq(env.overlayFS(env.G.ActionButton1).font, "Fonts\\SKURRI.TTF")
    eq(env.G.HawkCountDB.font, "Fonts\\SKURRI.TTF")
end)

test("shouldRestoreTheGameFontWhenGivenNil", function()
    local env = login(nil, hawkButton)
    env.cast(); env.tick()
    env.ns.SetFont("Fonts\\SKURRI.TTF")
    env.ns.SetFont(nil)
    eq(env.overlayFS(env.G.ActionButton1).font, "Fonts\\ARIALN.TTF")
    eq(env.G.HawkCountDB.font, nil)
end)

test("shouldFallBackToTheGameFontWhenTheSavedFontWillNotLoad", function()
    local env = login(nil, function(e)
        hawkButton(e)
        e.G.HawkCountDB = { font = "Gone.ttf", size = 18 }
        e.badFonts = { ["Gone.ttf"] = true }
    end)
    env.cast(); env.tick()
    local fs = env.overlayFS(env.G.ActionButton1)
    eq(fs.font, "Fonts\\ARIALN.TTF")
    eq(fs.size, 18)
end)

test("shouldKeepOtherSettingsWhenTheSavedTableIsMissingFields", function()
    local env = login(nil, function(e) e.G.HawkCountDB = { font = nil } end)
    eq(env.G.HawkCountDB.size, 14)
end)


test("shouldOpenTheOptionsFromTheSlashCommand", function()
    local env = login()
    env.G.SlashCmdList.HAWKCOUNT("config")
    eq(env.settingsCalls.open[1], 77)
end)

test("shouldStillLoadWhenTheSettingsApiIsMissing", function()
    local env = login(nil, function(e) e.G.Settings = nil end)
    env.G.SlashCmdList.HAWKCOUNT("config")
    eq(type(env.G.HawkCountDB), "table")
end)

test("shouldOfferSharedMediaFontsInTheList", function()
    local env = login(nil, function(e)
        e.lsm = lsmWith({ "Arial Narrow", "Friz Quadrata" }, { ["Arial Narrow"] = "AN.ttf", ["Friz Quadrata"] = "FQ.ttf" })
    end)
    local list = env.ns.FontChoices()
    eq(list[1].name, "Game default")
    eq(list[2].name, "Arial Narrow")
    eq(list[3].path, "FQ.ttf")
end)

test("shouldOfferBuiltInFontsWithoutSharedMedia", function()
    local env = login()
    local list = env.ns.FontChoices()
    eq(list[1].name, "Game default")
    eq(#list > 1, true)
end)



test("shouldPutTheNumberInTheBottomRightByDefault", function()
    local env = login(nil, hawkButton)
    env.cast(); env.tick()
    local fs = env.overlayFS(env.G.ActionButton1)
    eq(fs.point[1], "BOTTOMRIGHT")
    eq(fs.point[4], -2)
    eq(fs.point[5], 2)
end)

test("shouldUseTheSavedCorner", function()
    local env = login(nil, function(e)
        hawkButton(e)
        e.G.HawkCountDB = { corner = "TOPLEFT" }
    end)
    env.cast(); env.tick()
    local fs = env.overlayFS(env.G.ActionButton1)
    eq(fs.point[1], "TOPLEFT")
    eq(fs.point[4], 2)
    eq(fs.point[5], -2)
end)

test("shouldIgnoreAnInvalidSavedCorner", function()
    local env = login(nil, function(e)
        hawkButton(e)
        e.G.HawkCountDB = { corner = "MIDDLE" }
    end)
    env.cast(); env.tick()
    eq(env.overlayFS(env.G.ActionButton1).point[1], "BOTTOMRIGHT")
    eq(env.G.HawkCountDB.corner, "BOTTOMRIGHT")
end)

test("shouldMoveExistingNumbersWhenTheCornerChanges", function()
    local env = login(nil, hawkButton)
    env.cast(); env.tick()
    env.ns.SetCorner("TOPRIGHT")
    local fs = env.overlayFS(env.G.ActionButton1)
    eq(fs.point[1], "TOPRIGHT")
    eq(fs.point[4], -2)
    eq(fs.point[5], -2)
    eq(env.G.HawkCountDB.corner, "TOPRIGHT")
end)

test("shouldRejectAnInvalidCornerFromTheSetter", function()
    local env = login(nil, hawkButton)
    env.ns.SetCorner("MIDDLE")
    eq(env.G.HawkCountDB.corner, "BOTTOMRIGHT")
end)

test("shouldKeepTheCornerWhenTheFontChanges", function()
    local env = login(nil, hawkButton)
    env.cast(); env.tick()
    env.ns.SetCorner("TOPLEFT")
    env.ns.SetFont("Fonts\\SKURRI.TTF")
    eq(env.overlayFS(env.G.ActionButton1).point[1], "TOPLEFT")
end)


test("shouldRegisterOneOptionsCategoryWithItsPanel", function()
    local env = login()
    eq(#env.settingsCalls.registered, 1)
    eq(env.settingsCalls.registered[1].name, "HawkCount")
    eq(env.settingsCalls.registered[1].panel ~= nil, true)
    eq(#env.settingsCalls.addon, 1)
end)

local function fontMenu(env)
    local dd = env.dropdown(1)
    return dd.root
end

local function twoFonts(e)
    e.lsm = lsmWith({ "Arial Narrow", "Morpheus" }, { ["Arial Narrow"] = "AN.ttf", Morpheus = "MO.ttf" })
end

test("shouldListFontsAsRadioEntriesInAScrollingMenu", function()
    local env = login(nil, twoFonts)
    local root = fontMenu(env)
    eq(root.scroll, 250)
    eq(#root.entries, 3)
    eq(root.entries[1].text, "Game default")
    eq(root.entries[2].text, "Arial Narrow")
    eq(root.entries[3].text, "Morpheus")
end)

test("shouldRenderEachFontEntryInItsOwnFont", function()
    local env = login(nil, twoFonts)
    local root = fontMenu(env)
    local button = env.initEntry(root.entries[3])
    eq(env.previewFonts[#env.previewFonts].path, "MO.ttf")
    eq(button.fontString.fontObject, env.previewFonts[#env.previewFonts])
end)

test("shouldLeaveTheGameDefaultEntryInThePlainMenuFont", function()
    local env = login(nil, twoFonts)
    local button = env.initEntry(fontMenu(env).entries[1])
    eq(button.fontString.fontObject, nil)
end)

test("shouldBuildEachPreviewFontOnlyOnce", function()
    local env = login(nil, twoFonts)
    env.initEntry(fontMenu(env).entries[3])
    local count = #env.previewFonts
    env.dropdown(1):GenerateMenu()
    env.initEntry(fontMenu(env).entries[3])
    eq(#env.previewFonts, count)
end)

test("shouldKeepAFontEntryPlainWhenItsFontWillNotLoad", function()
    local env = login(nil, function(e)
        twoFonts(e)
        e.badFonts = { ["MO.ttf"] = true }
    end)
    local button = env.initEntry(fontMenu(env).entries[3])
    eq(button.fontString.fontObject, nil)
end)

test("shouldCopeWithAMenuButtonWithoutAFontString", function()
    local env = login(nil, twoFonts)
    env.initEntry(fontMenu(env).entries[3], {})
end)

test("shouldPickTheFontFromTheDropdown", function()
    local env = login(nil, function(e) hawkButton(e); twoFonts(e) end)
    env.cast(); env.tick()
    local root = fontMenu(env)
    root.entries[3].setSelected()
    eq(env.G.HawkCountDB.font, "MO.ttf")
    eq(env.overlayFS(env.G.ActionButton1).font, "MO.ttf")
    root.entries[1].setSelected()
    eq(env.G.HawkCountDB.font, nil)
end)

test("shouldMarkTheCurrentFontAsSelected", function()
    local env = login(nil, twoFonts)
    local root = fontMenu(env)
    eq(root.entries[1].isSelected(), true)
    env.ns.SetFont("MO.ttf")
    eq(root.entries[1].isSelected(), false)
    eq(root.entries[3].isSelected(), true)
end)

test("shouldReadTheFontListFreshWhenTheMenuIsGenerated", function()
    local env = login(nil, function(e) e.lsm = lsmWith({ "Arial Narrow" }, { ["Arial Narrow"] = "AN.ttf" }) end)
    eq(#fontMenu(env).entries, 2)
    env.lsm = lsmWith({ "Arial Narrow", "Late Font" }, { ["Arial Narrow"] = "AN.ttf", ["Late Font"] = "LF.ttf" })
    env.dropdown(1):GenerateMenu()
    eq(#fontMenu(env).entries, 3)
end)

test("shouldOfferFourCornersInTheCornerDropdown", function()
    local env = login()
    local root = env.dropdown(2).root
    eq(#root.entries, 4)
    eq(root.entries[1].text, "Top left")
    eq(root.entries[4].text, "Bottom right")
    eq(root.entries[4].isSelected(), true)
end)

test("shouldPickTheCornerFromTheDropdown", function()
    local env = login(nil, hawkButton)
    env.cast(); env.tick()
    local root = env.dropdown(2).root
    root.entries[1].setSelected()
    eq(env.overlayFS(env.G.ActionButton1).point[1], "TOPLEFT")
    eq(root.entries[1].isSelected(), true)
end)

test("shouldOfferASizeSliderFromEightToForty", function()
    local env = login()
    local slider = env.slider()
    eq(slider.min, 8)
    eq(slider.max, 40)
    eq(slider.steps, 32)
    eq(slider.value, 14)
end)

test("shouldChangeTheSizeFromTheSlider", function()
    local env = login(nil, hawkButton)
    env.cast(); env.tick()
    env.slider().callbacks.OnValueChanged(nil, 25)
    eq(env.overlayFS(env.G.ActionButton1).size, 25)
end)

test("shouldShowTheRoundedSizeBesideTheSlider", function()
    local env = login()
    local formatter = env.slider().formatters[env.G.MinimalSliderWithSteppersMixin.Label.Right]
    eq(formatter.fn(18), "18")
    eq(formatter.fn(17.6), "18")
end)

test("shouldSkipTheSliderWhenTheSliderMixinIsMissing", function()
    local env = login(nil, function(e) e.G.MinimalSliderWithSteppersMixin = nil end)
    eq(env.slider(), nil)
end)

test("shouldSyncTheControlsWhenThePanelOpens", function()
    local env = login(nil, twoFonts)
    env.ns.SetFont("MO.ttf")
    env.ns.SetSize(30)
    local panel = env.settingsCalls.registered[1].panel
    local before = fontMenu(env)
    panel.scripts.OnShow(panel)
    eq(fontMenu(env) ~= before, true)
    eq(env.slider().value, 30)
end)

local function read(path)
    local f = assert(io.open(path))
    local s = f:read("*a")
    f:close()
    return s
end

local function labels(env)
    local seen = {}
    for _, f in ipairs(env.frames) do
        for _, fs in ipairs(f.strings or {}) do seen[fs.text or ""] = true end
    end
    return seen
end

test("shouldShowTranslatedPanelLabels", function()
    local env = login({ strings = { Font = "Schrift", Size = "Größe", Corner = "Ecke" } })
    local seen = labels(env)
    eq(seen["Schrift"], true)
    eq(seen["Größe"], true)
    eq(seen["Ecke"], true)
end)

test("shouldShowTranslatedCornerAndFontNames", function()
    local env = login({ strings = { ["Top left"] = "Oben links", ["Game default"] = "Spielstandard" } })
    eq(env.dropdown(2).root.entries[1].text, "Oben links")
    eq(fontMenu(env).entries[1].text, "Spielstandard")
    eq(fontMenu(env).entries[1].isSelected(), true)
end)

test("shouldPrintTheTranslatedHelpLine", function()
    local key = "HawkCount: shows active Summon Hawks on your Summon Hawk buttons. /hawkcount config for font, size, corner and flashing, /hawkcount debug for diagnostics."
    local env = login({ strings = { [key] = "Hilfe" } })
    env.G.SlashCmdList.HAWKCOUNT("")
    eq(env.printed[#env.printed], "Hilfe")
end)

test("shouldPrintTheTranslatedErrorPrefix", function()
    local env = login({ strings = { ["HawkCount error:"] = "HawkCount-Fehler:" } }, function(e)
        e.G.UnitClass = function() error("boom") end
    end)
    eq(table.concat(env.printed, "\n"):find("HawkCount-Fehler:", 1, true) ~= nil, true)
end)

test("shouldPrintTheTranslatedMessageWhenTheOptionsPanelIsUnavailable", function()
    local key = "HawkCount: the options panel isn't available on this client."
    local env = login({ strings = { [key] = "Kein Optionsfenster" } }, function(e) e.G.Settings = nil end)
    env.G.SlashCmdList.HAWKCOUNT("config")
    eq(env.printed[#env.printed], "Kein Optionsfenster")
end)

test("shouldFallBackToTheEnglishKeyWhenAStringIsMissing", function()
    local env = login()
    eq(env.ns.L["Not translated"], "Not translated")
end)

test("shouldListEveryUsedStringInTheEnglishLocale", function()
    local ns = {}
    assert(loadfile("Locales/enUS.lua"))("HawkCount", ns)
    local used = 0
    for _, file in ipairs({ "Core.lua", "HawkCount.lua", "Options.lua" }) do
        for key in read(file):gmatch('L%["(.-)"%]') do
            used = used + 1
            eq(rawget(ns.L, key), key, file)
        end
    end
    eq(used > 0, true, "no localized strings found")
end)

test("shouldLoadTheLocaleBeforeTheCode", function()
    local toc = read("HawkCount.toc")
    local locale = toc:find("Locales\\enUS.lua", 1, true)
    eq(locale ~= nil and locale < toc:find("\nCore.lua", 1, true), true)
end)

local function glow(env, btn)
    for _, f in ipairs(env.frames) do
        if f.parent == btn and f.textures then return f.textures[1] end
    end
end

local function flashing(env)
    local g = glow(env, env.G.ActionButton1)
    return g ~= nil and g.shown and g.playing
end

local function checkbox(env)
    for _, f in ipairs(env.frames) do
        if f.kind == "CheckButton" then return f end
    end
end

local function oneHawk(opts, setup)
    local env = login(opts, function(e) hawkButton(e); if setup then setup(e) end end)
    env.cast()
    env.tick()
    return env
end

test("shouldNotFlashWhileTheHawkHasTimeLeft", function()
    local env = oneHawk()
    env.advance(14)
    eq(flashing(env), false)
end)

test("shouldFlashTheOrangeBorderInTheLastThreeSeconds", function()
    local env = oneHawk()
    env.advance(15.5)
    eq(flashing(env), true)
    local g = glow(env, env.G.ActionButton1)
    eq(g.path, "Interface\\Buttons\\UI-ActionButton-Border")
    eq(math.floor(g.width + 0.5), 61)
end)

test("shouldNotRestartThePulseOnEveryTick", function()
    local env = oneHawk()
    env.advance(15.5)
    env.tick()
    env.tick()
    eq(glow(env, env.G.ActionButton1).plays, 1)
end)

test("shouldResumeThePulseWhenTheGameStopsIt", function()
    local env = oneHawk()
    env.advance(15.5)
    glow(env, env.G.ActionButton1).playing = false
    env.tick()
    eq(flashing(env), true)
end)

test("shouldSyncTheFlashCheckboxWhenThePanelOpens", function()
    local env = login()
    env.ns.SetFlash(false)
    local panel = env.settingsCalls.registered[1].panel
    panel.scripts.OnShow(panel)
    eq(checkbox(env).checked, false)
end)

test("shouldStopFlashingWhenTheHawkExpires", function()
    local env = oneHawk()
    env.advance(15.5)
    env.advance(3)
    eq(flashing(env), false)
end)

test("shouldStopFlashingWhenARecastReplacesTheExpiringHawk", function()
    local env = oneHawk()
    env.advance(8)
    env.cast()
    env.advance(8)
    eq(flashing(env), true)
    env.cast()
    eq(flashing(env), false)
end)

test("shouldKeepFlashingWhenASecondHawkJoinsTheExpiringOne", function()
    local env = oneHawk()
    env.advance(16)
    env.cast()
    eq(flashing(env), true)
end)

test("shouldStopFlashingOnDeath", function()
    local env = oneHawk()
    env.advance(16)
    env.fire("PLAYER_DEAD")
    eq(flashing(env), false)
end)

test("shouldStopFlashingWhenHawkLeavesTheButton", function()
    local env = oneHawk()
    env.advance(16)
    env.actions = {}
    env.fire("ACTIONBAR_SLOT_CHANGED")
    env.tick()
    eq(glow(env, env.G.ActionButton1).playing, false)
end)

test("shouldNotFlashWhenTurnedOff", function()
    local env = oneHawk(nil, function(e) e.G.HawkCountDB = { flash = false } end)
    env.advance(16)
    eq(flashing(env), false)
    eq(env.display(env.G.ActionButton1), 1)
end)

test("shouldTurnFlashingOnByDefault", function()
    local env = login()
    eq(env.G.HawkCountDB.flash, true)
    eq(checkbox(env).checked, true)
end)

test("shouldToggleFlashingFromTheCheckbox", function()
    local env = oneHawk()
    env.advance(16)
    local box = checkbox(env)
    box:SetChecked(false)
    box.scripts.OnClick(box)
    eq(env.G.HawkCountDB.flash, false)
    eq(flashing(env), false)
    box:SetChecked(true)
    box.scripts.OnClick(box)
    eq(flashing(env), true)
end)

test("shouldLabelTheFlashCheckbox", function()
    local env = login({ strings = { ["Flash when expiring"] = "Blinken" } })
    eq(labels(env)["Blinken"], true)
end)

print(("%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
