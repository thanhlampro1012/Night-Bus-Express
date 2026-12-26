--!strict
-- Quản lý lưu trữ DataStoreService an toàn (v2.1 Hardened):
-- 1. Chống ghi đè mất dữ liệu cũ khi DataStore Roblox chập chờn (LoadedFromStore guard).
-- 2. Chống rò rỉ bộ nhớ khi người chơi vào rồi thoát ngay trong lúc GetAsync đang tải.
-- 3. Lưu song song (Parallel BindToClose) đảm bảo kịp hạn 30s khi đóng Server.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))

local AnalyticsManager = require(script.Parent:WaitForChild("AnalyticsManager"))

local DataManager = {}

local IS_STUDIO = RunService:IsStudio()
local DATASTORE_NAME = "NightBus_PlayerData_v2"
local EFFECTIVE_DATASTORE_NAME = if IS_STUDIO then DATASTORE_NAME .. "_STUDIO" else DATASTORE_NAME
local DATA_SCHEMA_VERSION = 2
local SESSION_LOCK_TTL_SEC = 300
local MAX_SAVED_RECEIPTS = 50
local CURRENT_JOB_ID = if #game.JobId > 0 then game.JobId else HttpService:GenerateGUID(false)

local playerStore: GlobalDataStore? = nil
pcall(function()
	playerStore = DataStoreService:GetDataStore(EFFECTIVE_DATASTORE_NAME)
end)

export type SessionLock = {
	jobId: string,
	lockedAt: number,
}

export type DailyQuestState = {
	Progress: number,
	Claimed: boolean,
}

export type PlayerProfile = {
	SessionLock: SessionLock?,
	GoldTickets: number,
	BestDistanceKm: number,
	BestVictoryTimeSec: number,
	SelectedClass: string,
	UnlockedClasses: { [string]: boolean },
	SelectedBusSkin: string,
	UnlockedBusSkins: { [string]: boolean },
	BusUpgrades: { [string]: number },
	UnlockedAchievements: { [string]: boolean },
	LifetimeStats: { [string]: number },
	RedeemedCodes: { [string]: boolean },
	LoginStreak: number,
	LastLoginDay: number,
	DailyDayId: number,
	DailyQuests: { [string]: DailyQuestState },
	CarriedItems: { string },
	DoubleTicketsOwned: boolean,
	UVHeadlightOwned: boolean,
	LowGraphicsMode: boolean,
	GraphicsQuality: number,
	AmbientAudioMuted: boolean,
	ConsumedStarterThisRun: boolean,
	EarnedTicketsThisRun: number,
	RunMonsterHits: number,
	RunWindowRepairs: number,
	RunRevives: number,
	FriendCount: number,
	ProcessedReceipts: { string },
	LoadedFromStore: boolean,
}

local sessionProfiles: { [Player]: PlayerProfile } = {}
local savingInProgress: { [Player]: boolean } = {}
local pendingSaveFlags: { [Player]: boolean } = {}
local pendingReleaseFlags: { [Player]: boolean } = {}
local lastSaveSuccess: { [Player]: boolean } = {}
local closingPlayers: { [Player]: boolean } = {}
local lockOwned: { [Player]: boolean } = {}
local loadingPlayers: { [Player]: boolean } = {}
local activeSaves = 0
local runTicketMultiplier = 1.0

function DataManager.SetRunTicketMultiplier(mult: number)
	runTicketMultiplier = math.clamp(mult, 1.0, 3.0)
end

function DataManager.GetRunTicketMultiplier(): number
	return runTicketMultiplier
end

