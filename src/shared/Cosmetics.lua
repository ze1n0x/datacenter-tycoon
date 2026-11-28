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
	skin_default = { id = "skin_default", slot = "skin", name = "Acier standard", free = true, frame = Color3.fromRGB(34, 38, 46), panel = Color3.fromRGB(58, 64, 76), accent = Color3.fromRGB(70, 200, 255) },
	skin_carbon = { id = "skin_carbon", slot = "skin", name = "Carbone", priceMoney = 4000, frame = Color3.fromRGB(16, 16, 18), panel = Color3.fromRGB(34, 34, 38), accent = Color3.fromRGB(255, 255, 255) },
	skin_crimson = { id = "skin_crimson", slot = "skin", name = "Cramoisi", priceMoney = 9000, frame = Color3.fromRGB(60, 14, 18), panel = Color3.fromRGB(96, 26, 32), accent = Color3.fromRGB(255, 80, 80) },
	skin_arctic = { id = "skin_arctic", slot = "skin", name = "Arctique", priceMoney = 16000, frame = Color3.fromRGB(180, 196, 210), panel = Color3.fromRGB(218, 228, 238), accent = Color3.fromRGB(60, 150, 255) },
	skin_neon = { id = "skin_neon", slot = "skin", name = "Néon violet", gamePassId = 0, priceMoney = 120000, frame = Color3.fromRGB(26, 12, 44), panel = Color3.fromRGB(48, 22, 80), accent = Color3.fromRGB(200, 90, 255) },
	skin_gold = { id = "skin_gold", slot = "skin", name = "Or édition limitée", gamePassId = 0, frame = Color3.fromRGB(70, 56, 20), panel = Color3.fromRGB(150, 120, 40), accent = Color3.fromRGB(255, 215, 90) },

	-- Thèmes d'interface
	theme_default = { id = "theme_default", slot = "theme", name = "Cyan supervision", free = true, accent = Color3.fromRGB(56, 214, 224) },
	theme_green = { id = "theme_green", slot = "theme", name = "Vert terminal", priceMoney = 3000, accent = Color3.fromRGB(80, 230, 130) },
	theme_amber = { id = "theme_amber", slot = "theme", name = "Ambre", priceMoney = 3000, accent = Color3.fromRGB(255, 176, 56) },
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
