--!strict

-- 유성 조각 테스트 (Sprint 7, spec 테스트 케이스 3~8, 계약 K2·K3). 실제 Balance, Economy, Collect, WorldLayout을 쓴다.
local Balance = require("../../shared/Config/Balance")
local Collect = require("../../shared/Util/Collect")
local Economy = require("../../shared/Util/Economy")
local PlayerActions = require("./PlayerActions")
local ProfileSchema = require("../Data/ProfileSchema")
local ShardLedger = require("./ShardLedger")
local ShardSpawner = require("./ShardSpawner")
local WorldLayout = require("../../shared/Config/WorldLayout")

local Code = PlayerActions.Code
local METEOR = ShardLedger.Kind.Meteor
local shower = Balance.Shower
local env: PlayerActions.Env =
	{ Balance = Balance, Layout = WorldLayout, Economy = Economy, Collect = Collect }

local AREAS = {}
for zone, info in WorldLayout.Zones :: { [string]: any } do
	AREAS[zone] = info.SpawnArea
end

local function half(): number
	return 0.5
end

-- TC3: 유성우 시작 틱에 구역마다 20개, 3개를 잡으면 2초 안에는 17개, 2초 뒤 20개, 끝나면 0개 (Sprint 16)
do
	local ledger = ShardLedger.new(Balance)
	local spawner = ShardSpawner.new(Balance, AREAS)
	local function meteorCounts(): { [string]: number }
		local counts = {}
		for zone in Balance.Zones :: { [string]: any } do
			counts[zone] = ShardLedger.count(ledger, zone, METEOR)
		end
		return counts
	end
	local function tick(now: number, active: boolean)
		local normal = {}
		for zone in Balance.Zones :: { [string]: any } do
			normal[zone] = ShardLedger.count(ledger, zone)
		end
		for _, shard in ShardSpawner.plan(spawner, normal, now, half) do
			assert(ShardLedger.add(ledger, shard), "평소 조각 추가")
		end
		local created = ShardSpawner.planMeteors(
			spawner,
			shower,
			active,
			meteorCounts(),
			ShardLedger.count(ledger),
			now,
			half
		)
		for _, shard in created do
			assert(shard.Kind == METEOR, "유성 조각 종류")
			assert(ShardLedger.add(ledger, shard), "유성 조각 추가")
		end
		if not active then
			ShardLedger.removeKind(ledger, METEOR)
		end
	end

	tick(0, false)
	assert(ShardLedger.count(ledger) == 180, "평소 180 (구역 3개 × 60, Sprint 16)")
	tick(10, true)
	assert(ShardLedger.count(ledger, "Beach", METEOR) == 20, "해변 유성 20")
	assert(ShardLedger.count(ledger, "CloudForest", METEOR) == 20, "구름숲 유성 20")
	assert(ShardLedger.count(ledger) == 240, "전체 240")

	local beachMeteors = {}
	for _, shard in ShardLedger.list(ledger) do
		if shard.Kind == METEOR and shard.Zone == "Beach" and #beachMeteors < 3 then
			table.insert(beachMeteors, shard.Id)
		end
	end
	ShardLedger.claim(ledger, beachMeteors)
	tick(11, true)
	assert(ShardLedger.count(ledger, "Beach", METEOR) == 17, "2초 안에는 17")
	tick(11.9, true)
	assert(ShardLedger.count(ledger, "Beach", METEOR) == 17, "1.9초 뒤에도 17")
	tick(13, true)
	assert(ShardLedger.count(ledger, "Beach", METEOR) == 20, "2초 뒤 20")
	assert(ShardLedger.count(ledger, "Beach") == 60, "평소 조각은 그대로")

	tick(70, false)
	assert(
		ShardLedger.count(ledger, "Beach", METEOR) == 0
			and ShardLedger.count(ledger, "CloudForest", METEOR) == 0,
		"끝나면 0"
	)
	assert(ShardLedger.count(ledger) == 180, "끝나도 평소 180")

	-- 다음 유성우 시작 틱에 다시 바로 채운다 (지난 예약이 남지 않는다)
	tick(500, true)
	assert(ShardLedger.count(ledger, "Beach", METEOR) == 20, "다음 유성우도 바로 20")
