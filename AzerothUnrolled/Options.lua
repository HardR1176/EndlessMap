--[[
Endless Map - Options.lua (1.0.0)

Every setting of the addon in ONE place: what it is called, which values it takes and what has to happen after a change.
Whatever changes a setting goes through here - the slash commands (Core.lua hands them over: Options:Slash), the map
menu (MapMenu.lua) and the game's Settings page (OptionsPanel.lua) - so a setting behaves the same wherever it is changed.

    ns.Options:Get(key)                 the value (for placeNames / dungeonIcons: what is on screen, see below)
    ns.Options:Set(key, value, quiet)   false when the value is not allowed; quiet: no chat line
    ns.Options:Toggle(key, quiet)
    ns.Options:Reset(quiet)             every setting back to its default (learned doors are kept)
    ns.Options:Default(key)
    ns.Options:Spec(key), :List()       label, kind ("bool" / "num"), presets - what the menus are built from

Core.lua keeps the saved table, its defaults (ns.DEFAULTS - this file adds its own rows), the chat printer
(ns.Print), the redraw (ns.Refresh), the command handler (ns.RunCommand) and its first slash word (ns.COMMAND).
Three commands keep their own handlers and messages: zoom and cityzoom (ZoomReadout.lua), doors hints (Doors.lua);
the menus set those values here and call the same Apply / redraw those handlers call.

Place names and dungeon icons: "labels" stays the switch of the whole label layer (/unroll labels: names AND icons, as
before 1.0.0). placeNames and dungeonIcons are its two halves; choosing one of them turns the layer on and
leaves the other half as it was on screen.
]]
local _, ns = ...
if ns.inert then return end -- (1.3.1: another copy of the add-on runs - OneCopy.lua)

local O = {}
ns.Options = O
ns.TITLE = "Endless Map" -- (the name on the menu, the hover text and the Settings page; 1.3.1: the new name)

local SPEC, LIST, BYCMD = {}, {}, {}

local function OnOff(b) return b and "|cff40ff40on|r" or "|cffff4040off|r" end
local function Say(msg) if ns.Print then ns.Print(msg) end end
local function Redraw() if ns.Refresh then ns.Refresh() end end
local function Cmd() return ns.COMMAND end -- (the first slash word: /unroll, on retail /emap - OneCopy.lua, 1.4.0-beta4)
O.Cmd = Cmd

