--!strict
-- Giao diện trong chuyến xe (phiên bản 2.0)
-- Trên cùng là dải lộ trình, bên trái là bốn vạch đồng hồ và ba ô đồ, dưới là phụ đề lời khách và nút bấm.
-- Mọi thứ còn lại nằm trong "Sổ xe", mở ra khi cần.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig"))
local PassengerConfig = require(Shared:WaitForChild("PassengerConfig"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))
local Theme = require(Shared:WaitForChild("Theme"))

local COLOR = Theme.COLOR
local FONT = Theme.FONT

type Props = { [string]: any }

-- ===== Dựng khung =====

local function make(className: string, props: Props, parent: Instance?): any
	local inst: any = Instance.new(className :: any)
	if inst:IsA("GuiObject") then
		inst.BorderSizePixel = 0
	end
	if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
		inst.Font = FONT.Body
		inst.TextSize = 16
		inst.TextColor3 = COLOR.Bone
	end
	if inst:IsA("TextLabel") then
		inst.BackgroundTransparency = 1
		inst.TextXAlignment = Enum.TextXAlignment.Left
	end
	if inst:IsA("TextButton") then
		inst.AutoButtonColor = true
	end
	for key, value in pairs(props) do
		inst[key] = value
	end
	inst.Parent = parent
	return inst
end

local function round(parent: Instance, radius: number)
	make("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

local function pad(parent: Instance, x: number, y: number)
	make("UIPadding", {
		PaddingLeft = UDim.new(0, x),
		PaddingRight = UDim.new(0, x),
		PaddingTop = UDim.new(0, y),
		PaddingBottom = UDim.new(0, y),
	}, parent)
end

local function stack(parent: Instance, gap: number, horizontal: boolean?): any
	return make("UIListLayout", {
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		HorizontalAlignment = Enum.HorizontalAlignment.Left,
		VerticalAlignment = Enum.VerticalAlignment.Top,
	}, parent)
end

local function formatClockTime(totalSec: number): string
	local secs = math.max(0, math.floor(totalSec))
	return string.format("%d:%02d", math.floor(secs / 60), secs % 60)
end

local function formatKm(km: number): string
	return (string.gsub(string.format("%.1f", km), "%.", ","))
end

local screenGui = make("ScreenGui", {
	Name = "NightBusHUD",
	ResetOnSpawn = false,
	IgnoreGuiInset = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, playerGui)

local uiScale = make("UIScale", {}, screenGui)

-- Điện thoại giữ nguyên cỡ chữ thật, chỉ phóng to trên màn hình lớn
local layoutCallbacks: { (number, number) -> () } = {}
local viewW, viewH = 1280, 720

local function refreshLayout()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local vp = cam.ViewportSize
	local scale = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 1, 1.6)
	uiScale.Scale = scale
	viewW, viewH = vp.X / scale, (vp.Y - 58) / scale
	for _, callback in ipairs(layoutCallbacks) do
		callback(viewW, viewH)
	end
end

local cameraConn: RBXScriptConnection? = nil
local function bindCameraViewport()
	if cameraConn then
		cameraConn:Disconnect()
		cameraConn = nil
	end
	local cam = Workspace.CurrentCamera
	if cam then
		refreshLayout()
		cameraConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(refreshLayout)
	end
end
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCameraViewport)

local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local function keyHint(label: string, key: string): string
	return if isTouch then label else (label .. "  " .. key)
end

local function motionOk(): boolean
	return not GuiService.ReducedMotionEnabled
end

-- ===== Dải lộ trình =====

local STATION_COUNT = #GameConfig.STATION_THEMES

local routeBox = make("Frame", {
	Name = "RouteStrip",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 4),
	Size = UDim2.fromOffset(460, 54),
	BackgroundColor3 = COLOR.Ink,
	BackgroundTransparency = 0.22,
}, screenGui)
round(routeBox, 6)

local routeLine = make("Frame", {
	Name = "RouteLine",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.fromOffset(18, 15),
	Size = UDim2.new(1, -36, 0, 2),
	BackgroundColor3 = COLOR.BoneDim,
	BackgroundTransparency = 0.45,
}, routeBox)

local routeFill = make("Frame", {
	Name = "RouteDone",
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = COLOR.Sign,
	ZIndex = 2,
}, routeLine)

local stopDots: { any } = {}
for idx = 0, STATION_COUNT do
	local dot = make("Frame", {
		Name = "Stop_" .. tostring(idx),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(idx / STATION_COUNT, 0.5),
		Size = UDim2.fromOffset(8, 8),
		BackgroundColor3 = COLOR.Ink,
		ZIndex = 3,
	}, routeLine)
	round(dot, 4)
	make("UIStroke", { Color = COLOR.BoneDim, Thickness = 1.5 }, dot)
	stopDots[idx] = dot
end

-- Hình chiếc xe nhỏ chạy trên dải lộ trình
local busMark = make("Frame", {
	Name = "BusMark",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0, 0.5),
	Size = UDim2.fromOffset(24, 13),
	BackgroundColor3 = COLOR.Sign,
	ZIndex = 5,
}, routeLine)
round(busMark, 3)
make("Frame", {
	Position = UDim2.fromOffset(0, 8),
	Size = UDim2.new(1, 0, 0, 2),
	BackgroundColor3 = COLOR.Coach,
	ZIndex = 6,
}, busMark)
for winIdx = 0, 2 do
	make("Frame", {
		Position = UDim2.fromOffset(3 + winIdx * 6, 3),
		Size = UDim2.fromOffset(5, 4),
		BackgroundColor3 = COLOR.Ink,
		ZIndex = 6,
	}, busMark)
end
for _, wheelX in ipairs({ 4, 16 }) do
	local wheel = make("Frame", {
		Position = UDim2.fromOffset(wheelX, 10),
		Size = UDim2.fromOffset(5, 5),
		BackgroundColor3 = COLOR.Ink,
		ZIndex = 7,
	}, busMark)
	round(wheel, 3)
end

local routeText = make("TextLabel", {
	Name = "NextStop",
	Position = UDim2.fromOffset(14, 25),
	Size = UDim2.new(1, -28, 0, 24),
	Font = FONT.BodyStrong,
	TextSize = 17,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextTruncate = Enum.TextTruncate.AtEnd,
	Text = "Bến xe Sương Đêm",
}, routeBox)

-- ===== Đồng hồ xe =====

local leftColumn = make("Frame", {
	Name = "BusGauges",
	Position = UDim2.fromOffset(12, 4),
	Size = UDim2.fromOffset(168, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
}, screenGui)
stack(leftColumn, 6)

local speedRow = make("Frame", {
	Size = UDim2.new(1, 0, 0, 30),
	BackgroundTransparency = 1,
	LayoutOrder = 1,
}, leftColumn)
local speedValue = make("TextLabel", {
	Name = "SpeedValue",
	Size = UDim2.fromOffset(38, 30),
	Font = FONT.Sign,
	TextSize = 30,
	TextStrokeTransparency = 0.6,
	TextStrokeColor3 = COLOR.Ink,
	Text = "0",
}, speedRow)
local speedUnit = make("TextLabel", {
	Name = "SpeedUnit",
	Position = UDim2.fromOffset(44, 8),
	Size = UDim2.new(1, -44, 0, 20),
	Font = FONT.BodyStrong,
	TextSize = 15,
	TextColor3 = COLOR.Bone,
	TextStrokeTransparency = 0.6,
	TextStrokeColor3 = COLOR.Ink,
	Text = "km/giờ",
}, speedRow)

type GaugeUI = { Label: any, Value: any, Fill: any, Row: any }

local gaugePanel = make("Frame", {
	Name = "GaugePanel",
	Size = UDim2.new(1, 0, 0, 90),
	BackgroundColor3 = COLOR.Ink,
	BackgroundTransparency = 0.22,
	LayoutOrder = 2,
}, leftColumn)
round(gaugePanel, 6)

local function makeGauge(index: number, name: string): GaugeUI
	local row = make("Frame", {
		Name = "Gauge_" .. tostring(index),
		Position = UDim2.fromOffset(10, 5 + (index - 1) * 20),
		Size = UDim2.new(1, -20, 0, 20),
		BackgroundTransparency = 1,
	}, gaugePanel)
	local label = make("TextLabel", {
		Size = UDim2.new(0, 46, 1, 0),
		TextSize = 15,
		Text = name,
	}, row)
	local track = make("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 48, 0.5, 1),
		Size = UDim2.new(1, -82, 0, 5),
		BackgroundColor3 = COLOR.InkLine,
	}, row)
	round(track, 2)
	local fill = make("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = COLOR.Bone,
	}, track)
	round(fill, 2)
	local value = make("TextLabel", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 30, 1, 0),
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "100",
	}, row)
	return { Label = label, Value = value, Fill = fill, Row = row }
end

local fuelGauge = makeGauge(1, "Xăng")
local batteryGauge = makeGauge(2, "Điện")
local windowGauge = makeGauge(3, "Kính")
local hullGauge = makeGauge(4, "Khung")

