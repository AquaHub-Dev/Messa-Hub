-- Feather Hub: the menu for any game. Loader.lua opens it after the key window.
local env = getgenv and getgenv() or _G
if env.FeatherHubMain then
    pcall(env.FeatherHubMain.Unload)
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local GuiService = game:GetService("GuiService")
local TeleportService = game:GetService("TeleportService")
local LocalPlayer = Players.LocalPlayer

local BASE = "https://raw.githubusercontent.com/AquaHub-Dev/Messa-Hub/main/"
local Library = loadstring(game:HttpGet(BASE .. "Source.lua"))()

local Hub = { Running = true, Connections = {} }
env.FeatherHubMain = Hub

local function connect(signal, callback)
    local connection = signal:Connect(callback)
    table.insert(Hub.Connections, connection)
    return connection
end

local function flag(name)
    local handle = Library.Flags[name]
    return handle and handle:Get()
end

local function body()
    local character = LocalPlayer.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if humanoid and root and humanoid.Health > 0 then
        return character, humanoid, root
    end
    return nil
end

-- Remembers a property's first value, so switching off puts the game's own value back.
local function override()
    local saved = {}
    return {
        Set = function(object, property, value)
            saved[object] = saved[object] or {}
            if saved[object][property] == nil then
                saved[object][property] = object[property]
            end
            if object[property] ~= value then
                object[property] = value
            end
        end,
        Restore = function()
            for object, properties in pairs(saved) do
                for property, value in pairs(properties) do
                    pcall(function()
                        object[property] = value
                    end)
                end
            end
            table.clear(saved)
        end,
    }
end

local Window = Library:CreateFeatherHubWindow({
    Name = "Feather Hub",
    LoadingSubtitle = "Universal",
    ToggleUIKeybind = "RightControl",
    ConfigurationSaving = { FolderName = "FeatherHub_Universal" },
    ToggleButton = { Platform = "Both" },
    OnUnload = function()
        Hub.Unload()
    end,
})

-- Player --------------------------------------------------------------------

local PlayerTab = Window:CreateTab({ Name = "Player", Icon = "user", Desc = "Movement and camera" })
local Movement = PlayerTab:CreateGroupbox({ Name = "Movement", Side = "Left", Icon = "footprints" })
local Camera = PlayerTab:CreateGroupbox({ Name = "Camera", Side = "Right", Icon = "video" })

local walk, jump, view = override(), override(), override()

Movement:CreateToggle({ Name = "Walk speed", Flag = "SpeedOn", Desc = "Keeps your speed at the value below", Callback = function(on)
    if not on then
        walk.Restore()
    end
end })
Movement:CreateSlider({ Name = "Speed", Flag = "Speed", Range = { 16, 200 }, Increment = 1, CurrentValue = 32, DependsOn = "SpeedOn" })
Movement:CreateToggle({ Name = "Jump power", Flag = "JumpOn", Desc = "Keeps your jump at the value below", Callback = function(on)
    if not on then
        jump.Restore()
    end
end })
Movement:CreateSlider({ Name = "Jump", Flag = "Jump", Range = { 50, 300 }, Increment = 5, CurrentValue = 80, DependsOn = "JumpOn" })
Movement:CreateToggle({ Name = "Infinite jump", Flag = "InfiniteJump", Desc = "Jump again in the air" })
Movement:CreateToggle({ Name = "Fly", Flag = "Fly", Desc = "Move keys or stick, Space up, Left Shift down" })
Movement:CreateSlider({ Name = "Fly speed", Flag = "FlySpeed", Range = { 10, 200 }, Increment = 5, CurrentValue = 50, DependsOn = "Fly" })
Movement:CreateToggle({ Name = "Noclip", Flag = "Noclip", Desc = "Walk through walls" })

Camera:CreateToggle({ Name = "Custom field of view", Flag = "FovOn", Callback = function(on)
    if not on then
        view.Restore()
    end
end })
Camera:CreateSlider({ Name = "Field of view", Flag = "Fov", Range = { 40, 120 }, Increment = 1, CurrentValue = 90, DependsOn = "FovOn" })
local zoom = override()
Camera:CreateToggle({ Name = "Unlimited zoom", Flag = "Zoom", Desc = "Zoom out as far as you like", Callback = function(on)
    if on then
        zoom.Set(LocalPlayer, "CameraMaxZoomDistance", 100000)
    else
        zoom.Restore()
    end
end })

