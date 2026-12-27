local M = {}
function M.new(gui)
  local c = {gui = gui, h = 0}
  function c:begin()
    self.canvas = self.canvas or self.gui.canvas({layer = 68, units = "pixels"})
    local size = self.canvas:screen()
    local w, h = size.w, size.h
    assert(w > 0 and h > 0 and w <= 32768 and h <= 32768, 'invalid MDL screen')
    self.h, self.dirty = h, true
    self.canvas:begin()
    return w, h
  end
  local function color(self, argb)
    if self.argb ~= argb then
      self.argb, self.rgba = argb, {argb[2], argb[3], argb[4], argb[1]}
    end
    return self.rgba
  end
  function c:line(x, y, u, v, width, argb)
    if (u-x)^2 + (v-y)^2 < 0.000001 then return end
    self.canvas:line(x, self.h - y, u, self.h - v, width, color(self,argb))
  end
  function c:ring(x, y, spec, argb)
    self.canvas:circle(x, self.h-y, spec.radius_px, color(self,argb),
      {segments=spec.segments, ring=spec.width_px})
  end
  function c:finish() if self.canvas then self.canvas:finish() end end
  function c:clear()
    if self.canvas and self.dirty then self.canvas:clear(); self.dirty = false end
  end
  function c:destroy()
    local canvas = self.canvas
    self.canvas, self.dirty = nil, false
    if canvas then canvas:destroy() end
  end
  return c
end
return M