local function setGauge(ui: GaugeUI, value: number, maxValue: number, lowRatio: number): boolean
	local ratio = math.clamp(value / math.max(1, maxValue), 0, 1)
	local low = ratio < lowRatio
	ui.Fill.Size = UDim2.fromScale(ratio, 1)
	ui.Value.Text = tostring(math.floor(value))
	ui.Fill.BackgroundColor3 = if low then COLOR.Danger else COLOR.Bone
	ui.Label.TextColor3 = if low then COLOR.Danger else COLOR.Bone
	ui.Value.TextColor3 = if low then COLOR.Danger else COLOR.Bone
	ui.Label.Font = if low then FONT.BodyBold else FONT.Body
	return low
end

-- ===== Ba ô đồ đang mang =====

-- Vẽ món đồ bằng vài khối đơn giản để nhìn là nhận ra ngay
local function drawItem(parent: Instance, itemId: string)
	local function bit(x: number, y: number, w: number, h: number, color: Color3, corner: number?): any
		local f = make("Frame", {
			Name = "ItemArt",
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, h),
			BackgroundColor3 = color,
			ZIndex = 3,
		}, parent)
		if corner then
			round(f, corner)
		end
		return f
	end
	if itemId == "FuelCan" then
		bit(14, 7, 12, 4, Color3.fromRGB(120, 30, 24), 2)
		bit(27, 6, 5, 7, Color3.fromRGB(240, 196, 70), 1)
		bit(10, 11, 24, 25, Color3.fromRGB(212, 62, 46), 4)
		bit(15, 17, 14, 3, Color3.fromRGB(150, 38, 28), 1)
		bit(15, 23, 14, 3, Color3.fromRGB(150, 38, 28), 1)
	elseif itemId == "BatteryCell" then
		bit(12, 9, 6, 5, Color3.fromRGB(206, 206, 200), 1)
		bit(26, 9, 6, 5, Color3.fromRGB(206, 206, 200), 1)
		bit(8, 14, 28, 21, Color3.fromRGB(52, 122, 176), 3)
		bit(8, 27, 28, 3, Color3.fromRGB(240, 233, 219))
		bit(12, 20, 6, 2, Color3.fromRGB(240, 233, 219))
		bit(26, 20, 6, 2, Color3.fromRGB(240, 233, 219))
		bit(28, 18, 2, 6, Color3.fromRGB(240, 233, 219))
	elseif itemId == "ScrapMetal" then
		local plate = bit(7, 14, 30, 16, Color3.fromRGB(150, 158, 164), 1)
		plate.Rotation = -12
		for _, spot in ipairs({ { 11, 20 }, { 29, 16 }, { 14, 28 }, { 31, 24 } }) do
			bit(spot[1], spot[2], 3, 3, Color3.fromRGB(84, 90, 96), 2)
		end
	elseif itemId == "Medkit" then
		bit(16, 8, 12, 5, Color3.fromRGB(150, 146, 136), 2)
		bit(8, 12, 28, 23, Color3.fromRGB(240, 233, 219), 3)
		bit(19, 16, 6, 15, Color3.fromRGB(200, 54, 44))
		bit(14, 20, 16, 6, Color3.fromRGB(200, 54, 44))
	else
		bit(8, 12, 28, 7, COLOR.Ticket, 1)
		bit(8, 21, 28, 7, COLOR.Ticket, 1)
		bit(8, 30, 28, 5, COLOR.Ticket, 1)
	end
end

local bagRow = make("Frame", {
	Name = "BagSlots",
	Size = UDim2.new(1, 0, 0, 44),
	BackgroundTransparency = 1,
	LayoutOrder = 3,
}, leftColumn)
stack(bagRow, 6, true)

local bagSlots: { any } = {}
for idx = 1, 5 do
	local slot = make("Frame", {
		Name = "BagSlot_" .. tostring(idx),
		Size = UDim2.fromOffset(44, 44),
		BackgroundColor3 = COLOR.Ink,
		BackgroundTransparency = 0.35,
		LayoutOrder = idx,
		Visible = idx <= 3,
	}, bagRow)
	round(slot, 5)
	bagSlots[idx] = slot
end

local function refreshBag(items: { string })
	for idx, slot in ipairs(bagSlots) do
		for _, child in ipairs(slot:GetChildren()) do
			if child.Name == "ItemArt" then
				child:Destroy()
			end
		end
		local itemId = items[idx]
		slot.Visible = idx <= 3 or itemId ~= nil
		slot.BackgroundTransparency = if itemId then 0.12 else 0.45
		if itemId then
			drawItem(slot, itemId)
		end
	end
end

-- ===== Bên phải: khách trên xe và đồng đội =====

local rightColumn = make("Frame", {
	Name = "RightColumn",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -12, 0, 4),
	Size = UDim2.fromOffset(176, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
}, screenGui)
local rightStack = stack(rightColumn, 6)
rightStack.HorizontalAlignment = Enum.HorizontalAlignment.Right

local ridersPanel = make("Frame", {
	Name = "RidersPanel",
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = COLOR.Ink,
	BackgroundTransparency = 0.22,
	Visible = false,
	LayoutOrder = 1,
}, rightColumn)
round(ridersPanel, 6)
pad(ridersPanel, 10, 6)
stack(ridersPanel, 1)
make("TextLabel", {
	Size = UDim2.new(1, 0, 0, 18),
	TextSize = 14,
	TextColor3 = COLOR.BoneDim,
	Text = "Khách trên xe",
}, ridersPanel)

local riderRows: { any } = {}
for idx = 1, PassengerConfig.SEATS do
	riderRows[idx] = make("TextLabel", {
		Name = "Rider_" .. tostring(idx),
		Size = UDim2.new(1, 0, 0, 20),
		TextSize = 15,
		TextTruncate = Enum.TextTruncate.AtEnd,
		LayoutOrder = idx + 1,
		Visible = false,
		Text = "",
	}, ridersPanel)
end

type SquadRowUI = { Row: any, NameLabel: any, HpFill: any }

local squadPanel = make("Frame", {
	Name = "SquadStatusPanel",
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = COLOR.Ink,
	BackgroundTransparency = 0.22,
	Visible = false,
	LayoutOrder = 2,
}, rightColumn)
round(squadPanel, 6)
pad(squadPanel, 10, 6)
stack(squadPanel, 4)

local squadRows: { SquadRowUI } = {}
for rowIdx = 1, 4 do
	local row = make("Frame", {
		Name = "SquadRow_" .. tostring(rowIdx),
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundTransparency = 1,
		LayoutOrder = rowIdx,
		Visible = false,
	}, squadPanel)
	local nameLbl = make("TextLabel", {
		Size = UDim2.new(1, 0, 0, 18),
		TextSize = 15,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "",
	}, row)
	local track = make("Frame", {
		Position = UDim2.fromOffset(0, 20),
		Size = UDim2.new(1, 0, 0, 3),
		BackgroundColor3 = COLOR.InkLine,
	}, row)
	local fill = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLOR.Bone }, track)
	table.insert(squadRows, { Row = row, NameLabel = nameLbl, HpFill = fill })
end

-- ===== Thông báo và phụ đề =====

local bannerLabel = make("TextLabel", {
	Name = "Notice",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 64),
	Size = UDim2.fromOffset(420, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = COLOR.Ink,
	BackgroundTransparency = 0.22,
	Font = FONT.BodyStrong,
	TextSize = 16,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Center,
	Visible = false,
	Text = "",
}, screenGui)
round(bannerLabel, 6)
pad(bannerLabel, 12, 6)

local talkBox = make("Frame", {
	Name = "PassengerSubtitle",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -72),
	Size = UDim2.fromOffset(480, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = COLOR.Ink,
	BackgroundTransparency = 0.12,
	Visible = false,
}, screenGui)
round(talkBox, 6)
pad(talkBox, 16, 8)
stack(talkBox, 0)
local talkName = make("TextLabel", {
	Size = UDim2.new(1, 0, 0, 20),
	Font = FONT.BodyBold,
	TextSize = 16,
	TextColor3 = COLOR.Sign,
	LayoutOrder = 1,
	Text = "",
}, talkBox)
local talkText = make("TextLabel", {
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	TextSize = 20,
	TextWrapped = true,
	LayoutOrder = 2,
	Text = "",
}, talkBox)

-- ===== Hàng nút bấm =====

local controlRemote = RemotesInit.GetEvent("ToggleBusControl")
local pingRemote = RemotesInit.GetEvent("QuickPingRequest")
local recallRemote = RemotesInit.GetEvent("RecallToBusRequest")

local actionRow = make("Frame", {
	Name = "ActionRow",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -12),
	Size = UDim2.fromOffset(470, 48),
	BackgroundTransparency = 1,
}, screenGui)
local actionStack = stack(actionRow, 6, true)
actionStack.HorizontalAlignment = Enum.HorizontalAlignment.Center

local actionButtons: { any } = {}
local function makeActionButton(order: number, name: string, text: string): any
	local btn = make("TextButton", {
		Name = name,
		Size = UDim2.fromOffset(88, 48),
		BackgroundColor3 = COLOR.Ink,
		BackgroundTransparency = 0.15,
		Font = FONT.BodyStrong,
		TextSize = 17,
		LayoutOrder = order,
		Text = text,
	}, actionRow)
	round(btn, 6)
	table.insert(actionButtons, btn)
	return btn
end

