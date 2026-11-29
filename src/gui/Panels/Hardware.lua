--[[
	Hardware : détail des racks, serveurs et composants installés ; achat/installation/retrait/réparation.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local Hardware = require(Shared.Hardware)
local Util = require(Shared.Util)
local Store = require(Shared.ClientCore.Store)
local Net = require(Shared.ClientCore.Net)

local UI = require(script.Parent.Parent.UI)
local Common = require(script.Parent.Common)
local T = UI.theme

local HW = {}

local view = { server = nil, cat = nil, addServer = false }

local CATS = {
	{ cat = "cpu", title = "Processeurs" },
	{ cat = "ram", title = "Mémoire" },
	{ cat = "gpu", title = "Cartes graphiques" },
	{ cat = "storage", title = "Stockage" },
}

local function rackList(body)
	UI.text(body, "Choisissez un rack (ou cliquez-en un dans le monde avec l'outil Inspecter).", { color = T.muted, size = 12 })
	local racks = Common.sortedBuildings("rack")
	if #racks == 0 then
		UI.text(body, "Aucun rack. Placez-en un depuis le menu Construction.", { color = T.warn })
	end
	local sim = Store.sim
	for _, b in ipairs(racks) do
		local def = Catalog.get(b.t)
		local rs = Hardware.rackStats(b)
		local info = sim and sim.racks[b.id]
		local card = UI.card(body, { gap = 4 })
		local head = UI.frame(card, { size = UDim2.new(1, 0, 0, 22), color = T.surface2 })
		head.BackgroundTransparency = 1
		UI.text(head, string.format("%s · salle %d", def.name, b.room), { bold = true, h = 22, width = UDim2.new(0.6, 0, 1, 0), wrap = false })
		if info then
			UI.pill(head, Common.statusText(info.status), Common.statusColor(info.status)).Position = UDim2.new(1, -90, 0, 1)
		end
		UI.text(card, string.format("%d / %dU · %d serveur(s) · %s / %s · valeur %s", rs.usedU, rs.maxU, #b.servers, Util.formatPower(rs.watts), Util.formatPower(rs.maxW), Util.formatMoney(rs.value)), { size = 11, color = T.muted })
		if info and (info.power ~= "ok" or info.net ~= "ok") then
			local why = {}
			if info.power ~= "ok" then
				table.insert(why, info.power == "overload" and "armoire saturée" or "aucune armoire à portée")
			end
			if info.net ~= "ok" then
				table.insert(why, info.net == "nolink" and "pas de câble réseau" or (info.net == "noport" and "plus de port" or "liaison réseau en panne"))
			end
			UI.text(card, "⚠ " .. table.concat(why, " · "), { size = 11, color = T.warn })
		end
		UI.button(card, "Ouvrir", function()
			view.server, view.cat, view.addServer = nil, nil, false
			Store.select(b.id)
		end, { style = "primary" })
	end
end

local function componentSection(parent, rack, srv, canEdit)
	local st = Store.state
	local chassis = Catalog.get(srv.sv)
	for _, c in ipairs(CATS) do
		local key = Hardware.LIST_KEY[c.cat]
		local used, max = Hardware.slotInfo(srv, c.cat)
		local box = UI.vstack(parent, { gap = 4 })
		local head = UI.hstack(box, { h = 24, gap = 8 })
		UI.text(head, string.format("%s (%d/%d)", c.title, used, max), { size = 12, bold = true, h = 24, width = UDim2.new(0, 190, 0, 24), wrap = false })
		if max > 0 then
			UI.button(head, view.cat == c.cat and "Fermer" or "+ Installer", function()
				if view.cat == c.cat then
					view.cat = nil
				else
					view.cat = c.cat
				end
				Store.changed:fire("state")
			end, { h = 22, disabled = not canEdit or used >= max, textSize = 11 })
		end
		for i, id in ipairs(srv[key]) do
			local it = Catalog.get(id)
			local row = UI.hstack(box, { h = 22, gap = 6 })
			UI.text(row, "• " .. it.name .. "  " .. Common.statsText(it):match("^[^·]+"), { size = 11, color = T.muted, h = 22, width = UDim2.new(1, -100, 0, 22), wrap = false })
			UI.button(row, "Retirer", function()
				Net.act("hw.uninstall", { rack = rack.id, server = srv.id, cat = c.cat, index = i })
			end, { h = 20, style = "danger", disabled = not canEdit, textSize = 10 })
		end
		if view.cat == c.cat and canEdit then
			for _, it in ipairs(Catalog.list(c.cat)) do
				local lock = Common.lockReason(it)
				if not lock then
					Common.itemCard(box, it, {
						action = "Installer",
						disabled = used >= max or st.money < it.price,
						note = st.money < it.price and "Fonds insuffisants" or nil,
						onAction = function()
							Net.act("hw.install", { rack = rack.id, server = srv.id, item = it.id })
						end,
					})
				end
			end
		end
	end
end

local function rackDetail(body, rack)
	local st = Store.state
	local def = Catalog.get(rack.t)
	local canEdit = Store.can(2)
	local sim = Store.sim
	local rs = Hardware.rackStats(rack)

	UI.button(body, "← Retour à la liste", function()
		view.server, view.cat, view.addServer = nil, nil, false
		Store.selectedRack = nil
		Store.changed:fire("state")
	end)
	local head = UI.card(body)
	UI.text(head, string.format("%s · salle %d", def.name, rack.room), { bold = true, size = 15, h = 22 })
	UI.row(head, "Unités utilisées", rs.usedU .. " / " .. rs.maxU .. "U")
	UI.row(head, "Puissance nominale", Util.formatPower(rs.watts) .. " / " .. Util.formatPower(rs.maxW))
	UI.row(head, "Valeur", Util.formatMoney(rs.value))
	local info = sim and sim.racks[rack.id]
	if info then
		UI.row(head, "État", Common.statusText(info.status), { color = Common.statusColor(info.status) })
		UI.row(head, "Alimentation", info.power == "ok" and "OK" or (info.power == "overload" and "Armoire saturée" or "Aucune armoire à portée"), { color = info.power == "ok" and T.ok or T.warn })
		UI.row(head, "Réseau", info.net == "ok" and (Util.formatBandwidth(info.bw) .. " · " .. string.format("%.1f ms", info.lat)) or "Non connecté", { color = info.net == "ok" and T.ok or T.warn })
	end

	UI.button(body, view.addServer and "Fermer le catalogue" or "+ Ajouter un serveur", function()
		view.addServer = not view.addServer
		Store.changed:fire("state")
	end, { style = "primary", disabled = not canEdit })
	if view.addServer then
		for _, it in ipairs(Catalog.list("server")) do
			if not Common.lockReason(it) then
				local fits = rs.usedU + it.u <= rs.maxU
				Common.itemCard(body, it, {
					action = "Acheter et installer",
					disabled = not fits or st.money < it.price,
					note = (not fits and "Pas assez de place (U)") or (st.money < it.price and "Fonds insuffisants") or nil,
					onAction = function()
						Net.act("hw.addServer", { rack = rack.id, sv = it.id })
					end,
				})
			end
		end
	end

	for _, srv in ipairs(rack.servers) do
		local ch = Catalog.get(srv.sv)
		local s = Hardware.serverStats(srv)
		local status = sim and sim.srv[srv.id] or "offline"
		local card = UI.card(body, { gap = 5 })
		local head2 = UI.frame(card, { size = UDim2.new(1, 0, 0, 22), color = T.surface2 })
		head2.BackgroundTransparency = 1
		UI.text(head2, ch.name .. "  (" .. ch.u .. "U)", { bold = true, size = 13, h = 22, width = UDim2.new(0.65, 0, 1, 0), wrap = false })
		UI.pill(head2, srv.off and "Éteint" or Common.statusText(status), srv.off and T.muted or Common.statusColor(status)).Position = UDim2.new(1, -90, 0, 1)
		UI.text(card, string.format("CPU %.0f CU · GPU %d GU · RAM %d Go · Stockage %s TB · %s · fiabilité %.1f%%", s.cpu, s.gpu, s.ramGB, Util.round(s.tb, 1), Util.formatPower(s.watts), s.rel * 100), { size = 11, color = T.muted })
		if not s.complete then
			UI.text(card, "⚠ Incomplet : il faut au moins un CPU, de la RAM et un disque pour fonctionner.", { size = 11, color = T.warn })
		elseif s.ramFactor < 1 then
			UI.text(card, string.format("⚠ RAM insuffisante : performance limitée à %d%% (0.6 Go par CU recommandé).", math.floor(s.ramFactor * 100)), { size = 11, color = T.warn })
		end
		local row = UI.hstack(card, { h = 28, gap = 6 })
		if srv.failed then
			local repairing = sim and sim.repairs[srv.id]
			if repairing then
				UI.text(row, string.format("Réparation en cours : %ds", math.ceil(repairing)), { color = T.warn, h = 28, width = UDim2.new(0, 220, 0, 28) })
			else
				UI.button(row, "Réparer (" .. Util.formatMoney(math.floor(s.value * Config.REPAIR_RATIO)) .. ")", function()
					Net.act("hw.repair", { key = srv.id })
				end, { style = "ok", disabled = not canEdit })
			end
		else
			UI.button(row, srv.off and "Allumer" or "Éteindre", function()
				Net.act("hw.toggle", { rack = rack.id, server = srv.id })
			end, { disabled = not canEdit })
		end
		UI.button(row, view.server == srv.id and "Masquer les composants" or "Composants", function()
			if view.server == srv.id then
				view.server = nil
			else
				view.server = srv.id
			end
			view.cat = nil
			Store.changed:fire("state")
		end)
		UI.button(row, "Retirer", function()
			Net.act("hw.removeServer", { rack = rack.id, server = srv.id })
		end, { style = "danger", disabled = not canEdit })
		if view.server == srv.id then
			componentSection(card, rack, srv, canEdit)
		end
	end
end

function HW.render(body, ctx)
	local rack = Store.selectedRack and Store.state.buildings[Store.selectedRack]
	if rack and rack.servers then
		rackDetail(body, rack)
	else
		Store.selectedRack = nil
		rackList(body)
	end
end

return HW
