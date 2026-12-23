--!strict
-- Tự động dựng Ánh sáng Sương mù, Bến Xe Xuất Phát và Model Xe Khách Đêm 3D (Greybox hoàn chỉnh + Sound 3D)
-- Nếu bạn đã bung model ra chỉnh sửa tay trong Workspace, script sẽ giữ nguyên model của bạn!

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Theme = require(Shared:WaitForChild("Theme"))

local WorldBuilder = {}

local function createPart(props: { [string]: any }): Part
	local part = Instance.new("Part")
	part.Anchored = if props.Anchored ~= nil then props.Anchored else true
	part.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.Color = props.Color or Color3.fromRGB(160, 160, 160)
	part.Size = props.Size or Vector3.new(4, 1, 4)
	if props.CFrame then
		part.CFrame = props.CFrame
	elseif props.Position then
		part.Position = props.Position
	end
	if props.Transparency then
		part.Transparency = props.Transparency
	end
	part.Name = props.Name or "Part"
	part.Parent = props.Parent
	return part
end

local function weldToChassis(chassis: BasePart, part: BasePart)
	part.Anchored = false
	part.Massless = true
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = chassis
	weld.Part1 = part
	weld.Parent = part
end

local function createBusDecorPart(busModel: Model, chassis: BasePart, props: { [string]: any }): Part
	props.Anchored = false
	props.CanCollide = false
	props.Parent = busModel
	local part = createPart(props)
	if props.Shape then
		part.Shape = props.Shape
	end
	part.CastShadow = false
	weldToChassis(chassis, part)
	return part
end

local function ensureRepairSparks(winPart: BasePart): ParticleEmitter
	local existing = winPart:FindFirstChild("RepairSparks")
	if existing and existing:IsA("ParticleEmitter") then
		return existing
	end
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "RepairSparks"
	sparks.Enabled = false
	sparks.Rate = 0
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 242, 165), Color3.fromRGB(255, 120, 25))
	sparks.LightEmission = 1
	sparks.LightInfluence = 0
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22),
		NumberSequenceKeypoint.new(0.6, 0.13),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.75, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	sparks.Lifetime = NumberRange.new(0.28, 0.55)
	sparks.Speed = NumberRange.new(10, 18)
	sparks.SpreadAngle = Vector2.new(80, 80)
	sparks.Acceleration = Vector3.new(0, -32, 0)
	sparks.Drag = 2.5
	sparks.Parent = winPart
	return sparks
end

local function ensureEngineDamageSmoke(frontHood: BasePart): ParticleEmitter
	local att = frontHood:FindFirstChild("HoodSmokeAttachment")
	if not att or not att:IsA("Attachment") then
		local newAtt = Instance.new("Attachment")
		newAtt.Name = "HoodSmokeAttachment"
		newAtt.Position = Vector3.new(0, 1.75, -0.2)
		newAtt.Parent = frontHood
		att = newAtt
	end
	local existing = if att then att:FindFirstChild("EngineDamageSmoke") else nil
	if existing and existing:IsA("ParticleEmitter") then
		return existing
	end
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "EngineDamageSmoke"
	smoke.Enabled = false
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.Rate = 9
	smoke.Lifetime = NumberRange.new(1.2, 2.0)
	smoke.Speed = NumberRange.new(3.5, 6.0)
	smoke.SpreadAngle = Vector2.new(18, 18)
	smoke.Acceleration = Vector3.new(0, 2.5, 2.0)
	smoke.Drag = 1.6
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(1, 2.4),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.6, 0.65),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Color = ColorSequence.new(Color3.fromRGB(48, 48, 52), Color3.fromRGB(28, 28, 32))
	smoke.LightEmission = 0
	smoke.Parent = att
	return smoke
end

local function ensureBusTrunk(busModel: Model, chassis: BasePart)
	local existing = busModel:FindFirstChild("BusTrunk")
	if existing and existing:IsA("BasePart") then
		return existing
	end
	local trunk = createBusDecorPart(busModel, chassis, {
		Name = "BusTrunk",
		Size = Vector3.new(3.6, 2.6, 2.2),
		CFrame = chassis.CFrame * CFrame.new(-3.2, 2.0, 10.6),
		Color = Color3.fromRGB(108, 88, 62),
		Material = Enum.Material.WoodPlanks,
	})

	local trunkGui = Instance.new("BillboardGui")
	trunkGui.Name = "TrunkStatusGui"
	trunkGui.Size = UDim2.fromOffset(180, 42)
	trunkGui.StudsOffset = Vector3.new(0, 2.4, 0)
	trunkGui.MaxDistance = 18
	trunkGui.AlwaysOnTop = false
	trunkGui.Parent = trunk

	local trunkLbl = Instance.new("TextLabel")
	trunkLbl.Name = "TrunkLabel"
	trunkLbl.Size = UDim2.fromScale(1, 1)
	trunkLbl.BackgroundTransparency = 1
	trunkLbl.Font = Theme.FONT.BodyBold
	trunkLbl.TextSize = 16
	trunkLbl.TextColor3 = Theme.COLOR.Bone
	trunkLbl.TextStrokeColor3 = Theme.COLOR.Ink
	trunkLbl.TextStrokeTransparency = 0.3
	trunkLbl.Text = "Kho xe 0/" .. tostring(GameConfig.BUS_TRUNK.MaxItems)
	trunkLbl.Parent = trunkGui

	local storePrompt = Instance.new("ProximityPrompt")
	storePrompt.Name = "StoreTrunkPrompt"
	storePrompt.ActionText = "Cất đồ"
	storePrompt.ObjectText = "Kho xe đang trống"
	storePrompt.KeyboardKeyCode = Enum.KeyCode.E
	storePrompt.HoldDuration = 0.25
	storePrompt.MaxActivationDistance = 9
	storePrompt.RequiresLineOfSight = false
	storePrompt.Parent = trunk

	local takePrompt = Instance.new("ProximityPrompt")
	takePrompt.Name = "TakeTrunkPrompt"
	takePrompt.ActionText = "Lấy đồ"
	takePrompt.ObjectText = "Kho xe đang trống"
	takePrompt.KeyboardKeyCode = Enum.KeyCode.R
	takePrompt.HoldDuration = 0.25
	takePrompt.MaxActivationDistance = 9
	takePrompt.RequiresLineOfSight = false
	takePrompt.UIOffset = Vector2.new(0, 52)
	takePrompt.Parent = trunk

	return trunk
end

local function ensureSpecialCargoVisual(busModel: Model, chassis: BasePart): BasePart
	local existing = busModel:FindFirstChild("SpecialCargoCrate")
	if existing and existing:IsA("BasePart") then
		return existing
	end
	local crate = createBusDecorPart(busModel, chassis, {
		Name = "SpecialCargoCrate",
		Size = Vector3.new(4.2, 2.1, 5.2),
		CFrame = chassis.CFrame * CFrame.new(0, 10.15, -2.5),
		Color = Color3.fromRGB(235, 175, 45),
		Material = Enum.Material.DiamondPlate,
		Transparency = 1,
	})
	local badgeGui = Theme.FloatingLabel(crate, "CargoBadgeGui", "Hàng gửi", Theme.COLOR.Sign, 2.2, 60)
	badgeGui.Enabled = false

	return crate
end

