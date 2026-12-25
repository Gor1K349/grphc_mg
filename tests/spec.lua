local Schema=testRequire('Schema'); local Presets=testRequire('Presets'); local State=testRequire('State'); local Config=testRequire('Config')
local checks=0
local function check(v,message) checks=checks+1; assert(v,message or ('check '..checks)) end
check(Schema.validate(Schema.defaults()),'default schema')
for _,p in ipairs(Presets.art) do check(Schema.validate(p.config),p.name) end
for _,p in ipairs(Presets.skies) do check(Schema.validate({sky=p.sky}),p.name) end
check(#Presets.art==35 and #Presets.skies==15)
check(not Schema.validate({unknown={}})); check(not Schema.validate({lighting={Brightness=0/0}}))
check(not Schema.validate({fog={Cells=4.5}})); check(not Schema.validate({sky={SkyboxFt='https://example.com/code'}}))
check(not Schema.validate({fog={FogStart=500,FogEnd=100}})); check(not Schema.validate({post={Bloom='yes'}}))
check(not Schema.validate({grading={TintColor={1,2,300}}})); check(Schema.asset('123')=='rbxassetid://123')
local s=State.new(); local o=Instance.new('Part'); o.Reflectance=0.1
s:write(o,'Reflectance',0.1); check(next(s.records)==nil,'no ownership record for an already matching property')
local writes=0; local signal=o:GetPropertyChangedSignal('Reflectance'):Connect(function() writes=writes+1 end)
s:write(o,'Reflectance',0.2); s:write(o,'Reflectance',0.2); s:step(0.1)
check(writes==1 and next(s.tweens)==nil,'unchanged properties are not written and idle properties are not stepped')
signal:Disconnect(); s:restore()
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
print('PASS schema, 35 art + 15 sky recipes, ownership, interpolation, import validation, persistence ('..checks..' checks)')
-- Execute the actual bundled entry point with deterministic engine doubles.
local originalClock=MOCK.lighting.ClockTime
local lamp=Instance.new('PointLight'); lamp.Brightness=2; lamp.Parent=MOCK.body
local existing=Instance.new('BloomEffect'); existing.Parent=MOCK.lighting
local app=assert(loadfile(ROOT..'/experiments/jjs-cinematic/Classic.luau'))()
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
app:edit('PointLight','Enabled',false); check(lamp.Brightness==2,'light restore'); app:edit('lightGlobal','Enabled',false)
app:edit('shadows','Artificial',true); MOCK.services.RunService.Heartbeat:Fire(0.1); check(lamp.Shadows,'global artificial shadows')
app:edit('shadows','Artificial',false); MOCK.services.RunService.Heartbeat:Fire(0.1); check(not lamp.Shadows,'global artificial restore')
app:edit('shadows','Characters',true); MOCK.services.RunService.Heartbeat:Fire(0.1); check(MOCK.body.CastShadow)
local newPart=Instance.new('Part'); newPart.Parent=MOCK.body.Parent; MOCK.services.RunService.Heartbeat:Fire(0.1); check(newPart.CastShadow,'new streamed character part')
app:edit('shadows','Characters',false); MOCK.services.RunService.Heartbeat:Fire(0.1); check(not MOCK.body.CastShadow,'category restore')
for _,p in ipairs(Presets.art) do app:art(p.name); for _=1,10 do MOCK.services.RunService.Heartbeat:Fire(0.1) end; check(app.enabled,p.name) end
for _,p in ipairs(Presets.skies) do app:merge('sky',p.sky); check(app.current.sky.Enabled) end
app:edit('sky','KeepOnPreset',true); local sky=Schema.clone(app.current.sky); app:art('Morning Serenity'); check(app.current.sky.Yaw==sky.Yaw,'independent sky')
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
check(app.enabled and next(app.faults)==nil,'effect update remains active')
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
local app2=assert(loadfile(ROOT..'/experiments/jjs-cinematic/Classic.luau'))(); check(app.dead,'rerun shuts down previous'); check(not app2.dead)
app2:quit(); check(MOCK.pg:FindFirstChild('VXNQR_VisualStudio')==nil,'shutdown GUI removed')
check(next(app2.scene.state.records)==nil and next(app2.scene.index)==nil,'shutdown references cleared')
local children=MOCK.services.Workspace:GetChildren(); for _,x in ipairs(children) do check(x.Name~='VXNQR_VisualStudio_Decor','decor folder removed') end
print('PASS bundled lifecycle and UI construction across 18 sections; '..checks..' total assertions')
-- v1.1 regression and new-module checks: actual bundled entry point, engine doubles.
local app3=assert(loadfile(ROOT..'/experiments/jjs-cinematic/Classic.luau'))()
app3:disable()
MOCK.lighting.ClockTime=13.75; MOCK.lighting.Brightness=3.3
local beforeAmbient=MOCK.lighting.Ambient
local clockWrites=0
local spy=MOCK.lighting:GetPropertyChangedSignal('ClockTime'):Connect(function() clockWrites=clockWrites+1 end)
app3:edit('lightGlobal','Brightness',1.7)
for _=1,10 do MOCK.services.RunService.Heartbeat:Fire(0.1) end
check(clockWrites==0 and MOCK.lighting.ClockTime==13.75,'local-light edit from Original must not write time')
check(MOCK.lighting.Brightness==3.3 and MOCK.lighting.Ambient==beforeAmbient,'local lights do not write global light intensity/fill')
app3:reset('PointLight'); check(clockWrites==0,'category reset does not apply a complete preset')
spy:Disconnect()
app3:edit('shadows','Enabled',false)
app3:edit('shadows','Darkness',0.7)
check(app3.current.shadows.GradeShadows and not app3.current.shadows.Enabled,'editing fill enables grading independently')
for _=1,10 do MOCK.services.RunService.Heartbeat:Fire(0.1) end
check(MOCK.lighting.ClockTime==13.75 and MOCK.lighting.Brightness==3.3,'shadow grading does not change sun or time')
check(MOCK.lighting.Ambient.R<beforeAmbient.R,'darkness changes native ambient fill')
app3:edit('shadows','GradeShadows',false)
check(MOCK.lighting.Ambient==beforeAmbient,'turning fill off restores ambient')
local originalSky=Instance.new('Sky'); originalSky.Name='GameSky'; originalSky.SkyboxFt='rbxassetid://123'; originalSky.Parent=MOCK.lighting
local empty=Schema.defaults().sky; empty.Enabled=true
app3:merge('sky',empty)
check(app3.scene.nodes.sky~=originalSky and originalSky.Parent~=MOCK.lighting,'owned sky takes precedence')
check(app3.scene.nodes.sky.SkyboxFt=='rbxasset://textures/sky/sky512_ft.tex','empty sky has real built-in fallback')
app3:edit('sky','UseOriginalTextures',true); check(app3.scene.nodes.sky.SkyboxFt=='rbxassetid://123','original texture option')
app3:edit('sky','UseOriginalTextures',false)
app3:edit('sky','KeepOnPreset',false); app3:art('Midnight Silver'); check(app3.current.sky.StarCount==4500,'art preset applies its sky')
local nightYaw=app3.scene.nodes.sky.SkyboxOrientation.Y
app3:art('Cinematic Realism')
check(app3.current.sky.StarCount==300 and app3.current.sky.Yaw~=nightYaw,'classic art applies its celestial settings and rotation')
for _,preset in ipairs(Presets.art) do
 for _,face in ipairs({'Bk','Dn','Ft','Lf','Rt','Up'}) do
  check(preset.config.sky['Skybox'..face]=='rbxasset://textures/sky/sky512_'..string.lower(face)..'.tex',preset.name..': classic sky face '..face)
 end
end
local blue=Presets.find('Melancholic Blue').config
check(blue.lighting.ClockTime==16.9 and blue.sky.CelestialBodiesShown and blue.sky.Sun,'classic Melancholic Blue uses its original light and sun')
check(blue.clouds.Cover==0.15 and blue.clouds.Density==0.40 and blue.clouds.Color[3]==245,'classic preset keeps its current clouds')
local customSky=Schema.clone(Presets.skies[4].sky)
customSky.SkyboxFt='rbxassetid://500'
app3:selectSky(customSky)
local pinned=app3.scene.nodes.sky.SkyboxFt
app3:art('Cinematic Realism')
check(app3.current.sky.KeepOnPreset and app3.scene.nodes.sky.SkyboxFt==pinned,'manual sky selection survives art presets')
local mistMap=Schema.clone(Presets.skies[3].sky)
mistMap.SkyboxFt='rbxassetid://501'
MOCK.fetch[mistMap.SkyboxFt]=Enum.AssetFetchStatus.Failure
app3:selectSky(mistMap)
check(app3.scene.skySelection.state=='fallback' and app3.scene.nodes.sky.SkyboxFt=='rbxasset://textures/sky/sky512_ft.tex'
 and app3.scene.nodes.sky.SkyboxUp=='rbxasset://textures/sky/sky512_up.tex','one failed cubemap face triggers an entire coherent fallback')
MOCK.fetch[mistMap.SkyboxFt]=nil
app3:selectSky(customSky)
check(app3.scene.skySelection.state=='ready' and app3.scene.nodes.sky.SkyboxFt==pinned,'another cubemap replaces the fallback')
local spawn=task.spawn
local jobs={}
task.spawn=function(fn) jobs[#jobs+1]=fn end
app3:selectSky(mistMap)
check(app3.scene.skySelection.state=='loading' and app3.scene.nodes.sky.SkyboxFt==pinned,'loading preserves the current complete sky')
app3:selectSky(Presets.skies[5].sky)
jobs[1]()
app3.scene:step(0.1)
check(app3.scene.nodes.sky.SkyboxFt=='rbxasset://textures/sky/sky512_ft.tex','an old load cannot overwrite a new sky choice')
task.spawn=spawn
app3:disable(); check(originalSky.Parent==MOCK.lighting,'original sky restored')
-- New source effects are prioritised, deduplicated, removed when inactive and capped.
app3:enableEmissiveShadows()
app3:edit('emissive','MaxLights',3); app3:edit('emissive','MaxShadowLights',2)
local neonParts={}
for i=1,9 do local p=Instance.new('Part'); p.Material=Enum.Material.Neon; p.Color=Color3.fromRGB(80,110,255); p.Position=Vector3.new(i*6,4,0); p.Parent=MOCK.services.Workspace; neonParts[i]=p end
for _=1,5 do MOCK.services.RunService.Heartbeat:Fire(0.2) end
check(#app3.emission.pool==3,'emission lamp budget')
check(app3.emission.pool[1].light.Shadows and app3.emission.pool[1].light.Brightness==app3.current.emissive.Brightness,'native decorative light settings')
check(not app3.emission.pool[3].light.Shadows,'extra emitters respect shadow budget')
local lampPos=app3.emission.pool[1].part.Position
local camera=MOCK.services.Workspace.CurrentCamera
local cameraPos=camera.Position
camera.Position=Vector3.new(13,10,0)
MOCK.services.RunService.Heartbeat:Fire(0.2)
local firstSource=neonParts[1].Position
local kept=false
for _,lamp in ipairs(app3.emission.pool) do if lamp.part.Position==lampPos then kept=true end end
check(kept and lampPos~=firstSource,'emissive lamp stays on its original outside face when the camera moves')
camera.Position=cameraPos
for _,p in ipairs(neonParts) do p:Destroy() end
for _=1,5 do MOCK.services.RunService.Heartbeat:Fire(0.2) end
check(#app3.emission.pool==0,'removed emissive sources leave no lamps')
local emitterHost=Instance.new('Part'); emitterHost.Position=Vector3.new(0,4,0); emitterHost.Parent=MOCK.services.Workspace
local ability=Instance.new('ParticleEmitter'); ability.Color=ColorSequence.new(Color3.fromRGB(100,150,255)); ability.Enabled=true; ability.Rate=20; ability.LightEmission=1; ability.Parent=emitterHost
MOCK.services.RunService.Heartbeat:Fire(0.2); check(#app3.emission.pool==1,'new active particle ability gets decorative light immediately')
ability.Enabled=false; MOCK.services.RunService.Heartbeat:Fire(0.2); check(#app3.emission.pool==0,'disabled emitter stops light')
local concrete=Instance.new('Part'); concrete.Material=Enum.Material.Concrete; concrete.Color=Color3.fromRGB(140,140,140); concrete.Position=Vector3.new(0,0,-10); concrete.Parent=MOCK.services.Workspace
local originalColor=concrete.Color; local originalReflect=concrete.Reflectance
app3:edit('reflection','Enabled',true); app3:edit('reflection','AutoWet',true); app3:edit('reflection','WetSeconds',1); app3:edit('reflection','DrySeconds',5)
app3:edit('weather','Mode','Downpour'); app3:edit('weather','Enabled',true)
for _=1,30 do MOCK.services.RunService.Heartbeat:Fire(0.1) end
check(app3.scene.wetLevel==1 and concrete.Reflectance>originalReflect,'rain creates wet reflectance')
check(concrete.Color.R<originalColor.R,'wet surfaces darken')
app3:edit('weather','Enabled',false)
for _=1,80 do MOCK.services.RunService.Heartbeat:Fire(0.1) end
check(app3.scene.wetLevel==0 and concrete.Color==originalColor and concrete.Reflectance==originalReflect,'drying restores original surface')
-- All 14 weather types, three simultaneous layers, and all fog distributions.
for mode in pairs(testRequire('Spatial').recipes) do
 app3:edit('weather','Mode',mode); app3:edit('weather','Enabled',true)
 for _=1,6 do MOCK.services.RunService.Heartbeat:Fire(0.2) end
 check(next(app3.faults)==nil,'weather runtime fault: '..mode)
end
app3:edit('weather','Mode','Rain')
local rainLayer=app3.spatial.weatherLayers.weather
for _=1,6 do MOCK.services.RunService.Heartbeat:Fire(0.08) end
local streak=rainLayer.rain.drops[1].part
check(rainLayer.rain.bulkAvailable and #rainLayer.rain.moveParts==rainLayer.rain.count,'visible drops share the batch movement path')
check(rainLayer.rain.count>0 and not rainLayer.e.Enabled and streak.Size.X<0.05 and streak.Size.Z>streak.Size.X*7,
 'rain uses thin geometry and disables the sprite emitter')
local previousRay=MOCK.services.Workspace.Raycast
MOCK.services.Workspace.Raycast=function(_,origin,dir,params)
 if dir.Y>0 then return {Position=origin+Vector3.new(0,5,0)} end
 return previousRay(nil,origin,dir,params)
end
MOCK.services.RunService.Heartbeat:Fire(0.25)
check(rainLayer.rain.count==0 and streak.Transparency==1,'roof hides existing streaks')
MOCK.services.Workspace.Raycast=previousRay
app3:edit('weather','Texture','456')
check(rainLayer.e.Texture=='rbxassetid://456' and not rainLayer.rain and streak.Destroyed,'custom texture replaces the geometry pool')
app3:edit('weather','Texture','')
app3:edit('weather2','Enabled',true); app3:edit('weather2','Mode','Pollen'); app3:edit('weather3','Enabled',true); app3:edit('weather3','Mode','Leaves'); app3:edit('fog','Enabled',true)
local mist=app3.spatial.fog[1].e
check(mist.Texture=='rbxassetid://528256032' and mist.Squash.data<0,'ground mist uses a horizontal fog texture')
app3:edit('fog','Texture','789')
check(mist.Texture=='rbxassetid://789','ground mist supports texture overrides')
app3:edit('fog','Texture','')
for _,mode in ipairs({'Ground','Elevated','Mixed'}) do
 app3:edit('fog','Distribution',mode)
 for _=1,12 do MOCK.services.RunService.Heartbeat:Fire(0.2) end
 check(app3.spatial.weatherLayers.weather and app3.spatial.weatherLayers.weather2 and app3.spatial.weatherLayers.weather3,'three independent weather layers')
 check(app3.spatial.estimated<=app3.current.performance.ParticleBudget,'shared steady-state particle budget')
end
app3:edit('rays','Sun',true); app3:edit('rays','Lights',true)
for _=1,12 do MOCK.services.RunService.Heartbeat:Fire(0.2) end
check(#app3.rays.pool==app3.current.rays.Count and next(app3.faults)==nil,'ray pool runs without module faults')
local Timeline=testRequire('Timeline'); local timeline=Timeline.new(); local timeConfig=Schema.defaults(); timeConfig.timeline.Enabled=true; timeConfig.timeline.CycleMinutes=1
check(Schema.validate(timeConfig),'new timeline schema')
timeline:configure(timeConfig)
for _=1,600 do timeline:step(0.1) end
check(math.min(math.abs(timeline.clock-6),24-math.abs(timeline.clock-6))<0.00001,'full time cycle completes')
timeConfig.timeline.Paused=true; timeline:configure(timeConfig,'timeline'); local paused=timeline.clock; timeline:step(20); check(timeline.clock==paused,'time pause')
timeConfig.timeline.Paused=false; timeConfig.timeline.RangeLoop=true; timeConfig.timeline.RangeStart=23; timeConfig.timeline.RangeEnd=1; timeConfig.timeline.StartTime=23; timeline:configure(timeConfig,'timeline')
for _=1,100 do timeline:step(1); check(timeline.clock>=23 or timeline.clock<=1,'wrapped time interval') end
timeConfig.dynamics.Enabled=true; timeConfig.dynamics.From='Morning Serenity'; timeConfig.dynamics.To='Thunderfront'; timeConfig.dynamics.Minutes=1; timeline:configure(timeConfig,'dynamics')
local frame=timeline:step(30); check(frame and frame.atmosphere.Density>0.25 and frame.atmosphere.Density<0.43,'interpolated atmosphere')
local intensity=0; for _,id in ipairs({'weather','weather2','weather3'}) do if frame[id].Enabled then intensity=intensity+frame[id].Intensity end end
check(intensity>0 and intensity<0.8,'weather fades instead of toggling at midpoint')
check(frame.sky.Yaw==Presets.find('Thunderfront').config.sky.Yaw,'dynamic preset applies the classic sky orientation at midpoint')
timeConfig.sky=Schema.clone(customSky); timeConfig.sky.KeepOnPreset=true
timeline:configure(timeConfig,'sky')
frame=timeline:step(0.5)
check(frame.sky.SkyboxFt==timeConfig.sky.SkyboxFt,'dynamic preset respects pinned cubemap')
app3:edit('timeline','Enabled',true); app3:edit('timeline','StartTime',7); MOCK.services.RunService.Heartbeat:Fire(1); check(MOCK.lighting.ClockTime>7,'cycle integrated with bundle')
app3:edit('dynamics','Enabled',true); local historySize=#app3.history
for _=1,30 do MOCK.services.RunService.Heartbeat:Fire(0.1) end
check(#app3.history==historySize,'animated frames do not pollute undo history')
check(next(app3.faults)==nil,'no faults in integrated new modules')
app3:edit('dynamics','Enabled',false)
for _=1,10 do MOCK.services.RunService.Heartbeat:Fire(0.1) end
check(app3.scene.config==app3.current and app3.spatial.config==app3.current,'disabling dynamic preset restores editable base')
local diagnostic=table.concat(app3:diagnostics(),'\n'); check(diagnostic:find('LightingStyle',1,true) and diagnostic:find('SSR',1,true),'diagnostics includes native renderer limitations')
app3:disable(); check(#app3.emission.pool==0 and #app3.rays.pool==0 and next(app3.spatial.weatherLayers)==nil,'Original clears all new effects')
app3:quit(); check(originalSky.Parent==MOCK.lighting and concrete.Color==originalColor,'full shutdown restores originals')
check(next(app3.emission.index)==nil and #app3.emission.connections==0,'emission index and handlers cleaned')
print('PASS v1.1 regression, emissions, wet/dry, rays, 14 weather types, 3 layers, timeline and dynamic presets; '..checks..' total assertions')

local app4=assert(loadfile(ROOT..'/experiments/jjs-cinematic/Classic.luau'))()
app4:edit('timeline','Enabled',true); app4:edit('dynamics','Enabled',true)
MOCK.services.RunService.Heartbeat:Fire(1); app4:disable()
app4.current.lighting.LockTime=true
MOCK.lighting.ClockTime=12.25
local countWrites=0; local clockSpy=MOCK.lighting:GetPropertyChangedSignal('ClockTime'):Connect(function() countWrites=countWrites+1 end)
local strongLamp=Instance.new('PointLight'); strongLamp.Brightness=100; strongLamp.Range=120; strongLamp.Parent=MOCK.body
app4:edit('lightGlobal','Brightness',1.3)
for _=1,20 do MOCK.services.RunService.Heartbeat:Fire(0.1) end
check(countWrites==0 and MOCK.lighting.ClockTime==12.25,'saved cycle, blend and time lock do not restart from a local-only edit after Original')
check(#app4.spatial.fog==0 and #app4.rays.pool==0 and app4.scene.nodes.sky==nil,'local edit does not restart unrelated graphical modules')
check(app4.current.timeline.Enabled and app4.current.dynamics.Enabled,'saved dynamic preferences remain intact')
check(strongLamp.Brightness==130 and strongLamp.Range==120,'strong native sources are multiplied without default dimming or range loss')
clockSpy:Disconnect(); app4:quit(); check(strongLamp.Brightness==100,'strong source restores original intensity')
print('PASS Original isolation with previously enabled cycles; '..checks..' total assertions')

local app5=assert(loadfile(ROOT..'/experiments/jjs-cinematic/Classic.luau'))()
local ui=app5.ui
local function control(parent,caption)
 for _,item in ipairs(parent:GetDescendants()) do
  if item:IsA('TextButton') and item.Text==caption then return item end
 end
 error('Missing control '..caption)
end
ui:show('lights')
ui.body.CanvasPosition=Vector2.new(0,412)
local toggle=control(ui.body,'ВЫКЛ')
toggle.Activated:Fire()
check(toggle.Parent and toggle.Text=='ВКЛ' and ui.body.CanvasPosition.Y==412,'toggle edits existing row at scroll offset')
ui:show('lights')
check(ui.body.CanvasPosition.Y==412,'same page refresh retains position')
ui:show('shadows')
check(ui.body.CanvasPosition.Y==0,'navigation starts at top')
ui.find.Text='Enabled'
local searchToggle=control(ui.body,'ВКЛ')
searchToggle.Activated:Fire()
check(searchToggle.Parent and ui.pageKey=='search/Enabled','search edit keeps search results')
ui:show('shadows')
workspace=MOCK.services.Workspace
CFrame.new=function(x,y,z)
 return setmetatable({Position=Vector3.new(x,y,z)}, {__mul=function(a,b) return {Position=a.Position+b.Position} end})
end
control(ui.body,'Проверить тень лампы · A/B').Activated:Fire()
local probe=app5.scene.folder:FindFirstChild('VES_ShadowProbe')
check(probe and not ui.window.Visible,'fixture opens from shadows')
local testLamp=probe:FindFirstChild('Лампа'):FindFirstChildOfClass('PointLight')
check(testLamp.Shadows and not app5.scene.lightIndex[testLamp],'editor does not override probe')
local global=MOCK.lighting.GlobalShadows
control(ui.gui,'Тень · ВКЛ').Activated:Fire()
check(not testLamp.Shadows and testLamp.Enabled and MOCK.lighting.GlobalShadows==global,'A/B changes only shadow flag')
control(ui.gui,'Лампа · ВКЛ').Activated:Fire()
check(not testLamp.Enabled,'lamp brightness control comparison')
local field=ui.gui:FindFirstChild('ShadowProbeControls'):FindFirstChildOfClass('TextBox')
check(field.Text:find('ShadowProbe 4',1,true) and field.Text:find('priority=',1,true),'report identifies fixture and lighting priority')
check(field.Text:find('light:on/shadow:on > light:on/shadow:off > light:off/shadow:off',1,true),'report records A/B history')
control(ui.gui,'Тип · PointLight').Activated:Fire()
local spot=probe:FindFirstChild('Лампа'):FindFirstChildOfClass('SpotLight')
check(spot and not spot.Enabled and not spot.Shadows,'switching light types preserves A/B state')
control(ui.gui,'Тип · SpotLight').Activated:Fire()
check(probe:FindFirstChild('Лампа'):FindFirstChildOfClass('SurfaceLight'),'surface light is directly testable')
control(ui.gui,'Заслонка · A').Activated:Fire()
check(field.Text:find('position=B',1,true),'probe reports blocker movement')
local mount=probe:FindFirstChild('Лампа')
local beforeMove=mount._props.CFrame.Position
control(ui.gui,'Высота лампы · 1').Activated:Fire()
check(mount._props.CFrame.Position.Y<beforeMove.Y,'independent light height control')
control(ui.gui,'Закрыть тест').Activated:Fire()
check(not probe.Parent and ui.window.Visible and not ui.closeProbe,'closing cleans fixture and restores UI')
app5:edit('fog','Enabled',true)
app5:edit('fog','DistanceEnabled',true)
check(#app5.spatial.fog==0 and app5.scene.fogManaged,'distance haze clears all ground sprites')
app5:edit('fog','LayerGround',true)
check(#app5.spatial.fog>0 and app5.scene.fogManaged,'explicit stacking enables both layers')
app5:edit('fog','LayerGround',false)
app5:edit('fog','DistanceEnabled',false)
check(#app5.spatial.fog>0 and not app5.scene.fogManaged,'return to saved ground layer')
app5:quit()
print('PASS scroll, search and shadow probe; '..checks..' total assertions')

local app6=assert(loadfile(ROOT..'/experiments/jjs-cinematic/Classic.luau'))()
app6:edit('post','MotionBlurStrength',1); app6:edit('post','MotionBlur',true)
local camera=MOCK.services.Workspace.CurrentCamera
local blur=app6.scene.nodes.blur
local render=MOCK.services.RunService
camera.CFrame=CFrame.lookAt(Vector3.new(),Vector3.new(0,0,-1))
render:Render(0.016)
check(not blur.Enabled,'motion blur stays off when steady')
camera.CFrame=CFrame.lookAt(Vector3.new(),Vector3.new(1,0,0))
render:Render(0.016)
check(blur.Enabled and blur.Size>0.5,'motion blur responds to rotation')
for _=1,40 do render:Render(0.016) end
check(not blur.Enabled,'motion blur eases out when movement stops')
app6:edit('post','Blur',true); app6:edit('post','BlurSize',5)
render:Render(0.016); check(blur.Enabled and blur.Size==5,'static blur composes with motion blur')
app6:edit('post','Vignette',true)
app6:edit('post','LensFlare',true)
render.Heartbeat:Fire(0.12)
check(app6.ui.vignette.Visible and #app6.ui.vignetteRows==48,'radial vignette builds its gradient')
check(app6.ui.flare.Visible and #app6.ui.flareSpots>0,'lens flare follows visible sun')
local raycast=MOCK.services.Workspace.Raycast
MOCK.services.Workspace.Raycast=function(space,origin,direction,params)
 if direction.Y>0 then return {Position=origin+Vector3.new(0,5,0)} end
 return raycast(space,origin,direction,params)
end
render.Heartbeat:Fire(0.3)
check(not app6.ui.flare.Visible and next(app6.faults)==nil,'building occlusion fades out the flare without disrupting weather')
MOCK.services.Workspace.Raycast=raycast
app6:disable(); render.Heartbeat:Fire(0.1)
check(blur.Destroyed and not app6.ui.vignette.Visible and not app6.ui.flare.Visible,'Original clears motion blur and screen effects')
app6:quit()
print('PASS weather geometry, sky loading and screen effects; '..checks..' total assertions')

local current=assert(loadfile(ROOT..'/experiments/jjs-cinematic/Current.luau'))()
check(current.config.path=='VXNQR_VisualStudio_Current_JJS_122.json','Current uses an isolated test save')
current:art('Melancholic Blue')
check(current.current.lighting.ClockTime==15.78 and current.current.fog.Enabled,'Current applies the modified Melancholic Blue')
local classic=assert(loadfile(ROOT..'/experiments/jjs-cinematic/Classic.luau'))()
check(current.dead and classic.config.path=='VXNQR_VisualStudio_Classic_JJS_122.json','loading Classic replaces Current and uses separate saves')
classic:art('Melancholic Blue')
check(classic.current.lighting.ClockTime==16.9 and not classic.current.fog.Enabled,'Classic applies the original Melancholic Blue')
classic:quit()
print('PASS standalone editions and isolated saves; '..checks..' total assertions')

local saves=0
writefile=function(path)
 check(path=='VXNQR_VisualStudio_Classic_JJS_122.json','Classic autosave path')
 saves=saves+1
end
local autosave=assert(loadfile(ROOT..'/experiments/jjs-cinematic/Classic.luau'))()
MOCK.services.RunService.Heartbeat:Fire(10)
MOCK.services.RunService.Heartbeat:Fire(10)
check(saves==1,'idle autosave avoids repeating identical data')
autosave.ui.window.Position=UDim2.fromOffset(135,125)
MOCK.services.RunService.Heartbeat:Fire(10)
check(saves==2,'moving the window still autosaves its new position')
autosave:quit()
writefile=nil
print('PASS pooled rain movement, property updates and autosave; '..checks..' total assertions')

local cameraApp=assert(loadfile(ROOT..'/experiments/jjs-cinematic/Classic.luau'))()
local workspace=MOCK.services.Workspace
local camera=workspace.CurrentCamera
check(camera.FieldOfView==70 and #cameraApp.ui.screenParticles==0,'optical effects default to off')
cameraApp:edit('settings','Smooth',false)
cameraApp:art('HDR Contrast')
check(cameraApp.current.shadows.GradeShadows and cameraApp.current.shadows.Depth>0.5
 and cameraApp.current.shadows.Saturation>1 and cameraApp.current.shadows.ShadowSoftness<0.1,'HDR Contrast applies separated lighting and shadows')
local oldOutdoor=MOCK.lighting.OutdoorAmbient
cameraApp:edit('shadows','Saturation',0)
check(math.abs(MOCK.lighting.Ambient.R-MOCK.lighting.Ambient.B)<0.0001 and MOCK.lighting.OutdoorAmbient==oldOutdoor,
 'shadow saturation changes ambient chroma without replacing outdoor fill')
local shadowColor=MOCK.lighting.Ambient
cameraApp:edit('shadows','OutdoorLift',0.32)
check(MOCK.lighting.Ambient==shadowColor and MOCK.lighting.OutdoorAmbient.R>oldOutdoor.R,'outdoor fill is independent of shadow color')
cameraApp:edit('camera','FieldOfView',83)
check(camera.FieldOfView==70,'disabled FOV override preserves native camera')
cameraApp:edit('camera','Enabled',true)
check(camera.FieldOfView==83,'FOV applies to the current camera')
local nextCamera=Instance.new('Camera'); nextCamera.FieldOfView=65; nextCamera.Parent=workspace
workspace.CurrentCamera=nextCamera
check(camera.FieldOfView==70 and nextCamera.FieldOfView==83,'FOV follows replacement camera and restores previous camera')
local originalRaycast=workspace.Raycast
local focusRays=0
workspace.Raycast=function(world,origin,dir,params)
 if dir.Y==0 and dir.Magnitude==500 then
  focusRays=focusRays+1
  check(params.FilterDescendantsInstances[1]==cameraApp.scene.folder,'autofocus ignores its own effects')
  return {Position=origin+dir.Unit*24}
 end
 return originalRaycast(world,origin,dir,params)
end
cameraApp:edit('post','FocusDistance',112)
cameraApp:edit('post','DOF',true)
cameraApp:edit('post','AutoFocus',true)
for _=1,120 do MOCK.services.RunService.Heartbeat:Fire(1/60) end
check(focusRays>0 and focusRays<=17 and math.abs(cameraApp.scene.nodes.dof.FocusDistance-24)<0.05,'autofocus approaches geometric depth on bounded raycast schedule')
workspace.Raycast=originalRaycast
cameraApp:edit('post','AutoFocus',false)
check(cameraApp.scene.nodes.dof.FocusDistance==112,'turning autofocus off restores the manual focus distance')
cameraApp:edit('post','ScreenParticles','Petals')
MOCK.services.RunService.Heartbeat:Fire(1/60)
check(cameraApp.ui.screenCount==14 and cameraApp.ui.screenParticles[1].Visible,'screen particles spawn only when enabled')
cameraApp:edit('post','ScreenParticles','Off')
MOCK.services.RunService.Heartbeat:Fire(1/60)
check(not cameraApp.ui.screenCount and not cameraApp.ui.screenParticles[1].Visible,'screen particles hide on disable')
cameraApp:edit('weather','Enabled',true)
cameraApp:applyScene('Winter Morning')
check(cameraApp.current.lighting.ClockTime==8.2 and cameraApp.current.weather.Enabled and cameraApp.current.weather.Mode=='Rain'
 and nextCamera.FieldOfView==83,'environment scene preserves weather and optics')
cameraApp:disable()
check(nextCamera.FieldOfView==65,'Original restores field of view')
cameraApp:quit()

local hdrCurrent=assert(loadfile(ROOT..'/experiments/jjs-cinematic/Current.luau'))()
hdrCurrent:art('HDR Contrast')
check(hdrCurrent.current.shadows.Saturation==1.28 and hdrCurrent.current.post.BloomIntensity==0.58,'Current includes the same HDR look')
hdrCurrent:quit()
check(#Presets.grades==15,'15 grading filters')
for _,grade in ipairs(Presets.grades) do check(Schema.validate({grading=grade.config}),grade.name) end
print('PASS HDR controls, camera, focus, screen particles, scenes and both presets; '..checks..' total assertions')

local lighting=MOCK.services.Lighting
local previousStyle=lighting.LightingStyle
lighting.LightingStyle=Enum.LightingStyle.Soft
local revised=assert(loadfile(ROOT..'/experiments/jjs-cinematic/Classic.luau'))()
revised:art('HDR Contrast')
for _=1,20 do MOCK.services.RunService.Heartbeat:Fire(0.1) end
local effect=revised.scene.nodes.shadowContrast
check(effect and effect.Enabled and effect.Contrast>0.25,'HDR provides a visible contrast effect on Soft')
revised.ui:show('shadows')
local track
for _,node in ipairs(revised.ui.body:GetDescendants()) do
 if node.Name=='DarknessSlider' then track=node; break end
end
track=assert(track)
local oldAmbient=lighting.Ambient
local oldContrast=effect.Contrast
local queue=revised.scene.queue
local editInput={UserInputType=Enum.UserInputType.MouseButton1,
 Position=Vector2.new(track.AbsolutePosition.X+track.AbsoluteSize.X,0)}
track.InputBegan:Fire(editInput)
check(revised.current.shadows.Darkness==0.95 and lighting.Ambient.R<oldAmbient.R and effect.Contrast>oldContrast,
 'dragging a shadow slider updates native lighting and Soft contrast before Heartbeat')
check(revised.scene.queue==queue,'moving a shadow tone slider does not rescan the map')
MOCK.services.UserInputService.InputEnded:Fire(editInput)
local saved=revised.current.shadows.Darkness
check(revised:compareShadows() and not effect.Enabled and revised.current.shadows.Darkness==saved,'shadow compare A bypasses without changing settings')
check(revised:compareShadows() and effect.Enabled and revised.current.shadows.Darkness==saved,'shadow compare B reapplies configured values')
revised:edit('shadows','SoftContrast',false)
check(not effect.Enabled and revised.current.shadows.GradeShadows,'Soft contrast can be disabled independently')
lighting.LightingStyle=previousStyle

revised:merge('fog',{Enabled=true,Radius=900,Cells=140,CellsPerUpdate=18,CloudSize=47,FarGrowth=1.2,ScanAbove=145,SurfaceHeightLimit=340,
 LayerGround=true,Patchiness=0,NearClearance=0.5,EdgeFade=2})
revised:merge('weather',{Enabled=true,Mode='Rain',Radius=260,Rate=350,Intensity=1})
for _=1,18 do MOCK.services.RunService.Heartbeat:Fire(0.1) end
local fog=revised.spatial.fog
local cameraPosition=MOCK.services.Workspace.CurrentCamera.CFrame.Position
check(#fog==140 and fog[140].valid and (fog[140].p.Position-cameraPosition).Magnitude>750 and fog[140].cloudSize>fog[1].cloudSize,
 'wide fog evaluates far cells and grows distant clouds')
local wideRain=revised.spatial.weatherLayers.weather.rain
local reached=false
for _,drop in ipairs(wideRain.drops) do
 if drop.life and (drop.position-cameraPosition).Magnitude>150 then reached=true end
end
check(reached and wideRain.count<=144,'wide rain reaches beyond old cap without raising the drop budget')
revised:quit()
print('PASS live shadows, Soft A/B and expanded weather coverage; '..checks..' total assertions')

local rayApp=assert(loadfile(ROOT..'/experiments/jjs-cinematic/Current.luau'))()
rayApp:edit('post','SunIntensity',0.44,true)
rayApp:edit('post','SunSpread',0.30,true)
local halo=rayApp.scene.nodes.rays
check(halo.Enabled and halo.Intensity==0.44 and halo.Spread==0.30,'screen sun ray settings write through immediately')
rayApp:edit('post','SunRays',false)
check(not halo.Enabled,'screen sun rays can be disabled independently')

local priorSun=lighting.GetSunDirection
local priorMoon=lighting.GetMoonDirection
local rayWorld=rayApp.services.Workspace
local priorRaycast=rayWorld.Raycast
lighting.GetSunDirection=function() return Vector3.new(0.3,0.8,0.1).Unit end
lighting.GetMoonDirection=function() return Vector3.new(-0.3,0.8,-0.1).Unit end
rayWorld.Raycast=function() return nil end
rayApp:merge('rays',{Sun=true,Moon=true,Count=6,NearFade=0,Opacity=0.2,MoonStrength=1.5})
MOCK.services.RunService.Heartbeat:Fire(0.24)
check(rayApp.rays:summary('Sun')=='лучей 3' and rayApp.rays:summary('Moon')=='лучей 3','sun and moon share the ray budget above the horizon')
local moonBeam
for _,entry in ipairs(rayApp.rays.pool) do if entry.source=='Moon' then moonBeam=entry.beam; break end end
check(math.abs(moonBeam.Transparency.data[2].Value-0.7)<0.00001,'moonlight strength reaches its own beams')
rayApp:edit('rays','Moon',false)
check(not moonBeam.Enabled and rayApp.rays:summary('Moon')=='выкл','moon switch disables existing beams immediately')
rayApp:edit('rays','Moon',true)
lighting.GetSunDirection=function() return Vector3.new(0,-1,0) end
MOCK.services.RunService.Heartbeat:Fire(0.24)
check(rayApp.rays:summary('Sun')=='под горизонтом' and rayApp.rays:summary('Moon')=='лучей 6','night hands the available budget to the moon')
rayWorld.Raycast=function(_,origin,direction)
 if direction.Y>0 then return {Position=origin+direction*0.5} end
end
MOCK.services.RunService.Heartbeat:Fire(0.24)
check(rayApp.rays:summary('Moon'):find('перекрыты',1,true)~=nil,'moon rays respect overhead geometry')
lighting.GetSunDirection=priorSun; lighting.GetMoonDirection=priorMoon; rayWorld.Raycast=priorRaycast
rayApp:quit()
print('PASS sun and moon ray settings, toggles and occlusion; '..checks..' total assertions')

local Cinematic=testRequire('Cinematic')
local services=MOCK.services
local testFolder=Instance.new('Folder'); testFolder.Parent=services.Workspace
local road=Instance.new('Part'); road.Material=Enum.Material.Concrete; road.Shape=Enum.PartType.Block
road.Size=Vector3.new(400,1,400); road.Position=Vector3.new(0,-0.5,0); road.Parent=services.Workspace
local mount=Instance.new('Part'); mount.Position=Vector3.new(10,9,-24); mount.Parent=services.Workspace
local lamp=Instance.new('PointLight'); lamp.Color=Color3.fromRGB(255,187,120); lamp.Range=60; lamp.Brightness=2; lamp.Parent=mount
local wet=Cinematic.new(services,{folder=testFolder,lightIndex={[lamp]=true}})
local wetConfig=Schema.defaults(); wetConfig.cinematic.Enabled=true; wetConfig.cinematic.MaxGlints=1
local actualRaycast=services.Workspace.Raycast
local cameraBefore=services.Workspace.CurrentCamera
local roadCamera=Instance.new('Camera'); roadCamera.Position=Vector3.new(0,7,0); roadCamera.Parent=services.Workspace
services.Workspace.CurrentCamera=roadCamera
local covered=false
services.Workspace.Raycast=function(_,origin,direction,params)
 if wet.sources[1] and params==wet.sources[1].blockers then return covered and {Instance=mount} or nil end
 if direction.Y<0 and origin.Y>=0 and origin.Y+direction.Y<=0 then
  return {Position=Vector3.new(origin.X,0,origin.Z),Normal=Vector3.new(0,1,0),Material=road.Material,Instance=road}
 end
end
wet:configure(wetConfig); wet:step(0.2)
check(wet.filmVisible>0 and wet.glintsVisible==1,'film resolves flat road and warm lamp highlight')
local glint=wet.glints[1]
check(glint.label.ImageColor3==lamp.Color and glint.surface.Enabled and glint.part.Size.Z>glint.part.Size.X,'glint uses actual lamp color and elongated footprint')
local previousPoint=glint.part._props.CFrame.Position
roadCamera.Position=Vector3.new(1,7,0); wet:step(0.2)
check(wet.glints[1]==glint and glint.part._props.CFrame.Position.X>previousPoint.X,'camera move reuses and moves the projected glint')
covered=true; wet:step(0.2)
check(wet.glintsVisible==0 and not glint.surface.Enabled,'geometry blocks reflected lamp path')
covered=false; wet:step(0.2)
check(wet.glintsVisible==1 and wet.glints[1]==glint,'glint recovers with pooled instance')
wetConfig.cinematic.Wetness=0; wet:configure(wetConfig); wet:step(0.2)
check(wet.filmVisible==0 and wet.glintsVisible==0,'zero wetness removes both layers')
wet:clear()
check(#testFolder:GetChildren()==0 and glint.part.Destroyed,'wet city clears every owned decal and anchor')
services.Workspace.Raycast=actualRaycast
services.Workspace.CurrentCamera=cameraBefore
roadCamera:Destroy(); testFolder:Destroy(); road:Destroy(); mount:Destroy()

local wetApp=assert(loadfile(ROOT..'/experiments/jjs-cinematic/Classic.luau'))()
wetApp:edit('weather','Enabled',true); wetApp:edit('weather','Mode','Rain')
local savedBudget=wetApp.current.performance.ParticleBudget
check(wetApp:applyWetCity() and wetApp.current.cinematic.Enabled and wetApp.current.fog.Enabled,'cinematic preset is reachable')
check(wetApp.current.fog.Radius==230 and wetApp.current.weather.Enabled and wetApp.current.weather.Mode=='Rain' and wetApp.current.performance.ParticleBudget==savedBudget,'preset preserves existing rain controls and profile')
check(wetApp:measureFrames() and not wetApp:measureFrames(),'only one measurement runs at a time')
for _=1,40 do wetApp:recordFrame(0.25) end
check(wetApp.lastFrameMeasurement:find('4.0 FPS',1,true) and wetApp.lastFrameMeasurement:find('250.0',1,true),'measurement reports mean FPS and p95')
wetApp:quit()

local Scene=testRequire('Scene')
local localScene=Scene.new(services)
local geometry={}
for i=1,50 do geometry[i]=Instance.new('Part'); geometry[i].Parent=services.Workspace end
local light=Instance.new('PointLight'); light.Parent=geometry[1]
local sceneConfig=Schema.defaults(); sceneConfig.performance.WorldBatch=20
localScene:apply(sceneConfig,nil,true); localScene:step(0.1)
check(#localScene.queue==0,'default preset skips entire static geometry queue')
sceneConfig=Schema.clone(sceneConfig); sceneConfig.shadows.Environment=true; localScene:apply(sceneConfig,'shadows',true)
check(#localScene.queue>=#geometry,'caster edits still enqueue the map')
sceneConfig=Schema.clone(sceneConfig); sceneConfig.PointLight.Enabled=true; sceneConfig.PointLight.Brightness=2
localScene:apply(sceneConfig,'PointLight',true); localScene:step(0.1)
check(light.Brightness==2 and #localScene.queue>0,'lamp controls run ahead of queued static geometry')
localScene:destroy()
check(light.Brightness==1,'scene cleanup restores game lamps')
for _,part in ipairs(geometry) do part:Destroy() end
print('PASS wet-road projection, fog preset, cleanup, frame timing and priority queue; '..checks..' total assertions')

do
 local Horizon=testRequire('Horizon')
 local seen={}
 check(#Presets.featured==6 and Presets.startup.name=='Shibuya Blue','new gallery')
 check(not Schema.validate({sky={Horizon='Unknown'}}),'reject unknown sky')
 for i,look in ipairs(Presets.featured) do
  local name=look.config.sky.Horizon
  check(not seen[name] and Horizon.palette(name) and Presets.skies[i+9].sky.Sun==look.config.sky.Sun,'matched sky '..name)
  seen[name]=true
  local restored=cfg:decode(cfg:encode(look.config,look.name,look.description))
  check(restored.config.sky.Horizon==name and restored.config.lighting.AdaptExposure,'JSON '..name)
 end
 local prevNoise=math.noise
 math.noise=function(x,y,z) return math.sin(x+y+z)*0.2 end
 local sky={}; for _,k in ipairs(Horizon.fields) do sky[k]='original' end
 for _,name in ipairs(Horizon.names) do
  for i=0,24 do
   local t=i/12-1
   local function p(f,u,v) return Horizon.sample(name,f,u,v) end
   check(p(3,1,t)==p(5,-1,t) and p(3,-1,t)==p(4,1,t) and p(1,-1,t)==p(5,1,t)
    and p(1,1,t)==p(4,-1,t) and p(6,t,1)==p(1,-t,-1) and p(6,t,-1)==p(3,t,-1)
    and p(6,1,t)==p(5,t,-1) and p(6,-1,t)==p(4,-t,-1) and p(2,t,1)==p(3,t,1)
    and p(2,t,-1)==p(1,-t,1) and p(2,1,t)==p(5,-t,1) and p(2,-1,t)==p(4,t,1),name..' cubemap edges')
  end
 end
 local freed,allocations,failAt=0,0,0
 local oldBuffer,oldContent=buffer,Content
 buffer={create=function(size) return {length=size} end,writeu32=function(b,idx,v) assert(idx+4<=b.length and v>=0 and v<=4294967295) end}
 Content={fromObject=function(im) return im end}
 services.AssetService={CreateEditableImage=function()
  allocations=allocations+1; if allocations==failAt then return nil end
  return {WritePixelsBuffer=function() end,Destroy=function() freed=freed+1 end}
 end}
 local job=Horizon.start('Indigo','Performance')
 job.size=18
 for i=1,150 do
  if job.state~='building' then break end
  assert(sky.SkyboxUpContent=='original','no partial publication')
  Horizon.step(job,sky)
 end
 check(job.state=='ready' and #job.images==6 and sky.SkyboxUpContent==job.images[6],'complete cube')
 Horizon.release(job); check(freed==6,'cube released')
 failAt=allocations+4
 job=Horizon.start('Midnight','Ultra'); job.size=16
 for i=1,100 do Horizon.step(job,sky) end
 check(job.state=='fallback' and freed==9 and #job.images==0,'partial allocation rollback')
 services.AssetService=nil; buffer=oldBuffer; Content=oldContent; math.noise=prevNoise
end
do
 local previousExposure=lighting.ExposureCompensation
 local originalRay=services.Workspace.Raycast
 local roof=Instance.new('Part'); roof.Size=Vector3.new(30,1,30); roof.Transparency=0; roof.Parent=services.Workspace
 local indoor=false
 services.Workspace.Raycast=function(_,origin,dir)
  if indoor and dir.Y>0 then return {Instance=roof} end
  return originalRay(services.Workspace,origin,dir)
 end
 local s=Scene.new(services)
 local c=Schema.clone(Presets.startup.config)
 s:apply(c,nil,true); s:step(0.1)
 check(s.horizon.state=='fallback' and s.nodes.sky.SkyboxBk==Presets.defaultSky.SkyboxBk,'no editable textures fallback')
 local base=c.lighting.ExposureCompensation
 indoor=true
 for _=1,70 do s:step(0.05) end
 check(math.abs(lighting.ExposureCompensation-base-c.lighting.InteriorLift)<0.004,'interior exposure lift')
 indoor=false
 for _=1,70 do s:step(0.05) end
 check(math.abs(lighting.ExposureCompensation-base)<0.004,'open sky exposure')
 lighting.ExposureCompensation=-0.9; indoor=true; s:step(1); s:destroy()
 check(lighting.ExposureCompensation==-0.9,'yield to game lighting')
 lighting.ExposureCompensation=previousExposure
 local folder=Instance.new('Folder'); folder.Parent=services.Workspace
 local rain=testRequire('Rain').new(folder)
 local hit={Instance=roof,Position=Vector3.new(),Normal=Vector3.new(0,1,0),Material=Enum.Material.Concrete}
 roof.Anchored=true
 local city=Cinematic.new(services,{folder=folder,lightIndex={}})
 city:configure(c)
 check(city:sheltered(hit),'roof above asphalt')
 c.cinematic.Shelter=false; check(not city:sheltered(hit),'roof opt out')
 city:clear()
 for i=1,16 do
  rain:impact(hit,Vector3.new(0,6,0),3,c.cinematic,0.6,Color3.new(1,1,1))
  rain:stepRings(0.05,3)
 end
 check(#rain.rings==3,'ring limit enforced')
 rain:clear(); check(not rain.rings[1].surface.Enabled,'hide impacts')
 rain:destroy(); check(#folder:GetChildren()==0,'rings destroyed')
 folder:Destroy(); roof:Destroy(); services.Workspace.Raycast=originalRay
end
do
 local oldPath='VXNQR_VisualStudio_Classic_v1_JJS_Cinematic_Test.json'
 local old=Schema.defaults(); old.settings.Hotkey='F8'; old.performance.Profile='High'; old.lighting.ClockTime=11.25
 local raw=services.HttpService:JSONEncode({version=1,last=old})
 readfile=function(path) assert(path==oldPath); return raw end
 local savedPath
 writefile=function(path) savedPath=path end
 local a=assert(loadfile(ROOT..'/experiments/jjs-cinematic/Classic.luau'))()
 check(a.name=='Shibuya Blue' and a.legacySession.lighting.ClockTime==11.25,'fresh start with old session available')
 check(a.current.settings.Hotkey=='F8' and a.current.performance.Profile=='High','carry hotkey and quality')
 a:art('Silver Rain')
 local ws=services.Workspace; local cam=ws.CurrentCamera
 a:edit('weather','ScreenDrops',true)
 a.spatial:step(0.25); ws.CurrentCamera=nil; a.spatial:step(0.25)
 check(not a.spatial.outdoors and a.spatial.weatherLayers.weather.rain.count==0,'no camera cleanup')
 ws.CurrentCamera=cam; a.spatial:step(0.25)
 check(a.spatial.outdoors and a.spatial.screenRain,'rain restored after camera change')
 a:edit('sky','SkyboxFt','125')
 check(a.current.sky.Horizon=='Off' and not a.scene.horizon,'manual textures take priority')
 a:quit()
 check(savedPath=='VXNQR_VisualStudio_Classic_JJS_122.json','never write the old session')
 readfile=nil; writefile=nil
end
print('PASS city looks, sky seams, memory fallback, exposure, ripples, camera and saves; '..checks..' total assertions')

do
 local old=lighting.LightingStyle
 lighting.LightingStyle=Enum.LightingStyle.Soft
 local a=assert(loadfile(ROOT..'/experiments/jjs-cinematic/Classic.luau'))()
 check(a.scene:styleName()=='Soft' and not a.current.shadows.Projected,'unchanged by default')
 a.ui:show('shadows')
 control(a.ui.body,'Включить тени ламп · Realistic').Activated:Fire()
 check(a.scene:styleName()=='Realistic' and a.current.shadows.Artificial and a.current.shadows.Characters,'one click native mode')
 a:art('Tokyo Clear')
 check(a.current.shadows.RequestRealistic and a.scene:styleName()=='Realistic','native request carried across art presets')
 a:disable()
 check(lighting.LightingStyle==Enum.LightingStyle.Soft,'Original restores game style')
 a:activate()
 check(a.scene:styleName()=='Realistic','Enhanced explicitly resumes selected lighting')
 a.ui:show('shadows')
 control(a.ui.body,'Вернуть стиль освещения игры').Activated:Fire()
 check(a.scene:styleName()=='Soft' and not a.current.shadows.RequestRealistic,'explicit return to game style')
 for _,mode in ipairs({'ignore','error'}) do
  lighting.RefuseStyle=mode; lighting.attempts=0
  a:requestLampShadows()
  a:edit('shadows','Depth',0.44)
  for _=1,20 do services.RunService.Heartbeat:Fire(0.1) end
  check(a.scene:styleName()=='Soft' and lighting.attempts==1 and a.scene.styleError and next(a.faults)==nil,'one rejected request '..mode)
  a:edit('shadows','RequestRealistic',false)
  lighting.RefuseStyle=nil
 end
 a:requestLampShadows(); lighting.LightingStyle=Enum.LightingStyle.Soft
 a:edit('shadows','Depth',0.51)
 check(a.scene:styleName()=='Soft','yield to newer game style')
 a.ui:show('shadows')
 control(a.ui.body,'Включить проекции Soft').Activated:Fire()
 check(a.current.shadows.Projected and a.current.shadows.GlobalShadows,'optional projection switch')
 a:quit()
 check(lighting.LightingStyle==Enum.LightingStyle.Soft,'shutdown after game change')
 lighting.LightingStyle=old
end
do
 local ws=services.Workspace
 local query,ray,style,global=ws.GetPartBoundsInRadius,ws.Raycast,lighting.LightingStyle,lighting.GlobalShadows
 local Projection=testRequire('Projection')
 local function block(pos,size)
  local p=Instance.new('Part'); p.Shape=Enum.PartType.Block; p.Anchored=true
  p.CastShadow=true; p.Position=pos; p.Size=size; p.Parent=ws
  return p
 end
 local mount=block(Vector3.new(-5,0,0),Vector3.new(0.3,0.3,0.3))
 local l=Instance.new('PointLight'); l.Parent=mount; l.Range=28; l.Brightness=2; l.Shadows=true
 local caster=block(Vector3.new(-1,0,-5),Vector3.new(2,3,1))
 local wall=block(Vector3.new(0,0,-10.5),Vector3.new(20,15,1))
 local f=Instance.new('Folder'); f.Parent=ws
 local c=Schema.clone(Presets.startup.config); c.shadows.Projected=true
 local scene={folder=f,lightIndex={[l]=true},config=c,styleName=function() return lighting.LightingStyle.Name end}
 local effect=Projection.new(services,scene,{lights={}})
 local blocked=false
 ws.GetPartBoundsInRadius=function(_,pos,r,params)
  assert(params.MaxParts==48 and r<=20)
  return {caster}
 end
 ws.Raycast=function(_,from,dir,params)
  if blocked then return {Instance=wall,Position=from+dir.Unit,Normal=Vector3.new(0,0,1)} end
  return {Instance=wall,Position=from+dir*(-10/dir.Z),Normal=Vector3.new(0,0,1)}
 end
 lighting.LightingStyle=Enum.LightingStyle.Soft; lighting.GlobalShadows=true
 effect:step(0.1)
 local slot=effect.pool[1]
 check(effect.visible==1 and slot.used>0 and slot.used<=64 and not slot.gui.AlwaysOnTop,'world-space silhouette on wall')
 local center=slot.part._props.CFrame.Position
 check(center.X>0 and center.Z>-10 and not slot.part.CanQuery and not slot.part.CastShadow,'projection beyond caster, offset toward lamp')
 caster.Position=Vector3.new(-0.5,0,-5)
 effect:step(0.05)
 check(slot.part._props.CFrame.Position.X>center.X,'shadow follows caster motion')
 wall.Size=Vector3.new(7,10,1); effect:step(0.05)
 check(slot.part._props.CFrame.Position.X+slot.part.Size.X/2<=3.501,'clip to receiver')
 blocked=true; effect:step(0.05)
 check(effect.visible==0 and not slot.gui.Enabled,'intervening wall blocks the lamp')
 blocked=false; l.Enabled=false; effect:step(0.05)
 check(effect.visible==0,'no shadow from disabled lamp')
 l.Enabled=true; wall.Size=Vector3.new(20,15,1); effect:step(0.05)
 check(effect.visible==1 and effect.pool[1]==slot,'reuses shadow surface')
 lighting.LightingStyle=Enum.LightingStyle.Realistic; effect:step(0.05)
 check(effect.visible==0 and slot.part.Destroyed,'avoid double shadows in native Realistic')
 lighting.LightingStyle=Enum.LightingStyle.Soft
 local char=services.Players.LocalPlayer.Character
 local anchor=block(Vector3.new(-1,0,-5),Vector3.new(1,1,1))
 anchor.Name='HumanoidRootPart'; anchor.Parent=char; anchor.Transparency=1
 caster.Parent=char; caster.Anchored=false
 c.shadows.Environment=false
 effect:step(0.45)
 check(effect.visible==1 and effect.sources[1].rig==char,'project visible limbs without the invisible character root')
 caster.Transparency=1; effect:step(0.05)
 check(effect.visible==0,'no silhouette for invisible geometry')
 anchor:Destroy(); caster.Parent=ws; caster.Anchored=true; caster.Transparency=0
 c.shadows.Environment=true
 local spot=Instance.new('SpotLight'); spot.Parent=mount; spot.Face=Enum.NormalId.Back
 spot.Range=28; spot.Brightness=2; spot.Shadows=true; spot.Angle=140
 scene.lightIndex={[spot]=true}; effect:step(0.5)
 check(effect.visible==0,'outside cone rejected')
 spot.Face=Enum.NormalId.Front; effect:step(0.5)
 check(effect.visible==1,'spotlight directed toward wall')
 effect:clear(); f:Destroy(); wall:Destroy(); caster:Destroy(); mount:Destroy()
 ws.GetPartBoundsInRadius=query; ws.Raycast=ray; lighting.LightingStyle=style; lighting.GlobalShadows=global
end
do
 local scene=Scene.new(services)
 local emission=testRequire('Emission').new(services,scene)
 local c=Schema.defaults(); c.emissive.Enabled=true
 emission:configure(c)
 local all={}
 for i=1,720 do
  local p=Instance.new('Part'); p.Position=Vector3.new(0,0,2); p.Parent=services.Workspace; all[i]=p
 end
 local list=emission.candidates
 for i=1,720,2 do all[i]:Destroy() end
 for i=1,720,2 do assert(not emission.index[all[i]] and not emission.urgentIndex[all[i]]) end
 local neon=all[4]; neon.Material=Enum.Material.Neon
 for _=1,10 do emission:step(0.2) end
 check(emission.candidates==list and #emission.pool>0,'dense ring retained after streamed removal')
 for i,part in ipairs(list) do assert(emission.index[part]==i) end
 local changes=0
 local light=emission.pool[1].light
 local connection=light:GetPropertyChangedSignal('Brightness'):Connect(function() changes=changes+1 end)
 for _=1,10 do emission:step(0.2) end
 check(changes==0,'stable emitters do not rewrite brightness')
 connection:Disconnect()
 for i=2,720,2 do all[i]:Destroy() end
 emission:step(0.2)
 check(not emission.index[neon] and not emission.pending[neon],'removed lamp source released')
 emission:destroy(); scene:destroy()
end
do
 local json=services.HttpService:JSONEncode({version=1,last=Presets.find('Silver Rain').config})
 readfile=function(path) assert(path=='VXNQR_VisualStudio_Classic_JJS_120.json'); return json end
 local target
 writefile=function(path) target=path end
 local a=assert(loadfile(ROOT..'/experiments/jjs-cinematic/Classic.luau'))()
 check(a.current.sky.Horizon=='Slate' and a.current.cinematic.Ripples,'1.2 session imported')
 a:quit(); check(target=='VXNQR_VisualStudio_Classic_JJS_122.json','preserve 1.2 file on disk')
 readfile=nil; writefile=nil
end
print('PASS lamp style, denied writes, projection, occlusion, streaming, stable lighting and migration; '..checks..' total assertions')
do
 local style=lighting.LightingStyle
 local originalBloom=Instance.new('BloomEffect'); originalBloom.Parent=lighting
 local originalBlur=Instance.new('BlurEffect'); originalBlur.Parent=services.Workspace.CurrentCamera
 local a=assert(loadfile(ROOT..'/experiments/jjs-cinematic/Classic.luau'))()
 a:edit('settings','Smooth',false)
 a.ui:show('shadows')
 control(a.ui.body,'Настроить только тени · HDR Contrast').Activated:Fire()
 check(not a.ui.hdrPanel.Visible,'shadow-only preset leaves HDR controls hidden')
 a:requestLampShadows()
 control(a.ui.body,'Применить весь пресет · HDR Contrast').Activated:Fire()
 local ui=a.ui
 local effect=a.scene.nodes
 local y=ui.body.AbsolutePosition.Y
 check(ui.hdrPanel.Visible and a.current.hdr.Clear and a.current.hdr.Protect,'clean HDR strip visible on full preset')
 check(a.current.shadows.Artificial and a.current.shadows.RequestRealistic,'lamp shadows survive full HDR')
 check(lighting.ExposureCompensation==-0.32 and lighting.Brightness==2.05 and effect.grade.Contrast<0.1,'clean HDR reduces exposure and global contrast')
 check(not effect.bloom.Enabled and not effect.rays.Enabled and not effect.blur.Enabled and not effect.dof.Enabled and effect.atmosphere.Glare==0,'sharp defaults')
 check(not originalBlur.Enabled and not originalBloom.Enabled,'remove duplicate camera and world glow')
 local late=Instance.new('DepthOfFieldEffect'); late.Parent=lighting
 check(not late.Enabled,'late game focus effect suppressed')
 local ambient=lighting.Ambient; local diffuse=lighting.EnvironmentDiffuseScale
 local shadow=lighting.ShadowSoftness
 local function switch(key) ui.hdrButtons[key].button.Activated:Fire() end
 switch('Protect')
 check(lighting.ExposureCompensation==0.12 and lighting.Brightness==2.75 and effect.grade.Contrast==0.21 and not effect.bloom.Enabled,'restore just the exposure bank')
 switch('Clear')
 check(effect.bloom.Enabled and effect.bloom.Intensity==0.58 and effect.rays.Enabled and effect.atmosphere.Glare==0.21 and originalBlur.Enabled and late.Enabled,'original HDR glow and game blur restored')
 check(lighting.Ambient==ambient and lighting.EnvironmentDiffuseScale==diffuse and lighting.ShadowSoftness==shadow,'tone switches preserve all shadow inputs')
 a:edit('lighting','Brightness',2.58,true); switch('Protect')
 a:edit('lighting','ExposureCompensation',-0.51,true); switch('Protect')
 check(lighting.Brightness==2.58 and lighting.ExposureCompensation==0.12 and effect.bloom.Enabled,'custom high values survive switching')
 switch('Protect'); switch('Clear')
 check(lighting.ExposureCompensation==-0.51 and not effect.bloom.Enabled,'custom clean values survive switching')
 local doc=a.config:decode(a.config:encode(a.current,'Test'))
 check(doc and doc.config.hdr.Brightness==2.58 and doc.config.hdr.Clear,'JSON preserves both banks')
 check(not Schema.validate({hdr={ExposureCompensation=20}}),'reject invalid alternate settings')
 a:undo()
 check(not a.current.hdr.Clear and ui.hdrPanel.Visible and effect.bloom.Enabled,'undo restores the bank')
 ui:toggleMinimize(); check(not ui.hdrPanel.Visible,'minimized strip hidden')
 ui:toggleMinimize(); check(ui.hdrPanel.Visible and ui.body.AbsolutePosition.Y==y,'restore inset once')
 a:toggle()
 check(not ui.hdrPanel.Visible and originalBlur.Enabled and originalBloom.Enabled and late.Enabled,'Original restores post and hides panel')
 a:toggle()
 check(ui.hdrPanel.Visible and ui.body.AbsolutePosition.Y==y,'Enhanced shows active strip')
 a:art('Morning Serenity')
 check(not ui.hdrPanel.Visible and ui.body.AbsolutePosition.Y==y-50,'another preset frees layout space')
 a:art('HDR Contrast'); a:disable(); a:requestLampShadows()
 check(not ui.hdrPanel.Visible and not a.scene.postManaged,'lamp-only edit after Original keeps HDR dormant')
 a:quit(); originalBlur:Destroy(); originalBloom:Destroy(); late:Destroy()
 local legacy=Schema.clone(Presets.find('HDR Contrast').config)
 Schema.toggleHDR(legacy,'Protect'); Schema.toggleHDR(legacy,'Clear'); legacy.hdr=nil
 local json=services.HttpService:JSONEncode({version=1,last=legacy})
 readfile=function(path) assert(path=='VXNQR_VisualStudio_Classic_JJS_121.json'); return json end
 local target
 writefile=function(path) target=path end
 local b=assert(loadfile(ROOT..'/experiments/jjs-cinematic/Classic.luau'))()
 check(b.ui.hdrPanel.Visible and not b.current.hdr.Protect and b.current.post.Bloom,'preserve previous HDR session until user switches')
 b:toggleHDR('Protect'); check(lighting.ExposureCompensation==-0.32,'old HDR gains the alternate bank')
 b:quit(); check(target=='VXNQR_VisualStudio_Classic_JJS_122.json','1.2.1 file kept intact')
 readfile=nil; writefile=nil; lighting.LightingStyle=style
end
print('PASS independent HDR banks, layout, undo, JSON, camera effects and 1.2.1 saves; '..checks..' total assertions')
do
 local ws=services.Workspace; local camera=ws.CurrentCamera
 local frame,diagonal=camera.CFrame,camera.DiagonalFieldOfView
 local oldStyle=lighting.LightingStyle
 camera.CFrame=CFrame.lookAt(Vector3.new(),Vector3.new(0,0,-1))
 camera.DiagonalFieldOfView=100
 local hosts={}
 local function fixture(x,z,range,kind,native,dynamic)
  local host=Instance.new('Part'); host.Position=Vector3.new(x,0,z); host.Anchored=not dynamic; host.Parent=ws
  hosts[#hosts+1]=host
  local light=Instance.new(kind or 'PointLight'); light.Face=Enum.NormalId.Front; light.Range=range; light.Shadows=native or false; light.Parent=host
  return light
 end
 local front=fixture(0,-500,24)
 local rear=fixture(0,200,24)
 local side=fixture(200,-30,12,'SpotLight')
 local big=fixture(100,-30,12,'SurfaceLight')
 big.Parent.Size=Vector3.new(150,4,4)
 local near=fixture(0,40,45)
 local native=fixture(0,180,10,'PointLight',true)
 local moving=fixture(0,180,10,'PointLight',false,true)
 local a=assert(loadfile(ROOT..'/experiments/jjs-cinematic/Classic.luau'))()
 a:requestLampShadows()
 local function tick(dt)
  services.RunService.Heartbeat:Fire(dt or 0.1); services.RunService:Render(dt or 0.1)
 end
 for _=1,20 do tick() end
 local v=a.scene.visibility
 check(front.Shadows and not rear.Shadows and not side.Shadows,'retain distant visible light and skip fully excluded volumes')
 check(big.Shadows and near.Shadows and native.Shadows and moving.Shadows,'keep emitter extent, overlapping range, native and moving lights')
 check(v.count==5 and v.culled==2,'index only stationary overrides')
 local writes=0
 local conn=rear:GetPropertyChangedSignal('Shadows'):Connect(function() writes=writes+1 end)
 for _=1,80 do tick() end
 check(writes==0,'no shadow toggles for a stable view')
 camera.CFrame=CFrame.lookAt(Vector3.new(),Vector3.new(0,0,1)); tick()
 check(writes==1 and rear.Shadows and not front.Shadows,'turn around reactivates before draw')
 camera.CFrame=CFrame.lookAt(Vector3.new(),Vector3.new(0,0,-1)); tick()
 camera.DiagonalFieldOfView=155; tick()
 check(side.Shadows,'wider FOV restores lamp')
 camera.DiagonalFieldOfView=100; tick()
 rear.Range=230; tick(); check(rear.Shadows,'range invalidates cached bound')
 rear.Range=24; tick(); check(not rear.Shadows,'shrinking bound')
 rear.Parent.Position=Vector3.new(0,0,-200); rear.Parent.CFrame=CFrame.lookAt(rear.Parent.Position,Vector3.new()); tick()
 check(rear.Shadows,'anchored fixture repositioned')
 rear.Parent.Position=Vector3.new(0,0,200); rear.Parent.CFrame=CFrame.lookAt(rear.Parent.Position,Vector3.new()); tick()
 rear.Parent.Anchored=false
 check(rear.Shadows and v.count==4,'unanchored fixture returns to full shadows')
 local late=fixture(0,240,15); tick()
 check(not late.Shadows and v.count==5,'streamed fixture registered')
 late:Destroy(); tick(); check(v.count==4 and v.culled==1,'removed fixture cleared')
 a:edit('shadows','CullLampShadows',false,true); tick()
 check(side.Shadows and v.count==0 and not a:measureLamps(),'opt out restores all lights')
 a:edit('shadows','CullLampShadows',true,true); tick()
 check(a:measureLamps() and side.Shadows and not a:measureFrames(),'A/B begins with full lighting and owns sample slot')
 for _=1,24 do tick(0.25) end
 check(a.frameMeasurement.baseline and not side.Shadows,'B enables culling')
 for _=1,48 do tick(0.125) end
 check(not a.frameMeasurement and a.lampResult:find('4.0 FPS',1,true) and a.lampResult:find('8.0 FPS',1,true),'two independent timing intervals')
 check(a:measureLamps(),'start another test')
 camera.CFrame=CFrame.lookAt(Vector3.new(5,0,0),Vector3.new(5,0,-1)); tick()
 check(not a.frameMeasurement and not side.Shadows,'camera motion aborts and reactivates culling')
 lighting.LightingStyle=Enum.LightingStyle.Soft; tick(); check(side.Shadows,'Soft never loses its light overrides')
 lighting.LightingStyle=Enum.LightingStyle.Realistic; tick(); check(not side.Shadows,'return to native rendering')
 check(not next(a.faults),'no faults after timing and camera changes')
 a:disable(); check(not front.Shadows and not rear.Shadows and native.Shadows and v.count==0,'Original restores ownership')
 a:requestLampShadows()
 for _=1,12 do tick() end
 check(front.Shadows and not side.Shadows and v.count>0,'re-enable lamps after Original with identical shadow settings')
 local visited=0; local world=a.scene.world
 a.scene.world=function(self,part,wet)
  if part:IsA('BasePart') then visited=visited+1 end
  return world(self,part,wet)
 end
 a:edit('shadows','Artificial',false,true); tick()
 a:edit('shadows','Artificial',true,true); tick()
 check(visited==0 and front.Shadows and not side.Shadows,'lamp-only toggle skips caster traversal')
 a:quit(); conn:Disconnect()
 for _,host in ipairs(hosts) do host:Destroy() end
 camera.CFrame=frame; camera.DiagonalFieldOfView=diagonal; lighting.LightingStyle=oldStyle
end
print('PASS visible volumes, original shadows, repositioning, occlusion margins, streaming and A/B; '..checks..' total assertions')
