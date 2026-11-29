--!strict

-- 숨은 보너스 구역 세션 (.claude/harness/plan.md Sprint 9 D-S9-3~6).
-- 포털 프롬프트의 서버 Triggered로 들어온다(클라이언트 Remote 없음). 서버가 캐릭터가 포털 근처인지 다시 확인하고,
-- BonusRules로 사용 가능 여부를 정한 뒤 첫 발견 보상과 마지막 사용 시각을 저장한다. 저장이 성공해야 섬으로 옮긴다.
-- 세션 동안 그 플레이어만의 보너스 별 목록을 BonusState로 그 플레이어에게만 보낸다. 휘두르기는 ActionService가
-- session()으로 별을 받아 판정하고, 저장 뒤 claim()으로 지운다. 시간 종료는 조각 틱(ShardService.onTick)에서 본다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local BonusNames = require(ReplicatedStorage.Shared.Config.BonusNames)
local BonusRules = require(ServerScriptService.Server.Services.BonusRules)
local Economy = require(ReplicatedStorage.Shared.Util.Economy)
local InstanceNames = require(ReplicatedStorage.Shared.Config.InstanceNames)
local MovementService = require(ServerScriptService.Server.Services.MovementService)
local ProfileService = require(ServerScriptService.Server.Services.ProfileService)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local ShardService = require(ServerScriptService.Server.Services.ShardService)
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)

