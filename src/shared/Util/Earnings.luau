--!strict

-- 누적 별가루·순위·패스 규칙 (.claude/harness/plan.md Sprint 12 D-S12-1·2·4·7, spec R1·R2·R7).
-- 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다. 밸런스·Economy·패스 표는 인자로 받는다.
-- 누적을 더하는 규칙("별가루가 늘어난 만큼만, 쓰기로 줄어든 것은 무시")은 순수 모듈끼리 require하지 않으므로
-- 별가루를 바꾸는 두 곳(PlayerActions.merge, BonusRules.enter)에 직접 있다.
--   restore: 누적 값이 없는 기존 프로필의 누적 = 지금 별가루 + 산 업그레이드 가격 합 + 해금 구역 가격 합.
--   rankRows: 전체 순위 읽기 결과 → 게시판 행.
--   bagBonus / enabled: 패스 효과 판정(번호 0이면 없음).
--   pendingWrites: 서버 종료 때 순위에 다시 쓸 대상(Sprint 14 D-S14-2).

local Earnings = {}

Earnings.MAX_ROWS = 50
Earnings.UNKNOWN_NAME = "Player"

local function isCount(value: unknown): boolean
	return type(value) == "number"
		and value == value
		and value ~= math.huge
		and (value :: number) >= 0
		and (value :: number) % 1 == 0
end

-- 기존 프로필의 누적 별가루 되살리기. data는 검증을 마친 값(Stardust, Upgrades, UnlockedZones)이다.
function Earnings.restore(balance: any, economy: any, data: any): number
	local total = data.Stardust
	for axis, level in data.Upgrades do
		for paid = 0, level - 1 do
			total += economy.upgradeCost(balance, axis, paid) or 0
		end
	end
	for zone, unlocked in data.UnlockedZones do
		local rule = balance.Zones[zone]
		if unlocked == true and rule and zone ~= balance.StartZone then
			total += rule.UnlockCost
		end
	end
	return total
end

export type Row = { Rank: number, Name: string, Value: number }

-- entries: 큰 값부터 정렬된 { Key, Value } 목록, names: Key → 표시 이름. 값이 0 이상 정수가 아니면 건너뛴다.
function Earnings.rankRows(entries: { any }, names: { [any]: string }): { Row }
	local rows: { Row } = {}
	for _, entry in entries do
		if #rows >= Earnings.MAX_ROWS then
			break
		end
		if type(entry) == "table" and isCount(entry.Value) then
			local name = names[entry.Key]
			table.insert(rows, {
				Rank = #rows + 1,
				Name = if type(name) == "string" and #name > 0 then name else Earnings.UNKNOWN_NAME,
				Value = entry.Value,
			})
		end
	end
	return rows
end

-- 패스가 등록되어 있는가(번호가 양의 정수)
function Earnings.enabled(pass: any): boolean
	return type(pass) == "table" and isCount(pass.Id) and pass.Id > 0
end

-- 가방에 더할 칸 수: 큰 가방 패스가 등록되어 있고 가지고 있으면 BagBonus, 아니면 0
function Earnings.bagBonus(passes: any, ownsBigBag: unknown): number
	local pass = passes.BigBag
	if ownsBigBag ~= true or not Earnings.enabled(pass) or not isCount(pass.BagBonus) then
		return 0
	end
	return pass.BagBonus
end

-- 서버 종료 때 쓸 대상: latest의 값이 유한한 0 이상 정수이고 written과 다른 키 (정렬된 순서, Sprint 14 D-S14-2)
function Earnings.pendingWrites(latest: { [any]: unknown }, written: { [any]: unknown }): { any }
	local keys = {}
	for key, value in latest do
		if isCount(value) and written[key] ~= value then
			table.insert(keys, key)
		end
	end
	table.sort(keys, function(a, b)
		return tostring(a) < tostring(b)
	end)
	return keys
end

return table.freeze(Earnings)
