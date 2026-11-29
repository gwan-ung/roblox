--!strict

-- 서버 시작 때 WorldLayout으로 회색 상자 맵(Workspace.World)을 만들고 밤 조명을 설정한다 (.claude/harness/plan.md Sprint 4).
-- 장벽은 구역마다 충돌 그룹(Barrier_<구역>)으로 막는다. 캐릭터는 진행 단계 그룹(Progress_<n>) 하나에 들어가고,
-- 진행 단계 n은 해금 순서 n까지의 장벽만 지나간다 (Sprint 8 D-S8-2, 진행 단계는 Economy.progress).
-- 해금 상태는 ProfileService 데이터가 기준이다. 접속, 캐릭터 생성, 해금 직후, 그리고 1초마다 다시 맞춘다.

local Lighting = game:GetService("Lighting")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local BonusNames = require(ReplicatedStorage.Shared.Config.BonusNames)
local Economy = require(ReplicatedStorage.Shared.Util.Economy)
local InstanceNames = require(ReplicatedStorage.Shared.Config.InstanceNames)
local MapPlan = require(ServerScriptService.Server.Services.MapPlan)
local ProfileService = require(ServerScriptService.Server.Services.ProfileService)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local UiText = require(ReplicatedStorage.Shared.Config.UiText)
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)

local FOLDER_NAME = InstanceNames.WorldFolder
local DEFAULT_GROUP = "Default"
local REFRESH_SECONDS = 1

local MapService = {}

local zoneOrder: { string } = {} -- 해금 순서대로 구역 이름
local playerGroup: { [Player]: string } = {}

local function color(value: MapPlan.Color): Color3
	return Color3.fromRGB(value.R, value.G, value.B)
end

local function register(name: string)
	if not PhysicsService:IsCollisionGroupRegistered(name) then
		PhysicsService:RegisterCollisionGroup(name)
	end
end

-- 장벽 그룹(순서 2부터)과 진행 단계 그룹(1..구역 수)을 등록하고, 단계마다 통과할 장벽만 충돌을 끈다
local function registerCollisionGroups()
	for index = 2, #zoneOrder do
		register(MapPlan.barrierGroup(zoneOrder[index]))
	end
	for level = 1, #zoneOrder do
		local group = MapPlan.progressGroup(level)
		register(group)
		local passable = {}
		for _, zone in MapPlan.passableZones(zoneOrder, level) do
			passable[zone] = true
		end
		for index = 2, #zoneOrder do
			local zone = zoneOrder[index]
			PhysicsService:CollisionGroupSetCollidable(
				MapPlan.barrierGroup(zone),
				group,
				not passable[zone]
			)
		end
	end
end

-- 장벽을 우회하게 만들 수 있는 플레이스 내용을 찾아 경고만 한다. 아무것도 지우지 않는다 (사용자 결정, plan.md 변경 이력).
-- 대상: Studio 기본 템플릿의 Baseplate, World 밖의 SpawnLocation(시작 위치가 둘이 된다), 채워진 Terrain.
-- 빈 플레이스를 쓰는 것은 docs/guides/setup.md의 전제다.
local function warnBarrierBypassRisks()
	local world = Workspace:FindFirstChild(FOLDER_NAME)
	for _, descendant in Workspace:GetDescendants() do
		local outsideWorld = world == nil or not descendant:IsDescendantOf(world)
		local isBaseplate = descendant.Name == "Baseplate" and descendant:IsA("BasePart")
		if outsideWorld and (isBaseplate or descendant:IsA("SpawnLocation")) then
			warn(
				`[MapService] {descendant.ClassName} "{descendant:GetFullName()}" may let players bypass the zone barrier or spawn outside the beach. Use an empty place (docs/guides/setup.md).`
			)
		end
	end
	local ok, cells = pcall(function()
		return Workspace.Terrain:CountCells()
	end)
	if not ok then
		warn(`[MapService] Terrain check failed: {cells}`)
	elseif cells > 0 then
		warn(
			`[MapService] Terrain has {cells} filled cells and may let players bypass the zone barrier. Use an empty place (docs/guides/setup.md).`
		)
	end
end

