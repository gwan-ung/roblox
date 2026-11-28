--!strict

-- 휘두르기 시각 피드백 (spec In Scope 10): 그물 끝 등불이 잠깐 밝아졌다가 돌아온다. 클라이언트 화면에만 보인다.
-- 조각을 잡았는지와 상관없이 클릭이 받아들여졌음을 알려준다. 획득 피드백("+N")은 HudView.popGain이 한다.
-- 되돌아갈 크기와 밝기는 ToolService가 등불을 만들 때 쓴 값(shared/Config/InstanceNames)이다.

local TweenService = game:GetService("TweenService")

local SwingEffect = {}

local FLASH_SCALE = 1.5
local FLASH_BRIGHTNESS_SCALE = 3.3

-- lantern: InstanceNames.Lantern 값 표 (Size, Brightness, Name). client/UI는 Config를 require할 수 있지만,
-- 호출자(InputController)가 이미 갖고 있으므로 인자로 받는다.
function SwingEffect.flash(tool: Tool, lantern: { Name: string, Size: number, Brightness: number })
	local part = tool:FindFirstChild(lantern.Name)
	if part == nil or not part:IsA("BasePart") then
		return
	end
	local base = Vector3.new(lantern.Size, lantern.Size, lantern.Size)
	local back = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	part.Size = base * FLASH_SCALE
	TweenService:Create(part, back, { Size = base }):Play()
	local light = part:FindFirstChildOfClass("PointLight")
	if light then
		light.Brightness = lantern.Brightness * FLASH_BRIGHTNESS_SCALE
		TweenService:Create(light, back, { Brightness = lantern.Brightness }):Play()
	end
end

return SwingEffect