connect(UserInputService.JumpRequest, function()
    local _, humanoid = body()
    if humanoid and flag("InfiniteJump") then
        humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
    end
end)

local flyForce
local function stopFlying()
    if flyForce then
        flyForce:Destroy()
        flyForce = nil
    end
end

local function flyDirection(humanoid)
    if UserInputService:GetFocusedTextBox() then
        return Vector3.zero
    end
    local function held(key)
        return UserInputService:IsKeyDown(key) and 1 or 0
    end
    local look = workspace.CurrentCamera.CFrame
    local direction = look.LookVector * (held(Enum.KeyCode.W) - held(Enum.KeyCode.S))
        + look.RightVector * (held(Enum.KeyCode.D) - held(Enum.KeyCode.A))
    if direction.Magnitude == 0 then
        direction = humanoid.MoveDirection -- phones and controllers
    end
    direction += Vector3.yAxis * (held(Enum.KeyCode.Space) - held(Enum.KeyCode.LeftShift))
    return direction.Magnitude > 0 and direction.Unit or direction
end

connect(RunService.Heartbeat, function()
    if flag("FovOn") and workspace.CurrentCamera then
        view.Set(workspace.CurrentCamera, "FieldOfView", flag("Fov"))
    end
    local _, humanoid, root = body()
    if not humanoid then
        stopFlying()
        return
    end
    if flag("SpeedOn") then
        walk.Set(humanoid, "WalkSpeed", flag("Speed"))
    end
    if flag("JumpOn") then
        jump.Set(humanoid, "UseJumpPower", true)
        jump.Set(humanoid, "JumpPower", flag("Jump"))
    end
    if flag("Fly") then
        if not flyForce or flyForce.Parent ~= root then
            stopFlying()
            flyForce = Instance.new("BodyVelocity")
            flyForce.MaxForce = Vector3.one * 1e6
            flyForce.Parent = root
        end
        flyForce.Velocity = flyDirection(humanoid) * flag("FlySpeed")
    else
        stopFlying()
    end
end)

-- The part list is rebuilt once a second instead of on every physics step.
local solid, parts, partsOf, partsAt = override(), {}, nil, 0
connect(RunService.Stepped, function()
    if not flag("Noclip") then
        if partsOf then
            partsOf = nil
            table.clear(parts)
            solid.Restore()
        end
        return
    end
    local character = LocalPlayer.Character
    if not character then
        return
    end
    if character ~= partsOf or os.clock() - partsAt > 1 then
        table.clear(parts)
        for _, part in ipairs(character:GetDescendants()) do
            if part:IsA("BasePart") then
                table.insert(parts, part)
            end
        end
        partsOf, partsAt = character, os.clock()
    end
    for _, part in ipairs(parts) do
        if part.CanCollide then
            solid.Set(part, "CanCollide", false)
        end
    end
end)

-- Visuals -------------------------------------------------------------------

local VisualTab = Window:CreateTab({ Name = "Visuals", Icon = "eye", Desc = "ESP and screen" })
local Esp = VisualTab:CreateGroupbox({ Name = "Player ESP", Side = "Left", Icon = "eye" })
local Screen = VisualTab:CreateGroupbox({ Name = "Screen", Side = "Right", Icon = "monitor" })

Esp:CreateToggle({ Name = "Player ESP", Flag = "Esp", Desc = "Shows players through walls" })
Esp:CreateToggle({ Name = "Outline", Flag = "EspOutline", CurrentValue = true, DependsOn = "Esp" })
Esp:CreateToggle({ Name = "Health", Flag = "EspHealth", CurrentValue = true, DependsOn = "Esp" })
Esp:CreateToggle({ Name = "Distance", Flag = "EspDistance", CurrentValue = true, DependsOn = "Esp" })
Esp:CreateToggle({ Name = "Hide teammates", Flag = "EspTeam", DependsOn = "Esp" })
Esp:CreateSlider({ Name = "Max distance", Flag = "EspRange", Range = { 100, 5000 }, Increment = 100, CurrentValue = 2000, Suffix = " studs", DependsOn = "Esp" })
Esp:CreateColorPicker({ Name = "Colour", Flag = "EspColor", Color = Color3.fromRGB(190, 140, 255) })

local espFolder = Instance.new("Folder")
espFolder.Name = "FeatherHubEsp"
espFolder.Parent = gethui and gethui() or game:GetService("CoreGui")
local marks = {}

