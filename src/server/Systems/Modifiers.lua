--[[
	Modifiers : agrège les bonus de recherche et d'employés en multiplicateurs.
	Retourne (mods, counts, flags) où counts[role] = somme des compétences et n[role] = effectif.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Research = require(Shared.Research)

local Modifiers = {}

function Modifiers.compute(state)
	local m = {
		powerMult = 1, coolMult = 1, netMult = 1, latMult = 1, compMult = 1,
		failMult = 1, demandMult = 1, priceMult = 1, repairMult = 1, maintMult = 1,
	}
	local flags = {}
	for id in pairs(state.research.done) do
		local n = Research.get(id)
		if n then
			for k, v in pairs(n.fx) do
				m[k] = m[k] * v
			end
			for f, v in pairs(n.flags) do
				flags[f] = v
			end
		end
	end
	local sum, n = {}, {}
	for _, e in ipairs(state.employees) do
		sum[e.role] = (sum[e.role] or 0) + e.skill
		n[e.role] = (n[e.role] or 0) + 1
	end
	local function s(role)
		return sum[role] or 0
	end
	m.repairMult *= 1 + 0.6 * s("technician")
	m.netMult *= 1 + 0.04 * s("netengineer")
	m.latMult *= math.max(0.6, 1 - 0.04 * s("netengineer"))
	m.failMult *= 0.96 ^ s("sysadmin")
	m.compMult *= 1 + 0.015 * s("sysadmin")
	m.priceMult *= 1 + 0.03 * s("manager")
	m.demandMult *= 1 + 0.04 * s("manager")
	m.failMult *= 0.93 ^ s("maintenance")
	m.maintMult *= 0.95 ^ s("maintenance")
	m.failMult = math.max(0.15, m.failMult)
	m.maintMult = math.max(0.3, m.maintMult)
	return m, { sum = sum, n = n }, flags
end

return Modifiers
