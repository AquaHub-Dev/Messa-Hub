-- Feather Hub: Brookhaven RP. Self-only features. Loader.lua opens it after the key window.
-- Remotes, limits and positions were measured on PlaceVersion 1953.
local GAME = {
    PlaceId = 4924922222,
    PlaceVersion = 1953,

    -- key = { folder in ReplicatedStorage, name, class }
    Remotes = {
        NameText = { "RE", "1RPNam1eTex1t", "RemoteEvent" },
        NameColor = { "RE", "1RPNam1eColo1r", "RemoteEvent" },
        Notify = { "Remotes", "Notify", "RemoteEvent" },

        BodyColor = { "Remotes", "ChangeBodyColor", "RemoteEvent" },
        BodySize = { "Remotes", "IncrementBodySize", "RemoteEvent" },
        BodyType = { "Remotes", "ChangeCharacterBody", "RemoteFunction" },
        Wear = { "Remotes", "Wear", "RemoteFunction" },
        WearShirt = { "Remotes", "WearShirt", "RemoteFunction" },
        WearPants = { "Remotes", "WearPants", "RemoteFunction" },
        WearBundle = { "Remotes", "WearBundle", "RemoteFunction" },
        PresetAvatar = { "Remotes", "ChangePlayerToAvatar", "RemoteFunction" },
        Effect = { "Remotes", "ApplyEmmiter", "RemoteFunction" },
        UndoAvatar = { "Remotes", "UndoAvatarChange", "RemoteFunction" },
        RemoveAssets = { "Remotes", "RemoveAllAssets", "RemoteEvent" },
        ResetAvatar = { "Remotes", "ResetCharacterAppearance", "RemoteEvent" },
        OutfitCodes = { "Remotes", "AvatarEditorOutfitCodes", "RemoteFunction" },
        SaveOutfit = { "Remotes", "SaveOutfit", "RemoteFunction" },
        LoadOutfit = { "Remotes", "LoadOutfit", "RemoteFunction" },

        PickTool = { "RE", "1Too1l", "RemoteFunction" },
        ToolsAndProps = { "RE", "1Clea1rTool1s", "RemoteEvent" },
        Props = { "RE", "Props", "RemoteEvent" },
        PropPlaceLast = { "Remotes", "Props_PlaceLast", "RemoteFunction" },
        PropUndo = { "Remotes", "Props_Undo", "RemoteFunction" },
        PropRedo = { "Remotes", "Props_Redo", "RemoteFunction" },

        TakeJob = { "Remotes", "GiveJobUIMenu", "RemoteEvent" },
        QuitJob = { "Remotes", "QuitJob", "RemoteEvent" },
        ToggleBreak = { "Remotes", "ToggleBreak", "RemoteEvent" },

        Car = { "RE", "1Ca1r", "RemoteEvent" },
        NoMotor = { "RE", "1NoMoto1rVehicle1s", "RemoteEvent" },
        NoMotorSpeed = { "Remotes", "SetNoMotorVehicleSpeed", "RemoteFunction" },
        Keyfob = { "RE", "1Ke1yFa1b", "RemoteFunction" },
        Horse = { "RE", "1Hors1eRemot1e", "RemoteEvent" },
        MaxSpeed = { "Remotes", "SetMaxSpeed", "RemoteFunction" },
        AddDrift = { "Remotes", "AddDriftStrength", "RemoteFunction" },
        AddSuspension = { "Remotes", "AddSuspensionLevel", "RemoteFunction" },
        NextSuspension = { "Remotes", "SetNextSuspensionHeight", "RemoteFunction" },
        HeadLights = { "Remotes", "ToggleHeadLights", "RemoteFunction" },
        HazardLights = { "Remotes", "ToggleHazardLights", "RemoteFunction" },
        EmergencyLights = { "Remotes", "ToggleEmergencyLights", "RemoteFunction" },
        EmergencySiren = { "Remotes", "ToggleEmergencySiren", "RemoteFunction" },
        PlayHorn = { "Remotes", "PlayHorn", "RemoteFunction" },
        StopHorn = { "Remotes", "StopHorn", "RemoteFunction" },
        Reposition = { "Remotes", "RepositionVehicle", "RemoteFunction" },
        WheelDecal = { "Remotes", "SetWheelDecal", "RemoteFunction" },

        ClaimLot = { "Remotes", "Lot:Claim", "RemoteFunction" },
        BuildProperty = { "Remotes", "Lot:BuildProperty", "RemoteFunction" },
        UnclaimLot = { "Remotes", "Lot:Unclaim", "RemoteEvent" },
        PropertyColor = { "Remotes", "Property:SetColor", "RemoteEvent" },
        House = { "RE", "1Player1sHous1e", "RemoteEvent" },
        HouseSign = { "RE", "1RPHous1eEven1t", "RemoteEvent" },
        HouseSignColor = { "RE", "1RPHous1eEven1tColo1r", "RemoteEvent" },

        Theme = { "RE", "1Theme1s", "RemoteEvent" },

        PetCreate = { "Remotes", "Pet_Create", "RemoteFunction" },
        PetSpawn = { "Remotes", "Pet_Spawn", "RemoteFunction" },
        PetDespawn = { "Remotes", "Pet_Despawn", "RemoteFunction" },
        PetDelete = { "Remotes", "Pet_Delete", "RemoteFunction" },
        PetList = { "Remotes", "Pet_GetPets", "RemoteFunction" },
        PetName = { "Remotes", "Pet_SetName", "RemoteFunction" },

        AdventClaim = { "Remotes", "Winter2026CalendarClaimToday", "RemoteFunction" },
        SleighClaim = { "Remotes", "Winter2026SleighClaim", "RemoteFunction" },
        WheelTeleport = { "Remotes", "Winter2026TeleportToWheel", "RemoteFunction" },
        PendingReward = { "Remotes", "ClaimPendingReward", "RemoteFunction" },
    },

    -- key = path under ReplicatedStorage.Modules
    Modules = {
        Gamepass = "Client.UI.Gamepass.GamepassController",
        Gamepasses = "Shared.PlayerData.Gamepasses",
        ItemRegistry = "Shared.Item.ItemRegistry",
        InteractableItem = "Shared.Item.InteractableItem",
        Bodies = "Shared.DB.AvatarEditor.CharacterBody.CharacterBodyConfig",
        SkinTones = "Shared.DB.AvatarEditor.SkinTones.SkinTonesConfig",
        Effects = "Shared.DB.AvatarEditor.Emmiters.EmmitersConfig",
        Animations = "Shared.DB.AvatarEditor.Animations.AnimationsConfig",
        Avatars = "Shared.DB.AvatarEditor.Avatars.AvatarsConfig",
        Tools = "Shared.DB.Tools.ToolsConfig",
        Emotes = "Client.Emotes.EmotesController",
        EmoteList = "Shared.DB.Emotes.EmotesConfig",
        PropList = "Client.UI.LoadableEntries.Props",
        VehicleSpeed = "Shared.Game.Vehicles.VehicleSpeedUtil",
        NoMotorVehicles = "Client.Vehicles.NoMotorVehicleController",
        LotUtil = "Shared.Housing.LotUtil",
        PropertyUtil = "Shared.Housing.PropertyUtil",
        Properties = "Shared.DB.Housing.PropertyConfig",
    },

    -- key = path under workspace
    World = {
        Lots = { "001_Lots" },
        HouseDoors = { "WorkspaceCom", "001_MapHouseTeleports" },
        Secrets = { "WorkspaceCom", "001_BrookhavenSecrets" },
        PlacedProps = { "WorkspaceCom", "001_TrafficCones" },
        LocalThemes = { "WorkspaceCom", "LocalThemes" },
        JobGivers = { "JobGivers" },
        SkyDive = { "Spawns!SkyDive", "SpawnToChute" },
        Vehicles = { "Vehicles" },
    },

    Places = {
        ["Spawn"] = Vector3.new(7, 3, 5),
        ["Hospital"] = Vector3.new(-304, 5, 21),
        ["School"] = Vector3.new(-349, 13, 235),
        ["Airport"] = Vector3.new(252, -56, 130),
        ["Bank"] = Vector3.new(6, 16, 266),
        ["Bank vault"] = Vector3.new(-54, -54, 202),
        ["Club Brooks"] = Vector3.new(-92, 10, -122),
        ["Day Care"] = Vector3.new(-156, 3, 142),
        ["Auto Shop"] = Vector3.new(-4, 5, -346),
        ["Town Hall"] = Vector3.new(-388, 11, -127),
        ["Church"] = Vector3.new(-73, -4, -191),
        ["Fire department"] = Vector3.new(-470, 10, -118),
        ["Clothing store"] = Vector3.new(-42, 9, 259),
        ["Yacht"] = Vector3.new(-98, 15, 882),
        ["Camp fires"] = Vector3.new(-304, 3, 636),
        ["Summer camp"] = Vector3.new(-222, 11, 1090),
        ["Horse stables"] = Vector3.new(-867, 5, 11),
        ["Homeless area"] = Vector3.new(-271, 6, -160),
        ["Eagle View"] = Vector3.new(325, 3, -1065),
        ["Criminal base"] = Vector3.new(-316, -27, 60),
        ["Animal rescue"] = Vector3.new(-151, 6, 285),
        ["Pet hospital"] = Vector3.new(-183, 13, 322),
        ["Sky dive top"] = Vector3.new(-21, 2622, 22),
        ["Winter wheel"] = Vector3.new(220, 7, -163),
        ["Winter mountain"] = Vector3.new(857, 87, -395),
        ["Land unlocked"] = Vector3.new(806, 40, -1077),
    },
    JobPlaces = {
        ["Day Care"] = Vector3.new(-176, 5, 129),
        ["Hair & Nails"] = Vector3.new(-56, 4, -124),
        ["Pilot"] = Vector3.new(510, -106, 139),
        ["Police"] = Vector3.new(-113, 5, 30),
        ["Grocery Store"] = Vector3.new(-28, 2, -191),
        ["Jetts"] = Vector3.new(183, 4, 38),
        ["Flight Attendant"] = Vector3.new(428, -106, 100),
        ["Security"] = Vector3.new(311, 4, 71),
        ["Fire House"] = Vector3.new(-447, 3, -109),
        ["Lifeguard"] = Vector3.new(-24, 3, 99),
        ["Church"] = Vector3.new(-46, 37, -185),
        ["S.W.A.T."] = Vector3.new(-157, 3, 28),
    },
    Jobs = {
        "Actor", "Adoption Worker", "Agency", "Animal Adoption", "Astronaut", "At home dad", "At home mom", "Athlete",
        "Babysitter", "Bank", "Bodyguard", "Burger Barn", "Business Person", "Car Wash", "Chef", "Church", "Clothing",
        "Club Brooks", "Construction", "Criminal", "Dancer", "Day Care", "Dentist", "Detective", "Driver", "Farmer",
        "Fire House", "Fisherman", "Fitness Trainer", "Flight Attendant", "Gamer", "Garbage", "Gardener", "Grocery Store",
        "Hair & Nails", "Hospital", "Ice Cream", "Janitor", "Jetts", "Judge", "Lawyer", "Librarian", "Lifeguard", "Maid",
        "Mayor", "Military", "Military Police", "Mo's Pizza", "Model", "Movies", "Musician", "News Reporter",
        "Office Worker", "Paranormal Hunter", "Park Ranger", "Party DJ", "Pastry Chef", "Patient", "Photographer", "Pilot",
        "Police", "Postal Worker", "Principal", "Race Car Driver", "Referee", "Repairman", "S.W.A.T.", "Security",
        "Sell Houses", "Sheriff", "Singer", "Spy", "Stables", "Starbrooks", "State Trooper", "Student", "Taxi Driver",
        "Teacher", "Tow Truck Driver", "UTuber", "Veterinarian", "Volunteer Worker", "Writer",
    },
    Themes = { "Theme004", "Theme008", "Theme009", "Theme014" },
    PassThemes = {
        "Theme001", "Theme002", "Theme003", "Theme005", "Theme006", "Theme007", "Theme010", "Theme011", "Theme012", "Theme013",
    },
    Pets = { "TabbyCat", "BlackCat", "Beagle", "BorderCollie", "Reindeer" },
    PassPets = { "Bunny", "Bengal", "ShibaDoge", "Turtle", "GermanShepherd", "Dachshund", "GoldenRetriever" },
    Wheels = { 6409032379, 4625087298, 16550491491, 4504227802, 12424328898, 6409728408, 12424330467, 6471657544 },
    PassLots = { [7] = true, [27] = true, [28] = true, [29] = true, [30] = true, [31] = true, [32] = true, [33] = true,
        [34] = true, [36] = true, [37] = true, [39] = true },
    -- Unlocked, but the registry gives them no Type; the game's menu spawns them as cars.
    UntypedCars = { PajeroSUV = true, KeiTruck = true },

    NoEffectId = 18610639786,
    CarSpeedCap = 55,
    NoMotorSpeedCap = 25,
    SpawnWait = 9,
    PropReach = 50,
}

