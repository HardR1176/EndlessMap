--[[
Endless Map - IconHost.lua (1.9.0-beta1: the no-writes view, docs/no-writes-view.md section 6; WoW Forever and Classic Era)

Questie's world map icons - and every other HereBeDragons-Pins user's - in Endless Map's own view, at their true places
and at every zoom. In the no-writes view (ns.LeaveMap()) Endless Map never writes the game's map: WorldMapFrame stays on
the map the game set (the player's zone at Blizzard's zoom), its canvas hidden (alpha 0) under our view. HereBeDragons
(HBD) pins an icon on that canvas, and only for that one map: without this file no Questie icon would be seen at all, and
none of another zone ever. Everything here is on our side - nothing is asked of Questie or of HBD, and nothing of
Blizzard's map is written (contract C1: no AcquirePin, RemovePin, RefreshAllData, SetMapID, no provider's method called).
Paths below: Questie 12.12.0's files (Interface/AddOns/Questie/...), WoW Forever 70532's Blizzard_MapCanvas.

THE SOURCES - looked for each time the map opens (a post-hook of WorldMapFrame's OnShow: all this file does at load):
  * Questie's private copy of HBD, QuestieLoader._modules.HBDPins and .HBD (Modules/Libs/QuestieLoader.lua:3, :11;
    Libs/HereBeDragons/HereBeDragons-Pins-2.0.lua:5 "a Questie module instead of a LibStub library") - read from _modules,
    never through ImportModule (which makes an empty module), and not reachable through LibStub.
  * upstream HereBeDragons-Pins-2.0 (LibStub.libs / .minors, read as tables): ONE registry for every add-on that embeds it,
    its core HereBeDragons-2.0 for the coordinates. A newer copy loading later redefines the provider's methods on the same
    tables (our hooks gone): its minor is read again at each opening and each frame the view is up, and they are hooked
    again (HookOne knows its own hooks).
  * any other private copy: a provider in WorldMapFrame.dataProviders with a HandlePin of its own. Its registry is out of
    reach, so its icons are the ones on its pins (the pools named HereBeDragonsPins* that are not a known copy's, read
    through WorldMapFrame:EnumeratePinsByTemplate) - shown where the game's map shows them, from that map's own zoom in.
  One record an icon frame (the first source keeps it); a minimap icon (Questie's .miniMapIcon) is never taken.

THE REGISTRY (HereBeDragons-Pins-2.0.lua): worldmapPins[icon] = { instanceID, x, y (world yards), uiMapID,
  worldMapShowFlag, frameLevelType } (:759-767, :804-812 - recycled tables: never kept, read again each time);
  worldmapIconPins[icon] = its pin (:22, :507, :516 - Questie's own; upstream: pin.icon on its pool's active pins).

WHERE AN ICON STANDS: its own map (data.uiMapID, else its nearest ancestor we draw along HBD.mapData[id].parent; an icon
  given in world yards: the continent of its instance) - the source's own HBD projects its yards there
  (GetZoneCoordinatesFromWorldInstance; on the world map GetAzerothWorldMapCoordinatesFromWorld, or Questie's own x / y
  for its icons on 947, :440-441) - onto that map's rect on the world map (ns.maps, Util.lua): one point at every zoom.
  A map we do not draw (a dungeon's: another instance) gives no point - such an icon stays HBD's.

WHETHER IT SHOWS: HandlePin's rules (:416-494) asked of each map of ours that holds the icon's point and that our view
  shows at this zoom - its own zoom at least its fit, where Blizzard's zoom levels start (MapCanvas_ScrollContainerMixin.lua
  :485-512; Core.lua Holds) - the deepest first; the world map's only where no other map shows the place (zoomed out past
  them all). The icon shows if one of them would pin it - an icon of Elwynn inside Stormwind City's rect at the city's zoom
  too (Elwynn's own map shows that place) - and that map is its level. Questie's copy: hidden on a continent or the world
  map with its option hideIconsOnContinents (:426,
  read each pass), a SHOW_CURRENT icon on its own map only (:426), the world map only SHOW_WORLD icons (:436), any other
  map whose rect holds it (:460 "Questie fix to show icons in neighbour areas" - its parent walk can only hide a
  SHOW_CURRENT icon, which :426 did already). Upstream: the same tests without Questie's changes - the map's instance the
  icon's, another map only up the icon's parent chain by its flag (upstream's published HandlePin; not read on this
  machine).

HOW IT IS PLACED: on a socket of ours (a 1x1 frame without mouse in ns.Core.IconLayer(), which clips to the view) with
  HBD's own four calls (:508-511: SetParent, ClearAllPoints, SetPoint CENTER, Show - the icon's own Show: Questie's fake
  hide swaps it, Modules/FramePool/QuestieFrame.lua:448-479). The socket stands at ns.Core.WorldToLayer of the point and
  is scaled as Blizzard scales a pin (MapCanvas_DataProviderBase.lua:514-528: 1 / the canvas scale x Lerp(1.0, 1.2, the
  zoom's percent of the map's zoom levels) - HBD's limits, :499 - x the global pin scale): here the level map's percent,
  the ratio of Blizzard's container to our layer (the canvas scale's part), and for Questie's icons its map-type factor
  (Modules/Map/QuestieMap.lua:255-269, :372-374: world 0.85, continent 0.9 - Questie sizes an icon by the game's map, the
  player's zone in this mode). HBD sets no icon's size, scale, alpha, level or strata - nor does this file.
  An icon that leaves the view or its level's rules is given back as HBD would: onto its own pin if it has one (the four
  calls), else OnReleased's three (:519-521: Hide, SetParent(UIParent), ClearAllPoints).

KEEPING UP (post-hooks of functions HBD looks up at call time - Questie never reassigns them): the provider's HandlePin
  (each placement of HBD's: the icon taken again at once), RefreshAllData, RemovePinByIcon, RemovePinsByRef; the
  library's RemoveWorldMapIcon (the icon dropped) and RemoveAllWorldMapIcons. Never the pin mixin's OnAcquired /
  OnReleased (copied into every pin by Mixin) nor the provider's OnMapChanged (Questie reassigns it:
  Modules/Map/HBDHooks.lua:17-18). The camera: ns.Core.OnViewChanged. The mode: ns.LeaveMap(), read each frame the view is
  up (a frame of ours under the layer); turned off, every icon is given back at once - never through HBD's or Blizzard's
  refresh, which would make pins on the game's map from our code.

THE TOOLTIP: Questie lists the icons near the hovered one from HBD's pins on the game's map
  (Modules/Tooltips/MapIconTooltip.lua:252) and from an optional list (:257-259): one of ours from another zone would get
  an empty tooltip. MapIconTooltip.ShowOnTooltip (looked up at call time: :88, :600, the controller's hover) is wrapped -
  a post-hook could not, :106-109 drops a second call within 50 ms: when the hovered icon is one of ours and no list was
  given, the visible icons of ours around it by Questie's own rule (the same AreaID, within 1 / 4 / 6 of the zone's
  percent by the level's map type, :126-136, :203-206; faded or fake-hidden ones left out, :185) are passed as that list.

THE CLICK: the icon is a Button with its own handlers (QuestieFrame.lua:216-258 - on an icon of another zone,
  C_Map.OpenWorldMap there: the game sets its map and Core follows it); our sockets take no mouse.

COST: with no HBD user, or never the no-writes view: the OnShow post-hook's look for the sources and nothing more. The
  hooks and frames come with the first opening in the no-writes view; back in the old mode, the hooks return at once.
]]
local _, ns = ...
if ns.inert then return end -- (1.3.1: another copy of the add-on runs - OneCopy.lua)

