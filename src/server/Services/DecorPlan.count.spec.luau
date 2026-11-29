--!strict

-- DecorPlan 테스트 TC3 (Sprint 10): 개수·광원·결정성, 그리고 회전 경계 상자. 배치 규칙(TC1·TC2)은 DecorPlan.spec.luau.
local DecorGeometry = require("./DecorGeometry")
local DecorPlan = require("./DecorPlan")
local DecorProps = require("./DecorProps")
local DecorShapes = require("./DecorShapes")
local WorldLayout = require("../../shared/Config/WorldLayout")

local EPS = 1e-6
local KIT = { Geometry = DecorGeometry, Shapes = DecorShapes, Props = DecorProps }
local items = DecorPlan.build(WorldLayout, KIT)

-- TC3 개수와 결정성
do
	local total = 0
	local perPlace: { [string]: number } = {}
	local lights: { [string]: number } = {}
	for _, item in items do
		total += #item.Parts
		perPlace[item.Place] = (perPlace[item.Place] or 0) + #item.Parts
		for _, part in item.Parts do
			if part.Light then
				lights[item.Place] = (lights[item.Place] or 0) + 1
				assert(
					part.Light.Range > 0 and part.Light.Range <= 16,
					`TC3 {item.Name} 광원 범위`
				)
			end
		end
	end
	-- Sprint 16 D-S16-6: 맵(MapPlan) + 장식 ≤ 942(넓히기 전 377의 2.5배). 장식만은 880, 곳마다 265(넓히기 전 실측 최대 106의 2.5배)
	assert(total <= 880, `TC3 장식 파트 880개 이하 (실제 {total})`)
	for place, count in perPlace do
		assert(count <= 265, `TC3 {place} 파트 265개 이하 (실제 {count})`) -- 넓히기 전 최대 106의 2.5배 (Sprint 16 평가 #6)
	end
	for place, count in lights do
		assert(count <= 8, `TC3 {place} 광원 8개 이하 (실제 {count})`)
	end
	local again = DecorPlan.build(WorldLayout, KIT)
	assert(#again == #items, "TC3 결정성: 개수")
	for index, item in items do
		local other = again[index]
		assert(
			other.Name == item.Name and #other.Parts == #item.Parts,
			`TC3 결정성: {item.Name}`
		)
		for k, part in item.Parts do
			local o = other.Parts[k]
			assert(
				o.Position.X == part.Position.X
					and o.Position.Y == part.Position.Y
					and o.Position.Z == part.Position.Z,
				`TC3 결정성: {item.Name} 위치`
			)
		end
	end
	-- 이름은 겹치지 않는다
	local names = {}
	for _, item in items do
		assert(names[item.Name] == nil, `TC3 이름 중복 {item.Name}`)
		names[item.Name] = true
	end
end

-- 경계 상자: 회전하지 않은 파트는 크기 그대로, 90도 세운 원기둥은 축이 바뀐다
do
	local lo, hi = DecorGeometry.bounds({
		Position = { X = 0, Y = 0, Z = 0 },
		Size = { X = 2, Y = 4, Z = 6 },
		Rotation = { X = 0, Y = 0, Z = 0 },
	})
	assert(
		math.abs(hi.X - 1) < EPS and math.abs(hi.Y - 2) < EPS and math.abs(lo.Z + 3) < EPS,
		"bounds 회전 없음"
	)
	local lo2, hi2 = DecorGeometry.bounds({
		Position = { X = 0, Y = 0, Z = 0 },
		Size = { X = 8, Y = 1, Z = 1 },
		Rotation = { X = 0, Y = 0, Z = 90 },
	})
	assert(
		math.abs(hi2.Y - 4) < EPS and math.abs(hi2.X - 0.5) < EPS and math.abs(lo2.Y + 4) < EPS,
		"bounds 세운 원기둥"
	)
end
