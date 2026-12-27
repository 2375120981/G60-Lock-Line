-- Supplement resource discovery with replicated objects. Only inspect IDs
-- supplied by the session. Never read a field on an unclassified object.
local M={}
local function call(fn,...)
    if type(fn)~='function' then return nil end
    local ok,v=pcall(fn,...)
    if ok then return v end
end
function M.new(E,kind)
    local N,G=E.Network or {},E.GameSession or {}
    local known,active,pending={}, {}, {}
    local peerCount,objectCount,checks,misses=0,0,0,0
    local api={}
    function api.scan(session,now)
        local peers,seen={},{}
        local function add(peer)
            if peer==nil or #peers>=4 then return end
            local key=tostring(peer)
            if not seen[key] then seen[key]=true;peers[#peers+1]=peer end
        end
        add(call(N.peer_id))
        local list=call(G.peers,session)
        if type(list)~='table' then list=call(N.connections) end
        if type(list)=='table' then for _,peer in pairs(list) do add(peer) end end
        local fresh,new,ages={}, {}, {}
        peerCount,objectCount=0,0
        for _,peer in ipairs(peers) do
            local ids=call(G.objects_owned_by,session,peer)
            if type(ids)=='table' then
                peerCount=peerCount+1
                for _,id in pairs(ids) do
                    if type(id)=='number' and id>=0 and id<32767 and id%1==0 and not fresh[id] then
                        objectCount=objectCount+1
                        local t=known[id]
                        fresh[id]=t or 0
                        if not t then new[#new+1]=id
                        elseif t>0 and t<=now and not active[id] then
                            ages[#ages+1]=id;fresh[id]=0
                        end
                    end
                end
            end
        end
        for id in pairs(active) do if not fresh[id] then active[id]=nil end end
        -- Prioritize new throws over a large initial host inventory or rechecks.
        local queue=ages
        for _,id in ipairs(pending) do
            if fresh[id]==0 then queue[#queue+1]=id end
        end
        for _,id in ipairs(new) do queue[#queue+1]=id end
        known,pending=fresh,queue
    end
    function api.step(session,now)
        for _=1,math.min(32,#pending) do
            local id=table.remove(pending)
            known[id]=now+.2
            if call(G.game_object_exists,session,id)==true then
                local match=call(G.game_object_is_type,session,id,kind)
                checks=checks+1
                if match==true then active[id]=true
                elseif match==false then known[id]=now+2
                else misses=misses+1 end
            end
        end
        return active
    end
    function api.busy() return #pending>0 or next(active)~=nil end
    function api.summary()
        return string.format('peers=%d owned=%d pending=%d checked=%d unavailable=%d',
            peerCount,objectCount,#pending,checks,misses)
    end
    return api
end
return M
