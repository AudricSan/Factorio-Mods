-- Reads the runtime-global settings once and keeps them until a change is reported.
-- Plain local table, rebuilt lazily after load: nothing is written to storage.
local M = {}

local cache = nil

local function load()
  local g = settings.global
  cache = {
    enabled = g["cli-enabled"].value,
    circuit = g["cli-circuit-enabled"].value,
    logistics = g["cli-logistics-enabled"].value,
    wires = g["cli-wires"].value,
    interval = g["cli-update-interval"].value,
    max_filters = g["cli-max-filters"].value,
    quality = g["cli-quality"].value,
    negative = g["cli-negative"].value,
    filter_mode = g["cli-filter-mode"].value,
  }
  return cache
end

function M.get()
  return cache or load()
end

function M.refresh()
  return load()
end

return M
