-- Barely Stock v2 :: modules/monitor.lua
-- Reads PlayerData snapshot and posts stock data to the key-gated Cloudflare Worker.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local M = {}

function M.snapshot(G)
    local data = G.getData()
    if not data then return nil end
    local lp = Players.LocalPlayer
    return {
        username = lp and lp.Name or "unknown",
        userId = lp and lp.UserId or 0,
        ts = os.time(),
        gems = tonumber(data.gems) or 0,
        paidGems = tonumber(data.paidGems) or 0,
        ore = tonumber(data.ore) or 0,
        crestTokens = tonumber(data.crestTokens) or 0,
        mythicTokens = tonumber(data.mythicTokens) or 0,
        petEggs = tonumber(data.petEggs) or 0,
        beastEggs = tonumber(data.beastEggs) or 0,
        reviveTokens = tonumber(data.reviveTokens) or 0,
        elemKeys = tonumber(data.elemKeys) or 0,
        wave = tonumber(data.wave) or 0,
        secrets = G.countSecretStacks(data),
    }
end

function M.send(cfg, G)
    local url = cfg.State.stockUrl
    local token = cfg.State.stockToken
    if not url or url == "" or string.find(url, "STOCK_URL") then
        cfg.State.status.monitor = "No endpoint set"
        return false
    end
    local payload = M.snapshot(G)
    if not payload then
        cfg.State.status.monitor = "PlayerData unavailable"
        return false
    end
    local req = http_request or request or (syn and syn.request)
    if not req then
        cfg.State.status.monitor = "HTTP unavailable"
        return false
    end
    local ok, res = pcall(function()
        return req({
            Url = url,
            Method = "POST",
            Headers = {
                ["Content-Type"] = "application/json",
                ["Authorization"] = "Bearer " .. tostring(token),
            },
            Body = HttpService:JSONEncode(payload),
        })
    end)
    if ok and res and (res.StatusCode == 200 or res.StatusCode == 201 or res.StatusCode == 204) then
        cfg.State.counters.snapshotsSent = cfg.State.counters.snapshotsSent + 1
        cfg.State.status.monitor = "Sent #" .. tostring(cfg.State.counters.snapshotsSent)
        return true
    end
    cfg.State.status.monitor = "Send failed"
    return false
end

function M.buildTab(cfg, G, app)
    local tab = app.addTab("Monitor")
    local card = app.addCard(tab, "Stock Snapshot", "monitor")
    app.addToggle(card, "Auto Send Snapshot", "autoMonitor")
    app.addButton(card, "Send Snapshot Now", function()
        M.send(cfg, G)
        app.refreshStatus()
    end)
    app.addNote(card, "Reads gems, eggs, keys, wave, and Secret hero stacks and posts to your dashboard Worker.")

    task.spawn(function()
        while cfg.State.alive do
            if cfg.State.toggles.autoMonitor then
                pcall(M.send, cfg, G)
                app.refreshStatus()
            end
            task.wait(cfg.rand(55, 70))
        end
    end)
end

return M
