-- Generated from src/ShadowProbe.lua for StarterPlayerScripts.
local probe=(function()
-- Local A/B fixture. The wall, blocker and lamp share a fixed camera-relative
-- coordinate frame captured at launch; the player remains free to move.
local Probe={}
function Probe.open(gui,worldParent,onClose)
 local camera=assert(workspace.CurrentCamera,'Камера ещё не готова')
 local lighting=game:GetService('Lighting')
 local origin=camera.CFrame
 local root=Instance.new('Folder')
 root.Name='VES_ShadowProbe'
 local panel=Instance.new('Frame')
 local closed=false
 local function close()
  if closed then return end
  closed=true
  root:Destroy()
  panel:Destroy()
  if onClose then onClose() end
 end
 local ok,err=pcall(function()
  root.Parent=worldParent
  local function part(name,x,y,z,size,color)
   local p=Instance.new('Part')
   p.Name=name
   p.Anchored=true
   p.CanCollide=false
   p.CanTouch=false
   p.CanQuery=false
   p.CastShadow=true
   p.Material=Enum.Material.SmoothPlastic
   p.Color=color
   p.Size=size
   p.CFrame=origin*CFrame.new(x,y,z)
   p.Parent=root
   return p
  end
  local charcoal=Color3.fromRGB(52,55,62)
  part('Матовый экран',0,0,-26,Vector3.new(22,12,0.4),Color3.fromRGB(145,145,145))
  part('Козырёк',0,6,-20,Vector3.new(22,0.3,12),charcoal)
  part('Пол',0,-6,-20,Vector3.new(22,0.3,12),charcoal)
  part('Левая стенка',-11,0,-20,Vector3.new(0.3,12,12),charcoal)
  part('Правая стенка',11,0,-20,Vector3.new(0.3,12,12),charcoal)
  -- Keep the blocker left of the sightline. Its projected centre lies to the right on the screen.
  local blocker=part('Заслонка',-2.6,0,-20.3,Vector3.new(2.4,3.3,1.5),Color3.fromRGB(62,64,66))
  local mount=part('Лампа',-7.5,1,-15,Vector3.new(0.4,0.4,0.4),Color3.fromRGB(255,214,157))
  mount.CastShadow=false
  local types={'PointLight','SpotLight','SurfaceLight'}
  local kind=1; local shifted=false
  local function makeLight(class,enabled,shadows)
   local light=Instance.new(class)
   light.Color=mount.Color; light.Brightness=2; light.Range=24
   if class~='PointLight' then light.Face=Enum.NormalId.Front; light.Angle=140 end
   light.Enabled=enabled; light.Shadows=shadows; light.Parent=mount
   return light
  end
  local lamp=makeLight(types[kind],true,true)

  panel.Name='ShadowProbeControls'
  panel.Size=UDim2.new(0.9,0,0,174)
  panel.Position=UDim2.new(0.05,0,1,-184)
  panel.BackgroundColor3=Color3.fromRGB(25,30,42)
  panel.ZIndex=80
  panel.Parent=gui
  local box=Instance.new('TextBox')
  box.Size=UDim2.new(1,-12,0,84)
  box.Position=UDim2.fromOffset(6,4)
  box.ClearTextOnFocus=false
  box.TextEditable=false
  box.TextWrapped=true
  box.TextSize=14
  box.ZIndex=81
  box.Parent=panel
  local function read(fn)
   local good,result=pcall(fn)
   return good and tostring(result) or '?'
  end
  local history={}
  local function report()
   local state=(lamp.Enabled and 'light:on' or 'light:off')..(lamp.Shadows and '/shadow:on' or '/shadow:off')
   if history[#history]~=state then
    table.insert(history,state)
    if #history>4 then table.remove(history,1) end
   end
   local function quality(key)
    return read(function()
     local value=UserSettings():GetService('UserGameSettings')[key]
     return typeof(value)=='EnumItem' and value.Name or value
    end)
   end
   local hint=read(function() return lighting.LightingStyle.Name end)=='Soft' and 'Soft · возможна слабая тень' or 'Проверь тень на стене'
   box.Text=hint..' · заслонка слева, её тень справа. Только нативный свет.\n'..string.format('ShadowProbe 4 | place=%s | version=%s | style=%s | tech=%s | quality=%s/%s | priority=%s | global=%s | caster=%s | type=%s | position=%s | %s',
    tostring(game.PlaceId),tostring(game.PlaceVersion),read(function() return lighting.LightingStyle.Name end),
    read(function() return lighting.Technology.Name end),quality('SavedQualityLevel'),quality('GraphicsQualityLevel'),
    read(function() return lighting.PrioritizeLightingQuality end),tostring(lighting.GlobalShadows),tostring(blocker.CastShadow),
    lamp.ClassName,shifted and 'B' or 'A',table.concat(history,' > '))
  end
  local function button(i,title,action)
   local b=Instance.new('TextButton')
   b.Text=title
   b.TextSize=14
   b.Size=UDim2.new(1/3,-8,0,32)
   b.Position=UDim2.new(((i-1)%3)/3,4,0,93+math.floor((i-1)/3)*38)
   b.ZIndex=81
   b.Parent=panel
   b.Activated:Connect(function() action(b) end)
  end
  button(1,'Тень · ВКЛ',function(b)
   lamp.Shadows=not lamp.Shadows
   b.Text=lamp.Shadows and 'Тень · ВКЛ' or 'Тень · ВЫКЛ'
   report()
  end)
  button(2,'Лампа · ВКЛ',function(b)
   lamp.Enabled=not lamp.Enabled
   b.Text=lamp.Enabled and 'Лампа · ВКЛ' or 'Лампа · ВЫКЛ'
   report()
  end)
  button(3,'Тип · PointLight',function(b)
   kind=kind%#types+1
   local enabled,shadows=lamp.Enabled,lamp.Shadows
   lamp:Destroy(); lamp=makeLight(types[kind],enabled,shadows)
   b.Text='Тип · '..types[kind]; history={}; report()
  end)
  button(4,'Заслонка · A',function(b)
   shifted=not shifted
   blocker.CFrame=origin*CFrame.new(shifted and -1.2 or -2.6,0,-20.3)
   b.Text=shifted and 'Заслонка · B' or 'Заслонка · A'; report()
  end)
  local high=false
  button(5,'Высота лампы · 1',function(b)
   high=not high
   mount.CFrame=origin*CFrame.new(-7.5,high and -2 or 1,-15)
   b.Text=high and 'Высота лампы · 2' or 'Высота лампы · 1'
   report()
  end)
  button(6,'Закрыть тест',close)
  report()
 end)
 if not ok then close(); error(err) end
 return close
end
return Probe

end)()
local pg=game:GetService('Players').LocalPlayer:WaitForChild('PlayerGui')
local gui=Instance.new('ScreenGui')
gui.Name='ShadowProbeStandalone'
gui.ResetOnSpawn=false
gui.DisplayOrder=90
gui.Parent=pg
local ok,close=pcall(probe.open,gui,workspace,function() gui:Destroy() end)
if not ok then gui:Destroy(); error(close) end
script.Destroying:Connect(close)
