--!strict

-- HudModel 테스트: 계약 V1~V9 (.claude/harness/plan.md). 실제 Balance와 Economy를 쓴다.
local Balance = require("../../shared/Config/Balance")
local Economy = require("../../shared/Util/Economy")
local HudModel = require("./HudModel")
local UiText = require("../../shared/Config/UiText")

local env: HudModel.Env = { Balance = Balance, Economy = Economy, Text = UiText }

local function snapshot(overrides: { [string]: any }?): any
	local value: { [string]: any } = { Stardust = 0, Upgrades = {}, UnlockedZones = {}, Bag = {} }
	if overrides then
		for key, item in overrides do
			value[key] = item
		end
	end
	return value
end

local function row(model: HudModel.Model, axis: string): HudModel.ShopRow
	for _, item in model.Shop do
		if item.Axis == axis then
			return item
		end
	end
	error(`row {axis} not found`)
end

-- V1: 첫 접속
do
	local model = HudModel.build(env, snapshot())
	assert(model.StardustText == "0" and model.BagText == "0/20" and not model.BagFull, "V1")
end

-- V2: 가방 가득
do
	local model = HudModel.build(env, snapshot({ Bag = { Beach = 15, CloudForest = 5 } }))
	assert(model.BagText == "20/20" and model.BagFull, `V2 {model.BagText}`)
end

-- V3: 용량 Lv1
do
	local model =
		HudModel.build(env, snapshot({ Upgrades = { Capacity = 1 }, Bag = { Beach = 25 } }))
	assert(model.BagText == "25/30" and not model.BagFull, `V3 {model.BagText}`)
end

-- V4: 숫자 표시
for value, expected in
	{
		[0] = "0",
		[9] = "9",
		[1234] = "1,234",
		[1234567] = "1,234,567",
		[1e12] = "1,000,000,000,000",
	}
do
	assert(HudModel.formatNumber(value) == expected, `V4 {value}: {HudModel.formatNumber(value)}`)
end
assert(HudModel.formatNumber(999) == "999" and HudModel.formatNumber(1000) == "1,000", "V4 경계")
assert(
	HudModel.formatNumber(12.7) == "12" and HudModel.formatNumber(-5) == "0",
	"V4 소수와 음수"
)
assert(
	HudModel.formatNumber(0 / 0) == "0" and HudModel.formatNumber("7") == "0",
	"V4 NaN과 문자열"
)

-- V5: 상점 4줄, 첫 접속
do
	local model = HudModel.build(env, snapshot())
	local axes = {}
	for _, item in model.Shop do
		table.insert(axes, item.Axis)
	end
	assert(table.concat(axes, ",") == "Radius,Cooldown,Catch,Capacity", "V5 순서")
	local radius = row(model, "Radius")
	assert(radius.Level == 0 and radius.Cost == 10 and not radius.CanBuy, "V5 Radius")
	assert(radius.EffectText == "6 studs → 7 studs", `V5 효과 {radius.EffectText}`)
	assert(
		row(model, "Cooldown").EffectText == "1.00s → 0.93s",
		`V5 쿨다운 {row(model, "Cooldown").EffectText}`
	)
	assert(
		row(model, "Catch").EffectText == "2 → 3"
			and row(model, "Capacity").EffectText == "20 → 30",
		"V5 개수·용량"
	)
	assert(radius.CostText == "10 Stardust", `V5 가격 문구 {radius.CostText}`)
end

-- V6: 별가루 10이면 Radius 구매 가능, 9면 불가
assert(row(HudModel.build(env, snapshot({ Stardust = 10 })), "Radius").CanBuy, "V6 10")
assert(not row(HudModel.build(env, snapshot({ Stardust = 9 })), "Radius").CanBuy, "V6 9")

-- V7: 최대 레벨
do
	local catch =
		row(HudModel.build(env, snapshot({ Stardust = 1e9, Upgrades = { Catch = 8 } })), "Catch")
	assert(catch.IsMax and catch.Cost == nil and not catch.CanBuy, "V7 MAX")
	assert(
		catch.CostText == "MAX" and catch.EffectText == "10 (MAX)",
		`V7 문구 {catch.EffectText}`
	)
end

-- V8: 해금 프롬프트
do
	local poor = HudModel.build(env, snapshot({ Stardust = 100 })).Unlock
	assert(poor.Visible and poor.Zone == "CloudForest" and not poor.Affordable, "V8 부족")
	assert(poor.Text == "Unlock Cloud Forest — 300 Stardust", `V8 문구 {poor.Text}`)
	assert(poor.HintText == "Need 200 more Stardust", `V8 힌트 {poor.HintText}`)
	local ready = HudModel.build(env, snapshot({ Stardust = 300 })).Unlock
	assert(ready.Visible and ready.Affordable, "V8 가능")
	local done = HudModel.build(env, snapshot({ UnlockedZones = { CloudForest = true } })).Unlock
	assert(not done.Visible, "V8 해금됨")
end

