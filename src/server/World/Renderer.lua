--[[
	Renderer : représentation 3D d'un datacenter (salles, équipements, câbles, voyants).
	Le serveur est l'unique source de vérité : il construit les modèles réels dans Workspace.Plots.
	Les animations (ventilateurs, clignotement, écrans) sont gérées côté client à partir de tags/attributs.
]]

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local Cosmetics = require(Shared.Cosmetics)
local Layout = require(Shared.Layout)
local ModelFactory = require(Shared.ModelFactory)
local Tiers = require(Shared.Tiers)

local Renderer = {}

local CELL = Config.CELL

local function plotsRoot()
	local root = Workspace:FindFirstChild("Plots")
	if not root then
		root = Instance.new("Folder")
		root.Name = "Plots"
		root.Parent = Workspace
	end
	return root
end

local function mkPart(parent, name, size, cf, color, material, extra)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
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

local function skinOf(dc)
	return dc.state.cosmetics.equipped.skin
end

-- Salle : sol, grille, murs avec porte, éclairage, enseigne
local function buildRoom(dc, idx)
	local st = dc.state
	local room = st.rooms[idx]
	local style = Tiers.get(st.tier).style
	local origin = Layout.roomOrigin(dc.plotIndex, idx)
	local W, D = room.w * CELL, room.d * CELL
	local m = Instance.new("Model")
	m.Name = "Room_" .. idx

	mkPart(m, "Floor", Vector3.new(W, 1, D), CFrame.new(origin.X + W / 2, Config.FLOOR_Y - 0.5, origin.Z + D / 2), style.floor, style.material)

	-- Grille de construction (affichée par le client en mode construction)
	local floor = m.Floor
	local gui = Instance.new("SurfaceGui")
	gui.Name = "GridGui"
	gui.Face = Enum.NormalId.Top
	gui.Adornee = floor
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(room.w * 40, room.d * 40)
	gui.LightInfluence = 0
	gui.Enabled = false
	gui.Parent = floor
	for i = 0, room.w do
		local f = Instance.new("Frame")
		f.BackgroundColor3 = style.trim
		f.BackgroundTransparency = 0.55
		f.BorderSizePixel = 0
		f.Size = UDim2.new(0, 2, 1, 0)
		f.Position = UDim2.new(0, i * 40 - 1, 0, 0)
		f.Parent = gui
	end
	for j = 0, room.d do
		local f = Instance.new("Frame")
		f.BackgroundColor3 = style.trim
		f.BackgroundTransparency = 0.55
		f.BorderSizePixel = 0
		f.Size = UDim2.new(1, 0, 0, 2)
		f.Position = UDim2.new(0, 0, 0, j * 40 - 1)
		f.Parent = gui
	end

	-- Murs (la porte est au milieu du mur sud, z = D)
	local h = Config.WALL_H
	local t = 1
	local wallColor, wallMat = style.wall, style.wallMat
	local wallExtra = wallMat == Enum.Material.Glass and { Transparency = 0.55 } or nil
	local y = Config.FLOOR_Y + h / 2
	mkPart(m, "WallN", Vector3.new(W + t * 2, h, t), CFrame.new(origin.X + W / 2, y, origin.Z - t / 2), wallColor, wallMat, wallExtra)
	mkPart(m, "WallW", Vector3.new(t, h, D), CFrame.new(origin.X - t / 2, y, origin.Z + D / 2), wallColor, wallMat, wallExtra)
	mkPart(m, "WallE", Vector3.new(t, h, D), CFrame.new(origin.X + W + t / 2, y, origin.Z + D / 2), wallColor, wallMat, wallExtra)
	local doorW = 8
	local segW = (W - doorW) / 2
	mkPart(m, "WallSL", Vector3.new(segW, h, t), CFrame.new(origin.X + segW / 2, y, origin.Z + D + t / 2), wallColor, wallMat, wallExtra)
	mkPart(m, "WallSR", Vector3.new(segW, h, t), CFrame.new(origin.X + W - segW / 2, y, origin.Z + D + t / 2), wallColor, wallMat, wallExtra)
	mkPart(m, "DoorTop", Vector3.new(doorW, h - 9, t), CFrame.new(origin.X + W / 2, Config.FLOOR_Y + 9 + (h - 9) / 2, origin.Z + D + t / 2), wallColor, wallMat, wallExtra)
	-- Bandeau lumineux de niveau
	mkPart(m, "Trim", Vector3.new(W + t * 2, 0.5, 0.2), CFrame.new(origin.X + W / 2, Config.FLOOR_Y + h - 0.5, origin.Z + 0.1), style.trim, Enum.Material.Neon, { CanCollide = false })

	-- Éclairage de plafond (luminaires)
	local step = 6 * CELL
	local nx, nz = math.max(1, math.floor(W / step + 0.5)), math.max(1, math.floor(D / step + 0.5))
	for i = 1, nx do
		for j = 1, nz do
			local lx = origin.X + (i - 0.5) * (W / nx)
			local lz = origin.Z + (j - 0.5) * (D / nz)
			local lamp = mkPart(m, "Lamp", Vector3.new(4, 0.3, 1.2), CFrame.new(lx, Config.FLOOR_Y + h - 0.3, lz), Color3.fromRGB(235, 245, 255), Enum.Material.Neon, { CanCollide = false })
			local light = Instance.new("PointLight")
			light.Range = math.min(40, 18 + st.tier * 4)
			light.Brightness = 0.9
			light.Color = Color3.fromRGB(225, 235, 255)
			light.Shadows = false
			light.Parent = lamp
		end
	end

	-- Enseigne de salle
	local sign = mkPart(m, "Sign", Vector3.new(10, 2.2, 0.3), CFrame.new(origin.X + W / 2, Config.FLOOR_Y + h + 1.6, origin.Z + D + 0.4), Color3.fromRGB(12, 14, 18), Enum.Material.SmoothPlastic, { CanCollide = false })
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.Parent = sign
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.TextColor3 = style.trim
	lbl.Text = string.format("SALLE %d", idx)
	lbl.Parent = sg
	-- (face -Z vers le sud => on tourne l'enseigne pour qu'elle regarde la sortie)
	sign.CFrame = CFrame.new(sign.Position) * CFrame.Angles(0, math.pi, 0)

	-- Décoration cosmétique (salle de départ)
	if idx == 1 then
		local decorId = st.cosmetics.equipped.decor
		if decorId and decorId ~= "decor_none" then
			local deco = ModelFactory.build(decorId, { skin = skinOf(dc) })
			deco:PivotTo(CFrame.new(origin.X + W - 6, Config.FLOOR_Y + 0.1, origin.Z + 3))
			deco.Parent = m
		end
	end
	return m
