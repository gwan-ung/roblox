--!strict

-- 서버 하나가 가진 플레이어 데이터 세션을 키(UserId) 단위로 관리한다. 순수 모듈이다: require를 하지 않는다.
-- 같은 키의 로드·해제가 겹치지 않게 한다: 빠른 재접속도 이전 세션의 마지막 저장이 끝난 뒤에 로드한다.
-- 해제가 저장소 오류로 끝난 세션은 버리지 않고 보류해 두었다가 다시 해제하거나 재접속에 이어준다 (Sprint 6 D-S6-1).
-- ProfileSession 모듈과 deps는 인자로 받는다.

export type Deps = {
	update: (key: string, transform: (record: any) -> any) -> (boolean, any),
	now: () -> number,
	sleep: (seconds: number) -> (),
	spawn: (fn: () -> ()) -> (),
	serverId: string,
	validate: (raw: unknown) -> (any, string?),
	defaults: () -> any,
}

-- ProfileSession 모듈. 동결된 표는 필드가 정확히 맞아야 넘길 수 있어 상수 표는 any로 받는다.
export type SessionApi = {
	Status: any, -- Active
	Reason: any, -- LockLost, NotActive, StoreError
	MIN_WRITE_INTERVAL: number,
	load: (deps: any, key: string) -> (any, string?, string?),
	save: (deps: any, session: any) -> (boolean, string?, string?),
	release: (deps: any, session: any) -> (boolean, string?, string?),
}

export type Keeper = {
	deps: Deps,
	sessionDeps: any,
	api: SessionApi,
	sessions: { [string]: any },
	held: { [string]: any }, -- 해제가 저장소 오류로 끝난 세션 (락은 아직 이 서버 것)
	busy: { [string]: boolean },
	lastWriteAt: { [string]: number }, -- 끝난 세션의 마지막 쓰기 시각 (같은 키 쓰기 간격용)
	inFlight: number,
	closing: boolean,
}

local ProfileKeeper = {}

ProfileKeeper.Reason = table.freeze({
	KeyBusy = "KeyBusy", -- 같은 키의 이전 세션이 끝나지 않았다
	Closing = "Closing", -- 서버가 닫히는 중이다
	Gone = "Gone", -- 기다리거나 로드하는 사이 플레이어가 떠났다
})

ProfileKeeper.WAIT_STEP = 0.1
ProfileKeeper.MAX_KEY_WAIT_SECONDS = 30
ProfileKeeper.HELD_ADOPT_SECONDS = 270 -- 마지막 쓰기에서 이 시간 안의 보류는 확인 없이 이어받는다 (락 만료 300초 전)
ProfileKeeper.HELD_RETRIES_PER_SAVE = 5 -- 자동 저장 한 번에 다시 시도할 보류 수 (DataStore 예산 보호)

local Reason = ProfileKeeper.Reason

function ProfileKeeper.new(deps: Deps, api: SessionApi): Keeper
	local keeper: Keeper = {
		deps = deps,
		sessionDeps = nil,
		api = api,
		sessions = {},
		held = {},
		busy = {},
		lastWriteAt = {},
		inFlight = 0,
		closing = false,
	}
	local sessionDeps = table.clone(deps) :: any
	sessionDeps.cancelled = function(): boolean
		return keeper.closing
	end
	keeper.sessionDeps = sessionDeps
	return keeper
end

-- 키 작업 하나를 표시하고 실행한다(그동안 같은 키의 로드가 끼어들지 못한다). run이 던지면 표시를 되돌리고 다시 던진다.
local function track(
	keeper: Keeper,
	key: string,
	run: () -> (any, string?, string?)
): (any, string?, string?)
	keeper.busy[key] = true
	keeper.inFlight += 1
	local ok, first, reason, detail = pcall(run)
	keeper.inFlight -= 1
	keeper.busy[key] = nil
	if not ok then
		error(first, 0)
	end
	return first, reason, detail
