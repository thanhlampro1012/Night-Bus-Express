--!strict
-- Cấu hình cân bằng trung tâm cho Game 1: Chuyến Xe Đêm Xuyên Sương (Night Bus Express)
-- Phiên bản 2.0: xe nặng và chậm hơn, xăng tốn thật, có khách đi đêm

local GameConfig = {}

-- 1. Thông số hành trình (100 studs = 1.0 KM hiển thị trên đồng hồ)
GameConfig.STUDS_PER_KM = 100
GameConfig.TARGET_DISTANCE_KM = 80
GameConfig.STATION_INTERVAL_KM = 10
GameConfig.SAFE_CLASS_SWITCH_KM = 1.5 -- Vùng an toàn đầu bến cho phép đổi Class trước khi khởi hành xa
GameConfig.INTERMISSION_SECONDS = 12 -- Thời gian nghỉ tự động tái khởi hành chuyến mới sau Thắng/Thua
GameConfig.TEAM_WIPE_GRACE_SECONDS = 10 -- Thời gian chờ hồi sinh Robux trước khi xử thua khi cả đội gục

GameConfig.ROAD_CHUNK_LENGTH = 250
GameConfig.ROAD_WIDTH = 46
GameConfig.CHUNKS_AHEAD = 5
GameConfig.CHUNKS_BEHIND = 2

-- Thông tin bản cập nhật hiện tại
GameConfig.CURRENT_UPDATE = {
	Version = "2.0",
	Title = "Khách đi đêm",
	WelcomeBanner = "Đêm nay có khách đợi ở bến. Hỏi chuyện họ trước khi cho lên xe.",
	Giftcode = "SNOWPASS11",
	SnowZoneStartKm = 30,
}

-- 2. Thông số kỹ thuật của Xe Khách Đêm
GameConfig.BUS = {
	MaxSpeed = 48, -- Tốc độ tối đa (studs/s), 80 km chạy thẳng mất khoảng 3 phút chưa tính dừng trạm
	ReverseSpeed = 14,
	Acceleration = 17, -- xe khách nặng, lên ga từ từ
	BrakingPower = 40,
	SteerSpeed = 24,
	MaxLateralOffset = 15,

	MaxFuel = 100,
	FuelBurnPerSecondAtFullThrottle = 1.9, -- Một bình đi được khoảng 25 km, tài xế chạy một mình khoảng 37 km

	MaxBattery = 100,
	BatteryDrainLightsOff = 0.12,
	BatteryDrainLightsOn = 0.62, -- Đèn pha đốt ắc quy nhanh gấp 5 lần nhưng thiêu đốt Bóng Đen
	BatteryRechargeIdleRate = 0.08, -- Máy phát sạc nhẹ khi xe chạy tốc độ vừa và tắt đèn pha

	MaxWindowArmor = 100, -- Máu tối đa mỗi tấm giáp cửa sổ (4 cửa sổ)
	MaxChassisHealth = 250, -- Máu khung gầm xe khi toàn bộ 4 giáp cửa sổ đã vỡ
	ObstacleCrashDamage = 18, -- Sát thương khung gầm nếu tài xế không đánh lái né chướng ngại vật
	IceObstacleCrashDamage = 20, -- Sát thương khung gầm khi húc Tảng Băng Đá Sạt Lở (Update 1.1)
	IceObstacleSlowFactor = 0.25, -- Tảng băng làm xe trượt giảm tốc mạnh hơn
}

-- 3. Hệ thống 4 Class nhân vật (Khớp 100% với GDD)
export type ClassSpec = {
	Id: string,
	DisplayName: string,
	CostTickets: number,
	RequiresVIPOrUnlock: boolean?,
	FuelSaveMultiplier: number,
	WalkSpeedBonus: number,
	ArmorRepairMultiplier: number,
	ReviveHoldDuration: number,
	ReviveHealthRestore: number,
	PassiveHealPer2Sec: number,
	StarterItems: { string },
	Description: string,
}

