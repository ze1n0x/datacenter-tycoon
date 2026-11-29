--[[
	ModelFactory : fabrique procédurale des modèles 3D en style CARTOON / low-poly (aucun asset externe).
	Partagé : le serveur construit les vrais modèles, le client les aperçus (fantômes) et les vignettes de l'interface.

	Principes artistiques :
	  - formes rondes et trapues (boîtes à coins arrondis par cylindres), couleurs vives et lumineuses ;
	  - une COULEUR et une SILHOUETTE par catégorie (rack bleu, armoire jaune, générateur orange, froid turquoise...) ;
	  - les serveurs ont un visage : deux "yeux" voyants (statut) + un ventilateur-bouche, couleur par famille.

	Convention : l'avant de l'objet est la face -Z locale. PrimaryPart = "Base" (au niveau du sol).
	Tags CollectionService utilisés par l'ambiance client :
	  DCFan    : pale à faire tourner (attribut FanSpeed, éventuellement ServerId)
	  DCLed    : voyant clignotant (attribut LedBase = Color3)
	  DCScreen : écran de supervision (SurfaceGui + TextLabel "Text" + barres "Bar1..4")
	  DCSound  : source sonore (attribut Kind)
]]

local CollectionService = game:GetService("CollectionService")

local Config = require(script.Parent.Config)
local Catalog = require(script.Parent.Catalog)
local Cosmetics = require(script.Parent.Cosmetics)
local Layout = require(script.Parent.Layout)
local Palette = require(script.Parent.Palette)

local ModelFactory = {}

local CELL = Config.CELL
local PI = math.pi

ModelFactory.STATUS_COLORS = {
	ok = Palette.ledOk,
	idle = Palette.ledIdle,
	warn = Palette.ledWarn,
	failed = Palette.ledFail,
	offline = Palette.ledOff,
}

local PLASTIC = Enum.Material.SmoothPlastic

--------------------------------------------------------------------------------
-- Briques de base
--------------------------------------------------------------------------------
local function part(parent, name, size, offset, color, material, extra)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Anchored = true
	p.CanCollide = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Color = color
	p.Material = material or PLASTIC
	p.CFrame = offset -- relatif : recalé par Model:PivotTo à la fin
	if extra then
		for k, v in pairs(extra) do
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function ball(parent, name, diameter, offset, color, material, extra)
	local e = { Shape = Enum.PartType.Ball }
	if extra then
		for k, v in pairs(extra) do
			e[k] = v
		end
	end
	return part(parent, name, Vector3.new(diameter, diameter, diameter), offset, color, material, e)
end

-- Cylindre vertical (axe Y) : Roblox oriente l'axe des cylindres sur X, on pivote de 90° autour de Z
local function pillar(parent, name, diameter, height, offset, color, material, extra)
	local e = { Shape = Enum.PartType.Cylinder }
	if extra then
		for k, v in pairs(extra) do
			e[k] = v
		end
	end
	return part(parent, name, Vector3.new(height, diameter, diameter), offset * CFrame.Angles(0, 0, PI / 2), color, material, e)
end

-- Boîte à coins arrondis : deux boîtes croisées + 4 piliers d'angle (aspect "jouet"). Retourne la pièce principale.
local function rbox(parent, name, size, offset, color, material, radius, extra)
	local r = math.min(radius or 0.7, size.X / 2 - 0.05, size.Z / 2 - 0.05)
	local main = part(parent, name, Vector3.new(size.X - 2 * r, size.Y, size.Z), offset, color, material, extra)
	part(parent, name .. "_s", Vector3.new(size.X, size.Y, size.Z - 2 * r), offset, color, material, extra)
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			pillar(parent, name .. "_c", 2 * r, size.Y, offset * CFrame.new(sx * (size.X / 2 - r), 0, sz * (size.Z / 2 - r)), color, material, extra)
		end
	end
	return main
end

local function led(parent, name, diameter, offset, tag)
	local p = ball(parent, name, diameter, offset, ModelFactory.STATUS_COLORS.ok, Enum.Material.Neon, { CanCollide = false })
	p:SetAttribute("LedBase", p.Color)
	if tag ~= false then
		CollectionService:AddTag(p, "DCLed")
	end
	return p
