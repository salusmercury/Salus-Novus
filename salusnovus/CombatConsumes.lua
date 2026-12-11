--[[ Salus Novus -- CombatConsumes: a bar of items he picks to use in a fight.

Alex (2026-12-09): bombs, sappers, Thistle Tea. Same setup as the raid
checklist (RaidChecklist.lua): the settings page adds, removes and
rearranges the items; the bar shows one icon per item with its count from
the bags, and a click uses it. On cooldown an icon is desaturated and the
time left sits in its center, in a size he sets (default 14). The global
cooldown (1.5 s or less) is not a cooldown here.

Engineering explosives share one cooldown category, so throwing one greys
every bomb on the bar: GetItemCooldown reports the category's cooldown.

If the client hands back secret cooldown values (12.x secret values, in
combat), they can't be read: they go to the Cooldown widget unread (its
swipe shows), and chat says once why the countdown is missing -- never
silently.

The buttons are secure (use-item), so the bar is laid out only out of
combat, as on the raid bar; cooldowns and counts repaint in combat.
Part of the Quality of Life module (and its own bar switch).
]]

local _, ns = ...

local C = {}
ns.CombatConsumes = C

C.SIZE_MIN, C.SIZE_MAX = 20, 64
C.TEXT_MIN, C.TEXT_MAX, C.TEXT_DEFAULT = 8, 30, 14
C.GCD = 1.5
local GAP, Y = 2, -420
local POS = "combatConsumesPos"

local function O() return ns.db and ns.db.combatConsumes end
local Num = function(v) return ns.Num(v) and v or nil end
local RC = function() return ns.RaidChecklist end

local function InCombat()
    local ok, c = pcall(InCombatLockdown)
    return ok and c and true or false
end

local function Now() return (GetTime and GetTime()) or 0 end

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
--- Item counts on the bar (Alex, 2026-12-09: optional, on by default).
function C.ShowCount() return not (O() and O().showCount == false) end
function C.TextSize() return Bounded(O() and O().textSize, C.TEXT_MIN, C.TEXT_MAX, C.TEXT_DEFAULT) end

-- ------------------------------------------------------------ the list