GameConfig.CLASSES = {
	Driver = {
		Id = "Driver",
		DisplayName = "Tài xế",
		CostTickets = 0,
		FuelSaveMultiplier = 0.80,
		WalkSpeedBonus = 0,
		ArmorRepairMultiplier = 1.0,
		ReviveHoldDuration = 2.0,
		ReviveHealthRestore = 55,
		PassiveHealPer2Sec = 0,
		StarterItems = { "FuelCan" },
		Description = "Cầm lái thì xe ăn ít xăng hơn một phần năm. Mang theo một can xăng.",
	},
	Scout = {
		Id = "Scout",
		DisplayName = "Trinh sát",
		CostTickets = 100,
		FuelSaveMultiplier = 1.0,
		WalkSpeedBonus = 4, -- WalkSpeed 16 -> 20 (+25%)
		ArmorRepairMultiplier = 1.0,
		ReviveHoldDuration = 1.8,
		ReviveHealthRestore = 55,
		PassiveHealPer2Sec = 0,
		StarterItems = { "BatteryCell" },
		Description = "Chạy bộ nhanh hơn một phần tư. Mang theo một bình ắc quy.",
	},
	Medic = {
		Id = "Medic",
		DisplayName = "Y tá ca đêm",
		CostTickets = 180,
		FuelSaveMultiplier = 1.0,
		WalkSpeedBonus = 1,
		ArmorRepairMultiplier = 1.0,
		ReviveHoldDuration = 1.0, -- Cứu đồng đội nhanh gấp đôi (1.0s thay vì 2.0s)
		ReviveHealthRestore = 85, -- Đồng đội được Y Tá cứu dậy có 85 HP
		PassiveHealPer2Sec = 2, -- Tự hồi nhẹ 1 HP/s (2 HP mỗi 2s)
		StarterItems = { "Medkit", "Medkit" },
		Description = "Đỡ người bị gục nhanh gấp đôi, vết thương tự lành dần. Mang theo hai hộp cứu thương.",
	},
	Mechanic = {
		Id = "Mechanic",
		DisplayName = "Thợ máy",
		CostTickets = 250,
		RequiresVIPOrUnlock = true,
		FuelSaveMultiplier = 0.95,
		WalkSpeedBonus = 0,
		ArmorRepairMultiplier = 1.5,
		ReviveHoldDuration = 2.0,
		ReviveHealthRestore = 55,
		PassiveHealPer2Sec = 0,
		StarterItems = { "ScrapMetal", "ScrapMetal" },
		Description = "Một tấm sắt hàn được bằng một tấm rưỡi. Mang theo hai tấm sắt.",
	},
} :: { [string]: ClassSpec }

-- 4. Vật phẩm sinh tồn nhặt tại các Trạm dừng
export type LootSpec = {
	Id: string,
	DisplayName: string,
	RestoreType: string,
	Amount: number,
	Color: Color3,
	Size: Vector3,
}

GameConfig.LOOT_ITEMS = {
	FuelCan = {
		Id = "FuelCan",
		DisplayName = "Can xăng",
		RestoreType = "Fuel",
		Amount = 35,
		Color = Color3.fromRGB(220, 55, 45),
		Size = Vector3.new(2.2, 2.8, 1.4),
	},
	BatteryCell = {
		Id = "BatteryCell",
		DisplayName = "Ắc quy",
		RestoreType = "Battery",
		Amount = 40,
		Color = Color3.fromRGB(45, 170, 235),
		Size = Vector3.new(2.2, 1.8, 1.8),
	},
	ScrapMetal = {
		Id = "ScrapMetal",
		DisplayName = "Tấm sắt",
		RestoreType = "Armor",
		Amount = 45,
		Color = Color3.fromRGB(145, 155, 165),
		Size = Vector3.new(3.0, 0.5, 2.0),
	},
	Medkit = {
		Id = "Medkit",
		DisplayName = "Hộp cứu thương",
		RestoreType = "Health",
		Amount = 60,
		Color = Color3.fromRGB(65, 205, 95),
		Size = Vector3.new(2.0, 1.4, 1.6),
	},
	TicketBundle = {
		Id = "TicketBundle",
		DisplayName = "Xấp vé",
		RestoreType = "Tickets",
		Amount = 15,
		Color = Color3.fromRGB(255, 205, 55),
		Size = Vector3.new(1.8, 1.2, 1.8),
	},
} :: { [string]: LootSpec }

-- 5. Chủ đề kiến trúc 8 Trạm dừng mỗi 10 KM
GameConfig.STATION_THEMES = {
	"Trạm xăng Ba Cây", -- 10 KM: Trụ bơm xăng đôi & mái tôn đỏ
	"Quán phở đêm", -- 20 KM: Bàn ghế gỗ & đèn lồng đỏ
	"Bãi phế liệu", -- 30 KM: Thùng container chồng & nhiều Tấm Sắt
	"Trạm kiểm lâm", -- 40 KM: Chòi gác gỗ cao & đèn pha trạm
	"Chợ đêm", -- 50 KM: Sạp hàng bạt & túi Vé Vàng
	"Trạm biến áp", -- 60 KM: Cuộn biến áp đôi & nhiều Ắc-quy
	"Khu nhà kho", -- 70 KM: Kho hàng lớn trước trận cuối
	"Trạm thu phí", -- 80 KM: Cổng Trạm Thu Phí & Boss cuối
}

