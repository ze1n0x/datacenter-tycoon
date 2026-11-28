--[[
	Economy : constantes économiques partagées (prêts, etc.).
	Les prêts sont fictifs (dans le jeu uniquement). Taux par heure de jeu.
]]

local Economy = {}

Economy.loans = {
	{ id = "micro", name = "Micro-crédit", amount = 5000, rate = 0.004, hours = 60, tier = 1 },
	{ id = "pme", name = "Prêt PME", amount = 60000, rate = 0.0035, hours = 90, tier = 2 },
	{ id = "invest", name = "Crédit d'investissement", amount = 800000, rate = 0.003, hours = 120, tier = 3 },
	{ id = "corp", name = "Financement corporate", amount = 12000000, rate = 0.0025, hours = 160, tier = 4 },
	{ id = "bond", name = "Émission obligataire", amount = 150000000, rate = 0.002, hours = 240, tier = 5 },
}

Economy.MAX_LOANS = 3

-- Mensualité (par heure de jeu) pour un prêt : remboursement linéaire + intérêts sur le restant dû
function Economy.installment(principal, hours)
	return principal / hours
end

return Economy
