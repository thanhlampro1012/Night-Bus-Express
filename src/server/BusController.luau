--!strict
-- Điều khiển vật lý Xe Khách Đêm, âm thanh động cơ 3D, nhiên liệu, ắc-quy, đèn pha, hàn giáp cửa và tái khởi tạo chuyến đi

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))

local ServerFolder = script.Parent :: Instance
local DataManager = require(ServerFolder:WaitForChild("DataManager"))
local DownedReviveManager = require(ServerFolder:WaitForChild("DownedReviveManager"))
local WorldBuilder = require(ServerFolder:WaitForChild("WorldBuilder"))
local DailyQuestManager = require(ServerFolder:WaitForChild("DailyQuestManager"))

local function lockBusServerOwnership(busModel: Model)
	local ch = busModel.PrimaryPart
	if ch and not ch.Anchored then
		pcall(function()
			ch:SetNetworkOwner(nil)
		end)
	end
end

local BusController = {}

export type BusRuntimeState = {
	BusModel: Model,
	CurrentZ: number,
	LateralX: number,
	CurrentSpeed: number,
	Fuel: number,
	MaxFuel: number,
	Battery: number,
	MaxBattery: number,
	ChassisHealth: number,
	MaxChassisHealth: number,
	HeadlightsOn: boolean,
	DistanceKm: number,
	GameEnded: boolean,
}

local function crewHasUVHeadlightPass(playersList: { Player }): boolean
	for _, plr in ipairs(playersList) do
		local prof = DataManager.GetProfile(plr)
		if prof and prof.UVHeadlightOwned then
			return true
		end
	end
	return false
end

-- Cache RAM danh sách RoadObstacles thay vì quét Workspace:GetChildren() ở 20 Hz (giảm GC tối đa)
local activeRoadObstacles: { BasePart } = {}

function BusController.RegisterRoadObstacle(obstaclePart: BasePart)
	if table.find(activeRoadObstacles, obstaclePart) ~= nil then
		return
	end
	table.insert(activeRoadObstacles, obstaclePart)
	obstaclePart.Destroying:Connect(function()
		local idx = table.find(activeRoadObstacles, obstaclePart)
		if idx then
			table.remove(activeRoadObstacles, idx)
		end
	end)
end

local function checkHighwayObstacleCollision(busX: number, busZ: number): (boolean, number, string, number)
	for idx = #activeRoadObstacles, 1, -1 do
		local item = activeRoadObstacles[idx]
		if not item.Parent then
			table.remove(activeRoadObstacles, idx)
			continue
		end
		local dx = math.abs(busX - item.Position.X)
		local dz = math.abs(busZ - item.Position.Z)
		local halfW = 5.6 + item.Size.X * 0.5
		local halfL = 12.6 + item.Size.Z * 0.5
		if dx < halfW and dz < halfL then
			local damageAttr = tonumber(item:GetAttribute("ObstacleDamage"))
			local damage = if damageAttr and damageAttr > 0
				then damageAttr
				else GameConfig.BUS.ObstacleCrashDamage
			local nameAttr = item:GetAttribute("ObstacleName")
			local obsName = if typeof(nameAttr) == "string" and #nameAttr > 0
				then nameAttr
				else "vật cản trên đường"
			local slowAttr = tonumber(item:GetAttribute("ObstacleSlowFactor"))
			local slowFactor = if slowAttr and slowAttr > 0 and slowAttr < 1 then slowAttr else 0.35
			table.remove(activeRoadObstacles, idx)
			item:Destroy()
			return true, damage, obsName, slowFactor
		end
	end
	return false, 0, "", 0.35
end

local INITIAL_ORIGIN = Vector3.new(0, 3.2, 6)
local state: BusRuntimeState? = nil
local lastControlClick: { [Player]: number } = {}
local lastMedkitUse: { [Player]: number } = {}
local lastEndlessToggle: { [Player]: number } = {}
local lastCargoToggle: { [Player]: number } = {}
local lastNightmareToggle: { [Player]: number } = {}
local onBumpCallbacks: { () -> () } = {}
local guestBatteryMultiplier = 1.0
local tollBossMercy = 1.0
local strandedSeconds = 0
local truckHelpUsed = false
local onEmergencyHornCallbacks: { (Vector3, Player) -> boolean } = {}
local trunkItems: { string } = {}
local endlessModeEnabled = false
local cargoContractEnabled = false
local nightmareModeEnabled = false
local appliedHullVisualLevel = 0
local obstacleCheckAccum = 0
local networkOwnerAuditAccum = 0
local frostChillUntil = 0
local frostSpeedRatio = 1.0
local brakeLightsLit = false
local reverseLightsLit = false
local hornBrakeFlashUntil = 0
local trackedDriverPlayer: Player? = nil
local driverIdleSeconds = 0
local driverAfkWarned = false
local lastGlobalModeToggleClock = 0
local engineSmokeActive = false
local stormLightningAccum = 0
local bridgeLightningSession = 0
local bridgeLightningFolder: Folder? = nil
local smoothedSteer = 0
local smoothedPitch = 0
local lastSteppedSpeed = 0
local activeTurnSignalSide = 0

local function isCurrentZInCollapsedBridge(currentZ: number): boolean
	if currentZ > -50 then
		return false
	end
	local chunkIdx = math.floor((-50 - currentZ) / GameConfig.ROAD_CHUNK_LENGTH) + 1
	if chunkIdx <= 0 then
		return false
	end
	local cycle = GameConfig.COLLAPSED_BRIDGE.CycleChunks
	local modIdx = ((chunkIdx - 1) % cycle) + 1
	return table.find(GameConfig.COLLAPSED_BRIDGE.ChunkOffsets, modIdx) ~= nil
end

local function clearBridgeLightningVisuals()
	bridgeLightningSession += 1
	stormLightningAccum = 0
	if bridgeLightningFolder and bridgeLightningFolder.Parent then
		bridgeLightningFolder:ClearAllChildren()
	end
end

local function spawnBridgeLightningStrike(busModel: Model, targetX: number, targetZ: number)
	if not bridgeLightningFolder or not bridgeLightningFolder.Parent then
		local f = Instance.new("Folder")
		f.Name = "ActiveBridgeLightning"
		f.Parent = Workspace
		bridgeLightningFolder = f
	end
	local folderRef = bridgeLightningFolder
	if not folderRef then
		return
	end

	local mySession = bridgeLightningSession
	-- Cột báo trước (Telegraph) hình trụ đứng xanh tím cảnh báo 1.4s để tài xế đánh lái né kịp
	local telegraph = Instance.new("Part")
	telegraph.Name = "BridgeLightningTelegraph"
	telegraph.Shape = Enum.PartType.Cylinder
	telegraph.Anchored = true
	telegraph.CanCollide = false
	telegraph.CastShadow = false
	telegraph.Material = Enum.Material.Neon
	telegraph.Color = Color3.fromRGB(130, 175, 255)
	telegraph.Transparency = 0.58
	telegraph.Size = Vector3.new(28, 3.6, 3.6)
	telegraph.CFrame = CFrame.new(targetX, 14, targetZ) * CFrame.Angles(0, 0, math.rad(90))
	telegraph.Parent = folderRef

	task.delay(GameConfig.COLLAPSED_BRIDGE.LightningTelegraphSeconds, function()
		if bridgeLightningSession ~= mySession or not state or state.GameEnded or not telegraph.Parent then
			if telegraph.Parent then
				telegraph:Destroy()
			end
			return
		end

		telegraph.Color = Color3.fromRGB(235, 248, 255)
		telegraph.Transparency = 0.08
		telegraph.Size = Vector3.new(34, 5.4, 5.4)

		local hitX = math.abs(state.LateralX - targetX) < 7.5
		local hitZ = math.abs(state.CurrentZ - targetZ) < 15.5
		if hitX and hitZ then
			local dmg = GameConfig.COLLAPSED_BRIDGE.LightningDamage
			state.ChassisHealth = math.max(0, state.ChassisHealth - dmg)
			local chassis = busModel.PrimaryPart
			local crashSnd = if chassis then chassis:FindFirstChild("CrashSound") :: Sound? else nil
			if crashSnd then
				crashSnd:Play()
			end
			RemotesInit.GetEvent("ClientFeedbackFX"):FireAllClients("LightningHit", 1.0)
			RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
				string.format(
					"Sét đánh trúng xe, khung xe mất %d. Thấy cột sáng xanh thì đổi làn ngay.",
					dmg
				),
				Color3.fromRGB(160, 210, 255)
			)
		end

		task.delay(0.22, function()
			if telegraph.Parent then
				telegraph:Destroy()
			end
		end)
	end)
