--!strict

-- Remote 호출 빈도 제한: 플레이어 × Remote별 1초 고정 창 카운터 (.claude/harness/plan.md D-S3-2).
-- 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다. 시각은 호출자가 넘긴다.

export type Limiter = {
	limits: { [string]: number }, -- Remote 이름 → 창당 허용 횟수
	window: number,
	counters: { [any]: { [string]: { start: number, count: number, warned: boolean } } },
}

local RateLimit = {}

RateLimit.WINDOW_SECONDS = 1

function RateLimit.new(limits: { [string]: number }): Limiter
	return { limits = table.clone(limits), window = RateLimit.WINDOW_SECONDS, counters = {} }
end

-- (허용 여부, 이번 창에서 처음 초과했는지). 처음 초과일 때만 경고 로그를 남기면 로그가 폭주하지 않는다.
-- 한도가 정해지지 않은 Remote는 허용하지 않는다.
function RateLimit.allow(
	limiter: Limiter,
	owner: any,
	remote: string,
	now: number
): (boolean, boolean)
	local limit = limiter.limits[remote]
	if limit == nil or type(now) ~= "number" or now ~= now then
		return false, false
	end
	local byRemote = limiter.counters[owner]
	if byRemote == nil then
		byRemote = {}
		limiter.counters[owner] = byRemote
	end
	local counter = byRemote[remote]
	if counter == nil or now - counter.start >= limiter.window or now < counter.start then
		counter = { start = now, count = 0, warned = false }
		byRemote[remote] = counter
	end
	if counter.count < limit then
		counter.count += 1
		return true, false
	end
	local firstExceed = not counter.warned
	counter.warned = true
	return false, firstExceed
end

-- 플레이어 퇴장 시 상태를 지운다.
function RateLimit.forget(limiter: Limiter, owner: any)
	limiter.counters[owner] = nil
end

return table.freeze(RateLimit)
