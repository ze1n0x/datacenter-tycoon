--[[
	CosmeticSystem : achats et équipement de cosmétiques.
	Monétisation non obligatoire : presque tout s'obtient avec de l'argent du jeu ; quelques
	articles ont aussi un Game Pass Robux (si gamePassId > 0). Aucune influence sur le gameplay.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Cosmetics = require(Shared.Cosmetics)
local Util = require(Shared.Util)
local Registry = require(script.Parent.Parent.Core.Registry)
local Sync = require(script.Parent.Parent.Core.Sync)
local Renderer = require(script.Parent.Parent.World.Renderer)

local CosmeticSystem = {}

function CosmeticSystem.equip(dc, p)
	local st = dc.state
	local item = type(p) == "table" and Cosmetics.get(p.id)
	if not item or not st.cosmetics.owned[item.id] then
		return false, "Article non possédé"
	end
	st.cosmetics.equipped[item.slot] = item.id
	if item.slot == "skin" then
		Renderer.refreshAllBuildings(dc)
	elseif item.slot == "decor" then
		Renderer.refreshRoom(dc, 1)
	end
	Sync.mark(dc)
	return true
end

-- Achat : argent du jeu si possible, sinon invite d'achat Robux (Game Pass)
function CosmeticSystem.buy(dc, player, p)
	local st = dc.state
	local item = type(p) == "table" and Cosmetics.get(p.id)
	if not item then
		return false, "Article inconnu"
	end
	if st.cosmetics.owned[item.id] then
		return false, "Déjà possédé"
	end
	if p.currency == "robux" then
		if not item.gamePassId or item.gamePassId <= 0 then
			return false, "Cet article n'est pas vendu en Robux"
		end
		local ok = pcall(function()
			MarketplaceService:PromptGamePassPurchase(player, item.gamePassId)
		end)
		return ok, ok and "Fenêtre d'achat ouverte" or "Boutique indisponible"
	end
	if not item.priceMoney then
		return false, "Cet article ne s'achète pas avec de l'argent du jeu"
	end
	if st.money < item.priceMoney then
		return false, "Fonds insuffisants (" .. Util.formatMoney(item.priceMoney) .. ")"
	end
	st.money -= item.priceMoney
	st.cosmetics.owned[item.id] = true
	Sync.mark(dc)
	return true
end

local function grant(userId, passId)
	local dc = Registry.get(userId)
	if not dc then
		return
	end
	for _, item in pairs(Cosmetics.items) do
		if item.gamePassId == passId then
			dc.state.cosmetics.owned[item.id] = true
			Sync.mark(dc)
		end
	end
end

-- Vérifie les Game Passes déjà possédés à la connexion
function CosmeticSystem.checkOwned(player)
	for _, item in pairs(Cosmetics.items) do
		if item.gamePassId and item.gamePassId > 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, item.gamePassId)
			end)
			if ok and owns then
				grant(player.UserId, item.gamePassId)
			end
		end
	end
end

function CosmeticSystem.start()
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if purchased and player.Parent == Players then
			-- Vérification côté serveur (on ne croit pas l'événement seul)
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
			end)
			if ok and owns then
				grant(player.UserId, passId)
				Sync.toast(player, "Merci pour votre achat !", "ok")
			end
		end
	end)
end

return CosmeticSystem
