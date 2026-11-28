--[[
	PlotService : attribution des parcelles personnelles (une par joueur), téléportation, visites.
]]

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config)

local PlotService = {}

local slots = {} -- index -> userId

function PlotService.claim(userId)
	for i = 1, Config.PLOT_MAX do
		if not slots[i] then
			slots[i] = userId
			return i
		end
	end
	return nil
end

function PlotService.release(index)
	if index then
		slots[index] = nil
	end
end

-- Téléporte le personnage d'un joueur devant la parcelle d'un datacenter
function PlotService.teleport(player, dc)
	local char = player.Character
	if char and dc.spawn then
		char:PivotTo(dc.spawn.CFrame + Vector3.new(0, 4, 0))
	end
end

return PlotService
