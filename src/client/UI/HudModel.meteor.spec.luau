--!strict

-- HudModel 유성 조각 가방 테스트 (Sprint 7 계약 12번, K1·K2): 가방 개수와 가득 참에 유성 키를 포함한다.
local Balance = require("../../shared/Config/Balance")
local Economy = require("../../shared/Util/Economy")
local HudModel = require("./HudModel")
local UiText = require("../../shared/Config/UiText")

local env: HudModel.Env = { Balance = Balance, Economy = Economy, Text = UiText }

local function bag(contents: { [string]: any }): any
	return { Stardust = 0, Upgrades = {}, UnlockedZones = {}, Bag = contents }
end

-- Beach 3 + BeachMeteor 2 → Bag 5/20
local mixed = HudModel.build(env, bag({ Beach = 3, BeachMeteor = 2 }))
assert(
	mixed.BagCount == 5 and mixed.BagText == "5/20" and not mixed.BagFull,
	`혼합 {mixed.BagText}`
)

-- K1: 유성 조각만 20개면 가득 참
local full = HudModel.build(env, bag({ BeachMeteor = 12, CloudForestMeteor = 8 }))
assert(full.BagText == "20/20" and full.BagFull, `유성만 가득 {full.BagText}`)

-- K2: 모르는 키·잘못된 값은 무시한다
local junk = HudModel.build(
	env,
	bag({ NebulaMeteor = 5, BeachMeteor = -1, Meteor = 3, CloudForestMeteor = 1.5, Beach = 1 })
)
assert(junk.BagCount == 1, `잘못된 키 무시 {junk.BagCount}`)