local function buildBusVisualUpgrades(busModel: Model, chassis: BasePart, origin: Vector3)
	-- 1. Cụm đồng hồ táp-lô phát sáng mờ trong khoang lái
	createBusDecorPart(busModel, chassis, {
		Name = "DashboardConsole",
		Size = Vector3.new(10.8, 1.3, 1.6),
		Position = origin + Vector3.new(0, 3.25, -11.2),
		Color = Color3.fromRGB(32, 35, 42),
		Material = Enum.Material.SmoothPlastic,
	})
	createBusDecorPart(busModel, chassis, {
		Name = "DashboardCluster",
		Size = Vector3.new(3.2, 0.85, 0.9),
		CFrame = CFrame.new(origin + Vector3.new(-3.0, 3.92, -10.95)) * CFrame.Angles(math.rad(-18), 0, 0),
		Color = Color3.fromRGB(24, 27, 34),
		Material = Enum.Material.Metal,
	})
	local glowPanel = createBusDecorPart(busModel, chassis, {
		Name = "DashboardGlowPanel",
		Size = Vector3.new(2.65, 0.48, 0.12),
		CFrame = CFrame.new(origin + Vector3.new(-3.0, 3.92, -10.5)) * CFrame.Angles(math.rad(-18), 0, 0),
		Color = Color3.fromRGB(68, 195, 165),
		Material = Enum.Material.Neon,
	})
	local dashLight = Instance.new("PointLight")
	dashLight.Name = "DashboardGlowLight"
	dashLight.Color = Color3.fromRGB(95, 220, 185)
	dashLight.Brightness = 0.35
	dashLight.Range = 6
	dashLight.Shadows = false
	dashLight.Parent = glowPanel

	-- Màn hình đồng hồ 3D sống ngay trên táp-lô khoang lái (Client cập nhật SPD / XĂNG / ĐIỆN theo BusStateUpdate)
	local dashGui = Instance.new("SurfaceGui")
	dashGui.Name = "DashboardLiveGui"
	dashGui.Face = Enum.NormalId.Back
	dashGui.LightInfluence = 0
	dashGui.Brightness = 1.6
	dashGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	dashGui.PixelsPerStud = 65
	dashGui.Parent = glowPanel

	local dashLbl = Instance.new("TextLabel")
	dashLbl.Name = "DashTelemetryLabel"
	dashLbl.Size = UDim2.fromScale(1, 1)
	dashLbl.BackgroundColor3 = Color3.fromRGB(12, 26, 28)
	dashLbl.BorderSizePixel = 0
	dashLbl.Font = Theme.FONT.Sign
	dashLbl.TextScaled = true
	dashLbl.TextColor3 = Color3.fromRGB(115, 250, 205)
	dashLbl.Text = "0 km/h"
	dashLbl.Parent = dashGui

	createBusDecorPart(busModel, chassis, {
		Name = "DashboardWarningAccent",
		Size = Vector3.new(0.45, 0.22, 0.14),
		CFrame = CFrame.new(origin + Vector3.new(-2.05, 3.94, -10.48)) * CFrame.Angles(math.rad(-18), 0, 0),
		Color = Color3.fromRGB(245, 175, 55),
		Material = Enum.Material.Neon,
	})

	-- 2. Vô-lăng nghiêng trước DriverSeat (gắn Motor6D để xoay mượt theo góc đánh lái phía Client)
	createBusDecorPart(busModel, chassis, {
		Name = "SteeringColumn",
		Size = Vector3.new(0.28, 0.28, 1.45),
		CFrame = CFrame.new(origin + Vector3.new(-3.0, 3.22, -10.45)) * CFrame.Angles(math.rad(-32), 0, 0),
		Color = Color3.fromRGB(40, 42, 48),
		Material = Enum.Material.Metal,
	})
	local wheelRelCF = CFrame.new(-3.0, 3.55, -9.92)
		* CFrame.Angles(math.rad(-32), 0, 0)
		* CFrame.Angles(0, math.rad(90), 0)
	local steeringRim = createPart({
		Name = "SteeringWheelRim",
		Size = Vector3.new(0.22, 1.55, 1.55),
		CFrame = chassis.CFrame * wheelRelCF,
		Color = Color3.fromRGB(28, 30, 34),
		Material = Enum.Material.SmoothPlastic,
		Anchored = false,
		CanCollide = false,
		Parent = busModel,
	})
	steeringRim.Shape = Enum.PartType.Cylinder
	steeringRim.Massless = true
	steeringRim.CastShadow = false

	local steerMotor = Instance.new("Motor6D")
	steerMotor.Name = "SteeringSpinMotor"
	steerMotor.Part0 = chassis
	steerMotor.Part1 = steeringRim
	steerMotor.C0 = wheelRelCF
	steerMotor.C1 = CFrame.new()
	steerMotor.Parent = steeringRim

	local steeringHub = createPart({
		Name = "SteeringWheelHub",
		Size = Vector3.new(0.32, 0.52, 0.52),
		CFrame = steeringRim.CFrame,
		Color = Color3.fromRGB(185, 145, 45),
		Material = Enum.Material.Metal,
		Anchored = false,
		CanCollide = false,
		Parent = busModel,
	})
	steeringHub.Shape = Enum.PartType.Cylinder
	steeringHub.Massless = true
	steeringHub.CastShadow = false
	local hubWeld = Instance.new("WeldConstraint")
	hubWeld.Part0 = steeringRim
	hubWeld.Part1 = steeringHub
	hubWeld.Parent = steeringHub

	local steeringSpoke = createPart({
		Name = "SteeringWheelSpoke",
		Size = Vector3.new(0.16, 0.22, 1.42),
		CFrame = steeringRim.CFrame,
		Color = Color3.fromRGB(58, 62, 72),
		Material = Enum.Material.Metal,
		Anchored = false,
		CanCollide = false,
		Parent = busModel,
	})
	steeringSpoke.Massless = true
	steeringSpoke.CastShadow = false
	local spokeWeld = Instance.new("WeldConstraint")
	spokeWeld.Part0 = steeringRim
	spokeWeld.Part1 = steeringSpoke
	spokeWeld.Parent = steeringSpoke

	-- 3. Hộp đèn LED bảng tên tuyến "Sương Đêm 80 km" trên nóc trước kính chắn gió
	createBusDecorPart(busModel, chassis, {
		Name = "RouteSignHousing",
		Size = Vector3.new(6.8, 1.35, 1.1),
		Position = origin + Vector3.new(0, 9.45, -12.25),
		Color = Color3.fromRGB(34, 38, 46),
		Material = Enum.Material.Metal,
	})
	local routeLedPart = createBusDecorPart(busModel, chassis, {
		Name = "RouteSignLED",
		Size = Vector3.new(6.2, 0.95, 0.14),
		Position = origin + Vector3.new(0, 9.45, -12.82),
		Color = Color3.fromRGB(24, 18, 10),
		Material = Enum.Material.SmoothPlastic,
	})
	local ledGui = Instance.new("SurfaceGui")
	ledGui.Name = "RouteSignGui"
	ledGui.Face = Enum.NormalId.Front
	ledGui.LightInfluence = 0
	ledGui.Brightness = 2.1
	ledGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	ledGui.PixelsPerStud = 50
	ledGui.Parent = routeLedPart

	local ledLabel = Instance.new("TextLabel")
	ledLabel.Size = UDim2.fromScale(1, 1)
	ledLabel.BackgroundColor3 = Color3.fromRGB(20, 14, 8)
	ledLabel.BorderSizePixel = 0
	ledLabel.Font = Theme.FONT.Sign
	ledLabel.TextScaled = true
	ledLabel.TextColor3 = Color3.fromRGB(255, 195, 55)
	ledLabel.Text = "Sương Đêm 80 km"
	ledLabel.Parent = ledGui

	-- 4. Baga khung sắt chở hành lý trên mui xe
	local rackColor = Color3.fromRGB(58, 62, 70)
	createBusDecorPart(busModel, chassis, {
		Name = "RoofRackRailLeft",
		Size = Vector3.new(0.28, 0.28, 20.5),
		Position = origin + Vector3.new(-4.8, 9.65, 0.75),
		Color = rackColor,
		Material = Enum.Material.Metal,
	})
	createBusDecorPart(busModel, chassis, {
		Name = "RoofRackRailRight",
		Size = Vector3.new(0.28, 0.28, 20.5),
		Position = origin + Vector3.new(4.8, 9.65, 0.75),
		Color = rackColor,
		Material = Enum.Material.Metal,
	})
	createBusDecorPart(busModel, chassis, {
		Name = "RoofRackRailFront",
		Size = Vector3.new(9.88, 0.28, 0.28),
		Position = origin + Vector3.new(0, 9.65, -9.5),
		Color = rackColor,
		Material = Enum.Material.Metal,
	})
	createBusDecorPart(busModel, chassis, {
		Name = "RoofRackRailBack",
		Size = Vector3.new(9.88, 0.28, 0.28),
		Position = origin + Vector3.new(0, 9.65, 11.0),
		Color = rackColor,
		Material = Enum.Material.Metal,
	})

	for idx, zPos in ipairs({ -7.0, -2.0, 3.0, 8.0 }) do
		createBusDecorPart(busModel, chassis, {
			Name = "RoofRackCrossbar_" .. tostring(idx),
			Size = Vector3.new(9.6, 0.2, 0.32),
			Position = origin + Vector3.new(0, 9.02, zPos),
			Color = rackColor,
			Material = Enum.Material.Metal,
		})
	end

	local postIndex = 0
	for _, xPos in ipairs({ -4.8, 4.8 }) do
		for _, zPos in ipairs({ -9.5, 0.75, 11.0 }) do
			postIndex += 1
			createBusDecorPart(busModel, chassis, {
				Name = "RoofRackPost_" .. tostring(postIndex),
				Size = Vector3.new(0.26, 0.85, 0.26),
				Position = origin + Vector3.new(xPos, 9.22, zPos),
				Color = rackColor,
				Material = Enum.Material.Metal,
			})
		end
	end

	-- Hành lý gọn nhẹ trên baga mui xe (CanCollide = false, Massless = true)
	createBusDecorPart(busModel, chassis, {
		Name = "RoofLuggageCrate",
		Size = Vector3.new(3.4, 1.3, 4.2),
		Position = origin + Vector3.new(-2.1, 9.75, 5.2),
		Color = Color3.fromRGB(115, 84, 52),
		Material = Enum.Material.WoodPlanks,
	})
	createBusDecorPart(busModel, chassis, {
		Name = "RoofLuggagePack",
		Size = Vector3.new(3.2, 1.1, 3.6),
		Position = origin + Vector3.new(2.0, 9.65, 6.4),
		Color = Color3.fromRGB(68, 86, 66),
		Material = Enum.Material.Fabric,
	})

	-- 5. Ống xả đuôi xe kèm ParticleEmitter khói diesel mỏng
	local exhaustPipe = createBusDecorPart(busModel, chassis, {
		Name = "ExhaustPipe",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(2.2, 0.55, 0.55),
		CFrame = CFrame.new(origin + Vector3.new(-4.4, -0.35, 13.05)) * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(54, 56, 62),
		Material = Enum.Material.CorrodedMetal,
	})
	local exhaustAttachment = Instance.new("Attachment")
	exhaustAttachment.Name = "ExhaustTipAttachment"
	exhaustAttachment.Position = Vector3.new(-1.1, 0, 0)
	exhaustAttachment.Parent = exhaustPipe

	local dieselSmoke = Instance.new("ParticleEmitter")
	dieselSmoke.Name = "DieselSmoke"
	dieselSmoke.Enabled = true
	dieselSmoke.EmissionDirection = Enum.NormalId.Left
	dieselSmoke.Rate = 7
	dieselSmoke.Lifetime = NumberRange.new(1.1, 1.8)
	dieselSmoke.Speed = NumberRange.new(2.5, 4.5)
	dieselSmoke.SpreadAngle = Vector2.new(14, 14)
	dieselSmoke.Drag = 1.8
	dieselSmoke.Acceleration = Vector3.new(0, 1.8, 0)
	dieselSmoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.42),
		NumberSequenceKeypoint.new(1, 1.55),
	})
	dieselSmoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.72),
		NumberSequenceKeypoint.new(0.45, 0.78),
		NumberSequenceKeypoint.new(1, 1),
	})
	dieselSmoke.Color = ColorSequence.new(Color3.fromRGB(85, 88, 95), Color3.fromRGB(55, 58, 65))
	dieselSmoke.LightEmission = 0
	dieselSmoke.Parent = exhaustAttachment

	-- 6. Đèn hậu phanh phía đuôi xe & 2 cần gạt mưa trên kính chắn gió (Massless, CanCollide = false)
	for _, tailInfo in ipairs({
		{ Name = "TailLightLeft", X = -4.2 },
		{ Name = "TailLightRight", X = 4.2 },
	}) do
		createBusDecorPart(busModel, chassis, {
			Name = tailInfo.Name,
			Size = Vector3.new(1.6, 0.85, 0.25),
			Position = origin + Vector3.new(tailInfo.X, 2.5, 13.08),
			Color = Color3.fromRGB(150, 26, 24),
			Material = Enum.Material.Neon,
		})
	end

	for _, wiperInfo in ipairs({
		{ Name = "WiperLeft", X = -2.6 },
		{ Name = "WiperRight", X = 2.6 },
	}) do
		local wiper = createPart({
			Name = wiperInfo.Name,
			Size = Vector3.new(0.14, 2.2, 0.12),
			CFrame = CFrame.new(origin + Vector3.new(wiperInfo.X, 4.95, -12.66)),
			Color = Color3.fromRGB(28, 30, 34),
			Material = Enum.Material.Metal,
			Anchored = false,
			CanCollide = false,
			Parent = busModel,
		})
		wiper.Massless = true
		wiper.CastShadow = false
		local wiperMotor = Instance.new("Motor6D")
		wiperMotor.Name = "WiperPivotMotor"
		wiperMotor.Part0 = chassis
		wiperMotor.Part1 = wiper
		wiperMotor.C0 = CFrame.new(wiperInfo.X, 4.05, -12.66) * CFrame.Angles(0, 0, math.rad(-28))
		wiperMotor.C1 = CFrame.new(0, -1.0, 0)
		wiperMotor.Parent = wiper
	end

	-- 7. Gương chiếu hậu hai bên, đèn sương mù vàng, thanh LED bậc cửa, cản bọc thép trước & biển số xe
	for _, mirrorInfo in ipairs({
		{ Side = "Left", Sign = -1 },
		{ Side = "Right", Sign = 1 },
	}) do
		createBusDecorPart(busModel, chassis, {
			Name = "SideMirrorArm" .. mirrorInfo.Side,
			Size = Vector3.new(1.1, 0.16, 0.16),
			Position = origin + Vector3.new(mirrorInfo.Sign * 6.1, 5.5, -11.6),
			Color = Color3.fromRGB(36, 38, 44),
			Material = Enum.Material.Metal,
		})
		createBusDecorPart(busModel, chassis, {
			Name = "SideMirrorHead" .. mirrorInfo.Side,
			Size = Vector3.new(0.32, 1.35, 0.72),
			Position = origin + Vector3.new(mirrorInfo.Sign * 6.62, 5.15, -11.6),
			Color = Color3.fromRGB(42, 46, 54),
			Material = Enum.Material.Metal,
		})
	end

	for _, fogInfo in ipairs({
		{ Name = "FogLampLeft", X = -4.65 },
		{ Name = "FogLampRight", X = 4.65 },
	}) do
		createBusDecorPart(busModel, chassis, {
			Name = fogInfo.Name,
			Size = Vector3.new(1.1, 0.48, 0.22),
			Position = origin + Vector3.new(fogInfo.X, 1.25, -13.06),
			Color = Color3.fromRGB(255, 185, 55),
			Material = Enum.Material.Neon,
		})
	end

	-- Dải LED vàng dẫn lối ngay bậc cửa phải giúp người chơi Mobile dễ thấy lối lên xe trong sương mù
	createBusDecorPart(busModel, chassis, {
		Name = "DoorStepGuideStrip",
		Size = Vector3.new(0.14, 0.14, 5.4),
		Position = origin + Vector3.new(6.38, -0.52, 0),
		Color = Color3.fromRGB(255, 205, 85),
		Material = Enum.Material.Neon,
	})

	-- Khung cản thép bảo vệ mũi xe (đổi sang dạng giáp nặng khi nâng cấp Garage ReinforcedHull)
	createBusDecorPart(busModel, chassis, {
		Name = "FrontBullbarBar",
		Size = Vector3.new(8.8, 0.42, 0.42),
		Position = origin + Vector3.new(0, 1.85, -13.45),
		Color = Color3.fromRGB(58, 62, 70),
		Material = Enum.Material.Metal,
	})
	createBusDecorPart(busModel, chassis, {
		Name = "FrontBullbarLower",
		Size = Vector3.new(11.4, 0.55, 0.65),
		Position = origin + Vector3.new(0, 0.72, -13.38),
		Color = Color3.fromRGB(46, 50, 58),
		Material = Enum.Material.Metal,
	})
	for _, postInfo in ipairs({
		{ Name = "FrontBullbarPostLeft", X = -2.4 },
		{ Name = "FrontBullbarPostRight", X = 2.4 },
	}) do
		createBusDecorPart(busModel, chassis, {
			Name = postInfo.Name,
			Size = Vector3.new(0.38, 2.35, 0.42),
			Position = origin + Vector3.new(postInfo.X, 1.75, -13.42),
			Color = Color3.fromRGB(58, 62, 70),
			Material = Enum.Material.Metal,
		})
	end
	createBusDecorPart(busModel, chassis, {
		Name = "FrontBullbarArmorPlate",
		Size = Vector3.new(4.4, 1.55, 0.25),
		Position = origin + Vector3.new(0, 1.55, -13.52),
		Color = Color3.fromRGB(225, 168, 42),
		Material = Enum.Material.DiamondPlate,
		Transparency = 1,
	})

	-- Biển số xe phía đuôi "80-NB 001"
	local rearPlate = createBusDecorPart(busModel, chassis, {
		Name = "RearLicensePlate",
		Size = Vector3.new(2.4, 0.85, 0.12),
		Position = origin + Vector3.new(0, 1.45, 13.06),
		Color = Color3.fromRGB(238, 238, 232),
		Material = Enum.Material.SmoothPlastic,
	})
	local plateGui = Instance.new("SurfaceGui")
	plateGui.Name = "LicensePlateGui"
	plateGui.Face = Enum.NormalId.Back
	plateGui.LightInfluence = 0
	plateGui.Brightness = 1.25
	plateGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	plateGui.PixelsPerStud = 45
	plateGui.Parent = rearPlate

	local plateLbl = Instance.new("TextLabel")
	plateLbl.Size = UDim2.fromScale(1, 1)
	plateLbl.BackgroundColor3 = Color3.fromRGB(242, 240, 228)
	plateLbl.BorderSizePixel = 0
	plateLbl.Font = Theme.FONT.Sign
	plateLbl.TextScaled = true
	plateLbl.TextColor3 = Color3.fromRGB(24, 28, 36)
	plateLbl.Text = "80-NB 001"
	plateLbl.Parent = plateGui

	-- Đuôi xe: kính hậu hắt đèn trong khoang, dòng chào khách và bảng tuyến sáng đèn
	local rearGlass = createBusDecorPart(busModel, chassis, {
		Name = "RearWindowGlow",
		Size = Vector3.new(8.2, 2.5, 0.14),
		Position = origin + Vector3.new(0, 6.0, 13.05),
		Color = Color3.fromRGB(255, 208, 138),
		Material = Enum.Material.Neon,
		Transparency = 0.12,
	})
	for barIdx, xBar in ipairs({ -2.05, 0, 2.05 }) do
		createBusDecorPart(busModel, chassis, {
			Name = "RearWindowBar_" .. tostring(barIdx),
			Size = Vector3.new(0.18, 2.6, 0.22),
			Position = origin + Vector3.new(xBar, 6.0, 13.08),
			Color = Color3.fromRGB(60, 44, 34),
		})
	end
	-- Bóng lưng ghế nhìn qua kính hậu
	for headIdx, xHead in ipairs({ -3.1, -1.0, 3.1 }) do
		createBusDecorPart(busModel, chassis, {
			Name = "RearSeatShade_" .. tostring(headIdx),
			Size = Vector3.new(1.2, 1.0, 0.1),
			Position = origin + Vector3.new(xHead, 5.2, 13.13),
			Color = Color3.fromRGB(92, 58, 40),
		})
	end
	local rearLight = Instance.new("PointLight")
	rearLight.Name = "RearWindowLight"
	rearLight.Color = Color3.fromRGB(255, 200, 130)
	rearLight.Brightness = 1.1
	rearLight.Range = 16
	rearLight.Shadows = false
	rearLight.Parent = rearGlass

	local rearBand = createBusDecorPart(busModel, chassis, {
		Name = "RearSignBand",
		Size = Vector3.new(8.8, 1.1, 0.14),
		Position = origin + Vector3.new(0, 3.75, 13.06),
		Color = Color3.fromRGB(226, 218, 200),
	})
	Theme.PaintSign(rearBand, Enum.NormalId.Back, "Nhà xe Sương Đêm", Theme.COLOR.Coach, Color3.fromRGB(226, 218, 200), 44)
	local rearRoute = createBusDecorPart(busModel, chassis, {
		Name = "RearRouteSign",
		Size = Vector3.new(4.6, 0.85, 0.16),
		Position = origin + Vector3.new(0, 7.75, 13.08),
		Color = Color3.fromRGB(28, 22, 14),
	})
	Theme.PaintSign(rearRoute, Enum.NormalId.Back, "Bến xe về trạm thu phí", Theme.COLOR.Sign, Color3.fromRGB(28, 22, 14), 50)

	for _, sideInfo in ipairs({
		{ X = -6.03, Z = 0, Len = 14, Face = Enum.NormalId.Left },
		{ X = 6.03, Z = 8, Len = 9.4, Face = Enum.NormalId.Right },
	}) do
		local sideSign = createBusDecorPart(busModel, chassis, {
			Name = "SideNameSign",
			Size = Vector3.new(0.08, 1.05, sideInfo.Len),
			Position = origin + Vector3.new(sideInfo.X, 3.3, sideInfo.Z),
			Transparency = 1,
		})
		Theme.PaintSign(sideSign, sideInfo.Face, "Nhà xe Sương Đêm", Color3.fromRGB(122, 34, 24), nil, 40)
	end

	-- Ba ghế dành cho khách đi đêm (không trùng ghế của tổ lái)
	for idx, coord in ipairs({
		Vector3.new(3.2, 1.3, -5.6),
		Vector3.new(-3.2, 1.3, 1.5),
		Vector3.new(3.2, 1.3, 4.5),
	}) do
		createBusDecorPart(busModel, chassis, {
			Name = "GuestSeat_" .. tostring(idx),
			Size = Vector3.new(2.4, 1.0, 2.2),
			Position = origin + coord,
			Color = Color3.fromRGB(134, 62, 48),
			Material = Enum.Material.Fabric,
		})
		createBusDecorPart(busModel, chassis, {
			Name = "GuestSeatBack_" .. tostring(idx),
			Size = Vector3.new(2.35, 2.2, 0.38),
			CFrame = CFrame.new(origin + coord + Vector3.new(0, 1.25, 0.98)) * CFrame.Angles(math.rad(-8), 0, 0),
			Color = Color3.fromRGB(116, 50, 40),
			Material = Enum.Material.Fabric,
		})
	end

	-- Đồ treo gương chiếu hậu: bông cúc nhỏ
	createBusDecorPart(busModel, chassis, {
		Name = "MirrorCharmString",
		Size = Vector3.new(0.05, 0.9, 0.05),
		Position = origin + Vector3.new(0.4, 7.1, -11.6),
		Color = Color3.fromRGB(180, 40, 34),
	})
	createBusDecorPart(busModel, chassis, {
		Name = "MirrorCharmFlower",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(0.5, 0.5, 0.5),
		Position = origin + Vector3.new(0.4, 6.5, -11.6),
		Color = Color3.fromRGB(246, 206, 70),
	})

	-- 8. Trụ kính chắn gió & cột khung cửa sổ (A/B/C Pillars) tạo dáng thân xe khách liền khối
	local pillarSpecs = {
		{ Name = "PillarFrontLeft", X = -5.7, Z = -12.35 },
		{ Name = "PillarFrontRight", X = 5.7, Z = -12.35 },
		{ Name = "PillarMidLeft", X = -5.7, Z = 0.0 },
		{ Name = "PillarMidRightFront", X = 5.7, Z = -3.1 },
		{ Name = "PillarMidRightBack", X = 5.7, Z = 3.1 },
		{ Name = "PillarBackLeft", X = -5.7, Z = 12.2 },
		{ Name = "PillarBackRight", X = 5.7, Z = 12.2 },
	}
	for _, pSpec in ipairs(pillarSpecs) do
		createBusDecorPart(busModel, chassis, {
			Name = pSpec.Name,
			Size = Vector3.new(0.58, 4.6, 0.58),
			Position = origin + Vector3.new(pSpec.X, 5.9, pSpec.Z),
			Color = Color3.fromRGB(40, 44, 52),
			Material = Enum.Material.Metal,
		})
	end

	-- 9. Lưới tản nhiệt mũi xe, xi-nhan cam 2 góc trước & đèn định vị nóc xe
	createBusDecorPart(busModel, chassis, {
		Name = "FrontGrilleBack",
		Size = Vector3.new(5.4, 1.75, 0.16),
		Position = origin + Vector3.new(0, 2.35, -13.04),
		Color = Color3.fromRGB(22, 24, 28),
		Material = Enum.Material.Metal,
	})
	for barIdx, yOff in ipairs({ 1.85, 2.35, 2.85 }) do
		createBusDecorPart(busModel, chassis, {
			Name = "FrontGrilleSlats_" .. tostring(barIdx),
			Size = Vector3.new(5.1, 0.16, 0.24),
			Position = origin + Vector3.new(0, yOff, -13.1),
			Color = Color3.fromRGB(145, 152, 165),
			Material = Enum.Material.Metal,
		})
	end
	for _, sigInfo in ipairs({
		{ Name = "TurnSignalLeft", X = -5.25 },
		{ Name = "TurnSignalRight", X = 5.25 },
	}) do
		createBusDecorPart(busModel, chassis, {
			Name = sigInfo.Name,
			Size = Vector3.new(0.75, 0.65, 0.24),
			Position = origin + Vector3.new(sigInfo.X, 2.6, -13.04),
			Color = Color3.fromRGB(125, 72, 24),
			Material = Enum.Material.SmoothPlastic,
		})
	end
	for _, markInfo in ipairs({
		{ Name = "RoofMarkerLeft", X = -5.2 },
		{ Name = "RoofMarkerRight", X = 5.2 },
	}) do
		createBusDecorPart(busModel, chassis, {
			Name = markInfo.Name,
			Size = Vector3.new(0.65, 0.35, 0.5),
			Position = origin + Vector3.new(markInfo.X, 8.95, -12.65),
			Color = Color3.fromRGB(255, 165, 55),
			Material = Enum.Material.Neon,
		})
	end

	-- 10. Chùm sáng Volumetric sương mù trước 2 đèn pha (0 tốn bóng đổ, Client tự ẩn ở Mức Đồ Họa 1)
	for _, coneInfo in ipairs({
		{ Name = "HeadlightConeLeft", X = -3.8 },
		{ Name = "HeadlightConeRight", X = 3.8 },
	}) do
		createBusDecorPart(busModel, chassis, {
			Name = coneInfo.Name,
			Size = Vector3.new(2.8, 2.4, 24.0),
			CFrame = CFrame.new(origin + Vector3.new(coneInfo.X, 2.25, -25.1))
				* CFrame.Angles(math.rad(-2.5), 0, 0),
			Color = Color3.fromRGB(255, 245, 200),
			Material = Enum.Material.Neon,
			Transparency = 0.92,
		})
	end

	-- 11. Vòi bụi tuyết / nước mưa bắn sau 2 bánh sau (Client điều chỉnh Rate theo tốc độ & Mức Đồ Họa 2-3)
	for _, sprayInfo in ipairs({
		{ Name = "TireSprayLeft", X = -5.8 },
		{ Name = "TireSprayRight", X = 5.8 },
	}) do
		local sprayAnchor = createBusDecorPart(busModel, chassis, {
			Name = sprayInfo.Name,
			Size = Vector3.new(0.5, 0.5, 0.5),
			Position = origin + Vector3.new(sprayInfo.X, -2.55, 10.2),
			Transparency = 1,
		})
		local spray = Instance.new("ParticleEmitter")
		spray.Name = "TireSpray"
		spray.Enabled = true
		spray.Rate = 0
		spray.EmissionDirection = Enum.NormalId.Back
		spray.Speed = NumberRange.new(6, 12)
		spray.SpreadAngle = Vector2.new(22, 18)
		spray.Lifetime = NumberRange.new(0.35, 0.65)
		spray.Acceleration = Vector3.new(0, 2.5, 0)
		spray.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.55),
			NumberSequenceKeypoint.new(1, 1.85),
		})
		spray.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.62),
			NumberSequenceKeypoint.new(1, 1),
		})
		spray.Color = ColorSequence.new(Color3.fromRGB(215, 228, 242), Color3.fromRGB(165, 178, 195))
		spray.Parent = sprayAnchor
	end

	-- 12. Sọc thân xe cổ điển, vòm chắn bùn 4 bánh, tấm che nắng mũi nóc, thang đuôi, đèn lùi & tay vịn cabin
	createBusDecorPart(busModel, chassis, {
		Name = "BodyStripeLeft",
		Size = Vector3.new(0.14, 0.72, 25.4),
		Position = origin + Vector3.new(-6.04, 2.35, 0),
		Color = Color3.fromRGB(190, 65, 50),
		Material = Enum.Material.Metal,
	})
	createBusDecorPart(busModel, chassis, {
		Name = "BodyStripeRightFront",
		Size = Vector3.new(0.14, 0.72, 9.6),
		Position = origin + Vector3.new(6.04, 2.35, -8.0),
		Color = Color3.fromRGB(190, 65, 50),
		Material = Enum.Material.Metal,
	})
	createBusDecorPart(busModel, chassis, {
		Name = "BodyStripeRightBack",
		Size = Vector3.new(0.14, 0.72, 9.6),
		Position = origin + Vector3.new(6.04, 2.35, 8.0),
		Color = Color3.fromRGB(190, 65, 50),
		Material = Enum.Material.Metal,
	})

	for idx, archPos in ipairs({
		Vector3.new(-6.02, 0.48, -8.5),
		Vector3.new(6.02, 0.48, -8.5),
		Vector3.new(-6.02, 0.48, 8.5),
		Vector3.new(6.02, 0.48, 8.5),
	}) do
		createBusDecorPart(busModel, chassis, {
			Name = "WheelArch_" .. tostring(idx),
			Size = Vector3.new(0.55, 0.42, 4.3),
			Position = origin + archPos,
			Color = Color3.fromRGB(36, 38, 44),
			Material = Enum.Material.Metal,
		})
	end

	createBusDecorPart(busModel, chassis, {
		Name = "RoofSunVisor",
		Size = Vector3.new(11.6, 0.22, 1.35),
		CFrame = CFrame.new(origin + Vector3.new(0, 7.98, -13.15)) * CFrame.Angles(math.rad(-14), 0, 0),
		Color = Color3.fromRGB(40, 44, 52),
		Material = Enum.Material.Metal,
	})

	for _, glassSide in ipairs({
		{ Name = "SideMirrorGlassLeft", X = -6.62 },
		{ Name = "SideMirrorGlassRight", X = 6.62 },
	}) do
		createBusDecorPart(busModel, chassis, {
			Name = glassSide.Name,
			Size = Vector3.new(0.24, 1.15, 0.12),
			Position = origin + Vector3.new(glassSide.X, 5.15, -11.2),
			Color = Color3.fromRGB(185, 215, 232),
			Material = Enum.Material.Glass,
			Transparency = 0.25,
		})
	end

	-- Tay vịn cửa lên xuống & 2 thanh nắm trần trong khoang hành khách
	for _, railInfo in ipairs({
		{ Name = "DoorHandrailFront", Z = -2.85 },
		{ Name = "DoorHandrailBack", Z = 2.85 },
	}) do
		createBusDecorPart(busModel, chassis, {
			Name = railInfo.Name,
			Size = Vector3.new(0.16, 4.4, 0.16),
			Position = origin + Vector3.new(5.35, 3.0, railInfo.Z),
			Color = Color3.fromRGB(220, 185, 65),
			Material = Enum.Material.Metal,
		})
	end
	for _, grabInfo in ipairs({
		{ Name = "CabinGrabRailLeft", X = -2.4, Z = 5.0, Len = 8.5 },
		{ Name = "CabinGrabRailRight", X = 2.4, Z = 2.5, Len = 13.5 },
	}) do
		createBusDecorPart(busModel, chassis, {
			Name = grabInfo.Name,
			Size = Vector3.new(0.16, 0.16, grabInfo.Len),
			Position = origin + Vector3.new(grabInfo.X, 7.42, grabInfo.Z),
			Color = Color3.fromRGB(175, 182, 195),
			Material = Enum.Material.Metal,
		})
	end

	-- Thang sắt leo mui phía đuôi phải (đặt gọn trên đèn hậu) & cặp đèn lùi trắng (tự bật khi cài số lùi)
	for _, ladInfo in ipairs({
		{ Name = "RearLadderLeft", X = 3.25 },
		{ Name = "RearLadderRight", X = 4.65 },
	}) do
		createBusDecorPart(busModel, chassis, {
			Name = ladInfo.Name,
			Size = Vector3.new(0.16, 5.6, 0.16),
			Position = origin + Vector3.new(ladInfo.X, 6.1, 13.18),
			Color = Color3.fromRGB(52, 56, 64),
			Material = Enum.Material.Metal,
		})
	end
	for rungIdx, yRung in ipairs({ 3.8, 5.0, 6.2, 7.4 }) do
		createBusDecorPart(busModel, chassis, {
			Name = "RearLadderRung_" .. tostring(rungIdx),
			Size = Vector3.new(1.45, 0.14, 0.14),
			Position = origin + Vector3.new(3.95, yRung, 13.18),
			Color = Color3.fromRGB(72, 76, 86),
			Material = Enum.Material.Metal,
		})
	end
	for _, revInfo in ipairs({
		{ Name = "ReverseLightLeft", X = -4.2 },
		{ Name = "ReverseLightRight", X = 4.2 },
	}) do
		createBusDecorPart(busModel, chassis, {
			Name = revInfo.Name,
			Size = Vector3.new(1.2, 0.42, 0.24),
			Position = origin + Vector3.new(revInfo.X, 1.72, 13.08),
			Color = Color3.fromRGB(130, 136, 145),
			Material = Enum.Material.SmoothPlastic,
		})
	end
