-- Feather Hub key window. It only draws UI and calls your own Verify function.
--
-- local KeyUI = loadstring(game:HttpGet(".../KeyUI.lua"))()
-- KeyUI.new({
--     Verify = function(key) return myServerSaysYes(key), "optional message" end,
--     OnSuccess = function(key) end,
-- })
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")

local IMAGES = {
    Feather = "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",
    Key = "iVBORw0KGgoAAAANSUhEUgAAADAAAAAwCAYAAABXAvmHAAAD/klEQVR42u2YPYhcVRTH/2dmXNevEA1uNCFBjWIErQSNglgIFmph4WohkkoQI2JlSgubVCKIRhRU/CpUsLCxFBXFxg8IqBgjCaLGxMTdmOjOvPd+Fp4bD5e3ztvs7Owb2QOXe4f75r7/Oe98/M+V1mRN/t8CdIHOpIK3sO5MFPAEGNgD3ODr3qSA7/r6Wf6Rn4HrWv8lMvB7HfxfPv8C3By/ziSAHwAlUPjv2RTYkwS+BCrgnla6UEPws60M4v8AX/GvJPBnTQL4voMvgePA3ZNk+b7PyW0OABe2LmiHuE0RvgDAt8Dm1ijR0OfJUufXrVCiIfhdwBe+LhZRotM28Cld3uf7WxxwrsQ+YLufZW0J2MLBp1Q57fPmoMQg0IknRpKVEiigF0Y3t8yQVFmFjPOyn2Ep32dK4MRueTzIQXabNCANfT5mnLfCGT2fNwH7gZeS/+dGsqYWl2RmVvnvjZKulXS5pPMknZD0vaR9ZvZbUsTMSmCvpIckFZI6Pgof05IqHz1J70m6X9JJf18JrJc0dxqwGUu1eiesbwPeAY5RL78CrwE3+vPP13CbErjLqfEp31/w+SvgovAFbbm+nrqide6nUQoPrj8dQBH2BsBnIafHMZsZ5A9/7hPggppW8swUCeC3Al8GMH0HWCeDkGEiLSBnlcHP7wDeB9aNLM+HLHN+AN8PAQdwGPgAeBf4KHOrIoAvgXng3pxV5mBHlt9D9nixBvxB4MFEtMJ/ZoDHgCM1dODVxSjxyPy9BvyOmmr4sWeg+PJuFuhXeNUkkLMTwPaxUIGgwJshQ1R+MzCTLLlI0Zry9VXuNlWIiadWnNsnUJ51jmZl/+EmnVGopE9mKfK7OsVXyvo7gh8DzHl+Huqr7lYdYFuovJWvrxy1G+UHJXCX+Vz4/I2ZHWtSCc2s8op9SNJBP7P0Srt1KQzgTBRIcm4yqM9ziU40PdjMBpLms3POGbXX5AqkF/2e7W9M1l1CHE1LmsnOmV9pBZLsd2V6Pl8taUvy72Fn+jPXSNrkRK0raUHSD5mhViwLne0FK6bBPb43NeSMlEpfydLw52PppgJHeTqrwqeA60MdOF1BA/VIKfT2QCcSb9o9ljueAGybM81YiX8Ebhny/zv9UqoKShwFLh5bPxvqweM1XKgAXgBuAtYDU8AG4FbgjYyJJvfbOfZrkaDE20GJoqaBORCqNsHyCfxzq3KnkxpoD+jXA8C+B2ZZ0+AsZL3CMyE+TOOWrDN6xC1ed4OW36wdAh5YVkc16i8Rbgl2A586P4pyHPgQeBTYMC63saXEhJmV4fclki51enBS0k9mdmSx51ddgeBSXUllHakbtr/qCtTdFflAEuMCvSZtkr8BFP5UAYw2VB4AAAAASUVORK5CYII=",
    Chat = "iVBORw0KGgoAAAANSUhEUgAAADAAAAAwCAYAAABXAvmHAAAFL0lEQVR42u2ZW6iUVRTH//ubOXoswpPXE5WkoElEBCJRIEVhWUGQRBT2lARBlwcReo5CujxYPSpBkNBDUVA9lEGQBGERSWkXkuykx2s+2EWPZ2a+Xw+tTcvtnu/MzJk5+eCGjz3Mt7+11n+ttddlb+ni+H9H6DdBIBjdHG0kEULgggIAFJIKE67Vwfqa8W5NF0zog+DBCw3MlnSlpFFJCwxYQ9Lvko5IGk/W1wx4OWMAzE2KKAiwRNLdktZKWmUAhjKfTkgak/SlpI8l7QwhnHBAyn66V5X54+/VwJvAH5w/msAkcNbmZmbNMeA1YHli1YEJX7d5IbANaDlhJoEJm6tGXNdw//0FPA8Mez6DEn4dMGaMSxOokQh5FjgI7AG+Ar4DDmesMJkA/ga4se8gnPBPOGaNRPAjwHZgPbAMmJPQuBRYCWwA3gJOJe4Waf0J3Nc3EE74zcagZQyjNseBp4H5FRs+9/8S4Fm3fzzNElg/bRBxwwIPOa23nO+/ASzy6+0pUsGBYP/XkkCwAvjIgYj0J4Cb0sDRbYwXcC1w2hGOWnrKW6mdpqtCsdcu8HLGEmPASE4hHQEwJruc9iPhjb0K3oZPtPSWzJ54vWsrOIIPZoTfYu+G+lk/ub32dsYSqzoGYcQCMGThr3Sh7mvT2LQ138YSBTDPIprn+143AKL273BRJ27a23reVN1FvMed5SOQZR1lakdkm308YcQ+H3Sqd9afA/zmkiLAplxYLVICIYSm+fftSV2/IxZxA2tO/i3kaiGEM5LedT2EJK2zuewkdC51/leaKVcMvNj6L5cEK1lw0ehgzO5+/xVtyuulVg437b9Dkg4kGhkYBrPEXklnJUWXGbXnnDagHYDRxFyHQwgNc7GBA7D5pD1RjrqkhVMBiGM4IXZ6UD10xZiUdCaRY3a6qKj42I85M+Q+fgxlBJ6cCkAU8KjNMd6PAvUZcB9v5XmS5js5WtZXn6PIdgDG7IMI4Gp7Bh6FHICVZvl4AHDcKbYjAIeMWEPSLEm3DjoPJADutLlp808hhL+BwntCkSYSc5VJSZ8ZoBiJHrEPB+ZGpqDSEukDCaBPpti359VC92aajNUzVAttcLxL472y01oo1iPDwM+u+QbY1a8+oF1fYL3zAVfElcDOrvaf08TGTG2+2d7N6nMRN2S/t2d4rumlqQmm6R8TgiVwf2xq+tSRRYVtynRk7/QkvM1zgaOuqIv+2AAe7nNP/ExGUSeAK+KBQC8t5T2OKAkQgJeASxIgtYqjlGDvveCLgR1JwIgA7uopaDiTvpqUtB5E7NL22bHL7IqNWWTejdhB2Xii+Uj3sZ7OhVwUKoC9rq2kzQFuHD8AzwFrgHltaC8G1gKvWH2fO+VrAo92KnzIaS2EUALXSfrWEkeVf5eZBHNS0rikE5bJh60UvkrSXLeuaYmxbjx+lbQxhPCpJdTmdJLJk23cJzda1rtOVFjLWy09xS6tB5/frdvUKxqKdVP0AKU9NdP+rORdK+lfC+NXc0XiGUnvS9oaQtgdN2w3mg+Zph5gRNIvki43QCEjtP/2e0lfSFou6QZJIxU8j0naYzc0H4QQ9k/nhqae6Q9akm424VsmaMtpOvr6PkkfmgZ3u+umBZKusWumRe6O7HjsrUMIpzJ3ZK1+pPTo/1vN99Pblr3AC8AtaWzuJpm5073+luYufO5PhH6xQuhzEpdLVjV7X3frin4Xgbkzoes70HRtYIJMs5kQcFl68nzBCl2VoGw/oJm4ux3EAasujpkZ/wChnlMHR6HfWQAAAABJRU5ErkJggg==",
    Copy = "iVBORw0KGgoAAAANSUhEUgAAADAAAAAwCAYAAABXAvmHAAADjUlEQVR42u2Zv4sdVRTHP995s5u4GAgSjQYWEbSwsbESg3baWFgYAnZWQf8BRbDIX2CnoPZia6NBxIgSCNiIIEgCggkkMeq66wru7nvztci5MAzv+WZn7g1PyIFhdmbennvP9/w+F/7npP/6aLsCqkJrW9KsmGSx+eJkW9k1YHsiaWZ7E3gmfqdcew5ev0v6IoElqcmFyFrcX7G95bL0me1jYzShBcifAT6J71OgKeB7AmrgG+AlYDf8wqNsPpCfda5StBf3DxOAgzSQbDBs/ifgvkA9OfL3gZDChscgb+BJ4AFgFu/+BB6TtGNbh9aC7Tru5wKRgxby7xeIPKcD/b1Ya8v2ySG+UHeeNwKhWXz7VtLrGUNqFZr9BVhvvT8+lGFXgKZjJjcDkUrSNAPylmTb28C5lonuAzsAhzWfekleWIsFnSX0xOYkbQMf5OBZ90g6pbLvpCPctIQAQzbW1wmbHqXL0rxQZ9x4FcWZM4MyAZpFgtQ5Nh/MZ7bXgQf7VLo966UtSX931sknQGJq+yjwNvAq8EiG4s9x/WH7U+C8pF/nCVGPtffY/OfAcwX8fQN4A3jB9vPAjW7lOiZBTYLRW7H5vQJFXxN8HwfeDfQ1WgOhymmg/1ostNbKtPuZQnwdGbsBXra9KelaWwtDTShl6xPhtFU8HwAvAldawgzlfQy4CDwUfNaBR4FrbS3kzAOpd/hB0m+ZQuhfIcDCxFpntlkBG61hwBgN1H18tC4QOZroLRjS57ZCc6//vSuTh5J0T4BVF0DhkJOxA6hStMyJD8IR91dVA/UcjbTT9cO2n47m42dJt1dNE1UnQVxpDZwATgPfAZeBM6kGWkUBmkD2K+B6vJu2iqlZXKvpxFHlVZJ2gfOBcsqER1rPq+sDMROtJH1k+wngbJhTE7/bWXknTqlf0pu23+mE2YM0PbhbZweDw2hMqVc2dC4VIMxJ84ZSfarJVrs5JOQq5mgaLMAhN9ylaaomB/JwWMG0z4hmbGRpTx8cPnPc9m2g6lsSL+gH7geOLit9hgqQkNkCtqO1JNq+r7lzljCWjgCnWsA0wI1FndnQiRm234tzhH9sNwVPcb6M9aquusbMhQj0L8Xog8wZO5Ut28CzwI933DPfiWY6ojpl+2PbuwXQv2D7qXnoj9JAt4eNvzeBzQy8U0V8S9LVtPlsyM8TolR2XsZbmRerMvN0MdTvUSb6Fyx6cF+0ZABkAAAAAElFTkSuQmCC",
    External = "iVBORw0KGgoAAAANSUhEUgAAADAAAAAwCAYAAABXAvmHAAADdklEQVR42u2ZvY8cRRDFf29mzpz4CJCMQERk5ICQkBAJEomRHJDYEhLCDiAhw04tZBHcOYIQS/4TCAmO6OQAkVgOcO7QwfEZwN3tzjyCq7GbZXenZ+52x7aupFFrt3en6+PVq+pueMJFYyxquxywtoFGknmaRCN5/xzwbHhVGZ4X8DewI2nfttYeCduKcdP2nx4mt+P/Rfu+KhOrfay1pKbjN3vAJtAAxZz5Yg5KGuBd4D1JO6FbXS3zmKR6RQF5ETgzJImBs6lh1YJQF5Jq2+eBj4Dn4g/L8FoDJXBH0nXbxYJINMAu8NJMDrTjQXh6Y0Fk6pwkw/bWQJzupu8ZkCtf2Z7arm038dj2JMYL8bvqfxEIr9W2vwauApPwTJ2RB20E/shM6DSapaSJ7RvAlxEl9WLJxPPvJBY3Q5giNwK21XrS9vacdZuEsToj0Fr7Zni79fg+8A3woIORWka5n3zuikIpaWp7G7gCTOMdbW58DHwCfND1PhJPfBaW7se4s4qakKy3lXi4Dvzb9uWY/yk+H3TmwILqPAk4VJ0M8KgO1AM9T+TRZUm3bHeyTpXTbkRic9y6kAGbVPkzkg7t5dxRrLmVaJXf6lB+I+Y6pRhB+e2g6EWw2ZA0mSGH9HFfCLFG2MwqT3StRfROzFbo6nGCzRzlAe6F0tPQdy/pjebS6OczNPrDkNZgSZGq47HtSzG/MdRJxUiwKTI8z5hJXBwTNuMZkDSEWz3ZZpBUJ6380eBvgS+im62C/k5c+VVC6LcZHl+J8ithoYgCtq8kLXY22wR7PXzWCqFonBrblaQbtjeB38PzVY7n+x6XrKSQBQMVkq4niT3t2lBF8l8DPgQOY+N/U9J37fxaDEgiUWYes6Rt/OvAW8n3Py47hFtpKzGw/f4n9gAHwDMxjt9O92TGMhn1pBnwWNSBUwNODXiaDMgq6SfJviddiSeSbLvsOuI4ppS26+hgj21Aeuz9chSlwxV7vo6W4tUkEh5iQKt8a8Dbtn8GfqX/bU0f2Bh4gaO7gRbeysZbeyFh+zXgF44uNdoj83VLk+j3hqS7iy5Mqpnmq5B03/ZF4PuYn/Df0+p1EEu7b7i0TPmFbW2M523veRz5y/anORspdfTmrwDvA88Pobi+m8IY94HdQEI5+EC53RqOJbnrK+eAaowkzsb8qYws/wJICRZG6TTu5wAAAABJRU5ErkJggg==",
    Gamepad = "iVBORw0KGgoAAAANSUhEUgAAADAAAAAwCAYAAABXAvmHAAAD/UlEQVR42u2Yy4sdVRDGv+p7ZzIZgqIbR8eJjqKDaBB8IIoGxKyMWQhx6UacIMFFNhIC7tzMv+BzpxAEFUGDikIkipiIxJC4CBoEE3WhQuI4M/fRPzfVUhz79tyZ23fcdEHT95x7Hl/VqaqvTkuNNNJII4000sj/J7bZiYDVCsSMsSoAtHx8bmb5OKwJZJIySfg+jKyAL8qgxeo4iYq1W2bW37QCcQHgEUlPSLpH0vWSWqO4YLqVpFzSb5JOS/rQzD4ZVokqywvYDXzG1stXwOMFlg2dtPu7gMNhwR6wCuRjBr4KdEN7qcBUpoQNchvgJUkv+tH2JE36kDVJFyV1a47htrvmtLe7jq8t6WUze25ddwqW3+/ad4I1fgSeB+aBCcBqfiaAOeAZ4Gw49Y7/PhgxlmYTf64CLrmrFJOPAdduFTkB08BbvncX6ANXgBscY1Y2qe3vQ8EXAU4B2/y/fy1flVKrLB392Z9WMqcd1vs4wbIUsQ46gVNu/a6/H0wUbHlWmAO+AU77e877WzWcQKHUbQ6+51guANv+Y8SQMmeBlZBpTsb/k01mk+wxu4HU/JArfRK4v2yPoMQHIR5yYFccnyXZ6CZJU551JOkL1zQLC88DC5IWJHU8S3UkLQALwM5qHWhLet0J8T5JrxVsX/i371lY+YTP7TnOW7ydFakryvbAjJL0p5kVC5tT/lHfuB/mT0r6yNn5mKS9acpL4qZV8tu8ZMmL8b73HwnG6dhIXSMt0rISK7ZCfk7zuCXg0nrHzKwnaVHSWUnfSTrgBsMB3wFsN7PuMBizdQCXVZ0r/iwn/cvev1pRtOX+Pi5pl5ndbWZfuuJTwPuSzkn6GphPvKEUY5YMupLExEzxf6gY90u6XdIeB9v39x7vX3SQ/apgLtYDJlyxxyTtk/S3pLskHXS3uzGZfjliTt3ggqS/JO3w9m4PsDxY8dfg01PBrS6a2c9Dls95iIlC0Z98n8LHz7hLPertCR97vvRkQor7PGHhfYWlEh6YAd4G3vX3jPdnI1S+e4GjwCFvP+AsXHDSuUiCg5j4aQe+FsjjusDErUEgR6yFUh7Y4SQZmfiFYZh4Evg+FHMAZ4A7t7AWuhU4ETDkwC/A1an1bUAp/bCk4yETtT3LvCHpHUk/OHmVZYnN3svbkm72QD4g6ZpAqG1JT5rZeym/VN0HnpX0qnd3wn2gSKX9mhXIEpKKex4xs6Whr5chHp4Cfk9uS2tjupUViWM19C0Di5X3gCEqwnngFeDyFt6HV4A3i7irAr+RrxI7nazulTRX81eJgg8uSfpW0qdmdn6krxIxR9dR429y32zYANrIV7M6Anc9PGP7+tdII4000kgjjdQp/wAV4TIKw5NM9AAAAABJRU5ErkJggg==",
}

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
local WIDTH, HEIGHT = 760, 352
local VERIFY_TIMEOUT = 15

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

