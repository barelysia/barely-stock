-- Barely Stock in-game GUI for Anime Pixel Legends.
-- Script-hub style window: sidebar tabs, account stats, a live stock
-- list, monitor controls that send snapshots to your own dashboard
-- server, and a Farm tab that uses the game's own auto pathways.
--
-- Config: replace the two placeholders below with your dashboard URL
-- (for example http://192.168.1.10:3000) and your STOCK_TOKEN, or type
-- them into the Monitor tab in game.

local CONFIG_URL = "__STOCK_URL__"
local CONFIG_TOKEN = "__STOCK_TOKEN__"
local INTERVAL_SECONDS = 30

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local StarterGui = game:GetService("StarterGui")
local LocalPlayer = Players.LocalPlayer

-- Replace any previous instance cleanly when re-executed.
local genv = (getgenv and getgenv()) or _G
if genv.__BarelyStockCleanup then
	pcall(genv.__BarelyStockCleanup)
end

local connections = {}
local function connect(signal, fn)
	local conn = signal:Connect(fn)
	table.insert(connections, conn)
	return conn
end

local function notify(title, text)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = title,
			Text = text,
			Duration = 5,
		})
	end)
end

notify("Barely Stock", "Loading GUI...")

-- Palette matched to the reference style: near-black window, lighter
-- sidebar, dark cards, muted labels, white values.
local C = {
	window = Color3.fromRGB(10, 10, 12),
	sidebar = Color3.fromRGB(17, 17, 20),
	card = Color3.fromRGB(26, 26, 30),
	cardAlt = Color3.fromRGB(32, 32, 37),
	border = Color3.fromRGB(46, 46, 54),
	text = Color3.fromRGB(245, 245, 248),
	muted = Color3.fromRGB(150, 150, 160),
	accent = Color3.fromRGB(232, 179, 75),
	green = Color3.fromRGB(120, 220, 160),
	red = Color3.fromRGB(255, 110, 110),
	toggleOff = Color3.fromRGB(52, 52, 60),
	knobOff = Color3.fromRGB(170, 170, 178),
}

local function new(className, props, parent)
	local inst = Instance.new(className)
	for key, value in pairs(props or {}) do
		inst[key] = value
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function corner(parent, radius)
	return new("UICorner", { CornerRadius = UDim.new(0, radius or 10) }, parent)
end

local function stroke(parent, color, thickness)
	return new("UIStroke", {
		Color = color or C.border,
		Thickness = thickness or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
end

local function label(parent, text, size, pos, fontSize, color, bold, align)
	return new("TextLabel", {
		Active = false,
		BackgroundTransparency = 1,
		Size = size,
		Position = pos,
		Text = text,
		TextSize = fontSize or 14,
		TextColor3 = color or C.text,
		Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham,
		TextXAlignment = align or Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, parent)
end

local function card(parent, size, pos)
	local frame = new("Frame", {
		BackgroundColor3 = C.card,
		BorderSizePixel = 0,
		Size = size,
		Position = pos,
	}, parent)
	corner(frame, 12)
	stroke(frame)
	return frame
end

local function button(parent, text, size, pos)
	local btn = new("TextButton", {
		BackgroundColor3 = C.cardAlt,
		BorderSizePixel = 0,
		Size = size,
		Position = pos,
		Text = text,
		TextSize = 14,
		TextColor3 = C.text,
		Font = Enum.Font.GothamBold,
		AutoButtonColor = true,
	}, parent)
	corner(btn, 10)
	stroke(btn)
	return btn
end

-- Reference-style building blocks: card header with accent glyph and
-- divider, Status block, dropdown field, muted note.
local function cardHeader(parent, title)
	local glyph = new("Frame", {
		BackgroundColor3 = C.accent,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 4, 0, 16),
		Position = UDim2.new(0, 18, 0, 15),
	}, parent)
	corner(glyph, 2)
	label(parent, title, UDim2.new(1, -54, 0, 24),
		UDim2.new(0, 32, 0, 11), 15, C.text, true)
	new("Frame", {
		BackgroundColor3 = C.border,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -36, 0, 1),
		Position = UDim2.new(0, 18, 0, 45),
	}, parent)
end

local function statusBlock(parent, y)
	label(parent, "Status", UDim2.new(1, -36, 0, 18),
		UDim2.new(0, 18, 0, y), 13, C.text, true)
	local value = label(parent, "Off", UDim2.new(1, -36, 0, 34),
		UDim2.new(0, 18, 0, y + 18), 12, C.muted, false)
	value.TextWrapped = true
	value.TextYAlignment = Enum.TextYAlignment.Top
	value.TextTruncate = Enum.TextTruncate.AtEnd
	return value
end

-- Real dropdown popup shared by every option field. The overlay is
-- created once the ScreenGui exists; fields only call openDropdown.
local dropdownOverlay = nil
local dropdownPanel = nil
local dropdownList = nil

local function closeDropdown()
	if dropdownOverlay then
		dropdownOverlay.Visible = false
	end
	if dropdownPanel then
		dropdownPanel.Visible = false
	end
end

local function openDropdown(anchor, options, currentLabel, onPick)
	if not dropdownOverlay or not dropdownPanel or not dropdownList then
		return
	end
	for _, child in ipairs(dropdownList:GetChildren()) do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	local rowHeight = 40
	local panelHeight = math.min(#options * rowHeight, 240)
	local anchorPos = anchor.AbsolutePosition
	local anchorSize = anchor.AbsoluteSize
	local guiSize = dropdownOverlay.AbsoluteSize
	local x = math.max(8, math.min(anchorPos.X, guiSize.X - anchorSize.X - 8))
	local y = anchorPos.Y + anchorSize.Y + 4
	if y + panelHeight > guiSize.Y - 8 then
		y = math.max(8, anchorPos.Y - panelHeight - 4)
	end
	dropdownPanel.Size = UDim2.new(0, anchorSize.X, 0, panelHeight)
	dropdownPanel.Position = UDim2.new(0, x, 0, y)
	for index, optionLabel in ipairs(options) do
		local selected = optionLabel == currentLabel
		local row = new("TextButton", {
			BackgroundColor3 = selected and C.cardAlt or C.card,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, rowHeight),
			Text = "   " .. optionLabel .. (selected and "   (selected)" or ""),
			TextSize = 14,
			TextColor3 = selected and C.accent or C.text,
			Font = selected and Enum.Font.GothamBold or Enum.Font.Gotham,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			AutoButtonColor = true,
			ZIndex = 92,
			LayoutOrder = index,
		}, dropdownList)
		connect(row.MouseButton1Click, function()
			closeDropdown()
			if onPick then
				onPick(index, optionLabel)
			end
		end)
	end
	dropdownList.CanvasPosition = Vector2.new(0, 0)
	dropdownOverlay.Visible = true
	dropdownPanel.Visible = true
end

-- Bind an option field button to the dropdown. optionsProvider and
-- currentProvider are functions so dynamic lists stay fresh.
local function bindDropdown(btn, optionsProvider, currentProvider, onPick)
	connect(btn.MouseButton1Click, function()
		local options = optionsProvider()
		if type(options) ~= "table" or #options == 0 then
			return
		end
		openDropdown(btn, options, currentProvider(), function(index, optionLabel)
			btn.Text = "   " .. optionLabel
			if onPick then
				onPick(index, optionLabel)
			end
		end)
	end)
end

local function field(parent, caption, value, y)
	label(parent, caption, UDim2.new(1, -36, 0, 18),
		UDim2.new(0, 18, 0, y), 13, C.text, false)
	local btn = new("TextButton", {
		BackgroundColor3 = C.window,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -36, 0, 40),
		Position = UDim2.new(0, 18, 0, y + 22),
		Text = "   " .. value,
		TextSize = 14,
		TextColor3 = C.text,
		Font = Enum.Font.Gotham,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		AutoButtonColor = true,
	}, parent)
	corner(btn, 9)
	stroke(btn)
	label(btn, "v", UDim2.new(0, 24, 1, 0), UDim2.new(1, -30, 0, 0),
		13, C.muted, true, Enum.TextXAlignment.Center)
	return btn
end

local function note(parent, text, y, height)
	local lbl = label(parent, text, UDim2.new(1, -36, 0, height or 30),
		UDim2.new(0, 18, 0, y), 12, C.muted, false)
	lbl.TextWrapped = true
	lbl.TextYAlignment = Enum.TextYAlignment.Top
	return lbl
end

local function toggleRowLabel(parent, text, y)
	local lbl = label(parent, text, UDim2.new(1, -118, 0, 36),
		UDim2.new(0, 18, 0, y), 14, C.text, false)
	lbl.TextWrapped = true
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
end

-- Toggle switch in the reference style: pill track, sliding knob,
-- ON is a white track with a black knob, OFF is dark with a gray knob.
local function toggle(parent, pos, initial, onChanged)
	local track = new("TextButton", {
		BackgroundColor3 = C.toggleOff,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 66, 0, 34),
		Position = pos,
		AnchorPoint = Vector2.new(1, 0.5),
		Text = "",
		AutoButtonColor = false,
		ZIndex = 5,
	}, parent)
	corner(track, 17)
	local knob = new("Frame", {
		Active = false,
		BackgroundColor3 = C.knobOff,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 28, 0, 28),
		Position = UDim2.new(0, 3, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
	}, track)
	corner(knob, 14)
	local stateText = label(track, "OFF", UDim2.new(0, 30, 1, 0),
		UDim2.new(1, -33, 0, 0), 10, C.muted, true, Enum.TextXAlignment.Center)
	local state = initial and true or false
	local function render()
		if state then
			track.BackgroundColor3 = Color3.fromRGB(245, 245, 248)
			knob.BackgroundColor3 = Color3.fromRGB(10, 10, 12)
			knob.Position = UDim2.new(1, -31, 0.5, 0)
			stateText.Text = "ON"
			stateText.TextColor3 = Color3.fromRGB(10, 10, 12)
			stateText.Position = UDim2.new(0, 3, 0, 0)
		else
			track.BackgroundColor3 = C.toggleOff
			knob.BackgroundColor3 = C.knobOff
			knob.Position = UDim2.new(0, 3, 0.5, 0)
			stateText.Text = "OFF"
			stateText.TextColor3 = C.muted
			stateText.Position = UDim2.new(1, -33, 0, 0)
		end
	end
	render()
	connect(track.MouseButton1Click, function()
		state = not state
		render()
		if onChanged then
			onChanged(state)
		end
	end)
	return {
		get = function()
			return state
		end,
		set = function(value)
			state = value and true or false
			render()
		end,
	}
end

local function timeText()
	local ok, text = pcall(os.date, "%H:%M:%S")
	if ok and type(text) == "string" then
		return text
	end
	return "now"
end

local function compact(n)
	n = tonumber(n) or 0
	local abs = math.abs(n)
	if abs >= 1000000 then
		return string.format("%.2fM", n / 1000000)
	elseif abs >= 1000 then
		return string.format("%.2fK", n / 1000)
	end
	return tostring(math.floor(n))
end

-- Reader: same verified logic as stock-reader.lua. PlayerData.Get()
-- returns the full data table, petBag holds individual pet instances,
-- SecretStacks defines the five Secret heroes, and exact in-game icons
-- come from the ReplicatedStorage.Images folder.
local CURRENCY_FIELDS = {
	{ "gems", "Gems" },
	{ "paidGems", "Paid Gems" },
	{ "ore", "Ore" },
	{ "crestTokens", "Crest Tokens" },
	{ "mythicTokens", "Mythic Tokens" },
	{ "petEggs", "Pet Eggs" },
	{ "beastEggs", "Beast Eggs" },
	{ "reviveTokens", "Revive Tokens" },
	{ "elemKeys", "Element Keys" },
}

local PET_NAMES = { pet_queen = "Cursed Queen", pet_bj_ten = "Ten-Tails" }
local SECRET_PETS = { pet_queen = true, pet_bj_ten = true }

local function prettify(id)
	local name = tostring(id)
	name = name:gsub("^pet_", "")
	name = name:gsub("^bj_", "")
	name = name:gsub("[_%-]", " ")
	name = name:gsub("(%a)([%w']*)", function(first, rest)
		return first:upper() .. rest:lower()
	end)
	return name
end

local function sumNumeric(value, depth)
	if type(value) == "number" then
		return value
	end
	if type(value) == "table" and depth > 0 then
		local total = 0
		for _, child in pairs(value) do
			total = total + sumNumeric(child, depth - 1)
		end
		return total
	end
	return 0
end

local function serialize(value, depth)
	local kind = type(value)
	if kind == "number" or kind == "string" or kind == "boolean" then
		return value
	end
	if kind == "table" and depth > 0 then
		local copy = {}
		for key, child in pairs(value) do
			copy[tostring(key)] = serialize(child, depth - 1)
		end
		return copy
	end
	return tostring(value)
end

local cachedPlayerData = nil
local cachedPets = nil
local cachedIcons = nil

local function getModules()
	if not cachedPlayerData then
		local ok, mod = pcall(function()
			return require(ReplicatedStorage.Client.PlayerData)
		end)
		if ok then
			cachedPlayerData = mod
		end
	end
	if not cachedPets then
		local ok, mod = pcall(function()
			return require(ReplicatedStorage.Shared.Pets)
		end)
		if ok then
			cachedPets = mod
		end
	end
	if not cachedIcons then
		cachedIcons = {}
		pcall(function()
			local images = ReplicatedStorage:FindFirstChild("Images")
			if not images then
				return
			end
			for _, child in ipairs(images:GetChildren()) do
				if child:IsA("StringValue") and type(child.Value) == "string"
					and child.Value:match("^rbxassetid://%d+$") then
					cachedIcons[child.Name] = child.Value
				end
			end
			-- Nested folders may hold alternate art for the same id.
			for _, child in ipairs(images:GetDescendants()) do
				if child:IsA("StringValue") and type(child.Value) == "string"
					and child.Value:match("^rbxassetid://%d+$")
					and cachedIcons[child.Name] == nil then
					cachedIcons[child.Name] = child.Value
				end
			end
		end)
	end
	return cachedPlayerData, cachedPets, cachedIcons
end

-- Icon lookup with name variants, plus an alternate candidate the
-- dashboard tries when the primary asset is private on Roblox's side.
local function iconFor(iconByName, id)
	if not id then
		return nil, nil
	end
	local variants = {
		id, "hero_" .. id, "char_" .. id, "icon_" .. id,
		id .. "_icon", "pet_" .. id, "gear_" .. id,
	}
	local primary, alternate = nil, nil
	for _, name in ipairs(variants) do
		local value = iconByName[name]
		if value and value ~= primary then
			if not primary then
				primary = value
			elseif not alternate then
				alternate = value
			end
		end
	end
	return primary, alternate
end

local function assetIcon(value)
	if type(value) == "number" and value > 0 then
		return "rbxassetid://" .. tostring(math.floor(value))
	end
	if type(value) == "string" then
		if value:match("^rbxassetid://%d+$") then
			return value
		end
		if value:match("^%d+$") then
			return "rbxassetid://" .. value
		end
	end
	return nil
end

local function entryIcon(entry)
	if type(entry) ~= "table" then
		return nil
	end
	for _, field in ipairs({ "icon", "image", "imageId", "assetId", "portrait", "thumb", "thumbnail" }) do
		local found = assetIcon(entry[field])
		if found then
			return found
		end
	end
	return nil
end

local function getData()
	local PlayerData = getModules()
	if not PlayerData then
		return nil
	end
	local ok, data = pcall(PlayerData.Get)
	if ok and type(data) == "table" then
		return data
	end
	return nil
end

