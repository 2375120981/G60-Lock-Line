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
            for i=1,5 do anchor.identify(host,session,state) end
            assert(state.profile==p,token)
        end
        for h in p[4]:gmatch('%S+') do
            assert(anchor.model({Unit={debug_name=function()return '#ID['..h..']'end}}, {},1)==p,h)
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
addon.on_enable(ctx);step(100)
assert(scans>=9 and scans<=11 and allUnits==0 and reads==0 and created==0)
local idleScans=scans
units={11};step(15);assert(#drawn==0 and reads>0 and allUnits==0,'held')
fields.has_been_thrown=true;step()
line(960,530,1020,510)
assert(#drawn==10 and drawn[1][6][2]==255 and created==1,'white frame')
fields.target_goid=32767;step();assert(#drawn==1 and drawn[1][3]=='ring' and drawn[1][2]==530,'stale point retained')
positions[11]={0,-10,0};step();assert(#drawn==0,'behind camera')
positions[11]={0,10,1}
fields.target_goid=601;fields.target_position=nil;step();line(960,530,930,530)
fields.target_position={0,0,0};step();line(960,530,930,530)
fields.target_position={100,100,100};step();line(960,530,930,530)
fields.target_position={0/0,1,2};step();line(960,530,930,530)
fields.target_position={-4,17,2};step();line(960,530,920,520)
positions[13]=nil;step();assert(#drawn==1,'dead unit')
positions[13]={-3,17,1}
reverse[13]=602;step();assert(#drawn==1,'reused target id')
reverse[13]=601;mapping[601]=nil;step();line(960,530,920,520)
mapping[601]=13;live[601]=false;step();assert(#drawn==1,'dead target')
live[601]=true;positions[11]={2,10,2};step();line(980,520,920,520)
positions[11]={0/0,1,1};step();line(970,530,920,520)
positions[11]={0,82,1};step();assert(#drawn==0,'scope')
positions[11]={0,10,1};step();assert(#drawn==10)
menu=true;step();assert(#drawn==0);menu=false
assert(registered['g60_read_probe.target_shape'].choices[3]=='飞矛准星')
values['g60_read_probe.line_color']=2;values['g60_read_probe.target_shape']=3
width,height=2560,1440;step();line(1280,710,1240,700)
assert(drawn[1][6][2]==0 and #drawn==17 and created==1)
units={11,14};step(15);assert(#drawn==34,'two grenades')
reverse[14]=600;step();assert(#drawn==17,'non G60')
mapping[555]=14;step();assert(#drawn==0,'source mapping mismatch')
mapping[555]=11;step();assert(#drawn==17)
fields.has_exploded=true;step();assert(#drawn==0,'explosion')
fields.has_exploded=false;step();assert(#drawn==17)
session=nil;step();assert(#drawn==0 and destroyed==1)
session='new';schema.fields[3].id='wrong';local before=reads
step(60);assert(#drawn==0 and reads==before,'unverified schema')
schema.fields[3].id='ac08fe53';step(100);assert(#drawn==17,'schema recovery')
units={};step(15);assert(#drawn==0)
-- Reproduce the 1.1.0 WAIT_G60 case: empty resource results throughout
-- the whole throw. The synchronizer and target Unit are unavailable too.
local local_ids,remote_ids={600},{601}
E.Network.peer_id=function()return 'me'end
E.GameSession.peers=function()return {'me','remote'}end
E.GameSession.objects_owned_by=function(_,peer)
    return peer=='me' and local_ids or remote_ids
end
E.GameSession.unit_synchronizer=nil
local originalField=E.GameSession.game_object_field
E.GameSession.game_object_field=function(s,id,key)
    if id==601 and key=='position' then return {-2,18,3} end
    return originalField(s,id,key)
end
local_ids={600,555};fields.has_been_thrown=0;fields.has_exploded=0
fields.throwable_position={2,10,1}
step(15);assert(#drawn==0,'held with no mapped Unit')
fields.has_been_thrown=1;step();line(1300,710,1240,700)
fields.target_position=nil;step();line(1300,710,1260,690)
-- Real 1.1.1 lock signature: valid target ID, zero sync point, no mapped unit.
fields.target_position={0,0,0}
local oldWorldUnits=E.World.units
local oldPosition=E.Unit.world_position
local oldAlive=E.Unit.alive
local oldField=E.GameSession.game_object_field
local targetRoot={-2,18,3}
local height=4
local model,prop=88,89
local entities={1}
for i=2,7800 do entities[i]=20000+i end
entities[7780]=model;entities[7799]=prop
E.World.units=function()return entities end
E.Unit.alive=function(u)return u==model or u==prop or oldAlive(u)end
E.Unit.num_meshes=function(u)return (u==model or u==prop) and 1 or 0 end
E.Unit.world_position=function(u,node)
    if u==model then return targetRoot end
    if u==prop then return {-1,18,3} end
    return oldPosition(u,node)
end
E.Matrix4x4.translation=function(p)return type(p)=='table' and p.center or {0,0,0}end
E.GameSession.game_object_field=function(s,id,key)
    if id==601 and key=='position' then return targetRoot end
    return oldField(s,id,key)
end
E.Unit.box=function(u,ignore)
    assert(ignore)
    if u==13 or u==model then
        local p=u==13 and positions[u] or targetRoot
        return {center={p[1],p[2],p[3]+height}},{1,1,height}
    end
end
fields.target_goid=32767;step()
fields.target_goid=601
step(2);assert(#drawn==1,'unconfirmed model flashed feet')
step();line(1300,710,1260,650)
-- Triangle is drawn around the same projected center as the line end.
local mx,my=0,0
for i=3,#drawn do mx=mx+drawn[i][1];my=my+drawn[i][2] end
assert(math.abs(mx/15-1260)<.01 and math.abs(my/15-650)<.01,'marker disconnected')
height=1;targetRoot={-4,18,3};step();line(1300,710,1240,680)
height=0/0;targetRoot={-3,18,3};step();line(1300,710,1250,690)
fields.target_position={-4,17,2};step();line(1300,710,1240,700)
height=2;step();line(1300,710,1250,670)
local G=E.GameSession
local function relock()
    fields.target_goid=32767;step();fields.target_goid=601
end
local enemy='0x3D191F7A'
G.game_object_type=function(_,id)if id==601 then return enemy end end
relock()
local boxes=0
local oldBox=E.Unit.box
E.Unit.box=function(...)boxes=boxes+1;return oldBox(...)end
step();line(1300,710,1250,668.49)
targetRoot={-2,18,4};step();line(1300,710,1260,658.49)
fields.target_goid=600;step();line(1300,710,1240,700)
fields.target_goid=601;enemy=0x8c299f75
step();line(1300,710,1260,680)
G.unit_synchronizer=function()return 'sync'end
enemy='#ID[3c3cec57]';relock();step();line(1280,710,1250,621.53)
assert(boxes==0,'preset should skip box')
enemy='unknown';relock();step();line(1280,710,1250,690)
E.Unit.debug_name=function()return 'unit #ID[0AB7B92B131C228C]' end
enemy='0xdeadbeef';relock();step();line(1280,710,1250,690)
enemy=nil;relock();step();line(1280,710,1250,688.49)
E.Unit.debug_name=nil;G.unit_synchronizer=nil;G.game_object_type=nil
local isType=G.game_object_is_type
local probes=0
G.game_object_is_type=function(s,id,name)
    if id==601 and name~='bn10fvo' then probes=probes+1;return name=='o8n_doa' end
    return isType(s,id,name)
end
relock();step();assert(probes<=37)
step(5);line(1300,710,1260,591.53)
local total=probes;step(5);assert(total==probes and total>32,'cache')
-- Even a valid direct mapping must not touch a modded Fabricator.
local getUnit=E.UnitSynchronizer.game_object_id_to_unit
local targetReads=0
E.UnitSynchronizer.game_object_id_to_unit=function(sync,id)
    if id==601 then targetReads=targetReads+1 end
    return getUnit(sync,id)
end
G.unit_synchronizer=function()return 'sync'end
local beforeBoxes=boxes
for _,name in ipairs({'dxtlrhd','afg7fkp','afi61s_','3xhihfu','dsjrbb0'}) do
    G.game_object_is_type=function(s,id,k)
        return (id==601 and k==name) or isType(s,id,k)
    end
    relock();step();line(1280,710,1260,659.68)
end
targetRoot=nil;step();line(1280,710,1240,700)
fields.target_position={0,0,0};step();assert(#drawn==1)
assert(targetReads==0 and boxes==beforeBoxes,'Fabricator touched model')
E.UnitSynchronizer.game_object_id_to_unit=getUnit
targetRoot={-2,18,4}
G.game_object_is_type=isType;E.Unit.box=oldBox
fields.target_position={0,0,0}
height=2;E.GameSession.unit_synchronizer=function()return 'sync'end
relock();step();line(1280,710,1250,690)
E.GameSession.unit_synchronizer=nil
E.World.units=oldWorldUnits;E.Unit.box=nil;E.Unit.num_meshes=nil
E.Unit.world_position=oldPosition;E.Unit.alive=oldAlive;E.GameSession.game_object_field=oldField
fields.target_goid=32767;step();assert(#drawn==1 and drawn[1][1]==1300)
fields.throwable_position=nil;step();assert(drawn[1][1]==1290)
fields.target_goid=601;fields.target_position={-4,17,2}
fields.has_exploded=1;step();assert(#drawn==0)
fields.has_exploded=0;local_ids={};remote_ids={700}
E.World.units_by_resource=nil;step(15);line(1290,710,1240,700)
assert(#drawn==17,'remote-only lookup')
E.GameSession.unit_synchronizer=function()return 'sync'end
E.World.units_by_resource=function()return {14}end
reverse[14]=700;step(15);assert(#drawn==17,'duplicate network/resource draw')
live[700]=false;step();assert(#drawn==0,'object gone')
E.World.units_by_resource=function()return {}end
remote_ids={}
for i=1000,2500 do live[i]=true;local_ids[#local_ids+1]=i end
local typeCalls=0
local oldType=E.GameSession.game_object_is_type
E.GameSession.game_object_is_type=function(...)
    typeCalls=typeCalls+1;return oldType(...)
end
step(12);assert(typeCalls>0 and typeCalls<=12*32)
local_ids[#local_ids+1]=555
step(12);assert(#drawn==17,'new object stuck behind host inventory')
assert(table.concat(logs,' '):find('SCAN resource=',1,true))
addon.on_disable();for _,f in ipairs(cleanups)do f()end
assert(created==destroyed and #drawn==0 and #errors==0)
return {fabricator_network_only=true,preset_priority=true,alias_cache=true,zero_height=true,model_id=true,
 switch_clears_profile=true,confirmation_no_root_flash=true,direct_model_center=true,spatial_model_center=true,zero_sync_point=true,
 moving_center=true,marker_center_matches=true,invalid_box_fallback=true,network_without_units=true,remote_without_resource=true,dual_path_dedup=true,
 large_inventory_priority=true,network_target_position=true,numeric_flags=true, mock_idle_scans_per_second=idleScans,resource_lookup=true,source_type_check=true,
 target_switch=true,synced_point=true,unit_fallback=true,stale_point_rejected=true,
 frame_and_spear=true,menu_cleanup=true,explosion_cleanup=true,multiple_sources=true,
 schema_recovery=true,session_cleanup=true,mdl_canvas=true,settings=true}
