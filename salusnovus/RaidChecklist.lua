--[[ Salus Novus -- RaidChecklist: what to bring to the raid, and a bar of it.

Alex (2026-12-06): a list of items (gear and consumables), each with the
quantity to bring. The settings page adds and removes them and sets the
quantities, and shows each one red (short) or green (enough). The same
list drives a bar like the food bar: one icon per item, its count from the
bags (gear: bags + equipped), red when short; a click uses the item. Both
are sorted so similar items sit together (consumables by kind, then
reagents and trade goods, then weapons and armor).

Adding: type an item's name or ID, paste a link, shift-click an item while
the page is open, or drop one from the bags on the Add box. A name only
resolves for an item the client knows (in the bags, or seen this session).

The bar's buttons are secure (a use-item click), so as on the food bar it is
only laid out out of combat; a bag change in combat recounts the buttons
already there and the layout waits for PLAYER_REGEN_ENABLED.
Part of the Quality of Life module (and its own bar switch).
]]

local _, ns = ...

local C = {}
ns.RaidChecklist = C

C.SIZE_MIN, C.SIZE_MAX = 20, 64
C.NEED_MAX = 9999
local GAP, Y = 2, -380
local POS = "raidChecklistPos"
local RED, GREEN = { 1, 0.32, 0.32 }, { 0.35, 1, 0.35 }
C.RED, C.GREEN = RED, GREEN

local function O() return ns.db and ns.db.raidChecklist end
local Num = function(v) return ns.Num(v) and v or nil end
local Str = function(v) return ns.Str(v) end

local function InCombat()
    local ok, c = pcall(InCombatLockdown)
    return ok and c and true or false
end

function C.Enabled()
    local o = O()
    return ns.ModuleOn("qol") and not (o and o.enabled == false) and true or false
end

function C.Size()
    local v = tonumber(O() and O().size)
    if not v or v ~= v then return 32 end
    return math.max(C.SIZE_MIN, math.min(C.SIZE_MAX, math.floor(v + 0.5)))
end

-- ------------------------------------------------------------ the list

local function Clamp(n)
    n = tonumber(n)
    if not n or n ~= n then return nil end
    return math.max(1, math.min(C.NEED_MAX, math.floor(n + 0.5)))
end

-- Similar items together: consumables first (potions, elixirs, flasks,
-- scrolls, food, ... by subclass), then reagents, trade goods, ammo,
-- weapons, armor, the rest; by name inside a kind. This places a new item
-- and orders a list saved before the order was his; after that the saved
-- order is the order (he drags lines to rearrange).
local CLASS_ORDER = { [0] = 1, [5] = 2, [7] = 3, [6] = 4, [2] = 5, [4] = 6, [15] = 7, [12] = 8 }
C.CLASS_ORDER = CLASS_ORDER

local function Key(id)
    local rank, sub, loc = 99, 0, ""
    local fn = C_Item and C_Item.GetItemInfoInstant
    if fn then
        local ok, _, _, _, l, _, cls, sb = pcall(fn, id)
        if ok then rank, sub, loc = CLASS_ORDER[Num(cls) or -1] or 99, Num(sb) or 0, Str(l) or "" end
    end
    return { id = id, rank = rank, sub = sub, loc = loc, name = (C.NameOf(id) or ""):lower() }
end

