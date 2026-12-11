--[[ Salus Novus -- TrinketRack: every trinket you carry, one bar.

Alex (2026-11-25): like the food bar, but for trinkets, equipped and in the
bags. The equipped ones come first, highlighted (a gold edge and their slot
number, 1 = top, 2 = bottom); their cooldowns show. A left click equips the
trinket in the top slot (13), a right click in the bottom slot (14); a
trinket already in the other slot moves over (the two swap).

Trinkets can't be swapped in combat: a click there is queued (the last
click per slot wins), said once in chat, and equipped on
PLAYER_REGEN_ENABLED. The buttons aren't secure (equipping isn't a
protected action), so the bar lays out and moves in combat too.

A cooldown the client keeps secret is handed to the cooldown frame as is
(it draws secrets) and never compared. Part of the Quality of Life module
(and its own switch).
]]

local _, ns = ...

local R = {}
ns.TrinketRack = R

R.TOP, R.BOTTOM = 13, 14
R.SIZE_MIN, R.SIZE_MAX = 20, 64
local GAP, Y = 2, -340
local POS = "trinketPos"
local GOLD = { 0.94, 0.78, 0.29 }

local function O() return ns.db and ns.db.trinketRack end
local Num = function(v) return ns.Num(v) and v or nil end
local Str = function(v) return ns.Str(v) end

local function InCombat()
    local ok, c = pcall(InCombatLockdown)
    return ok and c and true or false
end

function R.Enabled()
    local o = O()
    return ns.ModuleOn("qol") and not (o and o.enabled == false) and true or false
end

function R.Size()
    local v = tonumber(O() and O().size)
    if not v or v ~= v then return 32 end
    return math.max(R.SIZE_MIN, math.min(R.SIZE_MAX, math.floor(v + 0.5)))
end

local function IsTrinket(id)
    local fn = C_Item and C_Item.GetItemInfoInstant
    if not fn then return false end
    local ok, _, _, _, loc = pcall(fn, id)
    return ok and Str(loc) == "INVTYPE_TRINKET"
end

local function ItemLevel(link)
    local fn = C_Item and C_Item.GetDetailedItemLevelInfo
    if not (fn and link) then return 0 end
    local ok, l = pcall(fn, link)
    return ok and Num(l) or 0
end

