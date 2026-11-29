--!strict

-- HUD 화면: 왼쪽 위 별가루·가방 패널, 가운데 위 유성우 타이머(Sprint 7)와 그 아래 알림, 오른쪽 아래 상점 버튼.
-- 상태나 통신은 갖지 않는다. HudController가 HudModel 결과를 넘겨 update한다.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UiText = require(Shared:WaitForChild("Config"):WaitForChild("UiText"))
local WorldLayout = require(Shared:WaitForChild("Config"):WaitForChild("WorldLayout"))

local HudLayout = require(script.Parent.HudLayout)
local HudModel = require(script.Parent.HudModel)
local Theme = require(script.Parent.Theme)

export type View = {
	Gui: ScreenGui,
	Stardust: TextLabel,
	Bag: TextLabel,
	BagNotice: TextLabel,
	Notice: TextLabel,
	Timer: TextLabel,
	ShopButton: TextButton,
	noticeToken: number,
}

local HudView = {}

function HudView.new(parent: Instance): View
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local stats = Theme.panel("Stats")
	stats.AnchorPoint = Vector2.new(0, 0)
	stats.Position = UDim2.fromOffset(HudLayout.STATS.X, HudLayout.STATS.Y) -- 배치 기준은 HudLayout 한곳 (Sprint 11)
	stats.Size = UDim2.fromOffset(HudLayout.STATS.Width, HudLayout.STATS.Height)
	Theme.padding(stats, 12)
	stats.Parent = gui

	local stardust = Theme.label("Stardust", "0", 26, Theme.ACCENT)
	stardust.Size = UDim2.new(1, 0, 0, 30)
	stardust.Parent = stats
	local stardustCaption = Theme.label("StardustCaption", UiText.Stardust, 14, Theme.TEXT_DIM)
	stardustCaption.Position = UDim2.fromOffset(0, 30)
	stardustCaption.Size = UDim2.new(1, 0, 0, 16)
	stardustCaption.Font = Theme.FONT_BODY
	stardustCaption.Parent = stats

	local bag = Theme.label("Bag", `{HudModel.Text.Bag} 0/20`, 18)
	bag.Position = UDim2.fromOffset(0, 50)
	bag.Size = UDim2.new(1, 0, 0, 20)
	bag.Parent = stats

	local bagNotice = Theme.label("BagNotice", HudModel.Text.BagFull, 14, Theme.WARN)
	bagNotice.AnchorPoint = Vector2.new(0, 0)
	bagNotice.Position = UDim2.fromOffset(HudLayout.BAG_NOTICE.X, HudLayout.BAG_NOTICE.Y)
	bagNotice.Size = UDim2.fromOffset(HudLayout.BAG_NOTICE.Width, HudLayout.BAG_NOTICE.Height)
	bagNotice.Visible = false
	bagNotice.TextStrokeTransparency = 0.4
	-- 큰 가방 안내가 붙으면 두 줄로 감싼다. 상자보다 길 때만 줄이고 14px보다 커지지 않는다 (Sprint 12 평가 #3·#B)
	bagNotice.TextWrapped = true
	bagNotice.TextScaled = true
	local bagNoticeSize = Instance.new("UITextSizeConstraint")
	bagNoticeSize.MaxTextSize = 14
	bagNoticeSize.MinTextSize = 11
	bagNoticeSize.Parent = bagNotice
	bagNotice.Parent = gui

	local timerPanel = Theme.panel("ShowerTimer")
	timerPanel.AnchorPoint = Vector2.new(0.5, 0)
	timerPanel.Position = UDim2.new(0.5, 0, 0, HudLayout.TIMER.Y)
	timerPanel.Size = UDim2.fromOffset(HudLayout.TIMER.Width, HudLayout.TIMER.Height)
	timerPanel.Visible = false -- 서버에서 첫 ShowerState를 받으면 보인다
	timerPanel.Parent = gui
	local timer = Theme.label("Timer", "", 18, Theme.ACCENT)
	timer.Size = UDim2.fromScale(1, 1)
	timer.TextXAlignment = Enum.TextXAlignment.Center
	timer.Parent = timerPanel

	local notice = Theme.label("Notice", "", 22)
	notice.AnchorPoint = Vector2.new(0.5, 0)
	notice.Position = UDim2.new(0.5, 0, 0, HudLayout.NOTICE.Y)
	notice.Size = UDim2.fromOffset(HudLayout.NOTICE.Width, HudLayout.NOTICE.Height)
	notice.TextXAlignment = Enum.TextXAlignment.Center
	notice.TextStrokeTransparency = 0.4
	notice.TextTransparency = 1
	notice.Parent = gui

	local shopButton = Theme.button("ShopButton", HudModel.Text.Shop)
	shopButton.AnchorPoint = Vector2.new(1, 1)
	shopButton.Position = UDim2.new(1, -HudLayout.SHOP.Margin, 1, -HudLayout.SHOP.Margin) -- 입력 종류에 따라 HudController가 placeShop으로 옮긴다
	shopButton.Size = UDim2.fromOffset(HudLayout.SHOP.Width, HudLayout.SHOP.Height)
	shopButton.Parent = gui

	gui.Parent = parent
	return {
		Gui = gui,
		Stardust = stardust,
		Bag = bag,
		BagNotice = bagNotice,
		Notice = notice,
		Timer = timer,
		ShopButton = shopButton,
		noticeToken = 0,
	}
end

-- Shop 버튼 위치 (Sprint 6 D-S6-4). 마지막 입력이 터치면 Roblox 기본 점프 버튼 위로 올린다.
-- 점프 버튼은 큰 화면에서 바닥에서 약 210 px까지 차지하므로 버튼 아래 면을 바닥에서 240 px에 둔다.
HudView.TOUCH_SHOP_BOTTOM = HudLayout.SHOP.TouchBottom -- 첫 접속 안내 배치와 같은 값 (Sprint 13 평가 #1)

function HudView.placeShop(view: View, touch: boolean)
	view.ShopButton.Position = if touch
		then UDim2.new(1, -HudLayout.SHOP.Margin, 1, -HudView.TOUCH_SHOP_BOTTOM)
		else UDim2.new(1, -HudLayout.SHOP.Margin, 1, -HudLayout.SHOP.Margin)
end

-- 화면 폭에 맞춘 타이머·알림·가방 알림 배치 (Sprint 11 D-S11-10, HudLayout). 화면 크기가 바뀔 때마다 HudController가 부른다.
function HudView.applyLayout(view: View, layout: HudLayout.Layout)
	local function put(object: GuiObject, box: HudLayout.Box)
		object.AnchorPoint = Vector2.new(0, 0)
		object.Position = UDim2.fromOffset(box.X, box.Y)
		object.Size = UDim2.fromOffset(box.Width, box.Height)
	end
	local timerPanel = view.Timer.Parent
	if timerPanel and timerPanel:IsA("GuiObject") then
		put(timerPanel, layout.Timer)
	end
	put(view.Notice, layout.Notice)
	put(view.BagNotice, layout.BagNotice)
end

function HudView.update(view: View, model: HudModel.Model)
	view.Stardust.Text = model.StardustText
	view.Bag.Text = `{HudModel.Text.Bag} {model.BagText}`
	view.Bag.TextColor3 = if model.BagFull then Theme.WARN else Theme.TEXT
	view.BagNotice.Visible = model.BagFull
	view.BagNotice.Text = model.BagNoticeText
end

local METEOR_COLOR = Color3.fromRGB(
	WorldLayout.MeteorShard.Glow.R,
	WorldLayout.MeteorShard.Glow.G,
	WorldLayout.MeteorShard.Glow.B
)

-- 유성우 타이머 문구 (ShowerModel.timerText). 유성우 중에는 유성 조각 테두리색(주황빛 금색)으로 강조한다.
function HudView.setTimer(view: View, text: string, active: boolean)
	local panel = view.Timer.Parent :: GuiObject
	panel.Visible = true
	view.Timer.Text = text
	view.Timer.TextColor3 = if active then METEOR_COLOR else Theme.ACCENT
end

local KIND_COLORS = {
	gain = Theme.GAIN,
	info = Theme.TEXT,
	warn = Theme.WARN,
	error = Theme.ERROR,
}

-- 가운데 위 알림. 1.6초 보인 뒤 사라진다. 새 알림이 오면 앞의 것을 덮는다.
function HudView.notify(view: View, notice: HudModel.Notice)
	view.noticeToken += 1
	local token = view.noticeToken
	view.Notice.Text = notice.Text
	view.Notice.TextColor3 = KIND_COLORS[notice.Kind] or Theme.TEXT
	view.Notice.TextTransparency = 0
	task.delay(1.6, function()
		if view.noticeToken == token then
			TweenService:Create(view.Notice, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		end
	end)
end

-- 획득 피드백: 가방 숫자를 짧게 튀기고, "+N"이 가방 옆에서 위로 떠올랐다 사라진다.
function HudView.popGain(view: View, text: string)
	local bag = view.Bag
	bag.TextSize = 24
	TweenService:Create(bag, TweenInfo.new(0.25, Enum.EasingStyle.Back), { TextSize = 18 }):Play()

	local float = Theme.label("Gain", text, 22, Theme.GAIN)
	float.Position = UDim2.fromOffset(180, 60)
	float.Size = UDim2.fromOffset(80, 24)
	float.Parent = view.Gui
	local rise = TweenService:Create(
		float,
		TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = UDim2.fromOffset(180, 20), TextTransparency = 1 }
	)
	rise.Completed:Connect(function()
		float:Destroy()
	end)
	rise:Play()
end

return HudView
