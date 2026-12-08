-- Mars Optimizer V2+ | Créditos: Dax
-- Mantém todas as opções clássicas + Remover Céu + Centenas de boosts para mapas pesados + Abas extras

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
-- ESTADO GLOBAL E RESTAURAÇÃO
-- =========================================================================
local state = {
	savedParts = {},
	savedMeshes = {},
	savedDecals = {},
	savedParticles = {},
	savedPostEffects = {},
	savedLights = {},
	savedSounds = {},
	savedGuis = {},
	savedSky = {},
	savedTerrain = nil,
	savedLighting = nil,
	savedAtmoDensity = nil,
	savedQuality = nil,
	savedFov = nil,
	connections = {},
	toggles = {},
	toggleSetters = {},
	fflags = {},
	optionCount = 0
}

local function safeSet(fn)
	pcall(fn)
end

local function disconnectKey(key)
	if state.connections[key] then
		pcall(function() state.connections[key]:Disconnect() end)
		state.connections[key] = nil
	end
end

local function bindDescendantWatcher(key, predicate, onAdd)
	disconnectKey(key)
	state.connections[key] = Workspace.DescendantAdded:Connect(function(obj)
		if predicate() then
			task.defer(function()
				if obj and obj.Parent and predicate() then
					safeSet(function() onAdd(obj) end)
				end
			end)
		end
	end)
end

-- =========================================================================
-- FUNÇÕES ORIGINAIS DO MARS OPTIMIZER V2 + REMOVER CÉU
-- =========================================================================
local function isEffect(obj)
	return obj:IsA("ParticleEmitter")
		or obj:IsA("Trail")
		or obj:IsA("Beam")
		or obj:IsA("Smoke")
		or obj:IsA("Fire")
		or obj:IsA("Sparkles")
end

local function setRemoveSky(active)
	state.toggles.removeSky = active
	if active then
		state.savedSky = {}
		for _, obj in ipairs(Lighting:GetChildren()) do
			if obj:IsA("Sky") then
				safeSet(function()
					table.insert(state.savedSky, { inst = obj, parent = obj.Parent })
					obj.Parent = nil
				end)
			end
		end
		for _, obj in ipairs(Workspace:GetDescendants()) do
			if obj:IsA("Sky") then
				safeSet(function()
					table.insert(state.savedSky, { inst = obj, parent = obj.Parent })
					obj.Parent = nil
				end)
			end
		end
		disconnectKey("removeSky")
		state.connections.removeSky = Lighting.ChildAdded:Connect(function(obj)
			if state.toggles.removeSky and obj:IsA("Sky") then
				safeSet(function()
					table.insert(state.savedSky, { inst = obj, parent = obj.Parent })
					obj.Parent = nil
				end)
			end
		end)
	else
		disconnectKey("removeSky")
		for _, entry in ipairs(state.savedSky) do
			safeSet(function()
				if entry.inst and entry.parent and entry.parent.Parent then
					entry.inst.Parent = entry.parent
				end
			end)
		end
		state.savedSky = {}
	end
end

local function setParticles(active)
	state.toggles.particles = active
	if active then
		for _, obj in ipairs(Workspace:GetDescendants()) do
			if isEffect(obj) then
				safeSet(function()
					if state.savedParticles[obj] == nil then state.savedParticles[obj] = obj.Enabled end
					obj.Enabled = false
				end)
			end
		end
		bindDescendantWatcher("particles", function() return state.toggles.particles end, function(obj)
			if isEffect(obj) then
				if state.savedParticles[obj] == nil then state.savedParticles[obj] = obj.Enabled end
				obj.Enabled = false
			end
		end)
	else
		disconnectKey("particles")
		for obj, prev in pairs(state.savedParticles) do
			safeSet(function()
				if obj and obj.Parent then obj.Enabled = prev end
			end)
		end
		state.savedParticles = {}
	end
end

local function setShadows(active)
	state.toggles.shadows = active
	if active then
		state.savedLighting = state.savedLighting or {}
		safeSet(function()
			if state.savedLighting.GlobalShadows == nil then
				state.savedLighting.GlobalShadows = Lighting.GlobalShadows
			end
			Lighting.GlobalShadows = false
		end)
		for _, obj in ipairs(Workspace:GetDescendants()) do
			if obj:IsA("BasePart") then
				safeSet(function()
					state.savedParts[obj] = state.savedParts[obj] or {}
					if state.savedParts[obj].CastShadow == nil then
						state.savedParts[obj].CastShadow = obj.CastShadow
					end
					obj.CastShadow = false
				end)
			end
		end
		bindDescendantWatcher("shadows", function() return state.toggles.shadows end, function(obj)
			if obj:IsA("BasePart") then
				state.savedParts[obj] = state.savedParts[obj] or {}
				if state.savedParts[obj].CastShadow == nil then
					state.savedParts[obj].CastShadow = obj.CastShadow
				end
				obj.CastShadow = false
			end
		end)
	else
		disconnectKey("shadows")
		if state.savedLighting and state.savedLighting.GlobalShadows ~= nil then
			safeSet(function() Lighting.GlobalShadows = state.savedLighting.GlobalShadows end)
			state.savedLighting.GlobalShadows = nil
		end
		for part, data in pairs(state.savedParts) do
			if data.CastShadow ~= nil then
				safeSet(function()
					if part and part.Parent then part.CastShadow = data.CastShadow end
				end)
				data.CastShadow = nil
			end
		end
	end
end

local function setLowQuality(active)
	state.toggles.lowQual = active
	safeSet(function()
		local renderSettings = settings() and settings().Rendering
		if not renderSettings then return end
		if active then
			if state.savedQuality == nil then
				state.savedQuality = renderSettings.QualityLevel
			end
			renderSettings.QualityLevel = Enum.QualityLevel.Level01
		elseif state.savedQuality ~= nil then
			renderSettings.QualityLevel = state.savedQuality
			state.savedQuality = nil
		end
	end)
end

local function setMeshPrecisionLow(active)
	state.toggles.meshPrec = active
	safeSet(function()
		local renderSettings = settings() and settings().Rendering
		if renderSettings then
			renderSettings.MeshPartDetailLevel = active and Enum.MeshPartDetailLevel.DistanceBased or Enum.MeshPartDetailLevel.Automatic
		end
	end)
end

local function setTerrainOpt(active)
	state.toggles.terrain = active
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	if not terrain then return end
	if active then
		if not state.savedTerrain then
			safeSet(function()
				state.savedTerrain = {
					WaterWaveSize = terrain.WaterWaveSize,
					WaterWaveSpeed = terrain.WaterWaveSpeed,
					WaterReflectance = terrain.WaterReflectance,
					WaterTransparency = terrain.WaterTransparency,
					Decoration = terrain.Decoration
				}
			end)
		end
		safeSet(function()
			terrain.WaterWaveSize = 0
			terrain.WaterWaveSpeed = 0
			terrain.WaterReflectance = 0
			terrain.WaterTransparency = 0.92
			terrain.Decoration = false
		end)
	elseif state.savedTerrain then
		safeSet(function()
			terrain.WaterWaveSize = state.savedTerrain.WaterWaveSize
			terrain.WaterWaveSpeed = state.savedTerrain.WaterWaveSpeed
			terrain.WaterReflectance = state.savedTerrain.WaterReflectance
			terrain.WaterTransparency = state.savedTerrain.WaterTransparency
			terrain.Decoration = state.savedTerrain.Decoration
		end)
		state.savedTerrain = nil
	end
end

