--!strict
-- Giao diện Mobile-First HUD cho Game 1 (v2.0):
-- Tự động co giãn UIScale theo kích thước màn hình điện thoại, ScrollingFrame Shop đầy đủ gói & nút [X] đóng gọn.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))
local HudLayout = require(script.Parent:WaitForChild("HudLayout"))
local WaypointController = require(script.Parent:WaitForChild("WaypointController"))

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "NightBusHUD"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = false
screenGui.Parent = playerGui

local uiScale = Instance.new("UIScale")
uiScale.Parent = screenGui

local function refreshResponsiveScale()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local vp = cam.ViewportSize
	local minRatio = math.min(vp.X / 920, vp.Y / 520)
	uiScale.Scale = math.clamp(minRatio, 0.68, 1.05)
end
local cameraConn: RBXScriptConnection? = nil
local function bindCameraViewport()
	if cameraConn then
		cameraConn:Disconnect()
		cameraConn = nil
	end
	local cam = Workspace.CurrentCamera
	if cam then
		refreshResponsiveScale()
		cameraConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(refreshResponsiveScale)
	end
end
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCameraViewport)
bindCameraViewport()

local function addCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function formatClockTime(totalSec: number): string
	local secs = math.max(0, math.floor(totalSec))
	return string.format("%02d:%02d", math.floor(secs / 60), secs % 60)
end

-- 1. Bảng Đồng Hồ Trung Tâm Cạnh Trên (kèm Thanh Tiến Trình Tuyến Đường 0 - 80 KM)
local topBar = Instance.new("Frame")
topBar.Name = "TopDashboard"
topBar.AnchorPoint = Vector2.new(0.5, 0)
topBar.Position = UDim2.new(0.5, 0, 0, 8)
topBar.Size = UDim2.fromOffset(470, 86)
topBar.BackgroundColor3 = Color3.fromRGB(18, 21, 28)
topBar.BackgroundTransparency = 0.15
topBar.Parent = screenGui
addCorner(topBar, 12)

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(70, 80, 100)
stroke.Thickness = 1.5
stroke.Parent = topBar

local kmLabel = Instance.new("TextLabel")
kmLabel.Position = UDim2.fromOffset(12, 4)
kmLabel.Size = UDim2.new(1, -76, 0, 22)
kmLabel.BackgroundTransparency = 1
kmLabel.Font = Enum.Font.GothamBold
kmLabel.TextSize = 15
kmLabel.TextScaled = true
kmLabel.TextColor3 = Color3.fromRGB(255, 220, 110)
kmLabel.Text = "HÀNH TRÌNH: 0.0 / 80.0 KM  |  TỐC ĐỘ: 0"
kmLabel.Parent = topBar

local kmSizeConstraint = Instance.new("UITextSizeConstraint")
kmSizeConstraint.MaxTextSize = 15
kmSizeConstraint.MinTextSize = 10
kmSizeConstraint.Parent = kmLabel

local btnGuide = Instance.new("TextButton")
btnGuide.Name = "SurvivalGuideButton"
btnGuide.AnchorPoint = Vector2.new(1, 0)
btnGuide.Position = UDim2.new(1, -8, 0, 4)
btnGuide.Size = UDim2.fromOffset(24, 22)
btnGuide.BackgroundColor3 = Color3.fromRGB(52, 88, 145)
btnGuide.Font = Enum.Font.GothamBlack
btnGuide.TextSize = 13
btnGuide.TextColor3 = Color3.fromRGB(255, 235, 145)
btnGuide.Text = "?"
btnGuide.Parent = topBar
addCorner(btnGuide, 6)

local btnSettings = Instance.new("TextButton")
btnSettings.Name = "SettingsButton"
btnSettings.AnchorPoint = Vector2.new(1, 0)
btnSettings.Position = UDim2.new(1, -36, 0, 4)
btnSettings.Size = UDim2.fromOffset(24, 22)
btnSettings.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
btnSettings.Font = Enum.Font.GothamBold
btnSettings.TextSize = 13
btnSettings.TextColor3 = Color3.fromRGB(226, 232, 240)
btnSettings.Text = "⚙"
btnSettings.Parent = topBar
addCorner(btnSettings, 6)

local routeTrack = Instance.new("Frame")
routeTrack.Name = "RouteProgressTrack"
routeTrack.Position = UDim2.fromOffset(12, 30)
routeTrack.Size = UDim2.new(1, -24, 0, 10)
routeTrack.BackgroundColor3 = Color3.fromRGB(34, 38, 50)
routeTrack.BorderSizePixel = 0
routeTrack.Parent = topBar
addCorner(routeTrack, 5)

-- Đánh dấu vùng Tuyến Đèo Bão Tuyết (30 - 80 KM) trên thanh tiến trình
local snowZoneRatio = math.clamp(GameConfig.CURRENT_UPDATE.SnowZoneStartKm / GameConfig.TARGET_DISTANCE_KM, 0, 1)
local snowTrackTint = Instance.new("Frame")
snowTrackTint.Name = "SnowZoneTint"
snowTrackTint.Position = UDim2.fromScale(snowZoneRatio, 0)
snowTrackTint.Size = UDim2.fromScale(1 - snowZoneRatio, 1)
snowTrackTint.BackgroundColor3 = Color3.fromRGB(40, 74, 104)
snowTrackTint.BorderSizePixel = 0
snowTrackTint.Parent = routeTrack
addCorner(snowTrackTint, 5)

local routeFill = Instance.new("Frame")
routeFill.Name = "RouteProgressFill"
routeFill.Size = UDim2.fromScale(0, 1)
routeFill.BackgroundColor3 = Color3.fromRGB(255, 205, 70)
routeFill.BorderSizePixel = 0
routeFill.ZIndex = 2
routeFill.Parent = routeTrack
addCorner(routeFill, 5)

for stationIdx = 1, 7 do
	local tickMark = Instance.new("Frame")
	tickMark.Name = "MilestoneTick_" .. tostring(stationIdx)
	tickMark.AnchorPoint = Vector2.new(0.5, 0)
	tickMark.Position = UDim2.fromScale(stationIdx / 8, 0)
	tickMark.Size = UDim2.new(0, 2, 1, 0)
	tickMark.BackgroundColor3 = if stationIdx == 3
		then Color3.fromRGB(130, 235, 255)
		else Color3.fromRGB(185, 195, 215)
	tickMark.BackgroundTransparency = 0.45
	tickMark.BorderSizePixel = 0
	tickMark.ZIndex = 3
	tickMark.Parent = routeTrack
end

local routeBusDot = Instance.new("Frame")
routeBusDot.Name = "RouteBusMarker"
routeBusDot.AnchorPoint = Vector2.new(0.5, 0.5)
routeBusDot.Position = UDim2.fromScale(0, 0.5)
routeBusDot.Size = UDim2.fromOffset(10, 12)
routeBusDot.BackgroundColor3 = Color3.fromRGB(255, 240, 150)
routeBusDot.BorderSizePixel = 0
routeBusDot.ZIndex = 4
routeBusDot.Parent = routeTrack
addCorner(routeBusDot, 4)

local function createGaugeLabel(index: number, defaultText: string, color: Color3): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Position = UDim2.new((index - 1) * 0.25, 6, 0, 48)
	lbl.Size = UDim2.new(0.25, -12, 0, 30)
	lbl.BackgroundColor3 = Color3.fromRGB(28, 32, 42)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 13
	lbl.TextColor3 = color
	lbl.Text = defaultText
	lbl.Parent = topBar
	addCorner(lbl, 7)
	return lbl
end

local fuelLabel = createGaugeLabel(1, "XĂNG: 100%", Color3.fromRGB(255, 115, 95))
local batteryLabel = createGaugeLabel(2, "ĐIỆN: 100%", Color3.fromRGB(95, 210, 255))
local armorLabel = createGaugeLabel(3, "GIÁP: 100%", Color3.fromRGB(190, 205, 220))
local hullLabel = createGaugeLabel(4, "KHUNG: 250", Color3.fromRGB(120, 235, 145))

local armorAlertStroke = Instance.new("UIStroke")
armorAlertStroke.Name = "ArmorAlertStroke"
armorAlertStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
armorAlertStroke.Color = Color3.fromRGB(255, 95, 75)
armorAlertStroke.Thickness = 2.2
armorAlertStroke.Transparency = 1
armorAlertStroke.Enabled = false
armorAlertStroke.Parent = armorLabel

local function createGaugeAlertStroke(parentLbl: TextLabel, strokeColor: Color3): UIStroke
	local st = Instance.new("UIStroke")
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Color = strokeColor
	st.Thickness = 2.0
	st.Transparency = 0.15
	st.Enabled = false
	st.Parent = parentLbl
	return st
end

local fuelAlertStroke = createGaugeAlertStroke(fuelLabel, Color3.fromRGB(255, 85, 65))
local batteryAlertStroke = createGaugeAlertStroke(batteryLabel, Color3.fromRGB(80, 205, 255))
local hullAlertStroke = createGaugeAlertStroke(hullLabel, Color3.fromRGB(255, 75, 75))

-- 2. Banner Cảnh Báo Sự Kiện (tự giãn chiều cao theo nội dung để không bị cắt chữ)
local bannerLabel = Instance.new("TextLabel")
bannerLabel.AnchorPoint = Vector2.new(0.5, 0)
bannerLabel.Position = UDim2.new(0.5, 0, 0, 100)
bannerLabel.Size = UDim2.fromOffset(520, 0)
bannerLabel.AutomaticSize = Enum.AutomaticSize.Y
bannerLabel.BackgroundColor3 = Color3.fromRGB(22, 24, 32)
bannerLabel.BackgroundTransparency = 0.18
bannerLabel.Font = Enum.Font.GothamBold
bannerLabel.TextSize = 13
bannerLabel.TextWrapped = true
bannerLabel.TextColor3 = Color3.fromRGB(130, 235, 255)
bannerLabel.Text = GameConfig.CURRENT_UPDATE.Title .. " | Bước lên bậc cửa phải & ngồi vào Ghế Lái để xuất phát!"
bannerLabel.Visible = true
bannerLabel.Parent = screenGui
addCorner(bannerLabel, 8)

local bannerMinSize = Instance.new("UISizeConstraint")
bannerMinSize.MinSize = Vector2.new(520, 36)
bannerMinSize.Parent = bannerLabel

local bannerPadding = Instance.new("UIPadding")
bannerPadding.PaddingTop = UDim.new(0, 6)
bannerPadding.PaddingBottom = UDim.new(0, 6)
bannerPadding.PaddingLeft = UDim.new(0, 10)
bannerPadding.PaddingRight = UDim.new(0, 10)
bannerPadding.Parent = bannerLabel

-- 3. Túi Vật Phẩm Đang Cầm & Bảng Sinh Lực Tổ Đội (gọn cạnh trái, tách hoàn toàn Joystick Mobile)
local bagLabel = Instance.new("TextLabel")
bagLabel.Position = UDim2.new(0, 10, 0, 102)
bagLabel.Size = UDim2.fromOffset(184, 60)
bagLabel.BackgroundColor3 = Color3.fromRGB(20, 24, 32)
bagLabel.BackgroundTransparency = 0.22
bagLabel.Font = Enum.Font.GothamMedium
bagLabel.TextSize = 11
bagLabel.TextWrapped = true
bagLabel.TextXAlignment = Enum.TextXAlignment.Left
bagLabel.TextColor3 = Color3.fromRGB(230, 235, 245)
bagLabel.Text = "  Class: Tài Xế Đêm\n  Túi đồ: Trống"
bagLabel.Parent = screenGui
addCorner(bagLabel, 9)

type SquadRowUI = {
	RowFrame: Frame,
	NameLabel: TextLabel,
	HpFill: Frame,
}

local squadPanel = Instance.new("Frame")
squadPanel.Name = "SquadStatusPanel"
squadPanel.Position = UDim2.new(0, 10, 0, 168)
squadPanel.Size = UDim2.fromOffset(184, 48)
squadPanel.BackgroundColor3 = Color3.fromRGB(18, 22, 30)
squadPanel.BackgroundTransparency = 0.22
squadPanel.Parent = screenGui
addCorner(squadPanel, 9)

local squadHeader = Instance.new("TextLabel")
squadHeader.Position = UDim2.fromOffset(8, 3)
squadHeader.Size = UDim2.new(1, -16, 0, 16)
squadHeader.BackgroundTransparency = 1
squadHeader.Font = Enum.Font.GothamBold
squadHeader.TextSize = 10
squadHeader.TextXAlignment = Enum.TextXAlignment.Left
squadHeader.TextColor3 = Color3.fromRGB(155, 195, 235)
squadHeader.Text = "TỔ ĐỘI (1/4)"
squadHeader.Parent = squadPanel

