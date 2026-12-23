--!strict
-- Khách đi đêm: đợi ở trạm, nói chuyện trên xe, xuống đúng trạm thì trả tiền vé.
-- Mọi quyết định (lên xe, trả vé, lộ mặt) đều chạy trên Server. Client chỉ nhận câu thoại để hiện phụ đề.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local PassengerConfig = require(Shared:WaitForChild("PassengerConfig"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))
local Theme = require(Shared:WaitForChild("Theme"))

local ServerFolder = script.Parent :: Instance
local DataManager = require(ServerFolder:WaitForChild("DataManager"))
local BusController = require(ServerFolder:WaitForChild("BusController"))
local MonsterDirector = require(ServerFolder:WaitForChild("MonsterDirector"))
local DailyQuestManager = require(ServerFolder:WaitForChild("DailyQuestManager"))

local PassengerManager = {}

type PassengerSpec = PassengerConfig.PassengerSpec

type Rider = {
	Spec: PassengerSpec,
	Model: Model,
	SeatIndex: number,
	ToStation: number,
	Bumps: number,
	Late: boolean,
	RideSeconds: number,
	NextLine: number,
}

type QueuedLine = {
	Name: string,
	Text: string,
	Kind: string,
}

local SEAT_OFFSETS = {
	Vector3.new(3.2, 1.8, -5.6),
	Vector3.new(-3.2, 1.8, 1.5),
	Vector3.new(3.2, 1.8, 4.5),
}

local busModel: Model? = nil
local waitingFolder: Folder? = nil
local riders: { Rider } = {}
local seatTaken: { [number]: boolean } = {}
local metThisRun: { [string]: boolean } = {}
local spawnedStations: { [number]: boolean } = {}
local lineQueue: { QueuedLine } = {}
local lineClock = 0
local scanAccum = 0
local healAccum = 0
local lastBumpClock = 0
local runToken = 0
local deliveredNames: { string } = {}
local faresThisRun = 0

-- ===== Dựng người =====

