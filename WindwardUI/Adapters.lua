-- Adapters: the only place that knows how another addon keeps the position of its frames. A frame one of them knows is
-- placed the way that addon's own mover would: its saved position is written and the addon puts the frame there. It is
-- not held in place afterwards, so nothing fights over it. What the addon had before is kept, once, and put back when
-- arranging is turned off.
--
-- Every writer gets the place as a rectangle in UIParent units (left, bottom, width, height) and returns true when the
-- addon took it.
local _, ns = ...

local function ratio(f) return f:GetEffectiveScale() / UIParent:GetEffectiveScale() end

-------------------------------------------------------------------------------
-- EllesmereUI: each Unlock Mode element saves its own position (PLUGINS_API.md, "Unlock Mode movers").
-------------------------------------------------------------------------------
-- The list of elements is EllesmereUI's own (a field starting with "_"): read here and nowhere else.
local function euiElements()
  local E = _G.EllesmereUI
  local list = E and rawget(E, "_unlockRegisteredElements")
  return type(list) == "table" and list or nil
end
local euiKeys, euiAt = setmetatable({}, { __mode = "k" }), -99
local function euiKey(f)
  local k = euiKeys[f]
  if k ~= nil or GetTime() - euiAt < 5 then return k or nil end
  euiAt = GetTime()
  for key, e in pairs(euiElements() or {}) do
    local get = type(e) == "table" and (e.getFrame or e.getFrameFn)
    if type(get) == "function" then
      local ok, fr = pcall(get, key)
      if ok and type(fr) == "table" then euiKeys[fr] = key end
    end
  end
  return euiKeys[f] or nil
end
local function eui(f, l, b, w, h)
  local E, key = _G.EllesmereUI, euiKey(f)
  if not (E and key and E.SaveBarPosition) then return false end
  if rawget(E, "_unlockActive") then return false end -- the player is arranging it by hand
  if E.IsUnlockAnchored and E.IsUnlockAnchored(key) then return false end -- it follows another element
  local W, H = UIParent:GetWidth(), UIParent:GetHeight()
  local cx, cy = l + w / 2 - W / 2, b + h / 2 - H / 2
  local ok = pcall(E.SaveBarPosition, key, "CENTER", "CENTER", cx, cy)
  if not ok then return false end
  local e = (euiElements() or {})[key]
  local apply = type(e) == "table" and (e.applyPosition or e.applyPos)
  if type(apply) == "function" then pcall(apply, key) end
  return true
end

-------------------------------------------------------------------------------
-- OpenMap Minimap: its center, from the bottom left of the screen, in its own units. Read once at login, so it is
-- also put there now.
-------------------------------------------------------------------------------
local function openMapMinimap(f, l, b, w, h)
  local db = _G.OpenMapMinimapDB
  if type(db) ~= "table" then return false end
  local q = ratio(f)
  db.x, db.y = (l + w / 2) / q, (b + h / 2) / q
  f:ClearAllPoints()
  f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", db.x, db.y)
  return true
end

-------------------------------------------------------------------------------
-- Spoken: account-wide layout, top left from the bottom left of the screen, put there by its own RestoreLayout.
-------------------------------------------------------------------------------
local SPOKEN = { SpokenPlayerFrame = "Player", SpokenMinimalPlayerFrame = "Minimal", SpokenDialogueUIPlayerFrame = "DialogueUI" }
local function spoken(f, l, b, w, h)
  local s, key = _G.SpokenSettings, SPOKEN[f:GetName() or ""]
  local A = _G.SpokenEnv and _G.SpokenEnv.Addon
  if not (key and type(s) == "table" and type(s.global) == "table") then return false end
  s.global.Layout = type(s.global.Layout) == "table" and s.global.Layout or {}
  local was, q = s.global.Layout[key], ratio(f)
  s.global.Layout[key] = { left = l / q, top = (b + h) / q, width = type(was) == "table" and was.width or nil }
  if A and A.RestoreLayout then pcall(A.RestoreLayout, A, key, f) else
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l / q, (b + h) / q)
  end
  return true
end

