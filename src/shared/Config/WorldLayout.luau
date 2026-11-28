--!strict

-- 월드 배치 표: 관측소 영역, 구역별 조각 스폰 영역, 구름숲 입구 장벽 (.claude/harness/plan.md D-S3-4).
-- 영역은 축 정렬 상자 { Center, Size }이고 단위는 studs. Sprint 4가 이 표로 회색 상자 맵을 만든다.
-- 구역은 하늘 위로 올라간다: 해변(지면) → 구름숲(높이 40).

local function vector(x: number, y: number, z: number)
	return table.freeze({ X = x, Y = y, Z = z })
end

local function box(center, size)
	return table.freeze({ Center = center, Size = size })
end

local WorldLayout = table.freeze({
	-- 환전은 캐릭터가 이 상자(+ 판정 허용 오차) 안에 있을 때만 된다
	Observatory = box(vector(0, 6, -60), vector(24, 12, 24)),

	Zones = table.freeze({
		Beach = table.freeze({
			SpawnArea = box(vector(0, 2, 0), vector(80, 2, 80)),
		}),
		CloudForest = table.freeze({
			SpawnArea = box(vector(0, 42, -160), vector(70, 2, 70)),
			-- 해금 전에는 막혀 있는 입구
			Barrier = box(vector(0, 20, -110), vector(40, 40, 2)),
		}),
	}),
})

return WorldLayout
