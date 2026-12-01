-- What the interact button (X on a controller, or its key) does right now, over whoever or whatever it does it to. And,
-- with a controller, while LB and RB are held, what the other buttons do then. The game's own order decides (its interact button), it is only shown here.
local ADDON, ns = ...
local livePad = ns.livePad
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"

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

local FONT = MEDIA .. "SchibstedGrotesk-SemiBold.ttf"
local function text(f, size)
  local fs = f:CreateFontString(nil, "OVERLAY")
  if not fs:SetFont(FONT, size, "") then fs:SetFont(STANDARD_TEXT_FONT, size, "") end
  fs:SetShadowColor(0, 0, 0, 0.9)
  fs:SetShadowOffset(1, -1)
  fs:SetTextColor(1, 1, 1)
  return fs
end
-- the button as it is on the controller in use: Xbox, PlayStation or Switch
local function icon(t, key)
  local ok, atlas = pcall(function() return InputIconTextureSetUtility.GetNormalActiveInputIconButtonTexture(key) end)
  if ok and type(atlas) == "string" and C_Texture.GetAtlasInfo(atlas) then t:SetAtlas(atlas) return true end
  return nil, _G["KEY_ABBR_" .. key] -- the game's own letters
end
local function back(f, file, edge)
  local t = f:CreateTexture(nil, "BACKGROUND")
  t:SetTexture(MEDIA .. file)
  t:SetTextureSliceMargins(edge, edge, edge, edge)
  t:SetAllPoints()
  t:SetVertexColor(0.03, 0.07, 0.06, 0.92)
  return t
end

local pill = CreateFrame("Frame", "WindwardUIPrompt", UIParent)
pill:SetFrameStrata("MEDIUM")
pill:SetSize(120, 52)
pill:Hide()
local edge = back(pill, "round", 24)
edge:SetVertexColor(0.49, 0.95, 0.60, 0.95) -- a rim that stands out from the world
local fill = back(pill, "round", 24)
fill:ClearAllPoints()
fill:SetPoint("TOPLEFT", 2, -2)
fill:SetPoint("BOTTOMRIGHT", -2, 2)
fill:SetDrawLayer("BACKGROUND", 1)
local btn = pill:CreateTexture(nil, "ARTWORK")
btn:SetSize(72, 72) -- the picture has room around it
btn:SetPoint("CENTER", pill, "LEFT", 27, 0)
local letter = text(pill, 30)
letter:SetPoint("CENTER", btn)
local word = text(pill, 26)
word:SetPoint("LEFT", pill, "LEFT", 52, 0)
local pulse = pill:CreateAnimationGroup()
pulse:SetLooping("BOUNCE")
local grow = pulse:CreateAnimation("Scale")
grow:SetScaleFrom(1, 1)
grow:SetScaleTo(1.06, 1.06)
grow:SetDuration(0.7)
grow:SetSmoothing("IN_OUT")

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
local function plateOf(unit)
  local ok, p = pcall(C_NamePlate.GetNamePlateForUnit, unit)
  if ok and p and not p:IsForbidden() and p:IsVisible() then return p end
end
-- over the name; under or beside it where that is taken
local SIDES = { { "BOTTOM", "TOP", 0, 1 }, { "TOP", "BOTTOM", 0, -1 }, { "LEFT", "RIGHT", 1, 0 }, { "RIGHT", "LEFT", -1, 0 } }
local function sideOf(p)
  local secret = issecretvalue or function() return false end
  local ok, best = pcall(function()
    local l, b, w, h = p:GetRect()
    if secret(l) or secret(b) or secret(w) or secret(h) or not l then return end
    local k = p:GetEffectiveScale() / UIParent:GetEffectiveScale()
    l, b, w, h = l * k, b * k, w * k, h * k
    local s = pill:GetScale()
    local pw, ph, gap = pill:GetWidth() * s, pill:GetHeight() * s, 10 * ns.unit()
    for i, a in ipairs(SIDES) do
      local x = a[3] == 0 and l + w / 2 - pw / 2 or a[3] > 0 and l + w + gap or l - gap - pw
      local y = a[4] == 0 and b + h / 2 - ph / 2 or a[4] > 0 and b + h + gap or b - gap - ph
      if x >= 0 and y >= 0 and x + pw <= UIParent:GetWidth() and y + ph <= UIParent:GetHeight() and not ns.covers({ x, y, x + pw, y + ph }) then return i end
    end
  end)
  return ok and best or 1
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
    if pill:IsShown() then
      pulse:Stop()
      pill:Hide()
    end
    return
  end
  local p = plateOf(unit)
  local u = ns.unit()
  if math.abs(pill:GetScale() - u) > 0.001 then pill:SetScale(u) end
  local side = p and sideOf(p)
  if shownFor ~= (p or pill) or shownSide ~= side or not pill:IsShown() then
    shownFor, shownSide = p or pill, side
    pill:ClearAllPoints()
    if p then
      local a = SIDES[side]
      pill:SetPoint(a[1], p, a[2], a[3] * 10, a[4] * 10)
    else
      pill:SetPoint("CENTER", UIParent, "CENTER", 0, UIParent:GetHeight() * 0.12 / u)
    end
  end
  if word:GetText() ~= what then
    word:SetText(what)
    pill:SetWidth(52 + word:GetStringWidth() + 20)
  end
  local ok, alt
  if pad then ok, alt = icon(btn, "PAD3") end
  btn:SetShown(ok or false)
  letter:SetText(ok and "" or alt or k or "X")
  if not pill:IsShown() then
    pill:Show()
    pulse:Play()
  end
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
  back(keys, "round", 16)
  local W = 0
  for i, k in ipairs(KEYS) do
    local t = keys:CreateTexture(nil, "ARTWORK")
    t:SetSize(54, 54) -- the pictures have room around them
    k.t, k.x, k.y = t, i > 4 and 1 or 0, -10 - ((i - 1) % 4) * 40
    local fs = text(keys, 18)
    fs:SetPoint("LEFT", t, "CENTER", 26, 0)
    fs:SetText(_G[k[2]] or k[3])
    local ok, alt = icon(t, k[1])
    if not ok then
      local l = text(keys, 20)
      l:SetPoint("CENTER", t)
      l:SetText(alt or "")
    end
    W = math.max(W, fs:GetStringWidth())
  end
  local cw = 36 + 8 + W + 22
  for _, k in ipairs(KEYS) do k.t:SetPoint("TOPLEFT", keys, "TOPLEFT", 5 + k.x * cw, k.y + 9) end
  keys:SetSize(14 + cw * 2, 4 * 40 + 16)
  keys:Hide()
end
-- over the ability ring, or the free place nearest to that
local function putKeys()
  local u, W, H = ns.unit(), UIParent:GetWidth(), UIParent:GetHeight()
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
  if keys:IsShown() ~= on then
    if on then putKeys() end
    keys:SetShown(on)
  end
end))
