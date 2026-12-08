# CurseForge

Textes prêts à coller sur la page CurseForge de Battle Ledger Forever : le résumé court, la description en anglais et en français, et le journal des modifications de la version. La description est en Markdown (choisir l'éditeur Markdown sur CurseForge).

Rien n'est publié automatiquement : c'est toi qui crées le projet et envoies le fichier. Le paquet que CurseForge construit depuis le dépôt suit `.pkgmeta` (dossier `BattleLedgerForever`, sans tests ni documentation), comme le zip de `tools/build.sh`.

---

## Summary (short)

All-in-one PvP ledger for WoW Forever: rank points of each battleground, weekly cap, queue times, match history and honorable kills.

## Résumé (court)

Registre JcJ tout-en-un pour WoW Forever : points de rang de chaque BG, plafond, temps de tag, historique des matchs et VH.

---

## Description (English)

```markdown
**Your PvP ledger for World of Warcraft Forever: rank points of each battleground, weekly cap, queue times, match history, honorable kills and every character of your account.**

Battle Ledger Forever records every battleground you play, learns how many rank points each battleground gives for a win and for a loss, and shows where your next rank is the fastest. It also times your queues, warns you loudly when a battleground is ready, counts your honorable kills day by day, and follows every character of your account.

## Features

- **Rank points of every battleground**: points of a win and of a loss, wins needed for the next rank, rank points per hour, and the best battleground in green.
- **Weekly cap**: points left before the cap, an alert when it is reached, a reminder at login.
- **Call to Arms**: found in the game's calendar, or set by you until the weekly reset.
- **Match history**: result, rank points, honor, honorable kills, killing blows, deaths, damage, healing, duration and queue time of every match.
- **Queue pop alert**: a loud sound, a second sound 10 seconds before the end, the game icon flashing in the taskbar, and a countdown on the screen.
- **Statistics of each battleground**: win rate, queue times, durations, honor, kills, streaks and records, with filters.
- **Honorable kills day by day**: a chart over 7, 30 or 90 days, battlegrounds and open world, for your character or your account.
- **Every character of your account**: rank, season points, weekly cap, matches of the week, honorable kills.
- **On-screen counter**, **minimap button**, **button on the PvP window**, **key binding**.
- **Share codes**: pool your measures with other players, without any name inside.
- **CSV export** of your matches.
- **Useful from the first login**: built-in starting values, replaced by your own measures as you play.
- **English and French**. **No library**, no dependency.

## Coming from Rank Points Forever or Honorable Kills Forever

Log in once with all of them enabled: Battle Ledger Forever takes their data (it never changes it). Then disable Rank Points Forever: Battle Ledger Forever replaces it. Honorable Kills Forever can stay enabled.

## Commands

`/blf` opens the window. `/blf help` lists the commands: `options`, `stats`, `log`, `export`, `share`, `import`, `cta`, `forget`, `reset`, `attach`, `auto`, `check`.

## Privacy

Everything stays on your computer. The add-on sends no add-on message. The only thing that leaves your computer is the share code you choose to copy, and it contains no name.

## Feedback

Bugs and ideas: [GitHub issues](https://github.com/LGentila/battle-ledger-forever/issues). Please paste the text of `/blf check`: it contains no character name.
```

---

## Description (français)

```markdown
**Ton registre JcJ pour World of Warcraft Forever : points de rang de chaque champ de bataille, plafond hebdomadaire, temps de tag, historique des matchs, victoires honorables et tous les personnages de ton compte.**

Battle Ledger Forever enregistre chaque BG que tu joues, apprend combien de points de rang chaque BG rapporte en victoire et en défaite, et te montre où ton prochain rang est le plus rapide. Il mesure aussi tes temps de tag, te prévient bien fort quand un BG est prêt, compte tes victoires honorables jour par jour et suit tous les personnages de ton compte.

## Fonctionnalités

- **Points de rang de chaque BG** : points d'une victoire et d'une défaite, victoires nécessaires pour le rang suivant, points de rang par heure, et le meilleur BG en vert.
- **Plafond hebdomadaire** : points restants avant le plafond, une alerte quand il est atteint, un rappel à la connexion.
- **Appel aux armes** : trouvé dans le calendrier du jeu, ou réglé par toi jusqu'à la réinitialisation.
- **Historique des matchs** : résultat, points de rang, honneur, VH, coups fatals, morts, dégâts, soins, durée et temps de tag de chaque match.
- **Alerte de tag** : un son bien audible, un second son 10 secondes avant la fin, l'icône du jeu qui clignote dans la barre des tâches, et un compte à rebours à l'écran.
- **Statistiques de chaque BG** : taux de victoire, temps de tag, durées, honneur, VH, séries et records, avec des filtres.
- **Victoires honorables jour par jour** : un graphique sur 7, 30 ou 90 jours, en BG et en monde ouvert, pour ton personnage ou tout ton compte.
- **Tous les personnages du compte** : rang, points de la saison, plafond, matchs de la semaine, VH.
- **Compteur à l'écran**, **bouton de minicarte**, **bouton sur la fenêtre JcJ**, **raccourci clavier**.
- **Codes de partage** : mets tes mesures en commun avec d'autres joueurs, sans aucun nom dedans.
- **Export CSV** de tes matchs.
- **Utile dès la première connexion** : des valeurs de départ intégrées, remplacées par tes propres mesures au fil des matchs.
- **Anglais et français**. **Aucune bibliothèque**, aucune dépendance.

## Tu viens de Rank Points Forever ou de Honorable Kills Forever

Connecte-toi une fois avec tous les add-ons activés : Battle Ledger Forever reprend leurs données (sans jamais les modifier). Désactive ensuite Rank Points Forever : Battle Ledger Forever le remplace. Honorable Kills Forever peut rester activé.

## Commandes

`/blf` ouvre la fenêtre. `/blf help` donne la liste des commandes : `options`, `stats`, `log`, `export`, `share`, `import`, `cta`, `forget`, `reset`, `attach`, `auto`, `check`.

## Vie privée

Tout reste sur ton ordinateur. L'add-on n'envoie aucun message d'add-on. La seule chose qui quitte ton ordinateur est le code de partage que tu choisis de copier, et il ne contient aucun nom.

## Retours

Bugs et idées : [issues GitHub](https://github.com/LGentila/battle-ledger-forever/issues). Colle le texte de `/blf check` : il ne contient aucun nom de personnage.
```

---

## Changelog 1.0.0 (English)

```markdown
First release. Battle Ledger Forever replaces Rank Points Forever and takes its data.

- Window with six tabs: Overview, Ranks, Battlegrounds, History, Kills, Characters.
- Rank points of each battleground, weekly cap, Call to Arms, best battleground.
- Match recording with queue time, honor, kills, killing blows, deaths, damage and healing.
- Queue pop alert: sound, second sound, flashing icon, countdown.
- Honorable kills day by day, every character of the account.
- On-screen counter, minimap button, PvP window button, key binding.
- Import of Rank Points Forever and Honorable Kills Forever data.
- Share codes, CSV export, /blf check diagnostic.
- English and French.
```

## Journal des modifications 1.0.0 (français)

```markdown
Première version. Battle Ledger Forever remplace Rank Points Forever et reprend ses données.

- Fenêtre à six onglets : Aperçu, Rangs, Champs de bataille, Historique, VH, Personnages.
- Points de rang de chaque BG, plafond hebdomadaire, appel aux armes, meilleur BG.
- Enregistrement des matchs avec temps de tag, honneur, VH, coups fatals, morts, dégâts et soins.
- Alerte de tag : son, second son, icône qui clignote, compte à rebours.
- Victoires honorables jour par jour, tous les personnages du compte.
- Compteur à l'écran, bouton de minicarte, bouton sur la fenêtre JcJ, raccourci clavier.
- Reprise des données de Rank Points Forever et de Honorable Kills Forever.
- Codes de partage, export CSV, diagnostic /blf check.
- Anglais et français.
```
