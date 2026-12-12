--[[
Endless Map - Compat.lua (1.9.3-beta2, WoW Forever and Classic Era): COMPATIBILITY - another add-on doing what Endless Map
does on the map, and Endless Map stepping aside for it.

THE RULE (the author, 2026-12-11): when another add-on does one of the map's jobs - Leatrix Maps' dungeon, flight point and
travel icons, the first - Endless Map finds it by itself and lets it: its own icons of that kind step aside, no double
icons, nothing for the player to set ("put the load on someone else"). Each such job is listed in the map menu's
Compatibility submenu, the add-on's name over a check mark per job, ticked by default; unticked, both show. Every conflict
found later is one more entry of ENTRIES below - not a fix of its own.

THE NO-WRITES VIEW: such an add-on draws on the game's own map canvas (frames made with WorldMapFrame:GetCanvas() as their
parent, placed at that map's coordinates), which lies hidden (alpha 0) under Endless Map's view and never moves: its icons
showed nowhere, or - in 1.9.2, the report of a player with Leatrix Maps - "weird buttons". So an entry's icons are
CARRIED into the view: each icon frame (the entry's own test, Is) is put on a frame of ours on the icon layer
(NoWrites.lua IconLayer - over the view, clipped to it) at the point of the map it was made for, as the view moves; the
add-on's own placing (its SetPoint) is post-hooked and answered with ours at once. Its size is the add-on's: our frame
stands in for the game's canvas (the container's scale over the layer's x the canvas scale, read - the game's map never
zooms in this view), so the icon's own scale (the add-on's: Leatrix keeps 1 / the canvas scale) gives the size it has on
the game's map. Nothing of the game's map is written: its canvas only loses children of another add-on's.

ANY ADD-ON (1.9.3-beta6): the author - "is there a way if the user has an addon that makes changes to the map, or adds icons
we can catch it and pass them through? so we dont have to do per addon patches?", "my goal here is seemless, so the user
does not have to worry". So every frame of another add-on's on the game's canvas is carried, entry or none (an entry only
adds what no frame tells: which of its icons do one of our jobs, its tooltip, where a click leads). Not the game's own (a
pin, a detail layer: Games), not a protected one. What it is comes of its own anchors (KindOf): one point on the canvas -
an ICON, on the holder at that point of the map, its own size (Leatrix Maps', Dungeon Journal's, Books on map's,
ProfessionMaster's pins); anchored over the canvas, or anchored nowhere with parts anchored to the canvas - an OVERLAY, on
the BOARD (ours: the canvas's size laid over its map in the view, zooming with it) with its anchors to the canvas set to
the board (routes, a trail of dots, a heat map: Books on map's trail, Deathlog's squares, Routes-like line frames); a
frame of the canvas's size on one point is an overlay too. Its parts - textures and frames in it (to DEPTH) anchored to
the canvas itself, looked for again when it gets more - go to the board with it. Never one taking the mouse over half the
canvas or more (a click catcher would take every click on this view). Their own placings, parentings, scalings are
post-hooked and answered at once; the view off, each goes back to the canvas at its own anchors (GiveBack).
(1.9.3-beta8, after an adversarial review of beta 7 against the sources of Questie, RXP Guides, Silver Dragon, Shortest
Path, Deathlog, Books on map, Dungeon Journal:) what a frame is comes of what it draws too - a frame on one point whose
contents lie far out of it or hold a Line (Questie's patrol paths, RXP's route segments) is an overlay, not an icon; and
everything IN a carried frame (to DEPTH, anchored or not, watched as it is placed) is taken by its own kind: a mark of
its own size on one point of a canvas-filling frame - an INNER icon, scaled to keep its size as on the game's map (Silver
Dragon's, Shortest Path's pins: up to beta 7 they grew with the zoom); a check box, slider or edit box there - a CONTROL,
kept on the map's window at its offset; one anchored to the canvas - a part on the board, found when it is anchored
however late (Deathlog's skull) and however deep (Shortest Path's pins three levels down).

WHERE THEY SHOW: an add-on of this kind draws for the one map the game's map is on (Leatrix_Maps.lua: PinData[
WorldMapFrame.mapID]) - in this view the player's zone, as the map opened. Its icons show while that map is shown at its
fit or deeper (GuestMaps.lua's rule: where the game's map would show it); and there, and only there, Endless Map's icons
of the jobs the entry has ticked step aside (Yields) - the author's choice: "Leatrix on its zone, ours elsewhere". A job
the add-on shows none of there (its option off) leaves ours. Elsewhere, and on that map farther out, ours show.

THE MOUSE: the carried icons take none (Leatrix's take none on the game's map either: its own hover and clicks read the
game's hidden canvas). A dungeon icon of the add-on stands for ours at the same door (the nearest of that map within
PROXY of the map's width): hovered, our tooltip; clicked, our dungeon maps (Labels.lua HitTest - ProxySpot). Any other: its
own name and description in a tooltip of ours, and a click on one that leads to a map (Leatrix: a zone crossing, a
portal, a boat - its row's 13th field) flies the view there, as the game's map switches to it under Leatrix.

COST: nothing without an entry's add-on loaded. With one: a count of the canvas's children each tenth of a second while
the map is open (its new icon frames), a placing per icon at each change of the view.
]]
local ADDON, ns = ...
if ns.inert then return end -- (1.3.1: another copy of the add-on runs - OneCopy.lua)
if ns.FLAVOR == "retail" then return end -- (the no-writes view: WoW Forever and Classic Era)

local CP = {}
ns.Compat = CP

local pairs, ipairs, type, floor, abs, max = pairs, ipairs, type, math.floor, math.abs, math.max

local ZOOM_EPS = 1e-4 -- (Core.lua Holds: a map shows a view from its fit)
local PROXY = 0.05    -- a carried dungeon icon stands for our door within this share of its map's width
local HIT = 0.8       -- the share of a carried icon's half size that takes the mouse
local SCAN = 0.1      -- seconds between looks for new icon frames

-- Endless Map's jobs another add-on can take: an item of Labels.lua -> its job (nil: none)
local function JobOf(it)
    if it.ways then return "travel" end -- (Portals.lua: a portal's, boat's, zeppelin's or tram's marker)
    if it.kind == "flight" then return "flights" end
    if (it.kind == "dungeon" or it.kind == "raid") and it.entrance and not it.detail then return "dungeons" end
end
local JOB_LABEL = {
    dungeons = "Dungeon and raid entrances",
    flights = "Flight masters",
    travel = "Portals, boats, zeppelins and trams",
    frame = "Map window frame",               -- (NoWrites.lua: our breadcrumb over the game's nav bar)
    window = "Moving the map window",         -- (MapWindow.lua: our title-bar handle, size grip, saved place and size)
    coords = "Coordinates",                   -- (MapCoords.lua: our two lines)
    questmarks = "Its icons over our quest markers", -- (Labels.lua: our markers give way where its icon lies - IconHost.lua)
    bubbles = "Party bubbles under its map buttons",  -- (PartyBubbles.lua: the column starts under its buttons)
}

-- (1.9.3-beta3) Leatrix Maps' saved options ("On" / "Off" strings, LeaMapsDB - a global, read at its ADDON_LOADED with these
-- defaults when unset: Leatrix_Maps.lua LoadVarChk; written back at logout, so the state of this session's start - those
-- needing a reload, SimpleMapFrame, exactly)
local function LeaOn(key, default)
    local db = rawget(_G, "LeaMapsDB")
    local v = type(db) == "table" and db[key] or nil
    if v == nil then v = default end
    return v == "On"
end
-- the game's nav bar hidden (Leatrix's simple map frame hides it: alpha 0, Hide, and again at each OnShow)
local function NavBarGone()
    local n = WorldMapFrame and WorldMapFrame.NavBar
    return n ~= nil and (not n:IsShown() or n:GetAlpha() == 0)
end

