--!strict

-- 효과음 (.claude/harness/plan.md Sprint 10 D-S10-9, Sprint 15 D-S15-5·6). 이 플레이어 화면에서만 재생한다.
--   잡기: 내 휘두르기 결과(ActionResult "Swing")가 조각이나 별가루를 얻었을 때
--   환전·업그레이드·해금: 그 행동 결과가 성공(Ok)일 때 (Sprint 15)
--   가방 가득: 스냅샷의 가방이 가득이 아니다가 가득이 되는 순간 한 번 (Sprint 15, 화면과 같은 계산)
--   유성우 예고: ShowerState가 다른 상태에서 Warning으로 바뀔 때
--   포털 입장: BonusState가 Active로 처음 바뀔 때
-- 소리 번호는 Audio.Effects, 0이면 ArtConfig.Sounds의 내장 소리(잡기·예고·포털) 또는 소리 없음(나머지).
-- 불러오기에 실패한 소리는 경고 한 번 후 다시 재생하지 않는다.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArtConfig = require(Shared:WaitForChild("Config"):WaitForChild("ArtConfig"))
local Audio = require(Shared:WaitForChild("Config"):WaitForChild("Audio"))
local Balance = require(Shared:WaitForChild("Config"):WaitForChild("Balance"))
local BonusNames = require(Shared:WaitForChild("Config"):WaitForChild("BonusNames"))
local Earnings = require(Shared:WaitForChild("Util"):WaitForChild("Earnings"))
local Economy = require(Shared:WaitForChild("Util"):WaitForChild("Economy"))
local Passes = require(Shared:WaitForChild("Config"):WaitForChild("Passes"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local ShowerNames = require(Shared:WaitForChild("Config"):WaitForChild("ShowerNames"))
local UiText = require(Shared:WaitForChild("Config"):WaitForChild("UiText"))

local AudioModel = require(script.Parent.Parent.UI.AudioModel)
local HudModel = require(script.Parent.Parent.UI.HudModel)
local ShowerModel = require(script.Parent.Parent.UI.ShowerModel)

local Names = Remotes.Names
local hudEnv: HudModel.Env = { Balance = Balance, Economy = Economy, Text = UiText }

local SoundController = {}

local sounds: { [string]: Sound } = {}
local failed: { [string]: boolean } = {}
local showerPhase: string? = nil
local bonusActive = false
local bagFull: boolean? = nil -- 아직 스냅샷을 받지 못했으면 nil

local function play(name: string)
	local sound = sounds[name]
	if sound and not failed[name] then
		SoundService:PlayLocalSound(sound)
	end
end

-- 소리 하나를 만든다. 주소가 없으면(번호 0이고 내장 기본값도 없음) 만들지 않는다.
local function create(name: string)
	local builtIn = (ArtConfig.Sounds :: any)[name]
	local chosen = AudioModel.soundUrl((Audio.Effects :: any)[name], nil)
	local url = chosen or (builtIn and builtIn.Id)
	if url == nil then
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = `Art{name}`
	sound.SoundId = url
	sound.Volume = if chosen
		then Audio.EffectVolume
		elseif builtIn then builtIn.Volume
		else Audio.EffectVolume
	sound.Parent = SoundService
	sounds[name] = sound
	if chosen == nil then
		return -- 내장 소리는 이전처럼 그대로 쓴다(불러오기 확인은 번호로 고른 소리만, 평가 #2)
	end
	task.spawn(function()
		local ok, err = pcall(function()
			ContentProvider:PreloadAsync(
				{ sound },
				function(_asset: string, status: Enum.AssetFetchStatus)
					if status == Enum.AssetFetchStatus.Failure then
						failed[name] = true
					end
				end
			)
		end)
		if not ok then
			failed[name] = true
		end
		if failed[name] then
			warn(`[Audio] failed to load {name}{if ok then "" else `: {err}`}`)
		end
	end)
end

local function onActionResult(remote: unknown, code: unknown, gained: unknown)
	local name = AudioModel.effectFor(Names, remote, code, gained)
	if name then
		play(name)
	end
end

-- 가방 가득 판단은 HudController와 같은 계산(큰 가방 칸 포함)
local function onStateChanged(snapshot: unknown)
	local owns = Players.LocalPlayer:GetAttribute(Passes.Attribute.BigBag) == true
	local model = HudModel.build(hudEnv, snapshot, { BagBonus = Earnings.bagBonus(Passes, owns) })
	if AudioModel.bagJustFilled(bagFull, model.BagFull) then
		play("BagFull")
	end
	bagFull = model.BagFull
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
	for name in Audio.Effects :: any do
		create(name)
	end
	-- RequestSync 응답보다 먼저 받도록 Init에서 연결한다
	Remotes.event(Names.ActionResult).OnClientEvent:Connect(onActionResult)
	Remotes.event(Names.ShowerState).OnClientEvent:Connect(onShowerState)
	Remotes.event(Names.BonusState).OnClientEvent:Connect(onBonusState)
	Remotes.event(Names.StateChanged).OnClientEvent:Connect(onStateChanged)
end

function SoundController.Start() end

return SoundController
