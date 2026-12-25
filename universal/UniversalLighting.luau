-- Universal Lighting 1.0.0a | client-only, standalone Luau
-- Shadow algorithms adapted from grphc_mg 883c46e (State, Lamp, Projection).
-- No external modules, place-specific paths, sky replacements or color grading.
local settings={
 Shadows=true, Optimize=false, SoftFallback=true, Sun=true, Shafts=true,
 Strength=2, -- 1 = gentle, 2 = normal, 3 = strong
 Hotkey=Enum.KeyCode.RightShift, StartCollapsed=false
}

local State=(function()
-- Ownership-aware reversible writes. Yield to a newer game change.
local State={}; State.__index=State
function State.new()
 return setmetatable({records={},unsupported={},alive=true},State)
end
local function read(o,k) return pcall(function() return o[k] end) end
function State:base(o,k)
 local r=self.records[o] and self.records[o][k]
 if r then return r.base end
 local ok,v=read(o,k); if ok then return v end
 return nil
end
function State:write(o,k,value)
 if not o or value==nil or not self.alive then return false end
 local fields=self.records[o]
 local r=fields and fields[k]
 local ok,current=read(o,k)
 if not ok then self.unsupported[o.ClassName..'.'..k]=tostring(current); return false end
 if not r then
  if current==value then return true,false end
  if not fields then fields={}; self.records[o]=fields end
  r={base=current}; fields[k]=r
  local connected,conn=pcall(function() return o:GetPropertyChangedSignal(k):Connect(function()
   if r.writing then return end
   local good,newValue=read(o,k)
   if good and newValue~=r.last then r.base=newValue; r.last=nil end
  end) end)
  if connected then r.conn=conn end
 elseif r.last~=nil and current~=r.last then
  r.base=current; r.last=nil
 end
 if current==value then return true end
 r.writing=true
 local good,err=pcall(function() o[k]=value end)
 if good then local _,actual=read(o,k); r.last=actual else self.unsupported[o.ClassName..'.'..k]=tostring(err) end
 r.writing=false; return good
end
function State:release(o,k)
 local fields=self.records[o]; if not fields then return end
 local r=fields[k]; if not r then return end
 local ok,current=read(o,k)
 if r.conn then r.conn:Disconnect() end
 if ok and r.last~=nil and current==r.last and current~=r.base then pcall(function() o[k]=r.base end) end
 fields[k]=nil
 if next(fields)==nil then self.records[o]=nil end
end
function State:releaseObject(o)
 local fields=self.records[o]; if not fields then return end
 local keys={}; for k in pairs(fields) do table.insert(keys,k) end
 for _,k in ipairs(keys) do self:release(o,k) end
end
function State:restore()
 local objects={}; for o in pairs(self.records) do table.insert(objects,o) end
 for _,o in ipairs(objects) do self:releaseObject(o) end
end
return State
end)()

local Lamp=(function()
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
end)()

