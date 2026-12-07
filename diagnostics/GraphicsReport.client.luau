-- Roblox Studio LocalScript. Place under StarterPlayerScripts and run Play.
local lighting = game:GetService("Lighting")
local players = game:GetService("Players")
local playerGui = players.LocalPlayer:WaitForChild("PlayerGui")
local previous = playerGui:FindFirstChild("VES_GraphicsReport")
if previous then previous:Destroy() end

local function read(object, property)
    local ok, value = pcall(function() return object[property] end)
    return ok and tostring(value) or "unavailable"
end

local function snapshot()
    local lines = {
        "GraphicsReport 1",
        "StreamingEnabled=" .. read(workspace, "StreamingEnabled"),
    }
    for _, key in ipairs({
        "LightingStyle", "PrioritizeLightingQuality", "GlobalShadows", "ShadowSoftness",
        "Ambient", "OutdoorAmbient", "EnvironmentDiffuseScale", "EnvironmentSpecularScale",
        "Brightness", "ExposureCompensation", "ClockTime", "FogStart", "FogEnd", "FogColor",
    }) do
        table.insert(lines, key .. "=" .. read(lighting, key))
    end
    local ok, settings = pcall(function() return UserSettings():GetService("UserGameSettings") end)
    table.insert(lines, "SavedQualityLevel=" .. (ok and read(settings, "SavedQualityLevel") or "unavailable"))
    local lights = {}
    local parts, casters, reflective = 0, 0, 0
    for _, object in ipairs(workspace:GetDescendants()) do
        if object:IsA("Light") then
            local row = lights[object.ClassName] or {0, 0, 0}
            lights[object.ClassName] = row
            row[1] = row[1] + 1
            if object.Enabled then
                row[2] = row[2] + 1
                if object.Shadows then row[3] = row[3] + 1 end
            end
        elseif object:IsA("BasePart") then
            parts = parts + 1
            if object.CastShadow then casters = casters + 1 end
            if object.Reflectance > 0 then reflective = reflective + 1 end
        end
    end
    for _, class in ipairs({"PointLight", "SpotLight", "SurfaceLight"}) do
        local row = lights[class] or {0, 0, 0}
        table.insert(lines, string.format("%s total/enabled/enabledWithShadows=%d/%d/%d", class, row[1], row[2], row[3]))
    end
    table.insert(lines, string.format("BasePart total/CastShadow/Reflectance>0=%d/%d/%d", parts, casters, reflective))
    for _, container in ipairs({lighting, workspace.Terrain, workspace.CurrentCamera}) do
        for _, object in ipairs(container:GetChildren()) do
            if object:IsA("PostEffect") or object:IsA("Atmosphere") or object:IsA("Sky") or object:IsA("Clouds") then
                local state = (object:IsA("PostEffect") or object:IsA("Clouds")) and (" Enabled=" .. read(object, "Enabled")) or ""
                table.insert(lines, container.ClassName .. "/" .. object.ClassName .. state)
            end
        end
    end
    return table.concat(lines, "\n")
end

local gui = Instance.new("ScreenGui")
gui.Name = "VES_GraphicsReport"
gui.DisplayOrder = 100
gui.ResetOnSpawn = false
gui.Parent = playerGui

local scroll = Instance.new("ScrollingFrame")
scroll.Size = UDim2.new(0.46, 0, 0.45, 0)
scroll.Position = UDim2.fromScale(0.52, 0.47)
scroll.BackgroundColor3 = Color3.fromRGB(25, 30, 42)
scroll.CanvasSize = UDim2.new()
scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroll.Parent = gui

local field = Instance.new("TextBox")
field.Size = UDim2.new(1, -16, 0, 0)
field.AutomaticSize = Enum.AutomaticSize.Y
field.BackgroundTransparency = 1
field.TextColor3 = Color3.new(1, 1, 1)
field.TextWrapped = true
field.TextXAlignment = Enum.TextXAlignment.Left
field.TextEditable = false
field.MultiLine = true
field.ClearTextOnFocus = false
field.TextSize = 14
field.Parent = scroll

local function button(index, text, action)
    local control = Instance.new("TextButton")
    control.Size = UDim2.new(0.15, 0, 0, 32)
    control.Position = UDim2.new(0.52 + index * 0.155, 0, 0.47, -32)
    control.Text = text
    control.Parent = gui
    control.Activated:Connect(action)
end

local before = snapshot()
field.Text = "A\n" .. before
button(0, "Снять A", function()
    before = snapshot()
    field.Text = "A\n" .. before
end)
button(1, "Снять B", function()
    field.Text = "A\n" .. before .. "\n\nB\n" .. snapshot()
end)
button(2, "Закрыть", function() gui:Destroy() end)
