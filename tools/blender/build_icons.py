"""Icônes des objets et matériaux (et le corps de l'écran d'équipement), faites dans Blender.

blender -b --factory-startup --python tools/blender/build_icons.py -- <dossier de sortie> [noms...]
Noms : voir ICONS en bas du fichier (tous si aucun). Réutilise les outils de build_sprites.py.
Vue de face, presque à plat, fond transparent.
"""

import math
import os
import sys

import bpy

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from build_sprites import (  # noqa: E402
    axe, dagger, glow_cracks, group, material, obsidian_sword, part, render, reset, setup_scene,
    spear, sword, tube,
)

ICON_SIZE = 256


def icon_scene(ortho=3.0, target_z=0.0):
    setup_scene(target_z, ortho, tilt=1.5, size=ICON_SIZE)


def metals():
    return dict(
        steel=material("acier", (0.72, 0.74, 0.8), 0.28, metal=0.9),
        leather=material("cuir", (0.3, 0.18, 0.1), 0.7),
        gold=material("or", (0.95, 0.7, 0.25), 0.3, metal=1.0),
    )


def diagonal(build, mats, length, shift=(0.0, 0.0)):
    """Arme posée en diagonale, comme dans les jeux de rôle."""
    held = group("arme")
    build(held, mats)
    held.location = (-length * 0.35 + shift[0], 0, -length * 0.35 + shift[1])
    held.rotation_euler = (0, math.radians(45), 0)
    icon_scene(length * 1.05)


def iron_sword():
    diagonal(sword, metals(), 2.1)


def steel_sword():
    mats = metals()
    mats["steel"] = material("acier_bleu", (0.6, 0.7, 0.9), 0.15, metal=1.0)
    diagonal(sword, mats, 2.1)


def copper_dagger():
    diagonal(dagger, metals(), 1.1)


def fang_axe():
    diagonal(axe, metals(), 2.2, (0.2, 0.63))  # la tête dépasse sur le côté : on recentre


def iron_helmet():
    m = metals()
    dark = material("fente", (0.03, 0.03, 0.04), 0.9)
    red = material("plumet", (0.6, 0.08, 0.08), 0.7)
    part("sphere", (0, 0, 0), (0.8, 0.8, 0.85), m["steel"])
    part("cyl", (0, 0, -0.35), (0.88, 0.88, 0.1), m["gold"])
    part("cube", (0, -0.78, 0.05), (0.45, 0.05, 0.06), dark, smooth=False)  # fente des yeux
    part("cube", (0, -0.8, -0.2), (0.06, 0.04, 0.22), m["steel"], smooth=False)  # nasal
    part("cube", (0, 0, 0.95), (0.08, 0.55, 0.22), red, smooth=False, bevel=0.05)  # cimier
    icon_scene(2.4, 0.1)


def silver_chestplate(silver=None):
    m = metals()
    silver = silver or material("argent", (0.85, 0.86, 0.9), 0.2, metal=1.0)
    part("sphere", (0, 0, 0), (0.75, 0.42, 0.95), silver)
    part("cyl", (0, -0.02, -0.45), (0.72, 0.4, 0.08), m["gold"])  # ceinture dorée
    part("cyl", (0, -0.4, 0.2), (0.06, 0.06, 0.45), m["gold"])  # arête du torse
    for side in (-1, 1):
        part("sphere", (side * 0.72, 0, 0.6), (0.33, 0.33, 0.28), silver)  # épaulières
    icon_scene(2.6, 0.05)


def iron_bracers(body=None):
    m = metals()
    body = body or m["steel"]
    for side in (-1, 1):
        part("cyl", (side * 0.4, 0, 0), (0.3, 0.3, 0.6), body, rot=(0, side * 10, 0))
        for z in (-0.35, 0.35):
            part("cyl", (side * 0.4 + side * z * 0.18, 0, z), (0.32, 0.32, 0.07), m["leather"],
                 rot=(0, side * 10, 0))
    icon_scene(2.2)


def copper_ring():
    copper = material("cuivre", (0.85, 0.45, 0.25), 0.25, metal=1.0)
    gem = material("braise", (1.0, 0.35, 0.05), 0.1, emit=(1.0, 0.35, 0.05), strength=2)
    part("torus", (0, 0, -0.1), (0.6, 0.6, 0.6), copper, rot=(80, 0, 0))
    part("ico", (0, -0.05, 0.55), (0.2, 0.2, 0.2), gem, smooth=False)
    icon_scene(1.8, 0.1)


def iron_shield(face=None):
    m = metals()
    wood = face or material("bois", (0.42, 0.26, 0.12), 0.8, bump=0.2)
    part("cyl", (0, 0, 0), (0.9, 0.9, 0.08), wood, rot=(90, 0, 0))
    part("torus", (0, -0.02, 0), (0.88, 0.88, 0.4), m["steel"], rot=(90, 0, 0))
    part("sphere", (0, -0.1, 0), (0.25, 0.15, 0.25), m["gold"])  # bosse
    icon_scene(2.2)


