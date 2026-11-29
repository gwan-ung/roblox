--!strict

-- 누적 별가루·순위·패스 테스트 (Sprint 12 TC1~TC6). 실제 Balance, Economy, PlayerActions, BonusRules, ProfileSchema를 쓴다.
local Balance = require("../../shared/Config/Balance")
local BonusRules = require("./BonusRules")
local Collect = require("../../shared/Util/Collect")
local Earnings = require("../../shared/Util/Earnings")
local Economy = require("../../shared/Util/Economy")
local Passes = require("../../shared/Config/Passes")
local PlayerActions = require("./PlayerActions")
local ProfileSchema = require("../Data/ProfileSchema")
local WorldLayout = require("../../shared/Config/WorldLayout")

local env: PlayerActions.Env =
	{ Balance = Balance, Layout = WorldLayout, Economy = Economy, Collect = Collect }

local function data(stardust: number, total: number, extra: { [string]: any }?): PlayerActions.Data
	local d: any = {
		Version = 1,
		Stardust = stardust,
		Upgrades = {},
		UnlockedZones = {},
		Bag = {},
		Bonus = {},
		TotalStardust = total,
	}
	for key, value in (extra or {}) :: { [string]: any } do
		d[key] = value
	end
	return d
end

local obs = WorldLayout.Observatory
local inside = { X = obs.Center.X, Y = obs.Center.Y, Z = obs.Center.Z }

-- TC1 누적: 환전으로 늘고, 업그레이드·해금으로 줄지 않고, 첫 발견 보상으로 는다
do
	local converted = PlayerActions.convert(env, data(0, 50, { Bag = { Beach = 120 } }), inside)
	assert(converted.Data, "준비: 환전")
	local gained = (converted.Data :: any).Stardust
	assert(
		(converted.Data :: any).TotalStardust == 50 + gained,
		`TC1 환전만큼 누적 (+{gained})`
	)

	local cost = Economy.upgradeCost(Balance, "Radius", 0) :: number
	local bought = PlayerActions.buyUpgrade(env, data(cost + 5, 900), "Radius")
	assert(
		bought.Data and (bought.Data :: any).TotalStardust == 900,
		"TC1 업그레이드는 누적을 줄이지 않는다"
	)
	local unlockCost = Balance.Zones.CloudForest.UnlockCost
	local unlocked = PlayerActions.unlockZone(env, data(unlockCost, 4000), "CloudForest")
	assert(
		unlocked.Data and (unlocked.Data :: any).TotalStardust == 4000,
		"TC1 해금은 누적을 줄이지 않는다"
	)

	local entered, reward = BonusRules.enter(Balance, data(10, 10), "CloudForest", 100, true)
	assert(reward == 400 and entered.TotalStardust == 410, "TC1 첫 발견 +400")
	local again = BonusRules.enter(Balance, data(10, 10), "CloudForest", 100, false)
	assert(again.TotalStardust == 10, "TC1 첫 발견이 아니면 그대로")
	-- 누적이 없는 옛 데이터는 지금 별가루를 바탕으로 더한다
	local old: any = data(30, 0)
	old.TotalStardust = nil
	local oldEnter = BonusRules.enter(Balance, old, "Beach", 1, true)
	assert(oldEnter.TotalStardust == 130, "TC1 누적 없는 데이터")
end

-- TC2 되살리기
do
	local plain = Earnings.restore(Balance, Economy, data(500, 0))
	assert(plain == 500, "TC2 산 것 없음 = 지금 별가루")
	local d = data(500, 0, {
		Upgrades = { Radius = 2, Capacity = 1 },
		UnlockedZones = { Beach = true, CloudForest = true, AuroraPlateau = false },
	})
	local expected = 500
		+ (Economy.upgradeCost(Balance, "Radius", 0) :: number)
		+ (Economy.upgradeCost(Balance, "Radius", 1) :: number)
		+ (Economy.upgradeCost(Balance, "Capacity", 0) :: number)
		+ Balance.Zones.CloudForest.UnlockCost
	local restored = Earnings.restore(Balance, Economy, d)
	assert(restored == expected, `TC2 되살리기 {restored} == {expected}`)
