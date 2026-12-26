--!strict
-- Bảng Xếp Hạng Toàn Cầu 3D tại Bến Xuất Phát (OrderedDataStore, tối ưu Mobile, Shadows = false)

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local DataManager = require(script.Parent:WaitForChild("DataManager"))

local LeaderboardManager = {}

local IS_STUDIO = RunService:IsStudio()
local ORDERED_STORE_NAME = "NightBus_TopDistance_v1"
local SPEEDRUN_STORE_NAME = "NightBus_Fastest80KM_v1"
local EFFECTIVE_ORDERED_NAME = if IS_STUDIO then ORDERED_STORE_NAME .. "_STUDIO" else ORDERED_STORE_NAME
local EFFECTIVE_SPEEDRUN_NAME = if IS_STUDIO then SPEEDRUN_STORE_NAME .. "_STUDIO" else SPEEDRUN_STORE_NAME
local REFRESH_INTERVAL_SEC = 60
local MAX_ROWS = 8

local topDistanceStore: OrderedDataStore? = nil
local speedrunStore: OrderedDataStore? = nil
pcall(function()
	topDistanceStore = DataStoreService:GetOrderedDataStore(EFFECTIVE_ORDERED_NAME)
end)
pcall(function()
	speedrunStore = DataStoreService:GetOrderedDataStore(EFFECTIVE_SPEEDRUN_NAME)
end)

local rowLabels: { TextLabel } = {}
local speedrunRowLabels: { TextLabel } = {}
local nameCache: { [number]: string } = {}
local nameCacheCount = 0
local initialized = false

local function formatClockTime(totalSec: number): string
	local secs = math.max(0, math.floor(totalSec))
	return string.format("%02d:%02d", math.floor(secs / 60), secs % 60)
end

local function cacheDisplayName(userId: number, displayName: string)
	if not nameCache[userId] then
		if nameCacheCount >= 200 then
			table.clear(nameCache)
			nameCacheCount = 0
		end
		nameCacheCount += 1
	end
	nameCache[userId] = displayName
end

