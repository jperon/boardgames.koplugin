-- Minimal DataStorage stub for tests
local M = {}
function M.getDataDir()
  -- Use tests/tmp as a writable directory during tests
  return "./tests/tmp"
end
return M
