--!strict

-- 플레이어 데이터 세션: 로드, 저장, 해제의 결정 로직. 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다.
-- 저장소(UpdateAsync), 시계, 대기, 서버 ID, 스키마 함수는 deps로 받는다 (.claude/harness/plan.md D-S2-1).
-- 레코드 모양: { Data = 플레이어 데이터, Lock = { ServerId, Time } | nil } (D-S2-2)
-- 규칙: 로드에 실패한 세션은 어떤 경우에도 쓰지 않는다. 락이 내 것이 아니면 덮어쓰지 않는다.
-- 실패는 (사유 코드, 상세)로 돌려준다. 상세는 저장소가 준 오류 문자열이고 로그용이다.

export type Deps = {
	-- UpdateAsync를 pcall로 감싼 함수. transform이 nil을 돌려주면 갱신을 취소한다. (성공 여부, 결과 또는 오류)
	update: (key: string, transform: (record: any) -> any) -> (boolean, any),
	now: () -> number, -- 서버 사이에 비교할 수 있는 초 단위 시각 (UTC)
	sleep: (seconds: number) -> (),
	serverId: string,
	validate: (raw: unknown) -> (any, string?),
	defaults: () -> any,
	cancelled: (() -> boolean)?, -- 참이면 로드 재시도를 멈춘다 (서버 종료 중)
}

export type Session = {
	Key: string,
	Status: string, -- Status 값 중 하나
	Data: any,
	LastWriteAt: number?,
	Writing: boolean,
}

local ProfileSession = {}

ProfileSession.Status = table.freeze({
	Active = "Active", -- 로드 성공, 락 보유
	Failed = "Failed", -- 로드 실패. 절대 쓰지 않는다
	LockLost = "LockLost", -- 다른 서버가 락을 가져갔다. 더 쓰지 않는다
	Released = "Released", -- 해제 완료
})

ProfileSession.Reason = table.freeze({
	StoreError = "StoreError",
	LockHeld = "LockHeld",
	LockLost = "LockLost",
	NotActive = "NotActive",
	InvalidData = "InvalidData",
	NewerVersion = "NewerVersion",
	Cancelled = "Cancelled",
})

ProfileSession.STALE_LOCK_SECONDS = 300
ProfileSession.MAX_ATTEMPTS = 3
ProfileSession.LOCK_RETRY_SECONDS = 5
ProfileSession.MIN_WRITE_INTERVAL = 6
local WRITE_WAIT_STEP = 0.1

local Status = ProfileSession.Status
local Reason = ProfileSession.Reason

local function backoff(attempt: number): number
	return 2 ^ (attempt - 1) -- 1초, 2초, ...
end

local function isCancelled(deps: Deps): boolean
	return deps.cancelled ~= nil and deps.cancelled()
end

local function isOwnLock(deps: Deps, lock: any): boolean
	return type(lock) == "table" and lock.ServerId == deps.serverId
end

-- 다른 서버가 STALE_LOCK_SECONDS 안에 갱신한 락이면 참.
-- 모양이 틀리거나(Time이 유한한 수가 아님) 현재보다 STALE_LOCK_SECONDS 넘게 미래인 락은 손상으로 보고 무시한다.
local function isForeignLiveLock(deps: Deps, lock: any, now: number): boolean
	if type(lock) ~= "table" or lock.ServerId == deps.serverId then
		return false
	end
	local time = lock.Time
	if type(time) ~= "number" or time ~= time or time == math.huge or time == -math.huge then
		return false
	end
	local age = now - time
	return age < ProfileSession.STALE_LOCK_SECONDS and age > -ProfileSession.STALE_LOCK_SECONDS
end

-- 한 세션의 쓰기가 겹치지 않고 쓰기 사이가 MIN_WRITE_INTERVAL초 이상이 될 때까지 기다린 뒤 슬롯을 잡는다.
-- 대기는 다른 코루틴에 양보하므로, 마지막 확인과 Writing = true 사이에는 양보하지 않는다.
local function acquireWriteSlot(deps: Deps, session: Session)
	while true do
		if session.Writing then
			deps.sleep(WRITE_WAIT_STEP)
		else
			local elapsed = if session.LastWriteAt == nil
				then math.huge
				else deps.now() - session.LastWriteAt
			if elapsed >= ProfileSession.MIN_WRITE_INTERVAL then
				session.Writing = true
				return
			end
			deps.sleep(ProfileSession.MIN_WRITE_INTERVAL - elapsed)
		end
	end
end