if game.PlaceId ~= GAME.PlaceId then
    warn("[FeatherHub] Brookhaven.lua only runs in Brookhaven RP (" .. GAME.PlaceId .. ")")
    return
end
if not game:IsLoaded() then
    game.Loaded:Wait()
end

local env = getgenv and getgenv() or _G
for _, name in ipairs({ "FeatherHubBrookhaven", "FeatherHubMain" }) do
    if env[name] then
        pcall(env[name].Unload)
    end
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local LocalPlayer = Players.LocalPlayer

-- Pure helpers --------------------------------------------------------------

local function trim(text)
    return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function parseRgb(text)
    local r, g, b = tostring(text):match("(%d+)%s*,%s*(%d+)%s*,%s*(%d+)")
    return r and Color3.fromRGB(tonumber(r), tonumber(g), tonumber(b)) or nil
end

local function parseId(text)
    return tonumber(tostring(text or ""):match("%d+"))
end

local function parseWait(text)
    return tonumber(tostring(text):match("wait%s+(%d+)%s+second"))
end

local function naturalKey(text)
    return (tostring(text):lower():gsub("%d+", function(digits)
        return string.format("%09d", tonumber(digits) or 0)
    end))
end

local function sortNatural(list)
    table.sort(list, function(a, b)
        return naturalKey(a) < naturalKey(b)
    end)
    return list
end

local function keysOf(map)
    local keys = {}
    for key in pairs(map) do
        table.insert(keys, key)
    end
    return sortNatural(keys)
end

local function addUnique(map, label, value)
    local name, count = label, 1
    while map[name] ~= nil do
        count += 1
        name = label .. " #" .. count
    end
    map[name] = value
end

local function isFreeEntry(entry)
    return not (entry.IsCategory or entry.Item or entry.RequirementBehaviorData)
end

local function pointInBox(point, cframe, size)
    local at = cframe:PointToObjectSpace(point)
    return math.abs(at.X) <= size.X / 2 and math.abs(at.Y) <= size.Y / 2 and math.abs(at.Z) <= size.Z / 2
end

local function nearestColor(color, choices)
    local best, bestGap
    for _, choice in ipairs(choices) do
        local gap = (Vector3.new(choice.R, choice.G, choice.B) - Vector3.new(color.R, color.G, color.B)).Magnitude
        if not bestGap or gap < bestGap then
            best, bestGap = choice, gap
        end
    end
    return best
end

-- Turns flat thumbstick movement into camera movement, so looking up climbs.
local function tiltToCamera(move, camera)
    local flat = Vector3.new(camera.LookVector.X, 0, camera.LookVector.Z)
    if flat.Magnitude < 0.01 then
        return move
    end
    return camera.LookVector * move:Dot(flat.Unit) + camera.RightVector * move:Dot(camera.RightVector)
end

local function playerLabel(player)
    return string.format("%s (@%s)", player.DisplayName, player.Name)
end

-- Script state --------------------------------------------------------------

local Hub = { Running = true, Connections = {}, Cleanups = {} }
env.FeatherHubBrookhaven = Hub
local Window

local function onUnload(callback)
    table.insert(Hub.Cleanups, callback)
end

function Hub.Unload()
    if not Hub.Running then
        return
    end
    Hub.Running = false
    for _, connection in ipairs(Hub.Connections) do
        connection:Disconnect()
    end
    for _, cleanup in ipairs(Hub.Cleanups) do
        local ok, problem = pcall(cleanup)
        if not ok then
            warn("[FeatherHub] cleanup: " .. tostring(problem))
        end
    end
    if env.FeatherHubBrookhaven == Hub then
        env.FeatherHubBrookhaven = nil
    end
    if Window then
        pcall(function()
            Window:Destroy()
        end)
    end
end

local function connect(signal, callback)
    local connection = signal:Connect(callback)
    table.insert(Hub.Connections, connection)
    return connection
end

local function every(seconds, callback)
    task.spawn(function()
        while Hub.Running do
            local ok, problem = pcall(callback)
            if not ok then
                warn("[FeatherHub] " .. tostring(problem))
                task.wait(2)
            end
            task.wait(seconds)
        end
    end)
end

-- Remembers a property's first value, so switching off puts the game's own value back.
local function override()
    local saved = {}
    local self = {}
    function self.Set(object, property, value)
        saved[object] = saved[object] or {}
        if saved[object][property] == nil then
            saved[object][property] = object[property]
        end
        if object[property] ~= value then
            object[property] = value
        end
    end
    function self.Forget()
        table.clear(saved)
    end
    function self.Restore()
        for object, properties in pairs(saved) do
            for property, value in pairs(properties) do
                pcall(function()
                    object[property] = value
                end)
            end
        end
        table.clear(saved)
    end
    onUnload(self.Restore)
    return self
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

local BASE = "https://raw.githubusercontent.com/AquaHub-Dev/Messa-Hub/main/"
local Library = loadstring(game:HttpGet(BASE .. "Source.lua"))()

local function flag(name)
    local handle = Library.Flags[name]
    return handle and handle:Get()
end

local function say(title, content, kind)
    if Window and Hub.Running then
        Window:Notify({ Title = title, Content = content, Type = kind, Duration = 4 })
    end
end

-- Game access ---------------------------------------------------------------

-- Runs yielding game code on its own thread: a thread that yields inside InvokeServer or a
-- game module comes back without permission to touch the menu, and some calls never return.
local function isolated(timeout, callback, ...)
    local arguments = table.pack(...)
    local result
    task.spawn(function()
        result = table.pack(pcall(callback, table.unpack(arguments, 1, arguments.n)))
    end)
    local deadline = os.clock() + timeout
    while not result and os.clock() < deadline do
        task.wait()
    end
    if not result then
        return false, "No answer in time"
    end
    return table.unpack(result, 1, result.n)
end

local have, missing = {}, {}

local function walkPath(root, names)
    local at = root
    for _, name in ipairs(names) do
        at = at and at:FindFirstChild(name)
    end
    return at
end

local function world(key)
    return walkPath(workspace, GAME.World[key])
end

local function resolveRemotes()
    for key, entry in pairs(GAME.Remotes) do
        local remote = walkPath(ReplicatedStorage, { entry[1], entry[2] })
        if remote and remote:IsA(entry[3]) then
            have[key] = remote
        end
    end
end

local function resolveModules()
    local left = 0
    local folder = ReplicatedStorage:FindFirstChild("Modules")
    for key, path in pairs(GAME.Modules) do
        local module = folder and walkPath(folder, path:split("."))
        if module and module:IsA("ModuleScript") then
            left += 1
            task.spawn(function()
                local ok, value = pcall(require, module)
                if ok and value ~= nil then
                    have[key] = value
                end
                left -= 1
            end)
        end
    end
    local deadline = os.clock() + 12
    while left > 0 and os.clock() < deadline do
        task.wait()
    end
end

ReplicatedStorage:WaitForChild("RE", 10)
ReplicatedStorage:WaitForChild("Remotes", 10)
local Bag = LocalPlayer:WaitForChild("PlayersBag", 10)
resolveRemotes()
resolveModules()

-- Disables a control, and says why on it, when something it uses was not found.
local function need(options, ...)
    local lost = {}
    for _, key in ipairs({ ... }) do
        if have[key] == nil then
            table.insert(lost, key)
            missing[key] = true
        end
    end
    if #lost > 0 then
        options.Disabled = true
        options.Name ..= " (not found)" -- sliders show no description
        options.Desc = "Unavailable, not found: " .. table.concat(lost, ", ")
        options.Callback = nil
        options.CurrentValue = nil
    end
    return options
end

local function fire(key, ...)
    local remote = have[key]
    if not remote then
        return false
    end
    return (pcall(remote.FireServer, remote, ...))
end

local waiting = {}

-- Returns whether the server answered, then its answer.
local function invoke(key, ...)
    local remote = have[key]
    if not remote then
        return false, "Not found in this game version"
    end
    if waiting[key] then
        return false, "Still waiting for the last request"
    end
    return isolated(8, function(...)
        waiting[key] = true
        local result = table.pack(pcall(remote.InvokeServer, remote, ...))
        waiting[key] = nil
        if not result[1] then
            error(result[2], 0)
        end
        return table.unpack(result, 2, result.n)
    end, ...)
end

local function request(title, key, ...)
    local answered, value, message = invoke(key, ...)
    if not answered then
        say(title, tostring(value), "Error")
        return false
    end
    if value == false then
        say(title, type(message) == "string" and message or "The server said no", "Warning")
        return false
    end
    say(title, type(value) == "string" and value or "Done", "Success")
    return true, value, message
end

local function call(key, method, ...)
    local module = have[key]
    if type(module) ~= "table" or type(module[method]) ~= "function" then
        return false, "Not found in this game version"
    end
    return isolated(5, module[method], ...)
end

local function config(key)
    local module = have[key]
    if type(module) ~= "table" then
        return {}
    end
    local ok, list = call(key, module.GetConfig and "GetConfig" or "getConfig")
    return ok and type(list) == "table" and list or {}
end

local function bagValue(...)
    local value = Bag and walkPath(Bag, { ... })
    return value and value:IsA("ValueBase") and value.Value or nil
end

local function owns(name)
    local passes = have.Gamepasses
    local id = type(passes) == "table" and passes[name]
    if id == nil then
        return false
    end
    local ok, owned = call("Gamepass", name == "PREMIUM" and "IsOwnedLegacy" or "IsOwned", id)
    return ok and owned == true
end

local function itemUnlocked(name)
    local registry, kind = have.ItemRegistry, have.InteractableItem
    if not registry or not kind then
        return false
    end
    local ok, unlocked = pcall(function()
        local item = registry.GetItem(name, kind)
        return item == nil or item:IsUnlockedClient() == true
    end)
    return ok and unlocked
end

-- Moving --------------------------------------------------------------------

local lastPlace