end

-- 세션 하나를 해제한다. 저장소 오류로 끝나면 보류 목록에 둔다.
local function release(keeper: Keeper, key: string, session: any): (boolean, string?, string?)
	local ok, reason, detail = track(keeper, key, function()
		return keeper.api.release(keeper.sessionDeps, session)
	end)
	keeper.lastWriteAt[key] = session.LastWriteAt or keeper.lastWriteAt[key]
	if ok then
		if keeper.held[key] == session then
			keeper.held[key] = nil
		end
	elseif
		reason == keeper.api.Reason.StoreError and session.Status == keeper.api.Status.Active
	then
		keeper.held[key] = session -- 락은 아직 내 것이다. 다음 자동 저장이나 재접속에서 이어 간다
	elseif keeper.held[key] == session then
		keeper.held[key] = nil -- 락을 잃었다: 더 쓸 수 없다
	end
	return ok, reason, detail
end

-- 해제: 세션을 맵에서 빼고 마지막 데이터를 쓴다. 세션이 없으면 (true).
function ProfileKeeper.close(keeper: Keeper, key: string): (boolean, string?, string?)
	local session = keeper.sessions[key]
	if session == nil then
		return true, nil, nil
	end
	keeper.sessions[key] = nil
	return release(keeper, key, session)
end

-- 진행 중인 작업, 살아 있는 세션, 직전 쓰기와의 간격 부족이면 참. 보류 세션은 막지 않는다(open이 이어받는다).
local function isKeyBlocked(keeper: Keeper, key: string): boolean
	if keeper.busy[key] or keeper.sessions[key] ~= nil then
		return true
	end
	if keeper.held[key] ~= nil then
		return false
	end
	local last = keeper.lastWriteAt[key]
	return last ~= nil and keeper.deps.now() - last < keeper.api.MIN_WRITE_INTERVAL
end

-- 로드. isGone()이 참이면(퇴장) 기다림을 멈춘다. 성공하면 (세션), 실패하면 (nil, 사유, 상세). 실제 시각으로 잰다.
function ProfileKeeper.open(
	keeper: Keeper,
	key: string,
	isGone: () -> boolean
): (any, string?, string?)
	local started = keeper.deps.now()
	while isKeyBlocked(keeper, key) do
		if keeper.closing then
			return nil, Reason.Closing, nil
		elseif isGone() then
			return nil, Reason.Gone, nil
		elseif keeper.deps.now() - started >= ProfileKeeper.MAX_KEY_WAIT_SECONDS then
			return nil, Reason.KeyBusy, nil
		end
		keeper.deps.sleep(ProfileKeeper.WAIT_STEP)
	end
	if keeper.closing then
		return nil, Reason.Closing, nil
	end

	-- 보류 세션을 이어받는다(최신 데이터는 여기에만 있다). 오래됐으면 먼저 저장해 락을 확인한다: 잃었으면 저장소를 읽고,
	-- 저장소 오류면 보류를 그대로 두고 실패를 돌려준다(데이터를 버리지 않는다).
	local session = keeper.held[key]
	local age = keeper.deps.now() - (if session then session.LastWriteAt or -math.huge else 0)
	if
		session ~= nil
		and session.Status == keeper.api.Status.Active
		and age >= ProfileKeeper.HELD_ADOPT_SECONDS
	then
		local ok, reason, detail = track(keeper, key, function()
			return keeper.api.save(keeper.sessionDeps, session)
		end)
		if not ok and session.Status == keeper.api.Status.Active then
			return nil, reason, detail
		end
	end
	keeper.held[key] = nil
	if session == nil or session.Status ~= keeper.api.Status.Active then
		local reason, detail
		session, reason, detail = track(keeper, key, function()
			return keeper.api.load(keeper.sessionDeps, key)
		end)
		if session.Status ~= keeper.api.Status.Active then
			return nil, reason, detail
		end
	end
	keeper.sessions[key] = session
	if keeper.closing or isGone() then
		ProfileKeeper.close(keeper, key) -- 로드하는 사이 떠났거나 서버가 닫힌다: 바로 해제한다
		return nil, if keeper.closing then Reason.Closing else Reason.Gone, nil
	end
	return session, nil, nil
