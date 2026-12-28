"""Builds every model of the game, saves the .glb files the game loads, and
leaves the models in the open .blend to look at.

  Inside Blender: Scripting tab, open this file, press Play.
  Without Blender: pip install bpy, then  python tools/blender/build_assets.py

voxels.py = the grid and the rules, racers.py = drivers and cars,
town.py = power-ups, obstacles, traffic, houses and street props.
"""
import bpy, os, sys

HERE = os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else bpy.path.abspath("//")
if not os.path.exists(os.path.join(HERE, "voxels.py")):   # Run from inside a .blend.
    HERE = bpy.path.abspath("//")
sys.path.insert(0, HERE)
import racers, town
from voxels import ROOT

ROWS = [racers.MODELS, town.GOODIES, town.ROAD, town.TRAFFIC, town.CITY, town.PROPS]


def build_all(scene):
    made = {}
    for group in ROWS:
        for name, make in group.items():
            c = bpy.data.collections.new(name)
            scene.collection.children.link(c)
            made[name] = []
            for part in make():
                if isinstance(part, tuple):    # A marked spot, like the seat.
                    o = bpy.data.objects.new(part[0], None)
                    o.location, o.empty_display_size = part[1], 1
                    c.objects.link(o)
                    made[name].append((part[0], o))
                else:
                    made[name].append((part.name, part.build(c)))
    return made


def export(made, folder):
    os.makedirs(folder, exist_ok=True)
    for name, parts in made.items():
        for o in bpy.context.view_layer.objects:
            o.select_set(False)
        for i, (part, o) in enumerate(parts):
            o.name = "tmp%d" % i
        for part, o in parts:
            o.select_set(True)
            o.name = part              # The game looks parts up by this name.
        bpy.ops.export_scene.gltf(filepath=os.path.join(folder, name + ".glb"), use_selection=True, export_format="GLB",
                                  export_yup=True, export_apply=True, export_animations=False, export_texcoords=False)
        for part, o in parts:
            o.name = name + " " + part


def spread(made):
    """Lay the models out so the .blend is nice to look at."""
    y = 0
    for group in ROWS:
        x, deep = 0, 0
        for name in group:
            obs = [o for _, o in made[name] if o.data]
            lo = min(o.location.x + v[0] for o in obs for v in o.bound_box)
            hi = max(o.location.x + v[0] for o in obs for v in o.bound_box)
            deep = max(deep, max(o.location.y + v[1] for o in obs for v in o.bound_box) - min(o.location.y + v[1] for o in obs for v in o.bound_box))
            for _, o in made[name]:
                o.location.x += x - round(lo)
                o.location.y -= y
            x += round(hi - lo) + 6
        y += round(deep) + 16


if __name__ == "__main__":
    scene = bpy.data.scenes.new("Honk Hop Voxels")
    if bpy.context.window:
        bpy.context.window.scene = scene
    made = build_all(scene)
    bpy.context.view_layer.update()
    export(made, os.path.join(ROOT, "art", "models"))
    spread(made)
