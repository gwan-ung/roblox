--!strict

-- 플레이어 데이터의 생명주기를 Roblox 이벤트에 연결한다: 접속 시 로드, 60초마다 자동 저장, 퇴장 시 해제,
-- 서버 종료 시 전원 해제. 순서와 판정은 server/Data의 ProfileKeeper·ProfileSession이 한다.
-- 다른 Service는 getData / setData로만 데이터를 읽고 바꾼다. Remote로 노출하지 않는다.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local PlayerDataStore = require(ServerScriptService.Server.Data.PlayerDataStore)
local ProfileKeeper = require(ServerScriptService.Server.Data.ProfileKeeper)
local ProfileSchema = require(ServerScriptService.Server.Data.ProfileSchema)
local ProfileSession = require(ServerScriptService.Server.Data.ProfileSession)

local AUTOSAVE_SECONDS = 60
local CLOSE_TIMEOUT_SECONDS = 25 -- Roblox의 BindToClose 한도(30초)보다 여유를 둔다
local KICK_LOAD_FAILED = "We couldn't load your save data. Please rejoin in a moment."
local KICK_LOCK_LOST = "Your save data was opened on another server. Please rejoin."
local DEBUG_FUNCTION_NAME = "ProfileDebug"

local ProfileService = {}

local keeper: ProfileKeeper.Keeper
local owners: { [Player]: string } = {} -- 로드에 성공한 플레이어 → 키
local opening: { [Player]: boolean } = {}

local function deepFreeze<T>(value: T): T
	if type(value) == "table" and not table.isfrozen(value :: any) then
		for _, child in value :: any do
			deepFreeze(child)
		end
		table.freeze(value :: any)
	end
	return value
end

local function describe(reason: string?, detail: string?): string
	return if detail then `{reason}: {detail}` else tostring(reason)
end

local function playerForKey(key: string): Player?
	for player, owned in owners do
		if owned == key then
			return player
		end
	end
	return nil
end

local function onPlayerAdded(player: Player)
	if owners[player] or opening[player] then
		return
	end
	opening[player] = true
	local key = PlayerDataStore.keyFor(player.UserId)
	local session, reason, detail = ProfileKeeper.open(keeper, key, function(): boolean
		return player.Parent == nil
	end)
	opening[player] = nil

	if session == nil then
		if reason == ProfileKeeper.Reason.Gone or reason == ProfileKeeper.Reason.Closing then
			return
		end
		warn(`[ProfileService] load failed userId={player.UserId}: {describe(reason, detail)}`)
		if player.Parent ~= nil then
			player:Kick(KICK_LOAD_FAILED)
		end
		return
	end
	session.Data = deepFreeze(session.Data)
	if player.Parent == nil then
		ProfileKeeper.close(keeper, key) -- 로드가 끝난 직후 떠났다 (양보 없이 바로 해제)
		return
	end
	owners[player] = key
end

local function onPlayerRemoving(player: Player)
	local key = owners[player]
	owners[player] = nil
	if key == nil then
		return -- 로드 중이면 open이 Gone으로 끝나며 스스로 해제한다
	end
	local ok, reason, detail = ProfileKeeper.close(keeper, key)
	if not ok and reason ~= ProfileSession.Reason.NotActive then
		warn(`[ProfileService] release failed userId={player.UserId}: {describe(reason, detail)}`)
	end
end

local function autosaveAll()
	ProfileKeeper.saveAll(
		keeper,
		function(key: string, ok: boolean, reason: string?, detail: string?)
			if ok or reason == ProfileSession.Reason.NotActive then
				return
			end
			warn(`[ProfileService] autosave failed key={key}: {describe(reason, detail)}`)
			if reason == ProfileSession.Reason.LockLost then
				local player = playerForKey(key)
				if player then
					owners[player] = nil
					player:Kick(KICK_LOCK_LOST) -- 더 저장할 수 없는 상태로 플레이하게 두지 않는다
				end
			end
		end
	)
end

local function onClose()
	local pending = ProfileKeeper.shutdown(keeper, CLOSE_TIMEOUT_SECONDS)
	table.clear(owners)
	if pending > 0 then
		warn(`[ProfileService] shutdown save timed out pending={pending}`)
	else
		print("[ProfileService] shutdown save complete")
	end
end

-- 로드된 플레이어의 데이터(동결된 표). 로드되지 않았으면 nil.
function ProfileService.getData(player: Player): ProfileSchema.Data?
	local key = owners[player]
	return if key then ProfileKeeper.get(keeper, key) else nil
end

-- 데이터를 통째로 교체한다 (Economy 결과 반영). 스키마를 어기거나 로드되지 않았으면 (false, 사유).
function ProfileService.setData(player: Player, data: ProfileSchema.Data): (boolean, string?)
	local key = owners[player]
	if key == nil then
		return false, ProfileSession.Reason.NotActive
	end
	local ok, reason = ProfileKeeper.set(keeper, key, data)
	if ok then
		local stored = ProfileKeeper.get(keeper, key)
		deepFreeze(stored)
	end
	return ok, reason
end

-- Studio 전용 확인 경로: 명령창의 require는 게임 스크립트와 다른 모듈 사본을 받으므로,
-- ServerStorage의 BindableFunction으로 이 모듈의 실제 상태에 접근한다 (docs/guides/setup.md).
local function createStudioDebug()
	local debugFunction = Instance.new("BindableFunction")
	debugFunction.Name = DEBUG_FUNCTION_NAME
	debugFunction.OnInvoke = function(action: unknown, player: unknown, amount: unknown): any
		if typeof(player) ~= "Instance" or not (player :: Instance):IsA("Player") then
			return 'usage: Invoke("get" | "setStardust", player, amount?)'
		end
		local target = player :: Player
		if action == "get" then
			return ProfileService.getData(target)
		elseif action == "setStardust" and type(amount) == "number" then
			local current = ProfileService.getData(target)
			if current == nil then
				return false, "not loaded"
			end
			local copy = table.clone(current) :: any
			copy.Stardust = amount
			return ProfileService.setData(target, copy)
		end
		return "unknown action"
	end
	debugFunction.Parent = ServerStorage
end

function ProfileService.Init()
	local serverId = if game.JobId ~= "" then game.JobId else HttpService:GenerateGUID(false)
	keeper = ProfileKeeper.new({
		update = PlayerDataStore.update,
		now = function(): number
			return DateTime.now().UnixTimestampMillis / 1000
		end,
		sleep = function(seconds: number)
			task.wait(seconds)
		end,
		spawn = function(fn: () -> ())
			task.spawn(fn)
		end,
		serverId = serverId,
		validate = function(raw: unknown): (any, string?)
			return ProfileSchema.validate(Balance, raw)
		end,
		defaults = ProfileSchema.defaults,
	}, ProfileSession)
end

function ProfileService.Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	game:BindToClose(onClose)
	if RunService:IsStudio() then
		createStudioDebug()
	end
	task.spawn(function()
		while not keeper.closing do
			task.wait(AUTOSAVE_SECONDS)
			if not keeper.closing then
				autosaveAll()
			end
		end
	end)
end

return ProfileService
