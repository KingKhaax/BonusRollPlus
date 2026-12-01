local ADDON, ns = ...

local F_FRIZ = "Fonts\\FRIZQT__.TTF"
local F_MORPH = "Fonts\\MORPHEUS.TTF"
local F_ARIAL = "Fonts\\ARIALN.TTF"

local function Cells(layout)
    local c, h, timerY, bindY = {}, 250, 208, 226
    if layout == "grid" then
        c = { { 18, 96, 126, 44 }, { 156, 96, 126, 44 }, { 18, 148, 126, 44 }, { 156, 148, 126, 44 } }
    elseif layout == "split" then
        c = { { 18, 92, 126, 60 }, { 156, 92, 126, 60 }, { 18, 160, 126, 32 }, { 156, 160, 126, 32 } }
    elseif layout == "row" then
        c = { { 18, 94, 60, 62 }, { 86, 94, 60, 62 }, { 154, 94, 60, 62 }, { 222, 94, 60, 62 } }
        h, timerY, bindY = 214, 176, 192
    elseif layout == "stack" then
        c = { { 18, 92, 264, 28 }, { 18, 123, 264, 28 }, { 18, 154, 264, 28 }, { 18, 185, 264, 28 } }
        h, timerY, bindY = 262, 226, 242
    elseif layout == "ring" then
        c = { { 27, 94, 48, 48 }, { 93, 94, 48, 48 }, { 159, 94, 48, 48 }, { 225, 94, 48, 48 } }
        h, timerY, bindY = 220, 182, 198
    else
        c = { { 18, 94, 60, 44 }, { 86, 94, 60, 44 }, { 154, 94, 60, 44 }, { 222, 94, 60, 44 } }
        h, timerY, bindY = 198, 160, 176
    end
    return c, h, timerY, bindY
end