end

-- Ventilateur à `blades` pales autour d'un moyeu coloré. Les pales tournent côté client.
-- Retourne la liste des pales (pour leur attribuer un ServerId).
local function fan(parent, name, diameter, offset, speed, color, hubColor, blades)
	blades = blades or 3
	ball(parent, name .. "Hub", diameter * 0.26, offset, hubColor or Palette.yellow, PLASTIC, { CanCollide = false })
	local list = {}
	for i = 0, blades - 1 do
		local rot = offset * CFrame.Angles(0, 0, i * PI / blades)
		local p = part(parent, name, Vector3.new(diameter, diameter * 0.2, 0.18), rot, color or Palette.cream, PLASTIC, { CanCollide = false })
		p:SetAttribute("FanSpeed", speed)
		CollectionService:AddTag(p, "DCFan")
		table.insert(list, p)
	end
	return list
end

-- Écran de supervision animé : texte + 4 barres de graphique dont la hauteur varie (client)
local function screen(parent, name, size, offset, text)
	local p = part(parent, name, size, offset, Color3.fromRGB(34, 40, 96), PLASTIC, { CanCollide = false })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(400, 200)
	gui.Brightness = 1.5
	gui.LightInfluence = 0
	gui.Parent = p
	local lbl = Instance.new("TextLabel")
	lbl.Name = "Text"
	lbl.Size = UDim2.new(0.62, 0, 1, 0)
	lbl.Position = UDim2.fromOffset(10, 0)
	lbl.BackgroundTransparency = 1
	lbl.TextColor3 = Palette.mint
	lbl.Font = Enum.Font.BuilderSansBold
	lbl.TextSize = 22
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextYAlignment = Enum.TextYAlignment.Top
	lbl.Text = text or ""
	lbl.Parent = gui
	local colors = { Palette.coral, Palette.yellow, Palette.mint, Palette.sky }
	for i = 1, 4 do
		local bar = Instance.new("Frame")
		bar.Name = "Bar" .. i
		bar.AnchorPoint = Vector2.new(0, 1)
		bar.Position = UDim2.new(0.66 + (i - 1) * 0.085, 0, 0.94, 0)
		bar.Size = UDim2.new(0.065, 0, 0.3 + 0.1 * i, 0)
		bar.BackgroundColor3 = colors[i]
		bar.BorderSizePixel = 0
		bar.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 5)
		corner.Parent = bar
	end
	CollectionService:AddTag(p, "DCScreen")
	return p
end

local function skinOf(opts)
	return Cosmetics.get(opts.skin or "skin_default") or Cosmetics.get("skin_default")
end

