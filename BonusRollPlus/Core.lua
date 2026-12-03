local ADDON, ns = ...

local DEFAULTS = { scale = 1, showRolls = true, locked = false, v = 3, theme = "glass", maxVisible = 3, alpha = 1, showUpgrade = true, compact = true, showValue = true, sound = false, flash = true, closeDelay = 2, countdown = true, stackDir = "up", stackGap = 12, fontScale = 1, ultra = false, autoPass = false, autoPassMin = 10, autoGreed = false, autoGreedGold = 5, useBlizzard = false, autoRecipe = false, hideWon = false, tipIlvl = true, tipDelta = true, tipValue = true, chatIlvl = true, warnUse = true, warnTrade = true, winNotice = true, winSound = "epic", logChoices = true, wishNotice = true, wishSound = "legendary", nameMode = "full" }
local db

local F_FRIZ = "Fonts\\FRIZQT__.TTF"
local F_MORPH = "Fonts\\MORPHEUS.TTF"
local F_ARIAL = "Fonts\\ARIALN.TTF"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local GLOW = "Interface\\Buttons\\UI-ActionButton-Border"
local LEADER = "Interface\\GroupFrame\\UI-Group-LeaderIcon"
local SPARK = "Interface\\CastingBar\\UI-CastingBar-Spark"

local L = ns.L
local LOCALE_FONT = { ruRU = true, koKR = true, zhCN = true, zhTW = true }

local KINDS = {
    { key = "need", roll = 1, label = NEED or "Need", atlas = "lootroll-toast-icon-need-up", file = "Interface\\Buttons\\UI-GroupLoot-Dice-Up", wax = { 0.78, 0.17, 0.13 } },
    { key = "greed", roll = 2, label = GREED or "Greed", atlas = "lootroll-toast-icon-greed-up", file = "Interface\\Buttons\\UI-GroupLoot-Coin-Up", wax = { 0.82, 0.62, 0.17 } },
    { key = "de", roll = 3, label = ROLL_DISENCHANT or "Disenchant", atlas = "lootroll-toast-icon-disenchant-up", file = "Interface\\Buttons\\UI-GroupLoot-DE-Up", wax = { 0.5, 0.3, 0.7 } },
    { key = "pass", roll = 0, label = ns.Strings[ns.locale].PASS or PASS or "Pass", atlas = "lootroll-toast-icon-pass-up", file = "Interface\\Buttons\\UI-GroupLoot-Pass-Up", wax = { 0.33, 0.29, 0.26 } },
}
local KIND = {}
for _, k in ipairs(KINDS) do KIND[k.key] = k end
KIND.wait = { key = "wait", atlas = KIND.need.atlas, file = KIND.need.file }

local RANK = { need = 1, de = 2, greed = 3, pass = 4, wait = 5 }

local SPECS = {
    { "LOOT_ROLL_ROLLED_NEED", "rolled", "need", { "value", "link", "player" } },
    { "LOOT_ROLL_ROLLED_GREED", "rolled", "greed", { "value", "link", "player" } },
    { "LOOT_ROLL_ROLLED_DE", "rolled", "de", { "value", "link", "player" } },
    { "LOOT_ROLL_NEED_SELF", "chose", "need", { "link" }, true },
    { "LOOT_ROLL_GREED_SELF", "chose", "greed", { "link" }, true },
    { "LOOT_ROLL_DISENCHANT_SELF", "chose", "de", { "link" }, true },
    { "LOOT_ROLL_PASSED_SELF", "chose", "pass", { "link" }, true },
    { "LOOT_ROLL_NEED", "chose", "need", { "player", "link" } },
    { "LOOT_ROLL_GREED", "chose", "greed", { "player", "link" } },
    { "LOOT_ROLL_DISENCHANT", "chose", "de", { "player", "link" } },
    { "LOOT_ROLL_PASSED", "chose", "pass", { "player", "link" } },
    { "LOOT_ROLL_YOU_WON", "won", nil, { "link" }, true },
    { "LOOT_ROLL_WON", "won", nil, { "player", "link" } },
    { "LOOT_ROLL_ALL_PASSED", "allpassed", nil, { "link" } },
}

