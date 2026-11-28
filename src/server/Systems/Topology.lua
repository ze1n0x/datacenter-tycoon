--[[
	Topology : graphes logiques du datacenter (fonctions pures, sans effet de bord).
	  - Alimentation : chaque rack est branché automatiquement sur l'armoire électrique la plus proche
	    (même salle, à portée) qui a encore de la capacité et des ports.
	  - Réseau : rack -> (switch ->) routeur, via des câbles posés par le joueur ; ports et débits limités.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalog = require(Shared.Catalog)
local Layout = require(Shared.Layout)

local Topology = {}

local function center(b)
	local def = Catalog.get(b.t)
	local fw, fd = Layout.footprint(def.size[1], def.size[2], b.rot)
	return b.x + fw / 2, b.z + fd / 2
end

function Topology.distance(a, b)
	if a.room == b.room then
		local ax, az = center(a)
		local bx, bz = center(b)
		return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
	end
	-- Salles différentes : distance dans le repère de la parcelle + pénalité de traversée de mur
	local da, db = Catalog.get(a.t), Catalog.get(b.t)
	local afw, afd = Layout.footprint(da.size[1], da.size[2], a.rot)
	local bfw, bfd = Layout.footprint(db.size[1], db.size[2], b.rot)
	local ax, az = Layout.plotCell(a.room, a.x, a.z, afw, afd)
	local bx, bz = Layout.plotCell(b.room, b.x, b.z, bfw, bfd)
	return math.abs(ax - bx) + math.abs(az - bz) + 6
end

-- Longueur d'un câble en cellules (Manhattan, au moins 1)
function Topology.cableLength(a, b)
	if a.room == b.room then
		local ax, az = center(a)
		local bx, bz = center(b)
		return math.max(1, math.ceil(math.abs(ax - bx) + math.abs(az - bz)))
	end
	return math.max(1, math.ceil(Topology.distance(a, b)))
end

local function sortedIds(map)
	local ids = {}
	for id in pairs(map) do
		table.insert(ids, id)
	end
	table.sort(ids)
	return ids
end

-- Répartition de l'alimentation.
-- draws[rackId] = watts demandés. Retourne { rack = {[id] = {cab=id} | {reason=...}}, cabLoad = {[id]=watts} }
function Topology.assignPower(st, draws)
	local cabs, racks = {}, {}
	for id, b in pairs(st.buildings) do
		local def = Catalog.get(b.t)
		if def.cat == "cabinet" and not b.failed then
			cabs[id] = b
		elseif def.cat == "rack" then
			racks[id] = b
		end
	end
	local out = { rack = {}, cabLoad = {}, cabCount = {} }
	for id in pairs(cabs) do
		out.cabLoad[id] = 0
		out.cabCount[id] = 0
	end
	for _, rid in ipairs(sortedIds(racks)) do
		local r = racks[rid]
		local draw = draws[rid] or 0
		local cands = {}
		for cid, c in pairs(cabs) do
			if c.room == r.room then
				local d = Topology.distance(r, c)
				if d <= Catalog.get(c.t).range then
					table.insert(cands, { id = cid, d = d })
				end
			end
		end
		table.sort(cands, function(x, y)
			if x.d ~= y.d then
				return x.d < y.d
			end
			return x.id < y.id
		end)
		if #cands == 0 then
			out.rack[rid] = { reason = "nocab" }
		else
			local placed = false
			for _, cand in ipairs(cands) do
				local def = Catalog.get(cabs[cand.id].t)
				if out.cabLoad[cand.id] + draw <= def.capKW * 1000 and out.cabCount[cand.id] < def.ports then
					out.cabLoad[cand.id] += draw
					out.cabCount[cand.id] += 1
					out.rack[rid] = { cab = cand.id }
					placed = true
					break
				end
			end
			if not placed then
				out.rack[rid] = { reason = "overload" }
			end
		end
	end
	return out
end

-- Évaluation du réseau.
-- demand[rackId] = Mbps que les serveurs du rack voudraient émettre.
-- Retourne info[rackId] = { ok, reason, router, bw (Mbps effectifs avant multiplicateurs), lat (ms) }
-- et un résumé { routers = {[id]={used, ports, sum, uplink}}, switches = {...} }
function Topology.network(st, demand)
	local bl = st.buildings
	local function alive(id)
		local b = id and bl[id]
		return b and not b.failed and b or nil
	end

	-- Admission des liens par ports du dispositif cible
	local links = {} -- targetId -> liste d'ids de bâtiments qui s'y connectent
	for id, b in pairs(bl) do
		if b.link and alive(b.link.to) then
			links[b.link.to] = links[b.link.to] or {}
			table.insert(links[b.link.to], id)
		end
	end
	local admitted = {} -- id -> true si le lien du bâtiment id est admis (ports disponibles)
	for tid, list in pairs(links) do
		table.sort(list)
		local ports = Catalog.get(bl[tid].t).ports
		for i, id in ipairs(list) do
			if i <= ports then
				admitted[id] = true
			end
		end
	end

	local info = {}
	local swPath = {} -- switchId -> { router, cableSpeed, lat }
	for id, b in pairs(bl) do
		local def = Catalog.get(b.t)
		if def.cat == "switch" then
			local p = { ok = false }
			if b.link and admitted[id] then
				local r = alive(b.link.to)
				if r and Catalog.get(r.t).cat == "router" then
					local cable = Catalog.get(b.link.cable)
					p = { ok = true, router = r.id, speed = cable.speed, lat = cable.lat + def.lat + Catalog.get(r.t).lat }
				end
			end
			swPath[id] = p
		end
	end

	local swSum, routerSum = {}, {}
	for id, b in pairs(bl) do
		local def = Catalog.get(b.t)
		if def.cat == "rack" then
			local i = { ok = false, reason = "nolink", bw = 0, lat = 0 }
			if b.link then
				local t = alive(b.link.to)
				if not t then
					i.reason = "down"
				elseif not admitted[id] then
					i.reason = "noport"
				else
					local tdef = Catalog.get(t.t)
					local cable = Catalog.get(b.link.cable)
					if tdef.cat == "router" then
						i = { ok = true, router = t.id, speed = cable.speed, lat = cable.lat + tdef.lat }
					elseif tdef.cat == "switch" then
						local p = swPath[t.id]
						if p and p.ok then
							i = { ok = true, router = p.router, switch = t.id, speed = math.min(cable.speed, p.speed), lat = cable.lat + p.lat }
						else
							i.reason = "down"
						end
					end
				end
			end
			if i.ok then
				local d = math.min(demand[id] or 0, i.speed)
				i.want = d
				if i.switch then
					swSum[i.switch] = (swSum[i.switch] or 0) + d
				else
					routerSum[i.router] = (routerSum[i.router] or 0) + d
				end
			end
			info[id] = i
		end
	end

	-- Facteur de saturation des switches puis des routeurs
	local fSw = {}
	for sid, sum in pairs(swSum) do
		local cap = math.min(Catalog.get(bl[sid].t).bw, swPath[sid].speed)
		fSw[sid] = sum > cap and cap / sum or 1
		local rid = swPath[sid].router
		routerSum[rid] = (routerSum[rid] or 0) + sum * fSw[sid]
	end
	local fR = {}
	for rid, sum in pairs(routerSum) do
		local cap = Catalog.get(bl[rid].t).uplink
		fR[rid] = sum > cap and cap / sum or 1
	end
	for _, i in pairs(info) do
		if i.ok then
			i.bw = i.want * (i.switch and fSw[i.switch] or 1) * (fR[i.router] or 1)
		end
	end
	return info, { fR = fR, fSw = fSw, routerSum = routerSum, swSum = swSum, admitted = admitted }
end

return Topology
