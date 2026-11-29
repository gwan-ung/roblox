--!strict

-- MoveRules 테스트 (Sprint 11 TC1·TC2). 실제 Balance.Movement·WorldLayout·해금 순서로 검사한다.
local Balance = require("../../shared/Config/Balance")
local Economy = require("../../shared/Util/Economy")
local MoveRules = require("./MoveRules")
local WorldLayout = require("../../shared/Config/WorldLayout")

local R = Balance.Movement
local ORDER = Economy.zoneOrder(Balance)
local SPEED = MoveRules.Kind.Speed
local LOCKED = MoveRules.Kind.Locked

local function at(x: number, y: number, z: number)
	return { X = x, Y = y, Z = z }
end

local function judge(progress: any, from: any, seconds: any, to: any): string?
	local kind = MoveRules.judge(R, WorldLayout, ORDER, progress, from, seconds, to)
	return kind
end

-- TC1 속도 판정 (해변 위, 진행 1)
do
	local o = at(0, 3, 0)
	assert(judge(1, o, 0.5, at(8, 3, 0)) == nil, "TC1 걷기 8")
	assert(judge(1, o, 0.5, at(18, 3, 0)) == nil, "TC1 경계 18")
	assert(judge(1, o, 0.5, at(19, 3, 0)) == SPEED, "TC1 19는 위반")
	assert(judge(1, o, 0.5, at(0, 12, 0)) == nil, "TC1 위로 9")
	assert(judge(1, o, 0.5, at(0, 33, 0)) == SPEED, "TC1 위로 30은 위반")
	assert(judge(1, at(0, 200, 0), 0.5, at(0, 100, 0)) == nil, "TC1 아래로 100(낙하)")
	-- 위로 한도 경계(평가 #3): 0.5초 18, 2초 42 (RiseBase 10 + WalkSpeed 16 × 경과 초)
	assert(judge(1, o, 0.5, at(0, 21, 0)) == nil, "TC1 위로 18 경계")
	assert(judge(1, o, 0.5, at(0, 22, 0)) == SPEED, "TC1 위로 19는 위반")
	assert(judge(1, o, 2, at(0, 45, 0)) == nil, "TC1 2초 위로 42 경계")
	assert(judge(1, o, 2, at(0, 46, 0)) == SPEED, "TC1 2초 위로 43은 위반")
	-- 대각선은 수평 거리로 본다: (12, 13) → 17.7
	assert(judge(1, o, 0.5, at(12, 3, 13)) == nil, "TC1 대각선 17.7")
	-- 경과 시간
	assert(judge(1, o, 2, at(54, 3, 0)) == nil, "TC1 2초면 54까지")
	assert(judge(1, o, 2, at(55, 3, 0)) == SPEED, "TC1 2초에 55는 위반")
	local bads: { any } = { 0, -1, 0 / 0, math.huge, "x" }
	for _, bad in bads do
		assert(
			judge(1, o, bad, at(18, 3, 0)) == nil,
			`TC1 잘못된 경과({bad})는 0.5초 기준: 18 정상`
		)
		assert(
			judge(1, o, bad, at(19, 3, 0)) == SPEED,
			`TC1 잘못된 경과({bad})는 0.5초 기준: 19 위반`
		)
	end
	-- 잘못된 위치
	assert(judge(1, o, 0.5, at(0 / 0, 3, 0)) == SPEED, "TC1 NaN 위치")
	assert(judge(1, o, 0.5, at(math.huge, 3, 0)) == SPEED, "TC1 inf 위치")
	-- 처음(직전 없음)은 정상
	assert(judge(1, nil, 0.5, at(500, 3, 0)) == nil, "TC1 처음")
end

-- TC1 잠긴 구역
do
	local cloud = WorldLayout.Zones.CloudForest.Barrier
	local aurora = WorldLayout.Zones.AuroraPlateau.Barrier
	local cloudBack = cloud.Center.Z - cloud.Size.Z / 2
	local auroraBack = aurora.Center.Z - aurora.Size.Z / 2
	assert(math.abs(cloudBack + 206) < 1e-9, "TC1 구름숲 장벽 뒤쪽 면 z −206 (Sprint 16)")
	local function locked(progress: any, p: any): boolean
		return MoveRules.locked(WorldLayout, ORDER, progress, p)
	end
	assert(locked(1, at(0, 1, -206.01)), "TC1 진행 1: 장벽 너머")
	assert(locked(1, at(0, 41, -380)), "TC1 진행 1: 구름숲 바닥")
	assert(not locked(1, at(0, 1, -203)), "TC1 진행 1: 장벽 앞")
	assert(
		not locked(1, at(0, 1, -205.5)),
		"TC1 진행 1: 장벽 안쪽(앞면과 뒷면 사이)은 잠기지 않는다"
	)
	assert(not locked(1, at(0, 1, -206)), "TC1 진행 1: 뒷면 위는 잠기지 않는다")
	assert(not locked(1, at(0, 1, 0)), "TC1 진행 1: 해변")
	assert(not locked(2, at(0, 41, -380)), "TC1 진행 2: 구름숲 바닥")
	assert(locked(2, at(0, 81, auroraBack - 0.01)), "TC1 진행 2: 오로라 장벽 너머")
	assert(locked(2, at(0, 81, -660)), "TC1 진행 2: 오로라 바닥")
	assert(not locked(3, at(0, 81, -660)), "TC1 진행 3: 오로라 바닥")
	assert(not locked(3, at(0, 1, -2000)), "TC1 진행 3: 어디든 잠기지 않음")
	assert(not locked(1, at(0, 201, 300)), "TC1 보너스 섬")
	assert(locked(0 / 0, at(0, 41, -380)), "TC1 잘못된 진행 단계는 1")
	assert(locked(0, at(0, 41, -380)), "TC1 진행 0은 1")
	-- judge: 속도가 정상이어도 잠긴 곳이면 Locked
	assert(judge(1, at(0, 1, -200), 0.5, at(0, 1, -207)) == LOCKED, "TC1 걸어서 장벽 통과")
	assert(judge(2, at(0, 1, -200), 0.5, at(0, 1, -207)) == nil, "TC1 해금하면 지나간다")
end

-- TC2 기록기
do
	local log = MoveRules.newLog()
	for i = 1, 5 do
		MoveRules.record(log, "A", i, if i == 3 then LOCKED else SPEED, i * 10)
	end
	assert(#MoveRules.flush(log, R, 10) == 0, "TC2 10초 전에는 요약 없음")
	local summaries = MoveRules.flush(log, R, 11)
	assert(#summaries == 1, "TC2 요약 1번")
	local s = summaries[1]
	assert(s.Key == "A" and s.Count == 5 and s.MaxDistance == 50, "TC2 횟수 5, 최대 거리 50")
	assert(s.Speed == 4 and s.Locked == 1, "TC2 종류별 수")
	assert(#MoveRules.flush(log, R, 30) == 0, "TC2 꺼낸 뒤에는 비었다")
	MoveRules.record(log, "A", 40, SPEED, 0 / 0)
	MoveRules.record(log, "B", 41, SPEED, 7)
	local next = MoveRules.flush(log, R, 50)
	assert(
		#next == 1 and next[1].Key == "A" and next[1].MaxDistance == 0,
		"TC2 새 창, NaN 거리는 0"
	)
	assert(#MoveRules.flush(log, R, 51) == 1, "TC2 플레이어끼리 따로 센다")
	MoveRules.record(log, "C", 60, SPEED, 1)
	MoveRules.forget(log, "C")
	assert(#MoveRules.flush(log, R, 100) == 0, "TC2 나간 플레이어는 버린다")
end
