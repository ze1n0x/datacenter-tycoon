--[[
	BuildSystem : construction (placement, déplacement, rotation, suppression, câblage, salles).
	Toutes les entrées viennent du client : tout est revalidé ici (types, bornes, chevauchement,
	déblocage, argent). Retourne (ok, donnée | message d'erreur).
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local Layout = require(Shared.Layout)
local Tiers = require(Shared.Tiers)
local Hardware = require(Shared.Hardware)
local Util = require(Shared.Util)
local Topology = require(script.Parent.Topology)
local Sync = require(script.Parent.Parent.Core.Sync)
local Renderer = require(script.Parent.Parent.World.Renderer)

local BuildSystem = {}

local function isInt(v)
	return Util.isFiniteNumber(v) and v == math.floor(v)
end

local function newId(st, prefix)
	local id = prefix .. st.nextId
	st.nextId += 1
	return id
end
BuildSystem.newId = newId

local function countBuildings(st)
	local n = 0
	for _ in pairs(st.buildings) do
		n += 1
	end
	return n
end

-- Vérifie qu'un rectangle est libre et dans la salle. `ignore` : id à ignorer (déplacement).
function BuildSystem.canFit(st, roomIdx, x, z, fw, fd, ignore)
	local room = st.rooms[roomIdx]
	if not room then
		return false, "Salle inexistante"
	end
	if x < 0 or z < 0 or x + fw > room.w or z + fd > room.d then
		return false, "Hors de la salle"
	end
	for id, b in pairs(st.buildings) do
		if id ~= ignore and b.room == roomIdx then
			local def = Catalog.get(b.t)
			local bw, bd = Layout.footprint(def.size[1], def.size[2], b.rot)
			if Layout.overlap(x, z, fw, fd, b.x, b.z, bw, bd) then
				return false, "Emplacement occupé"
			end
		end
	end
	return true
end

function BuildSystem.place(dc, p)
	local st = dc.state
	if type(p) ~= "table" then
		return false, "Requête invalide"
	end
	local def = Catalog.get(p.type)
	if not def or not Catalog.PLACEABLE[def.cat] then
		return false, "Équipement inconnu"
	end
	if not (isInt(p.room) and isInt(p.x) and isInt(p.z) and isInt(p.rot) and p.rot >= 0 and p.rot <= 3) then
		return false, "Position invalide"
	end
	if not Catalog.isUnlocked(st, p.type) then
		return false, "Équipement non débloqué"
	end
	if countBuildings(st) >= Config.MAX_BUILDINGS then
		return false, "Limite d'équipements atteinte"
	end
	local fw, fd = Layout.footprint(def.size[1], def.size[2], p.rot)
	local ok, err = BuildSystem.canFit(st, p.room, p.x, p.z, fw, fd, nil)
	if not ok then
		return false, err
	end
	if st.money < def.price then
		return false, "Fonds insuffisants (" .. Util.formatMoney(def.price) .. ")"
	end
	st.money -= def.price
	local id = newId(st, "b")
	local b = { id = id, t = p.type, room = p.room, x = p.x, z = p.z, rot = p.rot }
	if def.cat == "rack" then
		b.servers = {}
	end
	st.buildings[id] = b
	Renderer.addBuilding(dc, b)
	Sync.mark(dc)
	return true, id
end

function BuildSystem.move(dc, p)
	local st = dc.state
	if type(p) ~= "table" or type(p.id) ~= "string" then
		return false, "Requête invalide"
	end
	local b = st.buildings[p.id]
	if not b then
		return false, "Équipement introuvable"
	end
	if not (isInt(p.room) and isInt(p.x) and isInt(p.z) and isInt(p.rot) and p.rot >= 0 and p.rot <= 3) then
		return false, "Position invalide"
	end
	local def = Catalog.get(b.t)
	local fw, fd = Layout.footprint(def.size[1], def.size[2], p.rot)
	local ok, err = BuildSystem.canFit(st, p.room, p.x, p.z, fw, fd, p.id)
	if not ok then
		return false, err
	end
	b.room, b.x, b.z, b.rot = p.room, p.x, p.z, p.rot
	Renderer.moveBuilding(dc, b)
	Renderer.updateCables(dc)
	Sync.mark(dc)
	return true
end

local function detachLinksTo(st, id)
	for _, other in pairs(st.buildings) do
		if other.link and other.link.to == id then
			other.link = nil
		end
	end
end

-- Valeur de revente d'un bâtiment (serveurs inclus)
function BuildSystem.value(b)
	local v = Catalog.get(b.t).price
	for _, srv in ipairs(b.servers or {}) do
		v += Hardware.serverStats(srv).value
	end
	return v
end

function BuildSystem.remove(dc, id)
	local st = dc.state
	local b = type(id) == "string" and st.buildings[id]
	if not b then
		return false, "Équipement introuvable"
	end
	local refund = math.floor(BuildSystem.value(b) * Config.SELL_RATIO)
	st.money += refund
	for _, srv in ipairs(b.servers or {}) do
		dc.repairs[srv.id] = nil
	end
	dc.repairs[id] = nil
	st.buildings[id] = nil
	detachLinksTo(st, id)
	Renderer.removeBuilding(dc, id)
	Renderer.updateCables(dc)
	Sync.mark(dc)
	return true, refund
end

function BuildSystem.link(dc, p)
	local st = dc.state
	if type(p) ~= "table" or type(p.from) ~= "string" or type(p.to) ~= "string" or type(p.cable) ~= "string" then
		return false, "Requête invalide"
	end
	local a, b = st.buildings[p.from], st.buildings[p.to]
	if not a or not b or a == b then
		return false, "Équipements introuvables"
	end
	local cable = Catalog.get(p.cable)
	if not cable or cable.cat ~= "cable" or not Catalog.isUnlocked(st, p.cable) then
		return false, "Câble indisponible"
	end
	local ac, bc = Catalog.get(a.t).cat, Catalog.get(b.t).cat
	local okType = (ac == "rack" and (bc == "switch" or bc == "router")) or (ac == "switch" and bc == "router")
	if not okType then
		return false, "Connexion impossible : un rack se branche sur un switch ou un routeur, un switch sur un routeur"
	end
	-- Ports disponibles sur la cible (hors lien existant de a)
	local used = 0
	for id, o in pairs(st.buildings) do
		if id ~= a.id and o.link and o.link.to == b.id then
			used += 1
		end
	end
	if used >= Catalog.get(b.t).ports then
		return false, "Plus de port disponible sur " .. Catalog.get(b.t).name
	end
	local cost = Topology.cableLength(a, b) * cable.price
	if st.money < cost then
		return false, "Fonds insuffisants (" .. Util.formatMoney(cost) .. ")"
	end
	st.money -= cost
	a.link = { to = b.id, cable = p.cable }
	Renderer.updateCables(dc)
	Sync.mark(dc)
	return true, cost
end

function BuildSystem.unlink(dc, id)
	local b = type(id) == "string" and dc.state.buildings[id]
	if not b or not b.link then
		return false, "Aucune connexion"
	end
	b.link = nil
	Renderer.updateCables(dc)
	Sync.mark(dc)
	return true
end

-- Prix d'un câble pour l'aperçu client / vérification
function BuildSystem.cableCost(st, fromId, toId, cableId)
	local a, b, c = st.buildings[fromId], st.buildings[toId], Catalog.get(cableId)
	if not a or not b or not c then
		return nil
	end
	return Topology.cableLength(a, b) * c.price
end

-- Agrandit une salle d'une rangée/colonne ("w" ou "d")
function BuildSystem.expandRoom(dc, p)
	local st = dc.state
	if type(p) ~= "table" or not isInt(p.room) or (p.axis ~= "w" and p.axis ~= "d") then
		return false, "Requête invalide"
	end
	local room = st.rooms[p.room]
	if not room then
		return false, "Salle inexistante"
	end
	local tier = Tiers.get(st.tier)
	if room[p.axis] >= tier.maxRoom then
		return false, "Taille maximale atteinte pour ce niveau"
	end
	local cost = Tiers.expandCost(room.w, room.d, st.tier)
	if st.money < cost then
		return false, "Fonds insuffisants (" .. Util.formatMoney(cost) .. ")"
	end
	st.money -= cost
	room[p.axis] += 1
	Renderer.refreshRoom(dc, p.room)
	Sync.mark(dc)
	return true, cost
end

function BuildSystem.newRoom(dc)
	local st = dc.state
	local tier = Tiers.get(st.tier)
	if #st.rooms >= tier.rooms then
		return false, "Nombre maximal de salles pour ce niveau"
	end
	local cost = Tiers.newRoomCost(#st.rooms + 1, st.tier)
	if st.money < cost then
		return false, "Fonds insuffisants (" .. Util.formatMoney(cost) .. ")"
	end
	st.money -= cost
	table.insert(st.rooms, { w = Config.START_ROOM.w, d = Config.START_ROOM.d })
	Renderer.refreshRoom(dc, #st.rooms)
	Sync.mark(dc)
	return true, cost
end

return BuildSystem
