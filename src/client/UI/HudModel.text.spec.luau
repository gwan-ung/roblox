--!strict

-- HudModel 문구 출처 테스트 (Sprint 6 2차 평가 #4): 화면의 "Stardust" 단어와 숫자 포맷은 env.Text(UiText)에서만 온다.
local Balance = require("../../shared/Config/Balance")
local Economy = require("../../shared/Util/Economy")
local HudModel = require("./HudModel")
local UiText = require("../../shared/Config/UiText")

local function snapshot(overrides: { [string]: any }?): any
	local value: { [string]: any } = { Stardust = 0, Upgrades = {}, UnlockedZones = {}, Bag = {} }
	if overrides then
		for key, item in overrides do
			value[key] = item
		end
	end
	return value
end

local function row(model: HudModel.Model, axis: string): HudModel.ShopRow
	for _, item in model.Shop do
		if item.Axis == axis then
			return item
		end
	end
	error(`row {axis} not found`)
end

-- Sprint 6 (2차 평가 #4): "Stardust" 단어와 숫자 포맷은 UiText 한곳에서만 온다
do
	-- 서버 기본 프롬프트(MapService)도 같은 함수로 쉼표를 넣는다
	assert(
		UiText.unlockObject("Cloud Forest", 1500) == "Cloud Forest — 1,500 Stardust",
		"서버 프롬프트 쉼표"
	)
	-- env.Text의 단어를 바꾸면 화면 문구가 모두 따라 바뀐다 (HudModel에 남은 사본이 없다)
	local custom = table.clone(UiText) :: any
	custom.Stardust = "Dust"
	custom.unlockObject = function(zoneName: string, cost: number): string
		return `<U {zoneName} {cost}> Dust` -- 표식: PromptText가 이 함수에서 나왔는지 본다
	end
	local altEnv: HudModel.Env = { Balance = Balance, Economy = Economy, Text = custom }
	local model = HudModel.build(altEnv, snapshot({ Stardust = 100 }))
	assert(
		string.find(model.Unlock.PromptText, "<U Cloud Forest 300>", 1, true),
		`프롬프트는 env.Text.unlockObject에서 나온다 {model.Unlock.PromptText}`
	)
	local texts = { row(model, "Radius").CostText, model.Unlock.PromptText }
	local ready = HudModel.build(altEnv, snapshot({ Stardust = 300 })).Unlock
	table.insert(texts, ready.HintText)
	for _, notice in
		{
			HudModel.notice(altEnv, "Convert", "Ok", 5),
			HudModel.notice(altEnv, "BuyUpgrade", "InsufficientFunds", nil),
		}
	do
		assert(notice, "알림 없음")
		table.insert(texts, notice.Text)
	end
	for _, text in texts do
		assert(string.find(text, "Dust", 1, true), `단어 반영 {text}`)
		assert(not string.find(text, "Stardust", 1, true), `남은 사본 {text}`)
	end
end
