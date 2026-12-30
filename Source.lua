-- Feather Hub UI. Original Airflow UI base from joustingmatch/-3 at 2cf70e5.

-- The library lives in its own function so its locals don't count against
-- the script below it: Luau allows 200 locals per function.
local Library = (function()
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local MarketplaceService = game:GetService("MarketplaceService")
local StatsService = game:GetService("Stats")

local LocalPlayer = Players.LocalPlayer

local Library = {}

Library.Flags = {}
Library.Windows = {}

local function normalize(source, map)
    local opts = {}
    if type(source) == "string" then
        opts.Name = source
    elseif type(source) == "table" then
        for key, value in pairs(source) do
            opts[key] = value
        end
    end
    for from, to in pairs(map or {}) do
        if opts[to] == nil and opts[from] ~= nil then
            opts[to] = opts[from]
        end
    end
    if opts.Range then
        opts.Min = opts.Min or opts.Range[1]
        opts.Max = opts.Max or opts.Range[2]
    end
    return opts
end

local function finishElement(tab, opts, element, frame, kind)
    element._type = kind
    element._frame = frame
    element._window = tab and tab.Window
    element._listeners = element._listeners or {}
    local window = tab and tab.Window
    local searchText = opts.Name or opts.Text or opts.Title
    element._searchName = type(searchText) == "string" and searchText or ""
    element._searchKey = string.lower(element._searchName)
    if tab and tab._items then
        table.insert(tab._items, element)
    end
    if opts.Flag then
        Library.Flags[opts.Flag] = element
        if window then
            window:_flagCreated(opts.Flag, element)
        end
    end
    element._userVisible = opts.Visible ~= false
    function element:IsVisible()
        return element._userVisible
    end
    function element:_isShown()
        return element._userVisible and not element._dependHidden and not (tab and tab._userVisible == false)
    end
    function element:SetVisible(visible)
        visible = visible and true or false
        if visible == element._userVisible or element._destroyed then
            return
        end
        element._userVisible = visible
        if not visible then
            if element._onHide then
                element._onHide()
            end
            if element.Open and type(element.SetOpen) == "function" then
                element:SetOpen(false)
            end
        end
        if frame then
            frame.Visible = visible and not element._dependHidden
        end
        if window then
            window._controlsDirty = true
        end
    end
    if frame and not element._userVisible then
        frame.Visible = false
    end
    -- Disabled: dimmed under a cover that swallows input.
    function element:SetDisabled(disabled)
        Library._setDisabled(element, frame, disabled)
    end
    function element:IsDisabled()
        return element.Disabled == true
    end
    if opts.Disabled == true then
        element:SetDisabled(true)
    end
    -- DependsOn: shown (or enabled, with DependsMode = "Disable") only while
    -- other flags allow it. See Library._dependsMet for the rule forms.
    function element:SetDependsOn(rule, mode)
        element._dependsOn = rule
        element._dependsMode = mode or element._dependsMode
        element._dependsMet = nil
        if rule == nil then
            Library._applyDepends(element, true)
        elseif window then
            Library._watchDepends(window, element)
        end
    end
    if opts.DependsOn ~= nil then
        element._dependsMode = opts.DependsMode
        element:SetDependsOn(opts.DependsOn)
    end
    -- Tooltip: a string, or { Title, Text, Icon }. nil, false or "" hides it.
    function element:SetTooltip(tip)
        element._tooltip = tip
        if frame and window and not element._tooltipBound then
            element._tooltipBound = true
            window:_attachTooltip(element, frame)
        end
    end
    function element:GetTooltip()
        return element._tooltip
    end
    if opts.Tooltip ~= nil and opts.Tooltip ~= false then
        element:SetTooltip(opts.Tooltip)
    end
    function element:Destroy()
        if element._destroyed then
            return
        end
        element._destroyed = true
        if window and window._tipOwner == element then
            window:_hideTooltip()
        end
        for _, disconnect in ipairs(element._listeners) do
            disconnect()
        end
        element._listeners = {}
        if tab and tab._items then
            local index = table.find(tab._items, element)
            if index then
                table.remove(tab._items, index)
            end
        end
        if opts.Flag and Library.Flags[opts.Flag] == element then
            Library.Flags[opts.Flag] = nil
        end
        if window then
            window._controlsDirty = true
        end
        if frame then
            frame:Destroy()
        end
    end
    return element
end

Library.Theme = {
    Background = Color3.fromRGB(15, 11, 22),
    Surface = Color3.fromRGB(21, 16, 31),
    Surface2 = Color3.fromRGB(27, 21, 40),
    Surface3 = Color3.fromRGB(46, 36, 68),
    Stroke = Color3.fromRGB(44, 34, 66),
    StrokeHover = Color3.fromRGB(104, 80, 150),
    Accent = Color3.fromRGB(163, 88, 245),
    AccentDark = Color3.fromRGB(30, 12, 56),
    Text = Color3.fromRGB(244, 240, 252),
    Muted = Color3.fromRGB(160, 148, 186),
    Warning = Color3.fromRGB(240, 176, 108),
    Success = Color3.fromRGB(150, 220, 170),
    Error = Color3.fromRGB(240, 120, 120),
    Sidebar = Color3.fromRGB(21, 16, 31),
}

-- Order decides which key wins when two theme colors are identical.
local THEME_KEYS = {
    "Accent", "AccentDark", "Background", "Surface", "Surface2", "Surface3",
    "Stroke", "StrokeHover", "Text", "Muted", "Warning", "Success", "Error",
    "Sidebar",
}

local function rgb(r, g, b)
    return Color3.fromRGB(r, g, b)
end

-- Muted text is drawn small, so lift it toward Text until it clears WCAG AA
-- (4.5:1) against Surface2, the lightest surface it usually sits on.
function Library._readableMuted(muted, text, surface)
    local function luminance(color)
        local function channel(v)
            return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
        end
        return 0.2126 * channel(color.R) + 0.7152 * channel(color.G) + 0.0722 * channel(color.B)
    end
    local back = luminance(surface)
    for step = 0, 20 do
        local candidate = muted:Lerp(text, step / 20)
        local front = luminance(candidate)
        if (math.max(front, back) + 0.05) / (math.min(front, back) + 0.05) >= 4.6 then
            return candidate
        end
    end
    return text
end

local function preset(background, surface, surface2, surface3, strokeColor, strokeHover, accent, accentDark, text, muted)
    return {
        Background = rgb(table.unpack(background)),
        Surface = rgb(table.unpack(surface)),
        Sidebar = rgb(table.unpack(surface)),
        Surface2 = rgb(table.unpack(surface2)),
        Surface3 = rgb(table.unpack(surface3)),
        Stroke = rgb(table.unpack(strokeColor)),
        StrokeHover = rgb(table.unpack(strokeHover)),
        Accent = rgb(table.unpack(accent)),
        AccentDark = rgb(table.unpack(accentDark)),
        Text = rgb(table.unpack(text)),
        Muted = Library._readableMuted(rgb(table.unpack(muted)), rgb(table.unpack(text)), rgb(table.unpack(surface2))),
    }
end

Library.ThemePresets = {
    Feather = preset({ 15, 11, 22 }, { 21, 16, 31 }, { 27, 21, 40 }, { 46, 36, 68 }, { 44, 34, 66 }, { 104, 80, 150 }, { 163, 88, 245 }, { 30, 12, 56 }, { 244, 240, 252 }, { 160, 148, 186 }),
}

Library.ThemeName = "Feather"

Library.Assets = {
    Shadow = "rbxassetid://6014261993",
    Glow = "rbxassetid://8992230677",
    -- Lucide fallback for executors that cannot load the embedded image.
    Logo = "hexagon",
}

local LUCIDE_URL = "https://raw.githubusercontent.com/Footagesus/Icons/refs/heads/main/lucide/dist/Icons.lua"
local lucideSet = nil

local function loadLucide()
    if lucideSet ~= nil then
        return lucideSet
    end
    local ok, result = pcall(function()
        local source = game:HttpGet(LUCIDE_URL)
        return loadstring(source)()
    end)
    if ok and type(result) == "table" then
        lucideSet = result
    else
        lucideSet = false
        warn("[FeatherHub] lucide icons unavailable: " .. tostring(result))
    end
    return lucideSet
end

-- Upstream removed its built fonts from main (commit f71b89b), so these are
-- pinned to the last commit that still has them.
local FONT_PRESETS = {
    ValleySans = {
        Regular = "https://raw.githubusercontent.com/HelsinkiTypeStudio/valley-sans/b4949e972ed2cce35b5a1ce93cbaeec366cdfe45/fonts/ttf/ValleySans-Regular.ttf",
        Medium = "https://raw.githubusercontent.com/HelsinkiTypeStudio/valley-sans/b4949e972ed2cce35b5a1ce93cbaeec366cdfe45/fonts/ttf/ValleySans-Medium.ttf",
        SemiBold = "https://raw.githubusercontent.com/HelsinkiTypeStudio/valley-sans/b4949e972ed2cce35b5a1ce93cbaeec366cdfe45/fonts/ttf/ValleySans-SemiBold.ttf",
    },
}

local FONT_WEIGHTS = {
    Regular = { 400, Enum.FontWeight.Regular },
    Medium = { 500, Enum.FontWeight.Medium },
    SemiBold = { 600, Enum.FontWeight.SemiBold },
    Bold = { 700, Enum.FontWeight.Bold },
}

function Library:LoadFont(opts)
    opts = normalize(opts, {})
    if type(writefile) ~= "function" or type(isfile) ~= "function" or typeof(getcustomasset) ~= "function" then
        warn("[FeatherHub] custom fonts need writefile, isfile and getcustomasset")
        return false
    end
    local name = opts.Name or "CustomFont"
    local weights = opts.Weights or FONT_PRESETS[name]
    if type(weights) ~= "table" then
        warn("[FeatherHub] no font weights for " .. name)
        return false
    end
    local folder = opts.Folder or "FeatherHubFonts"
    pcall(function()
        if type(isfolder) == "function" and type(makefolder) == "function" and not isfolder(folder) then
            makefolder(folder)
        end
    end)
    local faces = {}
    for weightName, url in pairs(weights) do
        local info = FONT_WEIGHTS[weightName]
        if info then
            local path = folder .. "/" .. name .. "-" .. weightName .. ".ttf"
            local ok = true
            if not isfile(path) then
                ok = pcall(function()
                    writefile(path, game:HttpGet(url))
                end)
            end
            if ok then
                table.insert(faces, { name = weightName, weight = info[1], style = "normal", assetId = getcustomasset(path) })
            else
                warn("[FeatherHub] could not download " .. weightName .. " weight of " .. name)
            end
        end
    end
    if #faces == 0 then
        return false
    end
    local familyPath = folder .. "/" .. name .. ".json"
    local okWrite = pcall(function()
        writefile(familyPath, HttpService:JSONEncode({ name = name, faces = faces }))
    end)
    if not okWrite then
        return false
    end
    local family = getcustomasset(familyPath)
    local function face(weightName, fallback)
        local info = FONT_WEIGHTS[weightName]
        if info and weights[weightName] then
            return Font.new(family, info[2])
        end
        return fallback
    end
    Library.Fonts.Regular = face("Regular", Library.Fonts.Regular)
    Library.Fonts.Medium = face("Medium", face("Regular", Library.Fonts.Medium))
    Library.Fonts.Bold = face("SemiBold", face("Bold", Library.Fonts.Bold))
    return true
end

function Library:PreloadIcons()
    return loadLucide() ~= false
end

-- Numbers, digit strings and asset URLs are custom images; anything else is
-- a lucide name.
local function assetId(value)
    if type(value) == "number" then
        return "rbxassetid://" .. string.format("%.0f", value)
    end
    if type(value) == "string" then
        if value:match("^%d+$") then
            return "rbxassetid://" .. value
        end
        if value:find("^rbxassetid://") or value:find("^rbxasset://") or value:find("^rbxthumb://") or value:find("^http") then
            return value
        end
    end
    return nil
end

-- Returns image, rect offset, rect size, whether it is a custom image, and
-- whether that custom image should still take the theme tint.
local function resolveIcon(icon)
    if typeof(icon) == "table" then
        return assetId(icon.Image) or icon.Image, icon.RectOffset, icon.RectSize, true, icon.Tint == true
    end
    local asset = assetId(icon)
    if asset then
        return asset, nil, nil, true, false
    end
    if type(icon) ~= "string" then
        return nil
    end
    local name = icon:gsub("^lucide:", "")
    local set = loadLucide()
    if not set then
        return nil
    end
    local entry = (set.Icons and set.Icons[name]) or set[name]
    if type(entry) == "table" then
        local image = entry.Image
        if type(image) == "number" then
            image = "rbxassetid://" .. tostring(image)
        end
        local sheet = (set.Spritesheets and set.Spritesheets[tostring(image)]) or image
        return sheet, entry.ImageRectPosition, entry.ImageRectSize
    elseif type(entry) == "string" then
        return entry
    end
    warn("[FeatherHub] unknown lucide icon: " .. name)
    return nil
end

local BUTTON_HINT_ICON = "chevron-right"

local FONT_FAMILY = "rbxasset://fonts/families/BuilderSans.json"
Library.Fonts = {
    Regular = Font.new(FONT_FAMILY, Enum.FontWeight.Regular),
    Medium = Font.new(FONT_FAMILY, Enum.FontWeight.Medium),
    Bold = Font.new(FONT_FAMILY, Enum.FontWeight.SemiBold),
}

local Theme = Library.Theme
local Assets = Library.Assets

-- The Feather Hub mark, embedded as a 128px colour PNG so it needs no upload.
-- It is written to the workspace once and loaded with getcustomasset. Without
-- file functions the lucide fallback above stays in use.
local EMBEDDED_LOGO = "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"

local function decodeBase64(data)
    local lookup = {}
    local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    for i = 1, #alphabet do
        lookup[alphabet:byte(i)] = i - 1
    end
    local out = {}
    for i = 1, #data, 4 do
        local a, b, c, d = data:byte(i, i + 3)
        local n = lookup[a] * 262144 + lookup[b] * 4096 + (lookup[c] or 0) * 64 + (lookup[d] or 0)
        local x, y, z = n // 65536, n // 256 % 256, n % 256
        if d ~= 61 then
            out[#out + 1] = string.char(x, y, z)
        elseif c ~= 61 then
            out[#out + 1] = string.char(x, y)
        else
            out[#out + 1] = string.char(x)
        end
    end
    return table.concat(out)
end

pcall(function()
    if type(writefile) ~= "function" or typeof(getcustomasset) ~= "function" then
        return
    end
    local folder = "FeatherHubAssets"
    if type(isfolder) == "function" and type(makefolder) == "function" and not isfolder(folder) then
        makefolder(folder)
    end
    local function load(name, file, data)
        local path = folder .. "/" .. file
        local png = decodeBase64(data)
        local fresh = type(isfile) == "function" and type(readfile) == "function" and isfile(path) and readfile(path) == png
        if not fresh then
            writefile(path, png)
        end
        local asset = getcustomasset(path)
        if type(asset) == "string" and asset ~= "" then
            Assets[name] = asset
        end
    end
    load("Logo", "FeatherHubLogo.png", EMBEDDED_LOGO)
    -- White plumes for the feather weather, tinted with the accent: two sharp
    -- ones and a small out-of-focus one for the feathers closest to the eye.
    load("FeatherA", "FeatherHubFeatherA.png", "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")
    load("FeatherB", "FeatherHubFeatherB.png", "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")
    load("FeatherSoft", "FeatherHubFeatherSoft.png", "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")
end)

-- The logo's lettering: Kanit Bold Italic (SIL Open Font License), Latin only.
pcall(function()
    if type(writefile) ~= "function" or typeof(getcustomasset) ~= "function" then
        return
    end
    local folder = "FeatherHubAssets"
    local path = folder .. "/FeatherHubKanit.ttf"
    local data = decodeBase64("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AAASAAAAEjgAABJwAAASpAAAEtwAABMQAAAUEAAAFjwAABaEAAAXtAAAGIAAABlEAAAZkAAAGdAAABq8AAAbCAAAGywAABuUAAAb4AAAHAwAABxcAAAcnAAAHZQAAB5EAAAfsAAAIIQAACHUAAAiDAAAIqgAACLcAAAjMAAAI3wAACO4AAAj+AAAJDAAACRUAAAkjAAAJMAAACTkAAAlCAAAJewAACa8AAAnnAAAKHQAAClwAAAqFAAAK1wAACvsAAAsMAAALLAAACz8AAAtjAAALpAAAC8sAAAwGAAAMOgAADJEAAAypAAAM9QAADRwAAA1DAAANUAAADWUAAA14AAANugAADcoAAA4GAAAODwAADlAAAA5+AAAOfgAADocAAA6fAAAOtwAADtIAAA8KAAAPJwAAD2UAAA+CAAAP2AAAD/AAABAIAAAQJAAAEEIAABBQAAAQXgAAEHAAABCEAAAQvwAAEPUAABE4AAARewAAEcIAABImAAASbwAAEoIAABLXAAATAwAAEy8AABNfAAATkQAAE6YAABPXAAAUMQAAFG8AABStAAAU7wAAFU4AABWSAAAV/gAAFncAABbNAAAXEgAAF1cAABefAAAX6QAAF/oAABgLAAAYIAAAGDYAABiZAAAY5gAAGScAABloAAAZrQAAGg4AABpUAAAaaAAAGqsAABrXAAAbAwAAGzMAABtlAAAbrQAAG+MAABwwAAAcOQAAHEIAABxLAAAcVAAAHGIAABxwAAAckgAAHKYAAEAAACqAGwABQAAAAAAAgAAAAAAAAAAAAAAAAAAAAAAAAAIAGYAAwABBAkAAACeAAAAAwABBAkAAQAgAJ4AAwABBAkAAgAWAL4AAwABBAkAAwA4ANQAAwABBAkABAA4AQwAAwABBAkABQAWAUQAAwABBAkABgA0AVoAAwABBAkADQCYAY4AQwBvAHAAeQByAGkAZwBoAHQAIAAyADAAMgAwACAAVABoAGUAIABLAGEAbgBpAHQAIABQAHIAbwBqAGUAYwB0ACAAQQB1AHQAaABvAHIAcwAgACgAaAB0AHQAcABzADoALwAvAGcAaQB0AGgAdQBiAC4AYwBvAG0ALwBjAGEAZABzAG8AbgBkAGUAbQBhAGsALwBrAGEAbgBpAHQAKQBLAGEAbgBpAHQAIABGAGUAYQB0AGgAZQByAEgAdQBiAEIAbwBsAGQAIABJAHQAYQBsAGkAYwBLAGEAbgBpAHQAIABGAGUAYQB0AGgAZQByAEgAdQBiACAAQgBvAGwAZAAgAEkAdABhAGwAaQBjAEsAYQBuAGkAdAAgAEYAZQBhAHQAaABlAHIASAB1AGIAIABCAG8AbABkACAASQB0AGEAbABpAGMAVgBlAHIAcwBpAG8AbgAgADEALgAwAEsAYQBuAGkAdABGAGUAYQB0AGgAZQByAEgAdQBiAC0AQgBvAGwAZABJAHQAYQBsAGkAYwBUAGgAaQBzACAARgBvAG4AdAAgAFMAbwBmAHQAdwBhAHIAZQAgAGkAcwAgAGwAaQBjAGUAbgBzAGUAZAAgAHUAbgBkAGUAcgAgAHQAaABlACAAUwBJAEwAIABPAHAAZQBuACAARgBvAG4AdAAgAEwAaQBjAGUAbgBzAGUALAAgAFYAZQByAHMAaQBvAG4AIAAxAC4AMQAuAAMAAP/0AAD/OABkAAAAAAAAAAAAAAAAAAAAAAAAAAA=")
    if not (type(isfile) == "function" and type(readfile) == "function" and isfile(path) and readfile(path) == data) then
        writefile(path, data)
    end
    local family = folder .. "/FeatherHubKanit.json"
    writefile(family, HttpService:JSONEncode({
        name = "FeatherHubKanit",
        faces = { { name = "Bold", weight = 700, style = "normal", assetId = getcustomasset(path) } },
    }))
    Library.Fonts.Brand = Font.new(getcustomasset(family), Enum.FontWeight.Bold)
end)

-- The lettering font, or the usual one for text it has no letters for.
function Library._brandFont(text, usual)
    return not text:find("[\128-\255]") and Library.Fonts.Brand or usual
end

local Fonts = Library.Fonts

local TOUCH = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
Library.Touch = TOUCH

local SIDEBAR_WIDTH = 188
local HEADER_HEIGHT = 62
local TAB_TILE_HEIGHT = 34
local CARD_HEIGHT = TOUCH and 54 or 48
local CARD_HEIGHT_DESC = TOUCH and 70 or 64
local DROPDOWN_OPTION_HEIGHT = TOUCH and 40 or 34
local CHIP_HEIGHT = TOUCH and 34 or 28
local PROFILE_HEIGHT = 64
local SEARCH_WIDTH = 176
local STACK_BELOW = 440

-- Elements read their geometry from one of these. Cards stand alone on a tab,
-- rows sit flush inside a groupbox.
local METRICS = {
    Card = {
        Compact = false,
        Height = CARD_HEIGHT,
        DescHeight = CARD_HEIGHT_DESC,
        Chip = CHIP_HEIGHT,
        Option = DROPDOWN_OPTION_HEIGHT,
        TextSize = 14,
        DescSize = 13,
        TitleHeight = 18,
        DescGap = 20,
        DescLine = 17,
        Slider = CARD_HEIGHT_DESC,
    },
    Row = {
        Compact = true,
        Height = TOUCH and 40 or 32,
        DescHeight = TOUCH and 54 or 46,
        Chip = TOUCH and 30 or 24,
        Option = TOUCH and 34 or 28,
        TextSize = 13,
        DescSize = 12,
        TitleHeight = 16,
        DescGap = 17,
        DescLine = 15,
        Slider = TOUCH and 54 or 46,
    },
}

local tweenInfoCache = {}

-- Theme bindings: every instance property painted with a theme color is
-- remembered by theme key, so SetTheme can repaint the whole UI live.
-- Held strongly: an Instance's Lua handle can be collected while the Instance
-- still exists, which would silently drop it from a weak table. Destroyed
-- objects are pruned instead, once they have been parentless for two sweeps.
local themeBindings = {}
local themeHooks = {}
local themeLookup = {}
local orphanMarks = {}
local bindingCount = 0
local sweepAt = 4000

local function pruneTable(map, counted)
    for object in pairs(map) do
        if object.Parent == nil then
            if orphanMarks[object] then
                map[object] = nil
                orphanMarks[object] = nil
                if counted then
                    bindingCount -= 1
                end
            else
                orphanMarks[object] = true
            end
        else
            orphanMarks[object] = nil
        end
    end
end

local function sweepBindings()
    pruneTable(themeBindings, true)
    pruneTable(themeHooks, false)
    sweepAt = math.max(4000, bindingCount * 2)
end

local function colorKey(color)
    return math.floor(color.R * 255 + 0.5) .. "," .. math.floor(color.G * 255 + 0.5) .. "," .. math.floor(color.B * 255 + 0.5)
end

local function rebuildThemeLookup()
    table.clear(themeLookup)
    for index = #THEME_KEYS, 1, -1 do
        local name = THEME_KEYS[index]
        themeLookup[colorKey(Library.Theme[name])] = name
    end
end
rebuildThemeLookup()

local function bindColors(object, props)
    for property, value in pairs(props) do
        if typeof(value) == "Color3" then
            local name = themeLookup[colorKey(value)]
            local bound = themeBindings[object]
            if name then
                if not bound then
                    bound = {}
                    themeBindings[object] = bound
                    bindingCount += 1
                    if bindingCount >= sweepAt then
                        sweepBindings()
                    end
                end
                bound[property] = name
            elseif bound then
                bound[property] = nil
            end
        end
    end
end

-- Binds a property to a theme key by name. Needed where two keys can hold the
-- same colour, since bindColors can only tell keys apart by value.
function Library._bindThemeKey(object, property, name)
    object[property] = Library.Theme[name]
    local bound = themeBindings[object]
    if not bound then
        bound = {}
        themeBindings[object] = bound
        bindingCount += 1
    end
    bound[property] = name
end

-- Repaints every bound property from the colours on screen to the new theme.
-- One Heartbeat loop lerps each theme key once per frame and assigns the
-- result, instead of creating a tween per object, which hitched the frame the
-- theme changed on large UIs. A change mid-fade picks up from what is shown.
local shownTheme = table.clone(Library.Theme)
local themeDriver = nil

local function paintBinding(object, bound, colors)
    for property, name in pairs(bound) do
        local color = colors[name]
        if color then
            object[property] = color
        end
    end
end

local function paintBindings(colors)
    for object, bound in pairs(themeBindings) do
        pcall(paintBinding, object, bound, colors)
    end
end

local function driveTheme(duration)
    if themeDriver then
        themeDriver:Disconnect()
        themeDriver = nil
    end
    local from, colors = {}, {}
    for _, name in ipairs(THEME_KEYS) do
        local target = Library.Theme[name]
        local current = shownTheme[name] or target
        if current ~= target then
            from[name] = current
            colors[name] = current
        end
    end
    local function finish()
        for _, name in ipairs(THEME_KEYS) do
            colors[name] = Library.Theme[name]
            shownTheme[name] = Library.Theme[name]
        end
        paintBindings(colors)
    end
    if duration <= 0 or next(from) == nil then
        finish()
        return
    end
    local elapsed = 0
    themeDriver = RunService.Heartbeat:Connect(function(deltaTime)
        elapsed += deltaTime
        if elapsed >= duration then
            themeDriver:Disconnect()
            themeDriver = nil
            finish()
            return
        end
        local alpha = 1 - (1 - elapsed / duration) ^ 5
        for name, start in pairs(from) do
            local color = start:Lerp(Library.Theme[name], alpha)
            colors[name] = color
            shownTheme[name] = color
        end
        paintBindings(colors)
    end)
end

-- Runs fn now and again whenever the theme changes, while owner exists.
local function onTheme(owner, fn)
    themeHooks[owner] = fn
    fn()
end

local function tween(object, props, duration, style, direction, raw)
    duration = duration or 0.2
    if not raw then
        bindColors(object, props)
    end
    if duration <= 0 then
        for key, value in pairs(props) do
            object[key] = value
        end
        return nil
    end
    style = style or Enum.EasingStyle.Quart
    direction = direction or Enum.EasingDirection.Out
    local key = duration .. style.Name .. direction.Name
    local info = tweenInfoCache[key]
    if not info then
        info = TweenInfo.new(duration, style, direction)
        tweenInfoCache[key] = info
    end
    local t = TweenService:Create(object, info, props)
    t:Play()
    return t
end

local function create(className, props, children)
    local inst = Instance.new(className)
    for key, value in pairs(props) do
        if key ~= "Parent" then
            inst[key] = value
        end
    end
    bindColors(inst, props)
    if children then
        for _, child in ipairs(children) do
            child.Parent = inst
        end
    end

    if props.Parent then
        inst.Parent = props.Parent
    end
    return inst
end

-- Corners in pixels follow the player's corner radius setting: each one
-- remembers the radius it was drawn at, and Library:SetCornerRadius rescales
-- them all. Scale corners (pills, circles) stay as they are.
Library.Roundness = 1
-- A strong table: weak keys would drop the Lua handles for corners nothing
-- else in Lua holds, and those corners would never rescale. Destroyed ones
-- are pruned whenever the radius changes.
Library._cornerBases = {}

local function corner(parent, radius)
    radius = radius or UDim.new(0, 8)
    local object = create("UICorner", {
        CornerRadius = radius.Scale == 0 and UDim.new(0, math.floor(radius.Offset * Library.Roundness + 0.5)) or radius,
        Parent = parent,
    })
    if radius.Scale == 0 then
        Library._cornerBases[object] = radius.Offset
    end
    return object
end

-- A corner that ignores the setting, for shapes that animate their own
-- radius (the minimized island, the morph panels).
function Library._fixedCorner(parent, radius)
    return create("UICorner", { CornerRadius = radius, Parent = parent })
end

-- The radius the window's own corners are drawn at right now.
function Library._radius(pixels)
    return math.floor(pixels * Library.Roundness + 0.5)
end

local function stroke(parent, color, transparency, thickness)
    return create("UIStroke", {
        Color = color or Theme.Stroke,
        Transparency = transparency or 0,
        Thickness = thickness or 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Parent = parent,
    })
end

local function padding(parent, left, right, top, bottom)
    return create("UIPadding", {
        PaddingLeft = UDim.new(0, left or 0),
        PaddingRight = UDim.new(0, right or 0),
        PaddingTop = UDim.new(0, top or 0),
        PaddingBottom = UDim.new(0, bottom or 0),
        Parent = parent,
    })
end

local function label(props)
    local defaults = {
        BackgroundTransparency = 1,
        TextColor3 = Theme.Text,
        TextSize = 14,
        FontFace = Fonts.Medium,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }
    for key, value in pairs(props) do
        defaults[key] = value
    end
    return create("TextLabel", defaults)
end

local function glow(parent, size, position, transparency, rotation)
    local image = create("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = position,
        Size = size,
        BackgroundTransparency = 1,
        Image = Assets.Glow,
        ImageColor3 = Color3.fromRGB(226, 218, 230),
        ImageTransparency = 1,
        Visible = false,
        ZIndex = 0,
        Parent = parent,
    })
    local gradient = create("UIGradient", {
        Rotation = rotation or 90,
        Parent = image,
    })
    onTheme(gradient, function()
        gradient.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Theme.Accent)
    end)
    return image
end

local function edgeHighlight(parent)
    return create("Frame", {
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 0,
        Parent = parent,
    })
end

local CUSTOM_ICON_SCALE = 1.35

local function applyIcon(imageLabel, icon, fixedSize)
    local image, rectOffset, rectSize, custom, tint = resolveIcon(icon)
    if not image then
        return
    end
    imageLabel.Image = image
    imageLabel.ImageRectOffset = rectOffset or Vector2.zero
    imageLabel.ImageRectSize = rectSize or Vector2.zero
    local keepColours = custom and not tint
    imageLabel:SetAttribute("CustomIcon", keepColours or nil)
    if keepColours then
        -- Original colours, and out of the theme's reach.
        tween(imageLabel, { ImageColor3 = Color3.new(1, 1, 1) }, 0)
    end
    -- Uploaded images usually carry transparent padding and read smaller than
    -- the lucide set, so they are drawn larger. A table icon can pick its own
    -- Scale. Brand logos pass fixedSize, their slots are already sized for them.
    local scale = custom and not fixedSize and icon ~= Assets.Logo and (typeof(icon) == "table" and tonumber(icon.Scale) or CUSTOM_ICON_SCALE) or 1
    local scaler = imageLabel:FindFirstChild("CustomIconScale")
    if scale ~= 1 then
        scaler = scaler or create("UIScale", { Name = "CustomIconScale", Parent = imageLabel })
        scaler.Scale = scale
    elseif scaler then
        scaler:Destroy()
    end
end

-- Selection state for icons: tinted icons change colour, custom images keep
-- their colours and dim instead.
local function tintIcon(imageLabel, color, active, duration)
    if imageLabel:GetAttribute("CustomIcon") then
        tween(imageLabel, { ImageTransparency = active and 0 or 0.4 }, duration)
    else
        tween(imageLabel, { ImageColor3 = color }, duration)
    end
end

local function defaultParent()
    local hidden
    pcall(function()
        if typeof(gethui) == "function" then
            hidden = gethui()
        end
    end)
    if typeof(hidden) == "Instance" then
        return hidden
    end
    local core
    pcall(function()
        core = game:GetService("CoreGui")
        local probe = Instance.new("Folder")
        probe.Parent = core
        probe:Destroy()
    end)
    if core then
        return core
    end
    return LocalPlayer:WaitForChild("PlayerGui")
end

local insetFrame, insetValue = nil, Vector2.zero
local function pointerPosition()
    local frame = time()
    if insetFrame ~= frame then
        insetFrame = frame
        insetValue = GuiService:GetGuiInset()
    end
    return UserInputService:GetMouseLocation() - insetValue
end

local function isPress(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

local function usingTouch()
    return UserInputService:GetLastInputType() == Enum.UserInputType.Touch
end

-- A press that turned into a scroll is not a tap. Returns a check to call
-- from the click handler.
local function tapGuard(button, getScroller)
    local startCanvas
    button.InputBegan:Connect(function(input)
        if isPress(input) then
            local frame = getScroller()
            startCanvas = frame and frame.CanvasPosition
        end
    end)
    return function()
        local frame = getScroller()
        return not (startCanvas and frame and (frame.CanvasPosition - startCanvas).Magnitude > 4)
    end
end

local function pointInside(point, object)
    local position, size = object.AbsolutePosition, object.AbsoluteSize
    return point.X >= position.X and point.X <= position.X + size.X
        and point.Y >= position.Y and point.Y <= position.Y + size.Y
end

local function isMove(input)
    return input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
end

local function glowIcon(parent, icon, color, position)
    local holder = create("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = position,
        Size = UDim2.fromOffset(16, 16),
        BackgroundTransparency = 1,
        Parent = parent,
    })
    local image = create("ImageLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        ImageColor3 = color,
        ScaleType = Enum.ScaleType.Fit,
        Parent = holder,
    })
    applyIcon(image, icon)
    return holder, image
end

local function arrowIndicator(parent, anchorX, offsetX)
    local holder = create("Frame", {
        AnchorPoint = Vector2.new(anchorX, 0.5),
        Position = UDim2.new(anchorX, offsetX, 0.5, 0),
        Size = UDim2.fromOffset(18, 18),
        BackgroundTransparency = 1,
        Parent = parent,
    })
    local indicator = {}
    local image = create("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(16, 16),
        BackgroundTransparency = 1,
        ImageColor3 = Theme.Muted,
        ScaleType = Enum.ScaleType.Fit,
        Parent = holder,
    })
    applyIcon(image, "chevron-down")
    if image.Image ~= "" then
        function indicator:Set(open)
            tween(image, {
                Rotation = open and 180 or 0,
                ImageColor3 = open and Theme.Accent or Theme.Muted,
            }, 0.3, Enum.EasingStyle.Quint)
        end
        return indicator
    end
    image:Destroy()
    local function glyph(rotation, transparency)
        return label({
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(18, 18),
            Text = "›",
            TextSize = 22,
            TextXAlignment = Enum.TextXAlignment.Center,
            TextColor3 = Theme.Muted,
            TextTransparency = transparency,
            Rotation = rotation,
            Parent = holder,
        })
    end
    local down = glyph(90, 0)
    local up = glyph(270, 1)
    function indicator:Set(open)
        tween(down, { TextTransparency = open and 1 or 0 }, 0.2)
        tween(up, { TextTransparency = open and 0 or 1, TextColor3 = open and Theme.Accent or Theme.Muted }, 0.2)
    end
    return indicator
end

local ripplePool = {}

local function ripple(button)
    local mouse = pointerPosition()
    local diameter = math.max(button.AbsoluteSize.X, button.AbsoluteSize.Y) * 2.2
    local circle = table.remove(ripplePool)
    -- A pooled circle can't be reparented if it was destroyed along the way.
    if circle and not pcall(function()
        circle.Parent = nil
    end) then
        circle = nil
    end
    if not circle then
        circle = create("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundColor3 = Theme.Accent,
            BorderSizePixel = 0,
        })
        corner(circle, UDim.new(1, 0))
    end
    circle.Position = UDim2.fromOffset(mouse.X - button.AbsolutePosition.X, mouse.Y - button.AbsolutePosition.Y)
    circle.Size = UDim2.fromOffset(0, 0)
    circle.BackgroundColor3 = Theme.Accent
    circle.BackgroundTransparency = 0.82
    circle.ZIndex = button.ZIndex + 1
    circle.Parent = button
    tween(circle, { Size = UDim2.fromOffset(diameter, diameter), BackgroundTransparency = 1 }, 0.55)
    task.delay(0.55, function()
        -- A button destroyed mid-ripple takes the circle with it: drop it.
        if circle.Parent ~= button or not button.Parent then
            pcall(circle.Destroy, circle)
            return
        end
        circle.Parent = nil
        if #ripplePool < 4 then
            table.insert(ripplePool, circle)
        else
            circle:Destroy()
        end
    end)
end

local function flashStroke(strokeObject)
    if not strokeObject or strokeObject:GetAttribute("Hidden") then
        return
    end
    tween(strokeObject, { Color = Theme.Accent, Transparency = 0.2 }, 0.08)
    task.delay(0.12, function()
        tween(strokeObject, { Color = Theme.Stroke, Transparency = 0 }, 0.35)
    end)
end

local function hoverStroke(target, strokeObject)
    target.MouseEnter:Connect(function()
        tween(strokeObject, { Color = Theme.StrokeHover }, 0.12)
    end)
    target.MouseLeave:Connect(function()
        tween(strokeObject, { Color = Theme.Stroke }, 0.25)
    end)
end

local KEY_NAMES = {
    [Enum.KeyCode.LeftControl] = "LCtrl",
    [Enum.KeyCode.RightControl] = "RCtrl",
    [Enum.KeyCode.LeftShift] = "LShift",
    [Enum.KeyCode.RightShift] = "RShift",
    [Enum.KeyCode.LeftAlt] = "LAlt",
    [Enum.KeyCode.RightAlt] = "RAlt",
    [Enum.KeyCode.Return] = "Enter",
    [Enum.KeyCode.Escape] = "Esc",
    [Enum.KeyCode.Backspace] = "Backspace",
}

local function keyName(keyCode)
    if keyCode == nil then
        return "None"
    end
    return KEY_NAMES[keyCode] or keyCode.Name
end

local function safeCall(callback, ...)
    if type(callback) ~= "function" then
        return
    end
    local ok, err = pcall(callback, ...)
    if not ok then
        warn("[FeatherHub] callback error: " .. tostring(err))
    end
end

-- Runs a user callback on its own thread and waits for it with task.wait.
-- A callback that yields inside an engine call (InvokeServer and the like)
-- resumes at game identity, which can no longer touch the GUI in CoreGui;
-- keeping that on a separate thread leaves the caller's identity intact.
local function isolatedCall(callback)
    local result = nil
    task.spawn(function()
        result = table.pack(pcall(callback))
    end)
    while result == nil do
        task.wait()
    end
    return table.unpack(result, 1, result.n)
end

local function numberFormat(min, max, step)
    local decimals = 0
    local text = tostring(step)
    local dot = text:find("%.")
    if dot then
        decimals = #text - dot
    end
    local pattern = "%." .. decimals .. "f"
    return {
        snap = function(value)
            value = math.floor(value / step + 0.5) * step
            return math.clamp(value, min, max)
        end,
        format = function(value)
            return string.format(pattern, value)
        end,
    }
end

local function metricsOf(tab)
    return tab._metrics or METRICS.Card
end

-- Width of a value control inside a groupbox row. Every dropdown and input in
-- a groupbox uses the same share of the row, so their left edges line up.
local function rowControlWidth(frame, window)
    local width = frame.AbsoluteSize.X / window.Scale.Scale
    return math.clamp(math.floor(width * 0.48), 90, 220)
end

local function card(tab, className, height, opts)
    local compact = metricsOf(tab).Compact
    local props = {
        Size = UDim2.new(1, 0, 0, height),
        BackgroundColor3 = Theme.Surface2,
        BackgroundTransparency = compact and 1 or 0,
        BorderSizePixel = 0,
        LayoutOrder = tab:_nextOrder(),
        Parent = tab.List,
    }
    if className == "TextButton" then
        props.AutoButtonColor = false
        props.Text = ""
    end
    local frame = create(className, props)
    frame:SetAttribute("NoDrag", true)
    corner(frame)
    local frameStroke = stroke(frame, Theme.Stroke, compact and 1 or 0)
    if compact then
        frameStroke:SetAttribute("Hidden", true)
    end
    return frame, frameStroke
end

local function titleDesc(parent, name, desc, rightReserve, metrics)
    metrics = metrics or METRICS.Card
    local title, descLabel
    if desc then
        local top = math.floor((metrics.DescHeight - (metrics.DescGap + metrics.DescLine)) / 2)
        title = label({
            Position = UDim2.fromOffset(14, top),
            Size = UDim2.new(1, -(14 + rightReserve), 0, metrics.TitleHeight),
            Text = name,
            TextSize = metrics.TextSize,
            Parent = parent,
        })
        descLabel = label({
            Position = UDim2.fromOffset(14, top + metrics.DescGap),
            Size = UDim2.new(1, -(14 + rightReserve), 0, metrics.DescLine),
            Text = desc,
            TextSize = metrics.DescSize,
            FontFace = Fonts.Regular,
            TextColor3 = Theme.Muted,
            Parent = parent,
        })
    else
        title = label({
            Position = UDim2.fromOffset(14, 0),
            Size = UDim2.new(1, -(14 + rightReserve), 1, 0),
            Text = name,
            TextSize = metrics.TextSize,
            Parent = parent,
        })
    end
    return title, descLabel
end

local function beginElement(tab, opts, map, className, rightReserve, fallbackName)
    opts = normalize(opts, map)
    local metrics = metricsOf(tab)
    local height = opts.Desc and metrics.DescHeight or metrics.Height
    local frame, frameStroke = card(tab, className or "Frame", height, opts)
    hoverStroke(frame, frameStroke)
    local title, descLabel
    if rightReserve then
        title, descLabel = titleDesc(frame, opts.Name or fallbackName, opts.Desc, rightReserve, metrics)
    end
    return opts, frame, frameStroke, height, title, descLabel
end

local function reserveRight(title, descLabel, width)
    if title then
        title.Size = UDim2.new(1, -(14 + width), title.Size.Y.Scale, title.Size.Y.Offset)
    end
    if descLabel then
        descLabel.Size = UDim2.new(1, -(14 + width), 0, descLabel.Size.Y.Offset)
    end
end

local Tab = {}
Tab.__index = Tab

function Tab:_nextOrder()
    self._order = self._order + 1
    return self._order
end

function Tab:Section(text)
    local visible = not (type(text) == "table" and text.Visible == false)
    if type(text) == "table" then
        text = text.Name or text.Title or ""
    end
    local inset = metricsOf(self).Compact and 14 or 2
    local holder = create("Frame", {
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundTransparency = 1,
        LayoutOrder = self:_nextOrder(),
        Parent = self.List,
    })
    local text_ = label({
        Position = UDim2.fromOffset(inset, 8),
        Size = UDim2.new(0, 0, 0, 16),
        AutomaticSize = Enum.AutomaticSize.X,
        Text = string.upper(text),
        TextSize = 12,
        TextColor3 = Theme.Muted,
        TextTruncate = Enum.TextTruncate.None,
        Parent = holder,
    })
    local ruleInset = inset == 2 and 0 or inset
    local rule = create("Frame", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -ruleInset, 0, 16),
        Size = UDim2.new(1, -12, 0, 1),
        BackgroundColor3 = Theme.Stroke,
        BorderSizePixel = 0,
        Parent = holder,
    })
    local function fitRule()
        rule.Size = UDim2.new(1, -(text_.AbsoluteSize.X / self.Window.Scale.Scale + inset + 12 + ruleInset), 0, 1)
    end
    text_:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitRule)
    task.defer(fitRule)
    return finishElement(self, { Visible = visible }, {
        Set = function(_, value)
            text_.Text = string.upper(value)
        end,
    }, holder, "Section")
end

function Tab:Divider(opts)
    local caption = type(opts) == "table" and (opts.Text or opts.Name) or type(opts) == "string" and opts or nil
    if caption then
        -- A centred caption with a rule on each side.
        local inset = metricsOf(self).Compact and 14 or 2
        local holder = create("Frame", {
            Size = UDim2.new(1, 0, 0, 18),
            BackgroundTransparency = 1,
            LayoutOrder = self:_nextOrder(),
            Parent = self.List,
        })
        local text_ = label({
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.new(0, 0, 0, 14),
            AutomaticSize = Enum.AutomaticSize.X,
            Text = caption,
            TextSize = 12,
            FontFace = Fonts.Regular,
            TextColor3 = Theme.Muted,
            TextTruncate = Enum.TextTruncate.None,
            Parent = holder,
        })
        padding(text_, 8, 8)
        local rules = {}
        for index, anchor in ipairs({ 0, 1 }) do
            rules[index] = create("Frame", {
                AnchorPoint = Vector2.new(anchor, 0.5),
                Position = UDim2.new(anchor, anchor == 0 and inset or -inset, 0.5, 0),
                Size = UDim2.new(0.5, -inset, 0, 1),
                BackgroundColor3 = Theme.Stroke,
                BorderSizePixel = 0,
                Parent = holder,
            })
        end
        local function fitRules()
            local half = text_.AbsoluteSize.X / self.Window.Scale.Scale / 2
            for _, rule in ipairs(rules) do
                rule.Size = UDim2.new(0.5, -(inset + half), 0, 1)
            end
        end
        text_:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitRules)
        task.defer(fitRules)
        return finishElement(self, { Visible = not (type(opts) == "table" and opts.Visible == false) }, {
            Set = function(_, value)
                text_.Text = tostring(value)
            end,
        }, holder, "Divider")
    end
    local line = create("Frame", {
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = Theme.Stroke,
        BorderSizePixel = 0,
        LayoutOrder = self:_nextOrder(),
        Parent = self.List,
    })
    if metricsOf(self).Compact then
        line.BackgroundTransparency = 1
        line.Size = UDim2.new(1, 0, 0, 9)
        create("Frame", {
            Position = UDim2.fromOffset(14, 4),
            Size = UDim2.new(1, -28, 0, 1),
            BackgroundColor3 = Theme.Stroke,
            BorderSizePixel = 0,
            Parent = line,
        })
    end
    return finishElement(self, { Visible = not (type(opts) == "table" and opts.Visible == false) }, {}, line, "Divider")
end

function Tab:Label(opts)
    opts = normalize(opts, { Name = "Text", Title = "Text" })
    -- Obsidian-style: plain full-strength text sitting on the groupbox, wrapping.
    local text_ = label({
        Size = UDim2.new(1, 0, 0, 18),
        AutomaticSize = Enum.AutomaticSize.Y,
        Text = Library._rich(opts.Text or ""),
        TextSize = 14,
        FontFace = Fonts.Regular,
        TextColor3 = Library._color(opts.Color) or Theme.Text,
        TextWrapped = true,
        TextTruncate = Enum.TextTruncate.None,
        RichText = true,
        LayoutOrder = self:_nextOrder(),
        Parent = self.List,
    })
    if metricsOf(self).Compact then
        padding(text_, 14, 14)
    else
        padding(text_, 2, 2)
    end
    local handle = {
        Set = function(_, value)
            text_.Text = Library._rich(value)
        end,
        Get = function()
            return text_.Text
        end,
        SetColor = function(_, color)
            tween(text_, { TextColor3 = Library._color(color) or Theme.Text }, 0.25)
        end,
    }
    if type(opts.Update) == "function" then
        local rate = math.max(tonumber(opts.UpdateRate) or 1, 0.05)
        local running = true
        handle._listeners = handle._listeners or {}
        table.insert(handle._listeners, function()
            running = false
        end)
        task.spawn(function()
            while running and text_.Parent do
                local ok, value = isolatedCall(opts.Update)
                if ok and value ~= nil then
                    text_.Text = Library._rich(value)
                elseif not ok then
                    warn("[FeatherHub] label update error: " .. tostring(value))
                end
                task.wait(rate)
            end
        end)
        function handle:SetUpdateRate(seconds)
            rate = math.max(tonumber(seconds) or rate, 0.05)
        end
    end
    return finishElement(self, opts, handle, text_, "Label")
end

function Tab:Paragraph(opts)
    opts = normalize(opts, { Title = "Name" })
    local frame = card(self, "Frame", 0, opts)
    frame.AutomaticSize = Enum.AutomaticSize.Y
    if metricsOf(self).Compact then
        padding(frame, 14, 14, 6, 8)
    else
        padding(frame, 14, 14, 11, 12)
    end
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 4),
        Parent = frame,
    })
    label({
        Size = UDim2.new(1, 0, 0, 14),
        Text = opts.Name or "",
        LayoutOrder = 1,
        Parent = frame,
    })
    local content = label({
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        Text = Library._rich(opts.Content or ""),
        TextSize = 13,
        FontFace = Fonts.Regular,
        TextColor3 = Theme.Muted,
        TextWrapped = true,
        TextTruncate = Enum.TextTruncate.None,
        TextYAlignment = Enum.TextYAlignment.Top,
        RichText = true,
        LayoutOrder = 2,
        Parent = frame,
    })
    return finishElement(self, opts, {
        Set = function(_, value)
            content.Text = Library._rich(value)
        end,
    }, frame, "Paragraph")
end

local function rowButton(tab, opts)
    local primary = opts.Style == "Primary"
    local boxHeight = TOUCH and 34 or 28
    local height = boxHeight + 6 + (opts.Desc and 16 or 0)
    local button = card(tab, "TextButton", height, opts)

    local box = create("Frame", {
        Position = UDim2.fromOffset(14, 3),
        Size = UDim2.new(1, -28, 0, boxHeight),
        BackgroundColor3 = primary and Theme.Accent or Theme.Surface3,
        BackgroundTransparency = primary and 0.12 or 0.45,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Parent = button,
    })
    corner(box, UDim.new(0, 6))
    local boxStroke = stroke(box, primary and Theme.Accent or Theme.Stroke, primary and 0.4 or 0)

    local row = create("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1,
        Parent = box,
    })
    create("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 6),
        Parent = row,
    })
    local textColor = primary and Theme.AccentDark or Theme.Text
    if opts.Icon then
        local image = create("ImageLabel", {
            Size = UDim2.fromOffset(14, 14),
            BackgroundTransparency = 1,
            ImageColor3 = primary and Theme.AccentDark or Theme.Accent,
            ScaleType = Enum.ScaleType.Fit,
            LayoutOrder = 1,
            Parent = row,
        })
        applyIcon(image, opts.Icon)
    end
    local title = label({
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        Text = opts.Name or "Button",
        TextSize = 13,
        TextColor3 = textColor,
        TextTruncate = Enum.TextTruncate.None,
        LayoutOrder = 2,
        Parent = row,
    })
    if opts.Desc then
        label({
            Position = UDim2.fromOffset(14, boxHeight + 6),
            Size = UDim2.new(1, -28, 0, 14),
            Text = opts.Desc,
            TextSize = 12,
            FontFace = Fonts.Regular,
            TextColor3 = Theme.Muted,
            Parent = button,
        })
    end

    local restBg = primary and 0.12 or 0.45
    button.MouseEnter:Connect(function()
        tween(box, { BackgroundTransparency = primary and 0 or 0.2 }, 0.12)
        tween(boxStroke, primary and { Transparency = 0 } or { Color = Theme.StrokeHover }, 0.12)
    end)
    button.MouseLeave:Connect(function()
        tween(box, { BackgroundTransparency = restBg }, 0.25)
        tween(boxStroke, primary and { Transparency = 0.4 } or { Color = Theme.Stroke }, 0.25)
    end)
    button.MouseButton1Click:Connect(function()
        ripple(box)
        safeCall(opts.Callback)
    end)

    return finishElement(tab, opts, {
        _title = title,
        _titleColor = textColor,
        _fillHost = box,
        SetText = function(_, value)
            title.Text = value
        end,
    }, button, "Button")
end

function Tab:Button(opts)
    opts = normalize(opts, { Title = "Name", Description = "Desc" })
    if (opts.Confirm or opts.HoldToConfirm) and not opts._gated then
        return Library._gateButton(self, opts)
    end
    if metricsOf(self).Compact then
        return rowButton(self, opts)
    end
    local primary = opts.Style == "Primary"
    local height = opts.Desc and CARD_HEIGHT_DESC or CARD_HEIGHT
    local button, buttonStroke = card(self, "TextButton", height, opts)
    button.ClipsDescendants = true

    if primary then
        tween(button, { BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.12 }, 0)
        tween(buttonStroke, { Color = Theme.Accent }, 0)
        buttonStroke.Transparency = 0.4
        button.MouseEnter:Connect(function()
            tween(button, { BackgroundTransparency = 0 }, 0.12)
            tween(buttonStroke, { Transparency = 0 }, 0.12)
        end)
        button.MouseLeave:Connect(function()
            tween(button, { BackgroundTransparency = 0.12 }, 0.25)
            tween(buttonStroke, { Transparency = 0.4 }, 0.25)
        end)
    else
        hoverStroke(button, buttonStroke)
    end

    local textColor = primary and Theme.AccentDark or Theme.Text
    local iconOffset = 0
    if opts.Icon then
        glowIcon(button, opts.Icon, primary and Theme.AccentDark or Theme.Accent, UDim2.new(0, 14, 0.5, 0))
        iconOffset = 26
    end
    local title = titleDesc(button, opts.Name or "Button", opts.Desc, 30)
    if iconOffset > 0 then
        for _, child in ipairs(button:GetChildren()) do
            if child:IsA("TextLabel") then
                child.Position = child.Position + UDim2.fromOffset(iconOffset, 0)
                child.Size = child.Size - UDim2.fromOffset(iconOffset, 0)
            end
        end
    end
    if primary then
        for _, child in ipairs(button:GetChildren()) do
            if child:IsA("TextLabel") then
                tween(child, { TextColor3 = textColor }, 0)
            end
        end
    end

    glowIcon(button, BUTTON_HINT_ICON, primary and Theme.AccentDark or Theme.Muted, UDim2.new(1, -30, 0.5, 0))

    button.MouseButton1Click:Connect(function()
        ripple(button)
        safeCall(opts.Callback)
    end)

    return finishElement(self, opts, {
        _title = title,
        _titleColor = textColor,
        _fillHost = button,
        SetText = function(_, value)
            title.Text = value
        end,
    }, button, "Button")
end

function Tab:Toggle(opts)
    local button, buttonStroke
    opts, button, buttonStroke = beginElement(self, opts, { Title = "Name", Description = "Desc", CurrentValue = "Default", Value = "Default" }, "TextButton", 56, "Toggle")

    local pill = create("Frame", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -14, 0.5, 0),
        Size = TOUCH and UDim2.fromOffset(44, 24) or UDim2.fromOffset(36, 20),
        BackgroundColor3 = Theme.Surface3,
        BorderSizePixel = 0,
        Parent = button,
    })
    corner(pill, UDim.new(1, 0))
    stroke(pill, Theme.Stroke)

    local knob = create("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 3, 0.5, 0),
        Size = TOUCH and UDim2.fromOffset(18, 18) or UDim2.fromOffset(14, 14),
        BackgroundColor3 = Theme.Muted,
        BorderSizePixel = 0,
        Parent = pill,
    })
    corner(knob, UDim.new(1, 0))
    local pillGlow = create("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.new(1, 24, 1, 24),
        BackgroundTransparency = 1,
        Image = Assets.Glow,
        ImageColor3 = Theme.Accent,
        ImageTransparency = 1,
        ZIndex = 0,
        Parent = pill,
    })

    local self_ = { Value = opts.Default == true }

    local function render(animate)
        local on = self_.Value
        local duration = animate and 0.25 or 0
        tween(pill, { BackgroundColor3 = on and Theme.Accent or Theme.Surface3 }, duration)
        tween(pillGlow, { ImageTransparency = on and 0.75 or 1 }, duration)
        local knobSize = TOUCH and 18 or 14
        tween(knob, {
            Position = on and UDim2.new(0, (TOUCH and 44 or 36) - 3 - knobSize, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
            BackgroundColor3 = on and Theme.AccentDark or Theme.Muted,
        }, duration, Enum.EasingStyle.Back)
        if animate then
            tween(knob, { Size = UDim2.fromOffset(knobSize + 4, knobSize - 2) }, 0.08)
            task.delay(0.08, function()
                tween(knob, { Size = UDim2.fromOffset(knobSize, knobSize) }, 0.2, Enum.EasingStyle.Back)
            end)
        end
    end

    local fromClick = false
    function self_:Set(value, silent)
        value = value == true
        if value == self_.Value then
            return
        end
        self_.Value = value
        render(true)
        if not fromClick then
            flashStroke(buttonStroke)
        end
        if not silent then
            safeCall(opts.Callback, value)
        end
    end

    function self_:Get()
        return self_.Value
    end

    render(false)
    button.MouseButton1Click:Connect(function()
        fromClick = true
        self_:Set(not self_.Value)
        fromClick = false
    end)

    local handle = finishElement(self, opts, self_, button, "Toggle")
    if self_.Value then
        safeCall(opts.Callback, true)
    end
    return handle
end

function Tab:Slider(opts)
    opts = normalize(opts, { Title = "Name", Description = "Desc", CurrentValue = "Default", Value = "Default", Increment = "Step" })
    local min = opts.Min or 0
    local max = opts.Max or 100
    local step = opts.Step or 1
    local suffix = opts.Suffix or ""
    local numbers = numberFormat(min, max, step)

    local metrics = metricsOf(self)
    local compact = metrics.Compact
    local height = metrics.Slider
    local frame, frameStroke = card(self, "Frame", height, opts)
    hoverStroke(frame, frameStroke)

    label({
        Position = UDim2.fromOffset(14, compact and 5 or 12),
        Size = UDim2.new(1, -120, 0, 18),
        Text = opts.Name or "Slider",
        TextSize = metrics.TextSize,
        Parent = frame,
    })

    local valueChip = create("Frame", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, compact and -14 or -10, 0, compact and 2 or 9),
        Size = UDim2.fromOffset(40, 24),
        BackgroundColor3 = Theme.Surface,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Parent = frame,
    })
    corner(valueChip, UDim.new(0, 6))
    local chipStroke = stroke(valueChip)
    local valueLabel = label({
        Size = UDim2.new(1, 0, 1, 0),
        TextSize = 13,
        TextColor3 = Theme.Accent,
        TextXAlignment = Enum.TextXAlignment.Center,
        TextTruncate = Enum.TextTruncate.None,
        Parent = valueChip,
    })
    local valueBox = create("TextBox", {
        Position = UDim2.fromOffset(9, 0),
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1,
        Text = "",
        TextColor3 = Theme.Text,
        TextSize = 13,
        FontFace = Fonts.Medium,
        TextXAlignment = Enum.TextXAlignment.Left,
        ClearTextOnFocus = false,
        Visible = false,
        Parent = valueChip,
    })
    create("UISizeConstraint", { MinSize = Vector2.new(14, 0), Parent = valueBox })
    local suffixLabel = label({
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        Text = suffix,
        TextSize = 13,
        TextColor3 = Theme.Accent,
        TextTruncate = Enum.TextTruncate.None,
        Visible = false,
        Parent = valueChip,
    })
    local chipButton = create("TextButton", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
        ZIndex = 2,
        Parent = valueChip,
    })
    local editing = false
    local function fitChip(instant)
        local width
        if editing then
            width = 9 + valueBox.AbsoluteSize.X / (self.Window.Scale.Scale) + suffixLabel.TextBounds.X + 9
            suffixLabel.Position = UDim2.fromOffset(9 + valueBox.AbsoluteSize.X / (self.Window.Scale.Scale), 0)
        else
            width = valueLabel.TextBounds.X + 18
        end
        width = math.max(width, 36)
        if instant then
            valueChip.Size = UDim2.fromOffset(width, 24)
        else
            tween(valueChip, { Size = UDim2.fromOffset(width, 24) }, 0.2)
        end
    end
    valueLabel:GetPropertyChangedSignal("TextBounds"):Connect(function()
        if not editing then
            fitChip(false)
        end
    end)
    valueBox:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
        if editing then
            fitChip(false)
        end
    end)

    local track = create("Frame", {
        Position = UDim2.new(0, 14, 0, height - (compact and 13 or 18)),
        Size = UDim2.new(1, -28, 0, 5),
        BackgroundColor3 = Theme.Surface3,
        BorderSizePixel = 0,
        Parent = frame,
    })
    corner(track, UDim.new(1, 0))
    local fill = create("Frame", {
        Size = UDim2.new(0, 0, 1, 0),
        BackgroundColor3 = Theme.Accent,
        BorderSizePixel = 0,
        Parent = track,
    })
    corner(fill, UDim.new(1, 0))

    local knobGlow = create("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.fromOffset(28, 28),
        BackgroundTransparency = 1,
        Image = Assets.Glow,
        ImageColor3 = Theme.Accent,
        ImageTransparency = 0.85,
        ZIndex = 2,
        Parent = track,
    })
    local knob = create("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.fromOffset(12, 12),
        BackgroundColor3 = Theme.Accent,
        BorderSizePixel = 0,
        ZIndex = 3,
        Parent = track,
    })
    corner(knob, UDim.new(1, 0))

    local hit = create("TextButton", {
        Position = UDim2.new(0, 8, 0, height - (compact and 13 or 18) - (TOUCH and 19 or 13)),
        Size = UDim2.new(1, -16, 0, TOUCH and 40 or 28),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
        ZIndex = 4,
        Parent = frame,
    })

    local self_ = { Value = math.clamp(opts.Default or min, min, max) }
    local dragging = false
    chipButton.MouseEnter:Connect(function()
        tween(chipStroke, { Color = Theme.StrokeHover }, 0.12)
    end)
    chipButton.MouseLeave:Connect(function()
        if not valueBox:IsFocused() then
            tween(chipStroke, { Color = Theme.Stroke }, 0.2)
        end
    end)
    chipButton.MouseButton1Click:Connect(function()
        editing = true
        valueBox.Text = numbers.format(self_.Value)
        valueLabel.Visible = false
        valueBox.Visible = true
        suffixLabel.Visible = suffix ~= ""
        chipButton.Visible = false
        tween(chipStroke, { Color = Theme.StrokeHover }, 0.12)
        valueBox:CaptureFocus()
        task.defer(fitChip, false)
    end)
    valueBox.FocusLost:Connect(function()
        local typed = tonumber(valueBox.Text)
        editing = false
        valueBox.Visible = false
        suffixLabel.Visible = false
        valueLabel.Visible = true
        chipButton.Visible = true
        tween(chipStroke, { Color = Theme.Stroke }, 0.2)
        if typed then
            self_:Set(typed)
        end
        fitChip(false)
    end)
    hit.MouseEnter:Connect(function()
        if not dragging then
            tween(knobGlow, { ImageTransparency = 0.78, Size = UDim2.fromOffset(34, 34) }, 0.15)
        end
    end)
    hit.MouseLeave:Connect(function()
        if not dragging then
            tween(knobGlow, { ImageTransparency = 0.85, Size = UDim2.fromOffset(28, 28) }, 0.2)
        end
    end)

    local snap = numbers.snap

    local function fraction()
        return (max - min) == 0 and 0 or (self_.Value - min) / (max - min)
    end

    local function moveTo(frac, duration, style)
        style = style or Enum.EasingStyle.Linear
        tween(fill, { Size = UDim2.new(frac, 0, 1, 0) }, duration, style)
        tween(knob, { Position = UDim2.new(frac, 0, 0.5, 0) }, duration, style)
        tween(knobGlow, { Position = UDim2.new(frac, 0, 0.5, 0) }, duration, style)
    end

    local function render(duration, style)
        moveTo(fraction(), duration, style)
        valueLabel.Text = numbers.format(self_.Value) .. suffix
    end

    local function settleTo(previousFrac)
        local target = fraction()
        local width = math.max(track.AbsoluteSize.X, 1)
        local overshoot = (target >= previousFrac and 1 or -1) * (5 / width)
        moveTo(math.clamp(target + overshoot, 0, 1), 0.22, Enum.EasingStyle.Quint)
        task.delay(0.22, function()
            if not dragging then
                moveTo(fraction(), 0.18, Enum.EasingStyle.Quint)
            end
        end)
        valueLabel.Text = numbers.format(self_.Value) .. suffix
    end

    local function bounceKnob()
        tween(knob, { Size = UDim2.fromOffset(14, 12) }, 0.08)
        tween(knobGlow, { Size = UDim2.fromOffset(32, 32), ImageTransparency = 0.78 }, 0.12)
        task.delay(0.1, function()
            tween(knob, { Size = UDim2.fromOffset(12, 12) }, 0.25, Enum.EasingStyle.Quint)
            tween(knobGlow, { Size = UDim2.fromOffset(28, 28), ImageTransparency = 0.85 }, 0.25)
        end)
    end

    function self_:Set(value, silent)
        value = snap(tonumber(value) or min)
        if value == self_.Value then
            return
        end
        local previousFrac = fraction()
        self_.Value = value
        if dragging then
            render(0.05)
        else
            settleTo(previousFrac)
            bounceKnob()
            flashStroke(frameStroke)
        end
        if not silent then
            safeCall(opts.Callback, value)
        end
    end

    function self_:Get()
        return self_.Value
    end

    local function updateFromX(x)
        local frac = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
        self_:Set(min + (max - min) * frac)
    end

    hit.InputBegan:Connect(function(input)
        if isPress(input) then
            dragging = true
            self_.Dragging = true
            tween(knob, { Size = UDim2.fromOffset(16, 16) }, 0.15, Enum.EasingStyle.Back)
            tween(knobGlow, { Size = UDim2.fromOffset(44, 44), ImageTransparency = 0.7 }, 0.15)
            updateFromX(pointerPosition().X)
        end
    end)

    self.Window:_listen("Changed", function(input)
        if dragging and isMove(input) then
            updateFromX(pointerPosition().X)
        end
    end, self_)

    self.Window:_listen("Ended", function(input)
        if dragging and isPress(input) then
            dragging = false
            self_.Dragging = false
            tween(knob, { Size = UDim2.fromOffset(12, 12) }, 0.2)
            tween(knobGlow, { Size = UDim2.fromOffset(28, 28), ImageTransparency = 0.85 }, 0.2)
            safeCall(opts.OnRelease, self_.Value)
        end
    end, self_)

    self_.Value = snap(self_.Value)
    render(0)
    task.defer(fitChip, true)
    return finishElement(self, opts, self_, frame, "Slider")
end

function Tab:Dropdown(opts)
    opts = normalize(opts, { Title = "Name", Description = "Desc", CurrentOption = "Default", Value = "Default", MultipleOptions = "Multi", Values = "Options" })
    if opts.Multi and type(opts.Default) ~= "table" and opts.Default ~= nil then
        opts.Default = { opts.Default }
    elseif not opts.Multi and type(opts.Default) == "table" then
        opts.Default = opts.Default[1]
    end
    local multi = opts.Multi == true
    local options = opts.Options or {}
    local frame, frameStroke, height
    opts, frame, frameStroke, height = beginElement(self, opts, {}, "Frame")
    local metrics = metricsOf(self)
    local compact = metrics.Compact
    local chipHeight = metrics.Chip
    local window = self.Window
    local ROW = TOUCH and 34 or 22
    local MAX_ROWS = opts.MaxRows or 6
    -- Stacked (the default in compact rows): the chip spans the whole row,
    -- with the name (if any) above it.
    local stacked = compact and opts.Stacked ~= false
    local stackTop = 2
    if stacked then
        stackTop = (opts.Name or "") ~= "" and 20 or 2
        chipHeight = TOUCH and 34 or 30
        height = stackTop + chipHeight + 4
        frame.Size = UDim2.new(1, 0, 0, height)
    end

    local header = create("TextButton", {
        Size = UDim2.new(1, 0, 0, height),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
        Parent = frame,
    })
    local titleLabel, descLabel
    if not stacked then
        titleLabel, descLabel = titleDesc(header, opts.Name or "Dropdown", opts.Desc, 180, metrics)
    elseif stackTop > 2 then
        titleLabel = label({
            Position = UDim2.fromOffset(14, 1),
            Size = UDim2.new(1, -28, 0, 16),
            Text = opts.Name,
            TextSize = metrics.TextSize,
            Parent = header,
        })
    end

    local chip = create("Frame", {
        AnchorPoint = stacked and Vector2.zero or Vector2.new(1, 0.5),
        Position = stacked and UDim2.fromOffset(14, stackTop) or UDim2.new(1, compact and -14 or -10, 0.5, 0),
        Size = UDim2.fromOffset(60, chipHeight),
        BackgroundColor3 = Theme.Background,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Parent = header,
    })
    corner(chip, UDim.new(0, 6))
    local chipStroke = stroke(chip)
    local valueLabel = label({
        Position = UDim2.fromOffset(10, 0),
        Size = UDim2.new(1, -34, 1, 0),
        TextColor3 = Theme.Muted,
        TextSize = 13,
        TextTruncate = Enum.TextTruncate.None,
        ClipsDescendants = true,
        Parent = chip,
    })
    local arrow = arrowIndicator(chip, 1, -6)
    local measure = label({
        Size = UDim2.fromOffset(0, chipHeight),
        AutomaticSize = Enum.AutomaticSize.X,
        TextSize = 13,
        Visible = false,
        Parent = chip,
    })
    local fullText = ""
    local function trimmed()
        local maxText = (stacked and frame.AbsoluteSize.X / window.Scale.Scale - 28 or compact and rowControlWidth(frame, window) or 190) - 10 - 34
        measure.Text = fullText
        if measure.TextBounds.X <= maxText then
            return fullText
        end
        local text = fullText
        while #text > 1 do
            text = text:sub(1, -2)
            measure.Text = text .. ".."
            if measure.TextBounds.X <= maxText then
                return text .. ".."
            end
        end
        return ".."
    end
    -- Multi picks that overflow the chip scroll sideways in a loop instead
    -- of truncating, so every selected value comes past.
    local marqueeText = label({
        Size = UDim2.fromScale(0, 1),
        AutomaticSize = Enum.AutomaticSize.X,
        TextSize = 13,
        TextTruncate = Enum.TextTruncate.None,
        Visible = false,
        Parent = valueLabel,
    })
    local marqueeStep, marqueeOffset, marqueeWanted = nil, 0, false
    local function updateMarquee(scroll)
        local overflowing = scroll and valueLabel.Text ~= fullText
        if not overflowing then
            if marqueeStep then
                marqueeStep:Disconnect()
                marqueeStep = nil
            end
            marqueeText.Visible = false
            valueLabel.TextTransparency = 0
            return
        end
        local gap = "     •     "
        marqueeText.Text = fullText .. gap .. fullText
        marqueeText.TextColor3 = valueLabel.TextColor3
        marqueeText.Visible = true
        valueLabel.TextTransparency = 1
        if not marqueeStep then
            marqueeOffset = 0
            marqueeStep = RunService.Heartbeat:Connect(function(deltaTime)
                if not marqueeText.Parent then
                    marqueeStep:Disconnect()
                    marqueeStep = nil
                    return
                end
                measure.Text = fullText .. gap
                local loop = measure.TextBounds.X
                marqueeOffset = (marqueeOffset + deltaTime * 28) % math.max(loop, 1)
                marqueeText.Position = UDim2.fromOffset(-marqueeOffset, 0)
                marqueeText.TextColor3 = valueLabel.TextColor3
            end)
        end
    end
    local function fitChip(instant)
        if stacked then
            chip.Size = UDim2.new(1, -28, 0, chipHeight)
            return
        end
        local width
        if compact then
            width = rowControlWidth(frame, window)
        else
            width = math.clamp(valueLabel.TextBounds.X + 10 + 34, 60, 190)
        end
        reserveRight(titleLabel, descLabel, width + (compact and 24 or 20))
        if instant then
            chip.Size = UDim2.fromOffset(width, chipHeight)
        else
            tween(chip, { Size = UDim2.fromOffset(width, chipHeight) }, 0.2)
        end
    end
    valueLabel:GetPropertyChangedSignal("TextBounds"):Connect(function()
        if not compact then
            fitChip(false)
        end
    end)
    if compact then
        -- The chip follows the row every frame; re-measuring the text waits
        -- until the width stops changing so resizing stays cheap.
        local lastWidth, pending = 0, false
        frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
            local width = frame.AbsoluteSize.X
            if width == lastWidth then
                return
            end
            lastWidth = width
            fitChip(true)
            if not pending then
                pending = true
                task.delay(0.12, function()
                    pending = false
                    valueLabel.Text = trimmed()
                    updateMarquee(marqueeWanted)
                end)
            end
        end)
    end

    -- Popup: floats over the window under the chip, with search, bulk
    -- actions for multi selection and a scrolling list of checkbox rows.
    -- The popup is a plain clipped frame that unfolds out of the chip, so text
    -- stays crisp. The shadow sits outside the clip.
    local popup = create("Frame", {
        AnchorPoint = Vector2.new(1, 0),
        Size = UDim2.fromOffset(220, 0),
        BackgroundTransparency = 1,
        Visible = false,
        ZIndex = 45,
        Parent = window.Body,
    })
    popup:SetAttribute("NoDrag", true)
    local popupShadow = create("ImageLabel", {
        Position = UDim2.fromOffset(-18, -12),
        Size = UDim2.new(1, 36, 1, 36),
        BackgroundTransparency = 1,
        Image = Assets.Shadow,
        ImageColor3 = Color3.new(0, 0, 0),
        ImageTransparency = 1,
        ScaleType = Enum.ScaleType.Slice,
        SliceCenter = Rect.new(49, 49, 450, 450),
        Parent = popup,
    })
    local panel = create("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Theme.Background,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Parent = popup,
    })
    corner(panel, UDim.new(0, 10))
    local panelStroke = stroke(panel, Theme.Stroke, 1)
    edgeHighlight(panel)
    local inner = create("Frame", {
        Size = UDim2.new(1, 0, 0, 120),
        BackgroundTransparency = 1,
        Parent = panel,
    })
    padding(inner, 8, 8, 8, 8)

    local searchHolder = create("Frame", {
        Size = UDim2.new(1, 0, 0, 32),
        BackgroundColor3 = Theme.Background,
        BorderSizePixel = 0,
        Parent = inner,
    })
    corner(searchHolder, UDim.new(0, 7))
    local searchStroke = stroke(searchHolder)
    local searchIconHolder, searchIcon = glowIcon(searchHolder, "search", Theme.Muted, UDim2.new(0, 10, 0.5, 0))
    searchIconHolder.Size = UDim2.fromOffset(14, 14)
    local searchBox = create("TextBox", {
        Position = UDim2.fromOffset(32, 0),
        Size = UDim2.new(1, -40, 1, 0),
        BackgroundTransparency = 1,
        Text = "",
        PlaceholderText = opts.SearchPlaceholder or "Search",
        PlaceholderColor3 = Theme.Muted,
        TextColor3 = Theme.Text,
        TextSize = 13,
        FontFace = Fonts.Regular,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ClearTextOnFocus = false,
        Parent = searchHolder,
    })
    searchBox.Focused:Connect(function()
        tween(searchStroke, { Color = Theme.StrokeHover }, 0.15)
        tween(searchIcon, { ImageColor3 = Theme.Accent }, 0.15)
    end)
    searchBox.FocusLost:Connect(function()
        tween(searchStroke, { Color = Theme.Stroke }, 0.2)
        tween(searchIcon, { ImageColor3 = Theme.Muted }, 0.2)
    end)

    local actions = create("Frame", {
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundTransparency = 1,
        Visible = multi,
        Parent = inner,
    })
    local function actionButton(text, position)
        local button = create("TextButton", {
            Position = position,
            Size = UDim2.new(0.5, -3, 1, 0),
            BackgroundColor3 = Theme.Surface3,
            BackgroundTransparency = 0.35,
            BorderSizePixel = 0,
            Text = "",
            AutoButtonColor = false,
            ClipsDescendants = true,
            Parent = actions,
        })
        corner(button, UDim.new(0, 6))
        local buttonStroke = stroke(button)
        label({
            Size = UDim2.fromScale(1, 1),
            Text = text,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Center,
            Parent = button,
        })
        button.MouseEnter:Connect(function()
            tween(button, { BackgroundTransparency = 0.05 }, 0.15)
            tween(buttonStroke, { Color = Theme.StrokeHover }, 0.15)
        end)
        button.MouseLeave:Connect(function()
            tween(button, { BackgroundTransparency = 0.35 }, 0.25)
            tween(buttonStroke, { Color = Theme.Stroke }, 0.25)
        end)
        button.MouseButton1Click:Connect(function()
            ripple(button)
        end)
        return button
    end
    local selectAll = actionButton(opts.SelectAllText or "Select all", UDim2.fromOffset(0, 0))
    local clearAll = actionButton(opts.ClearAllText or "Clear all", UDim2.new(0.5, 3, 0, 0))

    local list = create("ScrollingFrame", {
        Size = UDim2.new(1, 0, 0, 100),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = Theme.Accent,
        ScrollBarImageTransparency = 0,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        -- Sized by hand: AutomaticCanvasSize under the window's UIScale
        -- sometimes leaves the canvas short, so the list would not scroll.
        CanvasSize = UDim2.new(),
        Parent = inner,
    })
    local noResults = label({
        Size = UDim2.new(1, 0, 0, ROW),
        Text = opts.NoResultsText or "No results",
        TextSize = 13,
        FontFace = Fonts.Regular,
        TextColor3 = Theme.Muted,
        TextXAlignment = Enum.TextXAlignment.Center,
        LayoutOrder = 0,
        Visible = false,
        Parent = list,
    })

    local self_ = { Open = false }
    local selected = {}
    local filter = ""
    -- The list is virtual: only the rows in view exist, and they are reused
    -- as it scrolls, so thousands of options cost the same as a handful.
    local pool = {}
    local shown = {}
    local lowerKeys = {}
    local STEP = ROW + 2

    -- CanvasPosition is in screen pixels while rows are laid out in unscaled
    -- units, so under a UIScale the visible slice has to be scaled back.
    local function canvasScale()
        local logical = list.CanvasSize.Y.Offset
        return logical > 0 and list.AbsoluteCanvasSize.Y / logical or 1
    end

    local function lowerOf(option)
        local key = lowerKeys[option]
        if key == nil then
            key = string.lower(tostring(option))
            lowerKeys[option] = key
        end
        return key
    end

    local function matches(option)
        return filter == "" or string.find(lowerOf(option), filter, 1, true) ~= nil
    end

    -- Option labels are rich text, so the part matching the search can light up.
    local function escapeRich(text)
        return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
    end
    local function optionText(option)
        local text = tostring(option)
        local at = filter ~= "" and string.find(string.lower(text), filter, 1, true)
        if not at then
            return escapeRich(text)
        end
        local stop = at + #filter - 1
        return escapeRich(text:sub(1, at - 1))
            .. '<font color="#' .. Theme.Accent:ToHex() .. '"><b>' .. escapeRich(text:sub(at, stop)) .. "</b></font>"
            .. escapeRich(text:sub(stop + 1))
    end

    if multi then
        for _, value in ipairs(opts.Default or {}) do
            selected[value] = true
        end
    elseif opts.Default ~= nil then
        selected[opts.Default] = true
    end

    local function currentValue()
        if multi then
            local picked = {}
            for _, option in ipairs(options) do
                if selected[option] then
                    table.insert(picked, option)
                end
            end
            return picked
        end
        for _, option in ipairs(options) do
            if selected[option] then
                return option
            end
        end
        return nil
    end

    -- Rows are plain text: the pick reads in the accent, hovering lifts any row.
    local function restRow(entry, duration)
        local on, hover = entry.On == true, entry.Hover == true
        tween(entry.Frame, { BackgroundTransparency = hover and 0.6 or 1 }, duration)
        tween(entry.Label, { TextColor3 = on and Theme.Accent or Theme.Text }, duration)
    end

    local function paintOption(button, animate)
        local on = selected[button.Option] == true
        if button.On == on and animate then
            return
        end
        button.On = on
        local duration = animate and 0.18 or 0
        restRow(button, duration)
        if multi then
            tween(button.Box, { BackgroundColor3 = on and Theme.Accent or Theme.Surface2 }, duration)
            tween(button.BoxStroke, { Color = on and Theme.Accent or Theme.Stroke }, duration)
        else
            tween(button.Bar, {
                BackgroundTransparency = on and 0 or 1,
                Size = UDim2.fromOffset(3, on and ROW - 10 or 4),
            }, animate and 0.3 or 0, Enum.EasingStyle.Quint)
        end
        tween(button.Check, { ImageTransparency = on and 0 or 1 }, duration)
        if animate and on then
            button.CheckScale.Scale = 0.5
            tween(button.CheckScale, { Scale = 1 }, 0.3, Enum.EasingStyle.Back)
        else
            button.CheckScale.Scale = 1
        end
    end

    local function renderValue(animate)
        local value = currentValue()
        if #options == 0 then
            fullText = opts.EmptyText or "None"
        elseif multi then
            local names = {}
            for index, item in ipairs(value) do
                names[index] = tostring(item)
            end
            fullText = #value > 0 and table.concat(names, ", ") or (opts.NoneText or "None")
        else
            fullText = value ~= nil and tostring(value) or (opts.NoneText or "None")
        end
        valueLabel.Text = trimmed()
        marqueeWanted = multi and #options > 0 and #value > 1
        updateMarquee(marqueeWanted)
        -- A picked value reads in full colour; "None" stays muted.
        local picked = #options > 0 and (if multi then #value > 0 else value ~= nil)
        tween(valueLabel, { TextColor3 = picked and Theme.Text or Theme.Muted }, animate and 0.15 or 0)
        for _, button in ipairs(pool) do
            if button.Option ~= nil then
                paintOption(button, animate)
            end
        end
    end

    local renderRows

    local function visibleCount()
        return #shown
    end

    local searchShown = true
    local targetSize = Vector2.new(220, 120)
    local opened = false
    local function layoutPopup(instant)
        searchShown = opts.Searchable ~= false and #options > (opts.SearchAfter or 0)
        searchHolder.Visible = searchShown
        local top = 0
        if searchShown then
            top += 38
        end
        actions.Position = UDim2.fromOffset(0, top)
        if multi and #options > 0 then
            actions.Visible = true
            top += 34
        else
            actions.Visible = false
        end
        local count = visibleCount()
        noResults.Visible = count == 0
        local rows = math.clamp(count, 1, MAX_ROWS)
        local listHeight = rows * ROW + (rows - 1) * 2
        list.CanvasSize = UDim2.fromOffset(0, math.max(count, 1) * (ROW + 2) - 2)
        local scale = window.Scale.Scale
        -- Shrink the list to whichever side of the chip has more room, so the
        -- popup never runs off a short window (phones in landscape).
        local host = window:_popupHost(frame)
        local bodyHeight = host.AbsoluteSize.Y / scale
        local chipTop = (chip.AbsolutePosition.Y - host.AbsolutePosition.Y) / scale
        local room = math.max(bodyHeight - (chipTop + chip.AbsoluteSize.Y / scale) - 14, chipTop - 14) - top - 16
        if room >= ROW then
            listHeight = math.min(listHeight, room)
        end
        list.Position = UDim2.fromOffset(0, top)
        list.Size = UDim2.new(1, 0, 0, listHeight)
        renderRows()
        local width = math.max(math.floor(chip.AbsoluteSize.X / scale), opts.PopupWidth or 210)
        local bodyWidth = host.AbsoluteSize.X / scale
        width = math.min(width, math.max(bodyWidth - 16, 120))
        targetSize = Vector2.new(width, top + listHeight + 16)
        inner.Size = UDim2.new(1, 0, 0, targetSize.Y)
        if not opened then
            return
        end
        if instant then
            popup.Size = UDim2.fromOffset(targetSize.X, targetSize.Y)
        else
            tween(popup, { Size = UDim2.fromOffset(targetSize.X, targetSize.Y) }, 0.22, Enum.EasingStyle.Quint)
        end
    end

    local function applyFilter()
        if filter == "" then
            shown = options
        else
            shown = {}
            for _, option in ipairs(options) do
                if matches(option) then
                    table.insert(shown, option)
                end
            end
        end
        renderRows()
    end

    local scroller = nil
    local function place()
        local body = window:_popupHost(frame)
        local scale = window.Scale.Scale
        if scroller then
            local centre = chip.AbsolutePosition + chip.AbsoluteSize / 2
            if not pointInside(centre, scroller) then
                self_:SetOpen(false)
                return
            end
        end
        local bodySize = body.AbsoluteSize / scale
        local chipPosition = (chip.AbsolutePosition - body.AbsolutePosition) / scale
        local chipSize = chip.AbsoluteSize / scale
        local right = math.clamp(chipPosition.X + chipSize.X, targetSize.X + 8, math.max(bodySize.X - 8, targetSize.X + 8))
        local below = chipPosition.Y + chipSize.Y + 2
        -- Opening upward pins the content to the bottom edge so it unfolds from the chip.
        if below + targetSize.Y > bodySize.Y - 8 and chipPosition.Y - 2 - targetSize.Y >= 8 then
            popup.AnchorPoint = Vector2.new(1, 1)
            popup.Position = UDim2.fromOffset(right, chipPosition.Y - 2)
            inner.AnchorPoint = Vector2.new(0, 1)
            inner.Position = UDim2.fromScale(0, 1)
        else
            popup.AnchorPoint = Vector2.new(1, 0)
            popup.Position = UDim2.fromOffset(right, below)
            inner.AnchorPoint = Vector2.zero
            inner.Position = UDim2.fromScale(0, 0)
        end
    end

    local stopFollowing = nil
    local closeGeneration = 0
    -- The page behind stops scrolling while the popup is open, so wheel and
    -- swipe input always reach the list instead of dragging the page away.
    local lockedScroller = nil
    local function unlockScroller()
        if lockedScroller then
            lockedScroller.ScrollingEnabled = true
            lockedScroller = nil
        end
    end
    local function scrollToSelected()
        list.CanvasPosition = Vector2.zero
        if multi then
            return
        end
        local value = currentValue()
        if value == nil then
            return
        end
        local index = table.find(shown, value)
        if index then
            list.CanvasPosition = Vector2.new(0, math.max(0, (index - 2) * STEP) * canvasScale())
        end
    end
    local function setOpen(open)
        if open == self_.Open then
            return
        end
        self_.Open = open
        arrow:Set(open)
        tween(chipStroke, { Color = open and Theme.Accent or Theme.Stroke, Transparency = open and 0.35 or 0 }, 0.2)
        tween(chip, { BackgroundColor3 = open and Theme.Surface or Theme.Background }, 0.2)
        closeGeneration += 1
        if open then
            if window._closePopup and window._closePopup ~= self_._close then
                window._closePopup()
            end
            window._closePopup = self_._close
            scroller = frame:FindFirstAncestorWhichIsA("ScrollingFrame")
            if scroller and scroller.ScrollingEnabled then
                lockedScroller = scroller
                scroller.ScrollingEnabled = false
            end
            -- Drawn over a floating panel when the dropdown lives in one.
            popup.Parent = window:_popupHost(frame)
            filter = ""
            searchBox.Text = ""
            searchBox.PlaceholderText = opts.SearchPlaceholder or (#options > 6 and ("Search " .. #options .. " options") or "Search")
            applyFilter()
            layoutPopup(true)
            renderValue(false)
            scrollToSelected()
            opened = true
            popup.Size = UDim2.fromOffset(targetSize.X, 0)
            place()
            popup.Visible = true
            tween(popup, { Size = UDim2.fromOffset(targetSize.X, targetSize.Y) }, 0.3, Enum.EasingStyle.Quint)
            tween(panelStroke, { Transparency = 0 }, 0.12)
            tween(popupShadow, { ImageTransparency = 0.4 }, 0.3)
            if not stopFollowing then
                stopFollowing = window:_listen("Render", place)
            end
        else
            if window._closePopup == self_._close then
                window._closePopup = nil
            end
            unlockScroller()
            if searchBox:IsFocused() then
                searchBox:ReleaseFocus()
            end
            opened = false
            tween(popup, { Size = UDim2.fromOffset(targetSize.X, 0) }, 0.2, Enum.EasingStyle.Quint)
            tween(popupShadow, { ImageTransparency = 1 }, 0.16)
            local generation = closeGeneration
            task.delay(0.14, function()
                if closeGeneration == generation and not self_.Open then
                    tween(panelStroke, { Transparency = 1 }, 0.06)
                end
            end)
            task.delay(0.21, function()
                if closeGeneration == generation and not self_.Open then
                    popup.Visible = false
                    if stopFollowing then
                        stopFollowing()
                        stopFollowing = nil
                    end
                end
            end)
        end
    end
    self_._close = function()
        setOpen(false)
    end

    local function commit()
        renderValue(true)
        safeCall(opts.Callback, currentValue())
    end

    local function newEntry()
        local row = create("TextButton", {
            Size = UDim2.new(1, -6, 0, ROW),
            BackgroundColor3 = Theme.Surface3,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Text = "",
            AutoButtonColor = false,
            Visible = false,
            Parent = list,
        })
        corner(row, UDim.new(0, 7))
        -- Multi selection ticks a checkbox on the left. A single pick
        -- gets an accent bar on the left edge.
        local box, boxStroke, bar, check
        if multi then
            box = create("Frame", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 8, 0.5, 0),
                Size = UDim2.fromOffset(18, 18),
                BackgroundColor3 = Theme.Surface2,
                BorderSizePixel = 0,
                Parent = row,
            })
            corner(box, UDim.new(0, 5))
            boxStroke = stroke(box, Theme.Stroke)
            check = create("ImageLabel", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.fromOffset(12, 12),
                BackgroundTransparency = 1,
                ImageColor3 = Theme.AccentDark,
                ImageTransparency = 1,
                ScaleType = Enum.ScaleType.Fit,
                Parent = box,
            })
        else
            bar = create("Frame", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 2, 0.5, 0),
                Size = UDim2.fromOffset(3, 4),
                BackgroundColor3 = Theme.Accent,
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                Parent = row,
            })
            corner(bar, UDim.new(1, 0))
            check = create("ImageLabel", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -10, 0.5, 0),
                Size = UDim2.fromOffset(14, 14),
                BackgroundTransparency = 1,
                ImageColor3 = Theme.Accent,
                ImageTransparency = 1,
                ScaleType = Enum.ScaleType.Fit,
                Visible = false,
                Parent = row,
            })
        end
        applyIcon(check, "check")
        local checkScale = create("UIScale", { Parent = check })
        local text_ = label({
            Position = UDim2.fromOffset(multi and 36 or 14, 0),
            Size = UDim2.new(1, multi and -44 or -46, 1, 0),
            Text = "",
            TextSize = 13,
            TextColor3 = Theme.Text,
            RichText = true,
            Parent = row,
        })
        local entry = { Option = nil, Frame = row, Box = box, BoxStroke = boxStroke, Bar = bar, Check = check, CheckScale = checkScale, Label = text_, On = nil, Hover = false }
        local isTap = tapGuard(row, function()
            return list
        end)
        row.MouseEnter:Connect(function()
            -- Touch fires enter without a matching leave; skip the hover.
            if usingTouch() then
                return
            end
            entry.Hover = true
            restRow(entry, 0.15)
            if boxStroke and not selected[entry.Option] then
                tween(boxStroke, { Color = Theme.StrokeHover }, 0.15)
            end
        end)
        row.MouseLeave:Connect(function()
            entry.Hover = false
            restRow(entry, 0.25)
            if boxStroke and not selected[entry.Option] then
                tween(boxStroke, { Color = Theme.Stroke }, 0.25)
            end
        end)
        row.MouseButton1Click:Connect(function()
            local option = entry.Option
            if option == nil or not isTap() then
                return
            end
            if selected[option] then
                if not multi and opts.AllowNone == false then
                    setOpen(false)
                    return
                end
                selected[option] = nil
            else
                if not multi then
                    selected = {}
                end
                selected[option] = true
            end
            commit()
            if not multi then
                setOpen(false)
            end
        end)
        return entry
    end

    -- Binds the pool to the rows in view: row i of the filtered list sits at
    -- (i - 1) * STEP in the canvas.
    renderRows = function()
        if not self_.Open then
            return
        end
        -- Each index keeps the same pool slot while it stays in view (slot =
        -- index mod count), so scrolling only rebinds rows entering the edge
        -- instead of reshuffling every row each step.
        local first = math.max(math.floor(list.CanvasPosition.Y / canvasScale() / STEP), 1)
        local count = math.ceil(list.Size.Y.Offset / STEP) + 3
        for slot = 1, math.max(count, #pool) do
            local index = slot <= count and first + (slot - first) % count or 0
            local option = slot <= count and shown[index] or nil
            local entry = pool[slot]
            if option == nil then
                if entry then
                    entry.Frame.Visible = false
                    entry.Option = nil
                end
            else
                if not entry then
                    entry = newEntry()
                    pool[slot] = entry
                end
                entry.Frame.Position = UDim2.fromOffset(0, (index - 1) * STEP)
                local text = optionText(option)
                local fresh = entry.Option ~= option
                if fresh or entry.Text ~= text then
                    entry.Text = text
                    entry.Label.Text = text
                end
                if fresh then
                    entry.Option = option
                    entry.On = nil
                    paintOption(entry, false)
                end
                entry.Frame.Visible = true
            end
        end
    end
    list:GetPropertyChangedSignal("CanvasPosition"):Connect(renderRows)

    local function buildOptions()
        table.clear(lowerKeys)
        for _, entry in ipairs(pool) do
            entry.Option = nil
        end
        applyFilter()
        if self_.Open then
            layoutPopup(false)
        end
    end

    selectAll.MouseButton1Click:Connect(function()
        for _, option in ipairs(shown) do
            selected[option] = true
        end
        commit()
    end)
    clearAll.MouseButton1Click:Connect(function()
        selected = {}
        commit()
    end)

    function self_:Set(value, silent)
        selected = {}
        if multi then
            for _, item in ipairs(type(value) == "table" and value or { value }) do
                selected[item] = true
            end
        elseif value ~= nil then
            selected[value] = true
        end
        renderValue(self_.Open)
        flashStroke(frameStroke)
        if not silent then
            safeCall(opts.Callback, currentValue())
        end
    end

    function self_:Get()
        return currentValue()
    end

    local function sameValue(a, b)
        if type(a) ~= "table" or type(b) ~= "table" then
            return a == b
        end
        if #a ~= #b then
            return false
        end
        for index, item in ipairs(a) do
            if b[index] ~= item then
                return false
            end
        end
        return true
    end

    -- A kept pick only counts once its option exists, so a list filled in after a
    -- config load changes the value; the callback runs so scripts see it.
    function self_:Refresh(newOptions, keepSelection, silent)
        local before = currentValue()
        options = newOptions or {}
        if not keepSelection then
            selected = {}
        end
        buildOptions()
        renderValue(false)
        if not silent and not sameValue(before, currentValue()) then
            safeCall(opts.Callback, currentValue())
        end
    end

    -- SetOptions(list, { KeepSelection = true, Silent = false }): replace the
    -- options. Picks are kept by default; a boolean works as KeepSelection.
    function self_:SetOptions(newOptions, settings)
        local keep, silent = true, false
        if type(settings) == "boolean" then
            keep = settings
        elseif type(settings) == "table" then
            local wanted = settings.KeepSelection
            if wanted == nil then
                wanted = settings.keepSelection
            end
            if wanted ~= nil then
                keep = wanted ~= false
            end
            silent = settings.Silent == true or settings.silent == true
        end
        self_:Refresh(newOptions, keep, silent)
    end

    function self_:GetOptions()
        return table.clone(options)
    end

    -- Every pick, including ones whose option isn't in the list right now, so
    -- saving never drops them.
    function self_:_saveValue()
        local picked = currentValue()
        if multi then
            local seen = {}
            for _, item in ipairs(picked) do
                seen[item] = true
            end
            for item in pairs(selected) do
                if not seen[item] then
                    table.insert(picked, item)
                end
            end
            return picked
        end
        if picked == nil then
            picked = next(selected)
        end
        return picked
    end

    function self_:SetOpen(open)
        setOpen(open == true)
    end

    local headerTap = tapGuard(header, function()
        return frame:FindFirstAncestorWhichIsA("ScrollingFrame")
    end)
    header.MouseButton1Click:Connect(function()
        if headerTap() then
            setOpen(not self_.Open)
        end
    end)
    -- The chip answers the pointer before it is opened.
    header.MouseEnter:Connect(function()
        if not self_.Open and not usingTouch() then
            tween(chipStroke, { Color = Theme.StrokeHover }, 0.15)
            tween(chip, { BackgroundColor3 = Theme.Surface }, 0.15)
        end
    end)
    header.MouseLeave:Connect(function()
        if not self_.Open then
            tween(chipStroke, { Color = Theme.Stroke }, 0.25)
            tween(chip, { BackgroundColor3 = Theme.Background }, 0.25)
        end
    end)
    searchBox:GetPropertyChangedSignal("Text"):Connect(function()
        filter = string.lower(searchBox.Text)
        list.CanvasPosition = Vector2.zero
        applyFilter()
        if self_.Open then
            layoutPopup(false)
        end
    end)
    self_._listeners = {
        function()
            setOpen(false)
            unlockScroller()
            if stopFollowing then
                stopFollowing()
                stopFollowing = nil
            end
            popup:Destroy()
        end,
    }
    window:_listen("Began", function(input)
        if not self_.Open then
            return
        end
        if input.KeyCode == Enum.KeyCode.Escape then
            setOpen(false)
        elseif isPress(input) then
            local point = pointerPosition()
            if not pointInside(point, popup) and not pointInside(point, header) then
                setOpen(false)
            end
        end
    end, self_)

    buildOptions()
    renderValue(false)
    task.defer(fitChip, true)
    return finishElement(self, opts, self_, frame, "Dropdown")
end

Library._amountSuffixes = { k = 1e3, m = 1e6, b = 1e9, t = 1e12, qa = 1e15, qi = 1e18 }

function Library._parseAmount(text)
    text = string.lower(tostring(text)):gsub("[%s,_%$]", "")
    text = text:gsub("kg$", ""):gsub("/s$", "")
    local number = tonumber(text)
    if number then
        return number
    end
    local digits, suffix = text:match("^(.-)(%a+)$")
    local scale = suffix and Library._amountSuffixes[suffix]
    number = digits and tonumber(digits)
    if number and scale then
        return number * scale
    end
    return nil
end

function Tab:Input(opts)
    local frame, frameStroke, _, titleLabel, descLabel
    opts, frame, frameStroke, _, titleLabel, descLabel = beginElement(self, opts, { Title = "Name", Description = "Desc", PlaceholderText = "Placeholder", CurrentValue = "Default", Value = "Default" }, "Frame", 160, "Input")
    local compact = metricsOf(self).Compact
    local boxHeight = compact and metricsOf(self).Chip + 2 or 30

    local boxHolder = create("Frame", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, compact and -14 or -10, 0.5, 0),
        Size = UDim2.fromOffset(170, boxHeight),
        BackgroundColor3 = Theme.Surface,
        BorderSizePixel = 0,
        Parent = frame,
    })
    corner(boxHolder, UDim.new(0, 6))
    local boxStroke = stroke(boxHolder)

    local boxIcon = opts.Icon
    if boxIcon then
        glowIcon(boxHolder, boxIcon, Theme.Muted, UDim2.new(0, 8, 0.5, 0))
    end
    local box = create("TextBox", {
        Position = UDim2.fromOffset(boxIcon and 30 or 8, 0),
        Size = UDim2.new(1, boxIcon and -38 or -16, 1, 0),
        BackgroundTransparency = 1,
        Text = opts.Default or "",
        PlaceholderText = opts.Placeholder or "",
        PlaceholderColor3 = Theme.Muted,
        TextColor3 = Theme.Text,
        TextSize = compact and 13 or 14,
        FontFace = Fonts.Regular,
        TextXAlignment = Enum.TextXAlignment.Left,
        ClearTextOnFocus = false,
        TextTruncate = Enum.TextTruncate.None,
        ClipsDescendants = true,
        Parent = boxHolder,
    })
    boxHolder.ClipsDescendants = true

    local lastText = box.Text
    local value = opts.Numeric and Library._parseAmount(lastText) or nil
    if opts.Numeric and not value then
        lastText = ""
    end
    local focused = false
    local textInset = (boxIcon and 30 or 8) + 8
    local function fitBox(instant)
        local width
        if compact then
            width = rowControlWidth(frame, self.Window)
        else
            local cardWidth = frame.AbsoluteSize.X / self.Window.Scale.Scale
            local maxWidth = math.clamp(cardWidth - 14 - 110 - 20, 100, 200)
            local measured = box.TextBounds.X
            if #box.Text == 0 then
                measured = math.min(box.TextBounds.X, 90)
            end
            width = math.clamp(measured + textInset + 12, 90, maxWidth) + (focused and 8 or 0)
            width = math.min(width, maxWidth + 8)
        end
        reserveRight(titleLabel, descLabel, width + (compact and 24 or 20))
        if instant then
            boxHolder.Size = UDim2.fromOffset(width, boxHeight)
        else
            tween(boxHolder, { Size = UDim2.fromOffset(width, boxHeight) }, 0.18)
        end
    end
    local lastWidth = 0
    frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
        if frame.AbsoluteSize.X ~= lastWidth then
            lastWidth = frame.AbsoluteSize.X
            fitBox(true)
        end
    end)
    box:GetPropertyChangedSignal("Text"):Connect(function()
        fitBox(false)
    end)
    box:GetPropertyChangedSignal("TextBounds"):Connect(function()
        fitBox(false)
    end)
    task.defer(fitBox, true)

    box.Focused:Connect(function()
        focused = true
        tween(boxStroke, { Color = Theme.StrokeHover }, 0.15)
        fitBox(false)
    end)
    box.FocusLost:Connect(function(enterPressed)
        focused = false
        tween(boxStroke, { Color = Theme.Stroke }, 0.15)
        fitBox(false)
        if opts.Numeric then
            local number = Library._parseAmount(box.Text)
            if not number then
                box.Text = lastText
                return
            end
            lastText, value = box.Text, number
            safeCall(opts.Callback, number, enterPressed)
            return
        end
        safeCall(opts.Callback, box.Text, enterPressed)
    end)

    return finishElement(self, opts, {
        Set = function(_, newValue, silent)
            local before = box.Text
            box.Text = tostring(newValue == nil and "" or newValue)
            if opts.Numeric then
                local number = Library._parseAmount(box.Text)
                if number then
                    lastText, value = box.Text, number
                else
                    box.Text = lastText
                    return
                end
            end
            flashStroke(frameStroke)
            -- Configs load through here, so the script hears the loaded text.
            if not silent and box.Text ~= before then
                safeCall(opts.Callback, opts.Numeric and value or box.Text, false)
            end
        end,
        Get = function()
            if opts.Numeric then
                return value
            end
            return box.Text
        end,
        _saveValue = opts.Numeric and function()
            return lastText
        end or nil,
    }, frame, "Input")
end

function Tab:Keybind(opts)
    local frame, frameStroke, _, titleLabel, descLabel
    opts, frame, frameStroke, _, titleLabel, descLabel = beginElement(self, opts, { Title = "Name", Description = "Desc", CurrentKeybind = "Default", Value = "Default" }, "Frame", 110, "Keybind")
    if type(opts.Default) == "string" then
        opts.Default = Enum.KeyCode[opts.Default]
    end
    local compact = metricsOf(self).Compact
    local chipHeight = metricsOf(self).Chip

    local chip = create("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, compact and -14 or -10, 0.5, 0),
        Size = UDim2.fromOffset(44, chipHeight),
        BackgroundColor3 = Theme.Surface,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
        ClipsDescendants = true,
        Parent = frame,
    })
    corner(chip, UDim.new(0, 6))
    local chipStroke = stroke(chip)
    local chipLabel = label({
        Size = UDim2.new(1, 0, 1, 0),
        TextSize = 13,
        TextColor3 = Theme.Muted,
        TextXAlignment = Enum.TextXAlignment.Center,
        TextTruncate = Enum.TextTruncate.None,
        Parent = chip,
    })

    local self_ = { Value = opts.Default, Listening = false }

    local function fitChip(instant)
        local width = math.max(chipLabel.TextBounds.X + 20, TOUCH and 44 or 36)
        reserveRight(titleLabel, descLabel, width + (compact and 24 or 20))
        if instant then
            chip.Size = UDim2.fromOffset(width, chipHeight)
        else
            tween(chip, { Size = UDim2.fromOffset(width, chipHeight) }, 0.2)
        end
    end
    chipLabel:GetPropertyChangedSignal("TextBounds"):Connect(function()
        fitChip(false)
    end)

    local function render()
        chipLabel.Text = self_.Listening and "..." or keyName(self_.Value)
        tween(chipStroke, { Color = self_.Listening and Theme.StrokeHover or Theme.Stroke }, 0.15)
        tween(chipLabel, { TextColor3 = self_.Listening and Theme.Accent or Theme.Muted }, 0.15)
    end

    function self_:Set(keyCode, silent)
        local wasListening = self_.Listening
        self_.Value = keyCode
        self_.Listening = false
        render()
        if not wasListening then
            flashStroke(frameStroke)
        end
        if not silent then
            safeCall(opts.OnChanged, keyCode)
        end
    end

    chip.MouseButton1Click:Connect(function()
        self_.Listening = not self_.Listening
        render()
    end)

    self.Window:_listen("Began", function(input, gameProcessed)
        if input.UserInputType ~= Enum.UserInputType.Keyboard then
            return
        end
        if self_.Listening then
            self.Window._consumedKey = input.KeyCode
            self.Window._consumedAt = os.clock()
            if input.KeyCode == Enum.KeyCode.Escape then
                self_.Listening = false
                render()
            else
                self_:Set(input.KeyCode)
            end
            return
        end
        if not gameProcessed and self_.Value ~= nil and input.KeyCode == self_.Value then
            safeCall(opts.Callback, input.KeyCode)
        end
    end, self_)

    render()
    task.defer(fitChip, true)
    function self_:Get()
        return self_.Value
    end
    self_._onHide = function()
        if self_.Listening then
            self_.Listening = false
            render()
        end
    end
    return finishElement(self, opts, self_, frame, "Keybind")
end

function Tab:ColorPicker(opts)
    local PANEL_HEIGHT = 194
    local frame, frameStroke, height
    opts, frame, frameStroke, height = beginElement(self, opts, { Title = "Name", Description = "Desc", Color = "Default", CurrentValue = "Default", Value = "Default" }, "Frame")
    frame.ClipsDescendants = true
    local metrics = metricsOf(self)
    local compact = metrics.Compact

    local header = create("TextButton", {
        Size = UDim2.new(1, 0, 0, height),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
        Parent = frame,
    })
    titleDesc(header, opts.Name or "Color", opts.Desc, 140, metrics)

    -- Closed, the row shows the hex code beside a rounded swatch.
    local swatch = create("Frame", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, compact and -38 or -34, 0.5, 0),
        Size = UDim2.fromOffset(22, 22),
        BorderSizePixel = 0,
        Parent = header,
    })
    corner(swatch, UDim.new(0, 6))
    stroke(swatch, Theme.Stroke)
    local swatchHex = label({
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, compact and -68 or -64, 0.5, 0),
        Size = UDim2.fromOffset(64, 16),
        TextSize = 12,
        FontFace = Fonts.Regular,
        TextColor3 = Theme.Muted,
        TextXAlignment = Enum.TextXAlignment.Right,
        Parent = header,
    })
    local arrow = arrowIndicator(header, 1, compact and -14 or -12)

    local panel = create("Frame", {
        Position = UDim2.fromOffset(14, height + 2),
        Size = UDim2.new(1, -28, 0, PANEL_HEIGHT - 12),
        BackgroundTransparency = 1,
        Visible = false,
        Parent = frame,
    })

    -- Saturation runs left to right, brightness top to bottom.
    local svBox = create("TextButton", {
        Size = UDim2.new(1, 0, 0, 118),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
        Parent = panel,
    })
    corner(svBox, UDim.new(0, 8))
    stroke(svBox, Theme.Stroke)
    local svHueGradient = create("UIGradient", {
        Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(1, 0, 0)),
        Parent = svBox,
    })
    local svDark = create("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Color3.new(0, 0, 0),
        BorderSizePixel = 0,
        Parent = svBox,
    })
    corner(svDark, UDim.new(0, 8))
    create("UIGradient", {
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1),
            NumberSequenceKeypoint.new(1, 0),
        }),
        Rotation = 90,
        Parent = svDark,
    })

    -- Both handles are a white ring filled with the colour under them, with a
    -- faint dark edge so they read on light and dark spots alike.
    local function knob(parent, size)
        local ring = create("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Size = UDim2.fromOffset(size, size),
            BackgroundColor3 = Color3.new(1, 1, 1),
            BorderSizePixel = 0,
            ZIndex = 3,
            Parent = parent,
        })
        corner(ring, UDim.new(1, 0))
        stroke(ring, Color3.new(0, 0, 0), 0.7)
        local fill = create("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.new(1, -4, 1, -4),
            BorderSizePixel = 0,
            ZIndex = 3,
            Parent = ring,
        })
        corner(fill, UDim.new(1, 0))
        return ring, fill
    end
    local svCursor, svFill = knob(svBox, 14)

    -- Hue is a slim horizontal track under the square.
    local hueBar = create("TextButton", {
        Position = UDim2.fromOffset(0, 132),
        Size = UDim2.new(1, 0, 0, 10),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
        Parent = panel,
    })
    corner(hueBar, UDim.new(1, 0))
    create("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 0)),
            ColorSequenceKeypoint.new(1 / 6, Color3.fromRGB(255, 255, 0)),
            ColorSequenceKeypoint.new(2 / 6, Color3.fromRGB(0, 255, 0)),
            ColorSequenceKeypoint.new(3 / 6, Color3.fromRGB(0, 255, 255)),
            ColorSequenceKeypoint.new(4 / 6, Color3.fromRGB(0, 0, 255)),
            ColorSequenceKeypoint.new(5 / 6, Color3.fromRGB(255, 0, 255)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 0, 0)),
        }),
        Parent = hueBar,
    })
    local hueCursor, hueFill = knob(hueBar, 16)
    hueCursor.Position = UDim2.fromScale(0, 0.5)

    -- Bottom row: a preview chip and hex field on the left, RGB on the right.
    local hexHolder = create("Frame", {
        Position = UDim2.fromOffset(0, 154),
        Size = UDim2.fromOffset(compact and 110 or 124, 28),
        BackgroundColor3 = Theme.Surface,
        BorderSizePixel = 0,
        Parent = panel,
    })
    corner(hexHolder, UDim.new(0, 7))
    local hexStroke = stroke(hexHolder)
    local preview = create("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 6, 0.5, 0),
        Size = UDim2.fromOffset(16, 16),
        BorderSizePixel = 0,
        Parent = hexHolder,
    })
    corner(preview, UDim.new(0, 4))
    stroke(preview, Theme.Stroke)
    local hexBox = create("TextBox", {
        Position = UDim2.fromOffset(30, 0),
        Size = UDim2.new(1, -38, 1, 0),
        BackgroundTransparency = 1,
        Text = "",
        TextTruncate = Enum.TextTruncate.None,
        ClipsDescendants = false,
        TextColor3 = Theme.Text,
        TextSize = 13,
        FontFace = Fonts.Regular,
        TextXAlignment = Enum.TextXAlignment.Left,
        ClearTextOnFocus = false,
        Parent = hexHolder,
    })
    local rgbLabel = label({
        Position = UDim2.fromOffset(compact and 118 or 134, 154),
        Size = UDim2.new(1, compact and -118 or -134, 0, 28),
        TextXAlignment = Enum.TextXAlignment.Right,
        TextSize = 12,
        FontFace = Fonts.Regular,
        TextColor3 = Theme.Muted,
        Parent = panel,
    })

    local self_ = { Open = false }
    local hue, sat, val = Color3.toHSV(opts.Default or Theme.Accent)
    local dragTarget = nil

    local function toHex(color)
        return string.format("#%02X%02X%02X",
            math.floor(color.R * 255 + 0.5),
            math.floor(color.G * 255 + 0.5),
            math.floor(color.B * 255 + 0.5))
    end

    local function render(duration)
        local color = Color3.fromHSV(hue, sat, val)
        self_.Value = color
        swatch.BackgroundColor3 = color
        preview.BackgroundColor3 = color
        svFill.BackgroundColor3 = color
        hueFill.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
        swatchHex.Text = toHex(color)
        svHueGradient.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromHSV(hue, 1, 1))
        tween(svCursor, { Position = UDim2.fromScale(sat, 1 - val) }, duration, Enum.EasingStyle.Quint)
        tween(hueCursor, { Position = UDim2.fromScale(hue, 0.5) }, duration, Enum.EasingStyle.Quint)
        if not hexBox:IsFocused() then
            hexBox.Text = toHex(color)
        end
        rgbLabel.Text = string.format("%d  %d  %d",
            math.floor(color.R * 255 + 0.5),
            math.floor(color.G * 255 + 0.5),
            math.floor(color.B * 255 + 0.5))
    end

    local function commit(duration, silent)
        render(duration)
        if not silent then
            safeCall(opts.Callback, self_.Value)
        end
    end

    function self_:Set(color, silent)
        hue, sat, val = Color3.toHSV(color)
        commit(0.25, silent)
        flashStroke(frameStroke)
    end

    function self_:Get()
        return self_.Value
    end

    local function setOpen(open)
        self_.Open = open
        tween(frame, { Size = UDim2.new(1, 0, 0, open and (height + PANEL_HEIGHT) or height) }, 0.35, Enum.EasingStyle.Quint)
        arrow:Set(open)
        if open then
            panel.Visible = true
        else
            task.delay(0.35, function()
                if not self_.Open then
                    panel.Visible = false
                end
            end)
        end
    end

    function self_:SetOpen(open)
        setOpen(open == true)
    end

    header.MouseButton1Click:Connect(function()
        setOpen(not self_.Open)
    end)

    local function updateSV(position)
        sat = math.clamp((position.X - svBox.AbsolutePosition.X) / svBox.AbsoluteSize.X, 0, 1)
        val = 1 - math.clamp((position.Y - svBox.AbsolutePosition.Y) / svBox.AbsoluteSize.Y, 0, 1)
        commit(0.04)
    end
    local function updateHue(position)
        hue = math.clamp((position.X - hueBar.AbsolutePosition.X) / hueBar.AbsoluteSize.X, 0, 0.999)
        commit(0.04)
    end

    svBox.InputBegan:Connect(function(input)
        if isPress(input) then
            dragTarget = "sv"
            tween(svCursor, { Size = UDim2.fromOffset(18, 18) }, 0.2, Enum.EasingStyle.Quint)
            updateSV(pointerPosition())
        end
    end)
    hueBar.InputBegan:Connect(function(input)
        if isPress(input) then
            dragTarget = "hue"
            tween(hueCursor, { Size = UDim2.fromOffset(20, 20) }, 0.2, Enum.EasingStyle.Quint)
            updateHue(pointerPosition())
        end
    end)
    self.Window:_listen("Changed", function(input)
        if not dragTarget or not isMove(input) then
            return
        end
        local position = pointerPosition()
        if dragTarget == "sv" then
            updateSV(position)
        else
            updateHue(position)
        end
    end, self_)
    self.Window:_listen("Ended", function(input)
        if dragTarget and isPress(input) then
            dragTarget = nil
            tween(svCursor, { Size = UDim2.fromOffset(14, 14) }, 0.25, Enum.EasingStyle.Quint)
            tween(hueCursor, { Size = UDim2.fromOffset(16, 16) }, 0.25, Enum.EasingStyle.Quint)
        end
    end, self_)

    hexBox.Focused:Connect(function()
        tween(hexStroke, { Color = Theme.StrokeHover }, 0.15)
    end)
    hexBox.FocusLost:Connect(function()
        tween(hexStroke, { Color = Theme.Stroke }, 0.15)
        local r, g, b = hexBox.Text:match("^%s*#?(%x%x)(%x%x)(%x%x)%s*$")
        if r then
            self_:Set(Color3.fromRGB(tonumber(r, 16), tonumber(g, 16), tonumber(b, 16)))
        else
            hexBox.Text = toHex(self_.Value)
        end
    end)

    render(0)
    return finishElement(self, opts, self_, frame, "ColorPicker")
end

function Tab:Stepper(opts)
    local frame, frameStroke, _, titleLabel, descLabel
    opts, frame, frameStroke, _, titleLabel, descLabel = beginElement(self, opts, { Title = "Name", Description = "Desc", CurrentValue = "Default", Value = "Default", Increment = "Step" }, "Frame", 150, "Stepper")
    local min = opts.Min or 0
    local max = opts.Max or 100
    local step = opts.Step or 1
    local suffix = opts.Suffix or ""
    local numbers = numberFormat(min, max, step)
    local compact = metricsOf(self).Compact
    local chipHeight = metricsOf(self).Chip

    local group = create("Frame", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, compact and -14 or -10, 0.5, 0),
        Size = UDim2.fromOffset(0, chipHeight),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundColor3 = Theme.Surface,
        BorderSizePixel = 0,
        Parent = frame,
    })
    corner(group, UDim.new(0, 6))
    local groupStroke = stroke(group)
    create("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        SortOrder = Enum.SortOrder.LayoutOrder,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        Parent = group,
    })

    local function stepButton(text, order)
        local button = create("TextButton", {
            Size = UDim2.fromOffset(chipHeight, chipHeight),
            BackgroundTransparency = 1,
            Text = text,
            TextColor3 = Theme.Muted,
            TextSize = 18,
            FontFace = Fonts.Medium,
            AutoButtonColor = false,
            LayoutOrder = order,
            Parent = group,
        })
        button.MouseEnter:Connect(function()
            tween(button, { TextColor3 = Theme.Accent }, 0.12)
        end)
        button.MouseLeave:Connect(function()
            tween(button, { TextColor3 = Theme.Muted }, 0.2)
        end)
        return button
    end
    local minus = stepButton("−", 1)
    local valueLabel = label({
        Size = UDim2.new(0, 30, 1, 0),
        TextSize = 13,
        TextColor3 = Theme.Accent,
        TextXAlignment = Enum.TextXAlignment.Center,
        TextTruncate = Enum.TextTruncate.None,
        LayoutOrder = 2,
        Parent = group,
    })
    local plus = stepButton("+", 3)
    local function fitValue(instant)
        local width = math.max(valueLabel.TextBounds.X + 12, 30)
        if instant then
            valueLabel.Size = UDim2.new(0, width, 1, 0)
        else
            tween(valueLabel, { Size = UDim2.new(0, width, 1, 0) }, 0.2)
        end
    end
    valueLabel:GetPropertyChangedSignal("TextBounds"):Connect(function()
        fitValue(false)
    end)
    group:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
        reserveRight(titleLabel, descLabel, group.AbsoluteSize.X / self.Window.Scale.Scale + (compact and 24 or 20))
    end)

    local self_ = { Value = math.clamp(opts.Default or min, min, max) }
    local snap = numbers.snap
    local fromButton = false
    local function render()
        valueLabel.Text = numbers.format(self_.Value) .. suffix
        tween(minus, { TextTransparency = self_.Value <= min and 0.6 or 0 }, 0.15)
        tween(plus, { TextTransparency = self_.Value >= max and 0.6 or 0 }, 0.15)
    end
    function self_:Set(value, silent)
        value = snap(tonumber(value) or min)
        if value == self_.Value then
            return
        end
        self_.Value = value
        render()
        if not fromButton then
            flashStroke(frameStroke)
        end
        if not silent then
            safeCall(opts.Callback, value)
        end
    end
    function self_:Get()
        return self_.Value
    end

    local function bump(direction)
        fromButton = true
        self_:Set(self_.Value + direction * step)
        fromButton = false
        tween(groupStroke, { Color = Theme.StrokeHover }, 0.08)
        task.delay(0.12, function()
            tween(groupStroke, { Color = Theme.Stroke }, 0.2)
        end)
    end
    local function holdRepeat(button, direction)
        local holding = false
        button.InputBegan:Connect(function(input)
            if not isPress(input) then
                return
            end
            holding = true
            bump(direction)
            task.delay(0.4, function()
                while holding do
                    bump(direction)
                    task.wait(0.07)
                end
            end)
        end)
        button.InputEnded:Connect(function(input)
            if isPress(input) then
                holding = false
            end
        end)
        button.MouseLeave:Connect(function()
            holding = false
        end)
    end
    holdRepeat(minus, -1)
    holdRepeat(plus, 1)

    render()
    task.defer(fitValue, true)
    return finishElement(self, opts, self_, frame, "Stepper")
end

function Tab:Progress(opts)
    opts = normalize(opts, { Title = "Name", Description = "Desc", CurrentValue = "Default", Value = "Default" })
    local metrics = metricsOf(self)
    local compact = metrics.Compact
    local extra = compact and 6 or 10
    local frame, frameStroke = card(self, "Frame", (opts.Desc and metrics.DescHeight or metrics.Height) + extra, opts)
    hoverStroke(frame, frameStroke)
    local top
    if opts.Desc then
        top = math.floor((metrics.DescHeight - (metrics.DescGap + metrics.DescLine)) / 2) - 2
    else
        top = compact and 5 or 12
    end

    label({
        Position = UDim2.fromOffset(14, top),
        Size = UDim2.new(1, -110, 0, 18),
        Text = opts.Name or "Progress",
        TextSize = metrics.TextSize,
        Parent = frame,
    })
    if opts.Desc then
        label({
            Position = UDim2.fromOffset(14, top + metrics.DescGap),
            Size = UDim2.new(1, -110, 0, metrics.DescLine),
            Text = opts.Desc,
            TextSize = metrics.DescSize,
            FontFace = Fonts.Regular,
            TextColor3 = Theme.Muted,
            Parent = frame,
        })
    end
    local valueLabel = label({
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -14, 0, top),
        Size = UDim2.fromOffset(90, 18),
        TextXAlignment = Enum.TextXAlignment.Right,
        TextSize = 13,
        TextColor3 = Library._color(opts.TextColor) or Theme.Accent,
        RichText = true,
        Parent = frame,
    })
    local track = create("Frame", {
        Position = UDim2.new(0, 14, 1, compact and -12 or -16),
        Size = UDim2.new(1, -28, 0, 5),
        BackgroundColor3 = Theme.Surface3,
        BorderSizePixel = 0,
        Parent = frame,
    })
    corner(track, UDim.new(1, 0))
    local fill = create("Frame", {
        Size = UDim2.new(0, 0, 1, 0),
        BackgroundColor3 = Library._color(opts.Color) or Theme.Accent,
        BorderSizePixel = 0,
        Parent = track,
    })
    corner(fill, UDim.new(1, 0))

    local self_ = { Value = math.clamp(opts.Default or 0, 0, 1) }
    local formatter = opts.Format
    local function render(duration)
        local frac = self_.Value
        tween(fill, { Size = UDim2.new(frac, 0, 1, 0) }, duration, Enum.EasingStyle.Quint)
        if type(formatter) == "function" then
            valueLabel.Text = Library._rich(formatter(frac))
        else
            valueLabel.Text = string.format("%d%%", math.floor(frac * 100 + 0.5))
        end
    end
    function self_:Set(value, silent)
        value = math.clamp(tonumber(value) or 0, 0, 1)
        if value == self_.Value then
            return
        end
        self_.Value = value
        render(0.35)
        if not silent then
            safeCall(opts.Callback, value)
        end
    end
    function self_:Get()
        return self_.Value
    end
    function self_:SetColor(color)
        tween(fill, { BackgroundColor3 = Library._color(color) or Theme.Accent }, 0.25)
    end
    -- The percentage's colour; nil goes back to the accent.
    function self_:SetTextColor(color)
        tween(valueLabel, { TextColor3 = Library._color(color) or Theme.Accent }, 0.25)
    end
    -- Runs render now, and again on a theme change for theme tags in Format.
    onTheme(valueLabel, function()
        render(0)
    end)
    return finishElement(self, opts, self_, frame, "Progress")
end

-- An always-open list the player puts in order: drag a row (by its grip on
-- touch, anywhere on PC) or nudge it with the arrows. Past MaxRows the list
-- scrolls, and dragging near its top or bottom edge scrolls it along.
function Tab:OrderList(opts)
    opts = normalize(opts, { Title = "Name", Description = "Desc", Options = "Items", Values = "Items" })
    local metrics = metricsOf(self)
    local compact = metrics.Compact
    local window = self.Window
    local ROW = TOUCH and 40 or 32
    local GAP = 4
    local STEP = ROW + GAP
    local GRIP = TOUCH and 34 or 26
    local ARROW = TOUCH and 30 or 22
    local maxRows = math.max(math.floor(tonumber(opts.MaxRows) or 6), 1)
    local numbered = opts.Numbered ~= false
    local arrows = opts.Arrows ~= false

    local frame = card(self, "Frame", 0, opts)
    frame.AutomaticSize = Enum.AutomaticSize.Y
    if compact then
        padding(frame, 14, 14, 6, 8)
    else
        padding(frame, 14, 14, 11, 12)
    end
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 6),
        Parent = frame,
    })
    local name = tostring(opts.Name or "")
    label({
        Size = UDim2.new(1, 0, 0, 18),
        Text = name,
        TextSize = metrics.TextSize,
        Visible = name ~= "",
        LayoutOrder = 1,
        Parent = frame,
    })
    if opts.Desc then
        label({
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            Text = opts.Desc,
            TextSize = metrics.DescSize,
            FontFace = Fonts.Regular,
            TextColor3 = Theme.Muted,
            TextWrapped = true,
            TextTruncate = Enum.TextTruncate.None,
            LayoutOrder = 2,
            Parent = frame,
        })
    end
    local scroller = create("ScrollingFrame", {
        Size = UDim2.new(1, 0, 0, ROW + 2),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = TOUCH and 4 or 3,
        ScrollBarImageColor3 = Theme.Accent,
        ScrollBarImageTransparency = 0.4,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        -- Sized by hand, like the dropdown list, so it scrolls under UIScale.
        CanvasSize = UDim2.new(),
        ScrollingEnabled = false,
        LayoutOrder = 3,
        Parent = frame,
    })
    scroller:SetAttribute("NoDrag", true)
    local content = create("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Parent = scroller,
    })
    local empty = label({
        Size = UDim2.new(1, 0, 0, ROW),
        Text = tostring(opts.EmptyText or "Nothing to order"),
        TextSize = 13,
        FontFace = Fonts.Regular,
        TextColor3 = Theme.Muted,
        TextXAlignment = Enum.TextXAlignment.Center,
        Visible = false,
        Parent = content,
    })

    -- A lucide icon, or a text glyph when the icon set didn't load.
    local function iconButton(parent, icon, glyph, rotation, props)
        props.BackgroundTransparency = 1
        props.Text = ""
        props.AutoButtonColor = false
        props.Parent = parent
        local button = create("TextButton", props)
        local image = create("ImageLabel", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = TOUCH and UDim2.fromOffset(16, 16) or UDim2.fromOffset(14, 14),
            BackgroundTransparency = 1,
            ImageColor3 = Theme.Muted,
            ScaleType = Enum.ScaleType.Fit,
            Parent = button,
        })
        applyIcon(image, icon)
        if image.Image ~= "" then
            return button, { Object = image, Color = "ImageColor3", Fade = "ImageTransparency" }
        end
        image:Destroy()
        local text_ = label({
            Size = UDim2.fromScale(1, 1),
            Text = glyph,
            TextSize = 18,
            TextColor3 = Theme.Muted,
            TextXAlignment = Enum.TextXAlignment.Center,
            TextTruncate = Enum.TextTruncate.None,
            Rotation = rotation,
            Parent = button,
        })
        return button, { Object = text_, Color = "TextColor3", Fade = "TextTransparency" }
    end
    local function tint(icon, color, transparency, duration)
        tween(icon.Object, { [icon.Color] = color, [icon.Fade] = transparency }, duration)
    end

    local self_ = {}
    local entries = {}
    -- The last order Set asked for, including items not in the list right now,
    -- so a saved order still applies once Refresh brings those items in.
    local remembered = {}
    local dragging = nil
    local nudge, beginDrag

    local function slotY(slot)
        return 1 + (slot - 1) * STEP
    end

    local function values()
        local list = {}
        for index, entry in ipairs(entries) do
            list[index] = entry.Value
        end
        return list
    end

    local function layout(instant)
        local count = #entries
        for slot, entry in ipairs(entries) do
            entry.Index.Text = tostring(slot)
            if entry ~= dragging then
                tween(entry.Frame, { Position = UDim2.fromOffset(3, slotY(slot)) }, instant and 0 or 0.22, Enum.EasingStyle.Quint)
            end
            if entry.UpIcon then
                tween(entry.UpIcon.Object, { [entry.UpIcon.Fade] = slot == 1 and 0.7 or 0 }, instant and 0 or 0.15)
                tween(entry.DownIcon.Object, { [entry.DownIcon.Fade] = slot == count and 0.7 or 0 }, instant and 0 or 0.15)
            end
        end
    end

    local function fit()
        local count = #entries
        local canvas = math.max(count, 1) * STEP - GAP + 2
        local shown = math.clamp(count, 1, maxRows)
        local height = shown * STEP - GAP + 2
        local scrolling = count > maxRows
        scroller.Size = UDim2.new(1, 0, 0, height)
        scroller.CanvasSize = UDim2.fromOffset(0, canvas)
        content.Size = UDim2.new(1, scrolling and -8 or 0, 0, canvas)
        if not dragging then
            scroller.ScrollingEnabled = scrolling
        end
        empty.Visible = count == 0
        local maxScroll = math.max(canvas - height, 0)
        if scroller.CanvasPosition.Y > maxScroll then
            scroller.CanvasPosition = Vector2.new(0, maxScroll)
        end
    end

    local function changed(silent)
        self_.Value = values()
        if not silent then
            safeCall(opts.Callback, values())
        end
    end

    local function listScroller()
        if scroller.ScrollingEnabled then
            return scroller
        end
        return frame:FindFirstAncestorWhichIsA("ScrollingFrame")
    end

    local function newEntry(value)
        local row = create("Frame", {
            Size = UDim2.new(1, -6, 0, ROW),
            BackgroundColor3 = Theme.Surface,
            BorderSizePixel = 0,
            Parent = content,
        })
        corner(row, UDim.new(0, 7))
        local entry = { Value = value, Frame = row }
        entry.Stroke = stroke(row)
        entry.Scale = create("UIScale", { Parent = row })
        local grip
        grip, entry.GripIcon = iconButton(row, "grip-vertical", "=", 0, {
            Size = UDim2.new(0, GRIP, 1, 0),
        })
        local x = GRIP
        entry.Index = label({
            Position = UDim2.fromOffset(x, 0),
            Size = UDim2.new(0, 22, 1, 0),
            TextSize = 12,
            TextColor3 = Theme.Accent,
            TextTruncate = Enum.TextTruncate.None,
            Visible = numbered,
            Parent = row,
        })
        if numbered then
            x += 22
        end
        local right = arrows and ARROW * 2 + 8 or 10
        entry.Text = label({
            Position = UDim2.fromOffset(x, 0),
            Size = UDim2.new(1, -(x + right), 1, 0),
            Text = tostring(value),
            TextSize = 13,
            Parent = row,
        })
        local buttons = {}
        if arrows then
            local up, down
            up, entry.UpIcon = iconButton(row, "chevron-up", "›", -90, {
                AnchorPoint = Vector2.new(1, 0),
                Position = UDim2.new(1, -(ARROW + 6), 0, 0),
                Size = UDim2.new(0, ARROW, 1, 0),
            })
            down, entry.DownIcon = iconButton(row, "chevron-down", "›", 90, {
                AnchorPoint = Vector2.new(1, 0),
                Position = UDim2.new(1, -4, 0, 0),
                Size = UDim2.new(0, ARROW, 1, 0),
            })
            for button, direction in pairs({ [up] = -1, [down] = 1 }) do
                local icon = direction < 0 and entry.UpIcon or entry.DownIcon
                local isTap = tapGuard(button, listScroller)
                button.MouseEnter:Connect(function()
                    if not usingTouch() then
                        tween(icon.Object, { [icon.Color] = Theme.Accent }, 0.12)
                    end
                end)
                button.MouseLeave:Connect(function()
                    tween(icon.Object, { [icon.Color] = Theme.Muted }, 0.2)
                end)
                button.MouseButton1Click:Connect(function()
                    if isTap() then
                        nudge(entry, direction)
                    end
                end)
                table.insert(buttons, button)
            end
        end
        grip.InputBegan:Connect(function(input)
            if isPress(input) then
                beginDrag(entry)
            end
        end)
        -- On PC the whole row drags; on touch only the grip does, so a swipe
        -- across the rows still scrolls.
        row.InputBegan:Connect(function(input)
            if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
                return
            end
            local point = pointerPosition()
            for _, button in ipairs(buttons) do
                if pointInside(point, button) then
                    return
                end
            end
            beginDrag(entry)
        end)
        row.MouseEnter:Connect(function()
            if not usingTouch() and entry ~= dragging then
                tween(entry.Stroke, { Color = Theme.StrokeHover }, 0.12)
                tint(entry.GripIcon, Theme.Text, 0, 0.12)
            end
        end)
        row.MouseLeave:Connect(function()
            if entry ~= dragging then
                tween(entry.Stroke, { Color = Theme.Stroke }, 0.25)
                tint(entry.GripIcon, Theme.Muted, 0, 0.25)
            end
        end)
        return entry
    end

    -- Reuses the rows whose item is still in the list, so a reorder slides
    -- rows instead of rebuilding them.
    local function build(list)
        local pool = {}
        for _, entry in ipairs(entries) do
            pool[entry.Value] = pool[entry.Value] or {}
            table.insert(pool[entry.Value], entry)
        end
        local nextEntries = {}
        for index, value in ipairs(list) do
            local bucket = pool[value]
            local entry = bucket and table.remove(bucket, 1)
            if not entry then
                entry = newEntry(value)
                entry.Frame.Position = UDim2.fromOffset(3, slotY(index))
            end
            nextEntries[index] = entry
        end
        for _, bucket in pairs(pool) do
            for _, entry in ipairs(bucket) do
                entry.Frame:Destroy()
            end
        end
        entries = nextEntries
    end

    -- items sorted by where they sit in ranking; the rest keep their order after.
    local function arrange(items, ranking)
        local left = {}
        for _, value in ipairs(items) do
            left[value] = (left[value] or 0) + 1
        end
        local result = {}
        for _, pass in ipairs({ ranking, items }) do
            for _, value in ipairs(pass) do
                if (left[value] or 0) > 0 then
                    left[value] -= 1
                    table.insert(result, value)
                end
            end
        end
        return result
    end

    local function scrollIntoView(slot)
        local top = slotY(slot) - 1
        local view = scroller.AbsoluteWindowSize.Y / window.Scale.Scale
        local y = scroller.CanvasPosition.Y
        if top < y then
            y = top
        elseif top + ROW + 2 > y + view then
            y = top + ROW + 2 - view
        end
        if y ~= scroller.CanvasPosition.Y then
            tween(scroller, { CanvasPosition = Vector2.new(0, math.max(y, 0)) }, 0.2)
        end
    end

    function nudge(entry, direction)
        if dragging then
            return
        end
        local from = table.find(entries, entry)
        local to = from and from + direction
        if not to or to < 1 or to > #entries then
            return
        end
        entries[from], entries[to] = entries[to], entries[from]
        layout(false)
        tween(entry.Stroke, { Color = Theme.Accent }, 0.08)
        task.delay(0.18, function()
            if entry ~= dragging then
                tween(entry.Stroke, { Color = Theme.Stroke }, 0.3)
            end
        end)
        scrollIntoView(to)
        changed(false)
    end

    local grabOffset, lastPointer = 0, nil
    local startEntries, stopRender, lockedPage = nil, nil, nil

    -- Moves the held row under the pointer and slides the others out of its way.
    local function follow(pointer)
        local scale = window.Scale.Scale
        local y = (pointer.Y - grabOffset - scroller.AbsolutePosition.Y) / scale + scroller.CanvasPosition.Y
        y = math.clamp(y, slotY(1), slotY(#entries))
        dragging.Frame.Position = UDim2.fromOffset(3, y)
        local slot = math.clamp(math.floor((y - 1) / STEP + 0.5) + 1, 1, #entries)
        local current = table.find(entries, dragging)
        if current ~= slot then
            table.remove(entries, current)
            table.insert(entries, slot, dragging)
            layout(false)
        end
    end

    -- Holding the row near the list's top or bottom edge scrolls it, faster
    -- the closer the pointer gets.
    local function autoScroll(deltaTime)
        if not dragging or not lastPointer then
            return
        end
        local scale = window.Scale.Scale
        local top = scroller.AbsolutePosition.Y
        local bottom = top + scroller.AbsoluteSize.Y
        local zone = ROW * scale
        local speed = 0
        if lastPointer.Y < top + zone then
            speed = -(top + zone - lastPointer.Y) / zone
        elseif lastPointer.Y > bottom - zone then
            speed = (lastPointer.Y - (bottom - zone)) / zone
        end
        if speed == 0 then
            return
        end
        local maxScroll = math.max(scroller.CanvasSize.Y.Offset - scroller.AbsoluteWindowSize.Y / scale, 0)
        local y = math.clamp(scroller.CanvasPosition.Y + math.clamp(speed, -1.5, 1.5) * 360 * deltaTime, 0, maxScroll)
        if y ~= scroller.CanvasPosition.Y then
            scroller.CanvasPosition = Vector2.new(0, y)
            follow(lastPointer)
        end
    end

    function beginDrag(entry)
        if dragging or #entries < 2 or self_._destroyed then
            return
        end
        dragging = entry
        startEntries = table.clone(entries)
        lastPointer = pointerPosition()
        grabOffset = lastPointer.Y - entry.Frame.AbsolutePosition.Y
        entry.Frame.ZIndex = 5
        tween(entry.Frame, { BackgroundColor3 = Theme.Surface3 }, 0.12)
        tween(entry.Stroke, { Color = Theme.Accent }, 0.12)
        tween(entry.Scale, { Scale = 1.02 }, 0.18, Enum.EasingStyle.Back)
        tint(entry.GripIcon, Theme.Accent, 0, 0.12)
        -- Neither the list nor the page scrolls under the finger while dragging.
        scroller.ScrollingEnabled = false
        local page = frame:FindFirstAncestorWhichIsA("ScrollingFrame")
        if page and page.ScrollingEnabled then
            lockedPage = page
            page.ScrollingEnabled = false
        end
        stopRender = window:_listen("Render", autoScroll)
    end

    local function endDrag(silent)
        local entry = dragging
        if not entry then
            return
        end
        dragging = nil
        lastPointer = nil
        if stopRender then
            stopRender()
            stopRender = nil
        end
        if lockedPage then
            lockedPage.ScrollingEnabled = true
            lockedPage = nil
        end
        tween(entry.Frame, { BackgroundColor3 = Theme.Surface }, 0.2)
        tween(entry.Stroke, { Color = Theme.Stroke }, 0.25)
        tween(entry.Scale, { Scale = 1 }, 0.2)
        tint(entry.GripIcon, Theme.Muted, 0, 0.25)
        task.delay(0.22, function()
            if entry ~= dragging then
                entry.Frame.ZIndex = 1
            end
        end)
        layout(false)
        fit()
        for index, other in ipairs(entries) do
            if startEntries[index] ~= other then
                changed(silent)
                break
            end
        end
    end

    window:_listen("Changed", function(input)
        if dragging and isMove(input) then
            lastPointer = pointerPosition()
            follow(lastPointer)
        end
    end, self_)
    window:_listen("Ended", function(input)
        if dragging and isPress(input) then
            endDrag(false)
        end
    end, self_)
    table.insert(self_._listeners, function()
        endDrag(true)
    end)
    self_._onHide = function()
        endDrag(false)
    end

    -- Reorders the items already in the list. Unknown items are remembered for
    -- a later Refresh; items missing from the list keep their order after.
    function self_:Set(list, silent)
        if type(list) ~= "table" then
            return
        end
        endDrag(true)
        remembered = table.clone(list)
        build(arrange(values(), remembered))
        layout(false)
        fit()
        changed(silent)
    end

    function self_:Get()
        return values()
    end

    -- Replaces the items. Items that were already there keep the player's
    -- order unless keepOrder is false; new ones go to the end.
    function self_:Refresh(items, keepOrder, silent)
        endDrag(true)
        items = type(items) == "table" and table.clone(items) or {}
        if keepOrder ~= false then
            items = arrange(items, self_:_saveValue())
        else
            remembered = {}
        end
        build(items)
        layout(false)
        fit()
        changed(silent)
    end

    -- The shown order, then remembered items that aren't in the list right now.
    function self_:_saveValue()
        local list = values()
        local left = {}
        for _, value in ipairs(list) do
            left[value] = (left[value] or 0) + 1
        end
        for _, value in ipairs(remembered) do
            if (left[value] or 0) > 0 then
                left[value] -= 1
            else
                table.insert(list, value)
            end
        end
        return list
    end

    build(type(opts.Items) == "table" and opts.Items or {})
    layout(true)
    fit()
    self_.Value = values()
    return finishElement(self, opts, self_, frame, "OrderList")
end


for name, method in pairs(table.clone(Tab)) do
    if type(method) == "function" and name:sub(1, 1) ~= "_" and name:sub(1, 6) ~= "Create" then
        Tab["Create" .. name] = method
    end
end

local function detectExecutor()
    local name
    pcall(function()
        if typeof(identifyexecutor) == "function" then
            name = (identifyexecutor())
        elseif typeof(getexecutorname) == "function" then
            name = getexecutorname()
        end
    end)
    if type(name) == "string" and #name > 0 then
        return name
    end
    return RunService:IsStudio() and "Studio" or "Unknown"
end

local function executorReport(opts)
    local executor = detectExecutor()
    local supported = opts.SupportedExecutors
    if type(supported) == "table" then
        local lowered = string.lower(executor)
        for _, name in ipairs(supported) do
            if string.find(lowered, string.lower(tostring(name)), 1, true) then
                return executor, true, "Fully supported"
            end
        end
        return executor, false, "Not on the supported list"
    end
    local capabilities = {
        { "writefile", writefile },
        { "readfile", readfile },
        { "getcustomasset", getcustomasset },
        { "setclipboard", setclipboard or toclipboard },
        { "request", request or http_request or (syn and syn.request) },
    }
    local missing = {}
    for _, entry in ipairs(capabilities) do
        if type(entry[2]) ~= "function" then
            table.insert(missing, entry[1])
        end
    end
    if #missing == 0 then
        return executor, true, "Fully supported"
    end
    return executor, false, "Missing " .. table.concat(missing, ", ")
end

-- "Don't ask again" on the unsupported executor warning: the executor's
-- name goes in a file in the script folder, and the warning is skipped while
-- the same executor is in use. Resetting the folder brings it back.
-- A table, not separate locals: the main chunk is at Luau's 200 local limit.
local UnsupportedSkip = {}

function UnsupportedSkip.Path(folder)
    return tostring(folder) .. "/unsupported_skip.txt"
end

function UnsupportedSkip.Available()
    return type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
end

function UnsupportedSkip.Saved(folder, executor)
    if not UnsupportedSkip.Available() then
        return false
    end
    local path = UnsupportedSkip.Path(folder)
    local ok, saved = pcall(function()
        return isfile(path) and readfile(path) or nil
    end)
    return ok and saved == executor
end

function UnsupportedSkip.Write(folder, path, content)
    if not UnsupportedSkip.Available() then
        return false
    end
    return pcall(function()
        if type(isfolder) == "function" and type(makefolder) == "function" then
            local built = ""
            for segment in tostring(folder):gmatch("[^/\\]+") do
                built = built == "" and segment or built .. "/" .. segment
                if not isfolder(built) then
                    makefolder(built)
                end
            end
        end
        writefile(path, content)
    end)
end

function UnsupportedSkip.Save(folder, executor)
    return UnsupportedSkip.Write(folder, UnsupportedSkip.Path(folder), executor)
end

-- Custom disclaimers ticked "Don't show again": one key per line in
-- disclaimers.txt. The key is the disclaimer's Id, or a hash of its title
-- and text, so rewording a disclaimer shows it again.
function UnsupportedSkip.DisclaimerKey(entry)
    if entry.Id ~= nil then
        return (tostring(entry.Id):gsub("[\r\n]", " "))
    end
    local source = tostring(entry.Title) .. "\0" .. tostring(entry.Text)
    local hash = 5381
    for index = 1, #source do
        hash = (hash * 33 + source:byte(index)) % 4294967296
    end
    return string.format("%08x", hash)
end

function UnsupportedSkip.DisclaimerAccepted(folder, key)
    if not UnsupportedSkip.Available() then
        return false
    end
    local path = tostring(folder) .. "/disclaimers.txt"
    local ok, saved = pcall(function()
        return isfile(path) and readfile(path) or ""
    end)
    if not ok or type(saved) ~= "string" then
        return false
    end
    for line in saved:gmatch("[^\r\n]+") do
        if line == key then
            return true
        end
    end
    return false
end

function UnsupportedSkip.AcceptDisclaimer(folder, key)
    if UnsupportedSkip.DisclaimerAccepted(folder, key) then
        return true
    end
    local path = tostring(folder) .. "/disclaimers.txt"
    local ok, saved = pcall(function()
        return isfile(path) and readfile(path) or ""
    end)
    saved = ok and type(saved) == "string" and saved or ""
    if saved ~= "" and not saved:match("\n$") then
        saved ..= "\n"
    end
    return UnsupportedSkip.Write(folder, path, saved .. key .. "\n")
end

local gameInfoCache = nil

local function fetchGameInfo()
    if gameInfoCache == nil then
        local ok, info = pcall(function()
            return MarketplaceService:GetProductInfo(game.PlaceId)
        end)
        gameInfoCache = ok and type(info) == "table" and info or false
    end
    return gameInfoCache or nil
end

local function detectGameName()
    local info = fetchGameInfo()
    if info and info.Name then
        return info.Name
    end
    return RunService:IsStudio() and "Studio" or "Unknown game"
end

local REGION_NAMES = {
    US = "United States", GB = "United Kingdom", DE = "Germany", FR = "France",
    NL = "Netherlands", SG = "Singapore", JP = "Japan", AU = "Australia",
    BR = "Brazil", IN = "India", HK = "Hong Kong", CA = "Canada",
}

local function detectRegion(callback)
    task.spawn(function()
        local requester = request or http_request or (syn and syn.request) or (http and http.request)
        local region
        if type(requester) == "function" then
            pcall(function()
                local response = requester({ Url = "https://ipinfo.io/json", Method = "GET" })
                local body = type(response) == "table" and (response.Body or response.body) or nil
                if type(body) == "string" then
                    local data = HttpService:JSONDecode(body)
                    if type(data) == "table" and data.country then
                        local label = REGION_NAMES[data.country] or data.country
                        region = data.city and (data.city .. ", " .. label) or label
                    end
                end
            end)
        end
        callback(region or "Unavailable")
    end)
end

local NOTIFY_COLORS = setmetatable({}, {
    __index = function(_, kind)
        if kind == "Success" or kind == "Warning" or kind == "Error" then
            return Theme[kind]
        end
        return nil
    end,
})

local Window = {}
Window.__index = Window

-- Shared across executions of the script, so a rerun can find the last window.
function Library._registry()
    local ok, env = pcall(function()
        return getgenv and getgenv() or shared
    end)
    env = ok and type(env) == "table" and env or shared
    if type(env) ~= "table" then
        return nil
    end
    if type(env.__FeatherHubWindows) ~= "table" then
        env.__FeatherHubWindows = {}
    end
    return env.__FeatherHubWindows
end

function Library.Window(_, opts)
    opts = normalize(opts, { Name = "Title", LoadingSubtitle = "Subtitle", ToggleUIKeybind = "Keybind", AutoDPI = "AdaptiveSize" })

    if type(opts.Keybind) == "string" then
        opts.Keybind = Enum.KeyCode[opts.Keybind]
    end
    local size = opts.Size or UDim2.fromOffset(760, 520)
    local keybind = opts.Keybind or Enum.KeyCode.RightControl

    local self = setmetatable({
        Tabs = {},
        CurrentTab = nil,
        Open = true,
        Keybind = keybind,
        _connections = {},
        _controls = {},
        _inputListeners = { Began = {}, Changed = {}, Ended = {}, Render = {} },
        _frameSteps = {},
        _destroyed = false,
        _identity = { Names = {}, Avatars = {} },
        _pinned = {},
        Minimized = false,
        _hideName = false,
        _hideAvatar = false,
        Title = opts.Title or "Feather Hub",
        _logoIcon = opts.Icon or Assets.Logo,
        _onUnload = opts.OnUnload,
        _sessionStart = os.clock(),
        _islandLocked = opts.IslandDraggable == false,
    }, Window)
    local saving = type(opts.ConfigurationSaving) == "table" and opts.ConfigurationSaving or {}
    self.ConfigFolder = saving.FolderName or "FeatherHubConfigs"
    -- Only an explicit false turns configs off.
    self.ConfigEnabled = saving.Enabled ~= false
    -- Re-executing the script unloads the copy it left behind first, so the
    -- old toggles stop before the new autoload starts them again.
    self._registryKey = "FeatherHub:" .. tostring(self.ConfigFolder) .. ":" .. tostring(opts.Title or "Feather Hub")
    local registry = Library._registry()
    if registry then
        local previous = registry[self._registryKey]
        if type(previous) == "table" and type(previous.Destroy) == "function" then
            pcall(previous.Destroy, previous)
        end
        registry[self._registryKey] = self
    end
    self.ConfigName = saving.FileName
    self._configListeners = {}
    self._pendingFlags = {}

    local startTheme = opts.DefaultTheme or opts.Theme
    if startTheme ~= nil then
        Library.DefaultTheme = startTheme
    end
    self:_applyDefaultTheme()
    self._uiScale = math.clamp(tonumber(opts.UIScale) or 1, 0.6, 1.5)
    self._adaptive = opts.AdaptiveSize ~= false
    self.UIScale = self._uiScale
    if opts.Density ~= nil then
        Library:SetDensity(opts.Density)
    end
    if opts.CornerRadius ~= nil then
        Library:SetCornerRadius(opts.CornerRadius, true)
    end
    local function dispatch(kind)
        return function(...)
            for _, handler in ipairs(self._inputListeners[kind]) do
                handler(...)
            end
        end
    end
    local renderDispatch = dispatch("Render")
    table.insert(self._connections, RunService.RenderStepped:Connect(function(deltaTime)
        renderDispatch(deltaTime)
        for _, step in ipairs(self._frameSteps) do
            step(deltaTime)
        end
    end))
    table.insert(self._connections, UserInputService.InputBegan:Connect(dispatch("Began")))
    table.insert(self._connections, UserInputService.InputChanged:Connect(dispatch("Changed")))
    table.insert(self._connections, UserInputService.InputEnded:Connect(dispatch("Ended")))

    local gui = create("ScreenGui", {
        Name = opts.Name or "Feather Hub",
        IgnoreGuiInset = true,
        ResetOnSpawn = false,
        DisplayOrder = 999,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    })
    self.Gui = gui

    local root = create("Frame", {
        Name = "Window",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = size,
        BackgroundTransparency = 1,
        Parent = gui,
    })
    self.Root = root
    local scale = create("UIScale", { Parent = root })
    self.Scale = scale

    local shadow = create("ImageLabel", {
        Position = UDim2.fromOffset(-25, -25),
        Size = UDim2.new(1, 50, 1, 50),
        BackgroundTransparency = 1,
        Image = Assets.Shadow,
        ImageColor3 = Color3.new(0, 0, 0),
        ImageTransparency = 0.6,
        ScaleType = Enum.ScaleType.Slice,
        SliceCenter = Rect.new(49, 49, 450, 450),
        Parent = root,
    })
    self.Shadow = shadow
    self._shadowRest = 0.6

    -- The body is a plain Frame so resizing never re-renders the window into a
    -- texture. It only moves into the fader CanvasGroup while fading.
    local fader = create("CanvasGroup", {
        Name = "Fader",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        GroupTransparency = 1,
        ZIndex = 2,
        Parent = root,
    })
    self._fader = fader
    self._bodyAlpha = 1
    local body = create("Frame", {
        Name = "Body",
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Theme.Background,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        ZIndex = 2,
        Parent = fader,
    })
    self.Body = body
    corner(body, UDim.new(0, 10))
    self.BodyStroke = stroke(body, Theme.Stroke)
    edgeHighlight(body)
    -- Background image: made first so everything else in the body draws over it.
    self._backgroundImage = create("ImageLabel", {
        Name = "BackgroundImage",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        ScaleType = Enum.ScaleType.Crop,
        ImageTransparency = 1,
        Visible = false,
        ZIndex = 0,
        Parent = body,
    })
    corner(self._backgroundImage, UDim.new(0, 10))
    self.BackgroundTransparency = math.clamp(tonumber(opts.BackgroundTransparency) or 0.35, 0, 1)
    self._backgroundGeneration = 0

    -- The sidebar is a flush, solid rail down the left edge, split from the
    -- content by a single hairline.
    local sidebar = create("Frame", {
        Name = "Sidebar",
        Size = UDim2.new(0, SIDEBAR_WIDTH, 1, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Parent = body,
    })
    self.Sidebar = sidebar
    -- One rounded fill that runs past the rail's right edge, where the rail
    -- clips it: the left corners round with the window, the right edge is
    -- square, and nothing overlaps, so it fades evenly when see-through.
    local sidebarFill = create("Frame", {
        Name = "Fill",
        Size = UDim2.new(1, 24, 1, 0),
        BackgroundColor3 = Theme.Sidebar,
        BorderSizePixel = 0,
        ZIndex = 0,
        Parent = sidebar,
    })
    Library._bindThemeKey(sidebarFill, "BackgroundColor3", "Sidebar")
    corner(sidebarFill, UDim.new(0, 10))
    self.SidebarFill = sidebarFill
    create("Frame", {
        Name = "Divider",
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.fromScale(1, 0),
        Size = UDim2.new(0, 1, 1, 0),
        BackgroundColor3 = Theme.Stroke,
        BorderSizePixel = 0,
        ZIndex = 2,
        Parent = sidebar,
    })

    local header = create("Frame", {
        Name = "Header",
        Size = UDim2.new(1, 0, 0, HEADER_HEIGHT),
        BackgroundTransparency = 1,
        Parent = sidebar,
    })
    local logo = create("ImageLabel", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 14, 0.5, 0),
        Size = UDim2.fromOffset(32, 32),
        BackgroundTransparency = 1,
        Image = "",
        ImageColor3 = Theme.Accent,
        ScaleType = Enum.ScaleType.Fit,
        Parent = header,
    })
    applyIcon(logo, opts.Icon or Assets.Logo, true)
    local subtitle = opts.Version or opts.Subtitle
    label({
        Position = UDim2.new(0, 56, 0.5, subtitle and -15 or -9),
        Size = UDim2.new(1, -68, 0, 18),
        Text = self.Title,
        TextSize = 14,
        FontFace = Fonts.Bold,
        Parent = header,
    })
    if subtitle then
        label({
            Position = UDim2.new(0, 56, 0.5, 3),
            Size = UDim2.new(1, -68, 0, 14),
            Text = tostring(subtitle),
            TextSize = 12,
            FontFace = Fonts.Regular,
            TextColor3 = Theme.Muted,
            Parent = header,
        })
    end

    local profileEnabled = opts.Profile ~= false
    local tabList = create("ScrollingFrame", {
        Name = "Tabs",
        Position = UDim2.fromOffset(0, HEADER_HEIGHT),
        Size = UDim2.new(1, 0, 1, -(HEADER_HEIGHT + (profileEnabled and PROFILE_HEIGHT + 4 or 12))),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 0,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        CanvasSize = UDim2.new(),
        Parent = sidebar,
    })
    self.TabList = tabList
    -- The highlight sits beside the stack of buttons, so it scrolls and clips
    -- with them and glides between tiles.
    local indicator = create("Frame", {
        Position = UDim2.fromOffset(8, 2),
        Size = UDim2.new(1, -16, 0, TAB_TILE_HEIGHT),
        BackgroundColor3 = Theme.Surface3,
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
        Visible = false,
        Parent = tabList,
    })
    corner(indicator, UDim.new(0, 7))
    -- The active tab is just a quiet neutral fill with white text; the bar
    -- is kept for callers but stays hidden.
    local pill = create("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.fromOffset(2, 14),
        BackgroundColor3 = Theme.Accent,
        Visible = false,
        BorderSizePixel = 0,
        Parent = indicator,
    })
    corner(pill, UDim.new(1, 0))
    self._indicatorPill = pill
    self.Indicator = indicator
    local stack = create("Frame", {
        Name = "Stack",
        Position = UDim2.fromOffset(8, 2),
        Size = UDim2.new(1, -16, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        ZIndex = 2,
        Parent = tabList,
    })
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 2),
        Parent = stack,
    })
    self._tabStack = stack

    -- More tabs than fit: a fade and a small "more" chip at the hidden end.
    self:_overflowHint(sidebar, tabList, stack, true, "Sidebar")

    if profileEnabled then
        self:_buildProfile(sidebar)
    end

    local content = create("Frame", {
        Name = "Content",
        Position = UDim2.fromOffset(SIDEBAR_WIDTH + 1, 0),
        Size = UDim2.new(1, -(SIDEBAR_WIDTH + 1), 1, 0),
        BackgroundTransparency = 1,
        ClipsDescendants = true,
        Parent = body,
    })
    self.Content = content
    self:_sidebarResize(sidebar, tonumber(opts.SidebarWidth) or SIDEBAR_WIDTH)
    self._outLayer = create("CanvasGroup", {
        Name = "TransitionOut",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Visible = false,
        ZIndex = 2,
        Parent = content,
    })
    self._inLayer = create("CanvasGroup", {
        Name = "TransitionIn",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Visible = false,
        ZIndex = 3,
        Parent = content,
    })

    local minimizeButton = create("TextButton", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -14, 0, 14),
        Size = UDim2.fromOffset(34, 34),
        BackgroundColor3 = Theme.Surface2,
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
        ZIndex = 5,
        Parent = content,
    })
    minimizeButton:SetAttribute("NoDrag", true)
    -- A bare "minimize" arrows glyph, no box: muted at rest, full text
    -- colour and a touch smaller on hover, as if pulling in.
    local minimizeGlyph = create("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(20, 20),
        BackgroundTransparency = 1,
        ImageColor3 = Theme.Muted,
        ScaleType = Enum.ScaleType.Fit,
        Parent = minimizeButton,
    })
    applyIcon(minimizeGlyph, "minimize-2")
    minimizeButton.MouseEnter:Connect(function()
        tween(minimizeGlyph, { ImageColor3 = Theme.Text, Size = UDim2.fromOffset(18, 18) }, 0.2, Enum.EasingStyle.Quint)
    end)
    minimizeButton.MouseLeave:Connect(function()
        tween(minimizeGlyph, { ImageColor3 = Theme.Muted, Size = UDim2.fromOffset(20, 20) }, 0.25, Enum.EasingStyle.Quint)
    end)
    minimizeButton.MouseButton1Click:Connect(function()
        self:Minimize()
    end)
    self.MinimizeButton = minimizeButton
    if opts.UnloadButton ~= false then
        self:_buildUnloadButton(content, minimizeButton)
    end

    if opts.Search ~= false then
        self:_buildSearch(content)
    end

    local notifyHolder = create("Frame", {
        Name = "Notifications",
        AnchorPoint = Vector2.new(1, 1),
        Position = UDim2.new(1, -20, 1, -20),
        Size = UDim2.new(0, 280, 1, -40),
        BackgroundTransparency = 1,
        Parent = gui,
    })
    local notifyScale = create("UIScale", { Parent = notifyHolder })
    local function fitToasts()
        local dpi = self:_dpi()
        notifyScale.Scale = dpi
        notifyHolder.Size = UDim2.new(0, math.min(280, (gui.AbsoluteSize.X - 40) / dpi), 1 / dpi, -40 / dpi)
    end
    self:_onDpi(fitToasts)
    table.insert(self._connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitToasts))
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        VerticalAlignment = Enum.VerticalAlignment.Bottom,
        Padding = UDim.new(0, 4),
        Parent = notifyHolder,
    })
    self.NotifyHolder = notifyHolder
    self._notifyOrder = 0
    self._toasts = {}
    self.MaxNotifications = opts.MaxNotifications or 4

    self._controlsDirty = true
    table.insert(self._connections, body.DescendantAdded:Connect(function()
        self._controlsDirty = true
    end))
    table.insert(self._connections, body.DescendantRemoving:Connect(function()
        self._controlsDirty = true
    end))

    self:SetDragStyle(opts.DragStyle or (opts.DragSkeleton == false and "Off" or "Outline"))
    self:SetIslandStyle(opts.IslandStyle)
    if opts.Transparent then
        self:SetTransparent(true)
    end
    if opts.Background then
        task.spawn(self.SetBackground, self, opts.Background)
    end
    self:_enableDrag()
    self.MaxSize = opts.MaxSize
    self.KeepOnScreen = opts.KeepOnScreen ~= false
    self._designSize = Vector2.new(size.X.Offset, size.Y.Offset)
    self._autoSize = true -- until the player or the script picks a size
    self:_enableResize(opts.MinSize or Vector2.new(480, 360))
    -- The window's exact size rides along in configs as a hidden flag.
    if opts.SaveSize ~= false then
        local window = self
        local sizeFlag = { _type = "WindowSize", _listeners = {} }
        function sizeFlag:Get()
            -- A phone's automatic size stays out of configs shared with a PC.
            local current = window._autoSize and window._designSize or window:GetSize()
            return { Width = current.X, Height = current.Y }
        end
        function sizeFlag:Set(value)
            if type(value) == "table" and tonumber(value.Width) and tonumber(value.Height) then
                local saved = Vector2.new(tonumber(value.Width), tonumber(value.Height))
                -- A size saved on a bigger screen would shrink the text here.
                if TOUCH then
                    local fits = Library._touchSize(saved, window.Gui.AbsoluteSize, window._uiScale or 1, window._minSize)
                    if fits ~= UDim2.fromOffset(saved.X, saved.Y) then
                        return
                    end
                end
                window:SetSize(saved)
            end
        end
        local flag = type(opts.SaveSize) == "string" and opts.SaveSize or "__WindowSize"
        Library.Flags[flag] = sizeFlag
        self:_flagCreated(flag, sizeFlag)
    end

    table.insert(self._connections, UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if gameProcessed then
            return
        end
        if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == self.Keybind then
            task.defer(function()
                local consumed = self._consumedKey == input.KeyCode and os.clock() - (self._consumedAt or 0) < 0.2
                self._consumedKey = nil
                if not consumed and not self._destroyed then
                    if self.Minimized then
                        self:Restore()
                    else
                        self:Toggle(not self.Open)
                    end
                end
            end)
        end
    end))

    pcall(function()
        if typeof(syn) == "table" and typeof(syn.protect_gui) == "function" then
            syn.protect_gui(gui)
        end
    end)
    gui.Parent = opts.Parent or defaultParent()

    scale.Scale = 0.9
    shadow.ImageTransparency = 1
    self.BodyStroke.Transparency = 1
    root.Visible = false
    self:_fitToScreen(true)
    table.insert(self._connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
        self:_fitToScreen()
        self:_clampToScreen()
        self:_refreshToggleButton()
    end))
    local toggleOpts = opts.ToggleButton
    if toggleOpts == nil or toggleOpts == true then
        toggleOpts = {}
    end
    if type(toggleOpts) == "table" then
        self:_createToggleButton(toggleOpts)
    end
    -- The toggle button already brings a hidden window back.
    local toggleShown = self.ToggleButton ~= nil and self:_toggleButtonAllowed()
    if (opts.OpenButton ~= nil and opts.OpenButton ~= false) or (opts.OpenButton == nil and TOUCH and not toggleShown) then
        self:_createOpenButton(type(opts.OpenButton) == "table" and opts.OpenButton or {})
    end
    if opts.Backdrop ~= false then
        self:_buildBackdrop(type(opts.Backdrop) == "table" and opts.Backdrop or {})
    end
    self._introDone = false

    table.insert(Library.Windows, self)

    if opts.Home ~= false then
        self:_buildHome(type(opts.Home) == "table" and opts.Home or {})
    end

    local loading = opts.Loading
    if type(loading) == "table" then
        opts.LoadingDuration = loading.Duration or opts.LoadingDuration
        opts.LoadingText = loading.Text or loading.Subtitle or opts.LoadingText
        opts.LoadingSteps = loading.Steps or opts.LoadingSteps
        opts.LoadingTitle = loading.Title or opts.LoadingTitle
        opts._manual = loading.Manual == true and loading.Enabled ~= false
        loading = loading.Enabled ~= false
    end
    -- An executor off the supported list (or missing the file / asset API)
    -- stops at a warning card before the window opens.
    local prompts = {}
    local gate = opts.UnsupportedExecutor
    if gate ~= false then
        gate = type(gate) == "table" and gate or {}
        local list = opts.SupportedExecutors or (type(opts.Home) == "table" and opts.Home.SupportedExecutors or nil)
        local executor, supported, message = executorReport({ SupportedExecutors = list })
        if not supported and not UnsupportedSkip.Saved(self.ConfigFolder, executor) then
            local block = gate.Block == true
            local folder = self.ConfigFolder
            table.insert(prompts, {
                Title = gate.Title or "Unsupported executor",
                Subtitle = executor,
                Text = block and ((gate.Text or message) .. " This script can't run here.") or (gate.Text or message),
                Icon = "shield-alert",
                Color = Theme.Warning,
                ContinueText = "Continue anyway",
                ExitText = "Exit",
                Block = block,
                RememberText = "Don't ask again on this executor",
                Remember = function()
                    UnsupportedSkip.Save(folder, executor)
                end,
            })
        end
    end
    -- Custom disclaimers queue up after the executor warning, in order. Each
    -- one must be accepted (or skipped by an earlier "Don't show again").
    local disclaimers = opts.Disclaimer or opts.Disclaimers
    if type(disclaimers) == "string" or (type(disclaimers) == "table" and (disclaimers.Title ~= nil or disclaimers.Text ~= nil)) then
        disclaimers = { disclaimers }
    end
    if type(disclaimers) == "table" then
        for _, entry in ipairs(disclaimers) do
            if type(entry) == "string" then
                entry = { Text = entry }
            end
            if type(entry) == "table" then
                local key = UnsupportedSkip.DisclaimerKey(entry)
                local folder = self.ConfigFolder
                local block = entry.Block == true
                local rememberable = entry.Remember ~= false and not block
                if not (rememberable and UnsupportedSkip.DisclaimerAccepted(folder, key)) then
                    local callback = entry.Callback
                    table.insert(prompts, {
                        Title = entry.Title or "Disclaimer",
                        Subtitle = entry.Subtitle,
                        Text = entry.Text or "",
                        Icon = entry.Icon or "info",
                        Color = entry.Color or Theme.Accent,
                        ContinueText = entry.AcceptText or "I understand",
                        ExitText = entry.DeclineText == nil and "Exit" or entry.DeclineText,
                        RememberText = rememberable and (entry.RememberText or "Don't show again") or nil,
                        Remember = function()
                            UnsupportedSkip.AcceptDisclaimer(folder, key)
                        end,
                        Callback = type(callback) == "function" and callback or nil,
                        Block = block,
                    })
                end
            end
        end
    end
    if #prompts > 0 then
        opts._prompts = prompts
    end
    if loading == false and opts._prompts then
        opts.LoadingDuration = opts.LoadingDuration or 0.5
        loading = true
    end
    self._loaderOpts = opts
    if loading == false then
        self:_dropHandoff()
        task.defer(function()
            self:_playIntro()
        end)
    else
        self:_showLoader(opts)
    end
    return self
end

Library.CreateWindow = Library.Window



function Library:Notify(opts)
    local window = Library.Windows[#Library.Windows]
    if window then
        return window:Notify(opts)
    end
end

function Library:Confirm(opts)
    local window = Library.Windows[#Library.Windows]
    if window then
        return window:Confirm(opts)
    end
end

function Library:Dialog(opts)
    local window = Library.Windows[#Library.Windows]
    if window then
        return window:Dialog(opts)
    end
end

local function isShown(object, stopAt, point)
    local child = object
    while child and child ~= stopAt and child:IsA("GuiObject") do
        if not child.Visible then
            return false
        end
        local parent = child.Parent
        if parent and parent ~= stopAt and parent:IsA("GuiObject") and (parent.ClipsDescendants or parent:IsA("ScrollingFrame")) and not pointInside(point, parent) then
            return false
        end
        child = parent
    end
    return true
end

function Window:_refreshControls()
    local controls = {}
    for _, object in ipairs(self.Body:GetDescendants()) do
        if object:IsA("GuiButton") or object:IsA("TextBox") or object:GetAttribute("NoDrag") then
            table.insert(controls, object)
        end
    end
    self._controls = controls
    self._controlsDirty = false
end

function Window:_overControl(point)
    if self._dialog or self:_overPopout(point) then
        return true
    end
    if self._controlsDirty then
        self:_refreshControls()
    end
    for _, object in ipairs(self._controls) do
        if object.Parent and pointInside(point, object) and isShown(object, self.Body, point) then
            return true
        end
    end
    return false
end

-- Tooltips: one shared card per window that follows the pointer over any
-- element built with Tooltip = "..." or { Title, Text, Icon }. It appears
-- after a short hover (straight away when moving from one tooltip to the
-- next), hides on press, and shows on a long press on touch screens.
function Window:_tooltipCard()
    if self._tip then
        return self._tip
    end
    local holder = create("CanvasGroup", {
        Name = "Tooltip",
        Size = UDim2.fromOffset(0, 0),
        BackgroundTransparency = 1,
        GroupTransparency = 1,
        Visible = false,
        ZIndex = 60,
        Parent = self.Gui,
    })
    local tipScale = create("UIScale", { Parent = holder })
    -- Bare text, no card: a dark outline keeps it readable over anything.
    -- The holder is sized from the text by hand, since scale sizes inside an
    -- automatic size would stretch it across the screen.
    local PAD = 4
    local panel = create("Frame", {
        Position = UDim2.fromOffset(PAD, PAD),
        Size = UDim2.fromOffset(0, 0),
        AutomaticSize = Enum.AutomaticSize.XY,
        BackgroundTransparency = 1,
        Parent = holder,
    })
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 2),
        Parent = panel,
    })
    local function outline(object)
        create("UIStroke", {
            Color = Color3.new(0, 0, 0),
            Transparency = 0.35,
            Thickness = 1,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
            Parent = object,
        })
    end
    local head = create("Frame", {
        Size = UDim2.fromOffset(0, 18),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1,
        LayoutOrder = 1,
        Parent = panel,
    })
    create("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 6),
        Parent = head,
    })
    local icon = create("ImageLabel", {
        Size = UDim2.fromOffset(14, 14),
        BackgroundTransparency = 1,
        ImageColor3 = Theme.Accent,
        ScaleType = Enum.ScaleType.Fit,
        LayoutOrder = 1,
        Parent = head,
    })
    local title = label({
        Size = UDim2.fromOffset(0, 18),
        AutomaticSize = Enum.AutomaticSize.X,
        TextSize = 13,
        FontFace = Fonts.Bold,
        TextTruncate = Enum.TextTruncate.None,
        LayoutOrder = 2,
        Parent = head,
    })
    outline(title)
    local body = label({
        Size = UDim2.fromOffset(0, 0),
        AutomaticSize = Enum.AutomaticSize.XY,
        TextSize = 12,
        FontFace = Fonts.Medium,
        TextWrapped = true,
        TextTruncate = Enum.TextTruncate.None,
        TextYAlignment = Enum.TextYAlignment.Top,
        LineHeight = 1.1,
        LayoutOrder = 2,
        Parent = panel,
    })
    outline(body)
    create("UISizeConstraint", { MaxSize = Vector2.new(240, math.huge), Parent = body })
    local function fit()
        local scale = math.max(tipScale.Scale, 0.01)
        local size = panel.AbsoluteSize / scale
        holder.Size = UDim2.fromOffset(size.X + PAD * 2, size.Y + PAD * 2)
    end
    panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
    local tip = {
        Holder = holder,
        Scale = tipScale,
        Pad = PAD,
        Head = head,
        Icon = icon,
        Title = title,
        Body = body,
        Shown = false,
        Fit = fit,
    }
    self._tip = tip
    -- Follow the pointer, and drop the card once its element is gone or off
    -- screen (tab switched, window hidden or minimized).
    self:_listen("Render", function(deltaTime)
        local owner = self._tipOwner
        if not owner then
            return
        end
        local frame = owner._frame
        if owner._destroyed or not self.Open or self.Minimized or not frame or not frame.Parent
            or (owner._isShown and not owner:_isShown()) or not isShown(frame, self.Body, frame.AbsolutePosition + frame.AbsoluteSize / 2) then
            self:_hideTooltip()
            return
        end
        local pointer = pointerPosition() - self.Gui.AbsolutePosition
        local pad = tip.Pad * tipScale.Scale
        local size = holder.AbsoluteSize - Vector2.one * pad * 2
        local view = self.Gui.AbsoluteSize
        local x, y
        if tip.Touch then
            x, y = pointer.X - size.X / 2, pointer.Y - size.Y - 30
        else
            x, y = pointer.X + 14, pointer.Y + 20
            if x + size.X > view.X - 8 then
                x = pointer.X - size.X - 10
            end
            if y + size.Y > view.Y - 8 then
                y = pointer.Y - size.Y - 12
            end
        end
        local target = Vector2.new(
            math.clamp(x, 8, math.max(8, view.X - size.X - 8)),
            math.clamp(y, 8, math.max(8, view.Y - size.Y - 8))
        )
        local current = tip.Position
        if not current or tip.Snap then
            -- Rises a few pixels into place as it fades in.
            current = target + Vector2.new(0, 6)
            tip.Snap = false
        else
            current = current:Lerp(target, math.min(deltaTime * 22, 1))
        end
        tip.Position = current
        holder.Position = UDim2.fromOffset(math.floor(current.X - pad + 0.5), math.floor(current.Y - pad + 0.5))
    end)
    -- A press anywhere (a dropdown chip inside the card, a key) hides it.
    self:_listen("Began", function(input)
        if self._tipOwner and not tip.Touch and (input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.Keyboard) then
            self:_hideTooltip()
        end
    end)
    return tip
end

function Window:_showTooltip(element, touch)
    local value = element._tooltip
    local text, titleText, iconName
    if type(value) == "table" then
        text, titleText, iconName = value.Text or value.Content or value.Desc, value.Title or value.Name, value.Icon
    elseif value ~= nil and value ~= false then
        text = tostring(value)
    end
    if (text == nil or text == "") and (titleText == nil or titleText == "") then
        return
    end
    local tip = self:_tooltipCard()
    tip.Title.Text = titleText or ""
    tip.Title.Visible = titleText ~= nil and titleText ~= ""
    tip.Icon.Visible = iconName ~= nil
    if iconName ~= nil then
        applyIcon(tip.Icon, iconName)
    end
    tip.Head.Visible = tip.Title.Visible or iconName ~= nil
    tip.Body.Text = text or ""
    tip.Body.Visible = text ~= nil and text ~= ""
    tip.Fit()
    tip.Body.TextColor3 = Theme.Text
    tip.Scale.Scale = math.max(self.Scale.Scale, 0.75)
    tip.Touch = touch == true
    local wasShown = tip.Shown
    self._tipOwner = element
    tip.Shown = true
    tip.Generation = (tip.Generation or 0) + 1
    local holder = tip.Holder
    if not wasShown then
        tip.Snap = true
        holder.Visible = true
        holder.GroupTransparency = 1
        tip.Scale.Scale = tip.Scale.Scale * 0.96
    end
    tween(holder, { GroupTransparency = 0 }, 0.14, Enum.EasingStyle.Quad)
    tween(tip.Scale, { Scale = math.max(self.Scale.Scale, 0.75) }, 0.18, Enum.EasingStyle.Back)
end

function Window:_hideTooltip(element)
    local tip = self._tip
    if not tip or not tip.Shown or (element and self._tipOwner ~= element) then
        return
    end
    self._tipOwner = nil
    self._tipHiddenAt = os.clock()
    tip.Shown = false
    tip.Generation = (tip.Generation or 0) + 1
    local generation = tip.Generation
    tween(tip.Holder, { GroupTransparency = 1 }, 0.1, Enum.EasingStyle.Quad)
    task.delay(0.1, function()
        if tip.Generation == generation then
            tip.Holder.Visible = false
        end
    end)
end

function Window:_attachTooltip(element, frame)
    local hovering, token, pressAt = false, 0, nil
    local function begin(delay, touch)
        token += 1
        local mine = token
        task.delay(delay, function()
            if token ~= mine or not hovering or element._destroyed or self._destroyed then
                return
            end
            -- A finger that moved was scrolling, not holding.
            if touch and pressAt and (pointerPosition() - pressAt).Magnitude > 10 then
                return
            end
            self:_showTooltip(element, touch)
        end)
    end
    table.insert(element._listeners, (function()
        local connections = {
            frame.MouseEnter:Connect(function()
                if usingTouch() then
                    return
                end
                hovering = true
                local recent = os.clock() - (self._tipHiddenAt or 0) < 0.35 or self._tipOwner ~= nil
                begin(recent and 0 or 0.45, false)
            end),
            frame.MouseLeave:Connect(function()
                hovering = false
                token += 1
                self:_hideTooltip(element)
            end),
            frame.InputBegan:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.Touch then
                    hovering = true
                    pressAt = pointerPosition()
                    begin(0.5, true)
                end
            end),
            frame.InputEnded:Connect(function(input)
                if input.UserInputType == Enum.UserInputType.Touch then
                    hovering = false
                    token += 1
                    self:_hideTooltip(element)
                end
            end),
        }
        return function()
            for _, connection in ipairs(connections) do
                connection:Disconnect()
            end
        end
    end)())
end

-- While dragging, a stand-in follows the pointer while the window stays put,
-- and the window glides into its spot on release. The look is the player's
-- Drag Style; "Off" drags the window itself.
Library.DragStyles = { "Outline", "Brackets", "Ghost", "Frame", "Off" }

local function makeSkeleton(window)
    local root = window.Root
    local style = window.DragStyle or "Outline"
    local skeleton = create("Frame", {
        AnchorPoint = root.AnchorPoint,
        Position = root.Position,
        Size = UDim2.fromOffset(root.AbsoluteSize.X, root.AbsoluteSize.Y),
        BackgroundColor3 = style == "Ghost" and Theme.Background or Theme.Accent,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 40,
        Parent = window.Gui,
    })
    corner(skeleton, UDim.new(0, 10))
    -- Each part fades from hidden to its shown values, and back on release.
    local parts = {}
    local function part(object, shown)
        local hidden = {}
        for key in pairs(shown) do
            hidden[key] = 1
        end
        table.insert(parts, { Object = object, Shown = shown, Hidden = hidden })
    end
    local function brackets(length, inset)
        for _, spot in ipairs({ Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) }) do
            local at = UDim2.new(spot.X, spot.X == 0 and inset or -inset, spot.Y, spot.Y == 0 and inset or -inset)
            for _, size in ipairs({ UDim2.fromOffset(length, 2), UDim2.fromOffset(2, length) }) do
                local bracket = create("Frame", {
                    AnchorPoint = spot,
                    Position = at,
                    Size = size,
                    BackgroundColor3 = Theme.Accent,
                    BackgroundTransparency = 1,
                    BorderSizePixel = 0,
                    Parent = skeleton,
                })
                corner(bracket, UDim.new(1, 0))
                part(bracket, { BackgroundTransparency = 0 })
            end
        end
    end
    if style == "Brackets" then
        -- Just the four corners of the window, a little longer.
        brackets(22, 0)
    elseif style == "Ghost" then
        -- A see-through copy of the window's panel.
        part(skeleton, { BackgroundTransparency = 0.35 })
        part(stroke(skeleton, Theme.Stroke, 1, 1), { Transparency = 0 })
    elseif style == "Frame" then
        -- A single quiet line, nothing else.
        part(stroke(skeleton, Theme.StrokeHover, 1, 1), { Transparency = 0 })
    else
        -- Outline: a faint accent wash, an outline and corner brackets.
        part(skeleton, { BackgroundTransparency = 0.92 })
        part(stroke(skeleton, Theme.Accent, 1, 1.5), { Transparency = 0.2 })
        brackets(16, 6)
    end
    local scale = create("UIScale", { Scale = 1.02, Parent = skeleton })
    for _, item in ipairs(parts) do
        tween(item.Object, item.Shown, 0.15, Enum.EasingStyle.Quad)
    end
    tween(scale, { Scale = 1 }, 0.25, Enum.EasingStyle.Quint)
    local function fade()
        for _, item in ipairs(parts) do
            tween(item.Object, item.Hidden, 0.2, Enum.EasingStyle.Quad)
        end
        task.delay(0.22, function()
            skeleton:Destroy()
        end)
    end
    return skeleton, fade
end

function Window:_enableDrag()
    local dragging, moved = false, false
    local grabOffset, pressPoint = Vector2.zero, Vector2.zero
    local target = nil
    local skeleton, fadeSkeleton = nil, nil

    local function centre()
        local root = self.Root
        return root.AbsolutePosition + root.AbsoluteSize * root.AnchorPoint - self.Gui.AbsolutePosition
    end

    local function dropSkeleton()
        if not skeleton then
            return
        end
        local spot = Vector2.new(skeleton.Position.X.Offset, skeleton.Position.Y.Offset)
        if self.KeepOnScreen then
            spot = self:_clampedCentre(spot)
        end
        if self._clampTween then
            self._clampTween:Cancel()
        end
        self._clampTween = tween(self.Root, { Position = UDim2.fromOffset(spot.X, spot.Y) }, 0.3, Enum.EasingStyle.Quint)
        fadeSkeleton()
        skeleton, fadeSkeleton = nil, nil
    end

    table.insert(self._connections, UserInputService.InputBegan:Connect(function(input)
        if not isPress(input) then
            return
        end
        if not self.Open or not self.Root.Visible then
            return
        end
        local point = pointerPosition()
        if self._resizeActive or (self._grip and pointInside(point, self._grip)) then
            return
        end
        if not pointInside(point, self.Body) or self:_overControl(point) then
            return
        end
        if self._clampTween then
            self._clampTween:Cancel()
            self._clampTween = nil
        end
        dragging, moved = true, false
        pressPoint = point
        grabOffset = point - centre()
    end))

    table.insert(self._connections, UserInputService.InputEnded:Connect(function(input)
        if not dragging then
            return
        end
        if isPress(input) then
            dragging = false
            target = nil
            if skeleton then
                dropSkeleton()
            else
                self:_clampToScreen()
            end
        end
    end))

    table.insert(self._frameSteps, function(deltaTime)
        if not dragging then
            return
        end
        local point = pointerPosition()
        if not moved and (point - pressPoint).Magnitude > 3 then
            moved = true
            if self.DragSkeleton then
                skeleton, fadeSkeleton = makeSkeleton(self)
            end
        end
        if not moved then
            return
        end
        -- Hidden or minimized mid-drag: land it where the outline is.
        if skeleton and (not self.Open or not self.Root.Visible) then
            dragging = false
            dropSkeleton()
            return
        end
        target = point - grabOffset
        local alpha = 1 - math.exp(-deltaTime * 45)
        if skeleton then
            local current = Vector2.new(skeleton.Position.X.Offset, skeleton.Position.Y.Offset)
            local step = current:Lerp(target, alpha)
            skeleton.Position = UDim2.fromOffset(step.X, step.Y)
        else
            local step = centre():Lerp(target, alpha)
            self.Root.Position = UDim2.fromOffset(step.X, step.Y)
        end
    end)
end

-- One of Library.DragStyles; anything else falls back to "Outline".
-- Returns the style it settled on.
function Window:SetDragStyle(style)
    style = table.find(Library.DragStyles, style) and style or "Outline"
    self.DragStyle = style
    self.DragSkeleton = style ~= "Off"
    return style
end

function Window:GetDragStyle()
    return self.DragStyle
end

-- How the minimized island shows the session card: opening it while
-- hovered, or keeping it open the whole time it's minimized.
Library.IslandStyles = { "Show on Hover", "Always Show" }

-- One of Library.IslandStyles; anything else falls back to "Show on Hover".
-- Returns the style it settled on.
function Window:SetIslandStyle(style)
    style = table.find(Library.IslandStyles, style) and style or "Show on Hover"
    self.IslandStyle = style
    if self._islandSettle then
        self._islandSettle()
    end
    return style
end

function Window:GetIslandStyle()
    return self.IslandStyle
end

-- The older on/off switch: off is the "Off" style, on brings back the
-- default style if it was off.
function Window:SetDragSkeleton(enabled)
    if enabled == false then
        self:SetDragStyle("Off")
    elseif self.DragStyle == "Off" or not self.DragStyle then
        self:SetDragStyle("Outline")
    end
end

-- The sidebar's divider is a grab strip: dragging it sets the rail's width,
-- kept between a usable minimum and enough room for the content.
function Window:_sidebarResize(sidebar, width)
    local divider = sidebar:FindFirstChild("Divider")
    local want = width
    local function apply(value, remember)
        if remember ~= false then
            want = value
        end
        local room = self.Body.AbsoluteSize.X / self.Scale.Scale - 300
        value = math.floor(math.clamp(value, 150, math.max(math.min(300, room), 150)))
        self.SidebarWidth = value
        sidebar.Size = UDim2.new(0, value, 1, 0)
        self.Content.Position = UDim2.fromOffset(value + 1, 0)
        self.Content.Size = UDim2.new(1, -(value + 1), 1, 0)
    end
    self.SetSidebarWidth = function(_, value)
        apply(tonumber(value) or SIDEBAR_WIDTH)
    end
    apply(width)
    local grip = create("TextButton", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, 0, 0, 0),
        Size = UDim2.new(0, 6, 1, 0),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
        ZIndex = 6,
        Parent = sidebar,
    })
    grip:SetAttribute("NoDrag", true)
    local dragging, startX, startWidth = false, 0, width
    local function light(on)
        if divider then
            tween(divider, { BackgroundColor3 = on and Theme.Accent or Theme.Stroke }, 0.15)
        end
    end
    grip.MouseEnter:Connect(function()
        light(true)
    end)
    grip.MouseLeave:Connect(function()
        if not dragging then
            light(false)
        end
    end)
    grip.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging, startX, startWidth = true, input.Position.X, self.SidebarWidth
            want = startWidth
            light(true)
        end
    end)
    self:_listen("Changed", function(input)
        if dragging and isMove(input) then
            apply(startWidth + (input.Position.X - startX) / self.Scale.Scale)
        end
    end)
    self:_listen("Ended", function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
            dragging = false
            light(false)
        end
    end)
    -- Shrinking the window pulls an over-wide rail back in.
    self.Body:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
        if not dragging then
            apply(want, false)
        end
    end)
end

-- See-through window: the body and sidebar let the game show through, and the
-- shadow lightens so it doesn't smudge behind them.
function Window:SetTransparent(enabled)
    self.Transparent = enabled == true
    local on = self.Transparent
    self._shadowRest = on and 0.85 or 0.6
    tween(self.Body, { BackgroundTransparency = on and 0.35 or 0 }, 0.25)
    -- See-through, the rail stays a touch more solid than the body so the
    -- tabs keep their contrast; over a background image it lets more through.
    local railAlpha = on and 0.5 or (self.Background and 0.45 or self:_feathersInside() and 0.35 or 0)
    tween(self.SidebarFill, { BackgroundTransparency = railAlpha }, 0.25)
    if self.Open and not self.Minimized and self.Root.Visible then
        tween(self.Shadow, { ImageTransparency = self._shadowRest }, 0.25)
    end
end

local function orderedChildren(parent)
    local children = {}
    for _, child in ipairs(parent:GetChildren()) do
        if child:IsA("GuiObject") then
            table.insert(children, child)
        end
    end
    table.sort(children, function(a, b)
        return a.LayoutOrder < b.LayoutOrder
    end)
    return children
end

local function popIn(object, delay, force)
    if not object.Visible and not force then
        return
    end
    object.Visible = false
    task.delay(delay, function()
        if not object.Parent then
            return
        end
        local scaleObject = create("UIScale", { Scale = 0.94, Parent = object })
        object.Visible = true
        tween(scaleObject, { Scale = 1 }, 0.4, Enum.EasingStyle.Back)
        task.delay(0.4, function()
            scaleObject:Destroy()
        end)
    end)
end

function Window:_revealCards(tab, baseDelay)
    local container = tab.CurrentSubTab or tab
    if container._revealed then
        return
    end
    container._revealed = true
    local index = 0
    local function reveal(object)
        popIn(object, (baseDelay or 0) + index * 0.035)
        index += 1
    end
    local columns = container._columnSet
    for _, child in ipairs(orderedChildren(container.List)) do
        if columns and child == columns.Holder then
            local left, right = orderedChildren(columns.Left), orderedChildren(columns.Right)
            for row = 1, math.max(#left, #right) do
                if left[row] then
                    reveal(left[row])
                end
                if right[row] then
                    reveal(right[row])
                end
            end
        else
            reveal(child)
        end
    end
end

function Window:_playIntro(morph)
    if self._introDone or self._destroyed then
        return
    end
    self._introDone = true
    self:_refreshBackdrop(true)
    task.delay(0.4, function()
        self:_refreshToggleButton()
    end)
    -- Build the minimized bar ahead of time so the first minimize doesn't
    -- pay for it mid-click.
    task.delay(1.5, function()
        if not self._destroyed and not self.MiniBar then
            self:_buildMiniBar()
        end
    end)
    -- "Minimize UI on Start": fold into the island once, right after the
    -- first intro of this execution.
    if self:GetMinimizeOnStart() then
        task.delay(0.6, function()
            if not self._destroyed and self.Open and not self.Minimized then
                self:Minimize()
            end
        end)
    end
    local root, shadow, scale = self.Root, self.Shadow, self.Scale
    if self.CurrentTab then
        self:_revealCards(self.CurrentTab, morph and 0.15 or 0.25)
    end
    root.Visible = true
    if morph then
        scale.Scale = self._fitScale or 1
        root.Position = UDim2.fromScale(0.5, 0.5)
        self:_fade(0, 0.3)
        tween(self.BodyStroke, { Transparency = 0 }, 0.3)
        tween(shadow, { ImageTransparency = 0.6 }, 0.3)
    else
        root.Position = UDim2.new(0.5, 0, 0.5, 24)
        tween(scale, { Scale = self._fitScale or 1 }, 0.5, Enum.EasingStyle.Back)
        tween(root, { Position = UDim2.fromScale(0.5, 0.5) }, 0.5, Enum.EasingStyle.Quint)
        self:_fade(0, 0.35)
        tween(self.BodyStroke, { Transparency = 0 }, 0.35)
    end
    if not morph then
        tween(shadow, { ImageTransparency = 0.6 }, 0.5)
    end

    for index, tab in ipairs(self.Tabs) do
        popIn(tab._button, 0.1 + index * 0.05, true)
    end
    self.Indicator.Visible = false
    task.delay(0.15 + #self.Tabs * 0.05, function()
        if self.CurrentTab then
            self:_placeIndicator(self.CurrentTab)
        end
    end)
end

-- The loading screen's artwork: a hexagon with a feather in front, each drawn
-- dim, lit and glowing. Every layer is a 512px cell of a sheet, and all cells
-- share registration, so the layers stack at the same size and position.
local LoaderArt = {
    -- The commit the art is downloaded from.
    Sha = "321ac030c6bbc0e8c723bb9f74df729e41cc4c32",
    Url = "https://raw.githubusercontent.com/AquaHub-Dev/Messa-Hub/%s/assets/",
    Folder = "FeatherHubAssets",
    -- Bumping the prefix makes everyone download the art again.
    CachePrefix = "v1-",
    Cell = 512,
    Hex = {
        { Name = "HexDim", Sheet = "loader.png", X = 0, Y = 0 },
        { Name = "HexLit", Sheet = "loader.png", X = 1, Y = 0 },
        { Name = "HexGlow", Sheet = "loader-glow.png", X = 0, Y = 0 },
    },
    Feather = {
        { Name = "FeatherDim", Sheet = "loader.png", X = 0, Y = 1 },
        { Name = "FeatherLit", Sheet = "loader.png", X = 1, Y = 1 },
        { Name = "FeatherGlow", Sheet = "loader-glow.png", X = 1, Y = 0 },
    },
    -- Which way each part fills, and where along that gradient its art starts
    -- and ends.
    HEX_ROTATION = -90,
    HEX_FROM = 0.10,
    HEX_TO = 0.90,
    FEATHER_ROTATION = -53,
    FEATHER_FROM = 0.18,
    FEATHER_TO = 0.79,
    ICON_ROTATION = -90,
    ICON_FROM = 0,
    ICON_TO = 1,
    SOFT = 0.05,
    HEX_LAP = 4,
    SWAY_TIME = 5,
    PULSE_TIME = 0.35,
    -- Loading waits at HOLD_AT for the icon set, for at most HOLD_EXTRA
    -- seconds past its duration. Manual loading gives up after MANUAL_IDLE
    -- seconds without a call.
    HOLD_AT = 0.9,
    HOLD_EXTRA = 6,
    MANUAL_IDLE = 60,
    -- A feather flying over from the key window (see LoaderArt.Handoff): how
    -- long the loader waits for its art before calling it off, and for the
    -- landing once claimed. The hexagon grows from HANDOFF_SCALE while the
    -- feather settles and flashes once it is in; the flying picture is still
    -- told where to be for HANDOFF_TAIL after that, while it fades out.
    -- A handoff with Logo = true brings the hexagon too: no growing, no flash.
    HANDOFF_ART = 3,
    HANDOFF_LAND = 4,
    HANDOFF_FLASH = 0.45,
    HANDOFF_TAIL = 0.2,
    HANDOFF_POP = 0.6,
    HANDOFF_SCALE = 0.92,
}

-- The falling feather the key window left behind, or nil. Its Claim(getTarget,
-- onLanded) flies it to the target and reports once; Cancel() fades it out.
-- Logo = true: what flies over is the whole logo, hexagon included.
function LoaderArt.Handoff()
    local ok, handoff = pcall(function()
        local env = getgenv and getgenv() or _G
        local found = env.FeatherHandoff
        return type(found) == "table" and type(found.Claim) == "function" and found or nil
    end)
    return ok and handoff or nil
end

function LoaderArt.CancelHandoff(handoff)
    if handoff then
        -- On its own thread, so nothing in there can hold up the loader.
        task.spawn(pcall, function()
            handoff.Cancel()
        end)
    end
end

-- A NumberSequence through { time, value } knots, given in ascending order.
-- Knots may run past 0..1: they are cut there, and any that would land on top
-- of another are skipped, so the sequence is always one Roblox accepts.
function LoaderArt.Sequence(knots)
    local MIN_GAP = 0.001
    local function valueAt(time)
        if time <= knots[1][1] then
            return knots[1][2]
        end
        for index = 2, #knots do
            local left, right = knots[index - 1], knots[index]
            if time <= right[1] then
                return left[2] + (right[2] - left[2]) * (time - left[1]) / (right[1] - left[1])
            end
        end
        return knots[#knots][2]
    end
    local points = { NumberSequenceKeypoint.new(0, valueAt(0)) }
    local last = 0
    for _, knot in ipairs(knots) do
        if knot[1] > last + MIN_GAP and knot[1] < 1 - MIN_GAP then
            table.insert(points, NumberSequenceKeypoint.new(knot[1], knot[2]))
            last = knot[1]
        end
    end
    table.insert(points, NumberSequenceKeypoint.new(1, valueAt(1)))
    return NumberSequence.new(points)
end

-- Where the soft front starts for a progress of 0..1: just short of the art
-- at 0, on its far edge at 1.
function LoaderArt.Front(progress, from, to)
    return from - LoaderArt.SOFT + progress * (to - from + LoaderArt.SOFT)
end

-- Lit behind the front, clear ahead of it.
function LoaderArt.Fill(progress, from, to)
    if progress <= 0 then
        return LoaderArt.Sequence({ { 0, 1 } })
    elseif progress >= 1 then
        return LoaderArt.Sequence({ { 0, 0 } })
    end
    local front = LoaderArt.Front(progress, from, to)
    return LoaderArt.Sequence({ { front, 0 }, { front + LoaderArt.SOFT, 1 } })
end

-- Only a narrow band at the front shows.
function LoaderArt.Band(progress, from, to)
    local front = LoaderArt.Front(progress, from, to)
    return LoaderArt.Sequence({
        { front - 0.1, 1 },
        { front + LoaderArt.SOFT / 2, 0 },
        { front + LoaderArt.SOFT + 0.03, 1 },
    })
end

-- Signature at the front and the IEND chunk at the back, so neither an error
-- page nor a download that was cut off counts.
function LoaderArt.IsPng(data)
    return type(data) == "string" and data:sub(1, 8) == "\137PNG\r\n\26\n" and data:sub(-8, -5) == "IEND"
end

-- The asset id of a sheet, downloading it the first time. nil when it can't be
-- had: no file functions, no connection. Yields.
function LoaderArt.Load(name)
    LoaderArt.Loaded = LoaderArt.Loaded or {}
    if LoaderArt.Loaded[name] then
        return LoaderArt.Loaded[name]
    end
    local ok, asset = pcall(function()
        local folder = LoaderArt.Folder
        if type(isfolder) == "function" and type(makefolder) == "function" and not isfolder(folder) then
            makefolder(folder)
        end
        local path = folder .. "/" .. LoaderArt.CachePrefix .. name
        if not isfile(path) or not LoaderArt.IsPng(readfile(path)) then
            local data = game:HttpGet(LoaderArt.Url:format(LoaderArt.Sha) .. name)
            assert(LoaderArt.IsPng(data), "loader art download failed")
            writefile(path, data)
        end
        return getcustomasset(path)
    end)
    if ok and type(asset) == "string" and asset ~= "" then
        LoaderArt.Loaded[name] = asset
        return asset
    end
    return nil
end

-- For a window that opens without a loader: nothing will catch the feather.
function Window:_dropHandoff()
    LoaderArt.CancelHandoff(LoaderArt.Handoff())
end

-- Shows the loading card. With opts._preview it plays over the open window and
-- fades away instead of turning into the window (see Window:PlayLoader).
function Window:_showLoader(opts)
    local duration = tonumber(opts.LoadingDuration) or 1.6
    if duration ~= duration then
        duration = 1.6
    end
    local manual = opts._manual == true
    local gui = self.Gui
    -- A compact card: the title, the logo filling up under it, then the
    -- percentage and one status line. Everything but the prompt cards lives in
    -- one canvas group so it can fade as a unit.
    local WIDTH, HEIGHT, PAD, LOGO = 260, 304, 20, 170
    local loader = create("CanvasGroup", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 10),
        Size = UDim2.fromOffset(WIDTH, HEIGHT),
        BackgroundColor3 = Theme.Background,
        -- Clear, so the game shows behind the logo. Only the prompt cards
        -- need something solid to sit on.
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        GroupTransparency = 1,
        ZIndex = 10,
        Parent = gui,
    })
    local solid = false
    local loaderCorner = corner(loader, UDim.new(0, 12))
    local loaderStroke = stroke(loader, Theme.Stroke, 1)
    loaderStroke.Transparency = 1
    local loaderScale = create("UIScale", { Scale = 0.97 * self:_dpi(), Parent = loader })
    local loaderShadow = create("ImageLabel", {
        Position = UDim2.fromOffset(-25, -25),
        Size = UDim2.new(1, 50, 1, 50),
        BackgroundTransparency = 1,
        Image = Assets.Shadow,
        ImageColor3 = Color3.new(0, 0, 0),
        ImageTransparency = 1,
        ScaleType = Enum.ScaleType.Slice,
        SliceCenter = Rect.new(49, 49, 450, 450),
        ZIndex = 0,
        Parent = loader,
    })
    -- A fixed size, so nothing in it shifts while the card changes shape.
    local content = create("CanvasGroup", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(WIDTH, HEIGHT),
        BackgroundTransparency = 1,
        Parent = loader,
    })

    local function line(y, height, props)
        props.Position = UDim2.fromOffset(PAD, y)
        props.Size = UDim2.new(1, -PAD * 2, 0, height)
        props.TextXAlignment = Enum.TextXAlignment.Center
        props.Parent = content
        -- An outline keeps it readable over a bright game.
        props.TextStrokeColor3 = Color3.new(0, 0, 0)
        props.TextStrokeTransparency = props.TextTransparency == 1 and 1 or 0.4
        return label(props)
    end
    local title = tostring(opts.LoadingTitle or opts.Title or "Feather Hub")
    local isHub = title:lower():gsub("%s", "") == "featherhub"
    line(PAD - 4, 22, {
        Text = isHub and '<font color="#B844FB">f</font>eatherhub' or title,
        RichText = isHub,
        TextSize = 19,
        FontFace = Library._brandFont(title, Fonts.Bold),
    })
    local percentLabel = line(222, 36, { Text = "0%", TextSize = 36, FontFace = Fonts.Brand or Fonts.Bold })

    local logo = create("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0, 44 + LOGO / 2),
        Size = UDim2.fromOffset(LOGO, LOGO),
        BackgroundTransparency = 1,
        Parent = content,
    })
    local logoScale = create("UIScale", { Parent = logo })
    local function group(zIndex)
        return create("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            ZIndex = zIndex,
            Parent = logo,
        })
    end
    -- No ImageColor3 here: the default white must stay out of the theme's
    -- reach, or a theme with white text would tint the art.
    local function layer(parent, zIndex, rotation, sequence)
        local image = create("ImageLabel", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            ImageTransparency = 1,
            ScaleType = Enum.ScaleType.Fit,
            ZIndex = zIndex,
            Parent = parent,
        })
        local gradient = rotation and create("UIGradient", {
            Rotation = rotation,
            Transparency = sequence,
            Parent = image,
        })
        return image, gradient
    end
    local empty = LoaderArt.Fill(0, 0, 1)
    local hexGroup, featherGroup, iconGroup = group(1), group(2), group(3)
    local hexDim = layer(hexGroup, 1)
    local hexLit, hexFill = layer(hexGroup, 2, LoaderArt.HEX_ROTATION, empty)
    local hexGlow, hexSpin = layer(hexGroup, 3, 0, LoaderArt.Sequence({ { 0, 0 }, { 0.35, 0.55 }, { 1, 0.92 } }))
    local featherDim = layer(featherGroup, 1)
    local featherLit, featherFill = layer(featherGroup, 2, LoaderArt.FEATHER_ROTATION, empty)
    local featherGlow, featherBand = layer(featherGroup, 3, LoaderArt.FEATHER_ROTATION, empty)
    -- The plain logo, or the script's own icon, stands in for the art.
    local iconDim = layer(iconGroup, 1)
    local iconLit, iconFill = layer(iconGroup, 2, LoaderArt.ICON_ROTATION, empty)
    iconDim.ImageColor3 = Theme.Accent
    iconLit.ImageColor3 = Theme.Accent

    local ended = false
    local startedAt = os.clock()
    local state = { Manual = manual, Live = true, Target = 0, Text = nil, LastCall = startedAt }
    self._loader = state

    -- The status line is two labels that trade places, so a change cross-fades.
    local steps = type(opts.LoadingSteps) == "table" and opts.LoadingSteps
        or not manual and { "preparing interface", "loading icons", "almost there" }
        or {}
    local introText = opts.LoadingText or opts.Subtitle
    if introText == nil and #steps == 0 then
        introText = "loading"
    end
    local statusText = tostring(introText or steps[1])
    local statusAt = startedAt
    local STATUS_Y = 264
    local function statusLine(text, transparency)
        return line(STATUS_Y, 16, {
            Text = text,
            TextSize = 13,
            FontFace = Library._brandFont(text, Fonts.Regular),
            TextColor3 = Theme.Muted,
            TextTransparency = transparency,
        })
    end
    local statusShown, statusSpare = statusLine(statusText, 0), statusLine("", 1)
    local function wantedStatus(progress)
        if state.Text then
            return state.Text
        elseif #steps == 0 then
            return statusText
        end
        -- The intro text gets a share of the bar like any step.
        local lead = introText ~= nil and 1 or 0
        local index = math.min(math.floor(progress * (#steps + lead)) + 1 - lead, #steps)
        return tostring(index < 1 and introText or steps[index])
    end
    local function setStatus(text, now)
        -- Text that changes every frame still gets time to be read.
        if text == statusText or now - statusAt < 0.25 then
            return
        end
        statusText, statusAt = text, now
        statusShown, statusSpare = statusSpare, statusShown
        statusShown.Text = text
        statusShown.FontFace = Library._brandFont(text, Fonts.Regular)
        statusShown.Position = UDim2.fromOffset(PAD, STATUS_Y + 5)
        tween(statusShown, { TextTransparency = 0, TextStrokeTransparency = 0.4, Position = UDim2.fromOffset(PAD, STATUS_Y) }, 0.25)
        tween(statusSpare, { TextTransparency = 1, TextStrokeTransparency = 1 }, 0.18)
    end

    -- Opacity of a layer, written only when it moved enough to see.
    local strengths = {}
    local function setStrength(image, strength)
        local last = strengths[image] or 0
        if strength ~= last and (math.abs(strength - last) > 0.004 or strength == 0 or strength == 1) then
            strengths[image] = strength
            image.ImageTransparency = 1 - strength
        end
    end

    local customIcon = opts.Icon ~= nil and opts.Icon ~= false
    local artState = customIcon and "none" or "loading"
    local artAlpha, featherAlpha, iconAlpha = 0, 0, 0
    local shown, painted, percentShown = 0, 0, 0
    local pulseAt = nil

    -- With a feather on its way from the key window, loading waits at 0%:
    -- "art" until the logo is on screen, "land" until the feather is in it.
    -- nil is plain loading.
    local handoff = not opts._preview and LoaderArt.Handoff() or nil
    local stage, stageAt, claimedAt, landedAt = handoff and "art" or nil, startedAt, nil, nil
    local swayAt = startedAt
    -- The key window shows the hexagon itself, feather and all, so none of
    -- ours may show until its picture is in place.
    local whole = handoff ~= nil and handoff.Logo == true
    local fadeIn = nil
    if handoff and not whole then
        hexGroup.Size = UDim2.fromScale(LoaderArt.HANDOFF_SCALE, LoaderArt.HANDOFF_SCALE)
    end

    local function paint(now, deltaTime)
        local time = now - startedAt
        local percent = math.floor(shown * 100 + 0.0001)
        if percent ~= percentShown then
            percentShown = percent
            percentLabel.Text = percent .. "%"
        end

        local pulse = pulseAt and math.sin(math.pi * math.clamp((now - pulseAt) / LoaderArt.PULSE_TIME, 0, 1)) or 0
        if pulseAt then
            logoScale.Scale = 1 + 0.08 * pulse
        end

        -- Cached art is there within a moment, so the stand-in waits briefly
        -- rather than flashing up in front of it.
        local fade = deltaTime / 0.3
        if artState == "ready" and not (whole and stage) then
            artAlpha = math.min(artAlpha + fade, 1)
            iconAlpha = math.max(iconAlpha - fade, 0)
        elseif not stage and (artState == "none" or time > 0.2) then
            iconAlpha = math.min(iconAlpha + fade, 1)
        end
        if not stage then
            featherAlpha = math.min(featherAlpha + fade, artAlpha)
        end

        if shown ~= painted and (math.abs(shown - painted) >= 0.002 or shown >= 1) then
            painted = shown
            hexFill.Transparency = LoaderArt.Fill(shown, LoaderArt.HEX_FROM, LoaderArt.HEX_TO)
            featherFill.Transparency = LoaderArt.Fill(shown, LoaderArt.FEATHER_FROM, LoaderArt.FEATHER_TO)
            iconFill.Transparency = LoaderArt.Fill(shown, LoaderArt.ICON_FROM, LoaderArt.ICON_TO)
            -- Full, the glow covers the whole feather, for the closing flash.
            featherBand.Transparency = shown >= 1 and LoaderArt.Fill(1, 0, 1)
                or LoaderArt.Band(shown, LoaderArt.FEATHER_FROM, LoaderArt.FEATHER_TO)
        end

        setStrength(iconDim, iconAlpha * 0.2)
        setStrength(iconLit, iconAlpha)
        setStrength(hexDim, artAlpha)
        setStrength(hexLit, artAlpha)
        setStrength(featherDim, featherAlpha)
        setStrength(featherLit, featherAlpha)
        if artAlpha > 0 then
            local band = math.min(shown / 0.04, (1 - shown) / 0.08, 1)
            -- The ring's answer to the feather landing: quick to swell, slower to fade.
            local since = landedAt and not whole and math.min((now - landedAt) / LoaderArt.HANDOFF_FLASH, 1)
            local flash = since and since < 1 and 0.95 * math.sin(math.pi * math.sqrt(since)) or 0
            setStrength(hexGlow, artAlpha * math.max(shown * 0.85, pulse, flash))
            setStrength(featherGlow, featherAlpha * math.max(band, pulse * 0.9))
            hexSpin.Rotation = time / LoaderArt.HEX_LAP * 360 % 360
            -- Scale, not offset: offsets are whole pixels and would step.
            local sway = (now - swayAt) / LoaderArt.SWAY_TIME * math.pi * 2
            featherGroup.Rotation = 1.5 * math.sin(sway)
            featherGroup.Position = UDim2.fromScale(0.5 + 0.008 * math.sin(sway), 0.5 + 0.012 * math.sin(sway * 0.7))
        end
        if claimedAt then
            local left = 1 - math.clamp((now - claimedAt) / LoaderArt.HANDOFF_POP, 0, 1)
            local scale = 1 - (1 - LoaderArt.HANDOFF_SCALE) * left * left * left
            hexGroup.Size = UDim2.fromScale(scale, scale)
            claimedAt = left > 0 and claimedAt or nil
        end
    end

    -- Calls the feather off, wherever it is.
    local function dropFeather()
        local dropped = handoff
        stage, handoff = nil, nil
        LoaderArt.CancelHandoff(dropped)
    end
    state.Release = dropFeather

    -- The wait is over, with or without the feather: loading starts here.
    local function startLoading(now)
        startedAt, swayAt = now, now
        dropFeather()
    end

    local function logoTarget()
        local tail = landedAt and os.clock() - landedAt < LoaderArt.HANDOFF_TAIL
        if not (stage or tail) or self._destroyed or not loader.Parent then
            return nil
        end
        local size = logo.AbsoluteSize
        return logo.AbsolutePosition + size / 2, size.X
    end

    -- Takes over from the flying feather: ours shows at once in the same pose,
    -- still empty, and loading starts to fill it from 0%. With the whole logo,
    -- the hexagon appears in that same frame and the card stops fading in, so
    -- nothing looks dimmer than the picture it replaces. A report that comes
    -- after the wait is over is ignored.
    local function featherLanded(landed)
        if stage ~= "land" or self._destroyed or not loader.Parent then
            return
        end
        local now = os.clock()
        if landed ~= true then
            startLoading(now)
            return
        end
        -- It is ours now: nothing left to call off.
        stage, handoff = nil, nil
        landedAt, featherAlpha = now, 1
        if whole then
            artAlpha, iconAlpha = 1, 0
            if fadeIn then
                fadeIn:Cancel()
            end
            loader.GroupTransparency = 0
        end
        startLoading(now)
        paint(now, 0)
    end

    local function claimFeather(now)
        stage, stageAt = "land", now
        claimedAt = not whole and now or nil
        local claim = handoff.Claim
        task.spawn(function()
            local ok, taken = pcall(claim, function()
                local found, centre, size = pcall(logoTarget)
                if found then
                    return centre, size
                end
                return nil
            end, function(landed)
                pcall(featherLanded, landed)
            end)
            if not ok or not taken then
                featherLanded(false)
            end
        end)
    end

    local function stepHandoff(now)
        local waited = now - stageAt
        if stage == "art" then
            if artState == "none" or artState == "loading" and waited >= LoaderArt.HANDOFF_ART then
                hexGroup.Size = UDim2.fromScale(1, 1)
                startLoading(now)
            -- The whole logo is claimed hidden, so there is no fade to wait for.
            elseif artAlpha >= 1 or whole and artState == "ready" then
                claimFeather(now)
            end
        elseif waited >= LoaderArt.HANDOFF_LAND then
            startLoading(now)
        end
    end

    fadeIn = tween(loader, { GroupTransparency = 0 }, 0.45, Enum.EasingStyle.Quint)
    tween(loader, { Position = UDim2.fromScale(0.5, 0.5) }, 0.45, Enum.EasingStyle.Quint)
    tween(loaderScale, { Scale = self:_dpi() }, 0.45, Enum.EasingStyle.Quint)

    local lucideReady = false
    task.spawn(function()
        local icon = customIcon and opts.Icon or Assets.Logo
        local function applyLogo()
            pcall(applyIcon, iconDim, icon, true)
            pcall(applyIcon, iconLit, icon, true)
        end
        -- Only lucide names have to wait for the icon set.
        local named = type(icon) == "string" and not assetId(icon)
        if not named then
            applyLogo()
        end
        loadLucide()
        lucideReady = true
        if named then
            applyLogo()
        end
    end)

    if artState == "loading" then
        task.spawn(function()
            local sheets = {
                ["loader.png"] = LoaderArt.Load("loader.png"),
            }
            if not sheets["loader.png"] then
                artState = "none"
                return
            end
            -- Nice to have: without it the art just doesn't glow.
            sheets["loader-glow.png"] = LoaderArt.Load("loader-glow.png")
            local images = {
                HexDim = hexDim, HexLit = hexLit, HexGlow = hexGlow,
                FeatherDim = featherDim, FeatherLit = featherLit, FeatherGlow = featherGlow,
            }
            if ended then
                return
            end
            local list = {}
            for _, part in ipairs({ LoaderArt.Hex, LoaderArt.Feather }) do
                for _, cell in ipairs(part) do
                    local image = images[cell.Name]
                    image.Image = sheets[cell.Sheet] or ""
                    image.ImageRectOffset = Vector2.new(cell.X, cell.Y) * LoaderArt.Cell
                    image.ImageRectSize = Vector2.new(LoaderArt.Cell, LoaderArt.Cell)
                    table.insert(list, image)
                end
            end
            -- Still waiting for the whole logo: all but unseen, so the pictures
            -- are on screen already and the swap can't blink.
            if whole and stage then
                for _, image in ipairs({ hexDim, hexLit, featherDim, featherLit }) do
                    image.ImageTransparency = 0.995
                end
            end
            -- Fade over once the pictures are decoded, or after a second.
            local function ready()
                if artState == "loading" and not pulseAt then
                    artState = "ready"
                end
            end
            task.delay(1, ready)
            pcall(function()
                game:GetService("ContentProvider"):PreloadAsync(list)
            end)
            ready()
        end)
    end

    local function close()
        task.delay(0.6, function()
            loader:Destroy()
            if self._loader == state then
                self._loader = nil
            end
        end)
    end

    local function finish()
        tween(content, { GroupTransparency = 1 }, 0.18)
        if opts._preview then
            tween(loader, { GroupTransparency = 1, Position = UDim2.new(0.5, 0, 0.5, 10) }, 0.3, Enum.EasingStyle.Quint)
            tween(loaderStroke, { Transparency = 1 }, 0.2)
            tween(loaderShadow, { ImageTransparency = 1 }, 0.2)
            close()
            task.delay(0.3, function()
                if not self._destroyed then
                    self:Toggle(true)
                end
            end)
            return
        end

        if not solid then
            task.delay(0.18, function()
                self:_playIntro()
            end)
            close()
            return
        end

        local fit = (self._fitScale or 1) / self:_dpi()
        local target = self.Root.Size
        tween(loader, {
            Size = UDim2.fromOffset(target.X.Offset * fit, target.Y.Offset * fit),
            Position = UDim2.fromScale(0.5, 0.5),
        }, 0.5, Enum.EasingStyle.Quint)
        tween(loaderCorner, { CornerRadius = UDim.new(0, Library._radius(10)) }, 0.5, Enum.EasingStyle.Quint)
        tween(loaderScale, { Scale = self:_dpi() }, 0.5, Enum.EasingStyle.Quint)

        task.delay(0.28, function()
            self:_playIntro(true)
            tween(loader, { GroupTransparency = 1 }, 0.25)
            tween(loaderStroke, { Transparency = 1 }, 0.2)
            tween(loaderShadow, { ImageTransparency = 1 }, 0.2)
        end)
        close()
    end

    -- Prompt cards (unsupported executor, custom disclaimers): the logo gives
    -- way to one card at a time, each with Exit and Continue, before the
    -- window opens.
    local function hideBar()
        solid = true
        tween(content, { GroupTransparency = 1 }, 0.18)
        tween(loader, { BackgroundTransparency = 0 }, 0.25)
        tween(loaderStroke, { Transparency = 0 }, 0.25)
        tween(loaderShadow, { ImageTransparency = 0.55 }, 0.4)
    end

    local function showCard(info, onContinue)
        local WIDTH, PAD, MAX_BODY = 360, 24, 220
        local tone = info.Color or Theme.Accent
        -- Fixed width from the start, so the body wraps at its final width
        -- while the loader is still resizing.
        local warnCard = create("CanvasGroup", {
            AnchorPoint = Vector2.new(0.5, 0),
            Position = UDim2.fromScale(0.5, 0),
            Size = UDim2.new(0, WIDTH, 1, 0),
            BackgroundTransparency = 1,
            GroupTransparency = 1,
            ZIndex = 5,
            Parent = loader,
        })
        local badge = create("Frame", {
            Position = UDim2.fromOffset(PAD, PAD),
            Size = UDim2.fromOffset(44, 44),
            BackgroundColor3 = tone,
            BackgroundTransparency = 0.86,
            BorderSizePixel = 0,
            Parent = warnCard,
        })
        corner(badge, UDim.new(0, 12))
        stroke(badge, tone, 1).Transparency = 0.6
        local badgeIcon = create("ImageLabel", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(22, 22),
            BackgroundTransparency = 1,
            ImageColor3 = tone,
            ScaleType = Enum.ScaleType.Fit,
            Parent = badge,
        })
        applyIcon(badgeIcon, info.Icon or "info")
        label({
            Position = UDim2.fromOffset(PAD + 58, info.Subtitle and PAD + 3 or PAD + 12),
            Size = UDim2.new(1, -(PAD * 2 + 58), 0, 20),
            Text = info.Title,
            TextSize = 17,
            Parent = warnCard,
        })
        if info.Subtitle then
            label({
                Position = UDim2.fromOffset(PAD + 58, PAD + 25),
                Size = UDim2.new(1, -(PAD * 2 + 58), 0, 16),
                Text = tostring(info.Subtitle),
                TextSize = 13,
                TextColor3 = tone,
                Parent = warnCard,
            })
        end
        -- Long text scrolls past MAX_BODY instead of pushing the card off screen.
        local scroller = create("ScrollingFrame", {
            Position = UDim2.fromOffset(PAD, PAD + 60),
            Size = UDim2.new(1, -PAD * 2, 0, 16),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ScrollBarThickness = TOUCH and 4 or 3,
            ScrollBarImageColor3 = Theme.Accent,
            ScrollBarImageTransparency = 0.4,
            ScrollingDirection = Enum.ScrollingDirection.Y,
            CanvasSize = UDim2.new(),
            Parent = warnCard,
        })
        local body = label({
            Size = UDim2.new(1, -8, 0, 0),
            Text = tostring(info.Text),
            TextSize = 13,
            FontFace = Fonts.Regular,
            TextColor3 = Theme.Muted,
            TextWrapped = true,
            TextTruncate = Enum.TextTruncate.None,
            TextYAlignment = Enum.TextYAlignment.Top,
            Parent = scroller,
        })
        local row = create("Frame", {
            AnchorPoint = Vector2.new(0, 1),
            Position = UDim2.new(0, PAD, 1, -PAD + 4),
            Size = UDim2.new(1, -PAD * 2, 0, 34),
            BackgroundTransparency = 1,
            Parent = warnCard,
        })
        create("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            HorizontalAlignment = Enum.HorizontalAlignment.Right,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 8),
            Parent = row,
        })

        -- Don't ask again: only offered when Continue is, and the executor
        -- can write the file that remembers it.
        local remember = false
        local rememberRow = nil
        if not info.Block and info.RememberText and UnsupportedSkip.Available() then
            local boxSize = TOUCH and 20 or 16
            rememberRow = create("TextButton", {
                AnchorPoint = Vector2.new(0, 1),
                Position = UDim2.new(0, PAD, 1, -PAD + 4 - 34 - 12),
                Size = UDim2.new(1, -PAD * 2, 0, TOUCH and 28 or 22),
                BackgroundTransparency = 1,
                Text = "",
                AutoButtonColor = false,
                Parent = warnCard,
            })
            local box = create("Frame", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.fromScale(0, 0.5),
                Size = UDim2.fromOffset(boxSize, boxSize),
                BackgroundColor3 = Theme.Surface2,
                BorderSizePixel = 0,
                Parent = rememberRow,
            })
            corner(box, UDim.new(0, 4))
            local boxStroke = stroke(box, Theme.Stroke, 1)
            local check = create("ImageLabel", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.fromOffset(boxSize - 4, boxSize - 4),
                BackgroundTransparency = 1,
                ImageColor3 = Theme.AccentDark,
                ImageTransparency = 1,
                ScaleType = Enum.ScaleType.Fit,
                Parent = box,
            })
            applyIcon(check, "check")
            local rememberLabel = label({
                Position = UDim2.fromOffset(boxSize + 8, 0),
                Size = UDim2.new(1, -(boxSize + 8), 1, 0),
                Text = info.RememberText,
                TextSize = 12,
                FontFace = Fonts.Regular,
                TextColor3 = Theme.Muted,
                Parent = rememberRow,
            })
            rememberRow.MouseEnter:Connect(function()
                tween(boxStroke, { Color = remember and Theme.Accent or Theme.StrokeHover }, 0.12)
                tween(rememberLabel, { TextColor3 = Theme.Text }, 0.12)
            end)
            rememberRow.MouseLeave:Connect(function()
                tween(boxStroke, { Color = remember and Theme.Accent or Theme.Stroke }, 0.2)
                tween(rememberLabel, { TextColor3 = remember and Theme.Text or Theme.Muted }, 0.2)
            end)
            rememberRow.MouseButton1Click:Connect(function()
                remember = not remember
                tween(box, { BackgroundColor3 = remember and Theme.Accent or Theme.Surface2 }, 0.15)
                tween(boxStroke, { Color = remember and Theme.Accent or Theme.Stroke }, 0.15)
                tween(check, { ImageTransparency = remember and 0 or 1 }, 0.15)
                tween(rememberLabel, { TextColor3 = remember and Theme.Text or Theme.Muted }, 0.15)
            end)
        end

        local chosen = false
        local function button(text, primary, order, callback)
            local frame = create("TextButton", {
                Size = UDim2.fromOffset(0, 34),
                AutomaticSize = Enum.AutomaticSize.X,
                BackgroundColor3 = primary and Theme.Accent or Theme.Surface2,
                BackgroundTransparency = primary and 0.12 or 0,
                BorderSizePixel = 0,
                Text = "",
                AutoButtonColor = false,
                LayoutOrder = order,
                Parent = row,
            })
            corner(frame, UDim.new(0, 7))
            local frameStroke = stroke(frame, primary and Theme.Accent or Theme.Stroke, 1)
            frameStroke.Transparency = primary and 0.4 or 0
            padding(frame, 14, 14)
            label({
                Size = UDim2.new(0, 0, 1, 0),
                AutomaticSize = Enum.AutomaticSize.X,
                Text = text,
                TextSize = 13,
                TextColor3 = primary and Theme.AccentDark or Theme.Text,
                TextXAlignment = Enum.TextXAlignment.Center,
                Parent = frame,
            })
            frame.MouseEnter:Connect(function()
                if primary then
                    tween(frame, { BackgroundTransparency = 0 }, 0.12)
                    tween(frameStroke, { Transparency = 0 }, 0.12)
                else
                    tween(frameStroke, { Color = Theme.StrokeHover }, 0.12)
                end
            end)
            frame.MouseLeave:Connect(function()
                if primary then
                    tween(frame, { BackgroundTransparency = 0.12 }, 0.2)
                    tween(frameStroke, { Transparency = 0.4 }, 0.2)
                else
                    tween(frameStroke, { Color = Theme.Stroke }, 0.2)
                end
            end)
            frame.MouseButton1Click:Connect(function()
                if chosen then
                    return
                end
                chosen = true
                callback()
            end)
        end
        if info.ExitText ~= false then
            button(info.ExitText or "Exit", info.Block, 1, function()
                if info.Callback then
                    task.spawn(info.Callback, false)
                end
                tween(loader, { GroupTransparency = 1, Position = UDim2.new(0.5, 0, 0.5, 12) }, 0.25, Enum.EasingStyle.Quint)
                tween(loaderShadow, { ImageTransparency = 1 }, 0.2)
                task.delay(0.25, function()
                    self:Destroy()
                end)
            end)
        end
        if not info.Block then
            button(info.ContinueText or "Continue", true, 2, function()
                if remember and info.Remember then
                    info.Remember()
                end
                if info.Callback then
                    task.spawn(info.Callback, true)
                end
                tween(warnCard, { GroupTransparency = 1 }, 0.15)
                task.delay(0.15, function()
                    warnCard:Destroy()
                    onContinue()
                end)
            end)
        end

        -- The card grows to fit the message, then it fades in. The wrapped
        -- height can land a few frames late (font loading, the scroller's
        -- layout), so the card refits whenever it changes.
        local laidOut = false
        -- TextBounds of wrapped text stops at the label's current height, so
        -- the card would fit to its own clipped text; the full wrapped height
        -- is measured at the body's width instead.
        local function measure()
            local ok, size = pcall(function()
                local params = Instance.new("GetTextBoundsParams")
                params.Text = body.Text
                params.Font = body.FontFace
                params.Size = body.TextSize
                params.Width = WIDTH - PAD * 2 - 8
                return game:GetService("TextService"):GetTextBoundsAsync(params)
            end)
            return ok and size and math.ceil(size.Y) + 2 or body.TextBounds.Y
        end
        local function fit(duration)
            local textHeight = math.max(measure(), 16)
            local bodyHeight = math.min(textHeight, MAX_BODY)
            body.Size = UDim2.new(1, -8, 0, textHeight)
            scroller.Size = UDim2.new(1, -PAD * 2, 0, bodyHeight)
            scroller.CanvasSize = UDim2.fromOffset(0, textHeight)
            local height = PAD + 60 + bodyHeight + 18 + 34 + PAD - 4
            if rememberRow then
                height += rememberRow.Size.Y.Offset + 10
            end
            tween(loader, { Size = UDim2.fromOffset(WIDTH, height) }, duration, Enum.EasingStyle.Quint)
        end
        body:GetPropertyChangedSignal("TextBounds"):Connect(function()
            if laidOut and loader.Parent and warnCard.Parent then
                fit(0.2)
            end
        end)
        task.delay(0.15, function()
            if not loader.Parent then
                return
            end
            laidOut = true
            fit(0.35)
            task.delay(0.12, function()
                tween(warnCard, { GroupTransparency = 0 }, 0.3)
                badge.Size = UDim2.fromOffset(34, 34)
                badge.Position = UDim2.fromOffset(PAD + 5, PAD + 5)
                tween(badge, { Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(PAD, PAD) }, 0.45, Enum.EasingStyle.Back)
            end)
        end)
    end

    local function runPrompts(queue, index)
        if not loader.Parent then
            return
        end
        local info = queue[index]
        if not info then
            finish()
            return
        end
        showCard(info, function()
            runPrompts(queue, index + 1)
        end)
    end

    -- One loop drives all of it, and goes as soon as the loader is full, or
    -- with the window if that is destroyed first.
    local connection
    local function stop()
        ended = true
        state.Live = false
        connection:Disconnect()
        local index = table.find(self._connections, connection)
        if index then
            table.remove(self._connections, index)
        end
    end
    connection = RunService.RenderStepped:Connect(function(deltaTime)
        if ended then
            return
        end
        if self._destroyed or not loader.Parent then
            dropFeather()
            stop()
            return
        end
        local now = os.clock()
        if stage then
            stepHandoff(now)
        end
        local time = now - startedAt
        -- A long frame while the script builds its tabs shouldn't jump the fill.
        deltaTime = math.min(deltaTime, 1 / 15)
        if manual then
            if now - state.LastCall >= LoaderArt.MANUAL_IDLE then
                state.Target = 1
            end
        elseif not stage then
            local limit = (lucideReady or time >= duration + LoaderArt.HOLD_EXTRA) and 1 or LoaderArt.HOLD_AT
            state.Target = math.max(state.Target, math.min(duration > 0 and time / duration or 1, limit))
        end
        local gap = state.Target - shown
        if gap > 0 and not stage then
            shown = math.min(state.Target, shown + math.max(gap * (1 - math.exp(-8 * deltaTime)), 0.3 * deltaTime))
        end
        if shown >= 1 and not pulseAt then
            pulseAt = now
            state.Live = false
        end
        setStatus(wantedStatus(shown), now)
        paint(now, deltaTime)
        if pulseAt and now - pulseAt >= LoaderArt.PULSE_TIME then
            stop()
            if opts._prompts then
                hideBar()
                runPrompts(opts._prompts, 1)
            else
                finish()
            end
        end
    end)
    table.insert(self._connections, connection)
end

-- With Loading = { Manual = true } the script fills the loader itself:
-- fraction runs 0..1 and never goes back, text replaces the status line, and
-- the window opens at 1. Returns whether it was applied; without a manual
-- loader on screen it does nothing.
function Window:SetLoadingProgress(fraction, text)
    local state = self._loader
    if not state or not state.Manual or not state.Live or self._destroyed then
        return false
    end
    fraction = tonumber(fraction)
    if fraction ~= fraction then
        fraction = nil
    end
    if fraction == nil and text == nil then
        return false
    end
    if fraction then
        state.Target = math.max(state.Target, math.clamp(fraction, 0, 1))
    end
    if text ~= nil then
        state.Text = tostring(text)
    end
    state.LastCall = os.clock()
    return true
end

-- Plays the loading animation over the open window, as a preview. Returns
-- false while a loader is already showing or the window isn't open.
function Window:PlayLoader()
    if self._loader or self._destroyed or not self._introDone or not self.Open or self.Minimized then
        return false
    end
    local opts = table.clone(self._loaderOpts)
    opts._prompts, opts._manual, opts._preview = nil, nil, true
    -- The loader is see-through, so the window steps aside while it plays.
    self:Toggle(false)
    self:_showLoader(opts)
    return true
end

function Window:_fitToScreen(instant)
    local viewport = self.Gui.AbsoluteSize
    if viewport.X == 0 or viewport.Y == 0 then
        return
    end
    self:_refreshDpi()
    -- Phones: shrinking the whole window to fit leaves the text too small to
    -- read, so it gets shorter and narrower first and keeps near full scale.
    if TOUCH and self._autoSize and not self._resizeActive then
        self.Root.Size = Library._touchSize(self._designSize, viewport, self._uiScale or 1, self._minSize)
    end
    local size = self.Root.Size
    -- The player's UI scale, times the adaptive factor for this screen, shrunk
    -- further when the window wouldn't fit.
    local wanted = (self._uiScale or 1) * (self._adaptive ~= false and Library._adaptiveFactor(viewport) or 1)
    local scale = math.min(wanted, (viewport.X - 24) / math.max(size.X.Offset, 1), (viewport.Y - 24) / math.max(size.Y.Offset, 1))
    self._fitScale = math.max(scale, 0.45)
    if self._introDone and self.Open then
        if instant then
            self.Scale.Scale = self._fitScale
        else
            tween(self.Scale, { Scale = self._fitScale }, 0.2)
        end
    end
end

-- The window size for a touch screen: the script's own size, cut down to what
-- the screen can show at 90% scale (times the player's UI scale), within MinSize.
function Library._touchSize(design, viewport, uiScale, minSize)
    local readable = 0.9 * uiScale
    local function side(full, room, least)
        return math.floor(math.max(math.min(full, (room - 24) / readable), math.min(full, least)))
    end
    return UDim2.fromOffset(side(design.X, viewport.X, minSize.X), side(design.Y, viewport.Y, minSize.Y))
end

-- Auto DPI: everything is drawn for a 1080p screen and grows on sharper ones
-- (2x on 4K) or shrinks a little on small laptops, so it covers about the same
-- share of any screen. 1080p-class screens, windowed or with the topbar inset,
-- stay at exactly 1. Roblox already measures phones and tablets in points, so
-- phones stay at 1 as well and only big tablets grow.
function Library._adaptiveFactor(viewport)
    if TOUCH then
        local factor = math.min(viewport.X / 1100, viewport.Y / 760)
        return factor < 1.1 and 1 or math.min(math.floor(factor * 20 + 0.5) / 20, 1.4)
    end
    local factor = math.min(viewport.X / 1920, viewport.Y / 1020)
    if factor > 0.9 and factor < 1.15 then
        return 1
    end
    return math.clamp(math.floor(factor * 20 + 0.5) / 20, 0.85, 2)
end

-- The same factor for what sits outside the window (loading screen, island,
-- notifications, floating buttons). These are small, so they never shrink.
function Window:_dpi()
    local viewport = self.Gui.AbsoluteSize
    if self._adaptive == false or viewport.X == 0 or viewport.Y == 0 then
        return 1
    end
    return math.max(Library._adaptiveFactor(viewport), 1)
end

-- Runs apply(dpi) now and again whenever the factor changes.
function Window:_onDpi(apply)
    self._dpiListeners = self._dpiListeners or {}
    table.insert(self._dpiListeners, apply)
    apply(self:_dpi())
end

function Window:_refreshDpi()
    local dpi = self:_dpi()
    if dpi ~= self._dpiShown then
        self._dpiShown = dpi
        for _, apply in ipairs(self._dpiListeners or {}) do
            apply(dpi)
        end
    end
end

function Window:SetAdaptiveSize(enabled)
    self._adaptive = enabled ~= false
    self:_fitToScreen()
    self:_refreshToggleButton()
    task.delay(0.22, function()
        if not self._destroyed then
            self:_clampToScreen()
        end
    end)
end

function Window:GetAdaptiveSize()
    return self._adaptive ~= false
end

Window.SetAutoDPI = Window.SetAdaptiveSize
Window.GetAutoDPI = Window.GetAdaptiveSize

-- UI scale: 0.6 to 1.5 on top of the automatic fit to small screens.
function Window:SetUIScale(value)
    value = math.clamp(tonumber(value) or 1, 0.6, 1.5)
    self.UIScale = value
    self._uiScale = value
    self:_fitToScreen()
    task.delay(0.22, function()
        if not self._destroyed then
            self:_clampToScreen()
        end
    end)
end

function Window:GetUIScale()
    return self._uiScale or 1
end

-- Density: the spacing between cards, groupboxes and rows. Shared by every
-- window, like the theme. Anything built with Library._space follows it.
Library.DensityModes = { Compact = 0.55, Default = 1, Comfortable = 1.45 }
Library.Density = "Default"

-- Small gaps (a groupbox's 2px rows) still move visibly between modes.
function Library._spaced(base, factor)
    if base <= 0 then
        return 0
    end
    return math.max(math.floor(base * factor + (factor - 1) * 4 + 0.5), 0)
end

function Library._space(object, base)
    local factor = Library.DensityModes[Library.Density] or 1
    if object:IsA("UIListLayout") or object:IsA("UIGridLayout") then
        object:SetAttribute("Space", base)
        object.Padding = UDim.new(0, Library._spaced(base, factor))
    elseif object:IsA("UIPadding") then
        -- base is { left, right, top, bottom }
        object:SetAttribute("SpaceL", base[1])
        object:SetAttribute("SpaceR", base[2])
        object:SetAttribute("SpaceT", base[3])
        object:SetAttribute("SpaceB", base[4])
        object.PaddingLeft = UDim.new(0, math.floor(base[1] * math.sqrt(factor) + 0.5))
        object.PaddingRight = UDim.new(0, math.floor(base[2] * math.sqrt(factor) + 0.5))
        object.PaddingTop = UDim.new(0, Library._spaced(base[3], factor))
        object.PaddingBottom = UDim.new(0, Library._spaced(base[4], factor))
    end
    return object
end

function Library:SetDensity(mode)
    if type(mode) == "string" then
        for name in pairs(Library.DensityModes) do
            if name:lower() == mode:lower() then
                mode = name
                break
            end
        end
    end
    if not Library.DensityModes[mode] then
        mode = "Default"
    end
    Library.Density = mode
    for _, window in ipairs(Library.Windows) do
        if window.Gui and window.Gui.Parent then
            for _, object in ipairs(window.Gui:GetDescendants()) do
                local base = object:GetAttribute("Space")
                if base then
                    Library._space(object, base)
                elseif object:GetAttribute("SpaceL") then
                    Library._space(object, {
                        object:GetAttribute("SpaceL"), object:GetAttribute("SpaceR"),
                        object:GetAttribute("SpaceT"), object:GetAttribute("SpaceB"),
                    })
                end
            end
        end
    end
    return mode
end

function Window:SetDensity(mode)
    return Library:SetDensity(mode)
end

function Window:GetDensity()
    return Library.Density
end

-- Nearest centre that keeps the whole window inside the viewport.
function Window:_clampedCentre(centre)
    local viewport = self.Gui.AbsoluteSize
    local half = self.Root.AbsoluteSize / 2
    return Vector2.new(
        math.clamp(centre.X, math.min(half.X, viewport.X / 2), math.max(viewport.X - half.X, viewport.X / 2)),
        math.clamp(centre.Y, math.min(half.Y, viewport.Y / 2), math.max(viewport.Y - half.Y, viewport.Y / 2))
    )
end

function Window:_clampToScreen()
    if not self.KeepOnScreen or self._resizeActive then
        return
    end
    local root = self.Root
    local centre = root.AbsolutePosition + root.AbsoluteSize / 2 - self.Gui.AbsolutePosition
    local clamped = self:_clampedCentre(centre)
    if (clamped - centre).Magnitude > 0.5 then
        self._clampTween = tween(root, { Position = UDim2.fromOffset(clamped.X, clamped.Y) }, 0.25, Enum.EasingStyle.Quint)
    end
end

function Window:_createOpenButton(opts)
    local gui = self.Gui
    local pill = create("TextButton", {
        AnchorPoint = Vector2.new(0.5, 0),
        Position = UDim2.new(0.5, 0, 0, 14),
        Size = UDim2.fromOffset(0, 40),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundColor3 = Theme.Background,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
        ZIndex = 30,
        Parent = gui,
    })
    corner(pill, UDim.new(1, 0))
    stroke(pill, Theme.Stroke)
    padding(pill, 12, 16)
    local icon = create("ImageLabel", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.fromOffset(20, 20),
        BackgroundTransparency = 1,
        ImageColor3 = Theme.Accent,
        ScaleType = Enum.ScaleType.Fit,
        ZIndex = 31,
        Parent = pill,
    })
    applyIcon(icon, opts.Icon or Assets.Logo, true)
    label({
        Position = UDim2.fromOffset(28, 0),
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        Text = opts.Title or "Feather Hub",
        TextSize = 13,
        TextTruncate = Enum.TextTruncate.None,
        ZIndex = 31,
        Parent = pill,
    })
    self.OpenButton = pill
    local pillScale = create("UIScale", { Parent = pill })
    self:_onDpi(function(dpi)
        pillScale.Scale = dpi
    end)

    local dragging, moved = false, false
    local grab = Vector2.zero
    pill.InputBegan:Connect(function(input)
        if isPress(input) then
            dragging = true
            moved = false
            grab = pointerPosition() - pill.AbsolutePosition
        end
    end)
    table.insert(self._connections, UserInputService.InputChanged:Connect(function(input)
        if not dragging then
            return
        end
        if isMove(input) then
            local point = pointerPosition() - grab - gui.AbsolutePosition
            if (point - (pill.AbsolutePosition - gui.AbsolutePosition)).Magnitude > 3 then
                moved = true
            end
            pill.AnchorPoint = Vector2.new(0, 0)
            pill.Position = UDim2.fromOffset(
                math.clamp(point.X, 0, math.max(gui.AbsoluteSize.X - pill.AbsoluteSize.X, 0)),
                math.clamp(point.Y, 0, math.max(gui.AbsoluteSize.Y - pill.AbsoluteSize.Y, 0))
            )
        end
    end))
    table.insert(self._connections, UserInputService.InputEnded:Connect(function(input)
        if dragging and isPress(input) then
            dragging = false
            if not moved then
                self:Toggle()
            end
        end
    end))
end

-- Square floating button that minimizes and restores the window. Shown on
-- touch devices only, or everywhere with Platform = "Both".
function Window:_toggleButtonAllowed()
    return self._toggleEnabled and (TOUCH or self._togglePlatform == "Both")
end

-- On a phone the open window reaches over the button, which would sit on top of
-- the sidebar. The header minimizes the window there, and that brings it back.
function Window:_coversToggleButton()
    if not TOUCH or self.Minimized or not self.Open then
        return false
    end
    local button, root = self.ToggleButton, self.Root
    local buttonCentre = button.AbsolutePosition + button.AbsoluteSize / 2
    local rootCentre = root.AbsolutePosition + root.AbsoluteSize * root.AnchorPoint
    local reach = self:GetSize() * (self._fitScale or 1) * 0.5 + Vector2.one * self._toggleSize * self:_dpi() / 2
    local apart = buttonCentre - rootCentre
    return math.abs(apart.X) < reach.X and math.abs(apart.Y) < reach.Y
end

function Window:_refreshToggleButton()
    local button = self.ToggleButton
    if not button then
        return
    end
    local shown = self._introDone and not self._destroyed and self:_toggleButtonAllowed() and not self:_coversToggleButton()
    if shown and not button.Visible then
        button.Visible = true
        button.Size = UDim2.fromOffset(0, 0)
        tween(button, { Size = UDim2.fromOffset(self._toggleSize, self._toggleSize) }, 0.45, Enum.EasingStyle.Quint)
    elseif not shown then
        button.Visible = false
    end
    -- Folded (window minimized or hidden): the outline takes the accent.
    local folded = self.Minimized or not self.Open
    tween(self._toggleStroke, { Color = folded and Theme.Accent or Theme.Stroke, Transparency = folded and 0.3 or 0 }, 0.35)
    local icon = self._toggleIcon
    tween(icon, { Rotation = folded and 180 or 0 }, 0.5, Enum.EasingStyle.Quint)
    if not icon:GetAttribute("CustomIcon") then
        tween(icon, { ImageColor3 = folded and Theme.Text or Theme.Accent }, 0.35)
    end
end

function Window:_createToggleButton(opts)
    local gui = self.Gui
    local size = tonumber(opts.Size) or (TOUCH and 56 or 50)
    local iconSize = math.floor(size * 0.46)
    self._toggleEnabled = opts.Enabled ~= false
    self._togglePlatform = opts.Platform == "Both" and "Both" or "Mobile"
    self._toggleSize = size
    local button = create("TextButton", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = opts.Position or UDim2.new(0, 18 + size / 2, 0.5, 0),
        Size = UDim2.fromOffset(size, size),
        BackgroundColor3 = Theme.Background,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
        ClipsDescendants = true,
        Visible = false,
        ZIndex = 30,
        Parent = gui,
    })
    corner(button, UDim.new(0, 12))
    local buttonStroke = stroke(button, Theme.Stroke)
    local icon = create("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(iconSize, iconSize),
        BackgroundTransparency = 1,
        ImageColor3 = Theme.Accent,
        ScaleType = Enum.ScaleType.Fit,
        ZIndex = 31,
        Parent = button,
    })
    local buttonScale = create("UIScale", { Parent = button })
    self.ToggleButton = button
    local placed = opts.Position ~= nil
    self:_onDpi(function(dpi)
        buttonScale.Scale = dpi
        if not placed then
            button.Position = UDim2.new(0, (18 + size / 2) * dpi, 0.5, 0)
        end
    end)
    self._toggleStroke = buttonStroke
    self._toggleIcon = icon
    self:SetToggleButtonIcon(opts.Icon or "layout-grid")

    local dragging, moved = false, false
    local grab = Vector2.zero
    button.InputBegan:Connect(function(input)
        if isPress(input) then
            dragging = true
            moved = false
            grab = pointerPosition() - button.AbsolutePosition
            tween(buttonScale, { Scale = 0.94 * self:_dpi() }, 0.18, Enum.EasingStyle.Quint)
        end
    end)
    table.insert(self._connections, UserInputService.InputChanged:Connect(function(input)
        if not dragging or not isMove(input) then
            return
        end
        local point = pointerPosition() - grab - gui.AbsolutePosition
        if (point - (button.AbsolutePosition - gui.AbsolutePosition)).Magnitude > 3 then
            moved = true
        end
        if moved then
            placed = true
            button.AnchorPoint = Vector2.zero
            button.Position = UDim2.fromOffset(
                math.clamp(point.X, 0, math.max(gui.AbsoluteSize.X - button.AbsoluteSize.X, 0)),
                math.clamp(point.Y, 0, math.max(gui.AbsoluteSize.Y - button.AbsoluteSize.Y, 0))
            )
        end
    end))
    table.insert(self._connections, UserInputService.InputEnded:Connect(function(input)
        if not dragging or not isPress(input) then
            return
        end
        dragging = false
        tween(buttonScale, { Scale = self:_dpi() }, 0.4, Enum.EasingStyle.Quint)
        if moved then
            return
        end
        ripple(button)
        if not self.Open then
            self:Toggle(true)
        elseif self.Minimized then
            self:Restore()
        else
            self:Minimize()
        end
    end))
end

function Window:SetToggleButton(enabled)
    self._toggleEnabled = enabled ~= false
    self:_refreshToggleButton()
end

function Window:SetToggleButtonPlatform(platform)
    self._togglePlatform = platform == "Both" and "Both" or "Mobile"
    self:_refreshToggleButton()
end

function Window:SetToggleButtonIcon(icon)
    local image = self._toggleIcon
    if not image then
        return
    end
    image.Image = ""
    applyIcon(image, icon)
    if image.Image == "" then
        applyIcon(image, Assets.Logo)
    end
    if not image:GetAttribute("CustomIcon") then
        tween(image, { ImageColor3 = (self.Minimized or not self.Open) and Theme.Text or Theme.Accent }, 0)
    end
end

function Window:_enableResize(minSize)
    local maxSize = self.MaxSize or Vector2.new(math.huge, math.huge)
    self._minSize = minSize
    local root = self.Root
    local grip = create("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(1, 4, 1, 4),
        Size = UDim2.fromOffset(32, 32),
        BackgroundTransparency = 1,
        Active = true,
        ZIndex = 20,
        Parent = root,
    })
    self._grip = grip
    -- An arc that traces the window's own rounded corner: a rounded square
    -- laid over the corner whose outline fades out away from it, so only the
    -- curve and a short run of each edge show. Faint at rest, accent in use.
    local gripArc = create("Frame", {
        AnchorPoint = Vector2.new(1, 1),
        Position = UDim2.fromOffset(12, 12),
        Size = UDim2.fromOffset(26, 26),
        BackgroundTransparency = 1,
        ZIndex = 20,
        Parent = grip,
    })
    corner(gripArc, UDim.new(0, 10))
    local gripStroke = create("UIStroke", {
        Color = Theme.Muted,
        Thickness = 2,
        Transparency = 0.55,
        Parent = gripArc,
    })
    create("UIGradient", {
        Rotation = 45,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1),
            NumberSequenceKeypoint.new(0.55, 1),
            NumberSequenceKeypoint.new(0.85, 0),
            NumberSequenceKeypoint.new(1, 0),
        }),
        Parent = gripStroke,
    })
    local function lightGrip(on)
        tween(gripStroke, {
            Color = on and Theme.Accent or Theme.Muted,
            Transparency = on and 0 or 0.55,
        }, on and 0.15 or 0.3, Enum.EasingStyle.Quint)
    end

    -- The size follows the pointer through a critically damped spring, so it
    -- glides after the cursor and eases to rest when released instead of
    -- snapping. While resizing, the window is anchored at its top-left corner
    -- so only the right and bottom edges move and nothing jitters on half pixels.
    local STIFFNESS = 20
    local resizing = false
    local startSize = Vector2.zero
    local startPointer = Vector2.zero
    local current = Vector2.zero
    local velocity = Vector2.zero
    local target = Vector2.zero
    local applied = Vector2.zero

    local function readSize()
        return Vector2.new(root.Size.X.Offset, root.Size.Y.Offset)
    end

    local function pin()
        if root.AnchorPoint == Vector2.zero then
            return
        end
        -- A clamp tween still writing centre coordinates would fight the new anchor.
        if self._clampTween then
            self._clampTween:Cancel()
            self._clampTween = nil
        end
        local topLeft = root.AbsolutePosition - self.Gui.AbsolutePosition
        root.AnchorPoint = Vector2.zero
        root.Position = UDim2.fromOffset(topLeft.X, topLeft.Y)
    end

    local function unpin()
        local topLeft = root.AbsolutePosition - self.Gui.AbsolutePosition
        local half = root.AbsoluteSize / 2
        root.AnchorPoint = Vector2.new(0.5, 0.5)
        root.Position = UDim2.fromOffset(topLeft.X + half.X, topLeft.Y + half.Y)
    end

    local function clampSize(size)
        return Vector2.new(
            math.floor(math.clamp(size.X, minSize.X, maxSize.X) + 0.5),
            math.floor(math.clamp(size.Y, minSize.Y, maxSize.Y) + 0.5)
        )
    end

    grip.InputBegan:Connect(function(input)
        if not isPress(input) or not self.Open then
            return
        end
        if not self._resizeActive then
            pin()
            current = readSize()
            velocity = Vector2.zero
            applied = current
        end
        self._resizeActive = true
        self._autoSize = false
        resizing = true
        startSize = current
        startPointer = pointerPosition()
        target = clampSize(startSize)
        lightGrip(true)
    end)
    grip.MouseEnter:Connect(function()
        if not resizing then
            lightGrip(true)
        end
    end)
    grip.MouseLeave:Connect(function()
        if not resizing then
            lightGrip(false)
        end
    end)
    table.insert(self._connections, UserInputService.InputEnded:Connect(function(input)
        if resizing and isPress(input) then
            resizing = false
            lightGrip(false)
        end
    end))

    table.insert(self._frameSteps, function(deltaTime)
        if not self._resizeActive then
            return
        end
        if resizing then
            local delta = (pointerPosition() - startPointer) / self.Scale.Scale
            target = clampSize(startSize + delta)
        end
        local dt = math.min(deltaTime, 1 / 30)
        local decay = math.exp(-STIFFNESS * dt)
        local offset = current - target
        local drift = (velocity + offset * STIFFNESS) * dt
        velocity = (velocity - drift * STIFFNESS) * decay
        current = target + (offset + drift) * decay

        local rounded = Vector2.new(math.floor(current.X + 0.5), math.floor(current.Y + 0.5))
        if rounded ~= applied then
            applied = rounded
            root.Size = UDim2.fromOffset(rounded.X, rounded.Y)
        end

        if not resizing and (current - target).Magnitude < 0.3 and velocity.Magnitude < 3 then
            current = target
            velocity = Vector2.zero
            applied = target
            root.Size = UDim2.fromOffset(target.X, target.Y)
            unpin()
            self._resizeActive = false
            self:_fitToScreen()
            self:_clampToScreen()
        end
    end)
end

-- The window's own size in pixels, before the UI scale and screen fit.
function Window:GetSize()
    return Vector2.new(self.Root.Size.X.Offset, self.Root.Size.Y.Offset)
end

-- Resizes to an exact size, kept within MinSize and MaxSize. Ignored while the
-- player is dragging the grip.
function Window:SetSize(size, instant)
    if typeof(size) == "UDim2" then
        size = Vector2.new(size.X.Offset, size.Y.Offset)
    end
    if typeof(size) ~= "Vector2" or self._resizeActive then
        return
    end
    local minSize = self._minSize or Vector2.zero
    local maxSize = self.MaxSize or Vector2.new(math.huge, math.huge)
    size = Vector2.new(
        math.floor(math.clamp(size.X, minSize.X, maxSize.X) + 0.5),
        math.floor(math.clamp(size.Y, minSize.Y, maxSize.Y) + 0.5)
    )
    self._autoSize = false
    if size == self:GetSize() then
        return
    end
    local duration = (instant or not self.Root.Visible) and 0 or 0.3
    tween(self.Root, { Size = UDim2.fromOffset(size.X, size.Y) }, duration, Enum.EasingStyle.Quint)
    task.delay(duration + 0.02, function()
        if not self._destroyed then
            self:_fitToScreen()
            self:_clampToScreen()
        end
    end)
end

-- Configs are plain JSON, one file per config, in the same shape as a share code:
--   {"Folder":"MyHub","Name":"farm","Version":1,"Config":"{\"AutoFarm\":{\"Value\":true,\"Type\":\"Toggle\"}}"}
-- Config holds the flags as their own JSON string, each one {"Value":...,"Type":...}.
-- Colours are {"Hex":"ff5a5a"}, keybinds are key names, an empty dropdown has no Value.

local CONFIG_VERSION = 1
local LEGACY_SHARE_PREFIX = "airflow:"

local function configPath(self, name)
    return self.ConfigFolder .. "/" .. name .. ".json"
end

local function fileApiAvailable()
    return type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
end

-- Makes every missing folder along the path, so FolderName can be "Hub/Game".
local function ensureFolder(folder)
    if type(isfolder) ~= "function" or type(makefolder) ~= "function" then
        return
    end
    local path = ""
    for segment in tostring(folder):gmatch("[^/\\]+") do
        path = path == "" and segment or path .. "/" .. segment
        if not isfolder(path) then
            makefolder(path)
        end
    end
end

local function colorToHex(color)
    return string.format("%02x%02x%02x",
        math.floor(color.R * 255 + 0.5),
        math.floor(color.G * 255 + 0.5),
        math.floor(color.B * 255 + 0.5))
end

local function colorFromValue(value)
    if type(value) == "table" then
        if type(value.Hex) == "string" then
            value = value.Hex
        elseif type(value[1]) == "number" then
            -- Older configs stored { r, g, b } in 0-1.
            return Color3.new(value[1], value[2] or 0, value[3] or 0)
        end
    end
    if type(value) == "string" then
        local r, g, b = value:match("^%s*#?(%x%x)(%x%x)(%x%x)%s*$")
        if r then
            return Color3.fromRGB(tonumber(r, 16), tonumber(g, 16), tonumber(b, 16))
        end
    end
    return nil
end

local function serializeFlag(element)
    local kind = element._type
    local value = element:Get()
    if type(element._saveValue) == "function" then
        value = element:_saveValue()
    end
    if kind == "Keybind" then
        return { Type = kind, Value = value and value.Name or nil }
    elseif kind == "ColorPicker" then
        return { Type = kind, Value = typeof(value) == "Color3" and { Hex = colorToHex(value) } or nil }
    end
    return { Type = kind, Value = value }
end

local function deserializeFlag(element, entry, silent)
    local kind = element._type
    local value = entry.Value
    if kind == "Keybind" then
        element:Set(type(value) == "string" and Enum.KeyCode[value] or nil, silent)
    elseif kind == "ColorPicker" then
        local color = colorFromValue(value)
        if color then
            element:Set(color, silent)
        end
    elseif kind == "Dropdown" then
        -- A dropdown saved with nothing picked has no Value at all.
        element:Set(value, silent)
    elseif kind == "Toggle" then
        if type(value) == "boolean" then
            element:Set(value, silent)
        end
    elseif kind == "Slider" or kind == "Stepper" or kind == "Progress" then
        local number = tonumber(value)
        if number then
            element:Set(number, silent)
        end
    elseif value ~= nil then
        element:Set(value, silent)
    end
end

local function entryMatches(element, entry)
    return type(entry) == "table" and (entry.Type == nil or entry.Type == element._type)
end

-- Flags a config holds but no element has claimed yet are kept here. They are
-- applied when an element with that flag is created and written back on save,
-- so a config survives elements that only exist some of the time.
local function collectFlags(self)
    local data = {}
    if self and self._pendingFlags then
        for flag, pending in pairs(self._pendingFlags) do
            data[flag] = pending.Entry
        end
    end
    local ignore = self and self._ignoreFlags or {}
    for flag in pairs(ignore) do
        data[flag] = nil
    end
    for flag, element in pairs(Library.Flags) do
        if not ignore[flag] and element._type and type(element.Get) == "function" then
            local ok, entry = pcall(serializeFlag, element)
            if ok then
                data[flag] = entry
            end
        end
    end
    return data
end

-- Values first, switches last: a toggle's callback then starts with the
-- sliders and dropdowns it reads already in place. Override per window with
-- Window:SetLoadingOrder.
Library.LoadingOrder = { "Dropdown", "Slider", "Stepper", "Input", "ColorPicker", "Keybind", "Toggle" }

-- Flags a config never saves or loads, like Obsidian's SaveManager:SetIgnoreIndexes.
function Window:SetIgnoreFlags(flags)
    self._ignoreFlags = self._ignoreFlags or {}
    for _, flag in ipairs(flags or {}) do
        self._ignoreFlags[flag] = true
    end
end

function Window:SetLoadingOrder(order)
    self._loadingOrder = type(order) == "table" and order or nil
end

function Window:_applyFlags(data, silent)
    silent = silent == true
    self._pendingFlags = {}
    local ignore = self._ignoreFlags or {}
    local order = self._loadingOrder or Library.LoadingOrder
    local queue = {}
    for flag, entry in pairs(data) do
        if not ignore[flag] then
            local element = Library.Flags[flag]
            if element and type(element.Set) == "function" then
                if entryMatches(element, entry) then
                    table.insert(queue, { Element = element, Entry = entry, Rank = table.find(order, element._type) or 0 })
                end
            elseif type(entry) == "table" then
                self._pendingFlags[flag] = { Entry = entry, Silent = silent }
            end
        end
    end
    table.sort(queue, function(a, b)
        return a.Rank < b.Rank
    end)
    -- Like Obsidian: each flag is deferred onto its own thread, so a callback
    -- that loops while its toggle is on can't stall the others or the script
    -- that asked for the load.
    for _, item in ipairs(queue) do
        task.defer(function()
            if not item.Element._destroyed and not self._destroyed then
                pcall(deserializeFlag, item.Element, item.Entry, silent)
            end
        end)
    end
end

-- Every flagged element reports here: its starting value becomes its default,
-- and a value waiting from an earlier load is applied once the constructor returns.
function Window:_flagCreated(flag, element)
    local ok, entry = pcall(serializeFlag, element)
    if ok then
        element._defaultEntry = entry
    end
    local pending = self._pendingFlags and self._pendingFlags[flag]
    if not pending then
        return
    end
    task.defer(function()
        if self._pendingFlags[flag] ~= pending or Library.Flags[flag] ~= element or element._destroyed then
            return
        end
        self._pendingFlags[flag] = nil
        if entryMatches(element, pending.Entry) then
            pcall(deserializeFlag, element, pending.Entry, pending.Silent)
        end
    end)
end

-- Anything listening for config changes (the config manager's status line).
function Window:_configChanged()
    for _, handler in ipairs(self._configListeners) do
        safeCall(handler)
    end
end

function Window:OnConfigChanged(handler)
    table.insert(self._configListeners, handler)
    return function()
        local index = table.find(self._configListeners, handler)
        if index then
            table.remove(self._configListeners, index)
        end
    end
end

local function validConfigName(name)
    return type(name) == "string" and name ~= "" and not name:find('[\\/:%*%?"<>|]')
end

local function encodeConfig(self, name, flags)
    return HttpService:JSONEncode({
        Folder = self.ConfigFolder,
        Name = name,
        Version = CONFIG_VERSION,
        Config = HttpService:JSONEncode(flags),
    })
end

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64_INDEX = {}
for index = 1, #B64 do
    B64_INDEX[B64:byte(index)] = index - 1
end

-- Only for reading the old "airflow:<base64>" share codes.
local function base64Decode(text)
    if #text % 4 ~= 0 then
        return nil
    end
    local out = {}
    for index = 1, #text, 4 do
        local n, pad = 0, 0
        for offset = 0, 3 do
            local byte = text:byte(index + offset)
            local value = B64_INDEX[byte]
            if byte == 61 and index + 3 >= #text then
                pad += 1
                value = 0
            elseif value == nil or pad > 0 then
                return nil
            end
            n = n * 64 + value
        end
        if pad > 2 then
            return nil
        end
        local chunk = string.char(bit32.extract(n, 16, 8), bit32.extract(n, 8, 8), bit32.extract(n, 0, 8))
        table.insert(out, chunk:sub(1, 3 - pad))
    end
    return table.concat(out)
end

-- Reads a config file or a pasted code: the JSON above (Config as a string or
-- a table), a bare flag table, or an old "airflow:" code. Returns flags, info.
local function decodeConfig(text)
    text = tostring(text or ""):match("^%s*(.-)%s*$")
    if text:sub(1, #LEGACY_SHARE_PREFIX) == LEGACY_SHARE_PREFIX then
        text = base64Decode((text:sub(#LEGACY_SHARE_PREFIX + 1):gsub("%s", "")))
        if not text then
            return nil, "invalid config code"
        end
    end
    local ok, data = pcall(function()
        return HttpService:JSONDecode(text)
    end)
    if not ok or type(data) ~= "table" then
        return nil, "invalid config code"
    end
    local info = {}
    -- A bare flag table could have a flag named Config, but its entry carries a Type.
    if type(data.Config) == "string" or (type(data.Config) == "table" and data.Config.Type == nil) then
        info.Folder = type(data.Folder) == "string" and data.Folder or nil
        info.Name = type(data.Name) == "string" and data.Name or nil
        info.Version = tonumber(data.Version)
        local flags = data.Config
        if type(flags) == "string" then
            ok, flags = pcall(function()
                return HttpService:JSONDecode(data.Config)
            end)
            if not ok then
                return nil, "invalid config code"
            end
        end
        if type(flags) ~= "table" then
            return nil, "invalid config code"
        end
        data = flags
    end
    for flag, entry in pairs(data) do
        if type(flag) ~= "string" or type(entry) ~= "table" then
            return nil, "invalid config code"
        end
    end
    return data, info
end

local CONFIGS_OFF = "config saving is turned off for this script"

local function writeConfig(self, name, data)
    if not self.ConfigEnabled then
        return false, CONFIGS_OFF
    end
    if not validConfigName(name) then
        return false, "invalid config name"
    end
    if not fileApiAvailable() then
        return false, "file API unavailable"
    end
    local encoded, text = pcall(encodeConfig, self, name, data)
    if not encoded then
        return false, "could not encode config"
    end
    ensureFolder(self.ConfigFolder)
    return pcall(writefile, configPath(self, name), text)
end

local function readConfig(self, name)
    if not fileApiAvailable() then
        return nil, "file API unavailable"
    end
    if not validConfigName(name) then
        return nil, "invalid config name"
    end
    local path = configPath(self, name)
    if not isfile(path) then
        return nil, "no config named " .. tostring(name)
    end
    local ok, text = pcall(readfile, path)
    if not ok or type(text) ~= "string" then
        return nil, "could not read " .. name
    end
    local data, info = decodeConfig(text)
    if not data then
        return nil, "config is not valid JSON"
    end
    return data, info
end

function Window:ConfigExists(name)
    return validConfigName(name) and fileApiAvailable() and isfile(configPath(self, name)) or false
end

function Window:SaveConfig(name)
    name = name or self.ConfigName
    if not name then
        return false, "no config name"
    end
    local ok, err = writeConfig(self, name, collectFlags(self))
    if ok then
        self.ConfigName = name
    end
    return ok, err
end

function Window:LoadConfig(name, silent)
    if not self.ConfigEnabled then
        return false, CONFIGS_OFF
    end
    name = name or self.ConfigName
    if not name then
        return false, "no config name"
    end
    local data, err = readConfig(self, name)
    if not data then
        return false, err
    end
    self:_applyFlags(data, silent)
    self.ConfigName = name
    self.LoadedConfig = name
    self:_configChanged()
    return true
end

function Window:DeleteConfig(name)
    if not self.ConfigEnabled then
        return false, CONFIGS_OFF
    end
    if not fileApiAvailable() or type(delfile) ~= "function" then
        return false, "file API unavailable"
    end
    if not validConfigName(name) then
        return false, "invalid config name"
    end
    local path = configPath(self, name)
    if not isfile(path) then
        return false, "no config named " .. name
    end
    local ok, err = pcall(delfile, path)
    if not ok then
        return false, err
    end
    if self.LoadedConfig == name then
        self.LoadedConfig = nil
    end
    self:_configChanged()
    return true
end

-- Moves the file and anything pointing at it: the loaded name and both autoloads.
function Window:RenameConfig(name, newName)
    if not validConfigName(newName) then
        return false, "invalid config name"
    end
    if name == newName then
        return true
    end
    if self:ConfigExists(newName) then
        return false, newName .. " already exists"
    end
    local data, err = readConfig(self, name)
    if not data then
        return false, err
    end
    local ok
    ok, err = writeConfig(self, newName, data)
    if not ok then
        return false, err
    end
    if type(delfile) == "function" then
        pcall(delfile, configPath(self, name))
    end
    if self.LoadedConfig == name then
        self.LoadedConfig = newName
    end
    if self.ConfigName == name then
        self.ConfigName = newName
    end
    for _, scope in ipairs({ "Global", "Account" }) do
        if self:GetAutoload(scope) == name then
            self:SetAutoload(newName, scope)
        end
    end
    self:_configChanged()
    return true
end

function Window:ListConfigs()
    local names = {}
    if type(listfiles) ~= "function" or type(isfolder) ~= "function" or not isfolder(self.ConfigFolder) then
        return names
    end
    local ok, paths = pcall(listfiles, self.ConfigFolder)
    if not ok or type(paths) ~= "table" then
        return names
    end
    for _, path in ipairs(paths) do
        local name = path:match("([^/\\]+)%.json$")
        if name then
            table.insert(names, name)
        end
    end
    table.sort(names, function(a, b)
        return a:lower() < b:lower()
    end)
    return names
end

-- Puts every flagged element back to the value it was created with.
function Window:ResetConfig(silent)
    self._pendingFlags = {}
    for _, element in pairs(Library.Flags) do
        if element._defaultEntry and type(element.Set) == "function" then
            pcall(deserializeFlag, element, element._defaultEntry, silent == true)
        end
    end
    self:_configChanged()
    return true
end

-- Empties a folder and removes it, one file at a time when the executor has
-- no delfolder or it refuses a folder that still has files in it.
local function wipeFolder(path)
    if type(isfolder) ~= "function" or not isfolder(path) then
        return true
    end
    if type(delfolder) == "function" and pcall(delfolder, path) and not isfolder(path) then
        return true
    end
    if type(listfiles) == "function" then
        local ok, entries = pcall(listfiles, path)
        for _, entry in ipairs(ok and entries or {}) do
            if isfolder(entry) then
                wipeFolder(entry)
            elseif type(delfile) == "function" then
                pcall(delfile, entry)
            end
        end
    end
    if type(delfolder) == "function" then
        pcall(delfolder, path)
    end
    return not isfolder(path)
end

-- Deletes the script's whole workspace folder: configs, themes, the default
-- theme, autoload, settings and the execution count.
function Window:ClearWorkspace()
    if not self.ConfigEnabled then
        return false, CONFIGS_OFF
    end
    local ok = wipeFolder(self.ConfigFolder)
    self.LoadedConfig = nil
    for _, handler in ipairs(self._workspaceListeners or {}) do
        safeCall(handler)
    end
    self:_configChanged()
    return ok
end

-- Share codes are the same JSON a config file holds.

function Window:ExportConfig(name)
    local data, err
    if name then
        data, err = readConfig(self, name)
        if not data then
            return nil, err
        end
    else
        data = collectFlags(self)
        name = self.LoadedConfig or self.ConfigName
    end
    local ok, code = pcall(encodeConfig, self, name, data)
    if not ok then
        return nil, "could not encode config"
    end
    return code
end

-- Reads a code without applying it. Returns flags and { Folder, Name, Version }.
function Window:DecodeConfig(code)
    return decodeConfig(code)
end

-- saveAs: a name to save under, true for the name inside the code, or nil to
-- only apply it. Codes made for another folder are refused unless force is set.
function Window:ImportConfig(code, saveAs, force)
    local data, info = decodeConfig(code)
    if not data then
        return false, info
    end
    if not force and info.Folder and info.Folder ~= self.ConfigFolder then
        return false, "config is for " .. info.Folder
    end
    if saveAs == true then
        saveAs = info.Name
        if not validConfigName(saveAs) then
            return false, "config has no usable name"
        end
    end
    if saveAs then
        local ok, err = writeConfig(self, saveAs, data)
        if not ok then
            return false, err
        end
    end
    self:_applyFlags(data)
    if saveAs then
        self.ConfigName = saveAs
        self.LoadedConfig = saveAs
    end
    self:_configChanged()
    return true, nil, saveAs
end

local function readText(path)
    if not fileApiAvailable() or not isfile(path) then
        return nil
    end
    local ok, text = pcall(readfile, path)
    if ok and type(text) == "string" and text ~= "" then
        return text
    end
    return nil
end

local function removeFile(path)
    if fileApiAvailable() and type(delfile) == "function" and isfile(path) then
        pcall(delfile, path)
    end
end

-- Manager settings (autoload mode) live beside the configs, apart
-- from the flags, so loading a config never changes them.

local function settingsPath(self)
    return self.ConfigFolder .. "/configsettings.txt"
end

function Window:_readConfigSettings()
    local text = readText(settingsPath(self))
    if text then
        local ok, data = pcall(function()
            return HttpService:JSONDecode(text)
        end)
        if ok and type(data) == "table" then
            return data
        end
    end
    return {}
end

function Window:_writeConfigSettings(changes)
    if not self.ConfigEnabled then
        return false, CONFIGS_OFF
    end
    if not fileApiAvailable() then
        return false, "file API unavailable"
    end
    local data = self:_readConfigSettings()
    for key, value in pairs(changes) do
        data[key] = value
    end
    ensureFolder(self.ConfigFolder)
    return pcall(writefile, settingsPath(self), HttpService:JSONEncode(data))
end

-- Autoload: one config name kept next to the configs, either for every
-- account ("Global") or only the local player ("Account").

local function autoloadPath(self, scope)
    if scope == "Account" then
        return self.ConfigFolder .. "/autoload_" .. tostring(LocalPlayer and LocalPlayer.UserId or 0) .. ".txt"
    end
    return self.ConfigFolder .. "/autoload.txt"
end

function Window:GetAutoloadMode()
    return self:_readConfigSettings().AutoloadMode == "Account" and "Account" or "Global"
end

function Window:GetAutoload(scope)
    if scope then
        return readText(autoloadPath(self, scope))
    end
    return readText(autoloadPath(self, "Account")) or readText(autoloadPath(self, "Global"))
end

function Window:SetAutoload(name, scope)
    if not self.ConfigEnabled then
        return false, CONFIGS_OFF
    end
    if not fileApiAvailable() then
        return false, "file API unavailable"
    end
    scope = scope or self:GetAutoloadMode()
    local ok, err = true, nil
    if name == nil or name == "" then
        removeFile(autoloadPath(self, scope))
        if scope == "Global" then
            removeFile(autoloadPath(self, "Account"))
        end
    else
        ensureFolder(self.ConfigFolder)
        ok, err = pcall(writefile, autoloadPath(self, scope), tostring(name))
        if ok and scope == "Global" then
            removeFile(autoloadPath(self, "Account"))
        end
    end
    self:_configChanged()
    return ok, err
end

-- Switching the mode moves the current autoload so only one stays active.
function Window:SetAutoloadMode(mode)
    if not self.ConfigEnabled then
        return false, CONFIGS_OFF
    end
    mode = mode == "Account" and "Account" or "Global"
    if mode == self:GetAutoloadMode() then
        return true
    end
    local current = self:GetAutoload()
    local ok, err = self:_writeConfigSettings({ AutoloadMode = mode })
    if not ok then
        return false, err
    end
    removeFile(autoloadPath(self, mode == "Account" and "Global" or "Account"))
    if current then
        return self:SetAutoload(current, mode)
    end
    self:_configChanged()
    return true
end

-- Minimize UI on Start: kept with the config settings so it applies on the
-- next execution no matter which config loads.
function Window:GetMinimizeOnStart()
    return self:_readConfigSettings().MinimizeOnStart == true
end

function Window:SetMinimizeOnStart(enabled)
    return self:_writeConfigSettings({ MinimizeOnStart = enabled == true })
end

function Window:LoadAutoload(silent)
    if not self.ConfigEnabled then
        return false, CONFIGS_OFF
    end
    if self._autoloaded then
        return false, "autoload already ran"
    end
    self._autoloaded = true
    local name = self:GetAutoload()
    if not name then
        return false, "no autoload config"
    end
    local ok, err = self:LoadConfig(name, silent)
    pcall(self.Notify, self, {
        Title = ok and "Autoload" or "Autoload failed",
        Content = ok and ("Loaded config %q"):format(name) or tostring(err),
        Type = ok and "Success" or "Error",
        Duration = 3,
    })
    return ok, err
end

-- Themes

Library._themeListeners = {}

local function toColor(value)
    if typeof(value) == "Color3" then
        return value
    elseif type(value) == "string" then
        local r, g, b = value:match("^%s*#?(%x%x)(%x%x)(%x%x)%s*$")
        if r then
            return Color3.fromRGB(tonumber(r, 16), tonumber(g, 16), tonumber(b, 16))
        end
    elseif type(value) == "table" then
        local r, g, b = value[1] or value.R, value[2] or value.G, value[3] or value.B
        if tonumber(r) and tonumber(g) and tonumber(b) then
            return Color3.fromRGB(r, g, b)
        end
    end
    return nil
end

local function hexOf(color)
    return string.format("#%02X%02X%02X",
        math.floor(color.R * 255 + 0.5),
        math.floor(color.G * 255 + 0.5),
        math.floor(color.B * 255 + 0.5))
end

-- Coloured text for statuses, metrics, table cells and labels. A theme key
-- used as a tag, <Success>online</Success>, follows theme changes; plain
-- rich text such as <font color="#ff5a5a"> works too. Library.Colorize wraps
-- text for you. Table fields, not locals: the chunk is at Luau's 200 limit.
Library._toneTags = {}
for _, name in ipairs(THEME_KEYS) do
    Library._toneTags[string.lower(name)] = name
end

-- DependsOn rules: "Flag" (its value is on: true, a non-empty pick, a
-- non-zero number), { Flag, Value, Not } (Value may be a list of accepted
-- values; a multi dropdown passes when it holds any of them), a list of rules
-- that must all pass, or a function returning true.
function Library._dependsMet(rule)
    if type(rule) == "function" then
        local ok, result = pcall(rule)
        return ok and result and true or false
    end
    if type(rule) == "string" then
        rule = { Flag = rule }
    end
    if type(rule) ~= "table" then
        return true
    end
    if rule.Flag == nil then
        for _, sub in ipairs(rule) do
            if not Library._dependsMet(sub) then
                return false
            end
        end
        return true
    end
    local element = Library.Flags[rule.Flag]
    local met = false
    if element and type(element.Get) == "function" then
        local ok, value = pcall(element.Get, element)
        if ok then
            if rule.Value ~= nil then
                local wanted = type(rule.Value) == "table" and rule.Value or { rule.Value }
                local values = type(value) == "table" and value or { value }
                for _, item in ipairs(wanted) do
                    if table.find(values, item) then
                        met = true
                        break
                    end
                end
            else
                met = value == true
                    or (type(value) == "number" and value ~= 0)
                    or (type(value) == "string" and value ~= "")
                    or (type(value) == "table" and next(value) ~= nil)
                    or typeof(value) == "EnumItem"
                    or typeof(value) == "Color3"
            end
        end
    end
    if rule.Not then
        met = not met
    end
    return met
end

function Library._applyDepends(element, force)
    local met = element._dependsOn == nil or Library._dependsMet(element._dependsOn)
    if met == element._dependsMet and not force then
        return
    end
    element._dependsMet = met
    local mode = string.lower(tostring(element._dependsMode or "Hide"))
    if mode == "disable" then
        if element._dependHidden then
            Library._setDependHidden(element, false)
        end
        element._dependDisabled = not met
        Library._setDisabled(element, element._frame, element.Disabled)
    else
        if element._dependDisabled then
            element._dependDisabled = false
            Library._setDisabled(element, element._frame, element.Disabled)
        end
        Library._setDependHidden(element, not met)
    end
end

function Library._setDependHidden(element, hidden)
    hidden = hidden == true
    if hidden == (element._dependHidden == true) then
        return
    end
    element._dependHidden = hidden
    if hidden then
        if element._onHide then
            element._onHide()
        end
        if element.Open and type(element.SetOpen) == "function" then
            element:SetOpen(false)
        end
    end
    local frame = element._frame
    if frame then
        frame.Visible = element._userVisible ~= false and not hidden
    end
    if element._window then
        element._window._controlsDirty = true
    end
end

-- Rules are checked ten times a second, so they follow config loads and
-- changes made from code as well as clicks.
function Library._watchDepends(window, element)
    if not window._dependents then
        window._dependents = {}
        local last = 0
        window:_listen("Render", function()
            local now = os.clock()
            if now - last < 0.1 then
                return
            end
            last = now
            local list = window._dependents
            for index = #list, 1, -1 do
                local item = list[index]
                if item._destroyed then
                    table.remove(list, index)
                elseif item._dependsOn ~= nil then
                    Library._applyDepends(item)
                end
            end
        end)
    end
    if not table.find(window._dependents, element) then
        table.insert(window._dependents, element)
    end
    Library._applyDepends(element, true)
end

-- SetDisabled(true) or a DependsOn rule in "Disable" mode dims the element
-- under a cover that swallows clicks; either one keeps it disabled.
function Library._setDisabled(element, frame, disabled)
    element.Disabled = disabled == true
    if not frame then
        return
    end
    local off = element.Disabled or element._dependDisabled == true
    if off == (element._covered == true) then
        return
    end
    element._covered = off
    if off then
        if element._onHide then
            element._onHide()
        end
        if element.Open and type(element.SetOpen) == "function" then
            element:SetOpen(false)
        end
    end
    local cover = element._cover
    if not cover then
        cover = create("TextButton", {
            Name = "DisabledCover",
            Size = UDim2.fromScale(1, 1),
            BackgroundColor3 = Theme.Surface2,
            BackgroundTransparency = 1,
            AutoButtonColor = false,
            Text = "",
            ZIndex = 20,
            Visible = false,
            Parent = frame,
        })
        cover:SetAttribute("NoDrag", true)
        corner(cover)
        element._cover = cover
    end
    element._coverGeneration = (element._coverGeneration or 0) + 1
    local generation = element._coverGeneration
    if off then
        cover.Visible = true
        tween(cover, { BackgroundTransparency = 0.4 }, 0.15)
    else
        tween(cover, { BackgroundTransparency = 1 }, 0.15)
        task.delay(0.16, function()
            if element._coverGeneration == generation then
                cover.Visible = false
            end
        end)
    end
end

-- Confirm = true (or the text to show): the first click arms the button and
-- a second one within ConfirmTimeout seconds runs it. HoldToConfirm = true
-- (one second) or a number of seconds: the button fills while held and runs
-- when full.
function Library._gateButton(tab, opts)
    local real = opts.Callback
    local holdTime = opts.HoldToConfirm == true and 1 or tonumber(opts.HoldToConfirm)
    local gated = table.clone(opts)
    gated._gated = true
    local handle
    local name = tostring(opts.Name or "Button")
    local armed, generation = false, 0
    local function setArmed(value)
        armed = value
        generation += 1
        if not handle then
            return
        end
        handle._title.Text = value and tostring(type(opts.Confirm) == "string" and opts.Confirm or "Click again to confirm") or name
        tween(handle._title, { TextColor3 = value and Theme.Warning or handle._titleColor }, 0.15)
    end
    gated.Callback = function()
        if holdTime then
            return
        end
        if armed then
            setArmed(false)
            safeCall(real)
            return
        end
        setArmed(true)
        local current = generation
        task.delay(tonumber(opts.ConfirmTimeout) or 3, function()
            if armed and generation == current then
                setArmed(false)
            end
        end)
    end
    handle = tab:Button(gated)
    local setText = handle.SetText
    handle.SetText = function(self_, value)
        name = tostring(value)
        if not armed then
            setText(self_, value)
        end
    end
    function handle:Disarm()
        if armed then
            setArmed(false)
        end
    end
    if holdTime then
        local host = handle._fillHost
        local fill = create("Frame", {
            Size = UDim2.fromScale(0, 1),
            BackgroundColor3 = Theme.Accent,
            BackgroundTransparency = 0.7,
            BorderSizePixel = 0,
            ZIndex = 0,
            Parent = host,
        })
        local holding = 0
        local function release()
            holding += 1
            tween(fill, { Size = UDim2.fromScale(0, 1) }, 0.2, Enum.EasingStyle.Quint)
        end
        local frame = handle._frame
        frame.InputBegan:Connect(function(input)
            if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
                return
            end
            if handle.Disabled or handle._dependDisabled then
                return
            end
            holding += 1
            local current = holding
            fill.Size = UDim2.fromScale(0, 1)
            tween(fill, { Size = UDim2.fromScale(1, 1) }, holdTime, Enum.EasingStyle.Linear)
            task.delay(holdTime, function()
                if holding == current and not handle._destroyed then
                    holding += 1
                    tween(fill, { BackgroundTransparency = 0.45 }, 0.08)
                    task.delay(0.12, function()
                        fill.BackgroundTransparency = 0.7
                        tween(fill, { Size = UDim2.fromScale(0, 1) }, 0.25, Enum.EasingStyle.Quint)
                    end)
                    safeCall(real)
                end
            end)
        end)
        frame.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                release()
            end
        end)
        frame.MouseLeave:Connect(release)
    end
    return handle
end

-- A theme key, a Color3, "#rrggbb" or { r, g, b } as a Color3.
function Library._color(value)
    if type(value) == "string" then
        local key = Library._toneTags[string.lower(value)]
        if key then
            return Theme[key]
        end
    end
    return toColor(value)
end

function Library._rich(text)
    text = tostring(text == nil and "" or text)
    if not string.find(text, "<", 1, true) then
        return text
    end
    return (string.gsub(text, "<(/?)(%a+%d*)>", function(slash, name)
        local key = Library._toneTags[string.lower(name)]
        if not key then
            return nil
        end
        if slash == "/" then
            return "</font>"
        end
        return '<font color="' .. hexOf(Theme[key]) .. '">'
    end))
end

-- Library.Colorize("12 ms", "Success") or Library:Colorize(text, Color3).
function Library.Colorize(...)
    local args = { ... }
    if args[1] == Library then
        table.remove(args, 1)
    end
    local text, color = tostring(args[1] == nil and "" or args[1]), args[2]
    local key = type(color) == "string" and Library._toneTags[string.lower(color)]
    if key then
        return "<" .. key .. ">" .. text .. "</" .. key .. ">"
    end
    local resolved = toColor(color)
    if not resolved then
        return text
    end
    return '<font color="' .. hexOf(resolved) .. '">' .. text .. "</font>"
end

-- The window's corner radius in pixels, 0 (square) to 20; every other
-- rounded corner scales with it. The default is 10. Corners ease to the new
-- radius instead of jumping. Returns the radius it settled on.
function Library:SetCornerRadius(pixels, instant)
    pixels = math.clamp(math.floor((tonumber(pixels) or 10) + 0.5), 0, 20)
    Library.Roundness = pixels / 10
    for object, base in pairs(Library._cornerBases) do
        if not object.Parent then
            Library._cornerBases[object] = nil
        else
            local radius = UDim.new(0, math.floor(base * Library.Roundness + 0.5))
            if instant then
                object.CornerRadius = radius
            else
                tween(object, { CornerRadius = radius }, 0.25, Enum.EasingStyle.Quint)
            end
        end
    end
    return pixels
end

function Library:GetCornerRadius()
    return math.floor(Library.Roundness * 10 + 0.5)
end

function Library:SetTheme(theme, instant)
    if type(theme) == "string" then
        local found = Library.ThemePresets[theme]
        if not found then
            return false
        end
        Library.ThemeName = theme
        theme = found
    elseif type(theme) ~= "table" then
        return false
    end
    local changed = false
    for _, name in ipairs(THEME_KEYS) do
        local value = theme[name]
        -- Themes saved before the sidebar had its own colour used Surface for it.
        if name == "Sidebar" and value == nil then
            value = theme.Surface
        end
        local color = toColor(value)
        if color and color ~= Theme[name] then
            Theme[name] = color
            changed = true
        end
    end
    if not changed then
        return true
    end
    rebuildThemeLookup()
    sweepBindings()
    driveTheme(instant and 0 or 0.3)
    for owner, fn in pairs(themeHooks) do
        if owner.Parent then
            pcall(fn)
        end
    end
    for _, fn in ipairs(Library._themeListeners) do
        pcall(fn)
    end
    return true
end

function Library:GetTheme()
    local copy = {}
    for _, name in ipairs(THEME_KEYS) do
        copy[name] = Theme[name]
    end
    return copy
end

-- The script's starting theme: a preset name or a colour table. A default the
-- player picked in the theme manager still wins over it.
function Library:SetDefaultTheme(theme)
    Library.DefaultTheme = theme
    if theme == nil then
        return true
    end
    local live = false
    for _, window in ipairs(Library.Windows) do
        if not window._destroyed then
            if window:GetDefaultTheme() then
                return true
            end
            live = true
        end
    end
    return Library:SetTheme(theme, not live)
end

function Library:GetDefaultTheme()
    return Library.DefaultTheme
end

local function themeFolder(self)
    return self.ConfigFolder .. "/themes"
end

function Window:SaveTheme(name)
    if not fileApiAvailable() then
        return false, "file API unavailable"
    end
    if type(name) ~= "string" or name == "" then
        return false, "theme needs a name"
    end
    ensureFolder(self.ConfigFolder)
    ensureFolder(themeFolder(self))
    local data = {}
    for _, key in ipairs(THEME_KEYS) do
        data[key] = hexOf(Theme[key])
    end
    return pcall(function()
        writefile(themeFolder(self) .. "/" .. name .. ".json", HttpService:JSONEncode(data))
    end)
end

function Window:LoadTheme(name, instant)
    if Library.ThemePresets[name] then
        return Library:SetTheme(name, instant)
    end
    local text = readText(themeFolder(self) .. "/" .. tostring(name) .. ".json")
    if not text then
        return false, "no theme named " .. tostring(name)
    end
    local ok, data = pcall(function()
        return HttpService:JSONDecode(text)
    end)
    if not ok or type(data) ~= "table" then
        return false, "theme is not valid JSON"
    end
    Library.ThemeName = name
    return Library:SetTheme(data, instant)
end

function Window:DeleteTheme(name)
    if not fileApiAvailable() or type(delfile) ~= "function" then
        return false, "file API unavailable"
    end
    local path = themeFolder(self) .. "/" .. tostring(name) .. ".json"
    if not isfile(path) then
        return false, "no theme named " .. tostring(name)
    end
    delfile(path)
    if self:GetDefaultTheme() == name then
        self:SetDefaultTheme(nil)
    end
    return true
end

function Window:ListThemes()
    local names = {}
    if type(listfiles) ~= "function" or type(isfolder) ~= "function" or not isfolder(themeFolder(self)) then
        return names
    end
    for _, path in ipairs(listfiles(themeFolder(self))) do
        local name = path:match("([^/\\]+)%.json$")
        if name then
            table.insert(names, name)
        end
    end
    table.sort(names)
    return names
end

function Window:GetDefaultTheme()
    return readText(themeFolder(self) .. "/default.txt")
end

function Window:SetDefaultTheme(name)
    if not fileApiAvailable() then
        return false, "file API unavailable"
    end
    ensureFolder(self.ConfigFolder)
    ensureFolder(themeFolder(self))
    local path = themeFolder(self) .. "/default.txt"
    if name == nil or name == "" then
        if isfile(path) and type(delfile) == "function" then
            pcall(delfile, path)
        end
        return true
    end
    return pcall(writefile, path, tostring(name))
end

function Window:_applyDefaultTheme()
    local name = self:GetDefaultTheme()
    if name then
        local ok, loaded = pcall(self.LoadTheme, self, name, true)
        if ok and loaded then
            return
        end
    end
    if Library.DefaultTheme ~= nil then
        pcall(Library.SetTheme, Library, Library.DefaultTheme, true)
    end
end

-- Background images

-- Image assets anyone can use, from Fluent-modded's themes.
Library.BackgroundPresets = {
    ["Deep Violet"] = "rbxassetid://136310484943077",
    ["Blood Red"] = "rbxassetid://121343473918667",
    ["Cyanic"] = "rbxassetid://95656189244173",
    ["Amber Glow"] = "rbxassetid://107795771598485",
    ["Bloomings"] = "rbxassetid://133541508207801",
    ["Lavender Pink"] = "rbxassetid://126107479485287",
}
Library.BackgroundPresetOrder = { "Deep Violet", "Blood Red", "Cyanic", "Amber Glow", "Bloomings", "Lavender Pink" }

-- Table fields, not locals: the library chunk is at Luau's 200 local limit.
Library._imageExtensions = { png = true, jpg = true, jpeg = true, webp = true, gif = true, bmp = true }

function Window:_backgroundFolder()
    return self.ConfigFolder .. "/backgrounds"
end

function Window:_trimBackground(source)
    return (tostring(source or ""):match("^%s*(.-)%s*$"))
end

-- Turns a background source into something ImageLabel.Image takes. Web images
-- are downloaded once into backgrounds/cache and loaded with getcustomasset,
-- so this yields the first time a URL is used.
function Window:_resolveBackground(source)
    source = self:_trimBackground(source)
    local preset = Library.BackgroundPresets[source]
    if preset then
        return preset
    end
    if source:match("^%d+$") then
        return "rbxassetid://" .. source
    end
    if source:match("^rbxassetid://%d+") or source:match("^rbxasset://") or source:match("^rbxthumb://")
        or source:match("^https?://www%.roblox%.com/asset") then
        return source
    end
    local canLoad = fileApiAvailable() and typeof(getcustomasset) == "function"
    if source:match("^https?://") then
        if not canLoad then
            return nil, "web images need writefile and getcustomasset"
        end
        local clean = source:match("^[^?#]+") or source
        local ext = (clean:match("%.(%w+)$") or "png"):lower()
        if not Library._imageExtensions[ext] then
            ext = "png"
        end
        local key = (clean:gsub("^https?://", ""):gsub("[^%w]", "_")):sub(-60)
        local folder = self:_backgroundFolder() .. "/cache"
        local path = folder .. "/" .. key .. "_" .. #source .. "." .. ext
        if not isfile(path) then
            local ok, body = pcall(function()
                local request = (syn and syn.request) or http_request or request
                if request then
                    local response = request({ Url = source, Method = "GET" })
                    return response and response.Body
                end
                return game:HttpGet(source, true)
            end)
            if not ok or type(body) ~= "string" or #body < 128 then
                return nil, "could not download the image"
            end
            local head = body:sub(1, 64):lower()
            if head:find("<!doctype") or head:find("<html") then
                return nil, "that link is a web page, not an image"
            end
            ensureFolder(folder)
            if not pcall(writefile, path, body) then
                return nil, "could not save the image"
            end
        end
        local ok, asset = pcall(getcustomasset, path)
        if ok and type(asset) == "string" and asset ~= "" then
            return asset
        end
        pcall(delfile, path)
        return nil, "the downloaded file is not an image"
    end
    -- A file in the backgrounds folder, or any path in the workspace.
    if canLoad then
        for _, path in ipairs({ self:_backgroundFolder() .. "/" .. source, source }) do
            if isfile(path) then
                local ok, asset = pcall(getcustomasset, path)
                if ok and type(asset) == "string" and asset ~= "" then
                    return asset
                end
                return nil, "could not load " .. source
            end
        end
    end
    return nil, "no image called " .. source
end

-- source: a preset name, an image asset id, an rbxassetid:// link, an http(s)
-- image URL, or an image file in <ConfigFolder>/backgrounds. nil or "None"
-- removes it. May yield while a web image downloads.
function Window:SetBackground(source)
    self._backgroundGeneration += 1
    local generation = self._backgroundGeneration
    local image = self._backgroundImage
    source = source ~= false and self:_trimBackground(source) or ""
    if source == "" or source == "None" then
        self.Background = nil
        tween(image, { ImageTransparency = 1 }, 0.25)
        task.delay(0.25, function()
            if self._backgroundGeneration == generation then
                image.Visible = false
                image.Image = ""
            end
        end)
        self:SetTransparent(self.Transparent)
        return true
    end
    local asset, err = self:_resolveBackground(source)
    if self._backgroundGeneration ~= generation or self._destroyed then
        return false, "replaced by a newer background"
    end
    if not asset then
        return false, err
    end
    self.Background = source
    image.Image = asset
    image.Visible = true
    tween(image, { ImageTransparency = self.BackgroundTransparency }, 0.3)
    self:SetTransparent(self.Transparent)
    return true
end

function Window:GetBackground()
    return self.Background
end

-- 0 shows the image fully, 1 hides it behind the theme background colour.
function Window:SetBackgroundTransparency(value)
    self.BackgroundTransparency = math.clamp(tonumber(value) or 0.35, 0, 1)
    if self.Background then
        tween(self._backgroundImage, { ImageTransparency = self.BackgroundTransparency }, 0.15)
    end
end

-- Preset names, then the image files in <ConfigFolder>/backgrounds.
function Window:ListBackgrounds()
    local names = table.clone(Library.BackgroundPresetOrder)
    local folder = self:_backgroundFolder()
    if type(listfiles) == "function" and type(isfolder) == "function" and isfolder(folder) then
        local files = {}
        for _, path in ipairs(listfiles(folder)) do
            local name = path:match("([^/\]+)$")
            local ext = name and name:match("%.(%w+)$")
            if ext and Library._imageExtensions[ext:lower()] then
                table.insert(files, name)
            end
        end
        table.sort(files)
        for _, name in ipairs(files) do
            table.insert(names, name)
        end
    end
    return names
end

local function emptyState(parent, icon, text)
    local holder = create("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, -10),
        Size = UDim2.fromOffset(200, 70),
        BackgroundTransparency = 1,
        Parent = parent,
    })
    local image = create("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0),
        Position = UDim2.new(0.5, 0, 0, 0),
        Size = UDim2.fromOffset(26, 26),
        BackgroundTransparency = 1,
        ImageColor3 = Theme.Muted,
        ImageTransparency = 0.15,
        ScaleType = Enum.ScaleType.Fit,
        Parent = holder,
    })
    applyIcon(image, icon)
    local caption = label({
        Position = UDim2.fromOffset(0, 36),
        Size = UDim2.new(1, 0, 0, 16),
        Text = text,
        TextSize = 13,
        FontFace = Fonts.Regular,
        TextColor3 = Theme.Muted,
        TextXAlignment = Enum.TextXAlignment.Center,
        Parent = holder,
    })
    return holder, caption, image
end

local function fadeSlideIn(group, restY)
    restY = restY or 0
    group.GroupTransparency = 1
    group.Position = UDim2.fromOffset(0, restY + 14)
    group.Visible = true
    tween(group, { GroupTransparency = 0, Position = UDim2.fromOffset(0, restY) }, 0.32, Enum.EasingStyle.Quint)
end

local function formatDuration(seconds)
    seconds = math.max(math.floor(seconds), 0)
    local days = math.floor(seconds / 86400)
    local hours = math.floor(seconds / 3600) % 24
    local minutes = math.floor(seconds / 60) % 60
    if days > 0 then
        return string.format("%dd %dh", days, hours)
    elseif hours > 0 then
        return string.format("%dh %dm", hours, minutes)
    elseif minutes > 0 then
        return string.format("%dm %ds", minutes, seconds % 60)
    end
    return string.format("%ds", seconds)
end

local function shortId(id)
    if type(id) ~= "string" or id == "" then
        return "Studio"
    end
    if #id > 16 then
        return id:sub(1, 8) .. "..." .. id:sub(-4)
    end
    return id
end

local function copyToClipboard(text)
    local setter = setclipboard or toclipboard or (Clipboard and Clipboard.set)
    if type(setter) ~= "function" then
        return false
    end
    return (pcall(setter, tostring(text)))
end

local function fetchServers(order)
    local url = string.format(
        "https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=%s&limit=100&excludeFullGames=true",
        game.PlaceId,
        order
    )
    local ok, body = pcall(function()
        return game:HttpGet(url)
    end)
    if not ok or type(body) ~= "string" then
        return nil
    end
    local decoded, data = pcall(function()
        return HttpService:JSONDecode(body)
    end)
    if not decoded or type(data) ~= "table" or type(data.data) ~= "table" then
        return nil
    end
    return data.data
end

-- Small on/off pill used on the home card for the privacy switches.
local function miniSwitch(parent, initial, order, callback)
    local pill = create("TextButton", {
        Size = UDim2.fromOffset(30, 16),
        BackgroundColor3 = Theme.Surface3,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
        LayoutOrder = order,
        Parent = parent,
    })
    corner(pill, UDim.new(1, 0))
    stroke(pill)
    local knob = create("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 2, 0.5, 0),
        Size = UDim2.fromOffset(12, 12),
        BackgroundColor3 = Theme.Muted,
        BorderSizePixel = 0,
        Parent = pill,
    })
    corner(knob, UDim.new(1, 0))
    local on = initial == true
    local function render(animate)
        local duration = animate and 0.22 or 0
        tween(pill, { BackgroundColor3 = on and Theme.Accent or Theme.Surface3 }, duration)
        tween(knob, {
            Position = on and UDim2.new(0, 16, 0.5, 0) or UDim2.new(0, 2, 0.5, 0),
            BackgroundColor3 = on and Theme.AccentDark or Theme.Muted,
        }, duration, Enum.EasingStyle.Back)
    end
    pill.MouseButton1Click:Connect(function()
        on = not on
        render(true)
        safeCall(callback, on)
    end)
    render(false)
    return pill
end

local function softButton(parent, text, props, callback)
    local button = create("TextButton", {
        BackgroundColor3 = Theme.Surface3,
        BackgroundTransparency = 0.45,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
        ClipsDescendants = true,
        Parent = parent,
    })
    for key, value in pairs(props) do
        button[key] = value
    end
    corner(button, UDim.new(0, 6))
    local buttonStroke = stroke(button)
    local text_ = label({
        Size = UDim2.fromScale(1, 1),
        Text = text,
        TextSize = 12,
        TextXAlignment = Enum.TextXAlignment.Center,
        Parent = button,
    })
    if button.AutomaticSize == Enum.AutomaticSize.X then
        text_.Size = UDim2.new(0, 0, 1, 0)
        text_.AutomaticSize = Enum.AutomaticSize.X
        text_.TextTruncate = Enum.TextTruncate.None
        padding(button, 14, 14)
    end
    button.MouseEnter:Connect(function()
        tween(button, { BackgroundTransparency = 0.15 }, 0.12)
        tween(buttonStroke, { Color = Theme.StrokeHover }, 0.12)
    end)
    button.MouseLeave:Connect(function()
        tween(button, { BackgroundTransparency = 0.45 }, 0.25)
        tween(buttonStroke, { Color = Theme.Stroke }, 0.25)
    end)
    button.MouseButton1Click:Connect(function()
        ripple(button)
        safeCall(callback)
    end)
    return button, text_
end

local function panelCard(parent, height, order)
    local frame = create("Frame", {
        Size = UDim2.new(1, 0, 0, height),
        BackgroundColor3 = Theme.Surface2,
        BorderSizePixel = 0,
        LayoutOrder = order,
        Parent = parent,
    })
    frame:SetAttribute("NoDrag", true)
    corner(frame, UDim.new(0, 10))
    stroke(frame)
    return frame
end

local STAT_TYPES = {
    Players = { "users", "Players" },
    Friends = { "user-check", "Friends" },
    Execs = { "zap", "Execs" },
    Session = { "timer", "Session" },
    Uptime = { "timer", "Session" },
    FPS = { "gauge", "FPS" },
    Ping = { "wifi", "Ping" },
    Executor = { "terminal", "Executor" },
    Game = { "gamepad-2", "Game" },
    Region = { "globe", "Region" },
    Time = { "clock", "Time" },
    ServerAge = { "server", "Server age" },
    Memory = { "cpu", "Memory" },
}

-- Health colour for a live metric: Success under good, Warning under bad,
-- Error past it. lowerIsBetter flips the scale (ping, memory).
function Library._healthColor(value, good, bad, lowerIsBetter)
    if type(value) ~= "number" then
        return Theme.Text
    end
    if lowerIsBetter then
        return value <= good and Theme.Success or value <= bad and Theme.Warning or Theme.Error
    end
    return value >= good and Theme.Success or value >= bad and Theme.Warning or Theme.Error
end

local function bumpExecutions(folder)
    if not fileApiAvailable() then
        return nil
    end
    local path = folder .. "/executions.txt"
    local count = 0
    pcall(function()
        ensureFolder(folder)
        if isfile(path) then
            count = tonumber(readfile(path)) or 0
        end
    end)
    count += 1
    pcall(writefile, path, tostring(count))
    return count
end

-- Containers: a tab or sub tab owns a scrolling list. Elements added straight
-- to it stack full width, groupboxes go into two columns underneath.

local function buildContainer(owner, parent, top, emptyIcon, emptyText)
    local list = create("ScrollingFrame", {
        Position = UDim2.fromOffset(0, top),
        Size = UDim2.new(1, 0, 1, -top),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = Theme.Accent,
        ScrollBarImageTransparency = 0.5,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        CanvasSize = UDim2.new(),
        Parent = parent,
    })
    Library._space(padding(list, 24, 24, 2, 24), { 24, 24, 2, 24 })
    Library._space(create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 8),
        Parent = list,
    }), 8)
    owner.List = list
    owner._items = {}
    owner._groupboxes = {}
    owner._childCount = 0
    owner._emptyText = emptyText
    owner._empty, owner._emptyCaption = emptyState(parent, emptyIcon, emptyText)
    list.ChildAdded:Connect(function(child)
        if child:IsA("GuiObject") then
            owner._childCount += 1
            owner:_refreshEmpty()
        end
    end)
    list.ChildRemoved:Connect(function(child)
        if child:IsA("GuiObject") then
            owner._childCount = math.max(owner._childCount - 1, 0)
            owner:_refreshEmpty()
        end
    end)
    owner:_refreshEmpty()
    return list
end

function Tab:_refreshEmpty()
    local empty = self._empty
    if not empty then
        return
    end
    if self._subTabs then
        empty.Visible = false
    else
        empty.Visible = self._childCount == 0
    end
end

function Tab:_columns()
    if self._columnSet then
        return self._columnSet
    end
    local holder = create("Frame", {
        Name = "Columns",
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        LayoutOrder = 100000,
        Parent = self.List,
    })
    local layout = Library._space(create("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 10),
        Parent = holder,
    }), 10)
    local function column(order)
        local frame = create("Frame", {
            Size = UDim2.new(0.5, -5, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            LayoutOrder = order,
            Parent = holder,
        })
        Library._space(create("UIListLayout", {
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 10),
            Parent = frame,
        }), 10)
        return frame
    end
    local set = { Holder = holder, Left = column(1), Right = column(2), Counts = { 0, 0 }, Stacked = false }
    local window = self.Window
    -- Narrow windows stack the right column under the left one.
    local function relayout()
        local width = holder.AbsoluteSize.X / window.Scale.Scale
        if width <= 0 then
            return
        end
        local stacked = width < STACK_BELOW
        local gap = layout.Padding.Offset
        if stacked == set.Stacked and gap == set.Gap then
            return
        end
        set.Stacked = stacked
        set.Gap = gap
        layout.FillDirection = stacked and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal
        local size = stacked and UDim2.new(1, 0, 0, 0) or UDim2.new(0.5, -gap / 2, 0, 0)
        set.Left.Size = size
        set.Right.Size = size
    end
    holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout)
    layout:GetPropertyChangedSignal("Padding"):Connect(relayout)
    task.defer(relayout)
    self._columnSet = set
    return set
end

function Tab:Groupbox(opts, icon)
    if self._groupbox then
        return self.Parent:Groupbox(opts, icon)
    end
    opts = normalize(opts, { Title = "Name" })
    if icon ~= nil and opts.Icon == nil then
        opts.Icon = icon
    end
    local window = self.Window
    local set = self:_columns()
    local side = opts.Side
    if side == "Left" or side == 1 then
        side = 1
    elseif side == "Right" or side == 2 then
        side = 2
    else
        side = set.Counts[1] <= set.Counts[2] and 1 or 2
    end
    set.Counts[side] += 1

    local box = create("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = Theme.Surface2,
        BorderSizePixel = 0,
        LayoutOrder = set.Counts[side],
        Parent = side == 1 and set.Left or set.Right,
    })
    box:SetAttribute("NoDrag", true)
    self.Window:_glass(box)
    corner(box, UDim.new(0, 10))
    stroke(box)
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Parent = box,
    })

    -- The header is a filled strip: icon and bold title on the left, a
    -- chevron on the right. Pressing anywhere on it folds the box.
    local header = create("TextButton", {
        Size = UDim2.new(1, 0, 0, 40),
        BackgroundColor3 = Theme.Surface3,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
        LayoutOrder = 1,
        Parent = box,
    })
    corner(header, UDim.new(0, 10))
    -- Squares the strip's lower corners so it meets the body flat.
    local headerFill = create("Frame", {
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.fromScale(0, 1),
        Size = UDim2.new(1, 0, 0, 10),
        BackgroundColor3 = Theme.Surface3,
        BorderSizePixel = 0,
        Parent = header,
    })
    local titleX = 14
    if opts.Icon then
        local headerIcon = create("ImageLabel", {
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 14, 0.5, 0),
            Size = UDim2.fromOffset(14, 14),
            BackgroundTransparency = 1,
            ImageColor3 = Theme.Accent,
            ScaleType = Enum.ScaleType.Fit,
            ZIndex = 2,
            Parent = header,
        })
        applyIcon(headerIcon, opts.Icon)
        titleX = 37
    end
    local collapseButton = create("ImageLabel", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -14, 0.5, 0),
        Size = UDim2.fromOffset(14, 14),
        BackgroundTransparency = 1,
        ImageColor3 = Theme.Muted,
        ScaleType = Enum.ScaleType.Fit,
        ZIndex = 2,
        Parent = header,
    })
    applyIcon(collapseButton, "chevron-down")
    -- Beside the chevron, a button that pops the box out into a floating
    -- panel (and docks it back once it's out). PopOut = false leaves it off.
    local canPop = opts.PopOut ~= false
    local popButton, popIcon
    if canPop then
        popButton = create("TextButton", {
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -34, 0.5, 0),
            Size = UDim2.fromOffset(24, 24),
            BackgroundColor3 = Theme.Surface2,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Text = "",
            AutoButtonColor = false,
            ZIndex = 3,
            Parent = header,
        })
        corner(popButton, UDim.new(0, 6))
        popIcon = create("ImageLabel", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(13, 13),
            BackgroundTransparency = 1,
            ImageColor3 = Theme.Muted,
            ImageTransparency = TOUCH and 0 or 0.45,
            ScaleType = Enum.ScaleType.Fit,
            ZIndex = 3,
            Parent = popButton,
        })
        applyIcon(popIcon, "picture-in-picture-2")
    end
    local title = label({
        Position = UDim2.fromOffset(titleX, 0),
        Size = UDim2.new(1, -(titleX + (canPop and 66 or 40)), 1, 0),
        Text = opts.Name or "Groupbox",
        TextSize = 13,
        FontFace = Fonts.Bold,
        ZIndex = 2,
        Parent = header,
    })

    local rule = create("Frame", {
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = Theme.Stroke,
        BorderSizePixel = 0,
        LayoutOrder = 2,
        Parent = box,
    })
    local body = create("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        ClipsDescendants = true,
        LayoutOrder = 3,
        Parent = box,
    })
    local inner = create("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Parent = body,
    })
    Library._space(padding(inner, 0, 0, 6, 8), { 0, 0, 6, 8 })
    Library._space(create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 2),
        Parent = inner,
    }), 2)

    local group = setmetatable({
        Name = opts.Name or "Groupbox",
        Window = window,
        Parent = self,
        List = inner,
        Frame = box,
        _frame = box,
        _order = 0,
        _groupbox = true,
        _metrics = METRICS.Row,
        _items = {},
    }, Tab)
    table.insert(self._groupboxes, group)
    -- A groupbox named "Menu" gets the built-in "Minimize UI on Start" toggle,
    -- so existing scripts pick it up without calling CreateMinimizeOnStart.
    -- It lands above the first button (usually Unload), or at the end.
    if type(group.Name) == "string" and string.lower(group.Name:match("^%s*(.-)%s*$")) == "menu" then
        task.defer(function()
            if window._destroyed or window._minimizeOnStartToggle or not box.Parent then
                return
            end
            local toggle = group:CreateMinimizeOnStart()
            local frame = toggle and toggle._frame
            if not frame then
                return
            end
            local before
            for _, element in ipairs(group._items) do
                local other = element._frame
                if element._type == "Button" and other and other.Parent == frame.Parent
                    and (not before or other.LayoutOrder < before.LayoutOrder) then
                    before = other
                end
            end
            if before then
                local order = before.LayoutOrder
                for _, child in ipairs(frame.Parent:GetChildren()) do
                    if child:IsA("GuiObject") and child ~= frame and child.LayoutOrder >= order then
                        child.LayoutOrder += 1
                    end
                end
                frame.LayoutOrder = order
                group._order += 1
            end
        end)
    end

    local collapsed = false
    local generation = 0
    local function setCollapsed(value, instant)
        value = value == true
        if value == collapsed then
            return
        end
        collapsed = value
        generation += 1
        local current = generation
        local duration = instant and 0 or 0.32
        -- Anything open inside the box (a dropdown list, a picker, a focused
        -- box) closes with it, rather than floating over a folded header.
        if value then
            for _, element in ipairs(group._items) do
                if element._onHide then
                    element._onHide()
                end
                if element.Open and type(element.SetOpen) == "function" then
                    element:SetOpen(false)
                end
            end
        end
        window._controlsDirty = true
        local scale = window.Scale.Scale
        if value then
            body.AutomaticSize = Enum.AutomaticSize.None
            body.Size = UDim2.new(1, 0, 0, body.AbsoluteSize.Y / scale)
            tween(body, { Size = UDim2.new(1, 0, 0, 0) }, duration, Enum.EasingStyle.Quint)
        else
            tween(body, { Size = UDim2.new(1, 0, 0, inner.AbsoluteSize.Y / scale) }, duration, Enum.EasingStyle.Quint)
            local function settle()
                if generation == current and not collapsed then
                    body.AutomaticSize = Enum.AutomaticSize.Y
                    body.Size = UDim2.new(1, 0, 0, 0)
                end
            end
            if duration > 0 then
                task.delay(duration, settle)
            else
                settle()
            end
        end
        local motion = instant and 0 or 0.3
        -- Folded, the strip is the whole box: the hairline under it drops out
        -- of the layout once the body has closed, so the box ends exactly at
        -- the strip and both share the same rounded corners.
        if value then
            local function fold()
                if generation == current and collapsed then
                    rule.Visible = false
                    headerFill.Visible = false
                end
            end
            if duration > 0 then
                task.delay(duration, fold)
            else
                fold()
            end
        else
            rule.Visible = true
            headerFill.Visible = true
        end
        tween(collapseButton, { Rotation = value and -90 or 0 }, motion, Enum.EasingStyle.Quint)
    end

    local function hover(on)
        local duration = on and 0.15 or 0.25
        tween(collapseButton, { ImageColor3 = on and Theme.Text or Theme.Muted }, duration)
        if popIcon and not TOUCH then
            tween(popIcon, { ImageTransparency = on and 0 or 0.45 }, duration)
        end
    end
    header.MouseEnter:Connect(function()
        hover(true)
    end)
    header.MouseLeave:Connect(function()
        hover(false)
    end)
    local isTap = tapGuard(header, function()
        return box:FindFirstAncestorWhichIsA("ScrollingFrame")
    end)
    -- Popping out: the box itself is lifted out of its column into a panel
    -- on the window's pop-out layer, and a slot holds its place in the column
    -- (pressing the slot docks it back). The header drags the panel; a drop
    -- is clamped on screen and the spot is remembered for the next pop-out.
    local popped, popGeneration = false, 0
    local panel, panelScale, panelShadow, slot, stopPanel
    local dragStart, dragOrigin, dragMoved, suppressClick = nil, nil, false, false
    -- PC only: dragging a docked header pops it out under the cursor.
    local pendingPop
    -- The panel's bottom-right grip resizes it; a set height scrolls the box.
    local resizeStart, resizeOrigin, resizeHeight
    local MIN_POP_WIDTH, MIN_POP_HEIGHT = 200, 80
    local animating = false

    local function layerScale()
        return math.max(window.Scale.Scale, 0.05)
    end
    local function toLayer(point)
        return (point - window._popLayer.AbsolutePosition) / layerScale()
    end
    -- Keeps a panel's top-centre spot on screen, header always reachable.
    local function clampSpot(spot, width, height)
        local view = window._popLayer.AbsoluteSize / layerScale()
        local margin = 8
        local x = math.clamp(spot.X, width / 2 + margin, math.max(view.X - width / 2 - margin, width / 2 + margin))
        local y = math.clamp(spot.Y, margin, math.max(view.Y - math.min(height, 120) - margin, margin))
        return Vector2.new(x, y)
    end
    local function closeInner()
        for _, element in ipairs(group._items) do
            if element._onHide then
                element._onHide()
            end
            if element.Open and type(element.SetOpen) == "function" then
                element:SetOpen(false)
            end
        end
    end
    local function setPopIcon(out)
        if popIcon then
            applyIcon(popIcon, out and "minimize-2" or "picture-in-picture-2")
        end
    end

    local finishPop
    local function popOut(fromDrag)
        if popped or not canPop or not box.Parent or group._destroyed then
            return
        end
        -- A dock still in flight lands first, so the box is back in its column.
        if group._settleDock then
            group._settleDock()
        end
        local layer = window:_popoutLayer()
        popped = true
        group._popped = true
        popGeneration += 1
        local current = popGeneration
        closeInner()
        window:_closePopups()
        local scale = layerScale()
        local column = box.Parent
        local from = toLayer(box.AbsolutePosition)
        local width = box.AbsoluteSize.X / scale
        local height = box.AbsoluteSize.Y / scale

        -- The slot left behind: starts at the box's height so nothing below
        -- jumps, then eases down to a slim bar.
        slot = create("TextButton", {
            Size = UDim2.new(1, 0, 0, height),
            BackgroundColor3 = Theme.Surface2,
            BackgroundTransparency = 0.6,
            BorderSizePixel = 0,
            Text = "",
            AutoButtonColor = false,
            ClipsDescendants = true,
            LayoutOrder = box.LayoutOrder,
            Parent = column,
        })
        slot:SetAttribute("NoDrag", true)
        corner(slot, UDim.new(0, 10))
        stroke(slot, Theme.Stroke, 1).Transparency = 0.3
        local slotLabel = label({
            Size = UDim2.new(1, -24, 0, 40),
            Position = UDim2.fromOffset(12, 0),
            Text = Library._rich(group.Name) .. '<font transparency="0.4">  ·  popped out, click to dock</font>',
            TextSize = 12,
            FontFace = Fonts.Regular,
            TextColor3 = Theme.Muted,
            TextXAlignment = Enum.TextXAlignment.Center,
            RichText = true,
            TextTransparency = 1,
            Parent = slot,
        })
        local thisSlot = slot
        slot.MouseEnter:Connect(function()
            tween(thisSlot, { BackgroundTransparency = 0.35 }, 0.15)
        end)
        slot.MouseLeave:Connect(function()
            tween(thisSlot, { BackgroundTransparency = 0.6 }, 0.25)
        end)
        slot.MouseButton1Click:Connect(function()
            if slot == thisSlot then
                group:Dock()
            end
        end)
        tween(slot, { Size = UDim2.new(1, 0, 0, 40) }, 0.42, Enum.EasingStyle.Quint)
        tween(slotLabel, { TextTransparency = 0 }, 0.3)
        slot.Visible = box.Visible

        panel = create("Frame", {
            Name = "PopOut",
            AnchorPoint = Vector2.new(0.5, 0),
            Position = UDim2.fromOffset(from.X + width / 2, from.Y),
            Size = UDim2.fromOffset(width, height),
            BackgroundTransparency = 1,
            Parent = layer,
        })
        panel:SetAttribute("NoDrag", true)
        panelScale = create("UIScale", { Parent = panel })
        panelShadow = create("ImageLabel", {
            Position = UDim2.fromOffset(-24, -18),
            Size = UDim2.new(1, 48, 1, 44),
            BackgroundTransparency = 1,
            Image = Assets.Shadow,
            ImageColor3 = Color3.new(0, 0, 0),
            ImageTransparency = 1,
            ScaleType = Enum.ScaleType.Slice,
            SliceCenter = Rect.new(49, 49, 450, 450),
            ZIndex = 0,
            Parent = panel,
        })
        -- The box sits in a scroller, so a panel resized shorter than the
        -- box still reaches every row.
        local holder = create("ScrollingFrame", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            CanvasSize = UDim2.new(),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollingDirection = Enum.ScrollingDirection.Y,
            ScrollBarThickness = 3,
            ScrollBarImageColor3 = Theme.Muted,
            VerticalScrollBarInset = Enum.ScrollBarInset.None,
            ElasticBehavior = Enum.ElasticBehavior.Never,
            ZIndex = 1,
            Parent = panel,
        })
        holder:SetAttribute("NoDrag", true)
        -- Edges and corners all resize: each handle carries the sides it
        -- moves (-1 left/top, 1 right/bottom, 0 untouched).
        local edge = TOUCH and 12 or 7
        local handles = {
            { -1, -1 }, { 0, -1 }, { 1, -1 },
            { -1, 0 }, { 1, 0 },
            { -1, 1 }, { 0, 1 }, { 1, 1 },
        }
        local gripIcon
        for _, dir in ipairs(handles) do
            local dx, dy = dir[1], dir[2]
            local handle = create("TextButton", {
                AnchorPoint = Vector2.new((dx + 1) / 2, (dy + 1) / 2),
                Position = UDim2.new((dx + 1) / 2, dx * edge / 2, (dy + 1) / 2, dy * edge / 2),
                Size = UDim2.new(dx == 0 and 1 or 0, dx == 0 and -edge * 2 or edge * 2, dy == 0 and 1 or 0, dy == 0 and -edge * 2 or edge * 2),
                BackgroundTransparency = 1,
                Text = "",
                AutoButtonColor = false,
                ZIndex = (dx ~= 0 and dy ~= 0) and 21 or 20,
                Parent = panel,
            })
            handle:SetAttribute("NoDrag", true)
            if dx == 1 and dy == 1 then
                gripIcon = create("ImageLabel", {
                    AnchorPoint = Vector2.new(1, 1),
                    Position = UDim2.new(1, -edge - 2, 1, -edge - 2),
                    Size = UDim2.fromOffset(11, 11),
                    BackgroundTransparency = 1,
                    ImageColor3 = Theme.Muted,
                    ImageTransparency = 0.35,
                    Rotation = 90,
                    ScaleType = Enum.ScaleType.Fit,
                    ZIndex = 21,
                    Parent = handle,
                })
                applyIcon(gripIcon, "move-diagonal-2")
            end
            handle.MouseEnter:Connect(function()
                tween(gripIcon, { ImageColor3 = Theme.Text, ImageTransparency = 0 }, 0.15)
            end)
            handle.MouseLeave:Connect(function()
                tween(gripIcon, { ImageColor3 = Theme.Muted, ImageTransparency = 0.35 }, 0.25)
            end)
            handle.InputBegan:Connect(function(input)
                if not popped or not isPress(input) or not panel then
                    return
                end
                local w, h = panel.Size.X.Offset, panel.Size.Y.Offset
                local left = panel.Position.X.Offset - w / 2
                local top = panel.Position.Y.Offset
                resizeStart = Vector2.new(input.Position.X, input.Position.Y)
                resizeOrigin = { left, top, left + w, top + h, dx, dy }
                animating = false
                closeInner()
                window:_closePopups()
            end)
        end
        table.insert(window._popPanels, panel)
        box.Parent = holder
        if group._popWidth then
            width = math.max(group._popWidth, MIN_POP_WIDTH)
            panel.Size = UDim2.fromOffset(width, height)
        end
        resizeHeight = group._popHeight
        window._controlsDirty = true
        setPopIcon(true)

        -- Lifts off the column: a spring up and out to its float spot, with
        -- the shadow deepening under it.
        if fromDrag then
            -- Picked up by a drag: no flight, it stays under the cursor.
            panelScale.Scale = 1.025
            panelShadow.ImageTransparency = 0.15
            finishPop(current)
            return
        end
        local spot = clampSpot(group._popSpot or Vector2.new(from.X + width / 2 + 22, from.Y - 14), width, height)
        animating = true
        panelScale.Scale = 0.97
        tween(panel, { Position = UDim2.fromOffset(spot.X, spot.Y) }, 0.5, Enum.EasingStyle.Quint)
        tween(panelScale, { Scale = 1 }, 0.55, Enum.EasingStyle.Back)
        tween(panelShadow, { ImageTransparency = 0.35 }, 0.4)
        finishPop(current)
    end

    function finishPop(current)
        task.delay(0.5, function()
            if popGeneration == current then
                animating = false
            end
        end)

        -- Each frame: the panel follows the box's height (folding, rows
        -- coming and going), mirrors its visibility, and stays on screen.
        local thisPanel = panel
        stopPanel = window:_listen("Render", function()
            if panel ~= thisPanel or not thisPanel.Parent then
                return
            end
            -- A set height is the panel's height: a taller box scrolls in it,
            -- a shorter one stretches to fill it (unless folded).
            local fixed = not collapsed and resizeHeight or nil
            local minSize = UDim2.new(1, 0, 0, fixed or 0)
            if box.Size ~= minSize then
                box.Size = minSize
            end
            local boxHeight = box.AbsoluteSize.Y / layerScale()
            local panelHeight = fixed or boxHeight
            if not resizeStart and math.abs(thisPanel.Size.Y.Offset - panelHeight) > 0.5 then
                thisPanel.Size = UDim2.fromOffset(thisPanel.Size.X.Offset, panelHeight)
            end
            thisPanel.Visible = box.Visible
            if slot then
                slot.Visible = box.Visible
            end
            if not animating and not dragStart and not resizeStart then
                local position = Vector2.new(thisPanel.Position.X.Offset, thisPanel.Position.Y.Offset)
                local clamped = clampSpot(position, thisPanel.Size.X.Offset, panelHeight)
                if (clamped - position).Magnitude > 0.5 then
                    thisPanel.Position = UDim2.fromOffset(clamped.X, clamped.Y)
                end
            end
        end)
    end

    local function dock(instant)
        if not popped then
            return
        end
        popped = false
        group._popped = false
        popGeneration += 1
        dragStart, dragMoved, suppressClick = nil, false, false
        resizeStart, pendingPop = nil, nil
        box.Size = UDim2.new(1, 0, 0, 0)
        closeInner()
        window:_closePopups()
        local oldPanel, oldSlot, oldStop, oldScale, oldShadow = panel, slot, stopPanel, panelScale, panelShadow
        panel, slot, stopPanel = nil, nil, nil
        setPopIcon(false)
        group._popSpot = Vector2.new(oldPanel.Position.X.Offset, oldPanel.Position.Y.Offset)
        local settled = false
        local function settle()
            if settled then
                return
            end
            settled = true
            if group._settleDock == settle then
                group._settleDock = nil
            end
            if oldStop then
                oldStop()
            end
            local index = table.find(window._popPanels, oldPanel)
            if index then
                table.remove(window._popPanels, index)
            end
            -- Back into the column, unless it was popped again meanwhile.
            if box:IsDescendantOf(oldPanel) then
                if oldSlot and oldSlot.Parent and not group._destroyed then
                    box.Parent = oldSlot.Parent
                    box.LayoutOrder = oldSlot.LayoutOrder
                end
            end
            if oldSlot then
                oldSlot:Destroy()
            end
            if not box:IsDescendantOf(oldPanel) then
                oldPanel:Destroy()
            end
            animating = false
            window._controlsDirty = true
        end
        group._settleDock = settle
        -- Flies home only when its slot is on screen; otherwise (another tab,
        -- the window hidden) it just drops back into place.
        local canFly = not instant and oldSlot and oldSlot.Parent and window.Root.Visible and box.Visible
            and oldSlot.AbsoluteSize.X > 0 and isShown(oldSlot, window.Body, oldSlot.AbsolutePosition + oldSlot.AbsoluteSize / 2)
        if not canFly then
            settle()
            return
        end
        animating = true
        local scale = layerScale()
        local height = box.AbsoluteSize.Y / scale
        local width = oldSlot.AbsoluteSize.X / scale
        tween(oldSlot, { Size = UDim2.new(1, 0, 0, height) }, 0.36, Enum.EasingStyle.Quint)
        local oldLabel = oldSlot:FindFirstChildWhichIsA("TextLabel")
        if oldLabel then
            tween(oldLabel, { TextTransparency = 1 }, 0.12)
        end
        -- The slot's top stays put as it grows, so its spot is the landing.
        local target = toLayer(oldSlot.AbsolutePosition)
        tween(oldPanel, {
            Position = UDim2.fromOffset(target.X + width / 2, target.Y),
            Size = UDim2.fromOffset(width, height),
        }, 0.36, Enum.EasingStyle.Quint)
        tween(oldScale, { Scale = 1 }, 0.2)
        tween(oldShadow, { ImageTransparency = 1 }, 0.3)
        task.delay(0.37, settle)
    end

    -- Dragging the floating panel by its header.
    header.InputBegan:Connect(function(input)
        if not popped and canPop and not TOUCH and isPress(input) then
            pendingPop = Vector2.new(input.Position.X, input.Position.Y)
            return
        end
        if not popped or not isPress(input) or not panel then
            return
        end
        dragStart = Vector2.new(input.Position.X, input.Position.Y)
        dragOrigin = Vector2.new(panel.Position.X.Offset, panel.Position.Y.Offset)
        dragMoved = false
        suppressClick = false
    end)
    window:_listen("Changed", function(input)
        if not isMove(input) then
            return
        end
        if resizeStart and panel then
            local delta = (Vector2.new(input.Position.X, input.Position.Y) - resizeStart) / layerScale()
            local view = window._popLayer.AbsoluteSize / layerScale()
            local boxHeight = box.AbsoluteSize.Y / layerScale()
            local left, top, right, bottom, dx, dy = table.unpack(resizeOrigin)
            local maxWidth = math.max(view.X - 16, MIN_POP_WIDTH)
            local minHeight = MIN_POP_HEIGHT
            local maxHeight = math.max(view.Y - 16, MIN_POP_HEIGHT)
            -- The dragged side moves; the opposite one stays put.
            if dx == 1 then
                right = left + math.clamp(right - left + delta.X, MIN_POP_WIDTH, maxWidth)
            elseif dx == -1 then
                left = right - math.clamp(right - left - delta.X, MIN_POP_WIDTH, maxWidth)
            end
            if dy == 1 then
                bottom = top + math.clamp(bottom - top + delta.Y, minHeight, maxHeight)
            elseif dy == -1 then
                top = bottom - math.clamp(bottom - top - delta.Y, minHeight, maxHeight)
            end
            local newHeight = bottom - top
            if dy ~= 0 then
                resizeHeight = newHeight
            end
            panel.Size = UDim2.fromOffset(right - left, newHeight)
            panel.Position = UDim2.fromOffset((left + right) / 2, top)
            window._controlsDirty = true
            return
        end
        if pendingPop and not popped then
            local delta = Vector2.new(input.Position.X, input.Position.Y) - pendingPop
            if delta.Magnitude < 2 then
                return
            end
            local start = pendingPop
            pendingPop = nil
            window:_popoutLayer()
            local origin = toLayer(box.AbsolutePosition) + Vector2.new(box.AbsoluteSize.X / layerScale() / 2, 0)
            popOut(true)
            if not popped or not panel then
                return
            end
            dragStart, dragOrigin = start, origin
            dragMoved, suppressClick = true, true
            animating = false
        end
        if not dragStart or not panel then
            return
        end
        local delta = Vector2.new(input.Position.X, input.Position.Y) - dragStart
        if not dragMoved then
            if delta.Magnitude < (TOUCH and 8 or 5) then
                return
            end
            dragMoved, suppressClick = true, true
            animating = false
            closeInner()
            window:_closePopups()
            tween(panelScale, { Scale = 1.025 }, 0.18, Enum.EasingStyle.Quint)
            tween(panelShadow, { ImageTransparency = 0.15 }, 0.18)
        end
        local spot = clampSpot(dragOrigin + delta / layerScale(), panel.Size.X.Offset, panel.Size.Y.Offset)
        panel.Position = UDim2.fromOffset(spot.X, spot.Y)
    end, group)
    window:_listen("Ended", function(input)
        if not isPress(input) then
            return
        end
        pendingPop = nil
        if resizeStart then
            resizeStart = nil
            if panel then
                group._popWidth = panel.Size.X.Offset
                group._popHeight = resizeHeight
                group._popSpot = Vector2.new(panel.Position.X.Offset, panel.Position.Y.Offset)
            end
        end
        if not dragStart then
            return
        end
        dragStart = nil
        if dragMoved and panel then
            dragMoved = false
            tween(panelScale, { Scale = 1 }, 0.4, Enum.EasingStyle.Back)
            tween(panelShadow, { ImageTransparency = 0.35 }, 0.3)
            group._popSpot = Vector2.new(panel.Position.X.Offset, panel.Position.Y.Offset)
        end
    end, group)
    if popButton then
        popButton.MouseEnter:Connect(function()
            tween(popButton, { BackgroundTransparency = 0 }, 0.15)
            tween(popIcon, { ImageColor3 = Theme.Text }, 0.15)
        end)
        popButton.MouseLeave:Connect(function()
            tween(popButton, { BackgroundTransparency = 1 }, 0.25)
            tween(popIcon, { ImageColor3 = Theme.Muted }, 0.25)
        end)
        popButton.MouseButton1Click:Connect(function()
            if popped then
                dock()
            else
                popOut()
            end
        end)
    end

    header.MouseButton1Click:Connect(function()
        if suppressClick then
            suppressClick = false
            return
        end
        if isTap() then
            setCollapsed(not collapsed)
        end
    end)

    function group:PopOut()
        popOut()
    end
    function group:Dock()
        dock()
    end
    function group:IsPoppedOut()
        return popped
    end
    function group:SetCollapsed(value)
        setCollapsed(value)
    end
    function group:Collapse()
        setCollapsed(true)
    end
    function group:Expand()
        setCollapsed(false)
    end
    function group:IsCollapsed()
        return collapsed
    end
    function group:SetTitle(text)
        group.Name = tostring(text)
        title.Text = group.Name
    end
    group._userVisible = opts.Visible ~= false
    function group:IsVisible()
        return group._userVisible
    end
    function group:SetVisible(visible)
        visible = visible and true or false
        if visible == group._userVisible then
            return
        end
        group._userVisible = visible
        if not visible then
            for _, element in ipairs(group._items) do
                if element._onHide then
                    element._onHide()
                end
                if element.Open and type(element.SetOpen) == "function" then
                    element:SetOpen(false)
                end
            end
        end
        box.Visible = visible
        window._controlsDirty = true
    end
    if not group._userVisible then
        box.Visible = false
    end
    function group:Destroy()
        for index = #group._items, 1, -1 do
            local element = group._items[index]
            if type(element.Destroy) == "function" then
                element:Destroy()
            end
        end
        local owner = group.Parent
        local index = table.find(owner._groupboxes, group)
        if index then
            table.remove(owner._groupboxes, index)
        end
        set.Counts[side] = math.max(set.Counts[side] - 1, 0)
        dock(true)
        group._destroyed = true
        window._controlsDirty = true
        box:Destroy()
    end

    if opts.Collapsed then
        setCollapsed(true, true)
    end
    if opts.PoppedOut then
        task.defer(popOut)
    end
    return group
end

local function sideGroupbox(side)
    return function(self, opts, icon)
        opts = normalize(opts, { Title = "Name" })
        opts.Side = side
        return self:Groupbox(opts, icon)
    end
end

-- Built-in "Minimize UI on Start" toggle; not a config flag, it saves itself.
function Tab:CreateMinimizeOnStart(opts)
    opts = opts or {}
    local window = self.Window
    if window._minimizeOnStartToggle then
        return window._minimizeOnStartToggle
    end
    window._minimizeOnStartToggle = self:CreateToggle({
        Name = opts.Name or "Minimize UI on Start",
        CurrentValue = window:GetMinimizeOnStart(),
        Callback = function(value)
            window:SetMinimizeOnStart(value)
        end,
    })
    return window._minimizeOnStartToggle
end

Tab.CreateGroupbox = Tab.Groupbox
Tab.AddGroupbox = Tab.Groupbox
Tab.AddLeftGroupbox = sideGroupbox("Left")
Tab.AddRightGroupbox = sideGroupbox("Right")

-- Tabboxes: a groupbox whose header is a row of tabs. Each tab is its own
-- page of rows and only the selected one shows (Obsidian's AddLeftTabbox).
function Tab:Tabbox(opts)
    if self._groupbox then
        return self.Parent:Tabbox(opts)
    end
    opts = normalize(opts, { Title = "Name" })
    local owner = self
    local window = self.Window
    local set = self:_columns()
    local side = opts.Side
    if side == "Left" or side == 1 then
        side = 1
    elseif side == "Right" or side == 2 then
        side = 2
    else
        side = set.Counts[1] <= set.Counts[2] and 1 or 2
    end
    set.Counts[side] += 1

    local box = create("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = Theme.Surface2,
        BorderSizePixel = 0,
        LayoutOrder = set.Counts[side],
        Parent = side == 1 and set.Left or set.Right,
    })
    box:SetAttribute("NoDrag", true)
    self.Window:_glass(box)
    corner(box, UDim.new(0, 10))
    stroke(box)
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Parent = box,
    })
    local header = create("Frame", {
        Size = UDim2.new(1, 0, 0, 40),
        BackgroundColor3 = Theme.Surface3,
        BorderSizePixel = 0,
        LayoutOrder = 1,
        Parent = box,
    })
    corner(header, UDim.new(0, 10))
    create("Frame", {
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.fromScale(0, 1),
        Size = UDim2.new(1, 0, 0, 10),
        BackgroundColor3 = Theme.Surface3,
        BorderSizePixel = 0,
        Parent = header,
    })
    local strip = create("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        ZIndex = 2,
        Parent = header,
    })
    create("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Parent = strip,
    })
    create("Frame", {
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = Theme.Stroke,
        BorderSizePixel = 0,
        LayoutOrder = 2,
        Parent = box,
    })
    local body = create("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        ClipsDescendants = true,
        LayoutOrder = 3,
        Parent = box,
    })

    local tabbox = {
        Name = opts.Name or "Tabbox",
        Window = window,
        Parent = owner,
        Frame = box,
        Tabs = {},
        _frame = box,
        _userVisible = opts.Visible ~= false,
    }

    local function closeOpen(page)
        for _, element in ipairs(page._items) do
            if element._onHide then
                element._onHide()
            end
            if element.Open and type(element.SetOpen) == "function" then
                element:SetOpen(false)
            end
        end
    end

    -- Buttons share the strip evenly; the selected one takes the body's fill
    -- and an accent underline, so it reads as joined to the page below.
    local function relayoutButtons()
        local count = math.max(#tabbox.Tabs, 1)
        for _, page in ipairs(tabbox.Tabs) do
            page._button.Size = UDim2.new(1 / count, 0, 1, 0)
        end
    end
    local function paint(page, instant)
        local on = tabbox.Current == page
        local duration = instant and 0 or 0.2
        tween(page._button, { BackgroundTransparency = on and 0 or 1 }, duration)
        tween(page._label, { TextColor3 = on and Theme.Text or Theme.Muted }, duration)
        tween(page._bar, { BackgroundTransparency = on and 0 or 1 }, duration)
        if page._icon then
            tween(page._icon, { ImageColor3 = on and Theme.Accent or Theme.Muted }, duration)
        end
    end

    function tabbox:SelectTab(page)
        if type(page) == "string" or type(page) == "number" then
            local found
            for index, other in ipairs(tabbox.Tabs) do
                if other.Title == page or index == page then
                    found = other
                end
            end
            page = found
        end
        if not page or page._destroyed or tabbox.Current == page then
            return
        end
        local previous = tabbox.Current
        if previous then
            closeOpen(previous)
            previous._userVisible = false
            previous.List.Visible = false
        end
        tabbox.Current = page
        page._userVisible = tabbox._userVisible
        page.List.Visible = true
        for _, other in ipairs(tabbox.Tabs) do
            paint(other, previous == nil)
        end
        window._controlsDirty = true
    end

    function tabbox:AddTab(name, icon)
        local tabOpts = normalize(name, { Title = "Name" })
        if icon ~= nil and tabOpts.Icon == nil then
            tabOpts.Icon = icon
        end
        local tabName = tabOpts.Name or ("Tab " .. (#tabbox.Tabs + 1))
        local button = create("TextButton", {
            Size = UDim2.new(1, 0, 1, 0),
            BackgroundColor3 = Theme.Surface2,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Text = "",
            AutoButtonColor = false,
            LayoutOrder = #tabbox.Tabs + 1,
            ZIndex = 2,
            Parent = strip,
        })
        local content = create("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.new(1, -12, 1, 0),
            BackgroundTransparency = 1,
            ZIndex = 2,
            Parent = button,
        })
        create("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            HorizontalAlignment = Enum.HorizontalAlignment.Center,
            VerticalAlignment = Enum.VerticalAlignment.Center,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 6),
            Parent = content,
        })
        local tabIcon
        if tabOpts.Icon then
            tabIcon = create("ImageLabel", {
                Size = UDim2.fromOffset(13, 13),
                BackgroundTransparency = 1,
                ImageColor3 = Theme.Muted,
                ScaleType = Enum.ScaleType.Fit,
                LayoutOrder = 1,
                ZIndex = 2,
                Parent = content,
            })
            applyIcon(tabIcon, tabOpts.Icon)
        end
        local tabLabel = label({
            Size = UDim2.new(0, 0, 1, 0),
            AutomaticSize = Enum.AutomaticSize.X,
            Text = tabName,
            TextSize = 13,
            FontFace = Fonts.Bold,
            TextColor3 = Theme.Muted,
            TextTruncate = Enum.TextTruncate.None,
            LayoutOrder = 2,
            ZIndex = 2,
            Parent = content,
        })
        local bar = create("Frame", {
            AnchorPoint = Vector2.new(0.5, 1),
            Position = UDim2.fromScale(0.5, 1),
            Size = UDim2.new(1, -16, 0, 2),
            BackgroundColor3 = Theme.Accent,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ZIndex = 3,
            Parent = button,
        })
        corner(bar, UDim.new(1, 0))

        local inner = create("Frame", {
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Visible = false,
            Parent = body,
        })
        Library._space(padding(inner, 0, 0, 6, 8), { 0, 0, 6, 8 })
        Library._space(create("UIListLayout", {
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 2),
            Parent = inner,
        }), 2)

        local page = setmetatable({
            Name = tabbox.Name .. " › " .. tabName,
            Title = tabName,
            Window = window,
            Parent = owner,
            Tabbox = tabbox,
            List = inner,
            Frame = box,
            _frame = box,
            _order = 0,
            _groupbox = true,
            _metrics = METRICS.Row,
            _items = {},
            _userVisible = false,
            _button = button,
            _label = tabLabel,
            _icon = tabIcon,
            _bar = bar,
        }, Tab)
        -- Search treats an unselected tab as folded: expanding it selects it.
        function page:IsCollapsed()
            return tabbox.Current ~= page
        end
        function page:Expand()
            tabbox:SelectTab(page)
        end
        function page:Collapse() end
        function page:Select()
            tabbox:SelectTab(page)
        end
        function page:SetTitle(text)
            page.Title = tostring(text)
            page.Name = tabbox.Name .. " › " .. page.Title
            tabLabel.Text = page.Title
        end
        function page:Destroy()
            for index = #page._items, 1, -1 do
                local element = page._items[index]
                if type(element.Destroy) == "function" then
                    element:Destroy()
                end
            end
            page._destroyed = true
            local at = table.find(tabbox.Tabs, page)
            if at then
                table.remove(tabbox.Tabs, at)
            end
            at = table.find(owner._groupboxes, page)
            if at then
                table.remove(owner._groupboxes, at)
            end
            button:Destroy()
            inner:Destroy()
            relayoutButtons()
            if tabbox.Current == page then
                tabbox.Current = nil
                if tabbox.Tabs[1] then
                    tabbox:SelectTab(tabbox.Tabs[1])
                end
            end
            window._controlsDirty = true
        end

        button.MouseEnter:Connect(function()
            if tabbox.Current ~= page then
                tween(tabLabel, { TextColor3 = Theme.Text }, 0.15)
            end
        end)
        button.MouseLeave:Connect(function()
            if tabbox.Current ~= page then
                tween(tabLabel, { TextColor3 = Theme.Muted }, 0.15)
            end
        end)
        button.Activated:Connect(function()
            tabbox:SelectTab(page)
        end)

        table.insert(tabbox.Tabs, page)
        table.insert(owner._groupboxes, page)
        relayoutButtons()
        if not tabbox.Current then
            tabbox:SelectTab(page)
        else
            paint(page, true)
        end
        return page
    end
    tabbox.CreateTab = tabbox.AddTab
    tabbox.Tab = tabbox.AddTab

    function tabbox:SetTitle(text)
        tabbox.Name = tostring(text)
        for _, page in ipairs(tabbox.Tabs) do
            page.Name = tabbox.Name .. " › " .. page.Title
        end
    end
    function tabbox:IsVisible()
        return tabbox._userVisible
    end
    function tabbox:SetVisible(visible)
        visible = visible and true or false
        if visible == tabbox._userVisible then
            return
        end
        tabbox._userVisible = visible
        if tabbox.Current then
            if not visible then
                closeOpen(tabbox.Current)
            end
            tabbox.Current._userVisible = visible
        end
        box.Visible = visible
        window._controlsDirty = true
    end
    if not tabbox._userVisible then
        box.Visible = false
    end
    function tabbox:Destroy()
        for index = #tabbox.Tabs, 1, -1 do
            tabbox.Tabs[index]:Destroy()
        end
        set.Counts[side] = math.max(set.Counts[side] - 1, 0)
        tabbox._destroyed = true
        window._controlsDirty = true
        box:Destroy()
    end

    for _, entry in ipairs(opts.Tabs or {}) do
        tabbox:AddTab(entry)
    end
    return tabbox
end

Tab.CreateTabbox = Tab.Tabbox
Tab.AddTabbox = Tab.Tabbox
function Tab:AddLeftTabbox(opts)
    opts = normalize(opts, { Title = "Name" })
    opts.Side = "Left"
    return self:Tabbox(opts)
end
function Tab:AddRightTabbox(opts)
    opts = normalize(opts, { Title = "Name" })
    opts.Side = "Right"
    return self:Tabbox(opts)
end

-- Button rows: equal-width buttons side by side.

function Tab:ButtonRow(opts)
    local specs = type(opts) == "table" and (opts.Buttons or opts) or {}
    local compact = metricsOf(self).Compact
    local boxHeight = TOUCH and 34 or 30
    local frame = card(self, "Frame", boxHeight + (compact and 4 or 14), {})
    local inset = compact and 14 or 7
    local holder = create("Frame", {
        Position = UDim2.fromOffset(inset, compact and 2 or 7),
        Size = UDim2.new(1, -inset * 2, 0, boxHeight),
        BackgroundTransparency = 1,
        Parent = frame,
    })
    local count = math.max(#specs, 1)
    local handle = { Buttons = {} }
    local names = {}
    for index, spec in ipairs(specs) do
        if type(spec) == "string" then
            spec = { Name = spec }
        end
        local text = spec.Name or spec.Title or "Button"
        table.insert(names, text)
        local button, text_ = softButton(holder, text, {
            Position = UDim2.new((index - 1) / count, (index - 1) * 6 / count, 0, 0),
            Size = UDim2.new(1 / count, -6 * (count - 1) / count, 1, 0),
        }, function()
            safeCall(spec.Callback)
        end)
        text_.TextSize = 13
        if spec.Style == "Primary" then
            tween(button, { BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.12 }, 0)
            tween(text_, { TextColor3 = Theme.AccentDark }, 0)
        elseif spec.Style == "Danger" then
            tween(text_, { TextColor3 = Theme.Error }, 0)
        end
        handle.Buttons[index] = { Button = button, Label = text_ }
    end
    function handle:SetText(index, text)
        local entry = handle.Buttons[index]
        if entry then
            entry.Label.Text = tostring(text)
        end
    end
    return finishElement(self, { Name = table.concat(names, " "), Visible = not (type(opts) == "table" and opts.Visible == false) }, handle, frame, "ButtonRow")
end

-- A text box with an action button beside it, for naming new configs and themes.
-- Without buttonText the box spans the row on its own.
local function actionInput(tab, placeholder, buttonText, callback)
    local boxHeight = TOUCH and 34 or 30
    local frame = card(tab, "Frame", boxHeight + 4, {})
    local inset = metricsOf(tab).Compact and 14 or 7
    local box
    local button = buttonText and softButton(frame, buttonText, {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -inset, 0, 2),
        Size = UDim2.fromOffset(0, boxHeight),
        AutomaticSize = Enum.AutomaticSize.X,
    }, function()
        safeCall(callback, box.Text)
    end)
    local holder = create("Frame", {
        Position = UDim2.fromOffset(inset, 2),
        Size = UDim2.new(1, -(inset * 2 + (button and 70 or 0)), 0, boxHeight),
        BackgroundColor3 = Theme.Surface,
        BorderSizePixel = 0,
        Parent = frame,
    })
    corner(holder, UDim.new(0, 6))
    local holderStroke = stroke(holder)
    box = create("TextBox", {
        Position = UDim2.fromOffset(8, 0),
        Size = UDim2.new(1, -16, 1, 0),
        BackgroundTransparency = 1,
        Text = "",
        PlaceholderText = placeholder,
        PlaceholderColor3 = Theme.Muted,
        TextColor3 = Theme.Text,
        TextSize = 13,
        FontFace = Fonts.Regular,
        TextXAlignment = Enum.TextXAlignment.Center,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ClearTextOnFocus = false,
        Parent = holder,
    })
    box.Focused:Connect(function()
        tween(holderStroke, { Color = Theme.StrokeHover }, 0.15)
    end)
    box.FocusLost:Connect(function(enterPressed)
        tween(holderStroke, { Color = Theme.Stroke }, 0.2)
        if enterPressed and box.Text ~= "" then
            safeCall(callback, box.Text)
        end
    end)
    if button then
        local function fit()
            local width = button.AbsoluteSize.X / tab.Window.Scale.Scale
            holder.Size = UDim2.new(1, -(inset * 2 + width + 6), 0, boxHeight)
        end
        button:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
        task.defer(fit)
    end
    return finishElement(tab, { Name = placeholder }, {
        Get = function()
            return box.Text
        end,
        Set = function(_, value)
            box.Text = tostring(value or "")
        end,
    }, frame, "ActionInput")
end

local function trim(text)
    return (tostring(text or ""):match("^%s*(.-)%s*$"))
end

-- An always-open single-pick list, for the config manager's saved configs.
-- tagsOf(name) returns short markers drawn at the row's right edge.
local function pickList(tab, names, default, rows, tagsOf, onPick, onOpen)
    local ROW = TOUCH and 30 or 24
    local listHeight = ROW * (rows or 5) + 8
    local frame = card(tab, "Frame", listHeight + 4, {})
    local inset = metricsOf(tab).Compact and 14 or 7
    local holder = create("Frame", {
        Position = UDim2.fromOffset(inset, 2),
        Size = UDim2.new(1, -inset * 2, 0, listHeight),
        BackgroundColor3 = Theme.Background,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Parent = frame,
    })
    corner(holder, UDim.new(0, 6))
    stroke(holder)
    local scroll = create("ScrollingFrame", {
        Position = UDim2.fromOffset(4, 4),
        Size = UDim2.new(1, -8, 1, -8),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = Theme.Stroke,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Parent = holder,
    })
    create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Parent = scroll })
    local empty = label({
        Size = UDim2.new(1, 0, 0, ROW),
        Text = "no configs yet",
        TextColor3 = Theme.Muted,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Center,
        Parent = holder,
    })
    local selected, buttons = nil, {}

    local function paint(instant)
        for name, entry in pairs(buttons) do
            local on = name == selected
            tween(entry.Button, { BackgroundTransparency = on and 0.82 or 1 }, instant and 0 or 0.15)
            tween(entry.Label, { TextColor3 = on and Theme.Accent or Theme.Text }, instant and 0 or 0.15)
            entry.Bar.Visible = on
            local tags = tagsOf and tagsOf(name) or ""
            entry.Tags.Text = tags
            entry.Label.Size = UDim2.new(1, -(18 + entry.Tags.TextBounds.X + (tags ~= "" and 6 or 0)), 1, 0)
        end
    end

    local function pick(name)
        if selected == name then
            return
        end
        selected = name
        paint()
        safeCall(onPick, name)
    end

    local handle = {}
    function handle:Refresh(list)
        for _, entry in pairs(buttons) do
            entry.Button:Destroy()
        end
        buttons = {}
        for index, name in ipairs(list or {}) do
            local button = create("TextButton", {
                Size = UDim2.new(1, -4, 0, ROW),
                BackgroundColor3 = Theme.Accent,
                BackgroundTransparency = 1,
                Text = "",
                AutoButtonColor = false,
                LayoutOrder = index,
                Parent = scroll,
            })
            corner(button, UDim.new(0, 4))
            local bar = create("Frame", {
                Position = UDim2.new(0, 0, 0.5, -6),
                Size = UDim2.fromOffset(2, 12),
                BackgroundColor3 = Theme.Accent,
                BorderSizePixel = 0,
                Visible = false,
                Parent = button,
            })
            local text = label({
                Position = UDim2.fromOffset(10, 0),
                Size = UDim2.new(1, -18, 1, 0),
                Text = name,
                TextSize = 13,
                TextTruncate = Enum.TextTruncate.AtEnd,
                Parent = button,
            })
            local tags = label({
                AnchorPoint = Vector2.new(1, 0),
                Position = UDim2.new(1, -8, 0, 0),
                Size = UDim2.new(0, 0, 1, 0),
                AutomaticSize = Enum.AutomaticSize.X,
                TextColor3 = Theme.Muted,
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Right,
                Parent = button,
            })
            local lastClick = 0
            button.MouseButton1Click:Connect(function()
                -- A second click on the picked row loads it.
                if selected == name and os.clock() - lastClick < 0.35 then
                    lastClick = 0
                    safeCall(onOpen, name)
                    return
                end
                lastClick = os.clock()
                pick(name)
            end)
            button.MouseEnter:Connect(function()
                if selected ~= name then
                    tween(button, { BackgroundTransparency = 0.93 }, 0.1)
                end
            end)
            button.MouseLeave:Connect(function()
                if selected ~= name then
                    tween(button, { BackgroundTransparency = 1 }, 0.15)
                end
            end)
            buttons[name] = { Button = button, Label = text, Tags = tags, Bar = bar }
        end
        if selected and not buttons[selected] then
            pick(nil)
        end
        empty.Visible = next(buttons) == nil
        paint(true)
    end
    function handle:Get()
        return selected
    end
    function handle:Set(name)
        pick(name and buttons[name] and name or nil)
    end
    function handle:Repaint()
        paint(true)
    end
    handle:Refresh(names)
    handle:Set(default)
    return finishElement(tab, { Name = "Configs" }, handle, frame, "PickList")
end

-- Managers go in their own groupbox when added straight to a tab.
local function managerHost(tab, opts, name, icon)
    if tab._groupbox then
        return tab
    end
    local host = tab:Groupbox({ Name = opts.Name or name, Icon = opts.Icon or icon, Side = opts.Side })
    -- Library chrome, not a script feature: the feature list skips it.
    host._manager = true
    return host
end

function Tab:ConfigManager(opts)
    opts = normalize(opts, { Title = "Name" })
    local host = managerHost(self, opts, "Configs", "folder")
    local window = self.Window
    local manager = {}
    local list, status, modeList

    local function notify(ok, title, detail)
        window:Notify({ Title = title, Content = detail, Type = ok and "Success" or "Error", Duration = 3 })
    end

    local autoToggle
    local function refreshStatus()
        if not status then
            return
        end
        local count = #window:ListConfigs()
        status:Set(("%d saved  ·  loaded: %s  ·  auto: %s"):format(count, window.LoadedConfig or "none", window:GetAutoload() or "none"))
        list:Repaint()
        if autoToggle then
            local picked = list:Get()
            autoToggle:Set(picked ~= nil and window:GetAutoload() == picked, true)
        end
    end

    local function pickedName()
        local name = list:Get()
        if not name then
            notify(false, "No config selected", "Pick one from the list first")
        end
        return name
    end

    local names = window:ListConfigs()
    local initial = window.LoadedConfig or window:GetAutoload()
    local nameInput
    list = pickList(host, names, table.find(names, initial) and initial or nil, opts.Rows, function(name)
        local tags = {}
        if name == window.LoadedConfig then
            table.insert(tags, "loaded")
        end
        if name == window:GetAutoload() then
            table.insert(tags, "auto")
        end
        return table.concat(tags, " · ")
    end, function(name)
        if nameInput then
            nameInput:Set(name or "")
        end
        refreshStatus()
    end, function(name)
        manager:Load(name)
    end)
    status = host:Label("0 saved")
    host:Label("Config Name:")
    nameInput = actionInput(host, opts.Placeholder or "Type config name here...", nil, function(text)
        manager:Create(text)
    end)
    host:ButtonRow({
        { Name = "Save", Callback = function() manager:Save() end },
        { Name = "Load", Callback = function() manager:Load() end },
    })
    host:ButtonRow({
        { Name = "Delete", Style = "Danger", Callback = function() manager:Delete() end },
        { Name = "Refresh", Callback = function() manager:Refresh() end },
    })
    autoToggle = host:Toggle({
        Name = "Auto Load Config",
        Desc = "Loads the selected config on launch",
        Callback = function(value)
            local picked = list:Get()
            if not picked then
                notify(false, "No config selected", "Pick one from the list first")
            elseif value ~= (window:GetAutoload() == picked) then
                if value then
                    manager:SetAutoload(picked)
                else
                    manager:ClearAutoload()
                end
            end
            refreshStatus()
        end,
    })
    host:Divider({ Text = "more" })
    host:ButtonRow({
        { Name = "Rename", Callback = function() manager:Rename(nil, nameInput:Get()) end },
        { Name = "Reset", Style = "Danger", Callback = function() manager:Reset() end },
    })
    modeList = host:Dropdown({
        Name = "Autoload mode",
        Stacked = true,
        Options = { "All accounts", "This account" },
        Default = window:GetAutoloadMode() == "Account" and "This account" or "All accounts",
        AllowNone = false,
        Callback = function(choice)
            manager:SetAutoloadMode(choice == "This account" and "Account" or "Global")
        end,
    })
    host:Divider({ Text = "share" })
    host:Button({ Name = "Copy code", Callback = function() manager:Export() end })
    local codeInput = actionInput(host, "paste a config code...", nil, function(text)
        manager:Import(text)
    end)
    host:Button({ Name = "Import code", Callback = function() manager:Import(codeInput:Get()) end })

    function manager:Refresh()
        local names = window:ListConfigs()
        local keep = list:Get()
        list:Refresh(names, true)
        if keep and not table.find(names, keep) then
            list:Set(window.LoadedConfig and table.find(names, window.LoadedConfig) and window.LoadedConfig or nil, true)
        end
        refreshStatus()
    end

    local function select(name)
        manager:Refresh()
        list:Set(name, true)
    end

    function manager:Create(name)
        name = trim(name)
        if name == "" then
            notify(false, "Name the config", "Type a name before creating it")
            return
        end
        if not validConfigName(name) then
            notify(false, "Invalid name", 'Names cannot contain \\ / : * ? " < > |')
            return
        end
        local ok, err = window:SaveConfig(name)
        if ok then
            window.LoadedConfig = name
            nameInput:Set("")
            select(name)
        end
        notify(ok, ok and "Config created" or "Create failed", ok and name or tostring(err))
    end

    function manager:Save(name)
        local typed = trim(nameInput:Get())
        if not name and typed ~= "" and typed ~= list:Get() then
            return manager:Create(typed)
        end
        name = name or list:Get()
        if not name then
            local typed = trim(nameInput:Get())
            if typed == "" then
                notify(false, "No config selected", "Pick one from the list or type a name")
                return
            end
            return manager:Create(typed)
        end
        local ok, err = window:SaveConfig(name)
        if ok then
            window.LoadedConfig = name
            refreshStatus()
        end
        notify(ok, ok and "Config saved" or "Save failed", ok and name or tostring(err))
    end

    function manager:Load(name)
        name = name or pickedName()
        if not name then
            return
        end
        local ok, err = window:LoadConfig(name)
        refreshStatus()
        notify(ok, ok and "Config loaded" or "Load failed", ok and name or tostring(err))
    end

    function manager:Delete(name)
        name = name or pickedName()
        if not name then
            return
        end
        window:Confirm({
            Title = "Delete config",
            Content = "Remove " .. name .. "? This cannot be undone.",
            Icon = "trash-2",
            ConfirmText = "Delete",
            Callback = function()
                local ok, err = window:DeleteConfig(name)
                if ok then
                    if window:GetAutoload("Account") == name then
                        window:SetAutoload(nil, "Account")
                    end
                    if window:GetAutoload("Global") == name then
                        window:SetAutoload(nil, "Global")
                    end
                    list:Set(nil, true)
                end
                manager:Refresh()
                notify(ok, ok and "Config deleted" or "Delete failed", ok and name or tostring(err))
            end,
        })
    end

    function manager:Rename(name, newName)
        name = name or pickedName()
        if not name then
            return
        end
        newName = trim(newName)
        if newName == "" then
            notify(false, "Name the config", "Type the new name in the name box")
            return
        end
        if not validConfigName(newName) then
            notify(false, "Invalid name", 'Names cannot contain \\ / : * ? " < > |')
            return
        end
        local ok, err = window:RenameConfig(name, newName)
        if ok then
            nameInput:Set("")
            select(newName)
        end
        notify(ok, ok and "Config renamed" or "Rename failed", ok and (name .. " -> " .. newName) or tostring(err))
    end

    function manager:Reset()
        window:Confirm({
            Title = "Reset settings",
            Content = "Put every setting back to its default and delete this script's folder? Saved configs, themes and autoload are removed for good.",
            Icon = "rotate-ccw",
            ConfirmText = "Reset",
            Callback = function()
                window:ResetConfig()
                local wiped = window:ClearWorkspace()
                window:_applyDefaultTheme()
                list:Set(nil, true)
                manager:Refresh()
                modeList:Set("All accounts", true)
                notify(wiped, wiped and "Settings reset" or "Reset incomplete",
                    wiped and "Everything is back to its default" or "Some files in " .. window.ConfigFolder .. " could not be deleted")
            end,
        })
    end

    function manager:SetAutoload(name)
        name = name or pickedName()
        if not name then
            return
        end
        local ok, err = window:SetAutoload(name)
        refreshStatus()
        notify(ok, ok and "Autoload set" or "Autoload failed", ok and name or tostring(err))
    end

    function manager:ClearAutoload()
        local current = window:GetAutoload()
        if not current then
            notify(false, "No autoload", "Nothing is set to autoload")
            return
        end
        local ok, err = window:SetAutoload(nil)
        refreshStatus()
        notify(ok, ok and "Autoload cleared" or "Clear failed", ok and current or tostring(err))
    end

    function manager:ToggleAutoload(name)
        name = name or pickedName()
        if not name then
            return
        end
        if window:GetAutoload() == name then
            manager:ClearAutoload()
        else
            manager:SetAutoload(name)
        end
    end

    function manager:SetAutoloadMode(mode)
        local ok, err = window:SetAutoloadMode(mode)
        local label_ = mode == "Account" and "This account" or "All accounts"
        if modeList:Get() ~= label_ then
            modeList:Set(label_, true)
        end
        notify(ok ~= false, ok ~= false and "Autoload mode" or "Mode change failed", ok ~= false and label_ or tostring(err))
    end

    function manager:Export(name)
        local code, err = window:ExportConfig(name)
        if not code then
            notify(false, "Export failed", tostring(err))
            return nil
        end
        window:CopyToClipboard(code, "Config code")
        return code
    end

    function manager:Import(code)
        code = trim(code)
        if code == "" then
            notify(false, "Nothing to import", "Paste a config code first")
            return
        end
        local data, info = window:DecodeConfig(code)
        if not data then
            notify(false, "Import failed", "Invalid config code")
            return
        end
        -- The typed name wins; otherwise the code's own name, never overwriting a config.
        local saveAs = trim(nameInput:Get())
        if saveAs == "" then
            saveAs = nil
            if validConfigName(info.Name) then
                saveAs = info.Name
                local index = 2
                while window:ConfigExists(saveAs) do
                    saveAs = ("%s (%d)"):format(info.Name, index)
                    index += 1
                end
            end
        elseif not validConfigName(saveAs) then
            notify(false, "Invalid name", 'Names cannot contain \\ / : * ? " < > |')
            return
        end
        local function run()
            local ok, err = window:ImportConfig(code, saveAs, true)
            if ok then
                codeInput:Set("")
                if saveAs then
                    nameInput:Set("")
                    select(saveAs)
                end
            end
            notify(ok, ok and "Config imported" or "Import failed", ok and (saveAs or "Applied to current settings") or tostring(err))
        end
        if info.Folder and info.Folder ~= window.ConfigFolder then
            window:Confirm({
                Title = "Different script",
                Content = ("This config was made for %s. Import it anyway? Only matching settings are applied."):format(info.Folder),
                Icon = "triangle-alert",
                ConfirmText = "Import",
                Callback = run,
            })
            return
        end
        run()
    end

    local disconnect = window:OnConfigChanged(function()
        -- Configs can arrive from elsewhere, so the list is reread.
        manager:Refresh()
        if window.LoadedConfig and list:Get() == nil then
            list:Set(window.LoadedConfig, true)
        end
    end)
    status._listeners = status._listeners or {}
    table.insert(status._listeners, disconnect)

    refreshStatus()
    return manager
end

local PRESET_ORDER = { "Feather" }

local function presetNames()
    local names, seen = {}, {}
    for _, name in ipairs(PRESET_ORDER) do
        if Library.ThemePresets[name] then
            table.insert(names, name)
            seen[name] = true
        end
    end
    local extra = {}
    for name in pairs(Library.ThemePresets) do
        if not seen[name] then
            table.insert(extra, name)
        end
    end
    table.sort(extra)
    for _, name in ipairs(extra) do
        table.insert(names, name)
    end
    return names
end

function Tab:ThemeManager(opts)
    opts = normalize(opts, { Title = "Name" })
    local host = managerHost(self, opts, "Themes", "palette")
    local window = self.Window
    local manager = {}
    local themes, status, defaultRow, presets
    local weather, weatherMode, dim, transparent, dragSkeleton, islandStyle
    local background, backgroundInput, backgroundOpacity, backgroundLabel
    local uiScale, density, adaptive, cornerRadius

    local function notify(ok, title, detail)
        window:Notify({ Title = title, Content = detail, Type = ok and "Success" or "Error", Duration = 3 })
    end

    local function refreshStatus()
        local current = window:GetDefaultTheme()
        status:Set("Default theme: " .. (current or "none"))
        local picked = themes:Get() or presets:Get()
        defaultRow:SetText(2, (picked and picked == current) and "Clear Default" or "Set Default")
    end

    local function pickedTheme()
        local name = themes:Get()
        if not name then
            notify(false, "No theme selected", "Pick one from the list first")
        end
        return name
    end

    presets = host:Dropdown({
        Name = "Preset",
        Options = presetNames(),
        Default = Library.ThemePresets[Library.ThemeName or ""] and Library.ThemeName or nil,
        NoneText = "custom",
        AllowNone = false,
        Callback = function(name)
            if name then
                Library:SetTheme(name)
                themes:Set(nil, true)
                refreshStatus()
            end
        end,
    })
    -- Menu look (weather, scale, background...) gets its own groupbox, apart from the colors.
    local menu = host
    if not self._groupbox and opts.Menu ~= false then
        menu = self:Groupbox({ Name = opts.MenuName or "Menu", Icon = opts.MenuIcon or "monitor", Side = opts.MenuSide or opts.Side })
        menu._manager = true
    end
    local labels = { None = "None", Feathers = "Feathers", Snow = "Snow", Rain = "Rain", Ember = "Hell Fire", Sakura = "Sakura", Fireflies = "Fireflies", Matrix = "Matrix" }
    if window._backdrop and opts.Weather ~= false then
        weather = menu:Dropdown({
            Name = "Weather",
            Options = { "Feathers", "Snow", "Rain", "Hell Fire", "Sakura", "Fireflies", "Matrix", "None" },
            Default = labels[window.Weather] or "None",
            AllowNone = false,
            Callback = function(name)
                if name then
                    window:SetWeather(name)
                end
            end,
        })
    end
    if window._backdrop and opts.Weather ~= false then
        weatherMode = menu:Dropdown({
            Name = "Weather Mode",
            Options = { "Screen", "UI" },
            Default = window.WeatherMode,
            AllowNone = false,
            Callback = function(mode)
                if mode then
                    window:SetWeatherMode(mode)
                end
            end,
        })
    end
    if window._backdrop and opts.Dim ~= false then
        dim = menu:Toggle({
            Name = "Dim",
            Default = window._backdropDim,
            Callback = function(value)
                window:SetDim(value)
            end,
        })
    end
    if opts.Transparent ~= false then
        transparent = menu:Toggle({
            Name = "Transparent",
            Default = window.Transparent == true,
            Callback = function(value)
                window:SetTransparent(value)
            end,
        })
    end
    if opts.DragSkeleton ~= false and opts.DragStyle ~= false then
        dragSkeleton = menu:Dropdown({
            Name = "Drag Style",
            Options = Library.DragStyles,
            Default = window.DragStyle,
            AllowNone = false,
            Callback = function(style)
                if style then
                    window:SetDragStyle(style)
                end
            end,
        })
    end
    if opts.IslandStyle ~= false then
        islandStyle = menu:Dropdown({
            Name = "Dynamic Island",
            Options = Library.IslandStyles,
            Default = window.IslandStyle,
            AllowNone = false,
            Callback = function(style)
                if style then
                    window:SetIslandStyle(style)
                end
            end,
        })
    end
    if opts.AdaptiveSize ~= false then
        adaptive = menu:Toggle({
            Name = "Auto DPI",
            Default = window:GetAdaptiveSize(),
            Callback = function(value)
                window:SetAdaptiveSize(value)
            end,
        })
    end
    if opts.Scale ~= false then
        uiScale = menu:Slider({
            Name = "UI Scale",
            Min = 60,
            Max = 150,
            Increment = 5,
            Default = math.floor(window:GetUIScale() * 100 + 0.5),
            Suffix = "%",
            -- Rescaling mid-drag would move the slider out from under the
            -- pointer, so a drag applies on release.
            Callback = function(value)
                if not (uiScale and uiScale.Dragging) then
                    window:SetUIScale(value / 100)
                end
            end,
            OnRelease = function(value)
                window:SetUIScale(value / 100)
            end,
        })
    end
    if opts.Density ~= false then
        density = menu:Dropdown({
            Name = "Density",
            Options = { "Compact", "Default", "Comfortable" },
            Default = Library.Density,
            AllowNone = false,
            Callback = function(mode)
                if mode then
                    Library:SetDensity(mode)
                end
            end,
        })
    end
    if opts.CornerRadius ~= false then
        cornerRadius = menu:Slider({
            Name = "Corner Radius",
            Min = 0,
            Max = 20,
            Increment = 1,
            Default = Library:GetCornerRadius(),
            Suffix = "px",
            Callback = function(value)
                Library:SetCornerRadius(value)
            end,
        })
    end
    if opts.Background ~= false then
        -- The dropdown shows listed images by name, "custom" for ids and links.
        backgroundLabel = function(source)
            if source == nil or source == "" then
                return "None"
            end
            return table.find(window:ListBackgrounds(), source) and source or nil
        end
        local function applyBackground(source, fromList)
            task.spawn(function()
                local ok, err = window:SetBackground(source)
                if ok and not fromList then
                    background:Set(backgroundLabel(window.Background), true)
                elseif not ok and err ~= "replaced by a newer background" then
                    notify(false, "Background failed", tostring(err))
                end
            end)
        end
        local options = window:ListBackgrounds()
        table.insert(options, 1, "None")
        background = menu:Dropdown({
            Name = "Background",
            Options = options,
            Default = backgroundLabel(window.Background),
            NoneText = "custom",
            AllowNone = false,
            Callback = function(name)
                if name then
                    applyBackground(name, true)
                end
            end,
        })
        backgroundInput = actionInput(menu, "image id or url", "Set", function(text)
            text = trim(text)
            if text == "" then
                notify(false, "No image", "Paste an image id or link first")
                return
            end
            applyBackground(text)
        end)
        backgroundOpacity = menu:Slider({
            Name = "Background Opacity",
            Min = 0,
            Max = 100,
            Default = math.floor((1 - window.BackgroundTransparency) * 100 + 0.5),
            Suffix = "%",
            Callback = function(value)
                window:SetBackgroundTransparency(1 - value / 100)
            end,
        })
    end
    local nameInput = actionInput(host, opts.Placeholder or "theme name", "Create", function(text)
        manager:Create(text)
    end)
    themes = host:Dropdown({
        Name = "Theme",
        Options = window:ListThemes(),
        Default = (function()
            local current = window:GetDefaultTheme()
            return current and not Library.ThemePresets[current] and current or nil
        end)(),
        EmptyText = "no themes",
        NoneText = "select",
        Callback = function()
            refreshStatus()
        end,
    })
    host:ButtonRow({
        { Name = "Save", Callback = function() manager:Save() end },
        { Name = "Load", Callback = function() manager:Load() end },
    })
    defaultRow = host:ButtonRow({
        { Name = "Delete", Callback = function() manager:Delete() end },
        { Name = "Set Default", Callback = function() manager:ToggleDefault() end },
    })
    status = host:Label("Default theme: none")

    function manager:Refresh()
        themes:Refresh(window:ListThemes(), true)
        if background then
            local options = window:ListBackgrounds()
            table.insert(options, 1, "None")
            background:Refresh(options, true, true)
        end
        refreshStatus()
    end

    function manager:Create(name)
        name = trim(name)
        if name == "" then
            notify(false, "Name the theme", "Type a name before creating it")
            return
        end
        if Library.ThemePresets[name] then
            notify(false, "Name taken", name .. " is a built-in preset")
            return
        end
        local ok, err = window:SaveTheme(name)
        manager:Refresh()
        if ok then
            themes:Set(name, true)
            nameInput:Set("")
            refreshStatus()
        end
        notify(ok, ok and "Theme created" or "Create failed", ok and name or tostring(err))
    end

    function manager:Save(name)
        name = name or pickedTheme()
        if not name then
            return
        end
        local ok, err = window:SaveTheme(name)
        notify(ok, ok and "Theme saved" or "Save failed", ok and name or tostring(err))
    end

    function manager:Load(name)
        name = name or pickedTheme()
        if not name then
            return
        end
        local ok, err = window:LoadTheme(name)
        if ok then
            presets:Set(nil, true)
        end
        notify(ok ~= false, ok and "Theme loaded" or "Load failed", ok and name or tostring(err))
    end

    function manager:Delete(name)
        name = name or pickedTheme()
        if not name then
            return
        end
        window:Confirm({
            Title = "Delete theme",
            Content = "Remove " .. name .. "? This cannot be undone.",
            Icon = "trash-2",
            ConfirmText = "Delete",
            Callback = function()
                local ok, err = window:DeleteTheme(name)
                manager:Refresh()
                notify(ok, ok and "Theme deleted" or "Delete failed", ok and name or tostring(err))
            end,
        })
    end

    function manager:ToggleDefault(name)
        name = name or themes:Get() or presets:Get()
        if not name then
            notify(false, "Nothing selected", "Pick a theme or a preset first")
            return
        end
        local clearing = window:GetDefaultTheme() == name
        local ok, err = window:SetDefaultTheme(not clearing and name or nil)
        refreshStatus()
        notify(ok ~= false, clearing and "Default cleared" or "Default theme set", ok ~= false and name or tostring(err))
    end

    if opts.Customize ~= false then
        host:Divider()
        local fields = opts.Colors or {
            { "Accent", "Accent" },
            { "Background", "Background" },
            { "Sidebar", "Sidebar" },
            { "Surface2", "Surface" },
            { "Text", "Text" },
            { "Muted", "Muted text" },
        }
        for _, field in ipairs(fields) do
            local key, title = field[1], field[2] or field[1]
            local pending, scheduled = nil, false
            local picker
            picker = host:ColorPicker({
                Name = title,
                Default = Theme[key],
                Callback = function(color)
                    -- Dragging the picker fires every frame; repaint at most
                    -- a dozen times a second.
                    pending = color
                    if scheduled then
                        return
                    end
                    scheduled = true
                    task.delay(0.08, function()
                        scheduled = false
                        Library:SetTheme({ [key] = pending }, true)
                        presets:Set(nil, true)
                    end)
                end,
            })
            table.insert(Library._themeListeners, function()
                if picker.Value ~= Theme[key] then
                    picker:Set(Theme[key], true)
                end
            end)
        end
    end

    -- One hidden flag carries the palette and the look settings above, so
    -- configs save and load the theme. Not a flag per toggle: flagged toggles
    -- would count as running features on the minimized island.
    if opts.Flag ~= false then
        local flag = type(opts.Flag) == "string" and opts.Flag or "__Theme"
        local look = { _type = "Theme", _searchName = "Theme", _searchKey = "theme", _listeners = {} }

        function look:Get()
            local colors = {}
            for _, key in ipairs(THEME_KEYS) do
                colors[key] = colorToHex(Theme[key])
            end
            return {
                Name = presets:Get() or themes:Get(),
                Colors = colors,
                Weather = weather and window.Weather or nil,
                WeatherMode = weatherMode and window.WeatherMode or nil,
                -- if-expressions, not and/or: a switched-off value is false, not nil.
                Dim = if dim then window._backdropDim == true else nil,
                Transparent = if transparent then window.Transparent == true else nil,
                DragStyle = dragSkeleton and window.DragStyle or nil,
                IslandStyle = islandStyle and window.IslandStyle or nil,
                CornerRadius = cornerRadius and Library:GetCornerRadius() or nil,
                UIScale = uiScale and window:GetUIScale() or nil,
                AdaptiveSize = if adaptive then window:GetAdaptiveSize() else nil,
                Density = density and Library.Density or nil,
                -- "" is no background; a missing field leaves it alone on load.
                Background = background and (window.Background or "") or nil,
                BackgroundTransparency = background and window.BackgroundTransparency or nil,
            }
        end

        function look:Set(value)
            if type(value) ~= "table" then
                return
            end
            if type(value.Colors) == "table" then
                Library:SetTheme(value.Colors)
            end
            local name = type(value.Name) == "string" and value.Name or nil
            if name and Library.ThemePresets[name] then
                Library.ThemeName = name
                presets:Set(name, true)
                themes:Set(nil, true)
            else
                if name then
                    Library.ThemeName = name
                end
                presets:Set(nil, true)
                themes:Set(name and table.find(window:ListThemes(), name) and name or nil, true)
            end
            if weather and type(value.Weather) == "string" then
                window:SetWeather(value.Weather)
                weather:Set(labels[window.Weather] or "None", true)
            end
            if weatherMode and type(value.WeatherMode) == "string" then
                window:SetWeatherMode(value.WeatherMode)
                weatherMode:Set(window.WeatherMode, true)
            end
            if dim and type(value.Dim) == "boolean" then
                window:SetDim(value.Dim)
                dim:Set(value.Dim, true)
            end
            if transparent and type(value.Transparent) == "boolean" then
                window:SetTransparent(value.Transparent)
                transparent:Set(value.Transparent, true)
            end
            if dragSkeleton and type(value.DragStyle) == "string" then
                dragSkeleton:Set(window:SetDragStyle(value.DragStyle), true)
            elseif dragSkeleton and type(value.DragSkeleton) == "boolean" then
                -- Configs saved before drag styles.
                window:SetDragSkeleton(value.DragSkeleton)
                dragSkeleton:Set(window.DragStyle, true)
            end
            if islandStyle and type(value.IslandStyle) == "string" then
                islandStyle:Set(window:SetIslandStyle(value.IslandStyle), true)
            end
            if cornerRadius and tonumber(value.CornerRadius) then
                cornerRadius:Set(Library:SetCornerRadius(value.CornerRadius), true)
            end
            if adaptive and type(value.AdaptiveSize) == "boolean" then
                window:SetAdaptiveSize(value.AdaptiveSize)
                adaptive:Set(value.AdaptiveSize, true)
            end
            if uiScale and tonumber(value.UIScale) then
                window:SetUIScale(tonumber(value.UIScale))
                uiScale:Set(math.floor(window:GetUIScale() * 100 + 0.5), true)
            end
            if density and type(value.Density) == "string" then
                density:Set(Library:SetDensity(value.Density), true)
            end
            if background and tonumber(value.BackgroundTransparency) then
                window:SetBackgroundTransparency(tonumber(value.BackgroundTransparency))
                backgroundOpacity:Set(math.floor((1 - window.BackgroundTransparency) * 100 + 0.5), true)
            end
            if background and type(value.Background) == "string" and value.Background ~= (window.Background or "") then
                local source = value.Background
                background:Set(backgroundLabel(source), true)
                -- A web image may download first; don't hold up the rest of the config.
                task.spawn(window.SetBackground, window, source)
            end
            refreshStatus()
        end

        Library.Flags[flag] = look
        window:_flagCreated(flag, look)
    end

    -- A reset wipes the themes folder, so drop the stale list.
    window._workspaceListeners = window._workspaceListeners or {}
    table.insert(window._workspaceListeners, function()
        themes:Set(nil, true)
        manager:Refresh()
    end)

    refreshStatus()
    return manager
end

Tab.CreateButtonRow = Tab.ButtonRow
Tab.CreateConfigManager = Tab.ConfigManager
Tab.CreateThemeManager = Tab.ThemeManager

-- Status: read-only key/value lines, mostly for groupboxes, in several styles.

local STATUS_HEIGHT = { Plain = 18, Row = 20, Badge = 24, Dot = 20, Bar = 34, Stat = 44 }

-- Tone: a theme key, a Color3 or "#rrggbb".
local function toneColor(tone)
    return Library._color(tone) or Theme.Accent
end

local function formatNumber(value)
    if value == math.floor(value) then
        return tostring(math.floor(value))
    end
    return string.format("%.1f", value)
end

local function parseFraction(value, max)
    if type(value) == "number" and type(max) == "number" then
        return value, max
    end
    if type(value) == "string" then
        local cleaned = (value:gsub(",", ""))
        local current, total = cleaned:match("^%s*(%-?[%d%.]+)%s*/%s*(%-?[%d%.]+)")
        if current then
            return tonumber(current), tonumber(total)
        end
    end
    return nil, nil
end

function Tab:Status(opts)
    opts = normalize(opts, { Title = "Name", Text = "Value", Content = "Value", CurrentValue = "Value", Default = "Value" })
    local style = STATUS_HEIGHT[opts.Style] and opts.Style or "Plain"
    local compact = metricsOf(self).Compact
    local window = self.Window
    local height = STATUS_HEIGHT[style]
    -- Obsidian-style: no card, the text sits straight on the groupbox.
    local pad = 1
    local frame, frameStroke = card(self, "Frame", height + pad * 2, opts)
    frame.BackgroundTransparency = 1
    frameStroke.Transparency = 1
    frameStroke:SetAttribute("Hidden", true)
    local inset = compact and 14 or 2
    local holder = create("Frame", {
        Position = UDim2.fromOffset(inset, pad),
        Size = UDim2.new(1, -inset * 2, 0, height),
        BackgroundTransparency = 1,
        Parent = frame,
    })

    local handle = { Value = opts.Value, Max = opts.Max, Tone = opts.Tone or "Accent", Name = opts.Name or "", Color = opts.Color or opts.ValueColor }
    local keyLabel, valueLabel, chip, chipStroke, dot, pulse, fill
    local tinted = false

    local function keyText()
        return style == "Plain" and (handle.Name .. ":") or handle.Name
    end

    if style == "Plain" then
        -- The value sits after the key and wraps beneath itself, growing the row.
        frame.AutomaticSize = Enum.AutomaticSize.Y
        holder.AutomaticSize = Enum.AutomaticSize.Y
        keyLabel = label({
            Size = UDim2.new(0, 0, 0, height),
            AutomaticSize = Enum.AutomaticSize.X,
            TextSize = 14,
            FontFace = Fonts.Regular,
            TextColor3 = Theme.Text,
            TextTransparency = 0.4,
            TextTruncate = Enum.TextTruncate.None,
            TextYAlignment = Enum.TextYAlignment.Top,
            Parent = holder,
        })
        valueLabel = label({
            TextSize = 14,
            TextColor3 = Theme.Text,
            TextTruncate = Enum.TextTruncate.None,
            TextYAlignment = Enum.TextYAlignment.Top,
            Parent = holder,
        })
        local wrap = opts.Wrap ~= false
        local function place()
            local x = keyLabel.TextBounds.X + 5
            valueLabel.Position = UDim2.fromOffset(x, 0)
            if wrap then
                valueLabel.Size = UDim2.new(1, -x, 0, height)
                valueLabel.AutomaticSize = Enum.AutomaticSize.Y
            else
                valueLabel.Size = UDim2.new(0, 0, 0, height)
                valueLabel.AutomaticSize = Enum.AutomaticSize.X
            end
            valueLabel.TextWrapped = wrap
        end
        keyLabel:GetPropertyChangedSignal("TextBounds"):Connect(place)
        place()
        -- false keeps the value on one line; true lets it wrap again.
        function handle:SetWrap(value)
            wrap = value ~= false
            place()
        end
    elseif style == "Stat" then
        keyLabel = label({
            Position = UDim2.fromOffset(0, 1),
            Size = UDim2.new(1, 0, 0, 16),
            TextSize = 13,
            TextColor3 = Theme.Text,
            TextTransparency = 0.4,
            Parent = holder,
        })
        valueLabel = label({
            Position = UDim2.fromOffset(0, 18),
            Size = UDim2.new(1, 0, 0, 24),
            TextSize = 20,
            FontFace = Fonts.Bold,
            TextColor3 = Theme.Text,
            Parent = holder,
        })
    else
        local keyX = 0
        if style == "Dot" then
            keyX = 18
            pulse = create("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.new(0, 5, 0.5, 0),
                Size = UDim2.fromOffset(8, 8),
                BackgroundColor3 = toneColor(handle.Tone),
                BackgroundTransparency = 0.4,
                BorderSizePixel = 0,
                Parent = holder,
            })
            corner(pulse, UDim.new(1, 0))
            dot = create("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.new(0, 5, 0.5, 0),
                Size = UDim2.fromOffset(8, 8),
                BackgroundColor3 = toneColor(handle.Tone),
                BorderSizePixel = 0,
                Parent = holder,
            })
            corner(dot, UDim.new(1, 0))
            if opts.Pulse ~= false then
                TweenService:Create(pulse, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, -1), {
                    Size = UDim2.fromOffset(20, 20),
                    BackgroundTransparency = 1,
                }):Play()
            else
                pulse.Visible = false
            end
        end
        local rowHeight = style == "Bar" and 18 or height
        keyLabel = label({
            Position = UDim2.fromOffset(keyX, 0),
            Size = UDim2.new(0.55, -keyX, 0, rowHeight),
            TextSize = 14,
            FontFace = Fonts.Regular,
            TextColor3 = Theme.Text,
            TextTransparency = 0.4,
            Parent = holder,
        })
        if style == "Badge" then
            tinted = true
            chip = create("Frame", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, 0, 0.5, 0),
                Size = UDim2.fromOffset(0, 20),
                AutomaticSize = Enum.AutomaticSize.X,
                BackgroundColor3 = toneColor(handle.Tone),
                BackgroundTransparency = 0.86,
                BorderSizePixel = 0,
                Parent = holder,
            })
            corner(chip, UDim.new(1, 0))
            chipStroke = stroke(chip, toneColor(handle.Tone), 0.6)
            padding(chip, 10, 10)
            valueLabel = label({
                Size = UDim2.new(0, 0, 1, 0),
                AutomaticSize = Enum.AutomaticSize.X,
                TextSize = 14,
                TextColor3 = toneColor(handle.Tone),
                TextTruncate = Enum.TextTruncate.None,
                Parent = chip,
            })
        else
            valueLabel = label({
                AnchorPoint = Vector2.new(1, 0),
                Position = UDim2.new(1, 0, 0, 0),
                Size = UDim2.new(0.45, 0, 0, rowHeight),
                TextSize = 14,
                TextColor3 = Theme.Text,
                TextXAlignment = Enum.TextXAlignment.Right,
                Parent = holder,
            })
        end
        if style == "Bar" then
            local track = create("Frame", {
                Position = UDim2.fromOffset(0, 24),
                Size = UDim2.new(1, 0, 0, 5),
                BackgroundColor3 = Theme.Surface3,
                BorderSizePixel = 0,
                ClipsDescendants = true,
                Parent = holder,
            })
            corner(track, UDim.new(1, 0))
            fill = create("Frame", {
                Size = UDim2.new(0, 0, 1, 0),
                BackgroundColor3 = toneColor(handle.Tone),
                BorderSizePixel = 0,
                Parent = track,
            })
            corner(fill, UDim.new(1, 0))
        end
    end

    local lastText = nil
    local function render(animate)
        keyLabel.Text = Library._rich(keyText())
        local value = handle.Value
        local text = value == nil and (opts.Placeholder or "-") or tostring(value)
        if style == "Bar" then
            local current, total = parseFraction(value, handle.Max)
            if current and total then
                handle.Max = total
                text = formatNumber(current) .. " / " .. formatNumber(total)
                local fraction = total > 0 and math.clamp(current / total, 0, 1) or 0
                tween(fill, { Size = UDim2.new(fraction, 0, 1, 0) }, animate and 0.4 or 0, Enum.EasingStyle.Quint)
            elseif type(value) == "number" and value <= 1 then
                text = string.format("%d%%", math.floor(value * 100 + 0.5))
                tween(fill, { Size = UDim2.new(math.clamp(value, 0, 1), 0, 1, 0) }, animate and 0.4 or 0, Enum.EasingStyle.Quint)
            end
        end
        text = Library._rich((opts.Prefix or "") .. text .. (opts.Suffix or ""))
        local changed = lastText ~= nil and text ~= lastText
        lastText = text
        valueLabel.Text = text
        local tone = toneColor(handle.Tone)
        local duration = animate and 0.25 or 0
        -- Color paints the whole value; inline tags still win over it.
        local valueColor = not tinted and Library._color(handle.Color) or Theme.Text
        if not tinted and not (changed and animate and opts.Flash ~= false) then
            tween(valueLabel, { TextColor3 = valueColor }, duration)
        end
        if chip then
            tween(chip, { BackgroundColor3 = tone }, duration)
            tween(chipStroke, { Color = tone }, duration)
            tween(valueLabel, { TextColor3 = tone }, duration)
        end
        if dot then
            tween(dot, { BackgroundColor3 = tone }, duration)
            tween(pulse, { BackgroundColor3 = tone }, 0)
        end
        if fill then
            tween(fill, { BackgroundColor3 = tone }, duration)
        end
        -- A brief accent flash marks a changed value.
        if changed and animate and not tinted and opts.Flash ~= false then
            tween(valueLabel, { TextColor3 = Theme.Accent }, 0.08)
            task.delay(0.1, function()
                if valueLabel.Parent then
                    tween(valueLabel, { TextColor3 = Library._color(handle.Color) or Theme.Text }, 0.45)
                end
            end)
        end
    end

    keyLabel.RichText = true
    valueLabel.RichText = true
    -- Theme tags in the text are baked to colours, so repaint on theme change.
    onTheme(holder, function()
        if lastText ~= nil then
            render(false)
        end
    end)

    function handle:Set(value, max)
        handle.Value = value
        if max ~= nil then
            handle.Max = max
        end
        render(true)
    end
    function handle:Get()
        return handle.Value
    end
    function handle:SetTone(tone)
        handle.Tone = tone
        render(true)
    end
    -- nil goes back to the normal text colour.
    function handle:SetColor(color)
        handle.Color = color
        render(true)
    end
    function handle:SetName(name)
        handle.Name = tostring(name)
        render(false)
    end
    function handle:Text()
        return valueLabel.Text
    end
    -- The value's resting colour, for the copy pinned on the minimized island.
    function handle._shownColor()
        if handle.Color ~= nil then
            return Library._color(handle.Color) or Theme.Text
        end
        if style == "Badge" or style == "Dot" or style == "Bar" then
            return toneColor(handle.Tone)
        end
        return Theme.Text
    end

    handle._listeners = {}
    if type(opts.Update) == "function" then
        local rate = math.max(tonumber(opts.UpdateRate) or 1, 0.05)
        local running = true
        table.insert(handle._listeners, function()
            running = false
        end)
        task.spawn(function()
            while running and frame.Parent do
                local ok, value, extra = isolatedCall(opts.Update)
                if ok then
                    if value ~= nil then
                        handle.Value = value
                    end
                    if type(extra) == "number" then
                        handle.Max = extra
                    elseif type(extra) == "string" or typeof(extra) == "Color3" then
                        handle.Tone = extra
                    end
                    render(true)
                else
                    warn("[FeatherHub] status update error: " .. tostring(value))
                end
                task.wait(rate)
            end
        end)
        function handle:SetUpdateRate(seconds)
            rate = math.max(tonumber(seconds) or rate, 0.05)
        end
    end
    if opts.Pin then
        table.insert(window._pinned, handle)
        table.insert(handle._listeners, function()
            local index = table.find(window._pinned, handle)
            if index then
                table.remove(window._pinned, index)
            end
        end)
    end

    render(false)
    return finishElement(self, opts, handle, frame, "Status")
end

function Tab:Statuses(entries, shared)
    local handles = {}
    for index, entry in ipairs(entries or {}) do
        local entryOpts = type(entry) == "table" and table.clone(entry) or { Name = tostring(entry) }
        for key, value in pairs(shared or {}) do
            if entryOpts[key] == nil then
                entryOpts[key] = value
            end
        end
        local handle = self:Status(entryOpts)
        handles[entryOpts.Name or entryOpts.Title or index] = handle
    end
    return handles
end

-- Status list: a read-only block of rows that grows up to MaxRows, then
-- scrolls inside itself. Rows are reused between refreshes so nothing flickers.
function Tab:StatusList(opts)
    opts = normalize(opts, { Title = "Name" })
    local compact = metricsOf(self).Compact
    local window = self.Window
    local maxRows = math.max(math.floor(tonumber(opts.MaxRows) or 5), 1)
    local frame = card(self, "Frame", 0, opts)
    frame.AutomaticSize = Enum.AutomaticSize.Y
    if compact then
        padding(frame, 14, 14, 6, 8)
    else
        padding(frame, 14, 14, 11, 12)
    end
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 4),
        Parent = frame,
    })
    local heading = label({
        Size = UDim2.new(1, 0, 0, 16),
        Text = string.upper(tostring(opts.Name or "")),
        TextSize = 12,
        TextColor3 = Theme.Muted,
        Visible = tostring(opts.Name or "") ~= "",
        LayoutOrder = 1,
        Parent = frame,
    })
    local scroller = create("ScrollingFrame", {
        Size = UDim2.new(1, 0, 0, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = Theme.Accent,
        ScrollBarImageTransparency = 0.4,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        CanvasSize = UDim2.new(),
        ScrollingEnabled = false,
        LayoutOrder = 2,
        Parent = frame,
    })
    scroller:SetAttribute("NoDrag", true)
    local content = create("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Parent = scroller,
    })
    local contentPadding = padding(content, 0, 0, 0, 0)
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 2),
        Parent = content,
    })
    local empty = label({
        Size = UDim2.new(1, 0, 0, 24),
        AutomaticSize = Enum.AutomaticSize.Y,
        Text = tostring(opts.EmptyText or "Nothing yet"),
        TextSize = 13,
        LineHeight = 1.1,
        FontFace = Fonts.Regular,
        TextColor3 = Theme.Muted,
        TextWrapped = true,
        TextTruncate = Enum.TextTruncate.None,
        LayoutOrder = 0,
        Parent = content,
    })

    local rowObjects, rows, signature, raw = {}, {}, nil, {}
    local handle = { _listeners = {} }

    -- Fits the list to its first MaxRows rows, measured, so wrapped rows count
    -- at their real height. Past MaxRows the list scrolls.
    local function fit()
        if handle._destroyed then
            return
        end
        local scale = window.Scale.Scale
        local count = #rows
        local height = 0
        if count == 0 then
            height = empty.AbsoluteSize.Y / scale
        else
            local shown = math.min(count, maxRows)
            for index = 1, shown do
                height += rowObjects[index].Frame.AbsoluteSize.Y / scale
            end
            height += (shown - 1) * 2
        end
        height = math.ceil(height)
        local scrolling = count > maxRows
        scroller.ScrollingEnabled = scrolling
        contentPadding.PaddingRight = UDim.new(0, scrolling and 8 or 0)
        if scroller.Size.Y.Offset ~= height then
            scroller.Size = UDim2.new(1, 0, 0, height)
        end
        local maxScroll = math.max(scroller.AbsoluteCanvasSize.Y - scroller.AbsoluteWindowSize.Y, 0) / scale
        if scroller.CanvasPosition.Y > maxScroll then
            scroller.CanvasPosition = Vector2.new(0, maxScroll)
        end
    end

    local function fitText(row)
        if row.Value.Visible then
            row.Text.Size = UDim2.new(1, -(math.ceil(row.Value.AbsoluteSize.X / window.Scale.Scale) + 12), 0, 24)
        else
            row.Text.Size = UDim2.new(1, 0, 0, 24)
        end
    end

    local function newRow(order)
        local holder = create("Frame", {
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            LayoutOrder = order,
            Parent = content,
        })
        local row = {
            Frame = holder,
            Text = label({
                Size = UDim2.new(1, 0, 0, 24),
                AutomaticSize = Enum.AutomaticSize.Y,
                Text = "",
                TextSize = 13,
                LineHeight = 1.1,
                FontFace = Fonts.Regular,
                TextColor3 = Theme.Muted,
                TextWrapped = true,
                TextTruncate = Enum.TextTruncate.None,
                RichText = true,
                Parent = holder,
            }),
            Value = label({
                AnchorPoint = Vector2.new(1, 0),
                Position = UDim2.new(1, 0, 0, 0),
                Size = UDim2.new(0, 0, 0, 24),
                AutomaticSize = Enum.AutomaticSize.X,
                Text = "",
                TextSize = 12,
                FontFace = Fonts.Medium,
                TextColor3 = Theme.Text,
                RichText = true,
                TextXAlignment = Enum.TextXAlignment.Right,
                TextTruncate = Enum.TextTruncate.None,
                Visible = false,
                Parent = holder,
            }),
        }
        row.Connections = {
            holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit),
            row.Value:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
                fitText(row)
            end),
        }
        return row
    end

    local function normalizeRow(entry)
        if type(entry) == "table" then
            local text = entry.Text or entry.Name or entry[1]
            local tone = entry.Tone or entry.Color
            return {
                Text = tostring(text == nil and "" or text),
                Value = entry.Value ~= nil and tostring(entry.Value) or nil,
                Tone = (type(tone) == "string" or typeof(tone) == "Color3") and tone or nil,
            }
        end
        return { Text = tostring(entry) }
    end

    local function rowKey(entry)
        return entry.Text .. "\0" .. (entry.Value or "\1") .. "\0" .. tostring(entry.Tone or "")
    end

    -- Tone tints the value, or the text when there is no value.
    local function paint(row, entry)
        local key = rowKey(entry)
        if row.Key == key then
            return
        end
        row.Key = key
        row.Text.Text = Library._rich(entry.Text)
        local tone = entry.Tone and Library._color(entry.Tone) or nil
        if entry.Value then
            row.Value.Text = Library._rich(entry.Value)
            row.Value.Visible = true
            tween(row.Value, { TextColor3 = tone or Theme.Text }, 0)
            tween(row.Text, { TextColor3 = Theme.Muted }, 0)
        else
            row.Value.Visible = false
            tween(row.Text, { TextColor3 = tone or Theme.Muted }, 0)
        end
        fitText(row)
    end

    local function dropRow(row)
        for _, connection in ipairs(row.Connections) do
            connection:Disconnect()
        end
        row.Frame:Destroy()
    end

    function handle:Set(list)
        if type(list) ~= "table" or handle._destroyed then
            return
        end
        local nextRows, keys = {}, {}
        raw = {}
        for index, entry in ipairs(list) do
            raw[index] = type(entry) == "table" and table.clone(entry) or entry
            local row = normalizeRow(entry)
            nextRows[index] = row
            keys[index] = rowKey(row)
        end
        local nextSignature = table.concat(keys, "\2") .. "#" .. #nextRows
        if nextSignature == signature then
            return
        end
        signature = nextSignature
        rows = nextRows
        for index, entry in ipairs(rows) do
            local row = rowObjects[index]
            if not row then
                row = newRow(index)
                rowObjects[index] = row
            end
            paint(row, entry)
        end
        for index = #rowObjects, #rows + 1, -1 do
            dropRow(rowObjects[index])
            rowObjects[index] = nil
        end
        empty.Visible = #rows == 0
        fit()
    end
    function handle:Get()
        local copy = {}
        for index, entry in ipairs(raw) do
            copy[index] = type(entry) == "table" and table.clone(entry) or entry
        end
        return copy
    end
    function handle:Clear()
        handle:Set({})
    end
    function handle:SetName(text)
        text = tostring(text or "")
        heading.Text = string.upper(text)
        heading.Visible = text ~= ""
        handle._searchName = text
        handle._searchKey = string.lower(text)
    end
    local rate = math.max(tonumber(opts.UpdateRate) or 1, 0.05)
    function handle:SetUpdateRate(seconds)
        rate = math.max(tonumber(seconds) or rate, 0.05)
    end

    -- Theme tags are baked into the text, so a theme change repaints the rows.
    onTheme(content, function()
        for index, row in ipairs(rowObjects) do
            if rows[index] then
                row.Key = nil
                paint(row, rows[index])
            end
        end
    end)

    local emptyConnection = empty:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
    table.insert(handle._listeners, function()
        handle._destroyed = true
        emptyConnection:Disconnect()
        for _, row in ipairs(rowObjects) do
            for _, connection in ipairs(row.Connections) do
                connection:Disconnect()
            end
        end
    end)

    -- Refreshes only while someone can see it: window open and not minimized,
    -- its tab and sub tab showing, and neither it nor its groupbox hidden.
    local function onScreen()
        if window._destroyed or not window.Open or window.Minimized or not handle._userVisible then
            return false
        end
        local page = self
        if page._groupbox then
            if page._userVisible == false then
                return false
            end
            page = page.Parent
        end
        if page._isSubTab then
            if page.Parent.CurrentSubTab ~= page then
                return false
            end
            page = page.Parent
        end
        return window.CurrentTab == page
    end

    if type(opts.Update) == "function" then
        local alive = true
        table.insert(handle._listeners, function()
            alive = false
        end)
        task.defer(function()
            local first = true
            while alive and frame.Parent do
                if first or onScreen() then
                    first = false
                    local ok, result = isolatedCall(opts.Update)
                    if ok then
                        if result ~= nil then
                            handle:Set(result)
                        end
                    else
                        warn("[FeatherHub] status list update error: " .. tostring(result))
                    end
                end
                task.wait(rate)
            end
        end)
    end

    handle:Set(opts.Rows or {})
    return finishElement(self, opts, handle, frame, "StatusList")
end

Tab.CreateStatus = Tab.Status
Tab.AddStatus = Tab.Status
Tab.CreateStatuses = Tab.Statuses
Tab.CreateStatusList = Tab.StatusList
Tab.AddStatusList = Tab.StatusList

-- Image: a media card showing a picture from the same sources as window
-- backgrounds, plus "Avatar" for the player's headshot.

function Tab:_mediaCard(opts, defaultHeight)
    opts = normalize(opts, { Title = "Name", Description = "Desc" })
    local metrics = metricsOf(self)
    local compact = metrics.Compact
    local mediaHeight = math.clamp(tonumber(opts.Height) or defaultHeight, 40, 600)
    local inset = compact and 14 or 8
    local hasHead = type(opts.Name) == "string" and opts.Name ~= ""
    local titleTop = compact and 4 or 10
    local mediaTop = hasHead and (titleTop + (opts.Desc and 38 or 22)) or (compact and 4 or inset)
    local height = mediaTop + mediaHeight + (compact and 6 or inset)
    local frame, frameStroke = card(self, "Frame", height, opts)
    hoverStroke(frame, frameStroke)
    local title, descLabel
    if hasHead then
        title = label({
            Position = UDim2.fromOffset(14, titleTop),
            Size = UDim2.new(1, -28, 0, metrics.TitleHeight),
            Text = opts.Name,
            TextSize = metrics.TextSize,
            Parent = frame,
        })
        if opts.Desc then
            descLabel = label({
                Position = UDim2.fromOffset(14, titleTop + metrics.TitleHeight + 1),
                Size = UDim2.new(1, -28, 0, metrics.DescLine),
                Text = opts.Desc,
                TextSize = metrics.DescSize,
                FontFace = Fonts.Regular,
                TextColor3 = Theme.Muted,
                Parent = frame,
            })
        end
    end
    local media = create("Frame", {
        Position = UDim2.fromOffset(inset, mediaTop),
        Size = UDim2.new(1, -inset * 2, 0, mediaHeight),
        BackgroundColor3 = Theme.Surface3,
        BackgroundTransparency = 0.5,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Parent = frame,
    })
    corner(media, UDim.new(0, 6))
    stroke(media, Theme.Stroke)
    local placeholder = create("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(22, 22),
        BackgroundTransparency = 1,
        ImageColor3 = Theme.Muted,
        ImageTransparency = 0.3,
        ScaleType = Enum.ScaleType.Fit,
        Parent = media,
    })
    -- A caption over the bottom of the picture, on a dark fade.
    local captionHolder = create("Frame", {
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.fromScale(0, 1),
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundColor3 = Color3.new(0, 0, 0),
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 3,
        Parent = media,
    })
    create("UIGradient", {
        Rotation = 90,
        Transparency = NumberSequence.new(1, 0),
        Parent = captionHolder,
    })
    local caption = label({
        Position = UDim2.fromOffset(10, 8),
        Size = UDim2.new(1, -20, 1, -10),
        TextSize = 12,
        TextColor3 = Color3.new(1, 1, 1),
        ZIndex = 4,
        Parent = captionHolder,
    })
    local function setCaption(text)
        text = text ~= nil and tostring(text) or ""
        caption.Text = text
        captionHolder.Visible = text ~= ""
    end
    setCaption(opts.Caption)
    return opts, {
        Frame = frame,
        Stroke = frameStroke,
        Media = media,
        Placeholder = placeholder,
        Title = title,
        Desc = descLabel,
        SetCaption = setCaption,
    }
end

function Tab:Image(opts)
    local parts
    opts, parts = self:_mediaCard(opts, 160)
    local window = self.Window
    local media = parts.Media
    applyIcon(parts.Placeholder, "image")
    -- Enum lookups throw on unknown names.
    local function scaleType(name, fallback)
        local ok, value = pcall(function()
            return Enum.ScaleType[tostring(name)]
        end)
        return ok and value or fallback
    end
    local image = create("ImageLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        ImageTransparency = 1,
        ScaleType = scaleType(opts.ScaleType or "Crop", Enum.ScaleType.Crop),
        ZIndex = 2,
        Parent = media,
    })
    corner(image, UDim.new(0, 6))
    if opts.Color then
        image.ImageColor3 = opts.Color
    end

    local handle = { Value = nil }
    local generation = 0

    -- Yields while a web image downloads. Returns ok, err like SetBackground.
    function handle:SetImage(source)
        generation += 1
        local current = generation
        handle.Value = source
        if source == nil or source == "" or source == "None" then
            tween(image, { ImageTransparency = 1 }, 0.2)
            tween(parts.Placeholder, { ImageTransparency = 0.3 }, 0.2)
            return true
        end
        local asset, err
        if type(source) == "number" then
            asset = "rbxassetid://" .. math.floor(source)
        elseif type(source) == "string" and ({ avatar = true, headshot = true })[source:lower()] then
            asset = "rbxthumb://type=AvatarHeadShot&id=" .. LocalPlayer.UserId .. "&w=420&h=420"
        else
            local ok, result, message = pcall(window._resolveBackground, window, tostring(source))
            if ok then
                asset, err = result, message
            else
                err = tostring(result)
            end
        end
        if generation ~= current then
            return false, "replaced by a newer image"
        end
        if not asset then
            warn("[FeatherHub] image: " .. tostring(err))
            return false, err
        end
        image.ImageTransparency = 1
        image.Image = asset
        -- Fade in once it has loaded, or after a few seconds regardless.
        task.spawn(function()
            local waited = 0
            while not image.IsLoaded and waited < 4 and generation == current and image.Parent do
                waited += task.wait(0.05)
            end
            if generation == current and image.Parent then
                tween(image, { ImageTransparency = 0 }, 0.35)
                tween(parts.Placeholder, { ImageTransparency = 1 }, 0.2)
            end
        end)
        return true
    end
    handle.Set = handle.SetImage

    function handle:Get()
        return handle.Value
    end

    function handle:SetCaption(text)
        parts.SetCaption(text)
    end

    function handle:SetScaleType(name)
        image.ScaleType = scaleType(name, image.ScaleType)
    end

    function handle:SetColor(color)
        image.ImageColor3 = typeof(color) == "Color3" and color or Color3.new(1, 1, 1)
    end

    function handle:SetTitle(text)
        if parts.Title then
            parts.Title.Text = tostring(text)
        end
    end

    if opts.Image ~= nil then
        task.spawn(handle.SetImage, handle, opts.Image)
    end
    return finishElement(self, opts, handle, parts.Frame, "Image")
end

-- Table: rows under a header, sortable by clicking a column. Rank = true adds
-- a # column with medals for the top three, for leaderboards.

function Tab:Table(opts)
    opts = normalize(opts, { Title = "Name", Description = "Desc", Data = "Rows", OnRowClick = "Callback" })
    local window = self.Window
    local metrics = metricsOf(self)
    local compact = metrics.Compact
    local rowHeight = tonumber(opts.RowHeight) or (TOUCH and 32 or 26)
    local maxRows = math.max(math.floor(tonumber(opts.MaxRows) or 8), 1)
    local headerHeight = TOUCH and 28 or 24
    local textSize = compact and 12 or 13
    local inset = compact and 14 or 8
    local hasHead = type(opts.Name) == "string" and opts.Name ~= ""
    local titleTop = compact and 4 or 10
    local searchable = opts.Search ~= false
    local searchHeight = TOUCH and 30 or 26
    local searchTop = hasHead and (titleTop + (opts.Desc and 38 or 22)) or (compact and 4 or inset)
    local gridTop = searchTop + (searchable and searchHeight + 6 or 0)
    local bottom = compact and 6 or inset
    -- Editable: typed columns get editors in their cells, an Add row button
    -- sits under the grid and a remove column ends each row.
    local editable = opts.Editable == true
    if not editable and type(opts.Columns) == "table" then
        for _, column in ipairs(opts.Columns) do
            if type(column) == "table" and column.Type ~= nil then
                editable = true
                break
            end
        end
    end
    local canAdd = editable and opts.AllowAdd ~= false
    local canRemove = editable and opts.AllowRemove ~= false
    local addHeight = canAdd and (TOUCH and 30 or 26) + 6 or 0

    local frame, frameStroke = card(self, "Frame", gridTop + headerHeight + rowHeight + addHeight + bottom, opts)
    hoverStroke(frame, frameStroke)
    local title
    if hasHead then
        title = label({
            Position = UDim2.fromOffset(14, titleTop),
            Size = UDim2.new(1, -28, 0, metrics.TitleHeight),
            Text = opts.Name,
            TextSize = metrics.TextSize,
            Parent = frame,
        })
        if opts.Desc then
            label({
                Position = UDim2.fromOffset(14, titleTop + metrics.TitleHeight + 1),
                Size = UDim2.new(1, -28, 0, metrics.DescLine),
                Text = opts.Desc,
                TextSize = metrics.DescSize,
                FontFace = Fonts.Regular,
                TextColor3 = Theme.Muted,
                Parent = frame,
            })
        end
    end
    -- Search: filters rows by any cell's text as you type. A count of what
    -- matches shows on the right while it filters.
    local query = ""
    local searchBox, searchCount
    if searchable then
        local holder = create("Frame", {
            Position = UDim2.fromOffset(inset, searchTop),
            Size = UDim2.new(1, -inset * 2, 0, searchHeight),
            BackgroundColor3 = Theme.Surface,
            BorderSizePixel = 0,
            Parent = frame,
        })
        holder:SetAttribute("NoDrag", true)
        corner(holder, UDim.new(0, 6))
        local searchStroke = stroke(holder)
        local iconHolder, searchIcon = glowIcon(holder, "search", Theme.Muted, UDim2.new(0, 9, 0.5, 0))
        iconHolder.Size = UDim2.fromOffset(13, 13)
        searchCount = label({
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -9, 0, 0),
            Size = UDim2.new(0, 0, 1, 0),
            AutomaticSize = Enum.AutomaticSize.X,
            Text = "",
            TextSize = 12,
            FontFace = Fonts.Regular,
            TextColor3 = Theme.Muted,
            TextTruncate = Enum.TextTruncate.None,
            Visible = false,
            Parent = holder,
        })
        searchBox = create("TextBox", {
            Position = UDim2.fromOffset(29, 0),
            Size = UDim2.new(1, -90, 1, 0),
            BackgroundTransparency = 1,
            Text = "",
            PlaceholderText = opts.SearchPlaceholder or "Search",
            PlaceholderColor3 = Theme.Muted,
            TextColor3 = Theme.Text,
            TextSize = 12,
            FontFace = Fonts.Regular,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            ClearTextOnFocus = false,
            Parent = holder,
        })
        searchBox.Focused:Connect(function()
            tween(searchStroke, { Color = Theme.StrokeHover }, 0.15)
            tween(searchIcon, { ImageColor3 = Theme.Accent }, 0.15)
        end)
        searchBox.FocusLost:Connect(function()
            tween(searchStroke, { Color = Theme.Stroke }, 0.2)
            tween(searchIcon, { ImageColor3 = Theme.Muted }, 0.2)
        end)
    end

    local grid = create("Frame", {
        Position = UDim2.fromOffset(inset, gridTop),
        Size = UDim2.new(1, -inset * 2, 0, headerHeight + rowHeight),
        BackgroundColor3 = Theme.Surface,
        BackgroundTransparency = 0.2,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Parent = frame,
    })
    corner(grid, UDim.new(0, 6))
    stroke(grid, Theme.Stroke)
    local header = create("Frame", {
        Size = UDim2.new(1, 0, 0, headerHeight),
        BackgroundColor3 = Theme.Surface3,
        BackgroundTransparency = 0.45,
        BorderSizePixel = 0,
        Parent = grid,
    })
    create("Frame", {
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.fromScale(0, 1),
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = Theme.Stroke,
        BorderSizePixel = 0,
        Parent = header,
    })
    local body = create("ScrollingFrame", {
        Position = UDim2.fromOffset(0, headerHeight),
        Size = UDim2.new(1, 0, 1, -headerHeight),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = Theme.Accent,
        ScrollBarImageTransparency = 0.4,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        CanvasSize = UDim2.new(),
        Parent = grid,
    })
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Parent = body,
    })
    local empty = label({
        Position = UDim2.fromOffset(0, headerHeight),
        Size = UDim2.new(1, 0, 0, rowHeight),
        Text = opts.EmptyText or "Nothing here yet",
        TextSize = 12,
        FontFace = Fonts.Regular,
        TextColor3 = Theme.Muted,
        TextXAlignment = Enum.TextXAlignment.Center,
        Parent = grid,
    })
    local addButton
    if canAdd then
        addButton = create("TextButton", {
            AnchorPoint = Vector2.new(0, 1),
            Position = UDim2.new(0, inset, 1, -bottom),
            Size = UDim2.new(1, -inset * 2, 0, addHeight - 6),
            BackgroundColor3 = Theme.Surface,
            BorderSizePixel = 0,
            AutoButtonColor = false,
            Text = "",
            Parent = frame,
        })
        addButton:SetAttribute("NoDrag", true)
        corner(addButton, UDim.new(0, 6))
        local addStroke = stroke(addButton)
        local addLabel = label({
            Size = UDim2.fromScale(1, 1),
            Text = "+  " .. tostring(opts.AddText or "Add row"),
            TextSize = 12,
            TextColor3 = Theme.Muted,
            TextXAlignment = Enum.TextXAlignment.Center,
            Parent = addButton,
        })
        addButton.MouseEnter:Connect(function()
            tween(addLabel, { TextColor3 = Theme.Text }, 0.12)
            tween(addStroke, { Color = Theme.StrokeHover }, 0.12)
        end)
        addButton.MouseLeave:Connect(function()
            tween(addLabel, { TextColor3 = Theme.Muted }, 0.2)
            tween(addStroke, { Color = Theme.Stroke }, 0.2)
        end)
    end

    local handle = { Rows = {} }
    local shownCount = nil
    local columns, headerCells = {}, {}
    local pool = {}
    local sortKey, sortDescending = nil, false
    local shownHeight = nil
    local MEDALS = {
        Color3.fromRGB(245, 200, 90),
        Color3.fromRGB(200, 206, 218),
        Color3.fromRGB(214, 146, 96),
    }

    local function alignment(column)
        local align = type(column.Align) == "string" and column.Align:lower() or nil
        if align == "right" then
            return Enum.TextXAlignment.Right
        elseif align == "center" or align == "centre" then
            return Enum.TextXAlignment.Center
        end
        return Enum.TextXAlignment.Left
    end

    -- Widths: a number above 1 is pixels, up to 1 is a share of what the pixel
    -- columns leave, and the rest split whatever share is left.
    local function layoutColumns()
        local pixels, shares, autos = 0, 0, 0
        for _, column in ipairs(columns) do
            local width = tonumber(column.Width)
            if width and width > 1 then
                pixels += width
            elseif width and width > 0 then
                shares += width
            else
                autos += 1
            end
        end
        local left = math.max(1 - shares, 0)
        for _, column in ipairs(columns) do
            local width = tonumber(column.Width)
            local share
            if width and width > 1 then
                column.UDim = UDim.new(0, width)
            else
                share = (width and width > 0) and width or (autos > 0 and left / autos or 0)
                column.UDim = UDim.new(share, -pixels * share)
            end
        end
    end

    local function columnValue(row, column)
        if column.Rank or column.Remove then
            return nil
        end
        if row[1] ~= nil or column.Key == nil then
            return row[column.Index]
        end
        return row[column.Key]
    end

    local function display(value, column, row)
        if type(column.Format) == "function" then
            local ok, text = pcall(column.Format, value, row)
            if ok and text ~= nil then
                return tostring(text)
            end
        end
        if type(value) == "number" then
            local whole = value == math.floor(value)
            local text = whole and string.format("%d", value) or string.format("%.2f", value)
            -- Thousands separators on the whole part.
            local sign, int, rest = text:match("^(%-?)(%d+)(.*)$")
            if int then
                int = int:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
                return sign .. int .. rest
            end
            return text
        end
        if value == nil then
            return ""
        end
        return tostring(value)
    end

    local function paintHeader()
        for _, cell in ipairs(headerCells) do
            local column = cell.Column
            local active = sortKey ~= nil and sortKey == column
            tween(cell.Label, { TextColor3 = active and Theme.Text or Theme.Muted }, 0.15)
            cell.Arrow.Visible = active
            if active then
                tween(cell.Arrow, { Rotation = sortDescending and 0 or 180 }, 0.2, Enum.EasingStyle.Quint)
            end
        end
    end

    local function sortedRows()
        local list = {}
        for index, row in ipairs(handle.Rows) do
            list[index] = { Row = row, Index = index }
        end
        if sortKey then
            local column = sortKey
            table.sort(list, function(a, b)
                local x, y = columnValue(a.Row, column), columnValue(b.Row, column)
                local nx, ny = tonumber(x), tonumber(y)
                if nx and ny then
                    if nx ~= ny then
                        if sortDescending then
                            return nx > ny
                        end
                        return nx < ny
                    end
                elseif x ~= nil and y ~= nil then
                    local sx, sy = string.lower(tostring(x)), string.lower(tostring(y))
                    if sx ~= sy then
                        if sortDescending then
                            return sx > sy
                        end
                        return sx < sy
                    end
                elseif x ~= y then
                    -- Empty cells sink to the bottom either way.
                    return x ~= nil
                end
                return a.Index < b.Index
            end)
        end
        -- Ranks come from the full order, so filtering never renumbers them.
        for position, item in ipairs(list) do
            item.Rank = position
        end
        if query == "" then
            return list
        end
        local shown = {}
        for _, item in ipairs(list) do
            for _, column in ipairs(columns) do
                if not column.Rank and not column.Remove then
                    local text = display(columnValue(item.Row, column), column, item.Row)
                    text = string.lower((string.gsub(text, "<[^>]->", "")))
                    if string.find(text, query, 1, true) then
                        table.insert(shown, item)
                        break
                    end
                end
            end
        end
        return shown
    end

    local function setCell(row, column, value)
        if row[1] ~= nil or column.Key == nil then
            row[column.Index] = value
        else
            row[column.Key] = value
        end
    end

    local function columnKind(column)
        local kind = string.lower(tostring(column.Type or ""))
        if kind == "boolean" or kind == "bool" or kind == "switch" then
            return "toggle"
        elseif kind == "select" or kind == "option" then
            return "dropdown"
        end
        return kind
    end

    -- One option list per table, opened under a dropdown cell.
    local picker, pickerList, pickerAnchor, pickerSearch, pickerSearchHolder, pickerEmpty
    -- The option list is virtual like the dropdown's: a small pool of
    -- buttons is rebound to whichever options are in view.
    local pickerPool, pickerShown, pickerFit, pickerPick, pickerRender = {}, {}, nil, nil, nil
    local function closePicker()
        if picker then
            picker.Visible = false
            if pickerSearch:IsFocused() then
                pickerSearch:ReleaseFocus()
            end
        end
        pickerAnchor = nil
        if window._closePopup == closePicker then
            window._closePopup = nil
        end
    end
    local function placePicker()
        if not picker or not picker.Visible or not pickerAnchor then
            return
        end
        if not pickerAnchor.Parent or not pickerAnchor:IsDescendantOf(frame) then
            closePicker()
            return
        end
        local host = picker.Parent
        local scale = math.max(window.Scale.Scale, 0.01)
        local position = (pickerAnchor.AbsolutePosition - host.AbsolutePosition) / scale
        local size = pickerAnchor.AbsoluteSize / scale
        local hostSize = host.AbsoluteSize / scale
        local width, height = picker.Size.X.Offset, picker.Size.Y.Offset
        local y = position.Y + size.Y + 4
        if y + height > hostSize.Y - 8 and position.Y - 4 - height >= 8 then
            y = position.Y - 4 - height
        end
        picker.Position = UDim2.fromOffset(math.clamp(position.X, 8, math.max(hostSize.X - width - 8, 8)), y)
    end
    local function openPicker(anchor, row, column)
        if window._closePopup and window._closePopup ~= closePicker then
            window._closePopup()
        end
        if not picker then
            picker = create("Frame", {
                BackgroundColor3 = Theme.Surface2,
                BorderSizePixel = 0,
                ZIndex = 45,
                Visible = false,
            })
            picker:SetAttribute("NoDrag", true)
            corner(picker, UDim.new(0, 6))
            stroke(picker, Theme.Stroke)
            -- Search row, shown for Searchable columns.
            pickerSearchHolder = create("Frame", {
                Position = UDim2.fromOffset(4, 4),
                Size = UDim2.new(1, -8, 0, TOUCH and 28 or 24),
                BackgroundColor3 = Theme.Surface,
                BorderSizePixel = 0,
                ZIndex = 46,
                Visible = false,
                Parent = picker,
            })
            corner(pickerSearchHolder, UDim.new(0, 4))
            local searchStroke = stroke(pickerSearchHolder)
            local searchIconHolder, searchIcon = glowIcon(pickerSearchHolder, "search", Theme.Muted, UDim2.new(0, 8, 0.5, 0))
            searchIconHolder.Size = UDim2.fromOffset(12, 12)
            searchIconHolder.ZIndex = 47
            pickerSearch = create("TextBox", {
                Position = UDim2.fromOffset(26, 0),
                Size = UDim2.new(1, -32, 1, 0),
                BackgroundTransparency = 1,
                Text = "",
                PlaceholderText = "Search",
                PlaceholderColor3 = Theme.Muted,
                TextColor3 = Theme.Text,
                TextSize = 12,
                FontFace = Fonts.Regular,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                ClearTextOnFocus = false,
                ZIndex = 47,
                Parent = pickerSearchHolder,
            })
            pickerSearch.Focused:Connect(function()
                tween(searchStroke, { Color = Theme.StrokeHover }, 0.15)
                tween(searchIcon, { ImageColor3 = Theme.Accent }, 0.15)
            end)
            pickerSearch.FocusLost:Connect(function(enterPressed)
                tween(searchStroke, { Color = Theme.Stroke }, 0.2)
                tween(searchIcon, { ImageColor3 = Theme.Muted }, 0.2)
                -- Enter picks the first match.
                if enterPressed and picker.Visible and pickerPick and pickerShown[1] ~= nil then
                    pickerPick(pickerShown[1])
                end
            end)
            pickerSearch:GetPropertyChangedSignal("Text"):Connect(function()
                if pickerFit then
                    pickerFit()
                end
            end)
            pickerEmpty = label({
                Size = UDim2.new(1, 0, 0, TOUCH and 28 or 24),
                Text = "No matches",
                TextSize = 12,
                FontFace = Fonts.Regular,
                TextColor3 = Theme.Muted,
                TextXAlignment = Enum.TextXAlignment.Center,
                ZIndex = 47,
                Visible = false,
                Parent = picker,
            })
            pickerList = create("ScrollingFrame", {
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                ScrollBarThickness = 2,
                ScrollBarImageColor3 = Theme.Accent,
                ScrollingDirection = Enum.ScrollingDirection.Y,
                CanvasSize = UDim2.new(),
                ZIndex = 45,
                Parent = picker,
            })
            padding(pickerList, 4, 4, 4, 4)
            pickerList:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
                if pickerRender and picker.Visible then
                    pickerRender()
                end
            end)
            window:_listen("Began", function(input)
                if not picker.Visible then
                    return
                end
                if input.KeyCode == Enum.KeyCode.Escape then
                    closePicker()
                elseif isPress(input) and not pointInside(pointerPosition(), picker) then
                    closePicker()
                end
            end, handle)
            window:_listen("Render", placePicker, handle)
        end
        pickerPick = function(option)
            closePicker()
            if columnValue(row, column) ~= option then
                setCell(row, column, option)
                handle:_edited()
            end
        end
        local options = column.Options
        if type(options) == "function" then
            local ok, result = pcall(options, row)
            options = ok and result or nil
        end
        options = type(options) == "table" and options or {}
        local current = columnValue(row, column)
        local itemHeight = TOUCH and 28 or 24
        local step = itemHeight + 2
        local keys = {}
        -- Searchable = true always shows the search row; SearchAfter = n shows
        -- it once there are more than n options.
        local searchable = column.Searchable == true
            or (column.Searchable ~= false and tonumber(column.SearchAfter) ~= nil and #options > tonumber(column.SearchAfter))
        local searchHeight = searchable and (TOUCH and 28 or 24) + 4 or 0
        pickerSearchHolder.Visible = searchable
        pickerSearch.Text = ""
        pickerSearch.PlaceholderText = column.SearchPlaceholder or (#options > 6 and ("Search " .. #options .. " options") or "Search")
        local scale = math.max(window.Scale.Scale, 0.01)
        local width = math.max(anchor.AbsoluteSize.X / scale, searchable and 160 or 120)
        local maxShown = math.max(math.floor(tonumber(column.MaxRows) or 6), 1)

        local function poolEntry()
            local entry = {}
            local button = create("TextButton", {
                Size = UDim2.new(1, 0, 0, itemHeight),
                BackgroundColor3 = Theme.Surface3,
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                AutoButtonColor = false,
                Text = "",
                ZIndex = 46,
                Visible = false,
                Parent = pickerList,
            })
            corner(button, UDim.new(0, 4))
            entry.Button = button
            entry.Label = label({
                Position = UDim2.fromOffset(8, 0),
                Size = UDim2.new(1, -16, 1, 0),
                TextSize = 12,
                FontFace = Fonts.Regular,
                ZIndex = 47,
                Parent = button,
            })
            button.MouseEnter:Connect(function()
                tween(button, { BackgroundTransparency = 0.25 }, 0.1)
            end)
            button.MouseLeave:Connect(function()
                tween(button, { BackgroundTransparency = entry.Selected and 0.4 or 1 }, 0.2)
            end)
            button.MouseButton1Click:Connect(function()
                if entry.Option ~= nil and pickerPick then
                    pickerPick(entry.Option)
                end
            end)
            return entry
        end

        pickerRender = function()
            -- CanvasPosition is in screen pixels; undo any UIScale first.
            local logical = pickerList.CanvasSize.Y.Offset
            local scale = logical > 0 and pickerList.AbsoluteCanvasSize.Y / logical or 1
            -- Indices keep a stable slot (index mod count) so scrolling only
            -- rebinds rows at the edges rather than every row each step.
            local first = math.max(math.floor(pickerList.CanvasPosition.Y / scale / step), 1)
            local count = maxShown + 3
            for slot = 1, math.max(count, #pickerPool) do
                local index = slot <= count and first + (slot - first) % count or 0
                local option = slot <= count and pickerShown[index] or nil
                local entry = pickerPool[slot]
                if option == nil then
                    if entry then
                        entry.Button.Visible = false
                        entry.Option = nil
                    end
                else
                    if not entry then
                        entry = poolEntry()
                        pickerPool[slot] = entry
                    end
                    entry.Button.Position = UDim2.fromOffset(0, (index - 1) * step)
                    if entry.Option ~= option then
                        local selected = option == current
                        entry.Option = option
                        entry.Selected = selected
                        entry.Label.Text = tostring(option)
                        entry.Label.TextColor3 = selected and Theme.Accent or Theme.Text
                        entry.Button.BackgroundTransparency = selected and 0.4 or 1
                    end
                    entry.Button.Visible = true
                end
            end
        end

        pickerFit = function()
            local query = string.lower(trim(pickerSearch.Text))
            if query == "" then
                pickerShown = options
            else
                pickerShown = {}
                for _, option in ipairs(options) do
                    local key = keys[option]
                    if key == nil then
                        key = string.lower(tostring(option))
                        keys[option] = key
                    end
                    if string.find(key, query, 1, true) then
                        table.insert(pickerShown, option)
                    end
                end
            end
            local count = #pickerShown
            pickerEmpty.Visible = count == 0
            pickerEmpty.Position = UDim2.fromOffset(0, searchHeight + 4)
            pickerList.Position = UDim2.fromOffset(0, searchHeight)
            pickerList.Size = UDim2.new(1, 0, 1, -searchHeight)
            pickerList.CanvasSize = UDim2.fromOffset(0, math.max(count * step - 2, 0) + 8)
            pickerList.CanvasPosition = Vector2.zero
            picker.Size = UDim2.fromOffset(width, searchHeight + math.clamp(count, 1, maxShown) * step + 6)
            for _, entry in ipairs(pickerPool) do
                entry.Option = nil
            end
            pickerRender()
        end
        pickerFit()
        picker.Parent = window:_popupHost(frame)
        pickerAnchor = anchor
        picker.Visible = true
        window._closePopup = closePicker
        placePicker()
        if searchable and not TOUCH then
            task.defer(function()
                if picker.Visible and pickerAnchor == anchor then
                    pickerSearch:CaptureFocus()
                end
            end)
        end
    end

    local function editorBox(cell)
        local box = create("Frame", {
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.fromScale(0, 0.5),
            Size = UDim2.new(1, -6, 1, -6),
            BackgroundColor3 = Theme.Surface,
            BackgroundTransparency = 0.15,
            BorderSizePixel = 0,
            Parent = cell,
        })
        box:SetAttribute("NoDrag", true)
        corner(box, UDim.new(0, 4))
        return box, stroke(box)
    end

    local function makeEditor(entry, column, cell)
        local kind = columnKind(column)
        if kind == "toggle" then
            local align = alignment(column)
            local anchorX = align == Enum.TextXAlignment.Right and 1 or (align == Enum.TextXAlignment.Center and 0.5 or 0)
            local switch = create("TextButton", {
                AnchorPoint = Vector2.new(anchorX, 0.5),
                Position = UDim2.new(anchorX, anchorX == 1 and -6 or 0, 0.5, 0),
                Size = UDim2.fromOffset(28, 16),
                BackgroundColor3 = Theme.Surface3,
                BorderSizePixel = 0,
                AutoButtonColor = false,
                Text = "",
                Parent = cell,
            })
            switch:SetAttribute("NoDrag", true)
            corner(switch, UDim.new(1, 0))
            local knob = create("Frame", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 2, 0.5, 0),
                Size = UDim2.fromOffset(12, 12),
                BackgroundColor3 = Color3.new(1, 1, 1),
                BorderSizePixel = 0,
                Parent = switch,
            })
            corner(knob, UDim.new(1, 0))
            switch.MouseButton1Click:Connect(function()
                local row = entry.Data
                if row then
                    setCell(row, column, columnValue(row, column) ~= true)
                    handle:_edited()
                end
            end)
            return { Kind = "Toggle", Switch = switch, Knob = knob }
        elseif kind == "dropdown" then
            local box = editorBox(cell)
            local chip = create("TextButton", {
                Size = UDim2.fromScale(1, 1),
                BackgroundTransparency = 1,
                AutoButtonColor = false,
                Text = "",
                Parent = box,
            })
            local valueLabel = label({
                Position = UDim2.fromOffset(6, 0),
                Size = UDim2.new(1, -24, 1, 0),
                TextSize = textSize - 1,
                FontFace = Fonts.Regular,
                Parent = chip,
            })
            local arrow = create("ImageLabel", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, -5, 0.5, 0),
                Size = UDim2.fromOffset(10, 10),
                BackgroundTransparency = 1,
                ImageColor3 = Theme.Muted,
                ScaleType = Enum.ScaleType.Fit,
                Parent = chip,
            })
            applyIcon(arrow, "chevron-down")
            chip.MouseButton1Click:Connect(function()
                if entry.Data then
                    if pickerAnchor == box and picker and picker.Visible then
                        closePicker()
                    else
                        openPicker(box, entry.Data, column)
                    end
                end
            end)
            return { Kind = "Dropdown", Label = valueLabel }
        end
        local numeric = kind == "number"
        local box, boxStroke = editorBox(cell)
        local input = create("TextBox", {
            Position = UDim2.fromOffset(6, 0),
            Size = UDim2.new(1, -12, 1, 0),
            BackgroundTransparency = 1,
            Text = "",
            PlaceholderText = column.Placeholder or "",
            PlaceholderColor3 = Theme.Muted,
            TextColor3 = Theme.Text,
            TextSize = textSize - 1,
            FontFace = Fonts.Regular,
            TextXAlignment = alignment(column),
            TextTruncate = Enum.TextTruncate.AtEnd,
            ClearTextOnFocus = false,
            Parent = box,
        })
        local editing = nil
        input.Focused:Connect(function()
            tween(boxStroke, { Color = Theme.Accent }, 0.15)
            editing = entry.Data
            if editing then
                local value = columnValue(editing, column)
                input.Text = value == nil and "" or tostring(value)
            end
        end)
        input.FocusLost:Connect(function()
            tween(boxStroke, { Color = Theme.Stroke }, 0.2)
            local row = editing
            editing = nil
            if not row then
                return
            end
            local value = input.Text
            if numeric then
                value = Library._parseAmount(value)
                if value == nil then
                    handle:_redraw()
                    return
                end
                if column.Integer then
                    value = math.floor(value + 0.5)
                end
                value = math.clamp(value, tonumber(column.Min) or -math.huge, tonumber(column.Max) or math.huge)
            end
            if value ~= columnValue(row, column) then
                setCell(row, column, value)
                handle:_edited()
            else
                handle:_redraw()
            end
        end)
        return { Kind = "Input", Input = input, Numeric = numeric }
    end

    local function makeRemove(entry, cell)
        local button = create("ImageButton", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(14, 14),
            BackgroundTransparency = 1,
            ImageColor3 = Theme.Muted,
            ScaleType = Enum.ScaleType.Fit,
            Parent = cell,
        })
        button:SetAttribute("NoDrag", true)
        applyIcon(button, "x")
        button.MouseEnter:Connect(function()
            tween(button, { ImageColor3 = Theme.Error }, 0.12)
        end)
        button.MouseLeave:Connect(function()
            tween(button, { ImageColor3 = Theme.Muted }, 0.2)
        end)
        button.MouseButton1Click:Connect(function()
            local index = entry.Index
            if index and entry.Data and handle.Rows[index] == entry.Data then
                table.remove(handle.Rows, index)
                handle:_edited()
            end
        end)
        return { Kind = "Remove" }
    end

    local function updateEditor(editor, value, column, row)
        if editor.Kind == "Toggle" then
            local on = value == true
            tween(editor.Switch, { BackgroundColor3 = on and Theme.Accent or Theme.Surface3 }, 0.15)
            tween(editor.Knob, { Position = on and UDim2.new(1, -14, 0.5, 0) or UDim2.new(0, 2, 0.5, 0) }, 0.15, Enum.EasingStyle.Quint)
        elseif editor.Kind == "Dropdown" then
            editor.Label.Text = value == nil and (column.Placeholder or "Select") or tostring(value)
            editor.Label.TextColor3 = value == nil and Theme.Muted or Theme.Text
        elseif editor.Kind == "Input" and not editor.Input:IsFocused() then
            if value == nil then
                editor.Input.Text = ""
            else
                editor.Input.Text = editor.Numeric and display(value, column, row) or tostring(value)
            end
        end
    end

    local function newRow()
        local rowFrame = create("TextButton", {
            Size = UDim2.new(1, 0, 0, rowHeight),
            BackgroundColor3 = Theme.Surface3,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            AutoButtonColor = false,
            Text = "",
            Parent = body,
        })
        -- The accent bar on a highlighted row sits beside the cells, outside
        -- their layout.
        local marker = create("Frame", {
            Position = UDim2.new(0, 3, 0.5, 0),
            AnchorPoint = Vector2.new(0, 0.5),
            Size = UDim2.new(0, 2, 1, -10),
            BackgroundColor3 = Theme.Accent,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Parent = rowFrame,
        })
        corner(marker, UDim.new(1, 0))
        local cellsFrame = create("Frame", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Parent = rowFrame,
        })
        padding(cellsFrame, 10, 10)
        create("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            VerticalAlignment = Enum.VerticalAlignment.Center,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Parent = cellsFrame,
        })
        local entry = { Frame = rowFrame, Marker = marker, Cells = {}, Hover = false }
        for order, column in ipairs(columns) do
            local cell = create("Frame", {
                Size = UDim2.new(column.UDim.Scale, column.UDim.Offset, 1, 0),
                BackgroundTransparency = 1,
                LayoutOrder = order,
                Parent = cellsFrame,
            })
            local text = label({
                Size = UDim2.new(1, -6, 1, 0),
                TextSize = textSize,
                FontFace = column.Rank and Fonts.Bold or Fonts.Regular,
                TextColor3 = Theme.Text,
                TextXAlignment = alignment(column),
                RichText = not column.Rank,
                Parent = cell,
            })
            local badge
            if column.Rank then
                text.Size = UDim2.fromScale(1, 1)
                text.TextXAlignment = Enum.TextXAlignment.Center
                badge = create("Frame", {
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.fromScale(0.5, 0.5),
                    Size = UDim2.fromOffset(rowHeight - 8, rowHeight - 8),
                    BackgroundTransparency = 1,
                    BorderSizePixel = 0,
                    ZIndex = 0,
                    Parent = cell,
                })
                corner(badge, UDim.new(1, 0))
            end
            local editor
            if column.Remove then
                text.Visible = false
                editor = makeRemove(entry, cell)
            elseif editable and column.Type ~= nil then
                text.Visible = false
                editor = makeEditor(entry, column, cell)
            end
            entry.Cells[order] = { Label = text, Badge = badge, Editor = editor }
        end
        local canTap = tapGuard(rowFrame, function()
            return body
        end)
        rowFrame.MouseEnter:Connect(function()
            entry.Hover = true
            tween(rowFrame, { BackgroundTransparency = 0.35 }, 0.1)
        end)
        rowFrame.MouseLeave:Connect(function()
            entry.Hover = false
            tween(rowFrame, {
                BackgroundColor3 = entry.Highlighted and Theme.Accent or Theme.Surface3,
                BackgroundTransparency = entry.Rest or 1,
            }, 0.2)
        end)
        rowFrame.MouseButton1Click:Connect(function()
            if entry.Data and canTap() then
                safeCall(opts.Callback, entry.Data, entry.Index)
            end
        end)
        return entry
    end

    local function fitHeight(instant)
        local count = shownCount or #handle.Rows
        local visible = math.clamp(count, 1, maxRows)
        local gridHeight = headerHeight + visible * rowHeight
        local total = gridTop + gridHeight + addHeight + bottom
        if shownHeight == total then
            return
        end
        local duration = (instant or shownHeight == nil) and 0 or 0.25
        shownHeight = total
        tween(grid, { Size = UDim2.new(1, -inset * 2, 0, gridHeight) }, duration, Enum.EasingStyle.Quint)
        tween(frame, { Size = UDim2.new(1, 0, 0, total) }, duration, Enum.EasingStyle.Quint)
    end

    local function render()
        local list = sortedRows()
        for position, item in ipairs(list) do
            local entry = pool[position]
            if not entry then
                entry = newRow()
                pool[position] = entry
            end
            local row = item.Row
            entry.Data = row
            entry.Index = item.Index
            entry.Frame.LayoutOrder = position
            entry.Frame.Visible = true
            local highlighted = row.Highlight == true
            if not highlighted and type(opts.Highlight) == "function" then
                local ok, result = pcall(opts.Highlight, row, item.Index)
                highlighted = ok and result == true
            end
            entry.Highlighted = highlighted
            entry.Rest = highlighted and 0.86 or (position % 2 == 0 and 0.78 or 1)
            if not entry.Hover then
                entry.Frame.BackgroundColor3 = highlighted and Theme.Accent or Theme.Surface3
                entry.Frame.BackgroundTransparency = entry.Rest
                bindColors(entry.Frame, { BackgroundColor3 = entry.Frame.BackgroundColor3 })
            end
            entry.Marker.BackgroundTransparency = highlighted and 0 or 1
            for order, column in ipairs(columns) do
                local cell = entry.Cells[order]
                if column.Rank then
                    local medal = MEDALS[item.Rank]
                    cell.Label.Text = tostring(item.Rank)
                    cell.Label.TextColor3 = medal and Color3.fromRGB(28, 22, 18) or Theme.Muted
                    bindColors(cell.Label, { TextColor3 = cell.Label.TextColor3 })
                    cell.Badge.BackgroundColor3 = medal or Theme.Surface3
                    cell.Badge.BackgroundTransparency = medal and 0.05 or 1
                elseif column.Remove then
                    -- The remove button needs no per-row state.
                else
                    local value = columnValue(row, column)
                    cell.Label.Text = Library._rich(display(value, column, row))
                    -- Column Color: a colour, a theme key or a function(value, row)
                    -- returning either. A row's Colors[key or index] beats it.
                    local wanted = column.Color
                    if type(wanted) == "function" then
                        local ok, result = pcall(wanted, value, row)
                        wanted = ok and result or nil
                    end
                    if type(row.Colors) == "table" then
                        local own = row.Colors[column.Key or column.Index]
                        if own == nil then
                            own = row.Colors[column.Index]
                        end
                        if own ~= nil then
                            wanted = own
                        end
                    end
                    local color = Library._color(wanted) or (highlighted and Theme.Accent or Theme.Text)
                    cell.Label.TextColor3 = color
                    bindColors(cell.Label, { TextColor3 = color })
                    if cell.Editor then
                        updateEditor(cell.Editor, value, column, row)
                    end
                end
            end
        end
        for position = #list + 1, #pool do
            pool[position].Frame.Visible = false
            pool[position].Data = nil
        end
        shownCount = #list
        empty.Visible = #list == 0
        empty.Text = (#list == 0 and query ~= "" and #handle.Rows > 0) and (opts.NoMatchText or "No rows match")
            or (opts.EmptyText or "Nothing here yet")
        if searchCount then
            searchCount.Visible = query ~= ""
            searchCount.Text = #list .. " / " .. #handle.Rows
        end
        fitHeight()
    end

    local function buildHeader()
        for _, cell in ipairs(headerCells) do
            cell.Frame:Destroy()
        end
        table.clear(headerCells)
        for _, entry in ipairs(pool) do
            entry.Frame:Destroy()
        end
        table.clear(pool)
        local row = header:FindFirstChild("Cells") or create("Frame", {
            Name = "Cells",
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Parent = header,
        })
        if not row:FindFirstChildOfClass("UIListLayout") then
            padding(row, 10, 10)
            create("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal,
                VerticalAlignment = Enum.VerticalAlignment.Center,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Parent = row,
            })
        end
        for order, column in ipairs(columns) do
            local cell = create("TextButton", {
                Size = UDim2.new(column.UDim.Scale, column.UDim.Offset, 1, 0),
                BackgroundTransparency = 1,
                AutoButtonColor = false,
                Text = "",
                LayoutOrder = order,
                Parent = row,
            })
            local align = column.Rank and Enum.TextXAlignment.Center or alignment(column)
            local right = align == Enum.TextXAlignment.Right
            local text = label({
                Size = UDim2.new(1, align == Enum.TextXAlignment.Center and 0 or -16, 1, 0),
                Position = UDim2.fromOffset(right and 16 or 0, 0),
                Text = string.upper(column.Name),
                TextSize = 12,
                FontFace = Fonts.Bold,
                TextColor3 = Theme.Muted,
                TextXAlignment = align,
                Parent = cell,
            })
            local arrow = create("ImageLabel", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.new(0, 0, 0.5, 0),
                Size = UDim2.fromOffset(12, 12),
                BackgroundTransparency = 1,
                ImageColor3 = Theme.Accent,
                ScaleType = Enum.ScaleType.Fit,
                Visible = false,
                Parent = cell,
            })
            applyIcon(arrow, "chevron-down")
            -- The arrow sits just after the header text (before it when the
            -- column is right aligned).
            local function placeArrow()
                local width = text.TextBounds.X
                if right then
                    arrow.Position = UDim2.new(1, -(width + 15), 0.5, 0)
                elseif align == Enum.TextXAlignment.Center then
                    arrow.Position = UDim2.new(0.5, width / 2 + 3, 0.5, 0)
                else
                    local cellWidth = cell.AbsoluteSize.X / math.max(window.Scale.Scale, 0.01)
                    arrow.Position = UDim2.new(0, math.clamp(width + 4, 0, math.max(cellWidth - 12, 0)), 0.5, 0)
                end
            end
            text:GetPropertyChangedSignal("TextBounds"):Connect(placeArrow)
            cell:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeArrow)
            task.defer(placeArrow)
            local sortable = column.Sortable and not column.Rank
            if sortable then
                cell.MouseEnter:Connect(function()
                    if sortKey ~= column then
                        tween(text, { TextColor3 = Theme.Text }, 0.12)
                    end
                end)
                cell.MouseLeave:Connect(function()
                    if sortKey ~= column then
                        tween(text, { TextColor3 = Theme.Muted }, 0.2)
                    end
                end)
                cell.MouseButton1Click:Connect(function()
                    -- Numbers sort high to low first, text A to Z; the second
                    -- click flips it and the third goes back to the given order.
                    if sortKey ~= column then
                        local numeric = false
                        for _, data in ipairs(handle.Rows) do
                            local value = columnValue(data, column)
                            if value ~= nil then
                                numeric = tonumber(value) ~= nil
                                break
                            end
                        end
                        sortKey, sortDescending = column, numeric
                        column.FirstDescending = numeric
                    elseif sortDescending == column.FirstDescending then
                        sortDescending = not sortDescending
                    else
                        sortKey = nil
                    end
                    paintHeader()
                    render()
                end)
            end
            table.insert(headerCells, { Frame = cell, Label = text, Arrow = arrow, Column = column })
        end
        paintHeader()
    end

    function handle:SetColumns(list)
        table.clear(columns)
        if opts.Rank then
            table.insert(columns, { Name = "#", Rank = true, Width = TOUCH and 40 or 36, Sortable = false })
        end
        for index, column in ipairs(type(list) == "table" and list or {}) do
            if type(column) ~= "table" then
                column = { Name = tostring(column) }
            end
            local name = column.Name or column.Title or ("Column " .. index)
            table.insert(columns, {
                Name = name,
                Key = column.Key or name,
                Index = index,
                Width = column.Width,
                Align = column.Align,
                Format = column.Format,
                Color = column.Color,
                Sortable = column.Sortable ~= false and opts.Sortable ~= false,
                Type = column.Type,
                Options = column.Options,
                Min = column.Min,
                Max = column.Max,
                Integer = column.Integer,
                Default = column.Default,
                Placeholder = column.Placeholder,
                Searchable = column.Searchable,
                SearchAfter = column.SearchAfter,
                SearchPlaceholder = column.SearchPlaceholder,
                MaxRows = column.MaxRows,
            })
        end
        if canRemove then
            table.insert(columns, { Name = "", Remove = true, Width = TOUCH and 30 or 26, Sortable = false })
        end
        closePicker()
        sortKey = nil
        layoutColumns()
        buildHeader()
        render()
    end

    local function findColumn(key)
        if type(key) == "number" then
            return columns[key + (opts.Rank and 1 or 0)]
        end
        for _, column in ipairs(columns) do
            if not column.Rank and (column.Key == key or column.Name == key) then
                return column
            end
        end
        return nil
    end

    local function changed()
        if editable then
            safeCall(opts.OnChanged, handle.Rows)
        end
    end

    -- An edit made in a cell: redraw, then tell the script.
    function handle:_edited()
        render()
        changed()
    end

    function handle:_redraw()
        render()
    end

    -- Saved through the config as plain copies of the rows.
    function handle:_saveValue()
        local list = {}
        for index, row in ipairs(handle.Rows) do
            list[index] = table.clone(row)
        end
        return list
    end

    function handle:SetRows(rows, silent)
        handle.Rows = {}
        for index, row in ipairs(type(rows) == "table" and rows or {}) do
            row = type(row) == "table" and row or { row }
            handle.Rows[index] = editable and table.clone(row) or row
        end
        render()
        if not silent then
            changed()
        end
    end
    handle.Set = handle.SetRows

    function handle:GetRows()
        return handle.Rows
    end
    handle.Get = handle.GetRows

    function handle:AddRow(row, position)
        row = type(row) == "table" and row or { row }
        if tonumber(position) then
            table.insert(handle.Rows, math.clamp(math.floor(position), 1, #handle.Rows + 1), row)
        else
            table.insert(handle.Rows, row)
        end
        render()
        return #handle.Rows
    end

    -- Replaces a row (by its index in the list you gave) and flashes it.
    function handle:UpdateRow(index, row)
        if not handle.Rows[index] then
            return false
        end
        handle.Rows[index] = type(row) == "table" and row or { row }
        render()
        for _, entry in ipairs(pool) do
            if entry.Index == index and entry.Frame.Visible then
                local restColor = entry.Highlighted and Theme.Accent or Theme.Surface3
                tween(entry.Frame, { BackgroundColor3 = Theme.Accent, BackgroundTransparency = 0.7 }, 0.08)
                task.delay(0.1, function()
                    if not entry.Hover then
                        tween(entry.Frame, { BackgroundColor3 = restColor, BackgroundTransparency = entry.Rest }, 0.5)
                    end
                end)
                break
            end
        end
        return true
    end

    function handle:RemoveRow(index)
        if not handle.Rows[index] then
            return false
        end
        table.remove(handle.Rows, index)
        render()
        return true
    end

    function handle:Clear()
        handle:SetRows({})
    end

    -- Sort(nil) goes back to the given order.
    function handle:Sort(key, descending)
        sortKey = key ~= nil and findColumn(key) or nil
        sortDescending = descending == true
        if sortKey then
            sortKey.FirstDescending = sortDescending
        end
        paintHeader()
        render()
    end

    function handle:SetTitle(text)
        if title then
            title.Text = tostring(text)
        end
    end

    function handle:SetMaxRows(count)
        maxRows = math.max(math.floor(tonumber(count) or maxRows), 1)
        fitHeight()
    end

    handle:SetColumns(opts.Columns or {})
    handle:SetRows(opts.Rows or {}, true)
    -- A new row: NewRow (a table or a function returning one), or each
    -- column's Default, falling back to off, Min or 0, the first option or "".
    function handle:NewRow()
        if type(opts.NewRow) == "function" then
            local ok, row = pcall(opts.NewRow)
            if ok and type(row) == "table" then
                return row
            end
        elseif type(opts.NewRow) == "table" then
            return table.clone(opts.NewRow)
        end
        local row = {}
        for _, column in ipairs(columns) do
            if not column.Rank and not column.Remove then
                local value = column.Default
                if value == nil then
                    local kind = columnKind(column)
                    if kind == "toggle" then
                        value = false
                    elseif kind == "number" then
                        value = tonumber(column.Min) or 0
                    elseif kind == "dropdown" then
                        value = type(column.Options) == "table" and column.Options[1] or nil
                    else
                        value = ""
                    end
                end
                row[column.Key] = value
            end
        end
        return row
    end
    if addButton then
        addButton.MouseButton1Click:Connect(function()
            if searchBox then
                searchBox.Text = ""
            end
            table.insert(handle.Rows, handle:NewRow())
            handle:_edited()
            task.defer(function()
                body.CanvasPosition = Vector2.new(0, 1e7)
            end)
        end)
    end
    if opts.SortBy ~= nil then
        handle:Sort(opts.SortBy, opts.SortDescending ~= false)
    end
    fitHeight(true)
    if searchBox then
        searchBox:GetPropertyChangedSignal("Text"):Connect(function()
            local text = string.lower(trim(searchBox.Text))
            if text ~= query then
                query = text
                body.CanvasPosition = Vector2.zero
                render()
            end
        end)
    end
    function handle:SetSearch(text)
        if searchBox then
            searchBox.Text = tostring(text or "")
        end
    end
    -- Theme tags in cells are baked to colours; repaint them on theme change.
    onTheme(grid, render)
    return finishElement(self, opts, handle, frame, "Table")
end


-- Log: a capped, scrolling list of timestamped lines, newest at the bottom.
-- It follows new lines while scrolled to the end and stays put otherwise.
function Tab:Log(opts)
    opts = normalize(opts, { Title = "Name", Description = "Desc", Max = "MaxEntries", Limit = "MaxEntries" })
    local metrics = metricsOf(self)
    local compact = metrics.Compact
    local inset = compact and 14 or 8
    local hasHead = type(opts.Name) == "string" and opts.Name ~= ""
    local titleTop = compact and 4 or 10
    local lineHeight = TOUCH and 22 or 20
    local textSize = compact and 12 or 13
    local maxLines = math.max(math.floor(tonumber(opts.MaxRows or opts.Lines) or 6), 1)
    local maxEntries = math.max(math.floor(tonumber(opts.MaxEntries) or 100), 1)
    local listTop = hasHead and (titleTop + (opts.Desc and 38 or 22)) or (compact and 4 or inset)
    local bottom = compact and 6 or inset
    local listHeight = maxLines * lineHeight + 8
    local timestamps = opts.Timestamps ~= false

    local frame, frameStroke = card(self, "Frame", listTop + listHeight + bottom, opts)
    hoverStroke(frame, frameStroke)
    local title
    if hasHead then
        title = label({
            Position = UDim2.fromOffset(14, titleTop),
            Size = UDim2.new(1, -28, 0, metrics.TitleHeight),
            Text = opts.Name,
            TextSize = metrics.TextSize,
            Parent = frame,
        })
        if opts.Desc then
            label({
                Position = UDim2.fromOffset(14, titleTop + metrics.TitleHeight + 1),
                Size = UDim2.new(1, -28, 0, metrics.DescLine),
                Text = opts.Desc,
                TextSize = metrics.DescSize,
                FontFace = Fonts.Regular,
                TextColor3 = Theme.Muted,
                Parent = frame,
            })
        end
    end
    local holder = create("Frame", {
        Position = UDim2.fromOffset(inset, listTop),
        Size = UDim2.new(1, -inset * 2, 0, listHeight),
        BackgroundColor3 = Theme.Surface,
        BackgroundTransparency = 0.2,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Parent = frame,
    })
    corner(holder, UDim.new(0, 6))
    stroke(holder, Theme.Stroke)
    local list = create("ScrollingFrame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 2,
        ScrollBarImageColor3 = Theme.Accent,
        ScrollBarImageTransparency = 0.4,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        CanvasSize = UDim2.new(),
        Parent = holder,
    })
    padding(list, 8, 8, 4, 4)
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Parent = list,
    })
    local empty = label({
        Size = UDim2.fromScale(1, 1),
        Text = opts.EmptyText or "Nothing logged yet",
        TextSize = 12,
        FontFace = Fonts.Regular,
        TextColor3 = Theme.Muted,
        TextXAlignment = Enum.TextXAlignment.Center,
        Parent = holder,
    })

    local handle = { Entries = {} }
    local lines = {}
    local counter = 0

    local function paint(entry)
        local line = lines[entry]
        if not line then
            return
        end
        local text = Library._rich(entry.Text)
        if timestamps then
            text = ('<font color="#%s">%s</font>  %s'):format(Theme.Muted:ToHex(), os.date(opts.TimeFormat or "%H:%M:%S", entry.Time), text)
        end
        line.Text = text
        line.TextColor3 = Library._color(entry.Color) or Theme.Text
    end

    local function trimTo(count)
        while #handle.Entries > count do
            local old = table.remove(handle.Entries, 1)
            if lines[old] then
                lines[old]:Destroy()
                lines[old] = nil
            end
        end
        empty.Visible = #handle.Entries == 0
    end

    local function atEnd()
        return list.CanvasPosition.Y >= list.AbsoluteCanvasSize.Y - list.AbsoluteWindowSize.Y - 4
    end

    -- Push(text, color?): color is a Color3, "#rrggbb" or a theme key ("Success").
    function handle:Push(text, color)
        local follow = atEnd()
        counter += 1
        local entry = { Text = tostring(text == nil and "" or text), Color = color, Time = os.time() }
        table.insert(handle.Entries, entry)
        lines[entry] = label({
            Size = UDim2.new(1, 0, 0, lineHeight),
            AutomaticSize = Enum.AutomaticSize.Y,
            TextSize = textSize,
            FontFace = Fonts.Regular,
            TextWrapped = true,
            TextTruncate = Enum.TextTruncate.None,
            RichText = true,
            LayoutOrder = counter,
            Parent = list,
        })
        paint(entry)
        trimTo(maxEntries)
        if follow then
            task.defer(function()
                list.CanvasPosition = Vector2.new(0, 1e7)
            end)
        end
        return entry
    end
    handle.Add = handle.Push
    handle.Log = handle.Push

    function handle:Clear()
        trimTo(0)
    end

    -- Copies of the entries, oldest first: { Text, Color, Time }.
    function handle:Get()
        local copy = {}
        for index, entry in ipairs(handle.Entries) do
            copy[index] = { Text = entry.Text, Color = entry.Color, Time = entry.Time }
        end
        return copy
    end

    function handle:SetTitle(text)
        if title then
            title.Text = tostring(text)
        end
    end

    function handle:SetMaxEntries(count)
        maxEntries = math.max(math.floor(tonumber(count) or maxEntries), 1)
        trimTo(maxEntries)
    end

    onTheme(holder, function()
        for _, entry in ipairs(handle.Entries) do
            paint(entry)
        end
    end)
    return finishElement(self, opts, handle, frame, "Log")
end

Tab.CreateLog = Tab.Log
Tab.AddLog = Tab.Log
Tab.Feed = Tab.Log
Tab.CreateFeed = Tab.Log
Tab.AddFeed = Tab.Log

Tab.CreateImage = Tab.Image
Tab.AddImage = Tab.Image
Tab.CreateTable = Tab.Table
Tab.AddTable = Tab.Table
Tab.CreateLeaderboard = Tab.Table

local function settleSubOut(ui)
    if ui.OutFrame then
        ui.OutFrame.Parent = ui.Area
        ui.OutFrame.Visible = false
        ui.OutFrame = nil
    end
    ui.Out.Visible = false
end

local function settleSubIn(ui)
    if ui.InFrame then
        ui.InFrame.Parent = ui.Area
        ui.InFrame.Position = UDim2.fromOffset(0, 0)
        ui.InFrame = nil
    end
    ui.In.Visible = false
end

function Tab:_setupSubTabs()
    local top = self._headerBottom
    local page = self._page
    local strip = create("ScrollingFrame", {
        Name = "SubTabs",
        Position = UDim2.fromOffset(24, top - 4),
        Size = UDim2.new(1, -48, 0, 32),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 0,
        ScrollingDirection = Enum.ScrollingDirection.X,
        AutomaticCanvasSize = Enum.AutomaticSize.X,
        CanvasSize = UDim2.new(),
        Parent = page,
    })
    strip:SetAttribute("NoDrag", true)
    local highlight = create("Frame", {
        Size = UDim2.fromOffset(0, 32),
        BackgroundColor3 = Theme.Surface3,
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
        Visible = false,
        Parent = strip,
    })
    corner(highlight, UDim.new(0, 8))
    stroke(highlight, Theme.Stroke)
    local row = create("Frame", {
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1,
        ZIndex = 2,
        Parent = strip,
    })
    create("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 4),
        Parent = row,
    })
    self.Window:_overflowHint(page, strip, row, false, "Background")
    local areaTop = top + 36
    local area = create("Frame", {
        Name = "SubPages",
        Position = UDim2.fromOffset(0, areaTop),
        Size = UDim2.new(1, 0, 1, -areaTop),
        BackgroundTransparency = 1,
        ClipsDescendants = true,
        Parent = page,
    })
    local ui = {
        Strip = strip,
        Row = row,
        Highlight = highlight,
        Area = area,
        Out = create("CanvasGroup", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Visible = false,
            ZIndex = 2,
            Parent = area,
        }),
        In = create("CanvasGroup", {
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            Visible = false,
            ZIndex = 3,
            Parent = area,
        }),
        Generation = 0,
    }
    self._sub = ui
    self._subTabs = {}
    self.List.Visible = false
    self:_refreshEmpty()
    -- Keep the pill under the selected tab when widths change after layout.
    row:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
        if self.CurrentSubTab and not ui.Moving then
            self:_placeSubHighlight(self.CurrentSubTab, true)
        end
    end)
end

function Tab:_placeSubHighlight(sub, instant)
    local ui = self._sub
    local scale = self.Window.Scale.Scale
    local button = sub._button
    local width = button.AbsoluteSize.X / scale
    if width <= 0 then
        return
    end
    local x = (button.AbsolutePosition.X - ui.Row.AbsolutePosition.X) / scale
    local props = { Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(width, 32) }
    if instant or not ui.Highlight.Visible then
        ui.Highlight.Visible = true
        ui.Highlight.Position = props.Position
        ui.Highlight.Size = props.Size
    else
        ui.Moving = true
        tween(ui.Highlight, props, 0.35, Enum.EasingStyle.Quint)
        task.delay(0.36, function()
            ui.Moving = false
        end)
    end
    local view = ui.Strip.AbsoluteSize.X / scale
    local canvasX = ui.Strip.CanvasPosition.X
    if x < canvasX then
        tween(ui.Strip, { CanvasPosition = Vector2.new(math.max(x - 8, 0), 0) }, 0.3, Enum.EasingStyle.Quint)
    elseif x + width > canvasX + view then
        tween(ui.Strip, { CanvasPosition = Vector2.new(x + width - view + 8, 0) }, 0.3, Enum.EasingStyle.Quint)
    end
end

function Tab:SubTab(opts, icon)
    if self._groupbox or self._isSubTab then
        return self.Parent:SubTab(opts, icon)
    end
    opts = normalize(opts, { Title = "Name", Description = "Desc" })
    if icon ~= nil and opts.Icon == nil then
        opts.Icon = icon
    end
    if not self._subTabs then
        self:_setupSubTabs()
    end
    local ui = self._sub
    local index = #self._subTabs + 1
    local sub = setmetatable({
        Name = opts.Name or ("Page " .. index),
        Window = self.Window,
        Parent = self,
        _order = 0,
        _isSubTab = true,
        _index = index,
        _iconName = opts.Icon,
    }, Tab)
    local frame = create("Frame", {
        Name = sub.Name,
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Visible = false,
        Parent = ui.Area,
    })
    sub._frame = frame
    buildContainer(sub, frame, 0, opts.Icon or self._iconName or "layout-grid", opts.EmptyText or "Nothing here yet")

    local button = create("TextButton", {
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
        LayoutOrder = index,
        Parent = ui.Row,
    })
    padding(button, 14, 14)
    create("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 6),
        Parent = button,
    })
    if opts.Icon then
        local image = create("ImageLabel", {
            Size = UDim2.fromOffset(14, 14),
            BackgroundTransparency = 1,
            ImageColor3 = Theme.Muted,
            ScaleType = Enum.ScaleType.Fit,
            LayoutOrder = 1,
            Parent = button,
        })
        applyIcon(image, opts.Icon)
        if image:GetAttribute("CustomIcon") then
            image.ImageTransparency = 0.4
        end
        sub._iconImage = image
    end
    sub._label = label({
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        Text = sub.Name,
        TextSize = 13,
        TextColor3 = Theme.Muted,
        TextTruncate = Enum.TextTruncate.None,
        LayoutOrder = 2,
        Parent = button,
    })
    sub._button = button
    button.MouseEnter:Connect(function()
        if self.CurrentSubTab ~= sub then
            tween(sub._label, { TextColor3 = Theme.Text }, 0.12)
        end
    end)
    button.MouseLeave:Connect(function()
        if self.CurrentSubTab ~= sub then
            tween(sub._label, { TextColor3 = Theme.Muted }, 0.2)
        end
    end)
    button.MouseButton1Click:Connect(function()
        self:SelectSubTab(sub)
    end)

    table.insert(self._subTabs, sub)
    if index == 1 then
        self:SelectSubTab(sub, true)
    end
    return sub
end

Tab.CreateSubTab = Tab.SubTab
Tab.AddSubTab = Tab.SubTab

function Tab:SelectSubTab(sub, instant)
    if type(sub) ~= "table" then
        for index, entry in ipairs(self._subTabs or {}) do
            if entry.Name == sub or index == sub then
                sub = entry
                break
            end
        end
    end
    if type(sub) ~= "table" or not self._sub then
        return
    end
    local previous = self.CurrentSubTab
    if previous == sub then
        return
    end
    self.Window:_resetSearch()
    self.Window:_closePopups()
    self.CurrentSubTab = sub
    local ui = self._sub
    settleSubOut(ui)
    settleSubIn(ui)
    ui.Generation += 1
    local generation = ui.Generation

    local fade = instant and 0 or 0.2
    if previous then
        tween(previous._label, { TextColor3 = Theme.Muted }, fade)
        if previous._iconImage then
            tintIcon(previous._iconImage, Theme.Muted, false, fade)
        end
    end
    tween(sub._label, { TextColor3 = Theme.Text }, fade)
    if sub._iconImage then
        tintIcon(sub._iconImage, Theme.Accent, true, fade)
    end
    self:_placeSubHighlight(sub, instant)

    if instant or not previous then
        if previous then
            previous._frame.Visible = false
        end
        sub._frame.Visible = true
        return
    end

    local direction = sub._index > previous._index and 1 or -1
    ui.OutFrame = previous._frame
    previous._frame.Parent = ui.Out
    ui.Out.GroupTransparency = 0
    ui.Out.Position = UDim2.fromOffset(0, 0)
    ui.Out.Visible = true
    tween(ui.Out, { GroupTransparency = 1, Position = UDim2.fromOffset(-direction * 28, 0) }, 0.2)

    ui.InFrame = sub._frame
    sub._frame.Visible = true
    sub._frame.Parent = ui.In
    ui.In.GroupTransparency = 1
    ui.In.Position = UDim2.fromOffset(direction * 28, 0)
    ui.In.Visible = true
    tween(ui.In, { GroupTransparency = 0, Position = UDim2.fromOffset(0, 0) }, 0.34, Enum.EasingStyle.Quint)

    task.delay(0.2, function()
        if ui.Generation == generation then
            settleSubOut(ui)
        end
    end)
    task.delay(0.34, function()
        if ui.Generation == generation then
            settleSubIn(ui)
        end
    end)
end

-- Search: one box over the whole window. Typing lists matching tabs, pages,
-- groupboxes and controls from every tab; picking one opens its tab and page,
-- scrolls it into view and flashes it.

Window._searchIcons = {
    Tab = "app-window",
    Page = "panels-top-left",
    Groupbox = "layout-grid",
    Button = "mouse-pointer-click",
    ButtonRow = "mouse-pointer-click",
    Toggle = "toggle-right",
    Slider = "sliders-horizontal",
    Dropdown = "list",
    Input = "text-cursor-input",
    Keybind = "keyboard",
    ColorPicker = "palette",
    Stepper = "chevrons-up-down",
    Progress = "activity",
    Status = "activity",
    StatusList = "activity",
    Label = "type",
    Paragraph = "type",
    OrderList = "list-ordered",
}

function Window:_searchResults(query)
    local results = {}
    local function consider(name, entry)
        if type(name) ~= "string" or name == "" then
            return
        end
        local at = string.find(string.lower(name), query, 1, true)
        if not at then
            return
        end
        entry.Name = name
        entry.At = at
        -- Name starts first, then word starts, then anywhere inside a word.
        entry.Rank = at == 1 and 0 or (string.find(string.sub(name, at - 1, at - 1), "[%s%p]") and 1 or 2)
        entry.Order = #results + 1
        table.insert(results, entry)
    end
    local function shown(element)
        return not element._destroyed
            and element._type ~= "Section" and element._type ~= "Divider"
            and (element._isShown == nil or element:_isShown())
    end
    for _, tab in ipairs(self.Tabs) do
        consider(tab.Name, { Kind = "Tab", Tab = tab, Icon = tab._iconName })
        for _, page in ipairs(tab._subTabs or { tab }) do
            local sub = page._isSubTab and page or nil
            local path = tab.Name
            if sub then
                consider(sub.Name, { Kind = "Page", Tab = tab, Sub = sub, Path = tab.Name })
                path = tab.Name .. "  ›  " .. sub.Name
            end
            if not page._noSearch then
                for _, element in ipairs(page._items or {}) do
                    if shown(element) then
                        consider(element._searchName, { Kind = element._type, Tab = tab, Sub = sub, Target = element, Path = path })
                    end
                end
                for _, group in ipairs(page._groupboxes or {}) do
                    if group._userVisible ~= false then
                        consider(group.Name, { Kind = "Groupbox", Tab = tab, Sub = sub, Target = group, Path = path })
                        local groupPath = path .. "  ›  " .. group.Name
                        for _, element in ipairs(group._items) do
                            if shown(element) then
                                consider(element._searchName, { Kind = element._type, Tab = tab, Sub = sub, Target = element, Group = group, Path = groupPath })
                            end
                        end
                    end
                end
            end
        end
    end
    table.sort(results, function(a, b)
        if a.Rank ~= b.Rank then
            return a.Rank < b.Rank
        end
        return a.Order < b.Order
    end)
    return results
end

-- Marks a found control: it pops, a soft accent glow blooms around it, a
-- sheen of light sweeps across it and a bright spot runs round its border,
-- then everything breathes once more and fades.
function Window:_flash(frame, radius)
    for _, name in ipairs({ "SearchFlash", "SearchGlow" }) do
        local old = frame:FindFirstChild(name)
        if old then
            old:Destroy()
        end
    end
    radius = radius or 8
    local accent = Theme.Accent
    local bright = accent:Lerp(Color3.new(1, 1, 1), 0.65)

    -- Outer glow: a wide, faint stroke around a second outline.
    local halo = create("Frame", {
        Name = "SearchGlow",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        ZIndex = 10,
        Parent = frame,
    })
    corner(halo, UDim.new(0, radius))
    local haloStroke = create("UIStroke", {
        Color = accent,
        Thickness = 1,
        Transparency = 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Parent = halo,
    })

    -- Wash with a moving sheen: a brighter diagonal band crosses it once.
    local wash = create("Frame", {
        Name = "SearchFlash",
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = accent,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 10,
        Parent = frame,
    })
    corner(wash, UDim.new(0, radius))
    local sheen = create("UIGradient", {
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.7),
            NumberSequenceKeypoint.new(0.4, 0.55),
            NumberSequenceKeypoint.new(0.5, 0),
            NumberSequenceKeypoint.new(0.6, 0.55),
            NumberSequenceKeypoint.new(1, 0.7),
        }),
        Rotation = 18,
        Offset = Vector2.new(-1, 0),
        Parent = wash,
    })

    -- Border light: the ring's gradient turns, so a bright spot runs round it.
    local ring = create("UIStroke", {
        Color = Color3.new(1, 1, 1),
        Thickness = 1.6,
        Transparency = 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        Parent = wash,
    })
    local runner = create("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, accent),
            ColorSequenceKeypoint.new(0.5, bright),
            ColorSequenceKeypoint.new(1, accent),
        }),
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.45),
            NumberSequenceKeypoint.new(0.5, 0),
            NumberSequenceKeypoint.new(1, 0.45),
        }),
        Parent = ring,
    })

    -- Groupboxes clip their rows, so anything drawn outside a control is cut
    -- off at its corners. The strokes go on the inside of the control where
    -- the engine supports it; otherwise everything is inset by its width.
    local inside = pcall(function()
        haloStroke.BorderStrokePosition = Enum.BorderStrokePosition.Inner
        ring.BorderStrokePosition = Enum.BorderStrokePosition.Inner
    end)
    local glowWidth = inside and 6 or 3
    if not inside then
        halo.Position = UDim2.fromOffset(glowWidth + 1, glowWidth + 1)
        halo.Size = UDim2.new(1, -(glowWidth + 1) * 2, 1, -(glowWidth + 1) * 2)
        wash.Position = UDim2.fromOffset(2, 2)
        wash.Size = UDim2.new(1, -4, 1, -4)
    end

    -- A small pop, unless something else is scaling the control already. It
    -- never grows past full size, which would be clipped as well.
    local pop
    if not frame:FindFirstChildOfClass("UIScale") then
        pop = create("UIScale", { Scale = 0.975, Parent = frame })
        tween(pop, { Scale = 1 }, 0.4, Enum.EasingStyle.Quint)
    end

    tween(wash, { BackgroundTransparency = 0.8 }, 0.2, Enum.EasingStyle.Quad)
    tween(ring, { Transparency = 0 }, 0.2, Enum.EasingStyle.Quad)
    tween(haloStroke, { Thickness = glowWidth, Transparency = 0.72 }, 0.35, Enum.EasingStyle.Quint)
    tween(sheen, { Offset = Vector2.new(1, 0) }, 0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
    tween(runner, { Rotation = 540 }, 2.2, Enum.EasingStyle.Quad)
    task.spawn(function()
        task.wait(0.75)
        -- One softer breath, then fade out.
        tween(wash, { BackgroundTransparency = 0.9 }, 0.35, Enum.EasingStyle.Sine)
        tween(haloStroke, { Thickness = glowWidth / 2, Transparency = 0.85 }, 0.35, Enum.EasingStyle.Sine)
        task.wait(0.35)
        tween(wash, { BackgroundTransparency = 0.84 }, 0.3, Enum.EasingStyle.Sine)
        tween(haloStroke, { Thickness = glowWidth * 0.85, Transparency = 0.76 }, 0.3, Enum.EasingStyle.Sine)
        task.wait(0.4)
        tween(wash, { BackgroundTransparency = 1 }, 0.55, Enum.EasingStyle.Quad)
        tween(ring, { Transparency = 1 }, 0.65, Enum.EasingStyle.Quad)
        tween(haloStroke, { Thickness = glowWidth, Transparency = 1 }, 0.65, Enum.EasingStyle.Quad)
        task.wait(0.7)
        wash:Destroy()
        halo:Destroy()
        if pop then
            pop:Destroy()
        end
    end)
end

function Window:_revealResult(result)
    local tab, sub, target, group = result.Tab, result.Sub, result.Target, result.Group
    if self.CurrentTab ~= tab then
        self:SelectTab(tab)
    end
    if sub then
        tab:SelectSubTab(sub)
    end
    if not target then
        local button = sub and sub._button or tab._button
        task.delay(0.1, function()
            if button.Parent then
                self:_flash(button, sub and 8 or 10)
            end
        end)
        return
    end
    local expanding = group ~= nil and group:IsCollapsed()
    if expanding then
        group:Expand()
    end
    local list = (sub or tab).List
    task.spawn(function()
        -- Let the freshly shown page lay out before measuring it.
        task.wait()
        task.wait()
        if expanding then
            task.wait(0.3)
        end
        local frame = target._frame
        if self._destroyed or target._destroyed or not frame or not frame.Parent or not list then
            return
        end
        local scale = self.Scale.Scale
        local top = (frame.AbsolutePosition.Y - list.AbsolutePosition.Y) / scale + list.CanvasPosition.Y
        local height = frame.AbsoluteSize.Y / scale
        local view = list.AbsoluteWindowSize.Y / scale
        local limit = math.max(list.AbsoluteCanvasSize.Y / scale - view, 0)
        local y = math.clamp(top + height / 2 - view / 2, 0, limit)
        if math.abs(y - list.CanvasPosition.Y) > 2 then
            tween(list, { CanvasPosition = Vector2.new(0, y) }, 0.45, Enum.EasingStyle.Quint)
            task.wait(0.25)
        end
        if frame.Parent then
            self:_flash(frame, target._groupbox and 10 or 8)
        end
    end)
end

function Window:_resetSearch()
    if self.SearchBox and self.SearchBox.Text ~= "" then
        self.SearchBox.Text = ""
    end
end

-- The power button in the header corner. It takes the corner spot and moves
-- minimize one place left; a click asks before unloading.
function Window:_buildUnloadButton(content, minimizeButton)
    local button = create("TextButton", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -14, 0, 14),
        Size = UDim2.fromOffset(34, 34),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
        ZIndex = 5,
        Parent = content,
    })
    button:SetAttribute("NoDrag", true)
    local glyph = create("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(20, 20),
        BackgroundTransparency = 1,
        ImageColor3 = Theme.Muted,
        ScaleType = Enum.ScaleType.Fit,
        Parent = button,
    })
    applyIcon(glyph, "power")
    button.MouseEnter:Connect(function()
        tween(glyph, { ImageColor3 = Theme.Text }, 0.2)
    end)
    button.MouseLeave:Connect(function()
        tween(glyph, { ImageColor3 = Theme.Muted }, 0.25)
    end)
    button.MouseButton1Click:Connect(function()
        self:Confirm({
            Title = "Unload?",
            Content = "This closes the menu and turns its toggles off.",
            ConfirmText = "Unload",
            Callback = function()
                self:Destroy()
            end,
        })
    end)
    self.UnloadButton = button
    self._headerExtra = 38
    minimizeButton.Position = UDim2.new(1, -14 - self._headerExtra, 0, 14)
end

-- Page titles stop short of the search box and close button.
function Window:_fitTitle(tab)
    local right = self.SearchBox and (self._searchWidth or SEARCH_WIDTH) + 72 or 56
    right += self._headerExtra or 0
    local reserve = tab._titleX + right
    tab._title.Size = UDim2.new(1, -reserve, 0, 24)
    if tab._desc then
        tab._desc.Size = UDim2.new(1, -reserve, 0, 16)
    end
end

function Window:_buildSearch(content)
    -- A recessed field: darker than the header, hairline stroke, icon
    -- inset left and a clear button that only shows while there is text.
    local holder = create("Frame", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -56 - (self._headerExtra or 0), 0, 14),
        Size = UDim2.fromOffset(SEARCH_WIDTH, 34),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 5,
        Parent = content,
    })
    holder:SetAttribute("NoDrag", true)
    local field = create("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.fromScale(0, 0.5),
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundColor3 = Theme.Background,
        BackgroundTransparency = 0.2,
        BorderSizePixel = 0,
        Parent = holder,
    })
    corner(field, UDim.new(0, 6))
    local fieldStroke = stroke(field, Theme.Stroke, 0, 1)
    local _, icon = glowIcon(field, "search", Theme.Muted, UDim2.new(0, 9, 0.5, 0))
    icon.Parent.AnchorPoint = Vector2.new(0, 0.5)
    icon.Parent.Size = UDim2.fromOffset(13, 13)
    local clear = create("ImageButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -7, 0.5, 0),
        Size = UDim2.fromOffset(14, 14),
        BackgroundTransparency = 1,
        ImageColor3 = Theme.Muted,
        Visible = false,
        Parent = field,
    })
    applyIcon(clear, "x")
    local box = create("TextBox", {
        Position = UDim2.fromOffset(28, 0),
        Size = UDim2.new(1, -52, 1, 0),
        BackgroundTransparency = 1,
        Text = "",
        PlaceholderText = "Search",
        PlaceholderColor3 = Theme.Muted,
        TextColor3 = Theme.Text,
        TextSize = 13,
        FontFace = Fonts.Regular,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ClearTextOnFocus = false,
        Parent = field,
    })
    clear.MouseEnter:Connect(function()
        tween(clear, { ImageColor3 = Theme.Text }, 0.1)
    end)
    clear.MouseLeave:Connect(function()
        tween(clear, { ImageColor3 = Theme.Muted }, 0.15)
    end)
    clear.MouseButton1Click:Connect(function()
        box.Text = ""
        box:CaptureFocus()
    end)
    box:GetPropertyChangedSignal("Text"):Connect(function()
        clear.Visible = box.Text ~= ""
    end)
    holder.MouseEnter:Connect(function()
        if not box:IsFocused() then
            tween(fieldStroke, { Color = Theme.StrokeHover }, 0.15)
        end
    end)
    holder.MouseLeave:Connect(function()
        if not box:IsFocused() then
            tween(fieldStroke, { Color = Theme.Stroke }, 0.25)
        end
    end)
    self.SearchBox = box

    -- Results float over the window under the box, like a dropdown popup.
    local rowHeight = TOUCH and 40 or 34
    local maxRows = 8
    local popup = create("Frame", {
        AnchorPoint = Vector2.new(1, 0),
        Size = UDim2.fromOffset(300, 0),
        BackgroundTransparency = 1,
        Visible = false,
        ZIndex = 45,
        Parent = self.Body,
    })
    popup:SetAttribute("NoDrag", true)
    local popupShadow = create("ImageLabel", {
        Position = UDim2.fromOffset(-18, -12),
        Size = UDim2.new(1, 36, 1, 36),
        BackgroundTransparency = 1,
        Image = Assets.Shadow,
        ImageColor3 = Color3.new(0, 0, 0),
        ImageTransparency = 1,
        ScaleType = Enum.ScaleType.Slice,
        SliceCenter = Rect.new(49, 49, 450, 450),
        Parent = popup,
    })
    local panel = create("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Theme.Background,
        BorderSizePixel = 0,
        ClipsDescendants = true,
        Parent = popup,
    })
    corner(panel, UDim.new(0, 10))
    local panelStroke = stroke(panel, Theme.Stroke, 1)
    edgeHighlight(panel)
    local list = create("ScrollingFrame", {
        Position = UDim2.fromOffset(6, 6),
        Size = UDim2.new(1, -12, 1, -12),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = TOUCH and 4 or 3,
        ScrollBarImageColor3 = Theme.Accent,
        ScrollBarImageTransparency = 0.4,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        CanvasSize = UDim2.new(),
        Parent = panel,
    })
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 2),
        Parent = list,
    })
    local noResults = label({
        Size = UDim2.new(1, 0, 0, rowHeight),
        Text = "No results",
        TextSize = 13,
        FontFace = Fonts.Regular,
        TextColor3 = Theme.Muted,
        TextXAlignment = Enum.TextXAlignment.Center,
        LayoutOrder = 0,
        Visible = false,
        Parent = list,
    })

    local rows = {}
    local results = {}
    local selected = 1
    local open = false
    local generation = 0
    local shownSize = Vector2.new(300, 0)
    local stopFollowing = nil
    local closeResults

    local function place()
        local scale = self.Scale.Scale
        local bodyPosition = self.Body.AbsolutePosition
        local bodyWidth = self.Body.AbsoluteSize.X / scale
        local right = (holder.AbsolutePosition.X + holder.AbsoluteSize.X - bodyPosition.X) / scale
        local top = (holder.AbsolutePosition.Y + holder.AbsoluteSize.Y - bodyPosition.Y) / scale + 6
        right = math.clamp(right, shownSize.X + 8, math.max(bodyWidth - 8, shownSize.X + 8))
        popup.Position = UDim2.fromOffset(right, top)
    end

    local function measure()
        local scale = self.Scale.Scale
        local bodySize = self.Body.AbsoluteSize / scale
        local below = (holder.AbsolutePosition.Y + holder.AbsoluteSize.Y - self.Body.AbsolutePosition.Y) / scale + 6
        local count = math.max(#rows, 1)
        local height = math.min(count, maxRows) * (rowHeight + 2) - 2 + 12
        height = math.max(math.min(height, bodySize.Y - below - 12), rowHeight + 12)
        local width = math.min(math.max(holder.AbsoluteSize.X / scale, 300), math.max(bodySize.X - 16, 160))
        shownSize = Vector2.new(width, height)
    end

    local function paintSelection()
        for index, row in ipairs(rows) do
            local on = index == selected
            tween(row.Button, { BackgroundTransparency = on and 0.35 or 1 }, 0.12)
            tintIcon(row.Icon, on and Theme.Accent or Theme.Muted, on, 0.12)
        end
    end

    local function keepSelectionInView()
        local rowTop = (selected - 1) * (rowHeight + 2)
        local view = list.AbsoluteWindowSize.Y / self.Scale.Scale
        local y = list.CanvasPosition.Y
        if rowTop < y then
            y = rowTop
        elseif rowTop + rowHeight > y + view then
            y = rowTop + rowHeight - view
        else
            return
        end
        list.CanvasPosition = Vector2.new(0, math.max(y, 0))
    end

    local function setOpen(value)
        if value == open then
            return
        end
        open = value
        generation += 1
        local current = generation
        if value then
            if self._closePopup and self._closePopup ~= closeResults then
                self._closePopup()
            end
            self._closePopup = closeResults
            place()
            popup.Size = UDim2.fromOffset(shownSize.X, 0)
            popup.Visible = true
            tween(popup, { Size = UDim2.fromOffset(shownSize.X, shownSize.Y) }, 0.26, Enum.EasingStyle.Quint)
            tween(panelStroke, { Transparency = 0 }, 0.12)
            tween(popupShadow, { ImageTransparency = 0.55 }, 0.26)
            if not stopFollowing then
                stopFollowing = self:_listen("Render", place)
            end
        else
            if self._closePopup == closeResults then
                self._closePopup = nil
            end
            tween(popup, { Size = UDim2.fromOffset(shownSize.X, 0) }, 0.18, Enum.EasingStyle.Quint)
            tween(popupShadow, { ImageTransparency = 1 }, 0.14)
            task.delay(0.19, function()
                if generation == current and not open then
                    popup.Visible = false
                    panelStroke.Transparency = 1
                    if stopFollowing then
                        stopFollowing()
                        stopFollowing = nil
                    end
                end
            end)
        end
    end
    closeResults = function()
        setOpen(false)
    end

    local function choose(result)
        if not result then
            return
        end
        setOpen(false)
        box.Text = ""
        if box:IsFocused() then
            box:ReleaseFocus()
        end
        self:_revealResult(result)
    end

    local function escape(text)
        return (string.gsub(string.gsub(string.gsub(text, "&", "&amp;"), "<", "&lt;"), ">", "&gt;"))
    end

    local function render(query)
        for _, row in ipairs(rows) do
            row.Button:Destroy()
        end
        table.clear(rows)
        results = self:_searchResults(query)
        selected = 1
        local accent = colorToHex(Theme.Accent)
        for index, result in ipairs(results) do
            if index > 50 then
                break
            end
            local button = create("TextButton", {
                Size = UDim2.new(1, 0, 0, rowHeight),
                BackgroundColor3 = Theme.Surface3,
                BackgroundTransparency = 1,
                Text = "",
                AutoButtonColor = false,
                LayoutOrder = index,
                Parent = list,
            })
            corner(button, UDim.new(0, 7))
            -- One line of breadcrumbs: tab, sub tab and groupbox in muted
            -- text, each split by a chevron, ending on the match in accent.
            local crumbs = create("Frame", {
                Position = UDim2.fromOffset(10, 0),
                Size = UDim2.new(1, -20, 1, 0),
                BackgroundTransparency = 1,
                ClipsDescendants = true,
                Parent = button,
            })
            create("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal,
                VerticalAlignment = Enum.VerticalAlignment.Center,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 5),
                Parent = crumbs,
            })
            local part = 0
            local firstIcon = nil
            local function crumbIcon(icon)
                if not icon then
                    return
                end
                part += 1
                local image = create("ImageLabel", {
                    Size = UDim2.fromOffset(14, 14),
                    BackgroundTransparency = 1,
                    ImageColor3 = Theme.Muted,
                    ScaleType = Enum.ScaleType.Fit,
                    LayoutOrder = part,
                    Parent = crumbs,
                })
                applyIcon(image, icon)
                firstIcon = firstIcon or image
            end
            local function crumbText(text, color, rich)
                part += 1
                return label({
                    Size = UDim2.new(0, 0, 1, 0),
                    AutomaticSize = Enum.AutomaticSize.X,
                    Text = text,
                    RichText = rich == true,
                    TextSize = 13,
                    FontFace = color and Fonts.Medium or Fonts.Regular,
                    TextColor3 = color or Theme.Muted,
                    TextTruncate = Enum.TextTruncate.None,
                    LayoutOrder = part,
                    Parent = crumbs,
                })
            end
            local function chevron()
                crumbText(">")
            end
            local tab, sub, group = result.Tab, result.Sub, result.Group
            local onTab = result.Kind == "Tab"
            local onSub = result.Kind == "Page"
            local onGroup = result.Kind == "Groupbox"
            crumbIcon(tab._iconName or "layout-grid")
            if not onTab then
                crumbText(tab.Name)
                if sub then
                    chevron()
                    crumbIcon(sub._iconName or "layers")
                    if not onSub then
                        crumbText(sub.Name)
                    end
                end
                if group and not onGroup then
                    chevron()
                    crumbText(group.Name)
                end
                if not onSub then
                    chevron()
                end
            end
            -- The match itself: accent, with the typed part in bold.
            local name = result.Name
            local stop = result.At + #query
            local marked = escape(string.sub(name, 1, result.At - 1))
                .. "<b>" .. escape(string.sub(name, result.At, stop - 1)) .. "</b>"
                .. escape(string.sub(name, stop))
            crumbText(marked, Theme.Accent, true)
            local image = firstIcon
            local isTap = tapGuard(button, function()
                return list
            end)
            button.MouseEnter:Connect(function()
                if not usingTouch() then
                    selected = index
                    paintSelection()
                end
            end)
            button.MouseButton1Click:Connect(function()
                if isTap() then
                    choose(result)
                end
            end)
            table.insert(rows, { Button = button, Icon = image })
        end
        noResults.Visible = #rows == 0
        list.CanvasSize = UDim2.fromOffset(0, math.max(#rows, 1) * (rowHeight + 2) - 2)
        list.CanvasPosition = Vector2.zero
        paintSelection()
        measure()
        if open then
            place()
            tween(popup, { Size = UDim2.fromOffset(shownSize.X, shownSize.Y) }, 0.2, Enum.EasingStyle.Quint)
        end
    end

    local function update()
        local query = string.match(string.lower(box.Text), "^%s*(.-)%s*$")
        if query == "" then
            setOpen(false)
            return
        end
        render(query)
        setOpen(true)
    end

    box.Focused:Connect(function()
        tween(fieldStroke, { Color = Theme.Accent }, 0.15)
        tween(field, { BackgroundTransparency = 0 }, 0.15)
        tween(icon, { ImageColor3 = Theme.Text }, 0.15)
        if box.Text ~= "" then
            update()
        end
    end)
    box.FocusLost:Connect(function(enterPressed)
        tween(fieldStroke, { Color = Theme.Stroke }, 0.2)
        tween(field, { BackgroundTransparency = 0.2 }, 0.2)
        tween(icon, { ImageColor3 = Theme.Muted }, 0.2)
        if enterPressed and open then
            choose(results[selected])
        end
    end)
    box:GetPropertyChangedSignal("Text"):Connect(update)
    self:_listen("Began", function(input)
        if not open then
            return
        end
        if input.KeyCode == Enum.KeyCode.Up or input.KeyCode == Enum.KeyCode.Down then
            if #rows > 0 then
                local step = input.KeyCode == Enum.KeyCode.Up and -1 or 1
                selected = math.clamp(selected + step, 1, #rows)
                paintSelection()
                keepSelectionInView()
            end
        elseif input.KeyCode == Enum.KeyCode.Escape then
            setOpen(false)
        elseif isPress(input) then
            local point = pointerPosition()
            if not pointInside(point, popup) and not pointInside(point, holder) then
                setOpen(false)
            end
        end
    end)

    local function fit()
        local width = content.AbsoluteSize.X / self.Scale.Scale
        local searchWidth = math.clamp(math.floor(width * 0.32), 110, SEARCH_WIDTH)
        holder.Size = UDim2.fromOffset(searchWidth, 34)
        if searchWidth ~= self._searchWidth then
            self._searchWidth = searchWidth
            for _, tab in ipairs(self.Tabs) do
                self:_fitTitle(tab)
            end
        end
    end
    content:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
    task.defer(fit)
end

-- Identity: the player's name and headshot shown in the sidebar and on the
-- home tab. The privacy switches hide them everywhere at once.

function Window:_trackName(textLabel, kind)
    table.insert(self._identity.Names, { Label = textLabel, Kind = kind })
    self:_renderIdentity()
end

function Window:_trackAvatar(image, placeholder)
    table.insert(self._identity.Avatars, { Image = image, Placeholder = placeholder })
    self:_renderIdentity(true)
end

function Window:_renderIdentity(instant)
    for _, entry in ipairs(self._identity.Names) do
        if entry.Kind == "User" then
            entry.Label.Text = self._hideName and "@hidden" or ("@" .. LocalPlayer.Name)
        else
            entry.Label.Text = self._hideName and "Hidden" or LocalPlayer.DisplayName
        end
    end
    local duration = instant and 0 or 0.2
    for _, entry in ipairs(self._identity.Avatars) do
        tween(entry.Image, { ImageTransparency = self._hideAvatar and 1 or 0 }, duration)
        tween(entry.Placeholder, { ImageTransparency = self._hideAvatar and 0.2 or 1 }, duration)
    end
end

function Window:SetHideName(hidden)
    self._hideName = hidden == true
    self:_renderIdentity()
end

function Window:SetHideAvatar(hidden)
    self._hideAvatar = hidden == true
    self:_renderIdentity()
end

local function avatar(window, parent, props, ringColor, ringTransparency, ringThickness)
    local holder = create("Frame", {
        BackgroundColor3 = Theme.Surface3,
        BorderSizePixel = 0,
        Parent = parent,
    })
    for key, value in pairs(props) do
        holder[key] = value
    end
    corner(holder, UDim.new(1, 0))
    stroke(holder, ringColor or Theme.Stroke, ringTransparency or 0, ringThickness or 1)
    local image = create("ImageLabel", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(LocalPlayer.UserId) .. "&w=150&h=150",
        Parent = holder,
    })
    corner(image, UDim.new(1, 0))
    local placeholder = create("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromScale(0.45, 0.45),
        BackgroundTransparency = 1,
        ImageColor3 = Theme.Muted,
        ImageTransparency = 1,
        ScaleType = Enum.ScaleType.Fit,
        Parent = holder,
    })
    applyIcon(placeholder, "user")
    window:_trackAvatar(image, placeholder)
    return holder
end

function Window:_buildProfile(sidebar)
    create("Frame", {
        AnchorPoint = Vector2.new(0.5, 1),
        Position = UDim2.new(0.5, 0, 1, -PROFILE_HEIGHT),
        Size = UDim2.new(1, -20, 0, 1),
        BackgroundColor3 = Theme.Stroke,
        BorderSizePixel = 0,
        Parent = sidebar,
    })
    local card = create("TextButton", {
        AnchorPoint = Vector2.new(0.5, 1),
        Position = UDim2.new(0.5, 0, 1, -8),
        Size = UDim2.new(1, -16, 0, PROFILE_HEIGHT - 16),
        BackgroundColor3 = Theme.Surface2,
        BackgroundTransparency = 0,
        Text = "",
        AutoButtonColor = false,
        Parent = sidebar,
    })
    corner(card, UDim.new(0, 8))
    local cardStroke = stroke(card, Theme.Stroke, 0)
    local head = avatar(self, card, {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 8, 0.5, 0),
        Size = UDim2.fromOffset(32, 32),
    })
    local online = create("Frame", {
        AnchorPoint = Vector2.new(1, 1),
        Position = UDim2.new(1, 1, 1, 1),
        Size = UDim2.fromOffset(9, 9),
        BackgroundColor3 = Theme.Success,
        BorderSizePixel = 0,
        ZIndex = 2,
        Parent = head,
    })
    corner(online, UDim.new(1, 0))
    stroke(online, Theme.Surface2, 0, 2)
    local name = label({
        Position = UDim2.new(0, 48, 0.5, -15),
        Size = UDim2.new(1, -74, 0, 15),
        TextSize = 12,
        FontFace = Fonts.Bold,
        Parent = card,
    })
    self:_trackName(name, "Display")
    local gameLabel = label({
        Position = UDim2.new(0, 48, 0.5, 1),
        Size = UDim2.new(1, -74, 0, 13),
        Text = "…",
        TextSize = 12,
        FontFace = Fonts.Regular,
        TextColor3 = Theme.Muted,
        Parent = card,
    })
    local chevron = create("ImageLabel", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -8, 0.5, 0),
        Size = UDim2.fromOffset(14, 14),
        BackgroundTransparency = 1,
        ImageColor3 = Theme.Muted,
        ScaleType = Enum.ScaleType.Fit,
        Parent = card,
    })
    applyIcon(chevron, "chevron-right")
    task.spawn(function()
        gameLabel.Text = detectGameName()
    end)
    card.MouseEnter:Connect(function()
        if usingTouch() then
            return
        end
        tween(cardStroke, { Color = Theme.StrokeHover }, 0.12)
        tween(chevron, { ImageColor3 = Theme.Text, Position = UDim2.new(1, -6, 0.5, 0) }, 0.15)
    end)
    card.MouseLeave:Connect(function()
        tween(cardStroke, { Color = Theme.Stroke }, 0.2)
        tween(chevron, { ImageColor3 = Theme.Muted, Position = UDim2.new(1, -8, 0.5, 0) }, 0.2)
    end)
    card.MouseButton1Click:Connect(function()
        if self.Home then
            self:SelectTab(self.Home)
        end
    end)
    self.Profile = card
end

-- Server actions

function Window:Rejoin()
    self:Notify({ Title = "Rejoining", Content = "Teleporting back into this server", Icon = "refresh-cw", Duration = 3 })
    task.spawn(function()
        local ok, err = pcall(function()
            if #Players:GetPlayers() <= 1 or game.JobId == "" then
                TeleportService:Teleport(game.PlaceId, LocalPlayer)
            else
                TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
            end
        end)
        if not ok then
            self:Notify({ Title = "Rejoin failed", Content = tostring(err), Type = "Error", Duration = 4 })
        end
    end)
end

local function hopServers(window, order, pick, title)
    task.spawn(function()
        local servers = fetchServers(order)
        if not servers then
            window:Notify({ Title = title .. " failed", Content = "Could not load the server list", Type = "Error", Duration = 4 })
            return
        end
        local candidates = {}
        for _, server in ipairs(servers) do
            if type(server) == "table" and server.id ~= game.JobId then
                local playing, capacity = tonumber(server.playing), tonumber(server.maxPlayers)
                if playing and capacity and playing < capacity then
                    table.insert(candidates, server)
                end
            end
        end
        local target = #candidates > 0 and pick(candidates) or nil
        if not target then
            window:Notify({ Title = title .. " failed", Content = "No other open server found", Type = "Warning", Duration = 4 })
            return
        end
        window:Notify({
            Title = title,
            Content = string.format("Joining a server with %d/%d players", target.playing, target.maxPlayers),
            Icon = "server",
            Duration = 3,
        })
        local ok, err = pcall(function()
            TeleportService:TeleportToPlaceInstance(game.PlaceId, target.id, LocalPlayer)
        end)
        if not ok then
            window:Notify({ Title = title .. " failed", Content = tostring(err), Type = "Error", Duration = 4 })
        end
    end)
end

function Window:ServerHop()
    hopServers(self, "Desc", function(list)
        return list[math.random(1, #list)]
    end, "Server hop")
end

function Window:JoinLowestServer()
    hopServers(self, "Asc", function(list)
        table.sort(list, function(a, b)
            return a.playing < b.playing
        end)
        return list[1]
    end, "Lowest server")
end

function Window:CopyToClipboard(text, what)
    local ok = copyToClipboard(text)
    self:Notify({
        Title = ok and "Copied" or "Clipboard unavailable",
        Content = ok and (what or tostring(text)) or "Your executor has no setclipboard",
        Type = ok and "Success" or "Error",
        Icon = ok and "clipboard-check" or nil,
        Duration = 2.5,
    })
    return ok
end

-- Home

-- Home reads top to bottom: a banner greeting the player, a performance card
-- with live graphs, the server and links side by side, and a status line.

-- A Home card that grows with its stacked contents.
function Window:_homeCard(parent, order)
    local card = panelCard(parent, 0, order)
    self:_glass(card)
    card.AutomaticSize = Enum.AutomaticSize.Y
    padding(card, 16, 16, 14, 14)
    create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Parent = card })
    return card
end

-- A small caps heading at the top of a Home card.
function Window:_homeCaption(parent, text, order)
    return label({
        Size = UDim2.new(1, 0, 0, 22),
        Text = string.upper(text),
        TextSize = 12,
        TextColor3 = Theme.Muted,
        TextYAlignment = Enum.TextYAlignment.Top,
        LayoutOrder = order,
        Parent = parent,
    })
end

-- A rounded chip of an icon and short text. Returns the chip, its label and
-- its icon so callers can recolour them.
function Window:_homeChip(parent, order, icon, text, color)
    local chip = create("TextButton", {
        Size = UDim2.fromOffset(0, 24),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundColor3 = Theme.Surface3,
        BackgroundTransparency = 0.2,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
        LayoutOrder = order,
        Parent = parent,
    })
    corner(chip, UDim.new(0, 6))
    local chipStroke = stroke(chip)
    padding(chip, 8, 9)
    create("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 6),
        Parent = chip,
    })
    local image = create("ImageLabel", {
        Size = UDim2.fromOffset(12, 12),
        BackgroundTransparency = 1,
        ImageColor3 = color or Theme.Muted,
        ScaleType = Enum.ScaleType.Fit,
        LayoutOrder = 1,
        Parent = chip,
    })
    applyIcon(image, icon)
    local text_ = label({
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        Text = text,
        TextSize = 12,
        TextColor3 = color or Theme.Muted,
        TextTruncate = Enum.TextTruncate.None,
        LayoutOrder = 2,
        Parent = chip,
    })
    return chip, text_, image, chipStroke
end

-- A chip that flips on press: on, it takes the accent; off, it sits muted.
function Window:_homeToggleChip(parent, order, icon, text, initial, callback)
    local chip, text_, image, chipStroke = self:_homeChip(parent, order, icon, text)
    local on = initial == true
    local function paint(duration)
        tween(chip, { BackgroundColor3 = on and Theme.Accent or Theme.Surface3, BackgroundTransparency = on and 0.85 or 0.2 }, duration)
        tween(chipStroke, { Color = on and Theme.Accent or Theme.Stroke, Transparency = on and 0.6 or 0 }, duration)
        tween(text_, { TextColor3 = on and Theme.Accent or Theme.Muted }, duration)
        tween(image, { ImageColor3 = on and Theme.Accent or Theme.Muted }, duration)
    end
    paint(0)
    chip.MouseButton1Click:Connect(function()
        on = not on
        paint(0.2)
        safeCall(callback, on)
    end)
    return chip
end

local function greeting(hour)
    if hour >= 5 and hour < 12 then
        return "Good morning"
    elseif hour >= 12 and hour < 18 then
        return "Good afternoon"
    end
    return "Good evening"
end

function Window:_homeProfile(list, opts, order)
    local banner = panelCard(list, 140, order)
    self:_glass(banner)
    banner.ClipsDescendants = true

    -- The avatar bust stands on the banner's right edge and fades in from
    -- the left, so it reads as part of the card rather than a framed photo.
    local bust = create("ImageLabel", {
        AnchorPoint = Vector2.new(1, 1),
        Position = UDim2.new(1, -16, 1, 0),
        Size = UDim2.fromOffset(140, 140),
        BackgroundTransparency = 1,
        Image = "rbxthumb://type=AvatarBust&id=" .. tostring(LocalPlayer.UserId) .. "&w=420&h=420",
        ScaleType = Enum.ScaleType.Fit,
        Parent = banner,
    })
    create("UIGradient", {
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1),
            NumberSequenceKeypoint.new(0.45, 0),
            NumberSequenceKeypoint.new(1, 0),
        }),
        Parent = bust,
    })
    local bustPlaceholder = create("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.6, 0.55),
        Size = UDim2.fromOffset(40, 40),
        BackgroundTransparency = 1,
        ImageColor3 = Theme.Muted,
        ImageTransparency = 1,
        ScaleType = Enum.ScaleType.Fit,
        Parent = bust,
    })
    applyIcon(bustPlaceholder, "user")
    self:_trackAvatar(bust, bustPlaceholder)

    local textWidth = UDim2.new(1, -190, 0, 0)
    label({
        Position = UDim2.fromOffset(22, 20),
        Size = textWidth + UDim2.fromOffset(0, 14),
        Text = string.upper(opts.Welcome or greeting(tonumber(os.date("%H")))),
        TextSize = 12,
        TextColor3 = Theme.Muted,
        Parent = banner,
    })
    local nameLabel = label({
        Position = UDim2.fromOffset(22, 35),
        Size = textWidth + UDim2.fromOffset(0, 32),
        TextSize = 26,
        FontFace = Fonts.Bold,
        Parent = banner,
    })
    self:_trackName(nameLabel, "Display")
    local userLabel = label({
        Position = UDim2.fromOffset(22, 67),
        Size = textWidth + UDim2.fromOffset(0, 16),
        TextSize = 13,
        FontFace = Fonts.Regular,
        TextColor3 = Theme.Muted,
        Parent = banner,
    })
    self:_trackName(userLabel, "User")

    -- Chips along the bottom: tier, time left, then the privacy toggles.
    local chips = create("Frame", {
        Position = UDim2.new(0, 22, 1, -40),
        Size = UDim2.new(1, -44, 0, 24),
        BackgroundTransparency = 1,
        Parent = banner,
    })
    create("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 6),
        Parent = chips,
    })
    local tier = opts.Tier
    if tier == nil then
        tier = "Free"
    end
    if tier then
        local tierChip, tierText, tierIcon = self:_homeChip(chips, 1, opts.TierIcon or self._logoIcon, tostring(tier), Theme.Accent)
        tierChip.Active = false
        tierText.FontFace = Fonts.Bold
        tierIcon.Size = UDim2.fromOffset(13, 13)
        self.TierLabel = tierText
    end
    local expiryChip, expiryText = self:_homeChip(chips, 2, "clock", "")
    expiryChip.Active = false
    expiryChip.Visible = false
    self:_homeToggleChip(chips, 3, "eye-off", "Name", self._hideName, function(on)
        self:SetHideName(on)
    end)
    self:_homeToggleChip(chips, 4, "user-x", "Avatar", self._hideAvatar, function(on)
        self:SetHideAvatar(on)
    end)

    return function()
        local value = opts.Expiry
        if type(value) == "function" then
            local ok, result = pcall(value)
            value = ok and result or nil
        end
        if type(value) == "number" then
            local left = value - os.time()
            expiryText.Text = left > 0 and (formatDuration(left) .. " left") or "Expired"
        elseif value ~= nil then
            expiryText.Text = tostring(value)
        end
        expiryChip.Visible = expiryText.Text ~= ""
    end
end

-- A large live readout with a short bar history under it. Returns the value
-- label and a push(value, color) that adds a sample.
function Window:_homeGraph(parent, order, icon, title, ceiling, unit)
    -- Reads like a perf overlay: name and min/avg/max on one line, the
    -- reading under it, and a dense history strip tinted by health.
    local cell = create("Frame", {
        BackgroundTransparency = 1,
        LayoutOrder = order,
        Parent = parent,
    })
    label({
        Size = UDim2.new(0.4, 0, 0, 14),
        Text = title,
        TextSize = 12,
        TextColor3 = Theme.Muted,
        Parent = cell,
    })
    local range = label({
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, 0, 0, 0),
        Size = UDim2.new(0.6, 0, 0, 14),
        Text = "",
        TextSize = 12,
        TextColor3 = Theme.Muted,
        TextXAlignment = Enum.TextXAlignment.Right,
        RichText = true,
        Parent = cell,
    })
    local value = label({
        Position = UDim2.fromOffset(0, 15),
        Size = UDim2.new(1, 0, 0, 26),
        Text = "…",
        TextSize = 22,
        FontFace = Fonts.Bold,
        RichText = true,
        Parent = cell,
    })
    local track = create("Frame", {
        Position = UDim2.fromOffset(0, 46),
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundTransparency = 1,
        ClipsDescendants = true,
        Parent = cell,
    })
    create("Frame", {
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.fromScale(0, 1),
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = Theme.Stroke,
        BorderSizePixel = 0,
        Parent = track,
    })
    local columns = create("Frame", {
        Size = UDim2.new(1, 0, 1, -1),
        BackgroundTransparency = 1,
        Parent = track,
    })
    create("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Bottom,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 1),
        Parent = columns,
    })
    local COUNT = 48
    local bars, samples = {}, {}
    for index = 1, COUNT do
        bars[index] = create("Frame", {
            Size = UDim2.new(1 / COUNT, -1, 0, 0),
            BackgroundColor3 = Theme.Muted,
            BorderSizePixel = 0,
            LayoutOrder = index,
            Parent = columns,
        })
    end
    local muted = "#" .. Theme.Muted:ToHex()
    local function setValue(sample)
        value.Text = ('%d<font size="13" color="%s"> %s</font>'):format(sample, muted, unit or "")
    end
    local function push(sample, color)
        setValue(sample)
        table.insert(samples, sample)
        if #samples > COUNT then
            table.remove(samples, 1)
        end
        local top, low, sum = ceiling or 1, math.huge, 0
        for _, s in ipairs(samples) do
            top = math.max(top, s)
            low = math.min(low, s)
            sum += s
        end
        local average = math.floor(sum / #samples + 0.5)
        if cell.AbsoluteSize.X / self.Scale.Scale < 220 then
            range.Text = ('avg <font color="#%s">%d</font>'):format(Theme.Text:ToHex(), average)
        else
            range.Text = ('min <font color="#%s">%d</font>   avg <font color="#%s">%d</font>   max <font color="#%s">%d</font>'):format(
                Theme.Text:ToHex(), low, Theme.Text:ToHex(), average, Theme.Text:ToHex(), math.max(table.unpack(samples)))
        end
        local offset = COUNT - #samples
        for index, bar in ipairs(bars) do
            local s = samples[index - offset]
            local age = COUNT - index
            tween(bar, {
                Size = UDim2.new(1 / COUNT, -1, s and math.max(s / top, 0.04) or 0, 0),
                BackgroundColor3 = color,
                -- Older samples fade so the strip reads left-to-right as time.
                BackgroundTransparency = s and (age == 0 and 0 or 0.45 + 0.35 * age / COUNT) or 1,
            }, 0.3, Enum.EasingStyle.Quint)
        end
    end
    return value, push
end

-- A small figure: value over a quiet caption.
function Window:_homeFigure(parent, order, title)
    local cell = create("Frame", {
        BackgroundTransparency = 1,
        LayoutOrder = order,
        Parent = parent,
    })
    local value = label({
        Size = UDim2.new(1, -8, 0, 20),
        Text = "…",
        TextSize = 15,
        FontFace = Fonts.Bold,
        RichText = true,
        Parent = cell,
    })
    label({
        Position = UDim2.fromOffset(0, 21),
        Size = UDim2.new(1, -8, 0, 14),
        Text = title,
        TextSize = 12,
        TextColor3 = Theme.Muted,
        Parent = cell,
    })
    return value
end

-- A square tile button: an icon over a short label.
function Window:_homeAction(parent, order, icon, text, callback)
    local button = create("TextButton", {
        BackgroundColor3 = Theme.Surface3,
        BackgroundTransparency = 0.5,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
        ClipsDescendants = true,
        LayoutOrder = order,
        Parent = parent,
    })
    corner(button, UDim.new(0, 8))
    local buttonStroke = stroke(button)
    local image = create("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0),
        Position = UDim2.new(0.5, 0, 0, 11),
        Size = UDim2.fromOffset(16, 16),
        BackgroundTransparency = 1,
        ImageColor3 = Theme.Text,
        ScaleType = Enum.ScaleType.Fit,
        Parent = button,
    })
    applyIcon(image, icon)
    label({
        Position = UDim2.new(0, 4, 0, 32),
        Size = UDim2.new(1, -8, 0, 14),
        Text = text,
        TextSize = 12,
        TextColor3 = Theme.Muted,
        TextXAlignment = Enum.TextXAlignment.Center,
        Parent = button,
    })
    button.MouseEnter:Connect(function()
        tween(button, { BackgroundTransparency = 0 }, 0.15, Enum.EasingStyle.Quint)
        tween(buttonStroke, { Color = Theme.StrokeHover }, 0.15)
        tween(image, { ImageColor3 = Theme.Accent }, 0.15)
    end)
    button.MouseLeave:Connect(function()
        tween(button, { BackgroundTransparency = 0.5 }, 0.25, Enum.EasingStyle.Quint)
        tween(buttonStroke, { Color = Theme.Stroke }, 0.25)
        tween(image, { ImageColor3 = Theme.Text }, 0.25)
    end)
    button.MouseButton1Click:Connect(function()
        ripple(button)
        safeCall(callback)
    end)
    return button
end

function Window:_homeGame(parent, order, confirm)
    local card = self:_homeCard(parent, order)
    local head = create("Frame", {
        Size = UDim2.new(1, 0, 0, 46),
        BackgroundTransparency = 1,
        LayoutOrder = 1,
        Parent = card,
    })
    local icon = create("ImageLabel", {
        Size = UDim2.fromOffset(44, 44),
        BackgroundColor3 = Theme.Surface3,
        BorderSizePixel = 0,
        Image = "rbxthumb://type=GameIcon&id=" .. tostring(game.GameId) .. "&w=150&h=150",
        Parent = head,
    })
    corner(icon, UDim.new(0, 10))
    stroke(icon)
    local gameName = label({
        Position = UDim2.fromOffset(56, 3),
        Size = UDim2.new(1, -56, 0, 20),
        Text = "Loading",
        TextSize = 15,
        FontFace = Fonts.Bold,
        Parent = head,
    })
    local detail = label({
        Position = UDim2.fromOffset(56, 24),
        Size = UDim2.new(1, -56, 0, 16),
        Text = "",
        TextSize = 12,
        FontFace = Fonts.Regular,
        TextColor3 = Theme.Muted,
        Parent = head,
    })
    local owner = nil
    task.spawn(function()
        local info = fetchGameInfo()
        gameName.Text = info and info.Name or detectGameName()
        owner = info and type(info.Creator) == "table" and info.Creator.Name or nil
    end)

    local actions = create("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        LayoutOrder = 2,
        Parent = card,
    })
    padding(actions, 0, 0, 12, 0)
    create("UIGridLayout", {
        CellPadding = UDim2.fromOffset(6, 6),
        CellSize = UDim2.new(0.25, -5, 0, 54),
        SortOrder = Enum.SortOrder.LayoutOrder,
        Parent = actions,
    })
    -- One stray tap would leave the server, so each of these asks first.
    local function leave(title, content, go)
        return function()
            if not confirm then
                go()
                return
            end
            self:Confirm({ Title = title, Content = content, ConfirmText = "Leave", Callback = go })
        end
    end
    self:_homeAction(actions, 1, "refresh-cw", "Rejoin", leave("Rejoin?", "You will leave and join this server again.", function()
        self:Rejoin()
    end))
    self:_homeAction(actions, 2, "shuffle", "Hop", leave("Server hop?", "You will leave for a random server.", function()
        self:ServerHop()
    end))
    self:_homeAction(actions, 3, "users", "Lowest", leave("Join smallest server?", "You will leave for the server with the fewest players.", function()
        self:JoinLowestServer()
    end))
    self:_homeAction(actions, 4, "copy", "Job ID", function()
        self:CopyToClipboard(game.JobId, "Job ID")
    end)

    label({
        Size = UDim2.new(1, 0, 0, 26),
        Text = "Job " .. shortId(game.JobId) .. "  ·  Place " .. tostring(game.PlaceId),
        TextSize = 12,
        FontFace = Fonts.Regular,
        TextColor3 = Theme.Muted,
        TextYAlignment = Enum.TextYAlignment.Bottom,
        LayoutOrder = 3,
        Parent = card,
    })

    -- The detail line keeps the player count live.
    return function()
        local count = #Players:GetPlayers() .. "/" .. Players.MaxPlayers .. " players"
        detail.Text = owner and ("by " .. owner .. "  ·  " .. count) or count
    end
end

-- One row of the links card: icon, title and text, and a round icon button.
function Window:_homeLink(card, order, icon, title, text, buttonIcon, callback)
    local row = create("Frame", {
        Size = UDim2.new(1, 0, 0, 46),
        BackgroundTransparency = 1,
        LayoutOrder = order,
        Parent = card,
    })
    create("Frame", {
        Name = "Rule",
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = Theme.Stroke,
        BorderSizePixel = 0,
        Parent = row,
    })
    local holder = glowIcon(row, icon, Theme.Accent, UDim2.new(0, 0, 0.5, 0))
    holder.Size = UDim2.fromOffset(16, 16)
    local titleLabel = label({
        Position = UDim2.fromOffset(28, 6),
        Size = UDim2.new(1, -68, 0, 18),
        Text = title,
        TextSize = 13,
        Parent = row,
    })
    local textLabel = label({
        Position = UDim2.fromOffset(28, 24),
        Size = UDim2.new(1, -68, 0, 15),
        Text = text,
        TextSize = 12,
        FontFace = Fonts.Regular,
        TextColor3 = Theme.Muted,
        Parent = row,
    })
    local button = create("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, 0, 0.5, 0),
        Size = UDim2.fromOffset(30, 30),
        BackgroundColor3 = Theme.Surface3,
        BackgroundTransparency = 0.5,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
        Parent = row,
    })
    corner(button, UDim.new(0, 8))
    local buttonStroke = stroke(button)
    local image = create("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(14, 14),
        BackgroundTransparency = 1,
        ImageColor3 = Theme.Muted,
        ScaleType = Enum.ScaleType.Fit,
        Parent = button,
    })
    applyIcon(image, buttonIcon)
    button.MouseEnter:Connect(function()
        tween(button, { BackgroundTransparency = 0 }, 0.15, Enum.EasingStyle.Quint)
        tween(buttonStroke, { Color = Theme.StrokeHover }, 0.15)
        tween(image, { ImageColor3 = Theme.Accent }, 0.15)
    end)
    button.MouseLeave:Connect(function()
        tween(button, { BackgroundTransparency = 0.5 }, 0.25, Enum.EasingStyle.Quint)
        tween(buttonStroke, { Color = Theme.Stroke }, 0.25)
        tween(image, { ImageColor3 = Theme.Muted }, 0.25)
    end)
    button.MouseButton1Click:Connect(function()
        safeCall(callback)
    end)
    return row, titleLabel, textLabel
end

-- Builds the links card into parent, or nothing when there are no links and
-- the feature list is off. Returns the card (or nil) and the feature refresh.
function Window:_homeLinks(parent, opts, order)
    local links = {}
    if opts.Discord then
        table.insert(links, {
            Icon = opts.DiscordIcon or "message-circle",
            Title = opts.DiscordTitle or "Community",
            Text = opts.Discord,
        })
    end
    if opts.Website then
        table.insert(links, {
            Icon = opts.WebsiteIcon or "globe",
            Title = opts.WebsiteTitle or "Website",
            Text = opts.Website,
        })
    end
    for _, link in ipairs(opts.Links or {}) do
        table.insert(links, link)
    end
    local features = opts.Features
    if #links == 0 and features == false then
        return nil, function() end
    end
    local card = self:_homeCard(parent, order)
    self:_homeCaption(card, #links > 0 and "Links" or "Script", 0)
    for index, link in ipairs(links) do
        local action = type(link.Callback) == "function"
        self:_homeLink(card, index, link.Icon or "link", link.Title or "", link.Text or "", action and "arrow-up-right" or "copy", function()
            if action then
                safeCall(link.Callback)
            else
                self:CopyToClipboard(link.Copy or link.Text, link.Title)
            end
        end)
    end
    local refresh = function() end
    if features ~= false then
        if type(features) == "table" then
            self._featuresTitle = features.Title
            self._features = features.List or (#features > 0 and features or nil)
        end
        local _, _, text_ = self:_homeLink(card, 100,
            type(features) == "table" and features.Icon or "list-checks",
            type(features) == "table" and features.Title or "Feature list",
            "", "chevron-right", function()
                self:ShowFeatures()
            end)
        refresh = function()
            local desc = type(features) == "table" and features.Desc
            text_.Text = desc or (self:_featureSummary())
        end
        task.defer(refresh)
    end
    -- The first row needs no rule above it.
    local first = nil
    for _, child in ipairs(card:GetChildren()) do
        if child:IsA("Frame") and child:FindFirstChild("Rule") and (not first or child.LayoutOrder < first.LayoutOrder) then
            first = child
        end
    end
    if first then
        first.Rule.Visible = false
    end
    return card, refresh
end

-- A quiet status line under the cards: executor support on the left, the
-- hide key on the right.
function Window:_homeExecutor(list, opts, order)
    local line = create("Frame", {
        Size = UDim2.new(1, 0, 0, 26),
        BackgroundTransparency = 1,
        LayoutOrder = order,
        Parent = list,
    })
    local executor, supported, message = executorReport(opts)
    local dot = create("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 4, 0.5, 0),
        Size = UDim2.fromOffset(7, 7),
        BackgroundColor3 = supported and Theme.Success or Theme.Warning,
        BorderSizePixel = 0,
        Parent = line,
    })
    corner(dot, UDim.new(1, 0))
    local left = create("Frame", {
        Position = UDim2.fromOffset(18, 0),
        Size = UDim2.new(1, -170, 1, 0),
        BackgroundTransparency = 1,
        ClipsDescendants = true,
        Parent = line,
    })
    create("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 8),
        Parent = left,
    })
    label({
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        Text = executor,
        TextSize = 12,
        TextTruncate = Enum.TextTruncate.None,
        LayoutOrder = 1,
        Parent = left,
    })
    label({
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        Text = message,
        TextSize = 12,
        FontFace = Fonts.Regular,
        TextColor3 = supported and Theme.Muted or Theme.Warning,
        TextTruncate = Enum.TextTruncate.None,
        LayoutOrder = 2,
        Parent = left,
    })

    local hint = create("Frame", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -2, 0.5, 0),
        Size = UDim2.fromOffset(0, 22),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1,
        Parent = line,
    })
    create("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 6),
        Parent = hint,
    })
    label({
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        Text = TOUCH and "Minimize, then tap the pill to return" or "Hide with",
        TextSize = 12,
        FontFace = Fonts.Regular,
        TextColor3 = Theme.Muted,
        TextTruncate = Enum.TextTruncate.None,
        LayoutOrder = 1,
        Parent = hint,
    })
    local chip = create("Frame", {
        Size = UDim2.fromOffset(0, 20),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundColor3 = Theme.Surface3,
        BorderSizePixel = 0,
        LayoutOrder = 2,
        Visible = not TOUCH,
        Parent = hint,
    })
    corner(chip, UDim.new(0, 5))
    stroke(chip)
    padding(chip, 6, 6)
    self._keyChipLabel = label({
        Size = UDim2.new(0, 0, 1, 0),
        AutomaticSize = Enum.AutomaticSize.X,
        Text = keyName(self.Keybind),
        TextSize = 12,
        FontFace = Fonts.Bold,
        TextTruncate = Enum.TextTruncate.None,
        Parent = chip,
    })
    -- The status text takes whatever the hint leaves; when that is too little
    -- to read, the hint goes.
    local function fitLine()
        local scale = self.Scale.Scale
        local hintWidth = hint.AbsoluteSize.X / scale
        hint.Visible = line.AbsoluteSize.X / scale - hintWidth >= 220
        left.Size = UDim2.new(1, hint.Visible and -(hintWidth + 28) or -18, 1, 0)
    end
    line:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitLine)
    hint:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitLine)
    task.defer(fitLine)
end

-- Feature list: every control the script adds, grouped by tab, or a list the
-- script writes itself. Items that match a control jump to it when picked.

Window._featureKinds = {
    Toggle = true,
    Slider = true,
    Dropdown = true,
    Input = true,
    Keybind = true,
    ColorPicker = true,
    Stepper = true,
    Button = true,
    ButtonRow = true,
    OrderList = true,
}

function Window:_featureGroups()
    local found, byName = {}, {}
    for _, tab in ipairs(self.Tabs) do
        if tab ~= self.Home and tab._userVisible ~= false then
            local group = { Name = tab.Name, Icon = tab._iconName, Items = {} }
            for _, page in ipairs(tab._subTabs or { tab }) do
                local sub = page._isSubTab and page or nil
                local function add(name, element, box, path)
                    if type(name) ~= "string" or name == "" then
                        return
                    end
                    local item = {
                        Name = name,
                        Kind = element._type == "ButtonRow" and "Button" or element._type,
                        Path = path,
                        Result = { Tab = tab, Sub = sub, Target = element, Group = box },
                    }
                    table.insert(group.Items, item)
                    byName[string.lower(name)] = byName[string.lower(name)] or item
                end
                local function addElement(element, box, path)
                    if element._destroyed or not self._featureKinds[element._type] or (element._isShown and not element:_isShown()) then
                        return
                    end
                    if element._type == "ButtonRow" and element.Buttons then
                        for _, button in ipairs(element.Buttons) do
                            add(button.Label.Text, element, box, path)
                        end
                    else
                        add(element._searchName, element, box, path)
                    end
                end
                if not page._noSearch then
                    for _, element in ipairs(page._items or {}) do
                        addElement(element, nil, sub and sub.Name or nil)
                    end
                    for _, box in ipairs(page._groupboxes or {}) do
                        if box._userVisible ~= false and not box._manager then
                            for _, element in ipairs(box._items) do
                                addElement(element, box, sub and (sub.Name .. "  ›  " .. box.Name) or box.Name)
                            end
                        end
                    end
                end
            end
            if #group.Items > 0 then
                table.insert(found, group)
            end
        end
    end
    local custom = self._features
    if type(custom) ~= "table" then
        return found
    end
    -- A written list: groups of items, or bare items, which gather into one
    -- group where the first one appears.
    local function customItem(entry)
        if type(entry) ~= "table" then
            entry = { Name = entry }
        end
        local name = tostring(entry.Name or entry.Title or entry[1] or "")
        local link = byName[string.lower(name)]
        return {
            Name = name,
            Desc = entry.Desc or entry.Description,
            Tag = entry.Tag,
            Icon = entry.Icon,
            Kind = link and link.Kind,
            Path = link and link.Path,
            Result = link and link.Result,
            Callback = entry.Callback,
        }
    end
    local groups, loose = {}, nil
    for _, entry in ipairs(custom) do
        if type(entry) == "table" and type(entry.Items) == "table" then
            local group = { Name = tostring(entry.Name or entry.Title or "Features"), Icon = entry.Icon, Items = {} }
            for _, item in ipairs(entry.Items) do
                table.insert(group.Items, customItem(item))
            end
            table.insert(groups, group)
        else
            if not loose then
                loose = { Name = self._featuresTitle or "Features", Items = {} }
                table.insert(groups, loose)
            end
            table.insert(loose.Items, customItem(entry))
        end
    end
    return groups
end

function Window:_featureSummary()
    local groups = self:_featureGroups()
    local count = 0
    for _, group in ipairs(groups) do
        count += #group.Items
    end
    local text = count .. (count == 1 and " feature" or " features")
    if type(self._features) ~= "table" and #groups > 0 then
        text ..= " across " .. #groups .. (#groups == 1 and " tab" or " tabs")
    end
    return text, groups, count
end

-- Opens the feature list over the window. Search filters it; picking an item
-- linked to a control closes the list and jumps to that control.
function Window:ShowFeatures()
    if self._dialog then
        self._dialog.Close()
    end
    local summary, groups, total = self:_featureSummary()
    local PAD = 16
    local ROW = TOUCH and 44 or 38
    local body = self.Body

    local overlay = create("TextButton", {
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Color3.new(0, 0, 0),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
        ZIndex = 40,
        Parent = body,
    })
    -- A canvas group so the whole list fades as one on open and close.
    local card_ = create("CanvasGroup", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 10),
        Size = UDim2.fromOffset(420, 460),
        BackgroundColor3 = Theme.Background,
        BorderSizePixel = 0,
        GroupTransparency = 1,
        Active = true,
        Parent = overlay,
    })
    corner(card_, UDim.new(0, 12))
    local cardStroke = stroke(card_, Theme.Stroke, 1)
    local cardScale = create("UIScale", { Scale = 0.94, Parent = card_ })
    local function fit()
        local scale = self.Scale.Scale
        local size = body.AbsoluteSize / scale
        card_.Size = UDim2.fromOffset(math.min(440, size.X - 24), math.min(480, size.Y - 24))
    end
    fit()
    local fitConnection = body:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

    local iconHolder = glowIcon(card_, "list-checks", Theme.Accent, UDim2.new(0, PAD, 0, PAD + 10))
    iconHolder.Size = UDim2.fromOffset(18, 18)
    label({
        Position = UDim2.fromOffset(PAD + 28, PAD),
        Size = UDim2.new(1, -(PAD * 2 + 28 + 36), 0, 18),
        Text = self._featuresTitle or "Features",
        TextSize = 15,
        Parent = card_,
    })
    label({
        Position = UDim2.fromOffset(PAD + 28, PAD + 19),
        Size = UDim2.new(1, -(PAD * 2 + 28 + 36), 0, 14),
        Text = summary,
        TextSize = 12,
        FontFace = Fonts.Regular,
        TextColor3 = Theme.Muted,
        Parent = card_,
    })
    local closeButton = create("TextButton", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -(PAD - 6), 0, PAD - 6),
        Size = TOUCH and UDim2.fromOffset(40, 40) or UDim2.fromOffset(32, 32),
        BackgroundColor3 = Theme.Surface3,
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
        Parent = card_,
    })
    corner(closeButton, UDim.new(0, 8))
    local closeIcon = create("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(16, 16),
        BackgroundTransparency = 1,
        ImageColor3 = Theme.Muted,
        ScaleType = Enum.ScaleType.Fit,
        Parent = closeButton,
    })
    applyIcon(closeIcon, "x")
    if closeIcon.Image == "" then
        closeIcon:Destroy()
        label({ Size = UDim2.fromScale(1, 1), Text = "×", TextSize = 20, TextColor3 = Theme.Muted, TextXAlignment = Enum.TextXAlignment.Center, Parent = closeButton })
    end
    closeButton.MouseEnter:Connect(function()
        tween(closeButton, { BackgroundTransparency = 0.5 }, 0.12)
    end)
    closeButton.MouseLeave:Connect(function()
        tween(closeButton, { BackgroundTransparency = 1 }, 0.2)
    end)

    local top = PAD + 44
    local searchHolder = create("Frame", {
        Position = UDim2.fromOffset(PAD, top),
        Size = UDim2.new(1, -PAD * 2, 0, TOUCH and 36 or 32),
        BackgroundColor3 = Theme.Surface,
        BorderSizePixel = 0,
        Parent = card_,
    })
    corner(searchHolder, UDim.new(0, 7))
    local searchStroke = stroke(searchHolder)
    local _, searchIcon = glowIcon(searchHolder, "search", Theme.Muted, UDim2.new(0, 10, 0.5, 0))
    searchIcon.Parent.Size = UDim2.fromOffset(14, 14)
    local searchBox = create("TextBox", {
        Position = UDim2.fromOffset(32, 0),
        Size = UDim2.new(1, -40, 1, 0),
        BackgroundTransparency = 1,
        Text = "",
        PlaceholderText = "Search features",
        PlaceholderColor3 = Theme.Muted,
        TextColor3 = Theme.Text,
        TextSize = 13,
        FontFace = Fonts.Regular,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ClearTextOnFocus = false,
        Parent = searchHolder,
    })
    searchBox.Focused:Connect(function()
        tween(searchStroke, { Color = Theme.StrokeHover }, 0.15)
        tween(searchIcon, { ImageColor3 = Theme.Accent }, 0.15)
    end)
    searchBox.FocusLost:Connect(function()
        tween(searchStroke, { Color = Theme.Stroke }, 0.2)
        tween(searchIcon, { ImageColor3 = Theme.Muted }, 0.2)
    end)
    top += (TOUCH and 36 or 32) + 10

    local scroller = create("ScrollingFrame", {
        Position = UDim2.fromOffset(PAD, top),
        Size = UDim2.new(1, -PAD * 2 + 6, 1, -(top + PAD - 4)),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = TOUCH and 4 or 3,
        ScrollBarImageColor3 = Theme.Accent,
        ScrollBarImageTransparency = 0.4,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        CanvasSize = UDim2.new(),
        Parent = card_,
    })
    local content = create("Frame", {
        Size = UDim2.new(1, -10, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Parent = scroller,
    })
    local layout = create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 2),
        Parent = content,
    })
    -- Canvas sized by hand, as elsewhere, so it scrolls under UIScale.
    layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        scroller.CanvasSize = UDim2.fromOffset(0, layout.AbsoluteContentSize.Y / self.Scale.Scale + 4)
    end)
    local noResults = label({
        Size = UDim2.new(1, 0, 0, 60),
        Text = total == 0 and "No features yet" or "No matches",
        TextSize = 13,
        FontFace = Fonts.Regular,
        TextColor3 = Theme.Muted,
        TextXAlignment = Enum.TextXAlignment.Center,
        LayoutOrder = 0,
        Visible = total == 0,
        Parent = content,
    })

    local dialog = {}
    local closed = false
    local stopEscape = nil
    function dialog.Close()
        if closed then
            return
        end
        closed = true
        if self._dialog == dialog then
            self._dialog = nil
        end
        fitConnection:Disconnect()
        if stopEscape then
            -- Deferred: Close can run from inside the input dispatch loop.
            task.defer(stopEscape)
        end
        if searchBox:IsFocused() then
            searchBox:ReleaseFocus()
        end
        tween(overlay, { BackgroundTransparency = 1 }, 0.18)
        tween(card_, { Position = UDim2.new(0.5, 0, 0.5, 8), GroupTransparency = 1 }, 0.18, Enum.EasingStyle.Quint)
        tween(cardScale, { Scale = 0.96 }, 0.18, Enum.EasingStyle.Quint)
        tween(cardStroke, { Transparency = 1 }, 0.12)
        task.delay(0.2, function()
            overlay:Destroy()
        end)
    end

    local sections = {}
    local order = 0
    for _, group in ipairs(groups) do
        order += 1
        local header = create("Frame", {
            Size = UDim2.new(1, 0, 0, 30),
            BackgroundTransparency = 1,
            LayoutOrder = order,
            Parent = content,
        })
        local headIcon = glowIcon(header, group.Icon or "layout-grid", Theme.Accent, UDim2.new(0, 2, 0, 18))
        headIcon.Size = UDim2.fromOffset(14, 14)
        label({
            Position = UDim2.fromOffset(24, 10),
            Size = UDim2.new(1, -70, 0, 16),
            Text = string.upper(group.Name),
            TextSize = 12,
            TextColor3 = Theme.Muted,
            Parent = header,
        })
        local countLabel = label({
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -4, 0, 10),
            Size = UDim2.new(0, 40, 0, 16),
            Text = tostring(#group.Items),
            TextSize = 12,
            TextColor3 = Theme.Muted,
            TextXAlignment = Enum.TextXAlignment.Right,
            Parent = header,
        })
        local section = { Header = header, Count = countLabel, Rows = {} }
        for _, item in ipairs(group.Items) do
            order += 1
            local sub = item.Desc or item.Path
            local clickable = item.Result ~= nil or type(item.Callback) == "function"
            local row = create("TextButton", {
                Size = UDim2.new(1, 0, 0, sub and ROW + 4 or ROW - 4),
                BackgroundColor3 = Theme.Surface2,
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                Text = "",
                AutoButtonColor = false,
                LayoutOrder = order,
                Parent = content,
            })
            corner(row, UDim.new(0, 8))
            local rowIcon = glowIcon(row, item.Icon or self._searchIcons[item.Kind] or "check", Theme.Muted, UDim2.new(0, 10, 0.5, 0))
            rowIcon.Size = UDim2.fromOffset(14, 14)
            local right = 12 + (clickable and 22 or 0)
            local tag
            if item.Tag then
                tag = create("Frame", {
                    AnchorPoint = Vector2.new(1, 0.5),
                    Position = UDim2.new(1, -(clickable and 30 or 10), 0.5, 0),
                    Size = UDim2.fromOffset(0, 20),
                    AutomaticSize = Enum.AutomaticSize.X,
                    BackgroundColor3 = Theme.Accent,
                    BackgroundTransparency = 0.85,
                    BorderSizePixel = 0,
                    Parent = row,
                })
                corner(tag, UDim.new(0, 5))
                padding(tag, 7, 7)
                label({
                    Size = UDim2.new(0, 0, 1, 0),
                    AutomaticSize = Enum.AutomaticSize.X,
                    Text = tostring(item.Tag),
                    TextSize = 12,
                    TextColor3 = Theme.Accent,
                    TextTruncate = Enum.TextTruncate.None,
                    Parent = tag,
                })
            end
            local nameLabel = label({
                Position = UDim2.fromOffset(34, sub and 5 or 0),
                Size = UDim2.new(1, -(34 + right), 0, sub and 18 or ROW - 4),
                Text = item.Name,
                TextSize = 13,
                Parent = row,
            })
            local subLabel
            if sub then
                subLabel = label({
                    Position = UDim2.fromOffset(34, 23),
                    Size = UDim2.new(1, -(34 + right), 0, 14),
                    Text = sub,
                    TextSize = 12,
                    FontFace = Fonts.Regular,
                    TextColor3 = Theme.Muted,
                    Parent = row,
                })
            end
            if tag then
                local function reserveTag()
                    local width = 34 + right + tag.AbsoluteSize.X / self.Scale.Scale + 8
                    nameLabel.Size = UDim2.new(1, -width, 0, nameLabel.Size.Y.Offset)
                    if subLabel then
                        subLabel.Size = UDim2.new(1, -width, 0, 14)
                    end
                end
                tag:GetPropertyChangedSignal("AbsoluteSize"):Connect(reserveTag)
                task.defer(reserveTag)
            end
            if clickable then
                local go = create("ImageLabel", {
                    AnchorPoint = Vector2.new(1, 0.5),
                    Position = UDim2.new(1, -10, 0.5, 0),
                    Size = UDim2.fromOffset(14, 14),
                    BackgroundTransparency = 1,
                    ImageColor3 = Theme.Muted,
                    ImageTransparency = 0.4,
                    ScaleType = Enum.ScaleType.Fit,
                    Parent = row,
                })
                applyIcon(go, "arrow-up-right")
            end
            local isTap = tapGuard(row, function()
                return scroller
            end)
            row.MouseEnter:Connect(function()
                if not usingTouch() then
                    tween(row, { BackgroundTransparency = 0.3 }, 0.12)
                end
            end)
            row.MouseLeave:Connect(function()
                tween(row, { BackgroundTransparency = 1 }, 0.2)
            end)
            row.MouseButton1Click:Connect(function()
                if not clickable or not isTap() then
                    return
                end
                dialog.Close()
                if item.Result then
                    self:_revealResult(item.Result)
                end
                safeCall(item.Callback)
            end)
            table.insert(section.Rows, { Frame = row, Key = string.lower(item.Name .. " " .. (sub or "")) })
        end
        table.insert(sections, section)
    end

    searchBox:GetPropertyChangedSignal("Text"):Connect(function()
        local query = string.lower(searchBox.Text)
        local any = false
        for _, section in ipairs(sections) do
            local shown = 0
            for _, row in ipairs(section.Rows) do
                local match = query == "" or string.find(row.Key, query, 1, true) ~= nil
                row.Frame.Visible = match
                if match then
                    shown += 1
                end
            end
            section.Header.Visible = shown > 0
            section.Count.Text = tostring(shown)
            any = any or shown > 0
        end
        noResults.Visible = not any
        scroller.CanvasPosition = Vector2.zero
    end)
    closeButton.MouseButton1Click:Connect(dialog.Close)
    overlay.MouseButton1Click:Connect(dialog.Close)
    stopEscape = self:_listen("Began", function(input)
        if input.KeyCode == Enum.KeyCode.Escape then
            dialog.Close()
        end
    end)

    self._dialog = dialog
    tween(overlay, { BackgroundTransparency = 0.45 }, 0.25)
    tween(card_, { Position = UDim2.fromScale(0.5, 0.5), GroupTransparency = 0 }, 0.3, Enum.EasingStyle.Quint)
    tween(cardScale, { Scale = 1 }, 0.4, Enum.EasingStyle.Back)
    return dialog
end

function Window:_homeStats(list, opts, order, tab)
    local show = opts.Stats or { "Memory", "Execs", "Session", "FPS", "Ping" }
    -- FPS and ping get large readouts with a bar history; every other stat
    -- is a small figure in the row under them.
    local card = self:_homeCard(list, order)
    local graphs = create("Frame", {
        Size = UDim2.new(1, 0, 0, 76),
        BackgroundTransparency = 1,
        LayoutOrder = 1,
        Parent = card,
    })
    create("UIGridLayout", {
        CellPadding = UDim2.fromOffset(28, 0),
        CellSize = UDim2.new(0.5, -14, 0, 76),
        SortOrder = Enum.SortOrder.LayoutOrder,
        Parent = graphs,
    })
    local rule = create("Frame", {
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = Theme.Stroke,
        BorderSizePixel = 0,
        LayoutOrder = 2,
        Parent = card,
    })
    local figures = create("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        LayoutOrder = 3,
        Parent = card,
    })
    padding(figures, 0, 0, 12, 0)
    local figureGrid = create("UIGridLayout", {
        CellPadding = UDim2.fromOffset(0, 8),
        CellSize = UDim2.new(0.25, 0, 0, 36),
        SortOrder = Enum.SortOrder.LayoutOrder,
        Parent = figures,
    })
    local values, sparks = {}, {}
    local graphCount, figureCount = 0, 0
    for index, name in ipairs(show) do
        local kind = STAT_TYPES[name]
        if kind and not values[name] then
            if name == "FPS" or name == "Ping" then
                graphCount += 1
                values[name], sparks[name] = self:_homeGraph(graphs, index, kind[1], kind[2], name == "FPS" and 60 or 100, name == "FPS" and "fps" or "ms")
            else
                figureCount += 1
                values[name] = self:_homeFigure(figures, index, kind[2])
            end
        end
    end
    graphs.Visible = graphCount > 0
    figures.Visible = figureCount > 0
    rule.Visible = graphCount > 0 and figureCount > 0
    if graphCount == 0 then
        padding(figures, 0, 0, 0, 0)
    end
    local function fitFigures()
        local width = figures.AbsoluteSize.X / self.Scale.Scale
        local columns = math.clamp(figureCount, 1, width >= 440 and 5 or 3)
        figureGrid.CellSize = UDim2.new(1 / columns, 0, 0, 36)
    end
    figures:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitFigures)
    task.defer(fitFigures)

    if values.Executor then
        values.Executor.Text = detectExecutor()
    end
    if values.Game then
        values.Game.Text = "Loading"
        task.spawn(function()
            values.Game.Text = detectGameName()
        end)
    end
    if values.Region then
        values.Region.Text = "Loading"
        detectRegion(function(region)
            values.Region.Text = region
        end)
    end
    if values.Execs then
        local executions = bumpExecutions(opts.StatsFolder or self.ConfigFolder)
        values.Execs.Text = executions and tostring(executions) or "—"
    end
    if values.Friends then
        local friends = {}
        local function recount()
            local total = 0
            for _, player in ipairs(Players:GetPlayers()) do
                if player ~= LocalPlayer then
                    local known = friends[player.UserId]
                    if known == nil then
                        local ok, result = pcall(function()
                            return LocalPlayer:IsFriendsWith(player.UserId)
                        end)
                        known = ok and result == true
                        friends[player.UserId] = known
                    end
                    if known then
                        total += 1
                    end
                end
            end
            values.Friends.Text = tostring(total)
        end
        task.spawn(recount)
        table.insert(self._connections, Players.PlayerAdded:Connect(function()
            task.spawn(recount)
        end))
        table.insert(self._connections, Players.PlayerRemoving:Connect(function()
            task.defer(recount)
        end))
    end

    local session = values.Session or values.Uptime
    local started = os.clock()
    -- A refresh is a little over a second apart, and the first one after the
    -- page was hidden is shorter, so frames are divided by the real interval.
    local frames, sampledAt = 0, os.clock()
    self:_listen("Render", function()
        frames += 1
    end)
    -- FPS, ping and memory are tinted by how healthy they are, unless the
    -- script turns that off with StatColors = false.
    local tinted = opts.StatColors ~= false
    local function tint(valueLabel, color)
        if tinted and valueLabel.TextColor3 ~= color then
            tween(valueLabel, { TextColor3 = color }, 0.3)
        end
    end
    return function()
        local elapsed = os.clock() - sampledAt
        if values.FPS and elapsed >= 0.25 then
            local fps = math.floor(frames / elapsed + 0.5)
            sparks.FPS(fps, tinted and Library._healthColor(fps, 50, 30) or Theme.Muted)
        end
        frames, sampledAt = 0, os.clock()
        if values.Ping then
            local ok, ping = pcall(function()
                return math.floor(LocalPlayer:GetNetworkPing() * 1000)
            end)
            ping = ok and ping or 0
            sparks.Ping(ping, tinted and Library._healthColor(ping, 90, 180, true) or Theme.Muted)
        end
        if values.Players then
            values.Players.Text = #Players:GetPlayers() .. "/" .. Players.MaxPlayers
        end
        if session then
            session.Text = formatDuration(os.clock() - started)
        end
        if values.Time then
            values.Time.Text = os.date(opts.TimeFormat or "%H:%M")
        end
        if values.ServerAge then
            values.ServerAge.Text = formatDuration(workspace.DistributedGameTime)
        end
        if values.Memory then
            local ok, memory = pcall(function()
                return StatsService:GetTotalMemoryUsageMb()
            end)
            values.Memory.Text = ok and string.format("%d MB", memory) or "—"
            tint(values.Memory, ok and Library._healthColor(memory, 1500, 3000, true) or Theme.Text)
        end
    end, function()
        frames, sampledAt = 0, os.clock()
    end
end

local function homePage(sub, page)
    local list = sub.List
    if type(page.Content) == "string" then
        local card_ = panelCard(list, 0, 1)
        card_.AutomaticSize = Enum.AutomaticSize.Y
        padding(card_, 16, 16, 14, 16)
        label({
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            Text = page.Content,
            TextSize = 13,
            FontFace = Fonts.Regular,
            TextColor3 = Theme.Muted,
            TextWrapped = true,
            TextTruncate = Enum.TextTruncate.None,
            TextYAlignment = Enum.TextYAlignment.Top,
            Parent = card_,
        })
    end
    if type(page.Entries) == "table" then
        for index, entry in ipairs(page.Entries) do
            local card_ = panelCard(list, 0, index + 1)
            card_.AutomaticSize = Enum.AutomaticSize.Y
            padding(card_, 16, 16, 14, 16)
            create("UIListLayout", {
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 6),
                Parent = card_,
            })
            local head = create("Frame", {
                Size = UDim2.new(1, 0, 0, 20),
                BackgroundTransparency = 1,
                LayoutOrder = 1,
                Parent = card_,
            })
            label({
                Size = UDim2.new(1, -90, 1, 0),
                Text = entry.Title or entry.Version or "Update",
                TextSize = 15,
                Parent = head,
            })
            if entry.Date or entry.Tag then
                local chip = create("Frame", {
                    AnchorPoint = Vector2.new(1, 0.5),
                    Position = UDim2.new(1, 0, 0.5, 0),
                    Size = UDim2.fromOffset(0, 20),
                    AutomaticSize = Enum.AutomaticSize.X,
                    BackgroundColor3 = Theme.Surface,
                    BorderSizePixel = 0,
                    Parent = head,
                })
                corner(chip, UDim.new(0, 5))
                stroke(chip)
                padding(chip, 8, 8)
                label({
                    Size = UDim2.new(0, 0, 1, 0),
                    AutomaticSize = Enum.AutomaticSize.X,
                    Text = entry.Tag or entry.Date,
                    TextSize = 12,
                    TextColor3 = Theme.Muted,
                    TextTruncate = Enum.TextTruncate.None,
                    Parent = chip,
                })
            end
            local body = entry.Content or entry.Body
            if type(entry.Changes) == "table" then
                body = "• " .. table.concat(entry.Changes, "\n• ")
            end
            if body then
                label({
                    Size = UDim2.new(1, 0, 0, 0),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    Text = body,
                    TextSize = 13,
                    FontFace = Fonts.Regular,
                    TextColor3 = Theme.Muted,
                    TextWrapped = true,
                    TextTruncate = Enum.TextTruncate.None,
                    TextYAlignment = Enum.TextYAlignment.Top,
                    LayoutOrder = 2,
                    Parent = card_,
                })
            end
        end
    end
    if type(page.Build) == "function" then
        safeCall(page.Build, sub, list)
    else
        sub._noSearch = true
    end
end

function Window:_buildHome(opts)
    self._hideName = opts.HideName == true
    self._hideAvatar = opts.HideAvatar == true
    self:_renderIdentity(true)
    local tab = self:Tab({
        Name = opts.Name or "Home",
        Desc = opts.Desc,
        Icon = opts.Icon or "house",
        PageTitle = opts.Title or "Home",
    })
    tab._order = 100
    self.Home = tab

    local pages = opts.Pages or opts.Tabs
    local overview = tab
    if type(pages) == "table" and #pages > 0 then
        overview = tab:SubTab({ Name = opts.OverviewName or "Overview", Icon = opts.TabIcon or "layout-grid" })
    end
    overview._noSearch = true
    overview._order = 100
    local list = overview.List

    local refreshExpiry = self:_homeProfile(list, opts, 1)
    local refreshStats, resetStats = self:_homeStats(list, opts, 2, tab)

    -- Server and links side by side, stacked when narrow.
    local split = create("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        LayoutOrder = 3,
        Parent = list,
    })
    local splitLayout = create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 10),
        Parent = split,
    })
    local function column(order_)
        local frame = create("Frame", {
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            LayoutOrder = order_,
            Parent = split,
        })
        create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Parent = frame })
        return frame
    end
    local leftColumn, rightColumn = column(1), column(2)
    local refreshGame = self:_homeGame(leftColumn, 1, opts.ConfirmTeleport ~= false)
    local linksCard, refreshFeatures = self:_homeLinks(rightColumn, opts, 1)
    if not linksCard then
        rightColumn:Destroy()
    end
    local function fitSplit()
        local wide = linksCard ~= nil and split.AbsoluteSize.X / self.Scale.Scale >= 540
        splitLayout.FillDirection = wide and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical
        local size = wide and UDim2.new(0.5, -5, 0, 0) or UDim2.new(1, 0, 0, 0)
        leftColumn.Size = size
        if linksCard then
            rightColumn.Size = size
        end
    end
    split:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitSplit)
    task.defer(fitSplit)

    self:_homeExecutor(list, opts, 4)

    if type(pages) == "table" then
        for _, page in ipairs(pages) do
            homePage(tab:SubTab({ Name = page.Name or page.Title or "Page", Icon = page.Icon }), page)
        end
    end

    refreshExpiry()
    refreshStats()
    refreshGame()
    task.spawn(function()
        while not self._destroyed and tab._page.Parent do
            task.wait(1)
            if self.Open and self.CurrentTab == tab then
                refreshStats()
                refreshExpiry()
                refreshGame()
                refreshFeatures()
            else
                resetStats()
            end
        end
    end)
    return tab
end

function Window:Tab(opts, icon)
    opts = normalize(opts, { Title = "Name", Description = "Desc" })
    if icon ~= nil and opts.Icon == nil then
        opts.Icon = icon
    end
    local tab = setmetatable({
        Name = opts.Name or "Tab",
        Window = self,
        _order = 0,
    }, Tab)

    local button = create("TextButton", {
        Size = UDim2.new(1, 0, 0, TAB_TILE_HEIGHT),
        BackgroundColor3 = Theme.Surface3,
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
        LayoutOrder = #self.Tabs + 1,
        Parent = self._tabStack,
    })
    corner(button, UDim.new(0, 7))
    local buttonStroke = stroke(button, Theme.Stroke, 1)
    buttonStroke.Enabled = false
    tab._button = button

    local hasIcon = opts.Icon ~= nil
    if hasIcon then
        local iconImage = create("ImageLabel", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0, 20, 0.5, 0),
            Size = UDim2.fromOffset(16, 16),
            BackgroundTransparency = 1,
            ImageColor3 = Theme.Muted,
            ScaleType = Enum.ScaleType.Fit,
            Parent = button,
        })
        applyIcon(iconImage, opts.Icon)
        if iconImage:GetAttribute("CustomIcon") then
            iconImage.ImageTransparency = 0.4
        end
        tab._icon = iconImage
    end
    tab._label = label({
        Position = UDim2.fromOffset(hasIcon and 38 or 14, 0),
        Size = UDim2.new(1, hasIcon and -46 or -22, 1, 0),
        Text = tab.Name,
        TextSize = 13,
        TextColor3 = Theme.Muted,
        Parent = button,
    })

    local page = create("Frame", {
        Name = tab.Name,
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Visible = false,
        Parent = self.Content,
    })
    tab._page = page
    local titleX = 24
    if hasIcon then
        local holder = glowIcon(page, opts.Icon, Theme.Accent, UDim2.new(0, 24, 0, 32))
        holder.Size = UDim2.fromOffset(20, 20)
        titleX = 54
    end
    tab._titleX = titleX
    tab._title = label({
        Position = UDim2.fromOffset(titleX, 20),
        Size = UDim2.new(1, -titleX, 0, 24),
        Text = opts.PageTitle or tab.Name,
        TextSize = 22,
        Parent = page,
    })
    if opts.Desc then
        tab._desc = label({
            Position = UDim2.fromOffset(titleX, 44),
            Size = UDim2.new(1, -titleX, 0, 16),
            Text = opts.Desc,
            TextSize = 13,
            FontFace = Fonts.Regular,
            TextColor3 = Theme.Muted,
            Parent = page,
        })
    end
    local listTop = opts.Desc and 70 or 58
    tab._headerBottom = listTop
    tab._iconName = opts.Icon
    buildContainer(tab, page, listTop, opts.Icon or "layout-grid", opts.EmptyText or "Nothing here yet")

    local pressScale = create("UIScale", { Parent = button })
    local function release()
        tween(pressScale, { Scale = 1 }, 0.3, Enum.EasingStyle.Quint)
    end
    button.MouseEnter:Connect(function()
        if self.CurrentTab ~= tab and not usingTouch() then
            tween(button, { BackgroundTransparency = 0.75 }, 0.2, Enum.EasingStyle.Quint)
            tween(tab._label, { TextColor3 = Theme.Text }, 0.2)
            if tab._icon then
                tintIcon(tab._icon, Theme.Text, true, 0.2)
            end
        end
    end)
    button.MouseLeave:Connect(function()
        release()
        if self.CurrentTab ~= tab then
            tween(button, { BackgroundTransparency = 1 }, 0.3, Enum.EasingStyle.Quint)
            tween(tab._label, { TextColor3 = Theme.Muted }, 0.3)
            if tab._icon then
                tintIcon(tab._icon, Theme.Muted, false, 0.3)
            end
        end
    end)
    button.MouseButton1Down:Connect(function()
        tween(pressScale, { Scale = 0.97 }, 0.15, Enum.EasingStyle.Quint)
    end)
    button.MouseButton1Up:Connect(release)
    local isTap = tapGuard(button, function()
        return self.TabList
    end)
    button.MouseButton1Click:Connect(function()
        release()
        if isTap() then
            self:SelectTab(tab)
        end
    end)
    tab._stroke = buttonStroke
    self:_fitTitle(tab)

    if not self._introDone then
        button.Visible = false
    end
    table.insert(self.Tabs, tab)
    if #self.Tabs == 1 then
        task.defer(function()
            if not self.CurrentTab then
                self:SelectTab(tab)
            end
        end)
    end
    return tab
end

Window.CreateTab = Window.Tab

-- Tab badges were removed. These stay as no-ops so older scripts that call
-- them keep running, with a single warning so the call isn't silently lost.
function Tab:SetBadge()
    if not Library._badgeWarned then
        Library._badgeWarned = true
        warn("[FeatherHub] Tab:SetBadge was removed and does nothing")
    end
end

function Tab:GetBadge()
    return nil
end

function Window:Dialog(opts)
    opts = normalize(opts, { Text = "Content", Message = "Content" })
    if self._dialog then
        self._dialog.Close()
    end
    local WIDTH = 300
    local PAD = 18

    local overlay = create("TextButton", {
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Color3.new(0, 0, 0),
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
        ZIndex = 40,
        Parent = self.Body,
    })
    local card = create("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 10),
        Size = UDim2.fromOffset(WIDTH, 120),
        BackgroundColor3 = Theme.Background,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 41,
        Parent = overlay,
    })
    corner(card, UDim.new(0, 10))
    local cardStroke = stroke(card, Theme.Stroke, 1)
    local cardScale = create("UIScale", { Scale = 0.94, Parent = card })
    local fading = {}

    local titleOffset = 0
    if opts.Icon then
        local holder, image = glowIcon(card, opts.Icon, Theme.Accent, UDim2.new(0, PAD, 0, PAD + 9))
        image.ImageTransparency = 1
        holder.ZIndex = 42
        image.ZIndex = 42
        table.insert(fading, { image, "ImageTransparency", 0 })
        titleOffset = 24
    end
    local title = label({
        Position = UDim2.fromOffset(PAD + titleOffset, PAD),
        Size = UDim2.new(1, -(PAD * 2 + titleOffset), 0, 18),
        Text = opts.Title or "Are you sure?",
        TextSize = 15,
        TextTransparency = 1,
        ZIndex = 42,
        Parent = card,
    })
    table.insert(fading, { title, "TextTransparency", 0 })

    local contentHeight = 0
    if opts.Content then
        local content = label({
            Position = UDim2.fromOffset(PAD, PAD + 24),
            Size = UDim2.new(1, -PAD * 2, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            Text = opts.Content,
            TextSize = 13,
            FontFace = Fonts.Regular,
            TextColor3 = Theme.Muted,
            TextWrapped = true,
            TextTransparency = 1,
            TextTruncate = Enum.TextTruncate.None,
            TextYAlignment = Enum.TextYAlignment.Top,
            ZIndex = 42,
            Parent = card,
        })
        table.insert(fading, { content, "TextTransparency", 0 })
        contentHeight = math.max(content.TextBounds.Y, 16) + 6
        content:GetPropertyChangedSignal("TextBounds"):Connect(function()
            local newHeight = math.max(content.TextBounds.Y, 16) + 6
            if newHeight ~= contentHeight then
                contentHeight = newHeight
                card.Size = UDim2.fromOffset(WIDTH, PAD + 24 + contentHeight + 12 + 34 + PAD)
                local rowFrame = card:FindFirstChild("ButtonRow")
                if rowFrame then
                    rowFrame.Position = UDim2.fromOffset(PAD, PAD + 24 + contentHeight + 12)
                end
            end
        end)
    end

    local row = create("Frame", {
        Name = "ButtonRow",
        Position = UDim2.fromOffset(PAD, PAD + 24 + contentHeight + 12),
        Size = UDim2.new(1, -PAD * 2, 0, 34),
        BackgroundTransparency = 1,
        ZIndex = 42,
        Parent = card,
    })
    create("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        HorizontalAlignment = Enum.HorizontalAlignment.Right,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 8),
        Parent = row,
    })
    card.Size = UDim2.fromOffset(WIDTH, PAD + 24 + contentHeight + 12 + 34 + PAD)

    local dialog = {}
    local closed = false
    function dialog.Close()
        if closed then
            return
        end
        closed = true
        if self._dialog == dialog then
            self._dialog = nil
        end
        tween(overlay, { BackgroundTransparency = 1 }, 0.18)
        tween(card, { BackgroundTransparency = 1, Position = UDim2.new(0.5, 0, 0.5, 8) }, 0.18, Enum.EasingStyle.Quint)
        tween(cardScale, { Scale = 0.96 }, 0.18, Enum.EasingStyle.Quint)
        tween(cardStroke, { Transparency = 1 }, 0.12)
        for _, entry in ipairs(fading) do
            tween(entry[1], { [entry[2]] = 1 }, 0.12)
        end
        task.delay(0.2, function()
            overlay:Destroy()
        end)
    end

    for index, spec in ipairs(opts.Buttons or {}) do
        local primary = spec.Variant == "Primary"
        local buttonFrame = create("TextButton", {
            Size = UDim2.fromOffset(0, 34),
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundColor3 = primary and Theme.Accent or Theme.Surface2,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Text = "",
            AutoButtonColor = false,
            ClipsDescendants = true,
            LayoutOrder = index,
            ZIndex = 43,
            Parent = row,
        })
        corner(buttonFrame, UDim.new(0, 7))
        local buttonStroke = stroke(buttonFrame, primary and Theme.Accent or Theme.Stroke, 1)
        padding(buttonFrame, 14, 14)
        local text = label({
            Size = UDim2.new(0, 0, 1, 0),
            AutomaticSize = Enum.AutomaticSize.X,
            Text = spec.Title or spec.Name or "OK",
            TextSize = 13,
            TextColor3 = primary and Theme.AccentDark or Theme.Text,
            TextXAlignment = Enum.TextXAlignment.Center,
            TextTransparency = 1,
            ZIndex = 44,
            Parent = buttonFrame,
        })
        local restBg = primary and 0.12 or 0
        local restStroke = primary and 0.4 or 0
        table.insert(fading, { buttonFrame, "BackgroundTransparency", restBg })
        table.insert(fading, { buttonStroke, "Transparency", restStroke })
        table.insert(fading, { text, "TextTransparency", 0 })
        buttonFrame.MouseEnter:Connect(function()
            if closed then
                return
            end
            if primary then
                tween(buttonFrame, { BackgroundTransparency = 0 }, 0.12)
                tween(buttonStroke, { Transparency = 0 }, 0.12)
            else
                tween(buttonStroke, { Color = Theme.StrokeHover }, 0.12)
            end
        end)
        buttonFrame.MouseLeave:Connect(function()
            if closed then
                return
            end
            if primary then
                tween(buttonFrame, { BackgroundTransparency = restBg }, 0.2)
                tween(buttonStroke, { Transparency = restStroke }, 0.2)
            else
                tween(buttonStroke, { Color = Theme.Stroke }, 0.2)
            end
        end)
        buttonFrame.MouseButton1Click:Connect(function()
            dialog.Close()
            safeCall(spec.Callback)
        end)
    end

    if opts.CloseOnBackdrop ~= false then
        overlay.MouseButton1Click:Connect(function()
            dialog.Close()
            safeCall(opts.OnCancel)
        end)
    end

    self._dialog = dialog
    tween(overlay, { BackgroundTransparency = 0.45 }, 0.25)
    tween(card, { BackgroundTransparency = 0, Position = UDim2.fromScale(0.5, 0.5) }, 0.3, Enum.EasingStyle.Quint)
    tween(cardStroke, { Transparency = 0 }, 0.25)
    tween(cardScale, { Scale = 1 }, 0.4, Enum.EasingStyle.Back)
    for _, entry in ipairs(fading) do
        tween(entry[1], { [entry[2]] = entry[3] }, 0.25)
    end
    return dialog
end

function Window:Confirm(opts)
    opts = normalize(opts, { Text = "Content", Message = "Content" })
    return self:Dialog({
        Title = opts.Title or "Are you sure?",
        Content = opts.Content,
        Icon = opts.Icon,
        OnCancel = opts.OnCancel,
        Buttons = {
            { Title = opts.CancelText or "Cancel", Callback = opts.OnCancel },
            { Title = opts.ConfirmText or "Confirm", Variant = "Primary", Callback = opts.Callback },
        },
    })
end

function Window:_listen(kind, handler, owner)
    local list = self._inputListeners[kind]
    table.insert(list, handler)
    local function disconnect()
        for index, entry in ipairs(list) do
            if entry == handler then
                table.remove(list, index)
                break
            end
        end
    end
    if owner then
        owner._listeners = owner._listeners or {}
        table.insert(owner._listeners, disconnect)
    end
    return disconnect
end

function Window:_indicatorY(tab)
    local stack = self._tabStack
    return (tab._button.AbsolutePosition.Y - stack.AbsolutePosition.Y) / self.Scale.Scale + stack.Position.Y.Offset
end

function Window:_placeIndicator(tab)
    local indicator = self.Indicator
    local targetY = self:_indicatorY(tab)
    if not indicator.Visible then
        indicator.Visible = true
        indicator.Position = UDim2.fromOffset(8, targetY)
        indicator.BackgroundTransparency = 1
        tween(indicator, { BackgroundTransparency = 0.35 }, 0.3)
    end
    tween(indicator, { Position = UDim2.fromOffset(8, targetY) }, 0.45, Enum.EasingStyle.Quint)
end

-- While a tab list or sub tab strip runs past an end, that end gets a fade
-- and a small chip with a chevron and how many tabs are out of sight there.
-- Pressing the chip scrolls most of a view toward them.
function Window:_overflowHint(host, scroller, items, vertical, fadeKey)
    local overlay = create("Frame", {
        AnchorPoint = scroller.AnchorPoint,
        Position = scroller.Position,
        Size = scroller.Size,
        BackgroundTransparency = 1,
        ZIndex = 3,
        Parent = host,
    })
    local function mirror()
        overlay.Position = scroller.Position
        overlay.Size = scroller.Size
        overlay.Visible = scroller.Visible
    end
    for _, property in ipairs({ "Position", "Size", "Visible" }) do
        scroller:GetPropertyChangedSignal(property):Connect(mirror)
    end

    local function axis(vector)
        return vertical and vector.Y or vector.X
    end
    local function scale()
        return self.Scale and self.Scale.Scale or 1
    end
    local function scrollBy(direction)
        local view = axis(scroller.AbsoluteWindowSize) / scale()
        local limit = math.max(axis(scroller.AbsoluteCanvasSize) / scale() - view, 0)
        local target = math.clamp(axis(scroller.CanvasPosition) + direction * view * 0.75, 0, limit)
        tween(scroller, { CanvasPosition = vertical and Vector2.new(0, target) or Vector2.new(target, 0) }, 0.35, Enum.EasingStyle.Quint)
    end

    local hints = {}
    for _, direction in ipairs({ -1, 1 }) do
        local far = direction > 0
        local fade = create("Frame", {
            AnchorPoint = vertical and Vector2.new(0, far and 1 or 0) or Vector2.new(far and 1 or 0, 0),
            Position = vertical and UDim2.fromScale(0, far and 1 or 0) or UDim2.fromScale(far and 1 or 0, 0),
            Size = vertical and UDim2.new(1, 0, 0, 34) or UDim2.new(0, 48, 1, 0),
            BackgroundColor3 = Theme[fadeKey],
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Visible = false,
            Parent = overlay,
        })
        Library._bindThemeKey(fade, "BackgroundColor3", fadeKey)
        create("UIGradient", {
            Rotation = vertical and (far and 270 or 90) or (far and 180 or 0),
            Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0),
                NumberSequenceKeypoint.new(0.4, 0.2),
                NumberSequenceKeypoint.new(1, 1),
            }),
            Parent = fade,
        })
        local home = vertical and UDim2.new(0.5, 0, far and 1 or 0, far and -5 or 5) or UDim2.new(far and 1 or 0, far and -2 or 2, 0.5, 0)
        local chip = create("TextButton", {
            AnchorPoint = vertical and Vector2.new(0.5, far and 1 or 0) or Vector2.new(far and 1 or 0, 0.5),
            Position = home,
            Size = UDim2.fromOffset(0, 20),
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundColor3 = Theme.Surface3,
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Text = "",
            AutoButtonColor = false,
            Visible = false,
            ZIndex = 2,
            Parent = overlay,
        })
        corner(chip, UDim.new(1, 0))
        local chipStroke = stroke(chip, Theme.Stroke, 1)
        padding(chip, 7, 7)
        create("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            VerticalAlignment = Enum.VerticalAlignment.Center,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 3),
            Parent = chip,
        })
        local arrow = create("ImageLabel", {
            Size = UDim2.fromOffset(12, 12),
            BackgroundTransparency = 1,
            ImageColor3 = Theme.Accent,
            ImageTransparency = 1,
            ScaleType = Enum.ScaleType.Fit,
            LayoutOrder = 1,
            ZIndex = 2,
            Parent = chip,
        })
        applyIcon(arrow, vertical and (far and "chevron-down" or "chevron-up") or (far and "chevron-right" or "chevron-left"))
        local arrowFade = "ImageTransparency"
        if arrow.Image == "" then
            arrow:Destroy()
            arrow = label({
                Size = UDim2.fromOffset(10, 20),
                Text = "›",
                TextSize = 16,
                TextColor3 = Theme.Accent,
                TextTransparency = 1,
                TextXAlignment = Enum.TextXAlignment.Center,
                TextTruncate = Enum.TextTruncate.None,
                Rotation = vertical and (far and 90 or -90) or (far and 0 or 180),
                LayoutOrder = 1,
                ZIndex = 2,
                Parent = chip,
            })
            arrowFade = "TextTransparency"
        end
        local count = label({
            Size = UDim2.new(0, 0, 1, 0),
            AutomaticSize = Enum.AutomaticSize.X,
            Text = "",
            TextSize = 12,
            TextColor3 = Theme.Text,
            TextTransparency = 1,
            TextTruncate = Enum.TextTruncate.None,
            Visible = false,
            LayoutOrder = 2,
            ZIndex = 2,
            Parent = chip,
        })
        chip.MouseEnter:Connect(function()
            if not usingTouch() then
                tween(chipStroke, { Color = Theme.StrokeHover }, 0.12)
            end
        end)
        chip.MouseLeave:Connect(function()
            tween(chipStroke, { Color = Theme.Stroke }, 0.2)
        end)
        chip.MouseButton1Click:Connect(function()
            scrollBy(direction)
        end)
        hints[direction] = {
            Direction = direction,
            Fade = fade,
            Chip = chip,
            Stroke = chipStroke,
            Arrow = arrow,
            ArrowFade = arrowFade,
            Count = count,
            Home = home,
            Shown = false,
            Generation = 0,
        }
    end

    local function show(hint, on)
        if hint.Shown == on then
            return
        end
        hint.Shown = on
        hint.Generation += 1
        local away = hint.Home + (vertical and UDim2.fromOffset(0, hint.Direction * 6) or UDim2.fromOffset(hint.Direction * 6, 0))
        local value = on and 0 or 1
        if on then
            hint.Fade.Visible = true
            hint.Chip.Visible = true
            hint.Chip.Position = away
            tween(hint.Chip, { Position = hint.Home, BackgroundTransparency = 0.08 }, 0.3, Enum.EasingStyle.Quint)
        else
            tween(hint.Chip, { Position = away, BackgroundTransparency = 1 }, 0.2, Enum.EasingStyle.Quint)
            local generation = hint.Generation
            task.delay(0.21, function()
                if hint.Generation == generation then
                    hint.Fade.Visible = false
                    hint.Chip.Visible = false
                end
            end)
        end
        tween(hint.Fade, { BackgroundTransparency = value }, 0.2)
        tween(hint.Stroke, { Transparency = value }, 0.2)
        tween(hint.Arrow, { [hint.ArrowFade] = value }, 0.2)
        tween(hint.Count, { TextTransparency = value }, 0.2)
    end

    local function refresh()
        local view = axis(scroller.AbsoluteWindowSize)
        local overflow = (axis(scroller.AbsoluteCanvasSize) - view) / scale()
        local position = axis(scroller.CanvasPosition)
        local start = axis(scroller.AbsolutePosition)
        local before, after = 0, 0
        for _, item in ipairs(items:GetChildren()) do
            if item:IsA("GuiObject") and item.Visible and axis(item.AbsoluteSize) > 0 then
                local centre = axis(item.AbsolutePosition) + axis(item.AbsoluteSize) / 2 - start
                if centre < 0 then
                    before += 1
                elseif centre > view then
                    after += 1
                end
            end
        end
        for direction, hint in pairs(hints) do
            local hidden = direction < 0 and before or after
            hint.Count.Text = tostring(hidden)
            hint.Count.Visible = hidden > 0
            show(hint, overflow > 1 and (direction < 0 and position > 1 or direction > 0 and position < overflow - 1))
        end
    end
    for _, property in ipairs({ "CanvasPosition", "AbsoluteCanvasSize", "AbsoluteWindowSize" }) do
        scroller:GetPropertyChangedSignal(property):Connect(refresh)
    end
    task.defer(refresh)
end

function Window:_scrollTabIntoView(tab)
    local list = self.TabList
    local scale = self.Scale.Scale
    local top = (tab._button.AbsolutePosition.Y - list.AbsolutePosition.Y) / scale + list.CanvasPosition.Y
    local bottom = top + tab._button.AbsoluteSize.Y / scale
    local view = list.AbsoluteWindowSize.Y / scale
    local y = list.CanvasPosition.Y
    if top - 8 < y then
        y = top - 8
    elseif bottom + 8 > y + view then
        y = bottom + 8 - view
    else
        return
    end
    tween(list, { CanvasPosition = Vector2.new(0, math.max(0, y)) }, 0.35, Enum.EasingStyle.Quint)
end

function Window:_closePopups()
    if self._closePopup then
        self._closePopup()
    end
end

-- Popped-out groupboxes float on one screen-wide layer above the window. It
-- carries the window's scale, so a panel keeps the size it had in its column,
-- and it shows while the window is open (minimized included).
function Window:_popoutLayer()
    if self._popLayer then
        return self._popLayer
    end
    local layer = create("Frame", {
        Name = "PopOuts",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        ZIndex = 20,
        Parent = self.Gui,
    })
    local layerScale = create("UIScale", { Parent = layer })
    self._popLayer = layer
    self._popPanels = {}
    self:_listen("Render", function()
        local scale = math.max(self.Scale.Scale, 0.05)
        if math.abs(layerScale.Scale - scale) > 1e-4 then
            layerScale.Scale = scale
            layer.Size = UDim2.fromScale(1 / scale, 1 / scale)
        end
        layer.Visible = self.Open == true and not self._destroyed
    end)
    return layer
end

-- Where a control's popup is drawn: the pop-out layer for one inside a
-- floating panel, otherwise the window body.
function Window:_popupHost(object)
    local layer = self._popLayer
    if layer and object and object:IsDescendantOf(layer) then
        return layer
    end
    return self.Body
end

-- A floating panel under the point counts as a control, so pressing it never
-- starts a window drag.
function Window:_overPopout(point)
    local layer = self._popLayer
    if not layer or not layer.Visible then
        return false
    end
    for _, panel in ipairs(self._popPanels) do
        if panel.Parent and panel.Visible and pointInside(point, panel) then
            return true
        end
    end
    return false
end

-- Fades the whole body by lending it to the fader CanvasGroup, then hands it
-- back to the root once fully shown so it renders directly again.
function Window:_fade(target, duration)
    local fader, body = self._fader, self.Body
    self._fadeGeneration = (self._fadeGeneration or 0) + 1
    local generation = self._fadeGeneration
    if body.Parent ~= fader then
        fader.GroupTransparency = self._bodyAlpha
        body.Parent = fader
    end
    fader.Visible = true
    self._bodyAlpha = target
    tween(fader, { GroupTransparency = target }, duration)
    task.delay(duration + 0.03, function()
        if self._fadeGeneration == generation and target <= 0 and not self._destroyed then
            body.Parent = self.Root
            fader.Visible = false
        end
    end)
end

function Window:SelectTab(tab)
    if self.CurrentTab == tab then
        return
    end
    local previous = self.CurrentTab
    self:_resetSearch()
    self:_closePopups()
    self.CurrentTab = tab

    self:_settleTransition()
    local generation = (self._transitionGeneration or 0) + 1
    self._transitionGeneration = generation

    if previous then
        tween(previous._label, { TextColor3 = Theme.Muted }, 0.3)
        if previous._icon then
            tintIcon(previous._icon, Theme.Muted, false, 0.3)
        end
        local outLayer = self._outLayer
        previous._page.Parent = outLayer
        self._outPage = previous._page
        outLayer.GroupTransparency = 0
        outLayer.Position = UDim2.fromOffset(0, 0)
        outLayer.Visible = true
        tween(outLayer, { GroupTransparency = 1, Position = UDim2.fromOffset(0, -6) }, 0.2, Enum.EasingStyle.Quint)
        task.delay(0.18, function()
            if self._transitionGeneration == generation then
                self:_settleOut()
            end
        end)
    end

    tween(tab._button, { BackgroundTransparency = 1 }, 0.2)
    tween(tab._stroke, { Transparency = 1 }, 0.2)
    tween(tab._label, { TextColor3 = Theme.Text }, 0.3)
    if tab._icon then
        tintIcon(tab._icon, Theme.Text, true, 0.3)
    end

    self:_placeIndicator(tab)
    self:_scrollTabIntoView(tab)

    local page = tab._page
    page.Position = UDim2.fromOffset(0, 0)
    page.Visible = true
    page.Parent = self._inLayer
    self._inPage = page
    fadeSlideIn(self._inLayer)
    task.delay(0.32, function()
        if self._transitionGeneration == generation then
            self:_settleIn()
        end
    end)
end

function Window:_settleOut()
    local page = self._outPage
    if page then
        page.Parent = self.Content
        page.Visible = false
        self._outPage = nil
    end
    self._outLayer.Visible = false
end

function Window:_settleIn()
    local page = self._inPage
    if page then
        page.Parent = self.Content
        page.Position = UDim2.fromOffset(0, 0)
        self._inPage = nil
    end
    self._inLayer.Visible = false
end

function Window:_settleTransition()
    self:_settleOut()
    self:_settleIn()
end

-- Backdrop: a black tint over the game while the window is up, with an
-- optional weather layer (feathers, rain, snow, embers...) drifting through it.
-- It fades out when the window is minimized or hidden and sweeps back in with
-- a gust when it comes back.

local WEATHER = {
    -- Without file functions there are no plume images and the lucide feather is drawn.
    Feathers = { Image = Assets.FeatherA, Icon = "feather", Count = 48, Stretch = true },
    -- The rain texture is a wide sheet with one faint streak down the middle
    -- (about 1/60 of its width, 57% of its height), so it is stretched much
    -- wider than the drop it draws. See RAIN_STREAK.
    Rain = { Image = "rbxassetid://241868005", Count = 90, Stretch = true },
    Snow = { Image = "rbxassetid://99851851", Count = 60 },
    Ember = { Image = "rbxassetid://242205518", Count = 55 },
    -- Drawn with plain frames and text, no images: petals are tinted pills
    -- that flip as they fall, matrix columns are text strips.
    Sakura = { Petal = true, Count = 46, Glow = Color3.fromRGB(255, 150, 190), GlowAmount = 0.1 },
    Fireflies = { Image = Assets.Glow, Count = 34, Glow = Color3.fromRGB(70, 150, 60), GlowAmount = 0.16 },
    Matrix = {
        Text = true,
        Count = 38,
        Glow = Color3.fromRGB(30, 200, 90),
        GlowAmount = 0.07,
        Glyphs = "01234567890123456789アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワン+-*=<>:",
    },
}
local WEATHER_NAMES = {
    feather = "Feathers",
    feathers = "Feathers",
    rain = "Rain",
    snow = "Snow",
    ember = "Ember",
    embers = "Ember",
    fire = "Ember",
    hellfire = "Ember",
    sakura = "Sakura",
    petals = "Sakura",
    cherryblossom = "Sakura",
    firefly = "Fireflies",
    fireflies = "Fireflies",
    matrix = "Matrix",
    matrixrain = "Matrix",
    code = "Matrix",
}
local RAIN_STREAK = Vector2.new(7 / 420, 151 / 263)
local weatherRandom = Random.new()

-- "UI" keeps the weather inside the window, behind its content; anything
-- else drifts it across the whole screen.
local function weatherMode(mode)
    if type(mode) == "string" and ({ ui = true, window = true, inside = true })[mode:lower()] then
        return "UI"
    end
    return "Screen"
end

local function weatherName(name)
    if type(name) ~= "string" then
        return "None"
    end
    return WEATHER_NAMES[(name:lower():gsub("[%s_%-]", ""))] or "None"
end

local function roll(min, max)
    return weatherRandom:NextNumber(min, max)
end

-- Places a particle. `anywhere` scatters it over the whole screen (first
-- frame after the backdrop appears), otherwise it enters from its edge.
local function seedParticle(kind, particle, width, height, anywhere)
    particle.Time = roll(0, 10)
    particle.Phase = roll(0, math.pi * 2)
    if kind == "Rain" then
        local w = roll(2, 3.5)
        particle.Size = Vector2.new(w, roll(26, 52))
        particle.VY = roll(950, 1400)
        particle.VX = particle.VY * 0.12
        particle.Sway, particle.Spin = 0, 0
        particle.Rotation = -math.deg(math.atan2(particle.VX, particle.VY))
        particle.Alpha = roll(0, 0.35)
        particle.X = roll(-0.15 * width, width)
        particle.Y = anywhere and roll(-40, height) or roll(-120, -particle.Size.Y)
    elseif kind == "Snow" then
        local s = roll(6, 17)
        particle.Size = Vector2.new(s, s)
        particle.VY = roll(30, 55) * (0.6 + s / 17)
        particle.VX = roll(-8, 14)
        particle.Sway = roll(12, 38)
        particle.Frequency = roll(0.5, 1.3)
        particle.Spin = roll(-60, 60)
        particle.Rotation = roll(0, 360)
        particle.Alpha = roll(0.05, 0.45)
        particle.X = roll(0, width)
        particle.Y = anywhere and roll(-20, height) or roll(-60, -s)
    elseif kind == "Feathers" then
        -- Three depths: small and faint far away, sharp in the middle, and a
        -- few large soft ones up close. Nearer feathers fall faster.
        local depth = roll(0, 1)
        local s, image, order
        if depth < 0.14 then
            s, order = roll(96, 132), 4
            image = Assets.FeatherSoft
            particle.Alpha = roll(0.68, 0.8)
        elseif depth < 0.62 then
            s, order = roll(54, 80), 3
            image = roll(0, 1) < 0.5 and Assets.FeatherA or Assets.FeatherB
            particle.Alpha = roll(0.02, 0.22)
        else
            s, order = roll(30, 42), 2
            image = roll(0, 1) < 0.5 and Assets.FeatherA or Assets.FeatherB
            particle.Alpha = roll(0.38, 0.58)
        end
        if image and WEATHER.Feathers.Image then
            particle.Label.Image = image
        end
        particle.Label.ZIndex = order
        particle.Size = Vector2.new(s, s)
        particle.VY = 14 + s * 0.4
        particle.VX = roll(-4, 4)
        particle.Sway = s * roll(0.5, 0.95)
        particle.Frequency = roll(1.05, 1.5) * (60 / (s + 30)) ^ 0.35
        particle.Tumble = roll(0.35, 0.6)
        particle.Spin = 0
        particle.Tilt = (roll(0, 1) < 0.5 and -1 or 1) * roll(35, 95)
        particle.Turn = roll(-5, 5)
        particle.Rotation = particle.Tilt
        particle.Tone = Theme.Accent:Lerp(Color3.new(1, 1, 1), roll(0.25, 0.75))
        particle.Color = particle.Tone
        -- Each feather keeps to its own lane so they never bunch up.
        particle.Lane = particle.Lane or roll(0, 1)
        particle.X = (particle.Lane + roll(-0.05, 0.05)) * width
        particle.Y = anywhere and ((particle.Lane * 7.3) % 1 * 1.2 - 0.1) * height or -s - roll(0, height * 0.2)
    elseif kind == "Sakura" then
        local s = roll(7, 14)
        particle.Size = Vector2.new(s, s * roll(0.55, 0.75))
        particle.VY = roll(35, 70)
        particle.VX = roll(18, 45)
        particle.Sway = roll(14, 34)
        particle.Frequency = roll(0.6, 1.4)
        particle.Flutter = roll(1.2, 2.6)
        particle.Spin = roll(-90, 90)
        particle.Rotation = roll(0, 360)
        particle.Alpha = roll(0.05, 0.35)
        particle.Color = Color3.fromRGB(255, 205, 220):Lerp(Color3.fromRGB(255, 140, 180), roll(0, 1))
        particle.X = roll(-0.25 * width, width)
        particle.Y = anywhere and roll(-20, height) or roll(-60, -s)
    elseif kind == "Fireflies" then
        -- They wander instead of crossing the screen, and live a few seconds:
        -- fade in, pulse, fade out, then turn up somewhere else.
        local s = roll(14, 28)
        particle.Size = Vector2.new(s, s)
        particle.VY = roll(-14, 8)
        particle.VX = roll(-12, 12)
        particle.Sway = roll(10, 30)
        particle.SwayY = roll(8, 22)
        particle.Frequency = roll(0.3, 0.8)
        particle.Spin, particle.Rotation = 0, 0
        particle.Alpha = roll(0, 0.25)
        particle.Life = roll(5, 11)
        particle.Age = anywhere and roll(0, particle.Life) or 0
        particle.Pulse = roll(1.5, 3.5)
        particle.Color = Color3.fromRGB(200, 255, 120):Lerp(Color3.fromRGB(255, 230, 120), roll(0, 1))
        particle.X = roll(0, width)
        particle.Y = roll(height * 0.15, height)
    elseif kind == "Matrix" then
        local definition = WEATHER.Matrix
        if not definition.List then
            definition.List = {}
            for _, code in utf8.codes(definition.Glyphs) do
                table.insert(definition.List, utf8.char(code))
            end
        end
        local list = definition.List
        local s = math.floor(roll(12, 19))
        local length = math.floor(roll(8, 20))
        particle.TextSize = s
        particle.Size = Vector2.new(s + 6, s * length)
        particle.VY = roll(160, 360) * (s / 15)
        particle.VX, particle.Sway, particle.Spin, particle.Rotation = 0, 0, 0, 0
        -- Smaller columns read as further away: dimmer.
        particle.Alpha = roll(0, 0.25) + (19 - s) * 0.04
        particle.X = math.floor(roll(0, width) / 18) * 18 + 9
        particle.Y = anywhere and roll(-particle.Size.Y / 2, height) or -particle.Size.Y / 2 - roll(0, 240)
        particle.Chars = {}
        for index = 1, length do
            particle.Chars[index] = list[math.random(#list)]
        end
        particle.Shuffle = roll(0.05, 0.2)
    else
        local s = roll(4, 12)
        particle.Size = Vector2.new(s, s)
        particle.VY = -roll(60, 170)
        particle.VX = roll(-12, 12)
        particle.Sway = roll(8, 28)
        particle.Frequency = roll(1, 2.4)
        particle.Spin = roll(-140, 140)
        particle.Rotation = roll(0, 360)
        particle.Alpha = roll(0, 0.3)
        particle.Color = Color3.fromRGB(255, 70, 20):Lerp(Color3.fromRGB(255, 190, 70), roll(0, 1))
        particle.X = roll(0, width)
        particle.Y = anywhere and roll(height * 0.2, height + 10) or height + roll(10, 80)
    end
    local label = particle.Label
    if kind == "Rain" then
        label.Size = UDim2.fromOffset(particle.Size.X / RAIN_STREAK.X, particle.Size.Y / RAIN_STREAK.Y)
    else
        label.Size = UDim2.fromOffset(particle.Size.X, particle.Size.Y)
    end
    if kind == "Matrix" then
        label.TextSize = particle.TextSize
        label.Text = table.concat(particle.Chars, "\n")
    elseif kind == "Sakura" then
        label.BackgroundColor3 = particle.Color
    else
        label.ImageColor3 = particle.Color
            or (kind == "Rain" and Color3.fromRGB(190, 210, 245) or Color3.new(1, 1, 1))
    end
end

function Window:_buildBackdrop(opts)
    local layer = create("Frame", {
        Name = "Backdrop",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Visible = false,
        ZIndex = 0,
        Parent = self.Gui,
    })
    local tint = create("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Color3.new(0, 0, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 0,
        Parent = layer,
    })
    -- Darker towards the top and bottom edges.
    create("UIGradient", {
        Rotation = 90,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0),
            NumberSequenceKeypoint.new(0.5, 0.3),
            NumberSequenceKeypoint.new(1, 0),
        }),
        Parent = tint,
    })
    -- Heat rising from the bottom of the screen, hell fire only.
    local heat = create("Frame", {
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.fromScale(0, 1),
        Size = UDim2.fromScale(1, 0.5),
        BackgroundColor3 = Color3.fromRGB(255, 60, 15),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 1,
        Parent = layer,
    })
    create("UIGradient", {
        Rotation = 90,
        Transparency = NumberSequence.new(1, 0),
        Parent = heat,
    })
    -- Holds the heat and the particles so both move together between the
    -- screen and the window.
    local field = create("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        ClipsDescendants = true,
        ZIndex = 2,
        Parent = layer,
    })
    heat.Parent = field
    self._backdrop = layer
    self._backdropTintFrame = tint
    self._backdropHeat = heat
    self._weatherField = field
    self._weatherParticles = {}
    self._backdropFade = 0
    self._weatherKick = 0
    self._backdropShown = false
    self._backdropEnabled = opts.Enabled ~= false
    self._backdropTint = math.clamp(tonumber(opts.Tint) or 0.45, 0, 1)
    self._backdropDim = opts.Dim ~= false
    self._dimLevel = self._backdropDim and 1 or 0
    self._weatherDensity = math.clamp(tonumber(opts.Density) or 1, 0, 3)
    self._weatherSpeed = math.clamp(tonumber(opts.Speed) or 1, 0.1, 3)
    self.Weather = weatherName(opts.Weather == nil and "Feathers" or opts.Weather)
    self.WeatherMode = "Screen"
    -- Feathers fall inside the window unless the script asks for the screen.
    self:SetWeatherMode(opts.Mode == nil and self.Weather == "Feathers" and "UI" or opts.Mode)
    self:_rebuildWeather()
    table.insert(self._frameSteps, function(deltaTime)
        self:_stepBackdrop(deltaTime)
    end)
end

-- The area the particles cover, in the field's own (unscaled) units.
function Window:_weatherSize()
    if self.WeatherMode == "UI" then
        return Vector2.new(self.Root.Size.X.Offset, self.Root.Size.Y.Offset)
    end
    return self.Gui.AbsoluteSize
end

function Window:_rebuildWeather()
    for _, particle in ipairs(self._weatherParticles) do
        particle.Label:Destroy()
    end
    self._weatherParticles = {}
    local definition = WEATHER[self.Weather]
    if not definition then
        return
    end
    -- The glow along the bottom: red heat for hell fire, a soft tint for the
    -- others that ask for one.
    self._backdropHeat.BackgroundColor3 = definition.Glow or Color3.fromRGB(255, 60, 15)
    local size = self:_weatherSize()
    -- The window is a fraction of the screen, so it gets fewer particles.
    local count = definition.Count * self._weatherDensity * (self.WeatherMode == "UI" and 0.45 or 1)
    for index = 1, math.floor(count + 0.5) do
        local instance, property
        if definition.Text then
            property = "TextTransparency"
            instance = create("TextLabel", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                BackgroundTransparency = 1,
                Text = "",
                TextColor3 = Color3.fromRGB(90, 255, 140),
                TextTransparency = 1,
                FontFace = Font.fromEnum(Enum.Font.Code),
                TextXAlignment = Enum.TextXAlignment.Center,
                TextYAlignment = Enum.TextYAlignment.Top,
                LineHeight = 1,
                ZIndex = 2,
                Parent = self._weatherField,
            })
            -- A fading tail and a pale leading glyph.
            create("UIGradient", {
                Rotation = 90,
                Color = ColorSequence.new({
                    ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
                    ColorSequenceKeypoint.new(0.88, Color3.new(1, 1, 1)),
                    ColorSequenceKeypoint.new(1, Color3.fromRGB(235, 255, 240)),
                }),
                Transparency = NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 1),
                    NumberSequenceKeypoint.new(0.6, 0.45),
                    NumberSequenceKeypoint.new(1, 0),
                }),
                Parent = instance,
            })
        elseif definition.Petal then
            property = "BackgroundTransparency"
            instance = create("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                BackgroundColor3 = Color3.fromRGB(255, 190, 210),
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                ZIndex = 2,
                Parent = self._weatherField,
            })
            corner(instance, UDim.new(1, 0))
            create("UIGradient", {
                Rotation = 35,
                Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(235, 200, 215)),
                Parent = instance,
            })
        else
            property = "ImageTransparency"
            instance = create("ImageLabel", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                BackgroundTransparency = 1,
                Image = definition.Image or "",
                ImageTransparency = 1,
                ScaleType = definition.Stretch and Enum.ScaleType.Stretch or Enum.ScaleType.Fit,
                ZIndex = 2,
                Parent = self._weatherField,
            })
            if definition.Icon and not definition.Image then
                applyIcon(instance, definition.Icon)
            end
        end
        local particle = { Label = instance, Property = property, Lane = (index * 0.618034) % 1 }
        seedParticle(self.Weather, particle, size.X, size.Y, true)
        table.insert(self._weatherParticles, particle)
    end
end

-- A slow breeze that changes its mind, plus the push of the window being
-- dragged: the feathers lag behind it, then settle.
function Window:_featherWind(deltaTime)
    local now = os.clock()
    local at = self.Root.AbsolutePosition
    local moved = (at - (self._windAt or at)) / math.max(deltaTime, 1 / 240)
    self._windAt = at
    local push = (self._windPush or Vector2.zero) * math.exp(-2.2 * deltaTime)
    if self.WeatherMode == "UI" then
        push -= moved * math.min(deltaTime * 3, 0.2)
    end
    if push.Magnitude > 260 then
        push = push.Unit * 260
    end
    self._windPush = push
    return push + Vector2.new(math.sin(now * 0.31) * 9 + math.sin(now * 0.83 + 1.7) * 6, 0)
end

-- Panels turn to tinted glass while feathers fall inside the window, so they
-- can be seen drifting behind them. Popped-out panels stay solid.
function Window:_feathersInside()
    return self._backdrop ~= nil and self._backdropEnabled and self.Weather == "Feathers" and self.WeatherMode == "UI"
end

function Window:_glass(frame)
    self._glassFrames = self._glassFrames or {}
    local function apply()
        local popped = self._popLayer and frame:IsDescendantOf(self._popLayer)
        frame.BackgroundTransparency = self:_feathersInside() and not popped and 0.3 or 0
    end
    self._glassFrames[frame] = apply
    frame.AncestryChanged:Connect(apply)
    frame.Destroying:Connect(function()
        self._glassFrames[frame] = nil
    end)
    apply()
end

function Window:_refreshGlass()
    for _, apply in pairs(self._glassFrames or {}) do
        apply()
    end
    self:SetTransparent(self.Transparent)
end

function Window:_stepBackdrop(deltaTime)
    local target = self._backdropShown and 1 or 0
    local fade = self._backdropFade
    if fade == target and target == 0 then
        return
    end
    if fade < target then
        fade = math.min(fade + deltaTime / 0.45, target)
    elseif fade > target then
        fade = math.max(fade - deltaTime / 0.25, target)
    end
    self._backdropFade = fade
    if fade <= 0 then
        self._backdrop.Visible = false
        self._weatherField.Visible = false
        return
    end
    local eased = 1 - (1 - fade) ^ 3
    local kind = self.Weather
    -- The dim eases on its own so turning it off doesn't touch the weather.
    local dim = self._dimLevel
    if self._backdropDim then
        dim = math.min(dim + deltaTime / 0.3, 1)
    else
        dim = math.max(dim - deltaTime / 0.3, 0)
    end
    self._dimLevel = dim
    self._backdropTintFrame.BackgroundTransparency = 1 - self._backdropTint * eased * dim
    local definition = WEATHER[kind]
    self._backdropHeat.BackgroundTransparency = kind == "Ember"
        and 1 - (0.22 + math.sin(os.clock() * 2.1) * 0.05) * eased
        or definition and definition.GlowAmount and 1 - (definition.GlowAmount + math.sin(os.clock() * 0.8) * definition.GlowAmount * 0.25) * eased
        or 1

    -- The gust on restore: particles rush in fast and settle back.
    local kick = self._weatherKick
    self._weatherKick = math.max(kick - deltaTime * 1.3, 0)
    local speed = self._weatherSpeed * (1 + kick * kick * 2.5)
    local size = self:_weatherSize()
    local width, height = size.X, size.Y
    local wind = Vector2.zero
    if kind == "Feathers" then
        -- A gust pushes feathers sideways instead of dropping them all at once.
        speed = self._weatherSpeed
        wind = self:_featherWind(deltaTime) + Vector2.new(kick * kick * 120, 0)
    end
    for _, particle in ipairs(self._weatherParticles) do
        particle.Time += deltaTime
        particle.X += particle.VX * deltaTime * speed
        particle.Y += particle.VY * deltaTime * speed
        particle.Rotation += particle.Spin * deltaTime * speed
        local margin = math.max(particle.Size.X, particle.Size.Y)
        if particle.Life then
            particle.Age += deltaTime
        end
        if (particle.Life and particle.Age > particle.Life)
            or (not particle.Life and ((particle.VY > 0 and particle.Y > height + margin) or (particle.VY < 0 and particle.Y < -margin))) then
            seedParticle(kind, particle, width, height, false)
        elseif particle.X > width + margin * 4 then
            particle.X -= width + margin * 6
        elseif particle.X < -margin * 4 then
            particle.X += width + margin * 6
        end
        local x = particle.X
        local alpha = 1 - particle.Alpha
        if particle.Sway ~= 0 then
            x += math.sin(particle.Time * particle.Frequency + particle.Phase) * particle.Sway
        end
        local y = particle.Y
        local label = particle.Label
        if kind == "Ember" then
            -- Flicker, and burn out on the way up.
            alpha *= math.clamp(particle.Y / (height * 0.85), 0, 1) ^ 0.6
            alpha *= 0.75 + math.sin(particle.Time * 9 + particle.Phase) * 0.25
        elseif kind == "Feathers" then
            -- Falls the way a feather does: rocks from side to side along a
            -- shallow arc, hangs at each end, and rolls around its shaft.
            local span = particle.Size.X
            local angle = particle.Time * particle.Frequency + particle.Phase
            local near = span / 70
            particle.X += wind.X * near * deltaTime
            particle.Y += wind.Y * near * deltaTime
            if particle.X > width + span then
                particle.X -= width + span * 2
            elseif particle.X < -span then
                particle.X += width + span * 2
            end
            y += math.cos(angle * 2) * particle.Sway * 0.16
            particle.Tilt += particle.Turn * deltaTime
            particle.Rotation = particle.Tilt - math.sin(angle) * 34
            local turn = math.cos(angle * particle.Tumble + particle.Phase * 3)
            label.Size = UDim2.fromOffset(span * (0.28 + 0.72 * math.sqrt(turn * turn * 0.94 + 0.06)), span)
            -- Catches the light as its face comes round.
            label.ImageColor3 = particle.Tone:Lerp(Color3.new(1, 1, 1), math.max(turn, 0) ^ 5 * 0.45)
            if self.WeatherMode == "UI" then
                -- Rotated images are not clipped by the window, so fade before the edge.
                local edge = math.min(x, width - x, y, height - y) - span * 0.5
                alpha *= math.clamp(edge / 26, 0, 1)
            end
        elseif kind == "Sakura" then
            -- Flip: the petal narrows and widens as it turns over.
            local turn = math.abs(math.cos(particle.Time * particle.Flutter + particle.Phase))
            label.Size = UDim2.fromOffset(particle.Size.X * (0.3 + turn * 0.7), particle.Size.Y)
        elseif kind == "Fireflies" then
            y += math.cos(particle.Time * particle.Frequency * 1.3 + particle.Phase) * particle.SwayY
            local age, life = particle.Age, particle.Life
            alpha *= math.clamp(math.min(age / 1.2, (life - age) / 1.2), 0, 1)
            alpha *= 0.5 + math.sin(particle.Time * particle.Pulse + particle.Phase) * 0.5
        elseif kind == "Matrix" then
            particle.Shuffle -= deltaTime * speed
            if particle.Shuffle <= 0 then
                particle.Shuffle = roll(0.05, 0.2)
                local list = WEATHER.Matrix.List
                local chars = particle.Chars
                chars[math.random(#chars)] = list[math.random(#list)]
                chars[#chars] = list[math.random(#list)]
                label.Text = table.concat(chars, "\n")
            end
        end
        label.Position = UDim2.fromOffset(x, y)
        label.Rotation = particle.Rotation
        label[particle.Property or "ImageTransparency"] = 1 - alpha * eased
    end
end

function Window:_refreshBackdrop(gust)
    if not self._backdrop then
        return
    end
    local shown = self._backdropEnabled and self._introDone and self.Open and not self.Minimized and not self._destroyed
    if shown and not self._backdropShown then
        self._backdrop.Visible = true
        self._weatherField.Visible = true
        if self._backdropFade <= 0 then
            local size = self:_weatherSize()
            for _, particle in ipairs(self._weatherParticles) do
                seedParticle(self.Weather, particle, size.X, size.Y, true)
            end
        end
        if gust then
            self._weatherKick = 1
        end
    end
    self._backdropShown = shown == true
end

function Window:SetBackdrop(enabled)
    if not self._backdrop then
        return
    end
    self._backdropEnabled = enabled ~= false
    self:_refreshBackdrop(true)
    self:_refreshGlass()
end

function Window:SetBackdropTint(amount)
    if not self._backdrop then
        return
    end
    self._backdropTint = math.clamp(tonumber(amount) or 0.45, 0, 1)
end

-- Turns the black tint on or off, leaving the weather running.
function Window:SetDim(enabled)
    if not self._backdrop then
        return
    end
    self._backdropDim = enabled ~= false
end

function Window:SetWeatherMode(mode)
    if not self._backdrop then
        return
    end
    mode = weatherMode(mode)
    local field = self._weatherField
    if mode == "UI" then
        -- Under everything else in the body: sidebar, content and glows.
        field.ZIndex = 0
        field.Parent = self.Body
    else
        field.ZIndex = 2
        field.Parent = self._backdrop
    end
    if mode == self.WeatherMode then
        return
    end
    self.WeatherMode = mode
    self:_rebuildWeather()
    self:_refreshGlass()
    if self._backdropShown then
        self._weatherKick = 1
    end
end

function Window:SetWeather(name)
    if not self._backdrop then
        return
    end
    local kind = weatherName(name)
    if kind == self.Weather then
        return
    end
    self.Weather = kind
    self:_rebuildWeather()
    self:_refreshGlass()
    if self._backdropShown then
        self._weatherKick = 1
    end
end

function Window:SetWeatherDensity(density)
    if not self._backdrop then
        return
    end
    self._weatherDensity = math.clamp(tonumber(density) or 1, 0, 3)
    self:_rebuildWeather()
end

function Window:SetWeatherSpeed(speed)
    if not self._backdrop then
        return
    end
    self._weatherSpeed = math.clamp(tonumber(speed) or 1, 0.1, 3)
end

-- Minimize: the window folds into a Dynamic Island style pill hanging from
-- the top of the screen. Compact, it shows the logo and a live meter of
-- running toggles. Hovering springs it open into a session card: the
-- player, the game and session time, frame rate and ping meters, the server
-- and running counts, and the key that reopens the window. A
-- notification while minimized opens it briefly to show it. Click or tap
-- restores.

-- One table, not separate locals: the main chunk is at Luau's 200 local limit.
local Mini = {
    -- Generous touch target, quiet compact silhouette, deliberate card spacing.
    Top = 12,
    Width = UserInputService.TouchEnabled and 224 or 212,
    Height = UserInputService.TouchEnabled and 44 or 40,
    Wide = 360,
    Radius = 24,
    Bars = 4,
    Pinned = 6,
}

-- The morph is carried by a plain "ghost" panel drawn over the window. The
-- window body itself never moves or fades, so nothing has to be laid out
-- again mid-animation: the ghost covers it, the window is hidden underneath,
-- and on the way back the window is shown under the ghost before it clears.
local function makeGhost(window, position, size, radius)
    if window._ghost then
        window._ghost:Destroy()
    end
    local ghost = create("Frame", {
        Position = UDim2.fromOffset(position.X, position.Y),
        Size = UDim2.fromOffset(size.X, size.Y),
        BackgroundColor3 = Theme.Background,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ZIndex = 29,
        Parent = window.Gui,
    })
    local ghostCorner = Library._fixedCorner(ghost, UDim.new(0, radius))
    local ghostStroke = stroke(ghost, Theme.Stroke, 1)
    window._ghost = ghost
    return ghost, ghostStroke, ghostCorner
end

local function morphGhost(ghost, ghostCorner, position, size, radius, duration)
    tween(ghost, {
        Position = UDim2.fromOffset(position.X, position.Y),
        Size = UDim2.fromOffset(size.X, size.Y),
    }, duration, Enum.EasingStyle.Quint)
    tween(ghostCorner, { CornerRadius = UDim.new(0, radius) }, duration, Enum.EasingStyle.Quint)
end

local function dissolve(window, ghost, ghostStroke, duration)
    tween(ghost, { BackgroundTransparency = 1 }, duration, Enum.EasingStyle.Quad)
    tween(ghostStroke, { Transparency = 1 }, duration, Enum.EasingStyle.Quad)
    task.delay(duration + 0.02, function()
        if window._ghost == ghost then
            window._ghost = nil
        end
        ghost:Destroy()
    end)
end

function Window:_buildMiniBar()
    if self.MiniBar then
        return self.MiniBar
    end
    local gui = self.Gui
    local function wideWidth()
        return math.max(1, math.min(Mini.Wide, (gui.AbsoluteSize.X - 24) / self:_dpi()))
    end

    -- The island itself: a themed pill hanging from the top of the screen. It
    -- is a canvas so its rounded shape clips whatever layer is showing.
    local island = create("CanvasGroup", {
        Name = "Island",
        AnchorPoint = Vector2.new(0.5, 0),
        Position = UDim2.new(0.5, 0, 0, Mini.Top),
        Size = UDim2.fromOffset(Mini.Width, Mini.Height),
        BackgroundColor3 = Theme.Background,
        BorderSizePixel = 0,
        GroupTransparency = 1,
        Visible = false,
        ZIndex = 30,
        Parent = gui,
    })
    local islandCorner = Library._fixedCorner(island, UDim.new(0, Mini.Height / 2))
    local islandStroke = stroke(island, Theme.Stroke, 1)
    islandStroke.Transparency = 0.32

    local islandScale = create("UIScale", { Parent = island })
    self._miniScale = islandScale
    -- How far the split bubble is out of the pill: drawn back in while the
    -- island is open, budded off again once it settles to the pill.
    local merge = create("NumberValue", { Value = 1, Parent = island })
    local mergeTween
    self._miniOrb = island

    -- The wide layers keep a fixed width, so nothing reflows while the island
    -- grows around them.
    local function layer(name)
        return create("CanvasGroup", {
            Name = name,
            AnchorPoint = Vector2.new(0.5, 0),
            Position = UDim2.fromScale(0.5, 0),
            Size = UDim2.new(0, wideWidth(), 0, 400),
            BackgroundTransparency = 1,
            GroupTransparency = 1,
            Parent = island,
        })
    end

    -- Compact: the logo leading, a live meter of running toggles trailing.
    -- A raised theme surface, lit from the top, so the pill isn't a flat
    -- slab; it fades with the layer, leaving the open card on Background.
    local compact = create("CanvasGroup", {
        Name = "Compact",
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Theme.Surface2,
        BorderSizePixel = 0,
        Parent = island,
    })
    create("UIGradient", {
        Rotation = 90,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0),
            NumberSequenceKeypoint.new(1, 0.32),
        }),
        Parent = compact,
    })
    -- The logo sits in a soft accent disc, like an app glyph.
    local logoDisc = create("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 6, 0.5, 0),
        Size = UDim2.fromOffset(Mini.Height - 12, Mini.Height - 12),
        BackgroundColor3 = Theme.Accent,
        BackgroundTransparency = 0.86,
        BorderSizePixel = 0,
        Parent = compact,
    })
    corner(logoDisc, UDim.new(1, 0))
    local logo = create("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(16, 16),
        BackgroundTransparency = 1,
        ImageColor3 = Theme.Accent,
        ScaleType = Enum.ScaleType.Fit,
        Parent = logoDisc,
    })
    applyIcon(logo, self._logoIcon, true)
    -- The script's name beside the logo, so the pill reads at a glance.
    local miniTitle = label({
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, Mini.Height + 2, 0.5, -7),
        Size = UDim2.new(1, -Mini.Height - 2 - 72, 0, 18),
        Text = self.Title,
        TextSize = 13,
        FontFace = Fonts.Bold,
        TextColor3 = Theme.Text,
        Parent = compact,
    })
    local miniSubtitle = label({
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, Mini.Height + 2, 0.5, 9),
        Size = UDim2.new(1, -Mini.Height - 76, 0, 13),
        Text = "UI minimized",
        TextSize = 10,
        TextColor3 = Theme.Muted,
        Parent = compact,
    })
    local meter = create("Frame", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -14, 0.5, 0),
        Size = UDim2.fromOffset(0, 18),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1,
        Parent = compact,
    })
    create("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        HorizontalAlignment = Enum.HorizontalAlignment.Right,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 7),
        Parent = meter,
    })
    local barsHolder = create("Frame", {
        Size = UDim2.fromOffset(Mini.Bars * 3 + (Mini.Bars - 1) * 2, 16),
        BackgroundTransparency = 1,
        Visible = false,
        LayoutOrder = 1,
        Parent = meter,
    })
    local bars = {}
    for index = 1, Mini.Bars do
        local bar = create("Frame", {
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, (index - 1) * 5, 0.5, 0),
            Size = UDim2.fromOffset(3, 3),
            BackgroundColor3 = Theme.Muted,
            BorderSizePixel = 0,
            Parent = barsHolder,
        })
        corner(bar, UDim.new(1, 0))
        bars[index] = bar
    end
    local countLabel = label({
        Size = UDim2.fromOffset(0, 18),
        AutomaticSize = Enum.AutomaticSize.X,
        Text = "",
        TextSize = 13,
        FontFace = Fonts.Bold,
        TextTruncate = Enum.TextTruncate.None,
        Visible = false,
        LayoutOrder = 2,
        Parent = meter,
    })
    -- Idle (nothing running): a health dot tinted by frame rate and the
    -- session clock, so the pill never sits empty.
    local idleDot = create("Frame", {
        Size = UDim2.fromOffset(6, 6),
        BackgroundColor3 = Theme.Accent,
        BorderSizePixel = 0,
        LayoutOrder = -1,
        Parent = meter,
    })
    corner(idleDot, UDim.new(1, 0))
    local idleLabel = label({
        Size = UDim2.fromOffset(0, 18),
        AutomaticSize = Enum.AutomaticSize.X,
        Text = "0s",
        TextSize = 12,
        FontFace = Fonts.Bold,
        TextColor3 = Theme.Muted,
        TextTruncate = Enum.TextTruncate.None,
        LayoutOrder = 0,
        Parent = meter,
    })

    -- Expanded, on hover: the player's session.
    local expanded = layer("Expanded")
    local expandedList = create("Frame", {
        Position = UDim2.fromOffset(18, 16),
        Size = UDim2.new(1, -36, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Parent = expanded,
    })
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 8),
        Parent = expandedList,
    })
    local eyebrow = label({
        Name = "SessionEyebrow",
        Size = UDim2.new(1, 0, 0, 16),
        Text = "LIVE SESSION",
        TextSize = 10,
        FontFace = Fonts.Bold,
        TextColor3 = Theme.Accent,
        LayoutOrder = 0,
        Parent = expandedList,
    })
    -- The open card is the player's session, like a now-playing card: who
    -- and where on top with the session clock, two wide meters for frame
    -- rate and ping, then chips for the server and what's running.
    local top = create("Frame", {
        Size = UDim2.new(1, 0, 0, 48),
        BackgroundTransparency = 1,
        LayoutOrder = 1,
        Parent = expandedList,
    })
    local face = create("ImageLabel", {
        Size = UDim2.fromOffset(48, 48),
        BackgroundColor3 = Theme.Surface3,
        BorderSizePixel = 0,
        Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(LocalPlayer.UserId) .. "&w=150&h=150",
        Parent = top,
    })
    corner(face, UDim.new(0, 12))
    local facePlaceholder = create("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(20, 20),
        BackgroundTransparency = 1,
        ImageColor3 = Theme.Muted,
        ImageTransparency = 1,
        ScaleType = Enum.ScaleType.Fit,
        Parent = face,
    })
    applyIcon(facePlaceholder, "user")
    self:_trackAvatar(face, facePlaceholder)
    local nameLabel = label({
        Position = UDim2.fromOffset(60, 5),
        Size = UDim2.new(1, -142, 0, 20),
        TextSize = 15,
        FontFace = Fonts.Bold,
        TextColor3 = Theme.Text,
        Parent = top,
    })
    self:_trackName(nameLabel, "Display")
    local tabLabel = label({
        Position = UDim2.fromOffset(60, 26),
        Size = UDim2.new(1, -142, 0, 15),
        Text = "",
        TextSize = 12,
        FontFace = Fonts.Regular,
        TextColor3 = Theme.Muted,
        Parent = top,
    })
    task.spawn(function()
        tabLabel.Text = detectGameName()
    end)
    local sessionLabel = label({
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, 0, 0, 3),
        Size = UDim2.fromOffset(78, 24),
        Text = "0s",
        TextSize = 20,
        FontFace = Fonts.Bold,
        TextColor3 = Theme.Text,
        TextXAlignment = Enum.TextXAlignment.Right,
        Parent = top,
    })
    label({
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, 0, 0, 27),
        Size = UDim2.fromOffset(78, 14),
        Text = "session",
        TextSize = 12,
        FontFace = Fonts.Regular,
        TextColor3 = Theme.Muted,
        TextXAlignment = Enum.TextXAlignment.Right,
        Parent = top,
    })

    -- Two readouts: a large number with its unit, a caption, and a thin
    -- line under them that fills and tints with how healthy it is.
    local meters = create("Frame", {
        Size = UDim2.new(1, 0, 0, 62),
        BackgroundTransparency = 1,
        LayoutOrder = 2,
        Parent = expandedList,
    })
    local function meterPill(position, caption)
        local cell = create("Frame", {
            Position = position,
            Size = UDim2.new(0.5, -4, 1, 0),
            BackgroundColor3 = Theme.Surface2,
            BorderSizePixel = 0,
            Parent = meters,
        })
        corner(cell, UDim.new(0, 12))
        local value = label({
            Position = UDim2.fromOffset(12, 7),
            Size = UDim2.new(1, -24, 0, 24),
            Text = "",
            TextSize = 20,
            FontFace = Fonts.Bold,
            TextColor3 = Theme.Text,
            RichText = true,
            Parent = cell,
        })
        label({
            Position = UDim2.fromOffset(12, 33),
            Size = UDim2.new(1, -24, 0, 12),
            Text = caption,
            TextSize = 10,
            FontFace = Fonts.Bold,
            TextColor3 = Theme.Muted,
            Parent = cell,
        })
        local track = create("Frame", {
            AnchorPoint = Vector2.new(0, 1),
            Position = UDim2.new(0, 12, 1, -8),
            Size = UDim2.new(1, -24, 0, 2),
            BackgroundColor3 = Theme.Surface3,
            BorderSizePixel = 0,
            Parent = cell,
        })
        corner(track, UDim.new(1, 0))
        local fill = create("Frame", {
            Size = UDim2.fromScale(0, 1),
            BackgroundColor3 = Theme.Success,
            BorderSizePixel = 0,
            Parent = track,
        })
        corner(fill, UDim.new(1, 0))
        return fill, value
    end
    local fpsFill, fpsValue = meterPill(UDim2.fromScale(0, 0), "FRAME RATE")
    local pingFill, pingValue = meterPill(UDim2.new(0.5, 4, 0, 0), "LATENCY")

    -- Equal, bounded cells: long tab names truncate instead of overflowing.
    local chips = create("Frame", {
        Size = UDim2.new(1, 0, 0, 42),
        BackgroundTransparency = 1,
        LayoutOrder = 3,
        Parent = expandedList,
    })
    local function chipOf(order, name, color)
        local cell = create("Frame", {
            Position = UDim2.new((order - 1) / 3, order == 1 and 0 or 4, 0, 0),
            Size = UDim2.new(1 / 3, -4, 1, 0),
            BackgroundTransparency = 1,
            Parent = chips,
        })
        label({
            Size = UDim2.new(1, -8, 0, 14),
            Text = string.upper(name),
            TextSize = 10,
            FontFace = Fonts.Bold,
            TextColor3 = Theme.Muted,
            Parent = cell,
        })
        return label({
            Position = UDim2.fromOffset(0, 18),
            Size = UDim2.new(1, -8, 0, 18),
            Text = "",
            TextSize = 13,
            FontFace = Fonts.Bold,
            TextColor3 = color or Theme.Text,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Parent = cell,
        })
    end
    local playersValue = chipOf(1, "Players")
    local bigCount = chipOf(2, "Active", Theme.Accent)
    local tabValue = chipOf(3, "Current tab")

    -- Pinned statuses are no longer shown here; the holder stays so the
    -- refresh below has somewhere to keep its rows.
    local rowsHolder = create("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        BackgroundTransparency = 1,
        Visible = false,
        LayoutOrder = 4,
        Parent = expandedList,
    })
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 2),
        Parent = rowsHolder,
    })
    -- What's running, by name, so the count above has something behind it.
    local runningNames = label({
        Size = UDim2.new(1, 0, 0, 15),
        Text = "",
        TextSize = 12,
        FontFace = Fonts.Regular,
        TextColor3 = Theme.Muted,
        RichText = true,
        Visible = false,
        LayoutOrder = 4,
        Parent = expandedList,
    })
    local restoreRow = create("Frame", {
        Name = "RestoreHint",
        Size = UDim2.new(1, 0, 0, 36),
        BackgroundColor3 = Theme.Surface2,
        BorderSizePixel = 0,
        LayoutOrder = 5,
        Parent = expandedList,
    })
    corner(restoreRow, UDim.new(0, 10))
    local hint = label({
        Position = UDim2.fromOffset(12, 0),
        Size = UDim2.new(1, -44, 1, 0),
        TextSize = 12,
        FontFace = Fonts.Bold,
        TextColor3 = Theme.Text,
        Parent = restoreRow,
    })
    local restoreIcon = create("ImageLabel", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -12, 0.5, 0),
        Size = UDim2.fromOffset(16, 16),
        BackgroundTransparency = 1,
        ImageColor3 = Theme.Accent,
        Parent = restoreRow,
    })
    applyIcon(restoreIcon, "arrow-up-right")

    -- Frame rate is counted every frame; the card's values refresh twice a
    -- second while it's open.
    local sessionStart = self._sessionStart or os.clock()
    local frames, frameClock, fps = 0, os.clock(), 60
    self:_listen("Render", function()
        frames += 1
        local now = os.clock()
        if now - frameClock >= 0.5 then
            fps = math.floor(frames / (now - frameClock) + 0.5)
            frames, frameClock = 0, now
        end
    end)
    local function refreshSession()
        sessionLabel.Text = formatDuration(os.clock() - sessionStart)
        idleLabel.Text = sessionLabel.Text
        tween(idleDot, { BackgroundColor3 = Library._healthColor(fps, 50, 30) }, 0.4)
        local unit = '<font size="12" color="#8A8A93"> %s</font>'
        fpsValue.Text = fps .. string.format(unit, "fps")
        tween(fpsFill, {
            Size = UDim2.fromScale(math.clamp(fps / 60, 0.05, 1), 1),
            BackgroundColor3 = Library._healthColor(fps, 50, 30),
        }, 0.4, Enum.EasingStyle.Quint)
        local okPing, ping = pcall(function()
            return math.floor(LocalPlayer:GetNetworkPing() * 1000)
        end)
        ping = okPing and ping or 0
        pingValue.Text = ping .. string.format(unit, "ms")
        -- Lower ping fills more: 40ms or less is full, 400ms and up is low.
        tween(pingFill, {
            Size = UDim2.fromScale(math.clamp(1 - (ping - 40) / 360, 0.05, 1), 1),
            BackgroundColor3 = Library._healthColor(ping, 90, 180, true),
        }, 0.4, Enum.EasingStyle.Quint)
        playersValue.Text = #Players:GetPlayers() .. "/" .. Players.MaxPlayers
        local tab = self.CurrentTab
        tabValue.Text = tab and tab.Name or "-"
    end
    task.spawn(function()
        while island.Parent do
            if island.Visible and self.Minimized then
                refreshSession()
            end
            task.wait(0.5)
        end
    end)

    -- Activity: a notification that arrives while minimized drops in here.
    local activity = layer("Activity")
    local activityList = create("Frame", {
        Position = UDim2.fromOffset(16, 13),
        Size = UDim2.new(1, -32, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Parent = activity,
    })
    local activityChip = create("Frame", {
        Size = UDim2.fromOffset(34, 34),
        BackgroundColor3 = Theme.Accent,
        BackgroundTransparency = 0.85,
        BorderSizePixel = 0,
        Parent = activityList,
    })
    corner(activityChip, UDim.new(1, 0))
    local activityIcon = create("ImageLabel", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(17, 17),
        BackgroundTransparency = 1,
        ImageColor3 = Theme.Accent,
        ScaleType = Enum.ScaleType.Fit,
        Parent = activityChip,
    })
    local activityText = create("Frame", {
        Position = UDim2.fromOffset(46, 0),
        Size = UDim2.new(1, -46, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Parent = activityList,
    })
    create("UIListLayout", {
        SortOrder = Enum.SortOrder.LayoutOrder,
        Padding = UDim.new(0, 1),
        Parent = activityText,
    })
    local activityTitle = label({
        Size = UDim2.new(1, 0, 0, 18),
        TextSize = 14,
        FontFace = Fonts.Bold,
        LayoutOrder = 1,
        Parent = activityText,
    })
    local activityBody = label({
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        TextSize = 12,
        FontFace = Fonts.Regular,
        TextColor3 = Theme.Muted,
        TextWrapped = true,
        TextTruncate = Enum.TextTruncate.None,
        TextYAlignment = Enum.TextYAlignment.Top,
        MaxVisibleGraphemes = 140,
        LayoutOrder = 2,
        Parent = activityText,
    })

    local hit = create("TextButton", {
        Name = "RestoreIsland",
        Size = UDim2.fromScale(1, 1),
        Selectable = true,
        BackgroundTransparency = 1,
        Text = "",
        AutoButtonColor = false,
        ZIndex = 10,
        Parent = island,
    })

    -- Morphing between shapes: the island springs to its new size while the
    -- old layer fades out and the new one fades in just behind it.
    local layers = { Compact = compact, Expanded = expanded, Activity = activity }
    local mode = "Compact"
    local modeToken = 0
    local sizeTween, cornerTween
    local hovered, pressed = false, false
    local hoverToken = 0
    local dragFrom, dragAnchor, dragging, dragged = nil, nil, false, false
    local activityToken = 0
    local activityLive = false

    local function shapeFor(name)
        if name == "Expanded" then
            return Vector2.new(wideWidth(), math.floor(expandedList.AbsoluteSize.Y / islandScale.Scale + 32 + 0.5)), Mini.Radius
        elseif name == "Activity" then
            return Vector2.new(wideWidth(), math.floor(math.max(activityList.AbsoluteSize.Y / islandScale.Scale, 34) + 26 + 0.5)), Mini.Radius
        end
        return Vector2.new(Mini.Width, Mini.Height), Mini.Height / 2
    end

    -- Where the island hangs: the top centre of its shape, as fractions of
    -- the screen so it keeps its spot across resolutions. Dragging moves it;
    -- each shape is clamped on screen, so the wide card slides in from an edge
    -- and the pill goes back to its spot when it folds.
    local saved = self:_readConfigSettings().IslandPosition
    if type(saved) == "table" and tonumber(saved.X) and tonumber(saved.Y) then
        self._islandAnchor = Vector2.new(math.clamp(tonumber(saved.X), 0, 1), math.clamp(tonumber(saved.Y), 0, 1))
    end
    local positionTween
    local function anchorPixels()
        local view = gui.AbsoluteSize
        local anchor = self._islandAnchor
        if not anchor then
            return Vector2.new(view.X / 2, Mini.Top)
        end
        return Vector2.new(anchor.X * view.X, anchor.Y * view.Y)
    end
    local function islandSpot(size, from)
        local view = gui.AbsoluteSize
        size *= self:_dpi()
        local spot = from or anchorPixels()
        local margin = 6
        local x = math.clamp(spot.X, size.X / 2 + margin, math.max(view.X - size.X / 2 - margin, size.X / 2 + margin))
        local y = math.clamp(spot.Y, margin, math.max(view.Y - size.Y - margin, margin))
        return Vector2.new(x, y)
    end
    local function placeIsland(size, duration, style)
        local spot = islandSpot(size)
        if positionTween then
            positionTween:Cancel()
            positionTween = nil
        end
        if duration and duration > 0 then
            positionTween = tween(island, { Position = UDim2.fromOffset(spot.X, spot.Y) }, duration, style or Enum.EasingStyle.Quint)
        else
            island.Position = UDim2.fromOffset(spot.X, spot.Y)
        end
    end
    self._islandReset = function()
        self._islandAnchor = nil
        if island.Visible then
            placeIsland(Vector2.new(island.Size.X.Offset, island.Size.Y.Offset), 0.35)
        end
    end

    local function setMode(name, instant)
        expanded.Size = UDim2.new(0, wideWidth(), 0, 400)
        activity.Size = UDim2.new(0, wideWidth(), 0, 400)
        local size, radius = shapeFor(name)
        local changed = name ~= mode
        mode = name
        island:SetAttribute("IslandMode", name)
        modeToken += 1
        local token = modeToken
        local current = Vector2.new(island.Size.X.Offset, island.Size.Y.Offset)
        local growing = size.X > current.X + 1 or size.Y > current.Y + 1
        local duration = instant and 0 or (growing and 0.5 or 0.38)
        -- A snap must stop a morph still in flight, or it keeps writing the
        -- old shape over the new one.
        if sizeTween then
            sizeTween:Cancel()
        end
        if cornerTween then
            cornerTween:Cancel()
        end
        placeIsland(size, duration)
        sizeTween = tween(island, { Size = UDim2.fromOffset(size.X, size.Y) }, duration, growing and Enum.EasingStyle.Back or Enum.EasingStyle.Quint)
        cornerTween = tween(islandCorner, { CornerRadius = UDim.new(0, radius) }, duration, Enum.EasingStyle.Quint)
        -- The iOS island gives a soft squeeze as it swells open, then springs
        -- back, so the morph reads as one elastic body rather than a resize.
        if changed and not instant and not pressed and not dragging then
            islandScale.Scale = (growing and 0.96 or 1.03) * self:_dpi()
            tween(islandScale, { Scale = self:_dpi() }, growing and 0.55 or 0.4, Enum.EasingStyle.Back)
        end
        if changed or instant then
            if mergeTween then
                mergeTween:Cancel()
                mergeTween = nil
            end
            if instant then
                merge.Value = name == "Compact" and 1 or 0
            elseif name == "Compact" then
                -- Wait for the pill to shrink most of the way, then bud off.
                task.delay(duration * 0.55, function()
                    if modeToken == token then
                        mergeTween = tween(merge, { Value = 1 }, 0.6, Enum.EasingStyle.Back)
                    end
                end)
            else
                mergeTween = tween(merge, { Value = 0 }, 0.2, Enum.EasingStyle.Quint)
            end
        end
        if not changed and not instant then
            -- A refit (same shape, new height) bumps the token, which cancels
            -- a fade-in still waiting from the morph; finish it here or the
            -- card stays black until the next hover.
            local target = layers[name]
            if target.GroupTransparency > 0 then
                tween(target, { GroupTransparency = 0 }, 0.22, Enum.EasingStyle.Quad)
            end
            if target ~= compact and target.Position ~= UDim2.fromScale(0.5, 0) then
                tween(target, { Position = UDim2.fromScale(0.5, 0) }, 0.32, Enum.EasingStyle.Quint)
            end
            return
        end
        for key, group in pairs(layers) do
            if key ~= name then
                tween(group, { GroupTransparency = 1 }, instant and 0 or 0.14, Enum.EasingStyle.Quad)
            end
        end
        local target = layers[name]
        if instant then
            target.GroupTransparency = 0
            -- Compact fills the island from its corner; only the wide
            -- layers hang from the centre.
            if target ~= compact then
                target.Position = UDim2.fromScale(0.5, 0)
            end
        else
            -- The new layer rises a few pixels into place as it fades in, so
            -- the content reads as arriving with the shape, not popping in.
            if target ~= compact then
                target.Position = UDim2.new(0.5, 0, 0, 6)
            end
            task.delay(0.1, function()
                if modeToken == token and self.Minimized and not self._destroyed and island.Parent then
                    tween(target, { GroupTransparency = 0 }, 0.22, Enum.EasingStyle.Quad)
                    if target ~= compact then
                        tween(target, { Position = UDim2.fromScale(0.5, 0) }, 0.32, Enum.EasingStyle.Quint)
                    end
                end
            end)
        end
    end

    local function settleMode()
        if hovered and not TOUCH and not dragging then
            setMode("Expanded")
        elseif activityLive then
            setMode("Activity")
        elseif self.IslandStyle == "Always Show" and not dragging then
            self:_refreshMini()
            refreshSession()
            setMode("Expanded")
        else
            setMode("Compact")
        end
    end

    self._islandSettle = function()
        if self.Minimized and island.Visible and not dragging then
            settleMode()
        end
    end

    -- Called by Minimize once the window is out of the way: the island is
    -- reset to its compact pill and its spot handed back for the ghost.
    function self:_miniLand()
        hovered, activityLive = false, false
        activityToken += 1
        islandScale.Scale = self:_dpi()
        setMode("Compact", true)
        local size = Vector2.new(Mini.Width, Mini.Height)
        local spot = islandSpot(size)
        size *= self:_dpi()
        return Vector2.new(spot.X - size.X / 2, spot.Y), size
    end

    hit.MouseEnter:Connect(function()
        if usingTouch() or dragging then
            return
        end
        hovered = true
        hoverToken += 1
        local token = hoverToken
        -- Already open (the pointer left and came back within the grace):
        -- just stay. Otherwise lean in a touch, and only open once the
        -- pointer rests, so sweeping past the island doesn't burst it open.
        if mode == "Expanded" then
            return
        end
        if not pressed then
            tween(islandScale, { Scale = 1.04 * self:_dpi() }, 0.18, Enum.EasingStyle.Quint)
        end
        task.delay(0.12, function()
            if hoverToken == token and hovered and self.Minimized and not dragging then
                self:_refreshMini()
                refreshSession()
                setMode("Expanded")
            end
        end)
    end)
    hit.MouseLeave:Connect(function()
        hovered = false
        hoverToken += 1
        local token = hoverToken
        if not pressed then
            tween(islandScale, { Scale = self:_dpi() }, 0.25, Enum.EasingStyle.Quint)
        end
        -- A grace period: the card shifts while it morphs and clamps on
        -- screen, so a pointer grazing its edge shouldn't snap it shut.
        task.delay(mode == "Expanded" and 0.28 or 0.1, function()
            if hoverToken == token and not hovered and self.Minimized then
                settleMode()
            end
        end)
    end)
    -- Press and pull to move the island anywhere on screen. It folds to the
    -- pill while carried, lifts a little, and a drop near its home at the top
    -- centre snaps back there. A drag never counts as the click that restores.
    hit.InputBegan:Connect(function(input)
        if not isPress(input) then
            return
        end
        pressed = true
        dragged = false
        tween(islandScale, { Scale = 0.95 * self:_dpi() }, 0.12, Enum.EasingStyle.Quad)
        if not self._islandLocked then
            dragFrom = Vector2.new(input.Position.X, input.Position.Y)
            dragAnchor = islandSpot(Vector2.new(Mini.Width, Mini.Height))
        end
    end)
    self:_listen("Changed", function(input)
        if not dragFrom or not isMove(input) or not self.Minimized then
            return
        end
        local delta = Vector2.new(input.Position.X, input.Position.Y) - dragFrom
        if not dragging then
            if delta.Magnitude < (TOUCH and 10 or 6) then
                return
            end
            dragging, dragged = true, true
            hovered = false
            setMode("Compact")
            tween(islandScale, { Scale = 1.06 * self:_dpi() }, 0.2, Enum.EasingStyle.Quint)
        end
        local spot = islandSpot(Vector2.new(Mini.Width, Mini.Height), dragAnchor + delta)
        local view = gui.AbsoluteSize
        self._islandAnchor = Vector2.new(spot.X / math.max(view.X, 1), spot.Y / math.max(view.Y, 1))
        if positionTween then
            positionTween:Cancel()
            positionTween = nil
        end
        island.Position = UDim2.fromOffset(spot.X, spot.Y)
    end)
    table.insert(self._connections, UserInputService.InputEnded:Connect(function(input)
        if not isPress(input) then
            return
        end
        dragFrom = nil
        if pressed then
            pressed = false
            tween(islandScale, { Scale = self:_dpi() }, 0.35, Enum.EasingStyle.Back)
        end
        if dragging then
            dragging = false
            local home = Vector2.new(gui.AbsoluteSize.X / 2, Mini.Top)
            local spot = islandSpot(Vector2.new(Mini.Width, Mini.Height))
            if (spot - home).Magnitude < 28 then
                self._islandAnchor = nil
                placeIsland(Vector2.new(Mini.Width, Mini.Height), 0.35, Enum.EasingStyle.Back)
            end
            local anchor = self._islandAnchor
            self:_writeConfigSettings({ IslandPosition = anchor and { X = anchor.X, Y = anchor.Y } or false })
            hovered = not usingTouch() and pointInside(pointerPosition(), island)
            task.delay(0.1, function()
                if self.Minimized and not dragging then
                    settleMode()
                end
            end)
        end
    end))
    self:_onDpi(function(dpi)
        islandScale.Scale = dpi
        if island.Visible and not dragging then
            setMode(mode, true)
        end
    end)
    -- Keeps the island on screen when the viewport changes size.
    table.insert(self._connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
        if island.Visible and not dragging then
            setMode(mode, true)
        end
    end))
    hit.Activated:Connect(function()
        if dragged then
            dragged = false
            return
        end
        if self.Minimized then
            self:Restore()
        end
    end)
    -- Restore hides the island under the pointer, so MouseLeave never fires.
    self._miniUnhover = function()
        hovered, pressed, activityLive = false, false, false
        dragFrom, dragAnchor, dragging, dragged = nil, nil, false, false
        activityToken += 1
        hoverToken += 1
        modeToken += 1
        if sizeTween then sizeTween:Cancel() end
        if cornerTween then cornerTween:Cancel() end
        if positionTween then positionTween:Cancel() end
        if mergeTween then mergeTween:Cancel() end
        islandScale.Scale = self:_dpi()
        -- Clicked open while expanded: once the island has faded out, fold it
        -- back to the pill so the next minimize starts from it.
        task.delay(0.15, function()
            if not self.Minimized and not self._destroyed and island.Parent then
                setMode("Compact", true)
            end
        end)
    end

    -- A notification while minimized: the island opens to show it for a few
    -- seconds, then folds back.
    self._islandActivity = function(opts)
        if not self.Minimized or not island.Visible then
            return
        end
        local color = NOTIFY_COLORS[opts.Type] or Theme.Accent
        activityTitle.Text = tostring(opts.Title or "Notification")
        activityTitle.TextColor3 = NOTIFY_COLORS[opts.Type] or Theme.Text
        activityBody.Text = tostring(opts.Content or "")
        activityBody.Visible = activityBody.Text ~= ""
        local icon = opts.Icon
        if icon == nil then
            icon = ({ Success = "circle-check", Warning = "triangle-alert", Error = "circle-x" })[opts.Type] or "bell"
        end
        applyIcon(activityIcon, icon)
        if not activityIcon:GetAttribute("CustomIcon") then
            activityIcon.ImageColor3 = color
        end
        activityChip.BackgroundColor3 = color
        activityLive = true
        activityToken += 1
        local token = activityToken
        task.defer(function()
            if activityToken == token and self.Minimized and not self._destroyed and island.Parent and not hovered and not dragging then
                setMode("Activity")
                islandScale.Scale = 0.96 * self:_dpi()
                tween(islandScale, { Scale = self:_dpi() }, 0.4, Enum.EasingStyle.Back)
            end
        end)
        task.delay(math.clamp(tonumber(opts.Duration) or 3, 1.5, 5), function()
            if activityToken == token and not self._destroyed and island.Parent then
                activityLive = false
                if self.Minimized and not hovered then
                    settleMode()
                end
            end
        end)
    end

    -- The meter dances while anything runs and lies flat when nothing does.
    local running = 0
    self:_listen("Render", function()
        if island.Visible and running > 0 and mode == "Compact" then
            local now = os.clock()
            for index, bar in ipairs(bars) do
                local wave = 0.5 + 0.5 * math.sin(now * (6 + index * 1.4) + index * 1.9)
                bar.Size = UDim2.fromOffset(3, math.floor(4 + wave * 11 + 0.5))
            end
        end
    end)

    -- Split, like iOS with two Live Activities: when toggles are running and
    -- a status is pinned, the pill keeps the status (logo leading, value
    -- trailing) and the running meter buds off into its own little circle
    -- beside it. One activity alone stays in the single pill.
    local pinValue = label({
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -14, 0.5, 0),
        Size = UDim2.new(1, -Mini.Height - 16, 0, 18),
        TextSize = 13,
        FontFace = Fonts.Bold,
        TextXAlignment = Enum.TextXAlignment.Right,
        RichText = true,
        TextTransparency = 1,
        Parent = compact,
    })
    local bubble = create("TextButton", {
        Name = "IslandBubble",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Size = UDim2.fromOffset(0, 0),
        BackgroundColor3 = Theme.Surface2,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
        Visible = false,
        ZIndex = 30,
        Parent = gui,
    })
    corner(bubble, UDim.new(1, 0))
    local split = create("NumberValue", { Value = 0, Parent = island })
    local splitOn = false
    local barsScale = create("UIScale", { Parent = barsHolder })
    local pinnedLead = nil
    local function setSplit(on)
        if on == splitOn then
            return
        end
        splitOn = on
        barsHolder.Parent = on and bubble or meter
        barsHolder.AnchorPoint = on and Vector2.new(0.5, 0.5) or Vector2.new(0, 0)
        barsHolder.Position = on and UDim2.fromScale(0.5, 0.5) or UDim2.new()
        barsScale.Scale = on and self:_dpi() or 1 -- the bubble has no scale of its own
        meter.Visible = not on
        tween(pinValue, { TextTransparency = on and 0 or 1 }, 0.2, Enum.EasingStyle.Quad)
        -- Buds off with a spring, and is drawn back in quicker.
        tween(split, { Value = on and 1 or 0 }, on and 0.55 or 0.3, on and Enum.EasingStyle.Back or Enum.EasingStyle.Quint)
        if on then
            islandScale.Scale = 0.96 * self:_dpi()
            tween(islandScale, { Scale = self:_dpi() }, 0.45, Enum.EasingStyle.Back)
        end
    end
    self:_listen("Render", function()
        local t = split.Value * merge.Value
        local shown = island.Visible and t > 0.02 and island.GroupTransparency < 0.5
        bubble.Visible = shown
        if not shown then
            return
        end
        local origin = gui.AbsolutePosition
        local pos, size = island.AbsolutePosition - origin, island.AbsoluteSize
        local d = math.min(size.Y, Mini.Height * self:_dpi())
        local gap = 6
        -- Buds off the side with room to spare: the right, or the left near
        -- the right edge of the screen.
        local right = pos.X + size.X + gap + d <= gui.AbsoluteSize.X
        local edge = right and pos.X + size.X or pos.X
        local dir = right and 1 or -1
        local inner = edge - dir * d * 0.6
        local outer = edge + dir * (gap + d / 2)
        local x = inner + (outer - inner) * t
        local scale = math.clamp(0.35 + 0.65 * t, 0, 1.2)
        -- Liquid: mid-flight the drop stretches along its path and thins,
        -- then rounds back into a circle as it settles.
        local stretch = math.sin(math.clamp(t, 0, 1) * math.pi)
        bubble.Position = UDim2.fromOffset(x, pos.Y + d / 2)
        bubble.Size = UDim2.fromOffset(d * scale * (1 + 0.4 * stretch), d * scale * (1 - 0.18 * stretch))
        bubble.BackgroundTransparency = island.GroupTransparency
    end)
    bubble.Activated:Connect(function()
        if self.Minimized then
            self:Restore()
        end
    end)

    local cardRows = {}
    function self:_refreshMini()
        local count = 0
        for _, element in pairs(Library.Flags) do
            if element._type == "Toggle" and element.Value == true then
                count += 1
            end
        end
        if count ~= running then
            local rising = count > running
            running = count
            countLabel.Text = tostring(count)
            for _, bar in ipairs(bars) do
                tween(bar, { BackgroundColor3 = count > 0 and Theme.Accent or Theme.Muted }, 0.25)
                if count == 0 then
                    tween(bar, { Size = UDim2.fromOffset(3, 3) }, 0.25)
                end
            end
            -- A small bump, like a live activity updating.
            if rising and mode == "Compact" and island.Visible then
                islandScale.Scale = 1.06 * self:_dpi()
                tween(islandScale, { Scale = self:_dpi() }, 0.4, Enum.EasingStyle.Back)
            end
        end
        bigCount.Text = tostring(count)
        local names = {}
        for _, element in pairs(Library.Flags) do
            if element._type == "Toggle" and element.Value == true and element._searchName ~= "" then
                table.insert(names, element._searchName)
            end
        end
        table.sort(names)
        local shownNames = {}
        for index = 1, math.min(#names, 3) do
            shownNames[index] = Library._rich(names[index])
        end
        local extra = #names - #shownNames
        runningNames.Text = '<font color="#8A8A93">Running </font>' .. table.concat(shownNames, '<font color="#8A8A93"> · </font>')
            .. (extra > 0 and string.format('<font color="#8A8A93">  +%d</font>', extra) or "")
        runningNames.Visible = #names > 0
        pinnedLead = nil
        for _, handle in ipairs(self._pinned) do
            if not handle._isShown or handle:_isShown() then
                pinnedLead = handle
                break
            end
        end
        if pinnedLead then
            local text = tostring(pinnedLead:Text() or "")
            -- A status with nothing to show yet doesn't take the pill.
            if text:gsub("<[^>]*>", ""):match("%S") then
                pinValue.Text = text
                local color = pinnedLead._shownColor and pinnedLead._shownColor() or Theme.Text
                -- Too dark to read on the black pill: fall back to text colour.
                local _, _, value = color:ToHSV()
                pinValue.TextColor3 = value < 0.35 and Theme.Text or color
            else
                pinnedLead = nil
            end
        end
        setSplit(running > 0 and pinnedLead ~= nil)
        -- The pill's own meter: the clock when idle or when the bars budded
        -- off without a status to keep, the bars and count otherwise.
        local barsHere = running > 0 and not splitOn
        idleDot.Visible = not barsHere
        idleLabel.Visible = not barsHere
        countLabel.Visible = barsHere
        barsHolder.Visible = running > 0
        meter.Visible = not splitOn
        miniTitle.Visible = not splitOn
        miniSubtitle.Visible = not splitOn
        miniSubtitle.Text = running > 0 and (tostring(running) .. " active") or "UI minimized"
        local key = typeof(self.Keybind) == "EnumItem" and keyName(self.Keybind)
        hint.Text = usingTouch() and "Tap to restore" or (key and ("Restore  ·  " .. key) or "Click to restore")

        local list = {}
        for _, handle in ipairs(self._pinned) do
            if (not handle._isShown or handle:_isShown()) and #list < Mini.Pinned then
                table.insert(list, handle)
            end
        end
        rowsHolder.Visible = false
        for index = 1, math.max(#list, #cardRows) do
            local handle = list[index]
            local row = cardRows[index]
            if handle then
                if not row then
                    local frame = create("Frame", {
                        Size = UDim2.new(1, 0, 0, 18),
                        BackgroundTransparency = 1,
                        LayoutOrder = index,
                        Parent = rowsHolder,
                    })
                    row = {
                        Frame = frame,
                        Key = label({
                            Size = UDim2.new(0.5, -4, 1, 0),
                            TextSize = 12,
                            FontFace = Fonts.Regular,
                            TextColor3 = Theme.Muted,
                            RichText = true,
                            Parent = frame,
                        }),
                        Value = label({
                            AnchorPoint = Vector2.new(1, 0),
                            Position = UDim2.fromScale(1, 0),
                            Size = UDim2.new(0.5, -4, 1, 0),
                            TextSize = 12,
                            TextXAlignment = Enum.TextXAlignment.Right,
                            RichText = true,
                            Parent = frame,
                        }),
                    }
                    cardRows[index] = row
                end
                row.Frame.Visible = true
                row.Key.Text = Library._rich(handle.Name)
                row.Value.Text = handle:Text()
                -- Carries the status's own colour: its Color, or its tone
                -- for the tinted styles (badge, dot, bar).
                local color = handle._shownColor and handle._shownColor() or Theme.Text
                if row.Value.TextColor3 ~= color then
                    tween(row.Value, { TextColor3 = color }, 0.2)
                end
            elseif row then
                row.Frame.Visible = false
            end
        end
        -- Rows coming and going change the expanded height.
        if mode == "Expanded" and (hovered or self.IslandStyle == "Always Show") then
            task.defer(function()
                if mode == "Expanded" and (hovered or self.IslandStyle == "Always Show") and self.Minimized then
                    local size = shapeFor("Expanded")
                    if math.abs(size.Y - island.Size.Y.Offset) > 1 then
                        setMode("Expanded")
                    end
                end
            end)
        end
    end

    self.MiniBar = island
    self.Island = island
    return island
end

function Window:Minimize()
    if self.Minimized or not self._introDone or not self.Open or self._destroyed then
        return
    end
    self.Minimized = true
    self._minimizeGeneration = (self._minimizeGeneration or 0) + 1
    local generation = self._minimizeGeneration
    self:_closePopups()
    self:_refreshToggleButton()
    self:_refreshBackdrop()
    local bar = self:_buildMiniBar()
    self:_refreshMini()
    local gui = self.Gui

    -- Starts from whatever is on screen: the window, or a ghost still
    -- mid-flight if a restore was interrupted.
    local fromPosition = self.Root.AbsolutePosition - gui.AbsolutePosition
    local fromSize = self.Root.AbsoluteSize
    local fromAlpha = 1
    if self._ghost then
        fromPosition = self._ghost.AbsolutePosition - gui.AbsolutePosition
        fromSize = self._ghost.AbsoluteSize
        fromAlpha = self._ghost.BackgroundTransparency
    end

    -- 1. The ghost fades in over the window while it eases back a touch.
    local ghost, ghostStroke, ghostCorner = makeGhost(self, fromPosition, fromSize, Library._radius(10))
    ghost.BackgroundTransparency = fromAlpha
    ghostStroke.Transparency = fromAlpha
    tween(ghost, { BackgroundTransparency = 0 }, 0.11, Enum.EasingStyle.Quad)
    tween(ghostStroke, { Transparency = 0 }, 0.11, Enum.EasingStyle.Quad)
    tween(self.Scale, { Scale = (self._fitScale or 1) * 0.985 }, 0.11, Enum.EasingStyle.Quad)
    tween(self.Shadow, { ImageTransparency = 1 }, 0.2)
    bar.Visible = true
    bar.GroupTransparency = 1

    task.delay(0.11, function()
        if self._minimizeGeneration ~= generation or self._destroyed then
            return
        end
        -- 2. Covered by the ghost, the window is hidden and the ghost folds
        -- down into the island.
        self.Root.Visible = false
        self.Scale.Scale = self._fitScale or 1
        local target, size = self:_miniLand(fromPosition + fromSize / 2)
        morphGhost(ghost, ghostCorner, target, size, math.floor(size.Y / 2), 0.36)
        task.delay(0.3, function()
            if self._minimizeGeneration ~= generation or self._destroyed then
                return
            end
            -- 3. The island fades in on top as the ghost lands.
            self._miniScale.Scale = 0.9 * self:_dpi()
            tween(self._miniScale, { Scale = self:_dpi() }, 0.3, Enum.EasingStyle.Quint)
            tween(bar, { GroupTransparency = 0 }, 0.18, Enum.EasingStyle.Quad)
            dissolve(self, ghost, ghostStroke, 0.2)
            -- Always Show: once landed as the pill, swell open into the card.
            if self.IslandStyle == "Always Show" then
                task.delay(0.22, function()
                    if self._minimizeGeneration == generation and self._islandSettle then
                        self._islandSettle()
                    end
                end)
            end
        end)
    end)

    task.spawn(function()
        while self.Minimized and self._minimizeGeneration == generation and not self._destroyed do
            self:_refreshMini()
            task.wait(0.5)
        end
    end)
end

function Window:Restore()
    if not self.Minimized or self._destroyed then
        return
    end
    self.Minimized = false
    self._minimizeGeneration = (self._minimizeGeneration or 0) + 1
    local generation = self._minimizeGeneration
    self:_refreshToggleButton()
    self:_refreshBackdrop(true)
    local gui = self.Gui
    local bar = self.MiniBar
    local fit = self._fitScale or 1
    local size = Vector2.new(self.Root.Size.X.Offset, self.Root.Size.Y.Offset) * fit
    local centre = self.Root.AbsolutePosition + self.Root.AbsoluteSize / 2 - gui.AbsolutePosition
    local target = centre - size / 2

    -- Picks up from whatever is on screen: a ghost still mid-flight if
    -- minimize was interrupted, otherwise the island.
    local fromPosition, fromSize = target, size
    local fromAlpha = 1
    if self._ghost then
        fromPosition = self._ghost.AbsolutePosition - gui.AbsolutePosition
        fromSize = self._ghost.AbsoluteSize
        fromAlpha = self._ghost.BackgroundTransparency
    elseif bar and bar.Visible then
        fromPosition = self._miniOrb.AbsolutePosition - gui.AbsolutePosition
        fromSize = self._miniOrb.AbsoluteSize
    end
    if bar and bar.Visible then
        if self._miniUnhover then
            self._miniUnhover()
        end
        tween(bar, { GroupTransparency = 1 }, 0.12, Enum.EasingStyle.Quad)
        task.delay(0.12, function()
            if self._minimizeGeneration == generation then
                bar.Visible = false
            end
        end)
    end

    local ghost, ghostStroke, ghostCorner = makeGhost(self, fromPosition, fromSize, math.floor(math.min(fromSize.X, fromSize.Y) / 2))
    ghost.BackgroundTransparency = fromAlpha
    ghostStroke.Transparency = fromAlpha
    tween(ghost, { BackgroundTransparency = 0 }, 0.1, Enum.EasingStyle.Quad)
    tween(ghostStroke, { Transparency = 0 }, 0.1, Enum.EasingStyle.Quad)
    morphGhost(ghost, ghostCorner, target, size, Library._radius(10), 0.4)
    tween(self.Shadow, { ImageTransparency = self._shadowRest }, 0.45)

    -- Shown under the ghost a little early so its first frames are drawn
    -- while still covered, then the ghost clears to reveal it.
    task.delay(0.3, function()
        if self._minimizeGeneration ~= generation or self._destroyed then
            return
        end
        self.Scale.Scale = fit
        self.BodyStroke.Transparency = 0
        self.Root.Visible = true
    end)
    task.delay(0.4, function()
        if self._ghost == ghost and self._minimizeGeneration == generation then
            dissolve(self, ghost, ghostStroke, 0.22)
        end
    end)
end

-- The minimized island can be dragged anywhere; its spot is remembered in
-- the config folder. These lock it in place or send it back to the top.
function Window:SetIslandDraggable(enabled)
    self._islandLocked = enabled == false
end

function Window:ResetIslandPosition()
    self._islandAnchor = nil
    if self._islandReset then
        self._islandReset()
    end
    self:_writeConfigSettings({ IslandPosition = false })
end

function Window:SetMinimized(minimized)
    if minimized then
        self:Minimize()
    else
        self:Restore()
    end
end

function Window:Toggle(open)
    if not self._introDone then
        return
    end
    if self.Minimized then
        if open ~= false then
            self:Restore()
        end
        return
    end
    if open == nil then
        open = not self.Open
    end
    if open == self.Open then
        return
    end
    self.Open = open
    self:_refreshToggleButton()
    self:_refreshBackdrop(open)
    -- Like minimize, a plain ghost panel carries the scale and fade. The body
    -- is never reparented into the fader or rescaled, which relaid out the
    -- whole window and stuttered on the keypress frame.
    self._minimizeGeneration = (self._minimizeGeneration or 0) + 1
    local generation = self._minimizeGeneration
    local gui = self.Gui
    local fit = self._fitScale or 1
    local size = Vector2.new(self.Root.Size.X.Offset, self.Root.Size.Y.Offset) * fit
    local centre = self.Root.AbsolutePosition + self.Root.AbsoluteSize / 2 - gui.AbsolutePosition
    local shrunk = size * 0.94
    local fromPosition, fromSize, fromAlpha
    if self._ghost then
        fromPosition = self._ghost.AbsolutePosition - gui.AbsolutePosition
        fromSize = self._ghost.AbsoluteSize
        fromAlpha = self._ghost.BackgroundTransparency
    end
    if open then
        local ghost, ghostStroke, ghostCorner = makeGhost(self, fromPosition or centre - shrunk / 2, fromSize or shrunk, Library._radius(10))
        ghost.BackgroundTransparency = fromAlpha or 1
        ghostStroke.Transparency = fromAlpha or 1
        tween(ghost, { BackgroundTransparency = 0 }, 0.12, Enum.EasingStyle.Quad)
        tween(ghostStroke, { Transparency = 0 }, 0.12, Enum.EasingStyle.Quad)
        morphGhost(ghost, ghostCorner, centre - size / 2, size, Library._radius(10), 0.3)
        tween(self.Shadow, { ImageTransparency = self._shadowRest }, 0.3)
        -- Shown under the ghost once it covers the spot, then revealed.
        task.delay(0.2, function()
            if self._minimizeGeneration ~= generation or self._destroyed then
                return
            end
            self.Scale.Scale = fit
            self.BodyStroke.Transparency = 0
            self.Root.Visible = true
        end)
        task.delay(0.3, function()
            if self._ghost == ghost and self._minimizeGeneration == generation then
                dissolve(self, ghost, ghostStroke, 0.18)
            end
        end)
    else
        self:_closePopups()
        local position = fromPosition or self.Root.AbsolutePosition - gui.AbsolutePosition
        local current = fromSize or self.Root.AbsoluteSize
        local ghost, ghostStroke, ghostCorner = makeGhost(self, position, current, Library._radius(10))
        ghost.BackgroundTransparency = fromAlpha or 1
        ghostStroke.Transparency = fromAlpha or 1
        tween(ghost, { BackgroundTransparency = 0 }, 0.08, Enum.EasingStyle.Quad)
        tween(ghostStroke, { Transparency = 0 }, 0.08, Enum.EasingStyle.Quad)
        tween(self.Shadow, { ImageTransparency = 1 }, 0.16)
        task.delay(0.08, function()
            if self._minimizeGeneration ~= generation or self._destroyed then
                return
            end
            self.Root.Visible = false
            morphGhost(ghost, ghostCorner, centre - shrunk / 2, shrunk, Library._radius(10), 0.2)
            dissolve(self, ghost, ghostStroke, 0.16)
        end)
    end
end

function Window:SetKeepOnScreen(enabled)
    self.KeepOnScreen = enabled ~= false
    if self.KeepOnScreen then
        self:_clampToScreen()
    end
end

function Window:SetKeybind(keyCode)
    self.Keybind = keyCode
    if self._keyChipLabel then
        self._keyChipLabel.Text = keyName(keyCode)
    end
end

function Window:Notify(opts)
    opts = normalize(opts, { Text = "Content", Message = "Content", Image = "Icon" })
    if self.Minimized and self._islandActivity then
        self._islandActivity(opts)
    end
    local duration = opts.Duration or 4
    local titleColor = NOTIFY_COLORS[opts.Type] or Theme.Text

    self._notifyOrder = self._notifyOrder + 1
    local outer = create("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        BackgroundTransparency = 1,
        LayoutOrder = self._notifyOrder,
        Parent = self.NotifyHolder,
    })
    local slide = create("Frame", {
        Position = UDim2.fromOffset(320, 0),
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Parent = outer,
    })
    local shadow = create("ImageLabel", {
        Position = UDim2.fromOffset(-20, -20),
        Size = UDim2.new(1, 40, 1, 40),
        BackgroundTransparency = 1,
        Image = Assets.Shadow,
        ImageColor3 = Color3.new(0, 0, 0),
        ImageTransparency = 1,
        ScaleType = Enum.ScaleType.Slice,
        SliceCenter = Rect.new(49, 49, 450, 450),
        ZIndex = 0,
        Parent = slide,
    })
    local toast = create("CanvasGroup", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = Theme.Background,
        BorderSizePixel = 0,
        GroupTransparency = 1,
        Parent = slide,
    })
    corner(toast, UDim.new(0, 10))
    local toastStroke = stroke(toast, Theme.Stroke)
    edgeHighlight(toast)
    glow(toast, UDim2.fromOffset(260, 120), UDim2.new(1, -10, 0, -10), 0.86, 90)

    local inner = create("Frame", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Parent = toast,
    })
    padding(inner, 16, 16, 14, 24)

    local titleOffset = 0
    if opts.Icon then
        glowIcon(inner, opts.Icon, titleColor == Theme.Text and Theme.Accent or titleColor, UDim2.new(0, 0, 0, 8))
        titleOffset = 24
    end
    label({
        Position = UDim2.fromOffset(titleOffset, 0),
        Size = UDim2.new(1, -28 - titleOffset, 0, 16),
        Text = opts.Title or "Notification",
        TextSize = 14,
        TextColor3 = titleColor,
        Parent = inner,
    })
    local closeButton = create("TextButton", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, 6, 0, -5),
        Size = UDim2.fromOffset(24, 24),
        BackgroundTransparency = 1,
        Text = "×",
        TextColor3 = Theme.Muted,
        TextSize = 22,
        FontFace = Fonts.Bold,
        AutoButtonColor = false,
        Parent = inner,
    })
    closeButton.MouseEnter:Connect(function()
        tween(closeButton, { TextColor3 = Theme.Text }, 0.15)
    end)
    closeButton.MouseLeave:Connect(function()
        tween(closeButton, { TextColor3 = Theme.Muted }, 0.2)
    end)
    if opts.Content then
        label({
            Position = UDim2.fromOffset(titleOffset, 21),
            Size = UDim2.new(1, -titleOffset, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            Text = opts.Content,
            TextSize = 13,
            FontFace = Fonts.Regular,
            TextColor3 = Theme.Muted,
            TextWrapped = true,
            TextTruncate = Enum.TextTruncate.None,
            TextYAlignment = Enum.TextYAlignment.Top,
            Parent = inner,
        })
    end

    local track = create("Frame", {
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 16, 1, -8),
        Size = UDim2.new(1, -32, 0, 3),
        BackgroundColor3 = Theme.Surface3,
        BorderSizePixel = 0,
        Parent = toast,
    })
    corner(track, UDim.new(1, 0))
    local progress = create("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Theme.Accent,
        BorderSizePixel = 0,
        Parent = track,
    })
    corner(progress, UDim.new(1, 0))

    task.defer(function()
        if outer.Parent then
            tween(outer, { Size = UDim2.new(1, 0, 0, toast.AbsoluteSize.Y / self:_dpi()) }, 0.3, Enum.EasingStyle.Quint)
        end
    end)
    tween(slide, { Position = UDim2.fromOffset(0, 0) }, 0.5, Enum.EasingStyle.Back)
    tween(toast, { GroupTransparency = 0 }, 0.3)
    tween(shadow, { ImageTransparency = 0.6 }, 0.4)
    tween(progress, { Size = UDim2.fromScale(0, 1) }, duration, Enum.EasingStyle.Linear)

    local dismissed = false
    local function dismiss()
        if dismissed then
            return
        end
        dismissed = true
        for index, entry in ipairs(self._toasts) do
            if entry == dismiss then
                table.remove(self._toasts, index)
                break
            end
        end
        tween(slide, { Position = UDim2.fromOffset(320, 0) }, 0.3, Enum.EasingStyle.Quint)
        tween(toast, { GroupTransparency = 1 }, 0.2)
        tween(toastStroke, { Transparency = 1 }, 0.15)
        tween(shadow, { ImageTransparency = 1 }, 0.2)
        task.delay(0.22, function()
            outer.ClipsDescendants = true
            tween(outer, { Size = UDim2.new(1, 0, 0, -4) }, 0.22, Enum.EasingStyle.Quint)
            task.delay(0.24, function()
                outer:Destroy()
            end)
        end)
    end

    task.delay(duration, dismiss)
    closeButton.MouseButton1Click:Connect(dismiss)

    table.insert(self._toasts, dismiss)
    while #self._toasts > self.MaxNotifications do
        local oldest = table.remove(self._toasts, 1)
        oldest()
    end

    return { Dismiss = dismiss }
end

function Window:Destroy()
    if self._destroyed then
        return
    end
    self._destroyed = true
    -- A feather still flying to the loader has nowhere to land any more.
    if self._loader then
        self._loader.Release()
    end
    for index, entry in ipairs(Library.Windows) do
        if entry == self then
            table.remove(Library.Windows, index)
            break
        end
    end
    for _, connection in ipairs(self._connections) do
        pcall(function()
            connection:Disconnect()
        end)
    end
    self._connections = {}
    self._inputListeners = { Began = {}, Changed = {}, Ended = {}, Render = {} }
    self._frameSteps = {}
    if self._pendingFlags then
        self._pendingFlags = {}
    end
    -- Switch this window's toggles off so their feature loops stop with it,
    -- instead of running on beside a re-executed copy.
    for _, element in pairs(Library.Flags) do
        if element._window == self and element._type == "Toggle" and element.Value == true then
            task.spawn(pcall, element.Set, element, false)
        end
    end
    -- Lets the script stop its own loops and undo what it changed.
    if type(self._onUnload) == "function" then
        task.spawn(function()
            local ok, err = pcall(self._onUnload)
            if not ok then
                warn("[FeatherHub] OnUnload failed: " .. tostring(err))
            end
        end)
    end
    local registry = Library._registry()
    if registry and registry[self._registryKey] == self then
        registry[self._registryKey] = nil
    end

    local gui = self.Gui
    local removed = false
    local function remove()
        if removed then
            return
        end
        removed = true
        if not pcall(gui.Destroy, gui) then
            pcall(function()
                gui.Enabled = false
            end)
        end
    end
    -- The fade out is decoration only. Input is already cut at this point, so
    -- if any of it fails the gui is removed straight away instead of being
    -- left frozen on screen.
    local ok, err = pcall(function()
        if self._dialog then
            self._dialog.Close()
        end
        self:_closePopups()
        local fit = self._fitScale or 1
        tween(self.Scale, { Scale = fit * 0.92 }, 0.22, Enum.EasingStyle.Quint)
        self:_fade(1, 0.2)
        tween(self.BodyStroke, { Transparency = 1 }, 0.12)
        tween(self.Shadow, { ImageTransparency = 1 }, 0.2)
        if self.MiniBar and self.MiniBar.Visible then
            tween(self.MiniBar, { GroupTransparency = 1 }, 0.18)
        end
        if self._backdrop then
            -- Frame steps are already cut, so the weather stops where it is.
            self._weatherField.Visible = false
            tween(self._backdropTintFrame, { BackgroundTransparency = 1 }, 0.2)
            tween(self._backdropHeat, { BackgroundTransparency = 1 }, 0.2)
        end
        for _, button in ipairs({ self.ToggleButton, self.OpenButton }) do
            if typeof(button) == "Instance" and button:IsA("GuiObject") then
                tween(button, { Size = UDim2.fromOffset(0, 0) }, 0.2, Enum.EasingStyle.Quint)
            end
        end
    end)
    if not ok then
        warn("[FeatherHub] unload animation failed, removing the window directly: " .. tostring(err))
        remove()
        return
    end
    task.delay(0.24, remove)
end

Window.Unload = Window.Destroy

-- Unloads every window the library created.
function Library:Destroy()
    for index = #Library.Windows, 1, -1 do
        local window = Library.Windows[index]
        if window then
            window:Destroy()
        end
    end
end

Library.Unload = Library.Destroy

-- A script thread that yielded inside an engine call (InvokeServer and the
-- like) resumes at game identity and can no longer touch the GUI in CoreGui.
-- Every public call checks for that: it raises the thread back to the identity
-- the library loaded at, or, when the executor cannot, runs the call on a
-- trusted Heartbeat thread and waits for its result.
local getIdentity = getthreadidentity or getidentity or get_thread_identity or (syn and syn.get_thread_identity)
local setIdentity = setthreadidentity or setidentity or set_thread_identity or (syn and syn.set_thread_identity)
local loadIdentity = nil
if getIdentity then
    local ok, identity = pcall(getIdentity)
    if ok and type(identity) == "number" then
        loadIdentity = identity
    end
end

local function threadLowered()
    local window = Library.Windows[#Library.Windows]
    local probe = window and window.Gui
    if typeof(probe) ~= "Instance" then
        return false
    end
    return not pcall(function()
        return probe.Name
    end)
end

local trustedQueue = {}
RunService.Heartbeat:Connect(function()
    if #trustedQueue == 0 then
        return
    end
    local queue = trustedQueue
    trustedQueue = {}
    for _, job in ipairs(queue) do
        job()
    end
end)

local function runTrusted(fn, ...)
    local args = table.pack(...)
    local result = nil
    local timedOut = false
    table.insert(trustedQueue, function()
        if not timedOut then
            result = table.pack(pcall(fn, table.unpack(args, 1, args.n)))
        end
    end)
    local deadline = os.clock() + 5
    while result == nil do
        if os.clock() > deadline then
            timedOut = true
            error("[FeatherHub] trusted call timed out", 0)
        end
        task.wait()
    end
    if not result[1] then
        error(result[2], 0)
    end
    return table.unpack(result, 2, result.n)
end

local guardedObjects = setmetatable({}, { __mode = "k" })
local guardObject

local function guarded(fn)
    return function(...)
        if threadLowered() then
            if setIdentity then
                pcall(setIdentity, loadIdentity or 8)
            end
            if threadLowered() then
                return guardObject(runTrusted(fn, ...))
            end
        end
        return guardObject(fn(...))
    end
end

-- Elements carry their methods as closures, so each returned object gets its
-- public functions wrapped too; windows and tabs share the guarded metatables.
function guardObject(...)
    for index = 1, select("#", ...) do
        local object = select(index, ...)
        if type(object) == "table" and not guardedObjects[object] then
            local meta = getmetatable(object)
            if meta ~= Window and meta ~= Tab then
                guardedObjects[object] = true
                for key, value in pairs(object) do
                    if type(key) == "string" and type(value) == "function" and key:sub(1, 1) ~= "_" then
                        object[key] = guarded(value)
                    elseif type(key) == "number" and type(value) == "table" then
                        guardObject(value)
                    end
                end
            end
        end
    end
    return ...
end

for _, class in ipairs({ Library, Window, Tab }) do
    for key, value in pairs(class) do
        if type(key) == "string" and type(value) == "function" and key:sub(1, 1) ~= "_" then
            class[key] = guarded(value)
        end
    end
end

return Library
end)()

local installAppearance = (function()
-- Appearance additions. Installed on top of the native API.
-- No gameplay automation, telemetry, or automatic profile/file writes.
return function(Library)
    local HttpService = game:GetService("HttpService")
    local keys = { "Background", "Surface", "Surface2", "Surface3", "Stroke", "StrokeHover", "Accent", "AccentDark", "Text", "Muted", "Warning", "Success", "Error", "Sidebar" }
    local allowed = {}
    for _, key in ipairs(keys) do allowed[key] = true end
    local function finite(value)
        return type(value) == "number" and value == value and math.abs(value) < math.huge
    end
    local function color(value)
        if typeof(value) == "Color3" then return value end
        if type(value) == "string" and value:match("^#?%x%x%x%x%x%x$") then
            return Color3.fromHex(value:gsub("^#", ""))
        end
    end
    local function hex(value) return "#" .. value:ToHex():upper() end
    local function clone(value)
        if type(value) ~= "table" then return value end
        local result = {}
        for key, item in pairs(value) do result[key] = type(item) == "table" and table.clone(item) or item end
        return result
    end
    local function palette(source)
        if type(source) ~= "table" then return nil, "Theme must be a color table" end
        local result, count = {}, 0
        for key, value in pairs(source) do
            if not allowed[key] then return nil, "Unknown theme key: " .. tostring(key) end
            local parsed = color(value)
            if not parsed then return nil, key .. " must be Color3 or #RRGGBB" end
            result[key] = parsed
            count += 1
        end
        if count == 0 then return nil, "Theme must contain at least one color" end
        return result
    end
    Library.FeatherHub = {
        Name = "Feather Hub", Version = "1.0.0", UpstreamBase = "Airflow UI", UpstreamRevision = "2cf70e5",
        AppearanceVersion = 1,
    }

    function Library:RegisterTheme(name, colors)
        if type(name) ~= "string" or not name:match("%S") or #name > 64 then return false, "Theme name must be 1–64 characters" end
        local parsed, err = palette(colors)
        if not parsed then return false, err end
        local full = Library:GetTheme()
        for key, value in pairs(parsed) do full[key] = value end
        if parsed.Surface and not parsed.Sidebar then full.Sidebar = parsed.Surface end
        Library.ThemePresets[name] = full
        return true
    end

    local function normalizeStyle(current, style)
        if type(style) ~= "table" then return nil, "Background must be a table" end
        local result = clone(current)
        if style.Source ~= nil then
            local source = style.Source
            if source == false then source = "None" end
            if type(source) == "number" then
                if not finite(source) or source < 0 or source % 1 ~= 0 then return nil, "Image id must be a positive integer" end
                source = string.format("%.0f", source)
            end
            if type(source) ~= "string" or #source > 4096 then return nil, "Source must be an image id, preset, URL, file, or None" end
            result.Source = source:match("^%s*(.-)%s*$")
            if result.Source == "" then result.Source = "None" end
        end
        for _, key in ipairs({ "Transparency", "Dim" }) do
            if style[key] ~= nil then
                if not finite(style[key]) or style[key] < 0 or style[key] > 1 then return nil, key .. " must be between 0 and 1" end
                result[key] = style[key]
            end
        end
        if style.Tint ~= nil then
            local parsed = color(style.Tint)
            if not parsed then return nil, "Tint must be Color3 or #RRGGBB" end
            result.Tint = hex(parsed)
        end
        if style.ScaleType ~= nil then
            if not ({ Crop = true, Fit = true, Tile = true, Stretch = true })[style.ScaleType] then return nil, "ScaleType must be Crop, Fit, Tile, or Stretch" end
            result.ScaleType = style.ScaleType
        end
        if style.TileSize ~= nil then
            local size = style.TileSize
            if type(size) ~= "table" or not finite(size.X) or not finite(size.Y) or size.X < 1 or size.Y < 1 or size.X > 4096 or size.Y > 4096 then return nil, "TileSize needs X and Y between 1 and 4096" end
            result.TileSize = { X = size.X, Y = size.Y }
        end
        return result
    end

    local function attach(window)
        window._appearanceStyle = {
            Source = window:GetBackground() or "None", Transparency = window.BackgroundTransparency,
            Tint = "#FFFFFF", ScaleType = "Crop", TileSize = { X = 256, Y = 256 }, Dim = 0,
        }
        function window:GetBackgroundStyle()
            local result = clone(self._appearanceStyle)
            result.Source = self:GetBackground() or "None"
            result.Transparency = self.BackgroundTransparency
            result.Tint = hex(self._backgroundImage.ImageColor3)
            result.ScaleType = self._backgroundImage.ScaleType.Name
            result.TileSize = { X = self._backgroundImage.TileSize.X.Offset, Y = self._backgroundImage.TileSize.Y.Offset }
            -- Native default tile size uses scale units; report a useful pixel default until explicitly set.
            if result.TileSize.X <= 0 or result.TileSize.Y <= 0 then result.TileSize = clone(self._appearanceStyle.TileSize) end
            return result
        end
        function window:SetBackgroundStyle(style)
            if self._destroyed then return false, "Window is destroyed" end
            local normalized, err = normalizeStyle(self:GetBackgroundStyle(), style)
            if not normalized then return false, err end
            if style.Source ~= nil then
                local called, ok, message = pcall(self.SetBackground, self, normalized.Source)
                if not called then return false, tostring(ok) end
                if not ok then return false, message end
            end
            local image = self._backgroundImage
            image.ImageColor3 = color(normalized.Tint)
            image.ScaleType = Enum.ScaleType[normalized.ScaleType]
            image.TileSize = UDim2.fromOffset(normalized.TileSize.X, normalized.TileSize.Y)
            if not self._appearanceDim then
                local dim = Instance.new("Frame")
                dim.Name = "FeatherHubBackgroundDim"
                dim.Size = UDim2.fromScale(1, 1)
                dim.BackgroundColor3 = Color3.new(0, 0, 0)
                dim.BorderSizePixel = 0
                dim.Active = false
                dim.ZIndex = 0
                dim.Parent = image
                self._appearanceDim = dim
            end
            self._appearanceDim.BackgroundTransparency = 1 - normalized.Dim
            self:SetBackgroundTransparency(normalized.Transparency)
            self._appearanceStyle = normalized
            for _, refresh in ipairs(self._appearanceEditors or {}) do pcall(refresh) end
            return true
        end
        function window:GetAppearance()
            local colors = Library:GetTheme()
            for key, value in pairs(colors) do colors[key] = hex(value) end
            return {
                Version = 1, Theme = colors, Background = self:GetBackgroundStyle(),
                UIScale = self:GetUIScale(), AdaptiveSize = self:GetAdaptiveSize(),
                Density = self:GetDensity(), CornerRadius = Library:GetCornerRadius(),
            }
        end
        function window:ExportAppearance()
            local ok, result = pcall(function() return HttpService:JSONEncode(self:GetAppearance()) end)
            if ok then return result end
            return nil, tostring(result)
        end
        function window:ApplyAppearance(profile)
            if self._destroyed then return false, "Window is destroyed" end
            if type(profile) == "string" then
                if #profile > 131072 then return false, "Appearance JSON is too large" end
                local ok, value = pcall(HttpService.JSONDecode, HttpService, profile)
                if not ok then return false, "Invalid appearance JSON" end
                profile = value
            end
            if type(profile) ~= "table" then return false, "Appearance must be a table or JSON string" end
            if profile.Version ~= nil and profile.Version ~= 1 then return false, "Unsupported appearance version" end
            local colors, background
            if profile.Theme ~= nil then
                local err
                colors, err = palette(profile.Theme)
                if not colors then return false, err end
            end
            if profile.Background ~= nil then
                local err
                background, err = normalizeStyle(self:GetBackgroundStyle(), profile.Background)
                if not background then return false, err end
            end
            if profile.UIScale ~= nil and (not finite(profile.UIScale) or profile.UIScale < 0.6 or profile.UIScale > 1.5) then return false, "UIScale must be between 0.6 and 1.5" end
            if profile.AdaptiveSize ~= nil and type(profile.AdaptiveSize) ~= "boolean" then return false, "AdaptiveSize must be boolean" end
            if profile.Density ~= nil and not Library.DensityModes[profile.Density] then return false, "Unknown density" end
            if profile.CornerRadius ~= nil and (not finite(profile.CornerRadius) or profile.CornerRadius < 0 or profile.CornerRadius > 20) then return false, "CornerRadius must be between 0 and 20" end
            -- Resolve the only fallible/yielding part before changing palette or layout.
            if background then
                local ok, err = self:SetBackgroundStyle(background)
                if not ok then return false, err end
            end
            if colors then Library:SetTheme(colors); Library.ThemeName = "Custom" end
            if profile.UIScale ~= nil then self:SetUIScale(profile.UIScale) end
            if profile.AdaptiveSize ~= nil then self:SetAdaptiveSize(profile.AdaptiveSize) end
            if profile.Density ~= nil then self:SetDensity(profile.Density) end
            if profile.CornerRadius ~= nil then Library:SetCornerRadius(profile.CornerRadius) end
            return true
        end
        window.CreateAppearanceTab = function(self, options) return Library:CreateAppearanceTab(self, options) end
        return window
    end

    function Library:CreateFeatherHubWindow(options)
        options = clone(options or {})
        if options.Name == nil then options.Name = "Feather Hub" end
        if options.DefaultTheme == nil and options.Theme == nil then options.DefaultTheme = "Feather" end
        if options.ConfigurationSaving == nil then options.ConfigurationSaving = { FolderName = "FeatherHubConfigs" } end
        return attach(self:CreateWindow(options))
    end


    function Library:CreateAppearanceTab(window, options)
        assert(type(window) == "table" and window.GetAppearance, "Use CreateFeatherHubWindow first")
        options = options or {}
        local tab = window:CreateTab({ Name = options.Name or "Appearance", Icon = options.Icon or "palette" })
        tab:CreateThemeManager({ Name = "Palette & layout", Side = "Left", Background = false })
        local group = tab:CreateGroupbox({ Name = "Custom background", Side = "Right", Icon = "image" })
        local controls = {}
        local function tell(ok, err)
            window:Notify({ Title = ok and "Appearance updated" or "Could not apply appearance", Content = err or "Your changes are live.", Type = ok and "Success" or "Error", Duration = 3 })
        end
        local backgrounds = window:ListBackgrounds()
        table.insert(backgrounds, 1, "None")
        controls.Preset = group:CreateDropdown({ Name = "Preset", Options = backgrounds, Default = "None", AllowNone = true, NoneText = "Custom",
            Callback = function(value) tell(window:SetBackgroundStyle({ Source = value })) end })
        controls.Source = group:CreateInput({ Name = "Image id / URL / file", Placeholder = "rbxassetid://..." })
        group:CreateButton({ Name = "Apply custom image", Callback = function() tell(window:SetBackgroundStyle({ Source = controls.Source:Get() })) end })
        controls.Opacity = group:CreateSlider({ Name = "Image opacity", Min = 0, Max = 100, Increment = 1, Default = math.floor((1 - window.BackgroundTransparency) * 100), Suffix = "%",
            Callback = function(value) window:SetBackgroundStyle({ Transparency = 1 - value / 100 }) end })
        controls.Dim = group:CreateSlider({ Name = "Dim image", Min = 0, Max = 100, Increment = 1, Default = 0, Suffix = "%",
            Callback = function(value) window:SetBackgroundStyle({ Dim = value / 100 }) end })
        controls.Tint = group:CreateColorPicker({ Name = "Image tint", Color = Color3.new(1, 1, 1), Callback = function(value) window:SetBackgroundStyle({ Tint = value }) end })
        controls.Fit = group:CreateDropdown({ Name = "Image fit", Options = { "Crop", "Fit", "Tile", "Stretch" }, Default = "Crop", AllowNone = false,
            Callback = function(value) window:SetBackgroundStyle({ ScaleType = value }) end })
        group:CreateButton({ Name = "Remove image", Callback = function() tell(window:SetBackgroundStyle({ Source = "None" })) end })
        local profiles = tab:CreateGroupbox({ Name = "Appearance profiles", Side = "Right", Icon = "save" })
        controls.JSON = profiles:CreateInput({ Name = "Profile JSON", Placeholder = "Paste a profile here" })
        profiles:CreateButton({ Name = "Export appearance", Callback = function()
            local json, err = window:ExportAppearance()
            if not json then tell(false, err); return end
            controls.JSON:Set(json, true)
            if type(setclipboard) == "function" then
                local copied = pcall(setclipboard, json)
                tell(true, copied and "Profile copied to the clipboard." or "Profile is in the JSON field; clipboard unavailable.")
            else tell(true, "Profile is in the JSON field; copy it from there.") end
        end })
        profiles:CreateButton({ Name = "Import appearance", Callback = function() tell(window:ApplyAppearance(controls.JSON:Get())) end })
        profiles:CreateParagraph({ Name = "Your image, your palette", Content = "Roblox image ids work without a download cache. Direct image URLs and local files need your environment's file and custom-asset APIs. Profiles are explicit; nothing is uploaded." })
        tab.AppearanceControls = controls
        local lastSource
        local function refresh()
            local style = window:GetBackgroundStyle()
            local function update(control, value)
                if control:Get() ~= value then control:Set(value, true) end
            end
            update(controls.Preset, table.find(backgrounds, style.Source) and style.Source or nil)
            update(controls.Opacity, math.floor((1 - style.Transparency) * 100 + 0.5))
            update(controls.Dim, math.floor(style.Dim * 100 + 0.5))
            update(controls.Tint, color(style.Tint))
            update(controls.Fit, style.ScaleType)
            if lastSource ~= style.Source then
                controls.Source:Set(style.Source == "None" and "" or style.Source, true)
                lastSource = style.Source
            end
        end
        window._appearanceEditors = window._appearanceEditors or {}
        table.insert(window._appearanceEditors, refresh)
        refresh()
        return tab
    end
    return Library
end
end)()
installAppearance(Library)

return Library