local function bodyPart(model: Model, name: string, size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

local STAND_POSE: { [string]: CFrame } = {
	Torso = CFrame.new(0, 2.75, 0),
	Head = CFrame.new(0, 4.3, 0),
	EyeLeft = CFrame.new(-0.24, 4.36, -0.57),
	EyeRight = CFrame.new(0.24, 4.36, -0.57),
	Hair = CFrame.new(0, 4.72, 0.12),
	HairBack = CFrame.new(0, 4.2, 0.6),
	ArmLeft = CFrame.new(-1.25, 2.75, 0),
	ArmRight = CFrame.new(1.45, 3.85, 0) * CFrame.Angles(0, 0, math.rad(-152)),
	LegLeft = CFrame.new(-0.46, 0.92, 0),
	LegRight = CFrame.new(0.46, 0.92, 0),
	Hat = CFrame.new(0, 5.02, 0),
	HatTop = CFrame.new(0, 5.32, 0),
	HatBrim = CFrame.new(0, 4.86, -0.78),
	Carry = CFrame.new(-1.25, 1.35, -0.1),
}

local SIT_POSE: { [string]: CFrame } = {
	Torso = CFrame.new(0, 0.98, 0),
	Head = CFrame.new(0, 2.52, 0),
	EyeLeft = CFrame.new(-0.24, 2.58, -0.57),
	EyeRight = CFrame.new(0.24, 2.58, -0.57),
	Hair = CFrame.new(0, 2.94, 0.12),
	HairBack = CFrame.new(0, 2.42, 0.6),
	ArmLeft = CFrame.new(-1.15, 0.82, -0.45) * CFrame.Angles(math.rad(48), 0, 0),
	ArmRight = CFrame.new(1.15, 0.82, -0.45) * CFrame.Angles(math.rad(48), 0, 0),
	LegLeft = CFrame.new(-0.46, 0.4, -0.98) * CFrame.Angles(math.rad(90), 0, 0),
	LegRight = CFrame.new(0.46, 0.4, -0.98) * CFrame.Angles(math.rad(90), 0, 0),
	Hat = CFrame.new(0, 3.24, 0),
	HatTop = CFrame.new(0, 3.54, 0),
	HatBrim = CFrame.new(0, 3.08, -0.78),
	Carry = CFrame.new(0, 1.05, -1.2),
}

local function applyPose(model: Model, origin: CFrame, pose: { [string]: CFrame }, scale: number)
	for _, child in ipairs(model:GetChildren()) do
		if child:IsA("BasePart") then
			local rel = pose[child.Name]
			if rel then
				child.CFrame = origin * (CFrame.new(rel.Position * scale) * rel.Rotation)
			end
		end
	end
end

local function lookScale(spec: PassengerSpec): number
	return if spec.Look.Small then 0.74 else 1
end

local function buildPerson(spec: PassengerSpec, parent: Instance): Model
	local look = spec.Look
	local s = lookScale(spec)
	local model = Instance.new("Model")
	model.Name = "Guest_" .. spec.Id

	local torso = bodyPart(model, "Torso", Vector3.new(1.75, 1.9, 0.95) * s, look.Shirt, Enum.Material.Fabric)
	bodyPart(model, "Head", Vector3.new(1.16, 1.16, 1.12) * s, look.Skin)
	-- Mắt là chi tiết để nhận ra khách lạ: người thường có mắt tối, thứ giả dạng thì mắt trắng đục
	local eyeColor = if spec.Kind == "Nhai" then Color3.fromRGB(236, 236, 230) else Color3.fromRGB(34, 28, 26)
	bodyPart(model, "EyeLeft", Vector3.new(0.15, 0.2, 0.06) * s, eyeColor)
	bodyPart(model, "EyeRight", Vector3.new(0.15, 0.2, 0.06) * s, eyeColor)
	bodyPart(model, "Hair", Vector3.new(1.24, 0.5, 1.3) * s, look.Hair)
	bodyPart(model, "HairBack", Vector3.new(1.22, 1.0, 0.24) * s, look.Hair)
	bodyPart(model, "ArmLeft", Vector3.new(0.6, 1.85, 0.62) * s, look.Shirt, Enum.Material.Fabric)
	bodyPart(model, "ArmRight", Vector3.new(0.6, 1.85, 0.62) * s, look.Shirt, Enum.Material.Fabric)
	bodyPart(model, "LegLeft", Vector3.new(0.78, 1.84, 0.82) * s, look.Pants, Enum.Material.Fabric)
	bodyPart(model, "LegRight", Vector3.new(0.78, 1.84, 0.82) * s, look.Pants, Enum.Material.Fabric)

	if look.Hat == "Non" then
		local straw = Color3.fromRGB(222, 202, 152)
		bodyPart(model, "Hat", Vector3.new(2.7, 0.24, 2.7) * s, straw)
		bodyPart(model, "HatTop", Vector3.new(1.4, 0.46, 1.4) * s, straw)
	elseif look.Hat == "Mu" then
		local hatColor = look.HatColor or look.Shirt
		bodyPart(model, "Hat", Vector3.new(1.28, 0.42, 1.28) * s, hatColor)
		bodyPart(model, "HatBrim", Vector3.new(1.1, 0.12, 0.7) * s, hatColor)
	elseif look.Hat == "Trum" then
		local hatColor = look.HatColor or look.Shirt
		bodyPart(model, "Hat", Vector3.new(1.42, 0.7, 1.42) * s, hatColor)
	end
	if look.Carry then
		bodyPart(model, "Carry", Vector3.new(1.3, 1.0, 0.9) * s, look.Carry, Enum.Material.Fabric)
	end

	if spec.Kind == "Bong" then
		for _, child in ipairs(model:GetChildren()) do
			if child:IsA("BasePart") then
				child.Transparency = 0.18
			end
		end
	end

	model.PrimaryPart = torso
	model.Parent = parent
	return model
end

-- ===== Câu thoại =====

local function pushLine(name: string, text: string, kind: string, urgent: boolean?)
	if text == "" then
		return
	end
	if urgent then
		table.insert(lineQueue, 1, { Name = name, Text = text, Kind = kind })
		lineClock = math.max(lineClock, PassengerConfig.LINE_GAP - 0.4)
	else
		table.insert(lineQueue, { Name = name, Text = text, Kind = kind })
	end
end

local function flushLines(dt: number)
	lineClock += dt
	if #lineQueue == 0 or lineClock < PassengerConfig.LINE_GAP then
		return
	end
	lineClock = 0
	local line = table.remove(lineQueue, 1)
	if line then
		RemotesInit.GetEvent("PassengerTalk"):FireAllClients({
			Name = line.Name,
			Text = line.Text,
		})
	end
end

-- ===== Lên xe =====

local function stationCenterZ(station: number): number
	return -50 - (station * 4 - 0.5) * GameConfig.ROAD_CHUNK_LENGTH
end

local function freeSeat(): number?
	for idx = 1, PassengerConfig.SEATS do
		if not seatTaken[idx] then
			return idx
		end
	end
	return nil
end

local function hasRiderEffect(effect: string): boolean
	for _, r in ipairs(riders) do
		if r.Spec.Effect == effect then
			return true
		end
	end
	return false
end

local function refreshEffects()
	BusController.SetGuestBatteryMultiplier(
		if hasRiderEffect("Lanh") then PassengerConfig.COLD_BATTERY_MULTIPLIER else 1.0
	)
	BusController.SetTollBossMercy(if hasRiderEffect("SoatVe") then PassengerConfig.TOLL_MERCY else 1.0)
end

local function weldRiderToSeat(rider: Rider)
	local bus = busModel
	local chassis = if bus then bus.PrimaryPart else nil
	local offset = SEAT_OFFSETS[rider.SeatIndex]
	if not bus or not chassis or not offset then
		return
	end
	applyPose(rider.Model, chassis.CFrame * CFrame.new(offset), SIT_POSE, lookScale(rider.Spec))
	for _, child in ipairs(rider.Model:GetChildren()) do
		if child:IsA("BasePart") then
			child.Anchored = false
			child.Massless = true
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = chassis
			weld.Part1 = child
			weld.Parent = child
		end
	end
	rider.Model.Parent = bus
end

local function boardGuest(spec: PassengerSpec, waitingModel: Model, stationNumber: number)
	local seat = freeSeat()
	if not seat then
		return
	end
	seatTaken[seat] = true
	metThisRun[spec.Id] = true
	local myRun = runToken

	-- Trạm đích tính theo chặng hiện tại để Chế độ chạy mãi vẫn đúng sau 80 km
	local cycleBase = math.floor(math.max(0, stationNumber - 1) / 8) * 8
	local rider: Rider = {
		Spec = spec,
		Model = waitingModel,
		SeatIndex = seat,
		ToStation = cycleBase + spec.ToStation,
		Bumps = 0,
		Late = false,
		RideSeconds = 0,
		NextLine = 1,
	}
	waitingModel.Parent = Workspace

	-- Đi bộ ra cửa rồi ngồi vào ghế
	task.spawn(function()
		local torso = waitingModel.PrimaryPart
		if torso then
			local s = lookScale(spec)
			local from = torso.Position - Vector3.new(0, 2.75 * s, 0)
			local steps = 14
			for i = 1, steps do
				local bus = busModel
				local chassis = if bus then bus.PrimaryPart else nil
				if myRun ~= runToken or not chassis or not waitingModel.Parent then
					break
				end
				local door = (chassis.CFrame * CFrame.new(7.4, -3.0, 0)).Position
				local pos = from:Lerp(door, i / steps)
				local flat = Vector3.new(door.X - from.X, 0, door.Z - from.Z)
				local face = if flat.Magnitude > 0.1 then CFrame.lookAt(pos, pos + flat) else CFrame.new(pos)
				local bob = math.abs(math.sin(i * 1.1)) * 0.16
				applyPose(waitingModel, face * CFrame.new(0, bob, 0), STAND_POSE, s)
				task.wait(0.07)
			end
		end
		if myRun ~= runToken then
			if waitingModel.Parent then
				waitingModel:Destroy()
			end
			return
		end
		weldRiderToSeat(rider)
		table.insert(riders, rider)
		refreshEffects()
	end)

	for _, plr in ipairs(Players:GetPlayers()) do
		if DataManager.RecordPassenger(plr, spec.Id) then
			DailyQuestManager.IncrementAchievementStat(plr, "GuestsMet", 1)
		end
		DataManager.SyncMetaToClient(plr)
	end
end

local function spawnWaiting(spec: PassengerSpec, stationNumber: number, feet: Vector3, faceYaw: number, parent: Instance)
	local model = buildPerson(spec, parent)
	-- Thứ giả dạng thì chân không chạm đất
	local lift = if spec.Kind == "Nhai" then 0.45 else 0
	local origin = CFrame.new(feet + Vector3.new(0, lift, 0)) * CFrame.Angles(0, faceYaw, 0)
	applyPose(model, origin, STAND_POSE, lookScale(spec))

	local torso = model.PrimaryPart
	if not torso then
		return
	end
	Theme.FloatingLabel(torso, "GuestLabel", spec.Name, Theme.COLOR.Bone, 3.9, 90)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "GuestPrompt"
	prompt.ActionText = "Hỏi chuyện"
	prompt.ObjectText = spec.Name
	prompt.HoldDuration = 0.2
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false
	prompt.Parent = torso

	local asked = false
	local boarded = false
	prompt.Triggered:Connect(function(player: Player)
		if boarded or player:GetAttribute("IsDowned") == true or not torso.Parent then
			return
		end
		local char = player.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not root or (root.Position - torso.Position).Magnitude > 18 then
			return
		end
		if not asked then
			asked = true
			prompt.ActionText = "Mời lên xe"
			prompt.HoldDuration = 0.4
			local text = string.gsub(spec.Hail, "{ten}", function()
				return player.DisplayName
			end)
			pushLine(spec.Name, text, spec.Kind, true)
			return
		end
		local snap = BusController.GetSnapshot()
		local busPos = if snap then snap.BusPosition :: Vector3? else nil
		if not snap or not busPos or snap.GameEnded then
			return
		end
		if (busPos - torso.Position).Magnitude > 60 or (tonumber(snap.Speed) or 0) > 3 then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Đỗ xe lại gần đây rồi mời khách lên.",
				Theme.COLOR.Sign
			)
			return
		end
		if not freeSeat() then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(player, "Hết ghế cho khách rồi.", Theme.COLOR.Sign)
			return
		end
		boarded = true
		prompt:Destroy()
		local tag = torso:FindFirstChild("GuestLabel")
		if tag then
			tag:Destroy()
		end
		boardGuest(spec, model, stationNumber)
	end)
