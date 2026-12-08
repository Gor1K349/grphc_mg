-- One narrow 3D streak per drop. No atlas or downloaded asset is needed.
local Rain={}; Rain.__index=Rain
local streakUp=Vector3.new(1,0,0)
function Rain.new(parent)
 return setmetatable({parent=parent,drops={},credit=0,count=0},Rain)
end
function Rain:clear()
 for _,drop in ipairs(self.drops) do
  if drop.life then drop.life=nil; drop.part.Transparency=1 end
 end
 self.count=0; self.credit=0; self.center=nil
end
function Rain:destroy()
 for _,drop in ipairs(self.drops) do drop.part:Destroy() end
 self.drops={}; self.count=0
end
function Rain:step(dt,center,workspace,params,w,recipe,budget,color)
 local limit=math.min(144,math.floor(budget))
 local radius=math.min(w.Radius,50)
 if self.center and (center-self.center).Magnitude>radius then self:clear() end
 self.center=center
 while #self.drops>limit do table.remove(self.drops).part:Destroy() end
 if w.Opacity==0 or w.Intensity==0 or w.Rate==0 or w.Speed==0 then self:clear(); return end
 local speed=math.max(12,w.Speed*recipe.speed*1.55)
 local life=math.min(w.Lifetime,26/speed)
 local rate=math.min(w.Rate*w.Intensity*recipe.rate,limit/math.max(0.1,life))
 self.credit=math.min(12,self.credit+math.min(dt,0.1)*rate)
 local angle=math.rad(w.Direction)
 local wind=w.Wind*(1+math.sin(os.clock()*0.73)*w.Turbulence)
 local velocity=Vector3.new(math.cos(angle)*wind,-speed,math.sin(angle)*wind)
 local count=0
 for i=1,limit do
  local drop=self.drops[i]
  if not drop and self.credit<1 then break end
  if not drop then
   local p=Instance.new('Part'); p.Name='VES_RainStreak'; p.Anchored=true
   p.CanCollide=false; p.CanTouch=false; p.CanQuery=false; p.CastShadow=false
   p.Material=Enum.Material.Neon; p.Transparency=1; p.Parent=self.parent
   drop={part=p}; self.drops[i]=drop
  end
  if drop.life then
   drop.life=drop.life-dt
   if drop.life<=0 then drop.life=nil; drop.part.Transparency=1
   else drop.position=drop.position+drop.velocity*dt end
  end
  if not drop.life and self.credit>=1 then
   self.credit=self.credit-1
   local theta=math.random()*math.pi*2
   local distance=radius*math.random()^0.7
   local position=center+Vector3.new(math.cos(theta)*distance,4+math.random()*13,math.sin(theta)*distance)
   local jitter=w.Spread*0.045
   local v=velocity+Vector3.new((math.random()-0.5)*jitter,(math.random()-0.5)*speed*0.15,(math.random()-0.5)*jitter)
   local length=math.clamp(w.Size*recipe.size*6,0.32,2.5)*(0.7+math.random()*0.6)
   local hit=workspace:Raycast(position,v*life,params)
   local span=hit and math.clamp(((hit.Position-position).Magnitude-length*0.5)/v.Magnitude,0,life) or life
   if span>0.04 then
    drop.life=span; drop.position=position; drop.velocity=v
    local width=math.clamp(w.Size*0.12,0.014,0.045)
    drop.part.Size=Vector3.new(width,width,length)
   end
  end
  if drop.life then
   local distance=(drop.position-center).Magnitude
   local fade=math.min(1,distance/4,drop.life*14)
   local p=drop.part
   p.CFrame=CFrame.lookAt(drop.position,drop.position+drop.velocity,streakUp)
   p.Color=color; p.Transparency=1-w.Opacity*0.66*fade
   count=count+1
  end
 end
 self.count=count
end
return Rain