local function readInventory()
	local payload = {
		account = LocalPlayer.Name,
		userId = LocalPlayer.UserId,
		currencies = {},
		items = {},
		ts = os.time() * 1000,
	}
	local PlayerData, Pets, iconByName = getModules()
	if not PlayerData then
		return payload
	end
	local deadline = os.clock() + 30
	while os.clock() < deadline do
		local okLoaded, loaded = pcall(PlayerData.IsLoaded)
		if okLoaded and loaded then
			break
		end
		task.wait(0.25)
	end
	local data = getData()
	if not data then
		return payload
	end
	local sections = { {}, {}, {}, {}, {}, {} }
	local secretCharIds = {}
	pcall(function()
		for _, field in ipairs(CURRENCY_FIELDS) do
			local value = data[field[1]]
			if type(value) == "number" then
				payload.currencies[field[2]] = value
			end
		end
	end)
	pcall(function()
		if not Pets or type(Pets.SecretStacks) ~= "table" then
			return
		end
		for charId, entry in pairs(Pets.SecretStacks) do
			secretCharIds[charId] = true
			if type(entry) == "table" then
				local count = 0
				local raw = nil
				if entry.field and type(data[entry.field]) == "number" then
					count = data[entry.field]
				else
					local okStack, stack = pcall(Pets.SecretStack, data, charId)
					if okStack then
						if type(stack) == "number" then
							count = stack
						elseif type(stack) == "table" then
							count = sumNumeric(stack, 2)
							raw = serialize(stack, 2)
						end
					end
				end
				if count > 0 then
					local icon, iconAlt = iconFor(iconByName, charId)
					table.insert(sections[1], {
						name = prettify(entry.name or charId),
						count = count,
						rarity = "Secret",
						category = "Heroes",
						icon = icon,
						iconAlt = entryIcon(entry) or iconAlt,
						raw = raw,
					})
				end
			end
		end
	end)
	pcall(function()
		if type(data.petBag) ~= "table" then
			return
		end
		local counts = {}
		for _, instance in pairs(data.petBag) do
			if type(instance) == "table" and type(instance.k) == "string" then
				counts[instance.k] = (counts[instance.k] or 0) + 1
			end
		end
		for petId, count in pairs(counts) do
			if count > 0 then
				local raw = { source = "petBag", instances = count }
				if Pets then
					local okCopies, copies = pcall(Pets.CopiesOf, data, petId)
					if okCopies and type(copies) == "table" then
						raw.copiesOf = #copies
					end
				end
				local petIcon, petIconAlt = iconFor(iconByName, petId)
				table.insert(sections[2], {
					name = PET_NAMES[petId] or prettify(petId),
					count = count,
					rarity = SECRET_PETS[petId] and "Secret" or nil,
					category = "Pets",
					icon = petIcon,
					iconAlt = petIconAlt,
					raw = raw,
				})
			end
		end
	end)
	pcall(function()
		if type(data.owned) ~= "table" then
			return
		end
		for heroId in pairs(data.owned) do
			if not secretCharIds[heroId] then
				local dupes = 0
				if type(data.dupes) == "table" and type(data.dupes[heroId]) == "number" then
					dupes = data.dupes[heroId]
				end
				local heroIcon, heroIconAlt = iconFor(iconByName, heroId)
				table.insert(sections[3], {
					name = prettify(heroId),
					count = 1 + dupes,
					category = "Heroes",
					icon = heroIcon,
					iconAlt = heroIconAlt,
					raw = { source = "owned" },
				})
			end
		end
	end)
	pcall(function()
		if type(data.scrolls) ~= "table" then
			return
		end
		local scrollNames = {
			{ "s", "XP Scroll S" },
			{ "m", "XP Scroll M" },
			{ "l", "XP Scroll L" },
		}
		for _, scroll in ipairs(scrollNames) do
			local count = data.scrolls[scroll[1]]
			if type(count) == "number" and count > 0 then
				table.insert(sections[4], {
					name = scroll[2],
					count = count,
					category = "Scrolls",
				})
			end
		end
	end)
	pcall(function()
		if type(data.ingr) ~= "table" then
			return
		end
		for ingredientId, count in pairs(data.ingr) do
			if type(count) == "number" and count > 0 then
				table.insert(sections[5], {
					name = prettify(ingredientId),
					count = count,
					category = "Ingredients",
					icon = iconByName["ing_" .. ingredientId],
				})
			end
		end
	end)
	-- Gear: defensive auto-detection. Field name is not confirmed yet,
	-- so scan likely names plus any top-level key containing gear-like
	-- words, parse map/array/instance shapes, and never touch the
	-- verified sections above. If nothing matches, ship the top-level
	-- PlayerData keys as debug so the next update can pinpoint it.
	local gearFound = false
	pcall(function()
		local gearByName = {}
		local visited = {}
		local function rarityFrom(text)
			if type(text) ~= "string" then
				return nil
			end
			local lower = text:lower()
			for _, rarity in ipairs({ "Divine", "Secret", "Limited", "Mythic", "Legendary", "Epic", "Rare" }) do
				if lower:find(rarity:lower(), 1, true) then
					return rarity
				end
			end
			return nil
		end
		local function addGear(id, count, rarity, limited, icon, iconAlt)
			if type(id) ~= "string" or id == "" or type(count) ~= "number" or count <= 0 then
				return
			end
			local cleanId = id:gsub("^gear[_%-]", "")
			local name = prettify(cleanId)
			local key = name:lower()
			local existing = gearByName[key]
			if existing then
				existing.count = existing.count + count
				if not existing.rarity and rarity then existing.rarity = rarity end
				if limited then existing.limited = true end
				if not existing.icon and icon then existing.icon = icon end
				if not existing.iconAlt and iconAlt then existing.iconAlt = iconAlt end
			else
				local foundIcon, foundAlt = iconFor(iconByName, cleanId)
				gearByName[key] = {
					name = name,
					count = count,
					rarity = rarity,
					category = "Gear",
					limited = limited or nil,
					icon = icon or foundIcon,
					iconAlt = iconAlt or foundAlt,
				}
			end
			gearFound = true
		end
		local function parseGearTable(tbl, depth)
			if type(tbl) ~= "table" or depth > 3 or visited[tbl] then
				return
			end
			visited[tbl] = true
			local rootId = tbl.k or tbl.id or tbl.gearId
			if type(rootId) == "string" then
				local rootCount = tbl.count or tbl.amount or tbl.qty or 1
				addGear(rootId, type(rootCount) == "number" and rootCount or 1,
					rarityFrom(tbl.rarity) or rarityFrom(rootId),
					tbl.limited == true, entryIcon(tbl))
				return
			end
			for key, value in pairs(tbl) do
				if type(value) == "number" and type(key) == "string" then
					-- map shape: gearId -> count
					addGear(key, value, rarityFrom(key), key:lower():find("limited", 1, true) ~= nil)
				elseif type(value) == "string" and type(key) == "number" then
					-- array of ids shape
					addGear(value, 1, rarityFrom(value), value:lower():find("limited", 1, true) ~= nil)
				elseif type(value) == "table" then
					local id = value.k or value.id or value.name or value.type or value.gearId
					if type(id) == "string" then
						-- instance shape, like petBag entries
						local count = value.count or value.amount or value.qty or value.quantity or 1
						local rarity = rarityFrom(value.rarity) or rarityFrom(value.rarityName)
							or rarityFrom(value.tier) or rarityFrom(id)
						local limited = value.limited == true
							or id:lower():find("limited", 1, true) ~= nil
							or rarity == "Limited"
						local icon, iconAlt = iconFor(iconByName, id:gsub("^gear[_%-]", ""))
						addGear(id, type(count) == "number" and count or 1, rarity, limited,
							entryIcon(value) or icon, iconAlt)
					elseif type(key) == "string" and (type(value.count) == "number"
						or type(value.amount) == "number" or type(value.qty) == "number") then
						-- map shape: gearId -> { count = n, rarity = ... }
						local rarity = rarityFrom(value.rarity) or rarityFrom(key)
						addGear(key, value.count or value.amount or value.qty, rarity,
							value.limited == true or rarity == "Limited", entryIcon(value))
					else
						parseGearTable(value, depth + 1)
					end
				end
			end
		end
		local candidateFields = {
			"gear", "gears", "equipment", "equipments", "equipped",
			"weapons", "weapon", "accessories", "artifacts", "relics",
			"gearBag", "gearInventory", "ownedGear", "ownedGears",
		}
		local scanned = {}
		for _, field in ipairs(candidateFields) do
			if type(data[field]) == "table" then
				scanned[field] = true
				parseGearTable(data[field], 1)
			end
		end
		for key, value in pairs(data) do
			if type(key) == "string" and type(value) == "table" and not scanned[key] then
				local lower = key:lower()
				if lower:find("gear", 1, true) or lower:find("equip", 1, true)
					or lower:find("weapon", 1, true) or lower:find("artifact", 1, true)
					or lower:find("relic", 1, true) or lower:find("accessor", 1, true) then
					parseGearTable(value, 1)
				end
			end
		end
		for _, item in pairs(gearByName) do
			table.insert(sections[6], item)
		end
	end)
	if not gearFound then
		local keys = {}
		for key in pairs(data) do
			if type(key) == "string" then
				table.insert(keys, key)
			end
		end
		table.sort(keys)
		while #keys > 80 do
			table.remove(keys)
		end
		payload.debug = { gearFieldFound = false, playerDataKeys = keys }
	else
		payload.debug = { gearFieldFound = true }
	end
	for _, section in ipairs(sections) do
		table.sort(section, function(a, b)
			return a.name < b.name
		end)
		for _, item in ipairs(section) do
			table.insert(payload.items, item)
		end
	end
	return payload
end

-- UI control registry: keeps top-level local count under the Luau
-- chunk limit; construction controls live here instead of locals.
local UI = {}

-- Window construction.
if not LocalPlayer then
	LocalPlayer = Players.PlayerAdded:Wait()
end
local guiParent = nil
pcall(function()
	if gethui then
		guiParent = gethui()
	end
end)
if not guiParent then
	guiParent = LocalPlayer:WaitForChild("PlayerGui")
end
local previous = guiParent:FindFirstChild("BarelyStockGui")
if previous then
	previous:Destroy()
end

local gui = new("ScreenGui", {
	Name = "BarelyStockGui",
	ResetOnSpawn = false,
	DisplayOrder = 50,
}, guiParent)

dropdownOverlay = new("TextButton", {
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Size = UDim2.new(1, 0, 1, 0),
	Position = UDim2.new(0, 0, 0, 0),
	Text = "",
	AutoButtonColor = false,
	Visible = false,
	ZIndex = 90,
}, gui)
connect(dropdownOverlay.MouseButton1Click, closeDropdown)
dropdownPanel = new("Frame", {
	BackgroundColor3 = C.card,
	BorderSizePixel = 0,
	Size = UDim2.new(0, 220, 0, 160),
	Position = UDim2.new(0, 0, 0, 0),
	Visible = false,
	ZIndex = 91,
	ClipsDescendants = true,
}, gui)
corner(dropdownPanel, 10)
stroke(dropdownPanel)
dropdownList = new("ScrollingFrame", {
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Size = UDim2.new(1, 0, 1, 0),
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = C.toggleOff,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ZIndex = 91,
}, dropdownPanel)
new("UIListLayout", {
	Padding = UDim.new(0, 0),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, dropdownList)

local window = new("Frame", {
	BackgroundColor3 = C.window,
	BorderSizePixel = 0,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 0),
	Size = UDim2.new(0.94, 0, 0.88, 0),
	ClipsDescendants = true,
}, gui)
corner(window, 14)
stroke(window)
new("UISizeConstraint", {
	MaxSize = Vector2.new(1080, 680),
	MinSize = Vector2.new(340, 380),
}, window)

local sidebar = new("Frame", {
	BackgroundColor3 = C.sidebar,
	BorderSizePixel = 0,
	Size = UDim2.new(0, 180, 1, 0),
}, window)
new("Frame", {
	BackgroundColor3 = C.border,
	BorderSizePixel = 0,
	Size = UDim2.new(0, 1, 1, 0),
	Position = UDim2.new(1, -1, 0, 0),
}, sidebar)

UI.logoBox = new("Frame", {
	BackgroundColor3 = C.cardAlt,
	BorderSizePixel = 0,
	Size = UDim2.new(0, 38, 0, 38),
	Position = UDim2.new(0, 16, 0, 16),
}, sidebar)
corner(UI.logoBox, 10)
stroke(UI.logoBox)
label(UI.logoBox, "B", UDim2.new(1, 0, 1, 0), UDim2.new(0, 0, 0, 0),
	20, C.accent, true, Enum.TextXAlignment.Center)
label(sidebar, "Barely Stock", UDim2.new(1, -70, 0, 22),
	UDim2.new(0, 64, 0, 16), 16, C.text, true)
label(sidebar, "by Barely AI", UDim2.new(1, -70, 0, 16),
	UDim2.new(0, 64, 0, 38), 11, C.muted, false)

local content = new("Frame", {
	BackgroundTransparency = 1,
	Size = UDim2.new(1, -180, 1, 0),
	Position = UDim2.new(0, 180, 0, 0),
}, window)

UI.titleGlyph = new("Frame", {
	BackgroundColor3 = C.accent,
	BorderSizePixel = 0,
	Size = UDim2.new(0, 5, 0, 22),
	Position = UDim2.new(0, 22, 0, 20),
}, content)
corner(UI.titleGlyph, 2)
local pageTitle = label(content, "Home", UDim2.new(1, -110, 0, 34),
	UDim2.new(0, 38, 0, 14), 24, C.text, true)

UI.hideButton = button(content, "Hide", UDim2.new(0, 64, 0, 36),
	UDim2.new(1, -84, 0, 14))

local pages = {}
local tabButtons = {}
local activeTab = "Home"

local function showTab(name)
	closeDropdown()
	activeTab = name
	pageTitle.Text = name
	for tabName, page in pairs(pages) do
		page.Visible = tabName == name
	end
	for tabName, entry in pairs(tabButtons) do
		local active = tabName == name
		entry.button.BackgroundColor3 = active and C.cardAlt or C.sidebar
		entry.bar.Visible = active
		entry.text.TextColor3 = active and C.text or C.muted
		entry.dot.BackgroundColor3 = active and C.accent or C.muted
	end
end

local tabNames = { "Home", "Stock", "Farm", "Monitor", "Settings" }
for index, name in ipairs(tabNames) do
	local btn = new("TextButton", {
		BackgroundColor3 = C.sidebar,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -20, 0, 44),
		Position = UDim2.new(0, 10, 0, 78 + (index - 1) * 52),
		Text = "",
		AutoButtonColor = false,
	}, sidebar)
	corner(btn, 10)
	local bar = new("Frame", {
		BackgroundColor3 = C.text,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 3, 0, 22),
		Position = UDim2.new(0, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		Visible = false,
	}, btn)
	corner(bar, 2)
	local dot = new("Frame", {
		BackgroundColor3 = C.muted,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 7, 0, 7),
		Position = UDim2.new(0, 16, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
	}, btn)
	corner(dot, 4)
	local text = label(btn, name, UDim2.new(1, -40, 1, 0),
		UDim2.new(0, 34, 0, 0), 15, C.muted, true)
	tabButtons[name] = { button = btn, bar = bar, text = text, dot = dot }
	connect(btn.MouseButton1Click, function()
		showTab(name)
	end)
	local page = new("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -36, 1, -76),
		Position = UDim2.new(0, 18, 0, 62),
		Visible = false,
	}, content)
	pages[name] = page
end

UI.accountChip = new("Frame", {
	BackgroundColor3 = C.card,
	BorderSizePixel = 0,
	Size = UDim2.new(1, -20, 0, 52),
	Position = UDim2.new(0, 10, 1, -64),
}, sidebar)
corner(UI.accountChip, 10)
stroke(UI.accountChip)
UI.chipAvatar = new("ImageLabel", {
	BackgroundColor3 = C.cardAlt,
	BorderSizePixel = 0,
	Size = UDim2.new(0, 34, 0, 34),
	Position = UDim2.new(0, 9, 0.5, 0),
	AnchorPoint = Vector2.new(0, 0.5),
	Image = "rbxthumb://type=AvatarHeadShot&id=" .. LocalPlayer.UserId .. "&w=100&h=100",
}, UI.accountChip)
corner(UI.chipAvatar, 9)
label(UI.accountChip, LocalPlayer.Name, UDim2.new(1, -58, 0, 18),
	UDim2.new(0, 52, 0, 8), 13, C.text, true)
label(UI.accountChip, "Anime Pixel Legends", UDim2.new(1, -58, 0, 15),
	UDim2.new(0, 52, 0, 28), 11, C.muted, false)

-- Dragging by the title area, touch friendly.
local function makeDraggable(frame, handle, onTap)
	local dragging = false
	local dragStart = nil
	local startPos = nil
	local moved = 0
	connect(handle.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			moved = 0
			dragStart = input.Position
			startPos = frame.Position
		end
	end)
	connect(UserInputService.InputChanged, function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseMovement) then
			local delta = input.Position - dragStart
			moved = math.max(moved, math.abs(delta.X) + math.abs(delta.Y))
			frame.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + delta.X,
				startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)
	connect(UserInputService.InputEnded, function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = false
			if onTap and moved < 8 then
				onTap()
			end
		end
	end)
end

UI.dragHandle = new("Frame", {
	BackgroundTransparency = 1,
	Size = UDim2.new(1, -100, 0, 58),
	Position = UDim2.new(0, 0, 0, 0),
	ZIndex = 5,
}, content)
makeDraggable(window, UI.dragHandle)
makeDraggable(window, sidebar)

-- Floating reopen button, shown while the window is hidden.
local reopen = new("TextButton", {
	BackgroundColor3 = C.window,
	BorderSizePixel = 0,
	Size = UDim2.new(0, 56, 0, 56),
	Position = UDim2.new(0, 24, 0.5, -28),
	Text = "B",
	TextSize = 24,
	TextColor3 = C.accent,
	Font = Enum.Font.GothamBold,
	Visible = false,
}, gui)
corner(reopen, 14)
stroke(reopen)
makeDraggable(reopen, reopen, function()
	window.Visible = true
	reopen.Visible = false
end)

local watermark = label(gui, "Barely Stock | Anime Pixel Legends",
	UDim2.new(0, 320, 0, 22), UDim2.new(0, 14, 1, -34), 13,
	Color3.fromRGB(220, 220, 228), false)
watermark.TextStrokeTransparency = 0.4

connect(UI.hideButton.MouseButton1Click, function()
	window.Visible = false
	reopen.Visible = true
end)

