--!strict

-- 별빛 그물 (.claude/harness/plan.md Sprint 12 D-S12-5). 별빛 그물을 가진 플레이어의 랜턴 그물 등불을
-- 이 화면에서 무지갯빛으로 돌린다. 모든 클라이언트가 같은 일을 하므로 모두에게 보인다. 판정과는 관계없다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local InstanceNames = require(Shared:WaitForChild("Config"):WaitForChild("InstanceNames"))

local StarNetStyle = require(script.Parent.Parent.UI.StarNetStyle)

local STEP_SECONDS = 0.1

local StarNetController = {}

-- 캐릭터가 들고 있는(또는 가방에 있는) 그물의 등불
local function lanternOf(player: Player): BasePart?
	for _, container in
		{ player.Character, player:FindFirstChildOfClass("Backpack") } :: { Instance? }
	do
		local tool = container and container:FindFirstChild(InstanceNames.ToolName)
		local lantern = tool and tool:FindFirstChild(InstanceNames.Lantern.Name)
		if lantern and lantern:IsA("BasePart") then
			return lantern
		end
	end
	return nil
end

local function paint(now: number)
	for _, player in Players:GetPlayers() do
		if StarNetStyle.owns(player) then
			local lantern = lanternOf(player)
			if lantern then
				local color = StarNetStyle.rainbow(now, (player.UserId % 97) / 97)
				lantern.Color = color
				local light = lantern:FindFirstChildOfClass("PointLight")
				if light then
					light.Color = color
				end
			end
		end
	end
end

function StarNetController.Init() end

function StarNetController.Start()
	task.spawn(function()
		while true do
			paint(os.clock())
			task.wait(STEP_SECONDS)
		end
	end)
end

return StarNetController
