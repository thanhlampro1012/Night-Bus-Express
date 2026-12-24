--!strict
-- src/client/WaypointController.luau
-- Diem danh dau 3D (BillboardGui kem khoang cach) cho Ghe Lai, Nap Xang/Pin & Cua Kinh hong

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local WaypointController = {}

local cachedBus: Instance? = nil
local driverLabel: TextLabel? = nil
local refuelLabel: TextLabel? = nil
local windowLabel: TextLabel? = nil
local windowPartAttached: BasePart? = nil

local function makeBeacon(part: BasePart, name: string, offsetY: number, width: number, col: Color3): TextLabel
	local old = part:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = name
	bb.Size = UDim2.new(0, width, 0, 28)
	bb.StudsOffset = Vector3.new(0, offsetY, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 140
	bb.Enabled = false
	bb.Parent = part

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 1, 0)
	lbl.BackgroundColor3 = Color3.fromRGB(18, 21, 28)
	lbl.BackgroundTransparency = 0.2
	lbl.TextColor3 = col
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.Text = ""
	lbl.Parent = bb

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = lbl
	local s = Instance.new("UIStroke")
	s.Color = col
	s.Thickness = 1.5
	s.Parent = lbl
	local cap = Instance.new("UITextSizeConstraint")
	cap.MinTextSize = 9
	cap.MaxTextSize = 13
	cap.Parent = lbl
	return lbl
end

local function destroyBeacon(lbl: TextLabel?)
	if lbl and lbl.Parent then
		lbl.Parent:Destroy()
	end
end

local function setBeaconState(lbl: TextLabel?, visible: boolean, text: string?, color: Color3?)
	if not lbl or not lbl.Parent then
		return
	end
	local bb = lbl.Parent
	if bb and bb:IsA("BillboardGui") then
		bb.Enabled = visible
	end
	if visible and text then
		lbl.Text = text
	end
	if color then
		lbl.TextColor3 = color
		local st = lbl:FindFirstChildOfClass("UIStroke")
		if st then
			st.Color = color
		end
	end
end

local function getPlayerPos(): Vector3?
	local lp = Players.LocalPlayer
	local char = if lp then lp.Character else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if hrp and hrp:IsA("BasePart") then
		return hrp.Position
	end
	return nil
end

local function withDist(lbl: TextLabel?, text: string, myPos: Vector3?): string
	if not (lbl and myPos) then
		return text
	end
	local bb = lbl.Parent
	local part = if bb then bb.Parent else nil
	if part and part:IsA("BasePart") then
		local dist = math.floor((part.Position - myPos).Magnitude + 0.5)
		return text .. " · " .. tostring(dist) .. "m"
	end
	return text
end

local function attachIfMissing(bus: Instance, partName: string, guiName: string, offsetY: number, width: number, col: Color3, current: TextLabel?): TextLabel?
	if current and current.Parent then
		return current
	end
	local part = bus:FindFirstChild(partName)
	if part and part:IsA("BasePart") then
		return makeBeacon(part, guiName, offsetY, width, col)
	end
	return nil
end

function WaypointController.cleanup()
	destroyBeacon(driverLabel)
	destroyBeacon(refuelLabel)
	destroyBeacon(windowLabel)
	driverLabel = nil
	refuelLabel = nil
	windowLabel = nil
	windowPartAttached = nil
	cachedBus = nil
end

function WaypointController.update(distanceKm: number, speed: number, fuel: number, battery: number, gameEnded: boolean, hidden: boolean)
	if hidden or gameEnded then
		setBeaconState(driverLabel, false, nil, nil)
		setBeaconState(refuelLabel, false, nil, nil)
		setBeaconState(windowLabel, false, nil, nil)
		return
	end

	local bus = Workspace:FindFirstChild("NightBus")
	if not bus then
		return
	end
	if cachedBus ~= bus then
		WaypointController.cleanup()
		cachedBus = bus
	end

	local myPos = getPlayerPos()
	driverLabel = attachIfMissing(bus, "DriverSeat", "WpDriverSeat", 4.4, 128, Color3.fromRGB(250, 204, 21), driverLabel)
	refuelLabel = attachIfMissing(bus, "RefuelPoint", "WpRefuel", 4.2, 136, Color3.fromRGB(251, 146, 60), refuelLabel)

	local showDriver = (distanceKm <= 1.5) and (speed < 5)
	setBeaconState(driverLabel, showDriver, withDist(driverLabel, "🚌 Ghế Lái", myPos), Color3.fromRGB(250, 204, 21))

	local showRefuel = (fuel < 35) or (battery < 35)
	setBeaconState(refuelLabel, showRefuel, withDist(refuelLabel, "⛽ Nạp Xăng / Pin", myPos), Color3.fromRGB(251, 146, 60))

	local damagedPart: BasePart? = nil
	local lowestHp = 50
	local winFolder = bus:FindFirstChild("WindowFolder")
	if winFolder then
		for i = 1, 4 do
			local wp = winFolder:FindFirstChild("Window_" .. tostring(i))
			if wp and wp:IsA("BasePart") then
				local hpAttr = wp:GetAttribute("ArmorHealth")
				if typeof(hpAttr) == "number" and hpAttr < lowestHp then
					lowestHp = hpAttr
					damagedPart = wp
				end
			end
		end
	end

	if damagedPart ~= windowPartAttached then
		destroyBeacon(windowLabel)
		windowLabel = nil
		windowPartAttached = damagedPart
		if damagedPart then
			windowLabel = makeBeacon(damagedPart, "WpDamagedWindow", 3.4, 142, Color3.fromRGB(248, 113, 113))
		end
	end
	setBeaconState(windowLabel, damagedPart ~= nil, withDist(windowLabel, "🔧 Gia Cố Cửa Kính", myPos), Color3.fromRGB(248, 113, 113))
end

return WaypointController
