-- Shortest Path Forever's route on OpenMap's map for the controller. That map is a picture of its own over the game's, so
-- what Shortest Path draws on the game's map is under it. The way is read from that line, where it is on the picture from
-- OpenMap's API; neither is written to. Off until turned on.
local _, ns = ...
local livePad = ns.livePad
local layer, host, goalDot, key, drawn
local lines, legs, nextLook = {}, {}, 0

-- OpenMap's picture: the child of the world map that covers its scroll frame, and the canvas in it
local function picture()
  local m = WorldMapFrame
  local sc = m and m.ScrollContainer
  if not (sc and m:IsShown()) then return end
  for _, c in ipairs({ m:GetChildren() }) do
    if c ~= sc and c:IsShown() and c.DoesClipChildren and c:DoesClipChildren() then
      local _, rel = c:GetPoint(1)
      local canvas = rel == sc and c:GetChildren()
      if canvas and canvas:GetWidth() > 100 then return canvas end
    end
  end
end

-- a place (a map and where on it) as a point of the picture, 0 to 1 across and down
local function at(p)
  if type(p) ~= "table" then return end
  local u, v = OpenMapAPI.WorldFromMap(p.map, p.x, p.y)
  if type(u) == "number" and type(v) == "number" then return u, v end
end

-- the route as straight pieces: { u1, v1, u2, v2, whether it is walked }
function ns.routePieces(list, where)
  local out, last = {}, nil
  for _, leg in ipairs(list) do
    local from
    for _, p in ipairs(leg.way or { leg.from, leg.to }) do
      local u, v = where(p)
      if u then
        if from then out[#out + 1] = { from[1], from[2], u, v, leg.walk } end
        from = { u, v }
        last = from
      end
    end
  end
  return out, last
end

local function thickness()
  local k = host:GetScale()
  if k <= 0 or drawn == k then return end
  drawn = k
  for _, l in ipairs(lines) do
    l[1]:SetThickness(6 / k)
    l[2]:SetThickness(3 / k)
  end
  goalDot:SetSize(16 / k, 16 / k)
end

local function draw()
  local list, last = ns.routePieces(legs, at)
  local W, H = host:GetWidth(), host:GetHeight()
  for n, p in ipairs(list) do
    local l = lines[n]
    if not l then
      l = { layer:CreateLine(nil, "ARTWORK", nil, 1), layer:CreateLine(nil, "ARTWORK", nil, 2) }
      l[1]:SetColorTexture(0, 0, 0, 0.75)
      lines[n] = l
    end
    l[2]:SetColorTexture(1, 0.82, 0, p[5] and 1 or 0.45)
    for _, x in ipairs(l) do
      x:SetStartPoint("TOPLEFT", layer, p[1] * W, -p[2] * H)
      x:SetEndPoint("TOPLEFT", layer, p[3] * W, -p[4] * H)
      x:Show()
    end
  end
  for i = #list + 1, #lines do
    lines[i][1]:Hide()
    lines[i][2]:Hide()
  end
  if last then
    goalDot:ClearAllPoints()
    goalDot:SetPoint("CENTER", layer, "TOPLEFT", last[1] * W, -last[2] * H)
  end
  goalDot:SetShown(last ~= nil)
  drawn = nil
  thickness()
end

-- the line Shortest Path has drawn on the game's map underneath: its frame there holds the points of the way
local pin
local function findPin(f, depth)
  for _, c in ipairs({ f:GetChildren() }) do
    if type(c.paths) == "table" and c.underlines and not c.strokes then return c end
    local found = depth > 1 and findPin(c, depth - 1)
    if found then return found end
  end
end
-- a point of the game's world (continent and yards) as a place on a map
local function place(p)
  if type(p) ~= "table" or type(p.map) ~= "number" or type(p.x) ~= "number" or type(p.y) ~= "number" then return end
  local id, pos = C_Map.GetMapPosFromWorldPos(p.map, CreateVector2D(p.x, p.y))
  if not id or not pos then return end
  local x, y = pos:GetXY()
  return { map = id, x = x, y = y }
end

local function look(opened)
  local m = WorldMapFrame
  if not (pin and type(pin.paths) == "table") then pin = findPin(m.ScrollContainer.Child, 4) end
  local paths = pin and pin:IsShown() and pin.paths or nil
  if paths ~= key or opened then
    key, legs = paths, {}
    for i, path in ipairs(paths or {}) do
      local way = {}
      for _, p in ipairs(type(path.points) == "table" and path.points or {}) do way[#way + 1] = place(p) end
      legs[i] = { way = way, walk = path.mode == "walk" }
    end
    draw()
  end
end

local function tick()
  local on = livePad() and ns.on("route") and type(OpenMapAPI) == "table" and OpenMapAPI.major == 1 and C_AddOns.IsAddOnLoaded("ShortestPathForever")
  local c = on and picture()
  if not c then
    if layer then layer:Hide() end
    return
  end
  local opened = not layer or not layer:IsShown() or host ~= c
  if not layer then
    layer = CreateFrame("Frame") -- the map as parent only afterwards: the controller interface follows frames made under it
    goalDot = layer:CreateTexture(nil, "OVERLAY")
    goalDot:SetTexture("Interface\\AddOns\\WindwardUI\\Media\\knob")
    goalDot:SetVertexColor(1, 0.82, 0)
  end
  if opened then
    host = c
    layer:SetParent(c)
    layer:SetAllPoints(c)
    layer:SetFrameLevel(math.min(9900, (OpenMapAPI.ArtTopLevel() or c:GetFrameLevel() + 90) + 1))
    layer:Show()
  end
  if opened or GetTime() >= nextLook then
    nextLook = GetTime() + 1
    look(opened)
  end
  thickness()
end
C_Timer.NewTicker(0.1, ns.guard("route", function() if layer or WorldMapFrame and WorldMapFrame:IsShown() then tick() end end))

-- Addons that draw on the minimap ask GetMinimapShape whether it is square, and take it for round when nobody answers:
-- routes and pins then end on a circle inside a square map. OpenMap's minimap does not answer, so it is done for it.
local function shape()
  local db = _G.OpenMapMinimapDB
  return type(db) == "table" and db.shape == "square" and "SQUARE" or "ROUND"
end
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
  if C_AddOns.IsAddOnLoaded("OpenMapMinimap") and not GetMinimapShape then GetMinimapShape = shape end
end)