-- 로드: 성공하면 Status = Active인 세션, 실패하면 Status = Failed인 세션과 (사유, 상세)를 돌려준다.
function ProfileSession.load(deps: Deps, key: string): (Session, string?, string?)
	local session: Session =
		{ Key = key, Status = Status.Failed, Data = nil, LastWriteAt = nil, Writing = false }
	local errorAttempts = 0
	local lockAttempts = 0

	while true do
		if isCancelled(deps) then
			return session, Reason.Cancelled, nil
		end
		local outcome: string? = nil
		local loaded: any = nil
		local failure: string? = nil

		local ok, result = deps.update(key, function(record: any): any
			outcome, loaded, failure = nil, nil, nil
			local now = deps.now()
			if record == nil then
				outcome, loaded = "ok", deps.defaults()
				return { Data = loaded, Lock = { ServerId = deps.serverId, Time = now } }
			end
			if type(record) ~= "table" then
				outcome, failure = "invalid", Reason.InvalidData
				return nil
			end
			if isForeignLiveLock(deps, record.Lock, now) then
				outcome = "locked"
				return nil
			end
			local data, why = deps.validate(record.Data)
			if data == nil then
				outcome = "invalid"
				failure = if why == Reason.NewerVersion
					then Reason.NewerVersion
					else Reason.InvalidData
				return nil
			end
			outcome, loaded = "ok", data
			return { Data = data, Lock = { ServerId = deps.serverId, Time = now } }
		end)

		if ok and outcome == "ok" then
			session.Status = Status.Active
			session.Data = loaded
			session.LastWriteAt = deps.now()
			return session, nil, nil
		elseif ok and outcome == "invalid" then
			return session, failure, nil
		elseif ok and outcome == "locked" then
			lockAttempts += 1
			if lockAttempts >= ProfileSession.MAX_ATTEMPTS then
				return session, Reason.LockHeld, nil
			end
			deps.sleep(ProfileSession.LOCK_RETRY_SECONDS)
		else
			-- 저장소 오류, 또는 transform이 불리지 않은 채 끝난 경우
			errorAttempts += 1
			local detail = if ok
				then "update returned without calling transform"
				else tostring(result)
			if errorAttempts >= ProfileSession.MAX_ATTEMPTS then
				return session, Reason.StoreError, detail
			end
			deps.sleep(backoff(errorAttempts))
		end
	end
end

-- 락이 내 것일 때만 쓴다. releaseLock이면 락을 지운다.
local function write(
	deps: Deps,
	session: Session,
	releaseLock: boolean
): (boolean, string?, string?)
	if session.Status ~= Status.Active then
		return false, Reason.NotActive, nil
	end
	acquireWriteSlot(deps, session)
	if session.Status ~= Status.Active then
		session.Writing = false
		return false, Reason.NotActive, nil -- 기다리는 사이 다른 쓰기가 상태를 바꿨다
	end
	-- 슬롯을 잡은 뒤에 검증해서, 기다리는 사이 바뀐 최신 데이터를 쓴다
	local data, why = deps.validate(session.Data)
	if data == nil then
		session.Writing = false
		local reason = if why == Reason.NewerVersion
			then Reason.NewerVersion
			else Reason.InvalidData
		return false, reason, nil
	end

	local attempts = 0
	local success, reason, detail = false, nil :: string?, nil :: string?
	while true do
		local outcome: string? = nil
		local ok, result = deps.update(session.Key, function(record: any): any
			outcome = nil
			if type(record) ~= "table" or not isOwnLock(deps, record.Lock) then
				outcome = "lost"
				return nil
			end
			outcome = "ok"
			local lock = if releaseLock
				then nil
				else { ServerId = deps.serverId, Time = deps.now() }
			return { Data = data, Lock = lock }
		end)

		if ok and outcome == "ok" then
			-- session.Data는 바꾸지 않는다: 호출자가 동결해 둔 표를 그대로 둔다
			session.LastWriteAt = deps.now()
			if releaseLock then
				session.Status = Status.Released
			end
			success = true
			break
		elseif ok and outcome == "lost" then
			session.Status = Status.LockLost
			reason = Reason.LockLost
			break
		end
		attempts += 1
		detail = if ok then "update returned without calling transform" else tostring(result)
		if attempts >= ProfileSession.MAX_ATTEMPTS then
			reason = Reason.StoreError -- 세션은 Active로 남아 다음 저장에서 다시 시도한다
			break
		end
		deps.sleep(backoff(attempts))
	end

	session.Writing = false
	return success, reason, if success then nil else detail
end

-- 주기 저장, 수동 저장: 락을 유지한 채 데이터를 쓴다. (성공 여부, 사유, 상세)
function ProfileSession.save(deps: Deps, session: Session): (boolean, string?, string?)
	return write(deps, session, false)
end

-- 해제: 마지막 데이터를 쓰고 락을 지운다. (성공 여부, 사유, 상세)
function ProfileSession.release(deps: Deps, session: Session): (boolean, string?, string?)
	return write(deps, session, true)
end

return table.freeze(ProfileSession)
