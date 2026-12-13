-- Barely Stock v2 :: modules/ui.lua
-- Monochrome matte 2-column hub UI (Barely Stock branding).
-- Includes: sidebar, collapsible cards, ON/OFF text pills, full-width dropdowns, watermark.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local U = {}

function U.findGui(name)
    local ok, hui = pcall(function() return gethui and gethui() end)
    if ok and hui then
        local g = hui:FindFirstChild(name)
        if g then return g end
    end
    local okC, cg = pcall(function() return game:GetService("CoreGui") end)
    if okC and cg then
        local existing = cg:FindFirstChild(name)
        if existing then return existing end
    end
    local lp = Players.LocalPlayer
    if lp then
        local pg = lp:FindFirstChildOfClass("PlayerGui")
        if pg then return pg:FindFirstChild(name) end
    end
    return nil
end

local function make(cls, props, parent)
    local inst = Instance.new(cls)
    for k, v in pairs(props or {}) do
        inst[k] = v
    end
    if parent then inst.Parent = parent end
    return inst
end

local function corner(parent, r)
    return make("UICorner", { CornerRadius = UDim.new(0, r or 8) }, parent)
end

local function stroke(parent, col, thick, trans)
    return make("UIStroke", {
        Color = col,
        Thickness = thick or 1,
        Transparency = trans or 0.25,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, parent)
end

local function makeDraggable(handle, target)
    local dragging, dragInput, dragStart, startPos = false, nil, nil, nil
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = target.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    handle.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and input == dragInput then
            local delta = input.Position - dragStart
            target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
end

function U.createApp(cfg)
    local T = cfg.Theme
    local guiName = "BarelyStockV2"
    local old = U.findGui(guiName)
    if old then pcall(function() old:Destroy() end) end

    local sg = nil
    local candidates = {}
    local okH, hui = pcall(function() return gethui and gethui() end)
    if okH and hui then table.insert(candidates, hui) end
    local okC, cg = pcall(function() return game:GetService("CoreGui") end)
    if okC and cg then table.insert(candidates, cg) end
    local lpLocal = Players.LocalPlayer
    if lpLocal then
        local pg = lpLocal:FindFirstChildOfClass("PlayerGui") or lpLocal:WaitForChild("PlayerGui", 5)
        if pg then table.insert(candidates, pg) end
    end
    for _, par in ipairs(candidates) do
        local okSg, created = pcall(function()
            return make("ScreenGui", {
                Name = guiName,
                ResetOnSpawn = false,
                ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
                IgnoreGuiInset = true,
            }, par)
        end)
        if okSg and created then
            sg = created
            break
        end
    end
    if not sg then
        error("Could not create ScreenGui in gethui, CoreGui, or PlayerGui")
    end

    -- Dropdown overlay (click outside closes)
    local popupOverlay = make("TextButton", {
        Name = "DropdownOverlay",
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        Text = "",
        Visible = false,
        ZIndex = 40,
    }, sg)

    local activeMenu = nil
    local function closeMenu()
        if activeMenu then
            activeMenu:Destroy()
            activeMenu = nil
        end
        popupOverlay.Visible = false
    end
    popupOverlay.MouseButton1Click:Connect(closeMenu)

    -- Bottom-left floating watermark bar
    local watermark = make("Frame", {
        Name = "Watermark",
        Size = UDim2.new(0, 260, 0, 28),
        Position = UDim2.new(0, 14, 1, -40),
        BackgroundColor3 = T.bgSidebar,
        BackgroundTransparency = 0.15,
        ZIndex = 18,
    }, sg)
    corner(watermark, 6)
    stroke(watermark, T.border, 1, 0.25)
    make("TextLabel", {
        Size = UDim2.new(1, -16, 1, 0),
        Position = UDim2.new(0, 8, 0, 0),
        BackgroundTransparency = 1,
        Text = "Barely Stock  |  Anime Pixel Legends",
        TextColor3 = T.textMuted,
        Font = Enum.Font.GothamMedium,
        TextSize = 11,
        ZIndex = 19,
    }, watermark)

    -- Floating reopen button
    local reopen = make("TextButton", {
        Name = "ReopenBtn",
        Size = UDim2.new(0, 44, 0, 44),
        Position = UDim2.new(0, 14, 0.5, -22),
        BackgroundColor3 = T.bgCard,
        Text = "B",
        TextColor3 = T.text,
        Font = Enum.Font.GothamBold,
        TextSize = 18,
        Visible = false,
        ZIndex = 20,
    }, sg)
    corner(reopen, 10)
    stroke(reopen, T.borderAccent, 1, 0.15)
    makeDraggable(reopen, reopen)

    -- Main window (matte monochrome floating modal)
    local win = make("Frame", {
        Name = "MainWindow",
        Size = UDim2.new(0, 740, 0, 460),
        Position = UDim2.new(0.5, -370, 0.5, -230),
        BackgroundColor3 = T.bgPrimary,
        Active = true,
        ZIndex = 10,
    }, sg)
    corner(win, 14)
    stroke(win, T.border, 1, 0.15)

    -- Left Sidebar
    local sidebar = make("Frame", {
        Size = UDim2.new(0, 162, 1, 0),
        BackgroundColor3 = T.bgSidebar,
        BorderSizePixel = 0,
        ZIndex = 11,
    }, win)
    corner(sidebar, 14)
    make("Frame", { Size = UDim2.new(0, 14, 1, 0), Position = UDim2.new(1, -14, 0, 0), BackgroundColor3 = T.bgSidebar, BorderSizePixel = 0, ZIndex = 11 }, sidebar)
    make("Frame", { Size = UDim2.new(0, 1, 1, 0), Position = UDim2.new(1, -1, 0, 0), BackgroundColor3 = T.border, BorderSizePixel = 0, ZIndex = 12 }, sidebar)

    -- Brand header inside sidebar
    local brandBox = make("Frame", { Size = UDim2.new(1, -20, 0, 44), Position = UDim2.new(0, 12, 0, 12), BackgroundTransparency = 1, ZIndex = 12 }, sidebar)
    local badge = make("TextLabel", {
        Size = UDim2.new(0, 32, 0, 32),
        Position = UDim2.new(0, 0, 0.5, -16),
        BackgroundColor3 = T.text,
        Text = "B",
        TextColor3 = T.textDark,
        Font = Enum.Font.GothamBold,
        TextSize = 16,
        ZIndex = 13,
    }, brandBox)
    corner(badge, 8)
    make("TextLabel", {
        Size = UDim2.new(1, -40, 0, 18),
        Position = UDim2.new(0, 40, 0, 5),
        BackgroundTransparency = 1,
        Text = cfg.TITLE,
        TextColor3 = T.text,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 13,
    }, brandBox)
    make("TextLabel", {
        Size = UDim2.new(1, -40, 0, 14),
        Position = UDim2.new(0, 40, 0, 22),
        BackgroundTransparency = 1,
        Text = "by barelysia",
        TextColor3 = T.textDim,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 13,
    }, brandBox)
    makeDraggable(brandBox, win)

    local navList = make("Frame", {
        Size = UDim2.new(1, -18, 1, -118),
        Position = UDim2.new(0, 9, 0, 66),
        BackgroundTransparency = 1,
        ZIndex = 12,
    }, sidebar)
    make("UIListLayout", { Padding = UDim.new(0, 4) }, navList)

    -- Account chip in sidebar footer
    local lp = Players.LocalPlayer
    local acctChip = make("Frame", {
        Size = UDim2.new(1, -18, 0, 38),
        Position = UDim2.new(0, 9, 1, -48),
        BackgroundColor3 = T.bgInput,
        ZIndex = 12,
    }, sidebar)
    corner(acctChip, 8)
    stroke(acctChip, T.border, 1, 0.35)
    local avatarDot = make("TextLabel", {
        Size = UDim2.new(0, 24, 0, 24),
        Position = UDim2.new(0, 7, 0.5, -12),
        BackgroundColor3 = T.hover or T.bgHover,
        Text = string.sub(lp and lp.Name or "B", 1, 1),
        TextColor3 = T.text,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        ZIndex = 13,
    }, acctChip)
    corner(avatarDot, 12)
    make("TextLabel", {
        Size = UDim2.new(1, -40, 1, 0),
        Position = UDim2.new(0, 37, 0, 0),
        BackgroundTransparency = 1,
        Text = lp and lp.Name or "Account",
        TextColor3 = T.textMuted,
        Font = Enum.Font.GothamMedium,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ZIndex = 13,
    }, acctChip)

    -- Right content pane
    local rightPane = make("Frame", {
        Size = UDim2.new(1, -162, 1, 0),
        Position = UDim2.new(0, 162, 0, 0),
        BackgroundTransparency = 1,
        ZIndex = 11,
    }, win)

    -- Top bar inside right pane
    local topBar = make("Frame", { Size = UDim2.new(1, 0, 0, 48), BackgroundTransparency = 1, ZIndex = 12 }, rightPane)
    make("Frame", { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BackgroundColor3 = T.border, BorderSizePixel = 0, ZIndex = 12 }, topBar)
    makeDraggable(topBar, win)

    local pageTitle = make("TextLabel", {
        Size = UDim2.new(1, -96, 1, 0),
        Position = UDim2.new(0, 18, 0, 0),
        BackgroundTransparency = 1,
        Text = "Home",
        TextColor3 = T.text,
        Font = Enum.Font.GothamBold,
        TextSize = 15,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 13,
    }, topBar)

    local minBtn = make("TextButton", {
        Size = UDim2.new(0, 28, 0, 26),
        Position = UDim2.new(1, -68, 0.5, -13),
        BackgroundColor3 = T.bgCard,
        Text = "-",
        TextColor3 = T.textMuted,
        Font = Enum.Font.GothamBold,
        TextSize = 15,
        ZIndex = 13,
    }, topBar)
    corner(minBtn, 6)
    stroke(minBtn, T.border, 1, 0.4)

    local closeBtn = make("TextButton", {
        Size = UDim2.new(0, 28, 0, 26),
        Position = UDim2.new(1, -36, 0.5, -13),
        BackgroundColor3 = T.bgCard,
        Text = "X",
        TextColor3 = T.textMuted,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        ZIndex = 13,
    }, topBar)
    corner(closeBtn, 6)
    stroke(closeBtn, T.border, 1, 0.4)

    minBtn.MouseButton1Click:Connect(function()
        closeMenu()
        win.Visible = false
        reopen.Visible = true
    end)
    reopen.MouseButton1Click:Connect(function()
        win.Visible = true
        reopen.Visible = false
    end)
    closeBtn.MouseButton1Click:Connect(function()
        closeMenu()
        cfg.State.alive = false
        cfg.stopAll()
        sg:Destroy()
    end)

    local bodyArea = make("Frame", {
        Size = UDim2.new(1, 0, 1, -48),
        Position = UDim2.new(0, 0, 0, 48),
        BackgroundTransparency = 1,
        ZIndex = 11,
    }, rightPane)

    local tabs = {}
    local tabBtns = {}
    local tabStrokes = {}
    local cardCounts = {}

    local app = {
        gui = sg,
        win = win,
        watermark = watermark,
        tabs = tabs,
        toggleUpdaters = {},
        statusLabels = {},
    }

    function app.selectTab(name)
        closeMenu()
        pageTitle.Text = name
        for tName, frame in pairs(tabs) do
            local active = (tName == name)
            frame.Visible = active
            tabBtns[tName].BackgroundColor3 = active and T.accentSoft or T.bgSidebar
            tabBtns[tName].TextColor3 = active and T.text or T.textMuted
            tabStrokes[tName].Transparency = active and 0.25 or 1
        end
    end

    function app.addTab(name)
        local scroll = make("ScrollingFrame", {
            Size = UDim2.new(1, -20, 1, -16),
            Position = UDim2.new(0, 10, 0, 8),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ScrollBarThickness = 3,
            ScrollBarImageColor3 = T.borderAccent,
            CanvasSize = UDim2.new(0, 0, 0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            Visible = false,
            ZIndex = 12,
        }, bodyArea)

        -- 2-column grid layout container (left & right vertical columns)
        local cols = make("Frame", {
            Size = UDim2.new(1, -6, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            ZIndex = 12,
        }, scroll)
        local leftCol = make("Frame", {
            Name = "LeftCol",
            Size = UDim2.new(0.5, -5, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            ZIndex = 12,
        }, cols)
        make("UIListLayout", { Padding = UDim.new(0, 10) }, leftCol)

        local rightCol = make("Frame", {
            Name = "RightCol",
            Size = UDim2.new(0.5, -5, 0, 0),
            Position = UDim2.new(0.5, 5, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            ZIndex = 12,
        }, cols)
        make("UIListLayout", { Padding = UDim.new(0, 10) }, rightCol)

        local btn = make("TextButton", {
            Size = UDim2.new(1, 0, 0, 32),
            BackgroundColor3 = T.bgSidebar,
            Text = "   " .. name,
            TextColor3 = T.textMuted,
            Font = Enum.Font.GothamMedium,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 12,
        }, navList)
        corner(btn, 7)
        local bs = stroke(btn, T.borderAccent, 1, 1)

        btn.MouseButton1Click:Connect(function()
            app.selectTab(name)
        end)

        tabs[name] = scroll
        tabBtns[name] = btn
        tabStrokes[name] = bs
        cardCounts[scroll] = 0
        return scroll
    end

    function app.addCard(tabScroll, title, statusKey)
        local idx = cardCounts[tabScroll] or 0
        cardCounts[tabScroll] = idx + 1
        local cols = tabScroll:FindFirstChildOfClass("Frame")
        local targetCol = cols and ((idx % 2 == 0) and cols:FindFirstChild("LeftCol") or cols:FindFirstChild("RightCol")) or tabScroll

        local card = make("Frame", {
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundColor3 = T.bgCard,
            ZIndex = 12,
        }, targetCol)
        corner(card, 10)
        stroke(card, T.border, 1, 0.25)
        make("UIPadding", {
            PaddingTop = UDim.new(0, 10),
            PaddingBottom = UDim.new(0, 10),
            PaddingLeft = UDim.new(0, 12),
            PaddingRight = UDim.new(0, 12),
        }, card)
        make("UIListLayout", { Padding = UDim.new(0, 7) }, card)

        local head = make("Frame", { Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, ZIndex = 13 }, card)
        make("TextLabel", {
            Size = UDim2.new(1, -24, 1, 0),
            BackgroundTransparency = 1,
            Text = title,
            TextColor3 = T.text,
            Font = Enum.Font.GothamBold,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 13,
        }, head)
        local chev = make("TextButton", {
            Size = UDim2.new(0, 20, 0, 20),
            Position = UDim2.new(1, -20, 0, 0),
            BackgroundTransparency = 1,
            Text = "v",
            TextColor3 = T.textMuted,
            Font = Enum.Font.GothamBold,
            TextSize = 11,
            ZIndex = 13,
        }, head)
        make("Frame", { Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = T.border, BorderSizePixel = 0, ZIndex = 13 }, card)

        local body = make("Frame", {
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            ZIndex = 13,
        }, card)
        make("UIListLayout", { Padding = UDim.new(0, 7) }, body)

        if statusKey then
            local sl = make("TextLabel", {
                Size = UDim2.new(1, 0, 0, 14),
                BackgroundTransparency = 1,
                Text = "Status: " .. tostring(cfg.State.status[statusKey] or "Idle"),
                TextColor3 = T.textDim,
                Font = Enum.Font.Gotham,
                TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd,
                ZIndex = 13,
            }, body)
            app.statusLabels[statusKey] = sl
        end

        local collapsed = false
        chev.MouseButton1Click:Connect(function()
            collapsed = not collapsed
            body.Visible = not collapsed
            chev.Text = collapsed and ">" or "v"
        end)

        return body
    end

    -- Signature monochrome ON/OFF text pill switch
    function app.addToggle(card, label, stateKey, onChanged)
        local row = make("Frame", { Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, ZIndex = 13 }, card)
        make("TextLabel", {
            Size = UDim2.new(1, -60, 1, 0),
            BackgroundTransparency = 1,
            Text = label,
            TextColor3 = T.text,
            Font = Enum.Font.Gotham,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            ZIndex = 13,
        }, row)

        local on0 = cfg.State.toggles[stateKey]
        local pill = make("TextButton", {
            Size = UDim2.new(0, 52, 0, 22),
            Position = UDim2.new(1, -52, 0.5, -11),
            BackgroundColor3 = on0 and T.text or T.pillOff,
            Text = "",
            ZIndex = 13,
        }, row)
        corner(pill, 11)
        local ps = stroke(pill, T.border, 1, 0.4)

        local stateTxt = make("TextLabel", {
            Size = UDim2.new(0, 26, 1, 0),
            Position = on0 and UDim2.new(0, 5, 0, 0) or UDim2.new(1, -29, 0, 0),
            BackgroundTransparency = 1,
            Text = on0 and "ON" or "OFF",
            TextColor3 = on0 and T.textDark or T.textDim,
            Font = Enum.Font.GothamBold,
            TextSize = 9,
            ZIndex = 14,
        }, pill)

        local knob = make("Frame", {
            Size = UDim2.new(0, 16, 0, 16),
            Position = on0 and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8),
            BackgroundColor3 = on0 and T.textDark or T.knobOff,
            ZIndex = 14,
        }, pill)
        corner(knob, 8)

        local function paint(val)
            stateTxt.Text = val and "ON" or "OFF"
            stateTxt.TextColor3 = val and T.textDark or T.textDim
            stateTxt.Position = val and UDim2.new(0, 5, 0, 0) or UDim2.new(1, -29, 0, 0)
            pcall(function()
                TweenService:Create(pill, TweenInfo.new(0.12), { BackgroundColor3 = val and T.text or T.pillOff }):Play()
                TweenService:Create(knob, TweenInfo.new(0.12), {
                    Position = val and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8),
                    BackgroundColor3 = val and T.textDark or T.knobOff,
                }):Play()
            end)
            ps.Transparency = val and 1 or 0.4
        end

        pill.MouseButton1Click:Connect(function()
            local nextVal = not cfg.State.toggles[stateKey]
            cfg.State.toggles[stateKey] = nextVal
            paint(nextVal)
            if onChanged then pcall(onChanged, nextVal) end
        end)

        app.toggleUpdaters[stateKey] = paint
    end

    function app.refreshToggles()
        for k, paint in pairs(app.toggleUpdaters) do
            pcall(paint, cfg.State.toggles[k])
        end
    end

    function app.refreshStatus()
        for k, lbl in pairs(app.statusLabels) do
            pcall(function()
                lbl.Text = "Status: " .. tostring(cfg.State.status[k] or "Idle")
            end)
        end
    end

    function app.addButton(card, label, onClick, isDanger)
        local btn = make("TextButton", {
            Size = UDim2.new(1, 0, 0, 30),
            BackgroundColor3 = T.bgInput,
            Text = label,
            TextColor3 = isDanger and T.bad or T.text,
            Font = Enum.Font.GothamMedium,
            TextSize = 11,
            ZIndex = 13,
        }, card)
        corner(btn, 7)
        stroke(btn, isDanger and T.bad or T.border, 1, isDanger and 0.45 or 0.25)
        btn.MouseButton1Click:Connect(function()
            if onClick then task.spawn(function() pcall(onClick) end) end
        end)
        return btn
    end

    function app.addNote(card, text)
        return make("TextLabel", {
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Text = text,
            TextColor3 = T.textDim,
            Font = Enum.Font.Gotham,
            TextSize = 10,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 13,
        }, card)
    end

    -- Full-width dark dropdown list (click opens overlay, click outside closes)
    function app.addDropdown(card, label, optKey, options, onSelect)
        local wrap = make("Frame", {
            Size = UDim2.new(1, 0, 0, 44),
            BackgroundTransparency = 1,
            ZIndex = 13,
        }, card)
        make("TextLabel", {
            Size = UDim2.new(1, 0, 0, 14),
            BackgroundTransparency = 1,
            Text = label,
            TextColor3 = T.textMuted,
            Font = Enum.Font.Gotham,
            TextSize = 10,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 13,
        }, wrap)

        local trigger = make("TextButton", {
            Size = UDim2.new(1, 0, 0, 28),
            Position = UDim2.new(0, 0, 0, 16),
            BackgroundColor3 = T.bgInput,
            Text = "  " .. tostring(cfg.State.opts[optKey] or options[1] or "Select"),
            TextColor3 = T.text,
            Font = Enum.Font.GothamMedium,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            ZIndex = 13,
        }, wrap)
        corner(trigger, 6)
        stroke(trigger, T.border, 1, 0.25)
        make("TextLabel", {
            Size = UDim2.new(0, 20, 1, 0),
            Position = UDim2.new(1, -22, 0, 0),
            BackgroundTransparency = 1,
            Text = "v",
            TextColor3 = T.textMuted,
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            ZIndex = 14,
        }, trigger)

        trigger.MouseButton1Click:Connect(function()
            if activeMenu then
                closeMenu()
                return
            end
            popupOverlay.Visible = true
            local abs = trigger.AbsolutePosition
            local sz = trigger.AbsoluteSize
            local listH = math.min(180, (#options * 26) + 8)
            local menu = make("ScrollingFrame", {
                Size = UDim2.new(0, math.max(150, sz.X), 0, listH),
                Position = UDim2.new(0, abs.X, 0, abs.Y + sz.Y + 4),
                BackgroundColor3 = T.bgDropdown,
                BorderSizePixel = 0,
                ScrollBarThickness = 3,
                CanvasSize = UDim2.new(0, 0, 0, (#options * 26) + 8),
                ZIndex = 50,
            }, sg)
            corner(menu, 7)
            stroke(menu, T.borderAccent, 1, 0.2)
            make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }, menu)
            make("UIListLayout", { Padding = UDim.new(0, 2) }, menu)

            for _, opt in ipairs(options) do
                local val = tostring(opt)
                local itemBtn = make("TextButton", {
                    Size = UDim2.new(1, -4, 0, 24),
                    BackgroundColor3 = (cfg.State.opts[optKey] == val) and T.accentSoft or T.bgDropdown,
                    Text = "  " .. val,
                    TextColor3 = T.text,
                    Font = Enum.Font.Gotham,
                    TextSize = 11,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 51,
                }, menu)
                corner(itemBtn, 5)
                itemBtn.MouseButton1Click:Connect(function()
                    cfg.State.opts[optKey] = val
                    trigger.Text = "  " .. val
                    closeMenu()
                    if onSelect then pcall(onSelect, val) end
                end)
            end
            activeMenu = menu
        end)
    end

    return app
end

return U
