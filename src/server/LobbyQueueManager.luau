--!strict
-- Hệ thống Sảnh Chờ Ghép Chuyến Tùy Chọn (BusGate_1 & BusGate_2 tại StartDepot)
-- Mặc định tắt qua GameConfig.ENABLE_LOBBY_QUEUE = false để không ảnh hưởng chế độ vào chơi ngay.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))

local BusController = require(script.Parent:WaitForChild("BusController"))

local LobbyQueueManager = {}

type GateState = {
	Name: string,
	DisplayIndex: number,
	Pad: Part,
	StatusLabel: TextLabel,
	Queue: { Player },
	Countdown: number,
	Launching: boolean,
}

local GATE_ORDER = { "BusGate_1", "BusGate_2" }
local GATE_PAD_SIZE = Vector3.new(9, 0.3, 9)
local POLL_INTERVAL = 0.25

local gates: { GateState } = {}
local playerToGate: { [Player]: GateState } = {}
local initialized = false

local function updateGateBillboard(gate: GateState)
	local maxPlayers = GameConfig.LOBBY_QUEUE.MaxPlayersPerGate
	local count = #gate.Queue
	if gate.Launching then
		gate.StatusLabel.Text = string.format("CỔNG #%d (%d/%d)\nĐANG KHỞI HÀNH...", gate.DisplayIndex, count, maxPlayers)
		gate.StatusLabel.TextColor3 = Color3.fromRGB(95, 245, 145)
		gate.Pad.Color = Color3.fromRGB(65, 225, 120)
	elseif count == 0 then
		gate.StatusLabel.Text = string.format("CỔNG CHỜ #%d (0/%d)\nBước vào ô để ghép chuyến", gate.DisplayIndex, maxPlayers)
		gate.StatusLabel.TextColor3 = Color3.fromRGB(255, 225, 120)
		gate.Pad.Color = Color3.fromRGB(220, 170, 55)
	else
		local secs = math.max(0, math.ceil(gate.Countdown))
		local fullTag = if count >= maxPlayers then "ĐỦ ĐỘI! " else ""
		gate.StatusLabel.Text = string.format(
			"CỔNG CHỜ #%d (%d/%d)\n%sXuất phát sau: %ds",
			gate.DisplayIndex,
			count,
			maxPlayers,
			fullTag,
			secs
		)
		gate.StatusLabel.TextColor3 = if count >= maxPlayers
			then Color3.fromRGB(100, 245, 150)
			else Color3.fromRGB(115, 225, 255)
		gate.Pad.Color = if count >= maxPlayers
			then Color3.fromRGB(65, 215, 125)
			else Color3.fromRGB(70, 180, 235)
	end
end

local function removePlayerFromGate(player: Player)
	local gate = playerToGate[player]
	if not gate then
		return
	end
	playerToGate[player] = nil
	local idx = table.find(gate.Queue, player)
	if idx then
		table.remove(gate.Queue, idx)
	end
	if #gate.Queue == 0 and not gate.Launching then
		gate.Countdown = GameConfig.LOBBY_QUEUE.DefaultCountdownSeconds
	end
	updateGateBillboard(gate)
end

local function addPlayerToGate(player: Player, gate: GateState)
	if gate.Launching then
		return
	end
	local currentGate = playerToGate[player]
	if currentGate == gate then
		return
	end
	if currentGate then
		removePlayerFromGate(player)
	end
	local maxPlayers = GameConfig.LOBBY_QUEUE.MaxPlayersPerGate
	if #gate.Queue >= maxPlayers then
		return
	end

	table.insert(gate.Queue, player)
	playerToGate[player] = gate

	if #gate.Queue == 1 then
		gate.Countdown = GameConfig.LOBBY_QUEUE.DefaultCountdownSeconds
	elseif #gate.Queue >= maxPlayers and gate.Countdown > GameConfig.LOBBY_QUEUE.FullCountdownSeconds then
		gate.Countdown = GameConfig.LOBBY_QUEUE.FullCountdownSeconds
	end
	updateGateBillboard(gate)
end

local function isPlayerInsideGatePad(player: Player, pad: Part): boolean
	if player.Parent ~= Players or player:GetAttribute("IsDowned") == true then
		return false
	end
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hum or hum.Health <= 0 or not root then
		return false
	end

	local rel = root.Position - pad.Position
	local halfX = pad.Size.X * 0.5 + 0.8
	local halfZ = pad.Size.Z * 0.5 + 0.8
	return math.abs(rel.X) <= halfX and math.abs(rel.Z) <= halfZ and rel.Y >= -2 and rel.Y <= 10
