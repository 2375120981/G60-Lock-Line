local received
local canvas = {w=1920,h=1080}
function canvas:screen() return {w=self.w,h=self.h} end
function canvas:begin() self.begun=true end
function canvas:line(x,y,u,v,width,rgba) received={x,y,u,v,width,rgba} end
function canvas:finish() self.finished=true end
function canvas:clear() self.cleared=true end
function canvas:destroy() self.destroyed=true end
local gui={canvas=function(opts) return canvas end}
local c=require('line_canvas').new(gui)
local w,h=c:begin()
assert(w==1920 and h==1080)
c:line(10,20,40,80,2,{255,12,34,56})
assert(received[1]==10 and received[2]==1060 and received[3]==40 and received[4]==1000 and received[5]==2)
assert(received[6][1]==12 and received[6][2]==34 and received[6][3]==56 and received[6][4]==255)
c:finish()
c:clear()
c:destroy()
assert(canvas.finished and canvas.cleared and canvas.destroyed)
