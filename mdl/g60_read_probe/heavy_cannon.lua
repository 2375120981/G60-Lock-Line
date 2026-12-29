-- Only use resources assigned to the verified network type.
local M={}
local missing=require('missing_position')
local function call(f,...)
    if type(f)=='function' then
        local ok,v=pcall(f,...)
        if ok then return v end
    end
    return nil
end
function M.new(E,vector,d2)
    local G,U,W,S=E.GameSession,E.Unit,E.World,E.UnitSynchronizer or {}
    local function position(u,from)
        if not u or call(U.alive,u)~=true then return end
        local n=call(U.num_scene_graph_items,u)
        if type(n)~='number' or n<1 or n>65536 then return end
        local p=vector(call(U.world_position,u,n>1 and 1 or 0))
        if p and d2(p,{0,0,0})>.01 and d2(p,from)<100^2 then return p end
    end
    return function(session,world,lock,from,now)
        local id=lock.id
        local spec=missing[lock.hash]
        if not spec then return nil,'UNLISTED' end
        if spec.syncOnly then return nil,'STATIC_GUARD' end
        if call(G.game_object_exists,session,id)~=true or
            call(G.game_object_is_type,session,id,spec.alias)~=true then return nil,'CANNON_GONE' end
        local sy=call(G.unit_synchronizer,session)
        local direct=sy and call(S.game_object_id_to_unit,sy,id)
        if direct and call(U.alive,direct)==true then
            if call(S.unit_to_game_object_id,sy,direct)~=id then return nil,'CANNON_CONFLICT' end
            local p=position(direct,from)
            if p then return p,'CANNON_ID' end
            return nil,'CANNON_INVALID'
        end
        if not spec.resource then return nil,'NO_VERIFIED_RESOURCE' end
        local t=lock.cannon or {}
        lock.cannon=t
        if now<(t.next or 0) then return t.point,t.reason end
        t.next=now+.05
        local prev=t.from
        t.from=from
        t.point=nil
        local rid=call((E.IdString64 or {}).from_hex,spec.resource)
        local list=rid and call(W.units_by_resource,world,rid)
        local function miss(reason)
            t.candidate=nil;t.hits=0;t.reason=reason
            return nil,reason
        end
        if type(list)~='table' then return miss('CANNON_NO_LIST') end
        local count,aligned,chosen,pos=0,0
        local travel=prev and math.sqrt(d2(prev,from)) or 0
        for _,u in pairs(list) do
            count=count+1
            if count>64 then return miss('CANNON_LIMIT') end
            if call(U.alive,u)==true then
                local back=sy and call(S.unit_to_game_object_id,sy,u)
                if back==id then
                    local p=position(u,from)
                    if p then t.point=p;t.reason='CANNON_REVERSE';return p,t.reason end
                elseif (not back or back==32767) and travel>.05 and travel<8 then
                    local p=position(u,from)
                    if p then
                        local dist=math.sqrt(d2(p,from))
                        local dot=0
                        for i=1,3 do dot=dot+(from[i]-prev[i])*(p[i]-from[i]) end
                        if dist<80 and dot>travel*dist*.94 then
                            aligned=aligned+1;chosen=u;pos=p
                        end
                    end
                end
            end
        end
        if count==0 then return miss('CANNON_EMPTY') end
        if aligned~=1 then return miss(aligned>1 and 'CANNON_AMBIGUOUS' or 'CANNON_WAIT') end
        t.hits=t.candidate==chosen and t.hits+1 or 1
        t.candidate=chosen
        t.reason='CANNON_CONFIRM'
        if t.hits>=3 then t.point=pos;t.reason='CANNON_ESTIMATE' end
        return t.point,t.reason
    end
end
return M