end

local function ensureSound(parent: Instance, name: string, soundId: string, volume: number, looped: boolean): Sound
	local existing = parent:FindFirstChild(name) :: Sound?
	if existing then
		return existing
	end
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = soundId
	s.Volume = volume
	s.Looped = looped
	s.RollOffMaxDistance = 130
	s.RollOffMinDistance = 12
	s.Parent = parent
	return s
end

function WorldBuilder.SetupLighting()
	Lighting.ClockTime = 0.5
	Lighting.Brightness = 1.5
	Lighting.Ambient = Color3.fromRGB(66, 72, 92)
	Lighting.OutdoorAmbient = Color3.fromRGB(82, 92, 122)
	Lighting.GlobalShadows = true
	Lighting.FogStart = 60
	Lighting.FogEnd = 420
	Lighting.FogColor = Color3.fromRGB(58, 68, 92)

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Density = 0.32
	atmosphere.Offset = 0.08
	atmosphere.Color = Color3.fromRGB(92, 106, 140)
	atmosphere.Decay = Color3.fromRGB(44, 50, 74)
	atmosphere.Glare = 0.1
	atmosphere.Haze = 1.6
	atmosphere.Parent = Lighting

	local colorCorrection = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
		or Instance.new("ColorCorrectionEffect")
	colorCorrection.Contrast = 0.08
	colorCorrection.Saturation = 0.04
	colorCorrection.TintColor = Color3.fromRGB(244, 244, 255)
	colorCorrection.Parent = Lighting

	-- Hậu kỳ điện ảnh chuẩn (Client tự điều chỉnh cường độ theo 3 Mức Đồ Họa Thấp / Trung Bình / Cao)
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
	bloom.Intensity = 0.35
	bloom.Size = 22
	bloom.Threshold = 1.0
	bloom.Enabled = true
	bloom.Parent = Lighting

	local sunRays = Lighting:FindFirstChildOfClass("SunRaysEffect") or Instance.new("SunRaysEffect")
	sunRays.Intensity = 0.18
	sunRays.Spread = 0.65
	sunRays.Enabled = false
	sunRays.Parent = Lighting
