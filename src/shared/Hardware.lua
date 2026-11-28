--[[
	Hardware : calculs purs sur les serveurs et leurs composants (partagé : le client affiche, le serveur décide).
	Un serveur installé : { id, sv = "srv_x", cpu = {ids}, gpu = {ids}, ram = {ids}, sto = {ids} }
]]

local Catalog = require(script.Parent.Catalog)
local Util = require(script.Parent.Util)

local Hardware = {}

-- Correspondance catégorie de composant -> clé de liste dans le serveur installé
Hardware.LIST_KEY = { cpu = "cpu", gpu = "gpu", ram = "ram", storage = "sto" }
Hardware.SLOT_KEY = { cpu = "sockets", gpu = "gpuSlots", ram = "ramSlots", storage = "bays" }

function Hardware.newServer(id, svId)
	return { id = id, sv = svId, cpu = {}, gpu = {}, ram = {}, sto = {} }
end

-- Statistiques d'un serveur (avant modificateurs de recherche et d'employés)
function Hardware.serverStats(srv)
	local chassis = Catalog.get(srv.sv)
	local s = {
		u = chassis.u,
		rawCpu = 0, gpu = 0, ramGB = 0, tb = 0, stoUnits = 0, iops = 0,
		watts = chassis.watts, nic = chassis.nic, value = chassis.price,
		ramPerf = 1, complete = false,
	}
	local relSum, relN = 0, 0
	local ramPerfSum = 0
	for _, id in ipairs(srv.cpu) do
		local c = Catalog.get(id)
		s.rawCpu += c.compute
		s.watts += c.watts
		s.value += c.price
		relSum += c.rel
		relN += 1
	end
	for _, id in ipairs(srv.gpu) do
		local c = Catalog.get(id)
		s.gpu += c.compute
		s.watts += c.watts
		s.value += c.price
		relSum += c.rel
		relN += 1
	end
	for _, id in ipairs(srv.ram) do
		local c = Catalog.get(id)
		s.ramGB += c.gb
		s.watts += c.watts
		s.value += c.price
		ramPerfSum += c.perf * c.gb
		relSum += c.rel
		relN += 1
	end
	for _, id in ipairs(srv.sto) do
		local c = Catalog.get(id)
		s.tb += c.tb
		s.stoUnits += c.tb * Catalog.STORAGE_VALUE[c.kind]
		s.iops = math.max(s.iops, c.iops)
		s.watts += c.watts
		s.value += c.price
		relSum += c.rel
		relN += 1
	end
	if s.ramGB > 0 then
		s.ramPerf = ramPerfSum / s.ramGB
	end
	-- Fiabilité = châssis x moyenne des composants
	s.rel = chassis.rel * (relN > 0 and (relSum / relN) or 1)
	-- Opérationnel : au moins un CPU, de la RAM et un disque
	s.complete = (#srv.cpu > 0) and (#srv.ram > 0) and (#srv.sto > 0)

	-- CPU effectif : pénalisé si la RAM est insuffisante (0.6 Go par CU), bonifié par la génération de RAM
	-- et légèrement par le disque le plus rapide
	local need = math.max(1, s.rawCpu * 0.6)
	local ramF = Util.clamp(s.ramGB / need, 0.35, 1)
	local ioF = 0.92 + 0.08 * math.min(1, s.iops / 8)
	s.cpu = s.rawCpu * ramF * s.ramPerf * ioF
	s.ramFactor = ramF
	return s
end

-- Slots utilisés / disponibles pour une catégorie de composant
function Hardware.slotInfo(srv, cat)
	local chassis = Catalog.get(srv.sv)
	local used = #srv[Hardware.LIST_KEY[cat]]
	local max = chassis[Hardware.SLOT_KEY[cat]]
	return used, max
end

-- Peut-on installer `itemId` dans `srv` ?
function Hardware.canInstall(srv, itemId)
	local it = Catalog.get(itemId)
	if not it or not Hardware.LIST_KEY[it.cat] then
		return false, "Composant inconnu"
	end
	local used, max = Hardware.slotInfo(srv, it.cat)
	if used >= max then
		return false, "Plus d'emplacement disponible"
	end
	return true
end

-- Statistiques agrégées d'un rack : unités utilisées, puissance nominale, valeur
function Hardware.rackStats(rack)
	local def = Catalog.get(rack.t)
	local u, watts, value = 0, 0, def.price
	for _, srv in ipairs(rack.servers or {}) do
		local s = Hardware.serverStats(srv)
		u += s.u
		watts += s.watts
		value += s.value
	end
	return { usedU = u, maxU = def.u, watts = watts, maxW = def.maxW, value = value }
end

return Hardware
