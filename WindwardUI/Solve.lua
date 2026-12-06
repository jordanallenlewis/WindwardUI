-- The layout: where every part of the interface goes, worked out from the size and shape of the screen and from what
-- is already on it. solve() is plain arithmetic on rectangles (left, bottom, width, height in UIParent units), so it
-- gives a layout for any aspect ratio. Frames of other addons that WindwardUI does not know are obstacles: elements
-- are put in the nearest free place around them. Saved positions of other addons and of Edit Mode are never written.
local _, ns = ...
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
  local X = math.max(M, s.side or 0)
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
  elseif s.chat and s.chatMiddle then -- people are together by a fire: the chat is the middle of things (Chat.lua)
    local w = math.min(s.chat[1], W - 2 * X - pad[1] - pad[3])
    local x, y = W / 2 - w / 2, M + pad[2]
    out.chat = { x, y, w, s.chat[2] }
    reserve(x - pad[1], y - pad[2], w + pad[1] + pad[3], s.chat[2] + pad[2] + pad[4])
    chatR, chatTop = x + w + pad[3], y + s.chat[2] + pad[4]
  elseif s.chat then
    local x, y = X + pad[1], M + pad[2]
    local w = math.max(H / 4, math.min(s.chat[1], ringL - GAP - pad[3] - x))
    -- lower where something is over the corner (the camera of a phone)
    local tall = s.chat[2]
    for _, part in ipairs({ 1, 0.85, 0.7, 0.55 }) do
      if free(X, M, w + pad[1] + pad[3], s.chat[2] * part + pad[2] + pad[4]) then tall = s.chat[2] * part break end
    end
    local bw, bh = w + pad[1] + pad[3], tall + pad[2] + pad[4]
    local bx, by = box(bw, bh, X, M, 3, 1)
    x, y = bx + pad[1], by + pad[2]
    out.chat = { x, y, w, tall }
    reserve(bx, by, bw, bh)
    chatR, chatTop = bx + bw, by + bh
  end
  -- The cooldown cluster rests on the ring, as low as it goes: the middle of the screen above the player is where the
  -- fight is (a warrior stands in it). What already sits down in the ring's own band (a small bar in its hollow, totems
  -- beside it) stays where it is and does not count, or it would lift everything above it into the fight.
  local clusterDy = 0
  if s.cluster and ringTop then
    local stackB, stackT, low = nil, nil, {}
    for _, m in ipairs(s.members or {}) do
      if m[2] + m[4] <= ringTop + GAP then low[m[5] or ""] = true
      else stackB, stackT = math.min(stackB or m[2], m[2]), math.max(stackT or 0, m[2] + m[4]) end
    end
    if stackB then
      s.clusterLow = low
      clusterDy = math.min(ringTop + GAP, math.max(M, H * 0.75 - (stackT - stackB))) - stackB
      s.cluster = { s.cluster[1], stackB, s.cluster[3], stackT - stackB }
    else
      clusterDy = math.min(ringTop + GAP, math.max(M, H * 0.75 - s.cluster[4])) - s.cluster[2]
    end
  end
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
  -- how much rested experience there is: under (or over) the right end of the bar, wherever that is
  if s.rested then
    local at = s.restedAt or { C + 0.26 * W, top }
    place("rested", at[1] - s.rested[1], at[2] > H / 2 and at[2] - s.rested[2] - 4 * U or at[2] + 4 * U, 1, 2)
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
  for k, r in pairs(out) do if type(r) == "table" and not LOOSE[k] then
    local x, y, w, h = r[1], r[2], r[3], r[4]
    if s.auraMiddle and (k == "buffs" or k == "debuffs") then -- as reserved in solve
      x, w = x + w * 0.06, w * 0.88
      if k == "buffs" then y, h = y + h / 3, h * 2 / 3 end
    end
    t[#t + 1] = { k, x, y, w, k == "mm" and h - (s.mmInset or 0) or h }
  end end -- the header of the minimap is only there when pointed at
  if s.cluster then t[#t + 1] = { "cluster", s.cluster[1], s.cluster[2] + out.clusterDy, s.cluster[3], s.cluster[4] } end
  for n, u in pairs(s.units or {}) do t[#t + 1] = { n, u[1], u[2] + out.unitDy, u[3], u[4] } end
  if s.chatAt then t[#t + 1] = { "chat", s.chatAt[1], s.chatAt[2], s.chatAt[3], s.chatAt[4] } end
  if s.ring then t[#t + 1] = { "ring", W / 2 - s.ring.half, M, s.ring.half * 2, s.ring.high - s.ring.low } end
  table.sort(t, function(a, b) return a[1] < b[1] end)
  local hang = { arrow = true, compass = true, buffs = true, debuffs = true }
  for i, a in ipairs(t) do
    for j = i + 1, #t do
      local b = t[j]
      local ox, oy = math.min(a[2] + a[4], b[2] + b[4]) - math.max(a[2], b[2]), math.min(a[3] + a[5], b[3] + b[5]) - math.max(a[3], b[3])
      if not (hang[a[1]] and hang[b[1]]) and ox > 1 and oy > 1 and (ox * oy > 0.06 * math.min(a[4] * a[5], b[4] * b[5]) or a[1] == "chat" and b[1] == "ring") then
        list[#list + 1] = a[1] .. " " .. b[1]
      end
    end
    if a[2] < -1 or a[3] < -1 or a[2] + a[4] > W + 1 or a[3] + a[5] > H + 1 then list[#list + 1] = a[1] .. " off" end
  end
  return list
end
-- What found a place, but not where it is looked for: the minimap out of its corner, the status effects out of the middle.
function ns.astray(W, H, M, s, out)
  local list, X, rim = {}, math.max(M, s.side or 0), 0
  for _, o in ipairs(s.obs or {}) do if o[1] + o[3] >= W - 1 then rim = math.max(rim, o[3]) end end -- the camera: beside it is fine
  if out.mm then
    local dx, dy = math.abs(out.mm[1] + out.mm[3] - (W - X)), math.abs(out.mm[2] + out.mm[4] - (s.mmInset or 0) - (H - M))
    if math.max(0, dx - rim) + dy > H * 0.1 then list[#list + 1] = "mm" end
  end
  if s.auraMiddle and out.buffs and math.abs(out.buffs[1] + out.buffs[3] / 2 - W / 2) > H * 0.02 then list[#list + 1] = "buffs" end
  return list
end
