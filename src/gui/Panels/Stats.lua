--[[
	Stats : statistiques détaillées (capacités, utilisation, historique de l'entreprise).
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Services = require(Shared.Services)
local Util = require(Shared.Util)
local Store = require(Shared.ClientCore.Store)

local UI = require(script.Parent.Parent.UI)
local T = UI.theme

local Panel = {}

local function fmtRes(r, v)
	if r == "bw" then
		return Util.formatBandwidth(v)
	elseif r == "ram" then
		return Util.formatNumber(v) .. " Go"
	elseif r == "sto" then
		return Util.formatNumber(v) .. " u."
	elseif r == "gpu" then
		return Util.formatNumber(v) .. " GU"
	end
	return Util.formatNumber(v) .. " CU"
end

function Panel.render(body, ctx)
	local st = Store.state

	UI.section(body, "Capacité et utilisation (en direct)")
	local card = UI.card(body)
	local bars = {}
	for _, r in ipairs(Services.resources) do
		local label = UI.row(card, Services.resourceNames[r], "--")
		local bar = UI.bar(card)
		bars[r] = { label = label, bar = bar }
	end
	ctx.live(function(sim)
		for r, o in pairs(bars) do
			local cap, used = sim.cap[r] or 0, sim.used[r] or 0
			o.label.Text = fmtRes(r, used) .. " / " .. fmtRes(r, cap)
			local f = cap > 0 and used / cap or 0
			o.bar.set(f, f > 0.92 and T.warn or T.accent)
		end
	end)

	UI.section(body, "Entreprise")
	local c = UI.card(body)
	local s = st.stats
	UI.row(c, "Temps de jeu", Util.formatDuration(s.playTime))
	UI.row(c, "Revenus cumulés", Util.formatMoney(st.totalEarned))
	UI.row(c, "Dépenses cumulées", Util.formatMoney(s.totalExpenses))
	UI.row(c, "Serveurs achetés", tostring(math.floor(s.serversBuilt)))
	UI.row(c, "Pannes subies", tostring(math.floor(s.failures)))
	UI.row(c, "Réparations", tostring(math.floor(s.repairs)))
	UI.row(c, "Contrats terminés", tostring(st.contracts.completed))
	UI.row(c, "Contrats échoués", tostring(st.contracts.failed))
	UI.row(c, "Pic de puissance de calcul", Util.formatNumber(s.peakCompute) .. " CU")
	UI.row(c, "Disponibilité moyenne", s.uptimeN > 0 and string.format("%.2f%%", s.uptimeSum / s.uptimeN * 100) or "--")
	UI.row(c, "Recherches terminées", tostring(Util.count(st.research.done)))
	UI.row(c, "Employés", tostring(#st.employees))

	UI.section(body, "Statut de la simulation")
	local c2 = UI.card(body)
	local lines = {}
	for _, key in ipairs({ "Serveurs en ligne", "Serveurs en panne", "Serveurs incomplets", "Latence", "Valeur du matériel" }) do
		lines[key] = UI.row(c2, key, "--")
	end
	ctx.live(function(sim)
		lines["Serveurs en ligne"].Text = tostring(sim.servers.online)
		lines["Serveurs en panne"].Text = tostring(sim.servers.failed)
		lines["Serveurs incomplets"].Text = tostring(sim.servers.incomplete)
		lines["Latence"].Text = string.format("%.1f ms", sim.latency)
		lines["Valeur du matériel"].Text = Util.formatMoney(sim.hwValue)
	end)
end

return Panel
