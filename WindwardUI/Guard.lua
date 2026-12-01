-- Looks at what is really on the screen. What has come to lie on something (a frame of an addon that appeared since) is
-- arranged around, once; where there is no room for both, what can be missed goes out of sight until there is.
local _, ns = ...
local STAYS = 8 -- seconds something must be there before it counts
local since, tried = {}, {}

local function look()
  local stage = ns.stage
  if InCombatLockdown() then return end
  if ns.on("layout") then ns.listMoved() end
  if not ns.on("layout") or not ns.lastOut or ns.windowsOpen and ns.windowsOpen() or ns.padWindow()
    or EllesmereUI and EllesmereUI._unlockActive or _G.EditModeManagerFrame and EditModeManagerFrame:IsShown() then
    since = {}
    stage.clear("yield")
    return
  end
  local now, seen, keep, again = GetTime(), {}, {}, false
  for _, c in ipairs(ns.audit()) do
    local id = c[1] .. " under " .. tostring(c[3])
    seen[id] = true
    since[id] = since[id] or now
    if now - since[id] > STAYS then
      local sig = id .. " " .. ns.screenKey() .. tostring(ns.livePad())
      if not tried[sig] then
        tried[sig], again = now, true
        ns.plog("on something: " .. id)
      elseif now - tried[sig] > STAYS and ns.catalog.YIELD[c[1]] then
        keep[c[2]] = true
        stage.vote(c[2], "yield", 0, 0.5)
      end
    end
  end
  for id in pairs(since) do if not seen[id] then since[id] = nil end end
  stage.clear("yield", keep, 0.5)
  if again then ns.applyLayout("changed") end
end
C_Timer.NewTicker(3, ns.guard("looking", look))
