--[[
	Build : outils de construction, câbles, extension des salles, catalogue d'équipements posables.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalog = require(Shared.Catalog)
local Tiers = require(Shared.Tiers)
local Util = require(Shared.Util)
local Store = require(Shared.ClientCore.Store)
local Net = require(Shared.ClientCore.Net)

local UI = require(script.Parent.Parent.UI)
local Common = require(script.Parent.Common)
local T = UI.theme

local Build = {}

local SECTIONS = {
	{ cat = "rack", title = "Racks" },
	{ cat = "cabinet", title = "Alimentation : armoires électriques" },
	{ cat = "generator", title = "Alimentation : générateurs" },
	{ cat = "cooling", title = "Refroidissement" },
	{ cat = "router", title = "Réseau : routeurs" },
	{ cat = "switch", title = "Réseau : switches" },
	{ cat = "monitor", title = "Supervision" },
}

function Build.render(body, ctx)
	local st = Store.state
	local canBuild = Store.can(2)
	local canManage = Store.can(3)

	if not canBuild then
		UI.text(body, "Vous êtes visiteur : la construction est réservée au propriétaire et aux coopérants (opérateur ou plus).", { color = T.warn })
	end

	-- Outils
	UI.section(body, "Outils")
	local tools = UI.hstack(body, { h = 32, gap = 6 })
	local function tool(label, kind, style)
		UI.button(tools, label, function()
			Store.setBuild({ kind = kind })
		end, { style = (Store.build and Store.build.kind == kind) and "primary" or "ghost", disabled = not canBuild and kind ~= "inspect" })
	end
	tool("Inspecter", "inspect")
	tool("Déplacer", "move")
	tool("Vendre", "delete")
	UI.text(body, "Déplacer / faire pivoter : choisissez Déplacer, cliquez un équipement, R pour pivoter, puis cliquez la nouvelle position.", { size = 11, color = T.muted })

	-- Câbles
	UI.section(body, "Câblage")
	local cables = UI.vstack(body, { gap = 6 })
	for _, c in ipairs(Catalog.list("cable")) do
		local lock = Common.lockReason(c)
		Common.itemCard(cables, c, {
			action = "Câbler avec celui-ci",
			style = "ghost",
			disabled = not canBuild,
			onAction = function()
				Store.setBuild({ kind = "link", cable = c.id })
			end,
		})
	end

	-- Salles
	UI.section(body, "Salles")
	local tier = Tiers.get(st.tier)
	for i, r in ipairs(st.rooms) do
		local card = UI.card(body)
		UI.text(card, string.format("Salle %d — %d × %d cases", i, r.w, r.d), { bold = true, size = 13, h = 20 })
		local cost = Tiers.expandCost(r.w, r.d, st.tier)
		local row = UI.hstack(card, { h = 28, gap = 6 })
		UI.button(row, "+1 largeur (" .. Util.formatMoney(cost) .. ")", function()
			Net.act("room.expand", { room = i, axis = "w" }, "Salle agrandie")
		end, { disabled = not canManage or r.w >= tier.maxRoom })
		UI.button(row, "+1 profondeur (" .. Util.formatMoney(cost) .. ")", function()
			Net.act("room.expand", { room = i, axis = "d" }, "Salle agrandie")
		end, { disabled = not canManage or r.d >= tier.maxRoom })
		if r.w >= tier.maxRoom and r.d >= tier.maxRoom then
			UI.text(card, "Taille maximale pour ce niveau (" .. tier.maxRoom .. ").", { size = 11, color = T.muted })
		end
	end
	local newCost = Tiers.newRoomCost(#st.rooms + 1, st.tier)
	UI.button(body, "Construire une nouvelle salle (" .. Util.formatMoney(newCost) .. ")", function()
		Net.act("room.new", nil, "Nouvelle salle construite")
	end, { style = "primary", disabled = not canManage or #st.rooms >= tier.rooms })
	if #st.rooms >= tier.rooms then
		UI.text(body, "Nombre maximal de salles pour ce niveau (" .. tier.rooms .. "). Passez au niveau supérieur.", { size = 11, color = T.muted })
	end

	-- Catalogue
	for _, s in ipairs(SECTIONS) do
		UI.section(body, s.title)
		local host = UI.vstack(body, { gap = 6 })
		for _, item in ipairs(Catalog.list(s.cat)) do
			Common.itemCard(host, item, {
				action = "Placer",
				disabled = not canBuild or st.money < item.price,
				note = st.money < item.price and "Fonds insuffisants" or (item.size[1] .. "×" .. item.size[2] .. " cases"),
				onAction = function()
					Store.setBuild({ kind = "place", item = item.id })
				end,
			})
		end
	end
end

return Build
