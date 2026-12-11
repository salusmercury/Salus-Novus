--[[ Salus Novus -- RaidBuffs: the raid buffs on you and debuffs on your target.

Alex (2026-12-09): "Raid Buffs/Debuffs". One icon per tracked slot: full
colour with the time left in its center while it's up (the stack count
bottom-right where it stacks), greyed while it's missing. Debuff icons show
only while you have a target. Every slot is a check box on the settings
page (icon and name); the bar lays out horizontally or vertically, so many
icons per row or column.

His list (chat, 2026-12-09): totems are on the Alliance in Forever; minor
buffs in; world buffs out; Salvation out (not castable); Annihilator out;
Moonkin Aura in. Sunder and Expose Armor share one slot: Sunder's icon,
Expose's while Expose is up. The caster and tank debuffs are there to tick,
off to start.

Matched by spell ID, every rank from the client's spell data (db2
1.60.1.70425), never by name (Forever renamed some).

Campfire buffs: a camp's weaker "Boosted ..." buff takes a slot when the real
one is missing (a tiny campfire bottom-left). The addon aura API can't see
the boosts on Forever; Camping.lua reads them off Camp Benefits' tooltip
(ns.Camping.Buffs). Which boost fills which slot is our reading of the
spell text (Lute: armor/stats/resists = Mark of the Wild, ...), not Blizzard's
word: CAMP below, to correct.

In combat Forever hides aura data (Camping.lua, Alex 2026-10-03: the buff
list read 0 mid-fight); secret values the same. Then nothing is guessed: the
last reading plays back and counts down (a target changed meanwhile reads as
missing), and chat says so once. No secure buttons: it lays out any time.
Part of the Quality of Life module (and its own bar switch).
]]

local _, ns = ...

local C = {}
ns.RaidBuffs = C

C.SIZE_MIN, C.SIZE_MAX = 20, 64
C.TEXT_MIN, C.TEXT_MAX, C.TEXT_DEFAULT = 8, 30, 14
C.PER_MIN, C.PER_MAX = 1, 40
local GAP, Y = 2, -460
local POS = "raidBuffsPos"
local CAMPFIRE_SPELL = 818                -- Basic Campfire: the campfire mark's icon

local SUNDER = { 7386, 7405, 8380, 11596, 11597, 11971, 13444, 15502, 15572, 16145, 21081, 24317, 25051, 27991, 365663 }
local EXPOSE = { 8647, 8648, 8649, 8650, 8651, 8652, 11197, 11198 }

