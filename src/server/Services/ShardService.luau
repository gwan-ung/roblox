--!strict

-- 서버의 조각 장부와 월드 조각 파트 (.claude/harness/plan.md Sprint 3 D-S3-3, Sprint 4 D-S4-4).
-- 0.5초마다 ShardSpawner가 정한 조각을 장부에 넣고, 장부와 Workspace.Shards의 파트를 맞춘다.
-- 장부가 진실의 원천이다. 파트는 표시용이라 클라이언트가 지우거나 옮겨도 판정은 바뀌지 않는다.
-- Studio에서만 ServerStorage.ShardDebug(BindableFunction)로 장부에 조각을 넣어 시험할 수 있다 (docs/guides/setup.md).
-- 유성 조각(Sprint 7): ShowerService가 setMeteorsActive로 켜고 끈다. 꺼지면 다음 틱에 장부와 월드에서 모두 지운다.
-- 금색, 1.5배 크기로 만들고 위에서 떨어지는 트윈을 건다. 판정은 장부 위치(트윈의 끝 위치)로만 한다.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local InstanceNames = require(ReplicatedStorage.Shared.Config.InstanceNames)
local ShardLedger = require(ServerScriptService.Server.Services.ShardLedger)
local ShardSpawner = require(ServerScriptService.Server.Services.ShardSpawner)
local ShowerNames = require(ReplicatedStorage.Shared.Config.ShowerNames)
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)

local DEBUG_FUNCTION_NAME = "ShardDebug"
local FOLDER_NAME = InstanceNames.ShardFolder
local TICK_SECONDS = 0.5
local SHARD_SIZE = 1.2
local METEOR = ShowerNames.MeteorKind -- ShardLedger.Kind.Meteor와 같다 (ShowerNames.spec)
local METEOR_COLOR = Color3.fromRGB(
	WorldLayout.MeteorShard.Glow.R,
	WorldLayout.MeteorShard.Glow.G,
	WorldLayout.MeteorShard.Glow.B
)
local METEOR_SIZE_SCALE = 1.5
local METEOR_FALL_STUDS = 8
local METEOR_FALL_SECONDS = 0.5

local ShardService = {}

local ledger: ShardLedger.Ledger
local spawner: ShardSpawner.Spawner
local folder: Folder? = nil
local parts: { [string]: BasePart } = {}
local random = Random.new()
local nextDebugId = 0
local meteorsActive = false
local tickHooks: { () -> () } = {}

function ShardService.ledger(): ShardLedger.Ledger
	return ledger
end

local function zoneColor(zone: string): Color3
	local info = (WorldLayout.Zones :: any)[zone]
	local value = info and info.ShardGlow or { R = 255, G = 255, B = 255 }
	return Color3.fromRGB(value.R, value.G, value.B)
end

local function makePart(shard: ShardLedger.Shard): BasePart
	local isMeteor = shard.Kind == METEOR
	local size = if isMeteor then SHARD_SIZE * METEOR_SIZE_SCALE else SHARD_SIZE
	local target = Vector3.new(shard.Position.X, shard.Position.Y, shard.Position.Z)
	local part = Instance.new("Part")
	part.Name = shard.Id
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(size, size, size)
	part.Position = if isMeteor then target + Vector3.new(0, METEOR_FALL_STUDS, 0) else target
	part.Material = Enum.Material.Neon
	part.Color = if isMeteor then METEOR_COLOR else zoneColor(shard.Zone)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = part.Color
	light.Range = 8
	light.Brightness = 1.5
	light.Parent = part
	-- 클라이언트 별 외형이 색과 효과를 고를 속성 (Sprint 8 D-S8-5). 판정에는 쓰지 않는다.
	part:SetAttribute(InstanceNames.ShardAttribute.Zone, shard.Zone)
	part:SetAttribute(InstanceNames.ShardAttribute.Kind, shard.Kind or ShardLedger.Kind.Normal)
	part.Parent = folder
	if isMeteor then
		TweenService:Create(
			part,
			TweenInfo.new(METEOR_FALL_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Position = target }
		):Play()
	end
	return part
end

local function ensureFolder()
	if folder ~= nil and folder.Parent == Workspace then
		return
	end
	local existing = Workspace:FindFirstChild(FOLDER_NAME)
	if existing then
		existing:Destroy() -- 장부와 맞지 않는 이전 파트를 남기지 않는다
	end
	local created = Instance.new("Folder")
	created.Name = FOLDER_NAME
	created.Parent = Workspace
	folder = created
	table.clear(parts) -- 이전 폴더와 함께 사라진 파트는 다시 만든다
end

-- 장부와 파트를 맞춘다: 장부에 없는 파트는 지우고, 파트가 없는 조각은 만든다. 수거 직후 ActionService도 부른다.
function ShardService.syncParts()
	ensureFolder()
	for id, part in parts do
		if ShardLedger.get(ledger, id) == nil then
			part:Destroy()
			parts[id] = nil
		end
	end
	for _, shard in ShardLedger.list(ledger) do
		local existing: BasePart? = parts[shard.Id]
		if existing and existing.Parent ~= folder then
			existing:Destroy() -- 다른 곳으로 옮겨진 옛 파트를 남기지 않는다
			existing = nil
		end
		if not existing then
			parts[shard.Id] = makePart(shard)
		end
	end
