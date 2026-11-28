--[[
	ModelFactory : fabrique procédurale de tous les modèles 3D (aucun asset externe).
	Partagé : le serveur construit les vrais modèles, le client construit les aperçus (fantômes).

	Convention : l'avant de l'objet est la face -Z locale. PrimaryPart = "Base" (au niveau du sol).
	Tags CollectionService utilisés par l'ambiance client :
	  DCFan    : pièce à faire tourner (attribut FanAxis = "Y"|"Z", FanSpeed en rad/s)
	  DCLed    : voyant clignotant (attribut LedBase = Color3)
	  DCScreen : écran de supervision (SurfaceGui + TextLabel "Text")
	  DCSound  : source sonore (attribut Kind)
]]

local CollectionService = game:GetService("CollectionService")

local Config = require(script.Parent.Config)
local Catalog = require(script.Parent.Catalog)
local Cosmetics = require(script.Parent.Cosmetics)
local Layout = require(script.Parent.Layout)

local ModelFactory = {}

local CELL = Config.CELL

ModelFactory.STATUS_COLORS = {
	ok = Color3.fromRGB(60, 235, 120),
	idle = Color3.fromRGB(60, 150, 255),
	warn = Color3.fromRGB(255, 190, 40),
	failed = Color3.fromRGB(255, 50, 50),
	offline = Color3.fromRGB(70, 70, 80),
}

local function part(parent, name, size, offset, color, material, extra)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Anchored = true
	p.CanCollide = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.CFrame = offset -- relatif : recalé par Model:PivotTo à la fin
	if extra then
		for k, v in pairs(extra) do
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function led(parent, name, size, offset, tag)
	local p = part(parent, name, size, offset, ModelFactory.STATUS_COLORS.ok, Enum.Material.Neon, { CanCollide = false })
	p:SetAttribute("LedBase", p.Color)
	if tag ~= false then
		CollectionService:AddTag(p, "DCLed")
	end
	return p
end

local function fan(parent, name, diameter, offset, axisAttr, speed, color)
	-- Ventilateur : deux pales croisées autour d'un moyeu, la pièce "Rotor" tourne côté client
	local hub = part(parent, name .. "Hub", Vector3.new(diameter * 0.22, diameter * 0.22, 0.25), offset, Color3.fromRGB(25, 25, 28), Enum.Material.Metal, { CanCollide = false })
	local rotor = part(parent, name, Vector3.new(diameter, 0.12, 0.12), offset, color or Color3.fromRGB(150, 156, 168), Enum.Material.Metal, { CanCollide = false })
	local rotor2 = part(parent, name .. "B", Vector3.new(0.12, diameter, 0.12), offset, color or Color3.fromRGB(150, 156, 168), Enum.Material.Metal, { CanCollide = false })
	for _, r in ipairs({ rotor, rotor2 }) do
		r:SetAttribute("FanSpeed", speed)
		CollectionService:AddTag(r, "DCFan")
	end
	return hub, rotor, rotor2
end

local function screen(parent, name, size, offset, text)
	local p = part(parent, name, size, offset, Color3.fromRGB(8, 14, 20), Enum.Material.SmoothPlastic, { CanCollide = false })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(400, 200)
	gui.Brightness = 2
	gui.LightInfluence = 0
	gui.Parent = p
	local lbl = Instance.new("TextLabel")
	lbl.Name = "Text"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.TextColor3 = Color3.fromRGB(80, 235, 190)
	lbl.Font = Enum.Font.Code
	lbl.TextScaled = false
	lbl.TextSize = 26
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextYAlignment = Enum.TextYAlignment.Top
	lbl.Text = text or ""
	lbl.Parent = gui
	CollectionService:AddTag(p, "DCScreen")
	return p
end

