--!strict

-- 게임의 모든 Remote를 정의한다. 이름과 인자는 여기 한곳에서 관리한다 (docs/golden-principles/NETWORKING.md).
-- 서버는 처음 부를 때 ReplicatedStorage.Remotes 폴더와 RemoteEvent를 만들고, 클라이언트는 복제를 기다린다.
-- 처리부(OnServerEvent)는 server/Services에 둔다. RemoteFunction은 쓰지 않는다.
--
--   Swing()              휘두르기. 인자 없음
--   Convert()            관측소에서 가방 환전. 인자 없음
--   BuyUpgrade(axis)     axis: string (업그레이드 축 이름)
--   UnlockZone(zone)     zone: string (구역 이름)
--   RequestSync()        클라이언트 준비 완료. 서버가 현재 스냅샷을 StateChanged로 다시 보낸다. 인자 없음
--
-- 서버 -> 클라이언트 (FireClient로 그 플레이어에게만):
--   StateChanged(snapshot)             { Stardust, Upgrades, UnlockedZones, Bag } 표시용 스냅샷
--   ActionResult(remote, code, gained) 행동 결과 코드. gained는 얻은 조각 수(Swing) 또는 별가루(Convert)
--
-- 서버 -> 클라이언트 (Sprint 7, 상태가 바뀔 때 모두에게 FireAllClients, RequestSync 때 그 플레이어에게):
--   ShowerState(phase, endsAt)          phase: "Idle" | "Warning" | "Shower", endsAt: 그 상태가 끝나는
--                                       Workspace:GetServerTimeNow() 시각. 서버는 처리하지 않는다(받아서 버린다, ClientBound)
--   BonusState(phase, endsAt, shards, earned, zone, reward)  (Sprint 9, 그 플레이어에게만)
--                                       phase: "Active" | "Ended", shards: { { Id, Position } }, earned: 섬에서 번 별가루,
--                                       reward: 들어갈 때 받은 첫 발견 보상(없으면 0 또는 nil). 서버는 처리하지 않는다(ClientBound)
--   ActionResult("EnterPortal", code, value): 포털을 쓸 수 없을 때. value는 재사용까지 남은 초

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"

local Remotes = {}

Remotes.Names = table.freeze({
	Swing = "Swing",
	Convert = "Convert",
	BuyUpgrade = "BuyUpgrade",
	UnlockZone = "UnlockZone",
	RequestSync = "RequestSync",
	StateChanged = "StateChanged",
	ActionResult = "ActionResult",
	ShowerState = "ShowerState",
	BonusState = "BonusState",
})

-- 서버 → 클라이언트 전용 Remote. 클라이언트가 FireServer로 보내도 서버는 처리하지 않는다.
-- 처리부가 없으면 Roblox가 이벤트를 쌓아 두고 경고하므로, SyncService가 받아서 버리는 연결을 단다 (Sprint 11, tech-debt #17).
Remotes.ClientBound = table.freeze({
	Remotes.Names.StateChanged,
	Remotes.Names.ActionResult,
	Remotes.Names.ShowerState,
	Remotes.Names.BonusState,
})

local function folder(): Instance
	if RunService:IsServer() then
		local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if existing then
			return existing
		end
		local created = Instance.new("Folder")
		created.Name = FOLDER_NAME
		created.Parent = ReplicatedStorage
		return created
	end
	return ReplicatedStorage:WaitForChild(FOLDER_NAME)
end

-- 이름에 해당하는 RemoteEvent. Names에 없는 이름이면 오류 (프로그래머 오류).
function Remotes.event(name: string): RemoteEvent
	assert(Remotes.Names[name] == name, `unknown remote {name}`)
	local parent = folder()
	if RunService:IsServer() then
		local existing = parent:FindFirstChild(name)
		if existing and existing:IsA("RemoteEvent") then
			return existing
		end
		local created = Instance.new("RemoteEvent")
		created.Name = name
		created.Parent = parent
		return created
	end
	return parent:WaitForChild(name) :: RemoteEvent
end

return table.freeze(Remotes)
