-- How a lower layer speaks to a higher one without knowing it (docs/ARCHITECTURE.md; tests/run.py checks that no file uses
-- what a higher layer defines). emit tells, ask asks; nobody there is a nil. An error in a listener stays with it.
local _, ns = ...
local ears, answers = {}, {}
function ns.hear(what, fn)
  ears[what] = ears[what] or {}
  table.insert(ears[what], fn)
end
function ns.emit(what, ...)
  for _, fn in ipairs(ears[what] or {}) do
    local ok, err = pcall(fn, ...)
    if not ok then ns.plog(what .. " ERR " .. tostring(err)) end
  end
end
function ns.answer(what, fn) answers[what] = fn end
function ns.ask(what, ...)
  local fn = answers[what]
  if not fn then return end
  return fn(...)
end