end

-- TC3 저장: 없으면 되살린 값, 있으면 그대로, 잘못된 값 거부
do
	local function restore(v: any): number
		return Earnings.restore(Balance, Economy, v)
	end
	local raw: any = data(200, 0, { Upgrades = { Radius = 1 } })
	raw.TotalStardust = nil
	local loaded = ProfileSchema.validate(Balance, raw, restore) :: any
	assert(
		loaded
			and loaded.TotalStardust
				== 200 + (Economy.upgradeCost(Balance, "Radius", 0) :: number),
		"TC3 없으면 되살린다"
	)
	local noRestore = ProfileSchema.validate(Balance, raw) :: any
	assert(noRestore and noRestore.TotalStardust == 200, "TC3 restore 없으면 지금 별가루")
	local kept = ProfileSchema.validate(Balance, data(200, 9999), restore) :: any
	assert(kept and kept.TotalStardust == 9999, "TC3 있으면 그대로")
	for _, bad in { -1, 0 / 0, math.huge, 1.5, "10" } :: { any } do
		local record: any = data(0, 0)
		record.TotalStardust = bad
		assert(
			ProfileSchema.validate(Balance, record, restore) == nil,
			`TC3 잘못된 누적 {bad} 거부`
		)
	end
	assert(ProfileSchema.defaults().TotalStardust == 0, "TC3 새 플레이어 0")
end

