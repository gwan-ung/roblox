--!strict

-- ProfileSession 쓰기 테스트: 계약 P10~P16 (.claude/harness/plan.md). 로드는 ProfileSession.spec.luau.
local Fake = require("./ProfileSessionFake.spec")
local ProfileSession = require("./ProfileSession")

local Status = ProfileSession.Status
local Reason = ProfileSession.Reason
local KEY, ME, OTHER = Fake.KEY, Fake.ME, Fake.OTHER

-- 첫 접속으로 로드한 세션 (시계 1000에 쓰기 한 번)
local function loaded()
	local world, deps = Fake.world(nil)
	local session = ProfileSession.load(deps, KEY)
	assert(session.Status == Status.Active, "준비: 로드")
	return world, deps, session
end

-- P10: 저장
do
	local world, deps, session = loaded()
	world.clock += 60
	session.Data = Fake.validData(77)
	assert(ProfileSession.save(deps, session) and world.record.Data.Stardust == 77, "P10 갱신")
	assert(world.record.Lock.ServerId == ME and world.record.Lock.Time == 1060, "P10 락 시각")
end

-- P11: 저장 시점에 락을 빼앗김
do
	local world, deps, session = loaded()
	world.clock += 60
	world.record = Fake.lockedBy(OTHER, -60)
	world.record.Data.Stardust = 500
	session.Data = Fake.validData(1)
	local ok, reason = ProfileSession.save(deps, session)
	assert(not ok and reason == Reason.LockLost, "P11 실패 보고")
	assert(session.Status == Status.LockLost, "P11 세션 상태")
	assert(world.record.Data.Stardust == 500 and world.record.Lock.ServerId == OTHER, "P11 보존")
	Fake.assertNoMoreWrites(world, deps, session, "P11")
end

-- 해제 시점에 레코드가 사라졌어도 덮어쓰지 않는다
do
	local world, deps, session = loaded()
	world.clock += 60
	world.record = nil
	local ok, reason = ProfileSession.release(deps, session)
	assert(not ok and reason == Reason.LockLost and world.record == nil, "레코드 없음")
end

-- P12: 해제
do
	local world, deps, session = loaded()
	world.clock += 30
	session.Data = Fake.validData(9)
	local ok = ProfileSession.release(deps, session)
	assert(ok and session.Status == Status.Released, "P12 해제")
	assert(world.record.Data.Stardust == 9 and world.record.Lock == nil, "P12 기록, 락 제거")
	Fake.assertNoMoreWrites(world, deps, session, "P12")
end

-- P13: 로드 실패 세션의 저장·해제는 거부되고 저장소를 부르지 않는다 (로드 spec의 P3~P7에서도 확인)
do
	local world, deps = Fake.world({ Data = "broken" })
	local session = ProfileSession.load(deps, KEY)
	assert(session.Status == Status.Failed, "P13 로드 실패")
	local calls = world.updateCalls
	local saved, why = ProfileSession.save(deps, session)
	local released = ProfileSession.release(deps, session)
	assert(not saved and why == Reason.NotActive and not released, "P13 거부")
	assert(world.updateCalls == calls, "P13 저장소 호출 0")
end

-- P14: 저장이 계속 오류 → 실패 보고, 세션 유지, 다음 저장에서 다시 시도
do
	local world, deps, session = loaded()
	world.clock += 60
	world.failures = "always"
	world.sleeps = {}
	local calls = world.updateCalls
	session.Data = Fake.validData(5)
	local ok, reason = ProfileSession.save(deps, session)
	assert(not ok and reason == Reason.StoreError, "P14 실패 보고")
	assert(world.updateCalls - calls == 3, "P14 시도 3회")
	assert(Fake.sleepsText(world) == "1,2", `P14 대기: {Fake.sleepsText(world)}`)
	assert(session.Status == Status.Active and not session.Writing, "P14 세션 유지")
	world.failures = 0
	world.clock += 60
	assert(ProfileSession.save(deps, session) and world.record.Data.Stardust == 5, "P14 재시도")