local function createDefaultProfile(loadedOk: boolean): PlayerProfile
	return {
		SessionLock = nil,
		GoldTickets = 50,
		BestDistanceKm = 0,
		BestVictoryTimeSec = 0,
		SelectedClass = "Driver",
		UnlockedClasses = {
			Driver = true,
		},
		SelectedBusSkin = "ClassicYellow",
		UnlockedBusSkins = {
			ClassicYellow = true,
		},
		BusUpgrades = {
			FuelTank = 0,
			BatteryPack = 0,
			ReinforcedHull = 0,
		},
		UnlockedAchievements = {},
		LifetimeStats = {
			FrostBreaks = 0,
			TotalRevives = 0,
			TotalRepairs = 0,
		},
		RedeemedCodes = {},
		LoginStreak = 0,
		LastLoginDay = 0,
		DailyDayId = 0,
		DailyQuests = {},
		CarriedItems = {},
		DoubleTicketsOwned = false,
		UVHeadlightOwned = false,
		LowGraphicsMode = false,
		GraphicsQuality = 2,
		AmbientAudioMuted = false,
		ConsumedStarterThisRun = false,
		EarnedTicketsThisRun = 0,
		RunMonsterHits = 0,
		RunWindowRepairs = 0,
		RunRevives = 0,
		FriendCount = 0,
		ProcessedReceipts = {},
		LoadedFromStore = loadedOk,
	}
end

local function updateLeaderstats(player: Player, profile: PlayerProfile)
	local leaderstats = player:FindFirstChild("leaderstats") :: Folder?
	if not leaderstats then
		local newStats = Instance.new("Folder")
		newStats.Name = "leaderstats"
		newStats.Parent = player
		leaderstats = newStats
	end

	if leaderstats then
		local bestKm = leaderstats:FindFirstChild("Best KM") :: IntValue?
		if not bestKm then
			local created = Instance.new("IntValue")
			created.Name = "Best KM"
			created.Parent = leaderstats
			bestKm = created
		end
		if bestKm then
			bestKm.Value = math.floor(profile.BestDistanceKm)
		end

		local tickets = leaderstats:FindFirstChild("Ve Vang") :: IntValue?
		if not tickets then
			local created = Instance.new("IntValue")
			created.Name = "Ve Vang"
			created.Parent = leaderstats
			tickets = created
		end
		if tickets then
			tickets.Value = profile.GoldTickets
		end
	end
end