--- The saved entries ({ id }) in his order, junk dropped.
function C.Items()
    local o = O()
    if not o then return {} end
    if type(o.items) ~= "table" then o.items = {} end
    local clean, seen = {}, {}
    for _, e in ipairs(o.items) do
        local id = type(e) == "table" and tonumber(e.id)
        if id and id > 0 and not seen[id] then
            seen[id] = true
            e.id = math.floor(id)
            clean[#clean + 1] = e
        end
    end
    if #clean ~= #o.items then o.items = clean end
    return clean
end

local function Find(id)
    for i, e in ipairs(C.Items()) do
        if e.id == id then return i, e end
    end
end

C.OnChange = nil            -- the settings page's redraw (Options.lua)
local function Changed()
    if C.Refresh then C.Refresh() end
    if C.OnChange then pcall(C.OnChange) end
end

--- Add an item at the end. Returns its ID, or nil and why.
function C.Add(text)
    local id = RC().Resolve(text)
    if not id then return nil, "unknown" end
    if Find(id) then return nil, "listed", id end
    local o = O()
    if not o then return nil, "unknown" end
    C.Items()
    o.items[#o.items + 1] = { id = id }
    local load = C_Item and C_Item.RequestLoadItemDataByID
    if load then pcall(load, id) end
    Changed()
    return id
end

function C.Remove(id)
    local i = Find(tonumber(id))
    if not i then return false end
    table.remove(O().items, i)
    Changed()
    return true
end

--- Move an entry to position `to` (clamped). True if the order changed.
function C.Move(id, to)
    local i = Find(tonumber(id))
    to = tonumber(to)
    if not (i and to) then return false end
    local items = O().items
    to = math.max(1, math.min(#items, math.floor(to)))
    if to == i then return false end
    table.insert(items, to, table.remove(items, i))
    Changed()
    return true
end

--- The list with counts, in his order: { id, have, name }.
function C.Status()
    local have = RC().Counts()
    local list = {}
    for _, e in ipairs(C.Items()) do
        list[#list + 1] = { id = e.id, have = have[e.id] or 0, name = RC().NameOf(e.id) }
    end
    return list
end

-- ------------------------------------------------------------ cooldowns

--- An item's cooldown: the time it's ready (a number), "secret" and the raw
-- values, or nil when ready (the global cooldown counts as ready).
function C.Cooldown(id)
    local fn = (C_Container and C_Container.GetItemCooldown) or rawget(_G, "GetItemCooldown")
    if not fn then return nil end
    local ok, start, dur = pcall(fn, id)
    if not ok then return nil end
    if ns.IsSecret(start) or ns.IsSecret(dur) then return "secret", start, dur end
    start, dur = Num(start), Num(dur)
    if start and dur and start > 0 and dur > C.GCD and start + dur > Now() then return start + dur end
    return nil
end

--- Time left as shown: "4:59" from a minute up, "1h" from an hour, else
-- whole seconds (rounded up, so "1" until it's ready).
function C.Format(left)
    left = math.ceil(left)
    if left >= 3600 then return math.ceil(left / 3600) .. "h" end
    if left >= 60 then return ("%d:%02d"):format(math.floor(left / 60), left % 60) end
    return tostring(math.max(1, left))
end

-- ------------------------------------------------------------ the bar

local bar
C.secretSaid = false

local function Restore()
    if bar then ns.RestoreAnchor(bar, POS, "CENTER", 0, Y, "CENTER") end
end
ns.CombatConsumesRestore = Restore
table.insert(ns.AnchorPositions, { key = POS, restore = "CombatConsumesRestore" })

local function Icon(id)
    local fn = C_Item and C_Item.GetItemIconByID
    local ok, t = false, nil
    if fn then ok, t = pcall(fn, id) end
    return ok and t or 134400
end

local Tick

local function Bar()
    if bar then return bar end
    local Th = ns.Theme
    local f = CreateFrame("Frame", "SalusNovusConsumeBar", UIParent)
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
    f.unlockLabel:SetText("Combat Consumes")
    f.unlockLabel:Hide()
    bar = f
    C.bar = f
    ns.RegisterMovable(f, POS, function() return "LEFT" end, Restore)
    f:SetScript("OnDragStart", function(self)
        if ns.db and ns.db.unlocked and not InCombat() then self:StartMoving() end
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
    b = CreateFrame("Button", "SalusNovusConsume_" .. i, f, "SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type", "item")
    b.edge = ns.Theme.SolidTex(b, "BACKGROUND", 0, 0, 0, 1)
    b.edge:SetAllPoints()
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")   -- secret values only
    b.cd:SetAllPoints(b.icon)
    if b.cd.SetHideCountdownNumbers then b.cd:SetHideCountdownNumbers(true) end
    b.top = CreateFrame("Frame", nil, b)              -- the text above the swipe
    b.top:SetAllPoints()
    b.top:SetFrameLevel((b.cd.GetFrameLevel and b.cd:GetFrameLevel() or 0) + 2)
    b.count = b.top:CreateFontString(nil, "OVERLAY")
    ns.SetFontSafe(b.count, 11, "OUTLINE")
    b.count:SetPoint("BOTTOMRIGHT", -2, 2)
    b.time = b.top:CreateFontString(nil, "OVERLAY")
    b.time:SetPoint("CENTER", 0, 0)
    b.time:SetTextColor(1, 1, 1)
    b.hover = ns.Theme.SolidTex(b, "HIGHLIGHT", 1, 1, 1, 0.12)
    b.hover:SetAllPoints()
    b:SetScript("OnEnter", function(self)
        local tip = rawget(_G, "GameTooltip")
        if not (tip and self.itemID) then return end
        tip:SetOwner(self, "ANCHOR_RIGHT")
        pcall(tip.SetItemByID, tip, self.itemID)
        tip:Show()
    end)
    b:SetScript("OnLeave", function() local tip = rawget(_G, "GameTooltip") if tip then tip:Hide() end end)
    f.btns[i] = b
    return b
end

--- One button's look from its count and cooldown.
local function Paint(b)
    local id = b.itemID
    if not id then return end
    local have = b.have or 0
    b.count:SetText(tostring(have))
    b.count:SetShown(C.ShowCount() and not RC().Wearable(id))         -- gear: no "1" (as on the raid bar)
    local ready, rs, rd = C.Cooldown(id)
    b.readyAt = nil
    if ready == "secret" then
        pcall(b.cd.SetCooldown, b.cd, rs, rd)
        b.time:SetText("")
        if not C.secretSaid then
            C.secretSaid = true
            ns.Print("Combat consumes: the game hides item cooldowns right now, so the countdown can't show (the swipe does if the game allows it)")
        end
    else
        if b.cd.Clear then b.cd:Clear() elseif b.cd.SetCooldown then b.cd:SetCooldown(0, 0) end
        b.readyAt = ready
        b.time:SetText(ready and C.Format(ready - Now()) or "")
    end
    local onCD = b.readyAt ~= nil
    b.icon:SetDesaturated(onCD or have <= 0)
    b.icon:SetAlpha(have <= 0 and 0.5 or 1)
end

--- Repaint every button (counts, cooldowns); keeps the ticker running while
-- anything counts down.
function C.Cooldowns()
    if not (bar and bar:IsShown()) then return end
    local any = false
    for _, b in ipairs(bar.btns) do
        if b:IsShown() and b.itemID then
            Paint(b)
            if b.readyAt then any = true end
        end
    end
    bar:SetScript("OnUpdate", any and Tick or nil)
end

local acc = 0
Tick = function(_, el)
    acc = acc + (el or 0)
    if acc < 0.1 then return end
    acc = 0
    local now, any = Now(), false
    for _, b in ipairs(bar.btns) do
        if b:IsShown() and b.readyAt then
            if b.readyAt <= now then
                Paint(b)                             -- ready: colour back, text gone
            else
                b.time:SetText(C.Format(b.readyAt - now))
            end
            if b.readyAt then any = true end
        end
    end
    if not any then bar:SetScript("OnUpdate", nil) end
end
C.Tick = function(el) if bar then Tick(bar, el) end end   -- test seam

local function Layout(f, list)
    local sz, ts = C.Size(), C.TextSize()
    local unlocked = ns.db and ns.db.unlocked and true or false
    for i, e in ipairs(list) do
        local b = Button(f, i)
        b.itemID, b.have = e.id, e.have
        b:SetAttribute("item", "item:" .. e.id)
        b.icon:SetTexture(Icon(e.id))
        ns.SetFontSafe(b.time, ts, "OUTLINE")
        b:SetSize(sz, sz)
        b:ClearAllPoints()
        b:SetPoint("LEFT", f, "LEFT", (i - 1) * (sz + GAP), 0)
        b:EnableMouse(not unlocked)                  -- a drag reaches the bar while unlocked
        b:Show()
    end
    for i = #list + 1, #f.btns do
        f.btns[i]:Hide()
        f.btns[i].itemID, f.btns[i].readyAt = nil, nil
    end
    local n = #list
    f:SetSize(n > 0 and (n * sz + (n - 1) * GAP) or math.max(sz * 3, 150), sz)
    f.unlockBg:SetShown(unlocked)
    f.unlockLabel:SetShown(unlocked)
    if ns.SyncAnchorOrigin then ns.SyncAnchorOrigin(f, POS) end
end

C.pending = false
function C.Refresh()
    if not C.Enabled() then
        if bar and not InCombat() then bar:Hide() end
        return
    end
    local list = C.Status()
    if InCombat() then
        C.pending = true
        if bar and bar:IsShown() then
            local by = {}
            for _, e in ipairs(list) do by[e.id] = e.have end
            for _, b in ipairs(bar.btns) do
                if b:IsShown() and b.itemID then b.have = by[b.itemID] or 0 end
            end
            C.Cooldowns()
        end
        return
    end
    C.pending = false
    local f = Bar()
    if ns.SetMovableScale(f, ns.AnchorScale()) then Restore() end
    Layout(f, list)
    f:Show()
    C.Cooldowns()
end

-- ------------------------------------------------------------ adding by click

C.pageShown = nil           -- the settings page is up (Options.lua)
local lastId, lastAt

--- A shift-clicked item while the page is open adds it (as on the raid
-- checklist page; one click adds once).
function C.FromLink(link)
    if not (C.pageShown and C.pageShown()) or type(link) ~= "string" then return end
    if IsShiftKeyDown and not IsShiftKeyDown() then return end
    if not link:find("|Hitem:", 1, true) then return end
    local cfu = rawget(_G, "ChatFrameUtil")
    local getActive = (type(cfu) == "table" and cfu.GetActiveWindow) or rawget(_G, "ChatEdit_GetActiveWindow")
    if type(getActive) == "function" then
        local okA, eb = pcall(getActive)
        if okA and eb then return end
    end
    local id = tonumber(link:match("|Hitem:(%d+)"))
    if not id then return end
    local now = Now()
    if id == lastId and lastAt and now - lastAt < 0.3 then return end
    lastId, lastAt = id, now
    C.Add(id)
end

local hooked = false
function C.Hook()
    if hooked or not hooksecurefunc then return end
    hooked = true
    for _, fn in ipairs({ "HandleModifiedItemClick", "ChatEdit_InsertLink" }) do
        if type(rawget(_G, fn)) == "function" then pcall(hooksecurefunc, fn, C.FromLink) end
    end
end

--- An item held on the cursor (dragged from the bags) is added and let go.
function C.FromCursor()
    local gci = rawget(_G, "GetCursorInfo")
    if not gci then return nil end
    local ok, kind, id = pcall(gci)
    if not (ok and kind == "item" and Num(id)) then return nil end
    local added = C.Add(id)
    local clr = rawget(_G, "ClearCursor")
    if clr then pcall(clr) end
    return added or id
end

local function Bags() C.Refresh(); if C.OnChange then pcall(C.OnChange) end end
ns.On("BAG_UPDATE_DELAYED", Bags)
ns.On("PLAYER_EQUIPMENT_CHANGED", Bags)
ns.On("BAG_UPDATE_COOLDOWN", function() C.Cooldowns() end)
ns.On("SPELL_UPDATE_COOLDOWN", function() C.Cooldowns() end)
ns.On("GET_ITEM_INFO_RECEIVED", function(id)
    if Num(id) and Find(id) and C.OnChange then pcall(C.OnChange) end
end)
ns.On("PLAYER_REGEN_ENABLED", function() if C.pending then C.Refresh() end end)
ns.On("PLAYER_ENTERING_WORLD", function() if ns.db then C.Refresh() end end)
ns.RegisterApply(function() C.Refresh() end, "Combat consumes")