--------------------------------------------------------------------------------
-- RACK : armoire bleue joviale ; chaque serveur est une petite "tête" colorée avec deux yeux et un ventilateur
--------------------------------------------------------------------------------
local function buildRack(m, def, opts, skin)
	local w, d, h = CELL - 0.3, CELL - 0.3, def.h
	local shell = skin.frame
	local t = 0.7
	-- Coque : côtés, fond, toit arrondi, socle ; la cavité reste visible (couleur sombre chaude)
	part(m, "Body", Vector3.new(t, h, d), CFrame.new(-w / 2 + t / 2, h / 2, 0), shell)
	part(m, "SideR", Vector3.new(t, h, d), CFrame.new(w / 2 - t / 2, h / 2, 0), shell)
	part(m, "Back", Vector3.new(w - 2 * t, h, 0.5), CFrame.new(0, h / 2, d / 2 - 0.25), Color3.fromRGB(70, 62, 140))
	rbox(m, "Roof", Vector3.new(w + 0.5, 0.9, d + 0.5), CFrame.new(0, h + 0.2, 0), skin.accent, PLASTIC, 0.9)
	rbox(m, "Foot", Vector3.new(w + 0.3, 0.8, d + 0.3), CFrame.new(0, 0.4, 0), skin.panel, PLASTIC, 0.7)
	-- Pilule lumineuse de statut sur le toit
	local l = led(m, "RackLed", 1.1, CFrame.new(0, h + 1.2, 0))
	l.Color = skin.accent
	l:SetAttribute("LedBase", skin.accent)
	l:SetAttribute("Accent", skin.accent)
	l:SetAttribute("Main", true)

	local inner = w - 2 * t - 0.2
	local uh = (h - 1.8) / def.u
	local servers = (opts.building and opts.building.servers) or {}
	local used = 0
	for _, srv in ipairs(servers) do
		local sc = Catalog.get(srv.sv)
		local ph = sc.u * uh - 0.12
		local y = 1.0 + used * uh + ph / 2 + 0.06
		local famColor = Palette.family[sc.family] or skin.panel
		local face = rbox(m, "Srv_" .. srv.id, Vector3.new(inner, ph, 0.9), CFrame.new(0, y, -d / 2 + 0.75), famColor, PLASTIC, math.min(0.45, ph / 2.4))
		face:SetAttribute("ServerId", srv.id)
		-- Yeux : deux voyants ronds (statut) ; le second scintille (activité)
		local eye = math.clamp(ph * 0.42, 0.4, 0.95)
		local e1 = led(m, "Led_" .. srv.id, eye, CFrame.new(-inner * 0.3, y + ph * 0.08, -d / 2 + 0.05))
		e1:SetAttribute("ServerId", srv.id)
		local e2 = led(m, "Led2_" .. srv.id, eye, CFrame.new(-inner * 0.05, y + ph * 0.08, -d / 2 + 0.05))
		e2:SetAttribute("ServerId", srv.id)
		e2:SetAttribute("Activity", true)
		-- Bouche : ventilateur coloré qui tourne
		local fd = math.min(math.max(ph * 0.78, 0.5), inner * 0.3) -- (math.clamp planterait : min > max)
		local blades = fan(m, "Fan_" .. srv.id, fd, CFrame.new(inner * 0.25, y, -d / 2 + 0.2), 14, Palette.cream, Palette.coral, 3)
		for _, b in ipairs(blades) do
			b:SetAttribute("ServerId", srv.id)
		end
		-- GPU : petite carte rose bien visible sur la façade
		if srv.gpu and #srv.gpu > 0 then
			part(m, "Gpu_" .. srv.id, Vector3.new(inner * 0.14, ph * 0.55, 0.35), CFrame.new(inner * 0.43, y, -d / 2 + 0.2), Palette.coral, PLASTIC, { CanCollide = false })
		end
		used += sc.u
	end
end

--------------------------------------------------------------------------------
-- ARMOIRE ÉLECTRIQUE : bloc jaune avec éclair
--------------------------------------------------------------------------------
local function buildCabinet(m, def, opts, skin, fw, fd)
	local w, d, h = fw * CELL - 0.4, fd * CELL - 0.4, def.h
	rbox(m, "Body", Vector3.new(w, h, d), CFrame.new(0, h / 2, 0), Palette.category.cabinet, PLASTIC, 1.0)
	rbox(m, "Door", Vector3.new(w - 1.2, h - 1.6, 0.4), CFrame.new(0, h / 2, -d / 2 - 0.1), Palette.cream, PLASTIC, 0.6, { CanCollide = false })
	rbox(m, "Cap", Vector3.new(w + 0.4, 0.8, d + 0.4), CFrame.new(0, h + 0.2, 0), Palette.orange, PLASTIC, 1.0)
	local bolt = Palette.yellow
	part(m, "Bolt1", Vector3.new(0.7, h * 0.28, 0.2), CFrame.new(0.4, h * 0.62, -d / 2 - 0.4) * CFrame.Angles(0, 0, 0.45), bolt, Enum.Material.Neon, { CanCollide = false })
	part(m, "Bolt2", Vector3.new(0.7, h * 0.28, 0.2), CFrame.new(-0.3, h * 0.42, -d / 2 - 0.4) * CFrame.Angles(0, 0, 0.45), bolt, Enum.Material.Neon, { CanCollide = false })
	for i = 0, 2 do
		led(m, "Led" .. i, 0.55, CFrame.new(-w / 4 + i * 0.9, h * 0.18, -d / 2 - 0.4))
	end
	local lamp = Instance.new("PointLight")
	lamp.Color = Palette.yellow
	lamp.Range = 9
	lamp.Brightness = 0.7
	lamp.Parent = m:FindFirstChild("Body")
end

