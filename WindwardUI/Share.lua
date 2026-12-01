-- Layout codes: a setup as one short line of text, to post, send and paste. Everything is checked when read, nothing
-- in a code is ever run, and what it says about one screen is fitted to the screen it is used on.
--
--   WUI1-<settings>-<checksum>
--   settings (base 64): fields separated by ";"
--     m20              screen margin
--     s640             interface size, thousandths
--     oLX              options; a letter is an option, capital = on
--     p<letter>h,v,x,y an element placed by hand: side (0 left/bottom, 1 middle, 2 right/top) and distance from it
-- A letter is never given another meaning. Fields and letters this version does not know are skipped.
local _, ns = ...
local ALPHA = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+_"
local OPTION = { L = "layout", X = "xptop" }
local ELEMENT = { a = "buffs", b = "debuffs", c = "queue", d = "durability", e = "dm1", f = "dm2", g = "boss", h = "tot", i = "party",
  j = "group", k = "rolls", l = "focus", m = "errors", n = "tip", o = "speech", p = "arrow", q = "compass" }
ns.PLACEABLE = {}
for _, k in pairs(ELEMENT) do ns.PLACEABLE[k] = true end

local function b64(s)
  local out, v, bits = {}, 0, 0
  for i = 1, #s do
    v, bits = (v * 256 + s:byte(i)) % 16777216, bits + 8
    while bits >= 6 do
      bits = bits - 6
      local n = math.floor(v / 2 ^ bits) % 64 + 1
      out[#out + 1] = ALPHA:sub(n, n)
    end
  end
  if bits > 0 then
    local n = (v * 2 ^ (6 - bits)) % 64 + 1
    out[#out + 1] = ALPHA:sub(n, n)
  end
  return table.concat(out)
end
local function unb64(s)
  local out, v, bits = {}, 0, 0
  for i = 1, #s do
    local n = ALPHA:find(s:sub(i, i), 1, true)
    if not n then return end
    v, bits = (v * 64 + n - 1) % 16777216, bits + 6
    if bits >= 8 then
      bits = bits - 8
      out[#out + 1] = string.char(math.floor(v / 2 ^ bits) % 256)
    end
  end
  return table.concat(out)
end
local function sum(s)
  local h = 5381
  for i = 1, #s do h = (h * 33 + s:byte(i)) % 65521 end
  return ("%04x"):format(h)
end

local function whole(v) return math.floor(v + 0.5) end
-- one hand-made place, or nil when it is damaged
function ns.checkPlace(w)
  if type(w) ~= "table" then return end
  for i = 1, 4 do if type(w[i]) ~= "number" or w[i] ~= w[i] then return end end
  local h, v = w[1], w[2]
  if (h ~= 0 and h ~= 1 and h ~= 2) or (v ~= 0 and v ~= 1 and v ~= 2) then return end
  if math.abs(w[3]) > 4000 or math.abs(w[4]) > 4000 then return end
  return { h, v, w[3], w[4] }
end

function ns.encode(t)
  local f = {}
  if t.margin then f[#f + 1] = "m" .. whole(t.margin) end
  if t.size then f[#f + 1] = "s" .. whole(t.size * 1000) end
  local o = {}
  for c, k in pairs(OPTION) do
    if t.opt and type(t.opt[k]) == "boolean" then o[#o + 1] = t.opt[k] and c or c:lower() end
  end
  table.sort(o)
  if #o > 0 then f[#f + 1] = "o" .. table.concat(o) end
  local p = {}
  for c, k in pairs(ELEMENT) do
    local w = ns.checkPlace(t.want and t.want[k])
    if w then p[#p + 1] = ("p%s%d,%d,%d,%d"):format(c, w[1], w[2], whole(w[3]), whole(w[4])) end
  end
  table.sort(p)
  for _, x in ipairs(p) do f[#f + 1] = x end
  local s = table.concat(f, ";")
  return "WUI1-" .. b64(s) .. "-" .. sum(s)
end

-- returns the setup, or nil and why not
function ns.decode(text)
  if type(text) ~= "string" or #text > 4000 then return nil, "no code" end
  local ver, body, check = text:match("WUI(%d+)%-([%w_%+]*)%-(%x%x%x%x)")
  if not ver then return nil, text:find("WUI%d") and "cut off" or "no code" end
  if ver ~= "1" then return nil, "newer" end
  local s = unb64(body)
  if not s or sum(s) ~= check:lower() then return nil, "cut off" end
  local t = { opt = {}, want = {}, count = 0 }
  for field in s:gmatch("[^;]+") do
    local c, v = field:sub(1, 1), field:sub(2)
    if c == "m" then t.margin = ns.number(tonumber(v), 0, 120, nil)
    elseif c == "s" then
      local n = tonumber(v)
      t.size = n and ns.number(n / 1000, 0.4, 1.15, nil)
    elseif c == "o" then
      for x in v:gmatch("%a") do
        local k = OPTION[x:upper()]
        if k then t.opt[k] = x == x:upper() end
      end
    elseif c == "p" then
      local k = ELEMENT[v:sub(1, 1)]
      local h, w, x, y = v:sub(2):match("^(%d),(%d),(%-?%d+),(%-?%d+)$")
      local place = h and ns.checkPlace({ tonumber(h), tonumber(w), tonumber(x), tonumber(y) })
      if k and place then
        if not t.want[k] then t.count = t.count + 1 end
        t.want[k] = place
      end
    end
  end
  return t
end

-- a rectangle as side and distance, so that it means the same on another screen
function ns.asPlace(W, H, x, y, w, h)
  local cx, cy = x + w / 2, y + h / 2
  local a = cx < W / 3 and 0 or cx > W * 2 / 3 and 2 or 1
  local b = cy < H / 3 and 0 or cy > H * 2 / 3 and 2 or 1
  return { a, b, a == 0 and x or a == 1 and cx - W / 2 or W - x - w, b == 0 and y or b == 1 and cy - H / 2 or H - y - h }
end

function ns.wants()
  local db, t, any = WindwardUIDB.want, {}, nil
  if type(db) ~= "table" then return end
  for k in pairs(ns.PLACEABLE) do
    local w = ns.checkPlace(db[k])
    if w then t[k] = w; any = true end
  end
  return any and t or nil
end

if not CreateFrame then return end -- codes alone, for tests outside the game

function ns.myCode()
  local want = ns.wants() or {}
  for k, w in pairs(ns.placedByHand and ns.ask("placedByHand") or {}) do want[k] = w end
  local opt = {}
  for _, k in pairs(OPTION) do opt[k] = ns.on(k) end
  return ns.encode({ margin = ns.margin(), size = UIParent:GetScale(), opt = opt, want = want })
end
function ns.useCode(t)
  local db = WindwardUIDB
  db.undo = { opt = ns.copyOf(db.opt) or {}, want = ns.copyOf(db.want) or {}, margin = ns.margin(), size = UIParent:GetScale(),
    key = ns.screenKey() }
  db.opt = db.opt or {}
  for k, v in pairs(t.opt) do db.opt[k] = v end
  for k in pairs(ns.PLACEABLE) do db.opt["el_" .. k] = nil end
  db.want = next(t.want) and t.want or nil
  if t.margin then ns.setMargin(t.margin) end
  if t.size and math.abs(t.size - UIParent:GetScale()) > 0.004 then ns.setSize(t.size) end
end
function ns.undoCode()
  local u = WindwardUIDB.undo
  if type(u) ~= "table" then return false end
  WindwardUIDB.opt = type(u.opt) == "table" and u.opt or nil
  WindwardUIDB.want = type(u.want) == "table" and next(u.want) and u.want or nil
  if u.key == ns.screenKey() then
    ns.setMargin(ns.number(u.margin, 0, 120, 20))
    local v = ns.number(u.size, 0.4, 1.15, nil)
    if v and math.abs(v - UIParent:GetScale()) > 0.004 then ns.setSize(v) end
  end
  WindwardUIDB.undo = nil
  return true
end