end

local function updateEngineDamageSmoke(busModel: Model, shouldEmit: boolean)
	if engineSmokeActive == shouldEmit then
		return
	end
	engineSmokeActive = shouldEmit
	local frontHood = busModel:FindFirstChild("FrontHood")
	local att = if frontHood then frontHood:FindFirstChild("HoodSmokeAttachment") else nil
	local smoke = if att then att:FindFirstChild("EngineDamageSmoke") else nil
	if smoke and smoke:IsA("ParticleEmitter") then
		smoke.Enabled = shouldEmit
	end
end

local function canPlayerToggleExpeditionMode(player: Player): boolean
	if not state then
		return false
	end
	local now = os.clock()
	if (now - lastGlobalModeToggleClock) < 0.9 then
		return false
	end
	if #Players:GetPlayers() >= 2 then
		local driverSeat = state.BusModel:FindFirstChild("DriverSeat")
		local occ = if driverSeat and driverSeat:IsA("VehicleSeat") then driverSeat.Occupant else nil
		local occParent = if occ then occ.Parent else nil
		local activeDriver = if occParent and occParent:IsA("Model")
			then Players:GetPlayerFromCharacter(occParent)
			else nil
		if activeDriver and activeDriver ~= player then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				string.format("%s đang cầm lái, chỉ tài xế mới đổi được chế độ chuyến.", activeDriver.DisplayName),
				Color3.fromRGB(255, 195, 90)
			)
			return false
		end
	end
	lastGlobalModeToggleClock = now
	return true
end

local function updateBrakeLightVisuals(busModel: Model, isBraking: boolean)
	if brakeLightsLit == isBraking then
		return
	end
	brakeLightsLit = isBraking
	for _, lampName in ipairs({ "TailLightLeft", "TailLightRight" }) do
		local lamp = busModel:FindFirstChild(lampName)
		if lamp and lamp:IsA("BasePart") then
			lamp.Material = Enum.Material.Neon
			lamp.Color = if isBraking then Color3.fromRGB(255, 56, 44) else Color3.fromRGB(150, 26, 24)
		end
	end
end

local function updateReverseLightVisuals(busModel: Model, isReversing: boolean)
	if reverseLightsLit == isReversing then
		return
	end
	reverseLightsLit = isReversing
	for _, lampName in ipairs({ "ReverseLightLeft", "ReverseLightRight" }) do
		local lamp = busModel:FindFirstChild(lampName)
		if lamp and lamp:IsA("BasePart") then
			lamp.Material = if isReversing then Enum.Material.Neon else Enum.Material.SmoothPlastic
			lamp.Color = if isReversing then Color3.fromRGB(245, 250, 255) else Color3.fromRGB(130, 136, 145)
		end
	end
end

local function updateTrunkVisuals(busModel: Model)
	local trunk = busModel:FindFirstChild("BusTrunk")
	if not trunk or not trunk:IsA("BasePart") then
		return
	end
	local maxCap = GameConfig.BUS_TRUNK.MaxItems
	local count = #trunkItems
	local topItemId = if count > 0 then trunkItems[count] else nil
	local topItemSpec = if topItemId then GameConfig.LOOT_ITEMS[topItemId] else nil
	local topLabel = if topItemSpec then topItemSpec.DisplayName else "trống"

	local gui = trunk:FindFirstChild("TrunkStatusGui")
	local lbl = if gui then gui:FindFirstChild("TrunkLabel") else nil
	if lbl and lbl:IsA("TextLabel") then
		lbl.Text = string.format("Kho xe %d/%d", count, maxCap)
	end

	local storePrompt = trunk:FindFirstChild("StoreTrunkPrompt") :: ProximityPrompt?
	if storePrompt then
		storePrompt.ObjectText = string.format("Kho xe, đang có %d/%d món", count, maxCap)
	end

	local takePrompt = trunk:FindFirstChild("TakeTrunkPrompt") :: ProximityPrompt?
	if takePrompt then
		takePrompt.ObjectText = if count > 0
			then string.format("%s, trong kho %d/%d", topLabel, count, maxCap)
			else "Kho xe đang trống"
	end
end

function BusController.IsEndlessMode(): boolean
	return endlessModeEnabled
end

function BusController.IsCargoContractActive(): boolean
	return cargoContractEnabled
end

function BusController.IsNightmareMode(): boolean
	return nightmareModeEnabled
end

local function updateSpecialCargoVisual(busModel: Model, isActive: boolean)
	local crate = busModel:FindFirstChild("SpecialCargoCrate")
	if crate and crate:IsA("BasePart") then
		crate.Transparency = if isActive then 0 else 1
		local gui = crate:FindFirstChild("CargoBadgeGui")
		if gui and gui:IsA("BillboardGui") then
			gui.Enabled = isActive
		end
	end
end

function BusController.RegisterHornBlastCallback(callback: (Vector3, Player) -> boolean)
	table.insert(onEmergencyHornCallbacks, callback)
end

-- Khách trên xe phản ứng mỗi khi xe đâm vào vật cản
function BusController.RegisterBumpCallback(callback: () -> ())
	table.insert(onBumpCallbacks, callback)
end

function BusController.SetGuestBatteryMultiplier(mult: number)
	guestBatteryMultiplier = math.clamp(mult, 1.0, 3.0)
end

function BusController.SetTollBossMercy(mult: number)
	tollBossMercy = math.clamp(mult, 0.3, 1.0)
end

function BusController.GetTollBossMercy(): number
	return tollBossMercy
end

function BusController.GetStrandedSeconds(): number
	return strandedSeconds
end

function BusController.ApplyFrostChill(durationSec: number, speedCapRatio: number)
	local now = os.clock()
	frostChillUntil = math.max(frostChillUntil, now + math.max(0.2, durationSec))
	frostSpeedRatio = math.clamp(speedCapRatio, 0.35, 1.0)
end

function BusController.ClearFrostChill()
	frostChillUntil = 0
	frostSpeedRatio = 1.0
end

local function playChassisSound(busModel: Model, soundName: string)
	local chassis = busModel.PrimaryPart
	local snd = if chassis then chassis:FindFirstChild(soundName) :: Sound? else nil
	if snd then
		snd:Play()
	end
end

local function isPlayerNearPart(player: Player, targetPart: Instance?, maxStuds: number): boolean
	if not targetPart or not targetPart:IsA("BasePart") then
		return false
	end
	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not root then
		return false
	end
	return (root.Position - targetPart.Position).Magnitude <= maxStuds
end

local function getAverageWindowArmor(busModel: Model): number
	local windowFolder = busModel:FindFirstChild("WindowFolder")
	if not windowFolder then
		return 100
	end
	local total = 0
	local count = 0
	for _, child in ipairs(windowFolder:GetChildren()) do
		if child:IsA("BasePart") then
			total += (tonumber(child:GetAttribute("ArmorHealth")) or 100)
			count += 1
		end
	end
	return if count > 0 then (total / count) else 100
end

local function getMinWindowArmor(busModel: Model): number
	local windowFolder = busModel:FindFirstChild("WindowFolder")
	if not windowFolder then
		return 100
	end
	local minArmor: number? = nil
	for _, child in ipairs(windowFolder:GetChildren()) do
		if child:IsA("BasePart") then
			local armor = tonumber(child:GetAttribute("ArmorHealth")) or 100
			if not minArmor or armor < minArmor then
				minArmor = armor
			end
		end
	end
	return if minArmor then minArmor else 100
end

