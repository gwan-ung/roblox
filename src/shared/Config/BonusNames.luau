--!strict

-- 숨은 보너스 구역의 서버·클라이언트 약속 값 (Sprint 9 평가 #2). 한쪽만 바꾸면 알림이나 별 표시가 조용히 깨지므로 여기 한곳에 둔다.
-- 순수 규칙 모듈(BonusRules, BonusModel)은 require를 하지 않으므로 같은 값을 갖고, spec이 이 표와 같은지 확인한다.

local BonusNames = table.freeze({
	Phase = table.freeze({ Active = "Active", Ended = "Ended" }), -- BonusState phase
	Action = "EnterPortal", -- 포털을 쓸 수 없을 때 ActionResult의 첫 인자
	ReturnPortal = "Return", -- 섬 귀환 포털 프롬프트의 "Portal" 속성 값
	Reason = table.freeze({
		Recharging = "PortalRecharging",
		Unreachable = "PortalUnreachable",
		AlreadyInside = "AlreadyInBonus",
		SaveRejected = "SaveRejected",
	}),
	PromptDistance = 6, -- 포털 프롬프트 MaxActivationDistance (studs)
	ServerReach = 10, -- 서버가 다시 확인하는 거리: 프롬프트 거리 + 지연 여유
	RevealDistance = 30, -- 이 거리 안에서만 반짝이가 보인다 (spec B7)
	TriggerSpacing = 0.5, -- 같은 플레이어의 포털 발동을 처리하는 최소 간격 (초, 평가 #8)
})

return BonusNames
