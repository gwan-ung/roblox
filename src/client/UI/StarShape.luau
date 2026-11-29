--!strict

-- 별 조각 모양과 효과 수치 (.claude/harness/plan.md Sprint 8 D-S8-4). 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다.
-- 별은 꼭짓점 5개 오각 별이다. 평면 좌표(x 오른쪽, y 위)로 바깥·안쪽 꼭짓점과 팔(삼각형) 5개를 돌려준다.
-- 팔 하나는 직각삼각형 둘(WedgePart 둘)로 그리고, 가운데는 원판 하나로 채운다. 보이지 않는 루트를 더해 파트 12개 (상한 MAX_PARTS).

export type Point = { X: number, Y: number }
-- 팔: 끝(Tip), 밑변 양 끝(Left, Right), 밑변 가운데(Base). 직각은 Base에 있다.
export type Arm = { Tip: Point, Left: Point, Right: Point, Base: Point }

local StarShape = {}

StarShape.POINTS = 5
StarShape.INNER_RATIO = 0.45 -- 안쪽 꼭짓점 반지름 / 바깥 반지름
StarShape.DEFAULT_RADIUS = 1.1 -- 평소 조각 바깥 반지름 (studs)
StarShape.METEOR_SCALE = 1.5
StarShape.THICKNESS_RATIO = 0.3 -- 두께 / 바깥 반지름

-- 성능 상한 (spec 하드 임계값). 컨트롤러는 이 값을 넘지 않는다.
StarShape.MAX_PARTS = 12 -- 별 하나를 그리는 파트 수
StarShape.PARTS_PER_STAR = StarShape.POINTS * 2 + 2 -- 팔마다 쐐기 2개 + 가운데 원판 + 루트
StarShape.NORMAL_PARTICLE_RATE = 3 -- 초당 반짝이 (상한 4)
StarShape.METEOR_PARTICLE_RATE = 8 -- 초당 반짝이 (상한 10)
StarShape.MAX_STARS = 300 -- 동시에 그리는 별 수: 서버 조각 상한 240 + 보너스 별 30보다 크게 (Sprint 16 평가 #1)

-- 움직임
StarShape.SPIN_SPEED = math.rad(60) -- 초당 회전 각도
StarShape.BOB_HEIGHT = 0.25 -- 위아래 떠다니는 폭 (studs)
StarShape.BOB_SPEED = 2 -- 라디안/초

local function radius(value: unknown): number
	if type(value) ~= "number" or value ~= value or value <= 0 or value == math.huge then
		return StarShape.DEFAULT_RADIUS
	end
	return value :: number
end

-- 꼭짓점 10개: 바깥(홀수 번째)과 안쪽(짝수 번째)이 번갈아 나온다. 첫 꼭짓점은 위쪽(90°), 간격은 36°.
function StarShape.vertices(outer: unknown): { Point }
	local r = radius(outer)
	local inner = r * StarShape.INNER_RATIO
	local result = {}
	for index = 0, StarShape.POINTS * 2 - 1 do
		local angle = math.rad(90 + index * 36)
		local distance = if index % 2 == 0 then r else inner
		table.insert(result, { X = math.cos(angle) * distance, Y = math.sin(angle) * distance })
	end
	return result
end

-- 팔 5개. 팔 i의 끝은 바깥 꼭짓점 i, 밑변은 그 양옆 안쪽 꼭짓점이다.
function StarShape.arms(outer: unknown): { Arm }
	local points = StarShape.vertices(outer)
	local count = #points
	local result = {}
	for index = 1, count, 2 do
		local tip = points[index]
		local left = points[(index - 2) % count + 1]
		local right = points[index % count + 1]
		table.insert(result, {
			Tip = tip,
			Left = left,
			Right = right,
			Base = { X = (left.X + right.X) / 2, Y = (left.Y + right.Y) / 2 },
		})
	end
	return result
end

-- 가운데 원판 반지름: 안쪽 꼭짓점까지 덮는다
function StarShape.coreRadius(outer: unknown): number
	return radius(outer) * StarShape.INNER_RATIO
end

function StarShape.thickness(outer: unknown): number
	return radius(outer) * StarShape.THICKNESS_RATIO
end

-- 바깥 반지름: 평소 조각과 유성 조각
function StarShape.outerRadius(isMeteor: boolean): number
	return StarShape.DEFAULT_RADIUS * (if isMeteor then StarShape.METEOR_SCALE else 1)
end

return table.freeze(StarShape)
