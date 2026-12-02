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
  ns.emit("scaling")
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

-- What this screen is (Devices.lua), and what suits it (Comfort.lua). With Autopilot on and no size chosen for a screen:
-- one that can be read from where it is looked at, worked out once per screen, device and kind of screen, and taken up again
-- with it. A size the player sets (here, in EllesmereUI or in the game) stands.
function ns.thisDevice()
  local w, h = physical()
  return ns.device(w, h, ns.livePad(), ns.screen().kind)
end
function ns.setKind(kind)
  local s = ns.screen()
  s.kind = kind
  s.auto, s.autoFor = nil, nil
  ns.autoSize()
  ns.emit("comfort")
end
local function active() return ns.on("comfort") and ns.ask("starterOn") and true or false end
-- how thin the interface is here (1: all of it) and the least size of text that is read, in units
function ns.thin() return active() and ns.number(ns.screen().thin, 1, 3, 1) or 1 end
function ns.readSize()
  if not active() then return 0 end
  local d = ns.thisDevice()
  return ns.readable(UIParent:GetScale(), d.mm, d.cm)
end

-- a screen with no size worked out: the one another screen got does not stay
local function leave()
  local db = WindwardUIDB
  local was = db.sized and db.sized ~= ns.screenKey() and all()[db.sized]
  if not was then return end
  if type(was.auto) == "number" and db.sizeWas and math.abs(UIParent:GetScale() - was.auto) < 0.01 then setScale(db.sizeWas) end
  db.sized, db.sizeWas = nil, nil
end
local SIZING = 2 -- 2: EllesmereUI's chat is fitted to the screen and no longer holds the size down
local tries = 0
local function auto()
  if not active() or InCombatLockdown() then return end
  local s = ns.screen()
  if s.scale or WindwardUIDB.baseScale then return end
  if s.auto == false then return leave() end
  local d, w, h = ns.thisDevice(), physical()
  -- SIZING: raised when what decides the size changes, so that sizes worked out before are worked out again
  local for_ = ("%s %.1f %d %s s%d"):format(d.kind, d.diag, d.cm, ns.livePad() and "pad" or "kbm", SIZING)
  if not s.auto or s.autoFor ~= for_ then
    -- nothing has been arranged yet: too early to say what fits
    if not ns.ask("ready") then
      if tries < 10 then tries = tries + 1; C_Timer.After(1, ns.autoSize) end
      return
    end
    tries = 0
    local ok, v, thin = pcall(ns.comfort, d, function(v, dense) return ns.ask("fitsAt", v, w, h, dense) end)
    if not ok then plog("size ERR " .. tostring(v)) return end
    if s.auto and WindwardUIDB.sized == ns.screenKey() and math.abs(UIParent:GetScale() - s.auto) > 0.01 then
      s.auto = false -- changed by the player since
      return
    end
    s.auto, s.thin, s.autoFor = v, thin, for_
    WindwardUIDB.sized = WindwardUIDB.sized ~= ns.screenKey() and WindwardUIDB.sized or nil
    local _, why = ns.ask("fitsAt", v + 0.04, w, h, thin)
    plog(("size for %s (%s): %.2f thin %d read %.1f, larger: %s"):format(ns.screenKey(), for_, v, thin, ns.readable(v, d.mm, d.cm), tostring(why)))
  end
  if WindwardUIDB.sized == ns.screenKey() then
    if math.abs(UIParent:GetScale() - s.auto) > 0.01 then s.auto = false end -- changed by the player since
    return
  end
  -- a controller, and a resolution many screens have: it may be a TV, a phone or a handheld
  if d.guess and ns.livePad() and not s.told then
    s.told = true
    print(("|cff7cf29aWindwardUI|r This screen is taken for a %s of %d inches. If it is a TV, a phone or a handheld, say so: /windward screens"):format(d.name:lower(), math.floor(d.diag + 0.5)))
  end
  WindwardUIDB.sized = ns.screenKey()
  WindwardUIDB.sizeWas = WindwardUIDB.sizeWas or UIParent:GetScale()
  setScale(s.auto)
  ns.emit("comfort")
end
ns.autoSize = ns.guard("screens", auto)
function ns.unsize()
  local back = WindwardUIDB.sizeWas
  for _, s in pairs(all()) do s.auto, s.autoFor, s.thin = nil, nil, nil end
  WindwardUIDB.sized, WindwardUIDB.sizeWas = nil, nil
  if back then setScale(back) end
  ns.emit("comfort")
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
  if changed then
    ns.emit("screen")
    for _, t in ipairs({ 0, 0.3 }) do C_Timer.After(t, function() ns.emit("screen") end) end
  end
end
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "DISPLAY_SIZE_CHANGED", "PLAYER_REGEN_ENABLED" }) do ev:RegisterEvent(e) end
local checking = ns.guard("screens", check)
ev:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_REGEN_ENABLED" and not waiting then return end
  checking()
  if e == "PLAYER_ENTERING_WORLD" then
    C_Timer.After(0, checking)
    C_Timer.After(9, ns.autoSize)
  elseif e == "DISPLAY_SIZE_CHANGED" then
    C_Timer.After(1.5, ns.autoSize)
  end
end)
ns.hear("set", function(key, v)
  if key ~= "comfort" then return end
  if v then ns.autoSize() ns.emit("comfort") else ns.unsize() end
end)
