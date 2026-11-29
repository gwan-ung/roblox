--!strict

-- 유성우 일정 (.claude/harness/plan.md Sprint 7 D-S7-3). 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다.
-- 서버 시작부터 지난 초를 받아 지금 상태와 그 상태가 끝날 때까지 남은 초를 돌려준다. 규칙은 Balance.Shower다.
-- 첫 유성우는 FirstStart초에, 그 뒤로 Interval초마다 시작한다. 시작 Warning초 전부터 예고(Warning) 상태다.

export type Rules = { FirstStart: number, Interval: number, Warning: number, Duration: number }
export type State = {
	Phase: string, -- Idle | Warning | Shower
	Remaining: number, -- 이 상태가 끝날 때까지 남은 초 (유한, 0 이상)
	ShowerStart: number, -- 지금 유성우의 시작 시각, 유성우가 아니면 다음 유성우의 시작 시각 (지난 초 기준)
}

local MeteorSchedule = {}

MeteorSchedule.Phase = table.freeze({ Idle = "Idle", Warning = "Warning", Shower = "Shower" })

local Phase = MeteorSchedule.Phase

-- 음수·NaN·inf는 서버가 막 시작한 것(0초)으로 본다
local function sanitize(elapsed: unknown): number
	if type(elapsed) ~= "number" or elapsed ~= elapsed or elapsed == math.huge or elapsed < 0 then
		return 0
	end
	return elapsed :: number
end

function MeteorSchedule.at(rules: Rules, rawElapsed: unknown): State
	local elapsed = sanitize(rawElapsed)
	-- 가장 최근에 시작한(또는 아직 시작 전이면 첫) 유성우의 시작 시각
	local start = rules.FirstStart
	if elapsed >= rules.FirstStart then
		start += math.floor((elapsed - rules.FirstStart) / rules.Interval) * rules.Interval
	end
	if elapsed >= start and elapsed < start + rules.Duration then
		return {
			Phase = Phase.Shower,
			Remaining = start + rules.Duration - elapsed,
			ShowerStart = start,
		}
	end
	local nextStart = if elapsed < start then start else start + rules.Interval
	if elapsed >= nextStart - rules.Warning then
		return { Phase = Phase.Warning, Remaining = nextStart - elapsed, ShowerStart = nextStart }
	end
	return {
		Phase = Phase.Idle,
		Remaining = nextStart - rules.Warning - elapsed,
		ShowerStart = nextStart,
	}
end

-- Studio 디버그용: phase가 바로 시작되는 "지난 초" 값. 이미 그 상태면 지금 값을 돌려준다.
-- Warning → 다음 예고 시작, Shower → 다음(또는 지금) 유성우 시작, Idle → 지금 유성우가 끝나는 시각.
function MeteorSchedule.startOf(rules: Rules, rawElapsed: unknown, phase: string): number
	local elapsed = sanitize(rawElapsed)
	local state = MeteorSchedule.at(rules, elapsed)
	if state.Phase == phase then
		return elapsed
	elseif phase == Phase.Shower then
		return state.ShowerStart
	elseif phase == Phase.Warning then
		local start = if state.Phase == Phase.Shower
			then state.ShowerStart + rules.Interval
			else state.ShowerStart
		return start - rules.Warning
	end
	-- Idle: 유성우 중이면 끝나는 시각, 예고 중이면 그 유성우가 끝나는 시각
	return state.ShowerStart + rules.Duration
end

return table.freeze(MeteorSchedule)
