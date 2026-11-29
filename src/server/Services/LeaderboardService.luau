--!strict

-- 누적 별가루 순위 (.claude/harness/plan.md Sprint 12 D-S12-6·7, spec R1·R5).
--   플레이어 목록: leaderstats의 "Stardust Earned"를 데이터가 바뀔 때마다 맞춘다.
--   전체 순위: 바뀐 플레이어의 누적을 INTERVAL초마다 한 번, 그리고 퇴장 때 한 번 OrderedDataStore에 쓴다.
--              INTERVAL초마다 상위 Earnings.MAX_ROWS명을 읽어 시작 지점 옆 게시판(World.LeaderboardBoard)에 보인다.
--   서버 종료: 바뀐 플레이어의 누적을 동시에 쓰고 최대 CLOSE_WAIT_SECONDS초 기다린다(프로필 저장과 30초 종료 한도를 나눠 쓴다, Sprint 14 D-S14-2).
-- DataStore 접근은 server/Data/LeaderboardStore만 한다. 실패는 경고하고 다음 차례에 다시 한다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local UserService = game:GetService("UserService")
local Workspace = game:GetService("Workspace")

local Earnings = require(ReplicatedStorage.Shared.Util.Earnings)
local InstanceNames = require(ReplicatedStorage.Shared.Config.InstanceNames)
local LeaderboardStore = require(ServerScriptService.Server.Data.LeaderboardStore)
local MapPlan = require(ServerScriptService.Server.Services.MapPlan)
local ProfileService = require(ServerScriptService.Server.Services.ProfileService)
local UiText = require(ReplicatedStorage.Shared.Config.UiText)

