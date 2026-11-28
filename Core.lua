local _, ns = ...

local L = ns.L
local Core = {}
ns.Core = Core

Core.MAX_HAWKS = 2
Core.DURATION = 18
Core.GRACE = 1.5
Core.WARN = 3
Core.HAWK_IDS = { [1293241] = true, [1293525] = true, [1293526] = true, [1293527] = true }

local HAWK_WORDS = { "hawk", "falke", "faucon", "halcón", "halcon", "falcão", "falcao", "falco", "ястреб", "Ястреб", "매", "鹰", "鷹" }

function Core.IsHawkSpell(id)
    return Core.HAWK_IDS[id] == true
end

function Core.IsHawkName(name)
    if type(name) ~= "string" or name == "" then return false end
    local lower = name:lower()
    for _, word in ipairs(HAWK_WORDS) do
        if lower:find(word, 1, true) then return true end
    end
    return false
end

function Core.New()
    return { exps = {}, lastCast = -math.huge, proven = false }
end

function Core.Clear(t)
    t.exps = {}
end

function Core.Prune(t, now)
    local kept = {}
    for _, e in ipairs(t.exps) do
        if e > now then kept[#kept + 1] = e end
    end
    table.sort(kept)
    t.exps = kept
end

function Core.Count(t, now)
    Core.Prune(t, now)
    return #t.exps
end

-- true when the hawk closest to expiring is within the warning window
function Core.Expiring(t, now)
    Core.Prune(t, now)
    return t.exps[1] ~= nil and t.exps[1] - now <= Core.WARN
end

function Core.Cast(t, now, duration)
    Core.Prune(t, now)
    if #t.exps >= Core.MAX_HAWKS then table.remove(t.exps, 1) end
    t.exps[#t.exps + 1] = now + (duration or Core.DURATION)
    table.sort(t.exps)
    t.lastCast = now
end

function Core.Sync(t, list, now)
    local kept = {}
    for _, e in ipairs(list) do
        if e > now then kept[#kept + 1] = e end
    end
    table.sort(kept)
    while #kept > Core.MAX_HAWKS do table.remove(kept, 1) end
    t.exps = kept
end

-- read(slot) returns have, name, start, duration, icon; have == nil means the slot is unreadable
function Core.Scan(read, isHawk, now, slots, duration)
    local list = {}
    for slot = 1, slots or 4 do
        local have, name, start, dur, icon = read(slot)
        if have == nil then return nil end
        if have and isHawk(name, icon) then
            if type(start) == "number" and type(dur) == "number" and dur > 0 then
                list[#list + 1] = start + dur
            else
                list[#list + 1] = now + (duration or Core.DURATION)
            end
        end
    end
    return list
end

-- Totem slots are trusted only once a hawk has been seen in one: if hawks never
-- use them, an empty scan would otherwise zero a correct count.
function Core.Reconcile(t, scan, now)
    if not scan then return end
    if #scan > 0 then t.proven = true end
    if #scan == 0 and not t.proven then return end
    Core.Prune(t, now)
    if now - t.lastCast < Core.GRACE and #scan < #t.exps then return end
    Core.Sync(t, scan, now)
end

Core.DEFAULT_SIZE = 14
Core.MIN_SIZE = 8
Core.MAX_SIZE = 40
Core.DEFAULT_FONT_NAME = L["Game default"]
Core.BUILTIN_FONTS = {
    { name = "Friz Quadrata", path = "Fonts\\FRIZQT__.TTF" },
    { name = "Arial Narrow", path = "Fonts\\ARIALN.TTF" },
    { name = "Skurri", path = "Fonts\\skurri.ttf" },
    { name = "Morpheus", path = "Fonts\\MORPHEUS.TTF" },
}

function Core.ClampSize(v)
    v = tonumber(v)
    if not v then return Core.DEFAULT_SIZE end
    v = math.floor(v + 0.5)
    return math.max(Core.MIN_SIZE, math.min(Core.MAX_SIZE, v))
end

function Core.BuildFontList(names, fetch)
    local list = { { name = Core.DEFAULT_FONT_NAME } }
    if names and fetch and #names > 0 then
        local sorted = {}
        for _, n in ipairs(names) do sorted[#sorted + 1] = n end
        table.sort(sorted, function(a, b) return a:lower() < b:lower() end)
        for _, n in ipairs(sorted) do
            local path = fetch(n)
            if type(path) == "string" then list[#list + 1] = { name = n, path = path } end
        end
    else
        for _, f in ipairs(Core.BUILTIN_FONTS) do list[#list + 1] = { name = f.name, path = f.path } end
    end
    return list
end

function Core.FontName(list, path)
    if not path then return Core.DEFAULT_FONT_NAME end
    for _, f in ipairs(list) do
        if f.path == path then return f.name end
    end
    return path
end

Core.DEFAULT_CORNER = "BOTTOMRIGHT"
Core.CORNERS = {
    { point = "TOPLEFT", name = L["Top left"], x = 2, y = -2 },
    { point = "TOPRIGHT", name = L["Top right"], x = -2, y = -2 },
    { point = "BOTTOMLEFT", name = L["Bottom left"], x = 2, y = 2 },
    { point = "BOTTOMRIGHT", name = L["Bottom right"], x = -2, y = 2 },
}

local function FindCorner(point)
    for _, c in ipairs(Core.CORNERS) do
        if c.point == point then return c end
    end
end

function Core.ValidCorner(point)
    return FindCorner(point) and point or Core.DEFAULT_CORNER
end

function Core.CornerOffset(point)
    local c = FindCorner(Core.ValidCorner(point))
    return c.x, c.y
end

function Core.CornerName(point)
    return FindCorner(Core.ValidCorner(point)).name
end
