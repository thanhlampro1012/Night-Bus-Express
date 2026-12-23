--!strict
-- Sinh tự động Quốc lộ vô tận, dọn đoạn cũ tiết kiệm RAM Mobile và dựng 8 Trạm dừng kiến trúc riêng biệt mỗi 10 KM

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))

local ServerFolder = script.Parent :: Instance
local DataManager = require(ServerFolder:WaitForChild("DataManager"))
local MonsterDirector = require(ServerFolder:WaitForChild("MonsterDirector"))
local BusController = require(ServerFolder:WaitForChild("BusController"))

local ChunkAndLootManager = {}

local roadFolder: Folder = nil :: any
local activeChunks: { [number]: Model } = {}
local lastProcessedChunkIdx: number? = nil
local lastTraderBuyClock: { [Player]: number } = {}
local traderCleanupBound = false

local function buildEventMilestoneByChunk(): { [number]: number }
	local lookup: { [number]: number } = {}
	local chunkLen = GameConfig.ROAD_CHUNK_LENGTH
	for _, km in ipairs(GameConfig.ROADSIDE_EVENTS.MilestonesKm) do
		local targetZ = 6 - km * GameConfig.STUDS_PER_KM
		local targetChunkIdx = math.floor((-50 - targetZ) / chunkLen) + 1
		if targetChunkIdx > 0 and (targetChunkIdx % 4 ~= 0) then
			lookup[targetChunkIdx] = km
		end
	end
	return lookup
end

local EVENT_MILESTONE_BY_CHUNK = buildEventMilestoneByChunk()

local function getRoadsideEventMilestoneKm(chunkIndex: number): number?
	local preset = EVENT_MILESTONE_BY_CHUNK[chunkIndex]
	if preset ~= nil then
		return preset
	end
	-- Hỗ trợ Chế Độ Vô Tận (Endless > 80 KM): tiếp tục sinh sự kiện ven đường ở 85, 95, 105... KM
	if chunkIndex > 32 and (chunkIndex % 4 == 2) then
		return math.floor(chunkIndex / 4) * GameConfig.STATION_INTERVAL_KM + 5
	end
	return nil
end

local function isPlayerWithinRange(player: Player, targetPart: BasePart, maxStuds: number): boolean
	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not root or not targetPart.Parent then
		return false
	end
	return (root.Position - targetPart.Position).Magnitude <= maxStuds
end

local LOOT_POOL = {
	"FuelCan",
	"FuelCan",
	"BatteryCell",
	"BatteryCell",
	"ScrapMetal",
	"ScrapMetal",
	"Medkit",
	"TicketBundle",
}

local function makeDecorPart(parent: Instance, name: string, size: Vector3, pos: Vector3, color: Color3, mat: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.Position = pos
	p.Color = color
	p.Material = mat
	p.Parent = parent
	return p
end

local function spawnLootPart(parent: Instance, itemId: string, worldPos: Vector3, onPickedUp: ((Player) -> ())?)
	local itemInfo = GameConfig.LOOT_ITEMS[itemId]
	if not itemInfo then
		return
	end

	local part = Instance.new("Part")
	part.Name = "Loot_" .. itemId
	part.Anchored = true
	part.CastShadow = false
	part.Size = itemInfo.Size
	part.Position = worldPos
	part.Color = itemInfo.Color
	part.Material = if itemId == "TicketBundle" or itemId == "BatteryCell"
		then Enum.Material.Neon
		else Enum.Material.SmoothPlastic
	part.Parent = parent

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Nhặt " .. itemInfo.DisplayName
	prompt.ObjectText = "Vật Phẩm Sinh Tồn"
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = part

	prompt.Triggered:Connect(function(player: Player)
		if
			not part.Parent
			or player:GetAttribute("IsDowned") == true
			or not isPlayerWithinRange(player, part, 16)
		then
			return
		end
		local profile = DataManager.GetProfile(player)
		if not profile then
			return
		end

		if itemInfo.RestoreType == "Tickets" then
			part:Destroy()
			local actualAdded = DataManager.AddTickets(player, itemInfo.Amount, false, "Gameplay", "Pickup_TicketBundle")
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Nhặt được +" .. tostring(actualAdded) .. " Vé Vàng!",
				Color3.fromRGB(255, 215, 70)
			)
			if onPickedUp then
				onPickedUp(player)
			end
			return
		end

		local maxSlots = if profile.UVHeadlightOwned then 5 else 3
		if #profile.CarriedItems >= maxSlots then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Túi đồ đã đầy (" .. tostring(maxSlots) .. " món)! Hãy mang về nạp cho xe trước.",
				Color3.fromRGB(255, 130, 80)
			)
			return
		end

		part:Destroy()
		table.insert(profile.CarriedItems, itemId)
		RemotesInit.GetEvent("PlayerInventoryUpdate"):FireClient(player, profile.CarriedItems, profile.SelectedClass)
		if onPickedUp then
			onPickedUp(player)
		end
	end)
end

local function grantItemOrDrop(
	player: Player,
	itemId: string,
	dropParent: Instance,
	dropPos: Vector3
): boolean
	local profile = DataManager.GetProfile(player)
	if not profile then
		return false
	end
	local maxSlots = if profile.UVHeadlightOwned then 5 else 3
	if #profile.CarriedItems < maxSlots then
		table.insert(profile.CarriedItems, itemId)
		RemotesInit.GetEvent("PlayerInventoryUpdate"):FireClient(player, profile.CarriedItems, profile.SelectedClass)
		return true
	end
	spawnLootPart(dropParent, itemId, dropPos)
	return false
end

local function attachEventBillboard(anchorPart: BasePart, milestoneKm: number, titleText: string, accentColor: Color3)
	local signGui = Instance.new("BillboardGui")
	signGui.Name = "RoadsideEventBillboard"
	signGui.Size = UDim2.fromOffset(250, 56)
	signGui.StudsOffset = Vector3.new(0, 4.8, 0)
	signGui.AlwaysOnTop = false
	signGui.MaxDistance = 230
	signGui.Parent = anchorPart

	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1, 1)
	title.BackgroundTransparency = 0.2
	title.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	title.TextColor3 = accentColor
	title.Font = Enum.Font.GothamBold
	title.TextScaled = true
	title.Text = string.format("[%d KM] %s", milestoneKm, titleText)
	title.Parent = signGui
end

