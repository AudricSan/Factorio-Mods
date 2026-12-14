-- Per-chest state machine: effective mode, takeover, release, update.
local settings_cache = require("scripts.settings_cache")
local circuit_reader = require("scripts.circuit_reader")
local logistics_reader = require("scripts.logistics_reader")
local filter_manager = require("scripts.filter_manager")

local M = {}

-- Ticks to wait after read_contents=false before trusting the signals: the network still
-- carries the chest's own contents (and the 800 = 500 + 300 loop of the audit) for a moment.
local SETTLE_TICKS = 2

local function behavior(entity)
  local cb = entity.get_control_behavior()
  if cb and cb.object_name == "LuaLogisticContainerControlBehavior" then return cb end
  return nil
end

-- Mode actually applied to the chest: "circuit", "logistics" or "off".
function M.effective_mode(rec, s)
  if not s.enabled then return "off" end
  local mode = rec.mode
  if mode == "auto" then
    if s.circuit and circuit_reader.is_wired(rec.entity, s.wires) then return "circuit" end
    return "off"
  elseif mode == "circuit" then
    return s.circuit and "circuit" or "off"
  elseif mode == "logistics" then
    -- The logistics source does not exist yet (phase 5): handled like "off".
    if s.logistics and logistics_reader.available then return "logistics" end
    return "off"
  end
  return "off"
end

local function take_over(rec, wanted)
  local entity = rec.entity
  local cb = behavior(entity)
  rec.saved = {
    filters = entity.infinity_container_filters,
    read_contents = cb and cb.read_contents or nil,
    logistic_mode = entity.override_logistic_mode,
  }
  rec.managed = wanted
  rec.last_key = nil
  rec.managed_tick = game.tick
  if cb then cb.read_contents = false end
  circuit_reader.invalidate()
end

function M.release(rec)
  if not rec.managed then return end
  local entity = rec.entity
  local saved = rec.saved or {}
  if entity.valid then
    entity.infinity_container_filters = saved.filters or {}
    local cb = behavior(entity)
    if cb and saved.read_contents ~= nil then cb.read_contents = saved.read_contents end
    if rec.managed == "logistics" and saved.logistic_mode ~= nil then
      entity.override_logistic_mode = saved.logistic_mode
    end
  end
  rec.managed = nil
  rec.saved = nil
  rec.last_key = nil
  rec.filter_count = nil
  rec.warning = nil
  rec.managed_tick = nil
  circuit_reader.invalidate()
end

local function update_circuit(rec, s)
  local entity = rec.entity
  if rec.managed ~= "circuit" then
    if rec.managed then M.release(rec) end
    take_over(rec, "circuit")
  end
  if game.tick < rec.managed_tick + SETTLE_TICKS then return end

  local targets = circuit_reader.read(entity, s.wires, s.quality)
  local filters, key, capped = filter_manager.build(entity, targets, s)
  filter_manager.apply(entity, filters, key, rec)

  if entity.override_logistic_mode == defines.logistic_mode.active_provider then
    rec.warning = "active-provider"
    if not rec.warned then
      rec.warned = true
      entity.force.print({"cli.alert-active-provider", entity.gps_tag})
    end
  elseif capped then
    rec.warning = "capacity"
  else
    rec.warning = nil
    rec.warned = nil
  end
end

-- Re-evaluates one chest. rec.entity must be valid (the caller checks).
function M.update(rec)
  local s = settings_cache.get()
  local wanted = M.effective_mode(rec, s)
  if wanted == "circuit" then
    update_circuit(rec, s)
  else
    if rec.managed then M.release(rec) end
    rec.warning = nil
    rec.warned = nil
  end
end

return M
