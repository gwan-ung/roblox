--!strict

-- ShardSpawner 테스트: 계약 P1~P9 (.claude/harness/plan.md). 실제 Balance, WorldLayout, ShardLedger를 쓴다.
local Balance = require("../../shared/Config/Balance")
local ShardLedger = require("./ShardLedger")
local ShardSpawner = require("./ShardSpawner")
local WorldLayout = require("../../shared/Config/WorldLayout")

local AREAS = {
	Beach = WorldLayout.Zones.Beach.SpawnArea,
	CloudForest = WorldLayout.Zones.CloudForest.SpawnArea,
}

local function fixedRandom(value: number): () -> number
	return function(): number
		return value
	end
end

-- 결정적인 의사 난수 (선형 합동 생성기)
local function seeded(seed: number): () -> number
	local state = seed
	return function(): number
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483647
	end
end

local function counts(ledger: ShardLedger.Ledger): { [string]: number }
	return {
		Beach = ShardLedger.count(ledger, "Beach"),
		CloudForest = ShardLedger.count(ledger, "CloudForest"),
	}
end

-- 장부에 스폰 결과를 넣는 한 틱
local function tick(
	spawner: ShardSpawner.Spawner,
	ledger: ShardLedger.Ledger,
	now: number,
	random: () -> number
): number
	local created = ShardSpawner.plan(spawner, counts(ledger), now, random)
	for _, shard in created do
		assert(ShardLedger.add(ledger, shard), `틱 {now}: 장부가 거부한 조각 {shard.Id}`)
	end
	return #created
end

local function idsOfZone(ledger: ShardLedger.Ledger, zone: string, amount: number): { string }
	local ids = {}
	for _, shard in ShardLedger.list(ledger) do
		if shard.Zone == zone and #ids < amount then
			table.insert(ids, shard.Id)
		end
	end
	return ids
end

local function inside(position: any, area: any): boolean
	for _, axis in { "X", "Z" } do
		if math.abs(position[axis] - area.Center[axis]) > area.Size[axis] / 2 + 1e-9 then
			return false
		end
	end
	return position.Y == area.Center.Y
end

-- P1: 빈 장부, 첫 틱에 상한까지
local spawner = ShardSpawner.new(Balance, AREAS)
local ledger = ShardLedger.new(Balance)
assert(
	tick(spawner, ledger, 0, fixedRandom(0.5)) == 120,
	"P1 첫 틱 120개 (구역 2개 × 60, Sprint 16)"
)
assert(
	ShardLedger.count(ledger, "Beach") == 60 and ShardLedger.count(ledger, "CloudForest") == 60,
	"P1 구역당 60"
)

-- P2: 위치는 스폰 영역 안 (난수 경계 0, 1과 범위 밖 값)
for _, value in { 0, 1, 0.5, -3, 7 } do
	local probe = ShardSpawner.new(Balance, AREAS)
	for _, shard in ShardSpawner.plan(probe, {}, 0, fixedRandom(value)) do
		assert(
			inside(shard.Position, AREAS[shard.Zone]),
			`P2 난수 {value}: {shard.Zone} 영역 밖`
		)
	end
end

-- P3: 상한까지 찬 장부에는 아무것도 만들지 않는다
assert(tick(spawner, ledger, 1, fixedRandom(0.5)) == 0, "P3")

-- P4: 해변 2개 수거 → 2.9초 뒤 없음, 3.0초 뒤 2개
ShardLedger.claim(ledger, idsOfZone(ledger, "Beach", 2))
assert(tick(spawner, ledger, 10, fixedRandom(0.5)) == 0, "P4 수거 직후")
assert(tick(spawner, ledger, 12.9, fixedRandom(0.5)) == 0, "P4 2.9초")
assert(tick(spawner, ledger, 13.0, fixedRandom(0.5)) == 2, "P4 3.0초에 2개")
assert(ShardLedger.count(ledger, "Beach") == 60, "P4 다시 60")

-- P5: 구름숲 1개 수거 → 4.9초 없음, 5.0초 1개
ShardLedger.claim(ledger, idsOfZone(ledger, "CloudForest", 1))
tick(spawner, ledger, 20, fixedRandom(0.5))
assert(tick(spawner, ledger, 24.9, fixedRandom(0.5)) == 0, "P5 4.9초")
assert(tick(spawner, ledger, 25.0, fixedRandom(0.5)) == 1, "P5 5.0초에 1개")

-- P6: 한 틱에 많이 수거해도 상한을 넘지 않고, 다른 경로로 채워지면 예약을 버린다
ShardLedger.claim(ledger, idsOfZone(ledger, "Beach", 30))
tick(spawner, ledger, 30, fixedRandom(0.5))
for index = 1, 10 do
	ShardLedger.add(
		ledger,
		{ Id = `debug-{index}`, Position = { X = 0, Y = 2, Z = 0 }, Zone = "Beach" }
	)
