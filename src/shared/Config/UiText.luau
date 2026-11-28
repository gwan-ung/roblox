--!strict

-- 서버와 클라이언트가 함께 쓰는 화면 문구 (영어, spec D13). 구역 표시 이름, ProximityPrompt 문구, Tool 설명.
-- 클라이언트 화면 계산(client/UI/HudModel)과 서버가 만드는 프롬프트·Tool이 같은 문구를 쓰게 한다.

local UiText = table.freeze({
	ZoneNames = table.freeze({
		Beach = "Beach",
		CloudForest = "Cloud Forest",
	}),
	Prompt = table.freeze({
		ConvertAction = "Convert Bag",
		ConvertObject = "Observatory",
		UnlockAction = "Unlock",
	}),
	ToolTip = "Lantern Net — click or tap to catch stardust shards",
	Stardust = "Stardust",
})

return UiText
