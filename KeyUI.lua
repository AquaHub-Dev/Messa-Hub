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
local ART_URL = "https://raw.githubusercontent.com/AquaHub-Dev/Messa-Hub/209d76af6bc08a3065efddcc80aa339b1734ac61/assets/"
local REMOTE = { Feather = "feather.png", Pigeon = "pigeon.png", Logo = "logo.png" }
local WIDTH, HEIGHT = 760, 352
local SHEET_FRAMES, SHEET_COLUMNS, SHEET_CELL = 8, 4, 256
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
            if REMOTE[name] then
                path = "FeatherHub/v2-" .. REMOTE[name]
                if not isfile(path) or readfile(path):sub(2, 4) ~= "PNG" then
                    local data = game:HttpGet(ART_URL .. REMOTE[name])
                    assert(data:sub(2, 4) == "PNG", "art download failed")
                    writefile(path, data)
                end
            else
                writefile(path, decode(IMAGES[name]))
            end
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

local function clamp01(t)
    return math.clamp(t, 0, 1)
end

local function bezier(a, b, c, d, t)
    local u = 1 - t
    return a * (u * u * u) + b * (3 * u * u * t) + c * (3 * u * t * t) + d * (t * t * t)
end

local function easeOutBack(t)
    local u = t - 1
    return 1 + 2.7 * u * u * u + 1.7 * u * u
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
    local animator = Animator.new()
    self.Animator = animator
    local baseScale, pop = 1, 1
    local function applyScale()
        scale.Scale = baseScale * pop
    end
    local function fit()
        local view = gui.AbsoluteSize
        if view.X > 0 and view.Y > 0 then
            baseScale = math.min(1, (view.X - 24) / WIDTH, (view.Y - 48) / HEIGHT)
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
    for layer = 1, 2 do
        for side = -1, 1, 2 do
            for step = 13 - layer, 0, -1 do
                icon("Feather", layer == 1 and 46 or 34, layer == 1 and COLORS.Accent or (step % 2 == 0 and COLORS.Text or COLORS.Soft), {
                    Name = "Trim",
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.fromOffset(WIDTH / 2 + side * (12 + step * 27 + (layer - 1) * 12), layer == 1 and -1 or 3),
                    Rotation = side * (98 + (step % 3) * 3),
                    ZIndex = 4 + layer,
                    Parent = root,
                })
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
    icon("Logo", 44, Color3.new(1, 1, 1), { Name = "Logo", Position = UDim2.fromOffset(-8, -2), Parent = header })
    local mark = text({ Name = "Wordmark", Position = UDim2.fromOffset(40, 4), Size = UDim2.fromOffset(168, 32), Font = Enum.Font.FredokaOne, TextSize = 26, TextColor3 = Color3.new(1, 1, 1), Text = string.upper(title), Parent = header })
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
        animator:Cancel("ambient")
    end)
    pill = button({ Name = "Pill", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 60), Size = UDim2.fromOffset(170, 40), BackgroundColor3 = COLORS.Top, Text = title, Font = Enum.Font.BuilderSansBold, Visible = false, Parent = gui }, function()
        pill.Visible = false
        root.Visible = true
        animator:Run("ambient", ambient)
    end)
    corner(20).Parent = pill
    stroke(COLORS.Accent).Parent = pill
    icon("Logo", 28, Color3.new(1, 1, 1), { Position = UDim2.fromOffset(10, 6), Parent = pill })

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

    local animate = options.Animations ~= false and image("Pigeon") ~= "" and image("Feather") ~= ""
    local stage, dim, pigeon, hero, ring, caption, keyIcon
    local redeem
    local burstPool = {}

    local function buildStage()
        if stage then
            stage.Visible = true
            return
        end
        stage = create("TextButton", { Name = "Stage", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 50, Parent = gui })
        dim = create("Frame", { Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(8, 4, 18), BackgroundTransparency = 1, BorderSizePixel = 0, Parent = stage })
        ring = create("Frame", { Name = "Ring", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Visible = false, ZIndex = 2, Parent = stage }, { create("UICorner", { CornerRadius = UDim.new(1, 0) }) })
        create("UIStroke", { Color = COLORS.Soft, Thickness = 3, Parent = ring })
        hero = icon("Feather", 96, COLORS.Text, { Name = "DroppedFeather", AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, ZIndex = 4, Parent = stage })
        pigeon = create("ImageLabel", { Name = "Pigeon", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(230, 230), BackgroundTransparency = 1, Image = image("Pigeon"), ImageRectSize = Vector2.new(SHEET_CELL, SHEET_CELL), Visible = false, ZIndex = 5, Parent = stage })
        keyIcon = icon("Key", 44, COLORS.Gold, { Name = "CarriedKey", AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 90, Visible = false, ZIndex = 6, Parent = stage })
        caption = text({ Name = "Caption", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(420, 44), Font = Enum.Font.FredokaOne, TextSize = 34, Text = "Access granted", TextXAlignment = Enum.TextXAlignment.Center, TextTransparency = 1, ZIndex = 7, Parent = stage })
        create("UIStroke", { Color = Color3.fromRGB(56, 24, 112), Thickness = 2, Transparency = 1, Parent = caption })
        connect(stage.MouseButton1Click, function()
            if self.SkipIntro then
                self.SkipIntro()
            end
        end)
    end

    -- A fixed pool of small feathers, reused by every burst.
    local function burst(x, y, count, speed)
        for index = 1, count do
            local item = burstPool[index]
            if not item then
                item = { Object = icon("Feather", 26, index % 3 == 0 and COLORS.Text or COLORS.Soft, { AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 3, Parent = stage }) }
                burstPool[index] = item
            end
            local angle = index / count * math.pi * 2 + random:NextNumber(-0.2, 0.2)
            local force = speed * random:NextNumber(0.55, 1)
            item.VX, item.VY = math.cos(angle) * force, math.sin(angle) * force - speed * 0.25
            item.Spin = random:NextNumber(-260, 260)
            item.Angle = math.deg(angle) + 90
            item.Object.Size = UDim2.fromOffset(random:NextInteger(18, 34), random:NextInteger(18, 34))
            item.Object.Visible = true
        end
        animator:Run("burst", function(time)
            local drag = 3.2
            local travelled = (1 - math.exp(-drag * time)) / drag
            for index = 1, count do
                local item = burstPool[index]
                item.Object.Position = UDim2.fromOffset(x + item.VX * travelled, y + item.VY * travelled + 140 * time * time)
                item.Object.Rotation = item.Angle + item.Spin * travelled
                item.Object.ImageTransparency = clamp01((time - 0.45) / 0.5)
            end
            if time >= 0.95 then
                for index = 1, count do
                    burstPool[index].Object.Visible = false
                end
                return true
            end
            return false
        end)
    end

    local function flap(x, y, time, tilt, size)
        local frame = math.floor(time * 15) % SHEET_FRAMES
        pigeon.ImageRectOffset = Vector2.new((frame % SHEET_COLUMNS) * SHEET_CELL, math.floor(frame / SHEET_COLUMNS) * SHEET_CELL)
        pigeon.Size = UDim2.fromOffset(size, size)
        pigeon.Position = UDim2.fromOffset(x, y)
        pigeon.Rotation = tilt
        pigeon.Visible = true
    end

    local function playIntro()
        buildStage()
        root.Visible = false
        local view = gui.AbsoluteSize
        local unit = math.clamp(math.min(view.X / 1280, view.Y / 720), 0.55, 1.15)
        local centre = view / 2
        local from, to = Vector2.new(-160 * unit, view.Y * 0.46), Vector2.new(view.X + 190 * unit, view.Y * 0.04)
        local bend1, bend2 = Vector2.new(view.X * 0.24, view.Y * 0.14), Vector2.new(view.X * 0.68, view.Y * 0.36)
        local dropAt, landAt, endAt = 0.95, 2.25, 2.85
        local dropPoint, landed

        local function reveal()
            landed = true
            root.Visible = true
            pop = 0.6
            applyScale()
            animator:Run("ambient", ambient)
            animator:Run("open", function(time)
                local t = clamp01(time / 0.45)
                pop = 0.6 + 0.4 * easeOutBack(t)
                applyScale()
                return t >= 1
            end)
        end

        local function finishIntro()
            self.SkipIntro = nil
            animator:Cancel("intro")
            if not landed then
                reveal()
            end
            stage.Visible = false
            pigeon.Visible, hero.Visible, ring.Visible = false, false, false
        end
        self.SkipIntro = finishIntro

        animator:Run("intro", function(time)
            dim.BackgroundTransparency = 1 - 0.5 * clamp01(time / 0.35) * clamp01((endAt - time) / 0.5)

            local flight = clamp01(time / 2)
            if flight < 1 then
                local at = bezier(from, bend1, bend2, to, flight)
                local ahead = bezier(from, bend1, bend2, to, math.min(1, flight + 0.02))
                local tilt = math.clamp(math.deg(math.atan2(ahead.Y - at.Y, ahead.X - at.X)) * 0.45, -20, 20)
                flap(at.X, at.Y, time, tilt, 230 * unit)
            else
                pigeon.Visible = false
            end

            if time >= dropAt and not landed then
                dropPoint = dropPoint or bezier(from, bend1, bend2, to, dropAt / 2) + Vector2.new(-30, 45) * unit
                local u = clamp01((time - dropAt) / (landAt - dropAt))
                local swing = math.sin(u * math.pi * 3) * (1 - u)
                hero.Visible = true
                hero.Size = UDim2.fromOffset(96 * unit, 96 * unit)
                hero.Position = UDim2.fromOffset(dropPoint.X + (centre.X - dropPoint.X) * u + swing * 110 * unit, dropPoint.Y + (centre.Y - dropPoint.Y) * (u * u * 0.6 + u * 0.4))
                hero.Rotation = 25 + math.cos(u * math.pi * 3) * 55 * (1 - u)
                if u >= 1 then
                    burst(centre.X, centre.Y, 18, 1100 * unit)
                    reveal()
                end
            end

            if landed then
                local u = clamp01((time - landAt) / 0.5)
                hero.ImageTransparency = u
                hero.Size = UDim2.fromOffset(96 * unit * (1 + u), 96 * unit * (1 + u))
                ring.Visible = u < 1
                ring.Size = UDim2.fromOffset((30 + 520 * (1 - (1 - u) ^ 3)) * unit, (30 + 520 * (1 - (1 - u) ^ 3)) * unit)
                ring.Position = UDim2.fromOffset(centre.X, centre.Y)
                ring:FindFirstChildOfClass("UIStroke").Transparency = u
            end

            if time >= endAt then
                finishIntro()
                return true
            end
            return false
        end)
    end

    local function playUnlock(done)
        buildStage()
        stage.Visible = true
        hero.Visible, ring.Visible = false, false
        dim.BackgroundTransparency = 1
        local view = gui.AbsoluteSize
        local unit = math.clamp(math.min(view.X / 1280, view.Y / 720), 0.55, 1.15)
        local centre = view / 2
        local origin = redeem.AbsolutePosition + redeem.AbsoluteSize / 2 - gui.AbsolutePosition
        burst(origin.X, origin.Y, 22, 900 * unit)
        local from, to = Vector2.new(-150 * unit, view.Y * 0.62), Vector2.new(view.X + 200 * unit, view.Y * 0.12)
        local bend1, bend2 = Vector2.new(view.X * 0.3, view.Y * 0.3), Vector2.new(view.X * 0.62, view.Y * 0.44)
        local captionStroke = caption:FindFirstChildOfClass("UIStroke")

        animator:Run("unlock", function(time)
            -- The window shrinks away after the button has had a moment to show.
            local close = clamp01((time - 0.35) / 0.35)
            pop = math.max(0.01, 1 - close * close * (2.2 * close - 1.2))
            applyScale()
            if close >= 1 and root.Visible then
                root.Visible = false
                animator:Cancel("ambient")
                burst(centre.X, centre.Y, 22, 1000 * unit)
            end

            dim.BackgroundTransparency = 1 - 0.45 * clamp01((time - 0.4) / 0.3) * clamp01((2.4 - time) / 0.4)

            local flight = clamp01((time - 0.5) / 1.7)
            if time >= 0.5 and flight < 1 then
                local at = bezier(from, bend1, bend2, to, flight)
                flap(at.X, at.Y, time, -10, 250 * unit)
                local sway = math.sin(time * 7) * 7
                keyIcon.Visible = true
                keyIcon.Size = UDim2.fromOffset(46 * unit, 46 * unit)
                keyIcon.Position = UDim2.fromOffset(at.X + (8 + sway) * unit, at.Y + 78 * unit)
                keyIcon.Rotation = 90 + sway
            else
                pigeon.Visible, keyIcon.Visible = false, false
            end

            local show = clamp01((time - 0.75) / 0.3) * clamp01((2.4 - time) / 0.3)
            caption.TextTransparency = 1 - show
            captionStroke.Transparency = 1 - show
            caption.Position = UDim2.fromOffset(centre.X, centre.Y + 40 * unit + 18 * (1 - show))

            if time >= 2.4 then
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
        local function complete()
            if self.Destroyed then
                return
            end
            self:Destroy()
            if options.OnSuccess then
                task.spawn(options.OnSuccess, key)
            end
        end
        if animate then
            if self.SkipIntro then
                self.SkipIntro()
            end
            pill.Visible = false
            animator:Cancel("open")
            playUnlock(complete)
        else
            task.delay(0.8, complete)
        end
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
        -- A returning user goes straight to the check, without the intro.
        animator:Run("ambient", ambient)
        box.Text = saved
        self:Redeem()
    elseif animate then
        playIntro()
    else
        animator:Run("ambient", ambient)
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
