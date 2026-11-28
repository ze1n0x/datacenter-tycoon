--[[
	Permissions : rôles sur un datacenter.
	  1 viewer   : visiteur, lecture seule
	  2 operator : construire, installer le matériel, réparer, câbler
	  3 manager  : finances, recherche, employés, contrats, niveau, réglages
	  4 owner    : propriétaire (coopération, cosmétiques, achats)
	Un joueur coopérant agit sur le datacenter du propriétaire (pas sur le sien).
]]

local Permissions = {}

Permissions.LEVEL = { viewer = 1, operator = 2, manager = 3, owner = 4 }
Permissions.NAME = { "viewer", "operator", "manager", "owner" }

function Permissions.levelOf(player, dc)
	if player.UserId == dc.ownerId then
		return 4
	end
	local role = dc.state.coop[tostring(player.UserId)]
	if role and Permissions.LEVEL[role] then
		return Permissions.LEVEL[role]
	end
	return 1
end

function Permissions.can(player, dc, needed)
	return Permissions.levelOf(player, dc) >= needed
end

return Permissions
