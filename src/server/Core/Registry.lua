--[[
	Registry : table des datacenters actifs sur ce serveur et vue courante de chaque joueur.
	dc = {
	  ownerId, ownerName, state, plotIndex,
	  sim (volatile), volatile (offres, candidats), repairs, viewers = {[player]=true},
	  models, ...
	}
]]

local Registry = {}

Registry.byOwner = {} -- userId -> dc
Registry.viewOf = {} -- Player -> dc

function Registry.get(userId)
	return Registry.byOwner[userId]
end

function Registry.set(userId, dc)
	Registry.byOwner[userId] = dc
end

function Registry.remove(userId)
	Registry.byOwner[userId] = nil
end

function Registry.all()
	local list = {}
	for _, dc in pairs(Registry.byOwner) do
		table.insert(list, dc)
	end
	return list
end

-- Change la vue d'un joueur (son propre datacenter ou celui d'un autre)
function Registry.setView(player, dc)
	local old = Registry.viewOf[player]
	if old then
		old.viewers[player] = nil
	end
	Registry.viewOf[player] = dc
	if dc then
		dc.viewers[player] = true
	end
end

function Registry.view(player)
	return Registry.viewOf[player]
end

return Registry
