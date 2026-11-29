--[[
	Dashboard : état général, niveau d'entreprise, objectifs, alertes, températures, ressources.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Util = require(Shared.Util)
local Tiers = require(Shared.Tiers)
local Services = require(Shared.Services)
local Store = require(Shared.ClientCore.Store)
local Net = require(Shared.ClientCore.Net)

local UI = require(script.Parent.Parent.UI)
local T = UI.theme

local Dashboard = {}

local function countServers(st)
	local n = 0
	for _, b in pairs(st.buildings) do
		if b.servers then
			n += #b.servers
		end
	end
	return n
end

-- Objectifs de progression (guidage) : (libellé, courant, cible)
local function goals(st)
	local servers = countServers(st)
	local doneResearch = Util.count(st.research.done)
	return {
		{ "Avoir 5 serveurs", servers, 5 },
		{ "Gagner 10 000 $ de revenus cumulés", st.totalEarned, 10000 },
		{ "Terminer une recherche", doneResearch, 1 },
		{ "Embaucher un employé", #st.employees, 1 },
		{ "Terminer un contrat client", st.contracts.completed, 1 },
		{ "Avoir 15 serveurs", servers, 15 },
		{ "Gagner 250 000 $ de revenus cumulés", st.totalEarned, 250000 },
		{ "Atteindre le niveau Datacenter professionnel", st.tier, 3 },
		{ "Terminer 10 recherches", doneResearch, 10 },
		{ "Avoir 60 serveurs", servers, 60 },
		{ "Gagner 10 M$ de revenus cumulés", st.totalEarned, 1e7 },
		{ "Atteindre l'infrastructure internationale", st.tier, 5 },
	}
end

function Dashboard.render(body, ctx)
	local st = Store.state
	local tier = Tiers.get(st.tier)

	-- Niveau d'entreprise
	local card = UI.card(body)
	UI.text(card, "NIVEAU " .. st.tier .. " / " .. Tiers.max(), { size = 10, bold = true, color = T.muted, h = 14 })
	local tierIcons = { "🛖", "🏠", "🏢", "🏫", "🚀" }
	UI.text(card, tierIcons[st.tier] .. "  " .. tier.name, { size = 18, bold = true, h = 28 })
	local cs = card:FindFirstChildOfClass("UIStroke")
	if cs then
		cs.Color = tier.style.trim
		cs.Thickness = 4
	end
	UI.text(card, tier.desc, { size = 12, color = T.muted })
	local nextT = Tiers.list[st.tier + 1]
	if nextT then
		local servers = countServers(st)
		UI.text(card, "Prochain niveau : " .. nextT.name, { size = 12, bold = true })
		local function req(label, have, need, money)
			local ok = have >= need
			local txt = money and (Util.formatMoney(have) .. " / " .. Util.formatMoney(need)) or (tostring(math.floor(have)) .. " / " .. tostring(need))
			local r = UI.row(card, label, txt, { color = ok and T.ok or T.text })
		end
		req("Serveurs", servers, nextT.needServers)
		req("Revenus cumulés", st.totalEarned, nextT.needEarned, true)
		req("Coût du passage", st.money, nextT.cost, true)
		local can = Store.can(3)
		UI.button(card, "Passer au niveau suivant (" .. Util.formatMoney(nextT.cost) .. ")", function()
			local ok = Net.act("tier.upgrade", nil, "Niveau supérieur atteint !")
		end, { style = "primary", disabled = not can })
	else
		UI.text(card, "Niveau maximal atteint. Vous dominez l'industrie.", { color = T.ok })
	end

	-- Indicateurs en direct
	UI.section(body, "Supervision en direct")
	local grid = UI.card(body)
	local rows = {}
	local function liveRow(key, label)
		rows[key] = UI.row(grid, label, "--")
	end
	liveRow("rev", "Revenus")
	liveRow("exp", "Dépenses")
	liveRow("net", "Résultat net")
	liveRow("util", "Charge de calcul")
	liveRow("power", "Électricité")
	liveRow("uptime", "Disponibilité")
	liveRow("rep", "Réputation")
	local powerBar = UI.bar(grid, { color = T.accent })
	UI.text(grid, "Charge électrique (par rapport à la capacité)", { size = 10, color = T.muted, h = 12 })

	UI.section(body, "Salles")
	local roomsHost = UI.vstack(body, { gap = 6 })
	UI.section(body, "Alertes")
	local alertsHost = UI.vstack(body, { gap = 4 })

	ctx.live(function(sim)
		rows.rev.Text = Util.formatMoney(sim.revenueH) .. "/h"
		rows.exp.Text = Util.formatMoney(sim.exp.total) .. "/h"
		rows.net.Text = (sim.netH >= 0 and "+" or "") .. Util.formatMoney(sim.netH) .. "/h"
		rows.net.TextColor3 = sim.netH >= 0 and T.ok or T.error
		rows.util.Text = math.floor(sim.util * 100) .. "%"
		rows.power.Text = Util.formatPower(sim.power.demandW) .. " / " .. Util.formatPower(sim.power.supplyW)
		rows.uptime.Text = string.format("%.1f%%", sim.uptime * 100)
		rows.uptime.TextColor3 = sim.uptime < 0.9 and T.warn or T.text
		rows.rep.Text = string.format("%.1f / 100", sim.rep)
		local frac = sim.power.supplyW > 0 and sim.power.demandW / sim.power.supplyW or 0
		powerBar.set(frac, frac > 1 and T.error or (frac > 0.85 and T.warn or T.accent))

		roomsHost:ClearAllChildren()
		UI.listLayout(roomsHost, 6)
		for i, r in ipairs(sim.rooms) do
			local row = UI.frame(roomsHost, { size = UDim2.new(1, 0, 0, 44), color = T.surface2, round = true, stroke = true })
			UI.text(row, string.format("Salle %d", i), { bold = true, h = 20, position = UDim2.new(0, 10, 0, 4), width = UDim2.new(0.4, 0, 0, 20) })
			local tcol = r.tripped and T.error or (r.temp >= 45 and T.error or (r.temp >= 35 and T.warn or T.ok))
			UI.text(row, Util.formatTemp(r.temp) .. (r.tripped and " · ARRÊT" or ""), { bold = true, color = tcol, h = 20, position = UDim2.new(0.4, 0, 0, 4), width = UDim2.new(0.6, -10, 0, 20), align = Enum.TextXAlignment.Right })
			local b = UI.bar(row, { size = UDim2.new(1, -20, 0, 5), color = tcol })
			b.frame.Position = UDim2.new(0, 10, 0, 30)
			b.set((r.temp - 18) / 50, tcol)
			if r.tripped then
				UI.button(row, "Redémarrer", function()
					Net.act("hw.rebootRoom", { room = i }, "Salle redémarrée")
				end, { size = UDim2.new(0, 84, 0, 20), position = UDim2.new(0.4, 0, 0, 22), style = "ok", disabled = not Store.can(2) })
			end
			UI.text(row, string.format("chaleur %s · refroidissement %s", Util.formatPower(r.heatKW * 1000), Util.formatPower(r.coolKW * 1000)), { size = 10, color = T.muted, h = 12, position = UDim2.new(0, 10, 0, 18), width = UDim2.new(1, -20, 0, 12), wrap = false })
		end

		alertsHost:ClearAllChildren()
		UI.listLayout(alertsHost, 4)
		if #sim.alerts == 0 then
			UI.text(alertsHost, "Aucune alerte. Tous les systèmes sont nominaux.", { color = T.ok, size = 12 })
		end
		for _, a in ipairs(sim.alerts) do
			local f = UI.frame(alertsHost, { size = UDim2.new(1, 0, 0, 0), color = T.surface2, round = true, auto = true })
			UI.frame(f, { size = UDim2.new(0, 3, 1, 0), color = UI.statusColor(a.sev) })
			local t = UI.text(f, a.text, { size = 12, width = UDim2.new(1, -20, 0, 0) })
			t.Position = UDim2.new(0, 12, 0, 0)
			UI.pad(f, 0, 6, 0, 6)
		end
	end)

	-- Objectifs
	UI.section(body, "Objectifs")
	local shown = 0
	for _, g in ipairs(goals(st)) do
		local done = g[2] >= g[3]
		if not done and shown < 4 then
			shown += 1
			local c = UI.card(body, { gap = 4 })
			UI.text(c, g[1], { size = 12, bold = true })
			local b = UI.bar(c)
			b.set(g[2] / g[3])
			UI.text(c, Util.formatNumber(g[2]) .. " / " .. Util.formatNumber(g[3]), { size = 10, color = T.muted, h = 12 })
		end
	end
	if shown == 0 then
		UI.text(body, "Tous les objectifs sont accomplis !", { color = T.ok })
	end

	-- Aide
	UI.section(body, "Guide rapide")
	local help = UI.card(body)
	UI.text(help, "1. Les serveurs doivent être alimentés (armoire électrique à portée), refroidis et reliés par câble à un routeur.\n2. Installez CPU, RAM et disque dans chaque serveur (menu Matériel).\n3. Vendez de la capacité (Services & contrats) et réinvestissez.\n4. Surveillez la température et l'électricité : une panne coûte cher.\nTab : vue aérienne · Menu Construction : placer, déplacer, câbler.", { size = 12, color = T.muted })
end

return Dashboard
