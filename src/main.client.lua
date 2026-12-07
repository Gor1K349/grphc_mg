-- Visual Enhancement Studio: client entry point, no remote-code dependencies.
local Schema=require(script.Parent.Schema)
local Presets=require(script.Parent.Presets)
local Config=require(script.Parent.Config)
local Scene=require(script.Parent.Scene)
local Spatial=require(script.Parent.Spatial)
local UI=require(script.Parent.UI)
local services={}
for _,name in ipairs({'Players','Lighting','Workspace','RunService','UserInputService','TweenService','HttpService'}) do services[name]=game:GetService(name) end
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
local app={services=services,config=Config.new(services.HttpService),current=Schema.defaults(),history={},enabled=false,dead=false,name='Custom',description='',gesture=false,dirty=false}
-- Optional executor file helpers only; no filesystem access is required to run.
local storageRead=type(readfile)=='function' and readfile or nil
local storageWrite=type(writefile)=='function' and writefile or nil
app.config:load(storageRead)
app.current=app.config.last or Schema.clone(Presets.art[7].config)
app.scene=Scene.new(services)
app.spatial=Spatial.new(services,app.scene.folder)
function app:snapshot()
 if self.gesture then return end
 self.history[#self.history+1]={config=Schema.clone(self.current),name=self.name,description=self.description,enabled=self.enabled}
 if #self.history>32 then table.remove(self.history,1) end
end
function app:beginGesture() self:snapshot(); self.gesture=true end
function app:endGesture() self.gesture=false end
function app:activate(category)
 local wasEnabled=self.enabled; self.enabled=true
 self.scene:apply(self.current,wasEnabled and category or nil)
 if not wasEnabled or not category or category=='fog' or category=='weather' or category=='performance' then self.spatial:apply(self.current) end
 self.dirty=true
end
function app:edit(group,key,value)
 local nextConfig=Schema.clone(self.current); nextConfig[group][key]=value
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
 if self.enabled or (group~='settings' and group~='performance') then self:activate(group) else self.dirty=true end
 return true
end
function app:replace(config,name,description)
 local clean,err=Schema.validate(config); if not clean then self.ui:status(err); return false end
 self:snapshot(); self.current=clean; self.name=name or 'Custom'; self.description=description or ''; self:activate(); return true
end
function app:merge(group,values)
 local copy=Schema.clone(self.current); copy[group]=Schema.clone(values); return self:replace(copy,'Custom')
end
function app:applyDocument(doc,category)
 if category then self:merge(category,doc.config[category]) else self:replace(doc.config,doc.name,doc.description) end
end
function app:art(name)
 for _,p in ipairs(Presets.art) do if p.name==name then
  local c=Schema.clone(p.config)
  c.sky=Schema.clone(self.current.sky); c.settings=Schema.clone(self.current.settings); c.performance=Schema.clone(self.current.performance)
  self:replace(c,p.name,p.description); return
 end end
end
function app:reset(category) self:merge(category,Schema.defaults()[category]) end
function app:disable()
 self.enabled=false; self.spatial:clear(); self.scene:stop(); self.dirty=true
end
function app:toggle() if self.enabled then self:disable() else self:activate() end end
function app:undo()
 local previousState=table.remove(self.history)
 if not previousState then self.ui:status('История пуста'); return end
 self.current=previousState.config; self.name=previousState.name; self.description=previousState.description
 if previousState.enabled then self:activate() else self:disable() end
end
function app:persist(report)
 local ok,message
 if self.current.settings.FileStorage then ok,message=self.config:save(storageWrite,self.current,self.ui:uiState()) else ok=false; message='Файловое сохранение выключено; используй экспорт JSON' end
 self.dirty=false
 if report then self.ui:status(message) end
 return ok
end
function app:quit()
 if self.dead then return end
 self:persist(); self.dead=true
 if self.heartbeat then self.heartbeat:Disconnect(); self.heartbeat=nil end
 self.spatial:clear(); self.scene:destroy(); self.ui:destroy()
end
local ok,err=pcall(function() app.ui=UI.new(app) end)
if not ok then
 app.spatial:clear(); app.scene:destroy()
 local partial=playerGui:FindFirstChild('VXNQR_VisualStudio'); if partial then partial:Destroy() end
 error('Visual Studio UI: '..tostring(err))
end
local shutdown=Instance.new('BindableFunction'); shutdown.Name='Shutdown'; shutdown.OnInvoke=function() app:quit(); return true end; shutdown.Parent=app.ui.gui
app:activate()
local frames,elapsed,saveElapsed=0,0,0
app.heartbeat=services.RunService.Heartbeat:Connect(function(dt)
 if app.dead then return end
 local good,why=pcall(function()
  app.scene:step(dt); app.spatial:step(dt); app.ui:step(dt)
 end)
 if not good then
  app:disable(); app.ui:status('Эффекты остановлены после ошибки: '..tostring(why)); warn('Visual Studio: '..tostring(why))
 end
 frames=frames+1; elapsed=elapsed+dt; saveElapsed=saveElapsed+dt
 if elapsed>=1 then
  local effectCount=0
  for o in pairs(app.scene.created) do if o:IsA('PostEffect') and o.Enabled then effectCount=effectCount+1 end end
  local message=string.format('%s · %.0f FPS · %.1f мс · эффекты %d · частицы ≲ %d',app.enabled and app.name or 'Original',frames/elapsed,1000*elapsed/frames,effectCount,app.spatial.estimated)
  app.ui:metrics(message); frames=0; elapsed=0
 end
 if saveElapsed>=10 and not app.gesture and not app.ui.drag then app:persist(); saveElapsed=0 end
end)
return app
