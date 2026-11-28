--[[
	Datacenter : cycle de vie d'un datacenter sur ce serveur (chargement, boucle de simulation,
	sauvegarde automatique, fermeture propre).
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local DataService = require(script.Parent.Parent.Persistence.DataService)
local Registry = require(script.Parent.Registry)
local Sync = require(script.Parent.Sync)
local Sim = require(script.Parent.Parent.Systems.Sim)
local ContractSystem = require(script.Parent.Parent.Systems.ContractSystem)
local EmployeeSystem = require(script.Parent.Parent.Systems.EmployeeSystem)
local CosmeticSystem = require(script.Parent.Parent.Systems.CosmeticSystem)
local Renderer = require(script.Parent.Parent.World.Renderer)
local PlotService = require(script.Parent.Parent.World.PlotService)
local NpcService = require(script.Parent.Parent.World.NpcService)

local Datacenter = {}

-- Crée (et charge) le datacenter d'un joueur. Bloquant pendant le chargement.
function Datacenter.create(player)
	local state, isNew, ok = DataService.load(player.UserId)
	if not player.Parent then
		-- Le joueur est parti pendant le chargement
		DataService.save(player.UserId, state, true)
		DataService.forget(player.UserId)
		return nil
	end
	local index = PlotService.claim(player.UserId)
	if not index then
		Sync.toast(player, "Serveur plein : plus de parcelle disponible.", "error")
		DataService.save(player.UserId, state, true)
		DataService.forget(player.UserId)
		return nil
	end
	local dc = {
		ownerId = player.UserId,
		ownerName = player.DisplayName,
		owner = player,
		state = state,
		plotIndex = index,
		sim = Sim.newRuntime(),
		simPublic = nil,
		volatile = { offers = {}, offersAt = -1e9, candidates = nil, candAt = -1e9 },
		repairs = {},
		viewers = {},
		status = {},
		statusNew = {},
		npcs = {},
		dirty = true,
		loadOk = ok,
		lastSave = os.clock(),
	}
	Registry.set(player.UserId, dc)
	Renderer.initPlot(dc)
	ContractSystem.refresh(dc, true)
	EmployeeSystem.refresh(dc, true)
	Sim.step(dc, 0.001) -- premier résumé pour que le client ait quelque chose à afficher
	Renderer.applyStatus(dc, Sim.diffStatus(dc))
	NpcService.sync(dc)

	player.RespawnLocation = dc.spawn
	Registry.setView(player, dc)
	Sync.sendTo(player, dc)
	if player.Character then
		PlotService.teleport(player, dc)
	end
	if not ok then
		Sync.toast(player, "Impossible de charger votre sauvegarde. Le jeu fonctionne en mode temporaire : rien ne sera sauvegardé.", "error")
	elseif isNew then
		Sync.toast(player, "Bienvenue ! Votre garage est prêt : observez le tableau de bord.", "ok")
	end
	task.spawn(CosmeticSystem.checkOwned, player)
	return dc
end

function Datacenter.save(dc, release)
	if not dc.loadOk then
		return false
	end
	return DataService.save(dc.ownerId, dc.state, release)
end

-- Sauvegarde, libère le verrou et supprime la parcelle
function Datacenter.destroy(dc)
	Registry.remove(dc.ownerId)
	-- Les visiteurs retournent chez eux
	for viewer in pairs(dc.viewers) do
		dc.viewers[viewer] = nil
		if viewer ~= dc.owner and viewer.Parent then
			local home = Registry.get(viewer.UserId)
			Registry.viewOf[viewer] = home
			if home then
				home.viewers[viewer] = true
				PlotService.teleport(viewer, home)
				Sync.sendTo(viewer, home)
			end
		end
	end
	Registry.viewOf[dc.owner] = nil
	if dc.loadOk then
		DataService.save(dc.ownerId, dc.state, true)
	end
	DataService.forget(dc.ownerId)
	NpcService.clear(dc)
	Renderer.destroy(dc)
	PlotService.release(dc.plotIndex)
end

-- Un pas de simulation pour un datacenter (protégé : une erreur ne bloque pas les autres)
function Datacenter.step(dc, dt)
	local ok, err = pcall(function()
		Sim.step(dc, dt)
		Renderer.applyStatus(dc, Sim.diffStatus(dc))
		EmployeeSystem.refresh(dc, false)
		NpcService.sync(dc)
		NpcService.step(dc)
		Sync.sendSim(dc)
	end)
	if not ok then
		warn("[Datacenter] erreur de simulation (" .. tostring(dc.ownerId) .. ") : " .. tostring(err))
	end
	if os.clock() - dc.lastSave >= Config.AUTOSAVE_INTERVAL then
		dc.lastSave = os.clock()
		task.spawn(Datacenter.save, dc, false)
	end
end

return Datacenter
