--[[
Endless Map - MapMenu.lua (1.0.0; 1.2.0: the caves button; 1.3.0: the imagery button)

The round settings button in the lower right corner of the world map, and its menu; (1.2.0) left of it the caves button,
which turns the caves on and off; (1.3.0) left of that the imagery button, which switches between the drawn map and
the minimap imagery (MinimapLayer.lua).

  * The buttons are built like Blizzard's own round map button (the map-pin button, WorldMapTrackingPinButtonTemplate,
    Blizzard_WorldMapTemplates.xml:6-63): a 32 px button, the minimap's round background, a 20 px icon, the gold ring
    and the blue hover glow - the same four textures, so they look like their neighbours (Questie's button uses them
    too). Parent WorldMapFrame, frame strata HIGH, as every map overlay button (Blizzard_WorldMap.lua:455
    AddOverlayFrame; the templates carry frameStrata="HIGH"): above the map's pins and above the dungeon view, below the
    menus. We do NOT call AddOverlayFrame (it writes into Blizzard's overlayFrames list); the buttons are our own frames
    and follow the map with post-hooks only.
  * Place: the map's lower right corner; beside Blizzard's quest-log arrow (WorldMapSidePanelToggle, 32 px at
    BOTTOMRIGHT -2, 1 - Blizzard_WorldMap.lua:349) while that shows (the windowed map), in the corner itself when the
    map is maximized (the arrow hides, QuestLogOwnerMixin.lua:145-151). The other corners are taken: top left the
    floor dropdown and the map-pin button, top right Questie, bottom left the coordinates. The caves button sits left
    of the settings button, as far from it as the settings button from the arrow.
  * The menu is Blizzard's menu system (Blizzard_Menu): the button is a DropdownButton (DropdownButton.xml, as the
    map's own filter button and this addon's floor picker in Dungeon.lua), its menu opens upwards from the button.
    Without it (an older client): a plain button that prints the command list.
  * The caves button: a click turns the caves off (Options.lua caveZoom: false) or on again at the zoom they had
    (caveZoomWas; the default when that is none the setting takes); its icon, a mining pick, greyed while they are off.
    It shows the setting however that changes - the menu, /unroll cavezoom, a reset: each ends in ZoomReadout:Apply,
    which it follows. Gnomeregan, Maraudon, the Scarlet Monastery and the Timbermaw Hold tunnels show with the city
    maps, not with the caves.
  * (1.3.0) The imagery button, as Google Maps' layer button: its picture is a live preview of the OTHER look under the
    view's centre - the minimap there while the drawn map shows, the drawn map while the imagery shows (MinimapLayer.lua
    sets it, at rest) - and it wears the map-pin button's own toggled glow (UI-Minimap-ZoomButton-Toggle) while the
    imagery is on. A click switches (Options.lua imagery). WoW Forever only: elsewhere it hides.
  * (1.8.0) The blend slider - the author: "a way to blend both map types, maybe this becomes a slider, with 100% 1 way
    being map style 1 and 100% the other way is map style 2, so you click the button, and it brings up a vertical slider
    ... i still want to quick change the styles". As a volume control: the cursor resting on the imagery button (SL_SHOW)
    brings up a vertical slider above it - the minimap imagery at its top, the drawn map at its foot, the share between.
    A press or a drag on it and the mouse wheel over it or the button set the share (Options.lua imageryBlend, 5 - 100
    percent, the imagery on; at the foot the imagery off, its share as before the drag); a click on the button still
    switches between the two at once, the imagery back at its share. It goes once the cursor has left both (SL_HIDE), with
    the map, with the buttons. The hover text moves left of it.
  * (1.9.0-beta14) The unexplored button, left of the imagery button - the author: "a way for the player to varry the
    level of the transparency on not explored areas ... a new button with a slider, simalar to how our other one works, 1
    slider for both non explored overlays". Its slider, as the blend's (one BuildSlider for both), sets the fog of war's
    opacity over unexplored land (Options.lua unexplored, 0 - 100 percent) - the author on the first take: "the
    transparency does not work for unexplored ... it isnt 100% at 100%"; then: at 0 "Reveal the real map", at 100 "Solid
    dark grey fog". At its top the drawn map's unexplored areas as before (their art not drawn) and the imagery's under a
    flat dark grey (MinimapLayer.lua FOG_GREY); at 40 the imagery's fog of 1.8; at its foot the unexplored areas' own art
    drawn as if explored (Render.lua BuildPieces) and the imagery in full colour. A click clears the fog (0) or brings it
    back at the share it had; its icon, a spyglass, greyed at 0. WoW Forever only (the mosaic and the imagery are).
  * Every item goes through ns.Options (Options.lua), quietly: the tick (the icon) is the answer. Nothing here is
    protected, nothing touches a Blizzard frame, GameTooltip stays untouched (the hover text is an addon frame, as
    Dungeon.lua's).

/unroll button shows / hides the buttons (Options.lua: mapButton).
]]
local ADDON, ns = ...
if ns.inert then return end -- (1.3.1: another copy of the add-on runs - OneCopy.lua)

