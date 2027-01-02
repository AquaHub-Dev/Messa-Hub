-- Feather Hub: the script people run. Key window first, then the hub.
local CONFIG = {
    -- Keys written here can be read by anyone. Swap checkKey for a call to a key server before a real release.
    Keys = { "1" },
    GetKeyLink = nil, -- text; the Get key button shows once this is set
    DiscordLink = nil, -- text; the Discord button shows once this is set

    -- PlaceId -> file in this repo. Every other game gets Hub.lua.
    Games = {
        [4924922222] = "games/Brookhaven.lua", -- Brookhaven RP
    },
}

local BASE = "https://raw.githubusercontent.com/AquaHub-Dev/Messa-Hub/main/"

local function fetch(file)
    local lastError
    for attempt = 1, 3 do
        local ok, source = pcall(game.HttpGet, game, BASE .. file)
        if ok and type(source) == "string" and source ~= "" then
            local chunk, problem = loadstring(source, "FeatherHub/" .. file)
            if chunk then
                return chunk
            end
            lastError = problem
        else
            lastError = source
        end
        task.wait(attempt)
    end
    error("[FeatherHub] could not load " .. file .. ": " .. tostring(lastError), 0)
end

local function checkKey(key)
    if table.find(CONFIG.Keys, key) then
        return true
    end
    return false, "That key is not valid."
end

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local KeyUI = fetch("KeyUI.lua")()
KeyUI.new({
    Verify = checkKey,
    OnSuccess = function()
        fetch(CONFIG.Games[game.PlaceId] or "Hub.lua")()
    end,
    GetKeyLink = CONFIG.GetKeyLink,
    DiscordLink = CONFIG.DiscordLink,
})
