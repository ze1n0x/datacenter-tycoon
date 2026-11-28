--[[
	Business : services commerciaux (répartition de la capacité) et contrats clients.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Services = require(Shared.Services)
local Research = require(Shared.Research)
local Tiers = require(Shared.Tiers)
local Util = require(Shared.Util)
local Store = require(Shared.ClientCore.Store)
local Net = require(Shared.ClientCore.Net)

local UI = require(script.Parent.Parent.UI)
local T = UI.theme

local Panel = {}

local tab = "services"

local function needText(need)
	local parts = {}
	for _, r in ipairs(Services.resources) do
		if need[r] and need[r] > 0 then
			local v = need[r]
			local s = r == "bw" and Util.formatBandwidth(v) or (r == "ram" and (Util.formatNumber(v) .. " Go") or (r == "sto" and (Util.round(v, 2) .. " u.") or (Util.formatNumber(v))))
			table.insert(parts, (Services.resourceNames[r]:match("^%S+") or r) .. " " .. s)
		end
	end
	return table.concat(parts, " · ")
end

function Panel.render(body, ctx)
	local st = Store.state
	local canEdit = Store.can(3)

	local row = UI.hstack(body, { h = 30, gap = 4 })
	for _, t in ipairs({ { "services", "Services" }, { "offers", "Offres de contrat" }, { "active", "Contrats actifs" } }) do
		UI.button(row, t[2], function()
			tab = t[1]
			Store.changed:fire("state")
		end, { style = tab == t[1] and "primary" or "ghost" })
	end

	if tab == "services" then
		UI.text(body, "La capacité non réservée par des contrats est répartie entre vos services selon leur poids. La demande dépend de votre niveau, réputation et recherches.", { size = 11, color = T.muted })
		for _, s in ipairs(Services.list) do
			local unlocked = Services.isUnlocked(st, s.id)
			local cfg = st.services[s.id]
			local c = UI.card(body, { gap = 4 })
			local head = UI.frame(c, { size = UDim2.new(1, 0, 0, 22), color = T.surface2 })
			head.BackgroundTransparency = 1
			UI.text(head, s.name, { bold = true, size = 13, h = 22, width = UDim2.new(1, -150, 1, 0), wrap = false })
			if unlocked then
				UI.button(head, cfg.enabled and "ACTIF" or "ARRÊTÉ", function()
					Net.act("svc.set", { id = s.id, enabled = not cfg.enabled })
				end, { style = cfg.enabled and "ok" or "ghost", size = UDim2.new(0, 80, 0, 22), position = UDim2.new(1, -80, 0, 0), disabled = not canEdit })
			end
			UI.text(c, s.desc, { size = 11, color = Color3.fromRGB(170, 180, 194) })
			UI.text(c, "Un lot : " .. needText(s.need) .. " → " .. Util.formatMoney(s.price) .. "/h", { size = 11, color = T.muted })
			if not unlocked then
				local why = st.tier < s.tier and ("Niveau requis : " .. Tiers.get(s.tier).short) or ("Recherche requise : " .. Research.get(s.req).name)
				UI.text(c, why, { size = 11, color = T.warn })
			else
				local info = UI.text(c, "", { size = 11, color = T.accent })
				ctx.live(function(sim)
					local sv = sim.services[s.id]
					if sv then
						info.Text = string.format("Demande %.1f lots · vendus %.1f · revenu %s/h", sv.demand, sv.sold, Util.formatMoney(sv.revenue))
					else
						info.Text = "Service arrêté"
					end
				end)
				local w = UI.hstack(c, { h = 26, gap = 8 })
				UI.text(w, "Poids de répartition", { size = 11, color = T.muted, h = 26, width = UDim2.new(0, 130, 0, 26), wrap = false })
				if canEdit then
					UI.stepper(w, cfg.weight, 10, 0, 100, function(v)
						Net.act("svc.set", { id = s.id, weight = v })
					end, function(v)
						return v .. "%"
					end)
				else
					UI.text(w, cfg.weight .. "%", { h = 26, width = UDim2.new(0, 60, 0, 26) })
				end
			end
		end
	elseif tab == "offers" then
		local nActive = #st.contracts.active
		UI.text(body, string.format("Contrats actifs : %d / 8. Un contrat réserve de la capacité, paie à chaque instant où il est satisfait, et exige une disponibilité minimale (sinon pénalité).", nActive), { size = 11, color = T.muted })
		if #Store.offers == 0 then
			UI.text(body, "Aucune offre pour le moment.", { color = T.muted })
		end
		for _, o in ipairs(Store.offers) do
			local s = Services.byId[o.service]
			local c = UI.card(body, { gap = 4 })
			local head = UI.frame(c, { size = UDim2.new(1, 0, 0, 22), color = T.surface2 })
			head.BackgroundTransparency = 1
			UI.text(head, o.customer, { bold = true, size = 13, h = 22, width = UDim2.new(0.6, 0, 1, 0), wrap = false })
			UI.text(head, Util.formatMoney(o.pay) .. "/h", { bold = true, size = 13, color = T.accent, h = 22, width = UDim2.new(0.4, 0, 1, 0), position = UDim2.new(0.6, 0, 0, 0), align = Enum.TextXAlignment.Right })
			UI.text(c, s.name .. " · " .. o.hours .. " h", { size = 12 })
			UI.text(c, "Exige : " .. needText(o.need), { size = 11, color = T.muted })
			UI.text(c, string.format("Disponibilité ≥ %.1f%% · latence ≤ %d ms · pénalité %s", o.minUptime, o.maxLatency, Util.formatMoney(o.penalty)), { size = 11, color = T.muted })
			UI.button(c, "Accepter", function()
				Net.act("contract.accept", { id = o.id }, "Contrat accepté")
			end, { style = "primary", disabled = not canEdit or nActive >= 8 })
		end
	else
		if #st.contracts.active == 0 then
			UI.text(body, "Aucun contrat actif.", { color = T.muted })
		end
		for _, c0 in ipairs(st.contracts.active) do
			local c = UI.card(body, { gap = 4 })
			local head = UI.frame(c, { size = UDim2.new(1, 0, 0, 22), color = T.surface2 })
			head.BackgroundTransparency = 1
			UI.text(head, c0.customer, { bold = true, size = 13, h = 22, width = UDim2.new(0.6, 0, 1, 0), wrap = false })
			local pill = UI.pill(head, "…", T.muted)
			pill.Position = UDim2.new(1, -100, 0, 1)
			UI.text(c, Services.byId[c0.service].name .. " · " .. Util.formatMoney(c0.pay) .. "/h", { size = 12 })
			UI.text(c, "Exige : " .. needText(c0.need), { size = 11, color = T.muted })
			local bar = UI.bar(c)
			local info = UI.text(c, "", { size = 11, color = T.muted })
			ctx.live(function(sim)
				local ci = sim.contracts[c0.id]
				if ci then
					pill.Text = ci.ok and "SATISFAIT" or "NON SATISFAIT"
					pill.TextColor3 = ci.ok and T.ok or T.error
					pill.BackgroundColor3 = ci.ok and T.ok or T.error
					bar.set(1 - ci.hoursLeft / c0.hours)
					info.Text = string.format("Disponibilité %.1f%% (objectif %.1f%%) · reste %.1f h", ci.ratio, c0.minUptime, math.max(0, ci.hoursLeft))
				end
			end)
			UI.button(c, "Résilier (pénalité " .. Util.formatMoney(c0.penalty * 0.5) .. ")", function()
				Net.act("contract.cancel", { id = c0.id })
			end, { style = "danger", disabled = not canEdit })
		end
	end
end

return Panel
