--[[
	RoomBuilder : construit une salle cartoon (sol damier pastel, murs colorés avec fenêtres, auvent rayé,
	lampions chauds). L'apparence change à chaque niveau d'entreprise (voir Tiers.style).
	Le sol s'appelle toujours "Floor" et porte la grille "GridGui" (utilisée par la construction côté client).
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Layout = require(Shared.Layout)
local Tiers = require(Shared.Tiers)
local Palette = require(Shared.Palette)
local ModelFactory = require(Shared.ModelFactory)

local RoomBuilder = {}

local CELL = Config.CELL
local PLASTIC = Enum.Material.SmoothPlastic

local function mk(parent, name, size, cf, color, material, extra)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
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

local function frameBox(parent, props)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for k, v in pairs(props) do
		f[k] = v
	end
	f.Parent = parent
	return f
end

function RoomBuilder.build(dc, idx)
	local st = dc.state
	local room = st.rooms[idx]
	local style = Tiers.get(st.tier).style
	local origin = Layout.roomOrigin(dc.plotIndex, idx)
	local W, D = room.w * CELL, room.d * CELL
	local H = style.wallH
	local t = 1
	local m = Instance.new("Model")
	m.Name = "Room_" .. idx

	-- Sol damier : pièce "Floor" + SurfaceGui à cases alternées
	local floor = mk(m, "Floor", Vector3.new(W, 1, D), CFrame.new(origin.X + W / 2, Config.FLOOR_Y - 0.5, origin.Z + D / 2), style.floor, style.material)
	local checker = Instance.new("SurfaceGui")
	checker.Name = "Checker"
	checker.Face = Enum.NormalId.Top
	checker.Adornee = floor
	checker.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	checker.CanvasSize = Vector2.new(room.w * 20, room.d * 20)
	checker.LightInfluence = 1
	checker.Parent = floor
	for x = 0, room.w - 1 do
		for z = 0, room.d - 1 do
			if (x + z) % 2 == 0 then
				frameBox(checker, { BackgroundColor3 = style.floor2, Size = UDim2.fromOffset(20, 20), Position = UDim2.fromOffset(x * 20, z * 20) })
			end
		end
	end

	-- Grille de construction (affichée par le client en mode construction)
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
		frameBox(gui, { BackgroundColor3 = style.trim, BackgroundTransparency = 0.35, Size = UDim2.new(0, 3, 1, 0), Position = UDim2.new(0, i * 40 - 1, 0, 0) })
	end
	for j = 0, room.d do
		frameBox(gui, { BackgroundColor3 = style.trim, BackgroundTransparency = 0.35, Size = UDim2.new(1, 0, 0, 3), Position = UDim2.new(0, 0, 0, j * 40 - 1) })
	end

	-- Murs (nord, ouest, est) : couleur vive, plinthe colorée, bandeau de toit, fenêtres rondes-carrées
	local wallMat = style.wallMat
	local wallExtra = wallMat == Enum.Material.Glass and { Transparency = 0.45 } or nil
	local y = Config.FLOOR_Y + H / 2
	local function wall(name, size, cf)
		mk(m, name, size, cf, style.wall, wallMat, wallExtra)
		-- Plinthe colorée
		mk(m, name .. "Base", Vector3.new(size.X + (size.X > size.Z and 0.2 or 0.6), 2.4, size.Z + (size.Z > size.X and 0.2 or 0.6)), CFrame.new(cf.Position.X, Config.FLOOR_Y + 1.2, cf.Position.Z), style.trim, PLASTIC)
		-- Bandeau de toit
		mk(m, name .. "Cap", Vector3.new(size.X + (size.X > size.Z and 1 or 1.6), 1.6, size.Z + (size.Z > size.X and 1 or 1.6)), CFrame.new(cf.Position.X, Config.FLOOR_Y + H + 0.8, cf.Position.Z), style.roof, PLASTIC)
	end
	wall("WallN", Vector3.new(W + t * 2, H, t), CFrame.new(origin.X + W / 2, y, origin.Z - t / 2))
	wall("WallW", Vector3.new(t, H, D), CFrame.new(origin.X - t / 2, y, origin.Z + D / 2))
	wall("WallE", Vector3.new(t, H, D), CFrame.new(origin.X + W + t / 2, y, origin.Z + D / 2))

	-- Fenêtres (cadre blanc + vitre bleu ciel)
	local function windowAt(pos, alongX)
		local sz = alongX and Vector3.new(6.4, 5.4, 1.5) or Vector3.new(1.5, 5.4, 6.4)
		mk(m, "WindowFrame", sz, CFrame.new(pos), Palette.cream, PLASTIC, { CanCollide = false })
		local gz = alongX and Vector3.new(5, 4, 1.7) or Vector3.new(1.7, 4, 5)
		mk(m, "WindowGlass", gz, CFrame.new(pos), Color3.fromRGB(160, 225, 255), Enum.Material.Glass, { CanCollide = false, Transparency = 0.25 })
	end
	local wy = Config.FLOOR_Y + H * 0.62
	for i = 1, math.max(1, math.floor(W / 20)) do
		windowAt(Vector3.new(origin.X + (i - 0.5) * (W / math.max(1, math.floor(W / 20))), wy, origin.Z - t / 2), true)
	end
	for i = 1, math.max(1, math.floor(D / 20)) do
		local z = origin.Z + (i - 0.5) * (D / math.max(1, math.floor(D / 20)))
		windowAt(Vector3.new(origin.X - t / 2, wy, z), false)
		windowAt(Vector3.new(origin.X + W + t / 2, wy, z), false)
	end

	-- Mur sud bas avec porte (on voit l'intérieur depuis l'extérieur)
	local lowH = 4
	local doorW = 10
	local segW = (W - doorW) / 2
	local ly = Config.FLOOR_Y + lowH / 2
	for _, side in ipairs({ -1, 1 }) do
		local cx = origin.X + W / 2 + side * (doorW / 2 + segW / 2)
		mk(m, "WallS", Vector3.new(segW, lowH, t), CFrame.new(cx, ly, origin.Z + D + t / 2), style.wall, PLASTIC)
		mk(m, "WallSCap", Vector3.new(segW + 0.4, 1.2, t + 0.8), CFrame.new(cx, Config.FLOOR_Y + lowH + 0.6, origin.Z + D + t / 2), style.roof, PLASTIC)
	end

	-- Auvent rayé à l'entrée + poteaux + enseigne
	local awningY = Config.FLOOR_Y + 8.5
	local stripes = 6
	for i = 1, stripes do
		local sw = (doorW + 4) / stripes
		mk(m, "Awning", Vector3.new(sw, 0.8, 6), CFrame.new(origin.X + W / 2 - (doorW + 4) / 2 + (i - 0.5) * sw, awningY, origin.Z + D + 3) * CFrame.Angles(math.rad(-12), 0, 0), (i % 2 == 0) and Palette.cream or style.trim, PLASTIC, { CanCollide = false })
	end
	for _, side in ipairs({ -1, 1 }) do
		mk(m, "AwningPole", Vector3.new(0.8, 8, 0.8), CFrame.new(origin.X + W / 2 + side * (doorW / 2 + 1.6), Config.FLOOR_Y + 4, origin.Z + D + 5.5), Palette.cream, PLASTIC, { CanCollide = false })
	end
	local sign = mk(m, "Sign", Vector3.new(12, 3.2, 0.6), CFrame.new(origin.X + W / 2, Config.FLOOR_Y + 12, origin.Z + D + 0.6) * CFrame.Angles(0, math.pi, 0), style.trim, PLASTIC, { CanCollide = false })
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.Parent = sign
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextScaled = true
	lbl.TextColor3 = Palette.cream
	lbl.Text = string.format("SALLE %d", idx)
	lbl.Parent = sg

	-- Lampions chauds
	local nx, nz = math.max(1, math.floor(W / 28 + 0.5)), math.max(1, math.floor(D / 28 + 0.5))
	for i = 1, nx do
		for j = 1, nz do
			local lamp = mk(m, "Lamp", Vector3.new(2.2, 2.2, 2.2), CFrame.new(origin.X + (i - 0.5) * (W / nx), Config.FLOOR_Y + H - 1.6, origin.Z + (j - 0.5) * (D / nz)), Color3.fromRGB(255, 244, 205), Enum.Material.Neon, { Shape = Enum.PartType.Ball, CanCollide = false })
			local light = Instance.new("PointLight")
			light.Range = math.min(48, 24 + st.tier * 4)
			light.Brightness = 0.7
			light.Color = Color3.fromRGB(255, 238, 205)
			light.Shadows = false
			light.Parent = lamp
		end
	end

	-- Plantes en pot aux coins du fond
	for _, sx in ipairs({ 1.6, W - 1.6 }) do
		mk(m, "Pot", Vector3.new(2.6, 2.6, 2.6), CFrame.new(origin.X + sx, Config.FLOOR_Y + 1.1, origin.Z + 1.8) * CFrame.Angles(0, 0, math.pi / 2), Palette.orange, PLASTIC, { Shape = Enum.PartType.Cylinder, CanCollide = false })
		mk(m, "Leaves", Vector3.new(3.6, 3.6, 3.6), CFrame.new(origin.X + sx, Config.FLOOR_Y + 3.4, origin.Z + 1.8), Palette.mint, PLASTIC, { Shape = Enum.PartType.Ball, CanCollide = false })
	end

	-- Décoration cosmétique (salle de départ)
	if idx == 1 then
		local decorId = st.cosmetics.equipped.decor
		if decorId and decorId ~= "decor_none" then
			local deco = ModelFactory.build(decorId, { skin = st.cosmetics.equipped.skin })
			deco:PivotTo(CFrame.new(origin.X + W - 6, Config.FLOOR_Y + 0.1, origin.Z + 3) * CFrame.Angles(0, math.pi, 0)) -- face (-Z) tournée vers l'entrée
			deco.Parent = m
		end
	end
	return m
end

return RoomBuilder