local function setCameraCullDistance(active, maxDist)
	maxDist = maxDist or 240
	local key = "camCull_" .. tostring(maxDist)
	state.toggles[key] = active
	disconnectKey(key)
	if active then
		local step = 0
		state.connections[key] = RunService.RenderStepped:Connect(function()
			step = step + 1
			if step % 3 ~= 0 then return end
			local cam = Workspace.CurrentCamera
			if not cam then return end
			local origin = cam.CFrame.Position
			local char = player.Character
			for _, obj in ipairs(Workspace:GetDescendants()) do
				if obj:IsA("BasePart") and (not char or not obj:IsDescendantOf(char)) then
					safeSet(function()
						local dist = (obj.Position - origin).Magnitude
						state.savedParts[obj] = state.savedParts[obj] or {}
						if state.savedParts[obj].LocalTransparencyModifier == nil then
							state.savedParts[obj].LocalTransparencyModifier = obj.LocalTransparencyModifier
						end
						if dist > maxDist then
							obj.LocalTransparencyModifier = 1
						elseif state.savedParts[obj].LocalTransparencyModifier ~= nil then
							obj.LocalTransparencyModifier = state.savedParts[obj].LocalTransparencyModifier
						end
					end)
				end
			end
		end)
	else
		for part, data in pairs(state.savedParts) do
			if data.LocalTransparencyModifier ~= nil then
				safeSet(function()
					if part and part.Parent then part.LocalTransparencyModifier = data.LocalTransparencyModifier end
				end)
				data.LocalTransparencyModifier = nil
			end
		end
	end
end

local function setHideSmallDebris(active)
	state.toggles.hideSmall = active
	disconnectKey("hideSmall")
	local function checkPart(obj)
		if obj:IsA("BasePart") and not obj.Anchored then
			local maxDim = math.max(obj.Size.X, obj.Size.Y, obj.Size.Z)
			if maxDim < 1.2 then
				state.savedParts[obj] = state.savedParts[obj] or {}
				if state.savedParts[obj].LocalTransparencyModifier == nil then
					state.savedParts[obj].LocalTransparencyModifier = obj.LocalTransparencyModifier
				end
				obj.LocalTransparencyModifier = 1
			end
		end
	end
	if active then
		for _, obj in ipairs(Workspace:GetDescendants()) do safeSet(function() checkPart(obj) end) end
		bindDescendantWatcher("hideSmall", function() return state.toggles.hideSmall end, checkPart)
	else
		for part, data in pairs(state.savedParts) do
			if data.LocalTransparencyModifier ~= nil then
				safeSet(function()
					if part and part.Parent then part.LocalTransparencyModifier = data.LocalTransparencyModifier end
				end)
				data.LocalTransparencyModifier = nil
			end
		end
	end
end

local function setDisableSeats(active)
	state.toggles.noSeats = active
	local function toggleSeat(obj, disabled)
		if obj:IsA("Seat") or obj:IsA("VehicleSeat") then
			obj.Disabled = disabled
		end
	end
	if active then
		for _, obj in ipairs(Workspace:GetDescendants()) do safeSet(function() toggleSeat(obj, true) end) end
		bindDescendantWatcher("noSeats", function() return state.toggles.noSeats end, function(obj) toggleSeat(obj, true) end)
	else
		disconnectKey("noSeats")
		for _, obj in ipairs(Workspace:GetDescendants()) do safeSet(function() toggleSeat(obj, false) end) end
	end
end

local function setUnlockFpsCap(active, targetFps)
	state.toggles.fpsCap = active
	if type(setfpscap) == "function" then
		safeSet(function()
			setfpscap(active and (targetFps or 240) or 60)
		end)
	end
end

local function stripPartMaterial(obj)
	if obj:IsA("BasePart") then
		state.savedParts[obj] = state.savedParts[obj] or {}
		if state.savedParts[obj].Material == nil then
			state.savedParts[obj].Material = obj.Material
			state.savedParts[obj].Reflectance = obj.Reflectance
		end
		obj.Material = Enum.Material.SmoothPlastic
		obj.Reflectance = 0
	end
end

local function setSmoothMaterials(active)
	state.toggles.smoothMat = active
	if active then
		for _, obj in ipairs(Workspace:GetDescendants()) do safeSet(function() stripPartMaterial(obj) end) end
		bindDescendantWatcher("smoothMat", function() return state.toggles.smoothMat end, stripPartMaterial)
	else
		disconnectKey("smoothMat")
		for part, data in pairs(state.savedParts) do
			if data.Material ~= nil then
				safeSet(function()
					if part and part.Parent then
						part.Material = data.Material
						part.Reflectance = data.Reflectance
					end
				end)
				data.Material = nil
				data.Reflectance = nil
			end
		end
	end
end

local function stripMeshTexture(obj)
	if obj:IsA("MeshPart") then
		if state.savedMeshes[obj] == nil then state.savedMeshes[obj] = obj.TextureID end
		obj.TextureID = ""
	elseif obj:IsA("SpecialMesh") then
		if state.savedMeshes[obj] == nil then state.savedMeshes[obj] = obj.TextureId end
		obj.TextureId = ""
	end
end

local function setMeshTextures(active)
	state.toggles.meshTex = active
	if active then
		for _, obj in ipairs(Workspace:GetDescendants()) do safeSet(function() stripMeshTexture(obj) end) end
		bindDescendantWatcher("meshTex", function() return state.toggles.meshTex end, stripMeshTexture)
	else
		disconnectKey("meshTex")
		for mesh, tex in pairs(state.savedMeshes) do
			safeSet(function()
				if mesh and mesh.Parent then
					if mesh:IsA("MeshPart") then mesh.TextureID = tex
					elseif mesh:IsA("SpecialMesh") then mesh.TextureId = tex end
				end
			end)
		end
		state.savedMeshes = {}
	end
end

local function stripDecal(obj)
	if obj:IsA("Decal") or obj:IsA("Texture") then
		table.insert(state.savedDecals, { Instance = obj, Parent = obj.Parent })
		obj.Parent = nil
	end
end

local function setDecals(active)
	state.toggles.decals = active
	if active then
		state.savedDecals = {}
		for _, obj in ipairs(Workspace:GetDescendants()) do safeSet(function() stripDecal(obj) end) end
		bindDescendantWatcher("decals", function() return state.toggles.decals end, stripDecal)
	else
		disconnectKey("decals")
		for _, item in ipairs(state.savedDecals) do
			safeSet(function()
				if item.Instance and item.Parent and item.Parent.Parent then
					item.Instance.Parent = item.Parent
				end
			end)
		end
		state.savedDecals = {}
	end
end

local function setOtherAccessories(active)
	state.toggles.otherAcc = active
	local function cleanChar(char)
		if not char or char == player.Character then return end
		for _, item in ipairs(char:GetChildren()) do
			if item:IsA("Accessory") then
				item.Parent = active and nil or char
			end
		end
	end
	if active then
		for _, plr in ipairs(Players:GetPlayers()) do safeSet(function() cleanChar(plr.Character) end) end
		disconnectKey("otherAcc")
		state.connections.otherAcc = Workspace.DescendantAdded:Connect(function(obj)
			if state.toggles.otherAcc and obj:IsA("Accessory") then
				local char = obj.Parent
				if char and char ~= player.Character and Players:GetPlayerFromCharacter(char) then
					safeSet(function() obj.Parent = nil end)
				end
			end
		end)
	else
		disconnectKey("otherAcc")
	end
end

local function setOtherAnimations(active)
	state.toggles.otherAnim = active
	disconnectKey("otherAnim")
	if active then
		state.connections.otherAnim = RunService.Heartbeat:Connect(function()
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr ~= player and plr.Character then
					safeSet(function()
						local hum = plr.Character:FindFirstChildOfClass("Humanoid")
						local animator = hum and hum:FindFirstChildOfClass("Animator")
						if animator then
							for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
								track:Stop(0)
							end
						end
					end)
				end
			end
		end)
	end
end

local function setStripClothing(active)
	state.toggles.stripCloth = active
	local function cleanClothing(char)
		if not char then return end
		for _, item in ipairs(char:GetChildren()) do
			if item:IsA("Shirt") or item:IsA("Pants") or item:IsA("ShirtGraphic") then
				item.Parent = active and nil or char
			end
		end
	end
	if active then
		for _, plr in ipairs(Players:GetPlayers()) do safeSet(function() cleanClothing(plr.Character) end) end
		disconnectKey("stripCloth")
		state.connections.stripCloth = Workspace.DescendantAdded:Connect(function(obj)
			if state.toggles.stripCloth and (obj:IsA("Shirt") or obj:IsA("Pants") or obj:IsA("ShirtGraphic")) then
				safeSet(function() obj.Parent = nil end)
			end
		end)
	else
		disconnectKey("stripCloth")
	end
end

local function isPostEffect(obj)
	return obj:IsA("BloomEffect")
		or obj:IsA("SunRaysEffect")
		or obj:IsA("DepthOfFieldEffect")
		or obj:IsA("ColorCorrectionEffect")
		or obj:IsA("BlurEffect")
