-- The XP bar along the top edge of the screen and, with a controller, only the focused quest on the right.
-- The quest list stays tracked as it is: Blizzard's tracker is only hidden (through EllesmereUI's own hook for that)
-- and comes back with the keyboard interface, or while the HUD is being inspected with the controller.
local _, ns = ...
local plog, livePad = ns.plog, ns.livePad
local panel = CreateFrame("Frame", "WindwardUIFocus", UIParent)
panel:SetFrameStrata("LOW")
panel:SetClampedToScreen(true)
panel:Hide()
local function line(size, r, g, b)
  local fs = panel:CreateFontString(nil, "OVERLAY")
  fs.size = size
  fs:SetTextColor(r, g, b)
  fs:SetShadowColor(0, 0, 0, 1)
  fs:SetShadowOffset(1, -1)
  fs:SetJustifyH("RIGHT")
  fs:SetWordWrap(true)
  return fs
end
local title, lines = line(18, 1, 0.82, 0), {}
-- sizes are shares of the screen
local function fitLine(fs, w, u)
  local size = math.max(9, fs.size * u)
  if fs.at ~= size then
    fs.at = size
    fs:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
  end
  fs:SetWidth(w)
end
local function width() return math.min(270 * ns.unit(), UIParent:GetWidth() * 0.2) end
-- the room it needs: a title and a few lines, or as many as there are
local tall = 0
function ns.focusSize()
  return width(), math.max(170 * ns.unit(), tall)
end

local function anchor()
  panel:ClearAllPoints()
  local r = ns.on("layout") and ns.questAt
  if r then -- worked out with everything else
    panel:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", r[1] + r[3], r[2] + r[4])
    return
  end
  -- not arranged: at the minimap, on the side that has room
  local mm, H, gap = nil, UIParent:GetHeight(), 18 * ns.unit()
  for _, n in ipairs({ "OpenMapMinimapFrame", "MinimapCluster", "Minimap" }) do
    local f = _G[n]
    if not mm and f and f:IsVisible() and f:GetRight() then mm = f end
  end
  if not mm then
    panel:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -ns.margin(), -H * 0.28)
    return
  end
  local k = mm:GetEffectiveScale() / UIParent:GetEffectiveScale()
  local right = mm:GetRight() * k > UIParent:GetWidth() / 2
  local side = right and "RIGHT" or "LEFT"
  if mm:GetBottom() * k > H / 3 then
    panel:SetPoint("TOP" .. side, mm, "BOTTOM" .. side, 0, -gap)
  else
    panel:SetPoint("BOTTOM" .. side, mm, "TOP" .. side, 0, gap)
  end
end
function ns.placeFocus() if panel:IsShown() then anchor() end end

local function put(n, text, done, above)
  local fs = lines[n] or line(16, 1, 1, 1)
  lines[n] = fs
  fitLine(fs, width(), ns.unit())
  fs:SetText(text)
  if done then fs:SetTextColor(0.55, 0.85, 0.45) else fs:SetTextColor(0.95, 0.95, 0.95) end
  fs:ClearAllPoints()
  fs:SetPoint("TOPRIGHT", above, "BOTTOMRIGHT", 0, -5 * ns.unit())
  fs:Show()
  return fs
end

-- The focused quest. A route addon may put the game's focus on a waypoint of its own on the way to the quest, and the
-- game then reports no quest: the route's quest, or the last focused one, stays shown while a waypoint has the focus.
local function note(id)
  if WindwardUICharDB and type(id) == "number" and id > 0 and C_QuestLog.IsOnQuest(id) then WindwardUICharDB.quest = id end
end
if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then hooksecurefunc(C_SuperTrack, "SetSuperTrackedQuestID", note) end
local function focused()
  if not C_SuperTrack then return end
  local id = C_SuperTrack.GetSuperTrackedQuestID()
  if id and id > 0 then note(id) return id end
  if not (C_SuperTrack.IsSuperTrackingUserWaypoint and C_SuperTrack.IsSuperTrackingUserWaypoint()) then return end
  -- Shortest Path Forever keeps the quest its route leads to
  local route = _G.ShortestPathForeverCharDB and _G.ShortestPathForeverCharDB.journey
  id = type(route) == "table" and route.questID or WindwardUICharDB and WindwardUICharDB.quest
  if id and C_QuestLog.IsOnQuest(id) then return id end
end

