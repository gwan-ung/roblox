--!strict

-- MeteorSchedule 테스트 (spec 테스트 케이스 1, 2). 실제 Balance.Shower 값을 쓴다.
local Balance = require("../../shared/Config/Balance")
local MeteorSchedule = require("./MeteorSchedule")

local rules = Balance.Shower
local Phase = MeteorSchedule.Phase

local function expect(elapsed: number, phase: string, remaining: number?)
	local state = MeteorSchedule.at(rules, elapsed)
	assert(state.Phase == phase, `{elapsed}초: 상태 {state.Phase}, 기대 {phase}`)
	if remaining ~= nil then
		assert(
			math.abs(state.Remaining - remaining) < 1e-9,
			`{elapsed}초: 남은 {state.Remaining}, 기대 {remaining}`
		)
	end
end

-- TC1: 경계
expect(0, Phase.Idle, 150)
expect(149.9, Phase.Idle, 0.1)
expect(150, Phase.Warning, 30)
expect(180, Phase.Shower, 60)
expect(239.9, Phase.Shower, 0.1)
expect(240, Phase.Idle, 390)
expect(630, Phase.Warning, 30)
expect(660, Phase.Shower, 60)
expect(1140, Phase.Shower, 60)
expect(1199.99, Phase.Shower)
expect(1200, Phase.Idle, 390)

-- 아주 긴 서버 수명에서도 주기가 어긋나지 않는다 (30일)
local month = 30 * 24 * 3600
local state = MeteorSchedule.at(rules, month)
assert(state.Remaining > 0 and state.Remaining <= rules.Interval, "30일 뒤 남은 시간")
assert(
	(state.ShowerStart - rules.FirstStart) % rules.Interval == 0,
	"30일 뒤 유성우 시작이 주기에 맞다"
)

-- TC2: 잘못된 시각은 오류 없이 시작 시점(대기)으로 본다
for _, bad in { -1, -math.huge, 0 / 0, math.huge, "10", nil } :: { any } do
	local result = MeteorSchedule.at(rules, bad)
	assert(result.Phase == Phase.Idle, `잘못된 시각 {bad}: {result.Phase}`)
	assert(
		result.Remaining == result.Remaining
			and result.Remaining >= 0
			and result.Remaining < math.huge,
		`잘못된 시각 {bad}: 남은 {result.Remaining}`
	)
end

-- 모든 시각에서 남은 초는 0보다 크고 그 상태의 길이를 넘지 않는다 (0.5초 간격으로 두 주기)
for step = 0, (rules.FirstStart + rules.Interval * 2) * 2 do
	local t = step / 2
	local s = MeteorSchedule.at(rules, t)
	local limit = if s.Phase == Phase.Shower
		then rules.Duration
		elseif s.Phase == Phase.Warning then rules.Warning
		else rules.Interval
	assert(s.Remaining > 0 and s.Remaining <= limit, `{t}초 남은 {s.Remaining}`)
	-- 남은 시간이 끝나면 다음 상태로 넘어간다
	local after = MeteorSchedule.at(rules, t + s.Remaining)
	assert(after.Phase ~= s.Phase, `{t}초: {s.Phase} 다음도 {after.Phase}`)
end

-- startOf: 디버그 건너뛰기 지점
assert(MeteorSchedule.startOf(rules, 0, Phase.Warning) == 150, "대기 → 예고 시작")
assert(MeteorSchedule.startOf(rules, 0, Phase.Shower) == 180, "대기 → 유성우 시작")
assert(MeteorSchedule.startOf(rules, 200, Phase.Idle) == 240, "유성우 → 끝")
assert(MeteorSchedule.startOf(rules, 200, Phase.Shower) == 200, "이미 유성우")
assert(MeteorSchedule.startOf(rules, 200, Phase.Warning) == 630, "유성우 중 → 다음 예고")
assert(MeteorSchedule.startOf(rules, 160, Phase.Idle) == 240, "예고 중 → 그 유성우 끝")
assert(
	MeteorSchedule.at(rules, MeteorSchedule.startOf(rules, 0, Phase.Warning)).Phase == Phase.Warning,
	"건너뛴 지점은 그 상태다"
)
