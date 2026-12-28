"""The voxel builder. Every model in the game is made with this, so they all
follow the same rules:

  1. One grid. 1 voxel = 1 x 1 x 1 Blender unit (0.2 m in the game, see
     Models.VOXEL). Everything sits on whole grid steps.
  2. Only blocks. No bevels, no smooth shading, no turned pieces.
  3. Flat materials. One colour each, roughness 0.85, specular 0.1.

Front of cars and drivers = +Y. Front of road signs and houses = -Y.
"""
import bpy, os, re

HERE = os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else bpy.path.abspath("//")
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
# Colours come from the game's palette, so there is only one list to edit.
COLORS = dict(re.findall(r'^\t"(\w+)": Color\("([0-9a-f]{6})"\)', open(os.path.join(ROOT, "art", "palette.gd")).read(), re.M))


def material(name):
    m = bpy.data.materials.get(name)
    if m is None:
        rgb = [int(COLORS[name][i:i + 2], 16) / 255 for i in (0, 2, 4)]
        rgb = [c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4 for c in rgb] + [1]
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        b.inputs["Base Color"].default_value = rgb
        b.inputs["Roughness"].default_value = .85
        b.inputs["Specular IOR Level"].default_value = .1
        m.diffuse_color = rgb
    return m


class Vox:
    """One part of a model: a dictionary of grid cells. Later blocks paint over
    earlier ones, and the colour None digs a hole."""

    def __init__(self, name, pivot=(0, 0, 0)):
        self.name, self.pivot, self.cells = name, pivot, {}
        self.at = pivot  # Where the part goes. Normally right where it was drawn.

    def box(self, x0, x1, y0, y1, z0, z1, color):
        for x in range(x0, x1):
            for y in range(y0, y1):
                for z in range(z0, z1):
                    if color is None:
                        self.cells.pop((x, y, z), None)
                    else:
                        self.cells[x, y, z] = color
        return self

    def pair(self, x0, x1, y0, y1, z0, z1, color):
        """The same block on the left and on the right."""
        return self.box(x0, x1, y0, y1, z0, z1, color).box(-x1, -x0, y0, y1, z0, z1, color)

    def shell(self, x0, x1, y0, y1, z0, z1, color, thick=2):
        """A hollow block. Same look, less work."""
        self.box(x0, x1, y0, y0 + thick, z0, z1, color).box(x0, x1, y1 - thick, y1, z0, z1, color)
        self.box(x0, x0 + thick, y0, y1, z0, z1, color).box(x1 - thick, x1, y0, y1, z0, z1, color)
        return self.box(x0, x1, y0, y1, z1 - thick, z1, color)

    def picture(self, rows, key, x0, y, z1, back=False):
        """Pixel art, read from -Y (or from +Y with back=True). '.' = nothing."""
        for j, row in enumerate(rows):
            for i, c in enumerate(reversed(row) if back else row):
                if c != ".":
                    self.cells[x0 + i, y, z1 - 1 - j] = key[c]
        return self

    def flat(self, rows, key, x0, y1, z):
        """Pixel art lying on the ground. The top row is the furthest away."""
        for j, row in enumerate(rows):
            for i, c in enumerate(row):
                if c != ".":
                    self.cells[x0 + i, y1 - 1 - j, z] = key[c]
        return self

    def faces(self):
        """Outside faces only, with neighbours of one colour joined into big ones."""
        out = []
        for d in range(3):
            u, v = (d + 1) % 3, (d + 2) % 3
            for side in (0, 1):
                layers = {}
                for cell, color in self.cells.items():
                    n = list(cell)
                    n[d] += 1 if side else -1
                    if tuple(n) not in self.cells:
                        layers.setdefault(cell[d] + side, {})[cell[u], cell[v]] = color
                for at, todo in layers.items():
                    for a, b in sorted(todo):
                        if (a, b) not in todo:
                            continue
                        color, wide, high = todo[a, b], 1, 1
                        while todo.get((a + wide, b)) == color:
                            wide += 1
                        while all(todo.get((a + i, b + high)) == color for i in range(wide)):
                            high += 1
                        for i in range(wide):
                            for j in range(high):
                                del todo[a + i, b + j]
                        quad = []
                        for p, q in ((a, b), (a + wide, b), (a + wide, b + high), (a, b + high)):
                            corner = [0, 0, 0]
                            corner[d], corner[u], corner[v] = at, p, q
                            quad.append(tuple(corner[k] - self.pivot[k] for k in range(3)))
                        out.append((quad if side else quad[::-1], color))
        return out

    def build(self, collection):
        verts, polys, colors, used = [], [], [], []
        for quad, color in self.faces():
            polys.append(range(len(verts), len(verts) + 4))
            verts += quad
            if color not in used:
                used.append(color)
            colors.append(used.index(color))
        me = bpy.data.meshes.new(self.name)
        me.from_pydata(verts, [], [list(p) for p in polys])
        for c in used:
            me.materials.append(material(c))
        me.polygons.foreach_set("material_index", colors)
        me.shade_flat()
        ob = bpy.data.objects.new(self.name, me)
        ob.location = self.at
        collection.objects.link(ob)
        return ob


def spot(name, at):
    """An empty that marks a place, like the driver's seat."""
    return (name, at)
