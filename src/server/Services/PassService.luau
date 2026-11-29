--!strict

-- 게임패스 소유 확인 (.claude/harness/plan.md Sprint 12 D-S12-3·4·5, spec R3·R6·R7).
-- 서버가 Roblox에 직접 묻는다(접속 때 UserOwnsGamePassAsync). 확인이 실패하면 "없음"으로 두고 RETRY_SECONDS 뒤 한 번 더 묻는다.
-- 구매가 끝나면 Roblox가 서버에 알리는 PromptGamePassPurchaseFinished(purchased = true)로 바로 적용한다.
-- 소유하면 플레이어 속성(Passes.Attribute)을 true로 단다. 속성은 모두에게 복제되어 화면(가방 상한·별빛 그물)이 쓴다.
-- 클라이언트가 보낸 값은 쓰지 않는다. 번호가 0인 패스(미등록)는 확인하지 않고 효과도 없다.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Earnings = require(ReplicatedStorage.Shared.Util.Earnings)
local Passes = require(ReplicatedStorage.Shared.Config.Passes)

local RETRY_SECONDS = 30

local PassService = {}

local owned: { [Player]: { [string]: boolean } } = {}

local function grant(player: Player, name: string)
	if player.Parent == nil then
		return
	end
	owned[player] = owned[player] or {}
	owned[player][name] = true
	player:SetAttribute((Passes.Attribute :: any)[name], true)
end

-- 이 플레이어가 이 패스를 가졌는가(서버 기억). 등록되지 않은 패스는 항상 false.
function PassService.owns(player: Player, name: string): boolean
	local pass = (Passes :: any)[name]
	return Earnings.enabled(pass) and owned[player] ~= nil and owned[player][name] == true
end

-- 휘두르기 판정에 넘길 가방 추가 칸 (큰 가방)
function PassService.bagBonus(player: Player): number
	return Earnings.bagBonus(Passes, PassService.owns(player, "BigBag"))
end

-- 한 패스를 확인한다. 실패하면 retry가 true일 때 한 번 더 확인한다.
local function check(player: Player, name: string, retry: boolean)
	local pass = (Passes :: any)[name]
	if not Earnings.enabled(pass) or player.Parent == nil then
		return
	end
	local ok, result = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.Id)
	end)
	if not ok then
		warn(`[PassService] ownership check failed userId={player.UserId} pass={name}: {result}`)
		if retry then
			task.delay(RETRY_SECONDS, check, player, name, false)
		end
		return
	end
	if result == true then
		grant(player, name)
	end
end

local function nameFor(passId: number): string?
	for _, name in Passes.Order do
		local pass = (Passes :: any)[name]
		if Earnings.enabled(pass) and pass.Id == passId then
			return name
		end
	end
	return nil
end

function PassService.Init() end

function PassService.Start()
	local function onPlayerAdded(player: Player)
		owned[player] = owned[player] or {}
		for _, name in Passes.Order do
			task.spawn(check, player, name, true)
		end
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		owned[player] = nil
	end)
	-- Roblox가 서버에 보내는 구매 결과다(클라이언트 값이 아니다). 산 패스는 바로 적용한다.
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(
		function(player: Player, passId: number, purchased: boolean)
			local name = nameFor(passId)
			if purchased and name then
				grant(player, name)
			end
		end
	)
end

return PassService
