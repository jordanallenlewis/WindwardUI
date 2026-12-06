-- The layout on the screen: measures what is there, has Solve.lua work out where everything goes, and is the only one that
-- moves frames. Frames of other addons that are not known are obstacles. Saved positions of other addons and of Edit Mode
-- are never written.
local _, ns = ...
local plog, livePad = ns.plog, ns.livePad

local NAMES = ns.NAMES
-- Shortest Path Forever's arrow has no name: known by its parts. Where the player dragged it to, it stays.
local arrowFrame, arrowAt = nil, -99
function ns.arrowFrame()
  if not arrowFrame and GetTime() - arrowAt > 3 and C_AddOns.IsAddOnLoaded("ShortestPathForever") then
    arrowAt = GetTime()
    for _, f in ipairs({ UIParent:GetChildren() }) do
      if not f:IsForbidden() and not f:GetName() and f.Arrow and f.Icon and f.Progress and f.ArrivalTitle and f.MoverHint then
        arrowFrame = f
        break
      end
    end
  end
  return arrowFrame
end
local function wayFrame(k, any)
  local d, f = _G.ShortestPathForeverDB, nil
  if k == "arrow" then f = ns.arrowFrame() else f = _G.ShortestPathForeverCompass end
  if not f or any then return f end
  if type(d) == "table" and (type(d[k .. "X"]) == "number" or d[k] == false) then return end
  if not f:IsMouseEnabled() then return f end -- it is being dragged otherwise
end
ns.wayFrame = wayFrame
local PADONLY = { ring = true, rolls = true }
local function frameOf(k, any)
  if not any and ns.on("el_" .. k) == false then return end -- left to the player
  if PADONLY[k] and not livePad() then return end
  if k == "arrow" or k == "compass" then return wayFrame(k, any) end
  for _, n in ipairs(NAMES[k] or {}) do
    local f = _G[n]
    if f and k == "party" then
      f = f:GetParent()
      if f == UIParent then f = nil end
    end
    if f then return f end
  end
end
local CLUSTER, UNITS, IGNORE = ns.catalog.CLUSTER, ns.catalog.UNITS, ns.catalog.IGNORE
local SKIP = { ERB_MirrorBars = true, ERB_CallTotemBarFrame = true }

local placing, hooked, placed, base = false, {}, {}, {}
local function unlocked() return EllesmereUI and EllesmereUI._unlockActive end
-- bars with a protected frame anchored to them count as protected, although they do not say so
local AURAS = { EllesmereUIPlayerAuraBars_Buffs = true, EllesmereUIPlayerAuraBars_Debuffs = true }
local function canMove(f) return not (InCombatLockdown() and (f:IsProtected() or AURAS[f:GetName() or ""])) end
local function ratio(f) return f:GetEffectiveScale() / UIParent:GetEffectiveScale() end
local function rect(f)
  local l, b, w, h = f:GetRect()
  if not l then return end
  local k = ratio(f)
  return l * k, b * k, w * k, h * k
end
-- Edit Mode frames wrap SetPoint; their plain one (…Base) leaves Edit Mode's own state alone
local function setPoint(f, ...)
  if not canMove(f) then return end
  placing = true
  pcall(f.ClearAllPointsBase or f.ClearAllPoints, f)
  pcall(f.SetPointBase or f.SetPoint, f, ...)
  placing = false
end
local function replace(f)
  local p = placed[f]
  if p and not unlocked() then setPoint(f, p[1], p[2], p[3], p[4], p[5]) end
end
-- another addon that puts a frame back each time it is moved: after a while WindwardUI lets go of it
local fights, lost, clusterMoved, clusterWas, unitMoved = {}, {}, 0, 0, 0
local function fighting(f)
  local t, now = fights[f], GetTime()
  if not t or now ~= t[1] then t = { now, 0 }; fights[f] = t end
  t[2] = t[2] + 1
  if t[2] < 40 then return end -- all in one frame
  lost[f], placed[f] = true, nil
  plog("let go of " .. tostring(f:GetName()) .. ": another addon holds it")
  return true
end
-- EllesmereUI hangs its bars and unit frames on each other: one that follows another is told to go where that one was moved
-- to. Not a new base, or it would be moved by as much again each time.
local movedAt, FOLLOW = -9, 0.7 -- when the cluster was last moved to another place; how long others take to follow
local function along(f, b, y)
  if GetTime() - movedAt < FOLLOW then return true end
  local d = (y - b[4]) * ratio(f)
  for _, m in ipairs({ clusterMoved, clusterWas, clusterMoved - clusterWas, b.dy or 0 }) do
    if math.abs(m) > 1 and math.abs(d - m) < 3 then return true end
  end
end
local pending = {} -- on its way to a new place, under a fade: nothing else moves it meanwhile
local function pin(f, ...)
  if lost[f] then return end
  local was = placed[f]
  placed[f] = { ... }
  if not hooked[f] then
    hooked[f] = true
    hooksecurefunc(f, "SetPoint", function(self)
      if placing or not placed[self] or fighting(self) then return end
      -- its addon put it somewhere else (a new screen, another size): that is the new base
      local b, p = base[self], placed[self]
      if b and p then
        local a, rel, rp, x, y = self:GetPoint(1)
        if rel == UIParent and self:GetNumPoints() == 1 and (math.abs(x - p[4]) > 1.5 or math.abs(y - p[5]) > 1.5)
          and not (b.kind ~= "edge" and math.abs(b[3] - x) < 3 and along(self, b, y)) then
          if math.abs(b[3] - x) > 1.5 or math.abs(b[4] - y) > 1.5 then plog(("base %s %.0f,%.0f now %.0f,%.0f"):format(tostring(b.name), b[3], b[4], x, y)) end
          b[1], b[2], b[3], b[4] = a, rp, x, y
          if b.kind == "edge" then
            placed[self] = nil
            C_Timer.After(0, function() if not InCombatLockdown() and ns.edges then ns.edges() end end)
            return
          end
          placed[self] = { a, UIParent, rp, x, y + (b.dy or 0) / ratio(self) }
        end
      end
      replace(self)
    end)
  end
  local p = placed[f]
  -- somewhere else than before, on the screen: there with a quick fade, not a jump
  if was and (was[1] ~= p[1] or was[3] ~= p[3] or math.abs((was[4] or 0) - (p[4] or 0)) > 1 or math.abs((was[5] or 0) - (p[5] or 0)) > 1) then
    pending[f] = true
    ns.glide(f, function() pending[f] = nil; replace(f) end)
  elseif not pending[f] then
    replace(f)
  end
