-- Barely Stock v2 :: loader.lua
-- Thin modular bootstrapper (avoids Luau chunk local/register limits on Delta).
-- Placeholders appear EXACTLY ONCE each for Worker key-gated injection.

local function notify(title, text, dur)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = title,
            Text = tostring(text),
            Duration = dur or 6,
        })
    end)
end

notify("Barely Stock v2", "Loading modular GUI...", 3)

repeat task.wait() until game:IsLoaded()

local STOCK_URL = "__STOCK_URL__"
local STOCK_TOKEN = "__STOCK_TOKEN__"

-- Point this to your public repo raw base URL (or Cloudflare Worker /modules/ path)
local MODULE_BASE = "https://raw.githubusercontent.com/barelysia/barely-stock/main/modules/"

local CACHE_BUST = tostring(os.time())

local function loadMod(name)
    local ok, src = pcall(function()
        return game:HttpGet(MODULE_BASE .. name .. ".lua?v=" .. CACHE_BUST)
    end)
    if not ok or type(src) ~= "string" or #src == 0 then
        warn("[BarelyStockV2] Failed to fetch module: " .. name)
        return nil
    end
    local chunk, err = loadstring(src)
    if not chunk then
        warn("[BarelyStockV2] Compile error in " .. name .. ": " .. tostring(err))
        return nil
    end
    local runOk, mod = pcall(chunk)
    if not runOk then
        warn("[BarelyStockV2] Runtime error in " .. name .. ": " .. tostring(mod))
        return nil
    end
    return mod
end

local cfg = loadMod("config")
local G = loadMod("game")
local UI = loadMod("ui")
if not (cfg and G and UI) then
    warn("[BarelyStockV2] Core module load failed.")
    return
end

cfg.State.stockUrl = STOCK_URL
cfg.State.stockToken = STOCK_TOKEN

local okApp, app = pcall(UI.createApp, cfg)
if not okApp or not app then
    notify("BSv2 UI Error", tostring(app), 15)
    warn("[BarelyStockV2] UI.createApp error: " .. tostring(app))
    return
end

-- Home Tab
pcall(function()
    local home = app.addTab("Home")
    local info = app.addCard(home, "Welcome", "master")
    app.addNote(info, "Barely Stock v2 Modular is running. Each module loads separately so Delta never hits the 200-local Luau limit.")
    app.addNote(info, "Test in alt YOOPLY003 first. Resource-spending toggles stay OFF by default.")
end)

-- Optional feature modules (isolated via pcall so one failure never kills the GUI)
local farm = loadMod("farm")
if farm and farm.buildTab then
    local ok, err = pcall(farm.buildTab, cfg, G, app)
    if not ok then
        notify("BSv2 Farm Err", tostring(err), 10)
        warn("[BarelyStockV2] Farm tab err: " .. tostring(err))
    end
end

local econ = loadMod("economy")
if econ and econ.buildTab then
    local ok, err = pcall(econ.buildTab, cfg, G, app)
    if not ok then
        notify("BSv2 Econ Err", tostring(err), 10)
        warn("[BarelyStockV2] Economy tab err: " .. tostring(err))
    end
end

local mon = loadMod("monitor")
if mon and mon.buildTab then
    local ok, err = pcall(mon.buildTab, cfg, G, app)
    if not ok then
        notify("BSv2 Mon Err", tostring(err), 10)
        warn("[BarelyStockV2] Monitor tab err: " .. tostring(err))
    end
end

-- Settings Tab
pcall(function()
    local settings = app.addTab("Settings")
    local stCard = app.addCard(settings, "Controls")
    app.addButton(stCard, "Refresh Status", function()
        app.refreshStatus()
    end)
    app.addButton(stCard, "Stop All Toggles", function()
        cfg.stopAll()
        app.refreshToggles()
        app.refreshStatus()
    end, true)
end)

if app.win then app.win.Visible = true end

local okSel, errSel = pcall(app.selectTab, "Home")
if not okSel then
    notify("BSv2 Tab Error", tostring(errSel), 15)
end
notify("Barely Stock v2", "Loaded! Parent: " .. tostring(app.gui and app.gui.Parent and app.gui.Parent.Name), 5)
