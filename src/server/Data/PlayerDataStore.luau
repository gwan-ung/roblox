--!strict

-- DataStore 어댑터: "PlayerData" DataStore의 UpdateAsync를 pcall로 감싸 ProfileSession에 넘긴다.
-- 판정 로직은 ProfileSession에 있다. 이 모듈은 Roblox API 호출만 한다 (.claude/harness/plan.md D-S2-1).

local DataStoreService = game:GetService("DataStoreService")

local STORE_NAME = "PlayerData"

local PlayerDataStore = {}

local store: DataStore? = nil

function PlayerDataStore.keyFor(userId: number): string
	return `Player_{userId}`
end

-- (성공 여부, 결과 또는 오류). transform이 nil을 돌려주면 DataStore는 값을 바꾸지 않는다.
function PlayerDataStore.update(key: string, transform: (any) -> any): (boolean, any)
	if store == nil then
		local ok, result = pcall(function()
			return DataStoreService:GetDataStore(STORE_NAME)
		end)
		if not ok then
			return false, result
		end
		store = result
	end
	local dataStore = store :: DataStore
	return pcall(function()
		return dataStore:UpdateAsync(key, function(record: any)
			return transform(record)
		end)
	end)
end

return PlayerDataStore
