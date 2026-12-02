-- Every part of the interface WindwardUI knows, once: how to find it and what it is. The other files ask here.
local _, ns = ...
local cat = {}
ns.catalog = cat

-- placed by the solver: the frames that can be it, in order of preference
ns.NAMES = {
  ring = { "GamepadMainActionBarFrame" }, chat = { "ChatFrame1" },
  dm1 = { "EllesmereUIDMFrame1" }, dm2 = { "EllesmereUIDMFrame2" },
  tip = { "EllesmereUI_TooltipFixedAnchor" },
  buffs = { "EllesmereUIPlayerAuraBars_Buffs", "BuffFrame" }, debuffs = { "EllesmereUIPlayerAuraBars_Debuffs", "DebuffFrame" },
  mm = { "OpenMapMinimapFrame" }, queue = { "EllesmereEAB_QueueStatus" }, durability = { "DurabilityFrame" },
  boss = { "EllesmereUIUnitFrames_Boss1" }, tot = { "EllesmereUIUnitFrames_TargetTarget" },
  focus = { "EllesmereUIUnitFrames_Focus" }, speech = { "SpokenPlayerFrame" },
  group = { "EllesmereUIRaidFrameContainer" }, party = { "ERFPartyHeader" },
  rolls = { "GamepadGroupLootRollFrame" }, alerts = { "AlertFrame" }, errors = { "UIErrorsFrame" },
  arrow = {}, compass = { "ShortestPathForeverCompass" },
}
-- move as one with the game's ability ring, and the unit frames beside it
cat.CLUSTER = { "^ERB_", "^ECME_CDMBar_", "^EllesmereUIResourceBarsFrame$" }
cat.UNITS = { "^EllesmereUIUnitFrames_Player$", "^EllesmereUIUnitFrames_Target$", "^EllesmereUIUnitFrames_Pet$" }

-- stand on the edge of the screen: kept within the margin (what hangs from them goes along)
cat.EDGE = { "ObjectiveTrackerFrame", "MicroMenuContainer" }

-- what else is on the screen all the time: steps aside for windows
cat.ALSO = { "WindwardUIFocus", "WindwardUIRested", "ObjectiveTrackerFrame", "EllesmereUIQTBackground", "ForeverTrackerCompanion", "ShortestPathForeverCompass",
  "EllesmereEAB_XPBar", "EllesmereEAB_RepBar", "BetterForeverXPBar", "EllesmereUIUnitFrames_Player", "EllesmereUIUnitFrames_Target",
  "EllesmereUIUnitFrames_Pet", "MinimapCluster", "PlayerFrame", "TargetFrame", "PetFrame", "MainActionBar", "MainMenuBar", "MultiBarBottomLeft",
  "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft", "StanceBar", "MicroMenuContainer", "BagsBar", "MainStatusTrackingBarContainer",
  "CompactRaidFrameContainer", "PartyFrame" }
-- the game's pointers at a button ("You have unspent Talent points"): they go with what they point at
cat.ALERTS = { "TalentMicroButtonAlert", "CharacterMicroButtonAlert", "SpellbookMicroButtonAlert", "CollectionsMicroButtonAlert",
  "LFDMicroButtonAlert", "EJMicroButtonAlert", "GuildMicroButtonAlert", "StoreMicroButtonAlert", "MainMenuMicroButtonAlert" }
cat.ALERTS_LIKE = { "MicroButtonAlert$" }
cat.ALSO_LIKE = { "^EllesmereEAB_", "^EABBar_", "^ERB_", "^ECME_CDMBar_", "^EllesmereUIResourceBarsFrame$", "^EllesmereUIDMFrame%d" }
-- come for a moment, or are asked for: these may stay under a window
cat.STAY = { tip = true, rolls = true, alerts = true, errors = true, chat = true }