end
assert(tick(spawner, ledger, 33, fixedRandom(0.5)) == 20, "P6 모자란 20개만")
assert(ShardLedger.count(ledger, "Beach") == 60, "P6 상한 유지")
assert(#spawner.pending.Beach == 0, "P6 남는 예약 없음")

-- P7: 장시간 실행 (T19) — 무작위 수거와 틱 10,000회
do
	local longSpawner = ShardSpawner.new(Balance, AREAS)
	local longLedger = ShardLedger.new(Balance)
	local random = seeded(42)
	local now = 0
	for _ = 1, 10000 do
		tick(longSpawner, longLedger, now, random)
		local beach = ShardLedger.count(longLedger, "Beach")
		local cloud = ShardLedger.count(longLedger, "CloudForest")
		assert(beach <= 60 and cloud <= 60 and beach + cloud <= 120, `P7 상한 초과 t={now}`)
		assert(ShardLedger.count(longLedger) == beach + cloud, "P7 장부 개수")
		if random() < 0.3 then
			local zone = if random() < 0.5 then "Beach" else "CloudForest"
			ShardLedger.claim(longLedger, idsOfZone(longLedger, zone, math.floor(random() * 4)))
		end
		now += 0.5
	end
	-- 수거를 멈추면 결국 다시 가득 찬다
	for _ = 1, 20 do
		tick(longSpawner, longLedger, now, random)
		now += 0.5
	end
	assert(ShardLedger.count(longLedger) == 120, "P7 회복")
end

-- P8: Id는 서버 안에서 유일하다
do
	local idSpawner = ShardSpawner.new(Balance, AREAS)
	local seen = {}
	local made = 0
	local now = 0
	while made < 10000 do
		for _, shard in ShardSpawner.plan(idSpawner, {}, now, fixedRandom(0.5)) do
			assert(not seen[shard.Id], `P8 중복 {shard.Id}`)
			seen[shard.Id] = true
			made += 1
		end
		now += 10
	end
end

-- P9: 시각이 NaN이거나 뒤로 가도 오류 없이, 예약을 잃지 않는다
do
	local timeSpawner = ShardSpawner.new(Balance, AREAS)
	local timeLedger = ShardLedger.new(Balance)
	tick(timeSpawner, timeLedger, 100, fixedRandom(0.5))
	ShardLedger.claim(timeLedger, idsOfZone(timeLedger, "Beach", 1))
	tick(timeSpawner, timeLedger, 100, fixedRandom(0.5)) -- 103초에 예약
	assert(
		#ShardSpawner.plan(timeSpawner, counts(timeLedger), 0 / 0, fixedRandom(0.5)) == 0,
		"P9 NaN"
	)
	assert(
		#ShardSpawner.plan(timeSpawner, counts(timeLedger), math.huge, fixedRandom(0.5)) == 0,
		"P9 inf"
	)
	assert(tick(timeSpawner, timeLedger, 50, fixedRandom(0.5)) == 0, "P9 되감김")
	assert(#timeSpawner.pending.Beach == 1, "P9 예약 유지")
	assert(tick(timeSpawner, timeLedger, 103, fixedRandom(0.5)) == 1, "P9 예약 시각에 생성")
end

-- 1차 평가 #6: 구역 상한의 합(60)이 전체 상한보다 크면 전체 상한을 지킨다
do
	local tight = { Zones = Balance.Zones, MaxActiveShards = 40 }
	local tightSpawner = ShardSpawner.new(tight :: any, AREAS)
	local tightLedger = ShardLedger.new(tight :: any)
	local created = ShardSpawner.plan(tightSpawner, counts(tightLedger), 0, fixedRandom(0.5))
	assert(#created == 40, `전체 상한 첫 틱 {#created}`)
	for _, shard in created do
		assert(
			ShardLedger.add(tightLedger, shard),
			"전체 상한 안의 조각은 장부가 받는다"
		)
	end
	-- 모자란 구역이 있어도 전체가 가득이면 더 만들지 않는다
	for now = 1, 20 do
		assert(
			#ShardSpawner.plan(tightSpawner, counts(tightLedger), now, fixedRandom(0.5)) == 0,
			`전체 가득 t={now}`
		)
	end
	-- 한 개를 수거하면 빈자리 하나만 채운다. 이미 시각이 된 다른 구역 예약이 먼저 채울 수 있다.
	ShardLedger.claim(tightLedger, { created[1].Id })
	local respawned = tick(tightSpawner, tightLedger, 30, fixedRandom(0.5))
	respawned += tick(tightSpawner, tightLedger, 40, fixedRandom(0.5))
	assert(respawned == 1, `전체 상한 재생성 {respawned}개`)
	assert(ShardLedger.count(tightLedger) == 40, "전체 상한 유지")
end
