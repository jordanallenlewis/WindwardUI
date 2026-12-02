-- Facts: what is going on, asked of the game.
local _, ns = ...

-- the controller is in a window
function ns.padWindow()
  local m = GamepadMode and GamepadMode.FrameControlsManager
  return m and m.shownFrames and #m.shownFrames > 0 or false
end
