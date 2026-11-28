--!strict

-- 서버 하나가 가진 플레이어 데이터 세션을 키(UserId) 단위로 관리한다. 순수 모듈이다: require를 하지 않는다.
-- 같은 키의 로드·해제가 겹치지 않게 순서를 지킨다. 예를 들어 같은 서버에 빠르게 재접속하면,
-- 이전 세션의 해제(마지막 저장)가 끝난 뒤에 새 로드를 시작한다. 그래서 낡은 데이터를 불러오지 않는다.
-- ProfileSession 모듈과 deps는 인자로 받는다 (호출자가 require해서 넘긴다).

export type Deps = {
	update: (key: string, transform: (record: any) -> any) -> (boolean, any),
	now: () -> number,
	sleep: (seconds: number) -> (),
	spawn: (fn: () -> ()) -> (),
	serverId: string,
	validate: (raw: unknown) -> (any, string?),
	defaults: () -> any,
}

export type SessionApi = {
	-- ProfileSession 모듈. 동결된 표는 필드가 정확히 맞아야 넘길 수 있어 상수 표는 any로 받는다.
	Status: any, -- Active
	Reason: any, -- LockLost, NotActive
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

local Reason = ProfileKeeper.Reason

function ProfileKeeper.new(deps: Deps, api: SessionApi): Keeper
	local keeper: Keeper = {
		deps = deps,
		sessionDeps = nil,
		api = api,
		sessions = {},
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

-- 키를 쓰는 작업 하나를 표시하고 실행한다. 시작과 끝 사이에 같은 키의 다른 로드가 끼어들지 못한다.
local function track<T...>(keeper: Keeper, key: string, run: () -> T...): T...
	keeper.busy[key] = true
	keeper.inFlight += 1
	local function finish(...: T...): T...
		keeper.inFlight -= 1
		keeper.busy[key] = nil
		return ...
	end
	return finish(run())
end

-- 해제: 세션을 맵에서 빼고 마지막 데이터를 쓴다. 세션이 없으면 (true).
function ProfileKeeper.close(keeper: Keeper, key: string): (boolean, string?, string?)
	local session = keeper.sessions[key]
	if session == nil then
		return true, nil, nil
	end
	keeper.sessions[key] = nil
	local ok, reason, detail = track(keeper, key, function()
		return keeper.api.release(keeper.sessionDeps, session)
	end)
	if session.LastWriteAt ~= nil then
		keeper.lastWriteAt[key] = session.LastWriteAt
	end
	return ok, reason, detail
end

-- 같은 키에 진행 중인 작업이나 살아 있는 세션이 있거나, 직전 세션의 마지막 쓰기와 간격이 모자라면 참
local function isKeyBlocked(keeper: Keeper, key: string): boolean
	if keeper.busy[key] or keeper.sessions[key] ~= nil then
		return true
	end
	local last = keeper.lastWriteAt[key]
	return last ~= nil and keeper.deps.now() - last < keeper.api.MIN_WRITE_INTERVAL
end

-- 로드. isGone()이 참이 되면(플레이어 퇴장) 기다림을 멈춘다. 성공하면 (세션), 실패하면 (nil, 사유, 상세).
function ProfileKeeper.open(
	keeper: Keeper,
	key: string,
	isGone: () -> boolean
): (any, string?, string?)
	local waited = 0
	while isKeyBlocked(keeper, key) do
		if keeper.closing then
			return nil, Reason.Closing, nil
		elseif isGone() then
			return nil, Reason.Gone, nil
		elseif waited >= ProfileKeeper.MAX_KEY_WAIT_SECONDS then
			return nil, Reason.KeyBusy, nil
		end
		keeper.deps.sleep(ProfileKeeper.WAIT_STEP)
		waited += ProfileKeeper.WAIT_STEP
	end
	if keeper.closing then
		return nil, Reason.Closing, nil
	end

	local session, reason, detail = track(keeper, key, function()
		return keeper.api.load(keeper.sessionDeps, key)
	end)
	if session.Status ~= keeper.api.Status.Active then
		return nil, reason, detail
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

-- 전원 저장. 결과마다 onResult(key, 성공, 사유, 상세)를 부른다. 락을 잃은 세션은 맵에서 뺀다.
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
end

-- 서버 종료: 새 로드를 막고 전원을 해제한다. timeout초 안에 끝나지 않은 작업 수를 돌려준다.
function ProfileKeeper.shutdown(keeper: Keeper, timeout: number): number
	keeper.closing = true
	for key in keeper.sessions do
		keeper.deps.spawn(function()
			ProfileKeeper.close(keeper, key)
		end)
	end
	local waited = 0
	while keeper.inFlight > 0 or next(keeper.sessions) ~= nil or next(keeper.busy) ~= nil do
		if waited >= timeout then
			break
		end
		keeper.deps.sleep(ProfileKeeper.WAIT_STEP)
		waited += ProfileKeeper.WAIT_STEP
	end
	local pending = keeper.inFlight
	for _ in keeper.sessions do
		pending += 1
	end
	return pending
end

return table.freeze(ProfileKeeper)