local function updateTurnSignalVisuals(busModel: Model, steerVal: number, now: number)
	local desiredSide = if steerVal < -0.2 then -1 elseif steerVal > 0.2 then 1 else 0
	local blinkOn = (desiredSide ~= 0) and (math.floor(now * 3.2) % 2 == 0)
	local effectiveCode = if blinkOn then desiredSide else 0
	if effectiveCode == activeTurnSignalSide then
		return
	end
	activeTurnSignalSide = effectiveCode

	local leftSig = busModel:FindFirstChild("TurnSignalLeft")
	if leftSig and leftSig:IsA("BasePart") then
		local isLit = (effectiveCode == -1)
		leftSig.Material = if isLit then Enum.Material.Neon else Enum.Material.SmoothPlastic
		leftSig.Color = if isLit then Color3.fromRGB(255, 175, 45) else Color3.fromRGB(125, 72, 24)
	end
	local rightSig = busModel:FindFirstChild("TurnSignalRight")
	if rightSig and rightSig:IsA("BasePart") then
		local isLit = (effectiveCode == 1)
		rightSig.Material = if isLit then Enum.Material.Neon else Enum.Material.SmoothPlastic
		rightSig.Color = if isLit then Color3.fromRGB(255, 175, 45) else Color3.fromRGB(125, 72, 24)
	end
end

local function updateHeadlightVisuals(busModel: Model, isOn: boolean)
	for _, lampName in ipairs({ "HeadlightLeft", "HeadlightRight" }) do
		local lamp = busModel:FindFirstChild(lampName) :: BasePart?
		if lamp then
			lamp.Material = if isOn then Enum.Material.Neon else Enum.Material.SmoothPlastic
			lamp.Color = if isOn then Color3.fromRGB(255, 245, 185) else Color3.fromRGB(85, 85, 92)
			local spot = lamp:FindFirstChild("BeamLight") :: SpotLight?
			if spot then
				spot.Enabled = isOn
			end
		end
	end
	for _, coneName in ipairs({ "HeadlightConeLeft", "HeadlightConeRight" }) do
		local cone = busModel:FindFirstChild(coneName)
		if cone and cone:IsA("BasePart") then
			cone:SetAttribute("HeadlightsLit", isOn)
			cone.Transparency = if isOn then 0.92 else 1
		end
	end
end

local function consumeMatchingItem(player: Player, expectedRestoreType: string): (boolean, number)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return false, 0
	end
	for idx, itemId in ipairs(profile.CarriedItems) do
		local itemInfo = GameConfig.LOOT_ITEMS[itemId]
		if itemInfo and itemInfo.RestoreType == expectedRestoreType then
			table.remove(profile.CarriedItems, idx)
			profile.ConsumedStarterThisRun = true
			RemotesInit.GetEvent("PlayerInventoryUpdate"):FireClient(player, profile.CarriedItems, profile.SelectedClass)
			return true, itemInfo.Amount
		end
	end
	return false, 0
end

local function applyBusSkinForDriver(player: Player)
	if not state or state.GameEnded or state.DistanceKm > GameConfig.SAFE_CLASS_SWITCH_KM then
		return
	end
	local profile = DataManager.GetProfile(player)
	if not profile then
		return
	end
	local skinId = profile.SelectedBusSkin
	local prevSkin = state.BusModel:GetAttribute("ActiveBusSkin")
	if WorldBuilder.ApplyBusSkin(state.BusModel, skinId) and prevSkin ~= skinId then
		local skinSpec = GameConfig.BUS_SKINS[skinId]
		if skinSpec then
			RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
				string.format("%s cầm lái chiếc %s.", player.DisplayName, skinSpec.DisplayName),
				Color3.fromRGB(255, 220, 110)
			)
		end
	end
end

local function applyBusUpgradesForDriver(player: Player)
	if not state or state.GameEnded or state.DistanceKm > GameConfig.SAFE_CLASS_SWITCH_KM then
		return
	end
	local profile = DataManager.GetProfile(player)
	if not profile then
		return
	end
	local fuelLvl = profile.BusUpgrades["FuelTank"] or 0
	local batLvl = profile.BusUpgrades["BatteryPack"] or 0
	local hullLvl = profile.BusUpgrades["ReinforcedHull"] or 0

	local targetMaxFuel = GameConfig.BUS.MaxFuel + fuelLvl * GameConfig.BUS_UPGRADES.FuelTank.BonusPerLevel
	local targetMaxBat = GameConfig.BUS.MaxBattery + batLvl * GameConfig.BUS_UPGRADES.BatteryPack.BonusPerLevel
	local targetMaxHull = GameConfig.BUS.MaxChassisHealth
		+ hullLvl * GameConfig.BUS_UPGRADES.ReinforcedHull.BonusPerLevel

	local upgradedAny = false
	if targetMaxFuel > state.MaxFuel then
		state.Fuel += (targetMaxFuel - state.MaxFuel)
		state.MaxFuel = targetMaxFuel
		upgradedAny = true
	end
	if targetMaxBat > state.MaxBattery then
		state.Battery += (targetMaxBat - state.MaxBattery)
		state.MaxBattery = targetMaxBat
		upgradedAny = true
	end
	if targetMaxHull > state.MaxChassisHealth then
		state.ChassisHealth += (targetMaxHull - state.MaxChassisHealth)
		state.MaxChassisHealth = targetMaxHull
		upgradedAny = true
	end
	if hullLvl > appliedHullVisualLevel then
		appliedHullVisualLevel = hullLvl
		WorldBuilder.UpdateHullVisual(state.BusModel, hullLvl)
	end

	if upgradedAny then
		RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
			string.format(
				"Xe của %s đã lắp đồ độ: bình xăng %d, ắc quy %d, khung %d.",
				player.DisplayName,
				math.floor(state.MaxFuel),
				math.floor(state.MaxBattery),
				math.floor(state.MaxChassisHealth)
			),
			Color3.fromRGB(255, 215, 95)
		)
	end
end

function BusController.ApplyDriverUpgradesIfInSafeZone(player: Player)
	if not state or state.GameEnded or state.DistanceKm > GameConfig.SAFE_CLASS_SWITCH_KM then
		return
	end
	local driverSeat = state.BusModel:FindFirstChild("DriverSeat")
	if not driverSeat or not driverSeat:IsA("VehicleSeat") then
		return
	end
	local occ = driverSeat.Occupant
	local occParent = if occ then occ.Parent else nil
	local seatedPlayer = if occParent and occParent:IsA("Model") then Players:GetPlayerFromCharacter(occParent) else nil
	if seatedPlayer == player then
		applyBusUpgradesForDriver(player)
	end
end

function BusController.ApplyDriverSkinIfInSafeZone(player: Player)
	if not state or state.GameEnded or state.DistanceKm > GameConfig.SAFE_CLASS_SWITCH_KM then
		return
	end
	local driverSeat = state.BusModel:FindFirstChild("DriverSeat")
	if not driverSeat or not driverSeat:IsA("VehicleSeat") then
		return
	end
	local occ = driverSeat.Occupant
	local occParent = if occ then occ.Parent else nil
	local seatedPlayer = if occParent and occParent:IsA("Model") then Players:GetPlayerFromCharacter(occParent) else nil
	if seatedPlayer == player then
		applyBusSkinForDriver(player)
	end
end

