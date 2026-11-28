--!strict

-- 게임 밸런스 값. 원본은 .claude/harness/spec.md의 "초기 밸런스 값" 표다.
-- 계산은 shared/Util의 Economy, Collect가 이 표를 인자로 받아 한다.

local Balance = table.freeze({
	-- 업그레이드 가격 = math.floor(Base * Growth ^ 현재 레벨)
	Price = table.freeze({
		Base = 10,
		Growth = 1.6,
	}),

	-- 효과 값 = Base + PerLevel * 레벨 (Cooldown은 MinCooldown 아래로 내려가지 않는다)
	Upgrades = table.freeze({
		Radius = table.freeze({ Base = 6, PerLevel = 1, MaxLevel = 10 }),
		Cooldown = table.freeze({ Base = 1.0, PerLevel = -0.075, MaxLevel = 10 }),
		Catch = table.freeze({ Base = 2, PerLevel = 1, MaxLevel = 8 }),
		Capacity = table.freeze({ Base = 20, PerLevel = 10, MaxLevel = 20 }),
	}),

	-- 시작 구역(StartZone)은 처음부터 해금되어 있고 UnlockCost를 쓰지 않는다.
	Zones = table.freeze({
		Beach = table.freeze({ Value = 1, RespawnSeconds = 3, MaxActive = 30, UnlockCost = 0 }),
		CloudForest = table.freeze({
			Value = 4,
			RespawnSeconds = 5,
			MaxActive = 30,
			UnlockCost = 300,
		}),
	}),
	StartZone = "Beach",

	RangeTolerance = 2, -- 판정 반경에 더하는 지연 보정 (studs)
	MinCooldown = 0.25, -- 휘두르기 쿨다운 하한 (초)
	MaxActiveShards = 60, -- 서버 전체 활성 조각 상한
})

return Balance