-- 6. Hệ thống 5 Loại Quái Sương Mù (bao gồm Băng Quái Update 1.1 từ 30 KM & TollBoss 80 KM)
export type MonsterSpec = {
	DisplayName: string,
	MaxHealth: number,
	MoveSpeed: number,
	DamageToArmor: number,
	DamageToPlayer: number,
	BurnedByHeadlights: boolean,
	OnlyAggroWhenLightsOn: boolean,
	IsBoss: boolean,
	StunnedByHorn: boolean?,
	HornStunDuration: number?,
	HornBlastDamage: number?,
	FrostSlowRatio: number?,
	MinSpawnKm: number?,
	BodyColor: Color3,
	EyeColor: Color3,
	Scale: Vector3,
}

GameConfig.MONSTERS = {
	ShadowWalker = {
		DisplayName = "Bóng đen",
		MaxHealth = 45,
		MoveSpeed = 19,
		DamageToArmor = 10,
		DamageToPlayer = 14,
		BurnedByHeadlights = true,
		OnlyAggroWhenLightsOn = false,
		IsBoss = false,
		BodyColor = Color3.fromRGB(22, 22, 30),
		EyeColor = Color3.fromRGB(235, 240, 255),
		Scale = Vector3.new(3.0, 5.5, 2.0),
	},
	GlassCrawler = {
		DisplayName = "Kẻ bám kính",
		MaxHealth = 65,
		MoveSpeed = 25,
		DamageToArmor = 16,
		DamageToPlayer = 16,
		BurnedByHeadlights = false,
		OnlyAggroWhenLightsOn = false,
		IsBoss = false,
		BodyColor = Color3.fromRGB(55, 30, 65),
		EyeColor = Color3.fromRGB(185, 70, 255),
		Scale = Vector3.new(3.2, 3.6, 3.2),
	},
	FogBrute = {
		DisplayName = "Con to mù",
		MaxHealth = 180,
		MoveSpeed = 30,
		DamageToArmor = 32,
		DamageToPlayer = 28,
		BurnedByHeadlights = false,
		OnlyAggroWhenLightsOn = true, -- Chỉ đuổi khi xe đang bật đèn pha!
		IsBoss = false,
		BodyColor = Color3.fromRGB(75, 25, 25),
		EyeColor = Color3.fromRGB(255, 65, 35),
		Scale = Vector3.new(6.5, 9.5, 5.0),
	},
	TollBoss = {
		DisplayName = "Người gác trạm",
		MaxHealth = 420,
		MoveSpeed = 24,
		DamageToArmor = 36,
		DamageToPlayer = 32,
		BurnedByHeadlights = false,
		OnlyAggroWhenLightsOn = false,
		IsBoss = true,
		BodyColor = Color3.fromRGB(38, 12, 48),
		EyeColor = Color3.fromRGB(255, 210, 45),
		Scale = Vector3.new(8.5, 12.5, 6.0),
	},
	FrostWraith = {
		DisplayName = "Băng quái",
		MaxHealth = 115,
		MoveSpeed = 27,
		DamageToArmor = 22,
		DamageToPlayer = 20,
		BurnedByHeadlights = false,
		OnlyAggroWhenLightsOn = false,
		IsBoss = false,
		StunnedByHorn = true, -- Khắc chế riêng bằng Còi Xe [H]: vỡ giáp băng, choáng & đẩy lùi!
		HornStunDuration = 4.5,
		HornBlastDamage = 55,
		FrostSlowRatio = 0.65, -- Hơi lạnh áp sát làm giảm tốc độ tối đa của xe xuống 65%
		MinSpawnKm = 30, -- Chỉ xuất hiện từ mốc 30 KM trở đi trên Tuyến Đèo Bão Tuyết
		BodyColor = Color3.fromRGB(110, 195, 235),
		EyeColor = Color3.fromRGB(195, 250, 255),
		Scale = Vector3.new(4.2, 7.2, 3.4),
	},
} :: { [string]: MonsterSpec }

GameConfig.STATION_LIGHT_SPAWN_SLOWDOWN = 2.4 -- Đỗ ở trạm: quái ra thưa hơn chừng này lần

GameConfig.HORN_COUNTER = {
	BlastRadius = 72,
	PushbackDistance = 26,
	StunnedMeleeDamage = 55,
}

