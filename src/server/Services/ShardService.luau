--!strict

-- 서버의 조각 장부를 갖는다. 월드에 조각 파트를 놓고 재생성하는 일은 Sprint 4에서 여기에 더한다.
-- Studio에서만 ServerStorage.ShardDebug(BindableFunction)로 장부에 조각을 넣어 시험할 수 있다 (docs/guides/setup.md).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local ShardLedger = require(ServerScriptService.Server.Services.ShardLedger)

local DEBUG_FUNCTION_NAME = "ShardDebug"

local ShardService = {}

local ledger: ShardLedger.Ledger
local nextId = 0

-- 새 조각 Id (서버 안에서 유일)
function ShardService.newId(): string
	nextId += 1
	return `shard-{nextId}`
end

function ShardService.ledger(): ShardLedger.Ledger
	return ledger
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
			return ShardLedger.count(ledger)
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
		local amount = if type(count) == "number" then math.clamp(math.floor(count), 1, 60) else 5
		for index = 1, amount do
			local angle = index * 2 * math.pi / amount
			local shard = {
				Id = ShardService.newId(),
				Position = {
					X = origin.X + math.cos(angle) * 3,
					Y = origin.Y,
					Z = origin.Z + math.sin(angle) * 3,
				},
				Zone = if type(zone) == "string" then zone else Balance.StartZone,
			}
			if ShardLedger.add(ledger, shard) then
				table.insert(added, shard.Id)
			end
		end
		return added
	end
	debugFunction.Parent = ServerStorage
end

function ShardService.Init()
	ledger = ShardLedger.new(Balance)
end

function ShardService.Start()
	if RunService:IsStudio() then
		createStudioDebug()
	end
end

return ShardService
