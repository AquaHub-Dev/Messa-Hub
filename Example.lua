-- Messa Hub UI test script. It only touches the UI, never the game.
-- Run it, press "Run self-test" on the Test tab, then try the other controls by hand.
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/AquaHub-Dev/Messa-Hub/main/Source.lua"))()

local Window = Library:CreateMessaHubWindow({
    Name = "Messa Hub Test",
    LoadingSubtitle = "Example",
    ToggleUIKeybind = "RightControl",
    ConfigurationSaving = { Enabled = true, FolderName = "MessaHubExample" },
    ToggleButton = { Platform = "Both" },
})

local Controls = Window:CreateTab({ Name = "Controls", Icon = "sliders-horizontal" })
local Input = Controls:CreateGroupbox({ Name = "Input", Side = "Left" })
local Output = Controls:CreateGroupbox({ Name = "Activity", Side = "Right" })

local Log = Output:CreateLog({ Name = "Callbacks", MaxEntries = 100, MaxRows = 14 })
local function report(name)
    return function(value)
        if type(value) == "table" then
            value = table.concat(value, ", ")
        end
        Log:Push(name .. ": " .. tostring(value))
    end
end

local Toggle = Input:CreateToggle({ Name = "Toggle", Desc = "Also reveals the option below", Flag = "ExToggle", CurrentValue = false, Callback = report("Toggle") })
Input:CreateToggle({ Name = "Depends on Toggle", Flag = "ExDependent", DependsOn = "ExToggle", Callback = report("Dependent") })
local Slider = Input:CreateSlider({ Name = "Slider", Range = { 0, 100 }, Increment = 5, CurrentValue = 25, Suffix = "%", Flag = "ExSlider", Callback = report("Slider") })
local Stepper = Input:CreateStepper({ Name = "Stepper", Range = { 0, 10 }, Increment = 1, CurrentValue = 3, Flag = "ExStepper", Callback = report("Stepper") })
local Dropdown = Input:CreateDropdown({ Name = "Dropdown", Options = { "Apple", "Banana", "Cherry" }, CurrentOption = "Apple", Flag = "ExDropdown", Callback = report("Dropdown") })
Input:CreateDropdown({ Name = "Multi dropdown", Options = { "Red", "Green", "Blue" }, MultipleOptions = true, Flag = "ExMulti", Callback = report("Multi") })
Input:CreateOrderList({ Name = "Order list", Items = { "First", "Second", "Third" }, Flag = "ExOrder", Callback = report("Order") })
local TextBox = Input:CreateInput({ Name = "Text input", PlaceholderText = "Type something", Flag = "ExText", Callback = report("Input") })
local Keybind = Input:CreateKeybind({ Name = "Keybind", CurrentKeybind = "F", Flag = "ExKey", Callback = function() Log:Push("Keybind pressed") end })
local Picker = Input:CreateColorPicker({ Name = "Color picker", Color = Color3.fromRGB(255, 75, 154), Flag = "ExColor", Callback = function(color) Log:Push("Color: #" .. color:ToHex()) end })
Input:CreateButton({ Name = "Button", Callback = function() Log:Push("Button clicked") end })
Input:CreateButton({ Name = "Confirm button", Confirm = true, Callback = function() Log:Push("Confirmed") end })
Input:CreateButton({ Name = "Hold button", HoldToConfirm = 1, Callback = function() Log:Push("Held for 1 second") end })
Input:CreateButtonRow({
    { Name = "Notify", Callback = function() Window:Notify({ Title = "Notification", Content = "It works", Type = "Success", Duration = 4 }) end },
    { Name = "Confirm", Callback = function() Window:Confirm({ Title = "Are you sure?", Content = "This is only a test", Callback = report("Confirm dialog") }) end },
    { Name = "Dialog", Style = "Danger", Callback = function()
        Window:Dialog({ Title = "Dialog", Content = "Pick one", Buttons = {
            { Name = "Yes", Callback = function() Log:Push("Dialog: yes") end },
            { Name = "No", Callback = function() Log:Push("Dialog: no") end },
        } })
    end },
})

local Display = Window:CreateTab({ Name = "Display", Icon = "layout-grid" })
local Info = Display:CreateSubTab({ Name = "Info", Icon = "info" })
local Data = Display:CreateSubTab({ Name = "Data", Icon = "table" })