end

function WorldBuilder.EnsureStartDepot(): Folder
	local existing = Workspace:FindFirstChild("StartDepot") :: Folder?
	if existing then
		return existing
	end

	local depot = Instance.new("Folder")
	depot.Name = "StartDepot"
	depot.Parent = Workspace

	createPart({
		Name = "DepotGround",
		Size = Vector3.new(420, 2, 160),
		Position = Vector3.new(0, -1.06, 30),
		Color = Color3.fromRGB(94, 92, 88),
		Material = Enum.Material.Concrete,
		Parent = depot,
	})

	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "DepotSpawn"
	spawnLoc.Anchored = true
	spawnLoc.Size = Vector3.new(10, 1, 10)
	spawnLoc.Position = Vector3.new(18, 0.5, 8)
	spawnLoc.Color = Color3.fromRGB(150, 140, 122)
	spawnLoc.Material = Enum.Material.Concrete
	spawnLoc.Transparency = 0
	spawnLoc.Neutral = true
	spawnLoc.Parent = depot

	createPart({
		Name = "StationPlatform",
		Size = Vector3.new(22, 1, 36),
		Position = Vector3.new(24, 0.5, 4),
		Color = Color3.fromRGB(146, 136, 118),
		Material = Enum.Material.Concrete,
		Parent = depot,
	})
	createPart({
		Name = "StationRoof",
		Size = Vector3.new(24, 1.2, 38),
		Position = Vector3.new(24, 13, 4),
		Color = Color3.fromRGB(130, 55, 45),
		Material = Enum.Material.Metal,
		Parent = depot,
	})

	local roofLightPart = createPart({
		Name = "DepotLamp",
		Size = Vector3.new(2, 0.5, 12),
		Position = Vector3.new(18, 12.1, 4),
		Color = Color3.fromRGB(255, 225, 165),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = depot,
	})
	local depotLight = Instance.new("PointLight")
	depotLight.Range = 48
	depotLight.Brightness = 2.4
	depotLight.Shadows = false
	depotLight.Color = Color3.fromRGB(255, 220, 160)
	depotLight.Parent = roofLightPart

	-- Cột trụ đỡ mái nhà chờ, ghế băng gỗ, vạch đỗ xe & biển tên Bến Xuất Phát (0% chồng lấn Bảng Xếp Hạng & BusGate)
	for idx, zOff in ipairs({ -13.8, 21.4 }) do
		for sideIdx, xOff in ipairs({ 13.6, 35.0 }) do
			local pillar = createPart({
				Name = "DepotPillar_" .. tostring(idx) .. "_" .. tostring(sideIdx),
				Size = Vector3.new(1.1, 12.2, 1.1),
				Position = Vector3.new(xOff, 6.6, zOff),
				Color = Color3.fromRGB(72, 76, 84),
				Material = Enum.Material.Metal,
				Parent = depot,
			})
			pillar.CastShadow = false
		end
	end
	for idx, zPos in ipairs({ -10.0, 18.0 }) do
		local bench = createPart({
			Name = "DepotBench_" .. tostring(idx),
			Size = Vector3.new(2.2, 1.5, 5.6),
			Position = Vector3.new(18.0, 1.75, zPos),
			Color = Color3.fromRGB(118, 82, 48),
			Material = Enum.Material.WoodPlanks,
			Parent = depot,
		})
		bench.CastShadow = false
	end
	local bayStripe = createPart({
		Name = "BusBayStripe",
		Size = Vector3.new(0.6, 0.08, 32),
		Position = Vector3.new(9.5, 0.05, 6),
		Color = Color3.fromRGB(235, 185, 55),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		Parent = depot,
	})
	bayStripe.CastShadow = false

	local signRed = Theme.COLOR.Coach
	local depotSign = createPart({
		Name = "DepotHeaderSign",
		Size = Vector3.new(0.5, 3.2, 26),
		Position = Vector3.new(11.8, 14.4, 4),
		Color = signRed,
		CanCollide = false,
		Parent = depot,
	})
	depotSign.CastShadow = false
	Theme.PaintSign(depotSign, Enum.NormalId.Left, "Bến xe Sương Đêm", Theme.COLOR.Bone, signRed, 30)

	-- Nhà chờ: tường sau, quầy vé sáng đèn, bảng giờ chạy
	local backWall = createPart({
		Name = "DepotBackWall",
		Size = Vector3.new(1, 12, 36),
		Position = Vector3.new(35.4, 7, 4),
		Color = Color3.fromRGB(206, 178, 112),
		Material = Enum.Material.Plaster,
		Parent = depot,
	})
	backWall.CastShadow = false
	createPart({
		Name = "TicketBooth",
		Size = Vector3.new(6, 9.4, 9),
		Position = Vector3.new(31.5, 5.7, -7),
		Color = Color3.fromRGB(140, 166, 150),
		Material = Enum.Material.Plaster,
		Parent = depot,
	})
	createPart({
		Name = "TicketWindow",
		Size = Vector3.new(0.3, 3, 5),
		Position = Vector3.new(28.4, 6, -7),
		Color = Color3.fromRGB(255, 220, 156),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = depot,
	})
	local boothSign = createPart({
		Name = "TicketSign",
		Size = Vector3.new(0.3, 1.4, 5.4),
		Position = Vector3.new(28.3, 8.8, -7),
		Color = Color3.fromRGB(34, 104, 66),
		CanCollide = false,
		Parent = depot,
	})
	Theme.PaintSign(boothSign, Enum.NormalId.Left, "Bán vé", Theme.COLOR.Bone, Color3.fromRGB(34, 104, 66), 40)

	-- Dãy nhà và cột đèn phía sau bến để khung cảnh không trống
	for idx, info in ipairs({
		{ X = -44, Z = -18, H = 9, W = 16, C = Color3.fromRGB(176, 122, 96), Lit = true },
		{ X = -45, Z = 2, H = 12, W = 14, C = Color3.fromRGB(196, 188, 170), Lit = false },
		{ X = -43, Z = 21, H = 8.5, W = 17, C = Color3.fromRGB(140, 166, 150), Lit = true },
		{ X = -44, Z = 44, H = 10, W = 18, C = Color3.fromRGB(206, 178, 112), Lit = true },
	}) do
		createPart({
			Name = "TownHouse_" .. tostring(idx),
			Size = Vector3.new(13, info.H, info.W),
			Position = Vector3.new(info.X, info.H * 0.5, info.Z),
			Color = info.C,
			Material = Enum.Material.Plaster,
			Parent = depot,
		}).CastShadow = false
		createPart({
			Name = "TownRoof_" .. tostring(idx),
			Size = Vector3.new(15.4, 0.6, info.W + 1.4),
			CFrame = CFrame.new(info.X + 0.6, info.H + 0.9, info.Z) * CFrame.Angles(0, 0, math.rad(-8)),
			Color = Color3.fromRGB(124, 62, 48),
			Material = Enum.Material.CorrodedMetal,
			CanCollide = false,
			Parent = depot,
		}).CastShadow = false
		createPart({
			Name = "TownWindow_" .. tostring(idx),
			Size = Vector3.new(0.3, 2.6, info.W * 0.5),
			Position = Vector3.new(info.X + 6.6, info.H * 0.55, info.Z),
			Color = if info.Lit then Color3.fromRGB(255, 206, 128) else Color3.fromRGB(48, 54, 66),
			Material = if info.Lit then Enum.Material.Neon else Enum.Material.Glass,
			CanCollide = false,
			Parent = depot,
		})
	end
	for idx, zLamp in ipairs({ -30, 34 }) do
		createPart({
			Name = "DepotLampPost_" .. tostring(idx),
			Size = Vector3.new(0.7, 17, 0.7),
			Position = Vector3.new(-16, 8.5, zLamp),
			Color = Color3.fromRGB(108, 106, 100),
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = depot,
		}).CastShadow = false
		local lampHead = createPart({
			Name = "DepotLampHead_" .. tostring(idx),
			Size = Vector3.new(2.6, 0.4, 1.1),
			Position = Vector3.new(-14.4, 17, zLamp),
			Color = Color3.fromRGB(255, 194, 112),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = depot,
		})
		local lampLight = Instance.new("PointLight")
		lampLight.Color = Color3.fromRGB(255, 194, 112)
		lampLight.Brightness = 1.8
		lampLight.Range = 44
		lampLight.Shadows = false
		lampLight.Parent = lampHead
	end

	return depot
