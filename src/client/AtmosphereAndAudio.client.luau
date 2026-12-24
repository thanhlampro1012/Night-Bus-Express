--!strict
-- Hiệu ứng rung động cơ Diesel, cảnh báo tài nguyên yếu & Thời tiết Mưa Bão / Sấm Chớp cục bộ tối ưu Mobile

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))

local fxGui = Instance.new("ScreenGui")
fxGui.Name = "BusAtmosphereFX"
fxGui.IgnoreGuiInset = true
fxGui.ResetOnSpawn = false
fxGui.DisplayOrder = -1
fxGui.Parent = playerGui

local dangerBorder = Instance.new("Frame")
dangerBorder.Size = UDim2.fromScale(1, 1)
dangerBorder.BackgroundColor3 = Color3.fromRGB(185, 20, 20)
dangerBorder.BackgroundTransparency = 1
dangerBorder.BorderSizePixel = 0
dangerBorder.Active = false
dangerBorder.Parent = fxGui

local lightningOverlay = Instance.new("Frame")
lightningOverlay.Name = "LightningFlashOverlay"
lightningOverlay.Size = UDim2.fromScale(1, 1)
lightningOverlay.BackgroundColor3 = Color3.fromRGB(215, 232, 255)
lightningOverlay.BackgroundTransparency = 1
lightningOverlay.BorderSizePixel = 0
lightningOverlay.Active = false
lightningOverlay.Parent = fxGui

-- Hiệu ứng viền kính phủ băng khi bị Băng Quái làm chậm (0 Instance.new trong RenderStepped)
local frostOverlay = Instance.new("Frame")
frostOverlay.Name = "FrostGlassOverlay"
frostOverlay.Size = UDim2.fromScale(1, 1)
frostOverlay.BackgroundColor3 = Color3.fromRGB(125, 215, 255)
frostOverlay.BackgroundTransparency = 1
frostOverlay.BorderSizePixel = 0
frostOverlay.Active = false
frostOverlay.Parent = fxGui

local frostEdgeStroke = Instance.new("UIStroke")
frostEdgeStroke.Color = Color3.fromRGB(185, 240, 255)
frostEdgeStroke.Thickness = 12
frostEdgeStroke.Transparency = 1
frostEdgeStroke.Parent = frostOverlay

-- Hiệu ứng cảnh báo kính rạn nhẹ khi giáp cửa sổ xuống thấp (< 40%)
local crackedOverlay = Instance.new("Frame")
crackedOverlay.Name = "CrackedGlassOverlay"
crackedOverlay.Size = UDim2.fromScale(1, 1)
crackedOverlay.BackgroundColor3 = Color3.fromRGB(220, 230, 240)
crackedOverlay.BackgroundTransparency = 1
crackedOverlay.BorderSizePixel = 0
crackedOverlay.Active = false
crackedOverlay.Parent = fxGui

local crackedEdgeStroke = Instance.new("UIStroke")
crackedEdgeStroke.Color = Color3.fromRGB(235, 195, 165)
crackedEdgeStroke.Thickness = 6
crackedEdgeStroke.Transparency = 1
crackedEdgeStroke.Parent = crackedOverlay

-- Phản hồi đánh trúng Quái (HitMarker tâm màn hình) & xung sóng âm Còi Xe (tạo 1 lần)
local hitMarkerLabel = Instance.new("TextLabel")
hitMarkerLabel.Name = "MeleeHitMarker"
hitMarkerLabel.AnchorPoint = Vector2.new(0.5, 0.5)
hitMarkerLabel.Position = UDim2.fromScale(0.5, 0.5)
hitMarkerLabel.Size = UDim2.fromOffset(36, 36)
hitMarkerLabel.BackgroundTransparency = 1
hitMarkerLabel.Font = Enum.Font.GothamBlack
hitMarkerLabel.TextSize = 24
hitMarkerLabel.TextColor3 = Color3.fromRGB(255, 230, 120)
hitMarkerLabel.TextStrokeTransparency = 0.25
hitMarkerLabel.TextTransparency = 1
hitMarkerLabel.Text = "✕"
hitMarkerLabel.Active = false
hitMarkerLabel.Parent = fxGui

local hornPulseOverlay = Instance.new("Frame")
hornPulseOverlay.Name = "HornBlastPulse"
hornPulseOverlay.Size = UDim2.fromScale(1, 1)
hornPulseOverlay.BackgroundColor3 = Color3.fromRGB(135, 235, 255)
hornPulseOverlay.BackgroundTransparency = 1
hornPulseOverlay.BorderSizePixel = 0
hornPulseOverlay.Active = false
hornPulseOverlay.Parent = fxGui

-- Cụm hạt mưa vô hình bám theo CurrentCamera trên Client (mật độ nhẹ tối ưu cho Mobile)
local rainPart = Instance.new("Part")
rainPart.Name = "NightBusClientRainEmitter"
rainPart.Anchored = true
rainPart.CanCollide = false
rainPart.CanQuery = false
rainPart.CanTouch = false
rainPart.CastShadow = false
rainPart.Transparency = 1
rainPart.Size = Vector3.new(44, 1, 44)
rainPart.CFrame = CFrame.new(0, 40, 0)
rainPart.Parent = Workspace

