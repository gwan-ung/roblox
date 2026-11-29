--!strict

-- 숨은 포털의 반짝이 (.claude/harness/plan.md Sprint 9, spec B7). 캐릭터가 포털에서 RevealDistance 안에 있을 때만
-- 이 플레이어 화면에서 반짝이를 켠다. 서버는 꺼 둔 채 만든다(멀리서는 단서가 보이지 않는다). 판정과는 관계없다.
-- StreamingEnabled에서는 포털이 나중에 들어오거나 나갔다 다시 들어오므로 DescendantAdded·Removing으로 목록을 맞춘다 (평가 #1).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BonusNames = require(Shared:WaitForChild("Config"):WaitForChild("BonusNames"))
local InstanceNames = require(Shared:WaitForChild("Config"):WaitForChild("InstanceNames"))

local CHECK_SECONDS = 0.25
local WORLD_WAIT_SECONDS = 30

local PortalController = {}

local sparkles: { [ParticleEmitter]: boolean } = {}

local function isSparkles(instance: Instance): boolean
	return instance:IsA("ParticleEmitter") and instance.Name == InstanceNames.PortalSparkles
end

local function update()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	for emitter in sparkles do
		local portal = emitter.Parent
		if portal == nil then
			sparkles[emitter] = nil -- 스트리밍으로 빠졌다
			continue
		end
		local near = root ~= nil
			and root:IsA("BasePart")
			and portal:IsA("BasePart")
			and (root.Position - portal.Position).Magnitude <= BonusNames.RevealDistance
		if emitter.Enabled ~= near then
			emitter.Enabled = near
		end
	end
end

function PortalController.Init() end

function PortalController.Start()
	task.spawn(function()
		local world = Workspace:WaitForChild(InstanceNames.WorldFolder, WORLD_WAIT_SECONDS)
		if world == nil then
			return
		end
		world.DescendantAdded:Connect(function(descendant: Instance)
			if isSparkles(descendant) then
				sparkles[descendant :: ParticleEmitter] = true
			end
		end)
		world.DescendantRemoving:Connect(function(descendant: Instance)
			if isSparkles(descendant) then
				sparkles[descendant :: ParticleEmitter] = nil
			end
		end)
		for _, descendant in world:GetDescendants() do
			if isSparkles(descendant) then
				sparkles[descendant :: ParticleEmitter] = true
			end
		end
		while true do
			update()
			task.wait(CHECK_SECONDS)
		end
	end)
end

return PortalController
