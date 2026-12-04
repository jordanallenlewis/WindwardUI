-- The game as it plays, on top of tests/wow.lua: time that runs (timers, OnUpdate, fades), frames with real places,
-- scales, layers and how visible they are, other players at a fire, auras, combat, controller presses that a frame takes
-- or lets through, tooltips, and EllesmereUI's chat. And watchers that see what a player would see go wrong: something
-- that jumps or pops instead of fading, something over the campfire card, something off the screen, something the game
-- would block in a fight, a word sent in the player's name, an error.
local M, object, events = WOW.M, WOW.object, WOW.events
local unpack = unpack or table.unpack

-------------------------------------------------------------------------------
-- Who is calling: the addon's own files (loaded by their names) or the world
-------------------------------------------------------------------------------
ADDON_FILES = ADDON_FILES or {}
local function byAddon(level)
  for l = level or 3, 8 do
    local i = debug.getinfo(l, "S")
    if not i then return nil end
    if ADDON_FILES[i.source] then return i.source end
  end
end

-------------------------------------------------------------------------------
-- Time
-------------------------------------------------------------------------------
NOW, STEP = 1000, 0
local due = {}
ERRORS = {}
local function fail(where, err)
  ERRORS[#ERRORS + 1] = where .. ": " .. tostring(err)
end
function GetTime() return NOW end
function GetServerTime() return math.floor(NOW) end
function date(fmt)
  local s = math.floor(NOW)
  if fmt and fmt:find("%%H") then return (fmt:gsub("%%H", ("%02d"):format(math.floor(s / 3600) % 24)):gsub("%%M", ("%02d"):format(math.floor(s / 60) % 60)):gsub("%%S", ("%02d"):format(s % 60))) end
  return "2026-12-02"
end
local function timer(d, f, every, n)
  local t = { at = NOW + math.max(0, d or 0), fn = f, every = every, n = n }
  t.Cancel, t.IsCancelled = function(self) (self or t).dead = true end, function(self) return (self or t).dead or false end
  due[#due + 1] = t
  return t
end
C_Timer = {
  After = function(d, f) timer(d, f) end,
  NewTimer = function(d, f) return timer(d, f) end,
  NewTicker = function(d, f, n) return timer(d, f, math.max(d, 0.001), n) end,
}

-------------------------------------------------------------------------------
-- Frames: places, scales, layers, how visible
-------------------------------------------------------------------------------
local STRATA = { WORLD = 0, BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
local REGION = { Texture = true, FontString = true, Line = true, MaskTexture = true }
function M.GetObjectType(o) return o._kind end
function M.IsObjectType(o, t) return o._kind == t or t == "Frame" and not REGION[o._kind] and o._kind ~= "AnimationGroup" and o._kind ~= "Animation" end
function M.GetParent(o) return o._parent end
function M.SetParent(o, p)
  if o._parent and o._parent._children then
    for i, c in ipairs(o._parent._children) do if c == o then table.remove(o._parent._children, i) break end end
  end
  o._parent = p
  if p then p._children = p._children or {}; table.insert(p._children, o) end
end
function M.GetChildren(o)
  local t = {}
  for _, c in ipairs(o._children or {}) do if not REGION[c._kind] and c._kind ~= "AnimationGroup" and c._kind ~= "Animation" then t[#t + 1] = c end end
  return unpack(t)
end
function M.GetRegions(o)
  local t = {}
  for _, c in ipairs(o._children or {}) do if REGION[c._kind] then t[#t + 1] = c end end
  return unpack(t)
end
function M.GetNumChildren(o) return select("#", M.GetChildren(o)) end
function M.GetDebugName(o) return o._name or ((o._parent and (o._parent._name or "?") or "?") .. "." .. o._kind) end

-- visible: shown, and all it hangs from
function M.IsVisible(o)
  local f = o
  while f do
    if not f._shown then return false end
    f = f._parent
  end
  return true
end
function M.SetAlpha(o, a) o._alpha = math.max(0, math.min(1, tonumber(a) or 1)) end
function M.GetAlpha(o) return o._alpha or 1 end
function M.SetScale(o, s) o._scale = s end
function M.GetScale(o) return o._scale or 1 end
function M.GetEffectiveScale(o)
  local s, f = 1, o
  while f do s = s * (f._scale or 1); f = f._parent end
  return s
end
function M.SetFrameStrata(o, s) if STRATA[s] then o._strata = s end end
function M.GetFrameStrata(o)
  local f = o
  while f do
    if f._strata then return f._strata end
    f = f._parent
  end
  return "MEDIUM"
end
function M.SetFrameLevel(o, l) o._level = l end
function M.GetFrameLevel(o) return o._level or (o._parent and o._parent ~= UIParent and M.GetFrameLevel(o._parent) + 1) or 1 end
function M.IsProtected(o) return o._protected or false, o._protected or false end
function M.IsForbidden() return false end

-- the places
local FRAC = function(p)
  p = p or "CENTER"
  return p:find("LEFT") and 0 or p:find("RIGHT") and 1 or 0.5, p:find("BOTTOM") and 0 or p:find("TOP") and 1 or 0.5
end
local function norm(o, pt, a, b, c, d)
  local rel, rp, x, y
  if type(a) == "number" or a == nil and b == nil then rel, rp, x, y = nil, pt, a, b
  elseif type(b) == "number" then rel, rp, x, y = a, pt, b, c
  else rel, rp, x, y = a, b or pt, c, d end
  if type(rel) == "string" then rel = _G[rel] end
  return { pt, rel or o._parent or UIParent, rp, x or 0, y or 0 }
end
-- In the game a call that the game guards for itself, from an addon, in a fight, is blocked
PROTECTED_CALLS = {}
local function guarded(o, what)
  if o._protected and COMBAT then
    local by = byAddon(4)
    if by then PROTECTED_CALLS[#PROTECTED_CALLS + 1] = ("%s:%s on %s"):format(by, what, M.GetDebugName(o)) end
  end
end
-- what the addon moves is watched from then on
WATCH, WATCHED = {}, {}
local function touched(o)
  if REGION[o._kind] or o._kind == "AnimationGroup" or o._kind == "Animation" then return end
  local by = byAddon(4)
  if by and not WATCHED[o] then WATCHED[o] = by; WATCH[#WATCH + 1] = o end
end
function M.SetPoint(o, pt, ...)
  guarded(o, "SetPoint"); touched(o)
  local p = norm(o, pt, ...)
  for i, q in ipairs(o._points) do if q[1] == pt then o._points[i] = p return end end
  o._points[#o._points + 1] = p
end
M.SetPointBase = M.SetPoint
function M.ClearAllPoints(o) guarded(o, "ClearAllPoints"); touched(o); o._points = {} end
M.ClearAllPointsBase = M.ClearAllPoints
function M.SetAllPoints(o, rel)
  touched(o)
  rel = rel or o._parent or UIParent
  o._points = { { "TOPLEFT", rel, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", rel, "BOTTOMRIGHT", 0, 0 } }
end
function M.GetNumPoints(o) return #o._points end
function M.SetClampedToScreen(o, v) o._clamped = v and true or false end
function M.IsClampedToScreen(o) return o._clamped or false end
function M.GetPoint(o, i)
  if o._restricted or (o._parent and o._parent._restricted) then error("GetPoint(): Can't measure restricted regions", 2) end
  local p = o._points[i or 1]
  if not p then return end
  return p[1], p[2], p[3], p[4], p[5]
end
local depth = 0
local function rect(o)
  if o == UIParent then return 0, 0, UIParent._w, UIParent._h end
  if o._rect then return unpack(o._rect) end
  if #o._points == 0 then return nil end
  depth = depth + 1
  if depth > 40 then depth = depth - 1; return nil end
  local es = M.GetEffectiveScale(o)
  local L, R, CX, B, T, CY
  for _, p in ipairs(o._points) do
    local rl, rb, rw, rh = rect(p[2])
    if not rl then depth = depth - 1; return nil end
    local k = M.GetEffectiveScale(p[2]) / es
    local rx, ry = FRAC(p[3])
    local ax, ay = (rl + rw * rx) * k + p[4], (rb + rh * ry) * k + p[5]
    local fx, fy = FRAC(p[1])
    if fx == 0 then L = ax elseif fx == 1 then R = ax else CX = ax end
    if fy == 0 then B = ay elseif fy == 1 then T = ay else CY = ay end
  end
  depth = depth - 1
  local text = o._kind == "FontString" and not o._wset
  local w = L and R and R - L or text and M.GetStringWidth(o) or o._w
  local h = B and T and T - B or text and M.GetStringHeight(o) or o._h
  local l = L or R and R - w or CX and CX - w / 2 or 0
  local b = B or T and T - h or CY and CY - h / 2 or 0
  if o._clamped then -- kept on the screen, as the game does
    local k = es / M.GetEffectiveScale(UIParent)
    local W, H = UIParent._w / k, UIParent._h / k
    l = math.max(0, math.min(l, W - w))
    b = math.max(0, math.min(b, H - h))
  end
  return l, b, w, h
end
-- As in the game: nameplates, what is in them and what hangs from them can be sized but not measured on the screen
local function restricted(o, n)
  n = (n or 0) + 1
  if n > 30 or o == nil or o == UIParent then return false end
  if o._restricted then return true end
  if o._parent and restricted(o._parent, n) then return true end
  for _, p in ipairs(o._points or {}) do if p[2] ~= o and restricted(p[2], n) then return true end end
  return false
end
local function measure(o, what)
  if restricted(o) then error((o._name or o._kind or "?") .. ":" .. what .. "(): Action[FrameMeasurement] failed because[Can't measure restricted regions]", 3) end
end
function M.GetRect(o) measure(o, "GetRect") return rect(o) end
function M.GetLeft(o) measure(o, "GetLeft") local l = rect(o); return l end
function M.GetBottom(o) measure(o, "GetBottom") local _, b = rect(o); return b end
function M.GetRight(o) measure(o, "GetRight") local l, _, w = rect(o); return l and l + w end
function M.GetTop(o) measure(o, "GetTop") local _, b, _, h = rect(o); return b and b + h end
function M.GetCenter(o) measure(o, "GetCenter") local l, b, w, h = rect(o); if l then return l + w / 2, b + h / 2 end end
function M.GetWidth(o) local l, _, w = rect(o); return l and w or o._w end
function M.GetHeight(o) local l, _, _, h = rect(o); return l and h or o._h end
function M.GetSize(o) return M.GetWidth(o), M.GetHeight(o) end
function M.SetSize(o, w, h) guarded(o, "SetSize"); touched(o); o._w, o._h, o._wset = w, h or w, true end
function M.SetWidth(o, w) guarded(o, "SetWidth"); touched(o); o._w, o._wset = w, true end
function M.SetHeight(o, h) guarded(o, "SetHeight"); touched(o); o._h = h end
local setScale = M.SetScale
function M.SetScale(o, s) guarded(o, "SetScale"); touched(o); setScale(o, s) end

-- on the screen, in the screen's own units: left, bottom, right, top
function screenRect(o)
  local l, b, w, h = rect(o)
  if not l then return nil end
  local k = M.GetEffectiveScale(o) / M.GetEffectiveScale(UIParent)
  return { l * k, b * k, (l + w) * k, (b + h) * k }
end
-- how visible on the screen: its own, those it hangs from, and fades that play
local function animated(o)
  local a = 1
  for _, g in ipairs(o._anims or {}) do
    if g._playing then
      local t = NOW - g._start
      for _, an in ipairs(g._list) do
        if an._from then
          local d = math.max(an._dur or 0, 0.0001)
          local p = math.min(1, math.max(0, (t - (an._delay or 0)) / d))
          a = a * (an._from + (an._to - an._from) * p)
        end
      end
    end
  end
  return a
end
function seenAlpha(o)
  local a, f = 1, o
  while f do
    if not f._shown then return 0 end
    a = a * (f._alpha or 1) * animated(f)
    f = f._parent
  end
  return a
end

function M.GetEffectiveAlpha(o)
  local a, f = 1, o
  while f do a = a * (f._alpha or 1); f = f._parent end
  return a
end

-- shown and hidden, as the game does it: protected in a fight
local show, hide = M.Show, M.Hide
function M.Show(o) guarded(o, "Show"); show(o) end
function M.Hide(o) guarded(o, "Hide"); hide(o) end
function M.SetShown(o, v) if v then M.Show(o) else M.Hide(o) end end

-- scripts: hooks come after what is there
function M.GetScript(o, n) return o._scripts[n] end
function M.HookScript(o, n, f)
  local old = o._scripts[n]
  o._scripts[n] = old and function(...) old(...); f(...) end or f
end
function M.HasScript() return true end

-- text
local function plainText(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "  ")) end
function M.SetFont(o, file, size, flags) o._font = { file, size or 12, flags or "" }; return true end
function M.GetFont(o) local f = o._font or { "f", 12, "" }; return f[1], f[2], f[3] end
function M.SetFontObject(o, f) o._font = f and f._font or o._font end
function M.SetText(o, s)
  o._text = tostring(s or "")
  if o._fs then o._fs._text = o._text end
  if o._scripts.OnTextChanged then o._scripts.OnTextChanged(o, false) end
end
function M.SetFormattedText(o, fmt, ...) M.SetText(o, fmt:format(...)) end
function M.GetText(o) return o._fs and o._fs._text or o._text end
function M.GetStringWidth(o)
  local size = o._font and o._font[2] or 12
  return #plainText(o._fs and o._fs._text or o._text) * size * 0.52
end
function M.GetUnboundedStringWidth(o) return M.GetStringWidth(o) end
function M.GetStringHeight(o) return (o._font and o._font[2] or 12) * 1.2 end
function M.IsTruncated(o)
  local _, _, w = rect(o)
  return w ~= nil and o._wset and M.GetStringWidth(o) > w + 1 or false
end
function M.CreateFontString(o, name, layer)
  local fs = object("FontString", name, o)
  fs._autow = true
  return fs
end
function M.CreateTexture(o, name, layer) return object("Texture", name, o) end
function M.CreateMaskTexture(o, name) return object("MaskTexture", name, o) end
function M.CreateLine(o, name) return object("Line", name, o) end
function M.GetFontString(o) o._fs = o._fs or object("FontString", nil, o); o._fs._autow = true; return o._fs end
function M.SetTexture(o, t) o._texture = t; return true end
function M.GetTexture(o) return o._texture end
function M.SetAtlas(o, a) o._atlas = a; return true end
function M.GetAtlas(o) return o._atlas end

-- animations
function M.CreateAnimationGroup(o)
  local g = object("AnimationGroup", nil, nil)
  g._owner, g._list = o, {}
  o._anims = o._anims or {}
  table.insert(o._anims, g)
  return g
end
function M.CreateAnimation(g, kind)
  local a = object("Animation", nil, nil)
  a._type = kind
  if kind == "Alpha" then a._from, a._to = 1, 1 end
  table.insert(g._list or {}, a)
  return a
end
function M.SetFromAlpha(a, v) a._from = v end
function M.SetToAlpha(a, v) a._to = v end
function M.SetDuration(a, d) a._dur = d end
function M.SetStartDelay(a, d) a._delay = d end
function M.GetDuration(a) return a._dur or 0 end
function M.Play(g) g._playing, g._start = true, NOW end
function M.Stop(g) g._playing = false end
function M.IsPlaying(g) return g._playing or false end
function M.Restart(g) M.Play(g) end
local function animEnd(g)
  local most = 0
  for _, a in ipairs(g._list or {}) do most = math.max(most, (a._dur or 0) + (a._delay or 0)) end
  return most
end

-- the controller
function M.EnableGamePadButton(o, on) o._pad = on and true or false end
function M.IsGamePadButtonEnabled(o) return o._pad or false end
function M.SetPropagateKeyboardInput(o, v)
  if COMBAT and byAddon(3) then PROTECTED_CALLS[#PROTECTED_CALLS + 1] = "SetPropagateKeyboardInput in a fight on " .. M.GetDebugName(o) end
  o._propagate = v and true or false
end
function M.GetPropagateKeyboardInput(o) return o._propagate end
function M.EnableMouse(o, v) o._mouse = v and true or false end
function M.IsMouseEnabled(o) return o._mouse or false end
function M.IsMouseOver(o)
  local r = screenRect(o)
  if not r then return false end
  local x, y = CURSOR[1], CURSOR[2]
  return x >= r[1] and x <= r[3] and y >= r[2] and y <= r[4]
end

-- the tooltip
function M.SetOwner(o, owner, anchor)
  o._owner, o._anchor = owner, anchor
  o._points = {}
  if owner and anchor then
    local below = tostring(anchor):find("BOTTOM")
    o._points = { below and { "TOP", owner, "BOTTOM", 0, -4 } or { "BOTTOM", owner, "TOP", 0, 4 } }
  end
end
function M.GetOwner(o) return o._owner end
function M.SetSpellByID(o, id) o._spell = id end
function M.AddLine() end
function M.ClearLines() end
function M.NumLines() return 1 end

-------------------------------------------------------------------------------
-- The screen
-------------------------------------------------------------------------------
UIParent._rect = nil
UIParent._scale = 1
REBASE = false
function screen(W, H, pw, ph)
  REBASE = true -- the moment the screen changes, everything is somewhere else: not a jump of the addon's
  UIParent._w, UIParent._h = W, H
  PIXELS = { pw or math.floor(W * 1.6), ph or math.floor(H * 1.6) }
end
screen(1601, 1200, 2732, 2048)
CURSOR = { -1000, -1000 }
function GetCursorPosition() return CURSOR[1], CURSOR[2] end
function GetScreenWidth() return UIParent._w end
function GetScreenHeight() return UIParent._h end
WorldFrame = object("Frame", "WorldFrame")
WorldFrame._rect = nil
WorldFrame._points = { { "TOPLEFT", UIParent, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", 0, 0 } }

-------------------------------------------------------------------------------
-- Units, auras, the world
-------------------------------------------------------------------------------
UNITS = { player = { name = "Windward", player = true, friend = true, auras = {}, debuffs = {}, level = 20, range = 0 } }
WORLD = { resting = false, moving = false, group = 0 }
COMBAT = false
function InCombatLockdown() return COMBAT end
local function U(u) return u and UNITS[u] end
function UnitExists(u) return U(u) ~= nil end
function UnitName(u) local x = U(u); return x and x.name end
function UnitFullName(u) local x = U(u); return x and x.name, "Forever" end
function UnitGUID(u) local x = U(u); return x and ("Player-91-" .. (x.name or "x")) end
function UnitIsPlayer(u) local x = U(u); return x ~= nil and x.player or false end
function UnitIsUnit(a, b) return U(a) ~= nil and U(a) == U(b) end
function UnitIsFriend(_, u) local x = U(u); return x ~= nil and (x.friend or false) end
function UnitCanAttack(_, u) local x = U(u); return x ~= nil and (x.enemy or false) end
function UnitIsDead(u) local x = U(u); return x ~= nil and (x.dead or false) end
function UnitIsDeadOrGhost(u) local x = U(u); return x ~= nil and (x.dead or false) end
function UnitIsInInteractRange(u) local x = U(u); return x ~= nil and (x.range or 99) <= 5 end
function UnitIsInteractable(u) local x = U(u); return x ~= nil and (x.talk or false) end
function UnitHasLootInteraction(u) local x = U(u); return x ~= nil and (x.loot or false) end
function UnitIsGameObject(u) local x = U(u); return x ~= nil and (x.object or false) end
function UnitInRange(u) local x = U(u); return x ~= nil and (x.range or 99) <= 40 end
function UnitAffectingCombat(u) return u == "player" and COMBAT end
function UnitLevel(u) local x = U(u); return x and x.level or 1 end
function UnitInVehicle() return false end
function UnitOnTaxi() return false end
function UnitClass() return "Warrior", "WARRIOR", 1 end
function CheckInteractDistance(u, i)
  local x = U(u)
  if not x then return false end
  return (x.range or 99) <= ({ 9.9, 11.11, 9.9, 28 })[i]
end
function IsResting() return WORLD.resting end
function IsPlayerMoving() return WORLD.moving end
function IsInGroup() return WORLD.group > 0 end
function IsInRaid() return false end
function IsInGuild() return false end
function IsInRaid() return false end
function GetNumGroupMembers() return WORLD.group end
function IsCurrentSpell() return false end
function SpellIsTargeting() return false end
function GetCursorInfo() return nil end
function HasOverrideActionBar() return false end
function HasVehicleActionBar() return false end
function HasExtraActionBar() return false end
local function auraList(u, filter)
  local x = U(u)
  if not x then return {} end
  return filter and filter:find("HARMFUL") and (x.debuffs or {}) or (x.auras or {})
end
C_UnitAuras = {
  GetAuraDataByIndex = function(u, i, filter) return auraList(u, filter)[i] end,
  GetPlayerAuraBySpellID = function(id) for _, a in ipairs(UNITS.player.auras) do if a.spellId == id then return a end end end,
  GetAuraDataBySpellName = function(u, name) for _, a in ipairs(auraList(u)) do if a.name == name then return a end end end,
}
-- a player, and their nameplate
local plates = {}
local nplate = 0
C_NamePlate = {
  GetNamePlates = function()
    local t = {}
    for _, p in ipairs(plates) do if UNITS[p.namePlateUnitToken] then t[#t + 1] = p end end
    return t
  end,
  GetNamePlateForUnit = function(u)
    local x = U(u)
    for _, p in ipairs(plates) do if x and UNITS[p.namePlateUnitToken] == x then return p end end
  end,
}
function addPlayer(name, t)
  nplate = nplate + 1
  local token = "nameplate" .. nplate
  local x = { name = name, player = true, friend = true, auras = {}, debuffs = {}, level = 20, range = 5 }
  for k, v in pairs(t or {}) do x[k] = v end
  UNITS[token] = x
  local p = object("Frame", "NamePlate" .. nplate, WorldFrame)
  p.namePlateUnitToken = token
  p._restricted = true
  p._w, p._h = 120, 20
  p._scale = x.scale -- the game scales each nameplate on its own, by distance and by its settings
  p._points = { { "CENTER", UIParent, "BOTTOMLEFT", (x.x or UIParent._w * 0.5) / (x.scale or 1), (x.y or UIParent._h * 0.45) / (x.scale or 1) } }
  if x.label then -- as nameplate addons draw them: the name over the bar, out of the plate's own rectangle
    local uf = object("Frame", nil, p)
    uf._points = { { "TOPLEFT", p, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 0 } }
    local fs = uf:CreateFontString(nil, "OVERLAY")
    fs:SetText(name)
    fs:SetFont("f", x.font or 14, "")
    fs:SetSize(110, (x.font or 14) * 1.2)
    fs:SetPoint("BOTTOM", p, "TOP", 0, 2)
    p.UnitFrame, p.label = uf, fs
  end
  plates[#plates + 1] = p
  fire("NAME_PLATE_UNIT_ADDED", token)
  return token, x, p
end
function removeUnit(token)
  UNITS[token] = nil
  fire("NAME_PLATE_UNIT_REMOVED", token)
end
function aura(u, spellId, t)
  local a = { spellId = spellId, name = "Aura " .. spellId, icon = 134400 + spellId % 100, duration = 0, expirationTime = 0, auraInstanceID = spellId }
  for k, v in pairs(t or {}) do a[k] = v end
  local list = UNITS[u].auras
  for i, b in ipairs(list) do if b.spellId == spellId then list[i] = a; fire("UNIT_AURA", u) return a end end
  list[#list + 1] = a
  fire("UNIT_AURA", u)
  return a
end
function unaura(u, spellId)
  local list = UNITS[u].auras
  for i, b in ipairs(list) do if b.spellId == spellId then table.remove(list, i) break end end
  fire("UNIT_AURA", u)
end
function combat(on)
  if on == COMBAT then return end
  if on then fire("PLAYER_REGEN_DISABLED"); COMBAT = true else COMBAT = false; fire("PLAYER_REGEN_ENABLED") end
end

-------------------------------------------------------------------------------
-- Chat, emotes: nothing is ever said for the player
-------------------------------------------------------------------------------
SENT, EMOTES, OPENED = {}, {}, {}
function SendChatMessage(...) SENT[#SENT + 1] = { ... } end
C_ChatInfo = { PerformEmote = function(t, who) EMOTES[#EMOTES + 1] = { t, who } end, SendAddonMessage = function() end }
function DoEmote(t, who) EMOTES[#EMOTES + 1] = { t, who } end
function ChatFrame_OpenChat(s) OPENED[#OPENED + 1] = s end
ChatFrameUtil = { OpenChat = ChatFrame_OpenChat }
NUM_CHAT_WINDOWS = 10
function GetChatWindowInfo(i) if i == 1 then return "General", 14 end end
function GetCurrentKeyBoardFocus() return FOCUSED end

-------------------------------------------------------------------------------
-- The controller
-------------------------------------------------------------------------------
DOWN = {}
local INDEX = { PAD1 = 0, PAD2 = 1, PAD3 = 2, PAD4 = 3, PADLSHOULDER = 4, PADRSHOULDER = 5, PADLTRIGGER = 6, PADRTRIGGER = 7,
  PADDUP = 8, PADDDOWN = 9, PADDLEFT = 10, PADDRIGHT = 11 }
C_GamePad = {
  GetActiveDeviceID = function() return 1 end,
  GetDeviceMappedState = function()
    local b = {}
    for k, i in pairs(INDEX) do b[i + 1] = DOWN[k] or false end
    return { buttons = b }
  end,
  ButtonBindingToIndex = function(b) return INDEX[b] end,
}
InputIconTextureSetUtility = { GetNormalActiveInputIconButtonTexture = function(k) return "pad-" .. k end }
C_Texture = { GetAtlasInfo = function(a) return type(a) == "string" and a:find("^pad%-") and { width = 64, height = 64 } or nil end }
GAME_GOT = {}
-- a press: the frames that listen, topmost first; one that does not let it through keeps it from the game
function press(b, hold)
  DOWN[b] = true
  local list = {}
  for _, o in ipairs(ALL) do
    if o._pad and o._scripts.OnGamePadButtonDown and M.IsVisible(o) then list[#list + 1] = o end
  end
  table.sort(list, function(a, c)
    local sa, sc = STRATA[M.GetFrameStrata(a)], STRATA[M.GetFrameStrata(c)]
    if sa ~= sc then return sa > sc end
    return M.GetFrameLevel(a) > M.GetFrameLevel(c)
  end)
  local kept = nil
  for _, o in ipairs(list) do
    local ok, err = pcall(o._scripts.OnGamePadButtonDown, o, b)
    if not ok then fail("press " .. b, err) end
    if o._propagate == false then kept = o break end
  end
  if not kept then GAME_GOT[#GAME_GOT + 1] = b end
  if hold then run(hold) end
  DOWN[b] = nil
  return kept
end
-- a key on the keyboard, to the frames that listen for keys
function key(k)
  for _, o in ipairs(ALL) do
    if o._scripts.OnKeyDown and M.IsVisible(o) then
      local ok, err = pcall(o._scripts.OnKeyDown, o, k)
      if not ok then fail("key " .. k, err) end
    end
  end
end
GamepadMode = { IsHUDBindingModifierDown = function() return DOWN.PADLSHOULDER and DOWN.PADRSHOULDER or false end, FrameControlsManager = { shownFrames = {} } }
function GetBindingKey(a) if a == "INTERACTTARGET" then return "F" end end
function GetBindingText(k) return k end

-------------------------------------------------------------------------------
-- A few more of the game's things
-------------------------------------------------------------------------------
issecretvalue = function(v) return SECRET ~= nil and v == SECRET end
function GetCVarBool(k) return CVARS and CVARS[k] or false end
C_CVar = { GetCVar = function() return "0" end, SetCVar = function() end, SetTempCVar = function() end, GetCVarBool = GetCVarBool }
function IsShiftKeyDown() return false end
function IsControlKeyDown() return false end
function IsAltKeyDown() return false end
GameFontNormal = object("Font", "GameFontNormal")
GameFontNormal._font = { "Fonts\\FRIZQT__.TTF", 12, "" }
for _, n in ipairs({ "GameTooltip", "EmbeddedItemTooltip", "ShoppingTooltip1", "ShoppingTooltip2" }) do
  local t = object("GameTooltip", n, UIParent)
  t._strata, t._w, t._h = "TOOLTIP", 220, 80
  hide(t)
end
UIErrorsFrame = object("MessageFrame", "UIErrorsFrame", UIParent)
UIErrorsFrame.AddMessage = function() end

-------------------------------------------------------------------------------
-- What is on the screen before the addon (as Jordan's interface has it, by default)
-------------------------------------------------------------------------------
local function frame(name, w, h, pt, x, y, t)
  local o = object(t and t.kind or "Frame", name, t and t.parent or UIParent)
  o._w, o._h = w, h
  o._points = { { pt, UIParent, pt, x, y } }
  if t then for k, v in pairs(t) do if k ~= "kind" and k ~= "parent" then o[k] = v end end end
  return o
end
FRAMES = {
  frame("ChatFrame1", 430, 180, "BOTTOMLEFT", 30, 40, { GetFading = function(o) return o._fading ~= false end, SetFading = function(o, v) o._fading = v end }),
  frame("GamepadMainActionBarFrame", 656, 202, "BOTTOM", 0, 20, { _protected = true }),
  frame("EllesmereUIPlayerAuraBars_Buffs", 360, 70, "TOPRIGHT", -240, -20),
  frame("EllesmereUIPlayerAuraBars_Debuffs", 240, 40, "TOPRIGHT", -240, -100),
  frame("EllesmereUIUnitFrames_Player", 278, 120, "BOTTOM", -420, 260),
  frame("EllesmereUIUnitFrames_Target", 278, 120, "BOTTOM", 420, 260),
  frame("OpenMapMinimapFrame", 220, 220, "TOPRIGHT", -20, -20),
  frame("Minimap", 200, 200, "TOPRIGHT", -30, -30),
  frame("ObjectiveTrackerFrame", 260, 400, "RIGHT", -30, 0),
  frame("MicroMenuContainer", 300, 36, "BOTTOMRIGHT", -20, 20),
  frame("EllesmereEAB_XPBar", 600, 10, "TOP", 0, 0),
  frame("TalentMicroButtonAlert", 220, 60, "BOTTOMRIGHT", -40, 70),
}
-- the game's help tips: frames from a pool, without names
do
  local tip = object("Frame", nil, UIParent)
  tip._w, tip._h = 240, 70
  tip._points = { { "BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -60, 120 } }
  HELP_TIP = tip
  HelpTip = { framePool = { EnumerateActive = function()
    local done = false
    return function() if done or not tip:IsShown() then return nil end done = true return tip end
  end } }
end
ChatFrame1EditBox = object("EditBox", "ChatFrame1EditBox", UIParent)
ChatFrame1EditBox._w, ChatFrame1EditBox._h = 430, 26
ChatFrame1EditBox._points = { { "TOPLEFT", ChatFrame1, "BOTTOMLEFT", 0, -4 }, { "TOPRIGHT", ChatFrame1, "BOTTOMRIGHT", 0, -4 } }
GeneralDockManager = object("Frame", "GeneralDockManager", UIParent)
GeneralDockManager._h = 24
GeneralDockManager._points = { { "BOTTOMLEFT", ChatFrame1, "TOPLEFT", 0, 4 }, { "BOTTOMRIGHT", ChatFrame1, "TOPRIGHT", 0, 4 } }

-- EllesmereUI's chat: it keeps the chat where its saved spot says, at its saved size; its panel is a frame of its own
function ellesmereChat()
  local chat = { chatPosition = { point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 30, y = 40 }, chatSize = { w = 430, h = 180 }, chatFontSize = 14,
    editBoxFontSize = 13, idleFadeEnabled = true }
  _ECHAT_DB = { profile = { chat = chat } }
  EllesmereUI = EllesmereUI or {}
  EllesmereUI.RequestVisibilityUpdate = function() end
  EllesmereUI.SetChatWindowSize = function() end
  local panel = object("Frame", nil, UIParent)
  panel._strata = "BACKGROUND"
  local bg = M.CreateTexture(panel)
  bg._w, bg._h = 10, 10
  bg._points = { { "TOPLEFT", panel, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0 } }
  ECHAT_PANEL = panel
  -- its tabs: a nameless bar of their own above the chat
  local tabs = object("Frame", nil, UIParent)
  local tb = M.CreateTexture(tabs)
  tb._points = { { "TOPLEFT", tabs, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", tabs, "BOTTOMRIGHT", 0, 0 } }
  ECHAT_TABS = tabs
  -- its own message frame on the panel: lines stand on its bottom edge, its FontStringContainer clips them (setAllPoints)
  local smf = object("ScrollingMessageFrame", nil, panel)
  smf.isScrollingMessageFrame = true
  smf._points = { { "TOPLEFT", panel, "TOPLEFT", 6, -6 }, { "BOTTOMRIGHT", panel, "BOTTOMRIGHT", -6, 6 } }
  smf.FontStringContainer = object("Frame", nil, smf)
  smf.FontStringContainer._points = { { "TOPLEFT", smf, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", smf, "BOTTOMRIGHT", 0, 0 } }
  ECHAT_SMF = smf
  local cfd = {}
  EllesmereUI._chatCFD = function(cf) cfd[cf] = cfd[cf] or {}; return cfd[cf] end
  EllesmereUI._chatCFD(ChatFrame1).bg = panel
  function _ECHAT_RefreshAll()
    local p, s = chat.chatPosition, chat.chatSize or { w = 430, h = 180 }
    show(ChatFrame1)
    ChatFrame1._points = { { p.point, UIParent, p.relPoint, p.x, p.y } }
    ChatFrame1._w, ChatFrame1._h = s.w, s.h
    local r = screenRect(ChatFrame1)
    panel._points = { { "BOTTOMLEFT", UIParent, "BOTTOMLEFT", r[1] - 6, r[2] - 6 } }
    panel._w, panel._h = r[3] - r[1] + 12, r[4] - r[2] + 12
    tabs._points = { { "BOTTOMLEFT", UIParent, "BOTTOMLEFT", r[1], r[4] + 4 } }
    tabs._w, tabs._h = r[3] - r[1], 24
  end
  _ECHAT_RefreshAll()
  LOADED = LOADED or {}
  LOADED.EllesmereUIChat, LOADED.EllesmereUI = true, true
  return chat
end
LOADED = {}
C_AddOns.IsAddOnLoaded = function(n) return LOADED[n] or false end
C_AddOns.DoesAddOnExist = function(n) return LOADED[n] ~= nil end
C_AddOns.GetAddOnEnableState = function(n) return LOADED[n] and 2 or 0 end

-------------------------------------------------------------------------------
-- Running, and watching
-------------------------------------------------------------------------------
POPS, POPINS, COVERS, OFFSCREEN = {}, {}, {}, {}
COVER_CHECK = {} -- frames nothing may lie over
local last = {}
local noted = {}
local function note(list, key, s)
  if noted[key] then return end
  noted[key] = true
  list[#list + 1] = s
end
local function name(o) return M.GetDebugName(o) end
local function watch()
  if REBASE then last, REBASE = {}, false end
  -- what the addon moves: never a jump while it can be seen, never there or gone at once
  for _, o in ipairs(WATCH) do
    local vis = M.IsVisible(o)
    local a = seenAlpha(o)
    local r = vis and screenRect(o) or nil
    local was = last[o]
    if was and r and was.r and not o._exempt then
      local d = math.max(math.abs(r[1] - was.r[1]), math.abs(r[2] - was.r[2]), math.abs(r[3] - was.r[3]), math.abs(r[4] - was.r[4]))
      if d > 2 and math.min(a, was.a) > 0.15 then
        note(POPS, "pop " .. name(o) .. STEP, ("%s jumped %.0f while %.2f visible (moved by %s)"):format(name(o), d, math.min(a, was.a), WATCHED[o] or "?"))
      end
    end
    if was and not o._exempt then
      if not was.vis and vis and a > 0.5 then note(POPINS, "in " .. name(o) .. STEP, ("%s came at once at %.2f"):format(name(o), a)) end
      if was.vis and not vis and was.a > 0.5 then note(POPINS, "out " .. name(o) .. STEP, ("%s went at once from %.2f"):format(name(o), was.a)) end
    end
    -- every change seen, for the scenes that ask how things move together
    if TIMELINE and was and not o._exempt then
      local moved = (r == nil) ~= (was.r == nil) or (r and was.r and math.max(math.abs(r[1] - was.r[1]), math.abs(r[2] - was.r[2]),
        math.abs(r[3] - was.r[3]), math.abs(r[4] - was.r[4])) > 0.5)
      local faded = math.abs((vis and a or 0) - (was.vis and was.a or 0)) > 0.004
      if moved or faded then
        local n = name(o)
        TIMELINE[n] = TIMELINE[n] or {}
        table.insert(TIMELINE[n], NOW)
      end
    end
    last[o] = { r = r, a = a, vis = vis }
    -- WindwardUI's own frames stay on the screen
    if r and a > 0.05 and o._parent == UIParent and o._name and o._name:find("^WindwardUI") then
      local W, H = UIParent._w, UIParent._h
      if r[1] < -1 or r[2] < -1 or r[3] > W + 1 or r[4] > H + 1 then
        note(OFFSCREEN, "off " .. name(o), ("%s off the screen: %.0f %.0f %.0f %.0f"):format(name(o), r[1], r[2], r[3], r[4]))
      end
    end
  end
  -- nothing over what must be seen
  for _, t in ipairs(COVER_CHECK) do
    if M.IsVisible(t) and seenAlpha(t) > 0.5 then
      local tr = screenRect(t)
      local ts = STRATA[M.GetFrameStrata(t)]
      for _, o in ipairs(ALL) do
        if o ~= t and not REGION[o._kind] and o._kind ~= "AnimationGroup" and o._kind ~= "Animation" and o._parent == UIParent
          and M.IsVisible(o) and STRATA[M.GetFrameStrata(o)] > ts and seenAlpha(o) > 0.05 then
          local r = screenRect(o)
          if r and tr and r[1] < tr[3] - 1 and r[3] > tr[1] + 1 and r[2] < tr[4] - 1 and r[4] > tr[2] + 1 then
            local owner = o._owner
            local own = false
            while owner do if owner == t then own = true break end owner = owner._parent end
            if not own then note(COVERS, "cover " .. name(o) .. name(t) .. math.floor(NOW), ("%s over %s"):format(name(o), name(t))) end
          end
        end
      end
    end
  end
end
-- one moment of the game: timers, then every frame that is shown
local function frameStep(dt)
  NOW = NOW + dt
  STEP = STEP + 1
  local list = due
  due = {}
  local keep = {}
  for _, t in ipairs(list) do
    if t.dead then
    elseif t.at <= NOW + 1e-9 then
      local ok, err = pcall(t.fn, t)
      if not ok then fail("timer", err) end
      if t.every and not t.dead then
        t.n = t.n and t.n - 1
        if not t.n or t.n > 0 then
          t.at = math.max(t.at + t.every, NOW + 1e-6)
          keep[#keep + 1] = t
        end
      end
    else
      keep[#keep + 1] = t
    end
  end
  for _, t in ipairs(due) do keep[#keep + 1] = t end
  due = keep
  local n = #ALL
  for i = 1, n do
    local o = ALL[i]
    local f = o._scripts and o._scripts.OnUpdate
    if f and o._shown and M.IsVisible(o) then
      local ok, err = pcall(f, o, dt)
      if not ok then fail("OnUpdate " .. name(o), err) end
    end
    if o._anims then
      for _, g in ipairs(o._anims) do
        if g._playing and NOW - g._start >= animEnd(g) then
          g._playing = false
          if g._scripts.OnFinished then pcall(g._scripts.OnFinished, g) end
        end
      end
    end
  end
  watch()
end
function run(seconds, fps)
  local dt = 1 / (fps or 30)
  local steps = math.max(1, math.floor(seconds / dt + 0.5))
  for _ = 1, steps do frameStep(dt) end
end
-- the event, to every frame that listens
function fire(e, ...)
  local list = {}
  for _, o in ipairs(events[e] or {}) do list[#list + 1] = o end
  for _, o in ipairs(list) do
    if o._scripts.OnEvent then
      local ok, err = pcall(o._scripts.OnEvent, o, e, ...)
      if not ok then fail("event " .. e, err) end
    end
  end
end
function M.RegisterUnitEvent(o, e) M.RegisterEvent(o, e) end
function M.IsEventRegistered(o, e) for _, x in ipairs(events[e] or {}) do if x == o then return true end end return false end
function M.UnregisterAllEvents(o) for _, l in pairs(events) do for i = #l, 1, -1 do if l[i] == o then table.remove(l, i) end end end end
function tick() run(0.5) end
function clearWatch()
  POPS, POPINS, COVERS, OFFSCREEN, PROTECTED_CALLS, ERRORS = {}, {}, {}, {}, {}, {}
  noted = {}
end