local rainEmitter = Instance.new("ParticleEmitter")
rainEmitter.Name = "NightRainDrops"
rainEmitter.Enabled = false
rainEmitter.EmissionDirection = Enum.NormalId.Bottom
rainEmitter.Rate = 75
rainEmitter.Lifetime = NumberRange.new(0.65, 0.95)
rainEmitter.Speed = NumberRange.new(42, 54)
rainEmitter.SpreadAngle = Vector2.new(4, 4)
rainEmitter.Acceleration = Vector3.new(-4, -18, 0)
rainEmitter.Size = NumberSequence.new(0.08)
rainEmitter.Squash = NumberSequence.new(2.2)
rainEmitter.Orientation = Enum.ParticleOrientation.VelocityParallel
rainEmitter.Color = ColorSequence.new(Color3.fromRGB(175, 200, 230))
rainEmitter.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.72),
	NumberSequenceKeypoint.new(0.25, 0.52),
	NumberSequenceKeypoint.new(0.85, 0.58),
	NumberSequenceKeypoint.new(1, 1),
})
rainEmitter.LightEmission = 0.15
rainEmitter.LightInfluence = 0.6
rainEmitter.Parent = rainPart

local bgmGroup = Instance.new("SoundGroup")
bgmGroup.Name = "NBE_BGM"
bgmGroup.Parent = SoundService

local ambientBgmSound = Instance.new("Sound")
ambientBgmSound.Name = "NightBusAmbientBgm"
ambientBgmSound.SoundId = GameConfig.SOUNDS.EngineLoop
ambientBgmSound.Looped = true
ambientBgmSound.Volume = 0.09
ambientBgmSound.PlaybackSpeed = 0.45
ambientBgmSound.SoundGroup = bgmGroup
ambientBgmSound.Parent = SoundService

local bgmEq = Instance.new("EqualizerSoundEffect")
bgmEq.LowGain = 4
bgmEq.MidGain = -4
bgmEq.HighGain = -12
bgmEq.Parent = ambientBgmSound

if localPlayer:GetAttribute("BgmVolumeScale") == nil then
	localPlayer:SetAttribute("BgmVolumeScale", 0.7)
end
if localPlayer:GetAttribute("SfxVolumeScale") == nil then
	localPlayer:SetAttribute("SfxVolumeScale", 1.0)
end
if localPlayer:GetAttribute("ReduceMotion") == nil then
	localPlayer:SetAttribute("ReduceMotion", false)
end

local function getBgmScale(): number
	local v = localPlayer:GetAttribute("BgmVolumeScale")
	return if typeof(v) == "number" then math.clamp(v, 0, 1) else 0.7
end

local function getSfxScale(): number
	local v = localPlayer:GetAttribute("SfxVolumeScale")
	return if typeof(v) == "number" then math.clamp(v, 0, 1) else 1.0
end

local bgmVolumeScale = getBgmScale()
local sfxVolumeScale = getSfxScale()
local reduceMotionEnabled = localPlayer:GetAttribute("ReduceMotion") == true
bgmGroup.Volume = bgmVolumeScale

local function syncAmbientBgm()
	local muted = localPlayer:GetAttribute("AmbientAudioMuted") == true
	if muted or bgmVolumeScale <= 0 then
		bgmGroup.Volume = 0
		if ambientBgmSound.IsPlaying then
			ambientBgmSound:Pause()
		end
	else
		bgmGroup.Volume = bgmVolumeScale
		ambientBgmSound.Volume = 0.09
		if not ambientBgmSound.IsPlaying then
			pcall(function()
				ambientBgmSound:Play()
			end)
		end
	end
end

localPlayer:GetAttributeChangedSignal("BgmVolumeScale"):Connect(function()
	bgmVolumeScale = getBgmScale()
	syncAmbientBgm()
end)
localPlayer:GetAttributeChangedSignal("SfxVolumeScale"):Connect(function()
	sfxVolumeScale = getSfxScale()
end)
localPlayer:GetAttributeChangedSignal("ReduceMotion"):Connect(function()
	reduceMotionEnabled = localPlayer:GetAttribute("ReduceMotion") == true
end)
syncAmbientBgm()

-- Tiếng sấm rền xa dùng âm thanh chuẩn trong GameConfig + Reverb & Equalizer trầm
local thunderSound = Instance.new("Sound")
thunderSound.Name = "DistantThunderSound"
thunderSound.SoundId = GameConfig.SOUNDS.CrashImpact
thunderSound.Volume = 0.62
thunderSound.PlaybackSpeed = 0.38
thunderSound.Parent = SoundService

local thunderReverb = Instance.new("ReverbSoundEffect")
thunderReverb.DecayTime = 4.2
thunderReverb.Density = 0.85
thunderReverb.Diffusion = 0.85
thunderReverb.WetLevel = 2
thunderReverb.DryLevel = -4
thunderReverb.Parent = thunderSound

local thunderEq = Instance.new("EqualizerSoundEffect")
thunderEq.LowGain = 6
thunderEq.MidGain = -3
thunderEq.HighGain = -12
thunderEq.Parent = thunderSound

-- Âm thanh gió rít vùng Đèo Bão Tuyết (>= 30 KM) & nhịp căng thẳng khi Quái áp sát (tạo 1 lần)
local snowWindSound = Instance.new("Sound")
snowWindSound.Name = "SnowPassWindLoop"
snowWindSound.SoundId = GameConfig.SOUNDS.EngineLoop
snowWindSound.Looped = true
snowWindSound.Volume = 0
snowWindSound.PlaybackSpeed = 1.65
snowWindSound.Parent = SoundService

local windEq = Instance.new("EqualizerSoundEffect")
windEq.LowGain = -18
windEq.MidGain = -4
windEq.HighGain = 6
windEq.Parent = snowWindSound

local tensionSound = Instance.new("Sound")
tensionSound.Name = "MonsterProximityTension"
tensionSound.SoundId = GameConfig.SOUNDS.DangerAlert
tensionSound.Looped = false
tensionSound.Volume = 0.28
tensionSound.PlaybackSpeed = 0.72
tensionSound.Parent = SoundService

