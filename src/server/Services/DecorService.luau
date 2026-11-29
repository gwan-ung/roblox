--!strict

-- 장식 생성 (.claude/harness/plan.md Sprint 10 D-S10-2). DecorPlan이 계산한 장식을 Workspace.World.Decor 아래 Model로 만든다.
-- 장식은 보기 요소다: 모든 파트는 고정되고 충돌·터치·쿼리·그림자가 꺼진다(DecorPlan.PART_FLAGS). 광원도 그림자가 없다.
-- 맵 폴더는 MapService.Init이 만든다. 모든 Init이 끝난 뒤 Start에서 만든다(Loader 순서와 무관하게).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local DecorGeometry = require(ServerScriptService.Server.Services.DecorGeometry)
local DecorPlan = require(ServerScriptService.Server.Services.DecorPlan)
local DecorProps = require(ServerScriptService.Server.Services.DecorProps)
local DecorShapes = require(ServerScriptService.Server.Services.DecorShapes)
local InstanceNames = require(ReplicatedStorage.Shared.Config.InstanceNames)
local WorldLayout = require(ReplicatedStorage.Shared.Config.WorldLayout)

local KIT = { Geometry = DecorGeometry, Shapes = DecorShapes, Props = DecorProps }

local DecorService = {}

local function color(value: any): Color3
	return Color3.fromRGB(value.R, value.G, value.B)
end

local function makePart(spec: any, index: number): BasePart
	local part = Instance.new("Part")
	part.Name = `Part{index}`
	if spec.Shape then
		part.Shape = (Enum.PartType :: any)[spec.Shape]
	end
	part.Size = Vector3.new(spec.Size.X, spec.Size.Y, spec.Size.Z)
	part.CFrame = CFrame.new(spec.Position.X, spec.Position.Y, spec.Position.Z)
		* CFrame.fromOrientation(
			math.rad(spec.Rotation.X),
			math.rad(spec.Rotation.Y),
			math.rad(spec.Rotation.Z)
		)
	part.Color = color(spec.Color)
	part.Material = (Enum.Material :: any)[spec.Material]
	part.Transparency = spec.Transparency
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	local flags = DecorPlan.PART_FLAGS
	part.Anchored = flags.Anchored
	part.CanCollide = flags.CanCollide
	part.CanTouch = flags.CanTouch
	part.CanQuery = flags.CanQuery
	part.CastShadow = flags.CastShadow
	if spec.Light then
		local light = Instance.new("PointLight")
		light.Color = color(spec.Light.Color)
		light.Brightness = spec.Light.Brightness
		light.Range = spec.Light.Range
		light.Shadows = DecorPlan.LIGHT_SHADOWS
		light.Parent = part
	end
	return part
end

local function build(world: Instance)
	if world:FindFirstChild(InstanceNames.DecorFolder) then
		return -- 이미 있다 (중복 생성하지 않는다)
	end
	local folder = Instance.new("Folder")
	folder.Name = InstanceNames.DecorFolder
	for _, item in DecorPlan.build(WorldLayout, KIT) do
		local model = Instance.new("Model")
		model.Name = item.Name
		model:SetAttribute("Zone", item.Place)
		for index, spec in item.Parts do
			makePart(spec, index).Parent = model
		end
		model.Parent = folder
	end
	folder.Parent = world
end

function DecorService.Init() end

function DecorService.Start()
	local world = Workspace:FindFirstChild(InstanceNames.WorldFolder)
	if world == nil then
		warn("[DecorService] World folder is missing; decor was not built")
		return
	end
	build(world)
end

return DecorService
