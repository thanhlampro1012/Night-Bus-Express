--!strict
-- Hệ thống Trang Bị Cầm Tay (Xà Beng Thép & Đèn Pin UV) — 100% Server-Authoritative, tối ưu Mobile (Shadows = false)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))

local ServerFolder = script.Parent :: Instance
local MonsterDirector = require(ServerFolder:WaitForChild("MonsterDirector"))

local GearManager = {}

type ActiveFlareRecord = {
	Part: Part,
	TimerLabel: TextLabel,
	ExpiresAt: number,
}

local lastCrowbarSwing: { [Player]: number } = {}
local lastFlashlightToggle: { [Player]: number } = {}
local lastFlareThrow: { [Player]: number } = {}
local activeFlares: { ActiveFlareRecord } = {}
local flareFolder: Folder? = nil
local uvBurnAccum = 0
local initialized = false

local function makeToolHandle(size: Vector3, color: Color3, material: Enum.Material): Part
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = size
	handle.Color = color
	handle.Material = material
	handle.CanCollide = false
	handle.Massless = true
	handle.CastShadow = false
	handle.TopSurface = Enum.SurfaceType.Smooth
	handle.BottomSurface = Enum.SurfaceType.Smooth
	return handle
end

local function createCrowbarTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "Crowbar"
	tool.ToolTip = "Xà Beng Thép: Nhấn để đánh Quái Sương Mù (gây 65 sát thương lên Băng Quái đang choáng)"
	tool.CanBeDropped = false
	tool.Grip = CFrame.new(0, -0.7, 0)

	local handle = makeToolHandle(Vector3.new(0.28, 3.0, 0.28), Color3.fromRGB(165, 172, 182), Enum.Material.Metal)
	handle.Parent = tool

	local hook = makeToolHandle(Vector3.new(0.32, 0.45, 0.85), Color3.fromRGB(195, 52, 46), Enum.Material.Metal)
	hook.Name = "CrowbarHook"
	hook.CFrame = handle.CFrame * CFrame.new(0, 1.35, -0.3)
	hook.Parent = tool

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = hook
	weld.Parent = hook

	local swingSound = Instance.new("Sound")
	swingSound.Name = "SwingSound"
	swingSound.SoundId = GameConfig.SOUNDS.MeleeHit
	swingSound.Volume = 0.65
	swingSound.PlaybackSpeed = 1.25
	swingSound.RollOffMaxDistance = 60
	swingSound.Parent = handle

	return tool
end

local function createUVFlashlightTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "UVFlashlight"
	tool.ToolTip = "Đèn Pin UV: Bật để soi & thiêu đốt Bóng Đen khi đi bộ nhặt đồ ở Trạm dừng"
	tool.CanBeDropped = false
	-- Giữ góc Grip mặc định để mặt Front (-Z) của thấu kính & SpotLight chiếu thẳng về phía trước nhân vật
	tool.Grip = CFrame.new(0, 0, 0.2)

	local handle = makeToolHandle(Vector3.new(0.42, 0.42, 1.45), Color3.fromRGB(40, 46, 58), Enum.Material.Metal)
	handle.Parent = tool

	local lens = makeToolHandle(Vector3.new(0.46, 0.46, 0.14), Color3.fromRGB(65, 72, 86), Enum.Material.SmoothPlastic)
	lens.Name = "UVLens"
	lens.CFrame = handle.CFrame * CFrame.new(0, 0, -0.78)
	lens.Parent = tool

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = lens
	weld.Parent = lens

	-- Tối ưu Mobile: đèn pin cầm tay luôn đặt Shadows = false (chỉ 2 đèn pha xe bật Shadows = true)
	local spot = Instance.new("SpotLight")
	spot.Name = "UVBeamLight"
	spot.Face = Enum.NormalId.Front
	spot.Angle = 48
	spot.Range = GameConfig.GEAR.UVFlashlightRange
	spot.Brightness = 2.4
	spot.Color = Color3.fromRGB(140, 185, 255)
	spot.Shadows = false
	spot.Enabled = false
	spot.Parent = lens

	local clickSound = Instance.new("Sound")
	clickSound.Name = "SwitchSound"
	clickSound.SoundId = GameConfig.SOUNDS.LightSwitch
	clickSound.Volume = 0.55
	clickSound.RollOffMaxDistance = 45
	clickSound.Parent = handle

	tool:SetAttribute("IsLit", false)
	return tool
end

local function createRoadFlareTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "RoadFlare"
	tool.ToolTip = "Pháo Sáng Cứu Hộ: Nhấn để ném xuống đất (cháy 18s, xua đuổi & thiêu đốt Bóng Đen)"
	tool.CanBeDropped = false
	tool.Grip = CFrame.new(0, -0.35, 0)

	local handle = makeToolHandle(Vector3.new(0.28, 1.35, 0.28), Color3.fromRGB(215, 48, 42), Enum.Material.SmoothPlastic)
	handle.Parent = tool

	local cap = makeToolHandle(Vector3.new(0.32, 0.22, 0.32), Color3.fromRGB(255, 190, 75), Enum.Material.Neon)
	cap.Name = "FlareTip"
	cap.CFrame = handle.CFrame * CFrame.new(0, 0.72, 0)
	cap.Parent = tool

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = cap
	weld.Parent = cap

	return tool