function DataManager.LoadPlayer(player: Player): PlayerProfile?
	local profile = createDefaultProfile(playerStore == nil)
	local key = "Player_" .. tostring(player.UserId)
	loadingPlayers[player] = true
	lockOwned[player] = false

	if playerStore then
		local storeRef = playerStore :: GlobalDataStore
		for _ = 1, 3 do
			local rawLoaded: unknown = nil
			local lockBusy = false
			local ok = pcall(function()
				storeRef:UpdateAsync(key, function(oldRaw: unknown): unknown
					rawLoaded = nil
					lockBusy = false
					local nowSec = os.time()
					local nextData: { [string]: unknown } = {}
					if type(oldRaw) == "table" then
						local oldTbl = oldRaw :: { [string]: unknown }
						local oldLock = oldTbl.SessionLock
						if type(oldLock) == "table" then
							local lockTbl = oldLock :: { jobId: unknown, lockedAt: unknown }
							local lockJob = if type(lockTbl.jobId) == "string" then lockTbl.jobId else ""
							local lockedAt = if type(lockTbl.lockedAt) == "number" then lockTbl.lockedAt else 0
							if lockJob ~= "" and lockJob ~= CURRENT_JOB_ID and (nowSec - lockedAt) < SESSION_LOCK_TTL_SEC then
								lockBusy = true
								return nil
							end
						end
						for k, v in pairs(oldTbl) do
							nextData[k] = v
						end
						rawLoaded = oldRaw
					end
					nextData.SchemaVersion = DATA_SCHEMA_VERSION
					nextData.SessionLock = { jobId = CURRENT_JOB_ID, lockedAt = nowSec }
					return nextData
				end)
			end)
			if ok and not lockBusy then
				profile.LoadedFromStore = true
				lockOwned[player] = true
				profile.SessionLock = { jobId = CURRENT_JOB_ID, lockedAt = os.time() }
				if type(rawLoaded) == "table" then
					local saved = rawLoaded :: { [string]: unknown }
					profile.GoldTickets = tonumber(saved.GoldTickets) or profile.GoldTickets
					profile.BestDistanceKm = tonumber(saved.BestDistanceKm) or 0
					local savedBestTime = tonumber(saved.BestVictoryTimeSec)
					if savedBestTime and savedBestTime > 0 then
						profile.BestVictoryTimeSec = savedBestTime
					end
					if type(saved.UnlockedClasses) == "table" then
						for classId, val in pairs(saved.UnlockedClasses :: { [unknown]: unknown }) do
							if val == true then
								profile.UnlockedClasses[tostring(classId)] = true
							end
						end
					end
					if
						type(saved.SelectedClass) == "string"
						and GameConfig.CLASSES[saved.SelectedClass] ~= nil
						and profile.UnlockedClasses[saved.SelectedClass] == true
					then
						profile.SelectedClass = saved.SelectedClass
					end
					if type(saved.UnlockedBusSkins) == "table" then
						for skinId, val in pairs(saved.UnlockedBusSkins :: { [unknown]: unknown }) do
							if val == true then
								profile.UnlockedBusSkins[tostring(skinId)] = true
							end
						end
					end
					if type(saved.UnlockedAchievements) == "table" then
						for achId, val in pairs(saved.UnlockedAchievements :: { [unknown]: unknown }) do
							if val == true then
								profile.UnlockedAchievements[tostring(achId)] = true
							end
						end
					end
					-- Tự đồng bộ quyền mở khóa các Skin danh dự gắn với Thành Tựu đã đạt
					for skinId, skinSpec in pairs(GameConfig.BUS_SKINS) do
						if
							skinSpec.RequiredAchievement ~= nil
							and profile.UnlockedAchievements[skinSpec.RequiredAchievement] == true
						then
							profile.UnlockedBusSkins[skinId] = true
						end
					end
					if
						type(saved.SelectedBusSkin) == "string"
						and GameConfig.BUS_SKINS[saved.SelectedBusSkin] ~= nil
						and profile.UnlockedBusSkins[saved.SelectedBusSkin] == true
					then
						profile.SelectedBusSkin = saved.SelectedBusSkin
					end
					if type(saved.BusUpgrades) == "table" then
						local savedUpgrades = saved.BusUpgrades :: { [string]: unknown }
						for upgId, upgSpec in pairs(GameConfig.BUS_UPGRADES) do
							local lvl = tonumber(savedUpgrades[upgId])
							if lvl then
								profile.BusUpgrades[upgId] = math.clamp(math.floor(lvl), 0, upgSpec.MaxLevel)
							end
						end
					end
					if type(saved.LifetimeStats) == "table" then
						for statKey, rawVal in pairs(saved.LifetimeStats :: { [unknown]: unknown }) do
							local num = tonumber(rawVal)
							if num and num >= 0 then
								profile.LifetimeStats[tostring(statKey)] = math.floor(num)
							end
						end
					end
					if type(saved.RedeemedCodes) == "table" then
						for codeKey, val in pairs(saved.RedeemedCodes :: { [unknown]: unknown }) do
							if val == true then
								profile.RedeemedCodes[tostring(codeKey)] = true
							end
						end
					end
					profile.LoginStreak = tonumber(saved.LoginStreak) or 0
					profile.LastLoginDay = tonumber(saved.LastLoginDay) or 0
					profile.DailyDayId = tonumber(saved.DailyDayId) or 0
					if type(saved.DailyQuests) == "table" then
						for qId, qVal in pairs(saved.DailyQuests :: { [unknown]: unknown }) do
							if type(qVal) == "table" then
								local qTbl = qVal :: { [string]: unknown }
								profile.DailyQuests[tostring(qId)] = {
									Progress = tonumber(qTbl.Progress) or 0,
									Claimed = qTbl.Claimed == true,
								}
							end
						end
					end
					if type(saved.ProcessedReceipts) == "table" then
						for _, rId in ipairs(saved.ProcessedReceipts :: { unknown }) do
							if type(rId) == "string" then
								table.insert(profile.ProcessedReceipts, rId)
							end
						end
					end
					if saved.DoubleTicketsOwned == true then
						profile.DoubleTicketsOwned = true
					end
					if saved.UVHeadlightOwned == true then
						profile.UVHeadlightOwned = true
					end
					if saved.LowGraphicsMode == true then
						profile.LowGraphicsMode = true
						profile.GraphicsQuality = 1
					end
					local savedQuality = tonumber(saved.GraphicsQuality)
					if savedQuality then
						profile.GraphicsQuality = math.clamp(math.floor(savedQuality), 1, 3)
						profile.LowGraphicsMode = (profile.GraphicsQuality == 1)
					end
					if saved.AmbientAudioMuted == true then
						profile.AmbientAudioMuted = true
					end
				end
				break
			end
			task.wait(0.5)
		end
	end

	loadingPlayers[player] = nil

	-- Nếu người chơi đã thoát phòng trong lúc chờ UpdateAsync thì nhả SessionLock ngay để tránh kẹt 300s & rò rỉ bộ nhớ!
	if player.Parent ~= Players then
		if lockOwned[player] and playerStore then
			local storeRef = playerStore :: GlobalDataStore
			activeSaves += 1
			task.spawn(function()
				pcall(function()
					storeRef:UpdateAsync(key, function(oldRaw: unknown): unknown
						if type(oldRaw) ~= "table" then
							return nil
						end
						local oldTbl = oldRaw :: { [string]: unknown }
						local oldLock = oldTbl.SessionLock
						if type(oldLock) == "table" then
							local lockTbl = oldLock :: { jobId: unknown, lockedAt: unknown }
							if lockTbl.jobId == CURRENT_JOB_ID then
								local nextTbl = table.clone(oldTbl)
								nextTbl.SessionLock = nil
								return nextTbl
							end
						end
						return nil
					end)
				end)
				activeSaves = math.max(0, activeSaves - 1)
			end)
		end
		lockOwned[player] = nil
		return nil
	end

	sessionProfiles[player] = profile
	player:SetAttribute("SelectedClass", profile.SelectedClass)
	updateLeaderstats(player, profile)
	DataManager.SyncMetaToClient(player)
	return profile
