--!strict

-- ProfileKeeper 테스트 (Sprint 6): 해제 보류 K1~K4, 실제 시각 기준 대기(N1), 경계(N3), 예외 정리(N6).
-- 협력 스케줄러로 작업을 번갈아 돌린다 (ProfileSessionFake.spec).
local Fake = require("./ProfileSessionFake.spec")
local ProfileKeeper = require("./ProfileKeeper")
local ProfileSession = require("./ProfileSession")

local KEY, ME = Fake.KEY, Fake.ME
local Reason = ProfileKeeper.Reason

local function setup(initial: any?)
	local world, deps = Fake.world(initial)
	local sched = Fake.scheduler(world, deps, 0.5)
	local keeper = ProfileKeeper.new(deps :: any, ProfileSession)
	return world, sched, keeper
end

local function setStardust(keeper: any, amount: number)
	local data = Fake.deepCopy(ProfileKeeper.get(keeper, KEY))
	data.Stardust = amount
	assert(ProfileKeeper.set(keeper, KEY, data), "준비: set")
end

local function never(): boolean
	return false
end

-- 로드 → 별가루 10 → 해제가 저장소 오류로 3번 실패하는 상태까지
local function heldSession()
	local world, sched, keeper = setup(nil)
	local closeResult: any = nil
	sched.at(1000, function()
		assert(ProfileKeeper.open(keeper, KEY, never), "준비: 로드")
		setStardust(keeper, 10)
	end)
	sched.at(1010, function()
		world.failures = 3
		local ok, reason = ProfileKeeper.close(keeper, KEY)
		closeResult = { ok = ok, reason = reason }
	end)
	return world, sched, keeper, function()
		return closeResult
	end
end

-- K1: 해제 실패 → 보류, 락은 아직 내 것
do
	local world, sched, keeper, result = heldSession()
	sched.run()
	assert(
		not result().ok and result().reason == ProfileSession.Reason.StoreError,
		"K1 해제 실패"
	)
	assert(keeper.held[KEY] ~= nil, "K1 보류")
	assert(
		world.record.Lock.ServerId == ME and world.record.Data.Stardust == 0,
		"K1 락 유지, 저장 전 값"
	)
end

-- K2: 다음 자동 저장에서 보류 세션을 해제한다
do
	local world, sched, keeper = heldSession()
	sched.at(1070, function()
		ProfileKeeper.saveAll(keeper, function() end)
	end)
	sched.run()
	assert(keeper.held[KEY] == nil, "K2 보류 해제")
	assert(
		world.record.Data.Stardust == 10 and world.record.Lock == nil,
		"K2 데이터 10, 락 제거"
	)
end

-- K3: 자동 저장 전에 같은 서버로 재접속 → 보류 세션을 이어받는다
do
	local world, sched, keeper = heldSession()
	local reopened: any = nil
	local reopenedStardust = -1
	local readsBefore = 0
	sched.at(1030, function()
		readsBefore = world.updateCalls
		reopened = ProfileKeeper.open(keeper, KEY, never)
		reopenedStardust = if reopened then reopened.Data.Stardust else -1
	end)
	sched.at(1100, function()
		setStardust(keeper, 25)
		assert(ProfileKeeper.close(keeper, KEY), "K3 이어받은 세션 해제")
	end)
	sched.run()
	assert(reopened ~= nil and reopenedStardust == 10, "K3 이어받은 값 10")
	assert(keeper.held[KEY] == nil, "K3 보류 비움")
	assert(
		world.updateCalls - readsBefore == 1,
		"K3 재접속 때 저장소를 읽지 않는다 (해제 쓰기 1회만)"
	)
	assert(world.record.Data.Stardust == 25 and world.record.Lock == nil, "K3 최종 25")
end

-- K4: 보류 상태에서 서버 종료 → 보류 세션도 해제를 시도한다
do
	local world, sched, keeper = heldSession()
	local pending = -1
	sched.at(1030, function()
		pending = ProfileKeeper.shutdown(keeper, 25)
	end)
	sched.run()
	assert(pending == 0 and keeper.held[KEY] == nil, `K4 pending {pending}`)
	assert(world.record.Data.Stardust == 10 and world.record.Lock == nil, "K4 종료 때 해제")
