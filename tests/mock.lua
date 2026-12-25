-- Minimal deterministic engine doubles. Not a renderer or an executor emulator.
math.clamp=function(x,a,b) return math.min(b,math.max(a,x)) end
warn=function(...) print('WARN',...) end
local function signal()
 local s={list={}}
 function s:Connect(fn) local conn={Connected=true}; function conn:Disconnect() self.Connected=false end; self.list[#self.list+1]={conn,fn}; return conn end
 function s:Fire(...) local copy={table.unpack(self.list)}; for _,c in ipairs(copy) do if c[1].Connected then c[2](...) end end end
 return s
end
function typeof(x) return type(x)=='table' and rawget(x,'_type') or type(x) end
local vectorMT={}
function vectorMT.__index(v,k)
 if k=='Unit' then local len=math.sqrt(v.X*v.X+v.Y*v.Y+v.Z*v.Z); return Vector3.new(v.X/len,v.Y/len,v.Z/len) end
 if k=='Magnitude' then return math.sqrt(v.X*v.X+v.Y*v.Y+(v.Z or 0)^2) end
 if k=='Lerp' then return function(a,b,t) return a+(b-a)*t end end
 if k=='Dot' then return function(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end end
 if k=='Cross' then return function(a,b) return Vector3.new(a.Y*b.Z-a.Z*b.Y,a.Z*b.X-a.X*b.Z,a.X*b.Y-a.Y*b.X) end end
end
local function vec(x,y,z,kind) return setmetatable({_type=kind or 'Vector3',X=x or 0,Y=y or 0,Z=z or 0},vectorMT) end
function vectorMT.__add(a,b) return vec(a.X+b.X,a.Y+b.Y,a.Z+b.Z,a._type) end
function vectorMT.__sub(a,b) return vec(a.X-b.X,a.Y-b.Y,a.Z-b.Z,a._type) end
function vectorMT.__mul(a,b) return vec(a.X*b,a.Y*b,a.Z*b,a._type) end
local frameMT={}
function frameMT.__add(cf,offset)
 return setmetatable({Position=cf.Position+offset,LookVector=cf.LookVector},frameMT)
end
CFrame={lookAt=function(position,target) return setmetatable({Position=position,LookVector=(target-position).Unit},frameMT) end,
 fromMatrix=function(position,right,up,back) return setmetatable({Position=position,LookVector=-back},frameMT) end}
function vectorMT.__unm(a) return vec(-a.X,-a.Y,-a.Z,a._type) end
function vectorMT.__eq(a,b) return a.X==b.X and a.Y==b.Y and a.Z==b.Z end
Vector3={new=function(x,y,z) return vec(x,y,z) end}; Vector2={new=function(x,y) return vec(x,y,0,'Vector2') end}
local colorMT={}
colorMT.__index={Lerp=function(a,b,t) return Color3.new(a.R+(b.R-a.R)*t,a.G+(b.G-a.G)*t,a.B+(b.B-a.B)*t) end}
colorMT.__eq=function(a,b) return a.R==b.R and a.G==b.G and a.B==b.B end
Color3={new=function(r,g,b) return setmetatable({_type='Color3',R=r or 0,G=g or 0,B=b or 0},colorMT) end}
Color3.fromRGB=function(r,g,b) return Color3.new(r/255,g/255,b/255) end
UDim={new=function(s,o) return {Scale=s or 0,Offset=o or 0} end}
UDim2={new=function(sx,ox,sy,oy) return {_type='UDim2',X=UDim.new(sx,ox),Y=UDim.new(sy,oy)} end}
UDim2.fromOffset=function(x,y) return UDim2.new(0,x,0,y) end
UDim2.fromScale=function(x,y) return UDim2.new(x,0,y,0) end
Enum=setmetatable({}, {__index=function(e,k)
 local category=setmetatable({}, {__index=function(t,key) local v={Name=key,_type='EnumItem'}; rawset(t,key,v); return v end})
 rawset(e,k,category); return category
end})
Enum.RenderPriority.Camera.Value=200
NumberRange={new=function(a,b) return {Min=a,Max=b or a} end}
NumberSequenceKeypoint={new=function(t,v) return {Time=t,Value=v} end}
NumberSequence={new=function(a) return {_type='NumberSequence',data=a} end}
ColorSequence={new=function(a,b) return {_type='ColorSequence',a=a,b=b,Keypoints={{Value=a}}} end}
TweenInfo={new=function(...) return {...} end}; OverlapParams={new=function() return {} end}; RaycastParams={new=function() return {} end}
local methods={}; local instMT={}; local nextId=0
local signals={InputBegan=true,InputChanged=true,InputEnded=true,MouseEnter=true,MouseLeave=true,Activated=true,FocusLost=true,ChildAdded=true,DescendantAdded=true,DescendantRemoving=true}
local guiClasses={Frame=true,TextBox=true,TextButton=true,ImageLabel=true,TextLabel=true,ScrollingFrame=true}
local postClasses={BloomEffect=true,BlurEffect=true,DepthOfFieldEffect=true,SunRaysEffect=true,ColorCorrectionEffect=true,ColorGradingEffect=true}
local lightClasses={PointLight=true,SpotLight=true,SurfaceLight=true}
local function fireAncestor(o,event,child)
 while o do o[event]:Fire(child); o=o.Parent end
end
function instMT.__index(o,k)
 if methods[k] then return methods[k] end
 if k=='CFrame' and o.ClassName=='Camera' and o._props.CFrame and o._props.CFrame.LookVector then return o._props.CFrame end
 if k=='CFrame' or k=='WorldCFrame' then return {Position=o.Position,LookVector=Vector3.new(0,0,-1),VectorToWorldSpace=function(_,v) return v end,VectorToObjectSpace=function(_,v) return v end,PointToObjectSpace=function(_,v) return v-o.Position end,PointToWorldSpace=function(_,v) return o.Position+v end} end
 if k=='WorldPosition' then return o.Parent and o.Parent.Position+o.Position or o.Position end
 if k=='AbsoluteSize' then
  if o.ClassName=='ScreenGui' then return Vector2.new(1280,800) end
  local parent=o.Parent; local size=parent and parent.AbsoluteSize or Vector2.new(1280,800)
  local s=o.Size; if typeof(s)=='UDim2' then return Vector2.new(size.X*s.X.Scale+s.X.Offset,size.Y*s.Y.Scale+s.Y.Offset) end
  return Vector2.new(100,100)
 end
 if k=='AbsolutePosition' then
  local p=o.Parent; local pos=p and p.AbsolutePosition or Vector2.new(0,0); local size=p and p.AbsoluteSize or Vector2.new(1280,800); local s=o.Position
  if typeof(s)=='UDim2' then return Vector2.new(pos.X+size.X*s.X.Scale+s.X.Offset,pos.Y+size.Y*s.Y.Scale+s.Y.Offset) end
  return pos
 end
 return o._props[k]
end
function instMT.__newindex(o,k,v)
 if k=='Parent' then
  local old=o._props.Parent; if old==v then return end
  if old then fireAncestor(old,'DescendantRemoving',o); for i,c in ipairs(old._children) do if c==o then table.remove(old._children,i); break end end end
  o._props.Parent=v
  if v then table.insert(v._children,o); v.ChildAdded:Fire(o); fireAncestor(v,'DescendantAdded',o) end
 else
  if k=='LightingStyle' and o._props.RefuseStyle then
   o._props.attempts=(o._props.attempts or 0)+1
   if o._props.RefuseStyle=='ignore' then return end
   error('LightingStyle cannot be assigned')
  end
  -- Detect a known engine type error instead of accepting all values silently.
  if k=='EmissionDirection' then assert(typeof(v)=='EnumItem','EmissionDirection expects EnumItem') end
  o._props[k]=v
 end
 if o._signals[k] then o._signals[k]:Fire() end
end
Instance={new=function(class)
 nextId=nextId+1
 local defaults={Name=class,ClassName=class,Enabled=true,Visible=true,Size=guiClasses[class] and UDim2.fromOffset(100,30) or Vector3.new(4,1,4),Position=guiClasses[class] and UDim2.new() or Vector3.new(),Transparency=0,Rate=0,LightEmission=0,BackgroundTransparency=0,Text='',Material=Enum.Material.Plastic,Color=Color3.new(1,1,1),Brightness=1,Range=8,Angle=90,Shadows=false,CastShadow=false,Reflectance=0,TintColor=Color3.new(1,1,1),Density=0,Cover=0,Offset=0,Haze=0,Glare=0,Decay=Color3.new(),SkyboxOrientation=Vector3.new(),SunAngularSize=11,MoonAngularSize=11,StarCount=3000,CelestialBodiesShown=true}
 if class=='DepthOfFieldEffect' then defaults.FocusDistance=0.05 end
 if class=='Camera' then
  defaults.FieldOfView=70
  defaults.ViewportSize=Vector2.new(1280,800)
  defaults.WorldToViewportPoint=function() return Vector3.new(640,400,1000),true end
 end
 for _,face in ipairs({'Bk','Dn','Ft','Lf','Rt','Up'}) do defaults['Skybox'..face]='rbxasset://textures/sky/sky512_'..string.lower(face)..'.tex' end
 for k in pairs(signals) do defaults[k]=signal() end
 return setmetatable({_type='Instance',_props=defaults,_signals={},_children={},_attrs={},_id=nextId},instMT)
end}
function methods:IsA(class)
 return self.ClassName==class or class=='Instance' or (class=='GuiObject' and guiClasses[self.ClassName]) or (class=='PostEffect' and postClasses[self.ClassName]) or (class=='Light' and lightClasses[self.ClassName]) or (class=='BasePart' and (self.ClassName=='Part' or self.ClassName=='Terrain' or self.ClassName=='MeshPart')) or false
end
function methods:GetPropertyChangedSignal(k) if not self._signals[k] then self._signals[k]=signal() end; return self._signals[k] end
function methods:GetChildren() return {table.unpack(self._children)} end
function methods:GetDescendants() local r={}; local function visit(o) for _,c in ipairs(o._children) do table.insert(r,c); visit(c) end end; visit(self); return r end
function methods:FindFirstChild(name) for _,c in ipairs(self._children) do if c.Name==name then return c end end end
function methods:WaitForChild(name) return assert(self:FindFirstChild(name),'Missing child '..name) end
function methods:FindFirstChildOfClass(class) for _,c in ipairs(self._children) do if c:IsA(class) then return c end end end
function methods:FindFirstAncestorOfClass(class) local p=self.Parent; while p do if p:IsA(class) then return p end; p=p.Parent end end
function methods:IsDescendantOf(ancestor) local p=self.Parent; while p do if p==ancestor then return true end; p=p.Parent end; return false end
function methods:SetAttribute(k,v) self._attrs[k]=v end
function methods:GetAttribute(k) return self._attrs[k] end
function methods:Destroy() for _,c in ipairs(self:GetChildren()) do c:Destroy() end; self.Parent=nil; self.Destroyed=true end
function methods:Clear() self.Clears=(self.Clears or 0)+1 end
function methods:CaptureFocus() end
function methods:Invoke() return self.OnInvoke() end
local services={}
for _,name in ipairs({'Players','Lighting','Workspace','RunService','UserInputService','TweenService','HttpService','ContentProvider'}) do services[name]=Instance.new(name) end
services.RunService.Heartbeat=signal(); services.RunService.IsClient=function() return true end
local renderSteps={}
services.RunService.BindToRenderStep=function(_,name,_,fn) renderSteps[name]=fn end
services.RunService.UnbindFromRenderStep=function(_,name) renderSteps[name]=nil end
services.RunService.Render=function(_,dt) for _,fn in pairs(renderSteps) do fn(dt) end end
task={spawn=function(fn) fn() end}
local fetch={}
services.ContentProvider.PreloadAsync=function() end
services.ContentProvider.GetAssetFetchStatus=function(_,uri) return fetch[uri] or Enum.AssetFetchStatus.Success end
services.UserInputService.GetFocusedTextBox=function() return nil end
services.Workspace.Terrain=Instance.new('Terrain'); services.Workspace.Terrain.Parent=services.Workspace
services.Workspace.CurrentCamera=Instance.new('Camera'); services.Workspace.CurrentCamera.CFrame={Position=Vector3.new(0,10,0)}; services.Workspace.CurrentCamera.Parent=services.Workspace
local terrain=services.Workspace.Terrain
terrain.WaterColor=Color3.fromRGB(20,80,100); terrain.WaterTransparency=0.5; terrain.WaterReflectance=1; terrain.WaterWaveSize=0.15; terrain.WaterWaveSpeed=10
local lighting=services.Lighting
lighting.GetMoonDirection=function() return Vector3.new(-0.4,-0.8,-0.2).Unit end
lighting.GetSunDirection=function() return Vector3.new(0.4,0.8,0.2).Unit end; lighting.LightingStyle=Enum.LightingStyle.Realistic; lighting.ClockTime=12; lighting.ExposureCompensation=0; lighting.Ambient=Color3.fromRGB(127,127,127); lighting.OutdoorAmbient=lighting.Ambient
lighting.ColorShift_Top=Color3.new(); lighting.ColorShift_Bottom=Color3.new(); lighting.EnvironmentDiffuseScale=0; lighting.EnvironmentSpecularScale=0; lighting.GeographicLatitude=40; lighting.GlobalShadows=true; lighting.ShadowSoftness=0.2; lighting.FogStart=0; lighting.FogEnd=100000; lighting.FogColor=Color3.new(1,1,1)
services.Workspace.BulkMoveTo=function(_,parts,frames,mode)
 assert(#parts==#frames and mode==Enum.BulkMoveMode.FireCFrameChanged)
 for i,p in ipairs(parts) do
  assert(p.Name=='VES_RainStreak' and p:IsDescendantOf(services.Workspace),'moves only active decorative drops')
  p.CFrame=frames[i]; p.Position=frames[i].Position
 end
end
services.Workspace.GetPartBoundsInRadius=function() return {} end
services.Workspace.Raycast=function(_,origin,direction)
 if direction.Y<0 then return {Position=Vector3.new(origin.X,0,origin.Z),Normal=Vector3.new(0,1,0),Material=Enum.Material.Grass,Instance=terrain} end
 return nil
end
services.Players.LocalPlayer=Instance.new('Player')
local pg=Instance.new('PlayerGui'); pg.Name='PlayerGui'; pg.Parent=services.Players.LocalPlayer
local character=Instance.new('Model'); character.Name='Character'; character.Parent=services.Workspace
local hum=Instance.new('Humanoid'); hum.Parent=character; services.Players.LocalPlayer.Character=character
local body=Instance.new('Part'); body.Parent=character
services.TweenService.Create=function(_,object,info,props) return {Play=function() for k,v in pairs(props) do object[k]=v end end} end
local encoded={}; local serial=0
services.HttpService.JSONEncode=function(_,v) serial=serial+1; local key='mock-json:'..serial; encoded[key]=v; return key end
services.HttpService.JSONDecode=function(_,key) assert(encoded[key],'Malformed JSON'); return encoded[key] end
MOCK={services=services,signal=signal,pg=pg,lighting=lighting,terrain=terrain,body=body,fetch=fetch}
game={GetService=function(_,name) return assert(services[name],name) end}
local cache={}
function testRequire(name)
 if cache[name] then return cache[name] end
 local f=assert(io.open(ROOT..'/src/'..name..'.lua')); local source=f:read('*a'); f:close()
 source=source:gsub('require%(script%.Parent%.([%w]+)%)','testRequire("%1")')
 local value=assert(load(source,'@'..name))(); cache[name]=value; return value
end
