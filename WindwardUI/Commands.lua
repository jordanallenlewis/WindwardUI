-- /windward
local _, ns = ...
local LIVE = { bezel = true, comfort = true, rest = true, rested = true, camp = true, focus = true, prompt = true, room = true, sheathe = true, chatkey = true, camera = true, updates = true, autoupdate = true } -- at once, no reload
local PAGES = { home = "home", autopilot = "autopilot", starter = "autopilot", options = "layout", layout = "layout", screens = "screens", elements = "elements", controller = "controller",
  companions = "autopilot", share = "share", fonts = "fonts", news = "what's new", about = "about" }
SLASH_WINDWARDUI1, SLASH_WINDWARDUI2 = "/windward", "/wui"
SlashCmdList.WINDWARDUI = function(msg)
  if msg:match("^%s*$") and ns.ToggleMenu then C_Timer.After(0.2, function() ns.ToggleMenu() end) return end
  local cmd, arg = msg:lower():match("^(%S*)%s*(%S*)")
  if ns.ToggleMenu and PAGES[cmd] and not (ns.OPTIONS[cmd] ~= nil and (arg == "on" or arg == "off")) then
    C_Timer.After(0.2, function() ns.ToggleMenu(PAGES[cmd]) end) -- once the chat line has closed
  elseif ns.OPTIONS[cmd] ~= nil then
    local v
    if arg == "on" then v = true elseif arg == "off" then v = false else v = not ns.on(cmd) end
    ns.set(cmd, v)
    print(("WindwardUI: %s: %s.%s"):format(ns.OPTION_LABELS[cmd], v and "on" or "off", LIVE[cmd] and "" or " Type /reload to apply."))
  elseif cmd == "fire" and ns.campTest then
    ns.campTest()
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
  elseif cmd == "loot" and ns.lootFeed then
    ns.lootFeed(arg)
  elseif cmd == "record" and ns.record then
    ns.record(arg)
  elseif cmd == "plates" then
    ns.plateProbe()
  elseif cmd == "update" then
    if ns.updateReady() then ns.updateCard() else print("WindwardUI: " .. (WindwardUI_CompanionData and "this is the newest version." or "no update known. The WindwardUI updater finds them: github.com/jordanallenlewis/WindwardUI#updates")) end
  elseif cmd == "refresh" and ns.applyLayout then
    pcall(ns.applyLayout, "refresh")
  else
    print("WindwardUI: /windward opens the options. Also:")
    local names = {}
    for k in pairs(ns.OPTION_LABELS) do names[#names + 1] = k end
    table.sort(names)
    for _, k in ipairs(names) do print(("  /windward %s on|off  (%s) %s"):format(k, ns.on(k) and "on" or "off", ns.OPTION_LABELS[k])) end
    print("  /windward use <code>  use a layout someone shared; /windward undo takes it back")
    print("  /windward refresh  arrange again now")
    print("  /windward update  install a new version that is ready")
    print("  /windward margin <0-120>  distance from the screen edges, for TVs that cut them off")
  end
end
