--[[
	Layout : géométrie partagée (parcelles, salles, cellules de la grille).
	Utilisé par le serveur (placement réel) et le client (aperçu / souris).
	Convention : une salle a une grille w x d. Une cellule (x, z) est indexée depuis 0.
	Un objet occupe w x d cellules (taille de base), permutées pour rot = 1 ou 3.
]]

local Config = require(script.Parent.Config)

local Layout = {}

local CELL = Config.CELL

-- Origine (coin) de la parcelle numéro `index` (1..PLOT_MAX)
function Layout.plotOrigin(index)
	local i = index - 1
	local col = i % Config.PLOT_COLUMNS
	local row = i // Config.PLOT_COLUMNS
	return Vector3.new(col * Config.PLOT_SPACING + 100, 0, row * Config.PLOT_SPACING + 100)
end

function Layout.plotSize()
	local cols = Config.ROOMS_PER_ROW
	local rows = 2
	return Vector3.new(
		cols * Config.ROOM_SLOT * CELL + Config.ROOM_MARGIN * 2,
		1,
		rows * Config.ROOM_SLOT * CELL + Config.ROOM_MARGIN * 2
	)
end

-- Décalage (studs) du coin de la salle `roomIndex` par rapport au coin de la parcelle
function Layout.roomOffset(roomIndex)
	local i = roomIndex - 1
	local col = i % Config.ROOMS_PER_ROW
	local row = i // Config.ROOMS_PER_ROW
	return Vector3.new(
		col * Config.ROOM_SLOT * CELL + Config.ROOM_MARGIN,
		0,
		row * Config.ROOM_SLOT * CELL + Config.ROOM_MARGIN
	)
end

function Layout.roomOrigin(plotIndex, roomIndex)
	return Layout.plotOrigin(plotIndex) + Layout.roomOffset(roomIndex)
end

-- Taille d'empreinte après rotation (en cellules)
function Layout.footprint(w, d, rot)
	if rot % 2 == 1 then
		return d, w
	end
	return w, d
end

-- Centre monde (au niveau du sol) d'un objet dont le coin haut-gauche est la cellule (x, z)
function Layout.cellToWorld(plotIndex, roomIndex, x, z, w, d, rot)
	local fw, fd = Layout.footprint(w, d, rot)
	local o = Layout.roomOrigin(plotIndex, roomIndex)
	return Vector3.new(o.X + (x + fw / 2) * CELL, Config.FLOOR_Y, o.Z + (z + fd / 2) * CELL)
end

-- Orientation de l'objet pour une rotation 0..3
function Layout.rotationCFrame(rot)
	return CFrame.Angles(0, math.rad(90 * (rot % 4)), 0)
end

-- Cellule (flottante arrondie vers le bas) correspondant à un point monde
function Layout.worldToCell(plotIndex, roomIndex, pos)
	local o = Layout.roomOrigin(plotIndex, roomIndex)
	return math.floor((pos.X - o.X) / CELL), math.floor((pos.Z - o.Z) / CELL)
end

-- Cellule d'origine pour que l'empreinte soit centrée sur un point monde
function Layout.snapOrigin(plotIndex, roomIndex, pos, w, d, rot)
	local fw, fd = Layout.footprint(w, d, rot)
	local o = Layout.roomOrigin(plotIndex, roomIndex)
	local cx = math.floor((pos.X - o.X) / CELL - fw / 2 + 0.5)
	local cz = math.floor((pos.Z - o.Z) / CELL - fd / 2 + 0.5)
	return cx, cz
end

-- Salle (index) contenant un point monde, ou nil. `roomDims` : tableau {w=,d=} par salle.
function Layout.roomAt(plotIndex, roomDims, pos)
	for i, dim in ipairs(roomDims) do
		local o = Layout.roomOrigin(plotIndex, i)
		if
			pos.X >= o.X
			and pos.X <= o.X + dim.w * CELL
			and pos.Z >= o.Z
			and pos.Z <= o.Z + dim.d * CELL
		then
			return i
		end
	end
	return nil
end

-- Coordonnées de cellule dans le repère de la parcelle (pour mesurer des distances entre salles)
function Layout.plotCell(roomIndex, x, z, fw, fd)
	local i = roomIndex - 1
	local col = i % Config.ROOMS_PER_ROW
	local row = i // Config.ROOMS_PER_ROW
	return col * Config.ROOM_SLOT + x + (fw or 1) / 2, row * Config.ROOM_SLOT + z + (fd or 1) / 2
end

-- Y a-t-il chevauchement entre deux rectangles (x, z, w, d) ?
function Layout.overlap(ax, az, aw, ad, bx, bz, bw, bd)
	return ax < bx + bw and bx < ax + aw and az < bz + bd and bz < az + ad
end

return Layout