-- (1.4.0) The settings of what only WoW Forever (and Classic Era) has - its dungeon maps, doors, markers, city and cave
-- switches, zone mosaic and flight master labels: on retail (RetailRender.lua draws Blizzard's own pictures) they are
-- left out of the menus (avail) and their slash commands say "WoW Forever only" (forever).
local FOREVER_ONLY = { towns = true, doorHints = true, dungeons = true, bosses = true, cityZoom = true, mosaic = true, unexplored = true, engineMarkers = true,
    questZoom = true, -- (1.6.0: retail's quests come with their maps' pictures - Pins.lua)
    leaveMap = true, -- (1.9.0-beta1: the no-writes view, WoW Forever and Classic Era - retail keeps the hand-over)
    facingLine = true } -- (1.9.4: ForeverGroup.lua's arrow - retail's RetailGroup.lua has no line)
local function NotRetail() return ns.FLAVOR ~= "retail" end
-- (1.4.0-beta3, feature complete on retail - docs/retail-engine.md 14) the settings retail has once its file is there: the
-- door icons and names (RetailDoors.lua), the flight masters' names (the same), the caves (RetailCaves.lua), the zone
-- cut-outs (RetailCells.lua), the game's own minimap tiles (RetailImagery.lua); WoW Forever's as before
local RETAIL_HAS = {
    dungeonIcons = function() return ns.RetailDoors ~= nil end,
    flightPaths = function() return ns.RetailDoors ~= nil end,
    portals = function() return ns.Portals ~= nil end,
    caveZoom = function() return ns.RetailCaves ~= nil end,
    cells = function() return ns.RetailCells ~= nil end,
    imageryTiles = function() return ns.RetailImagery ~= nil end,
}

-- s.said: the chat line after a change - a text that ends in "on" / "off", or a function of the new value.
local function Add(s)
    if FOREVER_ONLY[s.key] then s.avail, s.forever = NotRetail, true end
    local has = RETAIL_HAS[s.key]
    if has then s.avail, s.forever = function() return NotRetail() or has() end, true end
    SPEC[s.key] = s
    LIST[#LIST + 1] = s
    if s.cmd then BYCMD[s.cmd] = s end
    return s
end

-- (the two halves of the label layer)
local function PartGet(db, key) return db.labels ~= false and db[key] ~= false end
local function PartSet(db, key, on)
    if not db.labels then db.labels, db.placeNames, db.dungeonIcons = true, false, false end
    db[key] = on
end

Add({ key = "enabled", kind = "bool", label = "Smooth zoom", said = "smooth zoom ",
    tip = "One continuous zoom over the whole world map. Off: Blizzard's map as usual.",
    apply = function(on, was)
        Redraw()
        -- (back on inside a dungeon: its map again, as /unroll dungeons does)
        if on and not was and ns.Dungeon then ns.Dungeon:AutoOpen() end
        if ns.Bubbles then ns.Bubbles:Apply() end -- (1.3.0: the party bubbles go with it - no following without it)
    end })
-- (1.9.0-beta1, docs/no-writes-view.md) The no-writes view: Endless Map's view over the game's world map, which it never
-- changes - no map switch, no zoom, no handler of its own in the map - so none of the map's own refreshes runs under the
-- add-on's taint, and none of its icons' calls is refused in a fight with the add-on named (the players' reports on 1.8.0 -
-- 1.8.2). Off: the old way, the game's map following the view at rest (the hand-over). What the old way wrote stays the
-- session's (the client's taint): a /reload clears it. Turned on, the old way's last act is giving the wheel back
-- (Core.lua ModeChanging, before the setting changes); then Core.lua ModeChanged moves the view over (both ways).
-- ((1.9.2-beta1) no player's setting: the author, 2026-12-10 - "this option is generally confusing, we need to figure out a
-- way to remove it. it map should just work", then "our map should just work, it shouldnt have different modes of display".
-- Listed nowhere, betas included (avail: no menu, no Settings page, no help line); a hidden command in a test build only
-- (OneCopy.lua ns.BETA - the harness's comparisons with the old way); a release answers it as any unknown word, and a
-- saved "off" from an earlier version is turned on at login (Core.lua ADDON_LOADED). Other add-ons' map pins, the reason
-- a player turned it off, are drawn in the view (IconHost.lua, GuestMaps.lua).)
local leaveSpec = Add({ key = "leaveMap", kind = "bool", cmd = "leavemap", label = "Leave the game's map alone",
    tip = "Endless Map draws its view over the game's world map and never changes that map - no map switch, no zoom, no click handler of its own in it - so the map's icons never run under Endless Map and a fight brings no error blamed on it. Your arrow, the map pin and the quest icons are drawn by Endless Map. Off: the game's map follows Endless Map's view when it stops, as before. What the old way changed this session stays until a /reload.",
    said = "leaving the game's map alone ",
    set = function(db, key, on)
        if on and not db[key] and ns.Core and ns.Core.ModeChanging then ns.Core.ModeChanging() end
        db[key] = on
    end,
    apply = function() if ns.Core and ns.Core.ModeChanged then ns.Core.ModeChanged() end end })
leaveSpec.beta = true
leaveSpec.avail = function() return false end
Add({ key = "placeNames", kind = "bool", cmd = "names", label = "Place names", said = "place names ",
    tip = "The names of continents, zones, cities and flight masters on the map.",
    get = PartGet, set = PartSet, apply = Redraw })
Add({ key = "dungeonIcons", kind = "bool", cmd = "icons", label = "Dungeon and raid icons", said = "dungeon and raid icons ",
    tip = "The door icons of dungeons and raids on the world map (click one for its map).",
    get = PartGet, set = PartSet, apply = Redraw })
Add({ key = "doorHints", kind = "bool", label = "Unreleased-dungeon placeholders", needs = "dungeonIcons",
    said = "placeholders for the instances not in the game yet ",
    tip = "Grey icons where the instances that are not in the game yet are expected.",
    apply = Redraw })
Add({ key = "dungeons", kind = "bool", cmd = "dungeons", label = "Dungeon maps",
    tip = "Dungeon and raid maps: click a door icon; they open by themselves inside a dungeon.",
    said = function(on)
        return "dungeon maps " .. OnOff(on) .. ((ns.Dungeon and ns.Core and not ns.Dungeon:Supported()) and " (WoW Forever only)" or "")
    end,
    apply = function(on)
        Redraw()
        if on and ns.Dungeon then ns.Dungeon:AutoOpen() end
    end })
Add({ key = "bosses", kind = "bool", cmd = "bosses", label = "Boss and entrance markers",
    said = "boss and entrance markers on dungeon maps ",
    tip = "Boss skulls and entrance markers on the dungeon maps.",
    apply = function(on) if ns.Dungeon and ns.Dungeon.ToggleBosses then ns.Dungeon:ToggleBosses(on) end end })
Add({ key = "livePins", kind = "bool", cmd = "livepins", label = "Map icons move with the map",
    said = "map icons move with the map ",
    tip = "Quest and other map icons follow the map while it moves. Off: they hide until it stops.",
    apply = Redraw })
Add({ key = "zoomReadout", kind = "bool", label = "Zoom readout", said = "zoom readout on the map ",
    tip = "A small readout of the zoom numbers in the map's top left corner.",
    apply = function()
        if ns.ZoomReadout then ns.ZoomReadout:Apply() end
        if ns.Core then Redraw() end
    end })

-- Numbers: presets = { value, text } rows for the menus (any allowed value can still be typed as a slash command).
Add({ key = "zoomStep", kind = "num", cmd = "step", lo = 1.05, hi = 2, label = "Wheel step", unit = "x",
    tip = "How much one notch of the mouse wheel zooms.",
    said = function(v) return ("zoom per wheel notch: %gx"):format(v) end,
    presets = { { 1.15, "Fine" }, { 1.3, "Normal" }, { 1.5, "Fast" }, { 2, "Fastest" } } })
-- (1.8.2) WoW Forever and Classic Era: one depth everywhere, in steps of ns.DEPTH_G world zoom (Util.lua); retail: past
-- the deepest map, as before
Add({ key = "maxZoom", kind = "num", cmd = "depth", lo = 1, hi = 10, label = "Zoom depth", unit = "x",
    tip = ns.FLAVOR == "retail" and "How far past a zone's own map you can zoom in."
        or ("How far in the mouse wheel goes - the same everywhere. Normal (4): zoom %.0fx (1x = the whole world map)."):format(4 * ns.DEPTH_G),
    said = function(v)
        if ns.FLAVOR == "retail" then return ("you can now zoom %gx past a zone's normal size"):format(v) end
        return ("the wheel now stops at zoom %.0fx, everywhere"):format(v * ns.DEPTH_G)
    end,
    -- (the menus: "Normal (226x, default)" - the zoom it stops at, as the zoom readout counts)
    show = ns.FLAVOR ~= "retail" and function(v) return ("%.0fx"):format(v * ns.DEPTH_G) end or nil,
    presets = { { 2, "Shallow" }, { 4, "Normal" }, { 6, "Deep" }, { 10, "Deepest" } } })
Add({ key = "flySpeed", kind = "num", cmd = "speed", lo = 0.25, hi = 4, label = "Flight speed", unit = "x",
    tip = "The speed of the flight to another map (a click on a zone, the quest log).",
    said = function(v) return ("flight speed: %gx"):format(v) end,
    presets = { { 0.5, "Slow" }, { 1, "Normal" }, { 2, "Fast" }, { 4, "Fastest" } } })
-- (the WORLD zoom from which the city maps show; false: 1.5x of each city's own zone, the rule before 1.0.0)
Add({ key = "cityZoom", kind = "num", lo = 1, hi = ns.Render.CITY_G_MAX, orFalse = true, label = "City maps appear", unit = "x",
    tip = "The zoom (1x = the whole world map) from which the city maps replace their zone's drawing of the city.",
    said = function(v)
        return v and ("city maps show from world zoom %gx"):format(v) or "city maps show at 1.5x of their own zone"
    end,
    presets = { { 10, "Sooner" }, { 14.05, "Normal" }, { 20, "Later" }, { false, "By each city's zone" } },
    apply = function()
        if ns.ZoomReadout then ns.ZoomReadout:Apply() end
        if ns.Core then Redraw() end
    end })

-- (1.1.0, Follow.lua) following a character, and where M opens the map
Add({ key = "follow", kind = "bool", cmd = "follow", label = "Follow on click", said = "follow on click ",
    tip = "Click your arrow or a party member on the map: the map follows them. Click them again, drag the map or click a zone to stop.",
    apply = function(on) if not on and ns.Follow then ns.Follow:Stop() end end })
Add({ key = "openZoom", kind = "num", cmd = "openzoom", lo = 1, hi = 25, orFalse = true, label = "M opens the map on me", unit = "x",
    tip = "The M key opens the map on your character at this zoom (1x = the whole world map). Off: the game's view of your zone.",
    said = function(v)
        return v and ("M opens the map on your character at world zoom %gx"):format(v) or "M opens the map as the game does (your zone)"
    end,
    presets = { { 10, "Wide" }, { 14, "Normal" }, { 20, "Close" }, { false, "Off (the game's view)" } } })

-- (1.2.0) M also follows you; the caves' switch (no command of its own: ZoomReadout.lua handles /unroll cavezoom, as
-- cityzoom)
Add({ key = "openFollow", kind = "bool", cmd = "openfollow", label = "M follows me", said = "M opens the map following you: ",
    tip = "When M opens the map on your character, the map also follows you, as a click on your arrow does." })
Add({ key = "caveZoom", kind = "num", lo = ns.Render.CAVE_G_MIN, hi = ns.Render.CAVE_G_MAX, orFalse = true, label = "Caves appear", unit = "x",
    tip = "The zoom (1x = the whole world map) from which caves and mines show their tunnels on the map - where the map stops short of it, at its deepest zoom there. The caves button beside the settings button turns them on and off.",
    said = function(v)
        return v and ("caves show from world zoom %gx (or as deep as the zoom goes over a cave, where it stops short of that)"):format(v)
            or "caves never show"
    end,
    presets = { { 20, "Sooner" }, { 30, "Normal" }, { 40, "Later" }, { false, "Off" } },
    apply = function()
        if ns.ZoomReadout then ns.ZoomReadout:Apply() end
        if ns.Core then Redraw() end
    end })
-- (1.6.0, Pins.lua) the quest switch; no command of its own: ZoomReadout.lua handles /unroll questzoom, as cavezoom
local QG = ns.Pins and ns.Pins.QUEST_G
if QG then
    Add({ key = "questZoom", kind = "num", lo = ns.Pins.QUEST_G_MIN, hi = ns.Pins.QUEST_G_MAX, orFalse = true,
        label = "Quest icons appear", unit = "x",
        tip = "The zoom (1x = the whole world map) from which every zone's quest icons show - a zone's on its own map at the latest. Off: the game's own, on each zone's own map only.",
        said = function(v)
            return v and ("quest icons show from world zoom %gx"):format(v) or "quest icons: the game's own, on each zone's own map only"
        end,
        presets = { { 6, "Sooner" }, { QG, "Normal" }, { 13, "Later" }, { false, "Off (the game's)" } },
        apply = function()
            if ns.ZoomReadout then ns.ZoomReadout:Apply() end
            if ns.Core then Redraw() end
        end })
end

-- (1.6.1, Share.lua) the What's new window the first time the map opens after an update (no command: /unroll news opens
-- the window; its own box and the Settings page switch it)
Add({ key = "newsAfterUpdate", kind = "bool", label = "What's new after an update", said = "what's new after an update ",
    tip = "The first time you open the map after Endless Map updated: a window with what changed, the link to share it and a button to report a bug." })
-- (1.8.2, UpdateNotice.lua) a newer version heard from the guild and the group: a line in chat at login and reload
Add({ key = "updateNotice", kind = "bool", cmd = "updates", label = "Tell me when a newer version is out",
    said = "the line about a newer version ",
    tip = "Endless Map tells the Endless Map of players in your guild and group which version you have (hidden add-on messages, no chat). When one of them has a newer version: a line in chat, and again each time you log in or reload until you update. Off: nothing sent, nothing said." })

-- (1.3.0, PartyBubbles.lua) you and your party in round bubbles under the map's top left button
Add({ key = "bubbles", kind = "bool", cmd = "bubbles", label = "Party bubbles", said = "party bubbles on the map ",
    tip = "You and your party (in a raid: your group) as round portraits under the map's top left button. Hover one for the zone they are in; click it to go to them and follow them.",
    apply = function() if ns.Bubbles then ns.Bubbles:Apply() end end })

-- (1.9.4, ForeverGroup.lua) the dotted line out of your arrow the way you face - the author, 2026-12-14: "add the dotted
-- line to our addon then give it a check box to turn it on and off"
Add({ key = "facingLine", kind = "bool", cmd = "facing", label = "Facing line", said = "the facing line from your arrow ",
    tip = "A dotted line straight out from your arrow on the map, the way you face. It fades out with the distance, its dots drifting forward.",
    apply = Redraw })

-- (1.3.0, MinimapLayer.lua) the map drawn from the game's own minimap pictures; WoW Forever only (avail: the menus leave it
-- out elsewhere, MapMenu.lua / OptionsPanel.lua)
local function Imagery() return ns.MinimapLayer ~= nil and ns.MinimapLayer:Supported() end
Add({ key = "imagery", kind = "bool", cmd = "imagery", label = "Minimap imagery", avail = Imagery,
    tip = "The map drawn from the game's own minimap pictures - the real terrain - instead of the drawn map; land you have not explored is greyed. The round button left of the caves button switches between the two.",
    said = function(on) return "minimap imagery " .. OnOff(on) .. (Imagery() and "" or " (WoW Forever only)") end,
    apply = function()
        Redraw()
        if ns.MapMenu and ns.MapMenu.UpdateLayer then ns.MapMenu:UpdateLayer() end
    end })
