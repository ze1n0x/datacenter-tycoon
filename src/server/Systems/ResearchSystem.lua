--[[
	ResearchSystem : file de recherche (une recherche à la fois). Coûte de l'argent et du temps réel.
	La progression se base sur os.time() : elle continue même si un autre onglet/serveur est utilisé,
	et est donc robuste à la sauvegarde.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Research = require(Shared.Research)
local Util = require(Shared.Util)
local Sync = require(script.Parent.Parent.Core.Sync)

local ResearchSystem = {}

function ResearchSystem.start(dc, id)
	local st = dc.state
	if st.research.active then
		return false, "Une recherche est déjà en cours"
	end
	local ok, err = Research.canStart(st, id)
	if not ok then
		return false, err
	end
	local n = Research.get(id)
	if st.money < n.cost then
		return false, "Fonds insuffisants (" .. Util.formatMoney(n.cost) .. ")"
	end
	st.money -= n.cost
	st.research.active = { id = id, endsAt = os.time() + n.time }
	Sync.mark(dc)
	return true
end

function ResearchSystem.cancel(dc)
	local st = dc.state
	local a = st.research.active
	if not a then
		return false, "Aucune recherche en cours"
	end
	local n = Research.get(a.id)
	local refund = math.floor(n.cost * 0.5)
	st.money += refund
	st.research.active = nil
	Sync.mark(dc)
	return true, refund
end

function ResearchSystem.tick(dc)
	local st = dc.state
	local a = st.research.active
	if a and os.time() >= a.endsAt then
		st.research.done[a.id] = true
		st.research.active = nil
		Sync.notifyDc(dc, "Recherche terminée : " .. Research.get(a.id).name, "ok")
		Sync.mark(dc)
	end
end

function ResearchSystem.progress(dc)
	local a = dc.state.research.active
	if not a then
		return nil
	end
	local n = Research.get(a.id)
	return { id = a.id, remaining = math.max(0, a.endsAt - os.time()), total = n.time }
end

return ResearchSystem