local Text = Info:CreateGroupbox({ Name = "Text", Side = "Left" })
Text:CreateSection("Section")
Text:CreateLabel({ Text = "A <Accent>coloured</Accent> label" })
Text:CreateParagraph({ Title = "Paragraph", Content = "A longer piece of text that should wrap onto a second line without being cut off." })
Text:CreateDivider({ Text = "Divider" })
Text:CreateImage({ Image = "Avatar", Height = 90, Caption = "Your avatar" })

local Live = Info:CreateGroupbox({ Name = "Live", Side = "Right" })
local started = os.clock()
Live:CreateStatus({ Name = "Uptime", Style = "Row", Pin = true, Update = function()
    return string.format("%ds", math.floor(os.clock() - started))
end })
Live:CreateStatuses({ "Coins", "Level" })
Live:CreateStatusList({ Name = "Status list", Rows = { { Text = "Server", Value = "Online", Tone = "Success" }, "A plain row" } })
local Progress = Live:CreateProgress({ Name = "Progress", CurrentValue = 0.35 })

local Table = Data:CreateGroupbox({ Name = "Table", Side = "Left" }):CreateTable({
    Name = "Players",
    Columns = { "Name", "Score" },
    Rows = { { "Alpha", 30 }, { "Bravo", 10 }, { "Charlie", 20 } },
})

local TestTab = Window:CreateTab({ Name = "Test", Icon = "check" })
local Results = TestTab:CreateGroupbox({ Name = "Results", Side = "Right" }):CreateLog({ Name = "Self-test", MaxEntries = 60, MaxRows = 18 })
local Actions = TestTab:CreateGroupbox({ Name = "Actions", Side = "Left" })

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
            warn("[MessaHub test] " .. name .. ": " .. why)
        end
    end

    check("toggle", function() Toggle:Set(true) return Toggle:Get() == true end)
    check("slider", function() Slider:Set(70) return Slider:Get() == 70 end)
    check("stepper", function() Stepper:Set(7) return Stepper:Get() == 7 end)
    check("dropdown", function() Dropdown:Set("Cherry") return Dropdown:Get() == "Cherry" end)
    check("input", function() TextBox:Set("hello") return TextBox:Get() == "hello" end)
    check("keybind", function() Keybind:Set(Enum.KeyCode.G) return Keybind:Get() == Enum.KeyCode.G end)
    check("color picker", function() Picker:Set(Color3.fromRGB(0, 255, 0)) return Picker:Get():ToHex():lower() == "00ff00" end)
    check("progress", function() Progress:Set(0.8) return math.abs(Progress:Get() - 0.8) < 0.001 end)
    check("table add row", function()
        local before = #Table:GetRows()
        Table:AddRow({ "Delta", 40 })
        return #Table:GetRows() == before + 1
    end)
    check("flags", function() return Library.Flags.ExSlider == Slider end)
    check("theme switch", function()
        return Library:RegisterTheme("Test", { Accent = "#FF8A3D" }) and Library:SetTheme("Test") and Library:SetTheme("Messa")
    end)

    if type(writefile) == "function" and type(readfile) == "function" then
        check("config save and load", function()
            Slider:Set(40)
            assert(Window:SaveConfig("selftest"), "save failed")
            Slider:Set(90)
            assert(Window:LoadConfig("selftest"), "load failed")
            task.wait(0.5)
            local restored = Slider:Get() == 40
            Window:DeleteConfig("selftest")
            return restored
        end)
    else
        Results:Push("SKIP  config save and load: no file functions")
    end

    local summary = passed .. " passed, " .. failed .. " failed"
    Results:Push(summary)
    Window:Notify({ Title = "Self-test", Content = summary, Type = failed == 0 and "Success" or "Error", Duration = 6 })
end

Actions:CreateButton({ Name = "Run self-test", Desc = "Changes the controls and reads them back", Style = "Primary", Callback = function() task.spawn(selfTest) end })
Actions:CreateButton({ Name = "Unload", Style = "Danger", Callback = function() Window:Destroy() end })

local Settings = Window:CreateTab({ Name = "Settings", Icon = "settings" })
Settings:CreateConfigManager({ Side = "Left" })
Settings:CreateThemeManager({ Side = "Right" })

Window:LoadAutoload()
