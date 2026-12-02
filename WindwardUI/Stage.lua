-- The stage: the one place that decides how visible a frame is. Parts of WindwardUI have a say (a window would cover it,
-- nothing is going on, it yields to something else), each under its own reason; the lowest counts. What a frame's own
-- addon wants is kept aside and is back the moment nobody has a say any more. The game may keep how visible a frame is a
-- secret: such a value can be kept and given back, not reckoned with, so those frames change at once instead of fading.
local _, ns = ...
local stage = {}
ns.stage = stage

-- the pure part: from what is wanted and how far it is, one step on
function stage.lowest(votes)
  local low
  for _, v in pairs(votes) do if not low or v < low then low = v end end
  return low
end
function stage.step(now, goal, dt, seconds)
  if seconds <= 0 then return goal end
  local d = dt / seconds
  if now < goal then return math.min(goal, now + d) end
  return math.max(goal, now - d)
end

local secret = issecretvalue or function() return false end
local recs, setting, moving, driver = {}, false, false, nil
local hooked, snaps = {}, {}
local function snap(f)
  if snaps[f] == nil then
    local n = f.GetName and f:GetName()
    snaps[f] = n and ns.catalog and ns.catalog.like(n, ns.catalog.SNAP) or false
  end
  return snaps[f]
end

local function write(f, v)
  setting = true
  pcall(f.SetAlpha, f, v)
  setting = false
end
local function show(f, r)
  if r.secret then
    -- nothing can be reckoned with: out of sight, or as its addon had it
    if r.now < 0.999 then write(f, r.now > 0.02 and r.now or 0) else write(f, r.base) end
  else
    r.wrote = r.base * r.now
    write(f, r.wrote)
  end
end
-- its addon has set it: that is what it goes back to
local function based(r, a)
  r.secret = secret(a)
  r.base = a
end
local function hook(f)
  if hooked[f] then return end
  hooked[f] = true
  hooksecurefunc(f, "SetAlpha", function(self, a)
    local r = recs[self]
    if setting or not r then return end
    based(r, a)
    show(self, r)
  end)
  if f.SetAlphaFromBoolean then
    hooksecurefunc(f, "SetAlphaFromBoolean", function(self)
      local r = recs[self]
      if setting or not r then return end
      based(r, self:GetAlpha())
      show(self, r)
    end)
  end
end

local function drop(f, r)
  recs[f] = nil
  write(f, r.base)
end
local function turn(dt)
  moving = false
  for f, r in pairs(recs) do
    -- set in a way that is not listened to
    if r.secret then
      if r.now < 0.02 then write(f, 0) end
    else
      local a = f:GetAlpha()
      if secret(a) then
        based(r, a)
      elseif r.wrote and math.abs(a - r.wrote) > 0.01 then
        based(r, a)
        show(f, r)
      end
    end
    if r.now ~= r.goal then
      local s = r.secret and 0 or r.seconds
      r.now = stage.step(r.now, r.goal, dt, s)
      show(f, r)
      if r.now ~= r.goal then moving = true end
    end
    if r.now >= 1 and next(r.votes) == nil then drop(f, r) end
  end
end

-- level: how visible at most (0 to 1), nil takes the say back. seconds: how long the change takes, all the way
function stage.vote(f, reason, level, seconds)
  local r = recs[f]
  if level and level >= 1 then level = nil end
  if not r then
    if not level then return end
    hook(f)
    r = { votes = {}, now = 1, goal = 1, seconds = 0 }
    based(r, f:GetAlpha())
    if not r.secret then r.wrote = r.base end
    recs[f] = r
  end
  if r.votes[reason] == level then return end
  r.votes[reason] = level
  local goal = stage.lowest(r.votes) or 1
  -- on its way there already: no slower for being asked again (a frame that goes as they sit down, and is moved meanwhile)
  local s = snap(f) and 0 or seconds or 0
  if goal == r.goal and r.now ~= goal then s = math.min(s, r.seconds) end
  r.goal, r.seconds = goal, s
  if r.seconds <= 0 or r.secret then
    r.now = r.goal
    show(f, r)
    if r.now >= 1 and next(r.votes) == nil then drop(f, r) end
  else
    moving = true
    if driver then driver:Show() end
  end
end
function stage.has(f, reason)
  local r = recs[f]
  return r and r.votes[reason] ~= nil or false
