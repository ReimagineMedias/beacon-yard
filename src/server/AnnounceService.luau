--!strict
-- TextChatService owns the chat window. DisplaySystemMessage is
-- client-only, so the server asks every client to write the line on
-- RBXGeneral. It is not a player speaking.
-- https://create.roblox.com/docs/en-us/chat/in-experience-text-chat

local TextChatService = game:GetService("TextChatService")

local AnnounceService = {}
AnnounceService.deps = {}

local function remotesFolder(): Folder?
	local folder = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
	if folder ~= nil and folder:IsA("Folder") then
		return folder
	end
	return nil
end

local CHANNEL_TIMEOUT = 5

local general: TextChannel? = nil
local looked = false
local warnedMissing = false
local warnedSend = false

local function warnMissing()
	if warnedMissing then
		return
	end
	warnedMissing = true
	warn("AnnounceService: RBXGeneral is missing, so system messages were skipped.")
end

local function textChannel(instance: Instance?): TextChannel?
	if instance ~= nil and instance:IsA("TextChannel") then
		return instance
	end
	return nil
end

local function resolve(): TextChannel?
	local deadline = os.clock() + CHANNEL_TIMEOUT
	local channels = TextChatService:FindFirstChild("TextChannels")
	if channels == nil then
		channels = TextChatService:WaitForChild("TextChannels", math.max(0, deadline - os.clock()))
	end
	if channels == nil then
		return nil
	end
	local found = channels:FindFirstChild("RBXGeneral")
	if found == nil then
		found = channels:WaitForChild("RBXGeneral", math.max(0, deadline - os.clock()))
	end
	return textChannel(found)
end

local function channel(): TextChannel?
	if general ~= nil and general.Parent ~= nil then
		return general
	end
	general = nil
	if not looked then
		looked = true
		general = resolve()
		return general
	end
	local channels = TextChatService:FindFirstChild("TextChannels")
	if channels == nil then
		return nil
	end
	general = textChannel(channels:FindFirstChild("RBXGeneral"))
	return general
end

function AnnounceService.start()
	pcall(function()
		if TextChatService.ChatVersion ~= Enum.ChatVersion.TextChatService then
			TextChatService.ChatVersion = Enum.ChatVersion.TextChatService
		end
	end)
	if channel() == nil then
		warnMissing()
	end
end

function AnnounceService.say(text: string)
	local folder = remotesFolder()
	local feedback = if folder then folder:FindFirstChild("Feedback") else nil
	if feedback ~= nil and feedback:IsA("RemoteEvent") then
		feedback:FireAllClients("announce", text)
		return
	end
	if not warnedSend then
		warnedSend = true
		warn("AnnounceService: Feedback remote is missing, so the chat line was skipped.")
	end
end

return AnnounceService
