--!strict
-- Điểm khởi chạy trung tâm trên Server của Game 1: Chuyến Xe Đêm Xuyên Sương
-- Vòng lặp khép kín: Xuất phát 0 KM -> Trạm dừng mỗi 10 KM -> Boss 80 KM -> Nghỉ 12s & Tái khởi hành tự động

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))

local ServerFolder = script.Parent
local WorldBuilder = require(ServerFolder:WaitForChild("WorldBuilder"))
local DataManager = require(ServerFolder:WaitForChild("DataManager"))
local DownedReviveManager = require(ServerFolder:WaitForChild("DownedReviveManager"))
local BusController = require(ServerFolder:WaitForChild("BusController"))
local MonetizationService = require(ServerFolder:WaitForChild("MonetizationService"))
local ChunkAndLootManager = require(ServerFolder:WaitForChild("ChunkAndLootManager"))
local MonsterDirector = require(ServerFolder:WaitForChild("MonsterDirector"))
local LobbyQueueManager = require(ServerFolder:WaitForChild("LobbyQueueManager"))
local AnalyticsManager = require(ServerFolder:WaitForChild("AnalyticsManager"))
local DailyQuestManager = require(ServerFolder:WaitForChild("DailyQuestManager"))
local LeaderboardManager = require(ServerFolder:WaitForChild("LeaderboardManager"))
local GearManager = require(ServerFolder:WaitForChild("GearManager"))

-- 1. Khởi tạo toàn bộ RemoteEvents, Bản đồ & Hệ thống
RemotesInit.GetFolder()
local nightBusModel = WorldBuilder.BuildAll()
DataManager.Init()
DailyQuestManager.Init()
BusController.Init(nightBusModel)
MonetizationService.Init()
ChunkAndLootManager.Init()
MonsterDirector.Init()
GearManager.Init()
LobbyQueueManager.Init()
LeaderboardManager.Init()

-- 2. Đăng ký phần thưởng từ Developer Products
MonetizationService.RegisterRewardCallback("FullFuelAndBattery", function(_buyer: Player)
	BusController.RefillAllFromShop()
	RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
		"Tiếp tế khẩn cấp đã nạp đầy 100% Xăng & Ắc-Quy cho chuyến xe!",
		Color3.fromRGB(95, 235, 140)
	)
end)

local teamWipeTimer = 0
local lastBroadcastSignature = ""
local lastQuickPingClock: { [Player]: number } = {}
local lastSettingsClickClock: { [Player]: number } = {}
local lastRecallClock: { [Player]: number } = {}
local speedRecordBrokenBy: { [Player]: boolean } = {}

local function teleportSinglePlayerToBus(player: Player, busPos: Vector3)
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hum or not root then
		return
	end
	local seatPart = hum.SeatPart
	if seatPart then
		local seatWeld = seatPart:FindFirstChild("SeatWeld")
		if seatWeld then
			seatWeld:Destroy()
		end
	end
	hum.Sit = false
	root.AssemblyLinearVelocity = Vector3.zero

	for seatIdx = 1, 3 do
		local seatInst = nightBusModel:FindFirstChild("PassengerSeat_" .. tostring(seatIdx))
		if seatInst and seatInst:IsA("Seat") and seatInst.Occupant == nil then
			root.CFrame = seatInst.CFrame + Vector3.new(0, 1.8, 0)
			seatInst:Sit(hum)
			return
		end
	end
	root.CFrame = CFrame.new(busPos + Vector3.new(0, 3.0, -1.0))
end