local IH = {}
ns.IconHost = IH

local pairs, ipairs, type, next, tremove, wipe = pairs, ipairs, type, next, table.remove, wipe
local abs, max, min = math.abs, math.max, math.min

local WORLD = 947 -- (the world map: Util.lua ns.WORLD_MAP_ID, HereBeDragons-Pins-2.0.lua:46)
local PINS, CORE = "HereBeDragons-Pins-2.0", "HereBeDragons-2.0"
-- HBD_PINS_WORLDMAP_SHOW_* (HereBeDragons-Pins-2.0.lua:722-728; CURRENT is Questie's)
local SHOW_CURRENT, SHOW_PARENT, SHOW_CONTINENT, SHOW_WORLD = -1, 1, 2, 3
local MT = Enum.UIMapType
local ZOOM_EPS = 1e-4 -- (Core.lua Holds: a map shows a view from its fit)
local CULL = 48       -- layer units past the view's edge an icon still counts as in view (the layer clips the rest)

local sources = {}    -- the registries: { kind = "questie" | "libstub", provider, pins, hbd, minor, wrapped, continents }
local byProvider = {} -- provider -> its source (or copies)
local knownPool = {}  -- the known copies' pin pools (any other HereBeDragonsPins* pool is a private copy's)
local copies          -- { kind = "copy", providers, wrapped }: HBD's other private copies, known by their pins
local tip, tipWrapped -- Questie's MapIconTooltip module, and the one wrapped
local records = {}    -- icon -> { src, bucket, homeKnown, hx, hy, chain, rules, pass, socket, level (, pin, map, nx, ny) }
local buckets = {}    -- map ID -> { icon = true }: the icons whose point is projected through that map of ours
local held = {}       -- icon -> its record: on a socket of ours, visible in our view
local dirty = {}      -- icons to look at again
local free = {}       -- sockets not in use
local active, hooksOn, dirtyAll = false, false, false
local layer, driver
local pass = 0
local viewW, viewH, ratio, pinScale, hideOnContinents = 0, 0, 1, 1, false
local zoomOf, growth, ranges = {}, {}, {}
local Tick, ViewChanged -- (below)