end

local function boardSquadOntoBusInStudio(gate: GateState, squad: { Player })
	local names: { string } = {}
	for _, plr in ipairs(squad) do
		table.insert(names, plr.Name)
	end
	print(string.format("[LobbyQueueManager] Studio Launch %s (%d nguoi): %s", gate.Name, #squad, table.concat(names, ", ")))

	local snap = BusController.GetSnapshot()
	local busPos = if snap and snap.BusPosition then (snap.BusPosition :: Vector3) else Vector3.new(0, 3.2, 6)
	local busModel = Workspace:FindFirstChild("NightBus")
	local driverSeat = if busModel and busModel:IsA("Model")
		then busModel:FindFirstChild("DriverSeat")
		else nil

	for idx, plr in ipairs(squad) do
		local char = plr.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if root and hum and hum.Health > 0 then
			local seatPart = hum.SeatPart
			if seatPart then
				local seatWeld = seatPart:FindFirstChild("SeatWeld")
				if seatWeld then
					seatWeld:Destroy()
				end
			end
			hum.Sit = false
			root.AssemblyLinearVelocity = Vector3.zero

			if idx == 1 and driverSeat and driverSeat:IsA("VehicleSeat") and driverSeat.Occupant == nil then
				root.CFrame = driverSeat.CFrame + Vector3.new(0, 2.2, 0)
				driverSeat:Sit(hum)
			else
				local seated = false
				if busModel and busModel:IsA("Model") then
					for seatIdx = 1, 3 do
						local pSeat = busModel:FindFirstChild("PassengerSeat_" .. tostring(seatIdx))
						if pSeat and pSeat:IsA("Seat") and pSeat.Occupant == nil then
							root.CFrame = pSeat.CFrame + Vector3.new(0, 1.8, 0)
							pSeat:Sit(hum)
							seated = true
							break
						end
					end
				end
				if not seated then
					local offset = Vector3.new(((idx - 1) % 2) * 2.2 - 1.1, 2.8, 1.0 + math.floor((idx - 1) / 2) * 2.5)
					root.CFrame = CFrame.new(busPos + offset)
				end
			end
		end
	end

	RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
		string.format("Đội %s (%s) đã lên Xe Khách! Chuyến đi 80 KM bắt đầu!", gate.Name, table.concat(names, ", ")),
		Color3.fromRGB(95, 245, 145)
	)
end

local function launchGateParty(gate: GateState)
	if gate.Launching then
		return
	end
	gate.Launching = true

	local squad: { Player } = {}
	for _, plr in ipairs(gate.Queue) do
		if plr.Parent == Players then
			table.insert(squad, plr)
		end
	end

	for _, plr in ipairs(squad) do
		playerToGate[plr] = nil
	end
	table.clear(gate.Queue)
	updateGateBillboard(gate)

	if #squad == 0 then
		gate.Launching = false
		gate.Countdown = GameConfig.LOBBY_QUEUE.DefaultCountdownSeconds
		updateGateBillboard(gate)
		return
	end

	local placeId = GameConfig.GAMEPLAY_PLACE_ID
	if placeId > 0 and not RunService:IsStudio() then
		task.spawn(function()
			local reserveOk, accessCodeOrErr = pcall(function()
				return TeleportService:ReserveServer(placeId)
			end)
			if not reserveOk or typeof(accessCodeOrErr) ~= "string" then
				warn("[LobbyQueueManager] ReserveServer that bai: " .. tostring(accessCodeOrErr))
				for _, plr in ipairs(squad) do
					if plr.Parent == Players then
						RemotesInit.GetEvent("GameBannerAlert"):FireClient(
							plr,
							"Không thể khởi tạo chuyến xe riêng lúc này, vui lòng xếp hàng lại!",
							Color3.fromRGB(255, 95, 85)
						)
					end
				end
				gate.Launching = false
				gate.Countdown = GameConfig.LOBBY_QUEUE.DefaultCountdownSeconds
				updateGateBillboard(gate)
				return
			end

			local teleportOptions = Instance.new("TeleportOptions")
			local mutableOpts = (teleportOptions :: unknown) :: { ReservedServerAccessCode: string }
			mutableOpts.ReservedServerAccessCode = accessCodeOrErr

			local tpOk, tpErr = pcall(function()
				TeleportService:TeleportAsync(placeId, squad, teleportOptions)
			end)
			if not tpOk then
				warn("[LobbyQueueManager] TeleportAsync that bai: " .. tostring(tpErr))
				for _, plr in ipairs(squad) do
					if plr.Parent == Players then
						RemotesInit.GetEvent("GameBannerAlert"):FireClient(
							plr,
							"Dịch chuyển sang bản đồ hành trình thất bại, vui lòng thử lại!",
							Color3.fromRGB(255, 95, 85)
						)
					end
				end
			end

			task.wait(2)
			gate.Launching = false
			gate.Countdown = GameConfig.LOBBY_QUEUE.DefaultCountdownSeconds
			updateGateBillboard(gate)
		end)
	else
		boardSquadOntoBusInStudio(gate, squad)
		task.delay(2, function()
			gate.Launching = false
			gate.Countdown = GameConfig.LOBBY_QUEUE.DefaultCountdownSeconds
			updateGateBillboard(gate)
		end)
	end
end

local function buildGatePad(depotFolder: Instance, gateName: string, displayIndex: number, worldPos: Vector3): GateState
	local existing = depotFolder:FindFirstChild(gateName)
	if existing then
		existing:Destroy()
	end

	local pad = Instance.new("Part")
	pad.Name = gateName
	pad.Anchored = true
	pad.CanCollide = false
	pad.CastShadow = false
	pad.Material = Enum.Material.Neon
	pad.Transparency = 0.45
	pad.Color = Color3.fromRGB(220, 170, 55)
	pad.Size = GATE_PAD_SIZE
	pad.Position = worldPos
	pad.Parent = depotFolder

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "QueueCountdownGui"
	billboard.Size = UDim2.fromOffset(230, 68)
	billboard.StudsOffset = Vector3.new(0, 5.2, 0)
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = 140
	billboard.Parent = pad

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(18, 22, 32)
	lbl.BackgroundTransparency = 0.16
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(255, 225, 120)
	lbl.Text = ""
	lbl.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = lbl

	local gateState: GateState = {
		Name = gateName,
		DisplayIndex = displayIndex,
		Pad = pad,
		StatusLabel = lbl,
		Queue = {},
		Countdown = GameConfig.LOBBY_QUEUE.DefaultCountdownSeconds,
		Launching = false,
	}
	updateGateBillboard(gateState)
	return gateState
end

function LobbyQueueManager.Init()
	if not GameConfig.ENABLE_LOBBY_QUEUE or initialized then
		return
	end
	initialized = true

	local depot = Workspace:FindFirstChild("StartDepot")
	if not depot then
		local created = Instance.new("Folder")
		created.Name = "StartDepot"
		created.Parent = Workspace
		depot = created
	end

	if not depot then
		return
	end

	for idx, gateName in ipairs(GATE_ORDER) do
		local pos = GameConfig.LOBBY_QUEUE.GatePositions[gateName] or Vector3.new(28, 1.15, -4 + (idx - 1) * 15)
		local gateState = buildGatePad(depot, gateName, idx, pos)
		table.insert(gates, gateState)
	end

	Players.PlayerRemoving:Connect(function(plr: Player)
		removePlayerFromGate(plr)
	end)

	task.spawn(function()
		while initialized do
			task.wait(POLL_INTERVAL)

			-- Đồng bộ danh sách người chơi đang đứng trong từng ô BusGate_1 / BusGate_2
			for _, plr in ipairs(Players:GetPlayers()) do
				local matchedGate: GateState? = nil
				for _, gate in ipairs(gates) do
					if not gate.Launching and isPlayerInsideGatePad(plr, gate.Pad) then
						matchedGate = gate
						break
					end
				end

				if matchedGate then
					addPlayerToGate(plr, matchedGate)
				elseif playerToGate[plr] ~= nil then
					removePlayerFromGate(plr)
				end
			end

			-- Cập nhật bộ đếm ngược cho từng cổng chờ
			for _, gate in ipairs(gates) do
				if not gate.Launching and #gate.Queue > 0 then
					gate.Countdown -= POLL_INTERVAL
					if gate.Countdown <= 0 then
						launchGateParty(gate)
					else
						updateGateBillboard(gate)
					end
				end
			end
		end
	end)
end

return LobbyQueueManager
