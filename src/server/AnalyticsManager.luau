--!strict
-- Theo dõi Phễu Tân Thủ 4 bước & Dòng chảy tiền tệ Vé Vàng qua Roblox AnalyticsService
-- Bọc 100% trong pcall và tự động bỏ qua êm ái khi chạy thử trong Roblox Studio.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local analyticsService: AnalyticsService? = nil
do
	local ok, svc = pcall(function()
		return game:GetService("AnalyticsService")
	end)
	if ok and svc then
		analyticsService = svc :: AnalyticsService
	end
end

local AnalyticsManager = {}

local CURRENCY_NAME = "GoldTickets"

-- Chống gửi lặp bước phễu trong cùng phiên & dọn sạch khi người chơi rời phòng
local highestOnboardingStep: { [Player]: number } = {}
Players.PlayerRemoving:Connect(function(plr: Player)
	highestOnboardingStep[plr] = nil
end)

function AnalyticsManager.LogOnboardingStep(player: Player, step: number, stepName: string)
	if player.Parent ~= Players or step < 1 then
		return
	end
	local prevStep = highestOnboardingStep[player] or 0
	if prevStep >= step then
		return
	end
	highestOnboardingStep[player] = step

	if RunService:IsStudio() or not analyticsService then
		return
	end

	local svc = analyticsService :: AnalyticsService
	pcall(function()
		svc:LogOnboardingFunnelStepEvent(player, step, stepName)
	end)
end

function AnalyticsManager.LogOnboardingStepForAll(step: number, stepName: string)
	for _, plr in ipairs(Players:GetPlayers()) do
		AnalyticsManager.LogOnboardingStep(plr, step, stepName)
	end
end

function AnalyticsManager.LogEconomyFlow(
	player: Player,
	isSource: boolean,
	amount: number,
	endingBalance: number,
	transactionType: string?,
	itemSku: string?
)
	if amount <= 0 or player.Parent ~= Players then
		return
	end
	if RunService:IsStudio() or not analyticsService then
		return
	end

	local svc = analyticsService :: AnalyticsService
	local txType = transactionType or (if isSource then "Gameplay" else "Shop")
	pcall(function()
		local flowEnum = if isSource
			then Enum.AnalyticsEconomyFlowType.Source
			else Enum.AnalyticsEconomyFlowType.Sink
		svc:LogEconomyEvent(
			player,
			flowEnum,
			CURRENCY_NAME,
			math.floor(amount),
			math.max(0, math.floor(endingBalance)),
			txType,
			itemSku
		)
	end)
end

return AnalyticsManager
