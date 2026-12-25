-- Cosmetic native lights derived from nearby visible emissive geometry/effects.
local Emission={}; Emission.__index=Emission
local function owned(o,folder) return o:IsDescendantOf(folder) or o:GetAttribute('VisualStudioOwned') end
local function sourcePosition(o)
 if o:IsA('BasePart') then return o.Position end
 if o:IsA('Attachment') then return o.WorldPosition end
 if o:IsA('Light') and o.Parent then return sourcePosition(o.Parent) end
 if o:IsA('Beam') or o:IsA('Trail') then
  local a,b=o.Attachment0,o.Attachment1
  if a and b then return (a.WorldPosition+b.WorldPosition)*0.5 end
 end
 if o.Parent and (o.Parent:IsA('BasePart') or o.Parent:IsA('Attachment')) then return sourcePosition(o.Parent) end
end
local function colour(o)
 if o:IsA('BasePart') or o:IsA('Light') then return o.Color end
 local sequence=o.Color; if sequence and sequence.Keypoints and sequence.Keypoints[1] then return sequence.Keypoints[1].Value end
 return Color3.new(1,1,1)
end
local function emitting(o,v)
 if v.Neon and o:IsA('BasePart') then return o.Material==Enum.Material.Neon and o.Transparency<0.98 end
 if v.Particles and o:IsA('ParticleEmitter') then return o.Enabled and o.Rate>0 and o.LightEmission>0.05 end
 if v.Beams and (o:IsA('Beam') or o:IsA('Trail')) then return o.Enabled and o.LightEmission>0.05 end
 return false
end
local function lightPosition(entry,cameraPosition,faces)
 local source=entry.source
 local host=source
 while host and not host:IsA('BasePart') do host=host.Parent end
 if not host or host.Transparency>=0.98 then return entry.pos end
 local cf=host.CFrame
 local localPos=cf:PointToObjectSpace(entry.pos)
 local half=host.Size*0.5
 if math.abs(localPos.X)>half.X or math.abs(localPos.Y)>half.Y or math.abs(localPos.Z)>half.Z then return entry.pos end
 local face=faces[source]
 if face==nil then
  -- Select a face once. Orbiting the camera must not flip the shadow direction.
  local view=cf:PointToObjectSpace(cameraPosition)-localPos
  local x,y,z=math.abs(view.X)/math.max(half.X,0.1),math.abs(view.Y)/math.max(half.Y,0.1),math.abs(view.Z)/math.max(half.Z,0.1)
  if math.max(x,y,z)<0.001 then face=2
  elseif x>=y and x>=z then face=view.X>=0 and 1 or -1
  elseif y>=z then face=view.Y>=0 and 2 or -2
  else face=view.Z>=0 and 3 or -3 end
  faces[source]=face
 end
 local axis=math.abs(face)
 local sign=face>0 and 1 or -1
 local clearance=0.35
 local offset=Vector3.new(
  axis==1 and sign*(half.X+clearance) or localPos.X,
  axis==2 and sign*(half.Y+clearance) or localPos.Y,
  axis==3 and sign*(half.Z+clearance) or localPos.Z
 )
 return cf:PointToWorldSpace(offset)
