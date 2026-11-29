--!strict

-- 별 조각 외형 (.claude/harness/plan.md Sprint 8 D-S8-4). 이 클라이언트 화면에서만 그린다. 판정은 서버 장부가 한다.
-- Workspace.Shards의 서버 조각 파트마다 별(가운데 원판 + 팔 5개 × 쐐기 2개)을 만들고, 서버 파트는 이 화면에서만 숨긴다.
-- 별은 서버 파트 위치를 따라가며 천천히 돌고 떠다닌다. 반짝이 입자와 빛, 유성 조각은 꼬리가 있다.
-- 서버 파트가 사라지면 그 자리에 반짝임을 터뜨린다. 속성(Zone, Kind)이 없거나 상한을 넘으면 서버 파트를 그대로 둔다.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local InstanceNames = require(Shared:WaitForChild("Config"):WaitForChild("InstanceNames"))
local WorldLayout = require(Shared:WaitForChild("Config"):WaitForChild("WorldLayout"))

local StarNetStyle = require(script.Parent.Parent.UI.StarNetStyle)
local StarShape = require(script.Parent.Parent.UI.StarShape)

type Star = { Root: BasePart, Model: Model, Phase: number }

local CONTAINER_NAME = "StarVisuals"
local BURST_COUNT = 16

local ShardVisualController = {}

local ATTRIBUTE = InstanceNames.ShardAttribute
local TRAIL_HALF_WIDTH = 0.45 -- 꼬리 폭의 절반. 낙하·떠다님(Y축)과 수직인 X축에 둔다

local stars: { [BasePart]: Star } = {}
local starCount = 0
local container: Folder
local currentFolder: Instance? = nil
local folderConnections: { RBXScriptConnection } = {}

local function color3(value: { R: number, G: number, B: number }): Color3
	return Color3.fromRGB(value.R, value.G, value.B)
end

