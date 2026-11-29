--!strict

-- 유성우 화면 모델 (.claude/harness/plan.md Sprint 7 D-S7-5). 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다.
-- 서버가 보낸 상태(phase)와 그 상태가 끝날 때까지 남은 초 → 타이머 문구, 상태가 바뀔 때의 알림.
-- 대기 상태의 남은 초는 예고가 시작될 때까지다. 타이머는 유성우 시작까지 세므로 예고 시간(rules.Warning)을 더한다.
-- 유성우 화면 문구는 여기 한곳에 둔다(UiText 주석의 화면 전용 문구 규칙). Phase 값은 shared/Config/ShowerNames와 같다
-- (ShowerModel.spec이 확인, Sprint 11 tech-debt #17).

export type Rules = { Warning: number }
export type Notice = { Text: string, Kind: string } -- HudModel.Notice와 같은 모양

local ShowerModel = {}

ShowerModel.Phase = table.freeze({ Idle = "Idle", Warning = "Warning", Shower = "Shower" })

local Phase = ShowerModel.Phase
local SHOWER_TEXT = "Meteor shower!"

ShowerModel.Text = table.freeze({
	Next = "Next meteor shower",
	Shower = SHOWER_TEXT, -- 유성우 중 타이머
	Started = SHOWER_TEXT, -- 유성우 시작 알림 (같은 문구를 한 번만 정의한다)
	Ended = "The meteor shower has ended",
})

local function seconds(value: unknown): number
	if type(value) ~= "number" or value ~= value or value <= 0 then
		return 0
	end
	return math.min(value :: number, 24 * 3600) -- inf나 비정상적으로 큰 값은 하루로 자른다
end

-- 모르는 상태는 대기로 본다
function ShowerModel.phase(value: unknown): string
	return if value == Phase.Warning or value == Phase.Shower then value :: string else Phase.Idle
end

-- 남은 초를 올림해 "m:ss"로. 0 이하·NaN은 "0:00".
function ShowerModel.clock(value: unknown): string
	local total = math.ceil(seconds(value))
	return string.format("%d:%02d", total // 60, total % 60)
end

-- 타이머 문구. 대기·예고는 유성우 시작까지, 유성우는 끝날 때까지 센다.
function ShowerModel.timerText(rules: Rules, rawPhase: unknown, remaining: unknown): string
	local phase = ShowerModel.phase(rawPhase)
	if phase == Phase.Shower then
		return `{ShowerModel.Text.Shower} {ShowerModel.clock(remaining)}`
	end
	local untilShower = seconds(remaining) + if phase == Phase.Idle then rules.Warning else 0
	return `{ShowerModel.Text.Next} {ShowerModel.clock(untilShower)}`
end

-- 상태가 바뀔 때만 알림. 처음 받은 상태(previous가 nil)는 알리지 않는다.
function ShowerModel.notice(rules: Rules, previous: unknown, rawPhase: unknown): Notice?
	local phase = ShowerModel.phase(rawPhase)
	if previous == nil or ShowerModel.phase(previous) == phase then
		return nil
	elseif phase == Phase.Warning then
		return { Text = `Meteor shower in {rules.Warning}s — empty your bag!`, Kind = "warn" }
	elseif phase == Phase.Shower then
		return { Text = ShowerModel.Text.Started, Kind = "info" }
	elseif ShowerModel.phase(previous) == Phase.Shower then
		return { Text = ShowerModel.Text.Ended, Kind = "info" }
	end
	return nil
end

return table.freeze(ShowerModel)
