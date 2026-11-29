--!strict

-- BonusModel 테스트 (Sprint 9): 보너스 섬 타이머와 알림 문구.
local BonusModel = require("./BonusModel")
local UiText = require("../../shared/Config/UiText")

local format = UiText.formatNumber
local word = UiText.Stardust

assert(BonusModel.timerText(45) == "Bonus Island 0:45", "타이머")
assert(BonusModel.timerText(0.2) == "Bonus Island 0:01", "올림")
assert(BonusModel.timerText(-3) == "Bonus Island 0:00", "음수")
assert(BonusModel.timerText(0 / 0) == "Bonus Island 0:00", "NaN")

local found = BonusModel.enterNotice(1200, format, word)
assert(
	found and found.Text == "Secret found! +1,200 Stardust" and found.Kind == "gain",
	"첫 발견"
)
assert(BonusModel.enterNotice(0, format, word) == nil, "재사용은 발견 알림 없음")
assert(BonusModel.enterNotice(nil, format, word) == nil, "보상 없음")

assert(BonusModel.endNotice(90, format, word).Text == "Bonus over! +90 Stardust", "종료")
assert(BonusModel.endNotice(-5, format, word).Text == "Bonus over! +0 Stardust", "음수 번 값")

local recharge = BonusModel.portalNotice("PortalRecharging", 61)
assert(recharge and recharge.Text == "The portal is recharging (1:01)", "쿨다운")
local far = BonusModel.portalNotice("PortalUnreachable", nil)
assert(far and far.Text == "You can't reach this portal yet", "도달 불가")
assert(BonusModel.portalNotice("AlreadyInBonus", nil) == nil, "이미 섬 안은 조용히")
assert(BonusModel.portalNotice(5, nil) == nil, "잘못된 코드")

-- 평가 #2·#3: 알림이 다루는 코드가 공용 표와 같고, 저장 실패도 알린다
do
	local BonusNames = require("../../shared/Config/BonusNames")
	assert(
		BonusModel.portalNotice(BonusNames.Reason.Recharging, 5) ~= nil,
		"Recharging 코드 일치"
	)
	assert(
		BonusModel.portalNotice(BonusNames.Reason.Unreachable, nil) ~= nil,
		"Unreachable 코드 일치"
	)
	local failed = BonusModel.portalNotice(BonusNames.Reason.SaveRejected, nil)
	assert(failed and failed.Kind == "error", "저장 실패 알림")
	assert(
		BonusModel.portalNotice(BonusNames.Reason.AlreadyInside, nil) == nil,
		"이미 섬 안은 조용히"
	)
end
