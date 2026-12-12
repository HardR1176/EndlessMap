--[[
Endless Map - GuestMaps.lua (1.9.2-beta1: the no-writes view, docs/no-writes-view.md section 6; WoW Forever and Classic Era)

Other add-ons' own map layers in Endless Map's view. An add-on that draws on the game's world map with a data provider of
its own (WorldMapFrame:AddDataProvider - Ginvite's guild members, HandyNotes' nodes) has its pins on the game's canvas,
which the view keeps hidden (alpha 0) under its own: none of them was seen. A player's report on 1.9.1 (2026-12-10): "my
guild members are no longer displayed on the world map, which is a feature provided by GInvite. As soon as I disable
Endless Map, the guild member icons reappear." (Ginvite 1.3.4, UI/MapPins.lua: a MapCanvasDataProviderMixin provider,
its own pin template GinviteOSMapPinTemplate, each member's place on the map shown through C_Map.GetMapPosFromWorldPos.)
HereBeDragons' icons (Questie's) are IconHost.lua's; this file takes every other add-on's provider.

THE GUEST MAPS. For each map the view shows, a map of ours made of Blizzard's own MapCanvasMixin (Blizzard_MapCanvas.lua):
its pin pools, pin frame levels, events, provider calls and pin handling are Blizzard's code, as on the game's map. Each
other add-on's provider has a guest there - a table reading the original through __index (its methods and settings) with
its own owning map - added as the game's map adds one (AddDataProvider -> OnAdded). Only the geometry is ours, in place of
Blizzard's scroll container (the stand-in SC below, every call MapCanvasMixin makes of it): the canvas (Child) has the
map's art width and our rect's proportions, stands over that map's rect in our view and is scaled as Blizzard's scroll
container scales it (Child:SetScale, the canvas scale pins divide by) - so a pin stands at its place at every zoom, sized
as on the game's map (the holder: the game's container over our layer, IconHost.lua's ratio; the zoom percent: the map's
own zoom in its range of Blizzard's zoom levels, IconHost.lua ZoomRange). Nothing of the game's map is written (C1).

WHICH MAPS: those in view shown at this zoom (their own zoom at least their fit - Core.lua ZoomOf, as IconHost.lua
Decide), the world map when none is. A place several of them hold (a zone and its continent, two zones' rects that
overlap) gets the same pin from each, on the same spot: the deepest map's (the smallest) is kept, per template and spot;
the others are hidden while it shows (hiddenHere: only those - a pin its provider hid stays the provider's). Maps that
leave the view are kept (KEEP, the oldest given up first), their pins ready when the view comes back.

WHICH PROVIDERS: the tables in WorldMapFrame.dataProviders another add-on made - every field of theirs tainted, by that
add-on (issecurevariable: Blizzard's providers are made by Blizzard's code; another add-on's hook taints only the field
it hooks) -, not ours, not a HereBeDragons provider (IconHost.lua Owns). Looked for at each opening of the map.

ONLY LAYERS DRAWN THROUGH THEIR MAP (1.9.2-beta3): a provider that draws on the map it is given reads it (self:GetMap()
- Blizzard's way, Ginvite's). One that draws on WorldMapFrame itself whatever map it was given (ProfessionMaster's pin and
gathering nodes: PlacePin / PlaceNodePins on WorldMapFrame's canvas) never does: a guest of it shows nothing of ours and
each of its calls redraws the game's hidden map - on a guest map's every refresh and zoom, the view laggy (the author,
2026-12-10: "the map is kind alaggy when i drag it around, i really notise it when going from EK to Kal"). So a guest
notes a read of its owning map (owningMap, through __index - GetMap reads it); a provider whose first refresh on a guest
map read none is parked: its guests removed without a call of its code (Unguest - Blizzard's bookkeeping of
RemoveDataProvider, not the provider's RemoveAllData), no guest until the next opening of the map tries it once again (a
provider that read nothing as it had nothing to draw then).

ONLY WHERE ITS PINS BELONG (1.9.3-beta1): a provider that draws through its map but takes the map's ID from the game's
map (Leatrix Maps 1.15.149's points of interest, Leatrix_Maps.lua LeaMix:RefreshAllData - `WorldMapFrame.mapID`, never
its map's GetMapID) put the game map's zone's dungeons, flight points, spirit healers and zone crossings on every guest
map: on a continent, the world, another zone - at that zone's places. A player's report on 1.9.2 (2026-12-11): "theres
weird buttons". So a guest notes too whether its provider's refresh asked the map it is given for its ID (the guest map's
GetMapID, in a refresh of the provider's own - traced). One that asked is a guest on every map in view (Ginvite: map:
GetMapID()); one that drew through its map without asking is "here": a guest only on the map of the game map's ID (the
zone its pins are made for - what the game's own map showed of it before the no-writes view), moved with the game's map.
A "here" provider that asks later (Ginvite's pins turned on: it reads the ID only when it draws) is a guest everywhere
from then on; one that never does is tried again at the next opening of the map, as a parked one.

KEEPING UP: the original's RefreshAllData (its add-on's own redraws: Ginvite on a new position, HandyNotes on a setting)
and (1.9.3-beta6) its every other Refresh... function (HandyNotes' RefreshPlugin) are post-hooked: every guest map refreshes at the next frame - one in view at once, one kept away when it comes back. The
guests' own events and OnUpdates run on their guest map as on the game's; the map closed, their OnHide.

IN COMBAT no provider's code runs from ours: a new pin passes the right button through (MapCanvasMixin:AcquirePin ->
CheckMouseButtonPassthrough -> SetPassThroughButtons), which the game refuses to anything tainted in a fight (Core.lua
park: the 1.8.0 report). Only the geometry follows the view; refreshes, events and OnUpdates wait for the fight's end.

COST: nothing without another add-on's provider drawn through its map (a parked one: one call at each opening). With one, per frame the view moves: each guest map in view placed and
scaled, and on a zoom its pins scaled (Blizzard's OnCanvasScaleChanged, as the game's map does on its own zoom).
]]
local ADDON, ns = ...
if ns.inert then return end -- (1.3.1: another copy of the add-on runs - OneCopy.lua)

local GM = {}
ns.GuestMaps = GM

local pairs, ipairs, type, next, wipe, setmetatable, floor = pairs, ipairs, type, next, wipe, setmetatable, math.floor

local WORLD = 947 -- (the world map: Util.lua ns.WORLD_MAP_ID)
local ZOOM_EPS = 1e-4 -- (Core.lua Holds: a map shows a view from its fit)
local KEEP = 24 -- guest maps kept out of view

local verdict = setmetatable({}, { __mode = "k" }) -- provider -> its add-on's name, or false (Blizzard's, ours, HBD's)
local originals = {} -- another add-on's provider -> { owner = its add-on, mode = nil (to try) | "guest" | "here" | "parked" }
local asked = setmetatable({}, { __mode = "k" }) -- provider -> true: a guest of it read its owning map
local idAsked = setmetatable({}, { __mode = "k" }) -- provider -> true: in its refresh, a guest map's ID asked for
local running -- the provider whose refresh (RefreshAllData / OnMapChanged) runs on a guest map now
local gameMap -- the game map's ID at the last pass (a "here" provider's guest moves with it)
local OWNING = {} -- (a guest's own key for its owning map: read through __index, noted)
local maps = {}      -- map ID -> its guest map
local away = {}      -- the guest maps out of view, the oldest first
local spare = {}     -- guest maps of no map
local inView = {}    -- the guest maps in view this pass, the deepest first
local hiddenHere = setmetatable({}, { __mode = "k" }) -- pins hidden here as another map's copy
local claimed = {}
local layer, holder, driver
local passWanted, regenWaiting = false, false
local ratio = 1

---------------------------------------------------------------------------
-- The stand-in for Blizzard's scroll container: what MapCanvasMixin asks of self.ScrollContainer (Blizzard_MapCanvas.lua
-- :758-1000; MapCanvas_ScrollContainerMixin.lua's answers) - the canvas, its scale and zoom are ours; the game's map
-- does not move with a provider of a guest map (Pan / Zoom: none - the view is the player's)
---------------------------------------------------------------------------
local function nop() end
local function no() return false end
local SC = {
    MarkCanvasDirty = function(self) self.map.scaleDirty = true end,
    SetMapID = nop,
    AdjustDetailLayerAlpha = nop,
    GetCanvasScale = function(self) return self.Child:GetScale() end,
    GetCanvasZoomPercent = function(self) return self.map.percent or 0 end,
    HasZoomLevels = function() return true end,
    IsZoomingIn = no, IsZoomingOut = no,
    IsAtMaxZoom = function(self) return (self.map.percent or 0) >= 1 end,
    IsAtMinZoom = function(self) return (self.map.percent or 0) <= 0 end,
    ZoomIn = nop, ZoomOut = nop, ResetZoom = nop, InstantPanAndZoom = nop, SetPanTarget = nop, SetZoomTarget = nop,
    SetMouseWheelZoomMode = nop, SetShouldZoomInOnClick = nop, SetShouldNavigateOnClick = nop, SetShouldPanOnClick = nop,
    SetShouldZoomInstantly = nop, SetShouldNavigateIgnoreZoneMapPositionData = nop,
    ShouldZoomInOnClick = no, ShouldNavigateOnClick = no, ShouldPanOnClick = no, ShouldZoomInstantly = no,
    ShouldNavigateIgnoreZoneMapPositionData = no,
    IsMouseMotionFocus = no, -- (the canvas takes no mouse: the view's catcher has it)
    NormalizeHorizontalSize = function(self, size) return size / self.Child:GetWidth() end,
    DenormalizeHorizontalSize = function(self, size) return size * self.Child:GetWidth() end,
    NormalizeVerticalSize = function(self, size) return size / self.Child:GetHeight() end,
    DenormalizeVerticalSize = function(self, size) return size * self.Child:GetHeight() end,
    -- (the cursor on the map, 0 - 1 from its top left; MapCanvas_ScrollContainerMixin.lua GetNormalizedCursorPosition)
    GetNormalizedCursorPosition = function(self)
        local c = self.Child
        local x, y = GetCursorPosition()
        local s = c:GetEffectiveScale()
        local l, t = c:GetLeft(), c:GetTop()
        if not (l and t and s and s > 0) then return 0.5, 0.5 end
        return (x / s - l) / c:GetWidth(), (t - y / s) / c:GetHeight()
    end,
    GetNormalizedGamepadCursorPosition = function(self) return self:GetNormalizedCursorPosition() end,
    -- (the part of the map in view, normalized: MapCanvas_ScrollContainerMixin.lua GetViewRect)
    GetViewRect = function(self)
        local m = self.map
        local l, r, t, b = 0, 1, 0, 1
        if m.vx and m.vw and m.vw > 0 then
            l, t = -m.vx / m.vw, -m.vy / m.vh
            r, b = l + layer:GetWidth() / m.vw, t + layer:GetHeight() / m.vh
        end
        return CreateRectangle(l, r, t, b)
    end,
}
local SC_META = { __index = SC }

---------------------------------------------------------------------------
-- A guest map: Blizzard's MapCanvasMixin on a frame of ours, our geometry in place of its art
---------------------------------------------------------------------------
local function EachProvider(m, method)
    secureexecuterange(m.dataProviders, function(dp, _included, name)
        local f = dp[name]
        if f then f(dp) end
    end, method)
end

local BlizzOnEvent, BlizzOnUpdate
local function OnEvent(m, event, ...)
    if InCombatLockdown() then -- (no provider's code in a fight: the map refreshes after it)
        m.stale = true
        regenWaiting = true
        return
    end
    BlizzOnEvent(m, event, ...)
end
local function OnUpdate(m, elapsed)
    if not InCombatLockdown() then BlizzOnUpdate(m, elapsed) end
end

local function NewMap()
    local m = CreateFrame("Frame", nil, holder)
    m:SetSize(1, 1)
    m:SetPoint("TOPLEFT", holder, "TOPLEFT")
    m:EnableMouse(false)
    local c = CreateFrame("Frame", nil, m)
    c:EnableMouse(false)
    m.ScrollContainer = setmetatable({ Child = c, map = m }, SC_META)
    m.BorderFrame = CreateFrame("Frame", nil, m) -- (MapCanvasMixin:EvaluateLockReasons; never shown, no mouse)
    m.BorderFrame:Hide()
    Mixin(m, MapCanvasMixin)
    BlizzOnEvent = BlizzOnEvent or m.OnEvent
    BlizzOnUpdate = BlizzOnUpdate or m.OnUpdate
    -- (ours over Blizzard's: no art, no insets - the view draws the map; a new map ID refreshes at the next pass)
    m.SetMapID = function(self, id)
        if self.mapID == id then return end
        self.mapID, self.mapArtID = id, C_Map.GetMapArtID(id)
        self.expandedMapInsetsByMapID = {}
        self.mapNew, self.stale, self.cw = true, true, nil
    end
    -- (MapCanvasMixin:GetMapID; asked in a provider's own refresh: that provider draws for the map it is given)
    m.GetMapID = function(self)
        if running then idAsked[running] = true end
        return self.mapID
    end
    m.RefreshAll = function(self, fromOnShow) self:RefreshAllDataProviders(fromOnShow) end
    m.RefreshDetailLayers = nop
    m.RefreshInsets = nop
    m.ResetInsets = nop
    m.AreDetailLayersLoaded = function() return true end
    m.GetGlobalPinScale = function() return WorldMapFrame:GetGlobalPinScale() end -- (the player's map setting)
    -- (a pin acquired is its provider's again: hidden here as another map's copy no longer - OnePerSpot decides anew)
    local acquire = m.AcquirePin
    m.AcquirePin = function(self, ...)
        local pin = acquire(self, ...)
        if pin then hiddenHere[pin] = nil end
        return pin
    end
    m:OnLoad()
    m.guests = {}
    m:SetScript("OnEvent", OnEvent)
    m:SetScript("OnUpdate", OnUpdate)
    m:Hide()
    return m
end

-- a guest of dp: dp's methods and fields through __index, its own owning map - each read of it noted (asked); its
-- refreshes traced (running: a guest map's ID asked in them is dp's - idAsked)
local TRACED = { RefreshAllData = true, OnMapChanged = true }
local function NewGuest(dp)
    local traced = {}
    return setmetatable({}, {
        __index = function(t, k)
            if k == "owningMap" then
                asked[dp] = true
                return rawget(t, OWNING)
            end
            local v = dp[k]
            if TRACED[k] and type(v) == "function" then
                local w = traced[k]
                if not w or w.f ~= v then
                    w = { f = v }
                    w.call = function(self, ...)
                        local was = running
                        running = dp
                        v(self, ...)
                        running = was
                    end
                    traced[k] = w
                end
                return w.call
            end
            return v
        end,
        __newindex = function(t, k, v)
            if k == "owningMap" then rawset(t, OWNING, v) else rawset(t, k, v) end
        end,
    })
end

-- a guest off m with no call of its provider's code (MapCanvasMixin:RemoveDataProvider's bookkeeping and
-- MapCanvasDataProviderMixin:OnRemoved's - its events -, without RemoveAllData: it drew nothing on m)
local function Unguest(m, g)
    m.dataProviders[g] = nil
    local events = rawget(g, "registeredEvents")
    if events and m.RemoveDataProviderEvent then
        for event in pairs(events) do m:RemoveDataProviderEvent(event) end
    end
end

local function Parked(dp)
    local o = originals[dp]
    return o ~= nil and o.mode == "parked"
end

-- any provider to have guests (not parked)
local function Active()
    for dp in pairs(originals) do
        if not Parked(dp) then return true end
    end
    return false
end

-- a guest of dp on m: not a parked provider's; a "here" one's on the game map's ID only
local function Hosts(dp, m)
    local o = originals[dp]
    if not o or o.mode == "parked" then return false end
    return o.mode ~= "here" or m.mapID == WorldMapFrame:GetMapID()
end

-- each original provider's guest on m where it belongs (Hosts), and no guest of one gone (no provider's code in a fight).
-- A "here" provider's guest leaving a map takes its pins with it (RemoveDataProvider: its RemoveAllData)
local function SyncGuests(m)
    for dp in pairs(originals) do
        if not m.guests[dp] and Hosts(dp, m) then
            local g = NewGuest(dp)
            m.guests[dp] = g
            m:AddDataProvider(g) -- (OnAdded: the guest's owning map is m)
            m.stale = true
        end
    end
    for dp, g in pairs(m.guests) do
        if Parked(dp) then
            m.guests[dp] = nil
            Unguest(m, g)
        elseif not Hosts(dp, m) then
            m.guests[dp] = nil
            m:RemoveDataProvider(g)
        end
    end
end

-- after a refresh of m: each provider tried there for the first time drew through its map (it read it) and for it (it
-- asked its ID) - a guest everywhere; drew through it for the game map's zone - "here", its guests off the other maps;
-- or it is parked, its guests off every guest map. A "here" provider that asked the ID since: a guest everywhere
local function Judge(m)
    for dp in pairs(m.guests) do
        local o = originals[dp]
        if o and o.mode == nil then
            if asked[dp] and idAsked[dp] then
                o.mode = "guest"
            elseif asked[dp] then
                o.mode = "here"
                for _, mm in pairs(maps) do
                    local g = mm.guests[dp]
                    if g and not Hosts(dp, mm) then
                        mm.guests[dp] = nil
                        mm:RemoveDataProvider(g)
                    end
                end
            else
                o.mode = "parked"
                for _, mm in pairs(maps) do
                    local g = mm.guests[dp]
                    if g then
                        mm.guests[dp] = nil
                        Unguest(mm, g)
                    end
                end
            end
        elseif o and o.mode == "here" and idAsked[dp] then
            o.mode = "guest"
            for _, mm in pairs(maps) do mm.stale = true end
            passWanted = true
        end
    end
end

-- a refresh as the game's map makes one: a new map tells its providers (OnMapChanged), else they refresh; then OnShow,
-- as the game's map gives it after its own (MapCanvasMixin:OnShow)
local function Refresh(m)
    running = nil -- (a provider's refresh that broke off with an error left it set)
    SyncGuests(m)
    if m.mapNew then
        m.mapNew = false
        m:OnMapChanged()
    else
        m:RefreshAllDataProviders()
    end
    Judge(m)
    m.stale = false
    if not m.told then
        m.told = true
        EachProvider(m, "OnShow")
    end
    m.scaleDirty = true
end

local function Take(id)
    local m = table.remove(spare)
    if not m then
        -- the oldest kept away gives up its map (its pins go with the next refresh, for the new map's)
        if #away >= KEEP then
            m = table.remove(away, 1)
            maps[m.mapID] = nil
        else
            m = NewMap()
        end
    end
    m:SetMapID(id)
    maps[id] = m
    return m
end

---------------------------------------------------------------------------
-- The pass: which maps, where, how big; one pin per spot
---------------------------------------------------------------------------
local function Deeper(a, b)
    if a.area ~= b.area then return a.area < b.area end
    return a.id < b.id
end

local function Wanted(out)
    wipe(out)
    local core = ns.Core
    for _, e in ipairs(core.MapsInView()) do
        if e.id ~= WORLD and core.ZoomOf(e) >= 1 - ZOOM_EPS then out[#out + 1] = e end
    end
    if #out == 0 and ns.maps[WORLD] then out[1] = ns.maps[WORLD] end
    table.sort(out, Deeper)
    return out
end

local function Percent(e)
    local lo, hi = ns.IconHost.ZoomRange(e.id)
    if not (lo and hi) or hi <= lo then return 0 end
    return (ns.Core.ZoomOf(e) - lo) / (hi - lo)
end

-- m over e's rect: the canvas at the art's width and the rect's proportions, scaled and placed in the holder's units (a
-- change of scale, size or zoom percent: its pins scaled again - Rescale)
local function Place(m, e)
    local WTL = ns.Core.WorldToLayer
    local ax, ay = WTL(e.x0, e.y0)
    local bx, by = WTL(e.x1, e.y1)
    local w, h = bx - ax, by - ay
    if not (w > 0 and h > 0) then return end
    local c = m.ScrollContainer.Child
    local cw, ch = e.lw, e.lw * h / w
    if m.cw ~= cw or math.abs((m.ch or 0) - ch) > 1e-6 then
        m.cw, m.ch = cw, ch
        c:SetSize(cw, ch)
        m.scaleDirty = true
    end
    local k = w / (ratio * cw)
    if m.k ~= k then
        m.k = k
        c:SetScale(k)
        m.scaleDirty = true
    end
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", holder, "TOPLEFT", ax / ratio / k, -ay / ratio / k)
    m.vx, m.vy, m.vw, m.vh = ax, ay, w, h
    local p = Percent(e)
    if m.percent ~= p then
        m.percent = p
        m.scaleDirty = true
    end
end

-- Blizzard's own step after its canvas scale changed (MapCanvas_ScrollContainerMixin.lua:367, :706): pins and providers
-- told; in a fight the pins only - their own scale and place, no provider's code
local function Rescale(m, fight)
    if not m.scaleDirty then return end
    m.scaleDirty = false
    if fight then
        m:ExecuteOnAllPins(function(pin) pin:OnCanvasScaleChanged() end)
    else
        m:OnCanvasScaleChanged()
    end
end

-- One pin per template and spot: the deepest map's (inView is in that order); a copy of it on a bigger map hidden
local function Spots(m, WTL)
    local e = m.entry
    local x0, y0, dx, dy = e.x0, e.y0, e.x1 - e.x0, e.y1 - e.y0
    for template in pairs(m.pinPools) do
        for pin in m:EnumeratePinsByTemplate(template) do
            local nx, ny = pin.normalizedX, pin.normalizedY
            if nx and ny and not pin.insetIndex and (hiddenHere[pin] or pin:IsShown()) then
                local px, py = WTL(x0 + nx * dx, y0 + ny * dy)
                local key = template .. ":" .. floor(px + 0.5) .. ":" .. floor(py + 0.5)
                local owner = claimed[key]
                if owner and owner ~= m then
                    if not hiddenHere[pin] then
                        hiddenHere[pin] = true
                        pin:Hide()
                    end
                else
                    claimed[key] = m
                    if hiddenHere[pin] then
                        hiddenHere[pin] = nil
                        pin:Show()
                    end
                end
            end
        end
    end
end

local function OnePerSpot()
    wipe(claimed)
    local WTL = ns.Core.WorldToLayer
    for _, m in ipairs(inView) do
        if not m.mapNew then Spots(m, WTL) end -- (a map not refreshed yet holds another map's pins)
    end
end

-- every guest map out of sight, kept away (none shown runs Blizzard's per-frame map code - MapCanvasMixin:OnUpdate - for
-- nothing: the providers all parked)
local function HideAll()
    for _, m in ipairs(inView) do
        m:Hide()
        away[#away + 1] = m
    end
    wipe(inView)
end

local wantList = {}
local function Pass()
    passWanted = false
    if not (layer and layer:IsVisible() and ns.LeaveMap() and Active()) then return end
    local r = WorldMapFrame.ScrollContainer:GetEffectiveScale() / layer:GetEffectiveScale()
    if r ~= ratio then
        ratio = r
        holder:SetScale(r)
        for _, m in pairs(maps) do m.k = nil end
    end
    local fight = InCombatLockdown()
    -- (the game's map on another zone: a "here" provider's guest to move - the maps that hold it or should, refreshed)
    local id = WorldMapFrame:GetMapID()
    if id ~= gameMap then
        gameMap = id
        for dp, o in pairs(originals) do
            if o.mode == "here" then
                for _, m in pairs(maps) do
                    if (m.guests[dp] ~= nil) ~= Hosts(dp, m) then m.stale = true end
                end
            end
        end
    end
    local want = Wanted(wantList)
    local now = {}
    for _, e in ipairs(want) do now[e.id] = true end
    -- the maps that left the view: kept away, the newest last
    for i = #inView, 1, -1 do
        local m = inView[i]
        if not now[m.mapID] then
            m:Hide()
            away[#away + 1] = m
        end
    end
    wipe(inView)
    for _, e in ipairs(want) do
        local m = maps[e.id]
        if m then
            for i = #away, 1, -1 do
                if away[i] == m then table.remove(away, i) break end
            end
        else
            m = Take(e.id)
        end
        m.entry = e
        inView[#inView + 1] = m
        Place(m, e) -- (first: a refresh places its pins on the canvas's size - MapCanvasMixin:ApplyPinPosition)
        if m.stale or m.mapNew or not m.told then
            if fight then regenWaiting = true else Refresh(m) end
        end
        Rescale(m, fight)
        -- (a map given a new map ID in a fight still holds its old map's pins: shown after its refresh)
        m:SetShown(not m.mapNew)
    end
    -- ((1.9.2-beta4) the providers' first try parked them all: no guest map shown - the stamp of beta3 in the author's
    -- client: "ProfessionMaster (draws on the game's map itself: not shown); 3 guest maps, 3 in view")
    if not Active() then
        HideAll()
        return
    end
    OnePerSpot()
end

---------------------------------------------------------------------------
-- The providers: found, hooked, gone
---------------------------------------------------------------------------
local function Changed(dp)
    return function(self)
        if self ~= dp or Parked(dp) then return end -- (a guest's own refresh runs through the hook too: __index)
        for _, m in pairs(maps) do m.stale = true end
        passWanted = true
    end
end

local function OwnerOf(dp)
    local v = verdict[dp]
    if v ~= nil then return v end
    v = false
    if type(dp) == "table" and not (ns.IconHost and ns.IconHost.Owns(dp)) and type(dp.RefreshAllData) == "function" then
        local owner
        for k, val in pairs(dp) do
            if type(k) == "string" and (type(val) == "function" or type(val) == "table") then
                local secure, by = issecurevariable(dp, k)
                if secure then
                    owner = nil
                    break
                end
                owner = owner or by
            end
        end
        if owner and owner ~= ADDON then v = owner end
    end
    verdict[dp] = v
    return v
end

local function Discover()
    if ns.IconHost and ns.IconHost.Discover then ns.IconHost.Discover() end
    local seen, changed = {}, false
    for dp in pairs(WorldMapFrame.dataProviders or {}) do
        local owner = OwnerOf(dp)
        if owner then
            seen[dp] = true
            if not originals[dp] then
                originals[dp] = { owner = owner }
                hooksecurefunc(dp, "RefreshAllData", Changed(dp))
                -- ((1.9.3-beta6) a redraw of its own by another name: HandyNotes' RefreshPlugin, on a note added or a
                -- plugin turned on - HandyNotes.lua UpdateWorldMapPlugin - never through RefreshAllData)
                for k, v in pairs(dp) do
                    if type(k) == "string" and k ~= "RefreshAllData" and k:find("^Refresh") and type(v) == "function" then
                        hooksecurefunc(dp, k, Changed(dp))
                    end
                end
                changed = true
            end
        end
    end
    for dp in pairs(originals) do
        if not seen[dp] then
            originals[dp] = nil
            changed = true
        end
    end
    if changed then
        for _, m in pairs(maps) do m.stale = true end
        passWanted = true
    end
end

---------------------------------------------------------------------------
-- The frames; the map opening and closing; the fight's end
---------------------------------------------------------------------------
local function Setup()
    if driver then return true end
    layer = ns.Core and ns.Core.IconLayer and ns.Core.IconLayer()
    if not layer then return false end
    holder = CreateFrame("Frame", nil, layer)
    holder:SetSize(1, 1)
    holder:SetPoint("TOPLEFT", layer, "TOPLEFT")
    holder:EnableMouse(false)
    driver = CreateFrame("Frame", nil, layer)
    driver:SetScript("OnShow", function() passWanted = true end)
    driver:SetScript("OnUpdate", function() if passWanted then Pass() end end)
    ns.Core.OnViewChanged(function() if Active() then Pass() end end)
    driver:RegisterEvent("PLAYER_REGEN_ENABLED")
    driver:SetScript("OnEvent", function()
        if regenWaiting then
            regenWaiting = false
            passWanted = true
        end
    end)
    return true
end

local function MapShown()
    if ns.FLAVOR == "retail" or not ns.LeaveMap() then return end
    Discover()
    -- (a parked or "here" provider tried once again: it may have had nothing to draw at its first try)
    for dp, o in pairs(originals) do
        if o.mode == "parked" or o.mode == "here" then
            o.mode = nil
            asked[dp], idAsked[dp] = nil, nil
        end
    end
    if Active() and Setup() then passWanted = true end
end
-- the map closed: the providers' OnHide, as the game's map gives its own (MapCanvasMixin:OnHide). From the map's own
-- OnHide, not the layer's: NoWrites.lua hides the layer from there, before the hide reaches the frames under it.
local function MapHidden()
    for _, m in pairs(maps) do
        if m.told then
            m.told = false
            EachProvider(m, "OnHide")
        end
    end
end
WorldMapFrame:HookScript("OnShow", MapShown)
WorldMapFrame:HookScript("OnHide", MapHidden)
-- (the game's map on another zone: a "here" provider's guest follows it at the next pass - Pass)
hooksecurefunc(WorldMapFrame, "OnMapChanged", function()
    for _, o in pairs(originals) do
        if o.mode == "here" then passWanted = true return end
    end
end)

-- (/unroll taint - NoWrites.lua TaintReport, as IconHost.Status)
function GM.Status()
    local names, n = {}, 0
    for _, o in pairs(originals) do
        names[#names + 1] = tostring(o.owner) .. (o.mode == "parked" and " (draws on the game's map itself: not shown)"
            or o.mode == "here" and " (made for the game map's zone: shown there only)" or "")
    end
    table.sort(names)
    for _ in pairs(maps) do n = n + 1 end
    return ("other add-ons' map layers: %s; %d guest map%s, %d in view"):format(
        #names > 0 and table.concat(names, ", ") or "none found", n, n == 1 and "" or "s", #inView)
end

-- (the guest suite: harness/hx/lua/guest_scen.lua - read only)
GM.T = {
    Originals = function() return originals end,
    Maps = function() return maps end,
    InView = function() return inView end,
    Hidden = function() return hiddenHere end,
    Holder = function() return holder end,
    Driver = function() return driver end,
    Pass = Pass,
}