local btnLights = makeActionButton(1, "LightsButton", keyHint("Đèn", "F"))
local btnHorn = makeActionButton(2, "HornButton", keyHint("Còi", "H"))
local btnMedkit = makeActionButton(3, "MedkitButton", keyHint("Băng bó", "Q"))
local btnQuickPing = makeActionButton(4, "PingButton", keyHint("Gọi đội", "G"))
local btnBook = makeActionButton(5, "BookButton", keyHint("Sổ xe", "K"))
btnBook.BackgroundColor3 = COLOR.Ticket
btnBook.BackgroundTransparency = 0
btnBook.TextColor3 = COLOR.TicketInk

local quickPingRow = make("Frame", {
	Name = "QuickPingRow",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -66),
	Size = UDim2.fromOffset(470, 48),
	BackgroundTransparency = 1,
	ZIndex = 5,
	Visible = false,
}, screenGui)
local pingStack = stack(quickPingRow, 6, true)
pingStack.HorizontalAlignment = Enum.HorizontalAlignment.Center

local pingButtons: { any } = {}
local function makePingButton(order: number, text: string, onClick: () -> ())
	local btn = make("TextButton", {
		Name = "Ping_" .. tostring(order),
		Size = UDim2.fromOffset(88, 48),
		BackgroundColor3 = COLOR.InkSoft,
		Font = FONT.BodyStrong,
		TextSize = 15,
		TextWrapped = true,
		LayoutOrder = order,
		Text = text,
	}, quickPingRow)
	round(btn, 6)
	table.insert(pingButtons, btn)
	btn.Activated:Connect(function()
		onClick()
		quickPingRow.Visible = false
	end)
end

for order, pingId in ipairs(GameConfig.QUICK_PING_ORDER) do
	local spec = GameConfig.QUICK_PINGS[pingId]
	if spec then
		makePingButton(order, spec.Text, function()
			pingRemote:FireServer(pingId)
		end)
	end
end
makePingButton(9, keyHint("Về lại xe", "B"), function()
	recallRemote:FireServer()
end)

-- Hàng gọi đội mở ra thì phụ đề nhích lên, không đè lên nhau
quickPingRow:GetPropertyChangedSignal("Visible"):Connect(function()
	talkBox.Position = UDim2.new(0.5, 0, 1, if quickPingRow.Visible then -122 else -72)
end)

table.insert(layoutCallbacks, function(w: number, _h: number)
	local compact = w < 1000
	-- Hai bên cần chỗ cho cần di chuyển và nút nhảy của điện thoại
	routeBox.Size = UDim2.fromOffset(math.clamp(w - 400, 240, 520), 54)
	bannerLabel.Size = UDim2.fromOffset(math.clamp(w - 400, 240, 460), 0)
	talkBox.Size = UDim2.fromOffset(math.clamp(w - 380, 280, 520), 0)
	local btnW = if compact then math.clamp((w - 380) / 5 - 6, 60, 88) else 100
	for _, btn in ipairs(actionButtons) do
		btn.Size = UDim2.fromOffset(btnW, 48)
		btn.TextSize = if btnW < 78 then 15 else 17
	end
	for _, btn in ipairs(pingButtons) do
		btn.Size = UDim2.fromOffset(btnW, 48)
	end
	actionRow.Size = UDim2.fromOffset(btnW * 5 + 24, 48)
	quickPingRow.Size = actionRow.Size
	leftColumn.Size = UDim2.fromOffset(if compact then 156 else 168, 0)
	rightColumn.Size = UDim2.fromOffset(if compact then 160 else 184, 0)
end)

-- ===== Sổ xe =====
-- Một cuốn sổ giấy vé: các mục bên trái, nội dung bên phải, mỗi dòng cách nhau bằng một nét kẻ.

local bookFrame = make("Frame", {
	Name = "BusBook",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(720, 440),
	BackgroundColor3 = COLOR.Ticket,
	ZIndex = 20,
	Active = true,
	Visible = false,
}, screenGui)
round(bookFrame, 6)

local bookTabs = make("Frame", {
	Name = "Tabs",
	Size = UDim2.new(0, 132, 1, 0),
	BackgroundColor3 = COLOR.TicketInk,
	ZIndex = 21,
}, bookFrame)
round(bookTabs, 6)
stack(bookTabs, 0)

local bookHead = make("TextLabel", {
	Name = "TicketCount",
	Position = UDim2.fromOffset(150, 6),
	Size = UDim2.new(1, -220, 0, 38),
	Font = FONT.Sign,
	TextSize = 26,
	TextColor3 = COLOR.TicketInk,
	ZIndex = 21,
	Text = "0 vé",
}, bookFrame)

local bookClose = make("TextButton", {
	Name = "CloseBook",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -4, 0, 2),
	Size = UDim2.fromOffset(64, 44),
	BackgroundTransparency = 1,
	Font = FONT.BodyBold,
	TextSize = 17,
	TextColor3 = COLOR.TicketInk,
	ZIndex = 22,
	Text = "Đóng",
}, bookFrame)

local TAB_ORDER = { "Trip", "Guests", "Jobs", "Bus", "Tasks", "Help" }
local TAB_NAMES: { [string]: string } = {
	Trip = "Chuyến này",
	Guests = "Hành khách",
	Jobs = "Nghề",
	Bus = "Chiếc xe",
	Tasks = "Việc và quà",
	Help = "Chỉ dẫn",
}
local tabButtons: { [string]: any } = {}
local tabPages: { [string]: any } = {}

local function showTab(tabId: string)
	for id, page in pairs(tabPages) do
		page.Visible = id == tabId
	end
	for id, btn in pairs(tabButtons) do
		local active = id == tabId
		btn.BackgroundTransparency = if active then 0 else 1
		btn.TextColor3 = if active then COLOR.TicketInk else COLOR.Ticket
		btn.Font = if active then FONT.BodyBold else FONT.BodyStrong
	end
end

for order, tabId in ipairs(TAB_ORDER) do
	local btn = make("TextButton", {
		Name = "Tab_" .. tabId,
		Size = UDim2.new(1, 0, 0, 46),
		BackgroundColor3 = COLOR.Ticket,
		BackgroundTransparency = 1,
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = order,
		ZIndex = 22,
		Text = TAB_NAMES[tabId],
	}, bookTabs)
	pad(btn, 14, 0)
	btn.Activated:Connect(function()
		showTab(tabId)
	end)
	tabButtons[tabId] = btn

	local page = make("ScrollingFrame", {
		Name = "Page_" .. tabId,
		Position = UDim2.fromOffset(150, 48),
		Size = UDim2.new(1, -160, 1, -56),
		BackgroundTransparency = 1,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = COLOR.TicketDim,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.fromOffset(0, 0),
		ZIndex = 21,
		Visible = false,
	}, bookFrame)
	stack(page, 0)
	tabPages[tabId] = page
end

local pageOrder: { [string]: number } = {}
local function nextOrder(tabId: string): number
	local n = (pageOrder[tabId] or 0) + 1
	pageOrder[tabId] = n
	return n
end

local function addHeading(tabId: string, text: string)
	make("TextLabel", {
		Size = UDim2.new(1, -12, 0, 38),
		Font = FONT.Sign,
		TextSize = 23,
		TextColor3 = COLOR.TicketInk,
		TextYAlignment = Enum.TextYAlignment.Bottom,
		LayoutOrder = nextOrder(tabId),
		ZIndex = 22,
		Text = text,
	}, tabPages[tabId])
end

type RowUI = { Row: any, Title: any, Body: any, Button: any }

-- Một dòng trong sổ: tên, câu giải thích, và nút bên phải nếu có việc để làm
local function addRow(tabId: string, title: string, body: string, buttonText: string?, onClick: (() -> ())?): RowUI
	local row = make("Frame", {
		Name = "BookRow",
		Size = UDim2.new(1, -12, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(tabId),
		ZIndex = 21,
	}, tabPages[tabId])
	local textW = if onClick then -126 else 0
	local texts = make("Frame", {
		Size = UDim2.new(1, textW, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ZIndex = 21,
	}, row)
	stack(texts, 1)
	pad(texts, 0, 8)
	local titleLbl = make("TextLabel", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Font = FONT.BodyBold,
		TextSize = 18,
		TextWrapped = true,
		TextColor3 = COLOR.TicketInk,
		LayoutOrder = 1,
		ZIndex = 22,
		Text = title,
	}, texts)
	local bodyLbl = make("TextLabel", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextSize = 16,
		TextWrapped = true,
		TextColor3 = COLOR.TicketDim,
		LayoutOrder = 2,
		ZIndex = 22,
		Visible = body ~= "",
		Text = body,
	}, texts)
	make("Frame", {
		Name = "Rule",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = COLOR.TicketDim,
		BackgroundTransparency = 0.65,
		ZIndex = 21,
	}, row)
	local button: any = nil
	if onClick then
		button = make("TextButton", {
			Name = "RowButton",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 8),
			Size = UDim2.fromOffset(114, 44),
			BackgroundColor3 = COLOR.TicketInk,
			Font = FONT.BodyBold,
			TextSize = 16,
			TextColor3 = COLOR.Ticket,
			ZIndex = 22,
			Text = buttonText or "",
		}, row)
		round(button, 5)
		-- Giữ chiều cao dòng đủ cho nút và khoảng thở phía dưới
		make("Frame", { Size = UDim2.fromOffset(1, 60), BackgroundTransparency = 1 }, row)
		button.Activated:Connect(onClick)
	end
	return { Row = row, Title = titleLbl, Body = bodyLbl, Button = button }
