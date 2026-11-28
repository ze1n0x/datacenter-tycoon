# Architecture

```
default.project.json           Rojo : projet -> arborescence Roblox
src/shared      -> ReplicatedStorage.Shared      données et calculs purs (client + serveur)
src/server      -> ServerScriptService.Server    autorité du jeu
src/client      -> StarterPlayerScripts.Client   entrée, construction, caméra, ambiance
src/gui         -> StarterGui.DataCenterUI       interface (ScreenGui créé par init.meta.json)
Workspace       : rien de statique, tout est généré par le serveur (WorldBuilder + Renderer)
```

## Principe d'autorité
Le client n'envoie que des **demandes** (`Remotes.Request(action, payload)`). Le serveur :
1. limite le débit (seau à jetons par joueur) ;
2. résout le datacenter consulté et vérifie le **rôle** (viewer < operator < manager < owner) ;
3. revalide tout (types, bornes, chevauchement, déblocage par niveau/recherche, argent) ;
4. applique, puis envoie un instantané (`Sync`) ou un résumé de simulation (`Sim`, 1 Hz).
Argent, achats, placements, stats et sauvegardes ne sont jamais calculés côté client.

## Modules partagés (`src/shared`)
| Module | Rôle |
|---|---|
| Config, Util, Layout | constantes d'équilibrage, formats, géométrie (parcelles / salles / cellules) |
| Catalog | catalogue matériel : serveurs, CPU, GPU, RAM, stockage, racks, armoires, générateurs, refroidissement, réseau |
| Hardware | stats d'un serveur (CU, GU, RAM, stockage, W, fiabilité), compatibilité des composants |
| Tiers, Research, Employees, Services, Economy, Cosmetics | données de progression et d'économie |
| ModelFactory | modèles 3D procéduraux (racks, ventilateurs, voyants, écrans...), aperçus fantômes |
| Remotes, ClientCore/{Signal,Store,Net} | réseau et état local du client |

## Serveur (`src/server`)
- `Main.server.lua` : orchestration uniquement.
- `Core/` : Registry (datacenters actifs), Permissions, Router (actions), Sync (diffusion), Datacenter (cycle de vie).
- `Persistence/` : Defaults (kit de départ), Validator (nettoyage de toute donnée), DataService (DataStore + verrou de session + tentatives + autosave).
- `Systems/` : Sim (moteur 1 Hz), Topology (alimentation + réseau), Build/Hardware/Economy/Employee/Contract/Research/Repair/Social/Cosmetic/Leaderboard, Modifiers.
- `World/` : WorldBuilder, PlotService (16 parcelles), Renderer (salles, équipements, câbles, voyants), NpcService (employés visibles).

## Simulation (un pas par seconde, 1 heure de jeu = 60 s)
1. Demande électrique par rack -> assignation à l'armoire la plus proche à portée avec capacité et ports.
2. Réseau : rack -> (switch ->) routeur, limites de ports, de câble, de fond de panier et d'uplink ; latence cumulée.
3. Serveurs en ligne (alimentés + connectés + complets + sans panne + salle non arrêtée) -> capacités CPU/GPU/RAM/stockage/bande passante.
4. Chaleur par salle - refroidissement -> température (première ordre) ; >45 °C : performances réduites, >55 °C : arrêt thermique.
5. Offre électrique = raccordement + générateurs ; brownout proportionnel si la demande dépasse l'offre.
6. Contrats (réservent des ressources, paient si satisfaits) puis services (répartition proportionnelle aux poids ou gloutonne si automatisée).
7. Dépenses : électricité, carburant, salaires, maintenance, loyer des salles, intérêts, remboursement des prêts.
8. Pannes (fiabilité x température x surcharge x supervision), réparations (manuelles ou automatiques), réputation, alertes.

## Sauvegarde
`DataService` : verrou de session par `JobId`, `UpdateAsync` avec jusqu'à 5 tentatives (attente exponentielle), validation complète à la lecture (`Validator`),
sauvegarde bloquée si la lecture a échoué (jamais d'écrasement d'une vraie sauvegarde), autosave 60 s, sauvegarde à la sortie et dans `BindToClose`.

## Multijoueur
- Une parcelle par joueur (Workspace.Plots.Plot_N), plusieurs joueurs par serveur, datacenters indépendants.
- Visites : `social.visit` change la **vue** du joueur (snapshot du datacenter visité, lecture seule pour un visiteur) et le téléporte.
- Coopération : le propriétaire attribue `viewer` / `operator` / `manager` ; les actions s'exécutent sur le datacenter du propriétaire avec contrôle de rôle. Le propriétaire doit être présent sur le serveur.
- Classements : OrderedDataStore (valeur nette, puissance, revenus), repli local si indisponible.
