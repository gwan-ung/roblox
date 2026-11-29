--!strict

-- 서버 -> 클라이언트 상태 동기화 (.claude/harness/plan.md Sprint 5 D-S5-2, D-S5-3).
-- ProfileService가 데이터 변경을 알리면, 그 플레이어에게만 StateChanged로 표시용 스냅샷을 보낸다.
-- 같은 프레임의 여러 변경은 task.defer로 한 번에 묶는다. 클라이언트는 준비되면 RequestSync로 다시 받을 수 있다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ProfileService = require(ServerScriptService.Server.Services.ProfileService)
local RateLimit = require(ReplicatedStorage.Shared.Util.RateLimit)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local ShowerService = require(ServerScriptService.Server.Services.ShowerService)

local Names = Remotes.Names

local SyncService = {}

local limiter: RateLimit.Limiter
local scheduled: { [Player]: boolean } = {}

-- 클라이언트에 보낼 값만 담은 새 표 (서버 내부 필드는 보내지 않는다)
local function snapshot(data: any): { [string]: any }
	return {
		Stardust = data.Stardust,
		Upgrades = table.clone(data.Upgrades),
		UnlockedZones = table.clone(data.UnlockedZones),
		Bag = table.clone(data.Bag),
	}
end

local function sendNow(player: Player)
	scheduled[player] = nil
	if player.Parent == nil then
		return
	end
	local data = ProfileService.getData(player)
	if data == nil then
		return -- 로드 전이거나 떠났다. 로드가 끝나면 다시 알림이 온다
	end
	Remotes.event(Names.StateChanged):FireClient(player, snapshot(data))
end

-- 이 프레임이 끝날 때 한 번 보낸다
function SyncService.schedule(player: Player)
	if scheduled[player] then
		return
	end
	scheduled[player] = true
	task.defer(sendNow, player)
end

function SyncService.Init()
	limiter = RateLimit.new({ [Names.RequestSync] = 2 })
end

function SyncService.Start()
	ProfileService.onChanged(function(player: Player)
		SyncService.schedule(player)
	end)
	Remotes.event(Names.RequestSync).OnServerEvent:Connect(function(player: Player)
		local allowed, firstExceed = RateLimit.allow(limiter, player, Names.RequestSync, os.clock())
		if not allowed then
			if firstExceed then
				warn(
					`[SyncService] rate limit exceeded userId={player.UserId} remote={Names.RequestSync}`
				)
			end
			return
		end
		SyncService.schedule(player)
		ShowerService.sendTo(player) -- 접속 직후·다시 요청할 때 유성우 타이머도 맞춘다 (Sprint 7 D-S7-2)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		scheduled[player] = nil
		RateLimit.forget(limiter, player)
	end)
	-- 서버 → 클라이언트 전용 Remote에 클라이언트가 보낸 것은 받아서 버린다(처리하지 않고, 쌓이지도 않게) (Sprint 11, #17)
	for _, name in Remotes.ClientBound do
		Remotes.event(name).OnServerEvent:Connect(function() end)
	end
end

return SyncService