function BusController.ResetForNewExpedition()
	if not state then
		return
	end
	local busModel = state.BusModel
	local chassis = busModel.PrimaryPart
	-- Tách an toàn toàn bộ ghế ngồi (xóa SeatWeld trước khi PivotTo để tránh kéo lệch khung xe)
	for _, desc in ipairs(busModel:GetDescendants()) do
		if desc:IsA("VehicleSeat") or desc:IsA("Seat") then
			local seatWeld = desc:FindFirstChild("SeatWeld")
			if seatWeld then
				seatWeld:Destroy()
			end
			local occ = desc.Occupant
			if occ then
				occ.Sit = false
			end
		end
	end

	state.CurrentZ = INITIAL_ORIGIN.Z
	state.LateralX = 0
	state.CurrentSpeed = 0
	state.MaxFuel = GameConfig.BUS.MaxFuel
	state.Fuel = state.MaxFuel
	state.MaxBattery = GameConfig.BUS.MaxBattery
	state.Battery = state.MaxBattery
	state.MaxChassisHealth = GameConfig.BUS.MaxChassisHealth
	state.ChassisHealth = state.MaxChassisHealth
	state.HeadlightsOn = true
	state.DistanceKm = 0
	state.GameEnded = false
	frostChillUntil = 0
	frostSpeedRatio = 1.0
	hornBrakeFlashUntil = 0
	trackedDriverPlayer = nil
	driverIdleSeconds = 0
	driverAfkWarned = false
	smoothedSteer = 0
	smoothedPitch = 0
	lastSteppedSpeed = 0
	clearBridgeLightningVisuals()
	table.clear(trunkItems)
	table.clear(activeRoadObstacles)
	endlessModeEnabled = false
	cargoContractEnabled = false
	nightmareModeEnabled = false
	appliedHullVisualLevel = 0
	guestBatteryMultiplier = 1.0
	tollBossMercy = 1.0
	strandedSeconds = 0
	truckHelpUsed = false
	DataManager.SetRunTicketMultiplier(1.0)

	updateHeadlightVisuals(busModel, true)
	updateBrakeLightVisuals(busModel, false)
	updateReverseLightVisuals(busModel, false)
	updateTurnSignalVisuals(busModel, 0, os.clock())
	updateEngineDamageSmoke(busModel, false)
	updateSpecialCargoVisual(busModel, false)
	WorldBuilder.ApplyBusSkin(busModel, "ClassicYellow")
	WorldBuilder.UpdateRouteSignMode(busModel, false, false)
	WorldBuilder.UpdateHullVisual(busModel, 0)
	updateTrunkVisuals(busModel)

	local windowFolder = busModel:FindFirstChild("WindowFolder")
	if windowFolder then
		for _, winPart in ipairs(windowFolder:GetChildren()) do
			if winPart:IsA("BasePart") then
				winPart:SetAttribute("ArmorHealth", GameConfig.BUS.MaxWindowArmor)
				winPart.Transparency = 0
				winPart.CanCollide = true
				local prompt = winPart:FindFirstChild("RepairWindowPrompt") :: ProximityPrompt?
				if prompt then
					prompt.ObjectText = "Tấm chắn còn 100%"
				end
			end
		end
	end

	if chassis then
		local alignPos = chassis:FindFirstChild("BusAlignPosition") :: AlignPosition?
		local alignOri = chassis:FindFirstChild("BusAlignOrientation") :: AlignOrientation?
		if alignPos and alignOri then
			alignPos.Position = INITIAL_ORIGIN
			alignOri.CFrame = CFrame.new(INITIAL_ORIGIN)
		end
		busModel:PivotTo(CFrame.new(INITIAL_ORIGIN))
		lockBusServerOwnership(busModel)
	end
end