end
function Emission.new(s,scene)
 local self=setmetatable({s=s,scene=scene,index={},pool={},candidates={},urgent={},urgentIndex={},pending={},available={},selected={},occupied={},connections={},faces=setmetatable({},{__mode='k'}),acc=0,cursor=1,lights={},errors={}},Emission)
 local function add(o)
  if self.index[o] or o==s.Workspace.Terrain then return end
  if owned(o,scene.folder) then return end
  if o:IsA('BasePart') or o:IsA('ParticleEmitter') or o:IsA('Beam') or o:IsA('Trail') then self.candidates[#self.candidates+1]=o; self.index[o]=#self.candidates end
 end
 for o in pairs(scene.emissiveIndex) do add(o) end
 -- Dense swap removal keeps the rolling scan bounded even on destructible maps.
 local function remove(list,index,o)
  local at=index[o]; if not at then return end
  local last=list[#list]
  list[at]=last; index[last]=at
  list[#list]=nil; index[o]=nil
 end
 self.connections[1]=s.Workspace.DescendantAdded:Connect(function(o)
  add(o)
  if self.index[o] and not self.urgentIndex[o] then
   self.urgent[#self.urgent+1]=o; self.urgentIndex[o]=#self.urgent
  end
 end)
 self.connections[2]=s.Workspace.DescendantRemoving:Connect(function(o)
  remove(self.candidates,self.index,o); remove(self.urgent,self.urgentIndex,o)
  self.faces[o]=nil; self.pending[o]=nil
 end)
 return self
end
function Emission:configure(c)
 self.config=c.emissive; self.acc=1
 self.requestShadows=c.shadows.Enabled and c.shadows.Artificial and (c.shadows.RequestRealistic or c.shadows.Projected)
end
local clear=table.clear or function(t) for k in pairs(t) do t[k]=nil end end
local function nearer(a,b) return a.distance<b.distance end
function Emission:clear()
 for _,entry in ipairs(self.pool) do entry.part:Destroy() end
 clear(self.available); clear(self.selected); clear(self.occupied)
 self.pool={}; self.lights={}; self.pending={}; self.faces=setmetatable({},{__mode='k'})
end
function Emission:step(dt)
 local v=self.config
 if not v or not v.Enabled then if #self.pool>0 then self:clear() end; return end
 self.acc=self.acc+dt; if self.acc<1/v.UpdateHz then return end; self.acc=0
 local camera=self.s.Workspace.CurrentCamera; if not camera then return end
 local center=camera.CFrame.Position
 local available,selected,occupied=self.available,self.selected,self.occupied
 clear(available); clear(selected); clear(occupied)
 local radius2=v.Radius*v.Radius
 self.pass=(self.pass or 0)+1
 local function inspect(o)
  local entry=self.pending[o]
  if entry and entry.pass==self.pass then return end
  if self.index[o] and o.Parent and emitting(o,v) then
   local pos=sourcePosition(o)
   if pos then
    local delta=pos-center; local d2=delta:Dot(delta)
    if d2<=radius2 then
     if not entry then entry={source=o}; self.pending[o]=entry end
     entry.pos=pos; entry.distance=d2; entry.pass=self.pass
     available[#available+1]=entry
     return
    end
   end
  end
  self.pending[o]=nil
 end
 for _=1,math.min(80,#self.urgent) do
  local o=table.remove(self.urgent); self.urgentIndex[o]=nil; inspect(o)
 end
 local count=#self.candidates
 for _=1,math.min(350,count) do
  if self.cursor>count then self.cursor=1 end
  inspect(self.candidates[self.cursor]); self.cursor=self.cursor+1
 end
 for o,entry in pairs(self.pending) do if entry.pass~=self.pass then inspect(o) end end
 table.sort(available,nearer)
 for i=v.MaxLights*8+1,#available do self.pending[available[i].source]=nil end
 for _,entry in ipairs(available) do
  -- Many emitters on the same ability share a lamp; avoid multiplying brightness.
  local p=entry.pos; local key=math.floor(p.X/5)..':'..math.floor(p.Y/5)..':'..math.floor(p.Z/5)
  if not occupied[key] then occupied[key]=true; selected[#selected+1]=entry; if #selected>=v.MaxLights then break end end
 end
 while #self.pool>#selected do self.pool[#self.pool].part:Destroy(); table.remove(self.pool) end
 while #self.pool<#selected do
  local p=Instance.new('Part'); p.Name='VES_Emission'; p.Anchored=true; p.CanCollide=false; p.CanTouch=false; p.CanQuery=false; p.CastShadow=false; p.Transparency=1; p.Size=Vector3.new(0.2,0.2,0.2); p.Parent=self.scene.folder
  local l=Instance.new('PointLight'); l.Name='DecorativeEmission'; l:SetAttribute('VisualStudioOwned',true); l.Parent=p
  self.pool[#self.pool+1]={part=p,light=l}
 end
 local lights=self.lights; clear(lights)
 for i,entry in ipairs(selected) do
  local lamp=self.pool[i]
  local pos=lightPosition(entry,center,self.faces)
  local light=lamp.light
  local color=colour(entry.source)
  local enabled=v.Brightness>0
  local shadow=(v.Shadows or self.requestShadows) and enabled and i<=v.MaxShadowLights
  if lamp.part.Position~=pos then lamp.part.Position=pos end
  if light.Color~=color then light.Color=color end
  if lamp.brightness~=v.Brightness then light.Brightness=v.Brightness; lamp.brightness=v.Brightness end
  if lamp.range~=v.Range then light.Range=v.Range; lamp.range=v.Range end
  if light.Shadows~=shadow then light.Shadows=shadow end
  if light.Enabled~=enabled then light.Enabled=enabled end
  lights[i]=light
 end
end
function Emission:destroy()
 self:clear(); for _,c in ipairs(self.connections) do c:Disconnect() end; self.connections={}; self.index={}; self.candidates={}; self.urgent={}; self.urgentIndex={}; self.pending={}
end
Emission.position=sourcePosition
Emission.colour=colour
return Emission
