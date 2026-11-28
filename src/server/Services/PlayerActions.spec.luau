--!strict

-- PlayerActions 테스트: 계약 A1~A14 (.claude/harness/plan.md). 실제 Balance, WorldLayout, Economy, Collect를 쓴다.
local Balance = require("../../shared/Config/Balance")
local Collect = require("../../shared/Util/Collect")
local Economy = require("../../shared/Util/Economy")
local PlayerActions = require("./PlayerActions")
local ProfileSchema = require("../Data/ProfileSchema")
local WorldLayout = require("../../shared/Config/WorldLayout")

local Code = PlayerActions.Code
local env: PlayerActions.Env =
	{ Balance = Balance, Layout = WorldLayout, Economy = Economy, Collect = Collect }
local ORIGIN = { X = 0, Y = 0, Z = 0 }

local function data(overrides: { [string]: any }?): PlayerActions.Data
	local value = ProfileSchema.defaults() :: any
	if overrides then
		for key, item in overrides do
			value[key] = item
		end
	end
	return value
end

local function shard(id: string, x: number, zone: string?): PlayerActions.Shard
	return { Id = id, Position = { X = x, Y = 0, Z = 0 }, Zone = zone or "Beach" }
end

local function swing(
	current: PlayerActions.Data?,
	shards: { PlayerActions.Shard },
	extra: { [string]: any }?
)
	local context: any = { Now = 100, LastSwingAt = nil, Origin = ORIGIN, Shards = shards }
	if extra then
		for key, item in extra do
			context[key] = item
		end
	end
	return PlayerActions.swing(env, current, context)
end

local function joined(list: { string }?): string
	return if list then table.concat(list, ",") else ""
end

local five = { shard("e", 5), shard("a", 1), shard("d", 4), shard("b", 2), shard("c", 3) }

-- A1: Lv0 최대 개수 2 (spec T2)
do
	local current = data()
	local outcome = swing(current, five)
	assert(outcome.Code == Code.Ok and joined(outcome.Claim) == "a,b", `A1 {outcome.Code}`)
	assert(outcome.Data and outcome.Data.Bag.Beach == 2, "A1 가방 +2")
	assert(next(current.Bag) == nil, "A1 입력 불변")
end

-- A2: 가방 19/20 (T3)
do
	local outcome =
		swing(data({ Bag = { Beach = 19 } }), { shard("x", 3), shard("y", 1), shard("z", 2) })
	assert(outcome.Code == Code.Ok and joined(outcome.Claim) == "y", "A2 1개만")
	assert(outcome.Data and outcome.Data.Bag.Beach == 20, "A2 가방 20")
end

-- A3: 가방 가득 (T4)
do
	local outcome = swing(data({ Bag = { Beach = 20 } }), five)
	assert(outcome.Code == Code.BagFull and outcome.Data == nil and outcome.Claim == nil, "A3")
	assert(outcome.SwingAccepted == true, "A3 쿨다운 소모")
end

-- A4, A5: 쿨다운 (T5)
do
	local tooSoon = swing(data(), five, { LastSwingAt = 99.5 })
	assert(
		tooSoon.Code == Code.Cooldown and tooSoon.Data == nil and not tooSoon.SwingAccepted,
		"A4"
	)
	assert(swing(data(), five, { LastSwingAt = 99 }).Code == Code.Ok, "A4 1초 뒤 허용")
	assert(swing(data(), five).Code == Code.Ok, "A5 첫 휘두르기")
end

-- A6: 미해금 구름숲 조각은 수거하지 않는다 (T12)
do
	local mixed = { shard("cloud", 0.5, "CloudForest"), shard("beach", 3) }
	local outcome = swing(data(), mixed)
	assert(joined(outcome.Claim) == "beach", `A6 {joined(outcome.Claim)}`)
	local onlyCloud = swing(data(), { shard("cloud", 0.5, "CloudForest") })
	assert(onlyCloud.Code == Code.NothingInRange and onlyCloud.Data == nil, "A6 구름숲만")
end

