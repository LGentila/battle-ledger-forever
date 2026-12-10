# Feuille de route de Battle Ledger Forever

Ce fichier est la mémoire du projet d'une session à l'autre. Chaque agent qui travaille sur l'add-on le lit avant de commencer et le met à jour avant de finir : ce qui est fait, ce qui reste, ce qu'il faut vérifier en jeu, les décisions prises et leurs raisons.

Rédigé en français, pour l'utilisateur. Le code, le README et le CHANGELOG sont en anglais.

---

## État actuel

*À remplir et tenir à jour par l'agent en cours : ce qui est fait, ce qui est en cours, ce qui reste, et où reprendre si la session s'arrête.*

- Version en cours : 1.0.0, **refonte de l'interface faite le 2026-12-10, à tester en jeu**.
- Cahier des charges de la 1.0.0 : `docs/PROMPT-v1.md`.
- Fait (2026-12-08) : tout le moteur (`Core.lua`, `Rank.lua`, `Battlegrounds.lua`, `Kills.lua`, `Queue.lua`, `Matches.lua`, `Stats.lua`, `Import.lua`, `Share.lua`, `Export.lua`, `Diagnostics.lua`, `Slash.lua`), les textes (`Locales.lua`), les valeurs de départ (`Defaults.lua`), la simulation de l'API et les tests, la documentation et le zip.
- Premier essai en jeu de l'utilisateur (2026-12-08) : la reprise marche (HKF : 2 personnages, 4 jours de VH ; RPF : 45 matchs, 4 semaines), mais les 45 matchs RPF sont restés « en attente ». Cause : ses deux personnages ont le même prénom (un combattant et un personnage banque), RPF ne garde que le prénom, et ni la faction ni le niveau ne les départageaient. Corrigé le jour même (voir les décisions du 2026-12-08) ; ses données déjà reprises sont réparées à sa prochaine connexion.
- L'utilisateur a fourni ses fichiers de données (`reference/SavedVariables/`, jamais commité). La reprise a été rejouée dans la simulation avec ces vrais fichiers : ses 46 matchs vont tous au bon personnage. Les valeurs de départ viennent de ces 46 matchs.
- 2026-12-09 : l'utilisateur trouve qu'il y a trop d'écrans et trop d'informations, et veut un style natif. Maquettes proposées (section « Refonte de l'interface »), puis **validées** avec une capture de l'onglet JcJ en jeu : « Je valide les écrans, ça rend plutôt bien, lance le dev ».
- Fait (2026-12-10) : la refonte entière. Un panneau dans le style du jeu, accroché à droite de la colonne d'onglets de la fenêtre du personnage quand l'onglet JcJ est ouvert, seul ailleurs ; trois onglets (Résumé, Statistiques, Personnages) au lieu de six ; options en trois parties ; données en version 2 (migration des réglages). Fichiers : `UI/Widgets.lua` (gabarits du jeu avec dessin de secours), `UI/MainFrame.lua` (accrochage), `UI/Summary.lua`, `UI/Statistics.lua`, `UI/Characters.lua`, `UI/Share.lua`, `UI/Options.lua`, `UI/Buttons.lua` ; les anciens onglets (`UI/Overview.lua`, `UI/Ranks.lua`, `UI/Battlegrounds.lua`, `UI/History.lua`, `UI/Kills.lua`) sont supprimés. La simulation connaît maintenant les gabarits du jeu et son système de menus, et peut les retirer (`noTemplates`) pour tester le dessin de secours.
- 2026-12-10, première capture du panneau en jeu : il est bien placé (à droite de la colonne d'onglets, sans couvrir le panneau de HKF) et les gabarits du jeu s'affichent, mais l'utilisateur n'aime pas le fond gris : « j'aurais préféré marron comme l'interface jcj ». Fait le jour même : les fenêtres de l'add-on prennent la texture marron de la fenêtre du personnage, trouvée dans le code de l'interface de Forever, qui est public (voir les décisions et les sources). Les encarts deviennent une ombre de ce marron.
- Tests : 220 qui passent (`lua5.1 tests/run.lua`), dont 35 pour l'interface (accroché ou seul, avec et sans les gabarits, avec et sans la texture marron du jeu, chaque onglet vide, avec 300 matchs, en français, avec des valeurs cachées), une séance complète pour chaque type de valeur cachée, et les mesures avec 3 000 et 5 000 matchs (chaque action sous 0,03 s). `luacheck .` : 0 avertissement. Le zip se construit (`tools/build.sh`).
- Documentation à jour : `README.md`, `CHANGELOG.md`, `docs/DATA_FORMAT.md` (version 2 et sa migration), `docs/CURSEFORGE.md`, `docs/TEST-EN-JEU.md` (nouvelle partie 2 pour le panneau).
- Où reprendre : attendre l'avis de l'utilisateur sur le fond marron (une nouvelle capture) et ses tests en jeu (`docs/TEST-EN-JEU.md`, surtout la partie 2, et la sortie de `/blf check`), corriger ce qu'ils révèlent, puis passer à la 1.1. Pour savoir comment est faite une fenêtre du jeu, lire son code (branche `forever` de wow-ui-source, voir les sources) plutôt que deviner. Lancer les tests avec `lua5.1 tests/run.lua` (un nom en argument filtre les fichiers : `lua5.1 tests/run.lua ui`), et `luacheck .`.

---

## Refonte de l'interface (proposée le 2026-12-09, validée, faite le 2026-12-10)

Demande de l'utilisateur : trop d'écrans, trop d'informations, au point de s'y perdre en connaissant les fonctions ; un style natif, « comme si la fenêtre faisait partie de l'onglet JcJ », au lieu du fond transparent ; des maquettes avant tout code. Elles sont sur une page de design : <https://claude.ai/artifact/R4vKVppHpXpBaiphNp986e> (7 maquettes ; nombres d'exemple, noms inventés). Ce qui suit les résume, pour qu'un agent puisse s'y retrouver même sans la page. L'utilisateur a tout validé (panneau accroché à l'onglet JcJ et seul ailleurs, ouverture avec l'onglet JcJ, retrait des onglets Historique et VH et du graphique des VH, colonne « 6 V / 22 D »). Les écarts entre les maquettes et le code sont dans les décisions du 2026-12-10.

**Principes**

- **Un écran principal, le Résumé**, qui répond à trois questions : où j'en suis (rang, plafond), où jouer (points, points par heure, parties pour le rang suivant), comment se passe ma journée.
- **3 onglets au lieu de 6** : Résumé, Statistiques, Personnages. Le détail passe dans les infobulles. Rien n'est retiré du moteur (enregistrement, calculs, données) : seul l'affichage change.
- **Style natif** : le panneau s'accroche à droite de la colonne d'onglets de la fenêtre du personnage quand l'onglet JcJ est ouvert (là où était le panneau de RPF). Ailleurs, `/blf` et la minicarte l'ouvrent seul, avec le même cadre. Cadre, encarts, onglets du bas, boutons, menus et barres viennent des gabarits d'interface du jeu, pour prendre tout seuls le style exact de Forever. Les gabarits de la refonte existent sur Forever (vérifié en jeu par l'utilisateur le 2026-12-09) : `ButtonFrameTemplate` (cadre), `InsetFrameTemplate` (encart), `PanelTabButtonTemplate` (onglets du bas), `WowStyle1DropdownTemplate` et `UIDropDownMenuTemplate` (menus). Par prudence (un patch du jeu peut les changer), chacun est créé dans un `pcall`, avec le dessin actuel en secours, et `/blf check` dit lesquels sont utilisés. Le fond est celui de la fenêtre du personnage (texture marron `UI-Character-Info-General-BG`), pas la roche grise de `ButtonFrameTemplate` (demande de l'utilisateur du 2026-12-10).

**Contenu proposé**

- **Résumé** (460 × 424 px dans le code, la hauteur de la fenêtre du personnage, contre 680 × 520 pour l'ancienne fenêtre ; sans défilement ; taille exacte à régler en jeu) :
  - Rang : insigne, « Rang 8 », saison et semaine, total de la saison, barre façon réputation (« 1 180 / 1 950 »), « Rang 9 dans 770 points ».
  - Plafond de la semaine : rang du plafond, temps avant la réinitialisation, barre bleue « encore 2 870 points » (rouge « Plafond atteint » ensuite), puis « Environ 29 matchs au Goulet, soit 12 h 35 de jeu » (BG conseillé).
  - Où jouer : le panneau de RPF (BG, victoire / défaite, points par heure, parties pour le rang suivant « 6 V / 22 D »). Vert : conseillé. Étoile : appel aux armes. Gris : estimation. Une ligne pour l'appel aux armes ; clic droit dessus pour le régler à la main. Plafond atteint : colonnes honneur par match et honneur par heure, classement à l'honneur.
  - Aujourd'hui : 5 nombres (matchs, victoires / défaites, points, honneur, VH), puis le dernier match en une ligne.
  - Barre d'état, seulement quand il se passe quelque chose : en file (temps et tag habituel), deux files, invitation, match en cours, valeurs cachées par le jeu.
  - Premier lancement : un bandeau de bienvenue, une seule fois (l'état de la reprise va dans les options).
- **Statistiques** (remplace l'onglet BG) : une ligne par BG (matchs, taux de victoire, tag moyen, durée moyenne, honneur moyen) et une ligne « Tous les BG » ; 2 filtres (personnage, période) ; nombre de joueurs de la communauté et bouton « Codes de partage ».
- **Personnages** : 5 colonnes (nom en couleur de classe avec une pastille A ou H, niveau, rang, points avant le plafond, VH), total du compte en bas, case « Afficher les personnages ignorés », clic droit inchangé.
- **Infobulles** : ligne d'un BG (source de chaque valeur, détail des points par heure, taux de victoire, communauté) ; barre du plafond (plafond, reste, réinitialisation, victoires, matchs et heures par BG, semaines passées) ; « Aujourd'hui » (matchs du jour, séance, VH totales, d'hier et du compte) ; barre du rang (table des rangs) ; ligne de Statistiques (tag médian, honneur en victoire et en défaite, VH, coups fatals, morts, série, records, communauté) ; personnage (total de la saison, matchs de la semaine, dernière connexion).
- **Retirés de la fenêtre, gardés en interne** (validé) : l'onglet Historique (matchs du jour dans l'infobulle « Aujourd'hui », tous par `/blf log` et l'export), l'onglet VH et son graphique (les VH de chaque jour restent enregistrées), la suppression d'un match, l'affichage des dégâts et des soins (gardés dans l'export). L'onglet Rangs est fondu dans le Résumé.
- **Autour de la fenêtre, inchangé sauf le style** : bouton de l'onglet JcJ (il ouvre et ferme le panneau ; son infobulle reste le résumé façon RPF), minicarte, menu des add-ons, compteur, alerte de tag, alerte de plafond, ligne de fin de match, commandes. **Options** en 3 parties au lieu de 5 : Affichage, Alertes, Données (export, codes de partage, oublier les mesures, reprise de HKF et RPF).

**Plan** (fait le 2026-12-10, un commit par étape)

1. [x] `UI/Widgets.lua` : cadre (`ButtonFrameTemplate`), encart (`InsetFrameTemplate`), onglets du bas (`PanelTabButtonTemplate`), menus (`WowStyle1DropdownTemplate` et `MenuUtil.CreateContextMenu`, le système de menus récent du jeu ; pas `UIDropDownMenuTemplate`, voir les décisions) et barre de progression, avec le dessin d'avant en secours ; `/blf check` dit lesquels sont utilisés.
2. [x] Le panneau accroché à l'onglet JcJ, et la même fenêtre seule ailleurs (position gardée).
3. [x] Résumé, Statistiques, Personnages et leurs infobulles ; retrait des onglets Rangs, BG, Historique et VH, et des textes qui ne servent plus (`tests/test_locales.lua` le vérifie).
4. [x] Options en 3 parties ; migration des réglages (version 2 des données) ; tests d'interface (accroché et seul, avec et sans les gabarits, 0 et 300 matchs, en français, chaque type de valeur cachée) ; README, CHANGELOG, `docs/DATA_FORMAT.md`, `docs/CURSEFORGE.md`, `docs/TEST-EN-JEU.md`.

À vérifier en jeu après la refonte : voir « À vérifier en jeu » plus bas (aspect des gabarits, place et taille du panneau, fermeture avec la fenêtre du personnage, menus du jeu, insignes de faction, lisibilité à plusieurs échelles d'interface).

---

## 1.0.0 : plan

*L'agent écrit ici son plan, une case par module, et coche au fur et à mesure.*

- [x] Simulation de l'API et lanceur de tests (`tests/mock/`, `tests/run.lua`) ; les données de test HKF et RPF inventées viennent avec `Import.lua`
- [x] Noyau `Core.lua` (valeurs secrètes, événements, minuteries, base de données, migrations, personnages, journal) + `Locales.lua` + `Defaults.lua`
- [x] Rang, plafond, semaines (`Rank.lua`)
- [x] Champs de bataille et appel aux armes : liste, clés, calendrier, correction tardive (`Battlegrounds.lua`)
- [x] Victoires honorables (`Kills.lua`, logique de HKF)
- [x] Files et temps de tag (`Queue.lua`)
- [x] Enregistrement des matchs (`Matches.lua`, logique de RPF complétée)
- [x] Calculs et statistiques (`Stats.lua`, §6)
- [x] Reprise des données HKF et RPF (`Import.lua`)
- [x] Codes de partage (`Share.lua`, `docs/SHARE_CODE.md`) ; la fenêtre viendra avec l'interface
- [x] Export CSV (`Export.lua`) ; la fenêtre viendra avec l'interface
- [x] Diagnostic `/blf check` et journal interne (`Diagnostics.lua`)
- [x] Éléments d'interface réutilisables (`UI/Widgets.lua`)
- [x] Fenêtre et onglets : Aperçu, Rangs, Champs de bataille, Historique, VH, Personnages (`UI/`) ; *remplacés le 2026-12-10 par la refonte*
- [x] Refonte (2026-12-10) : panneau accroché à l'onglet JcJ, trois onglets (Résumé, Statistiques, Personnages), gabarits du jeu, options en trois parties, données en version 2
- [x] Compteur, bouton de minicarte, bouton JcJ, menu des add-ons (`UI/Counter.lua`, `UI/Buttons.lua`)
- [x] Alerte de tag, alerte de plafond (`UI/Alerts.lua`) ; la ligne de fin de match est dans `Matches.lua`
- [x] Options (`UI/Options.lua`) et raccourci clavier (`Bindings.xml`)
- [x] Commandes (`Slash.lua`)
- [x] Relecture complète pour les valeurs secrètes : appels à l'API relus, arguments des événements vérifiés, et une séance complète (file, match, chaque fenêtre, chaque commande, sauvegarde) pour chaque type de valeur cachée, puis toutes à la fois (`tests/test_secret.lua`)
- [x] Tests de performance avec 3 000 et 5 000 matchs (`tests/test_perf.lua`)
- [x] Documentation (`README.md`, `CHANGELOG.md`, `docs/`), `CLAUDE.md`, zip (`tools/build.sh`), rapport final

---

## 1.1 : prochaine version

Toujours en premier : **corriger ce que les tests en jeu de la 1.0.0 auront révélé** (voir « À vérifier en jeu » et la sortie de `/blf check` que l'utilisateur aura collée).

Puis, par ordre de priorité :

1. **Statistiques dans la fenêtre JcJ de Blizzard.** Au survol d'un BG dans la liste du jeu, une infobulle avec ses points de rang, son temps de tag, sa durée moyenne et ton taux de victoire.
2. **Objectif de rang pour la saison.** Le joueur choisit un rang ; l'add-on estime semaine par semaine s'il peut l'atteindre, d'après le plafond de chaque semaine et ses points par heure. Le plafond montait d'un rang par semaine (rang 6 en semaine 2 jusqu'au rang 9 en semaine 5), mais il a monté de deux rangs en semaine 6 (rang 11, 16 600 points : capture de l'onglet JcJ de l'utilisateur) : il faut d'abord comprendre sa règle avec les données `weeks`.
3. **Appel aux armes de la semaine suivante**, si le calendrier l'affiche déjà.
4. **Bilan de séance et bilan de la semaine.** À la déconnexion ou à la demande : matchs, victoires, points, honneur, VH, temps de jeu. Au moment de la réinitialisation hebdomadaire : le bilan de la semaine écoulée.
5. **Bouton pour publier un bilan** (fin de match, séance ou semaine) dans la discussion de guilde ou de groupe, hors instance. À vérifier : envoi de messages de discussion autorisé ou non pendant un BG sur Forever.
6. **Capture d'écran du tableau des scores** à la fin du match, en option (`Screenshot()`, à vérifier).
7. **Place du joueur dans le tableau des scores** : son classement parmi les joueurs du match en VH, coups fatals, dégâts et soins. Il faut lire tout le tableau après le match (`C_PvP.GetScoreInfo(i)` pour chaque joueur, à vérifier).
8. **Suivi de l'honneur** : honneur total, plafond de 25 000 (d'après RankBar), matchs nécessaires dans chaque BG pour l'atteindre. Trouver d'abord l'API qui donne l'honneur total sur Forever.
9. **« Qui m'a tué »** : lire le récapitulatif de mort de Blizzard après chaque mort, comme BattleRecap (pas de soins ni de contrôles dans ce récapitulatif). « Qui j'ai tué » reste impossible sans journal de combat.
10. **Archivage** : au-delà de 5 000 matchs, résumer les plus anciens par semaine et par BG au lieu de les supprimer, pour garder les statistiques de saison.
11. ~~Fenêtre redimensionnable.~~ *Abandonné le 2026-12-10 : le panneau de la refonte a une taille fixe, celle de la fenêtre du personnage.*
12. **Lanceur LibDataBroker**, seulement si des joueurs le demandent (il faudrait une petite bibliothèque, contraire à la règle actuelle : décision à prendre avec l'utilisateur).

---

## 1.2

- **Score final du match** (drapeaux capturés, ressources) lu dans les widgets de l'interface (`C_UIWidgetManager`) à la fin du match.
- **Carte de chaleur du temps de tag** par jour de la semaine et par heure, et un temps de tag estimé selon l'heure.
- **Taux de victoire en solo et en groupe**, et selon l'heure.
- Autres statistiques selon ce que les joueurs demanderont.

---

## 2.0 : partage automatique entre joueurs

But : enrichir les statistiques (points par BG, temps de tag, durées) avec celles des autres joueurs, sans copier-coller de code.

- **Canaux** : guilde, groupe ou raid, amis Battle.net (le seul moyen d'aller de la Horde à l'Alliance, via `C_BattleNet.SendGameData` : à vérifier sur Forever). Jamais dans une instance : on reprend 5 s après la sortie.
- **Canal personnalisé** : refusé aujourd'hui. Comme Overlord, essayer un petit message toutes les 5 minutes et détecter le refus avec `CHAT_MSG_CHANNEL_NOTICE` (`NOT_ALLOWED_IN_CHANNEL`, sans compter `THROTTLED`). S'il est rouvert un jour, l'add-on l'utilise tout seul, et le partage avec toute la faction devient simple.
- **Protocole** : chaque client annonce un résumé de ce qu'il connaît (identifiant de contributeur et date de sa dernière contribution) ; les autres demandent seulement ce qui leur manque. Messages découpés en morceaux de 255 octets au plus, débit limité (environ un message de guilde toutes les 12 s par joueur, rafale de 3), messages perdus possibles sans erreur.
- **Mêmes règles que les codes de partage** : contributeur anonyme, un nouvel envoi remplace le précédent (rien n'est compté deux fois), contrôles de plausibilité, possibilité de ne pas partager.
- **Classement de la semaine dans la guilde** (points de rang, VH, matchs).
- **Relais par chuchotements** à la manière d'Overlord, seulement si beaucoup de joueurs utilisent l'add-on.
- **À tester d'abord** : un message d'add-on dans le BG une fois le match terminé. Si ça passe, chaque fin de match devient un moment d'échange avec tous les joueurs du BG qui ont l'add-on.

---

## Plus tard ou à étudier

- **Outils pendant le match** (minuteurs des bases, porteur du drapeau) : le jeu cache beaucoup d'informations pendant un match. À essayer quand on saura ce qui reste lisible.
- **Application ou site compagnon** qui lit l'export pour des graphiques plus riches.
- **JcJ en monde ouvert** : Overlord le fait déjà. Le compléter (par exemple en lui laissant les VH du monde ouvert) plutôt que lui faire concurrence.

---

## À vérifier en jeu

*À compléter par chaque agent. L'utilisateur coche après ses tests, et colle la sortie de `/blf check`.*

- [ ] L'icône de l'add-on s'affiche dans la liste des add-ons.
- [ ] Le panneau, ses trois onglets et les gabarits du jeu (cadre, encarts, onglets du bas, menus) s'affichent correctement, à plusieurs échelles d'interface. `/blf check` (partie « [interface] ») dit quels gabarits sont utilisés. *Capture du 2026-12-10 : le cadre, le titre, la croix, les encarts et les onglets du bas s'affichent bien, en français, à une échelle.*
- [ ] Le fond marron (texture `UI-Character-Info-General-BG` de la fenêtre du personnage, étirée à la taille du panneau) ressemble au volet gauche de la fenêtre JcJ, et le texte reste lisible sur les encarts (ombre noire à 45 %). Même chose pour la fenêtre des codes de partage et celles de l'export et de `/blf check`. `/blf check` : ligne « art: ».
- [x] Place du panneau accroché : à droite de la colonne d'onglets (`CharacterFrameModeTabs`, 2 px à droite, hauts alignés), sans couvrir le panneau de HKF. Sans cette colonne, à droite de `PVPRankFrame` (68 px à droite, 30 px plus bas). Taille : 460 × 424 px. *Vu sur la capture du 2026-12-10 : bien placé ; la fenêtre du personnage fait environ 487 de haut, le panneau commence en haut de la colonne d'onglets et ses onglets du bas finissent au bas de cette fenêtre. Taille gardée.*
- [ ] Le panneau accroché se ferme quand on change d'onglet ou qu'on ferme la fenêtre du personnage, et Échap ouvre ensuite le menu du jeu (le panneau est vraiment caché, pas seulement invisible).
- [ ] Les menus du jeu s'ouvrent et prennent le choix : menus déroulants de l'onglet Statistiques (`WowStyle1DropdownTemplate`), clic droit sur une ligne de « Où jouer » et sur un personnage (`MenuUtil.CreateContextMenu`).
- [ ] Les insignes de faction (`Interface\TargetingFrame\UI-PVP-Alliance` et `-Horde`) s'affichent bien dans le Résumé et l'onglet Personnages.
- [ ] Les noms des jours (« mer. 16/12 » dans l'infobulle du plafond) sont justes : ils viennent du texte `WEEKDAYS` de l'add-on et de `date("*t").wday`.
- [x] Pour la refonte : les gabarits `ButtonFrameTemplate`, `InsetFrameTemplate`, `PanelTabButtonTemplate`, `UIDropDownMenuTemplate` et `WowStyle1DropdownTemplate` existent sur Forever (vérifié par l'utilisateur le 2026-12-09, avec `C_XMLUtil.GetTemplateInfo` dans une ligne `/run`).
- [ ] API de file : `GetMaxBattlefieldID`, valeurs renvoyées par `GetBattlefieldStatus`, unité de `GetBattlefieldTimeWaited` (millisecondes ?), `GetBattlefieldEstimatedWaitTime`, `GetBattlefieldPortExpiration`, fréquence de `UPDATE_BATTLEFIELD_STATUS`.
- [ ] Durée de l'invitation à entrer dans le BG.
- [ ] `FlashClientIcon` fait bien clignoter l'icône du jeu.
- [ ] Le son de l'alerte joue sur le canal « Master », et en arrière-plan quand l'option du jeu est activée.
- [ ] Champs du tableau des scores : `damageDone`, `healingDone`, `honorableKills`.
- [ ] `PVP_MATCH_ACTIVE` existe (ouverture des portes).
- [x] Les points de rang restent lisibles à la fin du match (pas de valeur secrète) : RPF les a lus à la fin de ses 46 matchs.
- [x] Appel aux armes, champ `isHoliday` de la liste des BG : le jeu l'a rempli pour les Îles des Sombrelances (18 matchs, du 20 au 22 novembre et le 8 décembre), jamais pour le Goulet (28 matchs, trouvé seulement dans le calendrier). Source : matchs RPF de l'utilisateur.
- [ ] Dates exactes de début et de fin de chaque appel aux armes. D'après les matchs RPF, il change en cours de semaine : Goulet le 15 novembre, Îles du 20 au 22 novembre, Goulet du 5 au 7 décembre, Îles le 8 décembre.
- [x] Points mesurés (46 matchs RPF, du 15 novembre au 8 décembre) : Goulet 150 / 35 pendant l'appel aux armes et 25 pour une défaite hors appel ; Bassin d'Arathi 100 pour une victoire ; Îles 150 / 35 pendant l'appel aux armes ; Vallée d'Alterac **0 point**, gagnée ou perdue (27 matchs).
- [ ] Points encore jamais mesurés : victoire au Goulet hors appel aux armes, défaite au Bassin d'Arathi, Îles hors appel aux armes, Vallée d'Alterac pendant son appel aux armes.
- [ ] Le niveau du personnage change-t-il les points ? Un seul indice : une victoire au Goulet pendant l'appel aux armes a donné 150 points au niveau 47 comme au niveau 59.
- [x] Plafond de chaque semaine : rang 6 en semaine 2, 7 en semaine 3, 8 en semaine 4, 9 en semaine 5, avec les totaux de la table des rangs (données RPF). *Mais en semaine 6 (à partir du 2026-12-09), le plafond est au rang 11 (16 600 points), deux rangs de plus d'un coup (+4 450 points depuis le total du rang 9) : capture de l'onglet JcJ de l'utilisateur. L'hypothèse « un rang de plus par semaine » ne tient plus. L'add-on lit le plafond dans le jeu, il n'est donc pas touché.*
- [ ] Le plafond est-il le même pour tous les personnages ?
- [ ] L'identifiant d'un BG dans la liste du jeu (`mapID`) est-il le même que celui de l'instance ? Les identifiants d'instance sont connus (Goulet 489, Bassin d'Arathi 529, Îles 2997, Alterac 30 : données RPF) ; ceux de la liste, non. `/blf check` montre les deux.
- [x] Reprise des données à partir des vrais fichiers de HKF et de RPF (essai de l'utilisateur le 2026-12-08 : bons nombres, mais matchs RPF en attente, corrigé).
- [ ] Avec la version corrigée, à la première connexion : le message « Matchs de Rank Points Forever rattachés à leur personnage : 45. » s'affiche (si HKF est encore activé ; sinon après une connexion du personnage banque), et l'onglet Personnages n'a plus de ligne « Prénom (RPF) ».
- [ ] Bouton de minicarte (forme et taille de la minicarte de Forever, textures `MiniMap-TrackingBorder` et `UI-Minimap-Background`) et menu des add-ons (`AddonCompartmentFunc`).
- [x] Les cadres `PVPRankFrame` et `CharacterFrameModeTabs` existent toujours sous ces noms. *Vu dans le code du jeu (`PVPRankFrame.xml` et `CharacterFrame.xml`, branche `forever`) et sur la capture du 2026-12-10.*
- [ ] Place du bouton : sous la colonne d'onglets de la fenêtre du personnage (centré, 4 px plus bas), depuis la refonte. Il ne doit couvrir ni les onglets ni le panneau de HKF (en bas à gauche de la fenêtre JcJ). Sinon, Maj + glisser le déplace, et la position est gardée (l'ancienne position est effacée par la migration).
- [ ] Les quatre sons de l'alerte de tag existent (`SOUNDKIT` : `PVP_THROUGH_QUEUE` 8459, `READY_CHECK` 8960, `RAID_WARNING` 8959, `ALARM_CLOCK_WARNING_3` 12889) et s'entendent bien.
- [ ] Le compte à rebours de l'alerte de tag (police `Fonts\FRIZQT__.TTF` en taille 26) est lisible.
- [ ] Le texte du plafond atteint s'affiche au milieu de l'écran (`UIErrorsFrame`).
- [ ] La page d'options (catégorie « Battle Ledger Forever », trois parties) défile bien, et les fenêtres ouvertes depuis les options (export, codes de partage) passent bien devant.
- [ ] `/blf check` : la fenêtre s'ouvre avec tout le texte sélectionné, et Ctrl+C copie bien tout le texte.
- [ ] Les commandes `/blf` et `/battleledger` ne sont pas déjà prises par un autre add-on installé.
- [ ] Le raccourci clavier apparaît dans les raccourcis du jeu, sous « Battle Ledger Forever ».
- [ ] Aucune erreur Lua pendant une séance complète (`/console scriptErrors 1` pour les voir).
- [ ] Pour la 2.0 : un message d'add-on dans le BG après la fin du match est-il accepté ?

---

## Décisions

*Chaque décision avec sa date et sa raison. Les agents ajoutent les leurs à la suite.*

- **2026-12-08 : un add-on séparé de HKF.** HKF reste léger et maintenu à part ; Battle Ledger Forever peut être installé en même temps et reprend ses données.
- **2026-12-08 : Battle Ledger Forever remplace Rank Points Forever.** RPF n'a jamais été publié. L'utilisateur n'a que la version 1.1.0 : son format est celui à importer, et les deux changements de la 1.1.1, dont le code est perdu, sont refaits.
- **2026-12-08 : pas de partage automatique en 1.0, mais un code de partage.** Les canaux personnalisés refusent les messages d'add-on ; un canal ne réunit déjà qu'une faction, donc « partager seulement dans sa faction » n'aide pas. Le partage automatique viendra en 2.0, quand la 1.0 aura montré que les données enregistrées sont fiables.
- **2026-12-08 : aucune bibliothèque**, comme HKF : rien à installer, pas de conflit de versions.
- **2026-12-08 : le nom est « Battle Ledger Forever ».** « PvP Forever » ressemblait trop à OpenPvPForever ; « Battlemaster » et « War Room » étaient déjà pris.
- **2026-12-08 : des valeurs de départ intégrées**, pour que rien n'affiche « ? » au premier lancement (RankBar affiche « ? » tant qu'il n'a pas de mesure).
- **2026-12-08 : langues.** Code, README et CHANGELOG en anglais ; interface en anglais et en français ; `ROADMAP.md` et les échanges avec l'utilisateur en français.

- **2026-12-08 : commits au nom de LGentila, sans co-auteur** (demande de l'utilisateur). Auteur et committer : `LGentila`, avec l'adresse « noreply » de GitHub (`343023011+LGentila@users.noreply.github.com`) pour que GitHub attribue les commits au compte sans exposer d'adresse e-mail, le dépôt étant public. Pas de ligne `Co-Authored-By`, pas de signature. Le premier commit, déjà poussé, a été réécrit de cette façon.
- **2026-12-08 : textes anglais et français côte à côte dans `Locales.lua`** (`CLE = { anglais, français }`) : une traduction ne peut pas manquer. Un test vérifie aussi que chaque `L.CLE` du code existe, que les `%s`/`%d` sont les mêmes dans les deux langues, qu'aucun caractère au-delà de U+00FF ni `~` n'est utilisé, et la typographie française (espace avant `:`, `!`, `?`).
- **2026-12-08 : horloge de la simulation indépendante du fuseau de la machine** : `date()` et `time()` simulés travaillent en UTC (plus un décalage réglable), pour que les tests donnent le même résultat partout.
- **2026-12-08 : clé d'un BG trouvée aussi dans la liste du jeu.** Une file s'inscrit avec le nom du BG : sa clé est cherchée dans les noms déjà connus, puis dans la liste du jeu (son `mapID`), puis dans les valeurs intégrées. Quand le premier match apprend que l'identifiant de l'instance diffère du `mapID` de la liste, les files (et les éventuels matchs) rangés sous l'ancien identifiant passent sous la clé de l'instance. *Revu le 2026-12-08 : les valeurs intégrées passent avant la liste du jeu (voir plus bas).*
- **2026-12-08 : meilleur BG = un ensemble, comme `PickBest` de RPF.** Tous les BG à égalité avec le meilleur sont en vert ; aucun n'est en vert si tous se valent (l'aperçu le dit alors en toutes lettres).
- **2026-12-08 : les files terminées gardent la saison et l'appel aux armes**, pour que les filtres « saison » et « appel aux armes » de l'onglet Champs de bataille s'appliquent aussi aux temps de tag.
- **2026-12-08 : reprise automatique de chaque add-on la première fois que ses données sont trouvées**, pas seulement au tout premier lancement. Si RPF était désactivé au premier lancement, le message dit « active-le pour une session » : à la connexion suivante avec RPF activé, ses données sont reprises sans passer par les options. Ensuite, seulement avec le bouton des options.
- **2026-12-08 : doublons de la reprise.** Un match repris est un doublon s'il a le même prénom, le même BG, et une heure de fin **ou d'entrée** à moins de 5 s d'un match déjà là. Le prénom, parce que les matchs RPF pas encore rattachés n'ont que lui ; l'heure d'entrée, parce que RPF et Battle Ledger Forever enregistrent la fin d'un même match à quelques secondes d'écart (chacun attend le crédit des points à sa façon), alors que l'entrée est la même.
- **2026-12-08 : rattachement des matchs RPF par élimination.** Quand plusieurs personnages connus portent le prénom, la faction et le niveau du match écartent ceux qui ne peuvent pas l'avoir joué (un niveau ne descend jamais) ; s'il n'en reste qu'un, le match est à lui. Ce qui reste ambigu reste sous « Prénom (RPF) ». *Complété le 2026-12-08 : le nombre de VH départage aussi (voir plus bas).*
- **2026-12-08 : les anciennes clés de HKF (`Prénom-Royaume`, `Prénom`) sont reprises telles quelles** et fusionnées quand le personnage se connecte, comme le fait HKF.
- **2026-12-08 : les matchs rangés sous `name:<nom>`** (matchs repris dont le BG n'est pas dans la liste du jeu) passent sous l'identifiant d'instance dès que ce BG est joué une fois.
- **2026-12-08 : format des codes de partage** (décrit dans `docs/SHARE_CODE.md`) : nombres en base 36, champs séparés par `.` et `-`, somme de contrôle à la manière d'Adler-32 (additions seulement). Les valeurs de plusieurs joueurs se combinent pondérées par leur nombre de mesures : médiane pondérée pour les points et les temps de tag, moyenne pondérée pour les durées et l'honneur. Une avance d'horloge d'une heure au plus est acceptée. Les champs ajoutés plus tard à la fin d'un BG sont ignorés par cette version, pour qu'une 1.1 puisse en ajouter sans changer de format.
- **2026-12-08 : messages sans pluriel à accorder** (« valeurs : 3 ») : `string.format` de Lua 5.1 n'accepte pas les arguments numérotés, et « 1 values » serait faux.
- **2026-12-08 : interface dessinée à la main.** Onglets, menus, listes, barres et graphique sont faits de cadres simples et de textures de couleur, avec les seuls gabarits vérifiés sur Forever (`BackdropTemplate`, `UIPanelButtonTemplate`, `UICheckButtonTemplate`, `UIPanelScrollFrameTemplate`, `UIPanelCloseButton`). Les questions (supprimer un match, un personnage) passent par une petite fenêtre de l'add-on, pas par `StaticPopup`.
- **2026-12-08 : fenêtre de 680 x 520 px, onglets construits à la première ouverture**, seul l'onglet visible est rafraîchi, et les événements sont regroupés (0,3 s) : rien ne clignote, les listes gardent leur place. L'historique n'a que 20 lignes réutilisées, ce qui reste fluide avec 5 000 matchs.
- **2026-12-08 : onglet Personnages : clic droit sur une ligne** pour ignorer, suivre ou supprimer (avec confirmation). Des boutons sur chaque ligne auraient serré les neuf colonnes. Le personnage joué ne peut pas être supprimé (il serait recréé aussitôt), comme dans HKF.
- **2026-12-08 : bouton de la fenêtre JcJ à droite de la colonne d'onglets, en bas**, pour ne couvrir ni le panneau de HKF (en bas à gauche) ni celui de RPF (à droite des onglets, en haut) pendant la première session où les deux sont encore activés. Son infobulle reprend le panneau de RPF. Sur un autre cadre (`/blf attach`), il se place à droite de ce cadre.
- **2026-12-08 : compteur au milieu de l'écran par défaut** (un peu au-dessus du centre), désactivé par défaut comme dans HKF. Verrouillé, il laisse passer les clics. La ligne « séance » donne aussi l'honneur, comme le demande le cahier des charges.
- **2026-12-08 : alerte de tag** : quatre sons au choix, joués sur le canal « Master » ; le second son ne joue que si le compte à rebours a été vu au-dessus de 10 s (pas deux sons d'affilée après un `/reload`). Le cadre se ferme à l'entrée dans le BG, quand l'invitation est refusée ou expire, ou au bout de 3 minutes si l'expiration est illisible.
- **2026-12-08 : options ouvertes après le combat** si on les demande en combat (un seul message), comme HKF qui les refusait en combat. Ouverte depuis les options, la fenêtre principale passe devant elles le temps d'être affichée. *Depuis la refonte du 2026-12-10, ce sont les fenêtres d'export et des codes de partage, ouvertes depuis les options, qui passent devant (strate DIALOG).*
- **2026-12-08 : `/blf check` sans aucun nom de personnage ni caractère « | ».** Le texte est fait pour être collé dans un message public ; les personnages y sont comptés, jamais nommés. Le « | » est un caractère de code pour le jeu (couleurs, liens) : les séparateurs sont des « ; ». Le texte s'ouvre déjà sélectionné, prêt pour Ctrl+C.
- **2026-12-08 : journal interne de 200 lignes**, gardé dans les variables sauvegardées, sans nom de personnage : il donne le contexte d'un problème dans `/blf check`.
- **2026-12-08 : commandes.** `/blf forget` demande `/blf forget confirm`, parce que l'oubli des mesures ne s'annule pas. `/blf cta` accepte le numéro du BG dans la liste ou son nom, sans tenir compte des majuscules ni des accents, et `none` ou `auto`. `/blf log` montre les 10 derniers matchs par défaut, 50 au plus, pour ne pas noyer la discussion.
- **2026-12-08 : chaque texte défini sert.** Un test vérifie que chaque texte de `Locales.lua` est utilisé par le code ; huit textes restés sans usage ont été retirés.
- **2026-12-08 : pas de fichiers de données de l'utilisateur dans le kit** (`reference/SavedVariables/` ne contenait que son LISEZMOI). Les valeurs de départ viennent donc du cahier des charges : la mesure de RPF de novembre 2026 (150 points pour une victoire au Goulet pendant l'appel aux armes), l'estimation du forum (100 / 25 points, 150 / 35 pendant l'appel aux armes) et des estimations prudentes (5 min de tag, 20 min de match, 240 / 160 d'honneur). La reprise des données a été testée avec des fichiers HKF et RPF inventés (`tests/fixtures/`), écrits d'après les formats du cahier des charges et le code des deux add-ons. *Remplacé le 2026-12-08 : l'utilisateur a fourni ses fichiers (voir plus bas).*
- **2026-12-08 : le zip et le paquet CurseForge ont le même contenu** : le TOC, les fichiers Lua et `Bindings.xml`, dans un seul dossier `BattleLedgerForever/`. `tools/build.sh` lit la liste des fichiers dans le TOC et refuse de construire si un fichier manque ou si un fichier Lua n'est pas dans le TOC. `.pkgmeta` écarte aussi `README.md` et `CHANGELOG.md`, pour que les deux paquets soient identiques.
- **2026-12-08 : travail dans le dépôt `LGentila/battle-legder-forever`.** C'est le seul dépôt attaché à la session (le nom contient une faute de frappe : « legder »). Le code, la documentation et les liens utilisent le nom prévu, `battle-ledger-forever` : il suffit de renommer le dépôt sur GitHub (Settings, General, Repository name) pour que tout corresponde ; GitHub redirige automatiquement l'ancien nom. *Le 2026-12-08, l'utilisateur a dit oui, mais la session ne peut pas le faire : le proxy de GitHub de la session refuse les changements de réglages du dépôt. Fait depuis par l'utilisateur : le dépôt s'appelle `LGentila/battle-ledger-forever` (vu le 2026-12-10).*
- **2026-12-08 : un personnage qui a moins de VH dans toute sa vie que dans un match ne peut pas avoir joué ce match** (un total de VH ne descend jamais). C'est ce qui départage un combattant et un personnage banque du même prénom, le cas de l'utilisateur. Pour cela, un 0 de HKF est repris (avant, seul un nombre plus grand que 0 l'était), et le nombre de VH du personnage est enregistré dès qu'il est connu, avant le rattachement des matchs. À chaque connexion, les matchs en attente de tous les prénoms sont revus, pas seulement ceux du personnage connecté. Limite connue : si le jeu donnait un 0 provisoire à la toute première connexion d'un personnage, deux combattants du même prénom pourraient être confondus ; HKF se méfie de ce cas, mais rien ne montre qu'il arrive.
- **2026-12-08 : réparation des données de la première version.** Elle n'avait pas repris les 0 de HKF. À chaque chargement, tant que les données de HKF sont là, un nombre de VH manquant est repris de HKF ; un nombre déjà connu n'est jamais changé. Si HKF est désactivé, une connexion du personnage banque suffit.
- **2026-12-08 : deux messages pour les matchs RPF en attente** : « en attente de la première connexion de leur personnage » (aucun personnage connu n'a ce prénom) et « ne peut pas être distingué d'un autre du même prénom » (plusieurs personnages possibles). Ils sont dans le résumé de la reprise, l'aperçu, l'infobulle de l'onglet Personnages et `/blf check`.
- **2026-12-08 : valeurs de départ tirées des vrais matchs RPF de l'utilisateur** (46 matchs du 15 novembre au 8 décembre 2026, aucun nom gardé) : identifiants d'instance, points par BG, résultat et appel aux armes, et par BG la durée, le temps passé dans le BG et l'honneur médians. L'infobulle donne le nombre de matchs derrière chaque valeur. Ce qui n'a jamais été mesuré garde l'estimation du forum ; le temps de tag reste à 5 min, car RPF ne le mesurait pas. Les médianes ont été calculées par un script local jamais commité, puisqu'il lit les fichiers privés.
- **2026-12-08 : la Vallée d'Alterac vaut 0 point dans les valeurs de départ** (27 matchs à 0, gagnés ou perdus), avec une note dans l'infobulle. Pendant son appel aux armes, rien n'est mesuré : l'estimation du forum reste. Avec 0 point par match, « victoires pour le rang suivant » affiche un tiret.
- **2026-12-08 : pour un BG jamais joué, l'identifiant d'instance intégré passe avant celui de la liste du jeu.** La liste peut donner un autre identifiant (on ne sait pas encore), et les codes de partage ont besoin de la même clé chez tous les joueurs. Un BG déjà joué garde la clé apprise en jeu.
- **2026-12-08 : sans aucune mesure, le meilleur BG est celui dont les matchs sont les plus courts** (le Goulet), puisque les points de départ sont les mêmes partout. C'est la conséquence des durées réelles ; avant, aucun BG n'était en vert.
- **2026-12-08 : le Bassin d'Arathi est reconnu sous ses deux noms français** : « Bassin d'Arathi » dans le jeu (données RPF) et « Bassin Arathi » dans le cahier des charges.
- **2026-12-09 : maquettes avant code pour la refonte de l'interface** (demande de l'utilisateur). Elles sont sur une page de design, pas dans le dépôt : ce sont des propositions, pas des fichiers de l'add-on. Leur contenu est résumé dans la section « Refonte de l'interface ». Le code ne change qu'après sa réponse. Si la refonte est validée, elle remplace la décision « interface dessinée à la main » du 2026-12-08 : les gabarits du jeu d'abord, le dessin actuel en secours.
- **2026-12-09 : les gabarits de la refonte existent sur Forever** (ligne `/run` lancée en jeu par l'utilisateur) : la refonte prend donc le vrai style du jeu au lieu de l'imiter. Pour les menus, le système récent (`WowStyle1DropdownTemplate`) passe avant `UIDropDownMenuTemplate`, plus ancien.

- **2026-12-10 : la refonte validée est faite.** Elle remplace trois décisions du 2026-12-08 : « interface dessinée à la main », « fenêtre de 680 x 520 px » et « bouton de la fenêtre JcJ à droite de la colonne d'onglets ». Les gabarits du jeu d'abord, chacun dans un `pcall` après `C_XMLUtil.GetTemplateInfo`, et le dessin d'avant en secours ; `/blf check` dit lesquels sont utilisés. Les tests passent avec et sans les gabarits.
- **2026-12-10 : une seule fenêtre, deux places.** Accrochée à l'onglet JcJ, elle a `PVPRankFrame` pour parent (même strate, 50 niveaux au-dessus) et se place à droite de `CharacterFrameModeTabs`, comme le panneau de RPF. Ailleurs, elle est seule (strate HIGH, déplaçable, position gardée). Taille fixe de 460 × 424 px, la hauteur supposée de la fenêtre du personnage : à régler d'après une capture. Accrochée, elle ne se déplace pas.
- **2026-12-10 : ouverture avec l'onglet JcJ, réglage `window.withPvP`, activé par défaut.** Fermer le panneau à la main à côté de l'onglet JcJ (croix, bouton JcJ, `/blf`, raccourci) décoche le réglage ; l'ouvrir à la main au même endroit le recoche. Échap ne change rien, parce qu'on l'utilise par réflexe pour tout fermer. La case des options fait la même chose et s'applique tout de suite. Raison : le panneau s'ouvre comme celui de RPF, sans s'imposer à qui l'a fermé.
- **2026-12-10 : le panneau accroché est caché explicitement quand l'onglet JcJ se ferme.** Sinon il compterait encore comme affiché (il est dans `UISpecialFrames`), et Échap le fermerait au lieu d'ouvrir le menu du jeu.
- **2026-12-10 : le bouton JcJ passe sous la colonne d'onglets** (centré, 4 px plus bas), parce que la place à droite des onglets est maintenant celle du panneau. Il ouvre et ferme le panneau. Il reste, avec sa case dans les options, pour rouvrir le panneau après l'avoir fermé. Son ancienne position gardée est effacée par la migration.
- **2026-12-10 : `/blf attach` déplace aussi le panneau** sur le cadre choisi (à sa droite), pas seulement le bouton : si la fenêtre JcJ de Forever change de nom, les deux doivent la suivre.
- **2026-12-10 : pas de `UIDropDownMenuTemplate`**, même s'il existe sur Forever. Il passe par des fonctions globales du jeu (`UIDropDownMenu_*`) et peut « contaminer » (taint) l'interface protégée. Le système de menus récent (`WowStyle1DropdownTemplate`, `MenuUtil.CreateContextMenu`) suffit. S'il manque : un bouton qui fait défiler les choix, et le petit menu de l'add-on.
- **2026-12-10 : les temps de tag de l'onglet Statistiques sont toujours ceux de la faction jouée** (filtre `tagFaction`), parce qu'ils changent beaucoup d'une faction à l'autre. Les filtres faction, appel aux armes et BG de l'ancien onglet BG ne sont plus à l'écran (l'appel aux armes est dans l'infobulle de chaque ligne) ; le moteur les garde.
- **2026-12-10 : données en version 2.** La migration ne touche que les réglages : l'onglet ouvert (BG devient Statistiques, Personnages reste, le reste devient Résumé), les filtres et réglages des onglets retirés, un tri des personnages sur une colonne disparue (retour au rang), l'ancienne position du bouton JcJ. Les matchs, files, semaines, personnages et jours de VH ne bougent pas. Chaque étape vérifie ce qu'elle lit.
- **2026-12-10 : la liste des matchs n'est plus dans la fenêtre** (validé) : matchs du jour dans l'infobulle « Aujourd'hui », derniers matchs avec `/blf log`, tous dans l'export. La suppression d'un match disparaît avec l'onglet Historique ; `Stats.History` est retiré, `Stats.TodayMatches` sert l'infobulle. « Oublier les mesures » reste dans les options et `/blf forget`.
- **2026-12-10 : le texte de bienvenue prend la place du rang et du plafond** la première fois, pour que le Résumé tienne sans défilement ; « Compris » le ferme pour de bon. Le sous-titre, la note sous le cadre et les infobulles des onglets des maquettes ne sont pas repris : ils répétaient ce qu'on voit.
- **2026-12-10 : « Valeurs cachées par le jeu » dans la barre d'état**, et pas « En combat » comme sur la maquette : le jeu cache aussi des valeurs en BG, hors combat.
- **2026-12-10 : tournures neutres en français** pour les phrases à nombres : « Goulet : environ 29 matchs, soit 12 h 35 de jeu », « Dernier match : Goulet, victoire, +150 points, il y a 25 min », « 3 V » pour une série, « (ignoré) » après un nom de personnage. Le nombre de joueurs de la communauté devient « Codes de la communauté : 2 » (un code par joueur), et la source d'une valeur « (mesures : 5, joueurs : 1) », pour ne jamais écrire « 1 joueurs ».
- **2026-12-10 : noms des jours dans les textes de l'add-on** (`WEEKDAYS`), parce que `date()` les donne en anglais même avec un jeu en français. La dernière connexion d'un personnage a sa date complète (`DATE_DAY_YEAR`).
- **2026-12-10 : gardés dans les options même si la maquette ne les montrait pas** : la case du bouton JcJ, « Remettre les positions », « Relancer la reprise » et « Effacer les codes importés ». Ce sont des réglages rares, mais sans eux il faudrait une commande, ou ce serait impossible.
- **2026-12-10 : la fenêtre des codes de partage et les fenêtres de texte (export, `/blf check`) prennent aussi le cadre du jeu** ; sa croix remplace leur bouton « Fermer ».
- **2026-12-10 : fond marron, celui de la fenêtre du personnage** (demande de l'utilisateur après la première capture du panneau : « Je n'aime pas le fond gris, j'aurais préféré marron comme l'interface jcj »). Le code de l'interface de Forever est public (branche `forever` du miroir `Gethe/wow-ui-source`). On y voit que la fenêtre JcJ (`PVPRankFrame`) n'a pas de fond à elle : le marron est celui de la fenêtre du personnage, la texture `UI-Character-Info-General-BG` sur son volet gauche et `UI-Character-Info-Stat-BG` sur le volet droit (`CharacterFrame.xml`). Les fenêtres de l'add-on (panneau, codes de partage, export, `/blf check`) prennent celle du volet gauche, la plus unie, étirée à leur taille, à la place de la roche grise de `ButtonFrameTemplate`. Les encarts gardent leur bordure, mais leur marbre gris devient une ombre noire à 45 % qui laisse voir le marron. Si le jeu n'a pas la texture (`C_Texture.GetAtlasInfo` ne la trouve pas), un marron uni (0,16 ; 0,11 ; 0,06), la couleur moyenne de ce volet sur la capture. `/blf check` dit ce qui est utilisé (ligne « art: »). Les petits cadres façon infobulle (alerte de tag, compteur, bouton JcJ, confirmation, menu de secours) restent noirs, comme les infobulles du jeu.
- **2026-12-10 : nom d'un BG jamais joué.** L'onglet Statistiques montrait « 2997 » au lieu de « Îles des Sombrelances » tant qu'aucun match n'y avait été joué. Le nom est maintenant connu aussi sous la clé à laquelle mène la liste du jeu.

---

## Questions pour l'utilisateur

*Les questions qu'un agent aurait posées, avec le choix fait en attendant. Réponses quand tu veux.*

- **Le marron te convient-il ?** J'ai pris la texture du volet gauche de la fenêtre du personnage (la plus unie). L'autre possible est celle du volet droit (`UI-Character-Info-Stat-BG`), plus claire en haut et qui fonce jusqu'au noir en bas. Une capture du panneau marron dira s'il faut l'éclaircir, le foncer ou changer de texture.
- **Taille et place du panneau** : vues sur ta capture du 2026-12-10 et gardées (460 × 424 px, collé à droite de la colonne d'onglets ; ses onglets du bas finissent au bas de la fenêtre du personnage). Si tu préfères un panneau aussi haut que la fenêtre du personnage, dis-le.
- **Fermer avec la croix arrête l'ouverture avec l'onglet JcJ.** C'est le choix fait (le panneau retient ta préférence, et le bouton JcJ ou `/blf` le rouvre). Si tu préfères que la croix le ferme seulement pour cette fois, dis-le.
- **Bouton JcJ** : je l'ai gardé (activé), sous la colonne d'onglets, pour rouvrir le panneau après l'avoir fermé. S'il te gêne, une case des options le masque.
- **Branche `main` et publication.** Le dépôt a deux branches de session : `claude/adoring-lamport-w4uq3b` (la branche par défaut, avec la 1.0.0 d'avant la refonte) et `claude/optimistic-meitner-8kzoug` (la même, plus la refonte). Veux-tu une branche `main` ? Il suffit de la créer à partir de la seconde, puis d'en faire la branche par défaut (Settings, Branches). En attendant, rien n'y touche. La publication sur CurseForge reste à faire par toi (textes prêts dans `docs/CURSEFORGE.md`).

---

## Limites du client (avec leurs sources)

- **Valeurs secrètes** : en combat, en instance et pour les unités ennemies en BG, le jeu peut renvoyer des valeurs illisibles. Source : notes de la communauté sur l'API de Forever (ForeverPlusPlus, `docs/forever-api.md`).
- **Pas de journal de combat** pour les add-ons ; `CombatLogGetCurrentEventInfo` a été retirée. Sources : ForeverPlusPlus ; pages de BattleRecap et de PvPHistory.
- **Tableau des scores caché pendant le match**, lisible après. Sources : mesures de RPF ; page de NemesisPvP.
- **Messages d'add-on refusés sur les canaux personnalisés** depuis le 4 novembre 2026, et rien d'envoyé ni de lu dans les instances. Source : code d'Overlord (`SyncGuild.lua`, `Sync.lua`), encore valable le 7 décembre 2026.
- **Débit des messages** : environ un message de guilde toutes les 12 s par joueur, 255 octets par message, messages parfois perdus sans erreur. Source : code d'Overlord.
- **Messages d'add-on bloqués pendant les BG.** Source : page de RankBar.
- **Fonctions protégées** : impossible d'entrer dans le BG à la place du joueur. Source : page de Capped.
- **Royaume vide** depuis le correctif du 20 novembre 2026 ; les personnages sont identifiés par prénom et nom de famille. Source : HKF 2.0.2.
- **Appel aux armes pas toujours dans la liste des BG** : `isHoliday` est rempli pour les Îles des Sombrelances, jamais pour le Goulet ; le calendrier donne les deux. Source : matchs RPF de l'utilisateur, novembre et décembre 2026.
- **Points de rang crédités d'un coup à la fin du match.** Source : mesures de RPF, novembre 2026, confirmées sur 46 matchs en décembre.

---

## Sources

- Code de l'interface de Forever (miroir public, branche `forever`) : <https://github.com/Gethe/wow-ui-source/tree/forever>. Fichiers lisibles un par un à `https://raw.githubusercontent.com/Gethe/wow-ui-source/forever/<chemin>`, par exemple `Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PVPRankFrame.xml` (fenêtre JcJ), `.../Camelot/CharacterFrame.xml` (fenêtre du personnage), `Interface/AddOns/Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.xml` (gabarits des fenêtres) et `Interface/AddOns/Blizzard_APIDocumentationGenerated/` (documentation de l'API). Lien trouvé sur la page du patch 1.60.1 du wiki : <https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes>.
- Notes sur l'API de Forever : <https://github.com/xIGBClutchIx/ForeverPlusPlus/blob/main/docs/forever-api.md>
- Code d'Overlord : <https://github.com/leliondoc/overlord-forever-addon>
- Concurrents : [Capped](https://www.curseforge.com/wow/addons/capped), [RankBar](https://www.curseforge.com/wow/addons/rankbar), [Rank Command](https://www.curseforge.com/wow/addons/rank-command), [NemesisPvP](https://www.curseforge.com/wow/addons/nemesispvp), [BattleRecap](https://www.curseforge.com/wow/addons/battlerecap), [PvPHistory](https://www.curseforge.com/wow/addons/wow-pvp-history), [Absolute Honor](https://www.curseforge.com/wow/addons/absolute-honor)
- Honorable Kills Forever : <https://github.com/LGentila/honorable-kills-forever>
- Rank Points Forever 1.1.0 : `reference/RankPointsForever-1.1.0/` (jamais publié)
