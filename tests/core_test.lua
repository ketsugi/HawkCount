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

local ns = {}
assert(loadfile("Locales/enUS.lua"))("HawkCount", ns)
assert(loadfile("Core.lua"))("HawkCount", ns)
local Core = ns.Core

local function reader(slots)
    return function(slot)
        local s = slots[slot]
        if s == nil then return false end
        if s == "secret" then return nil end
        return true, s.name, s.start, s.dur, s.icon
    end
end

local function isHawk(name, icon) return name == "Hawk" or icon == 1234 end

test("shouldStartEmpty", function()
    local t = Core.New()
    eq(Core.Count(t, 0), 0)
end)

test("shouldCountOneHawkAfterACast", function()
    local t = Core.New()
    Core.Cast(t, 100)
    eq(Core.Count(t, 100), 1)
end)

test("shouldCapAtTwoHawks", function()
    local t = Core.New()
    Core.Cast(t, 100)
    Core.Cast(t, 106)
    eq(Core.Count(t, 106), 2)
    Core.Cast(t, 112)
    eq(Core.Count(t, 112), 2)
end)

test("shouldReplaceTheOldestHawkWhenFull", function()
    local t = Core.New()
    Core.Cast(t, 100)
    Core.Cast(t, 106)
    Core.Cast(t, 112)
    eq(Core.Count(t, 119), 2, "the casts at 106 and 112 are still up")
    eq(Core.Count(t, 124), 1, "106 expired at 124, 112 lives until 130")
    eq(Core.Count(t, 130), 0)
end)

test("shouldExpireAHawkAfterTheDuration", function()
    local t = Core.New()
    Core.Cast(t, 100)
    eq(Core.Count(t, 117.9), 1)
    eq(Core.Count(t, 118), 0)
end)

test("shouldDropOnlyTheExpiredHawk", function()
    local t = Core.New()
    Core.Cast(t, 100)
    Core.Cast(t, 110)
    eq(Core.Count(t, 119), 1)
end)

test("shouldHonourACustomDuration", function()
    local t = Core.New()
    Core.Cast(t, 100, 30)
    eq(Core.Count(t, 125), 1)
    eq(Core.Count(t, 130), 0)
end)

test("shouldRecordTheLastCastTime", function()
    local t = Core.New()
    Core.Cast(t, 100)
    eq(t.lastCast, 100)
end)

test("shouldMatchEveryHawkRankId", function()
    for _, id in ipairs({ 1293241, 1293525, 1293526, 1293527 }) do
        eq(Core.IsHawkSpell(id), true, "rank " .. id)
    end
    eq(Core.IsHawkSpell(3044), false, "Arcane Shot")
    eq(Core.IsHawkSpell(nil), false)
end)

test("shouldMatchHawkNamesInSeveralLanguages", function()
    eq(Core.IsHawkName("Hawk"), true)
    eq(Core.IsHawkName("Falke"), true)
    eq(Core.IsHawkName("Faucon"), true)
    eq(Core.IsHawkName("Searing Totem"), false)
    eq(Core.IsHawkName(""), false)
    eq(Core.IsHawkName(nil), false)
end)

