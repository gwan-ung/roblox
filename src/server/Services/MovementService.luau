--!strict

-- 이동 검사 (.claude/harness/plan.md Sprint 11 D-S11-4·5, spec L1·L2·L6~L8).
-- CheckInterval초마다 살아 있는 캐릭터를 MoveRules로 판정한다. 위반이면 마지막 정상 위치로 되돌리고(속도 0) 기록한다.
-- 킥·밴은 하지 않는다(L1). 판정·쉬기·되돌릴 위치는 순수 추적 상태(MoveRules.step)가 정한다.
-- 게임이 캐릭터를 옮긴 직후(보너스 섬 들어가기·돌아오기)에는 reset(player, 옮긴 위치)으로 그 위치를 정상으로 두고
-- GRACE_SECONDS 동안 쉰다. 서버가 옮긴 위치가 복제되기 전의 옛 위치를 위반으로 보지 않기 위해서다.
-- 캐릭터가 생길 때는 시작 지점(WorldLayout.Spawn)을 정상 위치로 두고 같은 방식으로 쉰다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Balance = require(ReplicatedStorage.Shared.Config.Balance)
local Economy = require(ReplicatedStorage.Shared.Util.Economy)
local MoveRules = require(ServerScriptService.Server.Services.MoveRules)
local ProfileService = require(ServerScriptService.Server.Services.ProfileService)
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)

local RULES = Balance.Movement
local GRACE_SECONDS = 1
local SPAWN_LIFT = 4 -- 시작 지점 판 위로 띄우는 높이 (studs)

local MovementService = {}

local order: { string } = {}
local tracks: { [Player]: MoveRules.Track } = {}
local log = MoveRules.newLog()

local function vector(v: Vector3): MoveRules.Vector
	return { X = v.X, Y = v.Y, Z = v.Z }
end

local function trackFor(player: Player): MoveRules.Track
	local track = tracks[player]
	if track == nil then
		local now = os.clock()
		track = MoveRules.newTrack(now)
		MoveRules.reset(track, now, GRACE_SECONDS, nil)
		tracks[player] = track
	end
	return track
end

-- 게임이 캐릭터를 옮겼다 (L7). at: 옮긴 위치(알면). 잠깐 쉬고, 그 뒤 첫 위치는 at과 비교한다.
function MovementService.reset(player: Player, at: Vector3?)
	MoveRules.reset(trackFor(player), os.clock(), GRACE_SECONDS, if at then vector(at) else nil)
end

local function aliveRoot(player: Player): (Model?, BasePart?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if
		character == nil
		or root == nil
		or not root:IsA("BasePart")
		or humanoid == nil
		or humanoid.Health <= 0
	then
		return nil, nil
	end
	return character, root
end

local function progressOf(player: Player): number
	local data = ProfileService.getData(player)
	if data == nil then
		return #order -- 데이터를 읽기 전에는 잠긴 구역 검사를 하지 않는다(해변 시작 위치에 있다)
	end
	return Economy.progress(Balance, data.UnlockedZones)
end

local function check(player: Player, now: number)
	local character, root = aliveRoot(player)
	local position = if root then vector(root.Position) else nil
	local kind, distance, back = MoveRules.step(
		trackFor(player),
		RULES,
		WorldLayout,
		order,
		progressOf(player),
		now,
		position,
		character ~= nil
	)
	if kind == nil or character == nil or root == nil then
		return
	end
	MoveRules.record(log, player, now, kind, distance)
	local spawn = WorldLayout.Spawn.Center
	local target = if back
		then Vector3.new(back.X, back.Y, back.Z)
		else Vector3.new(spawn.X, spawn.Y + SPAWN_LIFT, spawn.Z) -- 정상 위치를 아직 모른다: 시작 지점 위로
	character:PivotTo(CFrame.new(target) * root.CFrame.Rotation)
	root.AssemblyLinearVelocity = Vector3.zero
	if back == nil then
		MovementService.reset(player, target)
	end
end

local function report(now: number)
	for _, summary in MoveRules.flush(log, RULES, now) do
		local player = summary.Key :: Player
		warn(
			`[MovementService] userId={player.UserId} violations={summary.Count} speed={summary.Speed} locked={summary.Locked} maxDistance={math.floor(
				summary.MaxDistance
			)}`
		)
	end
end

function MovementService.Init()
	order = Economy.zoneOrder(Balance)
end

function MovementService.Start()
	-- 캐릭터는 서버가 정한 시작 지점(WorldLayout.Spawn)에서 생긴다: 그 위치를 정상으로 두고, 쉰 뒤 첫 위치도 그 위치와 비교한다 (2차 평가 #2)
	local spawn = WorldLayout.Spawn.Center
	local spawnAt = Vector3.new(spawn.X, spawn.Y + SPAWN_LIFT, spawn.Z)
	local function watch(player: Player)
		player.CharacterAdded:Connect(function()
			MovementService.reset(player, spawnAt)
		end)
		if player.Character then
			MovementService.reset(player, nil) -- 이미 있던 캐릭터는 어디 있는지 모른다
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		tracks[player] = nil
		MoveRules.forget(log, player)
	end)
	task.spawn(function()
		while true do
			task.wait(RULES.CheckInterval)
			local now = os.clock()
			for _, player in Players:GetPlayers() do
				-- 한 플레이어에서 오류가 나도 루프와 다른 플레이어는 계속 돈다
				local ok, err = pcall(function()
					check(player, now)
				end)
				if not ok then
					warn(`[MovementService] check failed userId={player.UserId}: {err}`)
				end
			end
			report(now)
		end
	end)
end

return MovementService
