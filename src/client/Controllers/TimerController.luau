--!strict

-- 유성우·보너스 섬 타이머와 그 알림 (.claude/harness/plan.md Sprint 14 D-S14-1, HudController에서 옮김).
-- 유성우 상태(ShowerState, Sprint 7)를 받아 타이머를 스스로 세고, 상태가 바뀔 때 알린다. 일정은 서버가 정한다.
-- 보너스 섬(BonusState, Sprint 9)에 있는 동안은 섬 타이머를 먼저 보이고, 포털을 쓸 수 없을 때(ActionResult) 알린다.
-- HUD는 HudController.views()의 참조로 받는다.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Balance = require(Shared:WaitForChild("Config"):WaitForChild("Balance"))
local BonusNames = require(Shared:WaitForChild("Config"):WaitForChild("BonusNames"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local ShowerNames = require(Shared:WaitForChild("Config"):WaitForChild("ShowerNames"))
local UiText = require(Shared:WaitForChild("Config"):WaitForChild("UiText"))

local BonusModel = require(script.Parent.Parent.UI.BonusModel)
local HudController = require(script.Parent.HudController)
local HudView = require(script.Parent.Parent.UI.HudView)
local ShowerModel = require(script.Parent.Parent.UI.ShowerModel)

local Names = Remotes.Names
local TIMER_REFRESH_SECONDS = 0.25

local TimerController = {}

local hud: HudView.View
local showerPhase: string? = nil -- 아직 받지 못했으면 nil
local showerEndsAt = 0 -- Workspace:GetServerTimeNow() 기준
local bonusEndsAt: number? = nil -- 보너스 섬에 있는 동안만 값이 있다 (Sprint 9)

local function validTime(value: unknown): boolean
	return type(value) == "number" and value == value and math.abs(value) ~= math.huge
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
	showerEndsAt = if validTime(endsAt) then endsAt :: number else Workspace:GetServerTimeNow()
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
		bonusEndsAt = if validTime(endsAt) then endsAt :: number else Workspace:GetServerTimeNow()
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

-- 보너스 포털 결과만 본다(나머지 행동 결과는 HudController)
local function onActionResult(remote: unknown, code: unknown, gained: unknown)
	if remote ~= BonusNames.Action then
		return
	end
	local portal = BonusModel.portalNotice(code, gained) -- 포털을 쓸 수 없을 때 (Sprint 9)
	if portal then
		HudView.notify(hud, portal)
	end
end

function TimerController.Init() end

function TimerController.Start()
	hud = HudController.views().Hud
	Remotes.event(Names.ShowerState).OnClientEvent:Connect(onShowerState)
	Remotes.event(Names.BonusState).OnClientEvent:Connect(onBonusState)
	Remotes.event(Names.ActionResult).OnClientEvent:Connect(onActionResult)
	task.spawn(function()
		while true do
			renderTimer()
			task.wait(TIMER_REFRESH_SECONDS)
		end
	end)
end

return TimerController