end

-- K4b: 종료 중 해제가 또 실패하면 종료는 끝나되, 저장하지 못한 세션을 pending에 센다(실패를 숨기지 않는다)
do
	local world, sched, keeper = heldSession()
	local pending = -1
	sched.at(1030, function()
		world.failures = "always"
		pending = ProfileKeeper.shutdown(keeper, 25)
	end)
	sched.run()
	assert(pending == 1, `K4b pending {pending}`)
	assert(world.record.Lock.ServerId == ME, "K4b 저장 못 함: 락은 300초 뒤 만료된다")
end

-- K4c (2차 평가 #1): 자동 저장의 보류 재시도가 실패하는 도중 종료가 시작돼도, 끝난 뒤 마지막으로 다시 시도한다
do
	local world, sched, keeper = heldSession()
	local pending = -1
	sched.at(1070, function()
		world.failures = 3
		ProfileKeeper.saveAll(keeper, function() end)
	end)
	sched.at(1070.3, function()
		pending = ProfileKeeper.shutdown(keeper, 25)
	end)
	sched.run()
	assert(pending == 0, `K4c pending {pending}`)
	assert(world.record.Data.Stardust == 10 and world.record.Lock == nil, "K4c 종료 때 저장")
end

-- K5 (2차 평가 #2): 자동 저장의 보류 재시도 결과도 onResult로 알린다
do
	local world, sched, keeper = heldSession()
	local results = {}
	sched.at(1070, function()
		world.failures = 3
		ProfileKeeper.saveAll(keeper, function(key, ok, reason)
			table.insert(results, { key = key, ok = ok, reason = reason })
		end)
	end)
	sched.run()
	assert(#results == 1 and results[1].key == KEY and not results[1].ok, "K5 실패 보고")
	assert(
		results[1].reason == ProfileSession.Reason.StoreError and keeper.held[KEY] ~= nil,
		"K5 보류 유지"
	)
end

-- K6 (2차 평가 #9): 보류 중 다른 서버가 락을 가져가면 보류에서 빼고, 재접속은 저장소에서 다시 읽는다
do
	local world, sched, keeper = heldSession()
	local reopened: any = nil
	sched.at(1020, function()
		world.record = Fake.lockedBy(Fake.OTHER, -1020 + 1000 + 400) -- 다른 서버가 락을 가졌다가
		world.record.Data.Stardust = 77
	end)
	local heldAfterSave: any = true
	sched.at(1070, function()
		ProfileKeeper.saveAll(keeper, function() end)
	end)
	sched.at(1079, function()
		heldAfterSave = keeper.held[KEY]
	end)
	sched.at(1080, function()
		world.record.Lock = nil -- 그 서버가 해제했다
		reopened = ProfileKeeper.open(keeper, KEY, never)
	end)
	sched.run()
	assert(heldAfterSave == nil, "K6 락을 잃은 보류는 재시도 뒤 목록에서 빠진다")
	assert(
		reopened ~= nil and reopened.Data.Stardust == 77,
		"K6 다른 서버의 최신 값을 읽는다"
	)
end

-- K7 (2차 평가 #8): 마지막 쓰기에서 HELD_ADOPT_SECONDS가 지난 보류는 이어받지 않고 저장소를 읽는다
do
	local world, sched, keeper = heldSession()
	local reopened: any = nil
	sched.at(1000 + ProfileKeeper.HELD_ADOPT_SECONDS + 5, function()
		world.record.Data.Stardust = 55 -- 그 사이 다른 서버가 쓴 값이라고 가정
		world.record.Lock = nil
		reopened = ProfileKeeper.open(keeper, KEY, never)
	end)
	sched.run()
	assert(
		reopened ~= nil and reopened.Data.Stardust == 55,
		"K7 오래된 보류는 이어받지 않는다"
	)
end

-- N1: sleep이 요청보다 오래 걸려도(부하) 실제 시각으로 끝낸다
do
	local world, deps = Fake.world(Fake.lockedBy(Fake.OTHER, 0))
	local sched = Fake.scheduler(world, deps, 0.5)
	local slowSleep = deps.sleep
	deps.sleep = function(seconds: number)
		slowSleep(seconds * 3) -- 요청한 시간의 3배가 걸린다
	end
	local keeper = ProfileKeeper.new(deps :: any, ProfileSession)
	local waitStarted, waitEnded, waitReason = 0, 0, nil :: string?
	local shutdownStart, shutdownEnd = 0, 0
	sched.at(1000, function()
		keeper.sessions["Player_9"] = { Status = "Active", Key = "Player_9" } -- 막힌 키
		waitStarted = world.clock
		local _, reason = ProfileKeeper.open(keeper, "Player_9", never)
		waitReason = reason
		waitEnded = world.clock
	end)
	sched.run()
	assert(waitReason == Reason.KeyBusy, `N1 KeyBusy {waitReason}`)
	local waited = waitEnded - waitStarted
	assert(waited >= 30 and waited < 31, `N1 키 대기 {waited}초`)
	keeper.sessions["Player_9"] = nil
	keeper.busy["Player_7"] = true -- 끝나지 않는 작업
	sched.at(world.clock, function()
		shutdownStart = world.clock
		ProfileKeeper.shutdown(keeper, 25)
		shutdownEnd = world.clock
	end)
	sched.run()
	local closing = shutdownEnd - shutdownStart
	assert(closing >= 25 and closing < 26, `N1 종료 대기 {closing}초`)
end

-- N3: 종료 시간 초과 때 pending을 보고한다
do
	local _, sched, keeper = setup(nil)
	local pending = -1
	sched.at(1000, function()
		keeper.busy["Player_7"] = true
		pending = ProfileKeeper.shutdown(keeper, 5)
	end)
	sched.run()
	assert(
		pending == 1 and keeper.busy["Player_7"],
		"N3 끝나지 않은 작업이 pending에 들어간다"
	)
	local _, sched2, keeper2 = setup(nil)
	local pending2 = -1
	sched2.at(1000, function()
		keeper2.inFlight = 2
		pending2 = ProfileKeeper.shutdown(keeper2, 5)
	end)
	sched2.run()
	assert(pending2 == 2, `N3 시간 초과 pending {pending2}`)
end

-- N3: 종료 중 로드가 성공하면 바로 해제한다
do
	local world, sched, keeper = setup(nil)
	local result: any = nil
	sched.at(1000, function()
		local session, reason = ProfileKeeper.open(keeper, KEY, never)
		result = { session = session, reason = reason }
	end)
	sched.at(1000.2, function()
		keeper.closing = true -- 로드가 저장소 응답을 기다리는 사이 종료가 시작된다
	end)
	sched.run()
	assert(result.session == nil and result.reason == Reason.Closing, "N3 종료 중 로드")
	assert(world.record.Lock == nil and keeper.sessions[KEY] == nil, "N3 로드 직후 해제")
end

-- N6: api가 예외를 던져도 busy와 inFlight를 되돌린다
do
	local world, deps = Fake.world(nil)
	local sched = Fake.scheduler(world, deps)
	local throwing = table.clone(ProfileSession) :: any
	local calls = 0
	throwing.load = function(...)
		calls += 1
		if calls == 1 then
			error("boom")
		end
		return ProfileSession.load(...)
	end
	local keeper = ProfileKeeper.new(deps :: any, throwing)
	local secondTry: any = nil
	sched.at(1000, function()
		local ok = pcall(ProfileKeeper.open, keeper, KEY, never)
		assert(not ok, "N6 예외 전파")
		assert(keeper.busy[KEY] == nil and keeper.inFlight == 0, "N6 표시 되돌림")
		secondTry = ProfileKeeper.open(keeper, KEY, never)
	end)
	sched.run()
	assert(secondTry ~= nil, "N6 키가 다시 열린다")
end