-- Về Xe Khẩn Cấp (chống bỏ rơi đồng đội ở trạm xa > 90 studs, cooldown 20s)
local lastRecallAttemptClock: { [Player]: number } = {}
local charAddedConns: { [Player]: RBXScriptConnection } = {}
RemotesInit.GetEvent("RecallToBusRequest").OnServerEvent:Connect(function(player: Player)
	local snap = BusController.GetSnapshot()
	if not snap or snap.GameEnded or player:GetAttribute("IsDowned") == true then
		return
	end
	local now = os.clock()
	if lastRecallAttemptClock[player] and (now - lastRecallAttemptClock[player]) < 1.5 then
		return
	end
	lastRecallAttemptClock[player] = now
	local cd = GameConfig.RECALL_TO_BUS.CooldownSec
	if lastRecallClock[player] and (now - lastRecallClock[player]) < cd then
		local remain = math.max(1, math.ceil(cd - (now - lastRecallClock[player])))
		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			string.format("Chức năng Về Xe Khẩn Cấp đang hồi (%ds)...", remain),
			Color3.fromRGB(255, 195, 105)
		)
		return
	end

	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local busPos = snap.BusPosition :: Vector3?
	if not root or not busPos then
		return
	end
	local dist = (root.Position - busPos).Magnitude
	if dist < GameConfig.RECALL_TO_BUS.MinDistanceStuds and root.Position.Y >= GameConfig.RECALL_TO_BUS.VoidFallY then
		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			string.format(
				"Bạn chỉ cách xe %dm! Hãy chạy bộ lên bậc cửa phải (chỉ dùng Về Xe khi bị bỏ xa > %dm).",
				math.floor(dist),
				GameConfig.RECALL_TO_BUS.MinDistanceStuds
			),
			Color3.fromRGB(130, 225, 255)
		)
		return
	end

	lastRecallClock[player] = now
	teleportSinglePlayerToBus(player, busPos)
	RemotesInit.GetEvent("GameBannerAlert"):FireClient(
		player,
		"Đã đưa bạn trở về an toàn trên khoang Xe Khách!",
		Color3.fromRGB(95, 245, 145)
	)
end)

-- Lưu bền vững tùy chọn cá nhân (Mức Đồ Họa 1-3 & Âm Thanh Môi Trường) vào DataStore
RemotesInit.GetEvent("UpdateClientSettingsRequest").OnServerEvent:Connect(function(player: Player, settingKey: unknown, value: unknown)
	if typeof(settingKey) ~= "string" then
		return
	end
	local now = os.clock()
	if lastSettingsClickClock[player] and (now - lastSettingsClickClock[player]) < 0.35 then
		return
	end
	lastSettingsClickClock[player] = now

	local profile = DataManager.GetProfile(player)
	if not profile then
		return
	end
	if settingKey == "GraphicsQuality" and typeof(value) == "number" and value == value and math.abs(value) < math.huge then
		local clamped = math.clamp(math.floor(value), 1, 3)
		profile.GraphicsQuality = clamped
		profile.LowGraphicsMode = (clamped == 1)
	elseif settingKey == "LowGraphicsMode" and typeof(value) == "boolean" then
		profile.LowGraphicsMode = value
		profile.GraphicsQuality = if value then 1 else 2
	elseif settingKey == "AmbientAudioMuted" and typeof(value) == "boolean" then
		profile.AmbientAudioMuted = value
	else
		return
	end
	DataManager.SyncMetaToClient(player)
end)

-- Giao tiếp nhanh Co-op 1 chạm (Quick Chat / Ping trên đầu nhân vật & Banner tổ đội)
RemotesInit.GetEvent("QuickPingRequest").OnServerEvent:Connect(function(player: Player, pingId: unknown)
	if typeof(pingId) ~= "string" then
		return
	end
	local spec = GameConfig.QUICK_PINGS[pingId]
	if not spec then
		return
	end
	local isDowned = player:GetAttribute("IsDowned") == true
	if isDowned and not spec.AllowWhenDowned then
		return
	end
	local now = os.clock()
	if lastQuickPingClock[player] and (now - lastQuickPingClock[player]) < 2.5 then
		return
	end
	lastQuickPingClock[player] = now

	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if root then
		local existing = root:FindFirstChild("QuickPingBillboard")
		if existing then
			existing:Destroy()
		end
		local bb = Instance.new("BillboardGui")
		bb.Name = "QuickPingBillboard"
		bb.Size = UDim2.fromOffset(190, 42)
		bb.StudsOffset = Vector3.new(0, 4.6, 0)
		bb.AlwaysOnTop = true
		bb.MaxDistance = 180
		bb.Parent = root

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundColor3 = Color3.fromRGB(18, 22, 32)
		lbl.BackgroundTransparency = 0.14
		lbl.Font = Enum.Font.GothamBold
		lbl.TextScaled = true
		lbl.TextColor3 = spec.Color
		lbl.Text = spec.Text
		lbl.Parent = bb

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = lbl

		task.delay(4.0, function()
			if bb.Parent then
				bb:Destroy()
			end
		end)
	end

	RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
		string.format("[PING] %s: %s", player.DisplayName, spec.Text),
		spec.Color
	)
