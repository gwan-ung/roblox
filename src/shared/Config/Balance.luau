--!strict

-- 게임 밸런스 값. 원본은 .claude/harness/spec.md(유성우)와 archive/spec-mvp.md의 "초기 밸런스 값" 표다.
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
	-- Order는 해금 순서다(1부터 빈틈없이). 이전 순서의 구역을 해금해야 다음 구역을 해금할 수 있다 (Sprint 8 Z5).
	Zones = table.freeze({
		Beach = table.freeze({
			Value = 1,
			RespawnSeconds = 3,
			MaxActive = 60, -- Sprint 16: 넓어진 맵(면적 4배)에 2배
			UnlockCost = 0,
			Order = 1,
		}),
		CloudForest = table.freeze({
			Value = 4,
			RespawnSeconds = 5,
			MaxActive = 60, -- Sprint 16: 넓어진 맵(면적 4배)에 2배
			UnlockCost = 300,
			Order = 2,
		}),
		AuroraPlateau = table.freeze({
			Value = 12,
			RespawnSeconds = 7,
			MaxActive = 60, -- Sprint 16: 넓어진 맵(면적 4배)에 2배
			UnlockCost = 2500,
			Order = 3,
		}),
	}),
	StartZone = "Beach",

	RangeTolerance = 2, -- 판정 반경에 더하는 지연 보정 (studs)
	MinCooldown = 0.25, -- 휘두르기 쿨다운 하한 (초)
	MaxActiveShards = 240, -- 서버 전체 활성 조각 상한 (평소 180 + 유성 조각 구역마다 20, Sprint 16)

	-- 유성우 (Sprint 7). 시각은 서버 시작부터 지난 초다.
	-- 첫 유성우는 FirstStart초에 시작하고, 그 뒤로 Interval초마다 시작한다. 시작 Warning초 전부터 예고한다.
	Shower = table.freeze({
		FirstStart = 180,
		Interval = 480,
		Warning = 30,
		Duration = 60,
		MaxPerZone = 20, -- 유성우 동안 구역마다 동시에 떠 있는 유성 조각 상한 (Sprint 16: 10 → 20)
		RespawnSeconds = 2,
		ValueMultiplier = 5, -- 유성 조각 가치 = 구역 Value × 배율
		BagSuffix = "Meteor", -- 가방 키 = 구역 이름 + BagSuffix (예: BeachMeteor, D-S7-1)
	}),

	-- 숨은 보너스 구역 (Sprint 9). 보너스 별 가치 = 포털 구역 Value × ValueMultiplier, 첫 발견 = Value × DiscoveryMultiplier.
	Bonus = table.freeze({
		Cooldown = 1200, -- 같은 포털을 다시 쓸 수 있을 때까지 (초)
		Duration = 45, -- 섬에 머무는 시간 (초)
		Count = 30, -- 한 번에 생기는 보너스 별 수 (다시 생기지 않는다)
		ValueMultiplier = 3,
		DiscoveryMultiplier = 100,
	}),

	-- 이동 검사 (Sprint 11). 서버가 CheckInterval초마다 직전 정상 위치와 비교한다.
	-- 수평 허용 = WalkSpeed × SpeedFactor × 경과 초 + Slack, 위로 허용 = RiseBase + WalkSpeed × 경과 초, 아래로는 제한 없음.
	-- 위반 요약은 플레이어마다 LogInterval초에 한 번까지 남긴다.
	Movement = table.freeze({
		CheckInterval = 0.5,
		WalkSpeed = 16, -- Roblox 기본 걷기 속도. 속도를 올리는 아이템이 생기면 함께 바꾼다
		SpeedFactor = 1.5,
		Slack = 6,
		RiseBase = 10,
		LogInterval = 10,
	}),
})

return Balance