local tensionEq = Instance.new("EqualizerSoundEffect")
tensionEq.LowGain = 5
tensionEq.MidGain = -4
tensionEq.HighGain = -14
tensionEq.Parent = tensionSound

local currentBusSpeed = 0
local currentDistanceKm = 0
local currentGameEnded = false
local lowResourceAlert = false
local currentIsFrosted = false
local currentArmorCracked = false
local monsterProximityRatio = 0
local lastTensionPulseClock = 0
local shakeEndClock = 0
local shakeIntensity = 0
local hitMarkerEndClock = 0
local hornPulseEndClock = 0
local latestBusPosition = Vector3.new(0, 3.2, 6)

local rainActive = false
local inSnowPassMode = false
local inDarkTunnelMode = false
local nightmareModeActive = false
local dawnProgress = 0
local function resolveInitialGraphicsQuality(): number
	local qAttr = localPlayer:GetAttribute("GraphicsQuality")
	if typeof(qAttr) == "number" then
		return math.clamp(math.floor(qAttr), 1, 3)
	end
	if localPlayer:GetAttribute("LowGraphicsMode") == true then
		return 1
	end
	return 2
end
local graphicsQuality = resolveInitialGraphicsQuality()
local lowGraphicsEnabled = (graphicsQuality == 1)
local ambientAudioMuted = localPlayer:GetAttribute("AmbientAudioMuted") == true
local lightningInProgress = false
local stormSessionToken = 0

type CachedMotor = {
	Motor: Motor6D,
	BaseC0: CFrame,
}
local cachedBusModel: Model? = nil
local cachedChassisPart: BasePart? = nil
local cachedDriverSeat: VehicleSeat? = nil
local cachedDashLabel: TextLabel? = nil
local steeringMotorEntry: CachedMotor? = nil
local wheelMotors: { CachedMotor } = {}
local wiperMotors: { CachedMotor } = {}
local headlightCones: { BasePart } = {}
local tireSprayEmitters: { ParticleEmitter } = {}
local wheelSpinAngle = 0
local smoothedClientSteer = 0
local lastMotorScanClock = 0

local function refreshCachedBusMotors(forceRescan: boolean?)
	local busInst = Workspace:FindFirstChild("NightBus")
	local bus = if busInst and busInst:IsA("Model") then busInst else nil
	if not forceRescan and bus == cachedBusModel and #wheelMotors > 0 then
		return
	end
	cachedBusModel = bus
	cachedChassisPart = if bus then bus.PrimaryPart else nil
	cachedDriverSeat = nil
	cachedDashLabel = nil
	steeringMotorEntry = nil
	table.clear(wheelMotors)
	table.clear(wiperMotors)
	table.clear(headlightCones)
	table.clear(tireSprayEmitters)
	if not bus then
		return
	end
	local dashPanel = bus:FindFirstChild("DashboardGlowPanel")
	local dashGui = if dashPanel then dashPanel:FindFirstChild("DashboardLiveGui") else nil
	local dashLbl = if dashGui then dashGui:FindFirstChild("DashTelemetryLabel") else nil
	if dashLbl and dashLbl:IsA("TextLabel") then
		cachedDashLabel = dashLbl
	end
	local seatInst = bus:FindFirstChild("DriverSeat")
	if seatInst and seatInst:IsA("VehicleSeat") then
		cachedDriverSeat = seatInst
	end
	local steerRim = bus:FindFirstChild("SteeringWheelRim")
	local steerMotor = if steerRim then steerRim:FindFirstChild("SteeringSpinMotor") else nil
	if steerMotor and steerMotor:IsA("Motor6D") then
		steeringMotorEntry = { Motor = steerMotor, BaseC0 = steerMotor.C0 }
	end
	for idx = 1, 4 do
		local wheel = bus:FindFirstChild("Wheel_" .. tostring(idx))
		local motor = if wheel then wheel:FindFirstChild("WheelSpinMotor") else nil
		if motor and motor:IsA("Motor6D") then
			table.insert(wheelMotors, { Motor = motor, BaseC0 = motor.C0 })
		end
	end
	for _, wName in ipairs({ "WiperLeft", "WiperRight" }) do
		local wiper = bus:FindFirstChild(wName)
		local motor = if wiper then wiper:FindFirstChild("WiperPivotMotor") else nil
		if motor and motor:IsA("Motor6D") then
			table.insert(wiperMotors, { Motor = motor, BaseC0 = motor.C0 })
		end
	end
	for _, coneName in ipairs({ "HeadlightConeLeft", "HeadlightConeRight" }) do
		local cone = bus:FindFirstChild(coneName)
		if cone and cone:IsA("BasePart") then
			cone.LocalTransparencyModifier = if lowGraphicsEnabled then 1 else 0
			table.insert(headlightCones, cone)
		end
	end
	for _, sprayName in ipairs({ "TireSprayLeft", "TireSprayRight" }) do
		local anchor = bus:FindFirstChild(sprayName)
		local emitter = if anchor then anchor:FindFirstChild("TireSpray") else nil
		if emitter and emitter:IsA("ParticleEmitter") then
			table.insert(tireSprayEmitters, emitter)
		end
	end
end

local function computeDawnProgress(distanceKm: number, gameEnded: boolean): number
	if gameEnded then
		return if distanceKm >= (GameConfig.TARGET_DISTANCE_KM - 0.5) then 1.0 else 0.0
	end
	local targetKm = GameConfig.TARGET_DISTANCE_KM
	local startDawnKm = targetKm - 5.0
	if distanceKm < startDawnKm then
		return 0.0
	elseif distanceKm <= (targetKm + 0.5) then
		return math.clamp((distanceKm - startDawnKm) / 5.0, 0, 1)
	elseif distanceKm <= (targetKm + 3.5) then
		-- Chế Độ Vô Tận vượt 80 KM: bình minh dịu dần trở lại màn đêm sinh tồn
		return 1.0 - math.clamp((distanceKm - (targetKm + 0.5)) / 3.0, 0, 1)
	end
	return 0.0
