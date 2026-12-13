"""Fonds des donjons (vus en perspective, comme si on y était), faits dans Blender.

blender -b --factory-startup --python tools/blender/build_backgrounds.py -- <dossier> [noms...]
Noms : voir BACKGROUNDS en bas du fichier (tous si aucun). Image en hauteur (téléphone debout) ;
le sol arrive vers le tiers de l'image, là où le monstre se tient dans le duel.
"""

import os
import random
import sys

import bpy
from mathutils import Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from build_sprites import glow_cracks, material, part, render, reset, tube  # noqa: E402

WIDTH = 540
HEIGHT = 960
SAMPLES = 40


def scene_setup(world_color, strength, cam_z=3.0, look_z=-0.6, lens=26):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = SAMPLES
    scene.cycles.use_denoising = True
    scene.render.resolution_x = WIDTH
    scene.render.resolution_y = HEIGHT
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("monde")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (*world_color, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = strength
    cam_data = bpy.data.cameras.new("camera")
    cam_data.lens = lens
    cam = bpy.data.objects.new("camera", cam_data)
    bpy.context.collection.objects.link(cam)
    scene.camera = cam
    cam.location = (0, -9, cam_z)
    direction = Vector((0, 4, look_z)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def light(kind, loc, power, color, size=1.0, target=(0, 4, 0)):
    data = bpy.data.lights.new("lumiere", kind)
    data.energy = power
    data.color = color
    if kind in ("AREA", "POINT", "SPOT"):
        data.shadow_soft_size = size
    obj = bpy.data.objects.new("lumiere", data)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    direction = Vector(target) - obj.location
    obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def ground(mat, size=60):
    bpy.ops.mesh.primitive_plane_add(size=size, location=(0, 10, 0))
    bpy.context.active_object.data.materials.append(mat)


# ---------- la mine ----------

def mine():
    rand = random.Random(3)
    rock = material("roche", (0.2, 0.17, 0.14), 0.95, bump=1.0)
    floor = material("sol", (0.22, 0.18, 0.14), 0.95, bump=0.8)
    wood = material("poutre", (0.32, 0.2, 0.1), 0.85, bump=0.4)
    iron = material("rail", (0.35, 0.33, 0.32), 0.4, metal=0.8)
    lamp = material("lanterne", (1.0, 0.7, 0.3), 0.3, emit=(1.0, 0.65, 0.25), strength=12)
    ground(floor)
    for k in range(9):  # galerie : parois de roche, cadres de bois, lanternes
        y = -2 + k * 3.2
        for side in (-1, 1):
            for j in range(3):
                r = rand.uniform(1.2, 2.0)
                part("ico", (side * (3.2 + rand.uniform(0, 0.8)), y + j * 1.1, rand.uniform(0.5, 4)),
                     (r, r, r * 1.3), rock, smooth=False, rocky=0.4)
            part("cube", (side * 2.4, y, 1.8), (0.14, 0.14, 1.8), wood, smooth=False, bevel=0.02)
        part("cube", (0, y, 3.65), (2.6, 0.16, 0.16), wood, smooth=False, bevel=0.02)
        part("ico", (0, y, 5.2), (3.5, 1.8, 1.3), rock, smooth=False, rocky=0.4)  # plafond
        if k % 2 == 0:
            side = 1 if k % 4 == 0 else -1
            part("sphere", (side * 2.15, y - 0.2, 2.9), (0.12, 0.12, 0.16), lamp)
            light("POINT", (side * 2.0, y - 0.4, 2.8), 120, (1.0, 0.65, 0.3), 0.3)
        part("cube", (0, y + 1.6, 0.03), (1.1, 0.12, 0.04), wood, smooth=False)  # traverse
    for side in (-1, 1):
        part("cube", (side * 0.7, 10, 0.08), (0.05, 14, 0.05), iron, smooth=False)  # rails
    for x, y, r in ((-1.6, 1.0, 0.4), (1.7, 3.5, 0.5), (-1.3, 6.0, 0.35), (1.5, -0.5, 0.3)):
        part("ico", (x, y, r * 0.5), (r, r, r * 0.8), rock, smooth=False, rocky=0.2)  # cailloux
    scene_setup((0.02, 0.02, 0.03), 0.4)


# ---------- la forêt ----------

def tree(x, y, height, rand, bark, leaves):
    part("cyl", (x, y, height / 2), (0.35 + height * 0.03, 0.35 + height * 0.03, height / 2), bark,
         rocky=0.08)
    for k in range(4):
        r = rand.uniform(1.4, 2.2)
        part("ico", (x + rand.uniform(-1, 1), y + rand.uniform(-0.6, 0.6), height + rand.uniform(-0.4, 1.2)),
             (r, r, r * 0.8), leaves, rocky=0.3)


def forest():
    rand = random.Random(5)
    grass = material("herbe", (0.07, 0.16, 0.05), 0.95, bump=1.0)
    path = material("chemin", (0.16, 0.11, 0.06), 0.95, bump=1.0)
    bark = material("ecorce", (0.22, 0.14, 0.08), 0.95, bump=1.0)
    leaves = [material("feuillage%d" % i, c, 0.9, bump=0.6)
              for i, c in enumerate(((0.1, 0.3, 0.08), (0.16, 0.36, 0.1), (0.08, 0.24, 0.1)))]
    shroom = material("champignon", (0.75, 0.12, 0.1), 0.5)
    dots = material("points", (0.95, 0.95, 0.9), 0.5)
    fern = material("fougere", (0.15, 0.38, 0.1), 0.9)
    ground(grass)
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 6, 0.02))
    clearing = bpy.context.active_object
    clearing.scale = (1.8, 34, 1)
    clearing.data.materials.append(path)
    for k in range(14):  # arbres de chaque côté, de plus en plus loin
        y = -1 + k * 2.2
        for side in (-1, 1):
            x = side * rand.uniform(3.2, 5.5)
            tree(x, y + rand.uniform(-0.6, 0.6), rand.uniform(4.5, 7), rand, bark,
                 rand.choice(leaves))
    for k in range(5):  # le fond : une rangée d'arbres qui ferme la clairière
        tree(-4 + k * 2, 26 + rand.uniform(0, 2), rand.uniform(5, 7), rand, bark, leaves[2])
    for k in range(12):  # fougères et champignons
        x = rand.choice((-1, 1)) * rand.uniform(2.0, 3.2)
        y = rand.uniform(-1, 14)
        part("ico", (x, y, 0.3), (0.6, 0.6, 0.4), fern, rocky=0.3)
        if k % 3 == 0:
            part("cyl", (x * 0.85, y - 0.5, 0.15), (0.05, 0.05, 0.15), dots)
            part("sphere", (x * 0.85, y - 0.5, 0.32), (0.18, 0.18, 0.1), shroom)
    # Soleil couchant derrière les arbres, ciel bleu-vert qui éclaire doucement.
    light("SUN", (2, 20, 10), 3.0, (1.0, 0.85, 0.6), target=(0, 0, 0))
    light("AREA", (0, -6, 6), 300, (0.7, 0.85, 1.0), 8, target=(0, 4, 0))
    scene_setup((0.3, 0.45, 0.4), 0.6)


