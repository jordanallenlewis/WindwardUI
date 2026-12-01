-- An extra, off until turned on: the game's own text, group by group. Typeface, size, outline and color.
--
-- The game draws its text with a few hundred named font objects. They are listed by the game itself and sorted into
-- groups by name, so new ones find their group on their own. What an object was like is kept, and put back when a group
-- is left to the game. A typeface that is not there any more counts as not set. Text whose color is part of the message
-- (item quality, player classes, quest difficulty) keeps it, and text other addons draw themselves is theirs.
local _, ns = ...
local MEDIA = "Interface\\AddOns\\WindwardUI\\Media\\"

-- first match wins; the last takes the rest
ns.FONT_GROUPS = {
  { "chat", "Chat", { "^ChatFont", "^ChatBubble", "^Chat" } },
  { "tooltip", "Tooltips", { "Tooltip" } },
  { "zone", "Zone and event banners", { "^ZoneText", "^SubZoneText", "^WorldMapText", "^PVPInfoText", "BossEmote", "^EventToast" } },
  { "combat", "Combat text", { "^CombatText", "^SystemFont_.*CombatText", "Damage" } },
  { "plates", "Nameplates", { "NamePlate" } },
  { "errors", "Error text", { "^Error" } },
  { "quest", "Quest text", { "^Quest", "ObjectiveTracker", "^ObjectiveFont" } },
  { "mail", "Mail and books", { "^Mail", "^Invoice", "^ItemText", "^Book" } },
  { "numbers", "Numbers", { "^Number", "^TextStatusBar", "Cooldown" } },
  { "titles", "Headings", { "Huge", "Large", "Title", "Header", "Fancy", "Splash", "Destiny" } },
  { "buttons", "Buttons", { "Button", "^GameFontHighlight" } },
  { "interface", "Everything else", { "." } },
}
-- drawn by the game itself, not through font objects: read when the character enters the world
local ENGINE = { names = { "UNIT_NAME_FONT" }, plates = { "NAMEPLATE_FONT" }, combat = { "DAMAGE_TEXT_FONT" } }
table.insert(ns.FONT_GROUPS, 6, { "names", "Names in the world", {}, true })

function ns.fontGroup(name)
  for _, g in ipairs(ns.FONT_GROUPS) do
    for _, p in ipairs(g[3]) do if name:find(p) then return g[1] end end
  end
end

-- what the player set for a group, checked
local FLAGS = { [""] = true, ["OUTLINE"] = true, ["THICKOUTLINE"] = true }
function ns.fontSet(group)
  local all = WindwardUIDB and WindwardUIDB.fonts
  local f = type(all) == "table" and all[group]
  if type(f) ~= "table" then return {} end
  local c = type(f.color) == "table" and f.color
  return {
    file = type(f.file) == "string" and f.file ~= "" and f.file or nil,
    size = ns.number(f.size, 60, 180, 100),
    flags = FLAGS[f.flags] and f.flags or nil,
    color = c and { ns.number(c[1], 0, 1, 1), ns.number(c[2], 0, 1, 1), ns.number(c[3], 0, 1, 1) } or nil,
  }
end
function ns.setFont(group, key, v)
  local db = WindwardUIDB
  db.fonts = db.fonts or {}
  db.fonts[group] = db.fonts[group] or {}
  db.fonts[group][key] = v
  if next(db.fonts[group]) == nil then db.fonts[group] = nil end
end

if not CreateFrame then return end

