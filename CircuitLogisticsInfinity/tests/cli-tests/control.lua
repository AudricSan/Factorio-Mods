-- Automated scenarios for circuit-logistics-infinity, run with factorio --benchmark.
-- Output protocol (parsed by tests/run-tests.ps1):
--   CLITEST PASS|FAIL|SKIP <scenario>: <description>
--   CLITEST SCENARIO-END <scenario>
--   CLITEST END run=<A|B> scenarios=<n> pass=<n> fail=<n> skip=<n>
-- Scenarios run one after the other, each on its own piece of map.

local MOD = "circuit-logistics-infinity"
local function cli(fn, ...) return remote.call(MOD, fn, ...) end

local RED = defines.wire_connector_id.circuit_red
local GREEN = defines.wire_connector_id.circuit_green
local HAS_QUALITY = prototypes.quality["uncommon"] ~= nil

local counts = {pass = 0, fail = 0, skip = 0}
local function out(kind, scenario, msg)
  counts[kind:lower()] = counts[kind:lower()] + 1
  log("CLITEST " .. kind .. " " .. scenario .. ": " .. msg)
end

local DEFAULTS = {
  ["cli-enabled"] = true, ["cli-circuit-enabled"] = true, ["cli-logistics-enabled"] = true,
  ["cli-wires"] = "red-green", ["cli-update-interval"] = 1, ["cli-max-filters"] = 100,
  ["cli-quality"] = "separate", ["cli-negative"] = "ignore", ["cli-filter-mode"] = "exactly",
}
local function defaults()
  for name, value in pairs(DEFAULTS) do cli("set_setting", name, value) end
end

---------------------------------------------------------------------------------------------
-- Scenario context
---------------------------------------------------------------------------------------------
local COLS, CELL = 6, 16

