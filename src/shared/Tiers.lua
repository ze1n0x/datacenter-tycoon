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
		style = { floor = Color3.fromRGB(255, 226, 170), floor2 = Color3.fromRGB(255, 238, 200), wall = Color3.fromRGB(255, 190, 90), trim = Color3.fromRGB(255, 120, 70), roof = Color3.fromRGB(255, 120, 70), material = Enum.Material.SmoothPlastic, wallMat = Enum.Material.SmoothPlastic, wallH = 12 },
	},
	{
		id = 2, name = "Petit centre de données", short = "Petit DC",
		desc = "Un vrai local technique, climatisé, avec plusieurs salles.",
		rooms = 2, maxRoom = 12, employees = 6, demand = 6, upkeepMult = 2.2,
		cost = 18000, needServers = 5, needEarned = 12000,
		style = { floor = Color3.fromRGB(190, 232, 255), floor2 = Color3.fromRGB(215, 242, 255), wall = Color3.fromRGB(120, 200, 255), trim = Color3.fromRGB(61, 123, 255), roof = Color3.fromRGB(61, 123, 255), material = Enum.Material.SmoothPlastic, wallMat = Enum.Material.SmoothPlastic, wallH = 13 },
	},
	{
		id = 3, name = "Datacenter professionnel", short = "DC pro",
		desc = "Faux plancher, allées chaudes/froides, supervision permanente.",
		rooms = 3, maxRoom = 16, employees = 16, demand = 40, upkeepMult = 5,
		cost = 260000, needServers = 18, needEarned = 220000,
		style = { floor = Color3.fromRGB(200, 245, 225), floor2 = Color3.fromRGB(222, 252, 238), wall = Color3.fromRGB(110, 225, 190), trim = Color3.fromRGB(25, 198, 200), roof = Color3.fromRGB(139, 92, 246), material = Enum.Material.SmoothPlastic, wallMat = Enum.Material.SmoothPlastic, wallH = 14 },
	},
	{
		id = 4, name = "Grand campus informatique", short = "Campus",
		desc = "Un bâtiment dédié avec redondance électrique et refroidissement industriel.",
		rooms = 5, maxRoom = 20, employees = 36, demand = 260, upkeepMult = 12,
		cost = 4200000, needServers = 55, needEarned = 3500000,
		style = { floor = Color3.fromRGB(226, 214, 255), floor2 = Color3.fromRGB(240, 232, 255), wall = Color3.fromRGB(170, 140, 255), trim = Color3.fromRGB(255, 92, 170), roof = Color3.fromRGB(255, 92, 170), material = Enum.Material.SmoothPlastic, wallMat = Enum.Material.SmoothPlastic, wallH = 15 },
	},
	{
		id = 5, name = "Infrastructure internationale", short = "International",
		desc = "Un réseau mondial de sites interconnectés. Le sommet de l'industrie.",
		rooms = 6, maxRoom = 22, employees = 80, demand = 1500, upkeepMult = 30,
		cost = 65000000, needServers = 140, needEarned = 55000000,
		style = { floor = Color3.fromRGB(255, 236, 180), floor2 = Color3.fromRGB(255, 246, 214), wall = Color3.fromRGB(255, 255, 255), trim = Color3.fromRGB(255, 190, 40), roof = Color3.fromRGB(80, 230, 255), material = Enum.Material.SmoothPlastic, wallMat = Enum.Material.Glass, wallH = 16 },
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