end

-- Chọn khách cho một trạm: tối đa hai người, ưu tiên người chưa gặp trong chuyến này
local function pickGuests(stationTheme: number, howMany: number): { PassengerSpec }
	local pool: { PassengerSpec } = {}
	for _, spec in ipairs(PassengerConfig.LIST) do
		if spec.FromStation == stationTheme and not metThisRun[spec.Id] then
			table.insert(pool, spec)
		end
	end
	local picked: { PassengerSpec } = {}
	while #picked < howMany and #pool > 0 do
		local spec = table.remove(pool, math.random(1, #pool))
		if spec then
			table.insert(picked, spec)
		end
	end
	return picked
end

local function spawnDepotGuests()
	local folder = Instance.new("Folder")
	folder.Name = "WaitingGuests"
	folder.Parent = Workspace
	waitingFolder = folder
	-- Mặt quay về phía xe (hướng -X)
	for idx, spec in ipairs(pickGuests(0, 2)) do
		spawnWaiting(spec, 0, Vector3.new(14.6, 1.0, 1.5 - (idx - 1) * 5), math.rad(90), folder)
	end
end

local function spawnStationGuests(station: number): boolean
	local highway = Workspace:FindFirstChild("GeneratedHighway")
	local chunk = if highway then highway:FindFirstChild("RoadChunk_" .. tostring(station * 4)) else nil
	if not chunk then
		return false
	end
	local theme = ((station - 1) % #GameConfig.STATION_THEMES) + 1
	if theme == 8 then
		return true
	end
	-- Trạm 7 có hàng rào chắn tuyết phía trước nên khách đứng phía sau
	local zSign = if theme == 7 then -1 else 1
	for idx, spec in ipairs(pickGuests(theme, 2)) do
		local z = stationCenterZ(station) + zSign * (17.5 + (idx - 1) * 4.5)
		spawnWaiting(spec, station, Vector3.new(25.4, 0.2, z), math.rad(90), chunk)
	end
	return true
end

-- ===== Xuống xe =====

local function payFare(rider: Rider)
	local ratio = math.max(PassengerConfig.MIN_FARE_RATIO, 1 - rider.Bumps * PassengerConfig.BUMP_PENALTY)
	if rider.Late then
		ratio *= 0.5
	end
	local fare = math.max(1, math.floor(rider.Spec.Fare * ratio + 0.5))
	faresThisRun += fare
	for _, plr in ipairs(Players:GetPlayers()) do
		DataManager.AddTickets(plr, fare, false, "Gameplay", "PassengerFare_" .. rider.Spec.Id)
	end
	return fare
end

local function removeRiderAt(idx: number): Rider?
	local rider = table.remove(riders, idx)
	if rider then
		seatTaken[rider.SeatIndex] = nil
		refreshEffects()
	end
	return rider
end

local function giveGift(spec: PassengerSpec)
	local gift = spec.Gift
	if not gift then
		return
	end
	local item = GameConfig.LOOT_ITEMS[gift]
	if item and BusController.AddTrunkGift(gift) then
		RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
			string.format("%s để lại %s trong kho xe.", spec.Name, string.lower(item.DisplayName)),
			Theme.COLOR.Ok
		)
	end
end

local function alight(idx: number, station: number)
	local rider = removeRiderAt(idx)
	if not rider then
		return
	end
	local spec = rider.Spec
	payFare(rider)
	table.insert(deliveredNames, spec.Name)
	pushLine(spec.Name, spec.Bye, spec.Kind, true)
	giveGift(spec)

	local model = rider.Model
	if spec.Kind == "Bong" then
		-- Người đã khuất không bước xuống. Ghế trống, tan như sương.
		task.spawn(function()
			for step = 1, 12 do
				for _, child in ipairs(model:GetChildren()) do
					if child:IsA("BasePart") then
						child.Transparency = math.min(1, 0.18 + step * 0.07)
					end
				end
				task.wait(0.12)
			end
			model:Destroy()
		end)
		return
	end

	for _, child in ipairs(model:GetChildren()) do
		if child:IsA("BasePart") then
			local weld = child:FindFirstChildOfClass("WeldConstraint")
			if weld then
				weld:Destroy()
			end
			child.Anchored = true
		end
	end
	local highway = Workspace:FindFirstChild("GeneratedHighway")
	local chunk = if highway then highway:FindFirstChild("RoadChunk_" .. tostring(station * 4)) else nil
	model.Parent = chunk or Workspace
	local bus = busModel
	local chassis = if bus then bus.PrimaryPart else nil
	local busZ = if chassis then chassis.Position.Z else stationCenterZ(station)
	local theme = ((station - 1) % #GameConfig.STATION_THEMES) + 1
	local standX = if theme == 7 then 26.4 else 25.4
	applyPose(
		model,
		CFrame.new(standX, 0.2, busZ + (idx - 2) * 3.2) * CFrame.Angles(0, math.rad(90), 0),
		STAND_POSE,
		lookScale(spec)
	)
end

local function revealMimic(idx: number, busPos: Vector3)
	local rider = removeRiderAt(idx)
	if not rider then
		return
	end
	rider.Model:Destroy()
	table.clear(lineQueue)
	RemotesInit.GetEvent("ClientFeedbackFX"):FireAllClients("BusImpact", 1.0)
	RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
		"Ghế của " .. string.lower(rider.Spec.Name) .. " trống không. Có tiếng cào ngoài kính.",
		Theme.COLOR.Danger
	)
	MonsterDirector.SpawnAmbushGroup("GlassCrawler", busPos + Vector3.new(0, 0, -30), 2)
end

local function onBusBump()
	local now = os.clock()
	for _, r in ipairs(riders) do
		r.Bumps += 1
	end
	if #riders == 0 or now - lastBumpClock < 6 then
		return
	end
	lastBumpClock = now
	local r = riders[math.random(1, #riders)]
	if r then
		pushLine(r.Spec.Name, r.Spec.Bump, r.Spec.Kind, true)
	end
end

-- ===== Dữ liệu cho HUD và bảng tổng kết =====

function PassengerManager.GetRiderList(): { { [string]: any } }
	local list: { { [string]: any } } = {}
	for _, r in ipairs(riders) do
		table.insert(list, { Name = r.Spec.Name, ToKm = r.ToStation * GameConfig.STATION_INTERVAL_KM })
	end
	return list
end

function PassengerManager.GetSignature(): string
	local parts: { string } = {}
	for _, r in ipairs(riders) do
		table.insert(parts, r.Spec.Id .. tostring(r.ToStation))
	end
	return table.concat(parts, ",")
end

function PassengerManager.GetRunSummary(): { Names: { string }, Fares: number }
	return { Names = table.clone(deliveredNames), Fares = faresThisRun }
end

-- Tới trạm thu phí: ai còn trên xe thì coi như đã về tới nơi, trừ thứ giả dạng
function PassengerManager.DeliverAllAtEnd()
	for idx = #riders, 1, -1 do
		local r = riders[idx]
		if r and r.Spec.Kind ~= "Nhai" then
			payFare(r)
			table.insert(deliveredNames, r.Spec.Name)
			pushLine(r.Spec.Name, r.Spec.Bye, r.Spec.Kind)
		end
	end
	lineClock = PassengerConfig.LINE_GAP
end

function PassengerManager.ResetAll()
	runToken += 1
	for _, r in ipairs(riders) do
		if r.Model.Parent then
			r.Model:Destroy()
		end
	end
	table.clear(riders)
	table.clear(seatTaken)
	table.clear(metThisRun)
	table.clear(spawnedStations)
	table.clear(lineQueue)
	table.clear(deliveredNames)
	faresThisRun = 0
	lineClock = PassengerConfig.LINE_GAP
	refreshEffects()
	local folder = waitingFolder
	if folder then
		folder:Destroy()
		waitingFolder = nil
	end
	spawnDepotGuests()
end

function PassengerManager.Init(bus: Model)
	busModel = bus
	BusController.RegisterBumpCallback(onBusBump)
	PassengerManager.ResetAll()
end

function PassengerManager.Step(dt: number, snap: { [string]: any })
	flushLines(dt)
	if snap.GameEnded then
		return
	end

	local speed = tonumber(snap.Speed) or 0
	local moving = speed > 6
	for _, r in ipairs(riders) do
		if moving then
			r.RideSeconds += dt
		end
	end

	scanAccum += dt
	if scanAccum < 0.25 then
		return
	end
	local scanDt = scanAccum
	scanAccum = 0

	local busPos = snap.BusPosition :: Vector3
	local busZ = tonumber(snap.CurrentZ) or 6
	local km = tonumber(snap.DistanceKm) or 0

	-- Khách ở hai trạm sắp tới (dựng cùng lúc với đoạn đường)
	local nextStation = math.floor(km / GameConfig.STATION_INTERVAL_KM) + 1
	for station = nextStation, nextStation + 1 do
		if not spawnedStations[station] and spawnStationGuests(station) then
			spawnedStations[station] = true
		end
	end

	-- Kể chuyện dọc đường: câu đầu sau 4 giây, câu sau cách 11 giây
	for idx = #riders, 1, -1 do
		local r = riders[idx]
		if r then
			local spec = r.Spec
			if spec.Kind == "Nhai" and r.RideSeconds >= PassengerConfig.MIMIC_REVEAL_SECONDS then
				revealMimic(idx, busPos)
				continue
			end
			local due = 4 + (r.NextLine - 1) * 11 + (r.SeatIndex - 1) * 2.5
			local line = spec.Ride[r.NextLine]
			if line and r.RideSeconds >= due and #lineQueue < 2 then
				r.NextLine += 1
				pushLine(spec.Name, line, spec.Kind)
			end
		end
	end

	-- Phở nóng của ông Sáu
	if hasRiderEffect("AmBung") then
		healAccum += scanDt
		if healAccum >= 5 then
			healAccum = 0
			for _, plr in ipairs(Players:GetPlayers()) do
				local char = plr.Character
				local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
				if hum and plr:GetAttribute("IsDowned") ~= true and hum.Health > 0 and hum.Health < hum.MaxHealth then
					hum.Health = math.min(hum.MaxHealth, hum.Health + PassengerConfig.WARM_HEAL)
				end
			end
		end
	end

	-- Xuống trạm hoặc lỡ trạm
	for idx = #riders, 1, -1 do
		local r = riders[idx]
		if r then
			local gap = busZ - stationCenterZ(r.ToStation)
			if speed <= 2 and math.abs(gap) <= PassengerConfig.STOP_RADIUS then
				alight(idx, r.ToStation)
			elseif gap < -150 then
				r.ToStation += 1
				if not r.Late then
					r.Late = true
					pushLine(r.Spec.Name, "Ơ, qua trạm của tôi rồi. Thôi trạm tới cho tôi xuống nhé.", r.Spec.Kind, true)
				end
			end
		end
	end
end

return PassengerManager
