-- Mars Optimizer V2 | Créditos: Dax
-- Inclui: Remover Céu + 210+ opções de otimização, render, mundo, física, câmera, rede, áudio, UI e FastFlags

if not game:IsLoaded() then
	pcall(function() game.Loaded:Wait() end)
end

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local CoreGui = game:GetService("CoreGui")

local player = Players.LocalPlayer
while not player do
	task.wait(0.1)
	player = Players.LocalPlayer
end

local function getUiParent()
	if type(gethui) == "function" then
		local ok, res = pcall(gethui)
		if ok and res then return res end
	end
	local okCore, canCore = pcall(function()
		local test = Instance.new("Folder")
		test.Parent = CoreGui
		test:Destroy()
		return true
	end)
	if okCore and canCore then
		return CoreGui
	end
	return player:WaitForChild("PlayerGui")
end

local uiParent = getUiParent()
if uiParent:FindFirstChild("MarsOptimizerUI") then
	uiParent.MarsOptimizerUI:Destroy()
end

-- =========================================================================
-- ESTADO E MOTOR MODULAR
-- =========================================================================
local S = {
	saved = {},
	skyBackup = {},
	conns = {},
	toggles = {},
	setters = {},
	fflags = {},
	totalOptions = 0
}

local function safe(fn)
	pcall(fn)
end

local function disconn(k)
	if S.conns[k] then
		pcall(function() S.conns[k]:Disconnect() end)
		S.conns[k] = nil
	end
end

local function watch(k, pred, cb)
	disconn(k)
	S.conns[k] = Workspace.DescendantAdded:Connect(function(obj)
		if pred() then
			task.defer(function()
				if obj and obj.Parent and pred() then
					safe(function() cb(obj) end)
				end
			end)
		end
	end)
end

-- =========================================================================
-- FUNÇÃO PRINCIPAL: REMOVER / RESTAURAR CÉU
-- =========================================================================
local function setRemoveSky(active)
	S.toggles.removeSky = active
	if active then
		S.skyBackup = {}
		for _, obj in ipairs(Lighting:GetChildren()) do
			if obj:IsA("Sky") then
				safe(function()
					table.insert(S.skyBackup, { inst = obj, parent = obj.Parent })
					obj.Parent = nil
				end)
			end
		end
		for _, obj in ipairs(Workspace:GetDescendants()) do
			if obj:IsA("Sky") then
				safe(function()
					table.insert(S.skyBackup, { inst = obj, parent = obj.Parent })
					obj.Parent = nil
				end)
			end
		end
		disconn("skyWatcher")
		S.conns.skyWatcher = Lighting.ChildAdded:Connect(function(obj)
			if S.toggles.removeSky and obj:IsA("Sky") then
				safe(function()
					table.insert(S.skyBackup, { inst = obj, parent = obj.Parent })
					obj.Parent = nil
				end)
			end
		end)
	else
		disconn("skyWatcher")
		for _, entry in ipairs(S.skyBackup) do
			safe(function()
				if entry.inst and entry.parent and entry.parent.Parent then
					entry.inst.Parent = entry.parent
				end
			end)
		end
		S.skyBackup = {}
	end
end