end

function DataManager.IsLoading(player: Player): boolean
	return loadingPlayers[player] == true
end

function DataManager.IsReady(player: Player): boolean
	return sessionProfiles[player] ~= nil and (lockOwned[player] == true or IS_STUDIO)
end

function DataManager.SyncMetaToClient(player: Player)
	local profile = sessionProfiles[player]
	if not profile or player.Parent ~= Players then
		return
	end
	player:SetAttribute("SelectedClass", profile.SelectedClass)
	RemotesInit.GetEvent("PlayerMetaUpdate"):FireClient(player, {
		GoldTickets = profile.GoldTickets,
		BestDistanceKm = profile.BestDistanceKm,
		BestVictoryTimeSec = profile.BestVictoryTimeSec,
		SelectedClass = profile.SelectedClass,
		UnlockedClasses = profile.UnlockedClasses,
		SelectedBusSkin = profile.SelectedBusSkin,
		UnlockedBusSkins = profile.UnlockedBusSkins,
		BusUpgrades = profile.BusUpgrades,
		UnlockedAchievements = profile.UnlockedAchievements,
		LifetimeStats = profile.LifetimeStats,
		RedeemedCodes = profile.RedeemedCodes,
		LoginStreak = profile.LoginStreak,
		DailyQuests = profile.DailyQuests,
		FriendCount = profile.FriendCount,
		LowGraphicsMode = profile.LowGraphicsMode,
		GraphicsQuality = profile.GraphicsQuality,
		AmbientAudioMuted = profile.AmbientAudioMuted,
	})
end