-- A7, A8, A9: 환전과 관측소 경계
do
	local obs = WorldLayout.Observatory
	local inside = { X = obs.Center.X, Y = obs.Center.Y, Z = obs.Center.Z }
	local bag = data({ Bag = { Beach = 10, CloudForest = 5 } })
	local outside = PlayerActions.convert(env, bag, ORIGIN)
	assert(outside.Code == Code.NotAtObservatory and outside.Data == nil, "A7 관측소 밖")
	local converted = PlayerActions.convert(env, bag, inside)
	assert(converted.Code == Code.Ok and converted.Data, "A8 성공")
	assert(
		converted.Data.Stardust == 30 and next(converted.Data.Bag) == nil,
		"A8 +30, 가방 비움"
	)
	assert(bag.Bag.Beach == 10, "A8 입력 불변")
	local edge = obs.Center.X + obs.Size.X / 2
	local near = { X = edge + 1.9, Y = inside.Y, Z = inside.Z }
	local far = { X = edge + 2.1, Y = inside.Y, Z = inside.Z }
	assert(PlayerActions.convert(env, bag, near).Code == Code.Ok, "A9 1.9 studs는 안")
	assert(
		PlayerActions.convert(env, bag, far).Code == Code.NotAtObservatory,
		"A9 2.1 studs는 밖"
	)
	assert(PlayerActions.convert(env, data(), inside).Code == Code.EmptyBag, "빈 가방 환전")
	assert(PlayerActions.convert(env, bag, nil).Code == Code.NoCharacter, "환전 캐릭터 없음")
end

-- A10: 잔액 부족, 최대 레벨 (T9, T10)
do
	local poor = PlayerActions.buyUpgrade(env, data({ Stardust = 9 }), "Radius")
	assert(poor.Code == Economy.Reason.InsufficientFunds and poor.Data == nil, "A10 잔액 부족")
	local maxed =
		PlayerActions.buyUpgrade(env, data({ Stardust = 1e9, Upgrades = { Catch = 8 } }), "Catch")
	assert(maxed.Code == Economy.Reason.MaxLevel and maxed.Data == nil, "A10 최대 레벨")
	local bought =
		PlayerActions.buyUpgrade(env, data({ Stardust = 10, Bag = { Beach = 4 } }), "Radius")
	assert(bought.Code == Code.Ok and bought.Data, "구매 성공")
	assert(bought.Data.Stardust == 0 and bought.Data.Upgrades.Radius == 1, "구매 결과")
	assert(
		bought.Data.Bag.Beach == 4 and bought.Data.Version == 1,
		"구매해도 가방과 버전 유지"
	)
end

-- A11: 조작된 인자 (T11)
do
	local weird = setmetatable({}, {
		__index = function()
			error("metatable trap")
		end,
	})
	local inputs: { any } = { "Foo", "", string.rep("a", 10000), 123, {}, true, 0 / 0, weird }
	for index, value in inputs do
		for _, action in { PlayerActions.buyUpgrade, PlayerActions.unlockZone } do
			local ok, outcome = pcall(action, env, data({ Stardust = 1e9 }), value)
			assert(ok, `A11 #{index} 오류를 던졌다: {outcome}`)
			assert(outcome.Code ~= Code.Ok and outcome.Data == nil, `A11 #{index} {outcome.Code}`)
		end
	end
	local nilAxis = PlayerActions.buyUpgrade(env, data({ Stardust = 1e9 }), nil)
	assert(nilAxis.Code == Code.InvalidArgument, "A11 nil")
	assert(
		PlayerActions.buyUpgrade(env, data(), "Foo").Code == Economy.Reason.InvalidAxis,
		"A11 Foo"
	)
	assert(
		PlayerActions.unlockZone(env, data(), "Nebula").Code == Economy.Reason.InvalidZone,
		"A11 Nebula"
	)
end

-- A12: 해금 뒤 구름숲 수거
do
	local unlocked = PlayerActions.unlockZone(env, data({ Stardust = 300 }), "CloudForest")
	assert(unlocked.Code == Code.Ok and unlocked.Data, "A12 해금")
	assert(unlocked.Data.Stardust == 0 and unlocked.Data.UnlockedZones.CloudForest, "A12 결과")
	local again = PlayerActions.unlockZone(env, unlocked.Data, "CloudForest")
	assert(again.Code == Economy.Reason.AlreadyUnlocked, "A12 다시 해금")
	local outcome = swing(unlocked.Data, { shard("cloud", 1, "CloudForest") })
	assert(outcome.Data and outcome.Data.Bag.CloudForest == 1, "A12 구름숲 수거")