end

local function applyBaseAtmosphereLighting()
	if inDarkTunnelMode then
		Lighting.ClockTime = 0.5
		Lighting.Brightness = 0.24
		Lighting.Ambient = Color3.fromRGB(14, 16, 22)
		Lighting.OutdoorAmbient = if nightmareModeActive
			then Color3.fromRGB(26, 14, 18)
			else Color3.fromRGB(16, 18, 24)
		Lighting.FogColor = if nightmareModeActive
			then Color3.fromRGB(34, 16, 20)
			else Color3.fromRGB(18, 20, 26)
		Lighting.FogEnd = 165
		local atmos = Lighting:FindFirstChildOfClass("Atmosphere")
		if atmos then
			atmos.Density = 0.56
			atmos.Color = if nightmareModeActive then Color3.fromRGB(52, 22, 28) else Color3.fromRGB(24, 26, 34)
			atmos.Decay = Color3.fromRGB(14, 16, 22)
		end
		local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
		if cc then
			cc.TintColor = if nightmareModeActive then Color3.fromRGB(255, 208, 208) else Color3.fromRGB(220, 228, 245)
		end
		return
	end

	local baseBrightness = if nightmareModeActive then 0.52 else 0.60
	local baseAmbient = Color3.fromRGB(26, 31, 42)
	local baseOutdoor = if nightmareModeActive then Color3.fromRGB(48, 24, 30) else Color3.fromRGB(32, 38, 50)
	local baseFogColor = if nightmareModeActive then Color3.fromRGB(58, 26, 32) else Color3.fromRGB(36, 42, 54)
	local baseFogEnd = if nightmareModeActive then 205 else 240
	local baseAtmosDensity = if nightmareModeActive then 0.50 else 0.44
	local baseAtmosColor = if nightmareModeActive then Color3.fromRGB(78, 34, 42) else Color3.fromRGB(48, 55, 70)
	local baseAtmosDecay = if nightmareModeActive then Color3.fromRGB(42, 18, 24) else Color3.fromRGB(25, 30, 40)
	local baseTint = if nightmareModeActive then Color3.fromRGB(255, 212, 212) else Color3.fromRGB(230, 238, 255)

	local d = dawnProgress
	Lighting.ClockTime = 0.5 + d * 5.65
	Lighting.Brightness = baseBrightness + d * (1.65 - baseBrightness)
	Lighting.Ambient = baseAmbient:Lerp(Color3.fromRGB(98, 82, 74), d)
	Lighting.OutdoorAmbient = baseOutdoor:Lerp(Color3.fromRGB(152, 118, 96), d)
	Lighting.FogColor = baseFogColor:Lerp(Color3.fromRGB(218, 168, 126), d)
	Lighting.FogEnd = baseFogEnd + d * (360 - baseFogEnd)

	local atmos = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmos then
		atmos.Density = baseAtmosDensity + d * (0.28 - baseAtmosDensity)
		atmos.Color = baseAtmosColor:Lerp(Color3.fromRGB(238, 188, 142), d)
		atmos.Decay = baseAtmosDecay:Lerp(Color3.fromRGB(168, 112, 86), d)
	end
	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if cc then
		cc.TintColor = baseTint:Lerp(Color3.fromRGB(255, 240, 224), d)
	end
	local sunRays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if sunRays then
		sunRays.Enabled = (graphicsQuality >= 3) and (d > 0.05) and (not inDarkTunnelMode)
		sunRays.Intensity = 0.08 + d * 0.22
	end
end

local OPTIONAL_DECOR_EMITTERS: { [string]: boolean } = {
	DieselSmoke = true,
	FrostMistEmitter = true,
	WarmthSparks = true,
	FlareSmoke = true,
	EngineDamageSmoke = true,
}

local function applyGraphicsQualityToParticle(inst: Instance, qualityLevel: number)
	if inst:IsA("ParticleEmitter") and OPTIONAL_DECOR_EMITTERS[inst.Name] then
		-- Điều chỉnh Rate thay vì ghi đè Enabled để không xung đột với trạng thái logic từ Server (như EngineDamageSmoke)
		local origAttr = inst:GetAttribute("ClientOrigRate")
		local origRate = if typeof(origAttr) == "number" then origAttr else inst.Rate
		if origAttr == nil then
			inst:SetAttribute("ClientOrigRate", origRate)
		end
		if qualityLevel <= 1 then
			inst.Rate = 0
		elseif qualityLevel >= 3 then
			inst.Rate = math.max(1, math.floor(origRate * 1.35 + 0.5))
		else
			inst.Rate = origRate
		end
	end
end

local STORM_INTERVAL_MIN = 50
local STORM_INTERVAL_MAX = 80
local STORM_DURATION_SECONDS = 25
local LIGHTNING_FLASH_SECONDS = 0.14

local RAIN_TRANSPARENCY = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.72),
	NumberSequenceKeypoint.new(0.25, 0.52),
	NumberSequenceKeypoint.new(0.85, 0.58),
	NumberSequenceKeypoint.new(1, 1),
})
local SNOW_TRANSPARENCY = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.55),
	NumberSequenceKeypoint.new(0.25, 0.22),
	NumberSequenceKeypoint.new(0.85, 0.35),
	NumberSequenceKeypoint.new(1, 1),
})
local RAIN_COLOR = ColorSequence.new(Color3.fromRGB(175, 200, 230))
local SNOW_COLOR = ColorSequence.new(Color3.fromRGB(235, 246, 255))

