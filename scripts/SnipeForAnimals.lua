if game.PlaceId ~= 134649509355224 then return warn("[Feather Hub] wrong game: " .. tostring(game.PlaceId)) end
local env = getgenv()
for _, name in ipairs({ "FeatherHubSnipe", "FeatherSnipe", "VoidHubSnipe" }) do
if env[name] then pcall(env[name].Unload) end
end
local Hub = { Alive = true, Conns = {}, Counts = {}, Notes = {}, Started = os.clock(), Caught = {}, Skip = {} }
env.FeatherHubSnipe = Hub
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
local Teleport = game:GetService("TeleportService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")
local VirtualUser = game:GetService("VirtualUser")
local Input = game:GetService("UserInputService")
local Player = Players.LocalPlayer
local PlayerGui = Player:WaitForChild("PlayerGui")
local Config = {
Speed = 120,            -- studs per second when gliding between places
LineX = 38,             -- the server accepts shots from x -45 and refuses them at -50
LineZ = 15,             -- measured 2026-12-30: z 14 to 24 accepted, z 11 refused ("Line")
LineY = 3.6,
LineReach = 2,          -- how far from the spot the character may drift before it goes back
LockSlack = 0.08,       -- extra wait after the catch lock, shots at this point were accepted
WaitBackoff = 0.35,     -- after the server answers Wait
ReplyTimeout = 1.2,
ShotGap = 0.32,         -- the game limits shots to one per 0.3 s
TrainSettle = 2.4,      -- the first training tick comes this long after entering
ArriveSettle = 0.6,     -- the server needs this long to see the character at the line
LeaveEarly = 0.7,       -- leaving the training spot takes this long on top of the way
TapSlack = 0.1,
CameraStill = 3,        -- a held camera that has not moved for this long outside training is stuck
SellGap = 0.15,
ShopSpot = Vector3.new(-70, 4, 8),  -- guns are sold within 20 studs of the shop pad
}
local getRights = getthreadidentity or getidentity or (syn and syn.get_thread_identity)
local Rights = getRights and getRights()
local Remotes = Storage:WaitForChild("Remotes")
local Shared = Storage:WaitForChild("Shared")
local function module(name) return require(Shared:WaitForChild(name)) end
local ScopeReach, Eggs, Herd, AfkStation = module("ScopeReach"), module("Eggs"), module("Herd"), module("AfkStation")
local AnimalIndex, GunShop, Farm, Clock = module("AnimalIndex"), module("GunShop"), module("Farm"), module("Clock")
local Luck, PetInfo, GameConfig = module("Luck"), module("Pets"), module("Config")
-- Event modules are missing from servers where the event is not running (PlaceVersion 1181 has none of them).
local ChristmasPass = Shared:FindFirstChild("ChristmasPass") and module("ChristmasPass")
or { open = function() return false end, tier = function() return 0 end, TierXP = 1, Tiers = 0, Shop = {} }
local AdminBoosts, Weather = module("AdminBoosts"), module("Weather")
local HatchEggs, Quests = module("HatchEggs"), module("Quests")
local setRights = setthreadidentity or setidentity or (syn and syn.set_thread_identity)
local function regain() if setRights then pcall(setRights, Rights or 8) end end
local Window, LogBox
local Pressed = setmetatable({}, { __mode = "k" })
local BadWords = { "error", "refused", "failed", "could not", "cannot", "not ", "no ", "costs", "needs", "nothing", "stopped", "pick a", "already" }
local GoodWords = { "bought", "sold", "got ", "sent", "saved", "opened", "done", "used", "placed", "equipped", "redeemed", "claimed", "upgraded", "caught" }
local function toneOf(text)
local lower = " " .. text:lower()
for _, word in ipairs(BadWords) do if lower:find("%f[%a]" .. word) then return "Warning" end end
for _, word in ipairs(GoodWords) do if lower:find("%f[%a]" .. word) then return "Success" end end
return nil
end
local function note(text, popup)
regain()
text = tostring(text)
table.insert(Hub.Notes, text)
if #Hub.Notes > 40 then table.remove(Hub.Notes, 1) end
local tone = toneOf(text)
if LogBox then pcall(function() LogBox:Push((text:gsub("[<>&]", { ["<"] = "&lt;", [">"] = "&gt;", ["&"] = "&amp;" })), tone) end) end
local title = Pressed[coroutine.running()]
local popups = Window and Window.Flags.PopUps
if Window and (title or (popup and popups and popups.Value ~= false)) then
pcall(function() Window:Notify({ Title = title or popup, Content = text, Type = tone, Duration = 4 }) end)
end
end
local function count(name, n) Hub.Counts[name] = (Hub.Counts[name] or 0) + (n or 1) end
local function fire(name, ...)
local remote = Remotes:FindFirstChild(name)
if not remote then return false end
remote:FireServer(...)
return true
end
local function ask(name, ...)
local remote = Remotes:FindFirstChild(name)
if not remote then return nil end
local result = table.pack(pcall(remote.InvokeServer, remote, ...))
if not result[1] then return nil, tostring(result[2]) end
return table.unpack(result, 2, result.n)
end
local function flag(name)
local element = Window and Window.Flags[name]
if not element then return nil end
if element.Value ~= nil then return element.Value end
local ok, value = pcall(element.Get, element)
if ok then return value end
return nil
end
local function choice(name)
local value = flag(name)
if type(value) == "table" then return value[1] end
return value
end
local function chosen(name)
local value, set = flag(name), {}
if type(value) == "table" then
for _, item in ipairs(value) do set[item] = true end
elseif value ~= nil then
set[value] = true
end
return set
end
local function switchOff(name)
local element = Window.Flags[name]
if element then pcall(function() element:Set(false) end) end
end
local function comma(n) return (tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")) end
local Units = { "K", "M", "B", "T", "Qa", "Qi", "Sx" }
local function short(n)
n = tonumber(n) or 0
local unit = 0
while n >= 1000 and unit < #Units do n, unit = n / 1000, unit + 1 end
if unit == 0 then return tostring(math.floor(n)) end
return (string.format("%.2f", math.floor(n * 100) / 100):gsub("%.?0+$", "")) .. Units[unit]
end
local function attr(name) return Player:GetAttribute(name) end
local function body()
local character = Player.Character
local root = character and character:FindFirstChild("HumanoidRootPart")
local human = character and character:FindFirstChildOfClass("Humanoid")
if root and human and human.Health > 0 then return character, root, human end
return nil
end
local Tiers, TierRank = {}, {}
for index, name in ipairs(Eggs.TierOrder) do Tiers[index], TierRank[name] = name, index end
local function money() return tonumber(attr("Money")) or 0 end
local income
local NumberUnits = { k = 1e3, m = 1e6, b = 1e9, t = 1e12, qa = 1e15, qi = 1e18 }
local function number(text)
local digits, unit = tostring(text or ""):gsub("[,%s$]", ""):lower():match("^(%d*%.?%d+)(%a*)$")
if not digits then return 0 end
return tonumber(digits) * (NumberUnits[unit] or 1)
end
local TierColors = {}
local function tierColor(tier)
if not TierColors[tier] then
local ran, colors = pcall(Eggs.rarityColours, tier)
TierColors[tier] = ran and type(colors) == "table" and typeof(colors[1]) == "Color3" and colors[1] or Color3.fromRGB(230, 235, 245)
end
return TierColors[tier]
end
local animalNames, AnimalId = {}, {}
for _, stage in ipairs(AnimalIndex.stages()) do
for _, animal in ipairs(stage.Animals) do
local ran, label = pcall(Eggs.shown, animal.name)
label = ran and tostring(label) or animal.name
if not AnimalId[label] then animalNames[#animalNames + 1] = label end
AnimalId[label] = AnimalId[label] or {}
table.insert(AnimalId[label], animal.name)
end
end
table.sort(animalNames)
local function idsOf(labels)
local set = {}
for label in pairs(labels) do
for _, id in ipairs(AnimalId[label] or { label }) do set[id] = true end
end
return set
end
local mutationNames = {}
for name in pairs(PetInfo.Mutations) do mutationNames[#mutationNames + 1] = name end
table.sort(mutationNames, function(a, b) return PetInfo.Mutations[a] == PetInfo.Mutations[b] and a < b or PetInfo.Mutations[a] < PetInfo.Mutations[b] end)
local requestFn = request or http_request or (syn and syn.request)
local function webhook(title, lines, ping)
local url = tostring(flag("HookUrl") or ""):gsub("%s", "")
if not (url:match("^https://discord%.com/api/webhooks/%d+/[%w_%-]+$") or url:match("^https://discordapp%.com/api/webhooks/%d+/[%w_%-]+$")) then
return false, "no webhook link"
end
if not requestFn then return false, "no request function" end
local ran, reply = pcall(requestFn, {
Url = url, Method = "POST", Headers = { ["Content-Type"] = "application/json" },
Body = Http:JSONEncode({ content = ping and "@everyone" or nil, embeds = { { title = title, description = table.concat(lines, "\n") } } }),
})
local status = ran and type(reply) == "table" and reply.StatusCode
if status == 200 or status == 204 then return true end
return false, tostring(status or reply)
end
local function playTime()
local seconds = math.floor(os.clock() - Hub.Started)
return string.format("%dh %02dm", seconds // 3600, seconds % 3600 // 60)
end
local function report()
local lines = {
"Cash " .. short(money()) .. " | Income " .. short(income()) .. "/s",
"Catches " .. (Hub.Counts.Catches or 0) .. " | Sold " .. (Hub.Counts.Sold or 0),
"Time " .. playTime(),
}
for _, tier in ipairs(Tiers) do
if Hub.Caught[tier] then lines[#lines + 1] = tier .. ": " .. Hub.Caught[tier] end
end
return webhook("Snipe For Animals", lines)
end
local function serverHop()
if not requestFn then return note("Server hop: no request function") end
local ran, reply = pcall(requestFn, { Url = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?limit=100", Method = "GET" })
if not ran or reply.StatusCode ~= 200 then return note("Server hop: list failed") end
local good, list = pcall(Http.JSONDecode, Http, reply.Body)
if not good or type(list.data) ~= "table" then return note("Server hop: bad list") end
local open = {}
for _, server in ipairs(list.data) do
if server.id ~= game.JobId and (server.playing or 0) < (server.maxPlayers or 0) then open[#open + 1] = server.id end
end
if #open == 0 then return note("Server hop: no open server") end
Teleport:TeleportToPlaceInstance(game.PlaceId, open[math.random(#open)], Player)
end
local training, leaveTraining
local function withBody(owner, action)
if Hub.Body and Pressed[coroutine.running()] then note("Busy with: " .. tostring(Hub.Body) .. ", not started") end
if Hub.Body or not Hub.Alive then return false end
Hub.Body = owner
local started = os.clock()
while Hub.Farming and os.clock() - started < 6 do task.wait() end
if training() then leaveTraining() end
local ran, result = pcall(action)
Hub.Body = nil
if not ran then
note(owner .. ": " .. tostring(result))
return false
end
return result
end
local function glide(target, speed)
local _, root = body()
if not root then return false end
local from, started = root.Position, os.clock()
local duration = (target - from).Magnitude / (speed or Config.Speed)
while Hub.Alive do
if not root.Parent then return false end
local alpha = duration > 0 and math.min((os.clock() - started) / duration, 1) or 1
root.CFrame = CFrame.new(from:Lerp(target, alpha)) * root.CFrame.Rotation
root.AssemblyLinearVelocity = Vector3.zero
if alpha >= 1 then return true end
RunService.Heartbeat:Wait()
end
return false
end
local function station() local all = workspace:FindFirstChild("AfkStations") return all and all:FindFirstChild(tostring(Player.UserId)) end
local function homeSpot()
local mine = station()
local zone = mine and mine:FindFirstChild("Zone", true)
return zone and zone:GetPivot().Position or nil
end
local function adminSpot()
local mine = AfkStation.Admin
if not mine or not workspace:FindFirstChild("AdminAfkStation") or os.clock() < (Hub.AdminSeatAt or 0) then return nil end
local ran, boost = pcall(AdminBoosts.get, mine.Kind)
return ran and boost and mine.Centre + Vector3.new(0, 0, mine.SeatRadius - 2) or nil
end
local function trainSpot() return adminSpot() or homeSpot() end
function training() return attr("AfkTraining") == true end
function leaveTraining()
if not training() then return true end
fire("AfkLeave")
local started = os.clock()
while training() and os.clock() - started < 2 do task.wait() end
local _, root = body()
while root and root.Anchored and os.clock() - started < 2 do task.wait() end
return not training()
end
local function enterTraining()
if training() then return true end
local admin = adminSpot()
local spot = admin or homeSpot()
local _, root = body()
if not spot or not root then return false end
if ((root.Position - spot) * Vector3.new(1, 0, 1)).Magnitude < 9 then
glide(Vector3.new(spot.X, root.Position.Y, spot.Z + 16))
task.wait(0.4)
end
glide(Vector3.new(spot.X, root.Position.Y, spot.Z))
local started = os.clock()
while Hub.Alive and not training() and os.clock() - started < 2 do task.wait() end
if admin and not training() then Hub.AdminSeatAt = os.clock() + 20 end -- full, so the own one for a while
return training()
end
local stillAt, stillSince, Takeover
local function cameraStep()
local camera = workspace.CurrentCamera
if not camera or camera.CameraType ~= Enum.CameraType.Scriptable or training() or attr("SleighRunPhase") ~= nil or attr("GunGame") == true then stillAt = nil return end
if not stillAt or camera.CFrame ~= stillAt then stillAt, stillSince = camera.CFrame, os.clock() return end
if os.clock() - stillSince < Config.CameraStill then return end
if Takeover == nil then
local ran, found = pcall(function() return require(Player.PlayerScripts.Client.Takeover) end)
Takeover = ran and type(found) == "table" and found or false
end
if Takeover and Takeover.inCutscene then
local ran, busy = pcall(Takeover.inCutscene)
if ran and busy then return end
end
if Takeover and Takeover.camera then
pcall(function()
if type(debug.getupvalue(Takeover.camera, 1)) == "number" then debug.setupvalue(Takeover.camera, 1, 0) end
end)
end
local _, _, human = body()
camera.CameraType = Enum.CameraType.Custom
if human then camera.CameraSubject = human end
stillAt = nil
count("Camera Freed")
regain()
end
local tapped, taps, pressed = nil, 0, nil
local function boostFrame()
if not training() then return end
if firesignal then
local gui = PlayerGui:FindFirstChild("AfkStation")
local tap = gui and gui.Enabled and gui:FindFirstChild("Tap")
local button = tap and tap ~= pressed and (tap:IsA("GuiButton") and tap or tap:FindFirstChildWhichIsA("GuiButton", true))
if button then
pressed = tap
firesignal(button.Activated)
count("Boosts")
end
return
end
local private = PlayerGui:FindFirstChild("Private")
local at = private and private:GetAttribute("AfkTapAt")
if type(at) ~= "number" or at == tapped or Clock.now() < at + Config.TapSlack then return end
tapped, taps = at, taps + 1
fire("AfkBoost", tostring(taps))
count("Boosts")
end
local function cashOf(name, mutation)
local ran, base = pcall(Eggs.petCash, name)
if not ran or type(base) ~= "number" then return 0 end
return base * (mutation and tonumber(PetInfo.Mutations[mutation]) or 1)
end
local TierCache, ShownCache = {}, {}
local function tierOf(name)
if TierCache[name] == nil then
local ran, tier = pcall(Eggs.tierOf, name)
TierCache[name] = ran and tier or "Common"
end
return TierCache[name]
end
local function shown(name)
if ShownCache[name] == nil then
local ran, text = pcall(Eggs.shown, name)
ShownCache[name] = ran and tostring(text) or name
end
return ShownCache[name]
end
local function indexed()
local raw, set = attr("UnlockedAnimals"), {}
if raw ~= Hub.IndexRaw then
for name in tostring(raw or ""):gmatch("[^,]+") do set[name] = true end
Hub.IndexRaw, Hub.Indexed = raw, set
end
return Hub.Indexed or set
end
local function passData()
local raw = attr("ChristmasPass")
if raw ~= Hub.PassRaw then
local ran, data = pcall(Http.JSONDecode, Http, raw or "")
Hub.PassRaw, Hub.Pass = raw, ran and type(data) == "table" and data or nil
end
return Hub.Pass
end
local StageNumber = {}
for _, stage in ipairs(workspace:WaitForChild("Stages"):GetChildren()) do
local name, number = stage:GetAttribute("StageName"), tonumber(stage.Name:match("%d+"))
if name and number then StageNumber[name] = number end
end
local StageOf = {}
local function stageOf(name)
if StageOf[name] == nil then
local ran, info = pcall(Eggs.info, name)
StageOf[name] = ran and type(info) == "table" and info.stage or "?"
end
return StageOf[name]
end
function Hub.dailyData()
local raw = attr(Quests.Attribute or "DailyQuests")
if raw ~= Hub.DailyRaw then
local ran, data = pcall(Http.JSONDecode, Http, raw or "")
Hub.DailyRaw, Hub.Daily = raw, ran and type(data) == "table" and data or nil
end
return Hub.Daily or {}
end
function Hub.dailyReady()
local data, done = Hub.dailyData(), 0
for _, quest in ipairs(data.Slots or {}) do if (quest.Got or 0) >= (quest.Goal or 1) then done = done + 1 end end
return done - (data.Claimed or 0), done, #(data.Slots or {})
end
local function openQuests()
local data, list = passData() or {}, {}
for _, slots in ipairs({ data.Slots or {}, data.Daily and data.Daily.Slots or {}, Hub.dailyData().Slots or {} }) do
for _, quest in ipairs(slots) do
if type(quest) == "table" and not quest.Claimed and (quest.Got or 0) < (quest.Goal or 1) then list[#list + 1] = quest end
end
end
return list
end
local PickyQuests = { Target = true, Kinds = true, Tier = true }
local function forQuest(animal, quests)
for _, quest in ipairs(quests) do
if PickyQuests[quest.Id] then
local stage = stageOf(animal.name)
local ran, amount = pcall(Quests.counts, quest, { animal = animal.name, mutation = animal.mutation, scale = 1, stage = stage, stageNumber = StageNumber[stage], stageNumbers = StageNumber })
if ran and (amount or 0) > 0 then return true end
end
end
return false
end
local function road()
local list, view = {}, workspace:FindFirstChild("HerdView")
for _, model in ipairs(view and view:GetChildren() or {}) do
local id = model:GetAttribute("HerdId")
if id and model:IsA("Model") then
local mutation = model:GetAttribute("Mutation")
if mutation == "" then mutation = nil end
list[#list + 1] = { id = id, model = model, name = model.Name, mutation = mutation, at = model:GetPivot().Position,
tier = tierOf(model.Name), cash = cashOf(model.Name, mutation) }
end
end
return list
end
local function wanted(animal, rules)
if rules.blacklist[animal.name] then return false end
if forQuest(animal, rules.quests) then return true end
if next(rules.tiers) and not rules.tiers[animal.tier] then return false end
if rules.mutated and not animal.mutation then return false end
return animal.cash >= rules.least
end
local function rulesNow()
return {
blacklist = idsOf(chosen("Blacklist")), tiers = chosen("OnlyTiers"), mutated = flag("OnlyMutated") == true, least = number(flag("MinIncome")),
quests = flag("QuestFirst") and openQuests() or {}, order = choice("Priority") or "Highest Income", newFirst = flag("NewFirst") == true, mutatedFirst = flag("MutatedFirst") == true and not Hub.Hurry, -- the boost mutates them all
}
end
local function scoreOf(animal, rules, known, from)
local score = animal.cash
if rules.order == "Rarest" then score = (TierRank[animal.tier] or 0) * 1e15 + animal.cash
elseif rules.order == "Nearest" then score = -(animal.at - from).Magnitude
elseif rules.order == "Farthest" then score = (animal.at - from).Magnitude end
if (rules.order == "Missing Index" or rules.newFirst) and not known[animal.name] then score = score + 1e18 end
if rules.mutatedFirst and animal.mutation then score = score + 1e17 end
if forQuest(animal, rules.quests) then score = score + 1e19 end
return score
end
local function nextTarget()
local _, root = body()
if not root then return nil end
local rules, known, best, top = rulesNow(), indexed(), nil, nil
local margin = flag("SafeRange") or 0
for _, animal in ipairs(road()) do
local skip = Hub.Skip[animal.id]
if not (skip and os.clock() < skip) and wanted(animal, rules) then
local ran, can = pcall(ScopeReach.canShoot, Player, animal.at.Z + margin)
if ran and can then
local score = scoreOf(animal, rules, known, root.Position)
if not top or score > top then best, top = animal, score end
end
end
end
return best
end
local function quickTarget()
if os.clock() - (Hub.PickAt or 0) > 0.2 then Hub.Pick, Hub.PickAt = nextTarget(), os.clock() end
return Hub.Pick
end
Hub.ReadyAt = 0
local shotNumber = 0
local function shotSpot()
local spot = homeSpot()
return Vector3.new(math.clamp(spot and spot.X or 0, -Config.LineX, Config.LineX), Config.LineY, Config.LineZ)
end
local function atLine()
local _, root = body()
if not root then return false end
local offset = root.Position - shotSpot()
return Vector2.new(offset.X, offset.Z).Magnitude < Config.LineReach
end
local SizeNames = { "Big", "Large", "Huge", "Massive", "Gigantic", "Colossal", "Titanic" }
local SizeScale = { Big = 2, Large = 3, Huge = 5, Massive = 10, Gigantic = 20, Colossal = 30, Titanic = 40 }
local function sizeWord(scale)
local ran, word = pcall(Luck.sizeName, tonumber(scale) or 1)
return ran and word or nil
end
local function catchAlert(catch)
if not flag("HookCatch") then return end
local size = SizeScale[choice("HookSize")]
if (TierRank[catch.tier] or 0) < (TierRank[choice("HookRarity")] or 99) and not (catch.mutation and flag("HookMutation")) and not (size and (tonumber(catch.scale) or 1) >= size) then return end
task.spawn(webhook, "Caught " .. shown(catch.name), { "Rarity: " .. catch.tier, "Mutation: " .. (catch.mutation or "None"), "Size: " .. (sizeWord(catch.scale) or "Normal"), "Income: " .. short(catch.cash) .. "/s" }, flag("HookPing") == true)
end
local function shoot(animal)
local lucky = chosen("LuckyTiers")[animal.tier] == true and flag("LuckyUse") == true and (attr("LuckySnipes") or 0) > 0
shotNumber = shotNumber + 1
Hub.Shot = { id = animal.id, name = animal.name, at = os.clock(), lucky = lucky }
fire("HerdShoot", animal.id, lucky, tostring(shotNumber))
count("Shots")
end
local function onKill(id, userId, name, scale, mutation, mystery, petId, faces, snipe, seen)
Hub.Skip[id] = os.clock() + 30
if userId ~= Player.UserId then return end
if Hub.Shot and Hub.Shot.id == id then Hub.Shot = nil end
local ran, lock = pcall(Herd.killLockFor, seen, type(faces) == "table" and #faces or 0, snipe, scale, mutation, false)
if not ran or type(lock) ~= "number" then lock = 12 end
Hub.ReadyAt = os.clock() + math.clamp(lock, 0, 15) - math.min(Player:GetNetworkPing(), 0.5) + Config.LockSlack
Hub.Lock = lock
if mutation == "" then mutation = nil end
local tier = tierOf(name)
count("Catches")
Hub.Caught[tier] = (Hub.Caught[tier] or 0) + 1
Hub.LastCatch = { name = name, tier = tier, mutation = mutation, scale = scale, cash = cashOf(name, mutation), at = os.clock() }
Hub.PetsDirty = true
note("Caught " .. (mutation and mutation .. " " or "") .. shown(name) .. " (" .. tier .. ")")
catchAlert(Hub.LastCatch)
if Hub.StopLeft then
Hub.StopLeft = Hub.StopLeft - 1
if Hub.StopLeft <= 0 then
Hub.StopLeft = nil
switchOff("AutoSnipe")
note("Stopped, all catches done", "Auto Snipe")
end
end
end
local function onRefused(id, reason)
if not (Hub.Shot and Hub.Shot.id == id) then return end
Hub.Shot = nil
count("Refused " .. tostring(reason))
if reason == "Wait" then
Hub.ReadyAt = os.clock() + Config.WaitBackoff
elseif reason == "Line" then
Hub.OffLine = os.clock() - (Hub.LineAt or 0) < 3
Hub.LineAt = os.clock()
Hub.ReadyAt = os.clock() + 0.3
else
Hub.Skip[id] = os.clock() + (reason == "Gone" and 30 or 5)
Hub.ReadyAt = os.clock() + Config.ShotGap
end
end
local function adminTime()
if flag("AdminFirst") == false or not flag("AutoSnipe") then return false end
for _, kind in ipairs({ "Luck", "Mystery", "Rare", "Size", "Mutation", "Training", "AfkStation" }) do
local ran, boost = pcall(AdminBoosts.get, kind)
if ran and boost then return true end
end
return false
end
function Hub.catchBuff()
for _, kind in ipairs({ "Luck", "Mystery", "Rare", "Size", "Mutation" }) do
local ran, boost = pcall(AdminBoosts.get, kind)
if ran and boost then return true end
end
local ran, now = pcall(Clock.now)
for _, name in ipairs({ "LuckBoostUntil", "GiftLuck100Until", "GiftMystery2Until", "GiftMystery5Until", "GiftGoldUntil", "GiftHugeUntil", "GiftRainbowUntil" }) do
if ran and (tonumber(attr(name)) or 0) > now + 1 then return true end
end
return false
end
local function farmStep()
if Hub.Body then return end
local _, root, human = body()
if not root or human.Sit then return end
local snipe, train = flag("AutoSnipe") == true, flag("AutoTrain") == true
local hurry = adminTime()
if snipe and train and flag("BuffFarm") ~= false and Hub.catchBuff() then
train = false
if training() then leaveTraining() return end
end
Hub.Hurry, Hub.AtAdmin = hurry, hurry and train and adminSpot() ~= nil
if not snipe and not train then return end
local now, spot = os.clock(), shotSpot()
if not snipe then
if not training() then enterTraining() end
return
end
if Hub.Shot then
if now - Hub.Shot.at < Config.ReplyTimeout then return end
Hub.Skip[Hub.Shot.id] = now + 10
Hub.Shot = nil
count("No Reply")
end
local travelTime = (root.Position - spot).Magnitude / Config.Speed + 0.25
local left = Hub.ReadyAt - now
local target = quickTarget()
if training() then
Hub.TrainSince = Hub.TrainSince or now
if Hub.AtAdmin then return end
if not hurry and now - Hub.TrainSince < (flag("TrainStay") or 30) then return end
if (target and left <= travelTime + Config.LeaveEarly) or (choice("TrainWhen") == "When No Target" and target) then
leaveTraining()
glide(spot)
Hub.ArrivedAt = os.clock()
end
return
end
Hub.TrainSince = nil
if Hub.AtAdmin and not Hub.Shot then
enterTraining()
return
end
if train then
local gap = Config.TrainSettle + travelTime * 2 + Config.LeaveEarly + Config.ArriveSettle
if (choice("TrainWhen") ~= "When No Target" and left > gap) or (not target and now - (Hub.SeenTarget or 0) > 2) then
enterTraining()
return
end
end
if target then Hub.SeenTarget = now end
if not atLine() or Hub.OffLine then
Hub.OffLine = nil
glide(spot)
Hub.ArrivedAt = os.clock()
return
end
if target and left <= 0 and now - (Hub.ArrivedAt or 0) >= Config.ArriveSettle then
target = nextTarget()
if target then shoot(target) end
end
end
local function pets() return Hub.Bag and Hub.Bag.Pets or {} end
local function syncBag() fire("EggAction", "Sync") end
local function sizeOf(pet) return tonumber(pet.Scale) or 1 end
local function mutationOf(pet) return pet.Mutation ~= "" and pet.Mutation or nil end
function income()
local total = 0
for _, pet in ipairs(pets()) do if pet.Equipped then total = total + (tonumber(pet.Cash) or 0) end end
return total
end
local function sellable()
local tiers, never, mutations = chosen("KeepTiers"), idsOf(chosen("NeverSell")), chosen("KeepMutations")
local size, copies, cash = SizeScale[choice("KeepSize")] or math.huge, flag("KeepCopies") or 0, number(flag("KeepIncome"))
local keepMutated, always = flag("KeepMutated") ~= false, chosen("SellTiers")
local order, kept, list = {}, {}, {}
for _, pet in ipairs(pets()) do order[#order + 1] = pet end
table.sort(order, function(a, b) return (tonumber(a.Cash) or 0) > (tonumber(b.Cash) or 0) end)
for _, pet in ipairs(order) do
kept[pet.Animal] = (kept[pet.Animal] or 0) + 1
local tier, mutation = tierOf(pet.Animal), mutationOf(pet)
local low = always[tier] and not (pet.Equipped or pet.Favorite or never[pet.Animal] or sizeOf(pet) >= size)
local keep = not low and (pet.Equipped or pet.Favorite or tiers[tier] or never[pet.Animal] or (mutation and (keepMutated or mutations[mutation]))
or sizeOf(pet) >= size or kept[pet.Animal] <= copies or (cash > 0 and (tonumber(pet.Cash) or 0) >= cash))
if not keep then list[#list + 1] = pet end
end
return list
end
local function sellNow()
if not Hub.Bag then syncBag() task.wait(1) end
local list, sent, worth = sellable(), 0, 0
for _, pet in ipairs(list) do
if not Hub.Alive then break end
fire("EggAction", "Sell", pet.Id)
sent, worth = sent + 1, worth + (tonumber(pet.Sell) or 0)
task.wait(Config.SellGap)
end
if sent > 0 then
task.wait(0.8)
syncBag()
count("Sold", sent)
note("Sold " .. sent .. " animals for " .. short(worth))
end
return sent
end
local function sellStep()
if #pets() >= (flag("SellAt") or 50) or os.clock() - (Hub.SoldAt or Hub.Started) >= (flag("SellMinutes") or 5) * 60 then
Hub.SoldAt = os.clock()
sellNow()
end
end
local function equipBest(force)
if not force and not Hub.PetsDirty then return end
Hub.PetsDirty = nil
local before = income()
fire("EggAction", "EquipBest")
task.wait(1)
syncBag()
task.wait(0.8)
if force or income() > before then note("Equipped best, " .. short(income()) .. "/s") end
end
local Guns = {}
for _, gun in pairs(GunShop.ById) do Guns[#Guns + 1] = gun end
table.sort(Guns, function(a, b) return a.Order < b.Order end)
local function ownsGun(id) return GunShop.owned(Player)[id] == true end
local function gunRank(id) return GunShop.ById[id] and GunShop.ById[id].Order or 0 end
local function atShop(action)
return withBody("Gun Shop", function()
glide(Config.ShopSpot)
task.wait(0.4)
return action()
end)
end
local function gunId() return attr("GunId") end
local function buyGun(gun)
atShop(function()
fire("GunShopBuy", gun.Id)
local started = os.clock()
repeat task.wait(0.1) until ownsGun(gun.Id) or os.clock() - started > 3
if ownsGun(gun.Id) and gunId() ~= gun.Id then fire("GunShopEquip", gun.Id) task.wait(0.5) end
end)
if ownsGun(gun.Id) then count("Upgrades") note("Bought " .. gun.Name .. " for " .. short(gun.Price), "Upgrades") else Hub.BuyAt = os.clock() + 30 note(gun.Name .. " refused, trying again in 30 s") end
end
local function upgrade(name, remote, level, ...)
local args, before = table.pack(...), attr(level)
fire(remote, table.unpack(args, 1, args.n))
local started = os.clock()
repeat task.wait(0.1) until attr(level) ~= before or os.clock() - started > 3
if attr(level) ~= before then
count("Upgrades")
note("Upgraded " .. name .. " to level " .. tostring(attr(level)), "Upgrades")
return true
end
note(name .. " upgrade refused")
return false
end
local function nextGun()
local top = gunRank(gunId())
for _, gun in ipairs(Guns) do
if gun.Order > top and not ownsGun(gun.Id) and type(gun.Price) == "number" and GunShop.onSale(gun) then return gun end
end
return nil
end
local function offers()
local list = {}
local gun = nextGun()
if gun then list.Gun = { price = gun.Price, name = gun.Name, buy = function() buyGun(gun) end } end
local level = attr("AfkTargetLevel") or 1
local target = level < AfkStation.top() and AfkStation.Levels[level + 1]
if target then list.Target = { price = target.Price, name = "Target " .. level + 1, buy = function() return upgrade("AFK target", "AfkUpgrade", "AfkTargetLevel", level + 1) end } end
local pen = attr("FarmLevel") or 1
if Farm.Prices[pen + 1] then list.Pen = { price = Farm.Prices[pen + 1], name = "Pen " .. pen + 1, buy = function() return upgrade("Pen", "FarmUpgrade", "FarmLevel") end } end
return list
end
local UpgradeOrders = { ["Cheapest First"] = {}, ["Gun First"] = { "Gun", "Target", "Pen" }, ["Target First"] = { "Target", "Gun", "Pen" }, ["Pen First"] = { "Pen", "Gun", "Target" } }
local function upgradeStep()
local list, on = offers(), { Gun = flag("AutoGun"), Target = flag("AutoTarget"), Pen = flag("AutoPen") }
local pick
for _, kind in ipairs(UpgradeOrders[choice("UpgradeOrder")] or {}) do
if on[kind] and list[kind] then pick = list[kind] break end
end
if not pick then
for kind, offer in pairs(list) do if on[kind] and (not pick or offer.price < pick.price) then pick = offer end end
end
Hub.Saving = pick
if pick and os.clock() >= (Hub.BuyAt or 0) and money() - pick.price >= number(flag("Reserve")) then
pick.buy()
end
end
local function equipBestGun()
local best, top = nil, gunRank(gunId())
for _, gun in ipairs(Guns) do if ownsGun(gun.Id) and gun.Order > top then best, top = gun, gun.Order end end
if not best then return note("Best gun is already equipped") end
atShop(function() fire("GunShopEquip", best.Id) task.wait(0.8) end)
note(gunId() == best.Id and "Equipped " .. best.Name or best.Name .. " refused")
end
local function claimEvent()
if attr("EventClaimed") == GameConfig.eventId() then return false end
local got = ask("EventClaim")
if got == true then count("Claims") note("Claimed the free event boost", "Rewards") end
return got == true
end
local function claimTrails()
local ran, stages = pcall(AnimalIndex.claimable, Player)
local done = 0
for stage in pairs(ran and stages or {}) do
fire("ClaimTrail", stage)
task.wait(1)
if AnimalIndex.claimed(Player)[stage] then
done = done + 1
count("Claims")
note("Claimed the " .. tostring(AnimalIndex.Trails[stage]), "Rewards")
end
end
return done
end
local function trailRows()
local claimed, known, rows = AnimalIndex.claimed(Player), indexed(), {}
for _, stage in ipairs(AnimalIndex.stages()) do
if AnimalIndex.Trails[stage.Name] then
local have = 0
for _, animal in ipairs(stage.Animals) do if known[animal.name] then have = have + 1 end end
local reward = AnimalIndex.reward(stage)
rows[#rows + 1] = { stage = stage.Name, have = have, full = #stage.Animals, claimed = claimed[stage.Name] == true, percent = reward.Percent, stat = reward.Stat }
end
end
return rows
end
local function equipTrail()
local best
for _, row in ipairs(trailRows()) do if row.claimed and (not best or row.percent > best.percent) then best = row end end
if not best then return note("No trail claimed yet") end
if attr("EquippedTrail") == best.stage then return end
fire("EquipTrail", best.stage)
task.wait(1)
note(attr("EquippedTrail") == best.stage and "Equipped the " .. AnimalIndex.Trails[best.stage] or "Trail refused")
end
local function claimPass(tiers, quests)
local data = passData()
if not data or not ChristmasPass.open(Clock.now()) then return 0 end
local done = 0
if quests then
for kind, slots in pairs({ Quest = data.Slots or {}, Daily = data.Daily and data.Daily.Slots or {} }) do
for slot, quest in ipairs(slots) do
if type(quest) == "table" and not quest.Claimed and (quest.Got or 0) >= (quest.Goal or 1) then
fire("ChristmasPass", kind, slot)
done = done + 1
task.wait(0.8)
end
end
end
data = passData()
end
if tiers then
for tier = 1, ChristmasPass.tier(data.XP or 0) do
for _, row in ipairs({ "Free", "Premium" }) do
local open = row == "Free" or ChristmasPass.premiumOpen(tier, data)
if open and not ChristmasPass.claimed(row == "Free" and data.Free or data.Prem, tier) then
fire("ChristmasPass", "Tier", row, tier)
done = done + 1
task.wait(0.8)
end
end
end
end
if done > 0 then count("Claims", done) note("Claimed " .. done .. " Christmas Pass rewards", "Rewards") end
return done
end
local PassShop, passItems = {}, {}
for _, item in ipairs(ChristmasPass.Shop) do PassShop[item.Name] = item passItems[#passItems + 1] = item.Name end
local function buyPassItem(name)
local item, before = PassShop[name], attr("CandyCanes") or 0
if before < item.Price then return false end
fire("ChristmasPass", "Buy", item.Id)
local started = os.clock()
repeat task.wait(0.1) until (attr("CandyCanes") or 0) ~= before or os.clock() - started > 2.5
local ok = (attr("CandyCanes") or 0) < before
note(ok and "Bought " .. name or name .. " refused")
return ok
end
Hub.PassSkip = {}
local function passShopStep()
for _, name in ipairs(passItems) do
if chosen("PassItems")[name] and os.clock() > (Hub.PassSkip[name] or 0) and (attr("CandyCanes") or 0) >= PassShop[name].Price then
if not buyPassItem(name) then Hub.PassSkip[name] = os.clock() + 600 end
return
end
end
end
local function claimOffline()
fire("OfflineEarnings", "ask")
end
local function claimChest()
if attr("FreeChestClaimed") == true then return false end
fire("FreeChestClaim")
return true
end
function Hub.claimDaily()
local ready = Hub.dailyReady()
local spawnFolder = workspace:FindFirstChild("Spawn")
local hunter = spawnFolder and spawnFolder:FindFirstChild("Bounty Hunter")
if ready <= 0 or not hunter or os.clock() < (Hub.DailyAt or 0) then return false end
Hub.DailyAt = os.clock() + 60
return withBody("Daily Quests", function()
local _, root = body()
if not root then return false end
local at = hunter:GetPivot()
local spot = at.Position + at.LookVector * 7
glide(Vector3.new(spot.X, root.Position.Y, spot.Z))
task.wait(0.8)
if not Hub.dailyData().Intro then fire("Bounty", "Intro") task.wait(1) end
for _ = 1, ready do
local before = Hub.dailyData().Claimed or 0
fire("Bounty", "Reward", before + 1)
local started = os.clock()
while (Hub.dailyData().Claimed or 0) == before and os.clock() - started < 3 do task.wait(0.1) end
if (Hub.dailyData().Claimed or 0) == before then return note("Daily Quests: reward " .. before + 1 .. " refused") end
count("Claims")
note("Claimed daily quest reward " .. before + 1, "Rewards")
end
syncBag()
return true
end)
end
local CodeReplies = { Redeemed = "redeemed", Invalid = "not valid or expired", Used = "already used", Owned = "already owned", Slow = "too fast, try again", Gone = "not valid anymore", Tutorial = "needs the tutorial done first" }
local function redeem()
local any = false
for code in tostring(flag("Codes") or ""):gmatch("[^,%s]+") do
any = true
local reply, why = ask("RedeemCode", code)
if reply == "Slow" then task.wait(4) reply, why = ask("RedeemCode", code) end
note(code .. ": " .. (CodeReplies[reply] or tostring(reply or why)))
task.wait(2.5)
end
if not any then note("No codes typed in") end
end
local CodeCatcher = { Tried = {}, Queue = {}, Plain = {}, Verbs = { USE = true, REDEEM = true, ENTER = true } }
for word in ([[CODE CODES THE FOR AND YOU YOUR NOW NEW COMING SOON HERE THIS THAT WITH FROM FREE EGG EGGS RAINBOW GOLD WHO WHAT WHERE WHEN WHY WANT WANTS
READY EVERYONE GUYS REDEEM USE ENTER TYPE EXPIRED EXPIRES LAST FIRST NEXT DROP DROPS DROPPING GET GOT GIVE HAVE JUST LIKE WILL ARE WAS HAS ITS NOBODY DID ANY
ONLY FAST QUICK MORE SECONDS SECOND MINUTES MINUTE LUCK MONEY OWNER ADMIN ABUSE CHAT GAME DISCORD YES YEAH OKAY BEFORE AFTER THERE ANOTHER ANYONE SOMEONE
BOOST LIVE LUCKY SNIPE WORKS WORKING THEY THEM SHOULD NOT DOES CAN BUT HOW ALL OUT GONE WORK FAKE REAL PLEASE]]):gmatch("%S+") do CodeCatcher.Plain[word] = true end
function CodeCatcher.find(text, admin)
text = text:gsub("<[^>]->", ""):gsub("^%s*%[[^%]]*%]%s*[^:]*:%s*", "")
local found, seen, words = {}, {}, {}
local function add(word)
local key = word:upper()
if #word < 3 or #word > 20 or not word:find("%a") or CodeCatcher.Plain[key] or seen[key] then return end
seen[key] = true
found[#found + 1] = word
end
local says, loud = text:upper():find("CODE") ~= nil, text == text:upper()
if not says and not admin then return found end
for word in text:gmatch("[%w_]+") do words[#words + 1] = word end
for word in text:gmatch("[\"']([%w_]+)[\"']") do add(word) end
for index, word in ipairs(words) do
if word:find("%a") and word:find("%d") and not word:find("^%d+%a?%a?%a?$") then add(word) end
if admin and word:upper():find("^CODES?$") then
local after = words[index + 1]
if after and (after:upper() == "IS" or after:upper() == "NAME") then after = words[index + 2] end
if after then add(after) end
local back = index - 1
while words[back] and (CodeCatcher.Plain[words[back]:upper()] or #words[back] < 3) and index - back < 5 do back = back - 1 end
if words[back + 1] and words[back + 1]:upper() == "IS" then add(words[back]) end
end
if admin and CodeCatcher.Verbs[word:upper()] and words[index + 1] then add(words[index + 1]) end
if says and not loud and #word >= 4 and word == word:upper() then add(word) end
end
if admin and #words == 1 then add(words[1]) end
return found
end
function CodeCatcher.hear(text, admin)
if not flag("CatchCodes") then return end
for index, code in ipairs(CodeCatcher.find(text, admin)) do
local key = code:upper()
if index <= 4 and #CodeCatcher.Queue < 8 and not CodeCatcher.Tried[key] then
CodeCatcher.Tried[key] = true
table.insert(CodeCatcher.Queue, admin and 1 or #CodeCatcher.Queue + 1, code)
end
end
end
function CodeCatcher.banner()
local gui = Player.PlayerGui:FindFirstChild("AdminMessage")
local words = gui and gui:FindFirstChild("Words", true) -- hidden while an event runs, still filled in
local text = words and words.Text
if not text or text == CodeCatcher.Last then return end
CodeCatcher.Last = text
CodeCatcher.hear(text, true)
end
function CodeCatcher.step()
local code = table.remove(CodeCatcher.Queue, 1)
if not code then return end
local reply, why = ask("RedeemCode", code)
if reply == "Slow" then task.wait(4) reply, why = ask("RedeemCode", code) end
if reply == "Redeemed" then count("Codes") end
if reply ~= "Invalid" then note("Code " .. code .. ": " .. (CodeReplies[reply] or tostring(reply or why)), reply == "Redeemed" and "Rewards" or nil) end
task.wait(2)
end
local function eggs()
local list = {}
for key, value in pairs(Hub.Bag and Hub.Bag.Eggs or {}) do
local egg, amount = key, value
if type(value) == "table" then egg, amount = value.Key or value.Egg or value.Kind or value.Id, value.Count or value.Amount or 1
elseif type(value) == "string" then egg, amount = value, 1 end
if type(egg) == "string" and (tonumber(amount) or 0) > 0 then list[#list + 1] = { key = egg, amount = tonumber(amount), name = HatchEggs.name(egg) } end
end
table.sort(list, function(a, b) return a.name < b.name end)
return list
end
local function eggSpot()
local front = Farm.frontOf(Player.UserId)
if typeof(front) == "CFrame" then front = front.Position end
local best, near
for x = -34, 34, 4 do
for z = -60, 10, 4 do
local spot = Vector3.new(front.X + x, 0.5, front.Z + z)
local inside = Farm.inside(Player.UserId, spot) and Farm.inside(Player.UserId, spot + Vector3.new(3, 0, 0)) and Farm.inside(Player.UserId, spot - Vector3.new(3, 0, 0))
local away = (spot - front).Magnitude
if inside and (not near or away < near) then best, near = spot, away end
end
end
return best, front
end
local function hatchOne(key)
return withBody("Hatching", function()
local spot, front = eggSpot()
if not spot then return false end
glide(front)
task.wait(0.3)
fire("EggAction", "HoldEgg", key)
local started = os.clock()
while attr("HeldEgg") ~= key and os.clock() - started < 2.5 do task.wait(0.05) end
if attr("HeldEgg") ~= key then return false end
fire("EggAction", "PlaceEgg", spot)
started = os.clock()
while attr("HeldEgg") == key and os.clock() - started < 3 do task.wait(0.05) end
local ok = attr("HeldEgg") ~= key
if not ok then fire("EggAction", "Hold", false) end
task.wait(1)
syncBag()
return ok
end)
end
local function hatchStep(force)
local only = chosen("EggKinds")
for _, egg in ipairs(eggs()) do
local info = HatchEggs.of(egg.key)
if force or not next(only) or (info and only[info.Name]) then
local ok = hatchOne(egg.key)
note(ok and "Placed a " .. egg.name or egg.name .. " refused")
if ok then count("Eggs Hatched") Hub.PetsDirty = true end
return ok
end
end
return false
end
regain()
local EspFolder = Instance.new("Folder")
EspFolder.Name = "Marks"
EspFolder.Parent = gethui and gethui() or game:GetService("CoreGui")
local Marks = {}
local EspColors = { Animals = Color3.fromRGB(110, 200, 255), Players = Color3.fromRGB(190, 170, 255), Target = Color3.fromRGB(255, 110, 110) }
local Glow = Instance.new("Highlight")
Glow.FillTransparency = 0.6
Glow.Enabled = false
Glow.Parent = EspFolder
local function mark(object, color, text)
regain()
local entry = Marks[object]
if not entry then
local gui = Instance.new("BillboardGui")
gui.AlwaysOnTop = true
gui.Size = UDim2.fromOffset(200, 34)
gui.StudsOffset = Vector3.new(0, 4, 0)
gui.LightInfluence = 0
local label = Instance.new("TextLabel")
label.BackgroundTransparency = 1
label.Size = UDim2.fromScale(1, 1)
label.Font = Enum.Font.GothamMedium
label.TextSize = 12
label.TextStrokeTransparency = 0.4
label.Parent = gui
gui.Adornee = object
gui.Parent = EspFolder
entry = { gui = gui, label = label }
Marks[object] = entry
end
entry.label.TextColor3 = color
entry.label.Text = text
entry.seen = true
end
local function espStep()
local _, root = body()
for _, entry in pairs(Marks) do entry.seen = false end
if root and flag("Esp") then
local tiers, reach = chosen("EspTiers"), flag("EspRange") or 2000
for _, animal in ipairs(road()) do
local away = (animal.at - root.Position).Magnitude
if away <= reach and (not next(tiers) or tiers[animal.tier]) then
mark(animal.model, tierColor(animal.tier), (animal.mutation and animal.mutation .. " " or "") .. shown(animal.name) .. "\n" .. short(animal.cash) .. "/s  [" .. math.floor(away) .. "]")
end
end
end
if root and flag("PlayerEsp") then
for _, other in ipairs(Players:GetPlayers()) do
local part = other ~= Player and other.Character and other.Character:FindFirstChild("HumanoidRootPart")
if part then mark(part, flag("EspColorPlayers") or EspColors.Players, other.DisplayName .. "\n[" .. math.floor((part.Position - root.Position).Magnitude) .. "]") end
end
end
regain()
for object, entry in pairs(Marks) do
if not entry.seen or not object.Parent then
entry.gui:Destroy()
Marks[object] = nil
end
end
local target = flag("GlowTarget") and quickTarget() or nil
regain()
Glow.Enabled = target ~= nil
Glow.Adornee = target and target.model or nil
Glow.FillColor = flag("EspColorTarget") or EspColors.Target
end
local Hidden, HiddenConn = {}, nil
local function mask(label)
if not (label:IsA("TextLabel") or label:IsA("TextButton")) then return end
local text = label.Text
if text == "" then return end
local new = text:gsub(Player.Name, "Feather Hub"):gsub(Player.DisplayName, "Feather Hub")
if new ~= text then
Hidden[label] = text
label.Text = new
end
end
local function streamer(state)
if HiddenConn then HiddenConn:Disconnect() HiddenConn = nil end
if state then
local function all()
for _, root in ipairs({ PlayerGui, workspace }) do
for _, item in ipairs(root:GetDescendants()) do pcall(mask, item) end
end
end
all()
HiddenConn = game.DescendantAdded:Connect(function(item) task.defer(pcall, mask, item) end)
else
for label, text in pairs(Hidden) do pcall(function() label.Text = text end) end
table.clear(Hidden)
end
end
local FlyKeys = { [Enum.KeyCode.Space] = 1, [Enum.KeyCode.LeftControl] = -1 }
local function moveFrame(delta)
local character, root, human = body()
if not root or Hub.Body or Hub.Farming then return end
if flag("Noclip") or flag("Fly") then
Hub.Clipped = Hub.Clipped or {}
for _, part in ipairs(character:GetDescendants()) do
if part:IsA("BasePart") and part.CanCollide then Hub.Clipped[part] = true part.CanCollide = false end
end
elseif Hub.Clipped then
for part in pairs(Hub.Clipped) do if part.Parent then part.CanCollide = true end end
Hub.Clipped = nil
end
if root.Anchored then return end
local way = human.MoveDirection
if flag("Fly") then
local lift = 0
for key, sign in pairs(FlyKeys) do if Input:IsKeyDown(key) then lift = lift + sign end end
if lift == 0 and way.Magnitude > 0.05 then
local look = workspace.CurrentCamera.CFrame.LookVector
local flat = Vector3.new(look.X, 0, look.Z)
if flat.Magnitude > 0.01 then lift = look.Y * way:Dot(flat.Unit) end
end
root.AssemblyLinearVelocity = Vector3.zero
root.CFrame = root.CFrame + (way + Vector3.new(0, lift, 0)) * (flag("FlySpeed") or 60) * delta
elseif flag("Speed") and way.Magnitude > 0.05 then
local extra = math.max((flag("SpeedValue") or 30) - human.WalkSpeed, 0)
root.CFrame = root.CFrame + way * extra * delta
end
end
local Looks = {}
local function lighter(state)
if state then
Looks.shadows, Looks.fog = Lighting.GlobalShadows, Lighting.FogEnd
Lighting.GlobalShadows = false
Looks.off = {}
local function dim(item)
if (item:IsA("ParticleEmitter") or item:IsA("Trail") or item:IsA("Beam") or item:IsA("PostEffect") or item:IsA("Smoke") or item:IsA("Fire") or item:IsA("Sparkles")) and item.Enabled then
Looks.off[item] = true
item.Enabled = false
end
end
for _, root in ipairs({ workspace, Lighting }) do for _, item in ipairs(root:GetDescendants()) do pcall(dim, item) end end
Looks.conn = workspace.DescendantAdded:Connect(function(item) pcall(dim, item) end)
elseif Looks.off then
Looks.conn:Disconnect()
Lighting.GlobalShadows = Looks.shadows
for item in pairs(Looks.off) do pcall(function() item.Enabled = true end) end
table.clear(Looks)
end
end
do
local FastFlags = { DebugSkyGray = "true", DebugFRMQualityLevelOverride = "1", DebugForceMSAASamples = "1", RenderLocalLightUpdatesMax = "1", RenderLocalLightUpdatesMin = "1",
FRMMaxGrassDistance = "0", FRMMinGrassDistance = "0", RenderShadowmapBias = "0", TerrainArraySliceSize = "4", CSGLevelOfDetailSwitchingDistance = "0",
CSGLevelOfDetailSwitchingDistanceL12 = "0", CSGLevelOfDetailSwitchingDistanceL23 = "0", DebugPauseVoxelizer = "true" }
local FlagsBefore = {}
function Hub.fastFlags(state)
if not (setfflag and getfflag) then return end
if state then
local set = 0
for name, value in pairs(FastFlags) do
local ran, before = pcall(getfflag, name)
if ran and before ~= nil and pcall(setfflag, name, value) then
if FlagsBefore[name] == nil then FlagsBefore[name] = tostring(before) end
set = set + 1
end
end
Hub.FastFlags = set
else
for name, value in pairs(FlagsBefore) do pcall(setfflag, name, value) end
table.clear(FlagsBefore)
Hub.FastFlags = 0
end
end
end
local function showPets(key, state)
Player:SetAttribute(key, state)
fire("SetPetVisibility", key, state)
end
local placeNames = { "Shooting Line", "AFK Target", "My Pen", "Gun Shop", "Sell Shop", "Community Chest", "Event Sign" }
local function goPlace(name)
local spawn, spot = workspace:FindFirstChild("Spawn"), nil
if name == "Shooting Line" then spot = shotSpot()
elseif name == "AFK Target" then spot = trainSpot()
elseif name == "My Pen" then spot = Farm.frontOf(Player.UserId).Position
elseif name == "Gun Shop" then spot = Config.ShopSpot
else
local found = spawn and spawn:FindFirstChild(name == "Sell Shop" and "SellShop" or name == "Community Chest" and "FreeChest" or "EventSign")
if found then
spot = found:GetPivot().Position
spot = spot - Vector3.new(spot.X > 0 and 7 or -7, 0, 0)
end
end
return spot ~= nil and glide(Vector3.new(spot.X, Config.LineY, spot.Z))
end
local Chest -- filled in below; Sleigh.step asks it before joining
local Sleigh = { Mode = "idle", Shots = 0, NextJoin = 0, Bullet = 0 }
do
local events = Shared:FindFirstChild("Events")
local home = events and events:FindFirstChild("SleighRun")
local Flow, Plan, Course
if home then
Flow, Plan, Course = require(home:WaitForChild("Flow")), require(home:WaitForChild("GamesPlan")), require(home:WaitForChild("Config"))
else
Flow = { portal = function() return false end, clock = function() return "?" end }
Plan, Course = {}, { Games = { Games = {} } }
end
regain()
local Games = Course.Games
local Easy = { SledHalfWidth = -1000, CaneReach = 60, CaneAbove = 200, CaneBelow = 200 }
local Normal = {}
for key in pairs(Easy) do Normal[key] = Course[key] end
function Sleigh.easy(on) for key, value in pairs(Easy) do Course[key] = on and value or Normal[key] end end
function Sleigh.gone()
local spawn = workspace:FindFirstChild("Spawn")
return spawn ~= nil and not spawn:FindFirstChild("SleighRunPortal")
end
function Sleigh.portal()
if Sleigh.gone() then return nil end
return Flow.portal(Clock.now(), Flow.state())
end
function Sleigh.inside() return attr("SleighRunPhase") ~= nil or attr("GunGame") == true end
function Sleigh.onGame(kind, a, b, c)
if kind == "Run" then Sleigh.Run, Sleigh.Mode = a, "walk"
elseif kind == "Start" then Sleigh.Game, Sleigh.Mode, Sleigh.Info, Sleigh.Mood = a, "intro", b or {}, "sleep"
elseif kind == "Round" and a == Sleigh.Game then Sleigh.Round, Sleigh.Info, Sleigh.Mode = b, c or {}, "play"
elseif kind == "Hit" and a == Sleigh.Game and type(b) == "table" then
if b.Clear then Sleigh.Mode = "link"
elseif b.Pops or b.HopAt then for key, value in pairs(b) do Sleigh.Info[key] = value end end
elseif kind == "Mood" then Sleigh.Mood, Sleigh.MoodAt = a, os.clock()
elseif kind == "Won" then Sleigh.Mode = "link" count("Games Won") note("Won game " .. tostring(a) .. " of " .. #Games.Games)
elseif kind == "Fail" then Sleigh.Mode = "failing" count("Games Failed")
elseif kind == "Walk" then Sleigh.Game, Sleigh.Mode = a, "walk"
elseif kind == "Away" then Sleigh.Mode = "away"
elseif kind == "Done" then Sleigh.Mode = "done"
elseif kind == "Stop" then Sleigh.Mode, Sleigh.Run = "idle", nil end
end
function Sleigh.target()
local run, info, now = Sleigh.Run, Sleigh.Info, Clock.now()
local game = run and Games.Games[Sleigh.Game]
if Sleigh.Mode ~= "play" or not game then return nil end
local stand = Plan.stand(run.Yard, Sleigh.Game)
if game.Kind == "OddOneOut" then
local round = Plan.oddRound(run.Seed, Sleigh.Round)
if now < info.T0 + Games.OddOneOut.FlyIn + 0.2 then return nil end
return (Plan.birdAt(stand, round, round.odd, info.T0, now))
elseif game.Kind == "WhereIsIt" then
local show = Plan.whereShow(run.Seed, Sleigh.Round, info.Mercy or 0)
if now - info.T0 < show.total + 0.4 then return nil end
return (Plan.wherePresent(show, stand, show.prize, now - info.T0))
elseif game.Kind == "DontWakeIt" then
if Sleigh.Mood ~= "sleep" or os.clock() - (Sleigh.MoodAt or 0) < 0.3 then return nil end
local at, still = Plan.layerAt(run.Seed, stand, info.Pops or 0, info.Need or Games.DontWakeIt.Need, info.HopAt, now)
return still and at or nil
end
return nil
end
function Sleigh.play()
local _, root = body()
if not root or not Sleigh.Run then return end
if Sleigh.Mode == "away" then
if os.clock() - (Sleigh.PortalAt or 0) < 2 then return end
local pad = workspace:FindFirstChild("Spawn") and workspace.Spawn:FindFirstChild("SpawnLocation")
if not pad then return end
Sleigh.PortalAt = os.clock()
glide(pad.Position + pad.CFrame.LookVector * Games.PortalAhead + Vector3.new(0, 3, 0))
fire("SleighRunGames", "Portal")
elseif Sleigh.Mode == "done" or attr("SleighRunMade") == true then
Sleigh.hang()
else
local line = Plan.line(Sleigh.Run.Yard)
if not Plan.onLine(Sleigh.Run.Yard, root.Position) then return glide(line.Position + Vector3.new(0, 3.2, 0), 60) end
local target = Sleigh.target()
if not target or os.clock() - (Sleigh.ShotAt or 0) < Games.ShotGap + 0.45 then return end
Sleigh.ShotAt = os.clock()
fire("SleighRunGames", "Fired")
fire("SleighRunGames", "Shot", target, Clock.now())
count("Game Shots")
task.delay(0.3, fire, "SleighRunGames", "Back")
end
end
function Sleigh.hang()
if attr("SleighRunMade") ~= true or os.clock() - (Sleigh.HangAt or 0) < 3 then return end
local character, root, human = body()
local yard = Sleigh.Run and Sleigh.Run.Yard
if not yard or not root then return end
local facing = Plan.line(yard).LookVector
glide(Vector3.new(yard.DoorX, yard.Y + 3.2, yard.DoorZ) - facing * 6, 60)
for _, tool in ipairs(Player.Backpack:GetChildren()) do
if tool.Name == "Mistletoe" then human:EquipTool(tool) task.wait(0.2) end
end
Sleigh.HangAt = os.clock()
fire("SleighRun", "Hang")
note("Hung the mistletoe")
end
function Sleigh.dodge(root, human, mobs)
if os.clock() - (Sleigh.StepAt or 0) < 0.25 then return end
Sleigh.StepAt = os.clock()
local ignore = RaycastParams.new()
ignore.FilterType = Enum.RaycastFilterType.Exclude
ignore.FilterDescendantsInstances = { root.Parent, workspace.GunGameMobs }
local best, score
local reach = Sleigh.Reach or 80
for turn = 0, 15 do
local way = CFrame.Angles(0, turn * math.pi / 8, 0).LookVector
local wall = workspace:Raycast(root.Position, way * 28, ignore)
local far = wall and wall.Distance - 4 or 24
local spot = root.Position + way * far
if far > 6 and workspace:Raycast(spot, Vector3.new(0, -12, 0), ignore) then
local near = 80
for _, at in ipairs(mobs) do near = math.min(near, (at - spot).Magnitude, (at - (root.Position + way * far / 2)).Magnitude * 1.3) end
near = (near > reach and reach - (near - reach) * 0.5 or near) + far * 0.3 + (Sleigh.Way and way:Dot(Sleigh.Way) * 6 or 0)
if not score or near > score then best, score = spot, near Sleigh.Next = way end
end
end
if best then Sleigh.Way = Sleigh.Next human:MoveTo(best) end
end
function Sleigh.throw(gap, speed, gravity)
local flight, before = gap.Magnitude / speed, 0
for _ = 1, 14 do
before = flight
flight = (gap + Vector3.new(0, gravity * 0.5 * flight * flight, 0)).Magnitude / speed
if flight > 4 then return nil end
end
if math.abs(flight - before) > 0.05 then return nil end
return (gap + Vector3.new(0, gravity * 0.5 * flight * flight, 0)).Unit, flight
end
function Sleigh.waves()
local _, root, human = body()
local run = attr("GunGameRun")
local folder = run and workspace:FindFirstChild("GunGameMobs") and workspace.GunGameMobs:FindFirstChild(tostring(run))
if not root or not folder or attr("GunGameDead") == true or attr("GunGameHold") == true then return end
if not Sleigh.Guns then
local ran, plan = pcall(function() return Http:JSONDecode(Storage:GetAttribute("GunGamePlan")) end)
Sleigh.Guns = ran and type(plan) == "table" and plan or { Guns = {}, Range = 250 }
end
local gun = Sleigh.Guns.Guns[attr("GunGameGun") or 1] or {}
local flying = gun.Projectile
local speed, gravity = flying and flying.Speed or 80, flying and flying.Gravity or 0
Sleigh.Reach = gun.Spray and (gun.Spray.Reach or 30) * 0.8 or gravity > 0 and speed * speed / gravity * 0.65 or flying and 50 or gun.Pellets and 35 or 80
local from, now, all, best, near = root.Position + Vector3.new(0, 1.5, 0), os.clock(), {}, nil, Sleigh.Guns.Range or 250
Sleigh.Seen = Sleigh.Seen or setmetatable({}, { __mode = "k" })
for _, mob in ipairs(folder:GetChildren()) do
if mob:IsA("Model") and mob:GetAttribute("GunGameMob") and mob:GetAttribute("Dead") ~= true and (mob:GetAttribute("HP") or 1) > 0 then
local at = mob:GetBoundingBox().Position
all[#all + 1] = at
local seen = Sleigh.Seen[mob]
if not seen then
Sleigh.Seen[mob] = { at = at, time = now, pace = Vector3.zero }
elseif now - seen.time > 0.2 then
seen.pace = (at - seen.at) / (now - seen.time)
seen.at, seen.time = at, now
end
local away = (at - from).Magnitude
if mob:GetAttribute("Shut") ~= true and away < near then best, near = mob, away end
end
end
Sleigh.dodge(root, human, all)
if not best or now - (Sleigh.WaveAt or 0) < 1 / (gun.Rate or 1) + 0.03 then return end
local at, id = best:GetBoundingBox().Position, best:GetAttribute("GunGameMob")
local pace = Sleigh.Seen[best] and Sleigh.Seen[best].pace or Vector3.zero
if not flying then
local hits, ids = 1, {}
if gun.Pellets then
local wide = near * math.tan(math.rad(gun.Spread or 5))
hits = math.clamp(math.floor(gun.Pellets * math.min((2 / math.max(wide, 0.1)) ^ 2, 1)), 1, gun.Pellets)
elseif gun.Spray and near > (gun.Spray.Reach or 30) then
return
end
for index = 1, hits do ids[index] = id end
Sleigh.WaveAt, Sleigh.Bullet = now, Sleigh.Bullet + 1
fire("GunGameHit", (at - from).Unit, ids, at, nil, tostring(Sleigh.Bullet))
count("Wave Shots")
return
end
local way, flight = Sleigh.throw(at - from, speed, gravity)
if not way then return end
way, flight = Sleigh.throw(at + pace * flight - from, speed, gravity)
if not way then return end
Sleigh.WaveAt, Sleigh.Bullet = now, Sleigh.Bullet + 1
local landing, bullet = at + pace * flight, tostring(Sleigh.Bullet)
count("Wave Shots")
task.delay(flight, function()
if not Hub.Alive or attr("GunGame") ~= true then return end
local there = best.Parent and best:GetAttribute("Dead") ~= true and best:GetBoundingBox().Position
if there and (there - landing).Magnitude < 5 then
fire("GunGameHit", way, { id }, there, from, bullet)
count("Wave Hits")
elseif gun.Blast then
fire("GunGameHit", way, {}, landing, from, bullet)
end
end)
end
function Sleigh.go()
return withBody("Sleigh Run", function()
Sleigh.easy(true)
if not Sleigh.inside() then
local gate = workspace:FindFirstChild("Spawn") and workspace.Spawn:FindFirstChild("SleighRunPortal")
if gate then
local at = gate:GetPivot().Position
glide(Vector3.new(at.X, Config.LineY, at.Z))
task.wait(0.5)
end
local joined, why
for _ = 1, 5 do
if Sleigh.inside() then joined = true else joined, why = ask("SleighRunJoin") end
if joined or not tostring(why):find("Walk into") then break end
task.wait(0.7)
end
if not joined then
local _, closes = Sleigh.portal()
local out = tostring(why):find("out of this game") ~= nil
Sleigh.NextJoin = os.clock() + (out and closes and math.max(closes - Clock.now(), 20) or 20)
Sleigh.easy(false)
return note("Sleigh Run: " .. tostring(why or "can't go in now"))
end
note("Joined the Sleigh Run", true)
count("Sleigh Runs")
end
local started, canes = os.clock(), attr("CandyCanes") or 0
while Hub.Alive and (Sleigh.inside() or os.clock() - started < 8) and flag("AutoSleigh") do
local ran, err
if attr("GunGame") == true then
if flag("SleighWaves") ~= false then ran, err = pcall(Sleigh.waves) end
elseif attr("SleighRunPhase") == 2 then ran, err = pcall(Sleigh.play) end
if ran == false and Sleigh.Error ~= err then Sleigh.Error = err warn("[Feather Hub] sleigh: " .. tostring(err)) end
RunService.Heartbeat:Wait()
end
Sleigh.easy(false)
note("Sleigh Run over, " .. comma(math.max((attr("CandyCanes") or 0) - canes, 0)) .. " candy canes", true)
Sleigh.NextJoin = os.clock() + 10
end)
end
function Sleigh.step()
if Sleigh.inside() or (Sleigh.portal() and os.clock() >= Sleigh.NextJoin and not adminTime() and not Chest.wanted()) then Sleigh.go() end
end
function Sleigh.state()
if attr("GunGame") == true then return "Goblin waves" end
local phase = attr("SleighRunPhase")
if not phase and Sleigh.gone() then return "The portal is gone" end
if phase == 1 then return "Riding" elseif phase == 2 then return "Game " .. tostring(Sleigh.Game or 1) .. " / " .. #Games.Games elseif phase then return "At the door" end
local open, untilAt = Sleigh.portal()
local left = untilAt and Flow.clock(math.max(untilAt - Clock.now(), 0)) or "?"
return (open and "Open, closes in " or "Opens in ") .. left
end
end
local Tagged = game:GetService("CollectionService")
local function surface(part, from)
local only = RaycastParams.new()
only.FilterType = Enum.RaycastFilterType.Include
only.FilterDescendantsInstances = { part }
local hit = workspace:Raycast(from, (part.Position - from).Unit * 4000, only)
return hit and hit.Position
end
local function shootPart(part)
local character = body()
local head = character and character:FindFirstChild("Head")
local point = head and surface(part, head.Position)
if not point then return false end
fire("ShotFx", point)
return fire("ShotTarget", part, point)
end
local Presents = { Skip = setmetatable({}, { __mode = "k" }) }
do
local events = Shared:FindFirstChild("Events")
local santa = events and events:FindFirstChild("Santa")
local GiftPool = santa and require(santa:WaitForChild("GiftPool")) or { Rows = {} }
regain()
Presents.Rows = GiftPool.Rows
function Presents.find()
for _, gift in ipairs(Tagged:GetTagged("StageGift")) do
local bow = gift:GetAttribute("Owner") == Player.UserId and not Presents.Skip[gift] and gift:FindFirstChild("Bow")
if bow and bow:HasTag("ShotTarget") then
local ran, can = pcall(ScopeReach.canShoot, Player, bow.Position.Z)
if ran and can then return gift end
end
end
return nil
end
function Presents.step()
local gift = Presents.find()
if not gift then return end
withBody("Santa's Present", function()
if not atLine() then glide(shotSpot()) task.wait(1) end
Presents.Reply = nil
for _, name in ipairs({ "Bow", "Wrap", "Bow" }) do
local part = gift.Parent and gift:FindFirstChild(name)
if not part or Presents.Reply then break end
shootPart(part)
local started = os.clock()
while Hub.Alive and not Presents.Reply and os.clock() - started < 1.5 do task.wait() end
end
Presents.Skip[gift] = true
Hub.ArrivedAt = os.clock()
end)
end
function Presents.onReply(kind, reply)
if kind ~= "StageGift" or type(reply) ~= "table" then return end
Presents.Reply = true
if reply.Error then return note("Present: " .. tostring(reply.Error)) end
local row = Presents.Rows[reply.Index]
Hub.LastPresent = row and row.Label:gsub("\u{D7}", "x"):gsub(" \u{B7} ", ", ") or "a reward"
count("Presents")
note("Present opened, got " .. Hub.LastPresent, "Santa's Present")
end
end
Chest = { NextTry = 0, Broken = {}, Attacks = {} }
do
local remote = Remotes:FindFirstChild("TreasureChestRun")
local ran, Layout = pcall(function() return require(Shared.Events.TreasureChest.Layout) end)
local usable = remote ~= nil and ran and type(Layout) == "table"
local Battle = usable and require(Shared.Events.TreasureChest.Battle)
regain()
local Beside, Lift = 13, 3.4 -- the pile itself fills eleven studs around its middle
function Chest.open()
if not usable or remote:GetAttribute("EventActive") ~= true or remote:GetAttribute("Open") ~= true then return false end
return Clock.now() >= (tonumber(attr("ChestSpentUntil")) or 0) + 15 -- the chest closes a few seconds after the visit is given back
end
function Chest.inside() return Chest.Phase ~= nil end
function Chest.wanted() return flag("AutoChest") and Chest.open() and os.clock() >= Chest.NextTry end
function Chest.onRun(kind, a, b, c, _, e)
if kind == "Begin" then Chest.Phase, Chest.Surface, Chest.EndsAt, Chest.Broken, Chest.Attacks = a, b, c, {}, {}
elseif kind == "Hit" then if tonumber(b) and b >= 1 and not Chest.Broken[a] then
Chest.Broken[a] = true
count("Piles")
if c and c ~= "Trash" then count("Chest Finds") note("Sky Chest: found " .. (e and e .. " " or "") .. tostring(c):lower(), "Sky Chest") end
end
elseif kind == "Regrow" then Chest.Broken[a] = nil
elseif kind == "Attacks" then Chest.Attacks = type(a) == "table" and a or {}
elseif kind == "End" then Chest.Phase, Chest.EndWhy = nil, b end
end
local function place(pile, from)
local side = pile.Center + Vector3.new(pile.Cos, 0, -pile.Sin) * Beside
local other = pile.Center - Vector3.new(pile.Cos, 0, -pile.Sin) * Beside
if (other - from).Magnitude < (side - from).Magnitude then side = other end
return Vector3.new(side.X, Lift, side.Z)
end
local function risky(at, ahead)
local now = Clock.now()
for _, attack in ipairs(Chest.Attacks) do
if attack.kind ~= "Shed" and attack.x and attack.r and now < attack.finish and attack.hit - now < ahead then
if attack.kind == "Wave" and now >= attack.hit then
local ok, from, to = pcall(Battle.crest, attack, at)
if ok and from and now > from - 0.4 and now < to then
local _, _, human = body()
if human then human.Jump = true end
end
elseif attack.kind ~= "Wave" or attack.step == 1 then
local spot = Vector3.new(attack.x, at.Y, attack.z)
if attack.ex then
local way = Vector3.new(attack.ex - attack.x, 0, attack.ez - attack.z)
spot = spot + way * math.clamp((at - spot):Dot(way) / math.max(way:Dot(way), 0.001), 0, 1)
end
if (at - spot).Magnitude < attack.r + 2 then return true end
end
end
end
return false
end
local function smash()
local piles = Layout.targets(Chest.Phase)
while Hub.Alive and Chest.Phase and flag("AutoChest") and Clock.now() < Chest.EndsAt do
local _, root = body()
local best, near
if root and piles then
local at = Chest.Surface:PointToObjectSpace(root.Position)
for index, pile in ipairs(piles) do
local away = not Chest.Broken[index] and (pile.Center - at).Magnitude + (risky(place(pile, at), 1.6) and 500 or 0)
if away and (not near or away < near) then best, near = index, away end
end
if best then
local pile, phase = piles[best], Chest.Phase
glide(Chest.Surface * place(pile, at), 90)
local started = os.clock()
while Hub.Alive and Chest.Phase == phase and not Chest.Broken[best] and os.clock() - started < 6 do
local _, here = body()
if not here then break end
local now = Chest.Surface:PointToObjectSpace(here.Position)
if risky(now, 0.8) then started = os.clock() break end
local middle = Chest.Surface * pile.Center
here.CFrame = CFrame.lookAt(here.Position, Vector3.new(middle.X, here.Position.Y, middle.Z))
if (attr("TreasureStunUntil") or 0) <= Clock.now() then remote:FireServer(phase) end
task.wait(Layout.HitInterval + 0.02)
end
if os.clock() - started >= 6 then Chest.Broken[best] = true end
end
end
if not best then task.wait(0.3) end
end
end
function Chest.go()
return withBody("Sky Chest", function()
glide(shotSpot())
task.wait(1)
for _ = 1, 4 do
local mouth = workspace:FindFirstChild("TreasureChestMouth")
if mouth then shootPart(mouth) else pcall(Player.RequestStreamAroundAsync, Player, Vector3.new(24, 0, 126), 3) end
local started = os.clock()
while Hub.Alive and not Chest.Phase and os.clock() - started < 6 do task.wait(0.05) end
if Chest.Phase then break end
end
if not Chest.Phase then
Chest.NextTry = os.clock() + 30
return note("Sky Chest: it did not take you in")
end
count("Chest Runs")
note("Entered the Sky Chest", "Sky Chest")
local piles, finds = Hub.Counts.Piles or 0, Hub.Counts["Chest Finds"] or 0
task.wait(0.5)
smash()
local started = os.clock()
while Hub.Alive and Chest.Phase and os.clock() - started < 20 do task.wait(0.2) end
Chest.NextTry = os.clock() + 60
syncBag()
Hub.PetsDirty = true
note("Sky Chest done, " .. (Hub.Counts.Piles or 0) - piles .. " piles and " .. (Hub.Counts["Chest Finds"] or 0) - finds .. " finds", "Sky Chest")
task.wait(4)
end)
end
function Chest.step() if Chest.wanted() and not Hub.Mine.at() and not Sleigh.inside() then Chest.go() end end
function Chest.state()
if Chest.Phase then return string.format("Inside, %d s left", math.max(Chest.EndsAt - Clock.now(), 0)) end
if not usable or remote:GetAttribute("EventActive") ~= true then return "The event is off" end
if Chest.open() then return "Open now" end
local now = Clock.now()
local left = (math.ceil((now - Layout.Offset) / Layout.Period) * Layout.Period + Layout.Offset) - now
return string.format("Opens in %d:%02d", left // 60, left % 60)
end
end
local Mine = { NextTry = 0, Busy = {} }
do
local Places = {
Door = Vector3.new(0, 3.6, 12), Camp = Vector3.new(30, 205, 15000), Aim = Vector3.new(0, 205, 14984), Fire = Vector3.new(0, 205, 14994),
Side = Vector3.new(20, 206, 15040), Gate = Vector3.new(0, 206, 15082), Hall = Vector3.new(0, 232, 15230), Above = Vector3.new(66, 252, 15380),
}
local Lift, LowFloor = Vector3.new(0, 3.5, 0), 220 -- the spikes under this height hang over the cart hall
local Schedule = require(Shared:WaitForChild("GoldMine"):WaitForChild("Schedule"))
regain()
function Mine.rift() return Schedule.open() end
function Mine.at() local step = attr("GMStep") return step ~= "None" and step or nil end
local function markers() local place = workspace:FindFirstChild("GoldMine") return place and place:FindFirstChild("Markers") end
local function settle(seconds, done)
local started = os.clock()
while Hub.Alive and os.clock() - started < seconds do
if done and done() then return true end
task.wait(0.05)
end
return done == nil or done() == true
end
local function hold(wanted)
local character, _, human = body()
if not character then return nil end
for _, place in ipairs({ character, Player.Backpack }) do
for _, tool in ipairs(place:GetChildren()) do
if tool:IsA("Tool") and tool:HasTag("GoldMineFlamer") == wanted then
if place ~= character then human:EquipTool(tool) task.wait(0.3) end
return tool
end
end
end
return nil
end
local function look(at)
local _, root = body()
if not root then return end
local flat = Vector3.new(at.X, root.Position.Y, at.Z)
if (flat - root.Position).Magnitude > 0.1 then root.CFrame = CFrame.lookAt(root.Position, flat) end
fire("GoldMineTorch", "aim", (at - root.Position).Unit)
end
local function melt(name, at, seconds)
look(at)
fire("GoldMineTorch", "fire", true)
fire("GoldMineMelt", "heat", name, true)
task.wait(seconds)
fire("GoldMineMelt", "done", name)
end
local Steps = {}
function Steps.Hub()
glide(Places.Camp, 60)
settle(6, function() return Mine.at() ~= "Hub" end)
end
function Steps.Camp()
if (attr("GMFire") or 0) >= 5 then return Steps.Torch() end
hold(false)
local _, root = body()
if not root then return task.wait(1) end
if (root.Position - Places.Aim).Magnitude > 6 then glide(Places.Aim, 60) end
local camp, best, near = workspace:FindFirstChild("GoldMineCamp"), nil, 290
for _, box in ipairs(camp and camp:GetChildren() or {}) do
if box:IsA("BasePart") and box:GetAttribute("Target") and box.CanQuery then
local away = (box.Position - root.Position).Magnitude
if away < near then best, near = box, away end
end
end
if best then fire("GoldMineCoal", "hit", best:GetAttribute("Target"), Clock.now(), best.Position) count("Goblins Shot") end
task.wait(0.37)
end
function Steps.Torch()
local flamer = hold(true)
if not flamer then fire("GoldMineTorch", "take") return task.wait(1.5) end
if flamer:GetAttribute("Fuelled") ~= true then
glide(Places.Fire, 60)
task.wait(0.3)
fire("GoldMineTorch", "fuel")
settle(2.5, function() return flamer:GetAttribute("Fuelled") == true end)
return
end
local gate = markers() and markers():FindFirstChild("IceGate")
if not gate then return task.wait(1) end
glide(Places.Side, 60)
glide(Places.Gate, 60)
melt("Gate", gate:GetPivot().Position, 3.2)
fire("GoldMineTorch", "fire", false)
settle(3, function() return Mine.at() == "Caves" end)
end
function Steps.Caves()
local trail = markers() and markers():FindFirstChild("CaveTrail")
local _, root = body()
if not trail or not root then return task.wait(1) end
if root.Position.Z < 15178 then
for index = 1, #trail:GetChildren() do
local point = trail:FindFirstChild(string.format("P%02d", index))
if point and point.Position.Z > root.Position.Z - 4 then glide(point.Position + Vector3.new(0, 4, 0), 45) end
end
end
glide(Places.Hall, 60)
settle(8, function() return Mine.at() == "Mine" end)
end
local function press()
local place = markers() and markers():FindFirstChild("Press")
if not place or (attr("GMPressPayout") or 0) <= 0 then return end
glide(place.Stand.Position + Lift, 60)
task.wait(0.4)
Mine.Pressed = nil
fire("GoldMineCart", "press")
settle(3, function() return Mine.Pressed ~= nil end)
end
function Steps.Mine()
local tool, _, root = hold(true), body()
local list, up = markers(), attr("GMSpikes") or ""
if not tool or not root or not list then return task.wait(1) end
local best, name, near
for index = 1, #up do
local id = string.format("Spike_%02d", index)
local spike = up:sub(index, index) == "1" and os.clock() > (Mine.Busy[id] or 0) and list:FindFirstChild(id)
if spike and spike:FindFirstChild("Stand") and spike.Stand.Position.Y > LowFloor then
local away = (spike.Stand.Position - root.Position).Magnitude
if not near or away < near then best, name, near = spike, id, away end
end
end
local full = attr("GMPress") or 0
if full >= 0.99 or (not best and full > 0) then return press() end
if not best then return task.wait(0.5) end
glide(best.Stand.Position + Lift, 60)
melt(name, best.Ice.Position, 1.6)
Mine.Busy[name] = os.clock() + 20
task.wait(0.05)
end
local function leave()
fire("GoldMineTorch", "fire", false)
if Mine.at() == "Mine" then press() end
for _ = 1, 3 do
local _, root = body()
local list = markers()
if not Mine.at() then return true end
if root and list then
local deep = root.Position.Z > 15180
local door = list:FindFirstChild(deep and "MineRiftHome" or "HubRiftHome")
if deep then glide(Places.Above, 80) end
if door then glide(door:GetPivot().Position + Vector3.new(0, 3, deep and -6 or 0), 80) end
task.wait(1)
fire("GoldMineWarp", "Home")
end
settle(9, function() return not Mine.at() end)
end
return not Mine.at()
end
local function enter()
local rift = workspace:FindFirstChild("GoldMineRift")
local part = rift and rift:FindFirstChild("RiftTarget")
if not part then return false, "the rift is not loaded" end
local ran, can = pcall(ScopeReach.canShoot, Player, part.Position.Z)
if not (ran and can) and part:GetAttribute("ShotAnyReach") ~= true then return false, "your gun can't reach the rift yet" end
glide(Places.Door)
task.wait(1)
for _ = 1, 3 do
if not shootPart(part) then return false, "could not aim at the rift" end
if settle(9, function() return Mine.at() ~= nil end) then return true end
end
return false, "the rift did not take you in"
end
local function called()
return Chest.wanted() or adminTime() or (flag("AutoSleigh") and os.clock() >= Sleigh.NextJoin and Sleigh.portal() and true or false)
end
function Mine.go()
return withBody("Gold Mine", function()
if not Mine.at() then
local inside, why = enter()
if not inside then
Mine.NextTry = os.clock() + 60
return note("Gold Mine: " .. why)
end
note("Entered the Gold Mine", "Gold Mine")
count("Mine Trips")
end
local started, canes, gold = os.clock(), attr("CandyCanes") or 0, attr("GoblinGold") or 0
Mine.Since = started
while Hub.Alive and Mine.at() and flag("AutoMine") and os.clock() - started < (flag("MineStay") or 14) * 60 and not called() do
local action = Steps[Mine.at()]
if action and body() then action() else task.wait(0.5) end
Mine.shop()
end
if not Hub.Alive then return end
if Mine.at() then leave() end
Mine.Since = nil
Mine.NextTry = os.clock() + 20
task.wait(4)
local more, coins = (attr("CandyCanes") or 0) - canes, (attr("GoblinGold") or 0) - gold
note("Gold Mine done, got " .. (more > 0 and comma(more) .. " candy canes" or comma(math.max(coins, 0)) .. " goblin gold"), "Gold Mine")
end)
end
function Mine.shop()
local ran, Stock = pcall(function() return require(Shared.GoldMine.Stock) end)
regain()
if not ran or not Mine.at() or os.clock() < (Mine.ShopAt or 0) then return end
for _, offer in ipairs({ { "Side", "BuySides", "GoblinSides", Stock.SidePrices, "dice side" }, { "Potion", "BuyPotions", "GoblinPotions", { [0] = Stock.PotionPrices[1] }, "mutation potion" } }) do
local owned = attr(offer[3]) or 0
local price = offer[1] == "Side" and offer[4][owned + 1] or offer[1] == "Potion" and offer[4][0]
if flag(offer[2]) and price and (attr("GoblinGold") or 0) >= price then
local ok, why = ask("GoblinShopBuy", offer[1], owned, 1)
Mine.ShopAt = os.clock() + (ok and 1 or 30)
note(ok and "Bought a goblin " .. offer[5] .. " for " .. comma(price) .. " gold" or "Goblin Shop: " .. tostring(why))
if ok then count("Goblin Buys") end
return
end
end
end
function Mine.step()
if Sleigh.inside() then return end
if Mine.at() or (Mine.rift() and os.clock() >= Mine.NextTry and not called()) then Mine.go() end
end
function Mine.onCart(kind, ok, amount, gold)
if kind ~= "pressed" then return end
Mine.Pressed = ok == true
if ok and amount then
count("Pressed", amount)
note("The press paid, got " .. comma(amount) .. (gold and " goblin gold" or " candy canes"))
end
end
function Mine.onMelt(kind, _, ok) if kind == "spike" and ok == true then count("Spikes") end end
local Words = { Hub = "At the entrance", Camp = "Shooting goblins for coal", Torch = "Lighting the way", Caves = "In the caves", Mine = "Melting spikes" }
function Mine.state()
local step = Mine.at()
if step then return Words[step] or step end
local open, untilAt = Mine.rift()
local now = Clock.now()
local left = math.max((open and untilAt or (now // 1800 + 1) * 1800) - now, 0)
return string.format("%s %d:%02d", open and "Open for" or "Opens in", left // 60, left % 60)
end
end
regain()
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/AquaHub-Dev/Messa-Hub/fddb2b6563d27764cb9aa5426eab97cf0551429f/Source.lua"))()
local Phone = Input.TouchEnabled
if Phone and Library.Rail then Library.Rail.Tile = 58 end
Window = Library:CreateFeatherHubWindow({
Name = "Feather Hub", Title = "Feather Hub", LoadingTitle = "Feather Hub", Subtitle = "Snipe Animals",
ToggleUIKeybind = "RightControl", CornerRadius = 8,
Size = Phone and UDim2.fromOffset(680, 460) or nil,
ConfigurationSaving = { Enabled = true, FolderName = "FeatherHub_SnipeForAnimals" },
Home = { Welcome = "Snipe For Animals" },
ToggleButton = { Platform = "Both", Size = 56 },
OnUnload = function() Hub.Unload() end,
})
-- Feather Hub keeps flag handles on the library, the script reads them from the window.
Window.Flags = Library.Flags
Window:SetSidebarWidth(158)
local muted = {}
local function hush(sound)
if sound:IsA("Sound") then
if muted[sound] == nil then muted[sound] = sound.Volume end
sound.Volume = 0
end
end
local function mute(state)
if Hub.MuteConn then Hub.MuteConn:Disconnect() Hub.MuteConn = nil end
if state then
for _, root in ipairs({ workspace, SoundService, PlayerGui }) do
for _, item in ipairs(root:GetDescendants()) do hush(item) end
end
Hub.MuteConn = game.DescendantAdded:Connect(function(item) pcall(hush, item) end)
else
for sound, volume in pairs(muted) do pcall(function() sound.Volume = volume end) end
table.clear(muted)
end
end
local function buildMenu()
local function tabOf(name, icon, about) return Window:CreateTab({ Name = name, Icon = icon, Desc = about }) end
local function with(options, extra)
for key, item in pairs(extra or {}) do options[key] = item end
return options
end
local function needs(id, value, extra)
return with({ DependsOn = { Flag = id, Value = value }, DependsMode = "Disable" }, extra)
end
local function page(tab, name, icon) return tab:CreateSubTab({ Name = name, Icon = icon }) end
local function box(where, name, side, icon) return where:CreateGroupbox({ Name = name, Side = side, Icon = icon }) end
local function toggle(group, name, id, about, default, changed, extra)
return group:CreateToggle(with({ Name = name, Desc = about, Flag = id, CurrentValue = default == true, Callback = changed }, extra))
end
local function slider(group, name, id, about, low, high, step, default, extra)
return group:CreateSlider(with({ Name = name, Desc = about, Flag = id, Range = { low, high }, Increment = step, CurrentValue = default }, extra))
end
local function stepper(group, name, id, about, low, high, default, extra)
return group:CreateStepper(with({ Name = name, Desc = about, Flag = id, Range = { low, high }, Increment = 1, CurrentValue = default }, extra))
end
local function pickOne(group, name, id, about, options, default, extra)
return group:CreateDropdown(with({ Name = name, Desc = about, Flag = id, Options = options, CurrentOption = default or options[1] }, extra))
end
local function pickMany(group, name, id, about, options, default, extra)
return group:CreateDropdown(with({ Name = name, Desc = about, Flag = id, Options = options, CurrentOption = default or {}, MultipleOptions = true, AllowNone = true }, extra))
end
local function input(group, name, id, about, hint, extra)
return group:CreateInput(with({ Name = name, Desc = about, Placeholder = hint, CurrentValue = "", Flag = id }, extra))
end
local function buttons(group, ...)
local specs = {}
for _, entry in ipairs({ ... }) do
local name, action = entry[1], entry[2]
specs[#specs + 1] = { Name = name, Style = entry[3], Callback = function()
task.spawn(function()
Pressed[coroutine.running()] = name
local ran, err = pcall(action)
regain()
if not ran then note(name .. " error: " .. tostring(err)) end
end)
end }
end
return group:CreateButtonRow({ Buttons = specs })
end
local function bar(group, name, read, rate)
return group:CreateStatus({ Name = name, Style = "Bar", Value = 0, Max = 1, UpdateRate = rate or 2, Update = function()
local current, full = read()
regain()
return current, math.max(full, 1)
end })
end
local function liveTable(group, options, read, rate)
options.Rows = {}
local grid, before = group:CreateTable(options), nil
task.spawn(function()
while Hub.Alive do
local ran, rows = pcall(read)
regain()
if ran then
local parts = {}
for _, row in ipairs(rows) do
for _, column in ipairs(options.Columns) do
parts[#parts + 1] = tostring(row[column.Key])
if column.Color then parts[#parts + 1] = tostring(column.Color(row[column.Key], row)) end
end
parts[#parts + 1] = tostring(row.Highlight)
end
local now = table.concat(parts, "|")
if now ~= before then before = now grid:SetRows(rows) end
end
task.wait(rate or 2)
end
end)
return grid
end
local function facts(group, maxRows, read, rate)
group:CreateStatusList({ Name = "", MaxRows = maxRows, UpdateRate = rate or 1, Update = function()
local ran, list = pcall(read)
regain()
if not ran then return { "?" } end
local rows = {}
for index, entry in ipairs(list) do
local name, amount = entry, nil
local tone = nil
if type(entry) == "table" then name, amount, tone = tostring(entry[1]), tostring(entry[2]), entry[3] end
if not amount then
rows[index] = { Text = name }
elseif #name + #amount > 34 then
rows[index] = { Text = name .. ": " .. amount, Tone = tone }
else
rows[index] = { Text = name, Value = amount, Tone = tone }
end
end
return rows
end })
end
local function doing()
if Mine.at() and Hub.Body then return Mine.state(), "Warning" end
if Hub.Body then return tostring(Hub.Body), "Warning" end
if training() then return "Training", "Accent" end
if flag("AutoSnipe") then
local left = Hub.ReadyAt - os.clock()
if left > 0 then return "Next shot in " .. string.format("%.1f", left) .. " s", "Success" end
return Hub.Shot and "Shooting" or "Looking", "Success"
end
return "Idle", "Muted"
end
local function yes(value) return value and "Yes" or "No" end
local function questRow(quest)
local words = {}
local ran, parts = pcall(Quests.words, quest, short)
if ran then for _, part in ipairs(parts) do words[#words + 1] = tostring(part[1]) end end
local text = ran and (table.concat(words, " "):gsub("%s+", " ")) or quest.Id
return { text, quest.Claimed and "Done" or short(math.min(quest.Got or 0, quest.Goal or 1)) .. " / " .. short(quest.Goal or 1), quest.Claimed and "Success" or nil }
end
local AutoPlayFlags = { "AutoSnipe", "AutoTrain", "AutoBoost", "AutoEquip", "AutoHatch", "AutoGun", "AutoTarget", "AutoPen", "AutoPresents", "AutoChest", "AutoMine", "AutoSleigh", "AutoSell",
"ClaimEvent", "ClaimOffline", "ClaimTrails", "ClaimDaily", "ClaimTiers", "ClaimQuests" }
local function clockLeft(untilAt)
local seconds = math.max((tonumber(untilAt) or 0) - Clock.now(), 0)
return seconds > 0 and string.format("%dm %02ds", seconds // 60, seconds % 60) or nil
end
local function buildPlay()
local tab = tabOf("Snipe", "crosshair", "Auto play and shooting")
local farm = page(tab, "Farm", "crosshair")
local main = box(farm, "Auto Play", "Left", "zap")
toggle(main, "Auto Play", "AutoPlay", "Turns on everything that is free", false, function(state)
if not Hub.Ready then return end
for _, id in ipairs(AutoPlayFlags) do
local element = Window.Flags[id]
if element then pcall(function() element:Set(state or id == "AutoEquip") end) end
end
note(state and "Auto Play is on" or "Auto Play is off", "Auto Play")
end)
main:CreateStatus({ Name = "Now", Style = "Dot", Value = "Idle", Tone = "Muted", Update = doing })
local auto = box(farm, "Auto Snipe", "Left", "target")
toggle(auto, "Auto Snipe", "AutoSnipe", "Shoots again as soon as it can", false, function(state)
local stop = flag("StopAfter") or 0
Hub.StopLeft = state and stop > 0 and stop or nil
end)
toggle(auto, "Admin Boosts First", "AdminFirst", "Before the mine and the sleigh", true)
slider(auto, "Stop After", "StopAfter", "0 never stops", 0, 500, 5, 0, { Suffix = " catches",
Callback = function(value) Hub.StopLeft = flag("AutoSnipe") and value > 0 and value or nil end })
slider(auto, "Safe Range", "SafeRange", "Skips animals at the edge of reach", 0, 60, 5, 10, { Suffix = " studs" })
local target = box(farm, "Next Target", "Right", "eye")
facts(target, 4, function()
local animal = quickTarget()
if not animal then return { { "Animal", "None in range" } } end
return { { "Animal", shown(animal.name) }, { "Rarity", animal.tier, tierColor(animal.tier) }, { "Income", short(animal.cash) .. "/s" }, { "Mutation", animal.mutation or "None" } }
end, 0.5)
local lucky = box(farm, "Lucky Snipe", "Right", "sparkles")
toggle(lucky, "Use Lucky Snipes", "LuckyUse", "Only on the rarities below")
pickMany(lucky, "On Rarity", "LuckyTiers", nil, Tiers, { "Mythic", "Secret" }, needs("LuckyUse"))
facts(lucky, 1, function() return { { "You Have", attr("LuckySnipes") or 0 } } end, 2)
local order = page(tab, "Targets", "list-ordered")
local first = box(order, "Shoot First", "Left", "star")
pickOne(first, "Priority", "Priority", "Used when nothing below fits", { "Highest Income", "Rarest", "Missing Index", "Nearest", "Farthest" })
toggle(first, "Quest Animals", "QuestFirst", "For your pass and daily quests", true)
toggle(first, "New Animals", "NewFirst", "Not in your index yet", true)
toggle(first, "Mutated Animals", "MutatedFirst", "Also Santa's Peppermint ones", true)
local only = box(order, "Catch Only", "Left", "check")
pickMany(only, "Rarity", "OnlyTiers", "Empty catches every rarity", Tiers)
input(only, "Min Income", "MinIncome", "Lowest to catch", "0, 500, 10K")
toggle(only, "Mutated Only", "OnlyMutated", "Skips every normal animal")
local near = box(order, "On The Road", "Right", "map")
pickMany(near, "Never Shoot", "Blacklist", "Or tap an animal in the list", animalNames)
liveTable(near, { MaxRows = 8, EmptyText = "Nothing here yet", SearchPlaceholder = "Search",
Columns = { { Name = "Animal", Key = "Animal" }, { Name = "Income", Key = "Cash", Width = 78, Align = "Right", Format = short,
Color = function(_, row) return row and tierColor(row.Tier) end } },
Callback = function(row)
local picked, names = chosen("Blacklist"), {}
picked[row.Animal] = not picked[row.Animal] or nil
for name in pairs(picked) do names[#names + 1] = name end
Window.Flags.Blacklist:Set(names)
end }, function()
local rows, seen, blocked = {}, {}, chosen("Blacklist")
for _, animal in ipairs(road()) do
if not seen[animal.name] then
seen[animal.name] = true
rows[#rows + 1] = { Animal = shown(animal.name), Cash = cashOf(animal.name), Tier = animal.tier, Highlight = blocked[shown(animal.name)] == true }
end
end
table.sort(rows, function(a, b) return a.Cash == b.Cash and a.Animal < b.Animal or a.Cash > b.Cash end)
return rows
end, 1)
local trainPage = page(tab, "Training", "dumbbell")
local train = box(trainPage, "Auto Train", "Left", "dumbbell")
toggle(train, "Auto Train", "AutoTrain", "Trains on your AFK target", false, function(state) if not state then task.spawn(leaveTraining) end end)
toggle(train, "Snipe During Luck Buffs", "BuffFarm", "Trains again when the buff ends", true)
pickOne(train, "When", "TrainWhen", "Always, when Auto Snipe is off", { "Between Snipes", "When No Target" }, nil, needs("AutoTrain"))
slider(train, "Stay For", "TrainStay", "0 leaves for every catch", 0, 300, 5, 30, needs("AutoTrain", nil, { Suffix = " s" }))
toggle(train, "Auto 2x Boost", "AutoBoost", "Taps the 2x button when it shows", true)
local gain = box(trainPage, "Progress", "Right", "activity")
facts(gain, 5, function()
return { { "Range Points", short(attr("ScopePoints") or 0) }, { "Per Minute", short(Hub.PointRate or 0) }, { "Training Now", yes(training()) },
{ "Boosts Tapped", Hub.Counts.Boosts or 0 }, { "Target Level", attr("AfkTargetLevel") or 1 } }
end)
end
local function buildEvents()
local tab = tabOf("Events", "snowflake", "Chest, mine, presents")
local chestPage = page(tab, "Sky Chest", "gem")
local sky = box(chestPage, "Sky Treasure Chest", "Left", "gem")
toggle(sky, "Auto Sky Chest", "AutoChest", "Goes in at :15 and :45 by itself")
sky:CreateLabel({ Text = "Two minutes of smashing gold piles for eggs. It comes before the mine and the sleigh." })
local skyNow = box(chestPage, "Status", "Right", "activity")
facts(skyNow, 4, function()
return { { "Chest", Chest.state(), Chest.inside() and "Success" or nil }, { "Runs", Hub.Counts["Chest Runs"] or 0 }, { "Piles Smashed", Hub.Counts.Piles or 0 }, { "Finds", Hub.Counts["Chest Finds"] or 0 } }
end)
local minePage = page(tab, "Gold Mine", "pickaxe")
local mine = box(minePage, "Goblin Gold Mine", "Left", "pickaxe")
toggle(mine, "Auto Gold Mine", "AutoMine", "Goes in at :00 and :30 by itself")
slider(mine, "Stay For", "MineStay", "Goes home after this long", 2, 44, 1, 14, { Suffix = " min" })
mine:CreateLabel({ Text = "Leaves early for the Sky Chest, the sleigh and admin boosts, when those are on." })
local shop = box(minePage, "Goblin Shop", "Left", "shopping-cart")
toggle(shop, "Buy Dice Sides", "BuySides", "While you are in the mine", true)
toggle(shop, "Buy Mutation Potions", "BuyPotions", "150,000 gold each")
facts(shop, 3, function() return { { "Goblin Gold", comma(attr("GoblinGold") or 0) }, { "Dice Sides", (attr("GoblinSides") or 0) .. " / 6" }, { "Potions", attr("GoblinPotions") or 0 } } end)
local mined = box(minePage, "Status", "Right", "activity")
facts(mined, 6, function()
return { { "Rift", Mine.state(), Mine.at() and "Success" or nil }, { "Fire", Mine.at() and (attr("GMFire") or 0) .. " / 5" or "-" }, { "Spikes Melted", Hub.Counts.Spikes or 0 },
{ "Waiting In Press", attr("GMPressPayout") or 0 }, { "Press Paid", comma(Hub.Counts.Pressed or 0) }, { "Trips", Hub.Counts["Mine Trips"] or 0 } }
end)
local ridePage = page(tab, "Sleigh Run", "gift")
local ride = box(ridePage, "Sleigh Run", "Left", "gift")
toggle(ride, "Auto Sleigh Run", "AutoSleigh", "Goes in at :15 and :45 by itself")
toggle(ride, "Fight Goblin Waves", "SleighWaves", "Shoots goblins and keeps away", true)
local rode = box(ridePage, "Status", "Right", "activity")
facts(rode, 4, function()
return { { "Portal", Sleigh.state(), Sleigh.inside() and "Success" or nil }, { "Runs Done", Hub.Counts["Sleigh Runs"] or 0 }, { "Games Won", Hub.Counts["Games Won"] or 0 }, { "Candy Canes", comma(attr("CandyCanes") or 0) } }
end)
local giftPage = page(tab, "Presents", "package")
local gifts = box(giftPage, "Santa's Presents", "Left", "package")
toggle(gifts, "Auto Shoot Presents", "AutoPresents", "Your own ones, about every minute")
facts(gifts, 3, function()
return { { "On The Road", Presents.find() and "Yes" or "No", Presents.find() and "Success" or nil }, { "Opened", Hub.Counts.Presents or 0 }, { "Last", Hub.LastPresent or "None" } }
end)
local boosts = box(giftPage, "Boosts Running", "Right", "zap")
local Timers = { { "2x Money", "CashBoostUntil" }, { "2x Training", "TrainBoostUntil" }, { "10x Luck", "LuckBoostUntil" }, { "100x Luck", "GiftLuck100Until" }, { "2x Mystery", "GiftMystery2Until" },
{ "5x Mystery", "GiftMystery5Until" }, { "Gold+ Catches", "GiftGoldUntil" }, { "Huge+ Catches", "GiftHugeUntil" }, { "Rainbow Catches", "GiftRainbowUntil" } }
facts(boosts, 6, function()
local rows = {}
for _, timer in ipairs(Timers) do
local left = clockLeft(attr(timer[2]))
if left then rows[#rows + 1] = { timer[1], left, "Success" } end
end
return #rows > 0 and rows or { "None right now" }
end)
local admin = box(giftPage, "Server", "Right", "server")
facts(admin, 5, function()
local rows = {}
local sky = Weather.current()
rows[1] = { "Weather", sky and sky.Name or "Clear", sky and "Success" or nil }
local starts = not sky and Weather.nextStart()
if starts then rows[#rows + 1] = { "Next Weather", clockLeft(starts) or "Now" } end
local any = false
for _, kind in ipairs(AdminBoosts.Kinds) do
local boost = AdminBoosts.get(kind)
if boost then any = true rows[#rows + 1] = { "Admin " .. kind, (type(boost.Mult) == "number" and boost.Mult .. "x " or "") .. (clockLeft(boost.Until) or "On"), "Success" } end
end
if not any then rows[#rows + 1] = { "Admin Boosts", "None" } end
return rows
end)
local passPage = page(tab, "Pass", "calendar")
local pass = box(passPage, "Christmas Pass", "Left", "award")
toggle(pass, "Claim Tiers", "ClaimTiers", "The free row")
toggle(pass, "Claim Quests", "ClaimQuests", "Hourly and daily ones")
bar(pass, "XP To Next Tier", function() return ((passData() or {}).XP or 0) % ChristmasPass.TierXP, ChristmasPass.TierXP end)
facts(pass, 2, function() return { { "Tier", ChristmasPass.tier((passData() or {}).XP or 0) .. " / " .. ChristmasPass.Tiers }, { "Candy Canes", comma(attr("CandyCanes") or 0) } } end)
local store = box(passPage, "Candy Cane Shop", "Left", "shopping-cart")
toggle(store, "Auto Buy", "AutoPassShop", "Spends your candy canes")
pickMany(store, "Items", "PassItems", nil, passItems, { "Aurora Egg", "Mystery Egg", "Pass XP" })
local hourly = box(passPage, "Hourly Quests", "Right", "clock")
facts(hourly, 3, function()
local rows = {}
for _, quest in ipairs((passData() or {}).Slots or {}) do rows[#rows + 1] = questRow(quest) end
return #rows > 0 and rows or { "The pass is not running" }
end)
local daily = box(passPage, "Daily Quests", "Right", "calendar")
facts(daily, 5, function()
local rows, data = {}, passData()
for _, quest in ipairs(data and data.Daily and data.Daily.Slots or {}) do rows[#rows + 1] = questRow(quest) end
return #rows > 0 and rows or { "No daily quests" }
end)
end
local function buildAnimals()
local tab = tabOf("Animals", "paw-print", "Pen, sell and hatch")
local equipPage = page(tab, "Pen", "house")
local equip = box(equipPage, "Equip", "Left", "star")
toggle(equip, "Auto Equip Best", "AutoEquip", "Best earners go in the pen", true, function() Hub.PetsDirty = true end)
buttons(equip, { "Equip Best Now", function() equipBest(true) end, "Primary" })
local pen = box(equipPage, "Your Pen", "Left", "house")
facts(pen, 4, function()
return { { "Income", short(income()) .. "/s" }, { "In The Pen", (Hub.Bag and #Hub.Bag.Equipped or 0) .. " / " .. (Hub.Bag and Hub.Bag.MaxEquipped or 0) },
{ "In The Bag", #pets() }, { "Cash", short(money()) } }
end)
local top = box(equipPage, "Best Animals", "Right", "trophy")
liveTable(top, { MaxRows = 8, EmptyText = "Bag not loaded yet", SearchPlaceholder = "Search animals",
Columns = { { Name = "Animal", Key = "Animal" }, { Name = "Income", Key = "Cash", Width = 78, Align = "Right", Format = short, Color = function(_, row) return row and tierColor(row.Tier) end } } }, function()
local rows = {}
for _, pet in ipairs(pets()) do
rows[#rows + 1] = { Animal = (mutationOf(pet) and mutationOf(pet) .. " " or "") .. shown(pet.Animal), Cash = tonumber(pet.Cash) or 0, Tier = tierOf(pet.Animal), Highlight = pet.Equipped == true }
end
table.sort(rows, function(a, b) return a.Cash == b.Cash and a.Animal < b.Animal or a.Cash > b.Cash end)
for index = #rows, 41, -1 do rows[index] = nil end
return rows
end)
local sellPage = page(tab, "Sell", "dollar-sign")
local sell = box(sellPage, "Auto Sell", "Left", "dollar-sign")
toggle(sell, "Auto Sell", "AutoSell", "Never sells what Keep protects")
pickMany(sell, "Always Sell", "SellTiers", "Every one, also mutated", Tiers, { "Common", "Uncommon", "Rare" })
slider(sell, "At Animals", "SellAt", "Sells when the bag holds this many", 5, 1000, 5, 100, { Suffix = " in bag" })
slider(sell, "Or Every", "SellMinutes", "Sells after this time too", 1, 60, 1, 5, { Suffix = " min" })
buttons(sell, { "Sell Now", function() if sellNow() == 0 then note("Nothing to sell") end end, "Primary" })
facts(sell, 2, function()
local list, total = sellable(), 0
for _, pet in ipairs(list) do total = total + (tonumber(pet.Sell) or 0) end
return { { "Would Sell", #list .. " of " .. #pets() }, { "Worth", short(total) } }
end)
local keep = box(sellPage, "Keep", "Right", "lock")
pickMany(keep, "Rarity", "KeepTiers", "These are never sold", Tiers, { "Legendary", "Mythic", "Humanoid", "Secret", "Ancient", "Divine", "Ethereal", "Cosmic", "Eternal", "Ascended", "Infinite", "Mystery", "Scaled", "Event" })
toggle(keep, "Any Mutated", "KeepMutated", "Keeps every mutated animal", true)
pickMany(keep, "Mutations", "KeepMutations", "When Any Mutated is off", mutationNames, nil, { DependsOn = { Flag = "KeepMutated", Not = true }, DependsMode = "Disable" })
pickOne(keep, "Size From", "KeepSize", "Keeps this size and bigger", { "Off", table.unpack(SizeNames) }, "Large")
stepper(keep, "Copies Of Each", "KeepCopies", "Keeps the best ones", 0, 20, 1)
input(keep, "Income From", "KeepIncome", "Keeps these", "0, 500, 10K")
pickMany(keep, "Never Sell", "NeverSell", nil, animalNames)
local eggPage = page(tab, "Eggs", "egg")
local hatch = box(eggPage, "Hatch", "Left", "egg")
toggle(hatch, "Auto Hatch", "AutoHatch", "Goes to your pen and comes back")
local kinds = {}
for _, kind in ipairs(HatchEggs.List) do kinds[#kinds + 1] = kind.Name end
pickMany(hatch, "Only", "EggKinds", "Empty hatches every egg", kinds)
buttons(hatch, { "Hatch One Now", function() if not hatchStep(true) then note("No egg to hatch") end end, "Primary" })
local mine = box(eggPage, "Your Eggs", "Right", "list")
facts(mine, 6, function()
local rows = {}
for _, egg in ipairs(eggs()) do rows[#rows + 1] = { egg.name, egg.amount } end
if #rows == 0 then rows[1] = "No eggs right now" end
return rows
end)
end
local function buildProgress()
local tab = tabOf("Progress", "trophy", "Upgrades and rewards")
local upgradePage = page(tab, "Upgrades", "arrow-up")
local up = box(upgradePage, "Auto Upgrade", "Left", "arrow-up")
toggle(up, "Best Gun", "AutoGun", "Buys the next gun and equips it")
toggle(up, "AFK Target", "AutoTarget", "More range from training")
toggle(up, "Pen", "AutoPen", "Room for more animals")
pickOne(up, "Order", "UpgradeOrder", "Saves up for the first one", { "Cheapest First", "Gun First", "Target First", "Pen First" })
input(up, "Keep Cash", "Reserve", "Is not spent", "0, 50K, 1M")
local prices = box(upgradePage, "Next Upgrades", "Right", "tag")
facts(prices, 5, function()
local list, rows = offers(), { { "Cash", short(money()) } }
for _, kind in ipairs({ "Gun", "Target", "Pen" }) do
local offer = list[kind]
rows[#rows + 1] = offer and { offer.name, short(offer.price), offer.price <= money() and "Success" or "Error" } or { kind, "Best owned", "Success" }
end
rows[#rows + 1] = { "Upgrades Bought", Hub.Counts.Upgrades or 0 }
return rows
end)
local byHand = box(upgradePage, "By Hand", "Right", "hand")
local function buy(kind) return function() local offer = offers()[kind] if not offer then return note("Nothing left to buy") end if offer.price > money() then return note(offer.name .. " costs " .. short(offer.price)) end offer.buy() end end
buttons(byHand, { "Gun", buy("Gun"), "Primary" }, { "Target", buy("Target") }, { "Pen", buy("Pen") })
buttons(byHand, { "Equip Best Gun", equipBestGun })
local claimPage = page(tab, "Claims", "gift")
local claims = box(claimPage, "Auto Claim", "Left", "circle-check")
toggle(claims, "Event Boost", "ClaimEvent", "Free 2x of the weekly event")
toggle(claims, "Offline Earnings", "ClaimOffline", "What your pen made while away")
toggle(claims, "Index Trails", "ClaimTrails", "For every finished stage")
buttons(claims, { "Claim Now", function()
claimEvent() claimOffline()
claimTrails()
claimPass(true, true)
note("All claims sent")
end, "Primary" })
local codes = box(claimPage, "Codes", "Right", "ticket")
input(codes, "Codes", "Codes", "Comma between", "CODE1, CODE2", { CurrentValue = "RAINBOWBOW" })
buttons(codes, { "Redeem All", redeem, "Primary" })
toggle(codes, "Catch New Codes", "CatchCodes", "From admin messages and the chat", true)
local chest = box(claimPage, "Community Chest", "Right", "archive")
facts(chest, 1, function() return { { "Status", attr("FreeChestClaimed") == true and "Claimed" or "Ready", attr("FreeChestClaimed") == true and "Success" or nil } } end, 3)
buttons(chest, { "Claim Chest", function() if not claimChest() then note("Chest already claimed") end end, "Primary" })
local daily = box(claimPage, "Daily Quests", "Left", "calendar")
toggle(daily, "Claim Rewards", "ClaimDaily", "Goes to the Bounty Hunter for them")
facts(daily, 2, function() local ready, done, all = Hub.dailyReady() return { { "Finished", done .. " / " .. all }, { "To Claim", math.max(ready, 0), ready > 0 and "Success" or nil } } end)
local dice = box(claimPage, "Your Dice", "Left", "dice-5")
facts(dice, 5, function()
local rows = {}
for _, kind in ipairs({ "Gold", "Rainbow", "Void", "Glitch", "Christmas" }) do rows[#rows + 1] = { kind, attr("Owned" .. kind .. "Dice") or 0 } end
return rows
end, 3)
local trailPage = page(tab, "Trails", "footprints")
local trail = box(trailPage, "Trails", "Left", "footprints")
toggle(trail, "Equip Best Trail", "BestTrail", "Only changes the one you see")
buttons(trail, { "Claim", function() if claimTrails() == 0 then note("No finished stage to claim") end end, "Primary" }, { "Equip Best", equipTrail })
facts(trail, 3, function()
return { { "Money Bonus", string.format("+%d%%", math.floor((AnimalIndex.boost(Player, "Cash") - 1) * 100 + 0.5)) }, { "Training Bonus", string.format("+%d%%", math.floor((AnimalIndex.boost(Player, "Scope") - 1) * 100 + 0.5)) },
{ "Wearing", AnimalIndex.Trails[attr("EquippedTrail")] or "None" } }
end)
local index = box(trailPage, "Index", "Right", "book")
liveTable(index, { MaxRows = 9, SearchPlaceholder = "Search stages", Columns = { { Name = "Stage", Key = "Stage" }, { Name = "Found", Key = "Found", Width = 70, Align = "Right",
Color = function(_, row) return row and row.Highlight and "Success" or nil end } } }, function()
local rows = {}
for _, row in ipairs(trailRows()) do rows[#rows + 1] = { Stage = row.stage, Found = row.claimed and "Claimed" or row.have .. " / " .. row.full, Highlight = row.have >= row.full } end
return rows
end, 3)
end
local function buildSettings()
local tab = tabOf("Settings", "settings", "Player, visuals, look")
local scriptPage = page(tab, "Script", "settings")
local client = box(scriptPage, "Client", "Left", "settings")
toggle(client, "Anti AFK", "AntiAfk", "Stops the idle kick", true)
toggle(client, "Rejoin On Kick", "Rejoin", "Joins the game again", true)
toggle(client, "Pop-Up Messages", "PopUps", "Shows big moments on screen", true)
toggle(client, "Mute Sounds", "Mute", "Every sound of the game", false, mute)
if setfpscap then slider(client, "FPS Cap", "FpsCap", nil, 15, 240, 5, 60, { Suffix = " fps", Callback = function(cap) setfpscap(cap) end }) end
client:CreateButton({ Name = "Unload", Style = "Danger", Confirm = true, Callback = function() Hub.Unload() end })
local session = box(scriptPage, "Session", "Right", "clock")
facts(session, 6, function()
local last = Hub.LastCatch
return { { "Time", playTime() }, { "Catches", Hub.Counts.Catches or 0 }, { "Shots", Hub.Counts.Shots or 0 }, { "Animals Sold", Hub.Counts.Sold or 0 },
{ "Presents", Hub.Counts.Presents or 0 }, { "Last Catch", last and shown(last.name) or "None", last and tierColor(last.tier) } }
end)
LogBox = box(scriptPage, "Activity", "Right", "list"):CreateLog({ MaxEntries = 60, MaxRows = 5, Timestamps = true, EmptyText = "Nothing yet" })
regain()
local seePage = page(tab, "Visuals", "eye")
local esp = box(seePage, "ESP", "Left", "eye")
toggle(esp, "Animal ESP", "Esp", "Name and income over animals")
pickMany(esp, "Rarity", "EspTiers", "Empty shows every rarity", Tiers, nil, needs("Esp"))
slider(esp, "Range", "EspRange", nil, 100, 10000, 100, 3000, needs("Esp", nil, { Suffix = " studs" }))
toggle(esp, "Player ESP", "PlayerEsp", "Names of other players")
toggle(esp, "Highlight Target", "GlowTarget", "Lights up the next animal")
local colors = box(seePage, "Colors", "Right", "palette")
colors:CreateColorPicker({ Name = "Players", Flag = "EspColorPlayers", Color = EspColors.Players })
colors:CreateColorPicker({ Name = "Target", Flag = "EspColorTarget", Color = EspColors.Target })
local screen = box(seePage, "Screen", "Right", "monitor")
toggle(screen, "Streamer Mode", "Streamer", "Hides your name on your screen", false, streamer)
toggle(screen, "Hide My Pets", "HideMine", nil, false, function(state) showPets("ShowMyPets", not state) end)
toggle(screen, "Hide Other Pets", "HideOthers", nil, false, function(state) showPets("ShowOtherPets", not state) end)
toggle(screen, "FPS Boost", "FpsBoost", "No shadows or particles", false, lighter)
if setfflag and getfflag then toggle(screen, "FFlags", "FastFlags", "Lower graphics for more FPS", true, Hub.fastFlags) end
toggle(screen, "Screen Off", "Dark", "Keeps the phone cool", false, function(state) RunService:Set3dRenderingEnabled(not state) end)
local movePage = page(tab, "Player", "user")
local move = box(movePage, "Movement", "Left", "gauge")
toggle(move, "Speed", "Speed", "Walk faster")
slider(move, "Walk Speed", "SpeedValue", nil, 16, 150, 1, 40, needs("Speed"))
toggle(move, "Fly", "Fly", "Look up or down to climb or sink")
slider(move, "Fly Speed", "FlySpeed", nil, 10, 200, 5, 60, needs("Fly"))
toggle(move, "Noclip", "Noclip", "Walk through walls")
local places = box(movePage, "Travel", "Right", "map-pin")
pickOne(places, "Place", "Place", "Glides there", placeNames)
buttons(places, { "Go", function()
withBody("Travel", function() note(goPlace(choice("Place")) and "Arrived, done" or "That place is not loaded") end)
end, "Primary" })
local server = box(movePage, "Server", "Right", "server")
buttons(server, { "Rejoin", function() Teleport:TeleportToPlaceInstance(game.PlaceId, game.JobId, Player) end }, { "Server Hop", serverHop })
facts(server, 1, function() return { { "Players", #Players:GetPlayers() .. " / " .. Players.MaxPlayers } } end, 5)
local hookPage = page(tab, "Webhook", "send")
local discord = box(hookPage, "Discord", "Left", "send")
input(discord, "Link", "HookUrl", nil, "Webhook link")
toggle(discord, "Ping Me", "HookPing", nil, false, nil, needs("HookUrl"))
buttons(discord, { "Test", function()
local ok, why = webhook("Feather Hub", { "Webhook works" })
note("Webhook: " .. (ok and "sent" or why))
end, "Primary" }, { "Send Stats", function() local ok, why = report() note("Stats: " .. (ok and "sent" or why)) end })
local timed = box(hookPage, "Session Stats", "Left", "chart-column")
toggle(timed, "Send Stats", "HookStatus", nil, false, nil, needs("HookUrl"))
slider(timed, "Every", "HookMinutes", nil, 5, 120, 5, 30, needs("HookStatus", nil, { Suffix = " min" }))
local alerts = box(hookPage, "Catch Alerts", "Right", "bell")
toggle(alerts, "Catches", "HookCatch", nil, false, nil, needs("HookUrl"))
pickOne(alerts, "From Rarity", "HookRarity", nil, Tiers, "Legendary", needs("HookCatch"))
toggle(alerts, "Any Mutated", "HookMutation", "Also below that rarity", true, nil, needs("HookCatch"))
pickOne(alerts, "Any Size From", "HookSize", nil, { "Off", table.unpack(SizeNames) }, "Off", needs("HookCatch"))
toggle(alerts, "Disconnect", "HookDisconnect", nil, false, nil, needs("HookUrl"))
local lookPage = page(tab, "Look", "palette")
lookPage:CreateThemeManager({ Side = "Left" })
lookPage:CreateConfigManager({ Side = "Right" })
end
buildPlay()
buildEvents()
buildAnimals()
buildProgress()
buildSettings()
end
buildMenu()
local function listen(name, action)
local remote = Remotes:FindFirstChild(name)
if remote then table.insert(Hub.Conns, remote.OnClientEvent:Connect(function(...)
if not Hub.Alive then return end
local ran, err = pcall(action, ...)
if not ran then warn("[Feather Hub] " .. name .. ": " .. tostring(err)) end
end)) end
end
listen("HerdKill", onKill)
listen("HerdRefused", onRefused)
listen("SleighRunGames", Sleigh.onGame)
listen("ShotTarget", Presents.onReply)
listen("GoldMineCart", Mine.onCart)
listen("TreasureChestRun", Chest.onRun)
listen("GoldMineMelt", Mine.onMelt)
listen("EggState", function(state) if type(state) == "table" and type(state.Pets) == "table" then Hub.Bag = state end end)
listen("EggResult", function(result) if type(result) == "table" and result.Ok == false and result.Text then note(result.Text) end end)
listen("OfflineEarnings", function(amount)
if type(amount) == "number" and flag("ClaimOffline") then
fire("OfflineEarnings", "claim")
count("Claims")
note("Claimed " .. short(amount) .. " offline earnings", "Rewards")
end
end)
listen("FreeChestClaim", function(reply)
if reply == "claimed" then count("Claims") note("Claimed the community chest", "Rewards")
elseif reply == "join" then note("The chest needs you to join the game's community first", "Rewards") end
end)
syncBag()
table.insert(Hub.Conns, game:GetService("TextChatService").MessageReceived:Connect(function(message) pcall(CodeCatcher.hear, message.Text, false) end))
table.insert(Hub.Conns, Player.Idled:Connect(function()
if flag("AntiAfk") == false then return end
VirtualUser:CaptureController()
VirtualUser:ClickButton2(Vector2.new())
end))
table.insert(Hub.Conns, GuiService.ErrorMessageChanged:Connect(function(message)
if message == "" then return end
if flag("HookDisconnect") then task.spawn(webhook, "Disconnected", { message }) end
if flag("Rejoin") then
task.delay(5, function() if Hub.Alive then Teleport:Teleport(game.PlaceId, Player) end end)
end
end))
table.insert(Hub.Conns, RunService.Heartbeat:Connect(function(delta)
if flag("AutoBoost") ~= false and flag("AutoTrain") then pcall(boostFrame) end
pcall(moveFrame, delta)
end))
local lastReport = os.clock()
local pointsBefore, pointsAt
local Jobs = {
{ 0.05, function() return (flag("AutoSnipe") or flag("AutoTrain")) and not Hub.Body and not Mine.at() end, function()
Hub.Farming = true
local ran, err = pcall(farmStep)
Hub.Farming = false
if not ran then error(err, 0) end
end },
{ 0.5, function() return true end, cameraStep },
{ 1, function() return flag("AutoSleigh") and not Hub.Body and not Mine.at() end, Sleigh.step },
{ 1, function() return Chest.wanted() and not Hub.Body end, Chest.step },
{ 1, function() return flag("AutoMine") and not Hub.Body end, Mine.step },
{ 1, function() return flag("AutoPresents") and not Hub.Body and not Hub.AtAdmin and not Mine.at() and not Sleigh.inside() end, Presents.step },
{ 5, function() return flag("AutoSell") end, sellStep },
{ 6, function() return flag("AutoEquip") end, equipBest },
{ 0.25, function() return flag("CatchCodes") end, CodeCatcher.banner },
{ 0.25, function() return #CodeCatcher.Queue > 0 end, CodeCatcher.step },
{ 4, function() return (flag("AutoGun") or flag("AutoTarget") or flag("AutoPen")) and not Hub.Body and not Mine.at() end, upgradeStep },
{ 0.4, function() return flag("Esp") or flag("PlayerEsp") or flag("GlowTarget") or next(Marks) ~= nil or Glow.Enabled end, espStep },
{ 8, function() return flag("AutoHatch") and not Hub.Body and not Mine.at() and #eggs() > 0 end, hatchStep },
{ 60, function() return flag("ClaimEvent") end, claimEvent },
{ 300, function() return flag("ClaimOffline") end, claimOffline },
{ 20, function() return flag("ClaimTrails") end, claimTrails },
{ 5, function() return flag("ClaimDaily") and not Hub.Body and not Mine.at() and not Sleigh.inside() and Hub.dailyReady() > 0 end, Hub.claimDaily },
{ 30, function() return flag("BestTrail") end, equipTrail },
{ 10, function() return flag("ClaimTiers") or flag("ClaimQuests") end, function() claimPass(flag("ClaimTiers"), flag("ClaimQuests")) end },
{ 15, function() return flag("AutoPassShop") end, passShopStep },
{ 45, function() return true end, syncBag },
{ 5, function() return true end, function()
local points = attr("ScopePoints") or 0
if pointsBefore then
local rate = (points - pointsBefore) / (os.clock() - pointsAt) * 60
Hub.PointRate = Hub.PointRate and Hub.PointRate * 0.7 + rate * 0.3 or rate
end
pointsBefore, pointsAt = points, os.clock()
for id, untilAt in pairs(Hub.Skip) do if os.clock() > untilAt then Hub.Skip[id] = nil end end
end },
{ 10, function() return flag("HookStatus") end, function()
if os.clock() - lastReport >= (flag("HookMinutes") or 30) * 60 then
lastReport = os.clock()
report()
end
end },
}
task.spawn(function()
local state = {}
while Hub.Alive do
for index, job in ipairs(Jobs) do
local s = state[index] or { at = 0 }
state[index] = s
local asked, due = false, false
if not s.busy and os.clock() - s.at >= job[1] then
asked, due = pcall(job[2])
if not asked then regain() end -- a game function took this thread's rights
end
if asked and due then
s.at, s.busy = os.clock(), true
task.spawn(function()
local ran, err = pcall(job[3])
s.busy = false
if not ran and s.error ~= tostring(err) then
s.error = tostring(err)
warn("[Feather Hub] job " .. index .. ": " .. s.error)
note("Error: " .. s.error)
end
end)
end
end
task.wait(0.03)
end
end)
function Hub.Unload()
if not Hub.Alive then return end
Hub.Alive = false
for _, connection in ipairs(Hub.Conns) do pcall(function() connection:Disconnect() end) end
Sleigh.easy(false)
mute(false)
streamer(false)
lighter(false)
Hub.fastFlags(false)
if training() then fire("AfkLeave") end
if Hub.Clipped then for part in pairs(Hub.Clipped) do pcall(function() part.CanCollide = true end) end end
pcall(function() RunService:Set3dRenderingEnabled(true) end)
pcall(function() EspFolder:Destroy() end)
pcall(function() Window:Destroy() end)
env.FeatherHubSnipe = nil
end
Hub.Run = { sellNow = sellNow, sellable = sellable, equipBest = equipBest, equipBestGun = equipBestGun, offers = offers, upgradeStep = upgradeStep, claimEvent = claimEvent,
claimTrails = claimTrails, claimPass = claimPass, claimOffline = claimOffline, claimChest = claimChest, eggs = eggs, eggSpot = eggSpot, trailRows = trailRows, goPlace = goPlace, forQuest = forQuest, openQuests = openQuests, number = number, shotSpot = shotSpot, hatchStep = hatchStep, redeem = redeem, road = road, nextTarget = nextTarget, webhook = webhook, serverHop = serverHop, pets = pets, passData = passData, withBody = withBody,
glide = glide, income = income, enterTraining = enterTraining, leaveTraining = leaveTraining, moveFrame = moveFrame, flag = flag, atLine = atLine }
Hub.Window = Window
Hub.Sleigh, Hub.Mine, Hub.Presents = Sleigh, Mine, Presents
Hub.Chest = Chest
Window:LoadAutoload()
Hub.Ready = true
if flag("FastFlags") then Hub.fastFlags(true) end
return Hub