function DataManager.SavePlayer(player: Player, releaseLock: boolean?): boolean
	local profile = sessionProfiles[player]
	if not profile or not playerStore then
		return true
	end
	if not profile.LoadedFromStore or not lockOwned[player] then
		warn("[DataManager] Bo qua SavePlayer cho " .. player.Name .. " vi chua giu SessionLock (bao ve du lieu cu).")
		return false
	end

	-- Tuần tự hóa & gom yêu cầu ghi DataStore theo từng người chơi (chống race giữa autosave, ProcessReceipt và PlayerRemoving)
	if savingInProgress[player] then
		pendingSaveFlags[player] = true
		if releaseLock == true then
			pendingReleaseFlags[player] = true
		end
		local waitLimit = os.clock() + (if releaseLock == true then 18.0 else 5.0)
		while savingInProgress[player] and os.clock() < waitLimit do
			task.wait(0.05)
		end
		return lastSaveSuccess[player] == true
	end

	savingInProgress[player] = true
	pendingSaveFlags[player] = nil
	pendingReleaseFlags[player] = nil
	lastSaveSuccess[player] = false
	activeSaves += 1

	local storeRef = playerStore :: GlobalDataStore
	local key = "Player_" .. tostring(player.UserId)
	local finalOk = false

	repeat
		local shouldRelease = (releaseLock == true) or (pendingReleaseFlags[player] == true)
		pendingSaveFlags[player] = nil
		pendingReleaseFlags[player] = nil
		local curProf = sessionProfiles[player]
		if not curProf then
			break
		end

		local payload: { [string]: unknown } = {
			SchemaVersion = DATA_SCHEMA_VERSION,
			LastSavedUtc = os.time(),
			SessionLock = if shouldRelease then nil else { jobId = CURRENT_JOB_ID, lockedAt = os.time() },
			GoldTickets = curProf.GoldTickets,
			BestDistanceKm = curProf.BestDistanceKm,
			BestVictoryTimeSec = curProf.BestVictoryTimeSec,
			SelectedClass = curProf.SelectedClass,
			UnlockedClasses = curProf.UnlockedClasses,
			SelectedBusSkin = curProf.SelectedBusSkin,
			UnlockedBusSkins = curProf.UnlockedBusSkins,
			BusUpgrades = curProf.BusUpgrades,
			UnlockedAchievements = curProf.UnlockedAchievements,
			LifetimeStats = curProf.LifetimeStats,
			RedeemedCodes = curProf.RedeemedCodes,
			LoginStreak = curProf.LoginStreak,
			LastLoginDay = curProf.LastLoginDay,
			DailyDayId = curProf.DailyDayId,
			DailyQuests = curProf.DailyQuests,
			DoubleTicketsOwned = curProf.DoubleTicketsOwned,
			UVHeadlightOwned = curProf.UVHeadlightOwned,
			LowGraphicsMode = curProf.LowGraphicsMode,
			GraphicsQuality = curProf.GraphicsQuality,
			AmbientAudioMuted = curProf.AmbientAudioMuted,
			ProcessedReceipts = curProf.ProcessedReceipts,
		}

		-- Dùng UpdateAsync hợp nhất an toàn quyền sở hữu & biên lai Robux để chống mất dữ liệu khi đổi server nhanh
		finalOk = false
		local lockStolen = false
		for _ = 1, 3 do
			local ok = pcall(function()
				storeRef:UpdateAsync(key, function(oldRaw: unknown): unknown
					lockStolen = false
					local nowSec = os.time()
					if type(oldRaw) ~= "table" then
						payload.SessionLock = if shouldRelease then nil else { jobId = CURRENT_JOB_ID, lockedAt = nowSec }
						return payload
					end
					local oldData = oldRaw :: { [string]: unknown }
					local oldLock = oldData.SessionLock
					if type(oldLock) == "table" then
						local lockTbl = oldLock :: { jobId: unknown, lockedAt: unknown }
						local lockJob = if type(lockTbl.jobId) == "string" then lockTbl.jobId else ""
						local lockedAt = if type(lockTbl.lockedAt) == "number" then lockTbl.lockedAt else 0
						if lockJob ~= "" and lockJob ~= CURRENT_JOB_ID and (nowSec - lockedAt) < SESSION_LOCK_TTL_SEC then
							lockStolen = true
							return nil
						end
					end

					payload.BestDistanceKm = math.max(tonumber(oldData.BestDistanceKm) or 0, curProf.BestDistanceKm)
					local oldBestTime = tonumber(oldData.BestVictoryTimeSec) or 0
					if oldBestTime > 0 and (curProf.BestVictoryTimeSec <= 0 or oldBestTime < curProf.BestVictoryTimeSec) then
						curProf.BestVictoryTimeSec = oldBestTime
					end
					payload.BestVictoryTimeSec = curProf.BestVictoryTimeSec
					if oldData.DoubleTicketsOwned == true then
						payload.DoubleTicketsOwned = true
						curProf.DoubleTicketsOwned = true
					end
					if oldData.UVHeadlightOwned == true then
						payload.UVHeadlightOwned = true
						curProf.UVHeadlightOwned = true
					end
					if type(oldData.UnlockedClasses) == "table" then
						for clsId, val in pairs(oldData.UnlockedClasses :: { [unknown]: unknown }) do
							if val == true then
								curProf.UnlockedClasses[tostring(clsId)] = true
							end
						end
					end
					if type(oldData.UnlockedBusSkins) == "table" then
						for skinId, val in pairs(oldData.UnlockedBusSkins :: { [unknown]: unknown }) do
							if val == true then
								curProf.UnlockedBusSkins[tostring(skinId)] = true
							end
						end
					end
					if type(oldData.BusUpgrades) == "table" then
						local oldUpgrades = oldData.BusUpgrades :: { [string]: unknown }
						for upgId, upgSpec in pairs(GameConfig.BUS_UPGRADES) do
							local oldLvl = tonumber(oldUpgrades[upgId]) or 0
							local curLvl = curProf.BusUpgrades[upgId] or 0
							curProf.BusUpgrades[upgId] = math.clamp(math.max(oldLvl, curLvl), 0, upgSpec.MaxLevel)
						end
					end
					if type(oldData.UnlockedAchievements) == "table" then
						for achId, val in pairs(oldData.UnlockedAchievements :: { [unknown]: unknown }) do
							if val == true then
								curProf.UnlockedAchievements[tostring(achId)] = true
							end
						end
					end
					if type(oldData.LifetimeStats) == "table" then
						for statKey, rawVal in pairs(oldData.LifetimeStats :: { [unknown]: unknown }) do
							local oldVal = tonumber(rawVal) or 0
							local keyStr = tostring(statKey)
							local curVal = curProf.LifetimeStats[keyStr] or 0
							curProf.LifetimeStats[keyStr] = math.max(math.floor(oldVal), math.floor(curVal))
						end
					end
					if type(oldData.RedeemedCodes) == "table" then
						for codeKey, val in pairs(oldData.RedeemedCodes :: { [unknown]: unknown }) do
							if val == true then
								curProf.RedeemedCodes[tostring(codeKey)] = true
							end
						end
					end
					if type(oldData.ProcessedReceipts) == "table" then
						for _, oldReceipt in ipairs(oldData.ProcessedReceipts :: { unknown }) do
							if type(oldReceipt) == "string" and not table.find(curProf.ProcessedReceipts, oldReceipt) then
								table.insert(curProf.ProcessedReceipts, oldReceipt)
							end
						end
						while #curProf.ProcessedReceipts > MAX_SAVED_RECEIPTS do
							table.remove(curProf.ProcessedReceipts, 1)
						end
					end

					payload.UnlockedClasses = curProf.UnlockedClasses
					payload.UnlockedBusSkins = curProf.UnlockedBusSkins
					payload.BusUpgrades = curProf.BusUpgrades
					payload.UnlockedAchievements = curProf.UnlockedAchievements
					payload.LifetimeStats = curProf.LifetimeStats
					payload.RedeemedCodes = curProf.RedeemedCodes
					payload.ProcessedReceipts = curProf.ProcessedReceipts
					payload.SessionLock = if shouldRelease then nil else { jobId = CURRENT_JOB_ID, lockedAt = nowSec }
					return payload
				end)
			end)
			if lockStolen then
				lockOwned[player] = false
				finalOk = false
				break
			end
			if ok then
				finalOk = true
				if shouldRelease then
					lockOwned[player] = false
					curProf.SessionLock = nil
				end
				break
			end
			task.wait(0.4)
		end
		lastSaveSuccess[player] = finalOk
		if shouldRelease or lockStolen then
			break
		end
	until not pendingSaveFlags[player] and not pendingReleaseFlags[player]

	activeSaves = math.max(0, activeSaves - 1)
	savingInProgress[player] = nil
	pendingSaveFlags[player] = nil
	pendingReleaseFlags[player] = nil
	if closingPlayers[player] then
		sessionProfiles[player] = nil
		lastSaveSuccess[player] = nil
		lockOwned[player] = nil
		loadingPlayers[player] = nil
		closingPlayers[player] = nil
	end
	return finalOk
