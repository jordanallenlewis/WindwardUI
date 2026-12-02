-- The chat, completely hidden and back: a key, /windward hide, or holding B with a controller. And the weapon sheathed or
-- drawn by holding X (the attack button). The buttons are only listened to: what they do in the game, they keep doing.
local _, ns = ...
local livePad = ns.livePad

-------------------------------------------------------------------------------
-- Chat
-------------------------------------------------------------------------------
local function hiddenNow() return type(WindwardUICharDB) == "table" and WindwardUICharDB.chatHidden == true end
local KEYS, kept = { "visibility", "visibilityModes", "visibilityMatch" }, nil
-- EllesmereUI's chat hides itself, when told to. Its own settings are back before it saves them.
local function euiChat()
  local d = C_AddOns.IsAddOnLoaded("EllesmereUIChat") and _G._ECHAT_DB
  local c = type(d) == "table" and type(d.profile) == "table" and d.profile.chat
  return type(c) == "table" and _G.EllesmereUI and EllesmereUI.RequestVisibilityUpdate and c or nil
end
local function giveBack()
  if not kept then return end
  for _, k in ipairs(KEYS) do kept.cfg[k] = kept[k] end
  kept = nil
end
local function euiHide(hide)
  local c = euiChat()
  if not c then return false end
  if kept and kept.cfg ~= c then giveBack() end -- another profile
  if hide and not kept then
    kept = { cfg = c }
    for _, k in ipairs(KEYS) do kept[k] = c[k]; c[k] = nil end
    c.visibility = "never"
    EllesmereUI.RequestVisibilityUpdate()
  elseif not hide and kept then
    giveBack()
    EllesmereUI.RequestVisibilityUpdate()
  end
  return true
end
-- the game's chat: see-through
local faded = {}
local function each(fn)
  for i = 1, NUM_CHAT_WINDOWS or 10 do
    for _, n in ipairs({ "ChatFrame" .. i, "ChatFrame" .. i .. "Tab", "ChatFrame" .. i .. "EditBox" }) do if _G[n] then fn(_G[n]) end end
  end
  for _, n in ipairs({ "GeneralDockManager", "ChatFrameMenuButton", "ChatFrameChannelButton", "QuickJoinToastButton",
    "ChatFrameToggleVoiceDeafenButton", "ChatFrameToggleVoiceMuteButton" }) do if _G[n] then fn(_G[n]) end end
end
local function plainHide(hide)
  if hide then
    each(function(f)
      if f:GetAlpha() > 0 then
        if faded[f] == nil then faded[f] = f:GetAlpha() end
        f:SetAlpha(0)
      end
    end)
  elseif next(faded) then
    for f, a in pairs(faded) do f:SetAlpha(a) end
    faded = {}
  end
end
-- someone is typing: shown for that long
local function typing()
  local f = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
  local n = f and f.GetName and f:GetName()
  return type(n) == "string" and n:find("^ChatFrame%d+EditBox$") ~= nil
end
local away = false
local function apply()
  local hide = (hiddenNow() or away) and not typing()
  if not euiHide(hide) then plainHide(hide) end
end
function ns.chatHidden() return hiddenNow() end
function ns.chatAway(v) -- out of the way of a window: Room.lua
  if v == away then return end
  away = v
  ns.guard("chat", apply)()
end
function ns.toggleChat(v)
  if type(WindwardUICharDB) ~= "table" then WindwardUICharDB = {} end
  if v == nil then v = not hiddenNow() end
  WindwardUICharDB.chatHidden = v or nil
  ns.guard("chat", apply)()
end
function WindwardUI_ToggleChat() ns.toggleChat() end
BINDING_NAME_WINDWARDUI_CHAT = "Hide or show the chat"
C_Timer.NewTicker(0.2, ns.guard("chat", function() if hiddenNow() or away or kept or next(faded) then apply() end end))

-------------------------------------------------------------------------------
-- Weapon
-------------------------------------------------------------------------------
function ns.sheathe()
  if type(ToggleSheath) ~= "function" then return end
  local was = GetSheathState and GetSheathState()
  ToggleSheath()
  C_Timer.After(1.5, function() ns.plog("weapon " .. tostring(was) .. " -> " .. tostring(GetSheathState and GetSheathState())) end)