end

local function setPostEffects(active)
	state.toggles.postEffects = active
	if active then
		for _, obj in ipairs(Lighting:GetDescendants()) do
			if isPostEffect(obj) then
				safeSet(function()
					if state.savedPostEffects[obj] == nil then state.savedPostEffects[obj] = obj.Enabled end
					obj.Enabled = false
				end)
			end
		end
	else
		for obj, prev in pairs(state.savedPostEffects) do
			safeSet(function()
				if obj and obj.Parent then obj.Enabled = prev end
			end)
		end
		state.savedPostEffects = {}
	end
end

local function setAtmosphereFog(active)
	state.toggles.fog = active
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if active then
		state.savedLighting = state.savedLighting or {}
		safeSet(function()
			if state.savedLighting.FogEnd == nil then
				state.savedLighting.FogEnd = Lighting.FogEnd
				state.savedLighting.FogStart = Lighting.FogStart
			end
			Lighting.FogEnd = 1000000
			Lighting.FogStart = 1000000
		end)
		if atmo then
			safeSet(function()
				if state.savedAtmoDensity == nil then state.savedAtmoDensity = atmo.Density end
				atmo.Density = 0
			end)
		end
	else
		if state.savedLighting and state.savedLighting.FogEnd ~= nil then
			safeSet(function()
				Lighting.FogEnd = state.savedLighting.FogEnd
				Lighting.FogStart = state.savedLighting.FogStart
			end)
			state.savedLighting.FogEnd = nil
			state.savedLighting.FogStart = nil
		end
		if atmo and state.savedAtmoDensity ~= nil then
			safeSet(function() atmo.Density = state.savedAtmoDensity end)
			state.savedAtmoDensity = nil
		end
	end
end

local function setEnvironmentLight(active)
	state.toggles.envLight = active
	if active then
		state.savedLighting = state.savedLighting or {}
		safeSet(function()
			if state.savedLighting.EnvironmentDiffuseScale == nil then
				state.savedLighting.EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale
				state.savedLighting.EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale
			end
			Lighting.EnvironmentDiffuseScale = 0
			Lighting.EnvironmentSpecularScale = 0
		end)
	elseif state.savedLighting and state.savedLighting.EnvironmentDiffuseScale ~= nil then
		safeSet(function()
			Lighting.EnvironmentDiffuseScale = state.savedLighting.EnvironmentDiffuseScale
			Lighting.EnvironmentSpecularScale = state.savedLighting.EnvironmentSpecularScale
		end)
		state.savedLighting.EnvironmentDiffuseScale = nil
		state.savedLighting.EnvironmentSpecularScale = nil
	end
end

local function setPointSpotLights(active)
	state.toggles.localLights = active
	local function toggleLight(obj, disable)
		if obj:IsA("PointLight") or obj:IsA("SpotLight") or obj:IsA("SurfaceLight") then
			if disable then
				if state.savedLights[obj] == nil then state.savedLights[obj] = obj.Enabled end
				obj.Enabled = false
			elseif state.savedLights[obj] ~= nil then
				obj.Enabled = state.savedLights[obj]
			end
		end
	end
	if active then
		for _, obj in ipairs(Workspace:GetDescendants()) do safeSet(function() toggleLight(obj, true) end) end
		bindDescendantWatcher("localLights", function() return state.toggles.localLights end, function(obj) toggleLight(obj, true) end)
	else
		disconnectKey("localLights")
		for obj, prev in pairs(state.savedLights) do
			safeSet(function()
				if obj and obj.Parent then obj.Enabled = prev end
			end)
		end
		state.savedLights = {}
	end
end

local function getCurrentPingMs()
	local pingMs = nil
	pcall(function()
		local perf = Stats:FindFirstChild("PerformanceStats")
		local pingStat = perf and perf:FindFirstChild("Ping")
		if pingStat and pingStat.GetValue then
			pingMs = pingStat:GetValue()
		end
	end)
	if not pingMs then
		pcall(function()
			pingMs = player:GetNetworkPing() * 1000
		end)
	end
	return pingMs and math.floor(pingMs + 0.5) or nil
end

local function getMemoryMb()
	local mem = nil
	pcall(function()
		mem = Stats:GetTotalMemoryUsageMb()
	end)
	return mem and math.floor(mem + 0.5) or nil
end

local function setNetworkTickLite(active)
	state.toggles.netLite = active
	disconnectKey("netLite")
	if active then
		safeSet(function()
			if settings() and settings().Network then
				settings().Network.IncomingReplicationLag = 0
			end
		end)
		state.connections.netLite = RunService.Heartbeat:Connect(function() end)
	end
end

local function setLowFovBoost(active)
	state.toggles.lowFov = active
	local cam = Workspace.CurrentCamera
	if not cam then return end
	if active then
		if state.savedFov == nil then state.savedFov = cam.FieldOfView end
		cam.FieldOfView = 62
	elseif state.savedFov ~= nil then
		cam.FieldOfView = state.savedFov
		state.savedFov = nil
	end
end

local function setMuteWorldSounds(active)
	state.toggles.muteAudio = active
	if active then
		for _, obj in ipairs(Workspace:GetDescendants()) do
			if obj:IsA("Sound") then
				safeSet(function()
					if state.savedSounds[obj] == nil then state.savedSounds[obj] = obj.Volume end
					obj.Volume = 0
				end)
			end
		end
		bindDescendantWatcher("muteAudio", function() return state.toggles.muteAudio end, function(obj)
			if obj:IsA("Sound") then
				if state.savedSounds[obj] == nil then state.savedSounds[obj] = obj.Volume end
				obj.Volume = 0
			end
		end)
	else
		disconnectKey("muteAudio")
		for snd, vol in pairs(state.savedSounds) do
			safeSet(function()
				if snd and snd.Parent then snd.Volume = vol end
			end)
		end
		state.savedSounds = {}
	end
end

local function setGuisClean(active)
	state.toggles.guiClean = active
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then return end
	if active then
		state.savedGuis = {}
		for _, gui in ipairs(pg:GetChildren()) do
			if gui:IsA("ScreenGui") and gui.Name ~= "MarsOptimizerUI" then
				safeSet(function()
					state.savedGuis[gui] = gui.Enabled
					gui.Enabled = false
				end)
			end
		end
	else
		for gui, prev in pairs(state.savedGuis) do
			safeSet(function()
				if gui and gui.Parent then gui.Enabled = prev end
			end)
		end
		state.savedGuis = {}
	end
end

local function setUltraPreset(active)
	state.toggles.ultra = active
	local list = {
		"removeSky", "particles", "shadows", "postEffects", "fog",
		"envLight", "smoothMat", "meshTex", "decals", "terrain", "lowQual", "localLights"
	}
	for _, id in ipairs(list) do
		if state.toggleSetters[id] then
			state.toggleSetters[id](active, true)
		end
	end
end