local function refreshPrecipitationEmitter()
	if currentGameEnded or lowGraphicsEnabled or inDarkTunnelMode then
		rainEmitter.Enabled = false
		return
	end

	local densityMult = if graphicsQuality >= 3 then 1.35 else 1.0
	if inSnowPassMode then
		rainEmitter.EmissionDirection = Enum.NormalId.Bottom
		rainEmitter.Lifetime = NumberRange.new(1.8, 2.6)
		rainEmitter.Speed = if rainActive then NumberRange.new(18, 26) else NumberRange.new(10, 16)
		rainEmitter.SpreadAngle = Vector2.new(22, 22)
		rainEmitter.Acceleration = if rainActive then Vector3.new(-14, -6, 0) else Vector3.new(-6, -4, 0)
		rainEmitter.Size = NumberSequence.new(0.24, 0.14)
		rainEmitter.Squash = NumberSequence.new(0)
		rainEmitter.Orientation = Enum.ParticleOrientation.FacingCamera
		rainEmitter.Color = SNOW_COLOR
		rainEmitter.Transparency = SNOW_TRANSPARENCY
		rainEmitter.Rate = math.floor((if rainActive then 110 else 45) * densityMult)
		rainEmitter.Enabled = true
	else
		rainEmitter.EmissionDirection = Enum.NormalId.Bottom
		rainEmitter.Lifetime = NumberRange.new(0.65, 0.95)
		rainEmitter.Speed = NumberRange.new(42, 54)
		rainEmitter.SpreadAngle = Vector2.new(4, 4)
		rainEmitter.Acceleration = Vector3.new(-4, -18, 0)
		rainEmitter.Size = NumberSequence.new(0.08)
		rainEmitter.Squash = NumberSequence.new(2.2)
		rainEmitter.Orientation = Enum.ParticleOrientation.VelocityParallel
		rainEmitter.Color = RAIN_COLOR
		rainEmitter.Transparency = RAIN_TRANSPARENCY
		rainEmitter.Rate = math.floor(75 * densityMult)
		rainEmitter.Enabled = rainActive
	end
end

local function triggerLightningFlash(sessionToken: number)
	if
		lowGraphicsEnabled
		or inDarkTunnelMode
		or lightningInProgress
		or not rainActive
		or stormSessionToken ~= sessionToken
	then
		return
	end
	lightningInProgress = true

	Lighting.Brightness = 3.2
	Lighting.OutdoorAmbient = if nightmareModeActive
		then Color3.fromRGB(220, 130, 145)
		else Color3.fromRGB(165, 190, 235)
	Lighting.FogColor = if nightmareModeActive
		then Color3.fromRGB(195, 115, 130)
		else Color3.fromRGB(150, 175, 220)
	lightningOverlay.BackgroundTransparency = 0.74

	task.wait(LIGHTNING_FLASH_SECONDS)

	applyBaseAtmosphereLighting()
	lightningOverlay.BackgroundTransparency = 1
	lightningInProgress = false

	-- Độ trễ ánh sáng -> âm thanh tạo cảm giác tiếng sấm rền từ xa
	task.delay(0.35 + math.random() * 0.4, function()
		if stormSessionToken == sessionToken and not ambientAudioMuted and sfxVolumeScale > 0 then
			thunderSound.PlaybackSpeed = 0.34 + math.random() * 0.1
			thunderSound.Volume = (0.55 + math.random() * 0.15) * sfxVolumeScale
			thunderSound:Play()
		end
	end)
end

local function stopRainstorm()
	stormSessionToken += 1
	rainActive = false
	refreshPrecipitationEmitter()
	lightningOverlay.BackgroundTransparency = 1
end

local function startRainstorm()
	if rainActive then
		return
	end
	stormSessionToken += 1
	local mySession = stormSessionToken
	rainActive = true
	refreshPrecipitationEmitter()

	-- Lên lịch 1-2 đợt chớp sáng trong cơn mưa 25 giây
	local flashCount = math.random(1, 2)
	local flashTimes: { number } = {}
	if flashCount == 1 then
		table.insert(flashTimes, math.random(6, 18))
	else
		table.insert(flashTimes, math.random(5, 10))
		table.insert(flashTimes, math.random(15, 21))
	end

	for _, delaySec in ipairs(flashTimes) do
		task.delay(delaySec, function()
			if rainActive and stormSessionToken == mySession then
				triggerLightningFlash(mySession)
			end
		end)
	end

	task.delay(STORM_DURATION_SECONDS, function()
		if stormSessionToken == mySession then
			stopRainstorm()
		end
	end)
end

local function applyGraphicsQuality(level: number)
	local clamped = math.clamp(math.floor(level), 1, 3)
	graphicsQuality = clamped
	lowGraphicsEnabled = (clamped <= 1)

	Lighting.GlobalShadows = (clamped >= 2)
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloom then
		bloom.Enabled = (clamped >= 2)
		if clamped >= 3 then
			bloom.Intensity = 0.62
			bloom.Size = 28
			bloom.Threshold = 0.92
		else
			bloom.Intensity = 0.35
			bloom.Size = 22
			bloom.Threshold = 1.0
		end
	end
	applyBaseAtmosphereLighting()
	refreshPrecipitationEmitter()

	for _, cone in ipairs(headlightCones) do
		if cone.Parent then
			cone.LocalTransparencyModifier = if lowGraphicsEnabled then 1 else 0
		end
	end
	if lowGraphicsEnabled then
		lightningOverlay.BackgroundTransparency = 1
		for _, entry in ipairs(wiperMotors) do
			if entry.Motor.Parent then
				entry.Motor.C0 = entry.BaseC0
			end
		end
		if steeringMotorEntry and steeringMotorEntry.Motor.Parent then
			steeringMotorEntry.Motor.C0 = steeringMotorEntry.BaseC0
		end
		for _, spray in ipairs(tireSprayEmitters) do
			if spray.Parent then
				spray.Rate = 0
			end
		end
		local cam = Workspace.CurrentCamera
		if cam then
			cam.FieldOfView = 70
		end
	end
	for _, desc in ipairs(Workspace:GetDescendants()) do
		applyGraphicsQualityToParticle(desc, clamped)
	end
