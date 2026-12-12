local ADDON_NAME, ns = ...
if ns.inert then return end -- (1.3.1: another copy of the add-on runs - OneCopy.lua)

--[[
Endless Map - NoWrites.lua (1.9.0-beta1; WoW Forever and Classic Era: AzerothUnrolled.toc)

The no-writes view's own pieces (docs/no-writes-view.md). With the setting leaveMap on (Core.lua ns.LeaveMap) the add-on
never writes the game's map - the canvas lies hidden (alpha 0) under the view, our catcher takes the mouse - so what the
game drew and answered on it, and what the design asks to be measured in the game, is here:
  * THE MAP PIN (C_Map.GetUserWaypoint): Blizzard's look - WaypointLocationPinTemplate (WaypointLocationDataProvider.xml,
    WoW Forever 70532): 30 px, Waypoint-MapPin-Untracked / -Tracked by C_SuperTrack.IsSuperTrackingUserWaypoint, the
    Waypoint-MapPin-Highlight under the mouse - where the add-on lays the pin's map out. Its tooltip, Blizzard's strings
    (WaypointLocationPinMixin:OnMouseEnter: MAP_PIN_SHARING, MAP_PIN_SHARING_TOOLTIP, MAP_PIN_REMOVE in green), on an
    add-on frame (GameTooltip untouched, as Dungeon.lua's). Its click (OnMouseClickAction): the chat-link modifier puts its
    link into chat (ChatFrameUtil.InsertLink, C_Map.GetUserWaypointHyperlink) with the share sound - never
    CopyToClipboard, which no add-on may call -; a left click super-tracks it on or off, with its sounds. A Ctrl-click on the
    map - or a click while the game's map pin button is pressed (WorldMapTrackingPinButton.isActive, read) - sets the pin
    at the cursor, or takes it off over the pin (WaypointLocationDataProviderMixin:CanPlacePin, HandleClick): off -
    C_Map.ClearUserWaypoint; on - on the zone or city at the cursor (else its continent) where
    C_Map.CanSetUserWaypointOnMap allows, C_Map.SetUserWaypoint (UiMapPoint.CreateFromCoordinates), then
    C_SuperTrack.SetSuperTrackedUserWaypoint(false); each with Blizzard's sounds. Where no map takes a pin (the sea), the
    click does nothing (Blizzard prints MAP_PIN_INVALID_MAP in red there; this add-on shows no notices). Drawn again on
    USER_WAYPOINT_UPDATED and SUPER_TRACKING_CHANGED and with every move of the view. Where the client has no map pin
    (Classic Era's map has no WaypointLocationDataProvider) or a game rule turns it off: none; a Ctrl-click is a click.
  * THE BREADCRUMB over Blizzard's nav bar (WorldMapNavBar, which names the game's map, not the view): World > the
    continent > the zone or city the view is on, at its centre (Core.ViewChain); each a flight there, whole. The nav bar's
    look: its textures (NavigationBar.xml NavBarTemplate / NavButtonTemplate: Interface\HelpFrame\CS_HelpTextures(_Tile)),
    GameFontNormal; an add-on frame in the strata T (below) over the nav bar's own rect - nothing of the nav bar is written.
    Where the map has no nav bar (Classic Era): none.
  * THE CURSOR: the map's cursors come from its cursor handlers (MapCanvasMixin:ProcessCursorHandlers), asked only while
    its canvas has the mouse - never now. Set here, each frame the mouse is on the view: Blizzard's MAP_PIN_CURSOR while a
    click would place the pin, a dungeon door's INTERACT_CURSOR (Dungeon.lua HoverView, which lights the door too).
  * OTHER ADD-ONS' ICONS (docs/no-writes-view.md section 9): IconLayer (a frame of ours over the view, its children
    clipped to it, in the strata above the map's - over our whole view -, under the map's own buttons and every frame of
    ours over the icons: THE STRATA below), OnViewChanged (called after each draw of the view whose camera or size
    changed - Core.lua DrawFrame), and Core's WorldToLayer, WorldZoom, MapsInView.
  * THE PROBES (section 7.3), silent, kept in the saved table (db.noWrites), read by /unroll taint - while leaveMap is on:
      P1  every call of ours that makes the game fire events its map listens to goes through Util.lua's C3 (Pins.lua's
          quest and marker clicks, Options.lua's mapFade, this file's map pin); a frame of ours listens to
          SUPER_TRACKING_CHANGED, USER_WAYPOINT_UPDATED, QUEST_WATCH_LIST_CHANGED and CVAR_UPDATE and counts each, and
          those that arrived inside such a call (with the last call's name) - whether the game runs its map's refreshes
          inside our calls decides C3's final rule.
      P2  as the map opens and closes and every P2_EVERY seconds while it is open: issecurevariable on WorldMapFrame's
          mapID and mapArtID, its ScrollContainer's currentScale, targetScale, currentScrollX / Y, zoomLevels and
          mouseWheelZoomMode, and the owningMap of up to PIN_SAMPLE of its pins - this session's first insecure field kept
          with its time, whether the old way wrote the map this session (Core.Touched) and the last RING actions of ours
          (switches, C3 calls, the mode turned on or off). The in-game proof of C1: clean, or the field and what came
          before it.
Nothing here writes the game's map: our frames and textures, Blizzard's own API calls the game makes for its pin.
]]

local NW = {}
ns.NoWrites = NW

