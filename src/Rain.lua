-- One narrow 3D streak per drop. No atlas or downloaded asset is needed.
local Rain={}; Rain.__index=Rain
local streakUp=Vector3.new(1,0,0)
local origin=Vector3.new()
local moveMode=Enum.BulkMoveMode.FireCFrameChanged
function Rain.new(parent)
 return setmetatable({parent=parent,drops={},moveParts={},moveFrames={},credit=0,count=0},Rain)
end
function Rain:clear()
 if self.count>0 then
  for _,drop in ipairs(self.drops) do
   if drop.life then drop.life=nil; drop.part.Transparency=1; drop.transparency=1 end
  end
 end
 for i=#self.moveParts,1,-1 do self.moveParts[i]=nil; self.moveFrames[i]=nil end
 self.count=0; self.credit=0; self.center=nil
end
function Rain:destroy()
 for _,drop in ipairs(self.drops) do drop.part:Destroy() end
 self.drops={}; self.moveParts={}; self.moveFrames={}; self.count=0
end
function Rain:step(dt,center,workspace,params,w,recipe,budget,color)
 local limit=math.min(144,math.floor(budget))
 local radius=w.Radius
 if self.center and (center-self.center).Magnitude>radius then self:clear() end
 self.center=center
 while #self.drops>limit do table.remove(self.drops).part:Destroy() end
 if w.Opacity==0 or w.Intensity==0 or w.Rate==0 or w.Speed==0 then self:clear(); return end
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
   if drop.life<=0 then drop.life=nil; drop.part.Transparency=1; drop.transparency=1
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
    drop.life=span; drop.position=position; drop.velocity=v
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
