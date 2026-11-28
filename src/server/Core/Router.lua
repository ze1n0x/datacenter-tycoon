--[[
	Router : unique point d'entrée des requêtes client (RemoteFunction "Request").
	  - limitation de débit par joueur (seau à jetons)
	  - résolution du datacenter consulté et contrôle des permissions
	  - dispatch vers les systèmes ; ils revalident TOUT (le client n'est jamais cru)
	Réponse : { ok = bool, err = string?, data = any? }
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Permissions = require(script.Parent.Permissions)
local Registry = require(script.Parent.Registry)
local Sync = require(script.Parent.Sync)
local BuildSystem = require(script.Parent.Parent.Systems.BuildSystem)
local HardwareSystem = require(script.Parent.Parent.Systems.HardwareSystem)
local EconomySystem = require(script.Parent.Parent.Systems.EconomySystem)
local EmployeeSystem = require(script.Parent.Parent.Systems.EmployeeSystem)
local ContractSystem = require(script.Parent.Parent.Systems.ContractSystem)
local ResearchSystem = require(script.Parent.Parent.Systems.ResearchSystem)
local RepairSystem = require(script.Parent.Parent.Systems.RepairSystem)
local SocialSystem = require(script.Parent.Parent.Systems.SocialSystem)
local CosmeticSystem = require(script.Parent.Parent.Systems.CosmeticSystem)
local LeaderboardService = require(script.Parent.Parent.Systems.LeaderboardService)

local Router = {}

local VIEWER, OPERATOR, MANAGER, OWNER = 1, 2, 3, 4

-- Chaque action : niveau minimal + fonction (player, dc, payload) -> ok, data|err
local actions = {
	["sync.request"] = { VIEWER, function(player, dc)
		Sync.sendTo(player, dc)
		return true
	end },

	["build.place"] = { OPERATOR, function(_, dc, p) return BuildSystem.place(dc, p) end },
	["build.move"] = { OPERATOR, function(_, dc, p) return BuildSystem.move(dc, p) end },
	["build.remove"] = { OPERATOR, function(_, dc, p) return BuildSystem.remove(dc, type(p) == "table" and p.id) end },
	["build.link"] = { OPERATOR, function(_, dc, p) return BuildSystem.link(dc, p) end },
	["build.unlink"] = { OPERATOR, function(_, dc, p) return BuildSystem.unlink(dc, type(p) == "table" and p.id) end },
	["room.expand"] = { MANAGER, function(_, dc, p) return BuildSystem.expandRoom(dc, p) end },
	["room.new"] = { MANAGER, function(_, dc) return BuildSystem.newRoom(dc) end },

	["hw.addServer"] = { OPERATOR, function(_, dc, p) return HardwareSystem.addServer(dc, p) end },
	["hw.removeServer"] = { OPERATOR, function(_, dc, p) return HardwareSystem.removeServer(dc, p) end },
	["hw.install"] = { OPERATOR, function(_, dc, p) return HardwareSystem.install(dc, p) end },
	["hw.uninstall"] = { OPERATOR, function(_, dc, p) return HardwareSystem.uninstall(dc, p) end },
	["hw.toggle"] = { OPERATOR, function(_, dc, p) return HardwareSystem.toggleServer(dc, p) end },
	["hw.repair"] = { OPERATOR, function(_, dc, p)
		if type(p) ~= "table" or type(p.key) ~= "string" then
			return false, "Requête invalide"
		end
		return RepairSystem.start(dc, p.key)
	end },
	["hw.rebootRoom"] = { OPERATOR, function(_, dc, p)
		if type(p) ~= "table" or type(p.room) ~= "number" then
			return false, "Requête invalide"
		end
		return RepairSystem.rebootRoom(dc, p.room)
	end },
	["grid.upgrade"] = { MANAGER, function(_, dc) return HardwareSystem.upgradeGrid(dc) end },

	["loan.take"] = { MANAGER, function(_, dc, p) return EconomySystem.takeLoan(dc, p) end },
	["loan.repay"] = { MANAGER, function(_, dc, p) return EconomySystem.repay(dc, p) end },
	["tier.upgrade"] = { MANAGER, function(_, dc) return EconomySystem.upgradeTier(dc) end },
	["svc.set"] = { MANAGER, function(_, dc, p) return EconomySystem.setService(dc, p) end },
	["settings.set"] = { MANAGER, function(_, dc, p) return EconomySystem.setSetting(dc, p) end },

	["contract.accept"] = { MANAGER, function(_, dc, p)
		if type(p) ~= "table" or type(p.id) ~= "string" then
			return false, "Requête invalide"
		end
		return ContractSystem.accept(dc, p.id)
	end },
	["contract.cancel"] = { MANAGER, function(_, dc, p)
		if type(p) ~= "table" or type(p.id) ~= "string" then
			return false, "Requête invalide"
		end
		return ContractSystem.cancel(dc, p.id)
	end },

	["research.start"] = { MANAGER, function(_, dc, p)
		if type(p) ~= "table" or type(p.id) ~= "string" then
			return false, "Requête invalide"
		end
		return ResearchSystem.start(dc, p.id)
	end },
	["research.cancel"] = { MANAGER, function(_, dc) return ResearchSystem.cancel(dc) end },

	["employee.hire"] = { MANAGER, function(_, dc, p) return EmployeeSystem.hire(dc, p) end },
	["employee.fire"] = { MANAGER, function(_, dc, p) return EmployeeSystem.fire(dc, p) end },
	["employee.refresh"] = { MANAGER, function(_, dc)
		if os.clock() - (dc.lastCandRefresh or -1e9) < 15 then
			return false, "Liste récemment actualisée, patientez quelques secondes"
		end
		dc.lastCandRefresh = os.clock()
		EmployeeSystem.refresh(dc, true)
		return true
	end },

	["cosmetic.equip"] = { OWNER, function(_, dc, p) return CosmeticSystem.equip(dc, p) end },
	["cosmetic.buy"] = { OWNER, function(player, dc, p) return CosmeticSystem.buy(dc, player, p) end },

	["coop.set"] = { OWNER, function(_, dc, p) return SocialSystem.setCoop(dc, p) end },
	["coop.remove"] = { OWNER, function(_, dc, p) return SocialSystem.removeCoop(dc, p) end },

	["social.list"] = { VIEWER, function(player) return SocialSystem.list(player) end },
	["lb.get"] = { VIEWER, function() return true, LeaderboardService.get() end },
}

-- Actions qui ne dépendent pas du datacenter consulté
local special = {
	["social.visit"] = function(player, p) return SocialSystem.visit(player, p) end,
	["social.home"] = function(player) return SocialSystem.home(player) end,
}

local buckets = {}

local function allow(player)
	local now = os.clock()
	local b = buckets[player]
	if not b then
		b = { tokens = Config.RATE_BUCKET, t = now }
		buckets[player] = b
	end
	b.tokens = math.min(Config.RATE_BUCKET, b.tokens + (now - b.t) * Config.RATE_REFILL)
	b.t = now
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

local function handle(player, action, payload)
	if type(action) ~= "string" then
		return { ok = false, err = "Requête invalide" }
	end
	if payload ~= nil and type(payload) ~= "table" then
		return { ok = false, err = "Requête invalide" }
	end
	if not allow(player) then
		return { ok = false, err = "Trop de requêtes" }
	end
	local sp = special[action]
	if sp then
		local ok, a, b = pcall(sp, player, payload)
		if not ok then
			warn("[Router] " .. action .. " : " .. tostring(a))
			return { ok = false, err = "Erreur serveur" }
		end
		return { ok = a, err = (not a) and b or nil, data = a and b or nil }
	end
	local def = actions[action]
	if not def then
		return { ok = false, err = "Action inconnue" }
	end
	local dc = Registry.view(player)
	if not dc then
		return { ok = false, err = "Datacenter non chargé" }
	end
	if Permissions.levelOf(player, dc) < def[1] then
		return { ok = false, err = "Permission refusée pour votre rôle" }
	end
	if dc.owner == nil or not dc.owner.Parent then
		return { ok = false, err = "Le propriétaire est parti" }
	end
	local ok, a, b = pcall(def[2], player, dc, payload)
	if not ok then
		warn("[Router] " .. action .. " : " .. tostring(a))
		return { ok = false, err = "Erreur serveur" }
	end
	if a then
		return { ok = true, data = b }
	end
	return { ok = false, err = type(b) == "string" and b or "Refusé" }
end

function Router.start()
	local rf = Remotes.get("Request")
	rf.OnServerInvoke = handle
	Players.PlayerRemoving:Connect(function(p)
		buckets[p] = nil
	end)
end

return Router
