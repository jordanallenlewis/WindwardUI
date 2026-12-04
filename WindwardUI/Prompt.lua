-- What the interact button (X on a controller, or its key) does right now, over whoever or whatever it does it to. And,
-- with a controller, while LB and RB are held, what the other buttons do then. The game's own order decides (its interact button), it is only shown here.
local _, ns = ...
local livePad = ns.livePad

-- what the interact button would do. u: what there is to know; returns the word, the unit, and whether it is near enough
function ns.promptFor(u)
  if u.busy then return end
  if u.soft and (u.softNear or not u.target) then
    if u.softLoot then return "Loot", "softinteract", u.softNear or false end
    if u.softEnemy then return "Attack", "softinteract", true end
    return u.softObject and "Use" or "Talk", "softinteract", u.softNear or false
  end
  if u.target then
    if u.targetLoot then return "Loot", "target", true end
    if u.targetTalk then return "Talk", "target", true end
    if u.targetEnemy then return "Attack", "target", true end
    return
  end
  if u.near then return "Attack", "softenemy", true end
end

if not CreateFrame then return end

local T = ns.theme
local C = T.C
-- the button as it is on the controller in use: Xbox, PlayStation or Switch
local function icon(t, key)
  local ok, atlas = pcall(function() return InputIconTextureSetUtility.GetNormalActiveInputIconButtonTexture(key) end)
  if ok and type(atlas) == "string" and C_Texture.GetAtlasInfo(atlas) then t:SetAtlas(atlas) return true end
  return nil, _G["KEY_ABBR_" .. key] -- the game's own letters
end

local pill = CreateFrame("Frame", "WindwardUIPrompt", UIParent)
pill:SetFrameStrata("MEDIUM")
local PILL = 42
-- The game's button pictures leave room around the button: it fills about half its square (measured on screen). The
-- button itself is 60% of the line it stands in, so it sits inside the pill with room above and below, like the word.
local FILL, GLYPH = 0.52, 0.6 / 0.52
pill:SetSize(110, PILL)
pill:SetClampedToScreen(true)
pill:Hide()
T.native(pill)
local btn = pill:CreateTexture(nil, "ARTWORK")
btn:SetSize(PILL * GLYPH, PILL * GLYPH)
btn:SetPoint("CENTER", pill, "LEFT", 8 + PILL * GLYPH * FILL / 2 + 6, 0)
local letter = T.gameText(pill, 24, C.title)
letter:SetPoint("LEFT", pill, "LEFT", 15, 0)
local word = T.gameText(pill, 22, C.plain)
-- it is there without drawing the eye: it comes and goes with a short fade, and stands still meanwhile

local modified = ns.modifier
local function ask(fn, ...) return fn and fn(...) or false end
local function look()
  local m = GamepadMode and GamepadMode.FrameControlsManager
  local u = { busy = InCombatLockdown() or m and m.shownFrames and #m.shownFrames > 0 or ask(UnitOnTaxi, "player") or ask(UnitIsDeadOrGhost, "player")
    or modified() or not UIParent:IsVisible() }
  if u.busy then return u end
  local s = "softinteract"
  u.softObject = ask(UnitIsGameObject, s)
  if UnitExists(s) or u.softObject then
    u.soft = true
    u.softNear = ask(UnitIsInInteractRange, s)
    u.softLoot = ask(UnitHasLootInteraction, s)
    u.softEnemy = not u.softObject and UnitCanAttack("player", s) and not UnitIsDead(s)
  end
  if UnitExists("target") then
    u.target = true
    u.targetLoot = ask(UnitHasLootInteraction, "target")
    u.targetTalk = ask(UnitIsInteractable, "target")
    u.targetEnemy = UnitCanAttack("player", "target") and not UnitIsDead("target") and not ask(IsCurrentSpell, 6603)
  end
  u.near = UnitExists("softenemy") and UnitCanAttack("player", "softenemy") and not UnitIsDead("softenemy")
  return u
end

-- a nameplate for whoever the button is for, to be over it; the game's own small picture makes room
local PLATES = { SoftTargetNameplateInteract = { "1", "0" }, SoftTargetNameplateSize = { "0", "20" } }
local set
local function plates(on)
  if on == (set or false) or InCombatLockdown() or not (C_CVar and C_CVar.SetTempCVar) then return end
  set = on
  for k, v in pairs(PLATES) do pcall(C_CVar.SetTempCVar, k, on and v[1] or v[2]) end