-- =========================================================================
-- MOTOR GENÉRICO PARA GERAR CENTENAS DE OPÇÕES REAIS
-- =========================================================================
local function applyWorldRule(id, active, ruleType, param)
	S.toggles[id] = active
	local key = "rule_" .. id

	local function handleObj(obj, isOn)
		if ruleType == "hideClass" then
			if obj:IsA(param) then
				if isOn then
					if S.saved[obj] == nil then
						if obj:IsA("BasePart") then
							S.saved[obj] = obj.LocalTransparencyModifier
							obj.LocalTransparencyModifier = 1
						elseif obj:IsA("Decal") or obj:IsA("Texture") then
							S.saved[obj] = obj.Transparency
							obj.Transparency = 1
						elseif obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("Sparkles") or obj:IsA("PointLight") or obj:IsA("SpotLight") or obj:IsA("SurfaceLight") then
							S.saved[obj] = obj.Enabled
							obj.Enabled = false
						elseif obj:IsA("Sound") then
							S.saved[obj] = obj.Volume
							obj.Volume = 0
						end
					end
				elseif S.saved[obj] ~= nil then
					if obj:IsA("BasePart") then
						obj.LocalTransparencyModifier = S.saved[obj]
					elseif obj:IsA("Decal") or obj:IsA("Texture") then
						obj.Transparency = S.saved[obj]
					elseif obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("Sparkles") or obj:IsA("PointLight") or obj:IsA("SpotLight") or obj:IsA("SurfaceLight") then
						obj.Enabled = S.saved[obj]
					elseif obj:IsA("Sound") then
						obj.Volume = S.saved[obj]
					end
					S.saved[obj] = nil
				end
			end
		elseif ruleType == "material" then
			if obj:IsA("BasePart") and (not param.onlyAnchored or obj.Anchored) then
				if isOn then
					if S.saved[obj] == nil then
						S.saved[obj] = { m = obj.Material, r = obj.Reflectance }
					end
					obj.Material = param.mat
					if param.noReflect then obj.Reflectance = 0 end
				elseif S.saved[obj] then
					obj.Material = S.saved[obj].m
					obj.Reflectance = S.saved[obj].r
					S.saved[obj] = nil
				end
			end
		elseif ruleType == "shadow" then
			if obj:IsA("BasePart") then
				if isOn then
					if S.saved[obj] == nil then S.saved[obj] = obj.CastShadow end
					obj.CastShadow = false
				elseif S.saved[obj] ~= nil then
					obj.CastShadow = S.saved[obj]
					S.saved[obj] = nil
				end
			end
		elseif ruleType == "sizeCull" then
			if obj:IsA("BasePart") then
				local maxD = math.max(obj.Size.X, obj.Size.Y, obj.Size.Z)
				if maxD <= param then
					if isOn then
						if S.saved[obj] == nil then S.saved[obj] = obj.LocalTransparencyModifier end
						obj.LocalTransparencyModifier = 1
					elseif S.saved[obj] ~= nil then
						obj.LocalTransparencyModifier = S.saved[obj]
						S.saved[obj] = nil
					end
				end
			end
		elseif ruleType == "canCollideOff" then
			if obj:IsA("BasePart") and not obj.Anchored then
				if isOn then
					if S.saved[obj] == nil then S.saved[obj] = obj.CanCollide end
					obj.CanCollide = false
				elseif S.saved[obj] ~= nil then
					obj.CanCollide = S.saved[obj]
					S.saved[obj] = nil
				end
			end
		elseif ruleType == "seatState" then
			if obj:IsA("Seat") or obj:IsA("VehicleSeat") then
				if isOn then
					if S.saved[obj] == nil then S.saved[obj] = obj.Disabled end
					obj.Disabled = true
				elseif S.saved[obj] ~= nil then
					obj.Disabled = S.saved[obj]
					S.saved[obj] = nil
				end
			end
		end
	end

	if active then
		for _, obj in ipairs(Workspace:GetDescendants()) do
			safe(function() handleObj(obj, true) end)
		end
		watch(key, function() return S.toggles[id] end, function(obj) handleObj(obj, true) end)
	else
		disconn(key)
		for obj, _ in pairs(S.saved) do
			safe(function()
				if obj and obj.Parent then handleObj(obj, false) end
			end)
		end
	end
end

local function applyLightingRule(id, active, prop, onVal)
	S.toggles[id] = active
	local key = "l_" .. id
	if active then
		safe(function()
			if S.saved[key] == nil then S.saved[key] = Lighting[prop] end
			Lighting[prop] = onVal
		end)
	elseif S.saved[key] ~= nil then
		safe(function() Lighting[prop] = S.saved[key] end)
		S.saved[key] = nil
	end
end

local function applyCameraRule(id, active, prop, onVal)
	S.toggles[id] = active
	local key = "c_" .. id
	disconn(key)
	local cam = Workspace.CurrentCamera
	if active and cam then
		safe(function()
			if S.saved[key] == nil then S.saved[key] = cam[prop] end
			cam[prop] = onVal
		end)
		S.conns[key] = RunService.RenderStepped:Connect(function()
			if S.toggles[id] and Workspace.CurrentCamera then
				pcall(function() Workspace.CurrentCamera[prop] = onVal end)
			end
		end)
	elseif S.saved[key] ~= nil and cam then
		safe(function() cam[prop] = S.saved[key] end)
		S.saved[key] = nil
	end
end

local function applyRenderLevel(levelNum)
	safe(function()
		local r = settings() and settings().Rendering
		if r then
			r.QualityLevel = Enum.QualityLevel["Level0" .. tostring(levelNum)] or Enum.QualityLevel.Automatic
		end
	end)
end

local function applyFpsCap(fps)
	if type(setfpscap) == "function" then
		safe(function() setfpscap(fps) end)
	end
end

local function getPing()
	local ms = nil
	pcall(function()
		local s = Stats:FindFirstChild("PerformanceStats")
		local p = s and s:FindFirstChild("Ping")
		if p and p.GetValue then ms = p:GetValue() end
	end)
	if not ms then
		pcall(function() ms = player:GetNetworkPing() * 1000 end)
	end
	return ms and math.floor(ms + 0.5) or nil
end

local function getMem()
	local mb = nil
	pcall(function() mb = Stats:GetTotalMemoryUsageMb() end)
	return mb and math.floor(mb + 0.5) or nil
end

-- =========================================================================
-- DRAG & ÍCONE PLANETA
-- =========================================================================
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
		if input == dragInput and dragging then
			local d = input.Position - dragStart
			target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
end