-- 7. Bảng ID Âm thanh 3D (Được gắn tự động lên Xe Khách & Tương tác)
GameConfig.SOUNDS = {
	EngineLoop = "rbxassetid://9114223308",
	BusHorn = "rbxassetid://9114221580",
	RepairClang = "rbxassetid://9114488653",
	LightSwitch = "rbxassetid://9119713951",
	DangerAlert = "rbxassetid://9114224721",
	MeleeHit = "rbxassetid://9114487369",
	CrashImpact = "rbxassetid://9114224721",
}

-- 8. Co giãn độ khó động theo quy mô tổ đội (1 - 4 người chơi)
export type DifficultyProfile = {
	ModeName: string,
	FuelBurnMultiplier: number,
	MaxActiveMonsters: number,
	FogBruteHealthMultiplier: number,
	TollBossHealthMultiplier: number,
	FrostWraithHealthMultiplier: number,
}

GameConfig.DIFFICULTY_SCALING = {
	Solo = {
		ModeName = "Solo",
		FuelBurnMultiplier = 0.85, -- Giảm 15% hao xăng cơ bản cho 1 người chơi
		MaxActiveMonsters = 10,
		FogBruteHealthMultiplier = 0.80, -- Giảm 20% máu tối đa của FogBrute
		TollBossHealthMultiplier = 0.80, -- Giảm 20% máu tối đa của TollBoss
		FrostWraithHealthMultiplier = 0.85, -- Giảm 15% máu tối đa của FrostWraith cho chế độ Solo
	},
	Duo = {
		ModeName = "Duo",
		FuelBurnMultiplier = 1.0,
		MaxActiveMonsters = 10,
		FogBruteHealthMultiplier = 1.0,
		TollBossHealthMultiplier = 1.0,
		FrostWraithHealthMultiplier = 1.0,
	},
	FullSquad = {
		ModeName = "FullSquad",
		FuelBurnMultiplier = 1.0,
		MaxActiveMonsters = 13, -- Nâng giới hạn quái đồng thời từ 10 lên 13 (3-4 người)
		FogBruteHealthMultiplier = 1.0,
		TollBossHealthMultiplier = 1.25, -- Tăng 25% máu tối đa của TollBoss
		FrostWraithHealthMultiplier = 1.15, -- Tăng 15% máu Băng Quái cho tổ đội 3-4 người
	},
} :: { [string]: DifficultyProfile }

function GameConfig.GetDifficultyProfile(playerCount: number): DifficultyProfile
	if playerCount <= 1 then
		return GameConfig.DIFFICULTY_SCALING.Solo
	elseif playerCount >= 3 then
		return GameConfig.DIFFICULTY_SCALING.FullSquad
	end
	return GameConfig.DIFFICULTY_SCALING.Duo
end

-- 9. Cấu hình Điểm Sự Kiện Ngẫu Nhiên Ven Đường (các cột mốc lẻ 15 - 75 KM)
export type RoadsideEventsConfig = {
	MilestonesKm: { number },
	ShoulderOffsetX: number,
	EventTypes: { string },
	AbandonedAmbulance: {
		DisplayName: string,
		MedkitCount: number,
		AmbushChance: number,
		AmbushMonsterType: string,
		AmbushCount: number,
		BeaconBlinkInterval: number,
	},
	LockedSupplyCrate: {
		DisplayName: string,
		UnlockHoldDuration: number,
		RewardTicketItem: string,
		RewardArmorItem: string,
	},
	FieldGenerator: {
		DisplayName: string,
		RepairHoldDuration: number,
		RewardBatteryItem: string,
	},
}

GameConfig.ROADSIDE_EVENTS = {
	MilestonesKm = { 15, 25, 35, 45, 55, 65, 75 },
	ShoulderOffsetX = 35, -- Đặt bên lề cỏ, cách mép lòng đường Asphalt (23 studs) an toàn
	EventTypes = { "AbandonedAmbulance", "LockedSupplyCrate", "FieldGenerator" },
	AbandonedAmbulance = {
		DisplayName = "xe cứu thương bỏ lại",
		MedkitCount = 2,
		AmbushChance = 0.50, -- 50% đánh thức 2 ShadowWalker từ bụi cây khi nhặt Medkit
		AmbushMonsterType = "ShadowWalker",
		AmbushCount = 2,
		BeaconBlinkInterval = 0.45,
	},
	LockedSupplyCrate = {
		DisplayName = "hòm tiếp tế",
		UnlockHoldDuration = 1.8,
		RewardTicketItem = "TicketBundle",
		RewardArmorItem = "ScrapMetal",
	},
	FieldGenerator = {
		DisplayName = "máy phát điện",
		RepairHoldDuration = 1.5,
		RewardBatteryItem = "BatteryCell",
	},
} :: RoadsideEventsConfig

