local _, ns = ...
if ns.inert then return end -- (1.3.1: another copy of the add-on runs - OneCopy.lua)
if ns.FLAVOR == "retail" then return end -- (retail: RetailGroup.lua)

--[[
Endless Map - ForeverGroup.lua (1.9.0-beta1; WoW Forever and Classic Era: AzerothUnrolled.toc, after NoWrites.lua)

Your arrow and your group's dots in the no-writes view (docs/no-writes-view.md section 5; Core.lua ns.LeaveMap): the
game's own - GroupMembersDataProvider's one pin, a UnitPositionFrame on Blizzard's canvas - lies hidden with that canvas
under the view, so they are drawn here, as retail's RetailGroup.lua draws them (this file is its port; Blizzard's pin is
never touched - nothing of it to hide or give back):
  * WHERE: Follow.lua F:Position - the unit's world position (UnitPosition) on its continent's map in the add-on's layout,
    at every zoom.
  * WHAT: Blizzard's look - your arrow (UI-WorldMapArrow, 27 px, turned to GetPlayerFacing), a party member's dot (11 px)
    and a raid member's (8.25 px): WhiteCircle-RaidBlips, your own group's WhiteDotCircle-RaidBlips in a raid, in their
    class colours (GroupMembersDataProvider's unitPinSizes, UnitPositionFrameTemplates.lua UpdateAppearanceData). The
    arrow's atlas is WoW Forever's (GroupMembersPinMixin:OnLoad); Classic Era's map draws a file there (its
    GroupMembersDataProvider.lua: WorldMapArrow) - the client's atlas list decides. WhiteCircle-RaidBlips is in both
    (Classic Era's UnitPositionFrameTemplates.lua default; WoW Forever: DungeonMarkers.lua draws it);
    WhiteDotCircle-RaidBlips is named by neither client's code: where the client lacks it, your group's dots are drawn as
    the others (as DungeonMarkers.lua's partyInRaid). A frame over the view, above the map pin and other add-ons' icons
    (Blizzard's group pin lies above its waypoint and quest pins), under the "Following" label and the bubbles.
  * THE HOVER names the members under the cursor (not you: UnitPositionFrame leaves "player" out), while the mouse is on
    the view; THE CLICK is Follow.lua's (your arrow or a dot: the map follows them - Core.lua OurClick); the ping as the
    map opens and on Follow.lua's "you are here" is this arrow's (Follow.lua Ping -> ns.Group:Ping).
  * DRAWN every frame the map shows (the player moves, turns, the ping) and again once the view moved (NoWrites.lua
    OnViewChanged: after the camera is final for the frame).
  * (1.9.4) THE FACING LINE (the setting facingLine, Options.lua): a dotted line straight out from your arrow the way you
    face, fading out with the distance, its dots drifting forward - the author, 2026-12-14: "add the dotted line to our
    addon then give it a check box to turn it on and off", "give it a fade off over distance from the player. maybe a
    small animation of the dots going forward". The dots hang on the arrow (anchored to it: they move with it, no call of
    ours); each one's drift to the next dot's place, and its alpha on the way, is the client's own animation, looping -
    seamless, since each dot ends where and as bright as the next began. Nothing of ours runs while you stand still;
    turning lays the dots on the new heading (a few calls a turn). No facing from the game (inside an instance): no line.
Nothing protected: plain textures on a plain frame; every unit call through pcall, plain values only.
]]

local G = {}
ns.Group = G

local ARROW_ATLAS, ARROW_FILE = "UI-WorldMapArrow", "Interface\\WorldMap\\WorldMapArrow"
local CIRCLE, DOT_CIRCLE = "WhiteCircle-RaidBlips", "WhiteDotCircle-RaidBlips"
local PLAYER_SIZE, PARTY_SIZE, RAID_SIZE = 27, 11, 11 * 0.75
local LEVEL = 9450                 -- (fixed: above the map pin 9440, the markers 9430 and the icon layer, under the Follow label 9500)
local MEMBERS_EVERY = 0.1          -- (s: the members' positions read again; drawn every frame where they were)
local HOVER_PAD = 3                -- (px round a dot that names it)
local PING_FILE = "Interface\\minimap\\UI-Minimap-Ping-Expand"
local PING_SIZE, PING_TIME, PING_LOOPS = 70, 0.5, 2 -- (GroupMembersPinMixin: StartPlayerPing(2, .25), its 70-px ring)
local MAX_RAID, MAX_PARTY = 40, 4
-- ((1.9.4) the facing line, in screen px from the arrow's middle: LINE_N dots LINE_GAP apart from LINE_START, each drifting
-- one gap in LINE_TIME s; LINE_PEAK the brightest alpha, from one gap out, fading to nothing at its end)
local LINE_N, LINE_START, LINE_GAP, LINE_TIME, LINE_DOT, LINE_PEAK = 12, 18, 14, 0.7, 5, 0.9
local LINE_R, LINE_G, LINE_B = 1, 0.86, 0.36 -- (the arrow's gold, lighter)

local frame, arrow, ring
local dots = {}                    -- [i] = texture
local members = {}                 -- [i] = { u, x, y, size, atlas, r, g, b }
local membersAt = -1e9
local shown = {}                   -- [i] = { u, sx, sy, r } the dots drawn this frame (the hover)
local pingT                        -- (s into the ping; nil: none)
local at = {}                      -- (tests: where the arrow was drawn - G.at)
local tip, tipText
local atlases                      -- { arrow = bool, dot = bool, circle = bool } (the client's, probed once)
local line = {}                    -- (1.9.4) [i] = the facing line's dot: a texture, .anim its looping group, .move its drift
local lineTurn                     -- (the facing the dots are laid for; nil: the line hidden)

local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) end
local function Num(v) return type(v) == "number" and not Secret(v) and v == v end
local function Str(v) return type(v) == "string" and not Secret(v) and v ~= "" end
local function Bool(fn, ...)
    if type(fn) ~= "function" then return false end
    local ok, v = pcall(fn, ...)
    return ok and not Secret(v) and v == true
end

-- (the no-writes view up: Core on and drawing it)
local function Ours()
    local core = ns.Core
    return ns.LeaveMap ~= nil and ns.LeaveMap() and core ~= nil and core.State ~= nil and core.State() ~= "off"
end

local function Has(a)
    if not (C_Texture and C_Texture.GetAtlasInfo) then return false end
    local ok, info = pcall(C_Texture.GetAtlasInfo, a)
    return ok and info ~= nil
end

---------------------------------------------------------------------------
-- The members (read MEMBERS_EVERY)
---------------------------------------------------------------------------
local function ClassRGB(u)
    local ok, _, class = pcall(UnitClass, u)
    if ok and Str(class) then
        if C_ClassColor and C_ClassColor.GetClassColor then
            local ok2, c = pcall(C_ClassColor.GetClassColor, class)
            if ok2 and type(c) == "table" and Num(c.r) and Num(c.g) and Num(c.b) then return c.r, c.g, c.b end
        end
        local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if type(c) == "table" and Num(c.r) then return c.r, c.g, c.b end
    end
    return 1, 1, 1
end

local function ReadMembers()
    local F = ns.Follow
    local n = 0
    if F then
        local raid = Bool(IsInRaid)
        local base, count = raid and "raid" or "party", raid and MAX_RAID or MAX_PARTY
        for i = 1, count do
            local u = base .. i
            if Bool(UnitExists, u) and not Bool(UnitIsUnit, u, "player") then
                local x, y = F:Position(u)
                if x then
                    -- (UpdateFull: your own group's look in a raid - UnitInSubgroup -, else the raid's)
                    local own = not raid or Bool(UnitInSubgroup, u)
                    n = n + 1
                    local m = members[n] or {}
                    members[n] = m
                    m.u, m.x, m.y = u, x, y
                    m.size = own and PARTY_SIZE or RAID_SIZE
                    m.atlas = (raid and own) and DOT_CIRCLE or CIRCLE
                    m.r, m.g, m.b = ClassRGB(u)
                end
            end
        end
    end
    for i = n + 1, #members do members[i] = nil end
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local function Make()
    if frame or not (WorldMapFrame and WorldMapFrame.ScrollContainer) then return frame end
    local c = WorldMapFrame.ScrollContainer
    atlases = { arrow = Has(ARROW_ATLAS), dot = Has(DOT_CIRCLE), circle = Has(CIRCLE) }
    frame = CreateFrame("Frame", nil, WorldMapFrame) -- (over the view's rect, in the strata above the map's: NoWrites.lua)
    frame:SetAllPoints(c)
    frame:SetClipsChildren(true)
    frame:EnableMouse(false)
    ns.SetLevelFixed(frame, LEVEL)
    ns.NoWrites.Lift(frame, LEVEL)
    arrow = frame:CreateTexture(nil, "OVERLAY", nil, 7)
    if atlases.arrow and arrow.SetAtlas then arrow:SetAtlas(ARROW_ATLAS, false) else arrow:SetTexture(ARROW_FILE) end
    arrow:SetSize(PLAYER_SIZE, PLAYER_SIZE)
    arrow:Hide()
    ring = frame:CreateTexture(nil, "OVERLAY", nil, 6)
    ring:SetTexture(PING_FILE)
    ring:SetBlendMode("ADD")
    ring:Hide()
    return frame
end

local function Dot(i)
    local t = dots[i]
    if not t then
        t = frame:CreateTexture(nil, "OVERLAY", nil, 5)
        t:Hide()
        dots[i] = t
    end
    return t
end

-- (widget calls only for what changed: none while the view and the group stand still - the old way's map drew them
-- C-side, nothing of the add-on's ran a frame; bubbles_scen.lua B13.rest)
local function Gone(t)
    if t:IsShown() then t:Hide() end
end
-- (a texture at container point sx, sy of the frame)
local function Put(t, sx, sy)
    if t.px ~= sx or t.py ~= sy then
        t:ClearAllPoints()
        t:SetPoint("CENTER", frame, "TOPLEFT", sx, -sy)
        t.px, t.py = sx, sy
    end
    if not t:IsShown() then t:Show() end
end

-- ((1.9.4) THE FACING LINE)
-- (a dot's alpha at d px from the arrow's middle: from nothing at LINE_START up to LINE_PEAK one gap out, then fading to
-- nothing at the line's end - eased, so it thins out softly)
local function LineAlpha(d)
    local first, last = LINE_START + LINE_GAP, LINE_START + LINE_N * LINE_GAP
    if d <= LINE_START or d >= last then return 0 end
    if d < first then return LINE_PEAK * (d - LINE_START) / LINE_GAP end
    return LINE_PEAK * (1 - (d - first) / (last - first)) ^ 1.5
end
local function LineDot(i)
    local t = line[i]
    if t then return t end
    t = frame:CreateTexture(nil, "OVERLAY", nil, 4) -- (under the arrow and the dots of the group)
    if t.SetAtlas and atlases.circle then t:SetAtlas(CIRCLE, false) else t:SetColorTexture(1, 1, 1, 1) end
    t:SetSize(LINE_DOT, LINE_DOT)
    t:SetVertexColor(LINE_R, LINE_G, LINE_B)
    t:Hide()
    if t.CreateAnimationGroup then
        local d = LINE_START + (i - 1) * LINE_GAP
        local g = t:CreateAnimationGroup()
        g:SetLooping("REPEAT")
        local move = g:CreateAnimation("Translation")
        move:SetDuration(LINE_TIME)
        local fade = g:CreateAnimation("Alpha")
        fade:SetDuration(LINE_TIME)
        fade:SetFromAlpha(LineAlpha(d))
        fade:SetToAlpha(LineAlpha(d + LINE_GAP))
        t.anim, t.move = g, move
    else
        t:SetAlpha(LineAlpha(LINE_START + (i - 1) * LINE_GAP + LINE_GAP / 2)) -- (no animations: the dots still, faded)
    end
    line[i] = t
    return t
end
local function LineOff()
    if lineTurn == nil then return end
    for _, t in ipairs(line) do
        Gone(t)
        if t.anim and t.anim:IsPlaying() then t.anim:Stop() end
    end
    lineTurn = nil
end
-- (the dots on the heading f - radians, 0 north, counter-clockwise as the arrow turns: north up, west left on the view)
local function Line(f)
    if not (f and ns.db and ns.db.facingLine and arrow:IsShown()) then return LineOff() end
    local turned = lineTurn ~= f
    local ux, uy = -math.sin(f), math.cos(f)
    for i = 1, LINE_N do
        local t = LineDot(i)
        if turned then
            local d = LINE_START + (i - 1) * LINE_GAP
            t:ClearAllPoints()
            t:SetPoint("CENTER", arrow, "CENTER", ux * d, uy * d)
            if t.move then t.move:SetOffset(ux * LINE_GAP, uy * LINE_GAP) end
        end
        if not t:IsShown() then t:Show() end
        if t.anim and not t.anim:IsPlaying() then t.anim:Play() end
    end
    lineTurn = f
end

local function HideAll()
    if not frame then return end
    LineOff()
    Gone(arrow)
    Gone(ring)
    for _, t in ipairs(dots) do Gone(t) end
    for i = #shown, 1, -1 do shown[i] = nil end
    G.at = nil
end

local function Facing()
    if not GetPlayerFacing then return nil end
    local ok, f = pcall(GetPlayerFacing)
    if ok and Num(f) then return f end
end

-- (container px of world point x, y; nil off the view by more than pad)
local function Screen(cam, v, ppx, ppy, x, y, pad)
    local sx, sy = v.W / 2 + (x - cam.x) * ppx, v.H / 2 + (y - cam.y) * ppy
    if sx < -pad or sx > v.W + pad or sy < -pad or sy > v.H + pad then return nil end
    return sx, sy
end

local function Draw(elapsed)
    local core = ns.Core
    if not Ours() or not Make() then
        HideAll()
        return
    end
    local cam, v = core.Cam()
    if not (cam and v and Num(v.W) and v.W > 0) then
        HideAll()
        return
    end
    local ppx, ppy = ns.PixelsPerUnit(v, cam.vw)
    local now = GetTime()
    if now - membersAt >= MEMBERS_EVERY then
        membersAt = now
        ReadMembers()
    end
    local k = 0
    for _, m in ipairs(members) do
        local sx, sy = Screen(cam, v, ppx, ppy, m.x, m.y, m.size)
        if sx then
            k = k + 1
            local t = Dot(k)
            local atlas = (m.atlas == DOT_CIRCLE and atlases.dot) and DOT_CIRCLE or CIRCLE
            if t.atlas ~= atlas then
                t:SetAtlas(atlas, false)
                t.atlas = atlas
            end
            if t.size ~= m.size then
                t:SetSize(m.size, m.size)
                t.size = m.size
            end
            if t.cr ~= m.r or t.cg ~= m.g or t.cb ~= m.b then
                t:SetVertexColor(m.r, m.g, m.b)
                t.cr, t.cg, t.cb = m.r, m.g, m.b
            end
            Put(t, sx, sy)
            local d = shown[k] or {}
            shown[k] = d
            d.u, d.sx, d.sy, d.r = m.u, sx, sy, m.size / 2
        end
    end
    for i = #shown, k + 1, -1 do shown[i] = nil end
    for i = k + 1, #dots do Gone(dots[i]) end
    local F = ns.Follow
    local x, y
    if F then x, y = F:Position("player") end
    local sx, sy
    if x then sx, sy = Screen(cam, v, ppx, ppy, x, y, PING_SIZE) end
    local f
    if sx then
        f = Facing()
        if arrow.SetRotation and arrow.turn ~= (f or 0) then
            arrow:SetRotation(f or 0)
            arrow.turn = f or 0
        end
        Put(arrow, sx, sy)
        at.sx, at.sy, at.facing = sx, sy, f
        G.at = at -- (tests)
    else
        Gone(arrow)
        G.at = nil
    end
    Line(sx and f)
    -- (the ping: a ring growing out of the arrow, PING_LOOPS times)
    if pingT and sx then
        pingT = pingT + (elapsed or 0)
        local loop = pingT / PING_TIME
        if loop >= PING_LOOPS then
            pingT = nil
            Gone(ring)
        else
            local p = loop - math.floor(loop)
            local s = PING_SIZE * (0.3 + 0.7 * p)
            ring:SetSize(s, s)
            ring:SetAlpha(1 - p)
            Put(ring, sx, sy)
        end
    else
        Gone(ring)
    end
end

-- (Follow.lua: "you are here" - its Ping in the no-writes view)
function G:Ping()
    pingT = 0
end

---------------------------------------------------------------------------
-- The hover: the members under the cursor
---------------------------------------------------------------------------
local function ShowTip(names)
    if not tip then
        tip = CreateFrame("Frame", nil, UIParent)
        if tip.SetFrameStrata then tip:SetFrameStrata("TOOLTIP") end
        local bg = tip:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(tip)
        bg:SetColorTexture(0.04, 0.035, 0.03, 0.94)
        tipText = tip:CreateFontString(nil, "OVERLAY")
        tipText:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 12, "")
        tipText:SetTextColor(1, 1, 1)
        tipText:SetPoint("TOPLEFT", tip, "TOPLEFT", 8, -6)
        tipText:SetJustifyH("LEFT")
    end
    tipText:SetText(table.concat(names, "\n"))
    local w, h = tipText:GetStringWidth(), tipText:GetStringHeight()
    if not Num(w) or w <= 0 then w = 120 end
    if not Num(h) or h <= 0 then h = 14 * #names end
    tip:SetSize(w + 16, h + 12)
    tip:ClearAllPoints()
    local x, y = GetCursorPosition()
    local s = UIParent:GetEffectiveScale()
    tip:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / s + 14, y / s + 14)
    tip:Show()
end

local function Hover()
    local core = ns.Core
    local names = {}
    if #shown > 0 and Ours() and core.MouseOnView() then
        local cx, cy = core.CursorPos()
        for _, d in ipairs(shown) do
            local r = d.r + HOVER_PAD
            if (cx - d.sx) ^ 2 + (cy - d.sy) ^ 2 <= r * r then
                local ok, n = pcall(UnitName, d.u)
                if ok and Str(n) then names[#names + 1] = n end
            end
        end
    end
    if #names > 0 then ShowTip(names) elseif tip and tip:IsShown() then tip:Hide() end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
-- This file's one frame: the roster's event and the watcher (its OnUpdate while the map shows) - made the first time the
-- setting is on (Start: Core.lua's Setup, or the setting turned on - Core.lua ModeChanged); before that nothing of this
-- file runs
local watch
local acc = 0
function G:Start()
    if watch or not (ns.MapWritable and not ns.MapWritable()) or not WorldMapFrame then return end
    watch = CreateFrame("Frame")
    watch:Hide()
    watch:RegisterEvent("GROUP_ROSTER_UPDATE")
    watch:SetScript("OnEvent", function() membersAt = -1e9 end) -- (read again the next frame)
    watch:SetScript("OnUpdate", function(_, elapsed)
        Draw(elapsed)
        acc = acc + (elapsed or 0)
        if acc < 0.05 then return end
        acc = 0
        Hover()
    end)
    -- (again after the camera is final for the frame: NoWrites.lua's view changes)
    if ns.NoWrites then ns.NoWrites.OnViewChanged(function() if watch:IsShown() then Draw(0) end end) end
    WorldMapFrame:HookScript("OnShow", function()
        membersAt = -1e9
        watch:Show()
        -- (Blizzard's pin pings you as its map opens: so does this arrow - in the no-writes view, whose arrow this is)
        pingT = Ours() and 0 or nil
    end)
    WorldMapFrame:HookScript("OnHide", function()
        watch:Hide()
        HideAll()
        pingT = nil
        if tip then tip:Hide() end
    end)
    if WorldMapFrame:IsShown() then watch:Show() end
end

-- (tests) the members read, the dots drawn, the arrow
G.T = { members = members, shown = shown, dots = dots, Arrow = function() return arrow end, Frame = function() return frame end,
    Ring = function() return ring end, Ping = function() return pingT end, Draw = Draw,
    Line = function() return line end, LineTurn = function() return lineTurn end, LineAlpha = LineAlpha, -- (1.9.4)
    LINE = { n = LINE_N, start = LINE_START, gap = LINE_GAP, time = LINE_TIME } }