end

function Renderer.refreshRoom(dc, idx)
	local roomsFolder = dc.folder.Rooms
	local old = roomsFolder:FindFirstChild("Room_" .. idx)
	if old then
		old:Destroy()
	end
	local m = buildRoom(dc, idx)
	m.Parent = roomsFolder
	-- Les équipements restent valides (une salle ne rétrécit jamais)
end

function Renderer.refreshAllRooms(dc)
	for i = 1, #dc.state.rooms do
		Renderer.refreshRoom(dc, i)
	end
end

local function placeModel(dc, b, model)
	local def = Catalog.get(b.t)
	local c = Layout.cellToWorld(dc.plotIndex, b.room, b.x, b.z, def.size[1], def.size[2], b.rot)
	ModelFactory.place(model, c + Vector3.new(0, 0.1, 0), b.rot)
end

local function applyCurrentStatus(dc, b, model)
	local def = Catalog.get(b.t)
	if def.cat == "rack" then
		local states = {}
		for _, srv in ipairs(b.servers) do
			states[srv.id] = dc.status[srv.id] or "offline"
		end
		ModelFactory.applyStates(model, dc.status[b.id] or "offline", states)
	else
		ModelFactory.applyStatus(model, dc.status[b.id] or "ok")
	end
end

function Renderer.addBuilding(dc, b)
	local model = ModelFactory.build(b.t, { building = b, skin = skinOf(dc) })
	model.Name = b.id
	model:SetAttribute("BuildingId", b.id)
	model:SetAttribute("Room", b.room)
	placeModel(dc, b, model)
	applyCurrentStatus(dc, b, model)
	model.Parent = dc.folder.Buildings
	dc.models[b.id] = model
	return model
end

function Renderer.removeBuilding(dc, id)
	local m = dc.models[id]
	if m then
		m:Destroy()
		dc.models[id] = nil
	end
end

function Renderer.refreshBuilding(dc, id)
	local b = dc.state.buildings[id]
	if not b then
		return
	end
	Renderer.removeBuilding(dc, id)
	Renderer.addBuilding(dc, b)
end

function Renderer.moveBuilding(dc, b)
	local m = dc.models[b.id]
	if m then
		m:SetAttribute("Room", b.room)
		placeModel(dc, b, m)
	end
end

-- Reconstruit tous les modèles (changement de skin, par exemple)
function Renderer.refreshAllBuildings(dc)
	for id in pairs(dc.state.buildings) do
		Renderer.refreshBuilding(dc, id)
	end
end

local function segment(parent, p1, p2, color, mat, thick)
	local len = (p2 - p1).Magnitude
	if len < 0.05 then
		return
	end
	local p = Instance.new("Part")
	p.Name = "Cable"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Material = mat
	p.Color = color
	p.Size = Vector3.new(thick, thick, len)
	p.CFrame = CFrame.lookAt((p1 + p2) / 2, p2)
	p.Parent = parent
end

local function centerOf(dc, b)
	local def = Catalog.get(b.t)
	return Layout.cellToWorld(dc.plotIndex, b.room, b.x, b.z, def.size[1], def.size[2], b.rot)
end

