local _, ns = ...
local plog, livePad = ns.plog, ns.livePad

-- Layout dump for tuning (/padscan): named top-level frames with their rects, into SavedVariables.
SLASH_PADSCAN1 = "/padscan"
SlashCmdList.PADSCAN = function()
  local out, W, H = {}, UIParent:GetWidth(), UIParent:GetHeight()
  out[1] = ("UIParent %.0fx%.0f scale %.3f"):format(W, H, UIParent:GetEffectiveScale())
  local us = UIParent:GetEffectiveScale()
  local f = EnumerateFrames()
  while f do
    local ok, line = pcall(function()
      if f:IsForbidden() then return end
      local n, p = f:GetName(), f:GetParent()
      local pn = p and p:GetName()
      local pad = n and n:find("Game[Pp]ad")
      local unit = n and (n:find("^EllesmereUIUnitFrames_") or n:find("^ERF_") or n:find("^EllesmereUIRaidFrames") or n:find("^EllesmereUIDM") or n:find("^EllesmereUIParty") or n:find("Boss%d$"))
      if not n or not (p == UIParent or pad or unit or (pn and pn:find("ManagedFrameContainer"))) then return end
      local l, b, w, h = f:GetRect()
      local k = f:GetEffectiveScale() / us
      local a, rel, rp, x, y = f:GetPoint(1)
      local pt = a and ("%s>%s.%s %.0f,%.0f"):format(a, tostring(rel and rel.GetName and rel:GetName() or rel and "?"), tostring(rp), x or 0, y or 0) or "nopoint"
      if not l then return end
      l, b, w, h = l * k, b * k, w * k, h * k
      if w < 8 or h < 8 or (w > W * 0.9 and h > H * 0.9) then return end
      return ("%s %s x%.0f y%.0f w%.0f h%.0f s%.2f a%.2f%s %s [%s] p=%s"):format(f:IsVisible() and "V" or "-", n, l, b, w, h, f:GetScale(), f:GetAlpha(),
        f:IsProtected() and " PROT" or "", pt, f:GetFrameStrata(), tostring(pn))
    end)
    if ok and line then out[#out + 1] = line end
    f = EnumerateFrames(f)
  end
  WindwardUIDB.scan = out
  print("padscan: " .. #out)
end

-- Who gets blamed for "Interface action failed" (read in padLog).
local blk = CreateFrame("Frame")
blk:RegisterEvent("ADDON_ACTION_BLOCKED"); blk:RegisterEvent("ADDON_ACTION_FORBIDDEN")
blk:SetScript("OnEvent", function(_, ev, a, fn) plog(ev .. " " .. tostring(a) .. " " .. tostring(fn)) end)

-- Fit any screen: UI height is the same number of units at every resolution, but the width follows the
-- aspect ratio, so a layout made for a wide screen can run past the sides of a narrower one. Every EllesmereUI-type
-- frame is kept on screen, whatever the size, and again when the display changes. Frames parked far away are left.
local FITPRE = { "^Ellesmere", "^EUI_", "^ERB_", "^ECME_", "^ERF_", "^EUF_", "^EAB_", "^EDM_", "^OpenMapMinimap", "^ForeverTracker" }
local function fit(why)
  if InCombatLockdown() or not ns.on("layout") then return end
  local W, H, us, n, names = UIParent:GetWidth(), UIParent:GetHeight(), UIParent:GetEffectiveScale(), 0, {}
  local f = EnumerateFrames()
  while f do
    pcall(function()
      if f:IsForbidden() then return end
      local nm = f:GetName()
      if not nm or f:GetParent() ~= UIParent or f:IsClampedToScreen() then return end
      local hit
      for _, p in ipairs(FITPRE) do if nm:find(p) then hit = true break end end
      if not hit then return end
      local l, b, w, h = f:GetRect()
      if not l or w < 8 or h < 4 then return end
      local k = f:GetEffectiveScale() / us
      l, b, w, h = l * k, b * k, w * k, h * k
      if w > W * 0.9 or h > H * 0.9 then return end
      local cx, cy = l + w / 2, b + h / 2
      if cx < -W / 2 or cx > W * 1.5 or cy < -H / 2 or cy > H * 1.5 then return end
      if l < -1 or b < -1 or l + w > W + 1 or b + h > H + 1 then
        f:SetClampedToScreen(true)
        n = n + 1; names[#names + 1] = nm
      end
    end)
    f = EnumerateFrames(f)
  end
  local pw, ph = GetPhysicalScreenSize()
  if n > 0 or why ~= "regen" then
    plog(("fit %s %dx%d ui %.0fx%.0f moved %d %s"):format(why, pw, ph, W, H, n, table.concat(names, ",")))
  end
end
local ft = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED", "GROUP_ROSTER_UPDATE", "PLAYER_REGEN_ENABLED" }) do ft:RegisterEvent(e) end
local ftPending
ft:SetScript("OnEvent", function(_, ev)
  local why = (ev == "PLAYER_REGEN_ENABLED" or ev == "GROUP_ROSTER_UPDATE") and "regen" or ev
  if ftPending then return end
  ftPending = true
  C_Timer.After(2, function() ftPending = nil; fit(why) end)
end)