-- =========================================================================
-- FUNÇÕES EXTRAS DE DESEMPENHO EXTREMO PARA MAPAS PESADOS
-- =========================================================================
local function applyExtraRule(id, active, mode, val)
	state.toggles[id] = active
	local key = "ex_" .. id
	disconnectKey(key)

	local function runOnObj(obj, on)
		if mode == "hideEffectClass" and obj:IsA(val) then
			if on then
				if state.savedParticles[obj] == nil then state.savedParticles[obj] = obj.Enabled end
				obj.Enabled = false
			elseif state.savedParticles[obj] ~= nil then
				obj.Enabled = state.savedParticles[obj]
				state.savedParticles[obj] = nil
			end
		elseif mode == "unanchoredHide" and obj:IsA("BasePart") and not obj.Anchored then
			local char = player.Character
			if not char or not obj:IsDescendantOf(char) then
				state.savedParts[obj] = state.savedParts[obj] or {}
				if on then
					if state.savedParts[obj].LocalTransparencyModifier == nil then
						state.savedParts[obj].LocalTransparencyModifier = obj.LocalTransparencyModifier
					end
					obj.LocalTransparencyModifier = 1
				elseif state.savedParts[obj].LocalTransparencyModifier ~= nil then
					obj.LocalTransparencyModifier = state.savedParts[obj].LocalTransparencyModifier
					state.savedParts[obj].LocalTransparencyModifier = nil
				end
			end
		elseif mode == "anchoredSimplify" and obj:IsA("BasePart") and obj.Anchored then
			state.savedParts[obj] = state.savedParts[obj] or {}
			if on then
				if state.savedParts[obj].Material == nil then
					state.savedParts[obj].Material = obj.Material
					state.savedParts[obj].Reflectance = obj.Reflectance
					state.savedParts[obj].CastShadow = obj.CastShadow
				end
				obj.Material = Enum.Material.SmoothPlastic
				obj.Reflectance = 0
				obj.CastShadow = false
			elseif state.savedParts[obj].Material ~= nil then
				obj.Material = state.savedParts[obj].Material
				obj.Reflectance = state.savedParts[obj].Reflectance
				obj.CastShadow = state.savedParts[obj].CastShadow
				state.savedParts[obj].Material = nil
			end
		elseif mode == "disableCanTouch" and obj:IsA("BasePart") then
			state.savedParts[obj] = state.savedParts[obj] or {}
			if on then
				if state.savedParts[obj].CanTouch == nil then state.savedParts[obj].CanTouch = obj.CanTouch end
				obj.CanTouch = false
			elseif state.savedParts[obj].CanTouch ~= nil then
				obj.CanTouch = state.savedParts[obj].CanTouch
				state.savedParts[obj].CanTouch = nil
			end
		elseif mode == "disableCanQuery" and obj:IsA("BasePart") then
			state.savedParts[obj] = state.savedParts[obj] or {}
			if on then
				if state.savedParts[obj].CanQuery == nil then state.savedParts[obj].CanQuery = obj.CanQuery end
				obj.CanQuery = false
			elseif state.savedParts[obj].CanQuery ~= nil then
				obj.CanQuery = state.savedParts[obj].CanQuery
				state.savedParts[obj].CanQuery = nil
			end
		elseif mode == "zeroReflectance" and obj:IsA("BasePart") then
			state.savedParts[obj] = state.savedParts[obj] or {}
			if on then
				if state.savedParts[obj].Reflectance == nil then state.savedParts[obj].Reflectance = obj.Reflectance end
				obj.Reflectance = 0
			elseif state.savedParts[obj].Reflectance ~= nil then
				obj.Reflectance = state.savedParts[obj].Reflectance
				state.savedParts[obj].Reflectance = nil
			end
		elseif mode == "materialOverride" and obj:IsA("BasePart") then
			state.savedParts[obj] = state.savedParts[obj] or {}
			if on then
				if state.savedParts[obj].Material == nil then state.savedParts[obj].Material = obj.Material end
				obj.Material = val
			elseif state.savedParts[obj].Material ~= nil then
				obj.Material = state.savedParts[obj].Material
				state.savedParts[obj].Material = nil
			end
		elseif mode == "hideBillboardGui" and (obj:IsA("BillboardGui") or obj:IsA("SurfaceGui")) then
			if on then
				if state.savedGuis[obj] == nil then state.savedGuis[obj] = obj.Enabled end
				obj.Enabled = false
			elseif state.savedGuis[obj] ~= nil then
				obj.Enabled = state.savedGuis[obj]
				state.savedGuis[obj] = nil
			end
		end
	end

	if active then
		for _, obj in ipairs(Workspace:GetDescendants()) do
			safeSet(function() runOnObj(obj, true) end)
		end
		bindDescendantWatcher(key, function() return state.toggles[id] end, function(obj) runOnObj(obj, true) end)
	else
		for obj, _ in pairs(state.savedParts) do
			safeSet(function() if obj and obj.Parent then runOnObj(obj, false) end end)
		end
		for obj, _ in pairs(state.savedParticles) do
			safeSet(function() if obj and obj.Parent then runOnObj(obj, false) end end)
		end
		for obj, _ in pairs(state.savedGuis) do
			safeSet(function() if obj and obj.Parent then runOnObj(obj, false) end end)
		end
	end
end

-- =========================================================================
-- FASTFLAGS HELPER
-- =========================================================================
local function parseFlagValue(raw)
	local lower = string.lower(tostring(raw)):gsub("^%s+", ""):gsub("%s+$", "")
	if lower == "true" then return true end
	if lower == "false" then return false end
	local num = tonumber(lower)
	if num ~= nil then return num end
	return raw
end

local function tryApplyFlag(name, rawValue)
	local parsed = parseFlagValue(rawValue)
	local applied = false
	if type(setfflag) == "function" then
		local ok = pcall(function() setfflag(tostring(name), tostring(rawValue)) end)
		if ok then applied = true end
	end
	if string.find(string.lower(name), "fps") and tonumber(parsed) and type(setfpscap) == "function" then
		local ok = pcall(function() setfpscap(tonumber(parsed)) end)
		if ok then applied = true end
	end
	return applied
end

local function exportFlagsAsJson()
	local entries = {}
	for _, flag in ipairs(state.fflags) do
		if flag.Enabled then
			table.insert(entries, string.format('  "%s": "%s"', tostring(flag.Name), tostring(flag.Value)))
		end
	end
	if #entries == 0 then return "{}" end
	return "{\n" .. table.concat(entries, ",\n") .. "\n}"
end

-- =========================================================================
-- DRAG HELPER & ÍCONE PLANETA
-- =========================================================================
local function makeWindowDraggable(handleObject, targetObject)
	local dragging = false
	local dragInput = nil
	local dragStart = nil
	local startPos = nil

	local function update(input)
		local delta = input.Position - dragStart
		targetObject.Position = UDim2.new(
			startPos.X.Scale,
			startPos.X.Offset + delta.X,
			startPos.Y.Scale,
			startPos.Y.Offset + delta.Y
		)
	end

	handleObject.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = targetObject.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then dragging = false end
			end)
		end
	end)

	handleObject.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			dragInput = input
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if input == dragInput and dragging then update(input) end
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

	local px = 2
	for r = 1, #grid do
		local rowStr = grid[r]
		for c = 1, #rowStr do
			if string.sub(rowStr, c, c) == "#" then
				local dot = Instance.new("Frame")
				dot.Size = UDim2.new(0, px, 0, px)
				dot.Position = UDim2.new(0, (c - 1) * px, 0, (r - 1) * px)
				dot.BackgroundColor3 = Color3.fromRGB(245, 246, 255)
				dot.BorderSizePixel = 0
				dot.Parent = holder
			end
		end
	end

	local ringCoords = {
		{1, 8}, {2, 7}, {3, 6}, {4, 5}, {5, 4}, {6, 3}, {7, 2}, {8, 1},
		{2, 9}, {3, 8}, {8, 3}, {9, 2}
	}
	for _, coord in ipairs(ringCoords) do
		local ringDot = Instance.new("Frame")
		ringDot.Size = UDim2.new(0, px, 0, px)
		ringDot.Position = UDim2.new(0, (coord[2] - 1) * px, 0, (coord[1] - 1) * px)
		ringDot.BackgroundColor3 = Color3.fromRGB(190, 200, 255)
		ringDot.BorderSizePixel = 0
		ringDot.Parent = holder
	end
end

-- =========================================================================
-- INTERFACE
-- =========================================================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "MarsOptimizerUI"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 999999
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = uiParent

local islandClosedSize = UDim2.new(0, 202, 0, 40)
local islandActiveSize = UDim2.new(0, 218, 0, 44)
local islandFixedPos = UDim2.new(0.5, -101, 0, 14)
local islandActivePos = UDim2.new(0.5, -109, 0, 14)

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
islandScale.Scale = 1

local planetBadge = Instance.new("Frame")
planetBadge.Name = "PlanetBadge"
planetBadge.Size = UDim2.new(0, 28, 0, 28)
planetBadge.Position = UDim2.new(0, 6, 0.5, -14)
planetBadge.BackgroundColor3 = Color3.fromRGB(72, 68, 224)
planetBadge.BorderSizePixel = 0
planetBadge.Parent = island
Instance.new("UICorner", planetBadge).CornerRadius = UDim.new(1, 0)
buildPlanetIcon(planetBadge)

