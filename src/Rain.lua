-- One narrow 3D streak per drop. No atlas or downloaded asset is needed.
local Rain={}; Rain.__index=Rain
local streakUp=Vector3.new(1,0,0)
local origin=Vector3.new()
local moveMode=Enum.BulkMoveMode.FireCFrameChanged
local splashSurfaces={Asphalt=true,Concrete=true,Pavement=true,Cobblestone=true,Water=true}
local function makeRing(parent)
 local carrier=Instance.new('Part')
 carrier.Name='VES_RainImpact'; carrier.Anchored=true; carrier.Transparency=1
 carrier.CanCollide=false; carrier.CanTouch=false; carrier.CanQuery=false; carrier.CastShadow=false
 carrier:SetAttribute('VisualStudioOwned',true)
 local surface=Instance.new('SurfaceGui')
 surface.Enabled=false; surface.AlwaysOnTop=false; surface.Face=Enum.NormalId.Top
 surface.SizingMode=Enum.SurfaceGuiSizingMode.FixedSize; surface.CanvasSize=Vector2.new(96,96)
 surface.MaxDistance=50; surface.LightInfluence=0.35; surface.Parent=carrier
 local circle=Instance.new('Frame'); circle.BackgroundTransparency=1; circle.BorderSizePixel=0
 circle.AnchorPoint=Vector2.new(0.5,0.5); circle.Position=UDim2.fromScale(0.5,0.5); circle.Parent=surface
 local corner=Instance.new('UICorner'); corner.CornerRadius=UDim.new(0.5,0); corner.Parent=circle
 local stroke=Instance.new('UIStroke'); stroke.Thickness=2; stroke.Transparency=1; stroke.Parent=circle
 carrier.Parent=parent
 return {part=carrier,surface=surface,circle=circle,stroke=stroke}
end
function Rain:stepRings(dt,limit)
 self.ringDelay=math.max(0,self.ringDelay-dt)
 for i,ring in ipairs(self.rings) do
  if ring.age then
   ring.age=ring.age+dt
   if i>limit or ring.age>=0.42 or not ring.ground.Parent then
    ring.surface.Enabled=false; ring.age=nil; ring.ground=nil
   else
    local t=ring.age/0.42
    local size=0.12+0.83*t*(2-t)
    ring.circle.Size=UDim2.fromScale(size,size)
    ring.stroke.Transparency=1-ring.alpha*(1-t)*(1-t)
   end
  end
 end
end
function Rain:impact(hit,center,limit,road,opacity,color)
 if self.ringDelay>0 or limit==0 or hit.Normal.Y<0.94 or not splashSurfaces[hit.Material.Name] then return end
 local floor=hit.Instance
 if not floor.Parent or not (floor:IsA('Terrain') or (floor:IsA('BasePart') and floor.Anchored and floor.Transparency<0.4)) then return end
 local distance=(hit.Position-center).Magnitude
 if distance>42 then return end
 for i=1,limit do
  local ring=self.rings[i]
  if not ring then ring=makeRing(self.parent); self.rings[i]=ring end
  if not ring.age then
   self.ringDelay=0.038
   local n=hit.Normal
   local right=n:Cross(Vector3.new(0,0,1)).Unit
   local size=road.RippleScale*(0.76+0.24*math.sin(hit.Position.X))
   ring.part.Size=Vector3.new(size,0.018,size)
   ring.part.CFrame=CFrame.fromMatrix(hit.Position+n*0.032,right,n,right:Cross(n))
   ring.age=0; ring.ground=floor; ring.alpha=opacity*road.Wetness*(1-distance/50)*0.87
   ring.circle.Size=UDim2.fromScale(0.12,0.12)
   ring.stroke.Color=color; ring.stroke.Transparency=1-ring.alpha
   ring.surface.Enabled=true
   break
  end
 end
end
function Rain.new(parent)
 return setmetatable({parent=parent,rings={},ringDelay=0,drops={},moveParts={},moveFrames={},credit=0,count=0},Rain)
end
function Rain:clear()
 self:stepRings(1,0)
 if self.count>0 then
  for _,drop in ipairs(self.drops) do
   if drop.life then drop.hit=nil; drop.life=nil; drop.part.Transparency=1; drop.transparency=1 end
  end
 end
 for i=#self.moveParts,1,-1 do self.moveParts[i]=nil; self.moveFrames[i]=nil end
 self.count=0; self.credit=0; self.center=nil
end
function Rain:destroy()
 for _,ring in ipairs(self.rings) do ring.part:Destroy() end; self.rings={}
 for _,drop in ipairs(self.drops) do drop.part:Destroy() end
 self.drops={}; self.moveParts={}; self.moveFrames={}; self.count=0
