-- With EllesmereUI: WindwardUI's own section in its options window, through its plugin API (PLUGINS_API.md). The rows
-- are EllesmereUI's own widgets; /windward keeps WindwardUI's window for everything else.
local ADDON, ns = ...

local function register()
  local E = _G.EllesmereUI
  if not (E and E.RegisterPlugin) or (E.IsPluginRegistered and E.IsPluginRegistered(ADDON)) then return end
  E.RegisterPlugin(ADDON, {
    label = "WindwardUI",
    modules = { {
      key = "Steward",
      title = "Your addons, together",
      description = "WindwardUI places every addon's frames for the screen you are on and sets them up to work together.",
      pages = { "Screen", "Setup" },
      buildPage = function(page, parent, y0)
        local W, y, h, _ = E.Widgets, y0, 0, nil
        local quiet = E.IsSearchPrebuild and E.IsSearchPrebuild()
        local function act(fn) return function() if not quiet then fn() end end end
        if page == "Screen" then
          _, h = W:SectionHeader(parent, "THIS SCREEN", y); y = y - h
          _, h = W:Toggle(parent, "Arrange for this screen", y, function() return ns.on("layout") end, function(v)
            ns.set("layout", v)
            if v and ns.applyLayout then ns.applyLayout("menu") end
          end, "Off puts every frame back where its addon had it."); y = y - h
          _, h = W:Toggle(parent, "Sizes for your eyes", y, function() return ns.on("comfort") end, function(v) ns.set("comfort", v) end,
            "With Autopilot: letters large enough for how far away this screen is."); y = y - h
          _, h = W:WideButton(parent, "Arrange now", y, act(function() if ns.applyLayout then ns.applyLayout("refresh") end end)); y = y - h
          _, h = W:WideButton(parent, "Open WindwardUI", y, act(function() if ns.ToggleMenu then ns.ToggleMenu("screens") end end)); y = y - h
        else
          _, h = W:SectionHeader(parent, "AUTOPILOT", y); y = y - h
          _, h = W:WideButton(parent, "Set up every addon", y, act(function() if ns.ToggleMenu then ns.ToggleMenu("autopilot") end end)); y = y - h
        end
        return math.abs(y - y0)
      end,
    } },
  })
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", ns.guard("plugin", register))
