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
 local self=setmetatable({s=s,scene=scene,index={},pool={},candidates={},urgent={},connections={},faces=setmetatable({},{__mode='k'}),acc=0,cursor=1,lights={},errors={}},Emission)
 local function add(o)
  if o==s.Workspace.Terrain then return end
  if owned(o,scene.folder) then return end
  if o:IsA('BasePart') or o:IsA('ParticleEmitter') or o:IsA('Beam') or o:IsA('Trail') then self.index[o]=true; self.candidates[#self.candidates+1]=o end
 end
 for o in pairs(scene.emissiveIndex) do add(o) end
 self.connections[1]=s.Workspace.DescendantAdded:Connect(function(o) add(o); if self.index[o] then self.urgent[#self.urgent+1]=o end end)
 self.connections[2]=s.Workspace.DescendantRemoving:Connect(function(o) self.index[o]=nil; self.faces[o]=nil end)
 return self
end
function Emission:configure(c) self.config=c.emissive; self.acc=1 end
function Emission:clear()
 for _,entry in ipairs(self.pool) do entry.part:Destroy() end
 self.pool={}; self.lights={}; self.pending={}; self.faces=setmetatable({},{__mode='k'})
end
function Emission:step(dt)
 local v=self.config
 if not v or not v.Enabled then if #self.pool>0 then self:clear() end; return end
 self.acc=self.acc+dt; if self.acc<1/v.UpdateHz then return end; self.acc=0
 local camera=self.s.Workspace.CurrentCamera; if not camera then return end
 local center=camera.CFrame.Position
 self.pending=self.pending or {}
 local function inspect(o)
  if self.index[o] and o.Parent then
   local pos=emitting(o,v) and sourcePosition(o) or nil
   if pos and (pos-center).Magnitude<=v.Radius then self.pending[o]={source=o,pos=pos,color=colour(o),distance=(pos-center).Magnitude} else self.pending[o]=nil end
  else self.pending[o]=nil end
 end
 -- New ability VFX take priority over the background map scan.
 for _=1,math.min(80,#self.urgent) do inspect(table.remove(self.urgent)) end
 for _=1,math.min(350,#self.candidates) do
  if self.cursor>#self.candidates then break end
  inspect(self.candidates[self.cursor]); self.cursor=self.cursor+1
 end
 local available={}
 for o,entry in pairs(self.pending) do
  if not self.index[o] or not o.Parent or not emitting(o,v) then self.pending[o]=nil
  else
   local p=sourcePosition(o); if p and (p-center).Magnitude<=v.Radius then entry.pos=p; entry.color=colour(o); entry.distance=(p-center).Magnitude; available[#available+1]=entry else self.pending[o]=nil end
  end
 end
 table.sort(available,function(a,b) return a.distance<b.distance end)
 self.pending={}; for i=1,math.min(#available,v.MaxLights*8) do self.pending[available[i].source]=available[i] end
 local selected={}; local occupied={}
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
 local lights={}
 for i,entry in ipairs(selected) do
  local lamp=self.pool[i]
  lamp.part.Position=lightPosition(entry,center,self.faces)
  lamp.light.Color=entry.color; lamp.light.Brightness=v.Brightness; lamp.light.Range=v.Range
  lamp.light.Shadows=v.Shadows and v.Brightness>0 and i<=v.MaxShadowLights
  lamp.light.Enabled=v.Brightness>0
  lights[i]=lamp.light
 end
 self.lights=lights
 -- Compact tombstones once a pass ends; no live world traversal.
 if self.cursor>#self.candidates then local list={}; for o in pairs(self.index) do list[#list+1]=o end; self.candidates=list; self.cursor=1 end
end
function Emission:destroy()
 self:clear(); for _,c in ipairs(self.connections) do c:Disconnect() end; self.connections={}; self.index={}; self.candidates={}; self.urgent={}; self.pending={}
end
Emission.position=sourcePosition
Emission.colour=colour
return Emission
