local Lamp={}
local up=Vector3.new(0,1,0)
local faces={Front=Vector3.new(0,0,-1),Back=Vector3.new(0,0,1),Top=up,Bottom=-up,Left=Vector3.new(-1,0,0),Right=Vector3.new(1,0,0)}
function Lamp.frame(lamp)
 if not lamp.Parent then return end
 local parent=lamp.Parent
 if parent:IsA('Attachment') then return parent.WorldPosition,parent.WorldCFrame,parent.Parent end
 if not parent:IsA('BasePart') then return end
 local cf=parent.CFrame
 if lamp:IsA('PointLight') then return cf.Position,cf,parent end
 local n=faces[lamp.Face.Name]
 if not n then return end
 local size=parent.Size
 return cf:PointToWorldSpace(Vector3.new(n.X*size.X,n.Y*size.Y,n.Z*size.Z)*0.5),cf,parent
end
function Lamp.weight(lamp,frame,toRoad)
 if lamp:IsA('PointLight') then return 1 end
 local axis=frame:VectorToWorldSpace(faces[lamp.Face.Name] or faces.Front)
 local limit=math.cos(math.rad(lamp.Angle)*0.5)
 local t=math.clamp((axis:Dot(toRoad.Unit)-limit)/math.max(1e-6,math.min(1-limit,0.16)),0,1)
 return t*t*(3-2*t)
end
-- A conservative cone encloses the screen, including its corners. Track only
-- shadow overrides on fixed fixtures. Native game shadows are never budgeted.
local Visibility={}
Visibility.__index=Visibility
function Lamp.visibility(scene)
 return setmetatable({scene=scene,entries={},count=0,culled=0,dirty=false},Visibility)
end
function Visibility:set(entry,off)
 if entry.off==off then return end
 local scene=self.scene
 local records=scene.state.records[entry.light]
 local shadow=records and records.Shadows
 if not shadow or shadow.last==nil or entry.light.Shadows~=shadow.last then return end
 if scene:write('lampShadows',entry.light,'Shadows',not off) then
  entry.off=off
  self.culled=self.culled+(off and 1 or -1)
 end
end
function Visibility:remove(light,restore)
 local entry=self.entries[light]
 if not entry then return end
 self.entries[light]=nil
 for _,connection in ipairs(entry.links) do connection:Disconnect() end
 if restore then self:set(entry,false) end
 if entry.off then self.culled=self.culled-1 end
 self.count=self.count-1
end
function Visibility:clear(restore)
 for light in pairs(self.entries) do self:remove(light,restore) end
 self.eye=nil; self.dirty=false
end
function Visibility:track(light)
 local host=light.Parent
 local existing=self.entries[light]
 if existing and existing.host==host then return end
 if existing then self:remove(light,true) end
 if not host or not host:IsA('BasePart') or not host.Anchored or self.count>=2048 then return end
 if self.scene.state:base(light,'Shadows')~=false then return end
 local entry={light=light,host=host,links={},off=false}
 self.entries[light]=entry
 self.count=self.count+1
 local function changed()
  if self.entries[light]~=entry then return end
  if not host.Anchored or light.Parent~=host then self:remove(light,true); return end
  local p=host.Position
  entry.x=p.X; entry.y=p.Y; entry.z=p.Z
  entry.radius=light.Range+host.Size.Magnitude*0.5
  self.dirty=true
 end
 local function watch(o,key)
  entry.links[#entry.links+1]=o:GetPropertyChangedSignal(key):Connect(changed)
 end
 watch(light,'Range'); watch(light,'Parent')
 watch(host,'CFrame'); watch(host,'Size'); watch(host,'Anchored')
 changed()
end
function Visibility:update(camera)
 if self.count==0 then return end
 if not camera or self.scene.s.Lighting.LightingStyle~=Enum.LightingStyle.Realistic then
  if self.culled>0 then for _,entry in pairs(self.entries) do self:set(entry,false) end end
  self.eye=nil
  return
 end
 local frame=camera.CFrame
 local eye,look=frame.Position,frame.LookVector
 local diagonal=camera.DiagonalFieldOfView
 if not self.dirty and self.eye and self.diagonal==diagonal and (eye-self.eye).Magnitude<1
  and look:Dot(self.look)>0.9998 then return end
 self.eye=eye; self.look=look; self.diagonal=diagonal; self.dirty=false
 -- Enlarge by 8 degrees and at least 10 studs. Sleep later than we wake
 -- to avoid invalidating shadow maps on tiny camera movements at an edge.
 local half=diagonal and diagonal>0 and math.min(math.pi*0.5,math.rad(diagonal*0.5+8)) or math.pi*0.5
 local sin,cos=math.sin(half),math.cos(half)
 local lx,ly,lz=look.X,look.Y,look.Z
 local ex,ey,ez=eye.X,eye.Y,eye.Z
 for _,entry in pairs(self.entries) do
  local x,y,z=entry.x-ex,entry.y-ey,entry.z-ez
  local depth=x*lx+y*ly+z*lz
  local radius=entry.radius+(entry.off and 10 or 18)
  local edge=depth*sin+radius
  local outside=depth < -radius or (edge>=0 and (x*x+y*y+z*z-depth*depth)*cos*cos>edge*edge)
  if entry.off~=outside then self:set(entry,outside) end
 end
end
return Lamp
