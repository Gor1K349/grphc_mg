-- Local wet-road film and reflected lamp highlights for the JJS test build.
local Cinematic={}; Cinematic.__index=Cinematic
local up=Vector3.new(0,1,0)
local filmTint=Color3.fromRGB(18,30,49)
local function nearer(a,b) return a.distance<b.distance end
local function query()
 local params=RaycastParams.new(); params.FilterType=Enum.RaycastFilterType.Exclude; params.IgnoreWater=false
 return params
end
local roadMaterials={Asphalt=true,Concrete=true,Cobblestone=true,Pavement=true}
local filmTexture='rbxasset://textures/particles/smoke_main.dds'
local Lamp=require(script.Parent.Lamp)
local budgets={
 Performance={film=8,lights=8,glints=4,hz=10},
 Balanced={film=13,lights=12,glints=6,hz=15},
 High={film=18,lights=16,glints=9,hz=20},
 Ultra={film=24,lights=22,glints=14,hz=24},
 ['Maximum Visual Quality']={film=32,lights=32,glints=24,hz=30}
}
local function smooth(a,b,x)
 local t=math.clamp((x-a)/(b-a),0,1)
 return t*t*(3-2*t)
end
local function roadHit(hit)
 if not hit or hit.Normal.Y<0.88 or not roadMaterials[hit.Material.Name] then return false end
 local part=hit.Instance
 if part:IsA('Terrain') then return true end
 return part:IsA('BasePart') and part.Transparency<0.4 and math.min(part.Size.X,part.Size.Z)>=4
end
local lampFrame,visibleDirection=Lamp.frame,Lamp.weight
local function createGlintTexture()
 local size=Vector2.new(64,128)
 local image=assert(game:GetService('AssetService'):CreateEditableImage({Size=size}))
 local ok,content=pcall(function()
  local pixels=buffer.create(64*128*4)
  for y=0,127 do
   local v=(y+0.5)/64-1
   local taper=math.max(0,1-v*v)
   local sway=0.065*math.sin(v*22)+0.035*math.cos(v*43)
   local breakup=0.63+0.23*math.sin(v*84)+0.14*math.cos(v*147)
   for x=0,63 do
    local u=(x+0.5)/32-1-sway
    local core=math.exp(-u*u*(6+8*math.abs(v)))
    local halo=math.exp(-u*u*3)*0.18
    local alpha=smooth(0,0.42,taper)*math.exp(-v*v*2.7)*smooth(0,0.24,1-math.abs(u))
    local index=(y*64+x)*4
    buffer.writeu32(pixels,index,0xFFFFFF)
    buffer.writeu8(pixels,index+3,math.floor(255*math.clamp((halo+core*breakup)*alpha,0,1)+0.5))
   end
  end
  image:WritePixelsBuffer(Vector2.new(0,0),size,pixels)
  return Content.fromObject(image)
 end)
 if not ok then image:Destroy(); error(content) end
 return image,content
end
local function createFilmTexture()
 local size=Vector2.new(80,80)
 local image=assert(game:GetService('AssetService'):CreateEditableImage({Size=size}))
 local ok,content=pcall(function()
  local bytes=buffer.create(80*80*4)
  for row=0,79 do
   local y=(row-39.5)/40
   for col=0,79 do
    local x=(col-39.5)/40
    local n=math.noise(x*2.6,y*2.2,1.4)+0.33*math.noise(x*9,y*10,8.1)
    local d=x*x+y*y+0.35*n
    local bank=1-smooth(0.32,0.75,d)
    local core=1-smooth(0.24,0.32,d)
    local edge=1-smooth(0.77,1,math.max(math.abs(x),math.abs(y)))
    local alpha=edge*(0.52*bank+0.32*core+0.14*(1-smooth(0.5,1.1,d)))
    buffer.writeu32(bytes,(row*80+col)*4,0xFFFFFF+math.floor(255*alpha)*16777216)
   end
  end
  image:WritePixelsBuffer(Vector2.new(0,0),size,bytes)
  return Content.fromObject(image)
 end)
 if not ok then image:Destroy(); error(content) end
 return image,content