end

localPlayer:GetAttributeChangedSignal("GraphicsQuality"):Connect(function()
	local qVal = localPlayer:GetAttribute("GraphicsQuality")
	if typeof(qVal) == "number" then
		applyGraphicsQuality(qVal)
	end
end)

localPlayer:GetAttributeChangedSignal("LowGraphicsMode"):Connect(function()
	local isLow = localPlayer:GetAttribute("LowGraphicsMode") == true
	if isLow and graphicsQuality ~= 1 then
		applyGraphicsQuality(1)
	elseif (not isLow) and graphicsQuality == 1 then
		applyGraphicsQuality(2)
	end
end)

localPlayer:GetAttributeChangedSignal("AmbientAudioMuted"):Connect(function()
	ambientAudioMuted = localPlayer:GetAttribute("AmbientAudioMuted") == true
	syncAmbientBgm()
	if ambientAudioMuted then
		if snowWindSound.IsPlaying then
			snowWindSound:Stop()
			snowWindSound.Volume = 0
		end
		if thunderSound.IsPlaying then
			thunderSound:Stop()
		end
		if tensionSound.IsPlaying then
			tensionSound:Stop()
		end
	end
end)

Workspace.DescendantAdded:Connect(function(desc: Instance)
	if graphicsQuality ~= 2 then
		applyGraphicsQualityToParticle(desc, graphicsQuality)
	end
end)

applyGraphicsQuality(graphicsQuality)

-- Vòng điều phối thời tiết: mỗi 50-80s khi xe lăn bánh (DistanceKm > 2.0) kích hoạt mưa 25s
task.spawn(function()
	local cooldownElapsed = 0
	local nextStormInterval = math.random(STORM_INTERVAL_MIN, STORM_INTERVAL_MAX)

	while true do
		task.wait(0.5)
		if currentGameEnded or currentDistanceKm <= 2.0 then
			if rainActive then
				stopRainstorm()
			end
			if currentDistanceKm <= 2.0 then
				cooldownElapsed = 0
			end
			continue
		end

		if not rainActive and currentBusSpeed > 1 then
			cooldownElapsed += 0.5
			if cooldownElapsed >= nextStormInterval then
				cooldownElapsed = 0
				nextStormInterval = math.random(STORM_INTERVAL_MIN, STORM_INTERVAL_MAX)
				startRainstorm()
			end
		end
	end
end)

-- Vòng kiểm tra khoảng cách Quái Sương Mù 4 Hz cho Âm Thanh Căng Thẳng Động (0 quét quái trong RenderStepped)
task.spawn(function()
	while true do
		task.wait(0.25)
		if currentGameEnded then
			monsterProximityRatio = 0
			continue
		end
		local char = localPlayer.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local monsterFolder = Workspace:FindFirstChild("ActiveFogMonsters")
		if not root or not monsterFolder then
			monsterProximityRatio = 0
			continue
		end
		local closestDist = 42
		for _, mInst in ipairs(monsterFolder:GetChildren()) do
			if mInst:IsA("Model") then
				local mPrimary = mInst.PrimaryPart
				if mPrimary then
					local d = (mPrimary.Position - root.Position).Magnitude
					if d < closestDist then
						closestDist = d
					end
				end
			end
		end
		if closestDist < 38 then
			monsterProximityRatio = math.clamp((38 - closestDist) / 28, 0, 1)
			local pulseInterval = 1.65 - monsterProximityRatio * 0.85
			local now = os.clock()
			if (not ambientAudioMuted) and sfxVolumeScale > 0 and (now - lastTensionPulseClock) >= pulseInterval then
				lastTensionPulseClock = now
				tensionSound.Volume = (0.14 + monsterProximityRatio * 0.24) * sfxVolumeScale
				tensionSound.PlaybackSpeed = 0.68 + monsterProximityRatio * 0.22
				tensionSound:Play()
			end
		else
			monsterProximityRatio = 0
		end
	end
end)