end

-- the visible part of the ability ring, from its icons
local function ringShape(ring)
  local l, b, w, h = rect(ring)
  if not l then return end
  local low, high, half = h, 0, 0
  local function walk(f, depth)
    if depth > 5 then return end
    for _, c in ipairs({ f:GetChildren() }) do
      pcall(function()
        if c:IsForbidden() or not c:IsVisible() then return end
        local n = c:GetName()
        if n and (n:find("Anchor$") or n:find("EditMode") or n:find("Particles")) then walk(c, depth + 1) return end
        local x, y, cw, ch = rect(c)
        local least, most = w * 0.021, w * 0.0915 -- the size of its icons
        if x and cw > least and ch > least and cw < most and ch < most then
          low, high = math.min(low, y - b), math.max(high, y + ch - b)
          half = math.max(half, math.abs(x - (l + w / 2)), math.abs(x + cw - (l + w / 2)))
        end
        walk(c, depth + 1)
      end)
    end
  end
  walk(ring, 1)
  if half == 0 then low, high, half = 0, h, w / 2 end
  -- button hints hang a little under the class action
  return { w = w, h = h, low = math.max(low, -h * 0.3), high = math.min(high, h), half = math.min(half, w / 2) }
end

local function match(n, list)
  for _, p in ipairs(list) do if n:find(p) then return true end end
end
-- frames of the cooldown cluster and unit frames that hang from UIParent, with their base anchor (taken once)
-- walks every frame of the game: costly, so only after a change of screen or size, or once in a while
local capturedAt, captureNow = -99, true
local function capture()
  if not captureNow and GetTime() - capturedAt < 60 then return end
  captureNow, capturedAt = false, GetTime()
  local f = EnumerateFrames()
  while f do
    pcall(function()
      if f:IsForbidden() or base[f] or f:GetNumPoints() ~= 1 then return end
      local a, rel, rp, x, y = f:GetPoint(1)
      if rel ~= UIParent then return end
      local p, kind, hops = f, nil, 0
      while p and p ~= UIParent and hops < 4 do
        local n = p:GetName()
        if n and SKIP[n] then return end
        if n and match(n, CLUSTER) then kind = "cluster" elseif n and match(n, UNITS) then kind = "unit" end
        if kind then break end
        p, hops = p:GetParent(), hops + 1
      end
      if not kind then return end
      local l, b, w, h = rect(f)
      if l and (w > UIParent:GetWidth() * 0.6 or h > UIParent:GetHeight() * 0.6) then return end
      base[f] = { a, rp, x, y, kind = kind, l = l, b = b, w = w, h = h, name = f:GetName() }
    end)
    f = EnumerateFrames(f)
  end
end

-- The screen or the interface size changes: EllesmereUI puts its bars anew, some of them where the one they hang on is at
-- that moment. So all of them go home first, are let go of until that is done, and where they are then is home.
local settle, unsettled = -9, false
local SETTLE = 0.8
local function release()
  if InCombatLockdown() then return end
  settle, unsettled = GetTime() + SETTLE, true
  for f, b in pairs(base) do
    if b.kind ~= "edge" and placed[f] then
      placed[f], b.dy = nil, 0
      setPoint(f, b[1], UIParent, b[2], b[3], b[4])
    end
  end
  clusterWas, clusterMoved, unitMoved = 0, 0, 0
end
local function home()
  if not unsettled then return end
  unsettled = false
  for f, b in pairs(base) do
    if b.kind ~= "edge" and f:GetNumPoints() == 1 then
      local a, rel, rp, x, y = f:GetPoint(1)
      if rel == UIParent then b[1], b[2], b[3], b[4] = a, rp, x, y end
    end
  end
end

-- The quest list, called up with a controller over the focused quest (Focus.lua): where that quest is shown, worked out
-- with everything else under the minimap, so it lines up with the map whatever the screen and size. Its Edit Mode place
-- was made for one interface size and runs under the map at another.
local function questSpot(f, w, h)
  local r = f == _G.ObjectiveTrackerFrame and livePad() and ns.on("focus") and ns.questAt
  if r then return r[1] + r[3] - w, r[2] + r[4] - h end
end
-- frames on the edge of the screen, with the place their own addon or Edit Mode gives them: in from the margin
local function edges()
  local W, H, M = UIParent:GetWidth(), UIParent:GetHeight(), ns.margin()
  for _, n in ipairs(ns.catalog.EDGE) do
    local f = _G[n]
    if f and not base[f] and not f:IsForbidden() and f:GetNumPoints() == 1 and f:GetLeft() then
      local a, rel, rp, x, y = f:GetPoint(1)
      local l, b, w, h = rect(f)
      if rel == UIParent then base[f] = { a, rp, x, y, kind = "edge", l = l, b = b, w = w, h = h, name = n } end
    end
    local b = f and base[f]
    if b and not lost[f] and f:GetNumPoints() == 1 and select(2, f:GetPoint(1)) == UIParent then
      local l, _, w, h = rect(f)
      local a, _, rp = f:GetPoint(1)
      local q = ratio(f)
      if l and a == b[1] and rp == b[2] and w < W * 0.5 then
        -- where its anchor says: the game keeps it on the screen, so where it is says nothing about an offset meant for another one
        local fx, fy = ns.along(a)
        local gx, gy = ns.along(rp)
        l = gx * W + b[3] * q - fx * w
        local y = gy * H + b[4] * q - fy * h
        local sx, sy = questSpot(f, w, h)
        local nx, ny = ns.inside(sx or l, sy or y, w, h, W, H, math.max(M, H * ns.thisDevice().corner), M)
        if math.abs(nx - l) > 0.5 or math.abs(ny - y) > 0.5 or placed[f] then
          b.dy = ny - y
          pin(f, a, UIParent, rp, b[3] + (nx - l) / q, b[4] + (ny - y) / q)
        end
      end
    end
  end
