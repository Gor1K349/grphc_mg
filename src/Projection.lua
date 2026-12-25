-- Optional local-light approximation for Soft. No camera-space overlays or game material writes.
local Lamp=require(script.Parent.Lamp)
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
function Projection.new(services,scene,emission)
 return setmetatable({s=services,scene=scene,emission=emission,pool={},sources={},visible=0,update=0,scan=0},Projection)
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
  if dist<math.min(70,l.Range+38) then lights[#lights+1]={lamp=l,pos=pos,frame=cf,fixture=fixture,score=dist} end
 end
 for l in pairs(self.scene.lightIndex) do offer(l) end
 for _,l in ipairs(self.emission.lights) do offer(l) end
 table.sort(lights,nearer)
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