end

-- A13: 로드 안 됨, 캐릭터 없음 (T18)
do
	assert(swing(nil, five).Code == Code.NotLoaded, "A13 로드 안 됨")
	assert(swing(data(), five, { Origin = false }).Code == Code.NoCharacter, "A13 캐릭터 없음")
	assert(
		PlayerActions.convert(env, nil, ORIGIN).Code == Code.NotLoaded,
		"A13 환전 로드 안 됨"
	)
	assert(
		PlayerActions.buyUpgrade(env, nil, "Radius").Code == Code.NotLoaded,
		"A13 구매 로드 안 됨"
	)
	assert(PlayerActions.unlockZone(env, nil, "CloudForest").Code == Code.NotLoaded, "A13 해금")
end

-- A14: 업그레이드 효과 반영
do
	local upgraded =
		data({ Upgrades = { Radius = 1, Catch = 1, Capacity = 1 }, Bag = { Beach = 25 } })
	local shards = { shard("p", 1), shard("q", 2), shard("r", 8.9), shard("s", 9.1) }
	local outcome = swing(upgraded, shards)
	assert(joined(outcome.Claim) == "p,q,r", `A14 반경 7+2, 개수 3: {joined(outcome.Claim)}`)
	assert(outcome.Data and outcome.Data.Bag.Beach == 28, "A14 가방 28")
	local nearlyFull = data({ Upgrades = { Capacity = 1 }, Bag = { Beach = 29 } })
	assert(joined(swing(nearlyFull, shards).Claim) == "p", "A14 용량 30")
	local cooled = data({ Upgrades = { Cooldown = 10 } })
	assert(swing(cooled, five, { LastSwingAt = 99.75 }).Code == Code.Ok, "A14 쿨다운 0.25")
end

-- 가방 표에 용량을 넘는 값이 저장되어 있어도(밸런스 변경) 오류 없이 BagFull
do
	local over = swing(data({ Bag = { Beach = 25, CloudForest = 5 } }), five)
	assert(over.Code == Code.BagFull, "용량 초과 가방")
end

-- Sprint 6 (12번): 쿨다운을 지키는 값(SwingAccepted)을 성공과 빈 휘두르기 모두에서 고정한다
do
	local ok = swing(data(), five)
	assert(
		ok.Code == Code.Ok and ok.SwingAccepted == true,
		"성공 휘두르기는 쿨다운을 쓴다"
	)
	local empty = swing(data(), {})
	assert(
		empty.Code == Code.NothingInRange and empty.SwingAccepted == true,
		"빈 휘두르기도 쿨다운을 쓴다"
	)
	local early = swing(data(), five, { LastSwingAt = 99.9 })
	assert(early.SwingAccepted == nil, "쿨다운에 걸리면 쓰지 않는다")
end

-- Sprint 6 (12번): 관측소 판정은 높이(Y)도 본다
do
	local obs = WorldLayout.Observatory
	local bag = data({ Bag = { Beach = 1 } })
	local top = obs.Center.Y + obs.Size.Y / 2
	local above = { X = obs.Center.X, Y = top + 2.1, Z = obs.Center.Z }
	local edge = { X = obs.Center.X, Y = top + 1.9, Z = obs.Center.Z }
	assert(
		PlayerActions.convert(env, bag, above).Code == Code.NotAtObservatory,
		"관측소 위 2.1 studs는 밖"
	)
	assert(PlayerActions.convert(env, bag, edge).Code == Code.Ok, "관측소 위 1.9 studs는 안")
end

-- Sprint 6 (12번): 환전은 기존 별가루에 더한다
do
	local obs = WorldLayout.Observatory
	local inside = { X = obs.Center.X, Y = obs.Center.Y, Z = obs.Center.Z }
	local outcome =
		PlayerActions.convert(env, data({ Stardust = 100, Bag = { CloudForest = 2 } }), inside)
	assert(outcome.Data and outcome.Data.Stardust == 108, "기존 100 + 8")
end
