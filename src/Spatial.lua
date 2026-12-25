local Schema=require(script.Parent.Schema)
local Scene=require(script.Parent.Scene)
local Rain=require(script.Parent.Rain)
local Spatial={}; Spatial.__index=Spatial
local smokeTexture='rbxasset://textures/particles/smoke_main.dds'
local mistTexture='rbxassetid://528256032'
local function assetOr(value,fallback)
 return value~='' and Schema.asset(value) or fallback
end
local function fogAlpha(opacity)
 return NumberSequence.new({
  NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(0.3,1-opacity),
  NumberSequenceKeypoint.new(0.65,1-opacity*0.8),NumberSequenceKeypoint.new(1,1),
 })
end
local recipes={
 Rain={fall=true,speed=1,size=0.7,rate=1},Drizzle={fall=true,speed=0.45,size=0.3,rate=0.55},Downpour={fall=true,speed=1.7,size=0.9,rate=2},Thunderstorm={fall=true,speed=1.6,size=0.9,rate=1.6,storm=true},
 Snow={snow=true,speed=0.16,size=1,rate=0.6},LightSnow={snow=true,speed=0.12,size=0.8,rate=0.3},Snowfall={snow=true,speed=0.22,size=1.5,rate=1.2},Blizzard={snow=true,speed=0.4,size=1.2,rate=1.8,wind=4},
 Dust={air=true,speed=0.1,size=0.3,rate=0.45},Sandstorm={air=true,speed=0.5,size=1,rate=1.8,wind=5,color={221,181,118}},Pollen={air=true,speed=0.05,size=0.35,rate=0.4,color={251,237,166}},
 Leaves={air=true,speed=0.15,size=1.5,rate=0.25,color={168,151,76}},Fireflies={air=true,speed=0.07,size=0.6,rate=0.15,color={220,255,104}},Mist={air=true,speed=0.04,size=25,rate=0.08},
}
local function alpha(opacity,fade)
 return NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(fade or 0.25,1-opacity),NumberSequenceKeypoint.new(0.75,1-opacity),NumberSequenceKeypoint.new(1,1)})
end
local function part(parent,name,size)
 local p=Instance.new('Part'); p.Name=name; p.Anchored=true; p.CanCollide=false; p.CanTouch=false; p.CanQuery=false; p.CastShadow=false; p.Transparency=1; p.Size=size; p.Parent=parent; return p
end
local function emitter(p)
 local e=Instance.new('ParticleEmitter'); e.Name='Decorative'; e:SetAttribute('VisualStudioOwned',true); e.Enabled=false; e.Rate=0; e.Texture=smokeTexture; e.LightInfluence=0.65; e.WindAffectsDrag=false
 e.Shape=Enum.ParticleEmitterShape.Box; e.ShapeStyle=Enum.ParticleEmitterShapeStyle.Volume; e.Parent=p; return e
end
local layers={'weather','weather2','weather3'}
local function sameGroup(a,b)
 if a==b then return true end
 for k,v in pairs(a) do
  local old=b[k]
  if type(v)=='table' then
   if old[1]~=v[1] or old[2]~=v[2] or old[3]~=v[3] then return false end
  elseif v~=old then return false end
 end
 return true
end
local function random(seed) local x=math.sin(seed*12.9898+78.233)*43758.5453; return x-math.floor(x) end
function Spatial.new(s,folder) return setmetatable({s=s,folder=folder,fog={},weatherLayers={},acc=0,cursor=0,active=false,estimated=0,clock=0,flash=0},Spatial) end
function Spatial:clear()
 for _,cell in ipairs(self.fog) do cell.p:Destroy() end; self.fog={}
 for _,layer in pairs(self.weatherLayers) do if layer.rain then layer.rain:destroy() end; layer.p:Destroy() end; self.weatherLayers={}; self.weather=nil
 if self.lightning then self.lightning:Destroy(); self.lightning=nil end
 self.config=nil; self.estimated=0; self.active=false; self.screenRain=false; self.outdoors=false; self.rayQuery=nil; self.queryCharacter=nil; self.queryInitialized=nil
