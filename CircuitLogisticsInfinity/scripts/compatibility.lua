-- Detection of optional mods and of the available qualities.
local M = {}

local qualities = nil

function M.has_sandboxes()
  return script.active_mods["blueprint-sandboxes"] ~= nil
end

-- Blueprint Sandboxes lab surfaces. Informational only: chests are tracked by
-- unit_number, whatever the surface or the force.
function M.is_sandbox_surface(surface)
  return surface ~= nil and surface.valid and surface.name:sub(1, 8) == "bpsb-lab"
end

-- Set of usable quality names ("quality-unknown" is a pseudo quality: excluded).
-- Only "normal" exists when the quality mod is disabled.
function M.valid_qualities()
  if not qualities then
    qualities = {}
    for name in pairs(prototypes.quality) do
      if name ~= "quality-unknown" then qualities[name] = true end
    end
    qualities.normal = true
  end
  return qualities
end

return M
