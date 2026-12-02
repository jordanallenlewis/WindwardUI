-- With a controller, the camera over the shoulder. DynamicCam does the camera: it knows that the Gamepad UI holds the
-- character in the middle, and lets go of that while an offset is in use. WindwardUI gives it one situation of its own,
-- on only in the Gamepad UI and below every other situation, and takes it away again when the option is turned off.
local _, ns = ...
if not CreateFrame then return end

local NAME = "WindwardUI: controller"
-- to the side by zoom: over the shoulder up close, back to the middle further out, so the character stays in view
local CURVE = { { zoom = 0, value = 1.2 }, { zoom = 6, value = 1.2 }, { zoom = 15, value = 0 }, { zoom = 39, value = 0 } }
-- how far away it starts: half the Gamepad UI's own (about 6), close over the shoulder; the stick still zooms from there
local ZOOM = 3

local function ours(dc)
  for id, s in pairs(dc.db.profile.situations) do
    if type(s) == "table" and s.name == NAME then return id, s end
  end
end
local function copy(t)
  local o = {}
  for i, p in ipairs(t) do o[i] = { zoom = p.zoom, value = p.value } end
  return o
end
local function apply()
  local dc = _G.DynamicCam
  if not (type(dc) == "table" and dc.db and dc.db.profile and type(dc.db.profile.situations) == "table" and dc.CreateCustomSituation) then return end
  local id, s = ours(dc)
  if ns.on("camera") then
    if not id then s, id = dc:CreateCustomSituation(NAME) end
    if not s then return end
    s.enabled, s.priority, s.delay = true, 5, 0
    s.events = { "PLAYER_ENTERING_WORLD" } -- the Gamepad UI is turned on or off with a reload
    s.condition = "return DynamicCam.IsGamepadUI and DynamicCam:IsGamepadUI() or false"
    s.situationSettings = type(s.situationSettings) == "table" and s.situationSettings or {}
    local ss = s.situationSettings
    ss.cvars = type(ss.cvars) == "table" and ss.cvars or {}
    ss.cvars.test_cameraOverShoulder = CURVE[1].value
    ss.cvarsZoomBased = type(ss.cvarsZoomBased) == "table" and ss.cvarsZoomBased or {}
    ss.cvarsZoomBased.test_cameraOverShoulder = { enabled = true, points = copy(CURVE) }
    s.viewZoom = { enabled = true, viewZoomType = "zoom", zoomType = "set", zoomValue = ZOOM, zoomTimeIsMax = false }
    s.transitionTime = { timeToEnter = 0.5, timeToExit = 0.5 }
    if dc.UpdateSituation then dc:UpdateSituation(id) end
    if dc.EvaluateSituations then dc:EvaluateSituations() end
  elseif id and dc.DeleteCustomSituation then
    dc:DeleteCustomSituation(id)
    if dc.EvaluateSituations then dc:EvaluateSituations() end
  end
end
local applying = ns.guard("camera", apply)
-- As it loads, the Gamepad UI puts the camera back where it last was, over DynamicCam's start: once it has, the camera
-- comes in over the shoulder. Only after a login or a reload; a loading screen leaves the player's zoom alone.
local function closeIn()
  if not (ns.on("camera") and ns.livePad() and type(_G.DynamicCam) == "table") then return end
  local z = GetCameraZoom and GetCameraZoom()
  if type(z) == "number" and z > ZOOM + 0.2 and CameraZoomIn then CameraZoomIn(z - ZOOM) end
end
local closing = ns.guard("camera", closeIn)
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function(_, _, login, reload)
  C_Timer.After(2, applying)
  if login or reload then C_Timer.After(3, closing) end
end)
ns.hear("set", function(key) if key == "camera" then applying() end end)
