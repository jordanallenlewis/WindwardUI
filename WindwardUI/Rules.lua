-- Rules: from what is going on to what is needed. Nothing here asks the game anything; all of it is tested outside of it.
local _, ns = ...

local STEADY, AFTER, HEALTH = 4, 4, 6 -- seconds: in the resting area, since something happened, since health or power changed
ns.LEARN = 6 -- below this level the buttons stay: they are still being learned

-- f: what is going on now; mem: kept between calls. Returns whether all is calm.
function ns.calm(f, mem, now)
  if mem.first == nil then mem.first = now end
  if not f.resting then mem.restAt = nil elseif not mem.restAt then mem.restAt = now end
  if f.combat or f.hostile or f.busy or f.held then mem.busyAt = now end
  if not f.resting or f.combat then return false end
  if mem.busyAt and now - mem.busyAt < AFTER then return false end
  -- logged in where it is calm: calm from the start
  return now - mem.restAt >= STEADY or mem.restAt == mem.first
end
-- the groups (Catalog.lua) that are out of sight
function ns.resting(f, mem, now)
  if not ns.calm(f, mem, now) then return {} end
  local moved = f.healthAt and now - f.healthAt < HEALTH or false
  return {
    buffs = not f.expiring, debuffs = not f.debuff, bars = true, meters = true,
    units = not moved,
    target = not f.target,
    buttons = (f.level or 99) >= ns.LEARN and not (f.soft and not f.prompt),
  }
end

-- The chat while people are together: how many times as wide, as high and as large in its text. x, y, w, h: where it is;
-- right, top: how far it may reach. No smaller than it is, and the text no larger than the window carries.
-- By a campfire, alone on the screen: about half its width (on a very wide screen no wider than lines stay easy to read,
-- which goes by its height), under half its height, never smaller than it was.
function ns.chatCentred(w, h, W, room)
  if not (w and h) or w < 20 or h < 20 then return 1, 1, 1 end
  local kw = math.max(1, math.min(2.4, math.min(W * 0.56, room * 1.25) / w))
  local kh = math.max(1, math.min(2.2, room * 0.45 / h))
  return kw, kh, math.max(1, math.min(1.45, kw * 0.7, kh * 0.8))
end
function ns.chatGrown(x, y, w, h, right, top)
  if not (w and h) or w < 20 or h < 20 then return 1, 1, 1 end
  local kw = math.max(1, math.min(1.6, (right - x) / w))
  local kh = math.max(1, math.min(1.75, (top - y) / h))
  return kw, kh, math.max(1, math.min(1.4, kw * 0.95, kh))
end

-- A campfire. f: warm (sitting at it: when the minute ends, true where that cannot be read), benefit (until when Camp
-- Benefits last), near (one is near), moving, combat, dead. Returns: nothing, near, warming, blessed (just received), fireside.
-- The game takes these auras away and gives them anew all the time: what is gone for a moment is not gone, and what is
-- received again every minute is received once per visit (mem.renewed says that it was received again). A fire nobody has
-- set up camp around gives nothing at the end of the minute: that is sitting by the fire all the same, until one gets up.
ns.BLESSED = 7
local GONE, LEFT = { warm = 2.5, near = 4 }, 30
function ns.campState(f, mem, now)
  -- in a fight the camp's aura may not be readable: what it was before stands, and the first moments after are not a gift
  if f.combat or f.dead then
    mem.blessedAt, mem.warmAt, mem.nearAt, mem.ends, mem.sat = nil, nil, nil, nil, nil
    mem.fightAt = now
    return
  end
  local had = mem.benefit
  mem.benefit = f.benefit or false
  if mem.fightAt and now - mem.fightAt < 5 then had = nil end
  if f.warm then
    mem.ends = type(f.warm) == "number" and f.warm or mem.ends or now + 60
    mem.warmAt = now
  elseif mem.ends and now > mem.warmAt + 0.6 then
    if now > mem.ends - 1 then mem.sat, mem.full = true, true end
    mem.ends = nil
  end
  if f.moving and not f.warm then mem.sat = nil end
  if f.near then mem.nearAt = now end
  if f.warm or f.near then
    if not mem.hereAt or now - mem.hereAt > LEFT then mem.blessed, mem.full = nil, nil end
    mem.hereAt = now
  end
  -- received, or received anew; not when it was there already as the world loaded
  if had ~= nil and f.benefit and (not had or type(f.benefit) == "number" and type(had) == "number" and f.benefit > had + 20) then
    if mem.blessed then mem.renewed = true else mem.blessed, mem.blessedAt = true, now end
  end
  if mem.blessedAt and now - mem.blessedAt < ns.BLESSED then return "blessed" end
  if mem.warmAt and now - mem.warmAt < GONE.warm then return f.benefit and "fireside" or "warming" end
  local near = mem.nearAt and now - mem.nearAt < GONE.near
  if mem.sat and (near or not mem.nearAt) then return "fireside" end
  if near and not f.benefit and not mem.full then return "near" end
end
-- how long, as it is said
function ns.span(s)
  s = math.max(0, s)
  if s >= 3540 then return ("%d h"):format(math.floor(s / 3600 + 0.5)) end
  if s >= 90 then return ("%d min"):format(math.floor(s / 60 + 0.5)) end
  return ("%d s"):format(math.ceil(s))
end

-- whether version a is newer than version b ("3.10.0" is newer than "3.9.2")
function ns.newer(a, b)
  local function nums(v)
    local t = {}
    for d in tostring(v or ""):gmatch("%d+") do t[#t + 1] = tonumber(d) end
    return t
  end
  local x, y = nums(a), nums(b)
  for i = 1, math.max(#x, #y) do
    local p, q = x[i] or 0, y[i] or 0
    if p ~= q then return p > q end
  end
  return false
end
