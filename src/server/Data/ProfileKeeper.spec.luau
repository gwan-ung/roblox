--!strict

-- ProfileKeeper 테스트: 같은 키의 로드·저장·해제 순서와 동시성. 협력 스케줄러로 작업을 번갈아 돌린다.
-- 1차 평가의 결함 #1(같은 서버 빠른 재접속 유실), #2(겹친 쓰기), #5(종료 중 로드)를 고정한다.
local Fake = require("./ProfileSessionFake.spec")
local ProfileKeeper = require("./ProfileKeeper")
local ProfileSession = require("./ProfileSession")
local ProfileShutdown = require("./ProfileShutdown")

local KEY, ME, OTHER = Fake.KEY, Fake.ME, Fake.OTHER
local Reason = ProfileKeeper.Reason
local LATENCY = 0.5 -- 저장소 호출마다 걸리는 시간

local function setup(initial: any?)
	local world, deps = Fake.world(initial)
	local sched = Fake.scheduler(world, deps, LATENCY)
	local keeper = ProfileKeeper.new(deps :: any, ProfileSession)
	return world, sched, keeper
end

local function withStardust(keeper: any, amount: number)
	local data = Fake.deepCopy(ProfileKeeper.get(keeper, KEY))
	data.Stardust = amount
	assert(ProfileKeeper.set(keeper, KEY, data), "준비: set")
end

local function never(): boolean
	return false
end

-- 결함 #1: 같은 서버 빠른 재접속. 새 로드는 이전 해제(마지막 저장)가 끝난 뒤 시작해 최신 값을 받는다.
do
	local world, sched, keeper = setup(nil)
	local gone = false
	local second: any = nil
	local results = {}
	sched.at(1000, function()
		assert(ProfileKeeper.open(keeper, KEY, function()
			return gone
		end) ~= nil, "#1 첫 로드")
	end)
	sched.at(1002, function()
		withStardust(keeper, 10)
	end)
	sched.at(1003, function()
		gone = true
		assert(ProfileKeeper.close(keeper, KEY), "#1 이전 세션 해제")
	end)
	sched.at(1004, function()
		second = ProfileKeeper.open(keeper, KEY, never)
		assert(second ~= nil, "#1 재접속 로드")
		assert(
			ProfileKeeper.get(keeper, KEY).Stardust == 10,
			"#1 재접속은 최신 값(10)을 받는다"
		)
		withStardust(keeper, 50)
	end)
	sched.at(1100, function()
		ProfileKeeper.saveAll(keeper, function(_key, ok, reason)
			table.insert(results, { ok = ok, reason = reason })
		end)
	end)
	sched.run()
	assert(
		#results == 1 and results[1].ok,
		`#1 자동 저장 성공: {results[1] and results[1].reason}`
	)
	assert(world.record.Data.Stardust == 50 and world.record.Lock.ServerId == ME, "#1 최종 50")
	assert(Fake.minWriteGap(world) >= 6, `#1 같은 키 쓰기 간격: {Fake.minWriteGap(world)}`)
end

-- 결함 #2: 자동 저장과 퇴장 해제가 겹쳐도 쓰기는 겹치지 않고 6초 간격을 지킨다.
do
	local world, sched, keeper = setup(nil)
	local saveResult: any = nil
	local closeOk: boolean? = nil
	sched.at(1000, function()
		ProfileKeeper.open(keeper, KEY, never)
	end)
	sched.at(1003, function()
		withStardust(keeper, 7)
		ProfileKeeper.saveAll(keeper, function(_key, ok, reason)
			saveResult = { ok = ok, reason = reason }
		end)
	end)
	sched.at(1004.5, function()
		closeOk = ProfileKeeper.close(keeper, KEY)
	end)
	sched.run()
	assert(saveResult and saveResult.ok, `#2 자동 저장: {saveResult and saveResult.reason}`)
	assert(closeOk == true, "#2 해제 성공")
	assert(Fake.minWriteGap(world) >= 6, `#2 쓰기 간격: {Fake.minWriteGap(world)}`)
	assert(world.record.Lock == nil and world.record.Data.Stardust == 7, "#2 마지막은 해제")
end

-- 새 플레이어 객체가 이전 세션보다 먼저 들어오면(이전 퇴장 전), 이전 세션이 닫힐 때까지 기다린다.
do
	local world, sched, keeper = setup(nil)
	local second: any = nil
	sched.at(1000, function()
		ProfileKeeper.open(keeper, KEY, never)
		withStardust(keeper, 3)
	end)
	sched.at(1001, function()
		second = ProfileKeeper.open(keeper, KEY, never)
	end)
	sched.at(1003, function()
		ProfileKeeper.close(keeper, KEY)
	end)
	sched.run()
	assert(
		second ~= nil and ProfileKeeper.get(keeper, KEY).Stardust == 3,
		"이전 세션 뒤 로드"
	)
	assert(Fake.minWriteGap(world) >= 6, `쓰기 간격: {Fake.minWriteGap(world)}`)
end

