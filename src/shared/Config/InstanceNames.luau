--!strict

-- 서버가 만들고 클라이언트가 찾는 인스턴스 이름과 함께 쓰는 표시 값 (Sprint 6 D-S6-3).
-- 한쪽만 바꾸면 휘두르기 입력이나 프롬프트 규칙이 조용히 깨지므로, 이름은 여기 한곳에서만 정한다.

local InstanceNames = table.freeze({
	ToolName = "LanternNet", -- ToolService가 StarterPack에 두는 랜턴 그물
	WorldFolder = "World", -- MapService가 만드는 맵 폴더
	ShardFolder = "Shards", -- ShardService가 만드는 조각 파트 폴더
	DecorFolder = "Decor", -- DecorService가 World 아래 만드는 장식 폴더 (Sprint 10)
	-- 조각 파트 속성: ShardService가 붙이고 ShardVisualController가 별 색을 고른다 (Sprint 8 D-S8-5)
	ShardAttribute = table.freeze({
		Zone = "Zone",
		Kind = "Kind",
		Meteor = "Meteor",
		Bonus = "Bonus",
	}),
	-- 숨은 포털의 반짝이: MapService가 꺼 둔 채 만들고, PortalController가 가까울 때만 자기 화면에서 켠다 (Sprint 9)
	PortalSparkles = "PortalSparkles",
	-- 그물 끝 등불: ToolService가 만들고 SwingEffect가 번쩍인 뒤 이 값으로 되돌린다
	Lantern = table.freeze({
		Name = "Lantern",
		Size = 0.8,
		Brightness = 1.2,
		Range = 10,
	}),
})

return InstanceNames
