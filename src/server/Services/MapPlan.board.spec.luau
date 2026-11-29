--!strict

-- MapPlan 테스트 W11 (Sprint 12): 전체 순위 게시판 판. 실제 WorldLayout과 장식 배치로 검사한다.
local DecorGeometry = require("./DecorGeometry")
local DecorPlan = require("./DecorPlan")
local DecorProps = require("./DecorProps")
local DecorShapes = require("./DecorShapes")
local MapPlan = require("./MapPlan")
local WorldLayout = require("../../shared/Config/WorldLayout")

local EPS = 1e-6
local function rect(box: any): any
	local c, s = box.Center or box.Position, box.Size
	return { MinX = c.X - s.X / 2, MaxX = c.X + s.X / 2, MinZ = c.Z - s.Z / 2, MaxZ = c.Z + s.Z / 2 }
end
local function overlaps(a: any, b: any): boolean
	return a.MinX < b.MaxX - EPS
		and b.MinX < a.MaxX - EPS
		and a.MinZ < b.MaxZ - EPS
		and b.MinZ < a.MaxZ - EPS
end

local board: any = nil
for _, spec in MapPlan.build(WorldLayout) do
	if spec.Name == MapPlan.LEADERBOARD then
		board = spec
	end
end
assert(board and board.Kind == "Board", "W11 게시판 판이 있다")
assert(board.Material ~= "Neon", "W11 Neon 아님")

local beach = WorldLayout.Zones.Beach
local ground = rect(beach.Ground)
local b = rect(board)
assert(
	b.MinX >= ground.MinX
		and b.MaxX <= ground.MaxX
		and b.MinZ >= ground.MinZ
		and b.MaxZ <= ground.MaxZ,
	"W11 해변 바닥 위"
)
local groundTop = beach.Ground.Center.Y + beach.Ground.Size.Y / 2
assert(math.abs(board.Position.Y - board.Size.Y / 2 - groundTop) < EPS, "W11 바닥에 닿는다")
assert(not overlaps(b, rect(beach.SpawnArea)), "W11 조각 영역 밖")
assert(not overlaps(b, rect(WorldLayout.Spawn)), "W11 시작 지점 밖")
assert(not overlaps(b, rect(WorldLayout.Observatory)), "W11 관측소 밖")
for _, step in WorldLayout.Path do
	assert(not overlaps(b, rect(step)), "W11 길 위가 아니다")
end
-- 시작 지점에서 앞면(−Z)이 보인다
assert(WorldLayout.Spawn.Center.Z < board.Position.Z, "W11 시작 지점이 게시판 앞쪽")

-- 장식이 게시판을 가리지 않는다: 게시판 둘레 3 studs 안에 장식이 없다 (평가 #9)
local MARGIN = 3
local grown = {
	MinX = b.MinX - MARGIN,
	MaxX = b.MaxX + MARGIN,
	MinZ = b.MinZ - MARGIN,
	MaxZ = b.MaxZ + MARGIN,
}
local kit = { Geometry = DecorGeometry, Shapes = DecorShapes, Props = DecorProps }
for _, item in DecorPlan.build(WorldLayout, kit) do
	local fp = DecorGeometry.footprint(item.Parts)
	assert(not overlaps(fp, grown), `W11 {item.Name}이 게시판 둘레 3 studs 밖`)
end
