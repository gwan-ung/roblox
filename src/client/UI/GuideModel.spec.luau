--!strict

-- 첫 접속 안내 테스트 (Sprint 13 spec TC1~TC9, 계약 TC11·TC12). 실제 Balance, Economy, UiText를 쓴다.
local Balance = require("../../shared/Config/Balance")
local Economy = require("../../shared/Util/Economy")
local GuideModel = require("./GuideModel")
local UiText = require("../../shared/Config/UiText")

local env: GuideModel.Env = { Balance = Balance, Economy = Economy, Text = UiText }
local held = { Equipped = true }
local idle = { Equipped = false }

local function snap(overrides: { [string]: any }?): any
	local value: { [string]: any } = { Stardust = 0, Upgrades = {}, UnlockedZones = {}, Bag = {} }
	for key, item in (overrides or {}) :: { [string]: any } do
		value[key] = item
	end
	return value
end

local cheapest = GuideModel.cheapest(env) :: number
assert(cheapest == 10, `준비: 가장 싼 업그레이드 10 ({cheapest})`)

-- TC1 데이터 없음, 그물 안 듦 → 1단계
local first = GuideModel.build(env, snap(), idle)
assert(first.Step == 1 and first.Title == "Step 1/4" and first.Text == GuideModel.Text.Equip, "TC1")
assert(not first.Done and not first.ShowBeam and not first.PulseShop, "TC1 선·반짝임 없음")

-- TC2 그물 듦 → 2단계 0/10
local second = GuideModel.build(env, snap(), held)
assert(second.Step == 2 and second.Text == "Catch stardust shards: 0/10", `TC2 {second.Text}`)

-- TC3 가방 7 → 2단계 7/10 (그물을 안 들었어도)
local seven = GuideModel.build(env, snap({ Bag = { Beach = 7 } }), idle)
assert(seven.Step == 2 and seven.Text == "Catch stardust shards: 7/10", `TC3 {seven.Text}`)

-- TC4 해변 6 + 구름숲 4 → 3단계, 선
local ten = GuideModel.build(env, snap({ Bag = { Beach = 6, CloudForest = 4 } }), held)
assert(ten.Step == 3 and ten.Text == GuideModel.Text.Convert and ten.ShowBeam, "TC4")
assert(not ten.PulseShop, "TC4 반짝임 없음")
local nine = GuideModel.build(env, snap({ Bag = { Beach = 9 } }), held)
assert(nine.Step == 2 and nine.Text == "Catch stardust shards: 9/10", "TC4 경계 9는 2단계")

-- TC5 별가루 3 → 4단계, 남은 양 (가방이 차 있어도 별가루가 먼저)
local poor = GuideModel.build(env, snap({ Stardust = 3, Bag = { Beach = 12 } }), held)
assert(poor.Step == 4 and poor.PulseShop and not poor.ShowBeam, "TC5 4단계")
assert(poor.Text == "Earn 7 more Stardust, then open the Shop", `TC5 {poor.Text}`)

-- TC6 별가루 10 → 4단계, 상점
local rich = GuideModel.build(env, snap({ Stardust = 10 }), idle)
assert(rich.Step == 4 and rich.Text == GuideModel.Text.Shop, `TC6 {rich.Text}`)

-- TC7 업그레이드 하나 → 끝
local upgraded = GuideModel.build(env, snap({ Upgrades = { Radius = 1 }, Stardust = 5 }), held)
assert(upgraded.Done and upgraded.Step == 0 and upgraded.Text == "" and upgraded.Title == "", "TC7")
assert(not upgraded.ShowBeam and not upgraded.PulseShop, "TC7 선·반짝임 없음")
assert(
	not GuideModel.build(env, snap({ Upgrades = { Radius = 0 } }), held).Done,
	"TC7 레벨 0은 끝이 아니다"
)

-- TC8 업그레이드 없음 + 구름숲 해금 → 끝. 시작 구역만 해금은 끝이 아니다
assert(GuideModel.build(env, snap({ UnlockedZones = { CloudForest = true } }), idle).Done, "TC8")
assert(
	not GuideModel.build(env, snap({ UnlockedZones = { Beach = true } }), idle).Done,
	"TC8 시작 구역만"
)
assert(
	not GuideModel.build(env, snap({ UnlockedZones = { CloudForest = false } }), idle).Done,
	"TC8 false는 해금 아님"
)