end
local function makePatch(parent,name,content)
 local part=Instance.new('Part')
 part.Name=name; part.Anchored=true; part.CanCollide=false; part.CanTouch=false; part.CanQuery=false
 part.CastShadow=false; part.Transparency=1
 local surface=Instance.new('SurfaceGui')
 surface.Face=Enum.NormalId.Top; surface.AlwaysOnTop=false; surface.LightInfluence=0; surface.Brightness=1
 surface.SizingMode=Enum.SurfaceGuiSizingMode.FixedSize; surface.CanvasSize=Vector2.new(96,96)
 surface.Enabled=false; surface.MaxDistance=340; surface.Parent=part
 local label=Instance.new('ImageLabel')
 label.BackgroundTransparency=1; label.Size=UDim2.fromScale(1,1); label.Image=filmTexture
 if content then pcall(function() label.ImageContent=content end) end
 label.Parent=surface
 part:SetAttribute('VisualStudioOwned',true); part.Parent=parent
 return {part=part,surface=surface,label=label}
end
local function render(patch,hit,direction,width,length,color,alpha)
 local normal=hit.Normal
 local tangent=direction-normal*direction:Dot(normal)
 if tangent.Magnitude<0.05 then patch.surface.Enabled=false; return false end
 tangent=tangent.Unit
 local right=tangent:Cross(normal)
 local base=hit.Instance
 if base:IsA('Part') and base.Shape==Enum.PartType.Block then
  local localPoint=base.CFrame:PointToObjectSpace(hit.Position)
  local tangentLocal=base.CFrame:VectorToObjectSpace(tangent)
  local rightLocal=base.CFrame:VectorToObjectSpace(right)
  local halfX=base.Size.X*0.5-math.abs(localPoint.X)-0.04
  local halfZ=base.Size.Z*0.5-math.abs(localPoint.Z)-0.04
  local takeX=(math.abs(tangentLocal.X)*length+math.abs(rightLocal.X)*width)*0.5
  local takeZ=(math.abs(tangentLocal.Z)*length+math.abs(rightLocal.Z)*width)*0.5
  local fit=math.min(1,halfX/math.max(0.01,takeX),halfZ/math.max(0.01,takeZ))
  width=width*fit; length=length*fit
 end
 if alpha<0.015 or width<0.2 or length<0.4 then patch.surface.Enabled=false; return false end
 local size=Vector3.new(width,0.02,length)
 local pose=CFrame.fromMatrix(hit.Position+normal*0.026,right,normal,-tangent)
 if patch.size~=size then patch.part.Size=size; patch.size=size end
 if patch.pose~=pose then patch.part.CFrame=pose; patch.pose=pose end
 if patch.label.ImageColor3~=color then patch.label.ImageColor3=color end
 local transparency=1-math.clamp(alpha,0,0.95)
 if patch.opacity~=transparency then patch.label.ImageTransparency=transparency; patch.opacity=transparency end
 if not patch.surface.Enabled then patch.surface.Enabled=true end
 return true
end
function Cinematic.new(services,scene)
 return setmetatable({s=services,scene=scene,params=query(),film={},glints={},sources={},filmVisible=0,glintsVisible=0},Cinematic)
end
function Cinematic:clear()
 for _,patch in pairs(self.film) do patch.part:Destroy() end
 for _,patch in pairs(self.glints) do patch.part:Destroy() end
 self.film={}; self.glints={}; self.sources={}; self.filmVisible=0; self.glintsVisible=0
 if self.filmImage then self.filmImage:Destroy(); self.filmImage=nil end
 self.filmContent=nil; self.filmAttempted=false; self.previousCenter=nil; self.previousLook=nil
 if self.glintImage then self.glintImage:Destroy(); self.glintImage=nil end
 self.glintContent=nil; self.textureAttempted=false; self.ranked=nil; self.grid=nil; self.samples=nil
 self.clock=0; self.scanAt=0; self.filmAt=0; self.updateAt=0; self.character=nil; self.filterReady=false
 self.config=nil
