--[[
	Catalog : catalogue complet du matériel et des équipements.
	Chaque article possède : prix, consommation (W), chaleur (W), puissance de calcul,
	fiabilité (0..1) et description technique. Les stats sont cohérentes entre elles :
	l'efficacité (calcul/W) s'améliore à chaque génération, la fiabilité aussi.

	Catégories ("cat") :
	  Composants : server, cpu, gpu, ram, storage
	  Équipements placés : rack, cabinet, generator, cooling, router, switch, monitor
	  Câbles : cable
	"tier"  : niveau d'entreprise minimum.   "req" : recherche requise (optionnel).
	"size"  : empreinte en cellules {w, d}.
]]

local Catalog = {}

Catalog.items = {} -- id -> article
Catalog.byCat = {} -- cat -> liste ordonnée

local function add(it)
	assert(it.id and it.cat, "article invalide")
	it.watts = it.watts or 0
	it.heat = it.heat or it.watts -- toute l'énergie électrique finit en chaleur
	it.rel = it.rel or 0.95
	it.tier = it.tier or 1
	Catalog.items[it.id] = it
	Catalog.byCat[it.cat] = Catalog.byCat[it.cat] or {}
	table.insert(Catalog.byCat[it.cat], it)
end

--------------------------------------------------------------------------------
-- RACKS (cellule 1x1) : u = unités de rack, maxW = puissance max supportée
--------------------------------------------------------------------------------
add({ id = "rack_open", cat = "rack", name = "Baie ouverte 8U", price = 150, u = 8, maxW = 2500, rel = 0.92, tier = 1,
	size = { 1, 1 }, h = 6, desc = "Baie ouverte bon marché pour garage. 8U, 2.5 kW max, pas de porte : poussière et refroidissement passif limité." })
add({ id = "rack_std", cat = "rack", name = "Rack 24U", price = 520, u = 24, maxW = 6000, rel = 0.96, tier = 2,
	size = { 1, 1 }, h = 9, desc = "Rack standard 19 pouces, 24U, porte perforée. 6 kW max." })
add({ id = "rack_hd", cat = "rack", name = "Rack 42U haute densité", price = 1800, u = 42, maxW = 15000, rel = 0.985, tier = 3,
	size = { 1, 1 }, h = 12.5, desc = "Rack 42U renforcé avec rail de distribution intégré. Supporte jusqu'à 15 kW." })

--------------------------------------------------------------------------------
-- ARMOIRES ÉLECTRIQUES : capKW = puissance distribuée, range = portée en cellules
--------------------------------------------------------------------------------
add({ id = "cab_s", cat = "cabinet", name = "Armoire électrique 20 kW", price = 650, capKW = 20, range = 6, ports = 8, rel = 0.99, tier = 1,
	size = { 1, 1 }, h = 7, desc = "Tableau de distribution monophasé. Alimente les racks à moins de 6 cellules, jusqu'à 20 kW au total." })
add({ id = "cab_m", cat = "cabinet", name = "Armoire électrique 60 kW", price = 2600, capKW = 60, range = 8, ports = 16, rel = 0.992, tier = 2,
	size = { 1, 1 }, h = 8, desc = "Tableau triphasé avec disjoncteurs magnétothermiques. 60 kW, portée 8 cellules." })
add({ id = "cab_l", cat = "cabinet", name = "Armoire électrique 200 kW", price = 9800, capKW = 200, range = 10, ports = 32, rel = 0.994, tier = 3,
	size = { 2, 1 }, h = 8, desc = "Tableau général basse tension avec comptage. 200 kW, portée 10 cellules." })
add({ id = "cab_xl", cat = "cabinet", name = "Poste de transformation 800 kW", price = 36000, capKW = 800, range = 13, ports = 64, rel = 0.997, tier = 4,
	size = { 2, 2 }, h = 9, desc = "Transformateur moyenne tension et distribution redondante. 800 kW, portée 13 cellules." })

--------------------------------------------------------------------------------
-- GÉNÉRATEURS : genKW ajoutés à la capacité du site (consomment du carburant)
--------------------------------------------------------------------------------
add({ id = "gen_s", cat = "generator", name = "Groupe électrogène 30 kW", price = 3800, genKW = 30, rel = 0.95, tier = 2,
	size = { 2, 2 }, h = 5, desc = "Diesel compact. 30 kW de capacité additionnelle, brûle du carburant à chaque kW produit." })
