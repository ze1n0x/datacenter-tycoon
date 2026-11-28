--[[
	Main : point d'entrée serveur. Orchestration uniquement : toute la logique est dans les modules.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local Registry = require(script.Parent.Core.Registry)
local Sync = require(script.Parent.Core.Sync)
local Router = require(script.Parent.Core.Router)
local Datacenter = require(script.Parent.Core.Datacenter)
local WorldBuilder = require(script.Parent.World.WorldBuilder)
local LeaderboardService = require(script.Parent.Systems.LeaderboardService)
local CosmeticSystem = require(script.Parent.Systems.CosmeticSystem)
local DataService = require(script.Parent.Persistence.DataService)

Remotes.init()
Sync.init()
WorldBuilder.build()
Router.start()
CosmeticSystem.start()
LeaderboardService.start()

-- Connexion / déconnexion des joueurs
local PlotService = require(script.Parent.World.PlotService)

local function onPlayerAdded(player)
	-- Le personnage peut apparaître avant la fin du chargement : on le replace devant sa parcelle
	player.CharacterAdded:Connect(function()
		task.wait(0.3)
		local home = Registry.get(player.UserId)
		if home then
			PlotService.teleport(player, home)
		end
	end)
	task.spawn(Datacenter.create, player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in ipairs(Players:GetPlayers()) do
	onPlayerAdded(p)
end

Players.PlayerRemoving:Connect(function(player)
	local dc = Registry.get(player.UserId)
	-- Retire le joueur de la vue d'un autre datacenter
	local viewed = Registry.view(player)
	if viewed then
		viewed.viewers[player] = nil
	end
	Registry.viewOf[player] = nil
	if dc then
		Datacenter.destroy(dc)
	end
end)

-- Boucle de simulation : un pas par seconde, un datacenter à la fois (réparti dans la seconde)
task.spawn(function()
	local last = os.clock()
	while true do
		task.wait(Config.TICK)
		local now = os.clock()
		local dt = math.min(now - last, 5) -- plafonne après un gel
		last = now
		for _, dc in ipairs(Registry.all()) do
			Datacenter.step(dc, dt)
		end
	end
end)

-- Diffusion des instantanés (anti-rebond)
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	for _, dc in pairs(Registry.byOwner) do
		Sync.flush(dc, now)
	end
end)

-- Fermeture du serveur : sauvegarde de tous les datacenters en parallèle
game:BindToClose(function()
	if RunService:IsStudio() then
		task.wait(0.5)
	end
	local pending = 0
	for _, dc in ipairs(Registry.all()) do
		pending += 1
		task.spawn(function()
			pcall(function()
				if dc.loadOk then
					DataService.save(dc.ownerId, dc.state, true)
				end
			end)
			pending -= 1
		end)
	end
	local t = os.clock()
	-- Attend aussi les sauvegardes déjà lancées par PlayerRemoving (le datacenter n'est alors plus dans le Registry)
	while (pending > 0 or DataService.pendingWrites() > 0) and os.clock() - t < 25 do
		task.wait(0.2)
	end
end)