end

-- "chinh": làm được ngay, "phu": đang dùng hoặc tắt được, "khoa": chưa đủ điều kiện
local function styleButton(button: any, kind: string, text: string)
	if not button then
		return
	end
	button.Text = text
	local stroke = button:FindFirstChildOfClass("UIStroke")
	if kind == "chinh" then
		button.BackgroundTransparency = 0
		button.TextColor3 = COLOR.Ticket
		if stroke then
			stroke.Enabled = false
		end
	else
		button.BackgroundTransparency = 1
		button.TextColor3 = if kind == "khoa" then COLOR.TicketDim else COLOR.TicketInk
		if not stroke then
			stroke = make("UIStroke", {
				Thickness = 1.5,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}, button)
		end
		stroke.Color = if kind == "khoa" then COLOR.TicketDim else COLOR.TicketInk
		stroke.Enabled = true
	end
end

-- Mục: Chuyến này
addHeading("Trip", "Chọn trước khi rời bến")
local cargoRow = addRow(
	"Trip",
	"Chở hàng gửi",
	string.format("Xe nặng hơn, tốn thêm xăng. Tới km 80 cả đội nhận thêm %d vé.", GameConfig.CARGO_CONTRACT.BonusTicketsAt80KM),
	"Nhận hàng",
	function()
		RemotesInit.GetEvent("ToggleCargoContractRequest"):FireServer()
	end
)
local nightmareRow = addRow(
	"Trip",
	"Đêm trăng máu",
	"Quái khỏe hơn và ra dày hơn. Bù lại mọi khoản vé tăng một nửa.",
	"Bật",
	function()
		RemotesInit.GetEvent("ToggleNightmareModeRequest"):FireServer()
	end
)
local endlessRow = addRow(
	"Trip",
	"Chạy tiếp sau km 80",
	"Qua trạm thu phí vẫn đi, tới khi nào xe hết chạy nổi thì thôi.",
	"Bật",
	function()
		RemotesInit.GetEvent("ToggleEndlessModeRequest"):FireServer()
	end
)

-- Mục: Hành khách
local guestHeading = make("TextLabel", {
	Size = UDim2.new(1, -12, 0, 30),
	TextSize = 16,
	TextColor3 = COLOR.TicketDim,
	LayoutOrder = nextOrder("Guests"),
	ZIndex = 22,
	Text = "",
}, tabPages.Guests)
local guestRows: { [string]: RowUI } = {}

local function stationName(index: number): string
	if index <= 0 then
		return "bến xe"
	end
	return GameConfig.STATION_THEMES[((index - 1) % STATION_COUNT) + 1]
end

for _, guest in ipairs(PassengerConfig.LIST) do
	guestRows[guest.Id] = addRow("Guests", "Chưa gặp", "")
end

local function refreshGuestBook(log: { [string]: any })
	local met = 0
	for _, guest in ipairs(PassengerConfig.LIST) do
		local row = guestRows[guest.Id]
		local count = tonumber(log[guest.Id]) or 0
		if count > 0 then
			met += 1
			row.Title.Text = if count > 1 then string.format("%s, đã đi %d chuyến", guest.Name, count) else guest.Name
			row.Title.TextColor3 = COLOR.TicketInk
			row.Body.Text = guest.Note
		else
			row.Title.Text = "Chưa gặp"
			row.Title.TextColor3 = COLOR.TicketDim
			row.Body.Text = string.format("Có người hay đứng đợi ở %s.", stationName(guest.FromStation))
		end
		row.Body.Visible = true
	end
	guestHeading.Text = string.format("Đã chở %d trên %d người từng đón xe này.", met, #PassengerConfig.LIST)
end
refreshGuestBook({})

-- Mục: Nghề
addHeading("Jobs", "Đổi nghề khi xe còn ở bến")
local CLASS_ORDER = { "Driver", "Scout", "Medic", "Mechanic" }
local classRows: { [string]: RowUI } = {}
for _, clsId in ipairs(CLASS_ORDER) do
	local cls = GameConfig.CLASSES[clsId]
	classRows[clsId] = addRow("Jobs", cls.DisplayName, cls.Description, "Chọn", function()
		RemotesInit.GetEvent("SelectClassRequest"):FireServer(clsId)
	end)
end

-- Mục: Chiếc xe
addHeading("Bus", "Nâng cấp, giữ mãi về sau")
local upgradeRows: { [string]: RowUI } = {}
for _, upgId in ipairs(GameConfig.BUS_UPGRADE_ORDER) do
	local upg = GameConfig.BUS_UPGRADES[upgId]
	if upg then
		upgradeRows[upgId] = addRow("Bus", upg.DisplayName, upg.Description, "", function()
			RemotesInit.GetEvent("UpgradeBusStatRequest"):FireServer(upgId)
		end)
	end
end
addHeading("Bus", "Màu sơn, đổi khi bạn cầm lái ở bến")
local skinRows: { [string]: RowUI } = {}
for _, skinId in ipairs(GameConfig.BUS_SKIN_ORDER) do
	local skin = GameConfig.BUS_SKINS[skinId]
	if skin then
		local row = addRow("Bus", skin.DisplayName, skin.Description, "", function()
			RemotesInit.GetEvent("SelectBusSkinRequest"):FireServer(skinId)
		end)
		-- Dải màu sơn thật của xe đặt ngay dưới tên
		local swatch = make("Frame", {
			Size = UDim2.fromOffset(96, 14),
			BackgroundColor3 = skin.SideWallColor,
			LayoutOrder = 3,
			ZIndex = 22,
		}, row.Title.Parent)
		make("Frame", { Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = skin.RoofColor, ZIndex = 23 }, swatch)
		make("Frame", {
			Position = UDim2.fromOffset(0, 8),
			Size = UDim2.new(1, 0, 0, 3),
			BackgroundColor3 = skin.AccentColor,
			ZIndex = 23,
		}, swatch)
		skinRows[skinId] = row
	end
end

-- Mục: Việc và quà
addHeading("Tasks", "Việc hôm nay")
local streakRow = addRow("Tasks", "Điểm danh ngày 1", "")
local questRows: { [string]: RowUI } = {}
for _, questId in ipairs(GameConfig.DAILY_QUEST_ORDER) do
	local quest = GameConfig.DAILY_QUESTS[questId]
	if quest then
		questRows[questId] = addRow("Tasks", quest.Title, string.format("Thưởng %d vé.", quest.RewardTickets))
	end
end

addHeading("Tasks", "Nhập mã quà")
local codeRow = make("Frame", {
	Size = UDim2.new(1, -12, 0, 56),
	BackgroundTransparency = 1,
	LayoutOrder = nextOrder("Tasks"),
	ZIndex = 21,
}, tabPages.Tasks)
local giftcodeBox = make("TextBox", {
	Name = "GiftcodeBox",
	Position = UDim2.fromOffset(0, 6),
	Size = UDim2.new(1, -126, 0, 44),
	BackgroundColor3 = Color3.fromRGB(244, 249, 240),
	TextSize = 17,
	TextColor3 = COLOR.TicketInk,
	PlaceholderText = "Gõ mã vào đây",
	PlaceholderColor3 = COLOR.TicketDim,
	TextXAlignment = Enum.TextXAlignment.Left,
	ClearTextOnFocus = false,
	ZIndex = 22,
	Text = "",
}, codeRow)
round(giftcodeBox, 5)
pad(giftcodeBox, 12, 0)
make("UIStroke", { Color = COLOR.TicketDim, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, giftcodeBox)
local redeemBtn = make("TextButton", {
	Name = "RedeemButton",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, 0, 0, 6),
	Size = UDim2.fromOffset(114, 44),
	BackgroundColor3 = COLOR.TicketInk,
	Font = FONT.BodyBold,
	TextSize = 16,
	TextColor3 = COLOR.Ticket,
	ZIndex = 22,
	Text = "Nhận quà",
}, codeRow)
round(redeemBtn, 5)

local function submitGiftcode()
	if giftcodeBox.Text == "" then
		return
	end
	RemotesInit.GetEvent("RedeemGiftcodeRequest"):FireServer(giftcodeBox.Text)
	giftcodeBox.Text = ""
end
redeemBtn.Activated:Connect(submitGiftcode)
giftcodeBox.FocusLost:Connect(function(enterPressed: boolean)
	if enterPressed then
		submitGiftcode()
	end
end)

addHeading("Tasks", "Thành tích")
local achievementRows: { [string]: RowUI } = {}
for _, achId in ipairs(GameConfig.ACHIEVEMENT_ORDER) do
	local ach = GameConfig.ACHIEVEMENTS[achId]
	if ach then
		achievementRows[achId] = addRow("Tasks", ach.Title, ach.Description)
	end
end

-- Chỉ bày món Robux khi chủ game đã tạo sản phẩm thật. Trong Studio thì hiện để bấm thử.
local RunService = game:GetService("RunService")
local showUnlisted = MonetizationConfig.DEV_FREE_TEST_IN_STUDIO and RunService:IsStudio()
local robuxHeadingAdded = false
local function addRobuxRow(kind: string, key: string, spec: any)
	if spec.Id == 0 and not showUnlisted then
		return
	end
	if not robuxHeadingAdded then
		robuxHeadingAdded = true
		addHeading("Tasks", "Ủng hộ nhà xe")
	end
	addRow("Tasks", spec.DisplayName, spec.Description, string.format("%d Robux", spec.PriceRobux), function()
		RemotesInit.GetEvent("ShopPurchaseRequest"):FireServer(kind, key)
	end)
end
for _, key in ipairs({ "EmergencySupplyDrop", "ReviveSelfOrTeam", "TicketPack250" }) do
	addRobuxRow("Product", key, (MonetizationConfig.PRODUCTS :: any)[key])
end
for _, key in ipairs({ "VIP_MechanicClass", "UVHeadlightPass", "DoubleTicketsPass" }) do
	addRobuxRow("Gamepass", key, (MonetizationConfig.GAMEPASSES :: any)[key])
end

-- Mục: Chỉ dẫn (kèm cài đặt)
addHeading("Help", "Lái xe và đón khách")
addRow(
	"Help",
	"Hỏi chuyện trước khi cho lên xe",
	"Người thật thì nhớ mình đi đâu. Có thứ chỉ giả dạng người, nghe kỹ câu trả lời là nhận ra."
)
addRow("Help", "Xăng không đủ đi một mạch", "Cứ hai ba trạm nên ghé một lần. Nhặt can xăng rồi đổ ở đuôi xe. Dưới đèn trạm, quái ít dám lại gần.")
addRow("Help", "Đồ thừa để vào kho xe", "Ở đuôi xe, giữ E để cất, R để lấy. Ai trong đội cũng dùng được.")
addHeading("Help", "Gặp thứ gì thì làm gì")
addRow("Help", "Bóng đen", "Sợ ánh sáng. Bật đèn pha, soi đèn pin hoặc ném pháo sáng.")
addRow("Help", "Con to mù", "Từ km 22. Nó lần theo ánh đèn, tắt đèn pha đi là mất dấu.")
addRow("Help", "Kẻ bám kính", "Lấy xà beng đánh. Trong hầm phải bật đèn, nó đợi chỗ tối.")
addRow("Help", "Băng quái", "Từ km 30. Bấm còi cho vỡ băng rồi mới đánh.")
addRow("Help", "Người gác trạm", "Đứng chắn trước trạm thu phí. Khách tử tế trên xe có thể nói giúp một câu.")
if not isTouch then
	addRow(
		"Help",
		"Phím bấm",
		"F đèn pha. H còi. Q băng bó. G gọi đội. B về lại xe khi bị bỏ xa. K mở sổ này."
	)
end
addHeading("Help", "Cài đặt")

local settingsRemote = RemotesInit.GetEvent("UpdateClientSettingsRequest")
local settingsHydratedFromServer = false
local GRAPHICS_NAMES = { "Nhẹ máy", "Vừa", "Đẹp nhất" }

local function getCurrentGraphicsQuality(): number
	local q = localPlayer:GetAttribute("GraphicsQuality")
	if typeof(q) == "number" then
		return math.clamp(math.floor(q), 1, 3)
	end
	if localPlayer:GetAttribute("LowGraphicsMode") == true then
		return 1
	end
	return 2
end

local graphicsRow: RowUI
local audioRow: RowUI
local function refreshSettingsRows()
	styleButton(graphicsRow.Button, "phu", GRAPHICS_NAMES[getCurrentGraphicsQuality()])
	local muted = localPlayer:GetAttribute("AmbientAudioMuted") == true
	styleButton(audioRow.Button, "phu", if muted then "Đang tắt" else "Đang bật")
end

graphicsRow = addRow("Help", "Hình ảnh", "Máy yếu thì để nhẹ máy, tắt bóng và bụi.", "Vừa", function()
	settingsHydratedFromServer = true
	local nextQ = (getCurrentGraphicsQuality() % 3) + 1
	localPlayer:SetAttribute("GraphicsQuality", nextQ)
	localPlayer:SetAttribute("LowGraphicsMode", nextQ == 1)
	refreshSettingsRows()
	settingsRemote:FireServer("GraphicsQuality", nextQ)
end)
audioRow = addRow("Help", "Tiếng gió, tiếng sấm", "Tắt nếu bạn muốn nghe nhạc riêng.", "Đang bật", function()
	settingsHydratedFromServer = true
	local nextVal = localPlayer:GetAttribute("AmbientAudioMuted") ~= true
	localPlayer:SetAttribute("AmbientAudioMuted", nextVal)
	refreshSettingsRows()
	settingsRemote:FireServer("AmbientAudioMuted", nextVal)
end)
refreshSettingsRows()
showTab("Trip")

table.insert(layoutCallbacks, function(w: number, h: number)
	bookFrame.Size = UDim2.fromOffset(math.min(w - 24, 720), math.min(h - 8, 450))
end)

local function setBookOpen(open: boolean, tabId: string?)
	if tabId then
		showTab(tabId)
	end
	if bookFrame.Visible == open then
		return
	end
	bookFrame.Visible = open
	quickPingRow.Visible = false
	if open and motionOk() then
		bookFrame.Position = UDim2.new(0.5, 0, 0.5, 14)
		TweenService:Create(
			bookFrame,
			TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = UDim2.fromScale(0.5, 0.5) }
		):Play()
	end
