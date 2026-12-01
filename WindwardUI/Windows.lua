-- With a controller: the game's own shop, bank, mail, trainer and bag windows larger, and a bag addon made for the
-- controller switched on for as long as the controller interface is. Off until turned on.
--
-- Only the scale of a window is set, never a field or a script of it: the game's controller navigation stays its own.
local _, ns = ...
local livePad = ns.livePad
local LIST = { "MerchantFrame", "BankFrame", "MailFrame", "ClassTrainerFrame", "TradeFrame", "GuildBankFrame", "ItemTextFrame", "GossipFrame",
  "StableFrame", "AuctionFrame", "AuctionHouseFrame", "CharacterFrame", "ContainerFrameCombinedBags" }
local MOST = 1.5
local was = {} -- by name: the scale a window had, and the one it was given

-- how large: up to MOST, never past 80% of the screen's height or half its width
function ns.windowScale(w, h, sw, sh)
  if not (w and h) or w < 50 or h < 50 then return 1 end
  return math.max(1, math.min(MOST, sh * 0.80 / h, sw * 0.5 / w))
end
-- what an item says, while a window is open
local tip
local function tips(on)
  local f, m = GameTooltip, GamepadMode and GamepadMode.FrameControlsManager
  if not f then return end
  on = on and m and m.shownFrames and #m.shownFrames > 0
  if on and not tip then
    tip = f:GetScale()
    f:SetScale(tip * 1.3)
  elseif not on and tip then
    f:SetScale(tip)
    tip = nil
  end
end
local function fit()
  if InCombatLockdown() then return end
  local on = livePad() and ns.on("windows")
  tips(on)
  for _, name in ipairs(LIST) do
    local f = _G[name]
    if type(f) == "table" and f.GetScale and f:IsShown() and f:GetParent() == UIParent then
      local now, w = f:GetScale(), was[name]
      if on then
        if not w or math.abs(now - w.gave) > 0.01 then w = { had = now }; was[name] = w end
        local s = w.had * ns.windowScale(f:GetWidth() * w.had, f:GetHeight() * w.had, UIParent:GetWidth(), UIParent:GetHeight())
        if math.abs(now - s) > 0.01 then
          f:SetScale(s)
          f:SetClampedToScreen(true)
        end
        w.gave = s
      elseif w then
        if math.abs(now - w.gave) < 0.01 then f:SetScale(w.had) end
        was[name] = nil
      end
    end
  end
end
C_Timer.NewTicker(0.2, ns.guard("windows", function() if ns.on("windows") or next(was) or tip then fit() end end))

-- Addons for one kind of interface: on with it, off without it. They load with the interface, so the state is set as the
-- game saves, for the interface that comes next.
local OTHER = "EllesmereUIBags" -- steps aside with the controller interface anyway, but warns about the other one
function ns.padBags() return C_AddOns.DoesAddOnExist("Baganator") end
function ns.padAddons(pad)
  if type(WindwardUICharDB) ~= "table" then WindwardUICharDB = {} end
  if not ns.padBags() or not ns.on("padbags") then return false end
  local me, changed = UnitGUID("player"), false
  local function want(id, on)
    if not C_AddOns.DoesAddOnExist(id) or (C_AddOns.GetAddOnEnableState(id, me) > 0) == on then return end
    if on then C_AddOns.EnableAddOn(id, me) else C_AddOns.DisableAddOn(id, me) end
    changed = true
  end
  want("Baganator", pad)
  if pad then
    want("Syndicator", true) -- what Baganator reads the bags with; others may use it too, so it stays
    if C_AddOns.DoesAddOnExist(OTHER) and C_AddOns.GetAddOnEnableState(OTHER, me) > 0 then
      WindwardUICharDB.bagsOff = true -- only what was turned off here is turned on again
      want(OTHER, false)
    end
  elseif WindwardUICharDB.bagsOff then
    WindwardUICharDB.bagsOff = nil
    want(OTHER, true)
  end
  if changed then C_AddOns.SaveAddOns() end
  return changed
end
-- turned off: as without a controller
function ns.setPadBags(v)
  ns.set("padbags", true)
  ns.padAddons(v and livePad())
  ns.set("padbags", v)
end
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGOUT")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", ns.guard("controller addons", function(_, e)
  if e == "PLAYER_LOGOUT" then ns.padAddons(tostring(GetCVar("InputDeviceInterfaceStyle")) == "1") return end
  if ns.padAddons(livePad()) then print("WindwardUI: the bags for this interface are there after one more /reload.") end
end))