end
-- takes a reason back everywhere, or where keep says no
function stage.clear(reason, keep, seconds)
  local list = {}
  for f, r in pairs(recs) do if r.votes[reason] ~= nil and not (keep and keep[f]) then list[#list + 1] = f end end
  for _, f in ipairs(list) do stage.vote(f, reason, nil, seconds) end
end
function stage.any(reason)
  for _, r in pairs(recs) do if r.votes[reason] ~= nil then return true end end
  return false
end
-- as visible as its own addon wants it (1 where that is a secret), whatever is said here
function stage.own(f)
  local r = recs[f]
  if r then return r.secret and 1 or r.base end
  return ns.alpha(f)
end
-- who has a say on a frame, and how much (for the audit and the tests)
function stage.says(f)
  local r = recs[f]
  local out = {}
  if r then for k, v in pairs(r.votes) do out[k] = v end end
  return out
end
function stage.hidden(f)
  local r = recs[f]
  return r and r.goal < 0.05 or false
end
stage.turn = turn

-- A move or a change of size, never a jump: what moves fades out very fast, is moved while out of sight, and fades back
-- in. A second move before the first is done takes its place. Instant where fading cannot be seen or cannot be done:
-- not shown, out of sight already, in a fight, or with no timer (the tests).
stage.OUT, stage.IN = 0.09, 0.14
-- One transition for whatever changes at once: a change asked for while another is fading out is made with it, after it,
-- under the same fade, whatever it is for (sitting down by a fire grows the chat, moves the card and arranges the rest: one
-- fade out, all of it made, one fade in). A change asked for while the changes are being made is made right then: what it
-- moves is out of sight already. Each transition has its own say, so a frame in two does not come back before both are made.
local gliding, made, open, making = {}, 0, nil, false
function stage.busy() return open ~= nil or making end
-- frames that are moved whenever the layout is (the rested mark at the XP bar, the focused quest): out of sight with it
local followers = setmetatable({}, { __mode = "k" })
function stage.follows(f) if f then followers[f] = true end end
function stage.followers() local t = {} for f in pairs(followers) do t[#t + 1] = f end return t end
function stage.glide(frames, apply, key)
  if type(frames) ~= "table" then return apply() end
  if frames.GetObjectType then frames = { frames } end
  key = key or frames[1] or apply
  local seen = {}
  for _, f in ipairs(frames) do
    -- all-or-nothing frames would blink: they move as they are
    if f and f.IsVisible and f:IsVisible() and not snap(f) and stage.own(f) > 0.05 and not stage.hidden(f) then seen[#seen + 1] = f end
  end
  -- asked for while the changes are being made: made right then, unless it would be seen (then it has its own fade)
  if making and #seen == 0 then return apply() end
  local g = gliding[key] or open
  if g then -- already on its way out: this is made too, after what was asked before
    local before = g.apply
    g.apply = function() before(); apply() end
    gliding[key] = g
    for _, f in ipairs(seen) do
      if not g.has[f] then g.has[f] = true; g.frames[#g.frames + 1] = f; stage.vote(f, g.reason, 0, stage.OUT) end
    end
    return
  end
  if #seen == 0 or (InCombatLockdown and InCombatLockdown()) or not (C_Timer and C_Timer.After) then return apply() end
  made = made + 1
  g = { apply = apply, frames = seen, has = {}, reason = "glide" .. made, key = key }
  gliding[key], open = g, g
  for _, f in ipairs(seen) do g.has[f] = true; stage.vote(f, g.reason, 0, stage.OUT) end
  -- made once all of it is out of sight (not on a clock: a frame can start its fade a moment late), or soon anyway
  local since = GetTime()
  local function done()
    for k, v in pairs(gliding) do if v == g then gliding[k] = nil end end
    if open == g then open = nil end
    making = true
    local ok, err = pcall(g.apply)
    making = false
    if not ok and ns.plog then ns.plog("glide ERR " .. tostring(err)) end
    for _, f in ipairs(g.frames) do stage.vote(f, g.reason, nil, stage.IN) end
  end
  local function out()
    for _, f in ipairs(g.frames) do
      local r = recs[f]
      if r and r.now > 0.001 and not r.secret then return false end
    end
    return true
  end
  local wait
  wait = function()
    if out() or GetTime() - since > stage.OUT * 3 then done() else C_Timer.After(0.01, wait) end
  end
  C_Timer.After(stage.OUT, wait)
end
ns.glide = stage.glide

if not CreateFrame then return end
driver = CreateFrame("Frame")
driver:Hide()
local since = 0
driver:SetScript("OnUpdate", ns.guard("stage", function(self, dt)
  turn(math.min(dt, 0.1))
  if not moving then self:Hide() end
end))
C_Timer.NewTicker(0.05, ns.guard("stage", function()
  if next(recs) and not driver:IsShown() then turn(0) end
end))
-- EllesmereUI's own arranging: everything as it is
C_Timer.NewTicker(0.2, ns.guard("stage", function()
  if EllesmereUI and EllesmereUI._unlockActive then for f, r in pairs(recs) do drop(f, r) end end
end))
-- everything as its own addon has it, before the settings are saved
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGOUT")
ev:SetScript("OnEvent", function() for f, r in pairs(recs) do drop(f, r) end end)
