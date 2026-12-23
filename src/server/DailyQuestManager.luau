--!strict
-- Quản lý Chuỗi Đăng Nhập 7 Ngày, Nhiệm Vụ Ngày (24h UTC) và Huy Hiệu Roblox (BadgeService)

local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))

local ServerFolder = script.Parent :: Instance
local DataManager = require(ServerFolder:WaitForChild("DataManager"))

local DailyQuestManager = {}

local awardedBadgesSession: { [Player]: { [string]: boolean } } = {}
local playerCleanupBound = false

local function getCurrentUtcDay(): number
	return math.floor(os.time() / 86400)
end

local function ensureDailyQuestsFresh(profile: DataManager.PlayerProfile, today: number): boolean
	local changed = false
	if profile.DailyDayId ~= today then
		profile.DailyDayId = today
		profile.DailyQuests = {}
		changed = true
	end
	for _, questId in ipairs(GameConfig.DAILY_QUEST_ORDER) do
		if not profile.DailyQuests[questId] then
			profile.DailyQuests[questId] = {
				Progress = 0,
				Claimed = false,
			}
			changed = true
		end
	end
	return changed
end

function DailyQuestManager.Init()
	if not playerCleanupBound then
		playerCleanupBound = true
		Players.PlayerRemoving:Connect(function(plr: Player)
			awardedBadgesSession[plr] = nil
		end)
	end
end

function DailyQuestManager.ProcessPlayerLogin(player: Player)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return
	end

	local today = getCurrentUtcDay()
	local changed = ensureDailyQuestsFresh(profile, today)

	local rewardedToday = false
	local streakReward = 0
	if profile.LastLoginDay ~= today then
		if profile.LastLoginDay == (today - 1) then
			profile.LoginStreak = (profile.LoginStreak % #GameConfig.DAILY_LOGIN_REWARDS) + 1
		else
			profile.LoginStreak = 1
		end
		profile.LastLoginDay = today
		changed = true
		rewardedToday = true

		local dayIdx = math.clamp(profile.LoginStreak, 1, #GameConfig.DAILY_LOGIN_REWARDS)
		streakReward = GameConfig.DAILY_LOGIN_REWARDS[dayIdx] or 25
		DataManager.AddTickets(
			player,
			streakReward,
			true,
			"Onboarding",
			"DailyLogin_Day" .. tostring(dayIdx)
		)
	end

	if changed then
		DataManager.SyncMetaToClient(player)
		DataManager.SavePlayer(player)
	end

	if rewardedToday and streakReward > 0 then
		local streakDay = profile.LoginStreak
		task.delay(3.2, function()
			if player.Parent == Players then
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					if streakDay <= 1
						then string.format("Chào bạn lên chuyến đêm. Tặng %d vé làm quen.", streakReward)
						else string.format("Bạn trở lại ngày thứ %d liền. Tặng %d vé.", streakDay, streakReward),
					Color3.fromRGB(255, 220, 85)
				)
			end
		end)
	end
end

local function evaluateQuestCompletion(player: Player, profile: DataManager.PlayerProfile, questId: string)
	local spec = GameConfig.DAILY_QUESTS[questId]
	local qState = profile.DailyQuests[questId]
	if not spec or not qState or qState.Claimed then
		return
	end
	if qState.Progress >= spec.Target then
		qState.Progress = spec.Target
		qState.Claimed = true
		DataManager.AddTickets(player, spec.RewardTickets, true, "Gameplay", "DailyQuest_" .. questId)
		DataManager.SyncMetaToClient(player)
		DataManager.SavePlayer(player)
		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			string.format(
				"Xong việc hôm nay: %s. Được %d vé.",
				spec.Title,
				spec.RewardTickets
			),
			Color3.fromRGB(100, 245, 150)
		)
	else
		DataManager.SyncMetaToClient(player)
	end
end

function DailyQuestManager.AddQuestProgress(player: Player, questId: string, delta: number)
	if delta <= 0 or player.Parent ~= Players then
		return
	end
	local profile = DataManager.GetProfile(player)
	if not profile then
		return
	end
	local spec = GameConfig.DAILY_QUESTS[questId]
	if not spec then
		return
	end
	ensureDailyQuestsFresh(profile, getCurrentUtcDay())
	local qState = profile.DailyQuests[questId]
	if not qState or qState.Claimed then
		return
	end
	qState.Progress = math.min(spec.Target, qState.Progress + math.floor(delta))
	evaluateQuestCompletion(player, profile, questId)
end

