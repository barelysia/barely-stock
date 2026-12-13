-- Barely Stock v2 :: modules/farm.lua
-- Story, Raid (create-then-start), Rush, Bosses, Battle Controls, Wave, Arena, Anti-AFK.

local VirtualUser = game:GetService("VirtualUser")
local Players = game:GetService("Players")

local F = {}

function F.pickStoryStage(G, plan)
    local data = G.getData()
    if not data then return 1 end
    local story = data.story or {}
    if plan == "Progress" then
        for i = 1, 65 do
            if (story[i] or 0) == 0 then return i end
        end
        return 65
    elseif plan == "Three-Star" then
        for i = 1, 65 do
            if (story[i] or 0) < 3 then return i end
        end
        return 65
    else
        local highest = 1
        for i = 1, 65 do
            if (story[i] or 0) > 0 then highest = i end
        end
        return highest
    end
end

function F.startStory(cfg, G)
    local stage = F.pickStoryStage(G, cfg.State.opts.storyPlan)
    local diffOpt = cfg.State.opts.storyDiff
    local diff = (diffOpt == "Highest Unlocked") and 1 or (tonumber(diffOpt) or 1)
    local ok, res = G.invoke("Story", "run", stage, diff)
    cfg.State.status.story = ok and ("Stage " .. tostring(stage)) or ("Err: " .. tostring(res))
end

function F.startRaid(cfg, G)
    local boss = cfg.State.opts.raidBoss or "raid_gun"
    local diff = cfg.raidDiffIndex()
    -- Root cause fix from HANDOFF: Raid MUST create party first before start
    local okC, resC = G.invoke("Raid", "create", diff, boss)
    if not okC then
        cfg.State.status.raid = "Create err: " .. tostring(resC)
        return
    end
    task.wait(0.6)
    local okS, resS = G.invoke("Raid", "start")
    cfg.State.status.raid = okS and ("Started " .. boss) or ("Start err: " .. tostring(resS))
end

