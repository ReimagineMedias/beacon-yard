--!strict

-- Clients may fire remotes, but they must not create them. If each
-- client built its own events, a late joiner and the server would
-- disagree about what exists. The server makes one folder,
-- ReplicatedStorage.Remotes, and init is safe to call twice: the
-- second call reuses the same RemoteEvents.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local REMOTE_NAMES: { string } = {
	"RoundState",
	"Feedback",
	"ShopOpen",
	"ShopBuy",
	"Swing",
	"SetSetting",
	"State",
	"StateSync",
	"GrantCoins",
	"Upgrade",
	"ClaimQuest",
	"HitConfirm",
	"Offer",
	"SwingSeen",
	"ExchangeList",
	"ExchangeBuy",
}

-- UnreliableRemoteEvents: no ordering, no resend, at most 1000 bytes a
-- payload. Right for a stream where only the newest packet matters.
local UNRELIABLE_NAMES: { string } = { "DroneStream" }

type RemoteArg = string | number | boolean | Vector3 | nil

local Remotes = {}
Remotes.deps = {}

local cache: { [string]: RemoteEvent } = {}
local unreliable: { [string]: UnreliableRemoteEvent } = {}

local function remoteFolder(): Folder
	local existing = ReplicatedStorage:FindFirstChild("Remotes")
	if existing and existing:IsA("Folder") then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Remotes"
	folder.Parent = ReplicatedStorage
	return folder
end

function Remotes.init()
	local folder = remoteFolder()
	for _, name in REMOTE_NAMES do
		local child = folder:FindFirstChild(name)
		if child and child:IsA("RemoteEvent") then
			cache[name] = child
		else
			if child then
				child:Destroy()
			end
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
			cache[name] = remote
		end
	end
	for _, name in UNRELIABLE_NAMES do
		local child = folder:FindFirstChild(name)
		if child and child:IsA("UnreliableRemoteEvent") then
			unreliable[name] = child
		else
			if child then
				child:Destroy()
			end
			local remote = Instance.new("UnreliableRemoteEvent")
			remote.Name = name
			remote.Parent = folder
			unreliable[name] = remote
		end
	end
end

function Remotes.getUnreliable(name: string): UnreliableRemoteEvent
	local found = unreliable[name]
	if not found then
		Remotes.init()
		found = unreliable[name]
	end
	if not found then
		error("Unknown unreliable remote " .. name, 2)
	end
	return found
end

function Remotes.get(name: string): RemoteEvent
	local found = cache[name]
	if not found then
		Remotes.init()
		found = cache[name]
	end
	if not found then
		error("Unknown remote " .. name, 2)
	end
	return found
end

function Remotes.fireClient(name: string, player: Player, ...: RemoteArg)
	Remotes.get(name):FireClient(player, ...)
end

function Remotes.fireAll(name: string, ...: RemoteArg)
	Remotes.get(name):FireAllClients(...)
end

return Remotes
