--!strict

-- 숨은 보너스 구역 테스트 (Sprint 9, spec 테스트 케이스 1~5, 계약 K1). 실제 Balance, Economy, Collect, WorldLayout을 쓴다.
local Balance = require("../../shared/Config/Balance")
local BonusRules = require("./BonusRules")
local Collect = require("../../shared/Util/Collect")
local Economy = require("../../shared/Util/Economy")
local PlayerActions = require("./PlayerActions")
local ProfileSchema = require("../Data/ProfileSchema")
local WorldLayout = require("../../shared/Config/WorldLayout")

local Reason = BonusRules.Reason
local COOLDOWN = Balance.Bonus.Cooldown
local env: PlayerActions.Env =
	{ Balance = Balance, Layout = WorldLayout, Economy = Economy, Collect = Collect }

local function data(unlocked: { [string]: boolean }?, bonus: { [string]: any }?): any
	local value = ProfileSchema.defaults() :: any
	value.UnlockedZones = unlocked or {}
	value.Bonus = bonus or {}
	return value
end

local function check(current: any, zone: any, now: any, inside: boolean?)
	return BonusRules.check(Balance, Economy, current, zone, now, inside == true)
end

-- TC1: 사용 가능 여부
do
	local first = check(data(), "Beach", 1000)
	assert(first.Ok and first.FirstFind, "TC1 첫 사용")

	local used = data(nil, { Beach = { Found = true, LastUsedAt = 1000 } })
	local soon = check(used, "Beach", 1000 + COOLDOWN - 1)
	assert(
		not soon.Ok and soon.Reason == Reason.Recharging and soon.Remaining == 1,
		"TC1 1초 남음"
	)
	local again = check(used, "Beach", 1000 + COOLDOWN)
	assert(again.Ok and not again.FirstFind, "TC1 재사용 가능, 첫 발견 아님")

	local locked = check(data(), "CloudForest", 1000)
	assert(not locked.Ok and locked.Reason == Reason.Unreachable, "TC1 도달할 수 없는 구역")
	local skipped = check(data({ AuroraPlateau = true }), "AuroraPlateau", 1000)
	assert(skipped.Reason == Reason.Unreachable, "TC1 순서에 어긋난 해금은 도달 불가")
	assert(check(data({ CloudForest = true }), "CloudForest", 1000).Ok, "TC1 해금한 구역")

	local inside = check(data(), "Beach", 1000, true)
	assert(not inside.Ok and inside.Reason == Reason.AlreadyInside, "TC1 이미 섬 안")

	for _, badTime in { -1, 0 / 0, math.huge, "1000", 999 } :: { any } do
		local result = check(used, "Beach", badTime)
		assert(
			not result.Ok and result.Reason == Reason.Recharging and result.Remaining ~= nil,
			`TC1 이상한 시각 {badTime}`
		)
	end
	for _, badZone in { "Nebula", "", 5, nil } :: { any } do
		assert(
			check(data(), badZone, 1000).Reason == Reason.InvalidZone,
			`TC1 잘못된 구역 {badZone}`
		)
	end
end

-- TC2: 보상
do
	local expected: { [string]: { number } } =
		{ Beach = { 100, 3 }, CloudForest = { 400, 12 }, AuroraPlateau = { 1200, 36 } }
	for zone, values in expected do
		assert(BonusRules.discoveryReward(Balance, zone) == values[1], `TC2 {zone} 첫 발견`)
		assert(BonusRules.starReward(Balance, zone) == values[2], `TC2 {zone} 별`)
		assert(values[2] * Balance.Bonus.Count == values[2] * 30, `TC2 {zone} 30개`)
	end
	local before = data()
	local after, reward = BonusRules.enter(Balance, before, "Beach", 5000, true)
	assert(reward == 100 and after.Stardust == 100, "TC2 첫 발견 보상 저장")
	assert(after.Bonus.Beach.Found and after.Bonus.Beach.LastUsedAt == 5000, "TC2 기록")
	assert(before.Stardust == 0 and before.Bonus.Beach == nil, "TC2 입력은 그대로")
	local later, again = BonusRules.enter(Balance, after, "Beach", 7000, false)
	assert(
		again == 0 and later.Stardust == 100 and later.Bonus.Beach.LastUsedAt == 7000,
		"TC2 재사용은 보상 없음"
	)
end

