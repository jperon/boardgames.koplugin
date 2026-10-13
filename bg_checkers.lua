local insert
insert = table.insert
local concat
concat = table.concat
local Notation = require("bg_notation")
local Piece
do
  local _class_0
  local _base_0 = {
    is_white = function(self)
      return self.color == 1
    end,
    is_black = function(self)
      return self.color == 2
    end,
    is_king = function(self)
      return false
    end,
    type = function(self)
      return 0
    end,
    is_opponent = function(self, other)
      if not (other) then
        return false
      end
      return (self:is_white() and other:is_black()) or (self:is_black() and other:is_white())
    end,
    in_bounds = function(self, x, y)
      return x >= 1 and x <= self.board_size and y >= 1 and y <= self.board_size
    end,
    get_directions = function(self)
      return error("Subclass must implement get_directions")
    end,
    can_move_to = function(self, dest_x, dest_y, dx, dy)
      return error("Subclass must implement can_move_to")
    end,
    can_capture_in_direction = function(self, dx, dy)
      return error("Subclass must implement can_capture_in_direction")
    end,
    find_moves = function(self)
      local moves = { }
      local x, y
      x, y = self[1], self[2]
      local _list_0 = self:get_directions()
      for _index_0 = 1, #_list_0 do
        local d = _list_0[_index_0]
        local dx, dy
        dx, dy = d[1], d[2]
        local nx, ny = x + dx, y + dy
        if self:in_bounds(nx, ny) and not self.board[ny][nx] then
          local valid, reason = self:can_move_to(nx, ny, dx, dy)
          if valid then
            insert(moves, {
              start = {
                x,
                y
              },
              dest = {
                nx,
                ny
              }
            })
          end
        end
      end
      return moves
    end,
    find_captures = function(self)
      local captures = { }
      local x, y
      x, y = self[1], self[2]
      local _list_0 = self:get_directions()
      for _index_0 = 1, #_list_0 do
        local _continue_0 = false
        repeat
          local d = _list_0[_index_0]
          local dx, dy
          dx, dy = d[1], d[2]
          local valid, reason = self:can_capture_in_direction(dx, dy)
          if not (valid) then
            _continue_0 = true
            break
          end
          local nx, ny = x + dx, y + dy
          if self:in_bounds(nx, ny) then
            local target = self.board[ny][nx]
            if self:is_opponent(target) then
              local nnx, nny = nx + dx, ny + dy
              if self:in_bounds(nnx, nny) and not self.board[nny][nnx] then
                insert(captures, {
                  start = {
                    x,
                    y
                  },
                  dest = {
                    nnx,
                    nny
                  },
                  capture = {
                    nx,
                    ny
                  }
                })
              end
            end
          end
          _continue_0 = true
        until true
        if not _continue_0 then
          break
        end
      end
      return captures
    end
  }
  _base_0.__index = _base_0
  _class_0 = setmetatable({
    __init = function(self, x, y, board, turn, color, engine)
      self.board, self.turn, self.color, self.engine = board, turn, color, engine
      self[1], self[2] = x, y
      self.board_size = self.board.board_size
    end,
    __base = _base_0,
    __name = "Piece"
  }, {
    __index = _base_0,
    __call = function(cls, ...)
      local _self_0 = setmetatable({}, _base_0)
      cls.__init(_self_0, ...)
      return _self_0
    end
  })
  _base_0.__class = _class_0
  Piece = _class_0
