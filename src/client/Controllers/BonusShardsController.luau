--!strict

-- 보너스 섬의 별 (.claude/harness/plan.md Sprint 9 D-S9-6). 이 플레이어 화면에만 있는 로컬 파트다.
-- 서버가 BonusState로 보낸 목록에 맞춰 Workspace.Shards 폴더(이 화면 쪽)에 파트를 만들고 지운다.
-- 서버 ShardService는 자기 파트 목록만 다루므로 섞이지 않는다. 별 외형과 잡힘 반짝임은 ShardVisualController가 그린다.
-- 판정은 서버 세션이 한다. 이 파트를 바꿔도 보상은 바뀌지 않는다.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BonusNames = require(Shared:WaitForChild("Config"):WaitForChild("BonusNames"))
local InstanceNames = require(Shared:WaitForChild("Config"):WaitForChild("InstanceNames"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))

local ATTRIBUTE = InstanceNames.ShardAttribute
local PART_SIZE = 1

local BonusShardsController = {}

local parts: { [string]: BasePart } = {}
local lastState: { any }? = nil -- 마지막 Active 상태. 폴더가 다시 생기면 이것으로 다시 만든다 (평가 #7)

local function makePart(id: string, position: Vector3, zone: string): BasePart
	local part = Instance.new("Part")
	part.Name = id
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(PART_SIZE, PART_SIZE, PART_SIZE)
	part.Position = position
	part.Material = Enum.Material.Neon
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part:SetAttribute(ATTRIBUTE.Zone, zone)
	part:SetAttribute(ATTRIBUTE.Kind, ATTRIBUTE.Bonus)
	return part
end

local function clear()
	for id, part in parts do
		part:Destroy()
		parts[id] = nil
	end
end

local function toVector(value: any): Vector3?
	if type(value) ~= "table" then
		return nil
	end
	local x, y, z = value.X, value.Y, value.Z
	if type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" then
		return nil
	end
	return Vector3.new(x, y, z)
end

-- 목록에 없는 파트는 지우고(잡힌 별), 새 별은 만든다
local function onBonusState(
	phase: unknown,
	_endsAt: unknown,
	shards: unknown,
	_earned: unknown,
	zone: unknown
)
	if phase ~= BonusNames.Phase.Active or type(shards) ~= "table" or type(zone) ~= "string" then
		lastState = nil
		clear()
		return
	end
	lastState = { phase, _endsAt, shards, _earned, zone }
	local folder = Workspace:FindFirstChild(InstanceNames.ShardFolder)
	if folder == nil then
		return
	end
	local wanted: { [string]: Vector3 } = {}
	for _, shard in shards :: { any } do
		local position = toVector(type(shard) == "table" and shard.Position)
		if type(shard) == "table" and type(shard.Id) == "string" and position then
			wanted[shard.Id] = position
		end
	end
	for id, part in parts do
		if not wanted[id] or part.Parent ~= folder then
			part:Destroy()
			parts[id] = nil
		end
	end
	for id, position in wanted do
		if not parts[id] then
			local part = makePart(id, position, zone)
			part.Parent = folder
			parts[id] = part
		end
	end
end

function BonusShardsController.Init() end

function BonusShardsController.Start()
	Remotes.event(Remotes.Names.BonusState).OnClientEvent:Connect(onBonusState)
	Workspace.ChildAdded:Connect(function(child: Instance)
		local state = lastState
		if child.Name == InstanceNames.ShardFolder and state then
			onBonusState(table.unpack(state)) -- 서버가 폴더를 다시 만들었다: 별을 다시 만든다
		end
	end)
end

return BonusShardsController
