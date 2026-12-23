--!strict
-- Cấu hình Gamepass & Developer Products cho Game 1: Chuyến Xe Đêm Xuyên Sương
-- Hướng dẫn: Sau khi tạo Passes & Developer Products trên create.roblox.com,
-- dán ID thật vào bên dưới và đổi DEV_FREE_TEST_IN_STUDIO = false.

local MonetizationConfig = {}

MonetizationConfig.DEV_FREE_TEST_IN_STUDIO = true

MonetizationConfig.GAMEPASSES = {
	VIP_MechanicClass = {
		Id = 0,
		DisplayName = "Mở nghề thợ máy",
		PriceRobux = 149,
		Description = "Mở nghề thợ máy mãi mãi, hàn cửa khỏe hơn một nửa.",
	},
	UVHeadlightPass = {
		Id = 0,
		DisplayName = "Đèn pha tốt, túi rộng",
		PriceRobux = 99,
		Description = "Bật đèn pha đỡ tốn điện một phần tư, mang được 5 món.",
	},
	DoubleTicketsPass = {
		Id = 0,
		DisplayName = "Vé gấp đôi",
		PriceRobux = 199,
		Description = "Mọi khoản vé trong chuyến đều gấp đôi.",
	},
}

MonetizationConfig.PRODUCTS = {
	ReviveSelfOrTeam = {
		Id = 0,
		DisplayName = "Đỡ cả đội dậy",
		Description = "Ai đang gục đều tỉnh lại ngay trên xe.",
		PriceRobux = 39,
		RewardAction = "ReviveAll",
	},
	EmergencySupplyDrop = {
		Id = 0,
		DisplayName = "Xe tiếp tế",
		Description = "Đổ đầy xăng và sạc đầy ắc quy.",
		PriceRobux = 29,
		RewardAction = "FullFuelAndBattery",
	},
	TicketPack250 = {
		Id = 0,
		DisplayName = "Xấp 250 vé",
		Description = "Thêm 250 vé vào sổ của bạn.",
		PriceRobux = 99,
		RewardAction = "Grant250Tickets",
	},
}

return MonetizationConfig
