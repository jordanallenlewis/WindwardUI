-- With a controller, a bag addon made for it, switched on for as long as the controller interface is. And whether a
-- window is open, for whoever asks.
local _, ns = ...
local livePad = ns.livePad
local function shown(f) return type(f) == "table" and f.IsVisible and not (f.IsForbidden and f:IsForbidden()) and f:IsVisible() end
function ns.windowsOpen()
  local m = GamepadMode and GamepadMode.FrameControlsManager
  if m and m.shownFrames and #m.shownFrames > 0 then return true end
  for n in pairs(UIPanelWindows or {}) do if shown(_G[n]) then return true end end
  for _, n in ipairs(ns.catalog.WINDOWS) do if shown(_G[n]) then return true end end
  return false
end
ns.answer("windowsOpen", ns.windowsOpen)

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
