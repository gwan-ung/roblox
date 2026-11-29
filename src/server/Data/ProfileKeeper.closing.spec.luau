--!strict

-- ProfileKeeper 종료 테스트: K8 (Sprint 11, tech-debt #16) 서버 종료 중 보류 확인 저장 실패의 보고 사유,
-- N3 (held.spec에서 옮김, 300줄 한도) 종료 시간 초과 때 pending 보고.
-- K1~K7·N1~N6은 ProfileKeeper.held.spec.luau. 협력 스케줄러로 작업을 번갈아 돌린다 (ProfileSessionFake.spec).
local Fake = require("./ProfileSessionFake.spec")
local ProfileKeeper = require("./ProfileKeeper")
local ProfileSession = require("./ProfileSession")
local ProfileShutdown = require("./ProfileShutdown")

local KEY = Fake.KEY
local Reason = ProfileKeeper.Reason

local function setup(initial: any?)
	local world, deps = Fake.world(initial)
	local sched = Fake.scheduler(world, deps, 0.5)
	local keeper = ProfileKeeper.new(deps :: any, ProfileSession)
	return world, sched, keeper
end

local function never(): boolean
	return false
end

-- 로드 → 해제가 저장소 오류로 3번 실패해 보류된 상태까지 (held.spec의 heldSession과 같다)
local function heldSession()
	local world, deps = Fake.world(nil)
	local sched = Fake.scheduler(world, deps, 0.5)
	local keeper = ProfileKeeper.new(deps :: any, ProfileSession)
	sched.at(1000, function()
		assert(ProfileKeeper.open(keeper, KEY, never), "준비: 로드")
	end)
	sched.at(1010, function()
		world.failures = 3
		ProfileKeeper.close(keeper, KEY)
	end)
	return world, sched, keeper
end

-- K8 (Sprint 11, tech-debt #16): 오래된 보류의 확인 저장이 실패하는 사이 서버가 닫히기 시작하면
-- StoreError가 아니라 Closing으로 보고한다(종료 중 불필요한 경고·킥 방지). 보류 데이터는 버리지 않는다.
do
	local world, sched, keeper = heldSession()
	local reason: string? = nil
	local opened: any = "unset"
	local at = 1000 + ProfileKeeper.HELD_ADOPT_SECONDS + 5
	sched.at(at, function()
		world.failures = 100 -- 저장소가 계속 실패한다
		opened, reason = ProfileKeeper.open(keeper, KEY, never)
	end)
	sched.at(at + 0.1, function()
		keeper.closing = true -- 확인 저장이 도는 사이 종료가 시작됐다
	end)
	sched.run()
	assert(opened == nil, "K8 이어받지 못한다")
	assert(reason == Reason.Closing, `K8 종료 사유로 보고 ({reason})`)
	assert(keeper.held[KEY] ~= nil, "K8 보류는 남는다")
end

-- N3: 종료 시간 초과 때 pending을 보고한다
do
	local _, sched, keeper = setup(nil)
	local pending = -1
	sched.at(1000, function()
		keeper.busy["Player_7"] = true
		pending = ProfileShutdown.run(ProfileKeeper, keeper, 5)
	end)
	sched.run()
	assert(
		pending == 1 and keeper.busy["Player_7"],
		"N3 끝나지 않은 작업이 pending에 들어간다"
	)
	local _, sched2, keeper2 = setup(nil)
	local pending2 = -1
	sched2.at(1000, function()
		keeper2.inFlight = 2
		pending2 = ProfileShutdown.run(ProfileKeeper, keeper2, 5)
	end)
	sched2.run()
	assert(pending2 == 2, `N3 시간 초과 pending {pending2}`)
end