add({ id = "gen_m", cat = "generator", name = "Groupe électrogène 150 kW", price = 15500, genKW = 150, rel = 0.965, tier = 3,
	size = { 2, 3 }, h = 6, desc = "Diesel industriel avec cuve. 150 kW." })
add({ id = "gen_l", cat = "generator", name = "Turbine à gaz 600 kW", price = 58000, genKW = 600, rel = 0.975, tier = 4,
	size = { 3, 3 }, h = 7, desc = "Turbine à gaz en cogénération. 600 kW, carburant moins cher à l'usage.", fuelMult = 0.75 })
add({ id = "gen_xl", cat = "generator", name = "Ferme solaire + batteries 2 MW", price = 210000, genKW = 2000, rel = 0.99, tier = 5, req = "green_energy",
	size = { 4, 3 }, h = 6, desc = "Panneaux solaires et stockage batterie. 2 MW, carburant quasi nul.", fuelMult = 0.1 })

--------------------------------------------------------------------------------
-- REFROIDISSEMENT : coolKW = chaleur évacuée, cop = rendement (kW évacués par kW électrique)
--------------------------------------------------------------------------------
local function cooling(id, name, price, coolKW, cop, rel, tier, size, h, desc, req)
	add({ id = id, cat = "cooling", name = name, price = price, coolKW = coolKW, cop = cop,
		watts = coolKW * 1000 / cop, heat = 0, rel = rel, tier = tier, size = size, h = h, desc = desc, req = req })
end
cooling("cool_fan", "Extracteur d'air 3 kW", 380, 3, 14, 0.96, 1, { 1, 1 }, 5, "Ventilation à air libre. Très efficace mais faible capacité.")
cooling("cool_split", "Climatiseur split 10 kW", 1500, 10, 3.2, 0.96, 2, { 1, 1 }, 6, "Climatisation de précision. 10 kW évacués pour 3.1 kW électriques.")
cooling("cool_crac", "Unité CRAC 40 kW", 6800, 40, 3.9, 0.975, 3, { 2, 1 }, 7, "Unité de climatisation de salle informatique à eau glacée. 40 kW.", "cool_airflow")
cooling("cool_chiller", "Groupe froid 160 kW", 27500, 160, 5.2, 0.985, 4, { 3, 2 }, 8, "Groupe froid avec free-cooling. 160 kW, rendement élevé.", "cool_liquid")
cooling("cool_immersion", "Bain d'immersion 400 kW", 96000, 400, 9.5, 0.99, 5, { 3, 3 }, 6, "Refroidissement diélectrique par immersion. 400 kW, rendement exceptionnel.", "cool_immersion")

--------------------------------------------------------------------------------
-- RÉSEAU : routeurs (uplink FAI), switches, câbles
--------------------------------------------------------------------------------
add({ id = "rt_1g", cat = "router", name = "Routeur Edge 1G", price = 420, uplink = 1000, ports = 4, lat = 8, watts = 40, rel = 0.97, tier = 1,
	size = { 1, 1 }, h = 3, desc = "Routeur d'accès avec uplink 1 Gbps vers l'opérateur. 4 ports, latence 8 ms." })
add({ id = "rt_10g", cat = "router", name = "Routeur Agrégation 10G", price = 3800, uplink = 10000, ports = 8, lat = 5, watts = 120, rel = 0.98, tier = 2,
	size = { 1, 1 }, h = 3, desc = "Uplink 10 Gbps, BGP. 8 ports, latence 5 ms." })
add({ id = "rt_100g", cat = "router", name = "Routeur Cœur 100G", price = 29000, uplink = 100000, ports = 16, lat = 3, watts = 450, rel = 0.985, tier = 3, req = "net_100g",
	size = { 1, 1 }, h = 4, desc = "Cœur de réseau 100 Gbps. 16 ports, latence 3 ms." })
add({ id = "rt_400g", cat = "router", name = "Routeur Backbone 400G", price = 125000, uplink = 400000, ports = 32, lat = 1.5, watts = 1200, rel = 0.99, tier = 5, req = "net_400g",
	size = { 2, 1 }, h = 4, desc = "Backbone 400 Gbps. 32 ports, latence 1.5 ms." })

add({ id = "sw_8", cat = "switch", name = "Switch 8 ports 1G", price = 160, ports = 8, bw = 8000, lat = 0.3, watts = 20, rel = 0.97, tier = 1,
	size = { 1, 1 }, h = 3, desc = "Switch non manageable 8 x 1 Gbps. Fond de panier 8 Gbps." })
