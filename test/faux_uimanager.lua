do
  local _with_0 = { }
  _with_0.nouveau = function(opts)
    if opts == nil then
      opts = { }
    end
    local file = { }
    local u = {
      planifies = file,
      queue = file,
      dirty = { },
      fermes = { },
      taches_executees = 0,
      temps = 0
    }
    setmetatable(u, {
      __index = _with_0.methodes
    })
    return u
  end
  _with_0.new = _with_0.nouveau
  _with_0.methodes = {
    scheduleIn = function(self, delai, fn)
      self.planifies[#self.planifies + 1] = {
        delai = delai,
        fn = fn,
        echeance = self.temps + delai
      }
      return fn
    end,
    unschedule = function(self, fn)
      if not (fn) then
        return nil
      end
      local i = 1
      while i <= #self.planifies do
        if self.planifies[i].fn == fn then
          table.remove(self.planifies, i)
        else
          i = i + 1
        end
      end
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
    pending = function(self)
      return #self.planifies
    end,
    avancer = function(self, max)
      if max == nil then
        max = 10000
      end
      local n = 0
      while #self.planifies > 0 and n < max do
        local p = table.remove(self.planifies, 1)
        p.fn()
        n = n + 1
      end
      self.taches_executees = self.taches_executees + n
      return n
    end,
    drain = function(self, max)
      return self:avancer(max)
    end,
    avancer_temps = function(self, dt_s)
      self.temps = self.temps + dt_s
      local n = 0
      local encore = true
      while encore do
        encore = false
        local i = 1
        while i <= #self.planifies do
          if (self.planifies[i].echeance or 0) <= self.temps then
            local p = table.remove(self.planifies, i)
            p.fn()
            n = n + 1
            encore = true
          else
            i = i + 1
          end
        end
      end
      self.taches_executees = self.taches_executees + n
      return n
    end
  }
  return _with_0
end
