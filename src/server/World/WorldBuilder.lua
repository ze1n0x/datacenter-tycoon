--[[
	WorldBuilder : monde global CARTOON. Terrain d'herbe lumineux, ciel bleu, lumière chaude et douce.
	Les routes, arbres et panneaux sont dans Scenery ; les parcelles dans Renderer.
]]

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Palette = require(Shared.Palette)
local Scenery = require(script.Parent.Scenery)

local WorldBuilder = {}

local function ensure(class, parent)
	local o = parent:FindFirstChildOfClass(class)
	if not o then
		o = Instance.new(class)
		o.Parent = parent
	end
	return o
end

function WorldBuilder.build()
	-- Nettoie le contenu par défaut d'un template Baseplate
	for _, n in ipairs({ "Baseplate", "SpawnLocation" }) do
		local o = Workspace:FindFirstChild(n)
		if o then
			o:Destroy()
		end
	end

	local rows = math.ceil(Config.PLOT_MAX / Config.PLOT_COLUMNS)
	local sx = Config.PLOT_COLUMNS * Config.PLOT_SPACING + 600
	local sz = rows * Config.PLOT_SPACING + 600
	local ground = Instance.new("Part")
	ground.Name = "WorldGround"
	ground.Anchored = true
	ground.Size = Vector3.new(sx, 2, sz)
	ground.Position = Vector3.new(sx / 2 - 300, -1.5, sz / 2 - 300)
	ground.Color = Palette.grass
	ground.Material = Enum.Material.SmoothPlastic
	ground.TopSurface = Enum.SurfaceType.Smooth
	ground.Parent = Workspace

	Scenery.buildWorld()

	-- Lumière chaude et douce, ciel de jour
	Lighting.ClockTime = 14.5
	Lighting.GeographicLatitude = 30
	Lighting.Brightness = 2.6
	Lighting.Ambient = Color3.fromRGB(150, 160, 190)
	Lighting.OutdoorAmbient = Color3.fromRGB(170, 180, 205)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 235, 200)
	Lighting.EnvironmentDiffuseScale = 0.5
	Lighting.EnvironmentSpecularScale = 0.2
	Lighting.GlobalShadows = true
	Lighting.FogEnd = 100000

	local atm = ensure("Atmosphere", Lighting)
	atm.Density = 0.18
	atm.Offset = 0.2
	atm.Color = Color3.fromRGB(185, 220, 255)
	atm.Decay = Color3.fromRGB(255, 225, 200)
	atm.Glare = 0.1
	atm.Haze = 0.6

	local bloom = ensure("BloomEffect", Lighting)
	bloom.Intensity = 0.25
	bloom.Size = 20
	bloom.Threshold = 1.2

	local cc = ensure("ColorCorrectionEffect", Lighting)
	cc.Saturation = 0.28
	cc.Contrast = 0.08
	cc.Brightness = 0.02
	cc.TintColor = Color3.fromRGB(255, 250, 244)

	local rays = ensure("SunRaysEffect", Lighting)
	rays.Intensity = 0.06
	rays.Spread = 0.6
end

return WorldBuilder
