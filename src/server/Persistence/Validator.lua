--[[
	Validator : nettoie et valide TOUTE donnée venant du DataStore (ou de n'importe où).
	Principe : on reconstruit un état propre à partir de valeurs connues ; tout ce qui est invalide
	(article inconnu, hors grille, chevauchement, composant incompatible...) est écarté.
	Retourne l'état propre et une liste d'avertissements.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local Tiers = require(Shared.Tiers)
local Research = require(Shared.Research)
local Employees = require(Shared.Employees)
local Services = require(Shared.Services)
local Cosmetics = require(Shared.Cosmetics)
local Layout = require(Shared.Layout)
local Util = require(Shared.Util)
local Defaults = require(script.Parent.Defaults)

local Validator = {}

local MAX_MONEY = 1e15

local function num(v, default, lo, hi)
	if not Util.isFiniteNumber(v) then
		return default
	end
	return Util.clamp(v, lo, hi)
end

local function str(v, default)
	if type(v) == "string" and #v < 64 then
		return v
	end
	return default
end

local ROLE_OK = { viewer = true, operator = true, manager = true }

function Validator.sanitize(raw)
	local base = Defaults.new()
	local warnings = {}
	if type(raw) ~= "table" then
		return base, { "données absentes ou invalides, état par défaut" }
	end
	local s = {}
	s.v = Config.DATA_VERSION
	s.money = num(raw.money, Config.START_MONEY, -MAX_MONEY, MAX_MONEY)
	s.totalEarned = num(raw.totalEarned, 0, 0, MAX_MONEY)
	s.tier = math.floor(num(raw.tier, 1, 1, Tiers.max()))
	s.rep = num(raw.rep, Config.REP_START, 0, 100)
	s.gridLevel = math.floor(num(raw.gridLevel, 1, 1, #Catalog.GRID))
	s.createdAt = num(raw.createdAt, os.time(), 0, 4e9)
	s.savedAt = num(raw.savedAt, 0, 0, 4e9)

	-- Salles
	s.rooms = {}
	local tier = Tiers.get(s.tier)
	if type(raw.rooms) == "table" then
		for i, r in ipairs(raw.rooms) do
			if i > tier.rooms then
				table.insert(warnings, "salle en trop ignorée")
				break
			end
			if type(r) == "table" then
				table.insert(s.rooms, {
					w = math.floor(num(r.w, Config.START_ROOM.w, 4, tier.maxRoom)),
					d = math.floor(num(r.d, Config.START_ROOM.d, 4, tier.maxRoom)),
				})
			end
		end
	end
	if #s.rooms == 0 then
		s.rooms = { { w = Config.START_ROOM.w, d = Config.START_ROOM.d } }
	end

	-- Bâtiments
	s.buildings = {}
	local maxId = 0
	local rawB = type(raw.buildings) == "table" and raw.buildings or {}
	local count = 0
	-- Tri par id pour un résultat déterministe en cas de chevauchement
	local ids = Util.sortedKeys(rawB)
	local occupied = {} -- room -> liste de rectangles
	for _, key in ipairs(ids) do
		local b = rawB[key]
		if type(b) == "table" and type(b.id) == "string" and b.id == key and count < Config.MAX_BUILDINGS then
			local def = Catalog.get(b.t)
			local room = s.rooms[b.room]
			if def and Catalog.PLACEABLE[def.cat] and room then
				local rot = math.floor(num(b.rot, 0, 0, 3))
				local fw, fd = Layout.footprint(def.size[1], def.size[2], rot)
				local x, z = math.floor(num(b.x, -1, -1, 100)), math.floor(num(b.z, -1, -1, 100))
				local ok = x >= 0 and z >= 0 and x + fw <= room.w and z + fd <= room.d
				if ok then
					occupied[b.room] = occupied[b.room] or {}
					for _, r in ipairs(occupied[b.room]) do
						if Layout.overlap(x, z, fw, fd, r[1], r[2], r[3], r[4]) then
							ok = false
							break
						end
					end
				end
				if ok then
					table.insert(occupied[b.room], { x, z, fw, fd })
					local nb = { id = b.id, t = b.t, room = b.room, x = x, z = z, rot = rot }
					if def.cat == "rack" then
						nb.servers = {}
						local usedU = 0
						for _, sv in ipairs(type(b.servers) == "table" and b.servers or {}) do
							local sc = type(sv) == "table" and Catalog.get(sv.sv)
							if sc and sc.cat == "server" and type(sv.id) == "string" and usedU + sc.u <= def.u then
								local srv = { id = sv.id, sv = sv.sv, cpu = {}, gpu = {}, ram = {}, sto = {} }
								local limits = { cpu = sc.sockets, gpu = sc.gpuSlots, ram = sc.ramSlots, sto = sc.bays }
								local expectCat = { cpu = "cpu", gpu = "gpu", ram = "ram", sto = "storage" }
								for key2, cat in pairs(expectCat) do
									for _, cid in ipairs(type(sv[key2]) == "table" and sv[key2] or {}) do
										local c = Catalog.get(cid)
										if c and c.cat == cat and #srv[key2] < limits[key2] then
											table.insert(srv[key2], cid)
										end
									end
								end
								srv.off = sv.off == true or nil
								if sv.failed == true then
									srv.failed = true
								end
								usedU += sc.u
								table.insert(nb.servers, srv)
								local n = tonumber(string.sub(sv.id, 2))
								if n and n > maxId then
									maxId = n
								end
							else
								table.insert(warnings, "serveur invalide ignoré")
							end
						end
					end
					if type(b.link) == "table" and type(b.link.to) == "string" and Catalog.get(b.link.cable) and Catalog.get(b.link.cable).cat == "cable" then
						nb.link = { to = b.link.to, cable = b.link.cable }
					end
					if b.failed == true then
						nb.failed = true
					end
					s.buildings[nb.id] = nb
					count += 1
					local n = tonumber(string.sub(b.id, 2))
					if n and n > maxId then
						maxId = n
					end
				else
					table.insert(warnings, "bâtiment invalide ignoré : " .. tostring(b.t))
				end
			end
		end
	end
	-- Vérifie les liens : la cible doit exister et être un type compatible
	for _, b in pairs(s.buildings) do
		if b.link then
			local target = s.buildings[b.link.to]
			local dc, tc = Catalog.get(b.t).cat, target and Catalog.get(target.t).cat
			local okLink = target
				and ((dc == "rack" and (tc == "switch" or tc == "router")) or (dc == "switch" and tc == "router"))
			if not okLink then
				b.link = nil
			end
		end
	end
	s.nextId = math.max(maxId + 1, math.floor(num(raw.nextId, 1, 1, 1e9)))

	-- Recherche
	s.research = { done = {}, active = nil }
	local rr = type(raw.research) == "table" and raw.research or {}
	for id, v in pairs(type(rr.done) == "table" and rr.done or {}) do
		if v == true and Research.get(id) then
			s.research.done[id] = true
		end
	end
	if type(rr.active) == "table" and Research.get(rr.active.id) and not s.research.done[rr.active.id] then
		s.research.active = { id = rr.active.id, endsAt = num(rr.active.endsAt, os.time() + 60, 0, 4e9) }
	end

	-- Employés
	s.employees = {}
	for _, e in ipairs(type(raw.employees) == "table" and raw.employees or {}) do
		if type(e) == "table" and Employees.roles[e.role] and #s.employees < Tiers.get(s.tier).employees then
			table.insert(s.employees, {
				id = str(e.id, "e" .. (#s.employees + 1)),
				role = e.role,
				name = str(e.name, "Employé"),
				skill = num(e.skill, 1, 1, 1.5),
			})
		end
	end

	-- Contrats
	s.contracts = { active = {}, completed = 0, failed = 0 }
	local rc = type(raw.contracts) == "table" and raw.contracts or {}
	s.contracts.completed = math.floor(num(rc.completed, 0, 0, 1e9))
	s.contracts.failed = math.floor(num(rc.failed, 0, 0, 1e9))
	for _, c in ipairs(type(rc.active) == "table" and rc.active or {}) do
		if type(c) == "table" and type(c.need) == "table" and #s.contracts.active < Config.MAX_ACTIVE_CONTRACTS then
			local nc = {
				id = str(c.id, "c?"), customer = str(c.customer, "Client"), service = Services.byId[c.service] and c.service or "hosting",
				pay = num(c.pay, 0, 0, 1e12), hoursLeft = num(c.hoursLeft, 1, 0, 100000), hours = num(c.hours, 1, 1, 100000),
				minUptime = num(c.minUptime, 90, 0, 100), maxLatency = num(c.maxLatency, 100, 1, 1000),
				penalty = num(c.penalty, 0, 0, 1e12), need = {}, breaches = math.floor(num(c.breaches, 0, 0, 1000)),
				ticks = math.floor(num(c.ticks, 0, 0, 1e9)), okTicks = math.floor(num(c.okTicks, 0, 0, 1e9)),
				bundles = num(c.bundles, 1, 0, 1e9), kind = str(c.kind, "local"),
			}
			nc.okTicks = math.min(nc.okTicks, nc.ticks)
			for _, r in ipairs(Services.resources) do
				nc.need[r] = num(c.need[r], 0, 0, 1e12)
			end
			table.insert(s.contracts.active, nc)
		end
	end

	-- Prêts
	s.loans = {}
	for _, l in ipairs(type(raw.loans) == "table" and raw.loans or {}) do
		if type(l) == "table" and #s.loans < 3 then
			table.insert(s.loans, {
				id = str(l.id, "loan"),
				name = str(l.name, "Prêt"),
				remaining = num(l.remaining, 0, 0, 1e12),
				rate = num(l.rate, 0.003, 0, 0.05),
				perHour = num(l.perHour, 1, 0, 1e12),
			})
		end
	end

	-- Services
	s.services = {}
	local rs = type(raw.services) == "table" and raw.services or {}
	for _, sv in ipairs(Services.list) do
		local r = type(rs[sv.id]) == "table" and rs[sv.id] or {}
		s.services[sv.id] = { enabled = r.enabled ~= false, weight = math.floor(num(r.weight, 50, 0, 100)) }
	end

	-- Réglages
	local st = type(raw.settings) == "table" and raw.settings or {}
	s.settings = {
		autoRepair = st.autoRepair ~= false,
		autoContracts = st.autoContracts == true,
		autoBalance = st.autoBalance == true,
		autoReboot = st.autoReboot ~= false,
		publicVisits = st.publicVisits ~= false,
		minContractPay = num(st.minContractPay, 0, 0, 1e12),
	}

	-- Stats
	s.stats = base.stats
	if type(raw.stats) == "table" then
		for k, v in pairs(base.stats) do
			s.stats[k] = num(raw.stats[k], v, 0, 1e18)
		end
	end

	-- Cosmétiques
	s.cosmetics = Cosmetics.defaults()
	local rco = type(raw.cosmetics) == "table" and raw.cosmetics or {}
	for id, v in pairs(type(rco.owned) == "table" and rco.owned or {}) do
		if v == true and Cosmetics.get(id) then
			s.cosmetics.owned[id] = true
		end
	end
	for slot, id in pairs(type(rco.equipped) == "table" and rco.equipped or {}) do
		local c = Cosmetics.get(id)
		if c and c.slot == slot and s.cosmetics.owned[id] then
			s.cosmetics.equipped[slot] = id
		end
	end

	-- Coopération
	s.coop = {}
	for uid, role in pairs(type(raw.coop) == "table" and raw.coop or {}) do
		if type(uid) == "string" and tonumber(uid) and ROLE_OK[role] then
			s.coop[uid] = role
		end
	end

	-- Reçus déjà traités (anti-doublon des achats Robux), limité en taille
	s.purchases = {}
	local n = 0
	for k, v in pairs(type(raw.purchases) == "table" and raw.purchases or {}) do
		if v == true and type(k) == "string" and n < 500 then
			s.purchases[k] = true
			n += 1
		end
	end
	return s, warnings
end

return Validator
