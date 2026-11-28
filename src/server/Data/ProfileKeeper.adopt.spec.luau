--!strict

-- ProfileKeeper 테스트 (Sprint 6, 3차 평가 N1·N3): 오래된 보류 세션 이어받기와 락 상실 가드.
-- HELD_ADOPT_SECONDS가 지난 보류는 저장으로 락을 확인한 뒤 이어받고, 저장소 오류면 보류를 버리지 않는다.
local Fake = require("./ProfileSessionFake.spec")
local ProfileKeeper = require("./ProfileKeeper")
local ProfileSession = require("./ProfileSession")

local KEY, ME = Fake.KEY, Fake.ME
local OLD = 1000 + ProfileKeeper.HELD_ADOPT_SECONDS + 5

local function never(): boolean
	return false
end

-- 로드 → 별가루 10 → 해제가 저장소 오류로 실패해 보류된 상태까지
local function heldSession()
	local world, deps = Fake.world(nil)
	local sched = Fake.scheduler(world, deps, 0.5)
	local keeper = ProfileKeeper.new(deps :: any, ProfileSession)
	sched.at(1000, function()
		assert(ProfileKeeper.open(keeper, KEY, never), "준비: 로드")
		local data = Fake.deepCopy(ProfileKeeper.get(keeper, KEY))
		data.Stardust = 10
		assert(ProfileKeeper.set(keeper, KEY, data), "준비: set")
	end)
	sched.at(1010, function()
		world.failures = 3
		ProfileKeeper.close(keeper, KEY)
	end)
	return world, sched, keeper
end

-- A1: 다른 서버가 없으면(락은 아직 내 것) 오래된 보류도 이어받는다. 저장소의 옛 값(0)을 읽지 않는다
do
	local world, sched, keeper = heldSession()
	local reopened: any = nil
	sched.at(OLD, function()
		reopened = ProfileKeeper.open(keeper, KEY, never)
	end)
	sched.run()
	assert(
		reopened ~= nil and reopened.Data.Stardust == 10,
		"A1 보류 데이터 10을 이어받는다"
	)
	assert(
		world.record.Data.Stardust == 10 and world.record.Lock.ServerId == ME,
		"A1 확인 저장으로 10이 쓰였다"
	)
	assert(
		keeper.held[KEY] == nil and keeper.sessions[KEY] == reopened,
		"A1 세션으로 옮겨졌다"
	)
end

-- A2: 오래된 보류를 이어받으려는데 저장소가 실패하면 실패를 돌려주고 보류를 그대로 둔다. 복구 뒤 다시 이어받는다
do
	local world, sched, keeper = heldSession()
	local first: any = {}
	local second: any = nil
	sched.at(OLD, function()
		world.failures = 3
		local session, reason = ProfileKeeper.open(keeper, KEY, never)
		first = { session = session, reason = reason, held = keeper.held[KEY] }
	end)
	sched.at(OLD + 60, function()
		second = ProfileKeeper.open(keeper, KEY, never)
	end)
	sched.run()
	assert(
		first.session == nil and first.reason == ProfileSession.Reason.StoreError,
		"A2 저장소 오류를 돌려준다"
	)
	assert(first.held ~= nil, "A2 보류는 버리지 않는다")
	assert(
		second ~= nil and second.Data.Stardust == 10,
		"A2 복구 뒤 보류 데이터를 이어받는다"
	)
end

-- A3: 오래된 보류인데 다른 서버가 락을 가져갔으면 저장소(다른 서버의 값)를 읽는다
do
	local world, sched, keeper = heldSession()
	local reopened: any = nil
	sched.at(OLD - 1, function()
		world.record.Lock = { ServerId = Fake.OTHER, Time = OLD - 1 }
		world.record.Data.Stardust = 55
	end)
	sched.at(OLD, function()
		world.record.Lock = nil -- 그 서버가 해제했다
		reopened = ProfileKeeper.open(keeper, KEY, never)
	end)
	sched.run()
	assert(reopened ~= nil and reopened.Data.Stardust == 55, "A3 다른 서버의 값을 읽는다")
end

-- A4 (N3): 상태가 Active가 아닌 보류는 갓 보류됐어도 이어받지 않는다
do
	local world, sched, keeper = heldSession()
	local reopened: any = nil
	sched.at(1020, function()
		keeper.held[KEY].Status = ProfileSession.Status.LockLost
		world.record.Data.Stardust = 66
		reopened = ProfileKeeper.open(keeper, KEY, never)
	end)
	sched.run()
	assert(
		reopened ~= nil and reopened.Data.Stardust == 66,
		"A4 락을 잃은 보류는 저장소를 읽는다"
	)
	assert(keeper.held[KEY] == nil, "A4 보류에서 빠진다")
end

-- A5 (N5): 자동 저장이 건너뛴 보류 재시도는 onResult로 보고하지 않는다
do
	local world, sched, keeper = heldSession()
	local results = {}
	sched.at(1070, function()
		ProfileKeeper.saveAll(keeper, function(key, ok)
			table.insert(results, { key = key, ok = ok })
		end)
		keeper.busy[KEY] = true -- 재시도가 돌기 전에 다른 작업이 그 키를 잡는다
	end)
	sched.at(1071, function()
		keeper.busy[KEY] = nil
	end)
	sched.run()
	assert(#results == 0, `A5 건너뛴 재시도 보고 {#results}`)
	assert(world.record.Data.Stardust == 0 and keeper.held[KEY] ~= nil, "A5 보류 유지")
end
