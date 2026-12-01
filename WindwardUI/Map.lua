local _, ns = ...
local plog, livePad = ns.plog, ns.livePad

-- Map button (View): opens the world map (OpenMap too) full screen with the map cursor; pressed again, closes it.
--
-- Blizzard puts the controller on the quest log whenever the map opens, so opened full screen it has no cursor. Its
-- own way there is three presses: open the map with the quest log, D-pad left (the map), D-pad down (full screen).
-- The button clicks Blizzard's own buttons for those three in one press, through a secure macro: addon code calling
-- the map's functions itself would make the game block the controller's close and interact buttons afterwards.
-- With another window open and the map closed, the button keeps Blizzard's use (focus that window). Bindings and
-- secure buttons cannot change in combat: they keep the state they had when the fight began.
local VIEW = GAMEPAD_MENU_LEFT or "PADBACK"
local openBtn = CreateFrame("Button", "WindwardUIMapOpen", UIParent, "SecureActionButtonTemplate")
openBtn:RegisterForClicks("AnyDown", "AnyUp")
openBtn:SetAttribute("type", "macro")
openBtn:SetAttribute("macrotext", "/click QuestLogMicroButton LeftButton 1\n"
  .. "/click InputFunctionBindingButton_PADDLEFT LeftButton 1\n"
  .. "/click InputFunctionBindingButton_PADDDOWN LeftButton 1")
local closeBtn = CreateFrame("Button", "WindwardUIMapClose", UIParent, "SecureActionButtonTemplate")
closeBtn:RegisterForClicks("AnyDown", "AnyUp")
closeBtn:SetAttribute("type", "click")

local openOwner, closeOwner, openOn = CreateFrame("Frame"), CreateFrame("Frame"), nil
local function openKey()
  if InCombatLockdown() then return end
  local m = GamepadMode and GamepadMode.FrameControlsManager
  local n = m and m.shownFrames and #m.shownFrames or 0
  local want = livePad() and ns.on("map") and n == 0 and true or false
  if want == openOn then return end
  ClearOverrideBindings(openOwner)
  if want then SetOverrideBindingClick(openOwner, false, VIEW, "WindwardUIMapOpen", "LeftButton") end
  if openOn == nil then plog("mapkey " .. tostring(want) .. " -> " .. tostring(GetBindingAction(VIEW, true))) end
  openOn = want
end
-- while the full-screen map has the controller, View closes it (above Blizzard's binding, which is set again often)
local function closeKey()
  if InCombatLockdown() then return end
  ClearOverrideBindings(closeOwner)
  local w = WorldMapFrame
  if w and w:IsShown() and livePad() and ns.on("map") and w.IsMaximized and w:IsMaximized() and WorldMapFrameCloseButton then
    closeBtn:SetAttribute("clickbutton", WorldMapFrameCloseButton)
    SetOverrideBindingClick(closeOwner, true, VIEW, "WindwardUIMapClose", "LeftButton")
  end
end
local hooked
local function hookMap()
  local w = WorldMapFrame
  if hooked or not w then return end
  hooked = true
  for _, k in ipairs({ "worldMapFooter", "questLogFooter" }) do
    local foot = w[k]
    for _, fn in ipairs({ "ShowAndActivateBindings", "HideAndDeactivateBindings", "Refresh" }) do
      if foot and type(foot[fn]) == "function" then hooksecurefunc(foot, fn, closeKey) end
    end
  end
  for _, fn in ipairs({ "Maximize", "Minimize" }) do hooksecurefunc(w, fn, closeKey) end
  w:HookScript("OnHide", closeKey)
  -- how each opening went, for the log
  w:HookScript("OnShow", function()
    C_Timer.After(0.5, function()
      if not w:IsShown() then return end
      plog(("map: focus %s full %s cursor %s openmap %s"):format(tostring(w.currentFocus), tostring(w:IsMaximized()),
        tostring(SoftCursor and SoftCursor:IsShown()), tostring(OpenMapDB and OpenMapDB.worldmap and OpenMapDB.worldmap.padView)))
    end)
  end)
end
local mapEvents = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }) do mapEvents:RegisterEvent(e) end
mapEvents:SetScript("OnEvent", ns.guard("map button", function() hookMap(); openKey(); closeKey() end))
C_Timer.NewTicker(0.15, ns.guard("map button", openKey))
