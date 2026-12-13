"""Construit les personnages du duel dans Blender et les rend en images (fond transparent).

blender -b --factory-startup --python tools/blender/build_sprites.py -- <dossier de sortie> [noms...]
Noms : voir MODELS en bas du fichier (tous si aucun).
Rendu Cycles sur le processeur, caméra orthographique un peu plongeante, contour Freestyle.
Les monstres regardent la caméra ; le héros lui tourne le dos (il fait face au monstre).
"""

import math
import os
import sys

import bpy

SIZE = 512
SAMPLES = 48


# ---------- outils ----------

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, color, rough=0.6, emit=None, strength=4.0, bump=0.0, metal=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if emit:
        bsdf.inputs["Emission Color"].default_value = (*emit, 1)
        bsdf.inputs["Emission Strength"].default_value = strength
    if bump > 0:
        # Pierre / fourrure : relief tiré d'un bruit.
        noise = nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = 6.0
        noise.inputs["Detail"].default_value = 8.0
        bmp = nodes.new("ShaderNodeBump")
        bmp.inputs["Strength"].default_value = bump
        links.new(noise.outputs["Fac"], bmp.inputs["Height"])
        links.new(bmp.outputs["Normal"], bsdf.inputs["Normal"])
        # Un peu de variation de couleur.
        ramp = nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].color = (*[c * 0.75 for c in color], 1)
        ramp.color_ramp.elements[1].color = (*[min(1, c * 1.15) for c in color], 1)
        links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
        links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def glow_cracks(mat, glow, scale=3.0):
    """Fissures lumineuses (runes) : les bords d'un Voronoï deviennent lumineux."""
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes["Principled BSDF"]
    vor = nodes.new("ShaderNodeTexVoronoi")
    vor.feature = "DISTANCE_TO_EDGE"
    vor.inputs["Scale"].default_value = scale
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (1, 1, 1, 1)
    ramp.color_ramp.elements[1].position = 0.04
    ramp.color_ramp.elements[1].color = (0, 0, 0, 1)
    links.new(vor.outputs["Distance"], ramp.inputs["Fac"])
    bsdf.inputs["Emission Color"].default_value = (*glow, 1)
    links.new(ramp.outputs["Color"], bsdf.inputs["Emission Strength"])


def part(kind, loc, scale, mat, rot=(0, 0, 0), smooth=True, subdiv=0, bevel=0.0, parent=None,
         rocky=0.0):
    ops = {
        "sphere": lambda: bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16),
        "cube": bpy.ops.mesh.primitive_cube_add,
        "cone": lambda: bpy.ops.mesh.primitive_cone_add(vertices=24),
        "cyl": lambda: bpy.ops.mesh.primitive_cylinder_add(vertices=24),
        "ico": lambda: bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1),
        "torus": lambda: bpy.ops.mesh.primitive_torus_add(major_radius=1, minor_radius=0.25),
        "ingot": lambda: bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=1, radius2=0.7,
                                                         depth=0.5),
    }
    ops[kind]()
    obj = bpy.context.active_object
    obj.location = loc
    obj.scale = scale
    obj.rotation_euler = [math.radians(a) for a in rot]
    obj.data.materials.append(mat)
    if bevel > 0:
        mod = obj.modifiers.new("biseau", "BEVEL")
        mod.width = bevel
        mod.segments = 3
    if subdiv:
        obj.modifiers.new("lisse", "SUBSURF").levels = subdiv
    if rocky > 0:
        # Bloc de pierre irrégulier : on découpe finement puis on bosselle avec un bruit.
        cut = obj.modifiers.new("decoupe", "SUBSURF")
        cut.subdivision_type = "SIMPLE"
        cut.levels = cut.render_levels = 4
        tex = bpy.data.textures.new("bosses", "CLOUDS")
        tex.noise_scale = 0.6
        bumps = obj.modifiers.new("bosses", "DISPLACE")
        bumps.texture = tex
        bumps.texture_coords = "GLOBAL"
        bumps.strength = rocky
        bumps.mid_level = 0.5
    if smooth:
        bpy.ops.object.shade_smooth()
    if parent:
        obj.parent = parent
    return obj