end

local function spawnGroundFlare(owner: Player, dropPos: Vector3)
	if not flareFolder or not flareFolder.Parent then
		local created = Instance.new("Folder")
		created.Name = "ActiveRoadFlares"
		created.Parent = Workspace
		flareFolder = created
	end
	local folderRef = flareFolder
	if not folderRef then
		return
	end

	-- Giữ trần số pháo sáng cùng lúc để đảm bảo mượt FPS Mobile
	while #activeFlares >= GameConfig.GEAR.MaxActiveFlares do
		local oldest = table.remove(activeFlares, 1)
		if oldest and oldest.Part.Parent then
			oldest.Part:Destroy()
		end
	end

	local flarePart = Instance.new("Part")
	flarePart.Name = "DroppedRoadFlare"
	flarePart.Anchored = true
	flarePart.CanCollide = false
	flarePart.CastShadow = false
	flarePart.Size = Vector3.new(0.45, 0.45, 1.45)
	flarePart.Color = Color3.fromRGB(255, 65, 55)
	flarePart.Material = Enum.Material.Neon
	flarePart.CFrame = CFrame.new(dropPos.X, math.max(0.45, dropPos.Y), dropPos.Z)
		* CFrame.Angles(0, math.random() * math.pi * 2, 0)
	flarePart.Parent = folderRef

	-- Tối ưu Mobile: luôn đặt Shadows = false
	local light = Instance.new("PointLight")
	light.Name = "FlareGlowLight"
	light.Color = Color3.fromRGB(255, 78, 62)
	light.Brightness = 2.6
	light.Range = GameConfig.GEAR.FlareRadius + 10
	light.Shadows = false
	light.Parent = flarePart

	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "FlareSmoke"
	smoke.Color = ColorSequence.new(Color3.fromRGB(255, 95, 80), Color3.fromRGB(165, 45, 45))
	smoke.Size = NumberSequence.new(0.45, 1.35)
	smoke.Transparency = NumberSequence.new(0.35, 1)
	smoke.Lifetime = NumberRange.new(0.9, 1.5)
	smoke.Rate = 10
	smoke.Speed = NumberRange.new(3, 6)
	smoke.SpreadAngle = Vector2.new(18, 18)
	smoke.Acceleration = Vector3.new(0, 3.5, 0)
	smoke.Parent = flarePart

	local snd = Instance.new("Sound")
	snd.SoundId = GameConfig.SOUNDS.LightSwitch
	snd.Volume = 0.7
	snd.RollOffMaxDistance = 70
	snd.Parent = flarePart
	snd:Play()

	local bb = Instance.new("BillboardGui")
	bb.Name = "FlareMarkerGui"
	bb.Size = UDim2.fromOffset(155, 32)
	bb.StudsOffset = Vector3.new(0, 2.4, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 170
	bb.Parent = flarePart

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(48, 16, 18)
	lbl.BackgroundTransparency = 0.18
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(255, 185, 145)
	lbl.Text = string.format("PHÁO SÁNG (%ds)", GameConfig.GEAR.FlareDuration)
	lbl.Parent = bb

	table.insert(activeFlares, {
		Part = flarePart,
		TimerLabel = lbl,
		ExpiresAt = os.clock() + GameConfig.GEAR.FlareDuration,
	})

	RemotesInit.GetEvent("GameBannerAlert"):FireClient(
		owner,
		string.format(
			"Đã ném Pháo Sáng (%ds)! Ánh lửa đỏ đang đẩy lùi Bóng Đen trong phạm vi %dm!",
			GameConfig.GEAR.FlareDuration,
			GameConfig.GEAR.FlareRadius
		),
		Color3.fromRGB(255, 130, 95)
	)
end

function GearManager.ResetFlares()
	for _, rec in ipairs(activeFlares) do
		if rec.Part.Parent then
			rec.Part:Destroy()
		end
	end
	table.clear(activeFlares)
	table.clear(lastFlareThrow)
end

local function hasToolNamed(player: Player, toolName: string): boolean
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack and backpack:FindFirstChild(toolName) then
		return true
	end
	local char = player.Character
	if char and char:FindFirstChild(toolName) then
		return true
	end
	return false
end

function GearManager.GiveStarterGear(player: Player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	if not hasToolNamed(player, "Crowbar") then
		createCrowbarTool().Parent = backpack
	end
	if not hasToolNamed(player, "UVFlashlight") then
		createUVFlashlightTool().Parent = backpack
	end
	if not hasToolNamed(player, "RoadFlare") then
		createRoadFlareTool().Parent = backpack
	end
end

function GearManager.Init()
	if initialized then
		return
	end
	initialized = true

	local existingFlares = Workspace:FindFirstChild("ActiveRoadFlares")
	if existingFlares then
		existingFlares:Destroy()
	end
	local createdFlares = Instance.new("Folder")
	createdFlares.Name = "ActiveRoadFlares"
	createdFlares.Parent = Workspace
	flareFolder = createdFlares

	Players.PlayerRemoving:Connect(function(plr: Player)
		lastCrowbarSwing[plr] = nil
		lastFlashlightToggle[plr] = nil
		lastFlareThrow[plr] = nil
	end)

	local gearRemote = RemotesInit.GetEvent("GearActionRequest")
	gearRemote.OnServerEvent:Connect(function(player: Player, action: any)
		if typeof(action) ~= "string" or player:GetAttribute("IsDowned") == true then
			return
		end
		local char = player.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if not char or not root or not hum or hum.Health <= 0 then
			return
		end

		local now = os.clock()
		if action == "CrowbarSwing" then
			local crowbar = char:FindFirstChild("Crowbar")
			if not crowbar or not crowbar:IsA("Tool") then
				return
			end
			if lastCrowbarSwing[player] and (now - lastCrowbarSwing[player]) < GameConfig.GEAR.CrowbarCooldown then
				return
			end
			lastCrowbarSwing[player] = now

			local handle = crowbar:FindFirstChild("Handle")
			local swingSnd = if handle then handle:FindFirstChild("SwingSound") :: Sound? else nil
			if swingSnd then
				swingSnd:Play()
			end
			MonsterDirector.ApplyCrowbarHit(player, root.Position, root.CFrame.LookVector)
		elseif action == "ToggleFlashlight" then
			local flashlight = char:FindFirstChild("UVFlashlight")
			if not flashlight or not flashlight:IsA("Tool") then
				return
			end
			if lastFlashlightToggle[player] and (now - lastFlashlightToggle[player]) < 0.25 then
				return
			end
			lastFlashlightToggle[player] = now

			local nextLit = flashlight:GetAttribute("IsLit") ~= true
			flashlight:SetAttribute("IsLit", nextLit)

			local lens = flashlight:FindFirstChild("UVLens")
			local beam = if lens then lens:FindFirstChild("UVBeamLight") :: SpotLight? else nil
			if beam then
				beam.Enabled = nextLit
			end
			if lens and lens:IsA("BasePart") then
				lens.Material = if nextLit then Enum.Material.Neon else Enum.Material.SmoothPlastic
				lens.Color = if nextLit then Color3.fromRGB(150, 200, 255) else Color3.fromRGB(65, 72, 86)
			end
			local handle = flashlight:FindFirstChild("Handle")
			local snd = if handle then handle:FindFirstChild("SwitchSound") :: Sound? else nil
			if snd then
				snd:Play()
			end
		elseif action == "ThrowFlare" then
			local flareTool = char:FindFirstChild("RoadFlare")
			if not flareTool or not flareTool:IsA("Tool") then
				return
			end
			local cd = GameConfig.GEAR.FlareCooldown
			if lastFlareThrow[player] and (now - lastFlareThrow[player]) < cd then
				local remain = math.max(1, math.ceil(cd - (now - lastFlareThrow[player])))
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					string.format("Pháo Sáng đang nạp lại (%ds)...", remain),
					Color3.fromRGB(255, 195, 105)
				)
				return
			end
			lastFlareThrow[player] = now
			local look = root.CFrame.LookVector
			local flatLook = Vector3.new(look.X, 0, look.Z)
			local dir = if flatLook.Magnitude > 0.01 then flatLook.Unit else Vector3.new(0, 0, -1)
			local dropY = math.clamp(root.Position.Y - 2.6, 0.45, 3.5)
			local targetPos = Vector3.new(root.Position.X + dir.X * 14, dropY, root.Position.Z + dir.Z * 14)
			spawnGroundFlare(player, targetPos)
		end
	end)
end

function GearManager.Step(dt: number)
	uvBurnAccum += dt
	if uvBurnAccum < 0.1 then
		return
	end
	local tickDt = uvBurnAccum
	uvBurnAccum = 0

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr:GetAttribute("IsDowned") ~= true then
			local char = plr.Character
			local flashlight = if char then char:FindFirstChild("UVFlashlight") else nil
			if flashlight and flashlight:IsA("Tool") and flashlight:GetAttribute("IsLit") == true then
				local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root then
					MonsterDirector.ApplyUVFlashlightBurn(plr, root.Position, root.CFrame.LookVector, tickDt)
				end
			end
		end
	end

	-- Cập nhật Pháo Sáng đang cháy trên mặt đất & thiêu đốt Bóng Đen tiến vào phạm vi
	local now = os.clock()
	for idx = #activeFlares, 1, -1 do
		local rec = activeFlares[idx]
		if not rec.Part.Parent or now >= rec.ExpiresAt then
			if rec.Part.Parent then
				rec.Part:Destroy()
			end
			table.remove(activeFlares, idx)
		else
			local remainSec = math.max(1, math.ceil(rec.ExpiresAt - now))
			rec.TimerLabel.Text = string.format("PHÁO SÁNG (%ds)", remainSec)
			MonsterDirector.ApplyFlareBurn(rec.Part.Position, tickDt)
		end
	end
end

return GearManager
