# Data Center Tycoon (Roblox)

Jeu de gestion de centre de données pour Roblox, écrit en Luau et organisé comme un projet **Rojo**.
Le jeu a sa propre identité (modèles 100 % procéduraux, interface de supervision sombre) ; il ne dépend d'aucun asset externe.

## Statut honnête
Projet **complet mais non exécuté** : écrit et relu à la main (2 relectures qualité : OK), jamais lancé dans Roblox Studio.
Voir `docs/TESTS.md` (tests à faire), `docs/AUDIT.md` (audit) et `docs/ETAT.md` (limites).

## Lancer le projet dans Roblox Studio
1. Installer [Rojo](https://rojo.space) (v7.4+) et son plugin Studio.
2. Dans ce dossier, au choix :
   - **Synchronisation en direct** : `rojo serve`, puis dans Studio (nouveau lieu *Baseplate*) : *Plugins* > Rojo > *Connect* (localhost:34872).
   - **Fichier** : `rojo build -o DataCenterTycoon.rbxl`, puis ouvrir le .rbxl dans Studio.
   Arborescence créée : `ReplicatedStorage.Shared`, `ServerScriptService.Server` (Main.server.lua), `StarterPlayerScripts.Client`, `StarterGui.DataCenterUI`.
3. Réglages Studio recommandés :
   - `Lighting.Technology = Future` (ombres et lumières des voyants) ;
   - *Game Settings > Security > Enable Studio Access to API Services* pour tester le DataStore (sinon la sauvegarde bascule en mémoire, sans planter) ;
   - `Players.CharacterAutoLoads = true` (défaut).
4. Test multijoueur : *Test > Clients and Servers* (2+ joueurs).

## Commandes en jeu
| Action | Touche |
|---|---|
| Vue aérienne (construction) | Tab (ZQSD/flèches pour bouger, molette pour zoomer) |
| Pivoter l'équipement | R |
| Annuler le mode / clic droit | X |
| Menus | barre latérale gauche |

## Boucle de jeu
Garage -> installer racks / serveurs / composants -> alimenter (armoires), refroidir, câbler au routeur ->
vendre de la capacité (services + contrats) -> réinvestir, rechercher, embaucher, emprunter -> 5 niveaux d'entreprise.

Documentation détaillée : [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), équilibrage et limites : [docs/ETAT.md](docs/ETAT.md).