end
local plateOf = function(unit) return ns.plateOf(unit) end
-- over the name; under or beside it where that is taken
local SIDES = { { "BOTTOM", "TOP", 0, 1 }, { "TOP", "BOTTOM", 0, -1 }, { "LEFT", "RIGHT", 1, 0 }, { "RIGHT", "LEFT", -1, 0 } }
-- which side, and how far out from the plate itself: past all of it that is drawn (its name, its bar), and off every
-- other nameplate on the screen
local function sideOf(p, s)
  local ok, best, out = pcall(function()
    local secret = issecretvalue or function() return false end
    local l, b, w, h = p:GetRect()
    if secret(l) or secret(b) or secret(w) or secret(h) or not l then return end
    local k = p:GetEffectiveScale() / UIParent:GetEffectiveScale()
    l, b, w, h = l * k, b * k, w * k, h * k
    local all = ns.plateRect(p) or { l, b, l + w, b + h }
    local others = {}
    for _, o in ipairs(C_NamePlate.GetNamePlates() or {}) do
      local r = o ~= p and ns.plateRect(o)
      if r then others[#others + 1] = r end
    end
    local pw, ph, gap = pill:GetWidth() * s, pill:GetHeight() * s, 10 * ns.unit()
    local reach = { all[4] - (b + h), b - all[2], all[3] - (l + w), l - all[1] } -- past the plate: up, down, right, left
    for i, a in ipairs(SIDES) do
      local d = math.max(0, reach[i]) + gap
      local x = a[3] == 0 and l + w / 2 - pw / 2 or a[3] > 0 and l + w + d or l - d - pw
      local y = a[4] == 0 and b + h / 2 - ph / 2 or a[4] > 0 and b + h + d or b - d - ph
      local r = { x, y, x + pw, y + ph }
      local free = x >= 0 and y >= 0 and x + pw <= UIParent:GetWidth() and y + ph <= UIParent:GetHeight() and not ns.covers(r)
      for _, o in ipairs(others) do if free and ns.overlap(r, o) then free = false end end
      if free then return i, d / s end
    end
  end)
  if ok and best then return best, out end
  return 1, 10
end
local shownFor, shownSide
-- the key that does it, as short as the game writes it
local function key()
  local k = GetBindingKey and GetBindingKey("INTERACTTARGET")
  return k and not k:find("^PAD") and (GetBindingText and GetBindingText(k, "KEY_", true) or k) or nil
end
function ns.promptOn() return ns.on("prompt") and (livePad() or key() ~= nil) or false end
local function draw()
  local pad, k = livePad(), nil
  local on = ns.on("prompt")
  if on and not pad then
    k = key()
    on = k ~= nil
  end
  plates(on)
  local what, unit, near
  if on then what, unit, near = ns.promptFor(look()) end
  if what == "Attack" and not pad then what = nil end
  if not (what and near) then -- too far: the press would do something else
    T.fadeShown(pill, false)
    return
  end
  local ok, alt
  if pad then ok, alt = icon(btn, "PAD3") end
  local said = ok and "" or alt or k or "X"
  local p = plateOf(unit)
  -- larger where a screen is small for the distance (22, 18: the text in it)
  local u = math.max(ns.unit(), math.min(ns.unit() * ns.UPTO, ns.readSize() / 22))
  local side, away
  if p then side, away = sideOf(p, u) end
  local key = table.concat({ tostring(ok), said, what, ("%.3f"):format(u), tostring(p or pill), tostring(side), ("%.0f"):format(away or 0) }, " ")
  if key == pill.key and pill.fadeTo == 1 then return end
  local function fill()
    pill.key = key
    btn:SetShown(ok or false)
    letter:SetText(said)
    word:SetText(what)
    local x = ok and math.ceil(14 + PILL * GLYPH * FILL + 9) or 15 + math.ceil(letter:GetStringWidth()) + 10
    if word.at ~= x then
      word.at = x
      word:SetPoint("LEFT", pill, "LEFT", x, 0)
    end
    pill:SetWidth(x + word:GetStringWidth() + 16)
    if math.abs(pill:GetScale() - u) > 0.001 then pill:SetScale(u) end
    shownFor, shownSide = p or pill, side
    pill:ClearAllPoints()
    if p then
      local a = SIDES[side]
      pill:SetPoint(a[1], p, a[2], a[3] * away, a[4] * away)
    else
      pill:SetPoint("CENTER", UIParent, "CENTER", 0, UIParent:GetHeight() * 0.12 / u)
    end
  end
  -- something else to say, or over someone else: with a quick fade, not a jump
  if pill.fadeTo == 1 and pill:IsVisible() then ns.glide(pill, fill, "prompt") else fill() end
  T.fadeShown(pill, true)
end
C_Timer.NewTicker(0.1, ns.guard("prompt", draw))

-------------------------------------------------------------------------------
-- LB and RB held
-------------------------------------------------------------------------------
local KEYS = { { "PADDUP", "PROMPT_VIEW_QUEST_TRACKER", "Quests" }, { "PADDDOWN", "PROMPT_VIEW_CHAT", "Chat" },
  { "PADDLEFT", "PROMPT_PREVIOUS_ACTION_PAGE", "Previous bar" }, { "PADDRIGHT", "PROMPT_NEXT_ACTION_PAGE", "Next bar" },
  { "PAD4", "PROMPT_VIEW_BUFFS", "Buffs" }, { "PAD1", "BINDING_NAME_TARGETFOCUS", "Target focus" },
  { "PAD3", "BINDING_NAME_TOGGLESHEATH", "Weapon" }, { "PAD2", "PROMPT_OPEN_BAGS", "Bags" } }
local keys
local function build()
  keys = CreateFrame("Frame", "WindwardUIShortcuts", UIParent)
  keys:SetFrameStrata("MEDIUM")
  T.native(keys)
  local W = 0
  for i, k in ipairs(KEYS) do
    local t = keys:CreateTexture(nil, "ARTWORK")
    t:SetSize(40 * GLYPH, 40 * GLYPH) -- as in the pill: three quarters of its line
    k.t, k.x, k.y = t, i > 4 and 1 or 0, -10 - ((i - 1) % 4) * 40
    local fs = T.gameText(keys, 18, C.plain)
    fs:SetPoint("LEFT", t, "CENTER", 26, 0)
    fs:SetText(_G[k[2]] or k[3])
    local ok, alt = icon(t, k[1])
    if not ok then
      local l = T.gameText(keys, 20, C.title)
      l:SetPoint("CENTER", t)
      l:SetText(alt or "")
    end
    W = math.max(W, fs:GetStringWidth())
  end
  local cw = 36 + 8 + W + 22
  -- each picture centred where the larger one was: on its line, with the text beside it
  for _, k in ipairs(KEYS) do k.t:SetPoint("CENTER", keys, "TOPLEFT", 32 + k.x * cw, k.y - 18) end
  keys:SetSize(14 + cw * 2, 4 * 40 + 16)
  keys:Hide()
end
-- over the ability ring, or the free place nearest to that
local function putKeys()
  local u, W, H = ns.unit(), UIParent:GetWidth(), UIParent:GetHeight()
  u = math.min(math.max(u, math.min(u * ns.UPTO, ns.readSize() / 18)), W * 0.6 / keys:GetWidth())
  local w, h = keys:GetWidth() * u, keys:GetHeight() * u
  local x, y = W / 2 - w / 2, (ns.ringAt and ns.ringAt[4] or H * 0.14) + H * 0.02
  local fx, fy = ns.spot(x, y, w, h)
  if fx then x, y = fx, fy end
  keys:SetScale(u)
  keys:ClearAllPoints()
  keys:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / u, y / u)
end
C_Timer.NewTicker(0.05, ns.guard("prompt", function()
  local on = livePad() and ns.on("prompt") and not InCombatLockdown() and modified() and true or false
  if not keys then
    if not on then return end
    build()
  end
  if (keys.fadeTo or 0) ~= (on and 1 or 0) then
    if on and not keys:IsShown() then putKeys() end
    T.fadeShown(keys, on)
  end
end))
ns.answer("promptOn", ns.promptOn)
