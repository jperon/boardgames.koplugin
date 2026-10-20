local min, max, floor
do
  local _obj_0 = math
  min, max, floor = _obj_0.min, _obj_0.max, _obj_0.floor
end
local calculate_board_dimensions
calculate_board_dimensions = function(width, height, padding)
  if padding == nil then
    padding = 10
  end
  local Device = require("device")
  local Screen = Device.screen
  local screen_h, screen_w = Screen:getHeight(), Screen:getWidth()
  local vertical = screen_h > screen_w
  if vertical then
    local size = min(screen_w - 2 * padding, (screen_h - 100) - 2 * padding)
  else
    local size = min(screen_h - 2 * padding, (screen_w - 200) - 2 * padding)
  end
  return size, vertical
end
local create_board_buffer
create_board_buffer = function(size)
  local Blitbuffer = require("ffi/blitbuffer")
  local bb = Blitbuffer.new(size, size)
  bb:fill(Blitbuffer.COLOR_WHITE)
  return bb
end
local setup_tap_gesture
setup_tap_gesture = function(offset_x, offset_y, board_size)
  local Geom = require("ui/geometry")
  local GestureRange = require("ui/gesturerange")
  return {
    Tap = {
      GestureRange:new({
        ges = "tap",
        range = Geom:new({
          x = offset_x,
          y = offset_y,
          w = board_size,
          h = board_size
        })
      })
    }
  }
end
local taille_px_vers_police
taille_px_vers_police = function(px)
  local Device = require("device")
  local Screen = Device.screen
  if Screen.scaleBySize then
    return max(1, floor(px * 100 / Screen:scaleBySize(100) + 0.5))
  else
    return max(1, px)
  end
end
local traceur
traceur = function(prefixe)
  if prefixe == nil then
    return function(...)
      local ok, logger = pcall(require, "logger")
      if ok and logger and logger.warn then
        logger.warn("TRACE boardgames :", ...)
      end
      return true
    end
  else
    return function(msg, ...)
      local ok, logger = pcall(require, "logger")
      if ok and logger and logger.warn then
        logger.warn("TRACE boardgames : " .. tostring(prefixe) .. " : " .. tostring(msg), ...)
      end
      return true
    end
  end
end
return {
  calculate_board_dimensions = calculate_board_dimensions,
  create_board_buffer = create_board_buffer,
  setup_tap_gesture = setup_tap_gesture,
  taille_px_vers_police = taille_px_vers_police,
  traceur = traceur
}
