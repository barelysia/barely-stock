-- Barely Stock v2 :: modules/ui.lua
-- Modular dark glassmorphic UI with sidebar, cards, toggle pills, and true dropdown lists.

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
    local cg = game:GetService("CoreGui")
    local existing = cg:FindFirstChild(name)
    if existing then return existing end
    local lp = Players.LocalPlayer
    if lp then
        local pg = lp:FindFirstChild("PlayerGui")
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
        Transparency = trans or 0.45,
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

    -- Active dropdown popup layer (click outside closes)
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

    -- Floating reopen button
    local reopen = make("TextButton", {
        Name = "ReopenBtn",
        Size = UDim2.new(0, 48, 0, 48),
        Position = UDim2.new(0, 16, 0.5, -24),
        BackgroundColor3 = T.accent,
        Text = "BS",
        TextColor3 = T.text,
        Font = Enum.Font.GothamBold,
        TextSize = 15,
        Visible = false,
        ZIndex = 20,
    }, sg)
    corner(reopen, 24)
    stroke(reopen, T.text, 1, 0.65)
    makeDraggable(reopen, reopen)

    -- Main window
    local win = make("Frame", {
        Name = "MainWindow",
        Size = UDim2.new(0, 740, 0, 460),
        Position = UDim2.new(0.5, -370, 0.5, -230),
        BackgroundColor3 = T.bgPrimary,
        Active = true,
        ZIndex = 10,
    }, sg)
    corner(win, 12)
    stroke(win, T.border, 1, 0.25)

    -- Header bar
    local header = make("Frame", {
        Size = UDim2.new(1, 0, 0, 46),
        BackgroundColor3 = T.bgHeader,
        ZIndex = 11,
    }, win)
    corner(header, 12)
    make("Frame", { Size = UDim2.new(1, 0, 0, 12), Position = UDim2.new(0, 0, 1, -12), BackgroundColor3 = T.bgHeader, BorderSizePixel = 0, ZIndex = 11 }, header)
    make("Frame", { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BackgroundColor3 = T.border, BorderSizePixel = 0, ZIndex = 12 }, header)
    makeDraggable(header, win)

    make("TextLabel", {
        Size = UDim2.new(0, 220, 1, 0),
        Position = UDim2.new(0, 16, 0, 0),
        BackgroundTransparency = 1,
        Text = cfg.TITLE .. "  " .. cfg.SUBTITLE,
        TextColor3 = T.text,
        Font = Enum.Font.GothamBold,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 12,
    }, header)

    local minBtn = make("TextButton", {
        Size = UDim2.new(0, 30, 0, 26),
        Position = UDim2.new(1, -74, 0.5, -13),
        BackgroundColor3 = T.bgCard,
        Text = "-",
        TextColor3 = T.text,
        Font = Enum.Font.GothamBold,
        TextSize = 16,
        ZIndex = 12,
    }, header)
    corner(minBtn, 6)

    local closeBtn = make("TextButton", {
        Size = UDim2.new(0, 30, 0, 26),
        Position = UDim2.new(1, -38, 0.5, -13),
        BackgroundColor3 = Color3.fromRGB(64, 24, 34),
        Text = "X",
        TextColor3 = T.bad,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        ZIndex = 12,
    }, header)
    corner(closeBtn, 6)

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

    -- Sidebar
    local sidebar = make("Frame", {
        Size = UDim2.new(0, 148, 1, -46),
        Position = UDim2.new(0, 0, 0, 46),
        BackgroundColor3 = T.bgSidebar,
        BorderSizePixel = 0,
        ZIndex = 11,
    }, win)
    make("Frame", { Size = UDim2.new(0, 1, 1, 0), Position = UDim2.new(1, -1, 0, 0), BackgroundColor3 = T.border, BorderSizePixel = 0, ZIndex = 12 }, sidebar)

    local navList = make("Frame", {
        Size = UDim2.new(1, -16, 1, -60),
        Position = UDim2.new(0, 8, 0, 10),
        BackgroundTransparency = 1,
        ZIndex = 12,
    }, sidebar)
    make("UIListLayout", { Padding = UDim.new(0, 6) }, navList)

    local lp = Players.LocalPlayer
    local acctChip = make("TextLabel", {
        Size = UDim2.new(1, -16, 0, 38),
        Position = UDim2.new(0, 8, 1, -46),
        BackgroundColor3 = T.bgInput,
        Text = lp and lp.Name or "Account",
        TextColor3 = T.textMuted,
        Font = Enum.Font.GothamMedium,
        TextSize = 11,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ZIndex = 12,
    }, sidebar)
    corner(acctChip, 8)
    stroke(acctChip, T.border, 1, 0.5)

    -- Content container
    local content = make("Frame", {
        Size = UDim2.new(1, -148, 1, -46),
        Position = UDim2.new(0, 148, 0, 46),
        BackgroundTransparency = 1,
        ZIndex = 11,
    }, win)

    local tabs = {}
    local tabBtns = {}

    local app = {
        gui = sg,
        win = win,
        tabs = tabs,
        toggleUpdaters = {},
        statusLabels = {},
    }

    function app.addTab(name)
        local scroll = make("ScrollingFrame", {
            Size = UDim2.new(1, -16, 1, -16),
            Position = UDim2.new(0, 8, 0, 8),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ScrollBarThickness = 4,
            ScrollBarImageColor3 = T.border,
            CanvasSize = UDim2.new(0, 0, 0, 0),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            Visible = false,
            ZIndex = 12,
        }, content)
        make("UIListLayout", { Padding = UDim.new(0, 10) }, scroll)

        local btn = make("TextButton", {
            Size = UDim2.new(1, 0, 0, 34),
            BackgroundColor3 = T.bgSidebar,
            Text = "  " .. name,
            TextColor3 = T.textMuted,
            Font = Enum.Font.GothamMedium,
            TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 12,
        }, navList)
        corner(btn, 8)

        btn.MouseButton1Click:Connect(function()
            closeMenu()
            for tName, frame in pairs(tabs) do
                frame.Visible = (tName == name)
                tabBtns[tName].BackgroundColor3 = (tName == name) and T.accentSoft or T.bgSidebar
                tabBtns[tName].TextColor3 = (tName == name) and T.text or T.textMuted
            end
        end)

        tabs[name] = scroll
        tabBtns[name] = btn
        return scroll
    end

    function app.selectTab(name)
        closeMenu()
        for tName, frame in pairs(tabs) do
            frame.Visible = (tName == name)
            tabBtns[tName].BackgroundColor3 = (tName == name) and T.accentSoft or T.bgSidebar
            tabBtns[tName].TextColor3 = (tName == name) and T.text or T.textMuted
        end
    end

    function app.addCard(parent, title, statusKey)
        local card = make("Frame", {
            Size = UDim2.new(1, -6, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundColor3 = T.bgCard,
            ZIndex = 12,
        }, parent)
        corner(card, 10)
        stroke(card, T.border, 1, 0.4)
        make("UIPadding", {
            PaddingTop = UDim.new(0, 10),
            PaddingBottom = UDim.new(0, 10),
            PaddingLeft = UDim.new(0, 12),
            PaddingRight = UDim.new(0, 12),
        }, card)
        make("UIListLayout", { Padding = UDim.new(0, 6) }, card)

        local top = make("Frame", { Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, ZIndex = 13 }, card)
        make("TextLabel", {
            Size = UDim2.new(0.55, 0, 1, 0),
            BackgroundTransparency = 1,
            Text = title,
            TextColor3 = T.text,
            Font = Enum.Font.GothamBold,
            TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 13,
        }, top)

        if statusKey then
            local sl = make("TextLabel", {
                Size = UDim2.new(0.45, 0, 1, 0),
                Position = UDim2.new(0.55, 0, 0, 0),
                BackgroundTransparency = 1,
                Text = cfg.State.status[statusKey] or "Idle",
                TextColor3 = T.textMuted,
                Font = Enum.Font.Gotham,
                TextSize = 11,
                TextXAlignment = Enum.TextXAlignment.Right,
                TextTruncate = Enum.TextTruncate.AtEnd,
                ZIndex = 13,
            }, top)
            app.statusLabels[statusKey] = sl
        end
        return card
    end

    function app.addToggle(card, label, stateKey, onChanged)
        local row = make("Frame", { Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1, ZIndex = 13 }, card)
        make("TextLabel", {
            Size = UDim2.new(1, -56, 1, 0),
            BackgroundTransparency = 1,
            Text = label,
            TextColor3 = T.text,
            Font = Enum.Font.Gotham,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 13,
        }, row)

        local pill = make("TextButton", {
            Size = UDim2.new(0, 44, 0, 22),
            Position = UDim2.new(1, -44, 0.5, -11),
            BackgroundColor3 = cfg.State.toggles[stateKey] and T.accent or T.pillOff,
            Text = "",
            ZIndex = 13,
        }, row)
        corner(pill, 11)

        local knob = make("Frame", {
            Size = UDim2.new(0, 16, 0, 16),
            Position = cfg.State.toggles[stateKey] and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8),
            BackgroundColor3 = T.text,
            ZIndex = 14,
        }, pill)
        corner(knob, 8)

        local function paint(val)
            pcall(function()
                TweenService:Create(pill, TweenInfo.new(0.14), { BackgroundColor3 = val and T.accent or T.pillOff }):Play()
                TweenService:Create(knob, TweenInfo.new(0.14), { Position = val and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8) }):Play()
            end)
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
                lbl.Text = tostring(cfg.State.status[k] or "Idle")
            end)
        end
    end

    function app.addButton(card, label, onClick, isDanger)
        local btn = make("TextButton", {
            Size = UDim2.new(1, 0, 0, 30),
            BackgroundColor3 = isDanger and Color3.fromRGB(76, 26, 36) or T.accentSoft,
            Text = label,
            TextColor3 = isDanger and T.bad or T.text,
            Font = Enum.Font.GothamMedium,
            TextSize = 12,
            ZIndex = 13,
        }, card)
        corner(btn, 7)
        stroke(btn, isDanger and T.bad or T.accent, 1, 0.55)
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
            TextSize = 11,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 13,
        }, card)
    end

    -- True dropdown list (click opens overlay menu, click outside closes)
    function app.addDropdown(card, label, optKey, options, onSelect)
        local row = make("Frame", { Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1, ZIndex = 13 }, card)
        make("TextLabel", {
            Size = UDim2.new(0.46, 0, 1, 0),
            BackgroundTransparency = 1,
            Text = label,
            TextColor3 = T.textMuted,
            Font = Enum.Font.Gotham,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 13,
        }, row)

        local trigger = make("TextButton", {
            Size = UDim2.new(0.54, 0, 1, 0),
            Position = UDim2.new(0.46, 0, 0, 0),
            BackgroundColor3 = T.bgInput,
            Text = tostring(cfg.State.opts[optKey] or options[1] or "Select") .. "  v",
            TextColor3 = T.text,
            Font = Enum.Font.GothamMedium,
            TextSize = 11,
            TextTruncate = Enum.TextTruncate.AtEnd,
            ZIndex = 13,
        }, row)
        corner(trigger, 6)
        stroke(trigger, T.border, 1, 0.35)

        trigger.MouseButton1Click:Connect(function()
            if activeMenu then
                closeMenu()
                return
            end
            popupOverlay.Visible = true
            local abs = trigger.AbsolutePosition
            local sz = trigger.AbsoluteSize
            local listH = math.min(200, (#options * 28) + 8)
            local menu = make("ScrollingFrame", {
                Size = UDim2.new(0, math.max(160, sz.X), 0, listH),
                Position = UDim2.new(0, abs.X, 0, abs.Y + sz.Y + 4),
                BackgroundColor3 = T.bgDropdown,
                BorderSizePixel = 0,
                ScrollBarThickness = 4,
                CanvasSize = UDim2.new(0, 0, 0, (#options * 28) + 8),
                ZIndex = 50,
            }, sg)
            corner(menu, 8)
            stroke(menu, T.borderAccent, 1, 0.25)
            make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }, menu)
            make("UIListLayout", { Padding = UDim.new(0, 2) }, menu)

            for _, opt in ipairs(options) do
                local val = tostring(opt)
                local itemBtn = make("TextButton", {
                    Size = UDim2.new(1, -4, 0, 26),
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
                    trigger.Text = val .. "  v"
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
