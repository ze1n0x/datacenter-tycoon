--[[
	WorldBuilder : monde global (sol, éclairage, ambiance). Les parcelles sont créées par Renderer.
]]

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Layout = require(Shared.Layout)

local WorldBuilder = {}

function WorldBuilder.build()
	-- Nettoie le contenu par défaut d'un template Baseplate
	for _, n in ipairs({ "Baseplate", "SpawnLocation" }) do
		local o = Workspace:FindFirstChild(n)
		if o then
			o:Destroy()
		end
	end

	local rows = math.ceil(Config.PLOT_MAX / Config.PLOT_COLUMNS)
	local sx = Config.PLOT_COLUMNS * Config.PLOT_SPACING + 400
	local sz = rows * Config.PLOT_SPACING + 400
	local ground = Instance.new("Part")
	ground.Name = "WorldGround"
	ground.Anchored = true
	ground.Size = Vector3.new(sx, 2, sz)
	ground.Position = Vector3.new(sx / 2 - 100, -1.5, sz / 2 - 100)
	ground.Color = Color3.fromRGB(26, 30, 36)
	ground.Material = Enum.Material.Asphalt
	ground.TopSurface = Enum.SurfaceType.Smooth
	ground.Parent = Workspace

	-- Ambiance : soirée technologique
	Lighting.ClockTime = 19
	Lighting.Brightness = 2
	Lighting.Ambient = Color3.fromRGB(70, 78, 96)
	Lighting.OutdoorAmbient = Color3.fromRGB(80, 90, 110)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.6
	Lighting.FogEnd = 4000
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local a = Instance.new("Atmosphere")
		a.Density = 0.25
		a.Color = Color3.fromRGB(140, 160, 200)
		a.Decay = Color3.fromRGB(60, 70, 100)
		a.Haze = 1.2
		a.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("BloomEffect") then
		local b = Instance.new("BloomEffect")
		b.Intensity = 0.35
		b.Size = 24
		b.Threshold = 1.1
		b.Parent = Lighting
	end
end

return WorldBuilder
