--[[
	EconomySystem : prêts fictifs, passage de niveau, réglages des services et automatisations.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Tiers = require(Shared.Tiers)
local Economy = require(Shared.Economy)
local Services = require(Shared.Services)
local Util = require(Shared.Util)
local Sync = require(script.Parent.Parent.Core.Sync)
local Renderer = require(script.Parent.Parent.World.Renderer)

local EconomySystem = {}

local function findLoanOffer(id)
	for _, o in ipairs(Economy.loans) do
		if o.id == id then
			return o
		end
	end
end

function EconomySystem.takeLoan(dc, p)
	local st = dc.state
	local offer = type(p) == "table" and findLoanOffer(p.id)
	if not offer then
		return false, "Offre inconnue"
	end
	if st.tier < offer.tier then
		return false, "Niveau d'entreprise insuffisant"
	end
	if #st.loans >= Economy.MAX_LOANS then
		return false, "Nombre maximal de prêts atteint"
	end
	for _, l in ipairs(st.loans) do
		if l.id == offer.id then
			return false, "Ce prêt est déjà en cours"
		end
	end
	-- Plafond d'endettement : 3 x la valeur nette hors dette (au minimum le montant de la petite offre)
	local debt = 0
	for _, l in ipairs(st.loans) do
		debt += l.remaining
	end
	local worth = dc.simPublic and dc.simPublic.netWorth or st.money
	if debt + offer.amount > math.max(5000, worth * 3 + 5000) then
		return false, "La banque refuse : endettement trop élevé par rapport à votre valeur"
	end
	st.money += offer.amount
	table.insert(st.loans, {
		id = offer.id, name = offer.name, remaining = offer.amount, rate = offer.rate,
		perHour = Economy.installment(offer.amount, offer.hours),
	})
	Sync.mark(dc)
	return true
end

function EconomySystem.repay(dc, p)
	local st = dc.state
	if type(p) ~= "table" or type(p.id) ~= "string" or not Util.isFiniteNumber(p.amount) or p.amount <= 0 then
		return false, "Requête invalide"
	end
	for i, l in ipairs(st.loans) do
		if l.id == p.id then
			local amount = math.min(p.amount, l.remaining, math.max(0, st.money))
			if amount <= 0 then
				return false, "Fonds insuffisants"
			end
			local before = l.remaining
			st.money -= amount
			l.remaining -= amount
			l.perHour *= l.remaining / before
			if l.remaining <= 0.01 then
				table.remove(st.loans, i)
			end
			Sync.mark(dc)
			return true, amount
		end
	end
	return false, "Prêt introuvable"
end

local function countServers(st)
	local n = 0
	for _, b in pairs(st.buildings) do
		if b.servers then
			n += #b.servers
		end
	end
	return n
end

-- Conditions du prochain niveau d'entreprise
function EconomySystem.tierRequirements(st)
	local nextTier = Tiers.list[st.tier + 1]
	if not nextTier then
		return nil
	end
	return { cost = nextTier.cost, servers = nextTier.needServers, earned = nextTier.needEarned, haveServers = countServers(st) }
end

function EconomySystem.upgradeTier(dc)
	local st = dc.state
	local req = EconomySystem.tierRequirements(st)
	if not req then
		return false, "Niveau maximal atteint"
	end
	if req.haveServers < req.servers then
		return false, string.format("Il faut %d serveurs (vous en avez %d)", req.servers, req.haveServers)
	end
	if st.totalEarned < req.earned then
		return false, "Revenus cumulés insuffisants (" .. Util.formatMoney(req.earned) .. ")"
	end
	if st.money < req.cost then
		return false, "Fonds insuffisants (" .. Util.formatMoney(req.cost) .. ")"
	end
	st.money -= req.cost
	st.tier += 1
	Renderer.refreshAllRooms(dc)
	Sync.mark(dc)
	Sync.notifyDc(dc, "Nouveau niveau : " .. Tiers.get(st.tier).name .. " !", "ok")
	return true
end

function EconomySystem.setService(dc, p)
	local st = dc.state
	local cfg = type(p) == "table" and st.services[p.id]
	if not cfg or not Services.isUnlocked(st, p.id) then
		return false, "Service indisponible"
	end
	if p.enabled ~= nil then
		cfg.enabled = p.enabled == true
	end
	if p.weight ~= nil then
		if not Util.isFiniteNumber(p.weight) then
			return false, "Valeur invalide"
		end
		cfg.weight = math.floor(Util.clamp(p.weight, 0, 100))
	end
	Sync.mark(dc)
	return true
end

local BOOL_SETTINGS = { autoRepair = true, autoContracts = true, autoBalance = true, autoReboot = true, publicVisits = true }

function EconomySystem.setSetting(dc, p)
	local st = dc.state
	if type(p) ~= "table" then
		return false, "Requête invalide"
	end
	if BOOL_SETTINGS[p.key] and type(p.value) == "boolean" then
		st.settings[p.key] = p.value
	elseif p.key == "minContractPay" and Util.isFiniteNumber(p.value) then
		st.settings.minContractPay = Util.clamp(p.value, 0, 1e9)
	else
		return false, "Réglage inconnu"
	end
	Sync.mark(dc)
	return true
end

return EconomySystem