-- on = checked to start; camp = the camp line (Camping.LINES) whose boost
-- stands in; alt = a second aura sharing the slot (its icon shows when it's
-- the one up); altWins = the alt takes the slot when both are up.
C.TRACK = {
    -- buffs on you
    { key = "might",    label = "Blessing of Might",     unit = "player", on = true, ids = { 19740, 19834, 19835, 19836, 19837, 19838, 25291, 25782, 25916 } },
    { key = "kings",    label = "Blessing of Kings",     unit = "player", on = true, camp = "fishing", ids = { 20217, 25898, 1213408 } },
    { key = "motw",     label = "Mark of the Wild",      unit = "player", on = true, camp = "enchanting", ids = { 1126, 5232, 5234, 5286, 5287, 6756, 8907, 8908, 9884, 9885, 16878, 21849, 21850, 24752, 364163, 1291335, 1310503 } },
    { key = "fort",     label = "Power Word: Fortitude", unit = "player", on = true, camp = "firstaid", ids = { 1243, 1244, 1245, 2791, 10937, 10938, 10939, 10940, 13864, 21562, 21564, 23947, 23948, 450086 } },
    { key = "shout",    label = "Battle Shout",          unit = "player", on = true, camp = "mining", ids = { 5242, 6192, 6673, 9128, 11549, 11550, 11551, 24438, 25101, 25289, 26043, 26099, 27578 } },
    { key = "trueshot", label = "Trueshot Aura",         unit = "player", on = true, ids = { 19506, 20905, 20906, 1299346, 1299348 } },
    -- one shared crit slot; Leader of the Pack wins when both are up (Alex, 2026-12-09)
    { key = "lotp",     label = "Leader of the Pack / Moonkin Aura", unit = "player", on = true, camp = "skinning", ids = { 17007, 24932 }, alt = { 24907 } },
    { key = "wf",       label = "Windfury Totem",        unit = "player", on = true, ids = { 8512, 8515, 8516, 10608, 10609, 10610, 10612, 10613, 10614, 27621, 78159 } },
    { key = "soe",      label = "Strength of Earth",     unit = "player", on = true, camp = "blacksmithing", ids = { 8076, 8162, 8163, 10441, 25362 } },
    { key = "goa",      label = "Grace of Air",          unit = "player", on = true, ids = { 8836, 10626, 25360 } },
    { key = "spirit",   label = "Divine Spirit",         unit = "player", on = true, camp = "tailoring", ids = { 14752, 14818, 14819, 16875, 27681, 27841 } },
    { key = "shprot",   label = "Shadow Protection",     unit = "player", on = true, ids = { 976, 977, 1279, 7235, 7241, 7242, 7243, 7244, 10957, 10958, 16874, 17548, 27683 } },
    -- debuffs on your target
    { key = "armor",    label = "Sunder / Expose Armor", unit = "target", on = true, ids = SUNDER, alt = EXPOSE, altWins = true },
    { key = "ff",       label = "Faerie Fire",           unit = "target", on = true, ids = { 770, 778, 784, 1070, 6950, 9749, 9907, 13424, 13752, 16498, 20656, 21670, 1286041, 1288561, 1289452 } },
    { key = "cor",      label = "Curse of Recklessness", unit = "target", on = true, ids = { 704, 7658, 7659, 11717, 16231, 1225841 } },
    { key = "coe",      label = "Curse of the Elements", unit = "target", ids = { 11723, 11724, 402792, 440892, 1311676, 1311677, 1311680 } },
    { key = "cos",      label = "Curse of Shadow",       unit = "target", ids = { 402791 } },
    { key = "weaving",  label = "Shadow Weaving",        unit = "target", ids = { 15257, 15258, 17794 } },
    { key = "firevuln", label = "Fire Vulnerability",    unit = "target", ids = { 22959 } },
    { key = "wc",       label = "Winter's Chill",        unit = "target", ids = { 11180, 12579 } },
    { key = "spellvuln", label = "Spell Vulnerability",  unit = "target", ids = { 23605 } },
    { key = "demo",     label = "Demoralizing Shout",    unit = "target", ids = { 99, 1160, 1735, 6190, 9490, 9747, 9898, 10968, 11554, 11555, 11556, 13730, 15727, 15971, 16244, 19778, 20753, 23511, 27551, 27579 } },
    { key = "tclap",    label = "Thunder Clap",          unit = "target", ids = { 6343, 8198, 8204, 8205, 11580, 11581, 11582, 13532, 413589, 461810, 461826, 461827, 461828, 461829, 461830 } },
    { key = "jow",      label = "Judgement of Wisdom",   unit = "target", ids = { 20186, 20268, 20352, 20353, 20354, 20355, 25757, 25758 } },
    { key = "jol",      label = "Judgement of Light",    unit = "target", ids = { 20185, 20267, 20341, 20342, 20343, 20344, 20345, 20346, 25752, 25753, 28775 } },
    { key = "jotc",     label = "Judgement of the Crusader", unit = "target", ids = { 20188, 20300, 20301, 20302, 20303, 21183, 25942, 25943, 456496 } },
    { key = "mark",     label = "Hunter's Mark",         unit = "target", ids = { 1130, 14323, 14324, 14325, 1213268 } },
}

-- spell ID -> { track, alt = true when it's the slot's second aura }
local BY_ID = {}
for _, t in ipairs(C.TRACK) do
    for _, id in ipairs(t.ids) do BY_ID[id] = { t = t } end
    for _, id in ipairs(t.alt or {}) do BY_ID[id] = { t = t, alt = true } end
