--!strict
-- Hệ thống Gục Ngã & Cứu Đồng Đội (v2.1 Hardened):
-- 1. Khóa đồng thời WalkSpeed, JumpPower, JumpHeight và HumanoidStateType.Jumping cho cả R15 & R6.
-- 2. Class Y Tá Ca Đêm (Medic) cứu nhanh gấp đôi (0.9s thay vì 1.8s) và hồi 85 HP (+5 Vé Vàng).
-- 3. Đưa người chơi vào muộn thẳng lên khoang Xe Khách thay vì rơi xuống vực phía sau.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))

local ServerFolder = script.Parent :: Instance
local DataManager = require(ServerFolder:WaitForChild("DataManager"))
local DailyQuestManager = require(ServerFolder:WaitForChild("DailyQuestManager"))

local DownedReviveManager = {}

-- Quản lý tập trung token giữ phím cứu nhanh của Medic và dọn sạch khi người chơi rời phòng
local medicHoldToken: { [Player]: number } = {}
Players.PlayerRemoving:Connect(function(plr: Player)
	medicHoldToken[plr] = nil
end)

local function getWalkSpeedForPlayer(player: Player): number
	local prof = DataManager.GetProfile(player)
	local cls = if prof then GameConfig.CLASSES[prof.SelectedClass] else nil
	local bonus = if cls then cls.WalkSpeedBonus else 0
	return 16 + bonus
end

local function clearDownedVisuals(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart")
	if root then
		local prompt = root:FindFirstChild("TeammateRevivePrompt")
		if prompt then
			prompt:Destroy()
		end
		local tag = root:FindFirstChild("DownedBillboard")
		if tag then
			tag:Destroy()
		end
	end
end

local function detachPlayerFromSeat(hum: Humanoid)
	local seatPart = hum.SeatPart
	if seatPart then
		local seatWeld = seatPart:FindFirstChild("SeatWeld")
		if seatWeld then
			seatWeld:Destroy()
		end
	end
	hum.Sit = false
end

local function turnOffFlashlightInContainer(container: Instance?)
	if not container then
		return
	end
	local uvTool = container:FindFirstChild("UVFlashlight")
	if uvTool and uvTool:IsA("Tool") then
		uvTool:SetAttribute("IsLit", false)
		local lens = uvTool:FindFirstChild("UVLens")
		local beam = if lens then lens:FindFirstChild("UVBeamLight") :: SpotLight? else nil
		if beam then
			beam.Enabled = false
		end
		if lens and lens:IsA("BasePart") then
			lens.Material = Enum.Material.SmoothPlastic
			lens.Color = Color3.fromRGB(65, 72, 86)
		end
	end
end

function DownedReviveManager.RevivePlayer(player: Player, restoredHp: number?)
	player:SetAttribute("IsDowned", false)
	local char = player.Character
	if not char then
		return
	end

	clearDownedVisuals(char)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Health = math.clamp(restoredHp or 65, 25, hum.MaxHealth)
		hum.WalkSpeed = getWalkSpeedForPlayer(player)
		hum.JumpPower = 50
		hum.JumpHeight = 7.2
		hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	end
end

function DownedReviveManager.EnterDownedState(player: Player)
	if player:GetAttribute("IsDowned") == true then
		return
	end

	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not char or not hum or not root then
		return
	end

	player:SetAttribute("IsDowned", true)
	hum:UnequipTools()
	-- Tắt hoàn toàn Đèn Pin UV cả trong balo lẫn nhân vật nếu đang bật trước khi gục ngã
	turnOffFlashlightInContainer(player:FindFirstChildOfClass("Backpack"))
	turnOffFlashlightInContainer(char)
	detachPlayerFromSeat(hum)
	hum.Health = 5
	hum.WalkSpeed = 0
	hum.JumpPower = 0
	hum.JumpHeight = 0
	hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)

	clearDownedVisuals(char)

	local bb = Instance.new("BillboardGui")
	bb.Name = "DownedBillboard"
	bb.Size = UDim2.fromOffset(180, 44)
	bb.StudsOffset = Vector3.new(0, 3.4, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 120
	bb.Parent = root

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(165, 20, 25)
	lbl.BackgroundTransparency = 0.15
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(255, 235, 235)
	lbl.Text = "GỤC NGÃ - CẦN CỨU [E]!"
	lbl.Parent = bb

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TeammateRevivePrompt"
	prompt.ActionText = "Cứu Dậy " .. player.DisplayName
	prompt.ObjectText = "Đồng Đội Bị Gục"
	prompt.HoldDuration = 1.8
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = root

	local function completeRescue(rescuer: Player)
		if player:GetAttribute("IsDowned") ~= true then
			return
		end
		if rescuer == player or rescuer:GetAttribute("IsDowned") == true then
			return
		end
		local rescuerChar = rescuer.Character
		local rescuerRoot = if rescuerChar then rescuerChar:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not rescuerRoot or not root.Parent or (rescuerRoot.Position - root.Position).Magnitude > 18 then
			return
		end
		local rescuerProf = DataManager.GetProfile(rescuer)
		local rescuerClass = if rescuerProf then GameConfig.CLASSES[rescuerProf.SelectedClass] else nil
		local healTo = if rescuerClass then rescuerClass.ReviveHealthRestore else 55

		DownedReviveManager.RevivePlayer(player, healTo)
		DataManager.IncrementRunStat(rescuer, "RunRevives", 1)
		DailyQuestManager.IncrementAchievementStat(rescuer, "TotalRevives", 1)

		if rescuerProf and rescuerProf.SelectedClass == "Medic" then
			DataManager.AddTickets(rescuer, 5, false, "Gameplay", "Medic_ReviveBonus")
		end

		RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
			string.format("%s đã cấp cứu thành công cho %s (+%d HP)!", rescuer.DisplayName, player.DisplayName, healTo),
			Color3.fromRGB(95, 240, 145)
		)
	end

	prompt.PromptButtonHoldBegan:Connect(function(rescuer: Player)
		local rescuerProf = DataManager.GetProfile(rescuer)
		local rescuerClass = if rescuerProf then GameConfig.CLASSES[rescuerProf.SelectedClass] else nil
		local fastDuration = if rescuerClass then rescuerClass.ReviveHoldDuration else 1.8
		if
			rescuerProf
			and fastDuration < prompt.HoldDuration
			and rescuer ~= player
			and rescuer:GetAttribute("IsDowned") ~= true
		then
			local nextTok = (medicHoldToken[rescuer] or 0) + 1
			medicHoldToken[rescuer] = nextTok
			task.delay(fastDuration, function()
				if medicHoldToken[rescuer] ~= nextTok or not prompt.Parent or not root.Parent then
					return
				end
				local rescuerChar = rescuer.Character
				local rescuerRoot = if rescuerChar
					then rescuerChar:FindFirstChild("HumanoidRootPart") :: BasePart?
					else nil
				if rescuerRoot and (rescuerRoot.Position - root.Position).Magnitude <= 14 then
					completeRescue(rescuer)
				end
			end)
		end
	end)

	prompt.PromptButtonHoldEnded:Connect(function(rescuer: Player)
		if medicHoldToken[rescuer] then
			medicHoldToken[rescuer] += 1
		end
	end)

	prompt.Triggered:Connect(completeRescue)

	RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
		player.DisplayName .. " đã bị Quái Sương Mù đánh gục! Hãy lại gần giữ [E] để cứu!",
		Color3.fromRGB(255, 85, 75)
	)