local function buildAbandonedAmbulanceEvent(eventModel: Model, basePos: Vector3, sideSign: number, milestoneKm: number)
	local cfg = GameConfig.ROADSIDE_EVENTS.AbandonedAmbulance
	local yaw = if sideSign > 0 then math.rad(14) else math.rad(-14)
	local baseCF = CFrame.new(basePos) * CFrame.Angles(0, yaw, 0)

	local body = makeDecorPart(
		eventModel,
		"AmbulanceBody",
		Vector3.new(7.4, 5.2, 13.5),
		basePos,
		Color3.fromRGB(228, 232, 238),
		Enum.Material.Metal
	)
	body.CFrame = baseCF * CFrame.new(0, 2.8, 0)

	local cab = makeDecorPart(
		eventModel,
		"AmbulanceCab",
		Vector3.new(7.0, 3.6, 4.2),
		basePos,
		Color3.fromRGB(220, 224, 232),
		Enum.Material.Metal
	)
	cab.CFrame = baseCF * CFrame.new(0, 2.0, -8.4)

	-- Ký hiệu chữ thập đỏ ở hai bên sườn xe cứu thương
	for _, crossSide in ipairs({ -1, 1 }) do
		local crossH = makeDecorPart(
			eventModel,
			"RedCrossH_" .. tostring(crossSide),
			Vector3.new(0.2, 0.9, 3.0),
			basePos,
			Color3.fromRGB(215, 42, 42),
			Enum.Material.SmoothPlastic
		)
		crossH.CanCollide = false
		crossH.CFrame = baseCF * CFrame.new(crossSide * 3.72, 3.0, 0)

		local crossV = makeDecorPart(
			eventModel,
			"RedCrossV_" .. tostring(crossSide),
			Vector3.new(0.2, 3.0, 0.9),
			basePos,
			Color3.fromRGB(215, 42, 42),
			Enum.Material.SmoothPlastic
		)
		crossV.CanCollide = false
		crossV.CFrame = baseCF * CFrame.new(crossSide * 3.72, 3.0, 0)
	end

	-- Đèn hiệu đỏ chớp tắt trên nóc xe cứu thương
	local lightbarBase = makeDecorPart(
		eventModel,
		"SirenBase",
		Vector3.new(3.8, 0.45, 1.4),
		basePos,
		Color3.fromRGB(45, 48, 54),
		Enum.Material.Metal
	)
	lightbarBase.CanCollide = false
	lightbarBase.CFrame = baseCF * CFrame.new(0, 5.6, -4.6)

	local sirenBeacon = makeDecorPart(
		eventModel,
		"AmbulanceRedBeacon",
		Vector3.new(3.2, 0.75, 1.0),
		basePos,
		Color3.fromRGB(255, 45, 45),
		Enum.Material.Neon
	)
	sirenBeacon.CanCollide = false
	sirenBeacon.CFrame = baseCF * CFrame.new(0, 6.15, -4.6)

	local sirenLight = Instance.new("PointLight")
	sirenLight.Name = "AmbulanceSirenLight"
	sirenLight.Color = Color3.fromRGB(255, 45, 45)
	sirenLight.Brightness = 2.6
	sirenLight.Range = 46
	sirenLight.Shadows = false
	sirenLight.Parent = sirenBeacon

	attachEventBillboard(sirenBeacon, milestoneKm, cfg.DisplayName, Color3.fromRGB(255, 120, 115))

	-- Vòng chớp tắt đèn đỏ, tự dừng sạch khi chunk bị hủy
	task.spawn(function()
		local flashOn = true
		while sirenBeacon.Parent and sirenLight.Parent do
			flashOn = not flashOn
			sirenLight.Enabled = flashOn
			sirenBeacon.Material = if flashOn then Enum.Material.Neon else Enum.Material.SmoothPlastic
			sirenBeacon.Color = if flashOn
				then Color3.fromRGB(255, 45, 45)
				else Color3.fromRGB(95, 22, 22)
			task.wait(cfg.BeaconBlinkInterval)
		end
	end)

	-- Rơi sẵn 2 Medkit cạnh đuôi xe; khi nhặt có 50% đánh thức 2 ShadowWalker từ bụi cây
	local ambushTriggered = false
	local bushOrigin = basePos + Vector3.new(sideSign * 14, 0, 0)

	local function onMedkitPickedUp(_picker: Player)
		if ambushTriggered then
			return
		end
		if math.random() < cfg.AmbushChance then
			ambushTriggered = true
			MonsterDirector.SpawnAmbushGroup(cfg.AmbushMonsterType, bushOrigin, cfg.AmbushCount)
			RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
				string.format(
					"CẢNH BÁO: Lục đồ ở %s vừa đánh thức %d Bóng Đen từ bụi cây!",
					cfg.DisplayName,
					cfg.AmbushCount
				),
				Color3.fromRGB(255, 95, 80)
			)
		end
	end

	for idx = 1, cfg.MedkitCount do
		local medOffset = Vector3.new(-sideSign * 4.5, 1.2, 5.5 + (idx - 1) * 3.2)
		spawnLootPart(eventModel, "Medkit", basePos + medOffset, onMedkitPickedUp)
	end
end

local function buildLockedSupplyCrateEvent(eventModel: Model, basePos: Vector3, sideSign: number, milestoneKm: number)
	local cfg = GameConfig.ROADSIDE_EVENTS.LockedSupplyCrate

	makeDecorPart(
		eventModel,
		"CratePad",
		Vector3.new(10, 0.6, 12),
		basePos + Vector3.new(0, -0.4, 0),
		Color3.fromRGB(68, 70, 74),
		Enum.Material.Concrete
	)

	local crateBody = makeDecorPart(
		eventModel,
		"SupplyCrateBody",
		Vector3.new(5.4, 3.2, 7.2),
		basePos + Vector3.new(0, 1.5, 0),
		Color3.fromRGB(62, 78, 54),
		Enum.Material.Metal
	)

	local crateLid = makeDecorPart(
		eventModel,
		"SupplyCrateLid",
		Vector3.new(5.6, 0.5, 7.4),
		basePos + Vector3.new(0, 3.35, 0),
		Color3.fromRGB(52, 66, 46),
		Enum.Material.Metal
	)

	local padlock = makeDecorPart(
		eventModel,
		"CratePadlock",
		Vector3.new(0.8, 1.1, 0.8),
		basePos + Vector3.new(-sideSign * 2.85, 2.8, 0),
		Color3.fromRGB(255, 200, 55),
		Enum.Material.Neon
	)
	padlock.CanCollide = false

	local crateLight = Instance.new("PointLight")
	crateLight.Color = Color3.fromRGB(255, 205, 80)
	crateLight.Brightness = 1.8
	crateLight.Range = 36
	crateLight.Shadows = false
	crateLight.Parent = padlock

	local openSound = Instance.new("Sound")
	openSound.Name = "CrateOpenSound"
	openSound.SoundId = GameConfig.SOUNDS.RepairClang
	openSound.Volume = 0.8
	openSound.RollOffMaxDistance = 80
	openSound.Parent = crateBody

	attachEventBillboard(crateBody, milestoneKm, cfg.DisplayName, Color3.fromRGB(255, 215, 85))

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "UnlockSupplyCratePrompt"
	prompt.ActionText = "Cạy Khóa Hòm Tiếp Tế"
	prompt.ObjectText = cfg.DisplayName
	prompt.HoldDuration = cfg.UnlockHoldDuration
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = crateBody

	local opened = false
	prompt.Triggered:Connect(function(player: Player)
		if
			opened
			or not crateBody.Parent
			or player:GetAttribute("IsDowned") == true
			or not isPlayerWithinRange(player, crateBody, 16)
		then
			return
		end
		local profile = DataManager.GetProfile(player)
		if not profile then
			return
		end

		opened = true
		prompt.Enabled = false
		prompt:Destroy()
		if padlock.Parent then
			padlock:Destroy()
		end
		if crateLid.Parent then
			crateLid.CFrame = CFrame.new(basePos + Vector3.new(sideSign * 1.4, 3.9, 0))
				* CFrame.Angles(0, 0, sideSign * math.rad(-26))
		end
		openSound:Play()

		-- Chắc chắn nhận 1 TicketBundle (+15 Vé Vàng, tự áp dụng hệ số nhân) và 1 ScrapMetal
		local ticketSpec = GameConfig.LOOT_ITEMS[cfg.RewardTicketItem]
		local ticketAmt = if ticketSpec then ticketSpec.Amount else 15
		local actualAdded = DataManager.AddTickets(player, ticketAmt, false, "Gameplay", "RoadsideCrate_TicketBundle")

		local addedScrap = grantItemOrDrop(
			player,
			cfg.RewardArmorItem,
			eventModel,
			basePos + Vector3.new(-sideSign * 3.6, 1.5, 0)
		)

		if addedScrap then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				string.format("Đã cạy %s! Nhận +%d Vé Vàng và 1 Tấm Sắt Hàn Cửa!", cfg.DisplayName, actualAdded),
				Color3.fromRGB(255, 220, 85)
			)
		else
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				string.format(
					"Đã cạy %s! Nhận +%d Vé Vàng — Túi đầy nên 1 Tấm Sắt đã rơi cạnh hòm!",
					cfg.DisplayName,
					actualAdded
				),
				Color3.fromRGB(255, 200, 85)
			)
		end
	end)
end

