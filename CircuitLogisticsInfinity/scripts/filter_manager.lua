-- Turns targets into a sorted filter list, clamps it, signs it and writes it only on change.
local M = {}

local SEP = ";"

-- targets: map key -> {name, quality, count}; s: settings table.
-- Returns filters (array of {name, quality, count, mode}), key (signature), capped (bool).
function M.build(entity, targets, s)
  local list = {}
  local purge = s.negative == "purge"
  for _, t in pairs(targets) do
    local c = t.count
    if c > 0 then
      list[#list + 1] = {name = t.name, quality = t.quality, count = c, mode = s.filter_mode}
    elseif c < 0 and purge then
      -- Negative signal in purge mode: the chest destroys this item.
      list[#list + 1] = {name = t.name, quality = t.quality, count = 0, mode = "exactly"}
    end
  end
  -- Deterministic order: name, then quality.
  table.sort(list, function(a, b)
    if a.name ~= b.name then return a.name < b.name end
    return a.quality < b.quality
  end)

  local slots = #entity.get_inventory(defines.inventory.chest)
  local used = 0
  local capped = false
  local items = prototypes.item
  local out = {}
  local parts = {}
  for _, f in ipairs(list) do
    if #out >= s.max_filters then break end
    if f.count > 0 then
      local stack = items[f.name].stack_size
      local need = math.ceil(f.count / stack)
      if used + need > slots then
        capped = true
        local room = slots - used
        if room <= 0 then goto continue end
        f.count = room * stack
        need = room
      end
      used = used + need
    end
    out[#out + 1] = f
    parts[#parts + 1] = f.name .. ":" .. f.quality .. ":" .. f.count .. ":" .. f.mode
    ::continue::
  end
  return out, table.concat(parts, SEP), capped
end

-- Writes the filters into the chest. Returns true if a write happened.
function M.apply(entity, filters, key, rec)
  if rec.last_key == key then return false end
  local write = {}
  for i, f in ipairs(filters) do
    write[i] = {name = f.name, quality = f.quality, count = f.count, mode = f.mode, index = i}
  end
  entity.infinity_container_filters = write
  rec.last_key = key
  rec.filter_count = #write
  return true
end

return M
