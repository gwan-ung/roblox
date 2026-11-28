--!strict

-- 서버 시작 때 WorldLayout으로 회색 상자 맵(Workspace.World)을 만들고 밤 조명을 설정한다 (.claude/harness/plan.md Sprint 4).
-- 구름숲 장벽은 충돌 그룹으로 막는다: 해금한 플레이어의 캐릭터만 ZoneUnlocked 그룹에 넣어 장벽을 지나가게 한다.
-- 해금 상태는 ProfileService 데이터가 기준이다. 접속, 캐릭터 생성, 해금 직후, 그리고 1초마다 다시 맞춘다.

local Lighting = game:GetService("Lighting")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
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

local gatedZones: { string } = {} -- 장벽이 있는 구역
local playerGroup: { [Player]: string } = {}

local function color(value: MapPlan.Color): Color3
	return Color3.fromRGB(value.R, value.G, value.B)
end

local function registerCollisionGroups()
	for _, name in { MapPlan.CollisionGroup.Barrier, MapPlan.CollisionGroup.Unlocked } do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	PhysicsService:CollisionGroupSetCollidable(
		MapPlan.CollisionGroup.Barrier,
		MapPlan.CollisionGroup.Unlocked,
		false
	)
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

-- 서버 데이터 기준으로 이 플레이어가 장벽을 지나갈 수 있는지
local function groupFor(player: Player): string
	local data = ProfileService.getData(player)
	if data == nil then
		return DEFAULT_GROUP
	end
	for _, zone in gatedZones do
		if data.UnlockedZones[zone] ~= true then
			return DEFAULT_GROUP
		end
	end
	return MapPlan.CollisionGroup.Unlocked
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
	for zone, info in WorldLayout.Zones :: { [string]: any } do
		if info.Barrier then
			table.insert(gatedZones, zone)
		end
	end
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