-- TC9 잘못된 값 → 오류 없이 0으로 보고 규칙 적용
for _, bad in { -5, 0 / 0, math.huge, "x", true } :: { any } do
	local g = GuideModel.build(
		env,
		snap({ Stardust = bad, Bag = { Beach = bad }, Upgrades = { Radius = bad } }),
		idle
	)
	assert(g.Step == 1, `TC9 잘못된 값 {bad} → 1단계 ({g.Step})`)
end
for _, broken in { nil, "x", 5, {} } :: { any } do
	assert(GuideModel.build(env, broken, nil).Step == 1, `TC9 스냅샷 {broken}`)
end
assert(
	GuideModel.build(env, snap({ Bag = "x", Upgrades = "y", UnlockedZones = 3 }), held).Step == 2,
	"TC9 표가 아닌 필드"
)
assert(
	GuideModel.build(env, snap({ Bag = { Beach = 10.7 } }), idle).Step == 3,
	"TC9 소수는 내림"
)

-- TC11 끝 전이: 이번 접속에서 4단계 → 끝일 때만
assert(GuideModel.justFinished(rich, upgraded), "TC11 4단계 → 끝")
assert(not GuideModel.justFinished(nil, upgraded), "TC11 처음부터 끝")
assert(not GuideModel.justFinished(upgraded, upgraded), "TC11 끝 → 끝")
assert(not GuideModel.justFinished(first, second), "TC11 끝이 아님")

-- TC12 다음 목표
assert(
	GuideModel.finishText(env, snap()) == "All set! Next goal: unlock Cloud Forest",
	`TC12 구름숲 {GuideModel.finishText(env, snap())}`
)
assert(
	GuideModel.finishText(env, snap({ UnlockedZones = { CloudForest = true } }))
		== "All set! Next goal: unlock Aurora Plateau",
	"TC12 오로라 고원"
)
local all = {}
for zone in Balance.Zones do
	all[zone] = true
end
assert(
	GuideModel.finishText(env, snap({ UnlockedZones = all })) == "All set!",
	"TC12 모두 해금"
)
assert(
	GuideModel.finishText(env, nil) == "All set! Next goal: unlock Cloud Forest",
	"TC12 잘못된 스냅샷"
)

-- 평가 #3: 경계와 섞인 잘못된 값
local one = GuideModel.build(env, snap({ Stardust = 1 }), idle)
assert(
	one.Step == 4 and one.Text == "Earn 9 more Stardust, then open the Shop",
	`별가루 1: {one.Text}`
)
for _, bad in { -5, 0 / 0, math.huge, "x" } :: { any } do
	local mixed = GuideModel.build(env, snap({ Bag = { Beach = 10, CloudForest = bad } }), idle)
	assert(mixed.Step == 3, `섞인 잘못된 값 {bad}: 나머지 10개로 3단계 ({mixed.Step})`)
	local partial = GuideModel.build(env, snap({ Bag = { Beach = 4, CloudForest = bad } }), idle)
	assert(
		partial.Text == "Catch stardust shards: 4/10",
		`섞인 잘못된 값 {bad}: {partial.Text}`
	)
end
local fraction = GuideModel.build(env, snap({ Bag = { Beach = 9.5 } }), idle)
assert(fraction.Text == "Catch stardust shards: 9/10", `소수 문구 {fraction.Text}`)

-- 2차 평가 #3: 해금 값은 true만 해금이다(1, "yes"는 아님)
for _, truthy in { 1, "yes" } :: { any } do
	local zones = { CloudForest = truthy }
	assert(
		not GuideModel.build(env, snap({ UnlockedZones = zones }), idle).Done,
		`해금 값 {truthy}는 끝이 아니다`
	)
	assert(
		GuideModel.finishText(env, snap({ UnlockedZones = zones }))
			== "All set! Next goal: unlock Cloud Forest",
		`해금 값 {truthy}: 다음 목표는 구름숲`
	)
end