end
-- X means something else in a window: equip, bind
local function inWindow()
  local m = GamepadMode and GamepadMode.FrameControlsManager
  return m and m.shownFrames and #m.shownFrames > 0
end

-------------------------------------------------------------------------------
-- Buttons
-------------------------------------------------------------------------------
local HOLD = 0.45
local press = 0
local isDown = ns.padDown
local lastWindow = 0
C_Timer.NewTicker(0.1, ns.guard("buttons", function() if inWindow() then lastWindow = GetTime() end end))
-- what a button does when it is held down alone, outside of windows (and not the press that closed one). Counted frame
-- by frame: while the game hangs, a short press would look like a long one.
local watch = CreateFrame("Frame")
watch:Hide()
local function held(b, fn)
  if isDown("PADLSHOULDER") or isDown("PADRSHOULDER") or isDown("PADLTRIGGER") or isDown("PADRTRIGGER") or inWindow() or GetTime() - lastWindow < 0.6 then return end
  watch.b, watch.fn, watch.mine, watch.t = b, fn, press, 0
  watch:Show()
end
watch:SetScript("OnUpdate", ns.guard("buttons", function(self, dt)
  if not isDown(self.b) or press ~= self.mine or inWindow() then self:Hide() return end
  self.t = self.t + math.min(dt, 0.05)
  if self.t < HOLD then return end
  self:Hide()
  self.fn()
end))
local f = CreateFrame("Frame", nil, UIParent)
f:SetScript("OnGamePadButtonDown", ns.guard("buttons", function(_, b)
  press = press + 1
  if not InCombatLockdown() then f:SetPropagateKeyboardInput(true) end
  if not livePad() then return end
  -- sitting by the fire: Y welcomes whoever has just come, and opens nothing else (the buffs are out of sight there)
  if b == "PAD4" and not InCombatLockdown() and (ns.ask("campNewcomer") or ns.ask("campSeated")) then
    f:SetPropagateKeyboardInput(false)
    if ns.ask("campNewcomer") then ns.campGreet() end
    return
  end
  local both = isDown("PADLSHOULDER") and isDown("PADRSHOULDER")
  if b == "PAD3" and ns.on("sheathe") and not InCombatLockdown() then
    held(b, function() if not InCombatLockdown() then ns.sheathe() end end)
  elseif b == "PAD2" and ns.on("chatkey") then
    held(b, function()
      ns.toggleChat()
      if UIErrorsFrame then UIErrorsFrame:AddMessage(ns.chatHidden() and "Chat hidden. Hold B to show it." or "Chat shown.", 1, 0.82, 0) end
    end)
  elseif b == "PAD4" and ns.ask("campShown") then
    held(b, function() ns.emit("campFocus") end)
  elseif both and b == "PADDDOWN" and hiddenNow() then
    ns.toggleChat(false) -- the game opens the chat with these
  end
end))
local armed
local function arm()
  if armed or InCombatLockdown() then return end
  armed = true
  f:SetPropagateKeyboardInput(true)
  f:EnableGamePadButton(true)
end
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_LOGOUT", "ADDONS_UNLOADING" }) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_LOGOUT" or e == "ADDONS_UNLOADING" then giveBack() else C_Timer.After(1, arm) end
end)
ns.hear("chatAway", ns.chatAway)

-- People are together: the chat does not fade, and a pale rim shows where it is; a word from someone lights it up.
local KEY, social, keptFade = "idleFadeEnabled", false, nil
local halo
-- lines that have gone out of sight with time are there again, too
local lines = {}
local function keepLines(on)
  if on then
    for i = 1, NUM_CHAT_WINDOWS or 10 do
      local f = _G["ChatFrame" .. i]
      if f and lines[f] == nil and f.GetFading and f.SetFading and f:GetFading() then
        lines[f] = true
        f:SetFading(false)
      end
    end
  else
    for f in pairs(lines) do f:SetFading(true) end
    lines = {}
  end
