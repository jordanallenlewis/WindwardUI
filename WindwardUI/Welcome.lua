-- The first login: one question, one press. Waits until nothing else is going on, and for an answer: a login that was cut
-- short does not count as one.
local _, ns = ...
if not CreateFrame then return end

local card
local function answer(v)
  if WindwardUIDB then WindwardUIDB.welcome = v end
  if card then card:Hide() end
end
local function build()
  local ui = ns.theme
  local C = ui.C
  card = CreateFrame("Frame", "WindwardUIWelcome", UIParent)
  card:Hide()
  card:SetSize(560, 292)
  card:SetPoint("CENTER")
  card:SetFrameStrata("DIALOG")
  card:EnableMouse(true)
  ui.solidify(card, ui.glass(card, true))
  local leaf = ui.art(card, "leaf")
  leaf:SetSize(84, 84)
  leaf:SetPoint("TOP", 0, -20)
  local t = ui.text(card, 26, C.text, "Welcome", "head")
  t:SetPoint("TOP", leaf, "BOTTOM", 0, -6)
  local s = ui.text(card, 15, C.dim, "WindwardUI can set up your whole interface, for any screen,\ncontroller or keyboard. One press, then just play.\nYou can take it back at any time.")
  s:SetJustifyH("CENTER")
  s:SetSpacing(4)
  s:SetPoint("TOP", t, "BOTTOM", 0, -10)
  local go = ui.button(card, "Set everything up", 250, nil, function()
    if InCombatLockdown() then return end
    -- the reload first: it comes when this is done, and what is done here uses up the press that allows it
    C_UI.Reload()
    if ns.starterApply() then
      answer("done")
      -- refused all the same: the page that says so, with the button for it
      C_Timer.After(2, function() if ns.ToggleMenu and not InCombatLockdown() then ns.ToggleMenu("autopilot") end end)
    end
  end, true)
  go:SetPoint("BOTTOMRIGHT", card, "BOTTOM", -8, 26)
  local no = ui.button(card, "Only arrange what is there", 250, nil, function() answer("done") end)
  no:SetPoint("BOTTOMLEFT", card, "BOTTOM", 8, 26)
  local at = 1
  local function mark()
    go:Mark(at == 1 and ns.livePad())
    no:Mark(at == 2 and ns.livePad())
  end
  card:SetScript("OnGamePadButtonDown", function(_, b)
    if b == "PADDLEFT" then at = 1 elseif b == "PADDRIGHT" then at = 2
    elseif b == "PAD1" then if at == 1 then go:Act() else no:Act() end return
    elseif b == "PAD2" then card:Hide() return end -- asked again at the next login
    mark()
  end)
  card:SetScript("OnShow", function()
    local pad = ns.livePad()
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    card:SetScale(math.min(w * 0.9 / 560, h * 0.6 / 292, (pad and 1.4 or 1.1) * ns.unit()))
    card:EnableGamePadButton(pad)
    if pad and not InCombatLockdown() then pcall(card.SetPropagateKeyboardInput, card, false) end
    mark()
  end)
  card:RegisterEvent("PLAYER_REGEN_DISABLED")
  card:SetScript("OnEvent", function() card:Hide() end)
  tinsert(UISpecialFrames, "WindwardUIWelcome")
end
local function quiet()
  if InCombatLockdown() or not UIParent:IsVisible() or ns.ask("windowsOpen") or ns.padWindow() then return false end
  for _, n in ipairs({ "CinematicFrame", "MovieFrame", "EllesmereUIPopupFrame" }) do
    local f = _G[n]
    if type(f) == "table" and f.IsShown and f:IsShown() then return false end
  end
  return not (IsInCinematicScene and IsInCinematicScene()) and not (InCinematic and InCinematic())
end
local still, over = 0, false
local function ask()
  if over or not WindwardUIDB or WindwardUIDB.welcome ~= "new" then return end
  if ns.starterOn() then answer("done") return end
  still = quiet() and still + 1 or 0
  if still < 4 then return end
  over = true -- once a login
  if not card then build() end
  card:Show()
end
function ns.welcome()
  if InCombatLockdown() then return end
  if not card then build() end
  card:Show()
end
local NEW = { rest = "combat elements fade while you rest in an inn or a city", rested = "rested experience stands at the XP bar",
  bezel = "the minimap's frame and buttons show with the mouse on it",
  camp = "campfires glow, count down and bring people together" }
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
  C_Timer.After(8, function()
    C_Timer.NewTicker(1, ns.guard("welcome", ask))
    if not ns.starterOn() then return end
    for _, k in ipairs(ns.starterNew or {}) do
      if NEW[k] then print("|cff7cf29aWindwardUI|r Autopilot, new: " .. NEW[k] .. ". /windward " .. k .. " off turns it off.") end
    end
    local miss = ns.starterMissing()
    if #miss > 0 and not WindwardUIDB.told then
      WindwardUIDB.told = true
      local t = {}
      for _, a in ipairs(miss) do t[#t + 1] = a[2] end
      print("|cff7cf29aWindwardUI|r Autopilot is on. These go well with it, in the CurseForge app: " .. table.concat(t, ", ") .. ".")
    end
  end)
end)