end)

MonetizationService.RegisterRewardCallback("ReviveAll", function(_buyer: Player)
	teamWipeTimer = 0
	local snap = BusController.GetSnapshot()
	local busPos = if snap then snap.BusPosition else Vector3.new(0, 3.2, 6)
	DownedReviveManager.TeleportAllToBusOrDepot(busPos, true)
	RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
		"Cả đội đã được hồi sinh 100% máu ngay trong khoang Xe Khách!",
		Color3.fromRGB(95, 240, 145)
	)
end)

-- 3. Quản lý vòng đời người chơi vào / rời phòng & Thưởng Chơi Cùng Bạn Bè (+10% / bạn, tối đa +30%)
local function refreshFriendBonusesForAll(notifyPlayer: Player?)
	task.spawn(function()
		local playersList = Players:GetPlayers()
		for _, plr in ipairs(playersList) do
			if plr.Parent == Players then
				local friendCount = 0
				for _, other in ipairs(playersList) do
					if other ~= plr and other.Parent == Players and plr.UserId > 0 and other.UserId > 0 then
						local ok, isFriend = pcall(function()
							return plr:IsFriendsWithAsync(other.UserId)
						end)
						if ok and isFriend then
							friendCount += 1
						end
					end
				end
				DataManager.SetFriendCount(plr, friendCount)
				if notifyPlayer == plr and friendCount > 0 then
					local pct = math.min(
						math.floor(GameConfig.FRIEND_BONUS.MaxBonus * 100 + 0.5),
						math.floor(friendCount * GameConfig.FRIEND_BONUS.BonusPerFriend * 100 + 0.5)
					)
					local targetPlr = plr
					local countSnap = friendCount
					task.delay(5.8, function()
						if targetPlr.Parent == Players then
							RemotesInit.GetEvent("GameBannerAlert"):FireClient(
								targetPlr,
								string.format(
									"THƯỞNG BẠN BÈ: Đang chơi cùng %d người bạn (+%d%% Vé Vàng mọi mốc)!",
									countSnap,
									pct
								),
								Color3.fromRGB(115, 240, 165)
							)
						end
					end)
				end
			end
		end
	end)
end