function BusController.Init(busModel: Model)
	local chassis = busModel.PrimaryPart
	if not chassis then
		return
	end
	state = {
		BusModel = busModel,
		CurrentZ = chassis.Position.Z,
		LateralX = 0,
		CurrentSpeed = 0,
		Fuel = GameConfig.BUS.MaxFuel,
		MaxFuel = GameConfig.BUS.MaxFuel,
		Battery = GameConfig.BUS.MaxBattery,
		MaxBattery = GameConfig.BUS.MaxBattery,
		ChassisHealth = GameConfig.BUS.MaxChassisHealth,
		MaxChassisHealth = GameConfig.BUS.MaxChassisHealth,
		HeadlightsOn = true,
		DistanceKm = 0,
		GameEnded = false,
	}

	updateHeadlightVisuals(busModel, true)

	lockBusServerOwnership(busModel)
	WorldBuilder.ApplyBusSkin(busModel, "ClassicYellow")
	for _, desc in ipairs(busModel:GetDescendants()) do
		if desc:IsA("VehicleSeat") or desc:IsA("Seat") then
			desc:GetPropertyChangedSignal("Occupant"):Connect(function()
				lockBusServerOwnership(busModel)
				task.defer(lockBusServerOwnership, busModel)
				if desc:IsA("VehicleSeat") and desc.Name == "DriverSeat" then
					local occ = desc.Occupant
					local occParent = if occ then occ.Parent else nil
					if occParent and occParent:IsA("Model") then
						local driverPlr = Players:GetPlayerFromCharacter(occParent)
						if driverPlr then
							applyBusSkinForDriver(driverPlr)
							applyBusUpgradesForDriver(driverPlr)
						end
					end
				end
			end)
		end
	end

	local engineSnd = chassis:FindFirstChild("EngineSound") :: Sound?
	if engineSnd and not engineSnd.IsPlaying then
		engineSnd:Play()
	end

	-- Tương tác nạp Xăng / Ắc-quy bên hông xe
	local refuelPoint = busModel:FindFirstChild("RefuelPoint")
	local supplyPrompt = if refuelPoint then refuelPoint:FindFirstChild("SupplyBusPrompt") :: ProximityPrompt? else nil
	if supplyPrompt then
		supplyPrompt.Triggered:Connect(function(player: Player)
			if
				not state
				or state.GameEnded
				or player:GetAttribute("IsDowned") == true
				or not isPlayerNearPart(player, refuelPoint, 18)
			then
				return
			end
			local needFuel = state.Fuel < (state.MaxFuel - 0.5)
			local needBattery = state.Battery < (state.MaxBattery - 0.5)

			if needFuel then
				local usedFuel, fuelAmt = consumeMatchingItem(player, "Fuel")
				if usedFuel then
					state.Fuel = math.min(state.MaxFuel, state.Fuel + fuelAmt)
					playChassisSound(state.BusModel, "RepairSound")
					RemotesInit.GetEvent("GameBannerAlert"):FireClient(
						player,
						"Đổ thêm " .. tostring(fuelAmt) .. "% xăng.",
						Color3.fromRGB(95, 235, 130)
					)
					return
				end
			end

			if needBattery then
				local usedBat, batAmt = consumeMatchingItem(player, "Battery")
				if usedBat then
					state.Battery = math.min(state.MaxBattery, state.Battery + batAmt)
					playChassisSound(state.BusModel, "SwitchSound")
					RemotesInit.GetEvent("GameBannerAlert"):FireClient(
						player,
						"Thay bình ắc quy, thêm " .. tostring(batAmt) .. "% điện.",
						Color3.fromRGB(95, 210, 255)
					)
					return
				end
			end

			if (not needFuel) and (not needBattery) then
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					"Xăng và điện đều đầy rồi.",
					Color3.fromRGB(115, 230, 255)
				)
				return
			end

			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Trong túi chưa có can xăng hay ắc quy. Trạm nào cũng có, nằm dọc mép hiên.",
				Color3.fromRGB(255, 185, 75)
			)
		end)
	end

	-- Tương tác hàn Giáp cho 4 cửa sổ xe
	local windowFolder = busModel:FindFirstChild("WindowFolder")
	if windowFolder then
		for _, winPart in ipairs(windowFolder:GetChildren()) do
			if winPart:IsA("BasePart") then
				local prompt = winPart:FindFirstChild("RepairWindowPrompt") :: ProximityPrompt?
				if prompt then
					prompt.Triggered:Connect(function(player: Player)
						if
							not state
							or state.GameEnded
							or player:GetAttribute("IsDowned") == true
							or not isPlayerNearPart(player, winPart, 17)
						then
							return
						end
						local currentArmor = tonumber(winPart:GetAttribute("ArmorHealth")) or 0
						if currentArmor >= GameConfig.BUS.MaxWindowArmor then
							RemotesInit.GetEvent("GameBannerAlert"):FireClient(
								player,
								"Tấm chắn này còn nguyên.",
								Color3.fromRGB(115, 230, 255)
							)
							return
						end
						local ok, baseRepair = consumeMatchingItem(player, "Armor")
						if not ok then
							RemotesInit.GetEvent("GameBannerAlert"):FireClient(
								player,
								"Cần một tấm sắt để hàn lại chỗ này.",
								Color3.fromRGB(255, 185, 75)
							)
							return
						end

						local profile = DataManager.GetProfile(player)
						local classInfo = if profile then GameConfig.CLASSES[profile.SelectedClass] else nil
						local mult = if classInfo then classInfo.ArmorRepairMultiplier else 1.0
						local newArmor = math.min(GameConfig.BUS.MaxWindowArmor, currentArmor + math.floor(baseRepair * mult))

						winPart:SetAttribute("ArmorHealth", newArmor)
						winPart.Transparency = if newArmor >= 70 then 0 elseif newArmor > 0 then 0.30 else 0.85
						winPart.CanCollide = newArmor > 0
						prompt.ObjectText = "Tấm chắn còn " .. tostring(newArmor) .. "%"
						playChassisSound(state.BusModel, "RepairSound")
						local repairSparks = winPart:FindFirstChild("RepairSparks")
						if repairSparks and repairSparks:IsA("ParticleEmitter") then
							repairSparks:Emit(18)
						end
						DailyQuestManager.AddQuestProgress(player, "RepairWindows", 1)
						DailyQuestManager.IncrementAchievementStat(player, "TotalRepairs", 1)
						DataManager.IncrementRunStat(player, "RunWindowRepairs", 1)
					end)
				end
			end
		end
	end

	-- Kho Đồ Chung trên xe (BusTrunk): chia sẻ vật phẩm giữa tổ đội 4 người
	local busTrunk = busModel:FindFirstChild("BusTrunk")
	if busTrunk and busTrunk:IsA("BasePart") then
		updateTrunkVisuals(busModel)
		local storePrompt = busTrunk:FindFirstChild("StoreTrunkPrompt") :: ProximityPrompt?
		if storePrompt then
			storePrompt.Triggered:Connect(function(player: Player)
				if
					not state
					or state.GameEnded
					or player:GetAttribute("IsDowned") == true
					or not isPlayerNearPart(player, busTrunk, 17)
				then
					return
				end
				local profile = DataManager.GetProfile(player)
				if not profile then
					return
				end
				if #profile.CarriedItems == 0 then
					RemotesInit.GetEvent("GameBannerAlert"):FireClient(
						player,
						"Túi đang trống, chưa có gì để cất.",
						Color3.fromRGB(255, 185, 75)
					)
					return
				end
				if #trunkItems >= GameConfig.BUS_TRUNK.MaxItems then
					RemotesInit.GetEvent("GameBannerAlert"):FireClient(
						player,
						string.format("Kho xe đầy rồi, %d/%d món.", #trunkItems, GameConfig.BUS_TRUNK.MaxItems),
						Color3.fromRGB(255, 130, 80)
					)
					return
				end

				local itemId = table.remove(profile.CarriedItems, #profile.CarriedItems)
				if not itemId then
					return
				end
				-- Đánh dấu đã tiêu đồ đầu trận để chống exploit đổi Class farm đồ bỏ vào Kho Chung
				profile.ConsumedStarterThisRun = true
				table.insert(trunkItems, itemId)
				updateTrunkVisuals(state.BusModel)
				playChassisSound(state.BusModel, "SwitchSound")
				RemotesInit.GetEvent("PlayerInventoryUpdate"):FireClient(player, profile.CarriedItems, profile.SelectedClass)

				local itemSpec = GameConfig.LOOT_ITEMS[itemId]
				local displayName = if itemSpec then itemSpec.DisplayName else itemId
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					string.format("Cất %s vào kho xe, %d/%d món.", displayName, #trunkItems, GameConfig.BUS_TRUNK.MaxItems),
					Color3.fromRGB(125, 225, 255)
				)
			end)
		end

		local takePrompt = busTrunk:FindFirstChild("TakeTrunkPrompt") :: ProximityPrompt?
		if takePrompt then
			takePrompt.Triggered:Connect(function(player: Player)
				if
					not state
					or state.GameEnded
					or player:GetAttribute("IsDowned") == true
					or not isPlayerNearPart(player, busTrunk, 17)
				then
					return
				end
				local profile = DataManager.GetProfile(player)
				if not profile then
					return
				end
				if #trunkItems == 0 then
					RemotesInit.GetEvent("GameBannerAlert"):FireClient(
						player,
						"Kho xe đang trống.",
						Color3.fromRGB(255, 185, 75)
					)
					return
				end
				local maxSlots = if profile.UVHeadlightOwned then 5 else 3
				if #profile.CarriedItems >= maxSlots then
					RemotesInit.GetEvent("GameBannerAlert"):FireClient(
						player,
						"Túi đầy rồi, chỉ mang được " .. tostring(maxSlots) .. " món.",
						Color3.fromRGB(255, 130, 80)
					)
					return
				end

				local itemId = table.remove(trunkItems, #trunkItems)
				if not itemId then
					return
				end
				table.insert(profile.CarriedItems, itemId)
				updateTrunkVisuals(state.BusModel)
				playChassisSound(state.BusModel, "SwitchSound")
				RemotesInit.GetEvent("PlayerInventoryUpdate"):FireClient(player, profile.CarriedItems, profile.SelectedClass)

				local itemSpec = GameConfig.LOOT_ITEMS[itemId]
				local displayName = if itemSpec then itemSpec.DisplayName else itemId
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					string.format("Lấy %s ra khỏi kho xe.", displayName),
					Color3.fromRGB(100, 240, 150)
				)
			end)
		end
	end

	-- Bật/tắt Chế Độ Vô Tận (Endless 80+ KM) tại vùng an toàn đầu bến
	RemotesInit.GetEvent("ToggleEndlessModeRequest").OnServerEvent:Connect(function(player: Player)
		if not state or state.GameEnded or player:GetAttribute("IsDowned") == true then
			return
		end
		local now = os.clock()
		if lastEndlessToggle[player] and (now - lastEndlessToggle[player]) < 0.5 then
			return
		end
		lastEndlessToggle[player] = now

		local char = player.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local busPrimary = state.BusModel.PrimaryPart
		if not root or not busPrimary or (root.Position - busPrimary.Position).Magnitude > 60 then
			return
		end
		if state.DistanceKm > GameConfig.SAFE_CLASS_SWITCH_KM then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Chế độ này chỉ chọn được lúc xe còn ở bến.",
				Color3.fromRGB(255, 185, 75)
			)
			return
		end
		if not canPlayerToggleExpeditionMode(player) then
			return
		end

		endlessModeEnabled = not endlessModeEnabled
		WorldBuilder.UpdateRouteSignMode(state.BusModel, nightmareModeEnabled, endlessModeEnabled)
		if endlessModeEnabled then
			RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
				player.DisplayName .. " chọn chạy không điểm dừng. Qua 80 km xe vẫn đi tiếp.",
				Color3.fromRGB(255, 175, 70)
			)
		else
			RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
				player.DisplayName .. " đổi lại chuyến thường, về bến ở 80 km.",
				Color3.fromRGB(130, 225, 255)
			)
		end
	end)

	-- Nút bấm HUD: Bật/tắt đèn pha (F) & Phanh/Còi khẩn cấp (H)
	local controlRemote = RemotesInit.GetEvent("ToggleBusControl")
	controlRemote.OnServerEvent:Connect(function(player: Player, action: any)
		if not state or state.GameEnded or typeof(action) ~= "string" or player:GetAttribute("IsDowned") == true then
			return
		end
		local now = os.clock()
		if lastControlClick[player] and (now - lastControlClick[player]) < 0.35 then
			return
		end
		lastControlClick[player] = now

		local char = player.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local busPrimary = state.BusModel.PrimaryPart
		if not root or not busPrimary or (root.Position - busPrimary.Position).Magnitude > 28 then
			return
		end

		if action == "ToggleLights" then
			if player == trackedDriverPlayer then
				driverIdleSeconds = 0
				driverAfkWarned = false
			end
			if state.Battery <= 0 then
				state.HeadlightsOn = false
			else
				state.HeadlightsOn = not state.HeadlightsOn
			end
			updateHeadlightVisuals(state.BusModel, state.HeadlightsOn)
			playChassisSound(state.BusModel, "SwitchSound")
		elseif action == "EmergencyHornBrake" then
			if player == trackedDriverPlayer then
				driverIdleSeconds = 0
				driverAfkWarned = false
			end
			playChassisSound(state.BusModel, "HornSound")
			hornBrakeFlashUntil = os.clock() + 1.0
			local counteredMonster = false
			for _, hornCb in ipairs(onEmergencyHornCallbacks) do
				if hornCb(busPrimary.Position, player) then
					counteredMonster = true
				end
			end
			if counteredMonster then
				-- Phá băng Băng Quái: giữ đà chạy êm (chỉ giảm nhẹ 22%) và dùng riêng banner phá băng
				state.CurrentSpeed = state.CurrentSpeed * 0.78
				RemotesInit.GetEvent("ClientFeedbackFX"):FireAllClients("HornBlast", 0.65)
			else
				state.CurrentSpeed = state.CurrentSpeed * 0.35
				RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
					player.DisplayName .. " bấm còi gọi mọi người lên xe.",
					Color3.fromRGB(255, 220, 95)
				)
			end
		end
	end)

	-- Bật/tắt Hợp Đồng Hàng Hóa Đặc Biệt (+100 Vé tại 80 KM | +12% xăng, -6% tốc độ) tại Bến <= 1.5 KM
	RemotesInit.GetEvent("ToggleCargoContractRequest").OnServerEvent:Connect(function(player: Player)
		if not state or state.GameEnded or player:GetAttribute("IsDowned") == true then
			return
		end
		local now = os.clock()
		if lastCargoToggle[player] and (now - lastCargoToggle[player]) < 0.5 then
			return
		end
		lastCargoToggle[player] = now

		local char = player.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local busPrimary = state.BusModel.PrimaryPart
		if not root or not busPrimary or (root.Position - busPrimary.Position).Magnitude > 60 then
			return
		end
		if state.DistanceKm > GameConfig.SAFE_CLASS_SWITCH_KM then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Hàng gửi chỉ nhận hoặc trả được lúc xe còn ở bến.",
				Color3.fromRGB(255, 185, 75)
			)
			return
		end
		if not canPlayerToggleExpeditionMode(player) then
			return
		end

		cargoContractEnabled = not cargoContractEnabled
		updateSpecialCargoVisual(state.BusModel, cargoContractEnabled)
		if cargoContractEnabled then
			RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
				string.format(
					"%s nhận chở thêm kiện hàng. Tới 80 km được trả %d vé, xe nặng nên tốn xăng hơn.",
					player.DisplayName,
					GameConfig.CARGO_CONTRACT.BonusTicketsAt80KM
				),
				Color3.fromRGB(255, 215, 75)
			)
		else
			RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
				player.DisplayName .. " đã trả kiện hàng lại bến.",
				Color3.fromRGB(165, 195, 225)
			)
		end
	end)

	-- Bật/tắt Chế Độ Độ Khó Ác Mộng (+50% Vé Vàng | Quái mạnh & dồn dập hơn) tại Bến <= 1.5 KM
	RemotesInit.GetEvent("ToggleNightmareModeRequest").OnServerEvent:Connect(function(player: Player)
		if not state or state.GameEnded or player:GetAttribute("IsDowned") == true then
			return
		end
		local now = os.clock()
		if lastNightmareToggle[player] and (now - lastNightmareToggle[player]) < 0.5 then
			return
		end
		lastNightmareToggle[player] = now

		local char = player.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local busPrimary = state.BusModel.PrimaryPart
		if not root or not busPrimary or (root.Position - busPrimary.Position).Magnitude > 60 then
			return
		end
		if state.DistanceKm > GameConfig.SAFE_CLASS_SWITCH_KM then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Đêm trăng máu chỉ chọn được lúc xe còn ở bến.",
				Color3.fromRGB(255, 185, 75)
			)
			return
		end
		if not canPlayerToggleExpeditionMode(player) then
			return
		end

		nightmareModeEnabled = not nightmareModeEnabled
		DataManager.SetRunTicketMultiplier(
			if nightmareModeEnabled then GameConfig.NIGHTMARE_MODE.TicketBonusMultiplier else 1.0
		)
		WorldBuilder.UpdateRouteSignMode(state.BusModel, nightmareModeEnabled, endlessModeEnabled)
		if nightmareModeEnabled then
			RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
				player.DisplayName .. " chọn đêm trăng máu. Quái dữ hơn, bù lại vé được thêm một nửa.",
				Color3.fromRGB(255, 82, 82)
			)
		else
			RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
				player.DisplayName .. " đổi lại đêm thường.",
				Color3.fromRGB(130, 225, 255)
			)
		end
	end)

	-- Dọn sạch bảng cooldown khi người chơi rời phòng để tránh rò rỉ bộ nhớ
	Players.PlayerRemoving:Connect(function(plr: Player)
		lastControlClick[plr] = nil
		lastMedkitUse[plr] = nil
		lastEndlessToggle[plr] = nil
		lastCargoToggle[plr] = nil
		lastNightmareToggle[plr] = nil
		if trackedDriverPlayer == plr then
			trackedDriverPlayer = nil
			driverIdleSeconds = 0
			driverAfkWarned = false
		end
	end)

	-- Dùng Hộp Cứu Thương từ HUD [Q]
	RemotesInit.GetEvent("UseCarriedItemRequest").OnServerEvent:Connect(function(player: Player)
		if not state or state.GameEnded then
			return
		end
		local now = os.clock()
		if lastMedkitUse[player] and (now - lastMedkitUse[player]) < 0.5 then
			return
		end
		lastMedkitUse[player] = now

		local char = player.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local busPrimary = state.BusModel.PrimaryPart
		if not hum or hum.Health <= 0 or not root or not busPrimary then
			return
		end
		if (root.Position - busPrimary.Position).Magnitude > 280 then
			return
		end

		local isDowned = player:GetAttribute("IsDowned") == true
		if not isDowned and hum.Health >= hum.MaxHealth then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Bạn đang khỏe, để dành hộp cứu thương đi.",
				Color3.fromRGB(255, 210, 95)
			)
			return
		end

		local usedMed, healAmt = consumeMatchingItem(player, "Health")
		if usedMed then
			if isDowned then
				DownedReviveManager.RevivePlayer(player, healAmt)
			else
				hum.Health = math.min(hum.MaxHealth, hum.Health + healAmt)
			end
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Băng bó xong, đỡ đau hơn rồi.",
				Color3.fromRGB(95, 235, 130)
			)
		end
	end)