local Projection=(function()
-- Optional local-light approximation for Soft. No camera-space overlays or game material writes.
local Projection={}; Projection.__index=Projection
local axes={Vector3.new(1,0,0),Vector3.new(0,1,0),Vector3.new(0,0,1)}
local edges={1,2,3,4,5,6,7,8,1,3,2,4,5,7,6,8,1,5,2,6,3,7,4,8}
local rows=64
local function plane(part,normal)
 local f=part.CFrame
 local n=f:VectorToObjectSpace(normal)
 local s=part.Size
 if math.abs(n.Z)>0.999 then return f:VectorToWorldSpace(axes[2]),s.X/2,s.Y/2 end
 if math.abs(n.X)>0.999 then return f:VectorToWorldSpace(axes[2]),s.Z/2,s.Y/2 end
 if math.abs(n.Y)>0.999 then return f:VectorToWorldSpace(axes[3]),s.X/2,s.Z/2 end
end
local function projectBox(cache,base,normal,right,up,origin,height,part)
 local size=part.Size*0.5
 local frame=part.CFrame
 local x=frame:VectorToWorldSpace(axes[1])*size.X
 local y=frame:VectorToWorldSpace(axes[2])*size.Y
 local z=frame:VectorToWorldSpace(axes[3])*size.Z
 local d=frame.Position-origin
 local start=cache.count
 for i=0,7 do
  local ray=d+(i%2==0 and -x or x)+(i%4<2 and -y or y)+(i<4 and -z or z)
  local depth=-normal:Dot(ray)
  if depth<0.12 or depth>height+0.65 then return end
  local point=origin+ray*(height/depth)-base
  cache.x[start+i+1]=right:Dot(point)
  cache.y[start+i+1]=up:Dot(point)
 end
 cache.count=start+8
end
-- Intersect the twelve projected edges with each horizontal strip, clipped to the receiver face.
local function raster(cache,halfWidth,halfHeight)
 local xs,ys=cache.x,cache.y
 local x0,y0,x1,y1=halfWidth,halfHeight,-halfWidth,-halfHeight
 for i=1,cache.count do
  x0=math.min(x0,xs[i]); y0=math.min(y0,ys[i]); x1=math.max(x1,xs[i]); y1=math.max(y1,ys[i])
 end
 x0=math.max(-halfWidth,x0); y0=math.max(-halfHeight,y0)
 x1=math.min(halfWidth,x1); y1=math.min(halfHeight,y1)
 local width=x1-x0; local height=y1-y0
 if width<0.12 or height<0.12 or width>24 or height>24 then return end
 local scale=rows/height
 local left,right=cache.left,cache.right
 for i=1,rows do left[i]=x1; right[i]=x0 end
 for offset=0,cache.count-1,8 do
  for i=1,#edges,2 do
   local a,b=offset+edges[i],offset+edges[i+1]
   local yA,yB=(y1-ys[a])*scale,(y1-ys[b])*scale
   if yB<yA then a,b=b,a; yA,yB=yB,yA end
   if yB-yA>0.0001 then
    local slope=(xs[b]-xs[a])/(yB-yA)
    for row=math.max(1,math.ceil(yA+0.5)),math.min(rows,math.floor(yB+0.5)) do
     local x=xs[a]+(row-0.5-yA)*slope
     if x<left[row] then left[row]=x end
     if x>right[row] then right[row]=x end
    end
   end
  end
 end
 return x0,y0,width,height
end
local function makeSlot(parent)
 local p=Instance.new('Part')
 p.Name='VES_SoftProjection'; p.Transparency=1; p.CastShadow=false; p.Anchored=true
 p.CanCollide=false; p.CanTouch=false; p.CanQuery=false
 p:SetAttribute('VisualStudioOwned',true)
 local gui=Instance.new('SurfaceGui')
 gui.Face=Enum.NormalId.Back; gui.AlwaysOnTop=false; gui.LightInfluence=0
 gui.SizingMode=Enum.SurfaceGuiSizingMode.FixedSize; gui.CanvasSize=Vector2.new(256,rows)
 gui.Enabled=false; gui.MaxDistance=92; gui.Parent=p; p.Parent=parent
 return {part=p,gui=gui,bands={},left={},right={},x={},y={}}
end
local function paint(slot,alpha,x0,width)
 local used=0
 local start,finish,previous
 local function finishBand(row)
  if not start then return end
  used=used+1
  local band=slot.bands[used]
  if not band then
   local frame=Instance.new('Frame')
   frame.BorderSizePixel=0; frame.BackgroundColor3=Color3.fromRGB(7,10,17); frame.Parent=slot.gui
   band={frame=frame}; slot.bands[used]=band
  end
  local f=band.frame
  if band.x~=start or band.y~=previous then
   f.Position=UDim2.fromOffset(start,previous-1); band.x=start; band.y=previous
  end
  if band.w~=finish-start or band.h~=row-previous then
   f.Size=UDim2.fromOffset(finish-start,row-previous); band.w=finish-start; band.h=row-previous
  end
  if band.alpha~=alpha then f.BackgroundTransparency=1-alpha; band.alpha=alpha end
  if not f.Visible then f.Visible=true end
 end
 for row=1,rows do
  local a=math.max(0,math.floor((slot.left[row]-x0)*256/width+0.5))
  local b=math.min(256,math.floor((slot.right[row]-x0)*256/width+0.5))
  if a>=b then a=nil; b=nil end
  if start~=a or finish~=b then
   finishBand(row)
   start,finish,previous=a,b,row
  end
 end
 finishBand(rows+1)
 for i=used+1,slot.used or 0 do slot.bands[i].frame.Visible=false end
 slot.used=used
 return used>0
end
local function draw(slot,actor,receiver,normal,pos,alpha)
 local part=actor.part
 local up,halfW,halfH=plane(receiver,normal)
 if not up then return false end
 local right=up:Cross(normal).Unit
 local cf=receiver.CFrame
 local extent=cf:VectorToObjectSpace(normal)
 local size=receiver.Size
 local half=(math.abs(extent.X)*size.X+math.abs(extent.Y)*size.Y+math.abs(extent.Z)*size.Z)*0.5
 local base=cf.Position+normal*half
 local height=(pos-base):Dot(normal)
 if height<0.2 then return false end
 if not actor.rig and slot.gui.Enabled and slot.receiver==receiver and slot.cf==cf and slot.size==size
  and slot.partRef==part and slot.casterCF==part.CFrame and slot.casterSize==part.Size
  and slot.origin==pos and slot.normal==normal and slot.alpha==alpha then return true end
 slot.receiver=nil; slot.partRef=nil
 slot.count=0
 if actor.rig then
  for _,limb in ipairs(actor.limbs) do
   if limb.Parent==actor.rig and limb.Transparency<0.85 and limb.CastShadow then
    projectBox(slot,base,normal,right,up,pos,height,limb)
   end
  end
 else projectBox(slot,base,normal,right,up,pos,height,part) end
 local x0,y0,w,h=raster(slot,halfW,halfH)
 if not x0 or not paint(slot,alpha,x0,w) then return false end
 local center=base+normal*0.014+right*(x0+w*0.5)+up*(y0+h*0.5)
 slot.part.Size=Vector3.new(w,h,0.01)
 slot.part.CFrame=CFrame.fromMatrix(center,right,up,normal)
 slot.receiver=receiver; slot.cf=cf; slot.size=size; slot.normal=normal
 slot.origin=pos; slot.alpha=alpha; slot.partRef=part; slot.casterCF=part.CFrame; slot.casterSize=part.Size
 return true
end
function Projection.new(services,scene)
 return setmetatable({s=services,scene=scene,pool={},sources={},visible=0,update=0,scan=0},Projection)
end
function Projection:clear()
 for _,slot in ipairs(self.pool) do slot.part:Destroy() end
 self.pool={}; self.sources={}; self.visible=0; self.update=0; self.scan=0; self.query=nil
end
local function usable(lamp)
 return lamp.Parent and lamp.Enabled and lamp.Shadows and lamp.Brightness>0 and lamp.Range>2
end
local function nearer(a,b) return a.score<b.score end
function Projection:collect(center,config)
 local world=self.s.Workspace
 local lights={}
 local function offer(l)
  if not usable(l) then return end
  local pos,cf,fixture=Lamp.frame(l)
  if not pos or not fixture then return end
  local dist=(pos-center).Magnitude
  if dist>=math.min(70,l.Range+38) or (#lights==4 and dist>=lights[4].score) then return end
  local index=math.min(4,#lights+1)
  while index>1 and lights[index-1].score>dist do
   lights[index]=lights[index-1]; index=index-1
  end
  lights[index]={lamp=l,pos=pos,frame=cf,fixture=fixture,score=dist}
 end
 for l in pairs(self.scene.lightIndex) do offer(l) end
 local actors={}
 local character=self.s.Players.LocalPlayer.Character
 local root=character and character:FindFirstChild('HumanoidRootPart')
 if not self.query then
  self.query=OverlapParams.new()
  self.query.FilterType=Enum.RaycastFilterType.Exclude
  self.query.MaxParts=48
 end
 for i=1,math.min(4,#lights) do
  local source=lights[i]
  local range=source.lamp.Range
  local function add(part,rig)
   if part==source.fixture then return end
   local delta=part.Position-source.pos
   local distance=delta.Magnitude
   if distance<0.6 or distance>=range-0.25 or Lamp.weight(source.lamp,source.frame,delta)<=0 then return end
   local actor={part=part,rig=rig,lamp=source.lamp,fixture=source.fixture,score=distance+source.score*0.25-(rig and 32 or 0)}
   actors[#actors+1]=actor
  end
  if config.Characters and root and root:IsA('BasePart') then add(root,character) end
  if config.Environment then
   self.query.FilterDescendantsInstances={self.scene.folder,source.fixture,character}
   for _,part in ipairs(world:GetPartBoundsInRadius(source.pos,math.min(20,range),self.query)) do
    if part:IsA('Part') and part.Shape==Enum.PartType.Block and part.CastShadow and part.Anchored and part.Transparency<0.35
     and math.max(part.Size.X,part.Size.Y,part.Size.Z)<=10 and math.min(part.Size.X,part.Size.Y,part.Size.Z)>0.25 then add(part) end
   end
  end
 end
 table.sort(actors,nearer)
 self.sources={}
 local taken={}
 local attempts=0
 for _,actor in ipairs(actors) do
  if attempts>=20 then break end
  if not taken[actor.part] then
   attempts=attempts+1
   actor.params=RaycastParams.new(); actor.params.FilterType=Enum.RaycastFilterType.Exclude
   actor.params.FilterDescendantsInstances={self.scene.folder,actor.fixture,actor.rig or actor.part}
   if actor.rig then
    actor.limbs={}
    for _,limb in ipairs(actor.rig:GetChildren()) do
     if limb:IsA('BasePart') and limb~=root then table.insert(actor.limbs,limb) end
     if #actor.limbs>=18 then break end
    end
   end
   -- A closer light may be behind a wall. Keep looking until a valid receiver is found.
   if self:resolve(actor,config.ProjectionStrength) then
    taken[actor.part]=true; self.sources[#self.sources+1]=actor
    if #self.sources>=8 then break end
   end
  end
 end
end
function Projection:resolve(actor,strength)
 local l=actor.lamp
 if not usable(l) or not actor.part.Parent then return end
 if actor.rig then
  if actor.rig~=self.s.Players.LocalPlayer.Character then return end
 elseif actor.part.Transparency>=0.35 or not actor.part.CastShadow then return end
 local pos,cf,fixture=Lamp.frame(l)
 if not pos or fixture~=actor.fixture then return end
 local delta=actor.part.Position-pos
 local distance=delta.Magnitude
 if distance<0.6 or distance>=l.Range then return end
 local weight=Lamp.weight(l,cf,delta)
 if weight<=0 then return end
 -- One continuous ray excludes the caster. A closer wall blocks the light entirely.
 local hit=self.s.Workspace:Raycast(pos,delta.Unit*l.Range,actor.params)
 if not hit or (hit.Position-pos).Magnitude<=distance+0.05 then return end
 local floor=hit.Instance
 if not floor:IsA('Part') or floor.Shape~=Enum.PartType.Block or floor.Transparency>0.25 then return end
 local falloff=math.clamp(2*(1-(hit.Position-pos).Magnitude/l.Range),0,1)
 local alpha=math.floor(100*strength*weight*falloff*math.min(1,l.Brightness)*math.max(0,-delta.Unit:Dot(hit.Normal))^0.5+0.5)/100
 if alpha<0.025 then return end
 return floor,hit.Normal,pos,alpha
end
function Projection:step(dt)
 self.update=self.update-dt; self.scan=self.scan-dt
 if self.update>0 then return end
 self.update=1/30
 local config=self.scene.config.shadows
 local camera=self.s.Workspace.CurrentCamera
 if not camera or not config.Enabled or not config.GlobalShadows or not config.Artificial or not config.Projected
  or config.ProjectionStrength<=0 or not self.s.Lighting.GlobalShadows or self.scene:styleName()~='Soft' then
  if #self.pool>0 or #self.sources>0 then self:clear() end
  return
 end
 if self.scan<=0 then self:collect(camera.CFrame.Position,config); self.scan=0.38 end
 local n=0
 for _,actor in ipairs(self.sources) do
  local receiver,normal,pos,alpha=self:resolve(actor,config.ProjectionStrength)
  if receiver then
   local slot=self.pool[n+1]
   if not slot then slot=makeSlot(self.scene.folder); self.pool[n+1]=slot end
   if draw(slot,actor,receiver,normal,pos,alpha) then
    if not slot.gui.Enabled then slot.gui.Enabled=true end
    n=n+1
    if n>=3 then break end
   end
  end
 end
 for i=n+1,self.visible do self.pool[i].gui.Enabled=false end
 self.visible=n
end
return Projection
end)()

local players=game:GetService('Players')
local world=game:GetService('Workspace')
local lighting=game:GetService('Lighting')
local run=game:GetService('RunService')
local input=game:GetService('UserInputService')
assert(run:IsClient() and players.LocalPlayer,'Universal Lighting requires a client')
local player=players.LocalPlayer
local pg=player:WaitForChild('PlayerGui')
local id='Gor1K349_UniversalLighting'
local old=pg:FindFirstChild(id)
if old then
 local shutdown=old:FindFirstChild('Shutdown')
 assert(shutdown and shutdown:IsA('BindableFunction'),'Universal Lighting: existing UI has no shutdown handler')
 shutdown:Invoke()
end

local function create(class,props,parent)
 local obj=Instance.new(class)
 for k,v in pairs(props) do obj[k]=v end
 obj.Parent=parent
 return obj
end
local app={settings=settings,enabled=true,connections={},dead=false,collapsed=settings.StartCollapsed}
local services={Players=players,Workspace=world,Lighting=lighting}
local scene={s=services,state=State.new(),lightIndex={},links={},config={shadows={
 Enabled=true,GlobalShadows=true,Artificial=true,Projected=true,ProjectionStrength=0.42,
 Characters=true,Environment=true
}}}
app.scene=scene
local function connect(list,signal,fn) list[#list+1]=signal:Connect(fn) end
local function disconnect(list)
 for i=#list,1,-1 do list[i]:Disconnect(); list[i]=nil end
end
function scene:styleName()
 local ok,style=pcall(function() return lighting.LightingStyle.Name end)
 return ok and style or 'Unknown'
end
function scene:write(_,object,key,value)
 return self.state:write(object,key,value)
end
scene.visibility=Lamp.visibility(scene)
scene.projection=Projection.new(services,scene)

function scene:updateStyle()
 local style=self:styleName()
 local native=style=='Realistic' and settings.Optimize
 local fallback=style=='Soft' and settings.SoftFallback
 self.style=style
 if self.native~=native then
  self.native=native
  if native then
   for lamp in pairs(self.lightIndex) do self.visibility:track(lamp) end
  else self.visibility:clear(true) end
 end
 if self.fallback and not fallback then self.projection:clear() end
 self.fallback=fallback
end
function scene:register(o)
 if not o.Parent or not o:IsDescendantOf(world) then return end
 if o:IsA('Light') then
  if self.lightIndex[o] or o:IsDescendantOf(self.folder) then return end
  self.lightIndex[o]=true
  if self.state:write(o,'Shadows',true) and self.native then self.visibility:track(o) end
 elseif o:IsA('BasePart') and o~=world.Terrain and not o.CastShadow and not o:IsDescendantOf(self.folder) then
  self.state:write(o,'CastShadow',true)
 end
end
function scene:start()
 if self.active then return end
 self.active=true
 self.state:write(lighting,'GlobalShadows',true)
 -- Try once. An engine that disallows LightingStyle keeps its own rendering path.
 pcall(function()
  if lighting.LightingStyle~=Enum.LightingStyle.Realistic then
   self.state:write(lighting,'LightingStyle',Enum.LightingStyle.Realistic)
  end
 end)
 self:updateStyle()
 self.added={}; self.head=1
 connect(self.links,world.DescendantAdded,function(o)
  if not self.active or not (o:IsA('Light') or o:IsA('BasePart')) or o:IsDescendantOf(self.folder) then return end
  if o:IsA('Light') then self:register(o)
  else self.added[#self.added+1]=o end
 end)
 connect(self.links,world.DescendantRemoving,function(o)
  if self.lightIndex[o] then
   self.lightIndex[o]=nil
   self.visibility:remove(o,false)
  end
  if self.state.records[o] then self.state:releaseObject(o) end
 end)
 -- Process the initial snapshot in batches. Only new objects need work after that.
 self.initial=world:GetDescendants(); self.cursor=1
end
function scene:step(dt)
 if not self.active then return end
 local budget=300
 local queue=self.added
 for _=1,math.min(90,#queue-self.head+1) do
  local obj=queue[self.head]
  queue[self.head]=false; self.head=self.head+1
  self:register(obj); budget=budget-1
 end
 if self.head>#queue and self.head>1 then
  self.added={}; self.head=1
 elseif self.head>2048 and self.head>#queue*0.5 then
  local tail={}
  for i=self.head,#queue do tail[#tail+1]=queue[i] end
  self.added=tail; self.head=1
 end
 local items=self.initial
 if items then
  local stop=math.min(self.cursor+budget-1,#items)
  for i=self.cursor,stop do
   local o=items[i]; items[i]=false
   if o:IsA('Light') or o:IsA('BasePart') then self:register(o) end
  end
  self.cursor=stop+1
  if stop>=#items then self.initial=nil end
 end
 if self.fallback then self.projection:step(dt) end
end
function scene:stop()
 self.active=false
 disconnect(self.links)
 self.visibility:clear(false)
 self.projection:clear()
 self.state:restore()
 self.native=false; self.fallback=false
 self.initial=nil; self.added=nil; self.lightIndex={}
end

-- Screen rays and world-space shafts use the actual sun, never a forced time of day.
local sun={pool={},visible=0,elapsed=0,params=RaycastParams.new()}
app.sun=sun
sun.params.FilterType=Enum.RaycastFilterType.Exclude
sun.params.IgnoreWater=true
local screenIntensity={0.025,0.055,0.09}
local shaftOpacity={0.037,0.068,0.105}
local function hasRays(parent,owned)
 if not parent then return false end
 for _,effect in ipairs(parent:GetChildren()) do
  if effect~=owned and effect:IsA('SunRaysEffect') and effect.Enabled and (effect.Intensity or 0)>0 then return true end
 end
 return false
end
function sun:screen(visible,camera)
 local wanted=visible and settings.Sun
 self.existing=wanted and (hasRays(lighting,self.effect) or hasRays(camera,self.effect))
 local on=wanted and not self.existing
 if on and (not self.effect or not self.effect.Parent) then
  self.effect=create('SunRaysEffect',{Name='UniversalSunRays',Enabled=false,Spread=0.72,Intensity=screenIntensity[settings.Strength]},lighting)
 end
 local e=self.effect
 if not e or not e.Parent then return end
 if on and math.abs(e.Intensity-screenIntensity[settings.Strength])>0.00001 then e.Intensity=screenIntensity[settings.Strength] end
 if e.Enabled~=on then e.Enabled=on end
end
function sun:slot(i)
 local entry=self.pool[i]
 if entry and entry.part.Parent then return entry end
 local part=create('Part',{Name='SunShaft',Anchored=true,CanCollide=false,CanTouch=false,
  CanQuery=false,CastShadow=false,Transparency=1,Size=Vector3.new(0.1,0.1,0.1)},scene.folder)
 local a=create('Attachment',{},part)
 local b=create('Attachment',{},part)
 local beam=create('Beam',{Enabled=false,Attachment0=a,Attachment1=b,FaceCamera=true,
  Texture='rbxasset://textures/particles/smoke_main.dds',TextureMode=Enum.TextureMode.Stretch,
  TextureLength=1,TextureSpeed=0,LightEmission=1,LightInfluence=0,Segments=6,
  Width0=2.6,Width1=6.8,Color=ColorSequence.new(Color3.fromRGB(255,239,210))},part)
 entry={part=part,endpoint=b,beam=beam}
 self.pool[i]=entry
 return entry
end
function sun:hide()
 self.visible=0
 for _,slot in ipairs(self.pool) do
  if slot.beam.Enabled then slot.beam.Enabled=false end
 end
end
function sun:stop()
 self:hide()
 for _,slot in ipairs(self.pool) do slot.part:Destroy() end
 self.pool={}
 if self.effect then self.effect:Destroy(); self.effect=nil end
 self.existing=false; self.day=false; self.elapsed=0
end
-- Stable world grid. Each cell keeps its own slot while the camera crosses a boundary.
function sun:draw(camera,dir)
 local eye=camera.CFrame.Position
 if self.camera~=camera or self.character~=player.Character then
  self.camera=camera; self.character=player.Character
  local ignore={scene.folder,camera}
  if self.character then ignore[#ignore+1]=self.character end
  self.params.FilterDescendantsInstances=ignore
 end
 local gx=math.floor(eye.X/24+0.5)
 local gz=math.floor(eye.Z/24+0.5)
 local level=math.floor(eye.Y/12+0.5)*12+5
 self.visible=0
 for x=gx-1,gx+1 do
  for z=gz-1,gz+1 do
   local i=(x%3)*3+z%3+1
   local slot=self:slot(i)
   local phase=x*1.83+z*3.71
   local middle=Vector3.new(x*24+math.sin(phase)*5,level,z*24+math.cos(phase)*5)
   local origin=middle+dir*36
   local delta=eye-origin
   local distance=(delta+dir*math.clamp(-delta:Dot(dir),0,72)).Magnitude
   local fade=math.clamp((distance-4)/7,0,1)*math.clamp((37-(eye-middle).Magnitude)/12,0,1)
   local visible=false
   if fade>0 and not world:Raycast(origin,dir*720,self.params) then
    local hit=world:Raycast(origin,-dir*72,self.params)
    local length=hit and math.min(72,(hit.Position-origin).Magnitude) or 72
    local opacity=math.floor(1000*fade*shaftOpacity[settings.Strength]*math.clamp(dir.Y*6,0,1)+0.5)/1000
    if length>5 and opacity>0 then
     local offset=-dir*length
     if slot.origin~=origin then slot.part.Position=origin; slot.origin=origin end
     if slot.offset~=offset then slot.endpoint.Position=offset; slot.offset=offset end
     if slot.opacity~=opacity then
      slot.beam.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),
       NumberSequenceKeypoint.new(0.22,1-opacity),NumberSequenceKeypoint.new(0.78,1-opacity*0.6),
       NumberSequenceKeypoint.new(1,1)})
      slot.opacity=opacity
     end
     visible=true; self.visible=self.visible+1
    end
   end
   if slot.beam.Enabled~=visible then slot.beam.Enabled=visible end
  end
 end
end
function sun:update()
 local camera=world.CurrentCamera
 local sky=lighting:FindFirstChildOfClass('Sky')
 local dir=lighting:GetSunDirection()
 self.day=camera~=nil and dir.Y>0.02 and (not sky or (sky.CelestialBodiesShown and sky.SunAngularSize>0))
 self:screen(self.day,camera)
 if self.day and settings.Shafts then self:draw(camera,dir) else self:hide() end
end

local palette={
 base=Color3.fromRGB(17,21,28),row=Color3.fromRGB(30,37,48),text=Color3.fromRGB(239,243,249),
 gray=Color3.fromRGB(162,176,193),gold=Color3.fromRGB(255,201,125),mint=Color3.fromRGB(134,221,202)
}
local keys={
 {'Shadows','Тени от ламп и солнца'},
 {'Optimize','Оптимизация за кадром'},
 {'SoftFallback','Проекции в Soft'},
 {'Sun','Экранные лучи'},
 {'Shafts','Объёмные лучи'},
 {'Strength','Сила лучей'}
}
local levels={'Мягкие','Обычные','Яркие'}
local function textObject(parent,button,title,x,y,w,h,size)
 local obj=create(button and 'TextButton' or 'TextLabel',{
  Text=title,Font=Enum.Font.GothamMedium,TextSize=size,TextColor3=palette.text,
  TextXAlignment=Enum.TextXAlignment.Center,BackgroundColor3=palette.row,
  BackgroundTransparency=button and 0 or 1,BorderSizePixel=0,
  Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h)
 },parent)
 if button then create('UICorner',{CornerRadius=UDim.new(0,5)},obj) end
 return obj
end
function app:refresh()
 local status='Исходное освещение'
 if self.enabled then
  local mode=scene.active and (scene.style or '…') or 'Тени игры'
  if scene.fallback then mode=mode..' · проекции' end
  local rays='Лучи игры'
  if settings.Sun or settings.Shafts then
   rays=sun.day and (sun.existing and 'Солнце игры' or 'День') or 'Солнце скрыто'
  end
  if scene.initial then rays='Обработка карты' end
  status=mode..'   /   '..rays
 end
 if self.status.Text~=status then self.status.Text=status end
end
function app:paint()
 for _,item in ipairs(keys) do
  local key=item[1]; local b=self.buttons[key]
  local value=settings[key]
  b.Text=key=='Strength' and levels[value] or (value and 'ВКЛ' or 'ВЫКЛ')
  b.TextColor3=value and palette.mint or palette.gray
 end
 self.compare.Text=self.enabled and 'Вернуть графику игры' or 'Включить эффекты'
 self.compare.TextColor3=palette.gold
 self.collapse.Text=self.collapsed and '+' or '−'
 self.panel.Size=UDim2.fromOffset(304,self.collapsed and 42 or 348)
 self.content.Visible=not self.collapsed
 self:refresh()
end
function app:apply()
 if self.dead then return end
 if self.enabled and settings.Shadows then
  if scene.active then scene:updateStyle() else scene:start() end
 elseif scene.active then scene:stop() end
 if self.enabled and (settings.Sun or settings.Shafts) then sun:update() else sun:stop() end
 self:paint()
end
function app:change(key)
 if self.dead then return end
 if key=='Strength' then settings.Strength=settings.Strength%3+1
 elseif type(settings[key])=='boolean' then settings[key]=not settings[key]
 else return end
 self.enabled=true
 self:apply()
end
function app:quit()
 if self.dead then return end
 self.dead=true
 disconnect(self.connections)
 if self.bound then run:UnbindFromRenderStep(id); self.bound=false end
 scene:stop(); sun:stop()
 if scene.folder then scene.folder:Destroy() end
 if self.gui then self.gui:Destroy() end
end
function app:buildUI()
 local gui=create('ScreenGui',{Name=id,DisplayOrder=61,ResetOnSpawn=false,IgnoreGuiInset=false},pg)
 self.gui=gui
 local shutdown=create('BindableFunction',{Name='Shutdown'},gui)
 shutdown.OnInvoke=function() self:quit() end
 local panel=create('Frame',{Name='Lighting',Position=UDim2.new(1,-316,0,12),
  BackgroundColor3=palette.base,BorderSizePixel=0,ClipsDescendants=true},gui)
 self.panel=panel
 create('UICorner',{CornerRadius=UDim.new(0,9)},panel)
 local scale=create('UIScale',{},panel)
 local function fit()
  local size=gui.AbsoluteSize
  if size.X<1 or size.Y<1 then return end
  local factor=math.min(1,(size.X-18)/304,(size.Y-18)/348)
  scale.Scale=math.max(0.2,factor)
  panel.Position=UDim2.new(1,-math.ceil(304*scale.Scale)-9,0,9)
 end
 connect(self.connections,gui:GetPropertyChangedSignal('AbsoluteSize'),fit)
 fit()
 local function button(parent,title,x,y,w,h,size,fn)
  local b=textObject(parent,true,title,x,y,w,h,size)
  connect(self.connections,b.Activated,fn)
  return b
 end
 local title=textObject(panel,false,'UNIVERSAL  /  LIGHTING',14,3,210,36,13)
 title.TextColor3=palette.gold; title.TextXAlignment=Enum.TextXAlignment.Left
 self.collapse=button(panel,'−',228,7,28,28,17,function()
  self.collapsed=not self.collapsed; self:paint()
 end)
 button(panel,'×',264,7,28,28,18,function() self:quit() end)
 local body=create('Frame',{Name='Controls',BackgroundTransparency=1,Size=UDim2.fromOffset(304,306),
  Position=UDim2.fromOffset(0,42)},panel)
 self.content=body
 self.status=textObject(body,false,'',12,0,280,25,12)
 self.status.TextColor3=palette.gray; self.status.TextXAlignment=Enum.TextXAlignment.Left
 self.buttons={}
 for i,item in ipairs(keys) do
  local key=item[1]
  local y=30+(i-1)*35
  local label=textObject(body,false,item[2],12,y,190,30,13)
  label.TextXAlignment=Enum.TextXAlignment.Left
  local choice=button(body,'',205,y,87,30,12,function() self:change(key) end)
  choice.Name=key; self.buttons[key]=choice
 end
 self.compare=button(body,'',12,245,280,32,13,function()
  self.enabled=not self.enabled; self:apply()
 end)
 local tip=textObject(body,false,settings.Hotkey.Name..'   /   скрыть или показать окно',12,279,280,21,11)
 tip.TextColor3=palette.gray
 connect(self.connections,input.InputBegan,function(key,processed)
  if not processed and not input:GetFocusedTextBox() and key.KeyCode==settings.Hotkey then gui.Enabled=not gui.Enabled end
 end)
end
function app:start()
 self:buildUI()
 scene.folder=create('Folder',{Name=id..'_Effects'},world)
 scene.folder:SetAttribute('VisualStudioOwned',true)
 self:apply()
 local elapsed=0
 connect(self.connections,run.Heartbeat,function(dt)
  if self.dead or not self.enabled then return end
  elapsed=elapsed+dt
  if elapsed>=0.5 then
   elapsed=0
   if scene.active then scene:updateStyle() end
   self:refresh()
  end
  if scene.active then scene:step(dt) end
  if settings.Sun or settings.Shafts then
   sun.elapsed=sun.elapsed+dt
   if sun.elapsed>=0.2 then sun.elapsed=0; sun:update() end
  end
 end)
 run:BindToRenderStep(id,Enum.RenderPriority.Camera.Value+1,function()
  if self.enabled and scene.native and scene.visibility.count>0 then
   scene.visibility:update(world.CurrentCamera)
  end
 end)
 self.bound=true
 -- A standalone Lua environment may expose a placeholder instead of a Roblox script.
 if typeof(script)=='Instance' and script:IsA('LocalScript') then
  connect(self.connections,script.Destroying,function() self:quit() end)
 end
end
local success,reason=pcall(app.start,app)
if not success then app:quit(); error(reason) end
return app
