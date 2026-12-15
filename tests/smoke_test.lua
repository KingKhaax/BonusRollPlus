local scripts = {}
local function proxy()
    local t = {}
    return setmetatable(t, { __index = function(_, k)
        if k == "SetScript" or k == "HookScript" then
            return function(self, name, fn) scripts[self] = scripts[self] or {}; scripts[self][name] = fn end
        end
        if k == "GetThumbTexture" then return function() return proxy() end end
        if type(k) == "string" and k:find("^%l") then return nil end
        if type(k) == "string" and k:find("^Get") then return function() return 100 end end
        return function() return proxy() end
    end })
end
local timers = {}
_G.hooksecurefunc = function() end
_G.time = os.time
_G.date = os.date
_G.wipe = function(t) for k in pairs(t) do t[k] = nil end end
_G.CreateFrame = function() return proxy() end
_G.UIParent = proxy()
_G.GameTooltip = proxy()
_G.GroupLootContainer = proxy()
_G.CreateColor = function(...) return { ... } end
_G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
_G.C_Item = { GetItemInfo = function() return "Crown", "link", 4, 66, 0, "Armor", "Plate", 1, "INVTYPE_HEAD", 134000 end, GetDetailedItemLevelInfo = function() return 66 end, GetItemQualityColor = function() return 0.6, 0.2, 0.9 end }
_G.C_Texture = { GetAtlasInfo = function() return nil end }
_G.INVTYPE_HEAD = "Head"
_G.UnitName = function() return "Rafael" end
_G.UnitExists = function() return false end
_G.GetNumGroupMembers = function() return 3 end
_G.GetTime = function() return 0 end
_G.GetInventoryItemLink = function(_, slot) if slot <= 5 then return "|cffa335ee|Hitem:" .. (1000 + slot) .. "::::::::|h[Crown]|h|r" end end
_G.GetLootRollItemInfo = function() return 134000, "Elder Headpiece", 1, 3, true, true, true, false, nil, nil, 3 end
_G.GetLootRollItemLink = function() return "|cff0070dd|Hitem:2000::::::::|h[Elder Headpiece]|h|r" end
_G.GetLootRollTimeLeft = function() return 30000 end
_G.RollOnLoot = function(id, r) _G.__rolled = { id, r } end
_G.IsShiftKeyDown = function() return false end
_G.STANDARD_TEXT_FONT = "x"
_G.SlashCmdList = {}
_G.LOOT_ROLL_ROLLED_NEED = "Need Roll - %d for %s by %s"
_G.LOOT_ROLL_NEED = "%s has selected Need for: %s"
_G.LOOT_ROLL_WON = "%s won: %s"
_G.print = print
_G.ITEM_LEVEL = "Item Level %d"
_G.GetLocale = function() return "esES" end

local ns = {}
assert(loadfile("BonusRollPlus/Locales.lua"))("BonusRollPlus", ns)
assert(loadfile("BonusRollPlus/LocalesSettings.lua"))("BonusRollPlus", ns)
assert(loadfile("BonusRollPlus/Themes.lua"))("BonusRollPlus", ns)
assert(loadfile("BonusRollPlus/Core.lua"))("BonusRollPlus", ns)
_G.tinsert = table.insert
_G.UISpecialFrames = {}
for _, f in ipairs({ "LocalesText", "LocalesExtra", "LocalesV07", "LocalesNotes07", "LocalesV08", "LocalesV09", "LocalesNotes09", "Facts", "FactsDEFR", "FactsITPT", "FactsRUKO", "FactsZH", "Profiles" }) do assert(loadfile("BonusRollPlus/" .. f .. ".lua"))("BonusRollPlus", ns) end
assert(loadfile("BonusRollPlus/Settings.lua"))("BonusRollPlus", ns)

