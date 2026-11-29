--!strict

-- ShowerModel 테스트 (Sprint 7 계약 10번): 타이머 문구, 경계, 전환 알림.
local Balance = require("../../shared/Config/Balance")
local ShowerModel = require("./ShowerModel")

local rules = Balance.Shower
local Phase = ShowerModel.Phase

-- m:ss, 올림
local clocks: { { any } } = {
	{ 0, "0:00" },
	{ 0.01, "0:01" },
	{ 59.9, "1:00" },
	{ 60, "1:00" },
	{ 61, "1:01" },
	{ 180, "3:00" },
	{ -5, "0:00" },
	{ 0 / 0, "0:00" },
	{ "10", "0:00" },
}
for _, row in clocks do
	local text = ShowerModel.clock(row[1])
	assert(text == row[2], `clock {row[1]}: {text}`)
end
assert(ShowerModel.clock(math.huge) == "1440:00", "inf는 하루로 자른다")

-- 대기: 예고 전까지 남은 150초 + 예고 30초 = 유성우까지 3:00
assert(ShowerModel.timerText(rules, Phase.Idle, 150) == "Next meteor shower 3:00", "대기 문구")
assert(
	ShowerModel.timerText(rules, Phase.Warning, 29.5) == "Next meteor shower 0:30",
	"예고 문구"
)
assert(ShowerModel.timerText(rules, Phase.Shower, 60) == "Meteor shower! 1:00", "유성우 문구")
assert(ShowerModel.timerText(rules, Phase.Shower, -1) == "Meteor shower! 0:00", "유성우 음수")
assert(
	ShowerModel.timerText(rules, "Bogus", 10) == "Next meteor shower 0:40",
	"모르는 상태는 대기"
)
assert(ShowerModel.timerText(rules, nil, 0 / 0) == "Next meteor shower 0:30", "NaN 남은 시간")

-- 알림: 전환 때만
assert(
	ShowerModel.notice(rules, nil, Phase.Shower) == nil,
	"처음 받은 상태는 알리지 않는다"
)
assert(ShowerModel.notice(rules, Phase.Idle, Phase.Idle) == nil, "같은 상태")
local warning = ShowerModel.notice(rules, Phase.Idle, Phase.Warning)
assert(
	warning
		and warning.Text == "Meteor shower in 30s — empty your bag!"
		and warning.Kind == "warn",
	"예고 알림"
)
local started = ShowerModel.notice(rules, Phase.Warning, Phase.Shower)
assert(started and started.Text == "Meteor shower!", "시작 알림")
local ended = ShowerModel.notice(rules, Phase.Shower, Phase.Idle)
assert(ended and ended.Text == "The meteor shower has ended", "종료 알림")
assert(
	ShowerModel.notice(rules, Phase.Warning, Phase.Idle) == nil,
	"예고에서 대기로(건너뛰기)는 종료 알림이 아니다"
)
-- 예고 없이 바로 유성우(디버그 건너뛰기)여도 시작 알림
local direct = ShowerModel.notice(rules, Phase.Idle, Phase.Shower)
assert(direct and direct.Text == "Meteor shower!", "바로 시작")

-- Sprint 11 (tech-debt #17): Phase 값은 서버·클라이언트 약속 값(ShowerNames)과 같다
do
	local ShowerNames = require("../../shared/Config/ShowerNames")
	for key, value in ShowerNames.Phase :: any do
		assert(
			(ShowerModel.Phase :: any)[key] == value,
			`ShowerModel.Phase.{key}는 ShowerNames와 같다`
		)
	end
	for key in ShowerModel.Phase :: any do
		assert((ShowerNames.Phase :: any)[key] ~= nil, `ShowerNames.Phase에 {key}가 있다`)
	end
	assert(
		ShowerModel.Text.Shower == ShowerModel.Text.Started,
		"유성우 문구는 한 번만 정의"
	)
end