add({ id = "sw_24", cat = "switch", name = "Switch 24 ports 10G", price = 2400, ports = 24, bw = 120000, lat = 0.15, watts = 110, rel = 0.98, tier = 2,
	size = { 1, 1 }, h = 3, desc = "Switch manageable 24 x 10 Gbps. Fond de panier 120 Gbps." })
add({ id = "sw_48", cat = "switch", name = "Switch 48 ports fibre 100G", price = 19000, ports = 48, bw = 1200000, lat = 0.08, watts = 380, rel = 0.985, tier = 3, req = "net_100g",
	size = { 1, 1 }, h = 3, desc = "Switch optique 48 ports. Fond de panier 1.2 Tbps." })
add({ id = "sw_96", cat = "switch", name = "Switch cœur 96 ports 400G", price = 88000, ports = 96, bw = 8000000, lat = 0.04, watts = 900, rel = 0.99, tier = 4, req = "net_400g",
	size = { 2, 1 }, h = 4, desc = "Switch de cœur 96 ports. Fond de panier 8 Tbps." })

add({ id = "cable_cat5", cat = "cable", name = "Câble Ethernet Cat5e", price = 4, perCell = true, speed = 1000, lat = 0.4, medium = "ethernet", tier = 1, rel = 1, desc = "Cuivre 1 Gbps. Bon marché, latence correcte." })
add({ id = "cable_cat6a", cat = "cable", name = "Câble Ethernet Cat6A", price = 12, perCell = true, speed = 10000, lat = 0.3, medium = "ethernet", tier = 2, rel = 1, desc = "Cuivre blindé 10 Gbps." })
add({ id = "cable_om4", cat = "cable", name = "Fibre optique OM4", price = 32, perCell = true, speed = 100000, lat = 0.1, medium = "fibre", tier = 3, req = "net_100g", rel = 1, desc = "Fibre multimode 100 Gbps." })
add({ id = "cable_os2", cat = "cable", name = "Fibre optique OS2 monomode", price = 95, perCell = true, speed = 400000, lat = 0.05, medium = "fibre", tier = 4, req = "net_400g", rel = 1, desc = "Fibre monomode 400 Gbps longue portée." })

--------------------------------------------------------------------------------
-- SUPERVISION
--------------------------------------------------------------------------------
add({ id = "monitor_wall", cat = "monitor", name = "Écran de supervision NOC", price = 700, watts = 90, rel = 0.99, tier = 1, failMult = 0.9,
	size = { 2, 1 }, h = 5, desc = "Mur d'écrans affichant température, charge, réseau et alertes en temps réel. -10% de pannes dans la salle (détection précoce)." })

--------------------------------------------------------------------------------
-- SERVEURS (châssis) : u = hauteur, sockets CPU, slots RAM, slots GPU, baies stockage, nic (Mbps)
--------------------------------------------------------------------------------
local function server(id, name, family, price, u, cpu, ram, gpu, bays, nic, watts, rel, tier, desc, req)
	add({ id = id, cat = "server", family = family, name = name, price = price, u = u, sockets = cpu, ramSlots = ram,
		gpuSlots = gpu, bays = bays, nic = nic, watts = watts, rel = rel, tier = tier, desc = desc, req = req })
end
server("srv_micro", "MicroNode M1", "entry", 220, 1, 1, 2, 0, 1, 1000, 35, 0.93, 1, "Mini-serveur 1U d'entrée de gamme. 1 CPU, 2 RAM, 1 disque.")
server("srv_tower", "TowerOne T2", "entry", 380, 2, 1, 4, 1, 2, 1000, 55, 0.94, 1, "Serveur tour 2U. 1 CPU, 4 RAM, 1 GPU, 2 disques.")
server("srv_edge", "Edge E200", "pro", 900, 1, 1, 4, 0, 2, 10000, 70, 0.96, 2, "Serveur pro 1U avec 10 Gbps. 1 CPU, 4 RAM, 2 disques.")
server("srv_atlas", "Atlas A2U", "pro", 2200, 2, 2, 8, 1, 4, 10000, 110, 0.965, 2, "Serveur pro 2U bi-socket. 2 CPU, 8 RAM, 1 GPU, 4 disques.")
server("srv_titan", "Titan H4", "hpc", 6500, 2, 2, 16, 2, 6, 25000, 180, 0.975, 3, "Haute performance 2U. 2 CPU, 16 RAM, 2 GPU, 6 disques.")
server("srv_titanx", "Titan HX 4U", "hpc", 16000, 4, 4, 32, 4, 8, 40000, 320, 0.98, 4, "Haute performance 4U quadri-socket. 4 CPU, 32 RAM, 4 GPU.")
server("srv_vault", "Vault S24", "special", 12000, 4, 1, 8, 0, 24, 40000, 260, 0.985, 3, "Serveur de stockage 4U : 24 baies pour disques.")
server("srv_cortex", "Cortex G8", "special", 28000, 4, 2, 16, 8, 4, 100000, 380, 0.975, 4, "Serveur GPU 4U : 8 GPU pour calcul intensif et IA.", "gpu_cluster")
server("srv_hyper", "Hyper Node Z", "special", 48000, 2, 2, 32, 2, 6, 100000, 160, 0.99, 5, "Nœud hyperconvergé dernière génération, très efficace.", "cpu_gen5")

