# Messa Hub UI

A single-file Roblox UI library for executor scripts. It was formerly called KawiXD.

You get a window with sidebar tabs, sub tabs and two-column groupboxes, the usual controls, search, a Home tab, notifications, saved configs, live themes and a draggable Dynamic Island when minimized.

## Load it

```lua
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/AquaHub-Dev/Messa-Hub/main/Source.lua"))()
```

Your executor needs `loadstring` and `game:HttpGet`. Saving configs needs file functions such as `writefile` and `readfile`. Clipboard buttons, custom fonts and custom images depend on what your executor supports.

## First script

Load the library with the line above, then:

```lua
local Window = Library:CreateMessaHubWindow({
    Name = "My Hub",
    LoadingSubtitle = "by me",
    ToggleUIKeybind = "RightControl",
    ConfigurationSaving = { Enabled = true, FolderName = "MyHub" },
    Home = { Discord = "dsc.gg/myhub" },
})

local Main = Window:CreateTab({ Name = "Main", Icon = "swords" })
local Farm = Main:CreateGroupbox({ Name = "Farming", Side = "Left" })
local Info = Main:CreateGroupbox({ Name = "Info", Side = "Right" })

local AutoFarm = Farm:CreateToggle({
    Name = "Auto Farm",
    Desc = "Farms the nearest enemy",
    Flag = "AutoFarm",
    CurrentValue = false,
    Callback = function(on) end,
})
Farm:CreateSlider({ Name = "Range", Range = { 5, 50 }, Increment = 1, CurrentValue = 20, Suffix = " studs", Flag = "Range" })
Farm:CreateDropdown({ Name = "Mobs", Options = { "Bandit", "Wolf" }, MultipleOptions = true, Flag = "Mobs" })
Info:CreateStatus({ Name = "State", Style = "Row", Pin = true, Update = function()
    return AutoFarm:Get() and "<Success>Farming</Success>" or "<Muted>Idle</Muted>"
end })

local Settings = Window:CreateTab({ Name = "Settings", Icon = "settings" })
Settings:CreateConfigManager({ Side = "Left" })
Settings:CreateThemeManager({ Side = "Right" })

Window:LoadAutoload()
```

## Try it

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/AquaHub-Dev/Messa-Hub/main/Example.lua"))()
```

## What you can add

| Kind | Constructors |
| --- | --- |
| Input | `CreateButton`, `CreateButtonRow`, `CreateToggle`, `CreateSlider`, `CreateStepper`, `CreateDropdown`, `CreateOrderList`, `CreateInput`, `CreateKeybind`, `CreateColorPicker` |
| Display | `CreateLabel`, `CreateParagraph`, `CreateSection`, `CreateDivider`, `CreateImage`, `CreateProgress` |
| Live info | `CreateStatus`, `CreateStatuses`, `CreateStatusList`, `CreateTable`, `CreateLog` |
| Built in | `CreateConfigManager`, `CreateThemeManager`, `CreateAppearanceTab` |

Every option and method is listed in [`llms.txt`](llms.txt). You can give that file to an AI assistant so it writes correct Messa Hub code.

## Flags and configs

A control with a `Flag` is saved in configs, and you can reach it from anywhere:

```lua
print(Library.Flags.AutoFarm:Get())
Library.Flags.AutoFarm:Set(true)       -- runs the callback
Library.Flags.AutoFarm:Set(true, true) -- does not run the callback
```

Set your own `FolderName`. Without one, configs go in a folder called `MessaHub`. `ConfigurationSaving.Enabled = false` does not turn file saving off.

## Themes

```lua
Library:SetTheme("Midnight")
```

Windows made with `CreateMessaHubWindow` start on `Null Fire`. `Tab:CreateThemeManager({ Side = "Right" })` lets players pick their own.

## Coming from KawiXD

`CreateKawiXDWindow` and `CreateNullFireWindow` still work. The default config folder changed from `KawiXD` to `MessaHub`, so if your script never set `FolderName`, set `FolderName = "KawiXD"` to keep players' saved configs.

## What it downloads

The library fetches icons from [Footagesus/Icons](https://github.com/Footagesus/Icons) and, only if you call `LoadFont`, Valley Sans from [HelsinkiTypeStudio/valley-sans](https://github.com/HelsinkiTypeStudio/valley-sans) (OFL). The Home tab asks `ipinfo.io` for the player's approximate region; `Home = false` removes that tab. Server hop features call the Roblox servers API.

## Files

| File | What it is |
| --- | --- |
| [`Source.lua`](Source.lua) | The library. This is what your script loads. |
| [`Example.lua`](Example.lua) | A test script with every control and a self-test |
| [`llms.txt`](llms.txt) | API reference |
| [`Readme.MD`](Readme.MD) | This guide |
