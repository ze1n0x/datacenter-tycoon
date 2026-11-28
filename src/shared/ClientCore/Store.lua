--[[
	Store : état local du client (copie en lecture seule envoyée par le serveur) + signaux.
	  Store.ctx   : { ownerId, ownerName, plotIndex, role (1..4), own }
	  Store.state : état persistant du datacenter consulté
	  Store.sim   : résumé de simulation (1 Hz)
	  Store.build : mode de construction en cours (géré par BuildController)
]]

local Signal = require(script.Parent.Signal)

local Store = {
	ctx = nil,
	state = nil,
	sim = nil,
	offers = {},
	candidates = {},
	leaderboard = nil,
	build = nil, -- { kind = "place"|"move"|"link"|"delete"|"inspect", item = id, cable = id }
	selectedRack = nil,
	changed = Signal.new(), -- fire(kind) : "state" | "sim" | "lb" | "build" | "select"
	toasts = Signal.new(), -- fire(text, kind)
}

function Store.setSnapshot(snap)
	Store.ctx = snap.ctx
	Store.state = snap.state
	Store.offers = snap.offers or {}
	Store.candidates = snap.candidates or {}
	if snap.sim then
		Store.sim = snap.sim
	end
	Store.changed:fire("state")
end

function Store.setSim(sim)
	Store.sim = sim
	Store.changed:fire("sim")
end

function Store.setLeaderboard(lb)
	Store.leaderboard = lb
	Store.changed:fire("lb")
end

function Store.setBuild(b)
	Store.build = b
	Store.changed:fire("build")
end

function Store.select(rackId)
	Store.selectedRack = rackId
	Store.changed:fire("select")
end

function Store.toast(text, kind)
	Store.toasts:fire(text, kind or "info")
end

-- Niveau de permission (1 visiteur, 2 opérateur, 3 gestionnaire, 4 propriétaire)
function Store.role()
	return Store.ctx and Store.ctx.role or 1
end

function Store.can(level)
	return Store.role() >= level
end

return Store
