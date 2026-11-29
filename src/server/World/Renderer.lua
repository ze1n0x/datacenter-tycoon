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
local RoomBuilder = require(script.Parent.RoomBuilder)
local Scenery = require(script.Parent.Scenery)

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

function Renderer.refreshRoom(dc, idx)
	local roomsFolder = dc.folder.Rooms
	local old = roomsFolder:FindFirstChild("Room_" .. idx)
	if old then
		old:Destroy()
	end
	local m = RoomBuilder.build(dc, idx)
	m.Parent = roomsFolder
	-- Les équipements restent valides (une salle ne rétrécit jamais)
end

function Renderer.refreshAllRooms(dc)
	for i = 1, #dc.state.rooms do
		Renderer.refreshRoom(dc, i)
	end
	-- Les bâtiments décoratifs évoluent avec le niveau
	Scenery.buildExterior(dc)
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
					local top = Config.FLOOR_Y + 18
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
	Scenery.buildPlot(dc)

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