end

function WorldBuilder.EnsureNightBus(): Model
	local existingBus = Workspace:FindFirstChild("NightBus") :: Model?
	if existingBus and existingBus.PrimaryPart then
		local ch = existingBus.PrimaryPart
		ensureSound(ch, "EngineSound", GameConfig.SOUNDS.EngineLoop, 0.35, true)
		ensureSound(ch, "HornSound", GameConfig.SOUNDS.BusHorn, 0.85, false)
		ensureSound(ch, "SwitchSound", GameConfig.SOUNDS.LightSwitch, 0.65, false)
		ensureSound(ch, "RepairSound", GameConfig.SOUNDS.RepairClang, 0.8, false)
		ensureSound(ch, "CrashSound", GameConfig.SOUNDS.CrashImpact, 0.9, false)
		local existingWindowFolder = existingBus:FindFirstChild("WindowFolder")
		if existingWindowFolder then
			for _, winInst in ipairs(existingWindowFolder:GetChildren()) do
				if winInst:IsA("BasePart") then
					ensureRepairSparks(winInst)
				end
			end
		end
		-- Đảm bảo tối ưu Mobile: chỉ đúng 2 đèn pha chính HeadlightLeft/Right bật Shadows = true
		for _, desc in ipairs(existingBus:GetDescendants()) do
			if desc:IsA("Light") then
				local parentInst = desc.Parent
				local isMainHeadlight = desc:IsA("SpotLight")
					and desc.Name == "BeamLight"
					and parentInst ~= nil
					and (parentInst.Name == "HeadlightLeft" or parentInst.Name == "HeadlightRight")
				desc.Shadows = isMainHeadlight
			end
		end
		ensureBusTrunk(existingBus, ch)
		ensureSpecialCargoVisual(existingBus, ch)
		local existingHood = existingBus:FindFirstChild("FrontHood")
		if existingHood and existingHood:IsA("BasePart") then
			ensureEngineDamageSmoke(existingHood)
		end
		return existingBus
	end

	local busModel = Instance.new("Model")
	busModel.Name = "NightBus"
	busModel.Parent = Workspace

	local origin = Vector3.new(0, 3.2, 6)

	local chassis = createPart({
		Name = "Chassis",
		Size = Vector3.new(12, 1.2, 26),
		Position = origin,
		Color = Color3.fromRGB(48, 50, 56),
		Material = Enum.Material.Metal,
		Anchored = false,
		Parent = busModel,
	})
	busModel.PrimaryPart = chassis

	-- Âm thanh 3D gắn sẵn lên khung gầm xe khách
	ensureSound(chassis, "EngineSound", GameConfig.SOUNDS.EngineLoop, 0.35, true)
	ensureSound(chassis, "HornSound", GameConfig.SOUNDS.BusHorn, 0.85, false)
	ensureSound(chassis, "SwitchSound", GameConfig.SOUNDS.LightSwitch, 0.65, false)
	ensureSound(chassis, "RepairSound", GameConfig.SOUNDS.RepairClang, 0.8, false)
	ensureSound(chassis, "CrashSound", GameConfig.SOUNDS.CrashImpact, 0.9, false)

	local rootAttachment = Instance.new("Attachment")
	rootAttachment.Name = "RootAttachment"
	rootAttachment.Parent = chassis

	local alignPos = Instance.new("AlignPosition")
	alignPos.Name = "BusAlignPosition"
	alignPos.Mode = Enum.PositionAlignmentMode.OneAttachment
	alignPos.Attachment0 = rootAttachment
	alignPos.MaxForce = 8000000
	alignPos.MaxVelocity = 110
	alignPos.Responsiveness = 38
	alignPos.Position = origin
	alignPos.Parent = chassis

	local alignOri = Instance.new("AlignOrientation")
	alignOri.Name = "BusAlignOrientation"
	alignOri.Mode = Enum.OrientationAlignmentMode.OneAttachment
	alignOri.Attachment0 = rootAttachment
	alignOri.MaxTorque = 8000000
	alignOri.Responsiveness = 38
	alignOri.CFrame = CFrame.new(origin)
	alignOri.Parent = chassis

	local lowerLeft = createPart({
		Name = "WallLowerLeft",
		Size = Vector3.new(0.8, 3.2, 26),
		Position = origin + Vector3.new(-5.6, 2.2, 0),
		Color = Color3.fromRGB(215, 160, 45),
		Material = Enum.Material.Metal,
		Parent = busModel,
	})
	weldToChassis(chassis, lowerLeft)

	local lowerRightFront = createPart({
		Name = "WallLowerRightFront",
		Size = Vector3.new(0.8, 3.2, 10),
		Position = origin + Vector3.new(5.6, 2.2, -8),
		Color = Color3.fromRGB(215, 160, 45),
		Material = Enum.Material.Metal,
		Parent = busModel,
	})
	weldToChassis(chassis, lowerRightFront)

	local lowerRightBack = createPart({
		Name = "WallLowerRightBack",
		Size = Vector3.new(0.8, 3.2, 10),
		Position = origin + Vector3.new(5.6, 2.2, 8),
		Color = Color3.fromRGB(215, 160, 45),
		Material = Enum.Material.Metal,
		Parent = busModel,
	})
	weldToChassis(chassis, lowerRightBack)

	-- Bậc tam cấp đôi ngay cửa hông bên phải giúp người chơi Mobile/PC đi bộ thẳng lên xe không cần bấm Nhảy!
	local doorStepLow = createPart({
		Name = "DoorStepLower",
		Size = Vector3.new(1.4, 0.5, 5.6),
		Position = origin + Vector3.new(6.3, -1.8, 0),
		Color = Color3.fromRGB(90, 95, 105),
		Material = Enum.Material.DiamondPlate,
		Parent = busModel,
	})
	weldToChassis(chassis, doorStepLow)

	local doorStepHigh = createPart({
		Name = "DoorStepUpper",
		Size = Vector3.new(1.2, 0.5, 5.6),
		Position = origin + Vector3.new(5.8, -0.8, 0),
		Color = Color3.fromRGB(120, 125, 135),
		Material = Enum.Material.DiamondPlate,
		Parent = busModel,
	})
	weldToChassis(chassis, doorStepHigh)

	local backWall = createPart({
		Name = "BackWall",
		Size = Vector3.new(12, 7.6, 0.8),
		Position = origin + Vector3.new(0, 4.4, 12.6),
		Color = Color3.fromRGB(190, 65, 50),
		Material = Enum.Material.Metal,
		Parent = busModel,
	})
	weldToChassis(chassis, backWall)

	local frontBumper = createPart({
		Name = "FrontHood",
		Size = Vector3.new(12, 3.4, 1.2),
		Position = origin + Vector3.new(0, 2.3, -12.4),
		Color = Color3.fromRGB(190, 65, 50),
		Material = Enum.Material.Metal,
		Parent = busModel,
	})
	weldToChassis(chassis, frontBumper)
	ensureEngineDamageSmoke(frontBumper)

	local windshield = createPart({
		Name = "Windshield",
		Size = Vector3.new(11.2, 3.8, 0.4),
		Position = origin + Vector3.new(0, 5.9, -12.4),
		Color = Color3.fromRGB(165, 215, 235),
		Material = Enum.Material.Glass,
		Transparency = 0.65,
		CanCollide = false,
		Parent = busModel,
	})
	weldToChassis(chassis, windshield)

	local roof = createPart({
		Name = "BusRoof",
		Size = Vector3.new(12.2, 0.8, 26.2),
		Position = origin + Vector3.new(0, 8.4, 0),
		Color = Color3.fromRGB(225, 220, 205),
		Material = Enum.Material.Metal,
		Parent = busModel,
	})
	weldToChassis(chassis, roof)

	local cabinLamp = createPart({
		Name = "CabinLamp",
		Size = Vector3.new(1.5, 0.3, 8),
		Position = origin + Vector3.new(0, 7.85, 1),
		Color = Color3.fromRGB(255, 210, 145),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = busModel,
	})
	weldToChassis(chassis, cabinLamp)
	local cabinPointLight = Instance.new("PointLight")
	cabinPointLight.Color = Color3.fromRGB(255, 205, 140)
	cabinPointLight.Brightness = 1.7
	cabinPointLight.Range = 26
	cabinPointLight.Shadows = false
	cabinPointLight.Parent = cabinLamp

	local driverSeat = Instance.new("VehicleSeat")
	driverSeat.Name = "DriverSeat"
	driverSeat.Size = Vector3.new(2.6, 1.2, 2.4)
	driverSeat.Position = origin + Vector3.new(-3.0, 1.4, -8.5)
	driverSeat.Color = Color3.fromRGB(65, 45, 35)
	driverSeat.MaxSpeed = 65
	driverSeat.TurnSpeed = 1.5
	driverSeat.HeadsUpDisplay = false
	driverSeat.Parent = busModel
	weldToChassis(chassis, driverSeat)

	createBusDecorPart(busModel, chassis, {
		Name = "DriverSeatBackrest",
		Size = Vector3.new(2.5, 2.5, 0.42),
		CFrame = CFrame.new(origin + Vector3.new(-3.0, 2.75, -7.45)) * CFrame.Angles(math.rad(-8), 0, 0),
		Color = Color3.fromRGB(58, 40, 32),
		Material = Enum.Material.Fabric,
	})

	-- 3 ghế phụ cho tổ đội 4 người (kèm tựa lưng ghế khách)
	for idx, coord in ipairs({
		Vector3.new(-3.2, 1.3, -1.5),
		Vector3.new(-3.2, 1.3, 4.5),
		Vector3.new(3.2, 1.3, 7.5),
	}) do
		local passSeat = Instance.new("Seat")
		passSeat.Name = "PassengerSeat_" .. tostring(idx)
		passSeat.Size = Vector3.new(2.4, 1.0, 2.2)
		passSeat.Position = origin + coord
		passSeat.Color = Color3.fromRGB(58, 92, 96)
		passSeat.Parent = busModel
		weldToChassis(chassis, passSeat)

		createBusDecorPart(busModel, chassis, {
			Name = "PassengerBackrest_" .. tostring(idx),
			Size = Vector3.new(2.35, 2.2, 0.38),
			CFrame = CFrame.new(origin + coord + Vector3.new(0, 1.25, 0.98)) * CFrame.Angles(math.rad(-8), 0, 0),
			Color = Color3.fromRGB(48, 78, 82),
			Material = Enum.Material.Fabric,
		})
	end

	local function buildHeadlight(name: string, xOffset: number): Part
		local lamp = createPart({
			Name = name,
			Size = Vector3.new(1.5, 1.2, 0.5),
			CFrame = CFrame.new(origin + Vector3.new(xOffset, 2.6, -13.05)),
			Color = Color3.fromRGB(255, 245, 190),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = busModel,
		})
		weldToChassis(chassis, lamp)

		local spot = Instance.new("SpotLight")
		spot.Name = "BeamLight"
		spot.Face = Enum.NormalId.Front
		spot.Angle = 54
		spot.Range = 135
		spot.Brightness = 3.5
		spot.Shadows = true
		spot.Color = Color3.fromRGB(255, 242, 185)
		spot.Parent = lamp
		return lamp
	end
	buildHeadlight("HeadlightLeft", -3.8)
	buildHeadlight("HeadlightRight", 3.8)

	local windowFolder = Instance.new("Folder")
	windowFolder.Name = "WindowFolder"
	windowFolder.Parent = busModel

	local windowOffsets = {
		{ Name = "Window_1", Pos = Vector3.new(-5.6, 5.8, -5.5) },
		{ Name = "Window_2", Pos = Vector3.new(-5.6, 5.8, 5.5) },
		{ Name = "Window_3", Pos = Vector3.new(5.6, 5.8, -8.0) },
		{ Name = "Window_4", Pos = Vector3.new(5.6, 5.8, 8.0) },
	}

	for _, winInfo in ipairs(windowOffsets) do
		local armorBar = createPart({
			Name = winInfo.Name,
			Size = Vector3.new(0.6, 3.0, 6.5),
			Position = origin + winInfo.Pos,
			Color = Color3.fromRGB(135, 145, 155),
			Material = Enum.Material.DiamondPlate,
			Parent = windowFolder,
		})
		armorBar:SetAttribute("ArmorHealth", 100)
		weldToChassis(chassis, armorBar)

		local repairPrompt = Instance.new("ProximityPrompt")
		repairPrompt.Name = "RepairWindowPrompt"
		repairPrompt.ActionText = "Hàn lại"
		repairPrompt.ObjectText = "Tấm chắn còn 100%"
		repairPrompt.HoldDuration = 0.6
		repairPrompt.MaxActivationDistance = 9
		repairPrompt.RequiresLineOfSight = false
		repairPrompt.Parent = armorBar

		ensureRepairSparks(armorBar)
	end

	local refuelPoint = createPart({
		Name = "RefuelPoint",
		Size = Vector3.new(1.2, 2.2, 3.4),
		Position = origin + Vector3.new(-6.1, 1.8, 8.5),
		Color = Color3.fromRGB(200, 60, 50),
		Material = Enum.Material.Metal,
		CanCollide = false,
		Parent = busModel,
	})
	weldToChassis(chassis, refuelPoint)

	local refuelPrompt = Instance.new("ProximityPrompt")
	refuelPrompt.Name = "SupplyBusPrompt"
	refuelPrompt.ActionText = "Đổ xăng, thay ắc quy"
	refuelPrompt.ObjectText = "Nắp bình xăng"
	refuelPrompt.HoldDuration = 0.5
	refuelPrompt.MaxActivationDistance = 10
	refuelPrompt.RequiresLineOfSight = false
	refuelPrompt.Parent = refuelPoint

	local wheelOffsets = {
		Vector3.new(-5.8, -1.45, -8.5),
		Vector3.new(5.8, -1.45, -8.5),
		Vector3.new(-5.8, -1.45, 8.5),
		Vector3.new(5.8, -1.45, 8.5),
	}
	for idx, wOff in ipairs(wheelOffsets) do
		local wheel = createPart({
			Name = "Wheel_" .. tostring(idx),
			Size = Vector3.new(1.45, 3.3, 3.3),
			Position = origin + wOff,
			Color = Color3.fromRGB(26, 28, 32),
			Material = Enum.Material.Rubber,
			Anchored = false,
			CanCollide = false,
			Parent = busModel,
		})
		wheel.Shape = Enum.PartType.Cylinder
		wheel.Massless = true
		wheel.CastShadow = false

		-- Dùng Motor6D để Client xoay bánh lăn mượt mà ở 60 FPS mà không tốn băng thông mạng
		local spinMotor = Instance.new("Motor6D")
		spinMotor.Name = "WheelSpinMotor"
		spinMotor.Part0 = chassis
		spinMotor.Part1 = wheel
		spinMotor.C0 = CFrame.new(wOff)
		spinMotor.C1 = CFrame.new()
		spinMotor.Parent = wheel

		local sideOut = if wOff.X < 0 then -0.74 else 0.74
		local rim = createPart({
			Name = "WheelRim_" .. tostring(idx),
			Size = Vector3.new(0.24, 1.9, 1.9),
			Position = origin + wOff + Vector3.new(sideOut, 0, 0),
			Color = Color3.fromRGB(168, 176, 188),
			Material = Enum.Material.Metal,
			Anchored = false,
			CanCollide = false,
			Parent = busModel,
		})
		rim.Shape = Enum.PartType.Cylinder
		rim.Massless = true
		rim.CastShadow = false
		local rimWeld = Instance.new("WeldConstraint")
		rimWeld.Part0 = wheel
		rimWeld.Part1 = rim
		rimWeld.Parent = rim

		local spoke = createPart({
			Name = "WheelSpoke_" .. tostring(idx),
			Size = Vector3.new(0.16, 1.65, 0.34),
			Position = origin + wOff + Vector3.new(sideOut * 1.12, 0, 0),
			Color = Color3.fromRGB(46, 52, 62),
			Material = Enum.Material.Metal,
			Anchored = false,
			CanCollide = false,
			Parent = busModel,
		})
		spoke.Massless = true
		spoke.CastShadow = false
		local spokeWeld = Instance.new("WeldConstraint")
		spokeWeld.Part0 = wheel
		spokeWeld.Part1 = spoke
		spokeWeld.Parent = spoke
	end

	buildBusVisualUpgrades(busModel, chassis, origin)
	ensureBusTrunk(busModel, chassis)
	ensureSpecialCargoVisual(busModel, chassis)

	return busModel
