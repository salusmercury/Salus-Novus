--[[ Salus Novus -- FoodBar: the food in your bags, one click eats one.

Alex (2026-11-22): food only (no drinks), all of it on one bar (a Well Fed
food has a gold corner), shown all the time. Each icon is one kind of food, its stacks
summed; best heal first, food your level can't eat greyed at the end. A
click is a real use-item button. The bars follow the bags (BAG_UPDATE_DELAYED).

What counts as food: Data/Foods.lua, built from the client tables by
build_food_data.py (heal, Well Fed, required level per item).

The buttons are secure, so neither bar is laid out, shown or hidden in
combat: a bag change in combat only updates the counts (a stack eaten
down reads 0, greyed) and the full layout waits for PLAYER_REGEN_ENABLED.
Part of the Quality of Life module (and its own Food bars switch).
]]

local _, ns = ...

local F = {}
ns.FoodBar = F

-- (Alex, 2026-11-22: one bar, not a separate Well Fed one)
F.BARS = {
    { key = "food", label = "Food", empty = "No food", pos = "foodPos", dx = 0 },
}
F.SIZE_MIN, F.SIZE_MAX = 20, 64
local GAP, Y = 2, -300

local function O() return ns.db and ns.db.foodBar end
local function Num(v) return ns.Num(v) and v or nil end

local function InCombat()
    local ok, c = pcall(InCombatLockdown)
    return ok and c and true or false
end

function F.Enabled()
    local o = O()
    return ns.ModuleOn("qol") and not (o and o.enabled == false) and true or false
end

function F.Size()
    local v = tonumber(O() and O().size)
    if not v or v ~= v then return 32 end
    return math.max(F.SIZE_MIN, math.min(F.SIZE_MAX, math.floor(v + 0.5)))
end

local function PlayerLevel()
    local ok, l = pcall(UnitLevel, "player")
    return ok and Num(l) or nil
end

