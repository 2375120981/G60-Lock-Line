-- Offsets are measured offline from the vanilla bundles. A live Unit.box
-- includes replacement geometry, so it must never determine the offset.
local M={}
function M.new(d2)
    return function(lock,root,sync,blocked)
        local profile=lock.profile
        if root and profile then
            local dz=profile[2]
            local via='PRESET'
            if dz==false then dz=profile[5];via='VANILLA_BOX' end
            if type(dz)=='number' then
                return {root[1],root[2],root[3]+dz},via
            end
        end
        if sync and d2(sync,{0,0,0})>1 and (not root or d2(sync,root)<=625) then return sync,'SYNC' end
        if root then return root,blocked and 'RESOURCE_ROOT' or 'NETWORK_POSITION' end
        return nil,'WAIT_POSITION'
    end
end
return M
