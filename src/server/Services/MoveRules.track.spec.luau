--!strict

-- MoveRules 추적 상태·기록기 테스트 (Sprint 11 TC2, 평가 #5·#6·#8): 쉬기, 옮긴 위치 기준 판정, 되돌릴 위치, 최대 거리.
local Balance = require("../../shared/Config/Balance")
local Economy = require("../../shared/Util/Economy")
local MoveRules = require("./MoveRules")
local WorldLayout = require("../../shared/Config/WorldLayout")

local R = Balance.Movement
local ORDER = Economy.zoneOrder(Balance)
local SPEED = MoveRules.Kind.Speed
local LOCKED = MoveRules.Kind.Locked
local GRACE = 1

local function at(x: number, y: number, z: number)
	return { X = x, Y = y, Z = z }
end

local function step(
	track: any,
	progress: number,
	now: number,
	p: any,
	alive: boolean?
): (string?, any)
	local kind, _, back = MoveRules.step(
		track,
		R,
		WorldLayout,
		ORDER,
		progress,
		now,
		p,
		if alive == nil then true else alive
	)
	return kind, back
end

-- 캐릭터 생성: 쉬는 동안은 보지 않고, 쉰 뒤 첫 위치를 정상으로 받는다
do
	local t = MoveRules.newTrack(0)
	MoveRules.reset(t, 0, GRACE, nil)
	assert(step(t, 1, 0.5, at(500, 3, 0)) == nil, "#6 쉬는 중에는 보지 않는다")
	assert(t.Last == nil, "#6 쉬는 중에는 정상 위치를 바꾸지 않는다")
	assert(
		step(t, 1, 1.5, at(0, 3, 66)) == nil and t.Last and t.Last.Z == 66,
		"#6 쉰 뒤 첫 위치 = 정상"
	)
	assert(step(t, 1, 2.0, at(8, 3, 66)) == nil, "#6 이어서 걷기")
	local kind, back = step(t, 1, 2.5, at(60, 3, 66))
	assert(
		kind == SPEED and back and back.X == 8 and back.Z == 66,
		"#6 순간이동은 마지막 정상 위치로"
	)
	assert(t.Last and t.Last.X == 8, "#6 위반은 정상 위치를 바꾸지 않는다")
end

-- 게임이 옮김(보너스 섬): 옮긴 위치를 정상으로 두고, 쉰 뒤에는 그 위치와 비교한다 (평가 #8)
do
	local t = MoveRules.newTrack(0)
	MoveRules.reset(t, 0, GRACE, at(0, 3, 66))
	assert(step(t, 1, 10, at(0, 3, 66)) == nil, "준비: 해변")
	MoveRules.reset(t, 10, GRACE, at(0, 203, 270)) -- 섬으로 옮겼다
	assert(
		step(t, 1, 10.5, at(0, 3, 66)) == nil,
		"#8 쉬는 중 옛 위치(복제 전)는 보지 않는다"
	)
	-- 쉰 뒤: 섬 도착 지점에서 1.5초 동안 걸은 거리(허용 16×1.5×1.5+6 = 42)는 정상
	assert(step(t, 1, 11.5, at(0, 203, 300)) == nil, "#8 섬에서 걷기는 정상")
	MoveRules.reset(t, 20, GRACE, at(100, 3.5, 94)) -- 포털 앞으로 돌려보냄
	local kind, back = step(t, 1, 21.0, at(0, 3, 0))
	assert(
		kind == SPEED and back and back.X == 100,
		"#8 쉰 직후 순간이동도 옮긴 위치와 비교해 잡는다"
	)
end

-- 캐릭터 없음·사망: 판정하지 않고 시각만 맞춘다
do
	local t = MoveRules.newTrack(0)
	assert(step(t, 1, 1, at(0, 3, 0)) == nil, "준비")
	assert(step(t, 1, 5, nil, false) == nil and t.At == 5, "#6 캐릭터 없음은 시각만")
	assert(step(t, 1, 5.5, at(17, 3, 0)) == nil, "#6 다시 생긴 뒤 0.5초 기준으로 판정")
end

-- 정상 위치를 모르는 채로 잠긴 곳 → 되돌릴 위치 없음(서비스가 시작 지점으로 보낸다)
do
	local t = MoveRules.newTrack(0)
	local kind, back = step(t, 1, 1, at(0, 41, -380))
	assert(kind == LOCKED and back == nil, "#6 처음부터 잠긴 곳은 되돌릴 위치 없음")
end

-- 잘못된 reset 위치는 버린다
do
	local t = MoveRules.newTrack(0)
	MoveRules.reset(t, 0, GRACE, at(0 / 0, 3, 0))
	assert(t.Last == nil, "#6 NaN 위치는 정상 위치로 받지 않는다")
end

-- 기록기: 최대 거리는 들어온 순서와 상관없이 최댓값 (평가 #5)
do
	local log = MoveRules.newLog()
	for _, d in { 30, 50, 10 } do
		MoveRules.record(log, "A", 1, SPEED, d)
	end
	local s = MoveRules.flush(log, R, 20)[1]
	assert(s.MaxDistance == 50, `#5 최댓값 50 ({s.MaxDistance})`)
end

-- 리스폰: 정상 위치가 있어도 reset(nil)은 옛 위치를 지운다 (2차 평가 #3a)
do
	local t = MoveRules.newTrack(0)
	assert(step(t, 2, 1, at(0, 41, -380)) == nil, "준비: 구름숲")
	MoveRules.reset(t, 5, GRACE, nil) -- 죽고 다시 생겼다
	assert(t.Last == nil, "#3a reset(nil)은 옛 위치를 지운다")
	assert(step(t, 2, 6.5, at(0, 3, 66)) == nil, "#3a 해변 리스폰은 정상")
end

-- 위반 직후에도 시각을 맞춘다: 다음 확인의 허용 거리가 커지지 않는다 (2차 평가 #3b)
do
	local t = MoveRules.newTrack(0)
	assert(step(t, 1, 1, at(0, 3, 0)) == nil, "준비")
	assert(step(t, 1, 1.5, at(60, 3, 0)) == SPEED and t.At == 1.5, "#3b 위반 뒤 At 갱신")
	assert(
		step(t, 1, 2.0, at(19, 3, 0)) == SPEED,
		"#3b 다음 확인도 0.5초 기준(19는 위반)"
	)
end

-- alive가 아니면 판정하지 않는다 (2차 평가 #3c)
do
	local t = MoveRules.newTrack(0)
	assert(step(t, 1, 1, at(0, 3, 0)) == nil, "준비")
	assert(
		step(t, 1, 1.5, at(500, 3, 0), false) == nil,
		"#3c 죽은 캐릭터는 판정하지 않는다"
	)
end

-- 잠긴 위반인데 되돌릴 위치도 잠긴 곳이면 되돌릴 위치 없음(시작 지점으로) (2차 평가 #1)
do
	local t = MoveRules.newTrack(0)
	assert(
		step(t, 3, 1, at(0, 1, -210)) == nil,
		"준비: 데이터 읽기 전(잠긴 검사 없음)"
	)
	local kind, back = step(t, 1, 1.5, at(0, 1, -211))
	assert(
		kind == LOCKED and back == nil and t.Last == nil,
		"#1 잠긴 곳으로 되돌리지 않는다"
	)
end
