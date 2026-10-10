local helpers = { }
local concat
concat = table.concat
package.loaded["datastorage"] = require("test.datastorage_stub")
helpers.assertEqual = function(a, b, msg)
  if a ~= b then
    return error(msg or "expected " .. tostring(b) .. ", got " .. tostring(a))
  end
end
helpers.assertNotEqual = function(a, b, msg)
  if a == b then
    return error(msg or "expected not " .. tostring(b))
  end
end
helpers.assertTrue = function(value, msg)
  if not value then
    return error(msg or "expected truthy value, got " .. tostring(value))
  end
end
helpers.assertFalse = function(value, msg)
  if value then
    return error(msg or "expected falsy value, got " .. tostring(value))
  end
end
helpers.debugBoard = function(plateau, notation)
  local file = notation:sub(1, 1):byte() % 32
  local rank = tonumber(notation:sub(2, 2))
  local y = 9 - rank
  local piece = plateau[y] and plateau[y][file]
  return piece and piece._let or "empty"
end
helpers.dumpBoard = function(plateau)
  local char
  char = string.char
  for rank = 8, 1, -1 do
    local y = 9 - rank
    local row = {
      tostring(rank)
    }
    for file = 1, 8 do
      local p = plateau[y] and plateau[y][file]
      if p then
        row[#row + 1] = tostring(p)
      else
        row[#row + 1] = '.'
      end
    end
    print(concat(row, ' '))
  end
  local bottom = {
    ' '
  }
  for file = 1, 8 do
    bottom[#bottom + 1] = char(file + 96)
  end
  return print(concat(bottom, ' '))
end
helpers.runTest = function(name, fn)
  io.write("Running: " .. tostring(name) .. "... ")
  local ok, err = pcall(fn)
  if ok then
    print("OK")
    return true
  else
    print("FAILED")
    print(err)
    print(debug.traceback())
    if _G and _G.jeu and _G.jeu.plateau then
      print("\n--- Board snapshot (rank 8 down to 1, file a-h) ---")
      helpers.dumpBoard(_G.jeu.plateau)
      print("--- End board snapshot ---\n")
    end
    return false
  end
end
helpers.report = function(results)
  local total = #results
  local failed = 0
  for _index_0 = 1, #results do
    local r = results[_index_0]
    if not (r) then
      failed = failed + 1
    end
  end
  print("\nResults: " .. tostring(total - failed) .. "/" .. tostring(total) .. " passed")
  return failed == 0
end
return helpers
