--[[
	Cosmetics : personnalisations visuelles. Aucune n'influence le gameplay.
	Chaque article s'obtient soit avec de l'argent du jeu (priceMoney), soit avec des Robux
	(gamePassId / productId) si l'ID est renseigné (> 0). Tout reste jouable sans achat Robux.
	Les IDs Robux sont à renseigner dans Roblox Creator Dashboard (0 = non vendu en Robux).
]]

local Cosmetics = {}

Cosmetics.slots = { "skin", "theme", "decor" }

Cosmetics.items = {
	-- Skins de serveurs / racks
	skin_default = { id = "skin_default", slot = "skin", name = "Bleu ciel", free = true, frame = Color3.fromRGB(84, 160, 255), panel = Color3.fromRGB(255, 248, 236), accent = Color3.fromRGB(255, 210, 63) },
	skin_carbon = { id = "skin_carbon", slot = "skin", name = "Menthe", priceMoney = 4000, frame = Color3.fromRGB(70, 214, 164), panel = Color3.fromRGB(255, 248, 236), accent = Color3.fromRGB(255, 92, 122) },
	skin_crimson = { id = "skin_crimson", slot = "skin", name = "Fraise", priceMoney = 9000, frame = Color3.fromRGB(255, 110, 140), panel = Color3.fromRGB(255, 240, 240), accent = Color3.fromRGB(255, 210, 63) },
	skin_arctic = { id = "skin_arctic", slot = "skin", name = "Barbe à papa", priceMoney = 16000, frame = Color3.fromRGB(190, 160, 255), panel = Color3.fromRGB(255, 244, 252), accent = Color3.fromRGB(80, 220, 230) },
	skin_neon = { id = "skin_neon", slot = "skin", name = "Violet électrique", gamePassId = 0, priceMoney = 120000, frame = Color3.fromRGB(139, 92, 246), panel = Color3.fromRGB(240, 232, 255), accent = Color3.fromRGB(80, 255, 200) },
	skin_gold = { id = "skin_gold", slot = "skin", name = "Or édition limitée", gamePassId = 0, frame = Color3.fromRGB(255, 190, 40), panel = Color3.fromRGB(255, 246, 214), accent = Color3.fromRGB(255, 92, 122) },

	-- Thèmes d'interface
	theme_default = { id = "theme_default", slot = "theme", name = "Bleu électrique", free = true, accent = Color3.fromRGB(61, 123, 255) },
	theme_green = { id = "theme_green", slot = "theme", name = "Menthe", priceMoney = 3000, accent = Color3.fromRGB(40, 200, 150) },
	theme_amber = { id = "theme_amber", slot = "theme", name = "Ambre", priceMoney = 3000, accent = Color3.fromRGB(255, 150, 50) },
	theme_violet = { id = "theme_violet", slot = "theme", name = "Violet", gamePassId = 0, priceMoney = 60000, accent = Color3.fromRGB(176, 120, 255) },
	theme_rose = { id = "theme_rose", slot = "theme", name = "Rose", gamePassId = 0, priceMoney = 60000, accent = Color3.fromRGB(255, 110, 170) },

	-- Décorations (une seule active par salle de départ)
	decor_none = { id = "decor_none", slot = "decor", name = "Aucune", free = true },
	decor_plants = { id = "decor_plants", slot = "decor", name = "Plantes d'intérieur", priceMoney = 2500 },
	decor_neon = { id = "decor_neon", slot = "decor", name = "Enseigne néon", priceMoney = 8000 },
	decor_trophy = { id = "decor_trophy", slot = "decor", name = "Vitrine de trophées", gamePassId = 0, priceMoney = 90000 },
}

Cosmetics.order = {
	"skin_default", "skin_carbon", "skin_crimson", "skin_arctic", "skin_neon", "skin_gold",
	"theme_default", "theme_green", "theme_amber", "theme_violet", "theme_rose",
	"decor_none", "decor_plants", "decor_neon", "decor_trophy",
}

function Cosmetics.get(id)
	return Cosmetics.items[id]
end

function Cosmetics.defaults()
	return {
		owned = { skin_default = true, theme_default = true, decor_none = true },
		equipped = { skin = "skin_default", theme = "theme_default", decor = "decor_none" },
	}
end

return Cosmetics
