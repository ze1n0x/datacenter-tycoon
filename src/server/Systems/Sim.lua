--[[
	Sim : moteur de simulation d'un datacenter (un pas par seconde réelle).
	Ordre d'un pas :
	  1. charges électriques (demande) -> assignation aux armoires
	  2. réseau (ports, débits, latence)
	  3. serveurs en ligne -> capacités (CPU, GPU, RAM, stockage, bande passante)
	  4. chaleur, refroidissement, températures, surchauffe
	  5. alimentation : réseau + générateurs, coupure partielle (brownout)
	  6. contrats puis services -> revenus
	  7. dépenses (électricité, carburant, salaires, maintenance, prêts) et argent
	  8. pannes, réparations, réputation, alertes, statut pour le rendu
	Le résultat public (dc.simPublic) est envoyé aux clients ; l'état persistant est dans dc.state.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local Tiers = require(Shared.Tiers)
local Services = require(Shared.Services)
local Hardware = require(Shared.Hardware)
local Employees = require(Shared.Employees)
local Util = require(Shared.Util)
local Topology = require(script.Parent.Topology)
local Modifiers = require(script.Parent.Modifiers)
local ContractSystem = require(script.Parent.ContractSystem)
local RepairSystem = require(script.Parent.RepairSystem)
local ResearchSystem = require(script.Parent.ResearchSystem)
local Sync = require(script.Parent.Parent.Core.Sync)

local Sim = {}

local STATUS_LEVEL = { failed = 4, warn = 3, offline = 2, ok = 1, idle = 0 }

function Sim.newRuntime()
	return { rooms = {}, util = 0 }
end

-- Répartition de la capacité disponible entre les services (proportionnelle aux poids ou gloutonne)
local function allocate(free, list, demands, weights, auto)
	local sold = {}
	for _, s in ipairs(list) do
		sold[s.id] = 0
	end
	if auto then
		local order = {}
		for _, s in ipairs(list) do
			local cost = 0
			for r, n in pairs(s.need) do
				cost += n / math.max(free[r] or 0, 1e-6)
			end
			table.insert(order, { s = s, dens = s.price / math.max(cost, 1e-9) })
		end
		table.sort(order, function(a, b)
			return a.dens > b.dens
		end)
		for _, o in ipairs(order) do
			local s = o.s
			local maxB = demands[s.id]
			for r, n in pairs(s.need) do
				maxB = math.min(maxB, (free[r] or 0) / n)
			end
			maxB = math.max(0, maxB)
			sold[s.id] = maxB
			for r, n in pairs(s.need) do
				free[r] -= maxB * n
			end
		end
		return sold
	end
	for _ = 1, 3 do
		local wsum = {}
		for _, s in ipairs(list) do
			if sold[s.id] < demands[s.id] - 1e-9 and weights[s.id] > 0 then
				for r in pairs(s.need) do
					wsum[r] = (wsum[r] or 0) + weights[s.id]
				end
			end
		end
		local snap = {}
		for r, v in pairs(free) do
			snap[r] = math.max(0, v)
		end
		for _, s in ipairs(list) do
			if sold[s.id] < demands[s.id] - 1e-9 and weights[s.id] > 0 then
				local maxB = demands[s.id] - sold[s.id]
				for r, n in pairs(s.need) do
					maxB = math.min(maxB, (snap[r] or 0) * weights[s.id] / wsum[r] / n)
				end
				maxB = math.max(0, maxB)
				sold[s.id] += maxB
				for r, n in pairs(s.need) do
					free[r] -= maxB * n
				end
			end
		end
	end
	return sold
end

local function tempFailMult(t)
	if t <= 30 then
		return 1
	elseif t <= 45 then
		return 1 + (t - 30) * 0.2
	end
	return 4 + (t - 45) * 0.5
end

local function throttle(t)
	if t <= Config.TEMP_CRIT then
		return 1
	end
	return math.max(0.4, 1 - (t - Config.TEMP_CRIT) * 0.06)
end

function Sim.step(dc, dt)
	local st = dc.state
	local sim = dc.sim
	local hours = dt / Config.GAME_HOUR
	local mods, counts, flags = Modifiers.compute(st)
	dc.mods, dc.flags, dc.counts = mods, flags, counts
	local tier = Tiers.get(st.tier)
	local clock = os.clock()
	local B = st.buildings

	-- Indexation par type
	local racks, cabs, gens, cools, routers, switches, monitors = {}, {}, {}, {}, {}, {}, {}
	local sstat, srvRack = {}, {}
	local serversTotal = 0
	for id, b in pairs(B) do
		local def = Catalog.get(b.t)
		if def.cat == "rack" then
			racks[id] = b
			for _, srv in ipairs(b.servers) do
				local s = Hardware.serverStats(srv)
				sstat[srv.id] = s
				srvRack[srv.id] = b
				serversTotal += 1
			end
		elseif def.cat == "cabinet" then
			cabs[id] = b
		elseif def.cat == "generator" then
			gens[id] = b
		elseif def.cat == "cooling" then
			cools[id] = b
		elseif def.cat == "router" then
			routers[id] = b
		elseif def.cat == "switch" then
			switches[id] = b
		elseif def.cat == "monitor" then
			monitors[id] = b
		end
	end
	-- Valeur du matériel : équipements posés + serveurs complets (composants inclus)
	local hwValue = 0
	for _, b in pairs(B) do
		hwValue += Catalog.get(b.t).price
	end
	for _, s in pairs(sstat) do
		hwValue += s.value
	end

	-- Salles
	for i, r in ipairs(st.rooms) do
		sim.rooms[i] = sim.rooms[i] or { temp = Config.TEMP_AMBIENT, tripped = false }
	end
	for i = #st.rooms + 1, #sim.rooms do
		sim.rooms[i] = nil
	end

	-- 1. Demande électrique par rack (utilisation précédente), assignation aux armoires
	local u = sim.util or 0
	local loadF = 0.4 + 0.6 * u
	local draws, demandNic = {}, {}
	for rid, rack in pairs(racks) do
		local w, nic = 0, 0
		local tripped = sim.rooms[rack.room].tripped
		for _, srv in ipairs(rack.servers) do
			local s = sstat[srv.id]
			if not srv.failed and not srv.off and s.complete and not tripped then
				w += s.watts * loadF
				nic += s.nic
			end
		end
		draws[rid] = w * mods.powerMult
		demandNic[rid] = nic
	end
	local pa = Topology.assignPower(st, draws)

	-- 2. Réseau
	local net, netSum = Topology.network(st, demandNic)

	-- 3. Serveurs en ligne, capacités, chaleur par salle
	local cap = { cpu = 0, gpu = 0, ram = 0, sto = 0, bw = 0, tb = 0 }
	local nOnline, nFailed, nIncomplete, nOff = 0, 0, 0, 0
	local rackOn, rackInfo, srvStatus = {}, {}, {}
	local roomHeatW, roomNetW, roomItW = {}, {}, {}
	for i in ipairs(st.rooms) do
		roomHeatW[i], roomNetW[i], roomItW[i] = 0, 0, 0
	end
	local latW, latSum = 0, 0
	local powerFactorPrev = sim.powerFactor or 1

	for rid, rack in pairs(racks) do
		local room = sim.rooms[rack.room]
		local pw = pa.rack[rid]
		local nw = net[rid]
		local powered = pw and pw.cab ~= nil
		local networked = nw and nw.ok
		local on = powered and networked and not room.tripped
		rackOn[rid] = on
		local rinfo = { power = powered and "ok" or (pw and pw.reason or "nocab"), net = networked and "ok" or (nw and nw.reason or "nolink"), kw = 0, bw = 0, lat = 0, cab = pw and pw.cab, router = nw and nw.router }
		local anyFail, anyOn = false, false
		local rackCap = Catalog.get(rack.t)
		local rackW = 0
		for _, srv in ipairs(rack.servers) do
			local s = sstat[srv.id]
			local status
			if srv.failed then
				status = "failed"
				nFailed += 1
				anyFail = true
			elseif srv.off then
				status = "offline"
				nOff += 1
			elseif not s.complete then
				status = "offline"
				nIncomplete += 1
			elseif not on then
				status = "offline"
			else
				nOnline += 1
				anyOn = true
				local thr = throttle(room.temp) * mods.compMult * powerFactorPrev
				cap.cpu += s.cpu * thr
				cap.gpu += s.gpu * thr
				cap.ram += s.ramGB
				cap.sto += s.stoUnits
				cap.tb += s.tb
				local w = s.watts * loadF * mods.powerMult
				rackW += w
				roomItW[rack.room] += w
				status = room.temp >= Config.TEMP_WARN and "warn" or (u < 0.12 and "idle" or "ok")
			end
			srvStatus[srv.id] = status
		end
		rinfo.kw = rackW / 1000
		if on and anyOn and nw then
			local bw = nw.bw * mods.netMult
			rinfo.bw = bw
			rinfo.lat = (10 + nw.lat) * mods.latMult
			cap.bw += bw
			latW += rinfo.lat * bw
			latSum += bw
		end
		-- Statut du rack
		local status
		if anyFail then
			status = "failed"
		elseif #rack.servers > 0 and not on then
			status = "offline"
		elseif room.temp >= Config.TEMP_WARN or rackW > rackCap.maxW then
			status = "warn"
		elseif not anyOn then
			status = "idle"
		else
			status = u < 0.12 and "idle" or "ok"
		end
		rinfo.status = status
		rinfo.overW = rackW > rackCap.maxW
		rackInfo[rid] = rinfo
	end
	local latency = latSum > 0 and latW / latSum or 0

	-- Charges réseau / supervision (chaleur et consommation)
	local netW = 0
	for id, b in pairs(routers) do
		if not b.failed then
			local w = Catalog.get(b.t).watts
			netW += w
			roomNetW[b.room] += w
		end
	end
	for id, b in pairs(switches) do
		if not b.failed then
			local w = Catalog.get(b.t).watts
			netW += w
			roomNetW[b.room] += w
		end
	end
	local monW = 0
	local monitorsInRoom = {}
	for id, b in pairs(monitors) do
		if not b.failed then
			local w = Catalog.get(b.t).watts
			monW += w
			roomNetW[b.room] += w
			monitorsInRoom[b.room] = (monitorsInRoom[b.room] or 0) + 1
		end
	end

	-- 4. Chaleur et refroidissement par salle
	local coolDrawW = 0
	local coolStatus = {}
	local roomPublic = {}
	local anyTrip = false
	for i, room in ipairs(st.rooms) do
		local sr = sim.rooms[i]
		local heatW = (roomItW[i] + roomNetW[i] * mods.powerMult)
		local coolKW, coolRated = 0, 0
		for id, b in pairs(cools) do
			if b.room == i and not b.failed then
				coolKW += Catalog.get(b.t).coolKW * mods.coolMult
				coolRated += Catalog.get(b.t).watts
			end
		end
		local heatKW = heatW / 1000
		local loadC = coolKW > 0 and Util.clamp(heatKW / coolKW, 0.3, 1) or 0
		local drawW = coolRated * loadC
		coolDrawW += drawW
		local target = Util.clamp(Config.TEMP_AMBIENT + (heatKW - coolKW) * Config.TEMP_K / math.sqrt(room.w * room.d), 18, 95)
		sr.temp += (target - sr.temp) * (1 - math.exp(-dt / Config.TEMP_TAU))
		-- Surchauffe : arrêt thermique puis redémarrage (auto si recherché et activé)
		if sr.temp >= Config.TEMP_TRIP and not sr.tripped then
			sr.tripped = true
			Sync.notifyDc(dc, string.format("Surchauffe salle %d : arrêt thermique des serveurs !", i), "error")
		elseif sr.tripped and sr.temp < Config.TEMP_CRIT - 3 and flags.autoReboot and st.settings.autoReboot then
			sr.tripped = false
			Sync.notifyDc(dc, string.format("Salle %d : redémarrage automatique après refroidissement.", i), "ok")
		end
		anyTrip = anyTrip or sr.tripped
		sr.heatKW, sr.coolKW = heatKW, coolKW
		roomPublic[i] = { temp = sr.temp, heatKW = heatKW, coolKW = coolKW, tripped = sr.tripped, cells = room.w * room.d, coolLoad = loadC }
	end

	-- 5. Alimentation : demande totale vs offre
	local itW = 0
	for i in ipairs(st.rooms) do
		itW += roomItW[i]
	end
	local demandW = itW + (netW + monW) * mods.powerMult + coolDrawW * mods.powerMult
	local utilityKW = Catalog.GRID[st.gridLevel].kw * (st.money < 0 and 0.5 or 1)
	local genKW, genFuelMult, genN = 0, 0, 0
	for id, b in pairs(gens) do
		if not b.failed then
			local def = Catalog.get(b.t)
			genKW += def.genKW
			genFuelMult += (def.fuelMult or 1) * def.genKW
			genN += def.genKW
		end
	end
	genFuelMult = genN > 0 and genFuelMult / genN or 1
	local supplyW = (utilityKW + genKW) * 1000
	local powerFactor = demandW > 0 and math.min(1, supplyW / demandW) or 1
	sim.powerFactor = powerFactor
	local genOutW = Util.clamp(demandW - utilityKW * 1000, 0, genKW * 1000)
	local utilityUsedW = math.max(0, math.min(demandW - genOutW, utilityKW * 1000))

	-- 6. Contrats puis services
	local free = { cpu = cap.cpu, gpu = cap.gpu, ram = cap.ram, sto = cap.sto, bw = cap.bw }
	local contractPayH, contractInfo = ContractSystem.process(dc, free, latency, hours, mods)

	local list, demands, weights = {}, {}, {}
	local market = clock
	for idx, s in ipairs(Services.list) do
		local cfg = st.services[s.id]
		if Services.isUnlocked(st, s.id) and cfg.enabled then
			table.insert(list, s)
			local noise = 1 + 0.18 * math.sin(market / 70 + idx * 1.3) + 0.08 * math.sin(market / 13 + idx)
			demands[s.id] = s.base * tier.demand * (0.6 + 0.9 * st.rep / 100) * mods.demandMult * noise
			weights[s.id] = cfg.weight
		end
	end
	local sold = allocate(free, list, demands, weights, flags.autoBalance and st.settings.autoBalance)
	local latF = Util.clamp(1 - math.max(0, latency - 25) / 250, 0.6, 1)
	local priceF = mods.priceMult * latF * (1 + st.rep / 100 * 0.1)
	local spotRevH = 0
	local svcPublic = {}
	for _, s in ipairs(Services.list) do
		if sold[s.id] ~= nil then
			local rev = sold[s.id] * s.price * priceF
			spotRevH += rev
			svcPublic[s.id] = { demand = demands[s.id], sold = sold[s.id], revenue = rev }
		end
	end
	local usedCpu, usedGpu = cap.cpu - free.cpu, cap.gpu - free.gpu
	local util = 0
	if cap.cpu > 0 then
		util = math.max(util, usedCpu / cap.cpu)
	end
	if cap.gpu > 0 then
		util = math.max(util, usedGpu / cap.gpu)
	end
	sim.util = Util.clamp(util, 0, 1)

	-- 7. Dépenses
	local elecH = utilityUsedW / 1000 * Config.ELEC_PRICE
	local fuelH = genOutW / 1000 * Config.FUEL_PRICE * genFuelMult
	local salaryH = 0
	for _, e in ipairs(st.employees) do
		salaryH += Employees.salaryOf(e.role, e.skill)
	end
	local maintH = hwValue * Config.MAINTENANCE_RATE * mods.maintMult
	local upkeepH = #st.rooms * Config.ROOM_UPKEEP * tier.upkeepMult
	local interestH, principalH = 0, 0
	for i = #st.loans, 1, -1 do
		local l = st.loans[i]
		local pay = math.min(l.perHour * hours, l.remaining)
		interestH += l.remaining * l.rate
		principalH += l.perHour
		l.remaining -= pay
		if l.remaining <= 0.01 then
			table.remove(st.loans, i)
			Sync.notifyDc(dc, "Prêt « " .. l.name .. " » entièrement remboursé.", "ok")
		end
	end
	local revenueH = spotRevH + contractPayH
	local expensesH = elecH + fuelH + salaryH + maintH + upkeepH + interestH
	local netH = revenueH - expensesH - principalH
	st.money += netH * hours
	st.totalEarned += revenueH * hours
	st.stats.totalRevenue += revenueH * hours
	st.stats.totalExpenses += expensesH * hours
	st.stats.playTime += dt
	local computeScore = cap.cpu + cap.gpu * 0.5
	st.stats.peakCompute = math.max(st.stats.peakCompute, computeScore)

	-- 8a. Pannes
	local function maybeFail(key, rel, roomIdx, extra)
		local temp = sim.rooms[roomIdx].temp
		local p = (1 - rel) * Config.FAIL_FACTOR * hours * mods.failMult * tempFailMult(temp) * (extra or 1)
		if (monitorsInRoom[roomIdx] or 0) > 0 then
			p *= Catalog.get("monitor_wall").failMult
		end
		return math.random() < p
	end
	for rid, rack in pairs(racks) do
		if rackOn[rid] then
			local over = rackInfo[rid].overW and 2 or 1
			for _, srv in ipairs(rack.servers) do
				local s = sstat[srv.id]
				if not srv.failed and not srv.off and s.complete and maybeFail(srv.id, s.rel, rack.room, over) then
					srv.failed = true
					st.stats.failures += 1
					st.rep = math.max(0, st.rep - 0.2)
					srvStatus[srv.id] = "failed"
					rackInfo[rid].status = "failed"
					Sync.notifyDc(dc, string.format("Panne : %s est tombé en panne.", Catalog.get(srv.sv).name), "error")
					Sync.mark(dc)
				end
			end
		end
	end
	local function failables(map, runningFn)
		for id, b in pairs(map) do
			if not b.failed and runningFn(id, b) then
				if maybeFail(id, Catalog.get(b.t).rel, b.room) then
					b.failed = true
					st.stats.failures += 1
					Sync.notifyDc(dc, string.format("Panne : %s hors service !", Catalog.get(b.t).name), "error")
					Sync.mark(dc)
				end
			end
		end
	end
	failables(cabs, function(id) return (pa.cabLoad[id] or 0) > 0 end)
	failables(cools, function() return true end)
	failables(routers, function() return true end)
	failables(switches, function() return true end)
	failables(gens, function() return genOutW > 0 end)

	-- 8b. Réparations (manuelles ou automatiques) et recherche
	RepairSystem.tick(dc, mods, counts, flags)
	ResearchSystem.tick(dc)

	-- 8c. Réputation
	local uptimeRatio = 1
	local denom = serversTotal - nIncomplete - nOff
	if denom > 0 then
		uptimeRatio = nOnline / denom
	end
	sim.uptime = uptimeRatio
	st.stats.uptimeSum += uptimeRatio * hours
	st.stats.uptimeN += hours
	local repDelta = 0
	if denom > 0 then
		if uptimeRatio >= 0.95 then
			repDelta += 0.25
		elseif uptimeRatio < 0.8 then
			repDelta -= 1.2
		end
	end
	if powerFactor < 1 then
		repDelta -= 0.5
	end
	if st.money < 0 then
		repDelta -= 0.5
	end
	st.rep = Util.clamp(st.rep + repDelta * hours, 0, 100)

	-- Statuts pour le rendu
	local status = dc.status
	local newStatus = {}
	for rid, info in pairs(rackInfo) do
		newStatus[rid] = info.status
	end
	for sid, s in pairs(srvStatus) do
		newStatus[sid] = s
	end
	for id, b in pairs(B) do
		if not newStatus[id] then
			local def = Catalog.get(b.t)
			local s = "ok"
			if b.failed then
				s = "failed"
			elseif def.cat == "cabinet" then
				local load = pa.cabLoad[id] or 0
				s = load <= 0 and "idle" or (load > def.capKW * 1000 * 0.9 and "warn" or "ok")
			elseif def.cat == "generator" then
				s = genOutW > 0 and "ok" or "idle"
			elseif def.cat == "cooling" then
				s = sim.rooms[b.room].temp >= Config.TEMP_WARN and "warn" or "ok"
			end
			newStatus[id] = s
		end
	end
	dc.statusNew = newStatus

	-- Alertes
	local alerts = {}
	local function alert(sev, text)
		table.insert(alerts, { sev = sev, text = text })
	end
	if st.money < 0 then
		alert("error", "Découvert : l'alimentation électrique est réduite de moitié et la réputation baisse.")
	end
	if powerFactor < 1 then
		alert("error", string.format("Surcharge électrique : %d%% de la puissance disponible. Ajoutez de la capacité ou un générateur.", math.floor(powerFactor * 100)))
	end
	for i, r in pairs(roomPublic) do
		if r.tripped then
			alert("error", string.format("Salle %d en arrêt thermique (%.0f°C).", i, r.temp))
		elseif r.temp >= Config.TEMP_CRIT then
			alert("error", string.format("Salle %d : surchauffe critique (%.0f°C), performances réduites.", i, r.temp))
		elseif r.temp >= Config.TEMP_WARN then
			alert("warn", string.format("Salle %d : température élevée (%.0f°C).", i, r.temp))
		end
	end
	local nNoPower, nNoNet = 0, 0
	for rid, info in pairs(rackInfo) do
		if #racks[rid].servers > 0 then
			if info.power ~= "ok" then
				nNoPower += 1
			elseif info.net ~= "ok" then
				nNoNet += 1
			end
		end
	end
	if nNoPower > 0 then
		alert("warn", string.format("%d rack(s) sans alimentation (armoire hors de portée, saturée ou en panne).", nNoPower))
	end
	if nNoNet > 0 then
		alert("warn", string.format("%d rack(s) non connecté(s) au réseau.", nNoNet))
	end
	if nFailed > 0 then
		alert("warn", string.format("%d serveur(s) en panne.", nFailed))
	end
	local nFailedOther = 0
	for _, b in pairs(B) do
		if b.failed then
			nFailedOther += 1
		end
	end
	if nFailedOther > 0 then
		alert("warn", string.format("%d équipement(s) technique(s) en panne.", nFailedOther))
	end
	local overall = "ok"
	for _, a in ipairs(alerts) do
		if a.sev == "error" then
			overall = "error"
			break
		elseif a.sev == "warn" then
			overall = "warn"
		end
	end

	-- Valeur nette
	local debt = 0
	for _, l in ipairs(st.loans) do
		debt += l.remaining
	end
	local netWorth = st.money + hwValue * Config.SELL_RATIO - debt
	sim.netWorth, sim.computeScore, sim.earned = netWorth, computeScore, st.totalEarned

	local avgTemp, maxTemp = 0, 0
	for _, r in pairs(roomPublic) do
		avgTemp += r.temp / #st.rooms
		maxTemp = math.max(maxTemp, r.temp)
	end

	local repairs = {}
	for key, ends in pairs(dc.repairs) do
		repairs[key] = math.max(0, ends - clock)
	end
	local cabPublic = {}
	for id, load in pairs(pa.cabLoad) do
		cabPublic[id] = { load = load, cap = Catalog.get(B[id].t).capKW * 1000, n = pa.cabCount[id] }
	end

	dc.simPublic = {
		money = st.money, netWorth = netWorth, rep = st.rep, tier = st.tier,
		revenueH = revenueH, spotRevH = spotRevH, contractPayH = contractPayH,
		exp = { elec = elecH, fuel = fuelH, salary = salaryH, maint = maintH, upkeep = upkeepH, interest = interestH, principal = principalH, total = expensesH + principalH },
		netH = netH,
		power = { demandW = demandW, supplyW = supplyW, utilityKW = utilityKW, genKW = genKW, genOutW = genOutW, factor = powerFactor, cabs = cabPublic, itW = itW, coolW = coolDrawW * mods.powerMult, netW = (netW + monW) * mods.powerMult },
		rooms = roomPublic, avgTemp = avgTemp, maxTemp = maxTemp,
		servers = { total = serversTotal, online = nOnline, failed = nFailed, incomplete = nIncomplete, off = nOff },
		cap = cap, used = { cpu = usedCpu, gpu = cap.gpu - free.gpu, ram = cap.ram - free.ram, sto = cap.sto - free.sto, bw = cap.bw - free.bw },
		util = sim.util, latency = latency, uptime = uptimeRatio, computeScore = computeScore,
		services = svcPublic, contracts = contractInfo, alerts = alerts, overall = overall,
		repairs = repairs, racks = rackInfo, srv = srvStatus,
		research = ResearchSystem.progress(dc),
		hwValue = hwValue, debt = debt, mods = mods,
		net = { routers = netSum.routerSum, fR = netSum.fR },
	}
end

-- Compare l'état (statuts) pour le rendu : retourne la liste des ids dont le statut a changé
function Sim.diffStatus(dc)
	local changed = {}
	local old, new = dc.status, dc.statusNew or {}
	for id, s in pairs(new) do
		if old[id] ~= s then
			changed[id] = s
		end
	end
	dc.status = new
	return changed
end

return Sim