local LOCAL = ({ ruRU = true, zhCN = true, zhTW = true, koKR = true })[GetLocale()]
-- { name, file }, in the order they are offered
function ns.fontList()
  local t, seen = { { "As in the game", nil } }, {}
  local function add(name, file)
    if file and not seen[file:lower()] then
      seen[file:lower()] = true
      t[#t + 1] = { name, file }
    end
  end
  if not LOCAL then
    add("Schibsted Grotesk", MEDIA .. "SchibstedGrotesk-Regular.ttf")
    add("Schibsted Grotesk SemiBold", MEDIA .. "SchibstedGrotesk-SemiBold.ttf")
    add("JAL Serif", MEDIA .. "JALSerif-SemiBold.ttf")
    add("Friz Quadrata", "Fonts\\FRIZQT__.TTF")
    add("Arial Narrow", "Fonts\\ARIALN.TTF")
    add("Morpheus", "Fonts\\MORPHEUS.TTF")
    add("Skurri", "Fonts\\SKURRI.TTF")
  end
  local ok, lsm = pcall(function() return LibStub and LibStub("LibSharedMedia-3.0", true) end)
  if ok and lsm and lsm.HashTable then
    local names = {}
    for n in pairs(lsm:HashTable("font")) do names[#names + 1] = n end
    table.sort(names)
    for _, n in ipairs(names) do add(n, lsm:HashTable("font")[n]) end
  end
  return t
end

local was, globals, touched = {}, {}, {}
-- what is read at length is never smaller than the eye needs from where this screen is looked at (Comfort.lua)
local READ = { chat = true, tooltip = true, quest = true, mail = true }
local reading = 0
local function sized(group, units)
  local big = group == "chat" and ns.ask("chatBig") -- people are together; EllesmereUI's chat has its own size
  if big and not C_AddOns.IsAddOnLoaded("EllesmereUIChat") then units = units * big[3] end
  return READ[group] and reading > 0 and ns.grown(units, reading) or units
end
local function remember()
  if next(was) or not GetFonts then return end
  for _, name in ipairs(GetFonts()) do
    local o = type(name) == "string" and not name:find("^WindwardUI") and _G[name]
    if type(o) == "table" and o.GetFont and o.SetFont then
      local file, size, flags = o:GetFont()
      if file and size and size > 0 then
        local r, g, b, a = o:GetTextColor()
        was[name] = { file, size, flags or "", r, g, b, a, group = ns.fontGroup(name) }
      end
    end
  end
end
local function applyGroup(group)
  local on = ns.on("fonts")
  local f = on and ns.fontSet(group) or {}
  local any = f.file or f.flags or f.color or (f.size and f.size ~= 100) or READ[group] and reading > 0 or group == "chat" and ns.ask("chatBig")
  if not any and not touched[group] then return end
  touched[group] = any and true or nil
  for name, w in pairs(was) do
    if w.group == group then
      local o = _G[name]
      local size, flags = sized(group, w[2] * (f.size or 100) / 100), f.flags or w[3]
      if not (f.file and o:SetFont(f.file, size, flags)) then o:SetFont(w[1], size, flags) end
      local c = f.color
      if c then o:SetTextColor(c[1], c[2], c[3], w[7] or 1) else o:SetTextColor(w[4], w[5], w[6], w[7] or 1) end
    end
  end
  -- chat windows carry their own size: the typeface and outline are theirs to take, the size stays the one set in chat
  if group == "chat" then
    for i = 1, NUM_CHAT_WINDOWS or 0 do
      local cf = _G["ChatFrame" .. i]
      if cf and cf.GetFont then
        local file, size, flags = cf:GetFont()
        was["cf" .. i] = was["cf" .. i] or { file, size, flags or "" }
        local w = was["cf" .. i]
        local pt = sized("chat", w[2] * (f.size or 100) / 100)
        if file and not (f.file and cf:SetFont(f.file, pt, f.flags or w[3])) then cf:SetFont(w[1], pt, f.flags or w[3]) end
      end
    end
  end
end
-- the typefaces the game reads from a global when the character enters the world
local function engine()
  for group, list in pairs(ENGINE) do
    local f = ns.on("fonts") and ns.fontSet(group).file
    for _, g in ipairs(list) do
      if f then
        globals[g] = globals[g] or _G[g]
        _G[g] = f
      elseif globals[g] then
        _G[g] = globals[g]
      end
    end
  end
end

local waiting
local function applyAll()
  if InCombatLockdown() then waiting = true return end
  waiting = nil
  reading = ns.readSize()
  remember()
  for _, g in ipairs(ns.FONT_GROUPS) do applyGroup(g[1]) end
  engine()
end
ns.applyFonts = ns.guard("fonts", applyAll)

local ev = CreateFrame("Frame")
for _, e in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }) do ev:RegisterEvent(e) end
ev:SetScript("OnEvent", function(self, e, name)
  if e == "ADDON_LOADED" then
    if name ~= "WindwardUI" then return end
    self:UnregisterEvent(e)
    if ns.on("fonts") then ns.guard("fonts", engine)() end
  elseif not ns.on("fonts") and ns.readSize() == 0 and reading == 0 then
    return
  elseif e == "PLAYER_REGEN_ENABLED" then
    if waiting then ns.applyFonts() end
  else
    ns.applyFonts()
  end
end)
ns.hear("chatSize", ns.applyFonts)
ns.hear("comfort", function() C_Timer.After(0.3, ns.applyFonts) end)
