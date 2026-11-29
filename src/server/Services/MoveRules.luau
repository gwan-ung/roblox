--!strict

-- 이동 검사 규칙 (.claude/harness/plan.md Sprint 11 D-S11-2·3·5, spec L1·L2·L6·L8).
-- 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다. 기준 값(Balance.Movement)과 배치 표(WorldLayout)는 인자로 받는다.
--   judge: 직전 정상 위치 → 현재 위치가 정상인지, 속도 위반(Speed)인지, 잠긴 구역(Locked)인지.
--   기록기: 위반을 플레이어마다 LogInterval 동안 모았다가 요약 하나로 돌려준다(로그 스팸 방지).

export type Vector = { X: number, Y: number, Z: number }
export type Rules = {
	CheckInterval: number,
	WalkSpeed: number,
	SpeedFactor: number,
	Slack: number,
	RiseBase: number,
	LogInterval: number,
}
export type Summary =
	{ Key: any, Count: number, MaxDistance: number, Speed: number, Locked: number }
type Window = { Start: number, Count: number, MaxDistance: number, Speed: number, Locked: number }
export type Log = { [any]: Window }

local MoveRules = {}

MoveRules.Kind = table.freeze({ Speed = "Speed", Locked = "Locked" })

local function finite(value: unknown): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function finiteVector(v: any): boolean
	return type(v) == "table" and finite(v.X) and finite(v.Y) and finite(v.Z)
end

-- 경과 초. 0 이하·NaN·inf(서버 시계 이상)는 확인 간격으로 본다.
function MoveRules.elapsed(rules: Rules, seconds: unknown): number
	if not finite(seconds) or (seconds :: number) <= 0 then
		return rules.CheckInterval
	end
	return seconds :: number
end

-- 수평 허용 거리와 위로 허용 높이
function MoveRules.limits(rules: Rules, seconds: unknown): (number, number)
	local t = MoveRules.elapsed(rules, seconds)
	return rules.WalkSpeed * rules.SpeedFactor * t + rules.Slack,
		rules.RiseBase + rules.WalkSpeed * t
end

local function insideHorizontally(box: any, p: Vector): boolean
	return math.abs(p.X - box.Center.X) <= box.Size.X / 2
		and math.abs(p.Z - box.Center.Z) <= box.Size.Z / 2
end

-- 잠긴 구역: 해금 순서에서 진행 단계 다음 구역으로 가는 장벽의 뒤쪽 면 너머(z가 더 작은 곳).
-- 보너스 섬 바닥 위는 항상 열려 있다. 진행 단계가 잘못된 값이면 1(해변만)로 본다.
function MoveRules.locked(
	layout: any,
	order: { string },
	progress: unknown,
	position: Vector
): boolean
	if layout.BonusIsland and insideHorizontally(layout.BonusIsland.Ground, position) then
		return false
	end
	local level = if finite(progress) then math.max(1, math.floor(progress :: number)) else 1
	local nextZone = order[level + 1]
	local info = nextZone and layout.Zones[nextZone]
	local barrier = info and info.Barrier
	if barrier == nil then
		return false
	end
	return position.Z < barrier.Center.Z - barrier.Size.Z / 2
end

-- 판정. previous가 없으면(처음) 정상. 반환: (위반 종류 또는 nil, 수평 이동 거리)
function MoveRules.judge(
	rules: Rules,
	layout: any,
	order: { string },
	progress: unknown,
	previous: Vector?,
	seconds: unknown,
	current: Vector
): (string?, number)
	if not finiteVector(current) then
		return MoveRules.Kind.Speed, 0
	end
	local distance = 0
	if previous and finiteVector(previous) then
		local dx, dz = current.X - previous.X, current.Z - previous.Z
		distance = math.sqrt(dx * dx + dz * dz)
		local horizontal, rise = MoveRules.limits(rules, seconds)
		if distance > horizontal or current.Y - previous.Y > rise then
			return MoveRules.Kind.Speed, distance
		end
	end
	if MoveRules.locked(layout, order, progress, current) then
		return MoveRules.Kind.Locked, distance
	end
	return nil, distance
end

