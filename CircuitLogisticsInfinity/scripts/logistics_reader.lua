-- Logistics mode (ARCHITECTURE section 6): targets computed from the real requests of the
-- logistic network covering the chest.
-- PHASE 5: not implemented yet. read() returns nil, which chest_manager treats as "no
-- target source": a chest set to "logistics" behaves like "off" until this module exists.
local M = {}

M.available = false

function M.read(entity, settings)
  return nil
end

return M
