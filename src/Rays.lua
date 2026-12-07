local Emission=require(script.Parent.Emission)
local Scene=require(script.Parent.Scene)
local Rays={}; Rays.__index=Rays
function Rays.new(s,scene,emission) return setmetatable({s=s,scene=scene,emission=emission,pool={},acc=0,cursor=0},Rays) end
function Rays:clear() for _,e in ipairs(self.pool) do e.p:Destroy() end; self.pool={} end
function Rays:configure(c) self.config=c.rays; self.acc=1 end
local function direction(light,i)
 local parent=light.Parent
 if light:IsA('SpotLight') or light:IsA('SurfaceLight') then
  local face=light.Face and light.Face.Name or 'Front'
  local vectors={Front=Vector3.new(0,0,-1),Back=Vector3.new(0,0,1),Top=Vector3.new(0,1,0),Bottom=Vector3.new(0,-1,0),Right=Vector3.new(1,0,0),Left=Vector3.new(-1,0,0)}
  local base=vectors[face] or vectors.Front
  if parent and parent:IsA('Attachment') then return parent.WorldCFrame:VectorToWorldSpace(base) end
  if parent and parent:IsA('BasePart') then return parent.CFrame:VectorToWorldSpace(base) end
 end
 local a=i*2.399963; local y=((i*0.381966)%1)*1.4-0.7
 return Vector3.new(math.cos(a),y,math.sin(a)).Unit
end
function Rays:step(dt)
 local v=self.config; if not v or (not v.Sun and not v.Lights) then if #self.pool>0 then self:clear() end; return end
 self.acc=self.acc+dt; if self.acc<1/v.UpdateHz then return end; self.acc=0
 local camera=self.s.Workspace.CurrentCamera; if not camera then return end
 local center=camera.CFrame.Position
 local lamps={}
 if v.Lights then
  for l in pairs(self.scene.lightIndex) do if l.Parent and l.Enabled then local pos=Emission.position(l); if pos and (pos-center).Magnitude<v.Radius then lamps[#lamps+1]=l end end end
  for _,l in ipairs(self.emission.lights) do lamps[#lamps+1]=l end
  table.sort(lamps,function(a,b) return (Emission.position(a)-center).Magnitude<(Emission.position(b)-center).Magnitude end)
 end
 while #self.pool>v.Count do self.pool[#self.pool].p:Destroy(); table.remove(self.pool) end
 while #self.pool<v.Count do
  local p=Instance.new('Part'); p.Name='VES_LightShaft'; p.Anchored=true; p.CanCollide=false; p.CanTouch=false; p.CanQuery=false; p.CastShadow=false; p.Transparency=1; p.Size=Vector3.new(0.1,0.1,0.1); p.Parent=self.scene.folder
  local a=Instance.new('Attachment'); a.Parent=p; local b=Instance.new('Attachment'); b.Parent=p
  local beam=Instance.new('Beam'); beam:SetAttribute('VisualStudioOwned',true); beam.Attachment0=a; beam.Attachment1=b; beam.FaceCamera=true; beam.Texture='rbxasset://textures/particles/smoke_main.dds'; beam.TextureMode=Enum.TextureMode.Stretch; beam.TextureLength=1; beam.TextureSpeed=0; beam.LightEmission=1; beam.LightInfluence=0; beam.Segments=6; beam.Parent=p
  self.pool[#self.pool+1]={p=p,a=a,b=b,beam=beam}
 end
 -- Refresh a bounded subset each tick. Other beams retain their last result.
 for _=1,math.min(8,#self.pool) do
  self.cursor=self.cursor%#self.pool+1; local i=self.cursor; local entry=self.pool[i]
  local sun=v.Sun and (not v.Lights or #lamps==0 or i%2==0)
  local start,dir,color,source
  local params=RaycastParams.new(); params.FilterType=Enum.RaycastFilterType.Exclude
  local exclude={self.scene.folder}; local ch=self.s.Players.LocalPlayer.Character; if ch then exclude[#exclude+1]=ch end
  if sun then
   dir=-self.s.Lighting:GetSunDirection()
   if dir.Y< -0.02 then
    local offset=Vector3.new(math.cos(i*2.4)*v.Radius*0.5,10,math.sin(i*2.4)*v.Radius*0.5)
    start=center+offset-dir*v.Length*0.5; color=Scene.rgb(v.SunColor)
   end
  elseif #lamps>0 then
   source=lamps[(i-1)%#lamps+1]; start=Emission.position(source); dir=direction(source,i); color=source.Color
   local parent=source.Parent; if parent then exclude[#exclude+1]=parent end
  end
  params.FilterDescendantsInstances=exclude
  if start and dir then
   local hit=self.s.Workspace:Raycast(start,dir*v.Length,params)
   local length=hit and math.min(v.Length,(hit.Position-start).Magnitude) or v.Length
   local mid=start+dir*length*0.5
   local visible=length>2 and (mid-center).Magnitude>v.NearFade
   if sun then
    local sky=self.s.Workspace:Raycast(start,-dir*v.Length,params)
    if sky then visible=false end
   end
   entry.p.Position=start; entry.a.Position=Vector3.new(); entry.b.Position=dir*length
   entry.beam.Color=ColorSequence.new(color); entry.beam.Width0=sun and v.Width*0.5 or 0.15; entry.beam.Width1=v.Width
   entry.beam.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(0.16,1-v.Opacity),NumberSequenceKeypoint.new(0.7,1-v.Opacity*0.65),NumberSequenceKeypoint.new(1,1)})
   entry.beam.Enabled=visible
  else entry.beam.Enabled=false end
 end
end
return Rays