end
ns.edges = edges
ns.hear("arranged", function() if not InCombatLockdown() then edges() end end)
-- what is kept under the quest list by another addon looks again only when told: the list was moved
local listAt
function ns.listMoved()
  local f, c = _G.ObjectiveTrackerFrame, _G.ForeverTrackerCompanion
  if InCombatLockdown() or not f or not c or f:IsForbidden() or not c.GetScript then return end
  local l, b, w, h = rect(f)
  if not l then return end
  local at = ("%d,%d,%d,%d"):format(l, b, w, h)
  if at == listAt then return end
  listAt = at
  C_Timer.After(0.3, function()
    local go = c:GetScript("OnEvent")
    if go and not InCombatLockdown() then pcall(go, c, "EDIT_MODE_LAYOUTS_UPDATED") end
  end)
end

local function size(f)
  local _, _, w, h = rect(f)
  return w and w > 1 and h > 1 and { w, h } or nil
end

-- What was made smaller to fit is measured as large as it was, or it could never grow again on another screen. A size that
-- is not the one given here is the player's, or its addon's.
local shrunk = setmetatable({}, { __mode = "k" })
local function ownSize(f)
  local z, e = size(f), shrunk[f]
  if not e or not z then return z end
  if math.abs(f:GetWidth() - e.w) > 1 or math.abs(f:GetHeight() - e.h) > 1 then shrunk[f] = nil return z end
  local q = ratio(f)
  return { e.w0 * q, e.h0 * q }
end
local function fitTo(f, r, q)
  local w, h = r[3] / q, r[4] / q
  local w0, h0 = f:GetWidth(), f:GetHeight()
  if math.abs(w0 - w) <= 1 and math.abs(h0 - h) <= 1 then return end
  local e = shrunk[f]
  if e then w0, h0 = e.w0, e.h0 end
  shrunk[f] = { w0 = w0, h0 = h0, w = w, h = h }
  -- with the move, under the same quick fade (Stage.lua)
  ns.glide(f, function()
    if math.abs(f:GetWidth() - w) > 1 then f:SetWidth(w) end
    if math.abs(f:GetHeight() - h) > 1 then f:SetHeight(h) end
    if shrunk[f] then shrunk[f].w, shrunk[f].h = f:GetWidth(), f:GetHeight() end
  end)
end

-- frames that already take up room: shown, of a sensible size, with something to see, and not ours to place
local STRATA = { BACKGROUND = true, LOW = true, MEDIUM = true }
local function seen(f, depth)
  for _, g in ipairs({ f:GetRegions() }) do
    if g:IsVisible() and ns.alpha(g) > 0.05 and (g:GetWidth() or 0) > 4 then return true end
  end
  if depth > 0 then
    for _, c in ipairs({ f:GetChildren() }) do
      if not c:IsForbidden() and c:IsVisible() and ns.alpha(c) > 0.05 and seen(c, depth - 1) then return true end
    end
  end
end
ns.seen = function(f)
  local ok, v = pcall(seen, f, 3)
  return ok and v or false
