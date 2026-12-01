-- Nothing on top of anything else: while a window is open, what it would cover steps out of sight, and is back when the
-- window closes or moves away. What an item says goes beside the windows. Only how visible things are is set, and only
-- for that long; where they are is left alone.
local _, ns = ...
local livePad = ns.livePad
local function edge() return 6 * ns.unit() end -- around a window

-- whether two rectangles (left, bottom, right, top) share more than a hair
function ns.overlap(a, b)
  return a[1] < b[3] - 1 and b[1] < a[3] - 1 and a[2] < b[4] - 1 and b[2] < a[4] - 1
end
-- where a box goes, on a screen of W by H, clear of all windows: the free place nearest to where it is
function ns.beside(box, wins, W, H)
  local EDGE, RIM = H / 200, H / 300
  local w, h = box[3] - box[1], box[4] - box[2]
  local best, bx, by
  local function try(x, y)
    if x < RIM or y < RIM or x + w > W - RIM or y + h > H - RIM then return end
    local r = { x, y, x + w, y + h }
    for _, o in ipairs(wins) do if ns.overlap(r, o) then return end end
    local cost = math.abs(x - box[1]) + math.abs(y - box[2])
    if not best or cost < best then best, bx, by = cost, x, y end
  end
  local ys, xs = { box[2], H - RIM - h, RIM }, { box[1], RIM, W - RIM - w }
  for _, o in ipairs(wins) do
    xs[#xs + 1] = o[3] + EDGE
    xs[#xs + 1] = o[1] - EDGE - w
    ys[#ys + 1] = o[4] + EDGE
    ys[#ys + 1] = o[2] - EDGE - h
    ys[#ys + 1] = o[4] - h
    ys[#ys + 1] = o[2]
  end
  for _, x in ipairs(xs) do for _, y in ipairs(ys) do try(x, y) end end
  return bx, by
end

if not CreateFrame then return end

local secret = issecretvalue or function() return false end
local function rect(f)
  local l, b, w, h = f:GetRect()
  if secret(l) or secret(b) or secret(w) or secret(h) or not l then return end
  local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
  return { l * k, b * k, (l + w) * k, (b + h) * k }
end
local function seen(f) return type(f) == "table" and f.IsVisible and not (f.IsForbidden and f:IsForbidden()) and f:IsVisible() end

-------------------------------------------------------------------------------
-- The windows that are open
-------------------------------------------------------------------------------
local EXTRA = { "DUIQuestFrame", "DUIBookFrame", "GameMenuFrame", "ContainerFrameCombinedBags", "LootFrame", "SettingsPanel", "StackSplitFrame",
  "Baganator_SearchHelpFrame", "SpokenTranscriptFrame", "EllesmereUIOptionsFrame", "EllesmereUIBagsFrame", "OpenMapMenu", "SpokenCompendiumWindow", "SpokenPlacesPanel", "WindwardUIShortcuts" }
for i = 1, 13 do EXTRA[#EXTRA + 1] = "ContainerFrame" .. i end
for i = 1, 4 do EXTRA[#EXTRA + 1] = "StaticPopup" .. i end
-- parts of the screen the controller can be put on: no windows
local PART = { ObjectiveTrackerFrame = true, BuffFrame = true, DebuffFrame = true, GamepadMainActionBarFrame = true }
local bags, bagsAt = {}, 0
-- Baganator's windows are named by their skin
local function findBags()
  if GetTime() < bagsAt then return end
  bagsAt = GetTime() + 10
  if not C_AddOns.IsAddOnLoaded("Baganator") then return end
  for _, f in ipairs({ UIParent:GetChildren() }) do
    local n = not f:IsForbidden() and f:GetName()
    if n and n:find("^Baganator_%a+View%a*Frame") then bags[n] = f end
  end
end
-- the controller's button hints hang from a window: as far as they reach
local function hints(f, r)
  pcall(function()
    for _, c in ipairs({ f:GetChildren() }) do
      local p = not c:IsForbidden() and type(c.promptMap) == "table" and c.promptContainerFrame
      local x = p and seen(p) and rect(p)
      if x then r[1], r[2], r[3], r[4] = math.min(r[1], x[1]), math.min(r[2], x[2]), math.max(r[3], x[3]), math.max(r[4], x[4]) end
    end
  end)
end
local function windows()
  local list, had = {}, {}
  local W, H = UIParent:GetWidth(), UIParent:GetHeight()
  local function add(f)
    if not seen(f) or had[f] then return end
    local a = f:GetEffectiveAlpha()
    if not secret(a) and a < 0.05 then return end
    local n = f.GetName and f:GetName()
    if n and (PART[n] or n:find("^ChatFrame")) then return end
    had[f] = true
    local r = rect(f)
    if not r or r[3] - r[1] < H * 0.05 or r[4] - r[2] < H * 0.033 then return end
    if r[3] - r[1] > W * 0.8 and r[4] - r[2] > H * 0.8 then return end -- the whole screen: over everything anyway
    hints(f, r)
    local e = edge()
    list[#list + 1] = { r[1] - e, r[2] - e, r[3] + e, r[4] + e,
      hint = n == "WindwardUIShortcuts" or nil }
  end
  local m = GamepadMode and GamepadMode.FrameControlsManager
  for _, f in ipairs(m and m.shownFrames or {}) do add(f) end
  for n in pairs(UIPanelWindows or {}) do add(_G[n]) end
  for _, n in ipairs(UISpecialFrames or {}) do add(_G[n]) end -- the windows of other addons that Escape closes
  for _, n in ipairs(EXTRA) do add(_G[n]) end
  findBags()
  for _, f in pairs(bags) do add(f) end
  return list
end

-------------------------------------------------------------------------------
-- What steps aside
-------------------------------------------------------------------------------
local ALSO = { "WindwardUIFocus", "ObjectiveTrackerFrame", "EllesmereUIQTBackground", "ForeverTrackerCompanion", "ShortestPathForeverCompass",
  "EllesmereEAB_XPBar", "EllesmereEAB_RepBar", "EllesmereUIUnitFrames_Player", "EllesmereUIUnitFrames_Target", "EllesmereUIUnitFrames_Pet",
  "MinimapCluster", "PlayerFrame", "TargetFrame", "PetFrame", "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight",
  "MultiBarRight", "MultiBarLeft", "StanceBar", "MicroMenuContainer", "BagsBar", "MainStatusTrackingBarContainer", "CompactRaidFrameContainer", "PartyFrame" }
-- come for a moment, or are asked for: these may stay
local STAY = { tip = true, rolls = true, alerts = true, errors = true, chat = true }
local EUI = { "^EllesmereEAB_", "^EABBar_", "^ERB_", "^ECME_CDMBar_", "^EllesmereUIResourceBarsFrame$", "^EllesmereUIDMFrame%d" }
local list, listAt = {}, 0
local function elements()
  if GetTime() < listAt then return list end
  listAt, list = GetTime() + 3, {}
  local had = {}
  local function add(f)
    if type(f) == "table" and f.SetAlpha and not had[f] and not (f.IsForbidden and f:IsForbidden()) then
      had[f] = true
      list[#list + 1] = f
    end
  end
  for k, names in pairs(ns.NAMES or {}) do
    if not STAY[k] then for _, n in ipairs(names) do add(_G[n]) end end
  end
  for _, n in ipairs(ALSO) do add(_G[n]) end
  add(ns.arrowFrame and ns.arrowFrame())
  for _, f in ipairs({ UIParent:GetChildren() }) do
    local n = not f:IsForbidden() and f:GetName()
    if n then for _, p in ipairs(EUI) do if n:find(p) then add(f) break end end end
  end
  return list
end

local faded = {} -- frame: { how visible it was }; the game may keep that a secret, which can be given back but not compared
local function free(f)
  local was, now = faded[f], f:GetAlpha()
  faded[f] = nil
  -- its addon has made it visible itself since: that stands
  if was and (secret(now) or now < 0.01) then f:SetAlpha(was[1]) end
end
local held, setting = {}, false
local function fade(f)
  if not held[f] and f == ns.arrowFrame() then -- it sets this itself all the time
    held[f] = true
    hooksecurefunc(f, "SetAlpha", function(self, a)
      if setting or not faded[self] then return end
      faded[self][1] = a
      setting = true
      self:SetAlpha(0)
      setting = false
    end)
  end
  local a = f:GetAlpha()
  if secret(a) then
    faded[f] = faded[f] or { a }
  elseif a > 0 then
    faded[f] = { a }
  else return end
  setting = true
  f:SetAlpha(0)
  setting = false
end
local function hits(r, wins, f)
  for _, w in ipairs(wins) do
    -- the ability ring reaches far over what is seen of it, and shows what the hints are about
    if ns.overlap(r, w) and not (w.hint and f == GamepadMainActionBarFrame) then return true end
  end
end
local chatWas
local function chat(wins)
  local f, hide = _G.ChatFrame1, false
  local r = #wins > 0 and f and rect(f)
  if r then
    local p = ns.chatPad() -- with its tabs and its line
    if p then r[1], r[2], r[3], r[4] = r[1] - p[1], r[2] - p[2], r[3] + p[3], r[4] + p[4] end
    hide = hits(r, wins) or false
  end
  if hide ~= chatWas and ns.chatAway then
    chatWas = hide
    ns.chatAway(hide)
  end
end

-- a free place for something of this size, near (x, y), clear of what is on the screen. skip: what it may be over
function ns.spot(x, y, w, h, skip)
  local taken = {}
  for _, o in ipairs(windows()) do if not o.hint then taken[#taken + 1] = o end end
  for _, f in ipairs(elements()) do
    local r = f ~= skip and f ~= GamepadMainActionBarFrame and f:IsVisible() and rect(f)
    if r and r[3] - r[1] > 4 and r[4] - r[2] > 4 and ns.alpha(f) > 0.05 and ns.seen(f) then taken[#taken + 1] = r end
  end
  taken[#taken + 1] = ns.ringAt
  return ns.beside({ x, y, x + w, y + h }, taken, UIParent:GetWidth(), UIParent:GetHeight())
end
-- whether a rectangle is over something on the screen
function ns.covers(r)
  for _, f in ipairs(elements()) do
    local o = f ~= GamepadMainActionBarFrame and f:IsVisible() and ns.alpha(f) > 0.05 and rect(f)
    if o and o[3] - o[1] > 4 and o[4] - o[2] > 4 and ns.overlap(r, o) and ns.seen(f) then return true end
  end
  return ns.ringAt and ns.overlap(r, ns.ringAt) or false
end

-- what an item says
local function tips(wins)
  local t = GameTooltip
  if #wins == 0 or not seen(t) then return end
  local box = rect(t)
  if not box or not hits(box, wins) then return end
  local W, H = UIParent:GetWidth(), UIParent:GetHeight()
  local x, y = ns.beside(box, wins, W, H)
  if not x then return end
  local k = UIParent:GetEffectiveScale() / t:GetEffectiveScale()
  t:ClearAllPoints()
  -- by its top, or it grows over the window as lines are added
  t:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x * k, (y + box[4] - box[2]) * k)
end

-- something is out of sight for a window right now
function ns.madeRoom() return chatWas or next(faded) ~= nil end

local function work()
  local on = ns.on("room") and ns.on("layout")
  local wins = on and windows() or {}
  chat(wins)
  if livePad() then tips(wins) end
  if #wins == 0 then
    if next(faded) then
      for f in pairs(faded) do free(f) end
      if EllesmereUI and EllesmereUI.RequestVisibilityUpdate then EllesmereUI.RequestVisibilityUpdate() end
    end
    return
  end
  for _, f in ipairs(elements()) do
    local r = f:IsShown() and rect(f)
    if r and hits(r, wins, f) and not (f == ObjectiveTrackerFrame and ns.trackerInUse and ns.trackerInUse()) then
      fade(f)
    elseif faded[f] then free(f) end
  end
end
C_Timer.NewTicker(0.05, ns.guard("room", work))