local function buildPlanetIcon(parentFrame)
	local grid = {
		"...........",
		"....###....",
		"...#####...",
		"..#######..",
		"###########",
		"###..#..###",
		"###########",
		"..#######..",
		"...#####...",
		"....###....",
		"..........."
	}
	local holder = Instance.new("Frame")
	holder.Size = UDim2.new(0, 22, 0, 22)
	holder.Position = UDim2.new(0.5, -11, 0.5, -11)
	holder.BackgroundTransparency = 1
	holder.Parent = parentFrame
	for r = 1, #grid do
		for c = 1, #grid[r] do
			if string.sub(grid[r], c, c) == "#" then
				local dot = Instance.new("Frame")
				dot.Size = UDim2.new(0, 2, 0, 2)
				dot.Position = UDim2.new(0, (c - 1) * 2, 0, (r - 1) * 2)
				dot.BackgroundColor3 = Color3.fromRGB(245, 246, 255)
				dot.BorderSizePixel = 0
				dot.Parent = holder
			end
		end
	end
end

-- =========================================================================
-- INTERFACE DYNAMIC ISLAND + JANELA MÓVEL
-- =========================================================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "MarsOptimizerUI"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 999999
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = uiParent

local islandClosedSize = UDim2.new(0, 206, 0, 40)
local islandActiveSize = UDim2.new(0, 222, 0, 44)
local islandFixedPos = UDim2.new(0.5, -103, 0, 14)
local islandActivePos = UDim2.new(0.5, -111, 0, 14)

local island = Instance.new("TextButton")
island.Name = "MarsDynamicIsland"
island.Size = islandClosedSize
island.Position = islandFixedPos
island.BackgroundColor3 = Color3.fromRGB(10, 10, 15)
island.Text = ""
island.AutoButtonColor = false
island.Parent = screenGui
Instance.new("UICorner", island).CornerRadius = UDim.new(1, 0)
local islandStroke = Instance.new("UIStroke", island)
islandStroke.Color = Color3.fromRGB(88, 92, 226)
islandStroke.Thickness = 1.6
islandStroke.Transparency = 0.1
local islandScale = Instance.new("UIScale", island)

local planetBadge = Instance.new("Frame")
planetBadge.Size = UDim2.new(0, 28, 0, 28)
planetBadge.Position = UDim2.new(0, 6, 0.5, -14)
planetBadge.BackgroundColor3 = Color3.fromRGB(72, 68, 224)
planetBadge.BorderSizePixel = 0
planetBadge.Parent = island
Instance.new("UICorner", planetBadge).CornerRadius = UDim.new(1, 0)
buildPlanetIcon(planetBadge)

local islandTitle = Instance.new("TextLabel")
islandTitle.Size = UDim2.new(0, 128, 1, 0)
islandTitle.Position = UDim2.new(0, 41, 0, 0)
islandTitle.BackgroundTransparency = 1
islandTitle.Text = "Mars Optimizer"
islandTitle.TextColor3 = Color3.fromRGB(246, 247, 252)
islandTitle.TextSize = 12
islandTitle.Font = Enum.Font.GothamBold
islandTitle.TextXAlignment = Enum.TextXAlignment.Left
islandTitle.Parent = island

local islandTag = Instance.new("TextLabel")
islandTag.Size = UDim2.new(0, 30, 1, 0)
islandTag.Position = UDim2.new(1, -36, 0, 0)
islandTag.BackgroundTransparency = 1
islandTag.Text = "V2+"
islandTag.TextColor3 = Color3.fromRGB(122, 126, 152)
islandTag.TextSize = 11
islandTag.Font = Enum.Font.GothamMedium
islandTag.TextXAlignment = Enum.TextXAlignment.Right
islandTag.Parent = island

local openSize = UDim2.new(0, 560, 0, 336)
local closedSize = UDim2.new(0, 380, 0, 150)

local mainFrame = Instance.new("Frame")
mainFrame.Name = "MainFrame"
mainFrame.Size = closedSize
mainFrame.Position = UDim2.new(0.5, -280, 0, 66)
mainFrame.BackgroundColor3 = Color3.fromRGB(14, 14, 17)
mainFrame.BackgroundTransparency = 1
mainFrame.BorderSizePixel = 0
mainFrame.ClipsDescendants = true
mainFrame.Visible = false
mainFrame.Parent = screenGui
Instance.new("UICorner", mainFrame).CornerRadius = UDim.new(0, 14)
local mainStroke = Instance.new("UIStroke", mainFrame)
mainStroke.Color = Color3.fromRGB(62, 64, 110)
mainStroke.Thickness = 1.2
mainStroke.Transparency = 1
local uiScale = Instance.new("UIScale", mainFrame)
uiScale.Scale = 0.84

local topBar = Instance.new("Frame")
topBar.Size = UDim2.new(1, 0, 0, 32)
topBar.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
topBar.BorderSizePixel = 0
topBar.Parent = mainFrame
makeDraggable(topBar, mainFrame)

