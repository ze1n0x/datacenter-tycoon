--[[
	Services : activités commerciales du datacenter.
	Un service vend des "lots" (bundles) qui consomment des ressources :
	  cpu (CU), gpu (GU), ram (Go), sto (unités de stockage pondérées par le type de disque), bw (Mbps)
	La demande dépend du niveau, de la réputation, de la recherche et du hasard (marché).
	Les contrats (clients nommés) réservent des ressources en échange d'un paiement régulier.
]]

local Services = {}

Services.resources = { "cpu", "gpu", "ram", "sto", "bw" }
Services.resourceNames = { cpu = "Calcul CPU", gpu = "Calcul GPU", ram = "Mémoire", sto = "Stockage", bw = "Bande passante" }

Services.list = {
	{ id = "hosting", name = "Hébergement de serveurs", icon = "H", price = 9.5, base = 20, tier = 1,
		need = { cpu = 2, ram = 4, sto = 0.08, bw = 20 },
		desc = "Location de serveurs virtuels (VPS) à des particuliers et petites entreprises." },
	{ id = "compute", name = "Location de puissance de calcul", icon = "C", price = 28, base = 8, tier = 1,
		need = { cpu = 10, ram = 8, bw = 10 },
		desc = "Calcul à la demande : rendu, simulation, traitement par lots." },
	{ id = "web", name = "Hébergement de sites web", icon = "W", price = 11, base = 16, tier = 1,
		need = { cpu = 1, ram = 2, sto = 0.1, bw = 30 },
		desc = "Hébergement mutualisé de sites web et de boutiques en ligne." },
	{ id = "storage", name = "Services de stockage", icon = "S", price = 1.9, base = 12, tier = 1,
		need = { sto = 1, bw = 40, cpu = 0.4, ram = 0.5 },
		desc = "Stockage objet et sauvegardes. Les SSD et NVMe se vendent plus cher que les HDD." },
	{ id = "gpu", name = "Location de GPU", icon = "G", price = 52, base = 6, tier = 2,
		need = { gpu = 50, cpu = 4, ram = 16, bw = 50 },
		desc = "GPU à l'heure pour le rendu 3D, l'encodage vidéo et l'entraînement de petits modèles." },
	{ id = "cloud", name = "Services cloud", icon = "K", price = 95, base = 5, tier = 3, req = "virtualization",
		need = { cpu = 8, ram = 32, sto = 1, bw = 200 },
		desc = "Cloud public : calcul, bases de données managées et réseaux virtuels." },
	{ id = "platform", name = "Plateforme IA / PaaS", icon = "P", price = 720, base = 3, tier = 4, req = "ai_platform",
		need = { cpu = 16, gpu = 300, ram = 128, sto = 2, bw = 500 },
		desc = "Plateforme d'IA et de développement managée. Très lucrative, très exigeante." },
}

Services.byId = {}
for _, s in ipairs(Services.list) do
	Services.byId[s.id] = s
end

function Services.isUnlocked(state, id)
	local s = Services.byId[id]
	if not s then
		return false
	end
	if (state.tier or 1) < s.tier then
		return false
	end
	if s.req and not state.research.done[s.req] then
		return false
	end
	return true
end

-- Clients types : utilisés pour générer des contrats
Services.customers = {
	{ name = "Pixelforge Studio", kind = "studio", services = { "compute", "gpu", "storage" } },
	{ name = "Boutique Lumière", kind = "ecommerce", services = { "web", "hosting", "storage" } },
	{ name = "Nanotech Labs", kind = "startup", services = { "hosting", "compute", "cloud" } },
	{ name = "Université de Lorraine", kind = "universite", services = { "compute", "gpu", "storage" } },
	{ name = "Banque Meridian", kind = "banque", services = { "cloud", "hosting", "storage" } },
	{ name = "Ministère Numérique", kind = "gouvernement", services = { "cloud", "storage", "web" } },
	{ name = "StreamWave", kind = "media", services = { "storage", "compute", "gpu" } },
	{ name = "Aurora Games", kind = "jeu", services = { "hosting", "gpu", "web" } },
	{ name = "Helix Biotech", kind = "science", services = { "compute", "gpu", "platform" } },
	{ name = "Orbitale Télécom", kind = "telecom", services = { "cloud", "hosting", "storage" } },
	{ name = "Deepmind Atelier", kind = "ia", services = { "platform", "gpu", "cloud" } },
	{ name = "Café du Coin", kind = "local", services = { "web", "hosting" } },
	{ name = "Vélo & Co", kind = "ecommerce", services = { "web", "hosting" } },
	{ name = "Quantix Capital", kind = "finance", services = { "compute", "cloud", "platform" } },
}

return Services
