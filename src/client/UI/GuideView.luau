--!strict

-- 첫 접속 안내 상자 (.claude/harness/plan.md Sprint 13, spec R2·R3·R5). 머리말("Step k/4"), 문구, 닫기(× 44 px).
-- 상태나 통신은 갖지 않는다. 위치는 HudLayout의 Guide 상자를 GuideController가 넘긴다.
-- Shop 반짝임(D-S13-7)도 여기서 만든다: 버튼에 테두리를 달고 투명도를 반복한다.

local TweenService = game:GetService("TweenService")

local HudLayout = require(script.Parent.HudLayout)
local HudModel = require(script.Parent.HudModel)
local Theme = require(script.Parent.Theme)

export type View = { Panel: Frame, Title: TextLabel, Body: TextLabel, Close: TextButton }

local GuideView = {}

local PAD = 8

function GuideView.new(gui: ScreenGui): View
	local panel = Theme.panel("Guide")
	panel.Visible = false
	panel.Parent = gui

	local title = Theme.label("Title", "", 13, Theme.ACCENT)
	title.Position = UDim2.fromOffset(12, PAD)
	title.Size = UDim2.new(1, -(12 + Theme.MIN_TOUCH + PAD), 0, 16)
	title.Parent = panel

	local body = Theme.label("Body", "", 15)
	body.Font = Theme.FONT_BODY
	body.TextWrapped = true
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.Position = UDim2.fromOffset(12, PAD + 18)
	body.Size = UDim2.new(1, -(12 + Theme.MIN_TOUCH + PAD), 1, -(PAD * 2 + 18))
	body.Parent = panel
	-- 두 줄을 넘으면 상자 안에 들어가게 줄인다 (12~15 px)
	body.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 15
	limit.MinTextSize = 12
	limit.Parent = body

	local close = Theme.button("Close", HudModel.Text.Close)
	close.AnchorPoint = Vector2.new(1, 0.5)
	close.Position = UDim2.new(1, -(HudLayout.GUIDE.Height - Theme.MIN_TOUCH) / 2, 0.5, 0)
	close.Size = UDim2.fromOffset(Theme.MIN_TOUCH, Theme.MIN_TOUCH)
	close.Parent = panel

	return { Panel = panel, Title = title, Body = body, Close = close }
end

function GuideView.place(view: View, box: HudLayout.Box)
	view.Panel.Position = UDim2.fromOffset(box.X, box.Y)
	view.Panel.Size = UDim2.fromOffset(box.Width, box.Height)
end

-- visible이 false면 숨긴다. 끝 안내는 title이 빈 문자열이다.
function GuideView.show(view: View, visible: boolean, title: string, text: string)
	view.Panel.Visible = visible
	view.Title.Text = title
	view.Title.Visible = title ~= ""
	view.Body.Text = text
	-- 머리말이 없으면(끝 안내) 본문을 위로 올려 상자 가운데에 둔다 (평가 #6)
	local top = if title == "" then PAD else PAD + 18
	view.Body.Position = UDim2.fromOffset(12, top)
	view.Body.Size = UDim2.new(1, -(12 + Theme.MIN_TOUCH + PAD), 1, -(PAD + top))
end

-- 버튼 반짝임을 시작하고 멈추는 함수를 돌려준다. 멈추면 테두리를 지워 원래대로 돌아간다.
function GuideView.pulse(button: GuiObject): () -> ()
	local stroke = Instance.new("UIStroke")
	stroke.Name = "GuidePulse"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Theme.WARN
	stroke.Thickness = 4
	stroke.Transparency = 0
	stroke.Parent = button
	local tween = TweenService:Create(
		stroke,
		TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Transparency = 0.85 }
	)
	tween:Play()
	return function()
		tween:Cancel()
		stroke:Destroy()
	end
end

return GuideView
