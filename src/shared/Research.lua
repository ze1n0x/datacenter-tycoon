--[[
	Research : arbre technologique. Chaque recherche coûte de l'argent et du temps (secondes réelles).
	fx : modificateurs numériques agrégés par Modifiers (serveur).
	  powerMult  : multiplicateur de consommation électrique (<1 = mieux)
	  coolMult   : multiplicateur de capacité de refroidissement (>1 = mieux)
	  netMult    : multiplicateur de bande passante
	  latMult    : multiplicateur de latence (<1 = mieux)
	  compMult   : multiplicateur de puissance de calcul
	  failMult   : multiplicateur de taux de panne (<1 = mieux)
	  demandMult : multiplicateur de demande clients
	  priceMult  : multiplicateur de prix de vente
	  repairMult : vitesse de réparation
	flags : automatisations (autoRepair, autoContracts, autoBalance, autoReboot)
]]

local Research = {}

Research.branches = {
	{ id = "hardware", name = "Matériel" },
	{ id = "efficiency", name = "Efficacité" },
	{ id = "cooling", name = "Refroidissement" },
	{ id = "network", name = "Réseau" },
	{ id = "automation", name = "Automatisation" },
	{ id = "cloud", name = "Cloud & services" },
	{ id = "optim", name = "Optimisation" },
}

Research.nodes = {}
Research.order = {}

local function node(id, branch, name, desc, cost, time, tier, requires, fx, flags)
	Research.nodes[id] = { id = id, branch = branch, name = name, desc = desc, cost = cost, time = time, tier = tier,
		requires = requires or {}, fx = fx or {}, flags = flags or {} }
	table.insert(Research.order, id)
end

-- Matériel
node("cpu_gen2", "hardware", "Processeurs génération 2", "Débloque les Vortex V24 (24 coeurs).", 1500, 45, 2, {})
node("cpu_gen3", "hardware", "Processeurs génération 3", "Débloque les Nexa N32 / N64.", 22000, 120, 3, { "cpu_gen2" })
node("cpu_gen4", "hardware", "Processeurs génération 4", "Débloque les Quanta Q96 / Q128.", 480000, 300, 4, { "cpu_gen3" })
node("cpu_gen5", "hardware", "Processeurs génération 5", "Débloque les Zenith Z192 et les Hyper Node Z.", 9000000, 600, 5, { "cpu_gen4" })
node("gpu_compute", "hardware", "GPU de calcul intensif", "Débloque la gamme Tensor.", 160000, 240, 4, { "cpu_gen3" })
node("gpu_cluster", "hardware", "Clusters GPU", "Débloque le serveur Cortex G8 (8 GPU).", 220000, 260, 4, { "gpu_compute" })
node("mem_hbm", "hardware", "Mémoire HBM", "Débloque la mémoire HBM haute bande passante.", 400000, 280, 4, { "cpu_gen3" })
node("nvme_tech", "hardware", "NVMe haute densité", "Débloque les NVMe 8 To et 30 To.", 350000, 240, 4, { "cpu_gen3" })

-- Efficacité énergétique
node("psu_eff1", "efficiency", "Alimentations 80 Plus Gold", "-6% de consommation électrique.", 1800, 50, 2, {}, { powerMult = 0.94 })
node("psu_eff2", "efficiency", "Alimentations 80 Plus Titanium", "-8% supplémentaires.", 30000, 130, 3, { "psu_eff1" }, { powerMult = 0.92 })
node("green_energy", "efficiency", "Énergies renouvelables", "-10% de consommation et débloque la ferme solaire.", 900000, 360, 5, { "psu_eff2" }, { powerMult = 0.9 })

-- Refroidissement
node("cool_airflow", "cooling", "Allées chaudes / froides", "+15% de refroidissement et débloque les CRAC.", 20000, 100, 3, {}, { coolMult = 1.15 })
node("cool_liquid", "cooling", "Refroidissement liquide", "+20% de refroidissement et débloque les groupes froids.", 420000, 280, 4, { "cool_airflow" }, { coolMult = 1.2 })
node("cool_immersion", "cooling", "Refroidissement par immersion", "+25% de refroidissement et débloque les bains d'immersion.", 8000000, 520, 5, { "cool_liquid" }, { coolMult = 1.25 })

