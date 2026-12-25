-- Visual Enhancement Studio: client entry point, no remote-code dependencies.
local Schema=require(script.Parent.Schema)
local Presets=require(script.Parent.Presets)
local Config=require(script.Parent.Config)
local Scene=require(script.Parent.Scene)
local Spatial=require(script.Parent.Spatial)
local Cinematic=require(script.Parent.Cinematic)
local UI=require(script.Parent.UI)
local Emission=require(script.Parent.Emission)
local Projection=require(script.Parent.Projection)
local Rays=require(script.Parent.Rays)
local Timeline=require(script.Parent.Timeline)
local Diagnostics=require(script.Parent.Diagnostics)
local services={}
for _,name in ipairs({'Players','Lighting','Workspace','RunService','UserInputService','TweenService','HttpService','ContentProvider'}) do services[name]=game:GetService(name) end
assert(services.RunService:IsClient(),'Visual Studio должен запускаться на клиенте / LocalScript')
local player=services.Players.LocalPlayer
assert(player,'LocalPlayer недоступен')
local playerGui=player:WaitForChild('PlayerGui')
local previous=playerGui:FindFirstChild('VXNQR_VisualStudio')
if previous then
 local shutdown=previous:FindFirstChild('Shutdown')
 if shutdown and shutdown:IsA('BindableFunction') then
  local ok,err=pcall(function() shutdown:Invoke() end)
  assert(ok,'Предыдущий редактор не завершился: '..tostring(err))
 else error('Найдено окно Visual Studio без обработчика завершения; перезайди в игру') end
end
local legacyStorage=(Presets.storagePath:gsub('%.json$','_JJS_Cinematic_Test.json'))
local prefix=Presets.featured and 'VXNQR_VisualStudio_Classic_JJS_' or 'VXNQR_VisualStudio_Current_JJS_'
local testStorage=prefix..'122.json'
local app={services=services,config=Config.new(services.HttpService,testStorage),current=Schema.defaults(),history={},enabled=false,dead=false,name='Custom',description='',gesture=false,dirty=false,faults={},blocked={}}
-- Optional executor file helpers only; no filesystem access is required to run.
local storageRead=type(readfile)=='function' and readfile or nil
local storageWrite=type(writefile)=='function' and writefile or nil
local loaded=app.config:load(storageRead)
for _,version in ipairs({'121','120'}) do
 if loaded or not storageRead then break end
 local prior=Config.new(services.HttpService,prefix..version..'.json')
 if prior:load(storageRead) then
  prior.path=app.config.path; app.config=prior; loaded=true
 end
end
if storageRead then
 local legacy=Config.new(services.HttpService,legacyStorage)
 if legacy:load(storageRead) then
  if not loaded then app.config.presets=legacy.presets; app.config.skies=legacy.skies; app.config.ui=legacy.ui end
  app.legacySession=legacy.last
 end
end
local startup=Presets.startup or Presets.art[7]
app.current=app.config.last or Schema.clone(startup.config)
if not app.config.last then app.name=startup.name; app.description=startup.description end
if not loaded and app.legacySession and not Presets.featured then app.current=app.legacySession; app.name='Custom' end
if not loaded and app.legacySession then
 app.current.settings=Schema.clone(app.legacySession.settings)
 app.current.performance=Schema.clone(app.legacySession.performance)
