-- Saved settings: what they look like, how they move from one version to the next, and the copy taken before they do.
--
-- Rules that keep an update from breaking anyone's layout:
--   * A key in SavedVariables is never renamed or given another meaning without a step in MIGRATE.
--   * SCHEMA goes up by one with each step. Steps run in order, once, after a copy of the settings is taken.
--   * Keys this version does not know are left alone, so going back to an older version and forward again loses nothing.
--   * Values are checked when read. A damaged one counts as not set.
--   * ENGINE (Place.lua) goes up when the solver would place the same interface differently. Layouts made by an older
--     engine are kept as they are until the player asks for a new arrangement.
local ADDON, ns = ...
ns.SCHEMA = 2

local MIGRATE = {
  -- 1.1: layouts and margins belong to a screen. The margin moves to the first screen seen (Screens.lua).
  -- Extras are off until turned on. They were on before: whoever has them keeps them.
  [2] = function(db)
    db.last = nil
    db.opt = db.opt or {}
    for _, k in ipairs({ "xptop", "focus", "map" }) do if db.opt[k] == nil then db.opt[k] = true end end
  end,
}

local function copyOf(v, depth)
  if type(v) ~= "table" then return v end
  local t = {}
  if (depth or 0) < 8 then for k, x in pairs(v) do t[k] = copyOf(x, (depth or 0) + 1) end end
  return t
end

-- returns true when the settings are usable (always, after this)
function ns.openStore()
  if type(WindwardUIDB) ~= "table" then WindwardUIDB = {} end
  if type(WindwardUICharDB) ~= "table" then WindwardUICharDB = {} end
  local db = WindwardUIDB
  for _, k in ipairs({ "opt", "screens", "padLog", "report", "want", "undo", "trips", "fonts", "starter" }) do
    if db[k] ~= nil and type(db[k]) ~= "table" then db[k] = nil end
  end
  for k, s in pairs(db.screens or {}) do
    if type(k) ~= "string" or not k:match("^%d+x%d+$") or type(s) ~= "table" then db.screens[k] = nil end
  end
  local new = next(db) == nil
  local from = new and ns.SCHEMA or tonumber(db.schema) or 1
  if from < ns.SCHEMA then
    db.backup = { schema = from, version = db.version, date = date("%Y-%m-%d %H:%M"), opt = copyOf(db.opt), margin = db.margin,
      screens = copyOf(db.screens), baseScale = db.baseScale }
    for n = from + 1, ns.SCHEMA do
      local ok, err = pcall(MIGRATE[n] or function() end, db)
      if not ok then ns.plog("migrate " .. n .. " ERR " .. tostring(err)) end
    end
  end
  -- settings written by a newer version keep its number: it must not run its steps on them twice
  db.schema = math.max(from, ns.SCHEMA)
  if new then db.welcome = "new" end -- until there is an answer (Welcome.lua)
  db.version = C_AddOns.GetAddOnMetadata(ADDON, "Version")
end

ns.copyOf = copyOf

function ns.restoreBackup()
  local k = WindwardUIDB.backup
  if type(k) ~= "table" then return false end
  WindwardUIDB.opt, WindwardUIDB.margin = copyOf(k.opt), k.margin
  if k.screens then WindwardUIDB.screens = copyOf(k.screens) end
  WindwardUIDB.baseScale = k.baseScale or WindwardUIDB.baseScale
  return true
end

function ns.number(v, lo, hi, default)
  if type(v) ~= "number" or v ~= v then return default end
  return math.max(lo, math.min(hi, v))
end
ns.hear("open", ns.openStore)
