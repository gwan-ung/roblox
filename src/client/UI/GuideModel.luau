--!strict

-- 첫 접속 안내 (.claude/harness/plan.md Sprint 13 D-S13-1, spec R1·R2·R5). 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다.
-- 서버 스냅샷(표시용)과 이번 접속의 그물 들기 여부 → 지금 단계와 문구. 저장하지 않는다: 단계는 데이터에서 매번 계산한다.
-- 판정에는 쓰지 않는다. env는 HudModel과 같다({ Balance, Economy, Text = UiText }).

export type Env = { Balance: any, Economy: any, Text: any }
export type Session = { Equipped: boolean }
export type Guide = {
	Step: number, -- 1..4, 끝났으면 0
	Done: boolean,
	Title: string, -- "Step k/4", 끝났으면 ""
	Text: string,
	ShowBeam: boolean, -- 3단계: 관측소까지 선
	PulseShop: boolean, -- 4단계: Shop 버튼 반짝임
}

local GuideModel = {}

GuideModel.STEPS = 4
GuideModel.TARGET = 10 -- 조각 수: 해변 조각 1개 = 별가루 1, 가장 싼 업그레이드 10 (spec Q4)
GuideModel.FINISH_SECONDS = 5

GuideModel.Text = table.freeze({
	Equip = "Equip your Lantern Net (press 1 or tap it)",
	Convert = "Bring your shards to the Observatory to convert",
	Shop = "Open the Shop and buy an upgrade",
	AllSet = "All set!",
})

local function count(value: unknown): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value < 0 then
		return 0
	end
	return math.floor(value :: number)
end

local function field(snapshot: unknown, name: string): any
	return if type(snapshot) == "table" then (snapshot :: any)[name] else nil
end

local function total(map: unknown): number
	local sum = 0
	if type(map) == "table" then
		for _, value in map :: { [unknown]: unknown } do
			sum += count(value)
		end
	end
	return sum
end

-- 가장 싼 첫 업그레이드 가격(D-S13-2). 설정에 숫자 가격이 없으면 nil.
function GuideModel.cheapest(env: Env): number?
	local best: number? = nil
	for axis in env.Balance.Upgrades do
		local cost = env.Economy.upgradeCost(env.Balance, axis, 0)
		if
			type(cost) == "number"
			and cost == cost
			and cost >= 0
			and (best == nil or cost < best)
		then
			best = cost
		end
	end
	return best
end

-- 끝: 업그레이드 레벨 합 1 이상, 또는 시작 구역이 아닌 구역 해금 (spec R1)
local function finished(env: Env, snapshot: unknown): boolean
	if total(field(snapshot, "Upgrades")) >= 1 then
		return true
	end
	local unlocked = field(snapshot, "UnlockedZones")
	if type(unlocked) == "table" then
		for zone, value in unlocked :: { [unknown]: unknown } do
			if value == true and zone ~= env.Balance.StartZone then
				return true
			end
		end
	end
	return false
end

local function guide(step: number, text: string): Guide
	return {
		Step = step,
		Done = false,
		Title = `Step {step}/{GuideModel.STEPS}`,
		Text = text,
		ShowBeam = step == 3,
		PulseShop = step == 4,
	}
end

function GuideModel.build(env: Env, snapshot: unknown, session: Session?): Guide
	if finished(env, snapshot) then
		return { Step = 0, Done = true, Title = "", Text = "", ShowBeam = false, PulseShop = false }
	end
	local stardust = count(field(snapshot, "Stardust"))
	if stardust >= 1 then
		local cost = GuideModel.cheapest(env)
		if cost and stardust < cost then
			local missing = env.Text.formatNumber(cost - stardust)
			return guide(4, `Earn {missing} more {env.Text.Stardust}, then open the Shop`)
		end
		return guide(4, GuideModel.Text.Shop)
	end
	local shards = total(field(snapshot, "Bag"))
	if shards >= GuideModel.TARGET then
		return guide(3, GuideModel.Text.Convert)
	end
	if shards >= 1 or (session ~= nil and session.Equipped == true) then
		return guide(2, `Catch stardust shards: {shards}/{GuideModel.TARGET}`)
	end
	return guide(1, GuideModel.Text.Equip)
end

-- 끝 안내를 띄울 순간: 이번 접속에서 끝나지 않은 단계를 보다가 끝으로 바뀌었을 때만 (spec R5)
function GuideModel.justFinished(previous: Guide?, current: Guide): boolean
	return previous ~= nil and not previous.Done and current.Done
end

-- 끝 문구: 다음 목표는 해금 순서상 첫 미해금 구역, 모두 해금했으면 "All set!" (D-S13-8)
function GuideModel.finishText(env: Env, snapshot: unknown): string
	local unlocked: { [string]: boolean } = {}
	local raw = field(snapshot, "UnlockedZones")
	if type(raw) == "table" then
		for zone, value in raw :: { [unknown]: unknown } do
			if type(zone) == "string" and value == true then
				unlocked[zone] = true
			end
		end
	end
	local zone = env.Economy.nextLockedZone(env.Balance, unlocked)
	if zone == nil then
		return GuideModel.Text.AllSet
	end
	return `{GuideModel.Text.AllSet} Next goal: unlock {env.Text.ZoneNames[zone] or zone}`
end

return table.freeze(GuideModel)
