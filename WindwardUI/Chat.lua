-- The chat, completely hidden and back: a key, /windward hide, or holding B with a controller. And the weapon sheathed or
-- drawn by holding X (the attack button). The buttons are only listened to: what they do in the game, they keep doing.
local _, ns = ...
local livePad = ns.livePad

-------------------------------------------------------------------------------
-- Chat
-------------------------------------------------------------------------------
local function hiddenNow() return type(WindwardUICharDB) == "table" and WindwardUICharDB.chatHidden == true end
local KEYS, kept = { "visibility", "visibilityModes", "visibilityMatch" }, nil
-- EllesmereUI's chat hides itself, when told to. Its own settings are back before it saves them.
local function euiChat()
  local d = C_AddOns.IsAddOnLoaded("EllesmereUIChat") and _G._ECHAT_DB
  local c = type(d) == "table" and type(d.profile) == "table" and d.profile.chat
  return type(c) == "table" and _G.EllesmereUI and EllesmereUI.RequestVisibilityUpdate and c or nil
end
local function giveBack()
  if not kept then return end
  for _, k in ipairs(KEYS) do kept.cfg[k] = kept[k] end
  kept = nil
end
local function euiHide(hide)
  local c = euiChat()
  if not c then return false end
  if kept and kept.cfg ~= c then giveBack() end -- another profile
  if hide and not kept then
    kept = { cfg = c }
    for _, k in ipairs(KEYS) do kept[k] = c[k]; c[k] = nil end
    c.visibility = "never"
    EllesmereUI.RequestVisibilityUpdate()
  elseif not hide and kept then
    giveBack()
    EllesmereUI.RequestVisibilityUpdate()
  end
  return true
end
-- the game's chat: see-through
local faded = {}
local function each(fn)
  for i = 1, NUM_CHAT_WINDOWS or 10 do
    for _, n in ipairs({ "ChatFrame" .. i, "ChatFrame" .. i .. "Tab", "ChatFrame" .. i .. "EditBox" }) do if _G[n] then fn(_G[n]) end end
  end
  for _, n in ipairs({ "GeneralDockManager", "ChatFrameMenuButton", "ChatFrameChannelButton", "QuickJoinToastButton",
    "ChatFrameToggleVoiceDeafenButton", "ChatFrameToggleVoiceMuteButton" }) do if _G[n] then fn(_G[n]) end end
end
local function plainHide(hide)
  if hide then
    each(function(f)
      if f:GetAlpha() > 0 then
        if faded[f] == nil then faded[f] = f:GetAlpha() end
        f:SetAlpha(0)
      end
    end)
  elseif next(faded) then
    for f, a in pairs(faded) do f:SetAlpha(a) end
    faded = {}
  end
end
-- someone is typing: shown for that long
local function typing()
  local f = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
  local n = f and f.GetName and f:GetName()
  return type(n) == "string" and n:find("^ChatFrame%d+EditBox$") ~= nil
end
local away = false
local function apply()
  local hide = (hiddenNow() or away) and not typing()
  if not euiHide(hide) then plainHide(hide) end
end
function ns.chatHidden() return hiddenNow() end
function ns.chatAway(v) -- out of the way of a window: Room.lua
  if v == away then return end
  away = v
  ns.guard("chat", apply)()
end
function ns.toggleChat(v)
  if type(WindwardUICharDB) ~= "table" then WindwardUICharDB = {} end
  if v == nil then v = not hiddenNow() end
  WindwardUICharDB.chatHidden = v or nil
  ns.guard("chat", apply)()
end
function WindwardUI_ToggleChat() ns.toggleChat() end
BINDING_NAME_WINDWARDUI_CHAT = "Hide or show the chat"
C_Timer.NewTicker(0.2, ns.guard("chat", function() if hiddenNow() or away or kept or next(faded) then apply() end end))

-------------------------------------------------------------------------------
-- Weapon
-------------------------------------------------------------------------------
function ns.sheathe()
  if type(ToggleSheath) ~= "function" then return end
  local was = GetSheathState and GetSheathState()
  ToggleSheath()
  C_Timer.After(1.5, function() ns.plog("weapon " .. tostring(was) .. " -> " .. tostring(GetSheathState and GetSheathState())) end)
end
-- X means something else in a window: equip, bind
local function inWindow()
  local m = GamepadMode and GamepadMode.FrameControlsManager
  return m and m.shownFrames and #m.shownFrames > 0
end

-------------------------------------------------------------------------------
-- Buttons
-------------------------------------------------------------------------------
local HOLD = 0.45
local press = 0
-- Whether a button is down now: the release of a press that did something in the game does not reach an addon.
local function isDown(b)
  local s = C_GamePad and C_GamePad.GetDeviceMappedState and C_GamePad.GetDeviceMappedState(C_GamePad.GetActiveDeviceID and C_GamePad.GetActiveDeviceID())
  local i = s and C_GamePad.ButtonBindingToIndex and C_GamePad.ButtonBindingToIndex(b)
  return i and type(s.buttons) == "table" and s.buttons[i + 1] == true or false
end
local lastWindow = 0
C_Timer.NewTicker(0.1, ns.guard("buttons", function() if inWindow() then lastWindow = GetTime() end end))
-- what a button does when it is held down alone, outside of windows (and not the press that closed one). Counted frame
-- by frame: while the game hangs, a short press would look like a long one.
local watch = CreateFrame("Frame")
watch:Hide()
local function held(b, fn)
  if isDown("PADLSHOULDER") or isDown("PADRSHOULDER") or isDown("PADLTRIGGER") or isDown("PADRTRIGGER") or inWindow() or GetTime() - lastWindow < 0.6 then return end
  watch.b, watch.fn, watch.mine, watch.t = b, fn, press, 0
  watch:Show()
end
watch:SetScript("OnUpdate", ns.guard("buttons", function(self, dt)
  if not isDown(self.b) or press ~= self.mine or inWindow() then self:Hide() return end
  self.t = self.t + math.min(dt, 0.05)
  if self.t < HOLD then return end
  self:Hide()
  self.fn()
end))
local f = CreateFrame("Frame", nil, UIParent)
f:SetScript("OnGamePadButtonDown", ns.guard("buttons", function(_, b)
  press = press + 1
  if not livePad() then return end
  local both = isDown("PADLSHOULDER") and isDown("PADRSHOULDER")
  if b == "PAD3" and ns.on("sheathe") and not InCombatLockdown() then
    held(b, function() if not InCombatLockdown() then ns.sheathe() end end)
  elseif b == "PAD2" and ns.on("chatkey") then
    held(b, function()
      ns.toggleChat()
      if UIErrorsFrame then UIErrorsFrame:AddMessage(ns.chatHidden() and "Chat hidden. Hold B to show it." or "Chat shown.", 0.49, 0.95, 0.6) end
    end)
  elseif both and b == "PADDDOWN" and hiddenNow() then
    ns.toggleChat(false) -- the game opens the chat with these
  end
end))
local armed
local function arm()
  if armed or InCombatLockdown() then return end
  armed = true
  f:SetPropagateKeyboardInput(true)
  f:EnableGamePadButton(true)
end
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_LOGOUT", "ADDONS_UNLOADING" }) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_LOGOUT" or e == "ADDONS_UNLOADING" then giveBack() else C_Timer.After(1, arm) end
end)
