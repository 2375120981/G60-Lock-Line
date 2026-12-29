-- Snapshot fixed structures only. Keep numeric positions, never live units or poses.
local M={}
local enabled={['398e6cd8']=true,['f7335279']=true}
local zero={0,0,0}
function M.new(E,call,vector,d2,emit)
    local U,W,Mat=E.Unit or {},E.World or {},E.Matrix4x4 or {}
    return function(world,lock,from,now,mark)
        if not enabled[lock.hash] then return nil,'STATIC_GUARD' end
        if type(U.world_pose)~='function' or type(Mat.translation)~='function' then
            return nil,'STATIC_NO_API'
        end
        local t=lock.static or {hits=0}
        lock.static=t
        if t.root then return t.root,'STATIC_MATCH' end
        local prev=t.from
        if not prev then t.from=from;return nil,'STATIC_WAIT' end
        local travel=math.sqrt(d2(prev,from))
        if travel<.12 then return nil,t.reason or 'STATIC_WAIT' end
        t.from=from
        local function miss(reason)
            t.last=nil;t.hits=0;t.reason=reason
            return nil,reason
        end
        if travel>8 then return miss('STATIC_JUMP') end
        local profile=lock.profile
        if not t.points then
            if now<(t.retry or 0) then return nil,t.reason end
            t.retry=now+.35
            mark('static.list.'..lock.hash)
            local rid=call((E.IdString64 or {}).from_hex,profile[4])
            local units=rid and call(W.units_by_resource,world,rid)
            if type(units)~='table' then return miss('STATIC_NO_LIST') end
            local points,n={},0
            for _ in pairs(units) do n=n+1 end
            if n>64 then return miss('STATIC_LIMIT') end
            local function read(unit,node)
                mark('static.pose'..node..'.'..lock.hash)
                local ok,pose=pcall(U.world_pose,unit,node)
                if not ok then return nil,'error='..tostring(pose):sub(1,100) end
                if not pose then return nil,'no_pose' end
                local v=call(Mat.translation,pose)
                if not v then return nil,'no_translation' end
                local p=vector(v)
                if not p then return nil,'invalid_'..type(v) end
                if d2(p,zero)<=.01 then return nil,'zero' end
                local dist=math.sqrt(d2(p,from))
                local desc=string.format('%.1f,%.1f,%.1f/%.1fm',p[1],p[2],p[3],dist)
                if dist>=100 then return nil,'far='..desc end
                return p,desc
            end
            local idx=0
            for _,unit in pairs(units) do
                idx=idx+1
                if call(U.alive,unit)==true then
                    local p,first=read(unit,0)
                    local count,second
                    if not p then
                        mark('static.count.'..lock.hash)
                        count=call(U.num_scene_graph_items,unit)
                        if type(count)=='number' and count>=2 and count<=65536
                            and count==math.floor(count) and call(U.alive,unit)==true then
                            p,second=read(unit,1)
                        end
                    end
                    if p then points[#points+1]=p end
                    if idx<=8 and (not t.reported or p) then
                        emit('TRACK','STATIC_NODE target='..lock.id..' candidate='..idx..
                            ' pose0='..first..' nodes='..tostring(count)..' pose1='..(second or '-'))
                    end
                end
            end
            t.reported=true
            emit('TRACK','STATIC type='..lock.hash..' target='..lock.id..' units='..n..' nearby='..#points)
            if #points==0 then return miss(n==0 and 'STATIC_EMPTY' or 'STATIC_NO_ROOT') end
            t.points=points
        end
        local chosen
        for _,p in ipairs(t.points) do
            local center={p[1],p[2],p[3]+profile[2]}
            local dot=0
            for i=1,3 do dot=dot+(from[i]-prev[i])*(center[i]-from[i]) end
            if dot>.94*travel*math.sqrt(d2(center,from)) then
                if chosen then return miss('STATIC_AMBIGUOUS') end
                chosen=p
            end
        end
        if not chosen then return miss('STATIC_OFF_AXIS') end
        t.hits=t.last==chosen and t.hits+1 or 1
        t.last=chosen
        if t.hits<2 then t.reason='STATIC_CONFIRM';return nil,t.reason end
        t.root=chosen;t.points=nil
        return chosen,'STATIC_MATCH'
    end
end
return M
