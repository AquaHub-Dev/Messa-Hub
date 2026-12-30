-- Feather Hub UI example. It only drives the UI and never touches the game.
-- Run it, open the Test tab and press "Run self-test", then try the rest by hand.
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/AquaHub-Dev/Messa-Hub/main/Source.lua"))()

local running = true

local Window = Library:CreateFeatherHubWindow({
    Name = "Feather Hub",
    LoadingSubtitle = "Example",
    ToggleUIKeybind = "RightControl",
    ConfigurationSaving = {
        Enabled = true, -- false turns saving, loading and autoload off
        FolderName = "FeatherHubExample",
    },
    ToggleButton = { Platform = "Both" },
    AutoDPI = true, -- the default: sizes everything to the player's screen
    OnUnload = function() running = false end, -- the power button, or Unload on the Test tab
    Loading = { Steps = { "preparing interface", "loading icons", "almost there" } },
    Backdrop = { Weather = "Feathers", Mode = "UI" }, -- the default; Settings > Menu changes it
    Home = {
        Stats = { "Memory", "Session", "Friends", "FPS", "Ping" },
        Features = { "Every control", "Built-in self-test", "Configs and themes" },
        Pages = {
            { Name = "Changelog", Icon = "scroll-text", Entries = {
                { Title = "New logo lettering", Changes = { "The key window spells the logo, and the pigeon carries its f in and drops it into place", "After the key is accepted the pigeon carries the loading screen's feather", "The loading screen uses the logo's font" } },
                { Title = "Auto DPI", Changes = { "The hub, loading screen, island, notifications and floating button grow with 1440p and 4K screens and big tablets", "The key window, pigeon and feather follow the same size", "Turn it off in Settings with Auto DPI" } },
                { Title = "Phones", Changes = { "Bigger text: the window fits the screen by size instead of shrinking everything", "The floating button no longer covers the sidebar" } },
                { Title = "Loading screen", Changes = { "See-through, so the game shows behind it", "Power button in the header unloads the hub", "Logo and feather fill up with a percentage", "Scripts can drive the progress themselves", "Replay it from the Test tab" } },
                { Title = "Look", Changes = { "Falling feathers with depth and wind", "Panels turn to glass so you can see them", "Sidebar has its own colour" } },
                { Title = "Key window", Changes = { "The feather flies straight into the hexagon, with a small burst of light when it connects", "The pigeon drops a feather into the loading screen (KeyExample.lua)", "Smoother fall: the feather arrives uncoloured and the key window stays hidden until the pigeon has flown off", "New Feather Hub key screen on the Test tab" } },
                { Title = "Configs", Changes = { "ConfigurationSaving.Enabled = false now turns saving off" } },
                { Title = "Home page", Changes = { "Accurate FPS", "Server buttons ask first", "Greeting by time of day" } },
            } },
        },
    },
})

local Activity -- the log on the Controls tab

local function record(name)
    return function(value)
        if type(value) == "table" then
            value = table.concat(value, ", ")
        end
        Activity:Push(name .. ": " .. tostring(value))
    end
end

-- Controls ------------------------------------------------------------------

local Controls = Window:CreateTab({ Name = "Controls", Icon = "sliders-horizontal", Desc = "Everything you can press" })
local Basic = Controls:CreateSubTab({ Name = "Basic", Icon = "toggle-left" })
local Pickers = Controls:CreateSubTab({ Name = "Pickers", Icon = "list" })

local Switches = Basic:CreateGroupbox({ Name = "Switches", Side = "Left" })
Activity = Basic:CreateGroupbox({ Name = "Activity", Side = "Right" }):CreateLog({ Name = "Callbacks", MaxEntries = 100, MaxRows = 14, Timestamps = true })