end

function DownedReviveManager.ApplyDamage(player: Player, amount: number)
	if amount <= 0 or player:GetAttribute("IsDowned") == true then
		return
	end
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not hum or hum.Health <= 0 then
		return
	end

	if (hum.Health - amount) <= 2 then
		DownedReviveManager.EnterDownedState(player)
	else
		hum:TakeDamage(amount)
	end
end

function DownedReviveManager.BindCharacter(player: Player, character: Model, currentBusPos: Vector3, distanceKm: number)
	player:SetAttribute("IsDowned", false)
	local humObj = character:WaitForChild("Humanoid", 5)
	local rootObj = character:WaitForChild("HumanoidRootPart", 5)
	local hum = if humObj and humObj:IsA("Humanoid") then humObj else nil
	local root = if rootObj and rootObj:IsA("BasePart") then rootObj else nil
	if not hum or not root then
		return
	end

	hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)

	hum.HealthChanged:Connect(function(newHp: number)
		if newHp <= 1 and player:GetAttribute("IsDowned") ~= true then
			DownedReviveManager.EnterDownedState(player)
		elseif player:GetAttribute("IsDowned") == true and newHp < 5 then
			hum.Health = 5
		end
	end)

	if distanceKm > 0.6 then
		task.defer(function()
			if not root.Parent or not hum.Parent then
				return
			end
			-- Ưu tiên đặt người chơi vào ghế phụ trống để không bị trượt khỏi xe đang chạy nhanh
			local busModel = Workspace:FindFirstChild("NightBus")
			if busModel and busModel:IsA("Model") then
				for seatIdx = 1, 3 do
					local seatInst = busModel:FindFirstChild("PassengerSeat_" .. tostring(seatIdx))
					if seatInst and seatInst:IsA("Seat") and seatInst.Occupant == nil then
						root.CFrame = seatInst.CFrame + Vector3.new(0, 1.8, 0)
						seatInst:Sit(hum)
						return
					end
				end
			end
			root.CFrame = CFrame.new(currentBusPos + Vector3.new(0, 3.0, -1.0))
		end)
	end
end

function DownedReviveManager.TeleportAllToBusOrDepot(targetBusPos: Vector3, healFull: boolean)
	for idx, plr in ipairs(Players:GetPlayers()) do
		if healFull then
			DownedReviveManager.RevivePlayer(plr, 100)
		end
		local char = plr.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if hum then
			detachPlayerFromSeat(hum)
			if healFull then
				hum.Health = hum.MaxHealth
			end
		end
		if root then
			root.AssemblyLinearVelocity = Vector3.zero
			local offset = Vector3.new(((idx - 1) % 2) * 2.2 - 1.0, 2.8, 1.5 + math.floor((idx - 1) / 2) * 2.5)
			root.CFrame = CFrame.new(targetBusPos + offset)
		end
	end
end

function DownedReviveManager.AreAllActivePlayersDowned(): boolean
	local list = Players:GetPlayers()
	if #list == 0 then
		return false
	end
	local checked = 0
	for _, plr in ipairs(list) do
		local c = plr.Character
		if c and c:FindFirstChild("HumanoidRootPart") then
			checked += 1
			if plr:GetAttribute("IsDowned") ~= true then
				return false
			end
		end
	end
	return checked > 0
end

function DownedReviveManager.NeedsTeamReviveOrHeal(): boolean
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr:GetAttribute("IsDowned") == true then
			return true
		end
		local c = plr.Character
		local h = if c then c:FindFirstChildOfClass("Humanoid") else nil
		if not h or h.Health < (h.MaxHealth - 10) then
			return true
		end
	end
	return false
end

return DownedReviveManager
