--!strict

-- Sounds follow server events. Feedback says what happened; this plays
-- the matching 2D sound from the shared config. Every sound goes through
-- one SoundGroup, Effects, so a single volume controls all of them. Each
-- kind has its own base pitch, and every play nudges that pitch a little
-- (Config.SFX_PITCH_SPREAD) so ten coins in a row do not sound like a
-- loop. A confirmed hit plays two layers (m16): the body thump (the "hit"
-- sound) and a metal clang on top, each with its own pitch jitter. The toast
-- kind may have no sound. When the event includes text,
-- that string is fired on a client-only BindableEvent so the HUD can list
-- it. The server does not create that bindable.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
local Types = require(sharedFolder:WaitForChild("Types"))
local FeelRules = require(sharedFolder:WaitForChild("FeelRules"))

type FeedbackKind = Types.FeedbackKind

type SoundSpec = {
	file: string,
	pitch: number,
	volume: number,
}

type SoundSet = { [string]: SoundSpec }

type SoundConfig = {
	SOUNDS: SoundSet,
	SFX_VOLUME: number,
	SFX_PITCH_SPREAD: number,
}

local SoundClient = {}

local random = Random.new()

local function toastBindable(): BindableEvent
	local folder = ReplicatedStorage:FindFirstChild("ClientBindables")
	if folder == nil then
		local created = Instance.new("Folder")
		created.Name = "ClientBindables"
		created.Parent = ReplicatedStorage
		folder = created
	end

	local existing = folder:FindFirstChild("Toast")
	if existing ~= nil then
		if existing:IsA("BindableEvent") then
			return existing
		end
		existing:Destroy()
	end

	local created = Instance.new("BindableEvent")
	created.Name = "Toast"
	created.Parent = folder
	return created
end

local function remoteEvent(name: string): RemoteEvent
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	local child = folder:WaitForChild(name)
	if not child:IsA("RemoteEvent") then
		error(name .. " is not a RemoteEvent")
	end
	return child
end

local function loadConfig(): SoundConfig
	local moduleScript = sharedFolder:WaitForChild("Config")
	if not moduleScript:IsA("ModuleScript") then
		error("Shared.Config is not a ModuleScript")
	end
	local loaded = require(moduleScript) :: SoundConfig
	if typeof(loaded.SOUNDS) ~= "table" then
		error("Shared.Config is missing SOUNDS")
	end
	return loaded
end

local function parseKind(value: unknown): FeedbackKind?
	if value == "coin" then
		return "coin"
	elseif value == "swing" then
		return "swing"
	elseif value == "hit" then
		return "hit"
	elseif value == "buy" then
		return "buy"
	elseif value == "start" then
		return "start"
	elseif value == "hurt" then
		return "hurt"
	elseif value == "deny" then
		return "deny"
	elseif value == "toast" then
		return "toast"
	elseif value == "announce" then
		return "announce"
	end
	return nil
end

local function effectsGroup(volume: number): SoundGroup
	local existing = SoundService:FindFirstChild("Effects")
	if existing ~= nil and existing:IsA("SoundGroup") then
		return existing
	end
	local group = Instance.new("SoundGroup")
	group.Name = "Effects"
	group.Volume = volume
	group.Parent = SoundService
	return group
end

local function playFlat(spec: SoundSpec, name: string, group: SoundGroup, spread: number)
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = spec.file
	sound.Volume = spec.volume
	sound.PlaybackSpeed = FeelRules.jitterPitch(spec.pitch, spread, random:NextNumber())
	sound.SoundGroup = group
	sound.Looped = false
	sound.Parent = SoundService
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
	task.delay(12, function()
		if sound.Parent ~= nil then
			sound:Destroy()
		end
	end)
end

function SoundClient.start()
	local config = loadConfig()
	local group = effectsGroup(config.SFX_VOLUME)
	local feedback = remoteEvent("Feedback")
	local toast = toastBindable()

	feedback.OnClientEvent:Connect(function(...: unknown)
		local values: { unknown } = { ... }
		local kind: FeedbackKind? = parseKind(values[1])
		if kind == nil then
			return
		end

		local text = values[2]
		if kind == "announce" and typeof(text) == "string" and text ~= "" then
			local textChat = game:GetService("TextChatService")
			local channels = textChat:FindFirstChild("TextChannels")
			local general = if channels then channels:FindFirstChild("RBXGeneral") else nil
			if general ~= nil and general:IsA("TextChannel") then
				pcall(function()
					general:DisplaySystemMessage(text)
				end)
			end
		elseif typeof(text) == "string" and text ~= "" then
			toast:Fire(text)
		end

		local spec = config.SOUNDS[kind]
		if typeof(spec) == "table" and typeof(spec.file) == "string" and spec.file ~= "" then
			playFlat(spec, kind, group, config.SFX_PITCH_SPREAD)
		end
		-- The metal layer of a confirmed hit; the server only sends "hit" for one.
		local clang = config.SOUNDS.clang
		if kind == "hit" and typeof(clang) == "table" and clang.file ~= "" then
			playFlat(clang, "clang", group, config.SFX_PITCH_SPREAD)
		end
	end)
end

return SoundClient