local handler
local handlers = {}
for obj, s in pairs(scripts) do if s.OnEvent then handlers[#handlers + 1] = s.OnEvent end end
handler = function(...) for _, h in ipairs(handlers) do h(...) end end
assert(handler, "no OnEvent handler registered")
handler({ UnregisterEvent = function() end, RegisterEvent = function() end }, "ADDON_LOADED", "BonusRollPlus")
local self = { UnregisterEvent = function() end, RegisterEvent = function() end }
handler(self, "PLAYER_LOGIN")
_G.GetAddOnMetadata = function() return "0.3.0" end
_G.IsInGroup = function() return true end
_G.IsInRaid = function() return false end
_G.IsInGuild = function() return true end
local sent = {}
_G.C_ChatInfo = { RegisterAddonMessagePrefix = function() end, SendAddonMessage = function(prefix, msg, channel) sent[#sent + 1] = prefix .. "|" .. msg .. "|" .. channel end }
handler(self, "PLAYER_ENTERING_WORLD")
handler(self, "GROUP_ROSTER_UPDATE")
handler(self, "CHAT_MSG_ADDON", "BRPLUS", "V:9.9.9", "PARTY", "Otro-Realm")
handler(self, "CHAT_MSG_ADDON", "BRPLUS", "V:evil", "PARTY", "Otro-Realm")
handler(self, "CHAT_MSG_ADDON", "OTHER", "V:9.9.9", "PARTY", "Otro-Realm")
handler(self, "START_LOOT_ROLL", 7, 45000)
local link = "|cff0070dd|Hitem:2000::::::::|h[Elder Headpiece]|h|r"
handler(self, "CHAT_MSG_LOOT", "Brannlor has selected Need for: " .. link)
handler(self, "CHAT_MSG_LOOT", "Need Roll - 91 for " .. link .. " by Brannlor")
for n = 1, 8 do handler(self, "CHAT_MSG_LOOT", "Player" .. n .. " has selected Need for: " .. link) end
local wheeled = 0
for obj, sc in pairs(scripts) do
    if sc.OnMouseWheel and obj.total and obj.total > 5 then
        sc.OnMouseWheel(obj, -1); sc.OnMouseWheel(obj, -1); sc.OnMouseWheel(obj, -1)
        assert(obj.offset == 3, "wheel down scrolls the list, got " .. tostring(obj.offset))
        for _ = 1, 40 do sc.OnMouseWheel(obj, -1) end
        assert(obj.offset == obj.total - 5, "the list stops at the last row")
        for _ = 1, 60 do sc.OnMouseWheel(obj, 1) end
        assert(obj.offset == 0, "the list stops at the first row")
        wheeled = wheeled + 1
    end
end
assert(wheeled >= 1, "the rolls list scrolls with the mouse wheel when it has more than 5 players")
_G.Enum = { EncounterLootDropRollState = { NeedMainSpec = 0, NeedOffSpec = 1, Transmog = 2, Greed = 3, NoRoll = 4, Pass = 5 } }
local dropInfo = { itemHyperlink = link, rollInfos = {
    { playerName = "Zed-Realm", state = 3, roll = 44, isWinner = false },
    { playerName = "Lyra", state = 0, roll = 71, isWinner = true },
    { playerName = "Tuk", state = 5, isWinner = false },
} }
_G.C_LootHistory = {
    GetSortedInfoForDrop = function() return dropInfo end,
    GetAllEncounterInfos = function() return { { encounterID = 1 } } end,
    GetSortedDropsForEncounter = function() return { dropInfo } end,
}
handler(self, "LOOT_HISTORY_UPDATE_DROP", 1, 1)

local clicked = 0
local snapshot = {}
for obj, s in pairs(scripts) do
    if s.OnClick then snapshot[#snapshot + 1] = { obj, s.OnClick } end
end
for _, entry in ipairs(snapshot) do
    entry[2](entry[1])
    clicked = clicked + 1
end
assert(clicked >= 1, "no button click handler found")
assert(_G.__rolled and _G.__rolled[1] == 7, "RollOnLoot was not called for the real roll")
handler(self, "CHAT_MSG_LOOT", "Brannlor won: " .. link)
handler(self, "CANCEL_LOOT_ROLL", 7)
for _, fn in ipairs(timers) do fn() end
SlashCmdList.BONUSROLLPLUS("test")
for _, fn in ipairs(timers) do fn() end
assert(#ns.Themes == 20, "expected 20 themes")
SlashCmdList.BONUSROLLPLUS("scale 0.8")
SlashCmdList.BONUSROLLPLUS("rolls")
SlashCmdList.BONUSROLLPLUS("reset")
SlashCmdList.BONUSROLLPLUS("version")
SlashCmdList.BONUSROLLPLUS("")
assert(#sent >= 2, "version announce was not sent")
print("smoke test passed, rolled:", _G.__rolled and (_G.__rolled[1] .. "/" .. _G.__rolled[2]) or "none")

assert(#ns.ThemeList == 20, "expected 20 designs, got " .. #ns.ThemeList)
for _, T in ipairs(ns.ThemeList) do
    ns.ApplyTheme(T.id)
    ns.RunTest()
    ns.EndTest()
    ns.BuildPreview(T, proxy())
end
ns.OpenSettings()
SlashCmdList.BONUSROLLPLUS("open")
print("themes and settings ok")
ns.ToggleWish(link)
assert(ns.IsWished(2000), "an item added to the wishlist is wished")
ns.ToggleWish(link)
assert(not ns.IsWished(2000), "toggling again removes it")
SlashCmdList.BONUSROLLPLUS("wish")
SlashCmdList.BONUSROLLPLUS("wish " .. link)
assert(ns.IsWished(2000), "/br wish [item] adds it")
do
    local hdb = ns.GetDB()
    hdb.history = {
        { t = 1000, link = link, q = 3, winner = "Zed", boss = "Ragnaros", ilvl = 50 },
        { t = 2000, link = link, q = 3, winner = "Lyra", boss = "Ragnaros", ilvl = 50 },
        { t = 3000, link = link, q = 3, winner = "Tuk", ilvl = 50 },
    }
    local all = ns.GetHistoryEntries(10)
    local headers = 0
    for _, e in ipairs(all) do if e.header then headers = headers + 1 end end
    assert(#all == 5 and headers == 2, "history groups by boss: " .. #all .. " lines, " .. headers .. " headers")
    local found = ns.GetHistoryEntries(10, 0, false, "lyra")
    assert(#found == 2 and found[1].header, "history search keeps the matching drop under its boss")
    assert(#ns.GetHistoryEntries(10, 0, false, "nobody") == 0, "history search with no match is empty")
    hdb.history = {}
end

for loc, list in pairs(ns.FactsL) do assert(#list == #ns.Facts, "facts count " .. loc) end
for loc, names in pairs(ns.ThemeNames) do assert(#names == #ns.ThemeList, "theme names " .. loc) end
for ver, byLoc in pairs(ns.ChangelogL) do
    for loc, items in pairs(byLoc) do assert(#items >= 1, "changelog " .. ver .. loc) end
end
for loc in pairs(ns.Strings) do
    if loc ~= "esMX" and loc ~= "esES" and loc ~= "enUS" then
        assert(ns.FactsL[loc] and ns.ThemeNames[loc] and ns.ChangelogL["0.5.0"][loc], "missing translation: " .. loc)
    end
    for _, key in ipairs({ "SAMPLE_ITEM", "OPEN_SETTINGS", "SET_TITLE", "FACT_PREFIX", "END_TEST", "HIDE_TEST_BTN", "PASS", "SHOW_UPGRADE", "COMPACT_ROWS", "HISTORY_BTN", "HISTORY_TITLE", "TAB_PROFILES", "PROFILE_NEW", "PROFILE_SAVED", "IMPORT_BAD", "CLOSE", "CANT_USE", "SHOW_VALUE", "SOUND_ALERT", "FLASH_ALERT", "PROFILE_THISSPEC", "TAB_HISTORY", "STATS_WON", "HISTORY_CLEAR_BTN", "CLOSE_DELAY", "NO_SELL" }) do
        if key ~= "PASS" then assert(ns.Strings[loc][key], loc .. " lacks " .. key) end
    end
end
print("translations complete")

local function placeholders(str)
    local out = {}
    for p in str:gmatch("%%[sd]") do out[#out + 1] = p end
    return table.concat(out)
end
for loc, strings in pairs(ns.Strings) do
    for _, key in ipairs({ "PROFILE_NAME", "PROFILE_SAVED", "PROFILE_LOADED", "PROFILE_DELETED" }) do
        assert(placeholders(strings[key]) == placeholders(ns.Strings.enUS[key]), "placeholder mismatch " .. loc .. " " .. key)
    end
end

local P = ns.Profiles
local exported = P.Export()
assert(exported:sub(1, 5) == "BRP1;", "export prefix")
local parsed = P.Parse(exported)
assert(parsed and parsed.theme and parsed.scale and parsed.maxVisible, "round trip")
assert(P.Parse("hello") == nil and P.Parse("BRP1;junk") == nil, "invalid text rejected")
assert(P.Parse("BRP1;scale=99;maxVisible=77;theme=nope;").scale == 1.5, "scale clamped")
assert(P.Parse("BRP1;maxVisible=77;theme=nope;").maxVisible == 5, "windows clamped")
assert(P.Parse("BRP1;theme=nope;scale=1;").theme == "glass", "unknown theme replaced")
local name = P.Save(P.NewName())
assert(#P.Names() >= 1 and P.Load(name), "save and load")
P.UseOnThisCharacter(name)
assert(P.AssignedHere() == name, "assigned")
P.Delete(name)
assert(P.AssignedHere() == nil, "delete clears assignment")
assert(P.Import(exported), "import")

for i = 1, 6 do handler(self, "START_LOOT_ROLL", 20 + i, 45000) end
ns.SetCompact(false)
ns.SetCompact(true)
ns.PrintHistory(5)
ns.ClearHistory()
print("extras ok")

local rolledN, wonN = ns.GetStats()
assert(type(rolledN) == "number" and type(wonN) == "number", "stats")
assert(type(ns.GetHistoryLines(5)) == "table", "history lines")
ns.Profiles.UseOnThisSpec("x")
ns.Profiles.AssignedForSpec()
for loc, strings in pairs(ns.Strings) do
    for _, key in ipairs({ "STATS_ROLLED", "STATS_WON", "STATS_KINDS", "STATS_WEEK" }) do
        assert(placeholders(strings[key]) == placeholders(ns.Strings.enUS[key]), "placeholder mismatch " .. loc .. " " .. key)
    end
end
print("0.6.0 extras ok")

for loc, items in pairs(ns.ChangelogL["0.6.0"]) do assert(#items == 7, "0.6.0 notes " .. loc) end
print("0.6.0 notes ok")

for loc, items in pairs(ns.ChangelogL["0.7.0"]) do assert(#items == 6, "0.7.0 notes " .. loc) end
local new07 = { "SEC_WINDOWS", "SEC_AUTO", "STACK_DIR_FMT", "DIR_LEFT", "STACK_GAP", "FONT_SCALE", "ULTRA_COMPACT", "COUNTDOWN", "AUTO_NOTE", "AUTO_PASS", "AUTO_PASS_MIN", "AUTO_GREED", "AUTO_GREED_GOLD", "AUTO_PASS_MSG", "AUTO_GREED_MSG", "PROFILE_RAID", "PROFILE_DUNGEON", "PROFILE_WORLD", "STATS_SESSION", "HISTORY_EXPORT_BTN", "HISTORY_FILTER", "FILTER_ALL", "FILTER_GREEN", "FILTER_BLUE", "FILTER_EPIC" }
for loc, strings in pairs(ns.Strings) do
    for _, key in ipairs(new07) do assert(strings[key], loc .. " lacks " .. key) end
    for _, key in ipairs({ "STACK_DIR_FMT", "AUTO_PASS_MSG", "AUTO_GREED_MSG", "STATS_SESSION", "HISTORY_FILTER" }) do
        assert(placeholders(strings[key]) == placeholders(ns.Strings.enUS[key]), "placeholder mismatch " .. loc .. " " .. key)
    end
end
print("0.7.0 ok")

for loc, items in pairs(ns.ChangelogL["0.8.0"]) do assert(#items == 2, "0.8.0 notes " .. loc) end
for loc, strings in pairs(ns.Strings) do
    for _, key in ipairs({ "USE_BLIZZARD", "AUTO_RECIPE", "AUTO_RECIPE_MSG", "AUTO_NOTE" }) do assert(strings[key], loc .. " lacks " .. key) end
    assert(placeholders(strings.AUTO_RECIPE_MSG) == placeholders(ns.Strings.enUS.AUTO_RECIPE_MSG), "placeholder mismatch " .. loc .. " AUTO_RECIPE_MSG")
end

local db08 = ns.GetDB()
for _, fn in ipairs(timers) do fn() end
for i = #timers, 1, -1 do timers[i] = nil end
local rolls08 = {}
_G.RollOnLoot = function(id, r) rolls08[#rolls08 + 1] = id .. "/" .. r end
local function startRoll(id)
    rolls08 = {}
    handler(self, "START_LOOT_ROLL", id, 45000)
    for _, fn in ipairs(timers) do fn() end
end
local tipLines = {}
local tip = {
    SetOwner = function() end,
    ClearLines = function() end,
    NumLines = function() return #tipLines end,
    SetLootRollItem = function() end,
    SetHyperlink = function() end,
}
for i = 1, 6 do _G["BonusRollPlusScanTextLeft" .. i] = { GetText = function() return tipLines[i] end } end
local realCreate = _G.CreateFrame
_G.CreateFrame = function(kind) if kind == "GameTooltip" then return tip end return realCreate() end
_G.GetProfessions = function() return 1, 2 end
_G.GetProfessionInfo = function(i) return i == 1 and "Alchemy" or "Mining" end
_G.ITEM_SPELL_KNOWN = "Already known"
local realInfo = _G.C_Item.GetItemInfo
local function recipe(sub) _G.C_Item.GetItemInfo = function() return "Recipe: Elixir", "link", 1, 1, 0, "Recipe", sub, 1, "", 1, 0, 9, 6, 1 end end

db08.autoRecipe = true
recipe("Alchemy")
tipLines = { "Recipe: Elixir", "Requires Alchemy (50)" }
startRoll(21)
assert(#rolls08 == 1 and rolls08[1] == "21/1", "unlearned recipe of my profession should roll Need once, got " .. table.concat(rolls08, ","))

tipLines = { "Recipe: Elixir", "Already known" }
startRoll(22)
assert(#rolls08 == 0, "learned recipe must not roll")

recipe("Tailoring")
tipLines = { "Recipe: Pattern", "Requires Tailoring (50)" }
startRoll(23)
assert(#rolls08 == 0, "recipe of another profession must not roll")

recipe("Alchemy")
db08.autoRecipe = false
tipLines = { "Recipe: Elixir", "Requires Alchemy (50)" }
startRoll(24)
assert(#rolls08 == 0, "rule off must not roll")
_G.C_Item.GetItemInfo = realInfo
_G.CreateFrame = realCreate

_G.GroupLootFrame1 = { rollID = 25, IsShown = function() return true end }
ns.SetValue("useBlizzard", true)
startRoll(25)
ns.SetValue("useBlizzard", false)
startRoll(26)
for loc, items in pairs(ns.ChangelogL["0.9.0"]) do assert(#items == 3, "0.9.0 notes " .. loc) end
for loc, items in pairs(ns.ChangelogL["0.9.1"]) do assert(#items == 3, "0.9.1 notes " .. loc) end
for loc, items in pairs(ns.ChangelogL["0.9.2"]) do assert(#items == 3, "0.9.2 notes " .. loc) end
for loc, items in pairs(ns.ChangelogL["0.10.0"]) do assert(#items == 3, "0.10.0 notes " .. loc) end
for loc, items in pairs(ns.ChangelogL["0.11.0"]) do assert(#items == 3, "0.11.0 notes " .. loc) end
for loc, items in pairs(ns.ChangelogL["0.11.1"]) do assert(#items == 3, "0.11.1 notes " .. loc) end
print("0.11.1 ok")
ns.RememberName("Anta", "Anta-Karana")
assert(ns.DisplayName("Anta") == "Anta Karana", "full name by default")
BonusRollPlusDB.nameMode = "first"
assert(ns.DisplayName("Anta") == "Anta" and ns.DisplayName("Chahú Eldin") == "Chahú", "first name only")
BonusRollPlusDB.nameMode = "full"
ns.RefreshNames()
local realUnitName = UnitName
UnitName = function() return "Señora Connerty" end
assert(ns.DisplayName("Señora") == "Señora Connerty", "full name given as one value")
UnitName = function() return "Torvik", "Mataorko" end
assert(ns.DisplayName("Torvik") == "Torvik Mataorko", "name and surname given as two values")
UnitName = realUnitName
for loc, items in pairs(ns.ChangelogL["0.12.0"]) do assert(#items == 3, "0.12.0 notes " .. loc) end
print("names ok")
print("0.12.0 ok")
do
    local before = #timers
    ns.CloseWhenLeft({ token = 1, IsShown = function() return true end, IsMouseOver = function() return true end }, 1)
    assert(#timers == before + 1, "a hovered window waits instead of closing")
    print("hover ok")
end
