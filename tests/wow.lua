-- Just enough of the game to load the whole addon and walk through its window, outside the game.
local timers, events = {}, {}
local meta = {}
ALL = {}
local function object(kind, name, parent)
  local o = setmetatable({ _kind = kind, _name = name, _parent = parent, _shown = true, _scripts = {}, _w = 100, _h = 40, _points = {}, _text = "" }, meta)
  ALL[#ALL + 1] = o
  if name then _G[name] = o end
  if parent then
    parent._children = parent._children or {}
    table.insert(parent._children, o)
  end
  return o
end
local M = {}
function M.GetName(o) return o._name end
function M.GetParent(o) return o._parent end
function M.IsPlaying() return false end
function M.IsMouseOver() return false end
function M.GetBottom(o) local _, b = o:GetRect(); return b end
function M.IsForbidden() return false end
function M.IsProtected() return false end
function M.IsShown(o) return o._shown end
function M.IsVisible(o) return o._shown and (not o._parent or o._parent:IsVisible()) end
function M.Show(o) local was = o._shown; o._shown = true; if not was and o._scripts.OnShow then o._scripts.OnShow(o) end end
function M.Hide(o) local was = o._shown; o._shown = false; if was and o._scripts.OnHide then o._scripts.OnHide(o) end end
function M.SetShown(o, v) if v then o:Show() else o:Hide() end end
function M.SetScript(o, n, f) o._scripts[n] = f end
function M.HookScript(o, n, f) o._scripts[n] = o._scripts[n] or f end
function M.RegisterEvent(o, e) events[e] = events[e] or {}; table.insert(events[e], o) end
function M.UnregisterEvent(o, e) for i, x in ipairs(events[e] or {}) do if x == o then table.remove(events[e], i) end end end
function M.SetSize(o, w, h) o._w, o._h = w, h end
function M.SetWidth(o, w) o._w = w end
function M.SetHeight(o, h) o._h = h end
function M.GetWidth(o) return o._w end
function M.GetHeight(o) return o._h end
function M.ClearAllPoints(o) o._points = {} end
function M.SetPoint(o, ...) table.insert(o._points, { ... }) end
function M.GetNumPoints(o) return #o._points end
function M.GetPoint(o, i)
  local p = o._points[i or 1]
  if not p then return end
  if type(p[2]) == "number" or p[2] == nil then return p[1], o._parent, p[1], p[2] or 0, p[3] or 0 end
  if type(p[3]) ~= "string" then return p[1], p[2], p[1], p[3] or 0, p[4] or 0 end
  return p[1], p[2], p[3], p[4] or 0, p[5] or 0
end
local function frac(p)
  return p:find("LEFT") and 0 or p:find("RIGHT") and 1 or 0.5, p:find("BOTTOM") and 0 or p:find("TOP") and 1 or 0.5
end
function M.GetRect(o)
  if o._rect then return unpack(o._rect) end
  local a, rel, rp, x, y = o:GetPoint(1)
  if not a or not rel then return 10, 10, o._w, o._h end
  local l, b, w, h = rel:GetRect()
  local ax, ay = frac(a)
  local rx, ry = frac(rp)
  return l + w * rx + x - o._w * ax, b + h * ry + y - o._h * ay, o._w, o._h
end
function M.GetLeft(o) return (o:GetRect()) end
function M.GetRight(o) local l, _, w = o:GetRect(); return l + w end
function M.GetTop(o) local _, b, _, h = o:GetRect(); return b + h end
function M.GetScale() return 0.64 end
function M.GetEffectiveScale() return 0.64 end
function M.GetAlpha() return 1 end
function M.GetFrameLevel() return 1 end
function M.GetFrameStrata() return "MEDIUM" end
function M.GetChildren(o) return unpack(o._children or {}) end
function M.GetRegions() end
function M.IsClampedToScreen() return false end
function M.IsObjectType(o, t) return o._kind == t end
function M.SetText(o, s) o._text = tostring(s or ""); if o._scripts.OnTextChanged then o._scripts.OnTextChanged(o, false) end end
function M.GetText(o) return o._text end
function M.GetStringWidth(o) return #o._text * 7 end
function M.GetStringHeight() return 16 end
function M.SetFont() return true end
function M.GetFont() return "f", 12, "" end
function M.CreateTexture() return object("Texture") end
function M.CreateFontString() return object("FontString") end
function M.CreateAnimationGroup() return object("AnimationGroup") end
function M.CreateAnimation() return object("Animation") end
function M.GetFontString(o) o._fs = o._fs or object("FontString"); return o._fs end
-- setters exist and do nothing; a field that is not a method stays nil
meta.__index = function(o, k)
  if M[k] then return M[k] end
  if type(k) == "string" then
    for _, p in ipairs({ "^Set%u", "^Enable%u", "^Register%u", "^Clear%u", "^Highlight", "^Lock%u", "^Unlock%u", "^Start%u", "^Stop%u", "^Play$" }) do
      if k:find(p) then return function() end end
    end
  end
end
function CreateFrame(kind, name, parent) return object(kind, name, parent) end
function CreateFont(name) return object("Font", name) end
UIParent = object("Frame", "UIParent")
UIParent._w, UIParent._h, UIParent._rect = 2133, 1200, { 0, 0, 2133, 1200 }
function hooksecurefunc(a, b, c)
  if type(a) == "string" then a, b, c = _G, a, b end
  local old = a[b]
  if not old then return end
  rawset(a, b, function(...) local r = { old(...) }; c(...); return unpack(r) end)
end
local now = 0
function GetTime() now = now + 6; return now end
C_Timer = { After = function(_, f) timers[#timers + 1] = f end, NewTicker = function(_, f) timers[#timers + 1] = f end }
function tick()
  for _ = 1, 6 do
    local list = timers
    timers = {}
    for _, f in ipairs(list) do f() end
  end
end
function fire(e, ...)
  local list = {}
  for _, o in ipairs(events[e] or {}) do list[#list + 1] = o end
  for _, o in ipairs(list) do if o._scripts.OnEvent then o._scripts.OnEvent(o, e, ...) end end
end
PIXELS = { 3840, 2160 }
function GetPhysicalScreenSize() return PIXELS[1], PIXELS[2] end
function InCombatLockdown() return false end
function date() return "2026-12-01" end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
tinsert = table.insert
function GetLocale() return "enUS" end
function GetBuildInfo() return "1.60.1", "71139", "", 16001 end
function UnitName() return "Tester" end
function UnitGUID() return "Player-91-0" end
function UnitExists() return false end
function UnitCanAttack() return false end
function UnitIsDead() return false end
function IsInGroup() return false end
function IsInRaid() return false end
function IsInGuild() return false end
function IsMacClient() return false end
function GetCVar() return "0" end
function SetCVar() end
function PlaySound() end
function EnumerateFrames() end
function GetBindingAction() return "" end
function ClearOverrideBindings() end
function SetOverrideBindingClick() end
function HideUIPanel() end
C_CVar = { GetCVar = function() return "0" end }
C_UI = { Reload = function() end }
C_QuestLog = { IsOnQuest = function() return false end }
C_SuperTrack = { GetSuperTrackedQuestID = function() return 0 end, SetSuperTrackedQuestID = function() end }
C_AddOns = { GetAddOnMetadata = function(_, k) return k == "Version" and VERSION or nil end, IsAddOnLoaded = function() return false end,
  DoesAddOnExist = function() return false end, SaveAddOns = function() end, GetAddOnEnableState = function() return 0 end, GetNumAddOns = function() return 0 end }
InputUtil = { IsGamepadUIEnabled = function() return PAD or false end }
Settings = { RegisterAddOnCategory = function() end, RegisterCanvasLayoutCategory = function() return {} end }
UISpecialFrames, SlashCmdList = {}, {}
STANDARD_TEXT_FONT, BLIZZARD_STORE, GAMEMENU_OPTIONS = "f", "Shop", "Options"
CHAT = {}
function print(s) CHAT[#CHAT + 1] = tostring(s) end
function CreateColor(r, g, b, a) return { r = r, g = g, b = b, a = a } end
function GetXPExhaustion() return 430 end
function UnitXPMax() return 1000 end
function UnitXP() return 100 end
function IsResting() return true end
function UnitLevel() return 10 end
function GetMaxPlayerLevel() return 60 end
function GetCursorPosition() return 0, 0 end
function UnitIsDeadOrGhost() return false end
-- for tests/world.lua, which plays the game on top of this
WOW = { M = M, meta = meta, object = object, events = events }
