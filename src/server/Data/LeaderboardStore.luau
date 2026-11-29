--!strict

-- 전체 순위 저장소 어댑터 (.claude/harness/plan.md Sprint 12 D-S12-6). "StardustEarned_v1" OrderedDataStore의
-- SetAsync / GetSortedAsync를 pcall로 감싼다. 판정·정리는 LeaderboardService와 Earnings.rankRows가 한다.
-- 키는 UserId 문자열, 값은 누적 별가루(0 이상 정수).

local DataStoreService = game:GetService("DataStoreService")

local STORE_NAME = "StardustEarned_v1"

local LeaderboardStore = {}

local store: OrderedDataStore? = nil

local function open(): (boolean, any)
	if store then
		return true, store
	end
	local ok, result = pcall(function()
		return DataStoreService:GetOrderedDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	end
	return ok, result
end

-- (성공 여부, 오류)
function LeaderboardStore.set(userId: number, value: number): (boolean, any)
	local ok, opened = open()
	if not ok then
		return false, opened
	end
	return pcall(function()
		(opened :: OrderedDataStore):SetAsync(tostring(userId), value)
	end)
end

-- (성공 여부, { { Key = userId 숫자, Value = 값 } } 또는 오류). 큰 값부터 count개.
function LeaderboardStore.top(count: number): (boolean, any)
	local ok, opened = open()
	if not ok then
		return false, opened
	end
	return pcall(function()
		local pages = (opened :: OrderedDataStore):GetSortedAsync(false, count)
		local entries = {}
		for _, item in pages:GetCurrentPage() do
			table.insert(entries, { Key = tonumber(item.key), Value = item.value })
		end
		return entries
	end)
end

return LeaderboardStore
