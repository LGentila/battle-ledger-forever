# Plan de test en jeu (version 1.0.0)

Ce plan suit l'ordre d'une séance de jeu normale. Coche ce qui marche, et note ce qui ne va pas (avec une capture d'écran si possible). À la fin, tape `/blf check`, copie le texte et colle-le dans une session Claude avec tes remarques : c'est ce qui permettra de corriger la 1.0.0 et de préparer la 1.1.

Tout n'est pas à faire le même soir. Les parties 1 à 5 sont les plus importantes. Depuis le 2026-12-10, l'add-on a un nouveau panneau (trois onglets, accroché à l'onglet JcJ) : la partie 2 est nouvelle.

## 0. Avant de commencer

- [ ] Fais une copie de sécurité du dossier `WTF\Account\<TON COMPTE>\SavedVariables\` de WoW Forever. Battle Ledger Forever ne modifie jamais les données de HKF et de RPF, mais une copie ne coûte rien.
- [ ] Affiche les erreurs Lua : tape `/console scriptErrors 1` une fois (le jeu s'en souvient). Une erreur s'affichera alors dans une fenêtre : fais-en une capture.
- [ ] Supprime l'ancien dossier `Interface\AddOns\BattleLedgerForever\`, puis décompresse `BattleLedgerForever-1.0.0.zip` dans `Interface\AddOns\`. Tu dois obtenir `Interface\AddOns\BattleLedgerForever\BattleLedgerForever.toc`. (Supprimer l'ancien dossier enlève les fichiers des anciens onglets.)
- [ ] **Garde Honorable Kills Forever et Rank Points Forever activés** pour la première connexion, si ce n'est pas déjà fait : c'est là que leurs données sont reprises.

## 1. Connexion et reprise des données

- [ ] Dans la liste des add-ons (écran de choix du personnage), « Battle Ledger Forever » apparaît, avec son icône (un livre).
- [ ] Aucune erreur Lua à la connexion.
- [ ] Première connexion seulement : un message dans la discussion dit ce qui a été repris (personnages et jours de VH de HKF, matchs et semaines de RPF). Note ces nombres.
- [ ] Si tu avais déjà la version de test du 8 décembre : tes matchs, tes personnages et tes réglages sont toujours là (les données passent en version 2 toutes seules).
- [ ] Tape `/reload` : aucun nouveau message de reprise, rien n'est compté deux fois.

## 2. Le panneau

**À côté de l'onglet JcJ**

- [ ] Ouvre la fenêtre du personnage, onglet JcJ : le panneau s'ouvre tout seul à droite de la colonne d'onglets, là où était le panneau de RPF.
- [ ] Il est bien collé à la fenêtre (ni trop haut, ni trop bas, ni par-dessus). Il ne couvre pas le panneau de HKF. Fais une capture d'écran.
- [ ] Le cadre, le titre, la croix, les onglets du bas, les encarts sombres et les menus ont le même style que les fenêtres du jeu.
- [ ] Le fond est marron, comme le volet gauche de la fenêtre JcJ (plus de gris), et les encarts sont des zones plus sombres du même marron. Tout reste lisible, même les valeurs grises (estimations). Dans `/blf check`, la ligne « art: » dit `UI-Character-Info-General-BG=yes`.
- [ ] Change d'onglet de la fenêtre du personnage (Personnage, Réputation...) : le panneau se ferme. Reviens sur JcJ : il revient.
- [ ] Ferme la fenêtre du personnage : le panneau se ferme aussi. Échap ouvre ensuite le menu du jeu normalement.
- [ ] Ferme le panneau avec sa croix, puis rouvre l'onglet JcJ : il ne s'ouvre plus tout seul. Rouvre-le avec le petit bouton (ou `/blf`) : il se rouvrira de nouveau avec l'onglet JcJ.

**Seul**

- [ ] Fenêtre du personnage fermée, `/blf` ouvre le panneau seul ; Échap le ferme. `/battleledger` fait la même chose.
- [ ] Déplace-le par son titre, puis `/reload` : il revient au même endroit.
- [ ] Panneau ouvert seul, ouvre l'onglet JcJ : il va se coller à la fenêtre du personnage.
- [ ] Recommence avec une autre échelle d'interface (options du jeu) : tout reste lisible, rien ne déborde.

**Résumé**

- [ ] La première fois : un texte de bienvenue. « Compris » le ferme pour de bon (même après `/reload`).
- [ ] Ton rang, ton total de la saison et les points vers le rang suivant sont les mêmes que dans la fenêtre JcJ du jeu.
- [ ] Le plafond de la semaine est juste (cette semaine, d'après ta capture : rang 11, 16 600 points). Survole-le : victoires, matchs et heures par BG, puis les semaines passées.
- [ ] **Où jouer** : les BG mesurés par RPF sont en blanc, les autres en gris ; le meilleur en vert ; l'étoile sur l'appel aux armes. La dernière colonne donne « V / D » pour le rang suivant. Survole une ligne : l'infobulle dit d'où vient chaque valeur.
- [ ] Survole le rang : la table des rangs dit « lue dans le jeu » ou « intégrée » ? Note-le.
- [ ] **Aujourd'hui** : les cinq nombres et le dernier match. Survole-le : les matchs du jour, la séance, les VH (total, hier, compte, à comparer avec le panneau de HKF).

**Statistiques**

- [ ] Une ligne par BG et « Tous les BG ». Les deux menus (personnage, période) s'ouvrent et changent les nombres ; après `/reload`, ils gardent ton choix.
- [ ] Survole une ligne : tag médian, honneur en victoire et en défaite, VH, série, records.

**Personnages**

- [ ] Tes personnages de HKF sont là, avec la pastille Alliance ou Horde. Les matchs de RPF d'un personnage pas encore connecté sont sous « Prénom (RPF) ».
- [ ] Le total du compte est le même que celui du panneau de HKF.
- [ ] Clic droit sur un personnage : le menu du jeu s'ouvre (Ignorer, Supprimer..., Annuler).

## 3. Les boutons

- [ ] **Bouton JcJ** : un petit bouton sous la colonne d'onglets de la fenêtre du personnage.
  - [ ] Il ne couvre rien (ni les onglets, ni le panneau de HKF). Sinon, Maj + glisser le déplace ; après `/reload`, il reste à sa nouvelle place.
  - [ ] Un clic ouvre ou ferme le panneau. Son infobulle donne les points de chaque BG, comme le panneau de RPF.
- [ ] **Minicarte** : le bouton est bien rond, sur le bord de la minicarte. Clic gauche : le panneau. Clic droit : les options. Il se déplace en le faisant glisser autour de la minicarte.
- [ ] **Menu des add-ons du jeu** (le bouton des add-ons près de la minicarte) : Battle Ledger Forever y est, et ouvre le panneau.
- [ ] **Raccourci clavier** : dans les raccourcis du jeu, la section « Battle Ledger Forever » existe. Donne-lui une touche : elle ouvre et ferme le panneau.

## 4. File d'attente et alerte de tag

- [ ] Inscris-toi pour un BG. En bas du Résumé, une ligne affiche la file, le temps d'attente et le temps habituel.
- [ ] Au tag :
  - [ ] le son joue (canal « Principal ») ;
  - [ ] l'icône du jeu clignote dans la barre des tâches (jeu en arrière-plan) ;
  - [ ] le compte à rebours s'affiche, lisible, avec les secondes qui restent pour entrer ;
  - [ ] la ligne du bas du Résumé dit « Le BG est prêt ! » avec le même compte à rebours.
- [ ] Note la durée de l'invitation (combien de secondes au départ du compte à rebours).
- [ ] Si tu attends : un second son 10 secondes avant la fin.
- [ ] Jeu en arrière-plan, avec l'option du jeu « Son en arrière-plan » activée : le son s'entend.
- [ ] Refuse une invitation une fois : le compte à rebours se ferme.
- [ ] Dans les options, essaie les quatre sons (bouton « Essayer »). Note ceux qui ne jouent pas.

## 5. Un match

- [ ] Pendant le match, la ligne du bas du Résumé dit « Match en cours ».
- [ ] Joue un BG jusqu'au bout. À la sortie, une ligne dans la discussion donne le résultat, les points de rang, l'honneur, les VH et la durée.
- [ ] Les points de la ligne sont les mêmes que la différence de points dans la fenêtre JcJ du jeu.
- [ ] **Résumé** : « Aujourd'hui » et « Dernier match » montrent le match. `/blf log` le montre aussi, avec le temps de tag.
- [ ] Fais un `/reload` pendant un match : le match est quand même enregistré à la fin.
- [ ] Quitte un BG avant la fin : le match est enregistré comme « Quitté ».
- [ ] Note les points des cas encore jamais mesurés : une **victoire au Goulet** hors appel aux armes, une **défaite au Bassin d'Arathi**, les **Îles des Sombrelances** hors appel aux armes, et la **Vallée d'Alterac** pendant son appel aux armes (hors appel aux armes, 27 matchs y ont donné 0 point).
- [ ] Si tu joues avec un personnage d'un autre niveau : les points changent-ils ?

## 6. Appel aux armes

- [ ] Sous « Où jouer », la ligne « Appel aux armes » donne le même BG que le calendrier du jeu.
- [ ] Note les dates de l'appel aux armes dans le calendrier : toute la semaine, ou seulement le week-end ?
- [ ] Si l'add-on se trompe : clic droit sur une ligne de « Où jouer » (ou clic sur la ligne « Appel aux armes »), puis choisis le BG dans le menu. `/blf cta` marche aussi.

## 7. Plafond hebdomadaire

- [ ] Quand un match t'amène au plafond : un message dans la discussion et un texte orange au milieu de l'écran.
- [ ] Le Résumé passe alors en « Où jouer pour l'honneur » (honneur par match et par heure), et la barre du plafond devient rouge.
- [ ] À la connexion suivante de ce personnage : un rappel discret.
- [ ] **Personnages** : le plafond est-il le même pour tous tes personnages ?
- [ ] Note le rang du plafond de chaque semaine. Cette semaine (semaine 6), il a monté de deux rangs (rang 11 au lieu de 10) : à suivre.

## 8. Options, compteur, commandes

- [ ] Options du jeu, onglet AddOns, « Battle Ledger Forever » : trois parties (Affichage, Alertes, Données). La page défile jusqu'en bas, chaque case marche.
- [ ] « Ouvrir le panneau avec l'onglet JcJ » : décoche-la, l'onglet JcJ n'ouvre plus le panneau ; recoche-la, il l'ouvre de nouveau.
- [ ] « Exporter » et « Codes de partage » : la fenêtre s'affiche devant les options.
- [ ] Demande les options en combat (`/blf options`) : elles s'ouvrent à la fin du combat.
- [ ] Compteur : affiche-le, choisis des lignes, déplace-le, verrouille-le (il laisse alors passer les clics), remets-le à sa place.
- [ ] `/blf help` : chaque commande de la liste répond.
- [ ] `/blf` n'est pas déjà pris par un autre de tes add-ons.

## 9. Valeurs cachées par le jeu

- [ ] En BG et en combat, aucune erreur Lua. Le panneau et le compteur gardent les dernières valeurs connues, et la ligne du bas du Résumé dit « Valeurs cachées par le jeu ».

## 10. Codes de partage et export

- [ ] `/blf share` (ou « Codes de partage » dans l'onglet Statistiques) : ton code est sélectionné. Ctrl+C, puis colle-le dans un bloc-notes : il commence par `BLF1:`.
- [ ] Colle ton propre code dans la case « importer » : il est refusé (« C'est ton propre code »).
- [ ] Si un autre joueur a l'add-on : importe son code. En bas de l'onglet Statistiques, « Codes de la communauté : 1 », et ses valeurs à part dans les infobulles.
- [ ] `/blf export` : Ctrl+C, puis colle dans un tableur. Les colonnes sont lisibles.

## 11. Après la première séance

- [ ] Désactive Rank Points Forever. À la connexion suivante, tout est encore là.
- [ ] Connecte tes autres personnages : leurs matchs « Prénom (RPF) » leur sont rattachés.
- [ ] Honorable Kills Forever peut rester activé : son panneau, le panneau et le bouton de Battle Ledger Forever cohabitent.

## 12. Envoyer les résultats

1. Joue quelques BG avec l'add-on.
2. Tape `/blf check`. Le texte est déjà sélectionné : Ctrl+C. Il dit aussi quels gabarits du jeu le panneau utilise.
3. Colle-le dans une session Claude sur le dépôt, avec ce plan coché, tes remarques et une capture du panneau à côté de l'onglet JcJ. Le texte ne contient aucun nom de personnage.