local function removeMark(player)
    local mark = marks[player]
    if mark then
        marks[player] = nil
        mark.Gui:Destroy()
        mark.Outline:Destroy()
    end
end

local function markFor(player)
    local mark = marks[player]
    if not mark then
        local gui = Instance.new("BillboardGui")
        gui.AlwaysOnTop = true
        gui.Size = UDim2.fromOffset(220, 34)
        gui.StudsOffset = Vector3.new(0, 2.6, 0)
        gui.Parent = espFolder
        local label = Instance.new("TextLabel")
        label.BackgroundTransparency = 1
        label.Size = UDim2.fromScale(1, 1)
        label.Font = Enum.Font.GothamBold
        label.TextSize = 13
        label.TextStrokeTransparency = 0.4
        label.Parent = gui
        local outline = Instance.new("Highlight")
        outline.FillTransparency = 0.8
        outline.Parent = espFolder
        mark = { Gui = gui, Label = label, Outline = outline }
        marks[player] = mark
    end
    return mark
end

local function updateEsp()
    local _, _, root = body()
    local origin = root and root.Position or workspace.CurrentCamera.CFrame.Position
    local color, range = flag("EspColor"), flag("EspRange")
    for _, player in ipairs(Players:GetPlayers()) do
        local character = player.Character
        local head = character and character:FindFirstChild("Head")
        local distance = head and (head.Position - origin).Magnitude
        local teammate = flag("EspTeam") and LocalPlayer.Team ~= nil and player.Team == LocalPlayer.Team
        if player == LocalPlayer or not head or distance > range or teammate then
            removeMark(player)
        else
            local mark = markFor(player)
            local text = player.DisplayName
            local humanoid = character:FindFirstChildOfClass("Humanoid")
            if flag("EspHealth") and humanoid then
                text ..= string.format("  %d HP", humanoid.Health)
            end
            if flag("EspDistance") then
                text ..= string.format("  %dm", distance)
            end
            mark.Gui.Adornee = head
            mark.Label.Text = text
            mark.Label.TextColor3 = color
            mark.Outline.Enabled = flag("EspOutline")
            mark.Outline.Adornee = character
            mark.Outline.FillColor = color
            mark.Outline.OutlineColor = color
        end
    end
end

task.spawn(function()
    while Hub.Running do
        if flag("Esp") then
            pcall(updateEsp)
        elseif next(marks) then
            for player in pairs(marks) do
                removeMark(player)
            end
        end
        task.wait(0.2)
    end
end)
connect(Players.PlayerRemoving, removeMark)

local light, fog = override(), override()
local function setFullbright(on)
    if on then
        light.Set(Lighting, "Brightness", 2)
        light.Set(Lighting, "ClockTime", 14)
        light.Set(Lighting, "GlobalShadows", false)
        light.Set(Lighting, "Ambient", Color3.fromRGB(180, 180, 180))
        light.Set(Lighting, "OutdoorAmbient", Color3.fromRGB(180, 180, 180))
    else
        light.Restore()
    end
end
local function setNoFog(on)
    if on then
        fog.Set(Lighting, "FogStart", 0)
        fog.Set(Lighting, "FogEnd", 1e6)
        for _, item in ipairs(Lighting:GetChildren()) do
            if item:IsA("Atmosphere") then
                fog.Set(item, "Density", 0)
            end
        end
    else
        fog.Restore()
    end
end

local effects, effectsAdded, effectsRun = override(), nil, 0
local function quieten(object)
    if object:IsA("ParticleEmitter") or object:IsA("Trail") or object:IsA("Beam") or object:IsA("Smoke") or object:IsA("Fire") then
        if object.Enabled then
            effects.Set(object, "Enabled", false)
        end
    end
end
local function setFpsBoost(on)
    effectsRun += 1
    if effectsAdded then
        effectsAdded:Disconnect()
        effectsAdded = nil
    end
    if not on then
        effects.Restore()
        return
    end
    local run = effectsRun
    effectsAdded = workspace.DescendantAdded:Connect(quieten)
    task.spawn(function()
        for index, object in ipairs(workspace:GetDescendants()) do
            if run ~= effectsRun then
                return
            end
            quieten(object)
            if index % 1500 == 0 then
                task.wait()
            end
        end
    end)
end

