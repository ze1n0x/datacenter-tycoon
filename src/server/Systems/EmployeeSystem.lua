--[[
	EmployeeSystem : candidats, embauche, licenciement. Les effets sont calculés par Modifiers.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Tiers = require(Shared.Tiers)
local Employees = require(Shared.Employees)
local Util = require(Shared.Util)
local Sync = require(script.Parent.Parent.Core.Sync)

local EmployeeSystem = {}

local counter = 0

local function candidate(role)
	counter += 1
	local skill = Util.round(1 + math.random() ^ 1.5 * 0.5, 2)
	return {
		id = string.format("k%d_%d", os.time() % 100000, counter),
		role = role,
		name = Employees.firstNames[math.random(#Employees.firstNames)] .. " " .. Employees.lastNames[math.random(#Employees.lastNames)],
		skill = skill,
		salary = Employees.salaryOf(role, skill),
		cost = Employees.hireCost(role, skill),
	}
end

function EmployeeSystem.refresh(dc, force)
	local v = dc.volatile
	local now = os.clock()
	if not force and v.candidates and now - v.candAt < Config.CANDIDATE_REFRESH then
		return
	end
	v.candAt = now
	v.candidates = {}
	local st = dc.state
	local roles = {}
	for _, id in ipairs(Employees.roleOrder) do
		if Employees.roles[id].tier <= st.tier then
			table.insert(roles, id)
		end
	end
	for _ = 1, Config.CANDIDATES_PER_REFRESH do
		table.insert(v.candidates, candidate(roles[math.random(#roles)]))
	end
	Sync.mark(dc)
end

function EmployeeSystem.hire(dc, p)
	local st = dc.state
	if type(p) ~= "table" or type(p.id) ~= "string" then
		return false, "Requête invalide"
	end
	local cands = dc.volatile.candidates or {}
	for i, c in ipairs(cands) do
		if c.id == p.id then
			local tier = Tiers.get(st.tier)
			if #st.employees >= tier.employees then
				return false, "Effectif maximal pour ce niveau (" .. tier.employees .. ")"
			end
			local n = 0
			for _, e in ipairs(st.employees) do
				if e.role == c.role then
					n += 1
				end
			end
			if n >= Employees.maxPerRole then
				return false, "Trop d'employés de ce type"
			end
			if st.money < c.cost then
				return false, "Fonds insuffisants (" .. Util.formatMoney(c.cost) .. ")"
			end
			st.money -= c.cost
			table.insert(st.employees, { id = c.id, role = c.role, name = c.name, skill = c.skill })
			table.remove(cands, i)
			Sync.mark(dc)
			return true
		end
	end
	return false, "Candidat indisponible"
end

function EmployeeSystem.fire(dc, p)
	local st = dc.state
	if type(p) ~= "table" or type(p.id) ~= "string" then
		return false, "Requête invalide"
	end
	for i, e in ipairs(st.employees) do
		if e.id == p.id then
			table.remove(st.employees, i)
			Sync.mark(dc)
			return true
		end
	end
	return false, "Employé introuvable"
end

return EmployeeSystem
