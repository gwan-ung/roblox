--!strict

-- 배경 음악 (.claude/harness/plan.md Sprint 15 D-S15-3·4·6, spec S1~S3·S6). 이 플레이어 화면에서만 재생한다.
-- 0.25초마다 지금 곳(Ambience.place: 구역 이름 또는 BonusIsland)을 보고 AudioModel.trackFor로 곡을 정한다.
-- 곡이 바뀌면 Audio.Fade초 동안 이전 곡은 줄고 새 곡은 커진다(크로스페이드). 곡마다 Sound는 한 번만 만든다.
-- ♪ 버튼(Shop 버튼 왼쪽)으로 이번 접속 동안 끄고 켠다. 음악 번호가 하나도 없으면 아무것도 만들지 않는다.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArtConfig = require(Shared:WaitForChild("Config"):WaitForChild("ArtConfig"))
local Audio = require(Shared:WaitForChild("Config"):WaitForChild("Audio"))
local Balance = require(Shared:WaitForChild("Config"):WaitForChild("Balance"))
local WorldLayout = require(Shared:WaitForChild("Config"):WaitForChild("WorldLayout"))

local Ambience = require(script.Parent.Parent.UI.Ambience)
local AudioModel = require(script.Parent.Parent.UI.AudioModel)
local HudController = require(script.Parent.HudController)
local HudLayout = require(script.Parent.Parent.UI.HudLayout)
local Theme = require(script.Parent.Parent.UI.Theme)

local CHECK_SECONDS = 0.25
local NOTE = "♪" -- 꺼지면 버튼을 흐리게 한다(글자 투명도·바탕색)

local MusicController = {}

local enabled = true
local place: string? = nil
local zone: string? = nil -- 보너스 섬에 들어가기 전 마지막 구역
local current = 0 -- 지금 커지고 있거나 나오는 곡 번호(0이면 없음)
local tracks: { [number]: Sound } = {}
local failed: { [number]: boolean } = {}
local fades: { [Sound]: Tween } = {}

local function fade(sound: Sound, volume: number, onDone: (() -> ())?)
	local running = fades[sound]
	if running then
		running:Cancel()
	end
	local tween = TweenService:Create(
		sound,
		TweenInfo.new(Audio.Fade, Enum.EasingStyle.Linear),
		{ Volume = volume }
	)
	fades[sound] = tween
	tween.Completed:Connect(function(state: Enum.PlaybackState)
		if state == Enum.PlaybackState.Completed and fades[sound] == tween then
			fades[sound] = nil
			if onDone then
				onDone()
			end
		end
	end)
	tween:Play()
end

-- 곡 번호의 Sound(처음이면 만들고 불러오기를 확인한다). 불러오기에 실패한 번호는 다시 쓰지 않는다 (spec S6)
local function track(id: number): Sound?
	if failed[id] then
		return nil
	end
	local existing = tracks[id]
	if existing then
		return existing
	end
	local url = AudioModel.soundUrl(id, nil)
	if url == nil then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.Name = `Music{id}`
	sound.SoundId = url
	sound.Looped = true
	sound.Volume = 0
	sound.Parent = SoundService
	tracks[id] = sound
	task.spawn(function()
		local ok, err = pcall(function()
			ContentProvider:PreloadAsync(
				{ sound },
				function(_asset: string, status: Enum.AssetFetchStatus)
					if status == Enum.AssetFetchStatus.Failure then
						failed[id] = true
					end
				end
			)
		end)
		if not ok then
			failed[id] = true
			warn(`[Audio] failed to load music {id}: {err}`)
		elseif failed[id] then
			warn(`[Audio] failed to load music {id}`)
		end
		if failed[id] then
			sound:Stop()
			if current == id then
				current = 0
			end
		end
	end)
	return sound
end

-- 곡을 바꾼다: 이전 곡은 줄여서 멈추고, 새 곡은 0에서 MusicVolume까지 키운다
local function switch(id: number)
	local previous = tracks[current]
	if previous then
		fade(previous, 0, function()
			previous:Pause()
		end)
	end
	current = id
	local nextSound = if id > 0 then track(id) else nil
	if nextSound then
		if not nextSound.IsPlaying then
			if nextSound.TimePosition > 0 then
				nextSound:Resume()
			else
				nextSound:Play()
			end
		end
		fade(nextSound, Audio.MusicVolume)
	end
end

local function rootPosition(): Vector3?
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function check()
	local position = rootPosition()
	local at = if position then { X = position.X, Y = position.Y, Z = position.Z } else nil
	place = Ambience.place(WorldLayout, at, place, ArtConfig.DefaultPlace)
	if place ~= AudioModel.BONUS_PLACE then
		zone = place
	end
	local wanted = if enabled then AudioModel.trackFor(Audio, place, zone, Balance.StartZone) else 0
	if failed[wanted] then
		wanted = 0
	end
	if wanted ~= current then
		switch(wanted)
	end
end

local function makeButton(shopButton: GuiObject): TextButton
	local music = HudLayout.SHOP.Music
	local button = Theme.button("Music", NOTE)
	button.AnchorPoint = Vector2.new(1, 0.5)
	button.Position = UDim2.new(0, -music.Gap, 0.5, 0) -- Shop 버튼 왼쪽, 함께 움직인다
	button.Size = UDim2.fromOffset(music.Width, music.Width)
	button.TextSize = 20
	button.Parent = shopButton
	return button
end

function MusicController.Init() end

function MusicController.Start()
	if not AudioModel.hasMusic(Audio) then
		return -- 음악 번호가 없으면 ♪도 소리도 없다 (spec S3)
	end
	local button = makeButton(HudController.views().ShopButton)
	button.Activated:Connect(function()
		enabled = not enabled
		button.TextTransparency = if enabled then 0 else 0.55
		button.BackgroundColor3 = if enabled then Theme.ACCENT else Theme.ACCENT_DIM
		check()
	end)
	task.spawn(function()
		while true do
			check()
			task.wait(CHECK_SECONDS)
		end
	end)
end

return MusicController
