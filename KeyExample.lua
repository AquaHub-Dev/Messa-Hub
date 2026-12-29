-- Key window, then the hub: the pigeon flies off with the key and drops a
-- feather, which lands in the loading screen's logo and starts it filling.
-- Test key: FEATHER-TEST
local BASE = "https://raw.githubusercontent.com/AquaHub-Dev/Messa-Hub/main/"
local KeyUI = loadstring(game:HttpGet(BASE .. "KeyUI.lua"))()

KeyUI.new({
    SaveKey = false, -- so the intro plays every time while you test
    -- Demo check only. A real script asks its key server here.
    Verify = function(key)
        return key == "FEATHER-TEST", "That key is not valid."
    end,
    OnSuccess = function()
        loadstring(game:HttpGet(BASE .. "Example.lua"))()
    end,
    GetKeyLink = "https://example.com/getkey",
    DiscordLink = "discord.gg/example",
})
