--!strict

-- HUD 배치 (.claude/harness/plan.md Sprint 11 D-S11-10, tech-debt #17). 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다.
-- 화면 폭 → 유성우 타이머와 알림 상자(왼쪽 위 기준 픽셀). 넓은 화면에서는 지금처럼 가운데 위에 둔다.
-- 가운데 자리가 왼쪽 위 Stats 패널과 겹치면(좁은 휴대폰 화면) 그 상자는 Stats 아래 왼쪽 열로 내려가고,
-- 폭을 화면 폭 − 2 × MARGIN 이하로 줄인다. 타이머는 폭 772 px 미만, 알림은 932 px 미만에서 내려간다.

export type Box = { X: number, Y: number, Width: number, Height: number }
export type Layout = { Stats: Box, BagNotice: Box, Timer: Box, Notice: Box, Guide: Box }

local HudLayout = {}

HudLayout.MARGIN = 16
HudLayout.GAP = 8
HudLayout.STATS = table.freeze({ X = 16, Y = 16, Width = 240, Height = 92 })
HudLayout.BAG_NOTICE = table.freeze({ X = 16, Y = 112, Width = 320, Height = 32 }) -- 가방이 가득 찼을 때만 보인다. 큰 가방 안내가 붙으면 두 줄 (Sprint 12 평가 #B)
HudLayout.TIMER = table.freeze({ Y = 16, Width = 260, Height = 36 }) -- 넓은 화면: 가운데
HudLayout.NOTICE = table.freeze({ Y = 60, Width = 420, Height = 32 }) -- 넓은 화면: 가운데
HudLayout.GUIDE = table.freeze({ Width = 300, MinWidth = 240, Height = 64 }) -- 첫 접속 안내 (Sprint 13)
HudLayout.MAX_BOTTOM = 240 -- 휴대폰 가로 화면에서 썸스틱·점프 버튼 위 (Sprint 11 평가 #10)
-- Shop 버튼(오른쪽 아래 기준). 터치면 점프 버튼 위로 올려 아래 면을 바닥에서 TouchBottom에 둔다 (D-S6-4)
-- Music: Shop 버튼 왼쪽의 ♪ 버튼(Sprint 15 D-S15-4). shopBoxes는 두 버튼을 함께 덮는다.
HudLayout.SHOP = table.freeze({
	Width = 120,
	Height = 56,
	Margin = 16,
	TouchBottom = 240,
	Music = table.freeze({ Width = 44, Gap = 8 }),
})

-- 화면 크기 → Shop 버튼이 올 수 있는 두 자리(마우스·터치). 높이가 잘못됐으면 빈 목록.
function HudLayout.shopBoxes(screenWidth: number, screenHeight: unknown): { Box }
	if
		type(screenHeight) ~= "number"
		or screenHeight ~= screenHeight
		or screenHeight <= 0
		or screenHeight == math.huge
	then
		return {}
	end
	local shop = HudLayout.SHOP
	local width = shop.Width + shop.Music.Gap + shop.Music.Width -- ♪ + Shop
	local x = screenWidth - shop.Margin - width
	local height = screenHeight :: number
	return {
		{ X = x, Y = height - shop.Margin - shop.Height, Width = width, Height = shop.Height },
		{
			X = x,
			Y = height - shop.TouchBottom - shop.Height,
			Width = width,
			Height = shop.Height,
		},
	}
end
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
-- screenHeight를 주면 첫 접속 안내 상자가 Shop 버튼 자리(마우스·터치 둘 다)도 피한다 (Sprint 13 평가 #1).
function HudLayout.place(screenWidth: unknown, screenHeight: unknown?): Layout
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

	-- 첫 접속 안내 (Sprint 13 D-S13-5, 변경 이력): 왼쪽 열 아래 → Stats 오른쪽 위 → Stats 오른쪽(y=60) 가운데
	-- 화면 안, 다른 상자와 겹치지 않고, 아래 끝 ≤ MAX_BOTTOM, 폭 ≥ MinWidth인 첫 자리. 없으면(세로 화면) 왼쪽 열 아래.
	-- 높이를 알면 Shop 버튼 아래 자리도 후보다(아래).
	local others = { stats, bagNotice, timer, notice }
	local besideX = stats.X + stats.Width + HudLayout.GAP
	local column: Box = {
		X = HudLayout.MARGIN,
		Y = columnY,
		Width = math.min(HudLayout.GUIDE.Width, maxWidth),
		Height = HudLayout.GUIDE.Height,
	}
	local candidates: { Box } = { column }
	-- y=60 자리는 가방 알림(y 112~)과 겹치지 않게 가방 알림 오른쪽에서 시작한다
	local beyondBag = bagNotice.X + bagNotice.Width + HudLayout.GAP
	for _, slot in { { X = besideX, Y = stats.Y }, { X = beyondBag, Y = HudLayout.NOTICE.Y } } do
		table.insert(candidates, {
			X = slot.X,
			Y = slot.Y,
			Width = math.min(HudLayout.GUIDE.Width, width - slot.X - HudLayout.MARGIN),
			Height = HudLayout.GUIDE.Height,
		})
	end
	-- 작은 휴대폰 가로(폭 568~647, Sprint 13 2차 평가 #1): 터치 Shop 버튼이 위쪽에 오므로 그 바로 아래(4 px)도 본다
	local shops = HudLayout.shopBoxes(width, screenHeight)
	for _, shopBox in shops do
		for _, x in { besideX, beyondBag } do
			table.insert(candidates, {
				X = x,
				Y = math.max(stats.Y, shopBox.Y + shopBox.Height + HudLayout.GAP / 2),
				Width = math.min(HudLayout.GUIDE.Width, width - x - HudLayout.MARGIN),
				Height = HudLayout.GUIDE.Height,
			})
		end
	end
	-- Shop 버튼과 겹치는 후보는 오른쪽 끝을 버튼 앞까지 줄인다(그래도 MinWidth 이상이어야 쓴다)
	for _, candidate in candidates do
		for _, shopBox in shops do
			if HudLayout.overlaps(candidate, shopBox) then
				candidate.Width = math.min(candidate.Width, shopBox.X - HudLayout.GAP - candidate.X)
			end
		end
	end
	for _, shopBox in shops do
		table.insert(others, shopBox)
	end
	-- 맞는 자리가 없으면 줄이기 전의 왼쪽 열 자리 (3차 평가 #1: 줄어든 폭을 그대로 쓰지 않는다)
	local guide: Box = {
		X = HudLayout.MARGIN,
		Y = columnY,
		Width = math.min(HudLayout.GUIDE.Width, maxWidth),
		Height = HudLayout.GUIDE.Height,
	}
	for _, candidate in candidates do
		local fits = candidate.Width >= HudLayout.GUIDE.MinWidth
			and candidate.X + candidate.Width <= width
			and candidate.Y + candidate.Height <= HudLayout.MAX_BOTTOM
		for _, other in others do
			fits = fits and not HudLayout.overlaps(candidate, other)
		end
		if fits then
			guide = candidate
			break
		end
	end
	return { Stats = stats, BagNotice = bagNotice, Timer = timer, Notice = notice, Guide = guide }
end

-- 상점 패널 폭 (Sprint 14 D-S14-3): 460과 (화면 폭 − 2 × MARGIN) 중 작은 값, 최소 SHOP_MIN_WIDTH. 잘못된 폭이면 460.
HudLayout.SHOP_PANEL_WIDTH = 460
HudLayout.SHOP_MIN_WIDTH = 288

function HudLayout.shopWidth(screenWidth: unknown): number
	if
		type(screenWidth) ~= "number"
		or screenWidth ~= screenWidth
		or screenWidth <= 0
		or screenWidth == math.huge
	then
		return HudLayout.SHOP_PANEL_WIDTH
	end
	local available = (screenWidth :: number) - 2 * HudLayout.MARGIN
	return math.max(HudLayout.SHOP_MIN_WIDTH, math.min(HudLayout.SHOP_PANEL_WIDTH, available))
end

-- 글자 크기 고르기 (Sprint 14 변경 이력): measure(size) = 그 크기의 글자 폭. maxSize부터 1씩 줄여 width 안에 드는 첫 크기,
-- minSize에서도 넘치면 (minSize, true) — 화면은 끝을 "…"로 자른다. width가 0 이하거나 잘못되면 (maxSize, false).
function HudLayout.fitSize(
	measure: (number) -> number,
	maxSize: number,
	minSize: number,
	width: unknown
): (number, boolean)
	if type(width) ~= "number" or width ~= width or width <= 0 then
		return maxSize, false
	end
	for size = maxSize, minSize, -1 do
		if measure(size) <= (width :: number) then
			return size, false
		end
	end
	return minSize, true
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
