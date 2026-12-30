-- Feather Hub key window. It only draws UI and calls your own Verify function.
--
-- local KeyUI = loadstring(game:HttpGet(".../KeyUI.lua"))()
-- KeyUI.new({
--     Verify = function(key) return myServerSaysYes(key), "optional message" end,
--     OnSuccess = function(key) end,
-- })
--
-- On its way out the pigeon drops a feather, which lands in the loading screen's
-- hexagon. OnSuccess runs right after that, so a script that is slow to start can't
-- make the landing stutter. Handoff = false turns this off.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local ContentProvider = game:GetService("ContentProvider")

local COLORS = {
    Top = Color3.fromRGB(38, 24, 62),
    Bottom = Color3.fromRGB(19, 12, 32),
    Field = Color3.fromRGB(14, 9, 25),
    Button = Color3.fromRGB(52, 38, 80),
    Line = Color3.fromRGB(72, 52, 112),
    Accent = Color3.fromRGB(147, 86, 242),
    Soft = Color3.fromRGB(198, 164, 255),
    Text = Color3.fromRGB(245, 240, 255),
    Muted = Color3.fromRGB(167, 153, 196),
    Good = Color3.fromRGB(126, 222, 160),
    Bad = Color3.fromRGB(255, 122, 138),
    Gold = Color3.fromRGB(240, 196, 110),
}
-- The pictures live in assets/ and are downloaded once, then kept on disk.
local ART_URL = "https://raw.githubusercontent.com/AquaHub-Dev/Messa-Hub/29e3fa28a42cba695034d76e0f75a4dbd9b69d08/assets/"
local WINDOW_ART = {
    Carry = "key/carry.png",
    CarryRoll = "key/carry-roll.png",
    Plume = "key/plume.png",
    PlumeRoll = "key/plume-roll.png",
    LoadFeather = "key/load-feather.png",
    Granted = "key/granted.png",
    WordmarkText = "key/wordmark-text.png",
    WordmarkGlint = "key/wordmark-glint.png",
    WordmarkF = "key/wordmark-f.png",
    Feather = "key/feather.png",
    Pigeon = "key/pigeon.png",
    Roll = "key/roll.png",
    Key = "key/key.png",
    Chat = "key/chat.png",
    Copy = "key/copy.png",
    External = "key/external.png",
    Gamepad = "key/gamepad.png",
}
local LANDING_ART = {
    Fall1 = "feather-fall-1.png",
    Fall2 = "feather-fall-2.png",
    Loader = "loader.png",
    Glow = "loader-glow.png",
    Connect = "connect.png",
}
-- Seconds before the window opens without pictures that have not arrived.
local ART_TIMEOUT, LANDING_TIMEOUT = 10, 60
local WIDTH, HEIGHT = 760, 352
-- pigeon-fly.png: cells 1-12 are one wing beat, 13-16 open into a glide.
-- pigeon-roll.png: 16 cells of a barrel roll that starts and ends on beat cell 4.
local SHEET_COLUMNS, SHEET_CELL, FLAP_FRAMES = 4, 256, 12
local VERIFY_TIMEOUT, PRELOAD_TIME = 15, 1.5
-- The logo is the loading screen's own: 512 cells, the empty hexagon first in
-- loader.png and its ring of light first in loader-glow.png. LOGO_SIZE and
-- LOGO_RISE (above the middle) are where that screen puts it.
local LOGO_CELL, LOGO_SIZE, LOGO_RISE = 512, 170, 23
-- feather-fall-1.png and -2.png: 32 cells of one turn about the shaft, 16 on each.
-- Cell 0 is the unlit feather as it rests in the logo: a square of 400 around
-- (208, 228) of the logo's 512.
local FALL_CELLS, SHEET_CELLS = 32, 16
local REST_X, REST_Y, REST_SIZE = (208 - 256) / 512, (228 - 256) / 512, 400 / 512
-- connect.png: 16 cells played once from contact, 1.5 times the logo's size.
local CONNECT_CELLS, CONNECT_SCALE = 16, 1.5
local FALL_TIME, CONNECT_TIME, UNCLAIMED_TIME = 2.2, 0.6, 12
-- How fast the feather still is at contact; 1 would be its average speed.
local LAND_SPEED = 0.5
local BREATH_TIME, BREATH_GLOW = 2.4, 0.35

local function create(class, props, children)
    local object = Instance.new(class)
    local parent = props.Parent
    props.Parent = nil
    for key, value in pairs(props) do
        object[key] = value
    end
    for _, child in ipairs(children or {}) do
        child.Parent = object
    end
    object.Parent = parent
    return object
end

local function corner(radius)
    return create("UICorner", { CornerRadius = UDim.new(0, radius) })
end