-- (1.8.0) How much of the minimap imagery shows while it is on, in percent: 100 the imagery alone (as before 1.8.0), less
-- the drawn map through it - the author: "a way to blend both map types, maybe this becomes a slider, with 100% 1 way being
-- map style 1 and 100% the other way is map style 2". The imagery button's slider sets it (MapMenu.lua); not in the menus.
Add({ key = "imageryBlend", kind = "num", cmd = "blend", lo = 5, hi = 100, unit = "%", avail = Imagery,
    said = function(v)
        return ("minimap imagery at %d%% over the drawn map"):format(math.floor(v + 0.5)) .. (Imagery() and "" or " (WoW Forever only)")
    end,
    apply = function()
        Redraw()
        if ns.MapMenu and ns.MapMenu.UpdateLayer then ns.MapMenu:UpdateLayer() end
    end })

-- ((1.9.0-beta14) the fog of war's opacity over unexplored land, in percent: 100 the drawn map's unexplored areas as
-- before and the minimap imagery's under a flat dark grey, 40 the imagery's fog of 1.8, 0 none - the drawn map shows the
-- unexplored areas' own art as if explored, the imagery is in full colour. The author: "a way for the player to varry the
-- level of the transparency on not explored areas ... to 100% opaque to 0 ... 1 slider for both non explored overlays";
-- on the first take (the zone art faded): "it isnt 100% at 100%", then at 0 "Reveal the real map", at 100 "Solid dark
-- grey fog". The unexplored button's slider sets it (MapMenu.lua); Render.lua (BuildPieces), Gilneas.lua (ShowSet) and
-- MinimapLayer.lua (Alphas) read it through ns.UnexploredShare.)
Add({ key = "unexplored", kind = "num", cmd = "unexplored", lo = 0, hi = 100, unit = "%",
    said = function(v) return ("fog of war over unexplored land at %d%%"):format(math.floor(v + 0.5)) end,
    apply = function()
        Redraw()
        if ns.MapMenu and ns.MapMenu.UpdateUnexplored then ns.MapMenu:UpdateUnexplored() end
    end })
