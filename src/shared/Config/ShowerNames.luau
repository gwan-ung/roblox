--!strict

-- 유성우 서버·클라이언트 약속 값 (Sprint 11, tech-debt #17). 한쪽만 바꾸면 타이머·하늘·효과음·유성 조각이 조용히 깨지므로
-- 여기 한곳에 둔다. 순수 규칙 모듈(MeteorSchedule, ShowerModel, ShardLedger, ShardSpawner, Economy)은 require를 하지 않으므로
-- 같은 값을 갖고, spec(ShowerNames.spec, ShowerModel.spec)이 이 표와 같은지 확인한다.

local ShowerNames = table.freeze({
	Phase = table.freeze({ Idle = "Idle", Warning = "Warning", Shower = "Shower" }), -- ShowerState phase
	MeteorKind = "Meteor", -- 유성 조각 종류. 가방 키 접미사(Balance.Shower.BagSuffix)와도 같다
})

return ShowerNames