end

bookClose.Activated:Connect(function()
	setBookOpen(false)
end)

-- ===== Tấm vé cuối chuyến =====

local ticket = make("Frame", {
	Name = "RunTicket",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(560, 310),
	BackgroundColor3 = COLOR.Ticket,
	ZIndex = 30,
	Active = true,
	Visible = false,
}, screenGui)

-- Mép xé răng cưa hai bên
for toothIdx = 0, 11 do
	for _, side in ipairs({ 0, 1 }) do
		local tooth = make("Frame", {
			Name = "Tooth",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(side, (toothIdx + 0.5) / 12),
			Size = UDim2.fromOffset(14, 14),
			Rotation = 45,
			BackgroundColor3 = COLOR.Ticket,
			ZIndex = 29,
		}, ticket)
		tooth.Name = "Tooth_" .. tostring(toothIdx) .. "_" .. tostring(side)
	end
end

local function ticketLabel(props: Props): any
	local merged: Props = { ZIndex = 32, TextColor3 = COLOR.TicketInk }
	for key, value in pairs(props) do
		merged[key] = value
	end
	return make("TextLabel", merged, ticket)
end

ticketLabel({
	Position = UDim2.fromOffset(28, 14),
	Size = UDim2.new(1, -56, 0, 20),
	TextSize = 16,
	TextColor3 = COLOR.TicketDim,
	Text = "Nhà xe Sương Đêm, tuyến bến xe về trạm thu phí",
})
local ticketTitle = ticketLabel({
	Name = "RunTitle",
	Position = UDim2.fromOffset(28, 34),
	Size = UDim2.new(1, -56, 0, 40),
	Font = FONT.Sign,
	TextSize = 32,
	Text = "",
})
local ticketReason = ticketLabel({
	Position = UDim2.fromOffset(28, 76),
	Size = UDim2.new(1, -170, 0, 42),
	TextSize = 17,
	TextWrapped = true,
	TextYAlignment = Enum.TextYAlignment.Top,
	Text = "",
})
make("Frame", {
	Position = UDim2.fromOffset(28, 126),
	Size = UDim2.new(1, -56, 0, 1),
	BackgroundColor3 = COLOR.TicketDim,
	BackgroundTransparency = 0.4,
	ZIndex = 31,
}, ticket)

local ticketRun = ticketLabel({
	Position = UDim2.fromOffset(28, 134),
	Size = UDim2.new(1, -56, 0, 24),
	Font = FONT.BodyBold,
	TextSize = 19,
	Text = "",
})
local ticketBest = ticketLabel({
	Position = UDim2.fromOffset(28, 158),
	Size = UDim2.new(1, -56, 0, 20),
	TextSize = 16,
	TextColor3 = COLOR.TicketDim,
	Text = "",
})
local ticketGuests = ticketLabel({
	Position = UDim2.fromOffset(28, 184),
	Size = UDim2.new(1, -56, 0, 40),
	TextSize = 17,
	TextWrapped = true,
	TextYAlignment = Enum.TextYAlignment.Top,
	Text = "",
})
local ticketTeam = ticketLabel({
	Position = UDim2.fromOffset(28, 224),
	Size = UDim2.new(1, -56, 0, 40),
	TextSize = 16,
	TextWrapped = true,
	TextColor3 = COLOR.TicketDim,
	TextYAlignment = Enum.TextYAlignment.Top,
	Text = "",
})
local ticketNext = ticketLabel({
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 28, 1, -12),
	Size = UDim2.new(1, -56, 0, 22),
	TextSize = 16,
	Text = "",
})