def iron_greaves():
    m = metals()
    for side in (-1, 1):
        part("cyl", (side * 0.32, 0, 0.1), (0.22, 0.22, 0.75), m["steel"])
        part("sphere", (side * 0.32, -0.12, 0.25), (0.2, 0.15, 0.18), m["gold"])  # genoux
    part("cyl", (0, 0, 0.85), (0.6, 0.3, 0.1), m["leather"])
    icon_scene(2.3, 0.1)


def iron_boots(hide=None):
    """Deux bottes vues de profil, pointe vers la droite."""
    m = metals()
    hide = hide or m["leather"]
    for k, (x, z) in enumerate(((-0.25, 0.1), (0.15, -0.1))):
        part("cyl", (x, k * 0.3, z + 0.3), (0.2, 0.2, 0.42), hide)
        part("sphere", (x + 0.22, k * 0.3, z - 0.15), (0.42, 0.22, 0.17), hide)
        part("cyl", (x, k * 0.3, z + 0.7), (0.23, 0.23, 0.07), m["steel"])
        part("sphere", (x + 0.55, k * 0.3, z - 0.13), (0.14, 0.18, 0.13), m["steel"])  # bout ferré
    icon_scene(2.0)


def ore(fleck_color):
    rock = material("roche", (0.25, 0.24, 0.23), 0.9, bump=0.8)
    fleck = material("eclat", fleck_color, 0.25, metal=1.0)
    part("ico", (0, 0, 0), (0.8, 0.7, 0.6), rock, smooth=False, rocky=0.15)
    for x, z, r in ((-0.3, 0.2, 0.18), (0.25, 0.3, 0.14), (0.1, -0.2, 0.2), (0.45, -0.05, 0.12)):
        part("ico", (x, -0.55, z), (r, r, r), fleck, smooth=False)
    icon_scene(2.0)


def copper_ore():
    ore((0.9, 0.45, 0.2))


def iron_ore():
    ore((0.6, 0.3, 0.2))


def ingot(color):
    metal = material("lingot", color, 0.2, metal=1.0)
    part("ingot", (0, 0, 0), (0.9, 0.55, 1.0), metal, rot=(0, 0, 45), smooth=False, bevel=0.03)
    icon_scene(1.8)


def silver_ingot():
    ingot((0.85, 0.86, 0.9))


def steel_ingot():
    ingot((0.55, 0.62, 0.75))


def wolf_fang():
    bone = material("os", (0.95, 0.92, 0.82), 0.4)
    tube([(-0.5, 0, -0.5), (0.0, 0, -0.2), (0.3, 0, 0.3), (0.35, 0, 0.7)], 0.22, bone,
         taper=(1.0, 0.05))
    icon_scene(1.9, 0.1)


def ember_stone():
    gem = material("braise", (0.8, 0.18, 0.02), 0.15, emit=(1.0, 0.3, 0.02), strength=0.5)
    part("ico", (0, 0, 0), (0.6, 0.5, 0.75), gem, smooth=False)
    icon_scene(1.9)


def small_potion():
    glass = material("verre", (0.9, 0.95, 1.0), 0.05)
    red = material("potion", (0.85, 0.08, 0.12), 0.2, emit=(0.8, 0.05, 0.1), strength=0.5)
    cork = material("bouchon", (0.6, 0.42, 0.25), 0.8)
    part("sphere", (0, 0, -0.2), (0.62, 0.62, 0.62), red)
    part("cyl", (0, 0, 0.55), (0.2, 0.2, 0.3), glass)
    part("cyl", (0, 0, 0.9), (0.17, 0.17, 0.1), cork)
    part("sphere", (-0.25, -0.5, 0.05), (0.1, 0.06, 0.16), glass)  # reflet
    icon_scene(2.0, 0.1)


def hunting_spear():
    diagonal(spear, metals(), 2.6, (0.25, 0.15))


def obsidian_blade():
    diagonal(obsidian_sword, metals(), 2.1)


def boar_hide_boots():
    iron_boots(material("cuir_sanglier", (0.25, 0.15, 0.09), 0.9, bump=0.8))


def silk_bracers():
    iron_bracers(material("soie", (0.9, 0.88, 0.95), 0.4, bump=0.3))


def scales():
    mat = material("ecailles", (0.3, 0.07, 0.05), 0.6, bump=0.9)
    glow_cracks(mat, (1.0, 0.35, 0.03), scale=6.0)
    return mat


def drake_scale_shield():
    iron_shield(scales())


def drake_scale_mail():
    silver_chestplate(scales())


def oak_wood():
    bark = material("ecorce", (0.3, 0.2, 0.12), 0.95, bump=1.0)
    rings = material("cernes", (0.75, 0.55, 0.32), 0.8, bump=0.3)
    part("cyl", (0, 0, 0), (0.45, 0.45, 0.8), bark, rot=(0, 70, 20), rocky=0.05)
    part("cyl", (-0.27, -0.1, -0.1), (0.42, 0.42, 0.02), rings, rot=(0, 70, 20))
    icon_scene(2.0)