local function Less(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    if a.sub ~= b.sub then return a.sub < b.sub end
    if a.loc ~= b.loc then return a.loc < b.loc end
    if a.name ~= b.name then
        if a.name == "" then return false end          -- a name not loaded yet: after the named ones
        if b.name == "" then return true end
        return a.name < b.name
    end
    return a.id < b.id
end

--- The saved entries ({ id, need }) in his order, junk dropped (a
-- hand-edited file).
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
            e.need = Clamp(e.need) or 1
            clean[#clean + 1] = e
        end
    end
    if not o.ordered then                           -- saved before the order was his
        local keys = {}
        for _, e in ipairs(clean) do keys[e] = Key(e.id) end
        table.sort(clean, function(a, b) return Less(keys[a], keys[b]) end)
        o.items, o.ordered = clean, true
    elseif #clean ~= #o.items then
        o.items = clean
    end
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

local function NameOf(id)
    local fn = C_Item and C_Item.GetItemNameByID
    if fn then
        local ok, n = pcall(fn, id)
        if ok and Str(n) then return n end
    end
    local gi = rawget(_G, "GetItemInfo")
    if gi then
        local ok, n = pcall(gi, id)
        if ok and Str(n) then return n end
    end
end
C.NameOf = NameOf

local function Bags()
    local cc = rawget(_G, "C_Container")
    local last = rawget(_G, "NUM_TOTAL_EQUIPPED_BAG_SLOTS")
        or ((rawget(_G, "NUM_BAG_SLOTS") or 4) + (rawget(_G, "NUM_REAGENTBAG_SLOTS") or 0))
    return cc, last
end

--- An item's ID from what was typed: a number, a link, or a name the
-- client knows (its item cache, else a bag item of that name).
function C.Resolve(text)
    if type(text) == "number" then return text > 0 and math.floor(text) or nil end
    text = Str(text)
    if not text then return nil end
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return nil end
    local id = tonumber(text:match("|Hitem:(%d+)") or text:match("^item:(%d+)") or text:match("^(%d+)$"))
    if id then return id > 0 and id or nil end
    local name = text:match("^%[(.-)%]$") or text
    local fn = C_Item and C_Item.GetItemInfoInstant
    if fn then
        local ok, found = pcall(fn, name)
        if ok and Num(found) then return found end
    end
    local want = name:lower()
    local cc, last = Bags()
    if cc and cc.GetContainerNumSlots and cc.GetContainerItemInfo then
        for bag = 0, last do
            local okN, n = pcall(cc.GetContainerNumSlots, bag)
            for slot = 1, (okN and Num(n)) and n or 0 do
                local okI, info = pcall(cc.GetContainerItemInfo, bag, slot)
                local bid = okI and type(info) == "table" and Num(info.itemID)
                local bn = bid and NameOf(bid)
                if bn and bn:lower() == want then return bid end
            end
        end
    end
end

--- Add an item (need 1). Returns its ID, or nil and why.
function C.Add(text)
    local id = C.Resolve(text)
    if not id then return nil, "unknown" end
    if Find(id) then return nil, "listed", id end
    local o = O()
    if not o then return nil, "unknown" end
    local k, at = Key(id), #o.items + 1
    for i, e in ipairs(o.items) do
        if Less(k, Key(e.id)) then at = i break end
    end
    table.insert(o.items, at, { id = id, need = 1 })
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

function C.SetNeed(id, n)
    local _, e = Find(tonumber(id))
    n = Clamp(n)
    if not (e and n) then return false end
    e.need = n
    Changed()
    return true
end

-- ------------------------------------------------------------ counting

--- id -> count carried: the bags, plus what's equipped (gear on the list).
function C.Counts()
    local have = {}
    local cc, last = Bags()
    if cc and cc.GetContainerNumSlots and cc.GetContainerItemInfo then
        for bag = 0, last do
            local okN, n = pcall(cc.GetContainerNumSlots, bag)
            for slot = 1, (okN and Num(n)) and n or 0 do
                local okI, info = pcall(cc.GetContainerItemInfo, bag, slot)
                local id = okI and type(info) == "table" and Num(info.itemID)
                if id then have[id] = (have[id] or 0) + (Num(info.stackCount) or 1) end
            end
        end
    end
    local inv = rawget(_G, "GetInventoryItemID")
    if inv then
        for s = 1, 19 do
            local ok, id = pcall(inv, "player", s)
            id = ok and Num(id)
            if id then have[id] = (have[id] or 0) + 1 end
        end
    end
    return have
end

--- The checklist with counts, in his order: { id, need, have, ok, name }.
function C.Status()
    local have = C.Counts()
    local list = {}
    for _, e in ipairs(C.Items()) do
        local h = have[e.id] or 0
        list[#list + 1] = { id = e.id, need = e.need, have = h, ok = h >= e.need, name = NameOf(e.id) }
    end
    return list
end

--- Ready count: how many entries have enough, of how many.
function C.Ready()
    local n, okN = 0, 0
    for _, e in ipairs(C.Status()) do
        n = n + 1
        if e.ok then okN = okN + 1 end
    end
    return okN, n
end

-- ------------------------------------------------------------ the bar

local bar

local function Restore()
    if bar then ns.RestoreAnchor(bar, POS, "CENTER", 0, Y, "CENTER") end
end
ns.RaidChecklistRestore = Restore
table.insert(ns.AnchorPositions, { key = POS, restore = "RaidChecklistRestore" })

local function Icon(id)
    local fn = C_Item and C_Item.GetItemIconByID
    local ok, t = false, nil
    if fn then ok, t = pcall(fn, id) end
    return ok and t or 134400
end

local function Bar()
    if bar then return bar end
    local Th = ns.Theme
    local f = CreateFrame("Frame", "SalusNovusRaidBar", UIParent)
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
    f.unlockLabel:SetText("Raid")
    f.unlockLabel:Hide()
    bar = f
    C.bar = f
    ns.RegisterMovable(f, POS, function() return "LEFT" end, Restore)
    f:SetScript("OnDragStart", function(self)
        -- protected (secure buttons): no drag in combat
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
    -- display only: no item use, no mouse (Alex, 2026-12-09)
    b = CreateFrame("Button", "SalusNovusRaid_" .. i, f)
    b.edge = ns.Theme.SolidTex(b, "BACKGROUND", 0, 0, 0, 1)
    b.edge:SetAllPoints()
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.count = b:CreateFontString(nil, "OVERLAY")
    ns.SetFontSafe(b.count, 11, "OUTLINE")
    b.count:SetPoint("BOTTOMRIGHT", -2, 2)
    b.hover = ns.Theme.SolidTex(b, "HIGHLIGHT", 1, 1, 1, 0.12)
    b.hover:SetAllPoints()
    b:EnableMouse(false)                             -- clicks go through (Alex, 2026-12-09)
    f.btns[i] = b
    return b
end

-- Gear (weapons, armor: trinkets, rings) wanted once shows no count
-- (Alex, 2026-12-09): carried or not reads from the icon greying.
local function Wearable(id)
    local fn = C_Item and C_Item.GetItemInfoInstant
    if not (fn and id) then return false end
    local ok, _, _, _, _, _, cls = pcall(fn, id)
    cls = ok and Num(cls)
    return cls == 2 or cls == 4
end
C.Wearable = Wearable

local function Paint(b, have, need)
    b.have, b.need = have, need
    b.count:SetText(tostring(have))
    b.count:SetShown(not (need <= 1 and Wearable(b.itemID)))
    local c = have >= need and GREEN or RED
    b.count:SetTextColor(c[1], c[2], c[3])
    local grey = have <= 0
    b.icon:SetDesaturated(grey)
    b.icon:SetAlpha(grey and 0.5 or 1)
end

local function Layout(f, list)
    local sz = C.Size()
    local unlocked = ns.db and ns.db.unlocked and true or false
    for i, e in ipairs(list) do
        local b = Button(f, i)
        b.itemID = e.id
        b.icon:SetTexture(Icon(e.id))
        Paint(b, e.have, e.need)
        b:SetSize(sz, sz)
        b:ClearAllPoints()
        b:SetPoint("LEFT", f, "LEFT", (i - 1) * (sz + GAP), 0)
        b:Show()
    end
    for i = #list + 1, #f.btns do
        f.btns[i]:Hide()
        f.btns[i].itemID = nil
    end
    local n = #list
    f:SetSize(n > 0 and (n * sz + (n - 1) * GAP) or math.max(sz * 3, 150), sz)
    f.unlockBg:SetShown(unlocked)
    f.unlockLabel:SetShown(unlocked)
    if ns.SyncAnchorOrigin then ns.SyncAnchorOrigin(f, POS) end
end

local function Recount(f, list)
    local by = {}
    for _, e in ipairs(list) do by[e.id] = e end
    for _, b in ipairs(f.btns) do
        if b:IsShown() and b.itemID then
            local e = by[b.itemID]
            Paint(b, e and e.have or 0, e and e.need or b.need or 1)
        end
    end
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
        if bar and bar:IsShown() then Recount(bar, list) end
        return
    end
    C.pending = false
    local f = Bar()
    if ns.SetMovableScale(f, ns.AnchorScale()) then Restore() end
    Layout(f, list)
    f:Show()
end

-- ------------------------------------------------------------ adding by click

C.pageShown = nil           -- the settings page is up (Options.lua)
local lastId, lastAt

--- A shift-clicked item while the page is open adds it (bags call
-- HandleModifiedItemClick, chat links and some bag addons
-- ChatEdit_InsertLink: both watched, one click adds once).
function C.FromLink(link)
    if not (C.pageShown and C.pageShown()) or type(link) ~= "string" then return end
    if IsShiftKeyDown and not IsShiftKeyDown() then return end
    if not link:find("|Hitem:", 1, true) then return end
    -- an open chat line took the link (Blizzard gives chat first claim)
    local cfu = rawget(_G, "ChatFrameUtil")
    local getActive = (type(cfu) == "table" and cfu.GetActiveWindow) or rawget(_G, "ChatEdit_GetActiveWindow")
    if type(getActive) == "function" then
        local okA, eb = pcall(getActive)
        if okA and eb then return end
    end
    local id = tonumber(link:match("|Hitem:(%d+)"))
    if not id then return end
    local now = (GetTime and GetTime()) or 0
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

ns.On("BAG_UPDATE_DELAYED", function() C.Refresh(); if C.OnChange then pcall(C.OnChange) end end)
ns.On("PLAYER_EQUIPMENT_CHANGED", function() C.Refresh(); if C.OnChange then pcall(C.OnChange) end end)
ns.On("GET_ITEM_INFO_RECEIVED", function(id)
    -- a listed item's name arrived: re-sort (only ours)
    if Num(id) and Find(id) then Changed() end
end)
ns.On("PLAYER_REGEN_ENABLED", function() if C.pending then C.Refresh() end end)
ns.On("PLAYER_ENTERING_WORLD", function() if ns.db then C.Refresh() end end)
ns.RegisterApply(function() C.Refresh() end, "Raid checklist")