test("shouldScanHawkTotemsIntoExpiryTimes", function()
    local scan = Core.Scan(reader({
        [1] = { name = "Hawk", start = 90, dur = 18, icon = 1 },
        [2] = { name = "Hawk", start = 95, dur = 18, icon = 1 },
    }), isHawk, 100, 4)
    eq(#scan, 2)
    eq(scan[1], 108)
    eq(scan[2], 113)
end)

test("shouldIgnoreNonHawkTotems", function()
    local scan = Core.Scan(reader({
        [1] = { name = "Searing Totem", start = 90, dur = 60, icon = 9 },
        [2] = { name = "Hawk", start = 95, dur = 18, icon = 1 },
    }), isHawk, 100, 4)
    eq(#scan, 1)
end)

test("shouldMatchAHawkByIconWhenTheNameDiffers", function()
    local scan = Core.Scan(reader({ [3] = { name = "Habicht", start = 99, dur = 18, icon = 1234 } }), isHawk, 100, 4)
    eq(#scan, 1)
end)

test("shouldReturnNilWhenAnySlotIsUnreadable", function()
    local scan = Core.Scan(reader({ [1] = { name = "Hawk", start = 95, dur = 18, icon = 1 }, [2] = "secret" }), isHawk, 100, 4)
    eq(scan, nil)
end)

test("shouldDefaultTheExpiryWhenTheTotemHasNoTimes", function()
    local scan = Core.Scan(reader({ [1] = { name = "Hawk", icon = 1 } }), isHawk, 100, 4)
    eq(scan[1], 118)
end)

test("shouldReturnAnEmptyListWhenNoTotemsAreUp", function()
    local scan = Core.Scan(reader({}), isHawk, 100, 4)
    eq(#scan, 0)
end)

test("shouldKeepTheNewestHawksWhenSyncedWithTooMany", function()
    local t = Core.New()
    Core.Sync(t, { 105, 110, 115 }, 100)
    eq(Core.Count(t, 100), 2)
    eq(Core.Count(t, 112), 1, "the kept pair is 110 and 115, so only 115 is left at 112")
end)

test("shouldDropExpiredEntriesWhenSynced", function()
    local t = Core.New()
    Core.Sync(t, { 90, 110 }, 100)
    eq(Core.Count(t, 100), 1)
end)

test("shouldRebuildStateFromTotemsAfterAReload", function()
    local t = Core.New()
    Core.Reconcile(t, { 105 }, 100)
    eq(Core.Count(t, 100), 1)
    eq(Core.Count(t, 105), 0)
end)

test("shouldIgnoreAnUnreadableScan", function()
    local t = Core.New()
    Core.Cast(t, 100)
    Core.Reconcile(t, nil, 110)
    eq(Core.Count(t, 110), 1)
end)

test("shouldTrustAShorterScanOnceTheGracePeriodPasses", function()
    local t = Core.New()
    Core.Cast(t, 100)
    Core.Cast(t, 101)
    Core.Reconcile(t, { 118 }, 103)
    eq(Core.Count(t, 103), 1, "a hawk died: the totem scan shows one")
end)

test("shouldKeepCastTimersWhenTheScanLagsRightAfterACast", function()
    local t = Core.New()
    Core.Cast(t, 100)
    Core.Cast(t, 101)
    Core.Reconcile(t, { 118 }, 101.2)
    eq(Core.Count(t, 101.2), 2, "the new hawk has not reached its totem slot yet")
end)

test("shouldAcceptALongerScanEvenInsideTheGracePeriod", function()
    local t = Core.New()
    Core.Cast(t, 100)
    Core.Reconcile(t, { 105, 118 }, 100.5)
    eq(Core.Count(t, 100.5), 2)
end)

test("shouldNotZeroTheCountFromAnEmptyScanBeforeHawksWereSeenInTotems", function()
    local t = Core.New()
    Core.Cast(t, 100)
    Core.Reconcile(t, {}, 110)
    eq(Core.Count(t, 110), 1, "hawks may not use totem slots at all")
end)

test("shouldTrustAnEmptyScanAfterHawksWereSeenInTotems", function()
    local t = Core.New()
    Core.Cast(t, 100)
    Core.Reconcile(t, { 118 }, 105)
    Core.Reconcile(t, {}, 110)
    eq(Core.Count(t, 110), 0)
end)

test("shouldClearEverythingOnDeath", function()
    local t = Core.New()
    Core.Cast(t, 100)
    Core.Cast(t, 101)
    Core.Clear(t)
    eq(Core.Count(t, 102), 0)
end)


test("shouldClampSizeToTheAllowedRange", function()
    eq(Core.ClampSize(2), 8)
    eq(Core.ClampSize(99), 40)
    eq(Core.ClampSize(20), 20)
end)

test("shouldRoundSizeToAWholeNumber", function()
    eq(Core.ClampSize(17.6), 18)
end)

test("shouldDefaultTheSizeWhenItIsNotANumber", function()
    eq(Core.ClampSize(nil), 14)
    eq(Core.ClampSize("big"), 14)
end)

test("shouldListGameDefaultFirstThenMediaFontsSorted", function()
    local paths = { ["Zed"] = "Z.ttf", ["alpha"] = "A.ttf", ["Mid"] = "M.ttf" }
    local list = Core.BuildFontList({ "Zed", "alpha", "Mid" }, function(n) return paths[n] end)
    eq(list[1].name, "Game default")
    eq(list[1].path, nil)
    eq(list[2].name, "alpha")
    eq(list[3].name, "Mid")
    eq(list[4].name, "Zed")
    eq(list[4].path, "Z.ttf")
end)

test("shouldSkipMediaFontsWithoutAPath", function()
    local list = Core.BuildFontList({ "Good", "Broken" }, function(n) return n == "Good" and "G.ttf" or nil end)
    eq(#list, 2)
end)

test("shouldFallBackToBuiltInFontsWithoutSharedMedia", function()
    local list = Core.BuildFontList(nil, nil)
    eq(list[1].name, "Game default")
    eq(#list, 1 + #Core.BUILTIN_FONTS)
    eq(list[2].name, Core.BUILTIN_FONTS[1].name)
end)




test("shouldNameTheSelectedFontByItsPath", function()
    local list = Core.BuildFontList({ "Alpha" }, function() return "A.ttf" end)
    eq(Core.FontName(list, "A.ttf"), "Alpha")
    eq(Core.FontName(list, nil), "Game default")
    eq(Core.FontName(list, "Gone.ttf"), "Gone.ttf")
end)

test("shouldDefaultTheCornerToBottomRight", function()
    eq(Core.ValidCorner(nil), "BOTTOMRIGHT")
    eq(Core.ValidCorner("MIDDLE"), "BOTTOMRIGHT")
    eq(Core.ValidCorner(42), "BOTTOMRIGHT")
end)

test("shouldAcceptEveryRealCorner", function()
    for _, c in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
        eq(Core.ValidCorner(c), c)
    end
end)

test("shouldInsetEachCornerTowardsTheButtonCentre", function()
    local x, y = Core.CornerOffset("TOPLEFT")
    eq(x, 2); eq(y, -2)
    x, y = Core.CornerOffset("TOPRIGHT")
    eq(x, -2); eq(y, -2)
    x, y = Core.CornerOffset("BOTTOMLEFT")
    eq(x, 2); eq(y, 2)
    x, y = Core.CornerOffset("BOTTOMRIGHT")
    eq(x, -2); eq(y, 2)
end)

test("shouldListFourCornersWithReadableNames", function()
    eq(#Core.CORNERS, 4)
    eq(Core.CORNERS[1].name, "Top left")
    eq(Core.CORNERS[4].point, "BOTTOMRIGHT")
end)

test("shouldNameACornerByItsPoint", function()
    eq(Core.CornerName("TOPRIGHT"), "Top right")
    eq(Core.CornerName("junk"), "Bottom right")
end)

test("shouldNotBeExpiringWithoutHawks", function()
    eq(Core.Expiring(Core.New(), 100), false)
end)

test("shouldBeExpiringOnlyInTheLastThreeSeconds", function()
    local t = Core.New()
    Core.Cast(t, 100)
    eq(Core.Expiring(t, 114.9), false)
    eq(Core.Expiring(t, 115), true)
    eq(Core.Expiring(t, 117.9), true)
    eq(Core.Expiring(t, 118), false)
end)

test("shouldBeExpiringWhenTheSoonestOfTwoHawksIs", function()
    local t = Core.New()
    Core.Cast(t, 100)
    Core.Cast(t, 110)
    eq(Core.Expiring(t, 116), true)
end)

print(("%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
