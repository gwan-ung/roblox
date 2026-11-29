--!strict

-- 서버 스냅샷(StateChanged)과 행동 결과(ActionResult)를 받아 HUD·상점·해금 프롬프트를 갱신한다 (Sprint 5).
-- 유성우 상태(ShowerState, Sprint 7)를 받아 타이머를 스스로 세고, 상태가 바뀔 때 알린다. 일정은 서버가 정한다.
-- 화면의 모든 값은 표시용이다. 상점 버튼은 BuyUpgrade Remote만 보내고, 결과는 서버가 정한다.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Balance = require(Shared:WaitForChild("Config"):WaitForChild("Balance"))
local BonusNames = require(Shared:WaitForChild("Config"):WaitForChild("BonusNames"))
local Earnings = require(Shared:WaitForChild("Util"):WaitForChild("Earnings"))
local Economy = require(Shared:WaitForChild("Util"):WaitForChild("Economy"))
local InstanceNames = require(Shared:WaitForChild("Config"):WaitForChild("InstanceNames"))
local Passes = require(Shared:WaitForChild("Config"):WaitForChild("Passes"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local ShowerNames = require(Shared:WaitForChild("Config"):WaitForChild("ShowerNames"))
local UiText = require(Shared:WaitForChild("Config"):WaitForChild("UiText"))

local BonusModel = require(script.Parent.Parent.UI.BonusModel)
local HudLayout = require(script.Parent.Parent.UI.HudLayout)
local HudModel = require(script.Parent.Parent.UI.HudModel)
local HudView = require(script.Parent.Parent.UI.HudView)
local PassShopView = require(script.Parent.Parent.UI.PassShopView)
local ShopView = require(script.Parent.Parent.UI.ShopView)
local ShowerModel = require(script.Parent.Parent.UI.ShowerModel)

local Names = Remotes.Names
local WORLD_WAIT_SECONDS = 30
local TIMER_REFRESH_SECONDS = 0.25
local POINTER_INPUTS: { [Enum.UserInputType]: boolean } = {
	[Enum.UserInputType.Touch] = true,
	[Enum.UserInputType.MouseButton1] = true,
	[Enum.UserInputType.MouseButton2] = true,
	[Enum.UserInputType.MouseButton3] = true,
	[Enum.UserInputType.MouseMovement] = true,
	[Enum.UserInputType.MouseWheel] = true,
	[Enum.UserInputType.Keyboard] = true,
	[Enum.UserInputType.Gamepad1] = true,
	[Enum.UserInputType.Gamepad2] = true,
	[Enum.UserInputType.Gamepad3] = true,
	[Enum.UserInputType.Gamepad4] = true,
	[Enum.UserInputType.Gamepad5] = true,
	[Enum.UserInputType.Gamepad6] = true,
	[Enum.UserInputType.Gamepad7] = true,
	[Enum.UserInputType.Gamepad8] = true,
}

local HudController = {}

local env: HudModel.Env = { Balance = Balance, Economy = Economy, Text = UiText }
local hud: HudView.View
local shop: ShopView.View
local model: HudModel.Model = HudModel.build(env, nil)
local showerPhase: string? = nil -- 아직 받지 못했으면 nil
local showerEndsAt = 0 -- Workspace:GetServerTimeNow() 기준
local bonusEndsAt: number? = nil -- 보너스 섬에 있는 동안만 값이 있다 (Sprint 9)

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
	local world = Workspace:FindFirstChild(InstanceNames.WorldFolder)
	if world == nil then
		return
	end
	for _, descendant in world:GetDescendants() do
		applyPrompt(descendant)
	end
end

-- 상점 Passes 구역 (Sprint 12 D-S12-8): 등록된 패스만 보인다. 구매 창은 Roblox가 열고, 소유는 서버가 단 속성으로 표시한다.
local function setupPasses()
	local player = Players.LocalPlayer
	local entries: { PassShopView.Entry } = {}
	for _, key in Passes.Order do
		local pass = (Passes :: any)[key]
		if Earnings.enabled(pass) then
			table.insert(entries, { Key = key, Name = pass.Name, Description = pass.Description })
		end
	end
	local view = PassShopView.attach(shop.Panel, entries, function(key: string)
		MarketplaceService:PromptGamePassPurchase(player, (Passes :: any)[key].Id)
	end)
	local prices: { [string]: number } = {}
	local function refresh()
		local states = {}
		for _, entry in entries do
			local owns = player:GetAttribute((Passes.Attribute :: any)[entry.Key]) == true
			states[entry.Key] = { Owned = owns, Price = prices[entry.Key] }
		end
		PassShopView.update(view, states)
	end
	for _, entry in entries do
		player:GetAttributeChangedSignal((Passes.Attribute :: any)[entry.Key]):Connect(refresh)
		task.spawn(function() -- 가격은 Roblox 상품 정보에서. 실패하면 Buy만 보인다
			local ok, info = pcall(function()
				return MarketplaceService:GetProductInfo(
					(Passes :: any)[entry.Key].Id,
					Enum.InfoType.GamePass
				)
			end)
			if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then
				prices[entry.Key] = info.PriceInRobux
				refresh()
			end
		end)
	end
	refresh()
end

-- 패스(Sprint 12): 서버가 단 플레이어 속성으로 큰 가방 칸과 안내 여부를 정한다(판정은 서버, 여기는 표시만)
local lastSnapshot: unknown = nil
local function passExtras(): { BagBonus: number, BagHint: boolean }
	local owns = Players.LocalPlayer:GetAttribute(Passes.Attribute.BigBag) == true
	return {
		BagBonus = Earnings.bagBonus(Passes, owns),
		BagHint = Earnings.enabled(Passes.BigBag) and not owns,
	}
end

local function render(snapshot: unknown)
	lastSnapshot = snapshot
	model = HudModel.build(env, snapshot, passExtras())
	HudView.update(hud, model)
	ShopView.update(shop, model.Shop)
	updatePrompts()
end

local function onActionResult(remote: unknown, code: unknown, gained: unknown)
	if remote == BonusNames.Action then
		local portal = BonusModel.portalNotice(code, gained) -- 포털을 쓸 수 없을 때 (Sprint 9)
		if portal then
			HudView.notify(hud, portal)
		end
		return
	end
	local notice = HudModel.notice(env, remote, code, gained)
	if notice == nil then
		return
	end
	if notice.Kind == "gain" then
		HudView.popGain(hud, notice.Text)
	else
		HudView.notify(hud, notice)
	end
end

local function renderTimer()
	if bonusEndsAt then -- 보너스 섬에 있는 동안은 섬 타이머를 먼저 보인다
		HudView.setTimer(
			hud,
			BonusModel.timerText(bonusEndsAt - Workspace:GetServerTimeNow()),
			true
		)
		return
	elseif showerPhase == nil then
		return
	end
	local remaining = showerEndsAt - Workspace:GetServerTimeNow()
	HudView.setTimer(
		hud,
		ShowerModel.timerText(Balance.Shower, showerPhase, remaining),
		showerPhase == ShowerNames.Phase.Shower
	)
end

local function onShowerState(phase: unknown, endsAt: unknown)
	local notice = ShowerModel.notice(Balance.Shower, showerPhase, phase)
	showerPhase = ShowerModel.phase(phase)
	local valid = type(endsAt) == "number" and endsAt == endsAt and math.abs(endsAt) ~= math.huge
	showerEndsAt = if valid then endsAt :: number else Workspace:GetServerTimeNow()
	if notice then
		HudView.notify(hud, notice)
	end
	renderTimer()
end

local function onBonusState(
	phase: unknown,
	endsAt: unknown,
	_shards: unknown,
	earned: unknown,
	_zone: unknown,
	reward: unknown
)
	if phase == BonusNames.Phase.Active then
		local valid = type(endsAt) == "number"
			and endsAt == endsAt
			and math.abs(endsAt) ~= math.huge
		bonusEndsAt = if valid then endsAt :: number else Workspace:GetServerTimeNow()
		local found = BonusModel.enterNotice(reward, UiText.formatNumber, UiText.Stardust)
		if found then
			HudView.notify(hud, found)
		end
	else
		bonusEndsAt = nil
		HudView.notify(hud, BonusModel.endNotice(earned, UiText.formatNumber, UiText.Stardust))
	end
	renderTimer()
end

function HudController.Init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	hud = HudView.new(playerGui)
	-- 좁은 화면에서 타이머·알림이 Stats 패널과 겹치지 않게 화면 폭에 맞춰 놓는다 (Sprint 11 D-S11-10)
	local view = hud
	local function relayout()
		HudView.applyLayout(view, HudLayout.place(view.Gui.AbsoluteSize.X))
	end
	relayout()
	view.Gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout)
	shop = ShopView.new(hud.Gui, function(axis: string)
		Remotes.event(Names.BuyUpgrade):FireServer(axis)
	end)
	HudView.update(hud, model)
	ShopView.update(shop, model.Shop)
	Players.LocalPlayer:GetAttributeChangedSignal(Passes.Attribute.BigBag):Connect(function()
		render(lastSnapshot) -- 큰 가방을 사면 바로 상한이 바뀐다
	end)
	setupPasses()
	-- 상점 패널이 화면 높이보다 크면(휴대폰 가로 + 패스) 패널을 화면 높이로 자르고 줄을 스크롤한다.
	-- 버튼은 줄이지 않는다(터치 44px, Sprint 12 평가 #A)
	local fullHeight = shop.Panel.Size.Y.Offset
	ShopView.enableScroll(shop)
	local function fitShop()
		local height = HudLayout.panelHeight(hud.Gui.AbsoluteSize.Y, fullHeight)
		shop.Panel.Size = UDim2.fromOffset(shop.Panel.Size.X.Offset, height)
	end
	fitShop()
	hud.Gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitShop)
end

-- 첫 접속 안내(Sprint 13 D-S13-7)가 화면·Shop 버튼·상점 창을 경로가 아니라 참조로 받는다. Init 뒤에 부른다
function HudController.views(): { Gui: ScreenGui, ShopButton: TextButton, ShopPanel: Frame }
	return { Gui = hud.Gui, ShopButton = hud.ShopButton, ShopPanel = shop.Panel }
end

function HudController.Start()
	-- 마지막 입력이 터치면 Shop을 점프 버튼 위로 올리고, 입력 종류가 바뀔 때마다 다시 정한다 (D-S6-4)
	-- 포인터·키 입력만 본다: 가속도계·텍스트 입력 같은 이벤트로 버튼이 오가지 않게 한다 (Sprint 6 #6)
	local function placeShop(inputType: Enum.UserInputType)
		if POINTER_INPUTS[inputType] then
			HudView.placeShop(hud, inputType == Enum.UserInputType.Touch)
		end
	end
	local initial = UserInputService:GetLastInputType()
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		initial = Enum.UserInputType.Touch
	end
	placeShop(initial)
	UserInputService.LastInputTypeChanged:Connect(placeShop)
	hud.ShopButton.Activated:Connect(function()
		ShopView.toggle(shop)
	end)
	Remotes.event(Names.StateChanged).OnClientEvent:Connect(render)
	Remotes.event(Names.ActionResult).OnClientEvent:Connect(onActionResult)
	Remotes.event(Names.ShowerState).OnClientEvent:Connect(onShowerState)
	Remotes.event(Names.BonusState).OnClientEvent:Connect(onBonusState)
	task.spawn(function()
		while true do
			renderTimer()
			task.wait(TIMER_REFRESH_SECONDS)
		end
	end)
	-- StreamingEnabled에서는 장벽이 나중에 들어오거나 나갔다 다시 들어온다. 들어올 때마다, 그리고 화면에 뜰 때 다시 적용한다.
	task.spawn(function()
		local world = Workspace:WaitForChild(InstanceNames.WorldFolder, WORLD_WAIT_SECONDS)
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
