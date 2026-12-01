-- The layout: where every part of the interface goes, worked out from the size and shape of the screen and from what
-- is already on it. solve() is plain arithmetic on rectangles (left, bottom, width, height in UIParent units), so it
-- gives a layout for any aspect ratio. Frames of other addons that WindwardUI does not know are obstacles: elements
-- are put in the nearest free place around them. Saved positions of other addons and of Edit Mode are never written.
local _, ns = ...
local plog, livePad = ns.plog, ns.livePad
-- Distances are shares of the screen's height: 1 is a 1200th of it, whatever the resolution and the interface size.
function ns.unit(H) return (H or UIParent:GetHeight()) / 1200 end
-- Goes up whenever solve() would put the same interface somewhere else than before (tests/layouts.json shows it).
ns.ENGINE = 3
-- on a wider screen than this (in heights) the sides are out of view
local COMFORT = 2.4

-- s: sizes {w,h} of the elements that exist; obs = rectangles to keep clear of; ring = {w,h,low,high,half}: visible
-- part of the controller's ability ring relative to the frame's bottom and center; cluster and units = rectangles at
-- their base position. Returns rectangles plus the vertical shifts of the cluster and of the unit frames.
-- keep: places from an older engine's layout (see ENGINE); each is used again as long as nothing is in the way.
-- want: places made by hand or from a layout code (Share.lua); the free place nearest to each is used.

-- within the margin
function ns.inside(x, y, w, h, W, H, X, M)
  return math.max(X, math.min(x, W - X - w)), math.max(M, math.min(y, H - M - h))
end
-- how far along an anchor point is: 0 left or bottom, 1 right or top
function ns.along(a)
  return a:find("LEFT") and 0 or a:find("RIGHT") and 1 or 0.5, a:find("BOTTOM") and 0 or a:find("TOP") and 1 or 0.5
end
-- where what hangs under bars begins: below what is shown of each bar above it
-- bars: { left, top, width, all of its height, shown height }
function ns.under(bars, x, w, from, gap)
  local y = from
  for _, b in ipairs(bars) do
    if b[5] > 0 and x < b[1] + b[3] and x + w > b[1] then y = math.min(y, b[2] - b[5] - gap) end
  end
  return y
end
-- how much of a bar's height n icons take
function ns.rowsHeight(h, rows, perRow, gap, n)
  if n <= 0 then return 0 end
  local used = math.min(rows, math.ceil(n / perRow))
  return used * (h - (rows - 1) * gap) / rows + (used - 1) * gap
end

