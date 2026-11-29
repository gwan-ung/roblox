--!strict

-- 게임패스 설정 (.claude/harness/plan.md Sprint 12 D-S12-3, spec R3·R7).
-- Id는 Creator Hub에서 만든 게임패스 번호다. 0이면 아직 등록하지 않은 것이라 상점에 보이지 않고 효과도 없다.
-- 소유 여부는 서버 PassService가 Roblox에 확인해 플레이어 속성(Attribute)으로 단다(모두에게 복제, 클라이언트는 표시만).
-- 화면 문구는 영어(UI 원문).

local Passes = table.freeze({
	-- 상점에 보이는 순서
	Order = table.freeze({ "BigBag", "StarNet" }),
	BigBag = table.freeze({
		Id = 0,
		Name = "Big Bag",
		Description = "+20 bag space, forever",
		BagBonus = 20, -- 가방 용량에 더하는 칸 수
	}),
	StarNet = table.freeze({
		Id = 0,
		Name = "Star Net",
		Description = "Rainbow glow for your net and catches",
	}),
	-- 플레이어 속성 이름: 서버가 true로 단다
	Attribute = table.freeze({ BigBag = "PassBigBag", StarNet = "PassStarNet" }),
})

return Passes
