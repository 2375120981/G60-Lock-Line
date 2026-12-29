-- Load every production module from the actual archive. Mock only host APIs.
local env=setmetatable({},{__index=_G});env._G=env
local loaded={}
env.require=function(name)
    assert(name:sub(1,#BASE)==BASE and SOURCES[name],name)
    if not loaded[name] then loaded[name]=setfenv(assert(loadstring(SOURCES[name],name)),env)() end
    return loaded[name]
end
env.io={open=function()error('unexpected file write')end}
local scene,session,menu='main','session',false
local scans,allUnits,reads,created,destroyed=0,0,0,0,0
local drawn,units={},{}
local live={[555]=true,[600]=true,[601]=true,[700]=true}
local mapping={[555]=11,[600]=12,[601]=13,[700]=14}
local reverse={[11]=555,[12]=600,[13]=601,[14]=700}
local positions={[11]={0,10,1},[12]={5,20,2},[13]={-3,17,1},[14]={1,11,1}}
local fields={has_been_thrown=false,has_exploded=false,position={1,10,1},
    target_goid=600,target_position={x=6,y=20,z=3},thrower=31}
local schema={fields={{id='23f4fac3'},{id=0x1fd8c429},{id='AC08FE53'},{id='7a4bdbbe'},
    {id='8bbeb160'},{id='1c3842b6'},{id='6ac6c2b5'}}}
local V=setmetatable({x=function(p)return p[1]end,y=function(p)return p[2]end,
    z=function(p)return p[3]end},{__call=function(_,...)return {...}end})
local E={
 Application={main_world=function()return scene end,worlds=function()return {scene}end},
 Network={game_session=function()return session end,
   object_info=function(name)assert(name=='bn10fvo');return schema end},
 GameSession={unit_synchronizer=function()return 'sync'end,
   game_object_exists=function(_,id)return live[id]==true end,
   game_object_is_type=function(_,id,name)return name=='bn10fvo' and (id==555 or id==700)end,
   game_object_field=function(_,id,key)
     assert(id==555 or id==700);reads=reads+1;return fields[key] end},
 UnitSynchronizer={unit_to_game_object_id=function(_,unit)return reverse[unit]end,
   game_object_id_to_unit=function(_,id)return mapping[id]end},
 Unit={alive=function(u)return u==1 or positions[u]~=nil end,
   num_scene_graph_items=function()return 2 end,
   world_position=function(u,node)assert(node==1);return positions[u]end,
   num_cameras=function(u)return u==1 and 1 or 0 end,camera=function()return 'cam'end},
 IdString64={from_hex=function(hex)assert(hex=='8e325c933e55bf62');return 'resource'end},
 World={units_by_resource=function(w,r)assert(w==scene and r=='resource');scans=scans+1;return units end,
   units=function()allUnits=allUnits+1;return {1}end,debug_camera_pose=function()return 1 end},
 Camera={world_pose=function()return 1 end,near_range=function()return .1 end,
   world_to_screen=function(_,p,_,view)return {view[1]/2+10*p[1],view[2]/2+10*p[3],1} end},
 Vector2=function(...)return {...}end,Vector3=V,
 Matrix4x4={translation=function()return {0,0,0}end,x=function()return {1,0,0}end,
   y=function()return {0,1,0}end,z=function()return {0,0,1}end},
 Window={show_cursor=function()return menu end}}
env.stingray=E
local width,height=1920,1080
env.MDL3={gui={api=1,canvas=function(opts)
    assert(opts.units=='pixels' and opts.layer==68)
    created=created+1
    local c={}
    function c:screen()return {w=width,h=height}end
    function c:begin()self.pending={}end
    function c:line(x,y,u,v,thick,color)
        assert(x>=0 and x<=width and y>=0 and y<=height and u>=0 and u<=width and v>=0 and v<=height)
        table.insert(self.pending,{x,y,u,v,thick,color})
    end
    function c:circle(x,y,r,color,opts)
        assert(r==6 and opts.segments==24 and opts.ring==1.5)
        table.insert(self.pending,{x,y,'ring'})
    end
    function c:finish()drawn=self.pending;self.pending=nil end
    function c:clear()drawn={}end
    function c:destroy()destroyed=destroyed+1;drawn={}end
    return c
end}}
local registered,values={},{}
env.ModOptionsMenu={api=1,register_option=function(id,spec)
    assert(spec.type=='choice' and spec.mod_id==ENTRY);registered[id]=spec
    values[id]=values[id] or spec.default;return true
end,get=function(id)return values[id]end}
do
    local anchor=env.require(BASE..'model_anchor')
    for _,p in ipairs(env.require(BASE..'enemy_presets')) do
        for token in p[3]:gmatch('%S+') do
            local h,name=token:match('^(%x+):?(.*)$')
            local host={GameSession={game_object_type=function()return tonumber(h,16)end}}
            assert(anchor.identify(host,session,{id=601})==p,token)
            host.GameSession.game_object_type=function()return 12 end
            host.IdString32={from_hex=function(x)return x end}
            host.GameSession.game_object_is_type=function(_,_,key)return key==(name=='' and h or name)end
            local state={id=601}
            for i=1,8 do anchor.identify(host,session,state) end
            assert(state.profile==p,token)
        end
    end
end
local addon=env.require(ENTRY)
assert(addon.name=='G60 锁定线' and addon.version==VERSION)
local errors,logs,cleanups={},{},{}
local ctx={settings={},on_cleanup=function(cb)table.insert(cleanups,cb)end,
 log=function(msg)
    if msg:find('ERROR') or msg:find('FAILED') then table.insert(errors,msg)end
    table.insert(logs,msg)
 end}
local function step(n)
    for i=1,n or 1 do addon.on_update(ctx,.01) end
    assert(#errors==0,table.concat(errors,' | '))
end
local function line(x,y,u,v)
    local l=drawn[1]
    assert(l and l[1]==x and l[2]==y and math.abs(l[3]-u)<.001 and math.abs(l[4]-v)<.001 and l[5]==2,
      'expected line '..u..','..v..' got '..#drawn..' strokes. '..table.concat(logs,' | '))
end
local readsTarget,bad,aux=0,0,0
local enemy='3d191f7a'
local G=E.GameSession
local networkPosition={-3,17,1}
local original=G.game_object_field
G.game_object_field=function(s,id,k)
    if id==600 then
        if k=='nkjr1ra' then aux=aux+1;return {10,20,30} end
        readsTarget=readsTarget+1
        return networkPosition
    end
    return original(s,id,k)
end
G.game_object_type=function(_,id)if id==600 then return enemy end end
local isType=G.game_object_is_type
G.game_object_is_type=function(s,id,key)
    return isType(s,id,key) or (id==600 and enemy=='fa6ddf17' and key=='ngjbpfg')
end
local function forbidden()bad=bad+1 end
E.Unit.box=forbidden;E.Unit.world_position=forbidden;E.Unit.num_scene_graph_items=forbidden
E.Unit.debug_name=forbidden
E.Network.peer_id=function()return 'me'end
G.objects_owned_by=function()return {555}end
fields.throwable_position={2,10,1}
addon.on_enable(ctx);step(15);assert(#drawn==0)
fields.has_been_thrown=true;step();line(980,530,930,508.49)
fields.target_position={0,0,0};step();line(980,530,930,508.49)
fields.target_position={100,100,100};step();line(980,530,930,508.49)
fields.throwable_position=nil;step();line(970,530,930,508.49)
fields.target_goid=32767;step();assert(#drawn==1)
local before=readsTarget
fields.target_position={0,0,0};fields.target_goid=600;enemy='fa6ddf17'
local S=E.UnitSynchronizer
local get=S.game_object_id_to_unit
S.game_object_id_to_unit=function(s,id)if id~=600 then return get(s,id) end end
step(30);assert(#drawn==1 and readsTarget==before and aux>0)
local getPos=E.Unit.world_position
E.Unit.num_scene_graph_items=function(u)return 2 end
E.Unit.world_position=function(u,node)assert(node==1);return positions[u]end
S.game_object_id_to_unit=get
step();line(970,530,1010,515.32)
reverse[12]=601;step();assert(#drawn==1)
reverse[12]=600
G.unit_synchronizer=nil
local oldResource=E.World.units_by_resource
E.IdString64.from_hex=function(h)return h=='cecd6979cf7bb0f2' and 'turret' or 'resource' end
local turrets={12}
E.World.units_by_resource=function(w,r)if r=='turret' then return turrets end;return oldResource(w,r)end
positions[12]={2,30,2}
for j=1,30 do fields.throwable_position={1,10+j*.1,1};step()end
line(970,530,980,515.32)
positions[13]={1,35,1};turrets={12,13}
for j=1,10 do fields.throwable_position={1,13+j*.1,1};step()end
assert(#drawn==1 and readsTarget==before)
assert(table.concat(logs,' '):find('CANNON_ESTIMATE',1,true))
assert(table.concat(logs,' '):find('CANNON_AMBIGUOUS',1,true))
-- All guard entries, including shared resources and missing resources.
local guarded,resources,isolated=0,0,0
local specs=env.require(BASE..'missing_position')
local anchor=env.require(BASE..'model_anchor')
local resolver=env.require(BASE..'heavy_cannon').new(E,function(p)return p end,
    function(a,b)return (a[1]-b[1])^2+(a[2]-b[2])^2+(a[3]-b[3])^2 end)
local oldHash=E.IdString64.from_hex
for hash,spec in pairs(specs) do
    guarded=guarded+1
    G.game_object_is_type=function(s,id,key)return id==600 and key==spec.alias end
    local lock={id=600,hash=hash}
    assert(anchor.no_root(lock) and not anchor.can_read(E,lock))
    local requests=0
    E.IdString64.from_hex=function(h)
        if h==spec.resource then requests=requests+1;return 'turret' end
    end
    turrets={12}
    local point,why
    for j=1,5 do point,why=resolver(session,scene,lock,{1,10+j,1},j*.1) end
    if spec.syncOnly then
        isolated=isolated+1
        assert(not point and why=='STATIC_GUARD' and requests==0,hash)
    elseif spec.resource then
        resources=resources+1
        assert(why=='CANNON_ESTIMATE' and point==positions[12] and requests==5,hash)
    else
        assert(not point and why=='NO_VERIFIED_RESOURCE' and requests==0,hash)
    end
end
assert(guarded==46 and resources==33 and isolated==6)
-- Exercise the packaged tracker, with both alias-only and direct type hosts.
local originalType=G.game_object_type
local map=S.game_object_id_to_unit
local oldList=E.World.units_by_resource
local forbiddenCalls=0
S.game_object_id_to_unit=function(...)forbiddenCalls=forbiddenCalls+1;return map(...)end
G.unit_synchronizer=function()forbiddenCalls=forbiddenCalls+1;return 'sync' end
E.World.units_by_resource=function(w,r)
    if r~='resource' then forbiddenCalls=forbiddenCalls+1 end
    return oldList(w,r)
end
E.IdString64.from_hex=function(h)
    if h~='8e325c933e55bf62' then forbiddenCalls=forbiddenCalls+1 end
    return 'resource'
end
local startReads=readsTarget
for hash in ('398e6cd8 87136194 9b09c354 f7335279 43f3fd0a 4bef0443'):gmatch('%x+') do
    for _,aliasOnly in ipairs({true,false}) do
        fields.target_goid=32767;step()
        G.game_object_type=function()if not aliasOnly then return hash end end
        G.game_object_is_type=function(s,id,k)
            return isType(s,id,k) or (aliasOnly and id==600 and k==specs[hash].alias)
        end
        fields.throwable_position=nil
        fields.target_goid=600;fields.target_position={0,0,0};step(10)
        assert(#drawn==1 and readsTarget==startReads and forbiddenCalls==0,hash)
        fields.target_position={-2,17,3};step();line(970,530,940,510)
        fields.target_position={0,0,0};step();assert(#drawn==1)
    end
end
assert(forbiddenCalls==0 and readsTarget==startReads)
assert(table.concat(logs,' '):find('STATIC_GUARD g60=',1,true))
do
    local translation=E.Matrix4x4.translation
    local poses,list,points=0,{12},{}
    E.Unit.world_position=forbidden;E.Unit.num_scene_graph_items=function()return 1 end
    E.Unit.world_pose=function(u,node)
        poses=poses+1
        if node~=0 then forbiddenCalls=forbiddenCalls+1 end
        return points[u]
    end
    E.Matrix4x4.translation=function(p)
        if type(p)=='table' then return p end
        return translation(p)
    end
    E.IdString64.from_hex=function(h)
        if h=='8e325c933e55bf62' then return 'resource' end
        if h~=specs[enemy].resource then forbiddenCalls=forbiddenCalls+1 end
        return 'fixed'
    end
    E.World.units_by_resource=function(w,r)
        if r=='fixed' then return list end
        return oldList(w,r)
    end
    G.game_object_type=originalType
    G.game_object_is_type=isType
    local function fly()
        fields.target_goid=32767;step();assert(#drawn==1)
        fields.target_goid=600
        for j=0,2 do
            fields.throwable_position={1,10+j,1};step()
            if j<2 then assert(#drawn==1) end
        end
    end
    for h,dz in pairs({['398e6cd8']=12,['f7335279']=2.772}) do
        enemy=h
        list={12};points[12]={1,60,1}
        local beforePose=poses
        fly();line(970,530,970,530-10*dz)
        fields.throwable_position={4,14,2};step(5);line(1000,520,970,530-10*dz)
        assert(poses==beforePose+1)
        fields.target_position={-2,17,3};step();line(1000,520,940,510)
        fields.target_position={0,0,0};step();assert(#drawn==1)
        list={12,13};points[13]={2,65,1};fly();assert(#drawn==1)
        points[12]={0,0,0};points[13]={1,0/0,0};fly();assert(#drawn==1)
    end
    assert(forbiddenCalls==0 and readsTarget==startReads and bad==0)
    assert(table.concat(logs,' '):find('STATIC_AMBIGUOUS',1,true))
    assert(table.concat(logs,' '):find('STATIC_NO_ROOT',1,true))
    local nodeCount,readsOne=2,0
    E.Unit.num_scene_graph_items=function()return nodeCount end
    list={12}
    local zeroMode='zero'
    E.Unit.world_pose=function(u,node)
        if node==0 then
            if zeroMode=='error' then error('root unavailable') end
            if zeroMode=='far' then return {1,400,1} end
            return {0,0,0}
        end
        readsOne=readsOne+1
        return {1,60,1}
    end
    for h,dz in pairs({['398e6cd8']=12,['f7335279']=2.772}) do
        enemy=h
        for _,mode in ipairs({'zero','error','far'}) do
            zeroMode=mode
            fly();line(970,530,970,530-10*dz)
        end
    end
    for _,count in ipairs({0,1,1.5,65537,false}) do
        nodeCount=count;fly();assert(#drawn==1)
    end
    assert(readsOne==6 and forbiddenCalls==0 and readsTarget==startReads and bad==0)
    assert(table.concat(logs,' '):find('pose0=far=',1,true))
    assert(table.concat(logs,' '):find('pose0=error=',1,true))
    E.Matrix4x4.translation=translation;E.Unit.world_pose=nil
end
G.game_object_type=originalType
G.unit_synchronizer=nil
S.game_object_id_to_unit=map
E.World.units_by_resource=oldList
G.game_object_is_type=isType
E.IdString64.from_hex=oldHash
E.Unit.world_position=getPos;E.Unit.num_scene_graph_items=forbidden
fields.throwable_position=nil
fields.target_position={-2,17,3};step();line(970,530,940,510)
fields.target_goid=32767;step();assert(#drawn==1)
fields.target_goid=600;enemy='7335af3b';fields.target_position=nil
step();line(970,530,930,509.68)
local expected={PRESET=0,VANILLA_BOX=0,SYNC=0}
local locate=env.require(BASE..'target_center').new(function(a,b)
    return (a[1]-b[1])^2+(a[2]-b[2])^2+(a[3]-b[3])^2
end)
for _,profile in ipairs(env.require(BASE..'enemy_presets')) do
    local pt,via=locate({profile=profile},{1,10,2},{3,10,4},false)
    expected[via]=expected[via]+1
    local dz=profile[2] or profile[5]
    if dz then assert(pt[1]==1 and pt[2]==10 and pt[3]==2+dz)
    else assert(pt[1]==3) end
    local fallback=locate({profile=profile},nil,{0,0,0},true)
    assert(not fallback)
end
assert(expected.PRESET==185 and expected.VANILLA_BOX==19 and expected.SYNC==29)
local function switch(h)
    fields.target_goid=32767;step();fields.target_goid=600;enemy=h;step()
end
switch('3f69ce80');line(970,530,930,336.89)
switch('02097e77');line(970,530,930,365.66)
switch('2e36cdae');line(970,530,930,530)
switch('8c299f75');line(970,530,930,530)
fields.target_position={-2,17,3}
switch('313fe11c');line(970,530,940,510)
live[600]=false;step();assert(#drawn==1)
fields.has_exploded=true;step();assert(#drawn==0 and bad==0)
assert(table.concat(logs,' '):find('aux_a4c332a8=10.00,20.00,30.00',1,true))
addon.on_disable()
return {node1_recovery=true,node_limit=true,node_diagnostics=true,static_pose_both=true,static_ambiguity=true,static_invalid=true,static_cache=true,static_guard=true,guard_sync_only=true,guard_alias=true,all_resource_routes=true,missing_resource_guard=true,cannon_id=true,ambiguous_guard=true,trajectory=true,per_type_233=true,vanilla_box=true,preset_priority=true,fabricator_guard=true,invalid_sync=true,
    turret_guard=true,aux_log_only=true,loss=true,exploded=true,held=true,source_fallback=true}
