--!strict
-- Cảnh hai bên đường: nhà dân còn sáng đèn, cột điện kéo dây, ruộng, dừa, thông, dãy núi xa và mặt tiền 8 trạm.
-- Mọi Part đều neo cứng, không va chạm (trừ thân nhà), không đổ bóng để điện thoại chạy êm.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Theme = require(Shared:WaitForChild("Theme"))

local RoadsideBuilder = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function block(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	solid: boolean?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = solid == true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.CFrame = cf
	p.Parent = parent
	return p
end

local function wedge(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Anchored = true
	w.CanCollide = false
	w.CastShadow = false
	w.Size = size
	w.Color = color
	w.Material = material or Enum.Material.SmoothPlastic
	w.CFrame = cf
	w.Parent = parent
	return w
end

local function glow(part: BasePart, color: Color3, brightness: number, range: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Shadows = false
	l.Parent = part
end

local WALLS = {
	rgb(206, 178, 112), -- vôi vàng
	rgb(140, 166, 150), -- xanh ngọc bạc màu
	rgb(176, 122, 96), -- gạch hồng
	rgb(150, 162, 178), -- xanh xám
	rgb(196, 188, 170), -- xi măng quét vôi
}
local ROOFS = { rgb(132, 60, 46), rgb(96, 74, 66), rgb(78, 92, 102) }
local WARM = rgb(255, 206, 128)
local TUBE = rgb(206, 232, 236)

local SHOPS = {
	{ "Cà phê võng", rgb(74, 46, 30), rgb(244, 214, 150) },
	{ "Sửa xe, vá lốp", rgb(178, 44, 36), rgb(250, 240, 220) },
	{ "Tạp hóa Cô Ba", rgb(28, 78, 118), rgb(250, 226, 120) },
	{ "Cơm tấm", rgb(196, 128, 28), rgb(40, 26, 18) },
	{ "Nhà nghỉ Bình Minh", rgb(118, 42, 78), rgb(250, 222, 226) },
	{ "Nước mía", rgb(62, 122, 62), rgb(244, 246, 214) },
	{ "Thuốc tây", rgb(236, 240, 232), rgb(30, 122, 74) },
	{ "Rửa xe", rgb(34, 104, 140), rgb(236, 246, 250) },
	{ "Bánh mì nóng", rgb(240, 196, 70), rgb(120, 34, 26) },
	{ "Hớt tóc nam", rgb(240, 236, 226), rgb(40, 60, 118) },
}

-- Nhà cấp 4: thân, mái dốc, cửa cuốn, cửa sổ sáng hoặc tối, biển hiệu quay về hướng xe tới
local function buildHouse(parent: Instance, x: number, z: number, side: number, rng: Random, litChance: number, withSign: boolean)
	local depth = rng:NextNumber(11, 15)
	local width = rng:NextNumber(12, 17)
	local height = rng:NextNumber(7.5, 10)
	local wall = WALLS[rng:NextInteger(1, #WALLS)]
	local roof = ROOFS[rng:NextInteger(1, #ROOFS)]
	local cx = x + side * depth * 0.5
	local lit = rng:NextNumber() < litChance

	block(parent, "HouseBody", Vector3.new(depth, height, width), CFrame.new(cx, height * 0.5, z), wall, Enum.Material.Plaster, true)
	-- Mái dốc về phía đường
	block(
		parent,
		"HouseRoof",
		Vector3.new(depth + 3.4, 0.5, width + 1.6),
		CFrame.new(cx - side * 0.8, height + 1.0, z) * CFrame.Angles(0, 0, side * math.rad(9)),
		roof,
		Enum.Material.CorrodedMetal
	)
	local faceX = x - side * 0.12
	block(parent, "HouseStep", Vector3.new(2.6, 0.5, width), CFrame.new(x - side * 1.3, 0.25, z), rgb(122, 118, 110), Enum.Material.Concrete)
	-- Cửa cuốn
	block(parent, "HouseShutter", Vector3.new(0.3, height * 0.62, width * 0.42), CFrame.new(faceX, height * 0.31 + 0.4, z - width * 0.2), if lit then WARM else rgb(84, 88, 92), if lit then Enum.Material.Neon else Enum.Material.DiamondPlate)
	-- Cửa sổ
	local windowLit = lit and rng:NextNumber() < 0.7
	block(parent, "HouseWindow", Vector3.new(0.3, 2.4, width * 0.24), CFrame.new(faceX, height * 0.52, z + width * 0.24), if windowLit then TUBE else rgb(38, 44, 54), if windowLit then Enum.Material.Neon else Enum.Material.Glass)
	block(parent, "HouseAwning", Vector3.new(3.2, 0.2, width * 0.9), CFrame.new(x - side * 1.5, height * 0.7 + 0.6, z) * CFrame.Angles(0, 0, side * math.rad(12)), roof:Lerp(rgb(200, 190, 170), 0.35), Enum.Material.Metal)
	if lit then
		local lamp = block(parent, "HousePorchLamp", Vector3.new(0.4, 0.3, 2.4), CFrame.new(x - side * 1.4, height * 0.7 + 0.2, z - width * 0.2), WARM, Enum.Material.Neon)
		glow(lamp, WARM, 1.3, 24)
	end
	if withSign then
		local shop = SHOPS[rng:NextInteger(1, #SHOPS)]
		local sign = block(parent, "ShopSign", Vector3.new(6.4, 1.9, 0.3), CFrame.new(x - side * 3.4, height * 0.7 + 2.4, z + width * 0.4), shop[2] :: Color3)
		Theme.PaintSign(sign, Enum.NormalId.Back, shop[1] :: string, shop[3] :: Color3, shop[2] :: Color3, 32)
	end
end

local function buildPoles(parent: Instance, centerZ: number, side: number, lit: boolean)
	local x = side * 28.5
	local wood = rgb(120, 116, 108)
	for idx, zOff in ipairs({ -94, -31, 31, 94 }) do
		local z = centerZ + zOff
		block(parent, "PowerPole", Vector3.new(0.9, 19, 0.9), CFrame.new(x, 9.5, z), wood, Enum.Material.Concrete)
		block(parent, "PowerPoleArm", Vector3.new(4.6, 0.3, 0.3), CFrame.new(x, 17.6, z), wood, Enum.Material.Metal)
		if lit and idx % 2 == 1 then
			block(parent, "StreetLampArm", Vector3.new(5.4, 0.24, 0.24), CFrame.new(x - side * 2.6, 15.2, z), rgb(92, 94, 98), Enum.Material.Metal)
			local head = block(parent, "StreetLampHead", Vector3.new(2.0, 0.36, 0.9), CFrame.new(x - side * 5.2, 15.0, z), rgb(255, 190, 104), Enum.Material.Neon)
			local spot = Instance.new("SpotLight")
			spot.Name = "StreetLampLight"
			spot.Face = Enum.NormalId.Bottom
			spot.Angle = 118
			spot.Range = 38
			spot.Brightness = 2.4
			spot.Color = rgb(255, 188, 110)
			spot.Shadows = false
			spot.Parent = head
		end
	end
	for _, xOff in ipairs({ -1.9, 0.1, 1.9 }) do
		block(parent, "PowerWire", Vector3.new(0.1, 0.1, GameConfig.ROAD_CHUNK_LENGTH), CFrame.new(x + xOff, 17.9, centerZ), rgb(26, 26, 30))
	end
end

local function buildCoconut(parent: Instance, x: number, z: number, rng: Random)
	local h = rng:NextNumber(12, 17)
	local lean = rng:NextNumber(-7, 7)
	local base = CFrame.new(x, 0, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	local trunk = base * CFrame.Angles(math.rad(lean), 0, 0)
	block(parent, "CoconutTrunk", Vector3.new(1.0, h, 1.0), trunk * CFrame.new(0, h * 0.5, 0), rgb(112, 94, 74), Enum.Material.Wood)
	local top = trunk * CFrame.new(0, h, 0)
	for i = 1, 7 do
		local yaw = (i / 7) * math.pi * 2
		block(
			parent,
			"CoconutLeaf",
			Vector3.new(1.5, 0.16, 7.4),
			top * CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(if i % 2 == 0 then -24 else -8), 0, 0) * CFrame.new(0, 0, -3.5),
			if i % 2 == 0 then rgb(56, 92, 54) else rgb(72, 110, 60),
			Enum.Material.Grass
		)
	end
end

local function buildBroadleaf(parent: Instance, x: number, z: number, rng: Random)
	local h = rng:NextNumber(6, 9)
	block(parent, "TreeTrunk", Vector3.new(1.3, h, 1.3), CFrame.new(x, h * 0.5, z), rgb(84, 64, 48), Enum.Material.Wood)
	for i = 1, 3 do
		local d = rng:NextNumber(6.5, 9.5)
		local crown = block(
			parent,
			"TreeCrown",
			Vector3.new(d, d, d),
			CFrame.new(x + rng:NextNumber(-2.4, 2.4), h + i * 1.5, z + rng:NextNumber(-2.4, 2.4)),
			rgb(44 + i * 9, 74 + i * 11, 46 + i * 5),
			Enum.Material.Grass
		)
		crown.Shape = Enum.PartType.Ball
	end
end

local function buildPine(parent: Instance, x: number, z: number, rng: Random, snowy: boolean)
	local s = rng:NextNumber(0.85, 1.3)
	local turn = rng:NextNumber(0, math.pi)
	block(parent, "PineTrunk", Vector3.new(1.4 * s, 5 * s, 1.4 * s), CFrame.new(x, 2.5 * s, z), rgb(72, 54, 42), Enum.Material.Wood)
	for i, tier in ipairs({ 10.2, 8, 5.8, 3.2 }) do
		local y = (4.2 + (i - 1) * 3.2) * s
		local cf = CFrame.new(x, y, z) * CFrame.Angles(0, turn + i * math.rad(45), 0)
		block(parent, "PineTier", Vector3.new(tier * s, 2.6 * s, tier * s), cf, rgb(38 + i * 4, 68 + i * 5, 58 + i * 4), Enum.Material.Grass)
		if snowy then
			block(parent, "PineSnow", Vector3.new(tier * s * 0.92, 0.6 * s, tier * s * 0.92), cf * CFrame.new(0, 1.5 * s, 0), rgb(222, 232, 242), Enum.Material.Snow)
		end
	end
end

local function buildField(parent: Instance, centerZ: number, side: number)
	-- Ruộng nước: mặt nước phản chiếu trời đêm, bờ đất chia ô
	local x = side * 78
	block(parent, "PaddyWater", Vector3.new(66, 0.12, 236), CFrame.new(x, 0.02, centerZ), rgb(58, 84, 96), Enum.Material.Glass)
	for i = -2, 2 do
		block(parent, "PaddyBank", Vector3.new(66, 0.7, 1.6), CFrame.new(x, 0.3, centerZ + i * 47), rgb(74, 78, 50), Enum.Material.Grass)
	end
	for i = -1, 2 do
		for j = 0, 2 do
			block(parent, "RiceRow", Vector3.new(15, 1.1, 34), CFrame.new(x - side * 22 + side * j * 21, 0.5, centerZ - 23 + i * 47), rgb(112, 134, 66), Enum.Material.Grass)
		end
	end
end

local function buildMountains(parent: Instance, centerZ: number, rng: Random, snowy: boolean)
	local color = if snowy then rgb(112, 130, 158) else rgb(52, 62, 84)
	for _, side in ipairs({ -1, 1 }) do
		for i = 0, 1 do
			local h = rng:NextNumber(38, 72)
			local w = rng:NextNumber(70, 100)
			local z = centerZ - 62 + i * 125 + rng:NextNumber(-12, 12)
			local x = side * rng:NextNumber(186, 214)
			local face = CFrame.new(x, h * 0.5 - 3, z)
			wedge(parent, "MountainRidge", Vector3.new(60, h, w), face * CFrame.new(0, 0, -w * 0.5) , color, Enum.Material.Slate)
			wedge(parent, "MountainRidge", Vector3.new(60, h, w), face * CFrame.new(0, 0, w * 0.5) * CFrame.Angles(0, math.pi, 0), color, Enum.Material.Slate)
		end
	end
end

-- Vùng cảnh theo số thứ tự đoạn đường, lặp lại mỗi 80 km
local function zoneOf(chunkIndex: number): string
	local c = ((math.max(1, chunkIndex) - 1) % 32) + 1
	if c <= 4 then
		return "NgoaiO"
	elseif c <= 11 then
		return "DongRuong"
	elseif c <= 24 then
		return "DeoTuyet"
	elseif c <= 28 then
		return "SauCau"
	end
	return "KhoBai"
end
RoadsideBuilder.ZoneOf = zoneOf

function RoadsideBuilder.BuildScenery(
	parent: Instance,
	centerZ: number,
	chunkIndex: number,
	rightSideBusy: boolean,
	leftSideBusy: boolean
)
	local rng = Random.new(chunkIndex * 7919 + 13)
	local zone = zoneOf(chunkIndex)
	local snowy = zone == "DeoTuyet" or zone == "SauCau"
	buildMountains(parent, centerZ, rng, snowy)

	local inTown = zone == "NgoaiO" or zone == "KhoBai"
	if not leftSideBusy then
		buildPoles(parent, centerZ, -1, inTown or chunkIndex % 2 == 0)
	end

	for _, side in ipairs({ -1, 1 }) do
		local busy = if side == 1 then rightSideBusy else leftSideBusy
		if busy then
			continue
		end
		if zone == "NgoaiO" then
			buildHouse(parent, side * 37, centerZ - 84, side, rng, 0.75, true)
			buildHouse(parent, side * 38, centerZ - 62, side, rng, 0.6, false)
			buildHouse(parent, side * 36, centerZ + 22, side, rng, 0.75, true)
			buildBroadleaf(parent, side * 42, centerZ - 22, rng)
			buildCoconut(parent, side * 46, centerZ + 62, rng)
			buildBroadleaf(parent, side * 40, centerZ + 96, rng)
		elseif zone == "DongRuong" then
			buildField(parent, centerZ, side)
			buildCoconut(parent, side * 39, centerZ - 78, rng)
			buildCoconut(parent, side * 41, centerZ + 8, rng)
			if (chunkIndex + side) % 2 == 0 then
				buildHouse(parent, side * 37, centerZ + 66, side, rng, 0.7, true)
			else
				buildBroadleaf(parent, side * 40, centerZ + 64, rng)
			end
		elseif snowy then
			for i = 0, 4 do
				local z = centerZ - 100 + i * 48 + rng:NextNumber(-10, 10)
				buildPine(parent, side * rng:NextNumber(38, 60), z, rng, true)
			end
			if chunkIndex % 5 == 2 then
				buildHouse(parent, side * 40, centerZ + 4, side, rng, 0.35, false)
			end
		else
			buildHouse(parent, side * 38, centerZ - 70, side, rng, 0.3, chunkIndex % 2 == 0)
			buildHouse(parent, side * 38, centerZ - 40, side, rng, 0.3, false)
			buildBroadleaf(parent, side * 44, centerZ + 12, rng)
			buildHouse(parent, side * 37, centerZ + 62, side, rng, 0.5, true)
		end
	end
end

-- ===== Mặt tiền trạm =====

local STATION_LOOK = {
	{ Sign = rgb(178, 44, 36), Text = rgb(250, 240, 220), Wall = rgb(214, 206, 190), Roof = rgb(178, 44, 36), Light = rgb(255, 232, 196) },
	{ Sign = rgb(120, 34, 26), Text = rgb(250, 214, 120), Wall = rgb(206, 170, 104), Roof = rgb(122, 58, 44), Light = rgb(255, 188, 104) },
	{ Sign = rgb(72, 66, 58), Text = rgb(236, 190, 96), Wall = rgb(138, 122, 104), Roof = rgb(112, 84, 66), Light = rgb(240, 214, 160) },
	{ Sign = rgb(54, 74, 44), Text = rgb(240, 236, 214), Wall = rgb(118, 92, 64), Roof = rgb(74, 62, 48), Light = rgb(255, 214, 150) },
	{ Sign = rgb(26, 78, 116), Text = rgb(250, 226, 120), Wall = rgb(150, 162, 150), Roof = rgb(58, 104, 128), Light = rgb(255, 204, 128) },
	{ Sign = rgb(236, 196, 60), Text = rgb(34, 28, 22), Wall = rgb(168, 172, 170), Roof = rgb(96, 104, 112), Light = rgb(190, 226, 236) },
	{ Sign = rgb(64, 78, 92), Text = rgb(240, 236, 226), Wall = rgb(132, 140, 146), Roof = rgb(84, 94, 104), Light = rgb(255, 210, 150) },
	{ Sign = rgb(34, 104, 66), Text = rgb(244, 244, 226), Wall = rgb(206, 206, 194), Roof = rgb(34, 104, 66), Light = rgb(255, 236, 190) },
}

-- Phần nhà trạm: tường, cửa kính sáng, mái hiên, biển lớn quay về phía xe tới và biển nhỏ trên hiên
function RoadsideBuilder.BuildStationShell(parent: Instance, basePos: Vector3, themeIndex: number, stationName: string, km: number)
	local look = STATION_LOOK[themeIndex] or STATION_LOOK[1]

	block(parent, "StationPad", Vector3.new(26, 2, 56), CFrame.new(basePos + Vector3.new(0, -0.8, 0)), rgb(116, 112, 104), Enum.Material.Concrete, true)
	block(parent, "StationKerb", Vector3.new(0.6, 0.3, 56), CFrame.new(basePos + Vector3.new(-12.8, 0.25, 0)), Theme.COLOR.Sign)
	block(parent, "StationRoom", Vector3.new(12, 11, 26), CFrame.new(basePos + Vector3.new(6, 5.5, 0)), look.Wall, Enum.Material.Plaster, true)
	block(parent, "StationSkirting", Vector3.new(12.3, 1.6, 26.3), CFrame.new(basePos + Vector3.new(6, 1.0, 0)), look.Roof:Lerp(rgb(30, 26, 22), 0.4))
	block(parent, "StationCanopy", Vector3.new(22, 0.8, 30), CFrame.new(basePos + Vector3.new(-1, 11.5, 0)), look.Roof, Enum.Material.Metal, true)
	block(parent, "StationFascia", Vector3.new(0.4, 1.8, 30), CFrame.new(basePos + Vector3.new(-12.1, 11.6, 0)), look.Sign)
	for _, z in ipairs({ -13.8, 13.8 }) do
		block(parent, "StationPost", Vector3.new(0.7, 11, 0.7), CFrame.new(basePos + Vector3.new(-11.4, 5.6, z)), rgb(222, 214, 196), Enum.Material.Metal)
	end

	-- Cửa kính sáng đèn và cửa ra vào
	for _, z in ipairs({ -8.2, 8.2 }) do
		block(parent, "StationWindow", Vector3.new(0.3, 4.2, 6.6), CFrame.new(basePos + Vector3.new(-0.1, 5.4, z)), look.Light, Enum.Material.Neon)
		block(parent, "StationWindowBar", Vector3.new(0.4, 4.2, 0.24), CFrame.new(basePos + Vector3.new(-0.2, 5.4, z)), rgb(60, 52, 44))
		block(parent, "StationWindowSill", Vector3.new(0.7, 0.3, 7.2), CFrame.new(basePos + Vector3.new(-0.3, 3.2, z)), rgb(222, 214, 196))
	end
	block(parent, "StationDoor", Vector3.new(0.3, 7.0, 3.8), CFrame.new(basePos + Vector3.new(-0.1, 3.7, 0)), rgb(82, 62, 46), Enum.Material.Wood)

	local canopyLamp = block(parent, "StationBeacon", Vector3.new(0.9, 0.3, 20), CFrame.new(basePos + Vector3.new(-6.6, 10.9, 0)), look.Light, Enum.Material.Neon)
	glow(canopyLamp, look.Light, 2.2, 46)

	local fasciaSign = block(parent, "StationNameBoard", Vector3.new(0.3, 2.2, 15), CFrame.new(basePos + Vector3.new(-12.5, 12.6, 0)), look.Sign)
	Theme.PaintSign(fasciaSign, Enum.NormalId.Left, stationName, look.Text, look.Sign, 30)

	-- Biển trụ quay về phía xe tới, nhìn thấy từ xa để kịp phanh
	block(parent, "StationTotemPost", Vector3.new(0.8, 16, 0.8), CFrame.new(basePos + Vector3.new(-9.4, 8, 27)), rgb(90, 88, 84), Enum.Material.Metal)
	local totem = block(parent, "StationTotem", Vector3.new(11, 4.2, 0.5), CFrame.new(basePos + Vector3.new(-9.4, 16.6, 27)), look.Sign)
	Theme.PaintSign(totem, Enum.NormalId.Back, stationName, look.Text, look.Sign, 30)
	local kmBoard = block(parent, "StationKmBoard", Vector3.new(5, 1.9, 0.5), CFrame.new(basePos + Vector3.new(-9.4, 13.3, 27)), rgb(236, 232, 220))
	Theme.PaintSign(kmBoard, Enum.NormalId.Back, string.format("km %d", km), rgb(40, 34, 28), rgb(236, 232, 220), 30)
	glow(totem, look.Light, 1.0, 20)
end

-- Chi tiết riêng của từng trạm, đặt ngoài hàng đồ nhặt được và chỗ khách đứng
function RoadsideBuilder.BuildStationExtras(parent: Instance, basePos: Vector3, themeIndex: number)
	local function at(x: number, y: number, z: number): CFrame
		return CFrame.new(basePos + Vector3.new(x, y, z))
	end
	if themeIndex == 1 then
		for idx, z in ipairs({ -6, 6 }) do
			block(parent, "FuelPump_" .. tostring(idx), Vector3.new(2.0, 5.0, 2.4), at(-2.6, 2.7, z), rgb(178, 44, 36), Enum.Material.Metal, true)
			block(parent, "FuelPumpFace", Vector3.new(0.2, 1.3, 1.7), at(-3.65, 3.9, z), rgb(214, 236, 210), Enum.Material.Neon)
			block(parent, "FuelPumpCap", Vector3.new(2.3, 0.4, 2.7), at(-2.6, 5.4, z), rgb(240, 233, 219))
			block(parent, "FuelPumpHose", Vector3.new(0.24, 2.6, 0.24), at(-3.4, 2.4, z + 1.45), rgb(28, 26, 26))
		end
		for i = 0, 2 do
			block(parent, "OilDrum", Vector3.new(1.9, 2.8, 1.9), at(9 - i * 2.1, 1.6, -18), if i == 1 then rgb(58, 92, 116) else rgb(172, 104, 44), Enum.Material.Metal, true)
		end
	elseif themeIndex == 2 then
		for idx, z in ipairs({ -8, 0, 8 }) do
			local cloth = if idx == 2 then rgb(178, 44, 36) else rgb(58, 104, 128)
			block(parent, "PhoTable_" .. tostring(idx), Vector3.new(2.8, 0.2, 2.8), at(-3.0, 2.2, z), rgb(196, 200, 204), Enum.Material.Metal, true)
			block(parent, "PhoTableLeg", Vector3.new(0.5, 2, 0.5), at(-3.0, 1.2, z), rgb(120, 124, 128), Enum.Material.Metal)
			block(parent, "PhoStool", Vector3.new(1.1, 1.2, 1.1), at(-3.0, 0.8, z - 2.3), cloth)
			block(parent, "PhoStool", Vector3.new(1.1, 1.2, 1.1), at(-3.0, 0.8, z + 2.3), cloth)
			block(parent, "PhoBowl", Vector3.new(0.9, 0.34, 0.9), at(-3.0, 2.46, z), rgb(244, 240, 228))
			block(parent, "PhoLantern", Vector3.new(1.0, 1.3, 1.0), at(-9.4, 9.8, z), rgb(236, 74, 44), Enum.Material.Neon)
		end
		local pot = block(parent, "PhoPot", Vector3.new(2.4, 2.6, 2.4), at(-2.4, 1.5, -12), rgb(170, 176, 182), Enum.Material.Metal, true)
		local steam = Instance.new("ParticleEmitter")
		steam.Name = "WarmthSparks"
		steam.Rate = 5
		steam.Lifetime = NumberRange.new(1.4, 2.2)
		steam.Speed = NumberRange.new(1.4, 2.6)
		steam.SpreadAngle = Vector2.new(12, 12)
		steam.Size = NumberSequence.new(0.8, 2.6)
		steam.Transparency = NumberSequence.new(0.7, 1)
		steam.Color = ColorSequence.new(rgb(236, 236, 236))
		steam.Parent = pot
	elseif themeIndex == 3 then
		for i, spec in ipairs({
			{ 7.4, 4.1, -19.5, rgb(138, 74, 48) },
			{ 7.4, 12.1, -19.5, rgb(66, 96, 104) },
			{ 8.4, 4.1, 20.5, rgb(158, 118, 50) },
		}) do
			block(parent, "ScrapContainer_" .. tostring(i), Vector3.new(8, 8, 13), at(spec[1] :: number, spec[2] :: number, spec[3] :: number), spec[4] :: Color3, Enum.Material.CorrodedMetal, true)
		end
		for i = 0, 3 do
			block(parent, "ScrapTyre", Vector3.new(2.6, 0.9, 2.6), at(-2.4, 0.7 + i * 0.9, -11), rgb(34, 34, 36), Enum.Material.Rubber)
		end
	elseif themeIndex == 4 then
		for _, dx in ipairs({ -2.6, 2.6 }) do
			for _, dz in ipairs({ -2.6, 2.6 }) do
				block(parent, "TowerLeg", Vector3.new(0.8, 15, 0.8), at(7 + dx, 7.5, 20 + dz), rgb(98, 74, 48), Enum.Material.Wood)
			end
		end
		block(parent, "TowerCabin", Vector3.new(7.4, 5, 7.4), at(7, 17, 20), rgb(112, 84, 56), Enum.Material.WoodPlanks)
		block(parent, "TowerWindow", Vector3.new(7.6, 1.6, 4.4), at(7, 17.6, 20), rgb(255, 214, 150), Enum.Material.Neon)
		block(parent, "TowerRoof", Vector3.new(9.4, 0.7, 9.4), at(7, 20, 20), rgb(222, 232, 242), Enum.Material.Snow)
	elseif themeIndex == 5 then
		for idx, z in ipairs({ -20, 23 }) do
			local cloth = if idx == 1 then rgb(178, 44, 36) else rgb(34, 104, 140)
			block(parent, "MarketStall_" .. tostring(idx), Vector3.new(4.6, 2.4, 7.6), at(1.8, 1.4, z), rgb(112, 82, 54), Enum.Material.WoodPlanks, true)
			for s = 0, 3 do
				block(parent, "MarketAwning", Vector3.new(6, 0.24, 2.1), at(1.8, 6.2, z - 3.15 + s * 2.1) * CFrame.Angles(0, 0, math.rad(8)), if s % 2 == 0 then cloth else rgb(240, 233, 219), Enum.Material.Fabric)
			end
			for s = -1, 1 do
				block(parent, "MarketGoods", Vector3.new(2.6, 0.9, 1.6), at(1.4, 3.0, z + s * 2.3), if s == 0 then rgb(214, 126, 44) else rgb(108, 142, 62), Enum.Material.Grass)
			end
		end
		for i = -3, 3 do
			local bulb = block(parent, "MarketBulb", Vector3.new(0.5, 0.6, 0.5), at(-8.6, 9.7 - math.abs(i) * -0.12, i * 4), rgb(255, 204, 128), Enum.Material.Neon)
			if i == 0 then
				glow(bulb, rgb(255, 196, 110), 1.4, 30)
			end
		end
	elseif themeIndex == 6 then
		for idx, z in ipairs({ -20, 21 }) do
			block(parent, "Transformer_" .. tostring(idx), Vector3.new(5, 6, 6), at(5, 3.2, z), rgb(116, 128, 130), Enum.Material.Metal, true)
			for s = -1, 1 do
				block(parent, "TransformerCoil", Vector3.new(0.9, 3.2, 0.9), at(5, 7.8, z + s * 1.8), rgb(168, 84, 56))
				block(parent, "TransformerTip", Vector3.new(0.6, 0.6, 0.6), at(5, 9.7, z + s * 1.8), rgb(150, 214, 240), Enum.Material.Neon)
			end
			local warn = block(parent, "HighVoltageSign", Vector3.new(0.2, 1.8, 3.6), at(2.4, 3.6, z), rgb(236, 196, 60))
			Theme.PaintSign(warn, Enum.NormalId.Left, "Điện cao thế", rgb(34, 28, 22), rgb(236, 196, 60), 34)
		end
	elseif themeIndex == 7 then
		block(parent, "WarehouseHall", Vector3.new(11, 12, 15), at(6.8, 6, -21.5), rgb(96, 108, 118), Enum.Material.CorrodedMetal, true)
		block(parent, "WarehouseDoor", Vector3.new(0.3, 7.4, 8), at(1.2, 3.8, -21.5), rgb(178, 112, 44), Enum.Material.DiamondPlate)
		for i = 0, 2 do
			block(parent, "WarehouseCrate", Vector3.new(2.6, 2.4, 2.6), at(9.6, 1.4, 16.6 + i * 2.9), rgb(140, 104, 66), Enum.Material.WoodPlanks, true)
		end
		block(parent, "WarmthBarrel", Vector3.new(2.4, 3.2, 2.4), at(-6.4, 1.8, 23.6), rgb(84, 58, 44), Enum.Material.CorrodedMetal, true)
		local ember = block(parent, "WarmthBarrelEmber", Vector3.new(1.9, 0.5, 1.9), at(-6.4, 3.5, 23.6), rgb(255, 130, 40), Enum.Material.Neon)
		glow(ember, rgb(255, 145, 65), 2, 34)
		local sparks = Instance.new("ParticleEmitter")
		sparks.Name = "WarmthSparks"
		sparks.Color = ColorSequence.new(rgb(255, 185, 70), rgb(255, 85, 35))
		sparks.Size = NumberSequence.new(0.32, 0.05)
		sparks.Lifetime = NumberRange.new(0.7, 1.2)
		sparks.Rate = 6
		sparks.Speed = NumberRange.new(3, 6)
		sparks.SpreadAngle = Vector2.new(20, 20)
		sparks.Parent = ember
	end
end

-- Cổng trạm thu phí chắn ngang đường ở km 80
function RoadsideBuilder.BuildTollGate(parent: Instance, centerZ: number)
	local green = rgb(34, 104, 66)
	local bone = rgb(236, 232, 220)
	for _, side in ipairs({ -1, 1 }) do
		block(parent, "TollPillar", Vector3.new(3, 15, 5), CFrame.new(side * 25, 7.5, centerZ), bone, Enum.Material.Concrete, true)
		block(parent, "TollPillarBand", Vector3.new(3.2, 1.6, 5.2), CFrame.new(side * 25, 2.6, centerZ), green)
		local booth = block(parent, "TollBooth", Vector3.new(4.4, 6.4, 7), CFrame.new(side * 27.6, 3.2, centerZ + 9), bone, Enum.Material.Plaster, true)
		booth.CanCollide = true
		block(parent, "TollBoothWindow", Vector3.new(4.6, 2.2, 4.4), CFrame.new(side * 27.6, 4.2, centerZ + 9), rgb(255, 224, 160), Enum.Material.Neon)
	end
	block(parent, "TollRoof", Vector3.new(58, 1.6, 14), CFrame.new(0, 15.8, centerZ), green, Enum.Material.Metal)
	block(parent, "TollRoofEdge", Vector3.new(58, 0.5, 0.4), CFrame.new(0, 15.0, centerZ + 7.1), rgb(255, 224, 160), Enum.Material.Neon)
	local board = block(parent, "TollBoard", Vector3.new(30, 4, 0.6), CFrame.new(0, 18.8, centerZ + 6.4), green)
	Theme.PaintSign(board, Enum.NormalId.Back, "Trạm thu phí km 80", rgb(244, 244, 226), green, 24)
	for _, x in ipairs({ -14, 0, 14 }) do
		local lamp = block(parent, "TollLamp", Vector3.new(5, 0.3, 1.2), CFrame.new(x, 14.8, centerZ), rgb(255, 236, 190), Enum.Material.Neon)
		if x ~= 0 then
			glow(lamp, rgb(255, 230, 180), 1.8, 38)
		end
	end
end

return RoadsideBuilder