end

-- Xe hết xăng mà trong túi và kho xe cũng không còn can nào: đợi xe tải đi ngang, hết lượt thì chuyến dừng
local function teamHasFuelCan(): boolean
	if table.find(trunkItems, "FuelCan") then
		return true
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		local prof = DataManager.GetProfile(plr)
		if prof and table.find(prof.CarriedItems, "FuelCan") then
			return true
		end
	end
	return false
end

local function updateStranded(dt: number)
	if not state then
		return
	end
	if state.Fuel > 0 or math.abs(state.CurrentSpeed) > 1 or teamHasFuelCan() then
		strandedSeconds = 0
		return
	end
	strandedSeconds += dt
	if not truckHelpUsed and strandedSeconds >= GameConfig.STRANDED.HelpAfterSeconds then
		truckHelpUsed = true
		strandedSeconds = 0
		state.Fuel = math.min(state.MaxFuel, GameConfig.STRANDED.HelpFuel)
		playChassisSound(state.BusModel, "RepairSound")
		RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
			"Có xe tải đi ngang cho xin ít xăng. Tới trạm kế nhớ kiếm thêm.",
			Color3.fromRGB(142, 201, 126)
		)
	end
end

function BusController.HasTruckHelpLeft(): boolean
	return not truckHelpUsed
end

-- Khách để quà lại trong kho xe. Trả về false nếu kho đã đầy.
function BusController.AddTrunkGift(itemId: string): boolean
	if not state or GameConfig.LOOT_ITEMS[itemId] == nil or #trunkItems >= GameConfig.BUS_TRUNK.MaxItems then
		return false
	end
	table.insert(trunkItems, itemId)
	updateTrunkVisuals(state.BusModel)
	return true
end

