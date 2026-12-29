local profiles=require('enemy_presets')
local M={}
local types,queries,canonical={},{},{}
-- Steam 27243501: these objects have no position (8bbeb160).
local noRoot=require('missing_position')
local protected={}
function M.sync_only(lock)
    local spec=noRoot[lock.hash]
    return spec and spec.syncOnly==true
end
for _,p in ipairs(profiles) do
    for token in p[3]:gmatch('%S+') do
        local hash,name=token:match('^(%x+):?(.*)$')
        canonical[hash]=hash;if name~='' then canonical[name]=hash end
        types[hash]=p
        if name~='' then types[name]=p end
        local q={hash,name,p}
        if noRoot[hash] and noRoot[hash].syncOnly then protected[#protected+1]=q
        elseif noRoot[hash] or p[1]=='Fabricator' then table.insert(queries,1,q)
        else queries[#queries+1]=q end
    end

end

local function call(fn,...)
    if type(fn)=='function' then
        local ok,v=pcall(fn,...)
        if ok then return v end
    end
    return nil
end
local function lookup(ids,v)
    if type(v)=='userdata' then v=call(ids.to_hex,v) end
    if type(v)=='number' and math.abs(v)<=4294967295 and v==math.floor(v) then
        v=string.format('%08x',v%4294967296)
    end
    if type(v)~='string' then return nil end
    v=v:lower()
    if types[v] then return types[v],canonical[v] end
    local h=v:match('^#id%[(%x+)%]$') or v:gsub('^0x','')
    if #h<=8 and h:match('^%x+$') then
        h=string.rep('0',8-#h)..h
        return types[h],h
    end
end

function M.no_root(s) return noRoot[s.hash]~=nil end
function M.can_read(E,s)
    if s.hash and types[s.hash] then return not noRoot[s.hash] end
    -- Unknown types need a verified schema. Never probe the field by reading it.
    if s.allowed==nil then
        s.allowed=false
        local info=s.typeName and call((E.Network or {}).object_info,s.typeName)
        if type(info)=='table' and type(info.fields)=='table' then
            for _,f in pairs(info.fields) do
                if type(f)=='table' then
                    local _,h=lookup(E.IdString32 or {},f.id)
                    if h=='8bbeb160' then s.allowed=true;break end
                end
            end
        end
    end
    return s.allowed
end

-- State belongs to one uninterrupted lock. Never cache a world point.
function M.identify(E,session,s,unit)
    if s.profile then return s.profile end
    local G,ids=E.GameSession,E.IdString32 or {}
    if not s.cursor then
        -- Identify guarded objects on the first tick, before generic type/schema lookups.
        for _,q in ipairs(protected) do
            if call(G.game_object_is_type,session,s.id,q[2])==true then
                s.hash=q[1];s.profile=q[3]
                return s.profile
            end
        end
        s.cursor=1
        local byId,hash=lookup(ids,call(G.game_object_type,session,s.id))
        s.typeName=call(G.game_object_type_name,session,s.id)
        local byName,namedHash=lookup(ids,s.typeName)
        s.hash=byId and hash or namedHash or hash
        s.profile=byId or byName
        -- An explicit unknown network hash can reuse an existing mesh.
        s.unknown=not s.profile and (hash or namedHash)
    end

    -- Some hosts only expose is_type. Bound work and cache misses too.
    if not s.profile and type(G.game_object_is_type)=='function' then
        for i=s.cursor,math.min(#queries,s.cursor+31) do
            local q=queries[i]
            s.cursor=i+1
            local key=q[2]
            if key=='' then key=call(ids.from_hex,q[1]) end
            if key and call(G.game_object_is_type,session,s.id,key)==true then
                s.profile=q[3];s.hash=q[1]
                break
            end
        end
    end
    return s.profile
end
return M
