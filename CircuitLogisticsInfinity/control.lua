-- Circuit Logistics Infinity: infinity chests driven by circuit signals.
-- control.lua only wires events; logic lives in scripts/.
local registry = require("scripts.registry")
local settings_cache = require("scripts.settings_cache")
local gui = require("scripts.gui")
local blueprint = require("scripts.blueprint")

local FILTER = {{filter = "type", type = "infinity-container"}}

local function on_built(event)
  local rec = registry.add(event.entity, event.tags)
  if rec then registry.update_now(rec) end
end

script.on_init(function()
  registry.ensure_storage()
  registry.rescan()
end)

script.on_configuration_changed(function()
  registry.ensure_storage()
  registry.rescan()
end)

local built_events = {
  defines.events.on_built_entity,
  defines.events.on_robot_built_entity,
  defines.events.on_space_platform_built_entity,
  defines.events.script_raised_built,
  defines.events.script_raised_revive,
}
for _, ev in ipairs(built_events) do
  script.on_event(ev, on_built)
  script.set_event_filter(ev, FILTER)
end

script.on_event(defines.events.on_entity_cloned, blueprint.on_cloned)
script.set_event_filter(defines.events.on_entity_cloned, FILTER)

script.on_event(defines.events.on_object_destroyed, function(event)
  if event.type == defines.target_type.entity then
    registry.remove(event.useful_id)
  end
end)

script.on_event(defines.events.on_runtime_mod_setting_changed, function(event)
  if event.setting:sub(1, 4) ~= "cli-" then return end
  settings_cache.refresh()
  registry.update_all()
end)

script.on_event(defines.events.on_entity_settings_pasted, blueprint.on_settings_pasted)
script.on_event(defines.events.on_player_setup_blueprint, blueprint.on_setup_blueprint)

script.on_event(defines.events.on_gui_opened, gui.on_opened)
script.on_event(defines.events.on_gui_closed, gui.on_closed)
script.on_event(defines.events.on_gui_selection_state_changed, gui.on_selection_changed)

script.on_event(defines.events.on_tick, registry.on_tick)

commands.add_command("cli-rescan", {"cli.command-rescan-help"}, function(command)
  local found = registry.rescan()
  local message = {"cli.command-rescan-done", found, registry.count()}
  if command.player_index then
    game.get_player(command.player_index).print(message)
  else
    game.print(message)
  end
end)

-- Remote interface used by the automated tests (tests/cli-tests). A test mod cannot write
-- the settings of another mod, so the change is done here.
local SETTING_NAMES = {
  ["cli-enabled"] = true, ["cli-circuit-enabled"] = true, ["cli-logistics-enabled"] = true,
  ["cli-wires"] = true, ["cli-update-interval"] = true, ["cli-max-filters"] = true,
  ["cli-quality"] = true, ["cli-negative"] = true, ["cli-filter-mode"] = true,
}

remote.add_interface("circuit-logistics-infinity", {
  set_setting = function(name, value)
    assert(SETTING_NAMES[name], "unknown setting")
    settings.global[name] = {value = value}
    settings_cache.refresh()
    registry.update_all()
  end,
  set_mode = function(unit_number, mode)
    local rec = registry.get(unit_number)
    if rec then
      rec.mode = mode
      registry.update_now(rec)
    end
  end,
  -- Copy of the tracked state without the entity reference.
  get_chest = function(unit_number)
    local rec = registry.get(unit_number)
    if not rec then return nil end
    return {
      mode = rec.mode, managed = rec.managed, last_key = rec.last_key,
      warning = rec.warning, filter_count = rec.filter_count,
      saved_filters = rec.saved and rec.saved.filters,
    }
  end,
  -- Test hook: on_entity_settings_pasted cannot be raised by script, so the handler is
  -- called directly with the same fields.
  paste_settings = function(source, destination)
    blueprint.on_settings_pasted({source = source, destination = destination})
  end,
  rescan = function() return registry.rescan() end,
  chest_count = function() return registry.count() end,
  queue_length = function() return #storage.queue end,
})