local function buildFieldGeneratorEvent(eventModel: Model, basePos: Vector3, sideSign: number, milestoneKm: number)
	local cfg = GameConfig.ROADSIDE_EVENTS.FieldGenerator

	makeDecorPart(
		eventModel,
		"GeneratorPad",
		Vector3.new(10, 0.6, 11),
		basePos + Vector3.new(0, -0.4, 0),
		Color3.fromRGB(70, 74, 80),
		Enum.Material.Concrete
	)

	local genBody = makeDecorPart(
		eventModel,
		"GeneratorBody",
		Vector3.new(4.8, 3.6, 6.2),
		basePos + Vector3.new(0, 1.7, 0),
		Color3.fromRGB(178, 128, 36),
		Enum.Material.Metal
	)

	makeDecorPart(
		eventModel,
		"GeneratorMuffler",
		Vector3.new(1.2, 2.8, 1.2),
		basePos + Vector3.new(sideSign * 1.6, 3.8, -1.6),
		Color3.fromRGB(58, 60, 66),
		Enum.Material.CorrodedMetal
	)

	local cellIndicator = makeDecorPart(
		eventModel,
		"GeneratorBatteryCell",
		Vector3.new(0.6, 1.8, 2.4),
		basePos + Vector3.new(-sideSign * 2.5, 2.0, 0),
		Color3.fromRGB(55, 195, 255),
		Enum.Material.Neon
	)
	cellIndicator.CanCollide = false

	local genLight = Instance.new("PointLight")
	genLight.Color = Color3.fromRGB(70, 205, 255)
	genLight.Brightness = 2.0
	genLight.Range = 38
	genLight.Shadows = false
	genLight.Parent = cellIndicator

	local repairSound = Instance.new("Sound")
	repairSound.Name = "GeneratorRepairSound"
	repairSound.SoundId = GameConfig.SOUNDS.LightSwitch
	repairSound.Volume = 0.85
	repairSound.RollOffMaxDistance = 80
	repairSound.Parent = genBody

	attachEventBillboard(genBody, milestoneKm, cfg.DisplayName, Color3.fromRGB(95, 220, 255))

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "RepairGeneratorPrompt"
	prompt.ActionText = "Sửa & Rút Ắc-Quy Điện"
	prompt.ObjectText = cfg.DisplayName
	prompt.HoldDuration = cfg.RepairHoldDuration
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = genBody

	local repaired = false
	prompt.Triggered:Connect(function(player: Player)
		if
			repaired
			or not genBody.Parent
			or player:GetAttribute("IsDowned") == true
			or not isPlayerWithinRange(player, genBody, 16)
		then
			return
		end
		local profile = DataManager.GetProfile(player)
		if not profile then
			return
		end

		repaired = true
		prompt.Enabled = false
		prompt:Destroy()
		cellIndicator.Material = Enum.Material.SmoothPlastic
		cellIndicator.Color = Color3.fromRGB(55, 65, 75)
		genLight.Enabled = false
		repairSound:Play()

		local addedBattery = grantItemOrDrop(
			player,
			cfg.RewardBatteryItem,
			eventModel,
			basePos + Vector3.new(-sideSign * 3.8, 1.4, 0)
		)

		if addedBattery then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				string.format("Đã sửa %s! Rút được 1 Ắc-Quy Điện (+40%%) nạp cho xe!", cfg.DisplayName),
				Color3.fromRGB(95, 220, 255)
			)
		else
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				string.format("Đã sửa %s! Túi đầy nên 1 Ắc-Quy Điện đã rơi bên cạnh máy!", cfg.DisplayName),
				Color3.fromRGB(255, 190, 85)
			)
		end
	end)
end