-- Taille de pièce dans le repère de la base (le centre local est le centre de l'empreinte au sol)
local function frameParts(m, w, d, h, c, skin, mat)
	-- Squelette de rack : 4 montants, plancher, plafond
	local t = 0.35
	local hx, hz = w / 2 - t / 2, d / 2 - t / 2
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			part(m, "Post", Vector3.new(t, h, t), CFrame.new(sx * hx, h / 2, sz * hz), skin.frame, Enum.Material.Metal)
		end
	end
	part(m, "Top", Vector3.new(w, 0.3, d), CFrame.new(0, h - 0.15, 0), skin.frame, Enum.Material.Metal)
	part(m, "Bottom", Vector3.new(w, 0.3, d), CFrame.new(0, 0.15, 0), skin.frame, Enum.Material.Metal)
	part(m, "BackPanel", Vector3.new(w - 0.3, h - 0.6, 0.2), CFrame.new(0, h / 2, d / 2 - 0.15), skin.panel, Enum.Material.Metal)
end

local function buildRack(m, def, opts, skin)
	local w, d, h = CELL - 0.3, CELL - 0.3, def.h
	frameParts(m, w, d, h, nil, skin)
	local inner = w - 0.8
	local uh = (h - 1.2) / def.u
	-- Étiquette
	local servers = (opts.building and opts.building.servers) or {}
	local used = 0
	for _, srv in ipairs(servers) do
		local sc = Catalog.get(srv.sv)
		local ph = sc.u * uh - 0.06
		local y = 0.6 + used * uh + ph / 2 + 0.03
		local panel = part(m, "Srv_" .. srv.id, Vector3.new(inner, ph, 0.5), CFrame.new(0, y, -d / 2 + 0.55), skin.panel, Enum.Material.Metal)
		panel:SetAttribute("ServerId", srv.id)
		-- Grille d'aération + voyant + ventilateur
		part(m, "Vent", Vector3.new(inner * 0.45, ph * 0.5, 0.05), CFrame.new(inner * 0.22, y, -d / 2 + 0.29), Color3.fromRGB(14, 14, 16), Enum.Material.Metal, { CanCollide = false })
		local l = led(m, "Led_" .. srv.id, Vector3.new(0.18, 0.18, 0.08), CFrame.new(-inner * 0.4, y + ph * 0.18, -d / 2 + 0.29))
		l:SetAttribute("ServerId", srv.id)
		local l2 = led(m, "Led2_" .. srv.id, Vector3.new(0.18, 0.18, 0.08), CFrame.new(-inner * 0.4, y - ph * 0.18, -d / 2 + 0.29))
		l2:SetAttribute("ServerId", srv.id)
		l2:SetAttribute("Activity", true)
		local fd = math.min(ph * 0.8, inner * 0.3)
		local hub, r1, r2 = fan(m, "Fan_" .. srv.id, fd, CFrame.new(-inner * 0.1, y, -d / 2 + 0.3), "Z", 14, Color3.fromRGB(170, 176, 188))
		r1:SetAttribute("ServerId", srv.id)
		r2:SetAttribute("ServerId", srv.id)
		used += sc.u
	end
	-- Voyant général du rack
	local l = led(m, "RackLed", Vector3.new(0.3, 0.3, 0.1), CFrame.new(w / 2 - 0.5, h - 0.5, -d / 2 + 0.2), false)
	l.Color = skin.accent
	l:SetAttribute("LedBase", skin.accent)
	l:SetAttribute("Accent", skin.accent)
	l:SetAttribute("Main", true)
end

local function buildCabinet(m, def, opts, skin, fw, fd)
	local w, d, h = fw * CELL - 0.4, fd * CELL - 0.4, def.h
	part(m, "Body", Vector3.new(w, h, d), CFrame.new(0, h / 2, 0), Color3.fromRGB(190, 160, 70), Enum.Material.Metal)
	part(m, "Door", Vector3.new(w - 0.6, h - 0.8, 0.15), CFrame.new(0, h / 2, -d / 2 - 0.05), Color3.fromRGB(205, 175, 85), Enum.Material.Metal, { CanCollide = false })
	part(m, "Warn", Vector3.new(1.6, 1.6, 0.05), CFrame.new(0, h * 0.7, -d / 2 - 0.15), Color3.fromRGB(255, 220, 30), Enum.Material.SmoothPlastic, { CanCollide = false })
	for i = 0, 2 do
		led(m, "Led" .. i, Vector3.new(0.22, 0.22, 0.08), CFrame.new(-w / 4 + i * 0.7, h * 0.35, -d / 2 - 0.15))
	end
	local hum = Instance.new("PointLight")
	hum.Color = Color3.fromRGB(255, 220, 120)
	hum.Range = 8
	hum.Brightness = 0.6
	hum.Parent = m:FindFirstChild("Body")
end

local function buildGenerator(m, def, opts, skin, fw, fd)
	local w, d, h = fw * CELL - 0.6, fd * CELL - 0.6, def.h
	part(m, "Body", Vector3.new(w, h * 0.8, d), CFrame.new(0, h * 0.4, 0), Color3.fromRGB(60, 90, 70), Enum.Material.Metal)
	part(m, "Exhaust", Vector3.new(0.8, h * 0.6, 0.8), CFrame.new(w / 2 - 1, h * 0.8 + h * 0.3, 0), Color3.fromRGB(40, 40, 44), Enum.Material.Metal)
	part(m, "Stripe", Vector3.new(w + 0.05, 0.4, d + 0.05), CFrame.new(0, h * 0.5, 0), Color3.fromRGB(255, 190, 40), Enum.Material.SmoothPlastic, { CanCollide = false })
	led(m, "Led", Vector3.new(0.3, 0.3, 0.1), CFrame.new(-w / 2 + 1, h * 0.7, -d / 2 - 0.05))
	fan(m, "Fan", math.min(w, h) * 0.5, CFrame.new(0, h * 0.4, -d / 2 - 0.05), "Z", 10, Color3.fromRGB(120, 130, 120))
	local snd = part(m, "Sound", Vector3.new(0.2, 0.2, 0.2), CFrame.new(0, h, 0), Color3.new(0, 0, 0), Enum.Material.SmoothPlastic, { CanCollide = false, Transparency = 1 })
	snd:SetAttribute("Kind", "generator")
	CollectionService:AddTag(snd, "DCSound")
end

local function buildCooling(m, def, opts, skin, fw, fd)
	local w, d, h = fw * CELL - 0.5, fd * CELL - 0.5, def.h
	part(m, "Body", Vector3.new(w, h, d), CFrame.new(0, h / 2, 0), Color3.fromRGB(205, 214, 224), Enum.Material.Metal)
	part(m, "Stripe", Vector3.new(w + 0.05, 0.5, d + 0.05), CFrame.new(0, h * 0.85, 0), Color3.fromRGB(60, 150, 255), Enum.Material.Neon, { CanCollide = false })
	local n = math.clamp(math.floor(w / 3), 1, 3)
	for i = 1, n do
		local x = (i - (n + 1) / 2) * (w / n)
		fan(m, "Fan" .. i, math.min(w / n, h * 0.7) * 0.9, CFrame.new(x, h * 0.45, -d / 2 - 0.05), "Z", 18)
	end
	led(m, "Led", Vector3.new(0.3, 0.3, 0.1), CFrame.new(w / 2 - 0.5, h - 0.5, -d / 2 - 0.05))
	local snd = part(m, "Sound", Vector3.new(0.2, 0.2, 0.2), CFrame.new(0, h, 0), Color3.new(0, 0, 0), Enum.Material.SmoothPlastic, { CanCollide = false, Transparency = 1 })
	snd:SetAttribute("Kind", "fan")
	CollectionService:AddTag(snd, "DCSound")
end

local function buildNetwork(m, def, opts, skin, fw, fd)
	local w, d, h = fw * CELL - 1.2, fd * CELL - 1.2, def.h
	local isRouter = def.cat == "router"
	part(m, "Body", Vector3.new(w, h, d), CFrame.new(0, h / 2, 0), isRouter and Color3.fromRGB(30, 60, 100) or Color3.fromRGB(40, 44, 54), Enum.Material.Metal)
	local ports = isRouter and 6 or 12
	for i = 1, ports do
		local x = -w / 2 + (i - 0.5) * (w / ports)
		led(m, "Port" .. i, Vector3.new(w / ports * 0.5, 0.18, 0.08), CFrame.new(x, h * 0.55, -d / 2 - 0.05)).Name = "Led" .. i
	end
	if isRouter then
		for s = -1, 1, 2 do
			part(m, "Antenna", Vector3.new(0.15, 3, 0.15), CFrame.new(s * w / 3, h + 1.5, d / 3), Color3.fromRGB(20, 20, 24), Enum.Material.Metal, { CanCollide = false })
		end
	end
end

local function buildMonitor(m, def, opts, skin, fw, fd)
	local w, h = fw * CELL - 0.5, def.h
	part(m, "Stand", Vector3.new(0.6, 1.8, 0.6), CFrame.new(0, 0.9, 0), Color3.fromRGB(40, 44, 54), Enum.Material.Metal)
	part(m, "Frame", Vector3.new(w, h - 1.4, 0.5), CFrame.new(0, 1.8 + (h - 1.4) / 2, 0), Color3.fromRGB(20, 22, 28), Enum.Material.Metal)
	local s = screen(m, "Screen", Vector3.new(w - 0.5, h - 1.9, 0.1), CFrame.new(0, 1.8 + (h - 1.4) / 2, -0.3), "NOC\nEn attente...")
	local l = led(m, "Led", Vector3.new(0.2, 0.2, 0.08), CFrame.new(w / 2 - 0.3, 1.95, -0.3))
end

local function buildDeco(m, itemId)
	-- Décorations cosmétiques (utilisées par Renderer pour la salle de départ)
	if itemId == "decor_plants" then
		for i, x in ipairs({ -2, 2 }) do
			part(m, "Pot", Vector3.new(1.4, 1.4, 1.4), CFrame.new(x, 0.7, 0), Color3.fromRGB(120, 78, 50), Enum.Material.Slate)
			part(m, "Leaves", Vector3.new(2.4, 2.6, 2.4), CFrame.new(x, 2.7, 0), Color3.fromRGB(60, 170, 80), Enum.Material.Grass, { Shape = Enum.PartType.Ball })
		end
	elseif itemId == "decor_neon" then
		local p = part(m, "Sign", Vector3.new(10, 2.4, 0.3), CFrame.new(0, 9, 0), Color3.fromRGB(10, 10, 14), Enum.Material.SmoothPlastic)
		part(m, "Line", Vector3.new(9, 0.25, 0.1), CFrame.new(0, 9, -0.2), Color3.fromRGB(80, 230, 255), Enum.Material.Neon, { CanCollide = false })
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front
		g.Parent = p
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Text = "DATA CENTER"
		t.TextScaled = true
		t.Font = Enum.Font.GothamBold
		t.TextColor3 = Color3.fromRGB(255, 120, 210)
		t.Parent = g
	elseif itemId == "decor_trophy" then
		part(m, "Case", Vector3.new(4, 5, 1.6), CFrame.new(0, 2.5, 0), Color3.fromRGB(180, 220, 255), Enum.Material.Glass, { Transparency = 0.6 })
		part(m, "Cup", Vector3.new(1.8, 1.2, 1.2), CFrame.new(0, 1.9, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 205, 70), Enum.Material.Metal, { Shape = Enum.PartType.Cylinder })
	end
end

-- Construit le modèle d'un article du catalogue.
-- opts : { building = données du bâtiment (racks), skin = id de skin, ghost = bool }
function ModelFactory.build(itemId, opts)
	opts = opts or {}
	local def = Catalog.get(itemId)
	local m = Instance.new("Model")
	m.Name = itemId

	local skin = Cosmetics.get(opts.skin or "skin_default") or Cosmetics.get("skin_default")
	local fw, fd = 1, 1
	if def then
		fw, fd = def.size[1], def.size[2]
	end

	local base = part(m, "Base", Vector3.new(fw * CELL - 0.2, 0.2, fd * CELL - 0.2), CFrame.new(), Color3.fromRGB(20, 20, 24), Enum.Material.SmoothPlastic, { Transparency = 1, CanCollide = false })
	m.PrimaryPart = base

	if def then
		if def.cat == "rack" then
			buildRack(m, def, opts, skin)
		elseif def.cat == "cabinet" then
			buildCabinet(m, def, opts, skin, fw, fd)
		elseif def.cat == "generator" then
			buildGenerator(m, def, opts, skin, fw, fd)
		elseif def.cat == "cooling" then
			buildCooling(m, def, opts, skin, fw, fd)
		elseif def.cat == "router" or def.cat == "switch" then
			buildNetwork(m, def, opts, skin, fw, fd)
		elseif def.cat == "monitor" then
			buildMonitor(m, def, opts, skin, fw, fd)
		end
	else
		buildDeco(m, itemId)
	end

	-- Les parties ont été créées avec un CFrame relatif au centre de la base : on les déplace à l'origine monde.
	-- (Le PivotTo final appliqué par l'appelant les replace.)
	m:SetAttribute("Item", itemId)
	if opts.ghost then
		ModelFactory.makeGhost(m)
	end
	return m
end

-- Rend un modèle translucide et non collidable (aperçu de placement)
function ModelFactory.makeGhost(model)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Transparency = math.max(d.Transparency, 0.55)
			d.Anchored = true
			CollectionService:RemoveTag(d, "DCFan")
			CollectionService:RemoveTag(d, "DCLed")
			CollectionService:RemoveTag(d, "DCScreen")
			CollectionService:RemoveTag(d, "DCSound")
		elseif d:IsA("SurfaceGui") or d:IsA("Light") then
			d:Destroy()
		end
	end
end

function ModelFactory.tintGhost(model, color)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "Base" then
			d.Color = color
			d.Material = Enum.Material.Neon
		end
	end
end

-- Place le modèle : center = Vector3 (au sol), rot = 0..3
function ModelFactory.place(model, center, rot)
	model:PivotTo(CFrame.new(center) * Layout.rotationCFrame(rot))
end

-- Met à jour les voyants selon l'état d'un rack : states[serverId] = "ok"|"idle"|"warn"|"failed"|"offline"
function ModelFactory.applyStates(model, rackStatus, states)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Material == Enum.Material.Neon then
			local sid = d:GetAttribute("ServerId")
			local status = rackStatus
			if sid and states then
				status = states[sid] or "offline"
			end
			if d:GetAttribute("Main") then
				status = rackStatus
			end
			local c = ModelFactory.STATUS_COLORS[status] or ModelFactory.STATUS_COLORS.offline
			if d:GetAttribute("Main") and status == "ok" then
				c = d:GetAttribute("Accent") or c
			end
			d.Color = c
			if d:GetAttribute("LedBase") ~= nil or d:GetAttribute("ServerId") ~= nil then
				d:SetAttribute("LedBase", c)
				d:SetAttribute("LedStatus", status)
			end
		end
	end
end

-- Applique un statut global à un équipement unique (armoire, refroidisseur, switch...)
function ModelFactory.applyStatus(model, status)
	model:SetAttribute("Status", status)
	local c = ModelFactory.STATUS_COLORS[status] or ModelFactory.STATUS_COLORS.offline
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and CollectionService:HasTag(d, "DCLed") then
			d.Color = c
			d:SetAttribute("LedBase", c)
			d:SetAttribute("LedStatus", status)
		end
	end
	local body = model:FindFirstChild("Body") or model.PrimaryPart
	local smoke = body and body:FindFirstChild("FailSmoke")
	if status == "failed" then
		if body and not smoke then
			smoke = Instance.new("Smoke")
			smoke.Name = "FailSmoke"
			smoke.Color = Color3.fromRGB(60, 60, 60)
			smoke.Opacity = 0.5
			smoke.RiseVelocity = 4
			smoke.Size = 3
			smoke.Parent = body
		end
	elseif smoke then
		smoke:Destroy()
	end
end

return ModelFactory