--------------------------------------------------------------------------------
-- PROCESSEURS : compute en CU (unités de calcul), gen = génération
--------------------------------------------------------------------------------
local function cpu(id, name, gen, cores, price, cu, watts, rel, tier, req)
	add({ id = id, cat = "cpu", name = name, gen = gen, cores = cores, price = price, compute = cu, watts = watts, rel = rel, tier = tier, req = req,
		desc = string.format("Génération %d, %d coeurs. %d CU pour %d W (%.2f CU/W).", gen, cores, cu, watts, cu / watts) })
end
cpu("cpu_ax4", "Axion A4", 1, 4, 90, 8, 45, 0.95, 1)
cpu("cpu_ax8", "Axion A8", 1, 8, 210, 15, 85, 0.955, 1)
cpu("cpu_vx12", "Vortex V12", 2, 12, 520, 30, 95, 0.965, 2)
cpu("cpu_vx24", "Vortex V24", 2, 24, 1300, 58, 150, 0.97, 2, "cpu_gen2")
cpu("cpu_nx32", "Nexa N32", 3, 32, 2900, 90, 170, 0.975, 3, "cpu_gen3")
cpu("cpu_nx64", "Nexa N64", 3, 64, 6800, 170, 280, 0.98, 3, "cpu_gen3")
cpu("cpu_qz96", "Quanta Q96", 4, 96, 14500, 260, 320, 0.985, 4, "cpu_gen4")
cpu("cpu_qz128", "Quanta Q128", 4, 128, 26000, 360, 420, 0.987, 4, "cpu_gen4")
cpu("cpu_ze192", "Zenith Z192", 5, 192, 48000, 560, 500, 0.99, 5, "cpu_gen5")

--------------------------------------------------------------------------------
-- GPU : compute en GU
--------------------------------------------------------------------------------
local function gpu(id, name, class, price, gu, watts, vram, rel, tier, req)
	add({ id = id, cat = "gpu", name = name, class = class, price = price, compute = gu, watts = watts, vram = vram, rel = rel, tier = tier, req = req,
		desc = string.format("GPU %s, %d Go VRAM. %d GU pour %d W (%.2f GU/W).", class, vram, gu, watts, gu / watts) })
end
gpu("gpu_p2", "Pixel P2", "standard", 400, 20, 75, 4, 0.95, 2)
gpu("gpu_p6", "Pixel P6", "standard", 1100, 55, 160, 8, 0.955, 2)
gpu("gpu_r4", "Render R4000", "professionnel", 3200, 120, 230, 16, 0.97, 3)
gpu("gpu_r8", "Render R8000", "professionnel", 6500, 220, 300, 32, 0.975, 3)
gpu("gpu_t1", "Tensor T100", "calcul intensif", 15000, 520, 400, 48, 0.98, 4, "gpu_compute")
gpu("gpu_t4", "Tensor T400", "calcul intensif", 34000, 1200, 650, 80, 0.985, 4, "gpu_compute")
gpu("gpu_t9", "Tensor T900", "calcul intensif", 72000, 2600, 800, 192, 0.99, 5, "gpu_compute")

--------------------------------------------------------------------------------
-- RAM : gb, perf = multiplicateur de performance (génération mémoire)
--------------------------------------------------------------------------------
local function ram(id, name, gb, price, watts, perf, rel, tier, req)
	add({ id = id, cat = "ram", name = name, gb = gb, price = price, watts = watts, perf = perf, rel = rel, tier = tier, req = req,
		desc = string.format("%d Go, performance x%.2f.", gb, perf) })
