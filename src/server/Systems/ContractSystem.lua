--[[
	ContractSystem : clients nommés, contrats avec exigences (capacité, disponibilité, latence)
	et paiements réguliers. Les contrats acceptés RÉSERVENT des ressources avant la vente spot.
	Un contrat est "satisfait" à un instant donné si toutes les ressources réservées sont disponibles
	et que la latence respecte l'engagement ; il ne paie que lorsqu'il est satisfait.
	À l'échéance : le ratio de satisfaction doit atteindre l'engagement de disponibilité (minUptime).
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Tiers = require(Shared.Tiers)
local Services = require(Shared.Services)
local Util = require(Shared.Util)
local Sync = require(script.Parent.Parent.Core.Sync)

local ContractSystem = {}

local counter = 0

local function nextId()
	counter += 1
	return string.format("c%d_%d", os.time() % 100000, counter)
end

local function generateOffer(dc)
	local st = dc.state
	local tier = Tiers.get(st.tier)
	-- Clients dont au moins un service débloqué
	local pool = {}
	for _, c in ipairs(Services.customers) do
		local svcs = {}
		for _, sid in ipairs(c.services) do
			if Services.isUnlocked(st, sid) then
				table.insert(svcs, sid)
			end
		end
		if #svcs > 0 then
			table.insert(pool, { c = c, svcs = svcs })
		end
	end
	if #pool == 0 then
		return nil
	end
	local pick = pool[math.random(1, #pool)]
	local sid = pick.svcs[math.random(1, #pick.svcs)]
	local s = Services.byId[sid]
	-- Taille : une fraction de la demande spot du niveau (en lots)
	local maxBundles = math.max(2, s.base * tier.demand * 0.35)
	local n = math.max(1, math.floor(maxBundles * (0.15 + math.random() * 0.85)))
	local need = {}
	for r, v in pairs(s.need) do
		need[r] = v * n
	end
	local hours = math.random(24, 96)
	local reputationBonus = 1 + st.rep / 100 * 0.15
	local pay = n * s.price * (1.25 + math.random() * 0.3) * reputationBonus
	local strict = math.random()
	return {
		id = nextId(),
		customer = pick.c.name,
		kind = pick.c.kind,
		service = sid,
		need = need,
		bundles = n,
		hours = hours,
		hoursLeft = hours,
		pay = Util.round(pay, 2),
		minUptime = Util.round(85 + strict * 14.5, 1),
		maxLatency = math.floor(40 + (1 - strict) * 160),
		penalty = Util.round(pay * hours * 0.25, 0),
		ticks = 0,
		okTicks = 0,
		breaches = 0,
	}
end

-- Renouvelle les offres de contrat
function ContractSystem.refresh(dc, force)
	local v = dc.volatile
	local now = os.clock()
	if not force and v.offers and #v.offers >= Config.OFFER_COUNT and now - v.offersAt < Config.OFFER_REFRESH then
		return false
	end
	v.offers = v.offers or {}
	if force or now - v.offersAt >= Config.OFFER_REFRESH then
		-- Renouvellement partiel : on garde une offre sur deux
		for i = #v.offers, 1, -1 do
			if math.random() < 0.5 then
				table.remove(v.offers, i)
			end
		end
		v.offersAt = now
	end
	while #v.offers < Config.OFFER_COUNT do
		local o = generateOffer(dc)
		if not o then
			break
		end
		table.insert(v.offers, o)
	end
	Sync.mark(dc)
	return true
end

local function fits(c, free)
	for r, n in pairs(c.need) do
		if (free[r] or 0) < n then
			return false
		end
	end
	return true
end

function ContractSystem.accept(dc, offerId)
	local st = dc.state
	if #st.contracts.active >= Config.MAX_ACTIVE_CONTRACTS then
		return false, "Nombre maximum de contrats actifs atteint"
	end
	local offers = dc.volatile.offers
	for i, o in ipairs(offers) do
		if o.id == offerId then
			table.remove(offers, i)
			table.insert(st.contracts.active, o)
			Sync.mark(dc)
			return true, o
		end
	end
	return false, "Offre expirée"
end

function ContractSystem.cancel(dc, id)
	local st = dc.state
	for i, c in ipairs(st.contracts.active) do
		if c.id == id then
			local fee = c.penalty * 0.5
			st.money -= fee
			st.rep = math.max(0, st.rep - 2)
			st.contracts.failed += 1
			table.remove(st.contracts.active, i)
			Sync.mark(dc)
			return true, fee
		end
	end
	return false, "Contrat introuvable"
end

local function finish(dc, c)
	local st = dc.state
	local ratio = c.ticks > 0 and (c.okTicks / c.ticks * 100) or 0
	if ratio >= c.minUptime then
		local bonus = c.pay * c.hours * 0.1
		st.money += bonus
		st.totalEarned += bonus
		st.rep = math.min(100, st.rep + 1.5)
		st.contracts.completed += 1
		st.stats.contractsDone += 1
		Sync.notifyDc(dc, string.format("Contrat terminé : %s (%.1f%% de disponibilité). Bonus %s.", c.customer, ratio, Util.formatMoney(bonus)), "ok")
	else
		st.money -= c.penalty
		st.rep = math.max(0, st.rep - 3)
		st.contracts.failed += 1
		Sync.notifyDc(dc, string.format("Contrat échoué : %s (%.1f%% < %.1f%%). Pénalité %s.", c.customer, ratio, c.minUptime, Util.formatMoney(c.penalty)), "error")
	end
end

-- Un pas : retourne (paiementParHeure, infos). Consomme `free` pour les contrats satisfaits.
function ContractSystem.process(dc, free, latency, hours, mods)
	local st = dc.state
	local flags, counts = dc.flags or {}, dc.counts or { n = {} }

	-- Acceptation automatique (gestionnaires + recherche + réglage)
	if flags.autoContracts and st.settings.autoContracts and (counts.n.manager or 0) > 0 then
		local offers = dc.volatile.offers or {}
		-- On réserve virtuellement la capacité déjà promise
		local virt = {}
		for r, v in pairs(free) do
			virt[r] = v
		end
		for _, c in ipairs(st.contracts.active) do
			for r, n in pairs(c.need) do
				virt[r] = (virt[r] or 0) - n
			end
		end
		for i = #offers, 1, -1 do
			local o = offers[i]
			if #st.contracts.active < Config.MAX_ACTIVE_CONTRACTS and o.pay >= st.settings.minContractPay and fits(o, virt) and latency > 0 and latency <= o.maxLatency then
				for r, n in pairs(o.need) do
					virt[r] -= n
				end
				table.remove(offers, i)
				table.insert(st.contracts.active, o)
				Sync.notifyDc(dc, "Contrat accepté automatiquement : " .. o.customer, "info")
				Sync.mark(dc)
			end
		end
	end

	local payH = 0
	local info = {}
	local finished = {}
	for i, c in ipairs(st.contracts.active) do
		local ok = fits(c, free) and latency > 0 and latency <= c.maxLatency
		c.ticks += 1
		if ok then
			c.okTicks += 1
			for r, n in pairs(c.need) do
				free[r] -= n
			end
			payH += c.pay * mods.priceMult
		end
		c.hoursLeft -= hours
		info[c.id] = { ok = ok, ratio = c.okTicks / math.max(1, c.ticks) * 100, hoursLeft = c.hoursLeft }
		if c.hoursLeft <= 0 then
			table.insert(finished, i)
		end
	end
	for k = #finished, 1, -1 do
		local c = table.remove(st.contracts.active, finished[k])
		finish(dc, c)
		Sync.mark(dc)
	end
	ContractSystem.refresh(dc, false)
	return payH, info
end

return ContractSystem