local function Escape(s)
    return (s:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"):gsub("\1", "%%%%"))
end

local function Compile(fmt)
    if type(fmt) ~= "string" then return end
    fmt = fmt:gsub("%%%%", "\1")
    local parts, order, kinds, pos, n = { "^" }, {}, {}, 1, 0
    while pos <= #fmt do
        local s, e, num, kind = fmt:find("%%(%d*)%$?([sd])", pos)
        if not s then
            parts[#parts + 1] = Escape(fmt:sub(pos))
            break
        end
        parts[#parts + 1] = Escape(fmt:sub(pos, s - 1))
        n = n + 1
        order[n] = tonumber(num) or n
        kinds[n] = kind
        parts[#parts + 1] = kind == "d" and "(%d+)" or "(.-)"
        pos = e + 1
    end
    parts[#parts + 1] = "$"
    return table.concat(parts), order, kinds
end

local function Match(entry, text)
    local caps = { text:match(entry.pat) }
    if #caps == 0 then return end
    local out = {}
    for i, v in ipairs(caps) do out[entry.order[i]] = v end
    return out, caps
end

local compiled
local function Compiled()
    if compiled then return compiled end
    compiled = {}
    for _, s in ipairs(SPECS) do
        local fmt = _G[s[1]]
        local pat, order, kinds = Compile(fmt)
        if pat then
            compiled[#compiled + 1] = { pat = pat, order = order, kinds = kinds, type = s[2], kind = s[3], fields = s[4], self = s[5] }
        end
    end
    return compiled
end

local function Parse(text)
    text = text:gsub("^%[[^%]]*%]: ", "")
    for _, entry in ipairs(Compiled()) do
        local _, caps = Match(entry, text)
        if caps then
            local r = { type = entry.type, kind = entry.kind }
            for i, v in ipairs(caps) do
                if entry.kinds[i] == "d" then r.value = tonumber(v)
                elseif v:find("%[.-%]") then r.link = v
                else r.player = v end
            end
            if entry.self then r.player = UnitName("player") end
            return r
        end
    end
end

local function ItemID(link)
    return link and tonumber(link:match("item:(%d+)"))
end

local function LinkName(link)
    return type(link) == "string" and (link:match("|h%[(.-)%]|h") or link:match("%[(.-)%]"))
end

local function ShortName(name)
    if not name then return "?" end
    name = tostring(name)
    name = name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h%[?(.-)%]?|h", "%1")
    name = name:match("^%s*(.-)%s*$")
    return Ambiguate and Ambiguate(name, "short") or name
end

-- Rolls are keyed by the unit's first name; the full name (name and surname) only arrives in the loot chat
-- or as the second value of UnitName on this client.
local fullNames = {}
local function RememberName(member, raw)
    if type(raw) ~= "string" then return end
    raw = raw:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h%[?(.-)%]?|h", "%1"):gsub("%-", " ")
    raw = raw:match("^%s*(.-)%s*$")
    if raw:sub(1, #member + 1) == member .. " " then fullNames[member] = raw end
end

local function UnitFull(name)
    if fullNames[name] then return fullNames[name] end
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    local prefix = IsInRaid and IsInRaid() and "raid" or "party"
    for i = 0, n do
        local first, surname = UnitName(i == 0 and "player" or prefix .. i)
        if first then
            if surname and surname ~= "" and surname ~= (GetRealmName and GetRealmName()) then first = first .. " " .. surname end
            if first:sub(1, #name + 1) == name .. " " then return first end
        end
    end
end

local function DisplayName(name, full)
    name = tostring(name)
    if db and db.nameMode == "first" then return name:match("^(%S+)") or name end
    return full or UnitFull(name) or name
end
ns.DisplayName, ns.RememberName = DisplayName, RememberName

local classCache = {}
local TEST_CLASS = { Brannlor = "WARRIOR", Mirelle = "MAGE", Tuk = "SHAMAN", Zandri = "ROGUE", Lyssa = "PRIEST", Orwen = "DRUID", Ben = "HUNTER" }
local function ClassOf(name)
    name = ShortName(name)
    if classCache[name] then return classCache[name] end
    local units = { "player" }
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    local prefix = IsInRaid and IsInRaid() and "raid" or "party"
    for i = 1, n do units[#units + 1] = prefix .. i end
    for _, u in ipairs(units) do
        if UnitExists(u) and ShortName(UnitName(u)) == name then
            local _, class = UnitClass(u)
            if class then
                classCache[name] = class
                return class
            end
        end
    end
    return TEST_CLASS[name]
end

local function SetClassIcon(tex, class)
    local co = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if co then
        tex:SetTexture("Interface/GLUES/CHARACTERCREATE/UI-CHARACTERCREATE-CLASSES")
        tex:SetTexCoord(co[1], co[2], co[3], co[4])
    else
        tex:SetTexture("Interface/Icons/INV_Misc_QuestionMark")
        tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
end

local function GroupNames()
    local names = {}
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    if n == 0 or n > 6 then return names end
    names[#names + 1] = ShortName(UnitName("player"))
    for i = 1, n - 1 do
        local u = "party" .. i
        if UnitExists(u) then names[#names + 1] = ShortName(UnitName(u)) end
    end
    return names
end

local function MatchGroupName(name)
    local n = GetNumGroupMembers and GetNumGroupMembers() or 0
    local prefix = IsInRaid and IsInRaid() and "raid" or "party"
    local units = { "player" }
    for i = 1, n do units[#units + 1] = prefix .. i end
    for _, u in ipairs(units) do
        if UnitExists(u) then
            local member = ShortName(UnitName(u))
            if name == member or name:sub(1, #member + 1) == member .. " " then return member end
        end
    end
    return name
end

local function QualityColor(q)
    if C_Item and C_Item.GetItemQualityColor and q then
        local r, g, b = C_Item.GetItemQualityColor(q)
        if r then return r, g, b end
    end
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end

local CLASS_ARMOR = {
    PRIEST = 1, MAGE = 1, WARLOCK = 1,
    DRUID = 2, ROGUE = 2, MONK = 2, DEMONHUNTER = 2,
    HUNTER = 3, SHAMAN = 3, EVOKER = 3,
    WARRIOR = 4, PALADIN = 4, DEATHKNIGHT = 4,
}

local function Set(...)
    local t = {}
    for _, v in ipairs({ ... }) do t[v] = true end
    return t
end

-- Weapon subclasses each class can learn to use. The nine Classic classes follow the Classic trainers;
-- the later classes use their own lists. 0 axe, 1 two-handed axe, 2 bow, 3 gun, 4 mace, 5 two-handed mace,
-- 6 polearm, 7 sword, 8 two-handed sword, 9 warglaive, 10 staff, 13 fist weapon, 15 dagger, 16 thrown,
-- 18 crossbow, 19 wand.
local CLASS_WEAPONS = {
    WARRIOR = Set(0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18),
    PALADIN = Set(0, 1, 4, 5, 6, 7, 8),
    HUNTER = Set(0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18),
    ROGUE = Set(2, 3, 4, 7, 13, 15, 16, 18),
    PRIEST = Set(4, 10, 15, 19),
    SHAMAN = Set(0, 1, 4, 5, 10, 13, 15),
    MAGE = Set(7, 10, 15, 19),
    WARLOCK = Set(7, 10, 15, 19),
    DRUID = Set(4, 5, 10, 13, 15),
    DEATHKNIGHT = Set(0, 1, 4, 5, 6, 7, 8),
    MONK = Set(0, 4, 6, 7, 10, 13),
    DEMONHUNTER = Set(0, 7, 9, 13),
    EVOKER = Set(0, 1, 4, 5, 7, 8, 10, 13, 15),
}
local CLASS_SHIELD = Set("WARRIOR", "PALADIN", "SHAMAN")

-- Any equipment that exists for any class: weapons and armor with a real slot. No materials or vendor goods.
local function IsGear(link)
    if not (C_Item and C_Item.GetItemInfoInstant and link) then return false end
    local ok, _, _, _, equipLoc, _, classID = pcall(C_Item.GetItemInfoInstant, link)
    if not ok or (classID ~= 2 and classID ~= 4) then return false end
    return type(equipLoc) == "string" and equipLoc ~= "" and not equipLoc:find("NON_EQUIP")
end

local function LevelTag(ilvl, r, g, b, gap)
    if not ilvl then return "" end
    local function c(v) return math.floor((tonumber(v) or 1) * 255 + 0.5) end
    return string.format("%s|cff%02x%02x%02x(%d)|r", gap or "  ", c(r), c(g), c(b), ilvl)
end

local function ItemMeta(link)
    if not link then return nil, nil end
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local _, _, _, ilvl, _, _, subType, _, equipLoc = get(link)
    if C_Item and C_Item.GetDetailedItemLevelInfo then
        local detailed = C_Item.GetDetailedItemLevelInfo(link)
        if detailed and detailed > 0 then ilvl = detailed end
    end
    local slot = equipLoc and equipLoc ~= "" and _G[equipLoc] or nil
    local piece
    if slot and subType and subType ~= "" and subType ~= slot then
        piece = slot .. " · " .. subType
    else
        piece = slot or subType
    end
    return ilvl, piece
end

local SLOT_OF = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
    INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
    INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16, 17 },
    INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 },
    INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 16 }, INVTYPE_RANGEDRIGHT = { 16 },
}

local function EquippedLevel(slot)
    local link = GetInventoryItemLink and GetInventoryItemLink("player", slot)
    if not link then return nil end
    if C_Item and C_Item.GetDetailedItemLevelInfo then
        local detailed = C_Item.GetDetailedItemLevelInfo(link)
        if detailed and detailed > 0 then return detailed end
    end
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local _, _, _, level = get(link)
    return level
end

local function UpgradeDelta(link, ilvl)
    if not link or not ilvl then return nil end
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local _, _, _, _, _, _, _, _, equipLoc = get(link)
    local slots = equipLoc and SLOT_OF[equipLoc]
    if not slots then return nil end
    local weapon = equipLoc:find("WEAPON") or equipLoc == "INVTYPE_SHIELD" or equipLoc == "INVTYPE_HOLDABLE"
    local weakest
    for _, slot in ipairs(slots) do
        local level = EquippedLevel(slot)
        if not level then
            if not weapon then return ilvl end
        elseif not weakest or level < weakest then
            weakest = level
        end
    end
    if not weakest then return nil end
    return ilvl - weakest
end

local function DeltaText(d)
    if d > 0 then return "|cff40ff40+" .. d .. "|r" end
    if d < 0 then return "|cffff5050" .. d .. "|r" end
    return "|cffaaaaaa=|r"
end

local function Tag(path, size, y)
    return "|T" .. path .. ":" .. size .. ":" .. size .. ":0:" .. (y or -1) .. "|t"
end

local function FormatMoney(copper)
    copper = math.floor(copper)
    local gold, silver, rest = math.floor(copper / 10000), math.floor((copper % 10000) / 100), copper % 100
    local parts = {}
    if gold > 0 then parts[#parts + 1] = gold .. Tag("Interface\\MoneyFrame\\UI-GoldIcon", 12) end
    if silver > 0 then parts[#parts + 1] = silver .. Tag("Interface\\MoneyFrame\\UI-SilverIcon", 12) end
    if rest > 0 or #parts == 0 then parts[#parts + 1] = rest .. Tag("Interface\\MoneyFrame\\UI-CopperIcon", 12) end
    return table.concat(parts, "  ")
end


local function TsmValue(source, id)
    if not (id and _G.TSM_API and _G.TSM_API.GetCustomPriceValue) then return nil end
    local ok, value = pcall(_G.TSM_API.GetCustomPriceValue, source, "i:" .. id)
    if ok and type(value) == "number" and value > 0 then return value end
    return nil
end

local function BisRank(link)
    local naowh = _G.NaowhForever
    local alerts = naowh and naowh.BiS and naowh.BiS.Alerts
    if not (alerts and alerts.Rank) then return nil end
    if alerts.On then
        local ok, on = pcall(alerts.On)
        if ok and not on then return nil end
    end
    local ok, rank = pcall(alerts.Rank, link)
    if not ok or type(rank) ~= "number" then return nil end
    if alerts.Wanted then
        local ok2, wanted = pcall(alerts.Wanted, rank)
        if ok2 and not wanted then return nil end
    end
    return rank
end

local function ItemQuality(link)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ok, _, _, quality = pcall(get, link)
    return ok and quality or nil
end

local function ItemSell(link)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ok, _, _, _, _, _, _, _, _, _, _, sell = pcall(get, link)
    return ok and type(sell) == "number" and sell or nil
end

local function UseWarning(link)
    if not (db.warnUse and link) then return nil end
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ok, _, _, _, _, _, _, _, _, _, _, _, classID, _, bindType = pcall(get, link)
    if not ok then return nil end
    if classID == 4 and C_Item and C_Item.GetItemInfoInstant then
        local _, _, _, equipLoc, _, _, sub = C_Item.GetItemInfoInstant(link)
        local _, class = UnitClass("player")
        local best = class and CLASS_ARMOR[class]
        if best and sub and sub >= 1 and sub <= 4 and sub > best and equipLoc ~= "INVTYPE_CLOAK" then
            return "|cffff5555" .. L.WARN_ARMOR .. "|r"
        end
        if class and sub == 6 and not CLASS_SHIELD[class] then
            return "|cffff5555" .. L.WARN_ARMOR .. "|r"
        end
    elseif classID == 2 and C_Item and C_Item.GetItemInfoInstant then
        local _, _, _, _, _, _, sub = C_Item.GetItemInfoInstant(link)
        local _, class = UnitClass("player")
        local allowed = class and CLASS_WEAPONS[class]
        if allowed and sub and sub ~= 14 and sub ~= 20 and not allowed[sub] then
            return "|cffff5555" .. L.WARN_WEAPON .. "|r"
        end
    end
    if bindType == 2 then return "|cffffd100" .. L.WARN_BOE .. "|r" end
    return nil
end

local function ValueInfo(link, f)
    if not (db.showValue and link) then return nil end
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local _, _, _, _, _, _, _, _, equipLoc, _, sell = get(link)
    local id = ItemID(link)
    local parts = {}
    local bis = BisRank(link)
    if bis then parts[#parts + 1] = "|cffffd100" .. (bis == 1 and "BiS" or ("BiS #" .. bis)) .. "|r" end
    local vendor = type(sell) == "number" and sell > 0 and sell or nil
    local auction = TsmValue("DBMarket", id)
    local destroy = f and f.canDE and TsmValue("Destroy", id) or nil
    if vendor then parts[#parts + 1] = FormatMoney(vendor) end
    if auction then parts[#parts + 1] = Tag("Interface\\MINIMAP\\TRACKING\\Auctioneer", 12, -1) .. " " .. FormatMoney(auction) end
    if destroy then parts[#parts + 1] = Tag("Interface\\Buttons\\UI-GroupLoot-DE-Up", 12, -1) .. " " .. FormatMoney(destroy) end
    if not vendor and not auction and not destroy and type(sell) == "number" and sell == 0 then
        parts[#parts + 1] = "|cff9a9a9a" .. L.NO_SELL .. "|r"
    end
    if #parts == 0 then return nil end
    return table.concat(parts, "     ")
end

local function UpdateValue(f)
    if not f.value then return end
    f.value:SetText(ValueInfo(f.link, f) or "")
end

local function Hex(h, a)
    local r, g, b = h:match("#?(%x%x)(%x%x)(%x%x)")
    return tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255, a or 1
end

local function Tex(parent, layer, r, g, b, a, sub)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    t:SetColorTexture(r, g, b, a or 1)
    return t
end

local function Fade(t, orientation, from, to)
    t:SetColorTexture(1, 1, 1, 1)
    if t.SetGradient and CreateColor then
        local ok = pcall(t.SetGradient, t, orientation, CreateColor(from[1], from[2], from[3], from[4]), CreateColor(to[1], to[2], to[3], to[4]))
        if ok then return end
    end
    if t.SetGradientAlpha then
        t:SetGradientAlpha(orientation, from[1], from[2], from[3], from[4], to[1], to[2], to[3], to[4])
    end
end

local function Font(fs, path, size, flags)
    if LOCALE_FONT[ns.locale] then path = STANDARD_TEXT_FONT end
    fs.brpBase = { path, size, flags }
    local scale = (db and tonumber(db.fontScale)) or 1
    local shown = math.max(6, math.floor(size * scale + 0.5))
    if not fs:SetFont(path, shown, flags) then
        fs:SetFont(STANDARD_TEXT_FONT, shown, flags)
    end
end

local function Rescale(fs)
    local base = fs and fs.brpBase
    if base then Font(fs, base[1], base[2], base[3]) end
end

local function ApplyFontScale(f)
    for _, key in ipairs({ "name", "piece", "bind", "value", "ilvl", "timeText" }) do Rescale(f[key]) end
    if f.panel then
        Rescale(f.panel.title)
        for _, row in ipairs(f.panel.rows or {}) do
            Rescale(row.name)
            Rescale(row.num)
        end
    end
    for _, b in ipairs(f.buttons or {}) do Rescale(b.label) end
    if f.mini then Rescale(f.mini.name) end
end

local function SetKindIcon(tex, kind)
    if kind.atlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(kind.atlas) then
        tex:SetAtlas(kind.atlas)
    else
        tex:SetTexture(kind.file)
        tex:SetTexCoord(0, 1, 0, 1)
    end
end

local function Circle(parent, layer, sub, size, r, g, b, a)
    local t = parent:CreateTexture(nil, layer, nil, sub)
    t:SetSize(size, size)
    t:SetColorTexture(r, g, b, a or 1)
    if parent.CreateMaskTexture then
        local m = parent:CreateMaskTexture()
        m:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        m:SetAllPoints(t)
        t:AddMaskTexture(m)
    end
    return t
end

local function Place(r, parent, x, y, w, h)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    if w then r:SetSize(w, h or w) end
end

local function Rect(parent, layer, sub, x, y, w, h, hex, a)
    local r, g, b, al = Hex(hex, a)
    local t = Tex(parent, layer, r, g, b, al, sub)
    Place(t, parent, x, y, w, h)
    return t
end

local function Outline(parent, layer, sub, x, y, w, h, th, hex, a)
    Rect(parent, layer, sub, x, y, w, th, hex, a)
    Rect(parent, layer, sub, x, y + h - th, w, th, hex, a)
    Rect(parent, layer, sub, x, y + th, th, h - 2 * th, hex, a)
    Rect(parent, layer, sub, x + w - th, y + th, th, h - 2 * th, hex, a)
end

local FRAME_W, PANEL_W = 300, 214

local THEMES = {
    {
        id = "glass", title = "Cristal Esmerilado", src = "UI UX Pro Max", w = 300, h = 250,
        ops = {
            { op = "rect", x = 0, y = 0, c = "#1E2A5A", a = 0.6 },
            { op = "grad", x = 0, y = 0, w = 300, h = 90, dir = "VERTICAL", c1 = "#FFFFFF", a1 = 0, c2 = "#FFFFFF", a2 = 0.16 },
            { op = "outline", x = 0, y = 0, w = 300, h = 250, th = 1, c = "#FFFFFF", a = 0.32 },
            { op = "rect", x = 1, y = 1, w = 298, h = 1, c = "#FFFFFF", a = 0.5 },
        },
        icon = { x = 18, y = 18, size = 56, ring = 2, bgA = 0.35 },
        name = { x = 86, y = 20, w = 196, font = F_FRIZ, size = 16, color = "q", flags = "OUTLINE", lines = 2 },
        piece = { x = 86, y = 58, w = 196, font = F_FRIZ, size = 12, color = "#BFD0FF" },
        bind = { x = 18, y = 226, w = 264, font = F_FRIZ, size = 11, color = "#BFD0FF" },
        btn = {
            shape = "rect", label = "inside", iconSize = 24, labelFont = F_FRIZ, labelSize = 13, ink = "#FFFFFF",
            cells = { { 18, 96, 126, 44 }, { 156, 96, 126, 44 }, { 18, 148, 126, 44 }, { 156, 148, 126, 44 } },
            fill = { need = "#FFFFFF", greed = "#FFFFFF", de = "#FFFFFF", pass = "#FFFFFF" }, fillA = 0.12,
            border = "#FFFFFF", borderA = 0.32, th = 1, sel = "#8FB2FF", selA = 0.55,
        },
        timer = { kind = "bar", x = 18, y = 208, w = 264, h = 6, fill = "#8FB2FF", track = "#FFFFFF", trackA = 0.16 },
        panel = { style = "flat", bg = "#1E2A5A", bgA = 0.8, border = "#FFFFFF", borderA = 0.32, th = 1, ink = "#FFFFFF", hi = "#8FB2FF", title = "#BFD0FF", titleBg = "#FFFFFF", titleBgA = 0.1, font = F_FRIZ, dx = 8, y = 0 },
    },
}

for _, t in ipairs(ns.ThemeDefs or {}) do THEMES[#THEMES + 1] = t end
local THEME_BY_ID = {}
for _, t in ipairs(THEMES) do THEME_BY_ID[t.id] = t end

local anchor, stack
local pools, active = {}, {}
local rollToken = 0

local BuildMini, MiniRefresh
local MINI_H, MINI_MAX = 26, 8

local function BlizzFrameFor(f)
    local id = f.rollID
    if not id then return end
    local list = {}
    for i = 1, 4 do list[#list + 1] = _G["GroupLootFrame" .. i] end
    local c = _G.GroupLootContainer
    if c and type(c.rollFrames) == "table" then
        for _, rf in pairs(c.rollFrames) do list[#list + 1] = rf end
    end
    for _, bf in ipairs(list) do
        if type(bf) == "table" and bf.rollID == id and bf.IsShown and bf:IsShown() then return bf end
    end
end

local function PanelOn(f)
    return (db and db.showRolls and not (f.theme and f.theme.list)) and true or false
end

local function AttachPanel(f)
    local p = f.panel
    local bf = BlizzFrameFor(f)
    if p:GetParent() ~= UIParent then p:SetParent(UIParent) end
    p:SetFrameStrata("HIGH")
    p:SetScale((db and db.scale) or 1)
    p:ClearAllPoints()
    if bf then
        p:SetPoint("TOPLEFT", bf, "TOPRIGHT", 6, 0)
    else
        p:SetPoint("BOTTOMLEFT", stack, "BOTTOMLEFT", 0, 0)
    end
    p:SetShown(PanelOn(f))
end

local function DetachPanel(f)
    local p = f.panel
    if p:GetParent() == f then return end
    p:SetParent(f)
    p:SetScale(1)
    p:SetFrameStrata(f:GetFrameStrata())
    local P = f.theme.panel
    p:ClearAllPoints()
    p:SetPoint("TOPLEFT", f, "TOPRIGHT", P.dx or 8, -(P.y or 0))
end

local function Layout()
    local MAX_VISIBLE = (db and db.maxVisible) or 3
    if db and db.ultra then MAX_VISIBLE = 0 end
    local dir = (db and db.stackDir) or "up"
    local gap = (db and tonumber(db.stackGap)) or 12
    local horizontal = dir == "left" or dir == "right"
    local panelW = (db and db.showRolls) and (PANEL_W + 8) or 0
    local offset, w, shown, minis = 0, FRAME_W, 0, 0
    local function put(frame, off)
        local x, y = 0, 0
        if dir == "up" then y = off elseif dir == "down" then y = -off elseif dir == "right" then x = off else x = -off end
        frame:ClearAllPoints()
        frame:SetPoint("BOTTOMLEFT", stack, "BOTTOMLEFT", x, y)
    end
    for _, f in ipairs(active) do
        if f.hostBlizz then
            f:Hide()
            if f.mini then f.mini:Hide() end
            AttachPanel(f)
        elseif shown < ((f.theme.list and not (db and db.ultra)) and math.max(MAX_VISIBLE, 6) or MAX_VISIBLE) then
            DetachPanel(f)
            shown = shown + 1
            put(f, offset)
            local g = f.theme.list and math.min(gap, 3) or gap
            offset = offset + (horizontal and (f.w + (f.theme.list and 0 or panelW) + g) or (f.h + g))
            w = f.w
            if f.mini then f.mini:Hide() end
            if f.queued then
                f.queued = nil
                f:SetAlpha(1)
                f:Show()
                f.panel:SetShown(PanelOn(f))
                f.fade:Play()
            end
        else
            DetachPanel(f)
            f.queued = true
            f:Hide()
            f.panel:Hide()
            if (db.compact or db.ultra) and minis < MINI_MAX then
                minis = minis + 1
                local m = f.mini or BuildMini(f)
                put(m, offset)
                offset = offset + (horizontal and (FRAME_W + gap) or (MINI_H + math.min(gap, 6)))
                MiniRefresh(f)
                m:Show()
            elseif f.mini then
                f.mini:Hide()
            end
        end
    end
    stack:SetWidth(w)
end

local endBtn, Release
local function UpdateEndBtn()
    local any = false
    for _, a in ipairs(active) do if a.fake then any = true break end end
    if any and not endBtn then
        endBtn = CreateFrame("Button", nil, UIParent, "UIPanelButtonTemplate")
        endBtn:SetSize(150, 24)
        endBtn:SetFrameStrata("HIGH")
        endBtn:SetPoint("TOP", anchor, "BOTTOM", 0, -6)
        endBtn:SetText(L.END_TEST)
        endBtn:SetScript("OnClick", function()
            for i = #active, 1, -1 do
                if active[i].fake then Release(active[i]) end
            end
        end)
    end
    if endBtn then endBtn:SetShown(any) end
end

function Release(f)
    if f.pooled then return end
    f.pooled = true
    f:Hide()
    if f.mini then f.mini:Hide() end
    f.panel:Hide()
    DetachPanel(f)
    f.hostBlizz = nil
    f.rollID, f.fake, f.entries, f.chosen, f.closing, f.queued, f.closingSoon = nil, nil, nil, nil, nil, nil, nil
    for i, a in ipairs(active) do
        if a == f then table.remove(active, i) break end
    end
    local pool = pools[f.themeId]
    if pool then pool[#pool + 1] = f end
    Layout()
    UpdateEndBtn()
end

local PANEL_ROWS = 5

local function RefreshPanel(f)
    local p = f.panel
    local P = f.theme.panel
    if not f.entries then return end
    if not p.scripted then
        p.scripted = true
        p.offset = 0
        p:EnableMouseWheel(true)
        p:SetScript("OnMouseWheel", function(self, delta)
            if (self.total or 0) > PANEL_ROWS then
                self.offset = (self.offset or 0) - delta
                RefreshPanel(f)
            end
        end)
        p.track = Tex(p, "ARTWORK", 1, 1, 1, 0.12)
        p.bar = CreateFrame("Button", nil, p)
        p.bar:SetWidth(8)
        p.bar:SetPoint("TOPRIGHT", p, "TOPRIGHT", -3, -38)
        p.thumb = Tex(p.bar, "OVERLAY", 1, 1, 1, 0.5)
        p.thumb:SetPoint("LEFT", p.bar, "LEFT", 1, 0)
        p.thumb:SetPoint("RIGHT", p.bar, "RIGHT", -1, 0)
        p.bar:SetScript("OnMouseDown", function() p.drag = true end)
        p.bar:SetScript("OnMouseUp", function() p.drag = false end)
        p.bar:SetScript("OnUpdate", function()
            if not p.drag then return end
            if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then p.drag = false return end
            local _, cy = GetCursorPosition()
            local top = p.bar:GetTop()
            if not (cy and top and (p.total or 0) > PANEL_ROWS) then return end
            local frac = (top - cy / p.bar:GetEffectiveScale()) / math.max(1, p.trackH or 1)
            frac = math.max(0, math.min(1, frac))
            local new = math.floor(frac * (p.total - PANEL_ROWS) + 0.5)
            if new ~= p.offset then
                p.offset = new
                RefreshPanel(f)
            end
        end)
    end
    local list = {}
    for name, e in pairs(f.entries) do list[#list + 1] = { name = name, kind = e.kind, value = e.value, won = e.won } end
    if f.lastNames then
        for _, name in ipairs(f.lastNames) do
            if not f.entries[name] then list[#list + 1] = { name = name, kind = "wait" } end
        end
    end
    table.sort(list, function(a, b)
        local ra, rb = RANK[a.kind] or 9, RANK[b.kind] or 9
        if ra ~= rb then return ra < rb end
        if (a.value or 0) ~= (b.value or 0) then return (a.value or 0) > (b.value or 0) end
        return a.name < b.name
    end)
    local lead
    for _, e in ipairs(list) do
        if e.won then lead = e break end
    end
    if not lead then
        for _, e in ipairs(list) do
            if (e.kind == "need" or e.kind == "greed" or e.kind == "de") and e.value then lead = e break end
        end
    end
    local counts, waiting = {}, 0
    for _, e in ipairs(list) do
        if e.kind == "wait" then waiting = waiting + 1 else counts[e.kind] = (counts[e.kind] or 0) + 1 end
    end
    for _, b in ipairs(f.buttons or {}) do
        if b.count then
            local n = counts[b.kind.key]
            b.count:SetText(n and n > 0 and n or "")
        end
    end
    if lead and lead.won and f.theme.list and f.bind then
        f.bind:SetText("|cff7dff7d" .. string.format(L.WINS_FMT, DisplayName(lead.name)) .. (lead.value and (" " .. lead.value) or "") .. "|r")
    end
    if lead and lead.won then
        local who = "|TInterface\\Buttons\\UI-CheckBox-Check:14:14:0:-1|t " .. string.format(L.WINS_FMT, DisplayName(lead.name))
        p.title:SetText(who .. (lead.value and (" " .. lead.value) or ""))
    elseif #list > 0 then
        local parts = {}
        for _, k in ipairs({ "need", "greed", "de", "pass" }) do
            if counts[k] then parts[#parts + 1] = "|T" .. KIND[k].file .. ":14:14:0:-1|t " .. counts[k] end
        end
        if waiting > 0 then parts[#parts + 1] = string.format(L.CHOOSING_FMT, waiting) end
        p.title:SetText(#parts > 0 and table.concat(parts, "   ") or L.TITLE)
    else
        p.title:SetText(L.TITLE)
    end
    local total = #list
    p.total = total
    local shown = math.min(total, PANEL_ROWS)
    p.offset = math.max(0, math.min(p.offset or 0, total - PANEL_ROWS))
    local offset = p.offset
    local ir, ig, ib = Hex(P.ink)
    local hr, hg, hb = Hex(P.hi)
    for i = 1, PANEL_ROWS do
        local row = p.rows[i]
        if not row then
            local y = -38 - (i - 1) * 19
            row = {}
            row.hl = Tex(p, "BACKGROUND", hr, hg, hb, 0.24, 1)
            row.hl:SetPoint("TOPLEFT", p, "TOPLEFT", 6, y + 2)
            row.hl:SetPoint("BOTTOMRIGHT", p, "TOPRIGHT", -6, y - 17)
            row.icon = p:CreateTexture(nil, "ARTWORK")
            row.icon:SetSize(16, 16)
            row.icon:SetPoint("TOPLEFT", p, "TOPLEFT", 12, y)
            row.dot = p:CreateTexture(nil, "ARTWORK")
            row.dot:SetSize(15, 15)
            row.dot:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
            row.name = p:CreateFontString(nil, "OVERLAY")
            Font(row.name, P.font or F_FRIZ, 12)
            row.name:SetPoint("LEFT", row.dot, "RIGHT", 5, 0)
            row.name:SetWidth(96)
            row.name:SetJustifyH("LEFT")
            row.name:SetWordWrap(false)
            row.num = p:CreateFontString(nil, "OVERLAY")
            Font(row.num, F_ARIAL, 14, P.light and nil or "OUTLINE")
            row.num:SetPoint("TOPRIGHT", p, "TOPRIGHT", -14, y)
            row.num:SetJustifyH("RIGHT")
            row.lead = p:CreateTexture(nil, "OVERLAY")
            row.lead:SetSize(15, 15)
            row.lead:SetTexture(LEADER)
            row.lead:SetPoint("RIGHT", row.num, "LEFT", -4, 0)
            p.rows[i] = row
        end
        local e = list[i + offset]
        if e and i <= shown then
            SetKindIcon(row.icon, KIND[e.kind] or KIND.wait)
            row.icon:SetDesaturated(e.kind == "wait" or e.kind == "pass")
            SetClassIcon(row.dot, ClassOf(ShortName(e.name)))
            row.name:SetText(DisplayName(e.name))
            row.name:SetTextColor(ir, ig, ib)
            if e.kind == "pass" then
                row.num:SetText("-")
            elseif e.kind == "wait" then
                row.num:SetText(L.CHOOSING_WORD)
            else
                row.num:SetText(e.value or "")
            end
            local isLead = e == lead
            local numW = row.num.GetStringWidth and row.num:GetStringWidth() or 0
            row.name:SetWidth(math.max(96, PANEL_W - 72 - numW - (isLead and 19 or 0)))
            if isLead then row.num:SetTextColor(hr, hg, hb) else row.num:SetTextColor(ir, ig, ib) end
            local dim = (e.kind == "wait" or e.kind == "pass") and 0.55 or 1
            row.icon:SetAlpha(dim)
            row.name:SetAlpha(dim)
            row.dot:SetAlpha(dim)
            row.hl:SetShown(isLead)
            row.lead:SetShown(isLead)
            row.icon:Show()
            row.dot:Show()
            row.name:Show()
            row.num:Show()
        else
            row.icon:Hide()
            row.dot:Hide()
            row.name:Hide()
            row.num:Hide()
            row.hl:Hide()
            row.lead:Hide()
        end
    end
    p:SetHeight(46 + math.max(shown, 1) * 19)
    local trackH = math.max(shown, 1) * 19
    p.trackH = trackH
    if total > PANEL_ROWS then
        local thumbH = math.max(14, trackH * PANEL_ROWS / total)
        p.bar:SetHeight(trackH)
        p.track:ClearAllPoints()
        p.track:SetPoint("TOPLEFT", p.bar, "TOPLEFT", 3, 0)
        p.track:SetPoint("BOTTOMRIGHT", p.bar, "BOTTOMRIGHT", -3, 0)
        p.thumb:SetHeight(thumbH)
        p.thumb:ClearAllPoints()
        p.thumb:SetPoint("TOPLEFT", p.bar, "TOPLEFT", 1, -(trackH - thumbH) * offset / (total - PANEL_ROWS))
        p.thumb:SetPoint("TOPRIGHT", p.bar, "TOPRIGHT", -1, -(trackH - thumbH) * offset / (total - PANEL_ROWS))
        p.track:Show()
        p.bar:Show()
    else
        p.track:Hide()
        p.bar:Hide()
    end
end

local function AddEntry(f, name, kind, value)
    f.entries = f.entries or {}
    local e = f.entries[name] or {}
    e.kind = kind or e.kind
    if value then e.value = value end
    f.entries[name] = e
    return e
end

local function Choose(f, kind, auto)
    if f.chosen then return end
    f.chosen = kind.key
    if f.rollID and not f.fake then
        RollOnLoot(f.rollID, kind.roll)
        if db.stats then db.stats.rolled = (db.stats.rolled or 0) + 1 end
        if db.logChoices then
            print("|cffffd100BonusRoll Plus|r: " .. string.format(auto and L.LOG_AUTO or L.LOG_MANUAL, kind.label, f.link or f.itemName or "?"))
        end
    end
    local me = ShortName(UnitName("player"))
    AddEntry(f, me, kind.key, f.fake and math.random(1, 100) or nil)
    for _, b in ipairs(f.buttons) do b:Mark(b.kind == kind) end
    if f.mini then ns.MiniMark(f) end
    RefreshPanel(f)
end

local function ButtonTooltip(b)
    GameTooltip:SetOwner(b, "ANCHOR_TOP")
    GameTooltip:SetText(b.kind.label)
    if b.warn then GameTooltip:AddLine(L.CANT_USE, 1, 0.45, 0.2, true) end
    if (not b.enabled or b.warn) and b.reason then
        local msg = _G["LOOT_ROLL_INELIGIBLE_REASON" .. b.reason]
        if msg then GameTooltip:AddLine(msg, 1, 0.2, 0.2, true) end
    end
    GameTooltip:Show()
end

local function Text(f, spec, layer)
    local fs = f:CreateFontString(nil, layer or "OVERLAY")
    Font(fs, spec.font, spec.size, spec.flags)
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", f, "TOPLEFT", spec.x, -spec.y)
    fs:SetWidth(spec.w)
    fs:SetJustifyH(spec.justify or "LEFT")
    fs:SetWordWrap(true)
    fs:SetMaxLines(spec.lines or 1)
    if spec.color and spec.color ~= "q" then fs:SetTextColor(Hex(spec.color)) end
    return fs
end

local function NewFrame(T)
    local f = CreateFrame("Frame", nil, stack)
    f:SetSize(T.w, T.h)
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f.theme, f.themeId, f.w, f.h = T, T.id, T.w, T.h
    f:SetScript("OnDragStart", function()
        if not db.locked then anchor:StartMoving() end
    end)
    local lock = CreateFrame("Button", nil, f)
    lock:SetSize(18, 18)
    lock:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -4)
    lock:SetFrameLevel(f:GetFrameLevel() + 20)
    lock:SetNormalTexture("Interface\\Buttons\\LockButton-Locked-Up")
    lock:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    lock.Refresh = function(self)
        self:SetNormalTexture(db.locked and "Interface\\Buttons\\LockButton-Locked-Up" or "Interface\\Buttons\\LockButton-Unlocked-Up")
        self:SetAlpha(db.locked and 0.55 or 1)
    end
    lock:SetScript("OnShow", lock.Refresh)
    lock:SetScript("OnClick", function() ns.SetLocked(not db.locked) end)
    lock:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(db.locked and L.LOCKED_TIP or L.UNLOCKED_TIP)
        GameTooltip:Show()
    end)
    lock:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.lock = lock
    f:SetScript("OnDragStop", function()
        anchor:StopMovingOrSizing()
        local x = anchor:GetCenter()
        local ux = UIParent:GetCenter()
        db.x, db.y = x - ux, anchor:GetBottom()
    end)
    f.fade = f:CreateAnimationGroup()
    local fa = f.fade:CreateAnimation("Alpha")
    fa:SetFromAlpha(0)
    fa:SetToAlpha(1)
    fa:SetDuration(0.25)
    f:SetScript("OnUpdate", function(self)
        local frac
        if self.fake then
            frac = (self.expire - GetTime()) / (self.rollTime / 1000)
        elseif self.rollID and GetLootRollTimeLeft then
            frac = GetLootRollTimeLeft(self.rollID) / (self.rollTime or 60000)
        end
        if not frac then return end
        if frac < 0 then frac = 0 elseif frac > 1 then frac = 1 end
        if self.setFrac then self.setFrac(frac) end
        if self.timeText then
            if db.countdown and frac > 0 then
                local color = frac > 0.5 and "|cffffffff" or (frac > 0.2 and "|cffffcc33" or "|cffff5555")
                self.timeText:SetText(color .. math.ceil(frac * (self.rollTime or 60000) / 1000) .. "s|r")
            else
                self.timeText:SetText("")
            end
        end
        if self.ring then
            if db.flash and not self.chosen and frac > 0 and frac < 0.2 then
                self.ring:SetAlpha(0.35 + 0.65 * math.abs(math.sin(GetTime() * 5)))
            else
                self.ring:SetAlpha(1)
            end
        end
        if self.fake and frac <= 0 and not self.closing then
            self.closing = true
            C_Timer.After(1, function() Release(self) end)
        elseif not self.fake and frac <= 0 and not self.expired and not self.closingSoon and GetTime() >= (self.deadline or 0) - 11 then
            self.expired = true
            local token = self.token
            C_Timer.After(12, function()
                if self.token == token and not self.closingSoon then Release(self) end
            end)
        end
    end)
    return f
end

local function RunOps(f, T)
    local sub = -8
    for _, o in ipairs(T.ops or {}) do
        local x, y = o.x or 0, o.y or 0
        local w = o.w or (T.w - x)
        local h = o.h or (T.h - y)
        local s = math.min(sub, 7)
        if o.op == "rect" then
            Rect(f, "BACKGROUND", s, x, y, w, h, o.c, o.a)
        elseif o.op == "outline" then
            Outline(f, "BACKGROUND", s, x, y, w, h, o.th or 1, o.c, o.a)
        elseif o.op == "grad" then
            local t = Tex(f, "BACKGROUND", 1, 1, 1, 1, s)
            Place(t, f, x, y, w, h)
            local r1, g1, b1 = Hex(o.c1)
            local r2, g2, b2 = Hex(o.c2)
            Fade(t, o.dir, { r1, g1, b1, o.a1 }, { r2, g2, b2, o.a2 })
        elseif o.op == "circle" then
            local r, g, b, a = Hex(o.c, o.a)
            local c = Circle(f, "BACKGROUND", s, o.size, r, g, b, a)
            c:ClearAllPoints()
            c:SetPoint("CENTER", f, "TOPLEFT", x, -y)
        elseif o.op == "row" then
            for i = 0, o.n - 1 do
                Rect(f, "BACKGROUND", s, x + (o.dx or 0) * i, y + (o.dy or 0) * i, o.w, o.h, o.c, o.a)
            end
        elseif o.op == "grain" then
            local seed = 7
            for _ = 1, o.n do
                seed = (seed * 16807) % 2147483647
                local gx = x + (seed % w)
                seed = (seed * 16807) % 2147483647
                local gy = y + (seed % h)
                Rect(f, "BACKGROUND", s, gx, gy, 2, 2, o.c, o.a)
            end
        end
        sub = sub + 1
    end
end

local function BuildPanel(f, T)
    local P = T.panel
    local p = CreateFrame("Frame", nil, f, "BackdropTemplate")
    p:SetSize(PANEL_W, 80)
    p:SetPoint("TOPLEFT", f, "TOPRIGHT", P.dx or 8, -(P.y or 0))
    p:SetFrameLevel(f:GetFrameLevel() + 2)
    do
        local th = P.th or 1
        local bg = Tex(p, "BACKGROUND", Hex(P.bg, P.bgA))
        bg:SetAllPoints()
        local br, bgc, bb, ba = Hex(P.border, P.borderA)
        local top = Tex(p, "BORDER", br, bgc, bb, ba)
        top:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
        top:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, 0)
        top:SetHeight(th)
        local bot = Tex(p, "BORDER", br, bgc, bb, ba)
        bot:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 0, 0)
        bot:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 0)
        bot:SetHeight(th)
        local left = Tex(p, "BORDER", br, bgc, bb, ba)
        left:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
        left:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 0, 0)
        left:SetWidth(th)
        local right = Tex(p, "BORDER", br, bgc, bb, ba)
        right:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, 0)
        right:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 0)
        right:SetWidth(th)
        local sr, sg, sb, sa = Hex(P.titleBg or P.bg, P.titleBgA)
        local strip = Tex(p, "BACKGROUND", sr, sg, sb, sa, 1)
        strip:SetPoint("TOPLEFT", p, "TOPLEFT", th, -th)
        strip:SetPoint("TOPRIGHT", p, "TOPRIGHT", -th, -th)
        strip:SetHeight(28)
    end
    p.title = p:CreateFontString(nil, "OVERLAY")
    Font(p.title, F_MORPH, 14)
    p.title:SetPoint("TOPLEFT", p, "TOPLEFT", 12, -10)
    p.title:SetTextColor(Hex(P.title))
    p.title:SetText(L.TITLE)
    p.rows = {}
    p.scripted, p.offset, p.total, p.drag, p.trackH = false, 0, 0, false, 0
    return p
end

local function BuildTimer(f, T)
    local M = T.timer
    if M.kind == "blocks" then
        local gap = M.gap or 4
        local bw = (M.w - (M.n - 1) * gap) / M.n
        local lit = {}
        for i = 1, M.n do
            local bx = M.x + (i - 1) * (bw + gap)
            Rect(f, "ARTWORK", 1, bx, M.y, bw, M.h, M.dim)
            lit[i] = Rect(f, "ARTWORK", 2, bx, M.y, bw, M.h, M.fill)
        end
        f.setFrac = function(frac)
            local on = math.ceil(frac * M.n)
            for i = 1, M.n do lit[i]:SetShown(i <= on) end
        end
    else
        Rect(f, "ARTWORK", 1, M.x, M.y, M.w, M.h, M.track, M.trackA)
        local fill = Rect(f, "ARTWORK", 2, M.x, M.y, M.w, M.h, M.fill)
        local spark
        if M.spark then
            spark = f:CreateTexture(nil, "OVERLAY", nil, 3)
            spark:SetTexture(SPARK)
            spark:SetBlendMode("ADD")
            spark:SetSize(20, 20)
            spark:SetVertexColor(Hex(M.fill))
        end
        f.setFrac = function(frac)
            fill:SetWidth(math.max(1, M.w * frac))
            if spark then
                spark:ClearAllPoints()
                spark:SetPoint("CENTER", fill, "RIGHT", 0, 0)
            end
        end
    end
end

local function BuildGenericButton(f, T, i, kind)
    local B = T.btn
    local cell = B.cells[i]
    local b = CreateFrame("Button", nil, f)
    b:SetFrameLevel(f:GetFrameLevel() + 6)
    b:SetPoint("TOPLEFT", f, "TOPLEFT", cell[1], -cell[2])
    b:SetSize(cell[3], cell[4])
    b.kind = kind
    local key = kind.key
    local fillHex = B.fill[key]
    if B.shape == "circle" then
        local size = cell[3]
        local outer, inner
        if B.ringBg then
            outer, inner = fillHex, B.ringBg
        else
            outer, inner = B.border, fillHex
        end
        local o = Circle(b, "BACKGROUND", 1, size, Hex(outer))
        o:SetPoint("CENTER", b, "CENTER", 0, 0)
        local th = B.th or 2
        local n = Circle(b, "BACKGROUND", 2, size - th * 2, Hex(inner, B.fillA))
        n:SetPoint("CENTER", b, "CENTER", 0, 0)
        b.sel = Circle(b, "BACKGROUND", 3, size - th * 2, Hex(B.sel, B.selA))
        b.sel:SetPoint("CENTER", b, "CENTER", 0, 0)
        b.hl = Circle(b, "HIGHLIGHT", 0, size - th * 2, 1, 1, 1, 0.18)
        b.hl:SetPoint("CENTER", b, "CENTER", 0, 0)
    else
        b.bgTex = Tex(b, "BACKGROUND", Hex(fillHex, B.fillA))
        b.bgTex:SetAllPoints()
        if B.border then
            Outline(b, "BORDER", 0, 0, 0, cell[3], cell[4], B.th or 1, B.border, B.borderA)
        end
        if B.shade then
            local sh = Tex(b, "ARTWORK", 0, 0, 0, 0.38, 1)
            sh:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", B.th or 0, B.th or 0)
            sh:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -(B.th or 0), B.th or 0)
            sh:SetHeight(4)
        end
        b.sel = Tex(b, "ARTWORK", Hex(B.sel, B.selA))
        b.sel:SetAllPoints()
        b.hl = Tex(b, "HIGHLIGHT", 1, 1, 1, 0.16)
        b.hl:SetAllPoints()
    end
    b.sel:Hide()
    b.icon = b:CreateTexture(nil, "OVERLAY")
    b.icon:SetSize(B.iconSize, B.iconSize)
    SetKindIcon(b.icon, kind)
    local mode = B.label or "none"
    local inkHex = (B.inkBy and B.inkBy[key]) or B.ink or "#FFFFFF"
    if mode ~= "none" then
        b.label = b:CreateFontString(nil, "OVERLAY")
        Font(b.label, B.labelFont, B.labelSize)
        local txt = kind.label
        if B.upper then txt = txt:upper() end
        b.label:SetText(txt)
        b.label:SetTextColor(Hex(inkHex))
    end
    if mode == "none" then
        b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)
    elseif mode == "below" then
        b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)
        b.label:SetPoint("TOP", b, "BOTTOM", 0, -3)
    elseif mode == "stack" then
        b.icon:SetPoint("TOP", b, "TOP", 0, -5)
        b.label:SetPoint("BOTTOM", b, "BOTTOM", 0, 5)
    else
        b.icon:SetPoint("LEFT", b, "LEFT", 8, 0)
        b.label:SetPoint("LEFT", b.icon, "RIGHT", 8, 0)
    end
    if B.count then
        b.count = b:CreateFontString(nil, "OVERLAY")
        Font(b.count, B.labelFont or F_ARIAL, B.countSize or 11, "OUTLINE")
        b.count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
        b.count:SetTextColor(Hex(inkHex))
    end
    function b:Paint(enabled)
        self.enabled = enabled
        self.icon:SetDesaturated(not enabled)
        self:SetAlpha(enabled and 1 or 0.45)
    end
    function b:Mark(selected)
        self.sel:SetShown(selected)
        if self.label then
            self.label:SetTextColor(Hex(selected and B.selInk or inkHex))
        end
        if not selected then self:SetAlpha(0.4) else self:SetAlpha(1) end
    end
    b:SetScript("OnClick", function(self)
        if self.enabled then Choose(f, self.kind) end
    end)
    b:SetScript("OnEnter", ButtonTooltip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function ShowRollTip(f)
    if not f.entries and not f.lastNames then return end
    local list = {}
    for name, e in pairs(f.entries or {}) do list[#list + 1] = { name = name, kind = e.kind, value = e.value, won = e.won } end
    for _, name in ipairs(f.lastNames or {}) do
        if not (f.entries and f.entries[name]) then list[#list + 1] = { name = name, kind = "wait" } end
    end
    table.sort(list, function(a, b)
        local ra, rb = RANK[a.kind] or 9, RANK[b.kind] or 9
        if ra ~= rb then return ra < rb end
        if (a.value or 0) ~= (b.value or 0) then return (a.value or 0) > (b.value or 0) end
        return a.name < b.name
    end)
    GameTooltip:SetOwner(f.tipHit, "ANCHOR_RIGHT")
    GameTooltip:SetText(f.itemName or "?")
    for _, e in ipairs(list) do
        local class = ClassOf(ShortName(e.name))
        local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        local right
        if e.kind == "wait" then
            right = L.CHOOSING_WORD
        else
            local k = KIND[e.kind] or KIND.wait
            right = "|T" .. k.file .. ":14:14:0:-1|t" .. ((e.value and (" " .. e.value)) or "")
        end
        GameTooltip:AddDoubleLine((e.won and "|cff7dff7d✓|r " or "") .. DisplayName(e.name), right, c and c.r or 1, c and c.g or 1, c and c.b or 1, 0.9, 0.9, 0.9)
    end
    GameTooltip:Show()
end

local function BuildGeneric(T)
    local f = NewFrame(T)
    RunOps(f, T)
    if T.list then
        f.tipHit = CreateFrame("Frame", nil, f)
        f.tipHit:SetPoint("TOPLEFT", f, "TOPLEFT", 66, -4)
        f.tipHit:SetSize(T.btn.cells[1][1] - 70, T.h - 8)
        f.tipHit:SetFrameLevel(f:GetFrameLevel() + 3)
        f.tipHit:EnableMouse(true)
        f.tipHit:SetScript("OnEnter", function() ShowRollTip(f) end)
        f.tipHit:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    local I = T.icon
    local rw = I.ring or 2
    f.ring = Rect(f, "ARTWORK", 0, I.x - rw, I.y - rw, I.size + rw * 2, I.size + rw * 2, "#FFFFFF")
    if I.glow then
        f.glow = f:CreateTexture(nil, "ARTWORK", nil, -1)
        f.glow:SetTexture(GLOW)
        f.glow:SetBlendMode("ADD")
        f.glow:SetSize(I.size * 1.75, I.size * 1.75)
        f.glow:SetPoint("CENTER", f.ring, "CENTER", 0, 0)
    end
    Rect(f, "ARTWORK", 1, I.x, I.y, I.size, I.size, "#000000", I.bgA or 1)
    f.icon = f:CreateTexture(nil, "ARTWORK", nil, 2)
    Place(f.icon, f, I.x, I.y, I.size)
    f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    if I.badge then
        f.badge = f:CreateFontString(nil, "OVERLAY")
        Font(f.badge, F_ARIAL, 11, "OUTLINE")
        f.badge:SetPoint("BOTTOMRIGHT", f.ring, "BOTTOMRIGHT", -2, 3)
    end
    if I.tint then f.icon:SetVertexColor(Hex(I.tint)) end
    if I.desat then f.icon:SetDesaturated(true) end
    f.iconHit = CreateFrame("Frame", nil, f)
    f.iconHit:SetAllPoints(f.ring)
    f.iconHit:SetFrameLevel(f:GetFrameLevel() + 6)
    f.iconHit:EnableMouse(true)
    f.iconHit:SetScript("OnEnter", function(self)
        if not f.link then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if f.rollID and not f.fake and GameTooltip.SetLootRollItem then
            GameTooltip:SetLootRollItem(f.rollID)
        else
            GameTooltip:SetHyperlink(f.link)
        end
        GameTooltip:Show()
    end)
    f.iconHit:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.iconHit:SetScript("OnMouseUp", function()
        if f.link and IsAltKeyDown and IsAltKeyDown() and ns.ToggleWish then
            ns.ToggleWish(f.link)
            return
        end
        if not (f.link and IsControlKeyDown()) then return end
        local dress = _G.DressUpItemLink or _G.DressUpLink
        if dress then dress(f.link) end
    end)
    f.name = Text(f, T.name)
    f.piece = Text(f, T.piece)
    if T.bind then
        f.bind = Text(f, T.bind)
        if T.list then
            f.value = Text(f, { x = 184, y = 57, w = 98, font = T.bind.font, size = T.bind.size, justify = "RIGHT", color = T.bind.color })
        else
            f.value = Text(f, { x = 18, y = 84, w = 264, font = T.bind.font, size = T.bind.size, justify = "LEFT", color = T.bind.color })
        end
    end
    if T.ilvl then f.ilvl = Text(f, T.ilvl) end
    f.buttons = {}
    for i, kind in ipairs(KINDS) do f.buttons[i] = BuildGenericButton(f, T, i, kind) end
    BuildTimer(f, T)
    f.timeText = Text(f, { x = T.timer.x, y = T.timer.y - 14, w = T.timer.w, font = T.piece.font, size = 10, justify = "RIGHT", color = "#FFFFFF" })
    f.panel = BuildPanel(f, T)
    f.applyQuality = function(r, g, b)
        f.ring:SetColorTexture(r, g, b, 1)
        if f.glow then f.glow:SetVertexColor(r, g, b) end
        if T.name.color == "q" then f.name:SetTextColor(r, g, b) end
    end
    return f
end

function BuildMini(f)
    local P = f.theme.panel
    local m = CreateFrame("Frame", nil, stack)
    m:SetSize(FRAME_W, MINI_H)
    m.bg = Tex(m, "BACKGROUND", Hex(P.bg, 0.92))
    m.bg:SetAllPoints()
    Outline(m, "BORDER", 0, 0, 0, FRAME_W, MINI_H, 1, P.border, P.borderA)
    m.ring = Tex(m, "ARTWORK", 1, 1, 1, 1)
    m.ring:SetPoint("LEFT", 3, 0)
    m.ring:SetSize(22, 22)
    m.icon = m:CreateTexture(nil, "OVERLAY")
    m.icon:SetSize(18, 18)
    m.icon:SetPoint("CENTER", m.ring, "CENTER")
    m.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    m.name = m:CreateFontString(nil, "OVERLAY")
    Font(m.name, f.theme.name.font, 12)
    m.name:SetPoint("LEFT", m.ring, "RIGHT", 6, 0)
    m.name:SetWidth(FRAME_W - 40 - #KINDS * 22)
    m.name:SetJustifyH("LEFT")
    m.name:SetWordWrap(false)
    m.bar = Tex(m, "ARTWORK", Hex(P.hi))
    m.bar:SetPoint("BOTTOMLEFT", 1, 1)
    m.bar:SetHeight(2)
    m.btns = {}
    for i, kind in ipairs(KINDS) do
        local b = CreateFrame("Button", nil, m)
        b:SetSize(20, 20)
        b:SetPoint("RIGHT", m, "RIGHT", -4 - (#KINDS - i) * 22, 0)
        b.kind = kind
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetAllPoints()
        SetKindIcon(b.icon, kind)
        b.hl = b:CreateTexture(nil, "HIGHLIGHT")
        b.hl:SetAllPoints()
        b.hl:SetColorTexture(1, 1, 1, 0.2)
        b:SetScript("OnClick", function(self)
            local full = f.buttons[i]
            if full and full.enabled then Choose(f, self.kind) end
        end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self.kind.label)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        m.btns[i] = b
    end
    m:SetScript("OnUpdate", function(self)
        local frac
        if f.fake and f.expire then
            frac = (f.expire - GetTime()) / (f.rollTime / 1000)
        elseif f.rollID and GetLootRollTimeLeft then
            frac = GetLootRollTimeLeft(f.rollID) / (f.rollTime or 60000)
        end
        if frac then
            if frac < 0 then frac = 0 elseif frac > 1 then frac = 1 end
            self.bar:SetWidth(math.max(1, (FRAME_W - 2) * frac))
        end
    end)
    f.mini = m
    return m
end

function ns.MiniMark(f)
    local m = f.mini
    if not m then return end
    for i, b in ipairs(m.btns) do
        local full = f.buttons[i]
        local usable = full and full.enabled
        b.icon:SetDesaturated(not usable)
        if f.chosen then
            b:SetAlpha(b.kind.key == f.chosen and 1 or 0.25)
        else
            b:SetAlpha(usable and 1 or 0.35)
        end
    end
end

function MiniRefresh(f)
    local m = f.mini
    if not m then return end
    m.icon:SetTexture(f.icon:GetTexture())
    local r, g, b = f.qr or 1, f.qg or 1, f.qb or 1
    m.ring:SetColorTexture(r, g, b, 1)
    m.name:SetTextColor(r, g, b)
    local ilvl = ItemMeta(f.link)
    m.name:SetText((ilvl and IsGear(f.link) and (LevelTag(ilvl, r, g, b, "") .. " ") or "") .. (f.itemName or "?"))
    ns.MiniMark(f)
end

local function Acquire()
    local T = THEME_BY_ID[db.theme] or THEMES[1]
    pools[T.id] = pools[T.id] or {}
    local pool, f = pools[T.id], nil
    while #pool > 0 do
        local candidate = table.remove(pool)
        local busy = false
        for _, a in ipairs(active) do
            if a == candidate then busy = true break end
        end
        if not busy then
            f = candidate
            break
        end
    end
    if not f then f = BuildGeneric(T) end
    f.closing = nil
    f.pooled = nil
    return f
end

local function Setup(f, data)
    local T = f.theme
    f.rollID, f.fake, f.rollTime, f.link = data.rollID, data.fake, data.rollTime or 60000, data.link
    rollToken = rollToken + 1
    f.token = rollToken
    f.deadline = GetTime() + (f.rollTime or 60000) / 1000 + 10
    f.canDE, f.canGreed, f.canNeed = data.canDE, data.canGreed, data.canNeed
    f.autoDone, f.expired, f.logged, f.wishDone = nil, nil, nil, nil
    ApplyFontScale(f)
    f.chosen, f.entries = nil, nil
    f.itemID = ItemID(data.link)
    f.lastNames = GroupNames()
    if data.fake then f.expire = GetTime() + f.rollTime / 1000 end
    local r, g, b = QualityColor(data.quality)
    f.applyQuality(r, g, b, data.quality)
    f.qr, f.qg, f.qb = r, g, b
    f.icon:SetTexture(data.texture)
    f.itemName = data.name or "?"
    local function Texts()
        local ilvl, piece = ItemMeta(f.link)
        local nm = f.itemName
        local spec = T.name or {}
        if spec.upper then nm = nm:upper() end
        local suffix = ""
        if ilvl and not spec.noIlvl and IsGear(f.link) then suffix = LevelTag(ilvl, f.qr, f.qg, f.qb, "") .. " " end
        f.name:SetText(suffix .. nm)
        if f.badge then f.badge:SetText((ilvl and IsGear(f.link)) and ilvl or "") end
        local pieceText = piece or ""
        if db.showUpgrade then
            local delta = UpgradeDelta(f.link, ilvl)
            if delta then pieceText = pieceText .. "  " .. DeltaText(delta) end
        end
        f.piece:SetText(pieceText)
        UpdateValue(f)
        if f.ilvl then
            local text = ""
            if ilvl then
                text = T.ilvl.fmt and string.format(ITEM_LEVEL or "Item Level %d", ilvl) or tostring(ilvl)
            end
            f.ilvl:SetText(text)
        end
    end
    f.refreshTexts = Texts
    Texts()
    f.hasWarn = data.canNeed == false
    f.bopItem = data.bop and true or nil
    if f.bind then
        if f.hasWarn then
            f.bind:SetWidth(T.bind.w)
            f.bind:SetText("|cffff5555" .. L.CANT_USE .. "|r")
        else
            f.bind:SetWidth(T.bind.w)
            f.bind:SetText(UseWarning(data.link) or (data.bop and (ITEM_BIND_ON_PICKUP or "")) or "")
        end
    end
    UpdateValue(f)
    for _, btn in ipairs(f.buttons) do
        btn:Mark(false)
        btn.reason = nil
        local k = btn.kind.key
        local ok = true
        btn.warn = nil
        if k == "need" then
            ok = true
            btn.warn = data.canNeed == false
            btn.reason = data.reasonNeed
        elseif k == "greed" then
            ok = data.canGreed
            btn.reason = data.reasonGreed
        elseif k == "de" then
            ok = data.canDE
            btn.reason = data.reasonDE
        end
        btn:Paint(ok and true or false)
    end
    f.panel:SetShown(PanelOn(f))
    f.panel.offset = 0
    for _, row in ipairs(f.panel.rows) do
        row.icon:Hide()
        row.dot:Hide()
        row.name:Hide()
        row.num:Hide()
        row.hl:Hide()
        row.lead:Hide()
    end
    RefreshPanel(f)
    f.hostBlizz = (db.useBlizzard and not data.fake) or nil
    if f.hostBlizz then
        f:Hide()
    else
        f:SetAlpha(1)
        f:Show()
        f.fade:Play()
    end
    active[#active + 1] = f
    Layout()
end

local function FindFrame(itemID, link)
    local name = LinkName(link)
    local any
    for _, f in ipairs(active) do
        if (itemID and f.itemID == itemID) or (name and f.itemName and f.itemName:lower() == name:lower()) then
            if not f.closingSoon then return f end
            any = any or f
        end
    end
    return any
end

local function AwardDelay()
    local d = db and tonumber(db.closeDelay)
    if d and d >= 0 and d <= 15 then return d end
    return 2
end

local function MarkWon(f, name, link)
    local e = AddEntry(f, name)
    if e.won then return end
    e.won = true
    if db.stats and name == ShortName(UnitName("player")) then
        db.stats.won = (db.stats.won or 0) + 1
        if e.kind == "need" then db.stats.needWon = (db.stats.needWon or 0) + 1 end
        if e.kind == "greed" then db.stats.greedWon = (db.stats.greedWon or 0) + 1 end
    end
    if db.history then
        table.insert(db.history, {
            t = time(), boss = (db.lastBoss and time() - (db.lastBoss.t or 0) < 1200) and db.lastBoss.name or nil, link = link, id = ItemID(link), ilvl = (ItemMeta(link)), q = ItemQuality(link), price = ItemSell(link), winner = name, full = UnitFull(name), kind = e.kind, value = e.value,
            me = name == ShortName(UnitName("player")),
        })
        while #db.history > 100 do table.remove(db.history, 1) end
    end
    local me = ShortName(UnitName("player"))
    if name == me then
        if db.winNotice then
            ns.PlayWinSound()
            print("|cffffd100BonusRoll Plus|r: " .. string.format(L.WIN_MSG, link or "?"))
        end
        if db.warnTrade and f.bopItem and not f.fake then
            print("|cffffd100BonusRoll Plus|r: " .. string.format(L.TRADE_MSG, link or "?"))
        end
    elseif db.winNotice and f.entries and f.entries[me] and f.entries[me].value and e.value
        and f.entries[me].value < e.value and e.value - f.entries[me].value <= 3 then
        print("|cffffd100BonusRoll Plus|r: " .. string.format(L.NEAR_MSG, f.entries[me].value, link or "?", e.value))
    end
    local token = f.token
    f.closingSoon = true
    C_Timer.After(AwardDelay(), function()
        if f.token == token and f.closingSoon then Release(f) end
    end)
end

local function ReleaseAfterAward(f)
    if f.closingSoon then return end
    f.closingSoon = true
    local token = f.token
    C_Timer.After(AwardDelay(), function()
        if f.token == token and f.closingSoon then Release(f) end
    end)
end

local debugOn = false

local function OnLootMessage(text)
    local r = Parse(text)
    if debugOn then
        local ok, raw = pcall(tostring, text)
        print("|cff55ccffBRP|r chat: " .. (ok and raw or "<unreadable>"))
        print("|cff55ccffBRP|r parsed: " .. (r and (tostring(r.type) .. " / " .. tostring(r.kind) .. " / " .. tostring(r.player)) or "no match"))
    end
    if not r then return end
    local f = FindFrame(ItemID(r.link), r.link)
    if debugOn then
        local ok, raw = pcall(tostring, text)
        if ok then print("|cff55ccffBRP|r raw: " .. raw:gsub("|", "||")) end
        print("|cff55ccffBRP|r player=" .. type(r.player) .. ":" .. tostring(r.player):gsub("|", "||") .. "  itemID=" .. tostring(ItemID(r.link)))
        local ids = {}
        for _, w in ipairs(active) do ids[#ids + 1] = tostring(w.itemID) .. "=" .. tostring(w.itemName) end
        print("|cff55ccffBRP|r windows: " .. (#ids > 0 and table.concat(ids, ", ") or "none") .. "  found: " .. tostring(f ~= nil))
    end
    if not f then return end
    if r.type == "allpassed" then
        ReleaseAfterAward(f)
        return
    end
    local name = MatchGroupName(ShortName(r.player))
    RememberName(name, r.player)
    if r.type == "chose" then
        AddEntry(f, name, r.kind)
    elseif r.type == "rolled" then
        AddEntry(f, name, r.kind, r.value)
    elseif r.type == "won" then
        MarkWon(f, name, r.link)
    end
    RefreshPanel(f)
end

local ROLL_BUTTONS = { "NeedButton", "GreedButton", "TransmogButton", "DisenchantButton", "PassButton" }

local function Mute(f)
    if type(f) ~= "table" or not f.SetAlpha then return end
    if f.IsForbidden and f:IsForbidden() then return end
    f:SetAlpha(0)
    if f.EnableMouse then f:EnableMouse(false) end
    for _, key in ipairs(ROLL_BUTTONS) do
        local b = f[key]
        if type(b) == "table" and b.EnableMouse and not (b.IsProtected and b:IsProtected()) then b:EnableMouse(false) end
    end
end

local hooked
local function Unmute(f)
    if type(f) ~= "table" or not f.SetAlpha then return end
    if f.IsForbidden and f:IsForbidden() then return end
    f:SetAlpha(1)
    if f.EnableMouse then f:EnableMouse(true) end
    for _, key in ipairs(ROLL_BUTTONS) do
        local b = f[key]
        if type(b) == "table" and b.EnableMouse and not (b.IsProtected and b:IsProtected()) then b:EnableMouse(true) end
    end
end

local function ShowBlizzard()
    local c = _G.GroupLootContainer
    for i = 1, 4 do Unmute(_G["GroupLootFrame" .. i]) end
    if c and type(c.rollFrames) == "table" then
        for _, rf in pairs(c.rollFrames) do Unmute(rf) end
    end
end

local function HideBlizzard()
    if db and db.useBlizzard then return end
    local c = _G.GroupLootContainer
    for i = 1, 4 do Mute(_G["GroupLootFrame" .. i]) end
    if c and type(c.rollFrames) == "table" then
        for _, rf in pairs(c.rollFrames) do Mute(rf) end
    end
    if not hooked and hooksecurefunc then
        hooked = true
        local function later() C_Timer.After(0, HideBlizzard) end
        if type(_G.GroupLootContainer_AddFrame) == "function" then hooksecurefunc("GroupLootContainer_AddFrame", later) end
        if type(_G.GroupLootContainer_Update) == "function" then hooksecurefunc("GroupLootContainer_Update", later) end
    end
end

local scanTip
local function RecipeKnown(f)
    if not CreateFrame then return nil end
    scanTip = scanTip or CreateFrame("GameTooltip", "BonusRollPlusScan", UIParent, "GameTooltipTemplate")
    scanTip:SetOwner(UIParent, "ANCHOR_NONE")
    scanTip:ClearLines()
    local ok = f.rollID and pcall(scanTip.SetLootRollItem, scanTip, f.rollID)
    if not ok or (scanTip:NumLines() or 0) < 2 then
        scanTip:ClearLines()
        pcall(scanTip.SetHyperlink, scanTip, f.link)
    end
    local lines = scanTip:NumLines() or 0
    if lines < 2 then return nil end
    for i = 1, lines do
        local fs = _G["BonusRollPlusScanTextLeft" .. i]
        local text = fs and fs.GetText and fs:GetText()
        if type(text) == "string" then
            local okFind, pos = pcall(string.find, text, ITEM_SPELL_KNOWN or "Already known", 1, true)
            if okFind and pos then return true end
            local okWait, wait = pcall(string.find, text, RETRIEVING_ITEM_INFO or "Retrieving item information", 1, true)
            if okWait and wait then return nil end
        end
    end
    return false
end

local function MyProfessionFor(subType)
    if type(subType) ~= "string" or subType == "" then return nil end
    local st = subType:lower()
    local names = {}
    if GetProfessions and GetProfessionInfo then
        for _, idx in pairs({ GetProfessions() }) do
            local n = GetProfessionInfo(idx)
            if n then names[#names + 1] = n end
        end
    end
    if #names == 0 and GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() do
            local n, header = GetSkillLineInfo(i)
            if n and not header then names[#names + 1] = n end
        end
    end
    for _, n in ipairs(names) do
        local pn = n:lower()
        if st == pn or st:find(pn, 1, true) then return n end
    end
end

local RECIPE_CLASS = 9

local function AutoDecide(f)
    if f.fake or f.chosen or f.autoDone then return true end
    if not (db.autoPass or db.autoGreed or db.autoRecipe) then return true end
    local link = f.link
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local name, _, _, _, _, _, subType, _, _, _, sell, classID, _, bindType = get(link)
    if not name then return false end
    f.autoDone = true
    if db.autoRecipe and classID == RECIPE_CLASS and f.canNeed ~= false then
        local prof = MyProfessionFor(subType)
        if prof then
            local known = RecipeKnown(f)
            if known == nil then
                f.autoDone = nil
                return false
            end
            if known == false then
                Choose(f, KIND.need, true)
                print("|cffffd100BonusRoll Plus|r: " .. string.format(L.AUTO_RECIPE_MSG, link, prof))
                return true
            end
        end
    end
    if db.autoPass then
        local delta = UpgradeDelta(link, (ItemMeta(link)))
        if delta and delta <= -(tonumber(db.autoPassMin) or 10) then
            Choose(f, KIND.pass, true)
            print("|cffffd100BonusRoll Plus|r: " .. string.format(L.AUTO_PASS_MSG, link, -delta))
            return true
        end
    end
    if db.autoGreed and bindType == 2 and f.canGreed ~= false then
        local value = TsmValue("DBMarket", ItemID(link)) or (type(sell) == "number" and sell) or nil
        local limit = (tonumber(db.autoGreedGold) or 5) * 10000
        if value and value < limit then
            Choose(f, KIND.greed, true)
            print("|cffffd100BonusRoll Plus|r: " .. string.format(L.AUTO_GREED_MSG, link, tonumber(db.autoGreedGold) or 5))
            return true
        end
    end
    return true
end

function ns.IsWished(id)
    return id and db and db.wishlist and db.wishlist[id] and true or false
end

local function ApplyWish(f)
    if f.wishDone or not f.itemID or not ns.IsWished(f.itemID) then return end
    f.wishDone = true
    if f.bind then f.bind:SetText("|cffffd100★ " .. L.WISH_TAG .. "|r") end
    if db.wishNotice and not f.fake then
        ns.PlayWinSound(db.wishSound)
        print("|cffffd100BonusRoll Plus|r: " .. string.format(L.WISH_MSG, f.link or f.itemName or "?"))
    end
end

function ns.ToggleWish(link)
    local id = ItemID(link)
    if not id then return end
    db.wishlist = db.wishlist or {}
    if db.wishlist[id] then
        db.wishlist[id] = nil
        print("|cffffd100BonusRoll Plus|r: " .. string.format(L.WISH_REMOVED, link))
    else
        db.wishlist[id] = true
        print("|cffffd100BonusRoll Plus|r: " .. string.format(L.WISH_ADDED, link))
    end
    for _, f in ipairs(active) do
        if f.itemID == id and not f.fake then f.wishDone = nil end
    end
end

local function OnStartRoll(rollID, rollTime)
    for _, delay in ipairs({ 0, 0.2, 0.6, 1.5 }) do C_Timer.After(delay, HideBlizzard) end
    if not GetLootRollItemInfo then return end
    HideBlizzard()
    local texture, name, _, quality, bop, canNeed, canGreed, canDE, reasonNeed, reasonGreed, reasonDE = GetLootRollItemInfo(rollID)
    if not name then return end
    if db.sound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.READY_CHECK) or 8960) end
    local f = Acquire()
    local ok, err = pcall(Setup, f, {
        rollID = rollID, rollTime = rollTime, link = GetLootRollItemLink(rollID), texture = texture, name = name,
        quality = quality, bop = bop, canNeed = canNeed, canGreed = canGreed, canDE = canDE,
        reasonNeed = reasonNeed, reasonGreed = reasonGreed, reasonDE = reasonDE,
    })
    if not ok then
        f.pooled = nil
        Release(f)
        local handler = geterrorhandler and geterrorhandler()
        if handler then handler(err) end
        print("|cffff5555BonusRoll Plus|r: " .. tostring(err))
        return
    end
    ApplyWish(f)
    if f.hostBlizz then
        local token = f.token
        for _, delay in ipairs({ 0.1, 0.4, 1, 2.5 }) do
            C_Timer.After(delay, function()
                if f.token == token and f.hostBlizz then Layout() end
            end)
        end
    end
    C_Timer.After(0.6, function()
        if f.rollID == rollID and f.refreshTexts then f.refreshTexts() end
        if f.rollID == rollID and AutoDecide(f) == false then
            local token = f.token
            C_Timer.After(1.5, function()
                if f.token == token and f.rollID == rollID then AutoDecide(f) end
            end)
        end
    end)
end

local function OnCancelRoll(rollID)
    for _, f in ipairs(active) do
        if f.rollID == rollID and not f.fake then
            local hasWinner = false
            for _, e in pairs(f.entries or {}) do
                if e.won then hasWinner = true break end
            end
            if not f.chosen and not f.logged and db.logChoices then
                f.logged = true
                print("|cffffd100BonusRoll Plus|r: " .. string.format(L.LOG_TIMEOUT, f.link or f.itemName or "?"))
            end
            if hasWinner or f.closingSoon then
                -- the award already closes it a few seconds later
            elseif f.chosen or (f.entries and next(f.entries)) then
                -- the roll is over but the item has not been awarded yet: wait for the winner
                local wait = math.max(1, (f.deadline or 0) - GetTime())
                local token = f.token
                C_Timer.After(wait, function()
                    if f.token == token and not f.closingSoon then Release(f) end
                end)
            else
                Release(f)
            end
        end
    end
end

local FAKE_NAMES = { { "Brannlor", "need", 91 }, { "Mirelle", "need", 63 }, { "Tuk", "need", 41 }, { "Zandri", "greed", 88 }, { "Lyssa", "greed", 57 }, { "Orwen", "pass" } }

local function RunTest()
    HideBlizzard()
    for i = #active, 1, -1 do
        if active[i].fake then Release(active[i]) end
    end
    local slots = { 1, 3, 5, 7, 10, 15, 16 }
    local shown = 0
    for _, slot in ipairs(slots) do
        local link = GetInventoryItemLink("player", slot)
        if link and shown < 5 then
            local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
            local name, _, quality, _, _, _, _, _, _, tex = get(link)
            if name then
                shown = shown + 1
                local f = Acquire()
                Setup(f, { fake = true, rollTime = 90000, link = link, texture = tex, name = name, quality = quality, bop = true, canNeed = shown ~= 3, reasonNeed = shown == 3 and 1 or nil, canGreed = true, canDE = shown == 2 })
                for k, e in ipairs(FAKE_NAMES) do
                    C_Timer.After(1 + k * 1.2 + shown * 0.4, function()
                        if f.fake and f.entries then
                            AddEntry(f, e[1], e[2], e[3])
                            RefreshPanel(f)
                        end
                    end)
                end
            end
        end
    end
    if shown == 0 then
        print("|cffffd100BonusRoll Plus|r: " .. L.NO_ITEMS)
    end
    UpdateEndBtn()
end

function ns.TestActive()
    for _, a in ipairs(active) do if a.fake then return true end end
    return false
end

function ns.EndTest()
    for i = #active, 1, -1 do
        if active[i].fake then Release(active[i]) end
    end
end

function ns.ApplyTheme(id)
    if not THEME_BY_ID[id] then return end
    db.theme = id
    local hadTest = false
    for _, a in ipairs(active) do if a.fake then hadTest = true break end end
    if hadTest then RunTest() end
end

function ns.SetScale(v)
    db.scale = v
    stack:SetScale(v)
end

function ns.SetAlpha(v)
    db.alpha = v
    stack:SetAlpha(v)
end

function ns.SetMaxVisible(n)
    db.maxVisible = n
    Layout()
end

function ns.SetShowRolls(v)
    db.showRolls = v and true or false
    for _, f in ipairs(active) do f.panel:SetShown(PanelOn(f) and not f.queued) end
end

function ns.SetOption(key, v)
    db[key] = v and true or false
    for _, f in ipairs(active) do
        if f.refreshTexts then f.refreshTexts() end
    end
end

function ns.GetStats()
    local st = db.stats or {}
    local week, now = 0, time()
    for _, h in ipairs(db.history or {}) do
        if h.me and h.t and now - h.t <= 7 * 86400 then week = week + 1 end
    end
    return st.rolled or 0, st.won or 0, st.needWon or 0, st.greedWon or 0, week
end

function ns.GetHistoryLines(n)
    local lines = {}
    for _, entry in ipairs(ns.GetHistoryEntries(n or 30)) do lines[#lines + 1] = entry.text end
    return lines
end

local SOUND_DEFS = {
    { key = "epic", kit = "UI_EPICLOOT_TOAST", id = 44292, label = "SOUND_EPIC" },
    { key = "legendary", kit = "UI_LEGENDARY_LOOT_TOAST", id = 63971, label = "SOUND_LEGENDARY" },
    { key = "lesser", kit = "UI_LOOT_TOAST_LESSER_ITEM_WON", label = "SOUND_LESSER" },
    { key = "bonusend", kit = "UI_BONUS_LOOT_ROLL_END", label = "SOUND_BONUSEND" },
    { key = "bonusstart", kit = "UI_BONUS_LOOT_ROLL_START", label = "SOUND_BONUSSTART" },
    { key = "coin", kit = "LOOT_WINDOW_COIN_SOUND", id = 120, label = "SOUND_COIN" },
    { key = "boss", kit = "UI_RAID_BOSS_DEFEATED", label = "SOUND_BOSS" },
    { key = "levelup", kit = "LEVELUP", id = 888, label = "SOUND_LEVELUP" },
    { key = "quest", kit = "IG_QUEST_LIST_COMPLETE", id = 878, label = "SOUND_QUEST" },
    { key = "raidwarning", kit = "RAID_WARNING", id = 8959, label = "SOUND_RAIDWARNING" },
    { key = "ready", kit = "READY_CHECK", id = 8960, label = "SOUND_READY" },
    { key = "alarm", kit = "ALARM_CLOCK_WARNING_3", id = 12867, label = "SOUND_ALARM" },
    { key = "ping", kit = "MAP_PING", id = 3175, label = "SOUND_PING" },
}

ns.WIN_SOUNDS = {}
for _, def in ipairs(SOUND_DEFS) do
    local id = (SOUNDKIT and SOUNDKIT[def.kit]) or def.id
    if id then ns.WIN_SOUNDS[#ns.WIN_SOUNDS + 1] = { key = def.key, id = id, label = def.label } end
end

function ns.PlayWinSound(key)
    key = key or (db and db.winSound) or "epic"
    for _, entry in ipairs(ns.WIN_SOUNDS) do
        if entry.key == key then
            pcall(PlaySound, entry.id, "Master")
            return
        end
    end
    if ns.WIN_SOUNDS[1] then pcall(PlaySound, ns.WIN_SOUNDS[1].id, "Master") end
end

local TAGGED = "^|cff%x%x%x%x%x%x%(%d+%)|r "

-- The level is kept on the name line by a hook on its SetText, so when the game or another addon rewrites the
-- line the level goes back in the same frame (no flicker). The tag is cleared with the tooltip.
local function FitWidth(tip, line)
    if not (tip.GetWidth and tip.SetWidth and line.GetStringWidth) then return end
    local need = line:GetStringWidth() + 22
    if tip:GetWidth() + 0.5 < need then tip:SetWidth(need) end
end

local function TagTooltipName(tip, ilvl, quality)
    local line = tip.TextLeft1 or _G[(tip:GetName() or "") .. "TextLeft1"]
    if not (line and line.GetText and line.SetText) then return end
    local r, g, b = QualityColor(quality)
    tip.brpTag = LevelTag(ilvl, r, g, b, "")
    if not tip.brpHooked and hooksecurefunc then
        tip.brpHooked = true
        hooksecurefunc(line, "SetText", function(self, text)
            if self.brpBusy or not tip.brpTag or type(text) ~= "string" or text == "" or text:find(TAGGED) then return end
            self.brpBusy = true
            self:SetText(tip.brpTag .. " " .. text)
            self.brpBusy = false
        end)
        if tip.HookScript then
            tip:HookScript("OnTooltipCleared", function() tip.brpTag = nil end)
            tip:HookScript("OnHide", function() tip.brpTag = nil end)
        end
    end
    local text = line:GetText()
    if type(text) == "string" and text ~= "" and not text:find(TAGGED) then
        line.brpBusy = true
        line:SetText(tip.brpTag .. " " .. text)
        line.brpBusy = false
    end
    FitWidth(tip, line)
end

local function TooltipLevel(tip, data)
    if not db or not tip or not tip.GetName then return end
    local link = type(data) == "table" and (data.hyperlink or (data.id and ("item:" .. data.id)))
    if not link then return end
    if not IsGear(link) then return end
    local ilvl = ItemMeta(link)
    if not ilvl then return end
    local quality = C_Item and C_Item.GetItemInfo and select(3, C_Item.GetItemInfo(link))
    if db.tipIlvl then
        TagTooltipName(tip, ilvl, quality)
    else
        tip.brpTag = nil
    end
    if tip.brpData == data then return end
    tip.brpData = data
    local added
    if ns.IsWished(ItemID(link)) then
        tip:AddLine("|cffffd100★ " .. L.WISH_TIP .. "|r")
        added = true
    end
    if db.tipDelta then
        local delta = UpgradeDelta(link, ilvl)
        if delta then
            tip:AddLine(string.format(L.TIP_DELTA_LINE, DeltaText(delta)))
            added = true
        end
    end
    if db.tipValue then
        local id = ItemID(link)
        local auction, destroy = TsmValue("DBMarket", id), TsmValue("Destroy", id)
        local parts = {}
        if auction then parts[#parts + 1] = Tag("Interface\\MINIMAP\\TRACKING\\Auctioneer", 12, -1) .. " " .. FormatMoney(auction) end
        if destroy then parts[#parts + 1] = Tag("Interface\\Buttons\\UI-GroupLoot-DE-Up", 12, -1) .. " " .. FormatMoney(destroy) end
        if #parts > 0 then
            tip:AddLine(L.TIP_VALUE_LINE .. ": " .. table.concat(parts, "   "), 1, 1, 1)
            added = true
        end
    end
end

local CHAT_EVENTS = { "CHAT_MSG_LOOT", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER",
    "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_CHANNEL" }

local function ChatLevel(_, _, msg, ...)
    if not (db and db.chatIlvl) or type(msg) ~= "string" then return false end
    local ok, out = pcall(string.gsub, msg, "|H(item:[^|]*)|h%[(.-)%]|h", function(l, name)
        if name:find("^%(%d+%)") then return nil end
        if not IsGear(l) then return nil end
        local ilvl = ItemMeta(l)
        if not ilvl then
            local id = tonumber(l:match("item:(%d+)"))
            if id and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
            return nil
        end
        return "|H" .. l .. "|h[(" .. ilvl .. ") " .. name .. "]|h"
    end)
    if not ok then return false end
    return false, out, ...
end

local function HookChat()
    if ns.chatHooked or not ChatFrame_AddMessageEventFilter then return end
    ns.chatHooked = true
    for _, ev in ipairs(CHAT_EVENTS) do ChatFrame_AddMessageEventFilter(ev, ChatLevel) end
end

local function HookTooltips()
    if ns.tipHooked then return end
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        ns.tipHooked = true
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tip, data)
            pcall(TooltipLevel, tip, data)
        end)
    end
end

function ns.SetCloseDelay(v)
    db.closeDelay = v
end

local function ApplyWonToast()
    local af = _G.AlertFrame
    if not (af and af.RegisterEvent) then return end
    for _, e in ipairs({ "SHOW_LOOT_TOAST", "LOOT_ITEM_ROLL_WON" }) do
        pcall(db.hideWon and af.UnregisterEvent or af.RegisterEvent, af, e)
    end
end
ns.ApplyWonToast = ApplyWonToast

function ns.SetValue(key, v)
    db[key] = v
    if key == "hideWon" then ApplyWonToast() end
    if key == "useBlizzard" then
        if v then ShowBlizzard() else HideBlizzard() end
        for _, f in ipairs(active) do
            if not f.fake then
                f.hostBlizz = v and true or nil
                if not v then
                    f:SetAlpha(1)
                    f:Show()
                end
            end
        end
    end
    if key == "fontScale" then
        for _, f in ipairs(active) do ApplyFontScale(f) end
        for _, pool in pairs(pools) do
            for _, f in ipairs(pool) do ApplyFontScale(f) end
        end
    end
    Layout()
end

function ns.SetCompact(v)
    db.compact = v and true or false
    Layout()
end

function ns.SetShowUpgrade(v)
    db.showUpgrade = v and true or false
    for _, f in ipairs(active) do
        if f.refreshTexts then f.refreshTexts() end
    end
end

function ns.SetPosition(x, y)
    db.x, db.y = x, y
    anchor:ClearAllPoints()
    if x and y then
        anchor:SetPoint("BOTTOM", UIParent, "BOTTOM", x, y)
    else
        anchor:SetPoint("BOTTOM", UIParent, "BOTTOM", -100, 190)
    end
end

local function HistoryItem(h)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local link = h.link
    if get and (h.link or h.id) then
        local ok, name, fresh = pcall(get, h.link or h.id)
        if ok and name and type(fresh) == "string" then link = fresh end
    end
    local ilvl = h.ilvl
    if link and C_Item and C_Item.GetDetailedItemLevelInfo then
        local detailed = C_Item.GetDetailedItemLevelInfo(link)
        if detailed and detailed > 0 then ilvl = detailed end
    end
    return link, ilvl
end

function ns.RefreshNames()
    for _, f in ipairs(active) do RefreshPanel(f) end
end

function ns.GetHistoryEntries(n, minQuality, mineOnly, query)
    local out, list, picked = {}, db.history or {}, {}
    query = type(query) == "string" and query ~= "" and query:lower() or nil
    for i = #list, 1, -1 do
        if #picked >= (n or 30) then break end
        local h = list[i]
        if (not minQuality or minQuality <= 0 or (h.q or 0) >= minQuality) and (not mineOnly or h.me) then
            local link, ilvl = HistoryItem(h)
            local boss = h.boss or L.HISTORY_OTHER
            local hay = ((link and link:match("%[(.-)%]")) or "") .. " " .. tostring(h.full or h.winner) .. " " .. boss
            if not query or hay:lower():find(query, 1, true) then
                picked[#picked + 1] = { h = h, link = link, ilvl = ilvl, boss = boss }
            end
        end
    end
    local lastBoss
    for _, p in ipairs(picked) do
        local h = p.h
        if p.boss ~= lastBoss then
            lastBoss = p.boss
            out[#out + 1] = { header = true, text = "|cffffd100" .. p.boss .. "|r" }
        end
        local shown = DisplayName(h.winner, h.full)
        local who = h.me and ("|cff40ff40" .. shown .. "|r") or shown
        local level = IsGear(p.link) and LevelTag(p.ilvl, QualityColor(h.q)) or ""
        local roll = h.value and (" (" .. h.value .. ")") or ""
        out[#out + 1] = {
            link = p.link,
            text = string.format("%s  %s%s  >  %s%s", date("%d/%m %H:%M", h.t), p.link or "?", level, who, roll),
        }
    end
    return out
end

function ns.GetHistoryPlain(minQuality, mineOnly, query)
    local lines = {}
    for _, entry in ipairs(ns.GetHistoryEntries(100, minQuality, mineOnly, query)) do
        local text = entry.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|H.-|h(.-)|h", "%1")
        lines[#lines + 1] = text
    end
    return table.concat(lines, "\n")
end

function ns.GetSession()
    local count, total = 0, 0
    local since = db.sessionStart or 0
    for _, h in ipairs(db.history or {}) do
        if h.me and h.t and h.t >= since then
            count = count + 1
            total = total + (h.price or 0)
        end
    end
    return count, total
end

function ns.FormatMoney(copper)
    return FormatMoney(copper or 0)
end

function ns.PrintHistory(n)
    print("|cffffd100BonusRoll Plus|r: " .. L.HISTORY_TITLE)
    local entries = ns.GetHistoryEntries(n or 10)
    if #entries == 0 then
        print(L.HISTORY_EMPTY)
        return
    end
    for i = #entries, 1, -1 do print(entries[i].text) end
end

function ns.ClearHistory()
    if db.history then wipe(db.history) end
    print("|cffffd100BonusRoll Plus|r: " .. L.HISTORY_CLEARED)
end

function ns.ResetPosition()
    db.x, db.y = nil, nil
    anchor:ClearAllPoints()
    anchor:SetPoint("BOTTOM", UIParent, "BOTTOM", -100, 190)
end

function ns.RunTest() RunTest() end
function ns.GetDB() return db end
function ns.GetDefaults() return DEFAULTS end
ns.ThemeList = THEMES

function ns.BuildPreview(T, parent)
    local f = BuildGeneric(T)
    f:SetParent(parent)
    f:SetFrameStrata(parent:GetFrameStrata())
    f:SetScript("OnDragStart", nil)
    f:SetScript("OnUpdate", nil)
    f:EnableMouse(false)
    f.lock:Hide()
    f.iconHit:EnableMouse(false)
    f.panel:Hide()
    local r, g, b = QualityColor(3)
    f.applyQuality(r, g, b, 3)
    local tex = GetInventoryItemTexture and GetInventoryItemTexture("player", 5)
    f.icon:SetTexture(tex or "Interface\\Icons\\INV_Misc_QuestionMark")
    local slot = INVTYPE_CHEST or "Chest"
    local sub = C_Item and C_Item.GetItemSubClassInfo and C_Item.GetItemSubClassInfo(4, 3)
    f.name:SetText(LevelTag(27, r, g, b, "") .. " " .. L.SAMPLE_ITEM)
    f.piece:SetText(sub and (slot .. " · " .. sub) or slot)
    if f.bind then f.bind:SetText(ITEM_BIND_ON_PICKUP or "") end
    for _, btn in ipairs(f.buttons) do
        btn:EnableMouse(false)
        btn:Paint(true)
        btn:Mark(btn.kind.key == "need")
    end
    if f.setFrac then f.setFrac(0.65) end
    return f
end

local PREFIX = "BRPLUS"

local function ParseVersion(v)
    local a, b, c = tostring(v or ""):match("^(%d+)%.(%d+)%.(%d+)$")
    if not a then return end
    return tonumber(a) * 1000000 + tonumber(b) * 1000 + tonumber(c)
end

local function MyVersion()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    return get and get(ADDON, "Version") or "0.0.0"
end

local warnedFor = 0

local function CheckVersion(remote)
    local mine, theirs = ParseVersion(MyVersion()), ParseVersion(remote)
    if not mine or not theirs or theirs <= mine or theirs <= warnedFor then return end
    warnedFor = theirs
    print("|cffffd100BonusRoll Plus|r: " .. string.format(L.VERSION_OUTDATED, MyVersion(), remote))
end

local lastAnnounce = -100

local function Announce()
    local send = C_ChatInfo and C_ChatInfo.SendAddonMessage
    if not send then return end
    local now = GetTime()
    if now - lastAnnounce < 20 then return end
    lastAnnounce = now
    local msg = "V:" .. MyVersion()
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
        send(PREFIX, msg, "INSTANCE_CHAT")
    elseif IsInRaid and IsInRaid() then
        send(PREFIX, msg, "RAID")
    elseif IsInGroup and IsInGroup() then
        send(PREFIX, msg, "PARTY")
    end
    if IsInGuild and IsInGuild() then send(PREFIX, msg, "GUILD") end
end

local function OnAddonMessage(prefix, text, _, sender)
    if prefix ~= PREFIX or type(text) ~= "string" then return end
    if ShortName(sender) == ShortName(UnitName("player")) then return end
    local remote = text:match("^V:(%d+%.%d+%.%d+)$")
    if remote then CheckVersion(remote) end
end

function ns.SetLocked(v)
    db.locked = v and true or false
    for _, f in ipairs(active) do f.lock:Refresh() end
end

local function Slash(msg)
    local cmd, arg = (msg or ""):match("^(%S*)%s*(.-)$")
    cmd = cmd:lower()
    if cmd == "test" then
        RunTest()
    elseif cmd == "scale" then
        local v = tonumber(arg)
        if v and v >= 0.5 and v <= 1.5 then
            db.scale = v
            stack:SetScale(v)
        else
            print("|cffffd100BonusRoll Plus|r: " .. L.SCALE_USAGE)
        end
    elseif cmd == "wish" then
        local id = ItemID(arg)
        if id then
            ns.ToggleWish(arg)
        else
            local n = 0
            for wid in pairs(db.wishlist or {}) do
                n = n + 1
                local name, link = (C_Item and C_Item.GetItemInfo or GetItemInfo)(wid)
                print("|cffffd100BonusRoll Plus|r: ★ " .. (link or name or ("item:" .. wid)))
            end
            print("|cffffd100BonusRoll Plus|r: " .. string.format(L.WISH_LIST, n))
        end
    elseif cmd == "rolls" then
        db.showRolls = not db.showRolls
        for _, f in ipairs(active) do f.panel:SetShown(PanelOn(f) and not f.queued) end
    elseif cmd == "open" or cmd == "options" or cmd == "settings" then
        if ns.OpenSettings then ns.OpenSettings() end
    elseif cmd == "debug" then
        debugOn = not debugOn
        print("|cffffd100BonusRoll Plus|r: debug " .. (debugOn and "ON" or "OFF"))
    elseif cmd == "history" then
        if arg:lower() == "clear" then ns.ClearHistory() else ns.PrintHistory(tonumber(arg) or 10) end
    elseif cmd == "version" then
        print("|cffffd100BonusRoll Plus|r: " .. MyVersion())
    elseif cmd == "lock" then
        ns.SetLocked(not db.locked)
        print("|cffffd100BonusRoll Plus|r: " .. (db.locked and L.LOCKED_TIP or L.UNLOCKED_TIP))
    elseif cmd == "reset" then
        ns.ResetPosition()
    else
        print("|cffffd100BonusRoll Plus|r: " .. L.HELP)
    end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function(self, event, a, b, c, d, e)
    if event == "ADDON_LOADED" and a == ADDON then
        BonusRollPlusDB = BonusRollPlusDB or {}
        db = BonusRollPlusDB
        db.history = db.history or {}
        db.profiles = db.profiles or {}
        db.charProfile = db.charProfile or {}
        db.contentProfile = db.contentProfile or {}
        db.specProfile = db.specProfile or {}
        db.stats = db.stats or { rolled = 0, won = 0, needWon = 0, greedWon = 0 }
        if db.v ~= DEFAULTS.v then
            db.scale = DEFAULTS.scale
            db.style = nil
            db.v = DEFAULTS.v
        end
        for k, v in pairs(DEFAULTS) do
            if db[k] == nil then db[k] = v end
        end
        anchor = CreateFrame("Frame", "BonusRollPlusAnchor", UIParent)
        anchor:SetSize(FRAME_W, 1)
        anchor:SetMovable(true)
        anchor:SetClampedToScreen(true)
        if db.x and db.y then
            anchor:SetPoint("BOTTOM", UIParent, "BOTTOM", db.x, db.y)
        else
            anchor:SetPoint("BOTTOM", UIParent, "BOTTOM", -100, 190)
        end
        stack = CreateFrame("Frame", nil, anchor)
        stack:SetSize(FRAME_W, 1)
        stack:SetPoint("BOTTOM", anchor, "BOTTOM", 0, 0)
        stack:SetScale(db.scale)
        stack:SetAlpha(db.alpha)
        self:UnregisterEvent("ADDON_LOADED")
        self:RegisterEvent("START_LOOT_ROLL")
        self:RegisterEvent("CANCEL_LOOT_ROLL")
        self:RegisterEvent("CHAT_MSG_LOOT")
        pcall(self.RegisterEvent, self, "ENCOUNTER_END")
        pcall(self.RegisterEvent, self, "PLAYER_SPECIALIZATION_CHANGED")
        pcall(self.RegisterEvent, self, "ACTIVE_TALENT_GROUP_CHANGED")
        self:RegisterEvent("PLAYER_LOGIN")
        self:RegisterEvent("PLAYER_ENTERING_WORLD")
        self:RegisterEvent("GROUP_ROSTER_UPDATE")
        self:RegisterEvent("CHAT_MSG_ADDON")
        if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(PREFIX) end
        SLASH_BONUSROLLPLUS1 = "/br"
        SLASH_BONUSROLLPLUS2 = "/bonusroll"
        SlashCmdList.BONUSROLLPLUS = Slash
    elseif event == "PLAYER_LOGIN" then
        HideBlizzard()
        ApplyWonToast()
        HookTooltips()
        HookChat()
        db.sessionStart = time()
        if ns.Profiles then ns.Profiles.AutoLoad() end
    elseif event == "START_LOOT_ROLL" then
        OnStartRoll(a, b)
    elseif event == "CANCEL_LOOT_ROLL" then
        OnCancelRoll(a)
    elseif event == "ENCOUNTER_END" then
        if e == 1 and type(b) == "string" and db then db.lastBoss = { name = b, t = time() } end
    elseif event == "CHAT_MSG_LOOT" then
        OnLootMessage(a)
    elseif event == "PLAYER_SPECIALIZATION_CHANGED" or event == "ACTIVE_TALENT_GROUP_CHANGED" then
        C_Timer.After(1, function()
            if ns.Profiles then ns.Profiles.AutoLoad() end
        end)
    elseif event == "CHAT_MSG_ADDON" then
        OnAddonMessage(a, b, c, d)
    elseif event == "PLAYER_ENTERING_WORLD" then
        C_Timer.After(2, function()
            if ns.Profiles then ns.Profiles.OnContentChange() end
        end)
        C_Timer.After(10, Announce)
    elseif event == "GROUP_ROSTER_UPDATE" then
        C_Timer.After(3, Announce)
    end
end)

ns.Compile = Compile
ns.Match = Match
ns.Parse = Parse
ns.Themes = THEMES
ns.ParseVersion = ParseVersion
ns.CheckVersion = CheckVersion
ns.MyVersion = MyVersion