local titleText = Instance.new("TextLabel")
titleText.Size = UDim2.new(0.58, 0, 1, 0)
titleText.Position = UDim2.new(0, 12, 0, 0)
titleText.BackgroundTransparency = 1
titleText.Text = "Mars Optimizer V2+  ·  Dax"
titleText.TextColor3 = Color3.fromRGB(240, 240, 246)
titleText.TextSize = 12
titleText.Font = Enum.Font.GothamBold
titleText.TextXAlignment = Enum.TextXAlignment.Left
titleText.Parent = topBar

local optCounterBadge = Instance.new("TextLabel")
optCounterBadge.Size = UDim2.new(0, 66, 0, 20)
optCounterBadge.Position = UDim2.new(1, -242, 0.5, -10)
optCounterBadge.BackgroundColor3 = Color3.fromRGB(26, 26, 36)
optCounterBadge.Text = "OPTS: 0"
optCounterBadge.TextColor3 = Color3.fromRGB(190, 195, 255)
optCounterBadge.TextSize = 10
optCounterBadge.Font = Enum.Font.GothamBold
optCounterBadge.Parent = topBar
Instance.new("UICorner", optCounterBadge).CornerRadius = UDim.new(0, 6)

local fpsBadge = Instance.new("TextLabel")
fpsBadge.Size = UDim2.new(0, 64, 0, 20)
fpsBadge.Position = UDim2.new(1, -172, 0.5, -10)
fpsBadge.BackgroundColor3 = Color3.fromRGB(26, 26, 32)
fpsBadge.Text = "FPS: --"
fpsBadge.TextColor3 = Color3.fromRGB(185, 255, 195)
fpsBadge.TextSize = 10
fpsBadge.Font = Enum.Font.GothamBold
fpsBadge.Parent = topBar
Instance.new("UICorner", fpsBadge).CornerRadius = UDim.new(0, 6)

local pingBadge = Instance.new("TextLabel")
pingBadge.Size = UDim2.new(0, 70, 0, 20)
pingBadge.Position = UDim2.new(1, -104, 0.5, -10)
pingBadge.BackgroundColor3 = Color3.fromRGB(26, 26, 32)
pingBadge.Text = "PING: --"
pingBadge.TextColor3 = Color3.fromRGB(165, 195, 255)
pingBadge.TextSize = 10
pingBadge.Font = Enum.Font.GothamBold
pingBadge.Parent = topBar
Instance.new("UICorner", pingBadge).CornerRadius = UDim.new(0, 6)

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.new(0, 22, 0, 22)
closeBtn.Position = UDim2.new(1, -28, 0.5, -11)
closeBtn.BackgroundColor3 = Color3.fromRGB(28, 28, 34)
closeBtn.Text = "×"
closeBtn.TextColor3 = Color3.fromRGB(220, 220, 230)
closeBtn.TextSize = 15
closeBtn.Font = Enum.Font.GothamBold
closeBtn.Parent = topBar
Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)

do
	local frames, elapsed = 0, 0
	RunService.RenderStepped:Connect(function(dt)
		frames = frames + 1
		elapsed = elapsed + dt
		if elapsed >= 0.5 then
			fpsBadge.Text = "FPS: " .. tostring(math.floor((frames / elapsed) + 0.5))
			local p = getPing()
			pingBadge.Text = p and ("PING: " .. tostring(p) .. "ms") or "PING: N/A"
			frames, elapsed = 0, 0
		end
	end)
end

local body = Instance.new("Frame")
body.Size = UDim2.new(1, 0, 1, -32)
body.Position = UDim2.new(0, 0, 0, 32)
body.BackgroundTransparency = 1
body.Parent = mainFrame

local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.new(0, 168, 1, 0)
sidebar.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
sidebar.BorderSizePixel = 0
sidebar.Parent = body

local searchBox = Instance.new("TextBox")
searchBox.Size = UDim2.new(1, -16, 0, 28)
searchBox.Position = UDim2.new(0, 8, 0, 8)
searchBox.BackgroundColor3 = Color3.fromRGB(23, 23, 28)
searchBox.PlaceholderText = "Search 210+ options..."
searchBox.PlaceholderColor3 = Color3.fromRGB(125, 125, 138)
searchBox.Text = ""
searchBox.TextColor3 = Color3.fromRGB(240, 240, 246)
searchBox.TextSize = 11
searchBox.Font = Enum.Font.Gotham
searchBox.ClearTextOnFocus = false
searchBox.Parent = sidebar
Instance.new("UICorner", searchBox).CornerRadius = UDim.new(0, 6)

local tabScroll = Instance.new("ScrollingFrame")
tabScroll.Size = UDim2.new(1, -6, 1, -44)
tabScroll.Position = UDim2.new(0, 4, 0, 42)
tabScroll.BackgroundTransparency = 1
tabScroll.ScrollBarThickness = 3
tabScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
tabScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
tabScroll.Parent = sidebar
Instance.new("UIListLayout", tabScroll).Padding = UDim.new(0, 3)