end
local Pion
do
  local _class_0
  local _parent_0 = Piece
  local _base_0 = {
    type = function(self)
      if self:is_white() then
        return 1
      else
        return 2
      end
    end,
    get_directions = function(self)
      local dy = self:is_white() and -1 or 1
      local dirs = {
        {
          -1,
          dy
        },
        {
          1,
          dy
        }
      }
      if self.engine.pawn_captures_backward then
        insert(dirs, {
          -1,
          -dy
        })
        insert(dirs, {
          1,
          -dy
        })
      end
      return dirs
    end,
    can_move_to = function(self, dest_x, dest_y, dx, dy)
      if self:is_white() and dy < 0 or self:is_black() and dy > 0 then
        return true, "Pion moves forward (dy < 0)"
      end
      return false, "Pion cannot move backward"
    end,
    can_capture_in_direction = function(self, dx, dy)
      if self.engine.pawn_captures_backward then
        return true, "International rules: pion can capture in any direction"
      end
      if self:is_white() and dy < 0 or self:is_black() and dy > 0 then
        return true, "American rules: pion captures forward (dy < 0)"
      end
      return false, "American rules: pion cannot capture backward"
    end
  }
  _base_0.__index = _base_0
  setmetatable(_base_0, _parent_0.__base)
  _class_0 = setmetatable({
    __init = function(self, ...)
      return _class_0.__parent.__init(self, ...)
    end,
    __base = _base_0,
    __name = "Pion",
    __parent = _parent_0
  }, {
    __index = function(cls, name)
      local val = rawget(_base_0, name)
      if val == nil then
        local parent = rawget(cls, "__parent")
        if parent then
          return parent[name]
        end
      else
        return val
      end
    end,
    __call = function(cls, ...)
      local _self_0 = setmetatable({}, _base_0)
      cls.__init(_self_0, ...)
      return _self_0
    end
  })
  _base_0.__class = _class_0
  if _parent_0.__inherited then
    _parent_0.__inherited(_parent_0, _class_0)
  end
  Pion = _class_0
end
local Dame
do
  local _class_0
  local _parent_0 = Piece
  local _base_0 = {
    type = function(self)
      if self:is_white() then
        return 3
      else
        return 4
      end
    end,
    is_king = function(self)
      return true
    end,
    get_directions = function(self)
      return {
        {
          -1,
          -1
        },
        {
          1,
          -1
        },
        {
          -1,
          1
        },
        {
          1,
          1
        }
      }
    end,
    can_move_to = function(self, dest_x, dest_y, dx, dy)
      return true, "Dame can move in any direction"
    end,
    can_capture_in_direction = function(self, dx, dy)
      return true, "Dame can capture in any direction"
    end,
    find_moves = function(self)
      if not (self.engine.king_flying) then
        return _class_0.__parent.__base.find_moves(self)
      end
      local moves = { }
      local x, y
      x, y = self[1], self[2]
      local _list_0 = self:get_directions()
      for _index_0 = 1, #_list_0 do
        local d = _list_0[_index_0]
        local dx, dy
        dx, dy = d[1], d[2]
        local nx, ny = x + dx, y + dy
        while self:in_bounds(nx, ny) do
          if not (self.board[ny][nx]) then
            insert(moves, {
              start = {
                x,
                y
              },
              dest = {
                nx,
                ny
              }
            })
          else
            break
          end
          nx = nx + dx
          ny = ny + dy
        end
      end
      return moves
    end,
    find_captures = function(self)
      if not (self.engine.king_flying) then
        return _class_0.__parent.__base.find_captures(self)
      end
      local captures = { }
      local x, y
      x, y = self[1], self[2]
      local _list_0 = self:get_directions()
      for _index_0 = 1, #_list_0 do
        local d = _list_0[_index_0]
        local dx, dy
        dx, dy = d[1], d[2]
        local scan_x, scan_y = x + dx, y + dy
        while self:in_bounds(scan_x, scan_y) do
          local target = self.board[scan_y][scan_x]
          if not (target) then
            scan_x = scan_x + dx
            scan_y = scan_y + dy
          else
            if self:is_opponent(target) then
              local land_x, land_y = scan_x + dx, scan_y + dy
              while self:in_bounds(land_x, land_y) do
                if not (self.board[land_y][land_x]) then
                  insert(captures, {
                    start = {
                      x,
                      y
                    },
                    dest = {
                      land_x,
                      land_y
                    },
                    capture = {
                      scan_x,
                      scan_y
                    }
                  })
                else
                  break
                end
                land_x = land_x + dx
                land_y = land_y + dy
              end
            end
            break
          end
        end
      end
      return captures
    end
  }
  _base_0.__index = _base_0
  setmetatable(_base_0, _parent_0.__base)
  _class_0 = setmetatable({
    __init = function(self, ...)
      return _class_0.__parent.__init(self, ...)
    end,
    __base = _base_0,
    __name = "Dame",
    __parent = _parent_0
  }, {
    __index = function(cls, name)
      local val = rawget(_base_0, name)
      if val == nil then
        local parent = rawget(cls, "__parent")
        if parent then
          return parent[name]
        end
      else
        return val
      end
    end,
    __call = function(cls, ...)
      local _self_0 = setmetatable({}, _base_0)
      cls.__init(_self_0, ...)
      return _self_0
    end
  })
  _base_0.__class = _class_0
  if _parent_0.__inherited then
    _parent_0.__inherited(_parent_0, _class_0)
  end
  Dame = _class_0
