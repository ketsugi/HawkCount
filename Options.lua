local _, ns = ...
local Core = ns.Core
local L = ns.L

local PREVIEW_SIZE = 14
local MENU_HEIGHT = 250
local CONTROL_WIDTH = 240

local previewFonts, previewCount = {}, 0

-- CreateFont names are global and fonts can't be freed, so each path is built once
local function PreviewFont(path)
    if previewFonts[path] == nil then
        previewCount = previewCount + 1
        local font = CreateFont("HawkCountPreview" .. previewCount)
        local ok = pcall(font.SetFont, font, path, PREVIEW_SIZE, "")
        previewFonts[path] = ok and font or false
    end
    return previewFonts[path] or nil
end

local function Label(panel, text, y)
    local fs = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, y)
    fs:SetText(text)
    return fs
end

local function Dropdown(panel, y, fill)
    local dd = CreateFrame("DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
    dd:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, y)
    dd:SetWidth(CONTROL_WIDTH)
    dd:SetupMenu(function(_, root)
        root:SetScrollMode(MENU_HEIGHT)
        fill(root)
    end)
    return dd
end

local function FillFonts(root)
    local list = ns.FontChoices()
    for _, f in ipairs(list) do
        local entry = root:CreateRadio(f.name,
            function() return Core.FontName(ns.FontChoices(), (ns.GetStyle())) == f.name end,
            function() ns.SetFont(f.path) end, f.name)
        if f.path then
            entry:AddInitializer(function(button)
                local font = button.fontString and PreviewFont(f.path)
                if font then button.fontString:SetFontObject(font) end
            end)
        end
    end
end

local function FillCorners(root)
    for _, c in ipairs(Core.CORNERS) do
        root:CreateRadio(c.name, function() return ns.GetCorner() == c.point end,
            function() ns.SetCorner(c.point) end, c.point)
    end
end

local function SizeSlider(panel, y)
    local mixin = MinimalSliderWithSteppersMixin
    if not (mixin and mixin.Label and mixin.Event and CreateMinimalSliderFormatter) then return end
    local right = mixin.Label.Right
    local formatters = {}
    formatters[right] = CreateMinimalSliderFormatter(right, function(v) return ("%d"):format(math.floor(v + 0.5)) end)
    local slider = CreateFrame("Slider", nil, panel, "MinimalSliderWithSteppersTemplate")
    slider:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, y)
    slider:SetWidth(CONTROL_WIDTH)
    slider:SetHeight(26)
    slider:Init(select(2, ns.GetStyle()), Core.MIN_SIZE, Core.MAX_SIZE, Core.MAX_SIZE - Core.MIN_SIZE, formatters)
    slider:RegisterCallback(mixin.Event.OnValueChanged, function(_, value) ns.SetSize(value) end)
    return slider
end

local function FlashCheckbox(panel, y)
    local box = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    box:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, y)
    box:SetChecked(ns.GetFlash())
    box:SetScript("OnClick", function(self) ns.SetFlash(self:GetChecked()) end)
    local label = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("LEFT", box, "RIGHT", 4, 0)
    label:SetText(L["Flash when expiring"])
    return box
end

function ns.BuildOptions()
    if not (Settings and Settings.RegisterCanvasLayoutCategory and CreateFrame) then return end
    local panel = CreateFrame("Frame")
    panel.name = "HawkCount"

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightHuge")
    title:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)
    title:SetText("HawkCount")

    Label(panel, L["Font"], -60)
    local fontDropdown = Dropdown(panel, -80, FillFonts)
    Label(panel, L["Size"], -130)
    local slider = SizeSlider(panel, -150)
    Label(panel, L["Corner"], -190)
    local cornerDropdown = Dropdown(panel, -210, FillCorners)
    local flashBox = FlashCheckbox(panel, -250)

    panel:SetScript("OnShow", function()
        fontDropdown:GenerateMenu()
        cornerDropdown:GenerateMenu()
        flashBox:SetChecked(ns.GetFlash())
        if slider then slider:SetValue((select(2, ns.GetStyle()))) end
    end)

    local category = Settings.RegisterCanvasLayoutCategory(panel, "HawkCount")
    Settings.RegisterAddOnCategory(category)
    ns.category = category
end

function ns.OpenOptions()
    if ns.category and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(ns.category:GetID())
    else
        print(L["HawkCount: the options panel isn't available on this client."])
    end
end
