-- WindwardUI: a clean layout for World of Warcraft Forever that arranges itself for any screen, device and addon set.
-- WindwardUIDB (account) holds settings and a short log; WindwardUICharDB holds per-character flags.
local ADDON, ns = ...
WindwardUI = ns

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(self, _, name)
  if name ~= ADDON then return end
  self:UnregisterEvent("ADDON_LOADED")
  ns.emit("open")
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
  windows = false, padbags = false, sheathe = false, chatkey = false, route = false, prompt = false, rest = false, rested = false, camp = false, bezel = false, room = true, wide = true, comfort = true, camera = false, xpcolor = false,
  updates = true, autoupdate = false }
local LABEL = {
  layout = "arrange the interface for this screen", xptop = "XP bar along the top edge",
  focus = "with a controller, show only the focused quest",
  fonts = "your own fonts for the game's text",
  windows = "with a controller, larger shop, bank, mail and bag windows", padbags = "with a controller, Baganator's bags",
  sheathe = "with a controller, holding X sheathes or draws the weapon",
  prompt = "the button to press over whoever or whatever it is for",
  rest = "in inns and cities, buffs and what is for a fight fade away while nothing is going on",
  rested = "how much rested experience there is, at the XP bar",
  camp = "the warmth of a campfire, and the people around it",
  comfort = "with Autopilot, sizes for the distance this screen is looked at from",
  wide = "on very wide screens, everything within comfortable view",
  room = "what a window would cover steps out of sight",
  route = "with a controller, Shortest Path's route on OpenMap's map",
  bezel = "the frame and buttons of the minimap only while the mouse is on it (OpenMap Minimap)",
  chatkey = "with a controller, holding B hides or shows the chat",
  camera = "with a controller, the camera over the shoulder (DynamicCam)",
  xpcolor = "Better Forever XP in the colors of the game's world: a bronze edge, deep blue while rested, violet otherwise",
  updates = "say when a new version is ready to install",
  autoupdate = "with the WindwardUI updater, install new versions by themselves (used from the next reload)",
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
  ns.emit("set", key, v)
end
ns.OPTIONS, ns.OPTION_LABELS = DEFAULT, LABEL