end

-- P15: 쓰기 간격 6초 (로드도 쓰기다)
do
	local world, deps, session = loaded()
	world.clock += 2
	world.sleeps = {}
	session.Data = Fake.validData(3)
	ProfileSession.save(deps, session)
	assert(Fake.sleepsText(world) == "4", `P15 대기: {Fake.sleepsText(world)}`)
	world.sleeps = {}
	world.clock += 10
	ProfileSession.save(deps, session)
	assert(#world.sleeps == 0, "P15 간격이 충분하면 기다리지 않는다")
end

-- P16: 모르는 최상위 필드는 다음 저장에서 빠진다
do
	local initial = { Data = Fake.validData(10) }
	initial.Data.Legacy = "old"
	local world, deps = Fake.world(initial)
	local session = ProfileSession.load(deps, KEY)
	assert(session.Status == Status.Active and session.Data.Legacy == nil, "P16 로드")
	world.clock += 60
	session.Data = Fake.deepCopy(session.Data)
	session.Data.Legacy = "again" -- 호출자가 다시 넣어도 쓰지 않는다
	ProfileSession.save(deps, session)
	assert(world.record.Data.Legacy == nil, "P16 저장에서 제거")
end

-- 저장할 데이터가 스키마를 어기면 쓰지 않고, 세션은 유지한다
do
	local world, deps, session = loaded()
	world.clock += 60
	local calls = world.updateCalls
	session.Data = Fake.validData(-5)
	local ok, reason = ProfileSession.save(deps, session)
	assert(not ok and reason == Reason.InvalidData, "잘못된 데이터 거부")
	assert(
		world.updateCalls == calls and session.Status == Status.Active,
		"쓰지 않고 세션 유지"
	)
end

-- Sprint 6 N3: 쓰기 경로의 남은 분기
-- 저장소가 transform을 부르지 않고 성공을 돌려주면 오류로 보고 재시도한다
do
	local world, deps, session = loaded()
	world.clock += 60
	local calls = 0
	deps.update = function(_key: string, _transform: (any) -> any): (boolean, any)
		calls += 1
		return true, nil
	end
	local ok, reason, detail = ProfileSession.save(deps, session)
	assert(not ok and reason == Reason.StoreError and calls == 3, "쓰기 transform 미호출")
	assert(
		detail ~= nil and string.find(detail, "transform", 1, true) ~= nil,
		`쓰기 상세 {detail}`
	)
	assert(
		session.Status == Status.Active and not session.Writing,
		"쓰기 실패 뒤 세션 유지"
	)
end

-- 저장 오류의 원인 메시지를 상세로 돌려준다
do
	local world, deps, session = loaded()
	world.clock += 60
	world.failures = "always"
	local _, reason, detail = ProfileSession.save(deps, session)
	assert(
		reason == Reason.StoreError and detail == "DataStore request failed",
		`저장 상세 {detail}`
	)
end

-- 저장 시점의 레코드가 표가 아니면(손상) 덮어쓰지 않고 락 상실로 본다
do
	local world, deps, session = loaded()
	world.clock += 60
	world.record = "corrupted"
	local ok, reason = ProfileSession.save(deps, session)
	assert(
		not ok and reason == Reason.LockLost and world.record == "corrupted",
		"표가 아닌 레코드"
	)
end

-- 검증 실패 뒤에도 쓰기 슬롯이 풀려 다음 저장이 된다
do
	local world, deps, session = loaded()
	world.clock += 60
	session.Data = Fake.validData(-1)
	local bad = ProfileSession.save(deps, session)
	assert(not bad and not session.Writing, "검증 실패 뒤 Writing 해제")
	session.Data = Fake.validData(4)
	assert(
		ProfileSession.save(deps, session) and world.record.Data.Stardust == 4,
		"다음 저장 성공"
	)
end
