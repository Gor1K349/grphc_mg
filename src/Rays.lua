local Emission=require(script.Parent.Emission)
local Scene=require(script.Parent.Scene)
local Rays={}; Rays.__index=Rays
function Rays.new(s,scene,emission) return setmetatable({s=s,scene=scene,emission=emission,pool={},sourceStatus={},acc=0,cursor=0},Rays) end
function Rays:clear() for _,e in ipairs(self.pool) do e.p:Destroy() end; self.pool={}; self.sourceStatus={} end
function Rays:configure(c)
 self.config=c.rays; self.acc=1
 for _,entry in ipairs(self.pool) do
  if entry.source and not c.rays[entry.source] then entry.beam.Enabled=false end
 end
end
function Rays:summary(kind)
 local v=self.config
 if not v or not v[kind] then return 'выкл' end
 local count=0
 for _,entry in ipairs(self.pool) do if entry.source==kind and entry.beam.Enabled then count=count+1 end end
 local status=self.sourceStatus[kind]
 if status then return status end
 if count==0 then return 'лучей 0 · перекрыты или вне зоны' end
 return 'лучей '..count
end
local vectors={Front=Vector3.new(0,0,-1),Back=Vector3.new(0,0,1),Top=Vector3.new(0,1,0),Bottom=Vector3.new(0,-1,0),Right=Vector3.new(1,0,0),Left=Vector3.new(-1,0,0)}
local function direction(light,i)
 local parent=light.Parent
 if light:IsA('SpotLight') or light:IsA('SurfaceLight') then
  local face=light.Face and light.Face.Name or 'Front'
  local base=vectors[face] or vectors.Front
  if parent and parent:IsA('Attachment') then return parent.WorldCFrame:VectorToWorldSpace(base) end
  if parent and parent:IsA('BasePart') then return parent.CFrame:VectorToWorldSpace(base) end
 end
 local a=i*2.399963; local y=((i*0.381966)%1)*1.4-0.7
 return Vector3.new(math.cos(a),y,math.sin(a)).Unit