local function buildRoadsideRandomEvent(chunkModel: Model, centerZ: number, milestoneKm: number)
	local cfg = GameConfig.ROADSIDE_EVENTS
	local eventTypes = cfg.EventTypes
	if #eventTypes == 0 then
		return
	end

	local chosenType = eventTypes[math.random(1, #eventTypes)]
	local sideSign = if math.random(0, 1) == 0 then -1 else 1
	local rawTargetZ = 6 - milestoneKm * GameConfig.STUDS_PER_KM
	local eventZ = math.clamp(rawTargetZ, centerZ - 85, centerZ + 85)
	local basePos = Vector3.new(sideSign * cfg.ShoulderOffsetX, 0, eventZ)

	local eventModel = Instance.new("Model")
	eventModel.Name = "RoadsideEvent_" .. chosenType .. "_" .. tostring(milestoneKm) .. "KM"
	eventModel.Parent = chunkModel

	if chosenType == "AbandonedAmbulance" then
		buildAbandonedAmbulanceEvent(eventModel, basePos, sideSign, milestoneKm)
	elseif chosenType == "LockedSupplyCrate" then
		buildLockedSupplyCrateEvent(eventModel, basePos, sideSign, milestoneKm)
	else
		buildFieldGeneratorEvent(eventModel, basePos, sideSign, milestoneKm)
	end
end

local function buildStationThemeDecor(chunkModel: Model, basePos: Vector3, centerZ: number, stationNumber: number)
	if stationNumber == 1 then
		-- 10 KM: Trạm Xăng Bỏ Hoang (2 Trụ bơm xăng đôi đặt gọn vào giữa sân, không chồng lên hàng Loot mép hiên)
		for idx, zOff in ipairs({ -6, 6 }) do
			makeDecorPart(
				chunkModel,
				"FuelPump_" .. tostring(idx),
				Vector3.new(2.2, 5.2, 2.6),
				basePos + Vector3.new(-1.0, 2.6, zOff),
				Color3.fromRGB(205, 55, 45),
				Enum.Material.Metal
			)
		end
	elseif stationNumber == 2 then
		-- 20 KM: Quán Phở Đêm Ven Quốc Lộ (Bàn gỗ đặt lùi vào hiên, tách biệt hoàn toàn khỏi hàng Loot)
		for idx, zOff in ipairs({ -7, 5 }) do
			makeDecorPart(
				chunkModel,
				"PhoTable_" .. tostring(idx),
				Vector3.new(4.2, 2.4, 4.2),
				basePos + Vector3.new(-1.0, 1.2, zOff),
				Color3.fromRGB(135, 92, 52),
				Enum.Material.Wood
			)
		end
	elseif stationNumber == 3 then
		-- 30 KM: Bãi Phế Liệu Rỉ Sét (Container sắt chồng)
		makeDecorPart(
			chunkModel,
			"RustContainerA",
			Vector3.new(8.5, 8.2, 18),
			basePos + Vector3.new(6, 4.1, -14),
			Color3.fromRGB(125, 72, 48),
			Enum.Material.CorrodedMetal
		)
	elseif stationNumber == 4 then
		-- 40 KM: Trạm Kiểm Lâm Sương Mù (Chòi gác gỗ cao)
		makeDecorPart(
			chunkModel,
			"WatchTower",
			Vector3.new(7, 17, 7),
			basePos + Vector3.new(7, 8.5, 14),
			Color3.fromRGB(98, 74, 48),
			Enum.Material.WoodPlanks
		)
	elseif stationNumber == 5 then
		-- 50 KM: Chợ Đêm Không Người (đặt 2 sạp ở mép trước/sau sân trạm để không che khu vực loot trung tâm)
		for idx, zOff in ipairs({ -18.5, 18.5 }) do
			makeDecorPart(
				chunkModel,
				"MarketStallCounter_" .. tostring(idx),
				Vector3.new(4.6, 2.8, 7.6),
				basePos + Vector3.new(-3.2, 1.4, zOff),
				Color3.fromRGB(112, 82, 54),
				Enum.Material.WoodPlanks
			)
			local awning = makeDecorPart(
				chunkModel,
				"MarketStallAwning_" .. tostring(idx),
				Vector3.new(5.8, 0.5, 8.6),
				basePos + Vector3.new(-3.2, 6.2, zOff),
				if idx == 1 then Color3.fromRGB(178, 52, 52) else Color3.fromRGB(48, 102, 165),
				Enum.Material.Fabric
			)
			awning.CastShadow = false
			local awningSnow = makeDecorPart(
				chunkModel,
				"MarketAwningSnow_" .. tostring(idx),
				Vector3.new(5.6, 0.35, 8.4),
				basePos + Vector3.new(-3.2, 6.6, zOff),
				Color3.fromRGB(224, 236, 246),
				Enum.Material.Snow
			)
			awningSnow.CanCollide = false
			awningSnow.CastShadow = false
		end
		local lantern = makeDecorPart(
			chunkModel,
			"MarketNightLantern",
			Vector3.new(1.4, 1.8, 1.4),
			basePos + Vector3.new(-6.2, 7.2, 0),
			Color3.fromRGB(255, 195, 85),
			Enum.Material.Neon
		)
		lantern.CanCollide = false
		lantern.CastShadow = false
		local lanternLight = Instance.new("PointLight")
		lanternLight.Color = Color3.fromRGB(255, 195, 95)
		lanternLight.Brightness = 1.6
		lanternLight.Range = 36
		lanternLight.Shadows = false
		lanternLight.Parent = lantern
	elseif stationNumber == 6 then
		-- 60 KM: Trạm Biến Áp Cao Thế (Trụ biến áp phát sáng xanh)
		for idx, zOff in ipairs({ -8, 8 }) do
			makeDecorPart(
				chunkModel,
				"TransformerCoil_" .. tostring(idx),
				Vector3.new(3.5, 7.5, 3.5),
				basePos + Vector3.new(5, 3.8, zOff),
				Color3.fromRGB(70, 145, 195),
				Enum.Material.Metal
			)
		end
	elseif stationNumber == 7 then
		-- 70 KM: Trạm Trú Bão Tuyết & Nhà Kho Gia Cố trước trận cuối (Update 1.1)
		local depotWarehouse = makeDecorPart(
			chunkModel,
			"SnowShelterWarehouse",
			Vector3.new(10, 9.5, 16),
			basePos + Vector3.new(6.5, 4.75, -18),
			Color3.fromRGB(76, 86, 98),
			Enum.Material.DiamondPlate
		)
		depotWarehouse.CastShadow = false

		local snowBarrier = makeDecorPart(
			chunkModel,
			"SnowWindBarrier",
			Vector3.new(1.8, 4.2, 22),
			basePos + Vector3.new(-10.8, 2.1, 14),
			Color3.fromRGB(165, 185, 202),
			Enum.Material.Metal
		)
		snowBarrier.CastShadow = false

		for idx, zOff in ipairs({ -12, 12 }) do
			local brace = makeDecorPart(
				chunkModel,
				"SnowRoofBrace_" .. tostring(idx),
				Vector3.new(1.2, 11.2, 1.2),
				basePos + Vector3.new(-9.5, 5.6, zOff),
				Color3.fromRGB(82, 92, 104),
				Enum.Material.Metal
			)
			brace.CFrame = CFrame.new(basePos + Vector3.new(-9.5, 5.6, zOff)) * CFrame.Angles(0, 0, math.rad(-10))
		end

		-- Lò sưởi thùng phi cháy ấm đặt ở góc sân sau trạm trú bão tuyết (tách biệt hoàn toàn hàng Loot)
		makeDecorPart(
			chunkModel,
			"WarmthBarrel",
			Vector3.new(2.8, 3.6, 2.8),
			basePos + Vector3.new(-6.0, 1.8, 17.5),
			Color3.fromRGB(68, 54, 48),
			Enum.Material.CorrodedMetal
		)
		local ember = makeDecorPart(
			chunkModel,
			"WarmthBarrelEmber",
			Vector3.new(2.1, 0.7, 2.1),
			basePos + Vector3.new(-6.0, 3.7, 17.5),
			Color3.fromRGB(255, 130, 40),
			Enum.Material.Neon
		)
		ember.CanCollide = false
		ember.CastShadow = false

		local fireLight = Instance.new("PointLight")
		fireLight.Color = Color3.fromRGB(255, 145, 65)
		fireLight.Brightness = 2.0
		fireLight.Range = 40
		fireLight.Shadows = false
		fireLight.Parent = ember

		local emberEmitter = Instance.new("ParticleEmitter")
		emberEmitter.Name = "WarmthSparks"
		emberEmitter.Color = ColorSequence.new(Color3.fromRGB(255, 185, 70), Color3.fromRGB(255, 85, 35))
		emberEmitter.Size = NumberSequence.new(0.32, 0.05)
		emberEmitter.Lifetime = NumberRange.new(0.7, 1.2)
		emberEmitter.Rate = 6
		emberEmitter.Speed = NumberRange.new(3, 6)
		emberEmitter.SpreadAngle = Vector2.new(20, 20)
		emberEmitter.Parent = ember
	elseif stationNumber == 8 then
		-- 80 KM: Cổng Trạm Thu Phí Cuối & Bến An Toàn chắn ngang Quốc lộ!
		makeDecorPart(
			chunkModel,
			"TollPillarLeft",
			Vector3.new(4, 16, 4),
			Vector3.new(-24, 8, centerZ),
			Color3.fromRGB(55, 165, 95),
			Enum.Material.Concrete
		)
		makeDecorPart(
			chunkModel,
			"TollPillarRight",
			Vector3.new(4, 16, 4),
			Vector3.new(24, 8, centerZ),
			Color3.fromRGB(55, 165, 95),
			Enum.Material.Concrete
		)
		local arch = makeDecorPart(
			chunkModel,
			"SafeHavenArch",
			Vector3.new(52, 3.2, 4.5),
			Vector3.new(0, 16.5, centerZ),
			Color3.fromRGB(75, 225, 125),
			Enum.Material.Neon
		)
		arch.CanCollide = false
	end
end

local function buildRoadsideTrader(chunkModel: Model, traderPos: Vector3)
	local traderModel = Instance.new("Model")
	traderModel.Name = "RoadsideTraderBooth"
	traderModel.Parent = chunkModel

	-- NPC Thương Nhân bóng mờ áo choàng & đèn lồng ấm (0% chồng lấn trên sân trạm 40 KM & 70 KM)
	local cloak = makeDecorPart(
		traderModel,
		"TraderCloak",
		Vector3.new(2.4, 4.4, 1.8),
		traderPos + Vector3.new(0, 2.4, 0),
		Color3.fromRGB(48, 36, 56),
		Enum.Material.Fabric
	)
	cloak.CastShadow = false

	local head = makeDecorPart(
		traderModel,
		"TraderHead",
		Vector3.new(1.5, 1.5, 1.5),
		traderPos + Vector3.new(0, 5.2, 0),
		Color3.fromRGB(26, 26, 32),
		Enum.Material.SmoothPlastic
	)
	head.CastShadow = false

	local hat = makeDecorPart(
		traderModel,
		"TraderHat",
		Vector3.new(2.8, 0.45, 2.8),
		traderPos + Vector3.new(0, 6.05, 0),
		Color3.fromRGB(78, 52, 34),
		Enum.Material.Fabric
	)
	hat.CanCollide = false
	hat.CastShadow = false

	local lantern = makeDecorPart(
		traderModel,
		"TraderLantern",
		Vector3.new(0.8, 1.1, 0.8),
		traderPos + Vector3.new(-1.4, 4.1, 0),
		Color3.fromRGB(255, 210, 85),
		Enum.Material.Neon
	)
	lantern.CanCollide = false
	lantern.CastShadow = false

	local traderLight = Instance.new("PointLight")
	traderLight.Color = Color3.fromRGB(255, 205, 95)
	traderLight.Brightness = 1.6
	traderLight.Range = 28
	traderLight.Shadows = false
	traderLight.Parent = lantern

	local signGui = Instance.new("BillboardGui")
	signGui.Name = "TraderBillboard"
	signGui.Size = UDim2.fromOffset(230, 48)
	signGui.StudsOffset = Vector3.new(0, 3.2, 0)
	signGui.MaxDistance = 150
	signGui.Parent = head

	local signLbl = Instance.new("TextLabel")
	signLbl.Size = UDim2.fromScale(1, 1)
	signLbl.BackgroundColor3 = Color3.fromRGB(24, 18, 34)
	signLbl.BackgroundTransparency = 0.16
	signLbl.Font = Enum.Font.GothamBlack
	signLbl.TextScaled = true
	signLbl.TextColor3 = Color3.fromRGB(255, 220, 95)
	signLbl.Text = "THƯƠNG NHÂN VEN ĐƯỜNG\nĐổi Vé Vàng lấy đồ cứu nguy!"
	signLbl.Parent = signGui

	-- 3 kiện hàng bày riêng biệt cạnh Thương Nhân (tối đa 3 cái/món/trạm, chống chồng Prompt)
	for idx, offer in ipairs(GameConfig.ROADSIDE_TRADER.Offers) do
		local stockLeft = GameConfig.ROADSIDE_TRADER.MaxStockPerOffer
		local zOff = (idx - 2) * 3.4
		local crate = makeDecorPart(
			traderModel,
			"TraderOffer_" .. offer.ItemId,
			Vector3.new(1.8, 1.5, 2.2),
			traderPos + Vector3.new(-2.2, 1.0, zOff),
			offer.AccentColor,
			Enum.Material.SmoothPlastic
		)
		crate.CastShadow = false

		local buySound = Instance.new("Sound")
		buySound.SoundId = GameConfig.SOUNDS.LightSwitch
		buySound.Volume = 0.65
		buySound.RollOffMaxDistance = 60
		buySound.Parent = crate

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "BuyTraderItemPrompt"
		prompt.ActionText = string.format("Mua %s (%d Vé)", offer.Label, offer.CostTickets)
		prompt.ObjectText = string.format("Thương Nhân (Còn %d)", stockLeft)
		prompt.HoldDuration = 0.3
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt.Parent = crate

		prompt.Triggered:Connect(function(player: Player)
			if
				stockLeft <= 0
				or not crate.Parent
				or player:GetAttribute("IsDowned") == true
				or not isPlayerWithinRange(player, crate, 16)
			then
				return
			end
			local now = os.clock()
			if lastTraderBuyClock[player] and (now - lastTraderBuyClock[player]) < 0.6 then
				return
			end
			lastTraderBuyClock[player] = now

			local profile = DataManager.GetProfile(player)
			if not profile then
				return
			end
			local maxSlots = if profile.UVHeadlightOwned then 5 else 3
			if #profile.CarriedItems >= maxSlots then
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					"Túi đồ đã đầy (" .. tostring(maxSlots) .. " món)! Hãy cất vào Kho Chung hoặc nạp xe trước khi mua.",
					Color3.fromRGB(255, 130, 80)
				)
				return
			end

			if not DataManager.SpendTickets(player, offer.CostTickets, "Shop", "RoadsideTrader_" .. offer.ItemId) then
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					string.format("Chưa đủ Vé Vàng! Cần %d Vé để mua %s.", offer.CostTickets, offer.Label),
					Color3.fromRGB(255, 95, 85)
				)
				return
			end

			stockLeft -= 1
			table.insert(profile.CarriedItems, offer.ItemId)
			RemotesInit.GetEvent("PlayerInventoryUpdate"):FireClient(player, profile.CarriedItems, profile.SelectedClass)
			buySound:Play()

			if stockLeft <= 0 then
				prompt.Enabled = false
				prompt.ObjectText = "Thương Nhân (Hết hàng)"
				crate.Transparency = 0.65
			else
				prompt.ObjectText = string.format("Thương Nhân (Còn %d)", stockLeft)
			end

			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				string.format("Đã đổi %d Vé Vàng lấy 1 %s từ Thương Nhân!", offer.CostTickets, offer.Label),
				Color3.fromRGB(95, 245, 145)
			)
		end)
	end