-- Câbles : tracé en L au sol dans une salle, goulotte aérienne entre salles
function Renderer.updateCables(dc)
	local folder = dc.folder.Cables
	folder:ClearAllChildren()
	for id, b in pairs(dc.state.buildings) do
		if b.link then
			local t = dc.state.buildings[b.link.to]
			local cable = Catalog.get(b.link.cable)
			if t and cable then
				local color = cable.medium == "fibre" and Color3.fromRGB(255, 140, 40) or Color3.fromRGB(70, 150, 255)
				local mat = cable.medium == "fibre" and Enum.Material.Neon or Enum.Material.SmoothPlastic
				local thick = cable.medium == "fibre" and 0.28 or 0.4
				local a, c = centerOf(dc, b), centerOf(dc, t)
				local y = Config.FLOOR_Y + 0.25
				if b.room == t.room then
					local p1 = Vector3.new(a.X, y, a.Z)
					local p2 = Vector3.new(c.X, y, a.Z)
					local p3 = Vector3.new(c.X, y, c.Z)
					segment(folder, p1, p2, color, mat, thick)
					segment(folder, p2, p3, color, mat, thick)
				else
					local top = Config.FLOOR_Y + Config.WALL_H + 2
					local p0 = Vector3.new(a.X, y, a.Z)
					local p1 = Vector3.new(a.X, top, a.Z)
					local p2 = Vector3.new(c.X, top, a.Z)
					local p3 = Vector3.new(c.X, top, c.Z)
					local p4 = Vector3.new(c.X, y, c.Z)
					segment(folder, p0, p1, color, mat, thick)
					segment(folder, p1, p2, color, mat, thick)
					segment(folder, p2, p3, color, mat, thick)
					segment(folder, p3, p4, color, mat, thick)
				end
			end
		end
	end
end

-- Applique les changements de statut (voyants, fumée de panne)
function Renderer.applyStatus(dc, changed)
	if next(changed) == nil then
		return
	end
	for id, b in pairs(dc.state.buildings) do
		local model = dc.models[id]
		if model then
			local touched = changed[id] ~= nil
			if b.servers and not touched then
				for _, srv in ipairs(b.servers) do
					if changed[srv.id] then
						touched = true
						break
					end
				end
			end
			if touched then
				applyCurrentStatus(dc, b, model)
				if b.servers then
					local failed = dc.status[id] == "failed"
					local smoke = model.PrimaryPart:FindFirstChild("FailSmoke")
					if failed and not smoke then
						smoke = Instance.new("Smoke")
						smoke.Name = "FailSmoke"
						smoke.Color = Color3.fromRGB(70, 70, 70)
						smoke.Opacity = 0.45
						smoke.RiseVelocity = 3
						smoke.Size = 2
						smoke.Parent = model.PrimaryPart
					elseif not failed and smoke then
						smoke:Destroy()
					end
				end
			end
		end
	end
end

-- Construction initiale de la parcelle d'un datacenter
function Renderer.initPlot(dc)
	local folder = Instance.new("Folder")
	folder.Name = "Plot_" .. dc.plotIndex
	folder:SetAttribute("OwnerUserId", dc.ownerId)
	folder:SetAttribute("OwnerName", dc.ownerName)
	folder:SetAttribute("PlotIndex", dc.plotIndex)
	for _, n in ipairs({ "Rooms", "Buildings", "Cables" }) do
		local f = Instance.new("Folder")
		f.Name = n
		f.Parent = folder
	end
	dc.folder = folder
	dc.models = {}

	local origin = Layout.plotOrigin(dc.plotIndex)
	local size = Layout.plotSize()
	mkPart(folder, "Ground", Vector3.new(size.X, 1, size.Z), CFrame.new(origin.X + size.X / 2, 0, origin.Z + size.Z / 2), Color3.fromRGB(44, 48, 56), Enum.Material.Asphalt)

	-- Point d'apparition devant la porte de la salle 1
	local room1 = dc.state.rooms[1]
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Transparency = 1
	spawn.Size = Vector3.new(6, 1, 6)
	local ro = Layout.roomOrigin(dc.plotIndex, 1)
	spawn.CFrame = CFrame.new(ro.X + room1.w * CELL / 2, 1.5, ro.Z + room1.d * CELL + 9) * CFrame.Angles(0, math.pi, 0)
	spawn.Parent = folder
	dc.spawn = spawn

	-- Panneau au nom du propriétaire
	local board = mkPart(folder, "NameBoard", Vector3.new(24, 5, 0.5), CFrame.new(origin.X + size.X / 2, 4, origin.Z + 3), Color3.fromRGB(14, 16, 20), Enum.Material.SmoothPlastic, { CanCollide = false })
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Back
	sg.Parent = board
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(80, 225, 230)
	lbl.Text = dc.ownerName .. " — DATA CENTER"
	lbl.Parent = sg
	local sg2 = sg:Clone()
	sg2.Face = Enum.NormalId.Front
	sg2.Parent = board

	Renderer.refreshAllRooms(dc)
	for _, b in pairs(dc.state.buildings) do
		Renderer.addBuilding(dc, b)
	end
	Renderer.updateCables(dc)
	folder.Parent = plotsRoot()
end

function Renderer.destroy(dc)
	if dc.folder then
		dc.folder:Destroy()
		dc.folder = nil
	end
	dc.models = {}
end

return Renderer
