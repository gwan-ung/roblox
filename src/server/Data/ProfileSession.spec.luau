--!strict

-- ProfileSession 로드 테스트: 계약 P1~P9 (.claude/harness/plan.md). 쓰기는 ProfileSession.write.spec.luau.
local Fake = require("./ProfileSessionFake.spec")
local ProfileSession = require("./ProfileSession")

local Status = ProfileSession.Status
local Reason = ProfileSession.Reason
local KEY, ME, OTHER = Fake.KEY, Fake.ME, Fake.OTHER

-- P1: 첫 접속
do
	local world, deps = Fake.world(nil)
	local session, reason = ProfileSession.load(deps, KEY)
	assert(session.Status == Status.Active and reason == nil, "P1 성공")
	assert(session.Data.Stardust == 0 and session.Data.Version == 1, "P1 기본값")
	assert(world.record.Lock.ServerId == ME and world.record.Lock.Time == 1000, "P1 락 기록")
end

-- P2: 유효한 기존 데이터, 락 없음
do
	local world, deps = Fake.world({ Data = Fake.validData(50) })
	local session = ProfileSession.load(deps, KEY)
	assert(session.Status == Status.Active and session.Data.Stardust == 50, "P2 값 유지")
	assert(world.record.Lock.ServerId == ME, "P2 락 기록")
end

-- P3: 손상 데이터 → 실패, 레코드 불변, 이후 저장 호출 0 (값 검증의 전체 목록은 ProfileSchema.spec)
local corruptions: { { field: string, value: any } } = {
	{ field = "Stardust", value = -1 },
	{ field = "Stardust", value = "10" },
	{ field = "Stardust", value = 1.5 },
	{ field = "UnlockedZones", value = { CloudForest = 1 } },
	{ field = "Upgrades", value = { Speed = 1 } },
	{ field = "Bag", value = { Beach = -1 } },
}
for _, case in corruptions do
	local label = `P3 {case.field}={tostring(case.value)}`
	local initial = { Data = Fake.validData(0) }
	initial.Data[case.field] = case.value
	local world, deps = Fake.world(initial)
	local session, reason = ProfileSession.load(deps, KEY)
	assert(session.Status == Status.Failed and reason == Reason.InvalidData, label)
	assert(world.writes == 0 and world.record.Lock == nil, `{label} 레코드 불변`)
	Fake.assertNoMoreWrites(world, deps, session, label)
end

-- P4: 새 버전
do
	local newer = { Data = Fake.validData(10) }
	newer.Data.Version = 2
	local world, deps = Fake.world(newer)
	local session, reason = ProfileSession.load(deps, KEY)
	assert(session.Status == Status.Failed and reason == Reason.NewerVersion, "P4 새 버전")
	assert(world.writes == 0 and world.record.Data.Version == 2, "P4 레코드 불변")
	Fake.assertNoMoreWrites(world, deps, session, "P4")
end

-- P5: 저장소가 계속 오류
do
	local world, deps = Fake.world({ Data = Fake.validData(10) }, "always")
	local session, reason = ProfileSession.load(deps, KEY)
	assert(session.Status == Status.Failed and reason == Reason.StoreError, "P5 실패")
	assert(world.updateCalls == 3, `P5 시도 3회: {world.updateCalls}`)
	assert(Fake.sleepsText(world) == "1,2", `P5 대기: {Fake.sleepsText(world)}`)
	Fake.assertNoMoreWrites(world, deps, session, "P5")
end

-- P6: 2회 오류 후 성공
do
	local world, deps = Fake.world({ Data = Fake.validData(10) }, 2)
	local session = ProfileSession.load(deps, KEY)
	assert(session.Status == Status.Active and session.Data.Stardust == 10, "P6 성공")
	assert(Fake.sleepsText(world) == "1,2", "P6 대기")
end

-- P7: 다른 서버의 유효한 락 (10초 전)
do
	local world, deps = Fake.world(Fake.lockedBy(OTHER, 10))
	local session, reason = ProfileSession.load(deps, KEY)
	assert(session.Status == Status.Failed and reason == Reason.LockHeld, "P7 실패")
	assert(world.updateCalls == 3, "P7 시도 3회")
	assert(Fake.sleepsText(world) == "5,5", `P7 대기: {Fake.sleepsText(world)}`)
	assert(world.writes == 0 and world.record.Lock.ServerId == OTHER, "P7 레코드 불변")
	assert(world.record.Lock.Time == 990, "P7 락 시각 불변")
	Fake.assertNoMoreWrites(world, deps, session, "P7")
end

