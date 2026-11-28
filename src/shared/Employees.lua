--[[
	Employees : rôles, salaires et effets.
	Les effets sont cumulés par EmployeeSystem avec rendements décroissants et multipliés par la compétence
	("skill" 1.0 à 1.5) de chaque employé.
]]

local Employees = {}

Employees.roles = {
	technician = {
		id = "technician", name = "Technicien", salary = 14, tier = 1,
		desc = "Répare les équipements en panne (+60% de vitesse chacun). Avec « Réparation automatique », répare seul.",
	},
	netengineer = {
		id = "netengineer", name = "Ingénieur réseau", salary = 30, tier = 2,
		desc = "+4% de bande passante utile et -4% de latence par ingénieur.",
	},
	sysadmin = {
		id = "sysadmin", name = "Administrateur système", salary = 34, tier = 2,
		desc = "-4% de pannes et +1.5% de puissance de calcul par administrateur.",
	},
	manager = {
		id = "manager", name = "Gestionnaire", salary = 44, tier = 2,
		desc = "+3% de revenus et +4% de demande. Accepte les contrats si l'automatisation est recherchée.",
	},
	maintenance = {
		id = "maintenance", name = "Technicien de maintenance", salary = 20, tier = 1,
		desc = "Maintenance préventive : -7% de pannes et -5% de coûts de maintenance.",
	},
}

Employees.roleOrder = { "technician", "maintenance", "netengineer", "sysadmin", "manager" }

Employees.maxPerRole = 12

Employees.firstNames = { "Léa", "Hugo", "Inès", "Noah", "Maya", "Liam", "Chloé", "Yanis", "Sana", "Théo", "Zoé", "Adam", "Jade", "Lucas", "Mila", "Ethan", "Camille", "Rayan", "Nina", "Axel" }
Employees.lastNames = { "Martin", "Bernard", "Dubois", "Petit", "Moreau", "Laurent", "Simon", "Michel", "Garcia", "Roux", "Fournier", "Girard", "Faure", "Mercier", "Blanc", "Guerin" }

-- Coût d'embauche = 8 heures de salaire
function Employees.hireCost(role, skill)
	local r = Employees.roles[role]
	return math.floor(r.salary * skill * 8)
end

function Employees.salaryOf(role, skill)
	return math.floor(Employees.roles[role].salary * skill * 100 + 0.5) / 100
end

return Employees