end

-- 장부: 유성 조각 상한, 모르는 종류, Shower가 없는 상한표
do
	local ledger = ShardLedger.new(Balance)
	for index = 1, 21 do
		local added = ShardLedger.add(ledger, {
			Id = `m{index}`,
			Position = { X = 0, Y = 0, Z = 0 },
			Zone = "Beach",
			Kind = METEOR,
		})
		assert(added == (index <= 20), `유성 상한 {index}`)
	end
	assert(
		not ShardLedger.add(
			ledger,
			{ Id = "x", Position = { X = 0, Y = 0, Z = 0 }, Zone = "Beach", Kind = "Gold" }
		),
		"모르는 종류 거부"
	)
	local noShower = ShardLedger.new({ Zones = Balance.Zones, MaxActiveShards = 120 } :: any)
	assert(
		not ShardLedger.add(
			noShower,
			{ Id = "y", Position = { X = 0, Y = 0, Z = 0 }, Zone = "Beach", Kind = METEOR }
		),
		"Shower 규칙이 없으면 유성 조각 거부"
	)
	assert(#ShardLedger.removeKind(ledger, METEOR) == 20, "removeKind")
end

local function swingWith(bag: { [string]: number }, shards: { any }, catch: number?)
	local current = ProfileSchema.defaults() :: any
	current.Bag = bag
	if catch then
		current.Upgrades = { Catch = catch - Balance.Upgrades.Catch.Base }
	end
	return PlayerActions.swing(env, current, {
		Now = 100,
		LastSwingAt = nil,
		Origin = { X = 0, Y = 0, Z = 0 },
		Shards = shards,
	})
end

local function at(id: string, x: number, kind: string?): any
	return { Id = id, Position = { X = x, Y = 0, Z = 0 }, Zone = "Beach", Kind = kind }
end

-- TC4: 평소 1개(거리 3)와 유성 2개(거리 1, 2), Catch 2 → 가까운 유성 2개
do
	local outcome = swingWith({}, { at("n", 3), at("m1", 1, METEOR), at("m2", 2, METEOR) })
	assert(outcome.Code == Code.Ok and outcome.Claim, `TC4 {outcome.Code}`)
	assert(table.concat(outcome.Claim :: { string }, ",") == "m1,m2", "TC4 거리순")
	assert(outcome.Data and outcome.Data.Bag.BeachMeteor == 2, "TC4 BeachMeteor 키")
	assert(outcome.Data and outcome.Data.Bag.Beach == nil, "TC4 평소 키는 그대로")
	-- 섞이면 각자 키로
	local mixed = swingWith({}, { at("n", 1), at("m", 2, METEOR) })
	assert(
		mixed.Data and mixed.Data.Bag.Beach == 1 and mixed.Data.Bag.BeachMeteor == 1,
		"TC4 혼합"
	)
end

-- TC5: 가방 19/20, 유성 2개 → 1개만
do
	local outcome = swingWith(
		{ Beach = 10, BeachMeteor = 9 },
		{ at("m1", 1, METEOR), at("m2", 2, METEOR) }
	)
	assert(outcome.Claim and #outcome.Claim == 1, "TC5 1개만")
	assert(outcome.Data and outcome.Data.Bag.BeachMeteor == 10, "TC5 가방 20")
	local full = swingWith({ BeachMeteor = 20 }, { at("m1", 1, METEOR) })
	assert(full.Code == Code.BagFull, "K1 유성 조각만으로도 가득 참")
end

-- TC6: Beach 3 + BeachMeteor 3 + CloudForestMeteor 1 = 3 + 15 + 20 = 38
do
	local converted =
		Economy.convert(Balance, { Beach = 3, BeachMeteor = 3, CloudForestMeteor = 1 })
	assert(converted and converted.Earned == 38, `TC6 {converted and converted.Earned}`)
	assert(Economy.bagValue(Balance, "BeachMeteor") == 5, "해변 유성 5")
	assert(Economy.bagValue(Balance, "CloudForestMeteor") == 20, "구름숲 유성 20")
	for _, bad in { "Meteor", "NebulaMeteor", "beachmeteor", "BeachMeteorMeteor", "", 5 } :: { any } do
		assert(Economy.bagValue(Balance, bad) == nil, `모르는 키 {bad}`)
	end
	local _, reason = Economy.convert(Balance, { NebulaMeteor = 1 })
	assert(reason == Economy.Reason.InvalidBag, "모르는 유성 키 거부")
	assert(Economy.bagKey(Balance, "Beach", METEOR) == "BeachMeteor", "bagKey 유성")
	assert(Economy.bagKey(Balance, "Beach", nil) == "Beach", "bagKey 평소")
	assert(Economy.bagKey(Balance, "Beach", "Normal") == "Beach", "bagKey Normal")
end

-- TC7, K2: 기존 프로필은 그대로, 유성 키 허용, 잘못된 키·값 거부
do
	local old = {
		Version = 1,
		Stardust = 7,
		Upgrades = { Radius = 1 },
		UnlockedZones = {},
		Bag = { Beach = 4 },
	}
	local loaded = ProfileSchema.validate(Balance, old) :: any
	assert(loaded and loaded.Bag.Beach == 4 and loaded.Stardust == 7, "TC7 기존 프로필")
	local count = 0
	for _ in loaded.Bag do
		count += 1
	end
	assert(count == 1, "TC7 저장 결과가 원본과 같다")
	local withMeteor = table.clone(old) :: any
	withMeteor.Bag = { Beach = 1, BeachMeteor = 2, CloudForestMeteor = 3 }
	local meteorLoaded = ProfileSchema.validate(Balance, withMeteor) :: any
	assert(meteorLoaded and meteorLoaded.Bag.CloudForestMeteor == 3, "TC7 유성 키 저장")
	for _, badBag in
		{
			{ BeachMeteor = -1 },
			{ NebulaMeteor = 1 },
			{ BeachMeteor = 1.5 },
			-- Sprint 11 (tech-debt #17): 접미사만, 접미사 반복, 대소문자·앞 글자가 다른 우회 키
			{ Meteor = 1 },
			{ BeachMeteorMeteor = 1 },
			{ beachmeteor = 1 },
			{ eachmeteor = 1 },
			{ BeachMeteor_ = 1 },
		} :: { any }
	do
		local bad = table.clone(old) :: any
		bad.Bag = badBag
		assert(ProfileSchema.validate(Balance, bad) == nil, "K2 잘못된 유성 가방 거부")
	end
end

-- TC8, K3: 유성우가 끝나 장부에서 지운 뒤에 판정한 휘두르기는 유성 조각을 잡지 못한다
do
	local ledger = ShardLedger.new(Balance)
	ShardLedger.add(ledger, at("m1", 1, METEOR))
	ShardLedger.add(ledger, at("n1", 4))
	ShardLedger.removeKind(ledger, METEOR)
	local outcome = swingWith({}, ShardLedger.list(ledger))
	assert(
		outcome.Claim and table.concat(outcome.Claim, ",") == "n1",
		"TC8 장부에 남은 것만"
	)
end

-- Sprint 8 2차 평가 #8: 서버 조각 종류 값과 클라이언트가 비교하는 속성 값이 같다
do
	local InstanceNames = require("../../shared/Config/InstanceNames")
	assert(
		ShardLedger.Kind.Meteor == InstanceNames.ShardAttribute.Meteor,
		"유성 종류 값이 서버와 클라이언트에서 같다"
	)
end