end
function Cinematic:configure(config)
 self.config=config.cinematic
 self.budget=budgets[config.performance.Profile] or budgets.High
 if not self.config.Enabled then self:clear(); return end
 self.clock=self.clock or 0; self.scanAt=0; self.filmAt=0; self.updateAt=0
end
function Cinematic:scanLamps(center,radius,look)
 local ranked=self.ranked or {}; self.ranked=ranked
 local count=0
 for lamp in pairs(self.scene.lightIndex) do
  if lamp.Parent and lamp.Enabled and lamp.Brightness>0 and lamp.Range>2 then
   local pos=lampFrame(lamp)
   if pos then
    local delta=pos-center; local distance=delta:Dot(delta)
    if distance<radius*radius and math.abs(delta.Y)<65 then
     local forward=look and delta:Dot(look) or 0
     if forward>-10 then
      count=count+1
      local entry=ranked[count] or {}; ranked[count]=entry
      entry.lamp=lamp; entry.pos=pos; entry.distance=distance-0.52*math.max(0,forward)^2
     end
    end
   end
  end
 end
 for i=#ranked,count+1,-1 do ranked[i]=nil end
 table.sort(ranked,nearer)
 local limit=math.min(self.budget.lights,count)
 for i=#self.sources,limit+1,-1 do self.sources[i]=nil end
 if #ranked==0 then return end
 local beneathCamera=self.s.Workspace:Raycast(center,Vector3.new(0,-42,0),self.params)
 local cameraFloor=beneathCamera and beneathCamera.Position.Y or center.Y-6
 for i=1,limit do
  local lamp=ranked[i].lamp
  local position=ranked[i].pos
  local hit=self:sampleRoad(position.X,position.Z,position.Y,-0.15,42)
  local source=self.sources[i] or {}; self.sources[i]=source
  source.lamp=lamp; source.position=position; source.ground=hit and hit.Position.Y or cameraFloor; source.cameraFloor=cameraFloor
 end
end
function Cinematic:sampleRoad(x,z,y,above,depth)
 local hit=self.s.Workspace:Raycast(Vector3.new(x,y+above,z),Vector3.new(0,-depth,0),self.params)
 if roadHit(hit) then return hit end
end
function Cinematic:sheltered(hit,params)
 if not self.config.Shelter then return false end
 params=params or self.params
 local roof=self.s.Workspace:Raycast(hit.Position+up*0.15,up*54,params)
 if not roof then return false end
 local obj=roof.Instance
 return obj:IsA('Terrain') or (obj:IsA('BasePart') and obj.Transparency<0.65 and obj.Size.X*obj.Size.Z>8)