-- P8: 오래된 락. 300초 이상이면 바로 가져오고, 299초는 5초 기다린 뒤(304초) 가져오며,
-- 280초는 두 번 기다려도(290초) 유효해서 실패한다.
local lockAges: { { age: number, status: string, sleeps: string } } = {
	{ age = 301, status = Status.Active, sleeps = "" },
	{ age = 300, status = Status.Active, sleeps = "" },
	{ age = 299, status = Status.Active, sleeps = "5" },
	{ age = 280, status = Status.Failed, sleeps = "5,5" },
}
for _, case in lockAges do
	local world, deps = Fake.world(Fake.lockedBy(OTHER, case.age))
	local session = ProfileSession.load(deps, KEY)
	assert(session.Status == case.status, `P8 {case.age}초: {session.Status}`)
	assert(Fake.sleepsText(world) == case.sleeps, `P8 {case.age}초 대기`)
	if case.status == Status.Active then
		assert(world.record.Lock.ServerId == ME, `P8 {case.age}초 락 획득`)
	end
end

-- 모양이 틀린 락(Time 없음)은 없는 것으로 본다
do
	local world, deps = Fake.world({ Data = Fake.validData(10), Lock = { ServerId = OTHER } })
	assert(ProfileSession.load(deps, KEY).Status == Status.Active, "모양이 틀린 락")
	assert(world.record.Lock.ServerId == ME, "모양이 틀린 락을 내 것으로 교체")
end

-- P9: 내 서버 ID의 락 (같은 서버 재접속)
do
	local _, deps = Fake.world(Fake.lockedBy(ME, 1))
	assert(ProfileSession.load(deps, KEY).Status == Status.Active, "P9")
end

-- transform이 여러 번 불려도(UpdateAsync 재시도) 마지막 호출 기준으로 판정한다
do
	local world, deps = Fake.world(Fake.lockedBy(OTHER, 0))
	local originalUpdate = deps.update
	local first = true
	deps.update = function(key: string, transform: (any) -> any): (boolean, any)
		if first then
			first = false
			transform(Fake.deepCopy(world.record)) -- 첫 호출은 락에 막힌다
			world.record.Lock = nil -- 그 사이 상대 서버가 해제
		end
		return originalUpdate(key, transform)
	end
	local session = ProfileSession.load(deps, KEY)
	assert(session.Status == Status.Active and #world.sleeps == 0, "재호출된 transform")
end

-- 1차 평가 #8: 저장소가 transform을 부르지 않고 성공을 돌려주면 오류로 보고 재시도한다
do
	local world, deps = Fake.world(nil)
	local calls = 0
	deps.update = function(_key: string, _transform: (any) -> any): (boolean, any)
		calls += 1
		return true, nil
	end
	local session, reason, detail = ProfileSession.load(deps, KEY)
	assert(session.Status == Status.Failed and reason == Reason.StoreError, "transform 미호출")
	assert(calls == 3 and Fake.sleepsText(world) == "1,2", "transform 미호출 재시도")
	assert(detail ~= nil and string.find(detail, "transform", 1, true) ~= nil, `상세: {detail}`)
end

-- 1차 평가 #4: 저장소 오류의 원인 메시지를 상세로 돌려준다
do
	local _, deps = Fake.world(nil, "always")
	local _, reason, detail = ProfileSession.load(deps, KEY)
	assert(reason == Reason.StoreError and detail == "DataStore request failed", `상세: {detail}`)
end

-- 1차 평가 #6: 손상된 락 시각(inf, 300초 넘게 미래)은 무시하고, 조금 미래인 락은 유효하게 본다
do
	local _, depsInf =
		Fake.world({ Data = Fake.validData(1), Lock = { ServerId = OTHER, Time = math.huge } })
	assert(ProfileSession.load(depsInf, KEY).Status == Status.Active, "inf 락 무시")
	local _, depsFar = Fake.world(Fake.lockedBy(OTHER, -1000))
	assert(ProfileSession.load(depsFar, KEY).Status == Status.Active, "먼 미래 락 무시")
	local _, depsNear = Fake.world(Fake.lockedBy(OTHER, -100))
	assert(
		ProfileSession.load(depsNear, KEY).Status == Status.Failed,
		"가까운 미래 락은 유효"
	)
end

-- 취소: deps.cancelled가 참이면 재시도하지 않고 멈춘다 (서버 종료)
do
	local world, deps = Fake.world(Fake.lockedBy(OTHER, 0))
	deps.cancelled = function(): boolean
		return world.updateCalls >= 1
	end
	local session, reason = ProfileSession.load(deps, KEY)
	assert(session.Status == Status.Failed and reason == Reason.Cancelled, "취소")
	assert(world.updateCalls == 1 and world.writes == 0, "취소 뒤 호출 없음")
end
