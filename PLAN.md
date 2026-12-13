# Plan de développement : RPG de forge (craft, panoplies, donjons) - Godot 4

> Document à donner à Claude Code. Il décrit le jeu, la stack technique, l'architecture et les étapes. Travaille étape par étape, en faisant tourner et tester le jeu à chaque étape avant de passer à la suivante.

## 1. Vision du jeu

Un RPG où le joueur est un forgeron. Il chasse des monstres dans des donjons pour récupérer des matériaux, puis les forge à la main pour créer des armes et armures. Il utilise ensuite cet équipement pour progresser et affronter un donjon principal peuplé d'adversaires de différentes classes.

Piliers du jeu :

- **Craft manuel** : un mini-jeu de forge (chauffer, marteler, tremper) dont le résultat détermine la qualité de l'objet.
- **Arbre d'expérience de forge** : chaque craft donne de l'XP de forge, qui débloque des recettes, des effets et la possibilité de faire des objets légendaires.
- **Rangs de rareté** : normal, rare, épique, légendaire, mythique.
- **Effets multiples** : une arme ou armure peut porter plusieurs effets (feu, vol de vie, poison, etc.).
- **Panoplies** : porter plusieurs pièces d'un même set donne des bonus (2, 3, 4 pièces...).
- **Donjons de farm** : des monstres à chasser pour récupérer des matériaux.
- **Donjon principal** : des adversaires de classes différentes (berserk, chevalier, archer, mage noir, etc.).

## 2. Choix techniques

- **Moteur : Godot 4.x** (version stable déjà installée sur le PC de dev), langage **GDScript**.
- **2D** pour commencer (rapide à faire, lisible, facile à tester).
- Scènes `.tscn` et scripts `.gd` sont du texte : Claude Code peut les écrire et les modifier directement.
- **Contenu du jeu en JSON** dans `data/`, chargé au démarrage par un autoload `Data`. Ajouter une arme, un monstre ou un effet = ajouter une entrée JSON, sans toucher au code.
- **Tests** : gdUnit4 ou GUT, lancés en ligne de commande (`godot --headless`).
- **Captures d'écran pour vérifier le rendu** : un script de test qui lance une scène, attend quelques frames, puis enregistre `get_viewport().get_texture().get_image().save_png(...)`. Sur serveur sans écran, passer par `xvfb-run`.
- **Cibles** : PC (Windows/Linux) et Android. Un export Web est possible pour tester vite depuis le téléphone via le serveur maison.

### Répartition serveur / PC de dev

- **PC de dev** : Godot, Claude Code, lancement du jeu et des tests.
- **Serveur maison** : héberge l'export Web du jeu pour le tester sur téléphone (Caddy ou nginx), et plus tard une API de sauvegarde si besoin.

## 3. Architecture du projet

```
forge-game/
├── project.godot
├── CLAUDE.md
├── PLAN.md
├── data/                  # TOUT le contenu en JSON
│   ├── materials.json
│   ├── items.json
│   ├── recipes.json
│   ├── effects.json
│   ├── sets.json
│   ├── monsters.json
│   ├── dungeons.json
│   ├── classes.json
│   └── forge_tree.json
├── autoload/              # singletons : Data, GameState, SaveManager, EventBus
├── scenes/
│   ├── menu/
│   ├── forge/             # mini-jeu de forge
│   ├── inventory/
│   ├── dungeon/
│   └── combat/
├── scripts/
│   ├── systems/           # craft, loot, combat, progression, effets, panoplies
│   └── models/            # classes de données (ItemInstance, MonsterInstance...)
├── ui/                    # composants d'interface réutilisables
├── assets/                # sprites, sons, polices
└── tests/
```

## 4. Modèle de données (résumé)

- **Material** : id, nom, rareté, source (monstres/donjons qui le lâchent).
- **Recipe** : id, matériaux requis, objet produit, niveau de forge requis.
- **Item** : id, type (arme/armure), slot, rareté, stats de base, effets, set éventuel.
- **Effect** : id, description, type (stat, proc, passif), valeur, conditions.
- **Set** : id, liste de pièces, bonus par palier (2/3/4 pièces).
- **Monster** : id, stats, table de loot (matériau, probabilité).
- **Dungeon** : id, monstres, boss, niveau recommandé.
- **Classe d'ennemi** : berserk, chevalier, archer, mage noir... avec stats et comportements propres.
- **Forge tree node** : id, prérequis, coût en XP de forge, ce qu'il débloque.

## 5. Étapes de développement

Chaque étape doit être jouable et testée avant la suivante.

### Étape 0 : Mise en place
- Projet Godot 4 (2D), dépôt git avec `.gitignore` Godot.
- Autoload `Data` qui charge tous les JSON, avec validation (erreur claire si un champ manque).
- Une scène de menu qui se lance, un test headless qui passe, une capture d'écran de vérification.
- Export Web de test déployé sur le serveur maison (optionnel à cette étape).

### Étape 1 : Le cœur, la forge
- Scène Forge : choisir une recette, puis mini-jeu de forge (barre de chauffe, timing de martelage, trempe).
- Le score du mini-jeu donne un multiplicateur de qualité.
- Inventaire simple (matériaux + objets crafés).
- Données : 5 matériaux, 5 recettes, 5 objets.

### Étape 2 : Objets, rangs et effets
- Les 5 rangs : normal, rare, épique, légendaire, mythique.
- Effets multiples par objet, tirés selon le rang et la qualité du craft.
- Écran d'équipement : emplacements (arme, casque, plastron, etc.) et stats totales.
- Bonus de panoplie.

### Étape 3 : Chasse et donjon de farm
- Carte simple avec 1 donjon, 2-3 types de monstres.
- Combat tour par tour, simple (attaque, défense, objet).
- Tables de loot avec probabilités, retour à la forge avec les matériaux.

### Étape 4 : Arbre d'expérience de forge
- XP de forge gagnée à chaque craft.
- Arbre de talents : nouvelles recettes, meilleurs effets, bonus de qualité, déblocage légendaire puis mythique.

### Étape 5 : Sauvegarde et équilibrage
- Sauvegarde dans `user://` (fichier JSON), avec numéro de version pour les migrations.
- Courbes de difficulté, taux de drop, coûts de craft dans des fichiers de config.

### Étape 6 : Donjon principal et classes
- Adversaires de classes différentes (berserk, chevalier, archer, mage noir...), chacune avec son style de combat.
- Progression par étages, avec boss.
- Les rangs d'équipement sont nécessaires pour avancer.

### Étape 7 : Finitions
- Effets visuels et sonores, animations de forge.
- Interface adaptée au téléphone, export Android.
- Plus de contenu (armes, sets, donjons).

## 6. Consignes pour Claude Code

- Travaille une étape à la fois et ne passe à la suivante qu'après avoir testé la précédente.
- Garde tout le contenu du jeu dans `data/*.json`, jamais en dur dans le code.
- Écris des tests pour les systèmes de logique (craft, loot, combat, calcul des bonus de panoplie).
- Après chaque étape : lancer les tests, lancer le jeu, prendre une capture d'écran, puis commit git avec un message clair.
- Garde le code simple et lisible. Pas de sur-ingénierie avant que le jeu soit amusant.
- À la fin de chaque étape, résume ce qui marche et propose la suite.

## 7. Premier objectif concret

Un jeu jouable où l'on peut : choisir une recette → forger avec le mini-jeu → obtenir une arme de rang variable avec des effets → la voir dans l'inventaire. Tout le reste vient après.