-- 10. Hệ thống Sơn Xe Khách mở khóa vĩnh viễn bằng Vé Vàng
export type BusSkinSpec = {
	Id: string,
	DisplayName: string,
	CostTickets: number,
	RequiredAchievement: string?,
	SideWallColor: Color3,
	AccentColor: Color3,
	RoofColor: Color3,
	Material: Enum.Material,
	Description: string,
}

GameConfig.BUS_SKIN_ORDER = { "ClassicYellow", "MilitaryArmor", "CrimsonExpress", "NightmarePhantom" }

GameConfig.BUS_SKINS = {
	ClassicYellow = {
		Id = "ClassicYellow",
		DisplayName = "Xe đò vàng",
		CostTickets = 0,
		SideWallColor = Color3.fromRGB(215, 160, 45),
		AccentColor = Color3.fromRGB(190, 65, 50),
		RoofColor = Color3.fromRGB(225, 220, 205),
		Material = Enum.Material.Metal,
		Description = "Màu gốc của nhà xe Sương Đêm.",
	},
	MilitaryArmor = {
		Id = "MilitaryArmor",
		DisplayName = "Xe xanh rêu",
		CostTickets = 180,
		SideWallColor = Color3.fromRGB(68, 92, 62),
		AccentColor = Color3.fromRGB(48, 56, 46),
		RoofColor = Color3.fromRGB(92, 102, 86),
		Material = Enum.Material.DiamondPlate,
		Description = "Xe tải quân đội cũ, sơn lại chạy khách.",
	},
	CrimsonExpress = {
		Id = "CrimsonExpress",
		DisplayName = "Xe đen viền đỏ",
		CostTickets = 380,
		SideWallColor = Color3.fromRGB(32, 34, 42),
		AccentColor = Color3.fromRGB(185, 32, 42),
		RoofColor = Color3.fromRGB(48, 22, 28),
		Material = Enum.Material.DiamondPlate,
		Description = "Đi trong đêm chỉ thấy mỗi viền đỏ.",
	},
	NightmarePhantom = {
		Id = "NightmarePhantom",
		DisplayName = "Xe trăng máu",
		CostTickets = 0,
		RequiredAchievement = "NightmareSurvivor",
		SideWallColor = Color3.fromRGB(22, 16, 28),
		AccentColor = Color3.fromRGB(218, 34, 52),
		RoofColor = Color3.fromRGB(38, 14, 24),
		Material = Enum.Material.Metal,
		Description = "Dành cho người đã về bến giữa đêm trăng máu.",
	},
} :: { [string]: BusSkinSpec }

-- 11. Hệ thống Giftcode Tân Thủ & Cộng Đồng (xác thực 100% trên Server)
export type GiftcodeSpec = {
	Code: string,
	RewardTickets: number,
	Description: string,
}

GameConfig.GIFTCODES = {
	NIGHTBUS80 = {
		Code = "NIGHTBUS80",
		RewardTickets = 75,
		Description = "Quà người mới",
	},
	FOGDRIVER = {
		Code = "FOGDRIVER",
		RewardTickets = 50,
		Description = "Quà tài xế",
	},
	SNOWPASS11 = {
		Code = "SNOWPASS11",
		RewardTickets = 60,
		Description = "Quà đèo tuyết",
	},
} :: { [string]: GiftcodeSpec }

-- 12. Sảnh Chờ Ghép Chuyến tùy chọn (tắt mặc định để giữ chế độ vào chơi ngay)
export type LobbyQueueConfig = {
	MaxPlayersPerGate: number,
	DefaultCountdownSeconds: number,
	FullCountdownSeconds: number,
	GatePositions: { [string]: Vector3 },
}

GameConfig.ENABLE_LOBBY_QUEUE = false
GameConfig.GAMEPLAY_PLACE_ID = 0 -- Điền PlaceId bản đồ hành trình khi tách riêng Place Sảnh Chờ 20 người

GameConfig.LOBBY_QUEUE = {
	MaxPlayersPerGate = 4,
	DefaultCountdownSeconds = 15,
	FullCountdownSeconds = 3,
	GatePositions = {
		BusGate_1 = Vector3.new(28, 1.15, -4),
		BusGate_2 = Vector3.new(28, 1.15, 11),
	},
} :: LobbyQueueConfig

-- 13. Kho Đồ Chung trên xe (BusTrunk) & Trang bị Cầm Tay (Xà Beng Thép + Đèn Pin UV)
GameConfig.BUS_TRUNK = {
	MaxItems = 8,
}

