-- In an inn or a city, while nothing is going on: buffs and what is for a fight fade away, and the world is there to look
-- at. Anything that needs them brings them back at once (Sense.lua); so does the mouse where they are.
local _, ns = ...
local GONE, BACK = 0.5, 0.15
local secret = issecretvalue or function() return false end

local groups, groupsAt = {}, -99
local function frames()
  if GetTime() < groupsAt then return groups end
  groupsAt, groups = GetTime() + 3, {}
  local cat = ns.catalog
  for k, g in pairs(cat.REST) do
    local list = {}
    for _, n in ipairs(g.names or {}) do if type(_G[n]) == "table" and _G[n].SetAlpha then list[#list + 1] = _G[n] end end
    groups[k] = list
  end
  for _, f in ipairs({ UIParent:GetChildren() }) do
    local n = not f:IsForbidden() and f:GetName()
    if n then
      for k, g in pairs(cat.REST) do if cat.like(n, g.like) then table.insert(groups[k], f) end end
    end
  end
  return groups
end
-- the mouse is where something of this group is: all of it is back
local function pointed(list)
  local x, y = GetCursorPosition()
  if secret(x) or not x then return false end
  for _, f in ipairs(list) do
    local hit = false
    pcall(function()
      if not f:IsVisible() then return end
      local l, b, w, h = f:GetRect()
      if secret(l) or secret(w) or not l then return end
      local s = f:GetEffectiveScale()
      hit = x >= l * s and x <= (l + w) * s and y >= b * s and y <= (b + h) * s
    end)
    if hit then return true end
  end
  return false
end

local mem, hoverAt, was = {}, {}, {}
local function work()
  local stage, want = ns.stage, {}
  if ns.on("rest") and not (EllesmereUI and EllesmereUI._unlockActive) then
    want = ns.resting(ns.facts(), mem, GetTime())
  else
    mem = {}
  end
  if next(want) == nil and next(was) == nil then return end
  local mouse = not ns.livePad()
  for k, list in pairs(frames()) do
    local hide = want[k] or false
    if hide and mouse and pointed(list) then hoverAt[k] = GetTime() end
    if hoverAt[k] and GetTime() - hoverAt[k] < 1 then hide = false end
    if hide or was[k] then
      for _, f in ipairs(list) do ns.stage.vote(f, "rest", hide and 0 or nil, hide and GONE or InCombatLockdown() and 0 or BACK) end
    end
    if hide ~= (was[k] or false) then ns.plog(("rest %s %s"):format(k, hide and "away" or "back")) end
    was[k] = hide or nil
  end
  if next(was) == nil then stage.clear("rest", nil, BACK) end -- a frame that is not found any more
end
function ns.restAway(k) return was[k] or false end
local working = ns.guard("rest", work)
C_Timer.NewTicker(0.1, working)
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_UPDATE_RESTING", "PLAYER_TARGET_CHANGED", "PLAYER_ENTERING_WORLD" }) do ev:RegisterEvent(e) end
ev:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_REGEN_DISABLED" then -- a fight: all of it, at once
    mem.busyAt = GetTime()
    ns.stage.clear("rest")
    ns.stage.clear("yield")
    was = {}
    return
  end
  working()
end)
ns.answer("restAway", ns.restAway)
