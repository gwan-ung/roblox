--!strict

-- 배경 음악과 효과음 번호 (.claude/harness/plan.md Sprint 15 D-S15-1, spec Q1·Q4).
-- 번호는 Creator Store(도구 상자 → 오디오)에서 고른 Roblox 라이선스 오디오의 에셋 번호다(docs/guides/setup.md "소리와 음악").
-- 2026-11-29: 사용자 요청으로 배경음은 힙합(로파이 힙합 포함), 효과음은 종소리 계열을 골랐다. 모두 Roblox 라이선스(APM Music, Pro Sound Effects)라 무료로 쓸 수 있다.
-- 0이면 아직 고르지 않은 것이다:
--   음악: 그 곡 대신 해변 곡, 해변도 0이면 음악 없음(♪ 버튼도 없음).
--   효과음: Catch·ShowerWarning·PortalEnter는 ArtConfig.Sounds의 내장 소리, 나머지는 소리 없음.

local Audio = table.freeze({
	Music = table.freeze({
		Beach = 9047104411, -- "Beach Cushions" (Afro Dizzy, 로파이 힙합, APM)
		CloudForest = 9047104336, -- "Sunday In Bed" (Afro Dizzy, 로파이 힙합, APM)
		AuroraPlateau = 9047105108, -- "Moving Round The Block" (Afro Dizzy, 로파이 힙합, APM)
		BonusIsland = 9043888626, -- "Bad Pizza A" (Hip Hop Shop, 힙합, APM) — 45초 이벤트라 빠른 곡
	}),
	MusicVolume = 0.3,
	Fade = 2, -- 곡이 바뀔 때 크로스페이드(초)
	Effects = table.freeze({
		Catch = 9126073001, -- 높은 종 "딩" 1.2초 (Pro Sound Effects)
		ShowerWarning = 9125597331, -- 작은 사찰 종·손 종 6초 (Pro Sound Effects)
		PortalEnter = 9116395089, -- 반짝이는 차임 2.9초 (Pro Sound Effects)
		Convert = 9116394545, -- 반짝이는 차임 2.1초 (Pro Sound Effects)
		Upgrade = 9125485591, -- 데스크 벨 "딩" 4.5초 (Pro Sound Effects)
		Unlock = 9119447936, -- 벨 트리·윈드 차임 5.3초 (Pro Sound Effects)
		BagFull = 9113584010, -- 놋쇠 손 종 빠르게 3.2초 (Pro Sound Effects)
	}),
	EffectVolume = 0.4, -- 번호로 고른 효과음의 음량(내장 소리는 ArtConfig.Sounds의 음량)
})

return Audio
