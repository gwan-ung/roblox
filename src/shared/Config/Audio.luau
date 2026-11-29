--!strict

-- 배경 음악과 효과음 번호 (.claude/harness/plan.md Sprint 15 D-S15-1, spec Q1·Q4).
-- 번호는 Creator Store(도구 상자 → 오디오)에서 고른 Roblox 라이선스 오디오의 에셋 번호다(docs/guides/setup.md "소리와 음악").
-- 0이면 아직 고르지 않은 것이다:
--   음악: 그 곡 대신 해변 곡, 해변도 0이면 음악 없음(♪ 버튼도 없음).
--   효과음: Catch·ShowerWarning·PortalEnter는 ArtConfig.Sounds의 내장 소리, 나머지는 소리 없음.

local Audio = table.freeze({
	Music = table.freeze({
		Beach = 0,
		CloudForest = 0,
		AuroraPlateau = 0,
		BonusIsland = 0,
	}),
	MusicVolume = 0.3,
	Fade = 2, -- 곡이 바뀔 때 크로스페이드(초)
	Effects = table.freeze({
		Catch = 0,
		ShowerWarning = 0,
		PortalEnter = 0,
		Convert = 0,
		Upgrade = 0,
		Unlock = 0,
		BagFull = 0,
	}),
	EffectVolume = 0.4, -- 번호로 고른 효과음의 음량(내장 소리는 ArtConfig.Sounds의 음량)
})

return Audio