local islandTitle = Instance.new("TextLabel")
islandTitle.Size = UDim2.new(0, 122, 1, 0)
islandTitle.Position = UDim2.new(0, 41, 0, 0)
islandTitle.BackgroundTransparency = 1
islandTitle.Text = "Mars Optimizer"
islandTitle.TextColor3 = Color3.fromRGB(246, 247, 252)
islandTitle.TextSize = 12
islandTitle.Font = Enum.Font.GothamBold
islandTitle.TextXAlignment = Enum.TextXAlignment.Left
islandTitle.Parent = island

local islandTag = Instance.new("TextLabel")
islandTag.Size = UDim2.new(0, 28, 1, 0)
islandTag.Position = UDim2.new(1, -34, 0, 0)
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
makeWindowDraggable(topBar, mainFrame)

local titleText = Instance.new("TextLabel")
titleText.Size = UDim2.new(0.56, 0, 1, 0)
titleText.Position = UDim2.new(0, 12, 0, 0)
titleText.BackgroundTransparency = 1
titleText.Text = "Mars Optimizer V2+  ·  Créditos: Dax"
titleText.TextColor3 = Color3.fromRGB(240, 240, 246)
titleText.TextSize = 12
titleText.Font = Enum.Font.GothamBold
titleText.TextXAlignment = Enum.TextXAlignment.Left
titleText.Parent = topBar

local optBadge = Instance.new("TextLabel")
optBadge.Size = UDim2.new(0, 64, 0, 20)
optBadge.Position = UDim2.new(1, -240, 0.5, -10)
optBadge.BackgroundColor3 = Color3.fromRGB(26, 26, 36)
optBadge.Text = "OPTS: 0"
optBadge.TextColor3 = Color3.fromRGB(185, 190, 255)
optBadge.TextSize = 10
optBadge.Font = Enum.Font.GothamBold
optBadge.Parent = topBar
Instance.new("UICorner", optBadge).CornerRadius = UDim.new(0, 6)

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
	local frames = 0
	local elapsed = 0
	RunService.RenderStepped:Connect(function(dt)
		frames = frames + 1
		elapsed = elapsed + dt
		if elapsed >= 0.5 then
			local avgFps = math.floor((frames / elapsed) + 0.5)
			fpsBadge.Text = "FPS: " .. tostring(avgFps)
			local ping = getCurrentPingMs()
			pingBadge.Text = ping and ("PING: " .. tostring(ping) .. "ms") or "PING: N/A"
			frames = 0
			elapsed = 0
		end
	end)
end

local body = Instance.new("Frame")
body.Size = UDim2.new(1, 0, 1, -32)
body.Position = UDim2.new(0, 0, 0, 32)
body.BackgroundTransparency = 1
body.Parent = mainFrame

local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.new(0, 170, 1, 0)
sidebar.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
sidebar.BorderSizePixel = 0
sidebar.Parent = body

local searchBox = Instance.new("TextBox")
searchBox.Size = UDim2.new(1, -16, 0, 28)
searchBox.Position = UDim2.new(0, 8, 0, 8)
searchBox.BackgroundColor3 = Color3.fromRGB(23, 23, 28)
searchBox.PlaceholderText = "Search tab or function..."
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
contentArea.Size = UDim2.new(1, -170, 1, 0)
contentArea.Position = UDim2.new(0, 170, 0, 0)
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
pageTitle.Text = "FPS Boost"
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
		TweenService:Create(data.button, TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
			BackgroundColor3 = isSel and Color3.fromRGB(32, 32, 42) or Color3.fromRGB(16, 16, 20)
		}):Play()
		data.indicator.Visible = isSel
		data.label.TextColor3 = isSel and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(185, 185, 196)
	end
end

local function createTab(name, keywords)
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
	tabs[name] = {
		button = btn,
		indicator = indicator,
		label = lbl,
		page = page,
		keywords = string.lower(name .. " " .. (keywords or "")),
		items = {}
	}
	return page, tabs[name]
end

local function createSectionCard(parentPage, title)
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 0, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = Color3.fromRGB(19, 19, 24)
	card.Parent = parentPage
	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 8)

	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, -16, 0, 26)
	header.Position = UDim2.new(0, 8, 0, 2)
	header.BackgroundTransparency = 1
	header.Text = title
	header.TextColor3 = Color3.fromRGB(235, 235, 242)
	header.TextSize = 11
	header.Font = Enum.Font.GothamBold
	header.Parent = card

	local container = Instance.new("Frame")
	container.Size = UDim2.new(1, -12, 0, 0)
	container.Position = UDim2.new(0, 6, 0, 32)
	container.AutomaticSize = Enum.AutomaticSize.Y
	container.BackgroundTransparency = 1
	container.Parent = card

	Instance.new("UIListLayout", container).Padding = UDim.new(0, 5)
	Instance.new("UIPadding", card).PaddingBottom = UDim.new(0, 8)
	return container
end

local function addToggle(tabData, container, id, text, callback)
	state.optionCount = state.optionCount + 1
	optBadge.Text = "OPTS: " .. tostring(state.optionCount)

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

	local switchBg = Instance.new("TextButton")
	switchBg.Size = UDim2.new(0, 36, 0, 18)
	switchBg.Position = UDim2.new(1, -44, 0.5, -9)
	switchBg.BackgroundColor3 = Color3.fromRGB(42, 42, 50)
	switchBg.Text = ""
	switchBg.AutoButtonColor = false
	switchBg.Parent = row
	Instance.new("UICorner", switchBg).CornerRadius = UDim.new(1, 0)

	local knob = Instance.new("Frame")
	knob.Size = UDim2.new(0, 14, 0, 14)
	knob.Position = UDim2.new(0, 2, 0.5, -7)
	knob.BackgroundColor3 = Color3.fromRGB(165, 165, 178)
	knob.Parent = switchBg
	Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

	local current = false
	local function setState(val, runCallback)
		current = val
		state.toggles[id] = val
		TweenService:Create(switchBg, TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
			BackgroundColor3 = val and Color3.fromRGB(108, 112, 240) or Color3.fromRGB(42, 42, 50)
		}):Play()
		TweenService:Create(knob, TweenInfo.new(0.26, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
			Position = val and UDim2.new(1, -16, 0.5, -7) or UDim2.new(0, 2, 0.5, -7),
			BackgroundColor3 = val and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(165, 165, 178)
		}):Play()
		if runCallback and callback then
			safeSet(function() callback(val) end)
		end
	end

	state.toggleSetters[id] = setState
	switchBg.MouseButton1Click:Connect(function() setState(not current, true) end)
	table.insert(tabData.items, string.lower(text))
end

local function addActionButton(tabData, container, text, callback)
	state.optionCount = state.optionCount + 1
	optBadge.Text = "OPTS: " .. tostring(state.optionCount)

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 28)
	btn.BackgroundColor3 = Color3.fromRGB(28, 28, 35)
	btn.Text = text
	btn.TextColor3 = Color3.fromRGB(238, 238, 246)
	btn.TextSize = 11
	btn.Font = Enum.Font.GothamMedium
	btn.Parent = container
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

	btn.MouseButton1Click:Connect(function() safeSet(callback) end)
	table.insert(tabData.items, string.lower(text))
end

