--!strict

-- HudLayout 테스트 (Sprint 11 TC6, tech-debt #17): 좁은 화면에서 타이머·알림이 Stats 패널과 서로 겹치지 않고 화면 안에 있다.
local HudLayout = require("./HudLayout")

local function inside(box: HudLayout.Box, width: number): boolean
	return box.X >= 0 and box.X + box.Width <= width and box.Y >= 0
end

local function noOverlaps(layout: HudLayout.Layout): boolean
	local boxes = { layout.Stats, layout.BagNotice, layout.Timer, layout.Notice, layout.Guide }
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
-- 첫 접속 안내(Guide)는 아래 Sprint 13 블록에서 따로 본다(세로 화면 예외)
for _, width in { 320, 375, 414, 771, 931, 1366 } do
	for name, box in HudLayout.place(width) :: any do
		if name == "Guide" then
			continue
		end
		assert(
			box.Y + box.Height <= 240,
			`폭 {width}: {name} 아래 끝 {box.Y + box.Height} <= 240`
		)
	end
end

-- 상점 패널 높이 (Sprint 12 평가 #2·#A): 휴대폰 가로(높이 375)에서 패스를 더한 패널(492)을 화면 높이로 자른다.
-- 버튼은 줄이지 않고(배율 없음) 줄을 스크롤하므로 터치 44px는 그대로다.
do
	local height = HudLayout.panelHeight(375, 492)
	assert(
		height <= 375 - 2 * HudLayout.MARGIN + 1e-9,
		`높이 375: 패널이 화면 안 ({height})`
	)
	assert(HudLayout.panelHeight(1080, 492) == 492, "큰 화면: 그대로")
	assert(
		HudLayout.panelHeight(100, 492) == HudLayout.MIN_PANEL_HEIGHT,
		"아주 작은 화면: 최소 높이"
	)
	assert(HudLayout.panelHeight(375, 120) == 120, "패널이 작으면 늘리지 않는다")
	for _, bad in { 0, -1, 0 / 0, math.huge, "x" } :: { any } do
		assert(HudLayout.panelHeight(bad, 492) == 492, `잘못된 화면 높이 {bad}`)
	end
	-- 최소 높이에 제목(44) + 터치 44px 버튼 한 줄 + 위아래 여백(32)이 들어간다
	assert(HudLayout.MIN_PANEL_HEIGHT >= 44 + 44 + 32, "최소 높이에 버튼 한 줄")
end

-- 첫 접속 안내 상자 (Sprint 13 D-S13-5, TC10): 겹치지 않고 화면 안, 폭 240 이상.
-- 가로 화면(폭 568 이상, 휴대폰 가로 포함)은 아래 끝 240 이하. 세로 화면(폭 568 미만)은 왼쪽 열 아래(높이가 커서 썸스틱과 멀다).
for _, width in
	{ 320, 375, 414, 568, 667, 768, 771, 772, 844, 896, 931, 932, 1024, 1280, 1366, 1920 }
do
	local layout = HudLayout.place(width)
	local guide = layout.Guide
	assert(noOverlaps(layout), `폭 {width}: 안내 상자가 다른 상자와 겹치지 않는다`)
	assert(inside(guide, width), `폭 {width}: 안내 상자가 화면 안`)
	assert(guide.Height == HudLayout.GUIDE.Height, `폭 {width}: 안내 높이`)
	assert(guide.Width >= HudLayout.GUIDE.MinWidth, `폭 {width}: 안내 폭 {guide.Width} >= 240`)
	if width >= 568 then
		assert(
			guide.Y + guide.Height <= HudLayout.MAX_BOTTOM,
			`폭 {width}: 안내 아래 끝 {guide.Y + guide.Height} <= 240`
		)
	else
		assert(guide.X == HudLayout.MARGIN, `폭 {width}: 세로 화면은 왼쪽 열`)
	end
end
-- 자리: 568~771은 Stats 오른쪽 위, 772~931은 Stats 오른쪽 y=60, 932 이상은 왼쪽 열
assert(HudLayout.place(600).Guide.Y == HudLayout.STATS.Y, "폭 600: Stats 오른쪽 위")
assert(HudLayout.place(844).Guide.Y == HudLayout.NOTICE.Y, "폭 844: Stats 오른쪽 y=60")
local wide = HudLayout.place(1280).Guide
assert(wide.X == HudLayout.MARGIN and wide.Width == HudLayout.GUIDE.Width, "폭 1280: 왼쪽 열")
for _, bad in { 0, -5, 0 / 0, "x" } :: { any } do
	local layout = HudLayout.place(bad)
	assert(noOverlaps(layout) and inside(layout.Guide, 320), `잘못된 폭 {bad}: 안내 상자`)
end

-- 평가 #1·2차 #1 (계약 변경 이력: 실제 기기 목록 기준): 화면 높이를 알면 안내 상자가 Shop 버튼(마우스·터치 두 자리)과
-- 겹치지 않는다. 실제 휴대폰 가로 크기(상단바 36·58을 뺀 높이)에서는 아래 끝 240 이하, 폭 240 이상.
local DEVICES = {
	{ 568, 262 }, -- iPhone SE 1세대
	{ 568, 284 },
	{ 640, 302 }, -- 720p 안드로이드
	{ 640, 324 },
	{ 667, 317 }, -- iPhone 8
	{ 667, 339 },
	{ 736, 356 }, -- iPhone 8 Plus
	{ 812, 317 }, -- iPhone X
	{ 844, 332 }, -- iPhone 12~14
	{ 896, 356 }, -- iPhone XR·11
	{ 926, 370 }, -- iPhone Pro Max
}
for _, size in DEVICES do
	local width, height = size[1], size[2]
	local layout = HudLayout.place(width, height)
	local guide = layout.Guide
	assert(
		noOverlaps(layout) and inside(guide, width),
		`{width}x{height}: 겹침 없음, 화면 안`
	)
	for _, shopBox in HudLayout.shopBoxes(width, height) do
		assert(
			not HudLayout.overlaps(guide, shopBox),
			`{width}x{height}: Shop 버튼과 겹치지 않는다`
		)
	end
	assert(guide.Width >= HudLayout.GUIDE.MinWidth, `{width}x{height}: 폭 {guide.Width}`)
	assert(
		guide.Y + guide.Height <= HudLayout.MAX_BOTTOM,
		`{width}x{height}: 아래 끝 {guide.Y + guide.Height}`
	)
end
-- 태블릿·데스크톱: 겹치지 않고 화면 안
for _, size in { { 1024, 704 }, { 768, 966 }, { 1366, 710 }, { 1920, 1020 } } do
	local width, height = size[1], size[2]
	local layout = HudLayout.place(width, height)
	assert(noOverlaps(layout) and inside(layout.Guide, width), `{width}x{height}: 겹침 없음`)
	for _, shopBox in HudLayout.shopBoxes(width, height) do
		assert(
			not HudLayout.overlaps(layout.Guide, shopBox),
			`{width}x{height}: Shop과 겹치지 않는다`
		)
	end
end -- Shop 버튼 자리: 마우스는 오른쪽 아래 16, 터치는 바닥에서 240 위
local shops = HudLayout.shopBoxes(800, 400)
assert(
	#shops == 2 and shops[1].Y == 400 - 16 - 56 and shops[2].Y == 400 - 240 - 56,
	"Shop 두 자리"
)
-- Sprint 15 D-S15-4: Shop 왼쪽 ♪(44 + 간격 8)까지 덮는다
assert(shops[1].X == 800 - 16 - 120 - 8 - 44 and shops[1].Width == 172, "Shop + ♪ 오른쪽")
assert(#HudLayout.shopBoxes(800, nil) == 0, "높이 nil: Shop 자리 없음")
for _, bad in { 0, -1, 0 / 0, math.huge, "x" } :: { any } do
	assert(#HudLayout.shopBoxes(800, bad) == 0, `잘못된 높이 {bad}: Shop 자리 없음`)
end
-- 높이를 모르면(nil) 지금까지와 같다
assert(HudLayout.place(844).Guide.Y == HudLayout.place(844, nil).Guide.Y, "높이 없음")

-- 3차 평가 #2: Shop 버튼과 겹치는 후보는 버튼 앞까지 줄여 쓴다 (700x300: Stats 오른쪽 위, 폭 240. Sprint 15에서 Shop 상자가 ♪까지 넓어져 648x260 → 700x300)
do
	local guide = HudLayout.place(700, 300).Guide
	assert(
		guide.X == 264 and guide.Y == HudLayout.STATS.Y and guide.Width == 240,
		`700x300: ({guide.X}, {guide.Y}, {guide.Width})`
	)
end
-- 3차 평가 #1: 세로 화면에서 높이를 알아도 대체 자리(왼쪽 열)는 줄어들지 않는다
for _, size in { { 320, 532 }, { 360, 556 }, { 375, 560 }, { 414, 736 } } do
	local width, height = size[1], size[2]
	local layout = HudLayout.place(width, height)
	assert(
		noOverlaps(layout) and inside(layout.Guide, width),
		`세로 {width}x{height}: 겹침 없음`
	)
	assert(
		layout.Guide.Width >= HudLayout.GUIDE.MinWidth,
		`세로 {width}x{height}: 폭 {layout.Guide.Width}`
	)
end

-- 상점 패널 폭 (Sprint 14 spec TC1, 계약 TC5)
for _, case in
	{
		{ 1920, 460 },
		{ 1024, 460 },
		{ 492, 460 },
		{ 480, 448 },
		{ 375, 343 },
		{ 320, 288 },
		{ 200, 288 },
	}
do
	local width = HudLayout.shopWidth(case[1])
	assert(width == case[2], `상점 폭 {case[1]} → {width} (기대 {case[2]})`)
end
for _, bad in { 0, -5, 0 / 0, math.huge, "x" } :: { any } do
	assert(HudLayout.shopWidth(bad) == 460, `잘못된 폭 {bad} → 460`)
end
for width = 1, 2000, 7 do
	local value = HudLayout.shopWidth(width)
	assert(value >= 288 and value <= 460, `폭 {width}: {value}는 288~460`)
	if width >= 320 then
		assert(value <= width - 32, `폭 {width}: 패널이 화면 안 ({value})`)
	end
end

-- 글자 크기 고르기 (Sprint 14 변경 이력): 글자 폭이 크기에 비례한다고 보고(글자 20개 × 0.55 × 크기)
do
	local function measure(size: number): number
		return 20 * 0.55 * size
	end
	local size, cut = HudLayout.fitSize(measure, 18, 12, 400)
	assert(size == 18 and not cut, "넓으면 원래 크기")
	size, cut = HudLayout.fitSize(measure, 18, 12, 160)
	assert(size == 14 and not cut, `좁으면 들어가는 가장 큰 크기 ({size})`)
	size, cut = HudLayout.fitSize(measure, 18, 12, measure(15))
	assert(size == 15 and not cut, `폭이 정확히 경계면 그 크기 ({size}, 2차 평가 #4)`)
	size, cut = HudLayout.fitSize(measure, 18, 12, measure(13) + 1)
	assert(size == 13 and not cut, `홀수 크기 ({size})`)
	size, cut = HudLayout.fitSize(measure, 18, 12, 116)
	assert(size == 12 and cut, "12에서도 넘치면 자른다")
	for _, bad in { 0, -1, 0 / 0, "x" } :: { any } do
		local s, c = HudLayout.fitSize(measure, 18, 12, bad)
		assert(s == 18 and not c, `잘못된 폭 {bad}`)
	end
end

-- Sprint 15 평가 #6: Shop + ♪ 상자로 648x260은 Stats 오른쪽 y=60 자리(가방 알림 오른쪽)로 간다
do
	local guide = HudLayout.place(648, 260).Guide
	assert(
		guide.X == 344 and guide.Y == 60 and guide.Width == 288,
		`648x260: ({guide.X}, {guide.Y}, {guide.Width})`
	)
end
