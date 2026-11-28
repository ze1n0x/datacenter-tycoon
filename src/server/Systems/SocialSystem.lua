--[[
	SocialSystem : visites, retour à sa parcelle, gestion coopérative (rôles partagés).
	Un joueur "coopérant" agit sur le datacenter du propriétaire selon son rôle :
	  viewer (lecture), operator (construction/matériel), manager (finances, recherche, employés).
	Le propriétaire doit être présent sur ce serveur Roblox pour que son datacenter soit simulé.
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Permissions = require(script.Parent.Parent.Core.Permissions)
local Registry = require(script.Parent.Parent.Core.Registry)
local Sync = require(script.Parent.Parent.Core.Sync)
local PlotService = require(script.Parent.Parent.World.PlotService)

local SocialSystem = {}

local MAX_COOP = 8

function SocialSystem.visit(player, p)
	local ownerId = type(p) == "table" and p.ownerId
	if type(ownerId) ~= "number" then
		return false, "Joueur invalide"
	end
	local dc = Registry.get(ownerId)
	if not dc then
		return false, "Ce joueur n'est pas sur ce serveur"
	end
	if dc.ownerId ~= player.UserId and not dc.state.settings.publicVisits and Permissions.levelOf(player, dc) < 2 then
		return false, "Ce datacenter est privé"
	end
	Registry.setView(player, dc)
	PlotService.teleport(player, dc)
	Sync.sendTo(player, dc)
	return true
end

function SocialSystem.home(player)
	local dc = Registry.get(player.UserId)
	if not dc then
		return false, "Datacenter introuvable"
	end
	Registry.setView(player, dc)
	PlotService.teleport(player, dc)
	Sync.sendTo(player, dc)
	return true
end

-- Liste des datacenters visitables sur ce serveur
function SocialSystem.list(player)
	local out = {}
	for _, dc in pairs(Registry.byOwner) do
		local visitable = dc.ownerId == player.UserId or dc.state.settings.publicVisits or Permissions.levelOf(player, dc) >= 2
		table.insert(out, {
			ownerId = dc.ownerId,
			name = dc.ownerName,
			tier = dc.state.tier,
			rep = dc.state.rep,
			netWorth = dc.simPublic and dc.simPublic.netWorth or 0,
			role = Permissions.NAME[Permissions.levelOf(player, dc)],
			visitable = visitable,
		})
	end
	table.sort(out, function(a, b)
		return a.netWorth > b.netWorth
	end)
	return true, out
end

function SocialSystem.setCoop(dc, p)
	if type(p) ~= "table" or type(p.userId) ~= "number" or p.userId ~= math.floor(p.userId) or p.userId <= 0 then
		return false, "Joueur invalide"
	end
	if p.userId == dc.ownerId then
		return false, "Vous êtes déjà propriétaire"
	end
	if p.role ~= "viewer" and p.role ~= "operator" and p.role ~= "manager" then
		return false, "Rôle invalide"
	end
	local key = tostring(p.userId)
	local count = 0
	for _ in pairs(dc.state.coop) do
		count += 1
	end
	if not dc.state.coop[key] and count >= MAX_COOP then
		return false, "Nombre maximal de coopérants atteint"
	end
	dc.state.coop[key] = p.role
	Sync.mark(dc)
	local target = Players:GetPlayerByUserId(p.userId)
	if target then
		Sync.toast(target, dc.ownerName .. " vous a donné le rôle « " .. p.role .. " » dans son datacenter.", "info")
		-- Le rôle a changé : renvoie l'instantané si le joueur regarde ce datacenter
		if Registry.view(target) == dc then
			Sync.sendTo(target, dc)
		end
	end
	return true
end

function SocialSystem.removeCoop(dc, p)
	if type(p) ~= "table" or type(p.userId) ~= "number" then
		return false, "Joueur invalide"
	end
	dc.state.coop[tostring(p.userId)] = nil
	Sync.mark(dc)
	local target = Players:GetPlayerByUserId(p.userId)
	if target and Registry.view(target) == dc then
		Sync.sendTo(target, dc)
	end
	return true
end

return SocialSystem
