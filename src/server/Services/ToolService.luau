--!strict

-- 랜턴 그물 Tool을 만들어 StarterPack에 둔다 (spec In Scope 3: 시작할 때 지급). 캐릭터가 생길 때마다 Roblox가 백팩에 넣는다.
-- Tool은 입력 장치일 뿐이다. 휘두르기는 클라이언트 InputController가 Activated에서 Swing Remote를 보내고, 판정은 서버가 한다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPack = game:GetService("StarterPack")

local InstanceNames = require(ReplicatedStorage.Shared.Config.InstanceNames)
local UiText = require(ReplicatedStorage.Shared.Config.UiText)

local TOOL_NAME = InstanceNames.ToolName
local LANTERN = InstanceNames.Lantern

local ToolService = {}

ToolService.TOOL_NAME = TOOL_NAME

local function buildTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = TOOL_NAME
	tool.ToolTip = UiText.ToolTip
	tool.CanBeDropped = false
	tool.RequiresHandle = true

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.4, 3, 0.4)
	handle.Color = Color3.fromRGB(70, 80, 120)
	handle.Material = Enum.Material.SmoothPlastic
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	-- 그물 끝의 등불: 조각과 같은 청백색 빛
	local lantern = Instance.new("Part")
	lantern.Name = LANTERN.Name
	lantern.Shape = Enum.PartType.Ball
	lantern.Size = Vector3.new(LANTERN.Size, LANTERN.Size, LANTERN.Size)
	lantern.Color = Color3.fromRGB(200, 235, 255)
	lantern.Material = Enum.Material.Neon
	lantern.CanCollide = false
	lantern.Massless = true
	lantern.CFrame = handle.CFrame * CFrame.new(0, 1.7, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = lantern
	weld.Parent = lantern
	local light = Instance.new("PointLight")
	light.Color = lantern.Color
	light.Range = LANTERN.Range
	light.Brightness = LANTERN.Brightness
	light.Parent = lantern
	lantern.Parent = tool

	tool.GripPos = Vector3.new(0, -1, 0)
	return tool
end

function ToolService.Init()
	if StarterPack:FindFirstChild(TOOL_NAME) == nil then
		buildTool().Parent = StarterPack
	end
end

-- 서버가 시작하기 전에 이미 캐릭터가 있던 플레이어에게도 하나씩 준다 (중복 지급하지 않는다)
function ToolService.Start()
	local template = StarterPack:FindFirstChild(TOOL_NAME)
	for _, player in Players:GetPlayers() do
		local backpack = player:FindFirstChildOfClass("Backpack")
		local character = player.Character
		local has = (backpack and backpack:FindFirstChild(TOOL_NAME))
			or (character and character:FindFirstChild(TOOL_NAME))
		if template and backpack and not has then
			template:Clone().Parent = backpack
		end
	end
end

return ToolService
