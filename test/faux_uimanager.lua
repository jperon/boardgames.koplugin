do
  local _with_0 = { }
  _with_0.nouveau = function(opts)
    if opts == nil then
      opts = { }
    end
    local u = {
      planifies = { },
      dirty = { },
      fermes = { },
      taches_executees = 0
    }
    setmetatable(u, {
      __index = _with_0.methodes
    })
    return u
  end
  _with_0.methodes = {
    scheduleIn = function(self, delai, fn)
      self.planifies[#self.planifies + 1] = {
        delai = delai,
        fn = fn
      }
      return fn
    end,
    unschedule = function(self, fn)
      local reste = { }
      local _list_0 = self.planifies
      for _index_0 = 1, #_list_0 do
        local p = _list_0[_index_0]
        if not (p.fn == fn) then
          reste[#reste + 1] = p
        end
      end
      self.planifies = reste
      return nil
    end,
    setDirty = function(self, widget, ...)
      self.dirty[#self.dirty + 1] = widget
      return true
    end,
    close = function(self, widget)
      self.fermes[#self.fermes + 1] = widget
      return true
    end,
    avancer = function(self, max)
      if max == nil then
        max = 10000
      end
      local n = 0
      while #self.planifies > 0 and n < max do
        local file = self.planifies
        self.planifies = { }
        for _index_0 = 1, #file do
          local p = file[_index_0]
          p.fn()
          n = n + 1
        end
      end
      self.taches_executees = self.taches_executees + n
      return n
    end
  }
  return _with_0
end