type Session = {
	Zone: string,
	EndsAt: number, -- os.clock
	Shards: { BonusRules.BonusShard },
	ReturnTo: Vector3, -- 끝나면 돌아갈 곳 (들어온 포털 앞)
	Earned: number,
	Died: RBXScriptConnection?,
	Character: Model, -- 들어갈 때의 캐릭터. 바뀌면 세션을 끝낸다 (평가 #4)
}

local RETURN_OFFSET = Vector3.new(0, 2, 4) -- 포털 앞 (모든 포털이 바닥 안쪽 4 studs 이상 여유가 있다)

local BonusService = {}

local sessions: { [Player]: Session } = {}
local lastTriggerAt: { [Player]: number } = {}
local nextSessionId = 0
local random = Random.new()

local function sendState(player: Player, phase: string, session: Session, extra: number?)
	if player.Parent == nil then
		return
	end
	local shards = {}
	for _, shard in session.Shards do
		table.insert(shards, { Id = shard.Id, Position = shard.Position })
	end
	local endsAt = Workspace:GetServerTimeNow() + math.max(session.EndsAt - os.clock(), 0)
	Remotes.event(Remotes.Names.BonusState)
		:FireClient(player, phase, endsAt, shards, session.Earned, session.Zone, extra)
end

local function report(player: Player, code: string, value: number?)
	if player.Parent ~= nil then
		Remotes.event(Remotes.Names.ActionResult):FireClient(player, BonusNames.Action, code, value)
	end
end

-- 세션을 끝낸다. why: Time | All | Return | Died | Replaced(캐릭터 교체) | Left.
-- Time·All·Return일 때만, 살아 있으면 들어온 포털 앞으로 돌려보낸다.
local function finish(player: Player, why: string)
	local session = sessions[player]
	if session == nil then
		return
	end
	sessions[player] = nil
	if session.Died then
		session.Died:Disconnect()
	end
	session.Shards = {}
	if why == "Time" or why == "All" or why == "Return" then
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if character and humanoid and humanoid.Health > 0 then
			character:PivotTo(CFrame.new(session.ReturnTo))
			MovementService.reset(player, session.ReturnTo) -- 게임이 옮겼다: 이동 검사 예외 (Sprint 11 L7)
		end
	end
	sendState(player, BonusNames.Phase.Ended, session)
end

local function rootPosition(player: Player): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root == nil or not root:IsA("BasePart") or humanoid == nil or humanoid.Health <= 0 then
		return nil
	end
	return root.Position
end

local function enter(player: Player, zone: string, portal: BasePart)
	local position = rootPosition(player)
	if position == nil or (position - portal.Position).Magnitude > BonusNames.ServerReach then
		return -- 포털 근처가 아니다 (K1)
	end
	local data = ProfileService.getData(player)
	if data == nil then
		return
	end
	local now = os.time()
	local check = BonusRules.check(Balance, Economy, data, zone, now, sessions[player] ~= nil)
	if not check.Ok then
		report(player, check.Reason :: string, check.Remaining)
		return
	end
	local nextData, reward = BonusRules.enter(Balance, data, zone, now, check.FirstFind)
	local saved, reason = ProfileService.setData(player, nextData)
	if not saved then
		warn(`[BonusService] enter save rejected userId={player.UserId}: {reason}`)
		report(player, BonusNames.Reason.SaveRejected) -- 평가 #3: 화면에도 알린다
		return -- 저장이 안 되면 세션도 이동도 없다 (K2)
	end
	nextSessionId += 1
	local session: Session = {
		Zone = zone,
		EndsAt = os.clock() + Balance.Bonus.Duration,
		Shards = BonusRules.layout(
			Balance,
			WorldLayout.BonusIsland.SpawnArea,
			zone,
			Balance.Bonus.Count,
			`bonus-{nextSessionId}`,
			function(): number
				return random:NextNumber()
			end
		),
		ReturnTo = portal.Position + RETURN_OFFSET,
		Earned = 0,
		Died = nil,
		Character = player.Character :: Model,
	}
	sessions[player] = session
	local humanoid = (player.Character :: Model):FindFirstChildOfClass("Humanoid")
	if humanoid then
		session.Died = humanoid.Died:Connect(function()
			finish(player, "Died")
		end)
	end
	local arrival = WorldLayout.BonusIsland.Arrival;
	(player.Character :: Model):PivotTo(CFrame.new(arrival.X, arrival.Y, arrival.Z))
	MovementService.reset(player, Vector3.new(arrival.X, arrival.Y, arrival.Z)) -- 게임이 옮겼다 (Sprint 11 L7)
	sendState(player, BonusNames.Phase.Active, session, reward)
end

-- 섬에 있으면 휘두르기 판정에 넘길 값. 없으면 nil (ActionService가 부른다)
function BonusService.session(player: Player): { Zone: string, Reward: number, Shards: { any } }?
	local session = sessions[player]
	if session == nil then
		return nil
	end
	return {
		Zone = session.Zone,
		Reward = BonusRules.starReward(Balance, session.Zone),
		Shards = table.clone(session.Shards),
	}
end

-- 저장이 성공한 휘두르기의 보너스 별을 지운다. 다 잡으면 세션을 끝낸다.
function BonusService.claim(player: Player, ids: { string }, earned: number)
	local session = sessions[player]
	if session == nil then
		return
	end
	local taken = {}
	for _, id in ids do
		taken[id] = true
	end
	local kept = {}
	for _, shard in session.Shards do
		if not taken[shard.Id] then
			table.insert(kept, shard)
		end
	end
	session.Shards = kept
	session.Earned += earned
	if #kept == 0 then
		finish(player, "All")
	else
		sendState(player, BonusNames.Phase.Active, session)
	end
end

local function onPortal(prompt: ProximityPrompt, player: Player)
	-- 연타·스크립트 발동은 간격을 둔다 (평가 #8). 보상에는 영향이 없지만 판정과 알림 전송을 줄인다.
	-- 의도: 간격은 플레이어 단위로 모든 포털에 공유되고, 거리 확인에서 거부된 발동도 간격을 쓴다(영향은 최대 0.5초).
	local now = os.clock()
	local last = lastTriggerAt[player]
	if last ~= nil and now - last < BonusNames.TriggerSpacing then
		return
	end
	lastTriggerAt[player] = now
	local target = prompt:GetAttribute("Portal")
	if target == BonusNames.ReturnPortal then
		finish(player, "Return")
	elseif type(target) == "string" and prompt.Parent and prompt.Parent:IsA("BasePart") then
		enter(player, target, prompt.Parent)
	end
end

local function update()
	local now = os.clock()
	for player, session in sessions do
		if player.Character ~= session.Character then
			finish(player, "Replaced") -- 캐릭터가 바뀌었다 (다시 생성 등): 옮기지 않고 끝낸다
		elseif now >= session.EndsAt then
			finish(player, "Time")
		end
	end
end

function BonusService.Init() end

function BonusService.Start()
	local world = Workspace:FindFirstChild(InstanceNames.WorldFolder)
	if world then
		for _, descendant in world:GetDescendants() do
			if descendant:IsA("ProximityPrompt") and descendant:GetAttribute("Portal") ~= nil then
				descendant.Triggered:Connect(function(player: Player)
					local ok, err = pcall(function()
						onPortal(descendant, player)
					end)
					if not ok then
						warn(`[BonusService] portal error userId={player.UserId}: {err}`)
					end
				end)
			end
		end
	else
		warn("[BonusService] World folder missing; portals are not connected")
	end
	ShardService.onTick(update)
	Players.PlayerRemoving:Connect(function(player: Player)
		finish(player, "Left")
		lastTriggerAt[player] = nil
	end)
end

return BonusService