local function draw()
  for _, fs in ipairs(lines) do fs:Hide() end
  local id = livePad() and ns.on("focus") and focused()
  if not id or id == 0 or not C_QuestLog.IsOnQuest(id) then panel:Hide() return end
  anchor()
  title:ClearAllPoints()
  title:SetPoint("TOPRIGHT", panel, "TOPRIGHT")
  fitLine(title, width(), ns.unit())
  local lvl = C_QuestLog.GetQuestDifficultyLevel and C_QuestLog.GetQuestDifficultyLevel(id)
  local name = C_QuestLog.GetTitleForQuestID(id) or ""
  title:SetText(lvl and lvl > 0 and ("[%d] %s"):format(lvl, name) or name)
  local above, n = title, 0
  if C_QuestLog.IsComplete(id) then
    local idx = C_QuestLog.GetLogIndexForQuestID(id)
    local text = idx and GetQuestLogCompletionText and GetQuestLogCompletionText(idx)
    n = 1
    above = put(n, text and text ~= "" and text or QUEST_WATCH_QUEST_READY or "Ready for turn-in", true, above)
  else
    for _, o in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do
      if o.text and o.text ~= "" then
        n = n + 1
        above = put(n, o.text, o.finished, above)
      end
    end
    if n == 0 then
      local idx = C_QuestLog.GetLogIndexForQuestID(id)
      local _, text = GetQuestLogQuestText(idx)
      if text and text ~= "" then put(1, text, false, above) end
    end
  end
  local h = title:GetStringHeight()
  for _, fs in ipairs(lines) do if fs:IsShown() then h = h + fs:GetStringHeight() + 5 * ns.unit() end end
  tall = math.ceil(h)
  panel:SetSize(width(), math.max(1, h))
  panel:Show()
end
local drawing = ns.guard("quest display", draw)
local pending
local function redraw()
  if pending then return end
  pending = true
  C_Timer.After(0.1, function()
    pending = nil
    drawing()
  end)
end

-- the full tracker and the route list: out of sight in controller mode
-- LB + RB + Up puts the controller on the tracker: from when both are held its buttons must work, and it must be seen
-- for as long as the controller is on it.
local suppressed, dimmed
local function inUse()
  local hud, m = _G.GamepadHudMode, GamepadMode and GamepadMode.FrameControlsManager
  if hud and hud.IsShown and hud:IsShown() then return true end
  for _, f in ipairs(m and m.shownFrames or {}) do if f == ObjectiveTrackerFrame then return true end end
end
local function held() return GamepadMode and GamepadMode.IsHUDBindingModifierDown and GamepadMode.IsHUDBindingModifierDown() end
function ns.trackerInUse() return livePad() and ns.on("focus") and inUse() or false end
local function hideLists()
  if not ns.on("focus") then return end
  local pad = livePad()
  local want = pad and not inUse() or false
  local off = want and not held()
  if off ~= suppressed and (suppressed ~= nil or off) and _G._EQT_SetSuppressed then
    suppressed = off
    _G._EQT_SetSuppressed("WindwardUI", off)
  end
  local t = ObjectiveTrackerFrame
  if t and want and t:GetAlpha() > 0 then
    t:SetAlpha(0)
    dimmed = true
  elseif t and dimmed and not want then
    t:SetAlpha(1)
    dimmed = nil
  end
  local back = _G.EllesmereUIQTBackground
  if back and pad and back:GetAlpha() ~= (want and 0 or 1) then back:SetAlpha(want and 0 or 1) end
  local route = _G.ForeverTrackerCompanion
  if route and pad and route:GetAlpha() > 0 then route:SetAlpha(0) end
  panel:SetAlpha(want and 1 or 0)
  local id = pad and focused()
  if id ~= ns.shownQuest then ns.shownQuest = id; redraw() end
end

-- XP bar on the top edge (a reputation bar, if shown, right under it). EllesmereUI's saved position is untouched.
local placing
local function topBar(f, above)
  if not f then return end
  placing = true
  f:ClearAllPoints()
  if above then f:SetPoint("TOP", above, "BOTTOM", 0, -1) else f:SetPoint("TOP", UIParent, "TOP", 0, 0) end
  placing = nil
end
local function bars()
  if not ns.on("xptop") then return end
  local xp, rep = _G.EllesmereEAB_XPBar, _G.EllesmereEAB_RepBar
  for _, f in ipairs({ xp or false, rep or false }) do
    if f and not f.windwardHook then
      f.windwardHook = true
      hooksecurefunc(f, "SetPoint", function()
        if not placing and not (EllesmereUI and EllesmereUI._unlockActive) then
          topBar(f, f == rep and xp and xp:IsShown() and xp or nil)
        end
      end)
    end
  end
  topBar(xp)
  topBar(rep, xp and xp:IsShown() and xp or nil)
end

local topBars = ns.guard("top bars", bars)
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "SUPER_TRACKING_CHANGED", "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "QUEST_REMOVED",
  "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED" }) do ev:RegisterEvent(e) end
ev:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_ENTERING_WORLD" or e == "DISPLAY_SIZE_CHANGED" or e == "UI_SCALE_CHANGED" then
    topBars()
    for _, t in ipairs({ 0, 0.2, 0.6, 1.5 }) do C_Timer.After(t, function() topBars(); redraw() end) end
    C_Timer.After(4, function()
      topBars(); redraw()
      local xp = _G.EllesmereEAB_XPBar
      plog(("focus quest %s panel %s; xp top %s"):format(tostring(C_SuperTrack.GetSuperTrackedQuestID()), tostring(panel:IsShown()),
        tostring(xp and xp:GetTop())))
    end)
  else
    redraw()
  end
end)
C_Timer.NewTicker(0.05, ns.guard("quest display", hideLists))