-- TC3: 별 배치
do
	local area = WorldLayout.BonusIsland.SpawnArea
	local value = 0
	local shards = BonusRules.layout(Balance, area, "Beach", 30, "p1", function(): number
		value = (value + 0.37) % 1
		return value
	end)
	assert(#shards == 30, `TC3 개수 {#shards}`)
	local ids = {}
	for _, shard in shards do
		assert(not ids[shard.Id], "TC3 Id 중복")
		ids[shard.Id] = true
		for _, axis in { "X", "Z" } do
			assert(
				math.abs((shard.Position :: any)[axis] - (area.Center :: any)[axis])
					<= (area.Size :: any)[axis] / 2,
				"TC3 스폰 영역 안"
			)
		end
		assert(shard.Zone == "Beach", "TC3 구역")
	end
	for _, bad in { 0, -3, 0 / 0, "5" } :: { any } do
		assert(
			#BonusRules.layout(Balance, area, "Beach", bad, "x", math.random) == 30,
			`TC3 잘못된 개수 {bad}`
		)
	end
end

-- TC4, K1: 섬 휘두르기는 자기 보너스 별만 잡고, 가방이 가득 차도 잡히며, 별가루가 즉시 오른다
do
	local current = data()
	current.Bag = { Beach = 20 } -- 가방 가득
	local mine = {
		{ Id = "p1-1", Position = { X = 1, Y = 0, Z = 0 }, Zone = "Beach" },
		{ Id = "p1-2", Position = { X = 2, Y = 0, Z = 0 }, Zone = "Beach" },
	}
	local shared = { { Id = "shard-1", Position = { X = 0.5, Y = 0, Z = 0 }, Zone = "Beach" } }
	local outcome = PlayerActions.swing(env, current, {
		Now = 100,
		LastSwingAt = nil,
		Origin = { X = 0, Y = 0, Z = 0 },
		Shards = shared,
		Bonus = { Zone = "Beach", Reward = 3, Shards = mine },
	})
	assert(outcome.Code == PlayerActions.Code.Ok, `TC4 {outcome.Code}`)
	assert(table.concat(outcome.Claim :: { string }, ",") == "p1-1,p1-2", "TC4 자기 별만")
	assert(
		outcome.Data and outcome.Data.Stardust == 6 and outcome.Earned == 6,
		"TC4 즉시 별가루"
	)
	assert(outcome.Data and outcome.Data.Bag.Beach == 20, "TC4 가방 그대로")
	-- 섬 세션이 없으면 보너스 별 Id를 넣어도 잡히지 않는다
	local plain = PlayerActions.swing(env, data(), {
		Now = 100,
		LastSwingAt = nil,
		Origin = { X = 0, Y = 0, Z = 0 },
		Shards = shared,
	})
	assert(
		plain.Claim and table.concat(plain.Claim, ",") == "shard-1",
		"K1 세션 없으면 공유 조각만"
	)
	-- 쿨다운은 같다
	local tooSoon = PlayerActions.swing(env, current, {
		Now = 100.1,
		LastSwingAt = 100,
		Origin = { X = 0, Y = 0, Z = 0 },
		Shards = {},
		Bonus = { Zone = "Beach", Reward = 3, Shards = mine },
	})
	assert(tooSoon.Code == PlayerActions.Code.Cooldown, "TC4 쿨다운 공유")
end

-- TC5: 저장 데이터
do
	local old = { Version = 1, Stardust = 3, Upgrades = {}, UnlockedZones = {}, Bag = {} }
	local loaded = ProfileSchema.validate(Balance, old) :: any
	assert(loaded and next(loaded.Bonus) == nil, "TC5 Bonus 없는 기존 프로필")
	local withBonus = table.clone(old) :: any
	withBonus.Bonus = { Beach = { Found = true, LastUsedAt = 1700000000, Extra = 5 } }
	local kept = ProfileSchema.validate(Balance, withBonus) :: any
	assert(
		kept and kept.Bonus.Beach.LastUsedAt == 1700000000 and kept.Bonus.Beach.Extra == nil,
		"TC5 저장"
	)
	for _, bad in
		{
			{ Beach = { Found = true, LastUsedAt = -1 } },
			{ Nebula = { Found = true, LastUsedAt = 1 } },
			{ Beach = { Found = "yes", LastUsedAt = 1 } },
			{ Beach = 5 },
			"x",
		} :: { any }
	do
		local record = table.clone(old) :: any
		record.Bonus = bad
		assert(ProfileSchema.validate(Balance, record) == nil, "TC5 잘못된 Bonus 거부")
	end
	-- 휘두르기·환전으로 데이터를 바꿔도 Bonus 기록이 남는다
	local current = data(nil, { Beach = { Found = true, LastUsedAt = 1 } })
	local swung = PlayerActions.swing(env, current, {
		Now = 100,
		LastSwingAt = nil,
		Origin = { X = 0, Y = 0, Z = 0 },
		Shards = { { Id = "s", Position = { X = 0, Y = 0, Z = 0 }, Zone = "Beach" } },
	})
	assert(swung.Data and swung.Data.Bonus.Beach.Found, "TC5 휘두르기 뒤에도 기록 유지")
end

-- 평가 #2: 순수 규칙 모듈의 사유 코드가 공용 표(BonusNames)와 같다
do
	local BonusNames = require("../../shared/Config/BonusNames")
	assert(Reason.Recharging == BonusNames.Reason.Recharging, "Recharging 코드")
	assert(Reason.Unreachable == BonusNames.Reason.Unreachable, "Unreachable 코드")
	assert(Reason.AlreadyInside == BonusNames.Reason.AlreadyInside, "AlreadyInside 코드")
	assert(
		BonusNames.ServerReach > BonusNames.PromptDistance,
		"서버 확인 거리 > 프롬프트 거리"
	)
	assert(
		BonusNames.RevealDistance > BonusNames.ServerReach,
		"반짝이 거리 > 서버 확인 거리"
	)
end

-- 평가 #6: Found=false 기록은 첫 발견으로 본다, 구름숲 섬 휘두르기도 그 구역 별만 잡는다
do
	local odd = data(nil, { Beach = { Found = false, LastUsedAt = 999 } })
	local result = check(odd, "Beach", 1000)
	assert(result.Ok and result.FirstFind, "#6 Found=false는 첫 발견")
	local current = data({ CloudForest = true })
	local mine = { { Id = "c-1", Position = { X = 1, Y = 0, Z = 0 }, Zone = "CloudForest" } }
	local outcome = PlayerActions.swing(env, current, {
		Now = 100,
		LastSwingAt = nil,
		Origin = { X = 0, Y = 0, Z = 0 },
		Shards = {},
		Bonus = { Zone = "CloudForest", Reward = 12, Shards = mine },
	})
	assert(
		outcome.Earned == 12 and outcome.Data and outcome.Data.Stardust == 12,
		"#6 구름숲 섬"
	)
end