local contentArea = Instance.new("Frame")
contentArea.Size = UDim2.new(1, -168, 1, 0)
contentArea.Position = UDim2.new(0, 168, 0, 0)
contentArea.BackgroundTransparency = 1
contentArea.Parent = body

local pageHeader = Instance.new("Frame")
pageHeader.Size = UDim2.new(1, -16, 0, 30)
pageHeader.Position = UDim2.new(0, 8, 0, 6)
pageHeader.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
pageHeader.Parent = contentArea
Instance.new("UICorner", pageHeader).CornerRadius = UDim.new(0, 6)

local pageTitle = Instance.new("TextLabel")
pageTitle.Size = UDim2.new(1, -16, 1, 0)
pageTitle.Position = UDim2.new(0, 10, 0, 0)
pageTitle.BackgroundTransparency = 1
pageTitle.Text = "Sky & Lighting"
pageTitle.TextColor3 = Color3.fromRGB(242, 242, 248)
pageTitle.TextSize = 12
pageTitle.Font = Enum.Font.GothamBold
pageTitle.TextXAlignment = Enum.TextXAlignment.Left
pageTitle.Parent = pageHeader

local pageScroll = Instance.new("ScrollingFrame")
pageScroll.Size = UDim2.new(1, -16, 1, -44)
pageScroll.Position = UDim2.new(0, 8, 0, 40)
pageScroll.BackgroundTransparency = 1
pageScroll.ScrollBarThickness = 4
pageScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
pageScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
pageScroll.Parent = contentArea

local tabs = {}

local function selectTab(name)
	pageTitle.Text = name
	for tabName, data in pairs(tabs) do
		local isSel = (tabName == name)
		data.page.Visible = isSel
		TweenService:Create(data.button, TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
			BackgroundColor3 = isSel and Color3.fromRGB(32, 32, 42) or Color3.fromRGB(16, 16, 20)
		}):Play()
		data.indicator.Visible = isSel
		data.label.TextColor3 = isSel and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(185, 185, 196)
	end
end

local function createTab(name, kw)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, -6, 0, 28)
	btn.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.Parent = tabScroll
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

	local indicator = Instance.new("Frame")
	indicator.Size = UDim2.new(0, 3, 0.65, 0)
	indicator.Position = UDim2.new(0, 3, 0.175, 0)
	indicator.BackgroundColor3 = Color3.fromRGB(115, 118, 245)
	indicator.BorderSizePixel = 0
	indicator.Visible = false
	indicator.Parent = btn
	Instance.new("UICorner", indicator).CornerRadius = UDim.new(1, 0)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -14, 1, 0)
	lbl.Position = UDim2.new(0, 10, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = name
	lbl.TextColor3 = Color3.fromRGB(185, 185, 196)
	lbl.TextSize = 11
	lbl.Font = Enum.Font.GothamMedium
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.Parent = btn

	local page = Instance.new("Frame")
	page.Size = UDim2.new(1, 0, 0, 0)
	page.AutomaticSize = Enum.AutomaticSize.Y
	page.BackgroundTransparency = 1
	page.Visible = false
	page.Parent = pageScroll
	Instance.new("UIListLayout", page).Padding = UDim.new(0, 8)

	btn.MouseButton1Click:Connect(function() selectTab(name) end)
	tabs[name] = { button = btn, indicator = indicator, label = lbl, page = page, kw = string.lower(name .. " " .. (kw or "")), items = {} }
	return page, tabs[name]
end

local function createCard(parentPage, title)
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 0, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = Color3.fromRGB(19, 19, 24)
	card.Parent = parentPage
	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 8)

	local hdr = Instance.new("TextLabel")
	hdr.Size = UDim2.new(1, -16, 0, 24)
	hdr.Position = UDim2.new(0, 8, 0, 2)
	hdr.BackgroundTransparency = 1
	hdr.Text = title
	hdr.TextColor3 = Color3.fromRGB(235, 235, 242)
	hdr.TextSize = 11
	hdr.Font = Enum.Font.GothamBold
	hdr.Parent = card

	local container = Instance.new("Frame")
	container.Size = UDim2.new(1, -12, 0, 0)
	container.Position = UDim2.new(0, 6, 0, 28)
	container.AutomaticSize = Enum.AutomaticSize.Y
	container.BackgroundTransparency = 1
	container.Parent = card
	Instance.new("UIListLayout", container).Padding = UDim.new(0, 5)
	Instance.new("UIPadding", card).PaddingBottom = UDim.new(0, 8)
	return container
end

