--[[
	Shop : cosmétiques (skins de serveurs, thèmes d'interface, décorations).
	Tout s'obtient avec de l'argent du jeu ; certains ont en plus une option Robux. Jamais obligatoire.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Cosmetics = require(Shared.Cosmetics)
local Util = require(Shared.Util)
local Store = require(Shared.ClientCore.Store)
local Net = require(Shared.ClientCore.Net)

local UI = require(script.Parent.Parent.UI)
local T = UI.theme

local Panel = {}

local SLOT_TITLES = { skin = "Skins de serveurs", theme = "Thèmes d'interface", decor = "Décorations" }

function Panel.render(body, ctx)
	local st = Store.state
	local isOwner = Store.role() >= 4
	UI.text(body, "Les cosmétiques n'influencent pas le gameplay. Le jeu est entièrement jouable sans aucun achat en Robux.", { size = 11, color = T.muted })
	if not isOwner then
		UI.text(body, "Réservé au propriétaire du datacenter.", { color = T.warn, size = 12 })
	end
	for _, slot in ipairs(Cosmetics.slots) do
		UI.section(body, SLOT_TITLES[slot])
		for _, id in ipairs(Cosmetics.order) do
			local it = Cosmetics.get(id)
			if it.slot == slot then
				local owned = st.cosmetics.owned[id]
				local equipped = st.cosmetics.equipped[slot] == id
				local c = UI.card(body, { gap = 4 })
				local head = UI.frame(c, { size = UDim2.new(1, 0, 0, 24), color = T.surface2 })
				head.BackgroundTransparency = 1
				-- Pastille de couleur
				local swatch = it.accent or it.panel
				if swatch then
					local sw = UI.frame(head, { size = UDim2.new(0, 16, 0, 16), position = UDim2.new(0, 0, 0, 4), color = swatch, round = true })
				end
				UI.text(head, it.name, { bold = true, size = 13, h = 24, position = UDim2.new(0, 24, 0, 0), width = UDim2.new(1, -120, 1, 0), wrap = false })
				if equipped then
					UI.pill(head, "ÉQUIPÉ", T.ok).Position = UDim2.new(1, -70, 0, 2)
				end
				local row = UI.hstack(c, { h = 28, gap = 6 })
				if owned then
					UI.button(row, equipped and "Équipé" or "Équiper", function()
						Net.act("cosmetic.equip", { id = id })
					end, { style = "primary", disabled = equipped or not isOwner })
				else
					if it.priceMoney then
						UI.button(row, "Acheter " .. Util.formatMoney(it.priceMoney), function()
							Net.act("cosmetic.buy", { id = id, currency = "money" }, "Acheté !")
						end, { style = "primary", disabled = not isOwner or st.money < it.priceMoney })
					end
					if it.gamePassId and it.gamePassId > 0 then
						UI.button(row, "Robux", function()
							Net.act("cosmetic.buy", { id = id, currency = "robux" })
						end, { disabled = not isOwner })
					elseif not it.priceMoney then
						UI.text(row, "Bientôt disponible", { size = 11, color = T.muted, h = 28, width = UDim2.new(0, 160, 0, 28) })
					end
				end
			end
		end
	end
end

return Panel