local Toggle = Switches:CreateToggle({ Name = "Toggle", Desc = "Reveals the option below", Flag = "ExToggle", CurrentValue = false, Callback = record("Toggle") })
Switches:CreateToggle({ Name = "Only with Toggle on", Flag = "ExDependent", DependsOn = "ExToggle", Callback = record("Dependent") })
local Slider = Switches:CreateSlider({ Name = "Slider", Range = { 0, 100 }, Increment = 5, CurrentValue = 25, Suffix = "%", Flag = "ExSlider", Callback = record("Slider") })
local Stepper = Switches:CreateStepper({ Name = "Stepper", Range = { 0, 10 }, Increment = 1, CurrentValue = 3, Flag = "ExStepper", Callback = record("Stepper") })
Switches:CreateButton({ Name = "Button", Callback = function() Activity:Push("Button clicked") end })
Switches:CreateButton({ Name = "Click twice", Confirm = true, Callback = function() Activity:Push("Confirmed") end })
Switches:CreateButton({ Name = "Hold", HoldToConfirm = 1, Callback = function() Activity:Push("Held for one second") end })
Switches:CreateButtonRow({
    { Name = "Notify", Callback = function()
        Window:Notify({ Title = "Feather Hub", Content = "Notifications work", Type = "Success", Duration = 4 })
    end },
    { Name = "Confirm", Callback = function()
        Window:Confirm({ Title = "Are you sure?", Content = "This is only a test", ConfirmText = "Yes",
            Callback = function() Activity:Push("Confirm: yes") end })
    end },
    { Name = "Dialog", Style = "Danger", Callback = function()
        Window:Dialog({ Title = "Dialog", Content = "Pick one", Buttons = {
            { Name = "First", Callback = function() Activity:Push("Dialog: first") end },
            { Name = "Second", Callback = function() Activity:Push("Dialog: second") end },
        } })
    end },
})

local Lists = Pickers:CreateGroupbox({ Name = "Lists", Side = "Left" })
local Values = Pickers:CreateGroupbox({ Name = "Values", Side = "Right" })
local Dropdown = Lists:CreateDropdown({ Name = "Dropdown", Options = { "Apple", "Banana", "Cherry" }, CurrentOption = "Apple", Flag = "ExDropdown", Callback = record("Dropdown") })
local Multi = Lists:CreateDropdown({ Name = "Multi select", Options = { "Red", "Green", "Blue" }, MultipleOptions = true, Flag = "ExMulti", Callback = record("Multi") })
Lists:CreateOrderList({ Name = "Priority", Items = { "First", "Second", "Third" }, Flag = "ExOrder", Callback = record("Priority") })
local TextBox = Values:CreateInput({ Name = "Text", PlaceholderText = "Type something", Flag = "ExText", Callback = record("Text") })
local Number = Values:CreateInput({ Name = "Number", PlaceholderText = "0", Numeric = true, Flag = "ExNumber", Callback = record("Number") })
local Keybind = Values:CreateKeybind({ Name = "Keybind", CurrentKeybind = "F", Flag = "ExKey", Callback = function() Activity:Push("Keybind pressed") end })
local Picker = Values:CreateColorPicker({ Name = "Color", Color = Color3.fromRGB(163, 88, 245), Flag = "ExColor",
    Callback = function(color) Activity:Push("Color: #" .. color:ToHex()) end })

-- Display -------------------------------------------------------------------

local Display = Window:CreateTab({ Name = "Display", Icon = "layout-grid", Desc = "Text, live values and data" })
local Info = Display:CreateSubTab({ Name = "Info", Icon = "info" })
local Data = Display:CreateSubTab({ Name = "Data", Icon = "table" })

local Text = Info:CreateGroupbox({ Name = "Text", Side = "Left" })
Text:CreateSection("Section")
Text:CreateLabel({ Text = "A <Accent>coloured</Accent> label" })
Text:CreateParagraph({ Title = "Paragraph", Content = "A longer piece of text that wraps onto a second line without being cut off." })
Text:CreateDivider({ Text = "Divider" })
Text:CreateImage({ Image = "Avatar", Height = 90, Caption = "Your avatar" })