local function onPlayerAdded(player: Player)
	local loadedProfile = DataManager.LoadPlayer(player)
	if not loadedProfile then
		return
	end
	AnalyticsManager.LogOnboardingStep(player, 1, "JoinedDepot")
	MonetizationService.ApplyGamepassPerks(player)
	if player.Parent ~= Players then
		return
	end
	DailyQuestManager.ProcessPlayerLogin(player)
	refreshFriendBonusesForAll(player)

	local function setupChar(character: Model)
		task.wait(0.2)
		local snap = BusController.GetSnapshot()
		local busPos = if snap then snap.BusPosition else Vector3.new(0, 3.2, 6)
		local km = if snap then snap.DistanceKm else 0
		DownedReviveManager.BindCharacter(player, character, busPos, km)
		MonetizationService.ApplyStarterClassToPlayer(player, km <= GameConfig.SAFE_CLASS_SWITCH_KM)
		GearManager.GiveStarterGear(player)
		DataManager.SyncMetaToClient(player)

		-- Nội tại tự hồi máu nhẹ 1 HP/s (2 HP mỗi 2s) cho Class Y Tá Ca Đêm
		task.spawn(function()
			while character.Parent do
				task.wait(2)
				if player:GetAttribute("IsDowned") ~= true then
					local profile = DataManager.GetProfile(player)
					local cls = if profile then GameConfig.CLASSES[profile.SelectedClass] else nil
					local hum = character:FindFirstChildOfClass("Humanoid")
					if cls and cls.PassiveHealPer2Sec > 0 and hum and hum.Health > 0 and hum.Health < hum.MaxHealth then
						hum.Health = math.min(hum.MaxHealth, hum.Health + cls.PassiveHealPer2Sec)
					end
				end
			end
		end)
	end

	if charAddedConns[player] then
		charAddedConns[player]:Disconnect()
	end
	charAddedConns[player] = player.CharacterAdded:Connect(setupChar)
	if player.Character then
		task.spawn(setupChar, player.Character)
	end

	-- Đảm bảo người mới vào phòng nhận ngay gói BusStateUpdate ở nhịp đồng bộ kế tiếp
	lastBroadcastSignature = ""
	-- Gửi Banner chào mừng bản cập nhật tuần này ngay khi người chơi vừa vào phòng
	task.delay(0.85, function()
		if player.Parent then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				GameConfig.CURRENT_UPDATE.WelcomeBanner,
				Color3.fromRGB(130, 235, 255)
			)
		end
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, existingPlayer in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, existingPlayer)
end
Players.PlayerRemoving:Connect(function(player)
	local snap = BusController.GetSnapshot()
	if snap and typeof(snap.DistanceKm) == "number" and snap.DistanceKm > 0 then
		DataManager.UpdateBestDistance(player, snap.DistanceKm)
	end
	local prof = DataManager.GetProfile(player)
	if prof and prof.BestDistanceKm > 0 then
		LeaderboardManager.RecordPlayerBest(player, prof.BestDistanceKm)
	end
	if prof and prof.BestVictoryTimeSec > 0 then
		LeaderboardManager.RecordPlayerSpeedrun(player, prof.BestVictoryTimeSec)
	end
	DataManager.CleanupPlayer(player)
	if charAddedConns[player] then
		charAddedConns[player]:Disconnect()
		charAddedConns[player] = nil
	end
	lastQuickPingClock[player] = nil
	lastSettingsClickClock[player] = nil
	lastRecallClock[player] = nil
	lastRecallAttemptClock[player] = nil
	speedRecordBrokenBy[player] = nil
	refreshFriendBonusesForAll(nil)
end)

-- 4. Khởi động lại chuyến xe mới sau khi Thắng hoặc Thua
local hudSyncTimer = 0
local forceSyncTimer = 0
local lastAwardedMilestone = 0
local lastSyncedQuestKm = 0
local claimed80KmVictoryThisRun = false
local restartingScheduled = false
local runTimerActive = false
local runElapsedSeconds = 0
local victory80KmElapsedSec = 0

local function buildMvpSummaryLine(): string
	local topHunterName = ""
	local topHunterScore = 0
	local topRepairName = ""
	local topRepairScore = 0
	local topMedicName = ""
	local topMedicScore = 0

	for _, plr in ipairs(Players:GetPlayers()) do
		local prof = DataManager.GetProfile(plr)
		if prof then
			if prof.RunMonsterHits > topHunterScore then
				topHunterScore = prof.RunMonsterHits
				topHunterName = plr.DisplayName
			end
			if prof.RunWindowRepairs > topRepairScore then
				topRepairScore = prof.RunWindowRepairs
				topRepairName = plr.DisplayName
			end
			if prof.RunRevives > topMedicScore then
				topMedicScore = prof.RunRevives
				topMedicName = plr.DisplayName
			end
		end
	end

	local parts: { string } = {}
	if topHunterScore > 0 then
		table.insert(parts, string.format("Diệt Quái: %s (%d)", topHunterName, topHunterScore))
	end
	if topRepairScore > 0 then
		table.insert(parts, string.format("Hàn Cửa: %s (%d)", topRepairName, topRepairScore))
	end
	if topMedicScore > 0 then
		table.insert(parts, string.format("Cứu Hộ: %s (%d)", topMedicName, topMedicScore))
	end

	if #parts == 0 then
		return "MVP Chuyến Xe: Toàn đội đã đồng hành xuyên màn sương đêm!"
	end
	return "MVP: " .. table.concat(parts, "  |  ")