local function resolveUsername(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local online = Players:GetPlayerByUserId(userId)
	if online then
		cacheDisplayName(userId, online.DisplayName)
		return online.DisplayName
	end
	local ok, uname = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and typeof(uname) == "string" and #uname > 0 then
		cacheDisplayName(userId, uname)
		return uname
	end
	return "Tài Xế #" .. tostring(userId)
end

local function buildBoardInDepot()
	local depot = Workspace:FindFirstChild("StartDepot")
	if not depot then
		return
	end
	local existing = depot:FindFirstChild("GlobalLeaderboardBoard")
	if existing then
		existing:Destroy()
	end

	local board = Instance.new("Part")
	board.Name = "GlobalLeaderboardBoard"
	board.Anchored = true
	board.CanCollide = true
	board.CastShadow = false
	board.Material = Enum.Material.Metal
	board.Color = Color3.fromRGB(28, 32, 42)
	board.Size = Vector3.new(0.8, 10.2, 13.5)
	board.Position = Vector3.new(33.5, 6.2, 4)
	board.Parent = depot

	local gui = Instance.new("SurfaceGui")
	gui.Name = "LeaderboardSurfaceGui"
	gui.Face = Enum.NormalId.Left
	gui.LightInfluence = 0
	gui.Brightness = 1.4
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = board

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local title = Instance.new("TextLabel")
	title.Position = UDim2.fromOffset(12, 8)
	title.Size = UDim2.new(1, -24, 0, 44)
	title.BackgroundColor3 = Color3.fromRGB(32, 44, 68)
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(255, 220, 95)
	title.Text = "BẢNG VÀNG TÀI XẾ XA NHẤT (TOP KM)"
	title.Parent = bg

	table.clear(rowLabels)
	for rank = 1, MAX_ROWS do
		local row = Instance.new("TextLabel")
		row.Position = UDim2.fromOffset(14, 58 + (rank - 1) * 41)
		row.Size = UDim2.new(1, -28, 0, 35)
		row.BackgroundColor3 = if rank % 2 == 0 then Color3.fromRGB(24, 29, 42) else Color3.fromRGB(20, 24, 36)
		row.BorderSizePixel = 0
		row.Font = Enum.Font.GothamBold
		row.TextSize = 20
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = if rank == 1
			then Color3.fromRGB(255, 215, 75)
			elseif rank <= 3 then Color3.fromRGB(130, 230, 255)
			else Color3.fromRGB(220, 228, 240)
		row.Text = string.format("  #%d  -  Chưa có dữ liệu", rank)
		row.Parent = bg
		table.insert(rowLabels, row)
	end

	-- Bảng 2: Top Tốc Độ Speedrun 80 KM đặt gọn ngay cạnh bảng Top KM trên sân ga StartDepot
	local existingSpeed = depot:FindFirstChild("GlobalSpeedrunBoard")
	if existingSpeed then
		existingSpeed:Destroy()
	end

	local speedBoard = Instance.new("Part")
	speedBoard.Name = "GlobalSpeedrunBoard"
	speedBoard.Anchored = true
	speedBoard.CanCollide = true
	speedBoard.CastShadow = false
	speedBoard.Material = Enum.Material.Metal
	speedBoard.Color = Color3.fromRGB(28, 32, 42)
	speedBoard.Size = Vector3.new(0.8, 10.2, 12.0)
	speedBoard.Position = Vector3.new(33.5, 6.2, -9.8)
	speedBoard.Parent = depot

	local speedGui = Instance.new("SurfaceGui")
	speedGui.Name = "SpeedrunSurfaceGui"
	speedGui.Face = Enum.NormalId.Left
	speedGui.LightInfluence = 0
	speedGui.Brightness = 1.4
	speedGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	speedGui.PixelsPerStud = 40
	speedGui.Parent = speedBoard

	local speedBg = Instance.new("Frame")
	speedBg.Size = UDim2.fromScale(1, 1)
	speedBg.BackgroundColor3 = Color3.fromRGB(16, 22, 30)
	speedBg.BorderSizePixel = 0
	speedBg.Parent = speedGui

	local speedTitle = Instance.new("TextLabel")
	speedTitle.Position = UDim2.fromOffset(12, 8)
	speedTitle.Size = UDim2.new(1, -24, 0, 44)
	speedTitle.BackgroundColor3 = Color3.fromRGB(28, 62, 54)
	speedTitle.Font = Enum.Font.GothamBlack
	speedTitle.TextScaled = true
	speedTitle.TextColor3 = Color3.fromRGB(115, 250, 170)
	speedTitle.Text = "BẢNG VÀNG SPEEDRUN 80 KM (NHANH NHẤT)"
	speedTitle.Parent = speedBg

	table.clear(speedrunRowLabels)
	for rank = 1, MAX_ROWS do
		local row = Instance.new("TextLabel")
		row.Position = UDim2.fromOffset(14, 58 + (rank - 1) * 41)
		row.Size = UDim2.new(1, -28, 0, 35)
		row.BackgroundColor3 = if rank % 2 == 0 then Color3.fromRGB(22, 32, 40) else Color3.fromRGB(18, 26, 34)
		row.BorderSizePixel = 0
		row.Font = Enum.Font.GothamBold
		row.TextSize = 20
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = if rank == 1
			then Color3.fromRGB(115, 250, 165)
			elseif rank <= 3 then Color3.fromRGB(130, 235, 255)
			else Color3.fromRGB(220, 228, 240)
		row.Text = string.format("  #%d  -  Chưa có dữ liệu", rank)
		row.Parent = speedBg
		table.insert(speedrunRowLabels, row)
	end
end

local function renderRows(entries: { { Name: string, Km: number } })
	for rank = 1, MAX_ROWS do
		local lbl = rowLabels[rank]
		if lbl then
			local item = entries[rank]
			if item then
				lbl.Text = string.format("  #%d  %s  |  %.1f KM", rank, item.Name, item.Km)
			else
				lbl.Text = string.format("  #%d  -", rank)
			end
		end
	end
end

local function renderSpeedrunRows(entries: { { Name: string, Sec: number } })
	for rank = 1, MAX_ROWS do
		local lbl = speedrunRowLabels[rank]
		if lbl then
			local item = entries[rank]
			if item then
				lbl.Text = string.format("  #%d  %s  |  %s", rank, item.Name, formatClockTime(item.Sec))
			else
				lbl.Text = string.format("  #%d  -", rank)
			end
		end
	end
end

function LeaderboardManager.RecordPlayerSpeedrun(player: Player, victoryTimeSec: number)
	if victoryTimeSec <= 1 or player.UserId <= 0 then
		return
	end
	if RunService:IsStudio() or not speedrunStore then
		return
	end
	local storeRef = speedrunStore :: OrderedDataStore
	local encodedSec = math.max(1, math.floor(victoryTimeSec + 0.5))
	local key = "U_" .. tostring(player.UserId)
	task.spawn(function()
		pcall(function()
			storeRef:UpdateAsync(key, function(oldVal: number?): (number, { number }?, {}?)
				local prev = tonumber(oldVal) or 0
				if prev <= 0 or encodedSec < prev then
					return encodedSec, nil, nil
				end
				return prev, nil, nil
			end)
		end)
	end)
end

function LeaderboardManager.RecordPlayerBest(player: Player, bestKm: number)
	if bestKm <= 0 or player.UserId <= 0 then
		return
	end
	if RunService:IsStudio() or not topDistanceStore then
		return
	end
	local storeRef = topDistanceStore :: OrderedDataStore
	local encodedScore = math.floor(bestKm * 10 + 0.5)
	local key = "U_" .. tostring(player.UserId)
	task.spawn(function()
		pcall(function()
			storeRef:UpdateAsync(key, function(oldVal: number?): (number, { number }?, {}?)
				local prev = tonumber(oldVal) or 0
				if encodedScore > prev then
					return encodedScore, nil, nil
				end
				return prev, nil, nil
			end)
		end)
	end)
end

function LeaderboardManager.RefreshBoard()
	if #rowLabels == 0 then
		return
	end
	local entries: { { Name: string, Km: number } } = {}

	if topDistanceStore and not RunService:IsStudio() then
		local storeRef = topDistanceStore
		local ok, pages = pcall(function()
			return storeRef:GetSortedAsync(false, MAX_ROWS)
		end)
		if ok and pages then
			local okPage, pageData = pcall(function()
				return pages:GetCurrentPage()
			end)
			if okPage and type(pageData) == "table" then
				for _, row in ipairs(pageData) do
					local rawKey = tostring(row.key or "")
					local uid = tonumber(string.match(rawKey, "%d+"))
					local score = tonumber(row.value) or 0
					if uid and score > 0 then
						table.insert(entries, {
							Name = resolveUsername(uid),
							Km = score / 10,
						})
					end
				end
			end
		end
	end

	-- Fallback trong Studio hoặc khi bảng toàn cầu chưa có bản ghi: hiện dữ liệu thực trong phòng
	if #entries == 0 then
		for _, plr in ipairs(Players:GetPlayers()) do
			local prof = DataManager.GetProfile(plr)
			if prof and prof.BestDistanceKm > 0 then
				table.insert(entries, {
					Name = plr.DisplayName,
					Km = prof.BestDistanceKm,
				})
			end
		end
		table.sort(entries, function(a: { Name: string, Km: number }, b: { Name: string, Km: number })
			return a.Km > b.Km
		end)
	end

	renderRows(entries)

	-- Đồng bộ bảng Top Speedrun 80 KM (thời gian càng nhỏ xếp càng cao)
	if #speedrunRowLabels > 0 then
		local speedEntries: { { Name: string, Sec: number } } = {}
		if speedrunStore and not RunService:IsStudio() then
			local storeRef = speedrunStore
			local ok, pages = pcall(function()
				return storeRef:GetSortedAsync(true, MAX_ROWS)
			end)
			if ok and pages then
				local okPage, pageData = pcall(function()
					return pages:GetCurrentPage()
				end)
				if okPage and type(pageData) == "table" then
					for _, row in ipairs(pageData) do
						local rawKey = tostring(row.key or "")
						local uid = tonumber(string.match(rawKey, "%d+"))
						local sec = tonumber(row.value) or 0
						if uid and sec > 0 then
							table.insert(speedEntries, {
								Name = resolveUsername(uid),
								Sec = sec,
							})
						end
					end
				end
			end
		end

		if #speedEntries == 0 then
			for _, plr in ipairs(Players:GetPlayers()) do
				local prof = DataManager.GetProfile(plr)
				if prof and prof.BestVictoryTimeSec > 0 then
					table.insert(speedEntries, {
						Name = plr.DisplayName,
						Sec = prof.BestVictoryTimeSec,
					})
				end
			end
			table.sort(speedEntries, function(a: { Name: string, Sec: number }, b: { Name: string, Sec: number })
				return a.Sec < b.Sec
			end)
		end

		renderSpeedrunRows(speedEntries)
	end
end

function LeaderboardManager.Init()
	if initialized then
		return
	end
	initialized = true
	buildBoardInDepot()
	task.spawn(function()
		task.wait(1.5)
		while initialized do
			LeaderboardManager.RefreshBoard()
			task.wait(REFRESH_INTERVAL_SEC)
		end
	end)
end

return LeaderboardManager