end
function Cinematic:updateFilm(center,config)
 local spacing=math.max(7,config.Radius*0.21)
 local gridX=math.floor(center.X/spacing)
 local gridZ=math.floor(center.Z/spacing)
 -- The grid is world-anchored. Cache only its math, never previous hits or occluders.
 if not self.grid or gridX~=self.gridX or gridZ~=self.gridZ or config.Radius~=self.gridRadius then
  self.gridX=gridX; self.gridZ=gridZ; self.gridRadius=config.Radius
  self.grid=self.grid or {}
  local index=0
  for ix=gridX-4,gridX+4 do
   for iz=gridZ-4,gridZ+4 do
    index=index+1
    local sample=self.grid[index] or {}; self.grid[index]=sample
    local phase=ix*12.9898+iz*78.233
    local sin,cos=math.sin(phase),math.cos(phase)
    sample.x=(ix+0.5+sin*0.28)*spacing
    sample.z=(iz+0.5+math.cos(phase*1.21)*0.28)*spacing
    sample.opacity=0.29+0.11*sin; sample.width=0.65+0.22*cos; sample.length=1.05+0.25*math.sin(phase*3)
    sample.direction=Vector3.new(cos,0,sin)
   end
  end
  self.samples=nil
 end
 if not self.samples or self.sampleX~=center.X or self.sampleZ~=center.Z then
  local sorted=self.samples or {}
  local count=0
  for _,sample in ipairs(self.grid) do
   local dx,dz=sample.x-center.X,sample.z-center.Z
   local distance=dx*dx+dz*dz
   if distance<(config.Radius*0.9)^2 then
    count=count+1; sample.distance=distance; sorted[count]=sample
   end
  end
  for i=#sorted,count+1,-1 do sorted[i]=nil end
  table.sort(sorted,nearer)
  self.samples=sorted; self.sampleX=center.X; self.sampleZ=center.Z
 end
 local candidates=self.samples
 local visible=0
 for i,sample in ipairs(candidates) do
  if i>self.budget.film*2 then break end
  local hit=self:sampleRoad(sample.x,sample.z,center.Y,3,42)
  if hit and not self:sheltered(hit) then
   local patch=self.film[visible+1]
   if not self.filmAttempted then
    self.filmAttempted=true
    local ok,image,content=pcall(createFilmTexture)
    if ok then self.filmImage=image; self.filmContent=content end
   end
   if not patch then patch=makePatch(self.scene.folder,'VES_WetRoad',self.filmContent); self.film[visible+1]=patch end
   local opacity=config.Wetness*sample.opacity*(1-smooth(config.Radius*0.52,config.Radius,math.sqrt(sample.distance)))
   if render(patch,hit,sample.direction,config.PuddleSize*sample.width,config.PuddleSize*sample.length,filmTint,opacity) then
    visible=visible+1
    if visible>=self.budget.film then break end
   end
  end
 end
 for i=visible+1,#self.film do self.film[i].surface.Enabled=false end
 self.filmVisible=visible
