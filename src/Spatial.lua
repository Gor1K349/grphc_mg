local Schema=require(script.Parent.Schema)
local Scene=require(script.Parent.Scene)
local Spatial={}; Spatial.__index=Spatial
local function transparency(opacity,fade)
 return NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(fade or 0.25,1-opacity),NumberSequenceKeypoint.new(0.75,1-opacity),NumberSequenceKeypoint.new(1,1)})
end
local function part(parent,name,size)
 local p=Instance.new('Part'); p.Name=name; p.Anchored=true; p.CanCollide=false; p.CanTouch=false; p.CanQuery=false; p.CastShadow=false
 p.Transparency=1; p.Size=size; p.Parent=parent
 return p
end
local function emitter(p)
 local e=Instance.new('ParticleEmitter'); e.Name='Decorative'; e.Enabled=false; e.Rate=0
 e.Texture='rbxasset://textures/particles/smoke_main.dds'; e.LightInfluence=0.65; e.WindAffectsDrag=false
 e.Shape=Enum.ParticleEmitterShape.Box; e.ShapeStyle=Enum.ParticleEmitterShapeStyle.Volume; e.Parent=p
 return e
end
function Spatial.new(services,folder)
 return setmetatable({s=services,folder=folder,fog={},weather=nil,acc=0,cursor=0,active=false,estimated=0,clock=0,flash=0},Spatial)
end
function Spatial:clear()
 for _,cell in ipairs(self.fog) do cell.p:Destroy() end; self.fog={}
 if self.weather then self.weather.p:Destroy(); self.weather=nil end
 if self.lightning then self.lightning:Destroy(); self.lightning=nil end
 self.estimated=0; self.active=false
end
function Spatial:apply(config)
 self.config=config; self.active=true
 local f=config.fog; local w=config.weather
 local total=config.performance.ParticleBudget
 local fogBudget=f.Enabled and total*(w.Enabled and 0.6 or 1) or 0
 self.fogBudget=fogBudget; self.weatherBudget=total-fogBudget
 local count=f.Enabled and f.Cells or 0
 while #self.fog>count do self.fog[#self.fog].p:Destroy(); table.remove(self.fog) end
 while #self.fog<count do
  local p=part(self.folder,'GroundMist',Vector3.new(12,1,12)); table.insert(self.fog,{p=p,e=emitter(p),valid=false})
 end
 for i,cell in ipairs(self.fog) do
  local e=cell.e; e.Lifetime=NumberRange.new(f.Softness*2,f.Softness*2)
  local layer=(i-1)%f.Layers; local intensity=layer==0 and 1 or f.UpperIntensity
  local irregular=1-f.Irregularity*0.5+math.abs(math.sin(i*12.3))*f.Irregularity*0.5
  e.Color=ColorSequence.new(Scene.rgb(f.Color)); e.Transparency=transparency(f.Density*intensity*0.45*irregular)
  e.Size=NumberSequence.new({NumberSequenceKeypoint.new(0,f.CloudSize*0.5),NumberSequenceKeypoint.new(0.5,f.CloudSize),NumberSequenceKeypoint.new(1,f.CloudSize*1.2)})
  e.Squash=NumberSequence.new(2); e.Speed=NumberRange.new(0)
  local angle=math.rad(f.Direction); e.Acceleration=Vector3.new(math.cos(angle)*f.Speed*0.1,0,math.sin(angle)*f.Speed*0.1)
  e.Rotation=NumberRange.new(0,360); e.RotSpeed=NumberRange.new(-2,2)
  e.Rate=count>0 and fogBudget/(count*f.Softness*2) or 0
  cell.p.Size=Vector3.new(math.max(4,f.CloudSize*0.5),f.Thickness/f.Layers,math.max(4,f.CloudSize*0.5))
  cell.layer=layer; cell.valid=false; e.Enabled=false; e:Clear()
 end
 if w.Enabled then
  if not self.weather then local p=part(self.folder,'Weather',Vector3.new(60,1,60)); self.weather={p=p,e=emitter(p)} end
  local e=self.weather.e; local p=self.weather.p
  local mode=w.Mode; local rain=mode=='Rain'; local snow=mode=='Snow' or mode=='LightSnow'
  local life=rain and 2.5 or (snow and 5 or 6)
  p.Size=Vector3.new(w.Radius*2, rain and 2 or 14,w.Radius*2)
  e.Texture=w.Texture~='' and Schema.asset(w.Texture) or ((mode=='Fireflies' or snow) and 'rbxasset://textures/particles/sparkles_main.dds' or 'rbxasset://textures/particles/smoke_main.dds')
  e.Lifetime=NumberRange.new(life,life); e.Rate=math.min(w.Rate*w.Intensity*(mode=='LightSnow' and 0.3 or 1),self.weatherBudget/life)
  e.Speed=NumberRange.new(w.Speed*(rain and 1 or 0.15),w.Speed*(rain and 1.15 or 0.25))
  if rain or snow then e.EmissionDirection=Enum.NormalId.Bottom else e.EmissionDirection=Enum.NormalId.Top end
  e.SpreadAngle=Vector2.new(rain and 3 or 35,rain and 3 or 35)
  local angle=math.rad(w.Direction); e.Acceleration=Vector3.new(math.cos(angle)*w.Wind,mode=='Fireflies' and 0 or (rain and -12 or -0.2),math.sin(angle)*w.Wind)
  local color=Scene.rgb(w.Color)
  if mode=='Leaves' then color=color:Lerp(Color3.fromRGB(142,160,70),0.7) end
  if mode=='Fireflies' then color=color:Lerp(Color3.fromRGB(220,255,90),0.8) end
  e.Color=ColorSequence.new(color); e.LightEmission=mode=='Fireflies' and 1 or 0
  e.LightInfluence=mode=='Fireflies' and 0 or 0.6
  local size=w.Size*(mode=='Mist' and 18 or (mode=='Dust' and 0.3 or 1))
  e.Size=NumberSequence.new(size); e.Squash=NumberSequence.new(rain and -0.85 or 0)
  e.Rotation=NumberRange.new(0,mode=='Leaves' and 360 or 0); e.RotSpeed=NumberRange.new(-15,15)
  e.Transparency=transparency(w.Opacity,0.1); e.Enabled=false; e:Clear()
 elseif self.weather then self.weather.p:Destroy(); self.weather=nil end
 if w.Enabled and w.Lightning then
  if not self.lightning then local e=Instance.new('ColorCorrectionEffect'); e.Name='VES_Lightning'; e.Enabled=false; e:SetAttribute('VisualStudioOwned',true); e.Parent=self.s.Lighting; self.lightning=e end
 elseif self.lightning then self.lightning:Destroy(); self.lightning=nil end
 self.cursor=0; self.acc=1