GameConfig.GEAR = {
	CrowbarDamage = 42,
	CrowbarStunnedDamage = 65, -- Đánh vỡ băng mạnh hơn lên Băng Quái đang bị choáng
	CrowbarRange = 13.5,
	CrowbarCooldown = 0.55,
	UVFlashlightRange = 36,
	UVFlashlightDps = 22, -- Thiêu đốt Bóng Đen khi đi bộ ở trạm dừng
	FlareCooldown = 22, -- Thời gian hồi ném Pháo Sáng Cứu Hộ
	FlareDuration = 18, -- Thời gian cháy sáng & đẩy lùi Bóng Đen trên mặt đất
	FlareRadius = 26, -- Bán kính thiêu đốt & đẩy lùi Bóng Đen quanh pháo sáng
	FlareBurnDps = 20, -- Sát thương/giây lên Bóng Đen tiến gần pháo sáng
	MaxActiveFlares = 4, -- Giới hạn tối đa trên bản đồ để giữ mượt Mobile
}

-- 14. Thưởng chơi cùng Bạn Bè (+10% Vé Vàng / mỗi bạn cùng phòng, tối đa +30%)
GameConfig.FRIEND_BONUS = {
	BonusPerFriend = 0.10,
	MaxBonus = 0.30,
}

-- 15. Chuỗi đăng nhập 7 ngày & Nhiệm vụ ngày (tự xoay vòng mỗi 24h UTC)
export type DailyQuestSpec = {
	Id: string,
	Title: string,
	Target: number,
	RewardTickets: number,
}

GameConfig.DAILY_LOGIN_REWARDS = { 25, 35, 45, 60, 75, 90, 150 }
GameConfig.DAILY_QUEST_ORDER = { "RepairWindows", "DefeatMonsters", "Reach30KM" }

GameConfig.DAILY_QUESTS = {
	RepairWindows = {
		Id = "RepairWindows",
		Title = "Hàn lại cửa xe 3 lần",
		Target = 3,
		RewardTickets = 40,
	},
	DefeatMonsters = {
		Id = "DefeatMonsters",
		Title = "Đánh trúng quái 5 lần",
		Target = 5,
		RewardTickets = 45,
	},
	Reach30KM = {
		Id = "Reach30KM",
		Title = "Lái xe tới đèo tuyết, 30 km",
		Target = 30,
		RewardTickets = 50,
	},
} :: { [string]: DailyQuestSpec }

-- 16. Hệ thống Huy Hiệu Roblox (BadgeService - điền BadgeId thật từ Creator Hub sau)
export type BadgeSpec = {
	Id: number,
	DisplayName: string,
}

GameConfig.BADGES = {
	First10KM = {
		Id = 0,
		DisplayName = "Trạm đầu tiên",
	},
	SnowPass30KM = {
		Id = 0,
		DisplayName = "Tới đèo tuyết",
	},
	Victory80KM = {
		Id = 0,
		DisplayName = "Trời sáng rồi",
	},
	Endless100KM = {
		Id = 0,
		DisplayName = "Một trăm cây số",
	},
	NightmareVictory80KM = {
		Id = 0,
		DisplayName = "Qua đêm trăng máu",
	},
} :: { [string]: BadgeSpec }

-- 17. Garage Nâng Cấp Xe Khách vĩnh viễn bằng Vé Vàng (Cấp 0 -> 5, áp dụng theo tài xế tại bến <= 1.5 KM)
export type BusUpgradeSpec = {
	Id: string,
	DisplayName: string,
	MaxLevel: number,
	BonusPerLevel: number,
	UnitLabel: string,
	Costs: { number },
	Description: string,
}

GameConfig.BUS_UPGRADE_ORDER = { "FuelTank", "BatteryPack", "ReinforcedHull" }

GameConfig.BUS_UPGRADES = {
	FuelTank = {
		Id = "FuelTank",
		DisplayName = "Bình xăng lớn",
		MaxLevel = 5,
		BonusPerLevel = 8, -- +8 dung tích Xăng tối đa mỗi cấp (tối đa 140%)
		UnitLabel = " xăng",
		Costs = { 80, 140, 220, 320, 450 },
		Description = "Chở được nhiều xăng hơn, ít phải ghé trạm.",
	},
	BatteryPack = {
		Id = "BatteryPack",
		DisplayName = "Ắc quy đôi",
		MaxLevel = 5,
		BonusPerLevel = 8, -- +8 dung lượng Ắc-quy tối đa mỗi cấp (tối đa 140%)
		UnitLabel = " điện",
		Costs = { 80, 140, 220, 320, 450 },
		Description = "Bật đèn pha được lâu hơn.",
	},
	ReinforcedHull = {
		Id = "ReinforcedHull",
		DisplayName = "Khung gầm hàn dày",
		MaxLevel = 5,
		BonusPerLevel = 25, -- +25 máu Khung Gầm mỗi cấp (tối đa 375 HP)
		UnitLabel = " độ bền",
		Costs = { 90, 160, 250, 360, 500 },
		Description = "Đâm phải vật cản cũng đỡ hỏng hơn.",
	},
} :: { [string]: BusUpgradeSpec }