local function teleport(position)
    local character, humanoid, root = body()
    if not character then
        say("Teleport", "Your character is not ready", "Warning")
        return false
    end
    if humanoid.Sit then
        humanoid.Sit = false
        local deadline = os.clock() + 1
        while humanoid.SeatPart and os.clock() < deadline do
            task.wait()
        end
        if humanoid.SeatPart or not character.Parent then
            say("Teleport", "Leave your seat first", "Warning")
            return false
        end
    end
    lastPlace = root.Position
    character:PivotTo(CFrame.new(position) * root.CFrame.Rotation)
    root.AssemblyLinearVelocity = Vector3.zero
    return true
end

local function positionOf(instance)
    if not instance then
        return nil
    end
    if instance:IsA("PVInstance") then
        return instance:GetPivot().Position
    end
    local part = instance:FindFirstChildWhichIsA("BasePart", true)
    return part and part.Position
end

local function groundAhead(distance)
    local character, _, root = body()
    if not character then
        return nil
    end
    local rules = RaycastParams.new()
    rules.FilterType = Enum.RaycastFilterType.Exclude
    rules.FilterDescendantsInstances = { character }
    local from = root.Position + root.CFrame.LookVector * distance + Vector3.yAxis * 4
    return workspace:Raycast(from, Vector3.yAxis * -30, rules)
end

local function moveDirection(humanoid, upKey, downKey)
    if UserInputService:GetFocusedTextBox() then
        return Vector3.zero
    end
    local function held(key)
        return UserInputService:IsKeyDown(key) and 1 or 0
    end
    local camera = workspace.CurrentCamera.CFrame
    local direction = camera.LookVector * (held(Enum.KeyCode.W) - held(Enum.KeyCode.S))
        + camera.RightVector * (held(Enum.KeyCode.D) - held(Enum.KeyCode.A))
    if direction.Magnitude == 0 then
        direction = tiltToCamera(humanoid.MoveDirection, camera)
    end
    direction += Vector3.yAxis * (held(upKey or Enum.KeyCode.Space) - held(downKey or Enum.KeyCode.LeftShift))
    return direction.Magnitude > 0 and direction.Unit or direction
end

local function otherPlayers()
    local names = {}
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            table.insert(names, playerLabel(player))
        end
    end
    return sortNatural(names)
end

local function playerFrom(label)
    local name = label and label:match("%(@([^)]+)%)$")
    return name and Players:FindFirstChild(name)
end

Window = Library:CreateFeatherHubWindow({
    Name = "Feather Hub",
    LoadingSubtitle = "Brookhaven RP",
    ToggleUIKeybind = "RightControl",
    ConfigurationSaving = { FolderName = "FeatherHub_Brookhaven" },
    ToggleButton = { Platform = "Both" },
    OnUnload = function()
        Hub.Unload()
    end,
})

-- Player --------------------------------------------------------------------

