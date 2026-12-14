-- Tracking of infinity chests (by unit_number), round-robin queue, rescan.
local settings_cache = require("scripts.settings_cache")
local chest_manager = require("scripts.chest_manager")

local M = {}

local CHEST_TYPE = "infinity-container"
M.MODES = {"auto", "circuit", "logistics", "off"}

local function is_mode(m)
  for _, v in ipairs(M.MODES) do if v == m then return true end end
  return false
end

function M.ensure_storage()
  storage.chests = storage.chests or {}
  storage.queue = storage.queue or {}
  storage.cursor = storage.cursor or 1
  storage.player_gui = storage.player_gui or {}
end

-- Tracks a chest. tags may carry cli_mode (blueprint). Returns the record or nil.
function M.add(entity, tags)
  if not (entity and entity.valid and entity.type == CHEST_TYPE) then return nil end
  local un = entity.unit_number
  if not un then return nil end
  local rec = storage.chests[un]
  if rec then
    rec.entity = entity
    return rec
  end
  local mode = tags and tags.cli_mode
  rec = {entity = entity, mode = is_mode(mode) and mode or "auto"}
  storage.chests[un] = rec
  storage.queue[#storage.queue + 1] = un
  script.register_on_object_destroyed(entity)
  return rec
end

function M.remove(unit_number)
  storage.chests[unit_number] = nil
  -- The queue entry is dropped lazily by the tick loop.
end

function M.get(unit_number)
  return storage.chests[unit_number]
end

function M.count()
  local n = 0
  for _ in pairs(storage.chests) do n = n + 1 end
  return n
end

-- Re-evaluates one chest now (mode change, new chest, settings change).
function M.update_now(rec)
  if rec.entity.valid then chest_manager.update(rec) end
end

function M.update_all()
  for un, rec in pairs(storage.chests) do
    if rec.entity.valid then
      chest_manager.update(rec)
    else
      storage.chests[un] = nil
    end
  end
end

-- Round-robin: ceil(#queue / interval) chests per tick, so each chest is seen at least
-- every `interval` ticks with a constant cost per tick.
function M.on_tick()
  local queue = storage.queue
  local n = #queue
  if n == 0 then return end
  local per = math.ceil(n / settings_cache.get().interval)
  for _ = 1, per do
    n = #queue
    if n == 0 then break end
    if storage.cursor > n then storage.cursor = 1 end
    local un = queue[storage.cursor]
    local rec = storage.chests[un]
    if not rec then
      table.remove(queue, storage.cursor)
    elseif not rec.entity.valid then
      storage.chests[un] = nil
      table.remove(queue, storage.cursor)
    else
      chest_manager.update(rec)
      storage.cursor = storage.cursor + 1
    end
  end
end

-- Full resynchronisation: finds chests on every surface, drops dead records.
function M.rescan()
  M.ensure_storage()
  for un, rec in pairs(storage.chests) do
    if not rec.entity.valid then storage.chests[un] = nil end
  end
  local found = 0
  for _, surface in pairs(game.surfaces) do
    for _, e in pairs(surface.find_entities_filtered{type = CHEST_TYPE}) do
      M.add(e)
      found = found + 1
    end
  end
  M.update_all()
  return found
end

return M
