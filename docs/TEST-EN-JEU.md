# Plan de test en jeu (version 1.0.0)

Ce plan suit l'ordre d'une séance de jeu normale. Coche ce qui marche, et note ce qui ne va pas (avec une capture d'écran si possible). À la fin, tape `/blf check`, copie le texte et colle-le dans une session Claude avec tes remarques : c'est ce qui permettra de corriger la 1.0.0 et de préparer la 1.1.

Tout n'est pas à faire le même soir. Les parties 1 à 5 sont les plus importantes.

## 0. Avant de commencer

- [ ] Fais une copie de sécurité du dossier `WTF\Account\<TON COMPTE>\SavedVariables\` de WoW Forever. Battle Ledger Forever ne modifie jamais les données de HKF et de RPF, mais une copie ne coûte rien.
- [ ] Affiche les erreurs Lua : tape `/console scriptErrors 1` une fois (le jeu s'en souvient). Une erreur s'affichera alors dans une fenêtre : fais-en une capture.
- [ ] Décompresse `BattleLedgerForever-1.0.0.zip` dans `Interface\AddOns\`. Tu dois obtenir `Interface\AddOns\BattleLedgerForever\BattleLedgerForever.toc`.
- [ ] **Garde Honorable Kills Forever et Rank Points Forever activés** pour cette première connexion : c'est là que leurs données sont reprises.

## 1. Première connexion et reprise des données

- [ ] Dans la liste des add-ons (écran de choix du personnage), « Battle Ledger Forever » apparaît, avec son icône (un livre).
- [ ] Aucune erreur Lua à la connexion.
- [ ] Un message dans la discussion dit ce qui a été repris : personnages et jours de VH de HKF, matchs et semaines de RPF. Note ces nombres.
- [ ] Le message conseille de désactiver Rank Points Forever.
- [ ] Tape `/reload` : aucun nouveau message de reprise, rien n'est compté deux fois.

## 2. La fenêtre

- [ ] `/blf` ouvre la fenêtre, Échap la ferme. `/battleledger` fait la même chose.
- [ ] Les six onglets s'ouvrent sans erreur. Les textes sont lisibles et ne débordent pas.
- [ ] Recommence avec une autre échelle d'interface (options du jeu) : tout reste lisible.
- [ ] Déplace la fenêtre par son titre, puis `/reload` : elle revient au même endroit.
- [ ] **Aperçu** : ton rang et tes points sont les mêmes que dans la fenêtre JcJ du jeu. Le plafond de la semaine est juste.
- [ ] **Rangs** : les BG mesurés par RPF sont en blanc, les autres en gris. Survole une ligne : l'infobulle dit d'où vient chaque valeur.
- [ ] **Rangs**, en bas : la table des rangs dit « lue dans le jeu » ou « intégrée » ? Note-le.
- [ ] **Historique** : les matchs de RPF sont là. Survole-en un : les détails s'affichent.
- [ ] **VH** : les totaux sont les mêmes que dans le panneau de HKF. Le graphique s'affiche sur 7, 30 et 90 jours.
- [ ] **Personnages** : tes personnages de HKF sont là. Les matchs de RPF d'un personnage pas encore connecté sont sous « Prénom (RPF) ».

## 3. Les boutons

- [ ] **Minicarte** : le bouton est bien rond, sur le bord de la minicarte. Clic gauche : la fenêtre. Clic droit : les options. Il se déplace en le faisant glisser autour de la minicarte.
- [ ] **Menu des add-ons du jeu** (le bouton des add-ons près de la minicarte) : Battle Ledger Forever y est, et ouvre la fenêtre.
- [ ] **Fenêtre JcJ** : ouvre la fenêtre du personnage, onglet JcJ. Le petit bouton est à droite de la colonne d'onglets, en bas.
  - [ ] Il ne couvre pas le panneau de HKF (en bas à gauche) ni celui de RPF (à droite des onglets, en haut).
  - [ ] Son infobulle donne les points de chaque BG, comme le panneau de RPF.
  - [ ] Maj + glisser le déplace ; après `/reload`, il reste à sa nouvelle place.
- [ ] **Raccourci clavier** : dans les raccourcis du jeu, la section « Battle Ledger Forever » existe. Donne-lui une touche : elle ouvre et ferme la fenêtre.

## 4. File d'attente et alerte de tag

- [ ] Inscris-toi pour un BG. L'aperçu affiche la file et le temps d'attente.
- [ ] Au tag :
  - [ ] le son joue (canal « Principal ») ;
  - [ ] l'icône du jeu clignote dans la barre des tâches (jeu en arrière-plan) ;
  - [ ] le compte à rebours s'affiche, lisible, avec les secondes qui restent pour entrer.
- [ ] Note la durée de l'invitation (combien de secondes au départ du compte à rebours).
- [ ] Si tu attends : un second son 10 secondes avant la fin.
- [ ] Jeu en arrière-plan, avec l'option du jeu « Son en arrière-plan » activée : le son s'entend.
- [ ] Refuse une invitation une fois : le compte à rebours se ferme.
- [ ] Dans les options, essaie les quatre sons (bouton « Essayer »). Note ceux qui ne jouent pas.

## 5. Un match

- [ ] Joue un BG jusqu'au bout. À la sortie, une ligne dans la discussion donne le résultat, les points de rang, l'honneur, les VH et la durée.
- [ ] Les points de la ligne sont les mêmes que la différence de points dans la fenêtre JcJ du jeu.
- [ ] **Historique** : le match y est, avec le temps de tag, les coups fatals, les morts, l'honneur, les dégâts et les soins.
- [ ] Fais un `/reload` pendant un match : le match est quand même enregistré à la fin.
- [ ] Quitte un BG avant la fin : le match est enregistré comme « Quitté ».
- [ ] Note les points des cas encore jamais mesurés : une **victoire au Goulet** hors appel aux armes, une **défaite au Bassin d'Arathi**, les **Îles des Sombrelances** hors appel aux armes, et la **Vallée d'Alterac** pendant son appel aux armes (hors appel aux armes, 27 matchs y ont donné 0 point).
- [ ] Si tu joues avec un personnage d'un autre niveau : les points changent-ils ?

## 6. Appel aux armes

- [ ] L'aperçu donne le même BG que le calendrier du jeu.
- [ ] Note les dates de l'appel aux armes dans le calendrier : toute la semaine, ou seulement le week-end ?
- [ ] Si l'add-on se trompe : règle-le avec le bouton « Appel aux armes... » de l'onglet Rangs, ou `/blf cta`.

## 7. Plafond hebdomadaire

- [ ] Quand un match t'amène au plafond : un message dans la discussion et un texte orange au milieu de l'écran.
- [ ] À la connexion suivante de ce personnage : un rappel discret.
- [ ] **Personnages** : le plafond est-il le même pour tous tes personnages ?
- [ ] Note le rang du plafond de chaque semaine (hypothèse : un rang de plus par semaine).

## 8. Compteur, options, commandes

- [ ] Options du jeu, onglet AddOns, « Battle Ledger Forever » : la page défile jusqu'en bas, chaque case marche.
- [ ] « Ouvrir l'onglet Personnages » : la fenêtre s'affiche devant les options.
- [ ] Demande les options en combat (`/blf options`) : elles s'ouvrent à la fin du combat.
- [ ] Compteur : affiche-le, choisis des lignes, déplace-le, verrouille-le (il laisse alors passer les clics), remets-le à sa place.
- [ ] `/blf help` : chaque commande de la liste répond.
- [ ] `/blf` n'est pas déjà pris par un autre de tes add-ons.

## 9. Valeurs cachées par le jeu

- [ ] En BG et en combat, aucune erreur Lua. La fenêtre et le compteur gardent les dernières valeurs connues.

## 10. Codes de partage et export

- [ ] `/blf share` : ton code est sélectionné. Ctrl+C, puis colle-le dans un bloc-notes : il commence par `BLF1:`.
- [ ] Colle ton propre code dans la case « importer » : il est refusé (« C'est ton propre code »).
- [ ] Si un autre joueur a l'add-on : importe son code. Ses valeurs apparaissent à part, dans l'onglet Champs de bataille.
- [ ] `/blf export` : Ctrl+C, puis colle dans un tableur. Les colonnes sont lisibles.

## 11. Après la première séance

- [ ] Désactive Rank Points Forever. À la connexion suivante, tout est encore là.
- [ ] Connecte tes autres personnages : leurs matchs « Prénom (RPF) » leur sont rattachés.
- [ ] Honorable Kills Forever peut rester activé : son panneau et le bouton de Battle Ledger Forever cohabitent.

## 12. Envoyer les résultats

1. Joue quelques BG avec l'add-on.
2. Tape `/blf check`. Le texte est déjà sélectionné : Ctrl+C.
3. Colle-le dans une session Claude sur le dépôt, avec ce plan coché et tes remarques. Le texte ne contient aucun nom de personnage.