end

-- 유성우 중인지 (ShowerService가 정한다)
function ShardService.setMeteorsActive(active: boolean)
	meteorsActive = active
end

-- 조각 틱마다 먼저 부를 함수를 등록한다 (새 루프를 만들지 않으려고, Sprint 7)
function ShardService.onTick(hook: () -> ())
	table.insert(tickHooks, hook)
end

local function nextNumber(): number
	return random:NextNumber()
end

local function tick()
	for _, hook in tickHooks do
		hook()
	end
	local now = os.clock()
	local counts: { [string]: number } = {}
	local meteorCounts: { [string]: number } = {}
	for zone in Balance.Zones :: { [string]: any } do
		counts[zone] = ShardLedger.count(ledger, zone)
		meteorCounts[zone] = ShardLedger.count(ledger, zone, METEOR)
	end
	for _, shard in ShardSpawner.plan(spawner, counts, now, nextNumber) do
		ShardLedger.add(ledger, shard)
	end
	if not meteorsActive then
		ShardLedger.removeKind(ledger, METEOR)
	end
	for _, shard in
		ShardSpawner.planMeteors(
			spawner,
			Balance.Shower,
			meteorsActive,
			meteorCounts,
			ShardLedger.count(ledger),
			now,
			nextNumber
		)
	do
		ShardLedger.add(ledger, shard)
	end
	ShardService.syncParts()
end

local function createStudioDebug()
	local debugFunction = Instance.new("BindableFunction")
	debugFunction.Name = DEBUG_FUNCTION_NAME
	debugFunction.OnInvoke = function(
		action: unknown,
		player: unknown,
		count: unknown,
		zone: unknown
	): any
		if action == "count" then
			return ShardLedger.count(ledger), ShardLedger.count(ledger, Balance.StartZone, METEOR)
		end
		if
			action ~= "spawnNear"
			or typeof(player) ~= "Instance"
			or not (player :: Instance):IsA("Player")
		then
			return 'usage: Invoke("spawnNear", player, count, zone?) | Invoke("count")'
		end
		local character = (player :: Player).Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root == nil or not root:IsA("BasePart") then
			return "no character"
		end
		local origin = root.Position
		local added = {}
		-- NaN·inf·문자열이면 기본값 5 (math.clamp는 NaN을 걸러 내지 못한다)
		local finite = type(count) == "number" and count == count and math.abs(count) ~= math.huge
		local amount = if finite then math.clamp(math.floor(count :: number), 1, 30) else 5
		local targetZone = if type(zone) == "string" then zone else Balance.StartZone
		-- 장부는 평소 상한까지 차 있다. 같은 구역의 스폰 조각(디버그 조각 제외)을 비워 자리를 만든다.
		local evictable = {}
		for _, existing in ShardLedger.list(ledger) do
			if
				existing.Zone == targetZone
				and existing.Kind ~= METEOR
				and string.sub(existing.Id, 1, 6) ~= "debug-"
			then
				table.insert(evictable, existing.Id)
			end
		end
		for index = 1, amount do
			local angle = index * 2 * math.pi / amount
			nextDebugId += 1
			local shard = {
				Id = `debug-{nextDebugId}`,
				Position = {
					X = origin.X + math.cos(angle) * 3,
					Y = origin.Y,
					Z = origin.Z + math.sin(angle) * 3,
				},
				Zone = targetZone,
			}
			local zoneRule = (Balance.Zones :: any)[targetZone]
			local zoneFull = zoneRule ~= nil
				and ShardLedger.count(ledger, targetZone) >= zoneRule.MaxActive
			local totalFull = ShardLedger.count(ledger) >= Balance.MaxActiveShards
			if (zoneFull or totalFull) and #evictable > 0 then
				ShardLedger.claim(ledger, { table.remove(evictable) :: string })
			end
			if ShardLedger.add(ledger, shard) then
				table.insert(added, shard.Id)
			end
		end
		ShardService.syncParts()
		if #added < amount then
			-- 비울 수 있는 스폰 조각(디버그 조각 제외)이 모자라거나 구역 이름이 잘못되면 요청보다 적게 들어간다
			warn(
				`[ShardService] ShardDebug spawnNear added {#added} of {amount} (zone={targetZone})`
			)
		end
		return added
	end
	debugFunction.Parent = ServerStorage
end

function ShardService.Init()
	ledger = ShardLedger.new(Balance)
	local areas = {}
	for zone, info in WorldLayout.Zones :: { [string]: any } do
		areas[zone] = info.SpawnArea
	end
	spawner = ShardSpawner.new(Balance, areas)
	ensureFolder()
end

function ShardService.Start()
	if RunService:IsStudio() then
		createStudioDebug()
	end
	-- 한 번의 오류로 재생성이 서버 수명 동안 멈추지 않게 한다 (첫 틱 포함)
	local function safeTick()
		local ok, err = pcall(tick :: any)
		if not ok then
			warn(`[ShardService] tick failed: {err}`)
		end
	end
	safeTick()
	task.spawn(function()
		while true do
			task.wait(TICK_SECONDS)
			safeTick()
		end
	end)
end

return ShardService
