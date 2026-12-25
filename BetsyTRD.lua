-- MAVERICK STANDALONE CLIENT VERSION
-- Intended for use in your own Roblox experience. Client-only effects do not grant server permissions or replicate authoritative changes.
-- One standalone client-side file. Server-only voting/admin permissions are intentionally excluded.
if game:GetService("RunService"):IsClient() then
	local Players = game:GetService("Players")
	local TweenService = game:GetService("TweenService")
	local AvatarEditorService = game:GetService("AvatarEditorService")
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")

	local PINK, LILAC = Color3.fromRGB(255, 143, 186), Color3.fromRGB(184, 160, 255)
	local CREAM, CARD = Color3.fromRGB(255, 247, 251), Color3.fromRGB(255, 232, 243)
	local INK, WHITE = Color3.fromRGB(92, 62, 100), Color3.new(1, 1, 1)
	local CATEGORIES = { -- label, catalog type, accessory type
		{"Hats", "Hat", "Hat"}, {"Hair", "HairAccessory", "Hair"},
		{"Face", "FaceAccessory", "Face"}, {"Neck", "NeckAccessory", "Neck"},
		{"Shoulder", "ShoulderAccessory", "Shoulder"}, {"Front", "FrontAccessory", "Front"},
		{"Back", "BackAccessory", "Back"}, {"Waist", "WaistAccessory", "Waist"},
		{"Shirts", "Shirt"}, {"Pants", "Pants"},
	}
	local SKIN_PROPS = {"HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor"}
	local SKINS = {
		"FFE0C4", "F5C9A3", "EAB38A", "D99A6C", "C68642", "A86B3C",
		"8D5524", "6B3F22", "4A2C17", "FFC8DD", "CDB4DB", "BDE0FE",
	}

	---------------- appearance (local only)
	local original -- {desc, items, colors} for the current character
	local look -- customised HumanoidDescription, nil = original
	local busy = false
	local searchCache = {}

	local function humanoidOf()
		local character = player.Character
		return character and character:FindFirstChildOfClass("Humanoid"), character
	end

	local function isClothing(object)
		return object:IsA("Accessory") or object:IsA("Shirt") or object:IsA("Pants")
	end

	local function capture()
		local humanoid, character = humanoidOf()
		if not humanoid then return false end
		if original and original.character == character then return true end
		local ok, desc = pcall(function()
			local applied = humanoid:FindFirstChildOfClass("HumanoidDescription")
			return applied and applied:Clone() or Players:GetHumanoidDescriptionFromUserId(math.max(player.UserId, 1))
		end)
		if not ok then warn(desc) return false end
		original = {character = character, desc = desc, items = {}, colors = {}}
		for _, child in character:GetChildren() do
			if isClothing(child) then table.insert(original.items, child) end
			if child:IsA("BasePart") then original.colors[child] = child.Color end
		end
		return true
	end

	-- client-side AddAccessory does not weld, so weld by matching attachments
	local function weld(accessory, character)
		local handle = accessory:FindFirstChild("Handle")
		if not handle then return end
		for _, child in handle:GetChildren() do
			if child:IsA("Weld") then child:Destroy() end
		end
		local mine = handle:FindFirstChildOfClass("Attachment")
		local target, part = nil, character:FindFirstChild("Head")
		for _, found in character:GetDescendants() do
			if mine and found:IsA("Attachment") and found.Name == mine.Name and found.Parent.Parent == character then
				target, part = found, found.Parent
				break
			end
		end
		if not part then return end
		handle.Anchored, handle.CanCollide, handle.Massless = false, false, true
		local joint = Instance.new("Weld")
		joint.Name = "AccessoryWeld"
		joint.Part0, joint.Part1 = part, handle
		joint.C0 = target and target.CFrame or CFrame.new(0, part.Size.Y / 2, 0)
		joint.C1 = mine and mine.CFrame or CFrame.identity
		handle.CFrame = part.CFrame * joint.C0 * joint.C1:Inverse()
		joint.Parent = handle
	end

	local function clearClothing(character)
		for _, child in character:GetChildren() do
			if isClothing(child) then
				if table.find(original.items, child) then child.Parent = nil else child:Destroy() end
			end
		end
	end

	local function buildModel(desc)
		local humanoid = humanoidOf()
		return Players:CreateHumanoidModelFromDescription(desc, humanoid.RigType)
	end

	local function apply(desc)
		if busy or not capture() then return false end
		busy = true
		local ok, err = pcall(function()
			local model = buildModel(desc)
			local humanoid, character = humanoidOf()
			if character ~= original.character then
				model:Destroy()
				error("character changed")
			end
			clearClothing(character)
			for _, child in model:GetChildren() do
				if isClothing(child) then
					child.Parent = character
					if child:IsA("Accessory") then weld(child, character) end
				end
			end
			local colors = character:FindFirstChildOfClass("BodyColors")
			local source = model:FindFirstChildOfClass("BodyColors")
			for _, child in character:GetChildren() do
				local match = model:FindFirstChild(child.Name)
				if child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" and match then
					child.Color = match.Color
				end
			end
			if colors and source then
				for _, prop in SKIN_PROPS do colors[prop .. "3"] = source[prop .. "3"] end
			end
			model:Destroy()
		end)
		busy = false
		if ok then look = desc:Clone() else warn("Avatar change failed: " .. tostring(err)) end
		return ok
	end

	local function restoreAll()
		if busy or not capture() then return false end
		local character = original.character
		clearClothing(character)
		for _, item in original.items do
			item.Parent = character
			if item:IsA("Accessory") then weld(item, character) end
		end
		for part, color in original.colors do part.Color = color end
		local colors = character:FindFirstChildOfClass("BodyColors")
		if colors then
			for _, prop in SKIN_PROPS do colors[prop .. "3"] = original.desc[prop] end
		end
		look = nil
		return true
	end

	local function current()
		if not capture() then return nil end
		return (look or original.desc):Clone()
	end

	---------------- interface
	local function tween(object, props, seconds, style)
		TweenService:Create(object, TweenInfo.new(seconds or 0.2, style or Enum.EasingStyle.Quint), props):Play()
	end
	local function make(class, props, parent)
		local object = Instance.new(class)
		for key, value in props do object[key] = value end
		object.Parent = parent
		return object
	end
	local function round(object, radius)
		make("UICorner", {CornerRadius = UDim.new(0, radius or 12)}, object)
	end
	local function text(parent, value, props)
		local label = make("TextLabel", {BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextColor3 = INK, TextSize = 14, TextWrapped = true, Text = value}, parent)
		for key, v in props or {} do label[key] = v end
		return label
	end
	local function button(parent, value, onClick, props)
		local b = make("TextButton", {BackgroundColor3 = CARD, TextColor3 = INK, Font = Enum.Font.FredokaOne, TextSize = 14, Text = value, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 38)}, parent)
		for key, v in props or {} do b[key] = v end
		round(b)
		local scale = make("UIScale", {}, b)
		b.MouseEnter:Connect(function() tween(scale, {Scale = 1.04}, 0.12) end)
		b.MouseLeave:Connect(function() tween(scale, {Scale = 1}, 0.12) end)
		b.Activated:Connect(function()
			scale.Scale = 0.94
			tween(scale, {Scale = 1}, 0.25, Enum.EasingStyle.Back)
			onClick(b)
		end)
		return b
	end
	local function scroller(parent, props)
		local frame = make("ScrollingFrame", {BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = PINK, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y}, parent)
		for key, v in props do frame[key] = v end
		return frame
	end

	-- Build a self-contained client GUI; no server-created AdminUI is required.
	local gui = make("ScreenGui", {Name = "MaverickStandalone", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, playerGui)
	local window = make("Frame", {Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.704, 0, 0.576, 0), BackgroundColor3 = CREAM, BorderSizePixel = 0}, gui)
	local sizeLimit = make("UISizeConstraint", {MinSize = Vector2.new(290, 230), MaxSize = Vector2.new(416, 304)}, window)
	window.ClipsDescendants = true
	round(window, 16)
	local heading = text(window, "MAVERICK", {Position = UDim2.fromOffset(12, 3), Size = UDim2.new(1, -58, 0, 30), TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left})
	local minimizeButton = make("TextButton", {Name = "MinimizeButton", Position = UDim2.new(1, -38, 0, 4), Size = UDim2.fromOffset(30, 26), BackgroundColor3 = CARD, TextColor3 = INK, Text = "−", Font = Enum.Font.FredokaOne, TextSize = 20, BorderSizePixel = 0, AutoButtonColor = true}, window)
	round(minimizeButton, 8)
	local minimized = false
	local expandedSize = window.Size
	local savedPageVisibility = {move = true, tools = false, avatar = false}
	local tabBar = make("Frame", {Name = "TabBar", Position = UDim2.fromOffset(8, 36), Size = UDim2.new(1, -16, 0, 36), BackgroundTransparency = 1}, window)
	local holder = make("Frame", {Name = "Holder", Position = UDim2.fromOffset(8, 78), Size = UDim2.new(1, -16, 1, -86), BackgroundColor3 = CREAM, BorderSizePixel = 0}, window)
	round(holder, 12)
	local movePage = make("Frame", {Name = "MovePage", Position = holder.Position, Size = holder.Size, BackgroundColor3 = CREAM, BorderSizePixel = 0, Visible = true, ZIndex = 4}, window)
	local toolsPage = make("Frame", {Name = "ToolsPage", Position = holder.Position, Size = holder.Size, BackgroundColor3 = CREAM, BorderSizePixel = 0, Visible = false, ZIndex = 4}, window)
	round(movePage, 12)
	round(toolsPage, 12)
	local moveList = scroller(movePage, {Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 1, -20)})
	local toolsList = scroller(toolsPage, {Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 1, -20)})
	make("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, moveList)
	make("UIPadding", {PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6)}, moveList)
	make("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, toolsList)
	make("UIPadding", {PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6)}, toolsList)
	local page = make("TextButton", {Name = "AvatarPage", Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = CREAM, Position = holder.Position, Size = holder.Size, Visible = false, ZIndex = 5}, window)
	round(page, 12)
	local function setMinimized(value)
		if value and not minimized then
			savedPageVisibility = {move = movePage.Visible, tools = toolsPage.Visible, avatar = page.Visible}
		end
		minimized = value
		minimizeButton.Text = minimized and "+" or "−"
		tabBar.Visible = not minimized
		holder.Visible = not minimized
		movePage.Visible = not minimized and savedPageVisibility.move
		toolsPage.Visible = not minimized and savedPageVisibility.tools
		page.Visible = not minimized and savedPageVisibility.avatar
		if minimized then sizeLimit.MinSize = Vector2.new(290, 36) end -- let the window collapse to the title bar
		tween(window, {Size = minimized and UDim2.new(expandedSize.X.Scale, expandedSize.X.Offset, 0, 36) or expandedSize}, 0.18)
		if not minimized then
			task.delay(0.18, function() -- restore the normal minimum after the expand animation
				if not minimized then sizeLimit.MinSize = Vector2.new(290, 230) end
			end)
		end
	end
	minimizeButton.Activated:Connect(function() setMinimized(not minimized) end)

	local preview = make("ViewportFrame", {Size = UDim2.new(0.35, -6, 1, -40), BackgroundColor3 = CARD, Ambient = Color3.fromRGB(200, 200, 200)}, page)
	round(preview)
	local world = make("WorldModel", {}, preview)
	local camera = make("Camera", {FieldOfView = 40}, preview)
	preview.CurrentCamera = camera
	local status = text(page, "", {Position = UDim2.new(0, 0, 1, -36), Size = UDim2.new(0.35, -6, 0, 36), TextSize = 12})
	local toastId = 0
	local function toast(message)
		toastId += 1
		local id = toastId
		status.Text = message
		task.delay(2.5, function()
			if id == toastId then status.Text = "" end
		end)
	end

	local previewId = 0
	local function showPreview(desc)
		previewId += 1
		local id = previewId
		if not desc then return end
		task.spawn(function()
			local ok, model = pcall(buildModel, desc)
			if not ok then return end
			if id ~= previewId then model:Destroy() return end
			world:ClearAllChildren()
			model:PivotTo(CFrame.new())
			model.Parent = world
			camera.CFrame = CFrame.lookAt(Vector3.new(0, 0.5, -10), Vector3.new(0, -0.3, 0))
		end)
	end

	local chips = scroller(page, {Position = UDim2.fromScale(0.35, 0), Size = UDim2.new(0.65, 0, 0, 38), ScrollingDirection = Enum.ScrollingDirection.X, AutomaticCanvasSize = Enum.AutomaticSize.X})
	make("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder}, chips)
	local content = scroller(page, {Position = UDim2.new(0.35, 0, 0, 44), Size = UDim2.new(0.65, 0, 1, -44)})

	local view = 0
	local function newView(grid)
		view += 1
		content:ClearAllChildren()
		content.CanvasPosition = Vector2.zero
		if grid then
			make("UIGridLayout", {CellSize = UDim2.new(0.333, -7, 0, 108), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder}, content)
		else
			make("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, content)
		end
		make("UIPadding", {PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 7), PaddingTop = UDim.new(0, 3)}, content)
		content.Position = UDim2.new(0.35, 40, 0, 44)
		tween(content, {Position = UDim2.new(0.35, 0, 0, 44)}, 0.3)
		showPreview(current())
		return view
	end

	local function change(edit, message)
		local desc = current()
		if not desc then toast("Still loading...") return false end
		edit(desc)
		toast("Applying...")
		local ok = apply(desc)
		toast(ok and message or "Couldn't apply, try again")
		return ok
	end

	local function card(id, name, worn, onClick)
		local b = button(content, "", onClick, {BackgroundColor3 = worn and PINK or CARD})
		make("ImageLabel", {BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 3), Size = UDim2.fromOffset(70, 70), Image = "rbxthumb://type=Asset&id=" .. id .. "&w=150&h=150"}, b)
		text(b, name, {Position = UDim2.fromOffset(3, 75), Size = UDim2.new(1, -6, 0, 30), TextSize = 11})
	end

	local function removeAccessory(desc, id)
		local items, removed = desc:GetAccessories(true), false
		for i = #items, 1, -1 do
			if items[i].AssetId == id then
				table.remove(items, i)
				removed = true
			end
		end
		desc:SetAccessories(items, true)
		return removed
	end

	local function showCategory(category)
		local mine = newView(true)
		local loading = text(content, "Loading...")
		local items = searchCache[category[2]]
		if not items then
			local ok, result = pcall(function()
				local params = CatalogSearchParams.new()
				params.AssetTypes = {Enum.AvatarAssetType[category[2]]}
				return AvatarEditorService:SearchCatalog(params):GetCurrentPage()
			end)
			if ok then items, searchCache[category[2]] = result, result else warn(result) end
		end
		if mine ~= view then return end
		if not items then loading.Text = "Catalog unavailable, tap again to retry" return end
		loading:Destroy()
		local desc = current()
		if not desc then return end
		local worn = {}
		for _, item in desc:GetAccessories(true) do worn[item.AssetId] = true end
		for _, item in items do
			local id = item.Id
			card(id, item.Name, worn[id] or (not category[3] and desc[category[2]] == id), function()
				local ok = change(function(d)
					if not category[3] then
						d[category[2]] = id
					elseif not removeAccessory(d, id) then
						local list = d:GetAccessories(true)
						table.insert(list, {AssetId = id, AccessoryType = Enum.AccessoryType[category[3]], IsLayered = false})
						d:SetAccessories(list, true)
					end
				end, "Outfit updated ✨")
				if ok and mine == view then showCategory(category) end
			end)
		end
	end

	local function showWorn()
		newView(true)
		local desc = current()
		if not desc then toast("Still loading...") return end
		for _, item in desc:GetAccessories(true) do
			card(item.AssetId, "Remove " .. item.AccessoryType.Name, true, function()
				if change(function(d) removeAccessory(d, item.AssetId) end, "Removed") then showWorn() end
			end)
		end
		for _, prop in {"Shirt", "Pants"} do
			if desc[prop] > 0 then
				card(desc[prop], "Remove " .. prop, true, function()
					if change(function(d) d[prop] = 0 end, "Removed") then showWorn() end
				end)
			end
		end
	end

	local function showSkin()
		newView(false)
		local desc = current()
		if not desc then toast("Still loading...") return end
		local picked = desc.HeadColor
		local function paint(d, color)
			for _, prop in SKIN_PROPS do d[prop] = color end
		end
		local swatches = make("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 70), LayoutOrder = 1}, content)
		make("UIGridLayout", {CellSize = UDim2.new(1 / 6, -6, 0, 30), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder}, swatches)
		for i, hex in SKINS do
			local color = Color3.fromHex(hex)
			button(swatches, "", function()
				picked = color
				local trial = current()
				paint(trial, color)
				showPreview(trial)
				toast("Previewing, tap Apply to keep")
			end, {BackgroundColor3 = color, LayoutOrder = i})
		end
		button(content, "Apply skin color", function()
			change(function(d) paint(d, picked) end, "Skin color applied ✨")
		end, {BackgroundColor3 = PINK, TextColor3 = WHITE, LayoutOrder = 2})
		button(content, "Restore original skin", function()
			if change(function(d)
				for _, prop in SKIN_PROPS do d[prop] = original.desc[prop] end
			end, "Skin restored") then showSkin() end
		end, {LayoutOrder = 3})
	end

	local function showReset()
		newView(false)
		button(content, "Restore original clothing", function()
			if change(function(d)
				d.Shirt, d.Pants = original.desc.Shirt, original.desc.Pants
			end, "Clothing restored ✨") then showPreview(current()) end
		end, {LayoutOrder = 1})
		button(content, "Reset whole avatar", function()
			if restoreAll() then
				toast("Original avatar restored ✨")
				showPreview(current())
			end
		end, {LayoutOrder = 2})
	end

	local order = 0
	local function chip(label, onClick)
		order += 1
		button(chips, label, onClick, {Size = UDim2.fromOffset(74, 30), TextSize = 13, LayoutOrder = order})
	end
	chip("Worn", showWorn)
	for _, category in CATEGORIES do
		chip(category[1], function() showCategory(category) end)
	end
	chip("Skin", showSkin)
	chip("Reset", showReset)

	-- Standalone client controls. These affect only this client; they do not grant server admin rights.
	local RunService = game:GetService("RunService")
	local flying, noclipping = false, false
	local noclipOriginal = {}
	local flyVertical = 0
	local UserInputService = game:GetService("UserInputService")
	local flyConnection, clipConnection
	local bodyVelocity, bodyGyro
	local function stopFly()
		flying = false
		if flyConnection then flyConnection:Disconnect(); flyConnection = nil end
		if bodyVelocity then bodyVelocity:Destroy(); bodyVelocity = nil end
		if bodyGyro then bodyGyro:Destroy(); bodyGyro = nil end
	end
	local function startFly()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid then toast("Character is not ready") return end
		stopFly()
		flying = true
		bodyVelocity = Instance.new("BodyVelocity")
		bodyVelocity.MaxForce = Vector3.new(1e5, 1e5, 1e5)
		bodyVelocity.Velocity = Vector3.zero
		bodyVelocity.Parent = root
		bodyGyro = Instance.new("BodyGyro")
		bodyGyro.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
		bodyGyro.P = 1e4
		bodyGyro.Parent = root
		flyConnection = RunService.RenderStepped:Connect(function()
			if not flying or not root.Parent then stopFly() return end
			local camera = workspace.CurrentCamera
			local direction = Vector3.zero
			if humanoid.MoveDirection.Magnitude > 0 then direction += humanoid.MoveDirection end
			if UserInputService:IsKeyDown(Enum.KeyCode.Space) then direction += Vector3.yAxis end
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then direction -= Vector3.yAxis end
			direction += Vector3.yAxis * flyVertical
			bodyVelocity.Velocity = direction * 55
			if camera then bodyGyro.CFrame = camera.CFrame end
		end)
	end
	local function setNoclip(enabled)
		noclipping = enabled
		if clipConnection then clipConnection:Disconnect(); clipConnection = nil end
		if enabled then
			clipConnection = RunService.Stepped:Connect(function()
				local character = player.Character
				if character then for _, part in character:GetDescendants() do if part:IsA("BasePart") then if noclipOriginal[part] == nil then noclipOriginal[part] = part.CanCollide end; part.CanCollide = false end end end
			end)
		else
			for part, originalCollision in noclipOriginal do if part and part.Parent then part.CanCollide = originalCollision end; noclipOriginal[part] = nil end
		end
	end
	button(moveList, "Toggle Fly", function() if flying then stopFly(); toast("Fly disabled") else startFly(); if flying then toast("Fly enabled") end end end, {LayoutOrder = 1, BackgroundColor3 = PINK, TextColor3 = WHITE})
	button(moveList, "Toggle Noclip", function() setNoclip(not noclipping); toast(noclipping and "Noclip enabled" or "Noclip disabled") end, {LayoutOrder = 2})
	button(moveList, "Fly Up", function() flyVertical = 1; if not flying then startFly() end; toast("Ascending") end, {LayoutOrder = 3})
	button(moveList, "Hover", function() flyVertical = 0; if not flying then startFly() end; toast("Hovering") end, {LayoutOrder = 4})
	button(moveList, "Fly Down", function() flyVertical = -1; if not flying then startFly() end; toast("Descending") end, {LayoutOrder = 5})
	button(moveList, "Stop Movement", function() flyVertical = 0; stopFly(); setNoclip(false); toast("Movement controls stopped") end, {LayoutOrder = 6})

	local espEnabled = {Statue = false, Bag = false}
	local espObjects = {Statue = {}, Bag = {}}
	local function matchesNamedScript(object, scriptName)
		if not object:IsA("LuaSourceContainer") or object.Name ~= scriptName then return nil end
		local holder = object.Parent
		while holder and holder ~= workspace do
			if holder:IsA("Model") or holder:IsA("BasePart") then return holder end
			holder = holder.Parent
		end
	end
	local function clearLocalESP(kind)
		for object, highlight in espObjects[kind] do if highlight then highlight:Destroy() end; espObjects[kind][object] = nil end
	end
	local function refreshLocalESP(kind)
		local scriptName = kind == "Statue" and "StatueScript" or "BagScript"
		local color = kind == "Statue" and Color3.fromRGB(255, 220, 0) or Color3.fromRGB(0, 220, 255)
		for _, object in workspace:GetDescendants() do
			local target = matchesNamedScript(object, scriptName)
			if target and not espObjects[kind][target] then
				local h = Instance.new("Highlight"); h.Adornee = target; h.FillColor = color; h.OutlineColor = color; h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop; h.Parent = gui
				espObjects[kind][target] = h
			end
		end
	end
	local function toggleLocalESP(kind)
		espEnabled[kind] = not espEnabled[kind]
		if espEnabled[kind] then refreshLocalESP(kind); toast(kind .. " ESP enabled") else clearLocalESP(kind); toast(kind .. " ESP disabled") end
	end
	workspace.DescendantAdded:Connect(function(object)
		if not object:IsA("LuaSourceContainer") then return end
		if espEnabled.Statue and object.Name == "StatueScript" then task.defer(refreshLocalESP, "Statue") end
		if espEnabled.Bag and object.Name == "BagScript" then task.defer(refreshLocalESP, "Bag") end
	end)
	button(toolsList, "Statue ESP", function() toggleLocalESP("Statue") end, {LayoutOrder = 1})
	button(toolsList, "Bag ESP", function() toggleLocalESP("Bag") end, {LayoutOrder = 2})
	button(toolsList, "Auto Win: Go to Challenge", function()
		local folder = workspace:FindFirstChild("challenge", true)
		if not folder then toast("Challenge folder not found"); return end
		local target = folder:IsA("BasePart") and folder or folder:FindFirstChildWhichIsA("BasePart", true)
		local character = player.Character
		if not target or not character then toast("No challenge objective found"); return end
		character:PivotTo(CFrame.new(target.Position + Vector3.new(0, 5, 0)))
		toast("Moved to challenge objective")
	end, {LayoutOrder = 3, BackgroundColor3 = PINK, TextColor3 = WHITE})
	button(toolsList, "Clear ESP", function() clearLocalESP("Statue"); clearLocalESP("Bag"); espEnabled.Statue = false; espEnabled.Bag = false; toast("ESP cleared") end, {LayoutOrder = 4})

	local moveTab, toolsTab, avatarTab
	local function showMain(which)
		page.Visible = false
		movePage.Visible = which == "Move"
		toolsPage.Visible = which == "Tools"
		moveTab.BackgroundColor3 = which == "Move" and PINK or CARD
		toolsTab.BackgroundColor3 = which == "Tools" and PINK or CARD
		moveTab.TextColor3 = which == "Move" and WHITE or INK
		toolsTab.TextColor3 = which == "Tools" and WHITE or INK
		if avatarTab then avatarTab.BackgroundColor3 = CARD; avatarTab.TextColor3 = INK end
	end
	moveTab = button(tabBar, "Move", function() showMain("Move") end, {Size = UDim2.new(0.33, -6, 1, 0), Position = UDim2.new(0, 3, 0, 0), BackgroundColor3 = PINK, TextColor3 = WHITE})
	toolsTab = button(tabBar, "Tools", function() showMain("Tools") end, {Size = UDim2.new(0.33, -6, 1, 0), Position = UDim2.new(0.33, 3, 0, 0)})
	local serverTabs = {moveTab, toolsTab}
	local count = #serverTabs + 1
	local saved = {}

	local function openAvatar()
		if page.Visible then return end
		movePage.Visible, toolsPage.Visible = false, false
		for _, tab in serverTabs do
			saved[tab] = {tab.BackgroundColor3, tab.TextColor3}
			tab.BackgroundColor3, tab.TextColor3 = CARD, INK
		end
		tween(avatarTab, {BackgroundColor3 = PINK, TextColor3 = WHITE})
		page.Position = holder.Position + UDim2.fromScale(0.25, 0)
		page.Visible = true
		tween(page, {Position = holder.Position}, 0.3)
		showWorn()
	end
	avatarTab = button(tabBar, "♥ Avatar", openAvatar, {Size = UDim2.new(1 / count, -6, 1, 0), Position = UDim2.new((count - 1) / count, 3, 0, 0)})

	for i, tab in serverTabs do
		tab.Size = UDim2.new(1 / count, -6, 1, 0)
		tab.Position = UDim2.new((i - 1) / count, 3, 0, 0)
		tab.Activated:Connect(function()
			if not page.Visible then return end
			page.Visible = false
			tween(avatarTab, {BackgroundColor3 = CARD, TextColor3 = INK})
			for other, colors in saved do
				other.BackgroundColor3, other.TextColor3 = colors[1], colors[2]
			end
		end)
	end
	-- Move page is the default standalone view.

	-- keep the custom look after respawning
	player.CharacterAdded:Connect(function(character)
		stopFly()
		if noclipping then setNoclip(false) end
		character:WaitForChild("Humanoid")
		task.wait(1.5) -- let the normal appearance arrive first
		original = nil
		if look then apply(look:Clone()) end
	end)
	return
end
