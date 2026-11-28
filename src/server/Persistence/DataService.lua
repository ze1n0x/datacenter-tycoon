--[[
	DataService : sauvegarde robuste avec DataStoreService.
	  - Verrou de session (JobId) pour éviter qu'un joueur soit chargé dans deux serveurs à la fois.
	  - Tentatives avec attente exponentielle (SAVE_RETRIES).
	  - Validation complète à la lecture (Validator) : on ne fait confiance à aucune donnée.
	  - Sauvegarde automatique, à la sortie du joueur et à la fermeture du serveur (BindToClose).
	  - En Studio sans accès API : bascule en mémoire (aucune persistance) au lieu de planter.
	Enregistrement : { data = <état>, lock = { job = JobId, t = os.time() } }
]]

local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Util = require(Shared.Util)
local Validator = require(script.Parent.Validator)
local Defaults = require(script.Parent.Defaults)

local DataService = {}

local store
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Config.DATASTORE_NAME)
	end)
	store = ok and result or nil
end

local memoryFallback = {} -- utilisé si le DataStore est indisponible
local loaded = {} -- userId -> true (cette session détient le verrou)
local failedLoad = {} -- userId -> true : ne JAMAIS écraser une sauvegarde après un échec de lecture
local inMemoryOnly = {}
local inflight = 0 -- nombre d'écritures DataStore en cours (BindToClose doit les attendre)

local function key(userId)
	return "P_" .. tostring(userId)
end

-- Studio sans accès aux API : inutile de réessayer, on bascule en mémoire
local function isStudioApiError(err)
	return RunService:IsStudio() and string.find(string.lower(tostring(err)), "studio access", 1, true) ~= nil
end

local function retry(fn)
	local lastErr
	for attempt = 1, Config.SAVE_RETRIES do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		lastErr = result
		if isStudioApiError(lastErr) then
			return false, lastErr
		end
		warn(string.format("[DataService] tentative %d/%d échouée : %s", attempt, Config.SAVE_RETRIES, tostring(lastErr)))
		task.wait(math.min(2 ^ attempt, 16))
	end
	return false, lastErr
end

-- Tente de prendre le verrou de session. Retourne (ok, locked, existingData, isNew)
local function tryLock(userId)
	local locked, existing, isNew = false, nil, false
	local ok, err = retry(function()
		return store:UpdateAsync(key(userId), function(old)
			if old and old.lock and old.lock.job ~= game.JobId and os.time() - (old.lock.t or 0) < Config.LOCK_TIMEOUT then
				locked = true
				return nil -- annule : un autre serveur détient la session
			end
			locked = false
			old = old or {}
			isNew = old.data == nil
			existing = old.data
			old.lock = { job = game.JobId, t = os.time() }
			return old
		end)
	end)
	return ok, locked, existing, isNew, err
end

-- Charge (et verrouille) les données d'un joueur. Retourne (état, estNouveau, ok)
function DataService.load(userId)
	if not store then
		inMemoryOnly[userId] = true
		local st = memoryFallback[userId] and Validator.sanitize(memoryFallback[userId]) or Defaults.new()
		loaded[userId] = true
		return st, memoryFallback[userId] == nil, true
	end

	local ok, locked, existing, isNew, err = tryLock(userId)
	-- Session encore verrouillée par un autre serveur : on attend la libération (sortie du joueur)
	local waits = 0
	while ok and locked and waits < 6 do
		waits += 1
		task.wait(5)
		ok, locked, existing, isNew, err = tryLock(userId)
	end
	if ok and locked then
		ok, err = false, "session verrouillée sur un autre serveur"
	end

	if not ok and isStudioApiError(err) then
		warn("[DataService] accès DataStore désactivé dans Studio : mode mémoire (aucune persistance)")
		inMemoryOnly[userId] = true
		loaded[userId] = true
		return Defaults.new(), true, true
	end

	if not ok then
		-- Échec de lecture : état temporaire, mais sauvegarde interdite (protège la vraie sauvegarde)
		failedLoad[userId] = true
		warn("[DataService] chargement impossible pour " .. userId .. " : " .. tostring(err))
		return Defaults.new(), true, false
	end

	loaded[userId] = true
	local state, warnings = Validator.sanitize(existing)
	if not isNew and #warnings > 0 then
		warn("[DataService] " .. userId .. " : " .. table.concat(warnings, " ; "))
	end
	return state, isNew, true
end

-- Sauvegarde. release = true libère le verrou (sortie du joueur).
function DataService.save(userId, state, release)
	if failedLoad[userId] then
		return false, "chargement initial échoué : sauvegarde bloquée"
	end
	if not loaded[userId] then
		return false, "non chargé"
	end
	state.savedAt = os.time()
	local snapshot = Util.deepCopy(state)
	if not store or inMemoryOnly[userId] then
		memoryFallback[userId] = snapshot
		if release then
			loaded[userId] = nil
		end
		return true
	end
	local wrote = false
	inflight += 1
	local ok, err = retry(function()
		return store:UpdateAsync(key(userId), function(old)
			wrote = false
			-- Une sauvegarde automatique tardive ne doit pas reprendre un verrou déjà libéré
			if not release and not loaded[userId] then
				return nil
			end
			old = old or {}
			-- Ne pas écraser si un autre serveur a pris le verrou entre-temps
			if old.lock and old.lock.job ~= game.JobId and os.time() - (old.lock.t or 0) < Config.LOCK_TIMEOUT then
				return nil
			end
			old.data = snapshot
			if release then
				old.lock = nil
			else
				old.lock = { job = game.JobId, t = os.time() }
			end
			wrote = true
			return old
		end)
	end)
	inflight -= 1
	if ok and not wrote then
		ok, err = false, "verrou perdu : sauvegarde refusée"
	end
	if release and ok then
		loaded[userId] = nil
	end
	if not ok then
		warn("[DataService] sauvegarde échouée pour " .. userId .. " : " .. tostring(err))
	end
	return ok, err
end

function DataService.isLoaded(userId)
	return loaded[userId] == true and not failedLoad[userId]
end

function DataService.forget(userId)
	loaded[userId] = nil
	failedLoad[userId] = nil
	inMemoryOnly[userId] = nil
end

function DataService.pendingWrites()
	return inflight
end

DataService.storeAvailable = store ~= nil

return DataService
