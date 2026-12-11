--[[ Salus Novus -- Rogue: one icon per tracked ability, each on its own anchor.

Alex's scope (2026-11-13): Slice and Dice and Ghostly Strike on you;
Cheap Shot, Kidney Shot, Rupture and Garrote on your target; Blade Flurry
and Adrenaline Rush; main hand and off hand poison time and charges.
Every icon is its own movable, snappable anchor. Look: black border, a
zoom, the duration's size and offset (default: under the icon, 14 pt, in
the global font).

WHERE THE TIMERS COME FROM. Forever hides aura data from addons in combat
(measured, Camping.lua: the buff list read 0 buffs mid-fight), and a
Cooldown widget refuses a secret start/duration from addon code
(FrameAPICooldownDocumentation: SetCooldown, SecretArguments =
AllowedWhenUntainted). Blizzard's own Cooldown Manager icons are drawn by
Blizzard's code, which still gets the numbers. So the eight spells are
Blizzard's icons, taken out of their viewer and parked on our anchors,
restyled; the spell has to be in Blizzard's Cooldown Manager lists. Weapon
enchants are not aura data (GetWeaponEnchantInfo), so those two icons are
our own.

Built from Blizzard's source (Gethe/wow-ui-source, Blizzard_CooldownViewer),
not from any other addon's. Our state about Blizzard's frames lives in our
own tables (weak keys): nothing is written onto their frames.
]]

local _, ns = ...

local R = {}
ns.Rogue = R

local SIZE = 40                  -- default icon size (px, before the anchor scale)
R.SIZE_MIN, R.SIZE_MAX = 16, 96
local SWIPE = "Interface\\Buttons\\WHITE8x8"
local BLIZZ_SWIPE = "Interface\\HUD\\UI-HUD-CoolDownManager-Icon-Swipe"
local OVERLAY_ATLAS = "UI-HUD-CoolDownManager-IconOverlay"

-- Spell ids from the Forever client tables (db2 1.60.1.70425,
-- SpellName x SkillLineAbility): every rank. Matching is by NAME, so a
-- rank or an override the list misses still matches.
R.TRACKERS = {
    { key = "sliceAndDice",   label = "Slice and Dice",  short = "SnD",     ids = { 5171, 6774 }, aura = true },
    { key = "ghostlyStrike",  label = "Ghostly Strike",  short = "Ghostly", ids = { 14278 }, aura = true },
    { key = "cheapShot",      label = "Cheap Shot",      short = "Cheap",   ids = { 1833 }, aura = true },
    { key = "kidneyShot",     label = "Kidney Shot",     short = "Kidney",  ids = { 408, 8643 }, aura = true },
    { key = "rupture",        label = "Rupture",         short = "Rupture", ids = { 1943, 8639, 8640, 11273, 11274, 11275 }, aura = true },
    { key = "garrote",        label = "Garrote",         short = "Garrote", ids = { 703, 8631, 8632, 8633, 11289, 11290 }, aura = true },
    { key = "bladeFlurry",    label = "Blade Flurry",    short = "Flurry",  ids = { 13877 }, aura = true },
    { key = "adrenalineRush", label = "Adrenaline Rush", short = "AR",      ids = { 13750 }, aura = true },
    { key = "eureka",         label = "Eureka!",         short = "Eureka",  ids = { 1259812 }, aura = true },   -- Forever rune, Energy version (Alex, 2026-11-14)
    { key = "mainHand",       label = "Main hand",       short = "MH",      slot = 16 },
    { key = "offHand",        label = "Off hand",        short = "OH",      slot = 17 },
}
local BY_KEY = {}
for i, t in ipairs(R.TRACKERS) do t.index = i BY_KEY[t.key] = t end

-- The viewers we take icons from, in the order a spell is looked for.
-- (BuffBarCooldownViewer draws bars, not icons: left alone.)
R.VIEWERS = { "BuffIconCooldownViewer", "EssentialCooldownViewer", "UtilityCooldownViewer" }

local function O() return ns.db and ns.db.rogue end

local function IsRogue()
    local ok, _, token = pcall(UnitClass, "player")
    return ok and token == "ROGUE"
end
R.IsRogue = IsRogue

local function On()
    return ns.ModuleOn("rogue") and IsRogue()
end

local function Tracked(key)
    local o = O()
    local t = o and o.track
    return not (t and t[key] == false)
end
R.Tracked = Tracked

local function Num(v) return ns.Num(v) and v or nil end

