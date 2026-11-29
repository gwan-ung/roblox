--!strict

-- 클라이언트 Remote 4개(Swing, Convert, BuyUpgrade, UnlockZone)를 처리한다 (.claude/harness/plan.md Sprint 3).
-- 순서: 빈도 제한 → 판정(PlayerActions) → 저장(ProfileService.setData) → 조각 수거(ShardLedger.claim).
-- 저장이 거부되면 조각은 월드에 남는다. 판정부터 수거까지 양보하지 않으므로 다른 요청이 끼어들지 못한다.
-- 결과를 정하는 값(위치, 개수, 가격, 시각)은 모두 서버가 가진 값이다. 클라이언트 인자는 축 이름과 구역 이름뿐이다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local BonusService = require(ServerScriptService.Server.Services.BonusService)
local Collect = require(ReplicatedStorage.Shared.Util.Collect)
local Economy = require(ReplicatedStorage.Shared.Util.Economy)
local LogText = require(ReplicatedStorage.Shared.Util.LogText)
local MapService = require(ServerScriptService.Server.Services.MapService)
local PassService = require(ServerScriptService.Server.Services.PassService)
local PlayerActions = require(ServerScriptService.Server.Services.PlayerActions)
local ProfileService = require(ServerScriptService.Server.Services.ProfileService)
local RateLimit = require(ReplicatedStorage.Shared.Util.RateLimit)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local ShardLedger = require(ServerScriptService.Server.Services.ShardLedger)
local ShardService = require(ServerScriptService.Server.Services.ShardService)
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)

local Names = Remotes.Names
local Code = PlayerActions.Code

-- 초당 허용 횟수 (spec 하드 임계값)
local LIMITS = {
	[Names.Swing] = 10,
	[Names.Convert] = 5,
	[Names.BuyUpgrade] = 5,
	[Names.UnlockZone] = 5,
}

-- 정상 플레이에서도 자주 나오는 결과. 로그를 남기지 않는다.
local ROUTINE = {
	[Code.Ok] = true,
	[Code.Cooldown] = true,
	[Code.BagFull] = true,
	[Code.NothingInRange] = true,
	[Code.EmptyBag] = true,
	[Code.NotAtObservatory] = true,
	[Code.NotLoaded] = true,
	[Code.NoCharacter] = true,
	[Economy.Reason.InsufficientFunds] = true,
	[Economy.Reason.MaxLevel] = true,
	[Economy.Reason.AlreadyUnlocked] = true,
	[Economy.Reason.PreviousZoneLocked] = true, -- 장벽 프롬프트를 순서와 다르게 눌렀을 때도 나온다
}

local ActionService = {}

local env: PlayerActions.Env =
	{ Balance = Balance, Layout = WorldLayout, Economy = Economy, Collect = Collect }
local limiter: RateLimit.Limiter
local lastSwingAt: { [Player]: number } = {}

local function now(): number
	return os.clock()
end

-- 로그에 클라이언트 값을 그대로 찍지 않는다: 앞 32자까지, 제어 문자는 이스케이프, 그 밖은 타입만 (LogText).
local function describeArgument(value: unknown): string
	return LogText.describe(value)
end

-- 서버가 아는 캐릭터 위치. 캐릭터가 없거나 죽었으면 nil.
local function originOf(player: Player): PlayerActions.Position?
	local character = player.Character
	if character == nil then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if root == nil or not root:IsA("BasePart") or humanoid == nil or humanoid.Health <= 0 then
		return nil
	end
	local position = root.Position
	return { X = position.X, Y = position.Y, Z = position.Z }
end

-- 같은 플레이어 × Remote의 거부 경고는 이 간격(초)에 한 번만 남긴다 (Sprint 6 D-S6-5)
local REJECTION_LOG_SECONDS = 5
local lastRejectionLogAt: { [Player]: { [string]: number } } = {}

local function shouldLogRejection(player: Player, remote: string): boolean
	local byRemote = lastRejectionLogAt[player] or {}
	lastRejectionLogAt[player] = byRemote
	local last = byRemote[remote]
	local time = os.clock()
	if last ~= nil and time - last < REJECTION_LOG_SECONDS then
		return false
	end
	byRemote[remote] = time
	return true
end

-- 저장이 거부됐을 때 클라이언트에 보내는 결과 코드
local SAVE_REJECTED = "SaveRejected"

-- 클릭마다 나올 수 있는 결과는 플레이어마다 이 간격(초)에 한 번만 보낸다
local THROTTLED_REPORT_SECONDS = 2
local THROTTLED_CODES = { [Code.NotLoaded] = true, [Code.NoCharacter] = true }
local lastReportAt: { [Player]: { [string]: number } } = {}