end
app.scene=Scene.new(services)
app.spatial=Spatial.new(services,app.scene.folder)
app.cinematic=Cinematic.new(services,app.scene)
app.emission=Emission.new(services,app.scene)
app.projection=Projection.new(services,app.scene,app.emission)
app.rays=Rays.new(services,app.scene,app.emission)
app.timeline=Timeline.new(app.config.skies)
function app:snapshot()
 if self.gesture then return end
 self.history[#self.history+1]={config=Schema.clone(self.current),name=self.name,description=self.description,enabled=self.enabled}
 if #self.history>32 then table.remove(self.history,1) end
end
function app:beginGesture() self:snapshot(); self.gesture=true end
function app:endGesture() self.gesture=false end
function app:effective()
 local out=self.current; local copied=false
 local function mask(id,fields,active)
  if active then return end
  local values=self.current[id]; local change=false
  for _,key in ipairs(fields) do if values[key] then change=true end end
  if not change then return end
  if not copied then out={}; for key,value in pairs(self.current) do out[key]=value end; copied=true end
  out[id]=Schema.clone(values); for _,key in ipairs(fields) do out[id][key]=false end
 end
 mask('hdr',{'Enabled'},self.hdrActive)
 mask('timeline',{'Enabled'},self.timeActive); mask('dynamics',{'Enabled'},self.dynamicActive)
 mask('fog',{'Enabled','DistanceEnabled'},self.spatialActive)
 for _,id in ipairs({'weather','weather2','weather3'}) do mask(id,{'Enabled'},self.spatialActive) end
 mask('shadows',{'GradeShadows'},not self.shadowCompareOriginal)
 mask('emissive',{'Enabled'},self.emissionActive); mask('rays',{'Sun','Moon','Lights'},self.raysActive)
 return out
end
function app:activate(category,immediate)
 self:cancelLampTest()
 if not category or category=='shadows' then self.shadowCompareOriginal=false end
 local wasEnabled=self.enabled; self.enabled=true
 if not category then self.hdrActive=self.current.hdr.Enabled end
 if not category or category=='timeline' then self.timeActive=true end
 if not category or category=='dynamics' then self.dynamicActive=true end
 if not category or category=='fog' or category=='weather' or category=='weather2' or category=='weather3' then self.spatialActive=true end
 if not category or category=='emissive' then self.emissionActive=true end
 if not category or category=='rays' then self.raysActive=true end
 local runtime=self:effective()
 self.scene:apply(runtime,category,immediate)
 self.ui:syncHDR()
 if not category or category=='shadows' then
  self.projection.scan=0; self.projection.update=0
  if not runtime.shadows.Projected or not runtime.shadows.Enabled then self.projection:clear() end
 end
 if not wasEnabled or not category or category=='fog' or category=='weather' or category=='weather2' or category=='weather3' or category=='performance' or category=='cinematic' then self.spatial:apply(runtime) end
 if not runtime.timeline.Enabled then
  local hadCycle=self.scene.groups.timeCycle~=nil
  self.scene:release('timeCycle')
  local manual=self.scene.groups.lighting
  if hadCycle and manual and manual[services.Lighting] and manual[services.Lighting].ClockTime and self.current.lighting.Enabled then self.scene:write('lighting',services.Lighting,'ClockTime',self.current.lighting.ClockTime,self.current.settings.Smooth and self.current.settings.Transition or 0) end
 end
 if not wasEnabled or not category or category=='cinematic' or category=='performance' then self.cinematic:configure(runtime) end
 self.emission:configure(runtime); self.rays:configure(runtime); self.timeline:configure(runtime,category)
 self.blocked={}; self.faults={}
 self.dirty=true
end
local shadowFillFields={Depth=true,Darkness=true,Contrast=true,Tint=true,TintStrength=true,Saturation=true,OutdoorLift=true}
function app:edit(group,key,value,immediate)
 local wasDynamic=self.current.dynamics.Enabled
 local nextConfig=Schema.clone(self.current); nextConfig[group][key]=value
 if group=='sky' then
  if key:match('^Skybox') and value~='' then nextConfig.sky.Horizon='Off'; nextConfig.sky.UseOriginalTextures=false end
  if key=='Horizon' and value~='Off' then nextConfig.sky.UseOriginalTextures=false; nextConfig.sky.Enabled=true end
 end
 if group=='shadows' and key=='Projected' and value then
  local sh=nextConfig.shadows
  sh.Enabled=true; sh.GlobalShadows=true; sh.Artificial=true; sh.Characters=true; sh.Environment=true
 end
 if group=='shadows' and shadowFillFields[key] then nextConfig.shadows.GradeShadows=true end
 if group=='settings' and key=='Hotkey' then
  local ok,k=pcall(function() return Enum.KeyCode[value] end)
  if not ok or not k or value=='Unknown' then return false,'Неизвестная клавиша Roblox' end
 end
 if group=='performance' then
  if key=='Profile' then local profile=Presets.profiles[value]; if profile then for k,v in pairs(profile) do nextConfig.performance[k]=v end end
  else nextConfig.performance.Profile='Custom' end
 end
 local clean,err=Schema.validate(nextConfig); if not clean then return false,err end
 self:snapshot(); self.current=clean; self.name='Custom'
 if self.enabled or (group~='settings' and group~='performance') then self:activate(group,immediate) else self.dirty=true end
 if wasDynamic and group=='dynamics' and key=='Enabled' and not value and self.enabled then
  for _,id in ipairs({'lighting','atmosphere','clouds','fog','grading','post','water','sky'}) do self.scene:apply(self.current,id) end
  self.spatial:apply(self.current)
 end
 return true
end
function app:toggleHDR(mode)
 if not self.enabled or not self.hdrActive or not self.current.hdr.Enabled then return end
 local nextConfig=Schema.clone(self.current)
 if not Schema.toggleHDR(nextConfig,mode) then return end
 self:snapshot()
 self.current=nextConfig
 self:activate('hdr',true)
end
function app:replace(config,name,description)
 local clean,err=Schema.validate(config); if not clean then self.ui:status(err); return false end
 self:snapshot(); self.current=clean; self.name=name or 'Custom'; self.description=description or ''; self:activate(); return true
end
function app:merge(group,values,immediate)
 local copy=Schema.clone(self.current); copy[group]=Schema.clone(values)
 local clean,err=Schema.validate(copy); if not clean then self.ui:status(err); return false end
 self:snapshot(); self.current=clean; self.name='Custom'; self:activate(group,immediate); return true
end
function app:applyDocument(doc,category)
 if category then self:merge(category,doc.config[category]) else self:replace(doc.config,doc.name,doc.description) end
end
function app:enableEmissiveShadows()
 self:snapshot()
 local nextConfig=Schema.clone(self.current)
 nextConfig.shadows.Enabled=true; nextConfig.shadows.Artificial=true
 nextConfig.shadows.Characters=true; nextConfig.shadows.Environment=true
 nextConfig.emissive.Enabled=true; nextConfig.emissive.Shadows=true
 self.current=nextConfig; self.name='Custom'
 self:activate('shadows'); self:activate('emissive')
end
function app:requestLampShadows()
 local s=Schema.clone(self.current.shadows)
 s.Enabled=true; s.GlobalShadows=true; s.Artificial=true
 s.Characters=true; s.Environment=true; s.RequestRealistic=true
 self.scene.styleRequested=nil
 self:merge('shadows',s,true)
 if self.scene:styleName()=='Realistic' then return 'Realistic активен. Проверь силуэт справа на стенде.' end
 return 'Клиент оставил '..self.scene:styleName()..'. Для Soft доступны проекции.'
end
local function carryStyle(c,previous)
 for _,key in ipairs({'RequestRealistic','Projected','ProjectionStrength','CullLampShadows'}) do c.shadows[key]=previous.shadows[key] end
end
function app:selectSky(values)
 local sky=Schema.clone(values)
 sky.Enabled=true; sky.KeepOnPreset=true
 return self:merge('sky',sky)
end
function app:art(name)
 local preset=Presets.find(name)
 if not preset then return end
 local c=Schema.clone(preset.config)
 local selected=self.current.sky.KeepOnPreset and self.current.sky or self.config.skies[name]
 c.sky=Presets.skyFor(preset,selected)
 carryStyle(c,self.current)
 if c.hdr.Enabled and self.current.shadows.Enabled then
  c.shadows.Artificial=self.current.shadows.Artificial
 end
 c.settings=Schema.clone(self.current.settings); c.performance=Schema.clone(self.current.performance)
 self:replace(c,preset.name,preset.description)
end
local sceneGroups={'lighting','shadows','atmosphere','sky','clouds','grading'}
function app:applyWetCity()
 local c=Schema.clone(Presets.find('Blue Hour').config)
 carryStyle(c,self.current)
 c.settings=Schema.clone(self.current.settings); c.performance=Schema.clone(self.current.performance)
 local selected=self.current.sky.KeepOnPreset and self.current.sky or self.config.skies['Blue Hour']
 c.sky=Presets.skyFor(Presets.find('Blue Hour'),selected)
 for _,id in ipairs({'weather','weather2','weather3'}) do c[id]=Schema.clone(self.current[id]) end
 c.cinematic.Enabled=true
 local fog=c.fog
 fog.Enabled=true; fog.LayerGround=true; fog.Distribution='Ground'
 fog.Color={157,185,216}; fog.Height=1; fog.Thickness=4; fog.Density=0.58
 fog.Radius=230; fog.CloudSize=34; fog.FarGrowth=0.85; fog.Cells=52; fog.CellsPerUpdate=10
 fog.SurfaceHeightLimit=24; fog.ScanAbove=12; fog.Patchiness=0.32; fog.Speed=0.9
 fog.NearClearance=0.45; fog.Layers=2; fog.UpperIntensity=0.45
 return self:replace(c,'Blue Hour · Мокрый город','Мокрые улицы, блики тёплых ламп и низкая синяя дымка.')
end
function app:applyScene(name)
 local preset=Presets.find(name)
 if not preset then return end
 self:snapshot()
 local c=Schema.clone(self.current)
 self.hdrActive=false; c.hdr=Schema.defaults().hdr
 for _,id in ipairs(sceneGroups) do c[id]=Schema.clone(preset.config[id]) end
 carryStyle(c,self.current)
 local selected=self.current.sky.KeepOnPreset and self.current.sky or self.config.skies[name]
 c.sky=Presets.skyFor(preset,selected)
 self.current=c; self.name='Custom'; self.description=''
 for _,id in ipairs(sceneGroups) do self:activate(id) end
end
function app:compareShadows()
 self:cancelLampTest()
 if not self.enabled or not self.current.shadows.GradeShadows then
  return false,'Сначала включи заполнение теней или примени HDR Contrast'
 end
 self.shadowCompareOriginal=not self.shadowCompareOriginal
 local runtime=self:effective()
 self.scene:apply(runtime,'shadows',true)
 self.timeline:configure(runtime,'shadows')
 return true,self.shadowCompareOriginal and 'A · коррекция теней выключена для сравнения' or 'B · коррекция теней включена'
end
function app:cancelLampTest()
 if not self.frameMeasurement or not self.frameMeasurement.lamp then return end
 self.frameMeasurement=nil
 self.lampResult='Замер прерван. Для сравнения сохрани ракурс и настройки.'
 self.ui:status(self.lampResult)
end
function app:measureLamps()
 if self.frameMeasurement then return false,'Замер уже идёт' end
 local camera=services.Workspace.CurrentCamera
 if not camera or not self.enabled or self.scene:styleName()~='Realistic' or not services.Lighting.GlobalShadows then
  return false,'Сначала включи тени ламп · Realistic'
 end
 if not self.current.shadows.CullLampShadows then return false,'Включи «Тени ламп только в зоне обзора»' end
 if self.scene.visibility.count==0 then return false,'Нет подходящих стационарных ламп для сравнения' end
 if self.scene.queue[self.scene.head] or self.scene.urgent[self.scene.urgentHead] then return false,'Дождись окончания обработки карты' end
 self.frameMeasurement={lamp=true,elapsed=0,warmup=1,samples={},camera=camera,frame=camera.CFrame,fov=camera.FieldOfView}
 self.scene.visibility:update(nil)
 self.lampResult='A · все тени. Не двигай камеру 12 секунд.'
 return true,self.lampResult
end
function app:measureFrames()
 if self.frameMeasurement then return false,'Замер уже идёт' end
 self.frameMeasurement={elapsed=0,samples={},name=self.enabled and self.name or 'Original'}
 return true,'Замер 10 секунд. Для сравнения сохрани ракурс и настройки.'
end
function app:recordFrame(dt)
 local measurement=self.frameMeasurement
 if not measurement then return end
 if measurement.lamp then
  local camera=services.Workspace.CurrentCamera
  if camera~=measurement.camera or camera.FieldOfView~=measurement.fov
   or (camera.CFrame.Position-measurement.frame.Position).Magnitude>1
   or camera.CFrame.LookVector:Dot(measurement.frame.LookVector)<0.999
   or self.scene:styleName()~='Realistic' or self.blocked.LampVisibility
   or self.scene.visibility.count==0 or not services.Lighting.GlobalShadows then
   self:cancelLampTest(); return
  end
  if measurement.warmup>0 then measurement.warmup=measurement.warmup-dt; return end
 end
 measurement.elapsed=measurement.elapsed+dt
 local samples=measurement.samples
 samples[#samples+1]=dt
 if measurement.elapsed<(measurement.lamp and 5 or 10) then return end
 table.sort(samples)
 if measurement.lamp then
  local result=string.format('%.1f FPS · p95 %.1f мс',#samples/measurement.elapsed,1000*samples[math.ceil(#samples*0.95)])
  if not measurement.baseline then
   measurement.baseline=result; measurement.elapsed=0; measurement.warmup=1; measurement.samples={}
   self.lampResult='B · оптимизация включена. Ещё 6 секунд.'
  else
   self.lampResult='Все лампы · '..measurement.baseline..'\nС оптимизацией · '..result
   self.frameMeasurement=nil
  end
  self.ui:status(self.lampResult)
  return
 end
 self.lastFrameMeasurement=string.format('%s · %.1f FPS · p95 %.1f мс · %d кадров',measurement.name,#samples/measurement.elapsed,1000*samples[math.ceil(#samples*0.95)],#samples)
 self.frameMeasurement=nil
 self.ui:status(self.lastFrameMeasurement)
end
function app:diagnostics() return Diagnostics.report(self) end
function app:reset(category) self:merge(category,Schema.defaults()[category]) end
function app:disable()
 self:cancelLampTest()
 self.enabled=false; self.hdrActive=false; self.shadowCompareOriginal=false; self.timeActive=false; self.dynamicActive=false; self.spatialActive=false; self.emissionActive=false; self.raysActive=false; self.projection:clear(); self.rays:clear(); self.emission:clear(); self.spatial:clear(); self.cinematic:clear(); self.scene:stop(); self.ui:syncHDR(); self.dirty=true
end
function app:toggle() if self.enabled then self:disable() else self:activate() end end
function app:undo()
 local previousState=table.remove(self.history)
 if not previousState then self.ui:status('История пуста'); return end
 self.current=previousState.config; self.name=previousState.name; self.description=previousState.description
 if previousState.enabled then self:activate() else self:disable() end
end
function app:persist(report,idle)
 local ok,message
 if self.current.settings.FileStorage then
  local ui=self.ui:uiState()
  local saved=self.savedUI
  if idle and (not storageWrite or (not self.dirty and saved and ui.x==saved.x and ui.y==saved.y and ui.w==saved.w and ui.h==saved.h)) then return true end
  ok,message=self.config:save(storageWrite,self.current,ui)
  if ok then self.savedUI=ui; self.dirty=false end
 else ok=false; message='Файловое сохранение выключено; используй экспорт JSON' end
 if report then self.ui:status(message) end
 return ok
end
function app:quit()
 if self.dead then return end
 self:persist(); self.dead=true
 if self.heartbeat then self.heartbeat:Disconnect(); self.heartbeat=nil end
 services.RunService:UnbindFromRenderStep('VES_CameraEffects')
 self.projection:clear(); self.rays:clear(); self.emission:destroy(); self.spatial:clear(); self.cinematic:clear(); self.scene:destroy(); self.ui:destroy()
end
local ok,err=pcall(function() app.ui=UI.new(app) end)
if not ok then
 app.projection:clear(); app.rays:clear(); app.emission:destroy(); app.spatial:clear(); app.cinematic:clear(); app.scene:destroy()
 local partial=playerGui:FindFirstChild('VXNQR_VisualStudio'); if partial then partial:Destroy() end
 error('Visual Studio UI: '..tostring(err))
end
local shutdown=Instance.new('BindableFunction'); shutdown.Name='Shutdown'; shutdown.OnInvoke=function() app:quit(); return true end; shutdown.Parent=app.ui.gui
app:activate()
services.RunService:BindToRenderStep('VES_CameraEffects',Enum.RenderPriority.Camera.Value+1,function(dt)
 if app.dead then return end
 local visibility=app.scene.visibility
 local measuring=app.frameMeasurement
 if visibility.count>0 and not app.blocked.LampVisibility and not (measuring and measuring.lamp and not measuring.baseline) then
  local success,reason=pcall(visibility.update,visibility,services.Workspace.CurrentCamera)
  if not success then
   app.blocked.LampVisibility=true; app.faults.LampVisibility=tostring(reason)
   visibility:clear(true)
  end
 end
 if app.blocked.MotionBlur or not app.scene.blurConfig or not app.scene.blurConfig.MotionBlur then return end
 local good,why=pcall(app.scene.stepMotion,app.scene,dt)
 if not good then app.blocked.MotionBlur=true; app.faults.MotionBlur=tostring(why) end
end)
local frames,elapsed,saveElapsed=0,0,0
local mixedGroups={'lighting','atmosphere','clouds','fog','grading','post','water','sky'}
local function advanceTimeline(timeline,dt)
 local frame=timeline:step(dt)
 if frame then
  for _,id in ipairs(mixedGroups) do
   if id~='lighting' or app.current.dynamics.Lighting then app.scene:apply(frame,id) end
  end
  app.spatial:apply(frame)
 end
 if timeline.config.timeline.Enabled then app.scene:write('timeCycle',services.Lighting,'ClockTime',timeline.clock) end
end
local function run(name,object,fn,dt,cleanup,owner)
 if app.blocked[name] then return end
 local good,why=pcall(fn,object,dt)
 if not good then
  app.faults[name]=tostring(why); app.blocked[name]=true
  if cleanup then pcall(cleanup,owner or object) end
  app.ui:status(name..': '..tostring(why)); warn('Visual Studio '..name..': '..tostring(why))
 end
end
app.heartbeat=services.RunService.Heartbeat:Connect(function(dt)
 if app.dead then return end
 if app.enabled then run('Scene',app.scene,Scene.step,dt,app.disable,app) end
 if app.enabled then
  if app.spatial.active then run('Spatial',app.spatial,Spatial.step,dt,Spatial.clear) end
  if app.cinematic.config then run('Cinematic',app.cinematic,Cinematic.step,dt,Cinematic.clear) end
  if app.emission.config.Enabled or #app.emission.pool>0 then run('Emission',app.emission,Emission.step,dt,Emission.clear) end
  local rays=app.rays.config
  if rays.Sun or rays.Moon or rays.Lights or #app.rays.pool>0 then run('Rays',app.rays,Rays.step,dt,Rays.clear) end
  if app.current.shadows.Projected then run('Projection',app.projection,Projection.step,dt,Projection.clear) end
  local timeline=app.timeline.config
  if timeline.timeline.Enabled or timeline.dynamics.Enabled then run('Timeline',app.timeline,advanceTimeline,dt) end
 end
 run('UI',app.ui,UI.step,dt)
 if app.frameMeasurement then app:recordFrame(dt) end
 frames=frames+1; elapsed=elapsed+dt; saveElapsed=saveElapsed+dt
 if elapsed>=1 then
  local effectCount=0
  for o in pairs(app.scene.created) do if o:IsA('PostEffect') and o.Enabled then effectCount=effectCount+1 end end
  local message=string.format('%s · %.0f FPS · %.1f мс · эффекты %d · частицы ≲ %d',app.enabled and app.name or 'Original',frames/elapsed,1000*elapsed/frames,effectCount,app.spatial.estimated)
  app.ui:metrics(message); frames=0; elapsed=0
 end
 if saveElapsed>=10 and not app.gesture and not app.ui.drag then app:persist(false,true); saveElapsed=0 end
end)
return app
