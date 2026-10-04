local open
open = io.open
local concat, insert
do
  local _obj_0 = table
  concat, insert = _obj_0.concat, _obj_0.insert
end
local DataStorage = require("datastorage")
local SAV = tostring(DataStorage:getDataDir()) .. "/latrunculorum.sav"
do
  local _with_0 = { }
  local joueurs = {
    2,
    1
  }
  _with_0.afficher = function(self)
    return concat((function()
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = self.plateau
      for _index_0 = 1, #_list_0 do
        local ligne = _list_0[_index_0]
        _accum_0[_len_0] = concat(ligne, ",")
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)(), "\n")
  end
  _with_0.charger = function(self)
    do
      local f = open(SAV)
      if f then
        self.joueur = tonumber(f:read())
        self.phase = tonumber(f:read())
        local cap1 = tonumber(f:read())
        local cap2 = tonumber(f:read())
        self.captures = {
          cap1,
          cap2
        }
        local pieces_white = tonumber(f:read())
        local pieces_black = tonumber(f:read())
        self.pieces_placed = {
          pieces_white,
          pieces_black
        }
        local cap_to_remove_1 = tonumber(f:read())
        local cap_to_remove_2 = tonumber(f:read())
        self.captured_to_remove = {
          cap_to_remove_1 or 0,
          cap_to_remove_2 or 0
        }
        local data = f:read("*a")
        f:close()
        do
          local _accum_0 = { }
          local _len_0 = 1
          for ligne in data:gmatch("[^\n]+") do
            do
              local _accum_1 = { }
              local _len_1 = 1
              for val in ligne:gmatch("[^,]+") do
                _accum_1[_len_1] = tonumber(val)
                _len_1 = _len_1 + 1
              end
              _accum_0[_len_0] = _accum_1
            end
            _len_0 = _len_0 + 1
          end
          self.plateau = _accum_0
        end
        self.last_move = nil
        self.captured_pieces = { }
        self.jumping_piece = nil
      end
    end
    if not self.plateau then
      return self:commencer()
    end
  end
  _with_0.commencer = function(self)
    self.plateau = {
      {
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0
      },
      {
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0
      },
      {
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0
      },
      {
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0
      },
      {
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0
      },
      {
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0
      },
      {
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0
      },
      {
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0
      }
    }
    self.joueur = 1
    self.phase = 1
    self.pieces_placed = {
      0,
      0
    }
    self.captures = {
      0,
      0
    }
    self.last_move = nil
    self.captured_pieces = { }
    self.jumping_piece = nil
    self.captured_to_remove = {
      0,
      0
    }
  end
  _with_0.count_pieces = function(self)
    local count = {
      0,
      0
    }
    local _list_0 = self.plateau
    for _index_0 = 1, #_list_0 do
      local ligne = _list_0[_index_0]
      for _index_1 = 1, #ligne do
        local cellule = ligne[_index_1]
        if cellule == 1 then
          local _update_0 = 1
          count[_update_0] = count[_update_0] + 1
        elseif cellule == 2 then
          local _update_0 = 2
          count[_update_0] = count[_update_0] + 1
        elseif cellule == 11 then
          local _update_0 = 1
          count[_update_0] = count[_update_0] + 1
        elseif cellule == 22 then
          local _update_0 = 2
          count[_update_0] = count[_update_0] + 1
        end
      end
    end
    return count
  end
  _with_0.get_captures = function(self)
    return self.captures
  end
  _with_0.placer_piece_phase1 = function(self, x, y)
    if self.phase ~= 1 then
      return nil, "Phase 1 terminée"
    end
    if not (self:is_valid_position(x, y)) then
      return nil, "Position invalida"
    end
    if self.plateau[y][x] ~= 0 then
      return nil, "Quadratum iam occupatum"
    end
    self.plateau[y][x] = self.joueur
    local _update_0 = self.joueur
    self.pieces_placed[_update_0] = self.pieces_placed[_update_0] + 1
    if self.pieces_placed[1] == 20 and self.pieces_placed[2] == 20 then
      self.phase = 2
      self.joueur = 1
    else
      self.joueur = joueurs[self.joueur]
    end
    return true
  end
  _with_0.is_placement_phase = function(self)
    return self.phase == 1
  end
  _with_0.get_placement_status = function(self)
    return tostring(joueurs[self.joueur]) .. ": " .. tostring(self.pieces_placed[self.joueur]) .. "/20"
  end
  _with_0.is_valid_position = function(self, x, y)
    return x >= 1 and x <= 8 and y >= 1 and y <= 8
  end
  _with_0.is_my_piece = function(self, x, y)
    if not (self:is_valid_position(x, y)) then
      return false
    end
    local cell = self.plateau[y][x]
    return cell == self.joueur or cell == self.joueur + 10
  end
  _with_0.is_my_active_piece = function(self, x, y)
    if not (self:is_valid_position(x, y)) then
      return false
    end
    return self.plateau[y][x] == self.joueur
  end
  _with_0.is_opponent_piece = function(self, x, y)
    if not (self:is_valid_position(x, y)) then
      return false
    end
    local opponent = joueurs[self.joueur]
    return self.plateau[y][x] == opponent or self.plateau[y][x] == opponent + 10
  end
  _with_0.get_simple_moves = function(self, x, y)
    if not (self:is_my_active_piece(x, y)) then
      return { }
    end
    local moves = { }
    local _list_0 = {
      {
        -1,
        0
      },
      {
        1,
        0
      },
      {
        0,
        -1
      },
      {
        0,
        1
      }
    }
    for _index_0 = 1, #_list_0 do
      local _des_0 = _list_0[_index_0]
      local dx, dy
      dx, dy = _des_0[1], _des_0[2]
      local nx, ny = x + dx, y + dy
      if self:is_valid_position(nx, ny) and self.plateau[ny][nx] == 0 then
        insert(moves, {
          nx,
          ny
        })
      end
    end
    return moves
  end
  _with_0.get_jumps = function(self, x, y, exclude_captures)
    if exclude_captures == nil then
      exclude_captures = { }
    end
    if not (self:is_my_active_piece(x, y)) then
      return { }
    end
    local jumps = { }
    local opponent = 3 - self.joueur
    local _list_0 = {
      {
        -1,
        0
      },
      {
        1,
        0
      },
      {
        0,
        -1
      },
      {
        0,
        1
      }
    }
    for _index_0 = 1, #_list_0 do
      local _des_0 = _list_0[_index_0]
      local dx, dy
      dx, dy = _des_0[1], _des_0[2]
      local nx, ny = x + dx, y + dy
      if self:is_valid_position(nx, ny) and self.plateau[ny][nx] ~= 0 then
        local lx, ly = nx + dx, ny + dy
        if self:is_valid_position(lx, ly) and self.plateau[ly][lx] == 0 then
          local jumped_piece = self.plateau[ny][nx]
          if jumped_piece == opponent then
            local capture_key = tostring(nx) .. "," .. tostring(ny)
            if not exclude_captures[capture_key] then
              insert(jumps, {
                lx,
                ly,
                capture = {
                  nx,
                  ny
                }
              })
            end
          elseif jumped_piece == self.joueur or jumped_piece == opponent + 10 then
            insert(jumps, {
              lx,
              ly
            })
          end
        end
      end
    end
    return jumps
  end
  _with_0.get_moves = function(self, x, y)
    if not (self:is_my_piece(x, y)) then
      return { }
    end
    local jumps = self:get_jumps(x, y)
    if #jumps > 0 then
      return jumps
    end
    return self:get_simple_moves(x, y)
  end
  _with_0.check_captures_at_position = function(self, x, y)
    local captured = { }
    local opponent = 3 - self.joueur
    if self.plateau[y][x] == opponent then
      if x > 1 and x < 8 then
        if self.plateau[y][x - 1] == self.joueur and self.plateau[y][x + 1] == self.joueur then
          captured[#captured + 1] = {
            x,
            y
          }
        end
      end
      if y > 1 and y < 8 then
        if self.plateau[y - 1][x] == self.joueur and self.plateau[y + 1][x] == self.joueur then
          captured[#captured + 1] = {
            x,
            y
          }
        end
      end
      if x == 1 and y == 1 then
        if self.plateau[y + 1][x] == self.joueur and self.plateau[y][x + 1] == self.joueur then
          captured[#captured + 1] = {
            x,
            y
          }
        end
      elseif x == 8 and y == 1 then
        if self.plateau[y + 1][x] == self.joueur and self.plateau[y][x - 1] == self.joueur then
          captured[#captured + 1] = {
            x,
            y
          }
        end
      elseif x == 1 and y == 8 then
        if self.plateau[y - 1][x] == self.joueur and self.plateau[y][x + 1] == self.joueur then
          captured[#captured + 1] = {
            x,
            y
          }
        end
      elseif x == 8 and y == 8 then
        if self.plateau[y - 1][x] == self.joueur and self.plateau[y][x - 1] == self.joueur then
          captured[#captured + 1] = {
            x,
            y
          }
        end
      end
    end
    return captured
  end
  _with_0.check_all_captures = function(self)
    local all_captured = { }
    local opponent = 3 - self.joueur
    for y = 1, 8 do
      for x = 1, 8 do
        if self.plateau[y][x] == opponent then
          local captured = self:check_captures_at_position(x, y)
          for _index_0 = 1, #captured do
            local cap = captured[_index_0]
            if not (all_captured[tostring(cap[1]) .. "," .. tostring(cap[2])]) then
              all_captured[tostring(cap[1]) .. "," .. tostring(cap[2])] = cap
            end
          end
        end
      end
    end
    return all_captured
  end
  _with_0.check_captures_around = function(self, x, y)
    local captured_dict = { }
    local _list_0 = {
      {
        x,
        y
      },
      {
        x - 1,
        y
      },
      {
        x + 1,
        y
      },
      {
        x,
        y - 1
      },
      {
        x,
        y + 1
      }
    }
    for _index_0 = 1, #_list_0 do
      local pos = _list_0[_index_0]
      local nx, ny = pos[1], pos[2]
      if self:is_valid_position(nx, ny) then
        local captured = self:check_captures_at_position(nx, ny)
        for _index_1 = 1, #captured do
          local cap = captured[_index_1]
          if not (captured_dict[tostring(cap[1]) .. "," .. tostring(cap[2])]) then
            captured_dict[tostring(cap[1]) .. "," .. tostring(cap[2])] = cap
          end
        end
      end
    end
    return captured_dict
  end
  _with_0.remove_captured_pieces = function(self, captured_dict)
    for _, _des_0 in pairs(captured_dict) do
      local x, y
      x, y = _des_0[1], _des_0[2]
      local opponent = 3 - self.joueur
      if self.plateau[y][x] == opponent then
        self.plateau[y][x] = opponent + 10
        local _update_0 = self.joueur
        self.captured_to_remove[_update_0] = self.captured_to_remove[_update_0] + 1
      elseif self.plateau[y][x] == opponent + 10 then
        self.plateau[y][x] = opponent
        local _update_0 = self.joueur
        self.captured_to_remove[_update_0] = self.captured_to_remove[_update_0] - 1
      end
    end
  end
  _with_0.placer = function(self, from_x, from_y, to_x, to_y)
    if not (self:is_my_piece(from_x, from_y)) then
      return nil, "Not your piece"
    end
    if not (self:is_valid_position(to_x, to_y) and self.plateau[to_y][to_x] == 0) then
      return nil, "Invalid destination"
    end
    local valid_moves = self:get_moves(from_x, from_y)
    local is_valid = false
    local jumped_piece = nil
    for _index_0 = 1, #valid_moves do
      local move = valid_moves[_index_0]
      if move[1] == to_x and move[2] == to_y then
        is_valid = true
        jumped_piece = move.capture
        break
      end
    end
    if not (is_valid) then
      return nil, "Invalid move"
    end
    self.plateau[from_y][from_x] = 0
    self.plateau[to_y][to_x] = self.joueur
    if jumped_piece then
      local opponent = joueurs[self.joueur]
      self.plateau[jumped_piece[2]][jumped_piece[1]] = opponent + 10
      local _update_0 = self.joueur
      self.captured_to_remove[_update_0] = self.captured_to_remove[_update_0] + 1
    end
    local captured_dict = self:check_captures_around(to_x, to_y)
    self:remove_captured_pieces(captured_dict)
    self.last_move = {
      from_x,
      from_y,
      to_x,
      to_y,
      captures = self.captures[self.joueur]
    }
    if jumped_piece then
      local further_jumps = self:get_jumps(to_x, to_y)
      if #further_jumps > 0 then
        self.jumping_piece = {
          to_x,
          to_y
        }
        return true, "jump_sequence"
      end
    end
    self.jumping_piece = nil
    self.joueur = joueurs[self.joueur]
    self.captures[self.joueur] = self.captured_to_remove[self.joueur]
    self.captured_to_remove[self.joueur] = 0
    return true
  end
  _with_0.remove_captured_piece = function(self, x, y)
    local opponent = joueurs[self.joueur]
    if self.plateau[y][x] == opponent + 10 then
      self.plateau[y][x] = 0
      local _update_0 = self.joueur
      self.captures[_update_0] = self.captures[_update_0] - 1
      local _update_1 = self.joueur
      self.captured_to_remove[_update_1] = self.captured_to_remove[_update_1] - 1
      return true
    end
    return false
  end
  _with_0.coup_possible = function(self)
    for y = 1, 8 do
      for x = 1, 8 do
        if self.plateau[y][x] == self.joueur then
          local moves = self:get_moves(x, y)
          if #moves > 0 then
            return true
          end
        end
      end
    end
    return false
  end
  _with_0.end_jump_sequence = function(self)
    self.jumping_piece = nil
    self.joueur = joueurs[self.joueur]
    return true
  end
  _with_0.game_over = function(self)
    local white_pieces, black_pieces = self:count_pieces()
    if white_pieces == 1 or black_pieces == 1 then
      return true, white_pieces == 1 and 2 or 1
    end
    if not (self:coup_possible()) then
      local winner = joueurs[self.joueur]
      return true, winner
    end
    return false
  end
  _with_0.sauver = function(self)
    do
      local f = open(SAV, "w")
      if f then
        f:write(tostring(self.joueur) .. "\n")
        f:write(tostring(self.phase) .. "\n")
        f:write(tostring(self.captures[1]) .. "\n")
        f:write(tostring(self.captures[2]) .. "\n")
        f:write(tostring(self.pieces_placed[1]) .. "\n")
        f:write(tostring(self.pieces_placed[2]) .. "\n")
        f:write(tostring(self.captured_to_remove[1]) .. "\n")
        f:write(tostring(self.captured_to_remove[2]) .. "\n")
        f:write(self:afficher())
        return f:close()
      end
    end
  end
  _with_0.scores = function(self)
    return self.captures or {
      0,
      0
    }
  end
  return _with_0
end