-- 0 .. 1: the fog's opacity (the setting above; 1 where it is not - retail, an older saved file)
function ns.UnexploredShare()
    local v = ns.db and tonumber(ns.db.unexplored)
    if not v then return 1 end
    if v <= 0 then return 0 end
    if v >= 100 then return 1 end
    return v / 100
end

-- Slash only (not in the menus).
Add({ key = "labels", kind = "bool", cmd = "labels", said = "place labels ",
    apply = function(on)
        -- (the layer back on with both halves off would show nothing)
        local db = ns.db
        if on and db.placeNames == false and db.dungeonIcons == false then db.placeNames, db.dungeonIcons = true, true end
        Redraw()
    end })
Add({ key = "labelsAtRest", kind = "bool", cmd = "rest", said = "labels while the map is still ", apply = Redraw })
Add({ key = "flightPaths", kind = "bool", cmd = "flight", said = "flight master labels ", apply = Redraw })
Add({ key = "towns", kind = "bool", cmd = "towns", said = "towns and villages ", apply = Redraw }) -- (1.9.0-beta21, TownData.lua)
Add({ key = "portals", kind = "bool", cmd = "portals", said = "portal markers ", apply = Redraw }) -- (1.5.0: on WoW Forever too)
Add({ key = "mosaic", kind = "bool", cmd = "mosaic", said = "zone map mosaic ", apply = Redraw })
Add({ key = "cells", kind = "bool", cmd = "cells", said = "seamless zone cells ", apply = Redraw })
Add({ key = "engineMarkers", kind = "bool", cmd = "markers",
    said = function(on) return "group on entrance maps drawn by " .. (on and "the game (its group widget)" or "the addon (dots)") end,
    apply = function() if ns.Dungeon and ns.Dungeon.RefreshMarkers then ns.Dungeon:RefreshMarkers() end end })