end

function DataManager.HasProcessedReceipt(player: Player, purchaseId: string): boolean
	local profile = sessionProfiles[player]
	if not profile then
		return false
	end
	return table.find(profile.ProcessedReceipts, purchaseId) ~= nil
end

function DataManager.MarkReceiptProcessed(player: Player, purchaseId: string)
	local profile = sessionProfiles[player]
	if not profile then
		return
	end
	if not table.find(profile.ProcessedReceipts, purchaseId) then
		table.insert(profile.ProcessedReceipts, purchaseId)
		while #profile.ProcessedReceipts > MAX_SAVED_RECEIPTS do
			table.remove(profile.ProcessedReceipts, 1)
		end
	end
end

function DataManager.UnmarkReceiptProcessed(player: Player, purchaseId: string)
	local profile = sessionProfiles[player]
	if not profile then
		return
	end
	local idx = table.find(profile.ProcessedReceipts, purchaseId)
	if idx then
		table.remove(profile.ProcessedReceipts, idx)
	end
end

function DataManager.GetProfile(player: Player): PlayerProfile?
	return sessionProfiles[player]
end

function DataManager.SetFriendCount(player: Player, friendCount: number)
	local profile = sessionProfiles[player]
	if not profile then
		return
	end
	local clamped = math.max(0, math.floor(friendCount))
	if profile.FriendCount ~= clamped then
		profile.FriendCount = clamped
		DataManager.SyncMetaToClient(player)
	end