end
function Rain:step(dt,center,workspace,params,w,recipe,budget,color,road,ringLimit)
 local limit=math.min(144,math.floor(budget))
 local radius=w.Radius
 if self.center and (center-self.center).Magnitude>radius then self:clear() end
 self.center=center
 while #self.drops>limit do table.remove(self.drops).part:Destroy() end
 if w.Opacity==0 or w.Intensity==0 or w.Rate==0 or w.Speed==0 then self:clear(); return end
 local ripples=road and road.Enabled and road.Ripples and road.Wetness>0 and ringLimit or 0
 if #self.rings>0 then self:stepRings(dt,ripples) end
 local speed=math.max(12,w.Speed*recipe.speed*1.55)
 local life=math.min(w.Lifetime,26/speed)
 local rate=math.min(w.Rate*w.Intensity*recipe.rate,limit/math.max(0.1,life))
 self.credit=math.min(12,self.credit+math.min(dt,0.1)*rate)
 local velocity
 local width=math.clamp(w.Size*0.12,0.014,0.045)
 local jitter=w.Spread*0.045
 local count=0
 local parts,frames=self.moveParts,self.moveFrames
 for i=1,limit do
  local drop=self.drops[i]
  if not drop and self.credit<1 then break end
  if not drop then
   local p=Instance.new('Part'); p.Name='VES_RainStreak'; p.Anchored=true
   p.CanCollide=false; p.CanTouch=false; p.CanQuery=false; p.CastShadow=false
   p.Material=Enum.Material.Neon; p.Transparency=1; p.Parent=self.parent
   drop={part=p,transparency=1}; self.drops[i]=drop
  end
  if drop.life then
   drop.life=drop.life-dt
   if drop.life<=0 then
    if drop.hit and ripples>0 then self:impact(drop.hit,center,ripples,road,w.Opacity,color) end
    drop.hit=nil; drop.life=nil; drop.part.Transparency=1; drop.transparency=1
   else drop.position=drop.position+drop.velocity*dt end
  end
  if not drop.life and self.credit>=1 then
   if not velocity then
    local angle=math.rad(w.Direction)
    local wind=w.Wind*(1+math.sin(os.clock()*0.73)*w.Turbulence)
    velocity=Vector3.new(math.cos(angle)*wind,-speed,math.sin(angle)*wind)
   end
   self.credit=self.credit-1
   local theta=math.random()*math.pi*2
   local distance=radius*math.random()^w.RainNearBias
   local position=center+Vector3.new(math.cos(theta)*distance,4+math.random()*13,math.sin(theta)*distance)
   local v=velocity+Vector3.new((math.random()-0.5)*jitter,(math.random()-0.5)*speed*0.15,(math.random()-0.5)*jitter)
   local length=math.clamp(w.Size*recipe.size*6,0.32,2.5)*(0.7+math.random()*0.6)
   local hit=workspace:Raycast(position,v*life,params)
   local span=hit and math.clamp(((hit.Position-position).Magnitude-length*0.5)/v.Magnitude,0,life) or life
   if span>0.04 then
    drop.hit=ripples>0 and hit or nil; drop.life=span; drop.position=position; drop.velocity=v
    drop.rotation=CFrame.lookAt(origin,v,streakUp)
    local size=Vector3.new(width,width,length)
    if drop.part.Size~=size then drop.part.Size=size end
   end
  end
  if drop.life then
   local delta=drop.position-center
   local distanceSquared=delta:Dot(delta)
   local distanceFade=distanceSquared>=16 and 1 or math.sqrt(distanceSquared)/4
   local fade=math.min(distanceFade,drop.life*14)
   local p=drop.part
   local transparency=1-w.Opacity*0.66*fade
   if drop.color~=color then drop.color=color; p.Color=color end
   if drop.transparency~=transparency then drop.transparency=transparency; p.Transparency=transparency end
   count=count+1
   parts[count]=p; frames[count]=drop.rotation+drop.position
  end
 end
 for i=#parts,count+1,-1 do parts[i]=nil; frames[i]=nil end
 if count>0 then
  if self.bulkAvailable==nil then
   self.bulkAvailable=pcall(workspace.BulkMoveTo,workspace,parts,frames,moveMode)
  elseif self.bulkAvailable then
   workspace:BulkMoveTo(parts,frames,moveMode)
  end
  if not self.bulkAvailable then
   for i,p in ipairs(parts) do p.CFrame=frames[i] end
  end
 end
 self.count=count
end
return Rain