-- =========================================================================
-- ABAS ORIGINAIS + NOVAS CENTENAS DE OPÇÕES + ABAS EXTRAS
-- =========================================================================
local pFps, tFps = createTab("FPS Boost", "fps boost ultra clean render desempenho")
do
	local s1 = createSectionCard(pFps, "Core FPS & Render")
	addToggle(tFps, s1, "ultra", "Ultra FPS Clean Mode (All Visual Boosts)", setUltraPreset)
	addToggle(tFps, s1, "removeSky", "Remove Sky (Hide Skybox & Auto-Block)", setRemoveSky)
	addToggle(tFps, s1, "lowQual", "Force Lowest Render Quality (Level 01)", setLowQuality)
	addToggle(tFps, s1, "meshPrec", "Distance-Based Mesh Detail LOD", setMeshPrecisionLow)
	addToggle(tFps, s1, "particles", "Disable Particles, Trails & Beams", setParticles)
	addToggle(tFps, s1, "shadows", "Disable Global & Part Shadows", setShadows)
	addToggle(tFps, s1, "terrain", "Optimize Water Waves & Terrain Decor", setTerrainOpt)

	local s2 = createSectionCard(pFps, "Culling & World Load")
	addToggle(tFps, s2, "camCull", "Cull Far Parts Beyond 240 Studs", function(v) setCameraCullDistance(v, 240) end)
	addToggle(tFps, s2, "hideSmall", "Hide Small Unanchored Debris (<1.2 Studs)", setHideSmallDebris)
	addToggle(tFps, s2, "noSeats", "Disable Seat & VehicleSeat Triggers", setDisableSeats)
	addToggle(tFps, s2, "fpsCap", "Unlock / Target High FPS Cap (240)", function(v) setUnlockFpsCap(v, 240) end)
	addToggle(tFps, s2, "lowFov", "Compact Performance FOV (62)", setLowFovBoost)

	local sCull = createSectionCard(pFps, "Heavy Map Distance Culling (30)")
	for d = 40, 620, 20 do
		local id = "cull_d_" .. d
		addToggle(tFps, sCull, id, "Cull Parts Beyond " .. tostring(d) .. " Studs", function(v)
			setCameraCullDistance(v, d)
		end)
	end

	local sFpsCaps = createSectionCard(pFps, "FPS Cap Targets (18)")
	local capList = { 30, 45, 60, 75, 90, 100, 120, 144, 165, 180, 200, 220, 240, 260, 288, 300, 360, 500 }
	for _, fpsVal in ipairs(capList) do
		addActionButton(tFps, sFpsCaps, "Apply FPS Cap: " .. tostring(fpsVal), function()
			setUnlockFpsCap(true, fpsVal)
		end)
	end
end