-- windows that are in none of the game's lists
cat.WINDOWS = { "DUIQuestFrame", "DUIBookFrame", "GameMenuFrame", "ContainerFrameCombinedBags", "LootFrame", "SettingsPanel", "StackSplitFrame",
  "Baganator_SearchHelpFrame", "SpokenTranscriptFrame", "EllesmereUIOptionsFrame", "EllesmereUIBagsFrame", "OpenMapMenu", "SpokenCompendiumWindow",
  "SpokenPlacesPanel", "WindwardUIShortcuts", "WindwardUIWelcome" }
for i = 1, 13 do cat.WINDOWS[#cat.WINDOWS + 1] = "ContainerFrame" .. i end
for i = 1, 4 do cat.WINDOWS[#cat.WINDOWS + 1] = "StaticPopup" .. i end

-- never in the way of the layout: they come and go, or are placed with something else
cat.IGNORE = { "ManagedFrameContainer$", "^SuperTracked", "^Gamepad", "^SmartNavigation", "^SpellActivation", "Tooltip", "^EUI_QuestItem",
  "^UIErrors", "^ObjectiveTracker", "^ChatFrame", "^GeneralDock", "^ChatAlert", "^TextToSpeech", "^Minimap", "^Tutorial", "^Zone", "^SubZone",
  "^LossOfControl", "^RaidWarning", "^PrivateRaid", "^Boss", "^AlertFrame", "^OpenMapMinimap", "^ERB_", "^ECME_", "CooldownViewer$",
  "^WindwardUI", "^EllesmereEAB_XPBar$", "^EllesmereEAB_RepBar$", "^BetterForeverXP", "^ForeverTracker", "Focus$" }

-- What is for a fight. Out of sight in an inn or a city while nothing is going on (Rest.lua), each group by its own rules.
-- Menu and bag buttons, the minimap, the quest and group frames are not.
cat.REST = {
  buffs = { names = ns.NAMES.buffs },
  debuffs = { names = ns.NAMES.debuffs },
  units = { names = { "EllesmereUIUnitFrames_Player", "EllesmereUIUnitFrames_Pet", "PlayerFrame", "PetFrame" } },
  target = { names = { "EllesmereUIUnitFrames_Target", "EllesmereUIUnitFrames_TargetTarget", "EllesmereUIUnitFrames_Focus", "TargetFrame", "FocusFrame" } },
  buttons = { names = { "GamepadMainActionBarFrame", "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight",
      "MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7", "StanceBar", "PetActionBar", "PossessActionBar" },
    like = { "^EABBar_", "^EllesmereEAB_Bar%d", "^EllesmereEAB_MainBar", "^EllesmereEAB_Stance", "^EllesmereEAB_Pet" } },
  bars = { like = { "^ERB_", "^ECME_CDMBar_", "^EllesmereUIResourceBarsFrame$" }, names = { "EssentialCooldownViewer", "UtilityCooldownViewer",
      "BuffIconCooldownViewer", "BuffBarCooldownViewer", "PersonalResourceDisplayFrame" } },
  meters = { like = { "^EllesmereUIDMFrame%d", "^DamageMeterSessionWindow%d" }, names = { "DamageMeter" } },
}
-- EllesmereUI reads back how visible these are and keeps it: all or nothing, never in between
cat.SNAP = { "^ERB_", "^ECME_", "^EllesmereUIResourceBarsFrame$" }
-- goes out of sight where the screen is small for the distance (Comfort.lua): from this thinness on
cat.THIN = { rep = 2, dm1 = 2, dm2 = 2, compass = 2, durability = 2, queue = 3 }
cat.THIN_FRAMES = { { 2, "EllesmereEAB_RepBar" }, { 3, "MicroMenuContainer" }, { 3, "BagsBar" }, { 3, "EllesmereEAB_MicroBar" }, { 3, "EllesmereEAB_BagBar" } }
-- may go out of sight for something more important, where there is no room for both
cat.YIELD = { dm1 = true, dm2 = true, durability = true, speech = true, compass = true }

function cat.like(n, list)
  for _, p in ipairs(list or {}) do if n:find(p) then return true end end
  return false
end
