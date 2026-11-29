--[[
	Scenery : décor cartoon du monde et des parcelles.
	  - buildWorld()      : routes, trottoirs, arbres stylisés, buissons, fleurs, lampadaires, panneaux
	  - buildPlot(dc)     : parcelle bien délimitée (herbe claire, chemin, clôture avec portail, panneau du nom)
	  - buildExterior(dc) : bâtiments décoratifs qui ÉVOLUENT avec le niveau d'entreprise (1 à 5)
	Tout est ancré, sans collision (sauf rares exceptions), en formes simples : léger pour Roblox.
]]

local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Layout = require(Shared.Layout)
local Palette = require(Shared.Palette)

local Scenery = {}

local PLASTIC = Enum.Material.SmoothPlastic
local PI = math.pi

--------------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------------
local function mk(parent, name, size, cf, color, material, extra)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or PLASTIC
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if extra then
		for k, v in pairs(extra) do
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function ball(parent, name, d, pos, color, material, extra)
	local e = { Shape = Enum.PartType.Ball }
	if extra then
		for k, v in pairs(extra) do
			e[k] = v
		end
	end
	return mk(parent, name, Vector3.new(d, d, d), CFrame.new(pos), color, material, e)
end

-- Cylindre vertical dont la base est posée en pos
local function post(parent, name, d, h, pos, color, material, extra)
	local e = { Shape = Enum.PartType.Cylinder }
	if extra then
		for k, v in pairs(extra) do
			e[k] = v
		end
	end
	return mk(parent, name, Vector3.new(h, d, d), CFrame.new(pos + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, PI / 2), color, material, e)
end

local function box(parent, name, size, pos, color, material, extra)
	return mk(parent, name, size, CFrame.new(pos), color, material, extra)
end

local function label(part, text, color, face, font)
	local g = Instance.new("SurfaceGui")
	g.Face = face or Enum.NormalId.Front
	g.CanvasSize = Vector2.new(400, 120)
	g.Parent = part
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextScaled = true
	t.Font = font or Enum.Font.FredokaOne
	t.TextColor3 = color or Palette.ink
	t.Parent = g
	return t
end

local function tree(parent, pos, s, rng)
	local colorIdx = rng:NextInteger(1, 3)
	post(parent, "Trunk", 1.6 * s, 5 * s, pos, Palette.trunk, PLASTIC)
	ball(parent, "Leaves", 8 * s, pos + Vector3.new(0, 7.5 * s, 0), Palette.leaves[colorIdx], PLASTIC)
	ball(parent, "Leaves2", 5.2 * s, pos + Vector3.new(1.8 * s, 10.8 * s, 0.6 * s), Palette.leaves[(colorIdx % 3) + 1], PLASTIC)
end

local function bush(parent, pos, s, color)
	ball(parent, "Bush", 4 * s, pos + Vector3.new(0, 1.6 * s, 0), color or Palette.leaves[1], PLASTIC)
	ball(parent, "Bush2", 3 * s, pos + Vector3.new(2 * s, 1.2 * s, 0.5 * s), color or Palette.leaves[2], PLASTIC)
end

local function flower(parent, pos, color)
	post(parent, "Stem", 0.2, 1.4, pos, Palette.leaves[1], PLASTIC)
	ball(parent, "Bloom", 1, pos + Vector3.new(0, 1.6, 0), color, PLASTIC)
end

local function lamp(parent, pos)
	post(parent, "LampPost", 0.6, 7, pos, Palette.violet, PLASTIC)
	local b = ball(parent, "LampBulb", 1.8, pos + Vector3.new(0, 7.6, 0), Palette.yellow, Enum.Material.Neon)
	local l = Instance.new("PointLight")
	l.Range = 20
	l.Brightness = 0.5
	l.Color = Palette.yellow
	l.Shadows = false
	l.Parent = b
end

-- Panneau indicateur sur pied ; yaw = orientation autour de Y
local function signpost(parent, pos, yaw, text, color)
	post(parent, "SignPost", 0.8, 6, pos, Palette.wood, PLASTIC)
	local board = mk(parent, "SignBoard", Vector3.new(12, 3.6, 0.6), CFrame.new(pos + Vector3.new(0, 7, 0)) * CFrame.Angles(0, yaw, 0), color or Palette.orange, PLASTIC)
	label(board, text, Palette.cream, Enum.NormalId.Front)
	label(board, text, Palette.cream, Enum.NormalId.Back)