---------------------------------------------------------------------------
-- THE ENTRIES: one per add-on. addon: its folder; name: as the menu shows it; jobs: in the menu's order; Is(frame): one
-- of its map icons; Where(frame): its place (0 - 1) on the game map's current map (nil: the place the add-on gave it, read
-- from its own SetPoint on the game's canvas); Job(frame): which job it shows (nil: one of no job of ours - carried all the
-- same); Tip(frame): its tooltip's title and text; Link(frame): the map a click on it leads to. (1.9.3-beta3) settings:
-- the jobs that are no icons - [job] = function: whether the add-on does it now; off: the jobs unticked by default (the
-- author, 2026-12-11, on Leatrix's coordinates: they read the game's hidden map, so ours stay unless ticked)
---------------------------------------------------------------------------
local ENTRIES = {
    {
        -- Leatrix Maps 1.60.41-forever (Leatrix_Maps.lua, read 2026-12-11): its points of interest, CreatePOIFrame - a
        -- frame on WorldMapFrame:GetCanvas(), isLeaMapsPin, its row of Leatrix_Maps_Icons.lua as pin.data ({ kind, x, y
        -- (percent), name, description, ..., [12] rotation, [13] the map it leads to }), placed by PositionPOI
        id = "leatrix", addon = "Leatrix_Maps", name = "Leatrix Maps",
        jobs = { "dungeons", "flights", "travel", "frame", "window", "coords" },
        -- (1.9.3-beta3; Leatrix_Maps.lua, read 2026-12-11) SimpleMapFrame (default On, a reload): the window's top its own
        -- title bar, the game's nav bar hidden - our breadcrumb stood over it ("World > Eastern Kingdoms" on its title);
        -- UnlockMap (default On): the window placed at its saved place at each SynchronizeDisplayState and
        -- OnFrameSizeChanged, after ours; ShowCoords (default On): the game's coordinate lines moved to its footer - they
        -- read the game's map, hidden under this view (the author: ours stay - off by default)
        settings = {
            frame = function() return LeaOn("SimpleMapFrame", "On") and NavBarGone() end,
            window = function() return LeaOn("UnlockMap", "On") end,
            coords = function() return LeaOn("ShowCoords", "On") end,
        },
        -- ((1.9.3-beta8) frame: ours by default too - its title and zone menus read the game's map (WorldMapFrame.mapID),
        -- the player's zone under this view; the author, 2026-12-11: our breadcrumb by default, Leatrix's switchable)
        off = { coords = true, frame = true },
        Is = function(f) return f.isLeaMapsPin == true and type(f.data) == "table" end,
        Job = function(f)
            local k = f.data[1]
            if k == "Dungeon" or k == "Raid" or k == "Dunraid" then return "dungeons" end
            if k == "FlightA" or k == "FlightH" or k == "FlightN" then return "flights" end
            if type(k) == "string" and (k:find("^Travel") or k:find("^Portal")) then return "travel" end
        end,
        Tip = function(f)
            local d = f.data
            return type(d[4]) == "string" and d[4] or nil, type(d[5]) == "string" and d[5] or nil
        end,
        Link = function(f)
            local id = f.data[13]
            return type(id) == "number" and id or nil
        end,
    },
    {
        -- (1.9.3-beta3) DungeonJournal 3.0.4 (folder ForeverDungeonJournal; Systems/MapMarkers.lua, read 2026-12-11; the
        -- author uses it "for encounters"): its map markers, CreateMapMarker - a button on WorldMapFrame:GetCanvas()
        -- (_fdjKey, dungeonIcon, turnInButton), its target ({ mapID, x, y, label, detail, markerType ("dungeon": an
        -- entrance), ... }) shown on the game map's map only, placed by PositionMarker (SetPinPosition) and put back on
        -- the canvas each 0.05 s while the map shows - each time placed again here (its SetPoint's post-hook). Its
        -- markers take the mouse themselves: its clicks (its dungeon map, a target macro) and its tooltip stay its own.
        -- Its dungeon-map overlay inside an instance lies over the whole map (WorldMapOverlay.lua) - over this view too.
        id = "dungeonjournal", addon = "ForeverDungeonJournal", name = "Dungeon Journal",
        jobs = { "dungeons" },
        Is = function(f) return type(f._fdjKey) == "string" and f.dungeonIcon ~= nil and f.turnInButton ~= nil end,
        Job = function(f)
            local t = f.target
            if type(t) == "table" and t.markerType == "dungeon" then return "dungeons" end
        end,
        Tip = function(f)
            local t = f.target
            if type(t) ~= "table" then return nil end
            return type(t.label) == "string" and t.label or nil, type(t.detail) == "string" and t.detail or nil
        end,
        Link = function() return nil end,
    },
    {
        -- (1.9.3-beta5) Questie: what Endless Map has done for it since 1.6.3, listed (the author: "we did questi
        -- comaptability. that should be in the list"). Where one of its icons lies on one of our quest markers, ours gives
        -- way (1.9.0-beta13, the author's choice; not a quest of your log - 1.9.1-beta3); the party bubbles start under
        -- its "!" and My Journey buttons (1.8.1-beta2, 1.9.2-beta5). Both rules are for every add-on of their kind -
        -- HereBeDragons' icons (IconHost.lua), Krowi's map buttons (PartyBubbles.lua) -; the rows switch them.
        id = "questie", addon = "Questie", name = "Questie",
        jobs = { "questmarks", "bubbles" },
        settings = {
            questmarks = function() return true end,
            bubbles = function() return true end,
        },
    },
}

---------------------------------------------------------------------------
-- The settings: ns.db.compat["<entry>:<job>"] = false when unticked (nothing saved for the default)
---------------------------------------------------------------------------
local function Loaded(e)
    local A = C_AddOns
    local f = (A and A.IsAddOnLoaded) or IsAddOnLoaded
    if not f then return false end
    local ok, a, b = pcall(f, e.addon)
    return ok and (a == true or b == true)
end
-- (a job's default: ticked, or unticked for one in the entry's off; only a choice away from it is saved)
local function Ticked(e, job)
    local t = ns.db and ns.db.compat
    local v
    if type(t) == "table" then v = t[e.id .. ":" .. job] end
    if v == nil then return not (e.off and e.off[job]) end
    return v == true
end
local function SetTicked(e, job, on)
    if not ns.db then return end
    if type(ns.db.compat) ~= "table" then ns.db.compat = {} end
    local default = not (e.off and e.off[job])
    if on == default then ns.db.compat[e.id .. ":" .. job] = nil else ns.db.compat[e.id .. ":" .. job] = on end
    if next(ns.db.compat) == nil then ns.db.compat = nil end
    if ns.Core and ns.Core.Redraw then ns.Core.Redraw() end
    if ns.NoWrites and ns.NoWrites.CrumbUpdate then ns.NoWrites.CrumbUpdate() end
    if ns.MapWindow and ns.MapWindow.Apply then ns.MapWindow:Apply() end
    if ns.Bubbles and ns.Bubbles.Place then ns.Bubbles.Place() end
end

-- (1.9.3-beta3; NoWrites.lua, MapWindow.lua, MapCoords.lua) a job of ours that is no icon: another add-on loaded does it
-- now, its row ticked
function CP.Defers(job)
    for _, e in ipairs(ENTRIES) do
        local f = e.settings and e.settings[job]
        if f and Ticked(e, job) and Loaded(e) and f() then return true end
    end
    return false
end
-- ((1.9.3-beta8) Leatrix Maps' title bar (SimpleMapFrame: Leatrix_Maps.lua "Create title bar", read 2026-12-11) - found by
-- its shape, it keeps it to itself: a child of WorldMapFrame, HIGH, 22 high, a frame in it holding its quest count (on its
-- LEFT) and the map's title (at its CENTER); its zone menus' holder anchored to the right of the count
local leaBar
local function LeatrixBar()
    if leaBar and leaBar.bar:GetParent() == WorldMapFrame then return leaBar end
    leaBar = nil
    for _, b in ipairs({ WorldMapFrame:GetChildren() }) do
        if b:GetObjectType() == "Frame" and b:GetFrameStrata() == "HIGH" and floor((b:GetHeight() or 0) + 0.5) == 22 then
            for _, t in ipairs({ b:GetChildren() }) do
                local count, title
                for _, r in ipairs({ t:GetRegions() }) do
                    if r:GetObjectType() == "FontString" then
                        local p = r:GetPoint(1)
                        if p == "LEFT" then count = r elseif p == "CENTER" then title = r end
                    end
                end
                if count and title then
                    local menus
                    for _, m in ipairs({ b:GetChildren() }) do
                        local _, rel = m:GetPoint(1)
                        if rel == count then menus = m end
                    end
                    leaBar = { bar = b, count = count, title = title, menus = menus }
                    return leaBar
                end
            end
        end
    end
end
-- (NoWrites.lua CrumbUpdate) the bar our breadcrumb goes in: Leatrix's, its frame shown and its row unticked (ours, by
-- default) - nil: none (the game's nav bar's place)
function CP.FrameBar()
    for _, e in ipairs(ENTRIES) do
        local f = e.settings and e.settings.frame
        if e.id == "leatrix" and f and Loaded(e) and not Ticked(e, "frame") and f() then return LeatrixBar() end
    end
end
-- ((1.9.3-beta8) ours in Leatrix's bar: its title (the game's map's name) and its zone menus (the game's map's zone) hidden
-- while ours shows there - its own Show of the menus answered at once; given back as it had them
local barOurs, barHooked = false, false
function CP.BarOurs(on, B)
    B = B or leaBar
    if not B or on == barOurs then return end
    barOurs = on
    if on then
        B.title:Hide()
        if B.menus then
            if not barHooked then
                barHooked = true
                hooksecurefunc(B.menus, "Show", function(m) if barOurs then m:Hide() end end)
            end
            B.menusWere = B.menus:IsShown()
            B.menus:Hide()
        end
    else
        B.title:Show()
        if B.menus and B.menusWere then B.menus:Show() end
    end
end
-- ((1.9.3-beta5) Labels.lua, PartyBubbles.lua) a rule of ours made for another add-on, switched off: its row unticked
function CP.Off(job)
    for _, e in ipairs(ENTRIES) do
        if e.settings and e.settings[job] and not Ticked(e, job) and Loaded(e) then return true end
    end
    return false
end

---------------------------------------------------------------------------
-- Carrying: the icons, our frames for them, their places
---------------------------------------------------------------------------
local carried = setmetatable({}, { __mode = "k" }) -- a frame of another add-on's on the game's canvas -> its entry (GENERIC)
local rec = setmetatable({}, { __mode = "k" })     -- such a frame, or one in it -> its own anchors: [point] = { relTo (false: its parent), relPoint, x, y }
local partsOf = setmetatable({}, { __mode = "k" }) -- a carried frame -> what in it is watched (its textures and frames, to DEPTH)
local watched = setmetatable({}, { __mode = "k" }) -- (1.9.3-beta8) such a thing -> its carried frame
local theirScale = setmetatable({}, { __mode = "k" }) -- (1.9.3-beta8) a frame -> its own scale (what it set; ours never)
local scaled = setmetatable({}, { __mode = "k" })  -- (1.9.3-beta8) one in a carried frame we scale and place now -> "inner" / "control"
local tkind = setmetatable({}, { __mode = "k" })   -- a carried frame -> what it was at its last settling (KindOf)
local counts = setmetatable({}, { __mode = "k" })  -- a frame looked through -> its regions + children at the last look
local spot = setmetatable({}, { __mode = "k" })    -- an icon -> { x, y, half } in the container's units, placed
local placing = false
local holder         -- ours on the icon layer: the game's canvas stand-in for icons (CANVAS scale: their own size)
local board          -- (1.9.3-beta6) ours on the icon layer, under the holder: the game's canvas laid over its map in the view
local driver         -- ours: runs while the map is open
local canvasCount = -1
local lastScan = 0
local state = { on = false, map = nil, entry = nil, shows = {}, yieldMap = nil }
local proxy = setmetatable({}, { __mode = "k" }) -- our entrance item -> the carried icon standing for it
local proxyDirty = true
local Pass -- (below)

-- (1.9.3-beta6) every other add-on's frame, entry or none (the author: "is there a way if the user has an addon that makes
-- changes to the map, or adds icons we can catch it and pass them through? so we dont have to do per addon patches?")
local GENERIC = { id = "other", Job = function() return nil end }
local DEPTH = 3 -- (how deep in a carried frame its textures and frames are watched)
-- ((1.9.3-beta8) a frame with more textures or frames than this is looked through no further - what it holds rides with it
-- (a heat map's thousands of squares; and { f:GetRegions() } of so many would overflow Lua's C stack)
local CAP = 400
local SMALL = 64 -- ((1.9.3-beta8) canvas units: a frame in a carried one this small or less is a mark of its own size
local CONTROL = { CheckButton = true, Slider = true, EditBox = true } -- ((1.9.3-beta8) the window's controls, not map marks

local function Viewing()
    return ns.LeaveMap ~= nil and ns.LeaveMap() and ns.Core ~= nil and ns.Core.State() ~= "off"
        and WorldMapFrame:IsShown()
end

local function Canvas() return WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas() end

-- the game's own on its canvas: a pin (MapCanvasMixin:AcquirePin - GuestMaps.lua and IconHost.lua take other add-ons'
-- pins), a detail layer (its tiles, MapCanvasDetailLayerMixin). By their mixins' methods, never their fields: a pin
-- released to its pool loses its owningMap and pinTemplate (Blizzard_MapCanvas.lua OnPinReleased) - one free at a look
-- was taken for another add-on's and carried, and again a game pin on its next acquiring (the hbd suite's HBD pin)
local function Games(f)
    return f.SetOwningMap ~= nil or f.SetMapAndLayer ~= nil
end

-- (a frame's anchor point -> its share of the width from the left, of the height from the top)
local RX = { TOPLEFT = 0, TOP = 0.5, TOPRIGHT = 1, LEFT = 0, CENTER = 0.5, RIGHT = 1, BOTTOMLEFT = 0, BOTTOM = 0.5, BOTTOMRIGHT = 1 }
local RY = { TOPLEFT = 0, TOP = 0, TOPRIGHT = 0, LEFT = 0.5, CENTER = 0.5, RIGHT = 0.5, BOTTOMLEFT = 1, BOTTOM = 1, BOTTOMRIGHT = 1 }

-- its own anchors (a frame's, a texture's): all of them when first seen and at its own SetAllPoints; at its own SetPoint
-- the one point it set ((1.9.3-beta8) read back by its name: the hook's arguments come in five shapes, and the others may
-- be ours). Ours - the holder, the board: the frame's parent now - stand for the canvas, its parent when it set them
local function Keep(o, p, rel, rp, x, y)
    local r = rec[o]
    if not r then r = {} rec[o] = r end
    if rel == holder or rel == board then rel = Canvas() end
    local a = r[p]
    if a then a[1], a[2], a[3], a[4] = rel or false, rp or p, x or 0, y or 0
    else r[p] = { rel or false, rp or p, x or 0, y or 0 } end
end
local function ReadAll(o)
    if rec[o] then wipe(rec[o]) end
    for i = 1, (o.GetNumPoints and o:GetNumPoints() or 0) do
        local p, rel, rp, x, y = o:GetPoint(i)
        if p then Keep(o, p, rel, rp, x, y) end
    end
end
local function ReadPoint(o, want)
    if type(want) ~= "string" then ReadAll(o) return end
    for i = 1, (o.GetNumPoints and o:GetNumPoints() or 0) do
        local p, rel, rp, x, y = o:GetPoint(i)
        if p == want then Keep(o, p, rel, rp, x, y) return end
    end
end
-- an anchor's frame (false: its parent when it set it - a carried frame's, the canvas)
local function Rel(o, a)
    local rel = a[1]
    if rel == false then rel = carried[o] and Canvas() or o:GetParent() end
    return rel
end
local function OnCanvas(o)
    local c = Canvas()
    local n, all = 0, 0
    for _, a in pairs(rec[o] or {}) do
        all = all + 1
        if Rel(o, a) == c then n = n + 1 end
    end
    return n, all
end

-- its anchors set again, the canvas in them standing for `to` (the board in the view, the canvas given back)
local function Anchor(o, to)
    local r = rec[o]
    if not (r and next(r)) then return end
    local c = Canvas()
    placing = true
    o:ClearAllPoints()
    for p, a in pairs(r) do
        local rel = Rel(o, a)
        if rel == c then rel = to end
        o:SetPoint(p, rel, a[2], a[3], a[4])
    end
    placing = false
end

-- its size on the canvas at least `frac` of the canvas's, both ways
local function Big(o, frac)
    local c = Canvas()
    local w, h = o:GetSize()
    local s = o.GetScale and o:GetScale() or 1
    return (w or 0) * s >= c:GetWidth() * frac and (h or 0) * s >= c:GetHeight() * frac
end
-- ((1.9.3-beta8) a stand-in for the canvas: the canvas, or a frame laid over all of it (on two of its points, or of its
-- size on one) - Silver Dragon's overlay, Shortest Path's host, Deathlog's heat map frame
local function Filler(F, d)
    local c = Canvas()
    if F == c then return true end
    local r = F and rec[F]
    if not (r and next(r)) or d > DEPTH then return false end
    local n = 0
    for _, a in pairs(r) do
        if not Filler(Rel(F, a), d + 1) then return false end
        n = n + 1
    end
    return n >= 2 or Big(F, 0.9)
end
-- ((1.9.3-beta8) one anchored to `f` far out of f's own rect (by more than its size, 64 at least): f only the origin of a
-- drawing in the canvas's units (Questie's patrol paths: a 1 x 1 frame at the canvas's corner, its textures at the path)
local function Outside(o, f, w, h)
    local m = max(SMALL, w, h)
    for i = 1, (o.GetNumPoints and o:GetNumPoints() or 0) do
        local _, rel, rp, x, y = o:GetPoint(i)
        if rel == f then
            local px, py = (RX[rp] or 0.5) * w + (x or 0), -(RY[rp] or 0.5) * h + (y or 0)
            if px < -m or px > w + m or py > m or py < -h - m then return true end
        end
    end
    return false
end
-- ((1.9.3-beta8) a frame that draws in the canvas's units, not a mark of its own size: a line in it (RXP Guides' route
-- segments), what is in it drawn far out of its rect, or more in it than CAP
local function Geometry(f)
    local nr, nc = f:GetNumRegions() or 0, f:GetNumChildren() or 0
    if nr > CAP or nc > CAP then return true end
    local w, h = f:GetSize()
    w, h = w or 0, h or 0
    if nr > 0 then
        for _, o in ipairs({ f:GetRegions() }) do
            if o:GetObjectType() == "Line" or Outside(o, f, w, h) then return true end
        end
    end
    if nc > 0 then
        for _, o in ipairs({ f:GetChildren() }) do if Outside(o, f, w, h) then return true end end
    end
    return false
end
local function CanvasParts(f)
    for _, o in ipairs(partsOf[f] or {}) do if OnCanvas(o) > 0 then return true end end
    return false
end

-- what the frame is: anchored at one point of the canvas, not the canvas's size, drawing nothing far out of itself - an
-- ICON (at that point of the map, its own size; Leatrix's, Dungeon Journal's, Books on map's pins); else anchored to the
-- canvas, or not anchored with parts anchored to it - an OVERLAY (laid over the map, zooming with it: routes, outlines, a
-- heat map, (1.9.3-beta8) Questie's patrol paths, RXP Guides' lines); (1.9.3-beta8) a check box, a slider, an edit box on
-- one point - a CONTROL (the window's: where it was on the map's window, its own size); else nothing of ours (anchored to
-- another frame: that one carries it). Never: one taking the mouse over half the canvas or more, or on two points of it
-- (a click catcher: over this view it would take every click)
local function KindOf(f)
    local n, all = OnCanvas(f)
    if f:IsMouseEnabled() and (n > 1 or Big(f, 0.5)) then return nil end
    if n == 1 and all == 1 and CONTROL[f:GetObjectType()] then return "control" end
    if n == 1 and all == 1 and not Big(f, 0.9) and not Geometry(f) then return "icon" end
    if n >= 1 then return "overlay" end
    if all == 0 and CanvasParts(f) then return "overlay" end
    return nil
end

-- ((1.9.3-beta8) what one in a carried frame is: on one point of a stand-in for the canvas (Filler), a frame - a control
-- of the window's (above), or an INNER icon: a mark of its own size (not the canvas's size nor drawing far out of itself;
-- taking the mouse, scaled against the canvas's scale - Silver Dragon's, Shortest Path's pins at 1 / the canvas scale - or
-- SMALL); else anchored to the canvas itself - a PART, set to the board (a trail's dots, a heat map's squares); else nil:
-- it rides with what it is anchored to. (Up to beta 7 every one in an overlay zoomed with it: the pins grew 8 times at 8x)
local function SubKind(o)
    local r = rec[o]
    if not (r and next(r)) then return nil end
    local c = Canvas()
    local n, rel1, toCanvas = 0, nil, false
    for _, a in pairs(r) do
        n = n + 1
        rel1 = Rel(o, a)
        if rel1 == c then toCanvas = true end
    end
    if n == 1 and o.GetNumChildren and Filler(rel1, 0) then
        if CONTROL[o:GetObjectType()] then return "control" end
        if not Big(o, 0.9) and not Geometry(o) then
            local st = theirScale[o] or 1
            local w, h = o:GetSize()
            if o:IsMouseEnabled() or abs(st - 1) > 0.02 or max(w or 0, h or 0) * st <= SMALL then return "inner" end
        end
    end
    if toCanvas then return "part" end
    return nil
end

-- (1.9.3-beta8) an inner icon, a control: its own size as on the game's map (the holder's scale: the canvas's), at its own
-- anchor - on its stand-in for an inner icon (the board for the canvas: its point of the map), on our layer (the map's
-- window) for a control at its own offsets
local function PlaceSub(o, kind)
    local r = rec[o]
    local p, a = next(r or {})
    if not p then return end
    local c = Canvas()
    local rel = Rel(o, a)
    if kind == "control" then rel = ns.Core.IconLayer() elseif rel == c then rel = board end
    local par = o:GetParent()
    local pe, he = par and par:GetEffectiveScale() or 0, holder:GetEffectiveScale()
    if not (pe > 0 and he > 0) then return end
    local st = theirScale[o] or 1
    local s = he * st / pe
    local k = kind == "control" and 1 or st / s
    placing = true
    if o:GetScale() ~= s then o:SetScale(s) end
    o:ClearAllPoints()
    o:SetPoint(p, rel, a[2], a[3] * k, a[4] * k)
    placing = false
    scaled[o] = kind
end
local function Unscale(o)
    if scaled[o] then
        scaled[o] = nil
        placing = true
        o:SetScale(theirScale[o] or 1)
        placing = false
    end
end

-- one in a carried frame where it belongs now (its carried frame ours: on the holder, the board)
local function PlaceOne(o)
    local kind = SubKind(o)
    if kind == "inner" or kind == "control" then
        PlaceSub(o, kind)
    else
        if scaled[o] then Unscale(o) Anchor(o, Canvas()) end
        if kind == "part" then Anchor(o, board) end
    end
end

-- an icon's place (0 - 1) on the game map's map, from its own anchor on the canvas
local function At(f)
    local r = rec[f]
    local c = Canvas()
    if not (r and c) then return nil end
    local p, a = next(r)
    if not (p and Rel(f, a) == c) then return nil end
    local cw, ch, s = c:GetWidth(), c:GetHeight(), f:GetScale()
    if not (cw and ch and cw > 0 and ch > 0 and s and s > 0) then return nil end
    return (RX[a[2]] or 0) + a[3] * s / cw, (RY[a[2]] or 0) - a[4] * s / ch, p
end

-- back on the game's canvas at its own anchors (the view off), what is in it too, at its own scale
local function GiveBack(f)
    local c = Canvas()
    if not c then return end
    placing = true
    if f:GetParent() ~= c then f:SetParent(c) end
    if tkind[f] == "control" then f:SetScale(theirScale[f] or 1) end
    placing = false
    Anchor(f, c)
    for _, o in ipairs(partsOf[f] or {}) do
        if scaled[o] then
            Unscale(o)
            Anchor(o, c)
        elseif OnCanvas(o) > 0 then
            Anchor(o, c)
        end
    end
    spot[f], tkind[f] = nil, nil
end

local function Setup()
    if holder then return true end
    local L = ns.Core and ns.Core.IconLayer and ns.Core.IconLayer()
    if not L then return false end
    board = CreateFrame("Frame", nil, L)
    board:SetSize(1, 1)
    board:SetPoint("TOPLEFT", L, "TOPLEFT")
    board:EnableMouse(false)
    holder = CreateFrame("Frame", nil, L)
    holder:SetSize(1, 1)
    holder:SetPoint("TOPLEFT", L, "TOPLEFT")
    holder:EnableMouse(false)
    ns.Core.OnViewChanged(function() if state.on then Pass() end end)
    return true
end

-- the stand-ins: the holder one of its units one of the game's canvas (the container's scale over the layer's, x the canvas
-- scale - an icon keeps the size it has on the game's map); the board the canvas's size laid over the map in the view
local cscale = 1
local function Scale()
    local L = ns.Core.IconLayer()
    local cs = WorldMapFrame.GetCanvasScale and WorldMapFrame:GetCanvasScale() or 1
    if not (cs and cs > 0) then cs = 1 end
    local r = WorldMapFrame.ScrollContainer:GetEffectiveScale() / L:GetEffectiveScale()
    local s = r * cs
    if holder:GetScale() ~= s then holder:SetScale(s) end
    cscale = cs
    local M = state.map and ns.maps[state.map]
    local c = Canvas()
    local cw, ch = c and c:GetWidth(), c and c:GetHeight()
    if M and cw and cw > 0 and ch and ch > 0 then
        local lx0, ly0 = ns.Core.WorldToLayer(M.x0, M.y0)
        local lx1 = ns.Core.WorldToLayer(M.x1, M.y1)
        local k = (lx1 - lx0) * r / cw -- (the container's units over the layer's: r)
        if k > 0 then
            if board:GetScale() ~= k then board:SetScale(k) end
            board:SetSize(cw, ch)
            board:ClearAllPoints()
            board:SetPoint("TOPLEFT", L, "TOPLEFT", lx0 * r / k, -ly0 * r / k)
        end
    end
end

-- an icon at its map point on the holder (again at each move of the view)
local function PlaceIcon(f)
    local M = state.map and ns.maps[state.map]
    local u, v, p = At(f)
    if not (M and u) then return end
    local lx, ly = ns.Core.WorldToLayer(M.x0 + u * (M.x1 - M.x0), M.y0 + v * (M.y1 - M.y0))
    local s = f:GetScale()
    if not (s and s > 0) then s = 1 end
    placing = true
    if f:GetParent() ~= holder then f:SetParent(holder) end
    f:ClearAllPoints()
    f:SetPoint(p, holder, "TOPLEFT", lx / cscale / s, -ly / cscale / s)
    placing = false
    local w, h = f:GetSize()
    local sp = spot[f] or {}
    -- (the middle, for the mouse: the anchor point's offset from it in the frame's size)
    local ox, oy = (0.5 - (RX[p] or 0.5)) * (w or 0) * s * cscale, (0.5 - (RY[p] or 0.5)) * (h or 0) * s * cscale
    sp.x, sp.y, sp.half = lx + ox, ly + oy, max(w or 0, h or 0) * s * cscale / 2
    spot[f] = sp
end

-- a frame where it belongs now: an icon on the holder, an overlay on the board (once: the board moves with the view),
-- (1.9.3-beta8) a control on the holder at its place on the window; what is in it each where it belongs (PlaceOne - an
-- icon's parts too: up to beta 7 they stayed on the hidden canvas); anything else back on the game's canvas
local function Settle(f)
    if not (carried[f] and holder and state.map and ns.maps[state.map]) then return end
    local par = f:GetParent()
    if par ~= holder and par ~= board and par ~= Canvas() then return end -- (the add-on put it elsewhere: its own)
    local kind = KindOf(f)
    if tkind[f] == "control" and kind ~= "control" then
        placing = true
        f:SetScale(theirScale[f] or 1)
        placing = false
    end
    tkind[f] = kind
    if kind == "icon" then
        PlaceIcon(f)
    elseif kind == "control" then
        spot[f] = nil
        placing = true
        if par ~= holder then f:SetParent(holder) end
        placing = false
        PlaceSub(f, "control")
        scaled[f] = nil -- (a carried frame: placed again here, not in Pass's inner pass)
    elseif kind == "overlay" then
        spot[f] = nil
        placing = true
        if par ~= board then f:SetParent(board) end
        placing = false
        Anchor(f, board)
    elseif par ~= Canvas() then
        GiveBack(f)
        return
    else
        return
    end
    for _, o in ipairs(partsOf[f] or {}) do PlaceOne(o) end
end

-- ((1.9.3-beta8) the game's map switched since the last pass (a zone crossed, an add-on's SetMapID): all placed for the new
-- map before anything moved by its add-on - up to beta 7 a tenth of a second on the old map's rect
local function Current()
    if WorldMapFrame:GetMapID() ~= state.map then Pass() return false end
    return true
end

-- the add-on placed its frame, moved it back to the canvas or scaled it: its anchors read, ours at once
local function TopChanged(f)
    if not state.on then return end
    proxyDirty = true
    if Current() then Settle(f) end
end
local function OnTopPoint(f, p)
    if placing or not carried[f] then return end
    ReadPoint(f, p)
    TopChanged(f)
end
local function OnTopAll(f)
    if placing or not carried[f] then return end
    ReadAll(f)
    TopChanged(f)
end
local function OnTopScale(f, s)
    if placing or not carried[f] then return end
    theirScale[f] = s
    TopChanged(f)
end
local function OnTheirClear(f)
    if placing or not carried[f] then return end
    if rec[f] then wipe(rec[f]) end
end
local function OnTheirParent(f, p)
    if placing or not carried[f] then return end
    if state.on and p == Canvas() then Settle(f) end
end

-- (1.9.3-beta8) one in a carried frame placed, scaled by its add-on: where it belongs at once (its carried frame ours)
local function SubChanged(o)
    local top = watched[o]
    if not (state.on and top and carried[top]) then return end
    if not Current() then return end
    local tp = top:GetParent()
    if tp == holder or tp == board then PlaceOne(o) end
end
local function OnSubPoint(o, p)
    if placing or not watched[o] then return end
    ReadPoint(o, p)
    SubChanged(o)
end
local function OnSubAll(o)
    if placing or not watched[o] then return end
    ReadAll(o)
    SubChanged(o)
end
local function OnSubClear(o)
    if placing or not watched[o] then return end
    if rec[o] then wipe(rec[o]) end
end
local function OnSubScale(o, s)
    if placing or not watched[o] then return end
    theirScale[o] = s
    SubChanged(o)
end

-- ((1.9.3-beta8) everything in a carried frame is watched, anchored or not: its anchors read now and at each of its own
-- placings (a texture made at load and anchored to the canvas only later: Deathlog's skull). Lines not: they ride with
-- their frame (their ClearAllPoints is protected on retail)
local function Watch(o, top)
    watched[o] = top
    local t = partsOf[top]
    if not t then t = {} partsOf[top] = t end
    t[#t + 1] = o
    ReadAll(o)
    if o.GetNumChildren and o.GetScale then theirScale[o] = o:GetScale() or 1 end
    hooksecurefunc(o, "SetPoint", OnSubPoint)
    hooksecurefunc(o, "SetAllPoints", OnSubAll)
    hooksecurefunc(o, "ClearAllPoints", OnSubClear)
    if o.GetNumChildren and o.SetScale then hooksecurefunc(o, "SetScale", OnSubScale) end
end
-- what is in a frame, to `depth` more levels: new ones watched; true: one was. (1.9.3-beta8) Each level by its own count -
-- up to beta 7 nothing below a frame whose own count stayed (Shortest Path's pins two levels down went unseen)
local function Look(f, top, depth)
    local nr = f:GetNumRegions() or 0
    local nc = f.GetNumChildren and f:GetNumChildren() or 0
    local new = false
    if counts[f] ~= nr + nc then
        counts[f] = nr + nc
        if nr > 0 and nr <= CAP then
            for _, o in ipairs({ f:GetRegions() }) do
                if not watched[o] and o:GetObjectType() ~= "Line" then Watch(o, top) new = true end
            end
        end
        if nc > 0 and nc <= CAP then
            for _, o in ipairs({ f:GetChildren() }) do
                if not watched[o] and not carried[o] then Watch(o, top) new = true end
            end
        end
    end
    if depth > 0 and nc > 0 and nc <= CAP then
        for _, o in ipairs({ f:GetChildren() }) do
            if watched[o] == top and Look(o, top, depth - 1) then new = true end
        end
    end
    return new
end

local function Take(f, e)
    carried[f] = e
    theirScale[f] = f:GetScale() or 1
    hooksecurefunc(f, "SetPoint", OnTopPoint)
    hooksecurefunc(f, "SetAllPoints", OnTopAll)
    hooksecurefunc(f, "SetScale", OnTopScale)
    hooksecurefunc(f, "ClearAllPoints", OnTheirClear)
    hooksecurefunc(f, "SetParent", OnTheirParent)
    ReadAll(f)
    Look(f, f, DEPTH)
    proxyDirty = true
    if state.on then Settle(f) end
end

-- new frames on the game's canvas (made since the last look): every other add-on's carried - an entry's with its own
-- knowledge (its jobs, its tooltip, where a click leads), any other as it is
local function Scan()
    local c = Canvas()
    if not c then return end
    local n = c:GetNumChildren()
    if n == canvasCount then return end
    local live = {}
    for _, e in ipairs(ENTRIES) do if e.Is and Loaded(e) then live[#live + 1] = e end end
    for _, f in ipairs({ c:GetChildren() }) do
        -- (a protected frame never: moving it in a fight is blocked, and what it is anchored to turns protected)
        if not carried[f] and not watched[f] and not Games(f) and not (f.IsProtected and f:IsProtected()) then
            local by = GENERIC
            for _, e in ipairs(live) do
                if e.Is(f) then by = e break end
            end
            Take(f, by)
        end
    end
    canvasCount = c:GetNumChildren()
end

-- new things in the carried frames (a route's new dots, pins made deeper down): each where it belongs
local function LookAll()
    for f in pairs(carried) do
        if Look(f, f, DEPTH) and state.on then Settle(f) end
    end
end

-- which jobs each entry shows now (an icon of it shown), the map they are for, whether that map is in view
local function Survey()
    wipe(state.shows)
    state.entry = nil
    for f, e in pairs(carried) do
        if f:IsShown() and f:GetParent() == holder then
            local job = e.Job(f)
            if job then state.shows[e.id .. ":" .. job] = true end
            if e ~= GENERIC then state.entry = state.entry or e end
        end
    end
    local M = state.map and ns.maps[state.map]
    local inView = M ~= nil and ns.Core.ZoomOf(M) >= 1 - ZOOM_EPS
    holder:SetShown(inView)
    board:SetShown(inView)
    state.yieldMap = inView and state.map or nil
end

-- our entrance doors the carried dungeon icons stand for (the nearest door of that map within PROXY of its width)
local function Proxies()
    wipe(proxy)
    local M = state.yieldMap and ns.maps[state.yieldMap]
    if not (M and ns.Labels and ns.Labels.Items) then return end
    local W = M.x1 - M.x0
    for f, e in pairs(carried) do
        -- (one taking the mouse itself - Dungeon Journal's - keeps its own hover and click)
        if f:IsShown() and e.Job(f) == "dungeons" and not f:IsMouseEnabled() then
            local u, v = At(f)
            if u then
                local x, y = M.x0 + u * W, M.y0 + v * (M.y1 - M.y0)
                local best, bd
                for _, it in ipairs(ns.Labels:Items()) do
                    if it.owner == M and JobOf(it) == "dungeons" then
                        local d = max(abs(it.x - x), abs(it.y - y))
                        if d <= PROXY * W and (not best or d < bd) then best, bd = it, d end
                    end
                end
                if best and not proxy[best] then proxy[best] = f end
            end
        end
    end
end

-- at each change of the view (and of the game's map, the view turned on or off): the icons placed again ((1.9.3-beta8) the
-- inner icons too: their scale against the board's), the overlays once (the board moves with the view); the doors stood
-- for only when the icons or the map in view changed (up to beta 7 at every frame of a move)
function Pass()
    if not Setup() then return end
    local on = Viewing()
    local turned = on ~= state.on
    if turned then
        state.on = on
        if not on then
            for f in pairs(carried) do
                local par = f:GetParent()
                if par == holder or par == board then GiveBack(f) end
            end
            holder:Hide()
            board:Hide()
            state.yieldMap = nil
            wipe(proxy)
            proxyDirty = true
            return
        end
    end
    if not on then return end
    local was = state.map
    state.map = WorldMapFrame:GetMapID()
    Scale()
    local whole = turned or was ~= state.map
    if whole then proxyDirty = true end
    for f in pairs(carried) do
        if whole then
            Settle(f)
        elseif tkind[f] == "icon" and f:GetParent() == holder then
            PlaceIcon(f)
        end
    end
    for o, kind in pairs(scaled) do
        local top = watched[o]
        local tp = top and top:GetParent()
        if tp == holder or tp == board then PlaceSub(o, kind) end
    end
    local ym = state.yieldMap
    Survey()
    if proxyDirty or ym ~= state.yieldMap then
        proxyDirty = false
        Proxies()
    end
end

local function OnUpdate(_, elapsed)
    lastScan = lastScan + (elapsed or 0)
    if lastScan < SCAN then return end
    lastScan = 0
    if not Viewing() then
        if state.on then Pass() end
        return
    end
    if CP.Readouts then CP.Readouts() end -- ((1.9.3-beta10) THEIR READOUTS, below)
    local before = canvasCount
    Scan()
    LookAll()
    if canvasCount ~= before or not state.on or state.map ~= WorldMapFrame:GetMapID() then Pass() else Survey() end
end

---------------------------------------------------------------------------
-- What Labels.lua, Dungeon.lua and Core.lua ask
---------------------------------------------------------------------------
-- (Labels.lua Draw) our item gives way: its job ticked for an entry whose icons of that job show on the map it is on
function CP.Yields(it)
    local m = state.yieldMap
    if not m or it.owner == nil or it.owner.id ~= m then return false end
    local job = JobOf(it)
    if not job then return false end
    for _, e in ipairs(ENTRIES) do
        if state.shows[e.id .. ":" .. job] and Ticked(e, job) then return true end
    end
    return false
end

-- (Labels.lua HitTest) where our given-way door is clicked: the carried icon standing for it (container units)
function CP.ProxySpot(it)
    local f = state.yieldMap and proxy[it]
    local sp = f and f:IsShown() and spot[f]
    if sp then return sp.x, sp.y end
end

-- the carried icon under the cursor (shown, in the view), nil if none
local function Under()
    if not (state.yieldMap and holder and holder:IsVisible() and ns.Core.MouseOnView()) then return nil end
    local cx, cy = ns.Core.CursorPos()
    local best, bd
    for f, sp in pairs(spot) do
        -- (an entry's only: one of any other add-on's that takes no mouse had no hover on the game's map either)
        if f:IsShown() and carried[f] and carried[f].Tip and not f:IsMouseEnabled() then
            local dx, dy = abs(cx - sp.x), abs(cy - sp.y)
            local r = sp.half * HIT
            if dx <= r and dy <= r and (not best or dx + dy < bd) then best, bd = f, dx + dy end
        end
    end
    return best
end

local function Stands(f)
    for _, g in pairs(proxy) do if g == f then return true end end
    return false
end

-- (Core.lua OurClick, after Dungeon.lua's) a carried icon that leads to a map: a flight there
function CP:OnCanvasClick(button)
    if button ~= "LeftButton" then return false end
    local f = Under()
    if not f or Stands(f) then return false end
    local id = carried[f].Link and carried[f].Link(f)
    local M = id and ns.maps[id]
    if not M then return false end
    local _, v = ns.Core.Cam()
    if not v then return false end
    if ns.Dungeon and ns.Dungeon.IsActive and ns.Dungeon:IsActive() then ns.Dungeon:Exit("instant") end
    return ns.Core.FlyToView(M.cx, M.cy, math.min(ns.WidthForZoom(v, M, 1), 1)) ~= false
end

---------------------------------------------------------------------------
-- THEIR CLICKS (1.9.3-beta9)
---------------------------------------------------------------------------
-- Another add-on's click on the map: a canvas click handler (WorldMapFrame:AddCanvasClickHandler - TomTom's waypoint and
-- HandyNotes' note on an Alt + right click, Shortest Path's journey on its key), which the game's map runs on a click of its
-- canvas (MapCanvasScrollControllerMixin:OnMouseUp - ProcessCanvasClickHandlers, highest priority first, the first to
-- answer true takes it) before its own navigation. In the view the game's canvas is never clicked (Core.lua's catcher has
-- the mouse), so up to beta 8 those clicks did nothing but ours - the adversarial review of beta 7. The registry keeps its
-- handlers to itself (MapCanvasSecureUtil.CreateHandlerRegistry: a local list), so each is noted as it is added (a hook of
-- AddCanvasClickHandler at this file's load: before any add-on after ours registers one) with the add-on that added it
-- (its folder, from the call stack); the game's own are left out - the game's map pin's is ours already (NoWrites.lua
-- PlaceClick, at its place in the order: priority 90), its group members' is for battlegrounds. On a click of the view
-- that nothing of ours took (Core.lua OurClick, before the game's navigation) each is run in the game's order with a
-- stand-in of the map shown under the cursor: its ID, the cursor's point on it, a canvas frame over it in the view (Shortest
-- Path's test of a cursor off the canvas reads its rect); any other method of the game's map is the game's map's. An add-on
-- that reads the game's map itself, not the one it is handed, has its own here (OWN_CLICK: TomTom up to 4.4); one with a
-- click frame of its own over the game's canvas too (OVER_CANVAS: TomTom 4.5's). One registered before this file loads is
-- not known (no add-on that does so is known).
local theirClicks = {} -- { handler, priority, owner } in the game's order: the highest priority first
local PIN_PRIORITY = 90 -- (WaypointLocationDataProviderMixin:OnAdded: its canvas handler's priority)
local function OwnerOfCall()
    local stack = debugstack and debugstack(1, 30, 0) or ""
    for name in stack:gmatch("[Aa][Dd][Dd][Oo][Nn][Ss][\\/]([^\\/:\"%]]+)[\\/]") do
        if name:find("^Blizzard_") then return nil end
        if not (name:find("^AzerothUnrolled") or name:find("^EndlessMap")) then return name end
    end
    return nil -- (FrameXML: the game's)
end
if WorldMapFrame and WorldMapFrame.AddCanvasClickHandler and hooksecurefunc then
    hooksecurefunc(WorldMapFrame, "AddCanvasClickHandler", function(_, handler, priority)
        if type(handler) ~= "function" then return end
        local owner = OwnerOfCall()
        if not owner then return end
        local e = { handler = handler, priority = tonumber(priority) or 0, owner = owner }
        local at = #theirClicks + 1
        for i, o in ipairs(theirClicks) do
            if e.priority > o.priority then at = i break end
        end
        table.insert(theirClicks, at, e)
    end)
    hooksecurefunc(WorldMapFrame, "RemoveCanvasClickHandler", function(_, handler, priority)
        for i, o in ipairs(theirClicks) do
            if o.handler == handler and (priority == nil or o.priority == priority) then
                table.remove(theirClicks, i)
                return
            end
        end
    end)
end

-- The map the view shows at world point (x, y): the zone or city there while the view is on a zone (the breadcrumb's,
-- Core.lua ViewChain), the continent while it is on a continent, else the world
local function ClickMapAt(x, y)
    local depth = #ns.Core.ViewChain()
    if depth >= 2 then
        local c = ns.Core.ContinentAt(x, y)
        local C = c and ns.maps[c]
        if C and ns.RectContains(C, x, y) then
            local z = depth >= 3 and ns.Core.ZoneAt(x, y, c)
            local Z = z and ns.maps[z]
            if Z and ns.RectContains(Z, x, y) then return Z end
            return C
        end
    end
    return ns.maps[ns.WORLD_MAP_ID]
end

-- The stand-in of the map handed to a handler
local stand, standCanvas
local function Stand(M, nx, ny)
    local L = ns.Core.IconLayer()
    if not L then return nil end
    if not stand then
        stand = setmetatable({}, { __index = function(_, k)
            local f = WorldMapFrame[k]
            if type(f) ~= "function" then return f end
            return function(self, ...)
                if self == stand then self = WorldMapFrame end
                return f(self, ...)
            end
        end })
        stand.GetMapID = function() return stand.mapID end
        stand.GetNormalizedCursorPosition = function() return stand.nx, stand.ny end
        stand.GetCanvas = function() return standCanvas end
    end
    if not standCanvas then
        standCanvas = CreateFrame("Frame", nil, L)
        standCanvas:EnableMouse(false)
    end
    local lx0, ly0 = ns.Core.WorldToLayer(M.x0, M.y0)
    local lx1, ly1 = ns.Core.WorldToLayer(M.x1, M.y1)
    standCanvas:ClearAllPoints()
    standCanvas:SetPoint("TOPLEFT", L, "TOPLEFT", lx0, -ly0)
    standCanvas:SetSize(math.max(lx1 - lx0, 1), math.max(ly1 - ly0, 1))
    standCanvas:Show()
    stand.mapID, stand.nx, stand.ny = M.id, nx, ny
    return stand
end

-- An add-on's own handling where its handler reads the game's map, not the one handed (button, the map, the point on it)
local MODS = {
    A = function() return IsAltKeyDown and IsAltKeyDown() end,
    C = function() return IsControlKeyDown and IsControlKeyDown() end,
    S = function() return IsShiftKeyDown and IsShiftKeyDown() end,
}
-- TomTom's waypoint at a point of a map: its own call (TomTom:AddWaypoint), its own title (TomTom.L - 4.5; TomTomLocals before)
-- and source, as its map click makes one
local function TomTomWaypoint(M, nx, ny)
    local T = rawget(_G, "TomTom")
    if type(T) ~= "table" or type(T.AddWaypoint) ~= "function" then return false end
    local L = type(T.L) == "table" and T.L or rawget(_G, "TomTomLocals")
    local title = type(L) == "table" and L["TomTom waypoint"] or "TomTom waypoint"
    T:AddWaypoint(M.id, nx, ny, { title = title, from = "TomTom/wm" })
    return true
end
local OWN_CLICK = {
    -- TomTom up to 4.4 (TomTom.lua WorldMap_OnClick, priority 10): a right click with its create modifiers down (its option
    -- worldmap.create_modifier, "A" by default) makes a waypoint at the cursor - on WorldMapFrame.mapID at
    -- WorldMapFrame:GetNormalizedCursorPosition(), the game's map under the view; here on the map under the cursor in the view
    TomTom = function(button, M, nx, ny)
        if button ~= "RightButton" then return false end
        local T = rawget(_G, "TomTom")
        local db = type(T) == "table" and T.db
        local wm = db and db.profile and db.profile.worldmap
        local mods = wm and wm.create_modifier
        if type(mods) ~= "string" then return false end
        for m in mods:gmatch("[ACS]") do
            if not MODS[m]() then return false end
        end
        return TomTomWaypoint(M, nx, ny)
    end,
}
-- An add-on's own click frame over the game's canvas (in the scroll container, over the canvas: on the game's map it takes
-- its clicks before the canvas - and every canvas handler - sees them; in the view Core.lua's catcher is over it): its
-- click, for the map under the cursor in the view; a click on it with no map under it is spent all the same. Two shown
-- at once: the one over the other on the game's map - the higher frame level; at the same level the later made, TomTom's
-- (made as it enables, after HandyNotes' at its load).
local OVER_CANVAS = {
    {
        -- TomTom 4.5 (modules/map_click.lua): TomTomWorldMapClickHandler, shown while its create modifier is down (its own
        -- test: MODIFIER_STATE_CHANGED), a right click on it - AddWaypointFromMapClick, on WorldMapFrame.mapID at the game's
        -- map's cursor point
        name = "TomTom",
        frame = function() return rawget(_G, "TomTomWorldMapClickHandler") end,
        button = "RightButton",
        click = TomTomWaypoint,
    },
    {
        -- HandyNotes 1.6.32 where the game is mainline or WoW Forever (WOW_PROJECT_CAMELOT - HandyNotes_HandyNotes.lua
        -- WoWMainline; read 2026-12-11): no canvas handler - its module's ClickHandlerFrame, shown while Alt alone is down,
        -- a right click on it - HN.OnCanvasClicked(WorldMapFrame, ...) at the game's map's cursor point; here its own click
        -- function with the stand-in of the map under the cursor (it asks the map handed for its ID)
        name = "HandyNotes",
        frame = function()
            local H = rawget(_G, "HandyNotes")
            local HN = type(H) == "table" and type(H.GetModule) == "function" and H:GetModule("HandyNotes", true)
            return type(HN) == "table" and HN.ClickHandlerFrame or nil
        end,
        button = "RightButton",
        click = function(M, nx, ny)
            local H = rawget(_G, "HandyNotes")
            local HN = H:GetModule("HandyNotes", true)
            local map = HN and type(HN.OnCanvasClicked) == "function" and Stand(M, nx, ny)
            if map then HN.OnCanvasClicked(map, "RightButton", nx, ny) end
        end,
    },
}
local function OverCanvas(button)
    local best, bestLevel
    for _, o in ipairs(OVER_CANVAS) do
        local f = o.button == button and o.frame()
        if type(f) == "table" and f.IsShown and f:IsShown() then
            local level = f.GetFrameLevel and f:GetFrameLevel() or 0
            if not best or level > bestLevel then best, bestLevel = o, level end
        end
    end
    return best
end

---------------------------------------------------------------------------
-- THEIR READOUTS (1.9.3-beta10)
---------------------------------------------------------------------------
-- Another add-on's cursor coordinates on the map read the game's map (WorldMapFrame:GetNormalizedCursorPosition - its
-- canvas, hidden under the view, on the player's zone): in the view its line is set again right after each of its own
-- settings (a post-hook of its font string's SetText / SetFormattedText), its own words and rounding, for the map under the
-- cursor in the view (as a click there: ClickMapAt). Its line stays its own; the game's map's lines are ours (MapCoords.lua)
-- as before - both show on the game's map with it too. TomTom 4.5 (modules/map_coords.lua): TomTomWorldFrame.Cursor, set
-- each 0.1 s - "Cursor: %s" (TomTom.L), private.RoundCoords at its cursoraccuracy, "Cursor: ---" off the map.
local READOUTS = {
    {
        line = function()
            local f = rawget(_G, "TomTomWorldFrame")
            return type(f) == "table" and type(f.Cursor) == "table" and f.Cursor or nil
        end,
        text = function(M, nx, ny)
            local T = rawget(_G, "TomTom")
            local L = type(T) == "table" and type(T.L) == "table" and T.L
            if not L then return nil end
            if not M then return L["Cursor: ---"] end
            local opt = T.db and T.db.profile and T.db.profile.mapcoords
            local prec = opt and tonumber(opt.cursoraccuracy) or 2
            local Round = type(T.private) == "table" and T.private.RoundCoords
            local xy = type(Round) == "function" and Round(nx, ny, prec) or string.format("%." .. prec .. "f, %." .. prec .. "f", nx * 100, ny * 100)
            return string.format(L["Cursor: %s"], xy)
        end,
    },
}
local readoutHooked = {}
local function ReadoutAt()
    local c = WorldMapFrame.ScrollContainer
    if not (c and c:IsMouseOver()) then return nil end
    local x, y = ns.Core.CursorWorld()
    local M = x and ClickMapAt(x, y)
    if not M then return nil end
    local nx, ny = (x - M.x0) / (M.x1 - M.x0), (y - M.y0) / (M.y1 - M.y0)
    if nx < 0 or nx > 1 or ny < 0 or ny > 1 then return nil end
    return M, nx, ny
end
function CP.Readouts()
    for _, r in ipairs(READOUTS) do
        local fs = not readoutHooked[r] and r.line()
        if fs and fs.SetText then
            readoutHooked[r] = fs
            local busy = false
            local function Again()
                if busy or not ns.LeaveMap() or not Viewing() then return end
                local t = r.text(ReadoutAt())
                if t then
                    busy = true
                    fs:SetText(t)
                    busy = false
                end
            end
            hooksecurefunc(fs, "SetText", Again)
            if fs.SetFormattedText then hooksecurefunc(fs, "SetFormattedText", Again) end
        end
    end
end

-- (Core.lua OurClick, before the game's navigation) a click of the view: the add-ons' handlers in the game's order, the
-- game's map pin at its place among them (a right click - its left click came first: NoWrites.lua PlaceClick). true: taken.
-- (atX, atY: a world point in place of the cursor's - the in-game self-test's, which cannot move the mouse)
function CP.TheirClick(button, atX, atY)
    if not ns.LeaveMap() then return false end
    local pinFirst = button == "RightButton" and ns.NoWrites and ns.NoWrites.PlaceClick
    local over = OverCanvas(button)
    if #theirClicks == 0 and not over then return pinFirst and ns.NoWrites.PlaceClick(button, true) or false end
    local x, y = atX, atY
    if not x then x, y = ns.Core.CursorWorld() end
    local M = x and ClickMapAt(x, y)
    local nx, ny = M and (x - M.x0) / (M.x1 - M.x0), M and (y - M.y0) / (M.y1 - M.y0)
    local onMap = M and nx >= 0 and nx <= 1 and ny >= 0 and ny <= 1
    if over then
        if onMap then over.click(M, nx, ny) end
        return true
    end
    if not onMap then return false end -- (off every map: off the game's canvas)
    local list = {}
    for i, e in ipairs(theirClicks) do list[i] = e end -- (a handler may add or remove one)
    local onErr = geterrorhandler and geterrorhandler() or print
    for _, e in ipairs(list) do
        if pinFirst and e.priority < PIN_PRIORITY then
            pinFirst = false
            if ns.NoWrites.PlaceClick(button, true) then return true end
        end
        local own = OWN_CLICK[e.owner]
        local took
        if own then
            took = own(button, M, nx, ny)
        else
            local map = Stand(M, nx, ny)
            if map then
                local ok, r = xpcall(function() return e.handler(map, button, nx, ny) end, onErr)
                took = ok and r
            end
        end
        if took then return true end
    end
    if pinFirst then return ns.NoWrites.PlaceClick(button, true) end
    return false
end

-- the tooltip of a carried icon that stands for nothing of ours (its own name and description)
local tip
local function TipFrame()
    if tip then return tip end
    tip = CreateFrame("Frame", nil, UIParent)
    tip:SetFrameStrata("TOOLTIP")
    local bg = tip:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(tip)
    bg:SetColorTexture(0.04, 0.035, 0.03, 0.94)
    tip.title = tip:CreateFontString(nil, "OVERLAY")
    tip.title:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 13, "")
    tip.title:SetTextColor(1, 0.82, 0)
    tip.title:SetPoint("TOPLEFT", tip, "TOPLEFT", 8, -6)
    tip.title:SetJustifyH("LEFT")
    tip.text = tip:CreateFontString(nil, "OVERLAY")
    tip.text:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 12, "")
    tip.text:SetTextColor(1, 1, 1)
    tip.text:SetPoint("TOPLEFT", tip.title, "BOTTOMLEFT", 0, -4)
    tip.text:SetJustifyH("LEFT")
    tip:Hide()
    return tip
end
local tipFor
local function Hover()
    local f = Under()
    if f and Stands(f) then f = nil end -- (Dungeon.lua shows our door's tooltip)
    if not f then
        if tipFor then tipFor = nil if tip then tip:Hide() end end
        return
    end
    local t = TipFrame()
    if tipFor ~= f then
        tipFor = f
        local title, text = carried[f].Tip(f)
        t.title:SetText(title or "")
        t.text:SetText(text or "")
        t.text:SetShown(text ~= nil and text ~= "")
        local w = max(t.title:GetStringWidth() or 0, (text and t.text:GetStringWidth()) or 0)
        local h = (t.title:GetStringHeight() or 14) + ((text and text ~= "") and ((t.text:GetStringHeight() or 12) + 4) or 0) + 12
        t:SetSize(w + 16, h)
    end
    t:ClearAllPoints()
    local x, y = GetCursorPosition()
    local s = UIParent:GetEffectiveScale()
    t:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / s + 14, y / s + 14)
    t:Show()
end

---------------------------------------------------------------------------
-- The menu (MapMenu.lua: the map button's menu): Compatibility - each add-on found, its jobs ticked
---------------------------------------------------------------------------
-- (the author: "we also probably dont need to show compatabilities for addons we dont detect" - no add-on found, no submenu)
function CP.Menu(root)
    if not (root and root.CreateButton) then return end
    local found = {}
    for _, e in ipairs(ENTRIES) do if Loaded(e) then found[#found + 1] = e end end
    if #found == 0 then return end
    local sub = root:CreateButton("Compatibility")
    if not (sub and sub.CreateCheckbox) then return end
    for _, e in ipairs(found) do
        do
            if sub.CreateTitle then sub:CreateTitle(e.name) end
            for _, job in ipairs(e.jobs) do
                local c = sub:CreateCheckbox(JOB_LABEL[job], function() return Ticked(e, job) end,
                    function() SetTicked(e, job, not Ticked(e, job)) end)
                if c and c.SetResponse and MenuResponse and MenuResponse.Refresh then c:SetResponse(MenuResponse.Refresh) end
            end
        end
    end
end

-- (/unroll taint - NoWrites.lua TaintReport) one line
function CP.Status()
    local names = {}
    for _, e in ipairs(ENTRIES) do
        if Loaded(e) then
            local jobs = {}
            for _, job in ipairs(e.jobs) do
                local active
                if e.settings and e.settings[job] then active = e.settings[job]() else active = state.shows[e.id .. ":" .. job] end
                jobs[#jobs + 1] = job .. (Ticked(e, job) and (active and " (theirs)" or " (theirs, not doing it now)") or " (ours)")
            end
            names[#names + 1] = e.name .. ": " .. table.concat(jobs, ", ")
        end
    end
    local n = 0
    for _ in pairs(carried) do n = n + 1 end
    return ("compatibility: %s; %d frame(s) of other add-ons carried, for map %s%s"):format(#names > 0 and table.concat(names, "; ") or "no add-on found",
        n, tostring(state.map), state.yieldMap and " (in view)" or "")
end

-- (the compat suite: harness/hx/lua/compat_scen.lua - read only)
CP.T = {
    Pass = Pass, State = function() return state end, Carried = function() return carried end,
    Spot = function() return spot end, Holder = function() return holder end, Under = Under, Entries = ENTRIES,
    Board = function() return board end, Kind = KindOf, Parts = function(f) return partsOf[f] end,
    TheirClicks = function() return theirClicks end,
    OverCanvas = function()
        local out = {}
        for _, o in ipairs(OVER_CANVAS) do if o.frame() then out[#out + 1] = o.name end end
        return out
    end,
}

---------------------------------------------------------------------------
-- Start: a driver shown while the game's map is (no child of it: MapWindow.lua reads its children as panels docked at
-- its sides) - nothing of the map's written
---------------------------------------------------------------------------
driver = CreateFrame("Frame")
driver:SetShown(WorldMapFrame:IsShown())
driver:SetScript("OnUpdate", function(self, elapsed)
    OnUpdate(self, elapsed)
    if state.on then Hover() elseif tipFor then tipFor = nil if tip then tip:Hide() end end
end)
WorldMapFrame:HookScript("OnShow", function() canvasCount, lastScan = -1, SCAN driver:Show() end)
WorldMapFrame:HookScript("OnHide", function()
    if tip then tip:Hide() tipFor = nil end
    if state.on then Pass() end -- (the icons back on the game's canvas: Viewing() is false now)
    driver:Hide()
end)
