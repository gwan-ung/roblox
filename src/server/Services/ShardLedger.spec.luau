--!strict

-- ShardLedger 테스트: 계약 G1~G5 (.claude/harness/plan.md). 상한은 실제 Balance를 쓴다.
local Balance = require("../../shared/Config/Balance")
local ShardLedger = require("./ShardLedger")

local function shard(id: string, zone: string?): ShardLedger.Shard
	return { Id = id, Position = { X = 1, Y = 0, Z = 0 }, Zone = zone or "Beach" }
end

local function ids(shards: { ShardLedger.Shard }): string
	local parts = {}
	for _, s in shards do
		table.insert(parts, s.Id)
	end
	return table.concat(parts, ",")
end

-- G1: 구역 상한 60 (Sprint 16)
do
	local ledger = ShardLedger.new(Balance)
	for index = 1, 60 do
		assert(ShardLedger.add(ledger, shard(`b{index}`)), `G1 {index}번째 추가`)
	end
	assert(not ShardLedger.add(ledger, shard("b61")), "G1 61번째 거부")
	assert(ShardLedger.count(ledger, "Beach") == 60, "G1 개수")
end

-- G2: 원자적 수거 (spec T13)
do
	local ledger = ShardLedger.new(Balance)
	for _, id in { "a", "b", "c" } do
		ShardLedger.add(ledger, shard(id))
	end
	assert(ids(ShardLedger.claim(ledger, { "a", "b" })) == "a,b", "G2 첫 수거")
	assert(ids(ShardLedger.claim(ledger, { "b", "c" })) == "c", "G2 두 번째는 c만")
	assert(ShardLedger.count(ledger) == 0, "G2 모두 수거")
end

-- G3: 없는 id, 중복 id, 잘못된 타입
do
	local ledger = ShardLedger.new(Balance)
	ShardLedger.add(ledger, shard("x"))
	local mixed: { any } = { "x", "x", "nope", 5, {} }
	assert(ids(ShardLedger.claim(ledger, mixed :: any)) == "x", "G3 있는 것만 한 번")
end

-- G4: 수거된 조각은 질의에 나오지 않는다
do
	local ledger = ShardLedger.new(Balance)
	ShardLedger.add(ledger, shard("p"))
	ShardLedger.add(ledger, shard("q"))
	ShardLedger.claim(ledger, { "p" })
	assert(ids(ShardLedger.list(ledger)) == "q" and ShardLedger.get(ledger, "p") == nil, "G4")
	-- 수거한 자리에 다시 추가할 수 있다 (구역 개수가 줄었다)
	assert(ShardLedger.add(ledger, shard("p")), "G4 재추가")
end

-- G5: 서버 전체 상한과 구역 상한(60, Sprint 16)을 함께 지킨다
do
	local ledger = ShardLedger.new(Balance)
	for index = 1, 90 do
		ShardLedger.add(ledger, shard(`b{index}`, "Beach"))
		ShardLedger.add(ledger, shard(`c{index}`, "CloudForest"))
	end
	assert(ShardLedger.count(ledger) == 120, "G5 구역 상한 60 × 2")
	local tight = ShardLedger.new({ Zones = Balance.Zones, MaxActiveShards = 5 } :: any)
	for index = 1, 6 do
		ShardLedger.add(tight, shard(`t{index}`))
	end
	assert(ShardLedger.count(tight) == 5, "G5 전체 상한")
end

-- 잘못된 조각은 거부하고, 저장된 조각은 입력과 표를 공유하지 않는다
do
	local ledger = ShardLedger.new(Balance)
	assert(not ShardLedger.add(ledger, shard("z", "Nebula")), "모르는 구역")
	local bad = shard("n")
	bad.Position.X = 0 / 0
	assert(not ShardLedger.add(ledger, bad), "NaN 위치")
	assert(not ShardLedger.add(ledger, { Id = 5 } :: any), "Id가 문자열이 아님")
	local input = shard("k")
	ShardLedger.add(ledger, input)
	input.Position.X = 99
	assert((ShardLedger.get(ledger, "k") :: any).Position.X == 1, "입력과 분리")
	assert(not ShardLedger.add(ledger, shard("k")), "같은 Id 거부")
	local listed = ShardLedger.list(ledger)
	table.clear(listed)
	assert(ShardLedger.count(ledger) == 1, "list 결과를 바꿔도 장부 유지")
end

-- Sprint 6 (12번): 수거하면 구역 개수가 줄어 상한까지 찬 구역에 다시 넣을 수 있고, order가 늘어나지 않는다
do
	local ledger = ShardLedger.new(Balance)
	for index = 1, 60 do
		ShardLedger.add(ledger, shard(`f{index}`))
	end
	assert(not ShardLedger.add(ledger, shard("extra")), "가득 찬 구역")
	ShardLedger.claim(ledger, { "f1", "f2" })
	assert(ShardLedger.count(ledger, "Beach") == 58, "수거 뒤 구역 개수")
	assert(
		ShardLedger.add(ledger, shard("extra")) and ShardLedger.add(ledger, shard("extra2")),
		"다시 추가"
	)
	assert(not ShardLedger.add(ledger, shard("extra3")), "다시 가득")
	assert(#ledger.order == 60, `order 길이 {#ledger.order}`)
	for round = 1, 100 do
		local id = `r{round}`
		ShardLedger.claim(ledger, { ShardLedger.list(ledger)[1].Id })
		ShardLedger.add(ledger, shard(id))
	end
	assert(
		#ledger.order == 60 and ShardLedger.count(ledger) == 60,
		"반복 수거·추가 뒤에도 order 60"
	)
end

-- Sprint 6 (12번): list가 돌려준 조각의 위치를 바꿀 수 없다
do
	local ledger = ShardLedger.new(Balance)
	ShardLedger.add(ledger, shard("p"))
	local ok = pcall(function()
		(ShardLedger.list(ledger)[1] :: any).Position.X = 999
	end)
	assert(not ok and (ShardLedger.get(ledger, "p") :: any).Position.X == 1, "위치 동결")
end
