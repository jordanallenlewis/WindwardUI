-- Autopilot: for a first character, or whoever does not want to think about an interface. One press that turns on every extra, the addons that go with them, and settings that suit a first character.
-- Only ever on the player's word, and it can be taken back.
--
--   * Addons cannot be downloaded from the game. What is installed is turned on, what is missing is listed.
--   * Other addons save their settings as the game reloads, over anything changed before. So theirs are written then, after
--     them. An addon that was off has no settings in memory: it gets its own with the next reload.
--   * What was there before is kept, value by value, and put back by undo.
--   * Nothing is made that is not there, except where an addon fills in the rest by itself (marked new).
local ADDON, ns = ...

-- folder, name, what it is for, page on CurseForge, and the folders that come with it
ns.STARTER_ADDONS = {
  { "EllesmereUI", "EllesmereUI", "Unit frames, action bars, chat, bags.", "ellesmereui", { "EllesmereUIActionBars", "EllesmereUINameplates",
    "EllesmereUIUnitFrames", "EllesmereUICooldownManager", "EllesmereUIResourceBars", "EllesmereUIRaidFrames", "EllesmereUIDamageMeters",
    "EllesmereUIAuraBuffReminders", "EllesmereUIQoL", "EllesmereUIForeverEssentials", "EllesmereUIBlizzardSkin", "EllesmereUIChat",
    "EllesmereUIBags", "EllesmereUIQuestTracker" } },
  { "Questie", "Questie", "Shows on the map where quests are.", "questie", { "QuestieDB" } },
  { "ShortestPathForever", "Shortest Path Forever", "Leads you to the quest you follow.", "shortest-path-forever" },
  { "OpenMap", "OpenMap", "A world map you can zoom.", "openmap" },
  { "OpenMapMinimap", "OpenMap Minimap", "The same map as minimap.", "openmap-minimap" },
  { "Spoken", "Spoken", "Reads quests and books aloud.", "spoken", { "SpokenAll", "Spoken_Quests", "Spoken_Places", "Spoken_Readables",
    "Spoken_Bosses", "SpokenQuestsAudio", "SpokenQuestsAudioShared", "SpokenQuestsAudioGossip", "SpokenQuestsAudioAlliance",
    "SpokenQuestsAudioHorde", "SpokenPlacesAudio", "SpokenReadablesAudio", "SpokenBossesAudio" } },
  { "DialogueUI", "Dialogue UI", "Quest text as a page to read.", "dialogueui" },
  { "Baganator", "Baganator", "Bags made for the controller.", "baganator", nil, true }, -- only with the controller interface
  { "BetterForeverXP", "Better Forever XP", "A slim, good-looking XP bar.", "better-forever-xp" },
  { "Leatrix_Plus", "Leatrix Plus", "Sells junk, repairs, loots faster.", "leatrix-plus" },
  { "Lucid", "Lucid", "The interface fades until you need it.", "lucid" },
  { "Embers", "Embers", "A quiet moment at a campfire.", "emberscampfire" },
  { "ForeverInteract", "Forever Interact", "Marks what you can use nearby.", "forever-interact" },
}
-- two addons for one job: the second steps aside for the first
local INSTEAD = { { "OpenMapMinimap", "EllesmereUIMinimap" }, { "EllesmereUI", "EllesmereUIDataBars" }, { "EllesmereUI", "EllesmereUIQuickdraw" },
  { "EllesmereUI", "EllesmereUIMythicTimer" } }
local EXTRAS = { "layout", "map", "autopad", "padbags" }
local CVARS = {
  { "cameraDistanceMaxZoomFactor", "2.6" }, { "cameraZoomSpeed", "20" }, { "showTimestamps", "%I:%M " },
  { "nameplateShowEnemies", "1" }, { "nameplateShowFriendlyPlayers", "1" }, { "nameplateShowOnlyNameForFriendlyPlayerUnits", "1" },
  { "nameplateShowClassColor", "1" }, { "nameplateShowFriendlyClassColor", "1" }, { "nameplateUseClassColorForFriendlyPlayerUnitNames", "1" },
  { "GamepadShowPersistentInputLegend", "0" },
  -- the names of other players' pets stand in the world, as large as they are near
  { "UnitNameFriendlyPetName", "0", 2 }, { "UnitNameFriendlyMinionName", "0", 2 }, { "UnitNameFriendlyGuardianName", "0", 2 },
  -- for a first character: everything is looted, new things are compared with what is worn, the interact key finds what is near
  { "autoLootDefault", "1", 3 }, { "alwaysCompareItems", "1", 3 }, { "autoQuestWatch", "1", 3 },
}
local CVAR_REV = 3