-- 행동 결과를 그 플레이어에게만 알린다 (Sprint 5 D-S5-2). 쿨다운은 클릭마다 나와 트래픽만 늘어 보내지 않는다.
-- 로드 전·캐릭터 없음도 쿨다운 판정보다 앞이라 클릭마다 나오므로 간격을 둔다.
local function report(player: Player, remote: string, code: string, gained: number?)
	if code == Code.Cooldown or player.Parent == nil then
		return
	end
	if THROTTLED_CODES[code] then
		local byCode = lastReportAt[player] or {}
		lastReportAt[player] = byCode
		local last = byCode[code]
		local time = os.clock()
		if last ~= nil and time - last < THROTTLED_REPORT_SECONDS then
			return
		end
		byCode[code] = time
	end
	Remotes.event(Names.ActionResult):FireClient(player, remote, code, gained)
end

-- 결과를 반영한다. 저장 성공 → 조각 수거. 반영했으면 true.
local function apply(
	player: Player,
	remote: string,
	outcome: PlayerActions.Result,
	argument: unknown
): boolean
	if not ROUTINE[outcome.Code] and shouldLogRejection(player, remote) then
		warn(
			`[ActionService] {remote} rejected userId={player.UserId} code={outcome.Code} arg={describeArgument(
				argument
			)}`
		)
	end
	if outcome.Data == nil then
		report(player, remote, outcome.Code, nil)
		return outcome.Code == Code.Ok
	end
	local previous = ProfileService.getData(player)
	local saved, reason = ProfileService.setData(player, outcome.Data)
	if not saved then
		warn(`[ActionService] {remote} save rejected userId={player.UserId}: {reason}`)
		report(player, remote, SAVE_REJECTED, nil)
		return false
	end
	local gained: number? = nil
	if outcome.Earned and outcome.Claim then
		-- 보너스 섬의 별 (Sprint 9): 공유 장부가 아니라 그 플레이어의 세션에서 지운다
		BonusService.claim(player, outcome.Claim, outcome.Earned)
		gained = outcome.Earned
	elseif outcome.Claim then
		ShardLedger.claim(ShardService.ledger(), outcome.Claim)
		ShardService.syncParts() -- 수거한 조각 파트를 바로 지운다
		gained = #outcome.Claim
	elseif remote == Names.Convert and previous then
		gained = outcome.Data.Stardust - previous.Stardust
	end
	report(player, remote, outcome.Code, gained)
	return true
end

local function onSwing(player: Player)
	local time = now()
	local outcome = PlayerActions.swing(env, ProfileService.getData(player), {
		Now = time,
		LastSwingAt = lastSwingAt[player],
		Origin = originOf(player),
		Shards = ShardLedger.list(ShardService.ledger()),
		Bonus = BonusService.session(player), -- 섬에 있으면 그 별만 잡는다
		BagBonus = PassService.bagBonus(player), -- 큰 가방 패스 (Sprint 12, 서버가 확인한 소유)
	})
	local applied = apply(player, Names.Swing, outcome, nil)
	if outcome.SwingAccepted and (applied or outcome.Data == nil) then
		lastSwingAt[player] = time
	end
end

local function onConvert(player: Player)
	local outcome = PlayerActions.convert(env, ProfileService.getData(player), originOf(player))
	apply(player, Names.Convert, outcome, nil)
end

local function onBuyUpgrade(player: Player, axis: unknown)
	local outcome = PlayerActions.buyUpgrade(env, ProfileService.getData(player), axis)
	apply(player, Names.BuyUpgrade, outcome, axis)
end

local function onUnlockZone(player: Player, zone: unknown)
	local outcome = PlayerActions.unlockZone(env, ProfileService.getData(player), zone)
	if apply(player, Names.UnlockZone, outcome, zone) and outcome.Code == Code.Ok then
		MapService.refreshPlayer(player) -- 장벽 통과를 바로 반영한다
	end
end

-- 빈도 제한을 통과한 요청만 처리하고, 처리 중 오류가 나도 그 요청만 버린다.
local function connect(remote: string, handler: (Player, unknown) -> ())
	Remotes.event(remote).OnServerEvent:Connect(function(player: Player, argument: unknown)
		if player.Parent == nil then
			return -- 퇴장 뒤 도착한 요청: 빈도 제한 상태를 다시 만들지 않는다
		end
		local allowed, firstExceed = RateLimit.allow(limiter, player, remote, now())
		if not allowed then
			if firstExceed then
				warn(`[ActionService] rate limit exceeded userId={player.UserId} remote={remote}`)
			end
			return
		end
		local ok, err = pcall(handler :: any, player, argument)
		if not ok then
			warn(`[ActionService] {remote} handler error userId={player.UserId}: {err}`)
		end
	end)
end

function ActionService.Init()
	limiter = RateLimit.new(LIMITS)
	for _, name in Names :: { [string]: string } do
		Remotes.event(name) -- 클라이언트가 찾을 수 있게 서버 시작 때 만든다
	end
end

function ActionService.Start()
	connect(Names.Swing, onSwing)
	connect(Names.Convert, onConvert)
	connect(Names.BuyUpgrade, onBuyUpgrade)
	connect(Names.UnlockZone, onUnlockZone)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastSwingAt[player] = nil
		lastReportAt[player] = nil
		lastRejectionLogAt[player] = nil
		RateLimit.forget(limiter, player)
	end)
end

return ActionService
