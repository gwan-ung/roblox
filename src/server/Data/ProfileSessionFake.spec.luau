--!strict

-- ProfileSession spec이 함께 쓰는 가짜 DataStore와 도우미. 다른 spec이 require("./ProfileSessionFake.spec")로
-- 불러 쓴다. 이 파일을 직접 실행하면 가짜 저장소가 UpdateAsync처럼 동작하는지 스스로 확인한다.
local Balance = require("../../shared/Config/Balance")
local ProfileSchema = require("./ProfileSchema")
local ProfileSession = require("./ProfileSession")

local Fake = {}

Fake.KEY = "Player_1"
Fake.ME = "server-me"
Fake.OTHER = "server-other"

function Fake.deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value do
		copy[k] = Fake.deepCopy(v)
	end
	return copy
end

-- UpdateAsync처럼 transform 결과가 nil이면 값을 바꾸지 않는다.
-- failures = 앞에서부터 오류를 낼 호출 수, 또는 "always". 시계는 1000에서 시작하고 sleep만큼 흐른다.
function Fake.world(initial: any?, failures: (number | string)?)
	local world = {
		record = Fake.deepCopy(initial),
		clock = 1000,
		sleeps = {} :: { number },
		updateCalls = 0,
		writes = 0,
		writeTimes = {} :: { number },
		failures = failures or 0,
	}
	local deps: ProfileSession.Deps = {
		update = function(_key: string, transform: (any) -> any): (boolean, any)
			world.updateCalls += 1
			if world.failures == "always" then
				return false, "DataStore request failed"
			elseif type(world.failures) == "number" and world.failures > 0 then
				world.failures -= 1
				return false, "DataStore request failed"
			end
			local result = transform(Fake.deepCopy(world.record))
			if result ~= nil then
				world.record = Fake.deepCopy(result)
				world.writes += 1
				table.insert(world.writeTimes, world.clock)
			end
			return true, result
		end,
		now = function(): number
			return world.clock
		end,
		sleep = function(seconds: number)
			table.insert(world.sleeps, seconds)
			world.clock += seconds
		end,
		serverId = Fake.ME,
		validate = function(raw: unknown): (any, string?)
			return ProfileSchema.validate(Balance, raw)
		end,
		defaults = ProfileSchema.defaults,
	}
	return world, deps
end

function Fake.validData(stardust: number): { [string]: any }
	return {
		Version = 1,
		Stardust = stardust,
		Upgrades = { Radius = 2 },
		UnlockedZones = {},
		Bag = { Beach = 3 },
	}
end

-- 다른 서버(또는 나)가 age초 전에 잡은 락이 걸린 레코드 (시계 1000 기준)
function Fake.lockedBy(serverId: string, age: number): any
	return { Data = Fake.validData(10), Lock = { ServerId = serverId, Time = 1000 - age } }
end

function Fake.sleepsText(world: any): string
	local parts = {}
	for _, s in world.sleeps do
		table.insert(parts, tostring(s))
	end
	return table.concat(parts, ",")
end

-- 이 세션으로는 더 이상 저장소를 부르지 않는지 확인한다.
function Fake.assertNoMoreWrites(world: any, deps: ProfileSession.Deps, session: any, label: string)
	local calls = world.updateCalls
	ProfileSession.save(deps, session)
	ProfileSession.release(deps, session)
	assert(world.updateCalls == calls, `{label}: 이후 저장소 호출이 있었다`)
end

-- 협력 스케줄러: deps.sleep과 deps.spawn을 코루틴으로 바꿔 여러 작업이 번갈아 돌게 한다.
-- 가장 먼저 깨는 작업부터 돌고, 같은 시각이면 먼저 등록된 작업이 먼저 돈다.
-- latency를 주면 저장소 호출마다 그만큼 양보한 뒤 transform을 실행한다 (호출이 겹치는 상황 재현).
function Fake.scheduler(world: any, deps: any, latency: number?)
	local tasks: { any } = {}
	local order = 0
	local sched = {}

	function sched.spawn(fn: () -> ())
		order += 1
		table.insert(tasks, { co = coroutine.create(fn), wake = world.clock, order = order })
	end

	-- time(절대 시각)에 fn을 시작한다
	function sched.at(time: number, fn: () -> ())
		sched.spawn(function()
			if time > world.clock then
				coroutine.yield(time)
			end
			fn()
		end)
	end

	deps.spawn = sched.spawn
	deps.sleep = function(seconds: number)
		table.insert(world.sleeps, seconds)
		coroutine.yield(world.clock + seconds)
	end
	if latency then
		local inner = deps.update
		deps.update = function(key: string, transform: (any) -> any): (boolean, any)
			coroutine.yield(world.clock + latency)
			return inner(key, transform)
		end
	end

	function sched.run()
		local steps = 0
		while #tasks > 0 do
			steps += 1
			assert(steps < 200000, "스케줄러: 작업이 끝나지 않는다")
			local best = 1
			for i = 2, #tasks do
				local a, b = tasks[i], tasks[best]
				if a.wake < b.wake or (a.wake == b.wake and a.order < b.order) then
					best = i
				end
			end
			local current = table.remove(tasks, best) :: any
			world.clock = math.max(world.clock, current.wake)
			local ok, wake = coroutine.resume(current.co)
			if not ok then
				error(wake, 0)
			end
			if coroutine.status(current.co) ~= "dead" then
				order += 1
				current.wake = wake
				current.order = order
				table.insert(tasks, current)
			end
		end
	end

	return sched
end

-- 쓰기 시각 사이 간격의 최솟값 (쓰기가 2건 미만이면 math.huge)
function Fake.minWriteGap(world: any): number
	local smallest = math.huge
	for i = 2, #world.writeTimes do
		smallest = math.min(smallest, world.writeTimes[i] - world.writeTimes[i - 1])
	end
	return smallest
end

-- 가짜 저장소 자체 확인: nil이면 값 유지, 값이면 교체, 오류 횟수, 시계
do
	local world, deps = Fake.world({ Data = 1 }, 1)
	local failedOk = deps.update("k", function()
		return { Data = 2 }
	end)
	assert(not failedOk and world.record.Data == 1, "가짜: 첫 호출은 오류")
	deps.update("k", function()
		return nil
	end)
	assert(world.record.Data == 1 and world.writes == 0, "가짜: nil이면 값 유지")
	deps.update("k", function(record)
		record.Data = 3 -- 넘겨받은 사본을 바꿔도 저장된 값은 그대로다
		return { Data = 2 }
	end)
	assert(world.record.Data == 2 and world.writes == 1, "가짜: 값이면 교체")
	deps.sleep(1.5)
	assert(deps.now() == 1001.5 and Fake.sleepsText(world) == "1.5", "가짜: 시계")
end

-- 스케줄러 자체 확인: 시각 순서대로 번갈아 돈다
do
	local world, deps = Fake.world(nil)
	local sched = Fake.scheduler(world, deps)
	local trace = {}
	sched.at(1002, function()
		table.insert(trace, "b@" .. world.clock)
	end)
	sched.spawn(function()
		table.insert(trace, "a@" .. world.clock)
		deps.sleep(3)
		table.insert(trace, "a@" .. world.clock)
	end)
	sched.run()
	assert(table.concat(trace, ",") == "a@1000,b@1002,a@1003", table.concat(trace, ","))
end

return Fake