--- One ability's icon size (Alex, 2026-11-13: a size per ability), clamped;
-- a missing or junk value is the default.
function R.SizeOf(key)
    local o = O()
    local v = o and type(o.size) == "table" and tonumber(o.size[key])
    if not v or v ~= v then return SIZE end
    return math.max(R.SIZE_MIN, math.min(R.SIZE_MAX, math.floor(v + 0.5)))
end

-- ------------------------------------------------------------ anchors

local holders = {}               -- key -> our anchor frame
R.holders = holders

-- Default layout: one row under the screen centre, in list order.
local function DefaultXY(t)
    return (t.index - (#R.TRACKERS + 1) / 2) * (SIZE + 4), -200
end

local function PosKey(t) return "rogue_" .. t.key .. "Pos" end

local function Restore(t)
    local h = holders[t.key]
    if not h then return end
    local x, y = DefaultXY(t)
    ns.RestoreAnchor(h, PosKey(t), "CENTER", x, y, "CENTER")
end

for _, t in ipairs(R.TRACKERS) do
    local fname = "RogueRestore_" .. t.key
    ns[fname] = function() Restore(t) end
    table.insert(ns.AnchorPositions, { key = PosKey(t), restore = fname })
end

local function Holder(t)
    local h = holders[t.key]
    if h then return h end
    h = CreateFrame("Frame", "SalusNovusRogue_" .. t.key, UIParent)
    h:SetSize(R.SizeOf(t.key), R.SizeOf(t.key))
    h:SetFrameStrata("MEDIUM")
    h:SetClampedToScreen(true)
    h:Hide()
    h.tracker = t
    h.__snapSides = true         -- snaps edge to edge with the other icons (Core.SnapMovable)
    -- unlock mode: Core's overlay takes these over (label = the short name)
    h.unlockBg = h:CreateTexture(nil, "BACKGROUND")
    h.unlockBg:SetTexture(SWIPE)
    h.unlockBg:SetAllPoints()
    h.unlockBg:Hide()
    h.unlockLabel = h:CreateFontString(nil, "OVERLAY")
    ns.SetFontSafe(h.unlockLabel, 10, "OUTLINE")
    h.unlockLabel:SetPoint("CENTER")
    h.unlockLabel:SetText(t.short)
    h.unlockLabel:Hide()
    holders[t.key] = h
    ns.RegisterMovable(h, PosKey(t), function() return "CENTER" end, function() Restore(t) end)
    h:SetScript("OnDragStart", function(self)
        if ns.db and ns.db.unlocked then self:StartMoving() end
    end)
    h:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        ns.SnapMovable(self)
        ns.SaveAnchor(self, PosKey(t))
    end)
    Restore(t)
    return h
end

-- ------------------------------------------------------- the look

local function CropOf()
    local z = tonumber(O() and O().zoom) or 14
    if z ~= z or z < 0 then z = 0 elseif z > 60 then z = 60 end
    return z / 200                -- per side: zoom is the total share cut away
end

--- The duration text: size and offset from the settings, under the icon by
-- default, in the global font (SetFontSafe with no path follows it).
local function StyleText(fs, h)
    if not fs or not fs.SetPoint then return end
    local o = O() or {}
    ns.SetFontSafe(fs, tonumber(o.textSize) or 14, "OUTLINE")
    fs:ClearAllPoints()
    fs:SetPoint("TOP", h, "BOTTOM", tonumber(o.textX) or 0, (tonumber(o.textY) or 0) - 2)
end

--- Tenths below this many seconds ("4.3"), the Cooldown widget's own
-- countdown setting (Alex, 2026-11-13: default 5 s; 0 = never).
function R.DecimalsBelow()
    local v = tonumber(O() and O().decimals)
    if not v or v ~= v then return 5 end
    return math.max(0, math.min(30, v))
end
local function StyleDecimals(cd)
    if cd and cd.SetCountdownMillisecondsThreshold then
        pcall(cd.SetCountdownMillisecondsThreshold, cd, R.DecimalsBelow())
    end
end

local function CountdownString(cd)
    if not (cd and cd.GetCountdownFontString) then return nil end
    local ok, fs = pcall(cd.GetCountdownFontString, cd)
    if ok and type(fs) == "table" and fs ~= cd and fs.SetFont then return fs end
    return nil
end

-- One black border per frame, drawn INSIDE its edge: icons snapped edge to
-- edge share a clean 2 px line instead of overlapping.
local borderOf = setmetatable({}, { __mode = "k" })
local function Border(frame)
    local b = borderOf[frame]
    if b then return b end
    b = CreateFrame("Frame", nil, frame)
    b:SetAllPoints(frame)
    b:SetFrameLevel((frame:GetFrameLevel() or 1) + 5)
    local e = ns.CreateBorder(b)
    e:Layout(b, 1, -1)
    e:SetColor(0, 0, 0, 1)
    e:Show()
    borderOf[frame] = b
    return b
end
R._borderOf = borderOf

-- ------------------------------------------------- Blizzard's icons

local owned = {}                 -- key -> Blizzard item frame we hold
local ownerOf = setmetatable({}, { __mode = "k" })    -- item -> key
local saved = setmetatable({}, { __mode = "k" })      -- item -> what we changed, to put back
local found = {}                 -- key -> viewer name the spell is in (this scan)
R.owned, R.found = owned, found

local nameCache = {}
local function SpellName(id)
    if not Num(id) then return nil end
    local n = nameCache[id]
    if n then return n end
    local ok, s = pcall(C_Spell.GetSpellName, id)
    s = ok and ns.Str(s) or nil
    if s then nameCache[id] = s end
    return s
end

local function TrackerNames(t)
    local names = { [t.label] = true }
    for _, id in ipairs(t.ids or {}) do
        local n = SpellName(id)
        if n then names[n] = true end
    end
    return names
end

--- Which of our trackers a Blizzard item is, from its cooldown's info.
local function Identify(item, wanted)
    local id = rawget(item, "cooldownID")
    if not Num(id) and item.GetCooldownID then
        local ok, v = pcall(item.GetCooldownID, item)
        id = ok and Num(v) or nil
    end
    if not id then return nil end
    local fn = C_CooldownViewer and C_CooldownViewer.GetCooldownViewerCooldownInfo
    if not fn then return nil end
    local ok, info = pcall(fn, id)
    if not ok or type(info) ~= "table" or ns.IsSecret(info) then return nil end
    -- (built one by one: a nil override first would end ipairs before the spell)
    local ids = {}
    if Num(info.overrideSpellID) then ids[#ids + 1] = info.overrideSpellID end
    if Num(info.spellID) then ids[#ids + 1] = info.spellID end
    if type(info.linkedSpellIDs) == "table" then
        for _, l in ipairs(info.linkedSpellIDs) do ids[#ids + 1] = l end
    end
    for _, sid in ipairs(ids) do
        if Num(sid) then
            for _, t in ipairs(wanted) do
                for _, own in ipairs(t.ids) do
                    if own == sid then return t end
                end
            end
            local n = SpellName(sid)
            if n then
                for _, t in ipairs(wanted) do
                    if t.names[n] then return t end
                end
            end
        end
    end
    return nil
end

local function Masks(tex)
    local list = {}
    if not (tex and tex.GetNumMaskTextures and tex.GetMaskTexture) then return list end
    local ok, n = pcall(tex.GetNumMaskTextures, tex)
    if not ok or type(n) ~= "number" then return list end
    for i = 1, n do
        local okM, m = pcall(tex.GetMaskTexture, tex, i)
        if okM and type(m) == "table" then list[#list + 1] = m end
    end
    return list
end

--- Blizzard's round-corner overlay ring: an unnamed OVERLAY texture.
local function Overlays(item)
    local list = {}
    if not item.GetRegions then return list end
    for _, r in ipairs({ item:GetRegions() }) do
        if type(r) == "table" and r.GetAtlas then
            local ok, a = pcall(r.GetAtlas, r)
            if ok and a == OVERLAY_ATLAS then list[#list + 1] = r end
        end
    end
    return list
end

--- Is the item's aura up? Blizzard keeps the aura's instance id on the
-- item while it is (CooldownViewerItemData SetAuraInstanceInfo / Clear).
-- Read with type(), never compared: in combat it may be a secret value.
local function AuraUp(item)
    return item ~= nil and type(rawget(item, "auraInstanceID")) ~= "nil"
end
R.AuraUp = AuraUp

--- An "on you" / "on target" icon shows only while its aura is up (Alex,
-- 2026-11-13: Ghostly Strike sat there with no buff -- an Essential icon
-- stays up between buffs to show the spell's cooldown). Unlocked, every
-- tracked anchor shows so it can be placed. Cooldowns and weapons always show.
function R.SyncShown(t)
    local h = t and holders[t.key]
    if not h then return end
    local show = On() and Tracked(t.key)
    if show and t.aura and not (ns.db and ns.db.unlocked) then
        show = AuraUp(owned[t.key])
    end
    h:SetShown(show and true or false)
end

-- Blizzard calls these on the item as its aura comes and goes; the hook
-- re-checks whichever of our icons the item is (it may be none by then).
local itemHooked = setmetatable({}, { __mode = "k" })
local function HookItem(item)
    if itemHooked[item] or not hooksecurefunc then return end
    itemHooked[item] = true
    for _, m in ipairs({ "OnAuraInstanceInfoSet", "OnAuraInstanceInfoCleared" }) do
        if type(item[m]) == "function" then
            hooksecurefunc(item, m, function(self)
                local key = ownerOf[self]
                if key then R.SyncShown(BY_KEY[key]) end
            end)
        end
    end
end

--- Our look on a held item. Run again after every Blizzard refresh: their
-- code re-sets the timer flag and may re-font the countdown.
local function StyleItem(item, h)
    HookItem(item)
    local s = saved[item]
    if not s then
        s = { parent = item:GetParent(), scale = item:GetScale() }
        local icon = item.Icon
        s.masks = Masks(icon)
        s.overlays = Overlays(item)
        local cd = item.Cooldown
        local fs = CountdownString(cd)
        if fs and fs.GetFont then s.font = { fs:GetFont() } end
        if cd and cd.GetCountdownMillisecondsThreshold then
            local okT, th = pcall(cd.GetCountdownMillisecondsThreshold, cd)
            s.decimals = okT and Num(th) or nil
        end
        saved[item] = s
        if icon and icon.RemoveMaskTexture then
            for _, m in ipairs(s.masks) do pcall(icon.RemoveMaskTexture, icon, m) end
        end
    end
    item:SetParent(h)
    item:SetScale(1)
    item:ClearAllPoints()
    item:SetPoint("TOPLEFT", h, "TOPLEFT", 0, 0)
    item:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", 0, 0)
    item:SetFrameLevel((h:GetFrameLevel() or 1) + 1)
    local c = CropOf()
    if item.Icon and item.Icon.SetTexCoord then item.Icon:SetTexCoord(c, 1 - c, c, 1 - c) end
    for _, r in ipairs(s.overlays) do r:SetAlpha(0) end
    if type(item.DebuffBorder) == "table" then item.DebuffBorder:SetAlpha(0) end
    local cd = item.Cooldown
    if cd then
        if cd.SetSwipeTexture then cd:SetSwipeTexture(SWIPE) end
        if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(false) end
        StyleDecimals(cd)
        StyleText(CountdownString(cd), h)
    end
    local b = Border(item)
    b:SetFrameLevel((item:GetFrameLevel() or 1) + 5)
    b:Show()
end

--- Back into its viewer, looking like Blizzard's again.
local function Unstyle(item)
    local s = saved[item]
    saved[item] = nil
    if borderOf[item] then borderOf[item]:Hide() end
    if not s then return end
    local icon = item.Icon
    if icon then
        if icon.SetTexCoord then icon:SetTexCoord(0, 1, 0, 1) end
        if icon.AddMaskTexture then
            for _, m in ipairs(s.masks) do pcall(icon.AddMaskTexture, icon, m) end
        end
    end
    for _, r in ipairs(s.overlays) do r:SetAlpha(1) end
    if type(item.DebuffBorder) == "table" then item.DebuffBorder:SetAlpha(1) end
    local cd = item.Cooldown
    if cd then
        if cd.SetSwipeTexture then cd:SetSwipeTexture(BLIZZ_SWIPE) end
        if s.decimals and cd.SetCountdownMillisecondsThreshold then
            pcall(cd.SetCountdownMillisecondsThreshold, cd, s.decimals)
        end
        local fs = CountdownString(cd)
        if fs then
            if s.font and s.font[1] then ns.SetFontSafe(fs, s.font[2], s.font[3], s.font[1]) end
            fs:ClearAllPoints()
            fs:SetPoint("CENTER", cd, "CENTER", 0, 0)
        end
    end
    item:SetParent(s.parent)
    item:SetScale(s.scale or 1)
    item:ClearAllPoints()
end

local function Release(key)
    local item = owned[key]
    if not item then return nil end
    owned[key] = nil
    if ownerOf[item] == key then ownerOf[item] = nil end
    local parent = saved[item] and saved[item].parent
    Unstyle(item)
    return parent
end

local function Relayout(viewers)
    for v in pairs(viewers) do
        if v and v.Layout then pcall(v.Layout, v) end
    end
end

local function SpellTrackers()
    local list = {}
    for _, t in ipairs(R.TRACKERS) do
        if t.ids then
            t.names = t.names or TrackerNames(t)
            list[#list + 1] = t
        end
    end
    return list
end

--- Which of Blizzard's lists a tracker may take its icon from. An aura
-- (on you / on target) takes only a Tracked Buffs icon: taking the
-- Essential / Utility one took the spell's COOLDOWN out of Blizzard's
-- Cooldown Manager too (Alex, 2026-11-13: Ghostly Strike's cooldown went
-- missing). Blade Flurry and Adrenaline Rush are cooldowns: those rows.
local AURA_VIEWER = "BuffIconCooldownViewer"
function R.Takes(t, vname)
    if t.aura then return vname == AURA_VIEWER end
    return vname ~= AURA_VIEWER
end
--- Where a tracker's icon has to be, for the "not in ..." note.
function R.ListName(t)
    return t.aura and "Tracked Buffs" or "Cooldown Manager"
end

local scanning = false
local DoScan
--- Match every live Blizzard icon to a tracker, take the ones we want,
-- give back the rest. Runs after each viewer refresh (hooked) and on Apply.
-- Guarded: a Layout we call re-enters through the hooks. The guard is
-- cleared even when the scan throws, or every later scan would be skipped.
function R.Scan()
    if scanning then return end
    scanning = true
    local ok, err = pcall(DoScan)
    scanning = false
    if not ok then error(err, 0) end
end

DoScan = function()
    local touched = {}
    for k in pairs(found) do found[k] = nil end
    local want = {}
    local on = On()
    local spells = SpellTrackers()
    for _, vname in ipairs(R.VIEWERS) do
        local v = _G[vname]
        local pool = type(v) == "table" and v.itemFramePool
        if pool and pool.EnumerateActive then
            local ok, it, st, ctl = pcall(pool.EnumerateActive, pool)
            if ok and it then
                for item in it, st, ctl do
                    local t = Identify(item, spells)
                    if t and not found[t.key] and R.Takes(t, vname) then
                        found[t.key] = vname
                        if on and Tracked(t.key) and not want[t.key] then
                            want[t.key] = { item = item, viewer = v }
                        end
                    end
                end
            end
        end
    end
    -- give back what we no longer want (or now want a different frame for)
    for key, item in pairs(owned) do
        local w = want[key]
        if not w or w.item ~= item then
            local p = Release(key)
            if p then touched[p] = true end
        end
    end
    for key, w in pairs(want) do
        -- a pooled frame now showing another of our spells: let go first
        local prev = ownerOf[w.item]
        if prev and prev ~= key and owned[prev] == w.item then Release(prev) end
        owned[key] = w.item
        ownerOf[w.item] = key
        local h = Holder(BY_KEY[key])
        StyleItem(w.item, h)
    end
    Relayout(touched)
    for _, t in ipairs(spells) do R.SyncShown(t) end
end

-- Hook each viewer once it exists: our Scan after Blizzard re-sorts or
-- re-assigns its icons. hooksecurefunc leaves their call path untouched.
local hooked = {}
local function HookViewers()
    if not hooksecurefunc then return end
    for _, vname in ipairs(R.VIEWERS) do
        local v = _G[vname]
        if type(v) == "table" and not hooked[v] then
            hooked[v] = true
            for _, m in ipairs({ "RefreshLayout", "RefreshData", "SetTimerShown" }) do
                if type(v[m]) == "function" then
                    hooksecurefunc(v, m, function() if On() then R.Scan() end end)
                end
            end
        end
    end
end
R.HookViewers = HookViewers

function R.ReleaseAll()
    local touched = {}
    for key in pairs(owned) do
        local p = Release(key)
        if p then touched[p] = true end
    end
    Relayout(touched)
end

-- --------------------------------------------------------- weapons

local function WeaponParts(h)
    if h.icon then return end
    h.icon = h:CreateTexture(nil, "ARTWORK")
    h.icon:SetAllPoints()
    h.cd = CreateFrame("Cooldown", nil, h)
    h.cd:SetAllPoints()
    h.cd:SetFrameLevel((h:GetFrameLevel() or 1) + 1)
    if h.cd.SetDrawSwipe then h.cd:SetDrawSwipe(false) end
    if h.cd.SetDrawEdge then h.cd:SetDrawEdge(false) end
    if h.cd.SetDrawBling then h.cd:SetDrawBling(false) end
    if h.cd.SetHideCountdownNumbers then h.cd:SetHideCountdownNumbers(false) end
    h.top = CreateFrame("Frame", nil, h)
    h.top:SetAllPoints()
    h.top:SetFrameLevel((h:GetFrameLevel() or 1) + 6)
    h.count = h.top:CreateFontString(nil, "OVERLAY")
    ns.SetFontSafe(h.count, 12, "OUTLINE")
    h.count:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", -2, 2)
    Border(h)
    -- a click opens the poison tray (hidden while unlocked: drags reach the anchor)
    h.click = CreateFrame("Button", nil, h)
    h.click:SetAllPoints()
    h.click:SetFrameLevel((h:GetFrameLevel() or 1) + 7)
    h.click:RegisterForClicks("LeftButtonUp")
    h.click:SetScript("OnClick", function() R.ToggleTray(h.tracker.key) end)
end

--- One hand: { has, leftSeconds, charges } from GetWeaponEnchantInfo, or nil.
function R.Enchant(slot)
    if not GetWeaponEnchantInfo then return nil end
    local ok, mh, mhExp, mhCh, _, oh, ohExp, ohCh = pcall(GetWeaponEnchantInfo)
    if not ok then return nil end
    local has, exp, ch
    if slot == 16 then has, exp, ch = mh, mhExp, mhCh else has, exp, ch = oh, ohExp, ohCh end
    if ns.IsSecret(has) then return nil end
    return { has = has and true or false, left = Num(exp) and exp / 1000 or nil, charges = Num(ch) }
end

local function RefreshWeapon(t)
    local h = holders[t.key]
    if not h then return end
    WeaponParts(h)
    local okT, tex = pcall(GetInventoryItemTexture, "player", t.slot)
    tex = okT and tex or nil
    local e = R.Enchant(t.slot)
    if not tex or ns.IsSecret(tex) then
        h.icon:Hide() h.cd:Hide() h.count:SetText("") borderOf[h]:Hide()
        h.click:Hide()
        h.endAt = nil
        return
    end
    h.click:SetShown(not (ns.db and ns.db.unlocked))
    h.icon:SetTexture(tex)
    local c = CropOf()
    h.icon:SetTexCoord(c, 1 - c, c, 1 - c)
    h.icon:Show()
    borderOf[h]:Show()
    StyleDecimals(h.cd)
    StyleText(CountdownString(h.cd), h)
    if e and e.has and e.left and e.left > 0 then
        h.icon:SetDesaturated(false)
        local now = GetTime()
        local endAt = now + e.left
        -- re-set only when the poison actually changed (a restart every
        -- second would be wasted work; the countdown runs on its own)
        if not h.endAt or math.abs(endAt - h.endAt) > 1 then
            h.cd:SetCooldown(now, e.left)
            h.endAt = endAt
        end
        h.cd:Show()
        h.count:SetText((e.charges and e.charges > 0) and tostring(e.charges) or "")
    elseif e then
        -- no poison on it: the weapon greyed, no timer, so it reads as missing
        h.icon:SetDesaturated(true)
        if h.cd.Clear then h.cd:Clear() end
        h.endAt = nil
        h.count:SetText("")
    end
end

function R.RefreshWeapons()
    for _, t in ipairs(R.TRACKERS) do
        if t.slot and holders[t.key] and holders[t.key]:IsShown() then RefreshWeapon(t) end
    end
end

-- ------------------------------------------------------ poison tray
-- (Alex, 2026-11-15) Click a weapon icon: a tray of the poisons in your
-- bags opens above it; click one to put it on that hand. Applying needs a
-- secure button (using an item is protected): each tray button runs the
-- classic two-line macro "/use <poison>" + "/use 16|17". Secure frames
-- can't be shown, hidden or re-pointed in combat, so the tray opens out
-- of combat only and closes as combat starts.

R.POISONS = {                    -- the order the tray shows them (highest rank first)
    8928, 8927, 8926, 6950, 6949, 6947,              -- Instant Poison VI..I
    20844, 8985, 8984, 2893, 2892,                   -- Deadly Poison V..I
    10922, 10921, 10920, 10918,                      -- Wound Poison IV..I
    3776, 3775,                                      -- Crippling Poison II, I
    9186, 6951, 5237,                                -- Mind-numbing Poison III..I
    234444, 226374, 217345, 217346, 217347,          -- Occult II, I, Sebacious, Numbing, Atrophic
}
local POISON_RANK = {}
for i, id in ipairs(R.POISONS) do POISON_RANK[id] = i end

local function InCombat()
    local ok, c = pcall(InCombatLockdown)
    return ok and c and true or false
end

--- The poisons in the bags: { {id, count, icon} } in R.POISONS order.
function R.BagPoisons()
    local cc = rawget(_G, "C_Container")
    local last = rawget(_G, "NUM_TOTAL_EQUIPPED_BAG_SLOTS")
        or ((rawget(_G, "NUM_BAG_SLOTS") or 4) + (rawget(_G, "NUM_REAGENTBAG_SLOTS") or 0))
    local by, out = {}, {}
    if not (cc and cc.GetContainerNumSlots and cc.GetContainerItemInfo) then return out end
    for bag = 0, last do
        local okN, n = pcall(cc.GetContainerNumSlots, bag)
        for slot = 1, (okN and Num(n)) and n or 0 do
            local okI, info = pcall(cc.GetContainerItemInfo, bag, slot)
            local id = okI and type(info) == "table" and Num(info.itemID)
            if id and POISON_RANK[id] then
                local p = by[id]
                if not p then
                    p = { id = id, count = 0, icon = info.iconFileID }
                    by[id] = p
                    out[#out + 1] = p
                end
                p.count = p.count + (Num(info.stackCount) or 1)
            end
        end
    end
    table.sort(out, function(a, b) return POISON_RANK[a.id] < POISON_RANK[b.id] end)
    return out
end

function R.PoisonMacro(id, slot)
    return "/use item:" .. id .. "\n/use " .. slot
end

local function TrayButton(tray, slot, i)
    local b = tray.btns[i]
    if b then return b end
    b = CreateFrame("Button", "SalusNovusRoguePoison" .. slot .. "_" .. i, tray, "SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type", "macro")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.count = b:CreateFontString(nil, "OVERLAY")
    ns.SetFontSafe(b.count, 11, "OUTLINE")
    b.count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
    Border(b)
    b:SetScript("PostClick", function() if not InCombat() then tray:Hide() end end)
    tray.btns[i] = b
    return b
end

--- Fill and place a weapon's tray (out of combat only).
local function FillTray(t)
    local h = holders[t.key]
    local tray = h and h.tray
    if not tray or InCombat() then return end
    local list = R.BagPoisons()
    local sz = math.max(24, math.floor(R.SizeOf(t.key) * 0.8))
    local GAP = 2
    local c = CropOf()
    for i, p in ipairs(list) do
        local b = TrayButton(tray, t.slot, i)
        b.itemID = p.id
        b.macrotext = R.PoisonMacro(p.id, t.slot)        -- (ours: read back by the tests)
        b:SetAttribute("macrotext", b.macrotext)
        b.icon:SetTexture(p.icon)
        b.icon:SetTexCoord(c, 1 - c, c, 1 - c)
        b.count:SetText(p.count > 1 and tostring(p.count) or "")
        b:SetSize(sz, sz)
        b:ClearAllPoints()
        b:SetPoint("BOTTOMLEFT", tray, "BOTTOMLEFT", (i - 1) * (sz + GAP), 0)
        b:Show()
    end
    for i = #list + 1, #tray.btns do
        tray.btns[i]:Hide()
        tray.btns[i].itemID = nil
    end
    tray.empty:SetShown(#list == 0)
    local n = math.max(1, #list)
    tray:SetSize(#list > 0 and (n * sz + (n - 1) * GAP) or 80, sz)
    tray:ClearAllPoints()
    tray:SetPoint("BOTTOM", h, "TOP", 0, 4)
end

local function Tray(t)
    local h = holders[t.key]
    if h.tray then return h.tray end
    local tray = CreateFrame("Frame", "SalusNovusRogueTray" .. t.slot, UIParent)
    tray:SetFrameStrata("DIALOG")
    tray:SetClampedToScreen(true)
    tray:Hide()
    tray.btns = {}
    tray.empty = tray:CreateFontString(nil, "OVERLAY")
    ns.SetFontSafe(tray.empty, 12, "OUTLINE")
    tray.empty:SetPoint("CENTER")
    tray.empty:SetText("No poisons")
    h.tray = tray
    return tray
end

--- Open or close a weapon's tray (a click on its icon; out of combat only).
function R.ToggleTray(key)
    local t
    for _, tr in ipairs(R.TRACKERS) do if tr.key == key then t = tr end end
    local h = t and t.slot and holders[key]
    if not h or InCombat() or (ns.db and ns.db.unlocked) then return end
    local tray = Tray(t)
    if tray:IsShown() then tray:Hide() return end
    for _, other in ipairs(R.TRACKERS) do            -- one tray at a time
        local oh = other.slot and holders[other.key]
        if oh and oh.tray and oh ~= h then oh.tray:Hide() end
    end
    FillTray(t)
    tray:Show()
end

function R.HideTrays()
    if InCombat() then return end
    for _, h in pairs(holders) do
        if h.tray then h.tray:Hide() end
    end
end

ns.On("PLAYER_REGEN_DISABLED", function()      -- (fires just before the lockdown starts)
    for _, h in pairs(holders) do
        if h.tray then h.tray:Hide() end
    end
end)
ns.On("BAG_UPDATE_DELAYED", function()
    for _, t in ipairs(R.TRACKERS) do
        local h = t.slot and holders[t.key]
        if h and h.tray and h.tray:IsShown() then FillTray(t) end
    end
end)

local ticker
local function Tick(on)
    if on and not ticker and C_Timer and C_Timer.NewTicker then
        ticker = C_Timer.NewTicker(1, function() R.RefreshWeapons() end)   -- charges have no event of their own
    elseif not on and ticker then
        ticker:Cancel()
        ticker = nil
    end
end

-- ----------------------------------------------------------- apply

local warnedEllesmere
local function WarnEllesmere()
    if warnedEllesmere then return end
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded
    local ok, yes = false, false
    if loaded then ok, yes = pcall(loaded, "EllesmereUICooldownManager") end
    if ok and yes then
        warnedEllesmere = true
        ns.Print("Rogue icons: EllesmereUI Cooldown Manager is also moving Blizzard's cooldown icons. Turn one of them off.")
    end
end

local function Apply()
    if not On() then
        R.ReleaseAll()
        R.HideTrays()
        for _, h in pairs(holders) do h:Hide() end
        Tick(false)
        return
    end
    WarnEllesmere()
    local unlocked = ns.db and ns.db.unlocked
    local scale = ns.AnchorScale()
    for _, t in ipairs(R.TRACKERS) do
        if Tracked(t.key) then
            local h = Holder(t)
            -- resized about its centre: the position record is the centre point
            local sz = R.SizeOf(t.key)
            if h:GetWidth() ~= sz or h:GetHeight() ~= sz then h:SetSize(sz, sz) end
            if ns.SetMovableScale(h, scale) then Restore(t) end
            h.unlockBg:SetShown(unlocked and true or false)
            h.unlockLabel:SetShown(unlocked and true or false)
            h:Show()
        elseif holders[t.key] then
            holders[t.key]:Hide()
        end
    end
    R.HideTrays()                -- (a settings change or unlock closes an open tray)
    HookViewers()
    R.Scan()                     -- (re-styles every held icon: a zoom or text change lands here)
    R.RefreshWeapons()
    Tick(true)
end
ns.RegisterApply(Apply, "Rogue")
R.Apply = Apply

ns.On("PLAYER_ENTERING_WORLD", function()
    if ns.db then Apply() end
end)
ns.On("UNIT_INVENTORY_CHANGED", function(unit)
    if unit == "player" and On() then R.RefreshWeapons() end
end)
ns.On("PLAYER_EQUIPMENT_CHANGED", function()
    if On() then R.RefreshWeapons() end
end)

-- -------------------------------------------------------- /sn rogue

--- What the module sees, for an in-game check: printed and kept in
-- SalusNovusDB.lastProbe (readable from the saved file after /reload).
ns.Commands.rogue = function()
    local lines = {}
    local function L(s) lines[#lines + 1] = s ns.Print(s) end
    local cvar
    if C_CVar and C_CVar.GetCVarBool then
        local ok, v = pcall(C_CVar.GetCVarBool, "cooldownViewerEnabled")
        cvar = ok and v
    end
    L(("rogue: class rogue=%s, module on=%s, Cooldown Manager on=%s"):format(
        tostring(IsRogue()), tostring(ns.ModuleOn("rogue")), tostring(cvar)))
    for _, vname in ipairs(R.VIEWERS) do
        local v = _G[vname]
        local n = 0
        local pool = type(v) == "table" and v.itemFramePool
        if pool and pool.GetNumActive then
            local ok, c = pcall(pool.GetNumActive, pool)
            n = ok and Num(c) or 0
        end
        L(("  %s: %s, %d icons"):format(vname, v and "present" or "MISSING", n))
    end
    R.Scan()
    for _, t in ipairs(R.TRACKERS) do
        if t.slot then
            local e = R.Enchant(t.slot)
            local what = "unreadable"
            if e and e.has then
                what = ("poison %ss, %s charges"):format(tostring(e.left and math.floor(e.left)), tostring(e.charges))
            elseif e then
                what = "no poison"
            end
            L(("  %s: %s"):format(t.label, what))
        else
            L(("  %s: %s%s"):format(t.label, found[t.key] or ("not in " .. R.ListName(t)),
                owned[t.key] and " (shown)" or ""))
        end
    end
    if type(SalusNovusDB) == "table" then SalusNovusDB.lastProbe = { what = "rogue", t = time(), lines = lines } end
end
