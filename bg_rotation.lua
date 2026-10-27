local Blitbuffer = require("ffi/blitbuffer")
local floor
floor = math.floor
local Rot = { }
Rot.blit_tourne = function(bb, sprite_bb, cx, cy, cache)
  local rs = nil
  if cache then
    rs = cache[sprite_bb]
    if not (rs) then
      rs = sprite_bb:rotatedCopy(180)
      cache[sprite_bb] = rs
    end
  else
    rs = sprite_bb:rotatedCopy(180)
  end
  bb:blitFrom(rs, floor(cx - rs:getWidth() / 2), floor(cy - rs:getHeight() / 2))
  if not (cache) then
    if rs.free then
      rs:free()
    end
  end
  return nil
end
Rot.dessiner_tourne = function(bb, w, h, cx, cy, fond, fn)
  local type = Blitbuffer.TYPE_BB8
  if bb.getType then
    type = bb:getType()
  end
  local tmp = Blitbuffer.new(w, h, type)
  tmp:fill(fond)
  fn(tmp, floor(w / 2), floor(h / 2))
  local rs = tmp:rotatedCopy(180)
  bb:blitFrom(rs, floor(cx - w / 2), floor(cy - h / 2))
  if rs.free then
    rs:free()
  end
  if tmp.free then
    tmp:free()
  end
  return nil
end
return Rot
