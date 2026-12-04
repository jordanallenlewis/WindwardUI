-- Better Forever XP in the colors of the game's world: the dark ground and bronze edge of its own panels, and Blizzard's
-- meaning kept (deep blue while rested, violet otherwise), only less bright than a screen's blue. Its own colors are its
-- own to set, so each color it sets is turned into ours as it sets it; what it set before WindwardUI loaded is set again.
-- Off: its own colors from the next reload.
local _, ns = ...
if not CreateFrame then return end

-- hue (0..1), saturation, value
local function hsv(r, g, b)
  local mx, mn = math.max(r, g, b), math.min(r, g, b)
  local d = mx - mn
  local h = 0
  if d > 0 then
    if mx == r then h = ((g - b) / d) % 6 elseif mx == g then h = (b - r) / d + 2 else h = (r - g) / d + 4 end
    h = h / 6
  end
  return h, mx > 0 and d / mx or 0, mx
end
local function rgb(h, s, v)
  local i = math.floor(h * 6) % 6
  local f = h * 6 - math.floor(h * 6)
  local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
  if i == 0 then return v, t, p elseif i == 1 then return q, v, p elseif i == 2 then return p, v, t
  elseif i == 3 then return p, q, v elseif i == 4 then return t, p, v end
  return v, p, q
end
-- one of its colors, as ours: blues and steels by how dark and how strong they are, violets, and the rest as they are
function ns.xpTint(r, g, b)
  local h, s, v = hsv(r, g, b)
  local deg = h * 360
  if deg >= 185 and deg <= 255 then
    if v < 0.13 and s < 0.8 then return rgb(34 / 360, 0.42, v * 0.95) end -- the empty track: dark ground
    if s < 0.5 then return rgb(38 / 360, math.min(0.45, s + 0.22), v) end -- steel: bronze
    return rgb(222 / 360, s * 0.84, v * 0.86) -- rested
  elseif deg > 255 and deg <= 320 and s > 0.3 then
    return rgb(284 / 360, s * 0.86, v * 0.88) -- not rested
  end
  return r, g, b
end

local done, busy = setmetatable({}, { __mode = "k" }), false
local function own(t)
  if done[t] or not t.SetGradient then return end
  done[t] = true
  hooksecurefunc(t, "SetGradient", function(self, o, a, b)
    if busy or not ns.on("xpcolor") or type(a) ~= "table" or type(b) ~= "table" or not a.GetRGBA then return end
    local ar, ag, ab, aa = a:GetRGBA()
    local br, bg, bb, ba = b:GetRGBA()
    ar, ag, ab = ns.xpTint(ar, ag, ab)
    br, bg, bb = ns.xpTint(br, bg, bb)
    busy = true
    pcall(self.SetGradient, self, o, CreateColor(ar, ag, ab, aa), CreateColor(br, bg, bb, ba))
    busy = false
  end)
  hooksecurefunc(t, "SetColorTexture", function(self, r, g, b, a)
    if busy or not ns.on("xpcolor") then return end
    local r2, g2, b2 = ns.xpTint(r, g, b)
    if r2 == r and g2 == g and b2 == b then return end
    busy = true
    pcall(self.SetColorTexture, self, r2, g2, b2, a)
    busy = false
  end)
end
local function walk(f, out)
  for _, r in ipairs({ f:GetRegions() }) do
    if r.GetObjectType and r:GetObjectType() == "Texture" then out[#out + 1] = r end
  end
  if f.GetStatusBarTexture then
    local t = f:GetStatusBarTexture()
    if t then out[#out + 1] = t end
  end
  for _, c in ipairs({ f:GetChildren() }) do walk(c, out) end
  return out
end

-- what it painted once, as it was made: in its own colors (version 8), set again through the hooks
local function grad(t, lo, hi)
  if t and t.SetGradient and CreateColor then
    t:SetColorTexture(1, 1, 1, 1)
    t:SetGradient("VERTICAL", CreateColor(lo[1], lo[2], lo[3], lo[4] or 1), CreateColor(hi[1], hi[2], hi[3], hi[4] or 1))
  end
end
local function made(bar)
  for _, r in ipairs({ bar:GetRegions() }) do
    if r:GetObjectType() == "Texture" and r:GetDrawLayer() == "BACKGROUND" and (r:GetWidth() or 0) > 2 then
      grad(r, { 0.006, 0.012, 0.022, 0.98 }, { 0.055, 0.077, 0.12, 0.98 })
    end
  end
  local kids = { bar:GetChildren() }
  local rested = kids[1]
  if rested and rested.GetStatusBarTexture then
    grad(rested:GetStatusBarTexture(), { 0.013, 0.042, 0.105 }, { 0.085, 0.17, 0.31 })
    for _, r in ipairs({ rested:GetRegions() }) do
      if r:GetObjectType() == "Texture" and r:GetDrawLayer() == "ARTWORK" then r:SetColorTexture(0.40, 0.58, 0.84, 0.16) end
    end
  end
  local fill = kids[2]
  if fill and fill.GetRegions then
    local art = {}
    for _, r in ipairs({ fill:GetRegions() }) do
      if r:GetObjectType() == "Texture" and r:GetDrawLayer() == "ARTWORK" then art[#art + 1] = r end
    end
    if art[2] then art[2]:SetColorTexture(0.015, 0.035, 0.075, 0.24) end
  end
  -- the steel edges: the rim around the tube and the trim of its round ends
  local edges = { { 0.40, 0.47, 0.58 }, { 0.28, 0.34, 0.44 }, { 0.30, 0.37, 0.47 }, { 0.30, 0.37, 0.47 } }
  for i = 3, #kids do
    local k = kids[i]
    local regions = { k:GetRegions() }
    local textures = true
    for _, r in ipairs(regions) do if r:GetObjectType() ~= "Texture" then textures = false end end
    if k:GetObjectType() == "Frame" and #regions == 6 and textures and #({ k:GetChildren() }) == 0 then
      for j = 1, 4 do regions[j]:SetColorTexture(edges[j][1], edges[j][2], edges[j][3], 0.96) end
    elseif k:GetObjectType() == "Frame" and #regions > 6 then
      local thin = true
      for _, r in ipairs(regions) do if r:GetObjectType() ~= "Texture" or (r:GetWidth() or 0) > 2 then thin = false break end end
      if thin then
        local h = bar:GetHeight() / 2
        for _, r in ipairs(regions) do
          local _, _, _, _, y = r:GetPoint(1)
          local c = (y or 0) > -h and edges[1] or edges[2]
          r:SetColorTexture(c[1], c[2], c[3], 0.96)
        end
      end
    end
  end
end
-- what it paints as XP changes (the round ends and the twenty marks) is painted again by a size it has for a moment
local function again()
  local db = _G.BetterForeverXPDB
  local cmd = SlashCmdList and SlashCmdList.BETTERFOREVERXP
  if type(db) ~= "table" or type(db.height) ~= "number" or type(cmd) ~= "function" then return end
  local h = db.height
  cmd("height " .. (h <= 24 and 30 or 16))
  cmd("height " .. h)
end

local bar
local function tint()
  if not ns.on("xpcolor") or bar or InCombatLockdown() then return end
  local b = _G.BetterForeverXPBar
  if not b then return end
  bar = b
  for _, t in ipairs(walk(b, {})) do own(t) end
  made(b)
  again()
end
local go = ns.guard("xp color", tint)
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", go)
ns.hear("set", function(k, v) if k == "xpcolor" and v then go() end end)
