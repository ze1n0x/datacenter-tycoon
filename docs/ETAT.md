# État du projet, limites connues, suite

## Fait (code écrit)
Architecture, parcelles et salles évolutives, construction (placement/déplacement/rotation/vente/câblage, aperçu fantôme, grille),
catalogue matériel (9 serveurs, 9 CPU, 7 GPU, 8 RAM, 9 stockages...), alimentation (raccordement, armoires à portée, générateurs),
refroidissement et températures, réseau (routeurs/switches/câbles, ports, débit, latence), services et contrats, recherche (30 nœuds),
employés (5 métiers) et automatisations, prêts, 5 niveaux, multijoueur (parcelles, visites, coopération par rôles, classements),
sauvegarde robuste, interface (11 panneaux), ambiance (ventilateurs, voyants, écrans NOC), cosmétiques (Game Pass optionnels).

## Non vérifié (important)
Ce code a été écrit **sans Roblox Studio ni analyseur Luau disponibles** dans l'environnement de développement :
il n'a jamais été exécuté. Attendez-vous à quelques erreurs de syntaxe / d'API à corriger au premier lancement
(voir Output dans Studio). L'équilibrage (prix, demande, pannes) est un premier jet à régler en jouant : tout est dans `Config.lua`, `Catalog.lua`, `Services.lua`, `Tiers.lua`.

## À fournir / décider
- IDs de sons (`Ambience.lua` > SOUND_IDS) : ventilation, bruit de serveurs, générateur, alarme (aucun asset n'est inclus).
- IDs de Game Pass (`Cosmetics.lua` > gamePassId) à créer sur le Creator Dashboard ; à 0 = non vendu en Robux.
- Animations des employés : IDs d'animation Roblox standard (marche/repos) à vérifier.
- `Lighting.Technology = Future` à régler à la main.

## Limites volontaires / idées
- Visite uniquement entre joueurs d'un même serveur (pas de visite hors-ligne / inter-serveurs).
- Tactile/mobile : l'interface et la construction sont pensées pour souris + clavier.
- Pas de progression hors-ligne (le datacenter n'est simulé que si son propriétaire est connecté).
- À étudier : équipes persistantes pour un datacenter partagé même sans le propriétaire (MessagingService + DataStore partagé).

## Erreurs restantes / défauts connus (relecture du 2026-11-29)
- Aucun test réel : voir docs/TESTS.md.
- Panneau Réseau : l'indentation visuelle rack/switch est ignorée.
- Techniciens : se placent à l'arrière du rack, sans pathfinding.
- Déplacer un équipement ne refacture pas la longueur de câble.
- Bonus d'employés linéaires (le texte parle de rendements décroissants).
- Panneau Social : liste des coopérants non rafraîchie quand un joueur arrive.
- Cartes d'alerte du tableau de bord : barres de couleur à vérifier visuellement.
- Sim.step initial (création du datacenter) sans pcall.
- Équilibrage non réglé.
