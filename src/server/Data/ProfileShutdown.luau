--!strict

-- 서버 종료 때 플레이어 데이터 세션 정리 (ProfileKeeper에서 나눔, .claude/harness/plan.md Sprint 11 D-S11-8).
-- 순수 모듈이다: require를 하지 않는다. ProfileKeeper 모듈은 인자로 받는다.
-- 새 로드를 막고 전원을 해제하며 실제 시각으로 timeout초까지 기다린다. 보류는 마지막으로 한 번 더 시도하고,
-- 실패하면 pending에 센다. 끝나지 않은 일의 수(pending)를 돌려준다.

local ProfileShutdown = {}

-- 끝나지 않은 일의 수: 세션·보류·진행 중인 키를 한 번씩 센다 (키 없는 자동 저장은 inFlight)
function ProfileShutdown.pendingCount(keeper: any): number
	local keys = {}
	for _, map in { keeper.sessions, keeper.held, keeper.busy } :: { { [string]: any } } do
		for key in map do
			keys[key] = true
		end
	end
	local count = 0
	for _ in keys do
		count += 1
	end
	return math.max(count, keeper.inFlight)
end

function ProfileShutdown.run(keeperApi: any, keeper: any, timeout: number): number
	keeper.closing = true
	for key in keeper.sessions do
		keeper.deps.spawn(function()
			keeperApi.close(keeper, key)
		end)
	end
	local attempts: { [string]: string } = {} -- 키 → "running" | "done"
	local function finalAttempts(): boolean
		local waiting = false
		for key, session in keeper.held do
			if attempts[key] == nil and not keeper.busy[key] then
				attempts[key] = "running"
				keeper.deps.spawn(function()
					keeperApi.retryHeld(keeper, key, session)
					attempts[key] = "done"
				end)
			end
			waiting = waiting or attempts[key] ~= "done"
		end
		return waiting
	end
	local started = keeper.deps.now()
	while true do
		local heldWaiting = finalAttempts()
		local busy = keeper.inFlight > 0 or next(keeper.sessions) ~= nil or next(keeper.busy) ~= nil
		if not (busy or heldWaiting) or keeper.deps.now() - started >= timeout then
			break
		end
		keeper.deps.sleep(keeperApi.WAIT_STEP)
	end
	return ProfileShutdown.pendingCount(keeper)
end

return table.freeze(ProfileShutdown)
