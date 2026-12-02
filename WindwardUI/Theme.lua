-- The look: clear glass in a light wind. Panes the world shows through, with light along the rim and a little green.
-- One set of colors and parts; the options window, the cards and the prompts are made of these. How clear a pane may be is
-- bound by what can be read on it over anything: snow at noon or a cave (tests/run.py reckons it).
local ADDON, ns = ...
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
-- red, green, blue, how solid. bg: a pane, all that darkens the world under text; side, card: on a pane; solid: a list over
-- other text. Text on glass: text, dim; on a filled button: ink. leaf: an accent that can be read on glass; deep, lift: fills;
-- gold: where the controller is, and what wants attention
local C = {
  bg = { 0.022, 0.115, 0.092, 0.60 }, side = { 0.010, 0.070, 0.055, 0.22 }, card = { 0.010, 0.075, 0.060, 0.24 }, hover = { 0.42, 0.86, 0.66, 0.16 },
  line = { 0.80, 1, 0.91, 0.10 }, leaf = { 0.560, 0.960, 0.740, 1 }, deep = { 0.060, 0.430, 0.285, 0.82 }, lift = { 0.075, 0.480, 0.320, 0.95 },
  mid = { 0.160, 0.740, 0.490, 1 }, gold = { 1, 0.800, 0.400, 1 }, text = { 0.965, 1, 0.985, 1 }, dim = { 0.870, 0.955, 0.920, 1 }, off = { 0.300, 0.420, 0.380, 0.9 }, ink = { 1, 1, 1, 1 },
  solid = { 0.030, 0.130, 0.105, 0.95 }, scrim = { 0.010, 0.060, 0.050, 0.86 }, warm = { 1, 0.62, 0.22, 1 },
  -- in the game's own colors, for what appears in the world: a dark ground, a bronze edge, yellow and white letters
  ground = { 0.045, 0.038, 0.030, 0.80 }, bronze = { 0.72, 0.62, 0.44, 1 }, title = { 1, 0.820, 0, 1 }, plain = { 1, 1, 1, 1 }, quiet = { 0.900, 0.860, 0.780, 1 },
}
ns.theme = { C = C, MEDIA = MEDIA }
if not CreateFrame then return end
local LOCAL_FONT = ({ ruRU = true, zhCN = true, zhTW = true, koKR = true })[GetLocale()]
local REG = LOCAL_FONT and STANDARD_TEXT_FONT or MEDIA .. "SchibstedGrotesk-Regular.ttf"
local BOLD = LOCAL_FONT and STANDARD_TEXT_FONT or MEDIA .. "SchibstedGrotesk-SemiBold.ttf"
local HEAD = LOCAL_FONT and STANDARD_TEXT_FONT or MEDIA .. "JALSerif-SemiBold.ttf"


local function tint(t, c, a) t:SetVertexColor(c[1], c[2], c[3], a or c[4] or 1) end
local function art(f, name, layer, sub)
  local t = f:CreateTexture(nil, layer or "ARTWORK", nil, sub)
  t:SetTexture(MEDIA .. name)
  return t
end
-- a shape that keeps its corners at any size
local function shape(f, name, c, layer, margin, sub)
  local t = art(f, name, layer or "BACKGROUND", sub)
  t:SetAllPoints()
  if t.SetTextureSliceMargins then t:SetTextureSliceMargins(margin or 16, margin or 16, margin or 16, margin or 16) end
  tint(t, c)
  return t
end
-- the fonts, in use from login on: a font file that is first read when the window opens can leave text out
local loaded, strings = {}, {}
for i, file in ipairs({ REG, BOLD, HEAD }) do
  loaded[i] = CreateFont("WindwardUIFont" .. i)
  loaded[i]:SetFont(file, 14, "")
end
local function text(f, size, c, s, bold)
  local fs = f:CreateFontString(nil, "OVERLAY")
  if not fs:SetFont(bold == "head" and HEAD or bold and BOLD or REG, size, "") then fs:SetFont(STANDARD_TEXT_FONT, size, "") end
  fs:SetTextColor(c[1], c[2], c[3])
  fs:SetShadowColor(0, 0.04, 0.03, 0.75) -- whatever is behind the glass
  fs:SetShadowOffset(1, -1)
  fs:SetJustifyH("LEFT")
  strings[#strings + 1] = fs
  if s then fs:SetText(s) end
  return fs
end
local function rule(f, c)
  local t = f:CreateTexture(nil, "ARTWORK")
  t:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
  t:SetHeight(1)
  return t
end
local function card(parent, w, h)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(w, h)
  f.bg = shape(f, "round", C.card)
  f.line = shape(f, "line", C.line, "BORDER")
  return f
end
local function button(parent, label, w, icon, onClick, strong)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, 38)
  local rest = strong and C.deep or C.card
  local bg = shape(b, "round", rest)
  local edge = { C.line[1], C.line[2], C.line[3], 0.26 } -- something to press has an edge
  b.line = shape(b, "line", strong and C.leaf or edge, "BORDER")
  local fs = text(b, 14, strong and C.ink or C.text, label, true)
  b.label = fs
  if icon then
    local i = art(b, icon)
    i:SetSize(17, 17)
    fs:SetPoint("CENTER", 12, 0)
    i:SetPoint("RIGHT", fs, "LEFT", -8, 0)
    tint(i, strong and C.ink or C.leaf)
  else
    fs:SetPoint("CENTER")
  end
  b:SetScript("OnEnter", function() tint(bg, strong and C.lift or C.hover) end)
  b:SetScript("OnLeave", function() tint(bg, rest) end)
  b:SetScript("OnMouseDown", function() fs:SetAlpha(0.7) end)
  b:SetScript("OnMouseUp", function() fs:SetAlpha(1) end)
  b:SetScript("OnClick", onClick)
  function b:Act() onClick(self) end
  function b:Step() end
  function b:Mark(on) tint(self.line, on and C.gold or strong and C.leaf or edge) end
  return b
