--!strict

-- 상점 패널: 업그레이드 4줄(이름, 레벨, 다음 효과, 가격, 구매 버튼). 화면 가운데에 열리고 닫힌다.
-- 상태나 통신은 갖지 않는다. 구매 버튼을 누르면 onBuy(axis)를 부르고, 실제 구매 여부는 서버가 정한다.

local HudModel = require(script.Parent.HudModel)
local Theme = require(script.Parent.Theme)

type Row = { Frame: Frame, Title: TextLabel, Effect: TextLabel, Buy: TextButton }
export type View = { Panel: Frame, Rows: { [string]: Row }, Close: TextButton }

local ShopView = {}

local ROW_HEIGHT = 64

function ShopView.new(gui: ScreenGui, onBuy: (axis: string) -> ()): View
	local panel = Theme.panel("Shop")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(460, 60 + ROW_HEIGHT * #HudModel.AXES + 16)
	panel.Visible = false
	Theme.padding(panel, 16)
	panel.Parent = gui

	local title = Theme.label("Title", HudModel.Text.Shop, 24, Theme.ACCENT)
	title.Size = UDim2.new(1, -60, 0, 36)
	title.Parent = panel

	local close = Theme.button("Close", HudModel.Text.Close)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, 0, 0, -4)
	close.Size = UDim2.fromOffset(Theme.MIN_TOUCH, Theme.MIN_TOUCH)
	close.Parent = panel

	local rows: { [string]: Row } = {}
	for index, axis in HudModel.AXES do
		local frame = Instance.new("Frame")
		frame.Name = axis
		frame.BackgroundTransparency = 1
		frame.Position = UDim2.fromOffset(0, 44 + (index - 1) * ROW_HEIGHT)
		frame.Size = UDim2.new(1, 0, 0, ROW_HEIGHT - 8)
		frame.Parent = panel

		local rowTitle = Theme.label("Title", axis, 18)
		rowTitle.Size = UDim2.new(1, -140, 0, 24)
		rowTitle.Parent = frame
		local effect = Theme.label("Effect", "", 14, Theme.TEXT_DIM)
		effect.Font = Theme.FONT_BODY
		effect.Position = UDim2.fromOffset(0, 26)
		effect.Size = UDim2.new(1, -140, 0, 20)
		effect.Parent = frame

		local buy = Theme.button("Buy", HudModel.Text.Buy)
		buy.AnchorPoint = Vector2.new(1, 0.5)
		buy.Position = UDim2.fromScale(1, 0.5)
		buy.Size = UDim2.fromOffset(130, Theme.MIN_TOUCH)
		buy.TextSize = 15
		buy.Parent = frame
		buy.Activated:Connect(function()
			onBuy(axis)
		end)

		rows[axis] = { Frame = frame, Title = rowTitle, Effect = effect, Buy = buy }
	end

	close.Activated:Connect(function()
		panel.Visible = false
	end)
	return { Panel = panel, Rows = rows, Close = close }
end

function ShopView.update(view: View, shop: { HudModel.ShopRow })
	for _, item in shop do
		local row = view.Rows[item.Axis]
		if row then
			row.Title.Text = `{item.Label}  Lv {item.Level}/{item.MaxLevel}`
			row.Effect.Text = item.EffectText
			row.Buy.Text = item.CostText
			-- 표시만 바꾼다. 잔액이 모자라도 눌리면 서버가 거부하고 알림이 뜬다.
			row.Buy.BackgroundColor3 = if item.CanBuy then Theme.ACCENT else Theme.ACCENT_DIM
			row.Buy.Active = not item.IsMax
			row.Buy.AutoButtonColor = item.CanBuy
		end
	end
end

function ShopView.toggle(view: View)
	view.Panel.Visible = not view.Panel.Visible
end

return ShopView
