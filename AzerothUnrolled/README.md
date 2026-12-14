# Endless Map

Version 1.9.0 - for **WoW Forever** (client 1.60.1, interface 16001). It also loads on **Classic Era**
(1.15.8 / 1.15.9, interfaces 11508 / 11509); everything marked *Forever* below is switched off there.

**Retail** (12.1.5, interface 120105) has its own download: the folder `EndlessMap`, the commands
`/emap` and `/endlessmap`, its own README inside. Everything below is about WoW Forever and Classic Era.

Formerly **Azeroth Unrolled** - the same add-on under a new name. Its folder is still `AzerothUnrolled`, so an
update keeps your settings, and the old commands keep working; `/emap` works too (1.4.0).

One continuous zoom over the whole world map: scroll from Azeroth straight down to a
dungeon entrance, drag across zone borders, and see the important places along the way. Questie-friendly.

## What it does

**World map**
- One smooth zoom from the world view down to world zoom 226x by default - the same depth everywhere
  (`/unroll depth`). Dragging pans across zone and continent borders; a flick glides on. Clicking a zone flies there.
- Zone art fills in seamlessly while you move (zone cells and land shapes, explored areas as the game
  draws them). Below one zoom level the map is Blizzard's own drawing of every zone, city banners
  included; above it (world zoom 14.05x, `/unroll cityzoom`) every capital shows its own map, on top of
  everything, wherever you look.
- Map icons (quests, Questie, flight masters...) move with the map. At rest everything the addon draws on the map
  sits *inside* Blizzard's map canvas, below every pin, so every icon stays clickable (only its round buttons and the
  party bubbles lie above it).
- *Forever:* quest icons from higher up (1.6.0): your quests, the tracked quest's way and the quests on offer, in the
  game's own look, for every zone in view from world zoom 10 (`/unroll questzoom`) - the game's map shows a zone's
  quests only on that zone's own map. Hover one for what is left to do; click it to track it (again: stop tracking).
