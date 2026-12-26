--!strict
-- Xử lý mua Gamepass & Developer Products an toàn:
-- 1. Chống exploit đổi Class liên tục để farm vật phẩm miễn phí giữa đường!
-- 2. Lưu biên lai ProcessReceipt idempotent + lưu DataStore tức thì trước khi trả về PurchaseGranted.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))

local DataManager = require(script.Parent:WaitForChild("DataManager"))
local BusController = require(script.Parent:WaitForChild("BusController"))
local DownedReviveManager = require(script.Parent:WaitForChild("DownedReviveManager"))

local MonetizationService = {}

local onRewardCallbacks: { [string]: (Player) -> () } = {}
local lastClassClick: { [Player]: number } = {}
local lastSkinClick: { [Player]: number } = {}
local lastUpgradeClick: { [Player]: number } = {}
local lastGiftcodeAttempt: { [Player]: number } = {}
local lastShopClick: { [Player]: number } = {}

local function isWithinBusDistance(player: Player, maxStuds: number): boolean
	local snap = BusController.GetSnapshot()
	if not snap then
		return true
	end
	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not root then
		return false
	end
	local busPos = snap.BusPosition :: Vector3?
	if not busPos then
		return true
	end
	return (root.Position - busPos).Magnitude <= maxStuds
end

function MonetizationService.RegisterRewardCallback(actionName: string, callback: (Player) -> ())
	onRewardCallbacks[actionName] = callback
end

function MonetizationService.ApplyGamepassPerks(player: Player)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return
	end

	for passKey, passInfo in pairs(MonetizationConfig.GAMEPASSES) do
		if player.Parent ~= Players then
			return
		end
		if passInfo.Id > 0 then
			local owns = false
			for attempt = 1, 3 do
				local ok, res = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passInfo.Id)
				end)
				if ok then
					owns = res == true
					break
				end
				if attempt < 3 then
					task.wait(0.5 * attempt)
				end
			end
			if owns and player.Parent == Players then
				MonetizationService.GrantPassBenefit(player, passKey, true)
			end
		end
	end
end

function MonetizationService.GrantPassBenefit(player: Player, passKey: string, silent: boolean?)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return
	end

	if passKey == "VIP_MechanicClass" then
		profile.UnlockedClasses["Mechanic"] = true
	elseif passKey == "UVHeadlightPass" then
		profile.UVHeadlightOwned = true
	elseif passKey == "DoubleTicketsPass" then
		profile.DoubleTicketsOwned = true
	end

	DataManager.SyncMetaToClient(player)
	if not silent then
		local passInfo = MonetizationConfig.GAMEPASSES[passKey]
		local label = if passInfo then passInfo.DisplayName else passKey
		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			"Đã kích hoạt quyền lợi vĩnh viễn: " .. label,
			Color3.fromRGB(95, 235, 130)
		)
	end
end

function MonetizationService.ExecuteProductReward(player: Player, rewardAction: string)
	if rewardAction == "Grant250Tickets" then
		DataManager.AddTickets(player, 250, true, "IAP", "Product_TicketPack250")
	elseif onRewardCallbacks[rewardAction] then
		onRewardCallbacks[rewardAction](player)
	end

	local friendlyLabel = rewardAction
	for _, prodInfo in pairs(MonetizationConfig.PRODUCTS) do
		if prodInfo.RewardAction == rewardAction then
			friendlyLabel = prodInfo.DisplayName
			break
		end
	end
	RemotesInit.GetEvent("GameBannerAlert"):FireClient(
		player,
		"Thanh toán thành công: " .. friendlyLabel,
		Color3.fromRGB(255, 215, 75)
	)
end

function MonetizationService.ApplyStarterClassToPlayer(player: Player, grantStarterItems: boolean)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return
	end

	local classData = GameConfig.CLASSES[profile.SelectedClass] or GameConfig.CLASSES.Driver
	if grantStarterItems and not profile.ConsumedStarterThisRun then
		profile.CarriedItems = {}
		for _, itemId in ipairs(classData.StarterItems) do
			table.insert(profile.CarriedItems, itemId)
		end
	end

	local character = player.Character
	if character and player:GetAttribute("IsDowned") ~= true then
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.WalkSpeed = 16 + classData.WalkSpeedBonus
		end
	end

	RemotesInit.GetEvent("PlayerInventoryUpdate"):FireClient(player, profile.CarriedItems, profile.SelectedClass)
end

