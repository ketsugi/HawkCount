local _, ns = ...

-- Keys are the English text, so a string missing from a translation still shows in English
local L = setmetatable({}, { __index = function(_, key) return key end })
ns.L = L

L["Font"] = "Font"
L["Size"] = "Size"
L["Corner"] = "Corner"
L["Flash when expiring"] = "Flash when expiring"
L["HawkCount: the options panel isn't available on this client."] = "HawkCount: the options panel isn't available on this client."
L["Game default"] = "Game default"
L["Top left"] = "Top left"
L["Top right"] = "Top right"
L["Bottom left"] = "Bottom left"
L["Bottom right"] = "Bottom right"
L["HawkCount error:"] = "HawkCount error:"
L["HawkCount: shows active Summon Hawks on your Summon Hawk buttons. /hawkcount config for font, size, corner and flashing, /hawkcount debug for diagnostics."] = "HawkCount: shows active Summon Hawks on your Summon Hawk buttons. /hawkcount config for font, size, corner and flashing, /hawkcount debug for diagnostics."