local function stroke(color, transparency)
    return create("UIStroke", { Color = color, Transparency = transparency or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

-- Executors without file or custom asset support get no pictures; the window
-- still works.
local assets, artDeadline = {}, 0
local function isPng(data)
    return data:sub(2, 4) == "PNG" and data:sub(-8, -5) == "IEND"
end
local function fetchArt(name)
    local ran, asset = pcall(function()
        if not isfolder("FeatherHub") then
            makefolder("FeatherHub")
        end
        local file = WINDOW_ART[name] or LANDING_ART[name]
        local path = "FeatherHub/v2-" .. file:gsub("/", "-")
        if not isfile(path) or not isPng(readfile(path)) then
            local data = game:HttpGet(ART_URL .. file)
            assert(isPng(data), "art download failed")
            writefile(path, data)
        end
        return getcustomasset(path)
    end)
    assets[name] = ran and asset or ""
end
-- Starts a download, or joins the one already running.
local function image(name, deadline)
    if assets[name] == nil then
        assets[name] = false
        task.spawn(fetchArt, name)
    end
    while assets[name] == false and os.clock() < (deadline or artDeadline) do
        task.wait()
    end
    return assets[name] or ""
end
-- All at once, so the window waits for the slowest picture and not for the sum.
local function fetchWindowArt()
    artDeadline = os.clock() + ART_TIMEOUT
    for name in pairs(WINDOW_ART) do
        task.spawn(image, name)
    end
end

local function icon(name, size, color, props)
    props.Size = UDim2.fromOffset(size, size)
    props.BackgroundTransparency = 1
    props.Image = image(name)
    props.ImageColor3 = color
    return create("ImageLabel", props)
end

local function text(props)
    props.BackgroundTransparency = 1
    props.Font = props.Font or Enum.Font.BuilderSans
    props.TextColor3 = props.TextColor3 or COLORS.Text
    props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
    return create("TextLabel", props)
end

local function copyText(value)
    local copy = setclipboard or toclipboard
    if type(copy) ~= "function" then
        return false
    end
    return (pcall(copy, value))
end

local function hardwareId()
    local ok, id = pcall(function()
        return gethwid()
    end)
    if ok and type(id) == "string" and id ~= "" then
        return id
    end
    ok, id = pcall(function()
        return game:GetService("RbxAnalyticsService"):GetClientId()
    end)
    return ok and id or nil
end

local function clamp01(t)
    return math.clamp(t, 0, 1)
end

local function bezier(a, b, c, d, t)
    local u = 1 - t
    return a * (u * u * u) + b * (3 * u * u * t) + c * (3 * u * t * t) + d * (t * t * t)
end

local function smooth(from, to, x)
    local t = clamp01((x - from) / (to - from))
    return t * t * (3 - 2 * t)
end

-- Like smooth, but the acceleration starts and ends at zero too.
local function smoother(from, to, x)
    local t = clamp01((x - from) / (to - from))
    return clamp01(t * t * t * (t * (t * 6 - 15) + 10))
end

-- A knock at time 0: swings from -1 to 1 that die out within CONNECT_TIME.
local function ring(time, period)
    return math.sin(math.max(time, 0) / period * math.pi * 2) * (1 - smoother(0.05, CONNECT_TIME, time))
end

local function easeOutBack(t)
    local u = t - 1
    return 1 + 2.7 * u * u * u + 1.7 * u * u
end

-- The pigeon's route as fractions of the screen: a dive in from the top left, a
-- hard pull up, over the top, a dip, and a climb out to the top right.
local ROUTE = {
    { -0.07, 0.08 }, { 0.04, 0.15 }, { 0.15, 0.33 }, { 0.27, 0.46 }, { 0.38, 0.33 }, { 0.47, 0.18 },
    { 0.57, 0.17 }, { 0.67, 0.27 }, { 0.78, 0.33 }, { 0.89, 0.17 }, { 1.0, -0.12 }, { 1.1, -0.42 },
}
local LOW, TOP, DIP = 4, 6.4, 8.8 -- places along the route

-- Turns a path into a flight that can be looked up by time. point(place) gives
-- x and y, speed(place) how fast the pigeon goes there; marks name places, and
-- the flight gets the time of each one.
local function planFlight(length, first, last, point, speed, marks)
    local steps = 360
    local places, times = { first }, { 0 }
    local x, y = point(first)
    for step = 1, steps do
        local place = first + (last - first) * step / steps
        local nextX, nextY = point(place)
        places[step + 1] = place
        times[step + 1] = times[step] + math.sqrt((nextX - x) ^ 2 + (nextY - y) ^ 2) / speed(place)
        x, y = nextX, nextY
    end
    local stretch = length / times[#times]

    -- Even time steps from here on, so looking up a moment is cheap.
    local samples, count, cursor = {}, 240, 1
    local flight = {}
    for index = 0, count do
        local time = index / count * length
        while cursor < steps and times[cursor + 1] * stretch < time do
            cursor += 1
        end
        local from, to = times[cursor] * stretch, times[cursor + 1] * stretch
        local place = places[cursor] + (places[cursor + 1] - places[cursor]) * clamp01((time - from) / (to - from))
        local px, py = point(place)
        samples[index + 1] = { px, py, 0 }
        for name, mark in pairs(marks) do
            if not flight[name] and place >= mark then
                flight[name] = time
            end
        end
    end
    local previous
    for index, sample in ipairs(samples) do
        local before, after = samples[math.max(1, index - 3)], samples[math.min(#samples, index + 3)]
        local angle = math.atan2(after[2] - before[2], after[1] - before[1])
        -- Keep turning the same way through a loop instead of jumping by 360.
        if previous then
            angle = previous + (angle - previous + math.pi) % (2 * math.pi) - math.pi
        end
        sample[3], previous = angle, angle
    end
    function flight.At(time)
        local place = clamp01(time / length) * count
        local index = math.min(math.floor(place), count - 1)
        local a, b, t = samples[index + 1], samples[index + 2], place - index
        return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t
    end
    return flight
end

local function planIntro(view, length)
    -- Tall screens would make the climbs almost vertical, so flatten them there.
    local flatten = math.min(1, view.X / view.Y / 1.5)
    local function onRoute(place)
        local index = math.clamp(math.floor(place), 1, #ROUTE - 1)
        local t = place - index
        local a, b = ROUTE[math.max(1, index - 1)], ROUTE[index]
        local c, d = ROUTE[index + 1], ROUTE[math.min(#ROUTE, index + 2)]
        local point = {}
        for axis = 1, 2 do
            local p0, p1, p2, p3 = a[axis], b[axis], c[axis], d[axis]
            point[axis] = 0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t * t * t)
        end
        return point[1] * view.X, (0.14 + (point[2] - 0.14) * (point[2] > 0.14 and flatten or 1)) * view.Y, point[2]
    end
    -- Like a roller coaster: fast at the bottom, slow over the top.
    return planFlight(length, 1, #ROUTE, onRoute, function(place)
        local _, _, height = onRoute(place)
        return 0.8 + 1.9 * math.max(0, height - 0.12) + 1.1 * smooth(DIP - 0.3, DIP + 1.5, place)
    end, { Low = LOW, Top = TOP, Dip = DIP })
end

-- Dives in, loops once around the middle and climbs away. Places: 0-1 is the
-- dive, 1-2 the loop, 2-3 the climb.
local function planEscape(view, length, centre, radius, size)
    local bottom = centre + Vector2.new(0, radius)
    local start, finish = Vector2.new(-0.4 * size, view.Y * 0.1), Vector2.new(view.X * 0.87, view.Y * 0.15)
    local dive1, dive2 = Vector2.new(view.X * 0.14, view.Y * 0.3), bottom - Vector2.new(radius * 0.9, 0)
    local climb1, climb2 = bottom + Vector2.new(radius * 0.9, 0), finish + Vector2.new(-view.X * 0.1, view.Y * 0.3)
    return planFlight(length, 0, 3, function(place)
        if place < 1 then
            local at = bezier(start, dive1, dive2, bottom, place)
            return at.X, at.Y
        elseif place < 2 then
            local angle = (place - 1) * 2 * math.pi
            return centre.X + radius * math.sin(angle), centre.Y + radius * math.cos(angle)
        end
        local at = bezier(bottom, climb1, climb2, finish, place - 2)
        return at.X, at.Y
    end, function(place)
        if place < 1 then
            return 0.9 + 0.6 * place
        elseif place < 2 then
            return 1.1 + 0.4 * math.cos((place - 1) * 2 * math.pi)
        end
        return 1.5 - 0.8 * (place - 2)
    end, { Grab = 1, Crest = 1.42, Leave = 2 })
end

-- Wing beats between two moments, beginning and ending on beat cell 4 so they
-- join up with the rolls and glides.
local function beatCell(from, to, time)
    local count = math.max(1, math.floor((to - from) * 3 + 0.5)) * FLAP_FRAMES
    return (3 + math.floor((time - from) / (to - from) * count)) % FLAP_FRAMES
end

local function glideCell(from, to, time)
    return FLAP_FRAMES + math.min(3, math.floor(math.min(time - from, to - time) * 24))
end

-- One RenderStepped connection drives every animation, and it is disconnected
-- whenever nothing is moving. A job returns true when it is finished.
local Animator = {}
Animator.__index = Animator

function Animator.new()
    return setmetatable({ Jobs = {} }, Animator)
end

function Animator:Run(name, job)
    self.Jobs[name] = { Step = job, Time = 0 }
    if not self.Connection then
        self.Connection = RunService.RenderStepped:Connect(function(dt)
            self:Step(math.min(dt, 0.1))
        end)
    end
end

function Animator:Step(dt)
    local names = {}
    for name in pairs(self.Jobs) do
        table.insert(names, name)
    end
    for _, name in ipairs(names) do
        local job = self.Jobs[name]
        if job then
            job.Time += dt
            local ran, done = pcall(job.Step, job.Time, dt)
            if not ran then
                warn("[FeatherHub] animation failed: " .. tostring(done))
            end
            if (not ran or done) and self.Jobs[name] == job then
                self.Jobs[name] = nil
            end
        end
    end
    if next(self.Jobs) == nil then
        self:Stop()
    end
end

function Animator:Cancel(name)
    self.Jobs[name] = nil
end

function Animator:Stop()
    table.clear(self.Jobs)
    if self.Connection then
        self.Connection:Disconnect()
        self.Connection = nil
    end
end

-- Auto DPI, by the same rule as the hub's own window: 1 on 1080p-class screens
-- and phones, up to 2 on 4K and 1.4 on big tablets.
local function dpiFor(view)
    if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
        local factor = math.min(view.X / 1100, view.Y / 760)
        return factor < 1.1 and 1 or math.min(math.floor(factor * 20 + 0.5) / 20, 1.4)
    end
    local factor = math.min(view.X / 1920, view.Y / 1020)
    return factor < 1.15 and 1 or math.min(math.floor(factor * 20 + 0.5) / 20, 2)
end

-- How big the pigeon and its sparks are drawn. His pictures are 256 pixels, so
-- past 1.6 he would only get blurry.
local function animationUnit(view, autoDPI)
    local most = autoDPI and math.min(1.15 * dpiFor(view), 1.6) or 1.15
    return math.clamp(math.min(view.X / 1280, view.Y / 720), 0.55, most)
end

-- The feather the pigeon loses, and the loading screen's logo for it to land in.
-- The empty hexagon appears while it falls; it lands straight in its place there and
-- the ring lights up. The logo then waits for the loading screen to claim it through
-- env.FeatherHandoff. It has its own gui, so it outlives the key window.
-- art.Glow and art.Connect may be missing; the landing just shows less light then.
-- onFallen runs once: when the landing is over, or as soon as it is cut short.
local function dropFeather(host, autoDPI, art, x, y, pushX, pushY, unit, startTurn, startLength, onFallen)
    local env = getgenv and getgenv() or _G
    if env.FeatherHandoffStop then
        pcall(env.FeatherHandoffStop)
    end

    local gui = create("ScreenGui", { Name = "FeatherHandoff", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 1001, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
    local logo = create("Frame", { Name = "Logo", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Parent = gui })
    local function picture(name, image, cell, zIndex, parent)
        return create("ImageLabel", { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = image, ImageRectSize = Vector2.new(cell, cell), ImageTransparency = 1, ZIndex = zIndex, Parent = parent })
    end
    local hexagon = picture("Hexagon", art.Loader, LOGO_CELL, 1, logo)
    local sparks = {}
    if art.Connect then
        for layer = 1, 2 do
            sparks[layer] = picture("Connect" .. layer, art.Connect, SHEET_CELL, 2, logo)
            sparks[layer].Size = UDim2.fromScale(CONNECT_SCALE, CONNECT_SCALE)
        end
    end
    local glow, glowSpin
    if art.Glow then
        glow = picture("Glow", art.Glow, LOGO_CELL, 3, logo)
        glowSpin = create("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.35, 0.55), NumberSequenceKeypoint.new(1, 0.92) }), Parent = glow })
    end
    local feather = create("Frame", { Name = "Feather", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 4, Parent = logo })
    -- Two layers fade one cell into the next. Each has a label for both sheets,
    -- because giving a label another picture would make it blink.
    local layers = {}
    for layer = 1, 2 do
        layers[layer] = {}
        for sheet, image in ipairs({ art.Fall1, art.Fall2 }) do
            layers[layer][sheet] = picture("Layer" .. layer, image, SHEET_CELL, layer, feather)
        end
    end
    local handoff = { Logo = true }
    local connection
    local clock, over, fallen = 0, false, false
    local getTarget, onLanded, takeAt, takeTime, landed
    local fadeAt, fadeTime
    local goalX, goalY, goalSize

    local function release()
        if env.FeatherHandoff == handoff then
            env.FeatherHandoff = nil
        end
    end
    local function report(result)
        local callback = onLanded
        onLanded = nil
        if callback then
            task.spawn(function()
                local ran, problem = pcall(callback, result)
                if not ran then
                    warn("[FeatherHub] feather callback failed: " .. tostring(problem))
                end
            end)
        end
    end
    local function endFall()
        if fallen then
            return
        end
        fallen = true
        task.spawn(onFallen)
        task.delay(UNCLAIMED_TIME, function()
            if not getTarget then
                handoff.Cancel()
            end
        end)
    end
    local function finish()
        if over then
            return
        end
        over = true
        if connection then
            connection:Disconnect()
        end
        gui:Destroy()
        release()
        if env.FeatherHandoffStop == handoff.Cancel then
            env.FeatherHandoffStop = nil
        end
        report(false)
        endFall()
    end

    function handoff.Cancel()
        if not over and not fadeAt then
            fadeAt, fadeTime = clock, 0.3
            release()
            report(false)
            endFall()
        end
    end
    function handoff.Claim(target, callback)
        if over or fadeAt or getTarget or type(target) ~= "function" then
            return false
        end
        getTarget, onLanded = target, callback
        release()
        return true
    end

    local function findTarget()
        local ran, centre, size = pcall(getTarget)
        if ran and typeof(centre) == "Vector2" and type(size) == "number" and size > 0 and size < math.huge then
            local origin = gui.AbsolutePosition
            goalX, goalY, goalSize = centre.X - origin.X, centre.Y - origin.Y, size
        elseif not landed then
            handoff.Cancel()
        end
    end

    local function sheetCell(label, cell)
        label.ImageRectOffset = Vector2.new(cell % SHEET_COLUMNS, math.floor(cell / SHEET_COLUMNS)) * SHEET_CELL
    end
    local function showCell(layer, cell, transparency)
        -- The unused picture stays loaded, almost unseen, while the roll needs it.
        local unseen = clock < FALL_TIME and 0.995 or 1
        for sheet, label in ipairs(layers[layer]) do
            if sheet == math.floor(cell / SHEET_CELLS) + 1 then
                sheetCell(label, cell % SHEET_CELLS)
                label.ImageTransparency = math.min(transparency, unseen)
            else
                label.ImageTransparency = unseen
            end
        end
    end

    local function step(dt)
        clock += dt
        local view = gui.AbsoluteSize
        if view.X <= 0 or view.Y <= 0 then
            return
        end
        if getTarget then
            findTarget()
        end

        local size = math.min(LOGO_SIZE * (autoDPI and dpiFor(view) or 1), math.min(view.X, view.Y) * 0.55)
        local centreX, centreY = view.X / 2, view.Y / 2 - LOGO_RISE / LOGO_SIZE * size
        local contact = clock - FALL_TIME
        local waited = math.max(contact - CONNECT_TIME, 0)
        local breath = 0.5 - 0.5 * math.cos(waited / BREATH_TIME * math.pi * 2)

        -- Claimed: the logo glides over to the loading screen's while its light goes
        -- out. With no way to go and no light it is there at once.
        if getTarget and fallen and contact >= CONNECT_TIME and not takeAt and not fadeAt then
            local away = math.max(math.abs(goalX - centreX), math.abs(goalY - centreY), math.abs(goalSize - size))
            takeAt = clock
            takeTime = math.max(away < 1 and 0 or math.min(away * 0.015, 0.35), breath * 0.15)
        end
        local taken = 0
        if takeAt then
            taken = takeTime > 0 and smoother(takeAt, takeAt + takeTime, clock) or 1
            centreX += (goalX - centreX) * taken
            centreY += (goalY - centreY) * taken
            size += (goalSize - size) * taken
        end

        -- The pigeon's speed tosses the feather up and wears off. From there it
        -- glides into the logo, rocking like a pendulum: two swings that build up and
        -- die out, leaning into each, while it turns once about its shaft. It doesn't
        -- brake to a stop at the end, because the hexagon is what stops it.
        local fall = clamp01(clock / FALL_TIME)
        local way = smoother(0, 1, fall) - LAND_SPEED * fall ^ 3 * (4 - 7 * fall + 3 * fall * fall)
        local angle = fall * math.pi * 4
        local reach = smoother(0, 0.4, fall) * (1 - smoother(0.3, 1, fall))
        local swing = math.sin(angle) * reach
        local carry = (1 - math.exp(-3.5 * clock)) / 3.5
        local px, py = x + pushX * carry, y + pushY * carry
        px += (centreX + REST_X * size - px) * way + swing * math.min(115 * unit, view.X * 0.1)
        py += (centreY + REST_Y * size - py) * way - swing * swing * 40 * unit
        local turn = startTurn * (1 - way) + math.cos(angle) * reach * 22 - 2.6 * ring(contact, 0.5)
        local roll = 360 * way + swing * 25
        -- It comes in a little closer to us than the hexagon and is pressed into it.
        local press = clamp01((fall - 0.82) / 0.18)
        local lift = smoother(0.4, 0.8, fall) * (1 - press * press)
        local first = startLength / size
        local length = first + (REST_SIZE - first) * smoother(0, 0.85, fall) + REST_SIZE * 0.1 * lift

        local gone = fadeAt and clamp01((clock - fadeAt) / fadeTime) or 0
        local strength = 1 - gone
        local spring = 1 - 0.035 * ring(contact, 0.3)
        logo.Size = UDim2.fromScale(size * spring / view.X, size * spring / view.Y)
        logo.Position = UDim2.fromScale(centreX / view.X, centreY / view.Y)
        -- It fades in where "Access granted" is just fading out.
        local arrive = smooth(0.4, 0.95, clock)
        hexagon.Size = UDim2.fromScale(0.88 + 0.12 * arrive, 0.88 + 0.12 * arrive)
        hexagon.ImageTransparency = 1 - arrive * strength

        feather.Size = UDim2.fromScale(length, length)
        feather.Position = UDim2.fromScale(0.5 + (px - centreX) / size, 0.5 + (py - centreY) / size)
        feather.Rotation = turn
        local opacity = strength
        local cell = math.floor(roll / 360 * FALL_CELLS)
        showCell(1, cell % FALL_CELLS, 1 - opacity)
        showCell(2, (cell + 1) % FALL_CELLS, 1 - opacity * (roll / 360 * FALL_CELLS - cell))

        -- Until contact the lights are loaded but almost unseen, like the sheets.
        local frame = math.max(contact, 0) / CONNECT_TIME * CONNECT_CELLS
        for layer, label in ipairs(sparks) do
            local spark = math.floor(frame) + layer - 1
            local part = layer == 1 and 1 - frame % 1 or frame % 1
            if contact < 0 then
                part = 0.005
            elseif spark >= CONNECT_CELLS then
                part = 0
            else
                sheetCell(label, spark)
            end
            label.ImageTransparency = 1 - part * strength
        end
        if glow then
            local flash = contact < 0 and 0.005 or 0.95 * math.sin(math.pi * math.sqrt(clamp01(contact / CONNECT_TIME)))
            glow.ImageTransparency = 1 - math.max(flash, BREATH_GLOW * breath * (1 - taken)) * strength
            glowSpin.Rotation = clock * 90 % 360
        end

        if taken >= 1 and not landed and not fadeAt then
            landed = true
            fadeAt, fadeTime = clock, 0.12
            report(true)
        elseif gone >= 1 then
            finish()
        elseif contact - dt >= CONNECT_TIME then
            -- A frame late, so what freezes on screen is the logo at rest.
            endFall()
        end
    end

    gui.Parent = host
    connection = RunService.RenderStepped:Connect(function(dt)
        if over then
            return
        end
        local ran, problem = true, nil
        if gui.Parent then
            -- After a hitch it goes on from where it was instead of jumping.
            ran, problem = pcall(step, math.min(dt, 1 / 30))
        end
        if not ran then
            warn("[FeatherHub] feather failed: " .. tostring(problem))
        end
        if not ran or not gui.Parent then
            finish()
        end
    end)
    -- Loads the script in time even at a very low frame rate.
    task.delay(FALL_TIME + CONNECT_TIME + 5, endFall)
    step(0)
    env.FeatherHandoff = handoff
    env.FeatherHandoffStop = handoff.Cancel
end

local KeyUI = {}
KeyUI.__index = KeyUI

function KeyUI.new(options)
    options = options or {}
    fetchWindowArt()
    local env = getgenv and getgenv() or _G
    if env.FeatherKeyUI then
        pcall(env.FeatherKeyUI.Destroy, env.FeatherKeyUI)
    end
    if env.FeatherHandoffStop then
        pcall(env.FeatherHandoffStop)
    end

    local title = options.Title or "Feather Hub"
    local folder = options.FolderName or "FeatherHub"
    local keyPath = folder .. "/key.txt"
    local self = setmetatable({ Connections = {}, Busy = false, Destroyed = false }, KeyUI)
    env.FeatherKeyUI = self

    local function connect(signal, handler)
        -- Another window can close this one while its pictures are written.
        if self.Destroyed then
            return
        end
        table.insert(self.Connections, signal:Connect(handler))
    end

    local gui = create("ScreenGui", { Name = "FeatherKey", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 1000, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
    self.Gui = gui
    local ok, host = pcall(function()
        return gethui()
    end)
    host = ok and host or game:GetService("CoreGui")
    gui.Parent = host

    -- Unseen until the intro fades it in or, without one, until it is complete.
    local root = create("Frame", { Name = "Window", Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(WIDTH, HEIGHT), BackgroundTransparency = 1, Parent = gui })
    local scale = create("UIScale", { Parent = root })
    local pillScale = create("UIScale", {}) -- the minimized pill's, made further down
    local autoDPI = options.AutoDPI ~= false
    local animator = Animator.new()
    self.Animator = animator
    local baseScale, pop = 1, 1
    local function applyScale()
        scale.Scale = baseScale * pop
    end
    local function fit()
        local view = gui.AbsoluteSize
        if view.X > 0 and view.Y > 0 then
            baseScale = math.min(autoDPI and dpiFor(view) or 1, (view.X - 24) / WIDTH, (view.Y - 48) / HEIGHT)
            pillScale.Scale = autoDPI and dpiFor(view) or 1
            applyScale()
        end
    end
    connect(gui:GetPropertyChangedSignal("AbsoluteSize"), fit)
    fit()

    local card = create("Frame", { Name = "Card", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), Active = true, Parent = root }, {
        corner(18),
        stroke(COLORS.Line),
        create("UIGradient", { Rotation = 90, Color = ColorSequence.new(COLORS.Top, COLORS.Bottom) }),
    })

    -- Falling feathers sit behind everything in the window. They fade out before
    -- the edges, so no clipping (and no costly CanvasGroup) is needed.
    local sky = create("Frame", { Name = "Sky", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = card })
    local random = Random.new()
    local falling = {}
    for index = 1, 11 do
        local size = random:NextInteger(16, 30)
        local feather = icon("Feather", size, index % 4 == 0 and COLORS.Text or COLORS.Soft, { AnchorPoint = Vector2.new(0.5, 0.5), ImageTransparency = 1, Parent = sky })
        falling[index] = {
            Object = feather,
            X = 0.36 + 0.6 * ((index - 1) / 10),
            Y = random:NextNumber(0, 1),
            Speed = random:NextNumber(0.045, 0.085),
            Phase = random:NextNumber(0, 6.28),
            Swing = random:NextNumber(1.1, 1.7),
            Reach = random:NextNumber(10, 22),
            Alpha = random:NextNumber(0.16, 0.36),
        }
    end
    local function ambient(time, dt)
        for _, flake in ipairs(falling) do
            local angle = time * flake.Swing + flake.Phase
            -- A feather swings like a pendulum: it tips into each swing and drops
            -- faster through the middle than at the turns.
            flake.Y = (flake.Y + flake.Speed * dt * (1 + 0.45 * math.cos(angle * 2))) % 1
            local fade = clamp01(math.min(flake.Y, 1 - flake.Y) * 5)
            flake.Object.Position = UDim2.new(flake.X, math.sin(angle) * flake.Reach, 0.07 + flake.Y * 0.86, 0)
            flake.Object.Rotation = 80 * math.sin(flake.Phase) + math.cos(angle) * 34
            flake.Object.ImageTransparency = 1 - flake.Alpha * fade
        end
    end

    -- Plumage along the top edge: both halves lie outwards from the middle.
    local plumage = {}
    for layer = 1, 2 do
        for side = -1, 1, 2 do
            for step = 13 - layer, 0, -1 do
                local x, y, turn = WIDTH / 2 + side * (12 + step * 27 + (layer - 1) * 12), layer == 1 and -1 or 3, side * (98 + (step % 3) * 3)
                local object = icon("Feather", layer == 1 and 46 or 34, layer == 1 and COLORS.Accent or (step % 2 == 0 and COLORS.Text or COLORS.Soft), {
                    Name = "Trim",
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.fromOffset(x, y),
                    Rotation = turn,
                    ZIndex = 4 + layer,
                    Parent = root,
                })
                table.insert(plumage, { Object = object, X = x, Y = y, Rotation = turn, Side = side })
            end
        end
    end

    -- Game art.
    local art = create("ImageLabel", { Name = "Art", Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(276, 328), BackgroundColor3 = COLORS.Field, ScaleType = Enum.ScaleType.Crop, Image = "rbxthumb://type=GameIcon&id=" .. tostring(game.GameId) .. "&w=512&h=512", ZIndex = 2, Parent = card }, { corner(12) })
    local shade = create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 2, Parent = art }, {
        corner(12),
        create("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.55, 0.8), NumberSequenceKeypoint.new(1, 0.1) }) }),
    })
    local gameName = text({ Name = "GameName", Position = UDim2.new(0, 18, 1, -60), Size = UDim2.new(1, -36, 0, 22), Font = Enum.Font.BuilderSansBold, TextSize = 19, TextTruncate = Enum.TextTruncate.AtEnd, Text = options.GameName or "Loading", ZIndex = 3, Parent = shade })
    text({ Position = UDim2.new(0, 18, 1, -36), Size = UDim2.new(1, -36, 0, 18), TextSize = 14, TextColor3 = COLORS.Muted, Text = "Made for this game", ZIndex = 3, Parent = shade })

    local body = create("Frame", { Name = "Body", Position = UDim2.fromOffset(312, 0), Size = UDim2.new(0, 420, 1, 0), BackgroundTransparency = 1, ZIndex = 2, Parent = card })

    local function button(props, onClick)
        props.AutoButtonColor = false
        props.Font = props.Font or Enum.Font.BuilderSansMedium
        props.TextColor3 = props.TextColor3 or COLORS.Text
        props.TextSize = props.TextSize or 15
        props.BorderSizePixel = 0
        local object = create("TextButton", props)
        local rest = object.BackgroundTransparency
        connect(object.MouseEnter, function()
            if rest < 1 then
                TweenService:Create(object, TweenInfo.new(0.15), { BackgroundTransparency = 0.18 }):Play()
            end
        end)
        connect(object.MouseLeave, function()
            if rest < 1 then
                TweenService:Create(object, TweenInfo.new(0.2), { BackgroundTransparency = rest }):Play()
            end
        end)
        connect(object.MouseButton1Click, onClick)
        return object
    end

    -- Header: wordmark, supported games, minimize, close.
    local header = create("Frame", { Name = "Header", Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, Active = true, Parent = body })
    -- The hub's own title is drawn as its logo: a feather that is the f, then the
    -- rest of the word. Any other title is plain text beside a feather.
    local lettered = string.lower(title) == "feather hub" and image("WordmarkText") ~= "" and image("WordmarkF") ~= ""
    local logoPicture, logoColor = lettered and "WordmarkF" or "Feather", lettered and Color3.fromRGB(184, 68, 251) or COLORS.Soft
    local logoX, logoTurn = lettered and 10 or 13, lettered and 0 or 35
    local logo = icon(logoPicture, 38, logoColor, { Name = "Logo", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(logoX, 20), Rotation = logoTurn, Parent = header })
    local mark
    if lettered then
        mark = create("ImageLabel", { Name = "Wordmark", Position = UDim2.fromOffset(0, 2), Size = UDim2.fromOffset(190, 37), BackgroundTransparency = 1, Image = image("WordmarkText"), ScaleType = Enum.ScaleType.Fit, Parent = header })
    else
        mark = text({ Name = "Wordmark", Position = UDim2.fromOffset(36, 4), Size = UDim2.fromOffset(180, 32), Font = Enum.Font.FredokaOne, TextSize = 26, TextColor3 = Color3.new(1, 1, 1), Text = string.upper(title), Parent = header })
    create("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(235, 220, 255), Color3.fromRGB(150, 92, 240)), Parent = mark })
    create("UIStroke", { Color = Color3.fromRGB(56, 24, 112), Thickness = 2, Parent = mark })

    end
    local drag, dragStart, startPosition
    connect(header.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            drag, dragStart, startPosition = input, input.Position, root.Position
        end
    end)
    connect(UserInputService.InputChanged, function(input)
        if drag and (input.UserInputType == Enum.UserInputType.MouseMovement or input == drag) then
            local delta = input.Position - dragStart
            root.Position = UDim2.new(startPosition.X.Scale, startPosition.X.Offset + delta.X, startPosition.Y.Scale, startPosition.Y.Offset + delta.Y)
        end
    end)
    connect(UserInputService.InputEnded, function(input)
        if drag and (input == drag or input.UserInputType == Enum.UserInputType.MouseButton1) then
            drag = nil
        end
    end)

    local pill
    button({ Name = "Close", Position = UDim2.fromOffset(392, 6), Size = UDim2.fromOffset(28, 28), BackgroundTransparency = 1, Text = "✕", TextSize = 17, TextColor3 = COLORS.Muted, Parent = header }, function()
        self:Destroy()
    end)
    button({ Name = "Minimize", Position = UDim2.fromOffset(356, 6), Size = UDim2.fromOffset(28, 28), BackgroundTransparency = 1, Text = "—", TextSize = 17, TextColor3 = COLORS.Muted, Parent = header }, function()
        root.Visible = false
        pill.Visible = true
        animator:Cancel("ambient")
    end)
    pill = button({ Name = "Pill", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 60), Size = UDim2.fromOffset(170, 40), BackgroundColor3 = COLORS.Top, Text = title, Font = Enum.Font.BuilderSansBold, Visible = false, Parent = gui }, function()
        pill.Visible = false
        root.Visible = true
        animator:Run("ambient", ambient)
    end)
    pillScale.Parent = pill
    corner(20).Parent = pill
    stroke(COLORS.Accent).Parent = pill
    icon("Feather", 24, COLORS.Soft, { Position = UDim2.fromOffset(12, 8), Rotation = 35, Parent = pill })

    -- Title.
    text({ Name = "Heading", Position = UDim2.fromOffset(0, 80), Size = UDim2.new(1, 0, 0, 30), Font = Enum.Font.BuilderSansBold, TextSize = 28, Text = "Enter your key", Parent = body })
    local subtitle = text({ Name = "Subtitle", Position = UDim2.fromOffset(0, 114), Size = UDim2.new(1, 0, 0, 18), TextSize = 15, TextColor3 = COLORS.Muted, TextTruncate = Enum.TextTruncate.AtEnd, Text = "Paste it below to load the script.", Parent = body })

    local field = create("Frame", { Name = "Field", Position = UDim2.fromOffset(0, 148), Size = UDim2.new(1, 0, 0, 52), BackgroundColor3 = COLORS.Field, Parent = body }, { corner(12) })
    local fieldStroke = stroke(COLORS.Line)
    fieldStroke.Parent = field
    icon("Key", 20, COLORS.Muted, { Position = UDim2.fromOffset(16, 16), Parent = field })
    local box = create("TextBox", { Name = "Key", Position = UDim2.fromOffset(46, 0), Size = UDim2.new(1, -60, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.BuilderSans, TextSize = 16, TextColor3 = COLORS.Text, PlaceholderColor3 = COLORS.Muted, PlaceholderText = "Paste your key", Text = "", ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, ClipsDescendants = true, Parent = field })
    self.Box = box

    local status = text({ Name = "Status", Position = UDim2.fromOffset(0, 266), Size = UDim2.new(1, 0, 0, 18), TextSize = 14, TextTruncate = Enum.TextTruncate.AtEnd, Text = "", Parent = body })
    function self:SetStatus(message, color)
        status.Text = message or ""
        status.TextColor3 = color or COLORS.Muted
    end

    local animate = options.Animations ~= false and image("Pigeon") ~= "" and image("Roll") ~= "" and image("Feather") ~= ""
    local stage, skip, dim, fader, pigeon, roller, carrier, tumbler, bearer, spinner, hero, caption, plume
    local redeem
    -- Set while the intro waits for its pictures; shows the window without it.
    local skipWait
    local burstPool, trail = {}, {}
    -- Set once the feather and the logo are here; without them there is no handoff.
    local fallArt

    local function buildStage()
        if stage then
            stage.Visible = true
            skip.Visible = true
            return
        end
        -- The stage itself takes no input, so the window works while the
        -- feather is still settling. Skip covers the screen only until then.
        stage = create("Frame", { Name = "Stage", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 50, Parent = gui })
        skip = create("TextButton", { Name = "Skip", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Parent = stage })
        -- The dim belongs behind the window, not on the stage.
        dim = create("Frame", { Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(8, 4, 18), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = -1, Parent = gui })
        -- Holds the window only while it fades in, so the cost of a CanvasGroup
        -- is paid for half a second.
        fader = create("CanvasGroup", { Name = "Fader", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, GroupTransparency = 1, Parent = gui })
        hero = icon(logoPicture, 96, COLORS.Text, { Name = "DroppedFeather", AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, ZIndex = 4, Parent = stage })
        pigeon = create("ImageLabel", { Name = "Pigeon", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Image = image("Pigeon"), ImageRectSize = Vector2.new(SHEET_CELL, SHEET_CELL), Visible = false, ZIndex = 5, Parent = stage })
        roller = create("ImageLabel", { Name = "Roller", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Image = image("Roll"), ImageRectSize = Vector2.new(SHEET_CELL, SHEET_CELL), Visible = false, ZIndex = 5, Parent = stage })
        carrier = create("ImageLabel", { Name = "Carrier", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Image = image("Carry"), ImageRectSize = Vector2.new(SHEET_CELL, SHEET_CELL), Visible = false, ZIndex = 5, Parent = stage })
        tumbler = create("ImageLabel", { Name = "Tumbler", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Image = image("CarryRoll"), ImageRectSize = Vector2.new(SHEET_CELL, SHEET_CELL), Visible = false, ZIndex = 5, Parent = stage })
        bearer = create("ImageLabel", { Name = "Bearer", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Image = image("Plume"), ImageRectSize = Vector2.new(SHEET_CELL, SHEET_CELL), Visible = false, ZIndex = 5, Parent = stage })
        spinner = create("ImageLabel", { Name = "Spinner", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Image = image("PlumeRoll"), ImageRectSize = Vector2.new(SHEET_CELL, SHEET_CELL), Visible = false, ZIndex = 5, Parent = stage })
        for index = 1, 56 do
            trail[index] = create("Frame", { Name = "Trail", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(239, 228, 255), BorderSizePixel = 0, Visible = false, ZIndex = 2, Parent = stage })
        end
        plume = icon("LoadFeather", 44, Color3.new(1, 1, 1), { Name = "LoadingFeather", AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, ZIndex = 6, Parent = stage })
        caption = create("ImageLabel", { Name = "Caption", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, Image = image("Granted"), ImageTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 7, Parent = stage })
        connect(skip.MouseButton1Click, function()
            if self.SkipIntro then
                self.SkipIntro()
            end
        end)
    end

    -- Small feathers flying apart. Bursts can overlap, so each name has its own.
    local function burst(name, x, y, count, speed, rate)
        local pool = burstPool[name] or {}
        burstPool[name] = pool
        for index = 1, count do
            local item = pool[index]
            if not item then
                item = { Object = icon("Feather", 26, index % 3 == 0 and COLORS.Text or COLORS.Soft, { AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 3, Parent = stage }) }
                pool[index] = item
            end
            local angle = index / count * math.pi * 2 + random:NextNumber(-0.2, 0.2)
            local force = speed * random:NextNumber(0.55, 1)
            item.VX, item.VY = math.cos(angle) * force, math.sin(angle) * force - speed * 0.25
            item.Spin = random:NextNumber(-260, 260)
            item.Angle = math.deg(angle) + 90
            item.Object.Size = UDim2.fromOffset(random:NextInteger(18, 34), random:NextInteger(18, 34))
            item.Object.Visible = true
        end
        animator:Run("burst" .. name, function(time)
            time *= rate or 1
            local drag = 3.2
            local travelled = (1 - math.exp(-drag * time)) / drag
            for index = 1, count do
                local item = pool[index]
                item.Object.Position = UDim2.fromOffset(x + item.VX * travelled, y + item.VY * travelled + 140 * time * time)
                item.Object.Rotation = item.Angle + item.Spin * travelled
                item.Object.ImageTransparency = clamp01((time - 0.45) / 0.5)
            end
            if time >= 0.95 then
                for index = 1, count do
                    pool[index].Object.Visible = false
                end
                return true
            end
            return false
        end)
    end

    local function hidePigeon()
        for _, label in ipairs({ pigeon, roller, carrier, tumbler, bearer, spinner }) do
            label.Visible = false
        end
    end

    -- carrying is "f" for the logo's letter, "feather" for the loading screen's
    -- feather, or nil. Positions use scale, not offset: offsets are whole pixels
    -- and would jitter.
    local function showPigeon(x, y, cell, rotation, size, rolling, carrying)
        local view = gui.AbsoluteSize
        local object = rolling and roller or pigeon
        if carrying == "f" then
            object = rolling and tumbler or carrier
        elseif carrying then
            object = rolling and spinner or bearer
        end
        object.ImageRectOffset = Vector2.new((cell % SHEET_COLUMNS) * SHEET_CELL, math.floor(cell / SHEET_COLUMNS) * SHEET_CELL)
        object.Size = UDim2.fromScale(size / view.X, size / view.Y)
        object.Position = UDim2.fromScale(x / view.X, y / view.Y)
        object.Rotation = rotation
        object.Visible = true
        object.ImageTransparency = 0
        -- The other sheets stay loaded but unseen, so switching never flickers.
        for _, other in ipairs({ pigeon, roller, carrier, tumbler, bearer, spinner }) do
            if other ~= object then
                other.Size, other.Position, other.ImageTransparency = object.Size, object.Position, 0.995
                other.Visible = true
            end
        end
    end

    -- Fine lines trail from the wing tips and wind into a spiral in a roll.
    local function drawTrail(flight, time, from, to, count, unit, sizeAt, rollProgress)
        local view = gui.AbsoluteSize
        local length = count / 2
        local function tip(at, side)
            local x, y, tilt = flight.At(at)
            local out = side * math.sin(math.rad(20 + 360 * (rollProgress(at) or 0))) * 0.27 * sizeAt(at)
            return x - math.sin(tilt) * out, y + math.cos(tilt) * out
        end
        for index = 1, count do
            local piece = trail[index]
            local side = index <= length and -1 or 1
            local step = (index - 1) % length
            local newer = time - step * 0.022
            local older = newer - 0.022
            piece.Visible = older >= from and newer <= to
            if piece.Visible then
                local ax, ay = tip(newer, side)
                local bx, by = tip(older, side)
                local dx, dy = ax - bx, ay - by
                local age = step / length
                piece.Size = UDim2.fromScale((math.sqrt(dx * dx + dy * dy) + 1) / view.X, 2.6 * unit * (1 - age * 0.7) / view.Y)
                piece.Position = UDim2.fromScale((ax + bx) / 2 / view.X, (ay + by) / 2 / view.Y)
                piece.Rotation = math.deg(math.atan2(dy, dx))
                piece.BackgroundTransparency = 0.35 + 0.65 * age
            end
        end
    end

    -- When the feather touches down: the logo gives a soft bounce with one
    -- fading echo, light sweeps over the title, and a wave runs outwards
    -- through the plumage from where it landed.
    local function playLanding()
        local echo = icon(logoPicture, 38, COLORS.Text, { Name = "Echo", AnchorPoint = Vector2.new(0.5, 0.5), Position = logo.Position, Rotation = logoTurn, ImageTransparency = 1, Parent = header })
        local halo = create("Frame", { Name = "Halo", AnchorPoint = Vector2.new(0.5, 0.5), Position = logo.Position, BackgroundTransparency = 1, Parent = header }, { create("UICorner", { CornerRadius = UDim.new(1, 0) }) })
        local haloStroke = create("UIStroke", { Color = COLORS.Soft, Thickness = 2, Parent = halo })
        local shine
        if lettered then
            shine = create("ImageLabel", { Name = "Shine", Position = mark.Position, Size = mark.Size, BackgroundTransparency = 1, Image = image("WordmarkGlint"), ImageColor3 = COLORS.Soft, ScaleType = Enum.ScaleType.Fit, ZIndex = 2, Parent = header })
        else
            shine = text({ Name = "Shine", Position = mark.Position, Size = mark.Size, Font = mark.Font, TextSize = mark.TextSize, TextColor3 = Color3.new(1, 1, 1), Text = mark.Text, ZIndex = 2, Parent = header })
        end
        local sweep = create("UIGradient", {
            Rotation = 20,
            Offset = Vector2.new(-1, 0),
            Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.38, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.62, 1), NumberSequenceKeypoint.new(1, 1) }),
            Parent = shine,
        })
        local centreX = 312 + logoX
        animator:Run("landing", function(time)
            local done = time >= 1.1
            local calm = math.exp(-5.5 * time)
            local size = done and 38 or 38 * (1 + (lettered and 0.24 or 0.42) * calm * math.sin(time * 13))
            logo.Size = UDim2.fromOffset(size, size)
            logo.Rotation = done and logoTurn or logoTurn - 16 * calm * math.sin(time * 11)

            local spread = clamp01(time / 0.65)
            local out = 1 - (1 - spread) ^ 3
            echo.Size = UDim2.fromOffset(38 + 44 * out, 38 + 44 * out)
            echo.ImageTransparency = 0.45 + 0.55 * spread
            halo.Size = UDim2.fromOffset(24 + 86 * out, 24 + 86 * out)
            haloStroke.Transparency = 0.25 + 0.75 * spread
            sweep.Offset = Vector2.new(-0.7 + 1.5 * smooth(0.12, 0.85, time), 0)

            for _, item in ipairs(plumage) do
                local wave = done and 0 or math.sin(math.pi * clamp01((time - math.abs(item.X - centreX) / 900) / 0.38))
                item.Object.Position = UDim2.fromOffset(item.X, item.Y - 9 * wave)
                item.Object.Rotation = item.Rotation - item.Side * 16 * wave
            end
            if done then
                echo:Destroy()
                halo:Destroy()
                shine:Destroy()
            end
            return done
        end)
    end

    -- The pigeon dives in, pulls up hard, rolls over the top and shakes one
    -- feather loose, dips on open wings, then rolls again as it climbs away. The
    -- feather rocks slowly down, the window comes down softly with it, and the
    -- feather lands as the logo.
    local function playIntro()
        buildStage()
        logo.ImageTransparency = 1
        local view = gui.AbsoluteSize
        local unit = animationUnit(view, autoDPI)
        local size = 370 * unit
        local flyTime = 3
        local flight = planIntro(view, flyTime)
        -- Each roll begins and ends on beat cell 4, and so does every glide.
        local rollAt, rollEnd = flight.Top - 0.34, flight.Top + 0.26
        local pullAt, climbAt = flight.Low - 0.12, flight.Dip - 0.05
        local againAt = climbAt + 0.3
        local againEnd = againAt + 0.5
        local dropAt = rollAt + (rollEnd - rollAt) * 0.501 -- on his back
        -- The window waits until the pigeon is gone and is in place for the landing.
        local showAt, showTime = flyTime, 1
        local landAt = showAt + showTime
        local fallTime = landAt - dropAt
        local appearing, shown = false, false

        local function sizeAt(time)
            return size * (0.5 + 0.6 * smooth(0, flight.Low, time) - 0.15 * smooth(flight.Low, flight.Top, time) + 0.45 * smooth(flight.Dip, flyTime, time))
        end
        -- How far through a roll the pigeon is, or nil outside the rolls.
        local function rollProgress(time)
            if time >= rollAt and time < rollEnd then
                return (time - rollAt) / (rollEnd - rollAt)
            elseif time >= againAt and time < againEnd then
                return (time - againAt) / (againEnd - againAt)
            end
            return nil
        end
        local function cellAt(time)
            local roll = rollProgress(time)
            if roll then
                return math.min(15, math.floor(roll * 16)), true
            elseif time < pullAt then
                return glideCell(-1, pullAt, time)
            elseif time < rollAt then
                return beatCell(pullAt, rollAt, time)
            elseif time < climbAt then
                return glideCell(rollEnd, climbAt, time)
            elseif time < againAt then
                return beatCell(climbAt, againAt, time)
            end
            return beatCell(againEnd, againEnd + 1 / 3, time)
        end
        local function held(time)
            local x, y, tilt = flight.At(time)
            local now = sizeAt(time)
            local spin = (rollProgress(time) or 0) * 2 * math.pi
            if lettered then
                local along, down = -0.05 * now, -0.1145 * now
                return x + math.cos(tilt) * along - math.sin(tilt) * down, y + math.sin(tilt) * along + math.cos(tilt) * down, math.deg(tilt) + 74, 0.36 * now, spin
            end
            local below, back = 0.08 * now * math.cos(spin), 0.095 * now
            local length = 112 * unit * now / sizeAt(dropAt)
            local turn = math.deg(tilt) + logoTurn + 60 + math.sin(time * 9) * 5
            local lean = math.rad(turn)
            x = x - math.sin(tilt) * below - math.cos(tilt) * back - math.sin(lean) * length * 0.12
            y = y + math.cos(tilt) * below - math.sin(tilt) * back + math.cos(lean) * length * 0.12
            return x, y, turn, length, spin
        end
        local dropX, dropY, dropTurn, dropLength = held(dropAt)
        local beforeX, beforeY = flight.At(dropAt - 0.02)
        local pushX, pushY = flight.At(dropAt)
        pushX, pushY = (pushX - beforeX) * 25, (pushY - beforeY) * 25

        local function sink(ease)
            pop = 0.96 + 0.04 * ease
            applyScale()
            root.Position = UDim2.new(0.5, 0, 0.5, -34 * unit * (1 - ease))
        end
        sink(0)

        local function settle()
            shown = true
            skip.Visible = false
            pop = 1
            applyScale()
            root.Position = UDim2.fromScale(0.5, 0.5)
            root.Parent = gui
            root.Visible = true
        end
        local function finishIntro()
            self.SkipIntro = nil
            animator:Cancel("intro")
            if not shown then
                settle()
            end
            if not appearing then
                animator:Run("ambient", ambient)
            end
            logo.ImageTransparency = 0
            dim.BackgroundTransparency = 1
            stage.Visible, hero.Visible = false, false
            hidePigeon()
            for _, piece in ipairs(trail) do
                piece.Visible = false
            end
        end
        self.SkipIntro = finishIntro

        animator:Run("intro", function(time)
            dim.BackgroundTransparency = 1 - 0.4 * smooth(0, 0.6, time) * (1 - smooth(showAt, landAt, time))

            if time < flyTime then
                local x, y, tilt = flight.At(time)
                local cell, rolling = cellAt(time)
                showPigeon(x, y, cell, math.deg(tilt), sizeAt(time), rolling, lettered and time < rollEnd and not (rolling and cell > 10) and "f" or nil)
            else
                hidePigeon()
            end

            drawTrail(flight, time, pullAt - 0.35, flyTime, 28, unit, sizeAt, rollProgress)

            -- The window fades in while it sinks softly into place.
            if time >= showAt and not shown then
                local t = clamp01((time - showAt) / showTime)
                local ease = 1 - (1 - t) ^ 4
                if not appearing then
                    appearing = true
                    root.Parent = fader
                    root.Visible = true
                    animator:Run("ambient", ambient)
                end
                fader.GroupTransparency = 1 - smooth(0, 0.9, t)
                sink(ease)
                if t >= 1 then
                    settle()
                end
            end

            if time < dropAt then
                local x, y, turn, length, spin = held(time)
                hero.Visible = true
                hero.Size = UDim2.fromScale(length / view.X, length / view.Y)
                hero.Position = UDim2.fromScale(x / view.X, y / view.Y)
                hero.Rotation = turn
                hero.ImageTransparency = lettered and 0.995 or 0
                hero.ImageColor3 = lettered and logoColor or COLORS.Text
                hero.ZIndex = spin > 0 and spin < math.pi and 4 or 6
            else
                local fall = clamp01((time - dropAt) / fallTime)
                -- Worked out, as the engine may not lay out a window it never showed.
                local target = view / 2 + Vector2.new(312 + logoX - WIDTH / 2, 18 + 20 - HEIGHT / 2) * scale.Scale + Vector2.new(0, root.Position.Y.Offset)
                -- Wide slow swings that die out as it comes to rest. It hangs at
                -- the end of each swing and leans into the next one.
                local angle = fall * math.pi * 4
                local reach = (1 - fall) * smooth(0, 0.15, fall)
                local swing = math.sin(angle) * reach
                local length = dropLength + (38 * scale.Scale - dropLength) * smooth(0.35, 1, fall)
                -- Narrowing the picture makes it look like it rolls on its shaft.
                local roll = 1 - 0.5 * math.abs(math.sin(angle * 0.5)) * (1 - fall)
                local carry = (1 - math.exp(-3.5 * (time - dropAt))) / 3.5
                local fromX, fromY = dropX + pushX * carry, dropY + pushY * carry
                hero.Visible = not shown or root.Visible
                hero.Size = UDim2.fromScale(length * roll / view.X, length / view.Y)
                hero.Position = UDim2.fromScale(
                    (fromX + (target.X - fromX) * smooth(0, 1, fall) + swing * 150 * unit) / view.X, (fromY + (target.Y - fromY) * (fall * 0.5 + smooth(0, 1, fall) * 0.5) - swing * swing * 22 * unit) / view.Y
                )
                hero.Rotation = logoTurn + (dropTurn - logoTurn) * (1 - smooth(0, 0.9, fall)) + math.cos(angle) * reach * 45
                hero.ImageTransparency = 0
                hero.ImageColor3 = (lettered and logoColor or COLORS.Text):Lerp(logoColor, smooth(0.4, 1, fall))
            end

            if time >= landAt then
                finishIntro()
                playLanding()
                return true
            end
            return false
        end)
    end

    -- The window folds up into a black feather. The pigeon dives in, snatches it,
    -- loops around the words and rolls away into the distance. The roll shakes a
    -- feather loose: drop runs then, and done when the animation is over.
    local function playUnlock(done, drop)
        buildStage()
        hero.Visible = false
        dim.BackgroundTransparency = 1
        local view = gui.AbsoluteSize
        local unit = animationUnit(view, autoDPI)
        local centre = view / 2
        local size = 330 * unit
        local radius = math.min(view.X * 0.3, view.Y * 0.3, 260 * unit)
        local enterAt, flyTime = 0.45, 2.5
        local flight = planEscape(view, flyTime, centre, radius, size)
        local rollAt = flight.Leave + 0.12
        local rollEnd = rollAt + 0.42
        local dropAt, dropped = rollAt + (rollEnd - rollAt) * 0.501, false
        local goneAt = enterAt + flyTime
        local endAt = goneAt + 0.35

        local function sizeAt(time)
            return size * (0.65 + 0.45 * smooth(0, flight.Grab, time) - 0.95 * smooth(flight.Leave, flyTime, time))
        end
        local function rollProgress(time)
            if time >= rollAt and time < rollEnd then
                return (time - rollAt) / (rollEnd - rollAt)
            end
            return nil
        end
        local function cellAt(time)
            local roll = rollProgress(time)
            if roll then
                return math.min(15, math.floor(roll * 16)), true
            elseif time < flight.Grab then
                return glideCell(-1, flight.Grab, time)
            elseif time < flight.Crest then
                return beatCell(flight.Grab, flight.Crest, time)
            elseif time < flight.Leave - 0.1 then
                return glideCell(flight.Crest, flight.Leave - 0.1, time)
            elseif time < rollAt then
                return beatCell(flight.Leave - 0.1, rollAt, time)
            end
            return beatCell(rollEnd, rollEnd + 1 / 3, time)
        end

        -- Where the feather sits in his feet, as shares of his size: level, and on
        -- his back at the top of the roll.
        local ALONG, LEVEL, OVER, TURN, LENGTH = 0.0223, 0.1094, -0.1851, 40, 0.36
        local function held(time, down)
            local x, y, tilt = flight.At(time)
            local now = sizeAt(time)
            local turn = (math.deg(tilt) + TURN + 180) % 360 - 180
            return x + (math.cos(tilt) * ALONG - math.sin(tilt) * down) * now, y + (math.sin(tilt) * ALONG + math.cos(tilt) * down) * now, turn, LENGTH * now
        end
        local grabX, grabY, grabTurn, grabLength = held(flight.Grab, LEVEL)
        local captionWidth = math.clamp(math.floor(radius * 1.5), 170, math.floor(320 * math.max(unit / 1.15, 1)))
        caption.Size = UDim2.fromOffset(captionWidth, math.floor(captionWidth * 0.189))
        local endX, endY = flight.At(flyTime)
        local glint = {}
        for index = 1, 2 do
            glint[index] = create("Frame", { Name = "Glint", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(endX / view.X, endY / view.Y), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Visible = false, ZIndex = 6, Parent = stage }, {
                create("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }),
            })
        end
        local origin = redeem.AbsolutePosition + redeem.AbsoluteSize / 2 - gui.AbsolutePosition
        burst("Button", origin.X, origin.Y, 22, 900 * unit)

        -- Loads the script even if the animation is ever interrupted.
        task.delay(endAt + 1.5, done)

        animator:Run("unlock", function(time)
            -- A click skips the rest, but not the double click on Redeem.
            if time >= 0.7 and not self.SkipIntro then
                self.SkipIntro = done
            end

            -- The window shrinks away after the button has had a moment to show.
            local close = clamp01((time - 0.35) / 0.35)
            pop = math.max(0.01, 1 - close * close * (2.2 * close - 1.2))
            applyScale()
            if close >= 1 and root.Visible then
                root.Visible = false
                animator:Cancel("ambient")
                burst("Window", centre.X, centre.Y, 22, 1000 * unit)
            end

            dim.BackgroundTransparency = 1 - 0.45 * smooth(0.4, 0.8, time) * (1 - smooth(goneAt - 0.1, endAt, time))

            local air = time - enterAt
            local flying = air >= 0 and air < flyTime

            if flying and air >= dropAt and not dropped and fallArt then
                dropped = true
                local fromX, fromY, turn, length = held(dropAt, OVER)
                local x, y = flight.At(dropAt)
                local beforeX, beforeY = flight.At(dropAt - 0.02)
                local fell, problem = pcall(drop, fromX, fromY, (x - beforeX) * 25, (y - beforeY) * 25, unit, turn, length)
                if fell then
                    burst("Drop", fromX, fromY, 6, 420 * unit, 1.8)
                else
                    warn("[FeatherHub] feather failed: " .. tostring(problem))
                end
            end
            if flying then
                local x, y, tilt = flight.At(air)
                local cell, rolling = cellAt(air)
                local carrying
                if air < flight.Grab then
                    if air > flight.Grab - 0.24 then
                        rolling, carrying = true, "f"
                    end
                elseif not dropped then
                    carrying = "feather"
                elseif rolling and cell < 11 then
                    carrying = "f"
                end
                showPigeon(x, y, cell, math.deg(tilt), sizeAt(air), rolling, carrying)
            else
                hidePigeon()
            end
            drawTrail(flight, air, 0, flyTime, 56, unit, sizeAt, rollProgress)

            -- The feather drops out of the closing window, and his feet take it.
            plume.Visible = time >= 0.62 and air < flight.Grab
            if plume.Visible then
                local fall = clamp01((time - 0.62) / (enterAt + flight.Grab - 0.62))
                local length = grabLength * math.max(0.01, easeOutBack(clamp01(fall * 2.2)))
                plume.Size = UDim2.fromScale(length / view.X, length / view.Y)
                plume.Position = UDim2.fromScale((centre.X + (grabX - centre.X) * fall * fall) / view.X, (centre.Y + (grabY - centre.Y) * fall * fall) / view.Y)
                plume.Rotation = grabTurn - 150 * (1 - fall) ^ 2
            end

            local flash = clamp01((time - goneAt + 0.06) / 0.36)
            for index, ray in ipairs(glint) do
                local length = (index == 1 and 150 or 100) * unit * math.sin(math.pi * flash)
                ray.Visible = flash > 0 and flash < 1
                ray.Size = UDim2.fromScale(length / view.X, 3.5 * unit * math.sin(math.pi * flash) / view.Y)
                ray.Rotation = (index - 1) * 90 + 50 * flash
            end

            local showAt = enterAt + flight.Grab + 0.15
            local show = smooth(showAt, showAt + 0.4, time) * (1 - smooth(endAt - 0.3, endAt, time))
            caption.ImageTransparency = 1 - show
            caption.Position = UDim2.fromScale(0.5, 0.5 + 16 * unit * (1 - smooth(showAt, showAt + 0.5, time)) / view.Y)

            if time >= endAt then
                done()
                return true
            end
            return false
        end)
    end

    local function typed()
        return (box.Text:gsub("^%s+", ""):gsub("%s+$", ""))
    end
    local function paintRedeem()
        local ready = typed() ~= "" and not self.Busy
        redeem.Text = self.Busy and "Checking..." or "Redeem"
        redeem.TextColor3 = ready and COLORS.Text or COLORS.Muted
        redeem.BackgroundColor3 = ready and COLORS.Accent or COLORS.Button
    end

    local function succeed(key)
        pcall(function()
            if options.SaveKey ~= false then
                if not isfolder(folder) then
                    makefolder(folder)
                end
                writefile(keyPath, key)
            end
        end)
        redeem.Text = "Unlocked"
        redeem.BackgroundColor3 = COLORS.Good
        redeem.TextColor3 = COLORS.Bottom
        self:SetStatus("Key accepted. Loading...", COLORS.Good)
        local delivered, dropped = false, false
        local function deliver()
            if options.OnSuccess and not delivered then
                delivered = true
                task.spawn(options.OnSuccess, key)
            end
        end
        -- From here on the feather runs OnSuccess, also if the window is gone.
        local function drop(x, y, pushX, pushY, unit, turn, length)
            dropFeather(host, autoDPI, fallArt, x, y, pushX, pushY, unit, turn, length, deliver)
            dropped = true
        end
        local function complete()
            if self.Destroyed then
                return
            end
            self:Destroy()
            if not dropped then
                deliver()
            end
        end
        if animate then
            if self.SkipIntro then
                self.SkipIntro()
            end
            pill.Visible = false
            playUnlock(complete, drop)
        else
            task.delay(0.8, complete)
        end
    end

    function self:Redeem()
        local key = typed()
        if self.Busy or key == "" then
            return
        end
        if skipWait then
            skipWait()
        end
        if type(options.Verify) ~= "function" then
            self:SetStatus("No key check is set up for this script.", COLORS.Bad)
            return
        end
        self.Busy = true
        paintRedeem()
        self:SetStatus("Checking your key...")
        local finished = false
        local function finish(ran, accepted, message)
            if finished or self.Destroyed then
                return
            end
            finished = true
            -- Only a literal true lets the script load.
            if ran and accepted == true then
                succeed(key)
                return
            end
            self.Busy = false
            paintRedeem()
            fieldStroke.Color = COLORS.Bad
            if not ran then
                warn("[FeatherHub] key check failed: " .. tostring(accepted))
                self:SetStatus("Could not check the key. Try again.", COLORS.Bad)
            else
                self:SetStatus(type(message) == "string" and message or "That key is not valid.", COLORS.Bad)
            end
        end
        task.spawn(function()
            finish(pcall(options.Verify, key))
        end)
        task.delay(VERIFY_TIMEOUT, function()
            finish(false, "timed out")
        end)
    end

    redeem = button({ Name = "Redeem", Position = UDim2.fromOffset(0, 212), Size = UDim2.fromOffset(options.GetKeyLink and 276 or 420, 48), BackgroundColor3 = COLORS.Button, BackgroundTransparency = 0, Text = "Redeem", Parent = body }, function()
        self:Redeem()
    end)
    corner(12).Parent = redeem

    local function copyLink(value, what)
        if copyText(value) then
            self:SetStatus(what .. " copied to your clipboard.", COLORS.Good)
        else
            self:SetStatus(what .. ": " .. value)
        end
    end

    if options.GetKeyLink then
        local getKey = button({ Name = "GetKey", Position = UDim2.fromOffset(286, 212), Size = UDim2.fromOffset(134, 48), BackgroundColor3 = COLORS.Accent, BackgroundTransparency = 0, Text = "Get key", Font = Enum.Font.BuilderSansBold, Parent = body }, function()
            copyLink(options.GetKeyLink, "Key link")
        end)
        corner(12).Parent = getKey
    end

    connect(box:GetPropertyChangedSignal("Text"), function()
        fieldStroke.Color = COLORS.Line
        paintRedeem()
    end)
    connect(box.Focused, function()
        fieldStroke.Color = COLORS.Accent
    end)
    connect(box.FocusLost, function(enter)
        fieldStroke.Color = COLORS.Line
        if enter then
            self:Redeem()
        end
    end)

    create("Frame", { Position = UDim2.fromOffset(0, 292), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = COLORS.Line, BorderSizePixel = 0, Parent = body })
    local footer = create("Frame", { Name = "Footer", Position = UDim2.fromOffset(0, 306), Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, Parent = body }, {
        create("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 22), SortOrder = Enum.SortOrder.LayoutOrder }),
    })
    local function link(name, order, iconName, label, color, onClick, parent)
        local object = button({ Name = name, LayoutOrder = order, Size = UDim2.fromOffset(0, 26), AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Text = label, TextColor3 = color, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right, Parent = parent or footer }, onClick)
        create("UIPadding", { PaddingLeft = UDim.new(0, 23), Parent = object })
        icon(iconName, 16, color, { Position = UDim2.new(0, -23, 0.5, -8), Parent = object })
        return object
    end
    if options.DiscordLink then
        link("Discord", 1, "Chat", "Discord", COLORS.Muted, function()
            copyLink(options.DiscordLink, "Discord invite")
        end)
    end
    link("CopyHwid", 2, "Copy", "Copy HWID", COLORS.Muted, function()
        local id = hardwareId()
        if id then
            copyLink(id, "HWID")
        else
            self:SetStatus("Your executor does not give a HWID.", COLORS.Bad)
        end
    end)
    if options.PremiumLink then
        link("Premium", 3, "External", "Premium plans", COLORS.Gold, function()
            copyLink(options.PremiumLink, "Premium link")
        end)
    end

    if options.SupportedGames and #options.SupportedGames > 0 then
        local panel = create("Frame", { Name = "Games", Position = UDim2.fromOffset(0, 70), Size = UDim2.new(1, 0, 1, -82), BackgroundColor3 = COLORS.Field, Visible = false, ZIndex = 10, Active = true, Parent = body }, { corner(12), stroke(COLORS.Line) })
        local list = create("ScrollingFrame", { Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 1, -20), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 10, Parent = panel }, {
            create("UIListLayout", { Padding = UDim.new(0, 4) }),
        })
        for _, name in ipairs(options.SupportedGames) do
            text({ Size = UDim2.new(1, 0, 0, 24), TextSize = 15, Text = tostring(name), ZIndex = 10, Parent = list })
        end
        local top = link("Supported", 1, "Gamepad", "Supported games", COLORS.Soft, function()
            panel.Visible = not panel.Visible
        end, header)
        top.AnchorPoint = Vector2.new(1, 0)
        top.Position = UDim2.fromOffset(344, 7)
    end

    paintRedeem()

    task.spawn(function()
        if not options.GameName then
            local found, info = pcall(function()
                return MarketplaceService:GetProductInfo(game.PlaceId)
            end)
            local name = found and info.Name:gsub("%b[]", ""):gsub("^%s+", ""):gsub("%s+$", "") or ""
            gameName.Text = name ~= "" and name or "This game"
        end
        if not self.Destroyed then
            subtitle.Text = "Paste it below to load " .. gameName.Text .. "."
        end
    end)

    -- A saved key is checked again, never trusted.
    local saved
    pcall(function()
        if options.SaveKey ~= false and isfile(keyPath) then
            saved = readfile(keyPath)
        end
    end)
    if self.Destroyed then
        return self
    end
    local function reveal()
        root.Visible = true
        animator:Run("ambient", ambient)
    end
    if saved and saved ~= "" then
        -- A returning user goes straight to the check, without the intro.
        reveal()
        box.Text = saved
        self:Redeem()
    elseif animate then
        -- The intro waits a moment for its pictures while the screen stays clean.
        local function start()
            if skipWait and not self.Destroyed then
                skipWait = nil
                playIntro()
            end
        end
        skipWait = function()
            skipWait = nil
            reveal()
        end
        task.delay(PRELOAD_TIME, start)
        task.spawn(function()
            local pictures = {}
            for index, name in ipairs({ "Pigeon", "Roll", "Carry", "CarryRoll", "Plume", "PlumeRoll", "LoadFeather", "Feather", "Granted", "WordmarkText", "WordmarkGlint", "WordmarkF" }) do
                pictures[index] = create("ImageLabel", { Image = image(name) })
            end
            pcall(function()
                ContentProvider:PreloadAsync(pictures)
            end)
            start()
        end)
    else
        reveal()
    end

    if animate and options.Handoff ~= false and options.OnSuccess then
        local art = {}
        for name in pairs(LANDING_ART) do
            task.spawn(function()
                local picture = image(name, os.clock() + LANDING_TIMEOUT)
                if picture ~= "" and not self.Destroyed then
                    -- Loaded but unseen, so it shows the moment the feather drops.
                    create("ImageLabel", { Name = "FallArt", Size = UDim2.fromOffset(1, 1), BackgroundTransparency = 1, Image = picture, ImageTransparency = 0.995, Parent = gui })
                    art[name] = picture
                    if art.Fall1 and art.Fall2 and art.Loader then
                        fallArt = art
                    end
                end
            end)
        end
    end

    return self
end

function KeyUI:Destroy()
    if self.Destroyed then
        return
    end
    self.Destroyed = true
    for _, connection in ipairs(self.Connections) do
        connection:Disconnect()
    end
    table.clear(self.Connections)
    if self.Animator then
        self.Animator:Stop()
    end
    if self.Gui then
        self.Gui:Destroy()
    end
    local env = getgenv and getgenv() or _G
    if env.FeatherKeyUI == self then
        env.FeatherKeyUI = nil
    end
end

return KeyUI
