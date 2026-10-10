-- Double de datastorage pour les tests (production : module de KOReader).
local M = {}
function M.getDataDir()
  -- Use tests/tmp as a writable directory during tests
  return "./tests/tmp"
end
return M
