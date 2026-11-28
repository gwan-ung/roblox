--!strict

-- 게임의 모든 Remote를 정의한다. 이름과 인자는 여기 한곳에서 관리한다 (docs/golden-principles/NETWORKING.md).
-- 서버는 처음 부를 때 ReplicatedStorage.Remotes 폴더와 RemoteEvent를 만들고, 클라이언트는 복제를 기다린다.
-- 처리부(OnServerEvent)는 server/Services에 둔다. RemoteFunction은 쓰지 않는다.
--
--   Swing()              휘두르기. 인자 없음
--   Convert()            관측소에서 가방 환전. 인자 없음
--   BuyUpgrade(axis)     axis: string (업그레이드 축 이름)
--   UnlockZone(zone)     zone: string (구역 이름)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"

local Remotes = {}

Remotes.Names = table.freeze({
	Swing = "Swing",
	Convert = "Convert",
	BuyUpgrade = "BuyUpgrade",
	UnlockZone = "UnlockZone",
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
