--!strict

-- Sounds follow server events. Feedback says what happened; this plays
-- the matching 2D sound from the shared config. The toast kind may have
-- no sound. When the event includes text, that string is fired on a
-- client-only BindableEvent so the HUD can list it. The server does
-- not create that bindable.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
local typesModule = sharedFolder:WaitForChild("Types")
if not typesModule:IsA("ModuleScript") then
	error("Shared.Types is not a ModuleScript")
end
local Types = require(typesModule)

type FeedbackKind = Types.FeedbackKind

type SoundSet = {
	coin: string?,
	swing: string?,
	hit: string?,
	buy: string?,
	start: string?,
	hurt: string?,
	deny: string?,
	toast: string?,
}

type SoundConfig = {
	SOUNDS: SoundSet,
}

local SoundClient = {}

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

local function loadSounds(): SoundSet
	local moduleScript = sharedFolder:WaitForChild("Config")
	if not moduleScript:IsA("ModuleScript") then
		error("Shared.Config is not a ModuleScript")
	end
	local loaded = require(moduleScript) :: SoundConfig
	if typeof(loaded.SOUNDS) ~= "table" then
		error("Shared.Config is missing SOUNDS")
	end
	return loaded.SOUNDS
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

local function soundId(sounds: SoundSet, kind: FeedbackKind): string?
	local id: string? = nil
	if kind == "coin" then
		id = sounds.coin
	elseif kind == "swing" then
		id = sounds.swing
	elseif kind == "hit" then
		id = sounds.hit
	elseif kind == "buy" then
		id = sounds.buy
	elseif kind == "start" then
		id = sounds.start
	elseif kind == "hurt" then
		id = sounds.hurt
	elseif kind == "deny" then
		id = sounds.deny
	elseif kind == "toast" or kind == "announce" then
		id = sounds.toast
	end
	if typeof(id) ~= "string" or id == "" then
		return nil
	end
	return id
end

local function playFlat(soundIdValue: string, kind: FeedbackKind)
	local sound = Instance.new("Sound")
	sound.Name = kind
	sound.SoundId = soundIdValue
	sound.Volume = 0.7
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
	local sounds = loadSounds()
	local feedback = remoteEvent("Feedback")
	local toast = toastBindable()

	feedback.OnClientEvent:Connect(function(...: unknown)
		local values: { unknown } = { ... }
		local kind = parseKind(values[1])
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

		local id = soundId(sounds, kind)
		if id ~= nil then
			playFlat(id, kind)
		end
	end)
end

return SoundClient