local stamp = make("TextLabel", {
	Name = "Stamp",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(1, -84, 0, 82),
	Size = UDim2.fromOffset(122, 46),
	Rotation = -11,
	Font = FONT.Sign,
	TextSize = 24,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextColor3 = COLOR.Stamp,
	ZIndex = 33,
	Text = "",
}, ticket)
make("UIStroke", { Color = COLOR.Stamp, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, stamp)
local stampScale = make("UIScale", {}, stamp)

table.insert(layoutCallbacks, function(w: number, h: number)
	ticket.Size = UDim2.fromOffset(math.min(w - 60, 560), math.min(h - 8, 310))
end)

-- ===== Nút bấm và phím tắt =====

local function toggleHelp()
	if bookFrame.Visible then
		setBookOpen(false)
	else
		setBookOpen(true)
	end
end

btnLights.Activated:Connect(function()
	controlRemote:FireServer("ToggleLights")
end)
btnHorn.Activated:Connect(function()
	controlRemote:FireServer("EmergencyHornBrake")
end)
btnMedkit.Activated:Connect(function()
	RemotesInit.GetEvent("UseCarriedItemRequest"):FireServer()
end)
btnQuickPing.Activated:Connect(function()
	quickPingRow.Visible = not quickPingRow.Visible
end)
btnBook.Activated:Connect(toggleHelp)

-- Xà beng, đèn pin và pháo sáng: bấm chuột hoặc chạm đều được
local gearRemote = RemotesInit.GetEvent("GearActionRequest")
local GEAR_ACTIONS: { [string]: string } = {
	Crowbar = "CrowbarSwing",
	UVFlashlight = "ToggleFlashlight",
	RoadFlare = "ThrowFlare",
}
local boundGearTools: { [Instance]: boolean } = {}

local function bindGearTool(inst: Instance)
	if not inst:IsA("Tool") or boundGearTools[inst] then
		return
	end
	local actionName = GEAR_ACTIONS[inst.Name]
	if not actionName then
		return
	end
	boundGearTools[inst] = true
	inst.Activated:Connect(function()
		gearRemote:FireServer(actionName)
	end)
	inst.Destroying:Connect(function()
		boundGearTools[inst] = nil
	end)
end

local function watchCharacterGear(character: Model)
	for _, child in ipairs(character:GetChildren()) do
		bindGearTool(child)
	end
	character.ChildAdded:Connect(bindGearTool)
end

localPlayer.CharacterAdded:Connect(watchCharacterGear)
if localPlayer.Character then
	watchCharacterGear(localPlayer.Character)
end

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.F then
		controlRemote:FireServer("ToggleLights")
	elseif input.KeyCode == Enum.KeyCode.H then
		controlRemote:FireServer("EmergencyHornBrake")
	elseif input.KeyCode == Enum.KeyCode.Q then
		RemotesInit.GetEvent("UseCarriedItemRequest"):FireServer()
	elseif input.KeyCode == Enum.KeyCode.G then
		quickPingRow.Visible = not quickPingRow.Visible
	elseif input.KeyCode == Enum.KeyCode.B then
		recallRemote:FireServer()
	elseif input.KeyCode == Enum.KeyCode.K then
		toggleHelp()
	end
end)

-- ===== Thông báo =====