Screen:CreateToggle({ Name = "Fullbright", Flag = "Fullbright", Desc = "Lights up dark places", Callback = setFullbright })
Screen:CreateToggle({ Name = "No fog", Flag = "NoFog", Callback = setNoFog })
Screen:CreateToggle({ Name = "FPS boost", Flag = "FpsBoost", Desc = "Turns particles, trails and beams off", Callback = setFpsBoost })
if setfpscap then
    Screen:CreateSlider({ Name = "FPS limit", Flag = "FpsCap", Range = { 30, 360 }, Increment = 10, CurrentValue = 60, OnRelease = function(value)
        setfpscap(value)
    end })
end

-- Server --------------------------------------------------------------------

local ServerTab = Window:CreateTab({ Name = "Server", Icon = "server", Desc = "Servers and game info" })
local Servers = ServerTab:CreateGroupbox({ Name = "Servers", Side = "Left", Icon = "server" })
local Info = ServerTab:CreateGroupbox({ Name = "This game", Side = "Right", Icon = "info" })

Servers:CreateButton({ Name = "Rejoin", Confirm = true, Callback = function()
    Window:Rejoin()
end })
Servers:CreateButton({ Name = "Switch server", Confirm = true, Callback = function()
    Window:ServerHop()
end })
Servers:CreateButton({ Name = "Join the emptiest server", Confirm = true, Callback = function()
    Window:JoinLowestServer()
end })
Servers:CreateToggle({ Name = "Rejoin after a disconnect", Flag = "AutoRejoin", Desc = "Joins again 5 seconds later" })

Info:CreateStatus({ Name = "Players", Value = "0", UpdateRate = 2, Update = function()
    return #Players:GetPlayers() .. " / " .. Players.MaxPlayers
end })
Info:CreateButton({ Name = "Copy place ID", Callback = function()
    Window:CopyToClipboard(tostring(game.PlaceId), "Place ID")
end })
Info:CreateButton({ Name = "Copy server join code", Callback = function()
    Window:CopyToClipboard(string.format('game:GetService("TeleportService"):TeleportToPlaceInstance(%d, "%s")', game.PlaceId, game.JobId), "Join code")
end })
Info:CreateButton({ Name = "Copy my position", Callback = function()
    local _, _, root = body()
    if root then
        local at = root.Position
        Window:CopyToClipboard(string.format("Vector3.new(%.1f, %.1f, %.1f)", at.X, at.Y, at.Z), "Position")
    end
end })

connect(GuiService.ErrorMessageChanged, function(message)
    if message ~= "" and flag("AutoRejoin") then
        task.wait(5)
        if Hub.Running then
            TeleportService:Teleport(game.PlaceId, LocalPlayer)
        end
    end
end)

-- Settings ------------------------------------------------------------------

local SettingsTab = Window:CreateTab({ Name = "Settings", Icon = "settings", Desc = "Script, configs and look" })
local Script = SettingsTab:CreateGroupbox({ Name = "Script", Side = "Left", Icon = "settings" })
Script:CreateToggle({ Name = "Anti AFK", Flag = "AntiAfk", CurrentValue = true, Desc = "Stops the idle kick" })
local queueTeleport = queue_on_teleport or queueonteleport or (syn and syn.queue_on_teleport)
if queueTeleport then
    Script:CreateToggle({ Name = "Load again after teleport", Flag = "Requeue", Desc = "Opens Feather Hub in the next server" })
    local queued = false
    connect(LocalPlayer.OnTeleport, function()
        if flag("Requeue") and not queued then
            queued = true
            queueTeleport('loadstring(game:HttpGet("' .. BASE .. 'Loader.lua"))()')
        end
    end)
end
SettingsTab:CreateConfigManager({ Side = "Left" })
SettingsTab:CreateThemeManager({ Side = "Right" })

connect(LocalPlayer.Idled, function()
    if flag("AntiAfk") then
        local VirtualUser = game:GetService("VirtualUser")
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.zero)
    end
end)

function Hub.Unload()
    if not Hub.Running then
        return
    end
    Hub.Running = false
    for _, connection in ipairs(Hub.Connections) do
        connection:Disconnect()
    end
    stopFlying()
    setFpsBoost(false)
    for _, saved in ipairs({ walk, jump, view, zoom, solid, light, fog }) do
        saved.Restore()
    end
    espFolder:Destroy()
    if env.FeatherHubMain == Hub then
        env.FeatherHubMain = nil
    end
    pcall(function()
        Window:Destroy()
    end)
end

Window:LoadAutoload()