end

local SKIN_SIDE_WALL_PARTS = { "WallLowerLeft", "WallLowerRightFront", "WallLowerRightBack" }
local SKIN_ACCENT_PARTS = { "FrontHood", "BackWall", "BodyStripeLeft", "BodyStripeRightFront", "BodyStripeRightBack" }

function WorldBuilder.ApplyBusSkin(busModel: Model, skinId: string): boolean
	local skinSpec = GameConfig.BUS_SKINS[skinId]
	if not skinSpec then
		return false
	end

	for _, partName in ipairs(SKIN_SIDE_WALL_PARTS) do
		local part = busModel:FindFirstChild(partName)
		if part and part:IsA("BasePart") then
			part.Color = skinSpec.SideWallColor
			part.Material = skinSpec.Material
		end
	end

	for _, partName in ipairs(SKIN_ACCENT_PARTS) do
		local part = busModel:FindFirstChild(partName)
		if part and part:IsA("BasePart") then
			part.Color = skinSpec.AccentColor
			part.Material = skinSpec.Material
		end
	end

	local roof = busModel:FindFirstChild("BusRoof")
	if roof and roof:IsA("BasePart") then
		roof.Color = skinSpec.RoofColor
		roof.Material = skinSpec.Material
	end

	local isPhantom = skinSpec.Id == "NightmarePhantom"
	local accentLampColor = if isPhantom then Color3.fromRGB(255, 58, 72) else Color3.fromRGB(255, 195, 65)
	for _, lampName in ipairs({ "FogLampLeft", "FogLampRight", "DoorStepGuideStrip" }) do
		local lamp = busModel:FindFirstChild(lampName)
		if lamp and lamp:IsA("BasePart") then
			lamp.Color = accentLampColor
		end
	end

	busModel:SetAttribute("ActiveBusSkin", skinSpec.Id)
	return true
