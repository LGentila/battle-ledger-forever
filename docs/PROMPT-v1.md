# Battle Ledger Forever 1.0.0 : cahier des charges pour l'agent de développement

Ce document est ton cahier des charges complet. Lis-le en entier avant d'écrire la moindre ligne de code, puis lis le code des deux add-ons fournis dans `reference/`.

Il s'adresse à un agent IA qui développe seul, d'une traite, sans pouvoir poser de questions à l'utilisateur pendant le travail.

---

## 0. Ta mission

Tu développes **Battle Ledger Forever**, un add-on JcJ tout-en-un pour **World of Warcraft Forever**, en version **1.0.0**, complète et prête à publier.

Tu travailles en une seule fois, sans t'arrêter pour poser des questions. Quand un choix se présente, tu tranches, tu notes le choix et sa raison dans `ROADMAP.md` (section « Décisions »), et tu continues.

À la fin, il doit exister :

1. l'add-on complet, dans le dépôt GitHub `LGentila/battle-ledger-forever` ;
2. des tests automatiques qui passent (Lua 5.1, API du jeu simulée) ;
3. la documentation : `README.md`, `CHANGELOG.md`, `docs/` ;
4. `ROADMAP.md`, en français : la trace de tout ce qui reste à faire (1.1, 1.2, 2.0, plus tard), de ce qu'il faut vérifier en jeu et des décisions prises ;
5. `CLAUDE.md` : ce que les prochains agents doivent savoir pour reprendre le projet ;
6. le zip `BattleLedgerForever-1.0.0.zip`, prêt à installer ;
7. un rapport final, en français, pour l'utilisateur.

Tu ne peux pas lancer le jeu. Tout ce qui dépend du vrai client doit donc être écrit de façon défensive (une fonction peut manquer ou renvoyer une valeur secrète), testé en simulation, et listé dans « À vérifier en jeu ».

Un fichier `ROADMAP.md` de départ est fourni avec ce prompt. Copie-le à la racine du dépôt et tiens-le à jour du début à la fin. Si ta session s'interrompt, un autre agent doit pouvoir reprendre le travail en lisant `CLAUDE.md` et `ROADMAP.md`.

---

## 1. Contexte

### 1.1 L'utilisateur

- Joueur français de WoW Forever, sur les serveurs européens. Il joue beaucoup en champs de bataille (BG).
- Il publie ses add-ons sur CurseForge. Son compte GitHub est `LGentila`.
- Il teste en jeu et te rapporte ce qu'il voit, mais il ne relit pas le code. Écris-lui en français, en le tutoyant, avec des phrases simples.
- Ses noms de personnages sont privés : n'en mets aucun dans le dépôt (code, tests, documentation, commits). Utilise des noms inventés dans les tests.

### 1.2 Les deux add-ons existants (dossier `reference/` du kit)

**Honorable Kills Forever (HKF) 2.1.0**

- Publié sur CurseForge. Dépôt : `LGentila/honorable-kills-forever`.
- Il affiche les victoires honorables (VH) : total, aujourd'hui, hier et total du compte. On les voit sur un petit panneau de la fenêtre JcJ et sur un compteur à l'écran.
- Il enregistre les VH de chaque personnage jour par jour, sans les afficher pour l'instant.
- Ses options sont dans le menu AddOns du jeu (Settings API). On peut y ignorer ou supprimer des personnages.
- **HKF reste un add-on séparé, maintenu à part. Ne le modifie pas.** Battle Ledger Forever doit fonctionner s'il est installé en même temps.

**Rank Points Forever (RPF) 1.1.0**

- Jamais publié : il n'est installé que chez l'utilisateur.
- Il affiche un panneau à côté de l'onglet JcJ, avec pour chaque BG :
  - les points de rang d'une victoire et d'une défaite (mesurés, sinon estimés) ;
  - le nombre de parties pour le rang suivant ;
  - le meilleur BG en vert et l'appel aux armes marqué d'une étoile ;
  - une ligne pour le plafond de la semaine.
- Il enregistre chaque BG joué, et `/rpf export` copie tout en CSV.
- **Battle Ledger Forever le remplace entièrement** et reprend ses données.
- Une version 1.1.1 a existé, mais son code est perdu. Ses deux changements sont à refaire (voir §4.3).

Ces deux codes contiennent des solutions déjà testées dans le vrai jeu : valeurs secrètes, calendrier, placement sur la fenêtre JcJ, options, historique par jour. Réutilise-les (copie, puis adapte) plutôt que de réinventer.

### 1.3 Les concurrents (CurseForge, décembre 2026)