end
function Spatial:apply(config)
 local old=self.config
 if old and old.performance.ParticleBudget==config.performance.ParticleBudget
  and old.performance.UpdateHz==config.performance.UpdateHz and sameGroup(config.fog,old.fog)
  and sameGroup(config.weather,old.weather) and sameGroup(config.weather2,old.weather2) and sameGroup(config.weather3,old.weather3) then
  self.config=config; return
 end
 self.config=config; self.active=true
 local f=config.fog; local total=config.performance.ParticleBudget; local active=0
 for _,id in ipairs(layers) do if config[id].Enabled then active=active+1 end end
 local ground=f.Enabled and (not f.DistanceEnabled or f.LayerGround)
 local fogBudget=ground and total*(active>0 and 0.6 or 1) or 0
 self.fogBudget=fogBudget; self.weatherBudget=total-fogBudget
 self.activeLayers=math.max(1,active); self.layerBudget=self.weatherBudget/self.activeLayers
 local count=ground and f.Cells or 0
 while #self.fog>count do self.fog[#self.fog].p:Destroy(); table.remove(self.fog) end
 while #self.fog<count do local p=part(self.folder,'GroundMist',Vector3.new(12,1,12)); self.fog[#self.fog+1]={p=p,e=emitter(p),valid=false} end
 for i,cell in ipairs(self.fog) do
  local e=cell.e; local layer=(i-1)%f.Layers; local intensity=layer==0 and 1 or f.UpperIntensity
  local size=f.CloudSize*(1+f.FarGrowth*(i-0.5)/count)
  cell.cloudSize=size
  local grid=math.max(8,f.CloudSize*0.6)
  local a=i*2.3999632297; local radius=math.sqrt((i-0.5)/count)*f.Radius
  local jitter=(random(i+f.Seed)-0.5)*f.Patchiness*grid*2
  cell.dx=math.cos(a)*radius+jitter; cell.dz=math.sin(a)*radius-jitter
  local texture=assetOr(f.Texture,mistTexture)
  if e.Texture~=texture then e:Clear(); e.Texture=texture end
  e.Lifetime=NumberRange.new(f.Softness*2); e.Color=ColorSequence.new(Scene.rgb(f.Color)); e.Transparency=fogAlpha(f.Density*intensity*0.52); cell.opacity=nil
  e.Orientation=Enum.ParticleOrientation.FacingCameraWorldUp; e.LightInfluence=0.3
  e.Size=NumberSequence.new({NumberSequenceKeypoint.new(0,size*0.5),NumberSequenceKeypoint.new(0.5,size),NumberSequenceKeypoint.new(1,size*1.2)})
  e.Squash=NumberSequence.new(-0.9); e.Speed=NumberRange.new(0)
  local angle=math.rad(f.Direction); e.Acceleration=Vector3.new(math.cos(angle)*f.Speed*0.1,0,math.sin(angle)*f.Speed*0.1)
  e.Rotation=NumberRange.new(-8,8); e.RotSpeed=NumberRange.new(-1,1); e.Rate=math.min(fogBudget/count,9)/(f.Softness*2)
  cell.p.Size=Vector3.new(math.max(4,size*0.5),f.Thickness/f.Layers,math.max(4,size*0.5)); cell.layer=layer
  if not old or old.fog.Distribution~=f.Distribution or old.fog.Seed~=f.Seed then e:Clear(); cell.valid=false; e.Enabled=false end
 end
 local storm=false; self.flashInterval=60; self.screenRain=false
 for _,id in ipairs(layers) do
  local w=config[id]; local layer=self.weatherLayers[id]
  if w.Enabled then
   if not layer then local p=part(self.folder,'Weather_'..id,Vector3.new(60,1,60)); layer={p=p,e=emitter(p)}; self.weatherLayers[id]=layer end
   local r=recipes[w.Mode]; local e=layer.e; local p=layer.p
   local texture=assetOr(w.Texture,w.Mode=='Mist' and mistTexture or smokeTexture)
   if r.fall and w.Texture=='' then
    if not layer.rain then layer.rain=Rain.new(p) end
   elseif layer.rain then layer.rain:destroy(); layer.rain=nil end
   if layer.mode~=w.Mode or e.Texture~=texture then e:Clear(); layer.mode=w.Mode; e.Texture=texture end
   local speed=w.Speed*r.speed
   -- Keep streaks in a short band around the camera instead of drawing rain far below it.
   local lifetime=r.fall and math.min(w.Lifetime,math.clamp(30/math.max(1,speed),0.3,1.5)) or w.Lifetime
   p.Size=Vector3.new(w.Radius*2,r.fall and 2 or 14,w.Radius*2)
   e.Lifetime=NumberRange.new(lifetime); e.Rate=math.min(500,w.Rate*w.Intensity*r.rate,self.layerBudget/lifetime)
   e.Speed=NumberRange.new(speed,speed*1.2)
   e.EmissionDirection=(r.fall or r.snow) and Enum.NormalId.Bottom or Enum.NormalId.Top
   e.Orientation=r.fall and Enum.ParticleOrientation.VelocityParallel or Enum.ParticleOrientation.FacingCamera
   local spread=r.fall and (1+w.Spread*0.25) or (20+w.Spread); e.SpreadAngle=Vector2.new(spread,spread)
   local color=Scene.rgb(w.Color); if r.color then color=color:Lerp(Scene.rgb(r.color),0.75) end
   layer.color=color; e.Color=ColorSequence.new(color); e.LightEmission=w.Mode=='Fireflies' and 1 or 0; e.LightInfluence=w.Mode=='Fireflies' and 0 or 0.6
   local mist=w.Mode=='Mist'
   local size=w.Size*r.size
   e.Size=NumberSequence.new(r.fall and size*(w.Texture=='' and 24 or 4) or size)
   e.Squash=NumberSequence.new(r.fall and 0.35 or (mist and -0.75 or 0))
   e.Rotation=NumberRange.new(0,w.Mode=='Leaves' and 360 or 0)
   e.RotSpeed=(r.fall or mist) and NumberRange.new(0) or NumberRange.new(-15,15)
   e.Transparency=mist and fogAlpha(w.Opacity*0.65) or alpha(w.Opacity,0.07)
   layer.life=lifetime; layer.enabled=true
   if layer.rain or not old or not old[id].Enabled then e.Enabled=false end
   if w.Lightning or r.storm then storm=true; self.flashInterval=math.min(self.flashInterval,w.LightningInterval) end
   if r.fall and w.ScreenDrops then self.screenRain=true end
  elseif layer then if layer.rain then layer.rain:destroy() end; layer.p:Destroy(); self.weatherLayers[id]=nil end
 end
 local oldActive=0; if old then for _,id in ipairs(layers) do if old[id].Enabled then oldActive=oldActive+1 end end end
 if old and (oldActive~=active or old.fog.Enabled~=f.Enabled or old.performance.ParticleBudget>total) then
  for _,cell in ipairs(self.fog) do cell.e:Clear() end
  for _,layer in pairs(self.weatherLayers) do layer.e:Clear() end
 end
 self.weather=self.weatherLayers.weather
 if storm then
  if not self.lightning then local e=Instance.new('ColorCorrectionEffect'); e.Name='VES_Lightning'; e.Enabled=false; e:SetAttribute('VisualStudioOwned',true); e.Parent=self.s.Lighting; self.lightning=e end
 elseif self.lightning then self.lightning:Destroy(); self.lightning=nil end
 self.active=count>0 or active>0
 if not self.active then self.estimated=0; self.outdoors=false end
 if not old then self.acc=1 end
