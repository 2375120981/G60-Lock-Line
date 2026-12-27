-- G-60 has its own Unit resource. G-50 shares the field layout, not the type.
local Lines=require('probe_lines')
local Owned=require('owned_ids')
local Spatial=require('probe_spatial_center')
local Anchor=require('model_anchor')
local M={}
local RESOURCE='8e325c933e55bf62'
local TYPE='bn10fvo' -- IdString32 AAC34D6B
local ORIGIN={0,0,0}
local fields={
    has_been_thrown='23f4fac3', has_exploded='1fd8c429', position='8bbeb160', throwable_position='6ac6c2b5',
    target_goid='ac08fe53', target_position='7a4bdbbe',
    is_activated='974988fb', is_armed='b0e87fae', enabled_state='5dd8181b', thrower='1c3842b6'
}
local function call(fn,...)
    if type(fn)~='function' then return nil end
    local ok,a,b,c=pcall(fn,...)
    if ok then return a,b,c end
end
local function valid_id(n)
    return type(n)=='number' and n>=0 and n<32767 and n==math.floor(n)
end
local function finite(x) return type(x)=='number' and math.abs(x)<100000 end
local function coords(p)
    if not p then return '-' end
    return string.format('%.2f,%.2f,%.2f',p[1],p[2],p[3])
end
local function distance2(a,b)
    return (a[1]-b[1])^2+(a[2]-b[2])^2+(a[3]-b[3])^2
