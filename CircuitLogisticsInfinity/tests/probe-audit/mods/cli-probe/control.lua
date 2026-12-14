local function L(...) log("PROBE " .. table.concat({...}, " ")) end
local function sig(e)
  local out = {}
  for _, s in pairs(e.get_signals(defines.wire_connector_id.circuit_red) or {}) do
    out[#out+1] = tostring(s.signal.type) .. ":" .. tostring(s.signal.name) .. ":" .. tostring(s.signal.quality) .. "=" .. s.count
  end
  return table.concat(out, ",")
end
script.on_event(defines.events.on_tick, function(ev)
  local t = ev.tick
  local s = game.surfaces[1]
  if t == 1 then
    L("tick1 ok; qualities:", serpent.line((function() local k={} for n in pairs(prototypes.quality) do k[#k+1]=n end return k end)()))
    local chest = s.create_entity{name="infinity-chest", position={0,0}, force="player"}
    local cc = s.create_entity{name="constant-combinator", position={3,0}, force="player"}
    storage.chest, storage.cc = chest, cc
    local sec = cc.get_control_behavior().get_section(1) or cc.get_control_behavior().add_section()
    sec.set_slot(1, {value={type="item", name="iron-plate", quality="normal"}, min=500})
    sec.set_slot(2, {value={type="item", name="copper-plate", quality="normal"}, min=200})
    local ok = chest.get_wire_connector(defines.wire_connector_id.circuit_red, true).connect_to(cc.get_wire_connector(defines.wire_connector_id.circuit_red, true))
    L("wired", tostring(ok), "override_logistic_mode=", tostring(chest.override_logistic_mode), "logistic_mode proto=", tostring(chest.prototype.logistic_mode))
    local cb = chest.get_control_behavior()
    L("cb", cb and cb.object_name or "nil", cb and tostring(cb.type) or "", "read_contents=", cb and tostring(cb.read_contents) or "")
  elseif t == 3 then
    L("t3 signals(no filter, empty)", sig(storage.chest))
    storage.chest.infinity_container_filters = {{name="iron-plate", count=300, mode="at-least", index=1}}
  elseif t == 10 then
    L("t10 chest iron=", storage.chest.get_item_count("iron-plate"), "signals", sig(storage.chest))
  elseif t == 12 then
    local cb = storage.chest.get_control_behavior()
    local ok, err = pcall(function() cb.read_contents = false end)
    L("set read_contents=false ok=", tostring(ok), tostring(err), "now=", tostring(cb.read_contents))
  elseif t == 20 then
    L("t20 signals after read_contents=false", sig(storage.chest))
    local f = storage.chest.infinity_container_filters
    L("filters read back", serpent.line(f))
    storage.chest.infinity_container_filters = {{name="iron-plate", count=100, mode="at-least", index=1}}
  elseif t == 30 then
    L("t30 at-least 100 after 300 -> iron=", storage.chest.get_item_count("iron-plate"))
    storage.chest.infinity_container_filters = {{name="iron-plate", count=100, mode="exactly", index=1}}
  elseif t == 40 then
    L("t40 exactly 100 -> iron=", storage.chest.get_item_count("iron-plate"))
    local ok, err = pcall(function() storage.chest.override_logistic_mode = defines.logistic_mode.passive_provider end)
    L("set passive provider ok=", tostring(ok), tostring(err), "now=", tostring(storage.chest.override_logistic_mode))
    local ok2, err2 = pcall(function()
      storage.chest.infinity_container_filters = {{name="iron-plate", quality="uncommon", count=50, mode="at-least", index=1},{name="iron-plate", count=20, index=2}}
    end)
    L("quality filter ok=", tostring(ok2), tostring(err2))
  elseif t == 50 then
    L("t50 filters", serpent.line(storage.chest.infinity_container_filters), "uncommon=", storage.chest.get_item_count({name="iron-plate", quality="uncommon"}))
    local inv = storage.chest.get_inventory(defines.inventory.chest)
    L("inv slots", #inv)
    L("END")
  end
end)
