-- Camera.world_to_screen uses bottom-left pixels. Only line_canvas draws.
local Projection=require('line_projection')
local CameraSelector=require('line_camera_selector')
local MarkerShapes=require('line_marker_shapes')
local Canvas=require('line_canvas')
local M={}
function M.new(E,emit,config)
    local visual=config.visual_style
    local selector=CameraSelector.new(E,emit)
    local mdl=rawget(_G,'MDL3')
    local gui=mdl and mdl.gui or (rawget(_G,'MDL') or {}).gui
    assert(gui and (gui.api or 0)>=1,'MDL3.gui api 1 required')
    local pen=Canvas.new(gui)
    local R={}
    function R:clear()
        self.camera_model=nil
        pen:clear()
    end
    function R:destroy()
        self.camera_model=nil
        selector:reset()
        pen:destroy()
    end
    function R:draw(segments)
        local main=E.Application.main_world()
        local model=main and selector:sample(main)
        if not model then self:clear();return true end
        self.camera_model=true -- no camera userdata retained beyond this frame
        emit('canvas_begin')
        local w,h=pen:begin()
        local view=E.Vector2(w,h)
        local V=E.Vector3
        local function project(p)
            emit('project')
            local v=E.Camera.world_to_screen(model.camera,V(p[1],p[2],p[3]),nil,view)
            local x,y=V.x(v),V.y(v)
            if math.abs(x)<1e10 and math.abs(y)<1e10 then return {x,y} end
        end
        local function stroke(a,b,width)
            if not a or not b then return end
            a,b=Projection.rect_clip(a,b,w,h)
            if a then pen:line(a[1],a[2],b[1],b[2],width,visual.color_argb) end
        end
        local function marker(spec,center)
            if not center or not MarkerShapes.is_screen(spec) then return end
            if spec.style=='ring' then
                if center[1]>=0 and center[1]<=w and center[2]>=0 and center[2]<=h then
                    pen:ring(center[1],center[2],spec,visual.color_argb)
                end
                return
            end
            for _,s in ipairs(MarkerShapes.screen(spec,center)) do
                stroke(s.from,s.to,spec.width_px or 1.5)
            end
        end
        for _,s in ipairs(segments) do
            local a,b=Projection.near_clip(s.from,s.to,model.position,model.forward,model.near)
            if a then
                local pa=project(a)
                local pb=pa
                if a~=b then
                    pb=project(b)
                    stroke(pa,pb,s.marker and visual.target_marker.width_px or visual.line_width_px)
                end
                -- Do not attach markers to synthetic near-plane intersections.
                if a==s.from then marker(s.start_marker,pa) end
                if b==s.to then marker(s.end_marker,pb) end
            end
        end
        emit('canvas_finish')
        pen:finish()
        emit('complete')
        return true
    end
    return R
end
return M
