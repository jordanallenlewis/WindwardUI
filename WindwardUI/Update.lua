-- Updates. An addon cannot reach the internet or change its own files: the WindwardUI updater does that beside the game
-- (updater/windwardui_updater.py) and leaves what it knows in Companion.lua, read as the game loads. Here: when a new
-- version is ready, one card says so, at a quiet moment, with one button; it saves the wish and reloads, the updater puts
-- the new version in place, and the interface reloads once more into it. Without the updater, other players' WindwardUI
-- says which version they have (addon messages, never chat), and a newer one is mentioned once.
local ADDON, ns = ...
if not CreateFrame then return end
local VERSION = C_AddOns.GetAddOnMetadata(ADDON, "Version") or "0"
local PREFIX = "WindwardUI"
local URL = "github.com/jordanallenlewis/WindwardUI#updates"

local function data()
  local d = WindwardUI_CompanionData
  return type(d) == "table" and d or nil
end
-- a newer version, downloaded and checked by the updater
function ns.updateReady()
  local d = data()
  if d and d.ready and type(d.latest) == "string" and ns.newer(d.latest, VERSION) then return d.latest, d end
end

local card, later
local function quiet()
  if InCombatLockdown() or not UIParent:IsVisible() or ns.ask("windowsOpen") or ns.padWindow() then return false end
  for _, n in ipairs({ "WindwardUIWelcome", "CinematicFrame", "MovieFrame", "EllesmereUIPopupFrame", "StaticPopup1" }) do
    local f = _G[n]
    if type(f) == "table" and f.IsShown and f:IsShown() then return false end
  end
  return not (InCinematic and InCinematic())
end

function ns.updateNow()
  local v = ns.updateReady()
  if not v or InCombatLockdown() then return end
  WindwardUIDB.update = { want = v, tries = 0, at = time() }
  ns.plog("update to " .. v)
  C_UI.Reload()
end

local function build()
  local ui = ns.theme
  local C = ui.C
  card = CreateFrame("Frame", "WindwardUIUpdate", UIParent)
  card:Hide()
  card:SetSize(440, 236)
  card:SetPoint("TOP", 0, -120)
  card:SetFrameStrata("DIALOG")
  card:EnableMouse(true)
  ui.solidify(card, ui.glass(card, true))
  local leaf = ui.art(card, "leaf")
  leaf:SetSize(56, 56)
  leaf:SetPoint("TOPLEFT", 18, -16)
  card.title = ui.text(card, 22, C.text, "", "head")
  card.title:SetPoint("TOPLEFT", leaf, "TOPRIGHT", 12, -6)
  card.note = ui.text(card, 14, C.dim, "")
  card.note:SetPoint("TOPLEFT", 18, -86)
  card.note:SetWidth(404)
  card.note:SetJustifyH("LEFT")
  card.note:SetSpacing(4)
  card.hint = ui.text(card, 12, C.dim, "")
  card.hint:SetPoint("BOTTOM", 0, 12)
  local go = ui.button(card, "Update now", 190, nil, function() ui.fadeShown(card, false); ns.updateNow() end, true)
  go:SetPoint("BOTTOMRIGHT", card, "BOTTOM", -8, 34)
  local no = ui.button(card, "Later", 190, nil, function() later = true; ui.fadeShown(card, false) end)
  no:SetPoint("BOTTOMLEFT", card, "BOTTOM", 8, 34)
  card.go, card.no = go, no
  local at = 1
  local function mark()
    go:Mark(at == 1 and ns.livePad())
    no:Mark(at == 2 and ns.livePad())
  end
  card:SetScript("OnGamePadButtonDown", function(_, b)
    if b == "PADDLEFT" then at = 1 elseif b == "PADDRIGHT" then at = 2
    elseif b == "PAD1" then if at == 1 then go:Act() else no:Act() end return
    elseif b == "PAD2" then no:Act() return end
    mark()
  end)
  card:SetScript("OnShow", function()
    local pad = ns.livePad()
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    card:SetScale(math.min(w * 0.9 / 440, h * 0.6 / card:GetHeight(), (pad and 1.4 or 1.1) * ns.unit()))
    card:EnableGamePadButton(pad)
    if pad and not InCombatLockdown() then pcall(card.SetPropagateKeyboardInput, card, false) end
    card.hint:SetText((pad and "A: update    B: later    " or "") .. "/windward updates off: no more of these")
    mark()
  end)
  card:RegisterEvent("PLAYER_REGEN_DISABLED")
  card:SetScript("OnEvent", function() card:Hide() end)
  tinsert(UISpecialFrames, "WindwardUIUpdate")
