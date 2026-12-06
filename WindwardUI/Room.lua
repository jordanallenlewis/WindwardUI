-- Nothing on top of anything else: while a window is open, what it would cover steps out of sight, and is back when the
-- window closes or moves away. What an item says goes beside the windows. Only how visible things are is set, and only
-- for that long; where they are is left alone.
local _, ns = ...
local livePad = ns.livePad
local function edge() return 6 * ns.unit() end -- around a window

-- whether two rectangles (left, bottom, right, top) share more than a hair
function ns.overlap(a, b)
  return a[1] < b[3] - 1 and b[1] < a[3] - 1 and a[2] < b[4] - 1 and b[2] < a[4] - 1
end
-- where a box goes, on a screen of W by H, clear of all windows: the free place nearest to where it is
function ns.beside(box, wins, W, H)
  local EDGE, RIM = H / 200, H / 300
  local w, h = box[3] - box[1], box[4] - box[2]
  local best, bx, by
  local function try(x, y)
    if x < RIM or y < RIM or x + w > W - RIM or y + h > H - RIM then return end
    local r = { x, y, x + w, y + h }
    for _, o in ipairs(wins) do if ns.overlap(r, o) then return end end
    local cost = math.abs(x - box[1]) + math.abs(y - box[2])
    if not best or cost < best then best, bx, by = cost, x, y end
  end
  local ys, xs = { box[2], H - RIM - h, RIM }, { box[1], RIM, W - RIM - w }
  for _, o in ipairs(wins) do
    xs[#xs + 1] = o[3] + EDGE
    xs[#xs + 1] = o[1] - EDGE - w
    ys[#ys + 1] = o[4] + EDGE
    ys[#ys + 1] = o[2] - EDGE - h
    ys[#ys + 1] = o[4] - h
    ys[#ys + 1] = o[2]
  end
  for _, x in ipairs(xs) do for _, y in ipairs(ys) do try(x, y) end end
  return bx, by
end

if not CreateFrame then return end

local secret = issecretvalue or function() return false end
local function rect(f)
  local ok, l, b, w, h = pcall(f.GetRect, f)
  if not ok then return end
  if secret(l) or secret(b) or secret(w) or secret(h) or not l then return end
  local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
  return { l * k, b * k, (l + w) * k, (b + h) * k }
end
local function seen(f) return type(f) == "table" and f.IsVisible and not (f.IsForbidden and f:IsForbidden()) and f:IsVisible() end

-- what a nameplate is made of in this game, with these addons: every part, where it is, and what it hangs from. Written to
-- the saved settings (WindwardUIDB.probe) for the next reload, to size from what is there
function ns.plateProbe(quiet)
  local out = {}
  local function str(v)
    if issecretvalue and issecretvalue(v) then return "<secret>" end
    local ok, s = pcall(tostring, v)
    if not ok or (issecretvalue and issecretvalue(s)) then return "<secret>" end
    return s
  end
  local function try(fn, ...) local ok, a1, a2, a3, a4, a5 = pcall(fn, ...) if ok then return a1, a2, a3, a4, a5 end return "ERR:" .. str(a1) end
  local function line(f, depth)
    local t = str(try(function() return f:GetObjectType() end))
    local parts = { ("  "):rep(depth) .. t, str(try(function() return f:GetName() end)) }
    parts[#parts + 1] = "vis=" .. str(try(function() return f:IsVisible() end))
    parts[#parts + 1] = "rect=" .. str(try(function() local r = rect(f) return r and ("%.0f,%.0f,%.0f,%.0f"):format(r[1], r[2], r[3], r[4]) end))
    parts[#parts + 1] = "size=" .. str(try(function() local w, h = f:GetSize() return ("%s x %s"):format(str(w), str(h)) end))
    parts[#parts + 1] = "scale=" .. str(try(function() return f:GetScale() end))
    if t == "FontString" then
      parts[#parts + 1] = "txt=" .. str(try(function() return f:GetText() end))
      parts[#parts + 1] = "font=" .. str(try(function() local _, s = f:GetFont() return s end))
      parts[#parts + 1] = "sh=" .. str(try(function() return f:GetStringHeight() end))
      parts[#parts + 1] = "a=" .. str(try(function() return f:GetAlpha() end))
      parts[#parts + 1] = "shown=" .. str(try(function() return f:IsShown() end))    end
    for i = 1, tonumber(try(function() return f:GetNumPoints() end)) or 0 do
      parts[#parts + 1] = str(try(function()
        local p, rel, rp, x, y = f:GetPoint(i)
        return ("%s>%s.%s(%s,%s)"):format(str(p), rel and str(try(function() return rel:GetName() or rel:GetObjectType() end)) or "nil", str(rp), str(x), str(y))
      end))
    end
    for i, v in ipairs(parts) do parts[i] = str(v) end
    out[#out + 1] = table.concat(parts, " ")
  end
  local function walk(f, depth)
    line(f, depth)
    if depth > 8 then return end
    local regs = { try(function() return f:GetRegions() end) }
    for _, x in ipairs(type(regs[1]) == "table" and { f:GetRegions() } or {}) do line(x, depth + 1) end
    local ok, kids = pcall(function() return { f:GetChildren() } end)
    for _, c in ipairs(ok and kids or {}) do walk(c, depth + 1) end
  end
  out[#out + 1] = "at " .. date("%H:%M:%S")
  WindwardUIDB.probe = out
  for _, u in ipairs({ "target", "softenemy", "softinteract" }) do
    local ok, p = pcall(C_NamePlate.GetNamePlateForUnit, u)
    out[#out + 1] = "unit " .. u .. " exists=" .. str(UnitExists(u)) .. " plate=" .. str(ok and p) .. " " .. str(not ok and p or "")
    if ok and p then
      local fine, err = pcall(walk, p, 1)
      if not fine then out[#out + 1] = "WALK ERR " .. str(err) end
    end
  end
  out[#out + 1] = "cvars " .. str(try(function() return GetCVar("nameplateGlobalScale") end)) .. " " .. str(try(function() return UIParent:GetEffectiveScale() end))
  local p = _G.WindwardUIPrompt
  if p then line(p, 0) end
  WindwardUIDB.probe = out
  if not quiet then print("WindwardUI: " .. #out .. " lines about the nameplates, saved at the next reload.") end
end
-- the nameplate of a unit, if it is to be seen
function ns.plateOf(unit)
  local ok, p = pcall(C_NamePlate.GetNamePlateForUnit, unit)
  if ok and p and seen(p) then return p end
end
-------------------------------------------------------------------------------
-- The windows that are open
-------------------------------------------------------------------------------
-- parts of the screen the controller can be put on: no windows
local PART = { ObjectiveTrackerFrame = true, BuffFrame = true, DebuffFrame = true, GamepadMainActionBarFrame = true }
local bags, bagsAt = {}, 0
-- Baganator's windows are named by their skin
local function findBags()
  if GetTime() < bagsAt then return end
  bagsAt = GetTime() + 10
  if not C_AddOns.IsAddOnLoaded("Baganator") then return end
  for _, f in ipairs({ UIParent:GetChildren() }) do
    local n = not f:IsForbidden() and f:GetName()
    if n and n:find("^Baganator_%a+View%a*Frame") then bags[n] = f end
  end
end
-- the controller's button hints hang from a window: as far as they reach
local function hints(f, r)
  pcall(function()
    for _, c in ipairs({ f:GetChildren() }) do
      local p = not c:IsForbidden() and type(c.promptMap) == "table" and c.promptContainerFrame
      local x = p and seen(p) and rect(p)
      if x then r[1], r[2], r[3], r[4] = math.min(r[1], x[1]), math.min(r[2], x[2]), math.max(r[3], x[3]), math.max(r[4], x[4]) end
    end
  end)
end
local function windows()
  local list, had = {}, {}
  local W, H = UIParent:GetWidth(), UIParent:GetHeight()
  local function add(f)
    if not seen(f) or had[f] then return end
    local a = f:GetEffectiveAlpha()
    if not secret(a) and a < 0.05 then return end
    local n = f.GetName and f:GetName()
    if n and (PART[n] or n:find("^ChatFrame")) then return end
    had[f] = true
    local r = rect(f)
    if not r or r[3] - r[1] < H * 0.05 or r[4] - r[2] < H * 0.033 then return end
    if r[3] - r[1] > W * 0.8 and r[4] - r[2] > H * 0.8 then return end -- the whole screen: over everything anyway
    hints(f, r)
    local e = edge()
    list[#list + 1] = { r[1] - e, r[2] - e, r[3] + e, r[4] + e,
      hint = n == "WindwardUIShortcuts" or nil }
  end
  local m = GamepadMode and GamepadMode.FrameControlsManager
  for _, f in ipairs(m and m.shownFrames or {}) do add(f) end
  for n in pairs(UIPanelWindows or {}) do add(_G[n]) end
  for _, n in ipairs(UISpecialFrames or {}) do add(_G[n]) end -- the windows of other addons that Escape closes
  for _, n in ipairs(ns.catalog.WINDOWS) do add(_G[n]) end
  findBags()
  for _, f in pairs(bags) do add(f) end
  return list
end

-------------------------------------------------------------------------------
-- What steps aside
-------------------------------------------------------------------------------
local list, listAt = {}, 0
local function elements()
  if GetTime() < listAt then return list end
  listAt, list = GetTime() + 3, {}
  local had = {}
  local function add(f)
    if type(f) == "table" and f.SetAlpha and not had[f] and not (f.IsForbidden and f:IsForbidden()) then
      had[f] = true
      list[#list + 1] = f
    end
  end
  for k, names in pairs(ns.NAMES or {}) do
    if not ns.catalog.STAY[k] then for _, n in ipairs(names) do add(_G[n]) end end
  end
  for _, n in ipairs(ns.catalog.ALSO) do add(_G[n]) end
  add(ns.arrowFrame and ns.arrowFrame())
  for _, f in ipairs({ UIParent:GetChildren() }) do
    local n = not f:IsForbidden() and f:GetName()
    if n and ns.catalog.like(n, ns.catalog.ALSO_LIKE) then add(f) end
  end
  return list
end

local function hits(r, wins, f)
  for _, w in ipairs(wins) do
    -- the ability ring reaches far over what is seen of it, and shows what the hints are about
    if ns.overlap(r, w) and not (w.hint and f == GamepadMainActionBarFrame) then return true end
  end
end
local chatWas
local function chat(wins)
  local f, hide = _G.ChatFrame1, false
  local r = #wins > 0 and f and rect(f)
  if r then
    local p = ns.chatPad() -- with its tabs and its line
    if p then r[1], r[2], r[3], r[4] = r[1] - p[1], r[2] - p[2], r[3] + p[3], r[4] + p[4] end
    hide = hits(r, wins) or false
  end
  if hide ~= chatWas then
    chatWas = hide
    ns.emit("chatAway", hide)
  end
end

-- a free place for something of this size, near (x, y), clear of what is on the screen. skip: what it may be over
function ns.spot(x, y, w, h, skip)
  local taken = {}
  for _, o in ipairs(windows()) do if not o.hint then taken[#taken + 1] = o end end
  for _, f in ipairs(elements()) do
    local r = f ~= skip and f ~= GamepadMainActionBarFrame and f:IsVisible() and rect(f)
    if r and r[3] - r[1] > 4 and r[4] - r[2] > 4 and ns.stage.own(f) > 0.05 and ns.seen(f) then taken[#taken + 1] = r end
  end
  taken[#taken + 1] = ns.ringAt
  -- the chat is talked in, not covered
  local c, p = _G.ChatFrame1, ns.chatPad and ns.chatPad()
  local r = p and c and c:IsVisible() and ns.seen(c) and rect(c)
  if r then taken[#taken + 1] = { r[1] - p[1], r[2] - p[2], r[3] + p[3], r[4] + p[4] } end
  return ns.beside({ x, y, x + w, y + h }, taken, UIParent:GetWidth(), UIParent:GetHeight())
end
-- whether a rectangle is over something on the screen
function ns.covers(r)
  for _, f in ipairs(elements()) do
    local o = f ~= GamepadMainActionBarFrame and f:IsVisible() and ns.stage.own(f) > 0.05 and rect(f)
    if o and o[3] - o[1] > 4 and o[4] - o[2] > 4 and ns.overlap(r, o) and ns.seen(f) then return true end
  end
  return ns.ringAt and ns.overlap(r, ns.ringAt) or false
end

-- something is out of sight for a window right now
function ns.madeRoom() return chatWas or ns.stage.any("window") end
local open = 0
function ns.windowsOpen() return open > 0 end

local function work()
  local on = ns.on("room") and ns.on("layout")
  local wins = windows()
  open = 0
  for _, w in ipairs(wins) do if not w.hint then open = open + 1 end end
  if not on then wins = {} end
  chat(wins)
  if #wins == 0 then
    if ns.stage.any("window") then
      ns.stage.clear("window", nil, 0.15)
      if EllesmereUI and EllesmereUI.RequestVisibilityUpdate then EllesmereUI.RequestVisibilityUpdate() end
    end
    return
  end
  for _, f in ipairs(elements()) do
    local r = f:IsShown() and rect(f)
    if r and hits(r, wins, f) and not (f == ObjectiveTrackerFrame and ns.ask("trackerInUse")) then
      ns.stage.vote(f, "window", 0)
    else
      ns.stage.vote(f, "window", nil, 0.15)
    end
  end
end
C_Timer.NewTicker(0.1, ns.guard("room", work))
ns.answer("windowsOpen", ns.windowsOpen)
ns.answer("madeRoom", ns.madeRoom)

-------------------------------------------------------------------------------
-- The recorder (off until turned on: /wui record on). What is on the screen, kept for whoever improves the layout:
-- every few seconds, and at the moments that matter (a fight starts or ends, a new target), every visible frame of the
-- interface with its place, layer and how visible it is, the nameplates, and where this addon put each element. The
-- game writes it to SavedVariables\WindwardUI.lua at /reload or logout; /wui record save does a /reload for that.
-------------------------------------------------------------------------------
local REC_EVERY, REC_KEEP, REC_FIGHT = 3, 30, 12
local recLast = -99
local function recFrame(f, path, out, depth)
  if not seen(f) then return end
  local r = rect(f)
  if r and r[3] - r[1] >= 2 and r[4] - r[2] >= 2 then
    local ok, strata, lvl, a = pcall(function() return f:GetFrameStrata(), f:GetFrameLevel(), f.GetEffectiveAlpha and f:GetEffectiveAlpha() or f:GetAlpha() end)
    if ok and type(a) == "number" and not secret(a) and a > 0.02 then
      out[#out + 1] = ("%s %.0f,%.0f,%.0f,%.0f %s %s %.2f"):format(path, r[1], r[2], r[3], r[4], tostring(strata), tostring(lvl), a)
    end
  end
  if depth >= 2 then return end
  local ok, kids = pcall(function() return { f:GetChildren() } end)
  for i, c in ipairs(ok and kids or {}) do
    local okn, n = pcall(c.GetName, c)
    recFrame(c, okn and type(n) == "string" and not secret(n) and n or (path .. "." .. i), out, depth + 1)
  end
end
local function snapshot(why)
  local db = WindwardUIDB.recorder
  local s = { at = date("%Y-%m-%d %H:%M:%S"), why = why, fight = InCombatLockdown() or false,
    screen = ("%.0fx%.0f scale %.3f"):format(UIParent:GetWidth(), UIParent:GetHeight(), UIParent:GetEffectiveScale()),
    pad = livePad and livePad() or false, frames = {}, plates = {}, placed = {} }
  local ok, kids = pcall(function() return { UIParent:GetChildren() } end)
  for i, c in ipairs(ok and kids or {}) do
    local okn, n = pcall(c.GetName, c)
    recFrame(c, okn and type(n) == "string" and not secret(n) and n or ("UIParent." .. i), s.frames, 1)
  end
  for _, p in ipairs(C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}) do
    local r = rect(p)
    local u = p.namePlateUnitToken
    local name = u and UnitName(u)
    if r then
      s.plates[#s.plates + 1] = ("%s%s %.0f,%.0f,%.0f,%.0f"):format(type(name) == "string" and not secret(name) and name or "?",
        u and UnitIsUnit(u, "target") and " [target]" or "", r[1], r[2], r[3], r[4])
    end
  end
  for k, v in pairs(ns.lastOut or {}) do
    if type(v) == "table" and type(v[1]) == "number" then s.placed[#s.placed + 1] = ("%s %.0f,%.0f %.0fx%.0f"):format(k, v[1], v[2], v[3], v[4]) end
  end
  local list = s.fight and db.fights or db.snaps
  list[#list + 1] = s
  while #list > (s.fight and REC_FIGHT or REC_KEEP) do table.remove(list, 1) end
end
local function recOn() return type(WindwardUIDB) == "table" and type(WindwardUIDB.recorder) == "table" and WindwardUIDB.recorder.on end
function ns.record(arg)
  WindwardUIDB.recorder = type(WindwardUIDB.recorder) == "table" and WindwardUIDB.recorder or { snaps = {}, fights = {} }
  local db = WindwardUIDB.recorder
  db.snaps, db.fights = db.snaps or {}, db.fights or {}
  if arg == "on" or arg == "off" then db.on = arg == "on"
  elseif arg == "clear" then db.snaps, db.fights = {}, {}
  elseif arg == "save" then snapshot("save"); ReloadUI() return
  else db.on = not db.on end
  print(("WindwardUI: recorder %s (%d snapshots, %d in fights). /wui record save writes them to SavedVariables\\WindwardUI.lua.")
    :format(db.on and "on" or "off", #db.snaps, #db.fights))
end
local function recTick(why)
  if not recOn() then return end
  local now = GetTime()
  if why == "tick" and now - recLast < REC_EVERY then return end
  if why ~= "tick" and now - recLast < 1 then return end
  recLast = now
  snapshot(why)
end
local rf = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED", "DISPLAY_SIZE_CHANGED", "LOOT_CLOSED" }) do rf:RegisterEvent(e) end
rf:SetScript("OnEvent", ns.guard("recorder", function(_, e) C_Timer.After(0.3, function() recTick(e) end) end))
C_Timer.NewTicker(1, ns.guard("recorder", function() recTick("tick") end))

-------------------------------------------------------------------------------
-- What was just looted (off until turned on: /wui loot on): with quick loot the window never opens, so each item comes up
-- here for a few seconds, one after another, with its picture, name and how many, just right of the middle.
-------------------------------------------------------------------------------
local LOOT_SHOW, LOOT_MAX = 5, 6
local feed = CreateFrame("Frame", "WindwardUILootFeed", UIParent)
feed:SetSize(320, 28 * LOOT_MAX)
feed:SetFrameStrata("MEDIUM")
local rows, live = {}, {}
local function row(i)
  if rows[i] then return rows[i] end
  local r = CreateFrame("Frame", nil, feed)
  r:SetSize(320, 26)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(24, 24)
  r.icon:SetPoint("LEFT")
  r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  r.text:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
  r.text:SetJustifyH("LEFT")
  rows[i] = r
  return r
end
local function lootOn() return type(WindwardUIDB) == "table" and WindwardUIDB.lootFeed == true end
-- just right of the middle, a little under it: in sight without looking away, beside the fight rather than on it
local function placeFeed()
  local W, H = UIParent:GetWidth(), UIParent:GetHeight()
  local u = math.max(1, ns.unit())
  feed:SetScale(u)
  feed:ClearAllPoints()
  feed:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", (W / 2 + W * 0.09) / u, (H * 0.47) / u)
end
local SLIDE, STAGGER = 0.25, 0.14
local function redraw()
  local now = GetTime()
  for i = #live, 1, -1 do if now - live[i].at > LOOT_SHOW then table.remove(live, i) end end
  local shown = 0
  for i = 1, LOOT_MAX do rows[i] = rows[i] or row(i) end
  for _, r in ipairs(rows) do r:Hide() end
  -- newest at the bottom, the older ones above it; each comes in from the side with a short glide, one after another
  local n = 0
  for i = #live, 1, -1 do
    local e = live[i]
    if now >= e.at then
      n = n + 1
      local r = rows[n]
      if not r then break end
      local t = math.min(1, (now - e.at) / SLIDE)
      local ease = 1 - (1 - t) * (1 - t)
      r:ClearAllPoints()
      r:SetPoint("BOTTOMLEFT", feed, "BOTTOMLEFT", 36 * (1 - ease), (n - 1) * 28)
      r.icon:SetTexture(e.icon)
      r.text:SetText(e.text)
      local left = LOOT_SHOW - (now - e.at)
      r:SetAlpha(math.min(ease, left / 0.6, 1))
      r:Show()
      shown = shown + 1
    end
  end
  feed:SetShown(#live > 0)
end
local function add(icon, text)
  if not lootOn() then return end
  if #live == 0 then placeFeed() end
  local now, last = GetTime(), live[#live]
  live[#live + 1] = { at = last and math.max(now, last.at + STAGGER) or now, icon = icon, text = text }
  while #live > LOOT_MAX do table.remove(live, 1) end
  redraw()
end
local lf = CreateFrame("Frame")
lf:RegisterEvent("CHAT_MSG_LOOT")
lf:RegisterEvent("CHAT_MSG_MONEY")
lf:SetScript("OnEvent", ns.guard("lootfeed", function(_, e, msg, ...)
  if type(msg) ~= "string" or secret(msg) then return end
  if e == "CHAT_MSG_MONEY" then
    add("Interface\\Icons\\INV_Misc_Coin_01", msg:gsub("^You loot ", ""):gsub("%.$", ""))
    return
  end
  local guid = select(11, ...)
  local me = UnitGUID("player")
  if guid and guid ~= "" and guid ~= me then return end
  if not guid or guid == "" then
    local who = select(4, ...) or select(1, ...)
    if type(who) == "string" and who ~= "" and Ambiguate(who, "short") ~= UnitName("player") then return end
  end
  local link = msg:match("|c%x+|Hitem:.-|h.-|h|r") or msg:match("|Hitem:.-|h.-|h")
  if not link then return end
  local n = tonumber(msg:match("x(%d+)%.?$")) or 1
  local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(link)) or (GetItemIcon and GetItemIcon(link)) or 134400
  add(icon, n > 1 and (link .. " x" .. n) or link)
end))
C_Timer.NewTicker(0.1, ns.guard("lootfeed", function() if #live > 0 then redraw() end end))
function ns.lootFeed(arg)
  if arg == "on" then WindwardUIDB.lootFeed = true elseif arg == "off" then WindwardUIDB.lootFeed = nil
  else WindwardUIDB.lootFeed = not lootOn() or nil end
  print(("WindwardUI: what you loot is shown for a few seconds: %s."):format(lootOn() and "on" or "off"))
end