---------------------------------------------------------------------------
-- The view: zoom, Blizzard's pin scale, the sockets
---------------------------------------------------------------------------
local function Visible() return layer ~= nil and layer:IsVisible() end

-- (Blizzard's MathUtil Saturate and PercentageBetween)
local function Saturate(v) if v < 0 then return 0 elseif v > 1 then return 1 end return v end
local function PercentageBetween(v, a, b) if a == b then return 0 end return (v - a) / (b - a) end

-- The first and last of map id's zoom levels in units of its fit: MapCanvas_ScrollContainerMixin.lua:485-512
-- CreateZoomLevels (each a scale x baseScale; the art layers never change)
local function ZoomRange(id)
    local r = ranges[id]
    if not r then
        local lo, hi, cur = nil, nil, 0
        for _, L in ipairs(C_Map.GetMapArtLayers(id)) do
            local n, step = 1, 1
            local delta = L.maxScale - L.minScale
            if delta > 0 then
                n = 2 + L.additionalZoomSteps
                step = delta / (n - 1)
            end
            for k = 0, n - 1 do
                cur = max(L.minScale + step * k, cur + 0.01)
                lo = lo or cur
                hi = cur
            end
        end
        r = { lo, hi }
        ranges[id] = r
    end
    return r[1], r[2]
end

-- Map e's zoom in our view in units of its fit (its width on the layer over the width it has fitted to the view, as
-- Blizzard's baseScale fits a map's art: min of the width and height ratios) - per pass
local function ZoomOf(e)
    local z = zoomOf[e]
    if not z then
        local WorldToLayer = ns.Core.WorldToLayer
        local a = WorldToLayer(e.x0, e.cy)
        local b = WorldToLayer(e.x1, e.cy)
        z = (b - a) / min(viewW, viewH * e.lw / e.lh)
        zoomOf[e] = z
    end
    return z
end

-- How much Blizzard grows a HereBeDragons pin on map e at this zoom: Lerp(1.0, 1.2, Saturate(1 x its canvas's zoom
-- percent)) - HereBeDragons-Pins-2.0.lua:499 SetScalingLimits(1, 1.0, 1.2), MapCanvas_DataProviderBase.lua:518,
-- MapCanvas_ScrollContainerMixin.lua:781-783 GetCanvasZoomPercent
local function Growth(e)
    local g = growth[e]
    if not g then
        local lo, hi = ZoomRange(e.id)
        g = 1.0 + 0.2 * Saturate(PercentageBetween(ZoomOf(e), lo, hi))
        growth[e] = g
    end
    return g
end

-- Questie's icon size by the map type (QuestieMap.lua:255-269 GetScaleValue)
local function TypeFactor(e)
    local t = e.mapType
    if t == MT.Cosmic or t == MT.World then return 0.85 elseif t == MT.Continent then return 0.9 end
    return 1
end

local function Scale(r, e)
    local s = Growth(e) * pinScale * ratio
    if r.src.kind == "questie" then s = s * TypeFactor(e) end
    return s
end

local function NewSocket()
    local f = CreateFrame("Frame", nil, layer)
    f:SetSize(1, 1)
    f:EnableMouse(false)
    return f
end

---------------------------------------------------------------------------
-- Where an icon stands, and whether HBD would show it
---------------------------------------------------------------------------
local function Rebucket(icon, r, id)
    if r.bucket == id then return end
    local old = r.bucket and buckets[r.bucket]
    if old then old[icon] = nil end
    r.bucket = id
    if id then
        local b = buckets[id]
        if not b then b = {} buckets[id] = b end
        b[icon] = true
    end
end

local function ContinentOf(S, instance)
    local c = S.continents[instance]
    if c == nil then
        c = false
        for _, e in ipairs(ns.drawList) do
            local m = e.mapType == MT.Continent and S.hbd.mapData[e.id]
            if m and m.instance == instance then c = e.id break end
        end
        S.continents[instance] = c
    end
    return c or nil
end

-- The map of ours an icon's point is projected through: its own map, else its nearest ancestor we draw (HBD's map tree);
-- an icon given in world yards (no uiMapID: AddWorldMapIconWorld, :739-770) the continent of its instance
local function BucketOf(S, data)
    local id = data.uiMapID
    if not id then return ContinentOf(S, data.instanceID) end
    local md = S.hbd.mapData
    while id do
        if ns.maps[id] then return id end
        local m = md[id]
        id = m and m.parent
    end
    return nil
end

local function Home(icon, r)
    if r.homeKnown then return r.hx, r.hy end
    r.homeKnown, r.hx, r.hy = true, nil, nil
    local e = r.bucket and ns.maps[r.bucket]
    if not e then return nil end
    local S, u, v = r.src, nil, nil
    if S.kind == "copy" then
        u, v = r.nx, r.ny
    else
        local data = S.pins.worldmapPins[icon]
        if not data then return nil end
        if e.id == WORLD then
            if S.kind == "questie" and icon.UiMapID == WORLD then
                u, v = icon.x / 100, icon.y / 100 -- (:440-441)
            else
                u, v = S.hbd:GetAzerothWorldMapCoordinatesFromWorld(data.x, data.y, data.instanceID, true)
            end
        else
            u, v = S.hbd:GetZoneCoordinatesFromWorldInstance(data.x, data.y, data.instanceID, e.id, true)
        end
    end
    if not (u and v) then return nil end
    r.hx, r.hy = e.x0 + u * (e.x1 - e.x0), e.y0 + v * (e.y1 - e.y0)
    return r.hx, r.hy