local squadRows: { SquadRowUI } = {}
for rowIdx = 1, 4 do
	local row = Instance.new("Frame")
	row.Name = "SquadRow_" .. tostring(rowIdx)
	row.Position = UDim2.fromOffset(6, 20 + (rowIdx - 1) * 24)
	row.Size = UDim2.new(1, -12, 0, 21)
	row.BackgroundColor3 = Color3.fromRGB(26, 31, 44)
	row.BackgroundTransparency = 0.2
	row.Visible = false
	row.Parent = squadPanel
	addCorner(row, 6)

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Position = UDim2.fromOffset(5, 1)
	nameLbl.Size = UDim2.new(1, -10, 0, 13)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.TextSize = 10
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	nameLbl.TextColor3 = Color3.fromRGB(230, 238, 250)
	nameLbl.Text = ""
	nameLbl.Parent = row

	local hpTrack = Instance.new("Frame")
	hpTrack.Position = UDim2.fromOffset(5, 15)
	hpTrack.Size = UDim2.new(1, -10, 0, 4)
	hpTrack.BackgroundColor3 = Color3.fromRGB(40, 46, 60)
	hpTrack.BorderSizePixel = 0
	hpTrack.Parent = row
	addCorner(hpTrack, 2)

	local hpFill = Instance.new("Frame")
	hpFill.Size = UDim2.fromScale(1, 1)
	hpFill.BackgroundColor3 = Color3.fromRGB(85, 225, 130)
	hpFill.BorderSizePixel = 0
	hpFill.Parent = hpTrack
	addCorner(hpFill, 2)

	table.insert(squadRows, {
		RowFrame = row,
		NameLabel = nameLbl,
		HpFill = hpFill,
	})
end

-- 4. Cụm Nút Điều Khiển Cảm Ứng 5 nút gọn (Giữa dưới, tránh Joystick trái & nút Jump phải)
local actionRow = Instance.new("Frame")
actionRow.AnchorPoint = Vector2.new(0.5, 1)
actionRow.Position = UDim2.new(0.5, 0, 1, -12)
actionRow.Size = UDim2.fromOffset(490, 44)
actionRow.BackgroundTransparency = 1
actionRow.Parent = screenGui

local function makeActionButton(idx: number, text: string, bg: Color3): TextButton
	local btn = Instance.new("TextButton")
	btn.Position = UDim2.new((idx - 1) * 0.2, 3, 0, 0)
	btn.Size = UDim2.new(0.2, -6, 1, 0)
	btn.BackgroundColor3 = bg
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 11
	btn.TextWrapped = true
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.Text = text
	btn.Parent = actionRow
	addCorner(btn, 9)
	return btn
end

local btnLights = makeActionButton(1, "ĐÈN PHA: BẬT [F]", Color3.fromRGB(215, 155, 35))
local btnHorn = makeActionButton(2, "CÒI & PHANH [H]", Color3.fromRGB(185, 65, 55))
local btnMedkit = makeActionButton(3, "HỒI MÁU [Q]", Color3.fromRGB(50, 155, 85))
local btnQuickPing = makeActionButton(4, "PING ĐỘI [G]", Color3.fromRGB(55, 130, 165))
local btnShop = makeActionButton(5, "CLASS & SHOP", Color3.fromRGB(65, 110, 205))

-- Thanh Giao Tiếp Nhanh 4 nút + nút Về Xe Khẩn Cấp [B] bật/tắt gọn ngay phía trên actionRow
local quickPingRow = Instance.new("Frame")
quickPingRow.Name = "QuickPingBar"
quickPingRow.AnchorPoint = Vector2.new(0.5, 1)
quickPingRow.Position = UDim2.new(0.5, 0, 1, -62)
quickPingRow.Size = UDim2.fromOffset(490, 34)
quickPingRow.BackgroundColor3 = Color3.fromRGB(18, 22, 32)
quickPingRow.BackgroundTransparency = 0.12
quickPingRow.Visible = false
quickPingRow.Parent = screenGui
addCorner(quickPingRow, 9)

local pingRemote = RemotesInit.GetEvent("QuickPingRequest")
local recallRemote = RemotesInit.GetEvent("RecallToBusRequest")
for pIdx, pingId in ipairs(GameConfig.QUICK_PING_ORDER) do
	local pSpec = GameConfig.QUICK_PINGS[pingId]
	if pSpec then
		local pBtn = Instance.new("TextButton")
		pBtn.Position = UDim2.new((pIdx - 1) * 0.2, 3, 0, 3)
		pBtn.Size = UDim2.new(0.2, -6, 1, -6)
		pBtn.BackgroundColor3 = Color3.fromRGB(34, 42, 60)
		pBtn.Font = Enum.Font.GothamBold
		pBtn.TextSize = 10
		pBtn.TextWrapped = true
		pBtn.TextColor3 = pSpec.Color
		pBtn.Text = pSpec.Text
		pBtn.Parent = quickPingRow
		addCorner(pBtn, 7)
		pBtn.Activated:Connect(function()
			pingRemote:FireServer(pingId)
			quickPingRow.Visible = false
		end)
	end
end

local recallBtn = Instance.new("TextButton")
recallBtn.Name = "RecallToBusButton"
recallBtn.Position = UDim2.new(0.8, 3, 0, 3)
recallBtn.Size = UDim2.new(0.2, -6, 1, -6)
recallBtn.BackgroundColor3 = Color3.fromRGB(48, 128, 92)
recallBtn.Font = Enum.Font.GothamBold
recallBtn.TextSize = 10
recallBtn.TextWrapped = true
recallBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
recallBtn.Text = "VỀ XE [B]"
recallBtn.Parent = quickPingRow
addCorner(recallBtn, 7)
recallBtn.Activated:Connect(function()
	recallRemote:FireServer()
	quickPingRow.Visible = false
end)

-- 5. Bảng Modal Chọn Class, Sơn Xe, Giftcode & Shop Robux (Có ScrollingFrame & Nút Đóng [X])
local shopFrame = Instance.new("Frame")
shopFrame.AnchorPoint = Vector2.new(0.5, 0.5)
shopFrame.Position = UDim2.fromScale(0.5, 0.5)
shopFrame.Size = UDim2.fromOffset(454, 344)
shopFrame.BackgroundColor3 = Color3.fromRGB(20, 23, 32)
shopFrame.Visible = false
shopFrame.Parent = screenGui
addCorner(shopFrame, 14)

local shopStroke = Instance.new("UIStroke")
shopStroke.Color = Color3.fromRGB(95, 125, 175)
shopStroke.Thickness = 1.5
shopStroke.Parent = shopFrame

local shopTitle = Instance.new("TextLabel")
shopTitle.Position = UDim2.fromOffset(14, 0)
shopTitle.Size = UDim2.new(1, -56, 0, 38)
shopTitle.BackgroundTransparency = 1
shopTitle.Font = Enum.Font.GothamBold
shopTitle.TextSize = 14
shopTitle.TextXAlignment = Enum.TextXAlignment.Left
shopTitle.TextColor3 = Color3.fromRGB(255, 220, 110)
shopTitle.Text = "CLASS, SƠN XE & SHOP  |  VÉ VÀNG: 50"
shopTitle.Parent = shopFrame

local closeBtn = Instance.new("TextButton")
closeBtn.AnchorPoint = Vector2.new(1, 0)
closeBtn.Position = UDim2.new(1, -8, 0, 6)
closeBtn.Size = UDim2.fromOffset(30, 26)
closeBtn.BackgroundColor3 = Color3.fromRGB(185, 55, 55)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 14
closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
closeBtn.Text = "X"
closeBtn.Parent = shopFrame
addCorner(closeBtn, 7)

closeBtn.Activated:Connect(function()
	shopFrame.Visible = false
end)

-- Thanh nhập Giftcode tân thủ cố định trên đầu bảng CLASS & SHOP
local giftcodeBar = Instance.new("Frame")
giftcodeBar.Name = "GiftcodeBar"
giftcodeBar.Position = UDim2.fromOffset(12, 40)
giftcodeBar.Size = UDim2.new(1, -24, 0, 34)
giftcodeBar.BackgroundTransparency = 1
giftcodeBar.Parent = shopFrame

local giftcodeBox = Instance.new("TextBox")
giftcodeBox.Name = "GiftcodeInput"
giftcodeBox.Position = UDim2.fromOffset(0, 0)
giftcodeBox.Size = UDim2.new(1, -104, 1, 0)
giftcodeBox.BackgroundColor3 = Color3.fromRGB(30, 35, 48)
giftcodeBox.Font = Enum.Font.GothamBold
giftcodeBox.TextSize = 12
giftcodeBox.TextColor3 = Color3.fromRGB(245, 248, 255)
giftcodeBox.PlaceholderColor3 = Color3.fromRGB(150, 162, 185)
giftcodeBox.PlaceholderText = "Nhập Giftcode (SNOWPASS11, NIGHTBUS80, FOGDRIVER)..."
giftcodeBox.ClearTextOnFocus = false
giftcodeBox.Text = ""
giftcodeBox.Parent = giftcodeBar
addCorner(giftcodeBox, 8)

local giftcodeStroke = Instance.new("UIStroke")
giftcodeStroke.Color = Color3.fromRGB(80, 105, 145)
giftcodeStroke.Thickness = 1
giftcodeStroke.Parent = giftcodeBox

local redeemBtn = Instance.new("TextButton")
redeemBtn.Name = "RedeemGiftcodeButton"
redeemBtn.AnchorPoint = Vector2.new(1, 0)
redeemBtn.Position = UDim2.new(1, 0, 0, 0)
redeemBtn.Size = UDim2.fromOffset(96, 34)
redeemBtn.BackgroundColor3 = Color3.fromRGB(48, 165, 95)
redeemBtn.Font = Enum.Font.GothamBold
redeemBtn.TextSize = 12
redeemBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
redeemBtn.Text = "NHẬP MÃ"
redeemBtn.Parent = giftcodeBar
addCorner(redeemBtn, 8)

local function submitGiftcode()
	local raw = giftcodeBox.Text
	RemotesInit.GetEvent("RedeemGiftcodeRequest"):FireServer(raw)
	giftcodeBox.Text = ""
end

redeemBtn.Activated:Connect(submitGiftcode)
giftcodeBox.FocusLost:Connect(function(enterPressed: boolean)
	if enterPressed then
		submitGiftcode()
	end
end)

local scrollList = Instance.new("ScrollingFrame")
scrollList.Position = UDim2.fromOffset(12, 82)
scrollList.Size = UDim2.new(1, -24, 1, -92)
scrollList.BackgroundTransparency = 1
scrollList.BorderSizePixel = 0
scrollList.ScrollBarThickness = 5
scrollList.AutomaticCanvasSize = Enum.AutomaticSize.Y
scrollList.CanvasSize = UDim2.fromOffset(0, 0)
scrollList.Parent = shopFrame

local uiList = Instance.new("UIListLayout")
uiList.Padding = UDim.new(0, 6)
uiList.Parent = scrollList

local function addSectionHeader(titleText: string)
	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, -8, 0, 20)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.GothamBold
	header.TextSize = 11
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.TextColor3 = Color3.fromRGB(160, 185, 225)
	header.Text = titleText
	header.Parent = scrollList
end

local function addModalRow(labelText: string, color: Color3, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, -8, 0, 34)
	b.BackgroundColor3 = color
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.TextWrapped = true
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.Text = labelText
	b.Parent = scrollList
	addCorner(b, 8)
	b.Activated:Connect(function()
		onClick()
	end)
	return b
end

addSectionHeader("0. NHIỆM VỤ NGÀY, ĐIỂM DANH & CHẾ ĐỘ VÔ TẬN")

local streakAndFriendLabel = Instance.new("TextLabel")
streakAndFriendLabel.Size = UDim2.new(1, -8, 0, 26)
streakAndFriendLabel.BackgroundColor3 = Color3.fromRGB(26, 34, 50)
streakAndFriendLabel.Font = Enum.Font.GothamBold
streakAndFriendLabel.TextSize = 11
streakAndFriendLabel.TextColor3 = Color3.fromRGB(255, 225, 115)
streakAndFriendLabel.Text = "Điểm danh: Ngày 1/7  |  Thưởng bạn bè: +0% Vé"
streakAndFriendLabel.Parent = scrollList
addCorner(streakAndFriendLabel, 7)

local questLabels: { [string]: TextLabel } = {}
for _, questId in ipairs(GameConfig.DAILY_QUEST_ORDER) do
	local qSpec = GameConfig.DAILY_QUESTS[questId]
	if qSpec then
		local qLbl = Instance.new("TextLabel")
		qLbl.Size = UDim2.new(1, -8, 0, 26)
		qLbl.BackgroundColor3 = Color3.fromRGB(28, 33, 46)
		qLbl.Font = Enum.Font.GothamMedium
		qLbl.TextSize = 11
		qLbl.TextXAlignment = Enum.TextXAlignment.Left
		qLbl.TextColor3 = Color3.fromRGB(215, 226, 244)
		qLbl.Text = string.format("  [0/%d] %s (+%d Vé)", qSpec.Target, qSpec.Title, qSpec.RewardTickets)
		qLbl.Parent = scrollList
		addCorner(qLbl, 7)
		questLabels[questId] = qLbl
	end
end

local endlessModeBtn = addModalRow(
	"CHẾ ĐỘ VÔ TẬN (ENDLESS 80+ KM): TẮT (Bật tại Bến <= 1.5 KM)",
	Color3.fromRGB(72, 68, 128),
	function()
		RemotesInit.GetEvent("ToggleEndlessModeRequest"):FireServer()
	end
)

local cargoContractBtn = addModalRow(
	"HỢP ĐỒNG HÀNG HÓA (+100 VÉ TẠI 80 KM | +12% XĂNG): ĐANG TẮT",
	Color3.fromRGB(110, 88, 42),
	function()
		RemotesInit.GetEvent("ToggleCargoContractRequest"):FireServer()
	end
)