do
    local Tab = Window:CreateTab({ Name = "Player", Icon = "user", Desc = "Movement and camera" })
    local Movement = Tab:CreateGroupbox({ Name = "Movement", Side = "Left", Icon = "footprints" })
    local Camera = Tab:CreateGroupbox({ Name = "Camera", Side = "Right", Icon = "video" })

    local walk, jump, solid = override(), override(), override()
    local view, zoom, occlusion, gravity = override(), override(), override(), override()
    local function restoreWhenOff(saved)
        return function(on)
            if not on then
                saved.Restore()
            end
        end
    end

    Movement:CreateToggle({ Name = "Walk speed", Flag = "SpeedOn", Desc = "Keeps your speed at the value below", Callback = restoreWhenOff(walk) })
    Movement:CreateSlider({ Name = "Speed", Flag = "Speed", Range = { 16, 200 }, Increment = 1, CurrentValue = 32, DependsOn = "SpeedOn" })
    Movement:CreateToggle({ Name = "Jump power", Flag = "JumpOn", Desc = "Keeps your jump at the value below", Callback = restoreWhenOff(jump) })
    Movement:CreateSlider({ Name = "Jump", Flag = "Jump", Range = { 50, 300 }, Increment = 5, CurrentValue = 80, DependsOn = "JumpOn" })
    Movement:CreateToggle({ Name = "Infinite jump", Flag = "InfiniteJump", Desc = "Jump again in the air" })
    Movement:CreateToggle({ Name = "Fly", Flag = "Fly", Desc = "Move keys, Space up, Left Shift down. On a phone, look up or down while moving" })
    Movement:CreateSlider({ Name = "Fly speed", Flag = "FlySpeed", Range = { 10, 200 }, Increment = 5, CurrentValue = 50, DependsOn = "Fly" })
    Movement:CreateToggle({ Name = "Noclip", Flag = "Noclip", Desc = "Walk through walls" })
    Movement:CreateToggle({ Name = "Gravity", Flag = "GravityOn", Desc = "Only changes your own physics", Callback = restoreWhenOff(gravity) })
    Movement:CreateSlider({ Name = "Gravity strength", Flag = "Gravity", Range = { 10, 300 }, Increment = 5, CurrentValue = 100, DependsOn = "GravityOn" })
    Movement:CreateToggle({ Name = "Click teleport", Flag = "ClickTeleport", Desc = "Left Ctrl and click. On a phone, tap the spot" })

    Camera:CreateToggle({ Name = "Custom field of view", Flag = "FovOn", Callback = restoreWhenOff(view) })
    Camera:CreateSlider({ Name = "Field of view", Flag = "Fov", Range = { 40, 120 }, Increment = 1, CurrentValue = 90, DependsOn = "FovOn" })
    Camera:CreateToggle({ Name = "Unlimited zoom", Flag = "Zoom", Desc = "Zoom out as far as you like", Callback = function(on)
        if on then
            zoom.Set(LocalPlayer, "CameraMaxZoomDistance", 100000)
        else
            zoom.Restore()
        end
    end })
    Camera:CreateToggle({ Name = "See through walls", Flag = "CameraClip", Desc = "The camera no longer stops at walls", Callback = function(on)
        if on then
            occlusion.Set(LocalPlayer, "DevCameraOcclusionMode", Enum.DevCameraOcclusionMode.Invisicam)
        else
            occlusion.Restore()
        end
    end })

    connect(UserInputService.JumpRequest, function()
        local _, humanoid = body()
        if humanoid and flag("InfiniteJump") and not flag("Fly") then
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
    onUnload(stopFlying)

    connect(RunService.Heartbeat, function()
        if flag("FovOn") and workspace.CurrentCamera then
            view.Set(workspace.CurrentCamera, "FieldOfView", flag("Fov"))
        end
        if flag("GravityOn") then
            gravity.Set(workspace, "Gravity", flag("Gravity"))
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
        -- In a seat this force would drag the whole vehicle along.
        if flag("Fly") and not humanoid.SeatPart then
            if not flyForce or flyForce.Parent ~= root then
                stopFlying()
                flyForce = Instance.new("BodyVelocity")
                flyForce.MaxForce = Vector3.one * 1e6
                flyForce.Parent = root
            end
            flyForce.Velocity = moveDirection(humanoid) * flag("FlySpeed")
        else
            stopFlying()
        end
    end)

    -- The part list is rebuilt once a second instead of on every physics step.
    local parts, partsOf, partsAt = {}, nil, 0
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

    connect(LocalPlayer.CharacterAdded, function()
        walk.Forget()
        jump.Forget()
        solid.Forget()
    end)

    local function teleportToScreen(point)
        local character, humanoid = body()
        if not character then
            return
        end
        local rules = RaycastParams.new()
        rules.FilterType = Enum.RaycastFilterType.Exclude
        rules.FilterDescendantsInstances = { character }
        local ray = workspace.CurrentCamera:ScreenPointToRay(point.X, point.Y)
        local hit = workspace:Raycast(ray.Origin, ray.Direction * 5000, rules)
        if hit then
            teleport(hit.Position + Vector3.yAxis * (humanoid.HipHeight + 2))
        end
    end
    connect(UserInputService.InputBegan, function(input, used)
        if not used and flag("ClickTeleport") and input.UserInputType == Enum.UserInputType.MouseButton1
            and UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
            teleportToScreen(input.Position)
        end
    end)
    connect(UserInputService.TouchTap, function(points, used)
        if not used and flag("ClickTeleport") and points[1] then
            teleportToScreen(points[1])
        end
    end)
end

-- Players and visuals -------------------------------------------------------

do
    local Tab = Window:CreateTab({ Name = "Visuals", Icon = "eye", Desc = "ESP, players and screen" })
    local Esp = Tab:CreateGroupbox({ Name = "Player ESP", Side = "Left", Icon = "eye" })
    local People = Tab:CreateGroupbox({ Name = "Players", Side = "Right", Icon = "users" })
    local Screen = Tab:CreateGroupbox({ Name = "Screen", Side = "Right", Icon = "monitor" })

    Esp:CreateToggle({ Name = "Player ESP", Flag = "Esp", Desc = "Shows players through walls" })
    Esp:CreateToggle({ Name = "Names", Flag = "EspName", CurrentValue = true, DependsOn = "Esp" })
    Esp:CreateToggle({ Name = "Highlight", Flag = "EspOutline", CurrentValue = true, DependsOn = "Esp" })
    Esp:CreateToggle({ Name = "Distance", Flag = "EspDistance", CurrentValue = true, DependsOn = "Esp" })
    Esp:CreateSlider({ Name = "Max distance", Flag = "EspRange", Range = { 100, 5000 }, Increment = 100, CurrentValue = 2000, Suffix = " studs", DependsOn = "Esp" })
    Esp:CreateColorPicker({ Name = "Colour", Flag = "EspColor", Color = Color3.fromRGB(190, 140, 255) })

    local folder = Instance.new("Folder")
    folder.Name = "FeatherHubEsp"
    folder.Parent = gethui and gethui() or game:GetService("CoreGui")
    onUnload(function()
        folder:Destroy()
    end)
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
            gui.Parent = folder
            local label = Instance.new("TextLabel")
            label.BackgroundTransparency = 1
            label.Size = UDim2.fromScale(1, 1)
            label.Font = Enum.Font.GothamBold
            label.TextSize = 13
            label.TextStrokeTransparency = 0.4
            label.Parent = gui
            local outline = Instance.new("Highlight")
            outline.FillTransparency = 0.8
            outline.Parent = folder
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
            if player == LocalPlayer or not head or distance > range then
                removeMark(player)
            else
                local mark, text = markFor(player), {}
                if flag("EspName") then
                    table.insert(text, player.DisplayName)
                end
                if flag("EspDistance") then
                    table.insert(text, string.format("%d studs", distance))
                end
                mark.Gui.Adornee = head
                mark.Label.Text = table.concat(text, "  ")
                mark.Label.TextColor3 = color
                mark.Outline.Enabled = flag("EspOutline")
                mark.Outline.Adornee = character
                mark.Outline.FillColor = color
                mark.Outline.OutlineColor = color
            end
        end
    end

    every(0.2, function()
        if flag("Esp") then
            updateEsp()
        elseif next(marks) then
            for player in pairs(marks) do
                removeMark(player)
            end
        end
    end)
    connect(Players.PlayerRemoving, removeMark)

    local Picker = People:CreateDropdown({ Name = "Player", Options = otherPlayers(), NoneText = "Pick a player" })
    local function refreshPlayers()
        task.defer(function()
            if Hub.Running then
                Picker:SetOptions(otherPlayers(), { KeepSelection = true, Silent = true })
            end
        end)
    end
    connect(Players.PlayerAdded, refreshPlayers)
    connect(Players.PlayerRemoving, refreshPlayers)

    local spectating = false
    local function stopSpectating()
        if spectating then
            spectating = false
            local _, humanoid = body()
            if humanoid and workspace.CurrentCamera then
                workspace.CurrentCamera.CameraSubject = humanoid
            end
        end
    end
    onUnload(stopSpectating)

    local Spectate = People:CreateToggle({ Name = "Spectate", Desc = "Your camera follows the picked player", Callback = function(on)
        if not on then
            stopSpectating()
        end
    end })
    every(0.25, function()
        if not Spectate:Get() then
            return
        end
        local player = playerFrom(Picker:Get())
        local target = player and player.Character and player.Character:FindFirstChildOfClass("Humanoid")
        if target then
            spectating = true
            if workspace.CurrentCamera.CameraSubject ~= target then
                workspace.CurrentCamera.CameraSubject = target
            end
        else
            stopSpectating()
        end
    end)
    People:CreateButton({ Name = "Teleport to player", Callback = function()
        local player = playerFrom(Picker:Get())
        local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        if root then
            teleport(root.Position + root.CFrame.LookVector * -4 + Vector3.yAxis)
        else
            say("Teleport", "Pick a player who is in the world", "Warning")
        end
    end })

    local light, fog, effects = override(), override(), override()
    local function applyFullbright()
        light.Set(Lighting, "Brightness", 2)
        light.Set(Lighting, "ClockTime", 14)
        light.Set(Lighting, "GlobalShadows", false)
        light.Set(Lighting, "Ambient", Color3.fromRGB(180, 180, 180))
        light.Set(Lighting, "OutdoorAmbient", Color3.fromRGB(180, 180, 180))
    end
    local function applyNoFog()
        fog.Set(Lighting, "FogStart", 0)
        fog.Set(Lighting, "FogEnd", 1e6)
        for _, item in ipairs(Lighting:GetChildren()) do
            if item:IsA("Atmosphere") then
                fog.Set(item, "Density", 0)
            end
        end
    end
    -- The game's day cycle and themes write these values again, so they are kept in place.
    every(0.5, function()
        if flag("Fullbright") then
            applyFullbright()
        end
        if flag("NoFog") then
            applyNoFog()
        end
    end)

    local effectsAdded, effectsRun = nil, 0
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
    onUnload(function()
        setFpsBoost(false)
    end)

    Screen:CreateToggle({ Name = "Fullbright", Flag = "Fullbright", Desc = "Lights up dark places", Callback = function(on)
        if on then
            applyFullbright()
        else
            light.Restore()
        end
    end })
    Screen:CreateToggle({ Name = "No fog", Flag = "NoFog", Callback = function(on)
        if on then
            applyNoFog()
        else
            fog.Restore()
        end
    end })
    Screen:CreateToggle({ Name = "FPS boost", Flag = "FpsBoost", Desc = "Turns particles, trails and beams off", Callback = setFpsBoost })
end

-- Teleports -----------------------------------------------------------------

do
    local Tab = Window:CreateTab({ Name = "Teleports", Icon = "map-pin", Desc = "Places, jobs, houses and secrets" })
    local Map = Tab:CreateGroupbox({ Name = "Map", Side = "Left", Icon = "map" })
    local Saved = Tab:CreateGroupbox({ Name = "My places", Side = "Right", Icon = "bookmark" })
    local Options = Tab:CreateGroupbox({ Name = "Options", Side = "Right", Icon = "settings" })

    Options:CreateSlider({ Name = "Land higher", Flag = "TeleportLift", Tooltip = "Raise it if you land inside something", Range = { 0, 30 }, Increment = 1, CurrentValue = 3, Suffix = " studs" })
    Options:CreateButton({ Name = "Go back", Desc = "To where you were before the last teleport", Callback = function()
        if lastPlace then
            teleport(lastPlace)
        end
    end })

    local function goTo(position)
        if position then
            teleport(position + Vector3.yAxis * (flag("TeleportLift") or 3))
        else
            say("Teleport", "That place is not in the world right now", "Warning")
        end
    end

    -- find(name) runs on click, so a moved or rebuilt model is followed.
    local function addList(name, options, find)
        local list = Map:CreateDropdown({ Name = name, Options = options(), NoneText = "Pick one" })
        Map:CreateButton({ Name = "Go to " .. name:lower(), Callback = function()
            local picked = list:Get()
            if picked then
                goTo(find(picked))
            else
                say("Teleport", "Pick a place first", "Warning")
            end
        end })
        return list
    end

    local function childMap(key)
        local map, folder = {}, world(key)
        for _, child in ipairs(folder and folder:GetChildren() or {}) do
            if positionOf(child) then
                addUnique(map, child.Name, child)
            end
        end
        return map
    end

    addList("Place", function()
        return keysOf(GAME.Places)
    end, function(name)
        return name == "Sky dive top" and positionOf(world("SkyDive")) or GAME.Places[name]
    end)
    addList("Job", function()
        local names = childMap("JobGivers")
        for name in pairs(GAME.JobPlaces) do
            names[name] = names[name] or true
        end
        return keysOf(names)
    end, function(name)
        return positionOf(childMap("JobGivers")[name]) or GAME.JobPlaces[name]
    end)

    local houseLabels = {}
    local function houseOptions()
        houseLabels = {}
        for name, door in pairs(childMap("HouseDoors")) do
            houseLabels["Entrance: " .. name] = door
        end
        local lots = world("Lots")
        for _, lot in ipairs(lots and lots:GetChildren() or {}) do
            if lot.Name ~= "For Sale" and positionOf(lot) then
                addUnique(houseLabels, lot.Name, lot)
            end
        end
        return keysOf(houseLabels)
    end
    local Houses = addList("House", houseOptions, function(name)
        local target = houseLabels[name]
        return target and target.Parent and positionOf(target)
    end)
    Map:CreateButton({ Name = "Refresh houses", Callback = function()
        Houses:SetOptions(houseOptions(), { KeepSelection = true, Silent = true })
    end })
    addList("Secret", function()
        return keysOf(childMap("Secrets"))
    end, function(name)
        return positionOf(childMap("Secrets")[name])
    end)
    for _, key in ipairs({ "HouseDoors", "Lots", "Secrets" }) do
        if not world(key) then
            missing["workspace " .. key] = true
        end
    end

    local FILE = "FeatherHub_Brookhaven_places.json"
    local canSave = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
    local places = {}
    if canSave then
        pcall(function()
            if isfile(FILE) then
                for name, at in pairs(HttpService:JSONDecode(readfile(FILE))) do
                    places[name] = Vector3.new(at[1], at[2], at[3])
                end
            end
        end)
    end
    local function storePlaces()
        if not canSave then
            return
        end
        local data = {}
        for name, at in pairs(places) do
            data[name] = { at.X, at.Y, at.Z }
        end
        local ok = pcall(function()
            writefile(FILE, HttpService:JSONEncode(data))
        end)
        if not ok then
            say("My places", "Your executor could not write the file", "Error")
        end
    end

    local NameBox = Saved:CreateInput({ Name = "Name", PlaceholderText = "My spot" })
    local SavedList
    Saved:CreateButton({ Name = "Save this position", Desc = canSave and "Kept for next time" or "Your executor has no files: kept until you unload", Callback = function()
        local _, _, root = body()
        local name = trim(NameBox:Get())
        if not root or name == "" then
            say("My places", root and "Type a name first" or "Your character is not ready", "Warning")
            return
        end
        places[name] = root.Position
        storePlaces()
        SavedList:SetOptions(keysOf(places), { KeepSelection = true, Silent = true })
        SavedList:Set(name, true)
    end })
    SavedList = Saved:CreateDropdown({ Name = "Saved", Options = keysOf(places), NoneText = "Pick one" })
    Saved:CreateButton({ Name = "Go there", Callback = function()
        local at = places[SavedList:Get() or ""]
        if at then
            teleport(at)
        end
    end })
    Saved:CreateButton({ Name = "Delete", Confirm = true, Callback = function()
        local name = SavedList:Get()
        if name then
            places[name] = nil
            storePlaces()
            SavedList:SetOptions(keysOf(places), { Silent = true })
        end
    end })
end

-- Character -----------------------------------------------------------------

do
    local Tab = Window:CreateTab({ Name = "Character", Icon = "shirt", Desc = "Name, look and emotes" })
    local Identity = Tab:CreateSubTab({ Name = "Name", Icon = "tag" })
    local Look = Tab:CreateSubTab({ Name = "Avatar", Icon = "shirt" })
    local Moves = Tab:CreateSubTab({ Name = "Emotes", Icon = "smile" })

    local Text = Identity:CreateGroupbox({ Name = "RP name and bio", Side = "Left", Icon = "tag" })
    local Colors = Identity:CreateGroupbox({ Name = "Colours", Side = "Right", Icon = "palette" })

    local textReadyAt, textSentAt = 0, -math.huge
    if have.Notify then
        connect(have.Notify.OnClientEvent, function(message)
            -- Other features get the same kind of message.
            local seconds = os.clock() - textSentAt < 3 and parseWait(message)
            if seconds then
                textReadyAt = math.max(textReadyAt, os.clock() + seconds)
            end
        end)
    end
    -- The server's cooldown grows with every refused call, so nothing is sent while it runs.
    local function sendText(kind, text)
        local left = math.ceil(textReadyAt - os.clock())
        if left > 0 then
            say("RP name", "Wait " .. left .. " more seconds", "Warning")
            return
        end
        textSentAt = os.clock()
        fire("NameText", kind, text)
    end
    local NameBox = Text:CreateInput({ Name = "RP name", PlaceholderText = "Your name" })
    Text:CreateButton(need({ Name = "Set name", Desc = "Empty removes it. The game limits how often you can change it", Callback = function()
        sendText("RolePlayName", trim(NameBox:Get()))
    end }, "NameText"))
    local BioBox = Text:CreateInput({ Name = "Bio", PlaceholderText = "Your bio" })
    Text:CreateButton(need({ Name = "Set bio", Desc = "Empty removes it", Callback = function()
        sendText("RolePlayBio", trim(BioBox:Get()))
    end }, "NameText"))

    local COLOR_ACTIONS = { TextBox = "PickingRPNameColor", TextBoxBio = "PickingRPBioColor" }
    local firstColor = {}
    local function currentColor(box)
        local character = LocalPlayer.Character
        local label = character and walkPath(character, { "Head", "NameGUI", box })
        return label and label:IsA("TextLabel") and label.TextColor3 or nil
    end
    local function stopRainbow(box)
        if firstColor[box] then
            fire("NameColor", COLOR_ACTIONS[box], firstColor[box])
            firstColor[box] = nil
        end
    end
    local function addColor(name, box, flagName)
        local picker = Colors:CreateColorPicker({ Name = name .. " colour", Color = Color3.new(1, 1, 1) })
        local rainbow
        Colors:CreateButton(need({ Name = "Apply " .. name:lower() .. " colour", Callback = function()
            firstColor[box] = nil
            rainbow:Set(false)
            fire("NameColor", COLOR_ACTIONS[box], picker:Get())
        end }, "NameColor"))
        rainbow = Colors:CreateToggle(need({ Name = "Rainbow " .. name:lower(), Flag = flagName, Desc = "Only your own text. Your colour comes back after", Callback = function(on)
            if not on then
                stopRainbow(box)
            end
        end }, "NameColor"))
        onUnload(function()
            stopRainbow(box)
        end)
    end
    addColor("Name", "TextBox", "RainbowName")
    addColor("Bio", "TextBoxBio", "RainbowBio")
    Colors:CreateSlider({ Name = "Rainbow speed", Flag = "RainbowSpeed", Range = { 1, 10 }, Increment = 1, CurrentValue = 3 })
    every(0.3, function()
        for box, flagName in pairs({ TextBox = "RainbowName", TextBoxBio = "RainbowBio" }) do
            if flag(flagName) then
                firstColor[box] = firstColor[box] or currentColor(box) or Color3.new(1, 1, 1)
                fire("NameColor", COLOR_ACTIONS[box], Color3.fromHSV(os.clock() * flag("RainbowSpeed") / 30 % 1, 0.75, 1))
            end
        end
    end)

    local Shape = Look:CreateGroupbox({ Name = "Body", Side = "Left", Icon = "user" })
    local Wear = Look:CreateGroupbox({ Name = "Wear by ID", Side = "Left", Icon = "shirt" })
    local Style = Look:CreateGroupbox({ Name = "Style", Side = "Right", Icon = "sparkles" })
    local Outfits = Look:CreateGroupbox({ Name = "Outfits", Side = "Right", Icon = "save" })

    local function addPick(group, name, choices, button, apply, ...)
        local names = keysOf(choices)
        local list = group:CreateDropdown({ Name = name, Options = names, NoneText = "Pick one" })
        group:CreateButton(need({ Name = button, Callback = function()
            local picked = list:Get()
            if picked then
                apply(choices[picked], picked)
            else
                say(name, "Pick one first", "Warning")
            end
        end }, ...))
    end

    local tones = {}
    for _, entry in pairs(config("SkinTones")) do
        local color = parseRgb(entry.Color)
        if color then
            addUnique(tones, tostring(entry.ColorName), color)
        end
    end
    addPick(Shape, "Skin tone", tones, "Apply skin tone", function(color)
        fire("BodyColor", color)
    end, "BodyColor", "SkinTones")
    local SkinColor = Shape:CreateColorPicker({ Name = "Any skin colour", Color = Color3.fromRGB(234, 184, 146) })
    Shape:CreateButton(need({ Name = "Apply skin colour", Callback = function()
        fire("BodyColor", SkinColor:Get())
    end }, "BodyColor"))
    Shape:CreateButtonRow({
        { Name = "Smaller", Callback = function()
            fire("BodySize", false)
        end },
        { Name = "Bigger", Callback = function()
            fire("BodySize", true)
        end },
    })
    if not have.BodySize then
        missing.BodySize = true
    end
    local bodies = {}
    for _, entry in pairs(config("Bodies")) do
        if entry.Name and entry.CollectionIds then
            addUnique(bodies, entry.Name, entry.CollectionIds)
        end
    end
    addPick(Shape, "Body type", bodies, "Apply body type", function(ids)
        request("Body type", "BodyType", ids)
    end, "BodyType", "Bodies")

    local ItemBox = Wear:CreateInput({ Name = "Item ID", PlaceholderText = "Number or link" })
    local WEAR_KINDS = { ["Accessory, face or hair"] = "Wear", Shirt = "WearShirt", Pants = "WearPants", Bundle = "WearBundle" }
    local WearKind = Wear:CreateDropdown({ Name = "Kind", Options = keysOf(WEAR_KINDS), CurrentOption = "Accessory, face or hair", AllowNone = false })
    Wear:CreateButton(need({ Name = "Wear", Desc = "An accessory you already wear comes off", Callback = function()
        local id = parseId(ItemBox:Get())
        if id then
            request("Wear", WEAR_KINDS[WearKind:Get()], id)
        else
            say("Wear", "Type an item ID first", "Warning")
        end
    end }, "Wear", "WearShirt", "WearPants", "WearBundle"))

    local effects = {}
    for _, entry in pairs(config("Effects")) do
        if entry.Id and not entry.EmmitersVIP and tonumber(entry.Id) ~= GAME.NoEffectId then
            addUnique(effects, tostring(entry.Name), tonumber(entry.Id))
        end
    end
    addPick(Style, "Effect", effects, "Apply effect", function(id)
        request("Effect", "Effect", id)
    end, "Effect", "Effects")
    Style:CreateButton(need({ Name = "Remove effect", Callback = function()
        request("Effect", "Effect", GAME.NoEffectId)
    end }, "Effect"))

    local avatars = {}
    for name in pairs(config("Avatars")) do
        avatars[tostring(name)] = tostring(name)
    end
    addPick(Style, "Preset avatar", avatars, "Become this avatar", function(name)
        request("Preset avatar", "PresetAvatar", name)
    end, "PresetAvatar", "Avatars")

    local animations = {}
    for name, entry in pairs(config("Animations")) do
        if type(entry) == "table" and entry.bundleId then
            animations[tostring(name)] = entry
        end
    end
    addPick(Style, "Animation pack", animations, "Apply animations", function(entry)
        local worn, problem = 0, nil
        for _, piece in ipairs({ "Walk", "Run", "Idle", "Jump", "Fall", "Climb", "Swim" }) do
            local id = tonumber(entry[piece])
            if id then
                local answered, ok, message = invoke("Wear", id, tonumber(entry.bundleId))
                if answered and ok ~= false then
                    worn += 1
                else
                    problem = answered and message or ok
                end
                task.wait(0.2)
            end
        end
        say("Animation pack", worn .. " pieces applied" .. (problem and ". " .. tostring(problem) or ""), problem and "Warning" or "Success")
    end, "Wear", "Animations")

    local CodeBox = Outfits:CreateInput({ Name = "Outfit code", PlaceholderText = "BH-AE-..." })
    Outfits:CreateButton(need({ Name = "Copy my outfit code", Callback = function()
        local answered, ok, code = invoke("OutfitCodes", "Export")
        if answered and ok == true and type(code) == "string" then
            CodeBox:Set(code, true)
            Window:CopyToClipboard(code, "Outfit code")
        else
            say("Outfit code", tostring(answered and code or ok), "Warning")
        end
    end }, "OutfitCodes"))
    Outfits:CreateButton(need({ Name = "Wear this code", Callback = function()
        local code = trim(CodeBox:Get())
        if code ~= "" then
            request("Outfit code", "OutfitCodes", "Load", code)
        end
    end }, "OutfitCodes"))
    local Slot = Outfits:CreateStepper({ Name = "Save slot", Range = { 1, 20 }, Increment = 1, CurrentValue = 1 })
    local SlotName = Outfits:CreateInput({ Name = "Slot name", PlaceholderText = "Up to 15 letters" })
    Outfits:CreateButton(need({ Name = "Save into slot", Desc = "Replaces what is in the slot", Confirm = true, Callback = function()
        local name = trim(SlotName:Get()):sub(1, 15)
        request("Save outfit", "SaveOutfit", Slot:Get(), name ~= "" and name or "Outfit " .. Slot:Get())
    end }, "SaveOutfit"))
    Outfits:CreateButton(need({ Name = "Load slot", Callback = function()
        request("Load outfit", "LoadOutfit", Slot:Get())
    end }, "LoadOutfit"))
    Outfits:CreateButton(need({ Name = "Undo last change", Callback = function()
        request("Undo", "UndoAvatar")
    end }, "UndoAvatar"))
    Outfits:CreateButton(need({ Name = "Take everything off", Confirm = true, Callback = function()
        fire("RemoveAssets")
    end }, "RemoveAssets"))
    Outfits:CreateButton(need({ Name = "Back to my Roblox avatar", Confirm = true, Callback = function()
        fire("ResetAvatar")
    end }, "ResetAvatar"))

    local Emote = Moves:CreateGroupbox({ Name = "Emotes", Side = "Left", Icon = "smile" })
    local emotes = {}
    if have.Emotes then
        isolated(5, function()
            for _, entry in pairs(config("EmoteList")) do
                local ok, unlocked = pcall(have.Emotes.IsEmoteUnlocked, entry)
                if ok and unlocked and entry.Name then
                    addUnique(emotes, entry.Name, entry)
                end
            end
        end)
    end
    addPick(Emote, "Emote", emotes, "Play emote", function(entry)
        local ok, problem = call("Emotes", "PlayEmote", entry, true)
        if not ok then
            say("Emote", tostring(problem), "Error")
        end
    end, "Emotes", "EmoteList")
    Emote:CreateButton(need({ Name = "Stop emote", Callback = function()
        call("Emotes", "StopEmote")
    end }, "Emotes"))
end

-- Items ---------------------------------------------------------------------

do
    local Tab = Window:CreateTab({ Name = "Items", Icon = "wrench", Desc = "Tools, props and jobs" })
    local Tools = Tab:CreateGroupbox({ Name = "Tools", Side = "Left", Icon = "wrench" })
    local Jobs = Tab:CreateGroupbox({ Name = "Jobs", Side = "Left", Icon = "briefcase" })
    local Props = Tab:CreateGroupbox({ Name = "Props", Side = "Right", Icon = "box" })

    local freeTools = {}
    isolated(8, function()
        for name, entry in pairs(config("Tools")) do
            if type(entry) == "table" and isFreeEntry(entry) and not entry.GunSkin and itemUnlocked(name) then
                table.insert(freeTools, name)
            end
        end
    end)
    sortNatural(freeTools)

    local function giveTool(name)
        local answered, given = invoke("PickTool", "PickingTools", name)
        return answered and given ~= false
    end

    local ToolList = Tools:CreateDropdown({ Name = "Tool", Options = freeTools, NoneText = "Pick a tool" })
    Tools:CreateButton(need({ Name = "Give tool", Callback = function()
        local name = ToolList:Get()
        if not name then
            say("Tools", "Pick a tool first", "Warning")
        elseif not giveTool(name) then
            say("Tools", name .. " is not available to you", "Warning")
        end
    end }, "PickTool", "Tools", "ItemRegistry", "InteractableItem"))
    local giving = false
    Tools:CreateButton(need({ Name = "Give all free tools", Desc = #freeTools .. " tools, one at a time. Press again to stop", Callback = function()
        if giving then
            giving = false
            return
        end
        giving = true
        local given = 0
        for _, name in ipairs(freeTools) do
            if not giving or not Hub.Running then
                break
            end
            if giveTool(name) then
                given += 1
            end
            task.wait(0.25)
        end
        giving = false
        say("Tools", given .. " tools given", "Success")
    end }, "PickTool", "Tools", "ItemRegistry", "InteractableItem"))
    Tools:CreateButton(need({ Name = "Clear my tools", Callback = function()
        giving = false
        fire("ToolsAndProps", "ClearAllTools")
    end }, "ToolsAndProps"))

    Jobs:CreateStatus({ Name = "Current job", Value = "None", UpdateRate = 1, Update = function()
        local name = bagValue("Job", "JobName")
        return name and name ~= "" and tostring(name) or "None"
    end })
    local JobList = Jobs:CreateDropdown({ Name = "Job", Options = GAME.Jobs, NoneText = "Pick a job" })
    Jobs:CreateButton(need({ Name = "Take job", Callback = function()
        if JobList:Get() then
            fire("TakeJob", JobList:Get())
        end
    end }, "TakeJob"))
    Jobs:CreateButton(need({ Name = "Quit job", Callback = function()
        local name = bagValue("Job", "JobName")
        if name and name ~= "" then
            fire("QuitJob", name)
        end
    end }, "QuitJob"))
    Jobs:CreateButton(need({ Name = "Start or end break", Desc = "Not tested", Callback = function()
        fire("ToggleBreak")
    end }, "ToggleBreak"))

    local categories = {}
    if type(have.PropList) == "table" and type(have.PropList.Entries) == "table" then
        for _, entry in pairs(have.PropList.Entries) do
            if isFreeEntry(entry) and not entry.PropVIP and not entry.PassRequired and entry.Name and entry.Category then
                categories[entry.Category] = categories[entry.Category] or {}
                categories[entry.Category][entry.Name] = true
            end
        end
    end

    Props:CreateStatus({ Name = "My props", Value = "0", UpdateRate = 2, Update = function()
        local folder, count = world("PlacedProps"), 0
        for _, prop in ipairs(folder and folder:GetChildren() or {}) do
            if prop.Name == "Prop" .. LocalPlayer.Name then
                count += 1
            end
        end
        return count .. " placed"
    end })
    local PropList
    local Category = Props:CreateDropdown({ Name = "Category", Options = keysOf(categories), NoneText = "Pick one", Callback = function(name)
        PropList:SetOptions(keysOf(categories[name] or {}), { Silent = true })
    end })
    PropList = Props:CreateDropdown({ Name = "Prop", Options = {}, NoneText = "Pick a category first" })

    local function propMaker()
        local character, humanoid = body()
        local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
        if not character or not backpack then
            return nil
        end
        local tool = character:FindFirstChild("PropMaker") or backpack:FindFirstChild("PropMaker")
        if not tool and giveTool("PropMaker") then
            tool = backpack:WaitForChild("PropMaker", 2)
        end
        if tool and tool:IsA("Tool") and tool.Parent ~= character then
            humanoid:EquipTool(tool)
        end
        return tool
    end

    Props:CreateButton(need({ Name = "Place in front of me", Desc = "The game allows 15 props on public servers", Callback = function()
        local category, name = Category:Get(), PropList:Get()
        if not category or not name then
            say("Props", "Pick a prop first", "Warning")
            return
        end
        local tool = propMaker()
        local place = tool and tool:WaitForChild("Tool_PropMake", 2)
        if not place then
            say("Props", "The PropMaker tool is not available", "Warning")
            return
        end
        if bagValue("PropName") ~= name then
            fire("ToolsAndProps", "RequestingPropName", name, category, nil)
            local deadline = os.clock() + 2
            while bagValue("PropName") ~= name and os.clock() < deadline do
                task.wait()
            end
        end
        if bagValue("PropName") ~= name then
            say("Props", "The server did not select " .. name, "Warning")
            return
        end
        local ground = groundAhead(8)
        if ground then
            place:FireServer(ground.Instance, ground.Position)
        else
            say("Props", "There is no ground in front of you", "Warning")
        end
    end }, "ToolsAndProps", "PickTool", "PropList"))
    Props:CreateButton(need({ Name = "Place the last one again", Callback = function()
        local ground = groundAhead(8)
        local _, _, root = body()
        if ground and (ground.Position - root.Position).Magnitude < GAME.PropReach then
            request("Props", "PropPlaceLast", ground.Position)
        end
    end }, "PropPlaceLast"))
    Props:CreateButton(need({ Name = "Undo", Callback = function()
        request("Undo prop", "PropUndo", "shortcut")
    end }, "PropUndo"))
    Props:CreateButton(need({ Name = "Redo", Callback = function()
        request("Redo prop", "PropRedo", "shortcut")
    end }, "PropRedo"))
    local PropColor = Props:CreateColorPicker({ Name = "Prop colour", Color = Color3.new(1, 1, 1) })
    Props:CreateButton(need({ Name = "Colour the last prop", Desc = "Only props that can change colour", Callback = function()
        fire("Props", "ChangePropColor", PropColor:Get())
    end }, "Props"))
    Props:CreateButton(need({ Name = "Put prop selection away", Callback = function()
        fire("ToolsAndProps", "ClearPropSelection")
    end }, "ToolsAndProps"))
    Props:CreateButton(need({ Name = "Clear all my props", Confirm = true, Callback = function()
        fire("ToolsAndProps", "ClearAllProps")
    end }, "ToolsAndProps"))
end

-- Vehicles ------------------------------------------------------------------

do
    local Tab = Window:CreateTab({ Name = "Vehicles", Icon = "car", Desc = "Spawn, tune and drive" })
    local Spawn = Tab:CreateGroupbox({ Name = "Spawn", Side = "Left", Icon = "car" })
    local Ride = Tab:CreateGroupbox({ Name = "Bikes and horses", Side = "Left", Icon = "footprints" })
    local Tune = Tab:CreateGroupbox({ Name = "While you drive", Side = "Right", Icon = "wrench" })
    local Drive = Tab:CreateGroupbox({ Name = "Boost and fly", Side = "Right", Icon = "zap" })

    local KINDS = {
        car = { "Cars", "PickingCar" },
        horse = { "Horses", "PickingCar" },
        boat = { "Boats", "PickingBoat" },
        hybrid = { "Boats", "PickingBoat" },
        nonmotor = { "Bikes and scooters" },
    }
    local vehicles = {}
    local function addVehicle(name, kind)
        local group, action = kind[1], kind[2]
        vehicles[group] = vehicles[group] or {}
        vehicles[group][name] = action or "NoMotor"
    end
    if have.ItemRegistry then
        isolated(8, function()
            local registry = have.ItemRegistry
            for _, item in ipairs(registry.GetRegistry(registry.VEHICLES_REGISTRY)) do
                pcall(function()
                    local detail = item.VehicleImpl
                    if not detail or not item:IsUnlockedClient() then
                        return
                    end
                    local name = item:GetName()
                    local kind = detail.Type and KINDS[tostring(detail.Type):lower():gsub("%A", "")]
                    if kind then
                        addVehicle(name, kind)
                    elseif not detail.Type and GAME.UntypedCars[name] then
                        addVehicle(name, KINDS.car)
                    end
                end)
            end
        end)
    end

    local function ownCar()
        local folder = world("Vehicles")
        return folder and folder:FindFirstChild(LocalPlayer.Name .. "Car")
    end

    local function driving()
        local _, humanoid = body()
        local seat = humanoid and humanoid.SeatPart
        local car = ownCar()
        if seat and car and seat:IsA("VehicleSeat") and seat:IsDescendantOf(car) then
            return seat, car, humanoid
        end
        return nil
    end

    local function inNoCarZone(position)
        local zones = ReplicatedStorage:FindFirstChild("NoCarsRegions")
        for _, zone in ipairs(zones and zones:GetDescendants() or {}) do
            if zone:IsA("BasePart") and pointInBox(position, zone.CFrame, zone.Size) then
                return true
            end
        end
        return false
    end

    local spawnReadyAt = 0
    local usedController = false
    local scooter = override()

    local VehicleList
    local Group = Spawn:CreateDropdown({ Name = "Type", Options = keysOf(vehicles), NoneText = "Pick one", Callback = function(name)
        VehicleList:SetOptions(keysOf(vehicles[name] or {}), { Silent = true })
    end })
    VehicleList = Spawn:CreateDropdown({ Name = "Vehicle", Options = {}, NoneText = "Pick a type first" })
    Spawn:CreateButton(need({ Name = "Spawn", Desc = "Only vehicles you have unlocked. Boats need the ocean", Callback = function()
        local _, humanoid, root = body()
        local name = VehicleList:Get()
        local action = name and vehicles[Group:Get()] and vehicles[Group:Get()][name]
        if not action or not root then
            say("Vehicles", root and "Pick a vehicle first" or "Your character is not ready", "Warning")
            return
        end
        local left = math.ceil(spawnReadyAt - os.clock())
        if left > 0 then
            say("Vehicles", "Wait " .. left .. " more seconds", "Warning")
            return
        end
        if inNoCarZone(root.Position) then
            say("Vehicles", "Vehicles are not allowed here. Go to the street", "Warning")
            return
        end
        spawnReadyAt = os.clock() + GAME.SpawnWait
        if action ~= "NoMotor" then
            fire("Car", action, name, nil)
            return
        end
        usedController = (call("NoMotorVehicles", "RequestNoMotorVehicleOutsideMenu", name))
        if not usedController then
            scooter.Set(humanoid, "HipHeight", humanoid.HipHeight)
            fire("NoMotor", name, nil, nil)
        end
    end }, "Car", "NoMotor", "ItemRegistry"))
    connect(LocalPlayer.CharacterAdded, scooter.Forget)

    Spawn:CreateButton(need({ Name = "Delete my vehicles", Callback = function()
        fire("Car", "DeleteAllVehicles")
    end }, "Car"))
    Spawn:CreateButton(need({ Name = "Lock or unlock", Callback = function()
        local answered, locked = invoke("Keyfob", "LockUnlockVehicles")
        if answered and type(locked) == "boolean" then
            say("Vehicles", locked and "Locked" or "Unlocked", "Success")
        else
            say("Vehicles", answered and "You have no vehicle out" or tostring(locked), "Warning")
        end
    end }, "Keyfob"))
    Spawn:CreateButton({ Name = "Go to my vehicle", Callback = function()
        local at = positionOf(ownCar())
        if at then
            teleport(at + Vector3.new(0, 6, 0))
        else
            say("Vehicles", "You have no vehicle out", "Warning")
        end
    end })

    local bikeCap = owns("VEHICLE_SPEED_UNLOCKED") and 50
        or (owns("PREMIUM") or owns("VEHICLE_UPGRADE")) and 40
        or GAME.NoMotorSpeedCap
    local counter = 0
    Ride:CreateSlider(need({ Name = "Bike speed", Range = { 5, bikeCap }, Increment = 1, CurrentValue = bikeCap, OnRelease = function(speed)
        counter += 1
        invoke("NoMotorSpeed", speed, counter)
    end }, "NoMotorSpeed"))
    Ride:CreateButton(need({ Name = "Put bike away", Callback = function()
        if usedController then
            usedController = false
            if call("NoMotorVehicles", "RemoveNoMotorVehicle") then
                return
            end
        end
        fire("NoMotor", "Delete NoMotorVehicle")
        scooter.Restore()
        local _, humanoid = body()
        if humanoid then
            humanoid.WalkSpeed = 16
        end
    end }, "NoMotor"))
    Ride:CreateButton(need({ Name = "Mount horse", Desc = "Not tested", Callback = function()
        fire("Horse", "Mount")
    end }, "Horse"))
    Ride:CreateButton(need({ Name = "Dismount horse", Desc = "Not tested", Callback = function()
        fire("Horse", "HorseDismount")
    end }, "Horse"))
    Ride:CreateSlider(need({ Name = "Horse speed (not tested)", Range = { 5, 50 }, Increment = 1, CurrentValue = 20, OnRelease = function(speed)
        fire("Horse", "ChangeHorseSpeed", speed)
    end }, "Horse"))

    local function control(title, key, ...)
        if not driving() then
            say(title, "Sit in the driver seat of your own car first", "Warning")
            return false
        end
        local answered, value, message = invoke(key, ...)
        -- A switch may answer false for "now off", so only false with a reason is a refusal.
        local refused = not answered and tostring(value) or value == false and type(message) == "string" and message
        if refused then
            say(title, refused, "Warning")
            return false
        end
        return true
    end

    local speedCap = GAME.CarSpeedCap
    local capKnown, cap = call("VehicleSpeed", "GetMaxSpeedForPlayer", LocalPlayer)
    if capKnown and type(cap) == "number" and cap > 10 then
        speedCap = cap
    end
    Tune:CreateLabel({ Text = "Sit in the driver seat of your own car. Not tested yet." })
    Tune:CreateSlider(need({ Name = "Max speed", Tooltip = "Up to what your account allows", Range = { 10, speedCap }, Increment = 1, CurrentValue = speedCap, OnRelease = function(speed)
        control("Max speed", "MaxSpeed", speed)
    end }, "MaxSpeed"))

    local function addStep(name, key)
        if not have[key] then
            missing[key] = true
        end
        Tune:CreateButtonRow({
            { Name = name .. " -", Callback = function()
                control(name, key, -1)
            end },
            { Name = name .. " +", Callback = function()
                control(name, key, 1)
            end },
        })
    end
    addStep("Drift", "AddDrift")
    addStep("Suspension", "AddSuspension")
    for _, entry in ipairs({
        { "Next suspension height", "NextSuspension" },
        { "Headlights", "HeadLights" },
        { "Hazard lights", "HazardLights" },
        { "Emergency lights", "EmergencyLights" },
        { "Siren", "EmergencySiren" },
        { "Put car back on its wheels", "Reposition" },
    }) do
        Tune:CreateButton(need({ Name = entry[1], Callback = function()
            control(entry[1], entry[2])
        end }, entry[2]))
    end
    Tune:CreateButton(need({ Name = "Horn", Callback = function()
        if control("Horn", "PlayHorn") then
            task.wait(0.8)
            invoke("StopHorn")
        end
    end }, "PlayHorn", "StopHorn"))
    local wheels = {}
    for index, id in ipairs(GAME.Wheels) do
        wheels["Wheel " .. index] = "rbxassetid://" .. id
    end
    local WheelList = Tune:CreateDropdown({ Name = "Wheels", Options = keysOf(wheels), NoneText = "Pick one" })
    Tune:CreateButton(need({ Name = "Apply wheels", Callback = function()
        local image = wheels[WheelList:Get() or ""]
        if image then
            control("Wheels", "WheelDecal", image)
        end
    end }, "WheelDecal"))

    Drive:CreateLabel({ Text = "Only in the driver seat of your own car." })
    Drive:CreateToggle({ Name = "Boost", Flag = "CarBoost", Desc = "Hold the key to go faster. On a phone, it works while you steer" })
    local BoostKey = Drive:CreateKeybind({ Name = "Boost key", CurrentKeybind = "LeftShift", Flag = "CarBoostKey" })
    Drive:CreateSlider({ Name = "Boost power", Flag = "CarBoostPower", Range = { 10, 150 }, Increment = 5, CurrentValue = 40, DependsOn = "CarBoost" })
    Drive:CreateSlider({ Name = "Boost top speed", Flag = "CarBoostTop", Range = { 40, 200 }, Increment = 5, CurrentValue = 100, DependsOn = "CarBoost" })
    Drive:CreateToggle({ Name = "Fly", Flag = "CarFly", Desc = "WASD to steer, E up, Q down (Space gets you out of the seat). Pauses with riders" })
    Drive:CreateSlider({ Name = "Fly speed", Flag = "CarFlySpeed", Range = { 10, 150 }, Increment = 5, CurrentValue = 60, DependsOn = "CarFly" })

    local seats, seatsOf = {}, nil
    local function ridingAlone(car, mySeat)
        if seatsOf ~= car then
            seatsOf = car
            table.clear(seats)
            for _, item in ipairs(car:GetDescendants()) do
                if item:IsA("Seat") or item:IsA("VehicleSeat") then
                    table.insert(seats, item)
                end
            end
        end
        for _, seat in ipairs(seats) do
            if seat ~= mySeat and seat.Occupant then
                return false
            end
        end
        return true
    end

    local push, turn
    local function stopCarFly()
        if push then
            push:Destroy()
            turn:Destroy()
            push, turn = nil, nil
        end
    end
    onUnload(stopCarFly)

    local boostSpeed
    connect(RunService.Heartbeat, function(step)
        if not flag("CarFly") and not flag("CarBoost") then
            stopCarFly()
            return
        end
        local seat, car, humanoid = driving()
        local base = seat and seat.AssemblyRootPart
        if not base then
            stopCarFly()
            return
        end
        if flag("CarFly") and ridingAlone(car, seat) then
            if not push or push.Parent ~= base then
                stopCarFly()
                push = Instance.new("BodyVelocity")
                push.MaxForce = Vector3.one * 1e9
                push.Parent = base
                turn = Instance.new("BodyGyro")
                turn.MaxTorque = Vector3.one * 1e9
                turn.P = 3e4
                turn.Parent = base
            end
            push.Velocity = moveDirection(humanoid, Enum.KeyCode.E, Enum.KeyCode.Q) * flag("CarFlySpeed")
            -- The assembly's root part need not face the way the seat does.
            turn.CFrame = workspace.CurrentCamera.CFrame.Rotation * (seat.CFrame:ToObjectSpace(base.CFrame)).Rotation
            return
        end
        stopCarFly()
        if flag("CarBoost") and not UserInputService:GetFocusedTextBox() then
            local key = BoostKey:Get()
            local held = typeof(key) == "EnumItem" and UserInputService:IsKeyDown(key)
            if not UserInputService.KeyboardEnabled then
                held = humanoid.MoveDirection.Magnitude > 0.1
            end
            local forward = seat.CFrame.LookVector
            local speed = base.AssemblyLinearVelocity:Dot(forward)
            if held then
                -- The car's own motor undoes small nudges, so hold a target speed; the +20 cap stops it ramping against a wall.
                boostSpeed = math.min(math.max(boostSpeed or speed, speed) + flag("CarBoostPower") * step, flag("CarBoostTop"), speed + 20)
                if speed < boostSpeed then
                    base.AssemblyLinearVelocity += forward * (boostSpeed - speed)
                end
            else
                boostSpeed = nil
            end
        end
    end)
end

-- House ---------------------------------------------------------------------

do
    local Tab = Window:CreateTab({ Name = "House", Icon = "house", Desc = "Your own house" })
    local Claim = Tab:CreateGroupbox({ Name = "Get a house", Side = "Left", Icon = "key" })
    local Manage = Tab:CreateGroupbox({ Name = "My house", Side = "Right", Icon = "house" })
    Claim:CreateLabel({ Text = "Nothing on this page has been tested in the game yet." })

    local function lotAllowed(id)
        local ok, passes = call("LotUtil", "GetRequiredGamepasses", id)
        if not ok then
            return false
        end
        if passes == nil or type(passes) == "table" and next(passes) == nil then
            return not GAME.PassLots[id]
        end
        for _, pass in pairs(type(passes) == "table" and passes or { passes }) do
            local checked, owned = call("Gamepass", "IsOwned", pass)
            if not checked or owned ~= true then
                return false
            end
        end
        return true
    end

    local lots = {}
    local function lotOptions()
        lots = {}
        local ok, all = call("LotUtil", "GetAllLots")
        for id, model in pairs(ok and type(all) == "table" and all or {}) do
            -- LotUtil.IsClaimed answers wrongly from an executor; the model's name does not.
            if typeof(model) == "Instance" and model.Name == "For Sale" and lotAllowed(tonumber(id) or id) then
                local typed, kind = call("LotUtil", "GetLotType", id)
                lots[string.format("Lot %s%s", id, typed and kind and " (" .. tostring(kind) .. ")" or "")] =
                    { Id = id, Model = model, Type = typed and kind or nil }
            end
        end
        return keysOf(lots)
    end

    local function propertyOptions(lot)
        local ok, ids = call("PropertyUtil", "GetCompatibleIdsForLot", lot.Id)
        local fits
        if ok and type(ids) == "table" then
            fits = {}
            for key, value in pairs(ids) do
                fits[type(value) == "string" and value or key] = true
            end
        end
        local names = {}
        for id, entry in pairs(config("Properties")) do
            if entry.Type == lot.Type and not entry.Gamepasses and isFreeEntry(entry) and (not fits or fits[id]) then
                table.insert(names, id)
            end
        end
        return sortNatural(names)
    end

    local LotList, PropertyList
    LotList = Claim:CreateDropdown({ Name = "Free lot", Options = lotOptions(), NoneText = "Pick a lot", Callback = function(name)
        PropertyList:SetOptions(lots[name] and propertyOptions(lots[name]) or {}, { Silent = true })
    end })
    PropertyList = Claim:CreateDropdown({ Name = "House", Options = {}, NoneText = "Pick a lot first" })
    Claim:CreateButton({ Name = "Refresh lots", Callback = function()
        LotList:SetOptions(lotOptions(), { KeepSelection = true })
    end })

    local function signPosition(model)
        local detector = model:FindFirstChildWhichIsA("ClickDetector", true)
        local part = detector and detector:FindFirstAncestorWhichIsA("BasePart")
        return part and part.Position or positionOf(model)
    end

    local claimedLot
    local function build(id)
        local property = PropertyList:Get()
        if not property then
            say("House", "Pick a house to build", "Warning")
            return
        end
        request("Build house", "BuildProperty", id, property)
    end
    local function ownLot()
        local number = tonumber(bagValue("HouseNumber"))
        return number and number ~= 0 and number or nil
    end

    Claim:CreateButton(need({ Name = "Claim and build", Desc = "Teleports you to the lot sign first", Callback = function()
        local lot = lots[LotList:Get() or ""]
        if not lot or not PropertyList:Get() then
            say("House", "Pick a lot and a house first", "Warning")
            return
        end
        if lot.Model.Name ~= "For Sale" or not lot.Model.Parent then
            say("House", "Someone took this lot. Refresh the list", "Warning")
            return
        end
        local at = signPosition(lot.Model)
        if not at or not teleport(at + Vector3.new(4, 4, 0)) then
            return
        end
        task.wait(0.8)
        if request("Claim lot", "ClaimLot", lot.Id) then
            claimedLot = lot.Id
            build(lot.Id)
        end
    end }, "ClaimLot", "BuildProperty", "LotUtil", "Properties", "Gamepass"))
    Claim:CreateButton(need({ Name = "Build on my lot", Desc = "The game makes you wait up to 10 minutes between builds", Callback = function()
        local id = ownLot() or claimedLot
        if id then
            build(id)
        else
            say("House", "You have no lot", "Warning")
        end
    end }, "BuildProperty", "Properties"))
    Claim:CreateButton(need({ Name = "Give up my house", Confirm = true, Callback = function()
        claimedLot = nil
        fire("UnclaimLot")
    end }, "UnclaimLot"))

    local function ownHouse()
        local folder = world("Lots")
        return folder and folder:FindFirstChild(LocalPlayer.Name .. "House")
    end
    local function withAttribute(model, name)
        if model:GetAttribute(name) then
            return model
        end
        for _, item in ipairs(model:GetDescendants()) do
            if item:GetAttribute(name) then
                return item
            end
        end
        return nil
    end
    local function houseAction(callback)
        return function()
            local house = ownHouse()
            if house or ownLot() then
                callback(house)
            else
                say("House", "You have no house", "Warning")
            end
        end
    end
    local function houseButton(name, ...)
        local arguments = table.pack(...)
        Manage:CreateButton(need({ Name = name, Callback = houseAction(function()
            fire("House", table.unpack(arguments, 1, arguments.n))
        end) }, "House"))
    end

    Manage:CreateStatus({ Name = "House number", Value = "None", UpdateRate = 2, Update = function()
        return tostring(ownLot() or "None")
    end })
    Manage:CreateButton({ Name = "Go to my house", Callback = houseAction(function(house)
        local at = house and signPosition(house)
        if at then
            teleport(at + Vector3.new(4, 4, 0))
        end
    end) })
    houseButton("Lock or unlock doors", "LockDoors")
    if have.House then
        connect(have.House.OnClientEvent, function(message)
            if message == "LockDoorsTrue" or message == "LockDoorsFalse" then
                say("House", message == "LockDoorsTrue" and "Doors locked" or "Doors unlocked", "Success")
            end
        end)
    end
    houseButton("Curtains", "Curtains")
    houseButton("Garage door", "GarageDoor")
    houseButton("Add baby furniture", "BabyOptionYes")
    houseButton("Remove baby furniture", "BabyOptionNo")
    houseButton("Holiday decorations on", "HolidayDecorations", true)
    houseButton("Holiday decorations off", "HolidayDecorations", false)

    local HouseColor = Manage:CreateColorPicker({ Name = "House colour", Color = Color3.new(1, 1, 1) })
    Manage:CreateButton(need({ Name = "Apply house colour", Callback = houseAction(function(house)
        local color = HouseColor:Get()
        if house and withAttribute(house, "DisableColorChange") then
            say("House", "This house cannot change colour", "Warning")
            return
        end
        local limited = house and withAttribute(house, "HasColorLimit")
        local limits = limited and limited:FindFirstChild("ColorLimits", true)
        if limits then
            local allowed = {}
            for _, item in ipairs(limits:GetChildren()) do
                if item:IsA("Color3Value") then
                    table.insert(allowed, item.Value)
                end
            end
            color = nearestColor(color, allowed) or color
        end
        -- The meaning of the second argument was not determined.
        fire("PropertyColor", color, false)
        fire("House", "ColorPickHouse", color)
    end) }, "PropertyColor", "House"))
    local SignText = Manage:CreateInput({ Name = "Sign text", PlaceholderText = "Business name" })
    Manage:CreateButton(need({ Name = "Set sign text", Callback = houseAction(function()
        fire("HouseSign", "BusinessName", trim(SignText:Get()))
    end) }, "HouseSign"))
    local SignColor = Manage:CreateColorPicker({ Name = "Sign colour", Color = Color3.new(1, 1, 1) })
    Manage:CreateButton(need({ Name = "Apply sign colour", Callback = houseAction(function()
        fire("HouseSignColor", "PickingBusinessNameColor", SignColor:Get())
    end) }, "HouseSignColor"))
end

-- Extras --------------------------------------------------------------------

do
    local Tab = Window:CreateTab({ Name = "Extras", Icon = "gift", Desc = "Rewards, pets and themes" })
    local Rewards = Tab:CreateGroupbox({ Name = "Free rewards", Side = "Left", Icon = "gift" })
    local Themes = Tab:CreateGroupbox({ Name = "Themes", Side = "Left", Icon = "palette" })
    local Pets = Tab:CreateGroupbox({ Name = "Pets", Side = "Right", Icon = "paw-print" })

    Rewards:CreateButton(need({ Name = "Claim today's advent gift", Callback = function()
        request("Advent calendar", "AdventClaim", "adventUI")
    end }, "AdventClaim"))
    Rewards:CreateToggle(need({ Name = "Claim advent gift on start", Flag = "AutoAdvent", Desc = "Save it in your autoload config", Callback = function(on)
        if on then
            task.spawn(request, "Advent calendar", "AdventClaim", "adventUI")
        end
    end }, "AdventClaim"))
    Rewards:CreateButton(need({ Name = "Claim sleigh gift", Desc = "Goes to the sleigh when it is on the map", Callback = function()
        local answered, ok, message = invoke("SleighClaim")
        if answered and ok == false and tostring(message):find("Too far", 1, true) then
            local sleigh
            for _, item in ipairs(workspace:GetDescendants()) do
                if item:IsA("Model") and item.Name:lower():find("sleigh", 1, true) then
                    sleigh = item
                    break
                end
            end
            local at = positionOf(sleigh)
            if not at then
                say("Sleigh", "Stand next to the sleigh and press this again", "Warning")
                return
            end
            if not teleport(at + Vector3.new(0, 6, 0)) then
                return
            end
            task.wait(0.8)
            request("Sleigh", "SleighClaim")
        elseif answered and ok ~= false then
            say("Sleigh", "Gift claimed", "Success")
        else
            say("Sleigh", tostring(answered and message or ok), "Warning")
        end
    end }, "SleighClaim"))
    Rewards:CreateButton(need({ Name = "Claim pending reward", Callback = function()
        local answered, ok, item = invoke("PendingReward")
        if answered and ok then
            say("Reward", "You got " .. tostring(item), "Success")
        else
            say("Reward", "Nothing to claim", "Warning")
        end
    end }, "PendingReward"))
    Rewards:CreateButton(need({ Name = "Go to the winter wheel", Callback = function()
        request("Winter wheel", "WheelTeleport")
    end }, "WheelTeleport"))

    local themeNames = table.clone(GAME.Themes)
    if owns("THEME_PASS") then
        table.move(GAME.PassThemes, 1, #GAME.PassThemes, #themeNames + 1, themeNames)
    end
    sortNatural(themeNames)
    local themeOn = false
    local function removeTheme()
        local folder = world("LocalThemes")
        local model = folder and folder:FindFirstChild(LocalPlayer.Name)
        if model then
            model:Destroy()
        end
        if model or themeOn then
            fire("Theme", "ThemeRemoved")
        end
        themeOn = false
    end
    onUnload(function()
        if themeOn then
            removeTheme()
        end
    end)
    local ThemeList = Themes:CreateDropdown({ Name = "Theme", Options = themeNames, NoneText = "Pick one" })
    Themes:CreateButton(need({ Name = "Apply theme", Desc = "Only you see it", Callback = function()
        local name = ThemeList:Get()
        if name then
            removeTheme()
            task.wait(0.3)
            themeOn = fire("Theme", "AskForTheme", name)
        end
    end }, "Theme"))
    Themes:CreateButton(need({ Name = "Remove theme", Callback = removeTheme }, "Theme"))

    local petTypes = table.clone(GAME.Pets)
    if owns("HOUSE_PETS") then
        table.move(GAME.PassPets, 1, #GAME.PassPets, #petTypes + 1, petTypes)
    end
    local PetType = Pets:CreateDropdown({ Name = "Type", Options = petTypes, CurrentOption = petTypes[1], AllowNone = false })
    local pets, created = {}, {}

    -- The list's entry layout was not recorded, so the id is looked for under its usual names.
    local function petIdOf(key, entry)
        if type(entry) ~= "table" then
            return nil
        end
        for _, field in ipairs({ "Id", "id", "ID", "PetId", "petId", "Uuid", "uuid", "UUID" }) do
            if entry[field] ~= nil then
                return entry[field]
            end
        end
        return type(key) == "string" and key or nil
    end
    local function petOptions()
        pets = {}
        local seen = {}
        local answered, ok, _, list = invoke("PetList")
        if answered and ok and type(list) == "table" then
            for key, entry in pairs(list) do
                local id = petIdOf(key, entry)
                if id ~= nil then
                    seen[id] = true
                    local name = entry.Name or entry.name
                    local kind = entry.Type or entry.type or created[id] or "Pet"
                    addUnique(pets, tostring(name and name ~= "" and name or kind), id)
                end
            end
        end
        for id, kind in pairs(created) do
            if not seen[id] then
                addUnique(pets, kind, id)
            end
        end
        return keysOf(pets)
    end
    local PetList
    local function refreshPets()
        PetList:SetOptions(petOptions(), { KeepSelection = true, Silent = true })
    end
    Pets:CreateButton(need({ Name = "Create pet", Callback = function()
        local answered, ok, message, id = invoke("PetCreate", PetType:Get())
        if answered and ok and id ~= nil then
            created[id] = PetType:Get()
            request("Pet", "PetSpawn", id)
            refreshPets()
        else
            say("Pet", tostring(answered and (message or "The server said no") or ok), "Warning")
        end
    end }, "PetCreate", "PetSpawn"))
    PetList = Pets:CreateDropdown({ Name = "My pets", Options = {}, NoneText = "Press refresh" })
    Pets:CreateButton(need({ Name = "Refresh pets", Callback = refreshPets }, "PetList"))
    local function petButton(name, key, confirm, after)
        Pets:CreateButton(need({ Name = name, Confirm = confirm, Callback = function()
            local id = pets[PetList:Get() or ""]
            if id == nil then
                say("Pet", "Pick one of your pets first", "Warning")
            elseif request("Pet", key, id) and after then
                after(id)
            end
        end }, key))
    end
    petButton("Call pet", "PetSpawn")
    petButton("Send pet away", "PetDespawn")
    local PetName = Pets:CreateInput({ Name = "Pet name", PlaceholderText = "New name" })
    Pets:CreateButton(need({ Name = "Rename pet", Desc = "Not tested", Callback = function()
        local id, name = pets[PetList:Get() or ""], trim(PetName:Get())
        if id ~= nil and name ~= "" and request("Pet", "PetName", id, name) then
            refreshPets()
        end
    end }, "PetName"))
    petButton("Delete pet", "PetDelete", true, function(id)
        created[id] = nil
        refreshPets()
    end)
end

-- Server --------------------------------------------------------------------

do
    local Tab = Window:CreateTab({ Name = "Server", Icon = "server", Desc = "Servers and game info" })
    local Servers = Tab:CreateGroupbox({ Name = "Servers", Side = "Left", Icon = "server" })
    local Info = Tab:CreateGroupbox({ Name = "This server", Side = "Right", Icon = "info" })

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
    Info:CreateButton({ Name = "Copy job ID", Callback = function()
        Window:CopyToClipboard(game.JobId, "Job ID")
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
end

-- Settings ------------------------------------------------------------------

do
    local Tab = Window:CreateTab({ Name = "Settings", Icon = "settings", Desc = "Script, configs and look" })
    local Script = Tab:CreateGroupbox({ Name = "Script", Side = "Left", Icon = "settings" })
    Script:CreateToggle({ Name = "Anti AFK", Flag = "AntiAfk", CurrentValue = true, Desc = "Stops the idle kick" })
    connect(LocalPlayer.Idled, function()
        if flag("AntiAfk") then
            local VirtualUser = game:GetService("VirtualUser")
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.zero)
        end
    end)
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
    Script:CreateButton({ Name = "Unload", Desc = "Puts your speed, camera, lighting and the rest back", Style = "Danger", Confirm = true, Callback = Hub.Unload })

    local lost = keysOf(missing)
    local rows = {
        { Text = "Game version", Value = tostring(game.PlaceVersion), Tone = game.PlaceVersion == GAME.PlaceVersion and "Success" or "Warning" },
        { Text = "Made for version", Value = tostring(GAME.PlaceVersion) },
    }
    for _, name in ipairs(lost) do
        table.insert(rows, { Text = name, Value = "Not found", Tone = "Error" })
    end
    Script:CreateStatusList({ Name = "Game check", Rows = rows, MaxRows = 8 })
    if #lost > 0 then
        Window:Notify({ Title = "Some features are off", Content = #lost .. " game parts were not found. See Settings, Game check", Type = "Warning", Duration = 8 })
    elseif game.PlaceVersion ~= GAME.PlaceVersion then
        Window:Notify({ Title = "Brookhaven was updated", Content = "This script was made for version " .. GAME.PlaceVersion .. ". Some buttons may not work", Type = "Warning", Duration = 8 })
    end

    Tab:CreateConfigManager({ Side = "Left" })
    Tab:CreateThemeManager({ Side = "Right" })
end

Window:LoadAutoload()