local function Make(id, title, titleES, p)
    local cells, h, timerY, bindY = Cells(p.layout)
    local ops = {
        { op = "rect", c = p.bg, a = p.bgA or 1 },
        { op = "grad", w = 300, h = 90, dir = "VERTICAL", c1 = "#FFFFFF", a1 = 0, c2 = p.shineC or "#FFFFFF", a2 = p.shine or 0.1 },
        { op = "outline", w = 300, h = h, th = p.bth or 1, c = p.border, a = p.borderA or 1 },
    }
    if p.orn then
        for _, o in ipairs(p.orn(300, h)) do ops[#ops + 1] = o end
    end
    local label, labelSize = "inside", 13
    if p.layout == "row" then label, labelSize = "stack", 9
    elseif p.layout == "ring" then label, labelSize = "below", 10
    elseif p.layout == "rail" then label = "none" end
    local fill = {}
    for _, k in ipairs({ "need", "greed", "de", "pass" }) do fill[k] = p.bfill end
    local btn = {
        shape = p.layout == "ring" and "circle" or "rect", label = label, iconSize = p.layout == "ring" and 26 or 24,
        labelFont = p.font, labelSize = labelSize, ink = p.ink, upper = p.upper,
        cells = cells, fill = fill, fillA = p.bfa, border = p.bborder, borderA = p.bba, th = p.layout == "ring" and 2 or (p.bbth or 1),
        sel = p.sel, selA = p.sela, selInk = p.selInk, shade = p.shade,
    }
    local timer
    if p.blocks then
        timer = { kind = "blocks", x = 18, y = timerY, w = 264, h = 6, n = 22, gap = 3, fill = p.bar, dim = p.track }
    else
        timer = { kind = "bar", x = 18, y = timerY, w = 264, h = 6, fill = p.bar, track = p.track, trackA = p.tracka or 0.4, spark = p.spark }
    end
    return {
        id = id, title = title, titleES = titleES, w = 300, h = h, ops = ops,
        icon = { x = 18, y = 18, size = 56, ring = 2, bgA = 0.4 },
        name = { x = 86, y = 20, w = 196, font = p.font, size = p.nameSize or 16, color = "q", flags = "OUTLINE", lines = 2, upper = p.upper },
        piece = { x = 86, y = 58, w = 196, font = p.font, size = 12, color = p.sub },
        bind = { x = 18, y = bindY, w = 264, font = p.font, size = 11, color = p.sub },
        btn = btn, timer = timer,
        panel = { style = "flat", bg = p.bg, bgA = 0.88, border = p.border, borderA = p.borderA or 1, th = 1, ink = p.ink, hi = p.sel, title = p.sub, titleBg = p.border, titleBgA = 0.16, font = p.font, dx = 8, y = 0 },
    }
end

local D = {}
local function Add(...) D[#D + 1] = Make(...) end

Add("parchment", "Arcane Parchment", "Pergamino arcano", {
    layout = "grid", font = F_MORPH, bg = "#D4BC88", border = "#6B4A1D", bth = 2, ink = "#2B1A07", sub = "#5A3F17",
    bfill = "#6B4A1D", bfa = 0.14, bborder = "#8A6A30", bba = 0.9, sel = "#7A2E1C", sela = 0.92, selInk = "#FFE7B8",
    bar = "#7A2E1C", track = "#3C280A", tracka = 0.3, shine = 0.22,
    orn = function(w, h) return { { op = "outline", x = 5, y = 5, w = w - 10, h = h - 10, th = 1, c = "#6B4A1D", a = 0.6 } } end,
})
Add("forge", "Steel Forge", "Forja de acero", {
    layout = "split", font = F_ARIAL, bg = "#2E3036", border = "#6C7078", bth = 2, ink = "#E8E8EC", sub = "#B6BAC2", upper = true,
    bfill = "#454851", bfa = 0.9, bborder = "#555A63", bba = 1, sel = "#D9731C", sela = 0.88, selInk = "#FFFFFF",
    bar = "#FF8A2A", track = "#14161A", tracka = 0.9, shine = 0.08,
    orn = function(w, h) return {
        { op = "outline", x = 3, y = 3, w = w - 6, h = h - 6, th = 1, c = "#555A63", a = 1 },
        { op = "circle", x = 9, y = 9, size = 7, c = "#B6BAC2", a = 0.95 }, { op = "circle", x = w - 9, y = 9, size = 7, c = "#B6BAC2", a = 0.95 },
        { op = "circle", x = 9, y = h - 9, size = 7, c = "#B6BAC2", a = 0.95 }, { op = "circle", x = w - 9, y = h - 9, size = 7, c = "#B6BAC2", a = 0.95 },
    } end,
})
Add("void", "Violet Void", "Vacío violeta", {
    layout = "row", font = F_FRIZ, bg = "#1A0A38", border = "#8F4BFF", borderA = 0.9, ink = "#FFFFFF", sub = "#CBB2FF",
    bfill = "#8F4BFF", bfa = 0.14, bborder = "#B478FF", bba = 0.45, sel = "#8F4BFF", sela = 0.85, selInk = "#FFFFFF",
    bar = "#A45CFF", track = "#8F4BFF", tracka = 0.2, shine = 0.06, spark = true,
})
Add("goldchest", "Gold Chest", "Cofre dorado", {
    layout = "split", font = F_MORPH, bg = "#2A1D0B", border = "#E3B341", bth = 2, ink = "#F4E3B0", sub = "#E8CF8F",
    bfill = "#E3B341", bfa = 0.09, bborder = "#E3B341", bba = 0.45, sel = "#E3B341", sela = 0.88, selInk = "#2A1B02",
    bar = "#E3B341", track = "#000000", tracka = 0.5, shine = 0.07,
    orn = function(w, h) return { { op = "outline", x = 4, y = 4, w = w - 8, h = h - 8, th = 1, c = "#8A6513", a = 1 } } end,
})
Add("runestone", "Runic Stone", "Piedra rúnica", {
    layout = "grid", font = F_FRIZ, bg = "#3A3A3E", border = "#18181A", bth = 2, ink = "#E6E6EA", sub = "#B8B8BE",
    bfill = "#55555B", bfa = 0.9, bborder = "#1D1D20", bba = 1, bbth = 2, shade = true, sel = "#2FB2D6", sela = 0.6, selInk = "#D9FBFF",
    bar = "#2FB2D6", track = "#17171A", tracka = 0.9, shine = 0.08,
    orn = function(w, h) return { { op = "grain", n = 140, c = "#FFFFFF", a = 0.035 } } end,
})
Add("frost", "Frost", "Escarcha", {
    layout = "ring", font = F_FRIZ, bg = "#2D5A92", bgA = 0.88, border = "#D6F1FF", borderA = 0.85, ink = "#FFFFFF", sub = "#DDF3FF",
    bfill = "#FFFFFF", bfa = 0.2, bborder = "#FFFFFF", bba = 0.6, sel = "#E9F9FF", sela = 0.9, selInk = "#FFFFFF",
    bar = "#E9F9FF", track = "#FFFFFF", tracka = 0.25, shine = 0.22,
})
Add("minimal", "Dark Minimal", "Minimal oscuro", {
    layout = "row", font = F_ARIAL, bg = "#0E0E12", bgA = 0.94, border = "#2A2A33", ink = "#FFFFFF", sub = "#8A8A96",
    bfill = "#FFFFFF", bfa = 0.03, bborder = "#2A2A33", bba = 1, sel = "#FFFFFF", sela = 0.14, selInk = "#FFFFFF",
    bar = "#FFFFFF", track = "#2A2A33", tracka = 1, shine = 0,
})
Add("alliance", "Alliance", "Alianza", {
    layout = "split", font = F_MORPH, bg = "#122A5C", border = "#E6C35A", bth = 2, ink = "#EEF3FF", sub = "#C8D6FF",
    bfill = "#FFFFFF", bfa = 0.08, bborder = "#E6C35A", bba = 0.5, sel = "#F0D067", sela = 0.92, selInk = "#10224A",
    bar = "#E6C35A", track = "#000000", tracka = 0.5, shine = 0.1,
    orn = function(w, h) return {
        { op = "outline", x = 4, y = 4, w = w - 8, h = h - 8, th = 1, c = "#E6C35A", a = 0.4 },
        { op = "rect", x = 120, y = 0, w = 60, h = 3, c = "#E6C35A", a = 1 },
    } end,
})
Add("horde", "Horde", "Horda", {
    layout = "stack", font = F_ARIAL, bg = "#1C0A0A", border = "#7A1313", ink = "#FFE6D8", sub = "#D9A88F", upper = true,
    bfill = "#FFFFFF", bfa = 0.04, bborder = "#4A1A1A", bba = 1, sel = "#B81D1D", sela = 0.92, selInk = "#FFFFFF",
    bar = "#FF6B3D", track = "#000000", tracka = 0.5, shine = 0.04,
    orn = function(w, h) return { { op = "rect", x = 0, y = 0, w = 6, h = h, c = "#B81D1D", a = 1 }, { op = "rect", x = w - 6, y = 0, w = 6, h = h, c = "#B81D1D", a = 1 } } end,
})

local function MakeRow(id, title, titleES, p)
    local W, H = 452, 72
    local ops = {
        { op = "rect", c = p.bg, a = p.bgA or 1 },
        { op = "grad", w = W, h = 34, dir = "VERTICAL", c1 = "#FFFFFF", a1 = 0, c2 = p.shineC or "#FFFFFF", a2 = p.shine or 0.06 },
        { op = "outline", w = W, h = H, th = p.bth or 1, c = p.border, a = p.borderA or 1 },
    }
    if p.orn then
        for _, o in ipairs(p.orn(W, H)) do ops[#ops + 1] = o end
    end
    local fill = {}
    for _, k in ipairs({ "need", "greed", "de", "pass" }) do fill[k] = p.bfill end
    local btn = {
        shape = p.round and "circle" or "rect", label = "none", iconSize = 20, count = true, countSize = 11,
        labelFont = p.font, ink = p.ink, upper = p.upper,
        cells = { { 292, 24, 34, 38 }, { 332, 24, 34, 38 }, { 372, 24, 34, 38 }, { 412, 24, 34, 38 } },
        fill = fill, fillA = p.bfa, border = p.bborder, borderA = p.bba, th = p.round and 2 or 1,
        sel = p.sel, selA = p.sela, selInk = p.selInk,
    }
    local timer
    if p.blocks then
        timer = { kind = "blocks", x = 68, y = 48, w = 214, h = 6, n = 14, gap = 2, fill = p.bar, dim = p.track }
    else
        timer = { kind = "bar", x = 68, y = 48, w = 214, h = 6, fill = p.bar, track = p.track, trackA = p.tracka or 0.4, spark = p.spark }
    end
    return {
        id = id, title = title, titleES = titleES, w = W, h = H, ops = ops, list = true,
        icon = { x = 10, y = 11, size = 48, ring = 2, bgA = 0.4, badge = true },
        name = { x = 68, y = 8, w = 214, font = p.font, size = p.nameSize or 14, color = "q", flags = "OUTLINE", lines = 1, upper = p.upper, noIlvl = true },
        piece = { x = 68, y = 27, w = 214, font = p.font, size = 11, color = p.sub },
        bind = { x = 68, y = 57, w = 214, font = p.font, size = 10, color = p.sub },
        btn = btn, timer = timer,
        panel = { style = "flat", bg = p.bg, bgA = 0.88, border = p.border, borderA = p.borderA or 1, th = 1, ink = p.ink, hi = p.sel, title = p.sub, titleBg = p.border, titleBgA = 0.16, font = p.font, dx = 8, y = 0 },
    }
end

local function AddRow(...) D[#D + 1] = MakeRow(...) end

AddRow("rowglass", "Sober Glass", "Cristal sobrio", {
    font = F_ARIAL, bg = "#11151F", bgA = 0.86, border = "#FFFFFF", borderA = 0.14, ink = "#E9ECF1", sub = "#8B93A1",
    bfill = "#FFFFFF", bfa = 0.06, bborder = "#FFFFFF", bba = 0.14, sel = "#7AA7FF", sela = 0.5, selInk = "#FFFFFF",
    bar = "#7AA7FF", track = "#FFFFFF", tracka = 0.12, shine = 0.05,
})
AddRow("roweditorial", "Editorial", "Editorial", {
    font = F_MORPH, bg = "#F1EBDD", border = "#1B1713", bth = 2, ink = "#1B1713", sub = "#6B6256",
    bfill = "#1B1713", bfa = 0.08, bborder = "#1B1713", bba = 0.7, sel = "#B3261E", sela = 0.9, selInk = "#FFFFFF",
    bar = "#B3261E", track = "#1B1713", tracka = 0.2, shine = 0.2, nameSize = 15,
})
AddRow("rowgallery", "Gallery", "Galería", {
    font = F_MORPH, bg = "#0C0C0E", border = "#D6B26A", borderA = 0.55, ink = "#F1E7D0", sub = "#9A8C72",
    bfill = "#D6B26A", bfa = 0.06, bborder = "#D6B26A", bba = 0.3, sel = "#D6B26A", sela = 0.75, selInk = "#0C0C0E",
    bar = "#D6B26A", track = "#D6B26A", tracka = 0.15, shine = 0.03, nameSize = 15,
})
AddRow("rowforge", "Blacksmith", "Herrero", {
    font = F_ARIAL, bg = "#21150F", border = "#4A2C1A", bth = 2, ink = "#F3E4D3", sub = "#A58A72", upper = true,
    bfill = "#33201A", bfa = 0.9, bborder = "#5A3A28", bba = 1, sel = "#F08A3C", sela = 0.85, selInk = "#FFFFFF",
    bar = "#F08A3C", track = "#3A241A", blocks = true, shine = 0.04,
})
AddRow("rowposter", "Poster", "Póster", {
    font = F_ARIAL, bg = "#161616", border = "#2A2A2A", ink = "#FFFFFF", sub = "#9A9A9A", upper = true,
    bfill = "#2A2A2A", bfa = 0.9, bborder = "#2A2A2A", bba = 1, sel = "#FFD34D", sela = 0.95, selInk = "#000000",
    bar = "#FFD34D", track = "#2A2A2A", tracka = 1, shine = 0, nameSize = 15,
    orn = function(w, h) return { { op = "rect", x = 0, y = 0, w = 7, h = h, c = "#FFD34D", a = 1 } } end,
})
AddRow("rowparchment", "Gilded Scroll", "Pergamino dorado", {
    font = F_MORPH, bg = "#2A2016", border = "#8F6B2E", bth = 2, ink = "#F6E7C4", sub = "#B79A63",
    bfill = "#8F6B2E", bfa = 0.16, bborder = "#8F6B2E", bba = 0.7, sel = "#FFCF5A", sela = 0.85, selInk = "#2A1B02",
    bar = "#FFCF5A", track = "#000000", tracka = 0.55, shine = 0.08,
    orn = function(w, h) return { { op = "outline", x = 4, y = 4, w = w - 8, h = h - 8, th = 1, c = "#8F6B2E", a = 0.55 } } end,
})
AddRow("rowterminal", "Terminal", "Terminal", {
    font = F_ARIAL, bg = "#050805", border = "#1F3A1F", ink = "#BFFFC0", sub = "#5F8F61", upper = true,
    bfill = "#0A100A", bfa = 1, bborder = "#1F3A1F", bba = 1, sel = "#4DFF6A", sela = 0.35, selInk = "#BFFFC0",
    bar = "#4DFF6A", track = "#1F3A1F", blocks = true, shine = 0,
})
AddRow("rowneon", "Neon", "Neón", {
    font = F_ARIAL, bg = "#140A2A", bgA = 0.92, border = "#5A2DBD", ink = "#F1E8FF", sub = "#9A86C9", upper = true,
    bfill = "#5A2DBD", bfa = 0.2, bborder = "#8F5BFF", bba = 0.7, sel = "#35F0D0", sela = 0.4, selInk = "#F1E8FF",
    bar = "#35F0D0", track = "#5A2DBD", tracka = 0.25, spark = true, shine = 0.05,
})
AddRow("rowswiss", "Swiss", "Suizo", {
    font = F_ARIAL, bg = "#F7F7F5", border = "#D8D8D4", ink = "#111111", sub = "#777777",
    bfill = "#111111", bfa = 0.05, bborder = "#D8D8D4", bba = 1, sel = "#E3000B", sela = 0.9, selInk = "#FFFFFF",
    bar = "#E3000B", track = "#111111", tracka = 0.12, shine = 0, nameSize = 15,
})
AddRow("rowsoft", "Soft Glass", "Cristal suave", {
    font = F_FRIZ, bg = "#2B5A4A", bgA = 0.62, border = "#FFFFFF", borderA = 0.34, ink = "#FFFFFF", sub = "#DDF3EA", round = true,
    bfill = "#FFFFFF", bfa = 0.18, bborder = "#FFFFFF", bba = 0.5, sel = "#FFD479", sela = 0.8, selInk = "#FFFFFF",
    bar = "#FFD479", track = "#FFFFFF", tracka = 0.22, shine = 0.18,
})

ns.ThemeDefs = D
