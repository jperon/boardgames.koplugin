local FauxUIManager = { }
FauxUIManager.__index = FauxUIManager
FauxUIManager.new = function()
  return setmetatable({
    queue = { },
    handles = 0
  }, FauxUIManager)
end
FauxUIManager.scheduleIn = function(self, ms, fn)
  self.handles = self.handles + 1
  self.queue[#self.queue + 1] = {
    h = self.handles,
    fn = fn
  }
  return self.handles
end
FauxUIManager.unschedule = function(self, handle)
  if not (handle) then
    return 
  end
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = self.queue
    for _index_0 = 1, #_list_0 do
      local t = _list_0[_index_0]
      if t.h ~= handle then
        _accum_0[_len_0] = t
        _len_0 = _len_0 + 1
      end
    end
    self.queue = _accum_0
  end
end
FauxUIManager.drain = function(self)
  while #self.queue > 0 do
    local t = table.remove(self.queue, 1)
    t.fn()
  end
end
FauxUIManager.pending = function(self)
  return #self.queue
end
return FauxUIManager