def boar_hide():
    hide = material("peau", (0.3, 0.18, 0.1), 0.95, bump=1.2)
    inside = material("dessous", (0.7, 0.55, 0.4), 0.8)
    part("sphere", (0, 0, 0), (0.85, 0.65, 0.15), hide, rot=(70, 0, 10), rocky=0.15)
    part("sphere", (0.2, -0.25, -0.35), (0.5, 0.4, 0.08), inside, rot=(60, 0, 25))  # coin replié
    icon_scene(2.0)


def spider_silk():
    silk = material("soie", (0.92, 0.9, 0.97), 0.4, emit=(0.8, 0.8, 1.0), strength=0.1)
    wood = material("bois", (0.42, 0.26, 0.12), 0.8)
    part("cyl", (0, 0, 0), (0.15, 0.15, 0.75), wood)  # bobine
    for z in (-0.7, 0.7):
        part("cyl", (0, 0, z), (0.5, 0.5, 0.06), wood)
    part("cyl", (0, 0, 0), (0.42, 0.42, 0.6), silk)
    tube([(0.42, -0.1, -0.2), (0.6, -0.3, -0.6), (0.4, -0.4, -0.9)], 0.02, silk, taper=(1, 1))
    icon_scene(2.0)


def obsidian():
    black = material("obsidienne", (0.03, 0.02, 0.04), 0.05, metal=0.3,
                     emit=(0.5, 0.1, 0.6), strength=0.07)
    part("ico", (0, 0, 0), (0.55, 0.45, 0.8), black, rot=(0, 15, 0), smooth=False)
    part("ico", (0.45, -0.1, -0.45), (0.3, 0.25, 0.35), black, rot=(20, 0, 30), smooth=False)
    icon_scene(2.0)


def drake_scale():
    part("cone", (0, 0, 0), (0.6, 0.12, 0.85), scales(), rot=(-10, 0, 180), rocky=0.02)
    icon_scene(2.0)


def body():
    """Mannequin de face, gris, pour le fond de l'écran d'équipement."""
    wood = material("mannequin", (0.35, 0.33, 0.32), 0.8, bump=0.1)
    part("sphere", (0, 0, 3.05), (0.38, 0.38, 0.45), wood)  # tête
    part("cyl", (0, 0, 2.55), (0.12, 0.12, 0.15), wood)  # cou
    part("sphere", (0, 0, 1.85), (0.62, 0.35, 0.7), wood)  # torse
    part("sphere", (0, 0, 1.1), (0.5, 0.3, 0.3), wood)  # bassin
    for side in (-1, 1):
        part("sphere", (side * 0.72, 0, 2.35), (0.2, 0.2, 0.2), wood)  # épaules
        part("cyl", (side * 0.8, 0, 1.98), (0.12, 0.12, 0.4), wood, rot=(0, -side * 12, 0))
        part("sphere", (side * 0.88, 0, 1.6), (0.12, 0.12, 0.12), wood)  # coudes
        part("cyl", (side * 0.93, 0, 1.22), (0.1, 0.1, 0.38), wood, rot=(0, -side * 6, 0))
        part("sphere", (side * 0.98, 0, 0.8), (0.13, 0.11, 0.15), wood)  # mains
        part("cyl", (side * 0.25, 0, 0.55), (0.15, 0.15, 0.5), wood)  # jambes
        part("sphere", (side * 0.25, -0.12, 0.05), (0.16, 0.26, 0.09), wood)  # pieds
    setup_scene(1.7, 3.8, tilt=1.0, size=512)


ICONS = {
    "iron_sword": iron_sword, "steel_sword": steel_sword, "copper_dagger": copper_dagger,
    "fang_axe": fang_axe, "iron_helmet": iron_helmet, "silver_chestplate": silver_chestplate,
    "iron_bracers": iron_bracers, "copper_ring": copper_ring, "iron_shield": iron_shield,
    "iron_greaves": iron_greaves, "iron_boots": iron_boots,
    "copper_ore": copper_ore, "iron_ore": iron_ore, "silver_ingot": silver_ingot,
    "steel_ingot": steel_ingot, "wolf_fang": wolf_fang, "ember_stone": ember_stone,
    "small_potion": small_potion, "body": body,
    "hunting_spear": hunting_spear, "obsidian_blade": obsidian_blade,
    "boar_hide_boots": boar_hide_boots, "silk_bracers": silk_bracers,
    "drake_scale_shield": drake_scale_shield, "drake_scale_mail": drake_scale_mail,
    "oak_wood": oak_wood, "boar_hide": boar_hide, "spider_silk": spider_silk,
    "obsidian": obsidian, "drake_scale": drake_scale,
}


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out_dir = os.path.abspath(args[0] if args else "assets/icons")
    for name in args[1:] or list(ICONS):
        reset()
        ICONS[name]()
        render(os.path.join(out_dir, name + ".png"))
        print("Rendu :", name)


main()
