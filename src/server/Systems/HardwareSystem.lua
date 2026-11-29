--[[
	HardwareSystem : installation des serveurs dans les racks et des composants dans les serveurs.
	Revente à SELL_RATIO de la valeur. Tout est validé côté serveur.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local Hardware = require(Shared.Hardware)
local Util = require(Shared.Util)
local BuildSystem = require(script.Parent.BuildSystem)
local Sync = require(script.Parent.Parent.Core.Sync)
local Renderer = require(script.Parent.Parent.World.Renderer)

local HardwareSystem = {}

local function getRack(st, id)
	local b = type(id) == "string" and st.buildings[id]
	if b and b.servers then
		return b
	end
	return nil
end

local function getServer(rack, sid)
	for i, srv in ipairs(rack.servers) do
		if srv.id == sid then
			return srv, i
		end
	end
	return nil
end

local function funds(st, cost)
	if st.money < cost then
		return false, "Fonds insuffisants (" .. Util.formatMoney(cost) .. ")"
	end
	return true
end

function HardwareSystem.addServer(dc, p)
	local st = dc.state
	if type(p) ~= "table" then
		return false, "Requête invalide"
	end
	local rack = getRack(st, p.rack)
	local sc = Catalog.get(p.sv)
	if not rack or not sc or sc.cat ~= "server" then
		return false, "Rack ou serveur introuvable"
	end
	if not Catalog.isUnlocked(st, p.sv) then
		return false, "Serveur non débloqué"
	end
	local usedU = 0
	for _, srv in ipairs(rack.servers) do
		usedU += Catalog.get(srv.sv).u
	end
	if usedU + sc.u > Catalog.get(rack.t).u then
		return false, "Pas assez d'unités de rack libres"
	end
	local ok, err = funds(st, sc.price)
	if not ok then
		return false, err
	end
	st.money -= sc.price
	local srv = Hardware.newServer(BuildSystem.newId(st, "s"), p.sv)
	table.insert(rack.servers, srv)
	st.stats.serversBuilt += 1
	Renderer.refreshBuilding(dc, rack.id)
	Sync.mark(dc)
	return true, srv.id
end

function HardwareSystem.removeServer(dc, p)
	local st = dc.state
	local rack = type(p) == "table" and getRack(st, p.rack)
	local srv, idx
	if rack then
		srv, idx = getServer(rack, p.server)
	end
	if not srv then
		return false, "Serveur introuvable"
	end
	local refund = math.floor(Hardware.serverStats(srv).value * Config.SELL_RATIO)
	st.money += refund
	table.remove(rack.servers, idx)
	dc.repairs[srv.id] = nil
	Renderer.refreshBuilding(dc, rack.id)
	Sync.mark(dc)
	return true, refund
end

function HardwareSystem.install(dc, p)
	local st = dc.state
	local rack = type(p) == "table" and getRack(st, p.rack)
	local srv = rack and getServer(rack, p.server)
	local item = type(p) == "table" and Catalog.get(p.item)
	if not srv or not item or not Hardware.LIST_KEY[item.cat] then
		return false, "Composant ou serveur introuvable"
	end
	if not Catalog.isUnlocked(st, item.id) then
		return false, "Composant non débloqué"
	end
	local ok, err = Hardware.canInstall(srv, item.id)
	if not ok then
		return false, err
	end
	ok, err = funds(st, item.price)
	if not ok then
		return false, err
	end
	st.money -= item.price
	table.insert(srv[Hardware.LIST_KEY[item.cat]], item.id)
	Renderer.refreshBuilding(dc, rack.id)
	Sync.mark(dc)
	return true
end

function HardwareSystem.uninstall(dc, p)
	local st = dc.state
	local rack = type(p) == "table" and getRack(st, p.rack)
	local srv = rack and getServer(rack, p.server)
	local key = type(p) == "table" and Hardware.LIST_KEY[p.cat]
	if not srv or not key then
		return false, "Composant introuvable"
	end
	local list = srv[key]
	if type(p.index) ~= "number" or p.index ~= math.floor(p.index) or not list[p.index] then
		return false, "Composant introuvable"
	end
	local item = Catalog.get(list[p.index])
	table.remove(list, p.index)
	local refund = math.floor(item.price * Config.SELL_RATIO)
	st.money += refund
	Renderer.refreshBuilding(dc, rack.id)
	Sync.mark(dc)
	return true, refund
end

function HardwareSystem.toggleServer(dc, p)
	local st = dc.state
	local rack = type(p) == "table" and getRack(st, p.rack)
	local srv = rack and getServer(rack, p.server)
	if not srv then
		return false, "Serveur introuvable"
	end
	srv.off = (not srv.off) or nil
	Sync.mark(dc)
	return true
end

-- Raccordement électrique : niveau suivant
function HardwareSystem.upgradeGrid(dc)
	local st = dc.state
	local nextLevel = Catalog.GRID[st.gridLevel + 1]
	if not nextLevel then
		return false, "Niveau maximal de raccordement atteint"
	end
	if st.tier < nextLevel.tier then
		return false, "Niveau d'entreprise insuffisant"
	end
	local ok, err = funds(st, nextLevel.cost)
	if not ok then
		return false, err
	end
	st.money -= nextLevel.cost
	st.gridLevel += 1
	Sync.mark(dc)
	return true
end

return HardwareSystem
