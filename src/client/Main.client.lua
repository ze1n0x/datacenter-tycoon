--[[
	Main (client) : démarre le réseau, le contrôleur de construction, la caméra et l'ambiance.
	L'interface (StarterGui/DataCenterUI) s'initialise séparément et lit le même Store.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Net = require(Shared.ClientCore.Net)

local BuildController = require(script.Parent.BuildController)
local CameraController = require(script.Parent.CameraController)
local Ambience = require(script.Parent.Ambience)
local Effects = require(script.Parent.Effects)

Net.start()
BuildController.start()
CameraController.start()
Ambience.start()
Effects.start()
