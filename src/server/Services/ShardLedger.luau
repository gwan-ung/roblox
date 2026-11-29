--!strict

-- 조각 장부: 서버 메모리에 있는 활성 조각 목록 (.claude/harness/plan.md D-S3-3).
-- 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다. 구역별·전체 상한은 인자로 받는다.
-- claim은 있는 조각만 지우고 지운 목록을 돌려준다. 같은 조각을 두 번 집계하지 않는다 (spec T13).
-- 조각 종류(Kind): "Normal"(없으면 이것)과 "Meteor"(유성 조각, Sprint 7). 종류마다 구역별 상한을 따로 센다.

export type Position = { X: number, Y: number, Z: number }
export type Shard = { Id: string, Position: Position, Zone: string, Kind: string? }
-- shared/Config/Balance와 같은 모양. 쓰는 값은 구역 MaxActive, MaxActiveShards, Shower.MaxPerZone이다.
export type Limits = {
	Zones: {
		[string]: {
			Value: number,
			RespawnSeconds: number,
			MaxActive: number,
			UnlockCost: number,
			Order: number,
		},
	},
	MaxActiveShards: number,
	Shower: any, -- Balance.Shower (MaxPerZone). 없으면 유성 조각을 받지 않는다
}
export type Ledger = {
	limits: Limits,
	byId: { [string]: Shard },
	order: { string }, -- 추가 순서 (list가 결정적인 순서를 돌려주도록)
	zoneCounts: { [string]: number }, -- 평소 조각
	meteorCounts: { [string]: number }, -- 유성 조각
	total: number,
}

local ShardLedger = {}

ShardLedger.Kind = table.freeze({ Normal = "Normal", Meteor = "Meteor" })

local Kind = ShardLedger.Kind

function ShardLedger.new(limits: Limits): Ledger
	return {
		limits = limits,
		byId = {},
		order = {},
		zoneCounts = {},
		meteorCounts = {},
		total = 0,
	}
end

local function countsFor(ledger: Ledger, kind: string): { [string]: number }
	return if kind == Kind.Meteor then ledger.meteorCounts else ledger.zoneCounts
end

local function isFinite(value: unknown): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- 조각을 추가한다. 같은 Id, 모르는 구역·종류, 잘못된 위치, 구역 상한·전체 상한 초과면 false.
function ShardLedger.add(ledger: Ledger, shard: Shard): boolean
	if type(shard) ~= "table" or type(shard.Id) ~= "string" or ledger.byId[shard.Id] ~= nil then
		return false
	end
	local zone = ledger.limits.Zones[shard.Zone]
	local position = shard.Position
	if zone == nil or type(position) ~= "table" then
		return false
	end
	if not (isFinite(position.X) and isFinite(position.Y) and isFinite(position.Z)) then
		return false
	end
	local kind = if shard.Kind == nil then Kind.Normal else shard.Kind
	local limit = if kind == Kind.Normal
		then zone.MaxActive
		elseif kind == Kind.Meteor and ledger.limits.Shower then ledger.limits.Shower.MaxPerZone
		else nil
	if limit == nil then
		return false
	end
	local counts = countsFor(ledger, kind)
	local zoneCount = counts[shard.Zone] or 0
	if zoneCount >= limit or ledger.total >= ledger.limits.MaxActiveShards then
		return false
	end
	local stored: Shard = {
		Id = shard.Id,
		Position = table.freeze({ X = position.X, Y = position.Y, Z = position.Z }),
		Zone = shard.Zone,
		Kind = kind,
	}
	ledger.byId[stored.Id] = table.freeze(stored)
	table.insert(ledger.order, stored.Id)
	counts[shard.Zone] = zoneCount + 1
	ledger.total += 1
	return true
end

-- 활성 조각 목록 (추가 순서). 돌려받은 표를 바꿔도 장부는 바뀌지 않는다.
function ShardLedger.list(ledger: Ledger): { Shard }
	local result = {}
	for _, id in ledger.order do
		table.insert(result, ledger.byId[id])
	end
	return result
end

function ShardLedger.get(ledger: Ledger, id: string): Shard?
	return ledger.byId[id]
end

-- zone이 없으면 전체 수. 있으면 그 구역의 kind(기본 Normal) 조각 수.
function ShardLedger.count(ledger: Ledger, zone: string?, kind: string?): number
	if zone == nil then
		return ledger.total
	end
	return countsFor(ledger, kind or Kind.Normal)[zone] or 0
end

-- ids 중 장부에 있는 조각을 지우고, 지운 조각 목록을 ids 순서대로 돌려준다.
function ShardLedger.claim(ledger: Ledger, ids: { string }): { Shard }
	local claimed = {}
	for _, id in ids do
		local shard = if type(id) == "string" then ledger.byId[id] else nil
		if shard ~= nil then
			ledger.byId[id] = nil
			local counts = countsFor(ledger, shard.Kind or Kind.Normal)
			counts[shard.Zone] -= 1
			ledger.total -= 1
			table.insert(claimed, shard)
		end
	end
	if #claimed > 0 then
		local kept = {}
		for _, id in ledger.order do
			if ledger.byId[id] ~= nil then
				table.insert(kept, id)
			end
		end
		ledger.order = kept
	end
	return claimed
end

-- kind 조각을 모두 지우고 지운 목록을 돌려준다 (유성우 종료, Sprint 7)
function ShardLedger.removeKind(ledger: Ledger, kind: string): { Shard }
	local ids = {}
	for _, id in ledger.order do
		if ledger.byId[id].Kind == kind then
			table.insert(ids, id)
		end
	end
	return ShardLedger.claim(ledger, ids)
end

return table.freeze(ShardLedger)