local bannerToken = 0
local function showBanner(message: string, isDanger: boolean?, durationSeconds: number?)
	bannerToken += 1
	local myToken = bannerToken
	bannerLabel.Text = message
	bannerLabel.TextColor3 = if isDanger then COLOR.Danger else COLOR.Bone
	bannerLabel.Visible = true
	-- Câu dài thì để lâu hơn cho kịp đọc
	task.delay(durationSeconds or math.clamp(2.5 + #message * 0.035, 3.5, 7), function()
		if bannerToken == myToken then
			bannerLabel.Visible = false
		end
	end)
end

RemotesInit.GetEvent("GameBannerAlert").OnClientEvent:Connect(function(message: string, textColor: Color3?)
	-- Server gửi màu theo từng loại tin, ở đây chỉ giữ lại hai mức: bình thường và nguy hiểm
	local isDanger = textColor ~= nil and textColor.R > 0.85 and textColor.G < 0.52
	showBanner(message, isDanger)
end)

-- ===== Lời khách đi xe =====

local talkToken = 0
RemotesInit.GetEvent("PassengerTalk").OnClientEvent:Connect(function(line: { [string]: any })
	if typeof(line.Text) ~= "string" then
		return
	end
	talkToken += 1
	local myToken = talkToken
	talkName.Text = tostring(line.Name or "")
	-- Không tô màu theo loại khách: ai là thứ giả dạng thì người chơi phải tự nghe ra
	talkText.Text = line.Text
	talkBox.Visible = true
	if motionOk() then
		talkText.TextTransparency = 0.7
		TweenService:Create(talkText, TweenInfo.new(0.25), { TextTransparency = 0 }):Play()
	end
	task.delay(math.clamp(2.4 + #line.Text * 0.045, 4, 7.5), function()
		if talkToken == myToken then
			talkBox.Visible = false
		end
	end)
end)

-- ===== Chỉ đường cho người mới =====

local latestDistanceKm = 0
local latestGameEnded = false
local hasDepartedDepot = false
local firstStationHintShownThisRun = false
local lowArmorShownThisRun = false

local driverSeatHighlight: Highlight? = nil
local boundDriverSeat: VehicleSeat? = nil
local driverOccupantConn: RBXScriptConnection? = nil
local stationBeaconHighlight: Highlight? = nil

local function findNightBusModel(): Model?
	local bus = Workspace:FindFirstChild("NightBus")
	if bus and bus:IsA("Model") then
		return bus
	end
	return nil
end

local function findDriverSeat(): VehicleSeat?
	local bus = findNightBusModel()
	if not bus then
		return nil
	end
	local seat = bus:FindFirstChild("DriverSeat")
	if seat and seat:IsA("VehicleSeat") then
		return seat
	end
	return nil
end

local function findFirstStationBeacon(): BasePart?
	local highway = Workspace:FindFirstChild("GeneratedHighway")
	local firstStationChunk = if highway then highway:FindFirstChild("RoadChunk_4") else nil
	local beacon = if firstStationChunk then firstStationChunk:FindFirstChild("StationBeacon") else nil
	if beacon and beacon:IsA("BasePart") then
		return beacon
	end
	return nil
end

local function moveHighlight(current: Highlight?, name: string, target: BasePart?, active: boolean): Highlight?
	if not target or not active then
		if current then
			current:Destroy()
		end
		return nil
	end
	if current and current.Parent == target then
		return current
	end
	if current then
		current:Destroy()
	end
	return make("Highlight", {
		Name = name,
		Adornee = target,
		FillColor = COLOR.Sign,
		FillTransparency = 0.72,
		OutlineColor = COLOR.Sign,
		OutlineTransparency = 0,
		DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
	}, target)
end

local function refreshDriverSeatHint()
	local seat = findDriverSeat()
	if seat ~= boundDriverSeat then
		if driverOccupantConn then
			driverOccupantConn:Disconnect()
			driverOccupantConn = nil
		end
		boundDriverSeat = seat
		if seat then
			driverOccupantConn = seat:GetPropertyChangedSignal("Occupant"):Connect(function()
				refreshDriverSeatHint()
			end)
		end
	end
	local seatFree = seat ~= nil and seat.Occupant == nil
	local active = seatFree and not latestGameEnded and latestDistanceKm < 0.2
	driverSeatHighlight = moveHighlight(driverSeatHighlight, "FTUE_DriverSeatHighlight", seat, active)
end

-- Tâm trạm thứ n nằm trước cột mốc 10n km một đoạn ngắn
local function stationKm(index: number): number
	return index * GameConfig.STATION_INTERVAL_KM - 0.69
end

local function refreshFirstStationHint(distanceKm: number, gameEnded: boolean)
	local near = (not gameEnded) and distanceKm >= stationKm(1) - 1 and distanceKm <= stationKm(1) + 0.5
	stationBeaconHighlight =
		moveHighlight(stationBeaconHighlight, "FTUE_FirstStationHighlight", findFirstStationBeacon(), near)
	if near and not firstStationHintShownThisRun then
		firstStationHintShownThisRun = true
		showBanner("Trạm xăng ngay bên phải. Dừng lại lấy thêm xăng, có khi còn khách đợi.", false, 6.5)
	end
end

-- Dòng chữ dưới dải lộ trình: bình thường báo trạm tới, có chuyện thì báo việc cần làm ngay
local function describeRoute(snap: { [string]: any }, distanceKm: number, lows: { [string]: boolean }): (string, Color3)
	if snap.GameEnded == true then
		return "Hết chuyến", COLOR.Bone
	end
	if localPlayer:GetAttribute("IsDowned") == true then
		return "Bạn bị gục, đợi đồng đội tới đỡ", COLOR.Danger
	end
	local nextIdx = 1
	while stationKm(nextIdx) < distanceKm - 0.4 do
		nextIdx += 1
	end
	local remain = stationKm(nextIdx) - distanceKm
	local nextName = stationName(nextIdx)
	if (tonumber(snap.Fuel) or 0) <= 0 then
		return "Hết xăng. Đổ thêm ở đuôi xe ngay", COLOR.Danger
	elseif snap.IsFrosted == true then
		return "Xe đang bị đóng băng, bấm còi đi", COLOR.Frost
	elseif lows.Fuel then
		return string.format("Sắp hết xăng, còn %s km tới %s", formatKm(math.max(0, remain)), nextName), COLOR.Danger
	elseif lows.Hull then
		return "Khung xe yếu lắm rồi, đừng đâm vào gì nữa", COLOR.Danger
	elseif lows.Battery then
		return "Ắc quy sắp cạn, tắt bớt đèn pha", COLOR.Danger
	elseif snap.InDarkTunnel == true then
		return "Trong hầm phải bật đèn pha", COLOR.Sign
	elseif snap.InStormBridge == true then
		return "Cầu đang gãy, đi chậm và nhìn đường", COLOR.Sign
	elseif distanceKm < 0.2 then
		local seat = findDriverSeat()
		if seat and seat.Occupant == nil then
			return "Hỏi chuyện khách, rồi lên ghế lái", COLOR.Bone
		end
		return "Mời khách lên xe xong thì chạy thôi", COLOR.Bone
	end
	if math.abs(remain) <= 0.4 then
		return "Đang ở " .. nextName, COLOR.Sign
	end
	local getOff: { string } = {}
	if typeof(snap.Guests) == "table" then
		for _, guest in ipairs(snap.Guests) do
			if math.abs((tonumber(guest.ToKm) or 0) - nextIdx * GameConfig.STATION_INTERVAL_KM) < 0.5 then
				table.insert(getOff, tostring(guest.Name))
			end
		end
	end
	local text = string.format("%s, còn %s km", nextName, formatKm(remain))
	if #getOff > 0 then
		text = string.format("%s xuống %s, còn %s km", table.concat(getOff, " và "), nextName, formatKm(remain))
	end
	return text, COLOR.Bone
end

-- ===== Trạng thái xe từ Server =====

RemotesInit.GetEvent("BusStateUpdate").OnClientEvent:Connect(function(snap: { [string]: any })
	local function num(key: string, fallback: number): number
		return if typeof(snap[key]) == "number" then snap[key] else fallback
	end
	local distanceKm = num("DistanceKm", 0)
	local targetKm = num("TargetKm", GameConfig.TARGET_DISTANCE_KM)
	local gameEnded = snap.GameEnded == true

	local lows: { [string]: boolean } = {}
	lows.Fuel = setGauge(fuelGauge, num("Fuel", 0), num("MaxFuel", GameConfig.BUS.MaxFuel), 0.25)
	lows.Battery = setGauge(batteryGauge, num("Battery", 0), num("MaxBattery", GameConfig.BUS.MaxBattery), 0.18)
	lows.Window = setGauge(windowGauge, num("Armor", 0), 100, 0.4)
	lows.Hull = setGauge(hullGauge, num("ChassisHealth", 0), num("MaxChassisHealth", GameConfig.BUS.MaxChassisHealth), 0.35)

	speedValue.Text = tostring(math.floor(num("Speed", 0)))
	local elapsed = num("RunElapsedSeconds", 0)
	speedUnit.Text = if elapsed > 0 then "km/giờ, " .. formatClockTime(elapsed) else "km/giờ"

	local isEndless = snap.EndlessMode == true
	local ratio = if isEndless and distanceKm > targetKm
		then (distanceKm % targetKm) / math.max(1, targetKm)
		else math.clamp(distanceKm / math.max(1, targetKm), 0, 1)
	routeFill.Size = UDim2.fromScale(ratio, 1)
	routeFill.BackgroundColor3 = if snap.NightmareMode == true then COLOR.Danger else COLOR.Sign
	busMark.Position = UDim2.fromScale(ratio, 0.5)
	for idx = 0, STATION_COUNT do
		stopDots[idx].BackgroundColor3 = if ratio * STATION_COUNT >= idx - 0.02 then routeFill.BackgroundColor3 else COLOR.Ink
	end

	local text, color = describeRoute(snap, distanceKm, lows)
	routeText.Text = text
	routeText.TextColor3 = color

	-- Khách đang ngồi trên xe
	local guests: { any } = if typeof(snap.Guests) == "table" then snap.Guests else {}
	ridersPanel.Visible = #guests > 0
	for idx, row in ipairs(riderRows) do
		local guest = guests[idx]
		row.Visible = guest ~= nil
		if guest then
			row.Text = string.format("%s, tới km %d", tostring(guest.Name), math.floor(tonumber(guest.ToKm) or 0))
		end
	end

	-- Nút bấm phản ánh trạng thái thật
	if snap.HeadlightsOn then
		btnLights.BackgroundColor3 = COLOR.Sign
		btnLights.BackgroundTransparency = 0
		btnLights.TextColor3 = COLOR.Ink
	else
		btnLights.BackgroundColor3 = COLOR.Ink
		btnLights.BackgroundTransparency = 0.15
		btnLights.TextColor3 = COLOR.Bone
	end

	local atDepot = distanceKm <= GameConfig.SAFE_CLASS_SWITCH_KM
	local function modeButton(row: RowUI, active: boolean, onText: string, offText: string)
		if not atDepot then
			styleButton(row.Button, "khoa", if active then "Đang bật" else "Đã rời bến")
		elseif active then
			styleButton(row.Button, "phu", offText)
		else
			styleButton(row.Button, "chinh", onText)
		end
	end
	modeButton(cargoRow, snap.CargoActive == true, "Nhận hàng", "Trả hàng lại")
	modeButton(nightmareRow, snap.NightmareMode == true, "Bật", "Tắt đi")
	modeButton(endlessRow, isEndless, "Bật", "Tắt đi")

	if distanceKm >= 0.5 then
		hasDepartedDepot = true
	elseif hasDepartedDepot and not gameEnded and distanceKm < 0.2 then
		hasDepartedDepot = false
		firstStationHintShownThisRun = false
		lowArmorShownThisRun = false
	end

	latestDistanceKm = distanceKm
	latestGameEnded = gameEnded
	refreshDriverSeatHint()
	refreshFirstStationHint(distanceKm, gameEnded)

	if not gameEnded and not lowArmorShownThisRun and num("MinWindowArmor", 100) < 50 then
		lowArmorShownThisRun = true
		showBanner("Có tấm kính sắp vỡ. Cầm tấm sắt lại gần cửa sổ, giữ E để hàn.", true, 6.5)
	end
end)

RemotesInit.GetEvent("PlayerInventoryUpdate").OnClientEvent:Connect(function(items: { string }, _classId: string)
	refreshBag(items)
end)

-- ===== Hồ sơ người chơi =====

RemotesInit.GetEvent("PlayerMetaUpdate").OnClientEvent:Connect(function(meta: { [string]: any })
	local function tbl(key: string): { [string]: any }
		return if typeof(meta[key]) == "table" then meta[key] else {}
	end
	local function int(key: string, fallback: number): number
		return if typeof(meta[key]) == "number" then math.floor(meta[key]) else fallback
	end

	if not settingsHydratedFromServer then
		settingsHydratedFromServer = true
		if typeof(meta.GraphicsQuality) == "number" then
			local q = math.clamp(math.floor(meta.GraphicsQuality), 1, 3)
			localPlayer:SetAttribute("GraphicsQuality", q)
			localPlayer:SetAttribute("LowGraphicsMode", q == 1)
		elseif typeof(meta.LowGraphicsMode) == "boolean" then
			localPlayer:SetAttribute("GraphicsQuality", if meta.LowGraphicsMode then 1 else 2)
			localPlayer:SetAttribute("LowGraphicsMode", meta.LowGraphicsMode)
		end
		if typeof(meta.AmbientAudioMuted) == "boolean" then
			localPlayer:SetAttribute("AmbientAudioMuted", meta.AmbientAudioMuted)
		end
		refreshSettingsRows()
	end

	local tickets = int("GoldTickets", 0)
	bookHead.Text = string.format("Bạn có %d vé", tickets)
	refreshGuestBook(tbl("PassengerLog"))

	local friendCount = int("FriendCount", 0)
	local friendPct = math.floor(
		math.min(GameConfig.FRIEND_BONUS.MaxBonus, friendCount * GameConfig.FRIEND_BONUS.BonusPerFriend) * 100 + 0.5
	)
	local bestTime = int("BestVictoryTimeSec", 0)
	streakRow.Title.Text = string.format("Điểm danh ngày %d", math.max(1, int("LoginStreak", 1)))
	local streakBody = if friendPct > 0
		then string.format("Đi cùng %d người bạn, vé tăng thêm %d%%.", friendCount, friendPct)
		else "Rủ bạn bè vào cùng chuyến thì vé được cộng thêm."
	if bestTime > 0 then
		streakBody ..= string.format(" Chuyến nhanh nhất của bạn: %s.", formatClockTime(bestTime))
	end
	streakRow.Body.Text = streakBody
	streakRow.Body.Visible = true

	local dailyQuests = tbl("DailyQuests")
	for questId, row in pairs(questRows) do
		local spec = GameConfig.DAILY_QUESTS[questId]
		local entry = dailyQuests[questId]
		local progress = if typeof(entry) == "table" and typeof(entry.Progress) == "number" then math.floor(entry.Progress) else 0
		if typeof(entry) == "table" and entry.Claimed == true then
			row.Body.Text = string.format("Xong rồi, đã nhận %d vé.", spec.RewardTickets)
		else
			row.Body.Text = string.format("Mới được %d trên %d. Thưởng %d vé.", progress, spec.Target, spec.RewardTickets)
		end
	end

	local unlockedAchievements = tbl("UnlockedAchievements")
	local lifetimeStats = tbl("LifetimeStats")
	for achId, row in pairs(achievementRows) do
		local ach = GameConfig.ACHIEVEMENTS[achId]
		if unlockedAchievements[achId] == true then
			row.Title.Text = ach.Title .. " (đã xong)"
			row.Body.Text = string.format("%s. Đã nhận %d vé.", ach.Description, ach.RewardTickets)
		elseif ach.StatKey ~= nil and ach.Target ~= nil then
			local current = math.min(ach.Target, math.floor(tonumber(lifetimeStats[ach.StatKey]) or 0))
			row.Title.Text = ach.Title
			row.Body.Text = string.format("%s, mới được %d. Thưởng %d vé.", ach.Description, current, ach.RewardTickets)
		else
			row.Title.Text = ach.Title
			row.Body.Text = string.format("%s. Thưởng %d vé.", ach.Description, ach.RewardTickets)
		end
	end

	local function priceButton(button: any, cost: number)
		styleButton(button, if tickets >= cost then "chinh" else "khoa", string.format("%d vé", cost))
	end

	local selectedClass = if typeof(meta.SelectedClass) == "string" then meta.SelectedClass else "Driver"
	local unlockedClasses = tbl("UnlockedClasses")
	for clsId, row in pairs(classRows) do
		local cls = GameConfig.CLASSES[clsId]
		if selectedClass == clsId then
			styleButton(row.Button, "phu", "Đang làm")
		elseif unlockedClasses[clsId] == true or cls.CostTickets == 0 then
			styleButton(row.Button, "chinh", "Chọn")
		else
			priceButton(row.Button, cls.CostTickets)
		end
	end

	local selectedSkin = if typeof(meta.SelectedBusSkin) == "string" then meta.SelectedBusSkin else "ClassicYellow"
	local unlockedSkins = tbl("UnlockedBusSkins")
	for skinId, row in pairs(skinRows) do
		local skin = GameConfig.BUS_SKINS[skinId]
		if selectedSkin == skinId then
			styleButton(row.Button, "phu", "Đang sơn")
		elseif unlockedSkins[skinId] == true or (skin.CostTickets == 0 and skin.RequiredAchievement == nil) then
			styleButton(row.Button, "chinh", "Sơn màu này")
		elseif skin.RequiredAchievement ~= nil then
			styleButton(row.Button, "khoa", "Chưa mở")
		else
			priceButton(row.Button, skin.CostTickets)
		end
	end

	local busUpgrades = tbl("BusUpgrades")
	for upgId, row in pairs(upgradeRows) do
		local upg = GameConfig.BUS_UPGRADES[upgId]
		local level = math.clamp(math.floor(tonumber(busUpgrades[upgId]) or 0), 0, upg.MaxLevel)
		row.Title.Text = if level > 0
			then string.format("%s, đã nâng %d trên %d lần", upg.DisplayName, level, upg.MaxLevel)
			else upg.DisplayName
		if level >= upg.MaxLevel then
			styleButton(row.Button, "phu", "Tốt nhất rồi")
		else
			priceButton(row.Button, upg.Costs[level + 1] or 100)
		end
	end
end)

-- ===== Cuối chuyến =====

local summaryToken = 0
RemotesInit.GetEvent("ExpeditionSummaryUpdate").OnClientEvent:Connect(function(payload: { [string]: any })
	summaryToken += 1
	local myToken = summaryToken
	if payload.Close == true then
		ticket.Visible = false
		return
	end
	local function num(key: string, fallback: number): number
		return if typeof(payload[key]) == "number" then payload[key] else fallback
	end
	local isVictory = payload.IsVictory == true
	local distKm = num("DistanceKm", 0)
	local runTime = num("RunTimeSeconds", 0)
	local bestTime = num("BestVictoryTimeSec", 0)

	setBookOpen(false)
	quickPingRow.Visible = false
	talkBox.Visible = false
	bannerLabel.Visible = false

	ticketTitle.Text = if typeof(payload.Title) == "string" then payload.Title else "Hết chuyến"
	ticketReason.Text = if typeof(payload.Reason) == "string" then payload.Reason else ""
	ticketRun.Text = string.format(
		"Đi được %s km trong %s, nhận %d vé",
		formatKm(distKm),
		formatClockTime(runTime),
		math.floor(num("EarnedTickets", 0))
	)
	if payload.NewSpeedRecord == true then
		ticketBest.Text = "Chuyến nhanh nhất từ trước tới giờ của bạn."
	elseif bestTime > 0 then
		ticketBest.Text = string.format("Chuyến nhanh nhất của bạn: %s.", formatClockTime(bestTime))
	else
		ticketBest.Text = string.format("Xa nhất từng tới: km %s.", formatKm(num("BestDistanceKm", distKm)))
	end

	local names: { string } = {}
	if typeof(payload.GuestNames) == "table" then
		for _, name in ipairs(payload.GuestNames) do
			table.insert(names, tostring(name))
		end
	end
	if #names > 0 then
		ticketGuests.Text = string.format("Đã đưa về: %s. Tiền xe %d vé.", table.concat(names, ", "), num("GuestFares", 0))
	else
		ticketGuests.Text = "Chuyến này chưa đưa được ai về tới nơi."
	end
	ticketTeam.Text = if typeof(payload.MvpLine) == "string" then payload.MvpLine else ""

	stamp.Text = if isVictory then "Đã tới" else "Bỏ dở"
	ticket.Visible = true
	if motionOk() then
		stampScale.Scale = 1.7
		stamp.TextTransparency = 1
		task.delay(0.35, function()
			if summaryToken == myToken then
				stamp.TextTransparency = 0
				TweenService:Create(
					stampScale,
					TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ Scale = 1 }
				):Play()
			end
		end)
	end

	task.spawn(function()
		for sec = math.max(1, math.floor(num("IntermissionSeconds", GameConfig.INTERMISSION_SECONDS))), 1, -1 do
			if summaryToken ~= myToken then
				return
			end
			ticketNext.Text = string.format("Chuyến sau khởi hành trong %d giây.", sec)
			task.wait(1)
		end
		if summaryToken == myToken then
			ticket.Visible = false
		end
	end)
end)

Workspace.ChildAdded:Connect(function(child: Instance)
	if child.Name == "NightBus" then
		task.defer(refreshDriverSeatHint)
	end
end)

-- ===== Đồng đội =====

local downedTeammateHighlights: { [Player]: Highlight } = {}

local function clearTeammateHighlight(plr: Player)
	local hl = downedTeammateHighlights[plr]
	if hl then
		hl:Destroy()
		downedTeammateHighlights[plr] = nil
	end
end
Players.PlayerRemoving:Connect(clearTeammateHighlight)

local function refreshSquad()
	local playersList = Players:GetPlayers()
	squadPanel.Visible = #playersList >= 2
	local driverSeat = findDriverSeat()
	local seatOcc = if driverSeat then driverSeat.Occupant else nil
	local occParent = if seatOcc then seatOcc.Parent else nil
	local activeDriver = if occParent and occParent:IsA("Model")
		then Players:GetPlayerFromCharacter(occParent)
		else nil

	local myChar = localPlayer.Character
	local myRoot = if myChar then myChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil

	for rowIdx, rowUI in ipairs(squadRows) do
		local plr = playersList[rowIdx]
		rowUI.Row.Visible = plr ~= nil
		if plr then
			local isDowned = plr:GetAttribute("IsDowned") == true
			local char = plr.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			local hpRatio = if isDowned
				then 0
				elseif hum and hum.MaxHealth > 0 then math.clamp(hum.Health / hum.MaxHealth, 0, 1)
				else 1

			local note = ""
			if isDowned then
				note = ", bị gục"
			elseif plr == activeDriver then
				note = ", cầm lái"
			elseif plr ~= localPlayer and myRoot and root then
				local meters = math.floor((root.Position - myRoot.Position).Magnitude * 0.28 + 0.5)
				if meters > 15 then
					note = string.format(", cách %d m", meters)
				end
			end
			rowUI.NameLabel.Text = (if plr == localPlayer then "Bạn" else plr.DisplayName) .. note
			local hurt = isDowned or hpRatio <= 0.3
			rowUI.NameLabel.TextColor3 = if hurt then COLOR.Danger else COLOR.Bone
			rowUI.HpFill.Size = UDim2.fromScale(hpRatio, 1)
			rowUI.HpFill.BackgroundColor3 = if hurt then COLOR.Danger else COLOR.Bone
		end
	end

	-- Đồng đội bị gục hiện viền đỏ xuyên qua sương để dễ tìm
	for _, plr in ipairs(playersList) do
		local char = plr.Character
		if plr ~= localPlayer and plr:GetAttribute("IsDowned") == true and char and char.Parent then
			local existing = downedTeammateHighlights[plr]
			if existing and existing.Parent ~= char then
				clearTeammateHighlight(plr)
				existing = nil
			end
			if not existing then
				downedTeammateHighlights[plr] = make("Highlight", {
					Name = "TeammateDownedBeacon",
					Adornee = char,
					FillColor = COLOR.Danger,
					FillTransparency = 0.55,
					OutlineColor = COLOR.Bone,
					OutlineTransparency = 0,
					DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
				}, char)
			end
		else
			clearTeammateHighlight(plr)
		end
	end
end

task.spawn(function()
	while true do
		task.wait(0.25)
		refreshSquad()
	end
end)

bindCameraViewport()
refreshBag({})
refreshDriverSeatHint()