end
C.BY_ID = BY_ID

local function O() return ns.db and ns.db.raidBuffs end
local Num = function(v) return ns.Num(v) and v or nil end
local function Now() return (GetTime and GetTime()) or 0 end
local function InCombat()
    local ok, c = pcall(InCombatLockdown)
    return ok and c and true or false
end

function C.Enabled()
    local o = O()
    return ns.ModuleOn("qol") and not (o and o.enabled == false) and true or false
end

local function Bounded(v, lo, hi, def)
    v = tonumber(v)
    if not v or v ~= v then return def end
    return math.max(lo, math.min(hi, math.floor(v + 0.5)))
end
function C.Size() return Bounded(O() and O().size, C.SIZE_MIN, C.SIZE_MAX, 32) end
function C.TextSize() return Bounded(O() and O().textSize, C.TEXT_MIN, C.TEXT_MAX, C.TEXT_DEFAULT) end
function C.PerLine() return Bounded(O() and O().perLine, C.PER_MIN, C.PER_MAX, C.PER_MAX) end
function C.Vertical() return O() and O().layout == "vertical" or false end

--- A slot's check box: his choice, else the list's default.
function C.IsOn(key)
    local o = O()
    local s = nil
    if o and type(o.track) == "table" then s = o.track[key] end
    if type(s) == "boolean" then return s end
    for _, t in ipairs(C.TRACK) do
        if t.key == key then return t.on == true end
    end
    return false
end
function C.SetOn(key, on)
    local o = O()
    if not o then return end
    if type(o.track) ~= "table" then o.track = {} end
    o.track[key] = on and true or false
end