def tube(points, radius, mat, taper=(1.0, 0.1), parent=None):
    """Queue, moustaches... : une courbe avec une épaisseur qui diminue."""
    curve = bpy.data.curves.new("tube", "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = radius
    curve.bevel_resolution = 4
    spline = curve.splines.new("NURBS")
    spline.points.add(len(points) - 1)
    for i, p in enumerate(points):
        spline.points[i].co = (*p, 1)
        t = i / (len(points) - 1)
        spline.points[i].radius = taper[0] + (taper[1] - taper[0]) * t
    spline.use_endpoint_u = True
    spline.order_u = 3
    obj = bpy.data.objects.new("tube", curve)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    obj.parent = parent
    return obj


def group(name):
    empty = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(empty)
    return empty


def setup_scene(target_z, ortho, back_view=False, tilt=5.0, size=SIZE):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = SAMPLES
    scene.cycles.use_denoising = True
    scene.render.resolution_x = size
    scene.render.resolution_y = size
    scene.render.film_transparent = True
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    # Contour dessiné (style illustration).
    scene.render.use_freestyle = True
    scene.render.line_thickness_mode = "ABSOLUTE"
    scene.render.line_thickness = 1.6
    settings = scene.view_layers[0].freestyle_settings
    lineset = settings.linesets[0] if settings.linesets else settings.linesets.new("contour")
    if lineset.linestyle is None:
        lineset.linestyle = bpy.data.linestyles.new("contour")
    lineset.linestyle.color = (0.08, 0.06, 0.05)
    lineset.select_by_visibility = True
    lineset.select_crease = False

    world = bpy.data.worlds.new("monde")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.35, 0.33, 0.4, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.6

    cam_data = bpy.data.cameras.new("camera")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho
    cam = bpy.data.objects.new("camera", cam_data)
    bpy.context.collection.objects.link(cam)
    scene.camera = cam
    cam.location = (0, -12, target_z + tilt)
    look_at(cam, (0, 0, target_z))

    # Lumière principale chaude devant à gauche, contre-jour froid derrière (silhouette).
    add_light("principale", "AREA", (-4, -6, 7), 900, (1.0, 0.92, 0.8), 5)
    add_light("contre", "AREA", (3, 6, 6), 700, (0.6, 0.75, 1.0), 4)
    add_light("douce", "AREA", (5, -5, 2), 250, (0.9, 0.9, 1.0), 6)
    if back_view:
        add_light("dos", "AREA", (0, -6, 4), 400, (1.0, 0.85, 0.7), 4)


def add_light(name, kind, loc, power, color, size):
    data = bpy.data.lights.new(name, kind)
    data.energy = power
    data.color = color
    data.size = size
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    look_at(obj, (0, 0, 1))


def look_at(obj, target):
    from mathutils import Vector
    direction = Vector(target) - obj.location
    obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


# ---------- personnages ----------

def eye(x, y, z, r, mat_eye, mat_shine, parent=None):
    part("sphere", (x, y, z), (r, r, r), mat_eye, parent=parent)
    part("sphere", (x - r * 0.3, y - r * 0.8, z + r * 0.35), [r * 0.3] * 3, mat_shine, parent=parent)


def giant_rat():
    fur = material("fourrure", (0.33, 0.25, 0.2), 0.8, bump=0.25)
    belly = material("ventre", (0.62, 0.52, 0.42), 0.8, bump=0.15)
    pink = material("rose", (0.85, 0.5, 0.5), 0.5)
    black = material("oeil", (0.3, 0.0, 0.0), 0.1, emit=(1.0, 0.08, 0.0), strength=3)
    tooth_dark = material("sourcil", (0.12, 0.08, 0.06), 0.8)
    shine = material("reflet", (1, 1, 1), 0.1, emit=(1, 1, 1), strength=2)
    tooth = material("dent", (0.95, 0.9, 0.75), 0.3)
    root = group("rat")
    part("sphere", (0, 0.35, 0.75), (0.85, 1.05, 0.72), fur, parent=root)
    part("sphere", (0, -0.15, 0.62), (0.6, 0.55, 0.5), belly, parent=root)
    part("sphere", (0, -0.6, 1.1), (0.55, 0.62, 0.5), fur, parent=root)
    part("sphere", (0, -1.08, 0.98), (0.3, 0.42, 0.26), fur, parent=root)  # museau
    part("sphere", (0, -1.48, 1.0), (0.1, 0.08, 0.08), pink, parent=root)  # nez
    for side in (-1, 1):
        part("sphere", (side * 0.42, -0.45, 1.55), (0.3, 0.07, 0.3), fur, rot=(0, side * 15, 0),
             parent=root)
        part("sphere", (side * 0.42, -0.5, 1.55), (0.22, 0.04, 0.22), pink, rot=(0, side * 15, 0),
             parent=root)
        eye(side * 0.22, -1.1, 1.24, 0.1, black, shine, parent=root)
        part("cube", (side * 0.22, -1.17, 1.38), (0.13, 0.03, 0.03), tooth_dark, smooth=False,
             rot=(0, side * -25, 0), parent=root)  # sourcils froncés
        part("sphere", (side * 0.38, -0.55, 0.12), (0.16, 0.22, 0.1), pink, parent=root)  # pattes
        part("sphere", (side * 0.55, 0.6, 0.15), (0.2, 0.28, 0.12), pink, parent=root)
        for k in (-1, 1):  # moustaches
            tube([(side * 0.15, -1.38, 0.95), (side * 0.5, -1.45, 0.95 + k * 0.08),
                  (side * 0.85, -1.4, 0.9 + k * 0.18)], 0.008, tooth, taper=(1, 0.3))
    part("cube", (-0.045, -1.36, 0.78), (0.04, 0.02, 0.09), tooth, smooth=False, bevel=0.01, parent=root)
    part("cube", (0.045, -1.36, 0.78), (0.04, 0.02, 0.09), tooth, smooth=False, bevel=0.01, parent=root)
    tube([(0.2, 1.3, 0.4), (0.9, 1.7, 0.25), (1.5, 1.3, 0.5), (1.6, 0.6, 1.1), (1.3, 0.2, 1.5)],
         0.09, pink, taper=(1, 0.15))
    root.rotation_euler = (0, 0, math.radians(-20))
    setup_scene(0.8, 3.5)


def cave_wolf():
    fur = material("fourrure", (0.3, 0.33, 0.4), 0.85, bump=0.35)
    light = material("poitrail", (0.72, 0.72, 0.76), 0.85, bump=0.3)
    dark = material("sombre", (0.1, 0.1, 0.12), 0.6)
    eye_mat = material("oeil", (0.9, 0.7, 0.1), 0.2, emit=(1.0, 0.75, 0.1), strength=4)
    shine = material("reflet", (1, 1, 1), 0.1, emit=(1, 1, 1), strength=2)
    fang = material("croc", (0.95, 0.93, 0.85), 0.3)
    mouth = material("gueule", (0.45, 0.08, 0.1), 0.5)
    root = group("loup")
    # Ramassé, prêt à bondir : avant du corps bas, épaules massives, tête baissée.
    part("sphere", (0, 0.75, 1.15), (0.6, 1.0, 0.58), fur, rot=(-8, 0, 0), parent=root)  # corps
    part("sphere", (0, -0.2, 1.25), (0.75, 0.7, 0.75), fur, parent=root)  # épaules
    part("sphere", (0, -0.55, 1.6), (0.68, 0.45, 0.55), light, rot=(20, 0, 0), parent=root)  # col
    part("sphere", (0, -0.75, 1.65), (0.5, 0.5, 0.45), fur, parent=root)  # tête
    part("sphere", (0, -1.2, 1.5), (0.26, 0.45, 0.22), light, rot=(-10, 0, 0), parent=root)
    part("sphere", (0, -1.12, 1.36), (0.22, 0.38, 0.1), mouth, parent=root)  # gueule ouverte
    part("sphere", (0, -1.62, 1.6), (0.1, 0.08, 0.08), dark, parent=root)  # truffe
    for side in (-1, 1):
        part("cone", (side * 0.3, -0.6, 2.12), (0.17, 0.08, 0.32), fur, rot=(-15, side * 18, 0),
             smooth=False, parent=root)
        part("cone", (side * 0.3, -0.66, 2.08), (0.09, 0.04, 0.2), mouth, rot=(-15, side * 18, 0),
             smooth=False, parent=root)
        eye(side * 0.2, -1.12, 1.82, 0.08, eye_mat, shine, parent=root)
        part("cube", (side * 0.2, -1.17, 1.93), (0.12, 0.03, 0.03), dark, smooth=False,
             rot=(0, side * -22, 0), parent=root)  # sourcils
        for dx, dz in ((0.12, 0), (0.04, 0)):
            part("cone", (side * dx, -1.5, 1.43 + dz), (0.025, 0.025, 0.08), fang, rot=(180, 0, 0),
                 parent=root)
        part("cone", (side * 0.1, -1.42, 1.28), (0.02, 0.02, 0.06), fang, parent=root)
        part("cyl", (side * 0.42, -0.45, 0.42), (0.17, 0.17, 0.42), fur, parent=root)  # pattes
        part("sphere", (side * 0.42, -0.6, 0.07), (0.2, 0.26, 0.1), dark, parent=root)
        part("sphere", (side * 0.45, 1.25, 0.6), (0.25, 0.4, 0.45), fur, parent=root)  # cuisses
        part("cyl", (side * 0.45, 1.35, 0.25), (0.14, 0.14, 0.25), fur, parent=root)
        part("sphere", (side * 0.45, 1.25, 0.07), (0.18, 0.24, 0.09), dark, parent=root)
    tube([(0, 1.6, 1.3), (0.05, 2.1, 1.45), (0.15, 2.45, 1.8), (0.25, 2.6, 2.2)], 0.22, fur,
         taper=(1.0, 0.35), parent=root)  # queue touffue
    root.rotation_euler = (0, 0, math.radians(-35))
    setup_scene(1.1, 4.2)


def golem(stone_color, glow, crystals, scale, crack_glow):
    stone = material("pierre", stone_color, 0.9, bump=1.0)
    glow_cracks(stone, crack_glow)
    dark = material("pierre_sombre", [c * 0.6 for c in stone_color], 0.9, bump=1.0)
    eye_mat = material("oeil", glow, 0.2, emit=glow, strength=1.5)
    crystal = material("cristal", glow, 0.1, emit=glow, strength=1.5)
    root = group("golem")
    rock = dict(smooth=False, bevel=0.12, parent=root, rocky=0.25)
    part("cube", (0, 0.1, 2.2), (0.95, 0.65, 0.75), stone, rot=(3, 0, 2), **rock)  # torse
    part("cube", (0, 0.05, 1.3), (0.7, 0.5, 0.35), dark, rot=(0, 0, -3), **rock)  # bassin
    part("cube", (0, -0.15, 3.25), (0.42, 0.38, 0.36), stone, rot=(0, 0, 6), **rock)  # tête
    part("cube", (0, -0.5, 3.42), (0.4, 0.1, 0.07), dark, rot=(0, 0, 3), **rock)  # arcade
    for side in (-1, 1):
        part("sphere", (side * 0.17, -0.55, 3.27), (0.12, 0.05, 0.08), eye_mat, parent=root)
        part("cube", (side * 1.3, 0.0, 2.75), (0.45, 0.45, 0.4), stone, rot=(0, side * 10, 8), **rock)
        part("cube", (side * 1.45, -0.05, 1.95), (0.32, 0.32, 0.55), dark, rot=(0, side * 6, 0), **rock)
        part("cube", (side * 1.5, -0.15, 1.05), (0.45, 0.42, 0.42), stone, rot=(5, 0, side * 10),
             **rock)  # poings
        part("cube", (side * 0.45, 0.05, 0.5), (0.3, 0.32, 0.5), dark, rot=(0, 0, side * 4), **rock)
        if crystals:
            for k, (dx, h) in enumerate(((0.0, 0.7), (0.25, 0.45), (-0.22, 0.5))):
                part("cone", (side * (1.3 + dx), 0.05 + k * 0.1, 3.3 + h * 0.4), (0.12, 0.12, h),
                     crystal, smooth=False, rot=(k * 8, side * (10 + k * 12), 0), parent=root)
    if crystals:
        for k in range(5):  # couronne
            angle = math.radians(-60 + k * 30)
            part("cone", (math.sin(angle) * 0.35, -0.1, 3.75 + math.cos(angle) * 0.1),
                 (0.07, 0.07, 0.25 + 0.1 * (k == 2)), crystal, smooth=False,
                 rot=(0, math.degrees(angle) * 0.6, 0), parent=root)
    root.scale = (scale, scale, scale)
    root.rotation_euler = (0, 0, math.radians(-15))
    setup_scene(2.0 * scale, 5.4 * scale)


def stone_golem():
    golem((0.16, 0.17, 0.17), (0.2, 0.7, 1.0), False, 1.0, (0.05, 0.18, 0.3))


def ancient_golem():
    golem((0.3, 0.22, 0.16), (1.0, 0.4, 0.05), True, 1.0, (1.0, 0.4, 0.05))


def hero(weapon):
    """Vu de dos (il fait face au monstre, vers +Y) : cape, casque, arme levée.
    `weapon` : "sword", "dagger", "axe" ou "" (poing levé)."""
    tunic = material("tunique", (0.2, 0.3, 0.55), 0.7, bump=0.1)
    cape = material("cape", (0.55, 0.08, 0.08), 0.75, bump=0.15)
    steel = material("acier", (0.72, 0.74, 0.8), 0.28, metal=0.9)
    leather = material("cuir", (0.3, 0.18, 0.1), 0.7)
    trousers = material("pantalon", (0.22, 0.2, 0.22), 0.8)
    gold = material("or", (0.95, 0.7, 0.25), 0.3, metal=1.0)
    skin = material("peau", (0.9, 0.68, 0.52), 0.6)
    root = group("heros")
    part("sphere", (0, 0, 1.55), (0.55, 0.4, 0.6), tunic, parent=root)  # torse
    part("cyl", (0, 0, 1.08), (0.5, 0.38, 0.09), leather, parent=root)  # ceinture
    for side in (-1, 1):
        part("cyl", (side * 0.22, 0, 0.55), (0.17, 0.17, 0.35), trousers, parent=root)  # jambes
        part("sphere", (side * 0.22, 0.05, 0.14), (0.2, 0.28, 0.16), leather, parent=root)  # bottes
        part("sphere", (side * 0.58, 0, 1.98), (0.27, 0.27, 0.22), steel, parent=root)  # épaulières
    # Bras gauche avec un bouclier rond, bras droit levé vers l'avant avec l'épée.
    part("cyl", (-0.72, 0.05, 1.55), (0.12, 0.12, 0.38), tunic, rot=(0, -12, 0), parent=root)
    part("cyl", (-0.92, 0.25, 1.35), (0.5, 0.5, 0.06), steel, rot=(80, 0, -25), parent=root)
    part("cyl", (-0.95, 0.22, 1.35), (0.18, 0.18, 0.08), gold, rot=(80, 0, -25), parent=root)
    part("cyl", (0.72, 0.3, 1.8), (0.12, 0.12, 0.4), tunic, rot=(-60, 20, 0), parent=root)
    part("sphere", (0.82, 0.62, 2.05), (0.14, 0.14, 0.14), skin, parent=root)
    held = group("arme")
    held.parent = root
    held.location = (0.82, 0.66, 2.1)
    held.rotation_euler = (math.radians(-25), math.radians(30), 0)
    WEAPONS.get(weapon, lambda held, mats: None)(held, dict(steel=steel, leather=leather, gold=gold))
    # Tête casquée (grosse : style « chibi », lisible en petit) et cimier.
    part("sphere", (0, 0, 2.45), (0.42, 0.42, 0.42), steel, parent=root)
    part("cyl", (0, 0, 2.3), (0.45, 0.45, 0.05), gold, parent=root)
    part("cube", (0, -0.05, 2.9), (0.05, 0.3, 0.12), cape, smooth=False, bevel=0.03, parent=root)
    cape_obj = part("cube", (0, -0.45, 1.3), (0.6, 0.06, 0.85), cape, rot=(-6, 0, 0),
                    subdiv=2, parent=root)
    taper = cape_obj.modifiers.new("evase", "SIMPLE_DEFORM")
    taper.deform_method = "TAPER"
    taper.factor = -0.5
    taper.deform_axis = "Z"
    cape_obj.modifiers.move(len(cape_obj.modifiers) - 1, 0)
    root.rotation_euler = (0, 0, math.radians(20))  # dos à la caméra, un peu de trois quarts
    setup_scene(1.85, 4.6, back_view=True)


def sword(held, mats):
    part("cyl", (0, 0, 0), (0.06, 0.06, 0.18), mats["leather"], parent=held)
    part("cube", (0, 0, 0.2), (0.3, 0.06, 0.05), mats["gold"], smooth=False, bevel=0.015, parent=held)
    part("cube", (0, 0, 1.0), (0.09, 0.03, 0.78), mats["steel"], smooth=False, bevel=0.015, parent=held)
    part("cone", (0, 0, 1.88), (0.09, 0.03, 0.15), mats["steel"], smooth=False, parent=held)


def dagger(held, mats):
    copper = material("cuivre", (0.85, 0.45, 0.25), 0.3, metal=1.0)
    part("cyl", (0, 0, 0), (0.06, 0.06, 0.15), mats["leather"], parent=held)
    part("cube", (0, 0, 0.17), (0.18, 0.05, 0.04), copper, smooth=False, bevel=0.015, parent=held)
    part("cube", (0, 0, 0.5), (0.08, 0.025, 0.32), copper, smooth=False, bevel=0.015, parent=held)
    part("cone", (0, 0, 0.92), (0.08, 0.025, 0.1), copper, smooth=False, parent=held)


def axe(held, mats):
    wood = material("bois", (0.42, 0.26, 0.12), 0.8, bump=0.2)
    bone = material("os", (0.92, 0.88, 0.75), 0.5)
    part("cyl", (0, 0, 0.5), (0.06, 0.06, 0.75), wood, parent=held)
    part("cube", (0.22, 0, 1.1), (0.22, 0.05, 0.2), mats["steel"], smooth=False, bevel=0.03,
         parent=held)
    part("cyl", (0.42, 0, 1.1), (0.3, 0.3, 0.05), mats["steel"], rot=(90, 0, 0), parent=held)
    for k in range(3):  # crocs de loup sur le tranchant
        part("cone", (0.6 + 0.08 * (k == 1), 0, 0.88 + k * 0.22), (0.05, 0.05, 0.16), bone,
             rot=(0, 100, 0), parent=held)


def spear(held, mats):
    wood = material("bois", (0.42, 0.26, 0.12), 0.8, bump=0.2)
    part("cyl", (0, 0, 0.35), (0.05, 0.05, 1.1), wood, parent=held)
    part("cyl", (0, 0, 1.4), (0.07, 0.07, 0.08), mats["leather"], parent=held)
    part("cone", (0, 0, 1.7), (0.12, 0.04, 0.28), mats["steel"], smooth=False, parent=held)


def obsidian_sword(held, mats):
    black = material("obsidienne", (0.03, 0.02, 0.04), 0.05, metal=0.3,
                     emit=(0.5, 0.1, 0.6), strength=0.07)
    sword(held, dict(mats, steel=black))


def fist(held, mats):
    pass  # mains nues : le poing levé suffit


WEAPONS = {
    "sword": sword, "dagger": dagger, "axe": axe, "spear": spear, "obsidian": obsidian_sword,
    "": fist,
}


def forge_hammer():
    """Marteau de forge debout, tête en haut (le jeu le fait tourner pour frapper)."""
    wood = material("bois", (0.42, 0.26, 0.12), 0.8, bump=0.2)
    iron = material("fer", (0.3, 0.3, 0.33), 0.35, metal=0.9, bump=0.3)
    leather = material("cuir", (0.3, 0.18, 0.1), 0.7)
    part("cyl", (0, 0, 1.2), (0.1, 0.1, 1.2), wood)
    part("cyl", (0, 0, 0.35), (0.12, 0.12, 0.3), leather)
    part("cube", (0, 0, 2.45), (0.55, 0.28, 0.28), iron, smooth=False, bevel=0.06)
    part("cyl", (0.6, 0, 2.45), (0.3, 0.3, 0.08), iron, rot=(0, 90, 0))
    part("cyl", (-0.6, 0, 2.45), (0.24, 0.24, 0.08), iron, rot=(0, 90, 0))
    setup_scene(1.4, 3.4)


def wild_boar():
    fur = material("poil", (0.17, 0.1, 0.06), 0.9, bump=0.6)
    dark = material("crin", (0.12, 0.08, 0.06), 0.9, bump=0.4)
    snout = material("groin", (0.55, 0.35, 0.3), 0.6)
    tusk = material("defense", (0.95, 0.92, 0.82), 0.3)
    eye_mat = material("oeil", (0.4, 0.0, 0.0), 0.2, emit=(1.0, 0.1, 0.0), strength=3)
    shine = material("reflet", (1, 1, 1), 0.1, emit=(1, 1, 1), strength=2)
    root = group("sanglier")
    part("sphere", (0, 0.5, 1.0), (0.8, 1.2, 0.75), fur, parent=root)  # corps
    part("sphere", (0, -0.35, 1.1), (0.75, 0.6, 0.72), fur, parent=root)  # garrot
    part("sphere", (0, -0.85, 0.85), (0.5, 0.55, 0.45), fur, rot=(-15, 0, 0), parent=root)  # tête
    part("cyl", (0, -1.35, 0.72), (0.24, 0.24, 0.12), snout, rot=(80, 0, 0), parent=root)
    for side in (-1, 1):
        eye(side * 0.22, -1.24, 1.05, 0.08, eye_mat, shine, parent=root)
        part("cone", (side * 0.32, -0.7, 1.3), (0.13, 0.06, 0.2), dark, rot=(-20, side * 25, 0),
             parent=root)
        tube([(side * 0.2, -1.3, 0.6), (side * 0.32, -1.45, 0.75), (side * 0.36, -1.42, 1.0)],
             0.06, tusk, taper=(1, 0.2), parent=root)
        for y in (-0.45, 1.1):
            part("cyl", (side * 0.42, y, 0.3), (0.15, 0.15, 0.3), dark, parent=root)
    for k in range(6):  # crinière en pointes sur le dos
        part("cone", (0, -0.4 + k * 0.32, 1.8 - abs(k - 1.5) * 0.06), (0.12, 0.14, 0.35), dark,
             smooth=False, rot=(-15, 0, 0), parent=root)
    root.rotation_euler = (0, 0, math.radians(-30))
    setup_scene(0.9, 3.8)


def giant_spider():
    shell = material("carapace", (0.12, 0.08, 0.15), 0.4, bump=0.3)
    leg_mat = material("pattes", (0.18, 0.12, 0.2), 0.5, bump=0.2)
    mark = material("marque", (0.8, 0.1, 0.1), 0.4, emit=(0.8, 0.05, 0.05), strength=0.6)
    eye_mat = material("yeux", (0.5, 0.0, 0.0), 0.1, emit=(1.0, 0.15, 0.05), strength=4)
    fang = material("crocs", (0.9, 0.85, 0.7), 0.3)
    root = group("araignee")
    part("sphere", (0, 0.75, 1.2), (0.85, 0.95, 0.75), shell, parent=root)  # abdomen
    part("sphere", (0, 0.45, 1.75), (0.18, 0.3, 0.08), mark, rot=(-30, 0, 0), parent=root)
    part("sphere", (0, -0.35, 0.95), (0.5, 0.5, 0.42), shell, parent=root)  # tête
    for i, (x, z, r) in enumerate(((0.12, 1.15, 0.08), (0.28, 1.08, 0.06), (0.06, 1.0, 0.05))):
        for side in (-1, 1):
            part("sphere", (side * x, -0.8, z), (r, r, r), eye_mat, parent=root)
    for side in (-1, 1):
        part("cone", (side * 0.12, -0.8, 0.6), (0.05, 0.05, 0.18), fang, rot=(160, 0, 0),
             parent=root)
        for k in range(4):  # 4 pattes de chaque côté, coudées
            y = -0.5 + k * 0.38
            knee = (side * 1.25, y - 0.2 + k * 0.08, 1.6)
            tube([(side * 0.35, y, 1.0), knee, (side * 1.7, y - 0.3 + k * 0.15, 0.05)], 0.07,
                 leg_mat, taper=(1.0, 0.4), parent=root)
    root.rotation_euler = (0, 0, math.radians(-10))
    setup_scene(0.9, 4.2)


def ancient_treant():
    bark = material("ecorce", (0.3, 0.2, 0.12), 0.95, bump=1.0)
    leaves = material("feuilles", (0.18, 0.4, 0.14), 0.9, bump=0.6)
    leaves2 = material("feuilles2", (0.28, 0.5, 0.16), 0.9, bump=0.6)
    moss = material("mousse", (0.3, 0.45, 0.15), 0.95, bump=0.5)
    glow = material("seve", (0.4, 1.0, 0.3), 0.2, emit=(0.4, 1.0, 0.3), strength=4)
    hole = material("creux", (0.03, 0.02, 0.01), 0.9)
    root = group("ent")
    part("cyl", (0, 0, 1.8), (0.75, 0.6, 1.4), bark, rocky=0.12, parent=root)  # tronc
    part("sphere", (0, -0.52, 2.35), (0.35, 0.12, 0.18), hole, parent=root)  # bouche
    for side in (-1, 1):
        part("sphere", (side * 0.28, -0.6, 2.85), (0.11, 0.06, 0.08), glow, parent=root)
        part("cube", (side * 0.28, -0.62, 3.0), (0.2, 0.05, 0.05), bark, smooth=False,
             rot=(0, side * -20, 0), parent=root)
        # Bras-branches et racines-pieds.
        tube([(side * 0.6, 0, 2.6), (side * 1.3, -0.2, 2.4), (side * 1.6, -0.4, 1.6),
              (side * 1.75, -0.5, 1.0)], 0.2, bark, taper=(1.0, 0.3), parent=root)
        tube([(side * 1.6, -0.4, 1.5), (side * 2.0, -0.5, 1.9)], 0.07, bark, taper=(1, 0.2),
             parent=root)
        for k in range(2):
            tube([(side * 0.5, -0.1 + k * 0.3, 0.6), (side * (0.9 + k * 0.2), -0.3 + k * 0.5, 0.2),
                  (side * (1.2 + k * 0.2), -0.4 + k * 0.6, 0.02)], 0.16, bark, taper=(1, 0.3),
                 parent=root)
    for x, y, z, r, mat in ((0, 0.1, 4.0, 1.2, leaves), (-0.9, 0.2, 3.6, 0.8, leaves2),
                            (0.9, 0.2, 3.7, 0.85, leaves2), (0.3, -0.4, 4.4, 0.7, leaves2),
                            (-0.4, 0.4, 4.6, 0.75, leaves)):
        part("ico", (x, y, z), (r, r, r * 0.85), mat, rocky=0.2, parent=root)
    part("sphere", (0.5, -0.5, 1.4), (0.3, 0.1, 0.25), moss, parent=root)
    root.rotation_euler = (0, 0, math.radians(-12))
    setup_scene(2.4, 6.2)


def fire_salamander():
    skin = material("peau", (0.85, 0.25, 0.05), 0.5, bump=0.3)
    spots = material("taches", (1.0, 0.75, 0.1), 0.4, emit=(1.0, 0.6, 0.05), strength=0.8)
    belly = material("ventre", (0.95, 0.65, 0.3), 0.6)
    eye_mat = material("oeil", (0.9, 0.8, 0.1), 0.1, emit=(1.0, 0.85, 0.1), strength=3)
    shine = material("reflet", (1, 1, 1), 0.1, emit=(1, 1, 1), strength=2)
    flame = material("flamme", (1.0, 0.5, 0.05), 0.2, emit=(1.0, 0.45, 0.05), strength=6)
    root = group("salamandre")
    part("sphere", (0, 0.3, 0.6), (0.55, 1.1, 0.4), skin, parent=root)  # corps
    part("sphere", (0, 0.3, 0.45), (0.45, 0.9, 0.25), belly, parent=root)
    part("sphere", (0, -0.85, 0.7), (0.45, 0.5, 0.3), skin, parent=root)  # tête plate
    for side in (-1, 1):
        eye(side * 0.25, -1.05, 0.92, 0.1, eye_mat, shine, parent=root)
        for y in (-0.4, 0.9):  # pattes écartées
            tube([(side * 0.4, y, 0.5), (side * 0.85, y - 0.1, 0.45), (side * 0.95, y - 0.2, 0.05)],
                 0.09, skin, taper=(1, 0.7), parent=root)
    for x, y in ((-0.2, 0.0), (0.25, 0.4), (-0.15, 0.8), (0.1, -0.35), (0.3, -0.05)):
        part("sphere", (x, y, 0.97), (0.1, 0.12, 0.04), spots, parent=root)
    tube([(0, 1.3, 0.55), (0.6, 1.9, 0.5), (1.2, 1.8, 0.7), (1.5, 1.3, 1.1)], 0.22, skin,
         taper=(1, 0.2), parent=root)
    part("cone", (1.52, 1.25, 1.35), (0.15, 0.15, 0.4), flame, parent=root)
    root.rotation_euler = (0, 0, math.radians(-40))
    root.location = (-0.3, 0, 0)
    setup_scene(0.8, 4.3)


def ember_imp():
    skin = material("peau", (0.6, 0.08, 0.06), 0.6, bump=0.2)
    dark = material("sombre", (0.12, 0.04, 0.04), 0.7)
    wing = material("aile", (0.35, 0.05, 0.05), 0.7)
    fire = material("braise", (1.0, 0.5, 0.05), 0.2, emit=(1.0, 0.45, 0.05), strength=5)
    eye_mat = material("oeil", (1.0, 0.8, 0.1), 0.1, emit=(1.0, 0.8, 0.1), strength=4)
    horn = material("corne", (0.2, 0.15, 0.12), 0.5)
    root = group("diablotin")
    part("sphere", (0, 0, 1.1), (0.5, 0.42, 0.55), skin, parent=root)  # ventre
    part("sphere", (0, -0.05, 1.85), (0.42, 0.4, 0.4), skin, parent=root)  # tête
    part("cube", (0, -0.42, 1.68), (0.18, 0.03, 0.04), dark, smooth=False, parent=root)  # bouche
    for side in (-1, 1):
        part("sphere", (side * 0.17, -0.38, 1.92), (0.09, 0.05, 0.07), eye_mat, parent=root)
        tube([(side * 0.25, 0, 2.15), (side * 0.45, 0, 2.45), (side * 0.38, 0.05, 2.7)], 0.08,
             horn, taper=(1, 0.1), parent=root)
        tube([(side * 0.45, 0, 1.4), (side * 0.75, -0.25, 1.15), (side * 0.85, -0.4, 1.4)], 0.09,
             skin, taper=(1, 0.8), parent=root)  # bras
        part("sphere", (side * 0.88, -0.45, 1.5), (0.16, 0.16, 0.16), fire, parent=root)
        part("cyl", (side * 0.22, 0, 0.45), (0.1, 0.1, 0.35), dark, parent=root)  # jambes
        part("sphere", (side * 0.22, -0.1, 0.1), (0.12, 0.18, 0.08), dark, parent=root)
        part("cone", (side * 0.75, 0.35, 1.75), (0.55, 0.05, 0.6), wing, smooth=False,
             rot=(0, side * -50, 0), parent=root)  # aile : cône aplati
    tube([(0, 0.4, 0.9), (0.4, 0.8, 0.6), (0.7, 0.9, 0.9)], 0.05, dark, taper=(1, 0.5),
         parent=root)
    part("cone", (0.75, 0.9, 1.0), (0.08, 0.08, 0.12), dark, smooth=False, parent=root)
    root.rotation_euler = (0, 0, math.radians(-15))
    setup_scene(1.4, 3.4)


def lava_drake():
    scale_mat = material("ecailles", (0.18, 0.08, 0.06), 0.8, bump=0.9)
    glow_cracks(scale_mat, (1.0, 0.35, 0.03), scale=4.0)
    belly = material("ventre", (0.55, 0.3, 0.15), 0.7, bump=0.4)
    wing = material("membrane", (0.35, 0.08, 0.05), 0.7)
    horn = material("corne", (0.15, 0.12, 0.1), 0.5)
    eye_mat = material("oeil", (1.0, 0.7, 0.1), 0.1, emit=(1.0, 0.7, 0.05), strength=5)
    mouth = material("gueule", (1.0, 0.4, 0.05), 0.2, emit=(1.0, 0.4, 0.05), strength=4)
    root = group("dragonnet")
    part("sphere", (0, 0.4, 1.4), (0.85, 1.2, 0.8), scale_mat, parent=root)  # corps
    part("sphere", (0, -0.1, 1.3), (0.6, 0.8, 0.55), belly, parent=root)
    tube([(0, -0.4, 1.8), (0, -0.8, 2.6), (0, -0.9, 3.2)], 0.35, scale_mat, taper=(1, 0.75),
         parent=root)  # cou
    part("sphere", (0, -1.15, 3.35), (0.4, 0.6, 0.35), scale_mat, parent=root)  # tête
    part("sphere", (0, -1.62, 3.2), (0.25, 0.2, 0.08), mouth, parent=root)  # gueule rougeoyante
    for side in (-1, 1):
        part("sphere", (side * 0.25, -1.5, 3.5), (0.08, 0.06, 0.06), eye_mat, parent=root)
        tube([(side * 0.25, -0.95, 3.6), (side * 0.45, -0.7, 4.0), (side * 0.5, -0.4, 4.2)],
             0.09, horn, taper=(1, 0.1), parent=root)
        for y in (-0.4, 1.1):  # pattes
            part("cyl", (side * 0.55, y, 0.5), (0.22, 0.22, 0.5), scale_mat, parent=root)
            part("sphere", (side * 0.55, y - 0.15, 0.08), (0.27, 0.35, 0.12), horn, parent=root)
        # Ailes : un os et une membrane en éventail.
        tube([(side * 0.6, 0.2, 2.0), (side * 1.6, 0.3, 3.0), (side * 2.4, 0.5, 2.6)], 0.08, horn,
             taper=(1, 0.4), parent=root)
        part("cone", (side * 1.6, 0.4, 2.2), (0.9, 0.05, 0.9), wing, smooth=False,
             rot=(0, side * 140, 0), parent=root)
    tube([(0, 1.5, 1.2), (0.6, 2.3, 0.9), (1.4, 2.4, 0.8), (1.9, 1.8, 1.0)], 0.3, scale_mat,
         taper=(1, 0.1), parent=root)  # queue
    root.rotation_euler = (0, 0, math.radians(-20))
    setup_scene(2.1, 5.4)


MODELS = {
    "hero": lambda: hero(""),
    "hero_sword": lambda: hero("sword"),
    "hero_dagger": lambda: hero("dagger"),
    "hero_axe": lambda: hero("axe"),
    "hero_spear": lambda: hero("spear"),
    "hero_obsidian": lambda: hero("obsidian"),
    "forge_hammer": forge_hammer,
    "giant_rat": giant_rat,
    "cave_wolf": cave_wolf,
    "stone_golem": stone_golem,
    "ancient_golem": ancient_golem,
    "wild_boar": wild_boar,
    "giant_spider": giant_spider,
    "ancient_treant": ancient_treant,
    "fire_salamander": fire_salamander,
    "ember_imp": ember_imp,
    "lava_drake": lava_drake,
}


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out_dir = os.path.abspath(args[0] if args else "assets/sprites")
    names = args[1:] or list(MODELS)
    for name in names:
        reset()
        MODELS[name]()
        render(os.path.join(out_dir, name + ".png"))
        print("Rendu :", name)


if __name__ == "__main__":
    main()
