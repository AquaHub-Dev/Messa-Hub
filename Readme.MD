# Feather Hub UI

<p><img src="assets/logo.png" alt="Feather Hub logo" width="120"></p>

A single-file Roblox UI library for executor scripts.

- Sidebar tabs, sub tabs and two-column groupboxes
- Toggles, sliders, dropdowns, inputs, keybinds, color pickers, tables, logs and live status values
- Home tab, search, notifications and dialogs
- Loading screen where the logo and feather fill with colour, driven by a timer or your script
- Saved configs with autoload
- One built-in theme, custom themes and backgrounds
- Minimizes into a draggable Dynamic Island

## Try it

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/AquaHub-Dev/Messa-Hub/main/Example.lua"))()
```

Open the **Test** tab and press **Run self-test**.

## Use it

```lua
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/AquaHub-Dev/Messa-Hub/main/Source.lua"))()

local Window = Library:CreateFeatherHubWindow({
    Name = "My Hub",
    ToggleUIKeybind = "RightControl",
    ConfigurationSaving = { FolderName = "MyHub" },
})

local Main = Window:CreateTab({ Name = "Main", Icon = "swords" })
local Farm = Main:CreateGroupbox({ Name = "Farming", Side = "Left" })

Farm:CreateToggle({
    Name = "Auto Farm",
    Flag = "AutoFarm",
    CurrentValue = false,
    Callback = function(on)
        print("Auto Farm:", on)
    end,
})

Farm:CreateSlider({ Name = "Range", Range = { 5, 50 }, Increment = 1, CurrentValue = 20, Suffix = " studs", Flag = "Range" })

local Settings = Window:CreateTab({ Name = "Settings", Icon = "settings" })
Settings:CreateConfigManager({ Side = "Left" })
Settings:CreateThemeManager({ Side = "Right" })

Window:LoadAutoload()
```

Your executor needs `loadstring` and `game:HttpGet`. Configs need file functions such as `writefile` and `readfile`.

## Home page

```lua
local Window = Library:CreateFeatherHubWindow({
    Name = "My Hub",
    Home = {
        Stats = { "FPS", "Ping", "Memory", "Session", "Friends" },
        Discord = "discord.gg/yourcode",
        Pages = {
            { Name = "Changelog", Icon = "scroll-text", Entries = {
                { Title = "v1.1", Changes = { "New Home page", "Server buttons ask first" } },
            } },
        },
    },
})
```

## Loading screen

The Feather Hub logo and feather fill with colour as the script loads, with a percentage and the current step underneath. Set `Loading = { Title, Subtitle, Steps, Duration }` to change it, or `Loading = false` to skip it. A custom `Icon` replaces the feather art.

With `Manual = true` your script reports its own progress:

```lua
local Window = Library:CreateFeatherHubWindow({ Name = "My Hub", Loading = { Manual = true } })

Window:SetLoadingProgress(0.5, "Building tabs")
-- do the work here
Window:SetLoadingProgress(1, "Ready") -- the window opens
```

If there is no call for 60 seconds the window opens anyway. `Window:PlayLoader()` replays the animation over the open window.

## Key window

Load the library inside `OnSuccess` and the two join up: the pigeon flies off with the key and drops a feather, which flies straight into the logo's hexagon. The loading screen then takes the logo over.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/AquaHub-Dev/Messa-Hub/main/KeyExample.lua"))()
```

The test key is `FEATHER-TEST`. Set `Handoff = false` if `OnSuccess` doesn't open a Feather Hub window.

## Unload

The power button next to minimize asks, then removes the hub and switches its toggles off. `Window:Unload()` does the same from code. Put your own cleanup in `OnUnload`, or hide the button with `UnloadButton = false`.

## Flags

A control with a `Flag` is saved in configs and reachable from anywhere:

```lua
print(Library.Flags.AutoFarm:Get())
Library.Flags.AutoFarm:Set(true)       -- runs the callback
Library.Flags.AutoFarm:Set(true, true) -- does not run the callback
```

## Themes

```lua
Library:RegisterTheme("Orange", { Accent = "#FF8A3D" })
Library:SetTheme("Orange")
```

The built-in theme is `Feather`. Change only the left sidebar with `Library:SetTheme({ Sidebar = "#2A1248" })`, or with the Sidebar picker in the theme manager.

## Files

| File | What it is |
| --- | --- |
| [`Source.lua`](Source.lua) | The library |
| [`Example.lua`](Example.lua) | Every control, with a self-test |
| [`KeyUI.lua`](KeyUI.lua) | Feather Hub key window. Options are in `llms.txt` |
| [`KeyExample.lua`](KeyExample.lua) | Key window leading into the hub |
| [`llms.txt`](llms.txt) | Full API reference. Give it to an AI assistant so it writes correct code |

## What it downloads

Icons come from [Footagesus/Icons](https://github.com/Footagesus/Icons). The loading screen fetches two PNGs from this repo's `assets/` folder and keeps them in `FeatherHubAssets`; without file functions the plain logo fills instead. `LoadFont` fetches Valley Sans from [HelsinkiTypeStudio/valley-sans](https://github.com/HelsinkiTypeStudio/valley-sans). If you add `Region` to the Home stats, it asks `ipinfo.io` for the player's approximate region. Server hopping calls the Roblox servers API.
