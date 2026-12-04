-- By a campfire: cozy, and plain that it works. While the minute of sitting runs, firelight comes up from below as softly as
-- a fire breathes, the far corners go a little dark, a few embers rise and a small card counts down; when Camp Benefits
-- arrive the light swells once. What is for a fight rests (Sense.lua counts sitting at a fire as resting), the chat is the
-- center of it (Chat.lua: large, and it does not fade), and who is near can be greeted with one press.
local _, ns = ...
local T = ns.theme
local C = T.C

-------------------------------------------------------------------------------
-- Light and embers
-------------------------------------------------------------------------------
local light = CreateFrame("Frame", "WindwardUICampLight", UIParent)
light:SetAllPoints()
light:SetFrameStrata("BACKGROUND")
light:EnableMouse(false)
light:Hide()
local dusk = light:CreateTexture(nil, "BACKGROUND", nil, -1)
dusk:SetTexture(T.MEDIA .. "dusk")
dusk:SetAllPoints()
dusk:SetVertexColor(0.07, 0.025, 0.01)
local glows = {}
for i, g in ipairs({ { 1.15, 0.50, 0.13 }, { 0.62, 0.30, 0.09 } }) do -- how wide and high (of the screen), how bright
  local t = light:CreateTexture(nil, "BACKGROUND", nil, i)
  t:SetTexture(T.MEDIA .. "glow")
  t:SetBlendMode("ADD")
  t:SetPoint("BOTTOM")
  t:SetVertexColor(C.warm[1], C.warm[2] - 0.06 * (2 - i), C.warm[3])
  glows[i] = { t = t, w = g[1], h = g[2], a = g[3] }
end
local embers, MANY = {}, 9
for i = 1, MANY do
  local t = light:CreateTexture(nil, "ARTWORK")
  t:SetTexture(T.MEDIA .. "ember")
  t:SetBlendMode("ADD")
  embers[i] = { t = t, life = 0, age = 1 }
end
local function rnd(a, b) return a + math.random() * (b - a) end
local function kindle(e, W, H)
  e.x, e.y = rnd(0.04, 0.96) * W, rnd(-0.04, 0.06) * H
  -- most of them away from the middle, where the game is looked at
  if math.random() < 0.6 then e.x = (math.random() < 0.5 and rnd(0.0, 0.22) or rnd(0.78, 1)) * W end
  e.vx, e.vy, e.sway, e.phase = rnd(-0.008, 0.012) * W, rnd(0.030, 0.065) * H, rnd(0.004, 0.012) * W, rnd(0, 6.28)
  e.size, e.life, e.age = rnd(0.003, 0.007) * H, rnd(4.5, 8), 0
end
local level, goal, clock, swell = 0, 0, 0, 0
local function still() return GetCVarBool and GetCVarBool("reducedMotion") or false end
light:SetScript("OnUpdate", ns.guard("camp", function(self, dt)
  dt = math.min(dt, 0.1)
  clock = clock + dt
  level = level < goal and math.min(goal, level + dt * 0.22) or math.max(goal, level - dt * 0.35)
  swell = math.max(0, swell - dt / 3.5)
  if level <= 0.001 and goal == 0 and swell == 0 then self:Hide() return end
  local W, H = self:GetWidth(), self:GetHeight()
  -- a fire breathes; it does not flicker on a whole screen
  local breath = still() and 0 or 0.07 * math.sin(clock * 0.9) + 0.035 * math.sin(clock * 2.3 + 1)
  local a = math.min(1.6, level * (1 + breath) + swell * 0.6)
  dusk:SetAlpha(0.34 * level)
  for i, g in ipairs(glows) do
    g.t:SetAlpha(math.min(1, g.a * a))
    g.t:SetSize(W * g.w, H * g.h * (1 + 0.12 * swell + breath * (i == 2 and 0.35 or 0.14)))
  end
  for i, e in ipairs(embers) do
    e.age = e.age + dt / math.max(0.1, e.life)
    if e.age >= 1 then
      e.t:SetAlpha(0)
      if goal > 0.1 and not still() and math.random() < dt * 0.5 then kindle(e, W, H) end
    elseif e.x then
      local q = 1 - math.abs(e.age * 2 - 1)
      e.x, e.y = e.x + e.vx * dt, e.y + e.vy * dt * (1 + swell)
      e.t:SetSize(e.size, e.size)
      e.t:SetPoint("CENTER", self, "BOTTOMLEFT", e.x + math.sin(clock * 1.3 + e.phase) * e.sway, e.y)
      e.t:SetAlpha(q * level * 0.6)
    end
  end
end))

