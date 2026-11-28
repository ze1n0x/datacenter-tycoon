--[[
	Remotes : création (serveur) et accès (client) aux RemoteEvent / RemoteFunction.
	  Request (RemoteFunction) : le client envoie (action, payload) ; le serveur valide et répond {ok, err, data}.
	  Sync    (RemoteEvent)    : instantané complet du datacenter consulté.
	  Sim     (RemoteEvent)    : résumé de simulation toutes les secondes.
	  Notify  (RemoteEvent)    : toasts / alertes.
	Le client ne décide JAMAIS : il demande, le serveur valide.
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = {}

local FOLDER_NAME = "DCTRemotes"
local EVENTS = { "Sync", "Sim", "Notify", "Leaderboard" }

local function folder()
	if RunService:IsServer() then
		local f = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if not f then
			f = Instance.new("Folder")
			f.Name = FOLDER_NAME
			f.Parent = ReplicatedStorage
			local rf = Instance.new("RemoteFunction")
			rf.Name = "Request"
			rf.Parent = f
			for _, name in ipairs(EVENTS) do
				local re = Instance.new("RemoteEvent")
				re.Name = name
				re.Parent = f
			end
		end
		return f
	end
	return ReplicatedStorage:WaitForChild(FOLDER_NAME)
end

function Remotes.get(name)
	return folder():WaitForChild(name)
end

-- À appeler au démarrage du serveur pour créer les remotes avant les clients
function Remotes.init()
	folder()
end

return Remotes
