--!strict

-- 구역 해금 순서 테스트 (Sprint 8, spec 테스트 케이스 1·2·5·6, 계약 K1·K2). 실제 Balance, Economy를 쓴다.
local Balance = require("../../shared/Config/Balance")
local Collect = require("../../shared/Util/Collect")
local Economy = require("../../shared/Util/Economy")
local PlayerActions = require("./PlayerActions")
local ProfileSchema = require("../Data/ProfileSchema")
local WorldLayout = require("../../shared/Config/WorldLayout")

local Reason = Economy.Reason
local env: PlayerActions.Env =
	{ Balance = Balance, Layout = WorldLayout, Economy = Economy, Collect = Collect }

local function state(stardust: number, unlocked: { [string]: boolean }): Economy.State
	return { Stardust = stardust, Upgrades = {}, UnlockedZones = unlocked }
end

-- 순서 목록
assert(
	table.concat(Economy.zoneOrder(Balance), ",") == "Beach,CloudForest,AuroraPlateau",
	"zoneOrder"
)

-- TC2: 진행 단계와 다음 해금 구역
local cases: { { any } } = {
	{ {}, 1, "CloudForest" },
	{ { CloudForest = true }, 2, "AuroraPlateau" },
	{ { CloudForest = true, AuroraPlateau = true }, 3, nil },
	{ { AuroraPlateau = true }, 1, "CloudForest" }, -- 순서에 어긋난 저장 데이터 (K2)
	{ { CloudForest = false, AuroraPlateau = true }, 1, "CloudForest" },
}
for index, case in cases do
	local level = Economy.progress(Balance, case[1])
	assert(level == case[2], `TC2 #{index} 단계 {level}`)
	assert(Economy.nextLockedZone(Balance, case[1]) == case[3], `TC2/TC3 #{index} 다음 구역`)
end

-- TC1: 해금 순서
do
	local result, reason = Economy.unlockZone(Balance, state(10000, {}), "AuroraPlateau")
	assert(result == nil and reason == Reason.PreviousZoneLocked, `TC1 건너뛰기 {reason}`)

	local unlocked =
		Economy.unlockZone(Balance, state(3000, { CloudForest = true }), "AuroraPlateau")
	assert(
		unlocked and unlocked.Stardust == 500 and unlocked.UnlockedZones.AuroraPlateau,
		"TC1 순서대로"
	)

	local first = Economy.unlockZone(Balance, state(300, {}), "CloudForest")
	assert(first and first.Stardust == 0, "TC1 구름숲은 그대로")

	local _, beach = Economy.unlockZone(Balance, state(10000, {}), "Beach")
	assert(beach == Reason.AlreadyUnlocked, "TC1 해변")

	local _, poor =
		Economy.unlockZone(Balance, state(2499, { CloudForest = true }), "AuroraPlateau")
	assert(poor == Reason.InsufficientFunds, "TC1 돈 부족")

	for _, bad in { "Nebula", "", string.rep("A", 5000), 5, nil } :: { any } do
		local _, why = Economy.unlockZone(Balance, state(10000, {}), bad)
		assert(why == Reason.InvalidZone, `TC1 잘못된 구역 {why}`)
	end
end

-- K2: 오로라 플래그만 있던 플레이어가 구름숲을 해금하면 단계 3, 오로라 재요청은 AlreadyUnlocked
do
	local after = Economy.unlockZone(Balance, state(300, { AuroraPlateau = true }), "CloudForest")
	assert(after and Economy.progress(Balance, after.UnlockedZones) == 3, "K2 단계 3")
	local _, again =
		Economy.unlockZone(Balance, state(10000, { AuroraPlateau = true }), "AuroraPlateau")
	assert(again == Reason.AlreadyUnlocked, "K2 이미 해금")
end

-- K1: PlayerActions 경로에서도 거부되고 별가루가 그대로다 (10번)
do
	local data = ProfileSchema.defaults() :: any
	data.Stardust = 10000
	for _ = 1, 10 do
		local outcome = PlayerActions.unlockZone(env, data, "AuroraPlateau")
		assert(outcome.Code == Reason.PreviousZoneLocked and outcome.Data == nil, "K1 거부")
	end
	assert(data.Stardust == 10000, "K1 별가루 그대로")
end

-- TC5: 오로라 2 + 오로라 유성 1 = 24 + 60 = 84
do
	local converted = Economy.convert(Balance, { AuroraPlateau = 2, AuroraPlateauMeteor = 1 })
	assert(converted and converted.Earned == 84, `TC5 {converted and converted.Earned}`)
end

-- TC6: 새 구역 키 저장, 기존 프로필 그대로
do
	local raw = {
		Version = 1,
		Stardust = 5,
		Upgrades = {},
		UnlockedZones = { CloudForest = true, AuroraPlateau = true },
		Bag = { AuroraPlateau = 3, AuroraPlateauMeteor = 1 },
	}
	local loaded = ProfileSchema.validate(Balance, raw) :: any
	assert(
		loaded and loaded.UnlockedZones.AuroraPlateau and loaded.Bag.AuroraPlateauMeteor == 1,
		"TC6 새 키"
	)
	local old = ProfileSchema.validate(Balance, {
		Version = 1,
		Stardust = 1,
		Upgrades = {},
		UnlockedZones = { CloudForest = true },
		Bag = { Beach = 2 },
	}) :: any
	assert(
		old and old.Bag.Beach == 2 and old.UnlockedZones.AuroraPlateau == nil,
		"TC6 기존 프로필"
	)
end

-- 평가 #4: 수집 허용도 진행 단계 기준이다. 오로라 플래그만 있는 플레이어는 오로라 조각을 잡지 못한다
do
	local data = ProfileSchema.defaults() :: any
	data.UnlockedZones = { AuroraPlateau = true }
	local shard = { Id = "a1", Position = { X = 0, Y = 0, Z = 0 }, Zone = "AuroraPlateau" }
	local swing = function(current: any)
		return PlayerActions.swing(env, current, {
			Now = 100,
			LastSwingAt = nil,
			Origin = { X = 0, Y = 0, Z = 0 },
			Shards = { shard },
		})
	end
	assert(
		swing(data).Code == PlayerActions.Code.NothingInRange,
		"#4 순서에 어긋난 해금은 수집 불가"
	)
	data.UnlockedZones = { CloudForest = true, AuroraPlateau = true }
	assert(swing(data).Code == PlayerActions.Code.Ok, "#4 순서대로 해금하면 수집")
end