-------------------------------------------------------------------------------
-- The card
-------------------------------------------------------------------------------
local card, at = nil, 1
local TITLES = {
  near = { "A campfire is close", "Sit down by it." },
  warming = { "By the campfire", "Stay seated: %s" },
  fireside = { "By the campfire", "%s left" },
  blessed = { "Warmed by the fire", "%s left" },
}
-- who is near: other players whose name is seen
local MANYPEOPLE = 4
-- At the fire: close by (about 11 yards, as near as a trade) and warmed by a fire (the minute of sitting, or a fire being
-- near). Whoever only walks past is not. Where the game does not say, what it does say decides.
local FIRE = { [1229739] = true, [1289723] = true, [1283391] = true }
local function told(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end
local function close(u)
  if not CheckInteractDistance then return true end
  local ok, v = pcall(CheckInteractDistance, u, 2)
  if not ok or not told(v) then return true end
  return v and true or false
end
local function warmed(u)
  local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
  if not get then return true end
  local unknown = false
  for i = 1, 40 do
    local ok, a = pcall(get, u, i, "HELPFUL")
    if not ok then return true end
    if type(a) ~= "table" then break end
    if not told(a.spellId) then unknown = true elseif FIRE[a.spellId] then return true end
  end
  return unknown
end
local function people(before, most)
  local t, had = {}, {}
  most = most or MANYPEOPLE
  local function add(u)
    if #t >= most or not UnitExists(u) or not UnitIsPlayer(u) or UnitIsUnit(u, "player") or not UnitIsFriend("player", u) then return end
    if not close(u) or not warmed(u) then return end
    local n = UnitName(u)
    if type(n) ~= "string" or issecretvalue and issecretvalue(n) or had[n] then return end
    had[n] = true
    t[#t + 1] = n
  end
  pcall(function()
    add("target")
    for i = 1, GetNumGroupMembers and GetNumGroupMembers() or 0 do
      local u = "party" .. i
      if UnitExists(u) and (not UnitInRange or UnitInRange(u)) then add(u) end
    end
    for _, p in ipairs(C_NamePlate.GetNamePlates() or {}) do
      local u = p.namePlateUnitToken or p.unitToken
      if u then add(u) end
    end
  end)
  -- who was there stays where they were, so a name is not gone from under the finger
  local seen, out = {}, {}
  for _, n in ipairs(t) do seen[n] = true end
  for _, n in ipairs(before or {}) do if seen[n] then out[#out + 1] = n; seen[n] = false end end
  for _, n in ipairs(t) do if seen[n] then out[#out + 1] = n end end
  return out
end
local function emote(token, who)
  local fn = C_ChatInfo and C_ChatInfo.PerformEmote or DoEmote
  if fn then pcall(fn, token, who) end
end
-- whoever has been greeted from here (or by hand) is not offered again
local greeted = {}
-- what the player has said or done, naming someone: greeted by hand
local said = {}
local function greetedBy(n)
  if greeted[n] then return true end
  for _, s in ipairs(said) do if s:find(n, 1, true) then greeted[n] = true return true end end
  return false
end
-- the chat opens with a greeting written, and the player sends it (or not)
local function say()
  local open = ChatFrameUtil and ChatFrameUtil.OpenChat or ChatFrame_OpenChat
  if ns.toggleChat and ns.chatHidden and ns.chatHidden() then ns.toggleChat(false) end
  local who = card and card.who
  if open then pcall(open, who and ("/s Hi %s! "):format(who) or "/s ") end
  if who then greeted[who] = true end
end
local function to(token) return function()
  local who = card and card.who
  emote(token, who)
  if who then greeted[who] = true end
end end
-- what can be done: with "near", only before sitting down
local ROW = { { "Sit", function() emote("SIT") end, true }, { "Wave", to("WAVE") }, { "Cheer", to("CHEER") }, { "Bow", to("BOW") },
  { "Hug", to("HUG") }, { "Say hi", say } }
local function build()
  card = CreateFrame("Frame", "WindwardUICamp", UIParent)
  card:Hide()
  card:SetFrameStrata("MEDIUM")
  card:SetSize(400, 160)
  card:SetClampedToScreen(true)
  card:EnableMouse(true)
  T.solidify(card, T.native(card))
  card.title = T.gameText(card, 19, C.title)
  card.title:SetPoint("TOPLEFT", 18, -14)
  card.note = T.gameText(card, 14, C.quiet)
  card.note:SetPoint("TOPRIGHT", -18, -17)
  local back = card:CreateTexture(nil, "ARTWORK")
  back:SetColorTexture(0, 0, 0, 0.6)
  back:SetPoint("TOPLEFT", 18, -43)
  back:SetSize(364, 6)
  card.bar = card:CreateTexture(nil, "ARTWORK", nil, 1)
  card.bar:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
  card.bar:SetVertexColor(C.warm[1], C.warm[2], C.warm[3])
  card.bar:SetPoint("TOPLEFT", back)
  card.bar:SetHeight(6)
  card.back = back
  card.near = T.gameText(card, 14, C.quiet)
  card.near:SetPoint("TOPLEFT", 18, -64)
  card.near:SetWidth(364)
  card.near:SetWordWrap(false)
  card.buttons = {}
  for i, r in ipairs(ROW) do
    card.buttons[i] = T.gameButton(card, r[1], 56, r[2])
  end
  -- who it is for: one button a person, the one picked stays lit
  card.gift = {}
  card.people = {}
  for i = 1, MANYPEOPLE do
    local b = T.gameButton(card, "", 86, function(self) card.who = self.name; card:Mark() end)
    b:Hide()
    card.people[i] = b
  end
  -- with a controller: hold Y to reach the buttons; up and down go between the people and what to do
  -- Sitting by the fire, the card has the D-pad and A, and only those: every other button does what it always does.
  -- Near a fire (holding Y brought it up), B lets go of it.
  local NAV = { PADDLEFT = true, PADDRIGHT = true, PADDUP = true, PADDDOWN = true, PAD1 = true }
  card:SetScript("OnGamePadButtonDown", function(self, b)
    local mine = NAV[b] or (b == "PAD2" and not self.seated)
    if not InCombatLockdown() then self:SetPropagateKeyboardInput(not mine) end
    if not mine then return end
    local list = self.row == 1 and self.whoShown or self.shown
    if b == "PADDLEFT" then at = math.max(1, at - 1) elseif b == "PADDRIGHT" then at = math.min(#list, at + 1)
    elseif b == "PADDUP" and #self.whoShown > 0 then self.row, at = 1, 1
    elseif b == "PADDDOWN" then self.row, at = 2, 1
    elseif b == "PAD1" then
      if list[at] then list[at]:Act() end
      if self.row == 1 then self.row, at = 2, 1 end
    else ns.campFocus(false) return end
    self:Mark()
  end)
  function card:Mark()
    for i, b in ipairs(self.shown or {}) do b:Mark(self.focus and self.row == 2 and i == at) end
    for i, b in ipairs(self.whoShown or {}) do
      local picked = b.name == self.who
      b:Mark(picked or self.focus and self.row == 1 and i == at)
      -- the one picked in the game's gold, the others plain
      local n = b.name
      if n then b:SetText(picked and ("|cffffd100%s|r"):format(n) or ("|cffb8b8b8%s|r"):format(n)) end
    end
  end
  card.names, card.whoShown, card.row = {}, {}, 2
  -- someone who has just come to the fire: one press to welcome them
  card.welcome = T.gameButton(card, "", 240, function() ns.campGreet() end)
  card.welcome:SetPoint("TOP", card, "BOTTOM", 0, -6)
  card.welcome:Hide()
  -- how to reach it with a controller, said on it
  card.hint = T.gameText(card, 13, C.quiet)
  card.hint:SetPoint("BOTTOMLEFT", 18, 10)
  card:RegisterEvent("PLAYER_REGEN_DISABLED")
  card:SetScript("OnEvent", function() ns.campFocus(false); card:Hide(); card.level = 0 end)
end
local atFire, looked = nil, 0 -- what is so at the fire; when the card was last asked for
function ns.campFocus(on, seated)
  if not card or InCombatLockdown() and on then return end
  on = on and atFire ~= nil
  card.seated = on and seated or nil
  if on then
    looked = GetTime()
    card:Show()
  end
  card.focus, at, card.row = on, 1, 2
  ns.plog("camp focus " .. tostring(on))
  if not InCombatLockdown() then
    card:EnableGamePadButton(on)
    pcall(card.SetPropagateKeyboardInput, card, true)
  end
  card:Mark()
end
function ns.campShown() return card ~= nil and atFire ~= nil and not card.focus end
local function lay(state)
  local shown = {}
  for i, b in ipairs(card.buttons) do
    local on = not ROW[i][3] or state == "near"
    b:SetShown(on)
    if on then shown[#shown + 1] = b end
  end
  local x, w = 18, (364 - 6 * (#shown - 1)) / #shown
  for _, b in ipairs(shown) do
    b:SetWidth(w)
    b:ClearAllPoints()
    b:SetPoint("BOTTOMLEFT", x, 30)
    x = x + w + 6
  end
  card.shown, at = shown, math.min(at, #shown)
  card:Mark()
end
-- over the bottom of the screen, where it is free
local putFor
local function put()
  local W, H, u = UIParent:GetWidth(), UIParent:GetHeight(), ns.unit()
  local big = math.max(1, math.min(ns.UPTO, ns.readSize() / (15 * u)))
  local s = math.min(u * big, W * 0.6 / card:GetWidth())
  -- it stays where it is for as long as it is there, unless the screen or the chat changes; a change of height (gifts)
  -- grows it from the edge it is held by, so it is no reason to move
  local top = ns.ask("chatBig") ~= nil
  local key = ("%.3f %.0f %.0f %s"):format(s, W, H, tostring(top))
  if putFor == key and card:IsShown() then return end
  putFor = key
  local w, h = card:GetWidth() * s, card:GetHeight() * s
  local ring = ns.ask("ringAt")
  local x, y = W / 2 - w / 2, math.max(H * 0.17, ring and ring[4] + H * 0.06 or 0)
  if ns.ask("chatBig") then
    -- the chat has the bottom of the middle: the card stays at the top, in the middle
    x, y = W / 2 - w / 2, H - ns.margin() * u - h
  else
    local fx, fy = ns.spot(x, y, w, h, card)
    if fx then x, y = fx, fy end
  end
  -- somewhere else while it is shown: a quick fade out, there, and in (Stage.lua), never a jump
  local function there()
    card:SetScale(s)
    card:ClearAllPoints()
    if top then card:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s, (y + h) / s)
    else card:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / s, y / s) end
  end
  -- not seen yet, or already there: no transition
  local l, b = card:GetLeft(), card:GetBottom()
  local same = l and math.abs(card:GetScale() - s) < 0.001 and math.abs(l * card:GetScale() - x) < 1 and math.abs(b * card:GetScale() - y) < 1
  if same or not card:IsVisible() or card:GetAlpha() < 0.05 then there() else ns.glide(card, there, "camp card") end
end

-- Sitting by the fire, the rest of the interface goes: only the chat and this card stay. Standing up or a fight brings it back.
local KEEP = { chat = true, tip = true, rolls = true, alerts = true, errors = true }
local fireList, fireAt, fading = {}, -99, false
local function fireFrames()
  if GetTime() < fireAt then return fireList end
  fireAt, fireList = GetTime() + 3, {}
  local seen, cat = {}, ns.catalog
  local function add(f)
    if type(f) == "table" and f.SetAlpha and not seen[f] and f ~= card and f ~= light and f ~= UIParent then
      seen[f] = true
      fireList[#fireList + 1] = f
    end
  end
  pcall(function()
    for k, list in pairs(ns.NAMES) do if not KEEP[k] then for _, n in ipairs(list) do add(_G[n]) end end end
    for _, n in ipairs(cat.ALSO) do add(_G[n]) end
    local like = { unpack(cat.ALSO_LIKE) }
    like[#like + 1] = "^OpenMapMinimap" -- the minimap and what floats over its edge
    for _, g in pairs(cat.REST) do
      for _, n in ipairs(g.names or {}) do add(_G[n]) end
      for _, l in ipairs(g.like or {}) do like[#like + 1] = l end
    end
    for _, n in ipairs(cat.ALERTS) do add(_G[n]) end
    for _, l in ipairs(cat.ALERTS_LIKE) do like[#like + 1] = l end
    -- help tips have no names: the ones up now
    if HelpTip and HelpTip.framePool and HelpTip.framePool.EnumerateActive then
      for tip in HelpTip.framePool:EnumerateActive() do add(tip) end
    end
    add(_G.SuperTrackedFrame)
    add(_G.Minimap) -- what other addons pin to the minimap
    if ns.wayFrame then add(ns.wayFrame("arrow", true)) end
    for _, f in ipairs({ UIParent:GetChildren() }) do
      local n = not f:IsForbidden() and f:GetName()
      if n and cat.like(n, like) then add(f) end
    end
  end)
  return fireList
end
local function fireFade(sitting)
  if sitting then
    for _, f in ipairs(fireFrames()) do ns.stage.vote(f, "fire", 0, 0.35) end
    fading = true
  elseif fading then
    for _, f in ipairs(fireList) do ns.stage.vote(f, "fire", nil, InCombatLockdown() and 0 or 0.2) end
    fading = false
  end
end

local mem, was = {}, nil
local names, namesAt = {}, -99
-- the row of names: a place each (false is free); someone out of sight keeps theirs a while, as nameplates come and go
-- at the edge of their range
local slots, missing, KEEP_SEAT = {}, {}, 12
local function seat(now)
  local here, has = people(nil, 40), {}
  for _, n in ipairs(here) do has[n] = true end
  for i = 1, MANYPEOPLE do
    local n = slots[i]
    if n and has[n] then missing[n] = nil
    elseif n then
      missing[n] = missing[n] or now
      if now - missing[n] > KEEP_SEAT then slots[i], missing[n] = false, nil end
    end
  end
  local sat = {}
  for i = 1, MANYPEOPLE do if slots[i] then sat[slots[i]] = true end end
  for _, n in ipairs(here) do
    if not sat[n] then
      for i = 1, MANYPEOPLE do
        if not slots[i] then slots[i], sat[n] = n, true break end
      end
    end
  end
end
-- Who was at the fire when one sat down, and who came after. One press welcomes the one who came last, while they are still
-- here and only if they have not been greeted yet: someone who walks off, or who is not the newest any more, is not offered.
local arrived, lookedAt, newcomer, since = nil, -99, nil, 0
-- offered for; not seen for this long is gone; away this long and back is new again; who is seen this soon after sitting
-- down (or a reload: the names come one by one) was already there
local GREET_FOR, GONE, LEFT, FIRST = 20, 3, 30, 4
local function watchArrivals(sitting, now)
  if not sitting then arrived, newcomer, lookedAt = nil, nil, -99 return end
  if now - lookedAt >= 1 then
    lookedAt = now
    local here = people(nil, 40)
    if not arrived then arrived, since = {}, now end
    do
      local first = now - since < FIRST
      for _, n in ipairs(here) do
        local a = arrived[n]
        if not a then arrived[n] = { at = first and -1 or now, seen = now }
        else
          if now - a.seen > LEFT then a.at = now end
          a.seen = now
        end
      end
    end
  end
  -- the one who came last: only while still here, and not once greeted
  local best, at = nil, nil
  for n, a in pairs(arrived) do
    if not at or a.at > at then best, at = n, a.at end
  end
  newcomer = best and at >= 0 and now - at <= GREET_FOR and now - arrived[best].seen <= GONE and not greetedBy(best) and best or nil
end
function ns.campNewcomer() return newcomer end
function ns.campSeated() return card ~= nil and card.seated or false end
function ns.campGreet()
  if not newcomer then return end
  emote("WELCOME", newcomer)
  greeted[newcomer] = true
  newcomer = nil
end
-- greeted by hand (an emote or a word that names them) counts too
local heard = CreateFrame("Frame")
for _, e in ipairs({ "CHAT_MSG_TEXT_EMOTE", "CHAT_MSG_SAY", "CHAT_MSG_EMOTE" }) do pcall(heard.RegisterEvent, heard, e) end
heard:SetScript("OnEvent", function(_, _, text, from)
  if type(text) ~= "string" or type(from) ~= "string" or issecretvalue and (issecretvalue(text) or issecretvalue(from)) then return end
  local me = UnitName("player")
  if from ~= me and from:match("^([^%-]+)") ~= me then return end
  said[#said + 1] = text
  if #said > 40 then table.remove(said, 1) end
end)

-------------------------------------------------------------------------------
-- What the fire gives
-------------------------------------------------------------------------------
-- Camp Benefits, and whatever else comes from the fire (people can add to one): learned as it comes (from no one, while
-- sitting), so the fire's gifts are known without a list kept up by hand. The minute of sitting and a fire being near are
-- said by the card itself, not here.
local GIFT = { [1229741] = true }
local NOT = { [1229739] = true, [1289723] = true, [1283391] = true }
local had = nil -- what was there when one sat down
local function plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end
local function book()
  if type(WindwardUIDB) ~= "table" then return {} end
  if type(WindwardUIDB.fireGifts) ~= "table" then WindwardUIDB.fireGifts = {} end
  return WindwardUIDB.fireGifts
end
local function eachAura(fn)
  local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
  if not get then return end
  for i = 1, 255 do
    local ok, a = pcall(get, "player", i, "HELPFUL")
    if not ok or type(a) ~= "table" then return end
    if plain(a.spellId) then fn(a) end
  end
end
local function watchGifts(sitting, now)
  if not sitting then had = nil return end
  if not had then
    had = {}
    eachAura(function(a) had[a.spellId] = true end)
    return
  end
  local known, new = book(), {}
  eachAura(function(a)
    local id = a.spellId
    if had[id] or GIFT[id] or NOT[id] or known[id] then return end
    had[id] = true
    -- someone's spell, one's own food or drink: not the fire's
    if a.sourceUnit ~= nil and plain(a.sourceUnit) or a.isFromPlayerOrPlayerPet == true then return end
    known[id] = true
    new[#new + 1] = (plain(a.name) and a.name or "?") .. " " .. id
  end)
  if #new > 0 then ns.plog(("camp learned %d: %s"):format(#new, table.concat(new, ", "):sub(1, 200))) end
end
-- what the fire has given that is still there
local function gifts()
  local list, known = {}, book()
  eachAura(function(a)
    local id = a.spellId
    if GIFT[id] or known[id] then
      local e = a.expirationTime
      list[#list + 1] = { id = id, name = plain(a.name) and a.name or "", icon = plain(a.icon) and a.icon or nil,
        ends = plain(e) and type(e) == "number" and e > 0 and e or nil }
    end
  end)
  table.sort(list, function(x, y) return x.id < y.id end)
  return list
end
-- In the middle of the card, however many there are (people can add to a fire): with picture, name and time while they
-- fit in two lines; more than that, as small tiles with the time under the picture (the name on pointing at it), up to
-- three lines, and how many more there are after that.
local GIFT_Y, WIDE, GAP, LINE, TILE, TILE_H, TILE_GAP, MOST_LINES, TIME = -54, 364, 16, 30, 40, 44, 8, 3, 46
local function giftEntry(i)
  local e = card.gift[i]
  if e then return e end
  e = CreateFrame("Frame", nil, card)
  e.icon = e:CreateTexture(nil, "ARTWORK")
  e.icon:SetSize(24, 24)
  e.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  e.name = T.gameText(e, 14, C.plain)
  e.left = T.gameText(e, 13, C.quiet)
  e.left:SetWidth(TIME)
  e:SetScript("OnEnter", function(self)
    if not (self.id and GameTooltip) then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    pcall(GameTooltip.SetSpellByID, GameTooltip, self.id)
    GameTooltip:Show()
  end)
  e:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  -- a gift that has just come shows softly
  e.come = e:CreateAnimationGroup()
  local a = e.come:CreateAnimation("Alpha")
  a:SetFromAlpha(0)
  a:SetToAlpha(1)
  a:SetDuration(0.5)
  card.gift[i] = e
  return e
end
-- lines of widths that fit in WIDE: the lines, as lists of indexes
local function flow(widths, gap)
  local lines, line, used = {}, {}, 0
  for i, w in ipairs(widths) do
    if #line > 0 and used + gap + w > WIDE then
      lines[#lines + 1], line, used = line, {}, 0
    end
    used = used + (#line > 0 and gap or 0) + w
    line[#line + 1] = i
  end
  if #line > 0 then lines[#lines + 1] = line end
  return lines
end
local function drawGifts(list, now)
  for i, g in ipairs(list) do
    local e = giftEntry(i)
    local fresh = e.id ~= g.id
    e.id = g.id
    if g.icon then e.icon:SetTexture(g.icon) end
    e.name:SetText(g.name)
    e.left:SetText(g.ends and ns.span(g.ends - now) or "")
    if fresh then e.come:Play() end
  end
  local n = #list
  local widths = {}
  for i = 1, n do
    local e = card.gift[i]
    widths[i] = 24 + 7 + e.name:GetStringWidth() + 6 + TIME
  end
  local lines = flow(widths, GAP)
  local named = #lines <= 2
  local shown = n
  if not named then
    for i = 1, n do widths[i] = TILE end
    local per = math.floor((WIDE + TILE_GAP) / (TILE + TILE_GAP))
    if n > per * MOST_LINES then shown = per * MOST_LINES - 1 end -- the last place says how many more
    local w = {}
    for i = 1, shown + (shown < n and 1 or 0) do w[i] = TILE end
    lines = flow(w, TILE_GAP)
  end
  local lineH = named and LINE or TILE_H
  local gap = named and GAP or TILE_GAP
  for k, line in ipairs(lines) do
    local total = 0
    for j, i in ipairs(line) do total = total + widths[i] + (j > 1 and gap or 0) end
    local x, y = 18 + (WIDE - total) / 2, GIFT_Y - (k - 1) * lineH
    for _, i in ipairs(line) do
      local e = i <= shown and card.gift[i]
      if e then
        e.name:SetShown(named)
        e.icon:ClearAllPoints()
        e.left:ClearAllPoints()
        e:SetSize(widths[i], named and 24 or TILE_H - 4)
        if named then
          e.icon:SetPoint("LEFT")
          e.name:ClearAllPoints()
          e.name:SetPoint("LEFT", e.icon, "RIGHT", 7, 0)
          e.left:SetPoint("LEFT", e.name, "RIGHT", 6, 0)
          e.left:SetJustifyH("LEFT")
        else
          e.icon:SetPoint("TOP")
          e.left:SetPoint("TOP", e.icon, "BOTTOM", 0, -2)
          e.left:SetJustifyH("CENTER")
        end
        e:ClearAllPoints()
        e:SetPoint("TOPLEFT", card, "TOPLEFT", x, y)
      else
        card.more = card.more or T.gameText(card, 14, C.quiet)
        card.more:SetText(("+%d"):format(n - shown))
        card.more:ClearAllPoints()
        card.more:SetPoint("CENTER", card, "TOPLEFT", x + TILE / 2, y - 12)
      end
      x = x + widths[i] + gap
    end
  end
  for i, e in ipairs(card.gift) do e:SetShown(i <= shown) end
  if card.more then card.more:SetShown(shown < n) end
  return n > 0 and #lines * lineH + 2 or 0
end
local show
function show(state, f)
  if not card then build() end
  local now, t = GetTime(), TITLES[state]
  local left = state == "warming" and f.warm or f.benefit
  if state == "warming" and not f.warm then left = mem.ends end
  left = type(left) == "number" and math.max(0, left - now) or nil
  card.title:SetText(t[1])
  local s = t[2]
  if s:find("%%s") then
    if left then s = s:format(ns.span(left))
    else s = "" end
  end
  local given = gifts()
  if GetTime() - namesAt > 4 then seat(GetTime()); namesAt = GetTime() end -- a row that can be read
  -- what was given makes the card taller: a quick fade out, the new size, and in (Stage.lua). Who is near changes in
  -- place, one name at a time (seat), so the card itself never fades for it.
  local shape = ("%s %d"):format(tostring(state == "near"), #given)
  if card.shape ~= shape and not card.applying and card:IsVisible() and card:GetAlpha() > 0.05 then
    ns.glide(card, function()
      card.applying, card.shape = true, shape
      show(state, f)
      put() -- its new size has its place in the same transition
      card.applying = false
    end, "camp card")
    return
  end
  card.shape = shape
  if #given > 0 and state ~= "warming" then s = "" end -- the times are with the gifts
  card.note:SetText(s)
  card.bar:SetShown(state == "warming" and left ~= nil)
  card.back:SetShown(state == "warming" and left ~= nil)
  if state == "warming" and left then card.bar:SetWidth(math.max(1, 364 * math.min(1, math.max(0, 1 - left / 60)))) end
  names = {}
  for i = 1, MANYPEOPLE do if slots[i] then names[#names + 1] = slots[i] end end
  local picked = false
  for _, n in ipairs(names) do picked = picked or n == card.who end
  if not picked then card.who = names[1] end
  card.names = names
  local extra = drawGifts(given, now)
  if card:GetHeight() ~= 160 + extra then card:SetHeight(160 + extra) end
  card.near:ClearAllPoints()
  card.near:SetPoint("TOPLEFT", 18, -64 - extra)
  -- each name has its place in the row for as long as it is there: one that goes fades out where it was, one that comes
  -- fades in in a free place, and nothing else moves
  local whoShown, w = {}, (364 - 6 * (MANYPEOPLE - 1)) / MANYPEOPLE
  for i, b in ipairs(card.people) do
    local n = slots[i] or nil
    b:SetWidth(w)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", 18 + (i - 1) * (w + 6), -57 - extra)
    if b.name ~= n and b:IsShown() then
      T.fadeShown(b, false) -- out first; the new name comes once it has gone
    elseif not b:IsShown() then
      b.name = n
      if n then T.fadeShown(b, true) end
    end
    if b.name and b.fadeTo ~= 0 then whoShown[#whoShown + 1] = b end
  end
  card.whoShown = whoShown
  if card.row == 1 and #whoShown == 0 then card.row, at = 2, 1 end
  card.near:SetText(#names == 0 and "No one near yet" or "")
  card.near:SetShown(#names == 0)
  if newcomer then
    card.welcome:SetText(ns.livePad() and ("Welcome %s   (Y)"):format(newcomer) or ("Welcome %s"):format(newcomer))
    card.welcome:SetWidth(math.max(200, (card.welcome:GetFontString() and card.welcome:GetFontString():GetStringWidth() or 160) + 40))
  end
  T.fadeShown(card.welcome, newcomer ~= nil)
  card.hint:SetText(not ns.livePad() and "" or card.seated and "D-pad: choose    A: do it"
    or card.focus and "D-pad: choose    A: do it    B: done" or "Hold Y to greet someone")
  card:Mark()
  if card.laid ~= (state == "near") then
    card.laid = state == "near"
    lay(state)
  end
  put()
end
-- One card for the whole time at a fire. It comes softly, says what there is to say, and then goes until it is asked for
-- (the mouse where it is, or holding Y): while the minute runs it stays; what is the same as before does not bring it back.
local SAY = { near = 12, warming = 9999, blessed = 12, fireside = 14 }
local LIGHT = { warming = 0.85, fireside = 0.70, blessed = 1 }
local saidUntil, saying = 0, nil
local function over()
  if not card or ns.livePad() then return false end
  local l, b, w, h = card:GetRect()
  if not l then return false end
  local x, y = GetCursorPosition()
  local s = card:GetEffectiveScale()
  return x >= l * s and x <= (l + w) * s and y >= b * s and y <= (b + h) * s
end
local fade = CreateFrame("Frame")
fade:Hide()
fade:SetScript("OnUpdate", ns.guard("camp", function(self, dt)
  local to = card.want and 1 or 0
  -- coming in with whatever else is changing (Stage.lua): it waits for that to be made, then comes in with it
  if to > card.level and ns.stage.busy() then return end
  card.level = to > card.level and math.min(to, card.level + dt * 6) or math.max(to, card.level - dt * 5)
  card:SetAlpha(card.level)
  if card.level == to then
    if to == 0 then card:Hide() end
    self:Hide()
  end
end))
local function work()
  local f = ns.on("camp") and ns.campFacts() or {}
  local now = GetTime()
  local state = ns.on("camp") and ns.campState(f, mem, now) or nil
  if state ~= was then
    if state == "blessed" then swell = 1 end
    ns.plog("camp " .. tostring(state))
  end
  if mem.renewed then
    mem.renewed = nil
    swell = math.max(swell, 0.4)
  end
  was, atFire = state, state
  goal = state and LIGHT[state] or 0
  if goal > 0 or swell > 0 then light:Show() end
  local sitting = state == "warming" or state == "fireside" or state == "blessed"
  watchArrivals(sitting, now)
  watchGifts(sitting, now)
  ns.emit("social", sitting)
  fireFade(sitting and not InCombatLockdown())
  if not state then saying, saidUntil = nil, 0 end
  if state and state ~= saying then
    -- from warm to blessed to sitting on: one thing, said once
    if not (state == "fireside" and saying == "blessed") then saidUntil = now + SAY[state] end
    -- the game says so a hundred yards from any fire: told once to each character
    if state == "near" and type(WindwardUICharDB) == "table" then
      if WindwardUICharDB.fireTold then saidUntil = 0 else WindwardUICharDB.fireTold = true end
    end
    saying = state
  end
  if state and not card then
    build()
    card.level = 0
  end
  if not card then return end
  -- sitting by the fire it is always there; near one, it comes and goes as before
  local want = state ~= nil and not ns.ask("windowsOpen")
    and (sitting or now < saidUntil or card.focus or now - looked < 4 or card:IsShown() and over() or state ~= "near" and putFor and over()) or false
  -- sitting with a controller: the card is in hand at once, for as long as it is shown (not under a window)
  if sitting and want and ns.livePad() and not InCombatLockdown() and not card.seated then ns.campFocus(true, true) end
  if card.seated and not (sitting and want) then ns.campFocus(false) end
  if want then
    show(state, f)
    if not card:IsShown() then
      card:SetAlpha(card.level)
      card:Show()
    end
  elseif card.focus then
    ns.campFocus(false)
  end
  if want ~= (card.want or false) then
    card.want = want
    fade:Show()
  end
  -- what is not seen takes no clicks
  for _, b in ipairs(card.buttons) do b:EnableMouse(want) end
  for _, b in ipairs(card.people) do b:EnableMouse(want) end
  card.welcome:EnableMouse(want)
  card:EnableMouse(want)
end
ns.answer("campBlessed", function() return was == "blessed" end)
ns.answer("campNewcomer", ns.campNewcomer)
ns.answer("campSeated", ns.campSeated)
-- Sitting by the fire, what has faded away says nothing: no tooltip for it (the buffs are out of sight, and theirs covered
-- the card). Checked once as a tooltip opens, never moved or held.
local function faded(f)
  for _ = 1, 6 do
    if type(f) ~= "table" or f == UIParent then return false end
    if ns.stage.has(f, "fire") then return true end
    f = f.GetParent and f:GetParent()
  end
  return false
end
-- ... and nothing covers the card while sitting: a tooltip over it that is not its own goes (hidden, never moved, so
-- nothing fights over where it is).
local function rectOf(f)
  local l, b, w, h = f:GetRect()
  if not l or issecretvalue and (issecretvalue(l) or issecretvalue(w)) then return end
  local s = f:GetEffectiveScale()
  return l * s, b * s, (l + w) * s, (b + h) * s
end
local function covers(tip, f)
  if not (f and f:IsVisible()) then return false end
  local a1, b1, c1, d1 = rectOf(tip)
  local a2, b2, c2, d2 = rectOf(f)
  return a1 and a2 and a1 < c2 and c1 > a2 and b1 < d2 and d1 > b2 or false
end
local function ours(o)
  for _ = 1, 4 do
    if o == nil or o == UIParent then return false end
    if o == card then return true end
    o = o.GetParent and o:GetParent()
  end
  return false
end
local function guardCard(tip)
  if not (fading and card and card:IsVisible()) then return end
  local o = tip:GetOwner()
  if ours(o) then return end
  if faded(o) or covers(tip, card) or covers(tip, card.welcome) then tip:Hide() end
end
-- any other tooltip-like frame over the card (the game's own aura tooltips among them): looked for among what hangs from
-- the screen, a few times a second while sitting
local namedOnce = {}
local function sweep()
  if not (fading and card and card:IsVisible()) then return end
  for _, f in ipairs({ UIParent:GetChildren() }) do
    if f ~= card and f:IsVisible() and not f:IsForbidden() and f:GetFrameStrata() == "TOOLTIP" and not ours(f.GetOwner and f:GetOwner() or nil)
      and (covers(f, card) or covers(f, card.welcome)) then
      local n = f:GetName() or (f.GetDebugName and f:GetDebugName()) or "?"
      if not namedOnce[n] then namedOnce[n] = true; ns.plog("camp hid tooltip " .. tostring(n)) end
      f:Hide()
    end
  end
end
C_Timer.NewTicker(0.1, function() pcall(sweep) end)
for _, n in ipairs({ "GameTooltip", "EmbeddedItemTooltip", "ShoppingTooltip1", "ShoppingTooltip2" }) do
  local tip = _G[n]
  if tip and tip.HookScript then
    tip:HookScript("OnShow", function(self) pcall(guardCard, self) end)
    tip:HookScript("OnUpdate", function(self) pcall(guardCard, self) end)
  end
end
C_Timer.NewTicker(0.25, ns.guard("camp", work))

-- to look at it anywhere: /windward fire
function ns.campTest()
  local t0 = GetTime()
  local real = ns.campFacts
  ns.campFacts = function()
    local t = GetTime() - t0
    if t > 34 then ns.campFacts, mem.sat, mem.ends, mem.warmAt, mem.full = real return real() end
    return { warm = t > 5 and t0 + 65 - 48 or nil, near = true, benefit = t > 17 and t0 + 3617 or nil, combat = InCombatLockdown() }
  end
end
ns.answer("campShown", ns.campShown)
ns.hear("campFocus", function() ns.campFocus(true) end)