end
function Spatial:rayParams()
 local p=self.rayQuery
 if not p then
  p=RaycastParams.new(); p.FilterType=Enum.RaycastFilterType.Exclude; p.IgnoreWater=false
  self.rayQuery=p
 end
 local character=self.s.Players.LocalPlayer.Character
 if self.queryCharacter~=character or not self.queryInitialized then
  p.FilterDescendantsInstances=character and {self.folder,character} or {self.folder}
  self.queryCharacter=character; self.queryInitialized=true
 end
 return p
end
function Spatial:step(dt)
 if not self.active then return end
 self.clock=self.clock+dt; local c=self.config; local camera=self.s.Workspace.CurrentCamera
 if not camera then
  if self.outdoors then
   for _,layer in pairs(self.weatherLayers) do
    if layer.rain then layer.rain:clear() end
    layer.e.Enabled=false; layer.e:Clear()
   end
  end
  self.outdoors=false
  return
 end
 local center=camera.CFrame.Position; local f=c.fog
 local params=self:rayParams()
 for id,layer in pairs(self.weatherLayers) do
  if layer.rain then
   local w=c[id]
   if self.outdoors then layer.rain:step(dt,center,self.s.Workspace,params,w,recipes[w.Mode],math.min(self.layerBudget,144/self.activeLayers),layer.color,c.cinematic,math.floor(math.clamp(c.performance.ParticleBudget/100,3,12)/self.activeLayers))
   else layer.rain:clear() end
  end
 end
 if self.lightning then self.flash=self.flash-dt; if self.flash<=-self.flashInterval then self.flash=0.16 end; self.lightning.Enabled=self.flash>0; self.lightning.Brightness=math.max(0,self.flash/0.16)*0.35 end
 self.acc=self.acc+dt; if self.acc<1/c.performance.UpdateHz then return end; self.acc=0
 local count=#self.fog
 local grid=math.max(8,f.CloudSize*0.6)
 local gridX=math.floor(center.X/grid)*grid
 local gridZ=math.floor(center.Z/grid)*grid
 local surfaceRay=Vector3.new(0,-(f.ScanAbove+f.SurfaceHeightLimit+25),0)
 for _=1,math.min(f.CellsPerUpdate,count) do
  self.cursor=self.cursor%count+1; local i=self.cursor; local cell=self.fog[i]
  local x=gridX+cell.dx
  local z=gridZ+cell.dz
  local hit=self.s.Workspace:Raycast(Vector3.new(x,center.Y+f.ScanAbove,z),surfaceRay,params)
  local valid=false; local position
  if hit and hit.Normal.Y>0.65 and hit.Material~=Enum.Material.Water then
   local mat=hit.Material.Name
   local surface=hit.Instance==self.s.Workspace.Terrain or mat=='Grass' or mat=='LeafyGrass' or mat=='Ground' or mat=='Mud' or mat=='Sand' or mat=='Snow' or (f.UrbanSurfaces and (mat=='Concrete' or mat=='Asphalt' or mat=='Cobblestone' or mat=='Pavement'))
   local patch=random(math.floor(x/grid)*17+math.floor(z/grid)*47+f.Seed)
   if surface and math.abs(hit.Position.Y-center.Y)<f.SurfaceHeightLimit and patch>=f.Patchiness*0.3 then
    local high=f.Distribution=='Elevated' or (f.Distribution=='Mixed' and i%3==0)
    local height=high and (f.MinAltitude+random(i*5+f.Seed)*(f.MaxAltitude-f.MinAltitude)) or f.Height
    local ceiling=self.s.Workspace:Raycast(hit.Position+Vector3.new(0,0.2,0),Vector3.new(0,math.max(60,height+5),0),params)
    if not ceiling then
     valid=true
     position=hit.Position+Vector3.new(0,height+cell.layer*f.Thickness/f.Layers,0)
     local opacity=f.Density*(0.45-f.Irregularity*0.2+patch*f.Irregularity*0.4)*(cell.layer==0 and 1 or f.UpperIntensity)
     local distance=(position-center).Magnitude
     local near=math.clamp((distance-cell.cloudSize*f.NearClearance)/math.max(8,cell.cloudSize*0.9),0,1)
     local edge=cell.cloudSize*f.EdgeFade
     local far=math.clamp((f.Radius+edge-distance)/edge,0,1)
     local distanceFade=near*near*(3-2*near)*far
     local fade=math.clamp(opacity*distanceFade*0.95,0,0.52)
     if cell.opacity~=fade then cell.opacity=fade; cell.e.Transparency=fogAlpha(fade) end
    end
   end
  end
  if valid then
   if not cell.valid or (cell.p.Position-position).Magnitude>grid*1.4 then cell.e:Clear() end
   if cell.p.Position~=position then cell.p.Position=position end
   if not cell.e.Enabled then cell.e.Enabled=true end
  elseif cell.valid then cell.e:Clear(); cell.e.Enabled=false end
  cell.valid=valid
 end
 local roof=self.s.Workspace:Raycast(center,Vector3.new(0,70,0),params); self.outdoors=roof==nil
 for id,layer in pairs(self.weatherLayers) do
  local w=c[id]; local r=recipes[w.Mode]; local position=center+Vector3.new(0,r.air and 0 or 18,0)
  if (layer.p.Position-position).Magnitude>w.Radius or (r.fall and layer.e.Enabled and roof) then layer.e:Clear() end
  if layer.p.Position~=position then layer.p.Position=position end
  local enabled=self.outdoors and not layer.rain
  if layer.e.Enabled~=enabled then layer.e.Enabled=enabled end
  if roof and layer.rain then layer.rain:clear() end
  local gust=1+math.sin(self.clock*0.71)*w.Turbulence
  local angle=math.rad(w.Direction); local wind=w.Wind*(r.wind or 1)*gust
  if not layer.rain then
   local accel=Vector3.new(math.cos(angle)*wind,w.Mode=='Fireflies' and 0 or (r.fall and -12 or -0.2),math.sin(angle)*wind)
   if layer.e.Acceleration~=accel then layer.e.Acceleration=accel end
  end
 end
 local estimate=0
 for _,cell in ipairs(self.fog) do if cell.valid then estimate=estimate+cell.e.Rate*cell.e.Lifetime.Max end end
 for _,layer in pairs(self.weatherLayers) do
  if layer.rain then estimate=estimate+layer.rain.count
  elseif layer.e.Enabled then estimate=estimate+layer.e.Rate*layer.life end
 end
 self.estimated=math.floor(estimate+0.00001)
end
Spatial.recipes=recipes
return Spatial
