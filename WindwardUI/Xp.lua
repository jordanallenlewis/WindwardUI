-- The bar of experience along the top edge: Better Forever XP where it is installed, EllesmereUI's otherwise. Where it is
-- and how large is set here, its own settings are untouched.
local _, ns = ...

-- the one there is. Better Forever XP goes out of sight by itself at the last level.
function ns.xpBar()
  local f = _G.BetterForeverXPBar
  if f and f:IsShown() then return f, true end
  f = _G.EllesmereEAB_XPBar
  return f and f:IsShown() and f or nil, false
end
-- in from the edge: by what the margin has over the usual one (a TV that cuts the edges off), and a little for a round bar
function ns.xpInset(f)
  local u = ns.unit()
  return math.max(0, ns.margin() - 20) * u + (f and f == _G.BetterForeverXPBar and 5 * u or 0)
end
-- as wide as it is made, on a screen that has room for it; in steps, or its thin lines come and go
function ns.xpScale(w, W, H)
  return math.max(0.4, math.floor(math.min(H / 1200, W * 0.52 / w) * 20) / 20)
end

local placing, hooked, dragged = false, {}, false
local function put(f, above)
  if not f then return end
  placing = true
  pcall(function()
    local s = 1
    if f == _G.BetterForeverXPBar then
      s = ns.xpScale(f:GetWidth(), UIParent:GetWidth(), UIParent:GetHeight())
      if math.abs(f:GetScale() - s) > 0.001 then f:SetScale(s) end
    else
      s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    end
    f:ClearAllPoints()
    if above then f:SetPoint("TOP", above, "BOTTOM", 0, -1) else f:SetPoint("TOP", UIParent, "TOP", 0, -ns.xpInset(f) / s) end
  end)
  placing = false
end
local function bars()
  local stage = ns.stage
  local eui, rep = _G.EllesmereEAB_XPBar, _G.EllesmereEAB_RepBar
  if not ns.on("xptop") then
    if eui then stage.vote(eui, "double", nil) end
    return
  end
  local xp, better = ns.xpBar()
  if eui then stage.vote(eui, "double", better and 0 or nil) end
  for _, f in ipairs({ _G.BetterForeverXPBar or false, eui or false, rep or false }) do
    if f and not hooked[f] then
      hooked[f] = true
      hooksecurefunc(f, "SetPoint", function()
        if not placing and not dragged and ns.on("xptop") and not (EllesmereUI and EllesmereUI._unlockActive) then
          C_Timer.After(0, function() if ns.placeXp then ns.placeXp() end end)
        end
      end)
      f:HookScript("OnMouseDown", function() dragged = true end)
      f:HookScript("OnMouseUp", function()
        dragged = false
        C_Timer.After(0.1, function() ns.placeXp() end)
      end)
    end
  end
  if dragged or EllesmereUI and EllesmereUI._unlockActive then return end
  put(xp)
  put(rep, rep and rep:IsShown() and xp or nil)
end
ns.placeXp = ns.guard("top bars", bars)
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED", "PLAYER_LEVEL_UP" }) do ev:RegisterEvent(e) end
ev:SetScript("OnEvent", function()
  ns.placeXp()
  for _, t in ipairs({ 0, 0.2, 0.6, 1.5, 4 }) do C_Timer.After(t, ns.placeXp) end
end)
ns.answer("xpBar", ns.xpBar)
ns.answer("xpInset", ns.xpInset)
ns.hear("arranged", ns.placeXp)
