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
-- the game's chat: see-through, through the stage (the one writer of how visible a frame is)
local plain = false
local function each(fn)
  for i = 1, NUM_CHAT_WINDOWS or 10 do
    for _, n in ipairs({ "ChatFrame" .. i, "ChatFrame" .. i .. "Tab", "ChatFrame" .. i .. "EditBox" }) do if _G[n] then fn(_G[n]) end end
  end
  for _, n in ipairs({ "GeneralDockManager", "ChatFrameMenuButton", "ChatFrameChannelButton", "QuickJoinToastButton",
    "ChatFrameToggleVoiceDeafenButton", "ChatFrameToggleVoiceMuteButton" }) do if _G[n] then fn(_G[n]) end end
end
local function plainHide(hide)
  if hide then
    plain = true
    each(function(f) ns.stage.vote(f, "chatHidden", 0, ns.stage.OUT) end)
  elseif plain then
    plain = false
    ns.stage.clear("chatHidden", nil, ns.stage.IN)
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
C_Timer.NewTicker(0.2, ns.guard("chat", function() if hiddenNow() or away or kept or plain then apply() end end))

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

-- People are together: the chat does not fade, and the lines that went with time are there again.
local KEY, social, keptFade = "idleFadeEnabled", false, nil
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
  else
    fadeBack()
  end
  if c then EllesmereUI.RequestVisibilityUpdate() end
end)
-- ... and it is large: the center of things for as long as they sit together. Not in a fight: what is large then stays so
-- until it is over (everything is arranged around it), and nothing grows.
local big, keptSize, due = nil, nil, {}
local chatFrames -- below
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
-- EllesmereUI's chat on every screen: placed and sized by the layout, through its own settings (it guards its anchor),
-- its letters as large as this screen needs to read them (Comfort.lua). Its own size and letters, as the player or
-- Autopilot made them, are kept aside: every screen is fitted from those, and a change made in EllesmereUI becomes the own.
local function near(a, b) return type(a) == "number" and type(b) == "number" and math.abs(a - b) <= 1 end
function ns.chatOwn()
  local c = euiChat()
  if not c or keptSize or type(WindwardUIDB) ~= "table" then return end
  local db, f = WindwardUIDB, _G.ChatFrame1
  local cur = type(c.chatSize) == "table" and c.chatSize or {}
  local w, h = cur.w or f:GetWidth(), cur.h or f:GetHeight()
  local font = c.chatFontSize or select(2, f:GetFont())
  local fit = type(db.chatFit) == "table" and db.chatFit or {}
  local own = type(db.chatOwn) == "table" and db.chatOwn
  if not own or not (near(fit.w, w) and near(fit.h, h)) then
    own = { w = w, h = h, font = own and own.font or font, pos = own and own.pos or ns.copyOf(c.chatPosition) }
    db.chatOwn = own
  end
  if type(font) == "number" and not near(fit.font, font) then own.font = font end
  return own
end
-- x, y, w, h: in the interface's units
function ns.placeEuiChat(r)
  local c, own = euiChat(), ns.chatOwn()
  local f = _G.ChatFrame1
  if not (c and own and f) then return end
  local q = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
  local x, y, w, h = r[1] / q, r[2] / q, math.floor(r[3] / q + 0.5), math.floor(r[4] / q + 0.5)
  local font = own.font
  if type(font) == "number" then font = math.floor(ns.grown(font, ns.readSize() / q) + 0.5) end
  local p, sz = c.chatPosition, c.chatSize
  if type(p) == "table" and p.point == "BOTTOMLEFT" and near(p.x, x) and near(p.y, y) and type(sz) == "table" and near(sz.w, w) and near(sz.h, h)
    and (not font or c.chatFontSize == font) then return end
  WindwardUIDB.chatFit = { w = w, h = h, font = font }
  ns.glide(chatFrames(), function()
    c.chatPosition = { point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = x, y = y }
    c.chatSize = { w = w, h = h }
    if font then c.chatFontSize = font end
    corners(f, w, h, x, y)
    if _G._ECHAT_RefreshAll then pcall(_G._ECHAT_RefreshAll) end
    ns.chatTails()
  end, "chat")
