--!strict
-- Bộ nhận diện chung của nhà xe Sương Đêm: màu lấy từ chính chiếc xe (vàng biển hiệu, đỏ hông xe, trắng mui xe)
-- Dùng cho cả HUD phía Client lẫn biển hiệu 3D phía Server để mọi chữ trong game cùng một giọng.

local Theme = {}

Theme.COLOR = {
	Ink = Color3.fromRGB(23, 19, 15), -- nền tối ấm, giống lòng xe ban đêm
	InkSoft = Color3.fromRGB(38, 32, 26),
	InkLine = Color3.fromRGB(74, 64, 53),
	Bone = Color3.fromRGB(240, 233, 219), -- chữ chính
	BoneDim = Color3.fromRGB(190, 180, 163), -- chữ phụ
	Sign = Color3.fromRGB(242, 182, 50), -- vàng biển hiệu
	Coach = Color3.fromRGB(194, 59, 42), -- đỏ hông xe
	Danger = Color3.fromRGB(255, 118, 92), -- chữ báo nguy trên nền tối
	Ok = Color3.fromRGB(142, 201, 126),
	Frost = Color3.fromRGB(158, 214, 236),
	Ticket = Color3.fromRGB(214, 230, 206), -- giấy vé xe màu xanh nhạt
	TicketInk = Color3.fromRGB(28, 52, 38),
	TicketDim = Color3.fromRGB(70, 94, 78),
	Stamp = Color3.fromRGB(178, 44, 36),
}

-- Oswald cho biển hiệu và số, Source Sans cho câu văn. Cả hai đều có đủ dấu tiếng Việt.
Theme.FONT = {
	Sign = Enum.Font.Oswald,
	Body = Enum.Font.SourceSans,
	BodyStrong = Enum.Font.SourceSansSemibold,
	BodyBold = Enum.Font.SourceSansBold,
}

-- Dán một dòng chữ lên một mặt của Part (biển hiệu, hông xe, đuôi xe)
function Theme.PaintSign(
	part: BasePart,
	face: Enum.NormalId,
	text: string,
	textColor: Color3,
	backColor: Color3?,
	pixelsPerStud: number?
): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = face
	gui.LightInfluence = 0
	gui.Brightness = 1.4
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixelsPerStud or 40
	gui.Parent = part

	local lbl = Instance.new("TextLabel")
	lbl.Name = "SignText"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = if backColor then 0 else 1
	lbl.BackgroundColor3 = backColor or Theme.COLOR.Ink
	lbl.BorderSizePixel = 0
	lbl.Font = Theme.FONT.Sign
	lbl.TextScaled = true
	lbl.TextColor3 = textColor
	lbl.Text = text
	lbl.Parent = gui

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.12, 0)
	pad.PaddingBottom = UDim.new(0.12, 0)
	pad.PaddingLeft = UDim.new(0.04, 0)
	pad.PaddingRight = UDim.new(0.04, 0)
	pad.Parent = lbl
	return lbl
end

-- Nhãn nổi trên đầu người hoặc quái: chữ có viền tối, không có hộp nền che cảnh
function Theme.FloatingLabel(
	parent: Instance,
	name: string,
	text: string,
	textColor: Color3,
	offsetY: number,
	maxDistance: number
): (BillboardGui, TextLabel)
	local bb = Instance.new("BillboardGui")
	bb.Name = name
	bb.Size = UDim2.fromOffset(220, 40)
	bb.StudsOffset = Vector3.new(0, offsetY, 0)
	bb.MaxDistance = maxDistance
	bb.LightInfluence = 0
	bb.Parent = parent

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Theme.FONT.BodyBold
	lbl.TextSize = 17
	lbl.TextWrapped = true
	lbl.TextColor3 = textColor
	lbl.TextStrokeColor3 = Theme.COLOR.Ink
	lbl.TextStrokeTransparency = 0.25
	lbl.Text = text
	lbl.Parent = bb
	return bb, lbl
end

return Theme