-- 이전 세션이 끝내 닫히지 않으면 30초 뒤 KeyBusy, 기다리는 사이 떠나면 Gone
do
	local world, sched, keeper = setup(nil)
	local busyReason: string? = nil
	local goneReason: string? = nil
	local leftAt = 0
	sched.at(1000, function()
		ProfileKeeper.open(keeper, KEY, never)
	end)
	sched.at(1001, function()
		local session, reason = ProfileKeeper.open(keeper, KEY, never)
		assert(session == nil, "KeyBusy 세션 없음")
		busyReason = reason
	end)
	sched.at(1002, function()
		local session, reason = ProfileKeeper.open(keeper, KEY, function()
			return world.clock >= 1005
		end)
		assert(session == nil, "Gone 세션 없음")
		goneReason = reason
		leftAt = world.clock
	end)
	sched.run()
	assert(busyReason == Reason.KeyBusy, `KeyBusy: {busyReason}`)
	assert(goneReason == Reason.Gone and leftAt < 1006, `Gone: {goneReason} @{leftAt}`)
	assert(world.writes == 1, "기다린 로드는 쓰지 않는다")
end

-- 결함 #5: 서버 종료 중에는 새 로드를 멈추고, 진행 중인 로드 재시도도 멈춘다.
do
	local world, sched, keeper = setup(Fake.lockedBy(OTHER, 0))
	local openReason: string? = nil
	local pending = -1
	local finishedAt = 0
	sched.at(1000, function()
		local session, reason = ProfileKeeper.open(keeper, KEY, never)
		assert(session == nil, "#5 로드 중단")
		openReason = reason
	end)
	sched.at(1001, function()
		pending = ProfileShutdown.run(ProfileKeeper, keeper, 25)
		finishedAt = world.clock
	end)
	sched.at(1002, function()
		local session, reason = ProfileKeeper.open(keeper, "Player_2", never)
		assert(session == nil and reason == Reason.Closing, "#5 종료 중 새 로드 거부")
	end)
	sched.run()
	assert(openReason == ProfileSession.Reason.Cancelled, `#5 진행 중 로드: {openReason}`)
	assert(pending == 0 and finishedAt - 1001 < 10, `#5 종료 {pending}, {finishedAt - 1001}초`)
	assert(world.writes == 0 and world.record.Lock.ServerId == OTHER, "#5 상대 레코드 불변")
end

-- 종료: 열린 세션을 모두 해제한다
do
	local world, sched, keeper = setup(nil)
	local pending = -1
	sched.at(1000, function()
		ProfileKeeper.open(keeper, KEY, never)
	end)
	sched.at(1010, function()
		pending = ProfileShutdown.run(ProfileKeeper, keeper, 25)
	end)
	sched.run()
	assert(pending == 0 and world.record.Lock == nil, "종료 시 해제")
	assert(ProfileKeeper.get(keeper, KEY) == nil, "종료 뒤 세션 없음")
end

-- 자동 저장에서 락을 잃으면 결과로 알리고 세션을 뺀다 (Service가 플레이어를 킥한다)
do
	local world, sched, keeper = setup(nil)
	local result: any = nil
	sched.at(1000, function()
		ProfileKeeper.open(keeper, KEY, never)
	end)
	sched.at(1010, function()
		world.record.Lock = { ServerId = OTHER, Time = world.clock }
		ProfileKeeper.saveAll(keeper, function(key, ok, reason)
			result = { key = key, ok = ok, reason = reason }
		end)
	end)
	sched.run()
	assert(result and not result.ok and result.reason == ProfileSession.Reason.LockLost, "LockLost")
	assert(result.key == KEY and ProfileKeeper.get(keeper, KEY) == nil, "LockLost 세션 제거")
	assert(world.record.Lock.ServerId == OTHER, "상대 락 유지")
end

-- set은 스키마를 어기면 거부하고, 세션이 없으면 NotActive
do
	local _, sched, keeper = setup(nil)
	sched.at(1000, function()
		ProfileKeeper.open(keeper, KEY, never)
		local bad = Fake.deepCopy(ProfileKeeper.get(keeper, KEY))
		bad.Stardust = -1
		assert(not ProfileKeeper.set(keeper, KEY, bad), "잘못된 데이터 거부")
		local _, reason = ProfileKeeper.set(keeper, "Player_9", bad)
		assert(reason == ProfileSession.Reason.NotActive, "세션 없음")
	end)
	sched.run()
end

-- 락을 잃은 세션이 맵에 남으면 같은 키의 재접속이 30초 동안 막힌다: 빠졌는지 다시 열어 확인한다
do
	local world, sched, keeper = setup(nil)
	local reopened: any = nil
	sched.at(1000, function()
		ProfileKeeper.open(keeper, KEY, never)
	end)
	sched.at(1010, function()
		world.record.Lock = { ServerId = OTHER, Time = world.clock }
		ProfileKeeper.saveAll(keeper, function() end)
	end)
	sched.at(1020, function()
		world.record.Lock = nil -- 상대 서버가 해제했다
		reopened = ProfileKeeper.open(keeper, KEY, never)
	end)
	sched.run()
	assert(reopened ~= nil and world.clock < 1040, "LockLost 뒤 재접속")
end
