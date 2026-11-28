--!strict

-- 입력 → Remote (Sprint 5 D-S5-1): 랜턴 그물 Activated → Swing, 관측소·장벽 ProximityPrompt → Convert / UnlockZone.
-- 클라이언트가 보내는 값은 프롬프트에 서버가 달아 둔 구역 이름뿐이다. 판정과 빈도 제한은 서버가 한다.
-- 클릭이 서버 빈도 제한(초당 10회)을 넘지 않도록 클라이언트에서도 간격을 둔다.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local InstanceNames = require(Shared:WaitForChild("Config"):WaitForChild("InstanceNames"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))

local SwingEffect = require(script.Parent.Parent.UI.SwingEffect)

local Names = Remotes.Names
local TOOL_NAME = InstanceNames.ToolName
local MIN_SWING_INTERVAL = 0.12 -- 서버 Swing 한도(초당 10회)보다 조금 느리게

local InputController = {}

local connectedTools: { [Tool]: boolean } = {}
local lastSwingAt = -math.huge

local function onActivated(tool: Tool)
	local now = os.clock()
	if now - lastSwingAt < MIN_SWING_INTERVAL then
		return
	end
	lastSwingAt = now
	SwingEffect.flash(tool, InstanceNames.Lantern) -- 조각이 없어도 휘둘렀다는 것이 보이게
	Remotes.event(Names.Swing):FireServer()
end

-- 같은 Tool 인스턴스는 백팩과 캐릭터 사이를 오가므로 한 번만 연결한다
local function watchTool(child: Instance)
	if not child:IsA("Tool") or child.Name ~= TOOL_NAME or connectedTools[child] then
		return
	end
	local tool = child :: Tool
	connectedTools[tool] = true
	tool.Activated:Connect(function()
		onActivated(tool)
	end)
	tool.Destroying:Connect(function()
		connectedTools[tool] = nil
	end)
end

local function watchContainer(container: Instance)
	for _, child in container:GetChildren() do
		watchTool(child)
	end
	container.ChildAdded:Connect(watchTool)
end

local function onPromptTriggered(prompt: ProximityPrompt, player: Player)
	if player ~= Players.LocalPlayer then
		return
	end
	local remote = prompt:GetAttribute("Remote")
	if remote == Names.Convert then
		Remotes.event(Names.Convert):FireServer()
	elseif remote == Names.UnlockZone then
		local zone = prompt:GetAttribute("Zone")
		if type(zone) == "string" then
			Remotes.event(Names.UnlockZone):FireServer(zone)
		end
	end
end

function InputController.Init() end

function InputController.Start()
	local player = Players.LocalPlayer
	local backpack = player:WaitForChild("Backpack")
	watchContainer(backpack)
	player.CharacterAdded:Connect(function(character: Model)
		watchContainer(character)
		local newBackpack = player:FindFirstChildOfClass("Backpack")
		if newBackpack and newBackpack ~= backpack then
			backpack = newBackpack
			watchContainer(newBackpack)
		end
	end)
	if player.Character then
		watchContainer(player.Character)
	end
	ProximityPromptService.PromptTriggered:Connect(onPromptTriggered)
end

return InputController
