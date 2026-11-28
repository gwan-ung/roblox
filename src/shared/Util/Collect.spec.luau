--!strict

-- Collect 테스트: 계약 K1~K11 (.claude/harness/plan.md).
local Collect = require("./Collect")

-- shared/Util은 shared/Config를 require할 수 없어서 spec 표와 같은 값을 둔다 (Balance.spec.luau가 실제 값을 확인).
local Balance: Collect.Rules = { RangeTolerance = 2, StartZone = "Beach", MinCooldown = 0.25 }
local MAX_ACTIVE_SHARDS = 60

local ORIGIN = { X = 0, Y = 0, Z = 0 }

local function shard(id: string, x: number, zone: string?): Collect.Shard
	return { Id = id, Position = { X = x, Y = 0, Z = 0 }, Zone = zone or "Beach" }
end

local function query(overrides: { [string]: any }?): Collect.Query
	local base: { [string]: any } = {
		Origin = ORIGIN,
		Radius = 6,
		MaxCount = 10,
		BagFree = 100,
		UnlockedZones = {},
	}
	if overrides then
		for key, value in overrides do
			base[key] = value
		end
	end
	return base :: any
end

local function same(actual: { string }, expected: { string }, label: string)
	local text = table.concat(actual, ",")
	assert(
		text == table.concat(expected, ","),
		`{label}: 기대 [{table.concat(expected, ",")}], 실제 [{text}]`
	)
end

-- K1, K2: 쿨다운
assert(not Collect.canSwing(Balance, 0, 0.99, 1.0), "K1 0.99초")
assert(Collect.canSwing(Balance, 0, 1.0, 1.0), "K1 1.0초")
assert(Collect.canSwing(Balance, 0, 5, 1.0), "K1 5초")
assert(Collect.canSwing(Balance, nil, 0, 1.0), "K2 첫 휘두르기")

-- 쿨다운 하한: 0이나 음수 쿨다운을 넘겨도 MinCooldown(0.25초)보다 자주 휘두를 수 없다.
assert(not Collect.canSwing(Balance, 0, 0, 0), "하한 쿨다운 0, 같은 시각")
assert(not Collect.canSwing(Balance, 0, 0.2, -1), "하한 음수 쿨다운, 0.2초 뒤")
assert(Collect.canSwing(Balance, 0, 0.25, -1), "하한 음수 쿨다운, 0.25초 뒤")

local five = { shard("e", 5), shard("a", 1), shard("d", 4), shard("b", 2), shard("c", 3) }

-- K3: 최대 개수 2
same(Collect.select(Balance, query({ MaxCount = 2 }), five), { "a", "b" }, "K3")

-- K4: 가방 여유 1
same(
	Collect.select(Balance, query({ BagFree = 1 }), { shard("x", 3), shard("y", 1), shard("z", 2) }),
	{ "y" },
	"K4"
)

-- K5: 가방 여유 0
same(Collect.select(Balance, query({ BagFree = 0 }), five), {}, "K5")

-- K6: 미해금 구역 제외, 해금하면 포함
local mixed = { shard("cloud", 0.5, "CloudForest"), shard("beach", 3) }
same(Collect.select(Balance, query(), mixed), { "beach" }, "K6 미해금")
same(
	Collect.select(Balance, query({ UnlockedZones = { CloudForest = true } }), mixed),
	{ "cloud", "beach" },
	"K6 해금"
)

-- K7: 반경 6 + 허용 오차 2 = 8
same(
	Collect.select(Balance, query(), { shard("in", 7.9), shard("out", 8.1), shard("edge", 8.0) }),
	{ "in", "edge" },
	"K7"
)

-- K8: 같은 거리는 Id 순, 반복해도 같다
for _ = 1, 5 do
	same(
		Collect.select(Balance, query({ MaxCount = 1 }), { shard("m", 2), shard("k", -2) }),
		{ "k" },
		"K8"
	)
end

-- K9: 같은 Id는 한 번만
same(Collect.select(Balance, query(), { shard("dup", 1), shard("dup", 2) }), { "dup" }, "K9")

