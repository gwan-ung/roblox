--!strict

-- 화면 공통 스타일 (spec D15): 짙은 남색 반투명 패널, 둥근 모서리, 조각과 같은 청백색 강조. 버튼 최소 44 px.

local TextService = game:GetService("TextService")

local HudLayout = require(script.Parent.HudLayout)

local Theme = {}

Theme.PANEL = Color3.fromRGB(18, 22, 45)
Theme.PANEL_TRANSPARENCY = 0.2
Theme.ACCENT = Color3.fromRGB(200, 235, 255)
Theme.ACCENT_DIM = Color3.fromRGB(130, 145, 190) -- 비활성 버튼 바탕. PANEL 글자와 대비 약 5.6:1
Theme.TEXT = Color3.fromRGB(235, 240, 255)
Theme.TEXT_DIM = Color3.fromRGB(150, 160, 195)
Theme.WARN = Color3.fromRGB(255, 205, 120)
Theme.ERROR = Color3.fromRGB(255, 140, 150)
Theme.GAIN = Color3.fromRGB(200, 235, 255)
Theme.FONT = Enum.Font.GothamBold
Theme.FONT_BODY = Enum.Font.Gotham
Theme.MIN_TOUCH = 44
Theme.CORNER = UDim.new(0, 12)

function Theme.corner(parent: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = Theme.CORNER
	corner.Parent = parent
end

function Theme.padding(parent: GuiObject, pixels: number)
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, pixels)
	padding.PaddingBottom = UDim.new(0, pixels)
	padding.PaddingLeft = UDim.new(0, pixels)
	padding.PaddingRight = UDim.new(0, pixels)
	padding.Parent = parent
end

function Theme.panel(name: string): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = Theme.PANEL
	frame.BackgroundTransparency = Theme.PANEL_TRANSPARENCY
	frame.BorderSizePixel = 0
	Theme.corner(frame)
	return frame
end

function Theme.label(name: string, text: string, size: number, color: Color3?): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = Theme.FONT
	label.Text = text
	label.TextSize = size
	label.TextColor3 = color or Theme.TEXT
	label.TextXAlignment = Enum.TextXAlignment.Left
	return label
end

function Theme.button(name: string, text: string): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.AutoButtonColor = true
	button.BackgroundColor3 = Theme.ACCENT
	button.BorderSizePixel = 0
	button.Font = Theme.FONT
	button.Text = text
	button.TextSize = 18
	button.TextColor3 = Theme.PANEL
	button.Size = UDim2.fromOffset(math.max(96, Theme.MIN_TOUCH), Theme.MIN_TOUCH)
	Theme.corner(button)
	return button
end

Theme.MIN_TEXT = 12

-- 자리가 모자랄 때만 글자를 줄인다(MIN_TEXT~maxSize, 실제 글자 폭을 잰다). MIN_TEXT에서도 길면 한 줄 끝을 "…"로.
-- 넓은 화면에서는 maxSize 그대로 (Sprint 14 D-S14-4, 변경 이력). 라벨 크기나 문구가 바뀌면 다시 맞춘다.
function Theme.fitText(label: TextLabel, maxSize: number)
	label.TextScaled = false
	label.TextWrapped = false
	local function refit()
		local size, cut = HudLayout.fitSize(function(candidate: number): number
			return TextService:GetTextSize(
				label.Text,
				candidate,
				label.Font,
				Vector2.new(math.huge, math.huge)
			).X
		end, maxSize, Theme.MIN_TEXT, label.AbsoluteSize.X)
		label.TextSize = size
		label.TextTruncate = if cut then Enum.TextTruncate.AtEnd else Enum.TextTruncate.None
	end
	label:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
	label:GetPropertyChangedSignal("Text"):Connect(refit)
	refit()
end

return table.freeze(Theme)
