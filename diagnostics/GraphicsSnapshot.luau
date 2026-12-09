-- Read-only graphics inspection. Client/LocalScript or server Script in a Studio play test.
local run = game:GetService("RunService")
local lighting = game:GetService("Lighting")
local world = game:GetService("Workspace")
local materials = game:GetService("MaterialService")
local http = game:GetService("HttpService")
local assets = game:GetService("ContentProvider")
local client = run:IsClient()
assert(client or (run:IsStudio() and run:IsServer()), "Use the client, or a server Script in a Studio play test.")

local lightKeys = {
    "LightingStyle","PrioritizeLightingQuality","Technology","ClockTime","GeographicLatitude",
    "Brightness","ExposureCompensation","Ambient","OutdoorAmbient","ColorShift_Top","ColorShift_Bottom",
    "EnvironmentDiffuseScale","EnvironmentSpecularScale","GlobalShadows","ShadowSoftness","FogColor","FogStart","FogEnd",
}
local effectKeys = {
    Atmosphere={"Color","Decay","Density","Offset","Haze","Glare"},
    Clouds={"Enabled","Cover","Density","Color"},
    Sky={"SkyboxBk","SkyboxDn","SkyboxFt","SkyboxLf","SkyboxRt","SkyboxUp","SkyboxOrientation",
        "CelestialBodiesShown","SunAngularSize","MoonAngularSize","StarCount","SunTextureId","MoonTextureId"},
    BloomEffect={"Enabled","Intensity","Size","Threshold"},
    ColorCorrectionEffect={"Enabled","Brightness","Contrast","Saturation","TintColor","ColorLutIntensity"},
    ColorGradingEffect={"Enabled","TonemapperPreset"},
    DepthOfFieldEffect={"Enabled","FocusDistance","InFocusRadius","NearIntensity","FarIntensity"},
    SunRaysEffect={"Enabled","Intensity","Spread"},
    BlurEffect={"Enabled","Size"},
    ParticleEmitter={"Enabled","Texture","Rate","Color","Transparency","LightEmission","LightInfluence",
        "Size","Squash","Lifetime","Speed","Acceleration","Orientation","FlipbookLayout"},
    Beam={"Enabled","Texture","Color","Transparency","Width0","Width1","FaceCamera","LightEmission","LightInfluence"},
    Trail={"Enabled","Texture","Color","Transparency","Lifetime","LightEmission","LightInfluence"},
    Smoke={"Enabled","Color","Opacity","RiseVelocity","Size"},
    Fire={"Enabled","Color","SecondaryColor","Heat","Size"},
    Highlight={"Enabled","FillColor","FillTransparency","OutlineColor","OutlineTransparency","DepthMode"},
    Decal={"Texture","Color3","Transparency","Face"},
    Texture={"Texture","Color3","Transparency","Face","StudsPerTileU","StudsPerTileV"},
    SurfaceAppearance={"ColorMap","NormalMap","RoughnessMap","MetalnessMap","EmissiveMask","EmissiveStrength","EmissiveTint","AlphaMode"},
    MaterialVariant={"Name","BaseMaterial","ColorMap","NormalMap","RoughnessMap","MetalnessMap","StudsPerTile","MaterialPattern"},
}
local surfaceKeys={"Material","MaterialVariant","Color","Reflectance","Transparency","CastShadow","Size","Position"}
local lampKeys={"Enabled","Brightness","Range","Color","Shadows"}
local roadMaterials={Asphalt=true,Concrete=true,Pavement=true,Cobblestone=true}
local sampleLimit=32
local function read(object, key)
    if not object then return false end
    return pcall(function() return object[key] end)
