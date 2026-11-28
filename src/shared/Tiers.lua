--[[
	Tiers : les 5 niveaux d'évolution de l'entreprise.
	Chaque niveau débloque du matériel (Catalog.tier), des salles, des employés et des services.
]]

local Tiers = {}

Tiers.list = {
	{
		id = 1, name = "Garage informatique", short = "Garage",
		desc = "Quelques serveurs dans un garage. Il faut survivre aux factures.",
		rooms = 1, maxRoom = 8, employees = 2, demand = 1, upkeepMult = 1,
		cost = 0, needServers = 0, needEarned = 0,
		style = { floor = Color3.fromRGB(86, 88, 92), wall = Color3.fromRGB(120, 110, 96), trim = Color3.fromRGB(90, 90, 96), material = Enum.Material.Concrete, wallMat = Enum.Material.CorrugatedAluminum },
	},
	{
		id = 2, name = "Petit centre de données", short = "Petit DC",
		desc = "Un vrai local technique, climatisé, avec plusieurs salles.",
		rooms = 2, maxRoom = 12, employees = 6, demand = 6, upkeepMult = 2.2,
		cost = 18000, needServers = 5, needEarned = 12000,
		style = { floor = Color3.fromRGB(70, 74, 82), wall = Color3.fromRGB(176, 182, 190), trim = Color3.fromRGB(40, 140, 170), material = Enum.Material.Slate, wallMat = Enum.Material.Concrete },
	},
	{
		id = 3, name = "Datacenter professionnel", short = "DC pro",
		desc = "Faux plancher, allées chaudes/froides, supervision permanente.",
		rooms = 3, maxRoom = 16, employees = 16, demand = 40, upkeepMult = 5,
		cost = 260000, needServers = 18, needEarned = 220000,
		style = { floor = Color3.fromRGB(52, 58, 68), wall = Color3.fromRGB(205, 210, 216), trim = Color3.fromRGB(40, 190, 170), material = Enum.Material.DiamondPlate, wallMat = Enum.Material.SmoothPlastic },
	},
	{
		id = 4, name = "Grand campus informatique", short = "Campus",
		desc = "Un bâtiment dédié avec redondance électrique et refroidissement industriel.",
		rooms = 5, maxRoom = 20, employees = 36, demand = 260, upkeepMult = 12,
		cost = 4200000, needServers = 55, needEarned = 3500000,
		style = { floor = Color3.fromRGB(36, 42, 52), wall = Color3.fromRGB(226, 230, 236), trim = Color3.fromRGB(70, 160, 255), material = Enum.Material.Metal, wallMat = Enum.Material.Glass },
	},
	{
		id = 5, name = "Infrastructure internationale", short = "International",
		desc = "Un réseau mondial de sites interconnectés. Le sommet de l'industrie.",
		rooms = 6, maxRoom = 22, employees = 80, demand = 1500, upkeepMult = 30,
		cost = 65000000, needServers = 140, needEarned = 55000000,
		style = { floor = Color3.fromRGB(24, 30, 40), wall = Color3.fromRGB(235, 240, 246), trim = Color3.fromRGB(255, 120, 60), material = Enum.Material.Marble, wallMat = Enum.Material.Glass },
	},
}

function Tiers.get(i)
	return Tiers.list[math.clamp(i or 1, 1, #Tiers.list)]
end

function Tiers.max()
	return #Tiers.list
end

-- Coût d'agrandissement d'une salle de (w,d) à (w+1,d+1) (le dernier palier est plafonné par maxRoom)
function Tiers.expandCost(w, d, tier)
	local t = Tiers.get(tier)
	return math.floor(220 * ((w + d) / 2) ^ 1.7 * (0.6 + 0.5 * t.id))
end

-- Coût d'une nouvelle salle
function Tiers.newRoomCost(roomCount, tier)
	return math.floor(3500 * 3.4 ^ (roomCount - 1))
end

return Tiers
