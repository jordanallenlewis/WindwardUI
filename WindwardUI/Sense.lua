-- What is going on, and whether any of it needs the fighting part of the interface. Pure rules first; they are tested
-- outside the game. Where the game keeps something a secret, it counts as needed.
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

if not CreateFrame then return end

local secret = issecretvalue or function() return false end
local function ask(fn, ...)
  if not fn then return false end
  local ok, v = pcall(fn, ...)
  if not ok then return true end
  if secret(v) then return true end
  return v and true or false
end
local touchedAt, healthAt = -99, -99
local TOUCH = { "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "DUEL_REQUESTED", "READY_CHECK", "LFG_PROPOSAL_SHOW", "RESURRECT_REQUEST",
  "PLAYER_DEAD", "PLAYER_REGEN_ENABLED", "UPDATE_VEHICLE_ACTIONBAR", "UPDATE_OVERRIDE_ACTIONBAR" }
local UNIT = { "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START" }
local ev = CreateFrame("Frame")
for _, e in ipairs(TOUCH) do pcall(ev.RegisterEvent, ev, e) end
for _, e in ipairs(UNIT) do pcall(ev.RegisterUnitEvent, ev, e, "player") end
for _, e in ipairs({ "UNIT_HEALTH", "UNIT_POWER_UPDATE" }) do pcall(ev.RegisterUnitEvent, ev, e, "player", "pet") end
ev:SetScript("OnEvent", function(_, e)
  if e == "UNIT_HEALTH" or e == "UNIT_POWER_UPDATE" then healthAt = GetTime() return end
  touchedAt = GetTime()
  if e == "PLAYER_REGEN_ENABLED" then healthAt = touchedAt end
end)

-- whether a controller button is down now: the release of a press that did something in the game does not reach an addon
function ns.padDown(b)
  local s = C_GamePad and C_GamePad.GetDeviceMappedState and C_GamePad.GetDeviceMappedState(C_GamePad.GetActiveDeviceID and C_GamePad.GetActiveDeviceID())
  local i = s and C_GamePad.ButtonBindingToIndex and C_GamePad.ButtonBindingToIndex(b)
  return i and type(s.buttons) == "table" and s.buttons[i + 1] == true or false
end
-- LB and RB held (or locked, as the game can be set to)
function ns.modifier()
  local m = GamepadMode
  return m and m.IsHUDBindingModifierDown and m.IsHUDBindingModifierDown() and true or false
end
-- the controller is in a window
function ns.padWindow()
  local m = GamepadMode and GamepadMode.FrameControlsManager
  return m and m.shownFrames and #m.shownFrames > 0 or false
end
local function shown(n)
  local f = _G[n]
  return type(f) == "table" and f.IsShown and ask(f.IsShown, f) or false
end
local function auras()
  local debuff, expiring = false, false
  local ok = pcall(function()
    debuff = C_UnitAuras.GetAuraDataByIndex("player", 1, "HARMFUL") ~= nil
    local now = GetTime()
    for i = 1, 40 do
      local a = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
      if not a then break end
      local t, d = a.expirationTime, a.duration
      if not secret(t) and not secret(d) and t and d and d > 60 and t > 0 and t - now < 60 then expiring = true end
    end
  end)
  return not ok or debuff, expiring
end
function ns.facts()
  local pad = ns.livePad()
  local f = { pad = pad, resting = ask(IsResting), combat = InCombatLockdown() or ask(UnitAffectingCombat, "player") or ask(UnitAffectingCombat, "pet") }
  if not f.resting then return f end
  f.level = UnitLevel and UnitLevel("player") or 99
  f.target = ask(UnitExists, "target")
  f.hostile = f.target and ask(UnitCanAttack, "player", "target") and not ask(UnitIsDead, "target")
    or ask(UnitExists, "softenemy") and ask(UnitCanAttack, "player", "softenemy") and not ask(UnitIsDead, "softenemy")
  f.soft = ask(UnitExists, "softinteract") or ask(UnitIsGameObject, "softinteract")
  f.prompt = ns.promptOn and ns.promptOn() or false
  f.held = pad and (ns.modifier() or ns.padDown("PADLTRIGGER") or ns.padDown("PADRTRIGGER") or ns.padDown("PADLSHOULDER") or ns.padDown("PADRSHOULDER"))
  f.busy = GetTime() - touchedAt < 0.5 or ask(GetCursorInfo) or ask(SpellIsTargeting) or ask(UnitInVehicle, "player") or ask(HasOverrideActionBar)
    or ask(HasVehicleActionBar) or ask(HasExtraActionBar) or ask(UnitIsDeadOrGhost, "player") or shown("EditModeManagerFrame")
    or EllesmereUI and EllesmereUI._unlockActive or shown("PlayerSpellsFrame") or shown("SpellBookFrame") or shown("MacroFrame")
    or shown("QuickKeybindFrame") or not pad and ns.windowsOpen and ns.windowsOpen() or false
  f.healthAt = healthAt
  f.debuff, f.expiring = auras()
  return f
end