local Live = Info:CreateGroupbox({ Name = "Live", Side = "Right" })
local started = os.clock()
Live:CreateStatus({ Name = "Uptime", Style = "Row", Pin = true, Update = function()
    return string.format("%ds", math.floor(os.clock() - started))
end })
local Badge = Live:CreateStatus({ Name = "State", Style = "Badge", Value = "Idle", Tone = "Muted" })
Live:CreateStatuses({ "Coins", "Level" }, { Style = "Stat", Value = 0 })
Live:CreateStatusList({ Name = "Server", Rows = { { Text = "Status", Value = "Online", Tone = "Success" }, "A plain row" } })
local Progress = Live:CreateProgress({ Name = "Progress", CurrentValue = 0 })

local Table = Data:CreateGroupbox({ Name = "Table", Side = "Left" }):CreateTable({
    Name = "Players",
    Columns = { "Name", "Score" },
    Rows = { { "Alpha", 30 }, { "Bravo", 10 }, { "Charlie", 20 } },
    Rank = true,
    Callback = function(row) Activity:Push("Picked " .. tostring(row[1])) end,
})

task.spawn(function()
    local value = 0
    while running do
        value = (value + 0.05) % 1.05
        Progress:Set(math.min(value, 1))
        task.wait(0.25)
    end
end)

-- Test ----------------------------------------------------------------------

local TestTab = Window:CreateTab({ Name = "Test", Icon = "check", Desc = "Automatic checks" })
local Actions = TestTab:CreateGroupbox({ Name = "Actions", Side = "Left" })
local Results = TestTab:CreateGroupbox({ Name = "Results", Side = "Right" }):CreateLog({ Name = "Self-test", MaxEntries = 60, MaxRows = 20 })