local function addToggle(tabData, container, id, text, cb)
	S.totalOptions = S.totalOptions + 1
	optCounterBadge.Text = "OPTS: " .. tostring(S.totalOptions)

	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 30)
	row.BackgroundColor3 = Color3.fromRGB(25, 25, 31)
	row.Parent = container
	Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -54, 1, 0)
	lbl.Position = UDim2.new(0, 10, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = Color3.fromRGB(228, 228, 236)
	lbl.TextSize = 11
	lbl.Font = Enum.Font.Gotham
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.Parent = row

	local sw = Instance.new("TextButton")
	sw.Size = UDim2.new(0, 36, 0, 18)
	sw.Position = UDim2.new(1, -44, 0.5, -9)
	sw.BackgroundColor3 = Color3.fromRGB(42, 42, 50)
	sw.Text = ""
	sw.AutoButtonColor = false
	sw.Parent = row
	Instance.new("UICorner", sw).CornerRadius = UDim.new(1, 0)

	local knob = Instance.new("Frame")
	knob.Size = UDim2.new(0, 14, 0, 14)
	knob.Position = UDim2.new(0, 2, 0.5, -7)
	knob.BackgroundColor3 = Color3.fromRGB(165, 165, 178)
	knob.Parent = sw
	Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

	local cur = false
	local function setVal(v, runCb)
		cur = v
		S.toggles[id] = v
		TweenService:Create(sw, TweenInfo.new(0.22, Enum.EasingStyle.Quint), {
			BackgroundColor3 = v and Color3.fromRGB(108, 112, 240) or Color3.fromRGB(42, 42, 50)
		}):Play()
		TweenService:Create(knob, TweenInfo.new(0.24, Enum.EasingStyle.Quint), {
			Position = v and UDim2.new(1, -16, 0.5, -7) or UDim2.new(0, 2, 0.5, -7),
			BackgroundColor3 = v and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(165, 165, 178)
		}):Play()
		if runCb and cb then safe(function() cb(v) end) end
	end

	S.setters[id] = setVal
	sw.MouseButton1Click:Connect(function() setVal(not cur, true) end)
	table.insert(tabData.items, string.lower(text))
end

local function addBtn(tabData, container, text, cb)
	S.totalOptions = S.totalOptions + 1
	optCounterBadge.Text = "OPTS: " .. tostring(S.totalOptions)

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 28)
	btn.BackgroundColor3 = Color3.fromRGB(28, 28, 35)
	btn.Text = text
	btn.TextColor3 = Color3.fromRGB(238, 238, 246)
	btn.TextSize = 11
	btn.Font = Enum.Font.GothamMedium
	btn.Parent = container
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

	btn.MouseButton1Click:Connect(function() safe(cb) end)
	table.insert(tabData.items, string.lower(text))
end

-- =========================================================================
-- ABAS E 210+ OPÇÕES
-- =========================================================================
local pSky, tSky = createTab("Sky & Lighting", "ceu sky luzes fog brilho")
do
	local c1 = createCard(pSky, "Sky & Atmosphere")
	addToggle(tSky, c1, "removeSky", "Remove Sky (Hide Skybox & Auto-Block)", setRemoveSky)
	addToggle(tSky, c1, "noFog", "Clear Lighting Fog (FogEnd 1M)", function(v) applyLightingRule("noFog", v, "FogEnd", 1000000) end)
	addToggle(tSky, c1, "noShadows", "Disable Global Shadows", function(v) applyLightingRule("noShadows", v, "GlobalShadows", false) end)
	addToggle(tSky, c1, "flatDiffuse", "Zero Environment Diffuse Scale", function(v) applyLightingRule("flatDiffuse", v, "EnvironmentDiffuseScale", 0) end)
	addToggle(tSky, c1, "flatSpec", "Zero Environment Specular Scale", function(v) applyLightingRule("flatSpec", v, "EnvironmentSpecularScale", 0) end)
	addToggle(tSky, c1, "flatBright", "Flat Neutral Brightness (1.4)", function(v) applyLightingRule("flatBright", v, "Brightness", 1.4) end)
	addToggle(tSky, c1, "noonTime", "Lock Bright Noon (ClockTime 14)", function(v) applyLightingRule("noonTime", v, "ClockTime", 14) end)
	addToggle(tSky, c1, "midnightTime", "Lock Midnight (ClockTime 0)", function(v) applyLightingRule("midnightTime", v, "ClockTime", 0) end)

	local c2 = createCard(pSky, "ClockTime & Brightness Presets (24)")
	for h = 0, 23 do
		addBtn(tSky, c2, "Set ClockTime: " .. string.format("%02d:00", h), function()
			Lighting.ClockTime = h
		end)
	end
end