local ICON_LEVEL = 0     -- (other add-ons' icons: the bottom of the strata T - THE STRATA below)
local PIN_LEVEL = 9440   -- (the map pin, in T: above the icons, under the arrow - Blizzard's waypoint pin under its group pin)
local TOP_LEVEL = 9500   -- (in T: the breadcrumb, the coordinates lines - MapCoords.lua -, over every icon)
local MARK_LEVEL = 9430  -- ((1.9.0-beta10) in T: the markers the game's map draws over other add-ons' icons - NW.MarkLayer)
NW.MARK_LEVEL = MARK_LEVEL
local PIN_SIZE = 30      -- (WaypointLocationPinTemplate: 30 x 30)
local PIN_HIT = 13       -- (px from the pin's middle that are the pin: its icon's)
local P2_EVERY = 5       -- (s between the probe P2's checks while the map is open)
local PIN_SAMPLE = 8     -- (pins whose owningMap P2 checks, each time)
local RING = 10          -- (our last actions kept for P2's stamp)
local SESSIONS = 5       -- (sessions kept in the stamp)
local REV = 1            -- (the stamp's format)
local CRUMB_EVERY = 0.1  -- (s: the breadcrumb named again at most this often while the view moves)
local HELP = "Interface\\HelpFrame\\CS_HelpTextures"
local HELP_TILE = "Interface\\HelpFrame\\CS_HelpTextures_Tile"

local function Num(v) return type(v) == "number" and not (issecretvalue and issecretvalue(v)) and v == v end
local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if ok then return a, b end
end
local function Sound(name)
    local id = SOUNDKIT and SOUNDKIT[name]
    if Num(id) and PlaySound then pcall(PlaySound, id) end
end
local function On() return ns.LeaveMap ~= nil and ns.LeaveMap() and ns.Core ~= nil end
local function Shown() return WorldMapFrame ~= nil and WorldMapFrame:IsShown() end
local function Viewing() return On() and Shown() and ns.Core.State() ~= "off" end

---------------------------------------------------------------------------
-- The probes P1 / P2 (the header)
---------------------------------------------------------------------------
local loginT = GetTime() -- (the add-on's load: the login, near enough)
local session -- (this session's record in the stamp: made at its first check)
local ring = {}
local function Probing()
    local db = ns.db
    return db ~= nil and db.leaveMap == true and ns.FLAVOR ~= "retail"
end
local function Since() return math.floor((GetTime() - loginT) * 10 + 0.5) / 10 end
local function Stamp()
    local db = ns.db
    local s = db.noWrites
    if type(s) ~= "table" or s.rev ~= REV then
        s = { rev = REV, p1 = {}, calls = {}, sessions = {} }
        db.noWrites = s
    end
    return s
end
local function Session()
    if session then return session end
    local s = Stamp()
    local _, build = Call(GetBuildInfo)
    session = { at = date and Call(date, "%Y-%m-%d %H:%M") or nil, build = build, checks = 0, pins = 0 }
    table.insert(s.sessions, 1, session)
    for i = #s.sessions, SESSIONS + 1, -1 do s.sessions[i] = nil end
    return session
end
-- ((1.9.0-beta8) QuestAreas.lua's measures of this session go in the same record: nil with the probes off)
function NW.SessionRecord() if Probing() then return Session() end end
-- An action of ours for P2's ring (Core.lua's switches and mode changes, the C3 calls); the same one again counted
function ns.NoteAction(text)
    if not Probing() then return end
    local last = ring[#ring]
    if last and last.text == text then
        last.n, last.t = last.n + 1, Since()
        return
    end
    ring[#ring + 1] = { t = Since(), text = text, n = 1 }
    if #ring > RING then table.remove(ring, 1) end
end
local function RingLines()
    local out = {}
    for i, r in ipairs(ring) do out[i] = ("%.1f s %s%s"):format(r.t, r.text, r.n > 1 and (" x" .. r.n) or "") end
    return out
end
-- (Util.lua C3, after each call)
ns.OnC3 = function(what)
    if not Probing() then return end
    local c = Stamp().calls
    c[what] = (c[what] or 0) + 1
    ns.NoteAction("C3 " .. what)
end

-- P1 (on this file's frame's events - Start)
local P1_EVENTS = { "SUPER_TRACKING_CHANGED", "USER_WAYPOINT_UPDATED", "QUEST_WATCH_LIST_CHANGED", "CVAR_UPDATE" }
local function P1(event)
    if not Probing() then return end
    local s = Stamp().p1
    local r = s[event] or { n = 0, inside = 0 }
    s[event] = r
    r.n = r.n + 1
    if ns.c3Inside then
        r.inside = r.inside + 1
        r.lastInside = ns.c3Inside
        r.combat = r.combat or (InCombatLockdown and InCombatLockdown()) or nil
    end
end

-- P2
local MAP_FIELDS = { "mapID", "mapArtID" }
local SC_FIELDS = { "currentScale", "targetScale", "currentScrollX", "currentScrollY", "zoomLevels", "mouseWheelZoomMode" }
local function Insecure(t, k)
    local ok, secure, by = pcall(issecurevariable, t, k)
    if ok and secure == false then return true, by end
    return false
end
local function Check(when)
    if not (Probing() and issecurevariable and WorldMapFrame) then return end
    local s = Session()
    s.checks = s.checks + 1
    local found = {}
    for _, k in ipairs(MAP_FIELDS) do
        local bad, by = Insecure(WorldMapFrame, k)
        if bad then found[#found + 1] = { "WorldMapFrame." .. k, by } end
    end
    local sc = WorldMapFrame.ScrollContainer
    if sc then
        for _, k in ipairs(SC_FIELDS) do
            local bad, by = Insecure(sc, k)
            if bad then found[#found + 1] = { "ScrollContainer." .. k, by } end
        end
    end
    -- (a sample of its pins, the templates in name order - EnumeratePinsByTemplate reads its pools, writes nothing)
    local templates = {}
    for t in pairs(WorldMapFrame.pinPools or {}) do if type(t) == "string" then templates[#templates + 1] = t end end
    table.sort(templates)
    local n = 0
    for _, t in ipairs(templates) do
        local ok, iter, st, c = pcall(WorldMapFrame.EnumeratePinsByTemplate, WorldMapFrame, t)
        if ok and type(iter) == "function" then
            for p in iter, st, c do
                if n >= PIN_SAMPLE then break end
                n = n + 1
                local bad, by = Insecure(p, "owningMap")
                if bad then found[#found + 1] = { "pin " .. t .. ".owningMap", by } end
            end
        end
        if n >= PIN_SAMPLE then break end
    end
    s.pins = s.pins + n
    -- ((1.9.0-beta4) other add-ons' icons in the view, as /unroll taint's last line: the author's 1.9.0-beta2 and beta3
    -- tests showed none of Questie's - the stamp says which step stops)
    if ns.IconHost and ns.IconHost.Status then s.icons = ns.IconHost.Status() end
    if ns.GuestMaps then s.guests = ns.GuestMaps.Status() end -- ((1.9.2-beta1) other add-ons' own map layers)
    if #found == 0 then return end
    s.fields = s.fields or {}
    for _, f in ipairs(found) do
        if not s.fields[f[1]] then s.fields[f[1]] = ("%s, %.1f s, %s"):format(tostring(f[2]), Since(), when) end
    end
    local core = ns.Core
    local function Record(f)
        return { field = f[1], by = tostring(f[2]), t = Since(), when = when,
            leaveMap = On() and true or false, touched = core ~= nil and core.Touched ~= nil and core.Touched() == true,
            ring = RingLines() }
    end
    if not s.first then s.first = Record(found[1]) end
    -- ((1.9.0-beta4) the first field tainted by this add-on itself: the author's 1.9.0-beta2 stamp had only Questie's -
    -- the owningMap of its own HereBeDragons pins, set by Blizzard's AcquirePin under Questie's call -, which /unroll taint
    -- headed "TAINTED" as if it were ours)
    if not s.ours then
        for _, f in ipairs(found) do
            if tostring(f[2]):find(ADDON_NAME, 1, true) then
                s.ours = Record(f)
                break
            end
        end
    end
end
NW.Check = Check

-- /unroll taint (Core.lua): the probes' lines - none when they never ran (leaveMap never on)
function NW.TaintReport(Print)
    local db = ns.db
    local s = db and db.noWrites
    if not (type(s) == "table" and s.rev == REV) then
        if Probing() then Print("the game's map: not checked yet this session (it is checked as the map opens)") end
        return
    end
    local now = session
    if now then
        local f = now.ours
        if f then
            Print(("the game's map: TAINTED - %s by %s, %.1f s after login (%s); leaveMap %s then, the old way wrote the map this session: %s"):format(
                f.field, f.by, f.t, f.when, f.leaveMap and "on" or "off", f.touched and "yes" or "no"))
            Print("  our last actions before it: " .. (#f.ring > 0 and table.concat(f.ring, "; ") or "none"))
        else
            Print(("the game's map: clean of ours - %d checks this session (its map, its view, %d pins)"):format(now.checks, now.pins))
            -- ((1.9.0-beta4) another add-on's own change, told apart: its icons' pins taken from the map's pools)
            if now.first then
                Print(("  another add-on's change seen: %s by %s, %.1f s after login (%s)"):format(now.first.field, now.first.by, now.first.t, now.first.when))
            end
        end
    elseif Probing() then
        Print("the game's map: not checked yet this session (it is checked as the map opens)")
    else
        Print("the game's map: not checked this session (leaveMap off)")
    end
    local parts = {}
    for _, e in ipairs(P1_EVENTS) do
        local r = s.p1[e]
        if r then
            parts[#parts + 1] = ("%s %d of %d%s"):format(e, r.inside, r.n, r.lastInside and (" (last " .. r.lastInside .. ")") or "")
        end
    end
    Print("events inside our calls: " .. (#parts > 0 and table.concat(parts, ", ") or "none seen yet"))
    local calls = {}
    for k, n in pairs(s.calls) do calls[#calls + 1] = ("%s %d"):format(k, n) end
    table.sort(calls)
    Print("our calls that fire them: " .. (#calls > 0 and table.concat(calls, ", ") or "none"))
    -- ((1.9.0-beta3) other add-ons' icons in the view - IconHost.lua IH.Status)
    if ns.IconHost and ns.IconHost.Status then Print(ns.IconHost.Status()) end
    if ns.GuestMaps then Print(ns.GuestMaps.Status()) end -- ((1.9.2-beta1) GuestMaps.lua)
    if ns.Compat then Print(ns.Compat.Status()) end -- ((1.9.3-beta2) Compat.lua)
end

---------------------------------------------------------------------------
-- The strata (docs/no-writes-view.md 9.3). Other add-ons' icons cannot be ordered by levels: Questie sets its own and
-- fixes them after every placement (QuestieMap.lua:368-376 -> QuestieMapUtils.lua:53-72 SetDrawOrder: 2016 and up) and
-- leaves the strata to the parent (:67). So the view stays in the map's strata S (WorldMapFrame's: MEDIUM -
-- MapCanvasFrameTemplate -, or the game rule WorldMapFrameStrata's, set in WorldMapMixin:OnShow, Blizzard_WorldMap.lua:
-- 388-390), under those icons: its art, the place names, the catcher. The icon layer and what of ours lies over the
-- icons go to T, the strata just above S, each a child of WorldMapFrame beside the scroll container (never inside its
-- block): the layer at level 0, under every other frame of T - the map's own buttons and border too (design rule 9: a
-- clipping frame's children draw at its level, whatever theirs) -, ours over it at levels above Questie's (9430 and up -
-- from (1.9.0-beta10) the markers the game's map draws over such icons, NW.MarkLayer).
-- T is worked out again at each opening, after Blizzard's OnShow, and as the view comes up. The old way: none of it - no
-- strata, level or parent of ours changed (NW.Lift only notes the frame); back to it, each as it was.
---------------------------------------------------------------------------
local STRATA = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP" }
local RANK = {}
for i, s in ipairs(STRATA) do RANK[s] = i end
local lifts, liftList = {}, {} -- [frame] = { level, reparent, home = { parent, strata, fixed, level, fixedLevel } }
local liftT -- (the strata they are in now; nil: the old way's places)
local function Above() return STRATA[math.min(RANK[WorldMapFrame:GetFrameStrata()] + 1, #STRATA)] end
local function LiftOne(f, L, T)
    if not L.home then
        L.home = { parent = f:GetParent(), strata = f:GetFrameStrata(), level = f:GetFrameLevel(),
            fixed = f.HasFixedFrameStrata ~= nil and f:HasFixedFrameStrata() == true,
            fixedLevel = f.HasFixedFrameLevel ~= nil and f:HasFixedFrameLevel() == true }
    end
    if L.reparent and f:GetParent() ~= WorldMapFrame then f:SetParent(WorldMapFrame) end
    if f.SetFixedFrameStrata then f:SetFixedFrameStrata(false) end
    f:SetFrameStrata(T)
    if f.SetFixedFrameStrata then f:SetFixedFrameStrata(true) end
    if L.level then ns.SetLevelFixed(f, L.level) end
end
local function DropOne(f, L)
    local h = L.home
    if not h then return end
    L.home = nil
    if L.reparent and f:GetParent() ~= h.parent then f:SetParent(h.parent) end
    if f.SetFixedFrameStrata then f:SetFixedFrameStrata(false) end
    f:SetFrameStrata(h.strata)
    if h.fixed then f:SetFixedFrameStrata(true) end
    if L.level then
        if h.fixedLevel then
            ns.SetLevelFixed(f, h.level)
        else
            if f.SetFixedFrameLevel then f:SetFixedFrameLevel(false) end
            f:SetFrameLevel(h.level)
        end
    end
end
-- A frame of ours that lies over other add-ons' icons in the no-writes view: in T at `level` (nil: its own), made a child
-- of WorldMapFrame there when `reparent`; lifted at once while the view is up, else as it comes
function NW.Lift(f, level, reparent)
    if not f or lifts[f] then return end
    local L = { level = level, reparent = reparent }
    lifts[f] = L
    liftList[#liftList + 1] = f
    if liftT then LiftOne(f, L, liftT) end
end
-- (Core.lua ModeChanged; this file's OnShow hook) on: every one in T, worked out again; off: back where the old way has it
-- ((1.9.3-beta9) BESIDE THE CANVAS. Frames of ours that take the mouse over the view and are children of the scroll
-- container the old way (Core.lua's catcher, Dungeon.lua's view): WorldMapFrame's while the view is up, as the icon layer -
-- an add-on asking whether the pointer is on the game's canvas (Leatrix Maps IsPointerOnMap: the mouse focus's parents up to
-- WorldMapFrame.ScrollContainer) is told no over the view, where the game's canvas under the pointer is not the map shown
-- (Leatrix's pin hover and its zone-name hover showed for the game's map under it: the adversarial review of beta 7). Their
-- strata and levels as they were (the same strata: the container's is the map's; their levels fixed).)
local besides, besideOn = {}, false
function NW.Beside(f)
    if not f or besides[f] then return end
    besides[f] = f:GetParent()
    if besideOn and f:GetParent() ~= WorldMapFrame then f:SetParent(WorldMapFrame) end
end
local function BesideAll(on)
    if besideOn == on then return end
    besideOn = on
    for f, home in pairs(besides) do
        local to = on and WorldMapFrame or home
        if f:GetParent() ~= to then f:SetParent(to) end
    end
end
function NW.Strata(on)
    BesideAll(on)
    -- ((1.9.0-beta10) the markers the game's map draws over other add-ons' icons: on their layer in T while the view is up,
    -- on the label layer the old way - Labels.lua SetUpper)
    if ns.Labels and ns.Labels.SetUpper then ns.Labels:SetUpper(on and NW.MarkLayer() or nil) end
    if on then
        local T = Above()
        if T == liftT then return end
        liftT = T
        for _, f in ipairs(liftList) do LiftOne(f, lifts[f], T) end
    elseif liftT then
        liftT = nil
        for _, f in ipairs(liftList) do DropOne(f, lifts[f]) end
    end
end
function NW.LiftStrata() return liftT end

---------------------------------------------------------------------------
-- Other add-ons' icons: the layer, the view's changes (Core.lua DrawFrame -> Drawn)
---------------------------------------------------------------------------
local iconLayer
function NW.IconLayer()
    if iconLayer then return iconLayer end
    local c = WorldMapFrame and WorldMapFrame.ScrollContainer
    if not c then return nil end
    iconLayer = CreateFrame("Frame", nil, WorldMapFrame) -- (beside the scroll container, over its rect: THE STRATA)
    iconLayer:SetAllPoints(c)
    iconLayer:SetClipsChildren(true)
    iconLayer:EnableMouse(false)
    ns.SetLevelFixed(iconLayer, ICON_LEVEL)
    NW.Lift(iconLayer, ICON_LEVEL)
    iconLayer:SetShown(Viewing())
    return iconLayer
end
-- ((1.9.0-beta10) THE MARKERS OVER THE ICONS. The game's map draws its quest pins over other add-ons' icons:
-- Blizzard_WorldMap.lua's pin levels put the quests of the log, the tracked one's waypoint, quest offers, bonus objectives,
-- world quests and events above PIN_FRAME_LEVEL_AREA_POI, where HereBeDragons' pins are (Questie's icons) - its flight
-- points and entrances below. Ours were all drawn on the label layer, under the icon layer: the author's beta-9 test,
-- Questie on, at Stone Cairn Lake - "but now we have overlapping icons again double drawn": our "?" under Questie's,
-- Questie's tooltip over it, ours beside it. The player on 1.6.2 had met the same ("i think this is a 3 way conflict
-- between questie us and wow"), and 1.6.3 gave such a marker the mouse (Pins.lua THE MOUSE), which this view had lost.
-- So those markers are drawn here (Labels.lua SetUpper: their textures made on this frame, anchored to the label layer
-- as the rest), over the icon layer and under the map pin, and their mouse frame is here too (Pins.lua Place).
local markLayer
function NW.MarkLayer()
    if markLayer then return markLayer end
    local c = WorldMapFrame and WorldMapFrame.ScrollContainer
    if not c then return nil end
    markLayer = CreateFrame("Frame", nil, WorldMapFrame) -- (beside the scroll container, over its rect: THE STRATA)
    markLayer:SetAllPoints(c)
    markLayer:SetClipsChildren(true)
    markLayer:EnableMouse(false)
    ns.SetLevelFixed(markLayer, MARK_LEVEL)
    NW.Lift(markLayer, MARK_LEVEL)
    markLayer:SetShown(Viewing())
    return markLayer
end
local viewFns = {}
function NW.OnViewChanged(fn)
    if type(fn) == "function" then viewFns[#viewFns + 1] = fn end
end
local last = {} -- (the view the callbacks last saw: x, y, vw, W, H; none since the view came up)

---------------------------------------------------------------------------
-- The map pin
---------------------------------------------------------------------------
-- (the game's rule against it - WaypointLocationDataProviderMixin:CanPlacePin)
local function PinRuleOff()
    local R, G = C_GameRules, Enum and Enum.GameRule
    return R ~= nil and G ~= nil and G.WorldMapTrackingPinDisabled ~= nil and Call(R.IsGameRuleActive, G.WorldMapTrackingPinDisabled) == true
end
-- (the game's map has a pin where its client ships the pin's provider - WoW Forever: Blizzard_SharedMapDataProviders
-- WaypointLocationDataProvider.lua, added to the map in Blizzard_WorldMap.lua AddStandardDataProviders; Classic Era: none,
-- though its UI code calls C_Map.SetUserWaypoint elsewhere (Blizzard_PlunderstormPrematchUI) - and no game rule turns it
-- off)
local function PinAPI()
    return WaypointLocationDataProviderMixin ~= nil and not PinRuleOff()
end
local function XY(pos)
    if type(pos) ~= "table" then return nil end
    local x, y
    if pos.GetXY then x, y = Call(pos.GetXY, pos) else x, y = pos.x, pos.y end
    if Num(x) and Num(y) then return x, y end
end
-- The pin's point on the world map (the camera's units): on its own map where the add-on lays that out, else on the nearest
-- map above it that it does (C_Map.GetUserWaypointPositionForMap)
local function PinWorld()
    local wp = Call(C_Map.GetUserWaypoint)
    if type(wp) ~= "table" or not Num(wp.uiMapID) then return nil end
    local px, py = XY(wp.position)
    local M = ns.GetMap(wp.uiMapID)
    if M and px then return M.x0 + px * (M.x1 - M.x0), M.y0 + py * (M.y1 - M.y0) end
    local id, guard = wp.uiMapID, 0
    while Num(id) and id ~= 0 and guard < 8 do
        local info = Call(C_Map.GetMapInfo, id)
        id = type(info) == "table" and info.parentMapID
        local P = Num(id) and ns.maps[id]
        if P then
            local qx, qy = XY(Call(C_Map.GetUserWaypointPositionForMap, id))
            if qx then return P.x0 + qx * (P.x1 - P.x0), P.y0 + qy * (P.y1 - P.y0) end
        end
        guard = guard + 1
    end
end
local pin -- { frame, tex, hi, sx, sy } (sx, sy: where it is drawn - container px; nil: not drawn)
local function MakePin()
    if pin then return pin end
    local c = WorldMapFrame and WorldMapFrame.ScrollContainer
    if not c then return nil end
    local f = CreateFrame("Frame", nil, WorldMapFrame) -- (in T over the view's rect, above the icons: THE STRATA)
    f:SetAllPoints(c)
    f:SetClipsChildren(true)
    f:EnableMouse(false)
    ns.SetLevelFixed(f, PIN_LEVEL)
    NW.Lift(f, PIN_LEVEL)
    local t = f:CreateTexture(nil, "ARTWORK")
    t:SetSize(PIN_SIZE, PIN_SIZE)
    local h = f:CreateTexture(nil, "OVERLAY")
    h:SetSize(PIN_SIZE, PIN_SIZE)
    h:SetAtlas("Waypoint-MapPin-Highlight", false)
    h:SetBlendMode("ADD")
    h:Hide()
    t:Hide()
    pin = { frame = f, tex = t, hi = h }
    return pin
end
local function PinHide()
    if not pin then return end
    pin.tex:Hide()
    pin.hi:Hide()
    pin.sx, pin.sy = nil, nil
end
local function PinDraw()
    if not (Viewing() and PinAPI()) then
        PinHide()
        return
    end
    local x, y = PinWorld()
    local p = x and MakePin()
    if not p then
        PinHide()
        return
    end
    local sx, sy = ns.Core.WorldToLayer(x, y)
    local _, v = ns.Core.Cam()
    if not (v and sx > -PIN_SIZE and sx < v.W + PIN_SIZE and sy > -PIN_SIZE and sy < v.H + PIN_SIZE) then
        PinHide()
        return
    end
    local atlas = Call(C_SuperTrack.IsSuperTrackingUserWaypoint) == true and "Waypoint-MapPin-Tracked" or "Waypoint-MapPin-Untracked"
    if p.atlas ~= atlas then
        p.tex:SetAtlas(atlas, false)
        p.atlas = atlas
    end
    p.tex:ClearAllPoints()
    p.tex:SetPoint("CENTER", p.frame, "TOPLEFT", sx, -sy)
    p.hi:ClearAllPoints()
    p.hi:SetPoint("CENTER", p.tex, "CENTER", 0, 0)
    p.tex:Show()
    p.sx, p.sy = sx, sy
end
NW.PinDraw = PinDraw
local function PinUnderCursor()
    if not (pin and pin.sx and ns.Core.MouseOnView()) then return false end
    local cx, cy = ns.Core.CursorPos()
    return math.abs(cx - pin.sx) <= PIN_HIT and math.abs(cy - pin.sy) <= PIN_HIT
end

-- The pin's tooltip (Blizzard's lines, an add-on frame)
local tip
local function TipShow()
    if not tip then
        tip = CreateFrame("Frame", nil, UIParent)
        if tip.SetFrameStrata then tip:SetFrameStrata("TOOLTIP") end
        local bg = tip:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(tip)
        bg:SetColorTexture(0.04, 0.035, 0.03, 0.94)
        tip.title = tip:CreateFontString(nil, "OVERLAY")
        tip.title:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 13, "")
        tip.title:SetTextColor(1, 1, 1)
        tip.title:SetPoint("TOPLEFT", tip, "TOPLEFT", 8, -6)
        tip.title:SetJustifyH("LEFT")
        tip.text = tip:CreateFontString(nil, "OVERLAY")
        tip.text:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 12, "")
        tip.text:SetPoint("TOPLEFT", tip.title, "BOTTOMLEFT", 0, -4)
        tip.text:SetJustifyH("LEFT")
        tip.text:SetWidth(240)
    end
    tip.title:SetText(MAP_PIN_SHARING or "Map Pin Sharing")
    -- (MAP_PIN_SHARING_TOOLTIP in the normal colour, MAP_PIN_REMOVE in green: GameTooltip_AddNormalLine / AddColoredLine)
    tip.text:SetText(("|cffffd100%s|r\n|cff20ff20%s|r"):format(MAP_PIN_SHARING_TOOLTIP or "", MAP_PIN_REMOVE or ""))
    local w = math.max(tip.title:GetStringWidth() or 0, 240)
    local h = (tip.title:GetStringHeight() or 14) + (tip.text:GetStringHeight() or 42) + 16
    tip:SetSize(w + 16, h)
    tip:ClearAllPoints()
    local x, y = GetCursorPosition()
    local s = UIParent:GetEffectiveScale()
    tip:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / s + 14, y / s + 14)
    tip:Show()
end
local hovered = false
local function PinHover()
    local on = PinUnderCursor()
    if on then TipShow() elseif hovered and tip and tip:IsShown() then tip:Hide() end
    local lit = on and pin ~= nil and pin.sx ~= nil
    if pin and pin.hi:IsShown() ~= lit then pin.hi:SetShown(lit) end -- (a widget call only when it changes)
    hovered = on
end

-- Would a left click place the pin: Ctrl down, or the game's map pin button pressed (toggle: that button's way)
local function Placing()
    if not PinAPI() then return false end
    if IsControlKeyDown and IsControlKeyDown() then return true, false end
    local b = WorldMapFrame and WorldMapFrame.WorldMapTrackingPinButton
    if b and b.isActive == true then return true, true end
    return false
end
-- The map that takes the pin at world point (x, y): the zone or city there, else its continent - one the game allows a pin
-- on; with the point on it (0 - 1)
local function PinMapAt(x, y)
    local core = ns.Core
    local c = core.ContinentAt(x, y)
    local z = c and core.ZoneAt(x, y, c)
    for _, id in ipairs({ z or false, c or false }) do
        local M = id and ns.maps[id]
        if M and ns.RectContains(M, x, y) and Call(C_Map.CanSetUserWaypointOnMap, id) == true then
            return id, (x - M.x0) / (M.x1 - M.x0), (y - M.y0) / (M.y1 - M.y0)
        end
    end
end
-- (Core.lua OurClick, first) a placing click: the pin set at the cursor, or taken off over it. true: the click was this.
-- ((1.9.3-beta9) `canvas`: a click of the view's map itself, a right one too - the game's canvas handler takes any button
-- (WaypointLocationDataProviderMixin:OnCanvasClickHandler), at its place among other add-ons' (Compat.lua TheirClick))
function NW.PlaceClick(button, canvas)
    if button ~= "LeftButton" and not (canvas and button == "RightButton") then return false end
    local placing, toggle = Placing()
    if not placing then return false end
    if PinUnderCursor() then
        ns.C3("C_Map.ClearUserWaypoint", C_Map.ClearUserWaypoint)
        ns.C3("C_SuperTrack.SetSuperTrackedUserWaypoint", C_SuperTrack.SetSuperTrackedUserWaypoint, false)
        Sound("UI_MAP_WAYPOINT_REMOVE")
        PinDraw()
        return true
    end
    local x, y = ns.Core.CursorWorld()
    local id, mx, my
    if x then id, mx, my = PinMapAt(x, y) end
    if not id then return true end -- (no map takes a pin here: the click is spent, nothing else - see the header)
    Sound(toggle and "UI_MAP_WAYPOINT_CLICK_TO_PLACE" or "UI_MAP_WAYPOINT_CONTROL_CLICK")
    local point = Call(UiMapPoint.CreateFromCoordinates, id, mx, my)
    if point then
        ns.C3("C_Map.SetUserWaypoint", C_Map.SetUserWaypoint, point)
        ns.C3("C_SuperTrack.SetSuperTrackedUserWaypoint", C_SuperTrack.SetSuperTrackedUserWaypoint, false)
    end
    PinDraw()
    return true
end
-- (Core.lua OurClick, after Follow's) the pin's own left click: its link into chat with the chat-link modifier, else
-- super-tracked on / off. true: the click was the pin's.
function NW.PinClick(button)
    if button ~= "LeftButton" or not PinAPI() or not PinUnderCursor() then return false end
    if IsModifiedClick and IsModifiedClick("CHATLINK") then
        -- ((1.9.3-beta12, the author: "shift clicking the pin does not put it in chat") InsertLink puts it into a chat box
        -- that is open only (ChatFrameUtilOverrides.lua: GetActiveWindow, else false) - the game's pin does no more, and
        -- copies a slash command to the clipboard, which is Blizzard's code's alone; with the chat box closed, chat opened
        -- with the link, the game's own way for a link (ChatFrameUtil.LinkItem))
        local link = Call(C_Map.GetUserWaypointHyperlink)
        local U = ChatFrameUtil
        if link and U and U.InsertLink then
            local ok, put = pcall(U.InsertLink, link)
            if not (ok and put) and U.OpenChat then pcall(U.OpenChat, link) end
        end
        Sound("UI_MAP_WAYPOINT_CHAT_SHARE")
        return true
    end
    local track = Call(C_SuperTrack.IsSuperTrackingUserWaypoint) ~= true
    ns.C3("C_SuperTrack.SetSuperTrackedUserWaypoint", C_SuperTrack.SetSuperTrackedUserWaypoint, track)
    Sound(track and "UI_MAP_WAYPOINT_SUPER_TRACK_ON" or "UI_MAP_WAYPOINT_SUPER_TRACK_OFF")
    PinDraw()
    return true
end

---------------------------------------------------------------------------
-- The breadcrumb
---------------------------------------------------------------------------
local crumb -- { frame, buttons, ids }
local crumbT, crumbLate = -1e9, false
local function CrumbFly(M)
    local core = ns.Core
    if not (M and core) then return end
    if ns.Dungeon and ns.Dungeon.IsActive and ns.Dungeon:IsActive() then ns.Dungeon:Exit("instant") end
    local _, v = core.Cam()
    if not v then return end
    core.FlyToView(M.cx, M.cy, math.min(ns.WidthForZoom(v, M, 1), 1))
end
local function CrumbButton(i)
    local b = crumb.buttons[i]
    if b then return b end
    b = CreateFrame("Button", nil, crumb.frame) -- (the bar's strata and level: THE STRATA)
    b:SetHeight(30)
    local n = b:CreateTexture(nil, "BACKGROUND")
    n:SetAllPoints(b)
    if i == 1 then
        -- (NavMenu-HomeButton-up)
        n:SetTexture(HELP)
        n:SetTexCoord(0.453125, 0.703125, 0.0078125, 0.2421875)
    else
        -- (NavButtonTemplate's NormalTexture, tiled)
        n:SetTexture(HELP_TILE, "REPEAT", "CLAMP")
        if n.SetHorizTile then n:SetHorizTile(true) end
        n:SetTexCoord(0, 1, 0.0625, 0.12109375)
    end
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(b)
    hl:SetTexture(HELP)
    hl:SetTexCoord(0.00195313, 0.25195313, 0.65625, 0.921875)
    hl:SetBlendMode("ADD")
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.text:SetPoint("LEFT", b, "LEFT", i == 1 and 12 or 20, 0)
    b.text:SetJustifyH("LEFT")
    -- (NavButtonTemplate's arrowUp, right of the button: the next one's)
    b.arrow = b:CreateTexture(nil, "OVERLAY", nil, 2)
    b.arrow:SetSize(21, 30)
    b.arrow:SetPoint("LEFT", b, "RIGHT", -2, 0)
    b.arrow:SetTexture(HELP)
    b.arrow:SetTexCoord(0.88867188, 0.92968750, 0.296875, 0.53125)
    b:SetScript("OnClick", function(self) CrumbFly(self.map) end)
    crumb.buttons[i] = b
    return b
end
local function MakeCrumb()
    if crumb then return crumb end
    local nav = WorldMapFrame and WorldMapFrame.NavBar
    if not nav then return nil end
    local f = CreateFrame("Frame", nil, WorldMapFrame)
    NW.Lift(f, TOP_LEVEL)
    f:SetAllPoints(nav)
    f:EnableMouse(true) -- (the nav bar under it takes no click: its buttons would switch the game's map)
    -- (NavBarTemplate's background, tiled)
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(f)
    bg:SetTexture(HELP_TILE, "REPEAT", "CLAMP")
    if bg.SetHorizTile then bg:SetHorizTile(true) end
    bg:SetTexCoord(0, 1, 0.1875, 0.25390625)
    f:Hide()
    crumb = { frame = f, bg = bg, nav = nav, buttons = {}, ids = {} }
    return crumb
end
local function CrumbHide()
    if crumb then crumb.frame:Hide() end
    if ns.Compat and ns.Compat.BarOurs then ns.Compat.BarOurs(false) end
end
-- ((1.9.3-beta8) where the bar stands: in Leatrix Maps' title bar right of its quest count, at its height (Compat.lua
-- FrameBar: its row unticked - ours, by default), without our background (its own shows); else over the game's nav bar
local function CrumbPlace(c, B)
    local f = c.frame
    f:ClearAllPoints()
    if B then
        local nh = c.nav:GetHeight() or 32
        local s = (B.bar:GetHeight() or 22) / (nh > 0 and nh or 32)
        f:SetScale(s)
        f:SetHeight(nh)
        f:SetPoint("LEFT", B.count, "RIGHT", 8 / s, 0)
        f:SetPoint("RIGHT", B.bar, "RIGHT", -64 / s, 0)
        c.bg:Hide()
    else
        f:SetScale(1)
        f:SetAllPoints(c.nav)
        c.bg:Show()
    end
    c.inBar = B
end
local function CrumbUpdate()
    crumbT, crumbLate = GetTime(), false
    -- ((1.9.3-beta3) the bar stands for the game's nav bar: another add-on's own title there - Leatrix Maps' simple frame -
    -- and its row ticked, none - Compat.lua)
    if not Viewing() or (ns.Compat and ns.Compat.Defers("frame")) then
        CrumbHide()
        return
    end
    local c = MakeCrumb()
    if not c then return end
    local B = ns.Compat and ns.Compat.FrameBar and ns.Compat.FrameBar()
    if c.inBar ~= B then CrumbPlace(c, B) end
    if ns.Compat and ns.Compat.BarOurs then ns.Compat.BarOurs(B ~= nil, B) end
    local chain = ns.Core.ViewChain()
    local same = #chain == #c.ids
    for i, M in ipairs(chain) do if c.ids[i] ~= M.id then same = false end end
    if same and c.frame:IsShown() then return end
    local x = 0
    for i, M in ipairs(chain) do
        c.ids[i] = M.id
        local b = CrumbButton(i)
        b.map = M
        b.text:SetText((i == 1 and (WORLD or "World")) or M.name or "?")
        local w = (b.text:GetStringWidth() or 60) + (i == 1 and 26 or 36)
        b:SetWidth(w)
        b:ClearAllPoints()
        b:SetPoint("LEFT", c.frame, "LEFT", x, 0)
        b.arrow:SetShown(i < #chain)
        b:Show()
        x = x + w + (i < #chain and 17 or 0)
    end
    for i = #chain + 1, #c.ids do c.ids[i] = nil end
    for i = #chain + 1, #c.buttons do c.buttons[i]:Hide() end
    c.frame:Show()
end
NW.CrumbUpdate = CrumbUpdate

---------------------------------------------------------------------------
-- (1.9.0-beta4) THE QUEST PANEL'S BUTTON. The author's 1.9.0-beta2 and beta3 tests: "the button to colaps the quest
-- pannel is missing". Blizzard's WorldMapFrame.SidePanelToggle (Blizzard_WorldMap.lua:349, at the scroll container's
-- BOTTOMRIGHT -2, 1; the template Blizzard_WorldMapTemplates.xml:161-215) is the one map button without a strata of
-- its own - the map's, at a low level -, every other one is HIGH: so our view covers it, its look and its clicks.
-- Its look is drawn by us in T (THE STRATA), from its two buttons' own textures and state, read; its click stays its
-- own: Core.lua's catcher leaves a gap over it (its hit rect short by the button's bottom row, a strip of ours left of
-- the button), so a press there is the game's button's, run by the game - nothing of ours calls into the map.
---------------------------------------------------------------------------
local PANEL_LEVEL = 9460 -- (T: as the map buttons - MapMenu.lua BUTTON_LEVEL)
local panel              -- { rep, shadow, tex, hi, strip, gap, look }
local function PanelToggle() return WorldMapFrame and WorldMapFrame.SidePanelToggle end
-- The one of its two buttons shown (OpenButton: the panel closed; CloseButton: open - WorldMapSidePanelToggleMixin:Refresh)
local function PanelButton(T)
    if T.CloseButton and T.CloseButton:IsShown() then return T.CloseButton end
    if T.OpenButton and T.OpenButton:IsShown() then return T.OpenButton end
end
local function MouseFoc()
    if GetMouseFoci then
        local f = GetMouseFoci()
        return f and f[1]
    end
    return GetMouseFocus and GetMouseFocus()
end
local function PanelLook()
    local P, T = panel, PanelToggle()
    if not (P and T) then return end
    local b = T:IsShown() and PanelButton(T)
    local show = b ~= nil and b ~= false and Viewing()
    if P.rep:IsShown() ~= show then P.rep:SetShown(show) end
    if not show then return end
    local pushed = b:GetButtonState() == "PUSHED"
    local src = pushed and b:GetPushedTexture() or b:GetNormalTexture()
    local key = tostring(b) .. (pushed and ":down" or ":up")
    if P.look ~= key and src then
        P.look = key
        local atlas = src.GetAtlas and src:GetAtlas()
        if atlas then P.tex:SetAtlas(atlas) else P.tex:SetTexture(src:GetTexture()) end
        local h = b:GetHighlightTexture()
        if h and h:GetTexture() then P.hi:SetTexture(h:GetTexture()) end
    end
    local over = MouseFoc() == b
    if P.hi:IsShown() ~= over then P.hi:SetShown(over) end
end
-- The gap in Core.lua's catcher over the button while the view is up and the button shows; else the catcher whole
local function PanelGap()
    local P, T = panel, PanelToggle()
    local catcher = ns.Core and ns.Core.Catcher and ns.Core.Catcher()
    if not (P and catcher) then return end
    local gap = T ~= nil and T:IsShown() and Viewing()
    local w, h
    if gap then
        -- (the button's corner, from its own rect: Blizzard places it 2 px in from the right and 1 up from the bottom)
        local s1, s2 = T:GetEffectiveScale(), catcher:GetEffectiveScale()
        local l, t = T:GetLeft(), T:GetTop()
        local r, b = catcher:GetRight(), catcher:GetBottom()
        if not (l and t and r and b) then gap = false else w, h = (r * s2 - l * s1) / s2, (t * s1 - b * s2) / s2 end
    end
    if gap then
        if P.gap and P.w == w and P.h == h then return end
        P.gap, P.w, P.h = true, w, h
        catcher:SetHitRectInsets(0, 0, 0, h)
        P.strip:ClearAllPoints()
        P.strip:SetPoint("BOTTOMLEFT", catcher, "BOTTOMLEFT")
        P.strip:SetPoint("TOPRIGHT", catcher, "BOTTOMRIGHT", -w, h)
        P.strip:Show()
    elseif P.gap ~= false then
        P.gap, P.w, P.h = false, nil, nil
        catcher:SetHitRectInsets(0, 0, 0, 0)
        P.strip:Hide()
    end
end
local function MakePanel()
    local T = PanelToggle()
    local catcher = ns.Core and ns.Core.Catcher and ns.Core.Catcher()
    if panel or not (T and catcher) then return end
    local rep = CreateFrame("Frame", nil, WorldMapFrame)
    rep:SetAllPoints(T)
    rep:EnableMouse(false)
    NW.Lift(rep, PANEL_LEVEL)
    local shadow = rep:CreateTexture(nil, "BACKGROUND")
    shadow:SetAtlas("MapCornerShadow-Right", true) -- (the template's, under each of its buttons: BOTTOMRIGHT 2, -1)
    shadow:SetPoint("BOTTOMRIGHT", rep, "BOTTOMRIGHT", 2, -1)
    local tex = rep:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints(rep)
    local hi = rep:CreateTexture(nil, "OVERLAY")
    hi:SetSize(48, 48) -- (the template's highlight: 48 px, ADD, centred)
    hi:SetPoint("CENTER", rep, "CENTER")
    hi:SetBlendMode("ADD")
    hi:Hide()
    rep:Hide()
    -- the strip of ours left of the gap: the catcher's, for the mouse (Core.lua MouseOnView, its presses), the wheel too
    local strip = CreateFrame("Frame", nil, catcher)
    ns.SetLevelFixed(strip, catcher:GetFrameLevel())
    strip:EnableMouse(true)
    strip:EnableMouseWheel(true)
    strip:SetScript("OnMouseWheel", function(_, delta)
        local fn = catcher:GetScript("OnMouseWheel")
        if fn then fn(catcher, delta) end
    end)
    strip:Hide()
    catcher.gapStrip = strip
    panel = { rep = rep, shadow = shadow, tex = tex, hi = hi, strip = strip }
    -- (its state as it changes: read-only hooks on its two buttons - the look follows at once)
    for _, b in ipairs({ T.OpenButton, T.CloseButton }) do
        if b then
            for _, s in ipairs({ "OnShow", "OnHide", "OnMouseDown", "OnMouseUp", "OnEnter", "OnLeave" }) do
                b:HookScript(s, PanelLook)
            end
        end
    end
    T:HookScript("OnShow", function() PanelGap() PanelLook() end)
    T:HookScript("OnHide", function() PanelGap() PanelLook() end)
end
local function PanelUpdate()
    if not panel then
        if not Viewing() then return end
        MakePanel()
    end
    PanelGap()
    PanelLook()
end
NW.PanelUpdate = PanelUpdate

---------------------------------------------------------------------------
-- The view drawn (Core.lua DrawFrame, the no-writes view) and gone (Core.lua GoOff, ModeChanged)
---------------------------------------------------------------------------
function NW.Drawn(cam, v)
    -- (the view up before this file's OnShow hook ran - Core.lua's draws first: its frames to T now, before any is made)
    if not liftT then NW.Strata(true) end
    local L = NW.IconLayer()
    if L and not L:IsShown() then L:Show() end
    local M = NW.MarkLayer()
    if M and not M:IsShown() then M:Show() end
    if last.x == cam.x and last.y == cam.y and last.vw == cam.vw and last.W == v.W and last.H == v.H then return end
    last.x, last.y, last.vw, last.W, last.H = cam.x, cam.y, cam.vw, v.W, v.H
    PinDraw()
    if GetTime() - crumbT >= CRUMB_EVERY then CrumbUpdate() else crumbLate = true end
    for _, fn in ipairs(viewFns) do
        local ok, err = pcall(fn)
        if not ok then geterrorhandler()(err) end
    end
end
function NW.Off()
    last.x = nil
    if iconLayer and iconLayer:IsShown() then iconLayer:Hide() end
    if markLayer and markLayer:IsShown() then markLayer:Hide() end
    PinHide()
    if tip then tip:Hide() end
    hovered = false
    CrumbHide()
    PanelUpdate() -- ((1.9.0-beta4) the catcher whole again, the button's look gone: THE QUEST PANEL'S BUTTON)
end

---------------------------------------------------------------------------
-- The watcher (each frame the map shows): the cursor, the hover, the breadcrumb's last naming, P2's timer
---------------------------------------------------------------------------
local cursorSet -- (the cursor this file set; nil: none)
local function SetMapCursor(want)
    if want == cursorSet then return end
    cursorSet = want
    if want then
        if SetCursor then SetCursor(want) end
    elseif ResetCursor then
        ResetCursor()
    end
end
-- This file's one frame: the probe P1's events (the map pin's two among them) and the watcher (its OnUpdate while the map
-- shows) - made the first time the setting is on (Start: Core.lua's Setup, or the setting turned on - Core.lua ModeChanged).
-- Before that, with the old way, nothing of this file runs.
local frame
local acc, p2acc = 0, 0
local function Watch(_, elapsed)
    elapsed = elapsed or 0
    p2acc = p2acc + elapsed
    if p2acc >= P2_EVERY then
        p2acc = 0
        Check("open")
    end
    if not Viewing() then
        SetMapCursor(nil)
        PanelUpdate() -- ((1.9.0-beta4) the view down, the map open - the dungeon view, standby: the catcher whole)
        return
    end
    local want
    local dg = ns.Dungeon and ns.Dungeon.HoverView and ns.Dungeon:HoverView() -- (lights a door - and lets go of it)
    if ns.Core.MouseOnView() then
        if Placing() then want = "MAP_PIN_CURSOR" else want = dg end
    end
    SetMapCursor(want)
    if crumbLate and GetTime() - crumbT >= CRUMB_EVERY then CrumbUpdate() end
    acc = acc + elapsed
    if acc < 0.05 then return end
    acc = 0
    PinHover()
    PanelUpdate() -- ((1.9.0-beta4) THE QUEST PANEL'S BUTTON: a widget call only when something changed)
end
function NW.Start()
    if frame or not Probing() or not WorldMapFrame then return end
    frame = CreateFrame("Frame")
    frame:Hide()
    for _, e in ipairs(P1_EVENTS) do pcall(frame.RegisterEvent, frame, e) end
    frame:SetScript("OnEvent", function(_, event)
        P1(event)
        if event == "USER_WAYPOINT_UPDATED" or event == "SUPER_TRACKING_CHANGED" then PinDraw() end
    end)
    frame:SetScript("OnUpdate", Watch)
    WorldMapFrame:HookScript("OnShow", function()
        p2acc = 0
        if On() then NW.Strata(true) end -- (after Blizzard's OnShow: the game rule's strata - THE STRATA)
        Check("opened")
        frame:Show()
    end)
    WorldMapFrame:HookScript("OnHide", function()
        Check("closed")
        frame:Hide()
        SetMapCursor(nil)
        NW.Off()
    end)
    if WorldMapFrame:IsShown() then
        if On() then NW.Strata(true) end -- (the map already open: as its OnShow hook would have)
        frame:Show()
    end
    if ns.QuestAreas then ns.QuestAreas.Start() end -- ((1.9.0-beta4) the game's quest areas in the view - last)
end

-- (tests) the pin, the breadcrumb, the layer, the ring
NW.T = { Pin = function() return pin end, Crumb = function() return crumb end, Ring = function() return ring end,
    Tip = function() return tip end, Cursor = function() return cursorSet end, Session = function() return session end,
    ViewFns = function() return #viewFns end, Panel = function() return panel end }
