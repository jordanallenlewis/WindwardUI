-- The options window: /windward, a key binding, the addon compartment, the game menu or Options > AddOns.
-- Mouse or controller.
local ADDON, ns = ...
local livePad = ns.livePad
local W, H, SIDE, PADX, TOP = 1040, 700, 224, 30, 92
local CW = W - SIDE - PADX * 2 -- width of a page
local MEDIA = "Interface\\AddOns\\WindwardUI\\Media\\"
local VERSION = C_AddOns.GetAddOnMetadata(ADDON, "Version") or ""
local GITHUB, CURSE = "https://github.com/jordanallenlewis/WindwardUI", "https://www.curseforge.com/wow/addons/windwardui"
local C = {
  bg = { 0.035, 0.090, 0.082 }, side = { 0.024, 0.063, 0.058 }, card = { 0.066, 0.140, 0.128 }, hover = { 0.090, 0.184, 0.168 },
  line = { 0.125, 0.235, 0.212 }, leaf = { 0.486, 0.949, 0.604 }, deep = { 0.122, 0.722, 0.455 }, gold = { 1, 0.788, 0.290 },
  text = { 0.945, 0.984, 0.965 }, dim = { 0.604, 0.714, 0.675 }, off = { 0.190, 0.285, 0.265 }, ink = { 0.024, 0.063, 0.058 },
}
local LOCAL_FONT = ({ ruRU = true, zhCN = true, zhTW = true, koKR = true })[GetLocale()]
local REG = LOCAL_FONT and STANDARD_TEXT_FONT or MEDIA .. "SchibstedGrotesk-Regular.ttf"
local BOLD = LOCAL_FONT and STANDARD_TEXT_FONT or MEDIA .. "SchibstedGrotesk-SemiBold.ttf"
local HEAD = LOCAL_FONT and STANDARD_TEXT_FONT or MEDIA .. "JALSerif-SemiBold.ttf"

local win, pages, byName, current, focusAt, dirty
local shown = {} -- what the pages refresh from

