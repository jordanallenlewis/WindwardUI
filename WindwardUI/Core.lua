-- WindwardUI: a clean layout for World of Warcraft Forever that arranges itself for any screen, device and addon set.
-- WindwardUIDB (account) holds settings and a short log; WindwardUICharDB holds per-character flags.
local ADDON, ns = ...
WindwardUI = ns

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(self, _, name)
  if name ~= ADDON then return end
  self:UnregisterEvent("ADDON_LOADED")
  WindwardUIDB = WindwardUIDB or {}
  WindwardUICharDB = WindwardUICharDB or {}
end)

function ns.plog(m)
  WindwardUIDB = WindwardUIDB or {}
  local l = WindwardUIDB.padLog or {}
  WindwardUIDB.padLog = l
  l[#l + 1] = date("%H:%M:%S ") .. m
  while #l > 60 do table.remove(l, 1) end
end

function ns.livePad()
  return InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled() and true or false
end

local DEFAULT = { layout = true, xptop = true, focus = true, map = true, autopad = false }
local LABEL = {
  layout = "arrange the interface for this screen", xptop = "EllesmereUI XP bar on the top edge",
  focus = "with a controller, show only the focused quest",
  map = "with a controller, the map button opens the full-screen map", autopad = "switch interface with the device in use (reloads the interface)",
}
function ns.on(key)
  local o = WindwardUIDB and WindwardUIDB.opt
  local v = o and o[key]
  if v == nil then return DEFAULT[key] end
  return v
end
function ns.set(key, v)
  WindwardUIDB.opt = WindwardUIDB.opt or {}
  WindwardUIDB.opt[key] = v
end

SLASH_WINDWARDUI1, SLASH_WINDWARDUI2 = "/windward", "/wui"
SlashCmdList.WINDWARDUI = function(msg)
  local cmd, arg = msg:lower():match("^(%S*)%s*(%S*)")
  if DEFAULT[cmd] ~= nil then
    local v
    if arg == "on" then v = true elseif arg == "off" then v = false else v = not ns.on(cmd) end
    ns.set(cmd, v)
    print(("WindwardUI: %s %s. Type /reload to apply."):format(LABEL[cmd], v and "on" or "off"))
  elseif cmd == "margin" and tonumber(arg) then
    WindwardUIDB.margin = math.max(0, math.min(120, tonumber(arg)))
    print("WindwardUI: screen margin " .. WindwardUIDB.margin)
    if ns.applyLayout then pcall(ns.applyLayout, "margin") end
  elseif cmd == "scan" and SlashCmdList.PADSCAN then
    SlashCmdList.PADSCAN()
  elseif cmd == "refresh" and ns.applyLayout then
    pcall(ns.applyLayout, "refresh")
  else
    print("WindwardUI:")
    for _, k in ipairs({ "layout", "xptop", "focus", "map", "autopad" }) do
      print(("  /windward %s  (%s) %s"):format(k, ns.on(k) and "on" or "off", LABEL[k]))
    end
    print("  /windward refresh  arrange again now")
    print("  /windward margin <0-120>  distance from the screen edges, for TVs that cut them off")
  end
end