end
local piece_class = {
  Pion,
  Pion,
  Dame,
  Dame
}
local Checkers
do
  local _class_0
  local _base_0 = {
    reset = function(self)
      self.board = { }
      for y = 1, self.board_size do
        self.board[y] = { }
      end
      self.board.board_size = self.board_size
      for y = 1, self.board_size / 2 - 1 do
        for x = 1, self.board_size do
          if (x + y) % 2 == 1 then
            self.board[y][x] = Pion(x, y, self.board, 1, 2, self)
          end
        end
      end
      for y = self.board_size / 2 + 2, self.board_size do
        for x = 1, self.board_size do
          if (x + y) % 2 == 1 then
            self.board[y][x] = Pion(x, y, self.board, 1, 1, self)
          end
        end
      end
      self.turn = 1
      self.selected = nil
      self.valid_moves = { }
      self.must_capture = false
      self.active_piece = nil
      self.winner = nil
      self.history = { }
      self.journal = { }
      self.parcours = { }
      return self:calculate_valid_moves()
    end,
    get_piece = function(self, x, y)
      if x < 1 or x > self.board_size or y < 1 or y > self.board_size then
        return nil
      end
      return self.board[y][x]
    end,
    set_piece = function(self, x, y, code)
      if x < 1 or x > self.board_size or y < 1 or y > self.board_size then
        return 
      end
      if code == 0 then
        return 
      end
      local piece_cls = piece_class[code]
      if not (piece_cls) then
        return 
      end
      local color
      if code % 2 == 1 then
        color = 1
      else
        color = 2
      end
      self.board[y][x] = piece_cls(x, y, self.board, self.turn, color, self)
    end,
    is_white = function(self, piece)
      return piece and piece:is_white()
    end,
    is_black = function(self, piece)
      return piece and piece:is_black()
    end,
    is_king = function(self, piece)
      return piece and piece:is_king()
    end,
    get_player_pieces = function(self, player)
      local pieces = { }
      for y = 1, self.board_size do
        for x = 1, self.board_size do
          local p = self.board[y][x]
          if p then
            if (player == 1 and p:is_white()) or (player == 2 and p:is_black()) then
              insert(pieces, p)
            end
          end
        end
      end
      return pieces
    end,
    calculate_valid_moves = function(self)
      self.valid_moves = { }
      local moves = { }
      local captures = { }
      local pieces_to_check
      if self.active_piece then
        pieces_to_check = {
          self.active_piece
        }
      else
        pieces_to_check = self:get_player_pieces(self.turn)
      end
      for _index_0 = 1, #pieces_to_check do
        local piece = pieces_to_check[_index_0]
        local _list_0 = piece:find_captures()
        for _index_1 = 1, #_list_0 do
          local c = _list_0[_index_1]
          insert(captures, c)
        end
        if not self.active_piece then
          local _list_1 = piece:find_moves()
          for _index_1 = 1, #_list_1 do
            local m = _list_1[_index_1]
            insert(moves, m)
          end
        end
      end
      if #captures > 0 then
        self.valid_moves = captures
        self.must_capture = true
      else
        self.valid_moves = moves
        self.must_capture = false
      end
      if #self.valid_moves == 0 and not self.active_piece then
        if self.turn == 1 then
          self.winner = 2
        else
          self.winner = 1
        end
      end
    end,
    select_piece = function(self, x, y)
      if self.active_piece then
        local ax, ay
        do
          local _obj_0 = self.active_piece
          ax, ay = _obj_0[1], _obj_0[2]
        end
        if x == ax and y == ay then
          self.selected = self.active_piece
          return true
        else
          return false
        end
      end
      local piece = self:get_piece(x, y)
      if piece and ((self.turn == 1 and piece:is_white()) or (self.turn == 2 and piece:is_black())) then
        local has_moves = false
        local px, py
        px, py = piece[1], piece[2]
        local _list_0 = self.valid_moves
        for _index_0 = 1, #_list_0 do
          local m = _list_0[_index_0]
          if m.start[1] == px and m.start[2] == py then
            has_moves = true
            break
          end
        end
        if has_moves then
          self.selected = piece
          return true
        end
      end
      return false
    end,
    get_possible_moves_for_selected = function(self)
      if not (self.selected) then
        return { }
      end
      local sx, sy
      do
        local _obj_0 = self.selected
        sx, sy = _obj_0[1], _obj_0[2]
      end
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = self.valid_moves
      for _index_0 = 1, #_list_0 do
        local m = _list_0[_index_0]
        if m.start[1] == sx and m.start[2] == sy then
          _accum_0[_len_0] = m
          _len_0 = _len_0 + 1
        end
      end
      return _accum_0
    end,
    move = function(self, dest_x, dest_y)
      if not (self.selected) then
        return false
      end
      local move_to_make = nil
      local sx, sy
      do
        local _obj_0 = self.selected
        sx, sy = _obj_0[1], _obj_0[2]
      end
      local _list_0 = self.valid_moves
      for _index_0 = 1, #_list_0 do
        local m = _list_0[_index_0]
        if m.start[1] == sx and m.start[2] == sy and m.dest[1] == dest_x and m.dest[2] == dest_y then
          move_to_make = m
          break
        end
      end
      if not (move_to_make) then
        return false
      end
      local piece = self.selected
      if not (#self.parcours > 0) then
        insert(self.parcours, Notation.nom(sx, sy, self.board_size, false))
      end
      insert(self.parcours, Notation.nom(dest_x, dest_y, self.board_size, false))
      self.board[sy][sx] = nil
      self.board[dest_y][dest_x] = piece
      piece[1], piece[2] = dest_x, dest_y
      local captured = false
      if move_to_make.capture then
        local cx, cy
        do
          local _obj_0 = move_to_make.capture
          cx, cy = _obj_0[1], _obj_0[2]
        end
        self.board[cy][cx] = nil
        captured = true
      end
      self.active_piece = nil
      local turn_ended = true
      if captured then
        self.active_piece = self.board[dest_y][dest_x]
        self:calculate_valid_moves()
        if #self.valid_moves > 0 then
          turn_ended = false
          self.selected = self.active_piece
        else
          self.active_piece = nil
        end
      end
      if turn_ended then
        if #self.parcours > 0 then
          insert(self.journal, concat(self.parcours, " "))
          self.parcours = { }
        end
        if not piece:is_king() then
          local promotion_row
          if self.turn == 1 then
            promotion_row = 1
          else
            promotion_row = self.board_size
          end
          if dest_y == promotion_row then
            local new_piece = Dame(dest_x, dest_y, self.board, self.turn, piece.color, self)
            self.board[dest_y][dest_x] = new_piece
            self.selected = new_piece
          end
        end
        if self.turn == 1 then
          self.turn = 2
        else
          self.turn = 1
        end
        self.selected = nil
        self:calculate_valid_moves()
      end
      return true
    end,
    serialize = function(self)
      local lines = { }
      insert(lines, tostring(self.board_size))
      for y = 1, self.board_size do
        local line = ""
        for x = 1, self.board_size do
          local piece = self.board[y][x]
          line = line .. tostring(piece and piece:type() or 0)
        end
        insert(lines, line)
      end
      insert(lines, tostring(self.turn))
      if self.selected then
        local sx, sy
        do
          local _obj_0 = self.selected
          sx, sy = _obj_0[1], _obj_0[2]
        end
        insert(lines, tostring(sx) .. "," .. tostring(sy))
      else
        insert(lines, "")
      end
      insert(lines, tostring(self.winner or 0))
      if self.active_piece then
        local ax, ay
        do
          local _obj_0 = self.active_piece
          ax, ay = _obj_0[1], _obj_0[2]
        end
        insert(lines, tostring(ax) .. "," .. tostring(ay))
      else
        insert(lines, "")
      end
      insert(lines, concat(self.parcours, " "))
      insert(lines, Notation.joindre(self.journal))
      return lines
    end,
    deserialize = function(self, lines)
      if #lines >= self.board_size + 7 then
        for y = 1, self.board_size do
          local line = lines[y + 1]
          for x = 1, self.board_size do
            local code = tonumber(line:sub(x, x)) or 0
            self:set_piece(x, y, code)
            if code == 0 then
              self.board[y][x] = nil
            end
          end
        end
        self.turn = tonumber(lines[self.board_size + 2]) or 1
        self.winner = tonumber(lines[self.board_size + 4]) or nil
        if self.winner == 0 then
          self.winner = nil
        end
        self.active_piece = nil
        if lines[self.board_size + 5] and lines[self.board_size + 5] ~= "" then
          local parts
          do
            local _accum_0 = { }
            local _len_0 = 1
            for p in lines[self.board_size + 5]:gmatch("[^,]+") do
              _accum_0[_len_0] = p
              _len_0 = _len_0 + 1
            end
            parts = _accum_0
          end
          local ax, ay = tonumber(parts[1]), tonumber(parts[2])
          if ax and ay then
            self.active_piece = self:get_piece(ax, ay)
          end
        end
        do
          local _accum_0 = { }
          local _len_0 = 1
          for c in (lines[self.board_size + 6] or ""):gmatch("%S+") do
            _accum_0[_len_0] = c
            _len_0 = _len_0 + 1
          end
          self.parcours = _accum_0
        end
        self.journal = Notation.separer(lines[self.board_size + 7])
        self.selected = nil
        if lines[self.board_size + 3] ~= "" then
          local parts
          do
            local _accum_0 = { }
            local _len_0 = 1
            for p in lines[self.board_size + 3]:gmatch("[^,]+") do
              _accum_0[_len_0] = p
              _len_0 = _len_0 + 1
            end
            parts = _accum_0
          end
          local sx, sy = tonumber(parts[1]), tonumber(parts[2])
          if sx and sy then
            self.selected = self:get_piece(sx, sy)
          end
        end
        if self.active_piece then
          self.selected = self.active_piece
        end
        return self:calculate_valid_moves()
      end
    end
  }
  _base_0.__index = _base_0
  _class_0 = setmetatable({
    __init = function(self, options)
      if options == nil then
        options = { }
      end
      self.board_size = options.board_size or 10
      self.pawn_captures_backward = options.pawn_captures_backward or self.board_size == 10
      self.king_flying = options.king_flying or self.board_size == 10
      return self:reset()
    end,
    __base = _base_0,
    __name = "Checkers"
  }, {
    __index = _base_0,
    __call = function(cls, ...)
      local _self_0 = setmetatable({}, _base_0)
      cls.__init(_self_0, ...)
      return _self_0
    end
  })
  _base_0.__class = _class_0
  Checkers = _class_0
end
return Checkers