-------------------------------------------------------------------------------
-- Parts
-------------------------------------------------------------------------------
local function tint(t, c, a) t:SetVertexColor(c[1], c[2], c[3], a or 1) end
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
  fs:SetJustifyH("LEFT")
  strings[#strings + 1] = fs
  if s then fs:SetText(s) end
  return fs
end
local function rule(f, c)
  local t = f:CreateTexture(nil, "ARTWORK")
  t:SetColorTexture(c[1], c[2], c[3], 1)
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
  b.line = shape(b, "line", strong and C.leaf or C.line, "BORDER")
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
  b:SetScript("OnEnter", function() tint(bg, strong and C.leaf or C.hover) end)
  b:SetScript("OnLeave", function() tint(bg, rest) end)
  b:SetScript("OnMouseDown", function() fs:SetAlpha(0.7) end)
  b:SetScript("OnMouseUp", function() fs:SetAlpha(1) end)
  b:SetScript("OnClick", onClick)
  function b:Act() onClick(self) end
  function b:Step() end
  function b:Mark(on) tint(self.line, on and C.gold or strong and C.leaf or C.line) end
  return b
end

local function markDirty()
  dirty = true
  if win then win.bar:Show(); win.barText:SetText(livePad() and "Reload to finish this change. Press X." or "Reload to finish this change.") end
end

-- The window fits itself to the screen: larger with a controller, as a TV is read from a distance and a handheld is
-- small. On top of that the player's own size, kept per screen, never past the edges.
local function windowSize() return ns.number(ns.screen().window, 50, 200, 100) end
local function fitWindow()
  local w, h = UIParent:GetWidth(), UIParent:GetHeight()
  local auto = math.min(w * 0.94 / W, h * 0.92 / H, livePad() and 1.4 or 1.1)
  win:SetScale(math.min(auto * windowSize() / 100, w * 0.99 / W, h * 0.98 / H))
  win:ClearAllPoints()
  win:SetPoint("CENTER")
end
local function setWindow(v)
  v = math.max(50, math.min(200, v))
  ns.screen().window = v ~= 100 and v or nil
  fitWindow()
  if win.sizeText then win.sizeText:SetText(v .. "%") end
end

-- text to copy: addons cannot open a web page or write the clipboard
local copyBox
local function copy(title, s)
  if not copyBox then
    local f = CreateFrame("Frame", nil, win)
    copyBox = f
    f:SetAllPoints()
    f:SetFrameLevel(win:GetFrameLevel() + 60)
    f:EnableMouse(true)
    shape(f, "round", C.ink, "BACKGROUND"):SetAlpha(0.8)
    local c = card(f, 560, 250)
    c:SetPoint("CENTER")
    f.title = text(c, 20, C.text, "", "head")
    f.title:SetPoint("TOPLEFT", 22, -20)
    text(c, 13, C.dim, IsMacClient() and "Press Cmd+C to copy." or "Press Ctrl+C to copy."):SetPoint("TOPLEFT", 22, -46)
    local sf = CreateFrame("ScrollFrame", nil, c)
    sf:SetPoint("TOPLEFT", 22, -74); sf:SetPoint("BOTTOMRIGHT", -22, 70)
    local field = CreateFrame("Frame", nil, c)
    field:SetPoint("TOPLEFT", sf, -8, 8); field:SetPoint("BOTTOMRIGHT", sf, 8, -8)
    shape(field, "round", C.side)
    sf:SetFrameLevel(field:GetFrameLevel() + 2)
    local e = CreateFrame("EditBox", nil, sf)
    f.edit = e
    e:SetMultiLine(true)
    e:SetAutoFocus(false)
    e:SetFont(STANDARD_TEXT_FONT, 13, "")
    e:SetWidth(516)
    sf:SetScrollChild(e)
    e:SetScript("OnEscapePressed", function() f:Hide() end)
    e:SetScript("OnTextChanged", function(self, user) if user then self:SetText(f.text); self:HighlightText() end end)
    e:SetScript("OnKeyDown", function(_, k)
      if k == "C" and (IsControlKeyDown() or IsMetaKeyDown()) then C_Timer.After(0.1, function() f:Hide() end) end
    end)
    button(c, "Close", 110, nil, function() f:Hide() end):SetPoint("BOTTOMRIGHT", -22, 18)
  end
  copyBox.title:SetText(title)
  copyBox.text = s
  copyBox:Show()
  copyBox.edit:SetText(s)
  copyBox.edit:SetFocus()
  copyBox.edit:HighlightText()
end

-------------------------------------------------------------------------------
-- The picture of the screen, from the same arithmetic that places the elements
-------------------------------------------------------------------------------
local SHORT = {
  xp = "XP", rep = "Rep", ring = "Abilities", chat = "Chat", dm1 = "Meter", dm2 = "Meter", buffs = "Buffs", debuffs = "Debuffs",
  boss = "Boss", group = "Raid", party = "Party", tip = "Tooltip", errors = "Errors", rolls = "Loot", speech = "Speech", focus = "Focus",
  tot = "ToT", queue = "Queue", mm = "Map", arrow = "Arrow", compass = "Compass", quest = "Quests",
}
local preview
local function drawPreview()
  if not preview or not preview:IsVisible() or not ns.preview then return end
  for _, b in ipairs(preview.boxes) do b:Hide() end
  local ok, out, obs, s, sw, sh = pcall(ns.preview)
  if not ok or not out then ns.plog("preview ERR " .. tostring(out)) return end
  local k = math.min(preview.maxW / sw, preview.maxH / sh)
  preview:SetSize(sw * k, sh * k)
  local n, arranged = 0, 0
  local function box(x, y, w, h, c, label)
    if not x or w < 4 or h < 4 then return end
    local l, r = math.max(0, x), math.min(sw, x + w)
    local lo, hi = math.max(0, y), math.min(sh, y + h)
    if r - l < 2 or hi - lo < 2 then return end
    n = n + 1
    local b = preview.boxes[n]
    if not b then
      b = CreateFrame("Frame", nil, preview)
      b.bg = b:CreateTexture(nil, "ARTWORK"); b.bg:SetAllPoints()
      b.top = b:CreateTexture(nil, "OVERLAY"); b.top:SetPoint("TOPLEFT"); b.top:SetPoint("TOPRIGHT"); b.top:SetHeight(2)
      b.fs = text(b, 11, C.text)
      b.fs:SetPoint("CENTER")
      preview.boxes[n] = b
    end
    b:ClearAllPoints()
    b:SetPoint("BOTTOMLEFT", l * k, lo * k)
    b:SetSize((r - l) * k, (hi - lo) * k)
    b.bg:SetColorTexture(c[1], c[2], c[3], 0.28)
    b.top:SetColorTexture(c[1], c[2], c[3], 0.95)
    b.fs:SetText(label or "")
    b.fs:SetShown((hi - lo) * k > 13 and b.fs:GetStringWidth() < (r - l) * k - 2)
    b:Show()
  end
  for _, o in ipairs(obs) do box(o[1], o[2], o[3], o[4], C.dim) end
  if s.mm and not out.mm then box(s.mm[1], s.mm[2], s.mm[3], s.mm[4], C.dim, "Map") end
  if s.quest and not out.quest then box(s.quest[1], s.quest[2], s.quest[3], s.quest[4], C.dim, "Quests") end
  if s.chatAt then box(s.chatAt[1], s.chatAt[2], s.chatAt[3], s.chatAt[4], C.dim, "Chat") end
  if s.cluster then box(s.cluster[1], s.cluster[2] + out.clusterDy, s.cluster[3], s.cluster[4], C.deep) end
  for key, u in pairs(s.units) do box(u[1], u[2] + out.unitDy, u[3], u[4], C.gold, key == "target" and "Target" or "Player") end
  for key, r in pairs(out) do
    -- of elements that share a place, the one in use
    local skip = key == "party" and out.group or not s.dmShown and (key == "dm1" or key == "dm2")
    if type(r) == "table" and SHORT[key] then
      arranged = arranged + 1
      local x, y, w, h = r[1], r[2], r[3], r[4]
      if key == "ring" and s.ring then x, y, w, h = sw / 2 - s.ring.half, y + s.ring.low, s.ring.half * 2, s.ring.high - s.ring.low end
      if key == "buffs" and s.auraMiddle then y, h = y + h / 3, h * 2 / 3 end
      for _, b in ipairs(out.bars or {}) do -- as many rows as there are
        if b[6] == key then
          y, h = b[2] - b[5], b[5]
          skip = skip or h < 1
        end
      end
      if not skip then box(x, y, w, h, C.leaf, SHORT[key]) end
    end
  end
  if shown.status then shown.status(arranged) end
end
local redrawPending
local function arrange(why)
  if redrawPending then return end
  redrawPending = true
  C_Timer.After(0.15, function()
    redrawPending = nil
    if ns.applyLayout then pcall(ns.applyLayout, why) end
    drawPreview()
  end)
end

-------------------------------------------------------------------------------
-- Rows. Each has :Act(), :Step(d) and :Mark(on) for the controller.
-------------------------------------------------------------------------------
local function row(page, h, title, note, x, w)
  local r = CreateFrame("Button", nil, page)
  r:SetHeight(h)
  r:SetPoint("TOPLEFT", x or 0, -page.y)
  r:SetWidth(w or CW)
  local bg = shape(r, "round", C.card)
  local edge = shape(r, "line", C.line, "BORDER")
  local t = text(r, 15, C.text, title, true)
  if note then
    t:SetPoint("TOPLEFT", 18, -13)
    local d = text(r, 13, C.dim, note)
    d:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -5)
    d:SetPoint("RIGHT", r, "RIGHT", -90, 0)
    d:SetWordWrap(false)
    r.note = d
  else
    t:SetPoint("LEFT", 18, 0)
  end
  r.title, r.page, r.name = t, page, title
  function r:Mark(on) tint(edge, on and C.gold or C.line); self.marked = on end
  function r:Flash()
    tint(edge, C.leaf)
    C_Timer.After(1.6, function() self:Mark(self.marked) end)
  end
  r:SetScript("OnEnter", function() tint(bg, C.hover) end)
  r:SetScript("OnLeave", function() tint(bg, C.card) end)
  function r:Act() end
  function r:Step() end
  page.rows[#page.rows + 1] = r
  return r
end
local ROW = 66
local function toggle(page, title, note, get, set, x, w, h)
  local r = row(page, h or ROW, title, note, x, w)
  local track = art(r, "pill")
  track:SetSize(46, 23); track:SetPoint("RIGHT", -18, 0)
  local knob = art(r, "knob", "OVERLAY")
  knob:SetSize(17, 17)
  local at
  local function draw()
    tint(track, { C.off[1] + (C.deep[1] - C.off[1]) * at, C.off[2] + (C.deep[2] - C.off[2]) * at, C.off[3] + (C.deep[3] - C.off[3]) * at })
    tint(knob, at > 0.5 and C.text or C.dim)
    knob:SetPoint("LEFT", track, "LEFT", 3 + 23 * at, 0)
  end
  local function slide(_, e)
    local to = get() and 1 or 0
    at = to > at and math.min(to, at + e * 8) or math.max(to, at - e * 8)
    draw()
    if at == to then r:SetScript("OnUpdate", nil) end
  end
  function r:Refresh() at = get() and 1 or 0; draw() end
  function r:Act() set(not get()); self:SetScript("OnUpdate", slide) end
  function r:Step(d) if (d > 0) ~= (get() and true or false) then self:Act() end end
  r:SetScript("OnClick", function(self)
    self:Act()
    PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
  end)
  if not x or x > 0 then page.y = page.y + (h or ROW) + 10 end
  return r
end
local function slider(page, title, note, lo, hi, step, unit, get, set, h)
  local r = row(page, h or ROW, title, not h and note or nil)
  if r.note then r.note:SetPoint("RIGHT", r, "RIGHT", -300, 0) end
  local value = text(r, 15, C.leaf, "", true)
  value:SetPoint("RIGHT", -18, 0)
  value:SetWidth(56); value:SetJustifyH("RIGHT")
  local s = CreateFrame("Slider", nil, r)
  s:SetOrientation("HORIZONTAL")
  s:SetSize(190, 26)
  s:SetPoint("RIGHT", value, "LEFT", -10, 0)
  local bar = s:CreateTexture(nil, "BACKGROUND")
  bar:SetHeight(4); bar:SetPoint("LEFT"); bar:SetPoint("RIGHT")
  bar:SetColorTexture(unpack(C.off))
  local thumb = art(s, "knob", "OVERLAY")
  thumb:SetSize(18, 18)
  tint(thumb, C.text)
  s:SetThumbTexture(thumb)
  local done = s:CreateTexture(nil, "ARTWORK")
  done:SetHeight(4); done:SetPoint("LEFT"); done:SetPoint("RIGHT", thumb, "CENTER")
  done:SetColorTexture(unpack(C.deep))
  s:SetMinMaxValues(lo, hi)
  s:SetValueStep(step)
  s:SetObeyStepOnDrag(true)
  function r:Refresh() s:SetValue(get()); value:SetText(get() .. unit) end
  s:SetScript("OnValueChanged", function(_, v, byUser)
    if not byUser then return end
    v = math.floor(v / step + 0.5) * step
    value:SetText(v .. unit)
    if v ~= get() then set(v) end
  end)
  function r:Step(d)
    local v = math.max(lo, math.min(hi, get() + d * step))
    if v ~= get() then set(v); self:Refresh() end
  end
  r:EnableMouseWheel(true)
  r:SetScript("OnMouseWheel", function(self, d) self:Step(d) end)
  page.y = page.y + (h and h + 8 or ROW + 10)
  return r
end
local function opt(page, key, title, note, live, h)
  return toggle(page, title, note, function() return ns.on(key) end, function(v)
    ns.set(key, v)
    if live and (v or key ~= "layout") then arrange("menu") else markDirty() end
  end, nil, nil, h)
end
local function label(page, s)
  local t = text(page, 12, C.dim, s:upper(), true)
  t:SetPoint("TOPLEFT", 2, -page.y - 4)
  page.y = page.y + 26
end

local function newPage(name, icon, sub)
  local p = CreateFrame("Frame", nil, win)
  p:SetPoint("TOPLEFT", SIDE + PADX, -TOP)
  p:SetSize(CW, H - TOP - 20)
  p.rows, p.name, p.icon, p.sub, p.y = {}, name, icon, sub, 0
  p:Hide()
  pages[#pages + 1] = p
  byName[name:lower()] = #pages
  return p
end

-------------------------------------------------------------------------------
-- Pages
-------------------------------------------------------------------------------
local function pageHome()
  local p = newPage("Home", "home", "Change screens, not settings.")
  -- banner
  local b = card(p, CW, 128)
  b:SetPoint("TOPLEFT")
  if b.bg.SetGradient and CreateColor then
    b.bg:SetGradient("HORIZONTAL", CreateColor(0.05, 0.20, 0.16, 1), CreateColor(0.075, 0.36, 0.25, 1))
  end
  local wind = art(b, "wind", "ARTWORK", 0)
  wind:SetSize(470, 118); wind:SetPoint("RIGHT", -8, 0); tint(wind, C.leaf, 0.30)
  local leaf = art(b, "leaf", "ARTWORK", 2)
  leaf:SetSize(118, 118); leaf:SetPoint("LEFT", 12, 0)
  local t = text(b, 34, C.text, "Windward|cff7cf29aUI|r", "head")
  t:SetPoint("TOPLEFT", leaf, "TOPRIGHT", 12, -26)
  local st = text(b, 14, C.text)
  st:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -8)
  -- status
  local cards = {}
  for i, c in ipairs({ { "screens", "Screen" }, { "controller", "Device" }, { "layout", "Layout" } }) do
    local f = card(p, (CW - 24) / 3, 70)
    f:SetPoint("TOPLEFT", (i - 1) * ((CW - 24) / 3 + 12), -140)
    local ic = art(f, c[1])
    ic:SetSize(28, 28); ic:SetPoint("LEFT", 18, 0); tint(ic, C.leaf)
    text(f, 12, C.dim, c[2]):SetPoint("TOPLEFT", 60, -15)
    f.value = text(f, 16, C.text, "", true)
    f.value:SetPoint("TOPLEFT", 60, -33)
    cards[i] = f
  end
  -- picture
  preview = CreateFrame("Frame", nil, p)
  preview.maxW, preview.maxH, preview.boxes = CW - 212, p:GetHeight() - 226, {}
  preview:SetPoint("TOPLEFT", 0, -222)
  preview:SetSize(preview.maxH * 1.6, preview.maxH)
  local pbg = preview:CreateTexture(nil, "BACKGROUND")
  pbg:SetAllPoints(); pbg:SetColorTexture(unpack(C.side))
  local frame = CreateFrame("Frame", nil, preview)
  frame:SetPoint("TOPLEFT", -3, 3); frame:SetPoint("BOTTOMRIGHT", 3, -3)
  shape(frame, "line", C.line, "BORDER")
  local function key(c, s, n)
    local k = art(p, "knob")
    k:SetSize(12, 12); k:SetPoint("TOPRIGHT", -178, -226 - n * 24); tint(k, c)
    text(p, 13, C.dim, s):SetPoint("LEFT", k, "RIGHT", 8, 0)
  end
  key(C.leaf, "Arranged", 0); key(C.deep, "Cooldown bars", 1); key(C.gold, "Player and target", 2); key(C.dim, "Left alone", 3)
  local a = button(p, "Arrange now", 190, "reload", function() arrange("menu") end, true)
  a:SetPoint("TOPRIGHT", 0, -334)
  local s = button(p, "Screens", 190, "screens", function() ns.ToggleMenu("screens") end)
  s:SetPoint("TOPRIGHT", 0, -380)
  local n = button(p, "What's new", 190, "news", function() ns.ToggleMenu("what's new") end)
  n:SetPoint("TOPRIGHT", 0, -426)
  local r = button(p, "Bug report", 190, "bug", function() shown.report() end)
  r:SetPoint("TOPRIGHT", 0, -472)
  for _, x in ipairs({ a, s, n, r }) do p.rows[#p.rows + 1] = x end
  shown.status = function(count)
    local pw, ph = GetPhysicalScreenSize()
    cards[1].value:SetText(("%d x %d  |cff9ab6ac%s|r"):format(pw, ph, ns.shape(ns.screenKey())))
    cards[2].value:SetText(livePad() and "Controller" or "Keyboard, mouse")
    cards[3].value:SetText(ns.on("layout") and count .. " arranged" or "Off")
    st:SetText(ns.on("layout") and (ns.keptLayout and "Your layout is kept from before the update. Arrange now uses the new one." or "Your interface fits this screen.") or "Arranging is off. Turn it on under Layout.")
  end
  p.onShow = function() shown.status(0); C_Timer.After(0, drawPreview) end
end

local function pageLayout()
  local p = newPage("Layout", "layout", "Every element gets a free place on the screen you are playing on.")
  opt(p, "layout", "Arrange the interface", "Positions come from this screen's size and shape.", true)
  opt(p, "room", "Make room for windows", "What an open window would cover steps out of sight until it closes.", true)
  label(p, "On this screen")
  local pending
  slider(p, "Interface size", "How large everything is.", 40, 115, 1, "%",
    function() return pending or math.floor(UIParent:GetScale() * 100 + 0.5) end, function(v)
      pending = v
      C_Timer.After(0.6, function()
        if pending ~= v then return end -- still being moved
        pending = nil
        ns.setSize(v / 100)
        arrange("size")
      end)
    end)
  slider(p, "Screen margin", "Raise it on a TV that cuts off the edges.", 0, 120, 5, "", ns.margin,
    function(v) ns.setMargin(v); arrange("margin") end)
  local want
  slider(p, "Window size", "This window. 100% fits itself to the screen.", 50, 200, 5, "%", function() return want or windowSize() end, function(v)
    want = v
    C_Timer.After(0.5, function()
      if want ~= v then return end
      want = nil
      setWindow(v)
    end)
  end)
  label(p, "Extras, off until you turn them on")
  opt(p, "xptop", "XP bar on the top edge", "Better Forever XP's, or EllesmereUI's.", true)
  opt(p, "rest", "Rest in inns and cities", "Buffs and what is for a fight fade away while nothing is going on.", true)
  opt(p, "wide", "Comfortable view on very wide screens", "Nothing in the far corners of a 32:9 screen.", true)
end

local function pageScreens()
  local p = newPage("Screens", "screens", "Each resolution is remembered: your monitor, a TV, every device you stream to.")
  local rows = {}
  for i = 1, 7 do
    local r = row(p, 62, "", "")
    r.name = nil
    r.note:SetPoint("RIGHT", r, "RIGHT", -220, 0)
    local forget = button(r, "Forget", 92, nil, function() r:Alt() end)
    forget:SetPoint("RIGHT", -12, 0)
    local use = button(r, "Copy here", 104, nil, function() r:Act() end)
    use:SetPoint("RIGHT", forget, "LEFT", -8, 0)
    r.forget, r.use = forget, use
    function r:Act()
      if not self.key or self.key == ns.screenKey() then return end
      local from, to = ns.screens()[self.key], ns.screen()
      to.margin = from.margin
      if from.scale then ns.setSize(from.scale) end
      arrange("copy")
      p.onShow()
    end
    function r:Alt()
      if not self.key or self.key == ns.screenKey() then return end
      if not self.sure then
        self.sure = true
        self.forget.label:SetText("Sure?")
        return
      end
      ns.screens()[self.key] = nil
      p.onShow()
    end
    p.y = p.y + 70
    rows[i] = r
  end
  p.padHint = "A copy here   Y forget"
  local help = card(p, CW, 148)
  local hi = art(help, "screens")
  hi:SetSize(30, 30); hi:SetPoint("TOPLEFT", 20, -22); tint(hi, C.leaf)
  text(help, 18, C.text, "Streaming from one PC", "head"):SetPoint("TOPLEFT", 66, -20)
  local ht = text(help, 14, C.dim, "In Moonlight, choose the native resolution of each device and let the host change the display to it. "
    .. "The game then takes that resolution, and WindwardUI takes up the layout, size and margin it keeps for it. "
    .. "A device seen for the first time is arranged at once and added to this list.")
  ht:SetPoint("TOPLEFT", 66, -48)
  ht:SetWidth(CW - 92)
  ht:SetSpacing(4)
  p.onShow = function()
    local list, here = {}, ns.screenKey()
    ns.screen()
    for k in pairs(ns.screens()) do list[#list + 1] = k end
    table.sort(list, function(a, b)
      if (a == here) ~= (b == here) then return a == here end
      local x, y = ns.screens()[a].seen or "", ns.screens()[b].seen or ""
      if x ~= y then return x > y end
      return a < b
    end)
    help:ClearAllPoints()
    help:SetPoint("TOPLEFT", 0, -70 * math.min(#list, #rows) - 2)
    help:SetShown(#list < 6)
    for i, r in ipairs(rows) do
      local k = list[i]
      r.key, r.sure = k, nil
      r.forget.label:SetText("Forget")
      r:SetShown(k ~= nil)
      p.rows[i] = k and r or nil
      if k then
        local s, w, h = ns.screens()[k], k:match("(%d+)x(%d+)")
        local l, t = s.layouts or {}, {}
        t[1] = k == here and "This screen" or "Last used " .. (s.seen or "")
        t[2] = "margin " .. (s.margin or 20)
        if s.scale then t[#t + 1] = ("size %d%%"):format(s.scale * 100 + 0.5) end
        if l.kbm then t[#t + 1] = "keyboard" end
        if l.pad then t[#t + 1] = "controller" end
        r.title:SetText(("%s x %s  |cff9ab6ac%s|r"):format(w, h, ns.shape(k)))
        r.title:SetTextColor(unpack(k == here and C.leaf or C.text))
        r.note:SetText(table.concat(t, "  \194\183  "))
        r.forget:SetShown(k ~= here); r.use:SetShown(k ~= here)
      end
    end
  end
end

local ELEMENTS = {
  { "buffs", "Buffs" }, { "debuffs", "Debuffs" }, { "boss", "Boss frames" }, { "tot", "Target of target" }, { "focus", "Focus frame" },
  { "group", "Raid frames" }, { "party", "Party frames" }, { "dm1", "Damage meter 1" }, { "dm2", "Damage meter 2" }, { "tip", "Tooltip" },
  { "mm", "Minimap" }, { "errors", "Error text" }, { "alerts", "Alerts" }, { "chat", "Chat" }, { "speech", "Spoken panel" }, { "queue", "Queue status" },
  { "arrow", "Shortest Path arrow" }, { "compass", "Shortest Path compass" }, { "durability", "Durability" }, { "ring", "Ability ring" }, { "rolls", "Loot rolls" },
}
local function pageElements()
  local p = newPage("Elements", "elements", "Switch one off to place it yourself. The rest is arranged around it.")
  local list, w = {}, (CW - 12) / 2
  for _, e in ipairs(ELEMENTS) do if ns.hasElement and ns.hasElement(e[1]) then list[#list + 1] = e end end
  for i, e in ipairs(list) do
    local key = "el_" .. e[1]
    toggle(p, e[2], nil, function() return ns.on(key) ~= false end, function(v)
      ns.set(key, v)
      if v then arrange("menu") else markDirty() end
    end, i % 2 == 1 and 0 or w + 12, w, 46)
  end
  p.columns = 2
end

local function pagePad()
  local p = newPage("Controller", "controller", "Extras for playing with a controller. Off until you turn them on.")
  local RH = 54
  opt(p, "focus", "Only the focused quest", "In the game's controller interface. The quest list is hidden; the focused quest stays on the right.", nil, RH)
  opt(p, "map", "Map button opens the full map", "With a cursor. Press again to close it.", nil, RH)
  opt(p, "route", "Shortest Path's route on OpenMap's full map", "Needs both addons.", true, RH)
  opt(p, "prompt", "Show the button to press", "X, or the interact key, over whoever it is for; what LB + RB does while held.", true, RH)
  opt(p, "windows", "Larger shop, bank and bag windows", "The game's own windows, easier to read and reach.", true, RH)
  local bags = ns.padBags()
  local r = toggle(p, "Baganator's bags, with the controller only", bags and "On with the controller interface, off with the keyboard." or "Not installed. It is on CurseForge: Baganator.",
    function() return bags and ns.on("padbags") end, function(v) if bags then ns.setPadBags(v); markDirty() end end, nil, nil, RH)
  if not bags then r.title:SetTextColor(unpack(C.dim)) end
  opt(p, "sheathe", "Hold X to sheathe or draw the weapon", "Out of combat. X keeps its use when pressed.", true, RH)
  opt(p, "chatkey", "Hold B to hide or show the chat", "B keeps its use when pressed. With a keyboard: /windward hide, or a key of your choice.", true, RH)
  opt(p, "autopad", "Follow the device in use", "A controller button, or W A S D, switches. Reloads, never in combat.", nil, RH)
end

-- a row with a value to step through, or to pick from a list
local picker
local function pick(owner, list, current, set)
  if not picker then
    picker = card(win, 300, 10)
    picker:SetFrameLevel(win:GetFrameLevel() + 50)
    picker:EnableMouse(true)
    picker:EnableMouseWheel(true)
    tint(picker.bg, C.side)
    picker.lines = {}
    for i = 1, 11 do
      local b = CreateFrame("Button", nil, picker)
      b:SetSize(286, 32)
      b:SetPoint("TOPLEFT", 7, -7 - (i - 1) * 33)
      shape(b, "round", C.hover, "HIGHLIGHT"):SetAlpha(1)
      b.fs = text(b, 15, C.text)
      b.fs:SetPoint("LEFT", 12, 0); b.fs:SetPoint("RIGHT", -8, 0)
      b.fs:SetWordWrap(false)
      b:SetScript("OnClick", function(self) picker:Hide(); picker.set(self.i) end)
      picker.lines[i] = b
    end
    function picker:Draw()
      for i, b in ipairs(self.lines) do
        local e = self.list[i + self.at]
        b.i = i + self.at
        b:SetShown(e ~= nil)
        if e then
          if not (e.file and b.fs:SetFont(e.file, 15, "")) then b.fs:SetFont(REG, 15, "") end
          b.fs:SetText(e[1])
          if b.fs:GetStringWidth() < 1 then b.fs:SetFont(REG, 15, "") b.fs:SetText(e[1]) end -- a typeface without these letters
          b.fs:SetTextColor(unpack(b.i == self.current and C.leaf or C.text))
        end
      end
    end
    picker:SetScript("OnMouseWheel", function(self, d)
      self.at = math.max(0, math.min(math.max(0, #self.list - #self.lines), self.at - d * 3))
      self:Draw()
    end)
    win:HookScript("OnHide", function() picker:Hide() end)
  end
  if picker:IsShown() and picker.owner == owner then picker:Hide() return end
  picker.owner, picker.list, picker.current, picker.set = owner, list, current, set
  picker.at = math.max(0, math.min(current - 5, #list - #picker.lines))
  picker:SetHeight(14 + math.min(#list, #picker.lines) * 33)
  picker:ClearAllPoints()
  picker:SetPoint("TOPRIGHT", owner, "BOTTOMRIGHT", 0, -4)
  picker:Draw()
  picker:Show()
end
local FH = 56
local function choice(page, title, list, get, set)
  local r = row(page, FH, title)
  local v = text(r, 15, C.leaf, "", true)
  v:SetPoint("RIGHT", -58, 0)
  local function at()
    local l, now = list(), get()
    for i, e in ipairs(l) do if e.value == now then return i, l end end
    return 1, l
  end
  local function to(i)
    local _, l = at()
    set(l[(i - 1) % #l + 1].value)
    if page.onShow then page.onShow() end
  end
  function r:Refresh()
    local i, l = at()
    v:SetText(l[i][1])
  end
  function r:Step(d) to(at() + d) end
  function r:Act() self:Step(1) end
  for _, d in ipairs({ -1, 1 }) do
    local b = CreateFrame("Button", nil, r)
    b:SetSize(38, FH)
    b:SetPoint("RIGHT", d > 0 and -8 or -8, 0)
    if d < 0 then b:SetPoint("RIGHT", v, "LEFT", -4, 0) end
    local fs = text(b, 18, C.dim, d < 0 and "<" or ">", true)
    fs:SetPoint("CENTER")
    b:SetScript("OnEnter", function() fs:SetTextColor(unpack(C.text)) end)
    b:SetScript("OnLeave", function() fs:SetTextColor(unpack(C.dim)) end)
    b:SetScript("OnClick", function() r:Step(d) end)
  end
  r:SetScript("OnClick", function() local i, l = at(); pick(r, l, i, to) end)
  page.y = page.y + FH + 8
  return r
end

local COLORS = { false, { 1, 1, 1 }, { 1, 0.82, 0 }, { 1, 0.788, 0.29 }, { 0.486, 0.949, 0.604 }, { 0.35, 0.8, 1 }, { 0.75, 0.6, 1 }, { 1, 0.45, 0.6 },
  { 1, 0.35, 0.3 }, { 0.65, 0.65, 0.65 }, { 0.1, 0.1, 0.1 } }
local function pageFonts()
  local p = newPage("Fonts", "fonts", "The game's own text, group by group. An extra, off until you turn it on.")
  local group = "interface"
  local function apply(needsReload)
    if ns.on("fonts") then ns.applyFonts() end
    if needsReload then markDirty() end
  end
  toggle(p, "Use my fonts", "Off puts every group back to the game's own.", function() return ns.on("fonts") end, function(v)
    ns.set("fonts", v)
    ns.applyFonts()
  end)
  local function groups()
    local t = {}
    for _, g in ipairs(ns.FONT_GROUPS) do t[#t + 1] = { g[2], value = g[1] } end
    table.sort(t, function(a, b) return a[1] < b[1] end)
    return t
  end
  local files
  local function list()
    if not files then
      files = {}
      for _, f in ipairs(ns.fontList()) do files[#files + 1] = { f[1], value = f[2], file = f[2] } end
    end
    return files
  end
  local function engineText() return group == "names" or group == "plates" or group == "combat" end
  choice(p, "Text", groups, function() return group end, function(v) group = v end)
  choice(p, "Typeface", list, function() return ns.fontSet(group).file end, function(v) ns.setFont(group, "file", v); apply(engineText()) end)
  local sr = slider(p, "Size", "", 60, 180, 5, "%", function() return ns.fontSet(group).size or 100 end, function(v)
    ns.setFont(group, "size", v ~= 100 and v or nil)
    apply()
    if p.show then p.show() end
  end, FH)
  choice(p, "Outline", function()
    return { { "As in the game" }, { "None", value = "" }, { "Thin", value = "OUTLINE" }, { "Thick", value = "THICKOUTLINE" } }
  end, function() return ns.fontSet(group).flags end, function(v) ns.setFont(group, "flags", v); apply() end)
  -- color: a few to step through, or any from the game's color wheel
  local cr = row(p, FH, "Color")
  local dots = {}
  local function same(a, b) return a and b and math.abs(a[1] - b[1]) + math.abs(a[2] - b[2]) + math.abs(a[3] - b[3]) < 0.02 end
  local function set(c) ns.setFont(group, "color", c and { c[1], c[2], c[3] } or nil); apply(); p.onShow() end
  local any = button(cr, "Any", 62, nil, function()
    local c = ns.fontSet(group).color or { 1, 1, 1 }
    if not (ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow) then return end
    local before = ns.fontSet(group).color
    ColorPickerFrame:SetupColorPickerAndShow({ r = c[1], g = c[2], b = c[3],
      swatchFunc = function() local r, g, b = ColorPickerFrame:GetColorRGB(); set({ r, g, b }) end, cancelFunc = function() set(before) end })
    ColorPickerFrame:SetFrameStrata("FULLSCREEN_DIALOG")
  end)
  any:SetPoint("RIGHT", -10, 0)
  for i = #COLORS, 1, -1 do
    local b = CreateFrame("Button", nil, cr)
    b:SetSize(26, 26)
    b:SetPoint("RIGHT", any, "LEFT", -8 - (#COLORS - i) * 31, 0)
    local ring = art(b, "knob", "BACKGROUND")
    ring:SetAllPoints()
    local dot = art(b, "knob", "ARTWORK")
    dot:SetPoint("TOPLEFT", 3, -3); dot:SetPoint("BOTTOMRIGHT", -3, 3)
    tint(dot, COLORS[i] or C.card)
    if not COLORS[i] then
      local fs = text(b, 13, C.dim, "x", true)
      fs:SetPoint("CENTER", 0, 1)
    end
    b.ring = ring
    b:SetScript("OnClick", function() set(COLORS[i]) end)
    dots[i] = b
  end
  local function colorAt()
    local c = ns.fontSet(group).color
    if not c then return 1 end
    for i, x in ipairs(COLORS) do if x and same(x, c) then return i end end
  end
  function cr:Step(d) set(COLORS[((colorAt() or 1) - 1 + d) % #COLORS + 1]) end
  function cr:Act() self:Step(1) end
  p.y = p.y + FH + 8
  -- how it looks
  local f = card(p, CW, 86)
  f:SetPoint("TOPLEFT", 0, -p.y)
  local sample = text(f, 18, C.text)
  sample:SetPoint("LEFT", 20, 10); sample:SetPoint("RIGHT", -190, 10)
  sample:SetWordWrap(false)
  local note = text(f, 12, C.dim)
  note:SetPoint("BOTTOMLEFT", 20, 12)
  local back = button(f, "Reset this text", 150, nil, function()
    if WindwardUIDB.fonts then WindwardUIDB.fonts[group] = nil end
    apply(engineText())
    p.onShow()
  end)
  back:SetPoint("RIGHT", -18, 0)
  p.rows[#p.rows + 1] = back
  function p.show()
    local s = ns.fontSet(group)
    if not sample:SetFont(s.file or STANDARD_TEXT_FONT, math.min(30, 18 * (s.size or 100) / 100), s.flags or "") then
      sample:SetFont(STANDARD_TEXT_FONT, 18, "")
    end
    sample:SetText("The wind fills every sail 0123")
    sample:SetTextColor(unpack(s.color or C.text))
    note:SetText(engineText() and "The typeface here takes effect after a reload or at the next login." or "Text with a color of its own, like item quality, keeps it.")
    local at = colorAt()
    for i, b in ipairs(dots) do tint(b.ring, i == at and C.leaf or C.off) end
  end
  p.onShow = function()
    for _, r in ipairs(p.rows) do if r.Refresh then r:Refresh() end end
    p.show()
  end
  sr.page = p
end

-- a layout as one line of text
local function field(p, y)
  local e = CreateFrame("EditBox", nil, p)
  e:SetSize(CW - 200, 44)
  e:SetPoint("TOPLEFT", 20, -y)
  e:SetAutoFocus(false)
  e:SetTextInsets(16, 16, 0, 0)
  e:SetMaxLetters(2000)
  if not e:SetFont(REG, 15, "") then e:SetFont(STANDARD_TEXT_FONT, 15, "") end
  e:SetTextColor(unpack(C.text))
  shape(e, "round", C.side)
  local edge = shape(e, "line", C.line, "BORDER")
  e:SetScript("OnEditFocusGained", function(self) tint(edge, C.leaf); self:HighlightText() end)
  e:SetScript("OnEditFocusLost", function(self) tint(edge, C.line); self:HighlightText(0, 0) end)
  e:SetScript("OnEscapePressed", e.ClearFocus)
  return e
end
-- everything at once, for a first character
local LOOK = "https://www.luxthos.com/wow/forever/interface"
local function pageStarter()
  local p = newPage("Autopilot", "starter", "Turn your brain off. WindwardUI handles the interface, whatever you play on.")
  local a = card(p, CW, 112)
  a:SetPoint("TOPLEFT")
  local leaf = art(a, "leaf")
  leaf:SetSize(80, 80); leaf:SetPoint("LEFT", 16, 0)
  local head = text(a, 19, C.text, "", "head")
  head:SetPoint("TOPLEFT", 112, -22)
  local note = text(a, 13, C.dim)
  note:SetPoint("TOPLEFT", 112, -52)
  note:SetWidth(CW - 340); note:SetSpacing(3)
  local sure
  local go = button(a, "Handle everything", 190, nil, function()
    if ns.starterWaiting() then C_UI.Reload() return end
    if not sure then sure = true; p.draw() return end
    sure = nil
    if ns.starterApply() then markDirty() end
    p.draw()
  end, true)
  go:SetPoint("TOPRIGHT", -20, -20)
  local undo = button(a, "Take it back", 190, nil, function()
    if sure then sure = nil p.draw() return end
    if ns.starterUndo() then markDirty() end
    p.draw()
  end)
  undo:SetPoint("TOPRIGHT", -20, -62)
  p.rows[1], p.rows[2] = go, undo
  -- the addons that go with it
  p.y = 122
  label(p, "The addons that go with it")
  local me, half = UnitGUID("player"), (CW - 12) / 2
  local top, list = p.y, {}
  for i, ad in ipairs(ns.STARTER_ADDONS) do
    local col = (i - 1) % 2
    p.y = top + math.floor((i - 1) / 2) * 64
    local r = row(p, 56, ad[2], ad[3], col * (half + 12), half)
    r.title:SetPoint("TOPLEFT", 16, -10)
    r.note:SetPoint("RIGHT", r, "RIGHT", -104, 0)
    r.state = text(r, 13, C.dim)
    r.state:SetPoint("RIGHT", -16, 0)
    function r:Act()
      copy(ad[2], "https://www.curseforge.com/wow/addons/" .. ad[4])
    end
    r:SetScript("OnClick", r.Act)
    list[i] = r
  end
  p.y = top + math.ceil(#ns.STARTER_ADDONS / 2) * 64 + 4
  local foot = text(p, 13, C.dim, "Addons cannot install other addons. Click one for its page, or search its name in the CurseForge app.")
  foot:SetPoint("TOPLEFT", 2, -p.y)
  p.y = p.y + 26
  -- a look for EllesmereUI, by its author
  local look = card(p, CW, 92)
  look:SetPoint("TOPLEFT", 0, -p.y)
  text(look, 15, C.text, "A finished look for EllesmereUI", true):SetPoint("TOPLEFT", 18, -12)
  local ln = text(look, 13, C.dim, "Luxthos shares one for free. Copy its code from the page and paste it here.")
  ln:SetPoint("TOPLEFT", 18, -32)
  local e = field(look, 52)
  e:SetSize(CW - 340, 34); e:SetMaxLetters(0)
  e:ClearAllPoints(); e:SetPoint("TOPLEFT", 18, -52)
  local use = button(look, "Use", 120, nil, function()
    local s = strtrim(e:GetText() or "")
    if s == "" then return end
    local eui = _G.EllesmereUI
    local ok, why
    if eui and eui.ImportProfileInteractive then
      win:Hide()
      ok, why = eui.ImportProfileInteractive({ importString = s, profileName = "Luxthos UI", source = "WindwardUI" })
      if not ok then win:Show() end
    else why = "EllesmereUI is not on." end
    e:SetText(""); e:ClearFocus()
    if not ok then ln:SetText(tostring(why)); ln:SetTextColor(unpack(C.gold)) end
  end, true)
  use:SetPoint("BOTTOMRIGHT", -18, 4)
  local page = button(look, "Its page", 120, "link", function() copy("Luxthos UI", LOOK) end)
  page:SetPoint("RIGHT", use, "LEFT", -10, 0)
  p.rows[#p.rows + 1] = page
  p.rows[#p.rows + 1] = use

  p.draw = function()
    local on, miss = ns.starterOn(), #ns.starterMissing()
    if on and ns.starterWaiting() then
      head:SetText("Almost done"); note:SetText("One reload and the settings are in place.")
      go.label:SetText("Reload now")
    elseif sure then
      head:SetText("Set it all up?"); note:SetText("Changes settings of the addons below and of the game. You can take it back.")
      go.label:SetText("Yes, set it up")
    elseif on then
      head:SetText("Autopilot is on"); note:SetText(miss > 0 and "Installed one that was missing? Press again and it is set up too." or "Every addon, extra and setting is in place, and is kept so. Just play.")
      go.label:SetText("Set up again")
    else
      head:SetText("New, or just not picky?"); note:SetText("One press: every extra and the addons below, set up to work well together on any screen, controller or keyboard.")
      go.label:SetText("Handle everything")
    end
    undo.label:SetText(sure and "Not now" or "Take it back")
    local function dim() undo:SetAlpha((sure or on) and 1 or 0.4) end
    dim(); C_Timer.After(0.25, dim)
    for i, ad in ipairs(ns.STARTER_ADDONS) do
      local s, c = "On", C.leaf
      if not C_AddOns.DoesAddOnExist(ad[1]) then s, c = "Not installed", C.gold
      elseif C_AddOns.GetAddOnEnableState(ad[1], me) == 0 then s, c = ad[6] and ns.on("padbags") and "With controller" or "Off", C.dim end
      list[i].state:SetText(s); list[i].state:SetTextColor(unpack(c))
    end
  end
  p.onShow = function() sure = nil; p.draw() end
end

local function pageShare()
  local p = newPage("Share", "share", "Your layout as a code. It fits itself to the screen it is used on.")
  local a = card(p, CW, 144)
  a:SetPoint("TOPLEFT")
  text(a, 18, C.text, "Your code", "head"):SetPoint("TOPLEFT", 20, -18)
  text(a, 13, C.dim, "Margin, size, and every element you placed yourself."):SetPoint("TOPLEFT", 20, -46)
  local mine, code = field(a, 78), ""
  mine:SetScript("OnTextChanged", function(self, user) if user then self:SetText(code); self:HighlightText() end end)
  local say1 = text(a, 13, C.leaf)
  say1:SetPoint("TOPRIGHT", -20, -46)
  local sel = button(a, "Select", 140, nil, function()
    mine:SetFocus(); mine:HighlightText()
    say1:SetText(IsMacClient() and "Press Cmd+C to copy." or "Press Ctrl+C to copy.")
  end, true)
  sel:SetPoint("TOPRIGHT", -20, -81)
  local b = card(p, CW, 176)
  b:SetPoint("TOPLEFT", 0, -156)
  text(b, 18, C.text, "Use a code", "head"):SetPoint("TOPLEFT", 20, -18)
  text(b, 13, C.dim, "Paste one here. What you have now is kept, so you can go back."):SetPoint("TOPLEFT", 20, -46)
  local theirs = field(b, 78)
  local say = text(b, 14, C.dim)
  say:SetPoint("TOPLEFT", 22, -136)
  local found
  local use = button(b, "Use it", 140, nil, function()
    if not found then return end
    ns.useCode(found)
    local top = found.opt.xptop ~= nil
    theirs:SetText(""); theirs:ClearFocus()
    arrange("share")
    if top then markDirty() end
    C_Timer.After(0.5, function() p.onShow(); say:SetText("In use."); say:SetTextColor(unpack(C.leaf)) end)
  end, true)
  use:SetPoint("TOPRIGHT", -20, -81)
  theirs:SetScript("OnTextChanged", function(self)
    local s = self:GetText()
    local t, why = ns.decode(s)
    found = t
    use:SetAlpha(t and 1 or 0.4)
    if s == "" then say:SetText("")
    elseif t then
      local d = {}
      if t.margin then d[#d + 1] = "margin " .. t.margin end
      if t.size then d[#d + 1] = ("size %d%%"):format(t.size * 100 + 0.5) end
      d[#d + 1] = t.count == 0 and "every element arranged" or t.count == 1 and "1 element placed by hand" or t.count .. " elements placed by hand"
      say:SetText(table.concat(d, "  \194\183  ")); say:SetTextColor(unpack(C.leaf))
    else
      say:SetText(why == "newer" and "This code needs a newer version of WindwardUI." or why == "cut off" and "Part of this code is missing. Copy it again."
        or "This is not a WindwardUI code.")
      say:SetTextColor(unpack(C.gold))
    end
  end)
  theirs:SetScript("OnEnterPressed", function() use:Act() end)
  p.rows[1], p.rows[2] = sel, use
  p.y = 346
  local undo = row(p, ROW, "Go back", "Your layout from before the last code.")
  function undo:Act()
    if not ns.undoCode() then return end
    arrange("share"); markDirty(); C_Timer.After(0.5, p.onShow)
  end
  undo:SetScript("OnClick", undo.Act)
  p.y = p.y + ROW + 10
  local auto = row(p, ROW, "Automatic places", "Forget the places made by hand and arrange everything.")
  function auto:Act()
    WindwardUIDB.want = nil
    arrange("share"); C_Timer.After(0.5, p.onShow)
  end
  auto:SetScript("OnClick", auto.Act)
  p.onShow = function()
    local ok, c = pcall(ns.myCode)
    code = ok and c or ""
    if not ok then ns.plog("code ERR " .. tostring(c)) end
    mine:SetText(code); mine:SetCursorPosition(0)
    say1:SetText("")
    local function dim()
      use:SetAlpha(found and 1 or 0.4)
      undo:SetAlpha(type(WindwardUIDB.undo) == "table" and 1 or 0.45)
      auto:SetAlpha(ns.wants() and 1 or 0.45)
    end
    dim()
    C_Timer.After(0.25, dim) -- the window fading in would undo it
  end
end

-- addons WindwardUI knows by name: their state, and on or off from here
local COMPANIONS = {
  { "EllesmereUI", "EllesmereUI", "Unit frames, bars, chat and meters.", "ellesmereui" },
  { "OpenMap", "OpenMap", "The world map." },
  { "OpenMapMinimap", "OpenMap Minimap", "The minimap." },
  { "ShortestPathForever", "Shortest Path Forever", "Routes to the focused quest." },
  { "Spoken", "Spoken", "Quest text read aloud." },
  { "Questie", "Questie", "Quests on the map." },
  { "DialogueUI", "Dialogue UI", "Quest text as a page." },
}
local function pageCompanions()
  local p = newPage("Companions", "companions", "Arranged when you have them, never needed. Each is updated from its own page.")
  local me = UnitGUID("player")
  for _, c in ipairs(COMPANIONS) do
    local id = c[1]
    if C_AddOns.DoesAddOnExist(id) then
      local v = C_AddOns.GetAddOnMetadata(id, "Version")
      local r = toggle(p, c[2], c[3], function() return C_AddOns.GetAddOnEnableState(id, me) > 0 end, function(on)
        if on then C_AddOns.EnableAddOn(id, me) else C_AddOns.DisableAddOn(id, me) end
        C_AddOns.SaveAddOns()
        markDirty()
      end)
      if v then
        local vt = text(r, 13, C.dim, v)
        vt:SetPoint("LEFT", r.title, "RIGHT", 10, 0)
      end
    else
      local r = row(p, ROW, c[2], c[3])
      r.title:SetTextColor(unpack(C.dim))
      r.note:SetPoint("RIGHT", r, "RIGHT", -140, 0)
      local s = text(r, 13, C.gold, "Not installed")
      s:SetPoint("RIGHT", -18, 0)
      p.y = p.y + ROW + 10
    end
  end
end

local function pageNews()
  local p = newPage("What's new", "news", "You have version " .. VERSION .. ".")
  local y = 0
  for n, v in ipairs(ns.CHANGES or {}) do
    local f = card(p, CW, 60)
    f:SetPoint("TOPLEFT", 0, -y)
    local badge = art(f, "pill")
    badge:SetSize(72, 26); badge:SetPoint("TOPLEFT", 18, -16); tint(badge, n == 1 and C.deep or C.off)
    local bt = text(f, 13, n == 1 and C.ink or C.text, v[1], true)
    bt:SetPoint("CENTER", badge)
    text(f, 13, C.dim, v[2]):SetPoint("LEFT", badge, "RIGHT", 12, 0)
    local h = 54
    for _, s in ipairs(v[3]) do
      local dot = art(f, "knob")
      dot:SetSize(6, 6); dot:SetPoint("TOPLEFT", 22, -h - 6); tint(dot, C.leaf)
      local l = text(f, 14, C.text, s)
      l:SetPoint("TOPLEFT", 40, -h)
      l:SetWidth(CW - 62)
      l:SetSpacing(3)
      h = h + l:GetStringHeight() + 9
    end
    f:SetHeight(h + 10)
    y = y + h + 22
    if y > 560 then break end
  end
  p.onShow = function() WindwardUIDB.seenVersion = VERSION; if win.newDot then win.newDot:Hide() end end
end

local function pageAbout()
  local p = newPage("About", "about", "WindwardUI " .. VERSION .. " by jordanallenlewis")
  local f = card(p, CW, 196)
  f:SetPoint("TOPLEFT")
  local leaf = art(f, "leaf")
  leaf:SetSize(160, 160); leaf:SetPoint("RIGHT", -18, 0)
  local s = text(f, 14, C.text, "Nothing moves in combat.\n\n"
    .. "Other addons' saved positions and Edit Mode are never written to. Turn arranging off and reload, and everything is "
    .. "back where you had it.\n\nFree and open source, MIT license.")
  s:SetPoint("TOPLEFT", 20, -24)
  s:SetWidth(CW - 230)
  s:SetSpacing(4)
  p.y = 208
  local third = (CW - 24) / 3
  local b1 = button(p, "Source code", third, "link", function() copy("Source code", GITHUB) end)
  b1:SetPoint("TOPLEFT", 0, -p.y)
  local b2 = button(p, "CurseForge page", third, "link", function() copy("CurseForge page", CURSE) end)
  b2:SetPoint("LEFT", b1, "RIGHT", 12, 0)
  local b3 = button(p, "Bug report", third, "bug", function() shown.report() end)
  b3:SetPoint("LEFT", b2, "RIGHT", 12, 0)
  for _, b in ipairs({ b1, b2, b3 }) do p.rows[#p.rows + 1] = b end
  p.y = p.y + 56
  label(p, "Commands")
  for _, c in ipairs({ { "/windward", "This window" }, { "/windward refresh", "Arrange again now" }, { "/windward help", "All commands in chat" } }) do
    local k = text(p, 14, C.leaf, c[1], true)
    k:SetPoint("TOPLEFT", 2, -p.y)
    text(p, 14, C.dim, c[2]):SetPoint("TOPLEFT", 190, -p.y)
    p.y = p.y + 24
  end
  text(p, 14, C.dim, "A key of your choice: Options > Keybindings > WindwardUI."):SetPoint("TOPLEFT", 2, -p.y)
  p.y = p.y + 36
  if type(WindwardUIDB.backup) == "table" then
    local b = row(p, ROW, "Back to the settings before the update", "Copied " .. (WindwardUIDB.backup.date or "") .. ".")
    function b:Act() if ns.restoreBackup() then markDirty() end end
    b:SetScript("OnClick", function(self) self:Act() end)
    p.y = p.y + ROW + 10
  end
  local name = "Restore the default settings"
  local r = row(p, ROW, name, "Every option, and the margin on this screen.")
  function r:Act()
    if not self.sure then
      self.sure = true
      self.title:SetText("Press again to restore the defaults")
      C_Timer.After(5, function() if self.sure then self.sure = nil; self.title:SetText(name) end end)
      return
    end
    self.sure = nil
    self.title:SetText(name)
    WindwardUIDB.opt = nil
    ns.screen().margin = nil
    markDirty()
    arrange("defaults")
  end
  r:SetScript("OnClick", function(self) self:Act() end)
end

function shown.report()
  local pw, ph = GetPhysicalScreenSize()
  local v, b, _, toc = GetBuildInfo()
  local t = { "WindwardUI " .. VERSION, ("Game %s %s (%s), %s"):format(v, b, toc, GetLocale()),
    ("Screen %dx%d, interface %.0fx%.0f, size %.3f, margin %d"):format(pw, ph, UIParent:GetWidth(), UIParent:GetHeight(), UIParent:GetScale(), ns.margin()),
    "Device: " .. (livePad() and "controller" or "keyboard and mouse") }
  local on = {}
  for i = 1, C_AddOns.GetNumAddOns() do
    local n = C_AddOns.GetAddOnInfo(i)
    if C_AddOns.IsAddOnLoaded(i) and not n:find("^WindwardUI") then on[#on + 1] = n .. " " .. (C_AddOns.GetAddOnMetadata(i, "Version") or "") end
  end
  t[#t + 1] = "Addons: " .. table.concat(on, ", ")
  t[#t + 1] = "Layout:"
  for _, l in ipairs(WindwardUIDB.report or {}) do t[#t + 1] = "  " .. l end
  copy("Bug report", table.concat(t, "\n"))
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local function mark(i)
  for n, r in ipairs(pages[current].rows) do r:Mark(n == i and livePad()) end
  focusAt = i
end
local function show(n)
  current = (n - 1) % #pages + 1
  for i, p in ipairs(pages) do
    p:SetShown(i == current)
    local t = win.tabs[i]
    t.bg:SetShown(i == current)
    t.bar:SetShown(i == current)
    tint(t.icon, i == current and C.leaf or C.dim)
    t.fs:SetTextColor(unpack(i == current and C.text or C.dim))
  end
  local p = pages[current]
  win.title:SetText(p.name)
  win.sub:SetText(p.sub)
  win.results:Hide()
  for _, r in ipairs(p.rows) do if r.Refresh then r:Refresh() end end
  if p.onShow then p.onShow() end
  win.hint:SetText(livePad() and "LB RB  page     B  close\n" .. (p.padHint or "A  change") or "")
  mark(1)
end

local function pad(_, b)
  if copyBox and copyBox:IsShown() then if b == "PAD2" then copyBox:Hide() end return end
  local p = pages[current]
  local n, cols = #p.rows, p.columns or 1
  local r = p.rows[focusAt]
  if b == "PAD2" or b == "PADFORWARD" then win:Hide()
  elseif b == "PADLSHOULDER" then show(current - 1)
  elseif b == "PADRSHOULDER" then show(current + 1)
  elseif b == "PAD3" and dirty then C_UI.Reload()
  elseif not r then return
  elseif b == "PADDUP" then if focusAt - cols >= 1 then mark(focusAt - cols) end
  elseif b == "PADDDOWN" then if focusAt + cols <= n then mark(focusAt + cols) end
  elseif cols > 1 and b == "PADDLEFT" then mark(math.max(1, focusAt - 1))
  elseif cols > 1 and b == "PADDRIGHT" then mark(math.min(n, focusAt + 1))
  elseif b == "PADDLEFT" then r:Step(-1)
  elseif b == "PADDRIGHT" then r:Step(1)
  elseif b == "PAD4" and r.Alt then r:Alt()
  elseif b == "PAD1" then r:Act() end
end

-- search: every option by name, whatever page it is on
local function buildSearch()
  local box = CreateFrame("EditBox", nil, win)
  box:SetSize(210, 36)
  box:SetPoint("TOPRIGHT", -78, -26)
  box:SetAutoFocus(false)
  box:SetTextInsets(38, 12, 0, 0)
  if not box:SetFont(REG, 14, "") then box:SetFont(STANDARD_TEXT_FONT, 14, "") end
  box:SetTextColor(unpack(C.text))
  shape(box, "round", C.side)
  local edge = shape(box, "line", C.line, "BORDER")
  local ic = art(box, "search")
  ic:SetSize(16, 16); ic:SetPoint("LEFT", 13, 0); tint(ic, C.dim)
  local ghost = text(box, 14, C.dim, "Search")
  ghost:SetPoint("LEFT", 38, 0)
  local res = card(win, 330, 10)
  win.results = res
  res:SetPoint("TOPRIGHT", box, "BOTTOMRIGHT", 0, -6)
  res:SetFrameLevel(win:GetFrameLevel() + 40)
  res:Hide()
  local lines = {}
  for i = 1, 8 do
    local b = CreateFrame("Button", nil, res)
    b:SetSize(318, 36)
    b:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 38)
    local hl = shape(b, "round", C.hover, "HIGHLIGHT")
    hl:SetAlpha(1)
    b.fs = text(b, 14, C.text)
    b.fs:SetPoint("LEFT", 12, 0)
    b.where = text(b, 12, C.dim)
    b.where:SetPoint("RIGHT", -12, 0)
    b:SetScript("OnClick", function(self)
      box:SetText(""); box:ClearFocus()
      for i2, p in ipairs(pages) do if p == self.row.page then show(i2) end end
      self.row:Flash()
    end)
    lines[i] = b
  end
  box:SetScript("OnTextChanged", function(self)
    local q = strtrim(self:GetText():lower())
    ghost:SetShown(self:GetText() == "")
    local n = 0
    for _, b in ipairs(lines) do b:Hide() end
    if q ~= "" then
      for _, p in ipairs(pages) do
        for _, r in ipairs(p.rows) do
          if n < #lines and r.name and ((r.name .. " " .. p.name .. " " .. (r.note and r.note:GetText() or "")):lower()):find(q, 1, true) then
            n = n + 1
            local b = lines[n]
            b.row = r
            b.fs:SetText(r.name); b.where:SetText(p.name)
            b:Show()
          end
        end
      end
    end
    res:SetHeight(12 + n * 38)
    res:SetShown(n > 0)
  end)
  box:SetScript("OnEditFocusGained", function() tint(edge, C.leaf) end)
  box:SetScript("OnEditFocusLost", function() tint(edge, C.line) end)
  box:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
  box:SetScript("OnEnterPressed", function(self) if lines[1]:IsShown() then lines[1]:Click() else self:ClearFocus() end end)
  win.search = box
end

local function build()
  win = CreateFrame("Frame", "WindwardUIOptions", UIParent)
  win:Hide()
  win:SetSize(W, H)
  win:SetPoint("CENTER")
  win:SetFrameStrata("DIALOG")
  win:SetToplevel(true)
  win:SetClampedToScreen(true)
  win:EnableMouse(true)
  win:SetMovable(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving)
  win:SetScript("OnDragStop", win.StopMovingOrSizing)
  tinsert(UISpecialFrames, "WindwardUIOptions")
  local shade = CreateFrame("Frame", nil, win)
  shade:SetPoint("TOPLEFT", -34, 30); shade:SetPoint("BOTTOMRIGHT", 34, -38)
  shade:SetFrameLevel(math.max(0, win:GetFrameLevel() - 1))
  shape(shade, "shadow", { 0, 0, 0 }, "BACKGROUND", 60)
  shape(win, "round", C.bg)
  local side = CreateFrame("Frame", nil, win)
  side:SetPoint("TOPLEFT"); side:SetPoint("BOTTOMLEFT"); side:SetWidth(SIDE)
  shape(side, "round", C.side)
  local sq = side:CreateTexture(nil, "BACKGROUND", nil, 1)
  sq:SetColorTexture(unpack(C.side)); sq:SetPoint("TOPRIGHT"); sq:SetPoint("BOTTOMRIGHT"); sq:SetWidth(16)
  local sl = side:CreateTexture(nil, "ARTWORK")
  sl:SetColorTexture(C.line[1], C.line[2], C.line[3]); sl:SetPoint("TOPRIGHT"); sl:SetPoint("BOTTOMRIGHT"); sl:SetWidth(1)
  local over = CreateFrame("Frame", nil, win)
  over:SetAllPoints(); over:SetFrameLevel(win:GetFrameLevel() + 5)
  shape(over, "line", C.line, "BORDER")
  pages, byName = {}, {}

  -- name and version
  local logo = art(side, "leaf")
  logo:SetSize(58, 58); logo:SetPoint("TOPLEFT", 14, -16)
  local nm = text(side, 20, C.text, "Windward|cff7cf29aUI|r", "head")
  nm:SetPoint("TOPLEFT", logo, "TOPRIGHT", 6, -8)
  local badge = art(side, "pill")
  badge:SetSize(58, 20); badge:SetPoint("TOPLEFT", nm, "BOTTOMLEFT", 0, -6); tint(badge, C.card)
  local ver = text(side, 11, C.leaf, "v" .. VERSION, true)
  ver:SetPoint("CENTER", badge)

  win.title = text(win, 30, C.text, "", "head")
  win.title:SetPoint("TOPLEFT", SIDE + PADX, -22)
  win.sub = text(win, 13, C.dim)
  win.sub:SetPoint("TOPLEFT", win.title, "BOTTOMLEFT", 0, -6)
  local x = CreateFrame("Button", nil, win)
  x:SetSize(36, 36); x:SetPoint("TOPRIGHT", -30, -26)
  local xb = shape(x, "round", C.side)
  local xi = art(x, "close")
  xi:SetSize(16, 16); xi:SetPoint("CENTER"); tint(xi, C.dim)
  x:SetScript("OnEnter", function() tint(xb, C.hover); tint(xi, C.text) end)
  x:SetScript("OnLeave", function() tint(xb, C.side); tint(xi, C.dim) end)
  x:SetScript("OnClick", function() win:Hide() end)

  -- window size, with the mouse (controller: Layout page); the wheel with Ctrl held does the same
  local sizer = CreateFrame("Frame", nil, win)
  win.sizer = sizer
  sizer:SetSize(118, 36); sizer:SetPoint("TOPRIGHT", -300, -26)
  shape(sizer, "round", C.side)
  shape(sizer, "line", C.line, "BORDER")
  win.sizeText = text(sizer, 13, C.dim, "100%", true)
  win.sizeText:SetPoint("CENTER")
  for _, d in ipairs({ -10, 10 }) do
    local b = CreateFrame("Button", nil, sizer)
    b:SetSize(34, 36); b:SetPoint(d < 0 and "LEFT" or "RIGHT")
    local fs = text(b, 20, C.dim, d < 0 and "-" or "+", true)
    fs:SetPoint("CENTER", 0, 1)
    b:SetScript("OnEnter", function() fs:SetTextColor(unpack(C.leaf)) end)
    b:SetScript("OnLeave", function() fs:SetTextColor(unpack(C.dim)) end)
    b:SetScript("OnClick", function() setWindow(math.floor(windowSize() / 10 + 0.5) * 10 + d) end)
  end
  win:EnableMouseWheel(true)
  win:SetScript("OnMouseWheel", function(_, d) if IsControlKeyDown() then setWindow(windowSize() + d * 5) end end)

  win.hint = text(side, 12, C.dim)
  win.hint:SetPoint("BOTTOMLEFT", 22, 18)
  win.hint:SetSpacing(4)

  -- shown while a change waits for a reload
  local bar = card(win, CW, 56)
  win.bar = bar
  bar:SetPoint("BOTTOM", SIDE / 2, 16)
  bar:SetFrameLevel(win:GetFrameLevel() + 30)
  tint(bar.bg, C.hover); tint(bar.line, C.gold)
  win.barText = text(bar, 14, C.text)
  win.barText:SetPoint("LEFT", 20, 0)
  button(bar, "Reload now", 140, "reload", function() C_UI.Reload() end, true):SetPoint("RIGHT", -9, 0)
  local later = button(bar, "Later", 84, nil, function() bar:Hide() end)
  later:SetPoint("RIGHT", -157, 0)
  bar:Hide()

  pageHome(); pageStarter(); pageLayout(); pageScreens(); pageElements(); pagePad(); pageFonts(); pageShare(); pageCompanions(); pageNews(); pageAbout()
  win.tabs = {}
  for i, p in ipairs(pages) do
    local t = CreateFrame("Button", nil, side)
    t:SetSize(SIDE - 24, 42)
    t:SetPoint("TOPLEFT", 12, -TOP - 8 - (i - 1) * 45)
    local hl = shape(t, "round", C.card, "HIGHLIGHT")
    hl:SetAlpha(0.6)
    t.bg = shape(t, "round", C.card)
    t.bar = t:CreateTexture(nil, "ARTWORK")
    t.bar:SetSize(3, 20); t.bar:SetPoint("LEFT", 0, 0); t.bar:SetColorTexture(unpack(C.leaf))
    t.icon = art(t, p.icon)
    t.icon:SetSize(19, 19); t.icon:SetPoint("LEFT", 16, 0)
    t.fs = text(t, 15, C.dim, p.name, true)
    t.fs:SetPoint("LEFT", 47, 0)
    if p.name == "What's new" and WindwardUIDB.seenVersion ~= VERSION then
      local d = art(t, "knob", "OVERLAY")
      d:SetSize(8, 8); d:SetPoint("RIGHT", -14, 0); tint(d, C.gold)
      win.newDot = d
    end
    t:SetScript("OnClick", function()
      show(i)
      PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB or 841)
    end)
    win.tabs[i] = t
  end
  buildSearch()

  local fade = win:CreateAnimationGroup()
  local fa = fade:CreateAnimation("Alpha")
  fa:SetFromAlpha(0); fa:SetToAlpha(1); fa:SetDuration(0.14)
  win:SetScript("OnGamePadButtonDown", pad)
  win:SetScript("OnShow", function(self)
    local p = livePad()
    fitWindow()
    self.sizer:SetShown(not p)
    self.sizeText:SetText(windowSize() .. "%")
    self:EnableGamePadButton(p)
    if p and not InCombatLockdown() then pcall(self.SetPropagateKeyboardInput, self, false) end
    self.bar:SetShown(dirty and true or false)
    self.search:SetShown(not p)
    show(current or 1)
    fade:Play()
    if not self.settled then
      self.settled = true
      C_Timer.After(0.05, function()
        for _, fs in ipairs(strings) do
          local t = fs:GetText()
          if t and t ~= "" then fs:SetText(""); fs:SetText(t) end
        end
      end)
    end
  end)
  win:SetScript("OnHide", function() if copyBox then copyBox:Hide() end end)
  win:RegisterEvent("PLAYER_REGEN_DISABLED")
  win:RegisterEvent("DISPLAY_SIZE_CHANGED")
  win:SetScript("OnEvent", function(self, e)
    if e == "PLAYER_REGEN_DISABLED" then self:Hide() return end
    C_Timer.After(1.5, function() if self:IsShown() then self:Hide(); self:Show() end end)
  end)
end

function ns.ToggleMenu(page)
  if InCombatLockdown() then print("WindwardUI: the options open when the fight is over.") return end
  if not win then
    local ok, err = pcall(build)
    if not ok then
      ns.plog("menu ERR " .. tostring(err)); print("WindwardUI: " .. tostring(err))
      return
    end
  end
  if page then
    win:Show()
    if byName[page] then show(byName[page]) end
  else
    win:SetShown(not win:IsShown())
  end
end
ns.ui = { C = C, art = art, shape = shape, text = text, button = button }
function WindwardUI_Toggle() ns.ToggleMenu() end
BINDING_NAME_WINDWARDUI_TOGGLE = "Open the options"

-- Blizzard's own AddButton would taint the menu's other buttons (Logout would stop working), so this is a button of
-- ours that the menu makes room for after it has laid itself out.
local function gameMenuEntry()
  local m = GameMenuFrame
  if not (m and m.buttonPool and m.buttonPool.EnumerateActive and type(m.Layout) == "function") then return false end
  local ok, b = pcall(CreateFrame, "Button", "WindwardUIGameMenuButton", m, "MainMenuFrameButtonTemplate")
  if not ok or not b then return false end
  b:SetScript("OnClick", function()
    if InCombatLockdown() then print("WindwardUI: the options open when the fight is over.") return end
    PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION or 852)
    HideUIPanel(m)
    C_Timer.After(0, function() ns.ToggleMenu("home") end)
  end)
  local LABEL = "|T" .. MEDIA .. "leaf:20:20:0:0|t Windward|cff7cf29aUI|r"
  local dressed
  -- the look the menu has: EllesmereUI's when it has dressed it
  local function dress()
    local e = _G.EllesmereUI_GameMenuButton
    if dressed or not (e and e.Left and e.Left:GetAlpha() == 0) then return end
    dressed = true
    for _, r in ipairs({ b:GetRegions() }) do
      if r:IsObjectType("Texture") then
        r:SetAlpha(0)
        hooksecurefunc(r, "SetAlpha", function(self, v) if v > 0 then self:SetAlpha(0) end end)
      end
    end
    local line = b:CreateTexture(nil, "BACKGROUND", nil, -7)
    line:SetPoint("TOPLEFT", 2, -2); line:SetPoint("BOTTOMRIGHT", -2, 2)
    line:SetColorTexture(0.2, 0.2, 0.2, 0.9)
    local bg = b:CreateTexture(nil, "BACKGROUND", nil, -6)
    bg:SetPoint("TOPLEFT", 3, -3); bg:SetPoint("BOTTOMRIGHT", -3, 3)
    bg:SetColorTexture(0.1, 0.1, 0.1, 1)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(bg)
    hl:SetColorTexture(1, 1, 1, 0.1)
  end
  hooksecurefunc(m, "Layout", ns.guard("game menu", function()
    if InCombatLockdown() then b:Hide() return end
    local under
    for x in m.buttonPool:EnumerateActive() do
      local t = x:GetText()
      if t == BLIZZARD_STORE then under = x break
      elseif t == GAMEMENU_OPTIONS then under = x end
    end
    if not under then b:Hide() return end
    local index, w, h, gap = under.layoutIndex, under:GetWidth(), under:GetHeight(), 12
    for _, n in ipairs({ "EllesmereUI_GameMenuButton", "EllesmereUI_UnlockMenuButton" }) do
      local e = _G[n]
      if e and e:IsShown() then under, gap = e, 4 end
    end
    b:SetSize(w > 0 and w or 200, h > 0 and h or 35)
    b:SetText(LABEL)
    dress()
    local e, fs = _G.EllesmereUI_GameMenuButton, b:GetFontString()
    local efs = dressed and e:GetFontString()
    if fs and efs then
      local file, size, flags = efs:GetFont()
      if file then fs:SetFont(file, size, flags or "") end
    end
    if fs then fs:SetTextColor(1, 1, 1) end
    b:ClearAllPoints()
    b:SetPoint("TOP", under, "BOTTOM", 0, -gap)
    b:Show()
    local room = b:GetHeight() + 5
    if index then
      for x in m.buttonPool:EnumerateActive() do
        if x.layoutIndex and x.layoutIndex > index then
          local p, rel, rp, px, py = x:GetPoint(1)
          if p then x:ClearAllPoints(); x:SetPoint(p, rel, rp, px, (py or 0) - room) end
        end
      end
    end
    m:SetHeight(m:GetHeight() + room)
  end))
  return true
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
  -- Options > AddOns
  pcall(function()
    local p = CreateFrame("Frame")
    local leaf = art(p, "leaf")
    leaf:SetSize(96, 96); leaf:SetPoint("TOPLEFT", 16, -16)
    local t = text(p, 30, C.text, "Windward|cff7cf29aUI|r", "head")
    t:SetPoint("LEFT", leaf, "RIGHT", 14, 10)
    text(p, 14, C.dim, "Version " .. VERSION):SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -6)
    local b = button(p, "Open the options", 180, nil, function()
      if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
      C_Timer.After(0, function() ns.ToggleMenu() end)
    end, true)
    b:SetPoint("TOPLEFT", leaf, "BOTTOMLEFT", 4, -16)
    Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(p, "WindwardUI"))
  end)
  -- in the game menu, under Shop (and EllesmereUI's entry); should the menu change, below it instead
  if not gameMenuEntry() and GameMenuFrame then
    local b = button(GameMenuFrame, "Windward|cff7cf29aUI|r", 200, nil, function()
      if InCombatLockdown() then return end
      HideUIPanel(GameMenuFrame)
      C_Timer.After(0, function() ns.ToggleMenu() end)
    end)
    b:SetPoint("TOP", GameMenuFrame, "BOTTOM", 0, -8)
    b.label:SetPoint("CENTER", 12, 0)
    local i = art(b, "leaf")
    i:SetSize(26, 26); i:SetPoint("RIGHT", b.label, "LEFT", -5, 0)
  end
  -- one line after an install or an update, no more
  local seen = WindwardUIDB.greeted
  if seen ~= VERSION then
    WindwardUIDB.greeted = VERSION
    C_Timer.After(8, function()
      if seen then print(("|cff7cf29aWindwardUI|r is now version %s. /windward news shows what changed."):format(VERSION))
      else
        print("|cff7cf29aWindwardUI|r is arranging your interface. /windward opens the options.")
      end
    end)
  end
end)