-- (1.3.0, MinimapLayer.lua) the game's own minimap tiles at the imagery's deepest zooms - drawn by fileDataID as Dalaran's
-- detail map and the caves have been since 1.0; a way out should they ever misbehave (not in the help or the menus)
Add({ key = "imageryTiles", kind = "bool", cmd = "imagerytiles",
    said = function(on) return "the game's own minimap tiles in the minimap imagery " .. OnOff(on) .. (Imagery() and "" or " (WoW Forever only)") end,
    apply = Redraw })
-- (1.7.0, MapWindow.lua) the map window moved and sized by the player: the title bar to drag, the grip at its corner;
-- WoW Forever and retail (avail: not Classic Era's map). /unroll window reset: the game's place and size again.
Add({ key = "mapWindow", kind = "bool", cmd = "window", label = "Move and size the map window",
    avail = function() return ns.MapWindow ~= nil and ns.MapWindow:Supported() end,
    tip = "Drag the map's title bar to move the window, and the grip at its lower right corner to change its width and height. The full map stays full size. Off: the game's own window.",
    said = "moving and sizing the map window ",
    apply = function() if ns.MapWindow then ns.MapWindow:Apply() end end })

-- (1.8.2) The map fading while you move. The author: "a toggle to disable the map transparency engaging when you move.
-- normally if map is open, any time you move, that pane goes transparent. a button to disable that would be great." The
-- game's own setting: Blizzard's map fades while you move only while the CVar mapFade is on (Blizzard_WorldMap.lua:
-- PlayerMovementFrameFader.AddDeferredFrame(self, .5, 1.0, .5, function() return GetCVarBool("mapFade") and not
-- self:IsMouseOver() end) - WoW Forever and retail alike), and WoW Forever's own options do not show it. This switch is
-- that CVar: the game keeps it, for the account - nothing of it in Endless Map's saved file, a reset leaves it. Where the
-- client has no such CVar: left out.
local function FadeCVar() return GetCVar ~= nil and GetCVar("mapFade") ~= nil end
Add({ key = "mapFade", kind = "bool", cmd = "fade", label = "Map fades while you move", avail = FadeCVar, default = true,
    tip = "The map turns see-through while you move, as the game does. Off: it stays solid. The game's own setting (mapFade), kept for your account.",
    said = "the map fading while you move ",
    get = function() return GetCVarBool ~= nil and GetCVarBool("mapFade") == true end,
    -- ((1.9.0-beta1) through Util.lua's C3: the game's CVAR_UPDATE comes of it - the probe P1, NoWrites.lua)
    set = function(_, _, on) if FadeCVar() and SetCVar then ns.C3("SetCVar mapFade", SetCVar, "mapFade", on and "1" or "0") end end })

Add({ key = "mapButton", kind = "bool", cmd = "button", label = "Buttons on the map",
    tip = "The round settings, caves and imagery buttons in the map's lower right corner.", -- (1.3.0: + imagery)
    said = function(on)
        return "buttons on the map " .. OnOff(on) .. (on and "" or (" (" .. Cmd() .. " button shows them again)"))
    end,
    apply = function() if ns.MapMenu then ns.MapMenu:Apply() end end })

-- The defaults of the settings this file adds (Core.lua fills the saved table from ns.DEFAULTS on ADDON_LOADED and on
-- /unroll reset; its own rows are in Core.lua).
local OWN_DEFAULTS = { facingLine = true, placeNames = true, dungeonIcons = true, mapButton = true, bubbles = true, imagery = false, imageryTiles = true, -- (1.3.0: + bubbles, imagery, imageryTiles)
    questZoom = QG, -- (1.6.0; nil where Pins.lua is not - Classic Era)
    newsAfterUpdate = true, -- (1.6.1)
    updateNotice = true, -- (1.8.2)
    mapWindow = true, -- (1.7.0)
    imageryBlend = 100, -- (1.8.0)
    unexplored = 100 } -- (1.9.0-beta14)
-- ((1.9.0-beta1) the no-writes view: on by default (the betas run it; no saved file held the key before); WoW Forever and
-- Classic Era - none in retail's saved table)
if NotRetail() then OWN_DEFAULTS.leaveMap = true end
if ns.DEFAULTS then
    for k, v in pairs(OWN_DEFAULTS) do
        if ns.DEFAULTS[k] == nil then ns.DEFAULTS[k] = v end
    end
end

function O:Spec(key) return SPEC[key] end
function O:List() return LIST end

function O:Default(key)
    local d = ns.DEFAULTS
    if d and d[key] ~= nil then return d[key] end
    if OWN_DEFAULTS[key] ~= nil then return OWN_DEFAULTS[key] end
    local s = SPEC[key]
    return s and s.default -- ((1.8.2) a setting the game keeps, not the saved file: the game's own default - mapFade)
end

function O:Get(key)
    local s, db = SPEC[key], ns.db
    if not (s and db) then return nil end
    if s.get then return s.get(db, key) end
    return db[key]
end

-- (a setting that only matters while another one is on: the menus grey it out)
function O:Usable(key)
    local s = SPEC[key]
    if not (s and ns.db) then return false end
    return not s.needs or self:Get(s.needs) == true
end

function O:Set(key, value, quiet)
    local s, db = SPEC[key], ns.db
    if not (s and db) then return false end
    if s.kind == "bool" then
        value = value and true or false
    elseif not (value == false and s.orFalse) then
        if type(value) ~= "number" or not (value >= s.lo and value <= s.hi) then return false end
    end
    local was = self:Get(key)
    if s.set then s.set(db, key, value) else db[key] = value end
    if s.apply then s.apply(value, was) end
    if not quiet and s.said then
        Say(type(s.said) == "function" and s.said(value) or (s.said .. OnOff(value)))
    end
    return true
end

function O:Toggle(key, quiet)
    local s = SPEC[key]
    if not (s and s.kind == "bool" and ns.db) then return false end
    return self:Set(key, not self:Get(key), quiet)
end

function O:Reset(quiet)
    local db, defaults = ns.db, ns.DEFAULTS
    if not (db and defaults) then return false end
    for k, val in pairs(defaults) do
        if k ~= "leaveMap" then db[k] = val end
    end
    if ns.Dungeon and ns.Dungeon.ToggleBosses then ns.Dungeon:ToggleBosses(db.bosses) end -- (review: markers follow)
    if ns.ZoomReadout then ns.ZoomReadout:Apply() end
    Redraw()
    if ns.MapMenu then ns.MapMenu:Apply() end
    if ns.Bubbles then ns.Bubbles:Apply() end -- (1.3.0)
    if ns.MapWindow then ns.MapWindow:Reset(true) end -- (1.7.0: the game's place and size)
    -- ((1.9.0-beta1) the no-writes view through its own set and apply - the way over, both ways (Core.lua ModeChanging,
    -- ModeChanged): a value written alone would leave the old way's wheel with the game's map and the view where it was)
    if defaults.leaveMap ~= nil and db.leaveMap ~= defaults.leaveMap then self:Set("leaveMap", defaults.leaveMap, true) end
    if not quiet then Say("settings reset") end
    return true
end

-- Core.lua's slash handler asks first: true when the command was a setting (and is done). A number out of range is no
-- command: Core.lua prints its list, as it always did.
function O:Slash(cmd, arg, num)
    if not ns.db then return false end
    if cmd == "on" or cmd == "off" then return self:Set("enabled", cmd == "on") end
    if cmd == "toggle" then return self:Toggle("enabled") end
    if cmd == "reset" then return self:Reset() end
    -- ((1.7.0) /unroll window reset: the map window's own reset - the game's place and size)
    if cmd == "window" and arg == "reset" and ns.MapWindow and ns.MapWindow:Supported() then
        ns.MapWindow:Reset()
        return true
    end
    local s = BYCMD[cmd]
    if not s or (s.beta and ns.BETA ~= true) then return false end -- ((1.9.2-beta1) a beta's switch: no command in a release)
    if s.forever and not (s.beta and NotRetail() or s.avail()) then -- (1.4.0: on retail; 1.9.2-beta1: a beta's hidden switch - listed nowhere, the command on Forever)
        Say(cmd .. ": WoW Forever only")
        return true
    end
    if s.kind == "num" then return num ~= nil and self:Set(s.key, num) end
    return self:Toggle(s.key)
end

-- The lines Core.lua's command list ends with (the commands this file and MapMenu.lua add).
function O:Help()
    local c = Cmd()
    if not NotRetail() then
        -- (1.4.0) retail: the commands it has there (1.4.0-beta3: the doors, the flight masters, the caves, the imagery)
        Say(c .. " names | icons   toggle place names / dungeon and raid doors on the map (click a door's name: fly there)")
        Say(c .. " flight          toggle the flight masters' names")
        Say(c .. " portals         toggle the markers of the boats, zeppelins, portals and trams (hover: where it goes; click a way: fly there)")
        Say(c .. " button          show or hide the buttons on the map (settings, caves, imagery)")
        Say(c .. " window          toggle moving and sizing the map window (drag its title bar / its corner grip); window reset: the game's place and size")
        Say(c .. " bubbles         toggle the party bubbles in the map's top left corner (click one: go to them and follow)")
        if FadeCVar() then Say(c .. " fade            toggle the map fading while you move (the game's own setting)") end
        Say(c .. " cavezoom N      the world zoom the caves show from (default 30, off: never)")
        Say(c .. " imagery         toggle the minimap imagery: the map drawn from the game's minimap pictures (default off)")
        Say(c .. " blend <N>       how much of the imagery shows over the drawn map, 5 - 100 percent (the imagery button's slider)")
        Say(c .. " cells           toggle the zones cut to their land (off: each zone's whole picture as you near it)")
        Say(c .. " news            what's new in this version, with the download link to copy and share")
        Say(c .. " link            the download link, in your own chat (only you see it)")
        Say(c .. " bug             a bug report to copy (versions, settings, errors) and where to paste it")
        Say(c .. " updates         toggle the line in chat when a player in your guild or group has a newer version")
        Say(c .. " version         this copy's version and the newest heard from your guild and group")
        return
    end
    Say(c .. " names | icons   toggle place names / dungeon and raid icons on the map")
    Say(c .. " portals         toggle the markers of the boats, zeppelins, portals and trams (hover: where it goes; click a way: fly there)")
    Say(c .. " button          show or hide the buttons on the map (settings, caves, imagery)")
    if ns.MapWindow and ns.MapWindow:Supported() then
        Say(c .. " window          toggle moving and sizing the map window (drag its title bar / its corner grip); window reset: the game's place and size")
    end
    Say(c .. " bubbles         toggle the party bubbles in the map's top left corner (click one: go to them and follow)")
    Say(c .. " facing          toggle the dotted line out of your arrow the way you face")
    if FadeCVar() then Say(c .. " fade            toggle the map fading while you move (the game's own setting)") end
    Say(c .. " imagery         toggle the minimap imagery: the map drawn from the game's minimap pictures (default off)")
    if Imagery() then
        Say(c .. " blend <N>       how much of the imagery shows over the drawn map, 5 - 100 percent (the imagery button's slider)")
    end
    Say(c .. " news            what's new in this version, with the download link to copy and share")
    Say(c .. " link            the download link, in your own chat (only you see it)")
    Say(c .. " bug             a bug report to copy (versions, settings, errors) and where to paste it")
    Say(c .. " updates         toggle the line in chat when a player in your guild or group has a newer version")
    Say(c .. " version         this copy's version and the newest heard from your guild and group")
end
