--[[
	BuildController : construction côté client (aperçu, grille, entrée souris/clavier).
	Le client ne fait que PROPOSER : placement/déplacement/suppression/câblage sont validés par le serveur.
	Modes (Store.build.kind) :
	  place   : aperçu transparent (vert = valide, rouge = invalide), clic pour poser, R pour pivoter
	  move    : clic sur un équipement pour le saisir, clic pour le reposer
	  link    : clic sur la source (rack/switch) puis sur la cible (switch/routeur) avec le câble choisi
	  delete  : clic sur un équipement pour le vendre
	  inspect : clic sur un rack pour ouvrir son détail
	X / clic droit : annuler le mode.
]]

local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalog = require(Shared.Catalog)
local Layout = require(Shared.Layout)
local ModelFactory = require(Shared.ModelFactory)
local Store = require(Shared.ClientCore.Store)
local Net = require(Shared.ClientCore.Net)

local BuildController = {}

local GOOD = Color3.fromRGB(60, 235, 120)
local BAD = Color3.fromRGB(255, 70, 70)

local ghost, ghostItem
local ghostFolder
local rot = 0
local pickedId -- équipement en cours de déplacement
local linkFrom
local hoverHighlight
local hoverModel
local busy = false

local function plotFolder()
	local ctx = Store.ctx
	if not ctx then
		return nil
	end
	local plots = Workspace:FindFirstChild("Plots")
	return plots and plots:FindFirstChild("Plot_" .. ctx.plotIndex)
end

local function roomDims()
	local dims = {}
	for i, r in ipairs(Store.state.rooms) do
		dims[i] = r
	end
	return dims
end

-- Point du sol visé par la souris (sur le sol des salles de la parcelle consultée)
local function mouseGround()
	local folder = plotFolder()
	if not folder or not Store.state then
		return nil
	end
	local cam = Workspace.CurrentCamera
	local pos = UserInputService:GetMouseLocation()
	local ray = cam:ViewportPointToRay(pos.X, pos.Y)
	-- Seuls les sols comptent (les murs, luminaires et enseignes ne doivent pas masquer le sol)
	local floors = {}
	for _, room in ipairs(folder.Rooms:GetChildren()) do
		local f = room:FindFirstChild("Floor")
		if f then
			table.insert(floors, f)
		end
	end
	if #floors == 0 then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = floors
	local res = Workspace:Raycast(ray.Origin, ray.Direction * 600, params)
	if res then
		return res.Position
	end
	return nil
end

