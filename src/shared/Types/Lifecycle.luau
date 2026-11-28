--!strict

-- Services / Controllers 모듈이 따르는 생명주기 계약.
-- Init: 다른 모듈을 호출하지 않고 자기 상태만 준비한다.
-- Start: 모든 모듈의 Init이 끝난 뒤 호출된다.
export type Module = {
	Init: (() -> ())?,
	Start: (() -> ())?,
}

return {}
