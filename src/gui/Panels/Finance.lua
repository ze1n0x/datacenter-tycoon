--[[
	Finance : revenus, dépenses, prêts fictifs, raccordement électrique, niveau d'entreprise.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalog = require(Shared.Catalog)
local Economy = require(Shared.Economy)
local Tiers = require(Shared.Tiers)
local Util = require(Shared.Util)
local Store = require(Shared.ClientCore.Store)
local Net = require(Shared.ClientCore.Net)

local UI = require(script.Parent.Parent.UI)
local T = UI.theme

local Panel = {}

function Panel.render(body, ctx)
	local st = Store.state
	local canEdit = Store.can(3)

	local pl = UI.card(body)
	UI.text(pl, "Compte d'exploitation (par heure de jeu)", { bold = true, size = 14, h = 20 })
	local rows = {}
	for _, r in ipairs({
		{ "spot", "Revenus services" }, { "contracts", "Revenus contrats" },
		{ "elec", "Électricité" }, { "fuel", "Carburant (générateurs)" }, { "salary", "Salaires" },
		{ "maint", "Maintenance du matériel" }, { "upkeep", "Loyer des salles" }, { "interest", "Intérêts des prêts" },
		{ "principal", "Remboursement des prêts" }, { "net", "Résultat net" },
	}) do
		rows[r[1]] = UI.row(pl, r[2], "--")
	end
	local nw = UI.row(pl, "Valeur nette de l'entreprise", "--")
	ctx.live(function(s)
		rows.spot.Text = Util.formatMoney(s.spotRevH)
		rows.spot.TextColor3 = T.ok
		rows.contracts.Text = Util.formatMoney(s.contractPayH)
		rows.contracts.TextColor3 = T.ok
		rows.elec.Text = "-" .. Util.formatMoney(s.exp.elec)
		rows.fuel.Text = "-" .. Util.formatMoney(s.exp.fuel)
		rows.salary.Text = "-" .. Util.formatMoney(s.exp.salary)
		rows.maint.Text = "-" .. Util.formatMoney(s.exp.maint)
		rows.upkeep.Text = "-" .. Util.formatMoney(s.exp.upkeep)
		rows.interest.Text = "-" .. Util.formatMoney(s.exp.interest)
		rows.principal.Text = "-" .. Util.formatMoney(s.exp.principal)
		rows.net.Text = (s.netH >= 0 and "+" or "") .. Util.formatMoney(s.netH)
		rows.net.TextColor3 = s.netH >= 0 and T.ok or T.error
		nw.Text = Util.formatMoney(s.netWorth)
	end)

	-- Raccordement électrique
	UI.section(body, "Capacité électrique")
	local grid = UI.card(body)
	local cur = Catalog.GRID[st.gridLevel]
	local nxt = Catalog.GRID[st.gridLevel + 1]
	UI.row(grid, "Raccordement actuel", Util.formatPower(cur.kw * 1000))
	if nxt then
		UI.row(grid, "Niveau suivant", Util.formatPower(nxt.kw * 1000) .. " · " .. Util.formatMoney(nxt.cost))
		UI.button(grid, "Augmenter le raccordement", function()
			Net.act("grid.upgrade", nil, "Raccordement électrique augmenté")
		end, { style = "primary", disabled = not canEdit or st.money < nxt.cost or st.tier < nxt.tier })
		if st.tier < nxt.tier then
			UI.text(grid, "Niveau d'entreprise requis : " .. Tiers.get(nxt.tier).short, { size = 11, color = T.warn })
		end
	else
		UI.text(grid, "Raccordement maximal atteint. Ajoutez des générateurs pour aller plus loin.", { size = 11, color = T.muted })
	end

	-- Prêts
	UI.section(body, "Financements (fictifs)")
	for _, l in ipairs(st.loans) do
		local c = UI.card(body, { gap = 4 })
		UI.text(c, l.name, { bold = true, size = 13, h = 18 })
		UI.row(c, "Restant dû", Util.formatMoney(l.remaining))
		UI.row(c, "Remboursement", Util.formatMoney(l.perHour) .. "/h + intérêts " .. string.format("%.2f%%/h", l.rate * 100))
		local row = UI.hstack(c, { h = 28, gap = 6 })
		UI.button(row, "Rembourser 25%", function()
			Net.act("loan.repay", { id = l.id, amount = l.remaining * 0.25 })
		end, { disabled = not canEdit })
		UI.button(row, "Tout rembourser", function()
			Net.act("loan.repay", { id = l.id, amount = l.remaining }, "Prêt remboursé")
		end, { style = "ok", disabled = not canEdit })
	end
	for _, o in ipairs(Economy.loans) do
		local owned = false
		for _, l in ipairs(st.loans) do
			if l.id == o.id then
				owned = true
			end
		end
		local c = UI.card(body, { gap = 4 })
		UI.text(c, o.name .. " — " .. Util.formatMoney(o.amount), { bold = true, size = 13, h = 18 })
		UI.text(c, string.format("Intérêts %.2f%% par heure · remboursé sur %d h · niveau %d", o.rate * 100, o.hours, o.tier), { size = 11, color = T.muted })
		UI.button(c, "Emprunter", function()
			Net.act("loan.take", { id = o.id }, "Prêt accordé")
		end, { style = "primary", disabled = not canEdit or owned or st.tier < o.tier or #st.loans >= Economy.MAX_LOANS })
	end
	UI.text(body, "Attention : un compte à découvert réduit votre alimentation électrique de moitié et ruine votre réputation.", { size = 11, color = T.muted })
end

return Panel
