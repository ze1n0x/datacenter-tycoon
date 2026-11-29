--[[
	Palette : direction artistique CARTOON / low-poly, couleurs vives et lumineuses.
	Une seule source de couleurs pour le monde 3D, les modèles, les personnages et l'interface.
]]

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local Palette = {
	-- Couleurs signature
	sky = c(120, 200, 255), -- bleu ciel
	electric = c(61, 123, 255), -- bleu électrique
	violet = c(139, 92, 246),
	turquoise = c(25, 198, 200),
	mint = c(76, 224, 164), -- vert menthe
	yellow = c(255, 210, 63),
	orange = c(255, 150, 50),
	coral = c(255, 92, 122),
	cream = c(255, 248, 236), -- blanc cassé
	ink = c(43, 45, 91), -- texte foncé (jamais noir pur)

	-- Monde
	grass = c(120, 220, 110),
	grassDark = c(96, 196, 96),
	path = c(255, 232, 186),
	road = c(120, 130, 170),
	roadLine = c(255, 240, 150),
	trunk = c(168, 110, 70),
	leaves = { c(76, 214, 120), c(140, 226, 90), c(40, 190, 140), c(255, 170, 190) },
	water = c(90, 190, 255),
	wood = c(214, 160, 100),

	-- Statuts des voyants
	ledOk = c(60, 235, 120),
	ledIdle = c(80, 170, 255),
	ledWarn = c(255, 200, 40),
	ledFail = c(255, 60, 90),
	ledOff = c(120, 126, 160),
}

-- Familles de serveurs (une couleur par famille => lisible d'un coup d'oeil)
Palette.family = {
	entry = c(120, 230, 180), -- menthe
	pro = c(255, 214, 90), -- jaune
	hpc = c(255, 150, 80), -- orange
	special = c(176, 130, 255), -- violet
}

-- Une couleur par catégorie d'équipement : chaque catégorie a sa propre silhouette ET sa couleur
Palette.category = {
	rack = c(90, 170, 255),
	cabinet = c(255, 196, 40),
	generator = c(255, 120, 70),
	cooling = c(70, 220, 215),
	router = c(160, 110, 255),
	switch = c(61, 123, 255),
	monitor = c(255, 120, 190),
}

return Palette