-- 18. Giao tiếp nhanh Co-op 1 chạm (Quick Chat / Ping cho Mobile & người chơi không dùng Mic)
export type QuickPingSpec = {
	Id: string,
	Text: string,
	Color: Color3,
	AllowWhenDowned: boolean,
}

GameConfig.QUICK_PING_ORDER = { "BoardBus", "NeedSupply", "LightsOff", "HelpMe" }

GameConfig.QUICK_PINGS = {
	BoardBus = {
		Id = "BoardBus",
		Text = "Lên xe đi",
		Color = Color3.fromRGB(255, 220, 95),
		AllowWhenDowned = false,
	},
	NeedSupply = {
		Id = "NeedSupply",
		Text = "Cần xăng với ắc quy",
		Color = Color3.fromRGB(105, 215, 255),
		AllowWhenDowned = false,
	},
	LightsOff = {
		Id = "LightsOff",
		Text = "Tắt đèn pha đi",
		Color = Color3.fromRGB(255, 145, 70),
		AllowWhenDowned = false,
	},
	HelpMe = {
		Id = "HelpMe",
		Text = "Cứu mình với",
		Color = Color3.fromRGB(255, 85, 85),
		AllowWhenDowned = true,
	},
} :: { [string]: QuickPingSpec }

-- 19. Hợp Đồng Hàng Hóa Đặc Biệt (Risk-Reward tại Bến <= 1.5 KM)
GameConfig.CARGO_CONTRACT = {
	FuelBurnPenaltyMultiplier = 1.12, -- Chở nặng hơn: +12% tiêu hao xăng
	MaxSpeedPenaltyRatio = 0.94, -- Giảm nhẹ 6% tốc độ tối đa
	BonusTicketsAt80KM = 100, -- Giao hàng tới mốc 80 KM nhận thêm +100 Vé Vàng cho cả đội
}

-- 20. Chế Độ Độ Khó Ác Mộng (Nightmare Mode tại Bến <= 1.5 KM: Quái mạnh & dồn dập hơn, thưởng +50% Vé Vàng!)
GameConfig.NIGHTMARE_MODE = {
	TicketBonusMultiplier = 1.50, -- +50% Vé Vàng cho mọi mốc KM, chiến thắng, hợp đồng & nhặt túi vé
	MonsterHealthMultiplier = 1.35, -- +35% máu tối đa của mọi Quái Sương Mù & Boss
	MonsterDamageMultiplier = 1.35, -- +35% sát thương lên giáp cửa sổ & người chơi
	MonsterSpeedMultiplier = 1.12, -- +12% tốc độ truy đuổi
	SpawnIntervalMultiplier = 0.80, -- Quái xuất hiện dày hơn 20%
	FuelBurnMultiplier = 1.15, -- +15% tiêu hao xăng
	BatteryDrainMultiplier = 1.15, -- +15% tiêu hao ắc-quy khi bật đèn pha
	ExtraMaxMonsters = 2, -- Nâng thêm 2 quái tối đa (vẫn giới hạn trần Mobile <= 15)
}

-- 21. Hệ thống Thành Tựu Nội Bộ (Achievements) tự thưởng Vé Vàng & lưu vĩnh viễn trong DataStore
export type AchievementSpec = {
	Id: string,
	Title: string,
	Description: string,
	RewardTickets: number,
	StatKey: string?,
	Target: number?,
}

GameConfig.ACHIEVEMENT_ORDER = {
	"SnowPassExplorer",
	"FrostBreaker",
	"GuardianAngel",
	"MasterMechanic",
	"FamiliarFaces",
	"NightmareSurvivor",
	"EndlessLegend",
}