end

local function buildBusStateSignature(snap: { [string]: unknown } | BusController.BusSnapshot): string
	return string.format(
		"%.1f|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d",
		tonumber(snap.DistanceKm) or 0,
		tonumber(snap.Speed) or 0,
		tonumber(snap.Fuel) or 0,
		tonumber(snap.MaxFuel) or 100,
		tonumber(snap.Battery) or 0,
		tonumber(snap.MaxBattery) or 100,
		tonumber(snap.Armor) or 0,
		tonumber(snap.MinWindowArmor) or 0,
		tonumber(snap.ChassisHealth) or 0,
		tonumber(snap.MaxChassisHealth) or 250,
		if snap.HeadlightsOn then 1 else 0,
		if snap.IsFrosted then 1 else 0,
		if snap.InDarkTunnel then 1 else 0,
		if snap.InStormBridge then 1 else 0,
		if snap.EndlessMode then 1 else 0,
		if snap.CargoActive then 1 else 0,
		if snap.NightmareMode then 1 else 0,
		tonumber(snap.TrunkCount) or 0,
		tonumber(snap.RunElapsedSeconds) or 0,
		if snap.GameEnded then 1 else 0
	)
end

local function broadcastExpeditionSummary(isVictory: boolean, title: string, reason: string, distanceKm: number)
	local summaryRemote = RemotesInit.GetEvent("ExpeditionSummaryUpdate")
	local mvpLine = buildMvpSummaryLine()
	local summaryRunSec = if victory80KmElapsedSec > 0 and isVictory
		then victory80KmElapsedSec
		else math.floor(runElapsedSeconds + 0.5)
	for _, plr in ipairs(Players:GetPlayers()) do
		AnalyticsManager.LogOnboardingStep(plr, 4, "FinishedFirstExpedition")
		local prof = DataManager.GetProfile(plr)
		local bestKm = if prof then prof.BestDistanceKm else distanceKm
		local bestTimeSec = if prof then prof.BestVictoryTimeSec else 0
		local earnedTickets = if prof then prof.EarnedTicketsThisRun else 0
		local totalTickets = if prof then prof.GoldTickets else 0
		summaryRemote:FireClient(plr, {
			Close = false,
			IsVictory = isVictory,
			Title = title,
			Reason = reason,
			MvpLine = mvpLine,
			DistanceKm = distanceKm,
			TargetKm = GameConfig.TARGET_DISTANCE_KM,
			BestDistanceKm = bestKm,
			RunTimeSeconds = summaryRunSec,
			BestVictoryTimeSec = bestTimeSec,
			NewSpeedRecord = speedRecordBrokenBy[plr] == true,
			EarnedTickets = earnedTickets,
			TotalTickets = totalTickets,
			IntermissionSeconds = GameConfig.INTERMISSION_SECONDS,
		})
	end
end

local function scheduleNewExpedition()
	if restartingScheduled then
		return
	end
	restartingScheduled = true
	task.delay(GameConfig.INTERMISSION_SECONDS, function()
		-- Quan trọng: Reset BusController TRƯỚC ChunkAndLootManager để không xóa nhầm activeRoadObstacles mới đăng ký!
		MonsterDirector.ResetAll()
		GearManager.ResetFlares()
		BusController.ResetForNewExpedition()
		ChunkAndLootManager.ResetAll()
		DataManager.ResetRunStateForAll()

		lastAwardedMilestone = 0
		lastSyncedQuestKm = 0
		claimed80KmVictoryThisRun = false
		teamWipeTimer = 0
		runTimerActive = false
		runElapsedSeconds = 0
		victory80KmElapsedSec = 0
		table.clear(speedRecordBrokenBy)
		lastBroadcastSignature = ""
		restartingScheduled = false

		for _, plr in ipairs(Players:GetPlayers()) do
			MonetizationService.ApplyStarterClassToPlayer(plr, true)
			GearManager.GiveStarterGear(plr)
			DataManager.SyncMetaToClient(plr)
		end
		LeaderboardManager.RefreshBoard()
		DownedReviveManager.TeleportAllToBusOrDepot(Vector3.new(16, 2.5, 6), true)

		RemotesInit.GetEvent("ExpeditionSummaryUpdate"):FireAllClients({
			Close = true,
		})
		RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
			string.format(
				"[%s] CHUYẾN XE ĐÊM MỚI ĐÃ SẴN SÀNG TẠI BẾN (0.0 KM)! Lên xe để xuất phát!",
				GameConfig.CURRENT_UPDATE.Title
			),
			Color3.fromRGB(115, 235, 255)
		)
	end)
