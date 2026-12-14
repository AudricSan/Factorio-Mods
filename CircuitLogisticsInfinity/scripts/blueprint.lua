-- Mode persistence through blueprints (tag cli_mode) and copy/paste of settings.
local util = require("util")
local registry = require("scripts.registry")

local M = {}

function M.on_setup_blueprint(event)
  local bp = event.record
  if not (bp and bp.valid) then
    bp = event.stack
    if not (bp and bp.valid_for_read) then return end
  end
  local mapping = event.mapping.get()
  if not mapping then return end
  for index, entity in pairs(mapping) do
    if entity.valid and entity.type == "infinity-container" then
      local rec = registry.get(entity.unit_number)
      if rec and rec.mode ~= "auto" then
        bp.set_blueprint_entity_tag(index, "cli_mode", rec.mode)
      end
    end
  end
end

-- Copy the mode (not the managed state: the destination takes over on its own).
function M.on_settings_pasted(event)
  local src, dst = event.source, event.destination
  if not (src and dst and src.valid and dst.valid) then return end
  if src.type ~= "infinity-container" or dst.type ~= "infinity-container" then return end
  local src_rec = registry.get(src.unit_number)
  local dst_rec = registry.add(dst)
  if src_rec and dst_rec then
    dst_rec.mode = src_rec.mode
    registry.update_now(dst_rec)
  end
end

-- A clone gets the mode of its source. The clone's filters were written by the mod if the
-- source was managed, so the saved originals are copied too.
function M.on_cloned(event)
  local src, dst = event.source, event.destination
  if not (src and dst and src.valid and dst.valid) then return end
  local src_rec = registry.get(src.unit_number)
  local dst_rec = registry.add(dst)
  if src_rec and dst_rec then
    dst_rec.mode = src_rec.mode
    if src_rec.managed and src_rec.saved then
      dst_rec.saved = util.table.deepcopy(src_rec.saved)
      dst_rec.managed = src_rec.managed
      dst_rec.last_key = src_rec.last_key
      dst_rec.managed_tick = game.tick - 10
    end
  end
end

return M