end
local function fadeBack()
  keepLines(false)
  if not keptFade then return end
  keptFade.cfg[KEY] = keptFade.v
  keptFade = nil
end
local function build()
  local T = ns.theme
  halo = CreateFrame("Frame", "WindwardUIHalo", UIParent)
  halo:SetFrameStrata("BACKGROUND")
  halo:EnableMouse(false)
  local rim = T.shape(halo, "line", T.C.warm, "BORDER")
  rim:SetBlendMode("ADD")
  halo:SetAlpha(0)
  halo.level, halo.glow = 0, 0
  halo:SetScript("OnUpdate", function(self, dt)
    self.glow = math.max(0, self.glow - dt / 2.5)
    self.level = social and math.min(1, self.level + dt) or math.max(0, self.level - dt)
    local gone = hiddenNow() or away
    self:SetAlpha(gone and 0 or self.level * (0.25 + 0.5 * self.glow))
    if self.level == 0 and not social then self:Hide() end
  end)
end
local function place()
  local f = _G.ChatFrame1
  local p = f and f:GetLeft() and ns.chatPad()
  if not p then return end
  local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
  halo:ClearAllPoints()
  halo:SetPoint("TOPLEFT", f, "TOPLEFT", -p[1] / k, p[4] / k)
  halo:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", p[3] / k, -p[2] / k)