-- 관측소 바닥판에는 환전 프롬프트, 장벽에는 해금 프롬프트를 단다 (Sprint 5 D-S5-1).
-- 프롬프트는 입력 장치일 뿐이다. 클라이언트가 PromptTriggered에서 속성 "Remote"(와 "Zone")를 읽어 Remote를 보내고,
-- 판정은 서버가 한다.
-- 장벽 프롬프트는 다리 높이에 오도록 장벽 아래쪽 Attachment에 단다. 해금한 플레이어에게는 클라이언트가 숨긴다.
local function attachPrompt(instance: BasePart, spec: MapPlan.PartSpec)
	if spec.Name == "ObservatoryFloor" then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "ConvertPrompt"
		prompt:SetAttribute("Remote", Remotes.Names.Convert)
		prompt.ActionText = UiText.Prompt.ConvertAction
		prompt.ObjectText = UiText.Prompt.ConvertObject
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 14
		prompt.RequiresLineOfSight = false
		prompt.Parent = instance
	elseif spec.Kind == "Barrier" and spec.Zone then
		local zoneRule = (Balance.Zones :: any)[spec.Zone]
		local anchor = Instance.new("Attachment")
		anchor.Name = "PromptAnchor"
		anchor.Position = Vector3.new(0, -spec.Size.Y / 2 + 3, 0)
		anchor.Parent = instance
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "UnlockPrompt"
		prompt:SetAttribute("Remote", Remotes.Names.UnlockZone)
		local zoneName = (UiText.ZoneNames :: any)[spec.Zone] or spec.Zone
		prompt.ActionText = UiText.Prompt.UnlockAction
		-- 클라이언트가 HudModel 결과(부족한 양 포함)로 바꾸기 전까지 보이는 기본 문구
		prompt.ObjectText = UiText.unlockObject(zoneName, zoneRule and zoneRule.UnlockCost or 0)
		prompt.HoldDuration = 0.5
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("Zone", spec.Zone)
		prompt.Parent = anchor
	elseif spec.Kind == MapPlan.PORTAL_KIND then
		-- 포털 프롬프트는 서버가 Triggered를 받아 BonusService가 판정한다 (Sprint 9 D-S9-3, 클라이언트 Remote 없음)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "PortalPrompt"
		prompt:SetAttribute("Portal", spec.Zone or BonusNames.ReturnPortal)
		prompt.ActionText = if spec.Zone
			then UiText.Prompt.PortalEnter
			else UiText.Prompt.PortalLeave
		prompt.ObjectText = if spec.Zone
			then UiText.Prompt.PortalObject
			else UiText.Prompt.ReturnObject
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = BonusNames.PromptDistance
		prompt.RequiresLineOfSight = false
		prompt.Parent = instance
		-- 반짝이는 꺼 둔다. 클라이언트가 30 studs 안에서만 자기 화면에서 켠다 (B7)
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Name = InstanceNames.PortalSparkles
		sparkles.Enabled = false
		sparkles.Rate = 6
		sparkles.Lifetime = NumberRange.new(0.8, 1.4)
		sparkles.Speed = NumberRange.new(0.5, 1.5)
		sparkles.SpreadAngle = Vector2.new(180, 180)
		sparkles.LightEmission = 1
		sparkles.Size = NumberSequence.new(0.35, 0)
		sparkles.Parent = instance
	end
end

local function buildWorld()
	if Workspace:FindFirstChild(FOLDER_NAME) then
		return -- 이미 있다 (중복 생성하지 않는다)
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for _, spec in MapPlan.build(WorldLayout) do
		local instance: BasePart
		if spec.Kind == "Spawn" then
			local spawn = Instance.new("SpawnLocation")
			spawn.Neutral = true
			spawn.Duration = 0
			instance = spawn
		else
			instance = Instance.new("Part")
		end
		instance.Name = spec.Name
		instance.Anchored = true
		instance.Size = Vector3.new(spec.Size.X, spec.Size.Y, spec.Size.Z)
		instance.Position = Vector3.new(spec.Position.X, spec.Position.Y, spec.Position.Z)
		instance.Color = color(spec.Color)
		instance.Material = (Enum.Material :: any)[spec.Material]
		instance.Transparency = spec.Transparency
		instance.CanCollide = spec.CanCollide
		if spec.Shape then
			(instance :: Part).Shape = (Enum.PartType :: any)[spec.Shape]
		end
		instance.TopSurface = Enum.SurfaceType.Smooth
		instance.BottomSurface = Enum.SurfaceType.Smooth
		if spec.CollisionGroup then
			instance.CollisionGroup = spec.CollisionGroup
		end
		instance.Parent = folder
		attachPrompt(instance, spec)
	end
	folder.Parent = Workspace
end

local function setNightLighting()
	Lighting.ClockTime = 0
	Lighting.Brightness = 1
	Lighting.Ambient = Color3.fromRGB(40, 45, 80)
	Lighting.OutdoorAmbient = Color3.fromRGB(55, 60, 105)
end

-- 서버 데이터 기준 진행 단계 그룹. 로드 전에는 기본 그룹(모든 장벽과 충돌)이다.
local function groupFor(player: Player): string
	local data = ProfileService.getData(player)
	if data == nil then
		return DEFAULT_GROUP
	end
	return MapPlan.progressGroup(Economy.progress(Balance, data.UnlockedZones))
end

local function applyGroup(character: Model, group: string)
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") and descendant.CollisionGroup ~= group then
			descendant.CollisionGroup = group
		end
	end
end

-- 플레이어 캐릭터의 충돌 그룹을 해금 상태에 맞춘다. 해금 직후 ActionService가 부른다.
function MapService.refreshPlayer(player: Player)
	local group = groupFor(player)
	playerGroup[player] = group
	local character = player.Character
	if character then
		applyGroup(character, group)
	end
end

local function onCharacterAdded(player: Player, character: Model)
	MapService.refreshPlayer(player)
	character.DescendantAdded:Connect(function(descendant: Instance)
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = playerGroup[player] or DEFAULT_GROUP
		end
	end)
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character: Model)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		onCharacterAdded(player, player.Character)
	end
end

function MapService.Init()
	zoneOrder = Economy.zoneOrder(Balance)
	registerCollisionGroups()
	buildWorld()
	warnBarrierBypassRisks()
	setNightLighting()
end

function MapService.Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player: Player)
		playerGroup[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	-- 데이터 로드가 캐릭터 생성보다 늦을 수 있으므로 주기적으로 다시 맞춘다
	task.spawn(function()
		while true do
			task.wait(REFRESH_SECONDS)
			for _, player in Players:GetPlayers() do
				-- 한 플레이어에서 오류가 나도 루프와 다른 플레이어는 계속 돈다
				local ok, err = pcall(MapService.refreshPlayer :: any, player)
				if not ok then
					warn(`[MapService] refresh failed userId={player.UserId}: {err}`)
				end
			end
		end
	end)
end

return MapService
