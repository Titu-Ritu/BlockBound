-- Music: background music for the lobby and for the levels. Each track loops; going
-- between the lobby and a level crossfades from one to the other, and each picks up
-- where it left off. Set the tracks in Config (LOBBY_MUSIC_ID / LEVEL_MUSIC_ID).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local player = Players.LocalPlayer

local function makeTrack(name, id, volume)
	if (id or 0) == 0 then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = "rbxassetid://" .. tostring(id)
	sound.Looped = true
	sound.Volume = 0
	sound.Parent = SoundService
	return { sound = sound, volume = volume, fade = nil }
end

local tracks = {
	lobby = makeTrack("LobbyMusic", Config.LOBBY_MUSIC_ID, Config.LOBBY_MUSIC_VOLUME or 0.35),
	level = makeTrack("LevelMusic", Config.LEVEL_MUSIC_ID, Config.LEVEL_MUSIC_VOLUME or 0.3),
}

local function fadeIn(tr)
	if tr.fade then
		tr.fade:Cancel()
	end
	if not tr.sound.IsPlaying then
		tr.sound:Resume()
		if not tr.sound.IsPlaying then
			tr.sound:Play()
		end
	end
	tr.fade = TweenService:Create(tr.sound, TweenInfo.new(1.2), { Volume = tr.volume })
	tr.fade:Play()
end

local function fadeOut(tr)
	if tr.fade then
		tr.fade:Cancel()
	end
	local fade = TweenService:Create(tr.sound, TweenInfo.new(0.8), { Volume = 0 })
	tr.fade = fade
	fade:Play()
	fade.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed and tr.fade == fade then
			tr.sound:Pause() -- resumes from here next time
		end
	end)
end

local function refresh()
	local want = (player:GetAttribute("InLevel") or 0) == 0 and "lobby" or "level"
	for name, tr in tracks do
		if name == want then
			fadeIn(tr)
		else
			fadeOut(tr)
		end
	end
end
player:GetAttributeChangedSignal("InLevel"):Connect(refresh)
refresh()