-- { addon, saved variable, path, value, new }: "*" in a path is every entry that is a table
local W = {}
-- rev: since when; what an addon has had already is not written again
local REV = { EllesmereUI = 4, Embers = 2, OpenMapMinimap = 2, ShortestPathForever = 2 }
local function set(addon, var, path, value, new, rev, when) W[#W + 1] = { addon, var, path, value, new, rev or 1, when } end
local function had(st, addon)
  local d = st.done[addon]
  return d == true and 1 or tonumber(d) or 0
end
for k in ("AutoSellJunk AutoSellShowSummary AutoRepairGear AutoRepairShowSummary FasterLooting HideErrorMessages DurabilityStatus "
  .. "ShowFlightTimes FlightBarBackground FlightBarDestination FlightBarNextHop TipModEnable TipShowRank TipShowTarget "
  .. "NoConfirmLoot NoDuelRequests AutoResNoCombat AutoAcceptRes EnhanceDressup DressupItemButtons DressupAnimControl "
  .. "ShowTrainAllButton ShowWowheadLinks FasterMovieSkip ClassColFrames ClassColPlayer ClassColTarget HideMiniAddonButtons"):gmatch("%S+") do
  set("Leatrix_Plus", "LeaPlusDB", { k }, "On", true)
end
set("Leatrix_Plus", "LeaPlusDB", { "FlightBarScale" }, 2, true)
set("Leatrix_Plus", "LeaPlusDB", { "FirstRunMessageSeen" }, true, true)
local q = "QuestieConfig"
for k, v in pairs({ trackerEnabled = false, enableObjectives = false, iconTheme = "blizzard", trackerFontSizeHeader = 16, trackerFontSizeZone = 16,
  trackerFontSizeQuest = 15, trackerFontSizeObjective = 14 }) do
  set("Questie", q, { "profiles", "*", k }, v)
end
for k, n in pairs({ OBJECT = "object", EVENT = "event", LOOT = "loot", INTERACT = "interact", SLAY = "slay", TALK = "chatbubblegossipicon" }) do
  set("Questie", q, { "profiles", "*", "ICON_" .. k }, "Interface\\Addons\\Questie\\Icons\\" .. n .. ".blp")
end
set("Questie", q, { "global", "tutorialObjectiveTypeChosen" }, true, true)
for k, v in pairs({ focusedQuest = true, journey = true, followRoads = true, minimapPins = true, mapPinRoutes = true }) do
  set("ShortestPathForever", "ShortestPathForeverDB", { k }, v, true)
end
for k, v in pairs({ padView = true, padMap = false, reopenView = "player", zoneLevels = true, minimap = true }) do
  set("OpenMap", "OpenMapDB", { "worldmap", k }, v, true)
end
for k, v in pairs({ shape = "square", size = 250, addonButtonsOpen = false, roundLayoutVersion = 1 }) do
  set("OpenMapMinimap", "OpenMapMinimapDB", { k }, v, true)
end
-- a plain map: no place name, no coordinates, no column of buttons (what matters, mail and the queue, still shows)
set("OpenMapMinimap", "OpenMapMinimapDB", { "showCoordinates" }, false, nil, 2)
set("OpenMapMinimap", "OpenMapMinimapDB", { "showLocationBar" }, false, nil, 2)
for w in ("stock:clock stock:calendar stock:daynight stock:tracking stock:compartment control:addons control:calculator"):gmatch("%S+") do
  set("OpenMapMinimap", "OpenMapMinimapDB", { "hiddenWidgets", w }, true, true, 2)
end
-- the route is drawn on the map and the arrow; the tracker keeps to quests
set("ShortestPathForever", "ShortestPathForeverDB", { "journeyTracker" }, false, true, 2)
local s = "SpokenSettings"
set("Spoken", s, { "global", "Welcomed" }, true, true)
set("Spoken", s, { "profiles", "*", "Contribute", "HideFeedback" }, true, true)
for k, v in pairs({ autoplay = true, autoplaySubzones = true, autoplayExplored = true, voiceEnabled = true }) do
  set("Spoken", s, { "profiles", "*", "Modules", "Places", k }, v)
end
for k, v in pairs({ autoplay = true, readWholeBook = true }) do set("Spoken", s, { "profiles", "*", "Modules", "Readables", k }, v) end
set("BetterForeverXP", "BetterForeverXPDB", { "locked" }, true, true)
-- Embers: the fire is for company. The camera holds still, chat and names stay.
set("Embers", "EmbersDB", { "rotateSpeed" }, 0, nil, 2)
set("Embers", "EmbersDB", { "socialMode" }, true, nil, 2)
set("Baganator", "BAGANATOR_CONFIG", { "Profiles", "*", "bag_icon_size" }, 46)
-- EllesmereUI: the profile in use. Bars make room for the game's own controller bars; what matters in a fight shows in a fight.
local E, EV, A = "EllesmereUI", "EllesmereUIDB", "@profile"
set(E, EV, { "ppUIScaleAuto" }, false, true)
set(E, EV, { "ppUIScale" }, 0.64, true)
for b in ("MainBar Bar2 Bar3 Bar4 Bar5 Bar6 Bar7 Bar8 Bar9 Bar10 StanceBar PetBar"):gmatch("%S+") do
  set(E, EV, { "profiles", A, "addons", "EllesmereUIActionBars", "bars", b, "alwaysShowButtons" }, false)
  set(E, EV, { "profiles", A, "addons", "EllesmereUIActionBars", "bars", b, "gamepadHideBar" }, true)
end
for u in ("player pet"):gmatch("%S+") do
  local function uf(k, v) set(E, EV, { "profiles", A, "addons", "EllesmereUIUnitFrames", u, k }, v) end
  uf("barVisibility", "mouseover")
  uf("visibilityModes", { in_combat = true, mouseover = true })
  uf("visibilityMatch", "any")
  uf("showWhenHealthMissing", true)
end
set(E, EV, { "profiles", A, "addons", "EllesmereUIUnitFrames", "player", "castbarGamepadHide" }, true)
for k in ("primary secondary health"):gmatch("%S+") do
  set(E, EV, { "profiles", A, "addons", "EllesmereUIResourceBars", k, "visibility" }, "in_combat")
end
set(E, EV, { "profiles", A, "addons", "EllesmereUIResourceBars", "castBar", "gamepadHide" }, true)
-- buffs and debuffs centred under the top edge, as they hang from it; the icons grow from the middle
for _, key in ipairs({ "PAB_Buffs", "PAB_Debuffs" }) do
  for _, at in ipairs({ { "unlockAnchors", key }, { "profiles", A, "unlockLayout", "anchors", key } }) do
    local function anchor(k, v) local p = { unpack(at) } p[#p + 1] = k set(E, EV, p, v, nil, 4, function()
      local t = _G.EllesmereUIDB and _G.EllesmereUIDB.unlockAnchors
      return type(t) == "table" and type(t[key]) == "table" and t[key].target == "SCREEN_TOP"
    end) end
    anchor("offsetX", 0)
    anchor("edge", nil) -- an edge link puts it to one side
  end
end
for _, k in ipairs({ "defaultBuffs", "defaultDebuffs" }) do
  set(E, EV, { "profiles", A, "addons", "EllesmereUIUnitFrames", "playerAuraBars", k, "growDirection" }, "CENTER_HORIZONTAL", nil, 4)
end
-- one XP bar: with Better Forever XP there, EllesmereUI's own stays off
set(E, EV, { "profiles", A, "addons", "EllesmereUIActionBars", "bars", "XPBar", "barVisibility" }, "never", nil, 3,
  function() return C_AddOns.IsAddOnLoaded("BetterForeverXP") end)
for i = 1, 3 do set(E, EV, { "profiles", A, "addons", "EllesmereUICooldownManager", "cdmBars", "bars", i, "barVisibility" }, "in_combat") end
set(E, EV, { "profiles", A, "addons", "EllesmereUIDamageMeters", "dm", "visibility" }, "in_combat")
for k, v in pairs({ bgAlpha = 0.15, hideBorders = true, sidebarVisibility = "mouseover", sidebarRight = true, idleFadeDelay = 30,
  idleFadeStrength = 35, tabInnerPaddingX = 2 }) do
  set(E, EV, { "profiles", A, "addons", "EllesmereUIChat", "chat", k }, v)
end
-- nameplates: names that can be read from a sofa, quest progress on who it is about, the target unmistakable
for k, v in pairs({ showFriendlyNPCs = true, friendlyNPCNameSize = 17, friendlyNPCTitleSize = 13,
  friendlyNPCNameColor = { r = 0.62, g = 0.95, b = 0.55 }, friendlyNPCTitleColor = { r = 0.86, g = 0.86, b = 0.86, a = 0.9 },
  friendlyNameSize = 17, friendlyBelowNameSize = 13, friendlyNameOnlyYOffset = -20,
  healthBarWidth = 40, healthBarHeight = 24, textSlotTop = "enemyName", textSlotTopSize = 18, textSlotLeft = "level", textSlotLeftSize = 14,
  textSlotRight = "healthPercent", textSlotRightSize = 14, castBarHeight = 22, castNameSize = 14, castTimerSize = 14,
  showTargetArrows = true, targetArrowScale = 1.2, targetScale = 115, replaceQuestIconWithObjective = true, classificationHideRare = false }) do
  set(E, EV, { "profiles", A, "addons", "EllesmereUINameplates", k }, v, true, 2)
end
ns.STARTER_VALUES = W

-- Addons set up through their own command, once they are loaded: what was there before is kept for undo.
-- Lucid's "balanced" preset: the game's own bars and frames dimmed, all there for a fight, a target, the mouse or a cast.
local function lucidProfile()
  local db = _G.LucidDB
  if type(db) ~= "table" or type(db.profiles) ~= "table" then return end
  local name = type(db.charProfile) == "table" and db.charProfile[(GetRealmName() or "") .. "-" .. (UnitName("player") or "")] or "Default"
  return db.profiles[name]
end
ns.STARTER_CALLS = {
  Lucid = { rev = 1,
    run = function()
      local p, cmd = lucidProfile(), SlashCmdList and SlashCmdList.LUCID
      if not (p and cmd) then return end
      local before = ns.copyOf(type(p.elements) == "table" and p.elements or {})
      cmd("preset balanced")
      return before
    end,
    undo = function(before)
      local p = lucidProfile()
      if p and type(before) == "table" then p.elements = ns.copyOf(before) end
    end },
}

-------------------------------------------------------------------------------
-- Writing and taking back
-------------------------------------------------------------------------------
local NONE = "\1none"
local function same(a, b)
  if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 1e-5 end
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, v in pairs(a) do if not same(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end
-- calls fn(parent table, last key, the keys on the way) for every place a path stands for
local function each(root, path, i, keys, new, fn)
  local k = path[i]
  if k == "@profile" then k = _G.EllesmereUIDB and _G.EllesmereUIDB.activeProfile end
  if k == nil then return end
  if k == "*" then
    for key, v in pairs(root) do
      if type(v) == "table" then
        keys[i] = key
        each(v, path, i + 1, keys, new, fn)
      end
    end
    return
  end
  keys[i] = k
  if i == #path then fn(root, k, keys) return end
  if root[k] == nil and new then root[k] = {} end
  if type(root[k]) == "table" then each(root[k], path, i + 1, keys, new, fn) end
end

-- at the moment the game saves: the settings of the addons that are loaded
function ns.starterWrite()
  local st = WindwardUIDB.starter
  if type(st) ~= "table" or st.state ~= "on" or type(st.left) ~= "table" then return end
  st.was = type(st.was) == "table" and st.was or {}
  st.done = type(st.done) == "table" and st.done or {}
  local ready = {}
  -- a size of the player's own in EllesmereUI stands
  local sized = type(_G.EllesmereUIDB) == "table" and _G.EllesmereUIDB.ppUIScaleAuto == false
  for _, w in ipairs(W) do
    local addon, var, path, value, new, rev, when = unpack(w, 1, 7)
    if st.left[addon] and ready[addon] == nil then
      ready[addon] = C_AddOns.IsAddOnLoaded(addon) and type(_G[var]) == "table" or false
    end
    if ready[addon] and rev > had(st, addon) and not (sized and path[1]:find("^ppUIScale")) and (not when or when()) then
      each(_G[var], path, 1, {}, new, function(t, k, keys)
        local id = var
        for n = 1, #path do id = id .. "\2" .. tostring(keys[n]) end
        if same(t[k], value) then return end -- set that way already: not ours to take back
        if st.was[id] == nil then
          local old = NONE
          if t[k] ~= nil then old = ns.copyOf(t[k]) end
          local way = {}
          for n = 1, #path do way[n] = keys[n] end
          st.was[id] = { var = var, way = way, old = old, now = ns.copyOf(value) }
        end
        t[k] = ns.copyOf(value)
      end)
    end
  end
  for addon in pairs(st.left) do
    if ready[addon] or ready[addon] == nil and C_AddOns.IsAddOnLoaded(addon) then st.left[addon], st.done[addon] = nil, REV[addon] or true end
  end
end

-- undo, at the same moment: only what still is as it was set here
function ns.starterUnwrite()
  local st = WindwardUIDB.starter
  if type(st) ~= "table" or st.state ~= "undo" then return end
  for id, w in pairs(type(st.was) == "table" and st.was or {}) do
    local t = type(w) == "table" and type(w.way) == "table" and _G[w.var]
    if type(t) == "table" then
      local n = #w.way
      for i = 1, n - 1 do t = type(t) == "table" and t[w.way[i]] or nil end
      if type(t) == "table" and same(t[w.way[n]], w.now) then
        if w.old == NONE then t[w.way[n]] = nil else t[w.way[n]] = ns.copyOf(w.old) end
      end
      st.was[id] = nil
    end
  end
  for addon, before in pairs(type(st.before) == "table" and st.before or {}) do
    local c = ns.STARTER_CALLS[addon]
    if c and C_AddOns.IsAddOnLoaded(addon) then
      pcall(c.undo, before)
      st.before[addon] = nil
    end
  end
  if next(st.was or {}) == nil and next(st.before or {}) == nil then WindwardUIDB.starter = { state = "off" } end
end

local function installed(id) return C_AddOns.DoesAddOnExist(id) end
function ns.starterMissing()
  local t = {}
  for _, a in ipairs(ns.STARTER_ADDONS) do if not installed(a[1]) then t[#t + 1] = a end end
  return t
end
function ns.starterOn()
  local st = WindwardUIDB.starter
  return type(st) == "table" and st.state == "on"
end
-- addons that were off and get their settings with the next reload
function ns.starterWaiting()
  if not ns.starterOn() then return false end
  for addon in pairs(WindwardUIDB.starter.left or {}) do if C_AddOns.IsAddOnLoaded(addon) then return true end end
  return false
end

local function cvars(st, since)
  for _, c in ipairs(CVARS) do
    local now = C_CVar.GetCVar(c[1])
    if (c[3] or 1) > since and now ~= nil and now ~= c[2] then
      if st.cvars[c[1]] == nil then st.cvars[c[1]] = now end
      pcall(SetCVar, c[1], c[2])
    end
  end
  st.cvarRev = CVAR_REV
end

-- a key for what is near, on the keyboard: the first one that is free, or F where it is still the game's "assist target"
local function interact(st)
  if st.use ~= nil or InCombatLockdown() or not (GetBindingKey and SetBinding and SaveBindings and GetCurrentBindingSet) then return end
  st.use, st.key = false, nil
  if not GetBindingKey("INTERACTTARGET") then
    local pick
    for _, k in ipairs({ "F", "G", "H", "T", "V" }) do
      if (GetBindingAction(k) or "") == "" then pick = k break end
    end
    if not pick and GetBindingAction("F") == "ASSISTTARGET" then pick = "F" end
    local old = pick and GetBindingAction(pick) or ""
    if pick and SetBinding(pick, "INTERACTTARGET") then
      SaveBindings(GetCurrentBindingSet())
      st.use = { pick, old }
      print("|cff7cf29aWindwardUI|r " .. pick .. " now talks, loots and opens what is near.")
    end
  end
  local c, now = "SoftTargetInteract", C_CVar.GetCVar("SoftTargetInteract")
  if GetBindingKey("INTERACTTARGET") then
    if now and now ~= "3" then
      if st.cvars[c] == nil then st.cvars[c] = now end
      pcall(SetCVar, c, "3")
    end
  elseif now == "3" and st.cvars[c] then
    pcall(SetCVar, c, st.cvars[c])
  end
end

-- what came later: an addon installed since, an extra of a newer version
function ns.starterKeep()
  local st = WindwardUIDB.starter
  if not ns.starterOn() then return end
  for _, k in ipairs({ "left", "done", "opt", "cvars" }) do st[k] = type(st[k]) == "table" and st[k] or {} end
  local rev = tonumber(st.cvarRev) or 1
  if rev < CVAR_REV and not InCombatLockdown() then cvars(st, rev) end
  interact(st)
  for _, k in ipairs(EXTRAS) do
    if st.opt[k] == nil then
      st.opt[k] = ns.on(k)
      ns.set(k, true)
      ns.starterNew = ns.starterNew or {}
      table.insert(ns.starterNew, k)
    end
  end
  -- another character of the account: its chat as on the first
  if st.chat and type(WindwardUICharDB) == "table" and not WindwardUICharDB.tabs and st.who and st.who ~= UnitGUID("player") then
    WindwardUICharDB.tabs = true
    C_Timer.After(6, function()
      if InCombatLockdown() or not ns.starterStockChat() then return end
      WindwardUICharDB.tabsMade = pcall(ns.starterChatTabs) or nil
    end)
  end
  for _, a in ipairs(ns.STARTER_ADDONS) do
    if had(st, a[1]) < (REV[a[1]] or 1) and C_AddOns.IsAddOnLoaded(a[1]) then st.left[a[1]] = true end
  end
  st.called = type(st.called) == "table" and st.called or {}
  for addon, c in pairs(ns.STARTER_CALLS) do
    if (tonumber(st.called[addon]) or 0) < c.rev and C_AddOns.IsAddOnLoaded(addon) and not InCombatLockdown() then
      local ok, before = pcall(c.run)
      if ok and before ~= nil then
        st.called[addon] = c.rev
        st.before = type(st.before) == "table" and st.before or {}
        if st.before[addon] == nil then st.before[addon] = before end
      elseif not ok then ns.plog("starter " .. addon .. " " .. tostring(before)) end
    end
  end
end

-- chat in four tabs: what is near, the log, everything, the public channels. Only on windows as the game makes them.
local NEAR = { "SAY", "EMOTE", "YELL", "MONSTER_SAY", "MONSTER_YELL", "MONSTER_EMOTE", "MONSTER_WHISPER", "MONSTER_BOSS_EMOTE",
  "MONSTER_BOSS_WHISPER", "WHISPER", "BN_WHISPER", "BN_WHISPER_INFORM", "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING",
  "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER", "GUILD", "OFFICER" }
local ALL = { "SYSTEM", "SAY", "EMOTE", "YELL", "WHISPER", "BN_WHISPER", "BN_WHISPER_INFORM", "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER",
  "RAID_WARNING", "GUILD", "OFFICER", "MONSTER_SAY", "MONSTER_YELL", "MONSTER_EMOTE", "MONSTER_WHISPER", "MONSTER_BOSS_EMOTE",
  "MONSTER_BOSS_WHISPER", "ERRORS", "AFK", "DND", "IGNORED", "COMBAT_FACTION_CHANGE", "SKILL", "LOOT", "MONEY", "CHANNEL", "ACHIEVEMENT",
  "GUILD_ACHIEVEMENT", "CURRENCY", "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER" }
local function stockChat()
  if not (NUM_CHAT_WINDOWS and GetChatWindowInfo and FCF_OpenNewWindow and FCF_ResetChatWindows and ChatFrame_RemoveAllMessageGroups
    and ChatFrame_AddMessageGroup and ChatFrame1 and GetChannelList) then return false end
  if GetChatWindowInfo(1) ~= (GENERAL or "General") then return false end
  for i = 3, NUM_CHAT_WINDOWS do
    local name, _, _, _, _, _, isShown, _, docked = GetChatWindowInfo(i)
    if name and name ~= "" and (isShown or docked) and name ~= (VOICE or "Voice") then return false end
  end
  return true
end
local function chatTabs()
  local list, names = { GetChannelList() }, {}
  for i = 2, #list, 3 do if type(list[i]) == "string" then names[#names + 1] = list[i] end end
  local function fill(cf, groups, channels)
    ChatFrame_RemoveAllMessageGroups(cf)
    for _, g in ipairs(groups) do ChatFrame_AddMessageGroup(cf, g) end
    for _, n in ipairs(names) do
      if channels and cf.AddChannel then pcall(cf.AddChannel, cf, n)
      elseif not channels and ChatFrame_RemoveChannel then pcall(ChatFrame_RemoveChannel, cf, n) end
    end
  end
  FCF_SetWindowName(ChatFrame1, "Local")
  fill(ChatFrame1, NEAR)
  if ChatFrame2 then FCF_SetWindowName(ChatFrame2, "Log") end
  local all, world = FCF_OpenNewWindow("All"), FCF_OpenNewWindow("World")
  if all then fill(all, ALL, true) end
  if world then fill(world, { "CHANNEL" }, true) end
  if FCF_SelectDockFrame then FCF_SelectDockFrame(ChatFrame1) end
end

ns.starterStockChat, ns.starterChatTabs = stockChat, chatTabs

-- the one press. Ends with a reload the player makes.
function ns.starterApply()
  if InCombatLockdown() then return false end
  local db = WindwardUIDB
  local st = ns.starterOn() and db.starter or {}
  for _, k in ipairs({ "was", "addons", "cvars", "opt" }) do st[k] = type(st[k]) == "table" and st[k] or {} end
  st.state, st.left, st.done = "on", {}, {}
  db.starter = st
  local me = UnitGUID("player")
  st.who = st.who or me -- addons are on or off per character
  local function state(id, on)
    if not installed(id) then return end
    local was = C_AddOns.GetAddOnEnableState(id, me) > 0
    if was == on then return end
    if st.addons[id] == nil then st.addons[id] = was end
    if on then C_AddOns.EnableAddOn(id, me) else C_AddOns.DisableAddOn(id, me) end
  end
  for _, a in ipairs(ns.STARTER_ADDONS) do
    if not a[6] then state(a[1], true) end -- the one for the controller follows the interface: Windows.lua
    for _, id in ipairs(a[5] or {}) do state(id, true) end
    if installed(a[1]) then st.left[a[1]] = true end
  end
  for _, p in ipairs(INSTEAD) do if installed(p[1]) then state(p[2], false) end end
  C_AddOns.SaveAddOns()
  for _, k in ipairs(EXTRAS) do
    if st.opt[k] == nil then st.opt[k] = ns.on(k) end
    ns.set(k, true)
  end
  ns.padAddons(ns.livePad())
  cvars(st, 0)
  interact(st)
  if not st.chat and stockChat() then
    st.chat = true
    local ok, err = pcall(chatTabs)
    if not ok then ns.plog("starter chat " .. tostring(err)) end
  end
  return true
end

function ns.starterUndo()
  if InCombatLockdown() or not ns.starterOn() then return false end
  local st = WindwardUIDB.starter
  local me = st.who or UnitGUID("player")
  local here = me == UnitGUID("player")
  if st.opt and st.opt.padbags == false then ns.setPadBags(false) end
  for id, was in pairs(st.addons or {}) do
    if installed(id) then if was then C_AddOns.EnableAddOn(id, me) else C_AddOns.DisableAddOn(id, me) end end
  end
  C_AddOns.SaveAddOns()
  for k, v in pairs(st.opt or {}) do ns.set(k, v) end
  for k, v in pairs(st.cvars or {}) do pcall(SetCVar, k, v) end
  if type(st.use) == "table" and GetBindingAction(st.use[1]) == "INTERACTTARGET" then
    if st.use[2] == "" then SetBinding(st.use[1]) else SetBinding(st.use[1], st.use[2]) end
    SaveBindings(GetCurrentBindingSet())
  end
  if st.chat and here or WindwardUICharDB and WindwardUICharDB.tabsMade then pcall(FCF_ResetChatWindows) end
  if WindwardUICharDB then WindwardUICharDB.tabs, WindwardUICharDB.tabsMade = nil, nil end
  st.state, st.addons, st.opt, st.cvars, st.chat, st.left, st.done, st.cvarRev, st.who, st.use, st.called = "undo", nil, nil, nil, nil, nil, nil, nil, nil, nil, nil
  ns.unsize()
  return true
end

if not CreateFrame then return end
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_LOGOUT") -- a reload too
ev:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_LOGIN" then ns.guard("starter", ns.starterKeep)() return end
  ns.guard("starter", ns.starterWrite)()
  ns.guard("starter", ns.starterUnwrite)()
end)
ns.answer("starterOn", ns.starterOn)
