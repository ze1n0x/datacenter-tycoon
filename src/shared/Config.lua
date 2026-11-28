--[[
	Config : constantes globales du jeu (équilibrage, dimensions, intervalles).
	Module partagé client/serveur, en lecture seule. Le serveur reste l'autorité.
]]

local Config = {}

Config.GAME_NAME = "Data Center Tycoon"
Config.DATA_VERSION = 1
Config.DATASTORE_NAME = "DCT_Players_v1"
Config.LEADERBOARD_PREFIX = "DCT_LB_v1_"

-- Temps : 1 "heure de jeu" = GAME_HOUR secondes réelles. Tous les taux sont exprimés par heure de jeu.
Config.GAME_HOUR = 60
Config.TICK = 1 -- pas de simulation (secondes réelles)

-- Sauvegarde
Config.AUTOSAVE_INTERVAL = 60
Config.SAVE_RETRIES = 5
Config.LOCK_TIMEOUT = 150 -- un verrou de session plus vieux que ça est considéré comme mort

-- Grille
Config.CELL = 4 -- studs par cellule
Config.FLOOR_Y = 1 -- hauteur de la surface du sol des salles
Config.WALL_H = 14

-- Parcelles
Config.PLOT_COLUMNS = 4
Config.PLOT_SPACING = 340
Config.PLOT_MAX = 16
Config.ROOM_SLOT = 24 -- cellules réservées par salle (max 22 utilisées)
Config.ROOM_MARGIN = 12 -- studs
Config.ROOMS_PER_ROW = 3

-- Départ
Config.START_MONEY = 6000
Config.START_ROOM = { w = 6, d = 6 }

-- Économie
Config.ELEC_PRICE = 40 -- $ par kW pendant une heure de jeu (fictif)
Config.FUEL_PRICE = 90 -- $ par kW produit par un générateur et par heure
Config.MAINTENANCE_RATE = 0.004 -- part de la valeur du matériel, par heure
Config.ROOM_UPKEEP = 18 -- $/h par salle, multiplié par le niveau
Config.SELL_RATIO = 0.55 -- revente du matériel
Config.REPAIR_RATIO = 0.12 -- coût de réparation / valeur
Config.REPAIR_TIME = 30 -- secondes réelles sans technicien
Config.FAIL_FACTOR = 0.12 -- (1 - fiabilité) * FAIL_FACTOR = proba de panne par heure de jeu
Config.TEMP_AMBIENT = 22
Config.TEMP_K = 60 -- °C par kW net / sqrt(cellules)
Config.TEMP_TAU = 18 -- constante de temps de la température (s)
Config.TEMP_WARN = 35
Config.TEMP_CRIT = 45
Config.TEMP_TRIP = 55
Config.REP_START = 10

-- Contrats
Config.OFFER_COUNT = 5
Config.OFFER_REFRESH = 120 -- secondes
Config.MAX_ACTIVE_CONTRACTS = 8

-- Employés
Config.CANDIDATES_PER_REFRESH = 6
Config.CANDIDATE_REFRESH = 300

-- Réseau serveur / sécurité
Config.RATE_BUCKET = 40
Config.RATE_REFILL = 20 -- requêtes / s
Config.SYNC_DEBOUNCE = 0.15
Config.MAX_BUILDINGS = 600

-- Classements
Config.LB_PUSH_INTERVAL = 90
Config.LB_FETCH_INTERVAL = 90
Config.LB_BOARDS = { "netWorth", "compute", "earned" }

return Config