end
ns.hear("social", function(on)
  if on == social then return end
  social = on
  local c = euiChat()
  if on then
    if c and not keptFade then
      keptFade = { cfg = c, v = c[KEY] }
      c[KEY] = false
    end
    keepLines(true)
    if not halo then build() end
    place()
    halo:Show()
  else
    fadeBack()
  end
  if c then EllesmereUI.RequestVisibilityUpdate() end
end)
-- ... and it is large: the center of things for as long as they sit together. Not in a fight: what is large then stays so
-- until it is over (everything is arranged around it), and nothing grows.
local big, keptSize, due = nil, nil, {}
-- by two corners: a size that is set lets the game lay out its tabs in the name of an addon, and whispers break on that
local function corners(f, w, h, l, b)
  local p = f.SetPointBase or f.SetPoint
  if not l then l, b = f:GetLeft(), f:GetBottom() end
  if not l then return end
  ;(f.ClearAllPointsBase or f.ClearAllPoints)(f)
  p(f, "BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b)
  p(f, "TOPRIGHT", UIParent, "BOTTOMLEFT", l + w, b + h)
end
local function euiSize(c, k)
  local set = EllesmereUI.SetChatWindowSize
  if k and not keptSize then
    local f = _G.ChatFrame1
    local font = c.chatFontSize or select(2, f:GetFont())
    if type(font) ~= "number" then return end
    local w, h = f:GetWidth(), f:GetHeight()
    keptSize = { cfg = c, size = c.chatSize, font = c.chatFontSize, edit = c.editBoxFontSize, w = w, h = h, pts = {},
      pos = c.chatPosition, l = f:GetLeft(), b = f:GetBottom() }
    for i = 1, NUM_CHAT_WINDOWS or 10 do
      local _, pt = GetChatWindowInfo(i)
      if type(pt) == "number" and pt > 0 then keptSize.pts[i] = pt end
    end
    c.chatSize = { w = math.floor(w * k[1]), h = math.floor(h * k[2]) }
    c.chatFontSize = math.floor(font * k[3] + 0.5)
    if c.editBoxFontSize then c.editBoxFontSize = math.floor(c.editBoxFontSize * k[3] + 0.5) end
    -- in the middle of the screen, at the bottom: EllesmereUI keeps its chat where its own saved spot says
    local q = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local l, b = (UIParent:GetWidth() / q - c.chatSize.w) / 2, k.b / q
    if c.chatPosition then c.chatPosition = { point = "BOTTOM", relPoint = "BOTTOM", x = 0, y = b } end
    corners(f, c.chatSize.w, c.chatSize.h, l, b)
    if set then for i, pt in pairs(keptSize.pts) do pcall(set, i, math.floor(pt * k[3] + 0.5)) end end
  elseif not k and keptSize then
    local s = keptSize
    keptSize = nil
    s.cfg.chatFontSize, s.cfg.editBoxFontSize = s.font, s.edit
    -- one that had no size of its own there gets its old one for a moment, so that it goes back
    s.cfg.chatSize = s.size or { w = s.w, h = s.h }
    if s.pos then s.cfg.chatPosition = s.pos end
    corners(_G.ChatFrame1, s.w, s.h, s.l, s.b)
    if not s.size then C_Timer.After(8, function() if not keptSize then s.cfg.chatSize = nil end end) end
    if set then for i, pt in pairs(s.pts) do pcall(set, i, pt) end end
  else
    return
  end
  if _G._ECHAT_RefreshAll then pcall(_G._ECHAT_RefreshAll) end
end
-- the chat, and every frame drawn where it is (its panel, tabs, input box and sidebar hang from the screen, not from it)
local function chatFrames()
  local f = _G.ChatFrame1
  local list = { f, _G.GeneralDockManager, _G.ChatFrame1EditBox }
  local l, b, w, h = f:GetRect()
  if not l then return list end
  local q = f:GetEffectiveScale()
  local p = ns.chatPad() or { 0, 0, 0, 0 }
  local L, B, R, T = l * q - p[1] - 4, b * q - p[2] - 4, (l + w) * q + p[3] + 4, (b + h) * q + p[4] + 4
  for _, c in ipairs({ UIParent:GetChildren() }) do
    pcall(function()
      if c:IsForbidden() or not c:IsVisible() or c:GetFrameStrata() == "TOOLTIP" then return end
      local cl, cb, cw, ch = c:GetRect()
      if not cl then return end
      local s = c:GetEffectiveScale()
      if cl * s >= L and cb * s >= B and (cl + cw) * s <= R and (cb + ch) * s <= T then list[#list + 1] = c end
    end)
  end
  return list
end
local function grow(on)
  if InCombatLockdown() then return end
  local f = _G.ChatFrame1
  if on then
    local l, b, w, h = f:GetRect()
    if not l then return end
    local q = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local W, H, p = UIParent:GetWidth(), UIParent:GetHeight(), ns.chatPad() or { 0, 0, 0, 0 }
    -- everything else has gone (Camp.lua): the chat is the middle of things, wide and tall, letters a good deal larger
    local bottom = ns.margin() * ns.unit() + p[2]
    local kw, kh, kt = ns.chatCentred(w * q, h * q, W, H - bottom - p[4])
    big = { kw, kh, kt, b = bottom }
  else
    big = nil
  end
  local c = euiChat()
  -- with a quick fade: the chat and what is drawn around it (EllesmereUI's panel, tabs and box are frames of their own)
  local function apply() if keptSize or c then euiSize(c, big) end end
  ns.glide(chatFrames(), apply, "chat")
  ns.plog(big and ("chat large %.2f %.2f %.2f"):format(big[1], big[2], big[3]) or "chat as it was")
  ns.emit("chatSize")
  C_Timer.After(1.5, function() if halo then place() end end)
end
ns.answer("chatBig", function() return big end)
ns.hear("social", function(on) if on ~= due.on then due = { on = on, at = GetTime() + (on and 0.5 or 2) } end end)
C_Timer.NewTicker(0.5, ns.guard("chat", function()
  if due.on ~= nil and (big ~= nil) ~= due.on and GetTime() > due.at then grow(due.on) end
end))
local ears = CreateFrame("Frame")
for _, e in ipairs({ "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE", "CHAT_MSG_TEXT_EMOTE", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_WHISPER" }) do
  pcall(ears.RegisterEvent, ears, e)
end
for _, e in ipairs({ "PLAYER_LOGOUT", "ADDONS_UNLOADING" }) do pcall(ears.RegisterEvent, ears, e) end
ears:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_LOGOUT" or e == "ADDONS_UNLOADING" then
    fadeBack()
    if keptSize then euiSize(nil, nil) end
  elseif halo and social then halo.glow = 1 end
end)
