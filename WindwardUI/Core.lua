-- WindwardUI: a clean layout for World of Warcraft Forever that arranges itself for any screen, device and addon set.
-- WindwardUIDB (account) holds settings and a short log; WindwardUICharDB holds per-character flags.
local ADDON, ns = ...
WindwardUI = ns

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(self, _, name)
  if name ~= ADDON then return end
  self:UnregisterEvent("ADDON_LOADED")
  ns.openStore()
end)

function ns.plog(m)
  WindwardUIDB = WindwardUIDB or {}
  local l = WindwardUIDB.padLog or {}
  WindwardUIDB.padLog = l
  l[#l + 1] = date("%H:%M:%S ") .. m
  while #l > 60 do table.remove(l, 1) end
end

-- Every part runs behind this: an error in one is logged and leaves the rest alone. A part that keeps failing stops for
-- the session; after three such sessions it stays off until the next version.
local VERSION = C_AddOns.GetAddOnMetadata(ADDON, "Version") or ""
local fails, last, stopped = {}, {}, {}
local function trips(part)
  local t = WindwardUIDB and WindwardUIDB.trips
  t = t and t[part]
  return type(t) == "table" and t.version == VERSION and tonumber(t.n) or 0
end
function ns.stopped(part) return stopped[part] or trips(part) >= 3 end
function ns.guard(part, fn)
  return function(...)
    if ns.stopped(part) then return end
    local ok, err = pcall(fn, ...)
    if ok then return err end
    local now = GetTime()
    if last[part] and now - last[part] < 5 then return end
    last[part], fails[part] = now, (fails[part] or 0) + 1
    ns.plog(part .. " ERR " .. tostring(err))
    if fails[part] < 5 then return end
    stopped[part] = true
    WindwardUIDB.trips = WindwardUIDB.trips or {}
    WindwardUIDB.trips[part] = { version = VERSION, n = trips(part) + 1 }
    print(("WindwardUI: %s stopped after errors. Everything else carries on. Please send the report from /windward about."):format(part))
  end
end

-- how visible a frame is; what the game keeps a secret counts as visible
function ns.alpha(f)
  local a = f:GetAlpha()
  return issecretvalue and issecretvalue(a) and 1 or a
end

function ns.livePad()
  return InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled() and true or false
end

-- Out of the box WindwardUI arranges what is there and nothing else. Everything beyond that is turned on by the player.
local DEFAULT = { layout = true, xptop = false, focus = false, map = false, autopad = false, fonts = false,
  windows = false, padbags = false, sheathe = false, chatkey = false, route = false, prompt = false, rest = false, room = true, wide = true }
local LABEL = {
  layout = "arrange the interface for this screen", xptop = "XP bar along the top edge",
  focus = "with a controller, show only the focused quest",
  fonts = "your own fonts for the game's text",
  windows = "with a controller, larger shop, bank, mail and bag windows", padbags = "with a controller, Baganator's bags",
  sheathe = "with a controller, holding X sheathes or draws the weapon",
  prompt = "the button to press over whoever or whatever it is for",
  rest = "in inns and cities, buffs and what is for a fight fade away while nothing is going on",
  wide = "on very wide screens, everything within comfortable view",
  room = "what a window would cover steps out of sight",
  route = "with a controller, Shortest Path's route on OpenMap's map",
  chatkey = "with a controller, holding B hides or shows the chat",
  map = "with a controller, the map button opens the full-screen map", autopad = "switch interface with the device in use (reloads the interface)",
}
function ns.on(key)
  local o = WindwardUIDB and WindwardUIDB.opt
  local v
  if type(o) == "table" then v = o[key] end
  if type(v) ~= "boolean" then return DEFAULT[key] end
  return v
end
function ns.set(key, v)
  WindwardUIDB.opt = WindwardUIDB.opt or {}
  WindwardUIDB.opt[key] = v
end

local LIVE = { rest = true, focus = true, prompt = true, room = true, sheathe = true, chatkey = true } -- at once, no reload
local PAGES = { home = "home", autopilot = "autopilot", starter = "autopilot", options = "layout", screens = "screens", elements = "elements", controller = "controller",
  companions = "companions", share = "share", fonts = "fonts", news = "what's new", about = "about" }
SLASH_WINDWARDUI1, SLASH_WINDWARDUI2 = "/windward", "/wui"
SlashCmdList.WINDWARDUI = function(msg)
  if msg:match("^%s*$") and ns.ToggleMenu then C_Timer.After(0.2, function() ns.ToggleMenu() end) return end
  local cmd, arg = msg:lower():match("^(%S*)%s*(%S*)")
  if ns.ToggleMenu and (PAGES[cmd]) then
    C_Timer.After(0.2, function() ns.ToggleMenu(PAGES[cmd]) end) -- once the chat line has closed
  elseif DEFAULT[cmd] ~= nil then
    local v
    if arg == "on" then v = true elseif arg == "off" then v = false else v = not ns.on(cmd) end
    ns.set(cmd, v)
    print(("WindwardUI: %s: %s.%s"):format(LABEL[cmd], v and "on" or "off", LIVE[cmd] and "" or " Type /reload to apply."))
  elseif cmd == "welcome" and ns.welcome then
    C_Timer.After(0.2, ns.welcome)
  elseif cmd == "margin" and tonumber(arg) then
    ns.setMargin(math.max(0, math.min(120, tonumber(arg))))
    print("WindwardUI: screen margin " .. ns.margin() .. " on " .. ns.screenKey())
    if ns.applyLayout then pcall(ns.applyLayout, "margin") end
  elseif cmd == "scan" and SlashCmdList.PADSCAN then
    SlashCmdList.PADSCAN()
  elseif cmd == "restore" then
    print(ns.restoreBackup() and "WindwardUI: the settings from before the last update are back. Type /reload." or "WindwardUI: no copy of older settings.")
  elseif cmd == "use" then
    local t, why = ns.decode(msg)
    if not t then
      print("WindwardUI: " .. (why == "newer" and "this code needs a newer version." or why == "cut off" and "this code is not complete." or "no layout code."))
    else
      ns.useCode(t)
      ns.applyLayout("share")
      print("WindwardUI: layout in use. /windward undo takes it back.")
    end
  elseif cmd == "undo" then
    print(ns.undoCode() and "WindwardUI: your layout from before is back." or "WindwardUI: nothing to take back.")
    ns.applyLayout("share")
  elseif cmd == "hide" then
    ns.toggleChat()
    if ns.chatHidden() then print("WindwardUI: chat hidden. /windward hide brings it back.") end
  elseif cmd == "weapon" then
    ns.sheathe()
  elseif cmd == "refresh" and ns.applyLayout then
    pcall(ns.applyLayout, "refresh")
  else
    print("WindwardUI: /windward opens the options. Also:")
    for _, k in ipairs({ "layout", "xptop", "focus", "map", "autopad" }) do
      print(("  /windward %s  (%s) %s"):format(k, ns.on(k) and "on" or "off", LABEL[k]))
    end
    print("  /windward use <code>  use a layout someone shared; /windward undo takes it back")
    print("  /windward refresh  arrange again now")
    print("  /windward margin <0-120>  distance from the screen edges, for TVs that cut them off")
  end
end
