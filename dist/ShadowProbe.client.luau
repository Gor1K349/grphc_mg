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
  part('Матовый экран',0,0,-26,Vector3.new(22,12,0.4),Color3.fromRGB(145,145,145))
  local blocker=part('Заслонка',-2,0,-21,Vector3.new(4.5,4.5,4.5),Color3.fromRGB(62,64,66))
  local mount=part('Лампа',-7,1,-15,Vector3.new(0.4,0.4,0.4),Color3.fromRGB(255,214,157))
  mount.CastShadow=false
  local lamp=Instance.new('PointLight')
  lamp.Color=mount.Color
  lamp.Brightness=2
  lamp.Range=24
  lamp.Shadows=true
  lamp.Parent=mount

  panel.Name='ShadowProbeControls'
  panel.Size=UDim2.new(0.9,0,0,106)
  panel.Position=UDim2.new(0.05,0,1,-118)
  panel.BackgroundColor3=Color3.fromRGB(25,30,42)
  panel.ZIndex=80
  panel.Parent=gui
  local box=Instance.new('TextBox')
  box.Size=UDim2.new(1,-12,0,52)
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
   box.Text=string.format('ShadowProbe 2 | place=%s | style=%s | quality=%s | priority=%s | global=%s | caster=%s | brightness=%g | range=%g | %s',
    tostring(game.PlaceId),read(function() return lighting.LightingStyle.Name end),
    read(function() return UserSettings():GetService('UserGameSettings').SavedQualityLevel.Name end),
    read(function() return lighting.PrioritizeLightingQuality end),tostring(lighting.GlobalShadows),tostring(blocker.CastShadow),lamp.Brightness,lamp.Range,table.concat(history,' > '))
  end
  local function button(i,title,action)
   local b=Instance.new('TextButton')
   b.Text=title
   b.TextSize=14
   b.Size=UDim2.new(1/3,-8,0,36)
   b.Position=UDim2.new((i-1)/3,4,0,62)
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
  button(3,'Закрыть тест',close)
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