end

function WorldBuilder.UpdateRouteSignMode(busModel: Model, isNightmare: boolean, isEndless: boolean)
	local ledPart = busModel:FindFirstChild("RouteSignLED")
	local ledGui = if ledPart then ledPart:FindFirstChild("RouteSignGui") else nil
	local ledLabel = if ledGui then ledGui:FindFirstChildOfClass("TextLabel") else nil
	if not ledLabel then
		return
	end
	if isNightmare and isEndless then
		ledLabel.Text = "Trăng máu, chạy mãi"
		ledLabel.TextColor3 = Color3.fromRGB(255, 78, 78)
	elseif isNightmare then
		ledLabel.Text = "Trăng máu 80 km"
		ledLabel.TextColor3 = Color3.fromRGB(255, 82, 82)
	elseif isEndless then
		ledLabel.Text = "Chạy mãi"
		ledLabel.TextColor3 = Color3.fromRGB(255, 165, 65)
	else
		ledLabel.Text = "Sương Đêm 80 km"
		ledLabel.TextColor3 = Color3.fromRGB(255, 195, 55)
	end
end

function WorldBuilder.UpdateHullVisual(busModel: Model, hullLevel: number)
	local clampedLvl = math.clamp(math.floor(hullLevel), 0, 5)
	local reinforced = clampedLvl >= 1
	local plate = busModel:FindFirstChild("FrontBullbarArmorPlate")
	if plate and plate:IsA("BasePart") then
		plate.Transparency = if reinforced then 0 else 1
		plate.Color = if clampedLvl >= 4 then Color3.fromRGB(235, 178, 46) else Color3.fromRGB(130, 140, 152)
	end
	for _, barName in ipairs({ "FrontBullbarBar", "FrontBullbarPostLeft", "FrontBullbarPostRight" }) do
		local bar = busModel:FindFirstChild(barName)
		if bar and bar:IsA("BasePart") then
			bar.Material = if reinforced then Enum.Material.DiamondPlate else Enum.Material.Metal
			bar.Color = if clampedLvl >= 3 then Color3.fromRGB(40, 44, 52) else Color3.fromRGB(58, 62, 70)
		end
	end
end

function WorldBuilder.BuildAll(): Model
	WorldBuilder.SetupLighting()
	WorldBuilder.EnsureStartDepot()
	return WorldBuilder.EnsureNightBus()
end

return WorldBuilder