local pTex, tTex = createTab("Textures & Items", "texturas materiais decals mesh itens roupas")
do
	local s1 = createSectionCard(pTex, "Parts, Meshes & Decals")
	addToggle(tTex, s1, "smoothMat", "Convert Materials -> SmoothPlastic", setSmoothMaterials)
	addToggle(tTex, s1, "meshTex", "Strip MeshPart & SpecialMesh Textures", setMeshTextures)
	addToggle(tTex, s1, "decals", "Remove Decals & Surface Textures", setDecals)

	local s2 = createSectionCard(pTex, "Players & Items")
	addToggle(tTex, s2, "otherAcc", "Hide Other Players' Accessories", setOtherAccessories)
	addToggle(tTex, s2, "otherAnim", "Stop Other Players' Animations", setOtherAnimations)
	addToggle(tTex, s2, "stripCloth", "Remove Character Shirts & Pants", setStripClothing)

	local mats = {
		"SmoothPlastic", "Plastic", "Neon", "Glass", "Wood", "WoodPlanks", "Slate", "Concrete",
		"CorrodedMetal", "DiamondPlate", "Foil", "Grass", "Ice", "Marble", "Granite", "Brick",
		"Sand", "Sandstone", "Rock", "Cobblestone", "Fabric", "Metal", "Pebble", "Snow",
		"Mud", "Ground", "LeafyGrass", "Cardboard", "Carpet", "CeramicTiles", "ClayRoofTiles",
		"RoofShingles", "Limestone", "Pavement", "Asphalt", "CrackedLava", "Glacier", "Basalt"
	}
	local sMats = createSectionCard(pTex, "World Material Overrides (" .. tostring(#mats) .. ")")
	for idx, mName in ipairs(mats) do
		local enumM = Enum.Material[mName]
		if enumM then
			addToggle(tTex, sMats, "m_ovr_" .. idx, "Force World Material -> " .. mName, function(v)
				applyExtraRule("m_ovr_" .. idx, v, "materialOverride", enumM)
			end)
		end
	end
end

local pLight, tLight = createTab("Lighting & FX", "brilho luzes bloom fog atmosfera ceu")
do
	local s1 = createSectionCard(pLight, "Post-Processing & Atmosphere")
	addToggle(tLight, s1, "removeSky_l", "Remove Sky (Hide Skybox)", setRemoveSky)
	addToggle(tLight, s1, "postEffects", "Disable Bloom, Blur, SunRays & DOF", setPostEffects)
	addToggle(tLight, s1, "fog", "Clear Fog & Atmosphere Density", setAtmosphereFog)
	addToggle(tLight, s1, "envLight", "Disable Diffuse & Specular Light", setEnvironmentLight)
	addToggle(tLight, s1, "localLights", "Disable Point, Spot & Surface Lights", setPointSpotLights)

	local s2 = createSectionCard(pLight, "Quick Lighting Presets")
	addActionButton(tLight, s2, "Set Bright Noon Lighting (ClockTime 14)", function()
		Lighting.ClockTime = 14
	end)
	addActionButton(tLight, s2, "Set Flat Neutral Brightness (1.5)", function()
		Lighting.Brightness = 1.5
	end)

	local sClock = createSectionCard(pLight, "ClockTime Presets (24)")
	for h = 0, 23 do
		addActionButton(tLight, sClock, "Set ClockTime: " .. string.format("%02d:00", h), function()
			Lighting.ClockTime = h
		end)
	end
end

local pHeavy, tHeavy = createTab("Heavy Map Boost", "mapa pesado lag fps extremo particulas fisica")
do
	local fxClasses = {
		{ "ParticleEmitter", "Kill All ParticleEmitters" },
		{ "Trail", "Kill All Motion Trails" },
		{ "Beam", "Kill All Beams" },
		{ "Smoke", "Kill All Smoke Effects" },
		{ "Fire", "Kill All Fire Effects" },
		{ "Sparkles", "Kill All Sparkles" },
		{ "PointLight", "Kill All PointLights" },
		{ "SpotLight", "Kill All SpotLights" },
		{ "SurfaceLight", "Kill All SurfaceLights" },
		{ "Decal", "Hide All Decals" },
		{ "Texture", "Hide All Textures" }
	}
	local sFx = createSectionCard(pHeavy, "Heavy VFX & Light Killers (" .. tostring(#fxClasses) .. ")")
	for i, item in ipairs(fxClasses) do
		addToggle(tHeavy, sFx, "fx_k_" .. i, item[2], function(v)
			applyExtraRule("fx_k_" .. i, v, "hideEffectClass", item[1])
		end)
	end

	local sPhys = createSectionCard(pHeavy, "Physics & Map Optimization (32)")
	addToggle(tHeavy, sPhys, "unanch_hide_all", "Hide Unanchored World Parts", function(v)
		applyExtraRule("unanch_hide_all", v, "unanchoredHide", true)
	end)
	addToggle(tHeavy, sPhys, "anch_simplify_all", "Simplify Anchored Map Geometry", function(v)
		applyExtraRule("anch_simplify_all", v, "anchoredSimplify", true)
	end)
	addToggle(tHeavy, sPhys, "no_cantouch", "Disable CanTouch on World Parts", function(v)
		applyExtraRule("no_cantouch", v, "disableCanTouch", true)
	end)
	addToggle(tHeavy, sPhys, "no_canquery", "Disable CanQuery on World Parts", function(v)
		applyExtraRule("no_canquery", v, "disableCanQuery", true)
	end)
	addToggle(tHeavy, sPhys, "no_reflect", "Zero Reflectance on All Parts", function(v)
		applyExtraRule("no_reflect", v, "zeroReflectance", true)
	end)
	addToggle(tHeavy, sPhys, "hide_billboards", "Disable BillboardGui & SurfaceGui", function(v)
		applyExtraRule("hide_billboards", v, "hideBillboardGui", true)
	end)

	for step = 1, 26 do
		local fovVal = 40 + (step * 2)
		addToggle(tHeavy, sPhys, "fov_step_" .. step, "Extreme FPS FOV Lock: " .. tostring(fovVal), function(v)
			local cam = Workspace.CurrentCamera
			if cam then
				if v then
					if state.savedFov == nil then state.savedFov = cam.FieldOfView end
					cam.FieldOfView = fovVal
				elseif state.savedFov ~= nil then
					cam.FieldOfView = state.savedFov
					state.savedFov = nil
				end
			end
		end)
	end
end

local pWorld, tWorld = createTab("World & Terrain", "terreno agua decoracao fisica colisoes")
do
	local sT = createSectionCard(pWorld, "Terrain & Water Tuning (16)")
	addToggle(tWorld, sT, "terr_opt_extra", "Disable Terrain Decoration & Waves", setTerrainOpt)
	addToggle(tWorld, sT, "terr_flat_water", "Flat Water Transparency (0.95)", function(v)
		local tr = Workspace:FindFirstChildOfClass("Terrain")
		if tr then tr.WaterTransparency = v and 0.95 or 0.5 end
	end)
	for w = 0, 12 do
		local waveVal = w * 0.1
		addActionButton(tWorld, sT, "Set WaterWaveSize: " .. string.format("%.1f", waveVal), function()
			local tr = Workspace:FindFirstChildOfClass("Terrain")
			if tr then tr.WaterWaveSize = waveVal end
		end)
	end

	local sW = createSectionCard(pWorld, "World Interaction & Geometry (12)")
	addToggle(tWorld, sW, "w_no_seats", "Disable All Seats & VehicleSeats", setDisableSeats)
	addToggle(tWorld, sW, "w_no_shadows", "Disable All Part Shadows", setShadows)
	addToggle(tWorld, sW, "w_small_debris", "Hide Small Debris (<1.2 Studs)", setHideSmallDebris)
	for r = 1, 9 do
		local dist = r * 50
		addToggle(tWorld, sW, "w_cull_" .. r, "Dynamic Cull Beyond " .. tostring(dist) .. " Studs", function(v)
			setCameraCullDistance(v, dist)
		end)
	end
end

local pPresets, tPresets = createTab("Extreme Presets", "preset extremo perfil rapido fps maximo")
do
	local sP = createSectionCard(pPresets, "One-Tap Heavy Map Profiles")
	addActionButton(tPresets, sP, "Activate Heavy Map FPS Boost (Sky + FX + Smooth + LowQual)", function()
		setRemoveSky(true)
		setParticles(true)
		setShadows(true)
		setPostEffects(true)
		setAtmosphereFog(true)
		setEnvironmentLight(true)
		setSmoothMaterials(true)
		setMeshTextures(true)
		setDecals(true)
		setTerrainOpt(true)
		setLowQuality(true)
	end)
	addActionButton(tPresets, sP, "Activate Competitive / Low-Lag View (FOV 70 + No FX)", function()
		setRemoveSky(true)
		setParticles(true)
		setPostEffects(true)
		setAtmosphereFog(true)
		local cam = Workspace.CurrentCamera
		if cam then cam.FieldOfView = 70 end
	end)
	addActionButton(tPresets, sP, "Restore All Optimizations & Toggles", function()
		for id, setter in pairs(state.toggleSetters) do
			if state.toggles[id] then
				setter(false, true)
			end
		end
		if state.toggles.removeSky then
			setRemoveSky(false)
		end
	end)
end

local pPing, tPing = createTab("Ping & Network", "ping rede net lag memoria fps")
do
	local sDiag = createSectionCard(pPing, "Live Connection & Memory")
	local diagLabel = Instance.new("TextLabel")
	diagLabel.Size = UDim2.new(1, 0, 0, 34)
	diagLabel.BackgroundTransparency = 1
	diagLabel.Text = "Ping: -- ms  |  Memória: -- MB"
	diagLabel.TextColor3 = Color3.fromRGB(220, 224, 240)
	diagLabel.TextSize = 11
	diagLabel.Font = Enum.Font.GothamMedium
	diagLabel.TextXAlignment = Enum.TextXAlignment.Left
	diagLabel.Parent = sDiag

	task.spawn(function()
		while screenGui.Parent do
			local p = getCurrentPingMs()
			local m = getMemoryMb()
			diagLabel.Text = string.format(
				"Ping Atual: %s  |  Memória: %s",
				p and (tostring(p) .. " ms") or "N/A",
				m and (tostring(m) .. " MB") or "N/A"
			)
			task.wait(1)
		end
	end)

	local sNet = createSectionCard(pPing, "Network & Latency Helpers")
	addToggle(tPing, sNet, "netLite", "Reset Incoming Replication Lag & Lite Loop", setNetworkTickLite)
	addActionButton(tPing, sNet, "Flush Temporary Workspace Debris", function()
		for _, folderName in ipairs({ "Debris", "Effects", "Particles", "Temp" }) do
			local f = Workspace:FindFirstChild(folderName)
			if f then pcall(function() f:ClearAllChildren() end) end
		end
	end)
end

local pAudioUi, tAudioUi = createTab("Audio & UI", "audio som gui interface hud")
do
	local s1 = createSectionCard(pAudioUi, "Sound & ScreenGui Controls")
	addToggle(tAudioUi, s1, "muteAudio", "Mute World Sound Effects (Volume 0)", setMuteWorldSounds)
	addToggle(tAudioUi, s1, "guiClean", "Hide External Game ScreenGuis", setGuisClean)
	addActionButton(tAudioUi, s1, "Reset All Active Toggles", function()
		for id, setter in pairs(state.toggleSetters) do
			if state.toggles[id] then
				setter(false, true)
			end
		end
		if state.toggles.removeSky then
			setRemoveSky(false)
		end
	end)
end

local pFlags, tFlags = createTab("FastFlags", "fflag fastflag flags fps json")
do
	local sAdd = createSectionCard(pFlags, "Add Custom FastFlag")

	local nameInput = Instance.new("TextBox")
	nameInput.Size = UDim2.new(1, 0, 0, 28)
	nameInput.BackgroundColor3 = Color3.fromRGB(25, 25, 31)
	nameInput.PlaceholderText = "Flag Name (ex: DFIntTaskSchedulerTargetFps)"
	nameInput.PlaceholderColor3 = Color3.fromRGB(120, 120, 134)
	nameInput.Text = ""
	nameInput.TextColor3 = Color3.fromRGB(240, 240, 246)
	nameInput.TextSize = 11
	nameInput.Font = Enum.Font.Gotham
	nameInput.ClearTextOnFocus = false
	nameInput.Parent = sAdd
	Instance.new("UICorner", nameInput).CornerRadius = UDim.new(0, 6)

	local valInput = Instance.new("TextBox")
	valInput.Size = UDim2.new(1, 0, 0, 28)
	valInput.BackgroundColor3 = Color3.fromRGB(25, 25, 31)
	valInput.PlaceholderText = "Value (ex: 120, true, false)"
	valInput.PlaceholderColor3 = Color3.fromRGB(120, 120, 134)
	valInput.Text = ""
	valInput.TextColor3 = Color3.fromRGB(240, 240, 246)
	valInput.TextSize = 11
	valInput.Font = Enum.Font.Gotham
	valInput.ClearTextOnFocus = false
	valInput.Parent = sAdd
	Instance.new("UICorner", valInput).CornerRadius = UDim.new(0, 6)

	local statusLbl = Instance.new("TextLabel")
	statusLbl.Size = UDim2.new(1, 0, 0, 18)
	statusLbl.BackgroundTransparency = 1
	statusLbl.Text = "Pronto para adicionar FastFlags"
	statusLbl.TextColor3 = Color3.fromRGB(150, 150, 165)
	statusLbl.TextSize = 10
	statusLbl.Font = Enum.Font.Gotham
	statusLbl.TextXAlignment = Enum.TextXAlignment.Left
	statusLbl.Parent = sAdd

	local sList = createSectionCard(pFlags, "Configured FastFlags")

	local function refreshFlagRows()
		for _, child in ipairs(sList:GetChildren()) do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end

		for i, item in ipairs(state.fflags) do
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 30)
			row.BackgroundColor3 = Color3.fromRGB(25, 25, 31)
			row.Parent = sList
			Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

			local info = Instance.new("TextLabel")
			info.Size = UDim2.new(1, -86, 1, 0)
			info.Position = UDim2.new(0, 8, 0, 0)
			info.BackgroundTransparency = 1
			info.Text = string.format("%s = %s", item.Name, item.Value)
			info.TextColor3 = item.Enabled and Color3.fromRGB(238, 238, 246) or Color3.fromRGB(125, 125, 138)
			info.TextSize = 10
			info.Font = Enum.Font.GothamMedium
			info.TextXAlignment = Enum.TextXAlignment.Left
			info.TextTruncate = Enum.TextTruncate.AtEnd
			info.Parent = row

			local toggleBtn = Instance.new("TextButton")
			toggleBtn.Size = UDim2.new(0, 44, 0, 20)
			toggleBtn.Position = UDim2.new(1, -76, 0.5, -10)
			toggleBtn.BackgroundColor3 = item.Enabled and Color3.fromRGB(220, 220, 228) or Color3.fromRGB(40, 40, 48)
			toggleBtn.Text = item.Enabled and "ON" or "OFF"
			toggleBtn.TextColor3 = item.Enabled and Color3.fromRGB(16, 16, 20) or Color3.fromRGB(185, 185, 196)
			toggleBtn.TextSize = 10
			toggleBtn.Font = Enum.Font.GothamBold
			toggleBtn.Parent = row
			Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 5)

			local delBtn = Instance.new("TextButton")
			delBtn.Size = UDim2.new(0, 22, 0, 20)
			delBtn.Position = UDim2.new(1, -28, 0.5, -10)
			delBtn.BackgroundColor3 = Color3.fromRGB(36, 24, 26)
			delBtn.Text = "×"
			delBtn.TextColor3 = Color3.fromRGB(235, 140, 140)
			delBtn.TextSize = 12
			delBtn.Font = Enum.Font.GothamBold
			delBtn.Parent = row
			Instance.new("UICorner", delBtn).CornerRadius = UDim.new(0, 5)

			toggleBtn.MouseButton1Click:Connect(function()
				item.Enabled = not item.Enabled
				if item.Enabled then
					local applied = tryApplyFlag(item.Name, item.Value)
					statusLbl.Text = applied and ("Aplicado: " .. item.Name) or ("Salvo na lista: " .. item.Name)
				end
				refreshFlagRows()
			end)

			delBtn.MouseButton1Click:Connect(function()
				table.remove(state.fflags, i)
				refreshFlagRows()
			end)
		end
	end

	addActionButton(tFlags, sAdd, "Add & Apply FastFlag", function()
		local fName = nameInput.Text:gsub("^%s+", ""):gsub("%s+$", "")
		local fVal = valInput.Text:gsub("^%s+", ""):gsub("%s+$", "")
		if fName == "" or fVal == "" then
			statusLbl.Text = "Preencha o nome e o valor da flag."
			return
		end
		table.insert(state.fflags, { Name = fName, Value = fVal, Enabled = true })
		local applied = tryApplyFlag(fName, fVal)
		statusLbl.Text = applied and ("Flag aplicada: " .. fName) or ("Flag adicionada à lista: " .. fName)
		nameInput.Text = ""
		valInput.Text = ""
		refreshFlagRows()
	end)

	addActionButton(tFlags, sAdd, "Copy JSON of Active FastFlags", function()
		local jsonStr = exportFlagsAsJson()
		if type(setclipboard) == "function" then
			pcall(setclipboard, jsonStr)
			statusLbl.Text = "JSON copiado para a área de transferência."
		else
			statusLbl.Text = "Clipboard indisponível neste ambiente."
		end
	end)
end

local pCredits, tCredits = createTab("Credits", "dax mars credits info")
do
	local sInfo = createSectionCard(pCredits, "Mars Optimizer Info")
	local infoLbl = Instance.new("TextLabel")
	infoLbl.Size = UDim2.new(1, 0, 0, 58)
	infoLbl.BackgroundTransparency = 1
	infoLbl.Text = "Script: Mars Optimizer V2+\nDeveloper / Credits: Dax\nOpções clássicas + Remover Céu + Centenas de boosts para mapas pesados"
	infoLbl.TextColor3 = Color3.fromRGB(210, 210, 220)
	infoLbl.TextSize = 11
	infoLbl.Font = Enum.Font.Gotham
	infoLbl.TextXAlignment = Enum.TextXAlignment.Left
	infoLbl.TextYAlignment = Enum.TextYAlignment.Top
	infoLbl.Parent = sInfo
end

searchBox:GetPropertyChangedSignal("Text"):Connect(function()
	local q = string.lower(searchBox.Text)
	for _, data in pairs(tabs) do
		if q == "" then
			data.button.Visible = true
		else
			local matchTab = string.find(data.keywords, q, 1, true) ~= nil
			local matchItem = false
			for _, itemText in ipairs(data.items) do
				if string.find(itemText, q, 1, true) then
					matchItem = true
					break
				end
			end
			data.button.Visible = (matchTab or matchItem)
		end
	end
end)

selectTab("FPS Boost")

-- =========================================================================
-- ANIMAÇÕES IOS (DYNAMIC ISLAND FIXA + JANELA MÓVEL)
-- =========================================================================
local isOpen = false
local animToken = 0

local function animateIslandState(expanded)
	local springInfo = TweenInfo.new(0.46, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local smoothInfo = TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

	TweenService:Create(island, springInfo, {
		Size = expanded and islandActiveSize or islandClosedSize,
		Position = expanded and islandActivePos or islandFixedPos
	}):Play()

	TweenService:Create(islandStroke, smoothInfo, {
		Color = expanded and Color3.fromRGB(132, 136, 255) or Color3.fromRGB(88, 92, 226),
		Transparency = expanded and 0 or 0.15
	}):Play()

	TweenService:Create(planetBadge, springInfo, {
		BackgroundColor3 = expanded and Color3.fromRGB(92, 88, 245) or Color3.fromRGB(72, 68, 224)
	}):Play()
end

local function openUI()
	if isOpen then return end
	isOpen = true
	animToken = animToken + 1
	local currentToken = animToken

	animateIslandState(true)

	local islandCenterX = island.AbsolutePosition.X + (island.AbsoluteSize.X * 0.5)
	local islandBottomY = island.AbsolutePosition.Y + island.AbsoluteSize.Y + 10
	local viewportW = Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize.X or 1280
	local targetX = math.clamp(islandCenterX - (openSize.X.Offset * 0.5), 12, math.max(12, viewportW - openSize.X.Offset - 12))

	mainFrame.Size = closedSize
	mainFrame.Position = UDim2.new(0, targetX + 85, 0, islandBottomY - 12)
	mainFrame.BackgroundTransparency = 1
	mainStroke.Transparency = 1
	uiScale.Scale = 0.78
	mainFrame.Visible = true

	local openSpring = TweenInfo.new(0.52, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local openFade = TweenInfo.new(0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

	TweenService:Create(mainFrame, openSpring, {
		Size = openSize,
		Position = UDim2.new(0, targetX, 0, islandBottomY),
		BackgroundTransparency = 0
	}):Play()

	TweenService:Create(mainStroke, openFade, {
		Transparency = 0
	}):Play()

	TweenService:Create(uiScale, openSpring, {
		Scale = 1
	}):Play()

	task.delay(0.54, function()
		if currentToken == animToken and isOpen then
			mainFrame.Position = UDim2.new(0, targetX, 0, islandBottomY)
		end
	end)
end

local function closeUI()
	if not isOpen then return end
	isOpen = false
	animToken = animToken + 1
	local currentToken = animToken

	animateIslandState(false)

	local islandCenterX = island.AbsolutePosition.X + (island.AbsoluteSize.X * 0.5)
	local islandTopRecedeY = island.AbsolutePosition.Y + (island.AbsoluteSize.Y * 0.5)
	local recedeX = islandCenterX - (closedSize.X.Offset * 0.5)

	local closeSpring = TweenInfo.new(0.38, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut)
	local closeFade = TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

	local t1 = TweenService:Create(mainFrame, closeSpring, {
		Size = closedSize,
		Position = UDim2.new(0, recedeX, 0, islandTopRecedeY),
		BackgroundTransparency = 1
	})
	local t2 = TweenService:Create(mainStroke, closeFade, {
		Transparency = 1
	})
	local t3 = TweenService:Create(uiScale, closeSpring, {
		Scale = 0.76
	})

	t1:Play()
	t2:Play()
	t3:Play()

	t1.Completed:Connect(function()
		if currentToken == animToken and not isOpen then
			mainFrame.Visible = false
		end
	end)
end

island.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		TweenService:Create(islandScale, TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
			Scale = 0.94
		}):Play()
	end
end)

island.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		TweenService:Create(islandScale, TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1
		}):Play()
	end
end)

island.MouseButton1Click:Connect(function()
	if isOpen then
		closeUI()
	else
		openUI()
	end
end)

closeBtn.MouseButton1Click:Connect(function()
	closeUI()
end)

print("[Mars Optimizer V2+] Executado com " .. tostring(state.optionCount) .. " opções!")