end
function Rays:step(dt)
 local v=self.config; if not v or (not v.Sun and not v.Moon and not v.Lights) then if #self.pool>0 then self:clear() end; return end
 self.acc=self.acc+dt; if self.acc<1/v.UpdateHz then return end; self.acc=0
 local camera=self.s.Workspace.CurrentCamera; if not camera then return end
 local center=camera.CFrame.Position
 local lamps,positions={},{}
 if v.Lights then
  local distances={}
  local function addLamp(light,decorative)
   if not light.Parent or not light.Enabled then return end
   local pos=Emission.position(light)
   if not pos then return end
   local delta=pos-center; local d2=delta:Dot(delta)
   if decorative or d2<v.Radius*v.Radius then
    lamps[#lamps+1]=light; positions[light]=pos; distances[light]=d2
   end
  end
  for light in pairs(self.scene.lightIndex) do addLamp(light,false) end
  for _,light in ipairs(self.emission.lights) do addLamp(light,true) end
  table.sort(lamps,function(a,b) return distances[a]<distances[b] end)
 end
 while #self.pool>v.Count do self.pool[#self.pool].p:Destroy(); table.remove(self.pool) end
 while #self.pool<v.Count do
  local p=Instance.new('Part'); p.Name='VES_LightShaft'; p.Anchored=true; p.CanCollide=false; p.CanTouch=false; p.CanQuery=false; p.CastShadow=false; p.Transparency=1; p.Size=Vector3.new(0.1,0.1,0.1); p.Parent=self.scene.folder
  local a=Instance.new('Attachment'); a.Parent=p; local b=Instance.new('Attachment'); b.Parent=p
  local beam=Instance.new('Beam'); beam.Enabled=false; beam:SetAttribute('VisualStudioOwned',true); beam.Attachment0=a; beam.Attachment1=b; beam.FaceCamera=true; beam.Texture='rbxasset://textures/particles/smoke_main.dds'; beam.TextureMode=Enum.TextureMode.Stretch; beam.TextureLength=1; beam.TextureSpeed=0; beam.LightEmission=1; beam.LightInfluence=0; beam.Segments=6; beam.Parent=p
  self.pool[#self.pool+1]={p=p,a=a,b=b,beam=beam}
 end
 local lighting=self.s.Lighting
 local sky=lighting:FindFirstChildOfClass('Sky')
 local sources={}; local available={}; local states={}
 local function addCelestial(kind,towards,color,strength)
  if towards.Y<=0.02 then states[kind]='под горизонтом'; return end
  if sky and (not sky.CelestialBodiesShown or (kind=='Sun' and sky.SunAngularSize<=0) or (kind=='Moon' and sky.MoonAngularSize<=0)) then
   states[kind]='источник скрыт настройками неба'; return
  end
  if v.Opacity*strength==0 then states[kind]='прозрачность 100%'; return end
  sources[#sources+1]={kind=kind,dir=-towards,color=Scene.rgb(color),strength=strength}
  available[kind]=true
 end
 if v.Sun then addCelestial('Sun',lighting:GetSunDirection(),v.SunColor,v.SunStrength) end
 if v.Moon then addCelestial('Moon',lighting:GetMoonDirection(),v.MoonColor,v.MoonStrength) end
 if #lamps>0 and v.Opacity>0 then
  sources[#sources+1]={kind='Lights',strength=1}; available.Lights=true
 elseif v.Lights then states.Lights=#lamps>0 and 'прозрачность 100%' or 'рядом нет ламп' end
 self.sourceStatus=states
 for _,entry in ipairs(self.pool) do
  if entry.source and not available[entry.source] then entry.beam.Enabled=false end
 end
 if #sources==0 then return end
 -- Refresh a bounded subset each tick. Other beams retain their last result.
 for _=1,math.min(8,#self.pool) do
  self.cursor=self.cursor%#self.pool+1; local i=self.cursor; local entry=self.pool[i]
  local source=sources[(i-1)%#sources+1]
  local celestial=source.kind~='Lights'
  local start,dir,color
  if not entry.params then
   entry.params=RaycastParams.new(); entry.params.FilterType=Enum.RaycastFilterType.Exclude
  end
  local params=entry.params
  local ch=self.s.Players.LocalPlayer.Character
  local fixture
  if celestial then
   dir=source.dir
   local offset=Vector3.new(math.cos(i*2.4)*v.Radius*0.5,10,math.sin(i*2.4)*v.Radius*0.5)
   start=center+offset-dir*v.Length*0.5; color=source.color
  else
   local lamp=lamps[(i-1)%#lamps+1]
   start=positions[lamp]; dir=direction(lamp,i); color=lamp.Color
   fixture=lamp.Parent
  end
  entry.source=source.kind
  if not entry.bound or ch~=entry.character or fixture~=entry.fixture then
   local exclude={self.scene.folder}
   if ch then exclude[#exclude+1]=ch end
   if fixture then exclude[#exclude+1]=fixture end
   params.FilterDescendantsInstances=exclude
   entry.character=ch; entry.fixture=fixture; entry.bound=true
  end
  if start and dir then
   local hit=self.s.Workspace:Raycast(start,dir*v.Length,params)
   local length=hit and math.min(v.Length,(hit.Position-start).Magnitude) or v.Length
   local mid=start+dir*length*0.5
   local visible=length>2 and (mid-center).Magnitude>v.NearFade
   if visible and celestial and self.s.Workspace:Raycast(start,-dir*v.Length,params) then visible=false end
   if entry.start~=start then entry.p.Position=start; entry.start=start end
   local offset=dir*length
   if entry.offset~=offset then entry.b.Position=offset; entry.offset=offset end
   if entry.tint~=color then entry.beam.Color=ColorSequence.new(color); entry.tint=color end
   if entry.width~=v.Width or entry.celestial~=celestial then
    entry.beam.Width0=celestial and v.Width*0.5 or 0.15; entry.beam.Width1=v.Width
    entry.width=v.Width; entry.celestial=celestial
   end
   local opacity=v.Opacity*source.strength
   if entry.opacity~=opacity then
    entry.beam.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(0.16,1-opacity),NumberSequenceKeypoint.new(0.7,1-opacity*0.65),NumberSequenceKeypoint.new(1,1)})
    entry.opacity=opacity
   end
   if entry.beam.Enabled~=visible then entry.beam.Enabled=visible end
  else entry.beam.Enabled=false end
 end
end
return Rays
