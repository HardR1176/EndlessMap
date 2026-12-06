local _, ns = ...
if ns.inert then return end -- (1.3.1: another copy of the add-on runs - OneCopy.lua)

--[[
Endless Map - QuestAreas.lua (1.9.0-beta4): the game's quest areas - the shaded "kill them here / find it here" regions
of a quest's objectives - in the no-writes view (docs/no-writes-view.md, WoW Forever).

Why. The author's 1.9.0-beta2 and beta3 tests: "also missing all the quest info on the map, where to kill things or get
items", "the areas on where to find quest items is still missing". The game draws them with one pin of its map,
QuestBlobPinTemplate (Blizzard_SharedMapDataProviders/QuestBlobDataProvider.lua and .xml): a QuestPOIFrame - an engine
frame that draws a quest's areas on one map (SetMapID, DrawBlob) - sized to the whole map. In the no-writes view that
map lies hidden under ours, so its areas do too. And that pin still answers the cursor: its OnUpdate (UpdateTooltip)
reads the cursor over the HIDDEN map and shows GameTooltip - the quest's title and "- 1/8 ..." lines - wherever the
hidden map has the quest's area, whatever our view shows there: the second, overlapping tooltip of the author's
beta-2 screenshot (Delicate Instruments; the format is that pin's, not Questie's).

What this file does (nothing of it touches the game's map: our own frames, the game's APIs read):
  * THE AREAS: a QuestPOIFrame of our own per zone (the design's probe P4: whether an add-on may make one - the stamp,
    noWrites.p4), over the zone's rect in our view (Core.WorldToLayer, as the other add-ons' icons), in the map's strata
    above our art and under our names and icons (LEVEL), drawing the quests the game's pin would: the quest whose
    details are open in the quest log (QuestMapFrame.DetailsFrame.questID), else the tracked quest
    (C_SuperTrack.GetSuperTrackedQuestID), and the quest icon hovered (POIButtonHighlightManager.questID) - read, never
    called into; the game's own filters (QuestBlobPinMixin:TryDrawQuest) and the "questPOI" setting. Each quest on the
    one map the game shows it on - GetQuestUiMapID, as the quest log opens a quest's map (QuestMapFrame.lua:1094) -, or
    the first map of ours up its parents. ((1.9.0-beta5) Up to beta 4 the smallest zone in view that listed it
    (C_QuestLog.GetQuestsOnMap): near a border that was the neighbour too, and the area was drawn there, off its place and
    at another size, moving as zones came into view - the author's beta-4 test, Stone Cairn Lake's area by Rethban: "it
    just moves when i zoom in and out".) From the zoom our quest icons appear (Pins.lua Drawn: world zoom questzoom, or
    the zone filling the view).
  * THE TOOLTIP: as the game's pin's (UpdateTooltip), over our areas - GameTooltip owned by our layer, the quest's title
    and its unfinished objectives -, not while one of our own tooltips is up (Pins.lua's markers).
  * THE HIDDEN PIN'S TOOLTIP: kept out while our view is up - GameTooltip shown for the game's quest area pin is hidden
    at once (a post-hook on its OnShow; the pin is the hidden map's, never under our view's cursor).
Nothing here in the old way (leaveMap off) or on retail / Classic Era (no QuestBlobPinMixin there).
]]

local QA = {}
ns.QuestAreas = QA

-- the game's look (QuestBlobPinMixin:OnLoad)
local FILL, BORDER = "Interface\\WorldMap\\UI-QuestBlob-Inside", "Interface\\WorldMap\\UI-QuestBlob-Outside"
local FILL_ALPHA, BORDER_ALPHA, BORDER_SCALAR = 128, 192, 1.0
local LEVEL = 9200 -- (the map's strata: above our art and the catcher's 9100, under our names 9400 - Core.lua)

