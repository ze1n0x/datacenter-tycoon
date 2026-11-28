--[[
	Defaults : état initial d'un nouveau datacenter (kit de départ : un garage avec 2 serveurs).
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Cosmetics = require(Shared.Cosmetics)
local Services = require(Shared.Services)
local Hardware = require(Shared.Hardware)

local Defaults = {}

function Defaults.new()
	local state = {
		v = Config.DATA_VERSION,
		money = Config.START_MONEY,
		totalEarned = 0,
		tier = 1,
		rep = Config.REP_START,
		gridLevel = 1,
		rooms = { { w = Config.START_ROOM.w, d = Config.START_ROOM.d } },
		buildings = {},
		nextId = 1,
		research = { done = {}, active = nil },
		employees = {},
		contracts = { active = {}, completed = 0, failed = 0 },
		loans = {},
		services = {},
		settings = { autoRepair = true, autoContracts = false, autoBalance = false, autoReboot = true, publicVisits = true, minContractPay = 0 },
		stats = { playTime = 0, serversBuilt = 2, failures = 0, repairs = 0, peakCompute = 0, totalRevenue = 0, totalExpenses = 0, contractsDone = 0, uptimeSum = 0, uptimeN = 0 },
		cosmetics = Cosmetics.defaults(),
		coop = {},
		purchases = {},
		createdAt = os.time(),
		savedAt = 0,
	}
	for _, s in ipairs(Services.list) do
		state.services[s.id] = { enabled = true, weight = 50 }
	end

	-- Kit de départ : armoire, routeur, ventilation, une baie avec 2 serveurs câblés au routeur
	local function id()
		local n = state.nextId
		state.nextId += 1
		return "b" .. n
	end
	local cab, router, fan, rack = id(), id(), id(), id()
	state.buildings[cab] = { id = cab, t = "cab_s", room = 1, x = 0, z = 0, rot = 0 }
	state.buildings[router] = { id = router, t = "rt_1g", room = 1, x = 4, z = 0, rot = 0 }
	state.buildings[fan] = { id = fan, t = "cool_fan", room = 1, x = 4, z = 4, rot = 0 }

	local s1 = Hardware.newServer("s" .. state.nextId, "srv_micro")
	state.nextId += 1
	s1.cpu = { "cpu_ax4" }
	s1.ram = { "ram_d4_8" }
	s1.sto = { "hdd_1" }
	local s2 = Hardware.newServer("s" .. state.nextId, "srv_tower")
	state.nextId += 1
	s2.cpu = { "cpu_ax8" }
	s2.ram = { "ram_d4_16" }
	s2.sto = { "hdd_4" }
	state.buildings[rack] = {
		id = rack, t = "rack_open", room = 1, x = 2, z = 2, rot = 0,
		servers = { s1, s2 },
		link = { to = router, cable = "cable_cat5" },
	}
	return state
end

return Defaults