--- Every trinket carried: { id, link, slot (13/14, equipped) or bag+bagSlot },
-- equipped first (top, bottom), then the bags' by item level, best first.
function R.List()
    local list, bagged = {}, {}
    for _, s in ipairs({ R.TOP, R.BOTTOM }) do
        local okI, id = pcall(GetInventoryItemID, "player", s)
        id = okI and Num(id)
        if id then
            local okL, link = pcall(GetInventoryItemLink, "player", s)
            list[#list + 1] = { id = id, link = okL and Str(link) or nil, slot = s }
        end
    end
    local cc = rawget(_G, "C_Container")
    if cc and cc.GetContainerNumSlots and cc.GetContainerItemInfo then
        local last = rawget(_G, "NUM_TOTAL_EQUIPPED_BAG_SLOTS")
            or ((rawget(_G, "NUM_BAG_SLOTS") or 4) + (rawget(_G, "NUM_REAGENTBAG_SLOTS") or 0))
        for bag = 0, last do
            local okN, n = pcall(cc.GetContainerNumSlots, bag)
            for bs = 1, (okN and Num(n)) and n or 0 do
                local okI, info = pcall(cc.GetContainerItemInfo, bag, bs)
                local id = okI and type(info) == "table" and Num(info.itemID)
                if id and IsTrinket(id) then
                    local link = Str(info.hyperlink)
                    bagged[#bagged + 1] = { id = id, link = link, bag = bag, bagSlot = bs, ilvl = ItemLevel(link) }
                end
            end
        end
    end
    table.sort(bagged, function(a, b)
        if a.ilvl ~= b.ilvl then return a.ilvl > b.ilvl end
        if a.id ~= b.id then return a.id < b.id end
        if a.bag ~= b.bag then return a.bag < b.bag end
        return a.bagSlot < b.bagSlot
    end)
    for _, e in ipairs(bagged) do list[#list + 1] = e end
    return list
end

-- ----------------------------------------------------------- equipping

R.queue = {}                     -- slot -> { id, link } waiting for combat to end

local function Equip(e, slot)
    local fn = (C_Item and C_Item.EquipItemByName) or rawget(_G, "EquipItemByName")
    if not fn then return end
    pcall(fn, e.link or e.id, slot)
end

--- A click: left = top slot, right = bottom slot.
function R.Click(e, button)
    if not e then return end
    local slot = button == "RightButton" and R.BOTTOM or R.TOP
    if e.slot == slot then return end                  -- already there
    if InCombat() then
        local first = not next(R.queue)
        R.queue[slot] = { id = e.id, link = e.link }
        if first then ns.Print("Trinkets swap when combat ends.") end
        return
    end
    Equip(e, slot)
end

function R.Flush()
    if InCombat() then return end
    local q = R.queue
    R.queue = {}
    for _, slot in ipairs({ R.TOP, R.BOTTOM }) do
        if q[slot] then Equip(q[slot], slot) end
    end
end

-- ------------------------------------------------------------ frames

local bar

local function Restore()
    if bar then ns.RestoreAnchor(bar, POS, "CENTER", 0, Y, "CENTER") end
end
ns.TrinketRackRestore = Restore
table.insert(ns.AnchorPositions, { key = POS, restore = "TrinketRackRestore" })

local function Icon(id)
    local fn = C_Item and C_Item.GetItemIconByID
    local ok, t = false, nil
    if fn then ok, t = pcall(fn, id) end
    return ok and t or 134400
end

local function Bar()
    if bar then return bar end
    local Th = ns.Theme
    local f = CreateFrame("Frame", "SalusNovusTrinketRack", UIParent)
    local sz = R.Size()
    f:SetSize(sz, sz)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:Hide()
    f.btns = {}
    f.empty = f:CreateFontString(nil, "OVERLAY")
    ns.SetFontSafe(f.empty, 11, "OUTLINE")
    f.empty:SetPoint("LEFT", f, "LEFT", 4, 0)
    f.empty:SetText("No trinkets")
    f.empty:SetTextColor(0.6, 0.6, 0.6)
    f.unlockBg = Th.SolidTex(f, "BACKGROUND", 0, 0, 0, 0.5)
    f.unlockBg:SetAllPoints()
    f.unlockBg:Hide()
    f.unlockLabel = f:CreateFontString(nil, "OVERLAY")
    ns.SetFontSafe(f.unlockLabel, 10, "OUTLINE")
    f.unlockLabel:SetPoint("BOTTOM", f, "TOP", 0, 3)
    f.unlockLabel:SetText("Trinkets")
    f.unlockLabel:Hide()
    bar = f
    R.bar = f
    ns.RegisterMovable(f, POS, function() return "LEFT" end, Restore)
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
    b = CreateFrame("Button", "SalusNovusTrinket_" .. i, f)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.edge = ns.Theme.SolidTex(b, "BACKGROUND", 0, 0, 0, 1)
    b.edge:SetAllPoints()
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cd:SetAllPoints(b.icon)
    b.num = b:CreateFontString(nil, "OVERLAY")
    ns.SetFontSafe(b.num, 11, "OUTLINE")
    b.num:SetPoint("TOPLEFT", 2, -2)
    b.num:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    b.hover = ns.Theme.SolidTex(b, "HIGHLIGHT", 1, 1, 1, 0.12)
    b.hover:SetAllPoints()
    b:SetScript("OnClick", function(self, button) R.Click(self.entry, button) end)
    b:SetScript("OnEnter", function(self)
        local tip, e = rawget(_G, "GameTooltip"), self.entry
        if not (tip and e) then return end
        tip:SetOwner(self, "ANCHOR_RIGHT")
        if e.slot then pcall(tip.SetInventoryItem, tip, "player", e.slot)
        else pcall(tip.SetBagItem, tip, e.bag, e.bagSlot) end
        tip:Show()
    end)
    b:SetScript("OnLeave", function() local tip = rawget(_G, "GameTooltip") if tip then tip:Hide() end end)
    f.btns[i] = b
    return b
end

--- One button's cooldown; a secret one goes to the frame unread.
local function PaintCooldown(b)
    local e = b.entry
    if not (e and b.cd and b.cd.SetCooldown) then return end
    local fn = (C_Container and C_Container.GetItemCooldown) or rawget(_G, "GetItemCooldown")
    if not fn then return end
    local ok, start, dur = pcall(fn, e.id)
    if not ok then return end
    if ns.IsSecret(start) or ns.IsSecret(dur) then
        pcall(b.cd.SetCooldown, b.cd, start, dur)
    elseif Num(start) and Num(dur) and dur > 0 then
        b.cd:SetCooldown(start, dur)
    else
        b.cd:SetCooldown(0, 0)
    end
end

function R.Cooldowns()
    if not (bar and bar:IsShown()) then return end
    for _, b in ipairs(bar.btns) do
        if b:IsShown() then PaintCooldown(b) end
    end
end

local function Layout(f, list)
    local sz = R.Size()
    local unlocked = ns.db and ns.db.unlocked and true or false
    for i, e in ipairs(list) do
        local b = Button(f, i)
        b.entry = e
        b.itemID = e.id
        b.icon:SetTexture(Icon(e.id))
        local on = e.slot ~= nil
        -- equipped: a 2 px gold edge (a bag trinket: 1 px black)
        if on then b.edge:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1) else b.edge:SetVertexColor(0, 0, 0, 1) end
        local inset = on and 2 or 1
        b.icon:ClearAllPoints()
        b.icon:SetPoint("TOPLEFT", inset, -inset)
        b.icon:SetPoint("BOTTOMRIGHT", -inset, inset)
        b.on = on
        b.num:SetText(e.slot == R.TOP and "1" or e.slot == R.BOTTOM and "2" or "")
        b:SetSize(sz, sz)
        b:ClearAllPoints()
        b:SetPoint("LEFT", f, "LEFT", (i - 1) * (sz + GAP), 0)
        b:EnableMouse(not unlocked)                  -- a drag reaches the bar while unlocked
        b:Show()
        PaintCooldown(b)
    end
    for i = #list + 1, #f.btns do
        f.btns[i]:Hide()
        f.btns[i].entry, f.btns[i].itemID = nil, nil
    end
    f.empty:SetShown(#list == 0)
    local n = #list
    f:SetSize(n > 0 and (n * sz + (n - 1) * GAP) or math.max(sz * 3, 100), sz)
    f.unlockBg:SetShown(unlocked)
    f.unlockLabel:SetShown(unlocked)
    if ns.SyncAnchorOrigin then ns.SyncAnchorOrigin(f, POS) end
end

function R.Refresh()
    if not R.Enabled() then
        if bar then bar:Hide() end
        return
    end
    local f = Bar()
    if ns.SetMovableScale(f, ns.AnchorScale()) then Restore() end
    Layout(f, R.List())
    f:Show()
end

ns.On("BAG_UPDATE_DELAYED", function() R.Refresh() end)
ns.On("PLAYER_EQUIPMENT_CHANGED", function() R.Refresh() end)
ns.On("BAG_UPDATE_COOLDOWN", function() R.Cooldowns() end)
ns.On("SPELL_UPDATE_COOLDOWN", function() R.Cooldowns() end)
ns.On("PLAYER_REGEN_ENABLED", function() if next(R.queue) then R.Flush() end end)
ns.On("PLAYER_ENTERING_WORLD", function() if ns.db then R.Refresh() end end)
ns.RegisterApply(function() R.Refresh() end, "Trinket rack")
