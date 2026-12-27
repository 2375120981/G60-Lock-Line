local M={}
local function finite(v) return type(v)=='number' and v==v and math.abs(v)<1e7 end
function M.position(v)
    if type(v)=='table' then
        local x,y,z=v.x or v[1],v.y or v[2],v.z or v[3]
        if finite(x) and finite(y) and finite(z) then return {x,y,z} end
    elseif type(v)=='userdata' then
        local ok,s=pcall(tostring,v)
        if ok then
            local a,b,c=s:match('^Vector3%(([^,]+),%s*([^,]+),%s*([^%)]+)%)$')
            local x,y,z=tonumber(a),tonumber(b),tonumber(c)
            if finite(x) and finite(y) and finite(z) then return {x,y,z} end
        end
    end
end
return M
