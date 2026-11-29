--!strict

-- StarShape 테스트 (Sprint 8, spec 테스트 케이스 7·8): 꼭짓점 계산, 팔 모양, 성능 상한 상수.
local Balance = require("../../shared/Config/Balance")
local StarShape = require("./StarShape")

local EPSILON = 1e-9

local function length(p: StarShape.Point): number
	return math.sqrt(p.X * p.X + p.Y * p.Y)
end

local function angleOf(p: StarShape.Point): number
	return math.deg(math.atan2(p.Y, p.X)) % 360
end

-- TC7: 꼭짓점 10개, 바깥 R, 안쪽 r < R, 각도 간격 36°, 첫 꼭짓점은 위
do
	local outer = 2
	local points = StarShape.vertices(outer)
	assert(#points == 10, `꼭짓점 수 {#points}`)
	for index, point in points do
		local expected = if index % 2 == 1 then outer else outer * StarShape.INNER_RATIO
		assert(
			math.abs(length(point) - expected) < EPSILON,
			`꼭짓점 {index} 거리 {length(point)}`
		)
		local expectedAngle = (90 + (index - 1) * 36) % 360
		local diff = math.abs(angleOf(point) - expectedAngle)
		assert(
			diff < 1e-6 or math.abs(diff - 360) < 1e-6,
			`꼭짓점 {index} 각도 {angleOf(point)}`
		)
	end
	assert(StarShape.INNER_RATIO > 0 and StarShape.INNER_RATIO < 1, "안쪽 반지름 < 바깥")
end

-- 잘못된 크기는 기본값
for _, bad in { 0, -1, 0 / 0, math.huge, "2", nil } :: { any } do
	local points = StarShape.vertices(bad)
	assert(
		math.abs(length(points[1]) - StarShape.DEFAULT_RADIUS) < EPSILON,
		`잘못된 크기 {bad}`
	)
end

-- 팔: 5개, 끝은 바깥 꼭짓점, 밑변 양 끝은 안쪽 꼭짓점, Base는 밑변 가운데이고 Tip-Base가 밑변과 수직이다
do
	local arms = StarShape.arms(1)
	assert(#arms == 5, `팔 수 {#arms}`)
	for index, arm in arms do
		assert(math.abs(length(arm.Tip) - 1) < EPSILON, `팔 {index} 끝`)
		assert(math.abs(length(arm.Left) - StarShape.INNER_RATIO) < EPSILON, `팔 {index} 왼쪽`)
		assert(
			math.abs(length(arm.Right) - StarShape.INNER_RATIO) < EPSILON,
			`팔 {index} 오른쪽`
		)
		local up = { X = arm.Tip.X - arm.Base.X, Y = arm.Tip.Y - arm.Base.Y }
		local side = { X = arm.Right.X - arm.Left.X, Y = arm.Right.Y - arm.Left.Y }
		assert(math.abs(up.X * side.X + up.Y * side.Y) < 1e-9, `팔 {index} 직각`)
		assert(length(up) > 0 and length(side) > 0, `팔 {index} 크기`)
	end
	-- 이웃한 팔은 안쪽 꼭짓점을 공유한다 (틈이 없다)
	for index = 1, 5 do
		local nextArm = arms[index % 5 + 1]
		local shared = arms[index].Right
		assert(
			math.abs(shared.X - nextArm.Left.X) < EPSILON
				and math.abs(shared.Y - nextArm.Left.Y) < EPSILON,
			`팔 {index}·{index % 5 + 1} 공유 꼭짓점`
		)
	end
end

-- 가운데 원판은 안쪽 꼭짓점까지 덮는다
assert(math.abs(StarShape.coreRadius(2) - 2 * StarShape.INNER_RATIO) < EPSILON, "원판 반지름")
assert(StarShape.thickness(2) > 0, "두께")
assert(
	StarShape.outerRadius(true) == StarShape.DEFAULT_RADIUS * StarShape.METEOR_SCALE,
	"유성 크기"
)
assert(StarShape.outerRadius(false) == StarShape.DEFAULT_RADIUS, "평소 크기")

-- TC8: 성능 상한 (spec 하드 임계값)
assert(
	StarShape.PARTS_PER_STAR <= StarShape.MAX_PARTS and StarShape.MAX_PARTS <= 12,
	"별 파트 수"
)
assert(StarShape.NORMAL_PARTICLE_RATE <= 4, "평소 반짝이 초당 4 이하")
assert(StarShape.METEOR_PARTICLE_RATE <= 10, "유성 반짝이 초당 10 이하")
-- 숫자를 박지 않고 실제 상한과 비교한다(Sprint 16 평가 #1: 서버 상한이 바뀌어도 잡는다)
assert(
	StarShape.MAX_STARS >= Balance.MaxActiveShards + Balance.Bonus.Count,
	"별 수 상한은 서버 조각 상한 + 보너스 별 수 이상"
)
