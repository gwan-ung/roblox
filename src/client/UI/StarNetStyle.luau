--!strict

-- 별빛 그물 패스의 무지갯빛 (.claude/harness/plan.md Sprint 12 D-S12-5, spec R3). 꾸미기만 하고 능력은 없다.
-- 소유는 서버가 단 플레이어 속성(Passes.Attribute.StarNet)으로 본다. 모든 클라이언트가 같은 규칙으로 그리므로 모두에게 보인다.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Passes = require(Shared:WaitForChild("Config"):WaitForChild("Passes"))

local StarNetStyle = {}

StarNetStyle.CYCLE_SECONDS = 4 -- 무지개 한 바퀴
StarNetStyle.CATCH_RADIUS = 14 -- 잡힌 조각 근처에 이 거리 안의 소유자가 있으면 잡기 반짝임도 무지갯빛

function StarNetStyle.owns(player: Player): boolean
	return player:GetAttribute(Passes.Attribute.StarNet) == true
end

-- 시각 t(초)와 사람마다 다른 위상으로 도는 무지개 색. 깜빡이지 않고 천천히 돈다.
function StarNetStyle.rainbow(t: number, phase: number?): Color3
	local hue = (t / StarNetStyle.CYCLE_SECONDS + (phase or 0)) % 1
	return Color3.fromHSV(hue, 0.65, 1)
end

-- 잡힌 조각 위치 근처에 별빛 그물 소유자가 있으면 무지개 색, 아니면 원래 색
function StarNetStyle.burstColor(position: Vector3, default: Color3): Color3
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if
			root
			and root:IsA("BasePart")
			and StarNetStyle.owns(player)
			and (root.Position - position).Magnitude <= StarNetStyle.CATCH_RADIUS
		then
			return StarNetStyle.rainbow(os.clock(), math.random())
		end
	end
	return default
end

return StarNetStyle