-- Réseau
node("net_10g", "network", "Réseau 10 Gigabit", "-10% de latence.", 2200, 60, 2, {}, { latMult = 0.9 })
node("net_100g", "network", "Réseau 100 Gigabit", "Débloque le routeur 100G, la fibre OM4 et les switches 48 ports.", 55000, 160, 3, { "net_10g" }, { netMult = 1.05, latMult = 0.92 })
node("net_400g", "network", "Réseau 400 Gigabit", "Débloque le switch cœur 400G et la fibre OS2 (le routeur backbone demande le niveau 5).", 1200000, 380, 4, { "net_100g" }, { netMult = 1.08, latMult = 0.9 })
node("qos", "network", "Qualité de service (QoS)", "+6% de bande passante utile.", 28000, 120, 3, { "net_10g" }, { netMult = 1.06 })

-- Automatisation
node("auto_monitoring", "automation", "Supervision automatisée", "-8% de pannes grâce à la détection précoce.", 3500, 70, 2, {}, { failMult = 0.92 })
node("auto_repair", "automation", "Réparation automatique", "Les techniciens réparent seuls les équipements en panne.", 12000, 90, 2, { "auto_monitoring" }, { repairMult = 1.25 }, { autoRepair = true })
node("auto_contracts", "automation", "Gestion de contrats automatisée", "Les gestionnaires acceptent seuls les contrats rentables.", 45000, 150, 3, { "auto_monitoring" }, {}, { autoContracts = true })
node("auto_reboot", "automation", "Redémarrage intelligent", "Reprise automatique après surchauffe ou coupure.", 38000, 120, 3, { "auto_repair" }, {}, { autoReboot = true })
node("auto_scaling", "automation", "Allocation dynamique", "Répartit automatiquement la capacité entre les services.", 90000, 180, 3, { "auto_contracts" }, {}, { autoBalance = true })

-- Cloud & services
node("virtualization", "cloud", "Virtualisation", "Débloque les services cloud et +4% de revenus.", 26000, 100, 3, { "cpu_gen2" }, { priceMult = 1.04 })
node("cloud_infra", "cloud", "Infrastructure cloud", "+10% de demande clients.", 260000, 240, 4, { "virtualization" }, { demandMult = 1.1 })
node("ai_platform", "cloud", "Plateforme IA", "Débloque la plateforme IA/PaaS et +6% de revenus.", 1500000, 400, 4, { "cloud_infra", "gpu_compute" }, { priceMult = 1.06 })
node("global_cdn", "cloud", "Réseau de diffusion mondial", "+20% de demande clients.", 14000000, 540, 5, { "cloud_infra", "net_400g" }, { demandMult = 1.2 })

-- Optimisation
node("os_tuning", "optim", "Optimisation du système", "+4% de puissance de calcul.", 2500, 60, 2, {}, { compMult = 1.04 })
node("load_balance", "optim", "Répartition de charge", "+5% de puissance de calcul.", 35000, 130, 3, { "os_tuning" }, { compMult = 1.05 })
node("predictive", "optim", "Maintenance prédictive", "-12% de pannes.", 150000, 200, 4, { "load_balance", "auto_monitoring" }, { failMult = 0.88 })
node("jit_compile", "optim", "Compilation optimisée", "+6% de puissance de calcul.", 700000, 320, 4, { "load_balance" }, { compMult = 1.06 })

function Research.get(id)
	return Research.nodes[id]
end

-- Une recherche peut être lancée si le niveau est suffisant et que les prérequis sont terminés
function Research.canStart(state, id)
	local n = Research.nodes[id]
	if not n then
		return false, "Recherche inconnue"
	end
	if state.research.done[id] then
		return false, "Déjà terminée"
	end
	if (state.tier or 1) < n.tier then
		return false, "Niveau d'entreprise insuffisant"
	end
	for _, r in ipairs(n.requires) do
		if not state.research.done[r] then
			return false, "Prérequis manquant : " .. Research.nodes[r].name
		end
	end
	return true
end

return Research