local layer, driver    -- our frame over the view (the scroll container's rect, clipping); its OnUpdate
local frames = {}      -- zone map ID -> its QuestPOIFrame
local free = {}        -- QuestPOIFrames not in use
local made = nil       -- probe P4: nil not tried, true made, false refused
local drawnKey = ""    -- what is drawn now ("zone:quest,...")
local dirty = true     -- what to draw asked again (a quest's change, the details, the hovered icon)
local hiQuest          -- POIButtonHighlightManager.questID last seen
local ourTip = false   -- GameTooltip is ours (owned by the layer)
local list = {}

local function Viewing()
    return ns.LeaveMap and ns.LeaveMap() and WorldMapFrame and WorldMapFrame:IsShown()
        and ns.Core and ns.Core.State and ns.Core.State() ~= "off"
end

-- The quests the game's pin draws now (QuestBlobPinMixin:Refresh, TryDrawQuest)
local function Quests(out)
    wipe(out)
    if not (GetCVarBool and GetCVarBool("questPOI")) then return out end
    local d = QuestMapFrame and QuestMapFrame.DetailsFrame
    local focused = d and d:IsShown() and d.questID or nil
    local function Add(q)
        if type(q) ~= "number" or q <= 0 then return end
        if QuestUtils_IsQuestWorldQuest and QuestUtils_IsQuestWorldQuest(q) then return end
        if QuestUtils_IsQuestBonusObjective and QuestUtils_IsQuestBonusObjective(q)
            and not (C_QuestLog.IsThreatQuest and C_QuestLog.IsThreatQuest(q)) then return end
        for _, x in ipairs(out) do if x == q then return end end
        out[#out + 1] = q
    end
    if not focused then Add(C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID()) end
    Add(focused)
    Add(POIButtonHighlightManager and POIButtonHighlightManager.questID)
    return out
end

-- (a zone's areas show from the zoom its quest icons do - Pins.lua Drawn)
local function Shows(e)
    if not e.mapType or e.mapType <= ns.MAPTYPE_CONTINENT then return false end
    local qz = ns.Pins and ns.Pins.QuestZoom and ns.Pins:QuestZoom()
    if qz and ns.Core.WorldZoom() >= qz * 0.92 then return true end
    return ns.Core.ZoomOf(e) >= 0.92
end

local function MakeLayer()
    local c = WorldMapFrame and WorldMapFrame.ScrollContainer
    if not c then return nil end
    layer = CreateFrame("Frame", nil, c)
    layer:SetAllPoints(c)
    layer:SetClipsChildren(true)
    layer:EnableMouse(false)
    ns.SetLevelFixed(layer, LEVEL)
    layer:Hide()
    return layer
end

local function NewFrame()
    local f = table.remove(free)
    if f then return f end
    if made == false then return nil end
    local ok, fr = pcall(CreateFrame, "QuestPOIFrame", nil, layer)
    if not (ok and fr and fr.DrawBlob and fr.SetMapID) then
        made = false
        if ns.db and type(ns.db.noWrites) == "table" then ns.db.noWrites.p4 = "refused: " .. tostring(ok and "no DrawBlob" or fr) end
        return nil
    end
    if made == nil then
        made = true
        if ns.db and type(ns.db.noWrites) == "table" then ns.db.noWrites.p4 = "made" end
    end
    fr:SetFillTexture(FILL)
    fr:SetBorderTexture(BORDER)
    fr:SetFillAlpha(FILL_ALPHA)
    fr:SetBorderAlpha(BORDER_ALPHA)
    fr:SetBorderScalar(BORDER_SCALAR)
    fr:EnableMouse(false)
    return fr
end

local function Release(id)
    local f = frames[id]
    if not f then return end
    frames[id] = nil
    f:DrawNone()
    f:Hide()
    f.questIDs, f.mapID, f.s, f.redraw = nil, nil, nil, nil
    free[#free + 1] = f
end

-- Each frame over its zone's rect in our view, used as the game's map uses its own (1.9.0-beta6): the game's pin is the
-- size of its map's canvas - the map art's size, its first art layer's (MapCanvas_ScrollContainerMixin.lua:473, 234;
-- QuestBlobPinMixin:OnCanvasSizeChanged) - inside a canvas SCALED for the zoom, and it draws its areas again at the end of
-- each frame that scale changed (OnCanvasScaleChanged -> MarkDirty -> OnUpdate Refresh). So ours: the art's size, a scale
-- for the zoom (the offsets in its own units, as a scaled pin's - IconHost.lua Place), drawn again when the scale changed.
-- Up to beta 5 ours was stretched to the zone's on-screen size at scale 1 and drawn once - right only at the zoom it was
-- drawn at (the author's beta-5 screenshots: Stone Cairn Lake's area over its island at one zoom, 1.46 times further in
-- left of and below it at about two thirds of its size).
-- ((1.9.0-beta9) WHEN an area is drawn - the zoom jitter of betas 6 and 7 (the author: "it jitters when zooming in and
-- out", then "nope, still jitters ... you arent actually chekcing if it's fixed, just making assumptions"). Known in game:
--   * the engine fixes an area's shape in screen pixels when it draws it: not drawn again, the area keeps its size while
--     its frame scales, and goes along with the frame's bottom-left corner - the author's recording of beta 8
--     (2026-11-27), frame by frame: drawn only once the map was at rest, the area left its place through each zoom and
--     was back on it in the next picture after the drawing at rest ("that is like 10x worse");
--   * the client lays a moved or scaled frame out again at the end of the frame - "a SetPoint() ... causes all of them to
--     be put on the resize pending list at end of frame", IsRectValid() "isn't true if a resize is pending"
--     (Blizzard_LegacyRewardTrack.lua) - or at once when its rect is asked for: beta 8 read the frame's rect back after
--     each move, 478 steps, never 0.01 px from where the view put it;
--   * the game's own pin waits for that layout - "need to wait until end of the frame to update" (QuestBlobPinMixin).
-- Beta 7 drew right after SetScale and SetPoint: if DrawBlob takes the frame's rect as it stands, that was the step
-- before's - a step behind the map all through a zoom, on its place once at rest. Beta 9 asks for the rect (GetRect: the
-- frame laid out now) between the move and the drawing. Seen in game: the author's beta-9 test, "stable! i cant see any
-- movement or jitter" - /unroll areas: drawn 275 times, the layout pending from the move at all 275, laid out by the
-- drawing at all 275, the frame 0.00 px from the view's place. The stamp (NoWrites.lua's session record,
-- .areas) and /unroll areas: how often the frame's layout was still pending when it was to be drawn, and laid out by
-- then. Beta 8's switch (/unroll areas rest | live) is gone: drawing only at rest is ruled out.)
local measure = { draws = 0, pending = 0, laid = 0, off = 0 }
local function Stamp()
    if measure.draws == 0 then return end -- (no area drawn this session: nothing to record)
    local s = ns.NoWrites and ns.NoWrites.SessionRecord and ns.NoWrites.SessionRecord()
    if s then
        s.areas = { draws = measure.draws, pending = measure.pending, laid = measure.laid,
            off = math.floor(measure.off * 100 + 0.5) / 100 }
    end
end
-- A frame laid out, then drawn: its rect asked for (the client lays it out now) - against where the view puts the zone,
-- the largest gap in our layer's px -, then its quests drawn
local function LayOutAndDraw(f, x0, y0, x1)
    local probe = f.IsRectValid ~= nil
    if probe and not f:IsRectValid() then measure.pending = measure.pending + 1 end
    local l, b, w, h = f:GetRect()
    if probe and f:IsRectValid() then measure.laid = measure.laid + 1 end
    local L, T = layer:GetLeft(), layer:GetTop()
    if l and w and L and T then
        local k = f:GetEffectiveScale() / layer:GetEffectiveScale()
        local d = math.max(math.abs(l * k - L - x0), math.abs(T - (b + h) * k - y0), math.abs(w * k - (x1 - x0)))
        if d > measure.off then measure.off = d end
    end
    f.redraw = nil
    f:DrawNone()
    for _, q in ipairs(f.questIDs or {}) do f:DrawBlob(q, true) end
    measure.draws = measure.draws + 1
end
local function Place()
    for id, f in pairs(frames) do
        local e = ns.maps[id]
        local x0, y0 = ns.Core.WorldToLayer(e.x0, e.y0)
        local x1 = ns.Core.WorldToLayer(e.x1, e.y1)
        local s = math.max(1e-4, (x1 - x0) / e.lw)
        local scaled = f.s ~= s
        if scaled then
            f:SetScale(s)
            f.s = s
        end
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", layer, "TOPLEFT", x0 / s, -y0 / s)
        -- (only a new scale or new quests draw again: moved alone, an area goes along with its frame's corner)
        if scaled or f.redraw then LayOutAndDraw(f, x0, y0, x1) end
    end
end

-- /unroll areas: what the quest areas did this session (for a test or a report)
function QA.Slash(_, Print)
    Stamp()
    Print(("quest areas this session: drawn %d times, each after its frame was laid out - the layout still pending from the move %d times, laid out by then %d times; the frame at most %.2f px from the view's place"):format(
        measure.draws, measure.pending, measure.laid, measure.off))
end

-- The map of ours a quest's area is drawn on: the game's map of the quest (GetQuestUiMapID), or up its parents
local function MapOfQuest(q)
    local id = GetQuestUiMapID and GetQuestUiMapID(q) or 0
    local e = ns.maps[id]
    local n = 0
    while not e and id and id ~= 0 and n < 8 do
        local info = C_Map.GetMapInfo(id)
        id = info and info.parentMapID
        e = id and ns.maps[id]
        n = n + 1
    end
    return e
end

-- What to draw: each quest on its map when that map is in view; then the frames made, redrawn, released
local function Update()
    if not Viewing() then
        if layer and layer:IsShown() then layer:Hide() end
        for id in pairs(frames) do Release(id) end
        drawnKey = ""
        return
    end
    if not layer and not MakeLayer() then return end
    if not layer:IsShown() then layer:Show() end
    Quests(list)
    local want = {} -- zone id -> { quest, ... }
    if #list > 0 then
        local inView = {}
        for _, e in ipairs(ns.Core.MapsInView()) do inView[e.id] = true end
        for _, q in ipairs(list) do
            local e = MapOfQuest(q)
            if e and inView[e.id] and Shows(e) then
                want[e.id] = want[e.id] or {}
                table.insert(want[e.id], q)
            end
        end
    end
    local keys = {}
    for id, qs in pairs(want) do keys[#keys + 1] = id .. ":" .. table.concat(qs, ",") end
    table.sort(keys)
    local key = table.concat(keys, ";")
    if key ~= drawnKey then
        drawnKey = key
        for id in pairs(frames) do if not want[id] then Release(id) end end
        for id, qs in pairs(want) do
            local f = frames[id]
            if not f then
                f = NewFrame()
                if f then
                    frames[id] = f
                    f:SetMapID(id)
                    f.mapID = id
                    f:SetSize(ns.maps[id].lw, ns.maps[id].lh) -- (its map art's size, as the game's pin: Place)
                    f:Show()
                end
            end
            if f then
                f.questIDs = qs
                f.redraw = true -- (drawn in Place, its scale set)
            end
        end
    end
    Place()
end

-- (Core.lua DrawFrame -> NoWrites.lua: the view moved or changed size)
local function ViewChanged()
    if next(frames) or #Quests(list) > 0 then Update() end
end

---------------------------------------------------------------------------
-- The tooltip over our areas, and the hidden pin's kept out
---------------------------------------------------------------------------
local function HideOurTip()
    if ourTip and GameTooltip:IsOwned(layer) then GameTooltip:Hide() end
    ourTip = false
end

-- The quest under the cursor in our areas, as the game's pin asks its frame (UpdateMouseOverTooltip)
local function Hover()
    if not (next(frames) and ns.Core.MouseOnView()) then return HideOurTip() end
    if ns.Pins and ns.Pins.TipShown and ns.Pins:TipShown() then return HideOurTip() end
    local owner = GameTooltip:GetOwner()
    if owner and owner ~= layer and GameTooltip:IsShown() then return end
    local cx, cy = GetCursorPosition()
    for _, f in pairs(frames) do
        local s = f:GetEffectiveScale()
        local l, t, w, h = f:GetLeft(), f:GetTop(), f:GetWidth(), f:GetHeight()
        if l and w > 0 and h > 0 then
            local nx, ny = (cx / s - l) / w, (t - cy / s) / h
            if nx >= 0 and nx <= 1 and ny >= 0 and ny <= 1 then
                local questID, numPOITooltips = f:UpdateMouseOverTooltip(nx, ny)
                local logIndex = questID and C_QuestLog.GetLogIndexForQuestID(questID)
                if logIndex then
                    GameTooltip:SetOwner(layer, "ANCHOR_CURSOR_RIGHT", 5, 2)
                    GameTooltip:SetText(C_QuestLog.GetTitleForQuestID(questID) or "")
                    if QuestUtils_AddQuestTypeToTooltip then QuestUtils_AddQuestTypeToTooltip(GameTooltip, questID, NORMAL_FONT_COLOR) end
                    local n = GetNumQuestLeaderBoards(logIndex) or 0
                    for i = 1, n do
                        local text, _, finished
                        if numPOITooltips == n and GetQuestPOILeaderBoard then
                            text, _, finished = GetQuestPOILeaderBoard(f:GetTooltipIndex(i), logIndex)
                        else
                            text, _, finished = GetQuestLogLeaderBoard(i, logIndex)
                        end
                        if text and not finished then GameTooltip:AddLine((QUEST_DASH or "- ") .. text, 1, 1, 1, true) end
                    end
                    GameTooltip:Show()
                    ourTip = true
                    return
                end
            end
        end
    end
    HideOurTip()
end

-- (the game's quest area pin: the hidden map's - QuestBlobPinMixin)
local function IsGamePin(o)
    return o ~= nil and o ~= layer and QuestBlobPinMixin ~= nil and type(o) == "table" and o.TryDrawQuest == QuestBlobPinMixin.TryDrawQuest
end

local acc = 0
local function Tick(_, elapsed)
    if not Viewing() then
        if layer and layer:IsShown() then Update() end
        return
    end
    local h = POIButtonHighlightManager and POIButtonHighlightManager.questID
    if h ~= hiQuest then
        hiQuest = h
        dirty = true
    end
    if dirty then
        dirty = false
        Update()
    end
    acc = acc + (elapsed or 0)
    if acc < 0.05 then return end
    acc = 0
    Hover()
end

local started = false
function QA.Start()
    if started or not (WorldMapFrame and QuestBlobPinMixin and ns.Core and ns.Core.OnViewChanged) then return end
    started = true
    driver = CreateFrame("Frame")
    driver:SetScript("OnUpdate", Tick)
    for _, ev in ipairs({ "SUPER_TRACKING_CHANGED", "QUEST_LOG_UPDATE", "QUEST_POI_UPDATE", "CVAR_UPDATE", "PLAYER_LOGOUT" }) do
        pcall(driver.RegisterEvent, driver, ev)
    end
    driver:SetScript("OnEvent", function(_, ev)
        if ev == "PLAYER_LOGOUT" then return Stamp() end -- ((1.9.0-beta9) this session's measures into the saved file)
        dirty = true
    end)
    driver:SetShown(WorldMapFrame:IsShown())
    WorldMapFrame:HookScript("OnShow", function() dirty = true driver:Show() end)
    WorldMapFrame:HookScript("OnHide", function()
        driver:Hide()
        HideOurTip()
        Update()
    end)
    local d = QuestMapFrame and QuestMapFrame.DetailsFrame
    if d then
        d:HookScript("OnShow", function() dirty = true end)
        d:HookScript("OnHide", function() dirty = true end)
    end
    ns.Core.OnViewChanged(ViewChanged)
    -- the hidden map's pin: its tooltip kept out while our view is up (see the header)
    GameTooltip:HookScript("OnShow", function(tt)
        if Viewing() and IsGamePin(tt:GetOwner()) then tt:Hide() end
    end)
end

-- (tests: read only)
QA.T = {
    Layer = function() return layer end,
    Frames = function() return frames end,
    Made = function() return made end,
    Drawn = function() return drawnKey end,
    OurTip = function() return ourTip end,
    Measure = function() return measure end,
}
