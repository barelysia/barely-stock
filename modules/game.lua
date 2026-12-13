-- Barely Stock v2 :: modules/game.lua
-- Verified Anime Pixel Legends remote & PlayerData helpers (from HANDOFF.md).

local RS = game:GetService("ReplicatedStorage")

local G = {}

local function safeRequire(parent, name)
    if not parent then return nil end
    local child = parent:FindFirstChild(name)
    if not child then return nil end
    local ok, mod = pcall(require, child)
    if ok then return mod end
    return nil
end

local Shared = RS:FindFirstChild("Shared")
local Client = RS:FindFirstChild("Client")

G.Net = safeRequire(Shared, "Net")
G.Defs = safeRequire(Shared, "Defs")
G.Balance = safeRequire(Shared, "Balance")
G.Equip = safeRequire(Shared, "Equip")
G.Story = safeRequire(Shared, "Story")
G.Raid = safeRequire(Shared, "Raid")
G.Pets = safeRequire(Shared, "Pets")
G.BossRush = safeRequire(Shared, "BossRush")
G.ElemRush = safeRequire(Shared, "ElemRush")

G.PlayerData = safeRequire(Client, "PlayerData")
G.BannerUI = safeRequire(Client, "BannerUI")
G.PetsUI = safeRequire(Client, "PetsUI")
G.RaidUI = safeRequire(Client, "RaidUI")

function G.getData()
    if not G.PlayerData or not G.PlayerData.Get then return nil end
    local ok, data = pcall(G.PlayerData.Get)
    if ok and type(data) == "table" then return data end
    return nil
end

function G.func(name)
    if not G.Net or not G.Net.Func then return nil end
    local ok, remote = pcall(G.Net.Func, name)
    if ok then return remote end
    return nil
end

function G.event(name)
    if not G.Net or not G.Net.Event then return nil end
    local ok, remote = pcall(G.Net.Event, name)
    if ok then return remote end
    return nil
end

function G.invoke(name, ...)
    local r = G.func(name)
    if not r then return false, "Remote missing: " .. tostring(name) end
    local ok, res = pcall(r.InvokeServer, r, ...)
    return ok, res
end

function G.fire(name, ...)
    local r = G.event(name)
    if not r then return false, "Event missing: " .. tostring(name) end
    local ok, res = pcall(r.FireServer, r, ...)
    return ok, res
end

function G.setOpt(key, value)
    return G.fire("Setting", "opt", { key, value })
end

function G.setSetting(key, value)
    return G.fire("Setting", key, value)
end

function G.getRaidBossList(fallback)
    if G.Raid and type(G.Raid.List) == "table" and #G.Raid.List > 0 then
        local out = {}
        for _, v in ipairs(G.Raid.List) do
            if type(v) == "string" then
                table.insert(out, v)
            elseif type(v) == "table" and (v.id or v.key) then
                table.insert(out, tostring(v.id or v.key))
            end
        end
        if #out > 0 then return out end
    end
    return fallback
end

function G.getSharedKeys(mod)
    local out = {}
    if type(mod) ~= "table" then return out end
    local src = mod.List or mod.Defs or mod.Bosses or mod
    if type(src) ~= "table" then return out end
    for k, v in pairs(src) do
        if type(k) == "string" and (type(v) == "table" or type(v) == "string") then
            table.insert(out, k)
        elseif type(v) == "table" and (v.id or v.key) then
            table.insert(out, tostring(v.id or v.key))
        end
    end
    table.sort(out)
    return out
end

function G.heroPower(data, heroId)
    if not G.Defs or not G.Defs.Stats then return 0 end
    local lv = (data.lv and data.lv[heroId]) or 1
    local dupes = (data.dupes and data.dupes[heroId]) or 0
    local ok, power = pcall(G.Defs.Stats, heroId, lv, dupes)
    if ok and type(power) == "number" then return power end
    return 0
end

function G.gearScore(item)
    if type(item) ~= "table" then return -1 end
    local r = tonumber(item.r) or 0
    local l = tonumber(item.l) or 0
    local statSum = 0
    if type(item.s) == "table" then
        for _, val in pairs(item.s) do
            if type(val) == "number" then
                statSum = statSum + val
            end
        end
    end
    return r * 10000000 + l * 100000 + statSum
end

function G.countSecretStacks(data)
    local counts = {}
    if G.Pets and type(G.Pets.SecretStacks) == "table" then
        for k, label in pairs(G.Pets.SecretStacks) do
            local field = "sc_" .. tostring(k)
            counts[tostring(label)] = tonumber(data[field]) or 0
        end
    end
    return counts
end

return G
