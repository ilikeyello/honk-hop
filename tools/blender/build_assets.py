"""Builds every Honk Hop model. Works two ways:
  * In Blender: Scripting tab > Open this file > Run.
  * Command line: blender --background --python build_assets.py

ONE RECIPE FOR EVERYTHING, so all models look like one set:
  * Flat sides and crisp edges. Every block has the same cut corners.
  * The same chunky 12-sided wheel, the same glass, lamps and metal.
  * A few big shapes in 2 to 4 colours from art/palette.gd. No tiny bits.
  * Every driver is the same body and head. Only outfit and headgear change.

Materials are named after the colours in art/palette.gd, so the game can repaint
cars and drivers. Front of a car or driver = +Y. Front of houses and signs = -Y.
"""
import bpy, bmesh, math, os, re, sys
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else bpy.path.abspath("//")
MODELS = os.path.normpath(os.path.join(HERE, "..", "..", "art", "models"))
ICONS = os.path.normpath(os.path.join(HERE, "..", "..", "art", "icons"))

# Colours come from the game's palette, so there is only one list to edit.
COLORS = dict(re.findall(r'^\t"(\w+)": Color\("([0-9a-f]{6})"\)', open(os.path.join(MODELS, "..", "palette.gd")).read(), re.M))


def lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c] + [1]


def material(name):
    key = name
    m = bpy.data.materials.get(key)
    if m is None:
        m = bpy.data.materials.new(key)
        m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        b.inputs["Base Color"].default_value = lin(COLORS[name])
        b.inputs["Roughness"].default_value = .85
        m.diffuse_color = lin(COLORS[name])
    return m


