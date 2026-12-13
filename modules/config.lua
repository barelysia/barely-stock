-- Barely Stock v2 :: modules/config.lua
-- Shared design tokens, runtime state, and safe defaults.
-- Zero secrets here.

local C = {}

C.VERSION = "2.0.0"
C.TITLE = "Barely Stock"
C.SUBTITLE = "v2 Modular"

-- Monochrome matte design tokens (clean hub aesthetic, Barely Stock branding)
C.Theme = {
    bgPrimary     = Color3.fromRGB(15, 15, 18),
    bgSidebar     = Color3.fromRGB(19, 19, 22),
    bgCard        = Color3.fromRGB(23, 23, 27),
    bgHeader      = Color3.fromRGB(19, 19, 22),
    bgInput       = Color3.fromRGB(17, 17, 20),
    bgDropdown    = Color3.fromRGB(20, 20, 24),
    bgHover       = Color3.fromRGB(34, 34, 40),
    border        = Color3.fromRGB(46, 46, 54),
    borderAccent  = Color3.fromRGB(92, 92, 104),
    accent        = Color3.fromRGB(244, 244, 245),
    accentSoft    = Color3.fromRGB(34, 34, 40),
    good          = Color3.fromRGB(52, 211, 153),
    warn          = Color3.fromRGB(251, 191, 36),
    bad           = Color3.fromRGB(248, 113, 113),
    text          = Color3.fromRGB(244, 244, 245),
    textDark      = Color3.fromRGB(18, 18, 21),
    textMuted     = Color3.fromRGB(161, 161, 170),
    textDim       = Color3.fromRGB(113, 113, 122),
    pillOff       = Color3.fromRGB(39, 39, 44),
    knobOff       = Color3.fromRGB(212, 212, 216),
}

C.BANNERS = {
    "Standard",
    "goldenage",
    "cloverrivals",
    "tempest",
    "magus",
    "greattomb",
    "adolla",
}

C.RAID_DIFFS = {
    { label = "Normal (1)", value = 1 },
    { label = "Nightmare (2)", value = 2 },
    { label = "Abyss (3)", value = 3 },
}

C.RAID_BOSSES_DEFAULT = {
    "raid_gun",
    "rb_golem",
    "rb_twin",
    "rb_flame",
    "rb_skull",
    "rb_frost",
    "rb_void",
    "sb_gold",
}

C.STORY_PLANS = { "Progress", "Repeat", "Three-Star" }
C.STORY_DIFFS = { "Highest Unlocked", "1", "2", "3", "4" }
C.GEM_RESERVES = { "0", "5000", "20000", "50000" }
C.RESET_WAVES = { "10", "25", "50", "100" }
C.BANK_BOSSES = { "0", "1", "3", "5" }
C.RUN_LIMITS = { "0", "5", "10", "20" }
C.SPEEDS = { "1", "2", "3" }

-- Mutable runtime state (all spending toggles default OFF and never join Auto All)
C.State = {
    alive = true,
    busyMode = nil,
    stockUrl = "",
    stockToken = "",
    status = {
        master = "Idle",
        story = "Idle",
        raid = "Idle",
        rush = "Idle",
        boss = "Idle",
        summon = "Idle (manual)",
        equip = "Idle",
        upgrade = "Idle (manual)",
        claim = "Idle",
        monitor = "Waiting",
    },
    toggles = {
        -- Non-spending automation (eligible for Auto All)
        autoAll = false,
        priorityEnabled = false,
        autoBattle = false,
        autoStory = false,
        autoRaid = false,
        autoElemRush = false,
        autoBossRush = false,
        autoWorldBoss = false,
        autoGuildBoss = false,
        autoSecretBoss = false,
        autoArena = false,
        autoSpeedrun = false,
        autoWaveReset = false,
        autoSpecials = false,
        autoGearAbilities = false,
        autoClaim = false,
        autoBestHeroes = false,
        autoBestPet = false,
        autoBestGear = false,
        antiAfk = false,
        autoMonitor = true,
        -- Resource-spending toggles (ALWAYS default OFF, NEVER in Auto All)
        autoSummon = false,
        autoLevel80 = false,
        autoDupe5 = false,
        autoGear5 = false,
        autoHatch = false,
        useElemKeys = false,
        useReviveTokens = false,
    },
    opts = {
        storyPlan = "Progress",
        storyDiff = "Highest Unlocked",
        storyChapter = "1",
        storyStage = "1",
        raidBoss = "raid_gun",
        raidDiff = "Normal (1)",
        elemBoss = "",
        rushBoss = "",
        bankAfterBoss = "0",
        runChapter = "1",
        runDiff = "1",
        runLimit = "0",
        waveResetAt = "50",
        battleSpeed = "2",
        banner = "Standard",
        gemReserve = "20000",
        monitorInterval = "60",
    },
    counters = {
        summonPulls = 0,
        summonErrors = 0,
        secretHits = 0,
        guildBossErrors = 0,
        speedrunCount = 0,
        snapshotsSent = 0,
    },
}

C.NON_SPENDING_KEYS = {
    "autoBattle",
    "autoStory",
    "autoRaid",
    "autoClaim",
    "autoBestHeroes",
    "autoBestPet",
    "autoBestGear",
    "antiAfk",
}

function C.rand(minS, maxS)
    return minS + math.random() * (maxS - minS)
end

function C.raidDiffIndex()
    local label = C.State.opts.raidDiff
    for _, item in ipairs(C.RAID_DIFFS) do
        if item.label == label then return item.value end
    end
    return 1
end

function C.stopAll()
    for k, _ in pairs(C.State.toggles) do
        if k ~= "autoMonitor" then
            C.State.toggles[k] = false
        end
    end
    C.State.status.master = "Stopped all"
end

return C
