-- Barely Stock v2 :: modules/economy.lua
-- Equip Best (heroes, pet, 2 gears per hero), Upgrades (Lv 80 w/ awaken 60, Dupe +5, Gear +5),
-- Summon x50 (skip animations + Gem Reserve), Claim, and Hatch Eggs.

local E = {}

function E.equipBestHeroes(cfg, G)
    local data = G.getData()
    if not data or type(data.owned) ~= "table" then return end
    local teamSize = (G.Defs and tonumber(G.Defs.TeamSize)) or 4
    local list = {}
    for heroId, _ in pairs(data.owned) do
        table.insert(list, { id = heroId, power = G.heroPower(data, heroId) })
    end
    table.sort(list, function(a, b) return a.power > b.power end)
    local best = {}
    for i = 1, math.min(teamSize, #list) do
        table.insert(best, list[i].id)
    end
    local cur = data.team or {}
    local changed = (#cur ~= #best)
    if not changed then
        for i, id in ipairs(best) do
            if cur[i] ~= id then changed = true break end
        end
    end
    if changed and #best > 0 then
        G.fire("SetTeam", best)
        cfg.State.status.equip = "Updated team (" .. #best .. ")"
    else
        cfg.State.status.equip = "Team already best"
    end
end

function E.equipBestPet(cfg, G)
    local data = G.getData()
    if not data or type(data.petBag) ~= "table" then return end
    local bestId, bestScore = nil, -1
    for instId, p in pairs(data.petBag) do
        if type(p) == "table" then
            local def = (G.Pets and G.Pets.Defs and G.Pets.Defs[p.k]) or {}
            local r = tonumber(def.rarity) or 0
            local st = tonumber(p.st) or 0
            local score = r * 10000 + st
            if score > bestScore then
                bestScore = score
                bestId = instId
            end
        end
    end
    if bestId and data.petId ~= bestId and G.PetsUI and G.PetsUI.Equip then
        pcall(G.PetsUI.Equip, bestId)
        cfg.State.status.equip = "Equipped best pet"
    end
end

function E.equipBestGear(cfg, G)
    local data = G.getData()
    if not data or type(data.gear) ~= "table" or type(data.team) ~= "table" then return end
    local pool = {}
    for instId, item in pairs(data.gear) do
        table.insert(pool, { id = instId, t = item.t, score = G.gearScore(item) })
    end
    table.sort(pool, function(a, b) return a.score > b.score end)
    local used = {}
    local equippedCount = 0
    for _, heroId in ipairs(data.team) do
        local wornTypes = {}
        local slot = 1
        for _, g in ipairs(pool) do
            if slot > 2 then break end
            if not used[g.id] and not wornTypes[g.t] then
                G.invoke("Gear", "equip", heroId, slot, g.id)
                used[g.id] = true
                wornTypes[g.t] = true
                equippedCount = equippedCount + 1
                slot = slot + 1
            end
        end
    end
    cfg.State.status.equip = "Equipped " .. tostring(equippedCount) .. " gears"
end

function E.runUpgrades(cfg, G)
    local data = G.getData()
    if not data or type(data.team) ~= "table" then return end
    local notes = {}
    if cfg.State.toggles.autoLevel80 then
        for _, heroId in ipairs(data.team) do
            local lv = (data.lv and data.lv[heroId]) or 1
            local evolved = data.evo and data.evo[heroId]
            if lv >= 60 and not evolved then
                local ok, res = G.invoke("Evolve", heroId)
                table.insert(notes, ok and (heroId .. " evolved") or (heroId .. " evo blocked"))
            elseif lv < 80 then
                G.invoke("Level", "scroll", heroId, "l", 1)
                table.insert(notes, heroId .. " lv" .. lv)
            end
        end
    end
    if cfg.State.toggles.autoDupe5 then
        for _, heroId in ipairs(data.team) do
            local d = (data.dupes and data.dupes[heroId]) or 0
            if d < 5 then
                G.invoke("Level", "dupe", heroId)
            end
        end
        table.insert(notes, "dupes checked")
    end
    if cfg.State.toggles.autoGear5 and G.Equip and G.Equip.Worn then
        for _, heroId in ipairs(data.team) do
            local ok, worn = pcall(G.Equip.Worn, data, heroId)
            if ok and type(worn) == "table" then
                for _, item in pairs(worn) do
                    if type(item) == "table" and (tonumber(item.l) or 0) < 5 and item.id then
                        G.invoke("Gear", "upgrade", item.id)
                    end
                end
            end
        end
        table.insert(notes, "gear checked")
    end
    -- Never turn upgrade toggles off automatically; just report status
    cfg.State.status.upgrade = (#notes > 0) and table.concat(notes, ", ") or "Waiting (60s)"
end

function E.summonOnce(cfg, G)
    local data = G.getData()
    if not data then return end
    local gems = tonumber(data.gems) or 0
    local reserve = tonumber(cfg.State.opts.gemReserve) or 0
    if gems - 5000 < reserve then
        cfg.State.toggles.autoSummon = false
        cfg.State.status.summon = "Stopped (below reserve)"
        return
    end
    G.setOpt("skipSummon", true)
    G.setOpt("hideSummon", true)
    local banner = (cfg.State.opts.banner == "Standard") and nil or cfg.State.opts.banner
    local featured, tier = nil, nil
    if G.BannerUI then
        pcall(function() featured = G.BannerUI.FeaturedNow and G.BannerUI.FeaturedNow() end)
        pcall(function() tier = G.BannerUI.TierId and G.BannerUI.TierId() end)
    end
    local ok, res = G.invoke("Roll", 50, banner, false, featured, tier)
    if ok then
        cfg.State.counters.summonPulls = cfg.State.counters.summonPulls + 50
        cfg.State.counters.summonErrors = 0
        cfg.State.status.summon = "Pulls: " .. cfg.State.counters.summonPulls .. " | Gems: " .. (gems - 5000)
    else
        cfg.State.counters.summonErrors = cfg.State.counters.summonErrors + 1
        cfg.State.status.summon = "Err (" .. cfg.State.counters.summonErrors .. "/3)"
        if cfg.State.counters.summonErrors >= 3 then
            cfg.State.toggles.autoSummon = false
            cfg.State.status.summon = "Stopped (3 errors)"
        end
    end
end

function E.buildTab(cfg, G, app)
    local tab = app.addTab("Economy")

    -- Equip Best (free, eligible for Auto All)
    local eq = app.addCard(tab, "Equip Best (Free)", "equip")
    app.addToggle(eq, "Auto Best Heroes", "autoBestHeroes")
    app.addToggle(eq, "Auto Best Pet", "autoBestPet")
    app.addToggle(eq, "Auto Best Gear (2 slots/hero)", "autoBestGear")
    app.addButton(eq, "Equip All Best Now", function()
        E.equipBestHeroes(cfg, G)
        E.equipBestPet(cfg, G)
        E.equipBestGear(cfg, G)
        app.refreshStatus()
    end)

    -- Upgrades (manual spending, default OFF)
    local up = app.addCard(tab, "Upgrades (Manual / Spending)", "upgrade")
    app.addToggle(up, "Auto Level 80 (Awaken at 60)", "autoLevel80")
    app.addToggle(up, "Auto Dupe +5", "autoDupe5")
    app.addToggle(up, "Auto Gear +5", "autoGear5")
    app.addNote(up, "Loops never turn toggles off automatically. Checks every 60s.")

    -- Summon (manual spending, default OFF)
    local sm = app.addCard(tab, "Auto Summon x50 (5,000 Gems)", "summon")
    app.addToggle(sm, "Auto Summon x50 (skip anim)", "autoSummon")
    app.addDropdown(sm, "Banner", "banner", cfg.BANNERS)
    app.addDropdown(sm, "Gem Reserve", "gemReserve", cfg.GEM_RESERVES)
    app.addNote(sm, "Stops automatically below Gem Reserve or after 3 consecutive errors.")

    -- Rewards & Eggs
    local rw = app.addCard(tab, "Rewards & Hatch", "claim")
    app.addToggle(rw, "Auto Claim Rewards", "autoClaim")
    app.addToggle(rw, "Auto Hatch Eggs (spending)", "autoHatch")
    app.addButton(rw, "Claim All Now", function()
        for _, kind in ipairs({ "all", "daily", "group", "bonus", "offline" }) do
            G.invoke("Claim", kind)
        end
        cfg.State.status.claim = "Claimed"
        app.refreshStatus()
    end)

    -- Background economy loop
    task.spawn(function()
        while cfg.State.alive do
            if cfg.State.toggles.autoBestHeroes then pcall(E.equipBestHeroes, cfg, G) end
            if cfg.State.toggles.autoBestPet then pcall(E.equipBestPet, cfg, G) end
            if cfg.State.toggles.autoBestGear then pcall(E.equipBestGear, cfg, G) end
            if cfg.State.toggles.autoLevel80 or cfg.State.toggles.autoDupe5 or cfg.State.toggles.autoGear5 then
                pcall(E.runUpgrades, cfg, G)
            end
            if cfg.State.toggles.autoSummon then
                pcall(E.summonOnce, cfg, G)
                app.refreshToggles()
            end
            if cfg.State.toggles.autoClaim then
                for _, kind in ipairs({ "all", "daily", "group", "bonus", "offline" }) do
                    G.invoke("Claim", kind)
                end
                cfg.State.status.claim = "Auto claimed"
            end
            if cfg.State.toggles.autoHatch and G.PetsUI and G.PetsUI.Hatch then
                pcall(G.PetsUI.Hatch, 1)
            end
            app.refreshStatus()
            task.wait(cfg.rand(50, 68))
        end
    end)
end

return E
