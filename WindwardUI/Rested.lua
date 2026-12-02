-- How much rested experience there is, at the XP bar: in percent of a level, and whether more comes in.
-- Rested experience doubles what is earned by killing, and is easily missed on the bars.
local _, ns = ...

-- text, and whether it is worth showing. rested, most: experience; resting: more is coming in; level, cap
function ns.restedText(rested, most, resting, level, cap)
  if not most or most <= 0 or (cap and level and level >= cap) then return end
  local p = math.floor((rested or 0) / most * 100 + 0.5)
  if (rested or 0) > 0 and p == 0 then p = 1 end
  if p >= 150 then return "Fully rested 150%", p end
  return ("%s %d%%"):format(resting and "Resting" or "Rested", p), p
end

if not CreateFrame then return end
local T = ns.theme
local C = T.C
local f = CreateFrame("Frame", "WindwardUIRested", UIParent)
ns.stage.follows(f) -- placed after the layout: out of sight with it as it changes
f:SetFrameStrata("LOW")
f:Hide()
T.native(f)
local sign = f:CreateTexture(nil, "ARTWORK") -- the game's own for resting
sign:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
sign:SetTexCoord(0, 0.5, 0, 0.421875)
sign:SetPoint("LEFT", 7, 0)
local label = T.gameText(f, 13, C.title)
label:SetPoint("LEFT", sign, "RIGHT", 4, 0)
f:EnableMouse(true)
f:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
  GameTooltip:AddLine("Rested experience")
  GameTooltip:AddLine("Killing gives twice the experience until it is used up. It builds up in inns and cities, also while you are away, up to one and a half levels.", 1, 1, 1, true)
  GameTooltip:Show()
end)
f:SetScript("OnLeave", function() GameTooltip:Hide() end)

local function bar()
  local x = ns.ask("xpBar")
  if x then return x end
  for _, n in ipairs({ "EllesmereEAB_XPBar", "MainStatusTrackingBarContainer" }) do
    local b = _G[n]
    if b and b:IsVisible() and b:GetLeft() then return b end
  end
end
local function number(v) return type(v) == "number" and not (issecretvalue and issecretvalue(v)) and v or nil end
local shown
local function draw()
  local text, p
  if ns.on("rested") and not (IsXPUserDisabled and IsXPUserDisabled()) then
    text, p = ns.restedText(GetXPExhaustion and number(GetXPExhaustion()), number(UnitXPMax("player")), IsResting(), UnitLevel("player"),
      GetMaxLevelForPlayerExpansion and GetMaxLevelForPlayerExpansion() or GetMaxPlayerLevel and GetMaxPlayerLevel())
  end
  if not text or (p == 0 and not IsResting()) then
    if f:IsShown() then f:Hide(); shown = nil; ns.emit("restedChanged") end
    return
  end
  local u = ns.unit()
  local size = math.max(14 * u, math.min(14 * u * ns.UPTO, ns.readSize()))
  if label.at ~= size then
    label.at = size
    T.gameFont(label, size)
    sign:SetSize(size * 1.5, size * 1.5)
  end
  label:SetText(text)
  local w, h = math.ceil(label:GetStringWidth() + size * 1.5 + 24 * u), math.ceil(size + 14 * u)
  -- in steps, or every percent would arrange everything anew
  f:SetSize(math.ceil(w / (12 * u)) * 12 * u, h)
  if not f:IsShown() then f:Show() end
  if shown ~= f:GetWidth() then shown = f:GetWidth(); ns.emit("restedChanged") end
end
ns.answer("restedSize", function()
  if not f:IsShown() then return end
  local b = bar()
  local at
  if b and b:GetRight() then
    local k = b:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local y = b:GetBottom() * k > UIParent:GetHeight() / 2 and b:GetBottom() * k or b:GetTop() * k
    at = { b:GetRight() * k, y }
  end
  return { f:GetWidth(), f:GetHeight() }, at
end)
-- where it goes; somewhere else than before: there with a quick fade (Stage.lua)
local at
f:SetClampedToScreen(true)
local function place()
  local r = ns.lastOut and ns.lastOut.rested
  local b = bar()
  local p
  if r then p = { "BOTTOMLEFT", UIParent, "BOTTOMLEFT", r[1], r[2] }
  elseif b and b:GetBottom() and b:GetBottom() > UIParent:GetHeight() / 4 then p = { "TOPRIGHT", b, "BOTTOMRIGHT", 0, -8 * ns.unit() }
  elseif b then p = { "BOTTOMRIGHT", b, "TOPRIGHT", 0, 8 * ns.unit() }
  else p = { "TOP", UIParent, "TOP", 0, -ns.margin() } end
  if at and at[1] == p[1] and at[2] == p[2] and math.abs(at[4] - p[4]) < 0.5 and math.abs(at[5] - p[5]) < 0.5 and f:GetNumPoints() > 0 then return end
  at = p
  ns.glide(f, function()
    f:ClearAllPoints()
    f:SetPoint(p[1], p[2], p[3], p[4], p[5])
  end, "rested")
end
local drawing = ns.guard("rested", function() draw(); place() end)
ns.hear("arranged", drawing)
ns.hear("comfort", drawing)
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "UPDATE_EXHAUSTION", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "PLAYER_UPDATE_RESTING", "DISPLAY_SIZE_CHANGED" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function() drawing(); C_Timer.After(1, drawing) end)
