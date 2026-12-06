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
-- The game does not let addons measure a nameplate, or anything in it or hung from it, so nothing about where its parts
-- are is worked out here: the prompt hangs from the nameplate's own name, as the nameplate addon draws it, and the game
-- puts it over that name, at whatever size and place the name is. The name is the text that says who the unit is.
local function nameOf(p, unit)
  local secret = issecretvalue or function() return false end
  local want = UnitName(unit)
  if type(want) ~= "string" or secret(want) or want == "" then return end
  local found
  local function says(r)
    local ok, yes = pcall(function()
      if r:GetObjectType() ~= "FontString" then return false end
      local v = r:IsVisible()
      if not secret(v) and not v then return false end -- what the game keeps a secret is looked at
      local t, a = r:GetText(), r:GetAlpha()
      return type(t) == "string" and not secret(t) and t == want and (secret(a) or a > 0.05)
    end)
    return ok and yes
  end
  local function look(f, depth)
    local ok, regions = pcall(function() return { f:GetRegions() } end)
    for _, r in ipairs(ok and regions or {}) do if says(r) then found = r end end -- the last: an addon's, over the game's
    if depth >= 8 then return end
    local okc, kids = pcall(function() return { f:GetChildren() } end)
    for _, c in ipairs(okc and kids or {}) do
      local ok2, v = pcall(c.IsVisible, c)
      if ok2 and (secret(v) or v) then look(c, depth + 1) end
    end
  end
  look(p, 1)
  return found
end
-- How large the name's letters are on screen: their size, times every scale they are drawn at, as the game says. The
-- game scales each nameplate on its own (by distance, by its settings), so the button's word is drawn exactly as large.
local function drawn(fs)
  local secret = issecretvalue or function() return false end
  local function num(v) return type(v) == "number" and not secret(v) and v > 0 and v end
  local ok, _, size = pcall(fs.GetFont, fs)
  size = ok and num(size)
  if not size then return end
  local oks, s = pcall(fs.GetEffectiveScale, fs)
  s = oks and num(s)
  if not s then -- each scale up to the top, one by one
    s = 1
    local f, n = fs, 0
    while f and n < 32 do
      local okk, k = pcall(f.GetScale, f)
      s = s * (okk and num(k) or 1)
      local okp, p = pcall(f.GetParent, f)
      f, n = okp and p or nil, n + 1
    end
  end
  return size * s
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
  local name = p and nameOf(p, unit)
  -- no nameplate to stand over (too close, or the game shows none): say nothing rather than float over the fight
  if not p then
    T.fadeShown(pill, false)
    return
  end
  -- as large as the name it stands over; with no name to go by, larger where a screen is small for the distance
  local size, _, height = name and drawn(name), word:GetFont()
  local u = size and height and size / (height * UIParent:GetEffectiveScale())
    or math.max(ns.unit(), math.min(ns.unit() * ns.UPTO, ns.readSize() / height))
  local key = table.concat({ tostring(ok), said, what, tostring(p or pill), tostring(name) }, " ")
  if key == pill.key and pill.fadeTo == 1 then
    -- the same, nearer or further: it grows and shrinks with the name, without a fade
    if math.abs(pill:GetScale() - u) > 0.001 then pill:SetScale(u) end
    return
  end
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
    shownFor, shownSide = p or pill, name
    pill:ClearAllPoints()
    if name then
      pill:SetPoint("BOTTOM", name, "TOP", 0, 4)
    elseif p then
      pill:SetPoint("BOTTOM", p, "TOP", 0, 4)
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
