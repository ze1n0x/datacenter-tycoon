--[[
	Employees : équipe, recrutement, automatisations.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Employees = require(Shared.Employees)
local Research = require(Shared.Research)
local Tiers = require(Shared.Tiers)
local Util = require(Shared.Util)
local Store = require(Shared.ClientCore.Store)
local Net = require(Shared.ClientCore.Net)

local UI = require(script.Parent.Parent.UI)
local T = UI.theme

local Panel = {}

local function flagDone(flag)
	local st = Store.state
	for id in pairs(st.research.done) do
		local n = Research.get(id)
		if n and n.flags[flag] then
			return true
		end
	end
	return false
end

function Panel.render(body, ctx)
	local st = Store.state
	local canEdit = Store.can(3)
	local tier = Tiers.get(st.tier)

	local total = 0
	for _, e in ipairs(st.employees) do
		total += Employees.salaryOf(e.role, e.skill)
	end
	local head = UI.card(body)
	UI.text(head, "Équipe", { bold = true, size = 15, h = 22 })
	UI.row(head, "Effectif", #st.employees .. " / " .. tier.employees)
	UI.row(head, "Masse salariale", Util.formatMoney(total) .. "/h")

	-- Rôles
	UI.section(body, "Métiers")
	for _, id in ipairs(Employees.roleOrder) do
		local r = Employees.roles[id]
		local n = 0
		for _, e in ipairs(st.employees) do
			if e.role == id then
				n += 1
			end
		end
		local c = UI.card(body, { gap = 3 })
		UI.text(c, string.format("%s  ×%d  —  base %s/h%s", r.name, n, Util.formatMoney(r.salary), r.tier > st.tier and "  (niveau " .. r.tier .. ")" or ""), { bold = true, size = 12, h = 18 })
		UI.text(c, r.desc, { size = 11, color = T.muted })
	end

	-- Employés
	UI.section(body, "Employés actuels")
	if #st.employees == 0 then
		UI.text(body, "Aucun employé. Embauchez un technicien pour réparer plus vite.", { color = T.muted, size = 12 })
	end
	for _, e in ipairs(st.employees) do
		local c = UI.card(body, { gap = 4 })
		local row = UI.frame(c, { size = UDim2.new(1, 0, 0, 28), color = T.surface2 })
		row.BackgroundTransparency = 1
		UI.text(row, string.format("%s · %s", e.name, Employees.roles[e.role].name), { bold = true, size = 12, h = 28, width = UDim2.new(1, -90, 1, 0), wrap = false })
		UI.button(row, "Renvoyer", function()
			Net.act("employee.fire", { id = e.id })
		end, { style = "danger", size = UDim2.new(0, 80, 0, 24), position = UDim2.new(1, -80, 0, 2), disabled = not canEdit })
		UI.text(c, string.format("Compétence x%.2f · salaire %s/h", e.skill, Util.formatMoney(Employees.salaryOf(e.role, e.skill))), { size = 11, color = T.muted })
	end

	-- Candidats
	UI.section(body, "Candidats")
	UI.button(body, "Actualiser la liste", function()
		Net.act("employee.refresh")
	end, { disabled = not canEdit })
	for _, k in ipairs(Store.candidates or {}) do
		local c = UI.card(body, { gap = 4 })
		UI.text(c, string.format("%s · %s", k.name, Employees.roles[k.role].name), { bold = true, size = 12, h = 18 })
		UI.text(c, string.format("Compétence x%.2f · salaire %s/h · recrutement %s", k.skill, Util.formatMoney(k.salary), Util.formatMoney(k.cost)), { size = 11, color = T.muted })
		UI.button(c, "Embaucher", function()
			Net.act("employee.hire", { id = k.id }, k.name .. " a rejoint l'équipe")
		end, { style = "primary", disabled = not canEdit or st.money < k.cost or #st.employees >= tier.employees })
	end

	-- Automatisation
	UI.section(body, "Automatisation")
	local function toggle(key, label, flag, needs)
		local unlocked = flag == nil or flagDone(flag)
		local c = UI.card(body, { gap = 4 })
		local row = UI.frame(c, { size = UDim2.new(1, 0, 0, 28), color = T.surface2 })
		row.BackgroundTransparency = 1
		UI.text(row, label, { bold = true, size = 12, h = 28, width = UDim2.new(1, -110, 1, 0), wrap = false })
		local on = st.settings[key]
		UI.button(row, on and "ACTIVÉ" or "DÉSACTIVÉ", function()
			Net.act("settings.set", { key = key, value = not on })
		end, { style = on and "ok" or "ghost", size = UDim2.new(0, 100, 0, 24), position = UDim2.new(1, -100, 0, 2), disabled = not unlocked or not canEdit })
		UI.text(c, unlocked and needs or ("Recherche requise. " .. needs), { size = 11, color = unlocked and T.muted or T.warn })
	end
	toggle("autoRepair", "Réparation automatique", "autoRepair", "Les techniciens réparent seuls les pannes (1 par technicien).")
	toggle("autoContracts", "Acceptation automatique des contrats", "autoContracts", "Un gestionnaire accepte les contrats rentables que votre capacité permet de servir.")
	toggle("autoReboot", "Redémarrage automatique", "autoReboot", "Relance les serveurs après une surchauffe, une fois la salle refroidie.")
	toggle("autoBalance", "Allocation dynamique des ressources", "autoBalance", "Un administrateur répartit la capacité vers les services les plus rentables.")

	local minPay = st.settings.minContractPay
	local c = UI.card(body, { gap = 4 })
	UI.text(c, "Paiement minimal des contrats automatiques", { bold = true, size = 12, h = 18 })
	UI.stepper(c, minPay, 100, 0, 100000, function(v)
		Net.act("settings.set", { key = "minContractPay", value = v })
	end, function(v)
		return Util.formatMoney(v) .. "/h"
	end)
end

return Panel