end
function Spatial:rayParams()
 local p=RaycastParams.new(); p.FilterType=Enum.RaycastFilterType.Exclude
 local list={self.folder}; local player=self.s.Players.LocalPlayer
 if player and player.Character then table.insert(list,player.Character) end
 p.FilterDescendantsInstances=list; p.IgnoreWater=false; return p
end
function Spatial:step(dt)
 if not self.active then return end
 self.clock=self.clock+dt
 local config=self.config; local camera=self.s.Workspace.CurrentCamera
 if not camera then return end
 local center=camera.CFrame.Position; local f=config.fog; local w=config.weather
 if self.lightning then
  self.flash=self.flash-dt
  if self.flash<=-w.LightningInterval then self.flash=0.16 end
  self.lightning.Enabled=self.flash>0
  self.lightning.Brightness=self.flash>0 and 0.35*(self.flash/0.16) or 0
 end
 self.acc=self.acc+dt; if self.acc<1/config.performance.UpdateHz then return end; self.acc=0
 local params=self:rayParams()
 local count=#self.fog
 -- Bounded rays, persistent pool, no per-frame workspace traversal.
 for _=1,math.min(6,count) do
  self.cursor=self.cursor%count+1; local i=self.cursor; local cell=self.fog[i]
  local a=i*2.3999632297; local radius=math.sqrt((i-0.5)/count)*f.Radius
  local grid=math.max(8,f.CloudSize*0.6)
  local x=math.floor(center.X/grid)*grid+math.cos(a)*radius
  local z=math.floor(center.Z/grid)*grid+math.sin(a)*radius
  local hit=self.s.Workspace:Raycast(Vector3.new(x,center.Y+25,z),Vector3.new(0,-140,0),params)
  local valid=false; local position
  if hit and hit.Normal.Y>0.7 and hit.Material~=Enum.Material.Water then
   local mat=hit.Material.Name
   local natural=hit.Instance==self.s.Workspace.Terrain or mat=='Grass' or mat=='LeafyGrass' or mat=='Ground' or mat=='Mud' or mat=='Sand' or mat=='Snow'
   local ceiling=self.s.Workspace:Raycast(hit.Position+Vector3.new(0,0.2,0),Vector3.new(0,60,0),params)
   valid=natural and not ceiling and math.abs(hit.Position.Y-center.Y)<85
   if valid then position=hit.Position+Vector3.new(0,f.Height+cell.layer*f.Thickness/f.Layers,0) end
  end
  if valid then
   if not cell.valid or (cell.p.Position-position).Magnitude>grid then cell.e:Clear() end
   cell.p.Position=position; cell.e.Enabled=true
  else cell.e.Enabled=false end
  cell.valid=valid
 end
 if self.weather then
  local roof=self.s.Workspace:Raycast(center,Vector3.new(0,70,0),params)
  self.outdoors=roof==nil
  local airborne=w.Mode=='Dust' or w.Mode=='Fireflies' or w.Mode=='Mist'
  local position=center+Vector3.new(0,airborne and 0 or 18,0)
  if (self.weather.p.Position-position).Magnitude>30 then self.weather.e:Clear() end
  self.weather.p.Position=position; self.weather.e.Enabled=self.outdoors
 end
 local estimate=0
 for _,cell in ipairs(self.fog) do if cell.valid then estimate=estimate+cell.e.Rate*cell.e.Lifetime.Max end end
 if self.weather and self.weather.e.Enabled then estimate=estimate+self.weather.e.Rate*self.weather.e.Lifetime.Max end
 self.estimated=math.floor(estimate)
end
return Spatial
