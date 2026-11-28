--[[
	Research : arbre technologique par branche ; coûte de l'argent et du temps.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Research = require(Shared.Research)
local Tiers = require(Shared.Tiers)
local Util = require(Shared.Util)
local Store = require(Shared.ClientCore.Store)
local Net = require(Shared.ClientCore.Net)

local UI = require(script.Parent.Parent.UI)
local T = UI.theme

local Panel = {}

local branch = "hardware"

function Panel.render(body, ctx)
	local st = Store.state
	local canEdit = Store.can(3)
	local active = st.research.active

	-- Recherche en cours
	if active then
		local n = Research.get(active.id)
		local card = UI.card(body)
		UI.text(card, "EN COURS", { size = 10, bold = true, color = T.accent, h = 14 })
		UI.text(card, n.name, { bold = true, size = 15, h = 22 })
		local bar = UI.bar(card)
		local timeLbl = UI.text(card, "", { size = 11, color = T.muted, h = 14 })
		ctx.live(function(sim)
			local p = sim.research
			if p then
				bar.set(1 - p.remaining / p.total)
				timeLbl.Text = "Temps restant : " .. Util.formatDuration(p.remaining)
			end
		end)
		UI.button(card, "Annuler (remboursement 50%)", function()
			Net.act("research.cancel")
		end, { style = "danger", disabled = not canEdit })
	end

	local tabs = {}
	for _, b in ipairs(Research.branches) do
		table.insert(tabs, { id = b.id, label = b.name })
	end
	local row = UI.frame(body, { size = UDim2.new(1, 0, 0, 0), auto = true, color = T.surface })
	row.BackgroundTransparency = 1
	local grid = Instance.new("UIGridLayout")
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.CellSize = UDim2.new(0, 118, 0, 28)
	grid.CellPadding = UDim2.new(0, 4, 0, 4)
	grid.Parent = row
	for _, t in ipairs(tabs) do
		UI.button(row, t.label, function()
			branch = t.id
			Store.changed:fire("state")
		end, { size = UDim2.new(0, 118, 0, 28), style = branch == t.id and "primary" or "ghost" })
	end

	for _, id in ipairs(Research.order) do
		local n = Research.get(id)
		if n.branch == branch then
			local done = st.research.done[id]
			local ok, why = Research.canStart(st, id)
			local card = UI.card(body, { gap = 4 })
			local head = UI.frame(card, { size = UDim2.new(1, 0, 0, 22), color = T.surface2 })
			head.BackgroundTransparency = 1
			UI.text(head, n.name, { bold = true, size = 13, h = 22, width = UDim2.new(1, -110, 1, 0), wrap = false })
			if done then
				UI.pill(head, "TERMINÉ", T.ok).Position = UDim2.new(1, -78, 0, 1)
			elseif active and active.id == id then
				UI.pill(head, "EN COURS", T.accent).Position = UDim2.new(1, -78, 0, 1)
			end
			UI.text(card, n.desc, { size = 12, color = Color3.fromRGB(180, 190, 204) })
			UI.text(card, string.format("Coût %s · Durée %s · Niveau %s", Util.formatMoney(n.cost), Util.formatDuration(n.time), Tiers.get(n.tier).short), { size = 11, color = T.muted })
			if #n.requires > 0 then
				local names = {}
				for _, r in ipairs(n.requires) do
					table.insert(names, (st.research.done[r] and "✓ " or "✗ ") .. Research.get(r).name)
				end
				UI.text(card, "Prérequis : " .. table.concat(names, ", "), { size = 11, color = T.muted })
			end
			if not done then
				local blocked = not ok or active ~= nil or st.money < n.cost or not canEdit
				local row2 = UI.hstack(card, { h = 28, gap = 8 })
				UI.button(row2, "Lancer la recherche", function()
					Net.act("research.start", { id = id }, "Recherche lancée")
				end, { style = "primary", disabled = blocked })
				local note = (not ok and why) or (active and "Une recherche est déjà en cours") or (st.money < n.cost and "Fonds insuffisants") or nil
				if note then
					UI.text(row2, note, { size = 11, color = T.warn, h = 28, width = UDim2.new(0, 260, 0, 28), wrap = false })
				end
			end
		end
	end
end

return Panel
