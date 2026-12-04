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

-- The reload is never a surprise: the first press of the other device says it will happen, and a press after that,
-- once there was time to read it, does it. Unanswered, the notice goes away, and nothing happens.
local T = ns.theme
local READ, WAIT = 1.2, 20
local asked, note
local function build()
  note = CreateFrame("Frame", "WindwardUISwitch", UIParent)
  note:SetFrameStrata("DIALOG")
  T.native(note)
  note.title = T.gameText(note, 22, T.C.title)
  note.title:SetPoint("TOP", note, "TOP", 0, -16)
  note.line = T.gameText(note, 18, T.C.plain)
  note.line:SetPoint("TOP", note.title, "BOTTOM", 0, -8)
  note:Hide()
end
local function show(style)
  if not note then build() end
  note.title:SetText(style == PAD and "Switching to the controller" or "Switching to keyboard and mouse")
  note.line:SetText("The interface reloads to switch, with your next " .. (style == PAD and "button." or "key."))
  local w = math.ceil(math.max(note.title:GetStringWidth(), note.line:GetStringWidth())) + 48
  local h = math.ceil(note.title:GetStringHeight() + note.line:GetStringHeight()) + 16 + 8 + 18
  note:SetSize(w, h)
  -- as large as the screen needs for its distance (18: the text in it), and where it covers nothing, near the top
  local u, W, H = ns.unit(), UIParent:GetWidth(), UIParent:GetHeight()
  u = math.min(math.max(u, math.min(u * ns.UPTO, ns.readSize() / 18)), W * 0.8 / w)
  local x, y = W / 2 - w * u / 2, H * 0.8 - h * u
  if ns.spot then
    local fx, fy = ns.spot(x, y, w * u, h * u)
    if fx and fy then x, y = fx, fy end
  end
  note:SetScale(u)
  note:ClearAllPoints()
  note:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / u, y / u)
  T.fadeShown(note, true)
end
local function drop()
  asked = nil
  if note then T.fadeShown(note, false) end
end
local function want(style, why)        -- call only inside a hardware event
  if flipping or InCombatLockdown() then return end
  local now = GetTime()
  if asked and asked.style == style then
    if now - asked.at >= READ then
      asked = nil
      flip(style, why)
    end
    return
  end
  asked = { style = style, at = now }
  plog("asked to switch to " .. style .. " (" .. why .. ")")
  show(style)
  local this = asked
  C_Timer.After(WAIT, function() if asked == this then drop() end end)
end

local ap = CreateFrame("Frame", nil, UIParent)
local lastPad, WASD = 0, { W = true, A = true, S = true, D = true }
ap:SetScript("OnGamePadButtonDown", function(_, b)
  lastPad = GetTime()
  if not apOff() and not livePad() then want(PAD, b) end
end)
ap:SetScript("OnKeyDown", function(_, k)
  if not apOff() and livePad() and WASD[k] and GetTime() - lastPad > 10 then want(KBM, k) end
end)
local armed
local function arm()
  if armed or InCombatLockdown() then return end
  armed = true
  ap:SetPropagateKeyboardInput(true)
  ap:EnableKeyboard(true)
  ap:EnableGamePadButton(true)
end
for _, e in ipairs({ "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" }) do ap:RegisterEvent(e) end
ap:SetScript("OnEvent", function(self, ev, arg)
  if ev == "PLAYER_REGEN_DISABLED" then -- no switching in a fight: the notice would promise what cannot happen
    if asked then drop() end
  elseif ev == "ADDON_LOADED" then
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