end
function M.new(E,emit,settings)
    local A,N,G=E.Application or {},E.Network or {},E.GameSession or {}
    local W,U,S=E.World or {},E.Unit or {},E.UnitSynchronizer or {}
    local lines=Lines.new(E,emit,settings)
    local api={}
    local time,nextScan,nextSchema=0,0,0
    local world,session,rid,schema,status
    local spatial,spatialAt
    local tracked,entries={},{}
    local owned=Owned.new(E,TYPE)
    local nextStats,resourceCount=0,0
    local function report(s)
        if status~=s then status=s;emit('READER',s) end
    end
    local function reset(w,s)
        lines.shutdown()
        if spatial then spatial.reset();spatialAt=nil end
        world,session,rid,schema=w,s,nil,nil
        tracked,entries={},{};nextScan=0;nextSchema=0
        owned=Owned.new(E,TYPE)
        nextStats=time+1;resourceCount=0;status=nil
    end
    local function vector(v)
        local x,y,z
        if type(v)=='table' then
            x,y,z=v.x or v[1],v.y or v[2],v.z or v[3]
        elseif type(v)=='userdata' and E.Vector3 then
            x,y,z=call(E.Vector3.to_elements,v)
            if x==nil then x,y,z=call(E.Vector3.x,v),call(E.Vector3.y,v),call(E.Vector3.z,v) end
        end
        if finite(x) and finite(y) and finite(z) then return {x,y,z} end
    end
    spatial=Spatial.new(E,emit,vector)
    local function warm_models()
        -- A single bounded pass per frame, shared by simultaneous grenades.
        if spatialAt~=time and type(U.box)=='function' and type(U.num_meshes)=='function' then
            spatialAt=time
            spatial.step(time,true,192)
        end
    end
    local function unit_position(unit)
        local n=call(U.num_scene_graph_items,unit)
        if type(n)=='number' and n>0 and n<=65536 then
            return vector(call(U.world_position,unit,n>1 and 1 or 0))
        end
    end
    local function ensure_schema()
        if schema then return true end
        if time<nextSchema then return false end
        nextSchema=time+1
        local info=call(N.object_info,TYPE)
        if type(info)~='table' or type(info.fields)~='table' then
            report('WAIT_SCHEMA AAC34D6B');return false
        end
        local found={}
        for _,f in pairs(info.fields) do
            local h=type(f)=='table' and f.id
            if type(h)=='number' then h=string.format('%08x',h%4294967296)
            elseif type(h)=='userdata' then h=call((E.IdString32 or {}).to_hex,h) end
            if h~=nil then
                local key=tostring(h):lower():gsub('^0x','')
                found[key]=true
            end
        end
        for _,key in ipairs({'has_been_thrown','has_exploded','target_goid','target_position'}) do
            if not found[fields[key]] then report('SCHEMA_MISSING '..key);return false end
        end
        schema=found
        report('SCHEMA_OK AAC34D6B')
        return true
    end
    local function field(id,name)
        if not schema[fields[name]] then return nil end
        local value=call(G.game_object_field,session,id,name)
        return value
    end
    local function discover()
        owned.scan(session,time)
        rid=rid or call((E.IdString64 or {}).from_hex,RESOURCE)
        local units=rid and call(W.units_by_resource,world,rid)
        tracked={}
        resourceCount=type(units)=='table' and 0 or -1
        if type(units)=='table' then
            for _,unit in pairs(units) do
                if call(U.alive,unit)==true then
                    tracked[unit]=true
                    resourceCount=resourceCount+1
                end
            end
        end
    end
    local function flag(v)
        if v==true or v==1 then return true end
        if v==false or v==0 then return false end
    end
    local function sample(sync,id,unit,e)
        if call(G.game_object_exists,session,id)~=true
            or call(G.game_object_is_type,session,id,TYPE)~=true then e.anchor=nil;return end
        if not unit and sync then
            local mapped=call(S.game_object_id_to_unit,sync,id)
            if mapped and call(U.alive,mapped)==true and call(S.unit_to_game_object_id,sync,mapped)==id then
                unit=mapped
            end
        end
        local exploded=flag(field(id,'has_exploded'))
        local thrown=flag(field(id,'has_been_thrown'))
        if exploded==true then
            e.anchor=nil
            if not e.ended then emit('TRACK','g60='..id..' exploded');e.ended=true end
            return
        end
        if thrown==false then
            e.anchor=nil
            if not e.held then emit('TRACK','g60='..id..' held');e.held=true end
            return
        end
        if thrown~=true or exploded~=false then e.anchor=nil;report('WAIT_THROW_FLAGS');return end
        e.ended=false
        local from=unit and unit_position(unit)
        local source='UNIT'
        if not from then
            local flight=vector(field(id,'throwable_position'))
            local pos=vector(field(id,'position'))
            if flight and distance2(flight,ORIGIN)>.01 then from=flight;source='THROWABLE'
            else from=pos;source='POSITION' end
        end
        if not from then report('WAIT_SOURCE_POSITION');return end
        local target=field(id,'target_goid')
        local point=vector(field(id,'target_position'))
        local root,to,centerReason
        local kind='NO_LOCK'
        -- A stale point after a lock breaks must never keep a line alive.
        if valid_id(target) and target~=id and call(G.game_object_exists,session,target)==true then
            if not e.anchor or e.anchor.id~=target then
                e.anchor={id=target,start=time,building=Anchor.fabricator(E,session,target)}
            end
            if e.anchor.building then
                -- Static outpost mods can replace the entire scene graph.
                root=vector(call(G.game_object_field,session,target,'position'))
                if root and distance2(root,ORIGIN)>.01 then
                    to,kind,centerReason=Anchor.point(e.anchor.building,root)
                    kind='FABRICATOR_NET'
                elseif point and distance2(point,ORIGIN)>1 then
                    to,kind=point,'SYNC'
                else
                    kind='WAIT_TARGET_POSITION'
                end
            else
                local targetUnit=sync and call(S.game_object_id_to_unit,sync,target)
                local mapped=targetUnit~=nil and call(U.alive,targetUnit)==true
                if targetUnit~=nil and (not mapped or call(S.unit_to_game_object_id,sync,targetUnit)~=target) then
                    kind='BAD_TARGET_MAPPING'
                else
                    if mapped then root=unit_position(targetUnit) end
                    if not root then
                        local pos=vector(call(G.game_object_field,session,target,'position'))
                        if pos and distance2(pos,ORIGIN)>.01 then root=pos end
                    end
                    if root and distance2(root,ORIGIN)<=.01 then root=nil end
                    local model=mapped and targetUnit or nil
                    local lock=e.anchor
                    if mapped and lock.unit and lock.unit~=model then
                        lock={id=target,start=time}
                        e.anchor=lock
                    end
                    if mapped then lock.unit=model end
                    if root then
                        local preset=Anchor.identify(E,session,lock,model)
                        if preset then
                            to,kind,centerReason=Anchor.point(preset,root)
                        elseif model then
                            to=spatial.unit_center(model,root)
                            if to then kind='UNIT_CENTER' end
                        else
                            warm_models()
                            to,centerReason,model=spatial.resolve(target,root)
                            preset=Anchor.model(E,lock,model)
                            if preset then to,kind,centerReason=Anchor.point(preset,root)
                            elseif to then kind='MODEL_CENTER' end
                        end
                    end
                    if not to then
                        if point and distance2(point,ORIGIN)>1 and (not root or distance2(point,root)<=25^2) then
                            to,kind=point,'SYNC'
                        elseif root and not model and spatialAt==time and time-lock.start<.18 then
                            kind='WAIT_MODEL'
                        elseif root then to,kind=root,'TARGET_POSITION'
                        else kind='WAIT_TARGET_POSITION' end
                    end
                end
            end
        end
        if kind=='NO_LOCK' or kind=='BAD_TARGET_MAPPING' then e.anchor=nil end
        local key=tostring(id)..'/'..tostring(target)..'/'..kind..'/'..source
        if (e.key~=key or (e.samples or 0)<4) and time>=(e.logAt or 0) then
            e.key=key;e.logAt=time+.25;e.samples=(e.samples or 0)+1
            emit('TRACK',string.format('g60=%d thrower=%s target=%s via=%s source=%s from=%s sync=%s root=%s end=%s match=%s activated=%s armed=%s state=%s',
                id,tostring(field(id,'thrower')),tostring(target),kind,source,coords(from),coords(point),coords(root),coords(to),centerReason or "-",
                tostring(field(id,'is_activated')),tostring(field(id,'is_armed')),tostring(field(id,'enabled_state'))))
        end
        return {id=id,from=from,to=to,target=target,confirming=kind=='WAIT_MODEL'}
    end
    function api.update(dt)
        if api.stopped then return end
        time=time+dt
        if not next(tracked) and not owned.busy() and time<nextScan then return end
        local s=call(N.game_session)
        local w=s and call(A.main_world)
        local live=false
        if w then
            local worlds=call(A.worlds)
            if type(worlds)=='table' then
                for _,v in pairs(worlds) do if v==w then live=true;break end end
            end
        end
        if not live then
            if world then reset(nil,nil) end
            nextScan=time+.25;report('WAIT_SESSION');return
        end
        if world~=w or session~=s then reset(w,s) end
        if time>=nextScan then nextScan=time+.1;discover() end
        local network=owned.step(s,time)
        local ready=ensure_schema()
        local sync=next(tracked) or next(network)
        if sync then sync=call(G.unit_synchronizer,s) end
        local candidates={}
        for id in pairs(network) do candidates[id]=false end
        if sync then
            for unit in pairs(tracked) do
                if call(U.alive,unit)==true then
                    local id=call(S.unit_to_game_object_id,sync,unit)
                    if valid_id(id) and call(G.game_object_exists,s,id)==true
                        and call(S.game_object_id_to_unit,sync,id)==unit then candidates[id]=unit end
                else tracked[unit]=nil end
            end
        end
        local count=0
        for id in pairs(entries) do if candidates[id]==nil then entries[id]=nil end end
        local rows={}
        for id,unit in pairs(candidates) do
            count=count+1
            if ready then
                local e=entries[id] or {}
                entries[id]=e
                local row=sample(sync,id,unit,e)
                if row then rows[#rows+1]=row end
            end
        end
        if time>=nextStats then
            nextStats=time+10
            emit('READER',string.format('SCAN resource=%d %s candidates=%d active=%d schema=%s',
                resourceCount,owned.summary(),count,#rows,tostring(ready)))
        end
        local locked={}
        for _,row in ipairs(rows) do if row.to or row.confirming then locked[row.target]=true end end
        spatial.retain(locked)
        lines.draw(rows)
    end
    function api.set_settings(values) lines.set_settings(values) end
    function api.shutdown()
        if not api.stopped then api.stopped=true;reset(nil,nil) end
    end
    return api
end
return M