RemotesInit.GetEvent("BusStateUpdate").OnClientEvent:Connect(function(snap: { [string]: unknown })
	currentBusSpeed = tonumber(snap.Speed) or 0
	currentDistanceKm = tonumber(snap.DistanceKm) or 0
	local nextGameEnded = snap.GameEnded == true
	local nextSnowPass = (not nextGameEnded) and (currentDistanceKm >= GameConfig.CURRENT_UPDATE.SnowZoneStartKm)
	local nextDarkTunnel = (not nextGameEnded) and (snap.InDarkTunnel == true)
	local nextNightmare = (not nextGameEnded) and (snap.NightmareMode == true)
	local nextDawn = computeDawnProgress(currentDistanceKm, nextGameEnded)
	local precipChanged = (nextGameEnded ~= currentGameEnded)
		or (nextSnowPass ~= inSnowPassMode)
		or (nextDarkTunnel ~= inDarkTunnelMode)
	local lightingChanged = (nextNightmare ~= nightmareModeActive)
		or (nextDarkTunnel ~= inDarkTunnelMode)
		or (math.abs(nextDawn - dawnProgress) >= 0.02)
	currentGameEnded = nextGameEnded
	inSnowPassMode = nextSnowPass
	inDarkTunnelMode = nextDarkTunnel
	nightmareModeActive = nextNightmare
	dawnProgress = nextDawn
	if precipChanged then
		refreshPrecipitationEmitter()
	end
	if lightingChanged and not lightningInProgress then
		applyBaseAtmosphereLighting()
	end

	local fuel = tonumber(snap.Fuel) or 100
	local battery = tonumber(snap.Battery) or 100
	local armor = tonumber(snap.Armor) or 100
	local minWinArmor = tonumber(snap.MinWindowArmor) or armor
	lowResourceAlert = (fuel <= 18) or (battery <= 15) or (armor <= 20)
	currentIsFrosted = (not currentGameEnded) and (snap.IsFrosted == true)
	currentArmorCracked = (not currentGameEnded) and (minWinArmor < 40)
	if typeof(snap.BusPosition) == "Vector3" then
		latestBusPosition = snap.BusPosition
	end
	local dashLbl = cachedDashLabel
	if dashLbl and dashLbl.Parent then
		dashLbl.Text = string.format("%d KM/H | F:%d%% | B:%d%%", math.floor(currentBusSpeed), math.floor(fuel), math.floor(battery))
		dashLbl.TextColor3 = if lowResourceAlert then Color3.fromRGB(255, 115, 95) else Color3.fromRGB(115, 250, 205)
	end
end)

RemotesInit.GetEvent("ClientFeedbackFX").OnClientEvent:Connect(function(fxType: unknown, rawPower: unknown)
	if typeof(fxType) ~= "string" then
		return
	end
	local power = if typeof(rawPower) == "number" then math.clamp(rawPower, 0.15, 1.5) else 0.5
	local now = os.clock()
	if fxType == "HitMonster" then
		hitMarkerEndClock = now + 0.18
		shakeEndClock = math.max(shakeEndClock, now + 0.14)
		shakeIntensity = math.max(shakeIntensity, 0.22 * power)
	elseif fxType == "BusImpact" then
		local char = localPlayer.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if root and (root.Position - latestBusPosition).Magnitude <= 38 then
			shakeEndClock = math.max(shakeEndClock, now + 0.26)
			shakeIntensity = math.max(shakeIntensity, 0.45 * power)
		end
	elseif fxType == "HornBlast" then
		hornPulseEndClock = now + 0.22
		shakeEndClock = math.max(shakeEndClock, now + 0.18)
		shakeIntensity = math.max(shakeIntensity, 0.24 * power)
	elseif fxType == "LightningHit" then
		hornPulseEndClock = now + 0.26
		shakeEndClock = math.max(shakeEndClock, now + 0.34)
		shakeIntensity = math.max(shakeIntensity, 0.55 * power)
		if not ambientAudioMuted and sfxVolumeScale > 0 then
			thunderSound.PlaybackSpeed = 0.72
			thunderSound.Volume = 0.85 * sfxVolumeScale
			thunderSound:Play()
		end
	end
end)

Workspace.ChildAdded:Connect(function(child: Instance)
	if child.Name == "NightBus" then
		task.defer(refreshCachedBusMotors, true)
	end
end)
refreshCachedBusMotors()

