--!strict
-- AI Đạo diễn Quái vật Sương Mù: Bóng Đen (sợ đèn pha), Kẻ Bám Kính, Dị Vật Mù Sáng, Băng Quái Đèo Tuyết (sợ Còi Xe [H]) & TollBoss 80 KM

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))
local Theme = require(Shared:WaitForChild("Theme"))

local ServerFolder = script.Parent :: Instance
local BusController = require(ServerFolder:WaitForChild("BusController"))
local DownedReviveManager = require(ServerFolder:WaitForChild("DownedReviveManager"))
local DailyQuestManager = require(ServerFolder:WaitForChild("DailyQuestManager"))
local DataManager = require(ServerFolder:WaitForChild("DataManager"))

local MonsterDirector = {}

type ActiveMonster = {
	Model: Model,
	Root: Part,
	Head: Part,
	Eyes: Part,
	LeftArm: Part,
	RightArm: Part,
	LeftLeg: Part,
	RightLeg: Part,
	AccentPart: Part?,
	HpLabel: TextLabel,
	TypeId: string,
	Health: number,
	MaxHealth: number,
	LastAttackClock: number,
	StunnedUntil: number,
	HitFlashToken: number,
	AnimPhase: number,
	Phase2Triggered: boolean,
}

local monsterFolder: Folder = nil :: any
local activeMonsters: { ActiveMonster } = {}
local lastPlayerMeleeHit: { [Player]: number } = {}
local spawnAccumulator = 0
local nextBossTriggerKm = 76.5
local playerCleanupBound = false
local hornCallbackBound = false
local lastFrostAlertClock = 0
local darkTunnelDarkAccum = 0

local function flashMonsterHit(m: ActiveMonster, flashColor: Color3?)
	local cfg = GameConfig.MONSTERS[m.TypeId]
	if not cfg then
		return
	end
	m.HitFlashToken += 1
	local myToken = m.HitFlashToken
	local hitColor = flashColor or Color3.fromRGB(255, 235, 220)
	local bodyMat = if m.TypeId == "FrostWraith" then Enum.Material.Ice else Enum.Material.Slate
	local limbs = { m.Root, m.Head, m.LeftArm, m.RightArm }
	for _, p in ipairs(limbs) do
		if p.Parent then
			p.Color = hitColor
			p.Material = Enum.Material.Neon
		end
	end
	task.delay(0.10, function()
		if m.HitFlashToken ~= myToken then
			return
		end
		for _, p in ipairs(limbs) do
			if p.Parent then
				p.Color = cfg.BodyColor
				p.Material = bodyMat
			end
		end
	end)
end

local function updateHpDisplay(m: ActiveMonster)
	local cfg = GameConfig.MONSTERS[m.TypeId]
	local isStunned = os.clock() < m.StunnedUntil
	if isStunned then
		m.HpLabel.Text = cfg.DisplayName .. " đang choáng"
		m.HpLabel.TextColor3 = Theme.COLOR.Frost
	elseif m.Phase2Triggered then
		m.HpLabel.Text = cfg.DisplayName .. " nổi giận"
		m.HpLabel.TextColor3 = Theme.COLOR.Danger
	else
		m.HpLabel.Text = cfg.DisplayName
		m.HpLabel.TextColor3 = if cfg.IsBoss then Theme.COLOR.Sign else Theme.COLOR.Bone
	end
	local gui = m.HpLabel.Parent
	local track = if gui then gui:FindFirstChild("HpTrack") else nil
	local fill = if track then track:FindFirstChild("HpFill") else nil
	if fill and fill:IsA("Frame") then
		fill.Size = UDim2.fromScale(math.clamp(m.Health / math.max(1, m.MaxHealth), 0, 1), 1)
	end
end

local function safeLookAt(fromPos: Vector3, targetPos: Vector3): CFrame
	local flatTarget = Vector3.new(targetPos.X, fromPos.Y, targetPos.Z)
	if (flatTarget - fromPos).Magnitude < 0.05 then
		return CFrame.new(fromPos)
	end
	return CFrame.lookAt(fromPos, flatTarget)
end