local INTERVAL = 120
local STAT_NAME = "Stardust Earned"
local TITLE = "Top Stardust Collectors"
local ROWS_PER_COLUMN = 25 -- 50명을 두 단으로 (평가 #1: 한 단 50행은 너무 작다)
local CLOSE_WAIT_SECONDS = 10

local LeaderboardService = {}

local latest: { [Player]: number } = {} -- 마지막으로 본 누적 값
local written: { [Player]: number } = {} -- 마지막으로 전체 순위에 쓴 값
local writing: { [Player]: number } = {} -- 지금 쓰는 중인 값(퇴장·종료 쓰기가 같은 값을 두 번 쓰지 않게, Sprint 14 평가 #2)
local names: { [number]: string } = {} -- UserId → 표시 이름
local rowsFrame: Frame? = nil

local function statFor(player: Player): IntValue
	local folder = player:FindFirstChild("leaderstats")
	if folder == nil then
		local created = Instance.new("Folder")
		created.Name = "leaderstats"
		created.Parent = player
		folder = created
	end
	local stat = (folder :: Instance):FindFirstChild(STAT_NAME)
	if stat == nil or not stat:IsA("IntValue") then
		local created = Instance.new("IntValue")
		created.Name = STAT_NAME
		created.Parent = folder
		return created
	end
	return stat
end

local function onChanged(player: Player, data: any)
	if player.Parent == nil or type(data.TotalStardust) ~= "number" then
		return
	end
	latest[player] = data.TotalStardust
	names[player.UserId] = player.DisplayName
	statFor(player).Value = data.TotalStardust
end

-- 한 플레이어의 누적을 순위에 쓴다. 쓰는 중인 값이 있으면 끝나길 기다린 뒤(최대 CLOSE_WAIT_SECONDS초) 아직 필요할 때만 쓴다:
-- 퇴장·종료·주기 쓰기가 같은 값을 두 번 쓰지 않고, 앞선 쓰기가 실패했으면 다시 쓴다 (Sprint 14 2차 평가 #1·#2).
-- 결과: "wrote" | "failed" | "skipped" | "busy"(기다려도 앞선 쓰기가 끝나지 않음)
local function write(player: Player): string
	local deadline = os.clock() + CLOSE_WAIT_SECONDS
	while writing[player] ~= nil and os.clock() < deadline do
		task.wait(0.1)
	end
	if writing[player] ~= nil then
		return "busy"
	end
	local value = latest[player]
	if value == nil or written[player] == value then
		return "skipped" -- 바뀌지 않았으면 쓰지 않는다 (DataStore 예산)
	end
	writing[player] = value
	local ok, err = LeaderboardStore.set(player.UserId, value)
	writing[player] = nil
	if not ok then
		warn(`[LeaderboardService] write failed userId={player.UserId}: {err}`)
		return "failed"
	end
	if latest[player] ~= nil then -- 퇴장 뒤 정리된 플레이어는 다시 기록하지 않는다 (2차 평가 #3)
		written[player] = value
	end
	return "wrote"
end
-- 순위표에 있지만 이 서버에 없는 사람의 표시 이름을 한 번에 가져온다. 실패하면 Earnings가 "Player"로 보인다.
local function fetchNames(entries: { any })
	local missing = {}
	for _, entry in entries do
		if type(entry.Key) == "number" and names[entry.Key] == nil then
			table.insert(missing, entry.Key)
		end
	end
	if #missing == 0 then
		return
	end
	local ok, infos = pcall(function()
		return UserService:GetUserInfosByUserIdsAsync(missing)
	end)
	if not ok then
		warn(`[LeaderboardService] name lookup failed: {infos}`)
		return
	end
	for _, info in infos do
		names[info.Id] = info.DisplayName
	end
end

local function makeBoard(board: BasePart)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "LeaderboardGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.fromScale(1, 0.1)
	title.Font = Enum.Font.GothamBold
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(255, 230, 160)
	title.Text = TITLE
	title.Parent = gui
	local frame = Instance.new("Frame")
	frame.Name = "Rows"
	frame.BackgroundTransparency = 1
	frame.Position = UDim2.fromScale(0.03, 0.11)
	frame.Size = UDim2.fromScale(0.94, 0.87)
	frame.Parent = gui
	gui.Parent = board
	rowsFrame = frame
end

local function render(rows: { Earnings.Row })
	local frame = rowsFrame
	if frame == nil then
		return
	end
	frame:ClearAllChildren()
	for index, row in rows do
		local column = (index - 1) // ROWS_PER_COLUMN
		local line = (index - 1) % ROWS_PER_COLUMN
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromScale(column * 0.5, line / ROWS_PER_COLUMN)
		label.Size = UDim2.fromScale(0.48, 1 / ROWS_PER_COLUMN)
		label.Font = Enum.Font.Gotham
		label.TextScaled = true
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextColor3 = if row.Rank <= 3
			then Color3.fromRGB(255, 220, 120)
			else Color3.fromRGB(225, 230, 255)
		label.Text = `#{row.Rank}  {row.Name}  {UiText.formatNumber(row.Value)}`
		label.Parent = frame
	end
end

local function refresh()
	local ok, entries = LeaderboardStore.top(Earnings.MAX_ROWS)
	if not ok then
		warn(`[LeaderboardService] read failed: {entries}`)
		return
	end
	fetchNames(entries)
	render(Earnings.rankRows(entries, names))
end

-- 서버 종료 (Sprint 14 spec C2): 마지막으로 쓴 값과 다른 플레이어만 동시에 쓰고, 다 끝나거나 10초가 지나면 돌아간다.
-- 쓰는 중인 플레이어도 대상에 넣어 그 쓰기가 끝나길 기다린다(write가 기다리고, 끝났으면 건너뛴다).
local function onClose()
	local values, done, byId = {}, {}, {}
	for player, value in latest do
		values[player.UserId] = value
		done[player.UserId] = if writing[player] ~= nil then nil else written[player]
		byId[player.UserId] = player
	end
	local targets = Earnings.pendingWrites(values, done)
	local pending, wrote, failed = #targets, 0, 0
	for _, userId in targets do
		task.spawn(function()
			local result = write(byId[userId])
			if result == "wrote" then
				wrote += 1
			elseif result == "failed" or result == "busy" then
				failed += 1
			end
			pending -= 1
		end)
	end
	local deadline = os.clock() + CLOSE_WAIT_SECONDS
	while pending > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
	-- 10초 안에 끝나지 않은 수도 남긴다 (평가 #3: 실패를 숨기지 않는다)
	print(`[LeaderboardService] close: wrote {wrote}, failed {failed}, pending {pending}`)
end
function LeaderboardService.Init() end

function LeaderboardService.Start()
	ProfileService.onChanged(onChanged)
	local function onPlayerAdded(player: Player)
		statFor(player)
		names[player.UserId] = player.DisplayName
		local data = ProfileService.getData(player)
		if data then
			onChanged(player, data)
		end
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		write(player) -- 퇴장 때 한 번 (바뀌었을 때만)
		latest[player] = nil
		written[player] = nil
		writing[player] = nil
	end)
	game:BindToClose(onClose)
	task.spawn(function()
		local world = Workspace:WaitForChild(InstanceNames.WorldFolder, 30)
		local board = world and world:FindFirstChild(MapPlan.LEADERBOARD)
		if board and board:IsA("BasePart") then
			makeBoard(board)
		else
			warn("[LeaderboardService] leaderboard board is missing")
		end
		while true do
			for _, player in Players:GetPlayers() do
				write(player)
			end
			refresh()
			task.wait(INTERVAL)
		end
	end)
end

return LeaderboardService
