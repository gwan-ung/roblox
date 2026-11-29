--!strict

-- 효과음 3종 (.claude/harness/plan.md Sprint 10 D-S10-9, spec A4). 이 플레이어 화면에서만 재생한다.
--   조각 잡기: 내 휘두르기 결과(ActionResult "Swing")가 조각이나 별가루를 얻었을 때
--   유성우 예고: ShowerState가 다른 상태에서 Warning으로 바뀔 때
--   포털 입장: BonusState가 Active로 처음 바뀔 때
-- 소리 경로와 음량은 ArtConfig.Sounds 한곳에 있다(Roblox 내장 소리).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArtConfig = require(Shared:WaitForChild("Config"):WaitForChild("ArtConfig"))
local BonusNames = require(Shared:WaitForChild("Config"):WaitForChild("BonusNames"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local ShowerNames = require(Shared:WaitForChild("Config"):WaitForChild("ShowerNames"))

local ShowerModel = require(script.Parent.Parent.UI.ShowerModel)

local Names = Remotes.Names

local SoundController = {}

local sounds: { [string]: Sound } = {}
local showerPhase: string? = nil
local bonusActive = false

local function play(name: string)
	local sound = sounds[name]
	if sound then
		SoundService:PlayLocalSound(sound)
	end
end

local function onActionResult(remote: unknown, _code: unknown, gained: unknown)
	if remote == Names.Swing and type(gained) == "number" and gained > 0 then
		play("Catch")
	end
end

local function onShowerState(phase: unknown)
	local now = ShowerModel.phase(phase)
	if showerPhase ~= nil and showerPhase ~= now and now == ShowerNames.Phase.Warning then
		play("ShowerWarning")
	end
	showerPhase = now
end

local function onBonusState(phase: unknown)
	local active = phase == BonusNames.Phase.Active
	if active and not bonusActive then
		play("PortalEnter")
	end
	bonusActive = active
end

function SoundController.Init()
	for name, info in ArtConfig.Sounds :: any do
		local sound = Instance.new("Sound")
		sound.Name = `Art{name}`
		sound.SoundId = info.Id
		sound.Volume = info.Volume
		sound.Parent = SoundService
		sounds[name] = sound
	end
	-- RequestSync 응답보다 먼저 받도록 Init에서 연결한다
	Remotes.event(Names.ActionResult).OnClientEvent:Connect(onActionResult)
	Remotes.event(Names.ShowerState).OnClientEvent:Connect(onShowerState)
	Remotes.event(Names.BonusState).OnClientEvent:Connect(onBonusState)
end

function SoundController.Start() end

return SoundController