end
local function obstacles(mine)
  local list, W, H = {}, UIParent:GetWidth(), UIParent:GetHeight()
  -- the chat's own frames (EllesmereUI's panel, tabs and line are nameless frames of their own) move with it: never in its way
  local chatOwn = {}
  for _, c in ipairs(ns.ask("chatFrames") or {}) do chatOwn[c] = true end
  for _, f in ipairs({ UIParent:GetChildren() }) do
    pcall(function()
      if f:IsForbidden() or mine[f] or base[f] or chatOwn[f] or not f:IsVisible() or ns.stage.own(f) < 0.1 or not STRATA[f:GetFrameStrata()] then return end
      local n = f:GetName() or ""
      if match(n, IGNORE) or (UIPanelWindows and UIPanelWindows[n]) then return end
      local l, b, w, h = rect(f)
      if not l or w < 16 or h < 12 or w > W * 0.5 or h > H * 0.6 then return end
      if l + w < 2 or b + h < 2 or l > W - 2 or b > H - 2 or not seen(f, 3) then return end
      -- things around the middle of the screen come and go: only the edges matter
      local cx, cy = l + w / 2, b + h / 2
      if math.abs(cx - W / 2) < W * 0.12 and math.abs(cy - H / 2) < H * 0.25 then return end
      list[#list + 1] = { l, b, w, h, n }
    end)
  end
  return list
end

-- EllesmereUI's aura bars: the icons sit in a container the size of what is shown. Held by its middle instead of its
-- corner, they are centered whatever their number, in combat too. Addons may not read where a container is, nor hook it
-- without tainting the game's own aura code, so it is only told where to be: after each arranging, and after a fight.
local function auraBox(bar)
  if not (bar and bar:IsVisible()) then return end
  for _, c in ipairs({ bar:GetChildren() }) do
    if not c:IsForbidden() and (c.UpdateAllAuras or c:IsObjectType("AuraContainer")) then return c end
  end
end
function ns.canCentreAuras()
  local ok, c = pcall(auraBox, frameOf("buffs"))
  if not ok then plog("auras ERR " .. tostring(c)) end
  return ok and c and true or false
end
local function centreAuras()
  for _, k in ipairs({ "buffs", "debuffs" }) do
    local bar = frameOf(k)
    local c = auraBox(bar)
    if c and placed[bar] then
      c:ClearAllPoints()
      c:SetPoint("TOP", bar, "TOP", 0, 0)
    end
  end
end

-- how far the arrow's picture and text reach from its middle: sideways, up, down. It only grows, so that the text's
-- changes do not move everything else.
local reach
local function arrowExtent(f)
  pcall(function()
    local q = ratio(f)
    local ix, iy = f.Icon:GetCenter()
    local ax, ay = f.Arrow:GetCenter()
    local r = math.max(f.Icon:GetWidth(), f.Icon:GetHeight()) / 2
    if ix and ax then r = math.max(r, math.sqrt((ix - ax) ^ 2 + (iy - ay) ^ 2) + math.max(f.Arrow:GetWidth(), f.Arrow:GetHeight()) / 2) end
    local side, down = r, r
    for _, t in ipairs({ f.Distance, f.Progress, f.Lines, f.ArrivalTitle, f.ArrivalLines }) do
      if iy and t:IsShown() and (t:GetText() or "") ~= "" and t:GetBottom() then
        side = math.max(side, t:GetStringWidth() / 2)
        down = math.max(down, iy - t:GetBottom())
      end
    end
    local line = f.Distance:GetStringHeight()
    if not line or line <= 0 then line = r / 2 end
    down = math.max(down, r + line * 2.6) -- the distance and one more line, at least
    local step = 10 * ns.unit()
    local function up(v) return math.ceil(v * q / step) * step end
    if not reach or math.abs(reach.q - q) > 0.001 then reach = { 0, 0, 0, q = q } end
    reach[1], reach[2], reach[3] = math.max(reach[1], up(side)), math.max(reach[2], r * q), math.max(reach[3], up(down))
  end)
  return reach
end

-- How much of EllesmereUI's aura bar is in use. Where its icons are may not be read; how many there are may.
local lastN = {}
local function auraShown(k)
  local bar = frameOf(k, true)
  local z = bar and size(bar)
  if not z or not bar:IsVisible() or ns.ask("restAway", k) then return 0 end
  if not (bar:GetName() or ""):find("^EllesmereUI") then return z[2] end -- the game's own: as large as what it holds
  local n = 0
  local ok = pcall(function()
    while n < 60 and C_UnitAuras.GetAuraDataByIndex("player", n + 1, k == "buffs" and "HELPFUL" or "HARMFUL") do n = n + 1 end
    if k == "buffs" and GetWeaponEnchantInfo then
      local a, _, _, _, b = GetWeaponEnchantInfo()
      n = n + (a and 1 or 0) + (b and 1 or 0)
    end
  end)
  if ok then lastN[k] = n else n = lastN[k] or 99 end
  local cfg
  pcall(function()
    local db = _G.EllesmereUIDB
    cfg = db.profiles[db.activeProfile].addons.EllesmereUIUnitFrames.playerAuraBars[k == "buffs" and "defaultBuffs" or "defaultDebuffs"]
  end)
  cfg = type(cfg) == "table" and cfg or {}
  -- growing upward or sideways: all of it
  local dir = cfg.growDirection
  if dir == "UP" or dir == "DOWN" or dir == "CENTER_VERTICAL" then return n > 0 and z[2] or 0 end
  local per = math.max(1, tonumber(cfg.iconsPerRow) or k == "buffs" and 11 or 8)
  local rows = math.max(1, tonumber(cfg.maxRows) or k == "buffs" and 3 or 2)
  rows = math.min(rows, math.max(1, math.ceil((tonumber(cfg.maxTotal) or k == "buffs" and 32 or 16) / per)))
  local gap = (tonumber(cfg.rowSpacing) or 12) * ratio(bar)
  if gap * (rows - 1) >= z[2] * 0.8 then return z[2] end
  return math.min(z[2], ns.rowsHeight(z[2], rows, per, gap, n))
end

-- how far the chat's tabs, buttons and line reach past it: left, below, right, above
function ns.chatPad()
  local f = _G.ChatFrame1
  if not f then return end
  local l, b, w, h = rect(f)
  if not l then return end
  local most, p = UIParent:GetHeight() * 0.1, { 0, 0, 0, 0 }
  for _, n in ipairs({ "ChatFrame1Background", "ChatFrame1Tab", "ChatFrame1EditBox", "ChatFrameMenuButton", "ChatFrameChannelButton",
    "QuickJoinToastButton", "ChatFrame1ButtonFrame" }) do
    local o = _G[n]
    if type(o) == "table" and o.GetRect then
      pcall(function()
        if not o:IsShown() and n ~= "ChatFrame1EditBox" then return end
        local x, y, ow, oh = o:GetRect()
        local k = o.GetEffectiveScale and ratio(o) or ratio(f)
        x, y, ow, oh = x * k, y * k, ow * k, oh * k
        if ow > w * 1.6 or oh > h * 1.6 then return end
        local q = { l - x, b - y, x + ow - l - w, y + oh - b - h }
        for i = 1, 4 do if q[i] > p[i] and q[i] < most then p[i] = q[i] end end
      end)
    end
  end
  return p
end

-- what a camera island covers of the picture on a phone: the middle of either short side, as it can be held both ways
local function islands(W, H, d)
  local i = d.island
  if not i then return {} end
  local w, h = W * i[1], H * i[2]
  return { { 0, (H - h) / 2, w, h, "island" }, { W - w, (H - h) / 2, w, h, "island" } }
end
-- what the thinness leaves out
local function thinned(s, dense)
  for k, from in pairs(ns.catalog.THIN) do if dense >= from then s[k] = nil end end
  -- room for two loot rolls and two bosses, not for four and five
  if dense >= 2 and s.rolls then s.rolls = { s.rolls[1], s.rolls[2] / 2 } end
  if dense >= 2 and s.boss then s.boss = { s.boss[1], s.boss[2] * 0.42 } end
end
-- a map with a frame, over a quest list that stays where the game has it: no larger than the room between
local mmGave
local function mmFit(f, q)
  if f ~= _G.OpenMapMinimapFrame or InCombatLockdown() then return end
  local now = f:GetScale()
  local own = mmGave and math.abs(now - mmGave.gave) < 0.001 and mmGave.own or now
  local k = 1
  if q and not ns.on("bezel") then
    local _, qb, _, qh = rect(q)
    local _, _, _, h = rect(f)
    if qb and h then k = math.max(0.7, math.min(1, (UIParent:GetHeight() - (qb + qh) - ns.margin() - 4 * ns.unit()) / (h * own / now))) end
  end
  if math.abs(now - own * k) > 0.005 then ns.glide(f, function() f:SetScale(own * k) end) end
  mmGave = { own = own, gave = own * k }
end
local obsBefore
local function measure(dense)
  -- the base places again: on another screen they are elsewhere
  for f, b in pairs(base) do
    local l, y, w, h = rect(f)
    local a, rel, rp, px, py = f:GetPoint(1)
    if l and rel == UIParent and a == b[1] and rp == b[2] then
      b.l, b.b, b.w, b.h = l - (px - b[3]) * ratio(f), y - (py - b[4]) * ratio(f), w, h
    end
  end
  local s, mine, pad = { units = {} }, {}, livePad()
  for k in pairs(NAMES) do
    local f = frameOf(k)
    if f then
      mine[f] = true
      if k == "arrow" then
        local e = arrowExtent(f)
        s[k] = e and { e[1] * 2, e[2] + e[3] }
      elseif k ~= "ring" and k ~= "alerts" and k ~= "mm" then s[k] = ownSize(f) end
    end
  end
  local big = ns.ask("chatBig") -- people are together
  if big and s.chat then s.chat, s.chatMiddle = { s.chat[1] * big[1], s.chat[2] * big[2] }, true end
  s.chatPad, s.shown = ns.chatPad(), { buffs = auraShown("buffs"), debuffs = auraShown("debuffs") }
  if C_AddOns.IsAddOnLoaded("EllesmereUIChat") and _G.ChatFrame1:GetLeft() then
    -- EllesmereUI's chat: fitted to this screen from its own size, like any other; held where it is while people are together
    local own = not big and ns.ask("chatOwn")
    if own then
      local q = ratio(_G.ChatFrame1)
      s.chat, s.chatEUI = { own.w * q, own.h * q }, true
    else
      s.chatAt = { rect(_G.ChatFrame1) }
    end
  end
  local ring = frameOf("ring")
  if ring and ring:IsVisible() then s.ring = ringShape(ring) end
  local xp, rep = _G.EllesmereEAB_XPBar, _G.EllesmereEAB_RepBar
  if ns.on("xptop") then
    xp = ns.ask("xpBar")
    s.xp = xp and size(xp) or nil
    s.xpInset = ns.ask("xpInset", xp) or 0
    s.rep = rep and rep:IsShown() and size(rep) or nil
  end
  local mm = _G.OpenMapMinimapFrame
  if not (mm and mm:IsVisible()) then mm = _G.MinimapCluster end
  if not (mm and mm:IsVisible() and (mm:GetLeft() or 0) > 0) then mm = _G.Minimap end
  -- by its middle: a map saved on a narrower screen can sit with its left edge just short of the middle on a wider one
  if mm and mm:IsVisible() and (placed[mm] or (mm:GetLeft() or 0) + (mm:GetWidth() or 0) / 2 > UIParent:GetWidth() / 2) then
    local q = _G.ObjectiveTrackerFrame
    mmFit(mm, q and not (pad and ns.on("focus")) and q:IsVisible() and (q:GetLeft() or 0) > UIParent:GetWidth() / 2 and q or nil)
    s.mm = { rect(mm) }
    s.mmMove = mm == frameOf("mm") and not lost[mm] or nil
    local ml, mb, mw, mh
    if s.mmMove and ns.on("bezel") and _G.Minimap and _G.Minimap:IsVisible() then ml, mb, mw, mh = rect(_G.Minimap) end
    if ml then s.mmInset = math.max(0, math.min(s.mm[4] * 0.17, s.mm[2] + s.mm[4] - mb - mh)) end
  end
  s.auraMiddle = ns.canCentreAuras() or nil
  s.wide = ns.on("wide") or nil
  local d = ns.thisDevice()
  if d.corner > 0 then s.side = UIParent:GetHeight() * d.corner end
  s.rested, s.restedAt = ns.ask("restedSize")
  -- the quest column under the minimap: the list (keyboard) or the focused quest (controller)
  local W = UIParent:GetWidth()
  local q = _G.ObjectiveTrackerFrame
  if pad and ns.on("focus") then
    s.quest, s.questUnder = { ns.ask("focusSize") }, true
  elseif q and q:IsVisible() and (q:GetLeft() or 0) > W / 2 then
    s.quest = { rect(q) }
  end
  -- all five boss frames stack under the first
  local b1, b2, b5 = _G.EllesmereUIUnitFrames_Boss1, _G.EllesmereUIUnitFrames_Boss2, _G.EllesmereUIUnitFrames_Boss5
  if s.boss and b2 and b5 and b1:GetTop() and b2:GetTop() then
    s.boss[2] = s.boss[2] + math.abs(b1:GetTop() - b2:GetTop()) * ratio(b1) * 4
  end
  local d1, d2 = frameOf("dm1"), frameOf("dm2")
  s.dmShown = (d1 and d1:IsVisible()) or (d2 and d2:IsVisible()) or false
  local g = frameOf("group")
  s.groupShown = g and g:IsVisible() and IsInGroup() or false
  local cl, cb, cr, ct
  s.members = {}
  for f, b in pairs(base) do
    if b.l and b.h > 4 then
      if b.kind == "cluster" then
        cl, cb = math.min(cl or b.l, b.l), math.min(cb or b.b, b.b)
        cr, ct = math.max(cr or 0, b.l + b.w), math.max(ct or 0, b.b + b.h)
        -- a bar this character never fills (totems are a shaman's) does not hold the rest up; bars that fade out of a
        -- fight still count, since they are back the moment it starts
        local empty = b.name == "ERB_TotemBarFrame" and select(2, UnitClass("player")) ~= "SHAMAN"
        if not empty then s.members[#s.members + 1] = { b.l, b.b, b.w, b.h, b.name } end
      elseif b.name == "EllesmereUIUnitFrames_Player" or b.name == "EllesmereUIUnitFrames_Target" then
        s.units[b.name:find("Target") and "target" or "player"] = { b.l, b.b, b.w, b.h }
      end
    end
  end
  if cl then s.cluster = { cl, cb, cr - cl, ct - cb } end
  -- while a window has things out of sight, what was there before it opened counts
  local here = ("%.0f %.0f %s"):format(W, UIParent:GetHeight(), tostring(pad))
  if ns.ask("madeRoom") and obsBefore and obsBefore.here == here then
    s.obs = obsBefore
  else
    s.obs = obstacles(mine)
    s.obs.here = here
    obsBefore = s.obs
  end
  s.obs = { unpack(s.obs) }
  for _, o in ipairs(islands(W, UIParent:GetHeight(), d)) do s.obs[#s.obs + 1] = o end
  thinned(s, dense or ns.thin())
  return s
end

-- The last layout is kept for this screen size and input mode and put back as soon as the world loads, so nothing is
-- seen moving.
local function remember(W, H, out, engine)
  local scr = ns.screen()
  scr.layouts = scr.layouts or {}
  local dev = livePad() and "pad" or "kbm"
  local c = { W = W, H = H, pad = livePad(), M = ns.margin(), engine = engine, rects = {} }
  for k, r in pairs(out) do if type(r) == "table" and k ~= "bars" then c.rects[k] = { r[1], r[2], r[3], r[4] } end end
  for k in pairs(NAMES) do
    local f = frameOf(k)
    local p = f and placed[f]
    if p then c[k] = { p[1], p[3], p[4], p[5] } end
  end
  scr.layouts[dev] = c
end
local function replay(again)
  local all = WindwardUIDB and ns.screen().layouts
  local c = all and all[livePad() and "pad" or "kbm"]
  if type(c) ~= "table" or not c.W or not c.H or unlocked() or InCombatLockdown() or not ns.on("layout") then return end
  if math.abs(c.W - UIParent:GetWidth()) > 1 or math.abs(c.H - UIParent:GetHeight()) > 1 then return end
  for k in pairs(NAMES) do
    local f, p = frameOf(k), c[k]
    if f and p and (again or not placed[f]) then pin(f, p[1], UIParent, p[2], p[3], p[4]) end
  end
end

ns.replayLayout = replay

-- the places of a layout an older engine made for this very screen, device, size and margin
local function older(W, H)
  local all = ns.screen().layouts
  local c = all and all[livePad() and "pad" or "kbm"]
  if type(c) ~= "table" or type(c.rects) ~= "table" or not c.engine or c.engine == ns.ENGINE then return end
  if math.abs((c.W or 0) - W) > 1 or math.abs((c.H or 0) - H) > 1 or c.M ~= ns.margin() then return end
  return c.rects, c.engine
end
-- asked for by the player: these arrange afresh
local FRESH = { menu = true, share = true, refresh = true, margin = true, size = true, copy = true, defaults = true }

local done
local TOPLEFT = { boss = true, group = true, party = true, speech = true }
local TOPRIGHT = { buffs = true, debuffs = true, mm = true }
-- a moment after arranging: anything that ended up out of sight goes back to where its addon has it
local function verify()
  local W, H = UIParent:GetWidth(), UIParent:GetHeight()
  for f in pairs(placed) do
    local l, b, w, h = rect(f)
    if l and f:IsVisible() and (l + w / 2 < 0 or b + h / 2 < 0 or l + w / 2 > W or b + h / 2 > H) then
      lost[f], placed[f] = true, nil
      plog(("out of sight %s %.0f,%.0f %.0fx%.0f"):format(tostring(f:GetName()), l, b, w, h))
    end
  end
end
local function apply(why)
  if unlocked() or InCombatLockdown() or not ns.on("layout") then return end
  local wait = settle - GetTime()
  if wait > 0 and wait <= SETTLE then
    C_Timer.After(wait + 0.05, function() ns.applyLayout(why) end)
    return
  end
  home()
  capture()
  edges()
  ns.listMoved()
  local W, H = UIParent:GetWidth(), UIParent:GetHeight()
  local s = measure()
  local keep, from
  if not FRESH[why] then keep, from = older(W, H) end
  local out = ns.solve(W, H, ns.margin(), s, keep, ns.wants())
  if math.abs(out.clusterDy - clusterMoved) > 1 or math.abs(out.unitDy - unitMoved) > 1 then
    clusterWas, clusterMoved, unitMoved, movedAt = clusterMoved, out.clusterDy, out.unitDy, GetTime()
  end
  for k in pairs(NAMES) do
    local f, r = frameOf(k), out[k]
    if f and r and k == "chat" and s.chatEUI then
      ns.ask("placeEuiChat", r)
    elseif f and r then
      local q = ratio(f)
      -- a minimap that is held on screen may reach above it by its header
      if k == "mm" and s.mmInset and canMove(f) then f:SetClampRectInsets(0, 0, -s.mmInset / q, 0) end
      if TOPLEFT[k] then
        pin(f, "TOPLEFT", UIParent, "BOTTOMLEFT", r[1] / q, (r[2] + r[4]) / q)
      elseif TOPRIGHT[k] then
        pin(f, "TOPRIGHT", UIParent, "BOTTOMLEFT", (r[1] + r[3]) / q, (r[2] + r[4]) / q)
      elseif k == "arrow" then
        local e = arrowExtent(f)
        pin(f, "CENTER", UIParent, "BOTTOMLEFT", (r[1] + e[1]) / q, (r[2] + e[3]) / q)
      elseif k == "ring" or k == "errors" then
        pin(f, "BOTTOM", UIParent, "BOTTOM", 0, r[2] / q)
        if k == "errors" then fitTo(f, r, q) end
      elseif k == "tip" then
        pin(f, "BOTTOMRIGHT", UIParent, "BOTTOMLEFT", (r[1] + r[3]) / q, r[2] / q)
      else
        pin(f, "BOTTOMLEFT", UIParent, "BOTTOMLEFT", r[1] / q, r[2] / q)
        if k == "chat" then fitTo(f, r, q) end
      end
    end
  end
  local n = 0
  for f, b in pairs(base) do
    n = n + 1
    local dy = b.kind ~= "edge" and (b.kind == "unit" and out.unitDy or (s.clusterLow and s.clusterLow[b.name] and 0)
      or out.clusterDy) / ratio(f) or 0
    if b.kind ~= "edge" then b.dy = dy * ratio(f) end
    if b.kind ~= "edge" and (dy ~= 0 or placed[f]) then pin(f, b[1], UIParent, b[2], b[3], b[4] + dy) end
  end
  if s.auraMiddle then
    local ok, err = pcall(centreAuras)
    if not ok then plog("auras ERR " .. tostring(err)) end
  end
  ns.questAt = out.quest
  ns.lastOut = out
  ns.ringAt = s.ring and { W / 2 - s.ring.half, out.ring[2] + s.ring.low, W / 2 + s.ring.half, out.ring[2] + s.ring.high } or nil
  ns.hung = out.bars and { bars = out.bars, from = out.barsFrom, gap = 6 * ns.unit(H) } or nil
  ns.emit("arranged")
  remember(W, H, out, from or ns.ENGINE)
  ns.keptLayout = from
  local rep = {}
  for k, v in pairs(out) do
    if type(v) == "table" and k ~= "bars" then rep[#rep + 1] = ("%s %.0f,%.0f %.0fx%.0f"):format(k, v[1], v[2], v[3], v[4]) end
  end
  for _, o in ipairs(s.obs) do rep[#rep + 1] = ("obstacle %s %.0f,%.0f %.0fx%.0f"):format(o[5], o[1], o[2], o[3], o[4]) end
  if s.cluster then rep[#rep + 1] = ("cluster %.0f,%.0f %.0fx%.0f moved %.0f"):format(s.cluster[1], s.cluster[2], s.cluster[3], s.cluster[4], out.clusterDy) end
  for _, b in pairs(base) do
    if b.kind == "cluster" and b.l then rep[#rep + 1] = ("member %s %.0f,%.0f %.0fx%.0f"):format(tostring(b.name), b.l, b.b, b.w, b.h) end
  end
  for k, u in pairs(s.units) do rep[#rep + 1] = ("unit %s %.0f,%.0f %.0fx%.0f moved %.0f"):format(k, u[1], u[2], u[3], u[4], out.unitDy) end
  WindwardUIDB.report = rep
  local line = ("layout %s %.0fx%.0f ring %s cluster %.0f units %.0f base %d obstacles %d"):format(livePad() and "pad" or "kbm", W, H,
    s.ring and ("%.0f..%.0f half %.0f"):format(s.ring.low, s.ring.high, s.ring.half) or "none", out.clusterDy, out.unitDy, n, #s.obs)
  if line ~= done then done = line; plog(line .. " " .. why) end
end
local arranging, checking = ns.guard("arranging", apply), ns.guard("checking", verify)
function ns.applyLayout(why)
  arranging(why)
  C_Timer.After(2, checking)
end
-- where the player has the elements that are left to them
function ns.placedByHand()
  local t = {}
  for k in pairs(ns.PLACEABLE) do
    local f = ns.on("el_" .. k) == false and frameOf(k, true)
    local l, b, w, h
    if f then l, b, w, h = rect(f) end
    if l and l > -50 and b > -50 then t[k] = ns.asPlace(UIParent:GetWidth(), UIParent:GetHeight(), l, b, w, h) end
  end
  return t
end
-- whether everything still fits at another interface size, on a screen of this many pixels
function ns.fitsAt(v, pw, ph, dense)
  home()
  capture()
  local s, W0, H0 = measure(dense), UIParent:GetWidth(), UIParent:GetHeight()
  local H = 768 / v
  local W = H * pw / ph
  local function centred(r) return { r[1] + (W - W0) / 2, r[2] + (H - H0) / 2, r[3], r[4] } end
  if s.cluster then s.cluster = centred(s.cluster) end
  for k, u in pairs(s.units) do s.units[k] = centred(u) end
  if s.mm then s.mm = { s.mm[1] + W - W0, s.mm[2] + H - H0, s.mm[3], s.mm[4] } end
  if s.quest and not s.questUnder then s.quest = { s.quest[1] + W - W0, s.quest[2] + H - H0, s.quest[3], s.quest[4] } end
  if s.restedAt then s.restedAt = { W / 2 + (s.restedAt[1] - W0 / 2), s.restedAt[2] + H - H0 } end
  if s.side then s.side = s.side * H / H0 end
  if s.rested then -- its letters have another size there
    local d = ns.thisDevice()
    local function letter(h, size) return math.max(ns.unit(h), math.min(ns.unit(h) * ns.UPTO, ns.readable(size, d.mm, d.cm) / 14)) end
    local k = letter(H, v) / letter(H0, 768 / H0)
    s.rested = { s.rested[1] * k, s.rested[2] * k }
  end
  s.obs = islands(W, H, ns.thisDevice())
  if s.cluster and (s.cluster[1] < 0 or s.cluster[2] < -H * 0.1) then return false, "cluster" end
  local out = ns.solve(W, H, ns.margin(), s)
  local c = ns.clashes(W, H, ns.margin(), s, out)
  for _, k in ipairs(ns.astray(W, H, ns.margin(), s, out)) do c[#c + 1] = k .. " astray" end
  return #c == 0, table.concat(c, ", ")
end
-- What is really on the screen: elements that are covered by something, by more than a hair.
local AUDIT = { "chat", "dm1", "dm2", "mm", "queue", "durability", "speech", "compass", "focus", "tot" }
function ns.audit()
  local mine, list = {}, {}
  for k in pairs(NAMES) do
    local f = frameOf(k)
    if f then mine[f] = true end
  end
  local obs = obstacles(mine)
  for _, k in ipairs(AUDIT) do
    local f = frameOf(k)
    if f and placed[f] and f:IsVisible() and ns.stage.own(f) > 0.05 then
      pcall(function()
        local x, y, w, h = rect(f)
        for _, o in ipairs(obs) do
          local ox, oy = math.min(x + w, o[1] + o[3]) - math.max(x, o[1]), math.min(y + h, o[2] + o[4]) - math.max(y, o[2])
          if ox > 2 and oy > 2 and ox * oy > 0.06 * math.min(w * h, o[3] * o[4]) then list[#list + 1] = { k, f, o[5] } end
        end
      end)
    end
  end
  return list
end
function ns.hasElement(k)
  if k == "arrow" or k == "compass" then return wayFrame(k, true) and true or false end
  for _, n in ipairs(NAMES[k] or {}) do if _G[n] then return true end end
end

-- What hangs under the status effects stays right under them as they come and go: down at once, up after a moment.
local waiting
local function follow()
  local hung = ns.hung
  if not hung or unlocked() or not ns.on("layout") then return end
  local above, still = {}, true
  for _, b in ipairs(hung.bars) do
    local k = b[6]
    if k == "buffs" or k == "debuffs" then
      b[5] = math.min(b[4], auraShown(k))
    else
      local f, y = frameOf(k), ns.under(above, b[1], b[3], hung.from, hung.gap)
      if f and placed[f] and math.abs(y - b[2]) > 1 then
        if y < b[2] or waiting and GetTime() - waiting > 3 then
          local p = placed[f]
          p[5] = p[5] + (y - b[2]) / ratio(f)
          b[2] = y
          pending[f] = true
          ns.glide(f, function() pending[f] = nil; replace(f) end)
        else
          waiting, still = waiting or GetTime(), false
        end
      end
    end
    above[#above + 1] = b
  end
  if still then waiting = nil end
end
C_Timer.NewTicker(0.25, ns.guard("arrow", follow))

-- The layout again when something it was made from has changed: a size, a place, what is shown. Once it has kept still
-- for a moment, and not in combat.
local lastSig, newSig, sigAt, again = nil, nil, 0, 0
local function signature()
  local t = { livePad() and "p" or "k" }
  local function add(...)
    for i = 1, select("#", ...) do
      local v = select(i, ...)
      if type(v) == "number" then t[#t + 1] = math.floor(v / 4 + 0.5) end
    end
  end
  add(UIParent:GetWidth(), UIParent:GetHeight())
  for _, k in ipairs({ "chat", "dm1", "dm2", "buffs", "debuffs", "mm", "queue", "boss", "focus", "group", "speech", "arrow", "compass" }) do
    local f = frameOf(k)
    if f then
      t[#t + 1] = k
      if k == "arrow" then
        local e = arrowExtent(f)
        if e then add(e[1], e[3]) end
      else
        local z = size(f)
        if z then add(z[1], z[2]) end
      end
    end
  end
  for _, n in ipairs({ "EllesmereEAB_XPBar", "EllesmereEAB_RepBar", "BetterForeverXPBar" }) do t[#t + 1] = _G[n] and _G[n]:IsShown() and "x" or "-" end
  local q, m = _G.ObjectiveTrackerFrame, _G.OpenMapMinimapFrame
  if livePad() and ns.on("focus") then add(ns.ask("focusSize"))
  elseif q and q:IsVisible() then add(rect(q)) end
  if not (m and m:IsVisible()) and _G.MinimapCluster then add(rect(_G.MinimapCluster)) end
  return table.concat(t, ",")
end
local function watch()
  if not done or InCombatLockdown() or unlocked() or not ns.on("layout") then return end
  local s = signature()
  if not lastSig then lastSig = s return end
  if s == lastSig then newSig = nil return end
  if s ~= newSig then newSig, sigAt = s, GetTime() return end
  if GetTime() - sigAt < 1.5 or GetTime() - again < 15 then return end
  lastSig, newSig, again = s, nil, GetTime()
  plog("changed " .. s)
  ns.applyLayout("changed")
end
C_Timer.NewTicker(0.5, ns.guard("watching", watch))

local early = CreateFrame("Frame")
early:RegisterEvent("PLAYER_LOGIN"); early:RegisterEvent("PLAYER_ENTERING_WORLD")
early:SetScript("OnEvent", function()
  pcall(replay)
  for _, t in ipairs({ 0, 0.2, 0.6, 1.5 }) do C_Timer.After(t, function() pcall(replay) end) end
end)

local ev, pending, ready, missed = CreateFrame("Frame"), nil, nil, nil
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED", "PLAYER_REGEN_ENABLED",
  "GROUP_JOINED", "GROUP_LEFT", "EDIT_MODE_LAYOUTS_UPDATED" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e)
  if not ready and e ~= "PLAYER_ENTERING_WORLD" then return end
  if e == "PLAYER_REGEN_ENABLED" then -- what a fight held back
    for f in pairs(placed) do replace(f) end
    if not missed then return end
  end
  if InCombatLockdown() then missed = true return end
  if e == "DISPLAY_SIZE_CHANGED" or e == "UI_SCALE_CHANGED" or e == "PLAYER_ENTERING_WORLD" then release(); captureNow = true end
  if pending then return end
  pending = true
  C_Timer.After(ready and 1 or 6, function()
    pending, ready = nil, true
    if InCombatLockdown() then missed = true return end
    missed = nil
    ns.applyLayout(e)
  end)
end)
ns.answer("fitsAt", ns.fitsAt)
ns.answer("ready", function() return done ~= nil and GetTime() > settle end)
ns.answer("placedByHand", ns.placedByHand)
ns.answer("ringAt", function() return ns.ringAt end)
-- out of sight where the screen is small for the distance
local function thin()
  local d, keep = ns.on("layout") and ns.thin() or 1, {}
  if d > 1 then
    for k, from in pairs(ns.catalog.THIN) do
      local f = d >= from and frameOf(k, true)
      if f then keep[f] = true; ns.stage.vote(f, "thin", 0, 0.5) end
    end
    for _, e in ipairs(ns.catalog.THIN_FRAMES) do
      local f = d >= e[1] and _G[e[2]]
      if f then keep[f] = true; ns.stage.vote(f, "thin", 0, 0.5) end
    end
  end
  ns.stage.clear("thin", keep, 0.5)
end
C_Timer.NewTicker(1, ns.guard("thin", thin))
ns.hear("comfort", function() C_Timer.After(0.5, function() ns.applyLayout("size") end) end)
-- the chat grew or went back: arranged anew in the same transition as the chat (Stage.lua), what it moves out of sight first
local function moving()
  local list = {}
  for f in pairs(placed) do list[#list + 1] = f end
  for f in pairs(base) do if not placed[f] then list[#list + 1] = f end end
  for _, f in ipairs(ns.stage.followers()) do list[#list + 1] = f end
  return list
end
ns.hear("chatSize", function() if done then ns.glide(moving(), function() ns.applyLayout("changed") end, "layout") end end)
ns.hear("scaling", release)
ns.hear("screen", function() replay(true) end)
ns.hear("restedChanged", function() if done then ns.glide(moving(), function() ns.applyLayout("changed") end, "layout") end end)