end

function ProfileKeeper.get(keeper: Keeper, key: string): any
	local session = keeper.sessions[key]
	return if session ~= nil and session.Status == keeper.api.Status.Active
		then session.Data
		else nil
end

-- 데이터 교체. 스키마를 어기거나 세션이 없으면 (false, 사유).
function ProfileKeeper.set(keeper: Keeper, key: string, data: any): (boolean, string?)
	local session = keeper.sessions[key]
	if session == nil or session.Status ~= keeper.api.Status.Active then
		return false, keeper.api.Reason.NotActive
	end
	local validated, reason = keeper.deps.validate(data)
	if validated == nil then
		return false, reason
	end
	session.Data = validated
	return true, nil
end

-- 보류 세션 하나의 해제를 다시 시도한다. 이미 다른 작업 중이거나 이어받았으면 건너뛰고 nil을 돌려준다.
local function retryHeld(keeper: Keeper, key: string, session: any): (boolean?, string?, string?)
	if keeper.held[key] ~= session or keeper.busy[key] then
		return nil, nil, nil
	end
	return release(keeper, key, session)
end

-- 전원 저장, 결과마다 onResult(key, 성공, 사유, 상세). 락을 잃은 세션은 뺀다. 보류는 HELD_RETRIES_PER_SAVE개까지 재시도.
function ProfileKeeper.saveAll(keeper: Keeper, onResult: (string, boolean, string?, string?) -> ())
	for key, session in keeper.sessions do
		keeper.inFlight += 1
		keeper.deps.spawn(function()
			local ok, reason, detail = keeper.api.save(keeper.sessionDeps, session)
			keeper.inFlight -= 1
			if reason == keeper.api.Reason.LockLost and keeper.sessions[key] == session then
				keeper.sessions[key] = nil
			end
			onResult(key, ok, reason, detail)
		end)
	end
	local retries = 0
	for key, session in keeper.held do
		if retries >= ProfileKeeper.HELD_RETRIES_PER_SAVE then
			break
		end
		if not keeper.busy[key] then
			retries += 1
			keeper.deps.spawn(function()
				local ok, reason, detail = retryHeld(keeper, key, session)
				if ok ~= nil then -- 건너뛴 재시도는 보고하지 않는다
					onResult(key, ok, reason, detail)
				end
			end)
		end
	end
end

-- 끝나지 않은 일의 수: 세션·보류·진행 중인 키를 한 번씩 센다 (키 없는 자동 저장은 inFlight)
local function pendingCount(keeper: Keeper): number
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

-- 서버 종료: 새 로드를 막고 전원을 해제하며 실제 시각으로 timeout초까지 기다린다. 보류는 마지막으로 한 번 더 시도하고,
-- 실패하면 pending에 센다.
function ProfileKeeper.shutdown(keeper: Keeper, timeout: number): number
	keeper.closing = true
	for key in keeper.sessions do
		keeper.deps.spawn(function()
			ProfileKeeper.close(keeper, key)
		end)
	end
	local attempts: { [string]: string } = {} -- 키 → "running" | "done"
	local function finalAttempts(): boolean
		local waiting = false
		for key, session in keeper.held do
			if attempts[key] == nil and not keeper.busy[key] then
				attempts[key] = "running"
				keeper.deps.spawn(function()
					retryHeld(keeper, key, session)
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
		keeper.deps.sleep(ProfileKeeper.WAIT_STEP)
	end
	return pendingCount(keeper)
end

return table.freeze(ProfileKeeper)