end

local function Deeper(a, b)
    if a.area ~= b.area then return a.area < b.area end
    return a.id < b.id
end
-- The maps of ours that hold the icon's point (its own always), the deepest first, then the world map
local function Chain(r)
    local c = r.chain
    if c then return c end
    c = {}
    local own, hx, hy = ns.maps[r.bucket], r.hx, r.hy
    for _, e in ipairs(ns.drawList) do
        if e == own or (hx >= e.x0 and hx <= e.x1 and hy >= e.y0 and hy <= e.y1) then c[#c + 1] = e end
    end
    table.sort(c, Deeper)
    c[#c + 1] = ns.maps[WORLD]
    r.chain = c
    return c
end

-- Would Questie's HandlePin pin this icon on map id? (HereBeDragons-Pins-2.0.lua:416-494, its tests in order; :426's
-- hideIconsOnContinents test is Allowed's - the option can change)
local function QuestieShows(icon, data, id, hbd)
    local flag = data.worldMapShowFlag
    if id ~= data.uiMapID and flag == SHOW_CURRENT then return false end -- (:426)
    if id == WORLD then
        if id ~= data.uiMapID and flag ~= SHOW_WORLD then return false end -- (:436)
        if icon.UiMapID == WORLD then return true end -- (:440-441)
        return (hbd:GetAzerothWorldMapCoordinatesFromWorld(data.x, data.y, data.instanceID)) ~= nil -- (:444)
    end
    local m = hbd.mapData[id]
    if not m then return false end -- (:448)
    if id ~= data.uiMapID and not data.uiMapID then -- (:452-458)
        if not (m.mapType == MT.Continent and flag >= SHOW_CONTINENT)
            and m.mapType ~= MT.Zone and m.mapType ~= MT.Dungeon and m.mapType ~= MT.Micro then return false end
    end
    -- (:460-484: "show = true", its parent walk hides only a SHOW_CURRENT icon - gone at :426)
    return (hbd:GetZoneCoordinatesFromWorldInstance(data.x, data.y, data.instanceID, id)) ~= nil -- (:489-492)
end

-- Would upstream HereBeDragons-Pins-2.0's HandlePin pin it? (the same tests without Questie's: the map's instance must be
-- the icon's, another map only up the icon's parent chain by its flag)
local function UpstreamShows(data, id, hbd)
    local flag = data.worldMapShowFlag
    if id == WORLD then
        if id ~= data.uiMapID and flag ~= SHOW_WORLD then return false end
        return (hbd:GetAzerothWorldMapCoordinatesFromWorld(data.x, data.y, data.instanceID)) ~= nil
    end
    local md = hbd.mapData
    local m = md[id]
    if not m or m.instance ~= data.instanceID then return false end
    if id ~= data.uiMapID then
        if not data.uiMapID then
            if not (m.mapType == MT.Continent and flag >= SHOW_CONTINENT)
                and m.mapType ~= MT.Zone and m.mapType ~= MT.Dungeon and m.mapType ~= MT.Micro then return false end
        else
            local show = false
            local own = md[data.uiMapID]
            local p = own and own.parent
            while p and md[p] do
                if p == id then
                    local t = md[p].mapType
                    if flag >= SHOW_PARENT and (t == MT.Zone or t == MT.Dungeon or t == MT.Micro) then
                        show = true
                    elseif flag >= SHOW_CONTINENT and t == MT.Continent then
                        show = true
                    end
                    break
                end
                p = md[p].parent
            end
            if not show then return false end
        end
    end
    return (hbd:GetZoneCoordinatesFromWorldInstance(data.x, data.y, data.instanceID, id)) ~= nil
end

local function Allowed(icon, r, e)
    local S = r.src
    if S.kind == "questie" and hideOnContinents and (e.mapType == MT.Continent or e.id == WORLD) then return false end -- (:426)
    local rules = r.rules
    if not rules then
        rules = {}
        r.rules = rules
    end
    local ok = rules[e.id]
    if ok == nil then
        local data = S.pins.worldmapPins[icon]
        if not data then
            ok = false
        elseif S.kind == "questie" then
            ok = QuestieShows(icon, data, e.id, S.hbd)
        else
            ok = UpstreamShows(data, e.id, S.hbd)
        end
        rules[e.id] = ok
    end
    return ok
end

-- The map whose rules show the icon at this zoom (its level), or nil: the deepest map holding its point, shown at this
-- zoom, that would pin it; the world map's rules only where no other map shows the place (zoomed out past them all)
local function Decide(icon, r)
    if r.src.kind == "copy" then
        local e = ns.maps[r.bucket]
        if e and ZoomOf(e) >= 1 - ZOOM_EPS then return e end
        return nil
    end
    local c = Chain(r)
    local n, deeper = #c, false
    for i = 1, n - 1 do
        local e = c[i]
        if ZoomOf(e) >= 1 - ZOOM_EPS then
            deeper = true
            if Allowed(icon, r, e) then return e end
        end
    end
    if not deeper and Allowed(icon, r, c[n]) then return c[n] end
    return nil
end

---------------------------------------------------------------------------
-- Taking an icon and giving it back - HBD's own calls
---------------------------------------------------------------------------
local function PinOf(icon, r)
    local S = r.src
    if S.kind == "copy" then
        local pin = r.pin
        if pin and pin.icon == icon then return pin end
        return nil
    end
    local P = S.pins
    if P.worldmapIconPins then
        local pin = P.worldmapIconPins[icon]
        if pin and pin.icon == icon then return pin end -- (Questie's own test, :384-385)
        return nil
    end
    for pin in P.worldmapPinsPool:EnumerateActive() do
        if pin.icon == icon then return pin end
    end
    return nil
end

local function Give(icon, r)
    local sock = r.socket
    r.socket = nil
    held[icon] = nil
    if icon:GetParent() == sock then -- (else HBD took it back itself - a release, a pin of its own: its state is HBD's)
        local pin = PinOf(icon, r)
        if pin then
            icon:SetParent(pin) -- (:508-511, onto its own pin)
            icon:ClearAllPoints()
            icon:SetPoint("CENTER", pin, "CENTER")
            icon:Show()
        else
            icon:Hide() -- (:519-521)
            icon:SetParent(UIParent)
            icon:ClearAllPoints()
        end
    end
    sock:Hide()
    free[#free + 1] = sock
end

local function Place(icon, r, px, py, s, force)
    local sock = r.socket
    if not sock then
        sock = tremove(free) or NewSocket()
        sock.s = nil
        r.socket = sock
        held[icon] = r
        sock:Show()
        force = true
    end
    if sock.s ~= s then
        sock:SetScale(s)
        sock.s = s
    end
    -- (a scaled frame's offsets are in its own units: as Blizzard's ApplyPinPosition divides by the pin's scale)
    sock:SetPoint("CENTER", layer, "TOPLEFT", px / s, -py / s)
    r.px, r.py = px, py -- ((1.9.0-beta13) where it stands on the layer: IH.Covers)
    if force or icon:GetParent() ~= sock then
        icon:SetParent(sock) -- (:508-511)
        icon:ClearAllPoints()
        icon:SetPoint("CENTER", sock, "CENTER")
        icon:Show()
    end
end

-- One icon at this view: placed on its socket, or given back. force: after HBD's own placement (it may have moved or
-- hidden the icon): the four calls again.
local function Consider(icon, r, force)
    if r.pass == pass then return end
    r.pass = pass
    local e, px, py
    local hx, hy = Home(icon, r)
    if hx then
        px, py = ns.Core.WorldToLayer(hx, hy)
        if px >= -CULL and px <= viewW + CULL and py >= -CULL and py <= viewH + CULL then e = Decide(icon, r) end
    end
    if e then
        r.level = e
        Place(icon, r, px, py, Scale(r, e), force)
    elseif r.socket then
        Give(icon, r)
    end
end

local function SetupView()
    viewW, viewH = layer:GetSize()
    ratio = WorldMapFrame.ScrollContainer:GetEffectiveScale() / layer:GetEffectiveScale()
    pinScale = WorldMapFrame:GetGlobalPinScale() -- (MapCanvas_DataProviderBase.lua:524, Blizzard_MapCanvas.lua:1137)
    wipe(zoomOf)
    wipe(growth)
    local Q = _G.Questie -- (its option, HereBeDragons-Pins-2.0.lua:426)
    local db = type(Q) == "table" and Q.db
    local p = type(db) == "table" and db.profile
    hideOnContinents = type(p) == "table" and p.hideIconsOnContinents == true
end

-- Every icon whose map is in view placed anew, every other one given back
local function FullPass()
    dirtyAll = false
    wipe(dirty)
    pass = pass + 1
    SetupView()
    local maps = ns.Core.MapsInView()
    for i = 1, #maps do
        local b = buckets[maps[i].id]
        if b then
            for icon in pairs(b) do Consider(icon, records[icon]) end
        end
    end
    local b = buckets[WORLD]
    if b then
        for icon in pairs(b) do Consider(icon, records[icon]) end
    end
    for icon, r in pairs(held) do
        if r.pass ~= pass then Give(icon, r) end
    end
end

local function FlushDirty()
    for icon in pairs(dirty) do
        dirty[icon] = nil
        local r = records[icon]
        if r then
            r.pass = nil
            Consider(icon, r, true)
        end
    end
end

---------------------------------------------------------------------------
-- The registries, and HBD's calls heard
---------------------------------------------------------------------------
local function Track(S, icon, data)
    if type(icon) ~= "table" or icon.miniMapIcon then return nil end
    local r = records[icon]
    if r then
        if r.src ~= S then return nil end
    else
        r = { src = S }
        records[icon] = r
    end
    Rebucket(icon, r, BucketOf(S, data))
    r.homeKnown, r.chain, r.rules = false, nil, nil
    return r
end

local function Drop(icon)
    local r = records[icon]
    if not r then return end
    if r.socket then Give(icon, r) end
    Rebucket(icon, r, nil)
    records[icon] = nil
    dirty[icon] = nil
end

local function ScanSource(S)
    for icon, data in pairs(S.pins.worldmapPins) do Track(S, icon, data) end
end

-- The other private copies: their icons are what their pins hold (on the game's map)
local function Rescan()
    local mapID = WorldMapFrame:GetMapID()
    local seen = {}
    for template, pool in pairs(WorldMapFrame.pinPools) do
        if type(template) == "string" and template:find("^HereBeDragonsPins") and not knownPool[pool] then
            for pin in WorldMapFrame:EnumeratePinsByTemplate(template) do
                local icon = pin.icon
                if type(icon) == "table" and not icon.miniMapIcon then
                    local r = records[icon]
                    if not r then
                        r = { src = copies }
                        records[icon] = r
                    end
                    if r.src == copies then
                        seen[icon] = true
                        if r.pin ~= pin or r.map ~= mapID or r.nx ~= pin.normalizedX or r.ny ~= pin.normalizedY then
                            r.pin, r.map, r.nx, r.ny = pin, mapID, pin.normalizedX, pin.normalizedY
                            Rebucket(icon, r, ns.maps[mapID] and mapID or nil)
                            r.homeKnown, r.chain = false, nil
                        end
                        dirty[icon] = true
                    end
                end
            end
        end
    end
    for icon, r in pairs(records) do
        if r.src == copies and not seen[icon] then Drop(icon) end
    end
end

-- after HandlePin(icon, data): the icon's data may be new, HBD may have pinned, released or hidden it
local function Placed(S, icon, data)
    if not active then return end
    local r = Track(S, icon, data)
    if not r then return end
    dirty[icon] = nil
    if dirtyAll or not Visible() then
        dirtyAll = true
        return
    end
    r.pass = nil
    Consider(icon, r, true)
end

-- after RefreshAllData: a rebuild released every pin of HBD's (OnReleased takes its icon back) and placed each icon again
local function Refreshed(S)
    if not active then return end
    for icon, r in pairs(held) do
        if r.src == S and icon:GetParent() ~= r.socket then dirty[icon] = true end
    end
    if Visible() and not dirtyAll then FlushDirty() end
end

local function PinGone(icon)
    if active and held[icon] then dirty[icon] = true end
end

local function Removed(icon)
    if active then Drop(icon) end
end

local function Swept(S)
    if not active then return end
    local reg = S.pins.worldmapPins
    for icon, r in pairs(records) do
        if r.src == S then
            if not reg[icon] then
                Drop(icon)
            elseif r.socket then
                dirty[icon] = true
            end
        end
    end
    if Visible() and not dirtyAll then FlushDirty() end
end

local function CopiesChanged()
    if not active then return end
    Rescan()
    if Visible() and not dirtyAll then FlushDirty() end
end

-- A post-hook, once: a function replaced since (a newer upstream copy) is hooked again
local function HookOne(S, tbl, name, fn)
    local cur = tbl and tbl[name]
    if type(cur) ~= "function" then return end
    local w = S.wrapped[tbl]
    if not w then
        w = {}
        S.wrapped[tbl] = w
    end
    if w[name] == cur then return end
    hooksecurefunc(tbl, name, fn)
    w[name] = tbl[name]
end

local function Hook(S)
    local V, P = S.provider, S.pins
    HookOne(S, V, "HandlePin", function(_, icon, data) Placed(S, icon, data) end)
    HookOne(S, V, "RefreshAllData", function() Refreshed(S) end)
    HookOne(S, V, "RemovePinByIcon", function(_, icon) PinGone(icon) end)
    HookOne(S, V, "RemovePinsByRef", function() Swept(S) end)
    HookOne(S, P, "RemoveWorldMapIcon", function(_, _, icon) Removed(icon) end)
    HookOne(S, P, "RemoveAllWorldMapIcons", function() Swept(S) end)
end

local function HookCopy(dp)
    for _, name in ipairs({ "HandlePin", "RefreshAllData", "RemovePinByIcon", "RemovePinsByRef" }) do
        HookOne(copies, dp, name, CopiesChanged)
    end
end

---------------------------------------------------------------------------
-- Questie's tooltip
---------------------------------------------------------------------------
-- The visible icons of ours around a hovered one, by Questie's own rule (MapIconTooltip.lua:126-136, :185, :203-206)
local function Nearby(self, r)
    local t = r.level and r.level.mapType
    local reach = ((t == MT.Cosmic or t == MT.World) and 6) or (t == MT.Continent and 4) or 1
    local list = { self }
    local area, x, y = self.AreaID, self.x, self.y
    if not (area and x and y) then return list end
    for icon, o in pairs(held) do
        if icon ~= self and o.src == r.src and icon.AreaID == area and icon.x and icon.y and not icon.hidden
            and not (icon.texture and icon.texture.a == 0) and max(abs(icon.x - x), abs(icon.y - y)) < reach then
            list[#list + 1] = icon
        end
    end
    return list
end

local function WrapTooltip(T)
    local show = T.ShowOnTooltip
    T.ShowOnTooltip = function(self, tooltip, owner, icons, ...)
        if icons == nil then
            local r = held[self]
            if r and r.src.kind == "questie" then icons = Nearby(self, r) end
        end
        return show(self, tooltip, owner, icons, ...)
    end
    tipWrapped = T
end

---------------------------------------------------------------------------
-- Finding the sources; the mode
---------------------------------------------------------------------------
local function AddSource(S)
    S.wrapped, S.continents = {}, {}
    sources[#sources + 1] = S
    byProvider[S.provider] = S
    if S.pins.worldmapPinsPool then knownPool[S.pins.worldmapPinsPool] = true end
    if hooksOn then Hook(S) end
    if active then
        ScanSource(S)
        dirtyAll = true
    end
end

-- Upstream through LibStub: found, or a newer copy since (its minor) - its redefined methods hooked again
local function Upstream()
    local LS = _G.LibStub
    local libs = type(LS) == "table" and LS.libs
    local P = type(libs) == "table" and libs[PINS]
    if type(P) ~= "table" or type(P.worldmapProvider) ~= "table" or type(P.worldmapPins) ~= "table" then return end
    local minor = type(LS.minors) == "table" and LS.minors[PINS] or nil
    local S = byProvider[P.worldmapProvider]
    if not S then
        if type(libs[CORE]) == "table" then
            AddSource({ kind = "libstub", provider = P.worldmapProvider, pins = P, hbd = libs[CORE], minor = minor })
        end
    elseif S.minor ~= minor then
        S.minor = minor
        if hooksOn then Hook(S) end
        if active then
            ScanSource(S)
            dirtyAll = true
        end
    end
end

local function Discover()
    local QL = _G.QuestieLoader
    local mods = type(QL) == "table" and QL._modules
    if type(mods) == "table" then
        local P, hbd = mods.HBDPins, mods.HBD
        if type(P) == "table" and type(P.worldmapProvider) == "table" and type(P.worldmapPins) == "table" and type(hbd) == "table"
            and not byProvider[P.worldmapProvider] then
            AddSource({ kind = "questie", provider = P.worldmapProvider, pins = P, hbd = hbd })
        end
        local T = mods.MapIconTooltip
        if type(T) == "table" and type(T.ShowOnTooltip) == "function" then tip = T end
    end
    Upstream()
    -- (a copy's provider has HandlePin as its own field - HBD defines it on the provider table, HereBeDragons-Pins-2.0.lua
    -- :416; a table answering every key through its metatable is no copy of HBD)
    for dp in pairs(WorldMapFrame.dataProviders) do
        if type(dp) == "table" and type(rawget(dp, "HandlePin")) == "function" and not byProvider[dp] then
            copies = copies or { kind = "copy", providers = {}, wrapped = {} }
            copies.providers[dp] = true
            byProvider[dp] = copies
            if hooksOn then HookCopy(dp) end
            if active then dirtyAll = true end
        end
    end
    if hooksOn and tip and tipWrapped ~= tip then WrapTooltip(tip) end
end

local function Deactivate()
    active = false
    for icon, r in pairs(held) do Give(icon, r) end
    wipe(records)
    wipe(buckets)
    wipe(dirty)
    dirtyAll = false
    driver:Hide()
end

-- ((1.9.1-beta5) the view's changes heard from the first map opening on, in either mode - so the view turned on with the
-- map open (the setting ticked, /unroll on, the Gamepad UI left) takes the icons at its first draw. Up to beta 4 this was
-- registered only by the first take-over (TryActivate), which only the map's OnShow tried: the view turned on with the
-- map open left Questie's icons on the game's hidden map until it was closed and opened again - the author's two
-- sessions on 1.9.1-beta2, "mode on" with the map open: "not taken over; no layer yet". Costs nothing in the old way: the
-- no-writes view alone calls these (NoWrites.lua NW.Drawn).)
local listening = false
local function Listen()
    if listening or not (ns.Core and ns.Core.OnViewChanged) then return end
    listening = true
    ns.Core.OnViewChanged(ViewChanged)
end

local function TryActivate()
    if active or not ns.Core or not ns.LeaveMap() then return end
    Listen()
    if not layer then
        layer = ns.Core.IconLayer()
        driver = CreateFrame("Frame", nil, layer)
        driver:SetScript("OnShow", function() dirtyAll = true end)
        driver:SetScript("OnUpdate", Tick)
        -- (the layer hidden with the setting turned off - NoWrites.lua Off, Core.lua ModeChanged: the driver under it stops,
        -- so the icons go back here, at once; hidden with the map closed, the view still the setting's: kept)
        layer:HookScript("OnHide", function() if active and not ns.LeaveMap() then Deactivate() end end)
    end
    if not hooksOn then
        hooksOn = true
        for _, S in ipairs(sources) do Hook(S) end
        if copies then
            for dp in pairs(copies.providers) do HookCopy(dp) end
        end
        if tip and tipWrapped ~= tip then WrapTooltip(tip) end
    end
    active = true
    for _, S in ipairs(sources) do ScanSource(S) end
    if copies then Rescan() end
    dirtyAll = true
    driver:Show()
    if Visible() then FullPass() end
end

Tick = function()
    if not ns.LeaveMap() then
        Deactivate()
        return
    end
    Upstream()
    if dirtyAll then
        FullPass()
    elseif next(dirty) then
        FlushDirty()
    end
end

ViewChanged = function()
    if not active then
        if sources[1] or copies then TryActivate() end
        return
    end
    if not ns.LeaveMap() then
        Deactivate()
    elseif Visible() then
        FullPass()
    else
        dirtyAll = true
    end
end

local function MapShown()
    Discover()
    if not (sources[1] or copies) then return end
    Listen()
    if not active then
        TryActivate()
    elseif ns.LeaveMap() then
        dirtyAll = true
    else
        Deactivate()
    end
end

WorldMapFrame:HookScript("OnShow", MapShown)

-- ((1.9.0-beta3) /unroll taint - NoWrites.lua TaintReport: what was found and how many icons are on our view. The
-- author's 1.9.0-beta2 test showed no Questie icon in the view, with Questie's own HereBeDragons pins on the game's map
-- (the stamp's sampled pins): this line says which step stops)
function IH.Status()
    local kinds = {}
    for _, S in ipairs(sources) do
        kinds[#kinds + 1] = S.kind == "questie" and "Questie's own HereBeDragons"
            or ("HereBeDragons-Pins" .. (S.minor and (" " .. tostring(S.minor)) or ""))
    end
    if copies then
        local n = 0
        for _ in pairs(copies.providers) do n = n + 1 end
        kinds[#kinds + 1] = n .. " private cop" .. (n == 1 and "y" or "ies")
    end
    local known, onView = 0, 0
    for _ in pairs(records) do known = known + 1 end
    for _ in pairs(held) do onView = onView + 1 end
    return ("other add-ons' icons: %s; %s; %d known, %d on the view%s"):format(
        #kinds > 0 and table.concat(kinds, ", ") or "no HereBeDragons found",
        active and "taken over" or "not taken over",
        known, onView, layer and (layer:IsVisible() and ", the layer shown" or ", the layer hidden") or ", no layer yet")
end

-- ((1.9.0-beta13) Labels.lua) Whether an icon of another add-on on our view lies over the box of half-size half round
-- (x, y) on the layer (ns.Core.WorldToLayer's units, as Labels' sx / sy): an icon shown there, stacked on it - the centre
-- of one inside the other's box (its own size and scale on its socket's scale) - not just touching it. Where one does, our marker of a kind drawn over such icons (Pins.lua
-- OVER_ICONS) gives way and the icon shows alone, with its own tooltip and clicks: the author, 2026-11-29, asked which
-- one should show where our quest "?" and Questie's overlap (1.9.0-beta10 drew both, ours on top): "questie".
function IH.Covers(x, y, half)
    if not active then return false end
    for icon, r in pairs(held) do
        local sock = r.socket
        if sock and r.px and icon:IsShown() and (icon:GetAlpha() or 0) > 0.05 then
            local w, h = icon:GetSize()
            local k = (sock.s or 1) * (icon:GetScale() or 1) / 2
            w, h = (w or 0) * k, (h or 0) * k
            if math.abs(r.px - x) < math.max(w, half) and math.abs(r.py - y) < math.max(h, half) then return true end
        end
    end
    return false
end

-- ((1.9.2-beta1) GuestMaps.lua: Blizzard's zoom range of a map in units of its fit (its guest maps' zoom percent); whether
-- a provider is a HereBeDragons one taken here (never a guest there); the look for them, before its own)
IH.ZoomRange = ZoomRange
function IH.Owns(dp) return byProvider[dp] ~= nil end
IH.Discover = Discover

-- (the hbd suite: harness/hx/lua/hbd_scen.lua - read only)
IH.T = {
    Active = function() return active end,
    Held = function() return held end,
    Record = function(icon) return records[icon] end,
    Sources = function() return sources, copies end,
    Sockets = function() return free end,
    Layer = function() return layer end,
}