--- The bags' food: { id, count, heal, level, wellFed, canEat },
-- best first, unusable last.
function F.Bag()
    local foods = ns.Foods or {}
    local cc = rawget(_G, "C_Container")
    local last = rawget(_G, "NUM_TOTAL_EQUIPPED_BAG_SLOTS")
        or ((rawget(_G, "NUM_BAG_SLOTS") or 4) + (rawget(_G, "NUM_REAGENTBAG_SLOTS") or 0))
    local by, list = {}, {}
    if not (cc and cc.GetContainerNumSlots and cc.GetContainerItemInfo) then return list end
    local lvl = PlayerLevel()
    for bag = 0, last do
        local okN, n = pcall(cc.GetContainerNumSlots, bag)
        for slot = 1, (okN and Num(n)) and n or 0 do
            local okI, info = pcall(cc.GetContainerItemInfo, bag, slot)
            local id = okI and type(info) == "table" and Num(info.itemID)
            local f = id and foods[id]
            if f then
                local e = by[id]
                if not e then
                    e = { id = id, count = 0, heal = f[1], level = f[3], wellFed = f[2] and true or false,
                          canEat = (lvl == nil) or f[3] <= lvl }     -- level unreadable: never greyed on a guess
                    by[id] = e
                    list[#list + 1] = e
                end
                e.count = e.count + (Num(info.stackCount) or 1)
            end
        end
    end
    local function better(a, b)
        if a.canEat ~= b.canEat then return a.canEat end
        if a.heal ~= b.heal then return a.heal > b.heal end
        if a.wellFed ~= b.wellFed then return a.wellFed end      -- same heal: the buff wins
        return a.id < b.id
    end
    table.sort(list, better)
    return list
end

-- ------------------------------------------------------------ frames

local bars = {}
F.bars = bars

local function Restore(def)
    local f = bars[def.key]
    if f then ns.RestoreAnchor(f, def.pos, "CENTER", def.dx, Y, "CENTER") end
end
for _, def in ipairs(F.BARS) do
    local fname = "FoodBarRestore_" .. def.key
    ns[fname] = function() Restore(def) end
    table.insert(ns.AnchorPositions, { key = def.pos, restore = fname })
end

local function Icon(id)
    local fn = C_Item and C_Item.GetItemIconByID
    local ok, t = false, nil
    if fn then ok, t = pcall(fn, id) end
    return ok and t or 134400
end

local function Bar(def)
    local f = bars[def.key]
    if f then return f end
    local Th = ns.Theme
    f = CreateFrame("Frame", "SalusNovusFoodBar_" .. def.key, UIParent)
    local sz = F.Size()
    f:SetSize(sz, sz)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:Hide()
    f.def = def
    f.btns = {}
    f.empty = f:CreateFontString(nil, "OVERLAY")
    ns.SetFontSafe(f.empty, 11, "OUTLINE")
    f.empty:SetPoint("LEFT", f, "LEFT", 4, 0)
    f.empty:SetText(def.empty)
    f.empty:SetTextColor(0.6, 0.6, 0.6)
    f.unlockBg = Th.SolidTex(f, "BACKGROUND", 0, 0, 0, 0.5)
    f.unlockBg:SetAllPoints()
    f.unlockBg:Hide()
    f.unlockLabel = f:CreateFontString(nil, "OVERLAY")
    ns.SetFontSafe(f.unlockLabel, 10, "OUTLINE")
    f.unlockLabel:SetPoint("BOTTOM", f, "TOP", 0, 3)
    f.unlockLabel:SetText(def.label)
    f.unlockLabel:Hide()
    bars[def.key] = f
    ns.RegisterMovable(f, def.pos, function() return "LEFT" end, function() Restore(def) end)
    f:SetScript("OnDragStart", function(self)
        -- protected (secure buttons): no drag in combat
        if ns.db and ns.db.unlocked and not InCombat() then self:StartMoving() end
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if ns.SnapMovable then ns.SnapMovable(self) end
        ns.SaveAnchor(self, def.pos)
    end)
    Restore(def)
    return f
end

local function Button(f, i)
    local b = f.btns[i]
    if b then return b end
    b = CreateFrame("Button", "SalusNovusFood_" .. f.def.key .. "_" .. i, f, "SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type", "item")
    b.edge = ns.Theme.SolidTex(b, "BACKGROUND", 0, 0, 0, 1)
    b.edge:SetAllPoints()
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.count = b:CreateFontString(nil, "OVERLAY")
    ns.SetFontSafe(b.count, 11, "OUTLINE")
    b.count:SetPoint("BOTTOMRIGHT", -2, 2)
    b.wf = ns.Theme.SolidTex(b, "OVERLAY", 0.94, 0.78, 0.29, 1)       -- Well Fed: a gold corner
    b.wf:SetSize(7, 7)
    b.wf:SetPoint("TOPLEFT", 2, -2)
    b.wf:Hide()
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

local function Paint(b, e)
    b.count:SetText(e.count ~= 1 and tostring(e.count) or "")
    local grey = not e.canEat or e.count <= 0
    b.icon:SetDesaturated(grey)
    b.icon:SetAlpha(grey and 0.5 or 1)
    if e.wellFed ~= nil then b.wf:SetShown(e.wellFed) end
end

--- Lay one bar out (out of combat only: the buttons are secure).
local function Layout(f, list)
    local sz = F.Size()
    local unlocked = ns.db and ns.db.unlocked and true or false
    for i, e in ipairs(list) do
        local b = Button(f, i)
        b.itemID = e.id
        b:SetAttribute("item", "item:" .. e.id)
        b.icon:SetTexture(Icon(e.id))
        Paint(b, e)
        b:SetSize(sz, sz)
        b:ClearAllPoints()
        b:SetPoint("LEFT", f, "LEFT", (i - 1) * (sz + GAP), 0)
        b:EnableMouse(not unlocked)                  -- a drag reaches the bar while unlocked
        b:Show()
    end
    for i = #list + 1, #f.btns do
        f.btns[i]:Hide()
        f.btns[i].itemID = nil
    end
    f.empty:SetShown(#list == 0)
    local n = #list
    f:SetSize(n > 0 and (n * sz + (n - 1) * GAP) or math.max(sz * 3, 100), sz)
    f.unlockBg:SetShown(unlocked)
    f.unlockLabel:SetShown(unlocked)
    if ns.SyncAnchorOrigin then ns.SyncAnchorOrigin(f, f.def.pos) end
end

--- In combat: counts only, on the buttons already there.
local function Recount(f, list)
    local by = {}
    for _, e in ipairs(list) do by[e.id] = e end
    for _, b in ipairs(f.btns) do
        if b:IsShown() and b.itemID then
            Paint(b, by[b.itemID] or { count = 0, canEat = true })
        end
    end
end

F.pending = false
function F.Refresh()
    local on = F.Enabled()
    if not on and not next(bars) then return end
    local lists = { food = F.Bag() }
    if InCombat() then
        F.pending = true
        for _, def in ipairs(F.BARS) do
            local f = bars[def.key]
            if f and f:IsShown() then Recount(f, lists[def.key]) end
        end
        return
    end
    F.pending = false
    for _, def in ipairs(F.BARS) do
        if on then
            local f = Bar(def)
            if ns.SetMovableScale(f, ns.AnchorScale()) then Restore(def) end
            Layout(f, lists[def.key])
            f:Show()
        elseif bars[def.key] then
            bars[def.key]:Hide()
        end
    end
end

ns.On("BAG_UPDATE_DELAYED", function() F.Refresh() end)
ns.On("PLAYER_LEVEL_UP", function() F.Refresh() end)
ns.On("PLAYER_REGEN_ENABLED", function() if F.pending then F.Refresh() end end)
ns.On("PLAYER_ENTERING_WORLD", function() if ns.db then F.Refresh() end end)
ns.RegisterApply(function() F.Refresh() end, "Food bars")
