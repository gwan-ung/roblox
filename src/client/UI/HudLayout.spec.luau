--!strict

-- HudLayout 테스트 (Sprint 11 TC6, tech-debt #17): 좁은 화면에서 타이머·알림이 Stats 패널과 서로 겹치지 않고 화면 안에 있다.
local HudLayout = require("./HudLayout")

local function inside(box: HudLayout.Box, width: number): boolean
	return box.X >= 0 and box.X + box.Width <= width and box.Y >= 0
end

local function noOverlaps(layout: HudLayout.Layout): boolean
	local boxes = { layout.Stats, layout.BagNotice, layout.Timer, layout.Notice }
	for i = 1, #boxes do
		for j = i + 1, #boxes do
			if HudLayout.overlaps(boxes[i], boxes[j]) then
				return false
			end
		end
	end
	return true
end

-- 좁은 화면: 겹치지 않고 화면 안
for _, width in { 320, 375, 414, 600, 771, 800, 931 } do
	local layout = HudLayout.place(width)
	assert(noOverlaps(layout), `폭 {width}: 겹치지 않는다`)
	for name, box in layout :: any do
		assert(inside(box, width), `폭 {width}: {name}이 화면 안`)
	end
end

-- 넓은 화면(772 이상): 타이머는 지금처럼 가운데 위
for _, width in { 772, 1024, 1366, 1920 } do
	local layout = HudLayout.place(width)
	assert(
		math.abs(layout.Timer.X + layout.Timer.Width / 2 - width / 2) < 1e-9
			and layout.Timer.Y == 16,
		`폭 {width}: 타이머 가운데 위`
	)
	assert(layout.Timer.Width == 260, `폭 {width}: 타이머 폭 그대로`)
	assert(noOverlaps(layout), `폭 {width}: 겹치지 않는다`)
end
-- 알림은 932 이상에서 가운데(그보다 좁으면 Stats와 겹쳐 왼쪽 열로 내려간다)
for _, width in { 932, 1366 } do
	local notice = HudLayout.place(width).Notice
	assert(notice.Y == 60 and notice.Width == 420, `폭 {width}: 알림 가운데 그대로`)
end

-- 경계: 771은 내려가고 772는 가운데
assert(HudLayout.place(771).Timer.X == HudLayout.MARGIN, "폭 771: 타이머가 왼쪽 열")
assert(HudLayout.place(772).Timer.Y == 16, "폭 772: 타이머 가운데")
-- 좁은 화면에서는 타이머 아래에 알림
local narrow = HudLayout.place(375)
assert(
	narrow.Notice.Y >= narrow.Timer.Y + narrow.Timer.Height,
	"폭 375: 알림은 타이머 아래"
)
assert(narrow.Notice.Width <= 375 - 32, "폭 375: 알림 폭을 줄인다")

-- 잘못된 폭은 320으로
for _, bad in { 0, -5, 0 / 0, "x" } :: { any } do
	local layout = HudLayout.place(bad)
	assert(noOverlaps(layout) and inside(layout.Notice, 320), `잘못된 폭 {bad}`)
end

-- 세로: 모든 상자의 아래 끝이 화면 위쪽 240px 안이다(휴대폰 썸스틱·점프 버튼은 화면 아래쪽, 평가 #10)
for _, width in { 320, 375, 414, 771, 931, 1366 } do
	for name, box in HudLayout.place(width) :: any do
		assert(
			box.Y + box.Height <= 240,
			`폭 {width}: {name} 아래 끝 {box.Y + box.Height} <= 240`
		)
	end
end