local function makeMonsterSubPart(
	parent: Instance,
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function syncMonsterRigCFrames(
	m: ActiveMonster,
	cfg: GameConfig.MonsterSpec,
	rootCF: CFrame,
	now: number,
	isMoving: boolean,
	isStunned: boolean
)
	local s = cfg.Scale
	local bobY = if isMoving and not isStunned then math.abs(math.sin(now * 7.5 + m.AnimPhase)) * 0.35 else 0
	local bodySwayZ = if isStunned
		then math.sin(now * 28) * 0.12
		elseif isMoving then math.sin(now * 7.5 + m.AnimPhase) * 0.08
		else 0
	local animatedRootCF = rootCF * CFrame.new(0, bobY, 0) * CFrame.Angles(0, 0, bodySwayZ)
	m.Root.CFrame = animatedRootCF

	local headOffsetY = if m.TypeId == "GlassCrawler" then (s.Y * 0.38) else (s.Y * 0.5 + s.X * 0.28)
	local headOffsetZ = if m.TypeId == "GlassCrawler" then (-s.Z * 0.42) else (-s.Z * 0.08)
	local headTilt = if isStunned then math.sin(now * 24) * 0.25 else math.sin(now * 3.2 + m.AnimPhase) * 0.06
	local headCF = animatedRootCF * CFrame.new(0, headOffsetY, headOffsetZ) * CFrame.Angles(0, 0, headTilt)
	if m.Head.Parent then
		m.Head.CFrame = headCF
	end

	if m.Eyes.Parent then
		local headHalfZ = m.Head.Size.Z * 0.52
		m.Eyes.CFrame = headCF * CFrame.new(0, m.Head.Size.Y * 0.08, -headHalfZ)
	end

	-- Hoạt ảnh vung tay & vồ khi áp sát tấn công
	local sinceAttack = now - m.LastAttackClock
	local lungePitch = if sinceAttack < 0.35
		then math.rad(72 * (1 - sinceAttack / 0.35))
		elseif isStunned then math.rad(-22)
		elseif isMoving then math.rad(28 + math.sin(now * 7.5 + m.AnimPhase) * 24)
		else math.rad(12)
	local rightPitch = if sinceAttack < 0.35
		then lungePitch
		elseif isStunned then math.rad(-22)
		elseif isMoving then math.rad(28 - math.sin(now * 7.5 + m.AnimPhase) * 24)
		else math.rad(12)

	local armX = s.X * 0.58
	local armY = if m.TypeId == "GlassCrawler" then (s.Y * 0.05) else (s.Y * 0.14)
	local armZ = -s.Z * 0.22
	if m.LeftArm.Parent then
		m.LeftArm.CFrame = animatedRootCF * CFrame.new(-armX, armY, armZ) * CFrame.Angles(lungePitch, 0, math.rad(10))
	end
	if m.RightArm.Parent then
		m.RightArm.CFrame = animatedRootCF * CFrame.new(armX, armY, armZ) * CFrame.Angles(rightPitch, 0, math.rad(-10))
	end

	-- Hoạt ảnh sải chân đối pha với tay khi quái đuổi theo xe
	local legStride = if isMoving and not isStunned then math.sin(now * 7.5 + m.AnimPhase) * math.rad(30) else 0
	local legX = s.X * 0.28
	local legY = -s.Y * 0.42
	local legZ = if m.TypeId == "GlassCrawler" then (s.Z * 0.38) else 0
	if m.LeftLeg.Parent then
		m.LeftLeg.CFrame = animatedRootCF * CFrame.new(-legX, legY, legZ) * CFrame.Angles(-legStride, 0, 0)
	end
	if m.RightLeg.Parent then
		m.RightLeg.CFrame = animatedRootCF * CFrame.new(legX, legY, legZ) * CFrame.Angles(legStride, 0, 0)
	end

	local accent = m.AccentPart
	if accent and accent.Parent then
		if m.TypeId == "FrostWraith" then
			accent.CFrame = headCF * CFrame.new(0, m.Head.Size.Y * 0.58, 0) * CFrame.Angles(0, now * 1.1, 0)
		elseif m.TypeId == "TollBoss" then
			accent.CFrame = headCF * CFrame.new(0, m.Head.Size.Y * 0.62, 0) * CFrame.Angles(0, math.sin(now * 2) * 0.2, 0)
		elseif m.TypeId == "FogBrute" then
			accent.CFrame = animatedRootCF * CFrame.new(0, s.Y * 0.38, s.Z * 0.12) * CFrame.Angles(math.rad(-14), 0, 0)
		else
			accent.CFrame = headCF * CFrame.new(0, m.Head.Size.Y * 0.5, 0)
		end
	end
end

local function buildMonsterModel(typeId: string, spawnPos: Vector3): (Model, Part, Part, Part, Part, Part, Part, Part, Part?, TextLabel)
	local cfg = GameConfig.MONSTERS[typeId]
	local model = Instance.new("Model")
	model.Name = typeId
	model.Parent = monsterFolder

	local bodyMat = if typeId == "FrostWraith" then Enum.Material.Ice else Enum.Material.Slate
	local body = Instance.new("Part")
	body.Name = "Torso"
	body.Anchored = true
	body.CanCollide = false
	body.Size = cfg.Scale
	body.Position = spawnPos
	body.Color = cfg.BodyColor
	body.Material = bodyMat
	body.Parent = model
	model.PrimaryPart = body

	local headSize = Vector3.new(cfg.Scale.X * 0.64, cfg.Scale.X * 0.62, cfg.Scale.X * 0.64)
	local head = makeMonsterSubPart(model, "MonsterHead", headSize, cfg.BodyColor, bodyMat)

	local eyes = makeMonsterSubPart(
		model,
		"GlowingEyes",
		Vector3.new(headSize.X * 0.68, math.max(0.32, headSize.Y * 0.22), 0.24),
		cfg.EyeColor,
		Enum.Material.Neon
	)

	local armThick = math.max(0.55, cfg.Scale.X * 0.24)
	local armLen = if typeId == "GlassCrawler" then (cfg.Scale.Z * 1.15) else (cfg.Scale.Y * 0.72)
	local armSize = Vector3.new(armThick, armLen, armThick)
	local leftArm = makeMonsterSubPart(model, "LeftArm", armSize, cfg.BodyColor, bodyMat)
	local rightArm = makeMonsterSubPart(model, "RightArm", armSize, cfg.BodyColor, bodyMat)

	local legThick = math.max(0.55, cfg.Scale.X * 0.26)
	local legLen = math.max(1.4, cfg.Scale.Y * 0.46)
	local legSize = Vector3.new(legThick, legLen, legThick)
	local leftLeg = makeMonsterSubPart(model, "LeftLeg", legSize, cfg.BodyColor, bodyMat)
	local rightLeg = makeMonsterSubPart(model, "RightLeg", legSize, cfg.BodyColor, bodyMat)

	local accentPart: Part? = nil
	if typeId == "FrostWraith" then
		accentPart = makeMonsterSubPart(
			model,
			"IceCrown",
			Vector3.new(headSize.X * 0.85, headSize.Y * 0.55, headSize.Z * 0.85),
			Color3.fromRGB(190, 245, 255),
			Enum.Material.Ice
		)
	elseif typeId == "TollBoss" then
		accentPart = makeMonsterSubPart(
			model,
			"BossTollCrown",
			Vector3.new(headSize.X * 1.45, headSize.Y * 0.42, headSize.Z * 0.45),
			Color3.fromRGB(255, 210, 55),
			Enum.Material.Neon
		)
	elseif typeId == "FogBrute" then
		accentPart = makeMonsterSubPart(
			model,
			"BruteShoulders",
			Vector3.new(cfg.Scale.X * 1.22, cfg.Scale.Y * 0.26, cfg.Scale.Z * 0.85),
			Color3.fromRGB(58, 18, 22),
			Enum.Material.Slate
		)
	end

	if typeId == "FrostWraith" then
		local frostAura = Instance.new("ParticleEmitter")
		frostAura.Name = "FrostMistEmitter"
		frostAura.Color = ColorSequence.new(Color3.fromRGB(185, 240, 255), Color3.fromRGB(235, 250, 255))
		frostAura.Size = NumberSequence.new(0.55, 0.08)
		frostAura.Transparency = NumberSequence.new(0.25, 1)
		frostAura.Lifetime = NumberRange.new(0.6, 1.0)
		frostAura.Rate = 8
		frostAura.Speed = NumberRange.new(1.5, 3.5)
		frostAura.SpreadAngle = Vector2.new(180, 180)
		frostAura.Parent = body
	end

	local hitSound = Instance.new("Sound")
	hitSound.Name = "HitSound"
	hitSound.SoundId = GameConfig.SOUNDS.MeleeHit
	hitSound.Volume = 0.7
	hitSound.RollOffMaxDistance = 75
	hitSound.Parent = body

	-- Thanh tên & máu 3D rõ ràng phía trên đầu Quái
	local hpGui = Instance.new("BillboardGui")
	hpGui.Name = "MonsterHP"
	hpGui.Size = UDim2.fromOffset(if cfg.IsBoss then 240 else 160, 34)
	hpGui.StudsOffset = Vector3.new(0, cfg.Scale.Y * 0.62 + headSize.Y + 1.0, 0)
	hpGui.MaxDistance = 120
	hpGui.Parent = body

	local hpLbl = Instance.new("TextLabel")
	hpLbl.Size = UDim2.new(1, 0, 0, 22)
	hpLbl.BackgroundTransparency = 1
	hpLbl.Font = Theme.FONT.BodyBold
	hpLbl.TextSize = if cfg.IsBoss then 20 else 16
	hpLbl.TextColor3 = Theme.COLOR.Bone
	hpLbl.TextStrokeColor3 = Theme.COLOR.Ink
	hpLbl.TextStrokeTransparency = 0.3
	hpLbl.Text = cfg.DisplayName
	hpLbl.Parent = hpGui

	local hpTrack = Instance.new("Frame")
	hpTrack.Name = "HpTrack"
	hpTrack.AnchorPoint = Vector2.new(0.5, 0)
	hpTrack.Position = UDim2.new(0.5, 0, 0, 25)
	hpTrack.Size = UDim2.new(0, if cfg.IsBoss then 160 else 72, 0, 4)
	hpTrack.BackgroundColor3 = Theme.COLOR.Ink
	hpTrack.BackgroundTransparency = 0.3
	hpTrack.BorderSizePixel = 0
	hpTrack.Parent = hpGui
	local hpFill = Instance.new("Frame")
	hpFill.Name = "HpFill"
	hpFill.Size = UDim2.fromScale(1, 1)
	hpFill.BackgroundColor3 = Theme.COLOR.Coach
	hpFill.BorderSizePixel = 0
	hpFill.Parent = hpTrack

	local hitPrompt = Instance.new("ProximityPrompt")
	hitPrompt.ActionText = "Đánh"
	hitPrompt.ObjectText = cfg.DisplayName
	hitPrompt.HoldDuration = 0.15
	hitPrompt.MaxActivationDistance = if cfg.IsBoss then 14 else 10
	hitPrompt.RequiresLineOfSight = false
	hitPrompt.Parent = body

	return model, body, head, eyes, leftArm, rightArm, leftLeg, rightLeg, accentPart, hpLbl
end

local function getScaledMonsterMaxHealth(typeId: string, baseMaxHealth: number): number
	local difficulty = GameConfig.GetDifficultyProfile(#Players:GetPlayers())
	local mult = 1.0
	if typeId == "FogBrute" then
		mult = difficulty.FogBruteHealthMultiplier
	elseif typeId == "TollBoss" then
		mult = difficulty.TollBossHealthMultiplier * BusController.GetTollBossMercy()
	elseif typeId == "FrostWraith" then
		mult = difficulty.FrostWraithHealthMultiplier
	end
	local snap = BusController.GetSnapshot()
	local distanceKm = if snap and typeof(snap.DistanceKm) == "number" then snap.DistanceKm else 0
	if distanceKm > GameConfig.TARGET_DISTANCE_KM then
		local endlessTiers = math.floor((distanceKm - GameConfig.TARGET_DISTANCE_KM) / 40) + 1
		mult *= (1 + endlessTiers * 0.15)
	end
	if BusController.IsNightmareMode() then
		mult *= GameConfig.NIGHTMARE_MODE.MonsterHealthMultiplier
	end
	return math.max(1, math.round(baseMaxHealth * mult))
end

local function registerMonster(typeId: string, spawnPos: Vector3)
	local cfg = GameConfig.MONSTERS[typeId]
	local scaledMaxHealth = getScaledMonsterMaxHealth(typeId, cfg.MaxHealth)
	local model, root, head, eyes, leftArm, rightArm, leftLeg, rightLeg, accentPart, hpLbl =
		buildMonsterModel(typeId, spawnPos)
	local record: ActiveMonster = {
		Model = model,
		Root = root,
		Head = head,
		Eyes = eyes,
		LeftArm = leftArm,
		RightArm = rightArm,
		LeftLeg = leftLeg,
		RightLeg = rightLeg,
		AccentPart = accentPart,
		HpLabel = hpLbl,
		TypeId = typeId,
		Health = scaledMaxHealth,
		MaxHealth = scaledMaxHealth,
		LastAttackClock = 0,
		StunnedUntil = 0,
		HitFlashToken = 0,
		AnimPhase = math.random() * math.pi * 2,
		Phase2Triggered = false,
	}
	syncMonsterRigCFrames(record, cfg, CFrame.new(spawnPos), os.clock(), false, false)
	updateHpDisplay(record)

	local prompt = root:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.Triggered:Connect(function(attacker: Player)
			if attacker:GetAttribute("IsDowned") == true or not root.Parent then
				return
			end
			local char = attacker.Character
			local attackerRoot = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			local maxReach = if cfg.IsBoss then 22 else 18
			if not attackerRoot or (attackerRoot.Position - root.Position).Magnitude > maxReach then
				return
			end
			local now = os.clock()
			if lastPlayerMeleeHit[attacker] and (now - lastPlayerMeleeHit[attacker]) < 0.45 then
				return
			end
			lastPlayerMeleeHit[attacker] = now

			local meleeDmg = if now < record.StunnedUntil then GameConfig.HORN_COUNTER.StunnedMeleeDamage else 35
			record.Health -= meleeDmg
			flashMonsterHit(record)
			updateHpDisplay(record)
			DailyQuestManager.AddQuestProgress(attacker, "DefeatMonsters", 1)
			DataManager.IncrementRunStat(attacker, "RunMonsterHits", 1)
			RemotesInit.GetEvent("ClientFeedbackFX"):FireClient(attacker, "HitMonster", 0.5)
			local snd = root:FindFirstChild("HitSound") :: Sound?
			if snd then
				snd:Play()
			end
		end)
	end

	table.insert(activeMonsters, record)
end

local function chooseMonsterType(distanceKm: number, headlightsOn: boolean): string
	if distanceKm >= GameConfig.CURRENT_UPDATE.SnowZoneStartKm and math.random() < 0.32 then
		return "FrostWraith"
	elseif distanceKm >= 22 and headlightsOn and math.random() < 0.30 then
		return "FogBrute"
	elseif distanceKm >= 12 and math.random() < 0.38 then
		return "GlassCrawler"
	end
	return "ShadowWalker"
end

local function handleBusHornBlast(busPos: Vector3, honker: Player): boolean
	local now = os.clock()
	local blastRadius = GameConfig.HORN_COUNTER.BlastRadius
	local pushDist = GameConfig.HORN_COUNTER.PushbackDistance
	local affectedCount = 0

	for _, m in ipairs(activeMonsters) do
		local cfg = GameConfig.MONSTERS[m.TypeId]
		if cfg and cfg.StunnedByHorn == true and m.Health > 0 and m.Root.Parent then
			local delta = m.Root.Position - busPos
			local dist = delta.Magnitude
			if dist <= blastRadius then
				affectedCount += 1
				local blastDmg = cfg.HornBlastDamage or 55
				local stunDur = cfg.HornStunDuration or 4.5
				m.Health -= blastDmg
				m.StunnedUntil = math.max(m.StunnedUntil, now + stunDur)

				local flatPush = Vector3.new(delta.X, 0, delta.Z)
				local pushDir = if flatPush.Magnitude > 0.1 then flatPush.Unit else Vector3.new(1, 0, -1).Unit
				local pushedPos = Vector3.new(
					m.Root.Position.X + pushDir.X * pushDist,
					cfg.Scale.Y * 0.5,
					m.Root.Position.Z + pushDir.Z * pushDist
				)
				local pushedCF = safeLookAt(pushedPos, busPos)
				syncMonsterRigCFrames(m, cfg, pushedCF, now, false, true)
				flashMonsterHit(m, Color3.fromRGB(160, 245, 255))
				updateHpDisplay(m)

				local snd = m.Root:FindFirstChild("HitSound") :: Sound?
				if snd then
					snd:Play()
				end
			end
		end
	end

	if affectedCount > 0 then
		BusController.ClearFrostChill()
		DailyQuestManager.IncrementAchievementStat(honker, "FrostBreaks", affectedCount)
		RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
			string.format(
				"Tiếng còi làm vỡ lớp băng, %d con đang choáng.",
				affectedCount
			),
			Color3.fromRGB(120, 240, 255)
		)
		return true
	end
	return false
end

local function findClosestOutdoorPlayer(fromPos: Vector3, busPos: Vector3): (Player?, BasePart?, number)
	local bestPlayer: Player? = nil
	local bestRoot: BasePart? = nil
	local bestDist = 48

	for _, player in ipairs(Players:GetPlayers()) do
		if player:GetAttribute("IsDowned") ~= true then
			local char = player.Character
			local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
			local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if hum and hum.Health > 0 and root then
				local distFromBus = (root.Position - busPos).Magnitude
				if distFromBus > 11 then
					local d = (root.Position - fromPos).Magnitude
					if d < bestDist then
						bestDist = d
						bestPlayer = player
						bestRoot = root
					end
				end
			end
		end
	end

	return bestPlayer, bestRoot, bestDist
end

function MonsterDirector.SpawnAmbushGroup(typeId: string, originPos: Vector3, count: number)
	if not monsterFolder or not monsterFolder.Parent then
		return
	end
	local cfg = GameConfig.MONSTERS[typeId]
	if not cfg then
		return
	end
	local spawnCount = math.max(0, math.floor(count))
	for idx = 1, spawnCount do
		local angle = (idx / math.max(1, spawnCount)) * math.pi * 2 + math.random() * 0.7
		local radius = math.random(6, 12)
		local spawnPos = Vector3.new(
			originPos.X + math.cos(angle) * radius,
			cfg.Scale.Y * 0.5,
			originPos.Z + math.sin(angle) * radius
		)
		registerMonster(typeId, spawnPos)
	end
end

function MonsterDirector.ApplyCrowbarHit(attacker: Player, origin: Vector3, lookDir: Vector3): boolean
	local now = os.clock()
	local maxRange = GameConfig.GEAR.CrowbarRange
	local flatLook = Vector3.new(lookDir.X, 0, lookDir.Z)
	local lookUnit = if flatLook.Magnitude > 0.01 then flatLook.Unit else Vector3.new(0, 0, -1)

	local bestTarget: ActiveMonster? = nil
	local bestDist = maxRange

	for _, m in ipairs(activeMonsters) do
		if m.Health > 0 and m.Root.Parent then
			local delta = m.Root.Position - origin
			local dist = delta.Magnitude
			if dist <= bestDist then
				local flatDelta = Vector3.new(delta.X, 0, delta.Z)
				local dot = if flatDelta.Magnitude > 0.01 then flatDelta.Unit:Dot(lookUnit) else 1
				if dot >= 0.15 or dist <= 5.5 then
					bestDist = dist
					bestTarget = m
				end
			end
		end
	end

	if not bestTarget then
		return false
	end

	local dmg = if now < bestTarget.StunnedUntil
		then GameConfig.GEAR.CrowbarStunnedDamage
		else GameConfig.GEAR.CrowbarDamage
	bestTarget.Health -= dmg
	-- Trúng đòn thì khựng lại một nhịp, người cầm xà beng giành được thế chủ động
	if bestTarget.TypeId ~= "TollBoss" then
		bestTarget.LastAttackClock = now
	end
	flashMonsterHit(bestTarget)
	updateHpDisplay(bestTarget)
	DailyQuestManager.AddQuestProgress(attacker, "DefeatMonsters", 1)
	DataManager.IncrementRunStat(attacker, "RunMonsterHits", 1)
	RemotesInit.GetEvent("ClientFeedbackFX"):FireClient(attacker, "HitMonster", 0.75)

	local snd = bestTarget.Root:FindFirstChild("HitSound") :: Sound?
	if snd then
		snd:Play()
	end
	return true
end

function MonsterDirector.ApplyUVFlashlightBurn(_holder: Player, origin: Vector3, lookDir: Vector3, dt: number)
	local maxRange = GameConfig.GEAR.UVFlashlightRange
	local flatLook = Vector3.new(lookDir.X, 0, lookDir.Z)
	local lookUnit = if flatLook.Magnitude > 0.01 then flatLook.Unit else Vector3.new(0, 0, -1)

	for _, m in ipairs(activeMonsters) do
		local cfg = GameConfig.MONSTERS[m.TypeId]
		if cfg and cfg.BurnedByHeadlights and m.Health > 0 and m.Root.Parent then
			local delta = m.Root.Position - origin
			local dist = delta.Magnitude
			if dist > 0.1 and dist <= maxRange then
				local flatDelta = Vector3.new(delta.X, 0, delta.Z)
				local dirUnit = if flatDelta.Magnitude > 0.01 then flatDelta.Unit else lookUnit
				if dirUnit:Dot(lookUnit) >= 0.55 then
					m.Health -= GameConfig.GEAR.UVFlashlightDps * dt
					local pushed = Vector3.new(
						m.Root.Position.X + dirUnit.X * 10 * dt,
						cfg.Scale.Y * 0.5,
						m.Root.Position.Z + dirUnit.Z * 10 * dt
					)
					local pushedCF = safeLookAt(pushed, origin)
					syncMonsterRigCFrames(m, cfg, pushedCF, os.clock(), true, false)
					updateHpDisplay(m)
				end
			end
		end
	end
end

function MonsterDirector.ApplyFlareBurn(flarePos: Vector3, dt: number)
	local radius = GameConfig.GEAR.FlareRadius
	local dps = GameConfig.GEAR.FlareBurnDps
	for _, m in ipairs(activeMonsters) do
		local cfg = GameConfig.MONSTERS[m.TypeId]
		if cfg and cfg.BurnedByHeadlights and m.Health > 0 and m.Root.Parent then
			local delta = m.Root.Position - flarePos
			local dist = delta.Magnitude
			if dist <= radius then
				m.Health -= dps * dt
				local flatDelta = Vector3.new(delta.X, 0, delta.Z)
				local pushUnit = if flatDelta.Magnitude > 0.05 then flatDelta.Unit else Vector3.new(1, 0, 0)
				local pushed = Vector3.new(
					m.Root.Position.X + pushUnit.X * 12 * dt,
					cfg.Scale.Y * 0.5,
					m.Root.Position.Z + pushUnit.Z * 12 * dt
				)
				local pushedCF = safeLookAt(pushed, flarePos)
				syncMonsterRigCFrames(m, cfg, pushedCF, os.clock(), true, false)
				updateHpDisplay(m)
			end
		end
	end
end

function MonsterDirector.ResetAll()
	for _, m in ipairs(activeMonsters) do
		m.Model:Destroy()
	end
	table.clear(activeMonsters)
	table.clear(lastPlayerMeleeHit)
	spawnAccumulator = 0
	nextBossTriggerKm = 76.5
	lastFrostAlertClock = 0
	darkTunnelDarkAccum = 0
end

function MonsterDirector.Init()
	local existing = Workspace:FindFirstChild("ActiveFogMonsters") :: Folder?
	if existing then
		existing:Destroy()
	end
	monsterFolder = Instance.new("Folder")
	monsterFolder.Name = "ActiveFogMonsters"
	monsterFolder.Parent = Workspace
	if not playerCleanupBound then
		playerCleanupBound = true
		Players.PlayerRemoving:Connect(function(plr: Player)
			lastPlayerMeleeHit[plr] = nil
		end)
	end
	if not hornCallbackBound then
		hornCallbackBound = true
		BusController.RegisterHornBlastCallback(handleBusHornBlast)
	end
	MonsterDirector.ResetAll()
end

function MonsterDirector.Step(dt: number, providedSnap: { [string]: any }?)
	local snap = providedSnap or BusController.GetSnapshot()
	if not snap or snap.GameEnded then
		return
	end

	local busPos: Vector3 = snap.BusPosition
	local distanceKm: number = snap.DistanceKm
	local headlightsOn: boolean = snap.HeadlightsOn
	local inDarkTunnel: boolean = snap.InDarkTunnel == true
	local inStormBridge: boolean = snap.InStormBridge == true

	-- Phục kích trong Hầm Tối Đen: nếu tài xế tắt đèn pha quá 3.5s trong hầm, Kẻ Bám Kính lao ra!
	if inDarkTunnel and not headlightsOn then
		darkTunnelDarkAccum += dt
		if darkTunnelDarkAccum >= GameConfig.DARK_TUNNEL.DarkAmbushDelaySec and #activeMonsters < 15 then
			darkTunnelDarkAccum = 0
			local sideSign = if math.random(0, 1) == 0 then -1 else 1
			local ambushPos = Vector3.new(
				math.clamp(busPos.X + sideSign * 11, -18, 18),
				1.8,
				busPos.Z - 26
			)
			registerMonster("GlassCrawler", ambushPos)
			RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
				"Hầm tối mà không có đèn. Có thứ gì vừa rơi từ trần xuống, bật đèn pha lên.",
				Color3.fromRGB(255, 115, 85)
			)
		end
	else
		darkTunnelDarkAccum = 0
	end

	-- Kích hoạt Boss Trạm Thu Phí Cuối tại mốc 76.5 KM (và tái xuất mỗi 80 KM trong Chế Độ Vô Tận!)
	if distanceKm >= nextBossTriggerKm then
		local isFirstBoss = nextBossTriggerKm < 80
		local bossLabelKm = math.floor(nextBossTriggerKm + 3.5)
		nextBossTriggerKm += GameConfig.TARGET_DISTANCE_KM
		local bossZ = if isFirstBoss then -7920 else (busPos.Z - 320)
		local bossPos = Vector3.new(0, 6.2, bossZ)
		registerMonster("TollBoss", bossPos)
		RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
			string.format(
				"Có người đứng giữa cổng thu phí ở km %d. Đèn trạm tắt đã lâu mà ông ta vẫn chưa về.",
				bossLabelKm
			),
			Color3.fromRGB(255, 195, 55)
		)
	end

	-- Sinh quái thường từ mốc 1.2 KM trở đi (co giãn giới hạn đồng thời theo số người chơi & Chế Độ Ác Mộng)
	local isNightmare = BusController.IsNightmareMode()
	if distanceKm >= 1.2 then
		local difficulty = GameConfig.GetDifficultyProfile(#Players:GetPlayers())
		spawnAccumulator += dt
		local baseInterval = math.max(3.8, 9.5 - distanceKm * 0.07)
		local spawnInterval: number = if isNightmare
			then math.max(2.9, baseInterval * GameConfig.NIGHTMARE_MODE.SpawnIntervalMultiplier)
			else baseInterval
		-- Đỗ dưới đèn trạm thì chúng ngại lại gần, đủ thời gian nhặt đồ và nghe khách kể chuyện
		local fromStation = math.abs(((busPos.Z - 75) + 500) % 1000 - 500)
		if (tonumber(snap.Speed) or 0) < 4 and fromStation < 45 then
			spawnInterval *= GameConfig.STATION_LIGHT_SPAWN_SLOWDOWN
		end
		local maxMonsters = if isNightmare
			then math.min(15, difficulty.MaxActiveMonsters + GameConfig.NIGHTMARE_MODE.ExtraMaxMonsters)
			else difficulty.MaxActiveMonsters
		if spawnAccumulator >= spawnInterval and #activeMonsters < maxMonsters then
			spawnAccumulator = 0
			local typeId = chooseMonsterType(distanceKm, headlightsOn)
			local sideSign = if math.random(0, 1) == 0 then -1 else 1
			local rawSpawnX = busPos.X + sideSign * math.random(18, 34)
			local spawnX = if (inDarkTunnel or inStormBridge) then math.clamp(rawSpawnX, -18, 18) else rawSpawnX
			local spawnPos = Vector3.new(spawnX, busPos.Y + 2.5, busPos.Z - math.random(45, 95))
			registerMonster(typeId, spawnPos)

			if typeId == "FogBrute" then
				RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
					"Đèn pha vừa đánh thức một con to. Tắt đèn đi, nó sẽ mất dấu.",
					Color3.fromRGB(255, 80, 70)
				)
			elseif typeId == "FrostWraith" then
				local alertNow = os.clock()
				if (alertNow - lastFrostAlertClock) >= 12 then
					lastFrostAlertClock = alertNow
					RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
						"Băng quái bám theo, xe đang chậm lại. Bấm còi, băng trên người nó sẽ vỡ.",
						Color3.fromRGB(130, 235, 255)
					)
				end
			end
		end
	end

	local now = os.clock()
	for idx = #activeMonsters, 1, -1 do
		local m = activeMonsters[idx]
		local cfg = GameConfig.MONSTERS[m.TypeId]
		local pos = m.Root.Position

		local maxKeepDist = if cfg.IsBoss then 450 else 220
		if m.Health <= 0 or (pos - busPos).Magnitude > maxKeepDist then
			local dyingModel = m.Model
			local wasKilled = m.Health <= 0
			table.remove(activeMonsters, idx)
			if wasKilled then
				-- Hiệu ứng tan biến nhanh 0.12s (đã tách khỏi activeMonsters nên 0 hitbox thừa)
				for _, desc in ipairs(dyingModel:GetDescendants()) do
					if desc:IsA("BasePart") then
						desc.Material = Enum.Material.Neon
						desc.Transparency = 0.55
					elseif desc:IsA("ProximityPrompt") then
						desc.Enabled = false
					end
				end
				task.delay(0.12, function()
					if dyingModel.Parent then
						dyingModel:Destroy()
					end
				end)
			else
				dyingModel:Destroy()
			end
			continue
		end

		-- Kích hoạt Giai đoạn 2 (Cuồng Nộ) khi TollBoss tụt dưới 50% máu!
		if cfg.IsBoss and not m.Phase2Triggered and m.Health <= (m.MaxHealth * 0.5) then
			m.Phase2Triggered = true
			m.Eyes.Color = Color3.fromRGB(255, 55, 65)
			local crown = m.AccentPart
			if crown and crown.Parent then
				crown.Color = Color3.fromRGB(255, 60, 75)
			end
			updateHpDisplay(m)
			RemotesInit.GetEvent("ClientFeedbackFX"):FireAllClients("BusImpact", 0.95)
			RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(
				"Người gác trạm nổi giận và gọi thêm hai bóng đen. Bật đèn pha lên.",
				Color3.fromRGB(255, 85, 75)
			)
			-- Triệu hồi tối đa 2 ShadowWalker nếu tổng số quái chưa vượt trần Mobile
			local roomLeft = math.max(0, 15 - #activeMonsters)
			local summonCount = math.min(2, roomLeft)
			if summonCount > 0 then
				MonsterDirector.SpawnAmbushGroup("ShadowWalker", pos, summonCount)
			end
		end

		-- Trạng thái bị choáng vỡ băng do sóng âm Còi Xe [H] (giữ cố định tọa độ gốc, chỉ lắc góc nghiêng)
		if m.StunnedUntil > 0 then
			if now < m.StunnedUntil then
				local fixedPos = Vector3.new(pos.X, cfg.Scale.Y * 0.5, pos.Z)
				local stunnedCF = safeLookAt(fixedPos, busPos)
				syncMonsterRigCFrames(m, cfg, stunnedCF, now, false, true)
				continue
			else
				m.StunnedUntil = 0
				updateHpDisplay(m)
			end
		end

		-- Hơi lạnh của Băng Quái Đèo Tuyết làm giảm tốc độ xe khi áp sát (khắc chế bằng Còi Xe [H])
		if cfg.FrostSlowRatio ~= nil and (pos - busPos).Magnitude <= 28 then
			BusController.ApplyFrostChill(1.5, cfg.FrostSlowRatio)
		end

		-- Thiêu đốt Bóng Đen dưới luồng Đèn Pha Xe Khách
		local relToBus = pos - busPos
		if cfg.BurnedByHeadlights and headlightsOn then
			if relToBus.Z < -10 and relToBus.Z > -115 and math.abs(relToBus.X) < 15 then
				m.Health -= 28 * dt
				updateHpDisplay(m)
				local pushDir = Vector3.new(if relToBus.X >= 0 then 1 else -1, 0, -0.5).Unit
				pos += pushDir * 16 * dt
			end
		end

		-- Dị Vật Khổng Lồ Mù Sáng mất dấu khi tài xế kịp TẮT đèn pha (giữ tư thế phẳng cân bằng)
		if cfg.OnlyAggroWhenLightsOn and not headlightsOn then
			local lookVec = m.Root.CFrame.LookVector
			local flatLook = Vector3.new(lookVec.X, 0, lookVec.Z)
			local flatPos = Vector3.new(pos.X, cfg.Scale.Y * 0.5, pos.Z)
			local idleCF = safeLookAt(flatPos, flatPos + flatLook)
			syncMonsterRigCFrames(m, cfg, idleCF, now, false, false)
			continue
		end

		local targetPlayer, targetPlayerRoot, playerDist = findClosestOutdoorPlayer(pos, busPos)
		local targetPos = if targetPlayerRoot then targetPlayerRoot.Position else busPos
		local flatDelta = Vector3.new(targetPos.X - pos.X, 0, targetPos.Z - pos.Z)
		local dist = flatDelta.Magnitude
		local isMoving = false

		if dist > 2.5 then
			isMoving = true
			local phaseMult = if m.Phase2Triggered then 1.28 else 1.0
			local nightmareSpeedMult = if isNightmare then GameConfig.NIGHTMARE_MODE.MonsterSpeedMultiplier else 1.0
			local effectiveMoveSpeed = cfg.MoveSpeed * phaseMult * nightmareSpeedMult
			local stepVec = flatDelta.Unit * math.min(dist - 2, effectiveMoveSpeed * dt)
			pos = Vector3.new(pos.X + stepVec.X, cfg.Scale.Y * 0.5, pos.Z + stepVec.Z)
		else
			pos = Vector3.new(pos.X, cfg.Scale.Y * 0.5, pos.Z)
		end

		local lookCF = safeLookAt(pos, targetPos)
		syncMonsterRigCFrames(m, cfg, lookCF, now, isMoving, false)

		local reachBus = if cfg.IsBoss then 19.5 else 16.5
		if (now - m.LastAttackClock) >= 1.25 then
			local dmgMult = if isNightmare then GameConfig.NIGHTMARE_MODE.MonsterDamageMultiplier else 1.0
			local playerDmg = math.max(1, math.round(cfg.DamageToPlayer * dmgMult))
			local armorDmg = math.max(1, math.round(cfg.DamageToArmor * dmgMult))
			if targetPlayer and targetPlayerRoot and playerDist <= 5.5 then
				m.LastAttackClock = now
				DownedReviveManager.ApplyDamage(targetPlayer, playerDmg)
			elseif (pos - busPos).Magnitude <= reachBus then
				m.LastAttackClock = now
				local brokeThrough = BusController.ApplyMonsterAttackToBus(armorDmg)
				if brokeThrough then
					for _, plr in ipairs(Players:GetPlayers()) do
						local c = plr.Character
						local r = if c then c:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
						if r and (r.Position - busPos).Magnitude <= 15 then
							DownedReviveManager.ApplyDamage(plr, math.floor(playerDmg * 0.5))
						end
					end
				end
			end
		end
	end
end

return MonsterDirector