function F.buildTab(cfg, G, app)
    local tab = app.addTab("Farm")

    -- Master Card
    local master = app.addCard(tab, "Master Control", "master")
    app.addToggle(master, "Auto All (non-spending only)", "autoAll", function(on)
        for _, k in ipairs(cfg.NON_SPENDING_KEYS) do
            cfg.State.toggles[k] = on
        end
        cfg.State.status.master = on and "Auto All ON" or "Idle"
        app.refreshToggles()
    end)
    app.addToggle(master, "Mode Priority (First Ready Wins)", "priorityEnabled")
    app.addButton(master, "Stop All", function()
        cfg.stopAll()
        app.refreshToggles()
        app.refreshStatus()
    end, true)
    app.addNote(master, "Spending toggles (Summon, Level, Dupe, Gear, Hatch) are manual only and never join Auto All.")

    -- Story Card
    local story = app.addCard(tab, "Story", "story")
    app.addToggle(story, "Auto Story", "autoStory", function(on)
        G.setSetting("storyAuto", on and ((cfg.State.opts.storyPlan == "Repeat") and "repeat" or true) or false)
    end)
    app.addDropdown(story, "Plan", "storyPlan", cfg.STORY_PLANS)
    app.addDropdown(story, "Difficulty", "storyDiff", cfg.STORY_DIFFS)
    app.addButton(story, "Start Story Now", function()
        F.startStory(cfg, G)
        app.refreshStatus()
    end)

    -- Raid Card
    local raid = app.addCard(tab, "Raid (Create + Start)", "raid")
    local bossList = G.getRaidBossList(cfg.RAID_BOSSES_DEFAULT)
    local diffLabels = {}
    for _, d in ipairs(cfg.RAID_DIFFS) do table.insert(diffLabels, d.label) end
    app.addToggle(raid, "Auto Raid", "autoRaid", function(on)
        G.setSetting("raidAuto", on)
    end)
    app.addDropdown(raid, "Boss", "raidBoss", bossList)
    app.addDropdown(raid, "Difficulty", "raidDiff", diffLabels)
    app.addButton(raid, "Start Raid Now", function()
        F.startRaid(cfg, G)
        app.refreshStatus()
    end)

    -- Rush Card
    local rush = app.addCard(tab, "Elemental & Boss Rush", "rush")
    app.addToggle(rush, "Auto Elemental Rush", "autoElemRush")
    app.addToggle(rush, "Use Elemental Keys (spending)", "useElemKeys")
    app.addToggle(rush, "Auto Boss Rush", "autoBossRush", function(on)
        G.setOpt("rushAuto", on)
    end)
    app.addDropdown(rush, "Bank After Boss", "bankAfterBoss", cfg.BANK_BOSSES)
    local elemKeys = G.getSharedKeys(G.ElemRush)
    if #elemKeys > 0 then app.addDropdown(rush, "Elem Boss", "elemBoss", elemKeys) end
    local rushKeys = G.getSharedKeys(G.BossRush)
    if #rushKeys > 0 then app.addDropdown(rush, "Rush Boss", "rushBoss", rushKeys) end

    -- Bosses Card
    local bosses = app.addCard(tab, "Scheduled & Secret Bosses", "boss")
    app.addToggle(bosses, "Auto World Boss", "autoWorldBoss")
    app.addToggle(bosses, "Auto Guild Boss", "autoGuildBoss")
    app.addToggle(bosses, "Auto Secret Boss", "autoSecretBoss")
    app.addToggle(bosses, "Auto Arena (waits if closed)", "autoArena")
    app.addNote(bosses, "Guild Boss disables itself after 3 rejected rounds. Arena waits safely if closed.")

    -- Battle & Wave Card
    local battle = app.addCard(tab, "Battle, Wave & Session", "master")
    app.addToggle(battle, "Auto Battle", "autoBattle", function(on) G.setSetting("auto", on) end)
    app.addToggle(battle, "Auto Specials", "autoSpecials")
    app.addToggle(battle, "Auto Gear Abilities", "autoGearAbilities")
    app.addToggle(battle, "Wave Reset Farm", "autoWaveReset", function(on) G.setOpt("waveReset", on) end)
    app.addDropdown(battle, "Reset After Wave", "waveResetAt", cfg.RESET_WAVES)
    app.addDropdown(battle, "Battle Speed", "battleSpeed", cfg.SPEEDS, function(val)
        G.setSetting("speed", tonumber(val) or 2)
    end)
    app.addToggle(battle, "Anti AFK", "antiAfk")

    -- Background farm loop
    task.spawn(function()
        while cfg.State.alive do
            if cfg.State.toggles.antiAfk then
                pcall(function()
                    local lp = Players.LocalPlayer
                    if lp then
                        VirtualUser:CaptureController()
                        VirtualUser:ClickButton2(Vector2.new())
                    end
                end)
            end
            if cfg.State.toggles.autoStory then
                pcall(function() F.startStory(cfg, G) end)
            end
            if cfg.State.toggles.autoRaid then
                local inRaid = false
                if G.RaidUI and G.RaidUI.InRaid then
                    local ok, r = pcall(G.RaidUI.InRaid)
                    if ok and r then inRaid = true end
                end
                if not inRaid then
                    pcall(function() F.startRaid(cfg, G) end)
                end
            end
            if cfg.State.toggles.autoElemRush and cfg.State.toggles.useElemKeys then
                local data = G.getData()
                if data and (tonumber(data.elemKeys) or 0) > 0 then
                    local ok, res = G.invoke("Elem", "start", cfg.State.opts.elemBoss ~= "" and cfg.State.opts.elemBoss or nil)
                    cfg.State.status.rush = ok and "Elem Rush started" or ("Elem err: " .. tostring(res))
                else
                    cfg.State.status.rush = "No elemKeys"
                end
            end
            if cfg.State.toggles.autoBossRush then
                local ok, res = G.invoke("Rush", "start", cfg.State.opts.rushBoss ~= "" and cfg.State.opts.rushBoss or nil)
                cfg.State.status.rush = ok and "Boss Rush started" or ("Rush err: " .. tostring(res))
            end
            if cfg.State.toggles.autoWorldBoss then
                local okV, st = G.invoke("WorldBoss", "view")
                if okV and type(st) == "table" and not st.defeated then
                    G.invoke("WorldBoss", "fight")
                    cfg.State.status.boss = "World Boss fought"
                end
            end
            if cfg.State.toggles.autoSecretBoss then
                G.invoke("Secret", "fight")
                cfg.State.status.boss = "Secret Boss checked"
            end
            if cfg.State.toggles.autoGuildBoss then
                local data = G.getData()
                if data and type(data.guild) == "string" and data.guild ~= "" then
                    local ok = G.invoke("Guild", "start", "boss")
                    if not ok then
                        cfg.State.counters.guildBossErrors = cfg.State.counters.guildBossErrors + 1
                        if cfg.State.counters.guildBossErrors >= 3 then
                            cfg.State.toggles.autoGuildBoss = false
                            cfg.State.status.boss = "Guild Boss disabled (3 rejects)"
                            app.refreshToggles()
                        end
                    end
                end
            end
            app.refreshStatus()
            task.wait(cfg.rand(55, 75))
        end
    end)
end

return F