local M = {}
ns.MapMenu = M

local TITLE = ns.TITLE or "Endless Map" -- (Options.lua)
local SIZE = 32
-- ((1.9.0-beta1) the no-writes view's level of the buttons, in the strata above the map's: over Questie's icons (2016 -
-- ~2100) and our map pin and arrow (9440, 9450); at most 9499, as Blizzard's menu opens at its owner's level + 501 and a
-- frame's level ends at 10000)
local BUTTON_LEVEL = 9460
local BESIDE_X, CORNER_X, BOTTOM_Y = -36, -3, 1 -- BOTTOMRIGHT offsets: left of the quest-log arrow / in the corner
local CAVES_X = -2 -- (1.2.0) the caves button's right edge from the settings button's left: the gap left of the arrow
-- (all six files are in this client: fileDataIDs 136467, 136430, 136477, 134269, 136248, 130924; the icons are the
-- classic map item icon and the mining profession's pick; the first three are the textures of Blizzard's own map-pin
-- button)
local ART_BG = "Interface\\Minimap\\UI-Minimap-Background"
local ART_RING = "Interface\\Minimap\\MiniMap-TrackingBorder"
local ART_GLOW = "Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight"
local ART_ICON = "Interface\\Icons\\INV_Misc_Map_01"
local ART_CAVES = "Interface\\Icons\\Trade_Mining"
local ART_UNEXPLORED = "Interface\\Icons\\INV_Misc_Spyglass_03" -- ((1.9.0-beta14) fileDataID 134442, in this client)
local ART_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local ART_TOGGLE = "Interface\\Minimap\\UI-Minimap-ZoomButton-Toggle" -- (1.3.0: the map-pin button's ActiveTexture, Blizzard_WorldMapTemplates.xml:49-55)

-- The menu, top to bottom.
local TOGGLES = { "enabled", "leaveMap", "placeNames", "dungeonIcons", "doorHints", "dungeons", "bosses", "livePins", "follow", "openFollow", "bubbles", "facingLine", "imagery", "zoomReadout", "mapWindow", "mapFade" } -- (1.3.0: + bubbles, imagery; 1.7.0: + mapWindow; 1.8.2: + mapFade; 1.9.0-beta1: + leaveMap)
local ZOOM = { "zoomStep", "maxZoom", "flySpeed", "cityZoom", "caveZoom", "questZoom", "openZoom" } -- (1.6.0: + questZoom)

local S = {} -- button, icon, caves, cavesIcon, layer, layerIcon, layerGlow, tip, tipText, dropdown (true: Blizzard's menu)

local function Version()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    if not get then return "" end
    local ok, v = pcall(get, ADDON, "Version")
    return (ok and type(v) == "string") and v or ""
end

function M:Title()
    local v = Version()
    return v ~= "" and (TITLE .. " " .. v) or TITLE
end

---------------------------------------------------------------------------
-- The menu
---------------------------------------------------------------------------
local function IsOn(key) return ns.Options:Get(key) == true end
local function Flip(key) ns.Options:Toggle(key, true) end
local function StayOpen(e)
    if e and e.SetResponse and MenuResponse and MenuResponse.Refresh then e:SetResponse(MenuResponse.Refresh) end
end

local function AddToggle(root, key)
    local s = ns.Options:Spec(key)
    if not (s and root.CreateCheckbox) or (s.avail and not s.avail()) then return end -- (1.3.0: avail - imagery)
    local e = root:CreateCheckbox(s.label, IsOn, Flip, key)
    if e and s.needs and e.SetEnabled then
        e:SetEnabled(function() return ns.Options:Usable(key) end)
    end
end

-- "Normal (1.3x, default)" / "By each city's zone (default)" / "Custom (1.41x)"
local function ValueText(s, value, name, isDefault)
    -- ((1.8.2) s.show: the value in the words a setting shows it in - the zoom depth as the zoom it stops at)
    local num = (type(value) == "number") and (s.show and s.show(value) or (("%g"):format(value) .. (s.unit or ""))) or nil
    if num and isDefault then return ("%s (%s, default)"):format(name, num) end
    if num then return ("%s (%s)"):format(name, num) end
    return isDefault and (name .. " (default)") or name
end

local function IsValue(pick) return ns.Options:Get(pick.key) == pick.value end
local function SetValue(pick) ns.Options:Set(pick.key, pick.value, true) end

local function AddChoices(parent, key)
    local O = ns.Options
    local s = O:Spec(key)
    if not (s and s.presets and parent.CreateButton) or (s.avail and not s.avail()) then return end -- (1.4.0: avail - retail)
    local sub = parent:CreateButton(s.label)
    if not (sub and sub.CreateRadio) then return end
    local cur, def, found = O:Get(key), O:Default(key), false
    for _, p in ipairs(s.presets) do
        if p[1] == cur then found = true end
        StayOpen(sub:CreateRadio(ValueText(s, p[1], p[2], p[1] == def), IsValue, SetValue, { key = key, value = p[1] }))
    end
    -- (a value typed as a slash command that is none of the presets: shown, so the menu never lies about it)
    if not found and cur ~= nil then
        StayOpen(sub:CreateRadio(ValueText(s, cur, "Custom", false), IsValue, SetValue, { key = key, value = cur }))
    end
end

-- (Core.lua's command handler with no command: the settings in one line and every command)
local function PrintCommands()
    if ns.RunCommand then ns.RunCommand("") end
end

function M.Generator(_, root)
    local O = ns.Options
    if not (O and root and ns.db) then return end
    if root.SetTag then root:SetTag(ns.FLAVOR == "retail" and "MENU_ENDLESS_MAP" or "MENU_AZEROTH_UNROLLED") end -- ((1.4.0-beta4) the name by the game)
    if root.CreateTitle then root:CreateTitle(M:Title()) end
    for _, key in ipairs(TOGGLES) do AddToggle(root, key) end
    if root.CreateDivider then root:CreateDivider() end
    local zoom = root.CreateButton and root:CreateButton("Zoom")
    if zoom and zoom.CreateButton then
        for _, key in ipairs(ZOOM) do AddChoices(zoom, key) end
    end
    -- ((1.9.3-beta2, Compat.lua) other add-ons that do one of the map's jobs: shown only when one is found)
    if ns.Compat then ns.Compat.Menu(root) end
    if root.CreateDivider then root:CreateDivider() end
    if root.CreateButton then
        root:CreateButton("Slash commands", PrintCommands)
        -- (1.6.1, Share.lua) what's new - with the link to share and a bug report - and a bug report; nothing is sent from
        -- the game
        if ns.Share then
            root:CreateButton("What's new", function() ns.Share:ShowNews(false) end)
            root:CreateButton("Report a bug", function() ns.Share:ShowReport() end)
        end
        -- ((1.7.0, MapWindow.lua) the map window's own reset: the game's place and size)
        if ns.MapWindow and ns.MapWindow:Supported() then
            root:CreateButton("Reset the map window", function() ns.MapWindow:Reset() end)
        end
        root:CreateButton("Reset to defaults", function() O:Reset() end)
        root:CreateButton("Hide these buttons", function() O:Set("mapButton", false) end)
    end
end

---------------------------------------------------------------------------
-- The caves button (1.2.0)
---------------------------------------------------------------------------
local function CavesOn() return ns.Options:Get("caveZoom") ~= false end

local function ToggleCaves()
    local O, db = ns.Options, ns.db
    if not (O and db) then return end
    local z = O:Get("caveZoom")
    if z then
        db.caveZoomWas = z
        O:Set("caveZoom", false, true)
    elseif not O:Set("caveZoom", db.caveZoomWas, true) then
        O:Set("caveZoom", O:Default("caveZoom"), true)
    end
end

-- Its icon: the pick in colour while the caves show, greyed while they are off.
local function UpdateCaves()
    local icon = S.cavesIcon
    if not (icon and ns.Options and ns.db) then return end
    local on = CavesOn()
    icon:SetDesaturated(not on)
    if on then icon:SetVertexColor(1, 1, 1) else icon:SetVertexColor(0.6, 0.6, 0.6) end
end

local function CavesTip()
    return CavesOn() and "Caves on the map - click to hide them" or "Caves hidden - click to show them"
end

---------------------------------------------------------------------------
-- The imagery button (1.3.0)
---------------------------------------------------------------------------
local function ImageryOn() return ns.Options:Get("imagery") == true end

-- (1.8.0) the imagery's share now: 0 the drawn map alone, 1 the imagery alone (MinimapLayer:Share's)
local function Blend()
    if not ImageryOn() then return 0 end
    local b = tonumber(ns.Options:Get("imageryBlend")) or 100
    return math.max(0.05, math.min(1, b / 100))
end

local function LayerTip()
    local b = Blend()
    if b <= 0 then return "Drawn map - click for the minimap imagery" end
    if b >= 1 then return "Minimap imagery - click for the drawn map" end
    return ("Minimap imagery at %d%% - click for the drawn map"):format(math.floor(b * 100 + 0.5))
end

-- Its picture (MinimapLayer.lua): file and texcoords (a part of a map tile or of a composite), or colour {r, g, b}
-- (the sea).
function M:SetLayerPicture(file, rgb, l, r, t, b)
    local icon = S.layerIcon
    if not icon then return end
    if file then
        icon:SetTexture(file)
        icon:SetTexCoord(l or 0, r or 1, t or 0, b or 1)
    elseif rgb then
        icon:SetColorTexture(rgb[1], rgb[2], rgb[3], 1)
    end
end

-- (1.8.0) the sliders (BuildSlider below; (1.9.0-beta14) two - the imagery button's blend, the unexplored button's share)
local SL_W, SL_H = 48, 170          -- a slider's panel
local SL_TRACK, SL_TOP = 108, 36    -- its track's length, the track's top from the panel's top
local SL_SHOW, SL_HIDE = 0.2, 0.4   -- seconds: the cursor on the button before it comes, off both before it goes
local SL_WHEEL = 0.1                -- a notch of the wheel: 10 percent
-- slider sl's thumb, fill and number at its value now (sl.get: 0 .. 1)
local function UpdateSlider(sl)
    if not (sl and sl.panel) then return end
    local v = sl.get()
    local y = v * SL_TRACK
    sl.fill:SetHeight(math.max(1, y))
    sl.fill:SetShown(y >= 1)
    sl.thumb:ClearAllPoints()
    sl.thumb:SetPoint("CENTER", sl.track, "BOTTOM", 0, y)
    sl.value:SetText(sl.text(v))
end
local function Pct(v) return ("%d%%"):format(math.floor(v * 100 + 0.5)) end

-- The glow while the imagery is on, and the picture again (the other look changed).
function M:UpdateLayer()
    local g = S.layerGlow
    if not (g and ns.Options and ns.db) then return end
    local on = ImageryOn()
    if g:IsShown() ~= on then g:SetShown(on) end
    if ns.MinimapLayer then ns.MinimapLayer:RefreshPreview(true) end
    UpdateSlider(S.blend) -- (1.8.0)
end

---------------------------------------------------------------------------
-- (1.9.0-beta14) The unexplored button (see the header)
---------------------------------------------------------------------------
-- the fog's opacity now, 0 .. 1 (Options.lua unexplored)
local function Unexplored()
    local v = tonumber(ns.Options:Get("unexplored")) or 100
    return math.max(0, math.min(1, v / 100))
end

-- (1.8.0) A share v: below 5 percent - the foot - the imagery off (its share kept); else that share, the imagery on.
local function SetBlend(v)
    local O = ns.Options
    if not (O and ns.db) then return end
    if v < 0.05 then
        if ImageryOn() then O:Set("imagery", false, true) end
    else
        local pct = math.floor(v * 100 + 0.5)
        if O:Get("imageryBlend") ~= pct then O:Set("imageryBlend", pct, true) end
        if not ImageryOn() then O:Set("imagery", true, true) end
    end
end

local function UnexploredTip()
    local v = Unexplored()
    if v <= 0 then return "Fog of war cleared - click to bring it back" end
    if v >= 1 then return "Fog of war over unexplored land - click to clear it" end
    return ("Fog of war at %s - click to clear it"):format(Pct(v))
end

-- a share v: that percentage (0 the foot)
local function UnexploredTo(v)
    local O = ns.Options
    if not (O and ns.db) then return end
    local pct = math.floor(math.max(0, math.min(1, v)) * 100 + 0.5)
    if O:Get("unexplored") ~= pct then O:Set("unexplored", pct, true) end
end

-- the click: the fog cleared (its share kept), or back at the share it had
local function ToggleUnexplored()
    local db = ns.db
    if not (ns.Options and db) then return end
    local v = tonumber(ns.Options:Get("unexplored")) or 100
    if v > 0 then
        db.unexploredWas = v
        UnexploredTo(0)
    else
        local was = tonumber(db.unexploredWas)
        UnexploredTo((was and was > 0) and was / 100 or 1)
    end
end

-- the icon greyed at 0, the slider at the share (Options.lua's apply, the button's own changes)
function M:UpdateUnexplored()
    local icon = S.unexploredIcon
    if not (icon and ns.Options and ns.db) then return end
    local on = Unexplored() > 0
    icon:SetDesaturated(not on)
    if on then icon:SetVertexColor(1, 1, 1) else icon:SetVertexColor(0.6, 0.6, 0.6) end
    UpdateSlider(S.unexploredSlider)
end

---------------------------------------------------------------------------
-- The hover text (an addon frame: GameTooltip stays untouched, as Dungeon.lua's tooltip)
---------------------------------------------------------------------------
-- (beside: a frame the text goes left of - (1.8.0) the blend slider - instead of over owner)
local function ShowTip(owner, text, beside)
    if owner.IsMenuOpen and owner:IsMenuOpen() then return end
    local f = S.tip
    if not f then
        f = CreateFrame("Frame", nil, UIParent)
        if f.SetFrameStrata then f:SetFrameStrata("TOOLTIP") end
        if f.SetClampedToScreen then f:SetClampedToScreen(true) end
        local edge = f:CreateTexture(nil, "BACKGROUND", nil, -8)
        edge:SetAllPoints(f)
        edge:SetColorTexture(0.62, 0.5, 0.26, 0.9)
        local bg = f:CreateTexture(nil, "BACKGROUND", nil, -7)
        bg:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
        bg:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
        bg:SetColorTexture(0.04, 0.035, 0.03, 0.94)
        local fs = f:CreateFontString(nil, "OVERLAY")
        fs:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 12, "")
        fs:SetTextColor(1, 0.82, 0)
        fs:SetPoint("CENTER", f, "CENTER", 0, 0)
        S.tip, S.tipText = f, fs
    end
    S.tipText:SetText(text)
    local w = S.tipText:GetStringWidth()
    if type(w) ~= "number" or w <= 0 then w = 150 end
    f:SetSize(w + 16, 12 + 14)
    f:ClearAllPoints()
    if beside then
        f:SetPoint("BOTTOMRIGHT", beside, "BOTTOMLEFT", -2, 0)
    else
        f:SetPoint("BOTTOMRIGHT", owner, "TOPRIGHT", 0, 2)
    end
    f:Show()
end

local function HideTip()
    if S.tip then S.tip:Hide() end
end

---------------------------------------------------------------------------
-- (1.8.0) The blend slider (see the header); ((1.9.0-beta14) any button's: BuildSlider takes what it sets - sl.get / sl.set
-- 0 .. 1, sl.text the number, sl.tip its button's hover text, sl.start / sl.release a drag's start and end, sl.top /
-- sl.foot the words at its ends, sl.rgb the fill's colour - the imagery button's blend and the unexplored button's share)
---------------------------------------------------------------------------
local function SliderOpen(sl) return sl ~= nil and sl.panel ~= nil and sl.panel:IsShown() end
-- its button's hover text - left of the slider while that shows
local function SliderTip(sl)
    if sl and sl.owner then ShowTip(sl.owner, sl.tip(), SliderOpen(sl) and sl.panel or nil) end
end

local function SliderSet(sl, v)
    if not (ns.Options and ns.db) then return end
    sl.set(math.max(0, math.min(1, v)))
    UpdateSlider(sl)
    if S.tip and S.tip:IsShown() then SliderTip(sl) end
end

-- The value under the cursor on its track (nil: no track yet)
local function SliderAtCursor(sl)
    local track = sl.track
    local b, t = track:GetBottom(), track:GetTop()
    if not (b and t) or t <= b then return nil end
    local _, cy = GetCursorPosition()
    return (cy / track:GetEffectiveScale() - b) / (t - b)
end

-- A drag ends (sl.release: what the drag's start kept - the blend's share before it)
local function SliderRelease(sl)
    if not sl.drag then return end
    local from = sl.drag
    sl.drag = nil
    if sl.release then sl.release(from) end
    UpdateSlider(sl)
end

-- Each frame while the cursor is on the button or the slider, or the slider shows: it comes after SL_SHOW on the button,
-- follows a drag, goes SL_HIDE after the cursor has left both
local function SliderDrive(sl)
    local l, p = sl.owner, sl.panel
    if not (l and p) then return end
    local now = GetTime()
    if sl.drag then
        local v = SliderAtCursor(sl)
        if v and math.abs(v - (sl.last or -1)) >= 0.005 then
            sl.last = v
            SliderSet(sl, v)
        end
    end
    local over = sl.drag or (l:IsVisible() and l:IsMouseOver()) or (p:IsShown() and p:IsMouseOver())
    if over then
        sl.off = nil
        sl.over = sl.over or now
        if not p:IsShown() and l:IsVisible() and now - sl.over >= SL_SHOW then
            p:Show()
            UpdateSlider(sl)
            if S.tip and S.tip:IsShown() then SliderTip(sl) end
        end
    else
        sl.over = nil
        sl.off = sl.off or now
        if p:IsShown() and now - sl.off >= SL_HIDE then p:Hide() end
        if not p:IsShown() then sl.driver:Hide() end -- (till the cursor is on the button again)
    end
end

-- The slider above button l (spec: see the section's head); the cursor resting on l brings it, the wheel over l sets
-- it as over the slider. Returns sl.
local function BuildSlider(map, l, sl)
    sl.owner = l
    local p = CreateFrame("Frame", nil, map)
    p:SetSize(SL_W, SL_H)
    p:SetPoint("BOTTOM", l, "TOP", 0, 2)
    if p.SetFrameStrata then p:SetFrameStrata("HIGH") end
    if p.SetFixedFrameStrata then p:SetFixedFrameStrata(true) end
    p:SetFrameLevel(l:GetFrameLevel() + 5)
    if ns.NoWrites then ns.NoWrites.Lift(p, BUTTON_LEVEL + 5) end -- (over its button there too)
    p:EnableMouse(true)
    p:EnableMouseWheel(true)
    -- (the hover text's look)
    local edge = p:CreateTexture(nil, "BACKGROUND", nil, -8)
    edge:SetAllPoints(p)
    edge:SetColorTexture(0.62, 0.5, 0.26, 0.9)
    local bg = p:CreateTexture(nil, "BACKGROUND", nil, -7)
    bg:SetPoint("TOPLEFT", p, "TOPLEFT", 1, -1)
    bg:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -1, 1)
    bg:SetColorTexture(0.04, 0.035, 0.03, 0.94)
    local function Text(r, g, b)
        local fs = p:CreateFontString(nil, "OVERLAY")
        fs:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 10, "")
        fs:SetTextColor(r, g, b)
        return fs
    end
    local top = Text(1, 0.82, 0)
    top:SetPoint("TOP", p, "TOP", 0, -6)
    top:SetText(sl.top)
    local val = Text(1, 1, 1)
    val:SetPoint("TOP", top, "BOTTOM", 0, -3)
    local foot = Text(1, 0.82, 0)
    foot:SetPoint("BOTTOM", p, "BOTTOM", 0, 7)
    foot:SetText(sl.foot)
    local track = p:CreateTexture(nil, "ARTWORK")
    track:SetSize(6, SL_TRACK)
    track:SetPoint("TOP", p, "TOP", 0, -SL_TOP)
    track:SetColorTexture(0.24, 0.21, 0.17, 1)
    local fill = p:CreateTexture(nil, "ARTWORK", nil, 1)
    fill:SetWidth(6)
    fill:SetPoint("BOTTOM", track, "BOTTOM", 0, 0)
    fill:SetColorTexture(sl.rgb[1], sl.rgb[2], sl.rgb[3], 1)
    local thumb = p:CreateTexture(nil, "OVERLAY", nil, 1)
    thumb:SetSize(24, 10)
    thumb:SetColorTexture(0.09, 0.07, 0.04, 1)
    local knob = p:CreateTexture(nil, "OVERLAY", nil, 2)
    knob:SetPoint("TOPLEFT", thumb, "TOPLEFT", 1, -1)
    knob:SetPoint("BOTTOMRIGHT", thumb, "BOTTOMRIGHT", -1, 1)
    knob:SetColorTexture(1, 0.82, 0.25, 1)
    sl.panel, sl.track, sl.fill, sl.thumb, sl.value = p, track, fill, thumb, val

    p:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" then return end
        sl.drag = (sl.start and sl.start()) or true
        sl.last = nil
        sl.driver:Show()
        local v = SliderAtCursor(sl)
        if v then
            sl.last = v
            SliderSet(sl, v)
        end
    end)
    p:SetScript("OnMouseUp", function(_, button) if button == "LeftButton" then SliderRelease(sl) end end)
    p:SetScript("OnMouseWheel", function(_, delta) SliderSet(sl, sl.get() + delta * SL_WHEEL) end)
    p:SetScript("OnHide", function() SliderRelease(sl) end)
    p:Hide()

    local d = CreateFrame("Frame", nil, map)
    d:SetScript("OnUpdate", function() SliderDrive(sl) end)
    d:Hide()
    sl.driver = d
    -- (the map closed: the sliders with it - not back by themselves at the next opening; one hook of the map for them all)
    S.sliders = S.sliders or {}
    S.sliders[#S.sliders + 1] = sl
    if #S.sliders == 1 then
        map:HookScript("OnHide", function()
            for _, x in ipairs(S.sliders) do
                x.panel:Hide()
                x.driver:Hide()
                x.over, x.off = nil, nil
            end
        end)
    end
    -- its button: the hover text, the slider coming; the wheel
    l:SetScript("OnEnter", function()
        SliderTip(sl)
        sl.off = nil
        d:Show()
    end)
    l:EnableMouseWheel(true)
    l:SetScript("OnMouseWheel", function(_, delta) SliderSet(sl, sl.get() + delta * SL_WHEEL) end)
    return sl
end

---------------------------------------------------------------------------
-- The buttons
---------------------------------------------------------------------------
local function Press(b, icon, down)
    icon:ClearAllPoints()
    -- (as the map-pin button moves its icon while pressed: Blizzard_WorldMapTemplates.lua:413-423)
    if down then icon:SetPoint("TOPLEFT", b, "TOPLEFT", 8, -8) else icon:SetPoint("TOPLEFT", b, "TOPLEFT", 7, -6) end
end

local function Place()
    local b, map = S.button, WorldMapFrame
    if not (b and map and map.ScrollContainer) then return end
    local arrow = map.SidePanelToggle
    local beside = arrow and arrow.IsShown and arrow:IsShown()
    b:ClearAllPoints()
    b:SetPoint("BOTTOMRIGHT", map.ScrollContainer, "BOTTOMRIGHT", beside and BESIDE_X or CORNER_X, BOTTOM_Y)
end

-- Button b as Blizzard's round map button (see the header) with icon art, and its hover text tip(); the icon texture.
local function Dress(b, art, tip)
    b:SetSize(SIZE, SIZE)
    if b.SetFrameStrata then b:SetFrameStrata("HIGH") end
    -- (it stays HIGH when the map frame's own strata is set: Blizzard_WorldMap.lua:388-391; SimpleFrameAPIDocumentation.lua:1259)
    if b.SetFixedFrameStrata then b:SetFixedFrameStrata(true) end

    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture(ART_BG)
    bg:SetSize(25, 25)
    bg:SetPoint("TOPLEFT", b, "TOPLEFT", 3, -4)

    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(art)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) -- (without the item icon's own border)
    icon:SetSize(20, 20)
    Press(b, icon, false)
    if b.CreateMaskTexture then
        -- (round, so the square item icon never shows a corner past the ring, also while pressed; Blizzard cuts round
        -- icons with this file, Blizzard_AccountStoreCategoryList.xml:27. Wrap mode CLAMP as Render.lua's masks, the mode
        -- tested in this client: the mask covers exactly the icon, so nothing outside it is ever sampled)
        local mask = b:CreateMaskTexture()
        mask:SetTexture(ART_MASK, "CLAMP", "CLAMP")
        mask:SetAllPoints(icon)
        icon:AddMaskTexture(mask)
    end

    local ring = b:CreateTexture(nil, "OVERLAY", nil, 1)
    ring:SetTexture(ART_RING)
    ring:SetSize(54, 54)
    ring:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)

    if b.SetHighlightTexture then b:SetHighlightTexture(ART_GLOW, "ADD") end

    b:SetScript("OnEnter", function() ShowTip(b, tip()) end)
    b:SetScript("OnLeave", HideTip)
    b:SetScript("OnMouseDown", function() Press(b, icon, true) HideTip() end)
    b:SetScript("OnMouseUp", function() Press(b, icon, false) end)
    b:SetScript("OnHide", function() Press(b, icon, false) HideTip() end)
    return icon
end

local function Build()
    local map = WorldMapFrame
    if S.button or not (map and map.ScrollContainer and ns.db) then return end

    -- Blizzard's dropdown button (its click opens and closes the menu), else a plain button.
    local ok, b = pcall(CreateFrame, "DropdownButton", nil, map)
    if ok and b and b.SetupMenu and b.GenerateMenu then
        S.dropdown = true
    else
        if ok and b and b.Hide then b:Hide() end
        b = CreateFrame("Button", nil, map)
    end
    S.button = b
    S.icon = Dress(b, ART_ICON, function() return TITLE .. " - settings" end)
    -- ((1.9.0-beta1) the no-writes view: the buttons over other add-ons' icons - NoWrites.lua THE STRATA; their level
    -- above Questie's fixed ones, which a press there would otherwise reach first; the old way: as they were)
    if ns.NoWrites then ns.NoWrites.Lift(b, BUTTON_LEVEL) end

    if S.dropdown then
        if b.SetMenuAnchor and AnchorUtil and AnchorUtil.CreateAnchor then
            b:SetMenuAnchor(AnchorUtil.CreateAnchor("BOTTOMRIGHT", b, "TOPRIGHT", 0, 0)) -- (upwards: the button is at the map's bottom)
        end
        b:SetupMenu(M.Generator)
    else
        b:SetScript("OnClick", function(self)
            if MenuUtil and MenuUtil.CreateContextMenu then
                MenuUtil.CreateContextMenu(self, M.Generator)
            else
                PrintCommands()
            end
        end)
    end

    -- (1.2.0) the caves button, left of it (and placed with it)
    local c = CreateFrame("Button", nil, map)
    S.caves = c
    S.cavesIcon = Dress(c, ART_CAVES, CavesTip)
    if ns.NoWrites then ns.NoWrites.Lift(c, BUTTON_LEVEL) end
    c:SetPoint("BOTTOMRIGHT", b, "BOTTOMLEFT", CAVES_X, 0)
    c:SetScript("OnClick", function()
        ToggleCaves()
        ShowTip(c, CavesTip())
    end)
    if ns.ZoomReadout then hooksecurefunc(ns.ZoomReadout, "Apply", UpdateCaves) end
    UpdateCaves()

    -- (1.3.0) the imagery button, left of the caves button; its toggled glow over the ring (as the map-pin button's)
    local l = CreateFrame("Button", nil, map)
    S.layer = l
    S.layerIcon = Dress(l, ART_ICON, LayerTip)
    if ns.NoWrites then ns.NoWrites.Lift(l, BUTTON_LEVEL) end
    l:SetPoint("BOTTOMRIGHT", c, "BOTTOMLEFT", CAVES_X, 0)
    local g = l:CreateTexture(nil, "OVERLAY", nil, 2)
    g:SetTexture(ART_TOGGLE)
    if g.SetBlendMode then g:SetBlendMode("ADD") end
    g:SetSize(37, 37)
    g:SetPoint("TOPLEFT", l, "TOPLEFT", -2, 1)
    g:Hide()
    S.layerGlow = g
    -- (1.8.0) the blend slider above it: the cursor resting on the button brings it, the wheel over the button sets the
    -- share as over the slider, a click still switches the two looks at once; a drag to the foot: the imagery off, its share
    -- as before the drag (the button's click brings the imagery back at it)
    S.blend = BuildSlider(map, l, { top = "Imagery", foot = "Drawn", rgb = { 0.52, 0.74, 0.42 }, -- (terrain green)
        get = Blend, set = SetBlend, tip = LayerTip,
        text = function(v) return v <= 0 and "off" or Pct(v) end,
        start = function() return tonumber(ns.Options:Get("imageryBlend")) or 100 end,
        release = function(from)
            if not ImageryOn() and type(from) == "number" and ns.Options:Get("imageryBlend") ~= from then
                ns.Options:Set("imageryBlend", from, true)
            end
        end })
    l:SetScript("OnClick", function()
        ns.Options:Toggle("imagery", true)
        UpdateSlider(S.blend)
        SliderTip(S.blend)
    end)
    -- (tests, M:BlendSlider)
    S.slider, S.sliderTrack, S.sliderThumb, S.sliderValue, S.sliderDriver = S.blend.panel, S.blend.track, S.blend.thumb, S.blend.value, S.blend.driver

    -- ((1.9.0-beta14) the unexplored button, left of the imagery button, its slider above it)
    local u = CreateFrame("Button", nil, map)
    S.unexplored = u
    S.unexploredIcon = Dress(u, ART_UNEXPLORED, UnexploredTip)
    if ns.NoWrites then ns.NoWrites.Lift(u, BUTTON_LEVEL) end
    u:SetPoint("BOTTOMRIGHT", l, "BOTTOMLEFT", CAVES_X, 0)
    S.unexploredSlider = BuildSlider(map, u, { top = "Fog", foot = "Clear", rgb = { 0.72, 0.64, 0.5 }, -- (parchment)
        get = Unexplored, set = UnexploredTo, tip = UnexploredTip, text = Pct })
    u:SetScript("OnClick", function()
        ToggleUnexplored()
        M:UpdateUnexplored()
        SliderTip(S.unexploredSlider)
    end)
    M:UpdateUnexplored()

    -- The quest-log arrow comes and goes with the map's display state (QuestLogOwnerMixin:SetDisplayState).
    if map.SetDisplayState then hooksecurefunc(map, "SetDisplayState", Place) end
    map:HookScript("OnShow", Place)
    Place()
end

-- The setting -> the buttons (Options.lua calls this after /unroll button and after a reset).
function M:Apply()
    Build()
    local b, c, l, u = S.button, S.caves, S.layer, S.unexplored
    if not b then return end
    -- ((1.6.4) the Gamepad UI on: the map is the game's - Core.lua standby; its controller cursor would land on them)
    if ns.db.mapButton ~= false and not (ns.Standby and ns.Standby()) then
        Place()
        b:Show()
        c:SetShown(ns.FLAVOR ~= "retail" or ns.RetailCaves ~= nil) -- (1.4.0: no caves on retail; 1.4.0-beta3: RetailCaves.lua's)
        l:SetShown(ns.MinimapLayer ~= nil and ns.MinimapLayer:Supported()) -- (1.3.0: WoW Forever only)
        -- ((1.9.0-beta14) WoW Forever only, as the imagery and the mosaic; left of the imagery button, or of the caves button
        -- where that one is not)
        u:ClearAllPoints()
        u:SetPoint("BOTTOMRIGHT", l:IsShown() and l or c, "BOTTOMLEFT", CAVES_X, 0)
        u:SetShown(ns.FLAVOR == "forever")
    else
        -- (an open menu closes by itself: Blizzard's menu follows its owner, Menu.lua:2504-2510)
        b:Hide()
        c:Hide()
        l:Hide()
        u:Hide()
    end
    if S.slider and not l:IsShown() then S.slider:Hide() end -- ((1.8.0) the blend slider goes with its button)
    if S.unexploredSlider and not u:IsShown() then S.unexploredSlider.panel:Hide() end
    M:UpdateLayer()
    M:UpdateUnexplored()
end

function M:Button() return S.button end
function M:CavesButton() return S.caves end
function M:LayerButton() return S.layer, S.layerIcon, S.layerGlow end -- (1.3.0)
-- (1.8.0, tests) the blend slider: its panel, track, thumb, number, and the frame that drives it
function M:BlendSlider() return S.slider, S.sliderTrack, S.sliderThumb, S.sliderValue, S.sliderDriver end
function M:UsesBlizzardMenu() return S.dropdown == true end
-- ((1.9.0-beta14, tests) the unexplored button, its icon, its slider: panel, track, thumb, number, driver)
function M:UnexploredButton() return S.unexplored, S.unexploredIcon end
function M:UnexploredSlider()
    local sl = S.unexploredSlider
    if not sl then return end
    return sl.panel, sl.track, sl.thumb, sl.value, sl.driver
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function(_, event, name)
    -- (never before the login, as Core.lua's Setup)
    if event == "PLAYER_LOGIN" or (name == "Blizzard_WorldMap" and IsLoggedIn and IsLoggedIn()) then M:Apply() end
end)