--------------------------------------------------------------------------------
-- GÉNÉRATEUR : petit camion-groupe orange avec cheminée qui fait des bouffées
--------------------------------------------------------------------------------
local function buildGenerator(m, def, opts, skin, fw, fd)
	local w, d, h = fw * CELL - 0.8, fd * CELL - 0.8, def.h
	rbox(m, "Body", Vector3.new(w, h * 0.7, d), CFrame.new(0, h * 0.2 + h * 0.35, 0), Palette.category.generator, PLASTIC, 1.4)
	rbox(m, "Stripe", Vector3.new(w + 0.1, 0.9, d + 0.1), CFrame.new(0, h * 0.55, 0), Palette.yellow, PLASTIC, 1.4, { CanCollide = false })
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			-- Roue : cylindre dont l'axe (X) est l'essieu
			part(m, "Wheel", Vector3.new(1.2, 2.4, 2.4), CFrame.new(sx * (w / 2 - 0.2), 1.2, sz * (d / 2 - 1.6)), Palette.ink, PLASTIC, { Shape = Enum.PartType.Cylinder, CanCollide = false })
		end
	end
	local chim = pillar(m, "Chimney", 1.4, h * 0.6, CFrame.new(w / 2 - 1.3, h * 0.7 + h * 0.3, -d / 4), Palette.coral, PLASTIC)
	pillar(m, "ChimneyTop", 1.9, 0.5, CFrame.new(w / 2 - 1.3, h * 1.0 + 0.25, -d / 4), Palette.yellow, PLASTIC)
	local puff = Instance.new("ParticleEmitter")
	puff.Name = "Puff"
	puff.Rate = 5
	puff.Lifetime = NumberRange.new(1.3, 2)
	puff.Speed = NumberRange.new(3, 4)
	puff.SpreadAngle = Vector2.new(12, 12)
	puff.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 3.4) })
	puff.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	puff.Color = ColorSequence.new(Palette.cream)
	puff.EmissionDirection = Enum.NormalId.Top
	puff.Enabled = false
	puff:SetAttribute("StatusFx", "ok")
	puff.Parent = chim
	led(m, "Led", 0.7, CFrame.new(-w / 2 + 1.2, h * 0.62, -d / 2 - 0.05))
	fan(m, "Fan", math.min(w, h) * 0.5, CFrame.new(0, h * 0.4, -d / 2 - 0.1), 10, Palette.cream, Palette.orange, 4)
	local snd = part(m, "Sound", Vector3.new(0.2, 0.2, 0.2), CFrame.new(0, h, 0), Color3.new(0, 0, 0), PLASTIC, { CanCollide = false, Transparency = 1 })
	snd:SetAttribute("Kind", "generator")
	CollectionService:AddTag(snd, "DCSound")
end

--------------------------------------------------------------------------------
-- REFROIDISSEMENT : bloc turquoise avec grand hublot-ventilateur et brume glacée
--------------------------------------------------------------------------------
local function buildCooling(m, def, opts, skin, fw, fd)
	local w, d, h = fw * CELL - 0.6, fd * CELL - 0.6, def.h
	rbox(m, "Body", Vector3.new(w, h, d), CFrame.new(0, h / 2, 0), Palette.category.cooling, PLASTIC, 1.2)
	rbox(m, "Cap", Vector3.new(w + 0.3, 0.7, d + 0.3), CFrame.new(0, h + 0.1, 0), Palette.cream, PLASTIC, 1.2)
	local n = math.clamp(math.floor(w / 3), 1, 3)
	for i = 1, n do
		local x = (i - (n + 1) / 2) * (w / n)
		local dia = math.min(w / n, h * 0.8) * 0.9
		pillar(m, "Porthole" .. i, dia + 0.5, 0.4, CFrame.new(x, h * 0.48, -d / 2 - 0.05) * CFrame.Angles(PI / 2, 0, 0), Palette.cream, PLASTIC, { CanCollide = false })
		fan(m, "Fan" .. i, dia * 0.95, CFrame.new(x, h * 0.48, -d / 2 - 0.35), 18, Palette.sky, Palette.electric, 4)
	end
	ball(m, "Snow", 0.9, CFrame.new(w / 2 - 0.8, h - 0.8, -d / 2 - 0.2), Palette.cream, Enum.Material.Neon, { CanCollide = false })
	led(m, "Led", 0.6, CFrame.new(-w / 2 + 0.8, h - 0.8, -d / 2 - 0.2))
	local mist = Instance.new("ParticleEmitter")
	mist.Name = "Mist"
	mist.Rate = 6
	mist.Lifetime = NumberRange.new(1.2, 1.8)
	mist.Speed = NumberRange.new(2, 3)
	mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 2.2) })
	mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
	mist.Color = ColorSequence.new(Color3.fromRGB(200, 245, 255))
	mist.EmissionDirection = Enum.NormalId.Front
	mist.Enabled = false
	mist:SetAttribute("StatusFx", "ok")
	mist.Parent = m:FindFirstChild("Body")
	local snd = part(m, "Sound", Vector3.new(0.2, 0.2, 0.2), CFrame.new(0, h, 0), Color3.new(0, 0, 0), PLASTIC, { CanCollide = false, Transparency = 1 })
	snd:SetAttribute("Kind", "fan")
	CollectionService:AddTag(snd, "DCSound")
