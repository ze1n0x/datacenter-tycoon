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

local NpcService = {}

local MAX_NPC = 8
local ROLE_COLORS = {
	technician = Color3.fromRGB(255, 160, 40),
	maintenance = Color3.fromRGB(255, 220, 60),
	netengineer = Color3.fromRGB(70, 150, 255),
	sysadmin = Color3.fromRGB(80, 220, 140),
	manager = Color3.fromRGB(190, 120, 255),
}

local WALK_ANIM = "rbxassetid://507777826"
local IDLE_ANIM = "rbxassetid://507766666"

local function createNpc(dc, emp)
	local desc = Instance.new("HumanoidDescription")
	local c = ROLE_COLORS[emp.role] or Color3.fromRGB(200, 200, 200)
	desc.TorsoColor = c
	desc.LeftArmColor = c
	desc.RightArmColor = c
	desc.HeadColor = Color3.fromRGB(235, 200, 170)
	desc.LeftLegColor = Color3.fromRGB(40, 44, 60)
	desc.RightLegColor = Color3.fromRGB(40, 44, 60)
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
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Subject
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
	-- Animations
	local animator = hum and (hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum))
	local anims = {}
	if animator then
		for name, id in pairs({ walk = WALK_ANIM, idle = IDLE_ANIM }) do
			local a = Instance.new("Animation")
			a.AnimationId = id
			local okA, track = pcall(function()
				return animator:LoadAnimation(a)
			end)
			if okA then
				track.Looped = true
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