-- 추적 상태 (평가 #6·#8) ------------------------------------------------------
-- 플레이어 한 명의 마지막 정상 위치(Last), 그 시각(At), 검사를 쉬는 끝 시각(GraceUntil).
-- 게임이 캐릭터를 옮기면 reset(옮긴 위치)으로 그 위치를 정상으로 두고 잠깐 쉰다. 쉬는 동안의 위치(서버가 옮기기 전
-- 클라이언트의 옛 위치)는 보지 않고, 쉰 뒤 첫 위치는 옮긴 위치와 비교한다(경과 시간은 reset부터 센다).
export type Track = { Last: Vector?, At: number, GraceUntil: number }

function MoveRules.newTrack(now: number): Track
	return { Last = nil, At = now, GraceUntil = now }
end

function MoveRules.reset(track: Track, now: number, graceSeconds: number, at: Vector?)
	track.Last = if at and finiteVector(at) then { X = at.X, Y = at.Y, Z = at.Z } else nil
	track.At = now
	track.GraceUntil = now + graceSeconds
end

-- 한 번 확인한다. 반환: (위반 종류 또는 nil, 거리, 되돌릴 위치 또는 nil)
-- alive가 아니면(캐릭터 없음·사망) 판정하지 않고 시각만 맞춘다. 쉬는 중이면 아무것도 바꾸지 않는다.
function MoveRules.step(
	track: Track,
	rules: Rules,
	layout: any,
	order: { string },
	progress: unknown,
	now: number,
	position: Vector?,
	alive: boolean
): (string?, number, Vector?)
	if now < track.GraceUntil then
		return nil, 0, nil
	end
	if not alive or position == nil then
		track.At = now
		return nil, 0, nil
	end
	local kind, distance =
		MoveRules.judge(rules, layout, order, progress, track.Last, now - track.At, position)
	track.At = now
	if kind == nil then
		track.Last = { X = position.X, Y = position.Y, Z = position.Z }
		return nil, distance, nil
	end
	local back = track.Last
	if back and MoveRules.locked(layout, order, progress, back) then
		-- 되돌릴 위치도 잠긴 곳이면(데이터를 읽기 전에 들어간 경우) 되돌릴 위치가 없다고 본다: 서비스가 시작 지점으로 보낸다 (2차 평가 #1)
		track.Last = nil
		back = nil
	end
	return kind, distance, back
end

-- 기록기 ----------------------------------------------------------------

function MoveRules.newLog(): Log
	return {}
end

-- 위반 하나를 key(플레이어)의 창에 더한다. 창은 첫 위반 시각부터 LogInterval초다.
function MoveRules.record(log: Log, key: any, now: number, kind: string, distance: number)
	local window = log[key]
	if window == nil then
		window = { Start = now, Count = 0, MaxDistance = 0, Speed = 0, Locked = 0 }
		log[key] = window
	end
	window.Count += 1
	window.MaxDistance = math.max(window.MaxDistance, if finite(distance) then distance else 0)
	if kind == MoveRules.Kind.Locked then
		window.Locked += 1
	else
		window.Speed += 1
	end
end

-- LogInterval이 지난 창을 요약으로 꺼내고 지운다. 순서는 Start 순.
function MoveRules.flush(log: Log, rules: Rules, now: number): { Summary }
	local ready = {}
	for key, window in log do
		if now - window.Start >= rules.LogInterval then
			table.insert(ready, {
				Key = key,
				Count = window.Count,
				MaxDistance = window.MaxDistance,
				Speed = window.Speed,
				Locked = window.Locked,
				Start = window.Start,
			})
		end
	end
	table.sort(ready, function(a, b)
		return a.Start < b.Start
	end)
	local summaries: { Summary } = {}
	for _, item in ready do
		log[item.Key] = nil
		table.insert(summaries, {
			Key = item.Key,
			Count = item.Count,
			MaxDistance = item.MaxDistance,
			Speed = item.Speed,
			Locked = item.Locked,
		})
	end
	return summaries
end

-- 플레이어가 나가면 창을 버린다
function MoveRules.forget(log: Log, key: any)
	log[key] = nil
end

return table.freeze(MoveRules)
