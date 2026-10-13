-- ui_common.moon
-- Common UI utilities for board games
import min, max, floor from math

-- Calculate board dimensions based on screen orientation
calculate_board_dimensions = (width, height, padding=10) ->
  Device = require"device"
  Screen = Device.screen

  screen_h, screen_w = Screen\getHeight!, Screen\getWidth!
  vertical = screen_h > screen_w

  if vertical
    size = min(screen_w - 2*padding, (screen_h - 100) - 2*padding)
  else
    size = min(screen_h - 2*padding, (screen_w - 200) - 2*padding)

  size, vertical

-- Create a Blitbuffer for the board
create_board_buffer = (size) ->
  Blitbuffer = require"ffi/blitbuffer"

  bb = Blitbuffer.new size, size
  bb\fill Blitbuffer.COLOR_WHITE
  bb

-- Setup tap gesture for board interaction
setup_tap_gesture = (offset_x, offset_y, board_size) ->
  Geom = require"ui/geometry"
  GestureRange = require"ui/gesturerange"

  {
    Tap: {
      GestureRange\new{
        ges: "tap"
        range: Geom\new{
          x: offset_x
          y: offset_y
          w: board_size
          h: board_size
        }
      }
    }
  }

-- Convertit une taille en pixels en taille de police à passer à Font:getFace.
-- Font:getFace multiplie la taille demandée par Screen:scaleBySize, donc une
-- taille déjà en pixels (calculée à partir de u) est surélevée. Ce helper
-- compense : taille * scaleBySize(100) / 100 ≈ px.
-- Screen (Device.screen) est requis paresseusement pour rester testable ;
-- si Screen:scaleBySize est absent, la taille en pixels est renvoyée telle quelle.
taille_px_vers_police = (px) ->
  Device = require"device"
  Screen = Device.screen
  if Screen.scaleBySize
    max(1, floor(px * 100 / Screen\scaleBySize(100) + 0.5))
  else
    max(1, px)

{
  calculate_board_dimensions: calculate_board_dimensions
  create_board_buffer: create_board_buffer
  setup_tap_gesture: setup_tap_gesture
  taille_px_vers_police: taille_px_vers_police
}