local nightmareModeBtn = addModalRow(
	"CHẾ ĐỘ ÁC MỘNG (+50% VÉ VÀNG | QUÁI +35%): ĐANG TẮT (Bật tại Bến)",
	Color3.fromRGB(108, 46, 56),
	function()
		RemotesInit.GetEvent("ToggleNightmareModeRequest"):FireServer()
	end
)

local settingsRemote = RemotesInit.GetEvent("UpdateClientSettingsRequest")
local settingsHydratedFromServer = false
local graphicsQualityBtn: TextButton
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

local function refreshGraphicsQualityButton()
	local q = getCurrentGraphicsQuality()
	if q == 1 then
		graphicsQualityBtn.Text = "MỨC ĐỒ HỌA: [THẤP - MOBILE FPS] (Tắt bóng & hạt — Nhấn để đổi)"
		graphicsQualityBtn.BackgroundColor3 = Color3.fromRGB(46, 138, 92)
	elseif q == 3 then
		graphicsQualityBtn.Text = "MỨC ĐỒ HỌA: [CAO - ĐIỆN ẢNH] (Bloom, SunRays, Bụi bánh — Nhấn để đổi)"
		graphicsQualityBtn.BackgroundColor3 = Color3.fromRGB(132, 72, 168)
	else
		graphicsQualityBtn.Text = "MỨC ĐỒ HỌA: [TRUNG BÌNH - CÂN BẰNG] (Mặc định — Nhấn để đổi)"
		graphicsQualityBtn.BackgroundColor3 = Color3.fromRGB(54, 92, 148)
	end
end

graphicsQualityBtn = addModalRow(
	"MỨC ĐỒ HỌA: [TRUNG BÌNH - CÂN BẰNG] (Mặc định — Nhấn để đổi)",
	Color3.fromRGB(54, 92, 148),
	function()
		settingsHydratedFromServer = true
		local currentQ = getCurrentGraphicsQuality()
		local nextQ = (currentQ % 3) + 1
		localPlayer:SetAttribute("GraphicsQuality", nextQ)
		localPlayer:SetAttribute("LowGraphicsMode", nextQ == 1)
		refreshGraphicsQualityButton()
		settingsRemote:FireServer("GraphicsQuality", nextQ)
	end
)
refreshGraphicsQualityButton()

local ambientAudioBtn: TextButton
local function refreshAmbientAudioButton()
	local isMuted = localPlayer:GetAttribute("AmbientAudioMuted") == true
	if isMuted then
		ambientAudioBtn.Text = "ÂM THANH MÔI TRƯỜNG (GIÓ/SẤM/NHỊP TIM): ĐANG TẮT"
		ambientAudioBtn.BackgroundColor3 = Color3.fromRGB(98, 62, 68)
	else
		ambientAudioBtn.Text = "ÂM THANH MÔI TRƯỜNG (GIÓ/SẤM/NHỊP TIM): ĐANG BẬT"
		ambientAudioBtn.BackgroundColor3 = Color3.fromRGB(54, 96, 118)
	end
end

ambientAudioBtn = addModalRow(
	"ÂM THANH MÔI TRƯỜNG (GIÓ/SẤM/NHỊP TIM): ĐANG BẬT",
	Color3.fromRGB(54, 96, 118),
	function()
		settingsHydratedFromServer = true
		local nextVal = localPlayer:GetAttribute("AmbientAudioMuted") ~= true
		localPlayer:SetAttribute("AmbientAudioMuted", nextVal)
		refreshAmbientAudioButton()
		settingsRemote:FireServer("AmbientAudioMuted", nextVal)
	end
)
refreshAmbientAudioButton()

addSectionHeader("1. CHỌN CLASS NHÂN VẬT")
local classButtons: { [string]: TextButton } = {}
for _, clsId in ipairs({ "Driver", "Scout", "Medic", "Mechanic" }) do
	local cls = GameConfig.CLASSES[clsId]
	local priceTag = if cls.CostTickets == 0 then "Miễn phí" else (tostring(cls.CostTickets) .. " Vé Vàng")
	local btn = addModalRow(string.format("Class: %s (%s) - %s", cls.DisplayName, priceTag, cls.Description), Color3.fromRGB(48, 75, 125), function()
		RemotesInit.GetEvent("SelectClassRequest"):FireServer(clsId)
	end)
	classButtons[clsId] = btn
end

