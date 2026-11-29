--!strict

-- 보너스 섬 화면 문구 (.claude/harness/plan.md Sprint 9 D-S9-6). 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다.
-- 남은 시간과 보상 → 타이머 문구, 알림 문구. 숫자 포맷은 호출자가 넘긴 format(UiText.formatNumber)을 쓴다.

export type Notice = { Text: string, Kind: string } -- HudModel.Notice와 같은 모양

local BonusModel = {}

BonusModel.Text = table.freeze({
	Timer = "Bonus Island",
	Unreachable = "You can't reach this portal yet",
	SaveFailed = "Couldn't open the portal. Try again.",
})

local function seconds(value: unknown): number
	if type(value) ~= "number" or value ~= value or value <= 0 then
		return 0
	end
	return math.min(value :: number, 24 * 3600)
end

-- 남은 초를 올림해 "m:ss"
function BonusModel.clock(value: unknown): string
	local total = math.ceil(seconds(value))
	return string.format("%d:%02d", total // 60, total % 60)
end

function BonusModel.timerText(remaining: unknown): string
	return `{BonusModel.Text.Timer} {BonusModel.clock(remaining)}`
end

-- 들어갈 때: 첫 발견 보상이 있으면 알린다. 없으면 nil
function BonusModel.enterNotice(reward: unknown, format: (number) -> string, word: string): Notice?
	if type(reward) ~= "number" or reward ~= reward or reward <= 0 then
		return nil
	end
	return { Text = `Secret found! +{format(reward)} {word}`, Kind = "gain" }
end

function BonusModel.endNotice(earned: unknown, format: (number) -> string, word: string): Notice
	local amount = if type(earned) == "number"
			and earned == earned
			and earned > 0
		then earned
		else 0
	return { Text = `Bonus over! +{format(amount)} {word}`, Kind = "info" }
end

-- 포털을 쓸 수 없을 때 (ActionResult "EnterPortal"). 모르는 코드나 조용히 넘길 코드는 nil
function BonusModel.portalNotice(code: unknown, remaining: unknown): Notice?
	if code == "PortalRecharging" then
		return { Text = `The portal is recharging ({BonusModel.clock(remaining)})`, Kind = "warn" }
	elseif code == "PortalUnreachable" then
		return { Text = BonusModel.Text.Unreachable, Kind = "warn" }
	elseif code == "SaveRejected" then
		return { Text = BonusModel.Text.SaveFailed, Kind = "error" }
	end
	return nil
end

return table.freeze(BonusModel)
