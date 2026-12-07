local Schema=testRequire('Schema'); local Presets=testRequire('Presets'); local State=testRequire('State'); local Config=testRequire('Config')
local checks=0
local function check(v,message) checks=checks+1; assert(v,message or ('check '..checks)) end
check(Schema.validate(Schema.defaults()),'default schema')
for _,p in ipairs(Presets.art) do check(Schema.validate(p.config),p.name) end
for _,p in ipairs(Presets.skies) do check(Schema.validate({sky=p.sky}),p.name) end
check(#Presets.art==9 and #Presets.skies==9)
check(not Schema.validate({unknown={}})); check(not Schema.validate({lighting={Brightness=0/0}}))
check(not Schema.validate({fog={Cells=4.5}})); check(not Schema.validate({sky={SkyboxFt='https://example.com/code'}}))
check(not Schema.validate({fog={FogStart=500,FogEnd=100}})); check(not Schema.validate({post={Bloom='yes'}}))
check(not Schema.validate({grading={TintColor={1,2,300}}})); check(Schema.asset('123')=='rbxassetid://123')
local s=State.new(); local o=Instance.new('Part'); o.Reflectance=0.1
s:write(o,'Reflectance',0.4); s:write(o,'Reflectance',0.6); s:restore(); check(o.Reflectance==0.1,'restore initial baseline')
s:write(o,'Reflectance',0.4); o.Reflectance=0.7; s:restore(); check(o.Reflectance==0.7,'preserve newer game state')
s:write(o,'Reflectance',0.8,1); s:step(0.5); check(o.Reflectance>0.7 and o.Reflectance<0.8,'interpolation'); o.Reflectance=0.2; s:step(0.5); s:restore(); check(o.Reflectance==0.2,'cancel tween on external write')
s:write(o,'Reflectance',0.5,1); s:step(1); s:restore(); check(o.Reflectance==0.2,'restore after tween')
local cfg=Config.new(MOCK.services.HttpService)
local doc=cfg:decode(cfg:encode(Schema.defaults(),'test','desc')); check(doc and doc.name=='test')
check(not cfg:decode('not json')); check(not cfg:decode(string.rep('x',524289)))
check(not cfg:decode(MOCK.services.HttpService:JSONEncode({version=99,config={}})))
check(cfg:decode(MOCK.services.HttpService:JSONEncode(Schema.defaults())),'legacy migration')
check(not cfg:savePreset('',nil,{})); check(cfg:savePreset('one','desc',Schema.defaults()))
local stored
check(cfg:save(function(_,s) stored=s end,Schema.defaults(),{x=80,y=40,w=900,h=600}))
local loaded=Config.new(MOCK.services.HttpService); check(loaded:load(function() return stored end)); check(loaded.presets.one and loaded.last and loaded.ui.w==900)
check(not loaded:load(function() return 'corrupt' end))
local emptySky={version=1,skies={{name='Generated',assetIds={}}}}
check(not cfg:importSkies(MOCK.services.HttpService:JSONEncode(emptySky)),'incomplete sky library rejected')
local complete={version=1,skies={{name='Generated',assetIds={}}}}
for _,f in ipairs({'Bk','Dn','Ft','Lf','Rt','Up'}) do complete.skies[1].assetIds['Skybox'..f]='12345' end
check(cfg:importSkies(MOCK.services.HttpService:JSONEncode(complete)),'complete library imported')
check(cfg.skies.Generated.SkyboxUp=='12345')
check(not Schema.validate({grading={TintColor={0.1,10,20}}}),'fractional RGB rejected')
print('PASS schema, nine art + nine sky recipes, ownership, interpolation, import validation, persistence ('..checks..' checks)')
-- Execute the actual bundled entry point with deterministic engine doubles.
local originalClock=MOCK.lighting.ClockTime
local lamp=Instance.new('PointLight'); lamp.Brightness=2; lamp.Parent=MOCK.body
local existing=Instance.new('BloomEffect'); existing.Parent=MOCK.lighting
local app=assert(loadfile(ROOT..'/dist/VisualEnhancementStudio.luau'))()
check(app.ui.gui.Parent==MOCK.pg and app.enabled,'startup')
for _,tab in ipairs({'home','presets','lights','custom','sky','settings','performance','lighting','shadows','atmosphere','fog','clouds','grading','post','reflection','water','weather','environment'}) do app.ui:show(tab) end
local picked; app.ui:dropdown(app.ui.compare,{'One','Two'},'One',function(x) picked=x end); check(app.ui.popup~=nil,'dropdown created')
for _,child in ipairs(app.ui.popup:GetChildren()) do if child:IsA('TextButton') and child.Text=='Two' then child.Activated:Fire(); break end end
check(picked=='Two' and app.ui.popup==nil,'dropdown choice and cleanup')
app.ui:toggleMinimize(); check(app.ui.minimized); app.ui:toggleMinimize(); app.ui:toggleMaximize(); app.ui:toggleMaximize()
app.ui.search='Bloom'; app.ui:show('search')
check(app:edit('PointLight','Enabled',true)); check(app:edit('PointLight','Brightness',1.5))
for _=1,20 do MOCK.services.RunService.Heartbeat:Fire(0.1) end
check(lamp.Brightness==3,'base light multiplier'); check(lamp.Shadows==true)
app:edit('PointLight','Brightness',2)
for _=1,20 do MOCK.services.RunService.Heartbeat:Fire(0.1) end
check(lamp.Brightness==4,'no compounding')
app:edit('PointLight','Enabled',false); check(lamp.Brightness==2,'light restore')
app:edit('shadows','Artificial',true); MOCK.services.RunService.Heartbeat:Fire(0.1); check(lamp.Shadows,'global artificial shadows')
app:edit('shadows','Artificial',false); MOCK.services.RunService.Heartbeat:Fire(0.1); check(not lamp.Shadows,'global artificial restore')
app:edit('shadows','Characters',true); MOCK.services.RunService.Heartbeat:Fire(0.1); check(MOCK.body.CastShadow)
local newPart=Instance.new('Part'); newPart.Parent=MOCK.body.Parent; MOCK.services.RunService.Heartbeat:Fire(0.1); check(newPart.CastShadow,'new streamed character part')
app:edit('shadows','Characters',false); MOCK.services.RunService.Heartbeat:Fire(0.1); check(not MOCK.body.CastShadow,'category restore')
for _,p in ipairs(Presets.art) do app:art(p.name); for _=1,10 do MOCK.services.RunService.Heartbeat:Fire(0.1) end; check(app.enabled,p.name) end
for _,p in ipairs(Presets.skies) do app:merge('sky',p.sky); check(app.current.sky.Enabled) end
local sky=Schema.clone(app.current.sky); app:art('Morning Serenity'); check(app.current.sky.Yaw==sky.Yaw,'independent sky')
app:edit('fog','DistanceEnabled',true); for _=1,10 do MOCK.services.RunService.Heartbeat:Fire(0.1) end
check(MOCK.lighting:FindFirstChildOfClass('Atmosphere')==nil,'distance fog suspends atmosphere')
app:edit('fog','DistanceEnabled',false); check(MOCK.lighting:FindFirstChildOfClass('Atmosphere')~=nil,'atmosphere restored')
app:edit('fog','Enabled',true)
for _,mode in ipairs({'Rain','Snow','LightSnow','Dust','Leaves','Fireflies','Mist'}) do
 app:edit('weather','Enabled',true); app:edit('weather','Mode',mode)
 for _=1,20 do MOCK.services.RunService.Heartbeat:Fire(0.1) end
 check(app.spatial.estimated<=app.current.performance.ParticleBudget,'particle budget '..mode)
end
for _,f in ipairs(Schema.groups.post.fields) do if f.kind=='boolean' then app:edit('post',f.key,true) end end
app:edit('weather','Lightning',true); app:edit('weather','ScreenDrops',true)
for _=1,20 do MOCK.services.RunService.Heartbeat:Fire(0.1) end
check(app.enabled,'effect update remains active')
local newCamera=Instance.new('Camera'); newCamera.CFrame={Position=Vector3.new(0,10,0)}; newCamera.Parent=MOCK.services.Workspace
local camBloom=Instance.new('BloomEffect'); camBloom.Parent=newCamera
MOCK.services.Workspace.CurrentCamera=newCamera; check(camBloom.Enabled==false,'new camera post suppression')
app:edit('settings','ReplacePost',false); check(existing.Enabled and camBloom.Enabled,'suppression restore')
app:beginGesture(); for i=1,5 do app:edit('lighting','Brightness',i) end; app:endGesture(); app:undo(); check(app.current.lighting.Brightness~=5,'gesture undo')
MOCK.lighting.Brightness=7
app:disable(); check(MOCK.lighting.Brightness==7,'newer game brightness preserved'); check(lamp.Brightness==2,'original lamps'); check(MOCK.lighting.ClockTime==originalClock,'original clock')
check(next(app.scene.created)==nil and #app.spatial.fog==0,'owned effects removed')
local originalState=app.enabled; app:edit('settings','Smooth',false); check(app.enabled==originalState,'settings do not enable effects')
app:toggle(); for _=1,10 do MOCK.services.RunService.Heartbeat:Fire(0.1) end
local app2=assert(loadfile(ROOT..'/dist/VisualEnhancementStudio.luau'))(); check(app.dead,'rerun shuts down previous'); check(not app2.dead)
app2:quit(); check(MOCK.pg:FindFirstChild('VXNQR_VisualStudio')==nil,'shutdown GUI removed')
check(next(app2.scene.state.records)==nil and next(app2.scene.index)==nil,'shutdown references cleared')
local children=MOCK.services.Workspace:GetChildren(); for _,x in ipairs(children) do check(x.Name~='VXNQR_VisualStudio_Decor','decor folder removed') end
print('PASS bundled lifecycle and UI construction across 18 sections; '..checks..' total assertions')