local function makeBusSkinViewport(parent: Instance, skin: GameConfig.BusSkinSpec): (ViewportFrame, Model)
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Preview3D_" .. skin.Id
	vp.Size = UDim2.fromOffset(52, 44)
	vp.Position = UDim2.fromOffset(0, 2)
	vp.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
	vp.Ambient = Color3.fromRGB(220, 224, 238)
	vp.LightColor = Color3.fromRGB(255, 252, 240)
	vp.LightDirection = Vector3.new(-1, -1.2, -0.8)
	vp.BorderSizePixel = 0
	vp.Parent = parent
	addCorner(vp, 8)
	local vpStroke = Instance.new("UIStroke")
	vpStroke.Color = skin.AccentColor
	vpStroke.Thickness = 1.4
	vpStroke.Parent = vp

	local wm = Instance.new("WorldModel")
	wm.Parent = vp
	local model = Instance.new("Model")
	model.Name = "BusPreview"

	local function addPart(name: string, size: Vector3, col: Color3, mat: Enum.Material, offset: CFrame): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = col
		p.Material = mat
		p.Anchored = true
		p.CanCollide = false
		p.CFrame = offset
		p.Parent = model
		return p
	end

	local body = addPart("Body", Vector3.new(1.1, 0.72, 2.3), skin.SideWallColor, skin.Material, CFrame.new(0, 0.1, 0))
	addPart("Stripe", Vector3.new(1.14, 0.18, 2.34), skin.AccentColor, Enum.Material.SmoothPlastic, CFrame.new(0, -0.05, 0))
	addPart("Roof", Vector3.new(1.06, 0.14, 2.22), skin.RoofColor, Enum.Material.SmoothPlastic, CFrame.new(0, 0.50, 0))
	addPart("Windshield", Vector3.new(0.96, 0.34, 0.08), Color3.fromRGB(125, 211, 252), Enum.Material.Glass, CFrame.new(0, 0.24, -1.14))
	addPart("HeadlightL", Vector3.new(0.20, 0.14, 0.08), Color3.fromRGB(254, 240, 138), Enum.Material.Neon, CFrame.new(-0.34, -0.08, -1.16))
	addPart("HeadlightR", Vector3.new(0.20, 0.14, 0.08), Color3.fromRGB(254, 240, 138), Enum.Material.Neon, CFrame.new(0.34, -0.08, -1.16))
	addPart("WheelFL", Vector3.new(0.18, 0.38, 0.38), Color3.fromRGB(20, 22, 28), Enum.Material.SmoothPlastic, CFrame.new(-0.56, -0.28, -0.72))
	addPart("WheelFR", Vector3.new(0.18, 0.38, 0.38), Color3.fromRGB(20, 22, 28), Enum.Material.SmoothPlastic, CFrame.new(0.56, -0.28, -0.72))
	addPart("WheelRL", Vector3.new(0.18, 0.38, 0.38), Color3.fromRGB(20, 22, 28), Enum.Material.SmoothPlastic, CFrame.new(-0.56, -0.28, 0.72))
	addPart("WheelRR", Vector3.new(0.18, 0.38, 0.38), Color3.fromRGB(20, 22, 28), Enum.Material.SmoothPlastic, CFrame.new(0.56, -0.28, 0.72))
	model.PrimaryPart = body
	model.Parent = wm

	local cam = Instance.new("Camera")
	cam.FieldOfView = 42
	cam.CFrame = CFrame.lookAt(Vector3.new(2.3, 1.05, -2.5), Vector3.new(0, 0.05, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam
	return vp, model
end

addSectionHeader("2. SƠN XE KHÁCH (ÁP DỤNG KHI CẦM LÁI TẠI BẾN <= 1.5 KM)")
local skinButtons: { [string]: TextButton } = {}
local skinPreviewModels: { Model } = {}
for _, skinId in ipairs(GameConfig.BUS_SKIN_ORDER) do
	local skin = GameConfig.BUS_SKINS[skinId]
	if skin then
		local priceTag = if skin.RequiredAchievement ~= nil
			then "Thành Tựu Ác Mộng"
			elseif skin.CostTickets == 0 then "Mặc định"
			else (tostring(skin.CostTickets) .. " Vé Vàng")
		local rowColor = if skin.RequiredAchievement ~= nil
			then Color3.fromRGB(132, 34, 62)
			elseif skin.CostTickets == 0 then Color3.fromRGB(42, 138, 86)
			else Color3.fromRGB(145, 92, 38)
		local row = Instance.new("Frame")
		row.Name = "SkinRow_" .. skinId
		row.Size = UDim2.new(1, -8, 0, 48)
		row.BackgroundTransparency = 1
		row.Parent = scrollList
		local _vp, busModel = makeBusSkinViewport(row, skin)
		table.insert(skinPreviewModels, busModel)

		local btn = Instance.new("TextButton")
		btn.Position = UDim2.fromOffset(58, 2)
		btn.Size = UDim2.new(1, -58, 0, 44)
		btn.BackgroundColor3 = rowColor
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 11
		btn.TextWrapped = true
		btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		btn.Text = string.format("Sơn xe: %s (%s) - %s", skin.DisplayName, priceTag, skin.Description)
		btn.Parent = row
		addCorner(btn, 8)
		local skinIdCopy = skinId
		btn.Activated:Connect(function()
			RemotesInit.GetEvent("SelectBusSkinRequest"):FireServer(skinIdCopy)
		end)
		skinButtons[skinId] = btn
	end
end

addSectionHeader("3. GARAGE NÂNG CẤP XE VĨNH VIỄN (CẤP 0-5 | ÁP DỤNG TẠI BẾN)")
local upgradeButtons: { [string]: TextButton } = {}
for _, upgId in ipairs(GameConfig.BUS_UPGRADE_ORDER) do
	local upg = GameConfig.BUS_UPGRADES[upgId]
	if upg then
		local firstCost = upg.Costs[1] or 80
		local btn = addModalRow(
			string.format(
				"Garage: %s [Lv.0/%d] | Nâng cấp: %d Vé (+%d%s/cấp)",
				upg.DisplayName,
				upg.MaxLevel,
				firstCost,
				upg.BonusPerLevel,
				upg.UnitLabel
			),
			Color3.fromRGB(54, 112, 138),
			function()
				RemotesInit.GetEvent("UpgradeBusStatRequest"):FireServer(upgId)
			end
		)
		upgradeButtons[upgId] = btn
	end
end

addSectionHeader("4. THÀNH TỰU NỘI BỘ (TỰ THƯỞNG VÉ VÀNG VĨNH VIỄN)")
local achievementLabels: { [string]: TextLabel } = {}
for _, achId in ipairs(GameConfig.ACHIEVEMENT_ORDER) do
	local ach = GameConfig.ACHIEVEMENTS[achId]
	if ach then
		local aLbl = Instance.new("TextLabel")
		aLbl.Size = UDim2.new(1, -8, 0, 28)
		aLbl.BackgroundColor3 = Color3.fromRGB(28, 33, 46)
		aLbl.Font = Enum.Font.GothamMedium
		aLbl.TextSize = 11
		aLbl.TextWrapped = true
		aLbl.TextXAlignment = Enum.TextXAlignment.Left
		aLbl.TextColor3 = Color3.fromRGB(210, 220, 238)
		aLbl.Text = string.format("  [CHƯA ĐẠT] %s: %s (+%d Vé)", ach.Title, ach.Description, ach.RewardTickets)
		aLbl.Parent = scrollList
		addCorner(aLbl, 7)
		achievementLabels[achId] = aLbl
	end
end

addSectionHeader("5. GÓI TIẾP TẾ & QUYỀN LỢI ROBUX")
addModalRow("[ROBUX] Tiếp Tế Đầy 100% Xăng & Ắc-Quy", Color3.fromRGB(185, 115, 35), function()
	RemotesInit.GetEvent("ShopPurchaseRequest"):FireServer("Product", "EmergencySupplyDrop")
end)

addModalRow("[ROBUX] Hồi Sinh Toàn Đội Ngay Trên Xe", Color3.fromRGB(45, 150, 85), function()
	RemotesInit.GetEvent("ShopPurchaseRequest"):FireServer("Product", "ReviveSelfOrTeam")
end)

addModalRow("[ROBUX] Mua Túi +250 Vé Vàng", Color3.fromRGB(195, 145, 30), function()
	RemotesInit.GetEvent("ShopPurchaseRequest"):FireServer("Product", "TicketPack250")
end)

addModalRow("[PASS] VIP Mở Vĩnh Viễn Thợ Máy Bậc Thầy", Color3.fromRGB(95, 75, 175), function()
	RemotesInit.GetEvent("ShopPurchaseRequest"):FireServer("Gamepass", "VIP_MechanicClass")
end)

addModalRow("[PASS] Đèn Pha UV (-25% Điện & Cốp 5 Đồ)", Color3.fromRGB(45, 125, 165), function()
	RemotesInit.GetEvent("ShopPurchaseRequest"):FireServer("Gamepass", "UVHeadlightPass")
end)

addModalRow("[PASS] Nhân Đôi Vé Vàng Mọi Trạm (x2)", Color3.fromRGB(145, 60, 175), function()
	RemotesInit.GetEvent("ShopPurchaseRequest"):FireServer("Gamepass", "DoubleTicketsPass")
end)

-- 5B. Bảng Tổng Kết Chuyến Xe (Expedition Summary Modal trong 12s nghỉ chuyển chuyến)
local summaryFrame = Instance.new("Frame")
summaryFrame.Name = "ExpeditionSummaryModal"
summaryFrame.AnchorPoint = Vector2.new(0.5, 0.5)
summaryFrame.Position = UDim2.fromScale(0.5, 0.5)
summaryFrame.Size = UDim2.fromOffset(468, 314)
summaryFrame.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
summaryFrame.BackgroundTransparency = 0.04
summaryFrame.ZIndex = 20
summaryFrame.Visible = false
summaryFrame.Parent = screenGui
addCorner(summaryFrame, 14)

local summaryStroke = Instance.new("UIStroke")
summaryStroke.Color = Color3.fromRGB(90, 235, 140)
summaryStroke.Thickness = 2
summaryStroke.Parent = summaryFrame

local summaryTitle = Instance.new("TextLabel")
summaryTitle.Position = UDim2.fromOffset(16, 14)
summaryTitle.Size = UDim2.new(1, -32, 0, 32)
summaryTitle.BackgroundTransparency = 1
summaryTitle.Font = Enum.Font.GothamBlack
summaryTitle.TextSize = 18
summaryTitle.TextWrapped = true
summaryTitle.TextColor3 = Color3.fromRGB(95, 245, 145)
summaryTitle.Text = "TỔNG KẾT CHUYẾN XE ĐÊM"
summaryTitle.ZIndex = 21
summaryTitle.Parent = summaryFrame

local summaryReason = Instance.new("TextLabel")
summaryReason.Position = UDim2.fromOffset(16, 48)
summaryReason.Size = UDim2.new(1, -32, 0, 34)
summaryReason.BackgroundTransparency = 1
summaryReason.Font = Enum.Font.GothamMedium
summaryReason.TextSize = 13
summaryReason.TextWrapped = true
summaryReason.TextColor3 = Color3.fromRGB(205, 215, 232)
summaryReason.Text = ""
summaryReason.ZIndex = 21
summaryReason.Parent = summaryFrame

local summaryStatsRow = Instance.new("Frame")
summaryStatsRow.Position = UDim2.fromOffset(16, 92)
summaryStatsRow.Size = UDim2.new(1, -32, 0, 108)
summaryStatsRow.BackgroundTransparency = 1
summaryStatsRow.ZIndex = 21
summaryStatsRow.Parent = summaryFrame

local function createSummaryStatCard(index: number, caption: string, valueColor: Color3): TextLabel
	local card = Instance.new("Frame")
	card.Position = UDim2.new((index - 1) / 3, 4, 0, 0)
	card.Size = UDim2.new(1 / 3, -8, 1, 0)
	card.BackgroundColor3 = Color3.fromRGB(25, 30, 44)
	card.ZIndex = 21
	card.Parent = summaryStatsRow
	addCorner(card, 10)

	local capLbl = Instance.new("TextLabel")
	capLbl.Position = UDim2.fromOffset(6, 10)
	capLbl.Size = UDim2.new(1, -12, 0, 24)
	capLbl.BackgroundTransparency = 1
	capLbl.Font = Enum.Font.GothamBold
	capLbl.TextSize = 11
	capLbl.TextWrapped = true
	capLbl.TextColor3 = Color3.fromRGB(165, 180, 208)
	capLbl.Text = caption
	capLbl.ZIndex = 22
	capLbl.Parent = card

	local valLbl = Instance.new("TextLabel")
	valLbl.Position = UDim2.fromOffset(6, 36)
	valLbl.Size = UDim2.new(1, -12, 1, -44)
	valLbl.BackgroundTransparency = 1
	valLbl.Font = Enum.Font.GothamBlack
	valLbl.TextSize = 15
	valLbl.TextWrapped = true
	valLbl.TextColor3 = valueColor
	valLbl.Text = "-"
	valLbl.ZIndex = 22
	valLbl.Parent = card

	return valLbl
end

local statDistanceVal = createSummaryStatCard(1, "QUÃNG ĐƯỜNG", Color3.fromRGB(255, 215, 95))
local statBestVal = createSummaryStatCard(2, "KỶ LỤC (BEST KM)", Color3.fromRGB(95, 220, 255))
local statTicketsVal = createSummaryStatCard(3, "VÉ VÀNG NHẬN", Color3.fromRGB(95, 240, 145))

local summaryMvpLabel = Instance.new("TextLabel")
summaryMvpLabel.Position = UDim2.fromOffset(16, 208)
summaryMvpLabel.Size = UDim2.new(1, -32, 0, 34)
summaryMvpLabel.BackgroundColor3 = Color3.fromRGB(28, 36, 54)
summaryMvpLabel.Font = Enum.Font.GothamBold
summaryMvpLabel.TextSize = 12
summaryMvpLabel.TextWrapped = true
summaryMvpLabel.TextColor3 = Color3.fromRGB(130, 235, 255)
summaryMvpLabel.Text = "MVP Chuyến Xe: Toàn đội đã đồng hành xuyên màn sương đêm!"
summaryMvpLabel.ZIndex = 21
summaryMvpLabel.Parent = summaryFrame
addCorner(summaryMvpLabel, 8)

local summaryCountdown = Instance.new("TextLabel")
summaryCountdown.Position = UDim2.fromOffset(16, 250)
summaryCountdown.Size = UDim2.new(1, -32, 0, 46)
summaryCountdown.BackgroundColor3 = Color3.fromRGB(26, 32, 46)
summaryCountdown.Font = Enum.Font.GothamBold
summaryCountdown.TextSize = 14
summaryCountdown.TextColor3 = Color3.fromRGB(255, 225, 125)
summaryCountdown.Text = "Tự động quay về Bến Xuất Phát sau: 12 giây..."
summaryCountdown.ZIndex = 21
summaryCountdown.Parent = summaryFrame
addCorner(summaryCountdown, 10)

-- 5C. Sổ Tay Hướng Dẫn Sinh Tồn Nhanh 1 Trang (Guide Modal [?] / phím [K])
local guideFrame = Instance.new("Frame")
guideFrame.Name = "SurvivalGuideModal"
guideFrame.AnchorPoint = Vector2.new(0.5, 0.5)
guideFrame.Position = UDim2.fromScale(0.5, 0.5)
guideFrame.Size = UDim2.fromOffset(458, 344)
guideFrame.BackgroundColor3 = Color3.fromRGB(18, 22, 32)
guideFrame.ZIndex = 18
guideFrame.Visible = false
guideFrame.Parent = screenGui
addCorner(guideFrame, 14)

local guideStroke = Instance.new("UIStroke")
guideStroke.Color = Color3.fromRGB(110, 185, 235)
guideStroke.Thickness = 1.6
guideStroke.Parent = guideFrame

local guideTitle = Instance.new("TextLabel")
guideTitle.Position = UDim2.fromOffset(14, 0)
guideTitle.Size = UDim2.new(1, -56, 0, 38)
guideTitle.BackgroundTransparency = 1
guideTitle.Font = Enum.Font.GothamBlack
guideTitle.TextSize = 14
guideTitle.TextXAlignment = Enum.TextXAlignment.Left
guideTitle.TextColor3 = Color3.fromRGB(130, 235, 255)
guideTitle.Text = "SỔ TAY SINH TỒN TUYẾN ĐÊM 80 KM  [K]"
guideTitle.ZIndex = 19
guideTitle.Parent = guideFrame

local guideCloseBtn = Instance.new("TextButton")
guideCloseBtn.AnchorPoint = Vector2.new(1, 0)
guideCloseBtn.Position = UDim2.new(1, -8, 0, 6)
guideCloseBtn.Size = UDim2.fromOffset(30, 26)
guideCloseBtn.BackgroundColor3 = Color3.fromRGB(185, 55, 55)
guideCloseBtn.Font = Enum.Font.GothamBold
guideCloseBtn.TextSize = 14
guideCloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
guideCloseBtn.Text = "X"
guideCloseBtn.ZIndex = 19
guideCloseBtn.Parent = guideFrame
addCorner(guideCloseBtn, 7)

guideCloseBtn.Activated:Connect(function()
	guideFrame.Visible = false
end)

local guideScroll = Instance.new("ScrollingFrame")
guideScroll.Position = UDim2.fromOffset(12, 42)
guideScroll.Size = UDim2.new(1, -24, 1, -52)
guideScroll.BackgroundTransparency = 1
guideScroll.BorderSizePixel = 0
guideScroll.ScrollBarThickness = 5
guideScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
guideScroll.CanvasSize = UDim2.fromOffset(0, 0)
guideScroll.ZIndex = 19
guideScroll.Parent = guideFrame

local guideList = Instance.new("UIListLayout")
guideList.Padding = UDim.new(0, 6)
guideList.Parent = guideScroll

local function addGuideCard(headerText: string, bodyText: string, headerColor: Color3)
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, -8, 0, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = Color3.fromRGB(26, 31, 44)
	card.ZIndex = 19
	card.Parent = guideScroll
	addCorner(card, 8)

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = card

	local innerLayout = Instance.new("UIListLayout")
	innerLayout.Padding = UDim.new(0, 3)
	innerLayout.Parent = card

	local h = Instance.new("TextLabel")
	h.Size = UDim2.new(1, 0, 0, 18)
	h.BackgroundTransparency = 1
	h.Font = Enum.Font.GothamBlack
	h.TextSize = 12
	h.TextXAlignment = Enum.TextXAlignment.Left
	h.TextColor3 = headerColor
	h.Text = headerText
	h.ZIndex = 20
	h.Parent = card

	local b = Instance.new("TextLabel")
	b.Size = UDim2.new(1, 0, 0, 0)
	b.AutomaticSize = Enum.AutomaticSize.Y
	b.BackgroundTransparency = 1
	b.Font = Enum.Font.GothamMedium
	b.TextSize = 11
	b.TextWrapped = true
	b.TextXAlignment = Enum.TextXAlignment.Left
	b.TextColor3 = Color3.fromRGB(220, 228, 244)
	b.Text = bodyText
	b.ZIndex = 20
	b.Parent = card
end

addGuideCard(
	"1. KHẮC CHẾ 5 LOÀI QUÁI, HẦM TỐI & CẦU BÃO SÉT",
	"• Bóng Đen: Sợ Đèn Pha [F], Đèn Pin UV và Pháo Sáng (cháy 18s đẩy lùi).\n• Dị Vật Mù Sáng (22 KM+): TẮT Đèn Pha [F] ngay để cắt đuôi!\n• Kẻ Bám Kính: Đánh trả bằng Xà Beng; trong Hầm Tối (45–53 KM) PHẢI bật Đèn [F] kẻo bị phục kích.\n• Băng Quái (30 KM+): Bấm Còi [H] phá giáp làm choáng rồi đập Xà Beng gây 65 sát thương!\n• Cầu Treo Bão Sét (60–68 KM): Đánh lái A/D né Hố Sập Mặt Cầu & cột báo sét xanh tím (1.4s).\n• Boss Trạm Thu Phí (80 KM): Dưới 50% HP sẽ Cuồng Nộ & gọi 2 Bóng Đen — bật Đèn [F] dồn sát thương!",
	Color3.fromRGB(255, 130, 105)
)
addGuideCard(
	"2. PHÍM TẮT, KHO CHUNG & CHỐNG KẸT",
	"• [F] Bật/Tắt Đèn Pha  |  [H] Còi Phá Băng & Gọi Đội  |  [Q] Hồi Máu.\n• [G] Mở Thanh Ping Đội  |  [B] Về Xe Khẩn Cấp (khi bị bỏ xa > 90m).\n• Kho Đồ Chung sau xe: Giữ [E] cất đồ, [R] lấy đồ chia sẻ cho cả đội.\n• Tài xế AFK > 45s (phòng >= 2 người) sẽ tự nhường Ghế Lái cho đồng đội.",
	Color3.fromRGB(130, 235, 255)
)
addGuideCard(
	"3. MẸO KIẾM VÉ VÀNG & THƯƠNG NHÂN VEN ĐƯỜNG",
	"• Nhập 3 mã Tân Thủ trong CLASS & SHOP: NIGHTBUS80 (+75), FOGDRIVER (+50), SNOWPASS11 (+60).\n• Tại Bến <= 1.5 KM có thể bật Hợp Đồng Hàng Hóa (+100 Vé) hoặc Chế Độ Ác Mộng (+50% Vé).\n• Ghé Thương Nhân Ven Đường tại Trạm 40 KM & 70 KM để đổi Vé lấy Xăng, Ắc-Quy, Tấm Sắt cứu nguy!",
	Color3.fromRGB(255, 220, 95)
)

-- 6. Sự kiện Nút bấm & Phím tắt PC
local controlRemote = RemotesInit.GetEvent("ToggleBusControl")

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

local settingsModal = Instance.new("Frame")
settingsModal.Name = "SettingsModal"
settingsModal.AnchorPoint = Vector2.new(0.5, 0.5)
settingsModal.Position = UDim2.fromScale(0.5, 0.5)
settingsModal.Size = UDim2.fromOffset(410, 322)
settingsModal.BackgroundColor3 = Color3.fromRGB(18, 22, 32)
settingsModal.Visible = false
settingsModal.ZIndex = 16
settingsModal.Active = true
settingsModal.Parent = screenGui
addCorner(settingsModal, 14)
local setStroke = Instance.new("UIStroke")
setStroke.Color = Color3.fromRGB(56, 189, 248)
setStroke.Thickness = 1.8
setStroke.Parent = settingsModal

local setTitle = Instance.new("TextLabel")
setTitle.Position = UDim2.fromOffset(14, 6)
setTitle.Size = UDim2.new(1, -100, 0, 36)
setTitle.BackgroundTransparency = 1
setTitle.Font = Enum.Font.GothamBold
setTitle.TextSize = 14
setTitle.TextXAlignment = Enum.TextXAlignment.Left
setTitle.TextColor3 = Color3.fromRGB(125, 211, 252)
setTitle.Text = "⚙ CÀI ĐẶT ÂM THANH & ĐỒ HỌA"
setTitle.ZIndex = 17
setTitle.Parent = settingsModal

local function makeSettingsBtn(name: string, yPos: number, bg: Color3, txt: string): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Position = UDim2.fromOffset(14, yPos)
	b.Size = UDim2.new(1, -28, 0, 44)
	b.BackgroundColor3 = bg
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.TextWrapped = true
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.Text = txt
	b.ZIndex = 17
	b.Parent = settingsModal
	addCorner(b, 8)
	return b
end

local btnCloseSettings = Instance.new("TextButton")
btnCloseSettings.Name = "BtnCloseSettings"
btnCloseSettings.AnchorPoint = Vector2.new(1, 0)
btnCloseSettings.Position = UDim2.new(1, -10, 0, 4)
btnCloseSettings.Size = UDim2.fromOffset(72, 44)
btnCloseSettings.BackgroundColor3 = Color3.fromRGB(185, 55, 55)
btnCloseSettings.Font = Enum.Font.GothamBold
btnCloseSettings.TextSize = 12
btnCloseSettings.TextColor3 = Color3.fromRGB(255, 255, 255)
btnCloseSettings.Text = "ĐÓNG"
btnCloseSettings.ZIndex = 17
btnCloseSettings.Parent = settingsModal
addCorner(btnCloseSettings, 8)

local btnSetBgm = makeSettingsBtn("BtnSetBgm", 54, Color3.fromRGB(30, 64, 175), "")
local btnSetSfx = makeSettingsBtn("BtnSetSfx", 106, Color3.fromRGB(30, 64, 175), "")
local btnSetAmbient = makeSettingsBtn("BtnSetAmbient", 158, Color3.fromRGB(54, 96, 118), "")
local btnSetMotion = makeSettingsBtn("BtnSetMotion", 210, Color3.fromRGB(67, 56, 202), "")
local btnSetGraphics = makeSettingsBtn("BtnSetGraphics", 262, Color3.fromRGB(54, 92, 148), "")

local function stepVolumeVal(cur: number): number
	if cur > 0.85 then
		return 0.7
	elseif cur > 0.55 then
		return 0.4
	elseif cur > 0.1 then
		return 0.0
	end
	return 1.0
end

local function refreshSettingsModalTexts()
	local bgmAttr = localPlayer:GetAttribute("BgmVolumeScale")
	local bgmScale = if typeof(bgmAttr) == "number" then math.clamp(bgmAttr, 0, 1) else 0.7
	local sfxAttr = localPlayer:GetAttribute("SfxVolumeScale")
	local sfxScale = if typeof(sfxAttr) == "number" then math.clamp(sfxAttr, 0, 1) else 1.0
	local muted = localPlayer:GetAttribute("AmbientAudioMuted") == true
	local rm = localPlayer:GetAttribute("ReduceMotion") == true
	local q = getCurrentGraphicsQuality()
	local qLabel = if q == 1 then "THẤP (FPS)" elseif q == 3 then "CAO (ĐẸP)" else "TRUNG BÌNH"

	btnSetBgm.Text = string.format("🎵 Nhạc Nền (BGM): %d%%", math.floor(bgmScale * 100 + 0.5))
	btnSetSfx.Text = string.format("🔊 Hiệu Ứng Âm Thanh (SFX): %d%%", math.floor(sfxScale * 100 + 0.5))
	btnSetAmbient.Text = if muted then "🔇 Âm Môi Trường: TẮT" else "🌬️ Âm Môi Trường: BẬT"
	btnSetAmbient.BackgroundColor3 = if muted then Color3.fromRGB(98, 62, 68) else Color3.fromRGB(54, 96, 118)
	btnSetMotion.Text = if rm then "📷 Giảm Chuyển Động: BẬT" else "📷 Giảm Chuyển Động: TẮT"
	btnSetMotion.BackgroundColor3 = if rm then Color3.fromRGB(21, 128, 61) else Color3.fromRGB(67, 56, 202)
	btnSetGraphics.Text = "🖥️ Mức Đồ Họa: " .. qLabel
end
refreshSettingsModalTexts()

btnSettings.Activated:Connect(function()
	settingsModal.Visible = not settingsModal.Visible
	if settingsModal.Visible then
		shopFrame.Visible = false
		quickPingRow.Visible = false
		guideFrame.Visible = false
		refreshSettingsModalTexts()
	end
end)
btnCloseSettings.Activated:Connect(function()
	settingsModal.Visible = false
end)
btnSetBgm.Activated:Connect(function()
	local bgmAttr = localPlayer:GetAttribute("BgmVolumeScale")
	local cur = if typeof(bgmAttr) == "number" then bgmAttr else 0.7
	localPlayer:SetAttribute("BgmVolumeScale", stepVolumeVal(cur))
	refreshSettingsModalTexts()
end)
btnSetSfx.Activated:Connect(function()
	local sfxAttr = localPlayer:GetAttribute("SfxVolumeScale")
	local cur = if typeof(sfxAttr) == "number" then sfxAttr else 1.0
	localPlayer:SetAttribute("SfxVolumeScale", stepVolumeVal(cur))
	refreshSettingsModalTexts()
end)
btnSetAmbient.Activated:Connect(function()
	settingsHydratedFromServer = true
	local nextVal = localPlayer:GetAttribute("AmbientAudioMuted") ~= true
	localPlayer:SetAttribute("AmbientAudioMuted", nextVal)
	refreshAmbientAudioButton()
	refreshSettingsModalTexts()
	settingsRemote:FireServer("AmbientAudioMuted", nextVal)
end)
btnSetMotion.Activated:Connect(function()
	local nextVal = localPlayer:GetAttribute("ReduceMotion") ~= true
	localPlayer:SetAttribute("ReduceMotion", nextVal)
	refreshSettingsModalTexts()
end)
btnSetGraphics.Activated:Connect(function()
	settingsHydratedFromServer = true
	local nextQ = (getCurrentGraphicsQuality() % 3) + 1
	localPlayer:SetAttribute("GraphicsQuality", nextQ)
	localPlayer:SetAttribute("LowGraphicsMode", nextQ == 1)
	refreshGraphicsQualityButton()
	refreshSettingsModalTexts()
	settingsRemote:FireServer("GraphicsQuality", nextQ)
end)

local profileLoaded = false
local titleDismissed = false
local titleOpenedAt = os.clock()

local titleOverlay = Instance.new("Frame")
titleOverlay.Name = "TitleOverlay"
titleOverlay.Size = UDim2.fromScale(1, 1)
titleOverlay.BackgroundColor3 = Color3.fromRGB(10, 14, 24)
titleOverlay.BackgroundTransparency = 0.28
titleOverlay.BorderSizePixel = 0
titleOverlay.Active = true
titleOverlay.ZIndex = 60
titleOverlay.Parent = screenGui

local titleCard = Instance.new("Frame")
titleCard.Name = "TitleCard"
titleCard.AnchorPoint = Vector2.new(0.5, 0.5)
titleCard.Position = UDim2.fromScale(0.5, 0.5)
titleCard.Size = UDim2.fromOffset(430, 248)
titleCard.BackgroundColor3 = Color3.fromRGB(18, 22, 32)
titleCard.BackgroundTransparency = 0.06
titleCard.ZIndex = 61
titleCard.Parent = titleOverlay
addCorner(titleCard, 16)
local tcStroke = Instance.new("UIStroke")
tcStroke.Color = Color3.fromRGB(245, 158, 11)
tcStroke.Thickness = 2
tcStroke.Parent = titleCard

local tcTitle = Instance.new("TextLabel")
tcTitle.Position = UDim2.fromOffset(14, 20)
tcTitle.Size = UDim2.new(1, -28, 0, 44)
tcTitle.BackgroundTransparency = 1
tcTitle.Font = Enum.Font.GothamBlack
tcTitle.TextScaled = true
tcTitle.TextColor3 = Color3.fromRGB(253, 224, 71)
tcTitle.Text = "🚌 CHUYẾN XE ĐÊM 80 KM"
tcTitle.ZIndex = 62
tcTitle.Parent = titleCard
local tcTitleCap = Instance.new("UITextSizeConstraint")
tcTitleCap.MinTextSize = 15
tcTitleCap.MaxTextSize = 25
tcTitleCap.Parent = tcTitle

local tcSub = Instance.new("TextLabel")
tcSub.Position = UDim2.fromOffset(16, 70)
tcSub.Size = UDim2.new(1, -32, 0, 44)
tcSub.BackgroundTransparency = 1
tcSub.Font = Enum.Font.GothamMedium
tcSub.TextScaled = true
tcSub.TextWrapped = true
tcSub.TextColor3 = Color3.fromRGB(226, 232, 240)
tcSub.Text = "Lái xe xuyên sương mù · Chống Quái Đêm · Sống sót tới Bình Minh"
tcSub.ZIndex = 62
tcSub.Parent = titleCard
local tcSubCap = Instance.new("UITextSizeConstraint")
tcSubCap.MinTextSize = 11
tcSubCap.MaxTextSize = 14
tcSubCap.Parent = tcSub

local tcStatus = Instance.new("TextLabel")
tcStatus.Position = UDim2.fromOffset(16, 122)
tcStatus.Size = UDim2.new(1, -32, 0, 26)
tcStatus.BackgroundTransparency = 1
tcStatus.Font = Enum.Font.GothamBold
tcStatus.TextScaled = true
tcStatus.TextColor3 = Color3.fromRGB(56, 189, 248)
tcStatus.Text = "⏳ Đang đồng bộ hồ sơ..."
tcStatus.ZIndex = 62
tcStatus.Parent = titleCard
local tcStatusCap = Instance.new("UITextSizeConstraint")
tcStatusCap.MinTextSize = 10
tcStatusCap.MaxTextSize = 14
tcStatusCap.Parent = tcStatus

local btnPlayTitle = Instance.new("TextButton")
btnPlayTitle.Name = "BtnPlayTitle"
btnPlayTitle.Position = UDim2.new(0.16, 0, 0, 162)
btnPlayTitle.Size = UDim2.new(0.68, 0, 0, 48)
btnPlayTitle.BackgroundColor3 = Color3.fromRGB(71, 85, 105)
btnPlayTitle.Font = Enum.Font.GothamBlack
btnPlayTitle.TextSize = 15
btnPlayTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
btnPlayTitle.Text = "▶ LÊN XE NGAY"
btnPlayTitle.ZIndex = 62
btnPlayTitle.Parent = titleCard
addCorner(btnPlayTitle, 10)

local function refreshTitleOverlay()
	local ready = profileLoaded or (os.clock() - titleOpenedAt >= 5.0)
	if ready then
		tcStatus.Text = "✅ Sẵn sàng khởi hành!"
		tcStatus.TextColor3 = Color3.fromRGB(74, 222, 128)
		btnPlayTitle.BackgroundColor3 = Color3.fromRGB(22, 163, 74)
	else
		tcStatus.Text = "⏳ Đang đồng bộ hồ sơ..."
		tcStatus.TextColor3 = Color3.fromRGB(56, 189, 248)
		btnPlayTitle.BackgroundColor3 = Color3.fromRGB(71, 85, 105)
	end
end

local function syncTitleHudLayout()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local vp = cam.ViewportSize
	local L = HudLayout.compute(vp.X, vp.Y, UserInputService.TouchEnabled, 0)
	titleCard.Size = UDim2.fromOffset(L.titleCard.w, L.titleCard.h)
	settingsModal.Size = UDim2.fromOffset(L.settingsModal.w, L.settingsModal.h)
end
syncTitleHudLayout()

topBar.Visible = false
actionRow.Visible = false
btnPlayTitle.Activated:Connect(function()
	if not profileLoaded and (os.clock() - titleOpenedAt) < 5.0 then
		return
	end
	titleDismissed = true
	titleOverlay.Visible = false
	topBar.Visible = true
	actionRow.Visible = true
end)
task.delay(5.2, function()
	if not titleDismissed and titleOverlay.Parent then
		refreshTitleOverlay()
	end
end)

local previewSpinAngle = 0
local previewSpinConn = RunService.RenderStepped:Connect(function(dt: number)
	if shopFrame.Visible and localPlayer:GetAttribute("ReduceMotion") ~= true then
		previewSpinAngle += dt * 1.15
		local rotCf = CFrame.new(0, 0.1, 0) * CFrame.Angles(0, previewSpinAngle, 0)
		for _, m in ipairs(skinPreviewModels) do
			if m.Parent then
				m:PivotTo(rotCf)
			end
		end
	end
end)
screenGui.Destroying:Connect(function()
	previewSpinConn:Disconnect()
	WaypointController.cleanup()
end)

btnShop.Activated:Connect(function()
	shopFrame.Visible = not shopFrame.Visible
	if shopFrame.Visible then
		settingsModal.Visible = false
		quickPingRow.Visible = false
		guideFrame.Visible = false
	end
end)

btnGuide.Activated:Connect(function()
	guideFrame.Visible = not guideFrame.Visible
	if guideFrame.Visible then
		shopFrame.Visible = false
		quickPingRow.Visible = false
	end
end)

-- Kết nối Xà Beng Thép & Đèn Pin UV cầm tay (hoạt động mượt cả PC click & Mobile chạm)
local gearRemote = RemotesInit.GetEvent("GearActionRequest")
local boundGearTools: { [Instance]: boolean } = {}

local function bindGearTool(inst: Instance)
	if not inst:IsA("Tool") or boundGearTools[inst] then
		return
	end
	if inst.Name == "Crowbar" then
		boundGearTools[inst] = true
		inst.Activated:Connect(function()
			gearRemote:FireServer("CrowbarSwing")
		end)
		inst.Destroying:Connect(function()
			boundGearTools[inst] = nil
		end)
	elseif inst.Name == "UVFlashlight" then
		boundGearTools[inst] = true
		inst.Activated:Connect(function()
			gearRemote:FireServer("ToggleFlashlight")
		end)
		inst.Destroying:Connect(function()
			boundGearTools[inst] = nil
		end)
	elseif inst.Name == "RoadFlare" then
		boundGearTools[inst] = true
		inst.Activated:Connect(function()
			gearRemote:FireServer("ThrowFlare")
		end)
		inst.Destroying:Connect(function()
			boundGearTools[inst] = nil
		end)
	end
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
	if gameProcessed or titleOverlay.Visible then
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
		guideFrame.Visible = not guideFrame.Visible
		if guideFrame.Visible then
			shopFrame.Visible = false
			quickPingRow.Visible = false
		end
	end
end)

-- 7. Hệ thống Banner & Chỉ dẫn trực quan 120s đầu cho tân thủ (FTUE)
local bannerToken = 0
local function showBanner(message: string, textColor: Color3?, durationSeconds: number?)
	bannerToken += 1
	local myToken = bannerToken
	bannerLabel.Visible = true
	bannerLabel.Text = message
	bannerLabel.TextColor3 = textColor or Color3.fromRGB(255, 230, 130)
	task.delay(durationSeconds or 5.5, function()
		if bannerToken == myToken then
			bannerLabel.Visible = false
		end
	end)
end

local latestDistanceKm = 0
local latestGameEnded = false
local latestFuelLow = false
local latestBatteryLow = false
local latestHullLow = false
local hasDepartedDepot = false

local driverHintShownThisRun = false
local firstStationHintShownThisRun = false
local lowArmorFlashShownThisRun = false
local armorFlashToken = 0

local driverSeatHighlight: Highlight? = nil
local boundDriverSeat: VehicleSeat? = nil
local driverOccupantConn: RBXScriptConnection? = nil

local stationBeaconHighlight: Highlight? = nil
local boundWindowFolder: Folder? = nil
local windowConns: { RBXScriptConnection } = {}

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
	if not highway then
		return nil
	end
	local firstStationChunk = highway:FindFirstChild("RoadChunk_4")
	if not firstStationChunk then
		return nil
	end
	local beacon = firstStationChunk:FindFirstChild("StationBeacon")
	if beacon and beacon:IsA("BasePart") then
		return beacon
	end
	return nil
end

local function setDriverSeatHighlight(active: boolean, seat: VehicleSeat?)
	if not active or not seat then
		if driverSeatHighlight then
			driverSeatHighlight.Enabled = false
			if not seat or driverSeatHighlight.Parent ~= seat then
				driverSeatHighlight:Destroy()
				driverSeatHighlight = nil
			end
		end
		return
	end

	if driverSeatHighlight and driverSeatHighlight.Parent ~= seat then
		driverSeatHighlight:Destroy()
		driverSeatHighlight = nil
	end

	if not driverSeatHighlight then
		local existing = seat:FindFirstChild("FTUE_DriverSeatHighlight")
		if existing and existing:IsA("Highlight") then
			driverSeatHighlight = existing
		else
			local hl = Instance.new("Highlight")
			hl.Name = "FTUE_DriverSeatHighlight"
			hl.Adornee = seat
			hl.FillColor = Color3.fromRGB(255, 200, 75)
			hl.FillTransparency = 0.72
			hl.OutlineColor = Color3.fromRGB(255, 220, 95)
			hl.OutlineTransparency = 0
			hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			hl.Parent = seat
			driverSeatHighlight = hl
		end
	end

	if driverSeatHighlight then
		driverSeatHighlight.Adornee = seat
		driverSeatHighlight.Enabled = true
	end
end

local function setStationBeaconHighlight(active: boolean, beacon: BasePart?)
	if not active or not beacon then
		if stationBeaconHighlight then
			stationBeaconHighlight.Enabled = false
			if not beacon or stationBeaconHighlight.Parent ~= beacon then
				stationBeaconHighlight:Destroy()
				stationBeaconHighlight = nil
			end
		end
		return
	end

	if stationBeaconHighlight and stationBeaconHighlight.Parent ~= beacon then
		stationBeaconHighlight:Destroy()
		stationBeaconHighlight = nil
	end

	if not stationBeaconHighlight then
		local existing = beacon:FindFirstChild("FTUE_FirstStationHighlight")
		if existing and existing:IsA("Highlight") then
			stationBeaconHighlight = existing
		else
			local hl = Instance.new("Highlight")
			hl.Name = "FTUE_FirstStationHighlight"
			hl.Adornee = beacon
			hl.FillColor = Color3.fromRGB(65, 235, 120)
			hl.FillTransparency = 0.65
			hl.OutlineColor = Color3.fromRGB(95, 255, 145)
			hl.OutlineTransparency = 0
			hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			hl.Parent = beacon
			stationBeaconHighlight = hl
		end
	end

	if stationBeaconHighlight then
		stationBeaconHighlight.Adornee = beacon
		stationBeaconHighlight.Enabled = true
	end
end

local function triggerArmorLowWarningFlash()
	if lowArmorFlashShownThisRun then
		return
	end
	lowArmorFlashShownThisRun = true
	armorFlashToken += 1
	local myToken = armorFlashToken

	armorAlertStroke.Enabled = true
	armorAlertStroke.Transparency = 0.08

	task.spawn(function()
		local pulseInfo = TweenInfo.new(0.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		for _ = 1, 5 do
			if armorFlashToken ~= myToken then
				return
			end
			local fadeOut = TweenService:Create(armorAlertStroke, pulseInfo, { Transparency = 0.78 })
			fadeOut:Play()
			task.wait(0.4)
			if armorFlashToken ~= myToken then
				fadeOut:Cancel()
				return
			end
			local fadeIn = TweenService:Create(armorAlertStroke, pulseInfo, { Transparency = 0.08 })
			fadeIn:Play()
			task.wait(0.4)
			if armorFlashToken ~= myToken then
				fadeIn:Cancel()
				return
			end
		end
		if armorFlashToken == myToken then
			armorAlertStroke.Enabled = false
			armorAlertStroke.Transparency = 1
		end
	end)
end

local function refreshDriverSeatFTUE()
	local seat = findDriverSeat()
	if seat ~= boundDriverSeat then
		if driverOccupantConn then
			driverOccupantConn:Disconnect()
			driverOccupantConn = nil
		end
		boundDriverSeat = seat
		if seat then
			driverOccupantConn = seat:GetPropertyChangedSignal("Occupant"):Connect(function()
				local seatOccupant = seat.Occupant
				if seatOccupant ~= nil then
					setDriverSeatHighlight(false, seat)
				else
					refreshDriverSeatFTUE()
				end
			end)
		end
	end

	if not seat or latestGameEnded or latestDistanceKm >= 0.2 then
		setDriverSeatHighlight(false, seat)
		return
	end

	local currentOccupant = seat.Occupant
	if currentOccupant == nil then
		setDriverSeatHighlight(true, seat)
		if not driverHintShownThisRun then
			driverHintShownThisRun = true
			showBanner(
				string.format("[%s] Bước lên bậc cửa phải & ngồi vào Ghế Lái để xuất phát!", GameConfig.CURRENT_UPDATE.Title),
				Color3.fromRGB(255, 225, 115),
				6.5
			)
		end
	else
		setDriverSeatHighlight(false, seat)
	end
end

local function refreshFirstStationFTUE(distanceKm: number, gameEnded: boolean)
	local inFirstStationRange = (not gameEnded) and distanceKm >= 9.7 and distanceKm <= 10.3
	local beacon = findFirstStationBeacon()
	if inFirstStationRange then
		setStationBeaconHighlight(true, beacon)
		if not firstStationHintShownThisRun then
			firstStationHintShownThisRun = true
			showBanner(
				"Phanh xe ghé trạm bên phải để nạp thêm Can Xăng & Ắc-Quy!",
				Color3.fromRGB(115, 245, 155),
				6.5
			)
		end
	else
		setStationBeaconHighlight(false, beacon)
	end
end

local function disconnectWindowListeners()
	for _, conn in ipairs(windowConns) do
		conn:Disconnect()
	end
	table.clear(windowConns)
	boundWindowFolder = nil
end

local function checkBusWindowsBelowHalf(minWindowArmorFromSnap: number?): boolean
	if minWindowArmorFromSnap ~= nil and minWindowArmorFromSnap < 50 then
		return true
	end
	local bus = findNightBusModel()
	if not bus then
		return false
	end
	local windowFolder = bus:FindFirstChild("WindowFolder")
	if not windowFolder or not windowFolder:IsA("Folder") then
		return false
	end
	for _, child in ipairs(windowFolder:GetChildren()) do
		if child:IsA("BasePart") then
			local hp = tonumber(child:GetAttribute("ArmorHealth"))
			if hp ~= nil and hp < 50 then
				return true
			end
		end
	end
	return false
end

local function bindWindowArmorListeners()
	local bus = findNightBusModel()
	local folderInst = if bus then bus:FindFirstChild("WindowFolder") else nil
	local windowFolder = if folderInst and folderInst:IsA("Folder") then folderInst else nil
	if windowFolder == boundWindowFolder then
		return
	end
	disconnectWindowListeners()
	if not windowFolder then
		return
	end
	boundWindowFolder = windowFolder

	local function watchWindowPart(winPart: Instance)
		if not winPart:IsA("BasePart") then
			return
		end
		local conn = winPart:GetAttributeChangedSignal("ArmorHealth"):Connect(function()
			if latestGameEnded then
				return
			end
			local hp = tonumber(winPart:GetAttribute("ArmorHealth"))
			if hp ~= nil and hp < 50 then
				triggerArmorLowWarningFlash()
			end
		end)
		table.insert(windowConns, conn)
	end

	for _, child in ipairs(windowFolder:GetChildren()) do
		watchWindowPart(child)
	end
	table.insert(windowConns, windowFolder.ChildAdded:Connect(watchWindowPart))
end

-- 8. Cập nhật dữ liệu thời gian thực từ Server
RemotesInit.GetEvent("BusStateUpdate").OnClientEvent:Connect(function(snap: { [string]: unknown })
	if not profileLoaded then
		profileLoaded = true
		if not titleDismissed then
			refreshTitleOverlay()
		end
	end
	local distanceKm = if typeof(snap.DistanceKm) == "number" then snap.DistanceKm else 0
	local targetKm = if typeof(snap.TargetKm) == "number" then snap.TargetKm else GameConfig.TARGET_DISTANCE_KM
	local speed = if typeof(snap.Speed) == "number" then snap.Speed else 0
	local fuel = if typeof(snap.Fuel) == "number" then snap.Fuel else 0
	local battery = if typeof(snap.Battery) == "number" then snap.Battery else 0
	local armor = if typeof(snap.Armor) == "number" then snap.Armor else 0
	local chassisHealth = if typeof(snap.ChassisHealth) == "number" then snap.ChassisHealth else 0
	local gameEnded = snap.GameEnded == true
	WaypointController.update(distanceKm, speed, fuel, battery, gameEnded, localPlayer:GetAttribute("ReduceMotion") == true)

	local isFrosted = snap.IsFrosted == true
	local inDarkTunnel = snap.InDarkTunnel == true
	local inStormBridge = snap.InStormBridge == true
	local isEndless = snap.EndlessMode == true
	local isCargoActive = snap.CargoActive == true
	local isNightmare = snap.NightmareMode == true
	if isEndless then
		endlessModeBtn.Text = "CHẾ ĐỘ VÔ TẬN (ENDLESS 80+ KM): ĐANG BẬT (Nhấn để tắt tại Bến)"
		endlessModeBtn.BackgroundColor3 = Color3.fromRGB(195, 112, 35)
	else
		endlessModeBtn.Text = "CHẾ ĐỘ VÔ TẬN (ENDLESS 80+ KM): ĐANG TẮT (Nhấn để bật tại Bến)"
		endlessModeBtn.BackgroundColor3 = Color3.fromRGB(72, 68, 128)
	end

	if isCargoActive then
		cargoContractBtn.Text = "HỢP ĐỒNG HÀNG HÓA (+100 VÉ TẠI 80 KM | +12% XĂNG): ĐANG CHỞ HÀNG"
		cargoContractBtn.BackgroundColor3 = Color3.fromRGB(188, 138, 32)
	else
		cargoContractBtn.Text = "HỢP ĐỒNG HÀNG HÓA (+100 VÉ TẠI 80 KM | +12% XĂNG): ĐANG TẮT"
		cargoContractBtn.BackgroundColor3 = Color3.fromRGB(110, 88, 42)
	end

	if isNightmare then
		nightmareModeBtn.Text = "CHẾ ĐỘ ÁC MỘNG (+50% VÉ VÀNG | QUÁI +35%): ĐANG BẬT (Nhấn để tắt tại Bến)"
		nightmareModeBtn.BackgroundColor3 = Color3.fromRGB(192, 42, 52)
		stroke.Color = Color3.fromRGB(215, 65, 65)
	else
		nightmareModeBtn.Text = "CHẾ ĐỘ ÁC MỘNG (+50% VÉ VÀNG | QUÁI +35%): ĐANG TẮT (Bật tại Bến)"
		nightmareModeBtn.BackgroundColor3 = Color3.fromRGB(108, 46, 56)
		stroke.Color = Color3.fromRGB(70, 80, 100)
	end

	local runElapsedSec = if typeof(snap.RunElapsedSeconds) == "number" then math.floor(snap.RunElapsedSeconds) else 0
	local timeBadge = if runElapsedSec > 0 then ("  |  " .. formatClockTime(runElapsedSec)) else ""
	local modePrefix = if isNightmare then "[ÁC MỘNG] " else ""
	local distanceHeader = if isEndless
		then string.format("%sVÔ TẬN: %.1f KM", modePrefix, distanceKm)
		else string.format("%sHÀNH TRÌNH: %.1f / %.1f KM", modePrefix, distanceKm, targetKm)

	if isFrosted then
		kmLabel.Text = string.format("%s  |  TỐC ĐỘ: %d%s [ĐÓNG BĂNG! CÒI H]", distanceHeader, speed, timeBadge)
		kmLabel.TextColor3 = Color3.fromRGB(130, 238, 255)
	elseif inDarkTunnel then
		kmLabel.Text = string.format("%s  |  TỐC ĐỘ: %d%s [HẦM TỐI]", distanceHeader, speed, timeBadge)
		kmLabel.TextColor3 = Color3.fromRGB(255, 175, 85)
	elseif inStormBridge then
		kmLabel.Text = string.format("%s  |  TỐC ĐỘ: %d%s [CẦU BÃO SÉT]", distanceHeader, speed, timeBadge)
		kmLabel.TextColor3 = Color3.fromRGB(165, 205, 255)
	else
		kmLabel.Text = string.format("%s  |  TỐC ĐỘ: %d%s", distanceHeader, speed, timeBadge)
		kmLabel.TextColor3 = if isNightmare
			then Color3.fromRGB(255, 118, 112)
			elseif isEndless then Color3.fromRGB(255, 185, 85)
			else Color3.fromRGB(255, 220, 110)
	end

	local progressRatio = if isEndless and distanceKm > targetKm
		then ((distanceKm % targetKm) / math.max(1, targetKm))
		else math.clamp(distanceKm / math.max(1, targetKm), 0, 1)
	routeFill.Size = UDim2.fromScale(progressRatio, 1)
	routeBusDot.Position = UDim2.fromScale(progressRatio, 0.5)
	if isNightmare then
		routeFill.BackgroundColor3 = Color3.fromRGB(235, 72, 72)
	elseif isEndless and distanceKm >= targetKm then
		routeFill.BackgroundColor3 = Color3.fromRGB(255, 155, 65)
	elseif distanceKm >= GameConfig.CURRENT_UPDATE.SnowZoneStartKm then
		routeFill.BackgroundColor3 = Color3.fromRGB(115, 225, 255)
	else
		routeFill.BackgroundColor3 = Color3.fromRGB(255, 205, 70)
	end
	local maxFuel = if typeof(snap.MaxFuel) == "number" and snap.MaxFuel > 0 then snap.MaxFuel else GameConfig.BUS.MaxFuel
	local maxBattery = if typeof(snap.MaxBattery) == "number" and snap.MaxBattery > 0
		then snap.MaxBattery
		else GameConfig.BUS.MaxBattery
	local maxHull = if typeof(snap.MaxChassisHealth) == "number" and snap.MaxChassisHealth > 0
		then snap.MaxChassisHealth
		else GameConfig.BUS.MaxChassisHealth
	latestFuelLow = (not gameEnded) and ((fuel / maxFuel) < 0.20)
	latestBatteryLow = (not gameEnded) and ((battery / maxBattery) < 0.18)
	latestHullLow = (not gameEnded) and ((chassisHealth / maxHull) < 0.40)

	fuelLabel.Text = string.format("XĂNG: %d%%", fuel)
	batteryLabel.Text = string.format("ĐIỆN: %d%%", battery)
	armorLabel.Text = string.format("GIÁP: %d%%", armor)
	hullLabel.Text = string.format("KHUNG: %d", chassisHealth)

	if snap.HeadlightsOn then
		btnLights.Text = "ĐÈN PHA: BẬT [F]"
		btnLights.BackgroundColor3 = Color3.fromRGB(215, 155, 35)
	else
		btnLights.Text = "ĐÈN PHA: TẮT [F]"
		btnLights.BackgroundColor3 = Color3.fromRGB(70, 75, 90)
	end

	if distanceKm >= 0.5 then
		hasDepartedDepot = true
	elseif hasDepartedDepot and not gameEnded and distanceKm < 0.2 then
		hasDepartedDepot = false
		driverHintShownThisRun = false
		firstStationHintShownThisRun = false
		lowArmorFlashShownThisRun = false
		armorFlashToken += 1
		armorAlertStroke.Enabled = false
		armorAlertStroke.Transparency = 1
	end

	latestDistanceKm = distanceKm
	latestGameEnded = gameEnded

	bindWindowArmorListeners()
	refreshDriverSeatFTUE()
	refreshFirstStationFTUE(distanceKm, gameEnded)

	if not gameEnded then
		local minWindowArmor = if typeof(snap.MinWindowArmor) == "number" then snap.MinWindowArmor else nil
		if checkBusWindowsBelowHalf(minWindowArmor) then
			triggerArmorLowWarningFlash()
		end
	end
end)

RemotesInit.GetEvent("PlayerInventoryUpdate").OnClientEvent:Connect(function(items: { string }, classId: string)
	local cls = GameConfig.CLASSES[classId]
	local className = if cls then cls.DisplayName else classId
	local names: { string } = {}
	for _, id in ipairs(items) do
		local info = GameConfig.LOOT_ITEMS[id]
		table.insert(names, if info then info.DisplayName else id)
	end
	local listStr = if #names > 0 then table.concat(names, ", ") else "Trống"
	bagLabel.Text = string.format("  Class: %s\n  Túi: %s", className, listStr)
end)

RemotesInit.GetEvent("GameBannerAlert").OnClientEvent:Connect(function(message: string, textColor: Color3?)
	local duration = if string.find(message, "UPDATE", 1, true) ~= nil then 8.0 else 5.5
	showBanner(message, textColor, duration)
end)

-- Đồng bộ Vé Vàng, trạng thái Class, Sơn Xe & cài đặt cá nhân từ Server
RemotesInit.GetEvent("PlayerMetaUpdate").OnClientEvent:Connect(function(meta: { [string]: unknown })
	if not profileLoaded then
		profileLoaded = true
		if not titleDismissed then
			refreshTitleOverlay()
		end
	end
	if not settingsHydratedFromServer then
		settingsHydratedFromServer = true
		if typeof(meta.GraphicsQuality) == "number" then
			local q = math.clamp(math.floor(meta.GraphicsQuality), 1, 3)
			localPlayer:SetAttribute("GraphicsQuality", q)
			localPlayer:SetAttribute("LowGraphicsMode", q == 1)
			refreshGraphicsQualityButton()
		elseif typeof(meta.LowGraphicsMode) == "boolean" then
			local q = if meta.LowGraphicsMode then 1 else 2
			localPlayer:SetAttribute("GraphicsQuality", q)
			localPlayer:SetAttribute("LowGraphicsMode", meta.LowGraphicsMode)
			refreshGraphicsQualityButton()
		end
		if typeof(meta.AmbientAudioMuted) == "boolean" then
			localPlayer:SetAttribute("AmbientAudioMuted", meta.AmbientAudioMuted)
			refreshAmbientAudioButton()
		end
	end
	local goldTickets = if typeof(meta.GoldTickets) == "number" then meta.GoldTickets else 0
	local selectedClass = if typeof(meta.SelectedClass) == "string" then meta.SelectedClass else "Driver"
	local unlockedClasses: { [string]: boolean } = if typeof(meta.UnlockedClasses) == "table" then meta.UnlockedClasses :: { [string]: boolean } else {}
	local selectedSkin = if typeof(meta.SelectedBusSkin) == "string" then meta.SelectedBusSkin else "ClassicYellow"
	local unlockedSkins: { [string]: boolean } = if typeof(meta.UnlockedBusSkins) == "table" then meta.UnlockedBusSkins :: { [string]: boolean } else {}
	local loginStreak = if typeof(meta.LoginStreak) == "number" then math.floor(meta.LoginStreak) else 1
	local friendCount = if typeof(meta.FriendCount) == "number" then math.floor(meta.FriendCount) else 0
	local dailyQuests: { [string]: { Progress: number?, Claimed: boolean? } } = if typeof(meta.DailyQuests) == "table" then meta.DailyQuests :: { [string]: { Progress: number?, Claimed: boolean? } } else {}
	local busUpgrades: { [string]: number } = if typeof(meta.BusUpgrades) == "table" then meta.BusUpgrades :: { [string]: number } else {}
	local unlockedAchievements: { [string]: boolean } = if typeof(meta.UnlockedAchievements) == "table" then meta.UnlockedAchievements :: { [string]: boolean } else {}
	local lifetimeStats: { [string]: number } = if typeof(meta.LifetimeStats) == "table" then meta.LifetimeStats :: { [string]: number } else {}
	local bestVictoryTimeSec = if typeof(meta.BestVictoryTimeSec) == "number" then math.floor(meta.BestVictoryTimeSec) else 0

	local friendPct = math.min(
		math.floor(GameConfig.FRIEND_BONUS.MaxBonus * 100 + 0.5),
		math.floor(friendCount * GameConfig.FRIEND_BONUS.BonusPerFriend * 100 + 0.5)
	)
	local friendSuffix = if friendPct > 0 then string.format("  |  +%d%% BẠN", friendPct) else ""
	local speedrunText = if bestVictoryTimeSec > 0 then formatClockTime(bestVictoryTimeSec) else "Chưa có"
	shopTitle.Text = string.format("CLASS, SƠN XE & SHOP  |  VÉ VÀNG: %d%s", math.floor(goldTickets), friendSuffix)
	streakAndFriendLabel.Text = string.format(
		"Điểm danh: %d/7  |  Bạn: %d (+%d%%)  |  Speedrun 80KM: %s",
		math.max(1, loginStreak),
		friendCount,
		friendPct,
		speedrunText
	)

	for _, achId in ipairs(GameConfig.ACHIEVEMENT_ORDER) do
		local aLbl = achievementLabels[achId]
		local ach = GameConfig.ACHIEVEMENTS[achId]
		if aLbl and ach then
			local isDone = unlockedAchievements[achId] == true
			if isDone then
				aLbl.Text = string.format("  [ĐÃ ĐẠT +%d Vé] %s - %s", ach.RewardTickets, ach.Title, ach.Description)
				aLbl.BackgroundColor3 = Color3.fromRGB(36, 92, 58)
				aLbl.TextColor3 = Color3.fromRGB(255, 232, 130)
			elseif ach.StatKey ~= nil and ach.Target ~= nil then
				local curProg = if typeof(lifetimeStats[ach.StatKey]) == "number"
					then math.min(ach.Target, math.floor(lifetimeStats[ach.StatKey]))
					else 0
				aLbl.Text = string.format(
					"  [%d/%d] %s - %s (+%d Vé)",
					curProg,
					ach.Target,
					ach.Title,
					ach.Description,
					ach.RewardTickets
				)
				aLbl.BackgroundColor3 = Color3.fromRGB(28, 33, 46)
				aLbl.TextColor3 = Color3.fromRGB(210, 220, 238)
			else
				aLbl.Text = string.format("  [0/1] %s - %s (+%d Vé)", ach.Title, ach.Description, ach.RewardTickets)
				aLbl.BackgroundColor3 = Color3.fromRGB(28, 33, 46)
				aLbl.TextColor3 = Color3.fromRGB(210, 220, 238)
			end
		end
	end

	for _, questId in ipairs(GameConfig.DAILY_QUEST_ORDER) do
		local qLbl = questLabels[questId]
		local qSpec = GameConfig.DAILY_QUESTS[questId]
		if qLbl and qSpec then
			local qEntry = dailyQuests[questId]
			local progress = if typeof(qEntry) == "table" and typeof(qEntry.Progress) == "number"
				then math.floor(qEntry.Progress)
				else 0
			local claimed = typeof(qEntry) == "table" and qEntry.Claimed == true
			if claimed then
				qLbl.Text = string.format("  [XONG] %s (+%d Vé đã nhận)", qSpec.Title, qSpec.RewardTickets)
				qLbl.BackgroundColor3 = Color3.fromRGB(34, 88, 56)
				qLbl.TextColor3 = Color3.fromRGB(165, 250, 195)
			else
				qLbl.Text = string.format("  [%d/%d] %s (+%d Vé)", progress, qSpec.Target, qSpec.Title, qSpec.RewardTickets)
				qLbl.BackgroundColor3 = Color3.fromRGB(28, 33, 46)
				qLbl.TextColor3 = Color3.fromRGB(215, 226, 244)
			end
		end
	end

	for _, clsId in ipairs({ "Driver", "Scout", "Medic", "Mechanic" }) do
		local btn = classButtons[clsId]
		local cls = GameConfig.CLASSES[clsId]
		if btn and cls then
			local isSelected = selectedClass == clsId
			local isOwned = unlockedClasses[clsId] == true or cls.CostTickets == 0
			if isSelected then
				btn.Text = string.format("[ĐANG DÙNG] %s - %s", cls.DisplayName, cls.Description)
				btn.BackgroundColor3 = Color3.fromRGB(42, 138, 86)
			elseif isOwned then
				btn.Text = string.format("[SỞ HỮU - CHỌN] %s - %s", cls.DisplayName, cls.Description)
				btn.BackgroundColor3 = Color3.fromRGB(48, 75, 125)
			else
				btn.Text = string.format("[MỞ KHÓA: %d Vé] %s - %s", cls.CostTickets, cls.DisplayName, cls.Description)
				btn.BackgroundColor3 = Color3.fromRGB(98, 72, 132)
			end
		end
	end

	for _, skinId in ipairs(GameConfig.BUS_SKIN_ORDER) do
		local btn = skinButtons[skinId]
		local skin = GameConfig.BUS_SKINS[skinId]
		if btn and skin then
			local isSelected = selectedSkin == skinId
			local isOwned = unlockedSkins[skinId] == true
				or (skin.CostTickets == 0 and skin.RequiredAchievement == nil)
			if isSelected then
				btn.Text = string.format("[ĐANG DÙNG] %s - %s", skin.DisplayName, skin.Description)
				btn.BackgroundColor3 = Color3.fromRGB(42, 138, 86)
			elseif isOwned then
				btn.Text = string.format("[SỞ HỮU - CHỌN] %s - %s", skin.DisplayName, skin.Description)
				btn.BackgroundColor3 = Color3.fromRGB(58, 92, 145)
			elseif skin.RequiredAchievement ~= nil then
				btn.Text = string.format("[THÀNH TỰU ÁC MỘNG] %s - %s", skin.DisplayName, skin.Description)
				btn.BackgroundColor3 = Color3.fromRGB(132, 34, 62)
			else
				btn.Text = string.format("[MỞ KHÓA: %d Vé] %s - %s", skin.CostTickets, skin.DisplayName, skin.Description)
				btn.BackgroundColor3 = Color3.fromRGB(145, 92, 38)
			end
		end
	end

	for _, upgId in ipairs(GameConfig.BUS_UPGRADE_ORDER) do
		local btn = upgradeButtons[upgId]
		local upg = GameConfig.BUS_UPGRADES[upgId]
		if btn and upg then
			local lvl = if typeof(busUpgrades[upgId]) == "number"
				then math.clamp(math.floor(busUpgrades[upgId]), 0, upg.MaxLevel)
				else 0
			local totalBonus = lvl * upg.BonusPerLevel
			if lvl >= upg.MaxLevel then
				btn.Text = string.format(
					"[TỐI ĐA %d/%d] %s (+%d%s)",
					lvl,
					upg.MaxLevel,
					upg.DisplayName,
					totalBonus,
					upg.UnitLabel
				)
				btn.BackgroundColor3 = Color3.fromRGB(42, 138, 86)
			else
				local nextCost = upg.Costs[lvl + 1] or 100
				btn.Text = string.format(
					"[Lv.%d/%d -> %d Vé] %s (Hiện +%d%s)",
					lvl,
					upg.MaxLevel,
					nextCost,
					upg.DisplayName,
					totalBonus,
					upg.UnitLabel
				)
				btn.BackgroundColor3 = Color3.fromRGB(54, 112, 138)
			end
		end
	end
end)

-- Bảng Tổng Kết Chuyến Xe (hiện trong thời gian nghỉ & tự động đóng khi chuyến mới bắt đầu)
local summaryToken = 0
RemotesInit.GetEvent("ExpeditionSummaryUpdate").OnClientEvent:Connect(function(payload: { [string]: unknown })
	summaryToken += 1
	local myToken = summaryToken

	if payload.Close == true then
		summaryFrame.Visible = false
		return
	end

	local isVictory = payload.IsVictory == true
	local titleText = if typeof(payload.Title) == "string"
		then payload.Title
		else (if isVictory then "CHIẾN THẮNG!" else "CHUYẾN XE THẤT BẠI")
	local reasonText = if typeof(payload.Reason) == "string" then payload.Reason else ""
	local mvpLine = if typeof(payload.MvpLine) == "string" and #payload.MvpLine > 0
		then payload.MvpLine
		else "MVP Chuyến Xe: Toàn đội đã đồng hành xuyên màn sương đêm!"
	local distKm = if typeof(payload.DistanceKm) == "number" then payload.DistanceKm else 0
	local targetKm = if typeof(payload.TargetKm) == "number" then payload.TargetKm else GameConfig.TARGET_DISTANCE_KM
	local bestKm = if typeof(payload.BestDistanceKm) == "number" then payload.BestDistanceKm else distKm
	local runTimeSec = if typeof(payload.RunTimeSeconds) == "number" then math.floor(payload.RunTimeSeconds) else 0
	local bestTimeSec = if typeof(payload.BestVictoryTimeSec) == "number"
		then math.floor(payload.BestVictoryTimeSec)
		else 0
	local newSpeedRecord = payload.NewSpeedRecord == true
	local earnedTickets = if typeof(payload.EarnedTickets) == "number" then payload.EarnedTickets else 0
	local totalTickets = if typeof(payload.TotalTickets) == "number" then payload.TotalTickets else 0
	local countdownSec = if typeof(payload.IntermissionSeconds) == "number"
		then math.max(1, math.floor(payload.IntermissionSeconds))
		else GameConfig.INTERMISSION_SECONDS

	shopFrame.Visible = false
	guideFrame.Visible = false
	quickPingRow.Visible = false
	summaryTitle.Text = titleText
	summaryReason.Text = reasonText
	summaryMvpLabel.Text = mvpLine

	if isVictory then
		summaryTitle.TextColor3 = Color3.fromRGB(95, 245, 145)
		summaryStroke.Color = Color3.fromRGB(85, 235, 135)
	else
		summaryTitle.TextColor3 = Color3.fromRGB(255, 105, 95)
		summaryStroke.Color = Color3.fromRGB(235, 80, 75)
	end

	statDistanceVal.Text = if distKm > targetKm
		then string.format("%.1f KM\n(VÔ TẬN)", distKm)
		else string.format("%.1f / %.1f KM", distKm, targetKm)
	if isVictory and runTimeSec > 0 then
		local recLine = if newSpeedRecord
			then "KỶ LỤC MỚI: " .. formatClockTime(runTimeSec)
			elseif bestTimeSec > 0 then "Tốt nhất: " .. formatClockTime(bestTimeSec)
			else formatClockTime(runTimeSec)
		statBestVal.Text = string.format("%.1f KM\n%s", bestKm, recLine)
	elseif bestTimeSec > 0 then
		statBestVal.Text = string.format("%.1f KM\n80KM: %s", bestKm, formatClockTime(bestTimeSec))
	else
		statBestVal.Text = string.format("%.1f KM", bestKm)
	end
	statTicketsVal.Text = string.format("+%d Vé\n(Tổng: %d)", math.floor(earnedTickets), math.floor(totalTickets))
	summaryCountdown.Text = string.format("Tự động về Bến Xuất Phát sau: %d giây...", countdownSec)
	summaryFrame.Visible = true

	task.spawn(function()
		for sec = countdownSec, 1, -1 do
			if summaryToken ~= myToken then
				return
			end
			summaryCountdown.Text = string.format("Tự động về Bến Xuất Phát sau: %d giây...", sec)
			task.wait(1)
		end
		if summaryToken == myToken then
			summaryFrame.Visible = false
		end
	end)
end)

Workspace.ChildAdded:Connect(function(child: Instance)
	if child.Name == "NightBus" then
		task.defer(function()
			bindWindowArmorListeners()
			refreshDriverSeatFTUE()
		end)
	end
end)

-- 9. Bảng Sinh Lực Tổ Đội (4 Hz) & Highlight 3D Đồng Đội Gục Ngã xuyên sương mù (Client-only)
local CLASS_SHORT_TAGS: { [string]: string } = {
	Driver = "TX",
	Scout = "TS",
	Medic = "YT",
	Mechanic = "TM",
}
local downedTeammateHighlights: { [Player]: Highlight } = {}

local function clearTeammateHighlight(plr: Player)
	local hl = downedTeammateHighlights[plr]
	if hl then
		hl:Destroy()
		downedTeammateHighlights[plr] = nil
	end
end

Players.PlayerRemoving:Connect(clearTeammateHighlight)

task.spawn(function()
	local blinkPhase = false
	while true do
		task.wait(0.25)
		blinkPhase = not blinkPhase
		fuelAlertStroke.Enabled = latestFuelLow and blinkPhase
		batteryAlertStroke.Enabled = latestBatteryLow and blinkPhase
		hullAlertStroke.Enabled = latestHullLow and blinkPhase

		local playersList = Players:GetPlayers()
		local driverSeat = findDriverSeat()
		local seatOcc = if driverSeat then driverSeat.Occupant else nil
		local occParent = if seatOcc then seatOcc.Parent else nil
		local activeDriver = if occParent and occParent:IsA("Model")
			then Players:GetPlayerFromCharacter(occParent)
			else nil

		local myChar = localPlayer.Character
		local myRoot = if myChar then myChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil

		local visibleCount = math.min(#playersList, #squadRows)
		squadHeader.Text = string.format("TỔ ĐỘI (%d/4)", #playersList)
		squadPanel.Size = UDim2.fromOffset(184, 22 + math.max(1, visibleCount) * 24)

		for rowIdx = 1, #squadRows do
			local rowUI = squadRows[rowIdx]
			local plr = playersList[rowIdx]
			if plr then
				rowUI.RowFrame.Visible = true
				local isDowned = plr:GetAttribute("IsDowned") == true
				local clsAttr = plr:GetAttribute("SelectedClass")
				local clsTag = if typeof(clsAttr) == "string" and CLASS_SHORT_TAGS[clsAttr]
					then CLASS_SHORT_TAGS[clsAttr]
					else "TX"

				local char = plr.Character
				local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
				local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				local hpRatio = if isDowned
					then 0.05
					elseif hum and hum.MaxHealth > 0 then math.clamp(hum.Health / hum.MaxHealth, 0, 1)
					else 1

				local distTag = ""
				if plr == localPlayer then
					distTag = "Bạn"
				elseif myRoot and root then
					local studs = math.floor((root.Position - myRoot.Position).Magnitude + 0.5)
					distTag = tostring(studs) .. "m"
				end

				local roleTag = if isDowned
					then "[GỤC!]"
					elseif plr == activeDriver then "[LÁI]"
					else ("[" .. clsTag .. "]")

				rowUI.NameLabel.Text = string.format("%s %s %s", roleTag, plr.DisplayName, distTag)
				rowUI.NameLabel.TextColor3 = if isDowned
					then Color3.fromRGB(255, 105, 95)
					elseif plr == activeDriver then Color3.fromRGB(255, 225, 105)
					else Color3.fromRGB(230, 238, 250)

				rowUI.HpFill.Size = UDim2.fromScale(hpRatio, 1)
				rowUI.HpFill.BackgroundColor3 = if isDowned or hpRatio <= 0.28
					then Color3.fromRGB(235, 68, 68)
					elseif hpRatio <= 0.6 then Color3.fromRGB(245, 195, 65)
					else Color3.fromRGB(85, 225, 130)
			else
				rowUI.RowFrame.Visible = false
			end
		end

		-- Bật Highlight đỏ xuyên sương mù cho mọi đồng đội đang gục ngã (kể cả khi phòng > 4 người)
		for _, plr in ipairs(playersList) do
			local isDowned = plr:GetAttribute("IsDowned") == true
			local char = plr.Character
			if plr ~= localPlayer and isDowned and char and char.Parent then
				local existingHl = downedTeammateHighlights[plr]
				if existingHl and existingHl.Parent ~= char then
					existingHl:Destroy()
					existingHl = nil
					downedTeammateHighlights[plr] = nil
				end
				if not existingHl then
					local hl = Instance.new("Highlight")
					hl.Name = "TeammateDownedBeacon"
					hl.Adornee = char
					hl.FillColor = Color3.fromRGB(255, 55, 55)
					hl.FillTransparency = 0.55
					hl.OutlineColor = Color3.fromRGB(255, 225, 120)
					hl.OutlineTransparency = 0
					hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					hl.Parent = char
					downedTeammateHighlights[plr] = hl
				else
					existingHl.Enabled = true
				end
			else
				clearTeammateHighlight(plr)
			end
		end
	end
end)

bindWindowArmorListeners()
refreshDriverSeatFTUE()
