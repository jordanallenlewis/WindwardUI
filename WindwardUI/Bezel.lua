-- The minimap as a plain picture: its frame, its title and its buttons are there while the mouse is on it (a controller has
-- no use for them), and out of sight otherwise. Part of Autopilot; the Stage writes it, so all is given back when off.
local _, ns = ...
local OUT, IN = 0.5, 0.15
local map, parts, partsAt = nil, {}, -99
local function find()
  local f = _G.OpenMapMinimapFrame
  if not (type(f) == "table" and f.IsVisible and f:IsVisible()) then return end
  if map == f and GetTime() < partsAt then return f end
  map, parts, partsAt = f, {}, GetTime() + 3
  local w, h = f:GetWidth() * 0.7, f:GetHeight() * 0.7
  for _, c in ipairs({ f:GetChildren() }) do
    -- what is as large as the map is the map, but for the backdrop of its frame
    if not c:IsForbidden() and (c == f.omBackdrop or c:GetWidth() < w or c:GetHeight() < h) then parts[#parts + 1] = c end
  end
  for _, r in ipairs({ f:GetRegions() }) do parts[#parts + 1] = r end
  if MinimapCluster then parts[#parts + 1] = MinimapCluster end
  return f
end
local shown, hiding = 0, false
C_Timer.NewTicker(0.1, ns.guard("bezel", function()
  local f = ns.on("bezel") and find()
  if not f then
    if hiding then
      hiding = false
      ns.stage.clear("bezel")
    end
    return
  end
  local tray = _G.OpenMapMinimapAddonTray
  local s = f:GetWidth() * 0.22 -- the buttons beside it
  if f:IsMouseOver(6, -6, -s, 6) and not ns.livePad() or tray and tray:IsShown() then shown = GetTime() end
  local away = GetTime() - shown > 0.3
  for _, p in ipairs(parts) do ns.stage.vote(p, "bezel", away and 0 or nil, away and OUT or IN) end
  hiding = true
end))