-- TC4 가방 용량: 큰 가방 BagBonus만큼 가득 기준이 늘어난다
do
	local capacity = Economy.upgradeValue(Balance, "Capacity", 0) :: number
	local function swingWith(bagBonus: any)
		local shard = { Id = "s1", Position = { X = 0, Y = 3, Z = 0 }, Zone = "Beach" }
		return PlayerActions.swing(env, data(0, 0, { Bag = { Beach = capacity } }), {
			Now = 100,
			LastSwingAt = nil,
			Origin = { X = 0, Y = 3, Z = 0 },
			Shards = { shard },
			BagBonus = bagBonus,
		})
	end
	assert(swingWith(nil).Code == PlayerActions.Code.BagFull, "TC4 패스 없음: 가득")
	assert(swingWith(20).Code == PlayerActions.Code.Ok, "TC4 큰 가방: 더 잡는다")
	for _, bad in { -5, 0 / 0, math.huge, "20" } :: { any } do
		assert(
			swingWith(bad).Code == PlayerActions.Code.BagFull,
			`TC4 잘못된 BagBonus {bad}는 0`
		)
	end
	-- 음수가 용량을 줄이지 않는다: 한 칸 남은 가방에 -5를 넘겨도 잡힌다 (평가 #5a)
	local shard = { Id = "s2", Position = { X = 0, Y = 3, Z = 0 }, Zone = "Beach" }
	local oneLeft = PlayerActions.swing(env, data(0, 0, { Bag = { Beach = capacity - 1 } }), {
		Now = 100,
		LastSwingAt = nil,
		Origin = { X = 0, Y = 3, Z = 0 },
		Shards = { shard },
		BagBonus = -5,
	})
	assert(
		oneLeft.Code == PlayerActions.Code.Ok,
		"TC4 음수 BagBonus는 용량을 줄이지 않는다"
	)
end

-- TC1 보너스 섬에서 바로 얻는 별가루도 누적에 더한다 (평가 #5b)
do
	local star = { Id = "b1", Position = { X = 0, Y = 203, Z = 300 }, Zone = "Beach" }
	local outcome = PlayerActions.swing(env, data(5, 5), {
		Now = 100,
		LastSwingAt = nil,
		Origin = { X = 0, Y = 203, Z = 300 },
		Shards = {},
		Bonus = { Zone = "Beach", Reward = 3, Shards = { star } },
	})
	assert(outcome.Earned == 3 and outcome.Data, "준비: 보너스 별 1개")
	assert((outcome.Data :: any).TotalStardust == 8, "TC1 보너스 별 +3이 누적에도")
end

-- TC5 순위 행
do
	local entries: { any } = {}
	for i = 1, 60 do
		table.insert(entries, { Key = i, Value = 1000 - i })
	end
	table.insert(entries, 3, { Key = "bad", Value = "x" })
	local rows = Earnings.rankRows(entries, { [1] = "Alpha", [2] = "" })
	assert(#rows == 50, `TC5 50개까지 ({#rows})`)
	assert(rows[1].Rank == 1 and rows[1].Name == "Alpha" and rows[1].Value == 999, "TC5 1위")
	assert(rows[2].Name == Earnings.UNKNOWN_NAME, "TC5 빈 이름은 Player")
	assert(
		rows[3].Rank == 3 and rows[3].Value == 997,
		"TC5 잘못된 값은 건너뛰고 순위는 이어진다"
	)
	assert(#Earnings.rankRows({}, {}) == 0, "TC5 빈 목록")
end

-- TC6 패스 설정: 번호 0이면 꺼짐, 효과 없음
do
	assert(Earnings.enabled({ Id = 0 }) == false, "TC6 번호 0은 꺼짐")
	assert(Earnings.enabled({ Id = 12345 }) == true, "TC6 번호가 있으면 켜짐")
	assert(
		Earnings.enabled({ Id = -1 }) == false and Earnings.enabled(nil) == false,
		"TC6 잘못된 번호"
	)
	assert(
		Earnings.bagBonus(Passes, true) == (if Passes.BigBag.Id > 0 then 20 else 0),
		"TC6 설정 값 그대로"
	)
	local registered = { BigBag = { Id = 99, BagBonus = 20 } }
	assert(Earnings.bagBonus(registered, true) == 20, "TC6 등록·소유 → +20")
	assert(Earnings.bagBonus(registered, false) == 0, "TC6 미소유 → 0")
	assert(
		Earnings.bagBonus({ BigBag = { Id = 0, BagBonus = 20 } }, true) == 0,
		"TC6 미등록 → 0"
	)
	-- 설정이 잘못돼도(음수·소수·문자열) 용량을 줄이지 않는다 (평가 #D)
	for _, bad in { -5, 2.5, 0 / 0, "20" } :: { any } do
		assert(
			Earnings.bagBonus({ BigBag = { Id = 99, BagBonus = bad } }, true) == 0,
			`TC6 잘못된 BagBonus 설정 {bad} → 0`
		)
	end
	for _, name in Passes.Order do
		assert(
			(Passes :: any)[name] and (Passes.Attribute :: any)[name],
			`TC6 {name} 설정·속성 이름`
		)
	end
end

-- Sprint 14 TC2·TC4: 종료 때 쓸 대상
do
	local targets = Earnings.pendingWrites({ [1] = 10, [2] = 20 }, { [1] = 10 })
	assert(#targets == 1 and targets[1] == 2, "TC2 바뀐 B만")
	assert(
		#Earnings.pendingWrites({ [1] = 10, [2] = 20 }, { [1] = 10, [2] = 20 }) == 0,
		"TC2 같으면 없음"
	)
	assert(#Earnings.pendingWrites({}, {}) == 0, "TC4 빈 표")
	local bad = Earnings.pendingWrites({ [1] = 0 / 0, [2] = "5", [3] = -1, [4] = 1.5, [5] = 7 }, {})
	assert(#bad == 1 and bad[1] == 5, "TC4 숫자가 아닌·잘못된 값은 뺀다")
	local many = Earnings.pendingWrites({ [30] = 1, [4] = 2, [100] = 3 }, {})
	assert(
		#many == 3 and many[1] == 100 and many[2] == 30 and many[3] == 4,
		"여러 명: tostring 정렬 순서 (평가 #4)"
	)
end

-- Sprint 14 2차 평가 #4: 순회 순서와 상관없이 pendingWrites 결과가 정렬돼 있다(키 40개)
do
	local latest = {}
	for i = 1, 40 do
		latest[i * 7919 % 1000] = i
	end
	local sorted = Earnings.pendingWrites(latest, {})
	assert(#sorted == 40, "키 40개")
	for i = 2, #sorted do
		assert(
			tostring(sorted[i - 1]) < tostring(sorted[i]),
			`정렬 {sorted[i - 1]} < {sorted[i]}`
		)
	end
end