end
local function serial(value)
    local kind=typeof(value)
    if kind=="boolean" or kind=="string" then return value end
    if kind=="number" then
        if value==value and math.abs(value)~=math.huge then return value end
        return "non_finite"
    end
    if kind=="EnumItem" then return value.Name end
    if kind=="Vector2" then return {value.X,value.Y} end
    if kind=="Vector3" then return {value.X,value.Y,value.Z} end
    if kind=="Color3" then
        return {math.floor(value.R*255+0.5),math.floor(value.G*255+0.5),math.floor(value.B*255+0.5)}
    end
    if kind=="NumberRange" then return {min=value.Min,max=value.Max} end
    if kind=="NumberSequence" or kind=="ColorSequence" then
        local points={}
        for _,point in ipairs(value.Keypoints) do
            points[#points+1]={time=point.Time,value=serial(point.Value)}
            if kind=="NumberSequence" then points[#points].envelope=point.Envelope end
        end
        return points
    end
    return nil
end
local function assetId(value)
    if value=="" then return "" end
    if value:match("^rbxassetid://%d+$") or value:match("^rbxasset://[%w_/%.-]+$") then return value end
    local id=value:match("^https?://www%.roblox%.com/asset/%?id=(%d+)$")
    return id and ("rbxassetid://"..id) or "[other content reference]"
end
local function properties(report,object,keys)
    local row={class=object.ClassName,parentClass=object.Parent and object.Parent.ClassName}
    for _,key in ipairs(keys) do
        local ok,value=read(object,key)
        if ok and value~=nil then
            local rendered=serial(value)
            if type(rendered)=="string" and (key:match("Map$") or key:match("^Skybox") and key~="SkyboxOrientation" or key:match("Texture") or key=="MeshId" or key=="EmissiveMask") then
                rendered=assetId(rendered)
            end
            row[key]=rendered
        else
            local id=object.ClassName.."."..key
            report.unavailable[id]=(report.unavailable[id] or 0)+1
        end
    end
    if object:GetAttribute("VisualStudioOwned")==true then row.editorOwned=true end
    return row
end
local function direction(report,key)
    local ok,value=pcall(function() return lighting[key](lighting) end)
    if ok then return serial(value) end
    report.unavailable["Lighting."..key]=1
end
local function positionOf(object)
    local current=object
    while current and current~=world do
        if current:IsA("Attachment") then return current.WorldPosition end
        if current:IsA("BasePart") then return current.Position end
        current=current.Parent
    end
end
local function retain(bucket,object,distance,limit)
    local count=#bucket
    if count>=limit and distance>=bucket[count].distance then return end
    local item={object=object,distance=distance}
    local i=math.min(count+1,limit)
    while i>1 and bucket[i-1].distance>distance do
        bucket[i]=bucket[i-1]; i=i-1
    end
    bucket[i]=item
end
local function snapshot(cancelled)
    local camera=client and world.CurrentCamera or nil
    local origin=camera and camera.CFrame.Position or nil
    local report={
        schema="VES.GraphicsSnapshot.1", scope=client and "client" or "studio-server",
        timestampUtc=os.time(), placeId=game.PlaceId, placeVersion=game.PlaceVersion,
        coverage={roots={"Lighting","Workspace","MaterialService"},countScope="loaded graphical instances in listed roots",
            samplesPerGroup=sampleLimit,sort=origin and "distance from camera" or "enumeration order",
            coordinates="studs", colors="RGB 0–255"},
        unavailable={}, classes={}, materialCounts={}, lamps={}, samples={},
        effectSamples={}, settings={},
    }
    report.lighting=properties(report,lighting,lightKeys)
    report.sunDirection=direction(report,"GetSunDirection")
    report.moonDirection=direction(report,"GetMoonDirection")
    report.streaming=properties(report,world,{"StreamingEnabled","StreamingMinRadius","StreamingTargetRadius","StreamOutBehavior"})
    local terrain=world.Terrain
    if terrain then
        report.terrain=properties(report,terrain,{"WaterColor","WaterTransparency","WaterReflectance","WaterWaveSize","WaterWaveSpeed","Decoration","GrassLength"})
    end
    if client then
        local ok,settings=pcall(function() return UserSettings():GetService("UserGameSettings") end)
        if ok then report.settings=properties(report,settings,{"SavedQualityLevel","GraphicsQualityLevel"}) end
    end
    if camera then
        report.camera=properties(report,camera,{"FieldOfView","FieldOfViewMode","ViewportSize","CameraType"})
        report.camera.position=serial(origin); report.camera.look=serial(camera.CFrame.LookVector)
    end
    local groups={roads={},glazing={},reflective={},neon={},lights={},nearby={}}
    local effects={}
    local seen=0
    for _,root in ipairs({lighting,world,materials}) do
        for _,object in ipairs(root:GetDescendants()) do
            seen=seen+1
            if seen%750==0 then
                task.wait()
                if cancelled and cancelled() then return nil end
            end
            local class=object.ClassName
            if object.Parent and (effectKeys[class] or object:IsA("BasePart") or object:IsA("Light") or object:IsA("PostEffect")) then
                report.classes[class]=(report.classes[class] or 0)+1
                if object:IsA("BasePart") and object~=terrain then
                    local mat=object.Material.Name
                    local stats=report.materialCounts[mat] or {count=0,shadowCasters=0,reflective=0,withVariant=0}
                    report.materialCounts[mat]=stats
                    stats.count=stats.count+1
                    if object.CastShadow then stats.shadowCasters=stats.shadowCasters+1 end
                    if object.Reflectance>0 then stats.reflective=stats.reflective+1 end
                    if object.MaterialVariant~="" then stats.withVariant=stats.withVariant+1 end
                    local distance=origin and (object.Position-origin).Magnitude or 0
                    retain(groups.nearby,object,distance,sampleLimit)
                    if roadMaterials[mat] then retain(groups.roads,object,distance,sampleLimit) end
                    if mat=="Glass" or (object.Transparency>0 and object.Transparency<0.95) then retain(groups.glazing,object,distance,sampleLimit) end
                    if object.Reflectance>0 then retain(groups.reflective,object,distance,sampleLimit) end
                    if mat=="Neon" then retain(groups.neon,object,distance,sampleLimit) end
                elseif object:IsA("Light") then
                    local stats=report.lamps[class] or {count=0,enabled=0,enabledWithShadows=0}
                    report.lamps[class]=stats
                    stats.count=stats.count+1
                    if object.Enabled then
                        stats.enabled=stats.enabled+1
                        if object.Shadows then stats.enabledWithShadows=stats.enabledWithShadows+1 end
                    end
                    local point=positionOf(object)
                    retain(groups.lights,object,origin and point and (point-origin).Magnitude or 0,sampleLimit)
                else
                    local context=root.ClassName
                    if camera and object:IsDescendantOf(camera) then context="Camera"
                    elseif terrain and object:IsDescendantOf(terrain) then context="Terrain" end
                    local classKey=context.."."..class
                    local bucket=effects[classKey]
                    if not bucket then bucket={}; effects[classKey]=bucket end
                    local point=origin and positionOf(object)
                    retain(bucket,object,point and (point-origin).Magnitude or 0,sampleLimit)
                end
            end
        end
    end
    for tag,bucket in pairs(groups) do
        local rows={}
        report.samples[tag]=rows
        for _,item in ipairs(bucket) do
            local object=item.object
            if object.Parent then
                local row
                if tag=="lights" then
                    row=properties(report,object,lampKeys)
                    if object.ClassName~="PointLight" then
                        row.Angle=object.Angle; row.Face=object.Face.Name
                    end
                    row.position=serial(positionOf(object))
                else
                    row=properties(report,object,surfaceKeys)
                    row.surfaceAppearance=object:FindFirstChildOfClass("SurfaceAppearance")~=nil
                    if object:IsA("MeshPart") then
                        row.mesh=properties(report,object,{"MeshId","TextureID","RenderFidelity"})
                    end
                end
                if origin then row.distance=math.floor(item.distance*10+0.5)/10 end
                rows[#rows+1]=row
            end
        end
    end
    for classKey,bucket in pairs(effects) do
        local rows={}
        report.effectSamples[classKey]=rows
        for _,item in ipairs(bucket) do
            if item.object.Parent then
                local row=properties(report,item.object,effectKeys[item.object.ClassName] or {"Enabled"})
                if client and row.class=="Sky" then
                    local fetch={}
                    for _,face in ipairs({"Bk","Dn","Ft","Lf","Rt","Up"}) do
                        local key="Skybox"..face
                        local uri=row[key]
                        if uri and uri~="" and uri~="[other content reference]" then
                            local ok,state=pcall(function() return assets:GetAssetFetchStatus(uri) end)
                            fetch[key]=ok and state.Name or "unavailable"
                        end
                    end
                    row.cachedFetchStatus=fetch
                end
                rows[#rows+1]=row
            end
        end
    end
    local finalCamera=client and world.CurrentCamera or nil
    if origin and finalCamera then report.coverage.cameraMoved=(finalCamera.CFrame.Position-origin).Magnitude>8 end
    report.coverage.objectsVisited=seen
    return report
end

local function pages(json)
    local result={}
    local first=1
    while first<=#json do
        local following=math.min(first+12000,#json+1)
        while following<=#json and json:byte(following)>=128 and json:byte(following)<192 do following=following-1 end
        result[#result+1]=json:sub(first,following-1)
        first=following
    end
    return result
end

if not client then
    local report=snapshot()
    local storage=game:GetService("ServerStorage")
    local folder=Instance.new("Folder")
    folder.Name="VES_GraphicsSnapshot_"..tostring(report.timestampUtc)
    for i,chunk in ipairs(pages(http:JSONEncode({schema="VES.GraphicsComparison.1",A=report}))) do
        local value=Instance.new("StringValue")
        value.Name=string.format("%03d",i); value.Value=chunk; value.Parent=folder
    end
    folder.Parent=storage
    print("[VES] ServerStorage / "..folder.Name.." — JSON chunks in numbered order.")
    return report
end

local player=game:GetService("Players").LocalPlayer
local playerGui=player:WaitForChild("PlayerGui")
local previous=playerGui:FindFirstChild("VES_GraphicsSnapshot")
if previous then previous:Destroy() end
local gui=Instance.new("ScreenGui")
gui.Name="VES_GraphicsSnapshot"; gui.DisplayOrder=110; gui.ResetOnSpawn=false; gui.Parent=playerGui
local panel=Instance.new("Frame")
panel.Size=UDim2.new(0.78,0,0.55,0); panel.Position=UDim2.fromScale(0.11,0.39)
panel.BackgroundColor3=Color3.fromRGB(25,30,42); panel.Parent=gui
local status=Instance.new("TextLabel")
status.Size=UDim2.new(1,-20,0,28); status.Position=UDim2.fromOffset(10,5)
status.TextColor3=Color3.fromRGB(241,245,249); status.BackgroundTransparency=1
status.TextXAlignment=Enum.TextXAlignment.Left; status.Text="Сними A на исходной графике, затем B с нужным пресетом."
status.Parent=panel
local scroll=Instance.new("ScrollingFrame")
scroll.Size=UDim2.new(1,-20,1,-86); scroll.Position=UDim2.fromOffset(10,76)
scroll.AutomaticCanvasSize=Enum.AutomaticSize.Y; scroll.CanvasSize=UDim2.new(); scroll.Parent=panel
local field=Instance.new("TextBox")
field.Size=UDim2.new(1,-12,0,0); field.AutomaticSize=Enum.AutomaticSize.Y
field.TextXAlignment=Enum.TextXAlignment.Left; field.TextYAlignment=Enum.TextYAlignment.Top
field.TextColor3=Color3.fromRGB(241,245,249); field.BackgroundColor3=Color3.fromRGB(17,22,32)
field.TextEditable=false; field.MultiLine=true; field.TextWrapped=true; field.ClearTextOnFocus=false
field.TextSize=12; field.Text=""; field.Parent=scroll

local captures={schema="VES.GraphicsComparison.1"}
local filename="VES_GraphicsSnapshot_"..tostring(os.time())..".json"
local json, chunks
local page=1
local busy=false
local function paint(message)
    if not gui.Parent then return end
    field.Text=chunks and (chunks[page] or "") or ""
    status.Text=chunks and (message.."   ·   часть "..page.."/"..#chunks) or message
end
local function capture(slot)
    if busy then return end
    busy=true
    status.Text="Собирается снимок "..slot.."…"
    local ok,report=pcall(snapshot,function() return not gui.Parent end)
    busy=false
    if not gui.Parent then return end
    if not ok or not report then status.Text="Снимок не собран."; return end
    captures[slot]=report
    json=http:JSONEncode(captures); chunks=pages(json); page=1
    if type(writefile)=="function" and pcall(writefile,filename,json) then paint("Сохранено: "..filename)
    else paint("Снимок "..slot.." готов. Скопируй JSON.") end
end
local function button(index,text,action)
    local item=Instance.new("TextButton")
    item.Size=UDim2.new(1/6,-8,0,31); item.Position=UDim2.new(index/6,4,0,38)
    item.Text=text; item.TextSize=13; item.Parent=panel
    item.Activated:Connect(action)
end
button(0,"Снять A",function() capture("A") end)
button(1,"Снять B",function() capture("B") end)
button(2,"Копировать JSON",function()
    if not json then return end
    if type(setclipboard)=="function" and pcall(setclipboard,json) then paint("Весь JSON скопирован.")
    else
        paint("Скопируй текущую часть через Ctrl+C.")
        field:CaptureFocus()
        field.CursorPosition=(utf8.len(field.Text) or #field.Text)+1; field.SelectionStart=1
    end
end)
button(3,"‹",function() if chunks then page=math.max(1,page-1); paint("JSON") end end)
button(4,"›",function() if chunks then page=math.min(#chunks,page+1); paint("JSON") end end)
button(5,"Закрыть",function() gui:Destroy() end)
return captures
