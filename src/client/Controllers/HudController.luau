--!strict

-- 서버 스냅샷(StateChanged)과 행동 결과(ActionResult)를 받아 HUD·상점·해금 프롬프트를 갱신한다 (Sprint 5).
-- 화면의 모든 값은 표시용이다. 상점 버튼은 BuyUpgrade Remote만 보내고, 결과는 서버가 정한다.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Balance = require(Shared:WaitForChild("Config"):WaitForChild("Balance"))
local Economy = require(Shared:WaitForChild("Util"):WaitForChild("Economy"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local UiText = require(Shared:WaitForChild("Config"):WaitForChild("UiText"))

local HudModel = require(script.Parent.Parent.UI.HudModel)
local HudView = require(script.Parent.Parent.UI.HudView)
local ShopView = require(script.Parent.Parent.UI.ShopView)

local Names = Remotes.Names
local WORLD_WAIT_SECONDS = 30

local HudController = {}

local env: HudModel.Env = { Balance = Balance, Economy = Economy, Text = UiText }
local hud: HudView.View
local shop: ShopView.View
local model: HudModel.Model = HudModel.build(env, nil)

-- 장벽 해금 프롬프트 하나에 현재 상태를 적용한다: 해금했으면 숨기고, 아니면 가격과 부족한 양을 보여준다.
local function applyPrompt(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") or prompt:GetAttribute("Remote") ~= Names.UnlockZone then
		return
	end
	local zone = prompt:GetAttribute("Zone")
	local locked = model.Unlock.Visible and model.Unlock.Zone == zone
	prompt.Enabled = locked
	if locked then
		prompt.ObjectText = model.Unlock.PromptText
	end
end

local function updatePrompts()
	local world = Workspace:FindFirstChild("World")
	if world == nil then
		return
	end
	for _, descendant in world:GetDescendants() do
		applyPrompt(descendant)
	end
end

local function render(snapshot: unknown)
	model = HudModel.build(env, snapshot)
	HudView.update(hud, model)
	ShopView.update(shop, model.Shop)
	updatePrompts()
end

local function onActionResult(remote: unknown, code: unknown, gained: unknown)
	local notice = HudModel.notice(remote, code, gained)
	if notice == nil then
		return
	end
	if notice.Kind == "gain" then
		HudView.popGain(hud, notice.Text)
	else
		HudView.notify(hud, notice)
	end
end

function HudController.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	hud = HudView.new(playerGui)
	shop = ShopView.new(hud.Gui, function(axis: string)
		Remotes.event(Names.BuyUpgrade):FireServer(axis)
	end)
	HudView.update(hud, model)
	ShopView.update(shop, model.Shop)
end

function HudController.Start()
	hud.ShopButton.Activated:Connect(function()
		ShopView.toggle(shop)
	end)
	Remotes.event(Names.StateChanged).OnClientEvent:Connect(render)
	Remotes.event(Names.ActionResult).OnClientEvent:Connect(onActionResult)
	-- StreamingEnabled에서는 장벽이 나중에 들어오거나 나갔다 다시 들어온다. 들어올 때마다, 그리고 화면에 뜰 때 다시 적용한다.
	task.spawn(function()
		local world = Workspace:WaitForChild("World", WORLD_WAIT_SECONDS)
		if world then
			world.DescendantAdded:Connect(applyPrompt)
			updatePrompts()
		end
	end)
	ProximityPromptService.PromptShown:Connect(applyPrompt)
	-- 연결을 마친 뒤 현재 상태를 요청한다 (로드 직후 알림을 놓쳤을 수 있다)
	Remotes.event(Names.RequestSync):FireServer()
end

return HudController
