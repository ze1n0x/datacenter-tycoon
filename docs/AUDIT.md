# Audit technique (relecture manuelle, aucune exécution)

Méthode : relecture complète par deux agents qa-quality + vérifications mécaniques par script.
**Limite : Roblox Studio et un analyseur Luau n'étaient pas disponibles ; rien n'a été exécuté.**

## Vérifié mécaniquement
- `default.project.json` : les 4 chemins `$path` existent ; arborescence conforme (voir README).
- Tous les `require(script.Parent...)` résolvent vers un fichier existant (0 erreur) ; pas de dépendance circulaire relevée.
- Toutes les actions appelées par le client existent côté serveur ; `hw.rebootRoom` a maintenant un bouton (tableau de bord).
- Remotes : `Request` (RemoteFunction) + `Sync`, `Sim`, `Notify`, `Leaderboard` (RemoteEvent), créés par `Remotes.init()` côté serveur.
- Équilibre des blocs (`function/if/for/while/do` contre `end`) : OK sur la portion serveur et shared.

## Sécurité
- Point d'entrée unique `Router` : limitation de débit (40 jetons, 20/s), type de l'action et du payload, rôle minimal par action.
- Rôles : viewer < operator < manager < owner ; un visiteur ne modifie rien ; cosmétiques et coopération réservés au propriétaire.
- Chaque système revalide : entiers, bornes, NaN, existence, chevauchement, déblocage par niveau ou recherche, solde.
- Le client reçoit une copie ; le champ `purchases` n'est jamais envoyé. Aucune valeur d'argent ne vient du client.
- Seuls des Game Passes existent côté Robux, vérifiés côté serveur (`UserOwnsGamePassAsync`) avant d'accorder l'objet. Désactivés tant que les IDs valent 0.
- Aucun exploit d'argent ni de duplication trouvé à la relecture.

## DataStore
- Verrou de session par JobId, `UpdateAsync` avec 5 tentatives (attente exponentielle), jamais d'écrasement après un échec de chargement,
  validation complète à la lecture, autosave 60 s, sauvegarde à la sortie et dans `BindToClose` (attend les écritures en cours).
- Studio sans API Services : repli en mémoire, sans plantage.

## Performances
- Simulation : 1 pas par seconde et par datacenter, protégé par `pcall`. Complexité environ O(bâtiments x armoires) ; `MAX_BUILDINGS = 600`, 16 joueurs max.
- À surveiller avec beaucoup de joueurs : `Sync.snapshot` copie l'état pour chaque spectateur ; `Hardware.serverStats` recalculé à chaque pas
  (cache possible) ; environ 60 pièces par rack ; employés plafonnés à 8 personnages par datacenter.
- Client : ventilateurs, voyants et écrans animés seulement près de la caméra.

## Défauts connus
Voir `docs/ETAT.md`, section « Erreurs restantes ».