end

local voidRescueAccum = 0

RunService.Heartbeat:Connect(function(dt: number)
	BusController.Step(dt)

	local snap = BusController.GetSnapshot()
	if not snap then
		return
	end

	MonsterDirector.Step(dt, snap)
	GearManager.Step(dt)
	ChunkAndLootManager.UpdateForBusZ(snap.CurrentZ)

	-- Tự động cứu người chơi rơi xuống vực / lọt gầm (2 Hz, 0 tốn CPU)
	voidRescueAccum += dt
	if voidRescueAccum >= 0.5 then
		voidRescueAccum = 0
		if not snap.GameEnded then
			local busPos = snap.BusPosition :: Vector3?
			if busPos then
				for _, plr in ipairs(Players:GetPlayers()) do
					local char = plr.Character
					local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
					if root and root.Position.Y < GameConfig.RECALL_TO_BUS.VoidFallY then
						teleportSinglePlayerToBus(plr, busPos)
						RemotesInit.GetEvent("GameBannerAlert"):FireClient(
							plr,
							"Hệ thống chống kẹt đã đưa bạn trở lại khoang Xe Khách!",
							Color3.fromRGB(115, 235, 255)
						)
					end
				end
			end
		end
	end

	-- Đồng hồ Speedrun 80 KM: chỉ bắt đầu đếm khi xe thực sự xuất phát khỏi Bến (>= 0.2 KM)
	if not snap.GameEnded then
		if not runTimerActive and snap.DistanceKm >= 0.2 then
			runTimerActive = true
		end
		if runTimerActive then
			runElapsedSeconds += dt
		end
	end
	snap.RunElapsedSeconds = math.floor(runElapsedSeconds)

	-- Thưởng cột mốc mỗi 10 KM (mở rộng không giới hạn khi bật Chế Độ Vô Tận Endless)
	local milestone = math.floor(snap.DistanceKm / GameConfig.STATION_INTERVAL_KM)
	local endlessOn = BusController.IsEndlessMode()
	if not snap.GameEnded and milestone > lastAwardedMilestone and (endlessOn or milestone <= 8) then
		lastAwardedMilestone = milestone
		local bonusTickets = 15 + math.min(milestone, 15) * 5
		local milestoneKm = milestone * GameConfig.STATION_INTERVAL_KM
		local milestoneSku = "Milestone_" .. tostring(milestoneKm) .. "KM"
		for _, plr in ipairs(Players:GetPlayers()) do
			DataManager.AddTickets(plr, bonusTickets, false, "Gameplay", milestoneSku)
			DataManager.UpdateBestDistance(plr, snap.DistanceKm)
			LeaderboardManager.RecordPlayerBest(plr, snap.DistanceKm)
		end
		if milestone == 1 then
			DailyQuestManager.AwardBadgeForAll("First10KM")
		elseif milestone == 3 then
			DailyQuestManager.AwardBadgeForAll("SnowPass30KM")
			DailyQuestManager.UnlockAchievementForAll("SnowPassExplorer")
		elseif milestone == 10 then
			DailyQuestManager.AwardBadgeForAll("Endless100KM")
			DailyQuestManager.UnlockAchievementForAll("EndlessLegend")
		end
		local runMult = DataManager.GetRunTicketMultiplier()
		local displayMilestoneTickets = math.floor(bonusTickets * runMult + 0.5)
		local nightmareTag = if BusController.IsNightmareMode() then " (x1.5 Ác Mộng!)" else ""
		RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
			string.format(
				"ĐÃ TỚI CỘT MỐC %d KM! Cả đội nhận +%d Vé Vàng%s! Ghé trạm bên phải để nhặt Xăng & Sắt!",
				milestoneKm,
				displayMilestoneTickets,
				nightmareTag
			),
			Color3.fromRGB(255, 215, 75)
		)
	end

	-- Điều kiện Chiến Thắng tại mốc 80 KM (Chế Độ Vô Tận nhận thưởng & chốt Kỷ Lục Tốc Độ 80 KM rồi chạy tiếp!)
	if not snap.GameEnded and not claimed80KmVictoryThisRun and snap.DistanceKm >= GameConfig.TARGET_DISTANCE_KM then
		claimed80KmVictoryThisRun = true
		victory80KmElapsedSec = math.max(1, math.floor(runElapsedSeconds + 0.5))
		local cargoActive = BusController.IsCargoContractActive()
		local nightmareOn = BusController.IsNightmareMode()
		local cargoBonus = if cargoActive then GameConfig.CARGO_CONTRACT.BonusTicketsAt80KM else 0
		for _, plr in ipairs(Players:GetPlayers()) do
			DataManager.AddTickets(plr, 150, false, "Gameplay", "Victory_80KM")
			if cargoBonus > 0 then
				DataManager.AddTickets(plr, cargoBonus, false, "Gameplay", "CargoContract_80KM")
			end
			DataManager.UpdateBestDistance(plr, snap.DistanceKm)
			if DataManager.UpdateBestVictoryTime(plr, victory80KmElapsedSec) then
				speedRecordBrokenBy[plr] = true
			end
			LeaderboardManager.RecordPlayerBest(plr, snap.DistanceKm)
			LeaderboardManager.RecordPlayerSpeedrun(plr, victory80KmElapsedSec)
			DataManager.SavePlayer(plr)
		end
		DailyQuestManager.AwardBadgeForAll("Victory80KM")
		if nightmareOn then
			DailyQuestManager.AwardBadgeForAll("NightmareVictory80KM")
			DailyQuestManager.UnlockAchievementForAll("NightmareSurvivor")
		end

		local runMult = DataManager.GetRunTicketMultiplier()
		local displayVictoryTickets = math.floor(150 * runMult + 0.5)
		local displayCargoTickets = math.floor(cargoBonus * runMult + 0.5)
		local cargoText = if displayCargoTickets > 0
			then string.format(" + %d Vé Hợp Đồng Hàng Hóa!", displayCargoTickets)
			else ""
		local nightmareSuffix = if nightmareOn then " [ÁC MỘNG +50% VÉ]" else ""
		local timeStr = string.format("%02d:%02d", math.floor(victory80KmElapsedSec / 60), victory80KmElapsedSec % 60)

		if endlessOn then
			RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
				string.format(
					"CHINH PHỤC 80.0 KM TRONG %s%s! (+%d Vé Vàng%s) — CHẾ ĐỘ VÔ TẬN ĐANG TIẾP TỤC!",
					timeStr,
					nightmareSuffix,
					displayVictoryTickets,
					cargoText
				),
				Color3.fromRGB(255, 200, 65)
			)
		else
			BusController.SetGameEnded(true)
			broadcastExpeditionSummary(
				true,
				if nightmareOn
					then "CHIẾN THẮNG ÁC MỘNG! ĐÃ VƯỢT 80.0 KM"
					else "CHIẾN THẮNG! ĐÃ VƯỢT 80.0 KM SƯƠNG MÙ",
				string.format(
					"Cập Bến Thu Phí An Toàn trong %s!%s%s",
					timeStr,
					cargoText,
					nightmareSuffix
				),
				GameConfig.TARGET_DISTANCE_KM
			)
			RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
				string.format(
					"CHIẾN THẮNG (%s)%s! Chuyến xe đã vượt qua 80 KM an toàn! (+%d Vé Vàng%s) | Chuyến mới sau %ds...",
					timeStr,
					nightmareSuffix,
					displayVictoryTickets,
					cargoText,
					GameConfig.INTERMISSION_SECONDS
				),
				Color3.fromRGB(90, 245, 135)
			)
			scheduleNewExpedition()
		end
	end

	-- Điều kiện Thất Bại 1: Khung gầm xe vỡ nát
	if not snap.GameEnded and snap.ChassisHealth <= 0 then
		BusController.SetGameEnded(true)
		for _, plr in ipairs(Players:GetPlayers()) do
			DataManager.UpdateBestDistance(plr, snap.DistanceKm)
			LeaderboardManager.RecordPlayerBest(plr, snap.DistanceKm)
			DataManager.SavePlayer(plr)
		end
		broadcastExpeditionSummary(
			false,
			"CHUYẾN XE ĐÃ VỠ NÁT",
			"Khung gầm xe khách đã bị phá hủy hoàn toàn giữa màn sương mù.",
			snap.DistanceKm
		)
		RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
			string.format(
				"CHUYẾN XE ĐÃ VỠ NÁT GIỮA SƯƠNG MÙ (%.1f KM)! Khởi hành lại sau %ds...",
				snap.DistanceKm,
				GameConfig.INTERMISSION_SECONDS
			),
			Color3.fromRGB(255, 75, 75)
		)
		scheduleNewExpedition()
	end

	-- Điều kiện Thất Bại 2: Toàn bộ hành khách đều gục ngã quá thời gian chờ cứu viện
	if not snap.GameEnded then
		if DownedReviveManager.AreAllActivePlayersDowned() then
			teamWipeTimer += dt
			if teamWipeTimer >= GameConfig.TEAM_WIPE_GRACE_SECONDS then
				BusController.SetGameEnded(true)
				for _, plr in ipairs(Players:GetPlayers()) do
					DataManager.UpdateBestDistance(plr, snap.DistanceKm)
					LeaderboardManager.RecordPlayerBest(plr, snap.DistanceKm)
					DataManager.SavePlayer(plr)
				end
				broadcastExpeditionSummary(
					false,
					"TOÀN ĐỘI ĐÃ GỤC NGÃ",
					"Không còn hành khách nào đủ sức tiếp tục chuyến xe đêm.",
					snap.DistanceKm
				)
				RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
					string.format(
						"TOÀN ĐỘI ĐÃ GỤC NGÃ TẠI %.1f KM! Hồi phục về Bến Xuất Phát sau %ds...",
						snap.DistanceKm,
						GameConfig.INTERMISSION_SECONDS
					),
					Color3.fromRGB(255, 75, 75)
				)
				scheduleNewExpedition()
			end
		else
			teamWipeTimer = 0
		end
	end

	hudSyncTimer += dt
	forceSyncTimer += dt
	if hudSyncTimer >= 0.2 then
		hudSyncTimer = 0
		if not snap.GameEnded then
			if snap.DistanceKm >= 1.0 then
				AnalyticsManager.LogOnboardingStepForAll(2, "DepartedHighway")
			end
			if snap.DistanceKm >= 10.0 then
				AnalyticsManager.LogOnboardingStepForAll(3, "ReachedFirst10KM")
			end
			local wholeKm = math.floor(snap.DistanceKm)
			if wholeKm > lastSyncedQuestKm and wholeKm <= 30 then
				lastSyncedQuestKm = wholeKm
				DailyQuestManager.SetQuestProgressForAll("Reach30KM", wholeKm)
			end
		end
		-- Nén băng thông: chỉ gửi khi thông số thay đổi hoặc giữ nhịp 1.0s lúc xe đứng yên tại Bến
		local sig = buildBusStateSignature(snap)
		if sig ~= lastBroadcastSignature or forceSyncTimer >= 1.0 then
			lastBroadcastSignature = sig
			forceSyncTimer = 0
			RemotesInit.GetEvent("BusStateUpdate"):FireAllClients(snap)
		end
	end
end)

print("[NightBusExpress - Server v1.1 - Tuyen Deo Bao Tuyet] Khoi tao thanh cong! San sang len duong 80 KM.")