RunService.RenderStepped:Connect(function(dt: number)
	local t = os.clock()
	local isDowned = localPlayer:GetAttribute("IsDowned") == true

	if isDowned then
		dangerBorder.BackgroundTransparency = 0.72 + math.sin(t * 8) * 0.08
	elseif lowResourceAlert then
		dangerBorder.BackgroundTransparency = 0.88 + math.sin(t * 6) * 0.06
	else
		dangerBorder.BackgroundTransparency = 1
	end

	if currentIsFrosted then
		frostOverlay.BackgroundTransparency = 0.86 + math.sin(t * 5) * 0.03
		frostEdgeStroke.Transparency = 0.28 + math.sin(t * 5) * 0.12
	else
		frostOverlay.BackgroundTransparency = 1
		frostEdgeStroke.Transparency = 1
	end

	if currentArmorCracked then
		crackedOverlay.BackgroundTransparency = 0.94
		crackedEdgeStroke.Transparency = 0.55 + math.sin(t * 4) * 0.15
	else
		crackedOverlay.BackgroundTransparency = 1
		crackedEdgeStroke.Transparency = 1
	end

	-- Điều chỉnh âm lượng gió Đèo Bão Tuyết mượt mà độc lập FPS (0 Instance.new trong RenderStepped)
	local targetWindVol = if (not currentGameEnded) and (not ambientAudioMuted) and sfxVolumeScale > 0 and inSnowPassMode
		then (if rainActive then 0.22 else 0.10) * sfxVolumeScale
		else 0
	if targetWindVol > 0.01 then
		if not snowWindSound.IsPlaying then
			snowWindSound:Play()
		end
		snowWindSound.Volume += (targetWindVol - snowWindSound.Volume) * math.min(1, dt * 5)
	elseif snowWindSound.IsPlaying then
		snowWindSound.Volume += (0 - snowWindSound.Volume) * math.min(1, dt * 7)
		if snowWindSound.Volume < 0.005 then
			snowWindSound:Stop()
			snowWindSound.Volume = 0
		end
	end

	-- Xoay 4 bánh xe, vô-lăng, cần gạt mưa & bụi bánh sau 60 FPS phía Client (0 băng thông mạng, tắt ở Mức 1)
	if not lowGraphicsEnabled then
		if (not cachedBusModel or not cachedBusModel.Parent or #wheelMotors == 0) and (t - lastMotorScanClock) >= 1.0 then
			lastMotorScanClock = t
			refreshCachedBusMotors(true)
		end
		local ch = cachedChassisPart
		if ch and ch.Parent and #wheelMotors > 0 then
			local forwardSpeed = ch.AssemblyLinearVelocity:Dot(ch.CFrame.LookVector)
			if math.abs(forwardSpeed) > 0.35 then
				wheelSpinAngle = (wheelSpinAngle - (forwardSpeed / 1.65) * dt) % (math.pi * 2)
				local spinRot = CFrame.Angles(wheelSpinAngle, 0, 0)
				for _, entry in ipairs(wheelMotors) do
					if entry.Motor.Parent then
						entry.Motor.C0 = entry.BaseC0 * spinRot
					end
				end
			end
		end
		if steeringMotorEntry and steeringMotorEntry.Motor.Parent then
			local seatRef = cachedDriverSeat
			local rawSteer = if seatRef and seatRef.Parent then seatRef.SteerFloat else 0
			smoothedClientSteer += (rawSteer - smoothedClientSteer) * math.min(1, dt * 12)
			steeringMotorEntry.Motor.C0 = steeringMotorEntry.BaseC0 * CFrame.Angles(-smoothedClientSteer * math.rad(55), 0, 0)
		end
		if #wiperMotors > 0 then
			local shouldSweep = (not currentGameEnded) and (not inDarkTunnelMode) and (rainActive or inSnowPassMode)
			-- Quét nhanh hơn khi bão lớn (6.0 rad/s) và êm hơn khi tuyết nhẹ (4.0 rad/s)
			local sweepSpeed = if rainActive then 6.0 else 4.0
			local sweepAngle = if shouldSweep then (0.5 + 0.5 * math.sin(t * sweepSpeed)) * math.rad(68) else 0
			local sweepRot = CFrame.Angles(0, 0, sweepAngle)
			for _, entry in ipairs(wiperMotors) do
				if entry.Motor.Parent then
					entry.Motor.C0 = entry.BaseC0 * sweepRot
				end
			end
		end
		if #tireSprayEmitters > 0 then
			local wetRoad = (not currentGameEnded) and (not inDarkTunnelMode) and (rainActive or inSnowPassMode)
			local speedRatio = math.clamp(currentBusSpeed / GameConfig.BUS.MaxSpeed, 0, 1)
			local sprayRate = if wetRoad and currentBusSpeed > 16
				then math.floor((if graphicsQuality >= 3 then 18 else 10) * speedRatio)
				else 0
			for _, spray in ipairs(tireSprayEmitters) do
				if spray.Parent then
					spray.Rate = sprayRate
				end
			end
		end
	end

	if rainEmitter.Enabled then
		local cam = Workspace.CurrentCamera
		if cam then
			local camCF = cam.CFrame
			local lookFlat = Vector3.new(camCF.LookVector.X, 0, camCF.LookVector.Z)
			local forwardOffset = if lookFlat.Magnitude > 0.01 then lookFlat.Unit * 10 else Vector3.zero
			rainPart.CFrame = CFrame.new(camCF.Position + forwardOffset + Vector3.new(0, 24, 0))
		end
	end

	if t < hitMarkerEndClock then
		local remain = (hitMarkerEndClock - t) / 0.18
		hitMarkerLabel.TextTransparency = 1 - math.clamp(remain, 0, 1)
	else
		hitMarkerLabel.TextTransparency = 1
	end

	if t < hornPulseEndClock then
		local remain = (hornPulseEndClock - t) / 0.22
		hornPulseOverlay.BackgroundTransparency = 1 - math.clamp(remain, 0, 1) * 0.16
	else
		hornPulseOverlay.BackgroundTransparency = 1
	end

	local shakeVec = Vector3.zero
	if (not reduceMotionEnabled) and t < shakeEndClock then
		local decay = math.clamp((shakeEndClock - t) / 0.25, 0, 1)
		local amp = shakeIntensity * decay
		shakeVec = Vector3.new(math.sin(t * 78) * amp, math.cos(t * 92) * amp, 0)
	elseif t >= shakeEndClock then
		shakeIntensity = 0
	end

	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local cam = Workspace.CurrentCamera
	if hum then
		if reduceMotionEnabled then
			hum.CameraOffset = Vector3.zero
		elseif (not lowGraphicsEnabled) and hum.Sit and currentBusSpeed > 12 then
			local vibeMult = if graphicsQuality >= 3 then 1.25 else 1.0
			local intensity = math.clamp(currentBusSpeed / 65, 0.2, 1) * 0.045 * vibeMult
			hum.CameraOffset = Vector3.new(math.sin(t * 27) * intensity, math.cos(t * 34) * intensity, 0) + shakeVec
		elseif shakeVec.Magnitude > 0.001 then
			hum.CameraOffset = shakeVec
		else
			hum.CameraOffset = hum.CameraOffset:Lerp(Vector3.zero, 0.2)
		end
	end
	if cam then
		local targetFov = 70
		if (not reduceMotionEnabled) and (not lowGraphicsEnabled) and (not currentGameEnded) and hum and hum.Sit then
			local speedRatio = math.clamp(currentBusSpeed / GameConfig.BUS.MaxSpeed, 0, 1)
			local maxBoost = if graphicsQuality >= 3 then 10 else 6
			local impactDip = if t < shakeEndClock then (-2.2 * shakeIntensity) else 0
			targetFov = math.clamp(70 + speedRatio * maxBoost + impactDip, 64, 84)
		end
		cam.FieldOfView += (targetFov - cam.FieldOfView) * math.min(1, dt * 6)
	end
end)
