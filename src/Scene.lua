local Schema=require(script.Parent.Schema)
local State=require(script.Parent.State)
local Lamp=require(script.Parent.Lamp)
local Horizon=require(script.Parent.Horizon)
local Scene={}; Scene.__index=Scene
local function rgb(v) return Color3.fromRGB(v[1],v[2],v[3]) end
local function kelvin(k)
 if k==6500 then return Color3.new(1,1,1) end
 local t=k/100
 local r=t<=66 and 255 or 329.698727446*((t-60)^-0.1332047592)
 local g=t<=66 and 99.4708025861*math.log(t)-161.1195681661 or 288.1221695283*((t-60)^-0.0755148492)
 local b=t>=66 and 255 or (t<=19 and 0 or 138.5177312231*math.log(t-10)-305.0447927307)
 return Color3.fromRGB(math.clamp(r,0,255),math.clamp(g,0,255),math.clamp(b,0,255))
end
local function multiply(a,b) return Color3.new(a.R*b.R,a.G*b.G,a.B*b.B) end
local wetMaterials={Asphalt=true,Concrete=true,Cobblestone=true,Slate=true,Marble=true,Granite=true,WoodPlanks=true,Rock=true}
local lightTypes={'PointLight','SpotLight','SurfaceLight'}
function Scene:enqueue(o,wetOnly)
 local pending=self.pending[o]
 if not pending then
  local queue=self.parts[o] and self.queue or self.urgent
  queue[#queue+1]=o
 end
 if not pending or not wetOnly then self.pending[o]=wetOnly and 'wet' or 'all' end
end
function Scene:enqueueSet(index,wetOnly)
 for o in pairs(index) do self:enqueue(o,wetOnly) end
end
function Scene.new(services)
 local self=setmetatable({s=services,state=State.new(),groups={},created={},nodes={},connections={},queue={},pending={},head=1,urgent={},urgentHead=1,index={},parts={},worldEffects={},lightsByType={PointLight={},SpotLight={},SurfaceLight={}},emissiveIndex={},lightIndex={},wetLevel=0,wetBucket=-1,active=false,config=nil,managedLights={}},Scene)
 self.visibility=Lamp.visibility(self)
 self.folder=Instance.new('Folder'); self.folder.Name='VXNQR_VisualStudio_Decor'; self.folder:SetAttribute('VisualStudioOwned',true); self.folder.Parent=services.Workspace
 local function track(o)
  if o:IsDescendantOf(self.folder) then return end
  local container
  if o:IsA('BasePart') then
   container=self.parts; self.emissiveIndex[o]=true
  elseif o:IsA('Light') then
   container=self.lightsByType[o.ClassName]; self.lightIndex[o]=true
  elseif o:IsA('PostEffect') then container=self.worldEffects
  elseif o:IsA('ParticleEmitter') or o:IsA('Beam') or o:IsA('Trail') then self.emissiveIndex[o]=true end
  if container then
   container[o]=true; self.index[o]=true
   if self.active then self:enqueue(o) end
  end
 end
 for _,o in ipairs(services.Workspace:GetDescendants()) do track(o) end
 table.insert(self.connections,services.Workspace.DescendantAdded:Connect(track))
 table.insert(self.connections,services.Workspace.DescendantRemoving:Connect(function(o)
  if not self.index[o] and not self.emissiveIndex[o] and not self.lightIndex[o] and not self.state.records[o] then return end
  self.index[o]=nil; self.parts[o]=nil; self.worldEffects[o]=nil; self.emissiveIndex[o]=nil; self.lightIndex[o]=nil
  local lights=self.lightsByType[o.ClassName]; if lights then lights[o]=nil end
  self.visibility:remove(o,false)
  self.state:releaseObject(o)
  for _,g in pairs(self.groups) do g[o]=nil end
 end))
 table.insert(self.connections,services.Lighting.ChildAdded:Connect(function(o)
  if self.active and not self.created[o] then
   if o:IsA('PostEffect') then self:suppress(o) end
   if o:IsA('Sky') and self.nodes.sky and self.nodes.sky.Parent==self.s.Lighting then self:detach('skyOthers',o) end
   if o:IsA('Atmosphere') and self.fogManaged then self:detach('fog',o) end
  end
 end))
 table.insert(self.connections,services.Workspace:GetPropertyChangedSignal('CurrentCamera'):Connect(function()
  if self.active then self:camera() end
 end))
 return self
end
function Scene:write(group,o,key,value,seconds)
 -- nil is a real value for Parent; use detach() for that case.
 local ok,tracked=self.state:write(o,key,value,seconds)
 if ok and (tracked~=false or (group=='lighting' and key=='ClockTime')) then
  self.groups[group]=self.groups[group] or {}; local g=self.groups[group]
  g[o]=g[o] or {}; g[o][key]=true
 end
 return ok
end
function Scene:detach(group,o)
 -- State uses nil to mean no value, so park originals in a local Folder.
 if not self.park then self.park=Instance.new('Folder'); self.park.Name='VisualStudio_Suspended' end
 return self:write(group,o,'Parent',self.park)
end
function Scene:release(group)
 local g=self.groups[group]; if not g then return end
 self.groups[group]=nil
 for o,fields in pairs(g) do for k in pairs(fields) do self.state:release(o,k) end end
end
function Scene:node(key,class,parent)
 local node=self.nodes[key]
 if node and node.Parent then return node end
 node=parent:FindFirstChildOfClass(class)
 if not node then
  local ok,value=pcall(Instance.new,class)
  if not ok then self.state.unsupported[class]=tostring(value); return nil end
  node=value; node.Name='VES_'..key; node:SetAttribute('VisualStudioOwned',true); self.created[node]=true; node.Parent=parent
 end
 self.nodes[key]=node; return node
end
function Scene:ownedEffect(key,class)
 local node=self.nodes[key]
 if node and node.Parent then return node end
 local ok,o=pcall(Instance.new,class)
 if not ok then self.state.unsupported[class]=tostring(o); return nil end
 o.Name='VES_'..key; o:SetAttribute('VisualStudioOwned',true); self.created[o]=true
 o.Enabled=false; o.Parent=self.s.Lighting; self.nodes[key]=o; return o
end
function Scene:suppress(o)
 if not self.postManaged or self.created[o] or o:GetAttribute('VisualStudioOwned') or not o:IsA('PostEffect') then return end
 local class=o.ClassName; local c=self.config
 local replace=c.settings.ReplacePost
 local clean=c.hdr.Enabled and c.hdr.Clear
 local wanted=(clean and (class=='BloomEffect' or class=='SunRaysEffect' or class=='BlurEffect' or class=='DepthOfFieldEffect')) or
  (class=='ColorCorrectionEffect' and c.grading.Enabled) or
  (class=='ColorGradingEffect' and c.grading.Tonemapping) or
  (class=='BloomEffect' and c.post.Bloom) or (class=='SunRaysEffect' and c.post.SunRays) or
  (class=='DepthOfFieldEffect' and c.post.DOF) or (class=='BlurEffect' and (c.post.Blur or c.post.MotionBlur))
 if replace and wanted then self:write('suppress',o,'Enabled',false) end
end
function Scene:applyFieldOfView()
 local camera=self.s.Workspace.CurrentCamera
 if self.fovCamera~=camera or not self.cameraManaged then
  self:release('camera')
  self.fovCamera=nil
 end
 if self.cameraManaged and camera then
  self.fovCamera=camera
  self:write('camera',camera,'FieldOfView',self.config.camera.FieldOfView)
 end
end
function Scene:camera()
 if self.cameraConnection then self.cameraConnection:Disconnect(); self.cameraConnection=nil end
 local camera=self.s.Workspace.CurrentCamera
 if camera~=self.fovCamera then self:applyFieldOfView() end
 if camera then
  for _,o in ipairs(camera:GetChildren()) do self:suppress(o) end
  self.cameraConnection=camera.ChildAdded:Connect(function(o) if self.active then self:suppress(o) end end)
 end
end
function Scene:world(o,wetOnly)
 if not self.active or not o.Parent then return end
 local c=self.config
 if o:IsA('Light') then
  local managed=self.managedLights[o.ClassName]
  local artificial=self.shadowManaged and c.shadows.Enabled and c.shadows.Artificial
  local cull=artificial and self.nativeCull
  if not cull then self.visibility:remove(o,false) end
  if not managed and not artificial then self.state:release(o,'Shadows'); return end
  local g=c[o.ClassName]
  if g and ((managed and (g.Enabled or c.lightGlobal.Enabled)) or artificial) then
   local id=o.ClassName
   if managed and (g.Enabled or c.lightGlobal.Enabled) then
   local bright=self.state:base(o,'Brightness') or 1
   self:write(id,o,'Brightness',math.max(0,bright*(g.Enabled and g.Brightness or 1)*c.lightGlobal.Brightness))
   local range=self.state:base(o,'Range') or 8
   self:write(id,o,'Range',math.clamp(range*(g.Enabled and g.Range or 1)*c.lightGlobal.Range,0,math.max(60,range)))
   if g.Enabled and g.OverrideColor then self:write(id,o,'Color',multiply(rgb(g.Color),kelvin(g.Temperature))) else self.state:release(o,'Color') end
   if g.Enabled and g.Angle then self:write(id,o,'Angle',g.Angle) end
   else
    for _,key in ipairs({'Brightness','Range','Color','Angle'}) do self.state:release(o,key) end
   end
   if artificial or (managed and g.Enabled) then
    local entry=self.visibility.entries[o]
    if not entry or not entry.off then self:write('lampShadows',o,'Shadows',artificial or g.Shadows) end
    if cull then self.visibility:track(o) end
   else self.state:release(o,'Shadows') end
  else self.state:releaseObject(o) end
 elseif o:IsA('BasePart') and o~=self.s.Workspace.Terrain then
  local shadow=c.shadows
  local casters=not wetOnly and self.shadowManaged and shadow.Enabled and (shadow.Characters or shadow.Environment)
  local oldReflection=self.groups.reflection
  local oldColor=self.groups.surfaceColor
  local surfaces=(self.reflectionManaged and c.reflection.Enabled) or (self.environmentManaged and c.environment.Enabled) or (oldReflection and oldReflection[o]) or (oldColor and oldColor[o])
  local material=surfaces and o.Material.Name
  if wetOnly and not wetMaterials[material] then
   if not (oldReflection and oldReflection[o]) and not (oldColor and oldColor[o]) then return end
  end
  if not surfaces then
   if not casters then return end
   -- Neither ancestor classification nor a property signal is needed in the common case.
   if shadow.Characters and shadow.Environment then
    if not o.CastShadow then self:write('cast',o,'CastShadow',true) end
    return
   end
   if o.CastShadow and not (self.groups.cast and self.groups.cast[o]) then return end
  end
  local model=o:FindFirstAncestorOfClass('Model'); local character=false
  while model do
   if model:FindFirstChildOfClass('Humanoid') then character=true; break end
   model=model:FindFirstAncestorOfClass('Model')
  end
  local enable=self.shadowManaged and c.shadows.Enabled and ((character and c.shadows.Characters) or (not character and c.shadows.Environment))
  if not wetOnly and self.shadowManaged then if enable then self:write('cast',o,'CastShadow',true) else self.state:release(o,'CastShadow') end end
  if character or not surfaces then return end
  local mat=material
  local selected=(c.reflection.Metal and (mat=='Metal' or mat=='DiamondPlate' or mat=='CorrodedMetal')) or
   (c.reflection.Stone and (mat=='Marble' or mat=='Granite' or mat=='Slate' or mat=='Cobblestone')) or
   (c.reflection.Gloss and (mat=='SmoothPlastic' or mat=='Concrete' or mat=='Asphalt'))
  local wet=self.reflectionManaged and c.reflection.Enabled and (c.reflection.AutoWet and self.wetLevel or (c.reflection.Wet and c.reflection.WetAmount or 0)) or 0
  local wettable=wetMaterials[mat]
  local reflect=self.reflectionManaged and c.reflection.Enabled and selected and c.reflection.Reflectance or (self.state:base(o,'Reflectance') or 0)
  if wettable and wet>0 then reflect=reflect+(math.max(reflect,c.reflection.WetReflectance)-reflect)*wet end
  if (self.reflectionManaged and c.reflection.Enabled and selected) or (wettable and wet>0) then self:write('reflection',o,'Reflectance',reflect) else self.state:release(o,'Reflectance') end
  if (self.environmentManaged and c.environment.Enabled) or (wettable and wet>0) then
   local color=self.state:base(o,'Color'); local target=color
   if self.environmentManaged and c.environment.Enabled and c.environment.Vegetation and (mat=='Grass' or mat=='LeafyGrass') then target=target:Lerp(rgb(c.environment.VegetationColor),c.environment.VegetationBlend) end
   if self.environmentManaged and c.environment.Enabled and c.environment.Frost and (mat=='Grass' or mat=='LeafyGrass' or mat=='Wood' or mat=='Rock' or mat=='Slate') then target=target:Lerp(Color3.new(0.9,0.94,1),c.environment.FrostBlend) end
   if wettable and wet>0 then target=target:Lerp(Color3.new(0,0,0),wet*c.reflection.WetDarkening) end
   if target~=color then self:write('surfaceColor',o,'Color',target) else self.state:release(o,'Color') end
  else self.state:release(o,'Color') end
 elseif o:IsA('PostEffect') then self:suppress(o) end
end
function Scene:styleName()
 local ok,name=pcall(function() return self.s.Lighting.LightingStyle.Name end)
 return ok and name or 'Unknown'
end
function Scene:syncStyle(sh)
 local wanted=sh.Enabled and sh.RequestRealistic
 if self.styleRequested==wanted then return end
 self.styleRequested=wanted
 self.styleError=nil
 self.state.unsupported['Lighting.LightingStyle']=nil
 if not wanted then self:release('requestedStyle'); return end
 local lighting=self.s.Lighting
 if self:styleName()=='Realistic' then return end
 -- One public property write per opt-in. A denied or ignored request must never become a retry loop.
 local ok,changed=pcall(function()
  assert(lighting.LightingStyle~=nil,'LightingStyle unavailable')
  return self:write('requestedStyle',lighting,'LightingStyle',Enum.LightingStyle.Realistic)
 end)
 if not ok or not changed or self:styleName()~='Realistic' then
  self.styleError=not ok and tostring(changed) or self.state.unsupported['Lighting.LightingStyle'] or 'LightingStyle unchanged'
  self:release('requestedStyle')
  self.state:release(lighting,'LightingStyle')
 end
end
function Scene:applySoftContrast(sh,sec)
 local active=false
 if sh.GradeShadows and sh.SoftContrast then
  local ok,style=pcall(function() return self.s.Lighting.LightingStyle end)
  active=ok and style==Enum.LightingStyle.Soft
 end
 local effect=active and self:ownedEffect('shadowContrast','ColorCorrectionEffect') or self.nodes.shadowContrast
 if not effect then return end
 if not active then
  self:release('shadowContrast')
  effect.Enabled=false
  return
 end
 self:write('shadowContrast',effect,'Enabled',true)
 self:write('shadowContrast',effect,'Contrast',sh.Depth*0.17+sh.Darkness*0.28+sh.Contrast*0.48,sec)
 self:write('shadowContrast',effect,'Brightness',sh.OutdoorLift*0.12-sh.Darkness*0.17,sec)
 self:write('shadowContrast',effect,'Saturation',(sh.Saturation-1)*0.20,sec)
end
function Scene:composeAmbient(c,sec)
 local L=self.s.Lighting; local sh=c.shadows
 self:applySoftContrast(sh,sec)
 local lighting=self.lightingManaged and c.lighting.Enabled
 if not lighting and not sh.GradeShadows then self:release('ambientComposite'); return end
 local ambient=lighting and rgb(c.lighting.Ambient) or self.state:base(L,'Ambient')
 local outdoor=lighting and rgb(c.lighting.OutdoorAmbient) or self.state:base(L,'OutdoorAmbient')
 local diffuse=lighting and c.lighting.EnvironmentDiffuseScale or self.state:base(L,'EnvironmentDiffuseScale')
 if sh.GradeShadows then
  ambient=multiply(ambient,Color3.new(1,1,1):Lerp(rgb(sh.Tint),sh.TintStrength))
  ambient=ambient:Lerp(Color3.new(0,0,0),sh.Darkness)
  local lum=ambient.R*0.2126+ambient.G*0.7152+ambient.B*0.0722
  local outer=outdoor.R*0.2126+outdoor.G*0.7152+outdoor.B*0.0722
  local ratio=1-sh.Contrast*(0.25+0.5*math.max(0,outer-lum))
  if sh.Saturation==1 then
   ambient=Color3.new(ambient.R*ratio,ambient.G*ratio,ambient.B*ratio)
  else
   local function channel(value)
    return math.clamp((lum+(value-lum)*sh.Saturation)*ratio,0,1)
   end
   ambient=Color3.new(channel(ambient.R),channel(ambient.G),channel(ambient.B))
  end
  if sh.OutdoorLift>0 then outdoor=outdoor:Lerp(Color3.new(1,1,1),sh.OutdoorLift) end
  diffuse=diffuse*(1-sh.Depth)
 end
 self:write('ambientComposite',L,'Ambient',ambient,sec)
 self:write('ambientComposite',L,'OutdoorAmbient',outdoor,sec)
 self:write('ambientComposite',L,'EnvironmentDiffuseScale',diffuse,sec)
end
function Scene:composeSpecular(c,sec)
 if c.reflection.Enabled then self:write('specularComposite',self.s.Lighting,'EnvironmentSpecularScale',c.reflection.Specular,sec)
 elseif self.lightingManaged and c.lighting.Enabled then self:write('specularComposite',self.s.Lighting,'EnvironmentSpecularScale',c.lighting.EnvironmentSpecularScale,sec)
 else self:release('specularComposite') end
end
local skyFaces={'Bk','Dn','Ft','Lf','Rt','Up'}
local defaultFaces={}
for i,face in ipairs(skyFaces) do defaultFaces[i]='rbxasset://textures/sky/sky512_'..string.lower(face)..'.tex' end
function Scene:skyTextures(v)
 local requested={}
 local assets,seen={},{}
 for i,face in ipairs(skyFaces) do
  local key='Skybox'..face
  local uri=v.UseOriginalTextures and self.skyOriginal and self.skyOriginal[key] or Schema.asset(v[key])
  if not uri or uri=='' then uri=defaultFaces[i] end
  requested[i]=uri
  if uri:match('^rbxassetid://') and not seen[uri] then assets[#assets+1]=uri; seen[uri]=true end
 end
 local signature=table.concat(requested,'|')
 local job=self.skySelection
 if not job or job.signature~=signature then
  job={signature=signature,state='ready',faces=requested,elapsed=0}
  self.skySelection=job
  if #assets>0 and not (v.UseOriginalTextures and self.skyOriginal) then
   job.state='loading'
   task.spawn(function()
    local good,failed=pcall(function()
     local provider=self.s.ContentProvider
     provider:PreloadAsync(assets)
     local missing={}
     for _,uri in ipairs(assets) do
      if provider:GetAssetFetchStatus(uri)~=Enum.AssetFetchStatus.Success then missing[#missing+1]=uri end
     end
     return missing
    end)
    if self.skySelection~=job or job.state~='loading' then return end
    job.failed=good and failed or assets
    job.state=#job.failed==0 and 'ready' or 'fallback'
    job.refresh=true
   end)
  end
 end
 if job.state=='ready' then self.skyAppliedFaces=job.faces
 elseif job.state=='fallback' then self.skyAppliedFaces=defaultFaces end
 return self.skyAppliedFaces or defaultFaces
end
function Scene:clearHorizon()
 Horizon.release(self.horizon)
 self.horizon=nil
end
function Scene:applySky(v,sec)
 local L=self.s.Lighting
 if not v.Enabled then
  self:clearHorizon()
  self:release('sky'); self:release('skyOthers')
  local own=self.nodes.sky; if own and self.created[own] then own:Destroy(); self.created[own]=nil end
  self.nodes.sky=nil; self.skyOriginal=nil; self.skySelection=nil; self.skyAppliedFaces=nil; return
 end
 local o=self.nodes.sky
 if not o or o.Parent~=L then
  self:clearHorizon()
  if o then self:release('sky'); self.created[o]=nil; o:Destroy() end
  self.skyOriginal=L:FindFirstChildOfClass('Sky') or self.skyOriginal
  o=Instance.new('Sky'); o.Name='VES_Sky'; o:SetAttribute('VisualStudioOwned',true); self.created[o]=true
  self.nodes.sky=o
 end
 for _,other in ipairs(L:GetChildren()) do if other:IsA('Sky') and other~=o then self:detach('skyOthers',other) end end
 local name=not v.UseOriginalTextures and v.Horizon or 'Off'
 local quality=self.config.performance.Profile
 local old=self.horizon
 if old and (old.name~=name or old.quality~=quality) then self:clearHorizon() end
 if name~='Off' and not self.horizon then self.horizon=Horizon.start(name,quality) end
 -- Content and URI fields are aliases on our own temporary Sky.
 if self.horizon then self.skySelection=nil; self.skyAppliedFaces=nil end
 if not self.horizon or self.horizon.state~='ready' then
  local textures=self.horizon and defaultFaces or self:skyTextures(v)
  for i,face in ipairs(skyFaces) do
   local key='Skybox'..face
   if old~=self.horizon or o[key]~=textures[i] then o[key]=textures[i] end
  end
 end
 self.appliedSkyConfig=v
 for _,key in ipairs({'CelestialBodiesShown','SunAngularSize','MoonAngularSize','StarCount'}) do
  local x=v[key]; if key=='SunAngularSize' and not v.Sun then x=0 end; if key=='MoonAngularSize' and not v.Moon then x=0 end
  self:write('sky',o,key,x)
 end
 self:write('sky',o,'SkyboxOrientation',Vector3.new(0,v.Yaw,0),sec)
 for _,key in ipairs({'SunTextureId','MoonTextureId'}) do if v[key]~='' then self:write('sky',o,key,Schema.asset(v[key])) else self.state:release(o,key) end end
 o.Parent=L
end
function Scene:refreshWorld()
 if self.head<=#self.queue then self.refreshRequested=true; return end
 self:enqueueSet(self.parts,true)
end
function Scene:apply(c,category,immediate)
 local old=self.config
 local oldShadows=old and old.shadows
 local s=c.shadows
 local hadShadows,oldCull=self.shadowManaged,self.nativeCull
 local recalculateCasters=not self.shadowManaged or not oldShadows
  or oldShadows.Enabled~=s.Enabled
  or oldShadows.Characters~=s.Characters or oldShadows.Environment~=s.Environment
 self.config=c; self.active=true
 local L=self.s.Lighting; local T=self.s.Workspace.Terrain
 local sec=not immediate and c.settings.Smooth and c.settings.Transition or 0
 local function wants(id) return not category or category==id end
 if category=='hdr' then
  if self.lightingManaged and c.lighting.Enabled then
   self:write('lighting',L,'Brightness',c.lighting.Brightness)
   self:write('lighting',L,'ExposureCompensation',c.lighting.ExposureCompensation)
   if self.adapt then self.adapt.offset=0; self.adapt.last=L.ExposureCompensation end
   self:composeSpecular(c,0)
  end
  local atmosphere=self.nodes.atmosphere
  if c.atmosphere.Enabled and not self.fogManaged and atmosphere and atmosphere.Parent==L then
   self:write('atmosphere',atmosphere,'Glare',c.atmosphere.Glare)
  end
 end
 if wants('lighting') then self.lightingManaged=c.lighting.Enabled end
 if wants('camera') then self.cameraManaged=c.camera.Enabled; self:applyFieldOfView() end
 if wants('shadows') then
  self.shadowManaged=true; self:syncStyle(s)
  self.nativeCull=s.Enabled and s.Artificial and s.CullLampShadows and self:styleName()=='Realistic'
 end
 if wants('reflection') then self.reflectionManaged=true end
 if wants('environment') then self.environmentManaged=true end
 for _,id in ipairs(lightTypes) do if wants(id) or wants('lightGlobal') then self.managedLights[id]=true end end
 if wants('lighting') then
  local v=c.lighting
  self.adapt=nil
  if v.Enabled and v.AdaptExposure and not c.dynamics.Enabled and v.InteriorLift>0 then
   self.adapt={wait=sec,timer=0,target=0,offset=0,params=RaycastParams.new()}
   self.adapt.params.FilterType=Enum.RaycastFilterType.Exclude
   self.adapt.params.IgnoreWater=true
  end
  if v.Enabled then
   for _,key in ipairs({'ClockTime','Brightness','ExposureCompensation','ColorShift_Top','ColorShift_Bottom','GeographicLatitude'}) do
    local x=v[key]; if type(x)=='table' then x=rgb(x) end
    if key=='ColorShift_Top' then x=multiply(x,kelvin(v.Temperature)) end
    if key~='ClockTime' or not c.timeline.Enabled then self:write('lighting',L,key,x,sec) end
   end
   if self.adapt then self.adapt.last=L.ExposureCompensation end
  else self:release('lighting') end
 end
 if wants('lighting') or wants('shadows') then self:composeAmbient(c,sec) end
 if wants('lighting') or wants('reflection') then self:composeSpecular(c,sec) end
 if wants('shadows') then
  if c.shadows.Enabled then self:write('shadows',L,'GlobalShadows',c.shadows.GlobalShadows); self:write('shadows',L,'ShadowSoftness',c.shadows.ShadowSoftness,sec)
  else self:release('shadows'); self:release('cast') end
  if not c.shadows.Enabled or (not c.shadows.Characters and not c.shadows.Environment) then self:release('cast') end
  if not s.Enabled or not s.Artificial then
   self.visibility:clear(false); self:release('lampShadows')
  elseif not self.nativeCull then self.visibility:clear(true) end
 end
 if wants('atmosphere') or wants('fog') then
  self.fogManaged=c.fog.DistanceEnabled
  local v=c.atmosphere
  if not c.fog.DistanceEnabled then self:release('fog') end
  if c.fog.DistanceEnabled then
   self:release('atmosphere')
   for _,o in ipairs(L:GetChildren()) do if o:IsA('Atmosphere') then self:detach('fog',o) end end
   self:write('fog',L,'FogStart',c.fog.FogStart,sec); self:write('fog',L,'FogEnd',c.fog.FogEnd,sec); self:write('fog',L,'FogColor',rgb(c.fog.Color),sec)
  elseif v.Enabled then
   local o=self:node('atmosphere','Atmosphere',L)
   if o then for _,key in ipairs({'Density','Offset','Color','Decay','Glare','Haze'}) do local x=v[key]; self:write('atmosphere',o,key,type(x)=='table' and rgb(x) or x,sec) end end
  else
   self:release('atmosphere')
   local o=self.nodes.atmosphere
   if o and self.created[o] then o:Destroy(); self.created[o]=nil; self.nodes.atmosphere=nil end
  end
 end
 if wants('sky') or (category=='performance' and self.horizon) then self:applySky(c.sky,sec) end
 if wants('clouds') then
  local v=c.clouds
  if v.Enabled then
   local o=self:node('clouds','Clouds',T)
   if o then self:write('clouds',o,'Enabled',v.Visible); self:write('clouds',o,'Cover',v.Cover,sec); self:write('clouds',o,'Density',v.Density,sec); self:write('clouds',o,'Color',rgb(v.Color),sec) end
  else self:release('clouds'); local o=self.nodes.clouds; if o and self.created[o] then o:Destroy(); self.created[o]=nil; self.nodes.clouds=nil end end
 end
 if category=='hdr' or wants('grading') or wants('post') then
  self.postManaged=true
  local v=c.grading; local p=c.post
  local hadFocus=self.focusConfig~=nil
  self.focusConfig=p.DOF and p.AutoFocus and p or nil
  if not self.focusConfig then self.focusTarget=nil; self.focusCamera=nil; self.focusAcc=0 end
  local defs={
   {'grade','ColorCorrectionEffect',v.Enabled,{Brightness=v.Brightness*v.Intensity,Contrast=v.Contrast*v.Intensity,Saturation=v.Saturation*v.Intensity,TintColor=Color3.new(1,1,1):Lerp(multiply(rgb(v.TintColor),kelvin(v.Temperature)),v.Intensity)}},
   {'bloom','BloomEffect',p.Bloom,{Intensity=p.BloomIntensity,Size=p.BloomSize,Threshold=p.BloomThreshold}},
   {'rays','SunRaysEffect',p.SunRays,{Intensity=p.SunIntensity,Spread=p.SunSpread}},
   {'dof','DepthOfFieldEffect',p.DOF,{InFocusRadius=p.InFocusRadius,NearIntensity=p.NearIntensity,FarIntensity=p.FarIntensity}},
  }
  for _,d in ipairs(defs) do local o=self:ownedEffect(d[1],d[2]); if o then self:write('post',o,'Enabled',d[3]); for key,x in pairs(d[4]) do self:write('post',o,key,x,sec) end end end
  local dof=self.nodes.dof
  if dof then
   if self.focusConfig then
    if not hadFocus then
     local distance=dof.FocusDistance
     self.state:release(dof,'FocusDistance'); dof.FocusDistance=distance
    end
   else self:write('post',dof,'FocusDistance',p.FocusDistance,sec) end
  end
  local blur=self:ownedEffect('blur','BlurEffect')
  self.blurConfig=p
  if blur and not p.MotionBlur then
   blur.Enabled=p.Blur; blur.Size=p.Blur and p.BlurSize or 0
   self.motionCamera=nil; self.motionBlur=0
  end
  if v.Tonemapping then
   local o=self:ownedEffect('tonemap','ColorGradingEffect')
   if o then self:write('post',o,'Enabled',true); local ok,value=pcall(function() return Enum.TonemapperPreset[v.TonemapperPreset] end); if ok then self:write('post',o,'TonemapperPreset',value) end end
  elseif self.nodes.tonemap then self:write('post',self.nodes.tonemap,'Enabled',false) end
 end
 if category=='hdr' or wants('grading') or wants('post') or wants('settings') then
  local signature=table.concat({tostring(c.hdr.Enabled and c.hdr.Clear),tostring(c.settings.ReplacePost),tostring(c.grading.Enabled),tostring(c.grading.Tonemapping),tostring(c.post.Bloom),tostring(c.post.SunRays),tostring(c.post.DOF),tostring(c.post.Blur or c.post.MotionBlur)},':')
  if signature~=self.suppressSignature then
   self.suppressSignature=signature; self:release('suppress')
   for _,o in ipairs(L:GetChildren()) do self:suppress(o) end
   self:camera(); self:enqueueSet(self.worldEffects)
  end
 end
 if wants('water') then
  if c.water.Enabled then for _,key in ipairs({'WaterColor','WaterTransparency','WaterReflectance','WaterWaveSize','WaterWaveSpeed'}) do local x=c.water[key]; self:write('water',T,key,type(x)=='table' and rgb(x) or x,sec) end
  else self:release('water') end
 end
 for _,id in ipairs({'PointLight','SpotLight','SurfaceLight','reflection','environment'}) do if wants(id) and not c[id].Enabled then self:release(id) end end
 local artificialChanged=wants('shadows') and (not hadShadows or not oldShadows or oldCull~=self.nativeCull
  or oldShadows.Enabled~=s.Enabled or oldShadows.Artificial~=s.Artificial)
 if (wants('shadows') and recalculateCasters and s.Enabled and (s.Characters or s.Environment)) or
  (wants('reflection') and (c.reflection.Enabled or (old and old.reflection.Enabled))) or
  (wants('environment') and (c.environment.Enabled or (old and old.environment.Enabled))) then
  self:enqueueSet(self.parts)
 end
 for _,id in ipairs(lightTypes) do
  if wants(id) or wants('lightGlobal') or artificialChanged then self:enqueueSet(self.lightsByType[id]) end
 end
end
function Scene:stepMotion(dt)
 local p=self.blurConfig
 local blur=self.nodes.blur
 if not self.active or not p or not p.MotionBlur or not blur then return end
 local camera=self.s.Workspace.CurrentCamera
 local base=p.Blur and p.BlurSize or 0
 if not camera then
  self.motionCamera=nil; self.motionBlur=0
  if blur.Size~=base then blur.Size=base end
  if blur.Enabled~=(base>0) then blur.Enabled=base>0 end
  return
 end
 local frame=camera.CFrame
 local target=0
 if dt>0 and dt<0.25 and self.motionCamera==camera then
  local distance=(frame.Position-self.motionFrame.Position).Magnitude
  if distance<40 then
   local turn=(frame.LookVector-self.motionFrame.LookVector).Magnitude/dt
   local travel=distance/dt
   target=p.MotionBlurStrength*math.clamp((turn-0.12)*5+math.max(0,travel-4)*0.07,0,13)
  end
 else self.motionBlur=0 end
 self.motionCamera=camera; self.motionFrame=frame
 local current=self.motionBlur or 0
 self.motionBlur=current+(target-current)*(1-math.exp(-math.min(dt,0.25)*(target>current and 19 or 13)))
 local size=math.max(base,self.motionBlur)
 if blur.Enabled~=(size>0.08) then blur.Enabled=size>0.08 end
 if blur.Size~=size then blur.Size=size end
end
function Scene:stepFocus(dt)
 local config=self.focusConfig
 local camera=self.s.Workspace.CurrentCamera
 local dof=self.nodes.dof
 if not camera or not dof or not dof.Parent then return end
 if self.focusCamera~=camera then
  self.focusCamera=camera; self.focusTarget=nil; self.focusAcc=0
 end
 self.focusAcc=self.focusAcc+dt
 if not self.focusTarget or self.focusAcc>=0.125 then
  self.focusAcc=0
  if not self.focusParams then
   local params=RaycastParams.new(); params.FilterType=Enum.RaycastFilterType.Exclude
   self.focusParams=params
  end
  local character=self.s.Players.LocalPlayer.Character
  if not self.focusFilterSet or self.focusCharacter~=character then
   self.focusParams.FilterDescendantsInstances=character and {self.folder,character} or {self.folder}
   self.focusFilterSet=true; self.focusCharacter=character
  end
  local frame=camera.CFrame
  local hit=self.s.Workspace:Raycast(frame.Position,frame.LookVector*500,self.focusParams)
  self.focusTarget=hit and math.clamp((hit.Position-frame.Position).Magnitude,1,500) or config.FocusDistance
 end
 local current=dof.FocusDistance
 local difference=self.focusTarget-current
 if difference~=0 then
  if math.abs(difference)<0.02 then dof.FocusDistance=self.focusTarget
  else dof.FocusDistance=current+difference*(1-math.exp(-dt*config.FocusSpeed)) end
 end
end
function Scene:drain(queue,head,limit)
 local count=0
 while count<limit do
  local o=queue[head]; if not o then break end
  local scope=self.pending[o]; self.pending[o]=nil
  queue[head]=false; head=head+1; count=count+1
  if o.Parent and self.index[o] and scope then self:world(o,scope=='wet') end
 end
 if head>1 and queue[head]==nil then return {},1,count end
 return queue,head,count
end
-- Require overhead cover and multiple blocked diagonals to ignore narrow fixtures.
local probes={Vector3.new(0,34,0),Vector3.new(14,19,0),Vector3.new(-14,19,0),Vector3.new(0,19,14),Vector3.new(0,19,-14)}
function Scene:stepExposure(dt)
 local a=self.adapt
 local light=self.s.Lighting
 if self.config.dynamics.Enabled then self.adapt=nil; return end
 if a.wait>0 then
  a.wait=a.wait-dt
  local fields=self.state.records[light]
  local record=fields and fields.ExposureCompensation
  if record and not self.state.tweens[record] and record.last==nil then self.adapt=nil; return end
  if not record and light.ExposureCompensation~=a.last then self.adapt=nil; return end
  a.last=light.ExposureCompensation
  return
 end
 if light.ExposureCompensation~=a.last then self.adapt=nil; return end
 local camera=self.s.Workspace.CurrentCamera
 if not camera then return end
 local v=self.config.lighting
 a.timer=a.timer-dt
 if a.timer<=0 then
  a.timer=0.20
  local character=self.s.Players.LocalPlayer.Character
  if not a.initialized or character~=a.character then
   a.params.FilterDescendantsInstances=character and {self.folder,character} or {self.folder}
   a.character=character; a.initialized=true
  end
  local blocked=0
  for i,ray in ipairs(probes) do
   local hit=self.s.Workspace:Raycast(camera.CFrame.Position,ray,a.params)
   local part=hit and hit.Instance
   if part and (part:IsA('Terrain') or (part:IsA('BasePart') and part.Transparency<0.7)) then
    blocked=blocked+1
   elseif i==1 then break end
  end
  a.target=v.InteriorLift*math.clamp((blocked-2)/3,0,1)
 end
 a.offset=a.offset+(a.target-a.offset)*(1-math.exp(-dt*v.AdaptSpeed))
 if math.abs(a.target-a.offset)<0.002 then a.offset=a.target end
 local nextValue=math.clamp(v.ExposureCompensation+a.offset,-3,3)
 if math.abs(nextValue-a.last)>0.002 or a.offset==a.target and a.settled~=nextValue then
  self:write('lighting',light,'ExposureCompensation',nextValue)
  a.last=light.ExposureCompensation
  a.settled=a.offset==a.target and nextValue or nil
 end
end
function Scene:step(dt)
 self.state:step(dt)
 if not self.active then return end
 if self.adapt then self:stepExposure(dt) end
 if self.focusConfig then self:stepFocus(dt) end
 local horizon=self.horizon
 if horizon and horizon.state=='building' and self.nodes.sky and self.nodes.sky.Parent then
  Horizon.step(horizon,self.nodes.sky)
  if horizon.state=='fallback' then
   for i,face in ipairs(skyFaces) do self.nodes.sky['Skybox'..face]=defaultFaces[i] end
  end
 end
 local sky=self.skySelection
 if sky and sky.state=='loading' then
  sky.elapsed=sky.elapsed+dt
  if sky.elapsed>=6 then sky.state='fallback'; sky.timedOut=true; sky.refresh=true end
 end
 if sky and sky.refresh then sky.refresh=false; self:applySky(self.appliedSkyConfig,0) end
 local remaining=self.config.performance.WorldBatch
 if self.urgent[self.urgentHead] then
  local used
  self.urgent,self.urgentHead,used=self:drain(self.urgent,self.urgentHead,remaining)
  remaining=remaining-used
 end
 if self.queue[self.head] then self.queue,self.head=self:drain(self.queue,self.head,remaining) end
 -- Time lock is opt-in; no other game property is continuously reasserted.
 if self.refreshRequested and self.head==1 and #self.queue==0 then self.refreshRequested=false; self:refreshWorld() end
 if self.reflectionManaged and self.config.reflection.Enabled and self.config.reflection.AutoWet then
  local rainy=false
  for _,id in ipairs({'weather','weather2','weather3'}) do local w=self.config[id]; if w.Enabled and (w.Mode=='Rain' or w.Mode=='Drizzle' or w.Mode=='Downpour' or w.Mode=='Thunderstorm') then rainy=true end end
  local v=self.config.reflection; self.wetLevel=math.clamp(self.wetLevel+(rainy and dt/v.WetSeconds or -dt/v.DrySeconds),0,1)
  local bucket=math.ceil(self.wetLevel*20)
  if bucket~=self.wetBucket then self.wetBucket=bucket; self:refreshWorld() end
 end
 if self.lightingManaged and not self.config.timeline.Enabled and self.config.lighting.Enabled and self.config.lighting.LockTime then
  if math.abs(self.s.Lighting.ClockTime-self.config.lighting.ClockTime)>1/120 then self:write('lighting',self.s.Lighting,'ClockTime',self.config.lighting.ClockTime) end
 end
end
function Scene:stop()
 self.visibility:clear(false); self.nativeCull=false
 self.styleRequested=nil; self.styleError=nil
 self:clearHorizon(); self.adapt=nil
 self.cameraManaged=false; self.fovCamera=nil
 self.focusConfig=nil; self.focusCamera=nil; self.focusTarget=nil; self.focusParams=nil; self.focusCharacter=nil; self.focusFilterSet=false
 self.active=false; self.blurConfig=nil; self.motionCamera=nil; self.motionFrame=nil; self.motionBlur=0; self.queue={}; self.urgent={}; self.pending={}; self.head=1; self.urgentHead=1; self.refreshRequested=false; self.wetBucket=-1
 if self.cameraConnection then self.cameraConnection:Disconnect(); self.cameraConnection=nil end
 self.state:restore(); self.groups={}
 for o in pairs(self.created) do o:Destroy() end
 self.created={}; self.nodes={}; self.suppressSignature=nil; self.skyOriginal=nil; self.skySelection=nil; self.skyAppliedFaces=nil; self.appliedSkyConfig=nil; self.fogManaged=false; self.postManaged=false; self.lightingManaged=false; self.shadowManaged=false; self.reflectionManaged=false; self.environmentManaged=false; self.managedLights={}
 if self.park then self.park:Destroy(); self.park=nil end
end
function Scene:destroy()
 self:stop(); self.state.alive=false
 for _,c in ipairs(self.connections) do c:Disconnect() end
 self.connections={}; self.index={}; self.parts={}; self.worldEffects={}; self.lightsByType={}; self.emissiveIndex={}; self.lightIndex={}; self.folder:Destroy()
end
Scene.rgb=rgb
return Scene
