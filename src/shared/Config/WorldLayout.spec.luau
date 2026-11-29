--!strict

-- WorldLayout 테스트: 모든 상자가 올바른 모양이고, 구역이 Balance와 같고, 표가 동결되어 있다.
local Balance = require("./Balance")
local WorldLayout = require("./WorldLayout")

local function assertBox(value: any, label: string)
	assert(
		type(value) == "table" and type(value.Center) == "table" and type(value.Size) == "table",
		label
	)
	for _, axis in { "X", "Y", "Z" } do
		assert(type(value.Center[axis]) == "number", `{label} Center.{axis}`)
		assert(type(value.Size[axis]) == "number" and value.Size[axis] > 0, `{label} Size.{axis}`)
	end
end

local function assertColor(value: any, label: string)
	for _, channel in { "R", "G", "B" } do
		local channelValue = value and value[channel]
		assert(
			type(channelValue) == "number" and channelValue >= 0 and channelValue <= 255,
			`{label}.{channel}`
		)
	end
end

assertBox(WorldLayout.Observatory, "Observatory")

-- 구역 집합이 Balance.Zones와 같다
for zone in Balance.Zones do
	local layout = (WorldLayout.Zones :: any)[zone]
	assert(layout ~= nil, `WorldLayout에 구역 {zone}이 없다`)
	assertBox(layout.SpawnArea, `{zone}.SpawnArea`)
	assertBox(layout.Ground, `{zone}.Ground`)
	assertColor(layout.ShardCore, `{zone}.ShardCore`)
	assertColor(layout.ShardGlow, `{zone}.ShardGlow`)
end
assertColor(WorldLayout.MeteorShard.Core, "MeteorShard.Core")
assertColor(WorldLayout.BonusShard.Core, "BonusShard.Core")
assert(#WorldLayout.BonusShard.Glows >= 3, "보너스 별 테두리색 3개 이상")
for index, glow in WorldLayout.BonusShard.Glows do
	assertColor(glow, `BonusShard.Glows[{index}]`)
end
assertBox(WorldLayout.BonusIsland.Ground, "BonusIsland.Ground")
assertBox(WorldLayout.BonusIsland.SpawnArea, "BonusIsland.SpawnArea")

-- 포털: 구역마다 하나, 그 구역 바닥 위(바닥 윗면 + 1~2 studs), 바닥 가장자리 쪽이고 조각 스폰 영역 밖이다 (Sprint 9)
for zone in Balance.Zones do
	local portal = (WorldLayout.Portals :: any)[zone]
	assert(portal ~= nil, `포털 없음 {zone}`)
	local layout = (WorldLayout.Zones :: any)[zone]
	local ground = layout.Ground
	local groundTop = ground.Center.Y + ground.Size.Y / 2
	assert(portal.Y - groundTop >= 1 and portal.Y - groundTop <= 2, `포털 {zone} 높이`)
	for _, axis in { "X", "Z" } do
		assert(
			math.abs(portal[axis] - ground.Center[axis])
				<= ground.Size[axis] / 2 - WorldLayout.PortalSize,
			`포털 {zone}이 바닥 안쪽`
		)
	end
	local area = layout.SpawnArea
	local insideArea = math.abs(portal.X - area.Center.X) <= area.Size.X / 2
		and math.abs(portal.Z - area.Center.Z) <= area.Size.Z / 2
	assert(not insideArea, `포털 {zone}이 조각 스폰 영역 밖`)
end
for zone in WorldLayout.Portals do
	assert((Balance.Zones :: any)[zone] ~= nil, `Balance에 없는 포털 구역 {zone}`)
end
assertColor(WorldLayout.MeteorShard.Glow, "MeteorShard.Glow")
assertBox(WorldLayout.Spawn, "Spawn")
assert(#WorldLayout.Path >= 2, "Path는 두 칸 이상")
for index, step in WorldLayout.Path do
	assertBox(step, `Path[{index}]`)
end
assert(type(WorldLayout.StepRise) == "number" and WorldLayout.StepRise > 0, "StepRise")
for zone in WorldLayout.Zones do
	assert((Balance.Zones :: any)[zone] ~= nil, `Balance에 없는 구역 {zone}`)
end

-- 해금이 필요한 구역(시작 구역이 아닌 곳)은 장벽이 있다
for zone, layout in WorldLayout.Zones :: { [string]: any } do
	if zone ~= Balance.StartZone then
		assertBox(layout.Barrier, `{zone}.Barrier`)
	end
end

-- 관측소는 시작 구역 스폰 영역과 겹치지 않는다 (환전하려면 조각 밭을 떠나야 한다)
local obs, beach = WorldLayout.Observatory, WorldLayout.Zones.Beach.SpawnArea
local gapZ = math.abs(obs.Center.Z - beach.Center.Z) - (obs.Size.Z + beach.Size.Z) / 2
assert(gapZ > 0, `관측소와 해변 스폰 영역 사이 간격 {gapZ}`)

local function assertFrozen(value: any, path: string)
	if type(value) ~= "table" then
		return
	end
	assert(table.isfrozen(value), `{path}가 동결되지 않았다`)
	for key, child in value do
		assertFrozen(child, `{path}.{key}`)
	end
end
assertFrozen(WorldLayout, "WorldLayout")
