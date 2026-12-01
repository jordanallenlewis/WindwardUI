-- One computer, many screens: a monitor, a TV, and the tablets and handhelds it streams to (Moonlight and the like set
-- the resolution of the device that connects). Each resolution the game has been seen on is remembered with its own
-- margin, interface size and layout, and taken up again the moment the game is on that screen.
local _, ns = ...
local plog = ns.plog

local function physical()
  local w, h = GetPhysicalScreenSize()
  return math.floor((w or 0) + 0.5), math.floor((h or 0) + 0.5)
end
function ns.screenKey()
  local w, h = physical()
  return w .. "x" .. h
end

local function all()
  local db = WindwardUIDB
  if not db.screens then
    db.screens = {}
    db.last = nil
  end
  return db.screens
end
function ns.screen()
  local k, list = ns.screenKey(), all()
  local s = list[k]
  if not s then
    s = { margin = WindwardUIDB.margin }
    list[k] = s
    if WindwardUIDB.margin then WindwardUIDB.margin = nil end
  end
  return s
end
function ns.screens() return all() end

function ns.margin() return ns.number(ns.screen().margin, 0, 120, 20) end
function ns.setMargin(v) ns.screen().margin = v end

-- the shape of a screen as people call it
local SHAPES = { { 4 / 3, "4:3" }, { 3 / 2, "3:2" }, { 16 / 10, "16:10" }, { 16 / 9, "16:9" }, { 2, "18:9" }, { 19.5 / 9, "19.5:9" }, { 21 / 9, "21:9" }, { 32 / 9, "32:9" } }
function ns.shape(key)
  local w, h = key:match("(%d+)x(%d+)")
  w, h = tonumber(w), tonumber(h)
  if not w or w == 0 or h == 0 then return "" end
  local r, best, gap = math.max(w, h) / math.min(w, h), "", 9
  for _, s in ipairs(SHAPES) do
    if math.abs(r - s[1]) < gap then best, gap = s[2], math.abs(r - s[1]) end
  end
  return best
end

-- interface size: EllesmereUI keeps its own, the game's setting otherwise
local function setScale(v)
  if InCombatLockdown() or math.abs(UIParent:GetScale() - v) < 0.003 then return end
  local pp = EllesmereUI and EllesmereUI.PP
  if pp and pp.SetUIScale then
    pcall(pp.SetUIScale, v)
  else
    pcall(SetCVar, "useUiScale", "1")
    pcall(SetCVar, "uiScale", tostring(v))
  end
  plog(("screen %s size %.2f"):format(ns.screenKey(), v))
end
function ns.setSize(v)
  local db = WindwardUIDB
  db.baseScale = db.baseScale or UIParent:GetScale()
  ns.screen().scale = v
  setScale(v)
end
-- a screen without a size of its own gets the one that was in use before any had one
local function takeUp()
  local v = ns.number(ns.screen().scale or WindwardUIDB.baseScale, 0.4, 1.15, nil)
  if v then setScale(v) end
end

local now, waiting
local function check()
  if not WindwardUIDB then return end
  if InCombatLockdown() then waiting = true return end
  waiting = nil
  local k = ns.screenKey()
  local changed = now and now ~= k
  now = k
  ns.screen().seen = date("%Y-%m-%d")
  takeUp()
  if changed then plog("screen now " .. k) end
  if changed and ns.replayLayout then
    pcall(ns.replayLayout, true)
    for _, t in ipairs({ 0, 0.3 }) do C_Timer.After(t, function() pcall(ns.replayLayout, true) end) end
  end
end
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "DISPLAY_SIZE_CHANGED", "PLAYER_REGEN_ENABLED" }) do ev:RegisterEvent(e) end
local checking = ns.guard("screens", check)
ev:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_REGEN_ENABLED" and not waiting then return end
  checking()
  if e == "PLAYER_ENTERING_WORLD" then C_Timer.After(0, checking) end
end)