| Add-on | Ce qu'il fait |
| --- | --- |
| **Capped** (≈ 1 500 téléchargements) | Apprend les points d'une victoire et d'une défaite, donne les scénarios jusqu'au rang suivant (« 3 victoires » ou « 2 victoires + 4 défaites »), suit le plafond de la semaine et indique le meilleur BG en points par heure. Garde le tableau des scores de chaque match, prévient de vive voix quand le BG tag, affiche un classement des joueurs de Capped. |
| **RankBar** (≈ 1 100) | Apprend les points de chaque BG (affiche « ? » tant qu'il n'a pas de mesure), repère l'appel aux armes, calcule les parties et les heures jusqu'à un rang visé, et les parties jusqu'au plafond de 25 000 d'honneur. Compte les VH en monde ouvert et en BG, jour par jour. Partage le profil du joueur avec sa guilde, mais s'arrête pendant les BG. |
| **Rank Command** | Montre quels personnages ont atteint le plafond de la semaine. |
| **NemesisPvP**, **BattleRecap** | Résumé de fin de match avec les dégâts et les soins. BattleRecap lit le récapitulatif de mort de Blizzard (« qui m'a tué »). |
| **PvPHistory** | Historique des matchs avec leur durée. |
| **Absolute Honor** | Honneur et VH en BG, en monde ouvert et en arène. |
| **Overlord** | JcJ en monde ouvert, avec partage entre joueurs à l'échelle de la faction. |

**Ce qui distingue Battle Ledger Forever.** D'après leurs pages, aucun ne fait les choses suivantes :

- mesurer le **temps de tag** (l'attente en file jusqu'à l'invitation) et en tenir compte dans les points par heure ;
- donner la **durée moyenne des matchs** de chaque BG ;
- **mettre en commun les mesures entre joueurs** (ici par code de partage) : les autres partagent des profils, pas les points appris par BG ;
- tout réunir dans **un seul add-on**, avec **tous les personnages** du compte, et reprendre les données des joueurs de HKF et de RPF ;
- afficher des **valeurs utiles dès la première connexion**, sans « ? ».

---

## 2. Identité de l'add-on

| Élément | Valeur |
| --- | --- |
| Nom affiché | Battle Ledger Forever (le même dans toutes les langues) |
| Dossier et fichier TOC | `BattleLedgerForever/BattleLedgerForever.toc` |
| Variables sauvegardées | `BattleLedgerForeverDB`, pour tout le compte (pas de variables par personnage) |
| Commandes | `/blf` et `/battleledger` |
| Interface | `16001` |
| Catégorie | `PvP`, en français `JcJ` |
| Version | `1.0.0` |
| Dépendances optionnelles | `## OptionalDeps: HonorableKillsForever, RankPointsForever` (pour la reprise des données, §5.16) |
| Bibliothèques | Aucune (ni Ace, ni LibStub, ni LibDBIcon), comme HKF |
| Icône | Une icône qui existait déjà dans le jeu d'origine, par exemple `Interface\Icons\INV_Misc_Book_09` (un livre, pour « registre »). Ajoute-la à « À vérifier en jeu ». |

Le TOC suit le modèle de ceux de HKF et RPF : `Notes` et `Notes-frFR`, `Category-frFR`, `IconTexture`, puis la liste des fichiers Lua dans l'ordre de chargement.

---

## 3. Le jeu : ce qu'il faut savoir sur WoW Forever

WoW Forever (nom de code interne « Camelot ») est sorti le 4 novembre 2026. Il reprend le contenu du jeu d'origine sur un **client moderne** : build 1.60.1, interface 16001 (16000 à 16999 = Forever). L'API est donc celle du jeu moderne, avec des restrictions supplémentaires. Les notes de la communauté sur cette API sont ici : <https://github.com/xIGBClutchIx/ForeverPlusPlus/blob/main/docs/forever-api.md>.

### 3.1 Les valeurs secrètes

- Le client peut renvoyer des **valeurs secrètes** à la place des vraies valeurs : en combat, dans les instances, pour les unités ennemies en BG, parfois même hors combat (le mana du joueur, par exemple).
- On les détecte avec `issecretvalue(v)` (et `canaccessvalue(v)`). **Une valeur secrète ne peut être ni comparée (même à `nil`), ni additionnée, ni formatée** : toute tentative lève une erreur.
- Règle absolue : vérifier avant d'utiliser. HKF et RPF ont les fonctions qu'il faut (`IsSecret`, `IsUsable`, `SafeCall`, `Number`, `PositiveNumber`). Reprends-les dans le noyau et utilise-les partout.
- Quand une valeur est illisible, garde la dernière valeur connue et réessaie plus tard (à `PLAYER_REGEN_ENABLED`, ou après le match). N'affiche jamais une erreur au joueur pour ça.

### 3.2 Ce que les add-ons ne peuvent pas faire

- **Pas de journal de combat** : `COMBAT_LOG_EVENT_UNFILTERED` ne se déclenche jamais pour les add-ons, et `CombatLogGetCurrentEventInfo` a été retirée. Impossible de savoir qui le joueur a tué.
- En revanche, le **récapitulatif de mort de Blizzard** est lisible (BattleRecap s'en sert). C'est prévu pour la 1.1, pas pour la 1.0.
- **Le tableau des scores est caché pendant le match** et lisible une fois le match terminé.
- **Les fonctions protégées** demandent un vrai clic du joueur : l'add-on ne peut pas entrer dans le BG à sa place, ni accepter l'invitation.
- **Les messages entre add-ons** sont très limités (voir §3.13). La v1 n'en envoie aucun.

### 3.3 Les personnages

- Depuis le correctif du 20 novembre 2026, `GetRealmName()` renvoie `""` sur Forever.
- Les personnages ont un prénom et un nom de famille : `UnitName("player")` renvoie le prénom puis le nom de famille. Un nom complet est unique dans une région.
- **Clé d'un personnage : `"Prénom Nom"`**, construite comme `MakeKey` dans HKF. HKF fusionne aussi les anciennes entrées d'un même personnage (`MergeOldEntries`, `IsCurrentCharacter`) : reprends ce code.

### 3.4 Le rang JcJ

- Le rang est le **renom de la faction majeure 2800** (comme dans l'onglet JcJ de Blizzard, `PVPRankFrame`).
- `C_MajorFactions.GetMajorFactionProgressionInfo(2800)` renvoie notamment :
  - `renownLevel` : le rang actuel ;
  - `renownReputationEarned` : les points gagnés dans ce rang ;
  - `renownLevelThreshold` : les points qu'il faut pour passer au rang suivant ;
  - `maxLevel` : le rang maximal ;
  - `weekNumber` : la semaine de la saison ;
  - `currentWeekProgressiveMaxLevel` : le **rang du plafond de la semaine**.
- `C_MajorFactions.GetTotalReputationForRenownLevel(2800, rang)` donne le total de points de la saison qui correspond à un rang.
- Total de la saison = total du rang actuel + points gagnés dans ce rang.
- **Le plafond de la semaine est un rang** : le total de la saison ne peut pas dépasser le total de ce rang avant la prochaine réinitialisation hebdomadaire. Les points gagnés au-delà sont perdus.
- Saison : `GetCurrentArenaSeason()`. Réinitialisation hebdomadaire : `C_DateAndTime.GetSecondsUntilWeeklyReset()`. RPF identifie une semaine par l'heure de la prochaine réinitialisation, arrondie à l'heure (`WeekKey`) : garde cette clé.
- Événements : `UPDATE_FACTION` (les points ont changé, très fréquent) et `MAJOR_FACTION_RENOWN_LEVEL_CHANGED` (nouveau rang).

**Table des rangs, lue dans le jeu par RPF en novembre 2026.** Coût de chaque rang : 750, puis 150 de plus à chaque rang jusqu'à 2 100 au rang 10, puis 2 350, 2 500, 2 650 et 3 000.

| Rang | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 | 14 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Coût | 750 | 900 | 1 050 | 1 200 | 1 350 | 1 500 | 1 650 | 1 800 | 1 950 | 2 100 | 2 350 | 2 500 | 2 650 | 3 000 |
| Total | 750 | 1 650 | 2 700 | 3 900 | 5 250 | 6 750 | 8 400 | 10 200 | 12 150 | 14 250 | 16 600 | 19 100 | 21 750 | 24 750 |

Lis toujours ces valeurs dans le jeu. La table ne sert que de secours si l'API ne répond pas.

**Plafond hebdomadaire.** Semaine 1 : rang 5 (5 250), déduit d'une capture de l'utilisateur. Semaine 2 : rang 6 (6 750), mesuré. Les données extraites du jeu trouvées en ligne disaient « rang 3 en semaine 1, rang 14 en semaine 10 » : la semaine 1 est fausse, mais un rang de plus chaque semaine à partir du rang 5 donne bien le rang 14 en semaine 10. C'est une hypothèse à vérifier : l'add-on lit le plafond dans le jeu et ne s'en sert que pour des projections.

### 3.5 Les points de rang par match

- Blizzard ne publie aucun barème, et l'écran de fin de BG n'affiche pas les points de rang.
- Estimations du forum (Goulet des Chanteguerres, novembre 2026) : **BG normal 100 en victoire, 25 en défaite ; appel aux armes 150 en victoire, 35 en défaite.**
- Mesuré par RPF chez l'utilisateur : **victoire au Goulet pendant l'appel aux armes = 150 points** (total 1 740 → 1 890).
- **Les points arrivent d'un coup à la fin du match** : 0 pendant le match, puis tout dans la seconde où il se termine. Ils sont lisibles en même temps que le tableau des scores, et rien n'arrive en plus à la sortie. RPF relit quand même après la sortie, avec un second essai 12 s plus tard : garde ces sécurités.
- Un rapport de bug du 14 novembre disait que la **Vallée d'Alterac** donnait 0 point. Rien n'est mesuré pour le Bassin Arathi, les Îles des Sombrelances, ni pour les défaites.
- On ne sait pas si le niveau du personnage change les points. Le personnage mesuré était niveau 47. Enregistre le niveau à chaque match.
- C'est pour ça que l'add-on **mesure** : il lit le total de la saison à l'entrée et à la fin du match, et remplace les estimations par ses mesures (médiane des 3 dernières).

### 3.6 L'appel aux armes (BG de la semaine)

- Chaque semaine, un BG rapporte plus de points : environ 150 au lieu de 100 en victoire.
- **Le jeu ne le signale pas dans la liste des BG** : le champ `isHoliday` de `C_PvP.GetBattlegroundInfo(i)` était vide dans les mesures de RPF. **Le calendrier est la seule source fiable** : c'est un événement de type `"HOLIDAY"` dont le titre contient le nom du BG, par exemple « Appel aux armes : goulet des Chanteguerres » (en anglais : « Call to Arms: Warsong Gulch »). La comparaison doit ignorer les majuscules.
- Le calendrier ne se charge qu'après `C_Calendar.OpenCalendar()` (à appeler à `PLAYER_LOGIN`), puis l'événement `CALENDAR_UPDATE_EVENT_LIST` arrive. Reprends `ScanCalendar` et `GetHoliday` de RPF, y compris le calcul du décalage de mois et le traitement des jours de début et de fin (`sequenceType` START et END, `startTime`, `endTime`).
- Garde quand même la lecture d'`isHoliday`, au cas où le jeu se mettrait à le remplir, et le réglage manuel (`/blf cta`).
- On ne sait pas encore si l'appel aux armes dure toute la semaine ou seulement le week-end : enregistre ses dates de début et de fin (§4.3).

### 3.7 Les champs de bataille

- Goulet des Chanteguerres (Warsong Gulch), Bassin Arathi (Arathi Basin), Îles des Sombrelances (Darkspear Islands, propre à Forever), Vallée d'Alterac (Alterac Valley, à partir du niveau 51).
- Ne code jamais leur liste en dur pour la logique : lis-la avec `GetNumBattlegroundTypes()` et `C_PvP.GetBattlegroundInfo(i)` (`name`, `mapID`, `isRandom`, `isTrainingGround`, `canEnter`, `isHoliday`), comme `GetBattlegrounds` dans RPF.
- **Clé d'un BG : l'identifiant de l'instance** (8e valeur de `GetInstanceInfo()` dans le BG), ou son nom si l'identifiant manque. Une table `bgNames` relie les clés aux noms, et `ResolveKey` (RPF) retrouve la clé d'un BG d'après son nom. Ces identifiants ne dépendent pas de la langue du client : c'est indispensable pour les codes de partage entre joueurs français et anglais.
- Attention : la liste du jeu donne un identifiant (`mapID` dans RPF) qui n'est peut-être pas celui de l'instance. RPF contourne le problème en retrouvant la clé par le nom une fois le BG joué. Pour qu'un BG jamais joué ait quand même la bonne clé, `Defaults.lua` relie le nom anglais et français de chaque BG à son identifiant d'instance quand il est connu, et `/blf check` affiche les deux identifiants pour qu'on les compare en jeu.
- Dans un BG : `GetInstanceInfo()` renvoie le type `"pvp"`, ou `C_PvP.IsBattleground()` renvoie vrai.
- Camp du joueur pendant le match : `GetBattlefieldArenaFaction()` (0 Horde, 1 Alliance), voir `MyTeamIndex` dans RPF.

### 3.8 Le déroulement d'un match (tel que RPF le gère)

1. **Entrée** (`PLAYER_ENTERING_WORLD` dans un BG) : `StartMatch` enregistre un instantané (total de la saison, rang, plafond, saison, semaine, niveau, faction, appel aux armes, VH du jour) dans `pending`, rangé dans les données du personnage. `pending` survit à un `/reload` ou à une reconnexion dans le même match.
2. **Fin du match** (`PVP_MATCH_COMPLETE(winner, duration)`, sinon `C_PvP.GetActiveMatchWinner()`) : `OnMatchComplete` déduit le résultat (victoire, défaite, égalité, inconnu), note la durée, lit la ligne du joueur dans le tableau des scores (`C_PvP.GetScoreInfoByPlayerGuid(UnitGUID("player"))` : `killingBlows`, `deaths`, `honorGained`), puis la relit 2 s et 8 s plus tard (`ScoreboardCheck`) pour noter quand les points arrivent.
3. **Sortie** (`PLAYER_ENTERING_WORLD` hors BG) : `Finalize`, 3 s plus tard, lit le total, calcule le gain, réessaie une fois après 12 s si rien n'est arrivé, puis enregistre le match (`AddMatch`). Un départ avant la fin donne le résultat `"left"`. Un gain négatif signale une nouvelle saison.
4. **Plafond** : si le plafond est atteint après le match, une partie des points a pu être perdue. Le match est marqué `capped` et n'est pas utilisé comme mesure (`IsLearnable`).

Cette logique a été testée en jeu : garde-la, et complète-la (temps de tag, dégâts, soins, correction tardive de l'appel aux armes…).

### 3.9 La file d'attente (API non vérifiées sur Forever)

Ces fonctions existent dans le client moderne. Leur comportement sur Forever n'a pas été vérifié :

- `GetMaxBattlefieldID()` : le nombre d'emplacements de file.
- `GetBattlefieldStatus(i)` : `status` (`"none"`, `"queued"`, `"confirm"`, `"active"`, `"error"`), `mapName`, puis d'autres valeurs (`teamSize`, `registeredMatch`, `suspendedQueue`, `queueType`, `gameType`, `role`, `asGroup`…).
- `GetBattlefieldTimeWaited(i)` : le temps déjà passé en file, en millisecondes.
- `GetBattlefieldEstimatedWaitTime(i)` : l'attente estimée par le jeu, en millisecondes.
- `GetBattlefieldPortExpiration(i)` : les secondes avant l'expiration de l'invitation.
- Événement `UPDATE_BATTLEFIELD_STATUS(index)`, qui peut arriver souvent.
- Peut-être `PVP_MATCH_ACTIVE` (ouverture des portes), à utiliser s'il existe.

Écris ce code pour qu'il continue de fonctionner si une fonction manque ou renvoie autre chose : dans ce cas, l'add-on mesure lui-même le temps entre l'entrée en file et l'invitation.

### 3.10 Les victoires honorables

- `GetPVPLifetimeStats()` : total depuis la création du personnage (première valeur seulement). Secours : `GetStatistic(588)`.
- `GetPVPSessionStats()` : VH du jour. `GetPVPYesterdayStats()` : VH d'hier. `GetPVPThisWeekStats()`, `GetPVPLastWeekStats()`.
- Événements : `PLAYER_PVP_KILLS_CHANGED`, et en secours `CHAT_MSG_COMBAT_HONOR_GAIN`.
- Le jour de jeu suit la réinitialisation quotidienne du serveur : reprends `GetDayKey` de HKF, qui nomme le jour d'après sa date en heure serveur.
- **VH faites pendant un match** = VH du jour à la sortie moins VH du jour à l'entrée (comme `KillsToday` dans RPF). Si la réinitialisation quotidienne tombe pendant le match, la différence est fausse : n'enregistre rien. Garde aussi le nombre de VH du tableau des scores, s'il est lisible (`honorableKills`).

### 3.11 L'honneur

- La v1 enregistre l'honneur de chaque match (`honorGained`, lu dans le tableau des scores après le match).
- RankBar parle d'un plafond de 25 000 d'honneur. Le suivi de l'honneur total et de ce plafond est prévu en 1.1. L'API qui donne l'honneur total sur Forever n'est pas vérifiée.

### 3.12 Le tableau des scores

- Lisible une fois le match fini. Mesuré par RPF : 67 VH, 9 coups fatals, 10 morts, 244 d'honneur sur un match.
- `C_PvP.GetScoreInfoByPlayerGuid` renvoie sans doute aussi `damageDone` et `healingDone` (les concurrents les affichent). Enregistre-les s'ils sont lisibles, sinon rien.

### 3.13 Les messages entre add-ons (pour information : la v1 n'en envoie pas)

- Les **canaux personnalisés refusent les messages d'add-on** depuis la sortie du jeu (refus `NOT_ALLOWED_IN_CHANNEL`). C'était toujours le cas le 7 décembre 2026, d'après le code de l'add-on Overlord. Un canal personnalisé ne réunit déjà que des joueurs d'une même faction : partager « seulement dans sa faction » n'y change rien.
- Restent la guilde, le groupe ou raid, le chuchotement et les amis Battle.net (le seul moyen d'aller de la Horde à l'Alliance), **en dehors des instances**. Dans un BG, le jeu bloque ces messages.
- Débit très faible : environ un message de guilde toutes les 12 s par joueur, 255 octets par message, et des messages parfois perdus sans erreur.
- Le partage automatique est prévu pour la 2.0 (voir `ROADMAP.md`). La v1 propose un **code de partage** à copier-coller (§5.17).

### 3.14 Pièges déjà rencontrés

- **La police du jeu dessine mal certains caractères** : RPF affichait le « ~ » surélevé. N'utilise ni symboles Unicode (étoiles, flèches, ≈, …), ni caractères inhabituels dans les textes du jeu. Pour les icônes, utilise des textures : RPF marque l'appel aux armes avec `|TInterface\TargetingFrame\UI-RaidTargetingIcon_1:0|t`. Les accents français s'affichent bien.
- **Gabarits d'interface** : HKF et RPF n'utilisent que `BackdropTemplate`, `UIPanelButtonTemplate`, `UICheckButtonTemplate` et `UIPanelScrollFrameTemplate`, et ils marchent en jeu. Les autres (onglets, cadres à bordure) n'ont pas été vérifiés sur Forever : crée-les dans un `pcall` avec une solution de repli, ou construis tes propres onglets avec des boutons.
- **La fenêtre JcJ de Forever** est `PVPRankFrame` (onglet JcJ de la fenêtre du personnage). La colonne d'onglets à droite de cette fenêtre est `CharacterFrameModeTabs`. Ces cadres peuvent ne pas exister au chargement : HKF et RPF les cherchent régulièrement jusqu'à les trouver (`WatchForTarget`), puis s'accrochent à leur `OnShow` avec `HookScript`. Ne touche jamais aux cadres protégés.
- **Événements fréquents** : `UPDATE_FACTION` et `UPDATE_BATTLEFIELD_STATUS` arrivent souvent. Regroupe les rafraîchissements (0,2 à 0,5 s) au lieu de tout recalculer à chaque fois.
- **`PLAYER_ENTERING_WORLD`** arrive à chaque écran de chargement (entrée et sortie de BG, `/reload`, connexion) : distingue ces cas comme RPF (`isInitialLogin`, `isReloadingUi`).
- **Options** : `Settings.RegisterCanvasLayoutCategory` + `Settings.RegisterAddOnCategory` fonctionne (HKF).
- **Variables sauvegardées** : elles ne sont écrites qu'à la déconnexion ou au `/reload`. Garde-les compactes : plusieurs Mo ralentissent la connexion.

---

## 4. Reprendre l'existant

### 4.1 Ce qu'il faut reprendre de RPF 1.1.0

| Fonction | Rôle |
| --- | --- |
| `IsSecret`, `IsUsable`, `SafeCall`, `Number`, `PositiveNumber`, `FormatNumber`, `FormatTime` | Fonctions utilitaires |
| `WeekKey`, `SecondsUntilReset` | Clé de la semaine, temps avant la réinitialisation |
| `GetRankState`, `TotalForRank` | Rang, points, total de la saison, plafond |
| `ResolveKey`, `GetBattlegrounds`, `GetInstance`, `InBattleground`, `MyTeamIndex` | Champs de bataille |
| `ScanCalendar`, `GetHoliday`, `GameFlags`, `RecordWeek` | Appel aux armes et données de la semaine |
| `IsLearnable`, `BuildMeasures`, `GetGain`, `MatchesNeeded`, `IsBetter`, `PickBest` | Mesures et choix du meilleur BG |
| `StartMatch`, `OnMatchComplete`, `ReadScoreboard`, `ScoreboardCheck`, `Finalize`, `ScheduleFinalize`, `AddMatch`, `OnEnteringWorld` | Cycle de vie d'un match |
| `BuildExport`, `CreateExportFrame` | Export CSV dans une fenêtre où tout le texte est déjà sélectionné |
| `Attach`, `FindTarget`, `WatchForTarget`, `ApplyPosition` | Accroche à la fenêtre JcJ |

Délais à garder : `FINALIZE_DELAY = 3`, `RETRY_DELAY = 12`, `SCOREBOARD_CHECKS = {2, 8}`, `SAME_MATCH_DELAY = 3600`, médiane des `MAX_SAMPLES = 3` dernières mesures.

Une amélioration à faire : quand le gain est négatif (nouvelle saison), RPF ne garde pas le match. Battle Ledger Forever le garde, sans gain, marqué `seasonReset = true`, pour ne pas perdre la durée, le temps de tag ni l'honneur.

### 4.2 Le format des données de RPF 1.1.0 (à importer)

```lua
RankPointsForeverDB = {
  version = 2,
  matches = {            -- chaque BG, du plus ancien au plus récent (5 000 au plus)
    { time, start, week, season, seasonWeek,
      char,              -- numéro du personnage (voir characters)
      level, faction, bg, key, map,
      result,            -- "win" | "loss" | "draw" | "left" | "unknown"
      cta, ctaBG, ctaSource, flags,   -- ctaSource : "game" | "calendar" | "manual"
      gain, gainInMatch, gainAtEnd, creditDelay,
      before, after, rankBefore, rankAfter, capRank, capTotal, capped,
      duration, inBG, hk, kb, deaths, honor, build },
    -- les matchs repris de la version 1 n'ont que : time, char, bg, key, result, cta, gain, capped, migrated = true
  },
  weeks = {              -- clé : prochaine réinitialisation arrondie à l'heure
    [weekKey] = { firstSeen, lastSeen, season, seasonWeek, capRank, capTotal,
                  cta, ctaSource, gameFlags, calendar },  -- les listes sont des chaînes séparées par ";"
  },
  names = { [key] = "nom du BG" },   -- key : identifiant d'instance en texte, ou "name:<nom>"
  holiday = { name, expires },       -- appel aux armes réglé à la main
  displayFrom = time,                -- /rpf forget : le panneau ignore les matchs plus anciens
  positions = { ... },
  characters = { ["Prénom-Royaume"] = { id, pending } },
  nextCharacterId = n,
}
```

Points d'attention :

- RPF identifie les personnages par `"Prénom-Royaume"`, sans nom de famille. Avant le correctif du 20 novembre, le royaume était un nom interne de serveur (par exemple `"CAMWOW EU5 Realm 8 PvP"`), et depuis c'est `""` (clé `"Prénom-"`). **Un même personnage peut donc avoir deux numéros.** Le prénom est tout ce qui précède le premier `-`.
- Les matchs ne portent que le numéro du personnage (`char`).
- Les semaines utilisent la même clé que Battle Ledger Forever.

### 4.3 Les deux changements de RPF 1.1.1 à refaire

1. **Calendrier en retard.** Le calendrier est la seule source de l'appel aux armes. Si le joueur entre en BG juste après la connexion, avant que le calendrier soit chargé, le match était enregistré « sans appel aux armes », ce qui faussait les valeurs normales. Correction : si l'appel aux armes n'était pas connu à l'entrée parce que le calendrier n'avait pas encore été lu, revérifie-le après la sortie (avant d'enregistrer le match, et à `CALENDAR_UPDATE_EVENT_LIST`), corrige `cta`, `ctaBG` et `ctaSource` (valeur `"calendar-late"`), et attends cette vérification pour écrire la ligne de fin de match dans la discussion.
2. **Plus de données par semaine.** Chaque semaine enregistre aussi le plafond de la semaine précédente (`prevCapRank`, `prevCapTotal`) et les dates de début et de fin de l'appel aux armes lues dans le calendrier (`ctaStart`, `ctaEnd`). Affiche-les dans une infobulle de l'onglet Rangs. Elles diront si l'appel aux armes dure toute la semaine ou seulement le week-end.

### 4.4 Ce qu'il faut reprendre de HKF 2.1.0

| Fonction | Rôle |
| --- | --- |
| `MakeKey`, `IsCurrentCharacter`, `MergeOldEntries`, `MergeDays`, `InitCharacter` | Identité des personnages et fusion des anciennes entrées |
| `GetDayKey`, `GetSecondsUntilReset`, `SaveDay`, `SaveDays` | Historique des VH jour par jour |
| `CollectStats`, `GetAccountTotal`, `GetSortedCharacters`, `ForgetCharacter`, `IsIgnored` | VH et total du compte |
| Le compteur à l'écran (verrouillage, déplacement, position par défaut) | Compteur |
| Les options (cases à cocher, liste de personnages avec Ignorer / Suivre / Supprimer + Confirmer) | Options et onglet Personnages |
| `ApplyDefaults` | Réglages par défaut sans migration |

Lis aussi le README de HKF : celui de Battle Ledger Forever suit le même ton et le même plan.

### 4.5 Le format des données de HKF 2.1.0 (à importer)

```lua
HonorableKillsForeverDB = {
  positions = { [frameName] = { x, y } },
  characters = {
    ["Prénom Nom"] = { name, surname, realm, class, kills,
                       days = { ["AAAA-MM-JJ"] = nombre },  -- seulement les jours avec au moins une VH
                       ignored = true | nil },
  },
  pvp    = { shown, rows = { lifetime, today, yesterday, account } },
  screen = { shown, rows = { ... } },
  forcedFrame = "NomDuCadre" | nil,
}
```

Les anciennes versions peuvent avoir laissé des clés `"Prénom-Royaume"` ou `"Prénom"` : reprends la logique de fusion de HKF.

---

## 5. Fonctionnalités de la v1.0.0

Pour chaque fonctionnalité : ce qu'elle fait, puis les critères d'acceptation (« Critères »). Une fonctionnalité est terminée quand ses critères sont remplis et testés en simulation.

### 5.1 La fenêtre principale

- Une seule fenêtre déplaçable, avec un titre (« Battle Ledger Forever », le personnage et son rang), un bouton de fermeture, un bouton Options et six onglets :

| Onglet (anglais) | Onglet (français) | Contenu |
| --- | --- | --- |
| Overview | Aperçu | L'essentiel d'un coup d'œil (§5.2) |
| Ranks | Rangs | Points de rang par BG, plafond, saison (§5.3) |
| Battlegrounds | Champs de bataille | Statistiques par BG (§5.4) |
| History | Historique | Liste des matchs (§5.5) |
| Kills | VH | Victoires honorables et graphique (§5.6) |
| Characters | Personnages | Tous les personnages du compte (§5.7) |

- Elle s'ouvre avec `/blf`, le bouton de la minicarte, le bouton de la fenêtre JcJ et un raccourci clavier (`Bindings.xml`, raccourci non attribué par défaut). Échap la ferme (`UISpecialFrames`). Sa position et le dernier onglet ouvert sont sauvegardés.
- Les onglets doivent tenir dans la largeur : textes courts, infobulle avec le nom complet si besoin.
- Seul l'onglet visible se rafraîchit. Les statistiques sont calculées à la demande et gardées en cache jusqu'au prochain match enregistré.

Critères :

- La fenêtre s'ouvre en combat comme hors combat, sans erreur, avec 0 match et avec 5 000 matchs.
- Les valeurs illisibles (secrètes) affichent la dernière valeur connue, sans erreur.
- Rien ne bouge ni ne clignote quand des événements arrivent pendant que la fenêtre est ouverte.

### 5.2 Aperçu

Des blocs compacts ; cliquer sur un bloc ouvre l'onglet correspondant.

1. **Rang** : rang actuel, points vers le rang suivant (barre), total de la saison, semaine de la saison.
2. **Plafond de la semaine** : points restants avant le plafond (barre), rang et total du plafond, temps avant la réinitialisation. « Plafond atteint » quand c'est le cas.
3. **BG à jouer maintenant** : le meilleur BG en points de rang par heure (en honneur par heure si le plafond est atteint), avec la valeur et le nombre de victoires pour le rang suivant.
4. **Appel aux armes** : le BG de la semaine (étoile), la source (calendrier, jeu, manuel) et les dates si on les connaît.
5. **File et match** : « pas en file », « en file pour X depuis 3 min (tag moyen : 6 min) », ou « match en cours : X, depuis 12 min ».
6. **Aujourd'hui et séance** : matchs, victoires et défaites, points de rang, honneur, VH. La séance commence à la connexion (pas au `/reload`).
7. **VH** : total, aujourd'hui, hier, total du compte.
8. **Dernier match** : une ligne de résumé.
9. **Premier lancement** : un court message d'accueil (« les valeurs en gris sont des estimations, elles seront remplacées par tes mesures ») et l'état de la reprise des données (§5.16).

Critères : tous les blocs s'affichent dès la première connexion, sans « ? ».

### 5.3 Rangs

- **Tableau par BG** (tous les BG, ceux qui ne sont pas accessibles au niveau du personnage en gris, avec une infobulle) :
  - BG, avec l'étoile pour l'appel aux armes ;
  - points d'une victoire et d'une défaite : **en blanc s'ils sont mesurés** (médiane des 3 dernières mesures), **en gris sinon**. L'infobulle donne la source (mesure, communauté, valeur de départ, estimation du forum) et le nombre de matchs mesurés ;
  - victoires et défaites qu'il faut pour le rang suivant, comme RPF (« 5 V / 20 D ») ;
  - points de rang par heure (§6) ;
  - taux de victoire.
- Le meilleur BG est en vert, choisi comme `PickBest` de RPF, avec en plus les points par heure.
- **Plafond** : points restants, et pour chaque BG les victoires nécessaires, les matchs et les heures estimés à ton rythme. Le temps avant la réinitialisation.
- **Saison** : numéro de saison, semaine, table des rangs (lue dans le jeu), plafond de chaque semaine passée (données `weeks`), avec l'appel aux armes de chaque semaine et ses dates en infobulle.
- **Réglage manuel de l'appel aux armes**, comme `/rpf cta` (`/blf cta <BG|none|auto>`) : il expire à la réinitialisation.
- **« Oublier les mesures »** (comme `/rpf forget`) : les tableaux repartent des estimations, sans rien effacer de l'historique.

Critères :

- Avec 0 match : valeurs de départ en gris, aucun « ? ».
- Après un match gagné au Goulet sans appel aux armes avec un gain de 100 : la cellule victoire du Goulet hors appel aux armes passe à 100 en blanc.
- Un match marqué `capped`, `left`, `draw`, `unknown` ou `seasonReset` ne compte jamais comme mesure.

### 5.4 Champs de bataille

- Pour chaque BG :
  - matchs, victoires, défaites, taux de victoire ;
  - temps de tag moyen et médian ;
  - durée moyenne des matchs ;
  - honneur moyen par match (victoire, défaite, ensemble) ;
  - moyennes de VH, de coups fatals, de morts, de dégâts et de soins (si enregistrés) ;
  - séries en cours et meilleures séries (victoires, défaites) ;
  - records : le plus de VH, de coups fatals ou d'honneur en un match, la victoire la plus rapide, le match le plus long.
- Filtres : personnage (actuel ou tous), période (cette semaine, semaine dernière, saison, tout), faction (actuelle ou toutes ; le temps de tag dépend beaucoup de la faction), appel aux armes (tous, seulement, hors appel aux armes).
- Une colonne ou une infobulle « Communauté » montre les valeurs importées par code de partage (§5.17), **toujours séparées de tes propres statistiques**.
- Un bouton « Partager / importer un code ».

Critères : les moyennes sont justes sur un jeu de données de test connu, pour chaque filtre.

### 5.5 Historique

- Liste des matchs, du plus récent au plus ancien : date et heure, personnage (couleur de classe), BG (étoile), résultat (en couleur), durée, temps de tag, points de rang (avec une marque si le plafond les a coupés), honneur, VH, coups fatals, morts.
- Infobulle d'une ligne : tout le reste (rang avant et après, délai d'arrivée des points, dégâts, soins, niveau, source de l'appel aux armes, version du jeu…).
- Mêmes filtres que l'onglet Champs de bataille, plus le BG.
- Liste virtuelle : un nombre fixe de lignes réutilisées, pour rester fluide avec 5 000 matchs.
- Clic droit sur une ligne : supprimer le match, avec confirmation.
- Bouton « Exporter » : CSV comme `/rpf export`, avec les nouveaux champs, dans une fenêtre où tout le texte est sélectionné (Ctrl+C). Par défaut les personnages sont numérotés, sans leur nom ; une case permet d'inclure les noms.

Critères : défilement fluide avec 5 000 matchs ; l'export de 5 000 matchs ne fige pas le jeu plus d'une seconde (mesure de temps dans les tests, comme approximation).

### 5.6 VH

- Pour le personnage actuel : total, aujourd'hui, hier, cette semaine, semaine dernière. Total du compte.
- **Graphique des VH jour par jour** : barres sur 7, 30 ou 90 jours, pour le personnage actuel ou tout le compte (sans les personnages ignorés). Les jours sans VH sont des barres vides. Survol : la date et le nombre.
- **BG et monde ouvert** : chaque barre est divisée entre les VH faites en BG (somme des `hk` des matchs de ce jour) et le reste (monde ouvert). Total des deux sur la période. L'infobulle explique la limite : les VH d'un BG non enregistré (add-on désactivé, déconnexion) comptent comme monde ouvert.
- Meilleur jour, moyenne par jour joué.
- Graphique dessiné avec des textures, sans bibliothèque.

Critères : sur un jeu de test, chaque barre a la bonne hauteur et la bonne répartition ; aucune erreur s'il n'y a aucun jour enregistré.

### 5.7 Personnages

- Tableau de tous les personnages du compte : nom (couleur de classe), niveau, faction, rang, total de la saison, plafond de la semaine (« atteint », ou points restants), VH, matchs de la semaine, dernière connexion. Tri par colonne.
- Le plafond dépend de la semaine de la saison, donc il devrait être le même pour tous les personnages (à vérifier en jeu). Pour un personnage pas encore connecté cette semaine : points restants = total du plafond de cette semaine (lu sur un autre personnage) − dernier total connu, avec la mention « pas encore joué cette semaine ».
- Actions, comme dans HKF : **Ignorer** et **Suivre** (case « Afficher les personnages ignorés »), **Supprimer** puis **Confirmer ?**. Le personnage actuel ne peut pas être supprimé, mais peut être ignoré.
- Les données de chaque personnage (rang, total, plafond, niveau, classe, faction, dernière connexion) sont mises à jour à la connexion et après chaque match.

Critères : ignorer un personnage le retire du total des VH du compte et du graphique du compte ; le supprimer efface aussi ses données de rang, mais pas ses matchs (qui restent dans l'historique, sous son nom).

### 5.8 Enregistrement des matchs

- Repris de RPF (§3.8), avec en plus :
  - la clé du personnage (`"Prénom Nom"`) au lieu d'un numéro ;
  - le temps de tag et la file d'où vient le match (§5.9) ;
  - les dégâts, les soins et les VH du tableau des scores, s'ils sont lisibles ;
  - le jour de jeu (`day`, clé de `GetDayKey`), pour le graphique des VH ;
  - l'heure de sortie du BG ;
  - la taille du groupe à l'inscription (solo ou groupe) ;
  - la correction tardive de l'appel aux armes (§4.3) ;
  - `seasonReset` (§4.1) ;
  - la version de l'add-on et du jeu.
- Le match en cours (`pending`) est rangé dans les données du personnage et survit à un `/reload` ou à une reconnexion.
- 5 000 matchs au plus, les plus anciens supprimés en premier.

Critères (tests) : victoire, défaite, égalité, résultat inconnu, départ avant la fin, `/reload` et reconnexion pendant le match, entrée dans un nouveau BG avant que le précédent soit enregistré, plafond atteint pendant le match, nouvelle saison, points arrivés seulement au second essai.

### 5.9 File d'attente et temps de tag

- À chaque `UPDATE_BATTLEFIELD_STATUS`, compare l'état de chaque emplacement de file avec l'état précédent :
  - `"queued"` : début de l'attente (`queuedAt`), BG demandé, faction, niveau, taille du groupe ;
  - `"confirm"` : invitation (`popAt`). Temps de tag = `GetBattlefieldTimeWaited(i) / 1000` s'il est lisible, sinon `popAt − queuedAt`. Note aussi l'attente estimée par le jeu ;
  - `"active"` : le joueur est entré ; relie la file au match qui commence ;
  - retour à `"none"` après `"confirm"` sans entrée : invitation expirée ou refusée ; après `"queued"` : file quittée.
- Après un `/reload` ou une reconnexion en file, le jeu garde la file : reconstitue `queuedAt = maintenant − temps déjà attendu`. Les files en cours sont sauvegardées dans les données du personnage.
- Plusieurs files à la fois : chaque file est suivie séparément, et l'enregistrement note combien de files étaient ouvertes. Seule la file qui a donné l'invitation compte pour le temps de tag de ce BG.
- Les files terminées sont gardées dans une liste à part (3 000 au plus), pour compter aussi les invitations expirées.

Critères (tests) : invitation acceptée, invitation expirée, file quittée, deux files ouvertes, `/reload` pendant l'attente, API de file absente (repli sur les horodatages de l'add-on).

### 5.10 Alerte de tag

- Quand l'invitation arrive : un son bien audible joué sur le canal « Master » (au choix parmi 3 ou 4 sons, avec un bouton pour l'essayer), l'icône du jeu qui clignote dans la barre des tâches (`FlashClientIcon`, dans un `pcall`), et un compte à rebours bien visible (secondes avant l'expiration, d'après `GetBattlefieldPortExpiration`). Un second son à 10 s de la fin.
- Si l'expiration est illisible, le cadre affiche le temps écoulé depuis l'invitation.
- Le cadre est déplaçable et se ferme seul à l'entrée dans le BG ou à l'expiration.
- L'add-on ne peut pas cliquer sur « Entrer » à la place du joueur. Le son ne joue quand le jeu est en arrière-plan que si l'option du jeu « Son en arrière-plan » est activée : dis-le dans l'infobulle de l'option.
- Chaque élément (son, clignotement, compte à rebours) peut être désactivé.

### 5.11 Plafond hebdomadaire et alerte

- Quand le total atteint le plafond de la semaine après un match : un message dans la discussion et un texte à l'écran (« Plafond atteint : les BG ne rapportent plus de points de rang avant la réinitialisation, dans 2 j 5 h. Tu peux encore gagner de l'honneur. »).
- Une seule alerte par personnage et par semaine. À la connexion, un rappel discret si le personnage est déjà au plafond.
- Option pour la désactiver.

### 5.12 Ligne de fin de match

- Après chaque match, une ligne dans la discussion, comme `Report` dans RPF, enrichie : « Goulet des Chanteguerres, victoire (appel aux armes) : +150 points de rang, +244 honneur, 67 VH, 18 min. Rang 3 dans 810 points. »
- Si un record est battu, elle le dit.
- Si l'appel aux armes doit être revérifié après la sortie (§4.3), elle attend cette vérification.
- Option pour la désactiver.

### 5.13 Compteur à l'écran

- Repris de HKF : lignes au choix, verrouillage, déplacement, retour à la position par défaut. Désactivé par défaut.
- Lignes disponibles : VH (total, aujourd'hui, hier, compte), points avant le rang suivant, points avant le plafond, séance (matchs, victoires et défaites, points, honneur), temps en file en cours.

### 5.14 Bouton de minicarte et bouton sur la fenêtre JcJ

- **Minicarte**, sans bibliothèque : un bouton sur le bord de la minicarte, qu'on fait glisser autour (angle sauvegardé). Clic gauche : la fenêtre. Clic droit : les options. Survol : rang, plafond, VH du jour, file en cours. Option pour le cacher.
- Si le TOC de Forever accepte le menu des add-ons (`AddonCompartmentFunc`), ajoute-y l'add-on. À vérifier en jeu.
- **Fenêtre JcJ** : un petit bouton accroché à `PVPRankFrame` (logique de HKF et RPF, `/blf attach <Cadre>` et `/blf auto` en secours), déplaçable avec Maj + glisser. Il ouvre la fenêtre. **Son infobulle reprend le panneau de RPF** : points de chaque BG en victoire et en défaite, parties pour le rang suivant, plafond. Option pour le cacher.
- Le bouton ne doit pas recouvrir le panneau de HKF (en bas à gauche de la fenêtre JcJ) si HKF est installé.

### 5.15 Options

- Dans le menu AddOns du jeu (Settings API, catégorie « Battle Ledger Forever »), comme HKF. Réglages pour tout le compte.
- Sections :
  - **Fenêtre et boutons** : bouton de minicarte, bouton de la fenêtre JcJ, remise à zéro des positions ;
  - **Compteur** : affichage, lignes, verrouillage, position ;
  - **Alertes** : alerte de tag (son, choix et essai du son, clignotement, compte à rebours), alerte de plafond, ligne de fin de match ;
  - **Données** : état de la reprise HKF et RPF avec un bouton pour la relancer, « oublier les mesures », utiliser ou non les valeurs de la communauté, effacer les codes importés, export ;
  - **Personnages** : un lien vers l'onglet Personnages.
- Chaque option a une infobulle.

### 5.16 Reprise des données de HKF et RPF

- Grâce à `## OptionalDeps`, si HKF ou RPF sont activés, ils se chargent avant Battle Ledger Forever, et leurs variables sauvegardées (`HonorableKillsForeverDB`, `RankPointsForeverDB`) sont lisibles au moment de l'`ADDON_LOADED` de Battle Ledger Forever. Ne lis jamais ces tables avant, et **ne les modifie jamais**.
- **Au premier lancement**, l'import se fait tout seul ; ensuite, seulement avec le bouton des options. Chaque import est noté (`imports.hkf`, `imports.rpf` : date, version, nombres importés).
- **Un import relancé ne crée aucun doublon** : un match est un doublon s'il a le même personnage, le même BG et une heure de fin à moins de 5 s ; les jours de VH se fusionnent en gardant le plus grand nombre (comme `MergeDays`).
- **HKF** : personnages (même clé `"Prénom Nom"`), VH totales, jours, classe, personnages ignorés. Pas les positions ni les réglages d'affichage.
- **RPF** : matchs, semaines, noms des BG. Les personnages de RPF (sans nom de famille) sont reliés aux personnages de Battle Ledger Forever par leur prénom :
  - plusieurs numéros RPF avec le même prénom (avant et après le correctif des royaumes) désignent le même personnage ;
  - si un seul personnage connu porte ce prénom, les matchs lui sont attribués ;
  - sinon (personnage pas encore connu, ou deux personnages avec le même prénom), les matchs gardent une clé d'attente `"rpf:<prénom>"`, résolue quand un personnage avec ce prénom se connecte et qu'il est le seul. Si l'ambiguïté reste, la faction ou le niveau des matchs peuvent départager ; sinon les matchs restent sous `"<prénom> (RPF)"` dans l'onglet Personnages.
- Après l'import, un message résume ce qui a été repris et dit quoi faire : RPF peut être désactivé (Battle Ledger Forever le remplace) ; HKF peut rester s'il veut garder son panneau.
- Si un add-on n'est pas activé, les options l'indiquent : « Honorable Kills Forever n'est pas activé : active-le pour une session pour reprendre ses données. »

Critères (tests, avec des fichiers de test aux formats des §4.2 et §4.5) : import complet, import relancé sans doublon, personnage RPF avec deux numéros, prénom ambigu, matchs migrés de RPF 1.0 (champs manquants), base RPF vide ou absente, HKF avec d'anciennes clés.

### 5.17 Code de partage

But : mettre en commun les mesures entre joueurs, sans les limites des messages d'add-on. Un joueur copie son code et le colle sur Discord ou un forum ; un autre l'importe.

- **Contenu** (aucun nom) :
  - version du format, version de l'add-on et du jeu, saison, semaine, date ;
  - un **identifiant anonyme de contributeur**, tiré au hasard une fois par compte ;
  - par BG (clé = identifiant d'instance, jamais le nom) et par état d'appel aux armes : médiane et nombre de mesures des points de rang en victoire et en défaite ;
  - par BG et par faction : temps de tag médian et nombre ;
  - par BG : durée moyenne, honneur moyen en victoire et en défaite, avec leurs nombres.
- **Format** : préfixe `BLF1:`, puis un encodage compact. N'utilise que des caractères sans risque dans le jeu et sur Discord : lettres, chiffres, `-` et `.`. Jamais de `|` (caractère d'échappement du jeu) ni de `*`, `_`, `~` ou `` ` `` (mise en forme de Discord). Ajoute une somme de contrôle calculée sans opérations sur les bits (Lua 5.1). Moins de 1 000 caractères. Décris le format dans `docs/SHARE_CODE.md`.
- **Export** : une fenêtre avec le code déjà sélectionné (Ctrl+C), et `/blf share`.
- **Import** : une fenêtre où coller un ou plusieurs codes, et `/blf import`. Vérifications :
  - préfixe, version et somme de contrôle (sinon refus, avec une raison claire) ;
  - plausibilité de chaque valeur (par exemple points 0 à 500, tag 0 à 2 h, durée 1 min à 3 h, honneur 0 à 10 000, date ni dans le futur ni vieille de plus de 120 jours). Les valeurs hors limites sont ignorées ;
  - ton propre code est refusé ;
  - **un nouveau code d'un contributeur remplace son code précédent** : rien n'est compté deux fois.
- **Utilisation** : les valeurs de la communauté sont affichées à part (§5.4) et servent de valeurs de départ tant que tu n'as pas tes propres mesures (§6). Une option permet de ne pas les utiliser. On peut tout effacer.

Critères (tests) : aller-retour export puis import identique, code modifié d'un caractère refusé, valeurs aberrantes ignorées, propre code refusé, remplacement d'un contributeur, code d'un client anglais lu par un client français.

### 5.18 Valeurs de départ intégrées

- Un fichier `Defaults.lua` contient les valeurs utilisées tant qu'il n'y a ni mesure ni valeur de la communauté, chacune avec sa source et sa date en commentaire, et un libellé pour les infobulles :
  - points de rang : estimations du forum (§3.5) et la mesure du Goulet en appel aux armes ;
  - table des rangs de secours (§3.4) ;
  - temps de tag et durée des matchs : valeurs prudentes (par exemple 5 min de tag et 20 min de match), marquées « estimation », pour que les points par heure soient calculables dès le départ.
- Les BG y sont repérés par leur nom anglais et français (les identifiants d'instance ne sont pas tous connus).
- **Si l'utilisateur a mis ses fichiers dans `reference/SavedVariables/`** (voir le README de ce dossier), tire de ses matchs RPF de vraies valeurs de départ (médianes par BG, par résultat et par appel aux armes, durées, identifiants d'instance des BG), sans aucun nom, et note leur origine.

### 5.19 Diagnostic : `/blf check`

Cette commande sert à remplir rapidement la liste « À vérifier en jeu ». Elle ouvre une fenêtre de texte à copier avec :

- la version de l'add-on, du jeu et de l'interface, la langue ;
- pour chaque fonction non vérifiée (§3.9, `FlashClientIcon`, `C_PvP.GetScoreInfoByPlayerGuid`, `AddonCompartment`, `PVP_MATCH_ACTIVE`…) : existe ou non, et la dernière valeur obtenue (ou « secrète ») ;
- l'état du rang, du plafond et de l'appel aux armes, avec sa source ;
- les champs trouvés dans le tableau des scores au dernier match ;
- les 200 dernières lignes d'un journal interne (événements de file et de match horodatés, résultats des lectures), gardé dans les variables sauvegardées.

L'utilisateur colle ce texte au prochain agent. Rien de personnel n'y figure (pas de nom de personnage).

### 5.20 Commandes

| Commande | Effet |
| --- | --- |
| `/blf` | Ouvre ou ferme la fenêtre |
| `/blf options` | Ouvre les options |
| `/blf stats` | Résumé dans la discussion (rang, plafond, meilleur BG) |
| `/blf log [n]` | Les n derniers matchs dans la discussion |
| `/blf export` | Export CSV |
| `/blf share` / `/blf import` | Code de partage |
| `/blf cta <BG\|none\|auto>` | Réglage manuel de l'appel aux armes jusqu'à la réinitialisation |
| `/blf forget` | Oublie les mesures (avec confirmation) |
| `/blf reset` | Remet les fenêtres et boutons à leur place |
| `/blf attach <Cadre>` / `/blf auto` | Choix du cadre pour le bouton JcJ |
| `/blf check` | Diagnostic (§5.19) |
| `/blf help` | Liste des commandes |

`/battleledger` fonctionne comme `/blf`. Les noms de BG passés en argument sont comparés sans tenir compte des majuscules ni des accents.

### 5.21 Langues

- Anglais et français, selon `GetLocale()` (`frFR`, sinon anglais). Tous les textes sont dans `Locales.lua`.
- Termes du jeu en français : victoires honorables (VH), champ de bataille (BG dans les colonnes étroites), appel aux armes, points de rang, coups fatals, morts, honneur, plafond hebdomadaire, rang, saison, temps de tag. En anglais : honorable kills, battleground, Call to Arms, rank points, killing blows, deaths, honor, weekly cap, rank, season, queue time.
- Typographie française : espace avant les deux-points (RPF a une constante `L.COLON`), séparateur des milliers adapté.
- Les messages dans la discussion commencent par « Battle Ledger Forever : » (comme HKF).

---

## 6. Calculs

Écris ces calculs dans un module séparé, sans interface, pour pouvoir les tester.

- **Priorité des sources** pour une valeur (points, tag, durée, honneur) : ta mesure > valeur de la communauté > valeur de départ intégrée > estimation du forum. L'infobulle dit toujours d'où vient la valeur.
- **Points d'une victoire et d'une défaite** : médiane des 3 dernières mesures utilisables (`IsLearnable`), séparément pour chaque BG et selon l'appel aux armes, comme `GetGain` dans RPF. Les mesures valent pour tout le compte (les points ne dépendent pas du personnage, jusqu'à preuve du contraire).
- **Taux de victoire lissé** : `p = (victoires + 1) / (matchs + 2)` (50 % sans données). Celui du personnage s'il a au moins 10 matchs dans ce BG, sinon celui du compte pour la même faction.
- **Points attendus par match** : `E = p × V + (1 − p) × D`.
- **Temps d'un cycle** : temps de tag médian (même faction) + temps passé dans le BG (de l'entrée à la sortie).
- **Points par heure** : `E / cycle`, en heures. **Honneur par heure** : même calcul avec l'honneur moyen en victoire et en défaite.
- **Plafond atteint** : points par heure = 0 ; le meilleur BG se choisit alors à l'honneur par heure.
- **Parties pour le rang suivant** : `ceil(restant / V)` victoires ou `ceil(restant / D)` défaites (`MatchesNeeded`). **Matchs estimés** : `ceil(restant / E)`. **Heures estimées** : matchs × cycle.
- **Meilleur BG** : celui qui donne le plus de points par heure, parmi ceux où le personnage peut entrer. En cas d'égalité, l'ordre de `IsBetter` (RPF).
- Documente ces formules dans le code et dans le README (section FAQ).

---

## 7. Modèle de données

Une seule table sauvegardée, `BattleLedgerForeverDB`, versionnée (`version = 1`), avec une fonction de migration prête pour les versions suivantes. Proposition (adapte si besoin, et décris le résultat dans `docs/DATA_FORMAT.md`) :

```lua
BattleLedgerForeverDB = {
  version = 1,
  contributorId = "k3x9q2mf",       -- anonyme, tiré au hasard une fois
  settings = { ... },               -- réglages du compte, valeurs par défaut via ApplyDefaults
  positions = { [cadre] = { point, x, y } },
  characters = {
    ["Prénom Nom"] = {
      name, surname, class, faction, level, lastSeen,
      kills, days = { ["AAAA-MM-JJ"] = n },           -- format HKF
      rank = { rank, earned, threshold, total, capRank, capTotal, week, weekKey, season, time },
      pending = { ... },            -- match en cours
      queues = { [emplacement] = { ... } },           -- files en cours
      session = { start, ... },
      capAlertWeek = weekKey,
      ignored = true | nil,
    },
  },
  matches = { ... },                -- §5.8, du plus ancien au plus récent, 5 000 au plus
  queues = { ... },                 -- files terminées, 3 000 au plus
  weeks = { [weekKey] = { ...champs RPF..., prevCapRank, prevCapTotal, ctaStart, ctaEnd } },
  bgNames = { [clé] = nom },
  ctaOverride = { name, expires } | nil,
  measuresFrom = time | nil,
  community = { [contributorId] = { time, version, build, season, week, values = { ... } } },
  imports = { hkf = { ... }, rpf = { ... }, pendingRpf = { ... } },
  diag = { ... },                   -- journal circulaire, 200 lignes
}
```

- Réglages : valeurs par défaut appliquées comme `ApplyDefaults` dans HKF, pour que les réglages ajoutés plus tard ne demandent pas de migration.
- Pas de variable globale en dehors de `BattleLedgerForeverDB`, des noms de cadres préfixés `BattleLedgerForever`, des chaînes de raccourcis clavier et des fonctions du menu des add-ons.

---

## 8. Architecture du code

Plusieurs fichiers Lua partagent un espace de noms (`local ADDON_NAME, ns = ...`). Proposition pour le contenu du dossier de l'add-on (dans le dépôt, ces fichiers sont à la racine, comme dans HKF, voir §10.1) :

```
  BattleLedgerForever.toc
  Bindings.xml
  Locales.lua            textes anglais et français
  Defaults.lua           valeurs de départ intégrées
  Core.lua               utilitaires, événements, minuteries, base de données, migrations, personnages, journal
  Rank.lua               rang, plafond, semaines, saisons
  Battlegrounds.lua      liste des BG, clés, appel aux armes, calendrier
  Matches.lua            cycle de vie d'un match
  Queue.lua              files, temps de tag, alerte de tag
  Kills.lua              victoires honorables (logique de HKF)
  Stats.lua              calculs (§6), agrégats, records, séries, cache
  Import.lua             reprise HKF et RPF
  Share.lua              codes de partage, valeurs de la communauté
  Export.lua             export CSV
  UI/Widgets.lua         éléments réutilisables (tableau, liste virtuelle, barre, graphique, onglets, fenêtre de texte)
  UI/MainFrame.lua       fenêtre et onglets
  UI/Overview.lua, UI/Ranks.lua, UI/Battlegrounds.lua, UI/History.lua, UI/Kills.lua, UI/Characters.lua
  UI/Counter.lua         compteur à l'écran
  UI/Buttons.lua         bouton de minicarte, bouton JcJ
  UI/Alerts.lua          compte à rebours de tag, alerte de plafond
  UI/Options.lua         options
  Slash.lua              commandes
```

Règles :

- La logique (Rank, Matches, Queue, Kills, Stats, Import, Share) ne dépend pas de l'interface, pour pouvoir être testée seule.
- Toute fonction du jeu passe par `SafeCall` ou est vérifiée avant usage. Toute valeur lue est vérifiée avec `IsUsable` avant d'être comparée.
- Commentaires et identifiants en anglais, comme dans HKF et RPF.
- Lua 5.1 : pas de `goto`, pas de `//`, pas de bibliothèque `utf8`.

---

## 9. Tests

- Installe Lua 5.1 (`apt-get install -y lua5.1`). Si c'est impossible, dis-le dans le rapport final.
- Dossier `tests/` :
  - une simulation de l'API du jeu (cadres permissifs, horloge contrôlable, `C_Timer` simulé, événements envoyés à la main, valeurs secrètes simulées via `issecretvalue`) ;
  - le chargement des fichiers dans l'ordre du TOC ;
  - un lanceur unique (`lua5.1 tests/run.lua`) qui affiche le nombre de tests réussis et échoués, et se termine par un code d'erreur en cas d'échec.
- Scénarios obligatoires :
  - première installation (aucune donnée, aucun autre add-on) ;
  - import HKF et RPF depuis des fichiers de test, et import relancé (§5.16) ;
  - victoire et défaite, avec et sans appel aux armes ;
  - appel aux armes trouvé dans le calendrier ; calendrier en retard (§4.3) ;
  - plafond atteint pendant le match ;
  - `/reload` et reconnexion pendant un match ; départ avant la fin ; égalité ; résultat illisible ;
  - nouvelle saison (gain négatif) ;
  - invitation acceptée, expirée, refusée ; file quittée ; deux files ; `/reload` en file ; API de file absente ;
  - valeurs secrètes partout (rang, tableau des scores, VH, file) : aucune erreur, dernières valeurs gardées ;
  - jour de jeu autour de la réinitialisation quotidienne, clé de semaine ;
  - calculs du §6 sur des jeux de données connus ;
  - codes de partage (§5.17) ;
  - anglais et français : chaque clé existe dans les deux langues, et chaque texte avec des `%s` ou `%d` se formate sans erreur avec des valeurs d'exemple ;
  - 3 000 et 5 000 matchs : calcul de toutes les statistiques et construction de chaque onglet sans erreur, avec le temps mesuré (`os.clock`) noté dans le rapport ;
  - interface : création de toutes les fenêtres et passage par chaque onglet, avec 0 et 3 000 matchs, sans erreur Lua.
- Fichiers de test : des données inventées, aux formats exacts de HKF et RPF, sans aucun vrai nom. Si l'utilisateur a fourni ses fichiers dans `reference/SavedVariables/`, tu peux t'en servir pour un test local, mais ne les copie jamais tels quels dans le dépôt : anonymise d'abord.
- Si tu peux installer `luacheck`, utilise-le. Sinon, vérifie au moins la syntaxe de chaque fichier avec `luac5.1 -p`.

---

## 10. Livrables et dépôt

### 10.1 Le dépôt

- Dépôt : `LGentila/battle-ledger-forever`. Il peut contenir un README minimal créé par GitHub : remplace-le.
- Travaille sur la branche que ta session t'impose et pousse ton travail régulièrement. Ne crée pas de pull request et ne touche pas à `main` sauf si l'utilisateur te le demande. Ne publie rien sur CurseForge.
- Commits en anglais, à l'impératif, un par module ou par étape cohérente (comme dans HKF : « Add … », « Fix … »).
- Contenu :

```
BattleLedgerForever.toc     l'add-on, à la racine comme dans HKF (l'empaqueteur de CurseForge attend le TOC à la racine)
Bindings.xml, *.lua, UI/    le reste de l'add-on (§8)
tests/                      tests et simulation de l'API
tools/build.sh (ou .py)     construction du zip
docs/
  DATA_FORMAT.md            format des données sauvegardées
  SHARE_CODE.md             format des codes de partage
  CURSEFORGE.md             description CurseForge en anglais et en français, résumé court, journal des modifications à coller
  TEST-EN-JEU.md            plan de test en jeu pour l'utilisateur, en français
  PROMPT-v1.md              copie de ce cahier des charges
reference/                  le code de RPF 1.1.0 et de HKF 2.1.0 fourni dans le kit (pas SavedVariables)
README.md                   en anglais, sur le modèle de celui de HKF
CHANGELOG.md                en anglais
ROADMAP.md                  en français
CLAUDE.md                   consignes pour les prochains agents
.pkgmeta                    package-as: BattleLedgerForever, et une liste ignore : tests, tools, docs, reference, ROADMAP.md, CLAUDE.md
.gitignore                  reference/SavedVariables/, *.zip, dist/
```

- L'important : le paquet de CurseForge comme le zip contiennent un seul dossier `BattleLedgerForever` avec le TOC, les fichiers Lua et `Bindings.xml`, sans tests ni documentation de développement.

### 10.2 Le README (anglais)

Sur le modèle de celui de HKF : une phrase d'accroche, Features, les onglets, Options, Installation (le dossier doit s'appeler exactement `BattleLedgerForever`), reprise des données de HKF et RPF, codes de partage, FAQ (dont : d'où viennent les valeurs, pourquoi certaines sont en gris, comment sont calculés les points par heure, les limites du jeu, les données ne quittent jamais l'ordinateur sauf le code que le joueur choisit de partager), Slash commands, Feedback (lien vers les issues du dépôt).

### 10.3 `CLAUDE.md`

Court (une page) : ce qu'est le projet, où sont les choses, comment lancer les tests et construire le zip, les règles (pas de bibliothèque, valeurs secrètes, ne jamais modifier les données des autres add-ons, aucun nom de personnage dans le dépôt, code en anglais, `ROADMAP.md` en français à tenir à jour, écrire à l'utilisateur en français en le tutoyant), et « lis `ROADMAP.md` avant de commencer ».

### 10.4 `ROADMAP.md`

Pars du fichier fourni avec ce prompt. Pendant le travail :

- tiens à jour l'état de la v1 (plan avec cases à cocher, section « État actuel ») ;
- note chaque décision avec sa raison ;
- ajoute à 1.1, 1.2, 2.0 ou « Plus tard » tout ce que tu repousses, avec assez de détails pour qu'un autre agent puisse le faire sans toi ;
- complète « À vérifier en jeu » avec tout ce que tu n'as pas pu vérifier ;
- ajoute dans « Questions pour l'utilisateur » les questions que tu aurais posées, avec le choix que tu as fait en attendant.

### 10.5 Le zip

`BattleLedgerForever-1.0.0.zip`, construit par le script de `tools/`, avec un seul dossier `BattleLedgerForever/` (TOC, Lua, `Bindings.xml`), sans tests ni documentation. Ne le mets pas dans le dépôt. Donne son chemin dans le rapport final, et envoie-le à l'utilisateur si tu as un outil pour envoyer des fichiers.

### 10.6 Le rapport final (en français)

Court et clair, pour l'utilisateur :

- ce qui a été fait ;
- les tests : combien, lesquels passent, et les temps mesurés ;
- ce qui n'a pas pu être vérifié sans le jeu, et comment le vérifier (renvoie à `docs/TEST-EN-JEU.md` et à `/blf check`) ;
- comment installer le zip (et désactiver RPF après la reprise des données) ;
- la branche et les commits poussés ;
- les décisions importantes et les questions en attente.

---

## 11. Méthode de travail

1. Lis ce cahier des charges, `ROADMAP.md`, puis le code de RPF et de HKF en entier.
2. Mets le kit dans le dépôt : `ROADMAP.md` à la racine, ce cahier des charges dans `docs/PROMPT-v1.md`, `reference/` sans `reference/SavedVariables/`, un `.gitignore`. Écris ton plan dans `ROADMAP.md` (une case par module). Commite et pousse : si ta session s'arrête, tout ce qu'il faut pour reprendre est dans le dépôt, alors que le kit envoyé dans la session peut disparaître.
3. Construis d'abord la simulation de l'API et le lanceur de tests, puis le noyau (`Core.lua`).
4. Développe module par module, chacun avec ses tests. Commite et pousse après chaque module.
5. Puis l'interface, onglet par onglet, avec des tests de construction des fenêtres.
6. Puis la reprise des données, les codes de partage, les options, les commandes et le diagnostic.
7. Relis tout le code pour les valeurs secrètes : chaque lecture d'une valeur du jeu doit être protégée.
8. Écris la documentation, `CLAUDE.md`, mets `ROADMAP.md` à jour, construis le zip, écris le rapport final.

Si ton contexte devient long, mets `ROADMAP.md` à jour (« État actuel », ce qui reste) avant de continuer : un autre agent doit pouvoir reprendre à tout moment.

Si tu ne peux pas tout finir, voici les priorités, de la plus haute à la plus basse :

1. l'enregistrement juste des matchs et la reprise des données de HKF et RPF (des données perdues ou fausses ne se rattrapent pas) ;
2. les onglets Rangs et Aperçu, et le bouton de la fenêtre JcJ (ce que RPF faisait déjà) ;
3. la file d'attente, le temps de tag et l'alerte de tag ;
4. les onglets Champs de bataille et Historique, l'export ;
5. les onglets VH et Personnages, le compteur ;
6. les codes de partage, le bouton de minicarte, le reste.

Tout ce qui n'est pas fait va dans `ROADMAP.md`, avec assez de détails pour qu'un autre agent le fasse.

---

## 12. Ce qu'il ne faut pas faire

- Ajouter une bibliothèque externe.
- Envoyer des messages d'add-on (`C_ChatInfo.SendAddonMessage`, `C_BattleNet.SendGameData`) : c'est pour la 2.0.
- Appeler une fonction protégée, ou modifier un cadre protégé de Blizzard (seulement `HookScript` sur des cadres non protégés).
- Comparer, additionner ou afficher une valeur sans avoir vérifié qu'elle n'est pas secrète.
- Modifier `HonorableKillsForeverDB` ou `RankPointsForeverDB`.
- Mettre un vrai nom de personnage dans le dépôt, ou committer `reference/SavedVariables/`.
- Utiliser des symboles Unicode dans les textes du jeu.
- Coder la liste des BG en dur pour la logique.
- S'arrêter pour poser une question : décide, note, continue.

---

## 13. Définition de « terminé »

- [ ] Toutes les fonctionnalités du §5 sont faites et leurs critères sont testés.
- [ ] `lua5.1 tests/run.lua` passe sans échec.
- [ ] Aucune erreur Lua dans les tests d'interface, avec 0 et 3 000 matchs.
- [ ] Les textes existent en anglais et en français.
- [ ] README, CHANGELOG, `docs/`, `CLAUDE.md` et `ROADMAP.md` sont à jour.
- [ ] Le zip est construit et son contenu vérifié (un seul dossier `BattleLedgerForever/`).
- [ ] Tout est commité et poussé.
- [ ] Le rapport final est écrit.

---

## Annexe : glossaire

| Français | Anglais | Sens |
| --- | --- | --- |
| BG, champ de bataille | battleground | |
| tag, temps de tag | queue pop, queue time | l'invitation à entrer dans le BG ; l'attente en file jusqu'à cette invitation |
| VH, victoires honorables | HK, honorable kills | |
| appel aux armes (AA) | Call to Arms | le BG de la semaine, qui rapporte plus de points |
| points de rang | rank points | renom de la faction 2800 |
| plafond (hebdomadaire) | weekly cap | rang maximal atteignable avant la réinitialisation |
| coups fatals | killing blows | |
| réinitialisation | reset | quotidienne ou hebdomadaire |
