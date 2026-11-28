--[[
	Net : accès réseau côté client.
	request(action, payload) -> ok, donnée | message d'erreur (bloquant : à appeler dans task.spawn).
	Le serveur valide tout ; le client ne fait qu'afficher le résultat.
]]

local Remotes = require(script.Parent.Parent.Remotes)
local Store = require(script.Parent.Store)

local Net = {}

local requestRemote

function Net.start()
	requestRemote = Remotes.get("Request")
	Remotes.get("Sync").OnClientEvent:Connect(function(snap)
		Store.setSnapshot(snap)
	end)
	Remotes.get("Sim").OnClientEvent:Connect(function(sim)
		Store.setSim(sim)
	end)
	Remotes.get("Notify").OnClientEvent:Connect(function(n)
		Store.toast(n.text, n.kind)
	end)
	Remotes.get("Leaderboard").OnClientEvent:Connect(function(lb)
		Store.setLeaderboard(lb)
	end)
	-- Le serveur envoie l'état dès que le chargement est terminé ; on redemande au cas où le client serait en retard
	task.spawn(function()
		local tries = 0
		while not Store.state and tries < 60 do
			Net.request("sync.request")
			tries += 1
			task.wait(2)
		end
	end)
end

function Net.request(action, payload)
	if not requestRemote then
		return false, "Réseau non initialisé"
	end
	local ok, res = pcall(function()
		return requestRemote:InvokeServer(action, payload)
	end)
	if not ok or type(res) ~= "table" then
		return false, "Erreur réseau"
	end
	if res.ok then
		return true, res.data
	end
	return false, res.err or "Refusé"
end

-- Variante qui affiche un toast en cas d'erreur
function Net.act(action, payload, successText)
	local ok, data = Net.request(action, payload)
	if not ok then
		Store.toast(tostring(data), "error")
	elseif successText then
		Store.toast(successText, "ok")
	end
	return ok, data
end

return Net
