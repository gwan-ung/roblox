--!strict

-- 유성우 약속 값 일치 테스트 (Sprint 11, tech-debt #17). 순수 모듈이 각자 가진 값이 shared/Config/ShowerNames와 같아야 한다.
-- 한쪽만 바꾸면 타이머·하늘·효과음·유성 조각 판정이 조용히 어긋나므로 여기서 잡는다. 클라이언트 쪽은 ShowerModel.spec.
local Balance = require("../../shared/Config/Balance")
local Economy = require("../../shared/Util/Economy")
local MeteorSchedule = require("./MeteorSchedule")
local ShardLedger = require("./ShardLedger")
local ShardSpawner = require("./ShardSpawner")
local ShowerNames = require("../../shared/Config/ShowerNames")

for key, value in ShowerNames.Phase :: any do
	assert(
		(MeteorSchedule.Phase :: any)[key] == value,
		`MeteorSchedule.Phase.{key}는 ShowerNames와 같다`
	)
end
for key in MeteorSchedule.Phase :: any do
	assert((ShowerNames.Phase :: any)[key] ~= nil, `ShowerNames.Phase에 {key}가 있다`)
end

local kind = ShowerNames.MeteorKind
assert(ShardLedger.Kind.Meteor == kind, "ShardLedger.Kind.Meteor")
assert(ShardSpawner.METEOR_KIND == kind, "ShardSpawner.METEOR_KIND")
assert(Economy.Kind.Meteor == kind, "Economy.Kind.Meteor")
assert(
	Balance.Shower.BagSuffix == kind,
	"Balance.Shower.BagSuffix (가방 키 = 구역 + 접미사)"
)