function MonetizationService.Init()
	local purchaseRemote = RemotesInit.GetEvent("ShopPurchaseRequest")
	local selectClassRemote = RemotesInit.GetEvent("SelectClassRequest")
	local selectSkinRemote = RemotesInit.GetEvent("SelectBusSkinRequest")
	local upgradeBusRemote = RemotesInit.GetEvent("UpgradeBusStatRequest")
	local redeemCodeRemote = RemotesInit.GetEvent("RedeemGiftcodeRequest")

	Players.PlayerRemoving:Connect(function(plr: Player)
		lastClassClick[plr] = nil
		lastSkinClick[plr] = nil
		lastUpgradeClick[plr] = nil
		lastGiftcodeAttempt[plr] = nil
		lastShopClick[plr] = nil
	end)

	selectClassRemote.OnServerEvent:Connect(function(player: Player, classId: unknown)
		if typeof(classId) ~= "string" or not DataManager.IsReady(player) then
			return
		end
		local now = os.clock()
		if lastClassClick[player] and (now - lastClassClick[player]) < 0.4 then
			return
		end
		lastClassClick[player] = now

		if player:GetAttribute("IsDowned") == true then
			return
		end
		if not isWithinBusDistance(player, 45) then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Hãy lại gần Xe Khách để đổi Class!",
				Color3.fromRGB(255, 185, 75)
			)
			return
		end

		local classInfo = GameConfig.CLASSES[classId]
		local profile = DataManager.GetProfile(player)
		if not classInfo or not profile then
			return
		end

		if not profile.UnlockedClasses[classId] then
			if DataManager.SpendTickets(player, classInfo.CostTickets, "Shop", "Class_" .. classId) then
				profile.UnlockedClasses[classId] = true
				DataManager.SavePlayer(player)
			else
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					"Chưa đủ Vé Vàng! Cần " .. tostring(classInfo.CostTickets) .. " Vé.",
					Color3.fromRGB(255, 95, 85)
				)
				return
			end
		end

		profile.SelectedClass = classId
		DataManager.SyncMetaToClient(player)
		local snap = BusController.GetSnapshot()
		local currentKm = if snap then snap.DistanceKm else 0
		local inSafeDepot = currentKm <= GameConfig.SAFE_CLASS_SWITCH_KM

		if inSafeDepot and not profile.ConsumedStarterThisRun then
			MonetizationService.ApplyStarterClassToPlayer(player, true)
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Đã trang bị Class: " .. classInfo.DisplayName,
				Color3.fromRGB(110, 220, 255)
			)
		else
			-- Đã rời bến hoặc đã tiêu đồ đầu trận -> Đổi nội tại Class nhưng KHÔNG cấp lại vật phẩm miễn phí!
			MonetizationService.ApplyStarterClassToPlayer(player, false)
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Đã đổi nội tại sang " .. classInfo.DisplayName .. " (Vật phẩm khởi đầu mới sẽ cấp ở chuyến kế tiếp).",
				Color3.fromRGB(110, 220, 255)
			)
		end
	end)

	-- Mở khóa & Chọn Sơn Xe Khách bằng Vé Vàng (xác thực hoàn toàn trên Server)
	selectSkinRemote.OnServerEvent:Connect(function(player: Player, skinId: unknown)
		if typeof(skinId) ~= "string" or not DataManager.IsReady(player) then
			return
		end
		local now = os.clock()
		if lastSkinClick[player] and (now - lastSkinClick[player]) < 0.35 then
			return
		end
		lastSkinClick[player] = now

		if player:GetAttribute("IsDowned") == true or not isWithinBusDistance(player, 60) then
			return
		end

		local skinSpec = GameConfig.BUS_SKINS[skinId]
		local profile = DataManager.GetProfile(player)
		if not skinSpec or not profile then
			return
		end

		local justUnlocked = false
		if not profile.UnlockedBusSkins[skinId] then
			if skinSpec.RequiredAchievement ~= nil then
				if profile.UnlockedAchievements[skinSpec.RequiredAchievement] == true then
					profile.UnlockedBusSkins[skinId] = true
					justUnlocked = true
				else
					local achSpec = GameConfig.ACHIEVEMENTS[skinSpec.RequiredAchievement]
					local reqTitle = if achSpec then achSpec.Title else skinSpec.RequiredAchievement
					RemotesInit.GetEvent("GameBannerAlert"):FireClient(
						player,
						string.format(
							"Skin danh dự %s không bán bằng Vé! Hãy hoàn thành Thành Tựu: %s để mở khóa!",
							skinSpec.DisplayName,
							reqTitle
						),
						Color3.fromRGB(255, 115, 125)
					)
					return
				end
			elseif DataManager.SpendTickets(player, skinSpec.CostTickets, "Shop", "Skin_" .. skinId) then
				profile.UnlockedBusSkins[skinId] = true
				justUnlocked = true
			else
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					string.format(
						"Chưa đủ Vé Vàng! Cần %d Vé để mở khóa %s.",
						skinSpec.CostTickets,
						skinSpec.DisplayName
					),
					Color3.fromRGB(255, 95, 85)
				)
				return
			end
		end

		profile.SelectedBusSkin = skinId
		DataManager.SavePlayer(player)
		DataManager.SyncMetaToClient(player)
		BusController.ApplyDriverSkinIfInSafeZone(player)

		local actionMsg = if justUnlocked
			then string.format("Đã mở khóa & chọn sơn xe: %s! (Ngồi ghế lái tại Bến để sơn xe)", skinSpec.DisplayName)
			else string.format("Đã chọn sơn xe: %s! (Áp dụng khi cầm lái tại Bến <= 1.5 KM)", skinSpec.DisplayName)
		RemotesInit.GetEvent("GameBannerAlert"):FireClient(player, actionMsg, Color3.fromRGB(255, 220, 105))
	end)

	-- Garage Nâng Cấp Xe Khách vĩnh viễn bằng Vé Vàng (Cấp 0 -> 5, 100% Server-Authoritative)
	upgradeBusRemote.OnServerEvent:Connect(function(player: Player, upgradeId: unknown)
		if typeof(upgradeId) ~= "string" or not DataManager.IsReady(player) then
			return
		end
		local now = os.clock()
		if lastUpgradeClick[player] and (now - lastUpgradeClick[player]) < 0.4 then
			return
		end
		lastUpgradeClick[player] = now

		if player:GetAttribute("IsDowned") == true or not isWithinBusDistance(player, 60) then
			return
		end

		local spec = GameConfig.BUS_UPGRADES[upgradeId]
		local profile = DataManager.GetProfile(player)
		if not spec or not profile then
			return
		end

		local currentLevel = profile.BusUpgrades[upgradeId] or 0
		if currentLevel >= spec.MaxLevel then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				spec.DisplayName .. " đã đạt cấp tối đa (" .. tostring(spec.MaxLevel) .. "/" .. tostring(spec.MaxLevel) .. ")!",
				Color3.fromRGB(115, 235, 255)
			)
			return
		end

		local nextLevel = currentLevel + 1
		local cost = spec.Costs[nextLevel] or 100
		if not DataManager.SpendTickets(player, cost, "Shop", "Garage_" .. upgradeId .. "_Lv" .. tostring(nextLevel)) then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				string.format("Chưa đủ Vé Vàng! Cần %d Vé để nâng %s lên Cấp %d.", cost, spec.DisplayName, nextLevel),
				Color3.fromRGB(255, 95, 85)
			)
			return
		end

		profile.BusUpgrades[upgradeId] = nextLevel
		DataManager.SavePlayer(player)
		DataManager.SyncMetaToClient(player)
		BusController.ApplyDriverUpgradesIfInSafeZone(player)

		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			string.format(
				"GARAGE: Đã nâng %s lên Cấp %d/%d (+%d%s)!",
				spec.DisplayName,
				nextLevel,
				spec.MaxLevel,
				nextLevel * spec.BonusPerLevel,
				spec.UnitLabel
			),
			Color3.fromRGB(100, 245, 150)
		)
	end)

	-- Nhập Giftcode Cộng Đồng (xác thực 100% trên Server, lưu RedeemedCodes vào DataStore)
	redeemCodeRemote.OnServerEvent:Connect(function(player: Player, rawCode: unknown)
		if typeof(rawCode) ~= "string" or not DataManager.IsReady(player) then
			return
		end
		local now = os.clock()
		if lastGiftcodeAttempt[player] and (now - lastGiftcodeAttempt[player]) < 1.0 then
			return
		end
		lastGiftcodeAttempt[player] = now

		if player:GetAttribute("IsDowned") == true or not isWithinBusDistance(player, 60) then
			return
		end

		local profile = DataManager.GetProfile(player)
		if not profile then
			return
		end

		local trimmed = string.match(rawCode, "^%s*(.-)%s*$") or ""
		local normalized = string.upper(trimmed)
		if #normalized == 0 or #normalized > 32 then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Vui lòng nhập mã Giftcode hợp lệ!",
				Color3.fromRGB(255, 165, 80)
			)
			return
		end

		local codeSpec = GameConfig.GIFTCODES[normalized]
		if not codeSpec then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Mã Giftcode '" .. normalized .. "' không tồn tại hoặc đã hết hạn!",
				Color3.fromRGB(255, 95, 85)
			)
			return
		end

		if profile.RedeemedCodes[normalized] == true then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Bạn đã nhận quà từ mã '" .. normalized .. "' trước đó rồi!",
				Color3.fromRGB(255, 195, 85)
			)
			return
		end

		profile.RedeemedCodes[normalized] = true
		DataManager.AddTickets(player, codeSpec.RewardTickets, true, "Onboarding", "Giftcode_" .. normalized)
		DataManager.SavePlayer(player)
		DataManager.SyncMetaToClient(player)

		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			string.format("Nhập mã %s thành công! Nhận ngay +%d Vé Vàng!", normalized, codeSpec.RewardTickets),
			Color3.fromRGB(95, 245, 145)
		)
	end)

	purchaseRemote.OnServerEvent:Connect(function(player: Player, category: unknown, itemKey: unknown)
		if typeof(category) ~= "string" or typeof(itemKey) ~= "string" or not DataManager.IsReady(player) then
			return
		end
		local now = os.clock()
		if lastShopClick[player] and (now - lastShopClick[player]) < 0.6 then
			return
		end
		lastShopClick[player] = now

		local isTeamReviveProduct = (category == "Product" and itemKey == "ReviveSelfOrTeam")
		if not isTeamReviveProduct then
			if player:GetAttribute("IsDowned") == true or not isWithinBusDistance(player, 60) then
				return
			end
		end

		local prof = DataManager.GetProfile(player)
		if not prof then
			return
		end
		local allowFreeStudioTest = MonetizationConfig.DEV_FREE_TEST_IN_STUDIO and RunService:IsStudio()

		if category == "Gamepass" then
			local passInfo = MonetizationConfig.GAMEPASSES[itemKey]
			if not passInfo then
				return
			end
			if (itemKey == "VIP_MechanicClass" and prof.UnlockedClasses["Mechanic"])
				or (itemKey == "UVHeadlightPass" and prof.UVHeadlightOwned)
				or (itemKey == "DoubleTicketsPass" and prof.DoubleTicketsOwned)
			then
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					"Bạn đã sở hữu gói trang bị vĩnh viễn này rồi!",
					Color3.fromRGB(115, 225, 255)
				)
				return
			end
			if allowFreeStudioTest then
				MonetizationService.GrantPassBenefit(player, itemKey)
			elseif passInfo.Id > 0 then
				local okPrompt, promptErr = pcall(function()
					MarketplaceService:PromptGamePassPurchase(player, passInfo.Id)
				end)
				if not okPrompt then
					warn("[MonetizationService] PromptGamePassPurchase failed:", promptErr)
				end
			else
				warn("[MonetizationService] Gamepass chua cau hinh ID that: " .. itemKey)
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					"Gói Gamepass này chưa được mở bán chính thức!",
					Color3.fromRGB(255, 165, 80)
				)
			end
		elseif category == "Product" then
			local prodInfo = MonetizationConfig.PRODUCTS[itemKey]
			if not prodInfo then
				return
			end
			-- Chặn mua nhầm gói tiêu hao khi xe đã đầy hoặc cả đội đang đầy máu!
			local snap = BusController.GetSnapshot()
			if itemKey == "EmergencySupplyDrop" and snap then
				local maxFuel = tonumber(snap.MaxFuel) or GameConfig.BUS.MaxFuel
				local maxBattery = tonumber(snap.MaxBattery) or GameConfig.BUS.MaxBattery
				local curFuel = tonumber(snap.Fuel) or 0
				local curBattery = tonumber(snap.Battery) or 0
				if snap.GameEnded == true or (curFuel >= (maxFuel - 1) and curBattery >= (maxBattery - 1)) then
					RemotesInit.GetEvent("GameBannerAlert"):FireClient(
						player,
						"Xe đang đầy Xăng & Ắc-Quy tối đa (hoặc đang nghỉ chuyển chuyến), chưa cần tiếp tế!",
						Color3.fromRGB(255, 210, 95)
					)
					return
				end
			elseif itemKey == "ReviveSelfOrTeam" then
				if (snap and snap.GameEnded == true) or not DownedReviveManager.NeedsTeamReviveOrHeal() then
					RemotesInit.GetEvent("GameBannerAlert"):FireClient(
						player,
						"Toàn đội đang khỏe mạnh, chưa cần dùng gói Hồi Sinh!",
						Color3.fromRGB(255, 210, 95)
					)
					return
				end
			end

			if allowFreeStudioTest then
				MonetizationService.ExecuteProductReward(player, prodInfo.RewardAction)
			elseif prodInfo.Id > 0 then
				local okPrompt, promptErr = pcall(function()
					MarketplaceService:PromptProductPurchase(player, prodInfo.Id)
				end)
				if not okPrompt then
					warn("[MonetizationService] PromptProductPurchase failed:", promptErr)
				end
			else
				warn("[MonetizationService] Developer Product chua cau hinh ID that: " .. itemKey)
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					"Gói tiếp tế này chưa được mở bán chính thức!",
					Color3.fromRGB(255, 165, 80)
				)
			end
		end
	end)

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, gamePassId, wasPurchased)
		if not wasPurchased then
			return
		end
		for passKey, passInfo in pairs(MonetizationConfig.GAMEPASSES) do
			if passInfo.Id > 0 and passInfo.Id == gamePassId then
				MonetizationService.GrantPassBenefit(player, passKey)
				DataManager.SavePlayer(player)
			end
		end
	end)

	local receiptBusy: { [number]: boolean } = {}
	MarketplaceService.ProcessReceipt = function(receiptInfo)
		local buyerId = receiptInfo.PlayerId
		if receiptBusy[buyerId] then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		receiptBusy[buyerId] = true

		local okCall, res = pcall(function(): Enum.ProductPurchaseDecision
			local buyer = Players:GetPlayerByUserId(buyerId)
			if not buyer then
				return Enum.ProductPurchaseDecision.NotProcessedYet
			end
			local waited = 0.0
			while buyer.Parent == Players and DataManager.IsLoading(buyer) and waited < 10.0 do
				task.wait(0.25)
				waited += 0.25
			end
			local buyerProfile = DataManager.GetProfile(buyer)
			if buyer.Parent ~= Players or not buyerProfile or not buyerProfile.LoadedFromStore or not DataManager.IsReady(buyer) then
				return Enum.ProductPurchaseDecision.NotProcessedYet
			end

			local purchaseId = tostring(receiptInfo.PurchaseId)
			if DataManager.HasProcessedReceipt(buyer, purchaseId) then
				return Enum.ProductPurchaseDecision.PurchaseGranted
			end

			local matchedReward: string? = nil
			for _, prodInfo in pairs(MonetizationConfig.PRODUCTS) do
				if prodInfo.Id > 0 and prodInfo.Id == receiptInfo.ProductId then
					matchedReward = prodInfo.RewardAction
					break
				end
			end

			if not matchedReward then
				return Enum.ProductPurchaseDecision.NotProcessedYet
			end

			local rewardAction = matchedReward
			local execOk, execErr = pcall(function()
				MonetizationService.ExecuteProductReward(buyer, rewardAction)
			end)
			if not execOk then
				warn("[MonetizationService] Loi trao qua ProcessReceipt (" .. rewardAction .. "): " .. tostring(execErr))
				return Enum.ProductPurchaseDecision.NotProcessedYet
			end

			DataManager.MarkReceiptProcessed(buyer, purchaseId)
			local savedOk = DataManager.SavePlayer(buyer)
			if not savedOk then
				warn("[MonetizationService] Luu DataStore that bai sau ProcessReceipt cho " .. buyer.Name)
				if rewardAction == "Grant250Tickets" then
					local rolledBack = DataManager.SpendTickets(buyer, 250, nil, nil, true)
					if rolledBack then
						DataManager.UnmarkReceiptProcessed(buyer, purchaseId)
						return Enum.ProductPurchaseDecision.NotProcessedYet
					end
					-- Nếu người chơi đã kịp tiêu vé trong lúc chờ SavePlayer thì giữ PurchaseGranted để chống dupe vô hạn
					warn("[MonetizationService] Khong the rollback 250 ve (da tieu) — giu PurchaseGranted cho " .. buyer.Name)
				end
			end
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end)

		receiptBusy[buyerId] = nil
		if not okCall or typeof(res) ~= "EnumItem" then
			warn("[MonetizationService] Loi ngoai le ProcessReceipt: " .. tostring(res))
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		return res :: Enum.ProductPurchaseDecision
	end
end

return MonetizationService