end

function DataManager.AddTickets(
	player: Player,
	baseAmount: number,
	ignoreMultiplier: boolean?,
	transactionType: string?,
	itemSku: string?,
	skipAnalytics: boolean?
): number
	local profile = sessionProfiles[player]
	if not profile or baseAmount <= 0 then
		return 0
	end
	local multiplier = if (not ignoreMultiplier) and profile.DoubleTicketsOwned then 2 else 1
	local friendBonus = 1.0
	local runModeBonus = 1.0
	if not ignoreMultiplier then
		runModeBonus = runTicketMultiplier
		if profile.FriendCount > 0 then
			friendBonus += math.min(
				GameConfig.FRIEND_BONUS.MaxBonus,
				profile.FriendCount * GameConfig.FRIEND_BONUS.BonusPerFriend
			)
		end
	end
	local added = math.max(1, math.floor(baseAmount * multiplier * friendBonus * runModeBonus + 0.5))
	profile.GoldTickets += added
	if not ignoreMultiplier then
		profile.EarnedTicketsThisRun += added
	end
	updateLeaderstats(player, profile)
	DataManager.SyncMetaToClient(player)
	if not skipAnalytics then
		AnalyticsManager.LogEconomyFlow(
			player,
			true,
			added,
			profile.GoldTickets,
			transactionType or "Gameplay",
			itemSku
		)
	end
	return added