-------------------------------------------------------------------------------
-- Shortest Path Forever's compass: its center from the bottom left, in screen units. Where the player dragged it, it
-- stays (Place.lua asks before it places it).
-------------------------------------------------------------------------------
local function compass(f, l, b, w, h)
  local db = _G.ShortestPathForeverDB
  if type(db) ~= "table" then return false end
  local q = ratio(f)
  db.compassX, db.compassY = l + w / 2, b + h / 2
  f:ClearAllPoints()
  f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", (l + w / 2) / q, (b + h / 2) / q)
  return true
end

-------------------------------------------------------------------------------
-- Better Forever XP: point, relative point and offsets in the bar's own units, read by its layout at every change.
-------------------------------------------------------------------------------
local function betterXp(f, l, b, w, h)
  local db = _G.BetterForeverXPDB
  if type(db) ~= "table" then return false end
  local q = ratio(f)
  db.point, db.relativePoint, db.x, db.y = "BOTTOMLEFT", "BOTTOMLEFT", l / q, b / q
  f:ClearAllPoints()
  f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l / q, b / q)
  return true
end

local BYNAME = { OpenMapMinimapFrame = openMapMinimap, ShortestPathForeverCompass = compass, BetterForeverXPBar = betterXp }
for n in pairs(SPOKEN) do BYNAME[n] = spoken end

-- whether the addon lets a frame be placed: an EllesmereUI element linked to another one follows that one instead
function ns.writable(f)
  if not ns.writerFor(f) then return false end
  local E, key = _G.EllesmereUI, euiKey(f)
  if key and E and E.IsUnlockAnchored and E.IsUnlockAnchored(key) then return false end
  return true
end

-- the writer for a frame, or nil: then it is not another addon's to place, and Place.lua sets it itself
function ns.writerFor(f)
  if type(f) ~= "table" or not f.GetName then return end
  local w = BYNAME[f:GetName() or ""]
  if w then return w end
  if euiKey(f) then return eui end
end

-- the rectangle a frame has with one point on UIParent, in UIParent units
function ns.rectAt(f, a, rp, x, y)
  local q = ratio(f)
  local w, h = f:GetWidth() * q, f:GetHeight() * q
  local fx, fy = ns.along(a)
  local gx, gy = ns.along(rp)
  return gx * UIParent:GetWidth() + x * q - fx * w, gy * UIParent:GetHeight() + y * q - fy * h, w, h
end

-- The place the addon had before the first write, by frame name: put back when arranging is turned off.
local function kept() WindwardUIDB.kept = type(WindwardUIDB.kept) == "table" and WindwardUIDB.kept or {} return WindwardUIDB.kept end
function ns.keptPoint(f)
  local k = f.GetName and kept()[f:GetName() or ""]
  if type(k) == "table" and type(k[1]) == "string" and type(k[3]) == "number" and type(k[4]) == "number" then return k end
end

local logged = setmetatable({}, { __mode = "k" })
-- place a frame through its addon: a, rp, x, y as for SetPoint on UIParent, in the frame's own units
function ns.writeThrough(f, a, rp, x, y)
  local w = ns.writerFor(f)
  if not w or InCombatLockdown() then return false end
  local n, before = f:GetName(), nil
  if n and not kept()[n] and f:GetNumPoints() == 1 then
    local pa, rel, prp, px, py = f:GetPoint(1)
    if rel == UIParent or rel == nil then before = { pa, prp, px, py } end
  end
  local l, b, wd, h = ns.rectAt(f, a, rp, x, y)
  local ok, took = pcall(w, f, l, b, wd, h)
  if ok and took and before then kept()[n] = before end
  local line = ("wrote %s %s %.0f,%.0f %.0fx%.0f"):format(tostring(n), ok and (took and "ok" or "refused") or ("ERR " .. tostring(took)), l, b, wd, h)
  if logged[n or f] ~= line then logged[n or f] = line; ns.plog(line) end
  return ok and took or false
end

-- arranging turned off: every frame back where its addon had it
function ns.giveBack()
  if InCombatLockdown() then return false end
  for n, k in pairs(kept()) do
    local f = _G[n]
    local w = f and ns.writerFor(f)
    if w and type(k[3]) == "number" then pcall(w, f, ns.rectAt(f, k[1], k[2], k[3], k[4])) end
    kept()[n] = nil
  end
  return true
end