class Part:
    """One mesh object, made from chunky flat-shaded shapes."""

    def __init__(self, name, origin=(0, 0, 0)):
        self.name, self.origin, self.bm, self.mats = name, Vector(origin), bmesh.new(), []

    def _add(self, bm, color, matrix):
        if color not in self.mats:
            self.mats.append(color)
        for f in bm.faces:
            if f.material_index == 0:
                f.material_index = self.mats.index(color)
            else:  # Shapes with several colours tag faces with index + 1.
                f.material_index -= 1
        bm.transform(matrix)
        me = bpy.data.meshes.new("tmp")
        bm.to_mesh(me); bm.free()
        self.bm.from_mesh(me)
        bpy.data.meshes.remove(me)
        return self

    @staticmethod
    def _mx(at, rot):
        m = Matrix.Translation(at)
        for axis, deg in rot:
            m = m @ Matrix.Rotation(math.radians(deg), 4, axis)
        return m

    def box(self, at, size, color, cut=None, top=(1, 1), rot=(), shift=(0, 0)):
        """A block with cut corners. top = how much smaller (or bigger) its top is."""
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            k, o = (top, shift) if v.co.z > 0 else ((1, 1), (0, 0))
            v.co = Vector((v.co.x * size[0] * k[0] + o[0], v.co.y * size[1] * k[1] + o[1], v.co.z * size[2]))
        cut = min(.055, min(size) * .22) if cut is None else min(cut, min(size) * .4)
        if cut:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=cut, segments=1, affect="EDGES")
        return self._add(bm, color, self._mx(at, rot))

    def cyl(self, at, r1, r2, h, color, sides=10, rot=(), cut=0):
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=sides, radius1=r1, radius2=r2, depth=h)
        if cut:
            rims = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-5]
            bmesh.ops.bevel(bm, geom=rims, offset=cut, segments=1, affect="EDGES")
        return self._add(bm, color, self._mx(at, rot))

    def ball(self, at, r, color, u=8, v=5, rot=()):
        r = (r, r, r) if isinstance(r, (int, float)) else r
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=min(u, 8), v_segments=min(v, 6), radius=1)
        bm.transform(Matrix.Diagonal((*r, 1)))
        return self._add(bm, color, self._mx(at, rot))

    def lathe(self, at, profile, sides=12, rot=()):
        """profile: [(radius, height, colour of the band up to the next point)]"""
        bm = bmesh.new()
        rings = []
        for r, h, _ in profile:
            rings.append([bm.verts.new((math.cos(math.tau * i / sides) * r, math.sin(math.tau * i / sides) * r, h)) for i in range(sides)]
                         if r > 1e-4 else [bm.verts.new((0, 0, h))])
        for (a, b, p) in zip(rings, rings[1:], profile):
            if p[2] not in self.mats:
                self.mats.append(p[2])
            for i in range(sides):
                j = (i + 1) % sides
                vs = [a[i % len(a)], a[j % len(a)], b[j % len(b)], b[i % len(b)]]
                vs = list(dict.fromkeys(vs))
                bm.faces.new(vs).material_index = self.mats.index(p[2]) + 1
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return self._add(bm, profile[0][2], self._mx(at, rot))

    def loft(self, sections, color, chamfer=.3, x=0):
        """Smooth nose/body shape. sections: (y, half width, z bottom, z top)"""
        bm = bmesh.new()
        rings = []
        for y, w, z0, z1 in sections:
            c = min(w, (z1 - z0) / 2) * chamfer * 2
            pts = [(-w, z0 + c), (-w, z1 - c), (-w + c, z1), (w - c, z1), (w, z1 - c), (w, z0 + c), (w - c, z0), (-w + c, z0)]
            rings.append([bm.verts.new((x, y, z)) for x, z in pts])
        for a, b in zip(rings, rings[1:]):
            for i in range(8):
                bm.faces.new((a[i], a[(i + 1) % 8], b[(i + 1) % 8], b[i]))
        bm.faces.new(rings[0]); bm.faces.new(rings[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return self._add(bm, color, Matrix.Translation((x, 0, 0)))

    def star(self, at, r, depth, color, points=5, inner=.5, rot=()):
        bm = bmesh.new()
        rim = []
        for i in range(points * 2):
            a, rr = math.tau * i / (points * 2), r if i % 2 == 0 else r * inner
            rim.append((math.sin(a) * rr, math.cos(a) * rr))
        f = [bm.verts.new((x, -depth * .4, z)) for x, z in rim]
        b = [bm.verts.new((x, depth * .4, z)) for x, z in rim]
        cf, cb = bm.verts.new((0, -depth, 0)), bm.verts.new((0, depth, 0))
        n = len(rim)
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((f[i], f[j], b[j], b[i])); bm.faces.new((f[j], f[i], cf)); bm.faces.new((b[i], b[j], cb))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return self._add(bm, color, self._mx(at, rot))

    def skin(self, rings, color):
        """Joins outlines that have the same number of points."""
        bm = bmesh.new()
        r = [[bm.verts.new(p) for p in ring] for ring in rings]
        n = len(rings[0])
        for a, b in zip(r, r[1:]):
            for i in range(n):
                bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
        bm.faces.new(r[0]); bm.faces.new(r[-1][::-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return self._add(bm, color, Matrix())

    def hull(self, sections, color, x=0):
        """Car body: (y, half width bottom, half width belt, half width top, z bottom, z belt, z top)"""
        return self.skin([[(x - b, y, z0), (x + b, y, z0), (x + m, y, z1), (x + t, y, z2), (x - t, y, z2), (x - m, y, z1)] for y, b, m, t, z0, z1, z2 in sections], color)

    def pane(self, a, b, c, d, color, u=(.08, .92), v=(.1, .9), out=.014):
        """A window on a sloped side. Corners from outside: bottom left, bottom right, top right, top left."""
        a, b, c, d = map(Vector, (a, b, c, d))
        q = [a.lerp(b, i).lerp(d.lerp(c, i), j) for i, j in ((u[0], v[0]), (u[1], v[0]), (u[1], v[1]), (u[0], v[1]))]
        n = (q[1] - q[0]).cross(q[3] - q[0]).normalized() * out
        return self.skin([[p - n for p in q], [p + n for p in q]], color)

    def mirror(self, fn):
        """The same thing on the left (-1) and on the right (1)."""
        fn(-1); fn(1)
        return self

    def build(self, collection):
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me); self.bm.free()
        me.shade_flat()
        for c in self.mats:
            me.materials.append(material(c))
        ob = bpy.data.objects.new(self.name, me)
        ob.location = self.origin
        collection.objects.link(ob)
        return ob


X90, Y90 = (("X", 90),), (("Y", 90),)

# Obstacle colours are a code for the player:
#   ORANGE + white = jump it      BLUE = duck under
#   YELLOW + black = jump or duck RED + white = go around

# ------------------------------------------------------------------ Cars ---
# A car has: Body, 4 wheels, and an empty called Seat where any driver sits.
# They're all open on top, so you always see who is driving.

def wheel(name, at, r, w):
    p = Part(name, at).cyl((0, 0, 0), r, r, w, "Tyre", 12, Y90, r * .16)
    for s in (-1, 1):
        p.cyl((s * (w / 2 - .01), 0, 0), r * .54, r * .47, .05, "Rim", 8, (("Y", 90 * s),))
        p.box((s * (w / 2 + .015), 0, 0), (.03, r * .72, r * .17), "Metal", 0)      # One bar, so you can see it spin.
    return p


def wheels(fx, fy, fr, fw, rx, ry, rr, rw):
    """Normal wheels. They also mark where any other wheels go, and how big."""
    return [wheel("WheelFL", (-fx, fy, fr), fr, fw), wheel("WheelFR", (fx, fy, fr), fr, fw),
            wheel("WheelRL", (-rx, ry, rr), rr, rw), wheel("WheelRR", (rx, ry, rr), rr, rw)]


def arches(p, x, front, rear, w=.3):
    """Dark holes behind the wheels."""
    for y, r in (front, rear):
        p.mirror(lambda k: p.cyl((k * x, y, r), r + .06, r + .06, w, "Dark", 12, Y90))


def stripe(p, pts, x0, x1, color, up=.014):
    """Paint stripe that follows the body. pts: (y, z)"""
    for (y0, z0), (y1, z1) in zip(pts, pts[1:]):
        p.skin([[(x0, y0, z0 - .03), (x1, y0, z0 - .03), (x1, y0, z0 + up), (x0, y0, z0 + up)], [(x0, y1, z1 - .03), (x1, y1, z1 - .03), (x1, y1, z1 + up), (x0, y1, z1 + up)]], color)


def wing(p, y, z, w, d, color, ends, post):
    p.box((0, y, z), (w, d, .08), color, .02, rot=(("X", 6),))
    p.mirror(lambda k: p.box((k * w / 2, y, z + .02), (.07, d + .12, .26), ends, .02).box((k * w * .24, y + .02, (z + post) / 2), (.08, .16, z - post), "Dark", 0))


def cockpit(p, z, y, r, glass=None):
    """Dark hole for the driver. glass = (y, z, width) of the windscreen."""
    p.cyl((0, y, z), r, r * .94, .06, "Dark", 8)
    if glass:
        p.box((0, glass[0], glass[1]), (glass[2], .06, .26), "Glass", .02, (.84, 1), (("X", 26),))


def lamps(p, x, y, z, r=.11):
    p.mirror(lambda k: p.cyl((k * x, y, z), r, r, .1, "Lamp", 8, X90))


def tails(p, x, y, z, w=.28):
    p.mirror(lambda k: p.box((k * x, y, z), (w, .07, .13), "TailLamp", .015))


def car_formula():
    p = Part("Body")
    p.hull([(1.7, .1, .12, .08, .2, .28, .34), (.75, .24, .3, .18, .18, .42, .62), (.3, .34, .42, .3, .16, .46, .74), (-.5, .36, .44, .32, .16, .48, .76), (-1.3, .18, .22, .14, .24, .42, .6)], "Paint")
    p.mirror(lambda k: p.hull([(.42, .16, .2, .14, .18, .4, .56), (-.35, .22, .26, .16, .16, .42, .6), (-.85, .12, .14, .08, .2, .36, .46)], "Paint", k*.56))
    p.mirror(lambda k: p.box((k*.56, .425, .39), (.24, .04, .2), "Dark", cut=0))
    p.mirror(lambda k: p.box((k*.5, 1.0, .4), (.66, .07, .07), "Dark", cut=0).box((k*.5, -.95, .44), (.66, .09, .09), "Dark", cut=0))
    p.box((0, 1.66, .16), (1.84, .4, .07), "Paint", cut=.02); p.mirror(lambda k: p.box((k*.9, 1.64, .27), (.07, .48, .28), "Trim", top=(1, .7), cut=.02))
    p.hull([(-.42, .2, .22, .14, .7, .9, 1.16), (-.75, .16, .18, .1, .66, .84, 1.08), (-1.3, .06, .07, .04, .56, .62, .7)], "Paint"); p.box((0, -.415, 1.0), (.2, .03, .18), "Dark", cut=0)
    stripe(p, [(1.66, .345), (.75, .62), (.42, .71)], -.08, .08, "Trim")
    wing(p, -1.42, 1.06, 1.5, .42, "Paint", "Trim", .5); p.box((0, -1.5, .42), (.3, .1, .14), "TailLamp", cut=.02)
    p.cyl((0, -.02, .76), .36, .34, .06, "Dark", 8); p.box((0, .4, .8), (.5, .06, .16), "Glass", top=(.8, 1), cut=.015, rot=(("X", 25),))
    return [p] + wheels(.86, 1.0, .37, .4, .86, -.95, .43, .5) + [("Seat", (0, -.05, .74))]


def car_exotic():
    """Low roadster with a big wing."""
    p = Part("Body")
    p.hull([(1.78, .62, .72, .56, .2, .32, .42), (1.5, .74, .9, .68, .16, .42, .56), (.95, .78, .98, .74, .16, .5, .7), (.4, .78, .94, .76, .16, .52, .8), (-.55, .8, .98, .76, .16, .54, .86), (-1.15, .8, 1.02, .74, .18, .56, .9), (-1.6, .72, .92, .62, .26, .58, .82), (-1.72, .62, .78, .54, .36, .56, .72)], "Paint")
    p.box((0, 1.74, .17), (1.6, .34, .07), "Dark", cut=.02).box((0, 1.77, .32), (.7, .06, .12), "Dark", cut=0)
    p.mirror(lambda k: p.pane((k*.52-.13, 1.56, .52), (k*.52+.13, 1.56, .52), (k*.52+.13, 1.22, .637), (k*.52-.13, 1.22, .637), "Lamp", (0, 1), (0, 1), .02))
    for x in (.1, -.26): stripe(p, [(1.74, .44), (1.5, .56), (.95, .7), (.5, .785)], x, x+.16, "Trim"); stripe(p, [(-.6, .862), (-1.15, .9), (-1.6, .82)], x, x+.16, "Trim")
    p.cyl((0, -.05, .85), .5, .47, .06, "Dark", 8); p.box((0, -.5, 1.02), (.62, .14, .42), "Dark", top=(.8, .8), cut=.05).box((0, .46, .92), (1.02, .06, .24), "Glass", top=(.84, 1), cut=.02, rot=(("X", 28),))
    p.mirror(lambda k: p.box((k*.955, -.3, .5), (.06, .34, .2), "Dark", top=(1, .7), cut=0).box((k*.5, -1.7, .62), (.3, .06, .11), "TailLamp", cut=.015).box((k*.8, .5, .9), (.24, .1, .13), "Paint", cut=.025))
    p.box((0, -1.72, .34), (1.1, .1, .16), "Dark", cut=.02); wing(p, -1.52, 1.22, 1.8, .4, "Paint", "Paint", .8); p.mirror(lambda k: p.box((k*.18, -1.52, 1.225), (.16, .42, .09), "Trim", cut=.01, rot=(("X", 6),)))
    arches(p, .87, (1.05, .37), (-1.0, .41))
    return [p] + wheels(.88, 1.05, .37, .36, .88, -1.0, .41, .38) + [("Seat", (0, -.1, .84))]


def car_monster():
    """Tiny truck, huge wheels."""
    p = Part("Body")
    p.box((0, 0, .72), (.6, 2.7, .16), "Dark"); p.mirror(lambda k: [p.box((k*.5, y, .62), (.5, .12, .12), "Metal", cut=0) for y in (1.0, -1.0)])
    p.hull([(1.5, .6, .72, .58, .86, 1.0, 1.16), (1.3, .62, .78, .66, .8, 1.04, 1.24), (.45, .62, .8, .7, .78, 1.06, 1.34), (-1.3, .62, .8, .72, .78, 1.06, 1.34), (-1.5, .58, .72, .64, .88, 1.04, 1.26)], "Paint")
    p.box((0, 1.52, 1.0), (.8, .06, .16), "Dark", cut=.01); p.mirror(lambda k: p.cyl((k*.5, 1.5, 1.04), .11, .11, .1, "Lamp", 8, X90).box((k*.56, -1.49, 1.1), (.2, .06, .14), "TailLamp", cut=.015))
    p.box((0, 1.58, .86), (1.5, .14, .16), "Dark", cut=.03).box((0, -1.56, .88), (1.5, .14, .16), "Dark", cut=.03)
    stripe(p, [(1.3, 1.24), (.5, 1.335)], -.2, .2, "Trim"); p.box((0, .95, 1.36), (.34, .42, .14), "Dark", top=(.8, .7), cut=.03)
    p.cyl((0, -.05, 1.34), .48, .46, .06, "Dark", 8); p.box((0, .42, 1.44), (1.1, .06, .28), "Glass", top=(.86, 1), cut=.02, rot=(("X", 24),)); p.box((0, -1.0, 1.35), (1.05, .7, .05), "Dark", cut=0)
    p.mirror(lambda k: p.box((k*.6, -.58, 1.72), (.09, .09, .8), "Metal", cut=.02).box((k*.6, -.98, 1.62), (.08, .08, 1.0), "Metal", cut=.02, rot=(("X", -52),))); p.box((0, -.58, 2.12), (1.29, .1, .1), "Metal", cut=.02); p.mirror(lambda k: p.box((k*.32, -.5, 2.24), (.26, .14, .17), "Lamp", cut=.03))
    return [p] + wheels(.88, 1.0, .58, .5, .88, -1.0, .58, .5) + [("Seat", (0, -.1, 1.32))]


def car_hotrod():
    """Big open engine, tiny front, fat back."""
    p = Part("Body")
    p.hull([(1.5, .3, .36, .28, .28, .5, .76), (.5, .36, .44, .34, .24, .5, .82), (.25, .5, .62, .5, .22, .52, .88), (-1.15, .56, .7, .54, .24, .54, .9), (-1.45, .44, .56, .42, .34, .54, .76)], "Paint")
    p.box((0, 1.52, .54), (.62, .1, .5), "Rim", .03).box((0, 1.56, .54), (.44, .08, .36), "Dark", .01).box((0, 1.6, .54), (.07, .06, .4), "Rim", 0)
    p.box((0, .92, .92), (.46, .62, .24), "Metal").box((0, .92, 1.12), (.32, .46, .18), "Dark", top=(1.3, 1.15))
    p.mirror(lambda k: [p.box((k * .36, .72 + i * .2, .82), (.28, .1, .1), "Rim", .02) for i in range(3)])
    p.mirror(lambda k: p.box((k * .58, .0, .3), (.13, 1.5, .13), "Rim", .03).box((k * .68, -.95, .84), (.5, 1.0, .14), "Paint", top=(.8, .7)))
    lamps(p, .5, 1.4, .68, .13)
    p.box((0, 1.6, .24), (1.4, .12, .14), "Rim", .03).box((0, -1.5, .4), (1.2, .12, .14), "Rim", .03)
    stripe(p, [(-.62, .895), (-1.15, .9), (-1.45, .76)], -.13, .13, "Trim")
    tails(p, .36, -1.47, .62, .18)
    cockpit(p, .88, -.12, .46, (.34, .98, .9))
    return [p] + wheels(.78, 1.05, .35, .34, .88, -.95, .48, .46) + [("Seat", (0, -.14, .86))]


def car_muscle():
    """Long hood, fat hips, big scoop."""
    p = Part("Body")
    p.hull([(1.68, .62, .78, .66, .28, .52, .74), (1.5, .72, .9, .74, .22, .54, .82), (.5, .74, .92, .76, .2, .56, .9), (-.5, .76, .96, .78, .2, .58, .92), (-1.1, .76, 1.0, .8, .22, .6, .98), (-1.6, .7, .9, .72, .3, .62, .94)], "Paint")
    p.box((0, 1.69, .58), (1.24, .08, .2), "Dark", .02).box((0, 1.74, .34), (1.64, .14, .16), "Rim", .03).box((0, -1.64, .4), (1.64, .14, .16), "Rim", .03)
    lamps(p, .52, 1.71, .58, .1); tails(p, .5, -1.6, .74, .4)
    for x in (.09, -.27):
        stripe(p, [(1.66, .75), (1.5, .82), (.62, .89)], x, x + .18, "Trim"); stripe(p, [(-.62, .927), (-1.1, .98), (-1.6, .94)], x, x + .18, "Trim")
    p.box((0, 1.05, .93), (.42, .62, .2), "Dark", top=(.8, .7))
    p.box((0, -1.56, 1.14), (1.6, .3, .07), "Paint", .02, rot=(("X", -8),)).mirror(lambda k: p.box((k * .6, -1.52, 1.03), (.07, .2, .2), "Dark", 0).box((k * .82, .5, 1.0), (.24, .1, .13), "Paint", .025))
    p.box((0, -.56, 1.08), (.66, .15, .42), "Dark", top=(.8, .8))
    cockpit(p, .92, -.1, .5, (.46, 1.03, 1.1)); arches(p, .85, (1.05, .37), (-1.0, .42))
    return [p] + wheels(.86, 1.05, .37, .34, .88, -1.0, .42, .42) + [("Seat", (0, -.14, .9))]


def car_icecream():
    """An ice cream truck without a roof. The cones sit at the back corners."""
    p = Part("Body")
    p.hull([(1.55, .62, .74, .64, .28, .5, .8), (1.35, .68, .84, .72, .22, .52, .9), (.4, .7, .86, .76, .2, .54, .98), (-1.45, .7, .86, .78, .22, .54, 1.0), (-1.58, .64, .78, .7, .3, .54, .92)], "Paint")
    p.box((0, -1.02, 1.06), (1.6, .98, .22), "White", .05).box((0, 1.0, .95), (1.1, .6, .06), "Trim", .02, rot=(("X", -5),))
    for i in range(6):
        p.box((-.67 + i * .268, -1.54, .93), (.268, .1, .22 if i % 2 else .3), "Pink" if i % 2 else "White", 0)
    p.box((0, 1.58, .34), (1.5, .14, .16), "Rim", .03).box((0, 1.56, .6), (.6, .08, .14), "Dark", .015)
    lamps(p, .52, 1.55, .62, .12); tails(p, .56, -1.59, .56)
    for x, c in ((-.52, "Pink"), (.52, "Mint")):
        p.cyl((x, -1.08, 1.4), .1, .25, .5, "Dough", 8).box((x, -1.08, 1.8), (.52, .52, .4), c, .12, (.8, .8)).box((x, -1.08, 2.07), (.3, .3, .24), "White", .07, (.7, .7)).box((x, -1.08, 2.23), (.12, .12, .12), "Red", .03)
    cockpit(p, .98, -.08, .46, (.44, 1.08, 1.12)); arches(p, .8, (.95, .36), (-.95, .36))
    return [p] + wheels(.82, .95, .36, .32, .82, -.95, .36, .34) + [("Seat", (0, -.12, .96))]


def car_stealth():
    """All sharp angles. Drones can't see it."""
    p = Part("Body")
    p.hull([(1.85, .05, .1, .05, .26, .3, .34), (1.0, .5, .66, .3, .18, .36, .58), (.3, .74, .92, .5, .16, .42, .78), (-.8, .8, 1.02, .56, .18, .46, .88), (-1.45, .6, .8, .44, .34, .5, .72)], "Night")
    p.mirror(lambda k: p.pane((k * .34 - .06, 1.25, .5), (k * .34 + .06, 1.25, .5), (k * .4 + .05, .7, .67), (k * .4 - .05, .7, .67), "Glow", (0, 1), (0, 1), .02))
    stripe(p, [(1.8, .345), (1.0, .58), (.55, .71)], -.07, .07, "Paint")
    p.mirror(lambda k: p.box((k * .66, -1.05, 1.08), (.08, .62, .66), "Night", .02, (1, .5), (("Y", k * 24),), (0, -.12)).box((k * .8, -1.17, 1.38), (.09, .3, .09), "Paint", .02, rot=(("Y", k * 24),)))
    p.hull([(-.5, .3, .34, .2, .7, .9, 1.06), (-1.35, .16, .2, .1, .68, .74, .8)], "Night").box((0, -1.47, .56), (.8, .08, .12), "Glow", .015).box((0, -1.42, .38), (1.0, .12, .12), "Dark", .02)
    cockpit(p, .82, -.05, .44, (.44, .88, .84)); arches(p, .84, (.95, .37), (-.95, .41))
    return [p] + wheels(.86, .95, .37, .34, .88, -.95, .41, .4) + [("Seat", (0, -.1, .8))]


def car_ducky():
    """A giant rubber duck. Obviously the best one."""
    p = Part("Body")
    p.box((0, 0, .32), (1.2, 2.5, .26), "Trim")
    p.hull([(1.4, .4, .52, .4, .42, .62, .84), (.95, .66, .84, .66, .34, .62, .94), (-.7, .7, .9, .7, .34, .64, .96), (-1.3, .5, .66, .5, .46, .74, 1.02)], "Paint")
    p.box((0, -1.42, 1.06), (.5, .56, .24), "Paint", .06, (.7, .5), (("X", -34),))
    p.box((0, 1.2, 1.2), (.86, .8, .72), "Paint", .16, (.86, .86)).box((0, 1.12, 1.62), (.16, .3, .18), "Paint", .04, (.6, .5), shift=(0, -.08))
    p.box((0, 1.72, 1.12), (.5, .4, .12), "Orange", .035, (.86, .9)).box((0, 1.68, 1.02), (.4, .3, .08), "Red", .02)
    p.mirror(lambda k: p.box((k * .26, 1.6, 1.32), (.18, .05, .22), "White", .03).box((k * .25, 1.63, 1.31), (.09, .04, .14), "Eye", .015))
    p.mirror(lambda k: p.box((k * .88, -.2, .8), (.16, .9, .34), "Paint", .05, (.8, .8), (("X", 10),))); tails(p, .3, -1.3, .66, .2)
    cockpit(p, .95, -.2, .46); arches(p, .78, (.86, .36), (-.86, .38))
    return [p] + wheels(.82, .86, .36, .34, .84, -.86, .38, .38) + [("Seat", (0, -.24, .94))]


# --- Wheels -------------------------------------------------------------------
# Built around the middle, radius .4, width .5. The game scales them to fit.

def tyre(p, r=.4, w=.5, color="Tyre", rim="Rim", hub=.24):
    s = w / 2
    half = [(0, s * .6, rim), (hub, s * .72, rim), (hub + .02, s * .96, color), (r * .88, s, color), (r, s * .7, color)]
    c = [k for _, _, k in half]
    return p.lathe((0, 0, 0), half + [(a, -h, c[max(0, len(half) - 2 - i)]) for i, (a, h, _) in enumerate(reversed(half))], 14, Y90)


def around(n):
    return [(math.cos(math.tau * i / n), math.sin(math.tau * i / n), 360 * i / n) for i in range(n)]


def wheel_slick():
    p = tyre(Part("Wheel"), .4, .56, "Tyre", "Red", .3)
    for s in (-1, 1):
        p.box((s * .19, 0, 0), (.05, .56, .1), "White", 0).box((s * .19, 0, 0), (.05, .1, .56), "White", 0)
    return [p]


def wheel_offroad():
    p = tyre(Part("Wheel"), .36, .46, "Tyre", "Orange", .2)
    for y, z, a in around(9):
        for s in (-1, 1):
            p.box((s * .13, y * .37, z * .37), (.2, .13, .1), "Tyre", 0, rot=(("X", a + 90 + s * 8),))
    for s in (-1, 1):
        p.box((s * .17, 0, 0), (.05, .32, .08), "Dark", 0).box((s * .17, 0, 0), (.05, .08, .32), "Dark", 0)
    return [p]


def wheel_bouncy():
    p = Part("Wheel").ball((0, 0, 0), (.27, .4, .4), "Pink", 12, 8)
    for y, z, a in around(5):
        for s in (-1, 1):
            p.ball((s * .19, y * .23, z * .23), (.05, .08, .08), "White", 7, 5)
    for s in (-1, 1):
        p.ball((s * .25, 0, 0), (.06, .1, .1), "Yellow", 8, 5)
    return [p]


def wheel_flame():
    p = tyre(Part("Wheel"), .4, .5, "Tyre", "Dark", .16)
    for y, z, a in around(8):
        for s in (-1, 1):
            p.box((s * .235, y * .26, z * .26), (.05, .22, .12), "Orange", 0, (1, .3), rot=(("X", a),)).box((s * .245, y * .22, z * .22), (.05, .12, .07), "Yellow", 0, rot=(("X", a),))
    return [p]


def wheel_neon():
    p = tyre(Part("Wheel"), .4, .5, "Night", "Night", .26)
    for y, z, a in around(12):
        for s in (-1, 1):
            p.box((s * .24, y * .3, z * .3), (.04, .05, .17), "Glow", 0, rot=(("X", a),))
    for y, z, a in around(3):
        for s in (-1, 1):
            p.box((s * .19, y * .13, z * .13), (.04, .24, .06), "Glow", 0, rot=(("X", a),))
    return [p]


def wheel_donut():
    p = Part("Wheel")
    ring = [(.12, .1), (.16, .2), (.27, .25), (.37, .17), (.4, 0), (.37, -.17), (.27, -.25), (.16, -.2), (.12, -.1), (.12, .1)]
    p.lathe((0, 0, 0), [(r, h, "Dough") for r, h in ring], 14, Y90)
    for s in (-1, 1):
        side = [(.13, s * .15), (.17, s * .235), (.27, s * .285), (.35, s * .22), (.375, s * .13)]
        p.lathe((0, 0, 0), [(r, h, "Pink") for r, h in side], 14, Y90)
        for i, (y, z, a) in enumerate(around(9)):
            p.box((s * .28, y * (.24 + .05 * (i % 2)), z * (.24 + .05 * (i % 2))), (.04, .08, .03), ("White", "Yellow", "Teal")[i % 3], 0, rot=(("X", a + i * 50),))
    return [p]

# --- Extras for drivers -------------------------------------------------------
# Crown and headphones hang on the Head (chin at 0), the cape on the Torso.

def extra_crown():
    p = Part("Extra").cyl((0, 0, .07), .27, .29, .16, "Gold", 10)
    for x, y, a in around(5):
        p.box((x * .27, y * .27, .2), (.13, .13, .18), "Gold", 0, (.2, .2), rot=(("Z", a),)).ball((x * .28, y * .28, .31), .045, "Red", 6, 4)
    return [p]


def extra_headphones():
    p = Part("Extra")
    for i in range(7):
        a = math.radians(i * 30)
        p.box((math.cos(a) * .56, -.02, .36 + math.sin(a) * .54), (.07, .14, .3), "Dark", .02, rot=(("Y", -i * 30),))
    for s in (-1, 1):
        p.cyl((s * .57, -.02, .32), .19, .17, .14, "Pink", 10, Y90).cyl((s * .65, -.02, .32), .1, .1, .05, "Glow", 8, Y90)
    return [p]


def extra_cape():
    p = Part("Extra")
    p.loft([(-.2, .2, .28, .4), (-.27, .3, -.3, .38), (-.31, .3, -.34, .32)], "Purple", .12)
    return [p.box((0, -.17, .37), (.46, .18, .09), "Gold", .03)]


def toolbox():
    """The mystery toolbox. The Lid opens around its back edge. Front = +Y."""
    b = Part("Box").box((0, 0, .42), (1.7, .95, .8), "Red", .07)
    b.box((0, 0, .06), (1.78, 1.03, .12), "Dark", .03).box((0, 0, .82), (1.76, 1.0, .08), "Metal", .02).box((0, 0, .85), (1.5, .76, .06), "Dark", 0)
    for s in (-1, 1):
        b.box((s * .55, .5, .72), (.2, .08, .26), "Metal", .03).box((s * .87, 0, .42), (.06, .5, .12), "Metal", .02)
    poly(b, (0, .49, .42), [(-.16, .1), (-.16, .19), (-.08, .27), (.08, .27), (.17, .18), (.17, .06), (.06, -.03), (.06, -.1), (-.05, -.1), (-.05, .03), (.06, .11), (.06, .14), (.03, .17), (-.03, .17), (-.05, .1)], .08, "Yellow")
    b.box((0, .49, .25), (.11, .08, .1), "Yellow", 0)
    l = Part("Lid", (0, -.46, .86))
    l.loft([(.94, .82, 0, .16), (.8, .84, 0, .3), (.12, .84, 0, .3), (0, .82, 0, .16)], "Red", .2)
    for s in (-1, 1):
        l.box((s * .36, .46, .38), (.09, .1, .2), "Metal", .02).box((s * .55, .95, .06), (.18, .06, .16), "Metal", .02)
    return [b, l.box((0, .46, .5), (.84, .13, .11), "Dark", .04)]


# --------------------------------------------------------------- Drivers ---
# Everybody is the SAME person: one head, one body, two simple eyes, no mouth.
# A driver is only an outfit (colours) plus headgear. Chin at 0, head .66 tall.
#   driver_x = sitting (Torso, Head). The origin is the seat, so any driver fits any car.
#   stand_x  = standing, with separate arms and legs so the game can pose them.

def new_head(skin="Skin", ears=True, z=0.0):
    h = Part("Head", (0, 0, z)).box((0, 0, .33), (.84, .72, .66), skin, .1, (.94, .94))
    if ears:
        h.mirror(lambda k: h.box((k * .43, 0, .27), (.09, .16, .18), skin))
    return h


def head_rookie(z):
    h = new_head("Skin", z=z)
    h.box((0, -.05, .52), (.94, .8, .38), "Suit", .11, (.8, .78)).box((0, -.27, .27), (.94, .36, .42), "Suit", .07)             # Open helmet.
    h.mirror(lambda k: h.box((k * .43, -.02, .25), (.12, .34, .3), "Suit"))
    return h.box((0, .34, .52), (.8, .12, .13), "Band", .03).box((0, -.06, .705), (.2, .66, .06), "SuitTrim", .02).box((0, -.455, .4), (.2, .05, .44), "SuitTrim", .015)


def head_chef(z):
    h = new_head("SkinTan", z=z).box((0, -.2, .3), (.88, .4, .36), "Hair", .07)
    h.box((0, 0, .65), (.8, .7, .16), "White", .04).box((0, 0, .88), (.78, .7, .36), "White", .12, (1.2, 1.2))
    return h.mirror(lambda k: h.box((k * .12, .39, .13), (.22, .08, .1), "Hair", .03, rot=(("Y", k * 16),)))


def head_viking(z):
    h = new_head("Skin", False, z).box((0, -.22, .3), (.88, .36, .4), "Beard", .07)
    h.box((0, .08, .1), (.9, .72, .3), "Beard", .08).box((0, .3, -.06), (.5, .3, .22), "Beard", .06, (1.3, 1))
    h.box((0, -.02, .56), (.92, .8, .32), "Metal", .08, (.72, .7)).box((0, -.02, .44), (.96, .84, .11), "Gold", .03).box((0, -.02, .6), (.12, .82, .32), "Gold", .03, (1, .74))
    return h.mirror(lambda k: h.box((k * .54, 0, .52), (.24, .19, .19), "Trim", .04).box((k * .66, 0, .72), (.15, .15, .34), "Trim", .03, (.35, .35), shift=(k * .03, 0)))


def head_froggy(z):
    h = new_head("SkinDeep", False, z)
    h.box((0, -.05, .54), (.96, .82, .32), "Frog", .1, (.84, .84)).box((0, -.24, .27), (.96, .44, .5), "Frog", .09)
    h.mirror(lambda k: h.box((k * .42, 0, .25), (.13, .5, .5), "Frog")).box((0, -.46, .5), (.26, .06, .2), "FrogLight", .02).box((-.2, -.46, .24), (.16, .06, .14), "FrogLight", .02).box((.22, -.46, .2), (.2, .06, .18), "FrogLight", .02)
    return h.mirror(lambda k: h.box((k * .27, .12, .77), (.28, .28, .26), "Frog", .07, (.8, .8)).box((k * .27, .255, .78), (.17, .05, .15), "White", .03).box((k * .27, .285, .78), (.07, .03, .1), "Eye", .01))


def head_robo(z):
    h = new_head("Mint", False, z).box((0, .355, .32), (.66, .06, .4), "Dark", .03).box((0, -.375, .33), (.44, .05, .3), "Metal", .02).box((0, -.4, .36), (.24, .04, .08), "Glow", 0)
    h.mirror(lambda k: h.cyl((k * .45, 0, .33), .15, .13, .1, "Metal", 8, (("Y", 90 * k),)))
    return h.cyl((0, 0, .76), .035, .035, .2, "Metal", 6).box((0, 0, .9), (.15, .15, .15), "Red", .04)


def head_astro(z):
    h = new_head("SkinTan", False, z)
    h.box((0, -.06, .57), (.98, .84, .3), "White", .1, (.8, .8)).box((0, -.23, .28), (.98, .5, .56), "White", .1)
    h.mirror(lambda k: h.box((k * .435, .1, .29), (.13, .54, .56), "White")).box((0, -.48, .34), (.3, .06, .3), "Metal", .02)
    h.box((0, .33, .65), (.9, .14, .1), "Orange", .03).box((0, .33, 0), (.9, .14, .1), "Orange", .03)
    return h.mirror(lambda k: h.box((k * .43, .33, .32), (.1, .14, .6), "Orange", .03).cyl((k * .52, -.06, .32), .15, .12, .09, "Orange", 8, (("Y", 90 * k),)))


# who: [head, top, trousers, hands, shoes, belt, eye colour, eye depth]
PEOPLE = {
    "rookie": (head_rookie, "Suit", "Suit", "Skin", "Dark", "Dark", "Eye", .365),
    "chef": (head_chef, "White", "Navy", "SkinTan", "Dark", "Dark", "Eye", .365),
    "viking": (head_viking, "WoodDark", "Dark", "Skin", "Dark", "Gold", "Eye", .365),
    "froggy": (head_froggy, "Frog", "Frog", "SkinDeep", "Green", "Green", "Eye", .365),
    "robo": (head_robo, "Metal", "Dark", "Mint", "Dark", "Teal", "Glow", .39),
    "astro": (head_astro, "White", "White", "SkinTan", "Metal", "Orange", "Eye", .365),
}


def torso(who, z):
    _, top, _, _, _, belt, _, _ = PEOPLE[who]
    t = Part("Torso", (0, 0, z)).box((0, 0, .2), (.54, .36, .46), top, .06, (.68, .8)).box((0, 0, .01), (.55, .37, .09), belt, .02)
    if who == "rookie":
        t.box((0, .16, .22), (.13, .06, .3), "SuitTrim", .01)
    elif who == "chef":
        t.box((0, .04, .39), (.44, .36, .1), "Red", .03).box((.02, .19, .3), (.12, .06, .14), "Red", .02)
    elif who == "viking":
        t.box((0, 0, .36), (.6, .44, .14), "Wood", .05)
    elif who == "froggy":
        t.box((0, .15, .2), (.3, .06, .3), "FrogLight", .03, (.8, 1))
    elif who == "robo":
        t.box((0, .16, .24), (.22, .06, .16), "Glow", .02)
    elif who == "astro":
        t.box((0, -.28, .22), (.42, .22, .44), "Metal", .05).box((0, .155, .24), (.24, .06, .15), "Orange", .02)
    return t


def add_eyes(p, who, sad=False):
    _, _, _, _, _, _, ink, y = PEOPLE[who]
    if who == "froggy":
        p.mirror(lambda k: p.box((k * .18, y, .27 if sad else .29), (.13, .04, .16 if sad else .2), "White", .018).box((k * .17, y + .02, .24 if sad else .27), (.07, .04, .1), "Eye", .01))
    else:
        p.mirror(lambda k: p.box((k * .18, y, .26 if sad else .29), (.115, .04, .14 if sad else .2), ink, .018))
    if sad:              # Worried eyebrows, so a sad face still reads without a mouth.
        p.mirror(lambda k: p.box((k * .2, y + .02, .41), (.22, .05, .055), ink, .012, rot=(("Y", k * 24),)))
    return p


def seated(who):
    make, top, _, hands, _, _, _, _ = PEOPLE[who]
    t = torso(who, .04)
    t.mirror(lambda k: t.box((k * .29, .13, .24), (.15, .42, .16), top, rot=(("Z", k * 14), ("X", -16))).box((k * .22, .36, .19), (.13, .13, .13), hands))
    return [t, add_eyes(make(.46), who)]


def standing(who):
    make, top, trousers, hands, shoes, _, _, _ = PEOPLE[who]
    parts = [torso(who, .4), make(.82)]
    for k, side in ((-1, "L"), (1, "R")):
        parts.append(Part("Leg" + side, (k * .13, 0, .4)).box((0, 0, -.16), (.18, .2, .32), trousers).box((0, .02, -.335), (.2, .3, .13), shoes))
        parts.append(Part("Arm" + side, (k * .24, 0, .76)).box((0, 0, -.15), (.16, .2, .36), top, None, (.8, .85)).box((0, 0, -.36), (.13, .15, .13), hands))
    return parts + [add_eyes(Part("Happy", (0, 0, .82)), who), add_eyes(Part("Sad", (0, 0, .82)), who, True)]


# --------------------------------------------------------------- Goodies ---

def coin():
    return [Part("Coin").lathe((0, 0, 0), [(0, .035, "GoldDark"), (.22, .035, "Gold"), (.25, .07, "Gold"), (.36, .05, "Gold"), (.36, -.05, "Gold"), (.25, -.07, "Gold"), (.22, -.035, "GoldDark"), (0, -.035, "GoldDark")], 12, X90)
            .box((0, 0, 0), (.09, .11, .24), "Gold", 0)]


def item_box():
    p = Part("ItemBox").box((0, 0, 0), (1, 1, 1), "Glow", .12)
    for k in range(4):
        m = Matrix.Rotation(math.radians(90 * k), 4, "Z")
        for x, z, w, h in ((0, .24, .34, .12), (.13, .12, .12, .22), (.03, 0, .22, .12), (-.02, -.1, .12, .12), (-.02, -.3, .13, .13)):
            p.box(m @ Vector((x, -.5, z)), (w, .06, h), "Purple", 0, rot=(("Z", 90 * k),))
    return [p]


def turbo():
    return [Part("Turbo").cyl((0, 0, 0), .34, .34, .8, "Red", 12, cut=.05).cyl((0, 0, .05), .355, .355, .22, "White", 12)
            .cyl((0, 0, .5), .28, .12, .22, "Metal", 12).cyl((0, 0, .66), .07, .07, .14, "Dark", 8).box((.1, 0, .76), (.34, .1, .08), "Dark", .02)
            .star((0, -.36, .05), .15, .05, "Yellow")]


def rocket():
    p = Part("Rocket").lathe((0, 0, 0), [(0, 1.35, "Red"), (.2, 1.12, "Red"), (.4, .7, "White"), (.48, .1, "White"), (.42, -.7, "Metal"), (.3, -.95, "Dark"), (0, -.9, "Dark")], 12, (("X", -90),))
    for k in range(4):
        m = Matrix.Rotation(math.radians(45 + 90 * k), 4, "Y")
        p.box(m @ Vector((0, -.62, .56)), (.1, .5, .46), "Red", .03, (1, .6), rot=(("Y", 45 + 90 * k),))
    return [p]


def shield():
    return [Part("Shield").star((0, 0, 0), .72, .12, "Blue", 6, .84).star((0, -.05, 0), .56, .12, "White", 6, .84).star((0, -.12, 0), .36, .1, "Blue")]


def glove():
    return [Part("Glove").ball((0, .25, 0), (.45, .5, .42), "Red", 10, 7).ball((-.38, .18, .1), (.18, .3, .2), "Red", 8, 5)
            .cyl((0, -.28, 0), .32, .34, .28, "White", 10, X90, .05)]


def spill():
    """Oil can, about to be tipped over."""
    r = (("Y", 24),)
    p = Part("Spill").box((0, 0, 0), (.62, .34, .8), "Red", .06, rot=r).box((0, 0, 0), (.66, .36, .2), "White", 0, rot=r)
    p.cyl((.36, 0, .42), .08, .08, .24, "Dark", 8, r).box((-.02, 0, .5), (.34, .1, .08), "Dark", .02, rot=r)
    return [p.cyl((.5, 0, -.52), .42, .38, .06, "Oil", 10).ball((.52, 0, .2), (.08, .08, .13), "Oil", 7, 5)]


def puddle():
    """What the can leaves on the road."""
    p = Part("Puddle")
    for i, (x, y, r) in enumerate(((0, 0, .95), (.6, .5, .5), (-.6, -.5, .52), (-.6, .55, .36), (.55, -.6, .4))):
        p.cyl((x, y, .03 - i * .004), r, r * .94, .06, "Oil", 11)
    return [p.cyl((-.1, .1, .066), .5, .46, .02, "OilShine", 9).cyl((.05, .2, .08), .26, .24, .02, "Mint", 8).cyl((.1, .24, .092), .12, .1, .02, "Yellow", 7)]


def coil(p, x, y, z0, turns, r, h):
    for i in range(turns):
        p.cyl((x, y, z0 + (i + .5) * h / turns), r, r, h / turns * .55, "Metal" if i % 2 else "Yellow", 9, (("X", 10 if i % 2 else -10),))
    return p


def spring():
    p = coil(Part("Spring"), 0, 0, -.42, 6, .3, .85)
    return [p.box((0, 0, -.48), (.8, .8, .12), "Red", .03).box((0, 0, .5), (.8, .8, .12), "Red", .03)]


def magnet():
    p = Part("Magnet")
    for i in range(7):   # Horseshoe.
        a = math.radians(i * 30)
        p.box((math.cos(a) * .4, 0, math.sin(a) * .4 + .05), (.28, .26 + .02 * (i % 2), .23), "Red", 0, rot=(("Y", -i * 30),))
    for s in (-1, 1):
        p.box((s * .4, 0, -.2), (.28, .26, .34), "Red", .02).box((s * .4, 0, -.46), (.28, .27, .22), "White", .02)
    return [p]


def paint():
    """Paint balloon."""
    p = Part("Paint").ball((0, 0, 0), (.48, .48, .54), "Purple", 10, 8).cyl((0, 0, -.58), .12, .04, .14, "Purple", 7)
    for x, z, r in ((-.16, .16, .13), (.14, -.1, .16), (.12, .26, .08)):
        p.ball((x, -.4, z), (r, .1, r), "Frog", 8, 5)
    return [p]


def drone():
    """Delivery drone with a heavy weight."""
    p = Part("Drone").box((0, 0, .3), (.62, .62, .2), "Dark", .05).box((0, -.32, .3), (.3, .04, .1), "Glow", 0)
    for x in (-1, 1):
        for y in (-1, 1):
            p.box((x * .36, y * .36, .34), (.42, .1, .07), "Metal", 0, rot=(("Z", x * y * 45),))
            p.cyl((x * .54, y * .54, .4), .26, .26, .04, "White", 10).cyl((x * .54, y * .54, .4), .05, .05, .14, "Red", 7)
    p.cyl((0, 0, .1), .04, .04, .3, "Metal", 6)
    return [p.box((0, 0, -.28), (.6, .6, .5), "Dark", .05, (.7, .7)).cyl((0, -.29, -.28), .13, .13, .06, "Yellow", 8, X90)]


def hook():
    """Grapple."""
    p = Part("Hook").cyl((0, -.3, 0), .07, .07, .9, "WoodDark", 7, X90).cyl((0, .2, 0), .13, .13, .2, "Metal", 8, X90)
    for k in range(3):
        m = Matrix.Rotation(math.radians(90 + 120 * k), 4, "Y")
        p.box(m @ Vector((.2, .38, 0)), (.36, .12, .12), "Metal", .02, rot=(("Y", 90 + 120 * k), ("Z", 28)))
        p.box(m @ Vector((.42, .3, 0)), (.12, .34, .12), "Red", .02, rot=(("Y", 90 + 120 * k), ("Z", 14)))
    return [p]


def horn():
    return [Part("Horn").lathe((0, 0, 0), [(0, .62, "Dark"), (.4, .7, "Gold"), (.5, .76, "Gold"), (.5, .68, "Gold"), (.24, .3, "Gold"), (.1, -.1, "Gold"), (.1, -.4, "Dark"), (0, -.4, "Dark")], 12, (("Y", 55),))
            .ball((-.5, 0, -.35), .28, "Red", 9, 6)]

# ------------------------------------------------------------ Road signs ---

def poly(p, at, points, depth, color):
    """Flat extruded shape facing the driver. points: (x, z)"""
    bm = bmesh.new()
    front = [bm.verts.new((x, -depth / 2, z)) for x, z in points]
    back = [bm.verts.new((x, depth / 2, z)) for x, z in points]
    n = len(points)
    bm.faces.new(front); bm.faces.new(back)
    for i in range(n):
        bm.faces.new((front[i], front[(i + 1) % n], back[(i + 1) % n], back[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return p._add(bm, color, p._mx(at, ()))


def arrow(p, at, size, up, color="White"):
    k = 1 if up else -1
    return poly(p, at, [(x * size, z * size * k) for x, z in ((0, .5), (.5, 0), (.2, 0), (.2, -.5), (-.2, -.5), (-.2, 0), (-.5, 0))], .08, color)


def board(p, at, w, h, base, stripe, n, depth=.12, slant=.5):
    """Striped panel, like road work boards."""
    x, y, z = at
    p.box(at, (w, depth, h), base, .02)
    step = w / n
    for i in range(n):
        x0 = -w / 2 + i * step
        k = h * slant
        pts = [(x0, -h / 2), (x0 + step * .5, -h / 2), (min(w / 2, x0 + step * .5 + k), h / 2), (min(w / 2, x0 + k), h / 2)]
        poly(p, (x, y - depth / 2, z), pts, .03, stripe)
        poly(p, (x, y + depth / 2, z), pts, .03, stripe)
    return p


def lamp(p, at, color="Yellow"):
    x, y, z = at
    return p.box((x, y, z), (.16, .12, .1), "Dark", 0).cyl((x, y, z + .17), .13, .13, .1, color, 10, X90)


# --- ORANGE: jump ---

def cone_shape(p, x, y, k=1.15):
    p.box((x, y, .05 * k), (.6 * k, .6 * k, .1 * k), "Orange", .03).cyl((x, y, .25 * k), .22 * k, .165 * k, .3 * k, "Orange", 8)
    p.cyl((x, y, .5 * k), .165 * k, .115 * k, .2 * k, "White", 8).cyl((x, y, .73 * k), .115 * k, .06 * k, .26 * k, "Orange", 8)


def cones():
    p = Part("Cones")
    for x, y, k in ((-.8, .1, 1), (0, -.15, 1.08), (.8, .1, 1)):
        cone_shape(p, x, y, k)
    return [p]


def barricade():
    p = Part("Barricade")
    board(p, (0, 0, .62), 2.3, .3, "White", "Orange", 6)
    board(p, (0, 0, .25), 2.3, .22, "White", "Orange", 6)
    for s in (-1, 1):
        p.box((s * .95, .14, .4), (.12, .1, .85), "Metal", .02, rot=(("X", 14),)).box((s * .95, -.16, .4), (.12, .08, .85), "Metal", .02, rot=(("X", -10),))
        lamp(p, (s * .95, 0, .84), "Lamp")
    return [p]


def barrel():
    return [Part("Barrel").lathe((0, 0, 0), [(0, .72, "Orange"), (.5, .72, "Orange"), (.56, .62, "Orange"), (.6, .4, "White"), (.6, .16, "Orange"), (.6, -.1, "White"), (.6, -.34, "Orange"), (.56, -.62, "Dark"), (.62, -.72, "Dark"), (0, -.72, "Dark")], 12, Y90)
            .box((.74, 0, 0), (.08, .5, .14), "Dark", .02)]


def boom():
    """Barrier arm that swings down into its lane."""
    b = Part("Base").box((1.2, 0, .4), (.36, .44, .8), "Orange", .05).box((1.2, 0, .84), (.42, .5, .1), "Dark", .02)
    lamp(b, (1.2, 0, .93), "TailLamp")
    a = Part("Arm", (1.2, 0, .62))
    a.box((.12, -.02, 0), (.44, .26, .26), "Dark", .04)
    for i in range(6):
        a.box((-.2 - (i + .5) * .37, -.02, 0), (.37, .13, .2), "Orange" if i % 2 == 0 else "White", 0)
    return [b, a.box((-2.46, -.02, 0), (.08, .16, .24), "Red", 0)]


def boxes():
    p = Part("Boxes")
    for x, y, z, sz, a in ((-.56, .02, .44, .88, 6), (.52, 0, .4, .8, -9)):
        r = (("Z", a),)
        m = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(a), 4, "Z")
        p.box((x, y, z), (sz, sz, sz), "Wood", .02, rot=r).box((x, y, z), (sz * .16, sz * 1.02, sz * 1.02), "WoodDark", 0, rot=r)
        for s in (-1, 1):
            poly(p, m @ Vector((s * sz * .3, -sz / 2, -.1)), [(-.07, -.1), (.07, -.1), (.07, .02), (.12, .02), (0, .14), (-.12, .02), (-.07, .02)], .02, "Orange")
    return [p]


def oil():
    p = Part("Oil")
    for i, (x, y, r) in enumerate(((0, 0, .85), (.55, .6, .5), (-.5, -.6, .52), (-.6, .45, .34))):
        p.cyl((x, y, .025 - i * .004), r, r * .94, .05, "Oil", 11)
    p.cyl((-.12, .1, .055), .42, .4, .02, "OilShine", 9).cyl((.05, .2, .066), .2, .18, .02, "Mint", 8)
    return [p.cyl((.78, -.7, .26), .26, .26, .62, "Red", 10, (("X", 90), ("Y", 25)), .03).cyl((.78, -.7, .26), .27, .27, .14, "White", 10, (("X", 90), ("Y", 25)))]


# --- YELLOW + BLACK: jump or duck ---

def pipe():
    p = Part("Pipe")
    z = 1.08
    for i in range(7):
        p.cyl((-.93 + i * .31, 0, z), .13, .13, .31, "Yellow" if i % 2 == 0 else "Dark", 8, Y90)
    for s in (-1, 1):
        p.cyl((s * 1.13, 0, z - .06), .13, .13, .3, "Yellow", 8, (("Y", s * 45),))
        for k, (h, c) in enumerate(((.8, "Yellow"), (.55, "Dark"), (.28, "Yellow"))):
            p.cyl((s * 1.21, 0, h), .13, .13, .28, c, 8)
        p.box((s * 1.21, 0, .07), (.44, .44, .14), "Dark", .04)
    return [p]


# --- BLUE: duck, the only way ---

def sign():
    p = Part("Sign").box((0, 0, 2.18), (2.74, .2, 2.2), "White", .06).box((0, 0, 2.18), (2.58, .24, 2.04), "Blue", .05)
    arrow(p, (0, -.13, 2.3), 1.35, False)
    board(p, (0, 0, 1.0), 2.74, .2, "Yellow", "Dark", 8, .26)
    for s in (-1, 1):
        p.box((s * 1.28, .04, .5), (.14, .16, 1.0), "Metal", .02).box((s * 1.28, .04, .06), (.3, .5, .12), "Dark", .03)
    return [p]


# --- RED + WHITE: go around ---

def closed():
    p = Part("Closed")
    for z in (.5, 1.15, 1.8):
        board(p, (0, 0, z), 2.4, .42, "White", "Red", 5)
    for s in (-1, 1):
        p.box((s * .95, .12, 1.1), (.14, .12, 2.2), "Metal", .02).box((s * .95, .05, .06), (.2, .9, .12), "Dark", .03)
        lamp(p, (s * .95, 0, 2.2), "TailLamp")
    p.cyl((0, -.14, 1.3), .62, .62, .08, "White", 16, X90).cyl((0, -.17, 1.3), .55, .55, .08, "Red", 16, X90).box((0, -.22, 1.3), (.72, .05, .2), "White", 0)
    return [p]


def dumpster():
    p = Part("Dumpster").box((0, 0, .82), (2.3, 1.2, 1.2), "Red", .08, (1.04, 1.12))
    p.box((0, .02, 1.5), (2.54, 1.46, .2), "Dark", .05, rot=(("X", -3),))
    for x in (-.95, .95):
        p.box((x, -.66, .8), (.14, .1, 1.0), "White", .02, rot=(("X", 3.5),))
    p.mirror(lambda k: p.box((k * 1.22, 0, 1.05), (.14, .6, .18), "Dark", .03))
    p.mirror(lambda k: [p.cyl((k * .85, y, .13), .13, .13, .12, "Tyre", 8, Y90) for y in (-.4, .4)])
    return [p.cyl((0, -.68, .84), .42, .42, .07, "White", 8, X90).box((0, -.72, .84), (.52, .05, .15), "Red", 0)]


def bollards():
    """Three posts that shoot up out of the road."""
    b = Part("Base").box((0, 0, .03), (2.2, .8, .06), "Metal", .02)
    j = Part("Jack")
    for x in (-.72, 0, .72):
        b.cyl((x, 0, .065), .27, .27, .03, "Dark", 10)
        j.lathe((x, 0, 0), [(.2, 0, "Red"), (.2, .7, "White"), (.2, 1.0, "Red"), (.2, 1.3, "White"), (.2, 1.6, "Red"), (.2, 1.85, "Red"), (.13, 1.97, "Red"), (0, 2.0, "Red")], 10)
    return [b, j]

# --------------------------------------------------------------- Traffic ---
# You can drive on every roof. Roof heights are in track_feature.gd.

def road_wheels(p, x, ys, r=.36, w=.3):
    for y in ys:
        p.mirror(lambda k: p.cyl((k * x, y, r), r + .07, r + .07, w * .8, "Dark", 12, Y90))
        p.mirror(lambda k: p.cyl((k * (x + .02), y, r), r, r, w, "Tyre", 12, Y90, r * .16).cyl((k * (x + .02 + w / 2), y, r), r * .54, r * .47, .05, "Rim", 8, (("Y", 90 * k),)))


def cabin(p, base, roof, z0, z1, side):
    """Leaning cabin with windows all around. base / roof: (half width, front, back)"""
    b = [(-base[0], base[1], z0), (base[0], base[1], z0), (base[0], base[2], z0), (-base[0], base[2], z0)]
    t = [(-roof[0], roof[1], z1), (roof[0], roof[1], z1), (roof[0], roof[2], z1), (-roof[0], roof[2], z1)]
    p.skin([b, t], "Paint").pane(b[1], b[0], t[0], t[1], "Glass").pane(b[3], b[2], t[2], t[3], "Glass")
    for u in side:
        p.pane(b[2], b[1], t[1], t[2], "Glass", u).pane(b[0], b[3], t[3], t[0], "Glass", (1 - u[1], 1 - u[0]))


def town_car(kind):
    p = Part("Car")
    p.hull([(2.14, .66, .78, .66, .32, .56, .74), (1.95, .76, .92, .8, .26, .58, .82), (.8, .78, .96, .86, .24, .6, .92), (-1.4, .78, .96, .86, .24, .6, .94), (-2.0, .76, .92, .82, .28, .6, .9), (-2.14, .66, .78, .7, .34, .58, .8)], "Paint")
    two = ((.09, .5), (.56, .91))
    if kind == "van":
        cabin(p, (.82, 1.0, -2.0), (.7, .45, -1.8), .9, 1.45, ((.05, .33), (.37, .65), (.69, .93)))
        p.mirror(lambda k: p.box((k * .5, -.7, 1.48), (.07, 2.0, .07), "Metal", 0))
    elif kind == "pickup":
        cabin(p, (.82, 1.0, -.55), (.68, .5, -.4), .9, 1.45, ((.1, .88),))
        p.mirror(lambda k: p.box((k * .8, -1.3, 1.02), (.12, 1.5, .24), "Paint", .03)).box((0, -2.02, 1.02), (1.72, .12, .24), "Paint", .03).box((0, -1.3, .94), (1.5, 1.4, .05), "Dark", 0)
        for x, y in ((-.36, -.95), (.36, -1.1), (-.05, -1.66)):      # Load, so the bed is a fair landing.
            p.box((x, y, 1.18), (.62, .58, .52), "Wood").box((x, y, 1.18), (.14, .6, .54), "WoodDark", 0)
    else:
        cabin(p, (.8, .9, -1.4), (.64, .3, -.95), .9, 1.45, two)
    p.box((0, 2.14, .42), (1.8, .16, .18), "Dark", .04).box((0, -2.14, .44), (1.8, .16, .18), "Dark", .04).box((0, 2.12, .64), (.86, .08, .14), "Dark", .015)
    lamps(p, .58, 2.12, .65, .11); tails(p, .56, -2.12, .72, .32)
    p.box((0, -2.13, .66), (.4, .06, .14), "White", 0).mirror(lambda k: p.box((k * .86, .72, 1.0), (.26, .1, .13), "Paint", .03))
    road_wheels(p, .84, (-1.3, 1.3))
    if kind == "taxi":
        p.box((0, -.3, 1.53), (.6, .3, .18), "White", .03).box((0, -.3, 1.53), (.4, .32, .07), "Dark", 0)
        p.mirror(lambda k: [p.box((k * .95, -.75 + i * .3, .62), (.05, .15, .12), "Dark", 0) for i in range(6)])
    if kind == "sedan":
        for x in (.12, -.3):
            stripe(p, [(1.95, .82), (.95, .91)], x, x + .18, "White")
    return [p]


def bus():
    p = Part("Bus").box((0, 0, 1.6), (2.46, 12.0, 2.5), "Paint", .16).box((0, 0, .42), (2.5, 12.1, .22), "Dark", .04).box((0, 0, 1.08), (2.49, 12.04, .16), "Trim", 0)
    for i in range(6):
        p.mirror(lambda k: p.box((k * 1.22, -4.9 + i * 1.75, 1.95), (.06, 1.42, .92), "Glass", 0))
    p.mirror(lambda k: p.box((k * 1.22, 5.2, 1.5), (.06, .9, 1.8), "Glass", 0))
    p.box((0, -5.99, 2.0), (1.9, .08, .86), "Glass", 0).box((0, 5.99, 1.85), (2.1, .08, 1.2), "Glass", 0)
    lamps(p, .9, 6.03, .8, .15); tails(p, .9, -6.03, .82, .34)
    p.box((0, -6.02, 1.3), (1.0, .05, .3), "White", .02)
    p.box((0, 0, 2.86), (2.1, 11.6, .06), "White", 0)      # Roof you can drive on, with arrows.
    for i in range(5):
        p.mirror(lambda k: p.box((k * .3, -4.6 + i * 2.3, 2.895), (.24, .9, .03), "Paint", 0, rot=(("Z", k * 45),)))
    road_wheels(p, 1.1, (-3.7, 3.8), .46, .3)
    return [p]


# ------------------------------------------------------------------ Ramp ---

def ramp():
    """8 m long, 1.6 m high. The bright arrows mark where to swipe up."""
    p = Part("Ramp")
    p.skin([[(x, -4.0, 0), (x, 4.0, 0), (x, 4.0, 1.6), (x, 3.85, 1.6), (x, -4.0, .03)] for x in (-1.3, 1.3)], "Blue")
    def slab(y0, y1, x0, x1, up, color):
        z = lambda y: (y + 4) * .2 + up
        p.skin([[(x, y0, z(y0)), (x, y1, z(y1)), (x, y1, z(y1) - .05), (x, y0, z(y0) - .05)] for x in (x0, x1)], color)
    slab(-3.9, 3.85, -1.14, 1.14, .035, "Metal")
    slab(0, 3.8, -1.05, 1.05, .05, "Navy")
    for i in range(3):
        for k in (-1, 1):
            y, at = .35 + i * 1.15, lambda x, y: (x, y, (y + 4) * .2 + .075)
            q = [at(0, y + .75), at(k * .85, y), at(k * .85, y + .42), at(0, y + 1.17)]
            p.skin([q, [(a, b, c - .05) for a, b, c in q]], "Glow")
    return [p]


# ------------------------------------------------------------------ Podium ---

def digit(p, n, at, h, color):
    """Blocky number, made to be read from the front (+Y)."""
    x, y, z = at
    w, t = h * .56, h * .2
    bars = {1: "rs", 2: "atmlb", 3: "atmsb"}[n]
    spots = {"a": (0, h / 2 - t / 2, w, t), "m": (0, 0, w, t), "b": (0, -h / 2 + t / 2, w, t), "t": (-w / 2 + t / 2, h / 4, t, h / 2),
             "s": (-w / 2 + t / 2, -h / 4, t, h / 2), "l": (w / 2 - t / 2, -h / 4, t, h / 2), "r": (-w / 2 + t / 2, h / 4, t, h / 2)}
    for k in bars:
        dx, dz, sx, sz = spots[k]
        if n == 1:
            dx = 0
        p.box((x + dx, y, z + dz), (sx, .08, sz), color, 0)
    if n == 1:
        p.box((x + t * .8, y, z + h * .34), (t * 1.1, .08, t * .8), color, 0)
    return p


def podium():
    """1st in the middle, 2nd on the viewer's left, 3rd on the right."""
    p = Part("Podium")
    for n, x, h, metal in ((1, 0, 1.2, "Gold"), (2, 1.32, .82, "Rim"), (3, -1.32, .52, "GoldDark")):
        p.box((x, 0, h / 2), (1.3, 1.3, h), "White", .04)
        p.box((x, 0, h + .02), (1.34, 1.34, .1), metal, .03)
        p.box((x, .66, h / 2 - .02), (.98, .05, min(.78, h - .16)), metal, .02)
        digit(p, n, (x, .7, h / 2 - .02), min(.56, h - .24), "Dark")
    return [p]


# ------------------------------------------------------------------ City ---
# One colour per house: the wall, a darker shade and a lighter shade of it (the
# game mixes those). Front = -Y, ground at 0, 5 m underground for hills.

def window(p, x, z, w=1.35, h=1.75):
    p.box((x, 0, z), (w + .3, .2, h + .3), "WallLight", 0).box((x, -.07, z), (w, .14, h), "Window", 0).box((x, -.16, z - h / 2 - .1), (w + .5, .4, .18), "WallDark", 0)


def door(p, x, w=1.3, h=2.5):
    p.box((x, 0, h / 2 + .1), (w + .34, .24, h + .24), "WallLight", 0).box((x, -.08, h / 2 + .05), (w, .16, h - .1), "WallDark", 0).box((x, -.5, .13), (w + .7, 1.0, .26), "Concrete")


def house(w, h, d=8):
    p = Part("Building").box((0, d / 2, (h - 5) / 2), (w, d, h + 5), "Wall", .35).box((0, d / 2, -2.2), (w + .2, d + .2, 5.4), "WallDark", .25)
    return p.box((0, d / 2, h + .1), (w + .5, d + .5, .55), "WallLight", .18).box((0, d / 2, h + .38), (w - .5, d - .5, .06), "WallDark", 0)


def awning(p, w, z):
    for i in range(8):
        x = (i - 3.5) * w / 8
        c = "Awning" if i % 2 else "White"
        p.box((x, -.75, z), (w / 8, 1.6, .16), c, 0, rot=(("X", 22),)).box((x, -1.46, z - .43), (w / 8, .08, .3), c, 0)


def bld_shop():
    p = house(10, 7.6)
    door(p, 0); awning(p, 9, 3.55)
    p.mirror(lambda k: p.box((k * 2.9, 0, 1.6), (3.3, .2, 2.1), "WallLight", 0).box((k * 2.9, -.07, 1.6), (3.0, .14, 1.8), "Window", 0))
    for i in range(4):
        window(p, (i - 1.5) * 2.35, 5.75)
    return [p.box((2.6, 5, 8.6), (1.8, 1.6, 1.3), "Metal")]


def bld_brownstone():
    p = house(9, 14.2)
    door(p, -2.7)
    for f in range(4):
        for i in range(3):
            if f or i:
                window(p, (i - 1) * 2.7, 2.0 + f * 3.35)
    return [p.cyl((2.2, 5, 15.6), .95, .95, 1.8, "Wood", 8).cyl((2.2, 5, 16.9), 1.15, .1, .9, "WoodDark", 8)]


def bld_office():
    p = house(11, 20.6, 9)
    door(p, 0, 2.2)
    for f in range(6):
        for i in range(4):
            if f or i in (0, 3):
                window(p, (i - 1.5) * 2.6, 2.0 + f * 3.3, 1.7, 1.9)
    return [p.box((-2, 5, 21.7), (4, 3, 1.6), "Metal").box((3.2, 4, 22.2), (.16, .16, 3.0), "Metal", 0).box((3.2, 4, 23.7), (.4, .4, .4), "Red")]


def bld_garage():
    p = house(12, 5.9)
    for x in (-3, 3):
        p.box((x, 0, 1.75), (4.6, .22, 3.7), "WallLight", 0).box((x, -.05, 1.7), (4.0, .16, 3.4), "Metal", 0)
        for k in range(3):
            p.box((x, -.12, .9 + k * .85), (4.0, .08, .12), "Rim", 0)
    board(p, (0, -.1, 4.6), 11, .8, "Yellow", "Dark", 14, .2)
    return [p.box((-3, 5, 6.7), (1.8, 1.6, 1.0), "Metal")]


def tree():
    p = Part("Tree").box((0, 0, .1), (1.2, 1.2, .5), "Concrete").box((0, 0, .36), (.94, .94, .06), "WoodDark", 0).cyl((0, 0, 1.2), .17, .12, 1.8, "WoodDark", 6)
    return [p.box((0, 0, 2.75), (2.1, 2.0, 1.7), "Leaf", .45, (.86, .86)).box((.1, -.05, 3.85), (1.5, 1.45, 1.2), "LeafLight", .36, (.7, .7))]


def street_lamp():
    """Leans over the road: +X is the road side."""
    p = Part("StreetLamp").cyl((0, 0, .2), .26, .18, .5, "Dark", 8).cyl((0, 0, 2.9), .1, .075, 5.4, "Metal", 8).box((.2, 0, 5.75), (.14, .14, .66), "Metal", .02, rot=(("Y", 45),))
    return [p.box((.85, 0, 5.96), (.95, .14, .14), "Metal", .02).box((1.4, 0, 5.98), (.8, .4, .18), "Dark", None, (.8, .8)).box((1.4, 0, 5.87), (.62, .3, .07), "Lamp", 0)]


def traffic_light():
    p = Part("TrafficLight").cyl((0, 0, .2), .26, .18, .5, "Dark", 8).cyl((0, 0, 3.2), .11, .09, 6.2, "Metal", 8).box((2.0, 0, 6.2), (4.0, .14, .14), "Metal", .02)
    for x in (2.2, 3.8):
        p.box((x, 0, 5.65), (.54, .38, 1.4), "Yellow", .07)
        for z, c in ((6.07, "Red"), (5.65, "Orange"), (5.23, "Frog")):
            p.box((x, -.19, z), (.38, .06, .36), "Dark", .05).cyl((x, -.24, z), .14, .14, .06, c, 8, X90)
    return [p]


def hydrant():
    p = Part("Hydrant").cyl((0, 0, .06), .26, .26, .16, "Red", 8, cut=.03).cyl((0, 0, .38), .18, .18, .56, "Red", 8).cyl((0, 0, .74), .23, .11, .2, "Red", 8)
    return [p.box((0, 0, .88), (.11, .11, .1), "Metal", .02).cyl((0, 0, .48), .09, .09, .6, "Metal", 8, Y90)]


def bench():
    p = Part("Bench")
    for y in (-.22, 0, .22):
        p.box((0, y, .46), (1.8, .18, .08), "Wood", .02)
    for z in (.68, .9):
        p.box((0, .36, z), (1.8, .08, .17), "Wood", .02, rot=(("X", -10),))
    return [p.mirror(lambda k: p.box((k * .7, 0, .22), (.1, .56, .42), "Dark", .02).box((k * .7, .4, .7), (.09, .07, .6), "Dark", .01, rot=(("X", -10),)))]


def bin():
    return [Part("Bin").box((0, 0, .5), (.62, .56, .92), "Green", None, (1.1, 1.1)).box((0, 0, 1.0), (.76, .7, .14), "Dark").box((0, -.3, .78), (.36, .06, .14), "Dark", .01)]


def tyres():
    """A stack by the road, like on a race track."""
    p = Part("Tyres")
    for i, c in enumerate(("Red", "White", "Red")):
        p.cyl((0, 0, .17 + i * .34), .46, .46, .33, c, 12, cut=.09)
    return [p.cyl((0, 0, 1.0), .24, .24, .05, "Dark", 12)]


def bus_stop():
    p = Part("BusStop").box((0, .1, 2.55), (3.4, 1.7, .16), "Blue", None, rot=(("X", -7),)).box((0, .72, 1.3), (3.0, .06, 1.7), "Glass", 0)
    p.mirror(lambda k: p.box((k * 1.5, .72, 1.25), (.12, .12, 2.6), "Metal", .02).box((k * 1.5, -.45, 1.2), (.12, .12, 2.5), "Metal", .02))
    return [p.box((0, .4, .5), (2.4, .5, .1), "Wood", .02).mirror(lambda k: p.box((k * .9, .4, .24), (.1, .4, .46), "Dark", .02))]


# --------------------------------------------------------- Menu pictures ---
# Only used for the icons in the menus (tools/make_icons.gd). Front = -Y.

def ui_gift():
    p = Part("Gift").box((0, 0, .45), (1.1, 1.1, .9), "Pink", .08).box((0, 0, 1.0), (1.26, 1.26, .3), "Purple", .07)
    p.box((0, 0, .55), (.26, 1.16, 1.14), "Yellow", .03).box((0, 0, .55), (1.16, .26, 1.14), "Yellow", .03).box((0, 0, 1.02), (1.32, .27, .32), "Yellow", .03).box((0, 0, 1.02), (.27, 1.32, .32), "Yellow", .03)
    return [p.mirror(lambda k: p.box((k * .27, 0, 1.36), (.52, .26, .34), "Yellow", .1, rot=(("Y", -k * 28),))).box((0, 0, 1.3), (.24, .3, .24), "Orange", .07)]


def ui_trophy():
    p = Part("Trophy").box((0, 0, .14), (.86, .7, .28), "WoodDark", .06).cyl((0, 0, .42), .2, .12, .34, "Gold", 8)
    p.cyl((0, 0, .98), .3, .62, .86, "Gold", 10, cut=.05).cyl((0, 0, 1.42), .66, .66, .12, "GoldDark", 10)
    p.mirror(lambda k: p.box((k * .74, 0, 1.18), (.36, .14, .13), "Gold", .04).box((k * .88, 0, .98), (.13, .14, .4), "Gold", .04).box((k * .64, 0, .8), (.48, .14, .13), "Gold", .04, rot=(("Y", -k * 22),)))
    return [p.star((0, -.6, 1.02), .27, .08, "White")]


def ui_house():
    p = Part("House").box((0, 0, .55), (1.4, 1.1, 1.1), "Yellow", .08).box((0, -.55, .42), (.4, .1, .84), "Purple", .03)
    p.skin([[(-.98, y, 1.02), (.98, y, 1.02), (.98, y, 1.16), (0, y, 1.92), (-.98, y, 1.16)] for y in (-.74, .74)], "Purple")
    return [p.box((.52, .1, 1.6), (.26, .26, .7), "Orange", .05).box((0, -.76, 1.34), (.34, .08, .3), "Glass", .04)]


def ui_gear():
    p = Part("Gear").cyl((0, 0, 0), .52, .52, .34, "White", 12, X90, .05)
    for i in range(8):
        a = math.tau * i / 8
        p.box((math.cos(a) * .58, 0, math.sin(a) * .58), (.32, .34, .28), "White", .05, rot=(("Y", -math.degrees(a)),))
    return [p.cyl((0, -.06, 0), .24, .24, .34, "Dark", 10, X90)]


def ui_friends():
    a, b = add_eyes(head_froggy(0), "froggy"), add_eyes(head_rookie(0), "rookie")
    a.origin, b.origin = Vector((.46, -.3, .16)), Vector((-.4, .2, 0))
    b.name = "Head2"
    return [a, b]


def coin_at(p, x, y, z, flat=True, r=.36):
    rot = () if flat else (("X", 78), ("Y", 8))
    return p.cyl((x, y, z), r, r, .15, "GoldDark", 12, rot).cyl((x, y, z), r * .92, r * .92, .19, "Gold", 12, rot, .03)


def ui_coins():
    p = Part("Coins")
    for i in range(4):
        coin_at(p, .34, .1, .1 + i * .19)
    for i in range(2):
        coin_at(p, -.42, .16, .1 + i * .19)
    return [coin_at(p, -.1, -.4, .36, False, .42)]


def ui_bag():
    p = Part("Bag").box((0, 0, .55), (1.25, .95, 1.1), "WoodDark", .26, (.72, .72)).box((0, 0, 1.12), (.62, .5, .14), "Red", .04).box((0, 0, 1.3), (.72, .6, .3), "WoodDark", .06, (1.25, 1.25))
    p.cyl((0, -.42, .58), .3, .3, .12, "Gold", 10, (("X", 98),), .02)
    return [coin_at(coin_at(p, .78, -.3, .1, True, .3), -.76, -.34, .1, True, .3)]


def ui_chest():
    p = Part("Chest").box((0, 0, .42), (1.7, 1.1, .84), "Wood", .06).box((0, .5, 1.12), (1.76, .3, .9), "Wood", .1, rot=(("X", -14),))
    p.mirror(lambda k: p.box((k * .72, 0, .42), (.18, 1.16, .9), "Gold", .03)).box((0, -.57, .6), (.34, .1, .38), "Gold", .04)
    for x, y, z in ((-.45, -.1, .9), (.05, -.2, .95), (.5, -.05, .9), (-.2, .15, 1.04), (.3, .18, 1.06)):
        coin_at(p, x, y, z, True, .34)
    return [coin_at(p, 0, -.12, 1.2, False, .34)]


def ui_noads():
    p = Part("NoAds").box((0, 0, .72), (1.5, .3, 1.1), "Dark", .07).box((0, -.14, .74), (1.26, .06, .84), "Glass", .03).box((0, 0, .1), (.8, .5, .12), "Dark", .04)
    for i in range(12):
        a = math.tau * i / 12
        p.box((math.cos(a) * .74, -.3, .74 + math.sin(a) * .74), (.2, .14, .42), "Red", .03, rot=(("Y", -math.degrees(a)),))
    return [p.box((0, -.3, .74), (.2, .13, 1.42), "Red", .03, rot=(("Y", 45),))]


CARS = dict(car_formula=car_formula, car_hotrod=car_hotrod, car_muscle=car_muscle, car_exotic=car_exotic, car_icecream=car_icecream, car_monster=car_monster, car_stealth=car_stealth, car_ducky=car_ducky)
WHEELS = dict(wheel_slick=wheel_slick, wheel_offroad=wheel_offroad, wheel_bouncy=wheel_bouncy, wheel_flame=wheel_flame, wheel_neon=wheel_neon, wheel_donut=wheel_donut)
EXTRAS = dict(extra_crown=extra_crown, extra_headphones=extra_headphones, extra_cape=extra_cape, toolbox=toolbox)
DRIVERS = {"driver_" + who: (lambda who=who: seated(who)) for who in PEOPLE}
STAND = {"stand_" + who: (lambda who=who: standing(who)) for who in PEOPLE}
STAND["podium"] = podium
GOODIES = dict(coin=coin, item_box=item_box, turbo=turbo, rocket=rocket, shield=shield, glove=glove, spill=spill, puddle=puddle, horn=horn, spring=spring, magnet=magnet, paint=paint, drone=drone, hook=hook)
ROAD = dict(cones=cones, barricade=barricade, barrel=barrel, boom=boom, boxes=boxes, oil=oil, pipe=pipe, sign=sign, closed=closed, dumpster=dumpster, bollards=bollards, ramp=ramp)
TRAFFIC = {"car_" + kind: (lambda kind=kind: town_car(kind)) for kind in ("sedan", "taxi", "pickup", "van")}
TRAFFIC["bus"] = bus
CITY = dict(bld_shop=bld_shop, bld_brownstone=bld_brownstone, bld_office=bld_office, bld_garage=bld_garage, tree=tree, street_lamp=street_lamp, traffic_light=traffic_light, hydrant=hydrant, bench=bench, bin=bin, tyres=tyres, bus_stop=bus_stop)
PICTURES = dict(ui_gift=ui_gift, ui_trophy=ui_trophy, ui_house=ui_house, ui_gear=ui_gear, ui_friends=ui_friends, ui_coins=ui_coins, ui_bag=ui_bag, ui_chest=ui_chest, ui_noads=ui_noads)
ASSETS = {**CARS, **WHEELS, **EXTRAS, **DRIVERS, **STAND, **GOODIES, **ROAD, **TRAFFIC, **CITY, **PICTURES}


def build_all(scene):
    """Adds every model to `scene`, each in its own collection, laid out in rows."""
    made = {}
    for name, fn in ASSETS.items():
        c = bpy.data.collections.new(name)
        scene.collection.children.link(c)
        obs = []
        for p in fn():
            if isinstance(p, tuple):  # An empty that marks a spot, like the driver's seat.
                o = bpy.data.objects.new(p[0], None)
                o.location = p[1]
                c.objects.link(o)
                obs.append(o)
            else:
                obs.append(p.build(c))
        for o in obs:  # Names must be unique in Blender: "driver_chef Head".
            o["part"] = o.name.split(".")[0]
            o.name = name + " " + o["part"]
        made[name] = (c, obs)
    return made


def export(scene, made, folder):
    os.makedirs(folder, exist_ok=True)
    for name, (c, obs) in made.items():
        for o in bpy.context.view_layer.objects:
            o.select_set(False)
        for o in obs:
            o.select_set(True)
            o.name = o["part"]  # The game looks parts up by their short name.
        bpy.ops.export_scene.gltf(filepath=os.path.join(folder, name + ".glb"), use_selection=True, export_format="GLB",
                                  export_yup=True, export_apply=True, export_animations=False, export_texcoords=False)
        for o in obs:
            o.name = name + " " + o["part"]
        print(name, sum(len(p.vertices) - 2 for o in obs if o.data for p in o.data.polygons), "triangles")


def spread(made):
    """Lay the models out so the .blend is nice to look at."""
    y = 0
    for group, gap in ((CARS, 4), (WHEELS, 3), (EXTRAS, 3), (DRIVERS, 3), (STAND, 3), (GOODIES, 3), (ROAD, 5), (TRAFFIC, 5), (CITY, 14), (PICTURES, 3)):
        y -= {4: 0, 3: 6, 5: 14, 14: 26}[gap]
        for i, name in enumerate(group):
            for o in made[name][1]:
                o.location += Vector((i * gap, y, 0))


if __name__ == "__main__":
    scene = bpy.data.scenes.new("Honk Hop Assets")
    if bpy.context.window:
        bpy.context.window.scene = scene
    made = build_all(scene)
    bpy.context.view_layer.update()
    export(scene, made, MODELS)