end

function DataManager.SpendTickets(
	player: Player,
	cost: number,
	transactionType: string?,
	itemSku: string?,
	skipAnalytics: boolean?
): boolean
	local profile = sessionProfiles[player]
	if not profile or cost < 0 or profile.GoldTickets < cost then
		return false
	end
	profile.GoldTickets -= cost
	updateLeaderstats(player, profile)
	DataManager.SyncMetaToClient(player)
	if not skipAnalytics and cost > 0 then
		AnalyticsManager.LogEconomyFlow(
			player,
			false,
			cost,
			profile.GoldTickets,
			transactionType or "Shop",
			itemSku
		)
	end
	return true
end

function DataManager.UpdateBestDistance(player: Player, currentKm: number)
	local profile = sessionProfiles[player]
	if not profile then
		return
	end
	if currentKm > profile.BestDistanceKm then
		profile.BestDistanceKm = currentKm
		updateLeaderstats(player, profile)
		DataManager.SyncMetaToClient(player)
	end
end

function DataManager.UpdateBestVictoryTime(player: Player, elapsedSec: number): boolean
	local profile = sessionProfiles[player]
	if not profile or elapsedSec <= 1 then
		return false
	end
	local roundedSec = math.max(1, math.floor(elapsedSec + 0.5))
	if profile.BestVictoryTimeSec <= 0 or roundedSec < profile.BestVictoryTimeSec then
		profile.BestVictoryTimeSec = roundedSec
		DataManager.SyncMetaToClient(player)
		return true
	end
	return false
end

function DataManager.IncrementRunStat(player: Player, statKey: string, delta: number)
	if delta <= 0 then
		return
	end
	local profile = sessionProfiles[player]
	if not profile then
		return
	end
	local inc = math.floor(delta)
	if statKey == "RunMonsterHits" then
		profile.RunMonsterHits += inc
	elseif statKey == "RunWindowRepairs" then
		profile.RunWindowRepairs += inc
	elseif statKey == "RunRevives" then
		profile.RunRevives += inc
	end
end

function DataManager.ResetRunStateForAll()
	for _, player in ipairs(Players:GetPlayers()) do
		local prof = sessionProfiles[player]
		if prof then
			prof.ConsumedStarterThisRun = false
			prof.EarnedTicketsThisRun = 0
			prof.RunMonsterHits = 0
			prof.RunWindowRepairs = 0
			prof.RunRevives = 0
		end
	end
end

function DataManager.CleanupPlayer(player: Player)
	closingPlayers[player] = true
	DataManager.SavePlayer(player, true)
	if not savingInProgress[player] then
		sessionProfiles[player] = nil
		savingInProgress[player] = nil
		pendingSaveFlags[player] = nil
		pendingReleaseFlags[player] = nil
		lastSaveSuccess[player] = nil
		lockOwned[player] = nil
		loadingPlayers[player] = nil
		closingPlayers[player] = nil
	end
end

function DataManager.Init()
	task.spawn(function()
		while true do
			task.wait(120)
			for _, player in ipairs(Players:GetPlayers()) do
				task.spawn(DataManager.SavePlayer, player, false)
			end
		end
	end)

	game:BindToClose(function()
		local targets: { Player } = {}
		local seenIds: { [number]: boolean } = {}
		for _, player in ipairs(Players:GetPlayers()) do
			seenIds[player.UserId] = true
			table.insert(targets, player)
		end
		for player in pairs(sessionProfiles) do
			if not seenIds[player.UserId] then
				seenIds[player.UserId] = true
				table.insert(targets, player)
			end
		end
		local remaining = #targets
		for _, player in ipairs(targets) do
			task.spawn(function()
				DataManager.SavePlayer(player, true)
				remaining -= 1
			end)
		end
		local deadline = os.clock() + (if RunService:IsStudio() then 1.5 else 10.0)
		while (remaining > 0 or activeSaves > 0) and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return DataManager