end
function Cinematic:glint(source,center,config)
 local lamp=source.lamp
 if not lamp.Parent or not lamp.Enabled then return end
 local position,frame,fixture=lampFrame(lamp)
 if not position then return end
 local ground=source.ground
 if source.position~=position then
  local under=self:sampleRoad(position.X,position.Z,position.Y,-0.15,42)
  ground=under and under.Position.Y or source.cameraFloor
 end
 if not ground then return end
 local eyeHeight=center.Y-ground; local lightHeight=position.Y-ground
 if eyeHeight<=0.35 or lightHeight<=0.4 then return end
 local intersection=center+(position-center)*(eyeHeight/(eyeHeight+lightHeight))
 local hit=self:sampleRoad(intersection.X,intersection.Z,ground,4.5,12)
 if not hit then return end
 if math.abs(hit.Position.Y-ground)>0.75 then
  local corrected=hit.Position.Y
  eyeHeight=center.Y-corrected; lightHeight=position.Y-corrected
  if eyeHeight<=0.35 or lightHeight<=0.4 then return end
  intersection=center+(position-center)*(eyeHeight/(eyeHeight+lightHeight))
  hit=self:sampleRoad(intersection.X,intersection.Z,corrected,2,4)
  if not hit then return end
 end
 local delta=hit.Position-position
 local distance=delta.Magnitude
 if distance>lamp.Range or distance<0.4 then return end
 local cone=visibleDirection(lamp,frame,delta)
 if cone<=0 then return end
 local view=center-hit.Position; local length=view.Magnitude
 local normal=hit.Normal
 if length<1 or length>config.Radius or view:Dot(normal)<=0 then return end
 -- Resolve the reflection on the receiving surface and reject blocked paths.
 local elevation=math.asin(math.clamp(view.Unit:Dot(normal),0,1))
 local alpha=config.GlintStrength*config.Wetness*cone*(1-smooth(0.46,1,distance/lamp.Range))
 alpha=alpha*(1-smooth(0.38,1.16,elevation))*(1-smooth(config.Radius*0.7,config.Radius,length))*math.clamp(lamp.Brightness*0.65,0,1.4)
 if alpha<0.015 then return end
 if not source.blockers or source.fixture~=fixture or source.character~=self.character then
  source.blockers=source.blockers or query(); source.roof=source.roof or query()
  source.fixture=fixture; source.character=self.character
  local excluded={self.scene.folder}
  if fixture then excluded[2]=fixture end
  source.blockers.FilterDescendantsInstances=excluded
  if self.character then excluded[#excluded+1]=self.character end
  source.roof.FilterDescendantsInstances=excluded
 end
 if self:sheltered(hit,source.roof) then return end
 if self.s.Workspace:Raycast(position+delta.Unit*0.07,delta.Unit*(distance-0.15),source.blockers) then return end
 local width=config.GlintWidth*math.clamp(0.65+lightHeight/30,0.65,1.45)
 local span=config.GlintLength*math.clamp(1.3-elevation,0.6,1.3)
 return hit,view,width,span,alpha
end
function Cinematic:step(dt)
 local config=self.config
 if not config then return end
 self.clock=self.clock+dt
 if self.clock<self.updateAt then return end
 self.updateAt=self.clock+1/self.budget.hz
 local camera=self.s.Workspace.CurrentCamera
 if not camera then
  for _,patch in pairs(self.film) do patch.surface.Enabled=false end
  for _,patch in pairs(self.glints) do patch.surface.Enabled=false end
  self.filmVisible=0; self.glintsVisible=0; self.filmAt=0; self.scanAt=0; return
 end
 local center=camera.CFrame.Position
 local look=camera.CFrame.LookVector
 local moved=not self.previousCenter or (center-self.previousCenter).Magnitude>config.Radius*0.22
 if moved then self.filmAt=0 end
 if moved or (look and self.previousLook and look:Dot(self.previousLook)<0.7) then self.scanAt=0 end
 local character=self.s.Players.LocalPlayer.Character
 if not self.filterReady or self.character~=character then
  self.params.FilterDescendantsInstances=character and {self.scene.folder,character} or {self.scene.folder}
  self.character=character; self.filterReady=true
 end
 if config.Wetness<=0 then
  for _,patch in ipairs(self.film) do if patch.surface.Enabled then patch.surface.Enabled=false end end
  for _,patch in ipairs(self.glints) do if patch.surface.Enabled then patch.surface.Enabled=false end end
  self.filmVisible=0; self.glintsVisible=0; return
 end
 if self.clock>=self.filmAt then
  self.filmAt=self.clock+0.48; self.previousCenter=center
  self:updateFilm(center,config)
 end
 if config.GlintStrength>0 and config.Wetness>0 and self.clock>=self.scanAt then
  self.scanAt=self.clock+0.52; self.previousLook=look
  self:scanLamps(center,config.Radius,look)
 end
 local visible=0
 if config.GlintStrength>0 and config.Wetness>0 then
  for _,source in ipairs(self.sources) do
   local hit,direction,width,length,alpha=self:glint(source,center,config)
   if hit then
    local patch=self.glints[visible+1]
    if not patch then
     if not self.textureAttempted then
      self.textureAttempted=true
      local ok,image,content=pcall(createGlintTexture)
      if ok then self.glintImage=image; self.glintContent=content end
     end
     patch=makePatch(self.scene.folder,'VES_WetLampHighlight',self.glintContent)
     self.glints[visible+1]=patch
    end
    if render(patch,hit,direction,width,length,source.lamp.Color,alpha) then
     visible=visible+1
     if visible>=math.min(config.MaxGlints,self.budget.glints) then break end
    end
   end
  end
 end
 for i=visible+1,#self.glints do self.glints[i].surface.Enabled=false end
 self.glintsVisible=visible
end
return Cinematic
