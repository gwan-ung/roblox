--!strict

-- 넓어진 맵 테스트 (Sprint 16 spec TC1~TC5, 계약 TC9). 실제 WorldLayout, Balance, MapPlan, DecorPlan을 쓴다.
local Balance = require("../../shared/Config/Balance")
local DecorGeometry = require("./DecorGeometry")
local DecorPlan = require("./DecorPlan")
local DecorProps = require("./DecorProps")
local DecorShapes = require("./DecorShapes")
local MapPlan = require("./MapPlan")
local WorldLayout = require("../../shared/Config/WorldLayout")

local EPS = 1e-6
local zones = WorldLayout.Zones

local function size(box: any): (number, number)
	return box.Size.X, box.Size.Z
end
local function front(box: any): number -- +Z 쪽 끝
	return box.Center.Z + box.Size.Z / 2
end
local function back(box: any): number -- −Z 쪽 끝
	return box.Center.Z - box.Size.Z / 2
end

-- TC1 크기 2배(넓히기 전: 해변 120×150, 구름숲·오로라 90×90, 조각 영역 80·70·70, 섬 60·50)
do
	local function expect(box: any, x: number, z: number, label: string)
		local sx, sz = size(box)
		assert(
			math.abs(sx - x) < EPS and math.abs(sz - z) < EPS,
			`TC1 {label} {sx}×{sz} (기대 {x}×{z})`
		)
	end
	expect(zones.Beach.Ground, 240, 300, "해변 바닥")
	expect(zones.CloudForest.Ground, 180, 180, "구름숲 바닥")
	expect(zones.AuroraPlateau.Ground, 180, 180, "오로라 바닥")
	expect(zones.Beach.SpawnArea, 160, 160, "해변 조각 영역")
	expect(zones.CloudForest.SpawnArea, 140, 140, "구름숲 조각 영역")
	expect(zones.AuroraPlateau.SpawnArea, 140, 140, "오로라 조각 영역")
	expect(WorldLayout.BonusIsland.Ground, 90, 90, "섬 바닥")
	expect(WorldLayout.BonusIsland.SpawnArea, 75, 75, "섬 조각 영역(섬 비율 유지)")
end

-- TC2 관측소: 해변 안, 해변 중앙보다 다리 쪽
do
	local obs, beach = WorldLayout.Observatory, zones.Beach.Ground
	assert(
		front(obs) <= front(beach) + EPS and back(obs) >= back(beach) - EPS,
		"TC2 관측소 Z가 해변 안"
	)
	assert(
		math.abs(obs.Center.X) + obs.Size.X / 2 <= beach.Size.X / 2 + EPS,
		"TC2 관측소 X가 해변 안"
	)
	assert(obs.Center.Z < beach.Center.Z, "TC2 관측소가 해변 중앙보다 다리(−Z) 쪽")
	assert(
		obs.Center.Z - back(beach) < beach.Size.Z / 4,
		"TC2 다리 쪽 끝 가까이(해변 길이의 1/4 안)"
	)
end

-- TC3 길: 바닥 끝 → 다리 → 계단 → 착지대 → 다음 바닥 끝. 장벽은 다리 위
do
	local path = WorldLayout.Path
	local ground = { zones.Beach.Ground, zones.CloudForest.Ground, zones.AuroraPlateau.Ground }
	local starts, landings = {}, {}
	for _, step in path do
		if step.Size.Z >= 20 then
			table.insert(starts, step) -- 다리(길이 30)
		elseif step.Size.Z == 10 then
			table.insert(landings, step) -- 착지대(길이 10)
		end
	end
	assert(
		#starts == 2 and #landings == 2,
		`TC3 다리 2개·착지대 2개 ({#starts}, {#landings})`
	)
	for leg = 1, 2 do
		local from, to = ground[leg], ground[leg + 1]
		assert(
			math.abs(front(starts[leg]) - back(from)) < EPS,
			`TC3 {leg}번째 다리가 바닥 끝에서 시작`
		)
		assert(
			math.abs(back(landings[leg]) - front(to)) < EPS,
			`TC3 {leg}번째 착지대가 다음 바닥 끝에 닿는다`
		)
		local landingTop = landings[leg].Center.Y + landings[leg].Size.Y / 2
		local groundTop = to.Center.Y + to.Size.Y / 2
		assert(
			math.abs(landingTop - groundTop) < EPS,
			`TC3 {leg}번째 착지대 높이 = 다음 바닥 윗면`
		)
	end
	for index, zone in { "CloudForest", "AuroraPlateau" } do
		local barrier = (zones :: any)[zone].Barrier
		local bridge = starts[index]
		assert(
			barrier.Center.Z <= front(bridge) and barrier.Center.Z >= back(bridge),
			`TC3 {zone} 장벽이 다리 위`
		)
	end
end

-- TC4 조각 상한
do
	for _, zone in { "Beach", "CloudForest", "AuroraPlateau" } do
		assert((Balance.Zones :: any)[zone].MaxActive == 60, `TC4 {zone} 60`)
	end
	assert(Balance.Shower.MaxPerZone == 20, "TC4 유성 20")
	assert(
		Balance.MaxActiveShards == 240 and Balance.MaxActiveShards == 60 * 3 + 20 * 3,
		"TC4 서버 240"
	)
end

-- TC5 파트 상한: 맵 + 장식 ≤ 942 (넓히기 전 377의 2.5배)
do
	local map = MapPlan.build(WorldLayout)
	local items = DecorPlan.build(
		WorldLayout,
		{ Geometry = DecorGeometry, Shapes = DecorShapes, Props = DecorProps }
	)
	local parts = #map
	for _, item in items do
		parts += #item.Parts
	end
	assert(parts <= 942, `TC5 파트 {parts}개 ≤ 942`)
	assert(parts > 377, `TC5 넓힌 맵은 이전(377)보다 많다 ({parts})`)
end

-- 계약 TC8 (평가 #3): 시작 지점·게시판·관측소가 해변 조각 영역과 겹치지 않는다
do
	local area = zones.Beach.SpawnArea
	local function apart(box: any, label: string)
		local dx = math.abs(box.Center.X - area.Center.X) - (box.Size.X + area.Size.X) / 2
		local dz = math.abs(box.Center.Z - area.Center.Z) - (box.Size.Z + area.Size.Z) / 2
		assert(
			dx >= -EPS or dz >= -EPS,
			`TC8 {label}은 해변 조각 영역과 겹치지 않는다`
		)
	end
	apart(WorldLayout.Spawn, "시작 지점")
	apart(WorldLayout.Leaderboard, "게시판")
	apart(WorldLayout.Observatory, "관측소")
	local spawn = WorldLayout.Spawn
	assert(
		front(spawn) <= front(zones.Beach.Ground) and back(spawn) >= back(zones.Beach.Ground),
		"TC8 시작 지점은 해변 안"
	)
end

-- 평가 #7: 보너스 섬 도착 자리와 귀환 포털은 섬 바닥 안
do
	local island = WorldLayout.BonusIsland
	for label, point in
		{ Arrival = island.Arrival, ReturnPortal = island.ReturnPortal } :: { [string]: any }
	do
		local g = island.Ground
		assert(
			math.abs(point.X - g.Center.X) <= g.Size.X / 2
				and math.abs(point.Z - g.Center.Z) <= g.Size.Z / 2,
			`섬 {label}은 섬 바닥 안`
		)
	end
end