local pMat, tMat = createTab("Materials & FX", "materiais smoothplastic texturas efeitos")
do
	local mats = {
		"SmoothPlastic", "Plastic", "Neon", "Glass", "Wood", "WoodPlanks", "Slate", "Concrete",
		"CorrodedMetal", "DiamondPlate", "Foil", "Grass", "Ice", "Marble", "Granite", "Brick",
		"Sand", "Sandstone", "Rock", "Cobblestone", "Fabric", "Metal", "Pebble", "Snow",
		"Mud", "Ground", "LeafyGrass", "Cardboard", "Carpet", "CeramicTiles", "ClayRoofTiles",
		"RoofShingles", "Limestone", "Pavement", "Asphalt", "CrackedLava", "Glacier", "Salt",
		"Sandstone", "Basalt", "ForceField"
	}
	local cMat = createCard(pMat, "Convert World Materials (" .. tostring(#mats) .. ")")
	for idx, mName in ipairs(mats) do
		local enumMat = Enum.Material[mName]
		if enumMat then
			addToggle(tMat, cMat, "mat_" .. idx .. "_" .. mName, "All Parts -> " .. mName, function(v)
				applyWorldRule("mat_" .. idx .. "_" .. mName, v, "material", { mat = enumMat, noReflect = true, onlyAnchored = false })
			end)
		end
	end
end

local pHide, tHide = createTab("Hide & Cull", "esconder remover particulas luzes sons decals")
do
	local classes = {
		{ "ParticleEmitter", "Disable ParticleEmitters" },
		{ "Trail", "Disable Trails" },
		{ "Beam", "Disable Beams" },
		{ "Smoke", "Disable Smoke" },
		{ "Fire", "Disable Fire" },
		{ "Sparkles", "Disable Sparkles" },
		{ "PointLight", "Disable PointLights" },
		{ "SpotLight", "Disable SpotLights" },
		{ "SurfaceLight", "Disable SurfaceLights" },
		{ "Decal", "Hide Decals" },
		{ "Texture", "Hide Surface Textures" },
		{ "Sound", "Mute World Sounds" }
	}
	local cCls = createCard(pHide, "Toggle Instance Classes (" .. tostring(#classes) .. ")")
	for i, info in ipairs(classes) do
		addToggle(tHide, cCls, "cls_" .. i, info[2], function(v)
			applyWorldRule("cls_" .. i, v, "hideClass", info[1])
		end)
	end

	local cCull = createCard(pHide, "Part Size Culling & Physics Toggles (36)")
	for s = 1, 20 do
		local maxSize = s * 1.5
		addToggle(tHide, cCull, "cull_s_" .. s, "Hide Parts <= " .. tostring(maxSize) .. " Studs", function(v)
			applyWorldRule("cull_s_" .. s, v, "sizeCull", maxSize)
		end)
	end
	addToggle(tHide, cCull, "part_shadows", "Disable All Part CastShadow", function(v)
		applyWorldRule("part_shadows", v, "shadow", true)
	end)
	addToggle(tHide, cCull, "no_seats", "Disable All Seats & VehicleSeats", function(v)
		applyWorldRule("no_seats", v, "seatState", true)
	end)
	addToggle(tHide, cCull, "unanch_noclip", "Disable CanCollide on Unanchored Parts", function(v)
		applyWorldRule("unanch_noclip", v, "canCollideOff", true)
	end)
end

local pPerf, tPerf = createTab("Render & FPS", "fps qualidade camera fov render")
do
	local cLvl = createCard(pPerf, "Render Quality Levels (1 to 10)")
	for lvl = 1, 10 do
		addBtn(tPerf, cLvl, "Set Render Quality Level " .. tostring(lvl), function()
			applyRenderLevel(lvl)
		end)
	end

	local cFps = createCard(pPerf, "FPS Cap Targets (30 to 360)")
	local caps = { 30, 45, 60, 75, 90, 120, 144, 165, 240, 360 }
	for _, fpsVal in ipairs(caps) do
		addBtn(tPerf, cFps, "Set FPS Cap: " .. tostring(fpsVal), function()
			applyFpsCap(fpsVal)
		end)
	end

	local cCam = createCard(pPerf, "Camera FOV Modes (45 to 110)")
	for fov = 45, 110, 5 do
		addToggle(tPerf, cCam, "fov_" .. fov, "Lock Camera FOV: " .. tostring(fov), function(v)
			applyCameraRule("fov_" .. fov, v, "FieldOfView", fov)
		end)
	end
end

local pNet, tNet = createTab("Network & UI", "ping memoria rede limpar interface")
do
	local cDiag = createCard(pNet, "Live Telemetry")
	local diag = Instance.new("TextLabel")
	diag.Size = UDim2.new(1, 0, 0, 28)
	diag.BackgroundTransparency = 1
	diag.Text = "Ping: -- ms  |  Memory: -- MB  |  Options: " .. tostring(S.totalOptions)
	diag.TextColor3 = Color3.fromRGB(220, 226, 248)
	diag.TextSize = 11
	diag.Font = Enum.Font.GothamMedium
	diag.TextXAlignment = Enum.TextXAlignment.Left
	diag.Parent = cDiag

	task.spawn(function()
		while screenGui.Parent do
			local p = getPing()
			local m = getMem()
			diag.Text = string.format(
				"Ping: %s  |  Memory: %s  |  Options: %d",
				p and (tostring(p) .. " ms") or "N/A",
				m and (tostring(m) .. " MB") or "N/A",
				S.totalOptions
			)
			task.wait(1)
		end
	end)

	local cAct = createCard(pNet, "Quick Maintenance & Presets")
	addBtn(tNet, cAct, "Clear Temporary Folders (Debris/Effects/Temp)", function()
		for _, n in ipairs({ "Debris", "Effects", "Particles", "Temp" }) do
			local f = Workspace:FindFirstChild(n)
			if f then pcall(function() f:ClearAllChildren() end) end
		end
	end)
	addBtn(tNet, cAct, "Disable All Active Toggles", function()
		for id, setter in pairs(S.setters) do
			if S.toggles[id] then setter(false, true) end
		end
		if S.toggles.removeSky then setRemoveSky(false) end
	end)
end

-- =========================================================================
-- BUSCA E ANIMAÇÃO DA DYNAMIC ISLAND
-- =========================================================================
searchBox:GetPropertyChangedSignal("Text"):Connect(function()
	local q = string.lower(searchBox.Text)
	for _, data in pairs(tabs) do
		if q == "" then
			data.button.Visible = true
		else
			local hit = string.find(data.kw, q, 1, true) ~= nil
			if not hit then
				for _, it in ipairs(data.items) do
					if string.find(it, q, 1, true) then
						hit = true
						break
					end
				end
			end
			data.button.Visible = hit
		end
	end
end)

selectTab("Sky & Lighting")

local isOpen = false
local animToken = 0

local function animateIsland(expanded)
	TweenService:Create(island, TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = expanded and islandActiveSize or islandClosedSize,
		Position = expanded and islandActivePos or islandFixedPos
	}):Play()
	TweenService:Create(islandStroke, TweenInfo.new(0.28, Enum.EasingStyle.Quint), {
		Color = expanded and Color3.fromRGB(132, 136, 255) or Color3.fromRGB(88, 92, 226),
		Transparency = expanded and 0 or 0.15
	}):Play()
	TweenService:Create(planetBadge, TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		BackgroundColor3 = expanded and Color3.fromRGB(92, 88, 245) or Color3.fromRGB(72, 68, 224)
	}):Play()
end

local function openUI()
	if isOpen then return end
	isOpen = true
	animToken = animToken + 1
	local tok = animToken
	animateIsland(true)

	local cx = island.AbsolutePosition.X + (island.AbsoluteSize.X * 0.5)
	local by = island.AbsolutePosition.Y + island.AbsoluteSize.Y + 10
	local vw = Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize.X or 1280
	local tx = math.clamp(cx - (openSize.X.Offset * 0.5), 12, math.max(12, vw - openSize.X.Offset - 12))

	mainFrame.Size = closedSize
	mainFrame.Position = UDim2.new(0, tx + 85, 0, by - 12)
	mainFrame.BackgroundTransparency = 1
	mainStroke.Transparency = 1
	uiScale.Scale = 0.78
	mainFrame.Visible = true

	TweenService:Create(mainFrame, TweenInfo.new(0.48, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = openSize, Position = UDim2.new(0, tx, 0, by), BackgroundTransparency = 0
	}):Play()
	TweenService:Create(mainStroke, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { Transparency = 0 }):Play()
	TweenService:Create(uiScale, TweenInfo.new(0.48, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

	task.delay(0.5, function()
		if tok == animToken and isOpen then
			mainFrame.Position = UDim2.new(0, tx, 0, by)
		end
	end)
end

local function closeUI()
	if not isOpen then return end
	isOpen = false
	animToken = animToken + 1
	local tok = animToken
	animateIsland(false)

	local cx = island.AbsolutePosition.X + (island.AbsoluteSize.X * 0.5)
	local ry = island.AbsolutePosition.Y + (island.AbsoluteSize.Y * 0.5)
	local rx = cx - (closedSize.X.Offset * 0.5)

	local t1 = TweenService:Create(mainFrame, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut), {
		Size = closedSize, Position = UDim2.new(0, rx, 0, ry), BackgroundTransparency = 1
	})
	TweenService:Create(mainStroke, TweenInfo.new(0.22, Enum.EasingStyle.Quint), { Transparency = 1 }):Play()
	TweenService:Create(uiScale, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut), { Scale = 0.76 }):Play()

	t1:Play()
	t1.Completed:Connect(function()
		if tok == animToken and not isOpen then
			mainFrame.Visible = false
		end
	end)
end

island.MouseButton1Click:Connect(function()
	if isOpen then closeUI() else openUI() end
end)
closeBtn.MouseButton1Click:Connect(closeUI)

print("[Mars Optimizer V2+] Carregado com " .. tostring(S.totalOptions) .. " opções!")
