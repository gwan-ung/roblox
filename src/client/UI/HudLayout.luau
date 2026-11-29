--!strict

-- HUD 배치 (.claude/harness/plan.md Sprint 11 D-S11-10, tech-debt #17). 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다.
-- 화면 폭 → 유성우 타이머와 알림 상자(왼쪽 위 기준 픽셀). 넓은 화면에서는 지금처럼 가운데 위에 둔다.
-- 가운데 자리가 왼쪽 위 Stats 패널과 겹치면(좁은 휴대폰 화면) 그 상자는 Stats 아래 왼쪽 열로 내려가고,
-- 폭을 화면 폭 − 2 × MARGIN 이하로 줄인다. 타이머는 폭 772 px 미만, 알림은 932 px 미만에서 내려간다.

export type Box = { X: number, Y: number, Width: number, Height: number }
export type Layout = { Stats: Box, BagNotice: Box, Timer: Box, Notice: Box }

local HudLayout = {}

HudLayout.MARGIN = 16
HudLayout.GAP = 8
HudLayout.STATS = table.freeze({ X = 16, Y = 16, Width = 240, Height = 92 })
HudLayout.BAG_NOTICE = table.freeze({ X = 16, Y = 112, Width = 320, Height = 32 }) -- 가방이 가득 찼을 때만 보인다. 큰 가방 안내가 붙으면 두 줄 (Sprint 12 평가 #B)
HudLayout.TIMER = table.freeze({ Y = 16, Width = 260, Height = 36 }) -- 넓은 화면: 가운데
HudLayout.NOTICE = table.freeze({ Y = 60, Width = 420, Height = 32 }) -- 넓은 화면: 가운데

function HudLayout.overlaps(a: Box, b: Box): boolean
	return a.X < b.X + b.Width
		and b.X < a.X + a.Width
		and a.Y < b.Y + b.Height
		and b.Y < a.Y + a.Height
end

local function copy(box: any): Box
	return { X = box.X, Y = box.Y, Width = box.Width, Height = box.Height }
end

-- 화면 폭(px) → 배치. 폭이 숫자가 아니거나 0 이하면 가장 좁은 화면(320)으로 본다.
function HudLayout.place(screenWidth: unknown): Layout
	local width = if type(screenWidth) == "number"
			and screenWidth == screenWidth
			and screenWidth > 0
		then math.min(screenWidth, 100000)
		else 320
	local stats = copy(HudLayout.STATS)
	local bagNotice = copy(HudLayout.BAG_NOTICE)
	bagNotice.Width = math.min(bagNotice.Width, width - 2 * HudLayout.MARGIN)
	-- 왼쪽 열은 가방 알림 아래에서 시작한다(가방 알림이 보여도 가리지 않게)
	local columnY = bagNotice.Y + bagNotice.Height + HudLayout.GAP
	local maxWidth = math.max(width - 2 * HudLayout.MARGIN, 0)

	local function place(spec: any): Box
		local centered = {
			X = width / 2 - spec.Width / 2,
			Y = spec.Y,
			Width = spec.Width,
			Height = spec.Height,
		}
		if not HudLayout.overlaps(centered, stats) then
			return centered
		end
		local box = {
			X = HudLayout.MARGIN,
			Y = columnY,
			Width = math.min(spec.Width, maxWidth),
			Height = spec.Height,
		}
		columnY += spec.Height + HudLayout.GAP
		return box
	end

	local timer = place(HudLayout.TIMER)
	local notice = place(HudLayout.NOTICE)
	return { Stats = stats, BagNotice = bagNotice, Timer = timer, Notice = notice }
end

-- 가운데 패널(상점) 높이 (Sprint 12 평가 #2·#A). 패널이 화면 높이(위아래 MARGIN 제외)보다 크면 그 높이로 자르고
-- 줄은 스크롤한다(버튼 크기는 줄이지 않아 터치 44px를 지킨다). 제목 + 한 줄은 늘 보이게 MIN_PANEL_HEIGHT 아래로는 자르지 않는다.
-- 잘못된 화면 높이면 패널 높이 그대로.
HudLayout.MIN_PANEL_HEIGHT = 140

function HudLayout.panelHeight(screenHeight: unknown, panelHeight: number): number
	if
		type(screenHeight) ~= "number"
		or screenHeight ~= screenHeight
		or screenHeight <= 0
		or screenHeight == math.huge
	then
		return panelHeight
	end
	local available = (screenHeight :: number) - 2 * HudLayout.MARGIN
	return math.min(panelHeight, math.max(available, HudLayout.MIN_PANEL_HEIGHT))
end

return table.freeze(HudLayout)
