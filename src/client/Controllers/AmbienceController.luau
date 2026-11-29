--!strict

-- 구역별 하늘·빛과 유성우 하늘 효과 (.claude/harness/plan.md Sprint 10 D-S10-5~8, spec A3·A4).
-- 이 플레이어 화면의 Lighting만 바꾼다(판정과 무관). 0.25초마다 캐릭터가 있는 곳을 확인하고,
-- 곳이나 유성우 상태가 바뀌면 지금 보이는 값에서 새 값으로 ArtConfig.Transition초에 걸쳐 바꾼다.
-- Sky는 만들지도 바꾸지도 않는다. Atmosphere가 이미 있으면 새로 만들지 않고 그 값을 이 화면에서만 바꾼다.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArtConfig = require(Shared:WaitForChild("Config"):WaitForChild("ArtConfig"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local ShowerNames = require(Shared:WaitForChild("Config"):WaitForChild("ShowerNames"))
local WorldLayout = require(Shared:WaitForChild("Config"):WaitForChild("WorldLayout"))

local Ambience = require(script.Parent.Parent.UI.Ambience)
local ShowerModel = require(script.Parent.Parent.UI.ShowerModel)

local CHECK_SECONDS = 0.25
local SKY_HEIGHT = 120
local ATMOSPHERE_NAME = "ArtAtmosphere"
local COLOR_NAME = "ArtColor"

local AmbienceController = {}

local place: string? = nil
local showerActive = false
local shown: Ambience.Mood = (ArtConfig.Moods :: any)[ArtConfig.DefaultPlace]
local from: Ambience.Mood = shown
local target: Ambience.Mood = shown
local changedAt = 0
local settled = false
local atmosphere: Atmosphere? = nil
local correction: ColorCorrectionEffect? = nil
local streaks: ParticleEmitter? = nil
local skyAnchor: BasePart? = nil

local function color3(c: Ambience.Color): Color3
	return Color3.fromRGB(math.round(c.R), math.round(c.G), math.round(c.B))
end

local function apply(mood: Ambience.Mood)
	Lighting.Ambient = color3(mood.Ambient)
	Lighting.OutdoorAmbient = color3(mood.OutdoorAmbient)
	Lighting.FogColor = color3(mood.FogColor)
	if atmosphere then
		atmosphere.Color = color3(mood.AtmosphereColor)
		atmosphere.Decay = color3(mood.AtmosphereDecay)
		atmosphere.Density = mood.Density
		atmosphere.Haze = mood.Haze
	end
	if correction then
		correction.TintColor = color3(mood.Tint)
		correction.Saturation = mood.Saturation
	end
end

-- 곳이나 유성우 상태가 바뀌었다: 지금 보이는 값에서 새 목표로 전환을 시작한다
local function retarget()
	local base = (ArtConfig.Moods :: any)[place or ArtConfig.DefaultPlace]
	from = shown
	target = Ambience.withMeteor(base, ArtConfig.Meteor, showerActive)
	changedAt = os.clock()
	settled = false
end

local function step()
	if settled then
		return
	end
	local t = Ambience.alpha(os.clock() - changedAt, ArtConfig.Transition)
	shown = Ambience.blend(from, target, t)
	apply(shown)
	settled = t >= 1
end

local function rootPosition(): Vector3?
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

local function checkPlace()
	local position = rootPosition()
	local at = if position then { X = position.X, Y = position.Y, Z = position.Z } else nil
	local now = Ambience.place(WorldLayout, at, place, ArtConfig.DefaultPlace)
	if now ~= place then
		place = now
		retarget()
	end
	if skyAnchor and position then
		skyAnchor.CFrame = CFrame.new(position + Vector3.new(0, SKY_HEIGHT, 0))
			* CFrame.Angles(math.rad(25), 0, math.rad(20))
	end
end

-- 유성우 빛줄기: 캐릭터 위 하늘의 보이지 않는 판에서 비스듬히 떨어지는 긴 빛 입자
local function makeStreaks()
	local anchor = Instance.new("Part")
	anchor.Name = "MeteorSky"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(240, 1, 240)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
	-- 값은 Studio에서 맞췄다: 120 studs 위라 입자가 작으면 보이지 않는다 (Sprint 10 작업 10)
	emitter.Rate = 10
	emitter.Lifetime = NumberRange.new(1.5, 2.2)
	emitter.Speed = NumberRange.new(50, 65)
	emitter.SpreadAngle = Vector2.new(8, 8)
	emitter.Size =
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 2) })
	emitter.Squash = NumberSequence.new(2) -- 속도 방향으로 길게 늘인다
	emitter.Color = ColorSequence.new(Color3.fromRGB(255, 245, 210), Color3.fromRGB(255, 170, 70))
	emitter.LightEmission = 1
	emitter.Transparency =
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	emitter.Parent = anchor
	anchor.Parent = Workspace.CurrentCamera
	skyAnchor = anchor
	streaks = emitter
end

-- 플레이스에 이미 Atmosphere가 있으면 새로 만들지 않고 그것의 값을 이 화면에서만 바꾼다(이름도 바꾸지 않는다).
-- 클라이언트 실행 중 변경이라 플레이스 파일에는 저장되지 않는다 (계약 변경 이력 2026-11-29, 사용자 승인).
local function prepareLighting()
	local existing = Lighting:FindFirstChildOfClass("Atmosphere")
	if existing then
		atmosphere = existing
	else
		local created = Instance.new("Atmosphere")
		created.Name = ATMOSPHERE_NAME
		created.Parent = Lighting
		atmosphere = created
	end
	local found = Lighting:FindFirstChild(COLOR_NAME)
	local effect = if found and found:IsA("ColorCorrectionEffect")
		then found
		else Instance.new("ColorCorrectionEffect")
	effect.Name = COLOR_NAME
	effect.Parent = Lighting
	correction = effect
end

local function onShowerState(phase: unknown)
	local active = ShowerModel.phase(phase) == ShowerNames.Phase.Shower
	if streaks then
		streaks.Enabled = active
	end
	if active ~= showerActive then
		showerActive = active
		retarget()
	end
end

function AmbienceController.Init()
	-- RequestSync 응답보다 먼저 받도록 Init에서 연결한다
	Remotes.event(Remotes.Names.ShowerState).OnClientEvent:Connect(onShowerState)
end

function AmbienceController.Start()
	-- 플레이스의 Atmosphere가 늦게 복제되면 둘이 생기므로 처음 복제를 기다린 뒤 고른다 (변경 검증 #1)
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	prepareLighting()
	makeStreaks()
	checkPlace()
	RunService.Heartbeat:Connect(step)
	task.spawn(function()
		while true do
			task.wait(CHECK_SECONDS)
			checkPlace()
		end
	end)
end

return AmbienceController
