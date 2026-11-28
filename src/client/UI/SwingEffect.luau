--!strict

-- 휘두르기 시각 피드백 (spec In Scope 10): 그물 끝 등불이 잠깐 밝아졌다가 돌아온다. 클라이언트 화면에만 보인다.
-- 조각을 잡았는지와 상관없이 클릭이 받아들여졌음을 알려준다. 획득 피드백("+N")은 HudView.popGain이 한다.

local TweenService = game:GetService("TweenService")

local SwingEffect = {}

local BASE_BRIGHTNESS = 1.2
local FLASH_BRIGHTNESS = 4
local BASE_SIZE = Vector3.new(0.8, 0.8, 0.8)
local FLASH_SIZE = Vector3.new(1.2, 1.2, 1.2)

function SwingEffect.flash(tool: Tool)
	local lantern = tool:FindFirstChild("Lantern")
	if lantern == nil or not lantern:IsA("BasePart") then
		return
	end
	local light = lantern:FindFirstChildOfClass("PointLight")
	local back = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	lantern.Size = FLASH_SIZE
	TweenService:Create(lantern, back, { Size = BASE_SIZE }):Play()
	if light then
		light.Brightness = FLASH_BRIGHTNESS
		TweenService:Create(light, back, { Brightness = BASE_BRIGHTNESS }):Play()
	end
end

return SwingEffect
