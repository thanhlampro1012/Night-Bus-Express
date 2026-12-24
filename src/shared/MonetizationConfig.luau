--!strict
-- Cấu hình Gamepass & Developer Products cho Game 1: Chuyến Xe Đêm Xuyên Sương
-- Hướng dẫn: Sau khi tạo Passes & Developer Products trên create.roblox.com,
-- dán ID thật vào bên dưới và đổi DEV_FREE_TEST_IN_STUDIO = false.

local MonetizationConfig = {}

MonetizationConfig.DEV_FREE_TEST_IN_STUDIO = true

export type GamepassSpec = {
	Id: number,
	DisplayName: string,
	PriceRobux: number,
	Description: string,
}

export type ProductSpec = {
	Id: number,
	DisplayName: string,
	PriceRobux: number,
	RewardAction: string,
}

MonetizationConfig.GAMEPASSES = {
	VIP_MechanicClass = {
		Id = 0,
		DisplayName = "VIP Thợ Máy Bậc Thầy",
		PriceRobux = 149,
		Description = "Mở vĩnh viễn Class Thợ Máy + hàn cửa hiệu quả hơn 50%",
	},
	UVHeadlightPass = {
		Id = 0,
		DisplayName = "Đèn Pha UV & Cốp Rộng",
		PriceRobux = 99,
		Description = "Giảm 25% hao ắc-quy khi bật đèn pha & cầm tối đa 5 món đồ",
	},
	DoubleTicketsPass = {
		Id = 0,
		DisplayName = "Nhân Đôi Vé Vàng (x2)",
		PriceRobux = 199,
		Description = "Nhận x2 Vé Vàng tại mọi cột mốc 10 KM và túi vé nhặt được",
	},
} :: { [string]: GamepassSpec }

MonetizationConfig.PRODUCTS = {
	ReviveSelfOrTeam = {
		Id = 0,
		DisplayName = "Hồi Sinh Cả Đội Ngay Trên Xe",
		PriceRobux = 39,
		RewardAction = "ReviveAll",
	},
	EmergencySupplyDrop = {
		Id = 0,
		DisplayName = "Tiếp Tế Đầy 100% Xăng & Ắc-Quy",
		PriceRobux = 29,
		RewardAction = "FullFuelAndBattery",
	},
	TicketPack250 = {
		Id = 0,
		DisplayName = "Gói 250 Vé Vàng",
		PriceRobux = 99,
		RewardAction = "Grant250Tickets",
	},
} :: { [string]: ProductSpec }

return MonetizationConfig