local function decode(data)
    local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local out, buffer, bits = {}, 0, 0
    for char in data:gmatch("[A-Za-z0-9+/]") do
        buffer = buffer * 64 + (alphabet:find(char, 1, true) - 1)
        bits += 6
        if bits >= 8 then
            bits -= 8
            local byte = math.floor(buffer / 2 ^ bits)
            buffer -= byte * 2 ^ bits
            table.insert(out, string.char(byte))
        end
    end
    return table.concat(out)
end

-- Executors without file or custom asset support get no pictures; the window
-- still works.
local assets = {}
local function image(name)
    if assets[name] == nil then
        assets[name] = ""
        pcall(function()
            if not isfolder("FeatherHub") then
                makefolder("FeatherHub")
            end
            local path = "FeatherHub/" .. name .. ".png"
            writefile(path, decode(IMAGES[name]))
            assets[name] = getcustomasset(path)
        end)
    end
    return assets[name]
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

local KeyUI = {}
KeyUI.__index = KeyUI

function KeyUI.new(options)
    options = options or {}
    local env = getgenv and getgenv() or _G
    if env.FeatherKeyUI then
        pcall(env.FeatherKeyUI.Destroy, env.FeatherKeyUI)
    end

    local title = options.Title or "Feather Hub"
    local folder = options.FolderName or "FeatherHub"
    local keyPath = folder .. "/key.txt"
    local self = setmetatable({ Connections = {}, Busy = false, Destroyed = false }, KeyUI)
    env.FeatherKeyUI = self

    local function connect(signal, handler)
        table.insert(self.Connections, signal:Connect(handler))
    end

    local gui = create("ScreenGui", { Name = "FeatherKey", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 1000, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
    self.Gui = gui
    local ok, host = pcall(function()
        return gethui()
    end)
    gui.Parent = ok and host or game:GetService("CoreGui")

    local root = create("Frame", { Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(WIDTH, HEIGHT), BackgroundTransparency = 1, Parent = gui })
    local scale = create("UIScale", { Parent = root })
    local function fit()
        local view = gui.AbsoluteSize
        if view.X > 0 and view.Y > 0 then
            scale.Scale = math.min(1, (view.X - 24) / WIDTH, (view.Y - 48) / HEIGHT)
        end
    end
    connect(gui:GetPropertyChangedSignal("AbsoluteSize"), fit)
    fit()

    local card = create("Frame", { Name = "Card", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), Active = true, Parent = root }, {
        corner(18),
        stroke(COLORS.Line),
        create("UIGradient", { Rotation = 90, Color = ColorSequence.new(COLORS.Top, COLORS.Bottom) }),
    })

    -- Falling feathers sit behind everything in the window.
    local sky = create("CanvasGroup", { Name = "Sky", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = card }, { corner(18) })
    local random = Random.new()
    local falling = {}
    for index = 1, 14 do
        local size = random:NextInteger(12, 26)
        local feather = icon("Feather", size, COLORS.Soft, { AnchorPoint = Vector2.new(0.5, 0.5), ImageTransparency = random:NextNumber(0.6, 0.85), Parent = sky })
        falling[index] = { Object = feather, X = random:NextNumber(0, 1), Y = random:NextNumber(0, 1), Speed = random:NextNumber(0.04, 0.09), Phase = random:NextNumber(0, 6.28) }
    end
    local elapsed = 0
    connect(RunService.RenderStepped, function(dt)
        if not root.Visible then
            return
        end
        elapsed += dt
        for _, flake in ipairs(falling) do
            flake.Y = (flake.Y + flake.Speed * dt) % 1
            local sway = math.sin(elapsed * 1.3 + flake.Phase)
            flake.Object.Position = UDim2.new(flake.X, sway * 14, flake.Y * 1.16 - 0.08, 0)
            flake.Object.Rotation = 90 + sway * 28
        end
    end)

    -- A row of feathers along the top edge.
    for index = 0, 27 do
        icon("Feather", 30 + (index * 7) % 11, index % 3 == 0 and COLORS.Text or COLORS.Soft, {
            Name = "Trim",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromOffset(28 + index * 26, 1 + (index * 5) % 4),
            Rotation = 45 + (index % 5 - 2) * 6,
            ImageTransparency = 0.05,
            ZIndex = 5,
            Parent = root,
        })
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
    icon("Feather", 36, COLORS.Soft, { Position = UDim2.fromOffset(-4, 2), Parent = header })
    local mark = text({ Name = "Wordmark", Position = UDim2.fromOffset(36, 4), Size = UDim2.fromOffset(180, 32), Font = Enum.Font.FredokaOne, TextSize = 26, TextColor3 = Color3.new(1, 1, 1), Text = string.upper(title), Parent = header })
    create("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(235, 220, 255), Color3.fromRGB(150, 92, 240)), Parent = mark })
    create("UIStroke", { Color = Color3.fromRGB(56, 24, 112), Thickness = 2, Parent = mark })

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
    end)
    pill = button({ Name = "Pill", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 60), Size = UDim2.fromOffset(170, 40), BackgroundColor3 = COLORS.Top, Text = title, Font = Enum.Font.BuilderSansBold, Visible = false, Parent = gui }, function()
        pill.Visible = false
        root.Visible = true
    end)
    corner(20).Parent = pill
    stroke(COLORS.Accent).Parent = pill
    icon("Feather", 22, COLORS.Soft, { Position = UDim2.fromOffset(12, 9), Parent = pill })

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

    local redeem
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
        self:SetStatus("Key accepted. Loading...", COLORS.Good)
        task.delay(0.8, function()
            if self.Destroyed then
                return
            end
            self:Destroy()
            if options.OnSuccess then
                options.OnSuccess(key)
            end
        end)
    end

    function self:Redeem()
        local key = typed()
        if self.Busy or key == "" then
            return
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
    if saved and saved ~= "" then
        box.Text = saved
        self:Redeem()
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
    if self.Gui then
        self.Gui:Destroy()
    end
    local env = getgenv and getgenv() or _G
    if env.FeatherKeyUI == self then
        env.FeatherKeyUI = nil
    end
end

return KeyUI
