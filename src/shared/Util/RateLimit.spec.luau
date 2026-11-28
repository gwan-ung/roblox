--!strict

-- RateLimit 테스트: 계약 R1~R5 (.claude/harness/plan.md).
local RateLimit = require("./RateLimit")

local LIMITS = { Swing = 10, Convert = 5, BuyUpgrade = 5, UnlockZone = 5 }

local function countAllowed(
	limiter: RateLimit.Limiter,
	owner: any,
	remote: string,
	times: number,
	now: number
): (number, number)
	local allowed, warnings = 0, 0
	for _ = 1, times do
		local ok, firstExceed = RateLimit.allow(limiter, owner, remote, now)
		if ok then
			allowed += 1
		end
		if firstExceed then
			warnings += 1
		end
	end
	return allowed, warnings
end

-- R1: 1초에 50회 → 10회
local limiter = RateLimit.new(LIMITS)
local allowed, warnings = countAllowed(limiter, "p1", "Swing", 50, 100)
assert(allowed == 10, `R1 허용 {allowed}`)

-- R5: 경고 신호는 창마다 1번
assert(warnings == 1, `R5 경고 {warnings}`)

-- 같은 창 안(0.99초 뒤)은 여전히 막힌다
assert(countAllowed(limiter, "p1", "Swing", 3, 100.99) == 0, "같은 창 유지")

-- R2: 다음 창 → 다시 10회, 경고도 다시 1번
local nextAllowed, nextWarnings = countAllowed(limiter, "p1", "Swing", 50, 101)
assert(nextAllowed == 10 and nextWarnings == 1, `R2 {nextAllowed}, {nextWarnings}`)

-- R3: 플레이어끼리 독립
local shared = RateLimit.new(LIMITS)
assert(countAllowed(shared, "a", "Swing", 10, 5) == 10, "R3 a")
assert(countAllowed(shared, "b", "Swing", 10, 5) == 10, "R3 b")

-- Remote끼리 독립
assert(countAllowed(shared, "a", "Convert", 5, 5) == 5, "Remote 독립")

-- R4: BuyUpgrade 6회 → 5회
assert(countAllowed(RateLimit.new(LIMITS), "p", "BuyUpgrade", 6, 0) == 5, "R4")

-- 한도가 없는 Remote와 잘못된 시각은 허용하지 않는다
assert(not RateLimit.allow(limiter, "p1", "Unknown", 200), "모르는 Remote")
assert(not RateLimit.allow(limiter, "p1", "Swing", 0 / 0), "NaN 시각")

-- 시계가 뒤로 가면 창을 새로 시작한다 (영구히 막히지 않는다)
local rewind = RateLimit.new(LIMITS)
countAllowed(rewind, "p", "Convert", 5, 50)
assert(RateLimit.allow(rewind, "p", "Convert", 10), "시계 되감김")

-- R5: 퇴장 정리 뒤 상태가 남지 않는다
RateLimit.forget(limiter, "p1")
assert(limiter.counters["p1"] == nil, "R5 정리")
assert(countAllowed(limiter, "p1", "Swing", 10, 101.5) == 10, "정리 뒤 새 창")

-- 입력 한도 표를 바꿔도 limiter는 영향받지 않는다
local source = { Swing = 1 }
local copied = RateLimit.new(source)
source.Swing = 100
assert(countAllowed(copied, "p", "Swing", 5, 0) == 1, "한도 표 복사")

-- Sprint 6 (12번): 처음 보는 owner에 NaN 시각이 와도 허용하지 않고, 상태를 만들지 않는다
do
	local fresh = RateLimit.new(LIMITS)
	assert(not RateLimit.allow(fresh, "new", "Swing", 0 / 0), "새 owner NaN")
	assert(fresh.counters["new"] == nil, "NaN은 카운터를 만들지 않는다")
	assert(
		countAllowed(fresh, "new", "Swing", 10, 1) == 10,
		"뒤이은 정상 시각은 영향 없음"
	)
end