end

--------------------------------------------------------------------------------
-- RÉSEAU : routeur violet à antennes à pompons, switch bleu électrique à ports arc-en-ciel
--------------------------------------------------------------------------------
local RAINBOW = { Palette.coral, Palette.orange, Palette.yellow, Palette.mint, Palette.sky, Palette.violet }

local function buildNetwork(m, def, opts, skin, fw, fd)
	local w, d, h = fw * CELL - 1.0, fd * CELL - 1.0, def.h
	local isRouter = def.cat == "router"
	rbox(m, "Body", Vector3.new(w, h, d), CFrame.new(0, h / 2, 0), isRouter and Palette.category.router or Palette.category.switch, PLASTIC, 0.9)
	rbox(m, "Cap", Vector3.new(w - 0.4, 0.5, d - 0.4), CFrame.new(0, h + 0.1, 0), Palette.cream, PLASTIC, 0.6, { CanCollide = false })
	local ports = isRouter and 5 or 8
	for i = 1, ports do
		local x = -w / 2 + (i - 0.5) * (w / ports)
		ball(m, "Port" .. i, math.min(0.7, w / ports * 0.6), CFrame.new(x, h * 0.55, -d / 2 - 0.05), RAINBOW[(i - 1) % #RAINBOW + 1], Enum.Material.Neon, { CanCollide = false })
	end
	led(m, "Led", 0.6, CFrame.new(w / 2 - 0.5, h - 0.2, -d / 2 - 0.05))
	if isRouter then
		for s = -1, 1, 2 do
			pillar(m, "Antenna", 0.25, 3.2, CFrame.new(s * w / 3, h + 1.7, d / 4), Palette.ink, PLASTIC, { CanCollide = false })
			ball(m, "Pom", 0.9, CFrame.new(s * w / 3, h + 3.4, d / 4), Palette.yellow, Enum.Material.Neon, { CanCollide = false })
		end
	end
end

--------------------------------------------------------------------------------
-- ÉCRAN DE SUPERVISION : écran rose joufflu avec graphique animé
--------------------------------------------------------------------------------
local function buildMonitor(m, def, opts, skin, fw, fd)
	local w, h = fw * CELL - 0.5, def.h
	pillar(m, "Stand", 0.9, 2.0, CFrame.new(0, 1.0, 0), Palette.violet, PLASTIC)
	rbox(m, "Foot", Vector3.new(3.2, 0.5, 2.2), CFrame.new(0, 0.25, 0), Palette.violet, PLASTIC, 0.8)
	rbox(m, "Body", Vector3.new(w, h - 1.6, 0.9), CFrame.new(0, 2.0 + (h - 1.6) / 2, 0), Palette.category.monitor, PLASTIC, 0.5)
	screen(m, "Screen", Vector3.new(w - 1.0, h - 2.6, 0.12), CFrame.new(0, 2.0 + (h - 1.6) / 2, -0.5), "NOC\nEn attente...")
	led(m, "Led", 0.5, CFrame.new(w / 2 - 0.6, 2.35, -0.5))
end

--------------------------------------------------------------------------------
-- Décorations cosmétiques
--------------------------------------------------------------------------------
local function buildDeco(m, itemId)
	if itemId == "decor_plants" then
		for _, x in ipairs({ -2, 2 }) do
			pillar(m, "Pot", 1.8, 1.6, CFrame.new(x, 0.8, 0), Palette.orange, PLASTIC)
			ball(m, "Leaves", 2.8, CFrame.new(x, 2.9, 0), Palette.mint, PLASTIC)
			ball(m, "Leaves2", 1.8, CFrame.new(x + 0.6, 4.2, 0.2), Palette.leaves[2], PLASTIC)
		end
	elseif itemId == "decor_neon" then
		local p = rbox(m, "Sign", Vector3.new(10, 3, 0.5), CFrame.new(0, 8, 0), Palette.violet, PLASTIC, 1.0)
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front
		g.Parent = p
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Text = "DATA CENTER"
		t.TextScaled = true
		t.Font = Enum.Font.FredokaOne
		t.TextColor3 = Palette.yellow
		t.Parent = g
	elseif itemId == "decor_trophy" then
		rbox(m, "Case", Vector3.new(4.4, 5, 1.8), CFrame.new(0, 2.5, 0), Palette.sky, Enum.Material.Glass, 0.7, { Transparency = 0.5 })
		pillar(m, "Cup", 1.4, 1.8, CFrame.new(0, 1.9, 0), Palette.yellow, Enum.Material.Neon)
		ball(m, "CupTop", 1.9, CFrame.new(0, 3.2, 0), Palette.yellow, Enum.Material.Neon)
	end
end

--------------------------------------------------------------------------------
-- API publique
--------------------------------------------------------------------------------
-- Construit le modèle d'un article du catalogue.
-- opts : { building = données du bâtiment (racks), skin = id de skin, ghost = bool }
function ModelFactory.build(itemId, opts)
	opts = opts or {}
	local def = Catalog.get(itemId)
	local m = Instance.new("Model")
	m.Name = itemId

	local skin = skinOf(opts)
	local fw, fd = 1, 1
	if def then
		fw, fd = def.size[1], def.size[2]
	end

	local base = part(m, "Base", Vector3.new(fw * CELL - 0.2, 0.2, fd * CELL - 0.2), CFrame.new(), Color3.fromRGB(255, 255, 255), PLASTIC, { Transparency = 1, CanCollide = false })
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

	m:SetAttribute("Item", itemId)
	if opts.ghost then
		ModelFactory.makeGhost(m)
	end
	return m
end

-- Retire tags, lumières, particules : pour les vignettes (ViewportFrame) de l'interface
function ModelFactory.strip(model)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			CollectionService:RemoveTag(d, "DCFan")
			CollectionService:RemoveTag(d, "DCLed")
			CollectionService:RemoveTag(d, "DCScreen")
			CollectionService:RemoveTag(d, "DCSound")
		elseif d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("Smoke") then
			d:Destroy()
		end
	end
end

-- Rend un modèle translucide et non collidable (aperçu de placement)
function ModelFactory.makeGhost(model)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Transparency = math.max(d.Transparency, 0.5)
			d.Anchored = true
			CollectionService:RemoveTag(d, "DCFan")
			CollectionService:RemoveTag(d, "DCLed")
			CollectionService:RemoveTag(d, "DCScreen")
			CollectionService:RemoveTag(d, "DCSound")
		elseif d:IsA("SurfaceGui") or d:IsA("Light") or d:IsA("ParticleEmitter") then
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
		if d:IsA("BasePart") and CollectionService:HasTag(d, "DCLed") then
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
			d:SetAttribute("LedBase", c)
			d:SetAttribute("LedStatus", status)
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
		elseif d:IsA("ParticleEmitter") and d:GetAttribute("StatusFx") then
			d.Enabled = (status == d:GetAttribute("StatusFx"))
		end
	end
	local body = model:FindFirstChild("Body") or model.PrimaryPart
	local smoke = body and body:FindFirstChild("FailSmoke")
	if status == "failed" then
		if body and not smoke then
			smoke = Instance.new("Smoke")
			smoke.Name = "FailSmoke"
			smoke.Color = Color3.fromRGB(90, 80, 110)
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
