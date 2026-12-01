-- Screens people play on: how large they are and how far away they are held or stood. The game knows only its resolution,
-- and one resolution can be many screens: what is recognized is taken as it is, the rest is the likeliest, and the player's
-- word (Screens page, first question) goes before both.
--
-- Distances in centimeters: phones 32 (measured 32 to 36 in two studies), tablets 40 (29 to 46), handhelds 35 (30 is what
-- Valve tests with), laptops 55 (50 to 60), monitors 62 to 75 with their size (61 measured, 50 to 80), televisions 270
-- (median of the BBC's surveys: 270 and 263).
-- dense: how far the interface may be thinned out there to make room for larger letters (Comfort.lua)
local _, ns = ...

ns.KINDS = {
  phone = { "Phone", 6.3, 32, 3 }, duo = { "iPhone Duo", 7.6, 35, 3 }, handheld = { "Handheld", 8, 35, 2 }, tablet = { "Tablet", 11, 40, 2 },
  laptop = { "Laptop", 15.6, 55, 1 }, monitor = { "Monitor", 27, 65, 1 }, tv = { "TV", 55, 270, 2 },
}
ns.KIND_ORDER = { "phone", "duo", "handheld", "tablet", "laptop", "monitor", "tv" }

-- exact resolutions, the long side first: kind, inches, and what of the picture a camera island takes at the middle of a
-- short side (share of the width, share of the height), and how round the corners are (share of the height)
local IPHONE = { 0.071, 0.34, 0.045 }
local KNOWN = {
  -- iPhones
  ["2622x1206"] = { "phone", 6.3, IPHONE }, ["2868x1320"] = { "phone", 6.9, IPHONE }, ["2736x1260"] = { "phone", 6.5, IPHONE },
  ["2556x1179"] = { "phone", 6.1, IPHONE }, ["2796x1290"] = { "phone", 6.7, IPHONE }, ["2532x1170"] = { "phone", 6.1, IPHONE },
  ["2778x1284"] = { "phone", 6.7, IPHONE }, ["2436x1125"] = { "phone", 5.8, IPHONE }, ["2688x1242"] = { "phone", 6.5, IPHONE },
  ["1792x828"] = { "phone", 6.1, IPHONE }, ["2340x1080"] = { "phone", 6.1, IPHONE }, ["1334x750"] = { "phone", 4.7 },
  -- iPhone Duo: closed, open, and open as iOS draws it
  ["2034x1398"] = { "phone", 5.4, { 0.124, 0.36, 0.05 } }, ["2670x1878"] = { "duo", 7.6, { 0.088, 0.28, 0.035 } },
  ["2853x2007"] = { "duo", 7.6, { 0.088, 0.28, 0.035 } },
  -- iPads
  ["2360x1640"] = { "tablet", 10.9 }, ["2388x1668"] = { "tablet", 11 }, ["2420x1668"] = { "tablet", 11 }, ["2732x2048"] = { "tablet", 12.9 },
  ["2752x2064"] = { "tablet", 13 }, ["2266x1488"] = { "tablet", 8.3 }, ["2160x1620"] = { "tablet", 10.2 }, ["2224x1668"] = { "tablet", 10.5 },
  ["2048x1536"] = { "tablet", 9.7 },
  -- handhelds
  ["1280x800"] = { "handheld", 7.4, nil, true }, ["1920x1200"] = { "handheld", 8, nil, true }, ["1280x720"] = { "handheld", 7, nil, true },
  -- laptops and monitors
  ["1366x768"] = { "laptop", 15.6 }, ["2560x1600"] = { "laptop", 16, nil, true }, ["2880x1800"] = { "laptop", 15.4 }, ["3024x1964"] = { "laptop", 14.2 },
  ["1920x1080"] = { "monitor", 24, nil, true, 62 }, ["2560x1440"] = { "monitor", 27, nil, true }, ["3840x2160"] = { "monitor", 27, nil, true },
  ["2560x1080"] = { "monitor", 29, nil, true, 65 }, ["3440x1440"] = { "monitor", 34, nil, nil, 70 }, ["3840x1600"] = { "monitor", 38, nil, nil, 72 },
  ["5120x1440"] = { "monitor", 49, nil, nil, 75 }, ["5120x2160"] = { "monitor", 40, nil, nil, 72 },
}
local function near(r, v, d) return math.abs(r - v) < d end

-- w, h: the resolution; pad: a controller is in use; chosen: what the player said it is
function ns.device(w, h, pad, chosen)
  if not w or not h or w < 1 or h < 1 then w, h = 1920, 1080 end
  local long, short = math.max(w, h), math.min(w, h)
  local k = KNOWN[long .. "x" .. short]
  local kind, diag, cut, guess, cm
  if k then
    kind, diag, cut, guess, cm = k[1], k[2], k[3], k[4] or false, k[5]
    -- a small 16:10 or 16:9 picture: in the hands with a controller, on a desk without one
    if guess and kind == "handheld" and not pad then kind, diag = short <= 800 and "laptop" or "monitor", short <= 800 and 14 or 24 end
  else
    local r = long / short
    guess = true
    if near(r, 2034 / 1398, 0.003) then kind, diag = "phone", 5.4 -- the Duo closed, at another size
    elseif near(r, 2670 / 1878, 0.003) then kind, diag = "duo", 7.6
    elseif r > 1.93 and r < 2.28 and short <= 1500 then kind, diag = "phone", 6.3 -- 18:9 to 20:9: phones, with or without the island
    elseif r < 1.36 and short >= 1400 then kind, diag = "tablet", 11
    elseif r < 1.36 then kind, diag = "monitor", 19
    elseif short <= 800 then
      kind, diag = pad and "handheld" or "laptop", pad and 7.4 or 14
    else
      kind, diag = "monitor", r > 3 and 49 or r > 2.28 and 34 or short <= 1100 and 24 or 27
    end
  end
  if chosen and ns.KINDS[chosen] then
    guess = false
    if chosen ~= kind then
      kind, cm, cut = chosen, nil, nil
      diag = ns.KINDS[chosen][2]
      if chosen == "monitor" then diag = short <= 1100 and 24 or long / short > 3 and 49 or long / short > 2.28 and 34 or 27 end
    end
  end
  local d = ns.KINDS[kind]
  return { kind = kind, name = d[1], diag = diag, cm = cm or d[3], dense = d[4], guess = guess, island = cut and { cut[1], cut[2] } or nil,
    corner = cut and cut[3] or 0, mm = diag * 25.4 * short / math.sqrt(long * long + short * short), cut = cut and true or false }
end