-- V9: 잘못된 스냅샷
local broken: { any } = {
	nil,
	"text",
	{},
	{ Stardust = "100" },
	{ Stardust = -5, Bag = "x" },
	{ Upgrades = { Radius = "3", Speed = 2 }, Bag = { Beach = -1, Nebula = 4 } },
	{ Stardust = 0 / 0, UnlockedZones = { CloudForest = 1 } },
}
for index = 1, 7 do
	local ok, model = pcall(HudModel.build, env, broken[index])
	assert(ok, `V9 #{index} 오류: {model}`)
	assert(
		model.StardustText == "0" and model.BagText == "0/20",
		`V9 #{index} {model.StardustText} {model.BagText}`
	)
	assert(row(model, "Radius").Level == 0 and model.Unlock.Visible, `V9 #{index} 기본값`)
end

-- 저장된 레벨이 최대를 넘어도(밸런스 변경) 오류 없이 MAX
assert(
	row(HudModel.build(env, snapshot({ Upgrades = { Catch = 99 } })), "Catch").IsMax,
	"최대 초과 레벨"
)

-- 알림 문구
do
	local gain = HudModel.notice("Swing", "Ok", 2)
	assert(gain and gain.Text == "+2" and gain.Kind == "gain", "알림 수집")
	assert(HudModel.notice("Swing", "Ok", 0) == nil, "알림 0개 수집은 없음")
	local convert = HudModel.notice("Convert", "Ok", 1500)
	assert(convert and convert.Text == "+1,500 Stardust", "알림 환전")
	local full = HudModel.notice("Swing", "BagFull", nil)
	assert(
		full and full.Text == HudModel.Text.BagFull and full.Kind == "warn",
		"알림 가방 가득"
	)
	assert(
		HudModel.notice("Swing", "Cooldown", nil) == nil
			and HudModel.notice("Swing", "NothingInRange", nil) == nil,
		"조용한 결과"
	)
	local unknown = HudModel.notice("BuyUpgrade", "SaveRejected", nil)
	assert(unknown and unknown.Kind == "error", "모르는 실패")
	assert(
		HudModel.notice("Swing", 5, nil) == nil and HudModel.notice(nil, nil, nil) == nil,
		"잘못된 인자"
	)
end

-- 1차 평가 #4: 알림 문구 매핑을 코드마다 고정한다 (U5, U7의 문구)
do
	local expected: { [string]: string } = {
		InsufficientFunds = "Not enough Stardust",
		NotAtObservatory = "Stand inside the Observatory to convert",
		MaxLevel = "Already at max level",
		EmptyBag = "Your bag is empty",
		AlreadyUnlocked = "Already unlocked",
	}
	for code, text in expected do
		local notice = HudModel.notice("BuyUpgrade", code, nil)
		assert(notice and notice.Text == text, `알림 {code}: {notice and notice.Text}`)
	end
	local bought = HudModel.notice("BuyUpgrade", "Ok", nil)
	assert(
		bought and bought.Text == "Upgrade purchased!" and bought.Kind == "info",
		"알림 구매 성공"
	)
	local unlocked = HudModel.notice("UnlockZone", "Ok", nil)
	assert(
		unlocked and unlocked.Text == "New zone unlocked!" and unlocked.Kind == "info",
		"알림 해금 성공"
	)
	assert(HudModel.notice("Swing", "NoCharacter", nil) == nil, "캐릭터 없음은 조용히")
end

-- 1차 평가 #4, #8: 최대 레벨을 넘은 저장 값은 상한으로 보여주고, 용량도 상한 레벨로 계산한다
do
	local over = HudModel.build(
		env,
		snapshot({ Upgrades = { Catch = 99, Capacity = 99 }, Bag = { Beach = 230 } })
	)
	local catch = row(over, "Catch")
	assert(
		catch.Level == 8 and catch.EffectText == "10 (MAX)",
		`초과 레벨 {catch.Level} {catch.EffectText}`
	)
	assert(
		over.BagCapacity == 220 and over.BagText == "230/220" and over.BagFull,
		`초과 용량 {over.BagText}`
	)
end

-- 1차 평가 #4: 가방의 소수·음수 값은 버리고 나머지만 센다
do
	local fraction = HudModel.build(env, snapshot({ Bag = { Beach = 2.5, CloudForest = 3 } }))
	assert(
		fraction.BagCount == 3 and fraction.BagText == "3/20",
		`소수 가방 {fraction.BagText}`
	)
	local negative = HudModel.build(env, snapshot({ Bag = { Beach = -1, CloudForest = 21 } }))
	assert(negative.BagCount == 21 and negative.BagFull, `음수 가방 {negative.BagText}`)
	local nan = HudModel.build(env, snapshot({ Stardust = 0 / 0, Bag = { Beach = 0 / 0 } }))
	assert(nan.Stardust == 0 and nan.BagCount == 0, "NaN 값")
end

-- 1차 평가 #7: 프롬프트 문구는 "Unlock"을 되풀이하지 않고 구역 표시 이름을 쓴다
do
	local unlock = HudModel.build(env, snapshot({ Stardust = 100 })).Unlock
	assert(
		unlock.PromptText == "Cloud Forest — 300 Stardust · Need 200 more Stardust",
		`프롬프트 문구 {unlock.PromptText}`
	)
	assert(
		not string.find(unlock.PromptText, "Unlock", 1, true),
		"프롬프트 문구에 Unlock 중복 없음"
	)
	assert(not string.find(unlock.PromptText, "CloudForest", 1, true), "내부 ID 노출 없음")
end
