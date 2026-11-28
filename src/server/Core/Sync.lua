--[[
	Sync : envoi de l'état aux clients.
	  - Snapshot complet (structure : bâtiments, recherche...) quand quelque chose change (anti-rebond).
	  - Résumé de simulation toutes les secondes.
	  - Notifications (toasts).
	Le client reçoit une COPIE en lecture seule ; l'état réel reste sur le serveur.
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Util = require(Shared.Util)
local Permissions = require(script.Parent.Permissions)

local Sync = {}

local syncRemote, simRemote, notifyRemote

function Sync.init()
	Remotes.init()
	syncRemote = Remotes.get("Sync")
	simRemote = Remotes.get("Sim")
	notifyRemote = Remotes.get("Notify")
end

local function publicState(state)
	local copy = {}
	for k, v in pairs(state) do
		if k ~= "purchases" then
			copy[k] = v
		end
	end
	return Util.deepCopy(copy)
end

function Sync.snapshot(dc, player)
	return {
		ctx = {
			ownerId = dc.ownerId,
			ownerName = dc.ownerName,
			plotIndex = dc.plotIndex,
			role = Permissions.levelOf(player, dc),
			own = dc.ownerId == player.UserId,
		},
		state = publicState(dc.state),
		offers = dc.volatile.offers,
		candidates = dc.volatile.candidates,
		sim = dc.simPublic,
	}
end

function Sync.sendTo(player, dc)
	if syncRemote and player.Parent then
		syncRemote:FireClient(player, Sync.snapshot(dc, player))
	end
end

-- Marque le datacenter comme modifié ; la diffusion est regroupée (anti-rebond)
function Sync.mark(dc)
	dc.dirty = true
end

-- Appelé chaque Heartbeat par Main : diffuse les snapshots en attente
function Sync.flush(dc, now)
	if dc.dirty and now - (dc.lastSync or 0) >= Config.SYNC_DEBOUNCE then
		dc.dirty = false
		dc.lastSync = now
		for player in pairs(dc.viewers) do
			Sync.sendTo(player, dc)
		end
	end
end

function Sync.sendSim(dc)
	if not dc.simPublic then
		return
	end
	for player in pairs(dc.viewers) do
		if player.Parent then
			simRemote:FireClient(player, dc.simPublic)
		end
	end
end

-- kind : "info" | "ok" | "warn" | "error"
function Sync.toast(player, text, kind)
	if notifyRemote and player and player.Parent then
		notifyRemote:FireClient(player, { text = text, kind = kind or "info" })
	end
end

-- Notifie les joueurs ayant un rôle >= operator sur ce datacenter
function Sync.notifyDc(dc, text, kind)
	for player in pairs(dc.viewers) do
		if Permissions.levelOf(player, dc) >= 2 then
			Sync.toast(player, text, kind)
		end
	end
end

return Sync
