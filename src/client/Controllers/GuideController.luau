--!strict

-- 첫 접속 안내 (.claude/harness/plan.md Sprint 13, spec R1~R6). 화면 표시만 한다: 판정·저장과 관계없다.
-- 서버 스냅샷(StateChanged, 기존 Remote)과 이번 접속의 그물 들기로 GuideModel이 단계를 정하고,
-- 3단계에는 관측소까지 선(내 화면에만), 4단계에는 Shop 버튼 반짝임을 둔다. 선·반짝임은 단계가 바뀔 때만 만들고 지운다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Balance = require(Shared:WaitForChild("Config"):WaitForChild("Balance"))
local Economy = require(Shared:WaitForChild("Util"):WaitForChild("Economy"))
local InstanceNames = require(Shared:WaitForChild("Config"):WaitForChild("InstanceNames"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local UiText = require(Shared:WaitForChild("Config"):WaitForChild("UiText"))
local WorldLayout = require(Shared:WaitForChild("Config"):WaitForChild("WorldLayout"))

local GuideModel = require(script.Parent.Parent.UI.GuideModel)
local GuideView = require(script.Parent.Parent.UI.GuideView)
local HudController = require(script.Parent.HudController)
local HudLayout = require(script.Parent.Parent.UI.HudLayout)
local Theme = require(script.Parent.Parent.UI.Theme)

local CHECK_SECONDS = 0.25 -- 선을 숨길지(관측소 안, 보너스 섬) 보는 간격

local GuideController = {}

local env: GuideModel.Env = { Balance = Balance, Economy = Economy, Text = UiText }
local player = Players.LocalPlayer
local session: GuideModel.Session = { Equipped = false }
local snapshot: unknown = nil
local current: GuideModel.Guide? = nil
local closed = false -- ×: 이번 접속 동안만
local finishing = false -- 끝 안내를 보이는 동안
local finishLeft = 0 -- 끝 안내가 화면에 보인 채로 남은 초. 상점 창이 열려 숨겨진 동안은 세지 않는다 (2차 평가 #2)
local view: GuideView.View? = nil
local refs: { Gui: ScreenGui, ShopButton: TextButton, ShopPanel: Frame }? = nil
local stopPulse: (() -> ())? = nil
local beam: { Anchor: Part, Beam: Beam }? = nil

-- 상자 안 (WorldLayout box: Center, Size)
local function within(position: Vector3, area: any, ignoreY: boolean?): boolean
	local center, size = area.Center, area.Size
	return math.abs(position.X - center.X) <= size.X / 2
		and math.abs(position.Z - center.Z) <= size.Z / 2
		and (ignoreY or math.abs(position.Y - center.Y) <= size.Y / 2)
end

local function rootPart(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function removeBeam()
	if beam then
		beam.Anchor:Destroy() -- 선과 관측소 쪽 Attachment가 함께 지워진다
		beam = nil
	end
	local root = rootPart()
	local attachment = root and root:FindFirstChild("GuideAttachment")
	if attachment then
		attachment:Destroy()
	end
end

-- 캐릭터 쪽 Attachment를 (다시) 붙인다. 캐릭터가 다시 생기면 부른다.
local function attachCharacter()
	local root = rootPart()
	if beam == nil or root == nil then
		return
	end
	local attachment = root:FindFirstChild("GuideAttachment") :: Attachment?
	if attachment == nil then
		local created = Instance.new("Attachment")
		created.Name = "GuideAttachment"
		created.Parent = root
		attachment = created
	end
	beam.Beam.Attachment0 = attachment
end

local function makeBeam()
	local center = WorldLayout.Observatory.Center
	local anchor = Instance.new("Part")
	anchor.Name = "GuideTarget"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.Position = Vector3.new(center.X, center.Y, center.Z)
	local target = Instance.new("Attachment")
	target.Parent = anchor
	local line = Instance.new("Beam")
	line.Attachment1 = target
	line.Color = ColorSequence.new(Theme.ACCENT, Theme.WARN)
	line.LightEmission = 1
	line.FaceCamera = true
	line.Width0 = 0.6
	line.Width1 = 0.6
	line.Segments = 1
	line.Transparency = NumberSequence.new(0.2)
	line.Parent = anchor
	anchor.Parent = Workspace.CurrentCamera or Workspace
	beam = { Anchor = anchor, Beam = line }
	attachCharacter()
end

-- 관측소 안이거나 보너스 섬 위면 선을 숨긴다 (spec R4)
local function updateBeam()
	local root = rootPart()
	if beam == nil then
		return
	end
	if root == nil then
		beam.Beam.Enabled = false
		return
	end
	-- 캐릭터가 다시 생겼는데 아직 붙지 않았으면 다시 붙인다 (평가 #5: 재생성 직후 root가 늦게 올 때)
	local start = beam.Beam.Attachment0
	if start == nil or start.Parent ~= root then
		attachCharacter()
	end
	local position = root.Position
	local island = WorldLayout.BonusIsland.Ground
	local onIsland = within(position, island, true)
		and position.Y > island.Center.Y - island.Size.Y / 2
	beam.Beam.Enabled = not within(position, WorldLayout.Observatory) and not onIsland
end

-- 지금 상태를 화면에 적용한다. 선·반짝임은 있어야 할 때 없으면 만들고, 없어야 할 때 있으면 지운다.
local function apply()
	local guide, shown, links = current, view, refs
	if shown == nil or links == nil then
		return
	end
	local active = guide ~= nil and not guide.Done and not closed
	-- 상점 창이 열려 있으면 상자를 숨긴다: 상점 닫기·Buy를 가리지 않게 (평가 #2). 선·반짝임 판단은 그대로
	local shopOpen = links.ShopPanel.Visible
	if finishing and not closed then
		GuideView.show(shown, not shopOpen, "", GuideModel.finishText(env, snapshot))
	else
		GuideView.show(
			shown,
			active and not shopOpen,
			if guide then guide.Title else "",
			if guide then guide.Text else ""
		)
	end
	local wantBeam = active and guide ~= nil and guide.ShowBeam
	if wantBeam and beam == nil then
		makeBeam()
		updateBeam()
	elseif not wantBeam and beam ~= nil then
		removeBeam()
	end
	local wantPulse = active and guide ~= nil and guide.PulseShop and not links.ShopPanel.Visible
	if wantPulse and stopPulse == nil then
		stopPulse = GuideView.pulse(links.ShopButton)
	elseif not wantPulse and stopPulse ~= nil then
		local stop = stopPulse :: () -> ()
		stopPulse = nil
		stop()
	end
end

local function refresh()
	if snapshot == nil then
		return -- 첫 스냅샷 전에는 아무것도 보이지 않는다(끝난 플레이어에게 1단계가 잠깐 보이지 않게)
	end
	local nextGuide = GuideModel.build(env, snapshot, session)
	if GuideModel.justFinished(current, nextGuide) then
		finishing = true
		finishLeft = GuideModel.FINISH_SECONDS
	end
	current = nextGuide
	apply()
end

-- 그물 들기 (D-S13-4): 캐릭터에 랜턴 그물이 들어오면 이번 접속 동안 들었던 것으로 본다
local function watchCharacter(character: Model)
	local function check(child: Instance)
		if child:IsA("Tool") and child.Name == InstanceNames.ToolName and not session.Equipped then
			session.Equipped = true
			refresh()
		end
	end
	character.ChildAdded:Connect(check)
	for _, child in character:GetChildren() do
		check(child)
	end
	task.defer(attachCharacter) -- HumanoidRootPart가 준비된 뒤 선을 다시 붙인다
end

function GuideController.Init() end

function GuideController.Start()
	-- 연결은 Start에서(NAMING.md, 평가 #4). 여기서 Remote 폴더를 기다릴 수는 있지만, 첫 스냅샷은
	-- HudController.Start가 보내는 RequestSync의 왕복 뒤에 오므로 그 전에 구독이 끝난다
	Remotes.event(Remotes.Names.StateChanged).OnClientEvent:Connect(function(next: unknown)
		snapshot = next
		refresh()
	end)
	local links = HudController.views()
	refs = links
	local shown = GuideView.new(links.Gui)
	view = shown
	local function relayout()
		local size = links.Gui.AbsoluteSize
		GuideView.place(shown, HudLayout.place(size.X, size.Y).Guide)
	end
	relayout()
	links.Gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout)
	shown.Close.Activated:Connect(function()
		closed = true
		apply()
	end)
	links.ShopPanel:GetPropertyChangedSignal("Visible"):Connect(apply)
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		watchCharacter(player.Character)
	end
	refresh()
	task.spawn(function()
		while true do
			updateBeam()
			local waited = task.wait(CHECK_SECONDS)
			-- 끝 안내는 보이는 동안만 센다(상점 창을 연 채 사면 창을 닫은 뒤부터 5초)
			if finishing and not closed and not links.ShopPanel.Visible then
				finishLeft -= waited
				if finishLeft <= 0 then
					finishing = false
					apply()
				end
			end
		end
	end)
end

return GuideController