end
-- EllesmereUI's message frame clips its lines at its own bottom edge, where the last line's box ends, and the tails of
-- g, y and p hang below that box: they were cut. Its clip (the FontStringContainer) reaches a little lower, into the
-- message box's own margin. The lines stay where they are, so Blizzard's links under them stay lined up.
local TAILS = 8
function ns.chatTails()
  local CFD = type(EllesmereUI) == "table" and EllesmereUI._chatCFD
  if type(CFD) ~= "function" then return end
  for i = 1, NUM_CHAT_WINDOWS or 10 do
    local cf = _G["ChatFrame" .. i]
    local bg = cf and CFD(cf).bg
    if bg then
      for _, c in ipairs({ bg:GetChildren() }) do
        local fsc = c.isScrollingMessageFrame and c.FontStringContainer
        if fsc and select(5, fsc:GetPoint(2)) ~= -TAILS then
          fsc:ClearAllPoints()
          fsc:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
          fsc:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 0, -TAILS)
        end
      end
    end
  end
end
local tails = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "UPDATE_CHAT_WINDOWS", "UPDATE_FLOATING_CHAT_WINDOWS" }) do pcall(tails.RegisterEvent, tails, e) end
tails:SetScript("OnEvent", function() C_Timer.After(1, ns.guard("chat", ns.chatTails)) end)
ns.answer("chatOwn", ns.chatOwn)
ns.answer("chatFrames", function() return chatFrames() end)
ns.answer("placeEuiChat", ns.placeEuiChat)
-- the chat, and every frame drawn where it is (its panel, tabs, input box and sidebar hang from the screen, not from it)
local function CHATTY(n) return n:find("^ChatFrame") or n:find("^GeneralDock") or n:find("Chat") or n:find("^QuickJoin") end
function chatFrames()
  local f = _G.ChatFrame1
  if not f then return {} end
  local list = { f, _G.GeneralDockManager, _G.ChatFrame1EditBox }
  local l, b, w, h = f:GetRect()
  if not l then return list end
  local q = f:GetEffectiveScale()
  local p = ns.chatPad() or { 0, 0, 0, 0 }
  local L, B, R, T = l * q - p[1] - 4, b * q - p[2] - 4, (l + w) * q + p[3] + 4, (b + h) * q + p[4] + 4
  for _, c in ipairs({ UIParent:GetChildren() }) do
    pcall(function()
      if c:IsForbidden() or not c:IsVisible() or c:GetFrameStrata() == "TOOLTIP" then return end
      -- the chat's own: EllesmereUI's are nameless; anything else with a name is not the chat's (the ring can lie inside)
      local n = c:GetName()
      if n and not CHATTY(n) then return end
      local cl, cb, cw, ch = c:GetRect()
      if not cl then return end
      local s = c:GetEffectiveScale()
      -- around it (its panel reaches a little past it, its tabs sit on it): the middle near the chat, no larger than a bit more
      local cx, cy, slack = (cl + cw / 2) * s, (cb + ch / 2) * s, (T - B) * 0.25
      if cx >= L - slack and cx <= R + slack and cy >= B - slack and cy <= T + slack and cw * s <= (R - L) * 1.3 and ch * s <= (T - B) * 1.6 then
        list[#list + 1] = c
      end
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
end
ns.answer("chatBig", function() return big end)
-- at once, with everything else that changes as they sit down or stand up (one transition, Stage.lua); a fight holds it
-- until it is over
ns.hear("social", function(on) due.on = on; if (big ~= nil) ~= on then ns.guard("chat", grow)(on) end end)
C_Timer.NewTicker(0.5, ns.guard("chat", function()
  if due.on ~= nil and (big ~= nil) ~= due.on then grow(due.on) end
end))
local ears = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGOUT", "ADDONS_UNLOADING" }) do pcall(ears.RegisterEvent, ears, e) end
ears:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_LOGOUT" or e == "ADDONS_UNLOADING" then
    fadeBack()
    if keptSize then euiSize(nil, nil) end
  end
end)