end

local function buildRoadsideStation(chunkModel: Model, centerZ: number, stationNumber: number)
	-- Xoay vòng kiến trúc & chủ đề 8 trạm khi chạy Chế Độ Vô Tận vượt 80 KM
	local themeCount = #GameConfig.STATION_THEMES
	local themeIndex = ((stationNumber - 1) % themeCount) + 1
	local stationName = GameConfig.STATION_THEMES[themeIndex]
	local basePos = Vector3.new(35, 0, centerZ)

	makeDecorPart(
		chunkModel,
		"StationPad",
		Vector3.new(26, 2, 56),
		basePos + Vector3.new(0, -0.8, 0),
		Color3.fromRGB(75, 75, 82),
		Enum.Material.Concrete
	)

	makeDecorPart(
		chunkModel,
		"StationRoom",
		Vector3.new(12, 11, 24),
		basePos + Vector3.new(6, 5.5, 0),
		Color3.fromRGB(98, 86, 78),
		Enum.Material.Brick
	)

	makeDecorPart(
		chunkModel,
		"StationCanopy",
		Vector3.new(22, 1, 28),
		basePos + Vector3.new(-1, 11.5, 0),
		Color3.fromRGB(165, 58, 48),
		Enum.Material.Metal
	)

	-- Phủ lớp tuyết mái hiên & ụ tuyết bên hông tại các Trạm trên Tuyến Đèo Bão Tuyết (30 KM - 80 KM)
	if stationNumber >= 3 then
		local snowCap = makeDecorPart(
			chunkModel,
			"StationSnowRoof",
			Vector3.new(21.6, 0.7, 27.6),
			basePos + Vector3.new(-1, 12.35, 0),
			Color3.fromRGB(224, 236, 248),
			Enum.Material.Snow
		)
		snowCap.CanCollide = false
		snowCap.CastShadow = false

		local snowDrift = makeDecorPart(
			chunkModel,
			"StationSnowDrift",
			Vector3.new(5.5, 2.2, 12),
			basePos + Vector3.new(11.5, 0.9, 14),
			Color3.fromRGB(216, 230, 244),
			Enum.Material.Snow
		)
		snowDrift.CanCollide = false
		snowDrift.CastShadow = false
	end

	local beacon = makeDecorPart(
		chunkModel,
		"StationBeacon",
		Vector3.new(1.2, 3.2, 16),
		basePos + Vector3.new(-11.5, 11.8, 0),
		if themeIndex == 8 then Color3.fromRGB(85, 245, 135) else Color3.fromRGB(255, 190, 75),
		Enum.Material.Neon
	)
	beacon.CanCollide = false

	local light = Instance.new("PointLight")
	light.Range = 55
	light.Brightness = 2.2
	light.Shadows = false
	light.Color = beacon.Color
	light.Parent = beacon

	local signGui = Instance.new("BillboardGui")
	signGui.Size = UDim2.fromOffset(260, 64)
	signGui.StudsOffset = Vector3.new(0, 4.5, 0)
	signGui.AlwaysOnTop = false
	signGui.MaxDistance = 230
	signGui.Parent = beacon

	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1, 1)
	title.BackgroundTransparency = 0.2
	title.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	title.TextColor3 = Color3.fromRGB(255, 220, 110)
	title.Font = Enum.Font.GothamBold
	title.TextScaled = true
	title.Text = string.format("[%d KM] %s", stationNumber * GameConfig.STATION_INTERVAL_KM, stationName)
	title.Parent = signGui

	buildStationThemeDecor(chunkModel, basePos, centerZ, themeIndex)

	-- Thương Nhân Ven Đường xuất hiện tại Trạm 40 KM (phía trước hiên) & Trạm 70 KM (cạnh bếp lửa sưởi ấm)
	if themeIndex == 4 then
		buildRoadsideTrader(chunkModel, basePos + Vector3.new(-2.0, 0, -19.0))
	elseif themeIndex == 7 then
		buildRoadsideTrader(chunkModel, basePos + Vector3.new(-0.8, 0, 19.0))
	end

	local lootCount = if stationNumber >= 5 then 6 else 5
	for i = 1, lootCount do
		local chosenItem = LOOT_POOL[math.random(1, #LOOT_POOL)]
		if i == 1 then
			chosenItem = "FuelCan"
		elseif i == 2 then
			chosenItem = "BatteryCell"
		elseif i == 3 and (themeIndex == 3 or themeIndex == 7) then
			chosenItem = "ScrapMetal"
		elseif i == 3 and themeIndex == 2 then
			chosenItem = "Medkit"
		elseif i == 3 and themeIndex == 5 then
			chosenItem = "TicketBundle"
		end
		-- Đặt hàng Loot gọn dọc mép hiên gần xe khách (X = basePos.X - 6.8), 0% chồng lấn đồ trang trí cả 8 trạm
		local itemPos = basePos + Vector3.new(-6.8, 1.6, -12.5 + (i - 1) * 5.0)
		spawnLootPart(chunkModel, chosenItem, itemPos)
	end
end


local OBSTACLE_LANES = { -12.0, 0.0, 12.0 }

local function buildHighwayObstacle(chunkModel: Model, centerZ: number, chunkIndex: number)
	local obsFolder = chunkModel:FindFirstChild("RoadObstacles") :: Folder?
	if not obsFolder then
		local created = Instance.new("Folder")
		created.Name = "RoadObstacles"
		created.Parent = chunkModel
		obsFolder = created
	end
	if not obsFolder then
		return
	end

	-- Mỗi đoạn đường thường (từ chunk 3 trở đi, không trùng trạm dừng) có 1 chướng ngại vật chắn 1 trong 3 làn
	local laneX = OBSTACLE_LANES[((chunkIndex * 7 + math.random(0, 2)) % 3) + 1]
	local obsZ = centerZ + math.random(-65, 65)
	-- Từ mốc 30 KM (chunk 12+) ưu tiên dày đặc biến thể Tảng Băng Đá Sạt Lở (Update 1.1)
	local variant = if chunkIndex >= 12 and (chunkIndex % 2 == 1) then 3 else ((chunkIndex % 3) + 1)

	if variant == 1 then
		-- Biến thể 1: Xác xe tải hỏng rỉ sét kèm thanh phản quang vàng (rất rõ khi bật Đèn Pha!)
		local wreck = makeDecorPart(
			obsFolder,
			"WreckedCarObstacle",
			Vector3.new(9.2, 4.4, 14.0),
			Vector3.new(laneX, 2.2, obsZ),
			Color3.fromRGB(92, 54, 44),
			Enum.Material.CorrodedMetal
		)
		wreck:SetAttribute("IsRoadObstacle", true)
		wreck:SetAttribute("ObstacleName", "XÁC XE TẢI HỎNG")
		BusController.RegisterRoadObstacle(wreck)

		local reflector = makeDecorPart(
			obsFolder,
			"HazardReflector",
			Vector3.new(8.6, 0.7, 0.3),
			Vector3.new(laneX, 2.8, obsZ + 7.1),
			Color3.fromRGB(255, 185, 35),
			Enum.Material.Neon
		)
		reflector.CanCollide = false
		reflector.CastShadow = false
		wreck.Destroying:Connect(function()
			if reflector.Parent then
				reflector:Destroy()
			end
		end)
	elseif variant == 2 then
		-- Biến thể 2: Thân cây cổ thụ đổ ngang một làn đường kèm rào cảnh báo
		local fallenTree = makeDecorPart(
			obsFolder,
			"FallenTreeObstacle",
			Vector3.new(11.0, 3.2, 3.6),
			Vector3.new(laneX, 1.6, obsZ),
			Color3.fromRGB(84, 58, 36),
			Enum.Material.Wood
		)
		fallenTree:SetAttribute("IsRoadObstacle", true)
		fallenTree:SetAttribute("ObstacleName", "CÂY ĐỔ NGANG ĐƯỜNG")
		BusController.RegisterRoadObstacle(fallenTree)

		local strip = makeDecorPart(
			obsFolder,
			"HazardStrip",
			Vector3.new(10.2, 0.5, 0.3),
			Vector3.new(laneX, 2.6, obsZ + 1.95),
			Color3.fromRGB(255, 145, 30),
			Enum.Material.Neon
		)
		strip.CanCollide = false
		strip.CastShadow = false
		fallenTree.Destroying:Connect(function()
			if strip.Parent then
				strip:Destroy()
			end
		end)
	else
		-- Biến thể 3 (Update 1.1 - Tuyến Đèo Bão Tuyết): Tảng Băng Đá Sạt Lở phát ánh xanh băng
		local iceBoulder = makeDecorPart(
			obsFolder,
			"IceBoulderObstacle",
			Vector3.new(10.4, 4.6, 8.2),
			Vector3.new(laneX, 2.3, obsZ),
			Color3.fromRGB(145, 212, 242),
			Enum.Material.Ice
		)
		iceBoulder:SetAttribute("IsRoadObstacle", true)
		iceBoulder:SetAttribute("ObstacleName", "TẢNG BĂNG ĐÁ SẠT LỞ")
		iceBoulder:SetAttribute("ObstacleDamage", GameConfig.BUS.IceObstacleCrashDamage)
		iceBoulder:SetAttribute("ObstacleSlowFactor", GameConfig.BUS.IceObstacleSlowFactor)
		BusController.RegisterRoadObstacle(iceBoulder)

		local crystalCap = makeDecorPart(
			obsFolder,
			"IceCrystalCap",
			Vector3.new(6.2, 3.0, 4.8),
			Vector3.new(laneX, 5.2, obsZ - 0.5),
			Color3.fromRGB(185, 234, 252),
			Enum.Material.Ice
		)
		crystalCap.CanCollide = false
		crystalCap.CastShadow = false
		crystalCap.CFrame = CFrame.new(laneX, 5.2, obsZ - 0.5) * CFrame.Angles(math.rad(12), math.rad(24), math.rad(-14))

		local iceStrip = makeDecorPart(
			obsFolder,
			"IceHazardStrip",
			Vector3.new(9.6, 0.55, 0.3),
			Vector3.new(laneX, 2.9, obsZ + 4.25),
			Color3.fromRGB(115, 235, 255),
			Enum.Material.Neon
		)
		iceStrip.CanCollide = false
		iceStrip.CastShadow = false

		iceBoulder.Destroying:Connect(function()
			if crystalCap.Parent then
				crystalCap:Destroy()
			end
			if iceStrip.Parent then
				iceStrip:Destroy()
			end
		end)
	end
end

local function isDarkTunnelChunk(chunkIndex: number): boolean
	if chunkIndex <= 0 then
		return false
	end
	local cycle = GameConfig.DARK_TUNNEL.CycleChunks
	local modIdx = ((chunkIndex - 1) % cycle) + 1
	return table.find(GameConfig.DARK_TUNNEL.ChunkOffsets, modIdx) ~= nil
end

local function isCollapsedBridgeChunk(chunkIndex: number): boolean
	if chunkIndex <= 0 then
		return false
	end
	local cycle = GameConfig.COLLAPSED_BRIDGE.CycleChunks
	local modIdx = ((chunkIndex - 1) % cycle) + 1
	return table.find(GameConfig.COLLAPSED_BRIDGE.ChunkOffsets, modIdx) ~= nil
end

local function buildCollapsedBridgeSegment(chunkModel: Model, centerZ: number, chunkIndex: number)
	local chunkLen = GameConfig.ROAD_CHUNK_LENGTH
	local halfRoad = GameConfig.ROAD_WIDTH * 0.5
	local railX = halfRoad + 0.8

	-- Lan can thép hai bên cầu treo (CastShadow = false tối ưu Mobile)
	for _, side in ipairs({ -1, 1 }) do
		local rail = makeDecorPart(
			chunkModel,
			"BridgeGuardRail_" .. tostring(side),
			Vector3.new(0.9, 3.0, chunkLen),
			Vector3.new(side * railX, 1.5, centerZ),
			Color3.fromRGB(72, 82, 96),
			Enum.Material.Metal
		)
		rail.CanCollide = false
		rail.CastShadow = false
	end

	-- 2 cặp trụ tháp cầu dây văng cao + dầm ngang thông thủy > 20 studs (0 PointLight thừa)
	for _, zOff in ipairs({ -68, 68 }) do
		for _, side in ipairs({ -1, 1 }) do
			local pylon = makeDecorPart(
				chunkModel,
				"BridgePylon",
				Vector3.new(2.4, 23.0, 2.4),
				Vector3.new(side * (railX + 0.6), 11.5, centerZ + zOff),
				Color3.fromRGB(58, 66, 78),
				Enum.Material.Metal
			)
			pylon.CanCollide = false
			pylon.CastShadow = false

			local beaconTip = makeDecorPart(
				chunkModel,
				"BridgePylonBeacon",
				Vector3.new(1.2, 0.8, 1.2),
				Vector3.new(side * (railX + 0.6), 23.4, centerZ + zOff),
				Color3.fromRGB(145, 195, 255),
				Enum.Material.Neon
			)
			beaconTip.CanCollide = false
			beaconTip.CastShadow = false
		end

		local crossBeam = makeDecorPart(
			chunkModel,
			"BridgeCrossBeam",
			Vector3.new((railX + 0.6) * 2 + 2.4, 1.4, 2.0),
			Vector3.new(0, 21.8, centerZ + zOff),
			Color3.fromRGB(64, 74, 88),
			Enum.Material.Metal
		)
		crossBeam.CanCollide = false
		crossBeam.CastShadow = false
	end

	-- Biển báo đầu cầu quay mặt Back (+Z) đón xe đi hướng -Z
	local signPart = makeDecorPart(
		chunkModel,
		"BridgePortalSign",
		Vector3.new(18, 2.8, 0.5),
		Vector3.new(0, 18.4, centerZ + chunkLen * 0.5 - 1.2),
		Color3.fromRGB(22, 26, 38),
		Enum.Material.Metal
	)
	signPart.CanCollide = false
	signPart.CastShadow = false

	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Back
	sg.LightInfluence = 0
	sg.Brightness = 1.8
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 36
	sg.Parent = signPart

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(18, 22, 38)
	lbl.BorderSizePixel = 0
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(145, 215, 255)
	lbl.Text = "CẦU TREO BÃO SÉT — NÉ HỐ SẬP & CỘT SÉT!"
	lbl.Parent = sg

	-- 2 hố sập mặt cầu lệch làn nhau (luôn chừa 2 làn nguyên vẹn để tài xế đánh lái né mượt)
	local obsFolder = Instance.new("Folder")
	obsFolder.Name = "RoadObstacles"
	obsFolder.Parent = chunkModel

	local laneIdx1 = ((chunkIndex * 5) % 3) + 1
	local laneIdx2 = (laneIdx1 % 3) + 1
	local holeSpecs = {
		{ LaneX = OBSTACLE_LANES[laneIdx1], Z = centerZ + 52 },
		{ LaneX = OBSTACLE_LANES[laneIdx2], Z = centerZ - 52 },
	}
	for idx, spec in ipairs(holeSpecs) do
		local hole = makeDecorPart(
			obsFolder,
			"BridgeGapObstacle_" .. tostring(idx),
			Vector3.new(11.0, 0.45, 11.5),
			Vector3.new(spec.LaneX, 0.16, spec.Z),
			Color3.fromRGB(10, 12, 18),
			Enum.Material.SmoothPlastic
		)
		hole.CanCollide = false
		hole.CastShadow = false
		hole:SetAttribute("IsRoadObstacle", true)
		hole:SetAttribute("ObstacleName", "HỐ SẬP MẶT CẦU")
		hole:SetAttribute("ObstacleDamage", GameConfig.COLLAPSED_BRIDGE.BridgeHoleDamage)
		hole:SetAttribute("ObstacleSlowFactor", GameConfig.COLLAPSED_BRIDGE.BridgeHoleSlowFactor)
		BusController.RegisterRoadObstacle(hole)

		local warnBar = makeDecorPart(
			obsFolder,
			"BridgeHoleWarnBar_" .. tostring(idx),
			Vector3.new(10.6, 0.55, 0.45),
			Vector3.new(spec.LaneX, 0.65, spec.Z + 5.95),
			Color3.fromRGB(255, 92, 68),
			Enum.Material.Neon
		)
		warnBar.CanCollide = false
		warnBar.CastShadow = false
		hole.Destroying:Connect(function()
			if warnBar.Parent then
				warnBar:Destroy()
			end
		end)
	end
end

local function buildDarkTunnelSegment(chunkModel: Model, centerZ: number)
	local chunkLen = GameConfig.ROAD_CHUNK_LENGTH
	local halfRoad = GameConfig.ROAD_WIDTH * 0.5
	local wallX = halfRoad + 1.8

	-- Hai vách bê tông ngoài mép lòng đường & trần hầm thông thủy cao ~19.7 studs (CastShadow = false tối ưu Mobile)
	for _, side in ipairs({ -1, 1 }) do
		local wall = makeDecorPart(
			chunkModel,
			"TunnelWall_" .. tostring(side),
			Vector3.new(2.6, 20.5, chunkLen),
			Vector3.new(side * wallX, 10.25, centerZ),
			Color3.fromRGB(44, 48, 54),
			Enum.Material.Concrete
		)
		wall.CastShadow = false
	end

	local ceiling = makeDecorPart(
		chunkModel,
		"TunnelCeiling",
		Vector3.new(wallX * 2 + 2.6, 2.2, chunkLen),
		Vector3.new(0, 21.0, centerZ),
		Color3.fromRGB(34, 38, 44),
		Enum.Material.Concrete
	)
	ceiling.CastShadow = false

	-- 4 khung vòm gia cố + 6 dải đèn cam mờ dọc 2 bên tường (0 PointLight thừa để giữ mượt Mobile)
	for _, zOff in ipairs({ -90, -30, 30, 90 }) do
		local ribTop = makeDecorPart(
			chunkModel,
			"TunnelArchRib",
			Vector3.new(wallX * 2 - 1.0, 1.1, 2.4),
			Vector3.new(0, 19.6, centerZ + zOff),
			Color3.fromRGB(58, 62, 70),
			Enum.Material.Metal
		)
		ribTop.CanCollide = false
		ribTop.CastShadow = false
	end

	for _, zOff in ipairs({ -80, 0, 80 }) do
		for _, side in ipairs({ -1, 1 }) do
			local strip = makeDecorPart(
				chunkModel,
				"TunnelWallStrip",
				Vector3.new(0.28, 0.45, 14),
				Vector3.new(side * (wallX - 1.42), 14.5, centerZ + zOff),
				Color3.fromRGB(235, 150, 48),
				Enum.Material.Neon
			)
			strip.CanCollide = false
			strip.CastShadow = false
		end
	end

	-- Biển cảnh báo trên cổng vào đường hầm quay đúng mặt Back (+Z) đón xe đi hướng -Z
	local portalSign = makeDecorPart(
		chunkModel,
		"TunnelPortalSign",
		Vector3.new(18, 2.8, 0.5),
		Vector3.new(0, 18.2, centerZ + chunkLen * 0.5 - 0.8),
		Color3.fromRGB(24, 26, 34),
		Enum.Material.Metal
	)
	portalSign.CanCollide = false
	portalSign.CastShadow = false

	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Back
	sg.LightInfluence = 0
	sg.Brightness = 1.8
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 36
	sg.Parent = portalSign

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(26, 18, 16)
	lbl.BorderSizePixel = 0
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(255, 185, 65)
	lbl.Text = "HẦM XUYÊN NÚI TỐI ĐEN — BẬT ĐÈN PHA [F]!"
	lbl.Parent = sg
end

local function buildHighwayScenery(
	chunkModel: Model,
	centerZ: number,
	chunkIndex: number,
	hasStationOnRight: boolean,
	isSnowPassZone: boolean,
	isTunnelChunk: boolean
)
	-- Không đặt cọc tiêu hay cây thông trong đoạn hầm để tránh xuyên vách bê tông
	if isTunnelChunk then
		return
	end
	-- 1. Cọc tiêu phản quang dọc hai mép đường tạo cảm giác tốc độ mạnh trong đêm (tối ưu Mobile)
	local reflectorColor = if isSnowPassZone
		then Color3.fromRGB(115, 228, 255)
		else Color3.fromRGB(255, 185, 55)
	for _, zOff in ipairs({ -82, 0, 82 }) do
		for _, side in ipairs({ -1, 1 }) do
			if not (hasStationOnRight and side == 1) then
				local postX = side * (GameConfig.ROAD_WIDTH * 0.5 + 1.6)
				local post = makeDecorPart(
					chunkModel,
					"RoadReflectorPost",
					Vector3.new(0.45, 2.3, 0.45),
					Vector3.new(postX, 1.15, centerZ + zOff),
					Color3.fromRGB(215, 220, 228),
					Enum.Material.SmoothPlastic
				)
				post.CanCollide = false
				post.CastShadow = false

				local tip = makeDecorPart(
					chunkModel,
					"RoadReflectorTip",
					Vector3.new(0.52, 0.42, 0.52),
					Vector3.new(postX, 2.1, centerZ + zOff),
					reflectorColor,
					Enum.Material.Neon
				)
				tip.CanCollide = false
				tip.CastShadow = false
			end
		end
	end

	-- 2. Hàng cây thông 2 tầng tán & đá tảng ven lề sâu (|X| = 52..62, tránh tuyệt đối lòng đường & trạm dừng)
	local leafColor = if isSnowPassZone then Color3.fromRGB(178, 206, 224) else Color3.fromRGB(24, 52, 34)
	local upperLeafColor = if isSnowPassZone then Color3.fromRGB(218, 234, 246) else Color3.fromRGB(32, 68, 44)
	local leafMat = if isSnowPassZone then Enum.Material.Snow else Enum.Material.Grass
	for idx, zOff in ipairs({ -70, 55 }) do
		for _, side in ipairs({ -1, 1 }) do
			if not (hasStationOnRight and side == 1) then
				local treeX = side * (52 + ((chunkIndex * 5 + idx * 3) % 10))
				local trunk = makeDecorPart(
					chunkModel,
					"RoadsidePineTrunk",
					Vector3.new(1.7, 9.0, 1.7),
					Vector3.new(treeX, 4.5, centerZ + zOff),
					Color3.fromRGB(72, 50, 34),
					Enum.Material.Wood
				)
				trunk.CanCollide = false
				trunk.CastShadow = false

				local canopyLow = makeDecorPart(
					chunkModel,
					"RoadsidePineCanopyLower",
					Vector3.new(9.2, 6.2, 9.2),
					Vector3.new(treeX, 10.6, centerZ + zOff),
					leafColor,
					leafMat
				)
				canopyLow.CanCollide = false
				canopyLow.CastShadow = false

				local canopyHigh = makeDecorPart(
					chunkModel,
					"RoadsidePineCanopyUpper",
					Vector3.new(5.4, 6.5, 5.4),
					Vector3.new(treeX, 16.4, centerZ + zOff),
					upperLeafColor,
					leafMat
				)
				canopyHigh.CanCollide = false
				canopyHigh.CastShadow = false

				if idx == 1 and ((chunkIndex + side) % 2 == 0) then
					local rock = makeDecorPart(
						chunkModel,
						"RoadsideBoulder",
						Vector3.new(4.6, 2.8, 4.2),
						Vector3.new(treeX - side * 8.0, 1.2, centerZ + zOff + 18),
						if isSnowPassZone then Color3.fromRGB(165, 184, 198) else Color3.fromRGB(74, 78, 84),
						if isSnowPassZone then Enum.Material.Snow else Enum.Material.Slate
					)
					rock.CanCollide = false
					rock.CastShadow = false
				end
			end
		end
	end

	-- 3. Biển báo cột mốc đặc biệt bên lề trái (1.5 KM, 30 KM Đèo Bão Tuyết, 75 KM Cảnh Báo Boss)
	local signText: string? = nil
	local signColor = Color3.fromRGB(255, 220, 95)
	if chunkIndex == 1 then
		signText = "QUỐC LỘ ĐÊM -> 80 KM | GIỮ ĐÈN PHA [F]"
	elseif chunkIndex == 12 then
		signText = "30 KM: ĐÈO BÃO TUYẾT! BĂNG QUÁI SỢ CÒI [H]"
		signColor = Color3.fromRGB(130, 238, 255)
	elseif chunkIndex == 30 then
		signText = "75 KM: SẮP TỚI TRẠM THU PHÍ 80 KM - CẢNH BÁO BOSS!"
		signColor = Color3.fromRGB(255, 115, 85)
	end

	if signText then
		local signPost = makeDecorPart(
			chunkModel,
			"HighwaySignPost",
			Vector3.new(0.7, 9.0, 0.7),
			Vector3.new(-26.5, 4.5, centerZ + 40),
			Color3.fromRGB(85, 92, 102),
			Enum.Material.Metal
		)
		signPost.CanCollide = false
		signPost.CastShadow = false

		local signBoard = makeDecorPart(
			chunkModel,
			"HighwaySignBoard",
			Vector3.new(9.5, 3.2, 0.4),
			Vector3.new(-26.5, 8.2, centerZ + 40),
			Color3.fromRGB(24, 34, 48),
			Enum.Material.Metal
		)
		signBoard.CanCollide = false
		signBoard.CastShadow = false

		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Back
		sg.LightInfluence = 0
		sg.Brightness = 1.6
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 36
		sg.Parent = signBoard

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundColor3 = Color3.fromRGB(20, 28, 42)
		lbl.BorderSizePixel = 0
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextScaled = true
		lbl.TextWrapped = true
		lbl.TextColor3 = signColor
		lbl.Text = signText
		lbl.Parent = sg
	end
end

local function createChunk(chunkIndex: number): Model
	local chunkLen = GameConfig.ROAD_CHUNK_LENGTH
	local centerZ = -50 - (chunkIndex - 0.5) * chunkLen

	local chunk = Instance.new("Model")
	chunk.Name = "RoadChunk_" .. tostring(chunkIndex)
	chunk.Parent = roadFolder

	-- Từ mốc 30 KM (chunk 12+) bước vào Tuyến Đèo Bão Tuyết: chuyển lề đường sang tuyết mà không thêm Part
	local isSnowPassZone = chunkIndex >= 12
	local roadsideMilestoneKm = getRoadsideEventMilestoneKm(chunkIndex)
	local hasStation = chunkIndex > 0 and (chunkIndex % 4 == 0)
	local isTunnel = (not hasStation) and (roadsideMilestoneKm == nil) and isDarkTunnelChunk(chunkIndex)
	local isBridge = (not hasStation)
		and (roadsideMilestoneKm == nil)
		and (not isTunnel)
		and isCollapsedBridgeChunk(chunkIndex)

	local asphalt = makeDecorPart(
		chunk,
		"Asphalt",
		Vector3.new(GameConfig.ROAD_WIDTH, 2, chunkLen),
		Vector3.new(0, -1, centerZ),
		if isBridge
			then Color3.fromRGB(64, 70, 80)
			elseif isSnowPassZone then Color3.fromRGB(54, 62, 74)
			else Color3.fromRGB(42, 44, 48),
		if isBridge then Enum.Material.Concrete else Enum.Material.Asphalt
	)
	asphalt.CastShadow = false

	-- Trên Cầu Treo Bão Sét mở trống vực sâu hai bên (không đặt lề rừng ForestShoulder)
	if not isBridge then
		for _, side in ipairs({ -1, 1 }) do
			local shoulder = makeDecorPart(
				chunk,
				"ForestShoulder",
				Vector3.new(75, 2, chunkLen),
				Vector3.new(side * (GameConfig.ROAD_WIDTH * 0.5 + 37.5), -1.1, centerZ),
				if isSnowPassZone then Color3.fromRGB(192, 214, 232) else Color3.fromRGB(28, 42, 32),
				if isSnowPassZone then Enum.Material.Snow else Enum.Material.Grass
			)
			shoulder.CastShadow = false
		end
	end

	for dash = 0, 5 do
		local line = makeDecorPart(
			chunk,
			"CenterLine",
			Vector3.new(0.7, 0.08, 18),
			Vector3.new(0, 0.05, centerZ - chunkLen * 0.42 + dash * 40),
			Color3.fromRGB(215, 175, 55),
			Enum.Material.SmoothPlastic
		)
		line.CanCollide = false
		line.CastShadow = false
	end

	-- Mỗi 10 KM dựng Trạm; mốc lẻ dựng Sự kiện; chunk 19/21 dựng Hầm Tối; chunk 25/27 dựng Cầu Treo Bão Sét
	if hasStation then
		local stationNum = math.floor(chunkIndex / 4)
		buildRoadsideStation(chunk, centerZ, stationNum)
	elseif roadsideMilestoneKm ~= nil then
		buildRoadsideRandomEvent(chunk, centerZ, roadsideMilestoneKm)
	elseif isBridge then
		buildCollapsedBridgeSegment(chunk, centerZ, chunkIndex)
	else
		if isTunnel then
			buildDarkTunnelSegment(chunk, centerZ)
		end
		if chunkIndex >= 3 then
			buildHighwayObstacle(chunk, centerZ, chunkIndex)
		end
	end

	buildHighwayScenery(chunk, centerZ, chunkIndex, hasStation, isSnowPassZone, isTunnel or isBridge)

	return chunk
end

function ChunkAndLootManager.ResetAll()
	lastProcessedChunkIdx = nil
	for idx, model in pairs(activeChunks) do
		model:Destroy()
		activeChunks[idx] = nil
	end
	if roadFolder then
		roadFolder:ClearAllChildren()
	end
	for idx = 1, GameConfig.CHUNKS_AHEAD do
		activeChunks[idx] = createChunk(idx)
	end
end

function ChunkAndLootManager.Init()
	local existing = Workspace:FindFirstChild("GeneratedHighway") :: Folder?
	if existing then
		existing:Destroy()
	end
	roadFolder = Instance.new("Folder")
	roadFolder.Name = "GeneratedHighway"
	roadFolder.Parent = Workspace

	if not traderCleanupBound then
		traderCleanupBound = true
		Players.PlayerRemoving:Connect(function(plr: Player)
			lastTraderBuyClock[plr] = nil
		end)
	end

	ChunkAndLootManager.ResetAll()
end

function ChunkAndLootManager.UpdateForBusZ(currentZ: number)
	local chunkLen = GameConfig.ROAD_CHUNK_LENGTH
	local currentChunkIdx = math.max(1, math.floor((-50 - currentZ) / chunkLen) + 1)
	if currentChunkIdx == lastProcessedChunkIdx then
		return
	end
	lastProcessedChunkIdx = currentChunkIdx

	for idx = currentChunkIdx, currentChunkIdx + GameConfig.CHUNKS_AHEAD do
		if not activeChunks[idx] then
			activeChunks[idx] = createChunk(idx)
		end
	end

	-- Dọn sạch các đoạn đường đã bỏ xa phía sau để tiết kiệm bộ nhớ cho Mobile
	for idx, model in pairs(activeChunks) do
		if idx < (currentChunkIdx - GameConfig.CHUNKS_BEHIND) then
			model:Destroy()
			activeChunks[idx] = nil
		end
	end
end

return ChunkAndLootManager
