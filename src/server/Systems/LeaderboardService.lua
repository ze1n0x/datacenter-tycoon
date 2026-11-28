--[[
	LeaderboardService : classements mondiaux (OrderedDataStore) + repli local sur le serveur.
	Trois classements : valeur nette, puissance de calcul, revenus cumulés.
	Les valeurs viennent UNIQUEMENT de la simulation serveur (jamais du client).
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Registry = require(script.Parent.Parent.Core.Registry)

local LeaderboardService = {}

local stores = {}
local nameCache = {}
local cache = {} -- board -> liste { {rank, userId, name, value} }

for _, board in ipairs(Config.LB_BOARDS) do
	local ok, ds = pcall(function()
		return DataStoreService:GetOrderedDataStore(Config.LEADERBOARD_PREFIX .. board)
	end)
	stores[board] = ok and ds or nil
end

local function nameOf(userId)
	if nameCache[userId] then
		return nameCache[userId]
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	nameCache[userId] = ok and name or ("Joueur " .. userId)
	return nameCache[userId]
end

local function valueOf(dc, board)
	local sp = dc.simPublic
	if not sp then
		return 0
	end
	if board == "netWorth" then
		return math.max(0, math.floor(sp.netWorth))
	elseif board == "compute" then
		return math.floor(sp.computeScore)
	end
	return math.floor(dc.state.totalEarned)
end

-- Boards locaux (serveur courant) : repli si le DataStore est indisponible
local function localBoard(board)
	local list = {}
	for _, dc in pairs(Registry.byOwner) do
		table.insert(list, { userId = dc.ownerId, name = dc.ownerName, value = valueOf(dc, board) })
	end
	table.sort(list, function(a, b)
		return a.value > b.value
	end)
	for i, e in ipairs(list) do
		e.rank = i
	end
	return list
end

function LeaderboardService.push()
	for _, dc in pairs(Registry.byOwner) do
		if dc.loadOk then
			for board, store in pairs(stores) do
				local v = valueOf(dc, board)
				pcall(function()
					store:SetAsync(tostring(dc.ownerId), v)
				end)
			end
		end
	end
end

function LeaderboardService.fetch()
	for board, store in pairs(stores) do
		local list
		local ok = pcall(function()
			local pages = store:GetSortedAsync(false, 25)
			local page = pages:GetCurrentPage()
			list = {}
			for i, e in ipairs(page) do
				local uid = tonumber(e.key)
				if uid then
					table.insert(list, { rank = i, userId = uid, name = nameOf(uid), value = e.value })
				end
			end
		end)
		cache[board] = (ok and list and #list > 0) and list or localBoard(board)
	end
	if next(stores) == nil then
		for _, board in ipairs(Config.LB_BOARDS) do
			cache[board] = localBoard(board)
		end
	end
	LeaderboardService.broadcast()
end

function LeaderboardService.broadcast()
	local remote = Remotes.get("Leaderboard")
	for _, p in ipairs(Players:GetPlayers()) do
		remote:FireClient(p, cache)
	end
end

function LeaderboardService.get()
	if next(cache) == nil then
		for _, board in ipairs(Config.LB_BOARDS) do
			cache[board] = localBoard(board)
		end
	end
	return cache
end

function LeaderboardService.start()
	task.spawn(function()
		task.wait(15)
		while true do
			LeaderboardService.push()
			LeaderboardService.fetch()
			task.wait(Config.LB_PUSH_INTERVAL)
		end
	end)
end

return LeaderboardService
