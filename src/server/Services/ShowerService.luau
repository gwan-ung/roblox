--!strict

-- 유성우 진행 (.claude/harness/plan.md Sprint 7 D-S7-2, D-S7-3).
-- 서버 시작부터 지난 시간으로 MeteorSchedule이 상태를 정하고, ShardService 틱마다 유성 조각 스폰을 켜고 끈다.
-- 상태가 바뀌면 모두에게, RequestSync 때는 그 플레이어에게 ShowerState(phase, endsAt)를 보낸다.
-- endsAt은 Workspace:GetServerTimeNow() 기준이라 클라이언트가 스스로 남은 시간을 센다. 클라이언트 입력은 받지 않는다.
-- Studio에서만 ServerStorage.ShowerDebug(BindableFunction)로 일정을 건너뛸 수 있다 (docs/guides/setup.md).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local MeteorSchedule = require(ServerScriptService.Server.Services.MeteorSchedule)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local ShardService = require(ServerScriptService.Server.Services.ShardService)
local ShowerNames = require(ReplicatedStorage.Shared.Config.ShowerNames)

local DEBUG_FUNCTION_NAME = "ShowerDebug"
local Phase = ShowerNames.Phase -- 클라이언트에 보내는 값 (MeteorSchedule.Phase와 같다: ShowerNames.spec)

local ShowerService = {}

local startedAt = 0
local offset = 0 -- Studio 디버그로 건너뛴 초
local lastPhase: string? = nil

local function current(): MeteorSchedule.State
	return MeteorSchedule.at(Balance.Shower, os.clock() - startedAt + offset)
end

local function endsAt(state: MeteorSchedule.State): number
	return Workspace:GetServerTimeNow() + state.Remaining
end

-- 그 플레이어에게 지금 상태를 보낸다 (접속 직후 RequestSync 때 SyncService가 부른다)
function ShowerService.sendTo(player: Player)
	if player.Parent == nil then
		return
	end
	local state = current()
	Remotes.event(Remotes.Names.ShowerState):FireClient(player, state.Phase, endsAt(state))
end

-- ShardService 틱마다: 유성 조각 스폰을 켜고 끄고, 상태가 바뀌었으면 모두에게 알린다
local function update()
	local state = current()
	ShardService.setMeteorsActive(state.Phase == Phase.Shower)
	if state.Phase ~= lastPhase then
		lastPhase = state.Phase
		Remotes.event(Remotes.Names.ShowerState):FireAllClients(state.Phase, endsAt(state))
	end
end

local PHASE_BY_NAME = { idle = Phase.Idle, warning = Phase.Warning, shower = Phase.Shower }

local function createStudioDebug()
	local debugFunction = Instance.new("BindableFunction")
	debugFunction.Name = DEBUG_FUNCTION_NAME
	debugFunction.OnInvoke = function(action: unknown, target: unknown): any
		if action == "skipTo" and type(target) == "string" and PHASE_BY_NAME[target] then
			local elapsed = os.clock() - startedAt + offset
			offset += MeteorSchedule.startOf(Balance.Shower, elapsed, PHASE_BY_NAME[target]) - elapsed
			update() -- 유성 조각은 다음 조각 틱(0.5초 안)에 생기거나 사라진다
		elseif action ~= "state" then
			return 'usage: Invoke("skipTo", "idle" | "warning" | "shower") | Invoke("state")'
		end
		local state = current()
		return { Phase = state.Phase, Remaining = state.Remaining }
	end
	debugFunction.Parent = ServerStorage
end

function ShowerService.Init()
	startedAt = os.clock()
end

function ShowerService.Start()
	ShardService.onTick(update)
	if RunService:IsStudio() then
		createStudioDebug()
	end
end

return ShowerService