function ns.solve(W, H, M, s, keep, want)
  local out, occ, C, memo = {}, {}, W / 2, {}
  local U = ns.unit(H)
  local GAP = 10 * U
  -- margin at the sides; layouts of an older engine have none of it
  local X = M
  if s.wide and not keep then X = math.max(M, (W - H * COMFORT) / 2) end
  local function reserve(x, y, w, h, k) occ[#occ + 1] = { x, y, x + w, y + h, k } end
  local function free(x, y, w, h)
    for i = 1, #occ do
      local o = occ[i]
      if x < o[3] + GAP - 1 and x + w > o[1] - GAP + 1 and y < o[4] + GAP - 1 and y + h > o[2] - GAP + 1 then return false end
    end
    return true
  end
  local function fixed(k, x, y, w, h) out[k] = { x, y, w, h }; reserve(x, y, w, h) end
  -- the free place nearest to (px, py); wx, wy: how unwelcome a step sideways / up or down is
  local function place(k, px, py, wx, wy, transient)
    if memo[k] then return memo[k][1], memo[k][2] end
    local z = s[k]
    local w, h = z[1], z[2]
    local hand = want and want[k]
    local X = hand and M or X
    if hand then
      px = hand[1] == 0 and hand[3] or hand[1] == 1 and C - w / 2 + hand[3] or W - hand[3] - w
      py = hand[2] == 0 and hand[4] or hand[2] == 1 and H / 2 - h / 2 + hand[4] or H - hand[4] - h
      wx, wy = 1, 1
    end
    px = math.max(X, math.min(px, W - X - w))
    py = math.max(M, math.min(py, H - M - h))
    -- the column of status effects is another one with the way to go under it
    local kept = not hand and keep and not ((s.arrow or s.compass) and (k == "buffs" or k == "debuffs" or k == "errors")) and keep[k]
    if kept and transient == "thin" then kept = { kept[1], kept[2] + kept[4] - h, kept[3], h } end
    if kept and math.abs(kept[3] - w) < 2 and math.abs(kept[4] - h) < 2 and kept[1] >= -1 and kept[2] >= -1
      and kept[1] + w <= W + 1 and kept[2] + h <= H + 1 and free(kept[1], kept[2], w, h) then
      out[k] = { kept[1], kept[2], w, h }
      if transient == "thin" then reserve(kept[1] + w * 0.06, kept[2], w * 0.88, h)
      elseif not transient then reserve(kept[1], kept[2], w, h, k) end
      return kept[1], kept[2]
    end
    local bx, by, best = px, py, nil
    -- no free place at all: where the least is covered
    local worst, wxy
    local function covered(x, y)
      local a = 0
      for i = 1, #occ do
        local o = occ[i]
        local dx, dy = math.min(x + w, o[3]) - math.max(x, o[1]), math.min(y + h, o[4]) - math.max(y, o[2])
        if dx > 0 and dy > 0 then a = a + dx * dy end
      end
      return a
    end
    if not free(px, py, w, h) then
      local xs, ys = { px }, { py }
      for i = 1, #occ do
        local o = occ[i]
        xs[#xs + 1] = o[1] - GAP - w
        xs[#xs + 1] = o[3] + GAP
        ys[#ys + 1] = o[2] - GAP - h
        ys[#ys + 1] = o[4] + GAP
      end
      for i = 1, #xs do
        local x = xs[i]
        if x >= X - 1 and x + w <= W - X + 1 then
          for j = 1, #ys do
            local y = ys[j]
            if y >= M - 1 and y + h <= H - M + 1 then
              local cost = math.abs(x - px) * wx + math.abs(y - py) * wy
              if not best or cost < best then
                if free(x, y, w, h) then bx, by, best = x, y, cost
                elseif not best then
                  local c = covered(x, y) + cost * 0.01
                  if not worst or c < worst then worst, wxy = c, { x, y } end
                end
              end
            end
          end
        end
      end
      if not best and wxy then bx, by = wxy[1], wxy[2] end
    end
    out[k] = { bx, by, w, h }
    if transient == "thin" then reserve(bx + w * 0.06, by, w * 0.88, h)
    elseif not transient then reserve(bx, by, w, h, k) end
    return bx, by
  end
  -- a place for a box that is not an element of its own
  local function box(w, h, px, py, wx, wy)
    s.box = { w, h }
    local x, y = place("box", px, py, wx, wy, true)
    s.box, out.box = nil, nil
    return x, y
  end

  for _, o in ipairs(s.obs or {}) do reserve(o[1], o[2], o[3], o[4]) end
  -- top edge: experience, then reputation
  local top = H - (s.xpInset or 0)
  if s.xp then top = top - s.xp[2]; fixed("xp", C - s.xp[1] / 2, top, s.xp[1], s.xp[2]) end
  if s.rep then top = top - s.rep[2] - 1; fixed("rep", C - s.rep[1] / 2, top, s.rep[1], s.rep[2]) end
  -- bottom center: the ability ring on the edge (controller), the cooldown cluster resting on it
  local ringL, ringTop = C, nil
  if s.ring then
    local y = M - s.ring.low
    out.ring = { C - s.ring.w / 2, y, s.ring.w, s.ring.h }
    reserve(C - s.ring.half, y + s.ring.low, s.ring.half * 2, s.ring.high - s.ring.low)
    ringL, ringTop = C - s.ring.half, y + s.ring.high
  end
  -- bottom left: chat, with its tabs, buttons and line (pad: how far these reach past it, left, below, right, above)
  local pad = s.chatPad or { 19 * U, 43 * U, 20 * U, 30 * U }
  local chatR, chatTop = X, M
  if s.chatAt then -- another addon holds the chat in place: work around it
    reserve(s.chatAt[1] - pad[1], s.chatAt[2] - pad[2], s.chatAt[3] + pad[1] + pad[3], s.chatAt[4] + pad[2] + pad[4])
    chatR, chatTop = s.chatAt[1] + s.chatAt[3] + pad[3], s.chatAt[2] + s.chatAt[4] + pad[4]
  elseif s.chat then
    local x, y = X + pad[1], M + pad[2]
    local w = math.max(H / 4, math.min(s.chat[1], ringL - GAP - pad[3] - x))
    local bw, bh = w + pad[1] + pad[3], s.chat[2] + pad[2] + pad[4]
    local bx, by = box(bw, bh, X, M, 3, 1)
    x, y = bx + pad[1], by + pad[2]
    out.chat = { x, y, w, s.chat[2] }
    reserve(bx, by, bw, bh)
    chatR, chatTop = bx + bw, by + bh
  end
  local clusterDy = 0
  if s.cluster and ringTop then clusterDy = math.min(ringTop + GAP, math.max(M, H * 0.75 - s.cluster[4])) - s.cluster[2] end
  -- unit frames follow the cluster down but stay clear of the chat
  local unitDy = clusterDy
  for _, u in pairs(s.units or {}) do
    if u[1] < chatR + GAP and u[1] + u[3] > X and u[2] + unitDy < chatTop + GAP then unitDy = chatTop + GAP - u[2] end
  end
  if s.cluster then reserve(s.cluster[1], s.cluster[2] + clusterDy, s.cluster[3], s.cluster[4]) end
  for _, u in pairs(s.units or {}) do reserve(u[1], u[2] + unitDy, u[3], u[4]) end

  -- top right: the minimap in the corner (its header, out of sight until pointed at, may reach above the margin)
  local colL, mmTop = W - X, H - M
  if s.mm then
    local m, inset = s.mm, s.mmInset or 0
    if s.mmMove then
      local nx, ny = box(m[3], m[4] - inset, W - X - m[3], H - M + inset - m[4], 3, 1)
      m = { nx, ny, m[3], m[4] }
      out.mm = m
    end
    colL, mmTop = m[1], m[2] + m[4] - inset
    reserve(m[1], m[2], m[3], m[4])
  end
  -- what the player has put somewhere comes before what finds a place by itself
  if want then
    local ks = {}
    for k in pairs(want) do
      if s[k] and k ~= "buffs" and k ~= "debuffs" and k ~= "arrow" and k ~= "compass" and k ~= "errors" then ks[#ks + 1] = k end
    end
    table.sort(ks)
    for _, k in ipairs(ks) do
      local x, y = place(k, 0, 0, 1, 1, k == "party" or nil)
      memo[k] = { x, y }
    end
  end
  local questL
  if s.quest and s.questUnder then -- only its size counts: under the minimap, or the free place nearest to that
    local m = out.mm or s.mm
    questL = place("quest", (m and m[1] + m[3] or W - X) - s.quest[1], (m and m[2] or H - M) - GAP * 1.8 - s.quest[2], 2, 1)
  elseif s.quest then
    questL = s.quest[1] reserve(s.quest[1], s.quest[2], s.quest[3], s.quest[4]) end
  -- buffs and debuffs in the middle under the bars on the top edge where they can be centered, else beside the minimap
  local side, ay, x, y = math.min(mmTop, top - 6 * U, H - M), nil, nil, nil
  ay = s.auraMiddle and top - 8 * U or side
  local nav, bars = s.auraMiddle and (s.arrow or s.compass), {}
  for _, k in ipairs({ "buffs", "debuffs" }) do
    local z = s[k]
    if z then
      if s.auraMiddle then
        -- the bar is made for more rows than are ever in use: two thirds of it count
        local h = k == "buffs" and z[2] * 2 / 3 or z[2]
        s[k] = { z[1], h }
        x, y = place(k, C - z[1] / 2, ay - h, 4, 1, nav and "later" or "thin")
        bars[#bars + 1] = { x, y + h, z[1], h, math.min(h, s.shown and s.shown[k] or h), k }
        s[k] = z
        out[k] = { x, math.max(M, y + h - z[2]), z[1], z[2] }
      else
        x, y = place(k, colL - GAP - z[1], ay - z[2], 1, 3)
      end
      ay = y - GAP
    end
  end
  -- the way to go, right under the status effects there are now (follow() keeps it there); the room it can need when
  -- all of them are there stays free
  if s.arrow or s.compass then
    local auras = #bars
    for _, k in ipairs({ "arrow", "compass" }) do
      local z = s[k]
      if z then
        local nx, hang = C - z[1] / 2, nav and not (want and want[k])
        local ny = hang and ns.under(bars, nx, z[1], top - 8 * U, GAP * 0.6) or math.min(side, top - 8 * U)
        x, y = place(k, nx, ny - z[2], 4, 1, hang and "later" or nil)
        if hang then bars[#bars + 1] = { x, y + z[2], z[1], z[2], z[2], k } end
      end
    end
    for i, b in ipairs(bars) do
      local low = b[2] - b[4]
      if i > auras then low = math.max(M, math.min(low, ay - b[4])) end
      reserve(b[1] + b[3] * 0.06, low, b[3] * 0.88, b[2] - low)
      ay = math.min(ay, low - GAP)
    end
    if nav then out.bars, out.barsFrom = bars, top - 8 * U end
  end
  x = colL - GAP
  local sy = s.auraMiddle and side or ay
  if s.queue then x = place("queue", x - s.queue[1], sy - s.queue[2], 1, 1) - GAP end
  if s.durability then place("durability", x - s.durability[1], sy - s.durability[2], 1, 1) end
  -- right side: meters stacked up from the corner, boss frames beside the quest column
  local dmTop = M
  for i = 1, 2 do
    local d = s["dm" .. i]
    if d then
      x, y = place("dm" .. i, W - X - d[1], dmTop, 2, 1, not s.dmShown)
      dmTop = y + d[2] + GAP
    end
  end
  if s.boss then place("boss", math.min(colL, questL and questL > C and questL or colL) - GAP - s.boss[1], sy - H * 0.05 - s.boss[2], 1, 1) end
  local t = s.units and s.units.target
  if s.tot and t then place("tot", t[1] + t[3] + GAP, t[2] + unitDy + (t[4] - s.tot[2]) / 2, 1, 1) end
  -- left side: group, speech panel on top, loot rolls, focus, alerts above the chat
  local groupR = X
  if s.party then place("party", X, H * 0.8 - s.party[2], 3, 1, true) end
  if s.group then x = place("group", X, H * 0.8 - s.group[2], 3, 1); groupR = x + s.group[1] + GAP end
  if s.errors then
    s.errors[1] = math.min(s.errors[1], W * 0.27)
    place("errors", C - s.errors[1] / 2, math.min(top - H * 0.17, ay) - s.errors[2], 50, 1)
  end
  if s.rolls then place("rolls", s.groupShown and groupR or X, math.max(chatTop + 8 * U, H * 0.376), 2, 1) end
  if s.focus then -- over the player's own frame
    local p = s.units and s.units.player
    place("focus", math.max(groupR, (p and p[1] or C - H / 3) - s.focus[1] / 2), H / 2 - s.focus[2] / 2, 1, 1)
  end
  -- alerts grow from this point, to both sides: over the middle of the chat
  out.alerts = { X + math.max(H * 0.121, (chatR - X) / 2), chatTop + H * 0.058, 10, 10 }
  -- panels that come and go, last
  if s.tip then place("tip", W - X - s.tip[1], M, 1, 2) end
  if s.speech then place("speech", X, top - 8 * U - s.speech[2], 1, 1) end
  -- something large that found no free place may be on something small: that one moves
  for _, k in ipairs({ "queue", "durability", "tot" }) do
    local r = out[k]
    if r and not memo[k] then
      for i = #occ, 1, -1 do if occ[i][5] == k then table.remove(occ, i) end end
      if free(r[1], r[2], r[3], r[4]) then reserve(r[1], r[2], r[3], r[4], k)
      else
        keep = nil
        place(k, r[1], r[2], 1, 1)
      end
    end
  end
  out.clusterDy, out.unitDy = clusterDy, unitDy
  return out
end

-- What is on something else in a layout, by more than a hair: pairs of names. Those that come and go do not count.
local LOOSE = { alerts = true, party = true, ring = true, tip = true, speech = true, bars = true }
function ns.clashes(W, H, M, s, out)
  local t, list = {}, {}
  for k, r in pairs(out) do if type(r) == "table" and not LOOSE[k] then t[#t + 1] = { k, r[1], r[2], r[3], r[4] } end end
  if s.cluster then t[#t + 1] = { "cluster", s.cluster[1], s.cluster[2] + out.clusterDy, s.cluster[3], s.cluster[4] } end
  for n, u in pairs(s.units or {}) do t[#t + 1] = { n, u[1], u[2] + out.unitDy, u[3], u[4] } end
  if s.ring then t[#t + 1] = { "ring", W / 2 - s.ring.half, M, s.ring.half * 2, s.ring.high - s.ring.low } end
  table.sort(t, function(a, b) return a[1] < b[1] end)
  local hang = { arrow = true, compass = true, buffs = true, debuffs = true }
  for i, a in ipairs(t) do
    for j = i + 1, #t do
      local b = t[j]
      local ox, oy = math.min(a[2] + a[4], b[2] + b[4]) - math.max(a[2], b[2]), math.min(a[3] + a[5], b[3] + b[5]) - math.max(a[3], b[3])
      if not (hang[a[1]] and hang[b[1]]) and ox > 1 and oy > 1 and ox * oy > 0.06 * math.min(a[4] * a[5], b[4] * b[5]) then
        list[#list + 1] = a[1] .. " " .. b[1]
      end
    end
    if a[2] < -1 or a[3] < -1 or a[2] + a[4] > W + 1 or (a[1] ~= "mm" and a[3] + a[5] > H + 1) then list[#list + 1] = a[1] .. " off" end
  end
  return list
end

-- The interface size for a screen of this many lines: 0.64 at 1080 and more; on fewer, letters would be too small, so it
-- goes up as far as everything still fits. clean(size) says whether it does.
function ns.legible(lines, clean)
  local base = 0.64
  if not lines or lines < 400 or lines >= 1080 then return base end
  local v = math.min(1, base * 1080 / lines)
  while v > base do
    if clean(v) then return math.floor(v * 100 + 0.5) / 100 end
    v = v - 0.02
  end
  return base
end

if not CreateFrame then return end -- the solver alone, for tests outside the game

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
local PADONLY = { ring = true, rolls = true }
local function frameOf(k, any)
  if not any and ns.on("el_" .. k) == false then return end -- left to the player
  if PADONLY[k] and not livePad() then return end
  if k == "arrow" or k == "compass" then return wayFrame(k, any) end
  for _, n in ipairs(NAMES[k]) do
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
local fights, lost, clusterMoved = {}, {}, 0
local function fighting(f)
  local t, now = fights[f], GetTime()
  if not t or now ~= t[1] then t = { now, 0 }; fights[f] = t end
  t[2] = t[2] + 1
  if t[2] < 40 then return end -- all in one frame
  lost[f], placed[f] = true, nil
  plog("let go of " .. tostring(f:GetName()) .. ": another addon holds it")
  return true
end
local function pin(f, ...)
  if lost[f] then return end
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
          -- unit frames that follow the cooldown cluster were moved along with it: not a new base
          and not (b.kind == "unit" and math.abs((y - b[4]) * ratio(self) - clusterMoved) < 3) then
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
  replace(f)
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
local function capture()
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
        local nx, ny = ns.inside(l, y, w, h, W, H, M, M)
        if math.abs(nx - l) > 0.5 or math.abs(ny - y) > 0.5 or placed[f] then
          b.dy = ny - y
          pin(f, a, UIParent, rp, b[3] + (nx - l) / q, b[4] + (ny - y) / q)
        end
      end
    end
  end
end
ns.edges = edges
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
  for _, f in ipairs({ UIParent:GetChildren() }) do
    pcall(function()
      if f:IsForbidden() or mine[f] or base[f] or not f:IsVisible() or ns.stage.own(f) < 0.1 or not STRATA[f:GetFrameStrata()] then return end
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
  if not z or not bar:IsVisible() or ns.restAway(k) then return 0 end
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

local obsBefore
local function measure()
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
      elseif k ~= "ring" and k ~= "alerts" and k ~= "mm" then s[k] = size(f) end
    end
  end
  s.chatPad, s.shown = ns.chatPad(), { buffs = auraShown("buffs"), debuffs = auraShown("debuffs") }
  if C_AddOns.IsAddOnLoaded("EllesmereUIChat") and _G.ChatFrame1:GetLeft() then s.chatAt = { rect(_G.ChatFrame1) } end
  local ring = frameOf("ring")
  if ring and ring:IsVisible() then s.ring = ringShape(ring) end
  local xp, rep = _G.EllesmereEAB_XPBar, _G.EllesmereEAB_RepBar
  if ns.on("xptop") then
    xp = ns.xpBar()
    s.xp = xp and size(xp) or nil
    s.xpInset = ns.xpInset(xp)
    s.rep = rep and rep:IsShown() and size(rep) or nil
  end
  local mm = _G.OpenMapMinimapFrame
  if not (mm and mm:IsVisible()) then mm = _G.MinimapCluster end
  if not (mm and mm:IsVisible() and (mm:GetLeft() or 0) > 0) then mm = _G.Minimap end
  if mm and mm:IsVisible() and (mm:GetLeft() or 0) > UIParent:GetWidth() / 2 then
    s.mm = { rect(mm) }
    s.mmMove = mm == frameOf("mm") and not lost[mm] or nil
    local ml, mb, mw, mh
    if s.mmMove and _G.Minimap and _G.Minimap:IsVisible() then ml, mb, mw, mh = rect(_G.Minimap) end
    if ml then s.mmInset = math.max(0, math.min(s.mm[4] * 0.17, s.mm[2] + s.mm[4] - mb - mh)) end
  end
  s.auraMiddle = ns.canCentreAuras() or nil
  s.wide = ns.on("wide") or nil
  -- the quest column under the minimap: the list (keyboard) or the focused quest (controller)
  local W = UIParent:GetWidth()
  local q = _G.ObjectiveTrackerFrame
  if pad and ns.on("focus") then
    s.quest, s.questUnder = { ns.focusSize() }, true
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
  for _, b in pairs(base) do
    if b.l and b.h > 4 then
      if b.kind == "cluster" then
        cl, cb = math.min(cl or b.l, b.l), math.min(cb or b.b, b.b)
        cr, ct = math.max(cr or 0, b.l + b.w), math.max(ct or 0, b.b + b.h)
      elseif b.name == "EllesmereUIUnitFrames_Player" or b.name == "EllesmereUIUnitFrames_Target" then
        s.units[b.name:find("Target") and "target" or "player"] = { b.l, b.b, b.w, b.h }
      end
    end
  end
  if cl then s.cluster = { cl, cb, cr - cl, ct - cb } end
  -- while a window has things out of sight, what was there before it opened counts
  local here = ("%.0f %.0f %s"):format(W, UIParent:GetHeight(), tostring(pad))
  if ns.madeRoom and ns.madeRoom() and obsBefore and obsBefore.here == here then
    s.obs = obsBefore
  else
    s.obs = obstacles(mine)
    s.obs.here = here
    obsBefore = s.obs
  end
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
  capture()
  edges()
  ns.listMoved()
  local W, H = UIParent:GetWidth(), UIParent:GetHeight()
  local s = measure()
  local keep, from
  if not FRESH[why] then keep, from = older(W, H) end
  local out = ns.solve(W, H, ns.margin(), s, keep, ns.wants())
  for k in pairs(NAMES) do
    local f, r = frameOf(k), out[k]
    if f and r then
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
        if k == "errors" then f:SetWidth(r[3] / q) end
      elseif k == "tip" then
        pin(f, "BOTTOMRIGHT", UIParent, "BOTTOMLEFT", (r[1] + r[3]) / q, r[2] / q)
      else
        pin(f, "BOTTOMLEFT", UIParent, "BOTTOMLEFT", r[1] / q, r[2] / q)
        if k == "chat" and math.abs(f:GetWidth() * q - r[3]) > 1 then f:SetWidth(r[3] / q) end
      end
    end
  end
  local n = 0
  for f, b in pairs(base) do
    n = n + 1
    local dy = b.kind ~= "edge" and (b.kind == "unit" and out.unitDy or out.clusterDy) / ratio(f) or 0
    if b.kind ~= "edge" then b.dy = dy * ratio(f) end
    if b.kind ~= "edge" and (dy ~= 0 or placed[f]) then pin(f, b[1], UIParent, b[2], b[3], b[4] + dy) end
  end
  if s.auraMiddle then
    local ok, err = pcall(centreAuras)
    if not ok then plog("auras ERR " .. tostring(err)) end
  end
  clusterMoved = out.clusterDy
  ns.questAt = out.quest
  ns.lastOut = out
  if ns.placeXp then ns.placeXp() end
  ns.ringAt = s.ring and { W / 2 - s.ring.half, out.ring[2] + s.ring.low, W / 2 + s.ring.half, out.ring[2] + s.ring.high } or nil
  if ns.placeFocus then ns.placeFocus() end
  ns.hung = out.bars and { bars = out.bars, from = out.barsFrom, gap = 6 * ns.unit(H) } or nil
  remember(W, H, out, from or ns.ENGINE)
  ns.keptLayout = from
  local rep = {}
  for k, v in pairs(out) do
    if type(v) == "table" and k ~= "bars" then rep[#rep + 1] = ("%s %.0f,%.0f %.0fx%.0f"):format(k, v[1], v[2], v[3], v[4]) end
  end
  for _, o in ipairs(s.obs) do rep[#rep + 1] = ("obstacle %s %.0f,%.0f %.0fx%.0f"):format(o[5], o[1], o[2], o[3], o[4]) end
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
-- for the options window: the layout as it would be now, without moving anything
function ns.preview()
  if not InCombatLockdown() then capture() end
  local W, H, s = UIParent:GetWidth(), UIParent:GetHeight(), measure()
  return ns.solve(W, H, ns.margin(), s, (older(W, H)), ns.wants()), s.obs, s, W, H
end
-- whether everything still fits at another interface size, on a screen of this many pixels
function ns.fitsAt(v, pw, ph)
  capture()
  local s, W0, H0 = measure(), UIParent:GetWidth(), UIParent:GetHeight()
  local H = 768 / v
  local W = H * pw / ph
  local function centred(r) return { r[1] + (W - W0) / 2, r[2] + (H - H0) / 2, r[3], r[4] } end
  if s.cluster then s.cluster = centred(s.cluster) end
  for k, u in pairs(s.units) do s.units[k] = centred(u) end
  if s.mm then s.mm = { s.mm[1] + W - W0, s.mm[2] + H - H0, s.mm[3], s.mm[4] } end
  if s.quest and not s.questUnder then s.quest = { s.quest[1] + W - W0, s.quest[2] + H - H0, s.quest[3], s.quest[4] } end
  if s.chatAt then s.chat, s.chatAt = { s.chatAt[3], s.chatAt[4] }, nil end
  s.obs = {}
  return #ns.clashes(W, H, ns.margin(), s, ns.solve(W, H, ns.margin(), s)) == 0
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
          replace(f)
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
      if k == "dm1" or k == "dm2" or k == "group" then t[#t + 1] = f:IsVisible() and "v" or "h" end
    end
  end
  for _, n in ipairs({ "EllesmereEAB_XPBar", "EllesmereEAB_RepBar", "BetterForeverXPBar" }) do t[#t + 1] = _G[n] and _G[n]:IsShown() and "x" or "-" end
  local q, m = _G.ObjectiveTrackerFrame, _G.OpenMapMinimapFrame
  if livePad() and ns.on("focus") then add(ns.focusSize())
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
  if GetTime() - sigAt < 1.5 or GetTime() - again < 4 then return end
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
  if pending then return end
  pending = true
  C_Timer.After(ready and 1 or 6, function()
    pending, ready = nil, true
    if InCombatLockdown() then missed = true return end
    missed = nil
    ns.applyLayout(e)
  end)
end)
