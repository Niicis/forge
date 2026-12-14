# CLAUDE.md - Jeu de forge (Godot 4)

## Projet

RPG 2D où le joueur est forgeron : il chasse des matériaux en donjon, forge à la main des armes et armures (rangs normal à mythique, effets multiples, panoplies), et affronte un donjon principal avec des ennemis de plusieurs classes. Le plan complet est dans `PLAN.md`.

## Stack

- Godot 4.x, GDScript, 2D.
- Contenu du jeu en JSON dans `data/`, chargé par l'autoload `Data`.
- Tests : gdUnit4 ou GUT, en ligne de commande avec `godot --headless`.

## Règles de travail

- Suis les étapes de `PLAN.md` dans l'ordre. Une étape à la fois, testée avant de passer à la suivante.
- Aucun contenu de jeu en dur dans le code (armes, monstres, effets, recettes, sets) : tout va dans `data/*.json`.
- Toute logique de jeu (craft, loot, combat, effets, bonus de panoplie) a des tests.
- Avant de dire qu'une étape est finie : les tests passent, le jeu se lance sans erreur dans la console, une capture d'écran confirme le rendu.
- Un commit git par étape ou sous-étape, avec un message clair en français.
- Ne modifie pas `project.godot` ni les fichiers `.import` sans raison claire.
- Code simple et lisible, nommage en anglais dans le code, textes affichés au joueur en français.
- Pas de sur-ingénierie : d'abord que ce soit jouable, ensuite que ce soit joli.

## Commandes utiles

- Lancer le jeu : `godot --path .`
- Lancer les tests : `godot --headless --path . -s tests/run_tests.gd` (mini-lanceur maison : fonctions `test_*()` des fichiers `tests/test_*.gd`, qui renvoient `""` si OK, sinon le message d'échec)
- Sans écran (serveur) : préfixer par `xvfb-run -a` et ajouter `--audio-driver Dummy` (pas de carte son ici)
- Capture d'écran : `xvfb-run -a godot --path . --audio-driver Dummy -s tools/screenshot.gd -- res://scenes/menu/main_menu.tscn screenshots/menu.png`
- Lint : `~/.venvs/gdtoolkit/gdlint $(git ls-files '*.gd')`
- Version publiée (comme Hyper) : à chaque push sur `main`, `.github/workflows/version_web.yml` lance les tests, exporte et publie
  sur **https://niicis.github.io/forge/** (dépôt public `Niicis/forge`). Si un test échoue, rien n'est publié.
- Version web locale : `godot --headless --path . --export-release "Web" build/web/index.html` ; le service local
  `forge-web` sert `build/web/` sur `http://127.0.0.1:8095/` (Godot exige HTTPS, sauf sur localhost).
- Vérifier la version web comme un iPhone 14 (touchers + captures `screenshots/web_*.png`) : `node tools/verifier_web.mjs http://127.0.0.1:8095/`
- Équilibrage des donjons : `godot --headless --path . -s tools/simulation_donjon.gd -- old_mine 500` (taux de victoire
  contre le boss selon l'équipement, avec les vraies données).
- Images des personnages du duel (`assets/sprites/*.png`) : faites dans Blender par `tools/blender/build_sprites.py`
  (`blender -b --factory-startup --python tools/blender/build_sprites.py -- assets/sprites [noms...]`, rendu Cycles
  sur le processeur), puis `godot --headless --path . --import` ; committer les `.png.import`. Chemins dans `data/`
  (`monsters.json` : `sprite` ; `sprites.json` : le héros selon son arme (`hero_sprite` des armes) et le marteau de forge).
- Icônes des objets et matériaux (`assets/icons/*.png`, + `body.png` = corps de l'écran d'équipement) : même principe avec
  `tools/blender/build_icons.py` ; chemin dans le champ `icon` de `items.json`, `materials.json`, `consumables.json`.
- Fonds des donjons (`assets/backgrounds/<donjon>.png`, 540 × 960, en perspective) : `tools/blender/build_backgrounds.py`
  (une fonction par donjon, liste `BACKGROUNDS`) ; chemin dans le champ `background` de `dungeons.json`.
- Équipement : emplacements dans `data/slots.json` (`accepts` = le `slot` des objets ; `spare` = arme de rechange, ne compte
  pas dans les stats, échangée en combat). Voir `GameState.equip()`, `worn_items()`, `main_weapon()`.
- Rangs, effets, panoplies (étape 2) : `data/ranks.json` (dans l'ordre, la rareté d'un matériau = un id de rang),
  `data/effects.json` (`stat` ou `proc`, valeurs entières, `types` d'objets permis), `data/sets.json` (+ champ `set`
  des objets). `Craft.enchant()` après `Craft.craft()` dans la forge ; `Gear` (stats en plus, effets « proc »,
  paliers de panoplie) lu par `Combat`. Fonte d'un objet brisé : `GameState.melt()` / `Craft.melt_return()`.
  Les classes appelées par un script `-s` (simulation) passent par `Gear.db()` au lieu du nom `Data`.
- Niveaux (héros et forgeron) : `data/progression.json` (`Progress.xp_needed()` / `add()`), XP des monstres = champ
  `xp` de `monsters.json` (`GameState.note_victory()`), XP de forge = `GameState.note_craft()` ; `GameState.base_stats()`
  = base + gains de niveau (à utiliser pour tout nouveau combat), `rank_bonus()` → `Craft.enchant()`. Fiche :
  onglet « Personnage » de l'inventaire (`show_sheet()`).
- Listes qui défilent au doigt : `TouchScroll.pass_through(scroll)` après avoir rempli la liste (sinon un bouton
  ou un `Control` retient le glissement et seule la barre fait défiler).
- Sauvegarde : `GameState.save()` → `user://sauvegarde.json` + copie dans le `localStorage` sur le web (`WEB_KEY`,
  la plus récente selon `saved_at` est reprise) (`SAVE_VERSION`, `to_dict()` / `from_dict()`), appelée après
  un craft, un changement d'équipement et au retour de donjon ; jamais quand le jeu est lancé par `-s` (tests, captures).
- Guide des actions (bouton du menu) : `data/guide.json` (une section `title` + `text` par entrée, dans l'ordre du
  fichier) ; à tenir à jour quand une action, un écran ou une règle visible change.
- Écran : taille de base 540 × 540 qui s'étire (`aspect = expand`) : le petit côté fait toujours 540, debout comme couché.
  Tout écran doit tenir sur 540 de large ; boutons d'au moins 56 de haut (doigt).

## Fin d'étape

Résume ce qui marche, ce qui reste à faire, et propose la prochaine étape.