local function new_ctx(name, index)
  local C = {
    name = name, steps = {}, last = 0, tracked = {}, surfaces = {},
    surface = game.surfaces[1],
    bx = (index % COLS) * CELL - 40, by = math.floor(index / COLS) * CELL - 40,
  }

  function C.pos(x, y) return {C.bx + x + 0.5, C.by + y + 0.5} end

  function C.prepare(surface)
    surface = surface or C.surface
    local tiles = {}
    for x = -1, 13 do
      for y = -1, 13 do
        tiles[#tiles + 1] = {name = "refined-concrete", position = {C.bx + x, C.by + y}}
      end
    end
    surface.set_tiles(tiles, true, "abort_on_collision", true)
  end

  function C.at(dt, fn)
    C.steps[#C.steps + 1] = {dt = dt, fn = fn}
    if dt + 1 > C.last then C.last = dt + 1 end
  end

  function C.each(fn) C.every = fn end

  function C.check(cond, desc)
    out(cond and "PASS" or "FAIL", C.name, desc)
  end

  function C.eq(actual, expected, desc)
    C.check(actual == expected, desc .. " (expected " .. tostring(expected) ..
      ", got " .. tostring(actual) .. ")")
  end

  function C.track(e) C.tracked[#C.tracked + 1] = e; return e end

  function C.chest(x, y, opts)
    opts = opts or {}
    local surface = opts.surface or C.surface
    local e = surface.create_entity{
      name = "infinity-chest", position = {C.bx + x + 0.5, C.by + y + 0.5},
      force = "player", raise_built = not opts.silent,
    }
    assert(e, "chest not created")
    C.track(e)
    if opts.filters then e.infinity_container_filters = opts.filters end
    return e
  end

  -- sigs: array of {name=, count=, quality=}
  function C.set_signals(cc, sigs)
    local cb = cc.get_control_behavior()
    local section = cb.get_section(1) or cb.add_section()
    local filters = {}
    for _, s in ipairs(sigs) do
      filters[#filters + 1] = {
        value = {type = "item", name = s.name, quality = s.quality or "normal"},
        min = s.count,
      }
    end
    section.filters = filters
  end

  function C.cc(x, y, sigs, opts)
    opts = opts or {}
    local e = (opts.surface or C.surface).create_entity{
      name = "constant-combinator", position = {C.bx + x + 0.5, C.by + y + 0.5}, force = "player",
    }
    assert(e, "combinator not created")
    C.track(e)
    C.set_signals(e, sigs or {})
    return e
  end

  function C.wire(a, b, color)
    local id = color == "green" and GREEN or RED
    local ok = a.get_wire_connector(id, true).connect_to(b.get_wire_connector(id, true))
    assert(ok, "wire refused")
  end

  function C.unwire(a, b, color)
    local id = color == "green" and GREEN or RED
    a.get_wire_connector(id, true).disconnect_from(b.get_wire_connector(id, true))
  end

  function C.stock(e, name, quality)
    return e.get_item_count{name = name, quality = quality or "normal"}
  end

  -- Filters as a map "name|quality" -> {count, mode}, plus the number of filters.
  function C.filters(e)
    local map, n = {}, 0
    for _, f in pairs(e.infinity_container_filters) do
      map[f.name .. "|" .. (f.quality or "normal")] = {count = f.count, mode = f.mode}
      n = n + 1
    end
    return map, n
  end

  function C.read_contents(e)
    local cb = e.get_control_behavior()
    return cb and cb.read_contents
  end

  function C.cleanup()
    for _, e in ipairs(C.tracked) do
      if e.valid then e.destroy() end
    end
    for _, s in ipairs(C.surfaces) do
      if s.valid then game.delete_surface(s) end
    end
  end

  return C
end

---------------------------------------------------------------------------------------------
-- Scenarios
---------------------------------------------------------------------------------------------
local scenarios = {}
local function scenario(name, fn) scenarios[#scenarios + 1] = {name = name, fn = fn} end

scenario("s01-red-only", function(C)
  local chest = C.chest(2, 2)
  local cc = C.cc(5, 2, {{name = "iron-plate", count = 500}})
  C.wire(chest, cc, "red")
  C.at(20, function()
    C.eq(C.stock(chest, "iron-plate"), 500, "stock follows the red signal")
    local f = C.filters(chest)
    C.eq(f["iron-plate|normal"] and f["iron-plate|normal"].count, 500, "filter count is the target")
    C.eq(f["iron-plate|normal"] and f["iron-plate|normal"].mode, "exactly", "filter mode is exactly")
    C.eq(C.read_contents(chest), false, "read_contents switched off on the driven chest")
    C.eq(cli("get_chest", chest.unit_number).managed, "circuit", "chest is managed in circuit mode")
  end)
end)

scenario("s02-green-only", function(C)
  local chest = C.chest(2, 2)
  local cc = C.cc(5, 2, {{name = "iron-plate", count = 240}})
  C.wire(chest, cc, "green")
  C.at(20, function()
    C.eq(C.stock(chest, "iron-plate"), 240, "stock follows the green signal")
  end)
end)

scenario("s03-red-plus-green", function(C)
  local chest = C.chest(2, 2)
  local cc1 = C.cc(5, 2, {{name = "iron-plate", count = 300}})
  local cc2 = C.cc(5, 4, {{name = "iron-plate", count = 200}})
  C.wire(chest, cc1, "red")
  C.wire(chest, cc2, "green")
  C.at(20, function()
    C.eq(C.stock(chest, "iron-plate"), 500, "red 300 + green 200 added")
    cli("set_setting", "cli-wires", "red")
  end)
  C.at(35, function()
    C.eq(C.stock(chest, "iron-plate"), 300, "cli-wires=red ignores green")
    cli("set_setting", "cli-wires", "green")
  end)
  C.at(50, function()
    C.eq(C.stock(chest, "iron-plate"), 200, "cli-wires=green ignores red")
  end)
end)

scenario("s04-positive-signal", function(C)
  local chest = C.chest(2, 2)
  local cc = C.cc(5, 2, {{name = "iron-plate", count = 50}})
  C.wire(chest, cc, "red")
  C.at(15, function()
    C.eq(C.stock(chest, "iron-plate"), 50, "stock equals target 50")
    C.set_signals(cc, {{name = "iron-plate", count = 120}})
  end)
  C.at(30, function()
    C.eq(C.stock(chest, "iron-plate"), 120, "stock rises to 120")
    C.set_signals(cc, {{name = "iron-plate", count = 80}})
  end)
  C.at(45, function()
    C.eq(C.stock(chest, "iron-plate"), 80, "stock falls to 80 (exactly)")
  end)
end)

scenario("s05-zero-signal", function(C)
  local chest = C.chest(2, 2, {filters = {{name = "copper-plate", count = 77, mode = "at-least", index = 1}}})
  local cc = C.cc(5, 2, {{name = "iron-plate", count = 0}})
  C.wire(chest, cc, "red")
  C.at(20, function()
    local _, n = C.filters(chest)
    C.eq(n, 0, "zero signal gives no filter")
    C.eq(C.stock(chest, "iron-plate"), 0, "no iron in the chest")
    C.eq(cli("get_chest", chest.unit_number).managed, "circuit", "chest still managed")
  end)
end)

scenario("s06-signal-removed-and-unwired", function(C)
  local chest = C.chest(2, 2, {filters = {{name = "copper-plate", count = 77, mode = "at-least", index = 1}}})
  local cc = C.cc(5, 2, {{name = "iron-plate", count = 200}})
  C.wire(chest, cc, "red")
  C.at(20, function()
    C.eq(C.stock(chest, "iron-plate"), 200, "iron reaches 200")
    local f, n = C.filters(chest)
    C.check(f["iron-plate|normal"] ~= nil and f["copper-plate|normal"] == nil and n == 1,
      "manual copper filter replaced by the iron filter")
    C.set_signals(cc, {})
  end)
  C.at(30, function()
    local _, n = C.filters(chest)
    C.eq(n, 0, "signal removed: filter removed")
    C.eq(cli("get_chest", chest.unit_number).managed, "circuit", "still managed while wired")
    C.unwire(chest, cc, "red")
  end)
  C.at(45, function()
    local f, n = C.filters(chest)
    C.check(n == 1 and f["copper-plate|normal"] ~= nil and f["copper-plate|normal"].count == 77
      and f["copper-plate|normal"].mode == "at-least", "unwired: original manual filter restored")
    C.eq(cli("get_chest", chest.unit_number).managed, nil, "chest released")
    C.eq(C.read_contents(chest), true, "read_contents restored")
  end)
end)

scenario("s07-several-items", function(C)
  local chest = C.chest(2, 2)
  local cc = C.cc(5, 2, {
    {name = "iron-plate", count = 100}, {name = "copper-plate", count = 200}, {name = "coal", count = 50},
  })
  C.wire(chest, cc, "red")
  C.at(20, function()
    C.eq(C.stock(chest, "iron-plate"), 100, "iron 100")
    C.eq(C.stock(chest, "copper-plate"), 200, "copper 200")
    C.eq(C.stock(chest, "coal"), 50, "coal 50")
    local _, n = C.filters(chest)
    C.eq(n, 3, "three filters")
  end)
end)

scenario("s08-rapid-signal-changes", function(C)
  local chest = C.chest(2, 2)
  local cc = C.cc(5, 2, {{name = "iron-plate", count = 100}})
  C.wire(chest, cc, "red")
  local max_target, max_stock, final = 100, 0, 180
  C.each(function(dt)
    local stock = C.stock(chest, "iron-plate")
    if stock > max_stock then max_stock = stock end
    if dt >= 5 and dt <= 64 then
      local target = 100 + ((dt * 37) % 8) * 20
      if target > max_target then max_target = target end
      C.set_signals(cc, {{name = "iron-plate", count = target}})
    elseif dt == 65 then
      C.set_signals(cc, {{name = "iron-plate", count = final}})
    end
  end)
  C.at(100, function()
    C.eq(C.stock(chest, "iron-plate"), final, "final stock equals the last target")
    C.check(max_stock <= max_target, "stock never exceeded the highest target issued (max stock " ..
      max_stock .. ", highest target " .. max_target .. ")")
    local f = C.filters(chest)
    C.eq(f["iron-plate|normal"] and f["iron-plate|normal"].count, final, "final filter is the last target")
  end)
end)

scenario("s09-partially-filled", function(C)
  local chest = C.chest(2, 2)
  chest.get_inventory(defines.inventory.chest).insert{name = "iron-plate", count = 300}
  C.eq(C.stock(chest, "iron-plate"), 300, "precondition: 300 present")
  local cc = C.cc(5, 2, {{name = "iron-plate", count = 500}})
  C.wire(chest, cc, "red")
  C.at(20, function()
    C.eq(C.stock(chest, "iron-plate"), 500, "300 present, target 500: stock 500")
  end)
end)

scenario("s10-qualities", function(C)
  local chest = C.chest(2, 2)
  local sigs = {{name = "iron-plate", count = 100}}
  if HAS_QUALITY then
    sigs[#sigs + 1] = {name = "iron-plate", count = 50, quality = "uncommon"}
    sigs[#sigs + 1] = {name = "iron-plate", count = 20, quality = "rare"}
  end
  local cc = C.cc(5, 2, sigs)
  C.wire(chest, cc, "red")
  C.at(20, function()
    C.eq(C.stock(chest, "iron-plate", "normal"), 100, "normal 100")
    if HAS_QUALITY then
      C.eq(C.stock(chest, "iron-plate", "uncommon"), 50, "uncommon 50")
      C.eq(C.stock(chest, "iron-plate", "rare"), 20, "rare 20")
      cli("set_setting", "cli-quality", "normal-only")
    else
      out("SKIP", C.name, "quality mod disabled: uncommon and rare not testable (normal checked above)")
    end
  end)
  C.at(35, function()
    if HAS_QUALITY then
      local _, n = C.filters(chest)
      C.eq(n, 1, "normal-only: only the normal filter remains")
      C.eq(C.stock(chest, "iron-plate", "normal"), 100, "normal-only: normal still 100")
    end
  end)
end)

scenario("s11-several-chests-same-network", function(C)
  local cc = C.cc(8, 2, {{name = "iron-plate", count = 100}})
  local a, b, c = C.chest(2, 2), C.chest(2, 4), C.chest(2, 6)
  C.wire(a, cc, "red")
  C.wire(b, cc, "red")
  C.wire(c, cc, "red")
  C.at(25, function()
    C.eq(C.stock(a, "iron-plate"), 100, "chest A has its own target")
    C.eq(C.stock(b, "iron-plate"), 100, "chest B has its own target")
    C.eq(C.stock(c, "iron-plate"), 100, "chest C has its own target")
  end)
end)

scenario("s12-distinct-networks", function(C)
  local a, b = C.chest(2, 2), C.chest(2, 6)
  local cc1 = C.cc(6, 2, {{name = "iron-plate", count = 100}})
  local cc2 = C.cc(6, 6, {{name = "iron-plate", count = 250}})
  C.wire(a, cc1, "red")
  C.wire(b, cc2, "red")
  C.at(25, function()
    C.eq(C.stock(a, "iron-plate"), 100, "network 1: 100")
    C.eq(C.stock(b, "iron-plate"), 250, "network 2: 250")
  end)
end)

scenario("s13-second-surface", function(C)
  local surface = game.create_surface("cli-test-2")
  C.surfaces[#C.surfaces + 1] = surface
  surface.request_to_generate_chunks({0, 0}, 3)
  surface.force_generate_chunk_requests()
  C.surface = surface
  C.prepare(surface)
  local chest = C.chest(2, 2)
  local cc = C.cc(5, 2, {{name = "iron-plate", count = 140}})
  C.wire(chest, cc, "red")
  C.at(20, function()
    C.eq(C.stock(chest, "iron-plate"), 140, "chest on a second surface follows its signal")
    C.check(cli("get_chest", chest.unit_number) ~= nil, "chest on the second surface is tracked")
  end)
end)

scenario("s14-negative-signal", function(C)
  local chest = C.chest(2, 2)
  chest.get_inventory(defines.inventory.chest).insert{name = "iron-plate", count = 40}
  local cc = C.cc(5, 2, {{name = "iron-plate", count = -50}, {name = "copper-plate", count = 100}})
  C.wire(chest, cc, "red")
  C.at(20, function()
    local f, n = C.filters(chest)
    C.check(f["copper-plate|normal"] ~= nil and f["iron-plate|normal"] == nil and n == 1,
      "ignore: negative iron gives no filter")
    C.eq(C.stock(chest, "iron-plate"), 40, "ignore: iron stock untouched")
    cli("set_setting", "cli-negative", "purge")
  end)
  C.at(35, function()
    local f = C.filters(chest)
    C.check(f["iron-plate|normal"] ~= nil and f["iron-plate|normal"].count == 0
      and f["iron-plate|normal"].mode == "exactly", "purge: iron filter is exactly 0")
    C.eq(C.stock(chest, "iron-plate"), 0, "purge: iron destroyed")
    C.eq(C.stock(chest, "copper-plate"), 100, "purge: copper still 100")
  end)
end)

scenario("s15-capacity-clamp", function(C)
  local chest = C.chest(2, 2)
  local slots = #chest.get_inventory(defines.inventory.chest)
  local cap = slots * prototypes.item["iron-plate"].stack_size
  local cc = C.cc(5, 2, {{name = "iron-plate", count = cap * 2}})
  C.wire(chest, cc, "red")
  C.at(30, function()
    C.eq(slots, 48, "chest has 48 slots")
    local f = C.filters(chest)
    C.eq(f["iron-plate|normal"] and f["iron-plate|normal"].count, cap, "filter clamped to capacity")
    C.eq(C.stock(chest, "iron-plate"), cap, "stock equals the capacity")
    C.eq(cli("get_chest", chest.unit_number).warning, "capacity", "warning capacity raised")
  end)
end)

scenario("s16-never-wired", function(C)
  local manual = {{name = "iron-plate", count = 50, mode = "at-least", index = 1}}
  local chest = C.chest(2, 2, {filters = manual})
  C.at(40, function()
    local f, n = C.filters(chest)
    C.check(n == 1 and f["iron-plate|normal"] and f["iron-plate|normal"].count == 50
      and f["iron-plate|normal"].mode == "at-least", "manual filters intact")
    C.eq(C.stock(chest, "iron-plate"), 50, "manual filter still works")
    local rec = cli("get_chest", chest.unit_number)
    C.check(rec ~= nil and rec.managed == nil and rec.last_key == nil, "chest never taken over")
    C.check(chest.get_control_behavior() == nil or C.read_contents(chest) == true,
      "read_contents untouched (no control behavior or still true)")
  end)
end)

scenario("s17-no-infinite-generation", function(C)
  local chest = C.chest(2, 2)
  local cc = C.cc(5, 2, {{name = "iron-plate", count = 500}})
  C.wire(chest, cc, "red")
  local signature, key, max_stock, violations = nil, nil, 0, 0
  C.at(20, function()
    C.eq(C.stock(chest, "iron-plate"), 500, "stock reaches the target before the drain test")
    signature = serpent.line(chest.infinity_container_filters)
    key = cli("get_chest", chest.unit_number).last_key
  end)
  C.each(function(dt)
    if dt >= 21 and dt <= 320 then
      local stock = C.stock(chest, "iron-plate")
      if stock > max_stock then max_stock = stock end
      if stock > 500 then violations = violations + 1 end
      chest.get_inventory(defines.inventory.chest).remove{name = "iron-plate", count = 50}
    end
  end)
  C.at(345, function()
    C.eq(violations, 0, "stock never above the target during 300 ticks of removal (max " .. max_stock .. ")")
    C.eq(C.stock(chest, "iron-plate"), 500, "stock back to the target at the end")
    C.eq(serpent.line(chest.infinity_container_filters), signature, "filters unchanged after the drain")
    C.eq(cli("get_chest", chest.unit_number).last_key, key, "mod filter signature unchanged")
    local signals = chest.get_signals(RED) or {}
    local iron = 0
    for _, s in pairs(signals) do if s.signal.name == "iron-plate" then iron = iron + s.count end end
    C.eq(iron, 500, "signal on the network stays 500 (no feedback)")
  end)
end)

scenario("s18-active-provider-warning", function(C)
  local chest = C.chest(2, 2)
  chest.override_logistic_mode = defines.logistic_mode.active_provider
  local cc = C.cc(5, 2, {{name = "iron-plate", count = 50}})
  C.wire(chest, cc, "red")
  C.at(20, function()
    C.eq(cli("get_chest", chest.unit_number).warning, "active-provider", "warning active-provider")
    C.eq(chest.override_logistic_mode, defines.logistic_mode.active_provider, "player mode not changed")
    C.eq(C.stock(chest, "iron-plate"), 50, "chest still follows the signal")
  end)
end)

scenario("s19-entity-removed", function(C)
  C.at(5, function()
    C.eq(cli("chest_count"), 0, "precondition: no leftover chest from earlier scenarios")
    local chest = C.chest(2, 2)
    local cc = C.cc(5, 2, {{name = "iron-plate", count = 10}})
    C.wire(chest, cc, "red")
    C.eq(cli("chest_count"), 1, "chest tracked after creation")
    C.state = chest.unit_number
    chest.destroy()
  end)
  C.at(12, function()
    C.eq(cli("get_chest", C.state), nil, "record removed after destruction")
    C.eq(cli("chest_count"), 0, "storage cleaned")
  end)
end)

scenario("s20-mode-copy-and-modes", function(C)
  local manual = {{name = "coal", count = 30, mode = "at-least", index = 1}}
  local a = C.chest(2, 2)
  local b = C.chest(2, 5, {filters = manual})
  C.at(3, function()
    cli("set_mode", a.unit_number, "circuit")
    cli("paste_settings", a, b)
  end)
  C.at(10, function()
    local rec = cli("get_chest", b.unit_number)
    C.eq(rec and rec.mode, "circuit", "pasted settings copy the mode")
    C.eq(rec and rec.managed, "circuit", "explicit circuit mode takes over an unwired chest")
    local _, n = C.filters(b)
    C.eq(n, 0, "unwired circuit chest has no target: no filter")
    cli("set_mode", b.unit_number, "off")
  end)
  C.at(15, function()
    local f, n = C.filters(b)
    C.eq(cli("get_chest", b.unit_number).managed, nil, "mode off releases the chest")
    C.check(n == 1 and f["coal|normal"] ~= nil, "mode off restores the original filters")
    cli("set_mode", b.unit_number, "logistics")
  end)
  C.at(20, function()
    local rec = cli("get_chest", b.unit_number)
    C.eq(rec.managed, nil, "logistics mode (phase 5 stub) does not drive the chest")
    local f = C.filters(b)
    C.check(f["coal|normal"] ~= nil, "logistics mode leaves manual filters alone")
  end)
end)

scenario("s21-global-switches", function(C)
  local chest = C.chest(2, 2, {filters = {{name = "coal", count = 30, mode = "at-least", index = 1}}})
  local cc = C.cc(5, 2, {{name = "iron-plate", count = 60}})
  C.wire(chest, cc, "red")
  C.at(20, function()
    C.eq(C.stock(chest, "iron-plate"), 60, "driven")
    cli("set_setting", "cli-enabled", false)
  end)
  C.at(30, function()
    C.eq(cli("get_chest", chest.unit_number).managed, nil, "cli-enabled=false releases the chest")
    local f = C.filters(chest)
    C.check(f["coal|normal"] ~= nil and f["iron-plate|normal"] == nil, "original filters back")
    cli("set_setting", "cli-enabled", true)
    cli("set_setting", "cli-circuit-enabled", false)
  end)
  C.at(40, function()
    C.eq(cli("get_chest", chest.unit_number).managed, nil, "circuit mode disabled releases the chest")
    cli("set_setting", "cli-circuit-enabled", true)
  end)
  C.at(60, function()
    C.eq(cli("get_chest", chest.unit_number).managed, "circuit", "re-enabled: driven again")
    C.eq(C.stock(chest, "iron-plate"), 60, "stock back to 60")
  end)
end)

scenario("s22-at-least-and-max-filters", function(C)
  local chest = C.chest(2, 2)
  local cc = C.cc(5, 2, {{name = "iron-plate", count = 300}})
  C.wire(chest, cc, "red")
  cli("set_setting", "cli-filter-mode", "at-least")
  C.at(20, function()
    C.eq(C.stock(chest, "iron-plate"), 300, "at-least: filled to 300")
    C.set_signals(cc, {{name = "iron-plate", count = 100}, {name = "copper-plate", count = 10},
      {name = "coal", count = 10}})
    cli("set_setting", "cli-max-filters", 2)
  end)
  C.at(35, function()
    C.eq(C.stock(chest, "iron-plate"), 300, "at-least: excess kept when the target drops")
    local _, n = C.filters(chest)
    C.eq(n, 2, "cli-max-filters=2 limits the filters")
  end)
end)

scenario("s23-rescan-finds-silent-chest", function(C)
  local chest = C.chest(2, 2, {silent = true})
  local cc = C.cc(5, 2, {{name = "iron-plate", count = 70}})
  C.wire(chest, cc, "red")
  C.at(5, function()
    C.eq(cli("get_chest", chest.unit_number), nil, "chest created without event is unknown")
    C.eq(C.stock(chest, "iron-plate"), 0, "and not driven")
    cli("rescan")
  end)
  C.at(25, function()
    C.eq(C.stock(chest, "iron-plate"), 70, "rescan picks it up and drives it")
  end)
end)

scenario("s24-clone-keeps-mode-and-saved-state", function(C)
  local manual = {{name = "coal", count = 30, mode = "at-least", index = 1}}
  local chest = C.chest(2, 2, {filters = manual})
  local cc = C.cc(5, 2, {{name = "iron-plate", count = 90}})
  C.wire(chest, cc, "red")
  C.at(20, function()
    cli("set_mode", chest.unit_number, "circuit")
    C.state = C.track(chest.clone{position = C.pos(2, 8), surface = chest.surface, force = chest.force})
  end)
  C.at(30, function()
    local rec = cli("get_chest", C.state.unit_number)
    C.check(rec ~= nil, "clone is tracked")
    C.eq(rec and rec.mode, "circuit", "clone has the mode of its source")
    -- The clone is unwired and in circuit mode: it must hand back the ORIGINAL filters of the
    -- source, not the ones the mod wrote.
    local f = C.filters(C.state)
    C.eq(rec and rec.managed, "circuit", "clone is driven")
    cli("set_mode", C.state.unit_number, "off")
    local f2 = C.filters(C.state)
    C.check(f2["coal|normal"] ~= nil and f2["iron-plate|normal"] == nil,
      "releasing the clone restores the source original filters")
  end)
end)

-- Last scenario of run A: leaves a persistent driven chest and requests an autosave.
scenario("s25-prepare-save", function(C)
  local chest = C.chest(2, 2)
  local cc = C.cc(5, 2, {{name = "iron-plate", count = 321}})
  C.wire(chest, cc, "red")
  C.tracked = {} -- must survive: not cleaned up
  C.at(20, function()
    C.eq(C.stock(chest, "iron-plate"), 321, "persistent chest filled before saving")
    storage.stage = "saved"
    storage.chest = chest
    storage.cc = cc
    storage.unit = chest.unit_number
    if game.is_multiplayer() then
      game.server_save("cli-test")
      log("CLITEST INFO server_save requested")
    else
      game.auto_save("cli-test")
      log("CLITEST INFO auto_save requested")
    end
  end)
  C.at(150, function() end) -- leave time for the save to complete
end)

---------------------------------------------------------------------------------------------
-- Run B: after reloading the autosave
---------------------------------------------------------------------------------------------
local scenarios_b = {}
scenarios_b[1] = {name = "s26-after-reload", fn = function(C)
  local chest, cc = storage.chest, storage.cc
  C.check(chest and chest.valid and cc and cc.valid, "entity references survive the reload")
  local rec = cli("get_chest", storage.unit)
  C.check(rec ~= nil, "chest record persisted in storage")
  C.eq(rec and rec.managed, "circuit", "managed state persisted")
  C.eq(C.stock(chest, "iron-plate"), 321, "stock persisted")
  local f, n = C.filters(chest)
  C.check(n == 1 and f["iron-plate|normal"] and f["iron-plate|normal"].count == 321, "filters persisted")
  C.eq(C.read_contents(chest), false, "read_contents still off")
  C.eq(cli("chest_count"), 1, "exactly one tracked chest")
  C.set_signals(cc, {{name = "iron-plate", count = 400}})
  C.at(20, function()
    C.eq(C.stock(chest, "iron-plate"), 400, "the reloaded mod still reacts to signal changes")
  end)
  C.at(30, function()
    C.unwire(chest, cc, "red")
  end)
  C.at(45, function()
    C.eq(cli("get_chest", storage.unit).managed, nil, "release after reload restores the saved state")
    C.eq(C.read_contents(chest), true, "read_contents restored after reload")
  end)
end}

---------------------------------------------------------------------------------------------
-- Runner
---------------------------------------------------------------------------------------------
local runner = {phase = "init", list = nil, index = 0, ctx = nil, start = 0, run = "A", done = false}

local function begin_scenario(tick)
  runner.index = runner.index + 1
  local s = runner.list[runner.index]
  if not s then
    runner.done = true
    log(("CLITEST END run=%s scenarios=%d pass=%d fail=%d skip=%d"):format(
      runner.run, #runner.list, counts.pass, counts.fail, counts.skip))
    return
  end
  defaults()
  local C = new_ctx(s.name, runner.index - 1)
  runner.ctx, runner.start = C, tick
  if runner.run ~= "B" then C.prepare() end
  local ok, err = pcall(s.fn, C)
  if not ok then out("FAIL", s.name, "setup raised: " .. tostring(err)) end
  C.last = math.max(C.last, 2)
end

local function run_steps(tick)
  local C = runner.ctx
  local dt = tick - runner.start
  for _, step in ipairs(C.steps) do
    if step.dt == dt then
      local ok, err = pcall(step.fn)
      if not ok then out("FAIL", C.name, "step at +" .. dt .. " raised: " .. tostring(err)) end
    end
  end
  if C.every and dt > 0 then
    local ok, err = pcall(C.every, dt)
    if not ok then
      out("FAIL", C.name, "per-tick hook raised: " .. tostring(err))
      C.every = nil
    end
  end
  if dt >= C.last then
    log("CLITEST SCENARIO-END " .. C.name)
    C.cleanup()
    runner.ctx = nil
  end
end

script.on_event(defines.events.on_tick, function(event)
  local tick = event.tick
  if runner.done then return end
  if runner.phase == "init" then
    if storage.stage == "saved" then
      runner.run, runner.list = "B", scenarios_b
    else
      runner.run, runner.list = "A", scenarios
      if game.is_multiplayer() then
        -- Headless server run (tests/run-tests.ps1 step 3): only the scenario that saves.
        runner.run, runner.list = "S", {scenarios[#scenarios]}
      end
      local surface = game.surfaces[1]
      surface.request_to_generate_chunks({0, 0}, 6)
      surface.force_generate_chunk_requests()
    end
    runner.phase = "run"
    log("CLITEST INFO run " .. runner.run .. " starting, quality=" .. tostring(HAS_QUALITY))
    return
  end
  if not runner.ctx then begin_scenario(tick) end
  if runner.ctx then run_steps(tick) end
end)
