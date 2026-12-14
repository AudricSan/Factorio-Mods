-- Reads the item signals a chest sees, normalised to {key = {name, quality, count}}.
local compat = require("scripts.compatibility")

local M = {}

local RED = defines.wire_connector_id.circuit_red
local GREEN = defines.wire_connector_id.circuit_green

-- Cache: one result per (tick, red network, green network, wire choice).
local cache_tick = -1
local cache = {}

local function use_red(wires) return wires ~= "green" end
local function use_green(wires) return wires ~= "red" end

-- Connectors the chest reads according to cli-wires (nil if the connector has no wire).
local function connectors(entity, wires)
  local red = use_red(wires) and entity.get_wire_connector(RED, false) or nil
  local green = use_green(wires) and entity.get_wire_connector(GREEN, false) or nil
  return red, green
end

-- True if at least one wire is connected on a color that is read.
function M.is_wired(entity, wires)
  local red, green = connectors(entity, wires)
  if red and red.real_connection_count > 0 then return true end
  if green and green.real_connection_count > 0 then return true end
  return false
end

-- Drops the per-tick cache (called when a chest stops publishing its contents).
function M.invalidate()
  cache_tick = -1
end

-- Returns a map "name|quality" -> {name=, quality=, count=} (count may be negative or zero).
function M.read(entity, wires, quality_mode)
  local red, green = connectors(entity, wires)
  local red_id = red and red.network_id or 0
  local green_id = green and green.network_id or 0
  local tick = game.tick
  if cache_tick ~= tick then
    cache_tick = tick
    cache = {}
  end
  local key = red_id .. "/" .. green_id .. "/" .. quality_mode
  local hit = cache[key]
  if hit then return hit end

  local result = {}
  if red_id ~= 0 or green_id ~= 0 then
    local rc = red_id ~= 0 and RED or nil
    local gc = green_id ~= 0 and GREEN or nil
    local signals
    if rc and gc then
      signals = entity.get_signals(RED, GREEN)
    else
      signals = entity.get_signals(rc or gc)
    end
    local valid = compat.valid_qualities()
    local proto_items = prototypes.item
    for _, s in pairs(signals or {}) do
      local id = s.signal
      -- Read side: type is nil for an item, quality is nil for normal.
      if (id.type == nil or id.type == "item") and proto_items[id.name] then
        local q = id.quality or "normal"
        if valid[q] and (quality_mode ~= "normal-only" or q == "normal") then
          result[id.name .. "|" .. q] = {name = id.name, quality = q, count = s.count}
        end
      end
    end
  end
  cache[key] = result
  return result
end

return M
