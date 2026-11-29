--!strict

-- HudModel 큰 가방 테스트 (Sprint 12 TC4·R4): 화면 가방 상한이 서버 판정과 같은 BagBonus를 쓰고, 안내 문구가 조건대로 보인다.
local Balance = require("../../shared/Config/Balance")
local Economy = require("../../shared/Util/Economy")
local HudModel = require("./HudModel")
local UiText = require("../../shared/Config/UiText")

local env: HudModel.Env = { Balance = Balance, Economy = Economy, Text = UiText }
local base = Economy.upgradeValue(Balance, "Capacity", 0) :: number

local function snapshot(count: number)
	return { Stardust = 0, Upgrades = {}, UnlockedZones = {}, Bag = { Beach = count } }
end

local plain = HudModel.build(env, snapshot(base))
assert(plain.BagCapacity == base and plain.BagFull, "패스 없음: 기본 상한에서 가득")
assert(plain.BagNoticeText == HudModel.Text.BagFull, "extras 없음: 기본 문구")

local big = HudModel.build(env, snapshot(base), { BagBonus = 20, BagHint = false })
assert(big.BagCapacity == base + 20 and not big.BagFull, "큰 가방: 상한 +20")
assert(big.BagText == `{base}/{base + 20}`, `큰 가방 문구 {big.BagText}`)

local hint = HudModel.build(env, snapshot(base), { BagBonus = 0, BagHint = true })
assert(
	hint.BagFull and string.find(hint.BagNoticeText, HudModel.Text.BigBagHint, 1, true),
	"가득 + 안내"
)

for _, bad in { -3, 0 / 0, math.huge, 2.5 } :: { any } do
	local model = HudModel.build(env, snapshot(0), { BagBonus = bad })
	assert(model.BagCapacity == base, `잘못된 BagBonus {bad}는 무시`)
end

-- 상점 Bag Capacity 줄도 큰 가방 칸을 더해 보인다 (평가 #4)
do
	local function capacityRow(model: any): any
		for _, row in model.Shop do
			if row.Axis == "Capacity" then
				return row
			end
		end
		return nil
	end
	local next = Economy.upgradeValue(Balance, "Capacity", 1) :: number
	local row = capacityRow(HudModel.build(env, snapshot(0), { BagBonus = 20 }))
	assert(
		string.find(row.EffectText, `{base + 20} → {next + 20}`, 1, true),
		`큰 가방 효과 문구 {row.EffectText}`
	)
	local plainRow = capacityRow(HudModel.build(env, snapshot(0)))
	assert(
		string.find(plainRow.EffectText, `{base} → {next}`, 1, true),
		`기본 효과 문구 {plainRow.EffectText}`
	)
end