function DailyQuestManager.SetQuestProgressForAll(questId: string, absoluteValue: number)
	local spec = GameConfig.DAILY_QUESTS[questId]
	if not spec or absoluteValue <= 0 then
		return
	end
	local today = getCurrentUtcDay()
	local flooredVal = math.floor(absoluteValue)
	for _, plr in ipairs(Players:GetPlayers()) do
		local profile = DataManager.GetProfile(plr)
		if profile then
			ensureDailyQuestsFresh(profile, today)
			local qState = profile.DailyQuests[questId]
			if qState and not qState.Claimed and flooredVal > qState.Progress then
				qState.Progress = math.min(spec.Target, flooredVal)
				evaluateQuestCompletion(plr, profile, questId)
			end
		end
	end
end

function DailyQuestManager.AwardBadge(player: Player, badgeKey: string)
	if player.Parent ~= Players then
		return
	end
	local spec = GameConfig.BADGES[badgeKey]
	if not spec then
		return
	end
	local sessionSet = awardedBadgesSession[player]
	if not sessionSet then
		sessionSet = {}
		awardedBadgesSession[player] = sessionSet
	end
	if sessionSet[badgeKey] then
		return
	end
	sessionSet[badgeKey] = true

	if spec.Id <= 0 or RunService:IsStudio() then
		return
	end

	task.spawn(function()
		local okHas, alreadyHas = pcall(function()
			return BadgeService:UserHasBadgeAsync(player.UserId, spec.Id)
		end)
		if okHas and alreadyHas then
			return
		end
		local okAward = pcall(function()
			BadgeService:AwardBadge(player.UserId, spec.Id)
		end)
		if okAward and player.Parent == Players then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Huy hiệu mới: " .. spec.DisplayName .. ".",
				Color3.fromRGB(255, 225, 95)
			)
		end
	end)
end

function DailyQuestManager.AwardBadgeForAll(badgeKey: string)
	for _, plr in ipairs(Players:GetPlayers()) do
		DailyQuestManager.AwardBadge(plr, badgeKey)
	end
end

function DailyQuestManager.UnlockAchievement(player: Player, achievementId: string)
	if player.Parent ~= Players then
		return
	end
	local spec = GameConfig.ACHIEVEMENTS[achievementId]
	local profile = DataManager.GetProfile(player)
	if not spec or not profile then
		return
	end
	if profile.UnlockedAchievements[achievementId] == true then
		return
	end
	profile.UnlockedAchievements[achievementId] = true
	local unlockedSkinNames: { string } = {}
	for skinId, skinSpec in pairs(GameConfig.BUS_SKINS) do
		if skinSpec.RequiredAchievement == achievementId then
			profile.UnlockedBusSkins[skinId] = true
			table.insert(unlockedSkinNames, skinSpec.DisplayName)
		end
	end
	DataManager.AddTickets(player, spec.RewardTickets, true, "Gameplay", "Achievement_" .. achievementId)
	DataManager.SyncMetaToClient(player)
	DataManager.SavePlayer(player)
	local skinSuffix = if #unlockedSkinNames > 0
		then (" và xe " .. table.concat(unlockedSkinNames, ", "))
		else ""
	RemotesInit.GetEvent("GameBannerAlert"):FireClient(
		player,
		string.format("%s. Được %d vé%s.", spec.Title, spec.RewardTickets, skinSuffix),
		Color3.fromRGB(255, 222, 85)
	)
end

function DailyQuestManager.UnlockAchievementForAll(achievementId: string)
	for _, plr in ipairs(Players:GetPlayers()) do
		DailyQuestManager.UnlockAchievement(plr, achievementId)
	end
end

function DailyQuestManager.IncrementAchievementStat(player: Player, statKey: string, delta: number)
	if delta <= 0 or player.Parent ~= Players then
		return
	end
	local profile = DataManager.GetProfile(player)
	if not profile then
		return
	end
	local nextVal = (profile.LifetimeStats[statKey] or 0) + math.floor(delta)
	profile.LifetimeStats[statKey] = nextVal

	local unlockedAny = false
	for _, achId in ipairs(GameConfig.ACHIEVEMENT_ORDER) do
		local spec = GameConfig.ACHIEVEMENTS[achId]
		if
			spec
			and spec.StatKey == statKey
			and spec.Target ~= nil
			and nextVal >= spec.Target
			and profile.UnlockedAchievements[achId] ~= true
		then
			DailyQuestManager.UnlockAchievement(player, achId)
			unlockedAny = true
		end
	end

	if not unlockedAny then
		DataManager.SyncMetaToClient(player)
	end
end

return DailyQuestManager