end
function ns.updateCard()
  local v, d = ns.updateReady()
  if not v or InCombatLockdown() then return end
  if not card then build() end
  card.title:SetText(("WindwardUI %s is ready"):format(v))
  local lines = {}
  for i, n in ipairs(type(d.notes) == "table" and d.notes or {}) do
    if i > 3 then break end
    lines[#lines + 1] = "- " .. n
  end
  card.note:SetText(#lines > 0 and table.concat(lines, "\n") or "You have " .. VERSION .. ". Updating reloads the interface twice.")
  card:SetHeight(math.max(236, 86 + (card.note:GetStringHeight() or 0) + 96)) -- as long as what is new
  ns.theme.fadeShown(card, true)
end

-- after the button: the new version running, or one more reload to reach it
local function settle()
  local u = WindwardUIDB and WindwardUIDB.update
  if type(u) ~= "table" or not u.want then return end
  if not ns.newer(u.want, VERSION) then
    WindwardUIDB.update = nil
    print(("|cff7cf29aWindwardUI|r updated to %s. /windward news shows what is new."):format(VERSION))
    ns.plog("updated to " .. VERSION)
    return
  end
  if (u.tries or 0) < 2 and time() - (u.at or 0) < 120 then
    -- the updater puts it in place as this reload begins, a moment too late for it: once more
    u.tries = (u.tries or 0) + 1
    print("|cff7cf29aWindwardUI|r finishing the update ...")
    C_Timer.After(2, function() if not InCombatLockdown() then C_UI.Reload() end end)
  else
    WindwardUIDB.update = nil
    print("|cff7cf29aWindwardUI|r the update did not arrive: is the WindwardUI updater running? " .. URL)
  end
end

-- other players' versions, said quietly (addon messages); a newer one is mentioned once per version
local heard
local function hear(_, _, prefix, msg)
  if prefix ~= PREFIX or type(msg) ~= "string" then return end
  local v = msg:match("^v=([%d%.]+)$")
  if not v or not ns.newer(v, VERSION) or (heard and not ns.newer(v, heard)) then return end
  heard = v
  if not ns.on("updates") or ns.updateReady() or WindwardUIDB.toldOf == v then return end
  WindwardUIDB.toldOf = v
  print(("|cff7cf29aWindwardUI|r %s is out (you have %s). The WindwardUI updater installs it from the game: %s"):format(v, VERSION, URL))
end
local said = {}
local function say()
  if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
  for _, chan in ipairs({ "GUILD", "PARTY", "RAID" }) do
    local ok = chan == "GUILD" and IsInGuild() or chan == "PARTY" and IsInGroup() and not IsInRaid() or chan == "RAID" and IsInRaid()
    if ok and not said[chan] then
      said[chan] = true
      pcall(C_ChatInfo.SendAddonMessage, PREFIX, "v=" .. VERSION, chan)
    end
  end
end

local still, shown = 0, false
local function look()
  if shown or later or not ns.on("updates") or not ns.updateReady() or (WindwardUIDB and WindwardUIDB.update) then return end
  if WindwardUIDB.welcome == "new" then return end
  still = quiet() and still + 1 or 0
  if still < 4 then return end
  shown = true -- once a login
  ns.updateCard()
end
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("GROUP_ROSTER_UPDATE")
ev:RegisterEvent("CHAT_MSG_ADDON")
ev:SetScript("OnEvent", function(self, e, ...)
  if e == "CHAT_MSG_ADDON" then return ns.guard("update", hear)(self, e, ...) end
  if e == "GROUP_ROSTER_UPDATE" then if not IsInGroup() then said.PARTY, said.RAID = nil, nil end return ns.guard("update", say)() end
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
  C_Timer.After(3, ns.guard("update", settle))
  C_Timer.After(10, function()
    ns.guard("update", say)()
    C_Timer.NewTicker(1, ns.guard("update", look))
  end)
end)
