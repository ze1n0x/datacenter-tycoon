--[[
	Network : visualisation logique du réseau (routeurs -> switches -> racks), débits, latence, saturation.
	Câblage automatique des racks non connectés (le client propose, le serveur valide chaque câble).
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalog = require(Shared.Catalog)
local Layout = require(Shared.Layout)
local Util = require(Shared.Util)
local Store = require(Shared.ClientCore.Store)
local Net = require(Shared.ClientCore.Net)

local UI = require(script.Parent.Parent.UI)
local Common = require(script.Parent.Common)
local T = UI.theme

local Network = {}

local function center(b)
	local def = Catalog.get(b.t)
	local fw, fd = Layout.footprint(def.size[1], def.size[2], b.rot)
	if true then
		return Layout.plotCell(b.room, b.x, b.z, fw, fd)
	end
end

local function dist(a, b)
	local ax, az = center(a)
	local bx, bz = center(b)
	return math.abs(ax - bx) + math.abs(az - bz) + (a.room ~= b.room and 6 or 0)
end

-- Meilleur câble débloqué (le plus rapide)
local function bestCable()
	local best
	for _, c in ipairs(Catalog.list("cable")) do
		if not Common.lockReason(c) and (not best or c.speed > best.speed) then
			best = c
		end
	end
	return best
end

local function autoLink()
	local st = Store.state
	local cable = bestCable()
	if not cable then
		return
	end
	local linked, failed = 0, 0
	local usedPorts = {}
	for id, b in pairs(st.buildings) do
		if b.link then
			usedPorts[b.link.to] = (usedPorts[b.link.to] or 0) + 1
		end
	end
	local function target(b, cats)
		local best, bd
		for id, o in pairs(st.buildings) do
			local oc = Catalog.get(o.t).cat
			if cats[oc] and (usedPorts[id] or 0) < Catalog.get(o.t).ports then
				local d = dist(b, o)
				if not bd or d < bd then
					best, bd = o, d
				end
			end
		end
		return best
	end
	-- Switches d'abord (vers routeurs), puis racks (vers switches ou routeurs)
	for _, b in ipairs(Common.sortedBuildings()) do
		local cat = Catalog.get(b.t).cat
		if not b.link and (cat == "switch" or cat == "rack") then
			local t = target(b, cat == "switch" and { router = true } or { switch = true, router = true })
			if t then
				local ok = Net.request("build.link", { from = b.id, to = t.id, cable = cable.id })
				if ok then
					linked += 1
					usedPorts[t.id] = (usedPorts[t.id] or 0) + 1
				else
					failed += 1
				end
			else
				failed += 1
			end
		end
	end
	Store.toast(string.format("Câblage automatique : %d liaison(s) créée(s)%s.", linked, failed > 0 and (", " .. failed .. " impossible(s)") or ""), failed > 0 and "warn" or "ok")
end

local function netLabel(reason)
	return reason == "ok" and "Connecté" or (reason == "noport" and "Plus de port" or (reason == "down" and "Liaison en panne" or "Non câblé"))
end

function Network.render(body, ctx)
	local st = Store.state
	local sim = Store.sim
	local canEdit = Store.can(2)

	local head = UI.card(body)
	UI.text(head, "Réseau du datacenter", { bold = true, size = 15, h = 22 })
	local bwRow = UI.row(head, "Bande passante effective", "--")
	local latRow = UI.row(head, "Latence moyenne", "--")
	local usedRow = UI.row(head, "Utilisation", "--")
	local bwBar = UI.bar(head)
	ctx.live(function(s)
		bwRow.Text = Util.formatBandwidth(s.cap.bw)
		latRow.Text = string.format("%.1f ms", s.latency)
		local used = s.cap.bw > 0 and s.used.bw / s.cap.bw or 0
		usedRow.Text = math.floor(used * 100) .. "% (" .. Util.formatBandwidth(s.used.bw) .. ")"
		bwBar.set(used, used > 0.9 and T.warn or T.accent)
	end)
	UI.button(head, "Câbler automatiquement les équipements non connectés", function()
		autoLink()
	end, { style = "primary", disabled = not canEdit })
	UI.text(head, "Un rack se relie à un switch ou à un routeur ; un switch se relie à un routeur. Les ports et débits du matériel limitent la capacité.", { size = 11, color = T.muted })

	local routers = Common.sortedBuildings("router")
	if #routers == 0 then
		UI.text(body, "⚠ Aucun routeur : sans uplink vers l'opérateur, vos serveurs ne peuvent rien vendre. Placez un routeur depuis Construction.", { color = T.warn })
	end

	-- Arborescence : routeur -> switches -> racks
	local children = {} -- id cible -> liste de bâtiments reliés
	for id, b in pairs(st.buildings) do
		if b.link then
			children[b.link.to] = children[b.link.to] or {}
			table.insert(children[b.link.to], b)
		end
	end
	for _, list in pairs(children) do
		table.sort(list, function(a, b)
			return tonumber(string.sub(a.id, 2)) < tonumber(string.sub(b.id, 2))
		end)
	end

	local function rackRow(parent, rack, indent)
		local info = sim and sim.racks[rack.id]
		local row = UI.frame(parent, { size = UDim2.new(1, -indent, 0, 34), color = T.surface3, round = true })
		row.Position = UDim2.new(0, indent, 0, 0)
		UI.text(row, Catalog.get(rack.t).name .. " · salle " .. rack.room, { size = 12, h = 34, position = UDim2.new(0, 10, 0, 0), width = UDim2.new(0.45, 0, 1, 0), wrap = false })
		local txt = info and (info.net == "ok" and (Util.formatBandwidth(info.bw) .. " · " .. string.format("%.1f ms", info.lat)) or netLabel(info.net)) or "--"
		UI.text(row, txt, { size = 11, color = info and info.net == "ok" and T.ok or T.warn, h = 34, position = UDim2.new(0.45, 0, 0, 0), width = UDim2.new(0.55, -60, 1, 0), align = Enum.TextXAlignment.Right, wrap = false })
		if rack.link then
			UI.button(row, "✕", function()
				Net.act("build.unlink", { id = rack.id })
			end, { size = UDim2.new(0, 22, 0, 22), position = UDim2.new(1, -28, 0, 6), disabled = not canEdit, style = "danger" })
		end
	end

	local function deviceCard(parent, dev, indent)
		local def = Catalog.get(dev.t)
		local card = UI.card(parent, { gap = 4 })
		local used = children[dev.id] and #children[dev.id] or 0
		local status = sim and sim.net and nil
		UI.text(card, string.format("%s · salle %d%s", def.name, dev.room, dev.failed and "  — EN PANNE" or ""), { bold = true, size = 13, h = 20, color = dev.failed and T.error or T.text })
		local detail
		if def.cat == "router" then
			detail = string.format("uplink %s · %d / %d ports · %.1f ms", Util.formatBandwidth(def.uplink), used, def.ports, def.lat)
		else
			detail = string.format("fond de panier %s · %d / %d ports · %.2f ms", Util.formatBandwidth(def.bw), used, def.ports, def.lat)
		end
		UI.text(card, detail, { size = 11, color = T.muted })
		if dev.failed then
			UI.button(card, "Réparer", function()
				Net.act("hw.repair", { key = dev.id })
			end, { style = "ok", disabled = not canEdit })
		end
		if def.cat == "router" and sim and sim.net and sim.net.routers[dev.id] then
			local sum = sim.net.routers[dev.id]
			local load = sum / def.uplink
			local b = UI.bar(card)
			b.set(load, load > 0.9 and T.warn or T.accent)
			UI.text(card, string.format("Charge de l'uplink : %s (%d%%)", Util.formatBandwidth(sum), math.floor(load * 100)), { size = 11, color = T.muted, h = 14 })
		end
		return card
	end

	for _, r in ipairs(routers) do
		local rc = deviceCard(body, r, 0)
		for _, child in ipairs(children[r.id] or {}) do
			local cdef = Catalog.get(child.t)
			if cdef.cat == "switch" then
				local sc = deviceCard(rc, child, 12)
				UI.button(sc, "Délier ce switch", function()
					Net.act("build.unlink", { id = child.id })
				end, { disabled = not canEdit, style = "danger" })
				for _, rack in ipairs(children[child.id] or {}) do
					rackRow(sc, rack, 12)
				end
			else
				rackRow(rc, child, 12)
			end
		end
	end

	-- Équipements non connectés
	local orphan = {}
	for _, b in ipairs(Common.sortedBuildings()) do
		local cat = Catalog.get(b.t).cat
		if (cat == "rack" or cat == "switch") and not b.link then
			table.insert(orphan, b)
		end
	end
	if #orphan > 0 then
		UI.section(body, "Équipements non connectés")
		for _, b in ipairs(orphan) do
			local cat = Catalog.get(b.t).cat
			if cat == "rack" then
				rackRow(body, b, 0)
			else
				deviceCard(body, b, 0)
			end
		end
	end
end

return Network
