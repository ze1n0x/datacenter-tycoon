# Plan de tests fonctionnels (à exécuter dans Roblox Studio)

Statut : **aucun de ces tests n'a encore été exécuté** (pas de Studio sur la machine de développement).
Cochez au fil des essais. Ouvrir *View > Output* et noter toute erreur rouge.
Astuce : *Test > Clients and Servers*, 2 joueurs, pour les tests multi.

## 0. Démarrage
- [ ] Aucune erreur rouge dans Output au lancement (serveur et client).
- [ ] Le sol sombre apparaît, `Workspace.Plots.Plot_1` est créée.
- [ ] L'interface s'affiche : barre du haut, menu à gauche, tableau de bord ouvert.

## 1. Parcelle
- [ ] Le personnage apparaît devant la porte de la salle 1 (garage 6x6) avec 1 armoire, 1 routeur, 1 ventilateur, 1 baie et 2 serveurs.
- [ ] Deux joueurs reçoivent deux parcelles différentes (Plot_1, Plot_2), panneau au nom du joueur.
- [ ] Un joueur qui part : sa parcelle disparaît.

## 2. Construction et rack
- [ ] Construction > Placer « Baie ouverte » : fantôme vert sur case libre, rouge si occupé / hors salle / fonds insuffisants.
- [ ] R pivote, clic gauche pose, l'argent baisse du prix exact, X ou clic droit annule.
- [ ] Outil Déplacer : saisit un équipement et le repose ; Vendre : rembourse 55 %.
- [ ] Tab : vue aérienne ; ZQSD/WASD pour bouger, molette pour zoomer ; Tab revient.

## 3. Serveur et composants
- [ ] Matériel > ouvrir un rack > « Ajouter un serveur » : refusé si pas assez d'U ou d'argent.
- [ ] Un serveur sans CPU, RAM ou disque est signalé « Incomplet » et n'est pas en ligne.
- [ ] Installer CPU, RAM, disque : prix débité, stats à jour, panneaux du rack mis à jour en 3D.
- [ ] Composants verrouillés (niveau ou recherche) : refusés avec un message clair.
- [ ] Retirer un composant ou un serveur : remboursement 55 %.

## 4. Revenus
- [ ] Services & contrats : « Demande », « vendus » et « revenu /h » non nuls pour hébergement, web, calcul.
- [ ] L'argent augmente chaque seconde ; Finances : revenus - dépenses = résultat net.
- [ ] Poids d'un service à 0 ou service arrêté : il ne vend plus.

## 5. Électricité
- [ ] Éloigner l'armoire d'un rack : alerte « rack sans alimentation », rack hors ligne.
- [ ] Dépasser le raccordement : alerte de surcharge, calcul réduit.
- [ ] Finances > augmenter le raccordement ; générateur : capacité en hausse, carburant facturé.

## 6. Surchauffe
- [ ] Retirer le refroidissement sous forte charge : température en hausse, alertes à 35 et 45 °C, arrêt thermique à 55 °C.
- [ ] Remettre du refroidissement : retour sous 42 °C, bouton « Redémarrer » dans le tableau de bord (ou automatique avec la recherche).

## 7. Pannes et réparations
- [ ] Après un moment (ou avec de la chaleur) : une panne apparaît (voyant rouge, fumée, notification).
- [ ] Matériel > Réparer : coût débité, barre de réparation, retour en ligne.
- [ ] Technicien + recherche « Réparation automatique » : réparation sans action.

## 8. Réseau
- [ ] Un rack sans câble est signalé ; « Câbler automatiquement » connecte au routeur ou switch le plus proche.
- [ ] Dépasser les ports d'un routeur : « Plus de port ».
- [ ] La bande passante affichée suit le plus faible maillon (câble, switch, uplink).

## 9. Contrats
- [ ] Offres générées ; accepter réserve la capacité ; « satisfait / non satisfait » en direct.
- [ ] Fin de contrat : bonus si disponibilité atteinte, pénalité sinon. Résilier : pénalité 50 %.

## 10. Recherche
- [ ] Lancer : coût débité, barre de progression, effet appliqué à la fin.
- [ ] Prérequis et niveau vérifiés ; une seule à la fois ; annulation = remboursement 50 %.

## 11. Employés
- [ ] Embauche (coût de recrutement), salaire visible dans Finances, effectif plafonné par niveau, renvoi.
- [ ] Un personnage par employé (max 8) marche dans les salles.

## 12. Niveaux
- [ ] Conditions de passage affichées (serveurs, revenus cumulés, coût) ; le passage change le style des salles.

## 13. Sauvegarde / chargement (activer API Services dans Game Settings)
- [ ] Quitter puis revenir : argent, bâtiments, composants, recherches, employés, contrats conservés.
- [ ] Fermeture du serveur Studio : sauvegarde écrite, pas d'avertissement DataService.
- [ ] Données éditées à la main (corrompues) : nettoyées au chargement sans erreur.

## 14. Coopération et visites
- [ ] Social : B visite A (téléportation, vue en lecture seule).
- [ ] A donne « Opérateur » à B : B construit chez A mais ne peut pas utiliser Finances ni Recherche.
- [ ] A donne « Gestionnaire » : B peut lancer une recherche. Retirer le rôle : B redevient visiteur.
- [ ] A passe en visites privées : B ne peut plus visiter.

## 15. Sécurité (avec un exécuteur de console client)
- [ ] Appel manuel de `Request:InvokeServer("build.place", ...)` avec NaN, négatifs, chaînes : refus propre.
- [ ] Spam de requêtes : « Trop de requêtes ».
- [ ] Un visiteur appelle `loan.take` : « Permission refusée ».

## 16. Classements et cosmétiques
- [ ] Classements affichés (repli local en Studio) ; un skin acheté avec l'argent du jeu s'équipe et se voit en 3D.