-- 서버 파트의 속성으로 중심색, 테두리색, 유성 여부. 모르면 nil (서버 파트를 그대로 둔다).
local function paletteFor(source: BasePart): (Color3?, Color3?, boolean)
	local kind = source:GetAttribute(ATTRIBUTE.Kind)
	if kind == ATTRIBUTE.Meteor then
		return color3(WorldLayout.MeteorShard.Core), color3(WorldLayout.MeteorShard.Glow), true
	elseif kind == ATTRIBUTE.Bonus then
		-- 보너스 별 (Sprint 9 D-S9-7): 흰 중심, 테두리색은 이름의 마지막 숫자로 돌아가며 골라 무지개빛을 낸다
		local glows = WorldLayout.BonusShard.Glows
		local index = tonumber(string.match(source.Name, "(%d+)$")) or 0
		return color3(WorldLayout.BonusShard.Core), color3(glows[index % #glows + 1]), false
	end
	local zone = source:GetAttribute(ATTRIBUTE.Zone)
	local info = if type(zone) == "string" then (WorldLayout.Zones :: any)[zone] else nil
	if info == nil then
		return nil, nil, false
	end
	return color3(info.ShardCore), color3(info.ShardGlow), false
end

local function piece(className: string, color: Color3, parent: Instance): BasePart
	local part = Instance.new(className) :: BasePart
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Massless = true
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Parent = parent
	return part
end

local function weld(part: BasePart, root: BasePart, offset: CFrame)
	part.CFrame = root.CFrame * offset
	local constraint = Instance.new("WeldConstraint")
	constraint.Part0 = root
	constraint.Part1 = part
	constraint.Parent = part
end

-- 직각이 base에 있는 삼각형(base, tip, side)을 쐐기 하나로: 높이 방향 base→tip, 깊이 방향 side→base
local function wedge(
	model: Model,
	root: BasePart,
	color: Color3,
	depth: number,
	arm: any,
	side: any
)
	local base = Vector3.new(arm.Base.X, arm.Base.Y, 0)
	local tip = Vector3.new(arm.Tip.X, arm.Tip.Y, 0)
	local edge = Vector3.new(side.X, side.Y, 0)
	local up, back = tip - base, base - edge
	local y, z = up.Unit, back.Unit
	local part = piece("WedgePart", color, model)
	part.Size = Vector3.new(depth, up.Magnitude, back.Magnitude)
	weld(part, root, CFrame.fromMatrix(base + up / 2 - back / 2, y:Cross(z), y, z))
end

local function emitter(parent: Instance, core: Color3, glow: Color3, rate: number): ParticleEmitter
	local particles = Instance.new("ParticleEmitter") -- 기본 반짝이 텍스처를 쓴다 (에셋 업로드 없음)
	particles.Rate = rate
	particles.Lifetime = NumberRange.new(0.6, 1.2)
	particles.Speed = NumberRange.new(0.4, 1.2)
	particles.SpreadAngle = Vector2.new(180, 180)
	particles.LightEmission = 1
	particles.Color = ColorSequence.new(core, glow)
	particles.Size = NumberSequence.new(0.3, 0)
	particles.Transparency = NumberSequence.new(0.1, 1)
	particles.Parent = parent
	return particles
end

local function build(source: BasePart, core: Color3, glow: Color3, isMeteor: boolean): Star
	local outer = StarShape.outerRadius(isMeteor)
	local depth = StarShape.thickness(outer)
	local model = Instance.new("Model")
	model.Name = source.Name

	local root = piece("Part", core, model)
	root.Anchored = true
	root.Transparency = 1
	root.Size = Vector3.new(0.2, 0.2, 0.2)
	root.CFrame = source.CFrame
	model.PrimaryPart = root

	local disk = piece("Part", core, model) :: Part
	disk.Shape = Enum.PartType.Cylinder -- 원기둥 축(X)을 별 법선(Z)으로 돌린다
	local diameter = StarShape.coreRadius(outer) * 2
	disk.Size = Vector3.new(depth * 1.1, diameter, diameter)
	weld(disk, root, CFrame.Angles(0, math.rad(90), 0))
	for _, arm in StarShape.arms(outer) do
		wedge(model, root, glow, depth, arm, arm.Left)
		wedge(model, root, glow, depth, arm, arm.Right)
	end

	emitter(
		root,
		core,
		glow,
		if isMeteor then StarShape.METEOR_PARTICLE_RATE else StarShape.NORMAL_PARTICLE_RATE
	)
	local light = Instance.new("PointLight")
	light.Color = glow
	light.Range = if isMeteor then 9 else 6
	light.Brightness = 1.2
	light.Parent = root
	if isMeteor then
		local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
		-- 낙하(Y)와 같은 축에 두면 꼬리 면적이 0이라 보이지 않는다(평가 #1). 수직인 X축에 둔다.
		top.Position = Vector3.new(TRAIL_HALF_WIDTH, 0, 0)
		bottom.Position = Vector3.new(-TRAIL_HALF_WIDTH, 0, 0)
		top.Parent, bottom.Parent = root, root
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = top, bottom
		trail.Color = ColorSequence.new(core, glow)
		trail.LightEmission = 1
		trail.Lifetime = 0.45
		trail.FaceCamera = true -- 별이 돌아도 꼬리가 화면을 향한다
		trail.Transparency = NumberSequence.new(0.2, 1)
		trail.Parent = root
	end
	local count = 0
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			count += 1
		end
	end
	assert(count <= StarShape.MAX_PARTS, `star parts {count} > {StarShape.MAX_PARTS}`)
	model.Parent = container
	return { Root = root, Model = model, Phase = math.random() * math.pi * 2 }
end

-- 서버 파트는 이 화면에서만 숨긴다(복제 속성은 바꾸지 않는다)
local function hideSource(source: BasePart, hidden: boolean)
	source.LocalTransparencyModifier = if hidden then 1 else 0
	local light = source:FindFirstChildOfClass("PointLight")
	if light then
		light.Enabled = not hidden
	end
end

local function addStar(child: Instance)
	if not child:IsA("BasePart") or stars[child] ~= nil or starCount >= StarShape.MAX_STARS then
		return
	end
	local core, glow, isMeteor = paletteFor(child)
	if core == nil or glow == nil then
		return -- 속성을 모르면 서버 파트(네온 공)를 그대로 보여 준다
	end
	stars[child] = build(child, core, glow, isMeteor)
	starCount += 1
	hideSource(child, true)
end

local function burst(position: Vector3, color: Color3)
	local anchor = Instance.new("Part")
	anchor.Anchored, anchor.CanCollide, anchor.CanTouch, anchor.CanQuery = true, false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Position = position
	anchor.Parent = container
	local particles = emitter(anchor, Color3.new(1, 1, 1), color, 0)
	particles.Speed = NumberRange.new(4, 8)
	particles.Lifetime = NumberRange.new(0.3, 0.6)
	particles:Emit(BURST_COUNT)
	Debris:AddItem(anchor, 1)
end

local function removeStar(source: BasePart, withBurst: boolean)
	local star = stars[source]
	if star == nil then
		return
	end
	stars[source] = nil
	starCount -= 1
	if withBurst then
		local light = star.Root:FindFirstChildOfClass("PointLight")
		local color = if light then light.Color else Color3.new(1, 1, 1)
		burst(star.Root.Position, StarNetStyle.burstColor(star.Root.Position, color)) -- 별빛 그물이면 무지갯빛 (Sprint 12)
	end
	star.Model:Destroy()
end

local function bindFolder(folder: Instance)
	for _, connection in folderConnections do
		connection:Disconnect()
	end
	currentFolder = folder
	-- 옛 폴더의 별은 남기지 않는다 (평가 #5). 새 폴더의 파트로 다시 그린다.
	for source in stars do
		removeStar(source, false)
	end
	folderConnections = {
		folder.ChildAdded:Connect(addStar),
		folder.ChildRemoved:Connect(function(child: Instance)
			if child:IsA("BasePart") then
				removeStar(child, true)
			end
		end),
	}
	for _, child in folder:GetChildren() do
		addStar(child)
	end
end

-- 매 프레임: 현재 폴더에 없는 서버 파트의 별을 지우고, 남은 별 루트를 한 번에 옮긴다 (D-S8-4, Workspace:BulkMoveTo).
-- 나머지 파트는 루트에 용접되어 함께 움직인다.
local function step()
	local now = os.clock()
	local roots: { BasePart } = {}
	local frames: { CFrame } = {}
	for source, star in stars do
		if currentFolder == nil or source.Parent ~= currentFolder then
			removeStar(source, false)
		else
			local bob = math.sin(now * StarShape.BOB_SPEED + star.Phase) * StarShape.BOB_HEIGHT
			table.insert(roots, star.Root)
			table.insert(
				frames,
				CFrame.new(source.Position + Vector3.new(0, bob, 0))
					* CFrame.Angles(0, now * StarShape.SPIN_SPEED + star.Phase, 0)
			)
		end
	end
	if #roots > 0 then
		Workspace:BulkMoveTo(roots, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function ShardVisualController.Init()
	container = Instance.new("Folder")
	container.Name = CONTAINER_NAME
	container.Parent = Workspace
end

function ShardVisualController.Start()
	Workspace.ChildAdded:Connect(function(child: Instance)
		if child.Name == InstanceNames.ShardFolder and child:IsA("Folder") then
			bindFolder(child) -- 서버가 폴더를 다시 만들면 새 폴더를 따라간다
		end
	end)
	local folder = Workspace:FindFirstChild(InstanceNames.ShardFolder)
	if folder then
		bindFolder(folder)
	end
	RunService.RenderStepped:Connect(step)
end

return ShardVisualController