function BusController.Step(dt: number)
	if not state or state.GameEnded then
		return
	end

	local busModel = state.BusModel
	local chassis = busModel.PrimaryPart
	local driverSeat = busModel:FindFirstChild("DriverSeat") :: VehicleSeat?
	if not chassis or not driverSeat then
		return
	end

	local throttle = driverSeat.ThrottleFloat
	local steer = driverSeat.SteerFloat

	local driverPlayer: Player? = nil
	local seatOccupant = driverSeat.Occupant
	local occParent = if seatOccupant then seatOccupant.Parent else nil
	if occParent and occParent:IsA("Model") then
		driverPlayer = Players:GetPlayerFromCharacter(occParent)
	end

	if driverPlayer and driverPlayer:GetAttribute("IsDowned") == true then
		local seatWeld = driverSeat:FindFirstChild("SeatWeld")
		if seatWeld then
			seatWeld:Destroy()
		end
		if seatOccupant then
			seatOccupant.Sit = false
		end
		driverPlayer = nil
		throttle = 0
		steer = 0
	end

	-- Chống Tài Xế AFK / Troll khóa Ghế Lái khi phòng có >= 2 người chơi
	local playersList = Players:GetPlayers()
	if driverPlayer ~= trackedDriverPlayer then
		trackedDriverPlayer = driverPlayer
		driverIdleSeconds = 0
		driverAfkWarned = false
	end
	if
		driverPlayer
		and #playersList >= GameConfig.DRIVER_AFK.MinPlayersInRoom
		and math.abs(throttle) < 0.05
		and math.abs(steer) < 0.05
		and math.abs(state.CurrentSpeed) < 1.0
	then
		driverIdleSeconds += dt
		if not driverAfkWarned and driverIdleSeconds >= GameConfig.DRIVER_AFK.WarnSeconds then
			driverAfkWarned = true
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				driverPlayer,
				"Bạn còn đó không? 15 giây nữa ghế lái sẽ nhường cho người khác.",
				Color3.fromRGB(255, 175, 75)
			)
		elseif driverIdleSeconds >= GameConfig.DRIVER_AFK.KickSeconds then
			local kickedDriver = driverPlayer
			local seatWeld = driverSeat:FindFirstChild("SeatWeld")
			if seatWeld then
				seatWeld:Destroy()
			end
			if seatOccupant then
				seatOccupant.Sit = false
			end
			local kickedChar = kickedDriver.Character
			local kickedRoot = if kickedChar then kickedChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if kickedRoot then
				kickedRoot.AssemblyLinearVelocity = Vector3.zero
				kickedRoot.CFrame = chassis.CFrame * CFrame.new(2.2, 2.8, -6.5)
			end
			trackedDriverPlayer = nil
			driverPlayer = nil
			driverIdleSeconds = 0
			driverAfkWarned = false
			throttle = 0
			steer = 0
			RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
				string.format("%s ngồi yên hơn %d giây nên ghế lái đã trống. Ai lái thay đi.", kickedDriver.DisplayName, GameConfig.DRIVER_AFK.KickSeconds),
				Color3.fromRGB(255, 195, 85)
			)
		end
	else
		driverIdleSeconds = 0
		driverAfkWarned = false
	end

	-- Định kỳ mỗi 1s xác nhận lại Chassis vẫn khóa SetNetworkOwner(nil) trên Server
	networkOwnerAuditAccum += dt
	if networkOwnerAuditAccum >= 1.0 then
		networkOwnerAuditAccum = 0
		local okOwner, currentOwner = pcall(function()
			return chassis:GetNetworkOwner()
		end)
		if okOwner and currentOwner ~= nil then
			lockBusServerOwnership(busModel)
		end
	end

	local fuelSaveMult = 1.0
	if driverPlayer then
		local profile = DataManager.GetProfile(driverPlayer)
		if profile then
			local cls = GameConfig.CLASSES[profile.SelectedClass]
			if cls then
				fuelSaveMult = cls.FuelSaveMultiplier
			end
		end
	end

	if state.Fuel <= 0 then
		throttle = 0
	end

	local isFrosted = os.clock() < frostChillUntil
	local cargoSpeedMult = if cargoContractEnabled then GameConfig.CARGO_CONTRACT.MaxSpeedPenaltyRatio else 1.0
	local effectiveMaxSpeed = (if isFrosted
		then (GameConfig.BUS.MaxSpeed * frostSpeedRatio)
		else GameConfig.BUS.MaxSpeed) * cargoSpeedMult

	if throttle > 0.05 then
		state.CurrentSpeed = math.min(
			effectiveMaxSpeed,
			state.CurrentSpeed + GameConfig.BUS.Acceleration * throttle * dt
		)
	elseif throttle < -0.05 then
		if state.CurrentSpeed > 2 then
			state.CurrentSpeed = math.max(0, state.CurrentSpeed + GameConfig.BUS.BrakingPower * throttle * dt)
		else
			state.CurrentSpeed = math.max(
				-GameConfig.BUS.ReverseSpeed,
				state.CurrentSpeed + (GameConfig.BUS.Acceleration * 0.6) * throttle * dt
			)
		end
	else
		if math.abs(state.CurrentSpeed) < 0.8 then
			state.CurrentSpeed = 0
		else
			state.CurrentSpeed -= math.sign(state.CurrentSpeed) * 18 * dt
		end
	end

	if isFrosted and state.CurrentSpeed > effectiveMaxSpeed then
		state.CurrentSpeed = math.max(effectiveMaxSpeed, state.CurrentSpeed - 28 * dt)
	end

	local isBrakingNow = (throttle < -0.05) or (os.clock() < hornBrakeFlashUntil)
	updateBrakeLightVisuals(busModel, isBrakingNow)
	updateReverseLightVisuals(busModel, state.CurrentSpeed < -1.0)
	local hullRatio = if state.MaxChassisHealth > 0 then (state.ChassisHealth / state.MaxChassisHealth) else 1
	updateEngineDamageSmoke(busModel, hullRatio < 0.40)

	-- Cập nhật cao độ tiếng động cơ Diesel theo tốc độ xe
	local engineSnd = chassis:FindFirstChild("EngineSound") :: Sound?
	if engineSnd then
		local speedRatio = math.abs(state.CurrentSpeed) / GameConfig.BUS.MaxSpeed
		engineSnd.PlaybackSpeed = 0.78 + speedRatio * 0.68
		engineSnd.Volume = if state.Fuel > 0 then (0.28 + speedRatio * 0.25) else 0.05
	end

	-- Co giãn mức tiêu hao nhiên liệu theo quy mô tổ đội (Solo giảm 15%), Hợp đồng hàng hóa (+12%) & Ác Mộng (+15%)
	local difficulty = GameConfig.GetDifficultyProfile(#playersList)
	local cargoFuelMult = if cargoContractEnabled then GameConfig.CARGO_CONTRACT.FuelBurnPenaltyMultiplier else 1.0
	local nightmareFuelMult = if nightmareModeEnabled then GameConfig.NIGHTMARE_MODE.FuelBurnMultiplier else 1.0
	if math.abs(state.CurrentSpeed) > 0.5 and state.Fuel > 0 then
		local speedRatio = math.abs(state.CurrentSpeed) / GameConfig.BUS.MaxSpeed
		local burn = GameConfig.BUS.FuelBurnPerSecondAtFullThrottle
			* math.max(0.25, speedRatio)
			* fuelSaveMult
			* difficulty.FuelBurnMultiplier
			* cargoFuelMult
			* nightmareFuelMult
			* dt
		state.Fuel = math.max(0, state.Fuel - burn)
	end

	if state.HeadlightsOn then
		local uvPassSave = if crewHasUVHeadlightPass(playersList) then 0.75 else 1.0
		local nightmareBatMult = if nightmareModeEnabled then GameConfig.NIGHTMARE_MODE.BatteryDrainMultiplier else 1.0
		state.Battery = math.max(
			0,
			state.Battery - GameConfig.BUS.BatteryDrainLightsOn * uvPassSave * nightmareBatMult * guestBatteryMultiplier * dt
		)
		if state.Battery <= 0 then
			state.HeadlightsOn = false
			updateHeadlightVisuals(busModel, false)
		end
	else
		local netDrain = GameConfig.BUS.BatteryDrainLightsOff
		if math.abs(state.CurrentSpeed) > 8 then
			netDrain -= GameConfig.BUS.BatteryRechargeIdleRate
		end
		state.Battery = math.clamp(state.Battery - netDrain * dt, 0, state.MaxBattery)
	end

	updateStranded(dt)

	state.CurrentZ -= state.CurrentSpeed * dt
	if state.CurrentZ > 12 then
		state.CurrentZ = 12
		state.CurrentSpeed = 0
	end

	-- Làm mượt tay lái + tính phản hồi thân xe (nghiêng thân khi cua & chúi/ngửa mũi khi phanh/tăng tốc)
	smoothedSteer += (steer - smoothedSteer) * math.min(1, dt * 10)
	local accel = (state.CurrentSpeed - lastSteppedSpeed) / math.max(dt, 0.016)
	lastSteppedSpeed = state.CurrentSpeed
	local targetPitch = math.clamp(accel * 0.00055, math.rad(-1.9), math.rad(1.2))
	smoothedPitch += (targetPitch - smoothedPitch) * math.min(1, dt * 8)

	if math.abs(state.CurrentSpeed) > 2 then
		state.LateralX = math.clamp(
			state.LateralX + smoothedSteer * GameConfig.BUS.SteerSpeed * dt,
			-GameConfig.BUS.MaxLateralOffset,
			GameConfig.BUS.MaxLateralOffset
		)
	end

	updateTurnSignalVisuals(busModel, steer, os.clock())

	local targetPos = Vector3.new(state.LateralX, 3.2, state.CurrentZ)
	local speedFactor = math.clamp(state.CurrentSpeed / 38, -0.5, 1)
	local yawAngle = -smoothedSteer * math.rad(6.2) * speedFactor
	local rollAngle = smoothedSteer * math.rad(2.3) * speedFactor
	local targetCF = CFrame.new(targetPos) * CFrame.Angles(smoothedPitch, yawAngle, rollAngle)

	local alignPos = chassis:FindFirstChild("BusAlignPosition") :: AlignPosition?
	local alignOri = chassis:FindFirstChild("BusAlignOrientation") :: AlignOrientation?
	if alignPos and alignOri then
		alignPos.Position = targetPos
		alignOri.CFrame = targetCF
	else
		busModel:PivotTo(targetCF)
	end

	-- Kiểm tra va chạm Chướng ngại vật ở tần số 20 Hz (tối ưu GC, không bao giờ xuyên vật cản)
	obstacleCheckAccum += dt
	if obstacleCheckAccum >= 0.05 then
		obstacleCheckAccum = 0
		if math.abs(state.CurrentSpeed) > 6 then
			local hitObstacle, obsDamage, obsName, obsSlowFactor =
				checkHighwayObstacleCollision(state.LateralX, state.CurrentZ)
			if hitObstacle then
				state.CurrentSpeed = state.CurrentSpeed * obsSlowFactor
				state.ChassisHealth = math.max(0, state.ChassisHealth - obsDamage)
				playChassisSound(busModel, "CrashSound")
				RemotesInit.GetEvent("ClientFeedbackFX"):FireAllClients("BusImpact", 1.0)
				for _, onBump in ipairs(onBumpCallbacks) do
					onBump()
				end
				RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
					string.format(
						"Xe đâm phải %s, khung xe mất %d.",
						obsName,
						math.floor(obsDamage)
					),
					Color3.fromRGB(255, 115, 65)
				)
			end
		end
	end

	-- Kiểm tra cột sét đánh trên Cầu Treo Bão Sét (60.5-68 KM): cảnh báo 1.4s để tài xế đánh lái né!
	if isCurrentZInCollapsedBridge(state.CurrentZ) and math.abs(state.CurrentSpeed) > 6 then
		stormLightningAccum += dt
		if stormLightningAccum >= GameConfig.COLLAPSED_BRIDGE.LightningStrikeInterval then
			stormLightningAccum = 0
			local laneChoices = { -12.0, 0.0, 12.0 }
			local strikeX = laneChoices[math.random(1, #laneChoices)]
			local strikeZ = state.CurrentZ - math.clamp(state.CurrentSpeed * 1.35, 22, 74)
			if isCurrentZInCollapsedBridge(strikeZ) then
				spawnBridgeLightningStrike(busModel, strikeX, strikeZ)
			end
		end
	else
		stormLightningAccum = 0
	end

	state.DistanceKm = math.max(0, (INITIAL_ORIGIN.Z - state.CurrentZ) / GameConfig.STUDS_PER_KM)
end

function BusController.ApplyMonsterAttackToBus(damage: number): boolean
	if not state or state.GameEnded then
		return false
	end

	local windowFolder = state.BusModel:FindFirstChild("WindowFolder")
	if windowFolder then
		local intactWindows: { BasePart } = {}
		for _, winPart in ipairs(windowFolder:GetChildren()) do
			if winPart:IsA("BasePart") then
				local hp = tonumber(winPart:GetAttribute("ArmorHealth")) or 0
				if hp > 0 then
					table.insert(intactWindows, winPart)
				end
			end
		end
		if #intactWindows > 0 then
			local chosenWin = intactWindows[math.random(1, #intactWindows)]
			local hp = tonumber(chosenWin:GetAttribute("ArmorHealth")) or 0
			local nextHp = math.max(0, hp - damage)
			chosenWin:SetAttribute("ArmorHealth", nextHp)
			chosenWin.Transparency = if nextHp >= 70 then 0 elseif nextHp > 0 then 0.30 else 0.85
			chosenWin.CanCollide = nextHp > 0
			local prompt = chosenWin:FindFirstChild("RepairWindowPrompt") :: ProximityPrompt?
			if prompt then
				prompt.ObjectText = "Tấm chắn còn " .. tostring(math.floor(nextHp)) .. "%"
			end
			RemotesInit.GetEvent("ClientFeedbackFX"):FireAllClients("BusImpact", 0.45)
			return false
		end
	end

	state.ChassisHealth = math.max(0, state.ChassisHealth - damage)
	RemotesInit.GetEvent("ClientFeedbackFX"):FireAllClients("BusImpact", 0.75)
	return true
end

function BusController.RefillAllFromShop()
	if not state then
		return
	end
	state.Fuel = state.MaxFuel
	state.Battery = state.MaxBattery
	state.HeadlightsOn = true
	updateHeadlightVisuals(state.BusModel, true)
end

local function isCurrentZInDarkTunnel(currentZ: number): boolean
	if currentZ > -50 then
		return false
	end
	local chunkIdx = math.floor((-50 - currentZ) / GameConfig.ROAD_CHUNK_LENGTH) + 1
	if chunkIdx <= 0 then
		return false
	end
	local cycle = GameConfig.DARK_TUNNEL.CycleChunks
	local modIdx = ((chunkIdx - 1) % cycle) + 1
	return table.find(GameConfig.DARK_TUNNEL.ChunkOffsets, modIdx) ~= nil
end

function BusController.GetSnapshot(): { [string]: any }?
	if not state then
		return nil
	end
	local primary = state.BusModel.PrimaryPart
	return {
		DistanceKm = state.DistanceKm,
		TargetKm = GameConfig.TARGET_DISTANCE_KM,
		Speed = math.floor(math.abs(state.CurrentSpeed)),
		Fuel = math.floor(state.Fuel),
		MaxFuel = math.floor(state.MaxFuel),
		Battery = math.floor(state.Battery),
		MaxBattery = math.floor(state.MaxBattery),
		Armor = math.floor(getAverageWindowArmor(state.BusModel)),
		MinWindowArmor = math.floor(getMinWindowArmor(state.BusModel)),
		ChassisHealth = math.floor(state.ChassisHealth),
		MaxChassisHealth = math.floor(state.MaxChassisHealth),
		HeadlightsOn = state.HeadlightsOn,
		IsFrosted = os.clock() < frostChillUntil,
		InDarkTunnel = isCurrentZInDarkTunnel(state.CurrentZ),
		InStormBridge = isCurrentZInCollapsedBridge(state.CurrentZ),
		EndlessMode = endlessModeEnabled,
		CargoActive = cargoContractEnabled,
		NightmareMode = nightmareModeEnabled,
		TrunkCount = #trunkItems,
		BusPosition = if primary then primary.Position else INITIAL_ORIGIN,
		CurrentZ = state.CurrentZ,
		GameEnded = state.GameEnded,
	}
end

function BusController.SetGameEnded(ended: boolean)
	if state then
		state.GameEnded = ended
		if ended then
			state.CurrentSpeed = 0
			updateBrakeLightVisuals(state.BusModel, false)
			updateReverseLightVisuals(state.BusModel, false)
			updateTurnSignalVisuals(state.BusModel, 0, os.clock())
			updateEngineDamageSmoke(state.BusModel, false)
			clearBridgeLightningVisuals()
			local chassis = state.BusModel.PrimaryPart
			local engineSnd = if chassis then chassis:FindFirstChild("EngineSound") :: Sound? else nil
			if engineSnd then
				engineSnd.PlaybackSpeed = 0.78
				engineSnd.Volume = 0.12
			end
		end
	end
end

return BusController