local function selfTest()
    Results:Clear()
    local passed, failed = 0, 0
    local function check(name, body)
        local ran, result = pcall(body)
        if ran and result then
            passed += 1
            Results:Push("PASS  " .. name)
        else
            failed += 1
            local why = ran and "wrong value" or tostring(result)
            Results:Push("FAIL  " .. name .. ": " .. why)
            warn("[FeatherHub test] " .. name .. ": " .. why)
        end
    end

    check("toggle", function() Toggle:Set(true) return Toggle:Get() == true end)
    check("silent set", function() Toggle:Set(false, true) return Toggle:Get() == false end)
    check("slider", function() Slider:Set(70) return Slider:Get() == 70 end)
    check("stepper", function() Stepper:Set(7) return Stepper:Get() == 7 end)
    check("dropdown", function() Dropdown:Set("Cherry") return Dropdown:Get() == "Cherry" end)
    check("multi select", function() Multi:Set({ "Red", "Blue" }) return #Multi:Get() == 2 end)
    check("new options", function() Dropdown:SetOptions({ "Cherry", "Date" }) return Dropdown:Get() == "Cherry" end)
    check("text input", function() TextBox:Set("hello") return TextBox:Get() == "hello" end)
    check("number input", function() Number:Set(42) return Number:Get() == 42 end)
    check("keybind", function() Keybind:Set(Enum.KeyCode.G) return Keybind:Get() == Enum.KeyCode.G end)
    check("color picker", function() Picker:Set(Color3.fromRGB(0, 255, 0)) return Picker:Get():ToHex():lower() == "00ff00" end)
    check("status", function() Badge:Set("Testing") return Badge:Get() == "Testing" end)
    check("table", function()
        local before = #Table:GetRows()
        Table:AddRow({ "Delta", 40 })
        local added = #Table:GetRows() == before + 1
        Table:RemoveRow(before + 1)
        return added and #Table:GetRows() == before
    end)
    check("flags", function() return Library.Flags.ExSlider == Slider end)
    check("custom theme", function()
        return Library:RegisterTheme("Example", { Accent = "#FF8A3D" }) and Library:SetTheme("Example") and Library:SetTheme("Feather")
    end)
    check("sidebar color", function()
        local before = Library:GetTheme()
        Library:SetTheme({ Sidebar = "#5A1E96" }, true)
        local painted = Window.SidebarFill.BackgroundColor3 == Color3.fromRGB(90, 30, 150)
        local alone = Library:GetTheme().Surface == before.Surface
        Library:SetTheme(before, true)
        return painted and alone and Window.SidebarFill.BackgroundColor3 == before.Sidebar
    end)

    check("feather weather", function()
        local weather, mode = Window.Weather, Window.WeatherMode
        Window:SetWeather("Feathers")
        Window:SetWeatherMode("UI")
        local set = Window.Weather == "Feathers" and Window.WeatherMode == "UI" and #Window._weatherParticles > 0
        Window:SetWeather(weather)
        Window:SetWeatherMode(mode)
        return set
    end)

    check("auto dpi", function()
        local factor = Library._adaptiveFactor
        local before = Window:GetAutoDPI()
        Window:SetAutoDPI(false)
        local off = not Window:GetAutoDPI() and Window:_dpi() == 1
        Window:SetAutoDPI(true)
        local on = Window:_dpi() == math.max(factor(Window.Gui.AbsoluteSize), 1)
        Window:SetAutoDPI(before)
        return off and on and factor(Vector2.new(740, 390)) <= 1
    end)

    if type(writefile) == "function" and type(readfile) == "function" then
        check("config save and load", function()
            Slider:Set(40)
            assert(Window:SaveConfig("selftest"))
            Slider:Set(90)
            assert(Window:LoadConfig("selftest"))
            task.wait(0.5)
            local restored = Slider:Get() == 40
            Window:DeleteConfig("selftest")
            return restored
        end)
    else
        Results:Push("SKIP  config save and load: no file functions")
    end

    check("configs can be turned off", function()
        local before = Window.ConfigEnabled
        Window.ConfigEnabled = false
        local saved = Window:SaveConfig("selftest-off")
        Window.ConfigEnabled = before
        return saved == false
    end)

    check("loading progress is ignored after load", function()
        return Window:SetLoadingProgress(0.5, "Self-test") == false
    end)
    check("unload button", function() return Window.UnloadButton ~= nil and type(Window.Unload) == "function" end)
    check("one loading screen at a time", function()
        if Window.Minimized then -- the loader only plays over an open window
            Window:Restore()
            task.wait(1)
        end
        local first = Window:PlayLoader()
        return first ~= false and Window:PlayLoader() == false
    end)

    local summary = passed .. " passed, " .. failed .. " failed"
    Results:Push(summary)
    Window:Notify({ Title = "Self-test", Content = summary, Type = failed == 0 and "Success" or "Error", Duration = 6 })
end

Actions:CreateButton({ Name = "Run self-test", Desc = "Changes the controls and reads them back", Style = "Primary",
    Callback = function() task.spawn(selfTest) end })
Actions:CreateButton({ Name = "Open key window", Desc = "Feather Hub key screen. Test key: 1", Callback = function()
    local KeyUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/AquaHub-Dev/Messa-Hub/main/KeyUI.lua"))()
    KeyUI.new({
        SaveKey = false,
        Handoff = false, -- the hub is already open here; KeyExample.lua shows the handover
        -- Demo check only. A real script asks its key server here.
        Verify = function(key)
            return key == "1", "That key is not valid."
        end,
        OnSuccess = function()
            Activity:Push("Key accepted")
        end,
        GetKeyLink = "https://example.com/getkey",
        DiscordLink = "discord.gg/example",
        SupportedGames = { "Blox Fruits" },
    })
end })
Actions:CreateButton({ Name = "Replay loading screen", Callback = function() Window:PlayLoader() end })
Actions:CreateButton({ Name = "Minimize", Callback = function() Window:Minimize() end })
Actions:CreateButton({ Name = "Unload", Style = "Danger", Confirm = true, Callback = function()
    Window:Destroy()
end })

local Settings = Window:CreateTab({ Name = "Settings", Icon = "settings", Desc = "Configs and look" })
Settings:CreateConfigManager({ Side = "Left" })
Settings:CreateThemeManager({ Side = "Right" })

Window:LoadAutoload()
