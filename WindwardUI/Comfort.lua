-- Sizes for the eye: how large letters look depends on the size of the screen and on how far away it is, not on pixels.
-- Measured in minutes of arc, as in ISO 9241-303: 16 at the least for text that is read, 20 to 22 preferred; 12 is what
-- Valve asks for on a handheld (9 pixels at 1280x800 and 30 cm) and the least here for labels.
--
-- What cannot be reached by size alone (a phone would need three times the letters) is made up for by thinning out: less
-- on the screen, larger. Then the text that is read gets larger still, by itself.
local _, ns = ...
ns.LABEL, ns.READ, ns.UPTO = 12.5, 16, 1.6 -- minutes of arc; how much text alone may grow
local LETTER, CAP, BASE, MOST = 12, 0.7, 0.64, 1.2 -- the game's smallest common text, capitals are this much of it, sizes of the interface
local RAD = math.pi / 180 / 60

-- minutes of arc a text of so many units has, on a screen mm high with H units, cm away
function ns.arc(units, H, mm, cm) return 2 * math.atan(units * CAP * mm / H / (cm * 10) / 2) / RAD end
-- the interface size at which the smallest text has so many
function ns.sizeFor(arc, mm, cm)
  local cap = 2 * cm * 10 * math.tan(arc * RAD / 2)
  return 768 * cap / (LETTER * CAP * mm)
end
-- how large a text must be, in units, to have READ
function ns.readable(size, mm, cm)
  local a = ns.arc(1, 768 / size, mm, cm)
  return ns.READ / a
end

-- dev: Devices.lua; clean(size, dense): whether everything fits. Returns the size, how thin, and the least size of text
-- that is read. Less is taken away before the size goes down by more than a little, never more than the device allows.
function ns.comfort(dev, clean)
  local want = math.max(BASE, math.min(MOST, ns.sizeFor(ns.LABEL, dev.mm, dev.cm)))
  want = math.floor(want * 50 + 0.5) / 50
  if want < BASE then want = BASE end
  local best, thin
  for d = 1, dev.dense do
    local v = want
    while v > BASE and not clean(v, d) do v = math.max(BASE, math.floor((v - 0.02) * 100 + 0.5) / 100) end
    if not best or v > best + 0.04 then best, thin = v, d end
    if v >= want - 0.005 then break end
  end
  return best, thin, ns.readable(best, dev.mm, dev.cm)
end
-- a text of so many units, made so large that it can be read, as far as it may grow
function ns.grown(units, read) return math.max(units, math.min(units * ns.UPTO, read or 0)) end
