--[[
	RepairSystem : réparation des équipements et serveurs en panne.
	Une panne est réparable contre de l'argent ; la durée dépend des techniciens.
	Avec la recherche « Réparation automatique » + au moins un technicien, les réparations
	démarrent seules (une réparation simultanée par technicien).
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local Hardware = require(Shared.Hardware)
local Util = require(Shared.Util)
local Sync = require(script.Parent.Parent.Core.Sync)

local RepairSystem = {}

-- Retrouve la cible d'une clé : bâtiment (id "bN") ou serveur (id "sN"). Retourne target, kind, valeur
function RepairSystem.find(st, key)
	local b = st.buildings[key]
	if b then
		return b, "building", Catalog.get(b.t).price, b
	end
	for _, rack in pairs(st.buildings) do
		if rack.servers then
			for _, srv in ipairs(rack.servers) do
				if srv.id == key then
					return srv, "server", Hardware.serverStats(srv).value, rack
				end
			end
		end
	end
	return nil
end

function RepairSystem.cost(st, key)
	local target, _, value = RepairSystem.find(st, key)
	if not target then
		return nil
	end
	return math.floor(value * Config.REPAIR_RATIO)
end

function RepairSystem.start(dc, key)
	local st = dc.state
	local target = RepairSystem.find(st, key)
	if not target or not target.failed then
		return false, "Cet équipement n'est pas en panne"
	end
	if dc.repairs[key] then
		return false, "Réparation déjà en cours"
	end
	local cost = RepairSystem.cost(st, key)
	if st.money < cost then
		return false, "Fonds insuffisants (" .. Util.formatMoney(cost) .. ")"
	end
	st.money -= cost
	local mult = dc.mods and dc.mods.repairMult or 1
	dc.repairs[key] = os.clock() + Config.REPAIR_TIME / mult
	Sync.mark(dc)
	return true, cost
end

-- Redémarrage manuel d'une salle après arrêt thermique
function RepairSystem.rebootRoom(dc, roomIndex)
	local r = dc.sim.rooms[roomIndex]
	if not r or not r.tripped then
		return false, "La salle n'est pas arrêtée"
	end
	if r.temp >= Config.TEMP_CRIT - 3 then
		return false, "La salle est encore trop chaude (" .. Util.formatTemp(r.temp) .. ")"
	end
	r.tripped = false
	return true
end

function RepairSystem.tick(dc, mods, counts, flags)
	local st = dc.state
	local now = os.clock()
	local active = 0
	for key, ends in pairs(dc.repairs) do
		local target = RepairSystem.find(st, key)
		if not target or not target.failed then
			dc.repairs[key] = nil
		elseif now >= ends then
			target.failed = nil
			dc.repairs[key] = nil
			st.stats.repairs += 1
			Sync.notifyDc(dc, "Réparation terminée.", "ok")
			Sync.mark(dc)
		else
			active += 1
		end
	end

	-- Réparation automatique : un technicien = une réparation simultanée
	if flags.autoRepair and st.settings.autoRepair then
		local slots = (counts.n.technician or 0) - active
		if slots > 0 then
			local keys = {}
			for id, b in pairs(st.buildings) do
				if b.failed then
					table.insert(keys, id)
				end
				if b.servers then
					for _, srv in ipairs(b.servers) do
						if srv.failed then
							table.insert(keys, srv.id)
						end
					end
				end
			end
			table.sort(keys)
			for _, key in ipairs(keys) do
				if slots <= 0 then
					break
				end
				if not dc.repairs[key] then
					local ok = RepairSystem.start(dc, key)
					if ok then
						slots -= 1
					end
				end
			end
		end
	end
end

return RepairSystem
