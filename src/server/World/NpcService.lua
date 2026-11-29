--[[
	NpcService : employés visibles (animation de vie dans le datacenter).
	Chaque employé (plafonné) est un personnage qui marche dans la salle ; les techniciens et
	techniciens de maintenance se rendent près des équipements en panne.
	Utilise les animations standard de Roblox (IDs publics par défaut). En cas d'échec de création,
	l'employé reste simplement invisible : le gameplay n'en dépend pas.
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Catalog = require(Shared.Catalog)
local Layout = require(Shared.Layout)
local Palette = require(Shared.Palette)

local NpcService = {}

local MAX_NPC = 8
local ROLE_COLORS = {
	technician = Color3.fromRGB(255, 150, 50),
	maintenance = Color3.fromRGB(255, 220, 60),
	netengineer = Color3.fromRGB(70, 150, 255),
	sysadmin = Color3.fromRGB(80, 220, 140),
	manager = Color3.fromRGB(190, 120, 255),
}

local WALK_ANIM = "rbxassetid://507777826"
local IDLE_ANIM = "rbxassetid://507766666"

local SKINS = { Color3.fromRGB(255, 214, 180), Color3.fromRGB(240, 190, 150), Color3.fromRGB(198, 146, 108), Color3.fromRGB(141, 98, 72) }
local ROLE_LABEL = {
	technician = "🔧 Technicien",
	maintenance = "🧹 Maintenance",
	netengineer = "🌐 Ingénieur réseau",
	sysadmin = "💻 Admin système",
	manager = "📋 Gestionnaire",
}
local WAVE_ANIM = "rbxassetid://507770239"

-- Soude une pièce décorative à une partie du corps (accessoire cartoon)
local function attach(body, size, offset, color, shape, material)
	local p = Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	if shape then
		p.Shape = shape
	end
	p.CFrame = body.CFrame * offset
	p.Parent = body.Parent
	local w = Instance.new("WeldConstraint")
	w.Part0 = body
	w.Part1 = p
	w.Parent = p
	return p
end

-- Tenue reconnaissable par métier : casque, casquette, lunettes, antenne, cravate
local function dress(model, role)
	local head = model:FindFirstChild("Head")
	local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
	if not head then
		return
	end
	local Ball, Cyl = Enum.PartType.Ball, Enum.PartType.Cylinder
	if role == "technician" then
		attach(head, Vector3.new(2.3, 1.5, 2.3), CFrame.new(0, 0.55, 0), Palette.yellow, Ball)
		attach(head, Vector3.new(0.3, 2.6, 2.6), CFrame.new(0, 0.2, 0) * CFrame.Angles(0, 0, math.pi / 2), Palette.yellow, Cyl)
	elseif role == "maintenance" then
		attach(head, Vector3.new(2.1, 1.1, 2.1), CFrame.new(0, 0.6, 0), Palette.mint, Ball)
		attach(head, Vector3.new(1.6, 0.25, 1.1), CFrame.new(0, 0.35, -1.05), Palette.mint)
	elseif role == "netengineer" then
		attach(head, Vector3.new(0.3, 1.6, 0.3), CFrame.new(0.9, 1.2, 0), Palette.ink, Cyl)
		attach(head, Vector3.new(0.7, 0.7, 0.7), CFrame.new(0.9, 2.1, 0), Palette.coral, Ball, Enum.Material.Neon)
		for _, x in ipairs({ -0.4, 0.4 }) do
			attach(head, Vector3.new(0.16, 0.8, 0.8), CFrame.new(x, 0.05, -0.62) * CFrame.Angles(0, math.pi / 2, 0), Palette.ink, Cyl)
		end
	elseif role == "sysadmin" then
		for _, x in ipairs({ -0.4, 0.4 }) do
			attach(head, Vector3.new(0.16, 0.85, 0.85), CFrame.new(x, 0.05, -0.62) * CFrame.Angles(0, math.pi / 2, 0), Palette.violet, Cyl)
		end
		attach(head, Vector3.new(0.9, 0.12, 0.12), CFrame.new(0, 0.05, -0.62), Palette.violet)
	elseif role == "manager" and torso then
		attach(torso, Vector3.new(0.5, 1.4, 0.2), CFrame.new(0, 0.1, -0.55), Palette.yellow)
		attach(torso, Vector3.new(0.7, 0.45, 0.2), CFrame.new(0, 0.85, -0.55), Palette.yellow)
	end
end

-- Étiquette flottante illustrée au-dessus de la tête
local function nameTag(model, emp)
	local head = model:FindFirstChild("Head")
	if not head then
		return
	end
	local b = Instance.new("BillboardGui")
	b.Size = UDim2.fromOffset(190, 46)
	b.StudsOffset = Vector3.new(0, 3.2, 0)
	b.MaxDistance = 70
	b.AlwaysOnTop = false
	b.Parent = head
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundColor3 = Palette.cream
	t.BackgroundTransparency = 0.05
	t.TextColor3 = Palette.ink
	t.Font = Enum.Font.FredokaOne
	t.TextSize = 18
	t.Text = (ROLE_LABEL[emp.role] or "") .. "\n" .. emp.name
	t.Parent = b
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 12)
	c.Parent = t
	local st = Instance.new("UIStroke")
	st.Color = ROLE_COLORS[emp.role] or Palette.sky
	st.Thickness = 3
	st.Parent = t
end

local function createNpc(dc, emp)
	local desc = Instance.new("HumanoidDescription")
	local c = ROLE_COLORS[emp.role] or Color3.fromRGB(200, 200, 200)
	desc.TorsoColor = c
	desc.LeftArmColor = c
	desc.RightArmColor = c
	desc.HeadColor = SKINS[(#emp.id + #emp.name) % #SKINS + 1]
	desc.LeftLegColor = Palette.ink
	desc.RightLegColor = Palette.ink
	-- Proportions rigolotes : grosse tête, corps compact
	pcall(function()
		desc.HeadScale = 1.3
		desc.HeightScale = 0.92
		desc.WidthScale = 1.05
	end)
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		return nil
	end
	if not dc.folder then
		-- Le datacenter a été détruit pendant la création (le joueur est parti)
		model:Destroy()
		return nil
	end
	model.Name = "Employee_" .. emp.id
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayName = emp.name
		hum.WalkSpeed = 9
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	local ro = Layout.roomOrigin(dc.plotIndex, 1)
	local room = dc.state.rooms[1]
	model:PivotTo(CFrame.new(ro.X + room.w * Config.CELL / 2, 4, ro.Z + room.d * Config.CELL - 3))
	model.Parent = dc.folder
	local root = model:FindFirstChild("HumanoidRootPart")
	if root then
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
	end
	dress(model, emp.role)
	nameTag(model, emp)
	-- Animations
	local animator = hum and (hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum))
	local anims = {}
	if animator then
		for name, id in pairs({ walk = WALK_ANIM, idle = IDLE_ANIM, wave = WAVE_ANIM }) do
			local a = Instance.new("Animation")
			a.AnimationId = id
			local okA, track = pcall(function()
				return animator:LoadAnimation(a)
			end)
			if okA then
				track.Looped = name ~= "wave"
				anims[name] = track
			end
		end
		if anims.idle then
			anims.idle:Play()
		end
	end
	return { model = model, hum = hum, anims = anims, emp = emp, nextMove = 0 }
end

-- Synchronise les personnages avec la liste d'employés
function NpcService.sync(dc)
	dc.npcs = dc.npcs or {}
	local wanted = {}
	local n = 0
	for _, e in ipairs(dc.state.employees) do
		if n < MAX_NPC then
			wanted[e.id] = e
			n += 1
		end
	end
	for id, npc in pairs(dc.npcs) do
		if not wanted[id] then
			npc.model:Destroy()
			dc.npcs[id] = nil
		end
	end
	for id, e in pairs(wanted) do
		if not dc.npcs[id] then
			local npc = createNpc(dc, e)
			if npc then
				dc.npcs[id] = npc
			end
		end
	end
end

local function randomPoint(dc)
	local st = dc.state
	local roomIdx = math.random(1, #st.rooms)
	local room = st.rooms[roomIdx]
	local ro = Layout.roomOrigin(dc.plotIndex, roomIdx)
	return Vector3.new(ro.X + (0.5 + math.random() * (room.w - 1)) * Config.CELL, Config.FLOOR_Y + 3, ro.Z + (room.d - 1.5) * Config.CELL)
end

-- Position devant un équipement (pour intervenir)
local function frontOf(dc, b)
	local def = Catalog.get(b.t)
	local c = Layout.cellToWorld(dc.plotIndex, b.room, b.x, b.z, def.size[1], def.size[2], b.rot)
	return c + Vector3.new(0, 3, Config.CELL * 1.2)
end

-- Appelé périodiquement (~1 fois par seconde) pour chaque datacenter
function NpcService.step(dc)
	if not dc.npcs then
		return
	end
	local failed = {}
	for id, b in pairs(dc.state.buildings) do
		if b.failed then
			table.insert(failed, b)
		elseif b.servers then
			for _, srv in ipairs(b.servers) do
				if srv.failed then
					table.insert(failed, b)
					break
				end
			end
		end
	end
	local now = os.clock()
	for _, npc in pairs(dc.npcs) do
		-- Arrivé à destination : retour à l'animation d'attente
		if npc.hum and npc.model.Parent and npc.anims.walk and npc.anims.walk.IsPlaying and npc.hum.MoveDirection.Magnitude < 0.05 then
			npc.anims.walk:Stop()
			if npc.anims.idle and not npc.anims.idle.IsPlaying then
				npc.anims.idle:Play()
			end
			if npc.anims.wave and math.random() < 0.3 then
				npc.anims.wave:Play()
			end
		end
		if npc.hum and npc.model.Parent and now >= npc.nextMove then
			local role = npc.emp.role
			local target
			if (role == "technician" or role == "maintenance") and #failed > 0 then
				target = frontOf(dc, failed[math.random(1, #failed)])
			else
				target = randomPoint(dc)
			end
			npc.hum:MoveTo(target)
			npc.nextMove = now + 4 + math.random() * 6
			if npc.anims.walk and not npc.anims.walk.IsPlaying then
				npc.anims.walk:Play()
				if npc.anims.idle then
					npc.anims.idle:Stop()
				end
			end
		end
	end
end

function NpcService.clear(dc)
	for _, npc in pairs(dc.npcs or {}) do
		if npc.model then
			npc.model:Destroy()
		end
	end
	dc.npcs = {}
end

return NpcService