# ---------- le volcan ----------

def volcano():
    rand = random.Random(7)
    basalt = material("basalte", (0.08, 0.07, 0.07), 0.9, bump=1.0)
    glow_cracks(basalt, (0.6, 0.12, 0.01), scale=12.0)
    rock = material("roche", (0.1, 0.08, 0.07), 0.9, bump=1.0)
    lava = material("lave", (0.9, 0.25, 0.02), 0.4, emit=(1.0, 0.25, 0.02), strength=1.1, bump=0.5)
    ember = material("braise", (1.0, 0.5, 0.05), 0.3, emit=(1.0, 0.5, 0.05), strength=8)
    ground(basalt)
    for side in (-1, 1):  # deux rivières de lave le long du chemin
        bpy.ops.mesh.primitive_plane_add(size=1, location=(side * 3.2, 10, 0.03))
        river = bpy.context.active_object
        river.scale = (1.4, 30, 1)
        river.data.materials.append(lava)
    for k in range(12):  # rochers et piliers de part et d'autre
        y = -1 + k * 2.6
        for side in (-1, 1):
            r = rand.uniform(0.8, 1.8)
            part("ico", (side * rand.uniform(5.0, 7.0), y, r * 0.8), (r, r, r * rand.uniform(1.2, 2.5)),
                 rock, smooth=False, rocky=0.5)
    part("cone", (2, 40, 3), (14, 8, 9), rock, smooth=False, rocky=1.0)  # le volcan au fond
    part("sphere", (2, 38, 12), (2.5, 1.5, 0.6), lava)  # cratère rougeoyant
    for k in range(25):  # braises qui volent
        part("sphere", (rand.uniform(-4, 4), rand.uniform(0, 20), rand.uniform(0.5, 6)),
             [rand.uniform(0.03, 0.07)] * 3, ember)
    light("POINT", (-3, 3, 1.5), 150, (1.0, 0.4, 0.1), 2)
    light("POINT", (3, 8, 1.5), 150, (1.0, 0.4, 0.1), 2)
    light("AREA", (0, -6, 6), 150, (1.0, 0.6, 0.45), 8)
    scene_setup((0.14, 0.035, 0.02), 0.7)


BACKGROUNDS = {"old_mine": mine, "dark_forest": forest, "sleeping_volcano": volcano}


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out_dir = os.path.abspath(args[0] if args else "assets/backgrounds")
    for name in args[1:] or list(BACKGROUNDS):
        reset()
        BACKGROUNDS[name]()
        render(os.path.join(out_dir, name + ".png"))
        print("Rendu :", name)


main()