GameConfig.ACHIEVEMENTS = {
	SnowPassExplorer = {
		Id = "SnowPassExplorer",
		Title = "Tới được đèo tuyết",
		Description = "Lái xe tới km 30",
		RewardTickets = 50,
	},
	FrostBreaker = {
		Id = "FrostBreaker",
		Title = "Tiếng còi dài",
		Description = "Bấm còi làm vỡ băng 5 lần",
		RewardTickets = 60,
		StatKey = "FrostBreaks",
		Target = 5,
	},
	GuardianAngel = {
		Id = "GuardianAngel",
		Title = "Không bỏ ai lại",
		Description = "Đỡ đồng đội dậy 5 lần",
		RewardTickets = 75,
		StatKey = "TotalRevives",
		Target = 5,
	},
	MasterMechanic = {
		Id = "MasterMechanic",
		Title = "Tay hàn quen việc",
		Description = "Hàn cửa sổ xe 10 lần",
		RewardTickets = 60,
		StatKey = "TotalRepairs",
		Target = 10,
	},
	FamiliarFaces = {
		Id = "FamiliarFaces",
		Title = "Quen mặt cả tuyến",
		Description = "Chở 10 vị khách khác nhau",
		RewardTickets = 100,
		StatKey = "GuestsMet",
		Target = 10,
	},
	NightmareSurvivor = {
		Id = "NightmareSurvivor",
		Title = "Qua đêm trăng máu",
		Description = "Về bến trong đêm trăng máu",
		RewardTickets = 120,
	},
	EndlessLegend = {
		Id = "EndlessLegend",
		Title = "Chạy mãi không về",
		Description = "Đi quá 100 km trong một chuyến",
		RewardTickets = 100,
	},
} :: { [string]: AchievementSpec }

-- 22. Đoạn Hầm Đường Bộ Tối Đen (Update 1.2: chunk 19 [45.5-48 KM] & chunk 21 [50.5-53 KM], tránh Trạm 50 KM)
GameConfig.DARK_TUNNEL = {
	CycleChunks = 32, -- Lặp lại theo chu kỳ 80 KM trong Chế Độ Vô Tận
	ChunkOffsets = { 19, 21 },
	DarkAmbushDelaySec = 3.5, -- Tắt đèn quá 3.5s trong hầm sẽ gọi Kẻ Bám Kính phục kích
}

-- 23. Hệ thống Chống Kẹt / Tự Về Xe Khẩn Cấp khi bị bỏ lại quá xa hoặc rơi vực
GameConfig.RECALL_TO_BUS = {
	MinDistanceStuds = 90,
	CooldownSec = 20,
	VoidFallY = -18,
}

-- 24. Chống Tài Xế AFK / Troll khóa Ghế Lái trong phòng nhiều người (>= 2 người chơi)
GameConfig.DRIVER_AFK = {
	MinPlayersInRoom = 2,
	WarnSeconds = 30,
	KickSeconds = 45,
}

-- 25. Thương Nhân Ven Đường (Roadside Trader tại Trạm 40 KM & 70 KM — đổi Vé Vàng lấy đồ cứu nguy)
export type TraderOfferSpec = {
	ItemId: string,
	CostTickets: number,
	Label: string,
	AccentColor: Color3,
}

GameConfig.ROADSIDE_TRADER = {
	ThemeIndices = { 4, 7 },
	MaxStockPerOffer = 3,
	Offers = {
		{
			ItemId = "FuelCan",
			CostTickets = 20,
			Label = "Can xăng",
			AccentColor = Color3.fromRGB(220, 68, 55),
		},
		{
			ItemId = "BatteryCell",
			CostTickets = 20,
			Label = "Ắc quy",
			AccentColor = Color3.fromRGB(55, 180, 240),
		},
		{
			ItemId = "ScrapMetal",
			CostTickets = 18,
			Label = "Tấm sắt",
			AccentColor = Color3.fromRGB(165, 175, 188),
		},
	} :: { TraderOfferSpec },
}

-- 26. Cầu Treo Bão Sét & Hố Sập Làn (chunk 25 [60.5-63 KM] & chunk 27 [65.5-68 KM], lặp chu kỳ 32 chunks)
GameConfig.COLLAPSED_BRIDGE = {
	CycleChunks = 32,
	ChunkOffsets = { 25, 27 },
	BridgeHoleDamage = 26,
	BridgeHoleSlowFactor = 0.28,
	LightningStrikeInterval = 4.2,
	LightningTelegraphSeconds = 1.4,
	LightningDamage = 18,
}

-- 27. Hết xăng giữa đường: một lần mỗi chuyến có xe tải đi ngang cho xin ít xăng, lần sau thì xe nằm lại
GameConfig.STRANDED = {
	HelpAfterSeconds = 14,
	HelpFuel = 22,
	GiveUpAfterSeconds = 45,
}

return GameConfig