function C.Tracked()
    local list = {}
    for _, t in ipairs(C.TRACK) do
        if C.IsOn(t.key) then list[#list + 1] = t end
    end
    return list
end

--- A slot's icon (its first rank's; the alt's when that's what's up).
function C.Icon(t, alt)
    local fn = C_Spell and C_Spell.GetSpellTexture
    if fn then
        local ok, tex = pcall(fn, (alt and t.alt or t.ids)[1])
        if ok and tex then return tex end
    end
    return 134400
end

-- ------------------------------------------------------------ reading auras

--- key -> { expires, stacks, alt } for one unit; nil and "secret" when a value
-- can't be read; also how many auras the list held.
function C.Scan(unit, filter)
    local found, n = {}, 0
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if not get then return found, nil, 0 end
    for i = 1, 255 do
        local ok, a = pcall(get, unit, i, filter)
        if not ok or type(a) ~= "table" then break end
        if ns.IsSecret(a) or ns.IsSecret(a.spellId) or ns.IsSecret(a.expirationTime) or ns.IsSecret(a.applications) then
            return nil, "secret", n
        end
        n = i
        local hit = Num(a.spellId) and BY_ID[a.spellId]
        local t = hit and hit.t
        if t and t.unit == unit then
            local exp = Num(a.expirationTime)
            exp = (exp and exp > 0) and exp or nil
            local cur = found[t.key]
            -- the preferred aura takes the slot: the alt when altWins (Expose
            -- over Sunder), else the main one (Leader of the Pack over Moonkin)
            local pref = (hit.alt or false) == (t.altWins or false)
            local curPref = cur and (cur.alt or false) == (t.altWins or false)
            if not cur or (pref and not curPref) or (hit.alt == cur.alt and exp and cur.expires and exp > cur.expires) then
                found[t.key] = { expires = exp, stacks = Num(a.applications) or 0, alt = hit.alt or nil }
            end
        end
    end
    return found, nil, n
end

-- The camp boosts up now: camp line -> expiry time.
local function CampBoosts()
    local out = {}
    local cm = ns.Camping
    if not (cm and cm.Buffs) then return out end
    local ok, list = pcall(cm.Buffs)
    if not ok or type(list) ~= "table" then return out end
    for _, b in ipairs(list) do
        if b.line and Num(b.left) then out[b.line] = b.left > 0 and (Now() + b.left) or false end
    end
    return out
end

local function HasTarget()
    local ok, e = pcall(UnitExists, "target")
    return ok and e and true or false
end

-- The last plain readings, played back while the client hides auras.
local memory = { player = {}, target = {} }
C.hiddenSaid = false

local function Remembered(unit)
    local out, now = {}, Now()
    for k, a in pairs(memory[unit]) do
        if not a.expires or a.expires > now then out[k] = a end
    end
    return out
end

--- The state per slot key: { expires, stacks, alt, camp } or nil (missing).
function C.Read()
    local target = HasTarget()
    local mine, why1, n1 = C.Scan("player", "HELPFUL")
    local hidden = why1 == "secret" or (InCombat() and n1 == 0)
    local theirs, why2 = {}, nil
    if target and not hidden then
        theirs, why2 = C.Scan("target", "HARMFUL")
        if why2 == "secret" then hidden = true end
    end
    if hidden then
        if not C.hiddenSaid then
            C.hiddenSaid = true
            ns.Print("Raid buffs/debuffs: the game hides auras in combat, so the bar shows the last reading and counts it down")
        end
        mine = Remembered("player")
        theirs = target and Remembered("target") or {}
    else
        memory.player = mine
        memory.target = target and theirs or {}
    end
    local camp = CampBoosts()
    local state = {}
    for _, t in ipairs(C.TRACK) do
        local a = (t.unit == "player" and mine or theirs)[t.key]
        if not a and t.camp and camp[t.camp] ~= nil then
            a = { expires = camp[t.camp] or nil, stacks = 0, camp = true }
        end
        state[t.key] = a
    end
    return state, target, hidden
end

ns.On("PLAYER_TARGET_CHANGED", function() memory.target = {} end)

-- ------------------------------------------------------------ the bar

local bar

local function Restore()
    if bar then ns.RestoreAnchor(bar, POS, "CENTER", 0, Y, "CENTER") end
end
ns.RaidBuffsRestore = Restore
table.insert(ns.AnchorPositions, { key = POS, restore = "RaidBuffsRestore" })

local Tick

local function Bar()
    if bar then return bar end
    local Th = ns.Theme
    local f = CreateFrame("Frame", "SalusNovusRaidBuffBar", UIParent)
    local sz = C.Size()
    f:SetSize(sz, sz)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:Hide()
    f.btns = {}
    f.unlockBg = Th.SolidTex(f, "BACKGROUND", 0, 0, 0, 0.5)
    f.unlockBg:SetAllPoints()
    f.unlockBg:Hide()
    f.unlockLabel = f:CreateFontString(nil, "OVERLAY")
    ns.SetFontSafe(f.unlockLabel, 10, "OUTLINE")
    f.unlockLabel:SetPoint("BOTTOM", f, "TOP", 0, 3)
    f.unlockLabel:SetText("Raid Buffs/Debuffs")
    f.unlockLabel:Hide()
    bar = f
    C.bar = f
    ns.RegisterMovable(f, POS, function() return "TOPLEFT" end, Restore)
    f:SetScript("OnDragStart", function(self)
        if ns.db and ns.db.unlocked then self:StartMoving() end
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if ns.SnapMovable then ns.SnapMovable(self) end
        ns.SaveAnchor(self, POS)
    end)
    Restore()
    return f
end

local function Button(f, i)
    local b = f.btns[i]
    if b then return b end
    b = CreateFrame("Frame", "SalusNovusRaidBuff_" .. i, f)
    b.edge = ns.Theme.SolidTex(b, "BACKGROUND", 0, 0, 0, 1)
    b.edge:SetAllPoints()
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.camp = b:CreateTexture(nil, "OVERLAY")
    b.camp:SetPoint("BOTTOMLEFT", 2, 2)
    b.camp:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.camp:Hide()
    b.count = b:CreateFontString(nil, "OVERLAY")
    ns.SetFontSafe(b.count, 11, "OUTLINE")
    b.count:SetPoint("BOTTOMRIGHT", -2, 2)
    b.time = b:CreateFontString(nil, "OVERLAY")
    b.time:SetPoint("CENTER", 0, 0)
    b.time:SetTextColor(1, 1, 1)
    b:EnableMouse(false)                             -- clicks go through (Alex, 2026-12-09)
    f.btns[i] = b
    return b
end

local function Format(left) return ns.CombatConsumes.Format(left) end

local function Paint(b, t, a)
    b.up = a ~= nil
    b.expires = a and a.expires or nil
    b.icon:SetTexture(C.Icon(t, a and a.alt))
    b.icon:SetDesaturated(not b.up)
    b.icon:SetAlpha(b.up and 1 or 0.5)
    b.time:SetText(b.expires and Format(b.expires - Now()) or "")
    local st = a and a.stacks or 0
    b.count:SetText(st > 1 and tostring(st) or "")
    b.camp:SetShown(a and a.camp and true or false)
end

--- Read and lay out: slot i at its row and column (horizontal: rows of
-- perLine; vertical: columns of perLine).
function C.Refresh()
    if not C.Enabled() then
        if bar then bar:Hide() end
        return
    end
    local f = Bar()
    if ns.SetMovableScale(f, ns.AnchorScale()) then Restore() end
    local state, target = C.Read()
    local sz, ts, per, vert = C.Size(), C.TextSize(), C.PerLine(), C.Vertical()
    local unlocked = ns.db and ns.db.unlocked and true or false
    local n = 0
    for _, t in ipairs(C.Tracked()) do
        if t.unit == "player" or target then
            n = n + 1
            local b = Button(f, n)
            b.track = t
            ns.SetFontSafe(b.time, ts, "OUTLINE")
            local cs = math.max(8, math.floor(sz * 0.4))
            b.camp:SetSize(cs, cs)
            b.camp:SetTexture(C.Icon({ ids = { CAMPFIRE_SPELL } }))
            b:SetSize(sz, sz)
            local i = n - 1
            local along, across = i % per, math.floor(i / per)
            local col, row = along, across
            if vert then col, row = across, along end
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", f, "TOPLEFT", col * (sz + GAP), -row * (sz + GAP))
            b:Show()
            Paint(b, t, state[t.key])
        end
    end
    for i = n + 1, #f.btns do
        f.btns[i]:Hide()
        f.btns[i].track, f.btns[i].expires = nil, nil
    end
    local along = math.min(math.max(n, 1), per)
    local across = math.max(1, math.ceil(n / per))
    local cols, rows = along, across
    if vert then cols, rows = across, along end
    f:SetSize(cols * sz + (cols - 1) * GAP, rows * sz + (rows - 1) * GAP)
    f.unlockBg:SetShown(unlocked)
    f.unlockLabel:SetShown(unlocked)
    if ns.SyncAnchorOrigin then ns.SyncAnchorOrigin(f, POS) end
    f:Show()
    local any = false
    for i = 1, n do if f.btns[i].expires then any = true end end
    f:SetScript("OnUpdate", any and Tick or nil)
end

local acc = 0
Tick = function(_, el)
    acc = acc + (el or 0)
    if acc < 0.1 then return end
    acc = 0
    local now, any, gone = Now(), false, false
    for _, b in ipairs(bar.btns) do
        if b:IsShown() and b.expires then
            if b.expires <= now then
                gone = true
                b.expires = nil
            else
                b.time:SetText(Format(b.expires - now))
                any = true
            end
        end
    end
    if gone then C.Refresh() return end
    if not any then bar:SetScript("OnUpdate", nil) end
end

ns.On("UNIT_AURA", function(unit)
    if unit == "player" or unit == "target" then C.Refresh() end
end)
ns.On("PLAYER_TARGET_CHANGED", function() C.Refresh() end)
ns.On("PLAYER_REGEN_ENABLED", function() C.Refresh() end)
ns.On("PLAYER_ENTERING_WORLD", function() if ns.db then C.Refresh() end end)
ns.RegisterApply(function() C.Refresh() end, "Raid buffs/debuffs")