end

local function cloud(parent, pos, s)
	for i = 1, 3 do
		ball(parent, "Cloud", (6 - i) * s, pos + Vector3.new((i - 2) * 3.4 * s, (i == 2 and 1.2 or 0) * s, 0), Palette.cream, PLASTIC, { Transparency = 0.1 })
	end
end

--------------------------------------------------------------------------------
-- Monde global : routes, arbres, lampadaires
--------------------------------------------------------------------------------
function Scenery.buildWorld()
	local old = Workspace:FindFirstChild("Scenery")
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "Scenery"
	local rng = Random.new(2026)
	local cols = Config.PLOT_COLUMNS
	local rows = math.ceil(Config.PLOT_MAX / cols)
	local S = Config.PLOT_SPACING
	local size = Layout.plotSize()
	local minX, maxX = 100 - 60, 100 + cols * S + 30
	local minZ, maxZ = 100 - 62 - 40, 100 + rows * S - 62 + 40

	-- Routes horizontales (une avant chaque rangée et une après la dernière) avec trottoirs
	local roadZ = {}
	for r = 0, rows do
		local z = 100 + r * S - 62
		table.insert(roadZ, z)
		box(f, "Sidewalk", Vector3.new(maxX - minX, 0.2, 30), Vector3.new((minX + maxX) / 2, 0.1, z), Palette.path, PLASTIC)
		box(f, "Road", Vector3.new(maxX - minX, 0.3, 22), Vector3.new((minX + maxX) / 2, 0.15, z), Palette.road, PLASTIC)
		box(f, "RoadLine", Vector3.new(maxX - minX, 0.32, 0.8), Vector3.new((minX + maxX) / 2, 0.16, z), Palette.roadLine, PLASTIC)
	end
	-- Routes verticales
	local roadX = {}
	for c = 0, cols do
		local x = 100 + c * S - 14
		table.insert(roadX, x)
		box(f, "Sidewalk", Vector3.new(26, 0.2, maxZ - minZ), Vector3.new(x, 0.1, (minZ + maxZ) / 2), Palette.path, PLASTIC)
		box(f, "Road", Vector3.new(18, 0.3, maxZ - minZ), Vector3.new(x, 0.15, (minZ + maxZ) / 2), Palette.road, PLASTIC)
		box(f, "RoadLine", Vector3.new(0.8, 0.32, maxZ - minZ), Vector3.new(x, 0.16, (minZ + maxZ) / 2), Palette.roadLine, PLASTIC)
	end

	local function nearVerticalRoad(x)
		for _, rx in ipairs(roadX) do
			if math.abs(x - rx) < 18 then
				return true
			end
		end
		return false
	end

	-- Arbres, buissons et fleurs dans les bandes d'herbe de chaque côté des routes horizontales
	local flowerColors = { Palette.coral, Palette.yellow, Palette.cream, Palette.violet, Palette.orange }
	for _, rz in ipairs(roadZ) do
		for _, band in ipairs({ { rz - 53, rz - 20 }, { rz + 20, rz + 53 } }) do
			local x = minX + 20
			while x < maxX - 10 do
				if not nearVerticalRoad(x) then
					local z = rng:NextNumber(band[1], band[2])
					local roll = rng:NextNumber()
					if roll < 0.55 then
						tree(f, Vector3.new(x, 0.5, z), rng:NextNumber(0.9, 1.4), rng)
					elseif roll < 0.8 then
						bush(f, Vector3.new(x, 0.5, z), rng:NextNumber(0.9, 1.3), Palette.leaves[rng:NextInteger(1, 4)])
					else
						for _ = 1, 3 do
							flower(f, Vector3.new(x + rng:NextNumber(-3, 3), 0.5, z + rng:NextNumber(-3, 3)), flowerColors[rng:NextInteger(1, #flowerColors)])
						end
					end
				end
				x += rng:NextNumber(34, 60)
			end
		end
		-- Lampadaires le long du trottoir
		local x = minX + 40
		while x < maxX - 20 do
			if not nearVerticalRoad(x) then
				lamp(f, Vector3.new(x, 0.3, rz + 13.5))
			end
			x += 90
		end
	end

	-- Nuages décoratifs
	for _ = 1, 14 do
		cloud(f, Vector3.new(rng:NextNumber(minX, maxX), rng:NextNumber(150, 220), rng:NextNumber(minZ, maxZ)), rng:NextNumber(3, 5))
	end

	-- Panneau d'accueil
	local sx, sz = 100 - 14 + 30, roadZ[1] + 18
	signpost(f, Vector3.new(sx, 0.3, sz), 0, "DATA CITY", Palette.electric)
	signpost(f, Vector3.new(sx + 40, 0.3, sz), 0, "Votre datacenter >>", Palette.mint)

	f.Parent = Workspace
end

--------------------------------------------------------------------------------
-- Parcelle d'un joueur : sol, chemin, clôture avec portail
--------------------------------------------------------------------------------
function Scenery.buildPlot(dc)
	local folder = dc.folder
	local origin = Layout.plotOrigin(dc.plotIndex)
	local size = Layout.plotSize()
	local f = Instance.new("Folder")
	f.Name = "Decor"
	f.Parent = folder

	-- Sol de la parcelle (herbe claire) + liseré
	mk(f, "Ground", Vector3.new(size.X, 1, size.Z), CFrame.new(origin.X + size.X / 2, 0, origin.Z + size.Z / 2), Color3.fromRGB(168, 240, 150), PLASTIC, { CanCollide = true, CanQuery = true })
	local ground = f.Ground
	ground.Name = "PlotGround"

	-- Chemin crème de la porte de la salle 1 jusqu'au portail
	local room1 = dc.state.rooms[1]
	local pathX = origin.X + Config.ROOM_MARGIN + room1.w * Config.CELL / 2
	local z0 = origin.Z + Config.ROOM_MARGIN + room1.d * Config.CELL
	local z1 = origin.Z + size.Z
	box(f, "Path", Vector3.new(12, 0.15, z1 - z0), Vector3.new(pathX, 0.55, (z0 + z1) / 2), Palette.path, PLASTIC)
	-- Liseré de chemin
	box(f, "PathL", Vector3.new(1, 0.16, z1 - z0), Vector3.new(pathX - 6.5, 0.56, (z0 + z1) / 2), Palette.orange, PLASTIC)
	box(f, "PathR", Vector3.new(1, 0.16, z1 - z0), Vector3.new(pathX + 6.5, 0.56, (z0 + z1) / 2), Palette.orange, PLASTIC)

	-- Clôture : rails + poteaux à pompon, avec portail ouvert devant le chemin
	local postColors = { Palette.coral, Palette.yellow, Palette.mint, Palette.sky, Palette.violet }
	local idx = 0
	local function railAndPosts(a, b)
		local len = (b - a).Magnitude
		if len < 1 then
			return
		end
		local mid = (a + b) / 2
		local cf = CFrame.lookAt(mid, b)
		for _, hgt in ipairs({ 1.4, 2.8 }) do
			mk(f, "Rail", Vector3.new(0.5, 0.5, len), cf + Vector3.new(0, hgt, 0), Palette.cream, PLASTIC)
		end
		local n = math.max(1, math.floor(len / 22))
		for i = 0, n do
			local pos = a:Lerp(b, i / n)
			idx += 1
			post(f, "FencePost", 1.2, 3.6, pos + Vector3.new(0, 0.5, 0), Palette.cream, PLASTIC)
			ball(f, "FenceBall", 1.6, pos + Vector3.new(0, 4.4, 0), postColors[idx % #postColors + 1], PLASTIC)
		end
	end
	local o = origin
	local x0, x1, zA, zB = o.X + 3, o.X + size.X - 3, o.Z + 3, o.Z + size.Z - 3
	local gate = 12
	railAndPosts(Vector3.new(x0, 0, zA), Vector3.new(x1, 0, zA))
	railAndPosts(Vector3.new(x0, 0, zA), Vector3.new(x0, 0, zB))
	railAndPosts(Vector3.new(x1, 0, zA), Vector3.new(x1, 0, zB))
	railAndPosts(Vector3.new(x0, 0, zB), Vector3.new(pathX - gate, 0, zB))
	railAndPosts(Vector3.new(pathX + gate, 0, zB), Vector3.new(x1, 0, zB))
	-- Arche du portail
	post(f, "GateL", 1.6, 7, Vector3.new(pathX - gate, 0.5, zB), Palette.orange, PLASTIC)
	post(f, "GateR", 1.6, 7, Vector3.new(pathX + gate, 0.5, zB), Palette.orange, PLASTIC)
	local arch = box(f, "GateArch", Vector3.new(gate * 2 + 1.6, 2.6, 1), Vector3.new(pathX, 8.4, zB), Palette.yellow, PLASTIC)
	label(arch, dc.ownerName, Palette.ink, Enum.NormalId.Front)
	label(arch, dc.ownerName, Palette.ink, Enum.NormalId.Back)

	-- Buissons et fleurs devant le portail
	local rng = Random.new(dc.plotIndex * 97)
	for i = 1, 6 do
		local side = (i % 2 == 0) and 1 or -1
		bush(f, Vector3.new(pathX + side * rng:NextNumber(18, 90), 0.5, zB - rng:NextNumber(2, 8)), rng:NextNumber(0.8, 1.2), Palette.leaves[rng:NextInteger(1, 4)])
	end
	for i = 1, 10 do
		flower(f, Vector3.new(origin.X + rng:NextNumber(10, size.X - 10), 0.5, origin.Z + size.Z - rng:NextNumber(8, 16)), postColors[rng:NextInteger(1, #postColors)])
	end
end

--------------------------------------------------------------------------------
-- Bâtiments décoratifs qui évoluent avec le niveau
--------------------------------------------------------------------------------
local function windowsGrid(parent, cx, baseY, z, cols, rows, spacingX, spacingY, w, h, color)
	for c = 1, cols do
		for r = 1, rows do
			box(parent, "Window", Vector3.new(w, h, 0.4), Vector3.new(cx + (c - (cols + 1) / 2) * spacingX, baseY + r * spacingY, z), color or Color3.fromRGB(170, 230, 255), Enum.Material.Glass, { Transparency = 0.25 })
		end
	end
end

local function car(parent, pos, color)
	box(parent, "CarBody", Vector3.new(8, 2.4, 4.2), pos + Vector3.new(0, 1.9, 0), color, PLASTIC)
	box(parent, "CarTop", Vector3.new(4.4, 1.9, 3.8), pos + Vector3.new(-0.4, 3.9, 0), color, PLASTIC)
	box(parent, "CarGlass", Vector3.new(4.5, 1.2, 3.9), pos + Vector3.new(-0.4, 4.0, 0), Color3.fromRGB(190, 235, 255), Enum.Material.Glass)
	for _, sx in ipairs({ -2.6, 2.6 }) do
		for _, sz in ipairs({ -2, 2 }) do
			mk(parent, "Wheel", Vector3.new(0.9, 1.8, 1.8), CFrame.new(pos + Vector3.new(sx, 0.9, sz)) * CFrame.Angles(0, PI / 2, 0), Palette.ink, PLASTIC, { Shape = Enum.PartType.Cylinder })
		end
	end
end

local function spinner(part, speed, axis)
	part:SetAttribute("FanSpeed", speed)
	part:SetAttribute("FanAxis", axis or "Z")
	CollectionService:AddTag(part, "DCFan")
end

local function windTurbine(parent, pos)
	post(parent, "TurbinePole", 1.2, 14, pos, Palette.cream, PLASTIC)
	local hub = Vector3.new(pos.X, pos.Y + 14, pos.Z - 1)
	ball(parent, "TurbineHub", 2, hub, Palette.coral, PLASTIC)
	for i = 0, 2 do
		local p = mk(parent, "TurbineBlade", Vector3.new(9, 1.2, 0.3), CFrame.new(hub + Vector3.new(0, 0, -0.8)) * CFrame.Angles(0, 0, i * PI / 3), Palette.cream, PLASTIC)
		spinner(p, 2.2, "Z")
	end
end

function Scenery.buildExterior(dc)
	local folder = dc.folder
	local old = folder:FindFirstChild("Exterior")
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "Exterior"
	f.Parent = folder

	local tier = dc.state.tier
	local origin = Layout.plotOrigin(dc.plotIndex)
	local size = Layout.plotSize()
	local room1 = dc.state.rooms[1]
	local pathX = origin.X + Config.ROOM_MARGIN + room1.w * Config.CELL / 2
	local zB = origin.Z + size.Z - 3
	local cx = origin.X + size.X / 2
	local backZ = origin.Z - 30 -- derrière la parcelle (entre la clôture et le trottoir de la route nord)

	-- Petits accessoires toujours présents : boîte aux lettres + panneau du niveau
	box(f, "MailPost", Vector3.new(0.8, 3.2, 0.8), Vector3.new(pathX + 18, 2.1, zB - 6), Palette.wood, PLASTIC)
	box(f, "Mailbox", Vector3.new(3, 2, 2.4), Vector3.new(pathX + 18, 4.6, zB - 6), Palette.coral, PLASTIC)
	ball(f, "MailTop", 2.4, Vector3.new(pathX + 18, 5.6, zB - 6), Palette.coral, PLASTIC)
	local names = { "GARAGE INFO", "PETIT DATA CENTER", "DATA CENTER PRO", "CAMPUS TECH", "COMPLEXE MONDIAL" }
	local colors = { Palette.orange, Palette.electric, Palette.turquoise, Palette.violet, Palette.coral }
	signpost(f, Vector3.new(pathX - 22, 0.5, zB - 8), 0, names[tier], colors[tier])

	if tier == 1 then
		-- Garage : pile de cartons colorés + vélo-trottinette
		local cols = { Palette.yellow, Palette.coral, Palette.mint }
		for i = 1, 3 do
			box(f, "Crate", Vector3.new(5, 5, 5), Vector3.new(pathX - 50 + i * 6, 3, zB - 14), cols[i], PLASTIC)
		end
		box(f, "Crate", Vector3.new(4, 4, 4), Vector3.new(pathX - 44, 7.4, zB - 14), Palette.sky, PLASTIC)
	elseif tier == 2 then
		-- Petit datacenter moderne : parking avec voitures, drapeau bleu, antenne
		box(f, "Parking", Vector3.new(60, 0.2, 26), Vector3.new(pathX + 60, 0.6, zB - 16), Palette.road, PLASTIC)
		car(f, Vector3.new(pathX + 46, 0.6, zB - 16), Palette.coral)
		car(f, Vector3.new(pathX + 68, 0.6, zB - 16), Palette.yellow)
		post(f, "FlagPole", 0.6, 18, Vector3.new(pathX - 30, 0.5, zB - 10), Palette.cream, PLASTIC)
		box(f, "Flag", Vector3.new(7, 4, 0.3), Vector3.new(pathX - 26.5, 16, zB - 10), Palette.electric, PLASTIC)
		post(f, "Antenna", 0.5, 22, Vector3.new(pathX + 100, 0.5, zB - 30), Palette.coral, PLASTIC)
		ball(f, "AntennaTip", 2, Vector3.new(pathX + 100, 23, zB - 30), Palette.yellow, Enum.Material.Neon)
	elseif tier == 3 then
		-- Datacenter professionnel : grand immeuble cartoon derrière + parking + antennes
		local bw, bh = size.X * 0.7, 48
		box(f, "BuildingBack", Vector3.new(bw, bh, 28), Vector3.new(cx, bh / 2, backZ), Palette.mint, PLASTIC)
		box(f, "BuildingRoof", Vector3.new(bw + 3, 3, 31), Vector3.new(cx, bh + 1.5, backZ), Palette.violet, PLASTIC)
		windowsGrid(f, cx, 6, backZ + 14.2, 12, 4, bw / 13, 9, 6, 5)
		local sign = box(f, "BigSign", Vector3.new(60, 10, 1), Vector3.new(cx, bh + 10, backZ + 14), Palette.yellow, PLASTIC)
		label(sign, "DATA CENTER", Palette.ink, Enum.NormalId.Front)
		label(sign, "DATA CENTER", Palette.ink, Enum.NormalId.Back)
		for _, dx in ipairs({ -60, 60 }) do
			post(f, "Dish", 0.8, 6, Vector3.new(cx + dx, bh + 3, backZ), Palette.cream, PLASTIC)
			ball(f, "DishBall", 8, Vector3.new(cx + dx, bh + 11, backZ), Palette.cream, PLASTIC)
		end
		box(f, "Parking", Vector3.new(70, 0.2, 26), Vector3.new(pathX + 70, 0.6, zB - 16), Palette.road, PLASTIC)
		car(f, Vector3.new(pathX + 50, 0.6, zB - 16), Palette.electric)
		car(f, Vector3.new(pathX + 72, 0.6, zB - 16), Palette.mint)
		car(f, Vector3.new(pathX + 94, 0.6, zB - 16), Palette.coral)
	elseif tier == 4 then
		-- Campus : trois tours colorées reliées, éoliennes, fontaine
		local towers = { { -90, 80, Palette.electric }, { 0, 110, Palette.violet }, { 90, 70, Palette.coral } }
		for _, t in ipairs(towers) do
			local x, h, col = cx + t[1], t[2], t[3]
			box(f, "Tower", Vector3.new(44, h, 28), Vector3.new(x, h / 2, backZ), col, PLASTIC)
			box(f, "TowerRoof", Vector3.new(48, 3, 32), Vector3.new(x, h + 1.5, backZ), Palette.cream, PLASTIC)
			ball(f, "TowerBall", 10, Vector3.new(x, h + 7, backZ), Palette.yellow, Enum.Material.Neon)
			windowsGrid(f, x, 8, backZ + 14.2, 4, math.floor((h - 14) / 14), 10, 14, 6, 8)
		end
		for _, x in ipairs({ -45, 45 }) do
			mk(f, "Skybridge", Vector3.new(46, 5, 5), CFrame.new(cx + x, 40, backZ), Palette.turquoise, Enum.Material.Neon, { Transparency = 0.2 })
		end
		windTurbine(f, Vector3.new(cx - 140, 0.5, backZ + 10))
		windTurbine(f, Vector3.new(cx + 140, 0.5, backZ + 10))
		-- Fontaine
		mk(f, "Fountain", Vector3.new(1.2, 16, 16), CFrame.new(pathX - 60, 1.2, zB - 20) * CFrame.Angles(0, 0, PI / 2), Palette.cream, PLASTIC, { Shape = Enum.PartType.Cylinder })
		mk(f, "Water", Vector3.new(0.4, 14, 14), CFrame.new(pathX - 60, 1.9, zB - 20) * CFrame.Angles(0, 0, PI / 2), Palette.water, Enum.Material.Neon, { Shape = Enum.PartType.Cylinder, Transparency = 0.2 })
		ball(f, "Spout", 3, Vector3.new(pathX - 60, 4.5, zB - 20), Palette.water, Enum.Material.Neon, { Transparency = 0.3 })
	else
		-- Complexe futuriste : tour centrale en verre, anneaux tournants, dôme lumineux, faisceau vers le ciel
		local h = 150
		box(f, "CoreTower", Vector3.new(50, h, 30), Vector3.new(cx, h / 2, backZ), Palette.cream, Enum.Material.Glass, { Transparency = 0.15 })
		box(f, "CoreCenter", Vector3.new(20, h + 10, 12), Vector3.new(cx, (h + 10) / 2, backZ), Palette.sky, Enum.Material.Neon, { Transparency = 0.3 })
		for i, y in ipairs({ 55, 95, 135 }) do
			local ring = mk(f, "Ring" .. i, Vector3.new(1.4, 74 - i * 8, 74 - i * 8), CFrame.new(cx, y, backZ) * CFrame.Angles(0, 0, PI / 2), i % 2 == 0 and Palette.coral or Palette.yellow, Enum.Material.Neon, { Shape = Enum.PartType.Cylinder, Transparency = 0.15 })
			spinner(ring, i % 2 == 0 and 0.7 or -0.5, "X")
		end
		local dome = ball(f, "Dome", 90, Vector3.new(cx, 0, backZ + 25), Palette.turquoise, Enum.Material.ForceField, { Transparency = 0.6 })
		mk(f, "Beam", Vector3.new(400, 3, 3), CFrame.new(cx, 200 + h, backZ) * CFrame.Angles(0, 0, PI / 2), Palette.yellow, Enum.Material.Neon, { Shape = Enum.PartType.Cylinder, Transparency = 0.5 })
		for i = 1, 8 do
			local a = i * PI / 4
			local cube = box(f, "FloatCube", Vector3.new(4, 4, 4), Vector3.new(cx + math.cos(a) * 95, 40 + (i % 3) * 18, backZ + math.sin(a) * 20), Palette[({ "coral", "mint", "yellow", "violet" })[i % 4 + 1]], Enum.Material.Neon)
		end
		windTurbine(f, Vector3.new(cx - 150, 0.5, backZ + 10))
		windTurbine(f, Vector3.new(cx + 150, 0.5, backZ + 10))
		windTurbine(f, Vector3.new(cx - 125, 0.5, backZ + 30))
		windTurbine(f, Vector3.new(cx + 125, 0.5, backZ + 30))
	end
end

return Scenery
