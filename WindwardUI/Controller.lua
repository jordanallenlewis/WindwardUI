local _, ns = ...
local plog, livePad = ns.plog, ns.livePad

-- Automatic switching (off until turned on): the interface follows the device in use. /autopad on|off|status|pad|kbm
-- Changing InputDeviceInterfaceStyle makes the client reload the interface, and addon code may only do that inside a
-- real key or button press: the first button of a controller, or W/A/S/D in controller mode. Never in combat.
local CV_STYLE, PAD, KBM = "InputDeviceInterfaceStyle", "1", "0"
local function apOff() return not ns.on("autopad") end
local flipping
local function flip(style, why)      -- call only inside a hardware event
  if flipping or InCombatLockdown() then return end
  flipping = true
  plog("flip to " .. style .. " (" .. why .. ")")
  pcall(SetCVar, CV_STYLE, style)
  C_Timer.After(3, function() flipping = nil; plog("still here after flip, live pad " .. tostring(livePad())) end)
  pcall(C_UI.Reload)
end

local ap = CreateFrame("Frame", nil, UIParent)
local lastPad, WASD = 0, { W = true, A = true, S = true, D = true }
ap:SetScript("OnGamePadButtonDown", function(_, b)
  lastPad = GetTime()
  if not apOff() and not livePad() then flip(PAD, b) end
end)
ap:SetScript("OnKeyDown", function(_, k)
  if not apOff() and livePad() and WASD[k] and GetTime() - lastPad > 10 then flip(KBM, k) end
end)
local armed
local function arm()
  if armed or InCombatLockdown() then return end
  armed = true
  ap:SetPropagateKeyboardInput(true)
  ap:EnableKeyboard(true)
  ap:EnableGamePadButton(true)
end
for _, e in ipairs({ "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }) do ap:RegisterEvent(e) end
ap:SetScript("OnEvent", function(self, ev, arg)
  if ev == "ADDON_LOADED" then
    if arg ~= "WindwardUI" then return end
    self:UnregisterEvent("ADDON_LOADED")
    if not apOff() and C_CVar.GetCVar("GamePadEnable") == "0" then pcall(SetCVar, "GamePadEnable", "1") end
  elseif ev == "PLAYER_ENTERING_WORLD" then
    plog("enter world: cvar " .. tostring(GetCVar(CV_STYLE)) .. " live pad " .. tostring(livePad()))
    C_Timer.After(1, arm)
  else
    arm()
  end
end)
SLASH_AUTOPAD1 = "/autopad"
SlashCmdList.AUTOPAD = function(m)
  if m == "pad" then flip(PAD, "slash") return elseif m == "kbm" then flip(KBM, "slash") return end
  if m == "off" then ns.set("autopad", false) elseif m == "on" then ns.set("autopad", true) end
  print("AutoPad " .. (apOff() and "off" or "on") .. ", setting " .. tostring(GetCVar(CV_STYLE)) .. ", gamepad UI on screen " .. tostring(livePad()))
end

-- Blizzard places the Gamepad UI's aiming dot once, with the interface size of that moment, in units of that size. When
-- the size changes after that (a screen's own size taken up at login, or changed in the options), the dot drifts away
-- from where the game aims: up when the interface grows, down when it shrinks. Placed again after every size change.
local function recenter()
  local r = _G.GamepadReticle
  if r and r.Recenter and r:IsShown() then pcall(r.Recenter, r) end
end
local function soon() C_Timer.After(0, recenter) end
local rc = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do rc:RegisterEvent(e) end
rc:SetScript("OnEvent", function() soon(); C_Timer.After(2, recenter) end)
hooksecurefunc(UIParent, "SetScale", soon)