-- Home tab.
local home = pages.Home
UI.homeScroll = new("ScrollingFrame", {
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Size = UDim2.new(1, 0, 1, 0),
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = C.toggleOff,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, home)
new("UIListLayout", {
	Padding = UDim.new(0, 16),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, UI.homeScroll)
UI.accountCard = card(UI.homeScroll, UDim2.new(1, -8, 0, 148), UDim2.new(0, 0, 0, 0))
UI.accountCard.LayoutOrder = 1
local avatar = new("ImageLabel", {
	BackgroundColor3 = C.cardAlt,
	BorderSizePixel = 0,
	Size = UDim2.new(0, 52, 0, 52),
	Position = UDim2.new(0, 18, 0, 16),
	Image = "rbxthumb://type=AvatarHeadShot&id=" .. LocalPlayer.UserId .. "&w=100&h=100",
}, UI.accountCard)
corner(avatar, 26)
label(UI.accountCard, LocalPlayer.Name, UDim2.new(1, -220, 0, 26),
	UDim2.new(0, 84, 0, 18), 19, C.text, true)
label(UI.accountCard, "Anime Pixel Legends", UDim2.new(1, -220, 0, 18),
	UDim2.new(0, 84, 0, 46), 13, C.muted, false)
UI.sessionLabel = label(UI.accountCard, "0m 00s", UDim2.new(0, 110, 0, 26),
	UDim2.new(1, -128, 0, 18), 18, C.text, true, Enum.TextXAlignment.Right)
label(UI.accountCard, "SESSION", UDim2.new(0, 110, 0, 14),
	UDim2.new(1, -128, 0, 46), 10, C.muted, false, Enum.TextXAlignment.Right)

local function meter(parent, xScale, caption)
	local value = label(parent, "0", UDim2.new(0.5, -36, 0, 30),
		UDim2.new(xScale, 18, 0, 84), 22, C.text, true)
	label(parent, caption, UDim2.new(0.5, -36, 0, 14),
		UDim2.new(xScale, 18, 0, 114), 10, C.muted, false)
	local track = new("Frame", {
		BackgroundColor3 = C.toggleOff,
		BorderSizePixel = 0,
		Size = UDim2.new(0.5, -36, 0, 3),
		Position = UDim2.new(xScale, 18, 0, 134),
	}, parent)
	corner(track, 2)
	local fill = new("Frame", {
		BackgroundColor3 = C.green,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 0, 1, 0),
	}, track)
	corner(fill, 2)
	return value, fill
end

local fpsValue, fpsFill = meter(UI.accountCard, 0, "FRAME RATE")
local pingValue, pingFill = meter(UI.accountCard, 0.5, "PING")

UI.statsCard = card(UI.homeScroll, UDim2.new(1, -8, 0, 320), UDim2.new(0, 0, 0, 0))
UI.statsCard.LayoutOrder = 2
label(UI.statsCard, "Game stats", UDim2.new(1, -36, 0, 26),
	UDim2.new(0, 18, 0, 14), 17, C.text, true)
local statDefs = {
	{ "GEMS", "gems" },
	{ "ORE", "ore" },
	{ "CREST TOKENS", "crestTokens" },
	{ "MYTHIC TOKENS", "mythicTokens" },
	{ "PET EGGS", "petEggs" },
	{ "BEAST EGGS", "beastEggs" },
	{ "FIGHTERS", "__fighters" },
	{ "BEST WAVE", "best" },
}
local statLabels = {}
for index, def in ipairs(statDefs) do
	local col = (index - 1) % 2
	local row = math.floor((index - 1) / 2)
	local x = UDim2.new(col * 0.5, 18, 0, 56 + row * 64)
	label(UI.statsCard, def[1], UDim2.new(0.5, -36, 0, 14), x, 10, C.muted, false)
	statLabels[def[2]] = label(UI.statsCard, "0", UDim2.new(0.5, -36, 0, 30),
		UDim2.new(col * 0.5, 18, 0, 72 + row * 64), 21, C.text, true)
end

local function refreshHome()
	local data = getData()
	if not data then
		return
	end
	for _, def in ipairs(statDefs) do
		local value = nil
		if def[2] == "__fighters" then
			value = 0
			if type(data.owned) == "table" then
				for _ in pairs(data.owned) do
					value = value + 1
				end
			end
		else
			value = data[def[2]]
		end
		statLabels[def[2]].Text = compact(value or 0)
	end
end

-- Stock tab.
local stock = pages.Stock
local stockRefresh = button(stock, "Refresh", UDim2.new(0, 110, 0, 36),
	UDim2.new(1, -110, 0, 0))
UI.stockStatus = label(stock, "Secret and Limited first, then pets and heroes.",
	UDim2.new(1, -126, 0, 36), UDim2.new(0, 4, 0, 0), 13, C.muted, false)
UI.stockScroll = new("ScrollingFrame", {
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Size = UDim2.new(1, 0, 1, -48),
	Position = UDim2.new(0, 0, 0, 48),
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = C.toggleOff,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, stock)
UI.stockLayout = new("UIListLayout", {
	Padding = UDim.new(0, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, UI.stockScroll)

local function stockSection(title, items, order)
	if #items == 0 then
		return order
	end
	local header = label(UI.stockScroll, title, UDim2.new(1, -8, 0, 26),
		UDim2.new(0, 4, 0, 0), 15, C.accent, true)
	header.LayoutOrder = order
	order = order + 1
	for _, item in ipairs(items) do
		local row = new("Frame", {
			BackgroundColor3 = C.card,
			BorderSizePixel = 0,
			Size = UDim2.new(1, -8, 0, 48),
			LayoutOrder = order,
		}, UI.stockScroll)
		corner(row, 10)
		stroke(row)
		if item.icon then
			local img = new("ImageLabel", {
				BackgroundTransparency = 1,
				Size = UDim2.new(0, 38, 0, 38),
				Position = UDim2.new(0, 8, 0.5, 0),
				AnchorPoint = Vector2.new(0, 0.5),
				Image = item.icon,
				ScaleType = Enum.ScaleType.Fit,
			}, row)
			corner(img, 8)
		end
		label(row, item.name, UDim2.new(1, -140, 1, 0),
			UDim2.new(0, 56, 0, 0), 15, C.text, true)
		label(row, "x" .. tostring(item.count), UDim2.new(0, 84, 1, 0),
			UDim2.new(1, -96, 0, 0), 16, C.text, true,
			Enum.TextXAlignment.Right)
		order = order + 1
	end
	return order
end

local function refreshStock()
	local ok, payload = pcall(readInventory)
	if not ok or type(payload) ~= "table" then
		UI.stockStatus.Text = "Could not read inventory yet."
		return
	end
	for _, child in ipairs(UI.stockScroll:GetChildren()) do
		if child ~= UI.stockLayout then
			child:Destroy()
		end
	end
	local secret, pets, heroes, gear = {}, {}, {}, {}
	for _, item in ipairs(payload.items) do
		if item.category == "Gear" then
			table.insert(gear, item)
		elseif item.rarity == "Secret" or item.limited then
			table.insert(secret, item)
		elseif item.category == "Pets" then
			table.insert(pets, item)
		elseif item.category == "Heroes" then
			table.insert(heroes, item)
		end
	end
	local order = 1
	order = stockSection("Secret & Gear", secret, order)
	order = stockSection("Gear", gear, order)
	order = stockSection("Pets", pets, order)
	order = stockSection("Heroes", heroes, order)
	if order == 1 then
		local empty = label(UI.stockScroll, "No stock items found yet.",
			UDim2.new(1, -8, 0, 30), UDim2.new(0, 4, 0, 0), 14, C.muted, false)
		empty.LayoutOrder = 1
	end
	UI.stockStatus.Text = "Updated " .. timeText()
end

connect(stockRefresh.MouseButton1Click, function()
	task.spawn(refreshStock)
end)

-- Monitor tab.
local monitor = pages.Monitor
UI.monitorCard = card(monitor, UDim2.new(1, 0, 0, 330), UDim2.new(0, 0, 0, 0))
label(UI.monitorCard, "Dashboard Sync", UDim2.new(1, -36, 0, 26),
	UDim2.new(0, 18, 0, 14), 17, C.text, true)
label(UI.monitorCard, "Enable Monitoring", UDim2.new(1, -130, 0, 30),
	UDim2.new(0, 18, 0, 56), 15, C.text, false)
UI.monitorStatus = label(UI.monitorCard, "Status: Off",
	UDim2.new(1, -36, 0, 20), UDim2.new(0, 18, 0, 90), 13, C.muted, false)
label(UI.monitorCard, "Server URL", UDim2.new(1, -36, 0, 18),
	UDim2.new(0, 18, 0, 122), 12, C.muted, false)
UI.urlBox = new("TextBox", {
	BackgroundColor3 = C.window,
	BorderSizePixel = 0,
	Size = UDim2.new(1, -36, 0, 42),
	Position = UDim2.new(0, 18, 0, 144),
	Text = CONFIG_URL,
	PlaceholderText = "http://192.168.1.10:3000",
	TextSize = 14,
	TextColor3 = C.text,
	PlaceholderColor3 = C.muted,
	Font = Enum.Font.Gotham,
	TextXAlignment = Enum.TextXAlignment.Left,
	ClearTextOnFocus = false,
}, UI.monitorCard)
corner(UI.urlBox, 10)
stroke(UI.urlBox)
label(UI.monitorCard, "Token", UDim2.new(1, -36, 0, 18),
	UDim2.new(0, 18, 0, 198), 12, C.muted, false)
UI.tokenBox = new("TextBox", {
	BackgroundColor3 = C.window,
	BorderSizePixel = 0,
	Size = UDim2.new(1, -36, 0, 42),
	Position = UDim2.new(0, 18, 0, 220),
	Text = CONFIG_TOKEN,
	PlaceholderText = "Your STOCK_TOKEN",
	TextSize = 14,
	TextColor3 = C.text,
	PlaceholderColor3 = C.muted,
	Font = Enum.Font.Gotham,
	TextXAlignment = Enum.TextXAlignment.Left,
	ClearTextOnFocus = false,
}, UI.monitorCard)
corner(UI.tokenBox, 10)
stroke(UI.tokenBox)
label(UI.monitorCard, "Interval: " .. INTERVAL_SECONDS .. " seconds, sends only on change",
	UDim2.new(1, -170, 0, 36), UDim2.new(0, 18, 0, 278), 13, C.muted, false)
UI.sendNowButton = button(UI.monitorCard, "Send Now",
	UDim2.new(0, 130, 0, 40), UDim2.new(1, -148, 0, 274))

local req = (syn and syn.request)
	or (http and http.request)
	or http_request
	or request

local monitoring = false
local lastSentJson = nil
local lastSentAt = 0
local firstSendDone = false

local function setStatus(text, color)
	UI.monitorStatus.Text = "Status: " .. text
	UI.monitorStatus.TextColor3 = color or C.muted
end

local function sendOnce(force)
	local url = UI.urlBox.Text
	local token = UI.tokenBox.Text
	if url == "" or url:find("__STOCK", 1, true) then
		setStatus("Fill the server URL first, for example http://192.168.1.10:3000", C.red)
		return false
	end
	if not req then
		setStatus("No HTTP request function in this executor", C.red)
		notify("Barely Stock", "No HTTP request function found in this executor.")
		return false
	end
	local ok, payload = pcall(readInventory)
	if not ok or type(payload) ~= "table" then
		setStatus("Error reading inventory", C.red)
		return false
	end
	local compare = {}
	for key, value in pairs(payload) do
		if key ~= "ts" then
			compare[key] = value
		end
	end
	local compareJson = HttpService:JSONEncode(compare)
	-- Heartbeat: resend at least every 60s even when unchanged, so the
	-- dashboard Online badge stays truthful for quiet accounts.
	if not force and compareJson == lastSentJson
		and os.clock() - lastSentAt < 60 then
		setStatus("Connected, no change at " .. timeText(), C.green)
		return true
	end
	setStatus("Sending...", C.muted)
	local okReq, response = pcall(req, {
		Url = url .. "/api/stock",
		Method = "POST",
		Headers = {
			["Content-Type"] = "application/json",
			["x-stock-token"] = token,
		},
		Body = HttpService:JSONEncode(payload),
	})
	if not okReq then
		setStatus("Error: " .. tostring(response), C.red)
		notify("Barely Stock", "Send failed. Check the server URL and WiFi.")
		return false
	end
	local status = response and (response.StatusCode or response.Status)
	if status == 200 then
		lastSentJson = compareJson
		lastSentAt = os.clock()
		setStatus("Connected, last sent " .. timeText(), C.green)
		if not firstSendDone then
			firstSendDone = true
			notify("Barely Stock", "Monitoring connected. Stock sent to your dashboard.")
		end
		return true
	end
	setStatus("Server replied " .. tostring(status), C.red)
	notify("Barely Stock", "Server replied " .. tostring(status) .. ". Check the token.")
	return false
end

UI.monitorToggle = toggle(UI.monitorCard, UDim2.new(1, -18, 0, 71), false,
	function(state)
		monitoring = state
		if state then
			setStatus("Starting...", C.muted)
			task.spawn(function()
				while monitoring do
					sendOnce(false)
					local waited = 0
					while monitoring and waited < INTERVAL_SECONDS do
						task.wait(1)
						waited = waited + 1
					end
				end
				setStatus("Off", C.muted)
			end)
		else
			setStatus("Off", C.muted)
		end
	end)

connect(UI.sendNowButton.MouseButton1Click, function()
	task.spawn(function()
		sendOnce(true)
	end)
end)

-- Settings tab.
local settings = pages.Settings
UI.settingsCard = card(settings, UDim2.new(1, 0, 0, 250), UDim2.new(0, 0, 0, 0))
label(UI.settingsCard, "Menu", UDim2.new(1, -36, 0, 26),
	UDim2.new(0, 18, 0, 14), 17, C.text, true)
label(UI.settingsCard, "Watermark", UDim2.new(1, -130, 0, 30),
	UDim2.new(0, 18, 0, 56), 15, C.text, false)
UI.watermarkToggle = toggle(UI.settingsCard, UDim2.new(1, -18, 0, 71), true,
	function(state)
		watermark.Visible = state
	end)
UI.hideMenuButton = button(UI.settingsCard, "Hide Menu",
	UDim2.new(1, -36, 0, 44), UDim2.new(0, 18, 0, 104))
UI.stopAllButton = button(UI.settingsCard, "Stop All",
	UDim2.new(1, -36, 0, 44), UDim2.new(0, 18, 0, 160))
label(UI.settingsCard, "Stop All ends monitoring and closes this GUI.",
	UDim2.new(1, -36, 0, 20), UDim2.new(0, 18, 0, 214), 12, C.muted, false)

connect(UI.hideMenuButton.MouseButton1Click, function()
	window.Visible = false
	reopen.Visible = true
end)

local alive = true
local function cleanup()
	alive = false
	monitoring = false
	for _, conn in ipairs(connections) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	connections = {}
	if gui then
		gui:Destroy()
	end
	if genv.__BarelyStockCleanup == cleanup then
		genv.__BarelyStockCleanup = nil
	end
end
genv.__BarelyStockCleanup = cleanup

connect(UI.stopAllButton.MouseButton1Click, function()
	notify("Barely Stock", "Stopped. Execute again to reopen.")
	cleanup()
end)

-- Farm tab. Uses the game's own auto pathways found by read-only
-- discovery: the Setting event for auto toggles, Story and Raid
-- start invokes, Claim invokes, the public PetsUI hatch calls, and
-- the Roll invoke for auto summon x50. Raid needs a lobby first:
-- create(diff, bossKey), then start. Auto summon spends gems, so it
-- is never enabled by Auto All.
UI.farmPage = pages.Farm
UI.farmScroll = new("ScrollingFrame", {
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Size = UDim2.new(1, 0, 1, 0),
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = C.toggleOff,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, UI.farmPage)
local farmLeft = new("Frame", {
	BackgroundTransparency = 1,
	Size = UDim2.new(0.5, -7, 0, 0),
	Position = UDim2.new(0, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
}, UI.farmScroll)
new("UIListLayout", {
	Padding = UDim.new(0, 14),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, farmLeft)
local farmRight = new("Frame", {
	BackgroundTransparency = 1,
	Size = UDim2.new(0.5, -7, 0, 0),
	Position = UDim2.new(0.5, 7, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
}, UI.farmScroll)
new("UIListLayout", {
	Padding = UDim.new(0, 14),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, farmRight)

local farm = {
	battle = false,
	storyMode = false,
	raid = false,
	claim = false,
	hatch = false,
	afk = false,
	summon = false,
	bestHeroes = false,
	bestPet = false,
	bestGear = false,
	level80 = false,
	dupe5 = false,
	gear5 = false,
	diff = 1,
	raidDiff = 1,
	raidBoss = "raid_gun",
	raidBossIndex = 1,
	gemFloor = 0,
	bannerIndex = 1,
	summonPulls = 0,
	priority = false,
	storyPlan = "Progress",
	storyDiffMode = "Highest Unlocked",
	storyChapter = 0,
	storyStageSel = 0,
	elemRush = false,
	elemUseKeys = false,
	elemBoss = nil,
	elemBossIndex = 1,
	bossRush = false,
	rushBoss = nil,
	rushBossIndex = 1,
	rushBankAfter = 0,
	rushStarts = 0,
	worldBoss = false,
	guildBoss = false,
	secretBoss = false,
	specials = false,
	gearAbilities = false,
	battleSpeed = "Game Setting",
	chapterRun = false,
	runChapter = 1,
	runDiff = 1,
	runLimit = 0,
	chapterRuns = 0,
	waveFarm = false,
	waveResetAfter = 50,
	arena = false,
	arenaPower = 100,
	arenaLimit = 20,
	restAfterLosses = 3,
	restDuration = 60,
	retryDefeat = false,
	useRevive = false,
	keepRevives = 0,
	modeTeamMode = "Story",
	modeTeamSlot = 0,
	raidRotate = false,
	raidPowerDiff = false,
	losses = 0,
	restUntil = 0,
}
local farmLoops = { claim = false, hatch = false, afk = false, raid = false, summon = false, bestHeroes = false, bestPet = false, bestGear = false, level80 = false, dupe5 = false, gear5 = false, priority = false, elemRush = false, bossRush = false, worldBoss = false, guildBoss = false, secretBoss = false, specials = false, gearAbilities = false, chapterRun = false, waveFarm = false, arena = false, recovery = false }
local farmUiRefs = {}
local rankedHeroes, teamSize
local farmLastRaidAttempt = 0

UI.cardStatus = {}
local equipDetail = ""
local upgradeDetail = ""
UI.farmCard = card(farmLeft, UDim2.new(1, 0, 0, 238), UDim2.new(0, 0, 0, 0))
UI.farmCard.LayoutOrder = 1
cardHeader(UI.farmCard, "Master")
UI.farmStatus = statusBlock(UI.farmCard, 56)
toggleRowLabel(UI.farmCard, "Auto All", 116)
note(UI.farmCard, "Summon and upgrades stay manual-only.", 152, 18)
UI.farmStopButton = button(UI.farmCard, "Stop All",
	UDim2.new(1, -36, 0, 42), UDim2.new(0, 18, 0, 180))

local function setFarmStatus(text)
	UI.farmStatus.Text = text .. " (" .. timeText() .. ")"
end

local function farmSummary()
	local parts = {}
	if farm.battle then table.insert(parts, "Battle") end
	if farm.storyMode == true then
		table.insert(parts, "Story Next")
	elseif farm.storyMode == "repeat" then
		table.insert(parts, "Story Repeat")
	end
	if farm.raid then table.insert(parts, "Raid") end
	if farm.claim then table.insert(parts, "Claim") end
	if farm.hatch then table.insert(parts, "Hatch") end
	if farm.afk then table.insert(parts, "Anti AFK") end
	if farm.summon then table.insert(parts, "Summon x50") end
	if farm.bestHeroes then table.insert(parts, "Best Heroes") end
	if farm.bestPet then table.insert(parts, "Best Pet") end
	if farm.bestGear then table.insert(parts, "Best Gear") end
	if farm.level80 then table.insert(parts, "Level 80") end
	if farm.dupe5 then table.insert(parts, "Dupe +5") end
	if farm.gear5 then table.insert(parts, "Gear +5") end
	if farm.priority then table.insert(parts, "Priority") end
	if farm.elemRush then table.insert(parts, "Elem Rush") end
	if farm.bossRush then table.insert(parts, "Boss Rush") end
	if farm.worldBoss then table.insert(parts, "World Boss") end
	if farm.guildBoss then table.insert(parts, "Guild Boss") end
	if farm.secretBoss then table.insert(parts, "Secret Boss") end
	if farm.specials then table.insert(parts, "Specials") end
	if farm.gearAbilities then table.insert(parts, "Gear Abilities") end
	if farm.chapterRun then table.insert(parts, "Chapter Run") end
	if farm.waveFarm then table.insert(parts, "Wave Farm") end
	if farm.arena then table.insert(parts, "Arena") end
	if #parts == 0 then
		return "idle"
	end
	return table.concat(parts, ", ")
end

local function refreshFarmStatus(action)
	if action then
		setFarmStatus(farmSummary() .. " | " .. action)
	else
		setFarmStatus(farmSummary())
	end
	if UI.cardStatus.story then
		UI.cardStatus.story.Text = farm.storyMode == true and "Next stage"
			or farm.storyMode == "repeat" and "Repeat stage" or "Off"
	end
	if UI.cardStatus.raid then
		UI.cardStatus.raid.Text = farm.raid and "On" or "Off"
	end
	if UI.cardStatus.summon then
		UI.cardStatus.summon.Text = farm.summon
			and ("On, " .. farm.summonPulls .. " pulls") or "Off"
	end
	if UI.cardStatus.rewards then
		local parts = {}
		if farm.claim then table.insert(parts, "Claim") end
		if farm.hatch then table.insert(parts, "Hatch") end
		UI.cardStatus.rewards.Text = #parts > 0 and table.concat(parts, ", ") or "Off"
	end
	if UI.cardStatus.equip then
		local parts = {}
		if farm.bestHeroes then table.insert(parts, "Heroes") end
		if farm.bestPet then table.insert(parts, "Pet") end
		if farm.bestGear then table.insert(parts, "Gear") end
		local text = #parts > 0 and table.concat(parts, ", ") or "Off"
		if equipDetail ~= "" then
			text = text .. " | " .. equipDetail
		end
		UI.cardStatus.equip.Text = text
	end
	if UI.cardStatus.upgrades then
		local parts = {}
		if farm.level80 then table.insert(parts, "Level 80") end
		if farm.dupe5 then table.insert(parts, "Dupe +5") end
		if farm.gear5 then table.insert(parts, "Gear +5") end
		local text = #parts > 0 and table.concat(parts, ", ") or "Off"
		if upgradeDetail ~= "" then
			text = text .. " | " .. upgradeDetail
		end
		UI.cardStatus.upgrades.Text = text
	end
	if UI.cardStatus.priority then
		UI.cardStatus.priority.Text = farm.priority and "First ready mode wins" or "Off"
	end
	if UI.cardStatus.elem then
		UI.cardStatus.elem.Text = farm.elemRush and "On" or "Off"
	end
	if UI.cardStatus.rush then
		UI.cardStatus.rush.Text = farm.bossRush
			and ("On, " .. farm.rushStarts .. " starts") or "Off"
	end
	if UI.cardStatus.bosses then
		local parts = {}
		if farm.worldBoss then table.insert(parts, "World") end
		if farm.guildBoss then table.insert(parts, "Guild") end
		if farm.secretBoss then table.insert(parts, "Secret") end
		UI.cardStatus.bosses.Text = #parts > 0 and table.concat(parts, ", ") or "Off"
	end
	if UI.cardStatus.battle then
		local parts = {}
		if farm.specials then table.insert(parts, "Specials") end
		if farm.gearAbilities then table.insert(parts, "Gear Abilities") end
		UI.cardStatus.battle.Text = #parts > 0 and table.concat(parts, ", ") or "Off"
	end
	if UI.cardStatus.chapter then
		UI.cardStatus.chapter.Text = farm.chapterRun
			and ("On, " .. farm.chapterRuns .. " runs") or "Off"
	end
	if UI.cardStatus.wave then
		UI.cardStatus.wave.Text = farm.waveFarm and "On" or "Off"
	end
	if UI.cardStatus.arena then
		UI.cardStatus.arena.Text = farm.arena and "Arena closed, waiting" or "Off"
	end
	if UI.cardStatus.recovery then
		local parts = {}
		if farm.retryDefeat then table.insert(parts, "Retry") end
		if farm.useRevive then table.insert(parts, "Revive Tokens") end
		UI.cardStatus.recovery.Text = #parts > 0 and table.concat(parts, ", ") or "Off"
	end
	if UI.cardStatus.rotation then
		local parts = {}
		if farm.raidRotate then table.insert(parts, "Rotate") end
		if farm.raidPowerDiff then table.insert(parts, "Power Diff") end
		UI.cardStatus.rotation.Text = #parts > 0 and table.concat(parts, ", ") or "Off"
	end
	if UI.cardStatus.session then
		local parts = {}
		if farm.battle then table.insert(parts, "Battle") end
		if farm.afk then table.insert(parts, "Anti AFK") end
		UI.cardStatus.session.Text = #parts > 0 and table.concat(parts, ", ") or "Off"
	end
end

local function setUpgradeStatus(text)
	upgradeDetail = text
	refreshFarmStatus(text)
end

local function setEquipStatus(text)
	equipDetail = text
	refreshFarmStatus(text)
end

local function getRemote(name)
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	if not folder then
		return nil
	end
	return folder:FindFirstChild(name)
end

local function fireSetting(key, value)
	local remote = getRemote("Setting")
	if not remote then
		return false, "Setting remote missing"
	end
	local ok, err = pcall(function()
		remote:FireServer(key, value)
	end)
	return ok, err
end

local function invokeRemote(name, ...)
	local remote = getRemote(name)
	if not remote then
		return false, name .. " remote missing"
	end
	local args = { ... }
	local argCount = select("#", ...)
	local ok, result = pcall(function()
		return remote:InvokeServer(table.unpack(args, 1, argCount))
	end)
	return ok, result
end

local function waitWhile(seconds, flagName)
	local waited = 0
	while alive and farm[flagName] and waited < seconds do
		task.wait(1)
		waited = waited + 1
	end
	return alive and farm[flagName]
end

local function claimAll()
	local actions = { "all", "daily", "group", "bonus", "offline" }
	local done = 0
	for _, action in ipairs(actions) do
		local ok = invokeRemote("Claim", action)
		if ok then
			done = done + 1
		end
		task.wait(0.4 + math.random() * 0.6)
	end
	return done
end

local function startClaimLoop()
	if farmLoops.claim then
		return
	end
	farmLoops.claim = true
	task.spawn(function()
		while alive and farm.claim do
			local done = claimAll()
			refreshFarmStatus("claimed " .. done .. " checks")
			if not waitWhile(math.random(45, 90), "claim") then
				break
			end
		end
		farmLoops.claim = false
	end)
end

local function startHatchLoop()
	if farmLoops.hatch then
		return
	end
	farmLoops.hatch = true
	task.spawn(function()
		while alive and farm.hatch do
			local data = getData()
			local hatched = false
			if data then
				local okPets, PetsUI = pcall(function()
					return require(ReplicatedStorage.Client.PetsUI)
				end)
				if okPets and type(PetsUI) == "table" then
					local eggs = tonumber(data.petEggs) or 0
					if eggs > 0 and type(PetsUI.Hatch) == "function" then
						local count = math.min(10, eggs)
						local ok = pcall(PetsUI.Hatch, count)
						if ok then
							hatched = true
							refreshFarmStatus("hatched " .. count .. " pet eggs")
						end
					end
					local beastEggs = tonumber(data.beastEggs) or 0
					if beastEggs > 0 and type(PetsUI.HatchBeast) == "function" then
						local count = math.min(10, beastEggs)
						local ok = pcall(PetsUI.HatchBeast, count)
						if ok then
							hatched = true
							refreshFarmStatus("hatched " .. count .. " beast eggs")
						end
					end
				end
			end
			if not hatched then
				refreshFarmStatus("no eggs to hatch")
			end
			if not waitWhile(math.random(20, 40), "hatch") then
				break
			end
		end
		farmLoops.hatch = false
	end)
end

local function startAfkLoop()
	if farmLoops.afk then
		return
	end
	farmLoops.afk = true
	task.spawn(function()
		local VirtualUser = game:GetService("VirtualUser")
		while alive and farm.afk do
			pcall(function()
				VirtualUser:CaptureController()
				VirtualUser:ClickButton2(Vector2.new())
			end)
			if not waitWhile(math.random(50, 70), "afk") then
				break
			end
		end
		farmLoops.afk = false
	end)
end


-- UI.summonToggle declared in UI table
local function shortResult(result)
	if result == nil then
		return "no reply"
	end
	if type(result) == "table" then
		if type(result.msg) == "string" then
			return result.msg:sub(1, 60)
		end
		local count = 0
		for _ in pairs(result) do
			count = count + 1
		end
		return "table " .. count .. " entries"
	end
	return tostring(result):sub(1, 60)
end

local function raidBossList()
	local list = { "raid_gun" }
	pcall(function()
		local Raid = require(ReplicatedStorage.Shared.Raid)
		if type(Raid.List) == "table" and #Raid.List > 0 then
			list = {}
			for _, key in ipairs(Raid.List) do
				if type(key) == "string" then
					table.insert(list, key)
				end
			end
			if #list == 0 then
				list = { "raid_gun" }
			end
		elseif type(Raid.BossKey) == "string" then
			list = { Raid.BossKey }
		end
	end)
	return list
end

local function inRaidNow()
	local readable, value = false, false
	pcall(function()
		local RaidUI = require(ReplicatedStorage.Client.RaidUI)
		if type(RaidUI.InRaid) == "function" then
			value = RaidUI.InRaid() == true
			readable = true
		end
	end)
	return readable, value
end

local function startRaidOnce()
	if farm.raidRotate then
		local list = raidBossList()
		farm.raidBossIndex = farm.raidBossIndex % #list + 1
		farm.raidBoss = list[farm.raidBossIndex]
		if farmUiRefs.raidBossButton then
			farmUiRefs.raidBossButton.Text = "   " .. farm.raidBoss
		end
	end
	if farm.raidPowerDiff then
		local data = getData()
		local ranked = rankedHeroes(data)
		local power = 0
		for i = 1, math.min(teamSize(data), #ranked) do
			power = power + (ranked[i].power or 0)
		end
		if power >= 20000 then
			farm.raidDiff = 3
		elseif power >= 5000 then
			farm.raidDiff = 2
		else
			farm.raidDiff = 1
		end
		if farmUiRefs.raidDiffButton then
			local names = { "NORMAL", "NIGHTMARE", "ABYSS" }
			farmUiRefs.raidDiffButton.Text = "   " .. names[farm.raidDiff]
		end
	end
	farmLastRaidAttempt = os.clock()
	local okCreate, createResult = invokeRemote("Raid", "create", farm.raidDiff, farm.raidBoss)
	refreshFarmStatus("raid create " .. farm.raidBoss .. " diff " .. farm.raidDiff
		.. ": " .. (okCreate and shortResult(createResult) or ("failed " .. shortResult(createResult))))
	task.wait(1.5 + math.random() * 1.5)
	local okStart, startResult = invokeRemote("Raid", "start")
	if okStart then
		refreshFarmStatus("raid start sent: " .. shortResult(startResult))
	else
		refreshFarmStatus("raid start failed: " .. shortResult(startResult))
	end
	return okCreate, okStart
end

local function startRaidLoop()
	if farmLoops.raid then
		return
	end
	farmLoops.raid = true
	task.spawn(function()
		while alive and farm.raid do
			local readable, inRaid = inRaidNow()
			local sinceAttempt = os.clock() - farmLastRaidAttempt
			local minGap = 45
			if readable and not inRaid and farmLastRaidAttempt > 0 then
				minGap = 20
			end
			if inRaid then
				refreshFarmStatus("raid in progress")
			elseif farm.priority then
				-- Coordinator triggers raid starts in priority order.
			elseif sinceAttempt >= minGap then
				startRaidOnce()
			end
			if not waitWhile(math.random(15, 30), "raid") then
				break
			end
		end
		farmLoops.raid = false
	end)
end

local function bannerList()
	local list = { { id = nil, name = "Standard" } }
	pcall(function()
		local Defs = require(ReplicatedStorage.Shared.Defs)
		if type(Defs.Banners) == "table" then
			for _, banner in ipairs(Defs.Banners) do
				if type(banner) == "table" and type(banner.id) == "string" then
					table.insert(list, { id = banner.id, name = tostring(banner.name or banner.id) })
				end
			end
		end
	end)
	return list
end

local function summonResultNote(result)
	if type(result) ~= "table" then
		return shortResult(result)
	end
	if type(result.msg) == "string" then
		return result.msg:sub(1, 60)
	end
	local count, best = 0, 0
	local function scan(tbl, depth)
		if depth > 3 then
			return
		end
		for _, value in pairs(tbl) do
			if type(value) == "table" then
				if type(value.rarity) == "number" then
					count = count + 1
					if value.rarity > best then
						best = value.rarity
					end
				end
				if value.secret == true then
					best = math.max(best, 99)
				end
				scan(value, depth + 1)
			end
		end
	end
	scan(result, 1)
	if count > 0 then
		if best >= 99 then
			return count .. " results, SECRET in results"
		end
		return count .. " results, best rarity " .. best
	end
	return shortResult(result)
end

local function startSummonLoop()
	if farmLoops.summon then
		return
	end
	farmLoops.summon = true
	task.spawn(function()
		fireSetting("opt", { "skipSummon", true })
		fireSetting("opt", { "hideSummon", true })
		local errors = 0
		while alive and farm.summon do
			local data = getData()
			local gems = data and tonumber(data.gems) or nil
			if not gems then
				refreshFarmStatus("summon waiting for data")
				if not waitWhile(10, "summon") then
					break
				end
			elseif gems < 5000 + farm.gemFloor then
				farm.summon = false
				if UI.summonToggle then
					UI.summonToggle.set(false)
				end
				refreshFarmStatus("summon stopped, gems " .. gems
					.. " below " .. (5000 + farm.gemFloor))
				break
			else
				local banners = bannerList()
				local banner = banners[math.min(farm.bannerIndex, #banners)] or banners[1]
				local featuredId, tierId = nil, nil
				pcall(function()
					local BannerUI = require(ReplicatedStorage.Client.BannerUI)
					if banner.id == nil and type(BannerUI.FeaturedNow) == "function" then
						featuredId = BannerUI.FeaturedNow()
					end
					if type(BannerUI.TierId) == "function" then
						tierId = BannerUI.TierId()
					end
				end)
				local ok, result = invokeRemote("Roll", 50, banner.id, nil, featuredId, tierId)
				if ok then
					errors = 0
					farm.summonPulls = farm.summonPulls + 1
					local after = getData()
					local left = after and tonumber(after.gems) or gems - 5000
					refreshFarmStatus("summon x50 #" .. farm.summonPulls .. " "
						.. banner.name .. ", gems left " .. tostring(left)
						.. ", " .. summonResultNote(result))
					local pace = nil
					pcall(function()
						local Defs = require(ReplicatedStorage.Shared.Defs)
						if type(Defs.SummonWait) == "function" then
							pace = tonumber(Defs.SummonWait(50))
						end
					end)
					if not pace or pace < 1 or pace > 120 then
						pace = math.random(10, 15)
					end
					if not waitWhile(pace + 2 + math.random() * 3, "summon") then
						break
					end
				else
					errors = errors + 1
					refreshFarmStatus("summon failed (" .. errors .. "/3): "
						.. shortResult(result))
					if errors >= 3 then
						farm.summon = false
						if UI.summonToggle then
							UI.summonToggle.set(false)
						end
						refreshFarmStatus("summon stopped after 3 errors")
						break
					end
					if not waitWhile(math.random(30, 60), "summon") then
						break
					end
				end
			end
		end
		farmLoops.summon = false
	end)
end


-- Auto equip and upgrade helpers. Equip-best features spend nothing
-- and may join Auto All. Upgrade features consume scrolls or gear
-- materials, so they are manual-only and never enabled by Auto All.
local bestHeroToggle, bestPetToggle, bestGearToggle
local level80Toggle, dupe5Toggle, gear5Toggle
local farmBusy = {}

local function requireModule(path)
	local cur = ReplicatedStorage
	for part in string.gmatch(path, "[^%.]+") do
		cur = cur and cur:FindFirstChild(part)
	end
	if not cur then
		return nil
	end
	local ok, mod = pcall(require, cur)
	if ok and type(mod) == "table" then
		return mod
	end
	return nil
end

local function responseState(ok, result)
	if not ok then
		return false, shortResult(result)
	end
	if type(result) == "table" then
		if result.ok == false then
			return false, shortResult(result)
		end
		if type(result.msg) == "string" and result.ok ~= true then
			return false, result.msg:sub(1, 80)
		end
	end
	return true, shortResult(result)
end

local function heroLevel(data, heroId)
	if data and type(data.lv) == "table" then
		return tonumber(data.lv[heroId]) or 1
	end
	return 1
end

local function heroStars(data, heroId)
	if data and type(data.dupes) == "table" then
		return tonumber(data.dupes[heroId]) or 0
	end
	return 0
end

rankedHeroes = function(data)
	local ranked = {}
	if not data or type(data.owned) ~= "table" then
		return ranked
	end
	local Defs = requireModule("Shared.Defs")
	local seen = {}
	local function addHero(heroId)
		if type(heroId) ~= "string" or seen[heroId] then
			return
		end
		seen[heroId] = true
		local level = heroLevel(data, heroId)
		local stars = heroStars(data, heroId)
		local power = level * 100 + stars * 1000
		if Defs and type(Defs.Stats) == "function" then
			local ok, value = pcall(Defs.Stats, heroId, level, stars)
			if ok and type(value) == "number" then
				power = value
			end
		end
		table.insert(ranked, { id = heroId, power = power, level = level, stars = stars })
	end
	for heroId in pairs(data.owned) do
		addHero(heroId)
	end
	if type(data.team) == "table" then
		for _, heroId in ipairs(data.team) do
			addHero(heroId)
		end
	end
	table.sort(ranked, function(a, b)
		if a.power == b.power then
			return a.id < b.id
		end
		return a.power > b.power
	end)
	return ranked
end

teamSize = function(data)
	local size = nil
	pcall(function()
		local Defs = requireModule("Shared.Defs")
		if Defs and type(Defs.TeamSize) == "number" then
			size = Defs.TeamSize
		end
	end)
	if not size and data and type(data.team) == "table" and #data.team > 0 then
		size = #data.team
	end
	return math.max(1, math.min(8, tonumber(size) or 4))
end

local function equipBestHeroes()
	if farmBusy.heroes then
		return
	end
	farmBusy.heroes = true
	local data = getData()
	local ranked = rankedHeroes(data)
	if #ranked == 0 then
		refreshFarmStatus("best heroes: no owned heroes readable")
		farmBusy.heroes = false
		return
	end
	local size = math.min(teamSize(data), #ranked)
	local best = {}
	for i = 1, size do
		best[i] = ranked[i].id
	end
	local current = {}
	if data and type(data.team) == "table" then
		for i, heroId in ipairs(data.team) do
			current[i] = heroId
		end
	end
	local same = #current == #best
	if same then
		for i = 1, #best do
			if current[i] ~= best[i] then
				same = false
				break
			end
		end
	end
	if same then
		refreshFarmStatus("best heroes already equipped: " .. table.concat(best, ", "))
	else
		local remote = getRemote("SetTeam")
		if not remote then
			refreshFarmStatus("best heroes failed: SetTeam remote missing")
		else
			local ok, err = pcall(function()
				remote:FireServer(best)
			end)
			if ok then
				refreshFarmStatus("best heroes equipped: " .. table.concat(best, ", "))
			else
				refreshFarmStatus("best heroes failed: " .. tostring(err):sub(1, 70))
			end
		end
	end
	farmBusy.heroes = false
end

local rarityRank = {
	common = 1, uncommon = 2, rare = 3, epic = 4, legendary = 5,
	mythic = 6, limited = 7, secret = 8, divine = 9,
}

local function rarityValue(value)
	if type(value) == "number" then
		return value
	end
	if type(value) == "string" then
		return rarityRank[string.lower(value)] or 0
	end
	return 0
end

local function rankedPets(data)
	local ranked = {}
	if not data or type(data.petBag) ~= "table" then
		return ranked
	end
	local Pets = requireModule("Shared.Pets")
	for instanceId, item in pairs(data.petBag) do
		if type(item) == "table" and type(item.k) == "string" then
			local rarity = 0
			local name = item.k
			pcall(function()
				local def = Pets and type(Pets.Defs) == "table" and Pets.Defs[item.k] or nil
				if type(def) == "table" then
					rarity = rarityValue(def.rarity)
					name = tostring(def.name or name)
				end
			end)
			table.insert(ranked, {
				id = tostring(instanceId),
				key = item.k,
				name = name,
				rarity = rarity,
				stars = tonumber(item.st) or 0,
			})
		end
	end
	table.sort(ranked, function(a, b)
		if a.rarity ~= b.rarity then
			return a.rarity > b.rarity
		end
		if a.stars ~= b.stars then
			return a.stars > b.stars
		end
		return a.id < b.id
	end)
	return ranked
end

local lastEquippedPetId = nil
local function equipBestPet(manual)
	if farmBusy.pet then
		return
	end
	farmBusy.pet = true
	local data = getData()
	local ranked = rankedPets(data)
	if #ranked == 0 then
		refreshFarmStatus("best pet: no pets readable")
		farmBusy.pet = false
		return
	end
	local best = ranked[1]
	if not manual and (data.petId == best.id or lastEquippedPetId == best.id) then
		refreshFarmStatus("best pet already equipped: " .. best.name)
		farmBusy.pet = false
		return
	end
	local PetsUI = requireModule("Client.PetsUI")
	if not PetsUI or type(PetsUI.Equip) ~= "function" then
		refreshFarmStatus("best pet failed: PetsUI.Equip missing")
		farmBusy.pet = false
		return
	end
	local ok, err = pcall(PetsUI.Equip, best.id)
	if ok then
		lastEquippedPetId = best.id
		refreshFarmStatus("best pet equipped: " .. best.name .. " (" .. best.id .. ")")
	else
		refreshFarmStatus("best pet failed: " .. tostring(err):sub(1, 70))
	end
	farmBusy.pet = false
end

-- Gear verified by discovery: data.gear is keyed by instance id
-- (like g12), item { t = piece type, l = level, r = rarity,
-- s = stats }. Slots are generic 1 and 2, each hero holds 2 gear.
local function gearEntries(data)
	local entries = {}
	if not data or type(data.gear) ~= "table" then
		return entries
	end
	local Equip = requireModule("Shared.Equip")
	for instanceId, item in pairs(data.gear) do
		if type(item) == "table" then
			local statSum = 0
			if type(item.s) == "table" then
				for _, value in pairs(item.s) do
					if type(value) == "number" then
						statSum = statSum + value
					end
				end
			end
			local name = tostring(item.t or instanceId)
			if Equip and type(Equip.Def) == "function" and item.t then
				local ok, def = pcall(Equip.Def, item.t)
				if ok and type(def) == "table" and type(def.name) == "string" then
					name = def.name
				end
			end
			table.insert(entries, {
				id = instanceId,
				key = instanceId,
				item = item,
				piece = item.t,
				name = name,
				rarity = rarityValue(item.r),
				level = tonumber(item.l) or 0,
				value = statSum,
			})
		end
	end
	table.sort(entries, function(a, b)
		if a.rarity ~= b.rarity then
			return a.rarity > b.rarity
		end
		if a.level ~= b.level then
			return a.level > b.level
		end
		if a.value ~= b.value then
			return a.value > b.value
		end
		return tostring(a.id) < tostring(b.id)
	end)
	return entries
end

-- Worn gear for one hero: returns slot-to-instance map plus a set of
-- worn instance ids. Shape is parsed defensively.
local function wornGear(data, heroId)
	local bySlot = {}
	local wornSet = {}
	local readable = false
	local Equip = requireModule("Shared.Equip")
	if Equip and type(Equip.Worn) == "function" then
		local ok, worn = pcall(Equip.Worn, data, heroId)
		if ok and type(worn) == "table" then
			readable = true
			for key, value in pairs(worn) do
				local instanceId = nil
				if type(value) == "string" or type(value) == "number" then
					instanceId = value
				elseif type(value) == "table" then
					instanceId = value.id or value.instanceId or value.key
				end
				if instanceId ~= nil then
					wornSet[tostring(instanceId)] = true
					local slot = tonumber(key)
					if slot then
						bySlot[slot] = tostring(instanceId)
					end
				end
			end
		end
	end
	return bySlot, wornSet, readable
end

local gearRejected = {}
local lastGearSignature = nil
local function equipBestGear(manual)
	if farmBusy.gear then
		return
	end
	farmBusy.gear = true
	local data = getData()
	local entries = gearEntries(data)
	if #entries == 0 then
		setEquipStatus("best gear: no gear in bag readable")
		farmBusy.gear = false
		return
	end
	local heroes = {}
	if type(data.team) == "table" and #data.team > 0 then
		for _, heroId in ipairs(data.team) do
			table.insert(heroes, heroId)
		end
	else
		local ranked = rankedHeroes(data)
		for i = 1, math.min(teamSize(data), #ranked) do
			table.insert(heroes, ranked[i].id)
		end
	end
	if #heroes == 0 then
		setEquipStatus("best gear: no team heroes readable")
		farmBusy.gear = false
		return
	end
	local pool = {}
	for _, entry in ipairs(entries) do
		if not gearRejected[tostring(entry.id)] then
			table.insert(pool, entry)
		end
	end
	-- Top 2 pieces per hero, strongest hero (team order) first.
	local plan = {}
	local cursor = 1
	for _, heroId in ipairs(heroes) do
		for slot = 1, 2 do
			local entry = pool[cursor]
			if entry then
				table.insert(plan, { hero = heroId, slot = slot, entry = entry })
				cursor = cursor + 1
			end
		end
	end
	local signatureParts = {}
	for _, step in ipairs(plan) do
		table.insert(signatureParts,
			step.hero .. ":" .. step.slot .. ":" .. tostring(step.entry.id))
	end
	local signature = table.concat(signatureParts, "|")
	if not manual and signature == lastGearSignature then
		setEquipStatus("best gear already set, 2 per hero")
		farmBusy.gear = false
		return
	end
	local acted, skipped, failed = 0, 0, 0
	local heroNotes = {}
	for _, step in ipairs(plan) do
		local bySlot, wornSet = wornGear(getData() or data, step.hero)
		if bySlot[step.slot] == tostring(step.entry.id)
			or wornSet[tostring(step.entry.id)] then
			skipped = skipped + 1
		else
			local ok, result = invokeRemote("Gear", "equip",
				step.hero, step.slot, step.entry.id)
			local good, note = responseState(ok, result)
			if good then
				acted = acted + 1
				heroNotes[step.hero] = (heroNotes[step.hero] or step.hero .. ": ")
					.. step.entry.name .. " +" .. step.entry.level .. ", "
				setEquipStatus("gear " .. step.entry.name .. " +" .. step.entry.level
					.. " on " .. step.hero .. " slot " .. step.slot)
			else
				failed = failed + 1
				gearRejected[tostring(step.entry.id)] = true
				setEquipStatus("gear equip rejected " .. step.entry.name
					.. " on " .. step.hero .. ": " .. note)
			end
			task.wait(0.5 + math.random() * 0.8)
		end
	end
	lastGearSignature = signature
	local summary = {}
	for _, heroId in ipairs(heroes) do
		if heroNotes[heroId] then
			table.insert(summary, (heroNotes[heroId]:gsub(", $", "")))
		end
	end
	setEquipStatus("best gear done: " .. acted .. " equipped, "
		.. skipped .. " already worn, " .. failed .. " rejected"
		.. (#summary > 0 and (" | " .. table.concat(summary, " | ")) or ""))
	farmBusy.gear = false
end

local function startEquipLoop(flagName, action)
	if farmLoops[flagName] then
		return
	end
	farmLoops[flagName] = true
	task.spawn(function()
		while alive and farm[flagName] do
			action(false)
			if not waitWhile(math.random(60, 120), flagName) then
				break
			end
		end
		farmLoops[flagName] = false
	end)
end

-- Upgrade loops never flip their own toggle off. When done, blocked,
-- or out of materials they report in the Upgrades card status and
-- recheck later, so the toggle visibly stays ON while auto is armed.
local function teamHeroIds(data)
	local heroes = {}
	if data and type(data.team) == "table" and #data.team > 0 then
		for _, heroId in ipairs(data.team) do
			table.insert(heroes, heroId)
		end
	else
		local ranked = rankedHeroes(data)
		for i = 1, math.min(teamSize(data), #ranked) do
			table.insert(heroes, ranked[i].id)
		end
	end
	return heroes
end

local function startLevel80Loop()
	if farmLoops.level80 then
		return
	end
	farmLoops.level80 = true
	task.spawn(function()
		local errors = 0
		local evolveBlocked = {}
		while alive and farm.level80 do
			local data = getData()
			if not data then
				setUpgradeStatus("level 80 auto on, waiting for data")
				if not waitWhile(10, "level80") then break end
			else
				local heroes = teamHeroIds(data)
				local target = nil
				local remaining = 0
				for _, heroId in ipairs(heroes) do
					if heroLevel(data, heroId) < 80 then
						remaining = remaining + 1
						if not evolveBlocked[heroId] and not target then
							target = heroId
						end
					end
				end
				if remaining == 0 then
					setUpgradeStatus("level 80 done for team, auto stays on")
					if not waitWhile(60, "level80") then break end
				elseif not target then
					setUpgradeStatus("level 80 waiting, awaken rejected for remaining heroes")
					evolveBlocked = {}
					if not waitWhile(60, "level80") then break end
				else
					local level = heroLevel(data, target)
					local awakened = type(data.evo) == "table"
						and data.evo[target] == true
					if level >= 60 and not awakened then
						-- Level cap is 60 until awakened, awaken first.
						setUpgradeStatus("awakening " .. target .. " at level " .. level)
						local ok, result = invokeRemote("Evolve", target)
						local good, note = responseState(ok, result)
						task.wait(1)
						local after = getData()
						local nowAwakened = after and type(after.evo) == "table"
							and after.evo[target] == true
						if nowAwakened then
							errors = 0
							setUpgradeStatus(target .. " awakened, leveling to 80")
						else
							evolveBlocked[target] = true
							setUpgradeStatus("awaken " .. target .. " rejected: "
								.. (good and "not awakened yet" or note))
						end
						if not waitWhile(math.random(2, 5), "level80") then break end
					else
						local scrolls = type(data.scrolls) == "table" and data.scrolls or {}
						local scrollId = nil
						for _, id in ipairs({ "l", "m", "s" }) do
							if (tonumber(scrolls[id]) or 0) > 0 then
								scrollId = id
								break
							end
						end
						if not scrollId then
							setUpgradeStatus("level 80 auto on, no scrolls left, rechecking")
							if not waitWhile(60, "level80") then break end
						else
							local count = 5
							pcall(function()
								local Balance = requireModule("Shared.Balance")
								local xpEach = Balance and type(Balance.ScrollById) == "table"
									and Balance.ScrollById[scrollId]
									and tonumber(Balance.ScrollById[scrollId].xp) or nil
								local needed = nil
								if Balance and type(Balance.XpToNext) == "function" then
									local okA, a = pcall(Balance.XpToNext, level)
									if okA and type(a) == "number" then
										needed = a
									else
										local okB, b = pcall(Balance.XpToNext, target, level)
										if okB and type(b) == "number" then
											needed = b
										end
									end
								end
								if xpEach and xpEach > 0 and needed and needed > 0 then
									count = math.ceil(needed / xpEach)
								end
							end)
							count = math.max(1, math.min(count,
								tonumber(scrolls[scrollId]) or 1, 50))
							local ok, result = invokeRemote("Level", "scroll",
								target, scrollId, count)
							local good, note = responseState(ok, result)
							task.wait(1)
							local after = getData()
							local newLevel = after and heroLevel(after, target) or level
							local left = after and type(after.scrolls) == "table"
								and tostring(after.scrolls.s or 0) .. "/"
									.. tostring(after.scrolls.m or 0) .. "/"
									.. tostring(after.scrolls.l or 0) or "?"
							if good and newLevel > level then
								errors = 0
								setUpgradeStatus("level " .. target .. " " .. level
									.. " to " .. newLevel .. "/80, scrolls s/m/l " .. left)
							else
								errors = errors + 1
								setUpgradeStatus("level " .. target .. " failed ("
									.. errors .. "/3): " .. note)
								if errors >= 3 then
									errors = 0
									setUpgradeStatus("level 80 pausing after errors, auto stays on")
									if not waitWhile(60, "level80") then break end
								end
							end
							if not waitWhile(math.random(2, 5), "level80") then break end
						end
					end
				end
			end
		end
		farmLoops.level80 = false
	end)
end

local function startDupe5Loop()
	if farmLoops.dupe5 then
		return
	end
	farmLoops.dupe5 = true
	task.spawn(function()
		local blocked = {}
		while alive and farm.dupe5 do
			local data = getData()
			if not data then
				setUpgradeStatus("dupe +5 auto on, waiting for data")
				if not waitWhile(10, "dupe5") then break end
			else
				local heroes = teamHeroIds(data)
				local target = nil
				local remaining = 0
				for _, heroId in ipairs(heroes) do
					if heroStars(data, heroId) < 5 then
						remaining = remaining + 1
						if not blocked[heroId] and not target then
							target = heroId
						end
					end
				end
				if remaining == 0 then
					setUpgradeStatus("dupe +5 done for team, auto stays on")
					if not waitWhile(60, "dupe5") then break end
				elseif not target then
					setUpgradeStatus("dupe +5 auto on, waiting for duplicate copies")
					blocked = {}
					if not waitWhile(60, "dupe5") then break end
				else
					local before = heroStars(data, target)
					setUpgradeStatus("dupe " .. target .. " +" .. before
						.. "/5, applying duplicate")
					local ok, result = invokeRemote("Level", "dupe", target)
					local good, note = responseState(ok, result)
					task.wait(1)
					local after = getData()
					local now = after and heroStars(after, target) or before
					if good and now > before then
						setUpgradeStatus("dupe " .. target .. " +" .. now .. "/5")
					else
						blocked[target] = true
						setUpgradeStatus("dupe " .. target .. " blocked: " .. note)
					end
					if not waitWhile(math.random(2, 5), "dupe5") then break end
				end
			end
		end
		farmLoops.dupe5 = false
	end)
end

local function startGear5Loop()
	if farmLoops.gear5 then
		return
	end
	farmLoops.gear5 = true
	task.spawn(function()
		local blocked = {}
		while alive and farm.gear5 do
			local data = getData()
			local entries = gearEntries(data)
			if #entries == 0 then
				setUpgradeStatus("gear +5 auto on, no gear readable, rechecking")
				if not waitWhile(60, "gear5") then break end
			else
				-- Equipped pieces first via Worn, else the best
				-- 2 per team hero from the bag.
				local wornSet = {}
				local anyWorn = false
				for _, heroId in ipairs(teamHeroIds(data)) do
					local _, set = wornGear(data, heroId)
					for instanceId in pairs(set) do
						wornSet[instanceId] = true
						anyWorn = true
					end
				end
				local candidates = {}
				if anyWorn then
					for _, entry in ipairs(entries) do
						if wornSet[tostring(entry.id)] then
							table.insert(candidates, entry)
						end
					end
				end
				if #candidates == 0 then
					local limit = math.min(#entries, teamSize(data) * 2)
					for i = 1, limit do
						table.insert(candidates, entries[i])
					end
				end
				local target = nil
				local remaining = 0
				for _, entry in ipairs(candidates) do
					if entry.level < 5 then
						remaining = remaining + 1
						if not blocked[tostring(entry.id)] and not target then
							target = entry
						end
					end
				end
				if remaining == 0 then
					setUpgradeStatus("gear +5 done for equipped gear, auto stays on")
					if not waitWhile(60, "gear5") then break end
				elseif not target then
					setUpgradeStatus("gear +5 auto on, upgrades rejected or funds missing, rechecking")
					blocked = {}
					if not waitWhile(60, "gear5") then break end
				else
					setUpgradeStatus("gear " .. target.name .. " +" .. target.level
						.. "/5, upgrading")
					local ok, result = invokeRemote("Gear", "upgrade", target.id)
					local good, note = responseState(ok, result)
					task.wait(1)
					local newLevel = target.level
					for _, entry in ipairs(gearEntries(getData())) do
						if tostring(entry.id) == tostring(target.id) then
							newLevel = entry.level
							break
						end
					end
					if good and newLevel > target.level then
						setUpgradeStatus("gear " .. target.name
							.. " +" .. newLevel .. "/5")
					else
						blocked[tostring(target.id)] = true
						setUpgradeStatus("gear " .. target.name
							.. " upgrade blocked: " .. note)
					end
					if not waitWhile(math.random(2, 5), "gear5") then break end
				end
			end
		end
		farmLoops.gear5 = false
	end)
end

-- Soraness-style farm modes. All default off, spending modes are
-- manual-only and never enabled by Auto All. Every invoke is pcall
-- guarded with randomized intervals and rejection backoff.
local function setCardStatus(key, text)
	if UI.cardStatus[key] then
		UI.cardStatus[key].Text = text
	end
end

local function fireEvent(name, ...)
	local remote = getRemote(name)
	if not remote then
		return false, name .. " remote missing"
	end
	local args = { ... }
	local argCount = select("#", ...)
	local ok, err = pcall(function()
		remote:FireServer(table.unpack(args, 1, argCount))
	end)
	return ok, err
end

local function resting()
	return os.clock() < (farm.restUntil or 0)
end

local function collectKeys(mod, depth, out, seen)
	if type(mod) ~= "table" or depth > 2 then
		return
	end
	for key, value in pairs(mod) do
		if type(value) == "table" then
			local id = value.id or value.key
			if type(id) == "string" and not seen[id] then
				seen[id] = true
				table.insert(out, id)
			elseif type(key) == "string" and (value.name or value.hp or value.power) and not seen[key] then
				seen[key] = true
				table.insert(out, key)
			else
				collectKeys(value, depth + 1, out, seen)
			end
		end
	end
end

local function moduleKeyList(path, fallback)
	local out, seen = {}, {}
	local mod = requireModule(path)
	if mod then
		collectKeys(mod, 1, out, seen)
	end
	table.sort(out)
	if #out == 0 then
		return fallback
	end
	return out
end

local function perChapter()
	local value = 5
	pcall(function()
		local Story = requireModule("Shared.Story")
		if Story and type(Story.PerChapter) == "number" and Story.PerChapter > 0 then
			value = Story.PerChapter
		end
	end)
	return value
end

local function storyCap()
	local cap = 65
	pcall(function()
		local Story = requireModule("Shared.Story")
		if Story and type(Story.Count) == "number" and Story.Count > 0 then
			cap = Story.Count
		end
	end)
	return cap
end

local function storyDiffResolved(data)
	if farm.storyDiffMode ~= "Highest Unlocked" then
		return tonumber(farm.storyDiffMode) or farm.diff or 1
	end
	local function anyStars(tbl)
		if type(tbl) ~= "table" then
			return false
		end
		for _, value in pairs(tbl) do
			if (tonumber(value) or 0) > 0 then
				return true
			end
		end
		return false
	end
	if data and anyStars(data.storyAbyss) then
		return 4
	end
	if data and anyStars(data.storyNight) then
		return 3
	end
	if data and anyStars(data.storyHard) then
		return 2
	end
	return 1
end

local function storyTargetStage(data)
	local cap = storyCap()
	if farm.storyChapter > 0 and farm.storyStageSel > 0 then
		return math.min(cap, (farm.storyChapter - 1) * perChapter() + farm.storyStageSel)
	end
	local stars = {}
	if data and type(data.story) == "table" then
		for key, value in pairs(data.story) do
			local num = tonumber(key)
			if num then
				stars[num] = tonumber(value) or 0
			end
		end
	end
	if farm.storyPlan == "Three-Star" then
		for stage = 1, cap do
			if (stars[stage] or 0) < 3 then
				return stage
			end
		end
		return cap
	end
	if farm.storyPlan == "Repeat" then
		local highest = 1
		for stage = 1, cap do
			if (stars[stage] or 0) > 0 then
				highest = stage
			end
		end
		return highest
	end
	for stage = 1, cap do
		if (stars[stage] or 0) == 0 then
			return stage
		end
	end
	return cap
end

local function startStoryOnce()
	local data = getData()
	local stage = storyTargetStage(data)
	local diff = storyDiffResolved(data)
	local ok, result = invokeRemote("Story", "run", stage, diff)
	if ok then
		refreshFarmStatus("story run stage " .. stage .. " diff " .. diff
			.. " (" .. farm.storyPlan .. ")")
	else
		refreshFarmStatus("story run failed: " .. shortResult(result))
	end
	return ok
end

local function startElemOnce()
	local data = getData()
	local keys = data and tonumber(data.elemKeys) or 0
	if farm.elemUseKeys and keys <= 0 then
		setCardStatus("elem", "No elemental keys, waiting")
		refreshFarmStatus("elem rush waiting for keys")
		return false
	end
	local list = moduleKeyList("Shared.ElemRush", {})
	local key = farm.elemBoss or list[1]
	local ok, result
	if key then
		ok, result = invokeRemote("Elem", "start", key)
	else
		ok, result = invokeRemote("Elem", "start")
	end
	local good, note = responseState(ok, result)
	setCardStatus("elem", good and ("Started " .. tostring(key or "default"))
		or ("Rejected: " .. note))
	refreshFarmStatus("elem rush " .. (good and "started" or ("rejected: " .. note)))
	return good
end

local function startBossRushOnce()
	local list = moduleKeyList("Shared.BossRush", {})
	local boss = farm.rushBoss or list[1]
	local ok, result
	if boss then
		ok, result = invokeRemote("Rush", "start", boss)
	else
		ok, result = invokeRemote("Rush", "start")
	end
	local good, note = responseState(ok, result)
	if good then
		farm.rushStarts = farm.rushStarts + 1
		if farm.rushBankAfter > 0 and farm.rushStarts >= farm.rushBankAfter then
			invokeRemote("Rush", "leave")
			farm.rushStarts = 0
			setCardStatus("rush", "Banked after boss, left rush")
			refreshFarmStatus("boss rush banked and left")
			return good
		end
	end
	setCardStatus("rush", good and ("Started " .. tostring(boss or "default")
		.. ", " .. farm.rushStarts .. " starts") or ("Rejected: " .. note))
	refreshFarmStatus("boss rush " .. (good and "started" or ("rejected: " .. note)))
	return good
end

local function startWorldBossOnce()
	local okView, view = invokeRemote("WorldBoss", "view")
	if okView and type(view) == "table" then
		local state = string.lower(tostring(view.state or view.status or ""))
		if state == "defeated" or state == "gone" or state == "closed" or view.defeated == true then
			setCardStatus("bosses", "World Boss " .. (state ~= "" and state or "unavailable") .. ", waiting")
			refreshFarmStatus("world boss unavailable, waiting")
			return false
		end
	end
	local ok, result = invokeRemote("WorldBoss", "fight")
	local good, note = responseState(ok, result)
	setCardStatus("bosses", good and "World Boss fight joined" or ("World Boss rejected: " .. note))
	refreshFarmStatus("world boss " .. (good and "joined" or ("rejected: " .. note)))
	return good
end

local function startSecretOnce()
	local ok, result = invokeRemote("Secret", "fight")
	local good, note = responseState(ok, result)
	setCardStatus("bosses", good and "Secret Boss fight joined" or ("Secret Boss rejected: " .. note))
	refreshFarmStatus("secret boss " .. (good and "joined" or ("rejected: " .. note)))
	return good
end

local guildRejects = 0
local function startGuildOnce()
	local data = getData()
	if data and (data.guild == nil or data.guild == "" or data.guild == false) then
		setCardStatus("bosses", "Guild Boss: no guild readable")
		refreshFarmStatus("guild boss skipped, no guild")
		return false
	end
	local attempts = { { n = 1 }, { "boss", n = 1 }, { 1, n = 1 } }
	local lastNote = "rejected"
	for _, attempt in ipairs(attempts) do
		local ok, result
		if attempt[1] == nil then
			ok, result = invokeRemote("Guild", "start")
		else
			ok, result = invokeRemote("Guild", "start", attempt[1])
		end
		local good, note = responseState(ok, result)
		if good then
			guildRejects = 0
			setCardStatus("bosses", "Guild Boss fight started")
			refreshFarmStatus("guild boss started")
			return true
		end
		lastNote = note
		task.wait(1 + math.random())
	end
	guildRejects = guildRejects + 1
	setCardStatus("bosses", "Guild Boss rejected (" .. guildRejects
		.. "/3), start arg unverified: " .. lastNote)
	refreshFarmStatus("guild boss rejected, arg unverified")
	if guildRejects >= 3 then
		farm.guildBoss = false
		if farmUiRefs.guildToggle then
			farmUiRefs.guildToggle.set(false)
		end
		refreshFarmStatus("guild boss auto off after 3 rejections")
	end
	return false
end

local function startChapterOnce()
	if farm.runLimit > 0 and farm.chapterRuns >= farm.runLimit then
		farm.chapterRun = false
		if farmUiRefs.chapterToggle then
			farmUiRefs.chapterToggle.set(false)
		end
		setCardStatus("chapter", "Run limit reached, " .. farm.chapterRuns .. " runs")
		refreshFarmStatus("chapter speedrun limit reached")
		return false
	end
	local stage = (farm.runChapter - 1) * perChapter() + 1
	local ok, result = invokeRemote("Story", "run", stage, farm.runDiff)
	local good, note = responseState(ok, result)
	if good then
		farm.chapterRuns = farm.chapterRuns + 1
	end
	setCardStatus("chapter", good and ("Chapter " .. farm.runChapter
		.. " run " .. farm.chapterRuns) or ("Rejected: " .. note))
	refreshFarmStatus("chapter speedrun " .. (good and ("run " .. farm.chapterRuns)
		or ("rejected: " .. note)))
	return good
end

-- Generic mode loop: individual toggles run standalone, but yield to
-- the priority coordinator while it is enabled.
local function startModeLoop(flag, minWait, maxWait, action)
	if farmLoops[flag] then
		return
	end
	farmLoops[flag] = true
	task.spawn(function()
		while alive and farm[flag] do
			if not farm.priority and not resting() then
				pcall(action)
			end
			if not waitWhile(math.random(minWait, maxWait), flag) then
				break
			end
		end
		farmLoops[flag] = false
	end)
end

local priorityModes = {
	{ flag = "worldBoss", label = "World Boss", cooldown = 240, action = function() startWorldBossOnce() end },
	{ flag = "guildBoss", label = "Guild Boss", cooldown = 300, action = function() startGuildOnce() end },
	{ flag = "elemRush", label = "Elemental Rush", cooldown = 180, action = function() startElemOnce() end },
	{ flag = "bossRush", label = "Boss Rush", cooldown = 180, action = function() startBossRushOnce() end },
	{ flag = "raid", label = "Raid", cooldown = 120, action = function()
		local readable, inRaid = inRaidNow()
		if not inRaid then
			startRaidOnce()
		end
	end },
	{ flag = "arena", label = "Arena", cooldown = 600, action = function()
		setCardStatus("arena", "Arena closed, waiting")
	end },
	{ flag = "chapterRun", label = "Chapter Speedrun", cooldown = 150, action = function() startChapterOnce() end },
	{ flag = "storyPriority", label = "Story", cooldown = 150, action = function() startStoryOnce() end },
}
local priorityLast = {}

local function startPriorityLoop()
	if farmLoops.priority then
		return
	end
	farmLoops.priority = true
	task.spawn(function()
		while alive and farm.priority do
			if resting() then
				setCardStatus("priority", "Resting after losses")
			else
				local picked = nil
				for _, mode in ipairs(priorityModes) do
					local enabled = farm[mode.flag]
					if mode.flag == "storyPriority" then
						enabled = farm.storyMode ~= false
					end
					local last = priorityLast[mode.flag] or 0
					if enabled and os.clock() - last >= mode.cooldown then
						picked = mode
						break
					end
				end
				if picked then
					priorityLast[picked.flag] = os.clock()
					setCardStatus("priority", "Running " .. picked.label)
					refreshFarmStatus("priority: " .. picked.label)
					pcall(picked.action)
				else
					setCardStatus("priority", "Waiting for a ready mode")
				end
			end
			if not waitWhile(math.random(20, 40), "priority") then
				break
			end
		end
		farmLoops.priority = false
	end)
end

local function startSpecialsLoop()
	if farmLoops.specials then
		return
	end
	farmLoops.specials = true
	task.spawn(function()
		while alive and farm.specials do
			local data = getData()
			if data and type(data.team) == "table" then
				for _, heroId in ipairs(data.team) do
					if not alive or not farm.specials then
						break
					end
					fireEvent("Special", heroId)
					task.wait(0.6 + math.random() * 0.8)
				end
			end
			if not waitWhile(math.random(4, 8), "specials") then
				break
			end
		end
		farmLoops.specials = false
	end)
end

local function startGearAbilitiesLoop()
	if farmLoops.gearAbilities then
		return
	end
	farmLoops.gearAbilities = true
	task.spawn(function()
		while alive and farm.gearAbilities do
			local data = getData()
			local fired = 0
			for _, heroId in ipairs(teamHeroIds(data)) do
				local bySlot = wornGear(data, heroId)
				for slot = 1, 2 do
					local instanceId = bySlot[slot]
					if instanceId then
						fireEvent("GearAbility", instanceId, slot)
						fired = fired + 1
						task.wait(0.6 + math.random() * 0.8)
					end
				end
			end
			if fired == 0 then
				setCardStatus("battle", "Gear abilities: no equipped gear readable")
			end
			if not waitWhile(math.random(6, 12), "gearAbilities") then
				break
			end
		end
		farmLoops.gearAbilities = false
	end)
end

local function startWaveLoop()
	if farmLoops.waveFarm then
		return
	end
	farmLoops.waveFarm = true
	task.spawn(function()
		while alive and farm.waveFarm do
			fireSetting("opt", { "waveReset", farm.waveResetAfter })
			local data = getData()
			local wave = data and tonumber(data.wave) or nil
			setCardStatus("wave", "Wave " .. tostring(wave or "?")
				.. ", reset after " .. farm.waveResetAfter)
			if not waitWhile(math.random(20, 40), "waveFarm") then
				break
			end
		end
		farmLoops.waveFarm = false
	end)
end

local function startArenaLoop()
	if farmLoops.arena then
		return
	end
	farmLoops.arena = true
	task.spawn(function()
		while alive and farm.arena do
			local ok, result = invokeRemote("Arena", "view")
			local good, note = responseState(ok, result)
			if good then
				setCardStatus("arena", "Arena state readable: " .. note
					.. ". Auto fight waits for opponents.")
			else
				setCardStatus("arena", "Arena closed, waiting")
			end
			refreshFarmStatus("arena closed, waiting")
			if not waitWhile(math.random(180, 300), "arena") then
				break
			end
		end
		farmLoops.arena = false
	end)
end

local function revivePromptVisible()
	local found = false
	pcall(function()
		local gui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if not gui then
			return
		end
		for _, obj in ipairs(gui:GetDescendants()) do
			if obj:IsA("GuiObject") and obj.Visible
				and string.find(string.lower(obj.Name), "revive", 1, true) then
				found = true
				break
			end
		end
	end)
	return found
end

local function startRecoveryLoop()
	if farmLoops.recovery then
		return
	end
	farmLoops.recovery = true
	task.spawn(function()
		local wasVisible = false
		while alive and (farm.retryDefeat or farm.useRevive) do
			local visible = revivePromptVisible()
			if visible and not wasVisible then
				farm.losses = farm.losses + 1
				local data = getData()
				local tokens = data and tonumber(data.reviveTokens) or 0
				if farm.useRevive and tokens > farm.keepRevives then
					local ok, result = invokeRemote("Revive", "token")
					local good, note = responseState(ok, result)
					setCardStatus("recovery", good and "Revive token used, "
						.. (tokens - 1) .. " left" or ("Revive rejected: " .. note))
					refreshFarmStatus("recovery revive token")
				elseif farm.retryDefeat then
					local ok, result = invokeRemote("Revive", "again")
					local good, note = responseState(ok, result)
					setCardStatus("recovery", good and "Retrying after defeat"
						or ("Retry rejected: " .. note))
					refreshFarmStatus("recovery retry")
				end
				if farm.restAfterLosses > 0 and farm.losses >= farm.restAfterLosses then
					farm.restUntil = os.clock() + farm.restDuration
					farm.losses = 0
					setCardStatus("recovery", "Resting " .. farm.restDuration .. "s after losses")
					refreshFarmStatus("recovery resting")
				end
			elseif not visible then
				setCardStatus("recovery", "Watching for defeat prompt, losses "
					.. farm.losses)
			end
			wasVisible = visible
			task.wait(3 + math.random() * 3)
		end
		farmLoops.recovery = false
	end)
end

local function applyModeTeam()
	local data = getData()
	if farm.modeTeamSlot == 0 then
		setCardStatus("modeTeams", "Current team kept for " .. farm.modeTeamMode)
		refreshFarmStatus("mode team current")
		return
	end
	local team = nil
	if data and type(data.teams) == "table" then
		local saved = data.teams[farm.modeTeamSlot] or data.teams[tostring(farm.modeTeamSlot)]
		if type(saved) == "table" then
			if type(saved[1]) == "string" then
				team = saved
			elseif type(saved.team) == "table" then
				team = saved.team
			elseif type(saved.heroes) == "table" then
				team = saved.heroes
			end
		end
	end
	if not team or #team == 0 then
		setCardStatus("modeTeams", "Saved team " .. farm.modeTeamSlot
			.. " structure unreadable, not applied")
		refreshFarmStatus("mode team unreadable")
		return
	end
	local ok, err = fireEvent("SetTeam", team)
	setCardStatus("modeTeams", ok and ("Applied team " .. farm.modeTeamSlot
		.. " for " .. farm.modeTeamMode) or ("SetTeam failed: " .. tostring(err):sub(1, 50)))
	refreshFarmStatus("mode team applied")
end


-- Farm cards, two columns in the reference style. Left: Story, Raid,
-- Summon, Rewards. Right: Equip Best, Upgrades, Session. Master is in
-- the left column above. Every control keeps its original handler.
local battleToggle, raidToggle, claimToggle, hatchToggle, afkToggle
-- UI.storyModeButton declared in UI table
local function applyStoryMode(mode, fire)
	farm.storyMode = mode
	if UI.storyModeButton then
		local text = "Off"
		if mode == true then
			text = "Next"
		elseif mode == "repeat" then
			text = "Repeat"
		end
		UI.storyModeButton.Text = "   " .. text
	end
	if fire then
		local ok, err = fireSetting("storyAuto", mode)
		if not ok then
			refreshFarmStatus("storyAuto failed: " .. tostring(err):sub(1, 60))
			return
		end
	end
	refreshFarmStatus()
end

-- Story card.
UI.storyCard = card(farmLeft, UDim2.new(1, 0, 0, 504), UDim2.new(0, 0, 0, 0))
UI.storyCard.LayoutOrder = 3
cardHeader(UI.storyCard, "Story")
UI.cardStatus.story = statusBlock(UI.storyCard, 56)
UI.storyModeButton = field(UI.storyCard, "Auto Story", "Off", 112)
UI.storyPlanButton = field(UI.storyCard, "Plan", "Progress", 178)
UI.diffButton = field(UI.storyCard, "Difficulty", "Highest Unlocked", 244)
UI.storyChapterButton = field(UI.storyCard, "Chapter", "Auto", 310)
UI.storyStageButton = field(UI.storyCard, "Stage", "Auto", 376)
UI.startStoryButton = button(UI.storyCard, "Start Story",
	UDim2.new(1, -36, 0, 42), UDim2.new(0, 18, 0, 446))

bindDropdown(UI.storyModeButton,
	function() return { "Off", "Next", "Repeat" } end,
	function()
		return farm.storyMode == true and "Next"
			or farm.storyMode == "repeat" and "Repeat" or "Off"
	end,
	function(_, optionLabel)
		if optionLabel == "Next" then
			applyStoryMode(true, true)
		elseif optionLabel == "Repeat" then
			applyStoryMode("repeat", true)
		else
			applyStoryMode(false, true)
		end
	end)

bindDropdown(UI.storyPlanButton,
	function() return { "Progress", "Repeat", "Three-Star" } end,
	function() return farm.storyPlan end,
	function(_, optionLabel)
		farm.storyPlan = optionLabel
		if farm.storyPlan == "Repeat" and farm.storyMode == true then
			applyStoryMode("repeat", true)
		elseif farm.storyPlan ~= "Repeat" and farm.storyMode == "repeat" then
			applyStoryMode(true, true)
		end
		refreshFarmStatus("story plan " .. farm.storyPlan)
	end)

bindDropdown(UI.diffButton,
	function() return { "Highest Unlocked", "1", "2", "3", "4" } end,
	function() return farm.storyDiffMode end,
	function(_, optionLabel)
		farm.storyDiffMode = optionLabel
		farm.diff = tonumber(farm.storyDiffMode) or farm.diff
	end)

bindDropdown(UI.storyChapterButton,
	function()
		local options = { "Auto" }
		for chapter = 1, 13 do
			table.insert(options, tostring(chapter))
		end
		return options
	end,
	function()
		return farm.storyChapter == 0 and "Auto" or tostring(farm.storyChapter)
	end,
	function(_, optionLabel)
		farm.storyChapter = optionLabel == "Auto" and 0
			or (tonumber(optionLabel) or 0)
	end)

bindDropdown(UI.storyStageButton,
	function() return { "Auto", "1", "2", "3", "4", "5" } end,
	function()
		return farm.storyStageSel == 0 and "Auto" or tostring(farm.storyStageSel)
	end,
	function(_, optionLabel)
		farm.storyStageSel = optionLabel == "Auto" and 0
			or (tonumber(optionLabel) or 0)
	end)

connect(UI.startStoryButton.MouseButton1Click, function()
	task.spawn(startStoryOnce)
end)

-- Raid card.
UI.raidCard = card(farmLeft, UDim2.new(1, 0, 0, 344), UDim2.new(0, 0, 0, 0))
UI.raidCard.LayoutOrder = 4
cardHeader(UI.raidCard, "Raid")
UI.cardStatus.raid = statusBlock(UI.raidCard, 56)
toggleRowLabel(UI.raidCard, "Auto Raid", 112)
raidToggle = toggle(UI.raidCard, UDim2.new(1, -18, 0, 130), false,
	function(state)
		farm.raid = state
		if state then
			startRaidLoop()
		end
		local ok, err = fireSetting("raidAuto", state)
		if not ok then
			refreshFarmStatus("raidAuto failed: " .. tostring(err):sub(1, 60))
		else
			refreshFarmStatus()
		end
	end)
UI.raidBossButton = field(UI.raidCard, "Boss", "raid_gun", 156)
UI.raidDiffButton = field(UI.raidCard, "Difficulty", "NORMAL", 222)
farmUiRefs.raidBossButton = UI.raidBossButton
farmUiRefs.raidDiffButton = UI.raidDiffButton
UI.startRaidButton = button(UI.raidCard, "Start Raid",
	UDim2.new(1, -36, 0, 42), UDim2.new(0, 18, 0, 288))

connect(UI.startRaidButton.MouseButton1Click, function()
	task.spawn(function()
		startRaidOnce()
	end)
end)

bindDropdown(UI.raidBossButton,
	function() return raidBossList() end,
	function() return farm.raidBoss end,
	function(index, optionLabel)
		farm.raidBossIndex = index
		farm.raidBoss = optionLabel
	end)

local raidDiffNames = { "NORMAL", "NIGHTMARE", "ABYSS" }
bindDropdown(UI.raidDiffButton,
	function() return raidDiffNames end,
	function() return raidDiffNames[farm.raidDiff] end,
	function(index)
		farm.raidDiff = index
	end)

-- Summon card.
UI.summonCard = card(farmLeft, UDim2.new(1, 0, 0, 330), UDim2.new(0, 0, 0, 0))
UI.summonCard.LayoutOrder = 7
cardHeader(UI.summonCard, "Summon")
UI.cardStatus.summon = statusBlock(UI.summonCard, 56)
toggleRowLabel(UI.summonCard, "Auto Summon x50", 112)
UI.summonToggle = toggle(UI.summonCard, UDim2.new(1, -18, 0, 130), false,
	function(state)
		farm.summon = state
		if state then
			startSummonLoop()
		end
		refreshFarmStatus()
	end)
UI.bannerButton = field(UI.summonCard, "Banner", "Standard", 156)
UI.gemFloorButton = field(UI.summonCard, "Gem Reserve", "0", 222)
note(UI.summonCard, "Spends 5000 gems per x50 pull, skip animation on. Auto All never enables it.", 288, 34)

bindDropdown(UI.bannerButton,
	function()
		local options = {}
		for _, banner in ipairs(bannerList()) do
			table.insert(options, banner.name)
		end
		return options
	end,
	function()
		local list = bannerList()
		local current = list[farm.bannerIndex]
		return current and current.name or "Standard"
	end,
	function(index)
		farm.bannerIndex = index
	end)

bindDropdown(UI.gemFloorButton,
	function() return { "0", "5000", "20000", "50000" } end,
	function() return tostring(farm.gemFloor) end,
	function(_, optionLabel)
		farm.gemFloor = tonumber(optionLabel) or 0
	end)

-- Rewards card.
UI.rewardsCard = card(farmLeft, UDim2.new(1, 0, 0, 282), UDim2.new(0, 0, 0, 0))
UI.rewardsCard.LayoutOrder = 8
cardHeader(UI.rewardsCard, "Rewards")
UI.cardStatus.rewards = statusBlock(UI.rewardsCard, 56)
toggleRowLabel(UI.rewardsCard, "Auto Claim", 112)
claimToggle = toggle(UI.rewardsCard, UDim2.new(1, -18, 0, 130), false,
	function(state)
		farm.claim = state
		if state then
			startClaimLoop()
		end
		refreshFarmStatus()
	end)
toggleRowLabel(UI.rewardsCard, "Auto Hatch Eggs", 156)
hatchToggle = toggle(UI.rewardsCard, UDim2.new(1, -18, 0, 174), false,
	function(state)
		farm.hatch = state
		if state then
			startHatchLoop()
		end
		refreshFarmStatus()
	end)
UI.claimNowButton = button(UI.rewardsCard, "Claim Now",
	UDim2.new(1, -36, 0, 42), UDim2.new(0, 18, 0, 200))
note(UI.rewardsCard, "Auto Hatch consumes your pet and beast eggs.", 250, 18)

connect(UI.claimNowButton.MouseButton1Click, function()
	task.spawn(function()
		local done = claimAll()
		refreshFarmStatus("claimed " .. done .. " checks")
	end)
end)

-- Equip Best card.
UI.equipCard = card(farmRight, UDim2.new(1, 0, 0, 452), UDim2.new(0, 0, 0, 0))
UI.equipCard.LayoutOrder = 9
cardHeader(UI.equipCard, "Equip Best")
UI.cardStatus.equip = statusBlock(UI.equipCard, 56)
toggleRowLabel(UI.equipCard, "Auto Best Heroes", 112)
bestHeroToggle = toggle(UI.equipCard, UDim2.new(1, -18, 0, 130), false,
	function(state)
		farm.bestHeroes = state
		if state then
			startEquipLoop("bestHeroes", function() equipBestHeroes() end)
		end
		refreshFarmStatus()
	end)
toggleRowLabel(UI.equipCard, "Auto Best Pet", 156)
bestPetToggle = toggle(UI.equipCard, UDim2.new(1, -18, 0, 174), false,
	function(state)
		farm.bestPet = state
		if state then
			startEquipLoop("bestPet", equipBestPet)
		end
		refreshFarmStatus()
	end)
toggleRowLabel(UI.equipCard, "Auto Best Gear", 200)
bestGearToggle = toggle(UI.equipCard, UDim2.new(1, -18, 0, 218), false,
	function(state)
		farm.bestGear = state
		if state then
			gearRejected = {}
			startEquipLoop("bestGear", equipBestGear)
		end
		refreshFarmStatus()
	end)
UI.equipHeroesButton = button(UI.equipCard, "Equip Best Heroes Now",
	UDim2.new(1, -36, 0, 42), UDim2.new(0, 18, 0, 246))
UI.equipPetButton = button(UI.equipCard, "Equip Best Pet Now",
	UDim2.new(1, -36, 0, 42), UDim2.new(0, 18, 0, 298))
UI.equipGearButton = button(UI.equipCard, "Equip Best Gear Now",
	UDim2.new(1, -36, 0, 42), UDim2.new(0, 18, 0, 350))
note(UI.equipCard, "Equip-best joins Auto All. Best gear puts the 2 best bag pieces on each team hero.", 402, 42)

connect(UI.equipHeroesButton.MouseButton1Click, function()
	task.spawn(equipBestHeroes)
end)
connect(UI.equipPetButton.MouseButton1Click, function()
	task.spawn(function()
		equipBestPet(true)
	end)
end)
connect(UI.equipGearButton.MouseButton1Click, function()
	task.spawn(function()
		gearRejected = {}
		equipBestGear(true)
	end)
end)

-- Upgrades card.
UI.upgradesCard = card(farmRight, UDim2.new(1, 0, 0, 306), UDim2.new(0, 0, 0, 0))
UI.upgradesCard.LayoutOrder = 10
cardHeader(UI.upgradesCard, "Upgrades")
UI.cardStatus.upgrades = statusBlock(UI.upgradesCard, 56)
toggleRowLabel(UI.upgradesCard, "Auto Level 80 Heroes", 112)
level80Toggle = toggle(UI.upgradesCard, UDim2.new(1, -18, 0, 130), false,
	function(state)
		farm.level80 = state
		if state then
			setUpgradeStatus("level 80 auto on, checking team")
			startLevel80Loop()
		else
			setUpgradeStatus("level 80 auto off")
		end
	end)
toggleRowLabel(UI.upgradesCard, "Auto Dupe +5", 156)
dupe5Toggle = toggle(UI.upgradesCard, UDim2.new(1, -18, 0, 174), false,
	function(state)
		farm.dupe5 = state
		if state then
			setUpgradeStatus("dupe +5 auto on, checking team")
			startDupe5Loop()
		else
			setUpgradeStatus("dupe +5 auto off")
		end
	end)
toggleRowLabel(UI.upgradesCard, "Auto Gear +5", 200)
gear5Toggle = toggle(UI.upgradesCard, UDim2.new(1, -18, 0, 218), false,
	function(state)
		farm.gear5 = state
		if state then
			setUpgradeStatus("gear +5 auto on, checking equipped gear")
			startGear5Loop()
		else
			setUpgradeStatus("gear +5 auto off")
		end
	end)
note(UI.upgradesCard, "Level 80 awakens heroes at 60, then levels to 80. Consumes scrolls, duplicates, or gear materials. Manual-only, never enabled by Auto All.", 246, 42)

-- Session card.
UI.sessionCard = card(farmRight, UDim2.new(1, 0, 0, 218), UDim2.new(0, 0, 0, 0))
UI.sessionCard.LayoutOrder = 11
cardHeader(UI.sessionCard, "Session")
UI.cardStatus.session = statusBlock(UI.sessionCard, 56)
toggleRowLabel(UI.sessionCard, "Auto Battle", 112)
battleToggle = toggle(UI.sessionCard, UDim2.new(1, -18, 0, 130), false,
	function(state)
		farm.battle = state
		local ok, err = fireSetting("auto", state)
		if not ok then
			refreshFarmStatus("auto failed: " .. tostring(err):sub(1, 60))
		else
			refreshFarmStatus()
		end
	end)
toggleRowLabel(UI.sessionCard, "Anti AFK", 156)
afkToggle = toggle(UI.sessionCard, UDim2.new(1, -18, 0, 174), false,
	function(state)
		farm.afk = state
		if state then
			startAfkLoop()
		end
		refreshFarmStatus()
	end)


-- Soraness-style mode cards.
local function cycleField(parent, caption, values, y, onPick)
	local index = 1
	local btn = field(parent, caption, values[1], y)
	bindDropdown(btn,
		function() return values end,
		function() return values[index] end,
		function(pickedIndex, optionLabel)
			index = pickedIndex
			if onPick then
				onPick(optionLabel, pickedIndex)
			end
		end)
	return btn
end

UI.priorityCard = card(farmLeft, UDim2.new(1, 0, 0, 226), UDim2.new(0, 0, 0, 0))
UI.priorityCard.LayoutOrder = 2
cardHeader(UI.priorityCard, "Mode Priority")
UI.cardStatus.priority = statusBlock(UI.priorityCard, 56)
toggleRowLabel(UI.priorityCard, "First Ready Mode Wins", 112)
UI.priorityToggle = toggle(UI.priorityCard, UDim2.new(1, -18, 0, 130), false,
	function(state)
		farm.priority = state
		if state then
			startPriorityLoop()
		end
		refreshFarmStatus()
	end)
note(UI.priorityCard, "Order: World Boss, Guild Boss, Elemental Rush, Boss Rush, Raid, Arena, Chapter Speedrun, Story. Enabled modes run one at a time in this order.", 156, 58)

UI.elemCard = card(farmLeft, UDim2.new(1, 0, 0, 282), UDim2.new(0, 0, 0, 0))
UI.elemCard.LayoutOrder = 5
cardHeader(UI.elemCard, "Elemental Rush")
UI.cardStatus.elem = statusBlock(UI.elemCard, 56)
toggleRowLabel(UI.elemCard, "Auto Elemental Rush", 112)
UI.elemToggle = toggle(UI.elemCard, UDim2.new(1, -18, 0, 130), false,
	function(state)
		farm.elemRush = state
		if state then
			startModeLoop("elemRush", 90, 180, startElemOnce)
		end
		refreshFarmStatus()
	end)
UI.elemBossButton = field(UI.elemCard, "Boss", "None", 156)
bindDropdown(UI.elemBossButton,
	function() return moduleKeyList("Shared.ElemRush", { "None" }) end,
	function() return farm.elemBoss or "None" end,
	function(index, optionLabel)
		farm.elemBossIndex = index
		farm.elemBoss = optionLabel ~= "None" and optionLabel or nil
	end)
toggleRowLabel(UI.elemCard, "Use Elemental Keys", 226)
UI.elemKeysToggle = toggle(UI.elemCard, UDim2.new(1, -18, 0, 244), false,
	function(state)
		farm.elemUseKeys = state
		refreshFarmStatus()
	end)

UI.rushCard = card(farmLeft, UDim2.new(1, 0, 0, 292), UDim2.new(0, 0, 0, 0))
UI.rushCard.LayoutOrder = 6
cardHeader(UI.rushCard, "Boss Rush")
UI.cardStatus.rush = statusBlock(UI.rushCard, 56)
toggleRowLabel(UI.rushCard, "Auto Boss Rush", 112)
UI.rushToggle = toggle(UI.rushCard, UDim2.new(1, -18, 0, 130), false,
	function(state)
		farm.bossRush = state
		fireSetting("opt", { "rushAuto", state })
		if state then
			startModeLoop("bossRush", 90, 180, startBossRushOnce)
		end
		refreshFarmStatus()
	end)
UI.rushBossButton = field(UI.rushCard, "Boss", "None", 156)
bindDropdown(UI.rushBossButton,
	function() return moduleKeyList("Shared.BossRush", { "None" }) end,
	function() return farm.rushBoss or "None" end,
	function(index, optionLabel)
		farm.rushBossIndex = index
		farm.rushBoss = optionLabel ~= "None" and optionLabel or nil
	end)
cycleField(UI.rushCard, "Bank After Boss (0 = never)", { "0", "1", "3", "5" }, 222,
	function(value)
		farm.rushBankAfter = tonumber(value) or 0
		farm.rushStarts = 0
	end)

UI.bossesCard = card(farmRight, UDim2.new(1, 0, 0, 252), UDim2.new(0, 0, 0, 0))
UI.bossesCard.LayoutOrder = 1
cardHeader(UI.bossesCard, "Scheduled and Secret Bosses")
UI.cardStatus.bosses = statusBlock(UI.bossesCard, 56)
toggleRowLabel(UI.bossesCard, "Auto World Boss", 112)
UI.worldBossToggle = toggle(UI.bossesCard, UDim2.new(1, -18, 0, 130), false,
	function(state)
		farm.worldBoss = state
		if state then
			startModeLoop("worldBoss", 60, 180, startWorldBossOnce)
		end
		refreshFarmStatus()
	end)
toggleRowLabel(UI.bossesCard, "Auto Guild Boss", 156)
UI.guildToggle = toggle(UI.bossesCard, UDim2.new(1, -18, 0, 174), false,
	function(state)
		farm.guildBoss = state
		guildRejects = 0
		if state then
			startModeLoop("guildBoss", 60, 180, startGuildOnce)
		end
		refreshFarmStatus()
	end)
farmUiRefs.guildToggle = UI.guildToggle
toggleRowLabel(UI.bossesCard, "Auto Secret Boss", 200)
UI.secretToggle = toggle(UI.bossesCard, UDim2.new(1, -18, 0, 218), false,
	function(state)
		farm.secretBoss = state
		if state then
			startModeLoop("secretBoss", 60, 180, startSecretOnce)
		end
		refreshFarmStatus()
	end)

UI.battleCard = card(farmRight, UDim2.new(1, 0, 0, 270), UDim2.new(0, 0, 0, 0))
UI.battleCard.LayoutOrder = 2
cardHeader(UI.battleCard, "Battle Controls")
UI.cardStatus.battle = statusBlock(UI.battleCard, 56)
toggleRowLabel(UI.battleCard, "Auto Specials", 112)
UI.specialsToggle = toggle(UI.battleCard, UDim2.new(1, -18, 0, 130), false,
	function(state)
		farm.specials = state
		if state then
			startSpecialsLoop()
		end
		refreshFarmStatus()
	end)
toggleRowLabel(UI.battleCard, "Auto Gear Abilities", 156)
UI.gearAbilitiesToggle = toggle(UI.battleCard, UDim2.new(1, -18, 0, 174), false,
	function(state)
		farm.gearAbilities = state
		if state then
			startGearAbilitiesLoop()
		end
		refreshFarmStatus()
	end)
cycleField(UI.battleCard, "Battle Speed", { "Game Setting", "1", "2", "3" }, 200,
	function(value)
		farm.battleSpeed = value
		if value ~= "Game Setting" then
			local ok, err = fireSetting("speed", tonumber(value))
			if not ok then
				refreshFarmStatus("battle speed failed: " .. tostring(err):sub(1, 50))
			else
				refreshFarmStatus("battle speed " .. value)
			end
		end
	end)

UI.chapterCard = card(farmRight, UDim2.new(1, 0, 0, 358), UDim2.new(0, 0, 0, 0))
UI.chapterCard.LayoutOrder = 3
cardHeader(UI.chapterCard, "Chapter Speedruns")
UI.cardStatus.chapter = statusBlock(UI.chapterCard, 56)
toggleRowLabel(UI.chapterCard, "Auto Chapter Speedruns", 112)
UI.chapterToggle = toggle(UI.chapterCard, UDim2.new(1, -18, 0, 130), false,
	function(state)
		farm.chapterRun = state
		if state then
			farm.chapterRuns = 0
			startModeLoop("chapterRun", 60, 120, startChapterOnce)
		end
		refreshFarmStatus()
	end)
farmUiRefs.chapterToggle = UI.chapterToggle
cycleField(UI.chapterCard, "Run Chapter",
	{ "1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12", "13" }, 156,
	function(value)
		farm.runChapter = tonumber(value) or 1
	end)
cycleField(UI.chapterCard, "Run Difficulty", { "1", "2", "3", "4" }, 222,
	function(value)
		farm.runDiff = tonumber(value) or 1
	end)
cycleField(UI.chapterCard, "Run Limit (0 = endless)", { "0", "5", "10", "20" }, 288,
	function(value)
		farm.runLimit = tonumber(value) or 0
	end)

UI.waveCard = card(farmRight, UDim2.new(1, 0, 0, 226), UDim2.new(0, 0, 0, 0))
UI.waveCard.LayoutOrder = 4
cardHeader(UI.waveCard, "Wave Farming")
UI.cardStatus.wave = statusBlock(UI.waveCard, 56)
toggleRowLabel(UI.waveCard, "Wave Reset Farm", 112)
UI.waveToggle = toggle(UI.waveCard, UDim2.new(1, -18, 0, 130), false,
	function(state)
		farm.waveFarm = state
		if state then
			startWaveLoop()
		else
			fireSetting("opt", { "waveReset", 0 })
		end
		refreshFarmStatus()
	end)
cycleField(UI.waveCard, "Reset After Wave", { "50", "10", "25", "100" }, 156,
	function(value)
		farm.waveResetAfter = tonumber(value) or 50
	end)

UI.arenaCard = card(farmRight, UDim2.new(1, 0, 0, 336), UDim2.new(0, 0, 0, 0))
UI.arenaCard.LayoutOrder = 5
cardHeader(UI.arenaCard, "Arena")
UI.cardStatus.arena = statusBlock(UI.arenaCard, 56)
toggleRowLabel(UI.arenaCard, "Auto Arena", 112)
UI.arenaToggle = toggle(UI.arenaCard, UDim2.new(1, -18, 0, 130), false,
	function(state)
		farm.arena = state
		if state then
			startArenaLoop()
		end
		refreshFarmStatus()
	end)
cycleField(UI.arenaCard, "Opponent Power (%)", { "100", "50", "75", "125", "150" }, 156,
	function(value)
		farm.arenaPower = tonumber(value) or 100
	end)
cycleField(UI.arenaCard, "Session Fight Limit", { "20", "5", "10", "50" }, 222,
	function(value)
		farm.arenaLimit = tonumber(value) or 20
	end)
note(UI.arenaCard, "Arena is currently closed by the game. This automation waits and rechecks every few minutes.", 288, 36)

UI.recoveryCard = card(farmRight, UDim2.new(1, 0, 0, 402), UDim2.new(0, 0, 0, 0))
UI.recoveryCard.LayoutOrder = 6
cardHeader(UI.recoveryCard, "Recovery")
UI.cardStatus.recovery = statusBlock(UI.recoveryCard, 56)
toggleRowLabel(UI.recoveryCard, "Auto Retry On Defeat", 112)
UI.retryToggle = toggle(UI.recoveryCard, UDim2.new(1, -18, 0, 130), false,
	function(state)
		farm.retryDefeat = state
		if state then
			startRecoveryLoop()
		end
		refreshFarmStatus()
	end)
toggleRowLabel(UI.recoveryCard, "Use Revive Tokens", 156)
UI.reviveToggle = toggle(UI.recoveryCard, UDim2.new(1, -18, 0, 174), false,
	function(state)
		farm.useRevive = state
		if state then
			startRecoveryLoop()
		end
		refreshFarmStatus()
	end)
cycleField(UI.recoveryCard, "Keep Revives", { "0", "5", "10" }, 200,
	function(value)
		farm.keepRevives = tonumber(value) or 0
	end)
cycleField(UI.recoveryCard, "Rest After Losses (0 = off)", { "3", "0", "5" }, 266,
	function(value)
		farm.restAfterLosses = tonumber(value) or 0
	end)
cycleField(UI.recoveryCard, "Rest Duration (seconds)", { "60", "30", "120" }, 332,
	function(value)
		farm.restDuration = tonumber(value) or 60
	end)

UI.modeTeamsCard = card(farmRight, UDim2.new(1, 0, 0, 304), UDim2.new(0, 0, 0, 0))
UI.modeTeamsCard.LayoutOrder = 7
cardHeader(UI.modeTeamsCard, "Mode Teams")
UI.cardStatus.modeTeams = statusBlock(UI.modeTeamsCard, 56)
cycleField(UI.modeTeamsCard, "Mode",
	{ "Story", "Raid", "Boss Rush", "Elemental Rush", "World Boss", "Arena" }, 112,
	function(value)
		farm.modeTeamMode = value
	end)
cycleField(UI.modeTeamsCard, "Saved Team", { "Current", "1", "2", "3", "4" }, 178,
	function(value)
		farm.modeTeamSlot = value == "Current" and 0 or (tonumber(value) or 0)
	end)
UI.applyTeamButton = button(UI.modeTeamsCard, "Apply Team",
	UDim2.new(1, -36, 0, 42), UDim2.new(0, 18, 0, 248))
connect(UI.applyTeamButton.MouseButton1Click, function()
	task.spawn(applyModeTeam)
end)

UI.rotationCard = card(farmRight, UDim2.new(1, 0, 0, 248), UDim2.new(0, 0, 0, 0))
UI.rotationCard.LayoutOrder = 8
cardHeader(UI.rotationCard, "Raid Rotation")
UI.cardStatus.rotation = statusBlock(UI.rotationCard, 56)
toggleRowLabel(UI.rotationCard, "Rotate Selected Raid Bosses", 112)
UI.rotateToggle = toggle(UI.rotationCard, UDim2.new(1, -18, 0, 130), false,
	function(state)
		farm.raidRotate = state
		refreshFarmStatus()
	end)
toggleRowLabel(UI.rotationCard, "Choose Difficulty by Team Power", 156)
UI.powerDiffToggle = toggle(UI.rotationCard, UDim2.new(1, -18, 0, 174), false,
	function(state)
		farm.raidPowerDiff = state
		refreshFarmStatus()
	end)
note(UI.rotationCard, "Rotation cycles the Raid boss each start. Power difficulty picks NORMAL, NIGHTMARE, or ABYSS from team power.", 200, 40)


UI.autoAllToggle = toggle(UI.farmCard, UDim2.new(1, -18, 0, 134), false,
	function(state)
		farm.battle = state
		battleToggle.set(state)
		fireSetting("auto", state)
		applyStoryMode(state and true or false, true)
		farm.raid = state
		raidToggle.set(state)
		if state then
			startRaidLoop()
		end
		fireSetting("raidAuto", state)
		farm.claim = state
		claimToggle.set(state)
		if state then
			startClaimLoop()
		end
		farm.hatch = state
		hatchToggle.set(state)
		if state then
			startHatchLoop()
		end
		farm.afk = state
		afkToggle.set(state)
		if state then
			startAfkLoop()
		end
		farm.bestHeroes = state
		if bestHeroToggle then bestHeroToggle.set(state) end
		if state then startEquipLoop("bestHeroes", function() equipBestHeroes() end) end
		farm.bestPet = state
		if bestPetToggle then bestPetToggle.set(state) end
		if state then startEquipLoop("bestPet", equipBestPet) end
		farm.bestGear = state
		if bestGearToggle then bestGearToggle.set(state) end
		if state then startEquipLoop("bestGear", equipBestGear) end
		refreshFarmStatus(state and "Auto All on" or "Auto All off")
	end)

connect(UI.farmStopButton.MouseButton1Click, function()
	UI.autoAllToggle.set(false)
	farm.battle = false
	battleToggle.set(false)
	fireSetting("auto", false)
	applyStoryMode(false, true)
	farm.raid = false
	raidToggle.set(false)
	fireSetting("raidAuto", false)
	farm.claim = false
	claimToggle.set(false)
	farm.hatch = false
	hatchToggle.set(false)
	farm.afk = false
	afkToggle.set(false)
	farm.summon = false
	if UI.summonToggle then UI.summonToggle.set(false) end
	farm.bestHeroes = false
	if bestHeroToggle then bestHeroToggle.set(false) end
	farm.bestPet = false
	if bestPetToggle then bestPetToggle.set(false) end
	farm.bestGear = false
	if bestGearToggle then bestGearToggle.set(false) end
	farm.level80 = false
	if level80Toggle then level80Toggle.set(false) end
	farm.dupe5 = false
	if dupe5Toggle then dupe5Toggle.set(false) end
	farm.gear5 = false
	if gear5Toggle then gear5Toggle.set(false) end
	farm.priority = false
	UI.priorityToggle.set(false)
	farm.elemRush = false
	UI.elemToggle.set(false)
	farm.elemUseKeys = false
	UI.elemKeysToggle.set(false)
	farm.bossRush = false
	UI.rushToggle.set(false)
	fireSetting("opt", { "rushAuto", false })
	farm.worldBoss = false
	UI.worldBossToggle.set(false)
	farm.guildBoss = false
	UI.guildToggle.set(false)
	farm.secretBoss = false
	UI.secretToggle.set(false)
	farm.specials = false
	UI.specialsToggle.set(false)
	farm.gearAbilities = false
	UI.gearAbilitiesToggle.set(false)
	farm.chapterRun = false
	UI.chapterToggle.set(false)
	farm.waveFarm = false
	UI.waveToggle.set(false)
	fireSetting("opt", { "waveReset", 0 })
	farm.arena = false
	UI.arenaToggle.set(false)
	farm.retryDefeat = false
	UI.retryToggle.set(false)
	farm.useRevive = false
	UI.reviveToggle.set(false)
	farm.raidRotate = false
	UI.rotateToggle.set(false)
	farm.raidPowerDiff = false
	UI.powerDiffToggle.set(false)
	farm.restUntil = 0
	equipDetail = ""
	upgradeDetail = ""
	closeDropdown()
	refreshFarmStatus("Stop All")
end)


-- Reflect the game's current auto states on load, without firing.
task.spawn(function()
	local data = getData()
	if not data then
		return
	end
	if data.auto == true then
		farm.battle = true
		battleToggle.set(true)
	end
	if data.storyAuto == true or data.storyAuto == "repeat" then
		applyStoryMode(data.storyAuto, false)
	end
	if data.raidAuto == true then
		farm.raid = true
		raidToggle.set(true)
		startRaidLoop()
	end
	refreshFarmStatus()
end)

-- Live meters: session timer, FPS, ping.
local sessionStart = os.clock()
local frameCount = 0
local fpsTimer = 0
connect(RunService.RenderStepped, function(delta)
	frameCount = frameCount + 1
	fpsTimer = fpsTimer + delta
	if fpsTimer >= 1 then
		local fps = math.floor(frameCount / fpsTimer + 0.5)
		fpsValue.Text = tostring(fps) .. " fps"
		fpsFill.Size = UDim2.new(math.clamp(fps / 60, 0, 1), 0, 1, 0)
		frameCount = 0
		fpsTimer = 0
		local ping = nil
		pcall(function()
			ping = Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
		end)
		if ping then
			ping = math.floor(ping + 0.5)
			pingValue.Text = tostring(ping) .. " ms"
			pingFill.Size = UDim2.new(math.clamp(1 - ping / 300, 0, 1), 0, 1, 0)
			pingFill.BackgroundColor3 = ping < 100 and C.green or C.accent
		end
		local elapsed = math.floor(os.clock() - sessionStart)
		UI.sessionLabel.Text = string.format("%dm %02ds",
			math.floor(elapsed / 60), elapsed % 60)
	end
end)

-- Periodic data refresh while the GUI is alive.
task.spawn(function()
	while alive do
		refreshHome()
		if activeTab == "Stock" and window.Visible then
			refreshStock()
		end
		task.wait(5)
	end
end)

showTab("Home")
task.spawn(refreshHome)
notify("Barely Stock", "GUI loaded. Open the Monitor tab to start syncing.")
print("[BarelyStock] GUI loaded for " .. LocalPlayer.Name)
