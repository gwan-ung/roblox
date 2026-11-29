--!strict

-- 상점 창의 Passes 구역 (.claude/harness/plan.md Sprint 12 D-S12-8, spec R4). 업그레이드 줄 아래에 붙인다.
-- 상태나 통신은 갖지 않는다. Buy를 누르면 onBuy(이름)를 부르고, 구매 창은 호출자가 Roblox에 연다.
-- 소유 여부와 가격은 호출자가 update로 넘긴다(소유는 서버가 단 플레이어 속성, 가격은 Roblox 상품 정보).

local Theme = require(script.Parent.Theme)

export type Entry = { Key: string, Name: string, Description: string }
type Row = { Title: TextLabel, Buy: TextButton }
export type View = { Rows: { [string]: Row } }

local PassShopView = {}

PassShopView.Text = table.freeze({ Header = "Passes", Buy = "Buy", Owned = "Owned" })

local ROW_HEIGHT = 64
local HEADER_HEIGHT = 32

-- entries가 비어 있으면(등록된 패스 없음) 아무것도 붙이지 않는다.
function PassShopView.attach(panel: Frame, entries: { Entry }, onBuy: (key: string) -> ()): View
	local view: View = { Rows = {} }
	if #entries == 0 then
		return view
	end
	local top = panel.Size.Y.Offset - 16 -- 업그레이드 줄이 끝나는 곳(ShopView 아래 여백 16)
	panel.Size =
		UDim2.fromOffset(panel.Size.X.Offset, top + HEADER_HEIGHT + ROW_HEIGHT * #entries + 16)

	local header = Theme.label("PassesHeader", PassShopView.Text.Header, 20, Theme.ACCENT)
	header.Position = UDim2.fromOffset(0, top - 16)
	header.Size = UDim2.new(1, 0, 0, HEADER_HEIGHT)
	header.Parent = panel

	for index, entry in entries do
		local frame = Instance.new("Frame")
		frame.Name = `Pass{entry.Key}`
		frame.BackgroundTransparency = 1
		frame.Position = UDim2.fromOffset(0, top - 16 + HEADER_HEIGHT + (index - 1) * ROW_HEIGHT)
		frame.Size = UDim2.new(1, 0, 0, ROW_HEIGHT - 8)
		frame.Parent = panel

		local title = Theme.label("Title", entry.Name, 18)
		title.Size = UDim2.new(1, -140, 0, 24)
		Theme.fitText(title, 18) -- 좁은 화면에서만 줄어든다 (Sprint 14)
		title.Parent = frame
		local description = Theme.label("Effect", entry.Description, 14, Theme.TEXT_DIM)
		description.Font = Theme.FONT_BODY
		description.Position = UDim2.fromOffset(0, 26)
		description.Size = UDim2.new(1, -140, 0, 20)
		Theme.fitText(description, 14)
		description.Parent = frame

		local buy = Theme.button("Buy", PassShopView.Text.Buy)
		buy.AnchorPoint = Vector2.new(1, 0.5)
		buy.Position = UDim2.fromScale(1, 0.5)
		buy.Size = UDim2.fromOffset(130, Theme.MIN_TOUCH)
		buy.TextSize = 15
		buy.Parent = frame
		local key = entry.Key
		buy.Activated:Connect(function()
			if buy.Active then
				onBuy(key)
			end
		end)
		view.Rows[key] = { Title = title, Buy = buy }
	end
	return view
end

-- states: 이름 → { Owned, Price(로벅스, 모르면 nil) }
function PassShopView.update(view: View, states: { [string]: { Owned: boolean, Price: number? } })
	for key, row in view.Rows do
		local state = states[key]
		local owned = state ~= nil and state.Owned
		row.Buy.Text = if owned
			then PassShopView.Text.Owned
			elseif state and state.Price then `R$ {state.Price}`
			else PassShopView.Text.Buy
		row.Buy.Active = not owned
		row.Buy.AutoButtonColor = not owned
		row.Buy.BackgroundColor3 = if owned then Theme.ACCENT_DIM else Theme.ACCENT
	end
end

return PassShopView