end
ram("ram_d4_8", "DDR4 8 Go", 8, 30, 3, 1.0, 0.97, 1)
ram("ram_d4_16", "DDR4 16 Go", 16, 55, 4, 1.0, 0.97, 1)
ram("ram_d4_32", "DDR4 32 Go", 32, 110, 5, 1.0, 0.975, 2)
ram("ram_d5_32", "DDR5 32 Go", 32, 190, 5, 1.15, 0.98, 3)
ram("ram_d5_64", "DDR5 64 Go", 64, 380, 7, 1.15, 0.98, 3)
ram("ram_d5_128", "DDR5 128 Go", 128, 820, 9, 1.2, 0.985, 4)
ram("ram_hbm_256", "HBM 256 Go", 256, 2100, 12, 1.35, 0.985, 4, "mem_hbm")
ram("ram_hbm_512", "HBM 512 Go", 512, 4600, 16, 1.4, 0.99, 5, "mem_hbm")

--------------------------------------------------------------------------------
-- STOCKAGE : tb, kind (hdd|ssd|nvme), iops (relatif)
--------------------------------------------------------------------------------
Catalog.STORAGE_VALUE = { hdd = 1, ssd = 2.2, nvme = 4 } -- poids commercial par TB
local function sto(id, name, kind, tb, price, watts, iops, rel, tier, req)
	add({ id = id, cat = "storage", name = name, kind = kind, tb = tb, price = price, watts = watts, iops = iops, rel = rel, tier = tier, req = req,
		desc = string.format("%s %s. IOPS relatifs : %d.", string.upper(kind), (tb >= 1 and (tb .. " To") or "")  , iops) })
end
sto("hdd_1", "HDD 1 To", "hdd", 1, 40, 6, 1, 0.93, 1)
sto("hdd_4", "HDD 4 To", "hdd", 4, 110, 8, 1, 0.94, 1)
sto("hdd_12", "HDD 12 To", "hdd", 12, 280, 9, 1, 0.95, 2)
sto("ssd_1", "SSD 1 To", "ssd", 1, 120, 4, 8, 0.97, 2)
sto("ssd_4", "SSD 4 To", "ssd", 4, 380, 5, 8, 0.975, 2)
sto("ssd_16", "SSD 16 To", "ssd", 16, 1300, 7, 10, 0.98, 3)
sto("nvme_2", "NVMe 2 To", "nvme", 2, 420, 8, 40, 0.98, 3)
sto("nvme_8", "NVMe 8 To", "nvme", 8, 1500, 10, 50, 0.985, 4, "nvme_tech")
sto("nvme_30", "NVMe 30 To", "nvme", 30, 5200, 14, 60, 0.99, 5, "nvme_tech")

--------------------------------------------------------------------------------
-- Raccordement électrique du site (utility) : niveaux d'abonnement
--------------------------------------------------------------------------------
Catalog.GRID = {
	{ kw = 6, cost = 0, tier = 1 },
	{ kw = 12, cost = 1500, tier = 1 },
	{ kw = 25, cost = 5500, tier = 2 },
	{ kw = 60, cost = 18000, tier = 2 },
	{ kw = 140, cost = 70000, tier = 3 },
	{ kw = 320, cost = 240000, tier = 3 },
	{ kw = 700, cost = 900000, tier = 4 },
	{ kw = 1500, cost = 3200000, tier = 4 },
	{ kw = 3500, cost = 12000000, tier = 5 },
	{ kw = 8000, cost = 45000000, tier = 5 },
}

-- Catégories de composants installables dans un serveur
Catalog.COMPONENT_CATS = { cpu = "sockets", gpu = "gpuSlots", ram = "ramSlots", storage = "bays" }

-- Catégories d'équipements posables dans une salle
Catalog.PLACEABLE = { rack = true, cabinet = true, generator = true, cooling = true, router = true, switch = true, monitor = true }

function Catalog.get(id)
	return Catalog.items[id]
end

function Catalog.list(cat)
	return Catalog.byCat[cat] or {}
end

-- Un article est débloqué si le niveau et la recherche requise sont atteints
function Catalog.isUnlocked(state, id)
	local it = Catalog.items[id]
	if not it then
		return false
	end
	if (state.tier or 1) < it.tier then
		return false
	end
	if it.req and not (state.research and state.research.done and state.research.done[it.req]) then
		return false
	end
	return true
end

return Catalog
