-- The layout: where every part of the interface goes, worked out from the size and shape of the screen and from what
-- is already on it. solve() is plain arithmetic on rectangles (left, bottom, width, height in UIParent units), so it
-- gives a layout for any aspect ratio. Frames of other addons that WindwardUI does not know are obstacles: elements
-- are put in the nearest free place around them. Saved positions of other addons and of Edit Mode are never written.
local _, ns = ...
local plog, livePad = ns.plog, ns.livePad
local GAP = 10

-- s: sizes {w,h} of the elements that exist; obs = rectangles to keep clear of; ring = {w,h,low,high,half}: visible
-- part of the controller's ability ring relative to the frame's bottom and centre; cluster and units = rectangles at
-- their base position. Returns rectangles plus the vertical shifts of the cluster and of the unit frames.
function ns.solve(W, H, M, s)
  local out, occ, C = {}, {}, W / 2
  local function reserve(x, y, w, h) occ[#occ + 1] = { x, y, x + w, y + h } end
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
    local z = s[k]
    local w, h = z[1], z[2]
    px = math.max(M, math.min(px, W - M - w))
    py = math.max(M, math.min(py, H - h))
    local bx, by, best = px, py, nil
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
        if x >= M - 1 and x + w <= W - M + 1 then
          for j = 1, #ys do
            local y = ys[j]
            if y >= M - 1 and y + h <= H then
              local cost = math.abs(x - px) * wx + math.abs(y - py) * wy
              if (not best or cost < best) and free(x, y, w, h) then bx, by, best = x, y, cost end
            end
          end
        end
      end
    end
    out[k] = { bx, by, w, h }
    if not transient then reserve(bx, by, w, h) end
    return bx, by
  end

  for _, o in ipairs(s.obs or {}) do reserve(o[1], o[2], o[3], o[4]) end
  -- top edge: experience, then reputation
  local top = H
  if s.xp then top = top - s.xp[2]; fixed("xp", C - s.xp[1] / 2, top, s.xp[1], s.xp[2]) end
  if s.rep then top = top - s.rep[2] - 1; fixed("rep", C - s.rep[1] / 2, top, s.rep[1], s.rep[2]) end
  -- bottom centre: the ability ring on the edge (controller), the cooldown cluster resting on it
  local ringL, ringTop = C, nil
  if s.ring then
    local y = math.max(8, M * 0.6) - s.ring.low
    out.ring = { C - s.ring.w / 2, y, s.ring.w, s.ring.h }
    reserve(C - s.ring.half, y + s.ring.low, s.ring.half * 2, s.ring.high - s.ring.low)
    ringL, ringTop = C - s.ring.half, y + s.ring.high
  end
  -- bottom left: chat (input line 43 below it, tabs 30 above it)
  local chatR, chatTop = M, M
  if s.chatAt then -- another addon holds the chat in place: work around it
    reserve(s.chatAt[1] - 19, s.chatAt[2] - 46, s.chatAt[3] + 39, s.chatAt[4] + 76)
    chatR, chatTop = s.chatAt[1] + s.chatAt[3] + 20, s.chatAt[2] + s.chatAt[4] + 30
  elseif s.chat then
    local x, y = M + 30, M + 43
    local w = math.max(300, math.min(s.chat[1], ringL - GAP * 2 - x))
    out.chat = { x, y, w, s.chat[2] }
    reserve(x - 19, y - 43, w + 39, s.chat[2] + 73)
    chatR, chatTop = x + w + 20, y + s.chat[2] + 30
  end
  local clusterDy = 0
  if s.cluster and ringTop then clusterDy = math.min(0, ringTop + GAP - s.cluster[2]) end
  -- unit frames follow the cluster down but stay clear of the chat
  local unitDy = clusterDy
  for _, u in pairs(s.units or {}) do
    if u[1] < chatR + GAP then unitDy = math.max(unitDy, math.min(0, chatTop + GAP - u[2])) end
  end
  if s.cluster then reserve(s.cluster[1], s.cluster[2] + clusterDy, s.cluster[3], s.cluster[4]) end
  for _, u in pairs(s.units or {}) do reserve(u[1], u[2] + unitDy, u[3], u[4]) end

  -- top right: minimap, buffs and debuffs beside it, small status icons under those
  local colL, mmTop = W - M, H - M
  if s.mm then
    colL, mmTop = s.mm[1], s.mm[2] + s.mm[4]
    reserve(s.mm[1], s.mm[2], s.mm[3], s.mm[4])
  end
  if s.quest then reserve(s.quest[1], s.quest[2], s.quest[3], s.quest[4]) end
  local ay, x, y = math.min(mmTop, top - 6), nil, nil
  if s.buffs then x, y = place("buffs", colL - GAP - s.buffs[1], ay - s.buffs[2], 1, 3); ay = y - GAP end
  if s.debuffs then x, y = place("debuffs", colL - GAP - s.debuffs[1], ay - s.debuffs[2], 1, 3); ay = y - GAP end
  x = colL - GAP
  if s.queue then x = place("queue", x - s.queue[1], ay - s.queue[2], 1, 1) - GAP end
  if s.durability then place("durability", x - s.durability[1], ay - s.durability[2], 1, 1) end
  -- right side: meters stacked up from the corner, boss frames beside the quest column
  local dmTop = M
  for i = 1, 2 do
    local d = s["dm" .. i]
    if d then
      x, y = place("dm" .. i, W - M - d[1], dmTop, 2, 1, not s.dmShown)
      dmTop = y + d[2] + GAP
    end
  end
  if s.boss then place("boss", math.min(colL, W - M - 270) - GAP - s.boss[1], ay - 60 - s.boss[2], 1, 1) end
  local t = s.units and s.units.target
  if s.tot and t then place("tot", t[1] + t[3] + GAP, t[2] + unitDy + (t[4] - s.tot[2]) / 2, 1, 1) end
  -- left side: group, speech panel on top, loot rolls, focus, alerts above the chat
  local groupR = M
  if s.party then place("party", M, H * 0.8 - s.party[2], 3, 1, true) end
  if s.group then x = place("group", M, H * 0.8 - s.group[2], 3, 1); groupR = x + s.group[1] + GAP end
  if s.rolls then place("rolls", s.groupShown and groupR or M, math.max(chatTop + 8, H * 0.376), 2, 1) end
  if s.focus then place("focus", math.max(groupR, C - 400 - s.focus[1] / 2), H / 2 - s.focus[2] / 2, 1, 1) end
  out.alerts = { M + 145, chatTop + 70, 10, 10 }
  if s.errors then
    s.errors[1] = math.min(s.errors[1], W * 0.27)
    place("errors", C - s.errors[1] / 2, math.min(top - 203, ay) - s.errors[2], 50, 1)
  end
  -- panels that come and go, last
  if s.tip then place("tip", W - M - s.tip[1], M, 1, 2) end
  if s.speech then place("speech", M, top - 8 - s.speech[2], 1, 1) end
  out.clusterDy, out.unitDy = clusterDy, unitDy
  return out
end

if not CreateFrame then return end -- the solver alone, for tests outside the game

-- each element and the frames that can be it, in order of preference
local NAMES = {
  ring = { "GamepadMainActionBarFrame" }, chat = { "ChatFrame1" },
  dm1 = { "EllesmereUIDMFrame1" }, dm2 = { "EllesmereUIDMFrame2" },
  tip = { "EllesmereUI_TooltipFixedAnchor" },
  buffs = { "EllesmereUIPlayerAuraBars_Buffs", "BuffFrame" }, debuffs = { "EllesmereUIPlayerAuraBars_Debuffs", "DebuffFrame" },
  queue = { "EllesmereEAB_QueueStatus" }, durability = { "DurabilityFrame" },
  boss = { "EllesmereUIUnitFrames_Boss1" }, tot = { "EllesmereUIUnitFrames_TargetTarget" },
  focus = { "EllesmereUIUnitFrames_Focus" }, speech = { "SpokenPlayerFrame" },
  group = { "EllesmereUIRaidFrameContainer" }, party = { "ERFPartyHeader" },
  rolls = { "GamepadGroupLootRollFrame" }, alerts = { "AlertFrame" }, errors = { "UIErrorsFrame" },
}
local PADONLY = { ring = true, rolls = true }
local function frameOf(k)
  if PADONLY[k] and not livePad() then return end
  for _, n in ipairs(NAMES[k]) do
    local f = _G[n]
    if f and k == "party" then
      f = f:GetParent()
      if f == UIParent then f = nil end
    end
    if f then return f end
  end
end
local CLUSTER = { "^ERB_", "^ECME_CDMBar_", "^EllesmereUIResourceBarsFrame$" }
local UNITS = { "^EllesmereUIUnitFrames_Player$", "^EllesmereUIUnitFrames_Target$", "^EllesmereUIUnitFrames_Pet$" }
local SKIP = { ERB_MirrorBars = true, ERB_CallTotemBarFrame = true }

local placing, hooked, placed, base = false, {}, {}, {}
local function unlocked() return EllesmereUI and EllesmereUI._unlockActive end
local function canMove(f) return not (InCombatLockdown() and f:IsProtected()) end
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
local function pin(f, ...)
  placed[f] = { ... }
  if not hooked[f] then
    hooked[f] = true
    hooksecurefunc(f, "SetPoint", function(self) if not placing then replace(self) end end)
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
        if x and cw > 14 and ch > 14 and cw < 60 and ch < 60 then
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
  return { w = w, h = h, low = math.max(low - 24, -60), high = math.min(high, h), half = math.min(half, w / 2) }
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

local function size(f)
  local _, _, w, h = rect(f)
  return w and w > 1 and h > 1 and { w, h } or nil
end

-- frames that already take up room: shown, of a sensible size, with something to see, and not ours to place
local IGNORE = { "ManagedFrameContainer$", "^SuperTracked", "^Gamepad", "^SmartNavigation", "^SpellActivation", "Tooltip", "^EUI_QuestItem",
  "^UIErrors", "^ObjectiveTracker", "^ChatFrame", "^GeneralDock", "^ChatAlert", "^TextToSpeech", "^Minimap", "^Tutorial", "^Zone", "^SubZone",
  "^LossOfControl", "^RaidWarning", "^PrivateRaid", "^Boss", "^AlertFrame", "^OpenMapMinimap", "^ERB_", "^ECME_", "CooldownViewer$",
  "^WindwardUI", "^EllesmereEAB_XPBar$", "^EllesmereEAB_RepBar$", "^ForeverTracker", "Focus$" }
local STRATA = { BACKGROUND = true, LOW = true, MEDIUM = true }
local function seen(f, depth)
  for _, g in ipairs({ f:GetRegions() }) do
    if g:IsVisible() and g:GetAlpha() > 0.05 and (g:GetWidth() or 0) > 4 then return true end
  end
  if depth > 0 then
    for _, c in ipairs({ f:GetChildren() }) do
      if not c:IsForbidden() and c:IsVisible() and c:GetAlpha() > 0.05 and seen(c, depth - 1) then return true end
    end
  end
end
local function obstacles(mine)
  local list, W, H = {}, UIParent:GetWidth(), UIParent:GetHeight()
  for _, f in ipairs({ UIParent:GetChildren() }) do
    pcall(function()
      if f:IsForbidden() or mine[f] or base[f] or not f:IsVisible() or f:GetAlpha() < 0.1 or not STRATA[f:GetFrameStrata()] then return end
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

local function measure()
  local s, mine, pad = { units = {} }, {}, livePad()
  for k in pairs(NAMES) do
    local f = frameOf(k)
    if f then
      mine[f] = true
      if k ~= "ring" and k ~= "alerts" then s[k] = size(f) end
    end
  end
  if C_AddOns.IsAddOnLoaded("EllesmereUIChat") and _G.ChatFrame1:GetLeft() then s.chatAt = { rect(_G.ChatFrame1) } end
  local ring = frameOf("ring")
  if ring and ring:IsVisible() then s.ring = ringShape(ring) end
  local xp, rep = _G.EllesmereEAB_XPBar, _G.EllesmereEAB_RepBar
  if ns.on("xptop") then
    s.xp = xp and xp:IsShown() and size(xp) or nil
    s.rep = rep and rep:IsShown() and size(rep) or nil
  end
  local mm = _G.OpenMapMinimapFrame
  if not (mm and mm:IsVisible()) then mm = _G.MinimapCluster end
  if not (mm and mm:IsVisible() and (mm:GetLeft() or 0) > 0) then mm = _G.Minimap end
  if mm and mm:IsVisible() and (mm:GetLeft() or 0) > UIParent:GetWidth() / 2 then s.mm = { rect(mm) } end
  -- the quest column under the minimap: the list (keyboard) or the focused quest (controller)
  local W = UIParent:GetWidth()
  local q = _G.ObjectiveTrackerFrame
  if pad and ns.on("focus") then
    local t = s.mm and s.mm[2] or UIParent:GetHeight() * 0.72
    s.quest = { W - 290, t - 180, 270, 170 }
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
  s.obs = obstacles(mine)
  return s
end

-- The last layout is kept for this screen size and input mode and put back as soon as the world loads, so nothing is
-- seen moving.
local function remember(W, H)
  local c = { W = W, H = H, pad = livePad() }
  for k in pairs(NAMES) do
    local f = frameOf(k)
    local p = f and placed[f]
    if p then c[k] = { p[1], p[3], p[4], p[5] } end
  end
  WindwardUIDB.last = c
end
local function replay()
  local c = WindwardUIDB and WindwardUIDB.last
  if not c or c.pad ~= livePad() or unlocked() or not ns.on("layout") then return end
  if math.abs(c.W - UIParent:GetWidth()) > 1 or math.abs(c.H - UIParent:GetHeight()) > 1 then return end
  for k in pairs(NAMES) do
    local f, p = frameOf(k), c[k]
    if f and p and not placed[f] then pin(f, p[1], UIParent, p[2], p[3], p[4]) end
  end
end

local done
local TOPLEFT = { boss = true, group = true, party = true, speech = true }
local TOPRIGHT = { buffs = true, debuffs = true }
local function apply(why)
  if unlocked() or InCombatLockdown() or not ns.on("layout") then return end
  capture()
  local W, H = UIParent:GetWidth(), UIParent:GetHeight()
  local s = measure()
  local out = ns.solve(W, H, WindwardUIDB and WindwardUIDB.margin or 20, s)
  for k in pairs(NAMES) do
    local f, r = frameOf(k), out[k]
    if f and r then
      local q = ratio(f)
      if TOPLEFT[k] then
        pin(f, "TOPLEFT", UIParent, "BOTTOMLEFT", r[1] / q, (r[2] + r[4]) / q)
      elseif TOPRIGHT[k] then
        pin(f, "TOPRIGHT", UIParent, "BOTTOMLEFT", (r[1] + r[3]) / q, (r[2] + r[4]) / q)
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
    local dy = (b.kind == "unit" and out.unitDy or out.clusterDy) / ratio(f)
    if dy ~= 0 then pin(f, b[1], UIParent, b[2], b[3], b[4] + dy) end
  end
  remember(W, H)
  local rep = {}
  for k, v in pairs(out) do
    if type(v) == "table" then rep[#rep + 1] = ("%s %.0f,%.0f %.0fx%.0f"):format(k, v[1], v[2], v[3], v[4]) end
  end
  for _, o in ipairs(s.obs) do rep[#rep + 1] = ("obstacle %s %.0f,%.0f %.0fx%.0f"):format(o[5], o[1], o[2], o[3], o[4]) end
  WindwardUIDB.report = rep
  local line = ("layout %s %.0fx%.0f ring %s cluster %.0f units %.0f base %d obstacles %d"):format(livePad() and "pad" or "kbm", W, H,
    s.ring and ("%.0f..%.0f half %.0f"):format(s.ring.low, s.ring.high, s.ring.half) or "none", out.clusterDy, out.unitDy, n, #s.obs)
  if line ~= done then done = line; plog(line .. " " .. why) end
end
ns.applyLayout = apply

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
    local ok, err = pcall(apply, e)
    if not ok then plog("layout ERR " .. tostring(err)) end
  end)
end)