-- Équipement visé (modèle dans Buildings)
local function mouseBuilding()
	local folder = plotFolder()
	if not folder then
		return nil
	end
	local cam = Workspace.CurrentCamera
	local pos = UserInputService:GetMouseLocation()
	local ray = cam:ViewportPointToRay(pos.X, pos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { folder.Buildings }
	local res = Workspace:Raycast(ray.Origin, ray.Direction * 600, params)
	if res then
		local m = res.Instance:FindFirstAncestorOfClass("Model")
		while m and not m:GetAttribute("BuildingId") do
			m = m:FindFirstAncestorOfClass("Model")
		end
		return m
	end
	return nil
end

local function canFitClient(room, x, z, fw, fd, ignore)
	local st = Store.state
	local r = st.rooms[room]
	if not r then
		return false
	end
	if x < 0 or z < 0 or x + fw > r.w or z + fd > r.d then
		return false
	end
	for id, b in pairs(st.buildings) do
		if id ~= ignore and b.room == room then
			local def = Catalog.get(b.t)
			local bw, bd = Layout.footprint(def.size[1], def.size[2], b.rot)
			if Layout.overlap(x, z, fw, fd, b.x, b.z, bw, bd) then
				return false
			end
		end
	end
	return true
end

local function clearGhost()
	if ghost then
		ghost:Destroy()
		ghost = nil
		ghostItem = nil
	end
end

local function setHover(model, color)
	if hoverModel == model then
		if hoverHighlight and color then
			hoverHighlight.FillColor = color
		end
		return
	end
	if hoverHighlight then
		hoverHighlight:Destroy()
		hoverHighlight = nil
	end
	hoverModel = model
	if model then
		hoverHighlight = Instance.new("Highlight")
		hoverHighlight.FillColor = color or Color3.fromRGB(80, 200, 255)
		hoverHighlight.FillTransparency = 0.6
		hoverHighlight.OutlineColor = hoverHighlight.FillColor
		hoverHighlight.Parent = model
	end
end

local function setGrid(on)
	local folder = plotFolder()
	if not folder then
		return
	end
	for _, room in ipairs(folder.Rooms:GetChildren()) do
		local floor = room:FindFirstChild("Floor")
		local gui = floor and floor:FindFirstChild("GridGui")
		if gui then
			gui.Enabled = on
		end
	end
end

local function itemOfBuilding(id)
	local b = Store.state and Store.state.buildings[id]
	return b, b and Catalog.get(b.t)
end

local function exitMode()
	pickedId = nil
	linkFrom = nil
	clearGhost()
	setHover(nil)
	Store.setBuild(nil)
end

local function update()
	local build = Store.build
	if not build or not Store.state then
		return
	end
	local kind = build.kind
	if pickedId and not Store.state.buildings[pickedId] then
		pickedId = nil
		clearGhost()
	end
	if kind == "place" or (kind == "move" and pickedId) then
		local itemId = kind == "place" and build.item or select(2, itemOfBuilding(pickedId)).id
		if ghostItem ~= itemId then
			clearGhost()
			ghost = ModelFactory.build(itemId, { ghost = true })
			ghostItem = itemId
			ghostFolder = ghostFolder or Instance.new("Folder")
			ghostFolder.Name = "DCTGhost"
			ghostFolder.Parent = Workspace
			ghost.Parent = ghostFolder
		end
		local def = Catalog.get(itemId)
		local pos = mouseGround()
		if not pos then
			ghost.Parent = nil
			return
		end
		ghost.Parent = ghostFolder
		local roomIdx = Layout.roomAt(Store.ctx.plotIndex, roomDims(), pos)
		if not roomIdx then
			ghost.Parent = nil
			return
		end
		local x, z = Layout.snapOrigin(Store.ctx.plotIndex, roomIdx, pos, def.size[1], def.size[2], rot)
		local fw, fd = Layout.footprint(def.size[1], def.size[2], rot)
		local ok = canFitClient(roomIdx, x, z, fw, fd, pickedId)
		if kind == "place" and Store.state.money < def.price then
			ok = false
		end
		local c = Layout.cellToWorld(Store.ctx.plotIndex, roomIdx, x, z, def.size[1], def.size[2], rot)
		ModelFactory.place(ghost, c + Vector3.new(0, 0.1, 0), rot)
		if ghost:GetAttribute("Tinted") ~= ok then
			ModelFactory.tintGhost(ghost, ok and GOOD or BAD)
			ghost:SetAttribute("Tinted", ok)
		end
		ghost:SetAttribute("Valid", ok)
		ghost:SetAttribute("Room", roomIdx)
		ghost:SetAttribute("CellX", x)
		ghost:SetAttribute("CellZ", z)
	elseif kind == "delete" then
		local m = mouseBuilding()
		setHover(m, Color3.fromRGB(255, 70, 70))
	elseif kind == "move" or kind == "inspect" then
		setHover(mouseBuilding(), Color3.fromRGB(80, 200, 255))
	elseif kind == "link" then
		local m = mouseBuilding()
		setHover(m, linkFrom and Color3.fromRGB(255, 190, 40) or Color3.fromRGB(80, 200, 255))
	end
end

local function doClick()
	local build = Store.build
	local kind = build.kind
	if kind == "place" and ghost and ghost.Parent and ghost:GetAttribute("Valid") then
		Net.act("build.place", {
			type = build.item, room = ghost:GetAttribute("Room"),
			x = ghost:GetAttribute("CellX"), z = ghost:GetAttribute("CellZ"), rot = rot,
		})
	elseif kind == "move" then
		if not pickedId then
			local m = mouseBuilding()
			if m then
				pickedId = m:GetAttribute("BuildingId")
				local b = Store.state.buildings[pickedId]
				rot = b.rot
			end
		elseif ghost and ghost.Parent and ghost:GetAttribute("Valid") then
			local ok = Net.act("build.move", {
				id = pickedId, room = ghost:GetAttribute("Room"),
				x = ghost:GetAttribute("CellX"), z = ghost:GetAttribute("CellZ"), rot = rot,
			})
			if ok then
				pickedId = nil
				clearGhost()
			end
		end
	elseif kind == "delete" then
		local m = mouseBuilding()
		if m then
			local ok, refund = Net.act("build.remove", { id = m:GetAttribute("BuildingId") })
			if ok then
				setHover(nil)
				Store.toast(string.format("Équipement vendu (+$%d)", math.floor(refund or 0)), "ok")
			end
		end
	elseif kind == "link" then
		local m = mouseBuilding()
		if m then
			local id = m:GetAttribute("BuildingId")
			if not linkFrom then
				local b = Store.state.buildings[id]
				local cat = Catalog.get(b.t).cat
				if cat == "rack" or cat == "switch" then
					linkFrom = id
					Store.toast("Source choisie. Cliquez sur le switch ou le routeur à relier.", "info")
				else
					Store.toast("Choisissez d'abord un rack ou un switch.", "warn")
				end
			else
				local ok, cost = Net.act("build.link", { from = linkFrom, to = id, cable = build.cable })
				if ok then
					Store.toast(string.format("Câble posé (-$%d)", math.floor(cost or 0)), "ok")
				end
				linkFrom = nil
			end
		end
	elseif kind == "inspect" then
		local m = mouseBuilding()
		if m then
			local b = Store.state.buildings[m:GetAttribute("BuildingId")]
			if b and b.servers then
				Store.select(b.id)
			end
		end
	end
end

local function onClick()
	if not Store.build or busy or not Store.state then
		return
	end
	busy = true
	local ok, err = pcall(doClick)
	busy = false
	if not ok then
		warn("[BuildController] " .. tostring(err))
	end
end

function BuildController.start()
	RunService.RenderStepped:Connect(update)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not Store.build then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			task.spawn(onClick)
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			exitMode()
		elseif input.KeyCode == Enum.KeyCode.R then
			rot = (rot + 1) % 4
		elseif input.KeyCode == Enum.KeyCode.X then
			exitMode()
		end
	end)

	Store.changed:connect(function(kind)
		if kind == "build" then
			local b = Store.build
			setGrid(b ~= nil)
			if not b then
				clearGhost()
				setHover(nil)
				pickedId, linkFrom = nil, nil
			else
				pickedId, linkFrom = nil, nil
				if b.kind == "place" then
					rot = 0
				end
				clearGhost()
			end
		elseif kind == "state" then
			-- Les salles ont pu être reconstruites : réapplique la grille si besoin
			if Store.build then
				task.defer(setGrid, true)
			end
		end
	end)
end

BuildController.exit = exitMode

return BuildController
