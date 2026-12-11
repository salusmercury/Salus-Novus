--[[ Salus Novus -- GroupFilter: class filters on the Looking For Group window.

Alex (2026-11-21): Forever's group finder is the vanilla-style window
(Blizzard_GroupFinder_VanillaStyle, LFGBrowseFrame). A strip docked to its
right edge holds the nine class icons. A left click cycles a class
  off -> HAS (green: show only groups that have one)
     -> LACKS (red, greyed: show only groups without one) -> off;
a right click turns it off. Several HAS classes must ALL be present.
Tank and Healer (Alex, 2026-11-24) sit after the classes and cycle the same
way: HAS = the group has one, LACKS = it has none (it still needs one). A
member's role is the role the group assigned; a player listed alone also
counts every role they ticked.

Mechanics: LFGBrowseMixin:UpdateResultList fetches the results, passes the
array through the global LFGBrowseUtil_SortSearchResults, then draws
self.results. A post-hook on that function drops the groups that fail the
filter from the same array, in place, before the list is drawn (the way
retail's Premade Groups Filter works). Changing a filter re-runs
UpdateResultList, which re-fetches, so nothing is lost by dropping.

Never silently suppress: a group with any member whose class can't be read
(nil or a secret value) is KEPT, and the strip shows "shown/total"; the
same for roles (a member with no role assigned reads as unknown).
Part of the Quality of Life module; off, the hook passes everything and
the strip is hidden.
]]

local _, ns = ...

local G = {}
ns.GroupFilter = G

G.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
G.ROLES = { "TANK", "HEALER" }
G.HAS, G.LACKS = "has", "lacks"
local IS_ROLE = { TANK = true, HEALER = true }

local ICON = 30
local GAP = 4
local PAD = 6
local TITLE_W = 40      -- "CLASS" left of the icons
local SIDE_W = 44       -- shown/total over Reset, right of them
local ROLE_GAP = 14     -- between the classes and Tank/Healer
local CLASS_TEX = "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"
local READY = "Interface\\RaidFrame\\ReadyCheck-Ready"
local NOT_READY = "Interface\\RaidFrame\\ReadyCheck-NotReady"
-- the role icons Blizzard's own group finder draws (Blizzard_LFGVanilla_Browse.lua)
local ROLE_ATLAS = { TANK = "groupfinder-icon-role-large-tank", HEALER = "groupfinder-icon-role-large-heal" }
local ROLE_FILE = "Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES"
local ROLE_COORDS = { TANK = { 0, 19 / 64, 22 / 64, 41 / 64 }, HEALER = { 20 / 64, 39 / 64, 1 / 64, 20 / 64 } }

local function T() return ns.Theme end
local function O() return ns.db and ns.db.groupFilter end

local function Enabled() return ns.ModuleOn("qol") and true or false end

local function Store(key) return IS_ROLE[key] and "roles" or "classes" end

--- A class's or role's state: "has", "lacks" or nil.
function G.State(key)
    local o = O()
    local t = o and o[Store(key)]
    local v = type(t) == "table" and t[key]
    if v == G.HAS or v == G.LACKS then return v end
    return nil
end

function G.Set(key, v)
    local o = O()
    if not o then return end
    local st = Store(key)
    if type(o[st]) ~= "table" then o[st] = {} end
    o[st][key] = (v == G.HAS or v == G.LACKS) and v or nil
end

local function AnySet(list)
    for _, k in ipairs(list) do
        if G.State(k) then return true end
    end
    return false
end

function G.Active()
    if not Enabled() then return false end
    return AnySet(G.CLASSES) or AnySet(G.ROLES)
end

local function Readable(v) return v ~= nil and not ns.IsSecret(v) end

--- The classes in a listed group: set, or nil when any member is unreadable.
function G.Classes(id)
    local okI, info = pcall(C_LFGList.GetSearchResultInfo, id)
    if not okI or type(info) ~= "table" then return nil end
    local n = info.numMembers
    if not Readable(n) or type(n) ~= "number" then return nil end
    local out = {}
    for i = 1, n do
        local okP, p = pcall(C_LFGList.GetSearchResultPlayerInfo, id, i)
        local cls = okP and type(p) == "table" and p.classFilename
        if not Readable(cls) or type(cls) ~= "string" then return nil end
        out[cls] = true
    end
    return out
end

local ROLE_NAMES = { TANK = true, HEALER = true, DAMAGER = true }
local TICKED = { tank = "TANK", healer = "HEALER", dps = "DAMAGER" }

--- The roles in a listed group: set, or nil when any member's is unreadable
-- (a secret, or no role assigned).
function G.Roles(id)
    local okI, info = pcall(C_LFGList.GetSearchResultInfo, id)
    if not okI or type(info) ~= "table" then return nil end
    local n = info.numMembers
    if not Readable(n) or type(n) ~= "number" then return nil end
    local out = {}
    for i = 1, n do
        local okP, p = pcall(C_LFGList.GetSearchResultPlayerInfo, id, i)
        if not okP or type(p) ~= "table" then return nil end
        local known = false
        local r = p.assignedRole
        if Readable(r) and ROLE_NAMES[r] then out[r] = true known = true end
        -- listed alone: every role they ticked
        local t = n == 1 and p.lfgRoles
        if type(t) == "table" then
            for k, role in pairs(TICKED) do
                local v = t[k]
                if Readable(v) and v == true then out[role] = true known = true end
            end
        end
        if not known then return nil end
    end
    return out
end

local function Fails(list, have)
    for _, k in ipairs(list) do
        local s = G.State(k)
        if s == G.HAS and not have[k] then return true end
        if s == G.LACKS and have[k] then return true end
    end
    return false
end

--- Does a listed group pass the class and role filters? (unreadable: yes;
-- classes and roles are read apart, so one unreadable doesn't skip the other)
function G.Pass(id)
    if not G.Active() then return true end
    if AnySet(G.CLASSES) then
        local have = G.Classes(id)
        if have and Fails(G.CLASSES, have) then return false end
    end
    if AnySet(G.ROLES) then
        local have = G.Roles(id)
        if have and Fails(G.ROLES, have) then return false end
    end
    return true
end

G.total, G.shown = 0, 0

--- The post-hook: drop the failing groups from Blizzard's array in place.
--- A group that has delisted (Blizzard keeps it in the list, greyed,
-- until the next search; Alex, 2026-11-21: drop it).
function G.Delisted(id)
    local ok, info = pcall(C_LFGList.GetSearchResultInfo, id)
    if not ok or type(info) ~= "table" then return false end
    local d = info.isDelisted
    -- secret (Alex's screenshot, 2026-11-22: comparing it throws): can't
    -- tell, so the group stays -- never hidden on a guess
    if ns.IsSecret(d) then return false end
    return d == true
end

function G.Filter(results)
    if type(results) ~= "table" then return end
    G.total = #results
    if Enabled() then
        local active = G.Active()
        for i = #results, 1, -1 do
            local id = results[i]
            if G.Delisted(id) or (active and not G.Pass(id)) then table.remove(results, i) end
        end
    end
    G.shown = #results
    if G.UpdateStrip then G.UpdateStrip() end
end

--- Re-run Blizzard's list (re-fetches, so dropped groups come back).
function G.Refilter()
    local f = rawget(_G, "LFGBrowseFrame")
    if f and f.UpdateResultList and f:IsShown() and not f.searching then
        pcall(f.UpdateResultList, f)
    end
    if G.UpdateStrip then G.UpdateStrip() end
end

-- ------------------------------------------------------------- strip

local strip

local function Paint(b)
    local s = G.State(b.cls)
    b.icon:SetDesaturated(s == G.LACKS)
    b.icon:SetAlpha(s == G.LACKS and 0.6 or 1)
    if s == G.HAS then
        b.edge:SetColor(0.2, 0.85, 0.3, 1)
        b.mark:SetTexture(READY)
        b.mark:Show()
    elseif s == G.LACKS then
        b.edge:SetColor(0.9, 0.2, 0.2, 1)
        b.mark:SetTexture(NOT_READY)
        b.mark:Show()
    else
        b.edge:SetColor(0, 0, 0, 1)
        b.mark:Hide()
    end
end

function G.Cycle(cls, button)
    local s = G.State(cls)
    if button == "RightButton" then
        s = nil
    elseif s == nil then
        s = G.HAS
    elseif s == G.HAS then
        s = G.LACKS
    else
        s = nil
    end
    G.Set(cls, s)
    G.Refilter()
end

function G.Reset()
    for _, c in ipairs(G.CLASSES) do G.Set(c, nil) end
    for _, r in ipairs(G.ROLES) do G.Set(r, nil) end
    G.Refilter()
end

local function RoleIcon(tex, role)
    local atlas = ROLE_ATLAS[role]
    local okA = tex.SetAtlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)
    if okA then tex:SetAtlas(atlas) return end
    tex:SetTexture(ROLE_FILE)
    local c = ROLE_COORDS[role]
    tex:SetTexCoord(c[1], c[2], c[3], c[4])
end

local function ClassButton(parent, cls, i, x)
    local b = CreateFrame("Button", "SalusNovusGroupFilter" .. cls, parent)
    b.cls = cls
    b:SetSize(ICON, ICON)
    b:SetPoint("LEFT", parent, "LEFT", x or (PAD + TITLE_W + (i - 1) * (ICON + GAP)), 0)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    local tc = rawget(_G, "CLASS_ICON_TCOORDS") and CLASS_ICON_TCOORDS[cls]
    if IS_ROLE[cls] then
        RoleIcon(b.icon, cls)
        tc = nil
    else
        b.icon:SetTexture(CLASS_TEX)
    end
    if tc then
        -- trim the round frame the sheet draws around each icon
        local l, r, t, bt = tc[1], tc[2], tc[3], tc[4]
        local dx, dy = (r - l) * 0.08, (bt - t) * 0.08
        b.icon:SetTexCoord(l + dx, r - dx, t + dy, bt - dy)
    end
    b.edge = T().Border(b)
    b.edge:Layout(b, 1, -1)
    b.edge:Show()
    b.mark = b:CreateTexture(nil, "OVERLAY", nil, 7)
    b.mark:SetAllPoints()           -- the whole icon (Alex, 2026-11-21: big, not a corner badge)
    b:SetScript("OnClick", function(self, button) G.Cycle(self.cls, button) end)
    return b
end

local function BuildStrip(host)
    if strip then return strip end
    local Th = T()
    strip = CreateFrame("Frame", "SalusNovusGroupFilter", host)
    -- under the window (Alex, 2026-11-21: on its right edge it covered the side tabs)
    local classW = #G.CLASSES * (ICON + GAP) - GAP
    local iconsW = classW + ROLE_GAP + #G.ROLES * (ICON + GAP) - GAP
    strip:SetSize(PAD + TITLE_W + iconsW + GAP + SIDE_W + PAD, ICON + PAD * 2)
    strip:SetPoint("TOP", host, "BOTTOM", 0, -2)
    strip.bg = Th.SolidTex(strip, "BACKGROUND", Th.BG[1], Th.BG[2], Th.BG[3], 0.92)
    strip.bg:SetAllPoints()
    local e = Th.Border(strip)
    e:Layout(strip, 1, -1)
    e:SetColor(0, 0, 0, 1)
    e:Show()
    strip.title = Th.MakeText(strip, 10, Th.TEXT_DIM, "OUTLINE")
    strip.title:SetPoint("LEFT", strip, "LEFT", PAD, 0)
    strip.title:SetJustifyH("LEFT")
    strip.title:SetText("CLASS")
    strip.btns = {}
    for i, cls in ipairs(G.CLASSES) do strip.btns[cls] = ClassButton(strip, cls, i) end
    for i, role in ipairs(G.ROLES) do
        strip.btns[role] = ClassButton(strip, role, i,
            PAD + TITLE_W + classW + ROLE_GAP + (i - 1) * (ICON + GAP))
    end
    local sideX = PAD + TITLE_W + iconsW + GAP
    strip.count = Th.MakeText(strip, 10, Th.TEXT_DIM, "OUTLINE")
    strip.count:SetPoint("TOP", strip, "TOPLEFT", sideX + SIDE_W / 2, -PAD)
    strip.count:SetJustifyH("CENTER")
    strip.reset = CreateFrame("Button", "SalusNovusGroupFilterReset", strip)
    strip.reset:SetSize(SIDE_W, 16)
    strip.reset:SetPoint("BOTTOM", strip, "BOTTOMLEFT", sideX + SIDE_W / 2, PAD - 2)
    strip.reset.text = Th.MakeText(strip.reset, 10, Th.TEXT, "OUTLINE")
    strip.reset.text:SetPoint("CENTER")
    strip.reset.text:SetJustifyH("CENTER")
    strip.reset.text:SetText("Reset")
    strip.reset:SetScript("OnClick", function() G.Reset() end)
    return strip
end

function G.UpdateStrip()
    if not strip then return end
    strip:SetShown(Enabled())
    for _, b in pairs(strip.btns) do Paint(b) end
    local active = G.Active()
    strip.count:SetText(active and (G.shown .. "/" .. G.total) or "")
    strip.reset:SetShown(active)
end
G.Strip = function() return strip end                     -- test seam

-- ----------------------------------------------------------- install

local hooked
function G.Install()
    if hooked then return true end
    local host = rawget(_G, "LFGBrowseFrame")
    if type(rawget(_G, "LFGBrowseUtil_SortSearchResults")) ~= "function" or not host then return false end
    hooked = true
    hooksecurefunc("LFGBrowseUtil_SortSearchResults", function(results)
        local ok, err = pcall(G.Filter, results)
        if not ok then ns.Print("Group filter error: " .. tostring(err)) end
    end)
    BuildStrip(host)
    host:HookScript("OnShow", function() G.UpdateStrip() end)
    G.UpdateStrip()
    return true
end

ns.On("ADDON_LOADED", function(name)
    if name == "Blizzard_GroupFinder_VanillaStyle" or name == "SalusNovus" then G.Install() end
end)
ns.On("PLAYER_LOGIN", function() G.Install() end)

-- A listed group delists while the window is open: Blizzard only greys its
-- row, so re-run the list to drop it.
ns.On("LFG_LIST_SEARCH_RESULT_UPDATED", function(id)
    local f = rawget(_G, "LFGBrowseFrame")
    if not (hooked and Enabled() and f and f:IsShown() and type(f.results) == "table") then return end
    if not G.Delisted(id) then return end
    for _, r in ipairs(f.results) do
        if r == id then G.Refilter() return end
    end
end)

local function Apply()
    if G.Install() then G.Refilter() end
end
ns.RegisterApply(Apply, "GroupFilter")