- Click your arrow (or a party member's dot) and the map follows them - if they take a portal or their hearthstone,
  the map flies after them; M opens the map on your character at world zoom 14, and follows you.
- Every boat, zeppelin, skycutter, portal and the tram of your faction (1.5.0, WoW Forever; Classic Era: the routes it has): a marker at each
  dock, at every zoom - the whole world too (1.8.0). Hover one for an arc to where it goes, click a way to fly there.
- Party bubbles: you and your party (in a raid: your own group) as small round portraits in the map's top left corner,
  under the map-pin button (WoW Forever). Hover one for the zone they are in; click it and the map flies to them - out, across and
  back in - and follows them (click it again to stop). The bubble of the one followed glows; offline or dead members
  are greyed.
- *Forever:* a facing line (1.9.4): a dotted line out of your arrow the way you face, fading with the distance,
  its dots drifting forward (`/unroll facing`).
- *Forever:* move and size the map window (1.7.0): drag its title bar to move it, and the grip at its lower right corner
  to change its width and height - the map fills it. It stays where you put it, in combat too; the full map stays full
  size (`/unroll window`).
- *Forever:* minimap imagery: the whole world map drawn from the game's own minimap pictures - the real terrain, from
  the whole world down to the deepest zoom - instead of the drawn map (the round button left of the caves button, or
  `/unroll imagery`; off by default). Land you have not explored is greyed as you zoom in on a continent; zone, city
  and explored sub-zone names stay on the map; Ironforge's and Undercity's city maps still show (they are underground).
  (1.8.0) Blend the two: rest the cursor on the imagery button and a slider comes up above it - the imagery at its top,
  the drawn map at its foot; drag it or turn the mouse wheel over it. A click on the button still switches at once.
- Every cave and mine of the old world (about 290) shows its tunnels from world zoom 30; Gnomeregan's tunnels,
  Maraudon, the Scarlet Monastery and the Timbermaw Hold tunnels with the city maps.
- Place names: continents, zones, cities, towns, dungeons (level range), raids, flight masters - each in its
  own zoom range, never overlapping.
- *Forever:* Blackrock Mountain is drawn as a detail level of Burning Steppes, with an icon for each
  instance inside. Dalaran - the open-world city in Alterac Mountains - is drawn from the client's own
  minimap art.
- *Forever:* Gilneas, the land south of Silverpine Forest and the Greymane Wall, is in the game but has no map of its
  own: the add-on draws it, in the style of the maps beside it - its coast, ranges, roads, Gilneas City and its
  houses, from the game's own terrain - with its names (Gilneas, Gilneas City). It shows wherever zone maps show, and
  you can zoom in on it as on any zone. Gilneas follows the fog of war like every zone - parchment until you have been
  there: each part (the countryside - most of the land, all at once -, Gilneas City, the Greymane Wall, the islands)
  turns to colour once you have walked into it, remembered for each character.

**Dungeon and raid maps** (*Forever*)
- Click a dungeon or raid icon on the world map to open its map (Blizzard's map art that ships in the
  client, drawn by file ID - Forever has no dungeon maps of its own). Several dungeons behind one door
  (Blackrock Mountain, Scarlet Monastery, Maraudon) open their entrance map, with a portal icon per
  dungeon. Inside an instance the map opens on that instance by itself.
- A bar with World Map / back / level buttons, the name and a floor dropdown. The wheel zooms (1x-3x),
  dragging pans, right-click goes back one step.
- **Bosses**: every boss with a known position has a marker on its floor - Blizzard's raid-target skull
  in a gold ring, numbered in the game's own encounter order (per wing), optional bosses unnumbered,
  approximate ones faded with "Approximate location" in the tooltip. A boss killed while you are inside
  (the game's BOSS_KILL / ENCOUNTER_END events), or listed as killed by the instance lock the game reports
  when you enter an instance with progress, turns grey with a green check. Kills are remembered until
  the next loading screen: after a wipe and a run back the skulls show alive again (the addon cannot
  tell a reset instance from the same one). The skull button on the bar lists
  every boss of the dungeon (including the ones without a position) and turns the markers on / off.
  Click a marker to zoom in on it.
- **Entrance**: the swirl marker shows where you arrive (Blizzard's minimap dungeon / raid swirl).
  Clicking it goes to the entrance map where there is one.
- The Deeprun Tram (3 stations), the Forever instances (Ruins of Lordaeron, Excavation Site: Wetlands,
  City of Dalaran, The Hall of Thanes) with maps built from their minimap art.
- Inside an instance: the room the game names (its sub-zone text) is lit and labelled, and the bar
  names it.

**Doors on the world map** (*Forever*)
- Door icons for Forever's own instances: The Hall of Thanes (Ironforge), Ruins of Lordaeron (Tirisfal),
  Excavation Site: Wetlands (Wetlands). City of Dalaran's dungeon door (the portal at the end of the
  sewer pipe) has an icon too; its tooltip says the door is not confirmed yet. So do The Drowned City,
  Krol'dok Stronghold, Alcaz Prison, Blackmaw Hold and The Shaper's Terrace (1.9.0: unlocked in the
  game files on 1.60.1.71139), each with its own map.
- **Placeholders** for the instances Forever lists that are not in the game files yet: Manor Mistmantle,
  and the raids Hyjal Summit and Barrow Deeps. They are hollow grey icons with grey names, never a click target, and
  never push another label off the map. The tooltip gives the level range, dungeon or raid, "Not in
  the game files yet" and "Location approximate".
- **Learned doors**: when you walk into a dungeon or raid, the addon notes where you were just before
  the loading screen (and where you come out). A door is confirmed by two samples within 25 yd, or by
  one within 150 yd of a known candidate spot. A learned door turns a placeholder or an unconfirmed
  icon into a normal one, or adds an icon for an instance that has none. It
  never moves a door that is already certain. Summons, logins / reloads, dying or being a ghost, the
  dungeon finder's teleports and stale positions are ignored. Learned doors are saved for your whole
  account.
- **"You are inside"**: while you are in an instance, the world map marks that instance's *door* with
  your round player icon, pulsing, at every zoom; its tooltip starts with "You are inside <name>", and
  clicking it opens the map of the instance you are in (also behind a shared door such as Blackrock
  Mountain), on the floor the game names.

## Settings

A small round button in the map's lower right corner (the treasure-map icon) opens the settings: tick what you want
to see, pick the zoom behaviour under "Zoom". Left of it, the caves button (a mining pick) hides and shows the caves
with one click; left of that (*Forever*) the imagery button switches between the drawn map and the minimap imagery - its
picture shows the other look, and it glows while the imagery is on. The same settings are on the game's own page Esc > Options > AddOns > Endless Map (plus "Buttons
on the map", to bring hidden buttons back), and every one of them has a slash command.

| Menu item | What it does |
|---|---|
| Smooth zoom | the continuous zoom on / off (off: Blizzard's map as usual) |
| Place names | names of continents, zones, cities, flight masters |
| Dungeon and raid icons | the door icons on the world map (click one for its map) |
| Unreleased-dungeon placeholders | *Forever:* grey icons where the instances not in the game yet are expected (on by default) |
| Dungeon maps | *Forever:* dungeon and raid maps (they open by themselves inside) |
| Boss and entrance markers | *Forever:* on the dungeon maps |
| Map icons move with the map | quest and other icons follow the map while it moves |
| Follow on click | a click on your arrow or a party member's dot: the map follows them |
| M follows me | M opens the map on your character and follows you |
| Party bubbles | you and your party (in a raid: your group) in the map's top left corner: hover for their zone, click to go to them and follow them |
| Facing line | *Forever:* a dotted line out of your arrow the way you face |
| Minimap imagery | *Forever:* the map drawn from the game's own minimap pictures instead of the drawn map; unexplored land greyed (off by default) |
| Zoom readout | the zoom numbers in the map's top left corner |
| Map fades while you move | the game's own fade of the map while your character moves: untick it and the map stays solid (the game's setting, kept for your account) |
| Zoom > Wheel step | zoom per wheel notch: 1.15x, 1.3x (default), 1.5x, 2x |
| Zoom > Zoom depth | *Forever:* how far in the wheel goes, the same everywhere: world zoom 113x, 226x (default - as deep as Ironforge's own map allowed before), 339x, 565x; *retail:* how far past a zone's own map: 2x, 4x (default), 6x, 10x |
| Zoom > Flight speed | 0.5x, 1x (default), 2x, 4x |
| Zoom > City maps appear | from world zoom 10x, 14.05x (default) or 20x, or by each city's own zone |
| Zoom > Caves appear | from world zoom 20x, 30x (default) or 40x, or never |
| Zoom > M opens the map on me | at world zoom 10x, 14x (default) or 20x on your character, or off (the game's view) |
| Slash commands | prints every command to the chat |
| Reset to defaults | every setting back to its default (learned doors are kept) |
| Hide these buttons | the round buttons on the map (settings, caves, *Forever:* imagery); `/unroll button` or the Settings page brings them back |

Any other allowed value can still be typed as a command (`/unroll step 1.4`, `/unroll cityzoom 16`); the menu then
shows it as "Custom".

## Slash commands

`/endlessmap` shows the settings and this list. Every command works as `/endlessmap <command>` (that one always
works) or with the short form `/unroll`, as written below; `/emap` (1.4.0) and the old `/azerothunrolled` work too.

| Command | What it does |
|---|---|
| `/unroll on`, `/unroll off` | the smooth zoom on / off (Blizzard's map as usual when off) |
| `/unroll depth <1-10>` | how far in the wheel goes: *Forever* the same everywhere, 56.52x world zoom a step (default 4: 226x); *retail* past a zone's own map (default 4) |
| `/unroll step <1.05-2>` | zoom per wheel notch (default 1.3) |
| `/unroll portals` | the markers of the boats, zeppelins, skycutters, portals and the tram on / off (default on) |
| `/unroll speed <0.25-4>` | speed of the map's flights - a click on a zone, a party bubble, following someone through a portal (default 1) |
| `/unroll labels` / `rest` / `flight` / `towns` | place names and dungeon icons together on / off; the addon's names and icons while the map is still; flight-master names; towns and villages |
| `/unroll names` | place names on / off |
| `/unroll icons` | dungeon and raid icons on the world map on / off |
| `/unroll button` | the buttons on the map (settings, caves, *Forever:* imagery) on / off |
| `/unroll mosaic` | unexplored zone land in map style (mosaic) on / off |
| `/unroll cells` | seamless zone cells (off: land shapes only) |
| `/unroll livepins` | map icons move with the map (off: hidden while it moves) |
| `/unroll dungeons` | dungeon maps on / off (click a dungeon icon; they open inside dungeons) |
| `/unroll markers` | the group on entrance maps: the game's own widget / the addon's dots |
| `/unroll bosses` | boss and entrance markers on dungeon maps on / off |
| `/unroll doors` | list the doors: built in, placeholders, learned (with their samples) and the recorder's last decisions |
| `/unroll doors hints [on\|off]` | the placeholders on / off (default on) |
| `/unroll doors forget [id]` | clear the learned doors (all, or one instance ID) |
| `/unroll zoom` | a zoom readout on the map: the world zoom (1.00x = the whole world map) and each city in view |
| `/unroll cityzoom <N>`, `default`, `off` | the world zoom from which every city map (and Blackrock Mountain, Dalaran) shows, wherever the view is: default 14.05; off = the per-zone rule (each city at 1.5x of its own zone) |
| `/unroll follow` | a click on your arrow / a party member's dot makes the map follow them: on / off (default on) |
| `/unroll openzoom <N>`, `default`, `off` | the world zoom M opens the map at, on your character: default 14; off = the game's own view |
| `/unroll openfollow` | M also follows you: on / off (default on) |
| `/unroll window` | *Forever:* moving and sizing the map window: on / off (default on) - drag its title bar to move it, the grip at its lower right corner to size it; `/unroll window reset`: the game's place and size again |
| `/unroll bubbles` | the party bubbles in the map's top left corner: on / off (default on) |
| `/unroll facing` | *Forever:* the dotted line out of your arrow the way you face: on / off (default on) |
| `/unroll fade` | the game's fade of the map while you move: on / off (the game's own setting, on by default) |
| `/unroll imagery` | *Forever:* the minimap imagery - the map drawn from the game's minimap pictures: on / off (default off) |
| `/unroll unexplored <N>` | *Forever:* the fog of war over unexplored land, 0 - 100 percent (default 100): at 100 the drawn map's unexplored areas as before and the minimap imagery's under a solid dark grey (around 40 its grey fog of before); at 0 the drawn map shows them drawn in full, as if explored, and the imagery is in full colour - the spyglass button's slider sets it too (1.9.0) |
| `/unroll blend <N>` | *Forever:* how much of the minimap imagery shows over the drawn map, 5 - 100 percent (default 100: the imagery alone) - the imagery button's slider sets it too |
| `/unroll cavezoom <N>`, `default`, `off` | the world zoom from which caves show their tunnels: 10 to 60, default 30 (at most the zoom depth's limit: depth 1 stops the wheel at 56.5x); off = never |
| `/unroll questzoom <N>`, `default`, `off` | *Forever:* the world zoom from which every zone's quest icons show: 3 to 25, default 10 (a zone's on its own map at the latest); off = the game's own, each zone's on its own map only |
| `/unroll link` | the download link in your own chat window (only you see it) |
| `/unroll news` | what's new in this version - the window that opens by itself the first time the map opens after an update - with the download link to copy and share |
| `/unroll bug` | a bug report to copy - versions, settings, the add-on's errors - and paste in Endless Map's bug form on GitHub |
| `/unroll updates` | the line in chat when a player in your guild or group has a newer Endless Map - at once, then at each login and reload until you update: on / off (default on); hidden add-on messages tell their copies your version |
| `/unroll version` | this copy's version, the newest heard from your guild and group, the copies heard this session |
| `/unroll taint` | checks that the objective tracker's quest data is clean (for bug reports) |
| `/unroll areas` | *Forever, a test:* what the quest areas did this session - how often they were drawn while the map zoomed, and whether each time after their frame was laid out |
| `/unroll debug` | how the map layers are stacked (for bug reports) |
| `/unroll reset` | settings back to their defaults (learned doors are kept) |

## Inside instances: what is possible and what is not

**Your position inside an instance cannot be shown.** Since patch 7.1 Blizzard blocks every position
API for addons inside instances, and WoW Forever does the same - confirmed in game (The Hall of Thanes):
`UnitPosition("player")` returns nothing but the instance ID, `C_Map.GetBestMapForUnit` and
`C_Minimap.GetUiMapID` return nothing, `GetPlayerFacing` returns nothing. Blizzard's own map can only
draw you where the game data has a dungeon map with a map assignment, and Forever ships none (its UiMap
table has no dungeon maps). No addon can work around this, and estimating the position from other
signals is exactly what the block is there to prevent - so this addon does not try.

What the addon shows instead, and what each thing means:
- **The instance's map** with its bosses and entrance - where things are, not where you are.
- **The lit room**: the room the game names in its sub-zone text. Some instances name no rooms (The
  Hall of Thanes names only a few), then nothing is lit.
- **"You are inside"** on the world map marks the instance's *door*, not your position.
- **Defeated bosses** come from the game's own boss-kill events while you are inside, and from the
  instance lock the game reports when you enter an instance with progress.

## Data and where it comes from

Everything the addon draws comes from data files inside the addon (no network access, ever):
- `Data.lua` - world entrances of the classic dungeons and raids (instance map, world position, levels).
- `DungeonMaps.lua` - Blizzard's dungeon map art in this client (file IDs, floor rectangles, floor
  names), `DungeonMapsMM.lua` - the Forever instance pages built from their minimap art, the Forever
  door rows (`ns.FOREVER_DOORS`) and the placeholder / hint rows (`ns.FOREVER_DOOR_HINTS`).
- `DungeonBossData.lua` - boss and entrance markers (generated; do not edit by hand).
- `DungeonPortals.lua`, `DungeonLinks.lua`, `DetailMaps.lua`, `SubZoneRegions.lua`, `OverlayData.lua`,
  `ZoneMasks.lua` + `Masks\` - portals of the entrance maps, level links, detail levels, room shapes,
  explored-area data, zone masks.
- `Caves.lua` + `Masks\cave*` - the caves of the old world (generated; do not edit by hand).
- `MinimapData.lua` + `Media\Minimap\` + `Masks\sea_*` - the minimap imagery (*Forever*): its overview pictures
  (scaled-down composites of the client's own minimap tiles), the client tiles' file IDs, the open sea's masks and
  colour, sub-zone names (generated; do not edit by hand).

Sources, with thanks:
- **The WoW Forever client itself** (read-only): its DB2 tables (Map, UiMap, UiMapAssignment,
  UiMapArtTile, DungeonEncounter, AreaTable, AreaTrigger, JournalInstance...), the placed models and
  WMO groups of its world, its minimap tiles and its UI art. Boss names, encounter IDs and the kill
  order come from Forever's own DungeonEncounter table.
- **Boss positions**: vanilla spawn data from the MaNGOS Zero, CMaNGOS classic-db, VMaNGOS and
  AzerothCore projects, cross-checked with Blizzard's Encounter Journal tables of later clients (via
  wago.tools) and the skulls printed in the map art; Questie's NPC data; Wowhead.
- **Forever instances**: the ForeverChanges and Icy Veins guides (bosses and rooms), wowhandbook.com
  and foreverchanges.pro (door positions, used only to cross-check the client data), mobalytics'
  Forever dungeon list (level ranges), warcraft.wiki.gg (API behaviour).
- **ForeverChanges** (foreverchanges.pro): ten positions on the Forever dungeon maps - nine bosses and one
  entrance in The Hall of Thanes and Ruins of Lordaeron - follow the pins on its hand-drawn guide maps
  (cross-checked with the Icy Veins guide maps). Only the positions were taken; credit and thanks to
  ForeverChanges. Details in `NOTICE.md`.
- Blizzard's own map code (the Mainline world map of the Forever client) for how the canvas, pins and
  map changes work.

## After a client patch: checking and refreshing the data

The data was read from client builds 1.60.1.70009 to 70790 (each data file's header names its build; the ways from
70707's travel tables, the boss order and City of Dalaran's room names from the launch client 70790) and checked in
game on 1.60.1.71037 (1.8.2); the minimap imagery's pictures and sea masks were rebuilt from the minimap tiles of
1.60.1.70450 (1.3.1; the 128 px level of 1.8.2 from the same tiles). After a patch:
1. **Check that it loads**: open the map, `/unroll debug`. A Lua error names the file.
2. **New instances** (a placeholder whose map is now in the game): their `Map.db2` rows were encrypted
   in 70124. The game unlocks them by sending their key (1.60.1.71139: The Drowned City, Krol'dok
   Stronghold, Alcaz Prison, Blackmaw Hold, The Shaper's Terrace). Such an instance gets a map page
   (built from its minimap art like the other Forever instances in `DungeonMapsMM.lua`, by
   `tools/dungeonmapsmm/build_unlocked.py`), boss rows (`DungeonBossData.lua`) and a door row in
   `ns.FOREVER_DOORS`; its placeholder then disappears by itself (a hint whose instance has a door row is
   no placeholder). Walking in once near the door is enough for the addon to learn where it really is.
3. **A door moved**: the door rows are data only - one row, one icon (`c` continent, `x`/`y` world
   position as `UnitPosition` gives it, `zone` uiMap, `d` instance ID, `floor`, `note`, `conf`). Stand at
   the door and read the position with
   `/run print(UnitPosition("player"))`. `/unroll doors` also lists how far each learned door is from its
   built-in row.
4. **Bosses**: `DungeonBossData.lua` is generated from the client's DungeonEncounter table (encounter
   IDs and order) and the position research. Rebuild it when bosses are added or renamed (the table's
   header describes every field); a boss without a reliable position simply has no `f`/`u`/`v` and
   appears only in the boss list.
5. **Dungeon art**: the map art is drawn by file ID; if Blizzard replaces a file, the page shows
   nothing for that tile (no error) - re-read the UiMapArtTile rows for the new IDs.

The generator tools (DB2 readers, the boss / door table builders, the test harness that runs the real addon files
against Blizzard's map code) are kept outside the addon folder.

## Tests before this release

This release was built and checked in the offline harness of the earlier versions, which runs the addon's real
files against Blizzard's own map canvas code (Lua 5.1 limits enforced): 129 test runs of WoW Forever and Classic Era,
3,658 of their 3,745 checks passing (the rest are known and documented), among them the new ones of 1.8.2 - the zoom
depth, the coordinates, the map pin's share, the newer version heard -, plus the menu, the Settings page and the
commands (225 checks, all passing). 1.8.2 was run in game on WoW Forever 1.60.1.71037 before its upload.
Things only the game can confirm
(please report): the boss-marker art and the kill events in Forever, the placeholder spots, the City of
Dalaran door (stand at the portal at the end of the sewer pipe: `/run print(UnitPosition("player"))`
should print about 377, 525), and that the door recorder learns a door when you walk in and out.

## License / author

Copyright (C) 2026 Hadlock.
Endless Map is free software under the GNU General Public License, version 3 or (at your option) any later version
(SPDX: `GPL-3.0-or-later`); it comes WITHOUT ANY WARRANTY. The full text is in `LICENSE`; data sources and
third-party notices are in `NOTICE.md`.

By Hadlock. Blizzard's art and data belong to Blizzard Entertainment; the addon draws the files already in your
client, and carries only pictures derived from them: the minimap imagery's overview pictures (`Media\Minimap\`) and
the masks in `Masks\` (see `NOTICE.md`).