-- K10: 빈 입력과 잘못된 수치
same(Collect.select(Balance, query(), {}), {}, "K10 조각 0개")
same(
	Collect.select(Balance, query({ Origin = { X = 0 / 0, Y = 0, Z = 0 } }), five),
	{},
	"K10 NaN 위치"
)
same(
	Collect.select(Balance, query({ Origin = { X = math.huge, Y = 0, Z = 0 } }), five),
	{},
	"K10 inf 위치"
)
same(Collect.select(Balance, query({ Radius = -1 }), five), {}, "K10 음수 반경")
same(
	Collect.select(Balance, query(), { shard("nan", 0 / 0), shard("ok", 1) }),
	{ "ok" },
	"K10 NaN 조각 제외"
)

-- K11: 서버 전체 상한 60개, 1초 이내
local many = {}
for index = 1, MAX_ACTIVE_SHARDS do
	table.insert(many, shard(string.format("s%02d", index), (index % 10) * 0.9, "Beach"))
end
local started = os.clock()
local picked = Collect.select(Balance, query({ MaxCount = 10, BagFree = 220 }), many)
assert(os.clock() - started < 1, "K11 1초 이내")
assert(#picked == 10, `K11 개수: {#picked}`)
same(picked, { "s10", "s20", "s30", "s40", "s50", "s60", "s01", "s11", "s21", "s31" }, "K11 순서")

-- 구조가 잘못된 입력은 오류 없이 빈 결과
for label, call in
	{
		nilQuery = function()
			return Collect.select(Balance, nil :: any, five)
		end,
		nilShards = function()
			return Collect.select(Balance, query(), nil :: any)
		end,
		nilUnlocked = function()
			return Collect.select(Balance, query({ UnlockedZones = false }), five)
		end,
	} :: { [string]: () -> { string } }
do
	local ok, result = pcall(call)
	assert(ok and #result == 0, `잘못된 구조 {label}`)
end
local mixedShards: { any } = { 5, "x", shard("ok", 1) }
local okMixed, mixedResult = pcall(Collect.select, Balance, query(), mixedShards :: any)
assert(okMixed, "조각 목록의 테이블이 아닌 원소가 오류를 던졌다")
same(mixedResult, { "ok" }, "테이블이 아닌 원소 무시")

-- 비정상 시각: inf, NaN, -inf, 문자열 시각은 휘두르기를 허용하지 않는다.
assert(not Collect.canSwing(Balance, 0, math.huge, 1.0), "canSwing now inf")
assert(not Collect.canSwing(Balance, nil, 0 / 0, 1.0), "canSwing now NaN 첫 휘두르기")
assert(not Collect.canSwing(Balance, -math.huge, 0, 1.0), "canSwing lastSwingAt -inf")
assert(not Collect.canSwing(Balance, "0" :: any, 5, 1.0), "canSwing lastSwingAt 문자열")

-- 비정상 질의 수치는 빈 결과
for label, overrides in
	{
		radiusInf = { Radius = math.huge },
		maxCountInf = { MaxCount = math.huge },
		bagFreeNaN = { BagFree = 0 / 0 },
		maxCountString = { MaxCount = "2" },
	} :: { [string]: { [string]: any } }
do
	local ok, result = pcall(Collect.select, Balance, query(overrides), five)
	assert(ok, `잘못된 질의 {label}가 오류를 던졌다`)
	same(result, {}, `잘못된 질의 {label}`)
end

-- 위치가 없거나 Id가 문자열이 아닌 조각은 오류 없이 건너뛴다.
for label, broken in
	{
		noPosition = { Id = "noPosition", Zone = "Beach" },
		numericId = { Id = 7, Position = { X = 1, Y = 0, Z = 0 }, Zone = "Beach" },
		nilId = { Position = { X = 2, Y = 0, Z = 0 }, Zone = "Beach" },
	} :: { [string]: any }
do
	local ok, result = pcall(Collect.select, Balance, query(), { broken, shard("ok", 3) } :: any)
	assert(ok, `잘못된 조각 {label}가 오류를 던졌다`)
	same(result, { "ok" }, `잘못된 조각 {label} 건너뛰기`)
end