end


-- a pane of glass: the world behind it, a little green, light along its rim and, on a large one, across it
local function glass(f, large)
  local bg = shape(f, "round", C.bg)
  local rim = shape(f, "glass", { 0.88, 1, 0.95, large and 0.75 or 0.6 }, "BORDER", large and 40 or 26)
  local sheen
  if large then
    sheen = art(f, "sheen", "BACKGROUND", 1)
    sheen:SetPoint("TOPLEFT", 4, -4)
    sheen:SetPoint("BOTTOMRIGHT", -4, 4)
    sheen:SetAlpha(0.15)
  end
  return bg, rim, sheen
end
-- the mouse is on it: solid, to be read at leisure; glass again when the mouse is gone
local function solidify(f, bg)
  local at, wait = 0, 0.4
  f:HookScript("OnUpdate", function(self, dt)
    -- not while it fades in: the fade would leave the ground as it was before
    wait = wait - dt
    if wait > 0 then return end
    local to = self:IsMouseOver() and 1 or 0
    if at == to then return end
    at = to > at and math.min(to, at + dt * 7) or math.max(to, at - dt * 4)
    if type(bg) == "function" then bg(at) else tint(bg, C.bg, C.bg[4] + (1 - C.bg[4]) * at) end
  end)
  f:HookScript("OnHide", function()
    at, wait = 0, 0.4
    if type(bg) == "function" then bg(0) else tint(bg, C.bg) end
  end)
end

-- What appears in the world while playing (prompts, pop-ups, marks at the bars) looks like the game: the edge and ground of
-- its tooltips, its typeface and its buttons. Returns what makes the ground more solid (0 to 1).
local function native(f)
  local b = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
  b:SetAllPoints()
  b:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
  local function ground(k)
    if b.SetBackdropColor then b:SetBackdropColor(C.ground[1], C.ground[2], C.ground[3], C.ground[4] + (1 - C.ground[4]) * k) end
  end
  if b.SetBackdrop then
    b:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true,
      tileSize = 16, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
    b:SetBackdropBorderColor(C.bronze[1], C.bronze[2], C.bronze[3], 1)
  end
  ground(0)
  return ground
end
-- the typeface the game uses for its own text, with what the player made of it
local function gameFont(fs, size)
  local file = GameFontNormal and GameFontNormal:GetFont() or STANDARD_TEXT_FONT
  if not fs:SetFont(file, size, "") then fs:SetFont(STANDARD_TEXT_FONT, size, "") end
end
local function gameText(f, size, c, s)
  local fs = f:CreateFontString(nil, "OVERLAY")
  gameFont(fs, size)
  fs:SetTextColor(c[1], c[2], c[3])
  fs:SetShadowColor(0, 0, 0, 1)
  fs:SetShadowOffset(1, -1)
  fs:SetJustifyH("LEFT")
  if s then fs:SetText(s) end
  return fs
end
-- one of the game's own buttons, with what the controller needs
local function gameButton(parent, label, w, onClick)
  local ok, b = pcall(CreateFrame, "Button", nil, parent, "UIPanelButtonTemplate")
  if not ok or not b then return button(parent, label, w, nil, onClick) end
  b:SetSize(w, 28)
  b:SetText(label)
  b:SetScript("OnClick", onClick)
  function b:Act() onClick(self) end
  function b:Step() end
  function b:Mark(on) if on then self:LockHighlight() else self:UnlockHighlight() end end
  return b
end
-- Shown and hidden with a quick fade, never at once (Stage.lua's speeds): for WindwardUI's own frames, which set how
-- visible they are themselves.
local fading, fader = {}, nil
local function fadeShown(f, on)
  local to = on and 1 or 0
  if not on and not f:IsShown() then f.fadeTo = 0 return end
  if f.fadeTo == to and (not on or f:IsShown()) then return end
  if on and not f:IsShown() then
    f.fadeAt = 0
    f:SetAlpha(0)
    f:Show()
  end
  f.fadeTo, f.fadeAt = to, f.fadeAt or 1
  fading[f] = true
  if not fader then
    fader = CreateFrame("Frame")
    fader:SetScript("OnUpdate", function(self, dt)
      for g in pairs(fading) do
        local a = g.fadeTo > g.fadeAt and math.min(1, g.fadeAt + dt / 0.14) or math.max(0, g.fadeAt - dt / 0.09)
        g.fadeAt = a
        g:SetAlpha(a)
        if a == g.fadeTo then
          fading[g] = nil
          if a == 0 then g:Hide() end
        end
      end
      if not next(fading) then self:Hide() end
    end)
  end
  fader:Show()
end
local T = ns.theme
T.fadeShown = fadeShown
T.REG, T.BOLD, T.HEAD, T.strings = REG, BOLD, HEAD, strings
T.tint, T.art, T.shape, T.text, T.rule, T.card, T.button, T.glass, T.solidify = tint, art, shape, text, rule, card, button, glass, solidify
T.native, T.gameFont, T.gameText, T.gameButton = native, gameFont, gameText, gameButton
