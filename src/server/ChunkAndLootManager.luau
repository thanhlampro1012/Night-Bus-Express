--!strict
-- Sinh tự động Quốc lộ vô tận, dọn đoạn cũ tiết kiệm RAM Mobile và dựng 8 Trạm dừng kiến trúc riêng biệt mỗi 10 KM

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))
local Theme = require(Shared:WaitForChild("Theme"))

local ServerFolder = script.Parent :: Instance
local DataManager = require(ServerFolder:WaitForChild("DataManager"))
local MonsterDirector = require(ServerFolder:WaitForChild("MonsterDirector"))
local BusController = require(ServerFolder:WaitForChild("BusController"))
local RoadsideBuilder = require(ServerFolder:WaitForChild("RoadsideBuilder"))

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
	prompt.ActionText = "Nhặt"
	prompt.ObjectText = itemInfo.DisplayName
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
				"Nhặt được " .. tostring(actualAdded) .. " vé.",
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
				"Túi đầy rồi, " .. tostring(maxSlots) .. " món. Mang về xe đã.",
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

local function attachEventBillboard(anchorPart: BasePart, _milestoneKm: number, titleText: string, _accentColor: Color3)
	local label = string.upper(string.sub(titleText, 1, 1)) .. string.sub(titleText, 2)
	Theme.FloatingLabel(anchorPart, "RoadsideEventBillboard", label, Theme.COLOR.Bone, 4.8, 170)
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
					"Lục đồ ở %s làm động bụi cây. Có %d bóng đen đang ra.",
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
	prompt.ActionText = "Cạy khóa"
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
				string.format("Mở được %s: %d vé và một tấm sắt.", cfg.DisplayName, actualAdded),
				Color3.fromRGB(255, 220, 85)
			)
		else
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				string.format(
					"Mở được %s: %d vé. Túi đầy nên tấm sắt để cạnh hòm.",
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
	prompt.ActionText = "Tháo ắc quy"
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
				string.format("Tháo được một bình ắc quy từ %s.", cfg.DisplayName),
				Color3.fromRGB(95, 220, 255)
			)
		else
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				string.format("Tháo được ắc quy từ %s. Túi đầy nên để tạm cạnh máy.", cfg.DisplayName),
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

	Theme.FloatingLabel(head, "TraderBillboard", "Bán đồ xe đêm", Theme.COLOR.Sign, 2.6, 110)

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
		prompt.ActionText = string.format("Mua, %d vé", offer.CostTickets)
		prompt.ObjectText = string.format("%s, còn %d", offer.Label, stockLeft)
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
					"Túi đầy rồi. Cất bớt vào kho xe rồi hãy mua.",
					Color3.fromRGB(255, 130, 80)
				)
				return
			end

			if not DataManager.SpendTickets(player, offer.CostTickets, "Shop", "RoadsideTrader_" .. offer.ItemId) then
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					string.format("Chưa đủ vé. Cần %d vé để mua %s.", offer.CostTickets, offer.Label),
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
				prompt.ObjectText = offer.Label .. ", hết hàng"
				crate.Transparency = 0.65
			else
				prompt.ObjectText = string.format("%s, còn %d", offer.Label, stockLeft)
			end

			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				string.format("Trả %d vé, lấy %s.", offer.CostTickets, offer.Label),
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

	RoadsideBuilder.BuildStationShell(
		chunkModel,
		basePos,
		themeIndex,
		stationName,
		stationNumber * GameConfig.STATION_INTERVAL_KM
	)

	-- Phủ lớp tuyết mái hiên & ụ tuyết bên hông tại các Trạm trên Tuyến Đèo Bão Tuyết (30 KM - 80 KM)
	if stationNumber >= 3 then
		local snowCap = makeDecorPart(
			chunkModel,
			"StationSnowRoof",
			Vector3.new(21.6, 0.7, 27.6),
			basePos + Vector3.new(-1, 12.2, 0),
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

	RoadsideBuilder.BuildStationExtras(chunkModel, basePos, themeIndex)
	if themeIndex == 8 then
		RoadsideBuilder.BuildTollGate(chunkModel, centerZ)
	end

	-- Thương Nhân Ven Đường xuất hiện tại Trạm 40 KM (phía trước hiên) & Trạm 70 KM (cạnh bếp lửa sưởi ấm)
	if themeIndex == 4 then
		buildRoadsideTrader(chunkModel, basePos + Vector3.new(-2.0, 0, -19.0))
	elseif themeIndex == 7 then
		buildRoadsideTrader(chunkModel, basePos + Vector3.new(-1.6, 0, 18.6))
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

local function buildHighwayObstacle(chunkModel: Model, centerZ: number, chunkIndex: number, laneIndex: number)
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

	-- Mỗi vật cản chắn đúng 1 trong 3 làn, luôn còn làn trống để né
	local laneX = OBSTACLE_LANES[laneIndex] or 0
	local obsZ = centerZ + math.random(-26, 26)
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
		wreck:SetAttribute("ObstacleName", "xác xe tải")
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
		fallenTree:SetAttribute("ObstacleName", "cây đổ")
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
		iceBoulder:SetAttribute("ObstacleName", "tảng băng sạt xuống")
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
	lbl.BackgroundColor3 = Color3.fromRGB(236, 196, 60)
	lbl.BorderSizePixel = 0
	lbl.Font = Theme.FONT.Sign
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(34, 28, 22)
	lbl.Text = "Cầu yếu, giảm tốc độ"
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
		hole:SetAttribute("ObstacleName", "hố sập trên cầu")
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
	lbl.BackgroundColor3 = Color3.fromRGB(236, 196, 60)
	lbl.BorderSizePixel = 0
	lbl.Font = Theme.FONT.Sign
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(34, 28, 22)
	lbl.Text = "Vào hầm, bật đèn"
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

	-- 3. Biển báo cột mốc đặc biệt bên lề trái (1.5 KM, 30 KM Đèo Bão Tuyết, 75 KM Cảnh Báo Boss)
	local signText: string? = nil
	local signColor = Color3.fromRGB(246, 246, 236)
	if chunkIndex == 1 then
		signText = "Trạm thu phí 80 km"
	elseif chunkIndex == 12 then
		signText = "Đèo tuyết, bấm còi khi vào cua"
	elseif chunkIndex == 30 then
		signText = "Trạm thu phí còn 5 km"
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
			Vector3.new(12, 3.4, 0.4),
			Vector3.new(-26.5, 9.2, centerZ + 40),
			Color3.fromRGB(24, 92, 60),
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
		lbl.BackgroundColor3 = Color3.fromRGB(24, 92, 60)
		lbl.BorderSizePixel = 0
		lbl.Font = Theme.FONT.Sign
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
			elseif isSnowPassZone then Color3.fromRGB(86, 94, 106)
			else Color3.fromRGB(76, 76, 78),
		if isBridge then Enum.Material.Concrete else Enum.Material.Asphalt
	)
	asphalt.CastShadow = false

	-- Trên Cầu Treo Bão Sét mở trống vực sâu hai bên (không đặt lề rừng ForestShoulder)
	if not isBridge then
		for _, side in ipairs({ -1, 1 }) do
			local shoulder = makeDecorPart(
				chunk,
				"ForestShoulder",
				Vector3.new(210, 2, chunkLen),
				Vector3.new(side * (GameConfig.ROAD_WIDTH * 0.5 + 105), -1.1, centerZ),
				if isSnowPassZone then Color3.fromRGB(192, 214, 232) else Color3.fromRGB(66, 84, 52),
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
			Color3.fromRGB(238, 196, 74),
			Enum.Material.SmoothPlastic
		)
		line.CanCollide = false
		line.CastShadow = false
	end

	-- Vạch trắng hai mép đường để tài xế thấy lề trong sương
	for _, side in ipairs({ -1, 1 }) do
		local edge = makeDecorPart(
			chunk,
			"EdgeLine",
			Vector3.new(0.5, 0.08, chunkLen),
			Vector3.new(side * (GameConfig.ROAD_WIDTH * 0.5 - 1.2), 0.05, centerZ),
			Color3.fromRGB(226, 224, 214),
			Enum.Material.SmoothPlastic
		)
		edge.CanCollide = false
		edge.CastShadow = false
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
			-- Càng về sau vật cản càng dày: 1 vật, rồi 2 vật lệch làn nhau từ km 20
			local firstLane = math.random(1, 3)
			buildHighwayObstacle(chunk, centerZ + 58, chunkIndex, firstLane)
			if chunkIndex >= 8 then
				buildHighwayObstacle(chunk, centerZ - 58, chunkIndex + 1, ((firstLane + math.random(0, 1)) % 3) + 1)
			end
		end
	end

	buildHighwayScenery(chunk, centerZ, chunkIndex, hasStation, isSnowPassZone, isTunnel or isBridge)
	if not isTunnel and not isBridge then
		RoadsideBuilder.BuildScenery(chunk, centerZ, chunkIndex, hasStation or roadsideMilestoneKm ~= nil, roadsideMilestoneKm ~= nil)
	end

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
