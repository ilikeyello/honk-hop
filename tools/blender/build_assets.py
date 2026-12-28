"""Builds every Honk Hop model. Works two ways:
  * In Blender: Scripting tab > Open this file > Run.
  * Command line: blender --background --python build_assets.py

Each model is its own collection. Materials are named after the colours in
art/palette.gd, so the game can repaint karts per driver. Front of a kart = +Y.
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
        b.inputs["Roughness"].default_value = .7
        m.diffuse_color = lin(COLORS[name])
    return m


class Part:
    """One mesh object, made from chunky flat-shaded shapes."""

    def __init__(self, name, origin=(0, 0, 0)):
        self.name, self.origin, self.bm, self.mats = name, Vector(origin), bmesh.new(), []
        self.soft = 46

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

    def box(self, at, size, color, bevel=.05, taper=(1, 1), rot=()):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            k = taper if v.co.z > 0 else (1, 1)
            v.co = Vector((v.co.x * size[0] * k[0], v.co.y * size[1] * k[1], v.co.z * size[2]))
        if bevel:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(bevel, min(size) * .4), segments=1, affect="EDGES")
        return self._add(bm, color, self._mx(at, rot))

    def cyl(self, at, r1, r2, h, color, sides=10, rot=(), bevel=0):
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=sides, radius1=r1, radius2=r2, depth=h)
        if bevel:
            rims = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-5]
            bmesh.ops.bevel(bm, geom=rims, offset=bevel, segments=1, affect="EDGES")
        return self._add(bm, color, self._mx(at, rot))

    def ball(self, at, r, color, u=10, v=7, rot=()):
        r = (r, r, r) if isinstance(r, (int, float)) else r
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=1)
        bm.transform(Matrix.Diagonal((*r, 1)))
        return self._add(bm, color, self._mx(at, rot))

    def lathe(self, at, profile, sides=14, rot=()):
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

    def build(self, collection):
        me = bpy.data.meshes.new(self.name)
        for f in self.bm.faces:
            f.smooth = True
        self.bm.to_mesh(me); self.bm.free()
        me.set_sharp_from_angle(angle=math.radians(self.soft))  # Soft bevels, crisp big shapes.
        for c in self.mats:
            me.materials.append(material(c))
        ob = bpy.data.objects.new(self.name, me)
        ob.location = self.origin
        collection.objects.link(ob)
        return ob


X90, Y90 = (("X", 90),), (("Y", 90),)

# Style: chunky low poly. Big simple shapes, soft bevelled edges, flat colours.
# Obstacle colours are a code for the player:
#   ORANGE + white = jump it      BLUE = duck under
#   YELLOW + black = jump or duck RED + white = go around

# ------------------------------------------------------------------ Cars ---
# A car has: Body, 4 wheels, and an empty called Seat where any driver sits.

def wheel(name, at, r, w):
    p = Part(name, at)
    s = w / 2
    half = [(0, s * .72, "Rim"), (r * .5, s * .72, "Rim"), (r * .58, s * .96, "Tyre"), (r * .86, s, "Tyre"), (r, s * .74, "Tyre")]
    colors = [c for _, _, c in half]
    p.lathe((0, 0, 0), half + [(a, -h, colors[max(0, len(half) - 2 - i)]) for i, (a, h, _) in enumerate(reversed(half))], 14, Y90)
    for side in (-1, 1):  # One dark slot, so you can see it spin.
        p.box((side * s * .73, 0, 0), (.03, r * .8, r * .16), "Metal", 0)
    p.soft = 40
    return p


def seat(at):
    return ("Seat", at)


def car_formula():
    b = Part("Body")
    b.loft([(1.62, .13, .2, .33), (1.3, .2, .2, .45), (.7, .31, .2, .66), (.35, .37, .2, .74), (-.45, .4, .2, .74), (-1.15, .27, .24, .62)], "Paint", .32)
    for s in (-1, 1):
        b.loft([(.3, .2, .24, .6), (.05, .24, .2, .66), (-.6, .22, .2, .6), (-1.05, .1, .26, .46)], "Paint", .3, x=s * .52)
        b.box((s * .55, .3, .43), (.28, .06, .24), "Dark", 0)                                          # Side intakes.
        b.box((s * .86, 1.42, .3), (.07, .46, .3), "Paint", .03, (1, .55))                             # Front wing ends.
        b.box((s * .28, 1.4, .24), (.05, .2, .14), "Dark", 0)
        b.box((s * .74, -1.3, .98), (.07, .46, .46), "Paint", .03)                                     # Rear wing ends.
        b.box((s * .16, -1.2, .78), (.07, .2, .5), "Dark", 0)
        for y in (.86, 1.04):                                                                          # Suspension.
            b.box((s * .48, y, .42), (.6, .05, .05), "Dark", 0, rot=(("Z", s * (y - .95) * 70),))
        b.box((s * .55, -.92, .45), (.5, .07, .07), "Dark", 0)
        b.box((s * .47, .5, .8), (.2, .07, .1), "Paint", .02).box((s * .4, .5, .74), (.12, .04, .04), "Dark", 0)
    b.box((0, 1.5, .17), (1.72, .36, .06), "Paint", .02)                                               # Front wing.
    b.box((0, 1.4, .29), (1.6, .15, .04), "Trim", 0, rot=(("X", 14),))
    b.box((0, -1.3, 1.12), (1.48, .36, .07), "Paint", .02, rot=(("X", 8),))                            # Rear wing.
    b.box((0, -1.36, .9), (1.44, .22, .05), "Trim", 0)
    b.loft([(1.28, .07, .44, .475), (.7, .1, .64, .685), (.42, .11, .7, .745)], "Trim")                # Nose stripe.
    b.loft([(-.62, .2, .7, 1.12), (-.95, .12, .64, .96), (-1.2, .05, .6, .72)], "Paint", .3)           # Air box.
    b.box((0, -.6, .97), (.2, .05, .17), "Dark", 0, (.55, 1))
    b.cyl((0, -.12, .735), .36, .34, .07, "Dark", 10)                                                  # Cockpit.
    b.loft([(.5, .15, .7, .76), (.34, .3, .7, .92), (.25, .31, .72, .94)], "Glass", .25)               # Windscreen.
    return [b, wheel("WheelFL", (-.8, .95, .36), .36, .4), wheel("WheelFR", (.8, .95, .36), .36, .4),
            wheel("WheelRL", (-.8, -.9, .42), .42, .5), wheel("WheelRR", (.8, -.9, .42), .42, .5), seat((0, -.14, .72))]


def car_hotrod():
    b = Part("Body")
    b.loft([(1.42, .34, .26, .7), (1.3, .4, .22, .8), (.45, .46, .22, .84), (.2, .56, .22, .86), (-1.1, .58, .24, .86), (-1.3, .5, .3, .74)], "Paint", .22)
    b.box((0, 1.42, .52), (.52, .08, .36), "Dark", .03).box((0, 1.46, .52), (.05, .06, .36), "Rim", 0)
    b.box((0, .85, .92), (.42, .5, .2), "Metal", .04).box((0, .85, 1.08), (.3, .4, .16), "Dark", .04, (1.25, 1.1))   # Engine.
    b.box((0, 1.42, .2), (1.3, .14, .12), "Rim", .04)
    for s in (-1, 1):
        b.cyl((s * .42, 1.4, .62), .13, .13, .12, "Lamp", 10, X90)
        b.box((s * .18, .3, .875), (.1, 2.2, .03), "Trim", 0) if False else b.box((s * .16, -.95, .875), (.12, .66, .03), "Trim", 0)
        for k in range(3):
            b.cyl((s * .52, 1.0 - k * .22, .62), .055, .055, .3, "Rim", 6, Y90)
        b.cyl((s * .62, -.2, .3), .08, .08, 1.3, "Rim", 8, X90)
        b.box((s * .46, -1.31, .62), (.2, .05, .12), "TailLamp", 0)
        b.box((s * .6, -.88, .82), (.4, 1.0, .12), "Paint", .05, (.9, .7))                             # Rear arches.
    b.cyl((0, -.12, .85), .4, .38, .07, "Dark", 10)
    b.box((0, -.62, .98), (.8, .16, .34), "Trim", .06, (.8, .7))
    b.box((0, .36, .98), (.8, .04, .24), "Glass", 0, (.9, 1), rot=(("X", 18),))
    return [b, wheel("WheelFL", (-.72, 1.0, .33), .33, .34), wheel("WheelFR", (.72, 1.0, .33), .33, .34),
            wheel("WheelRL", (-.78, -.88, .47), .47, .56), wheel("WheelRR", (.78, -.88, .47), .47, .56), seat((0, -.14, .82))]

def wheels(fx, fy, fr, fw, rx, ry, rr, rw):
    """Default wheels. They also mark where any other wheels go, and how big."""
    return [wheel("WheelFL", (-fx, fy, fr), fr, fw), wheel("WheelFR", (fx, fy, fr), fr, fw),
            wheel("WheelRL", (-rx, ry, rr), rr, rw), wheel("WheelRR", (rx, ry, rr), rr, rw)]


def cockpit(b, z, y=-.12, r=.38):
    return b.cyl((0, y, z), r, r * .94, .07, "Dark", 10)


def car_muscle():
    """Long hood, fat hips, big scoop."""
    b = Part("Body")
    b.loft([(1.52, .56, .26, .62), (1.42, .64, .2, .72), (.5, .66, .2, .78), (.3, .66, .2, .8), (-.7, .72, .2, .84), (-1.2, .7, .22, .84), (-1.42, .62, .32, .78)], "Paint", .2)
    b.box((0, 1.5, .5), (1.0, .08, .2), "Dark", .02)
    for s in (-1, 1):
        b.box((s * .44, 1.54, .5), (.2, .06, .16), "Lamp", 0).box((s * .46, -1.44, .6), (.3, .05, .12), "TailLamp", 0)
        b.loft([(-.35, .1, .3, .8), (-.6, .17, .3, .94), (-1.1, .17, .3, .94), (-1.35, .1, .36, .8)], "Paint", .3, x=s * .7)
        b.box((s * .2, .85, .785), (.16, 1.3, .03), "Trim", 0).box((s * .2, -1.05, .85), (.16, .6, .03), "Trim", 0)
        b.cyl((s * .72, .1, .26), .07, .07, 1.0, "Rim", 8, X90)
    b.box((0, .85, .88), (.4, .56, .2), "Dark", .04, (.8, .7)).box((0, 1.12, .9), (.32, .06, .12), "Metal", 0)
    b.box((0, -1.34, .96), (1.36, .26, .07), "Trim", .02, rot=(("X", -10),))
    b.box((0, -.6, 1.0), (.86, .2, .36), "Paint", .06, (.8, .6)).box((0, .34, .94), (.96, .05, .26), "Glass", 0, (.88, 1), rot=(("X", 24),))
    return [cockpit(b, .82)] + wheels(.8, 1.0, .37, .38, .86, -.86, .45, .52) + [seat((0, -.14, .8))]


def car_exotic():
    """Low wedge with a giant wing."""
    b = Part("Body")
    b.loft([(1.66, .5, .17, .24), (1.3, .68, .16, .42), (.55, .74, .16, .6), (-.2, .76, .16, .72), (-1.0, .74, .18, .74), (-1.36, .66, .26, .62)], "Paint", .22)
    for s in (-1, 1):
        b.loft([(.2, .06, .24, .56), (-.3, .14, .22, .74), (-1.0, .16, .24, .78), (-1.3, .08, .3, .62)], "Paint", .3, x=s * .74)
        b.box((s * .8, .12, .44), (.12, .1, .26), "Dark", 0, rot=(("Z", s * 20),))
        b.box((s * .46, 1.34, .42), (.34, .08, .05), "Lamp", 0, rot=(("Z", -s * 16), ("X", -20)))
        b.box((s * .5, -1.38, .5), (.36, .05, .06), "TailLamp", 0)
        b.box((s * .5, -1.16, .92), (.06, .2, .44), "Dark", 0)
        b.box((s * .88, -1.24, 1.18), (.06, .5, .26), "Trim", .02)
        b.box((s * .3, .95, .53), (.2, .5, .03), "Dark", 0, rot=(("X", -11),))
        b.cyl((s * .14, -1.4, .4), .08, .08, .14, "Metal", 8, X90)
    b.box((0, -1.24, 1.16), (1.74, .4, .06), "Paint", .02, rot=(("X", 8),))
    b.box((0, 1.5, .16), (1.4, .4, .04), "Dark", 0)
    b.loft([(.5, .3, .56, .62), (.3, .36, .6, .88), (.22, .36, .62, .9)], "Glass", .25)
    b.loft([(-.52, .3, .7, 1.02), (-.9, .22, .7, .9), (-1.2, .12, .66, .74)], "Paint", .3)
    b.box((0, -.86, .93), (.24, .3, .03), "Trim", 0, rot=(("X", 14),))
    return [cockpit(b, .7, -.12, .35)] + wheels(.78, 1.0, .35, .36, .82, -.9, .4, .5) + [seat((0, -.14, .68))]


def car_icecream():
    """An ice cream truck. The wipers never miss a spot."""
    b = Part("Body")
    b.box((0, .75, .5), (1.2, 1.3, .56), "Paint", .12, (.94, .9)).box((0, -.2, .46), (1.24, 1.0, .5), "Paint", .06)
    b.box((0, -.98, .9), (1.36, .86, 1.3), "White", .1).box((0, -.98, .5), (1.4, .9, .4), "Paint", .06)
    for i in range(7):
        x = -.6 + i * .2
        b.box((x, -.45, 1.42), (.2, .3, .05), "Trim" if i % 2 else "Pink", 0, rot=(("X", 24),))
    for s in (-1, 1):
        b.cyl((s * .4, 1.4, .54), .13, .13, .1, "Lamp", 10, X90).box((s * .46, -1.42, .5), (.18, .05, .14), "TailLamp", 0)
        b.box((s * .71, -.98, 1.12), (.04, .56, .4), "Glass", 0)
        b.box((s * .16, .5, .97), (.03, .03, .26), "Dark", 0, rot=(("Y", s * 34),))
    b.box((0, 1.42, .3), (1.24, .1, .14), "Rim", .04).box((0, .42, .92), (.96, .05, .3), "Glass", 0, (.9, 1), rot=(("X", 14),))
    b.cyl((0, -.98, 1.78), .06, .24, .5, "Dough", 9).ball((0, -.98, 2.14), (.28, .28, .24), "Pink", 9, 6).ball((0, -.98, 2.36), (.2, .2, .18), "White", 8, 5).ball((0, -.98, 2.56), .07, "Red", 7, 5)
    return [cockpit(b, .74)] + wheels(.68, .9, .34, .32, .72, -.88, .36, .36) + [seat((0, -.14, .72))]


def car_monster():
    """Tiny truck, huge wheels."""
    b = Part("Body")
    b.box((0, 0, .66), (.5, 2.3, .16), "Dark", .02)
    b.box((0, .82, 1.0), (1.16, 1.1, .46), "Paint", .1, (.94, .92)).box((0, -.1, .94), (1.2, .9, .4), "Paint", .06)
    b.box((0, -.98, .98), (1.2, .9, .46), "Paint", .08).box((0, -1.0, 1.2), (.96, .66, .04), "Dark", 0)
    for s in (-1, 1):
        for y in (.95, -.9):
            b.cyl((s * .42, y, .6), .06, .06, .56, "Yellow", 7, (("Y", s * 38),))
        b.cyl((s * .38, 1.38, 1.02), .13, .13, .1, "Lamp", 10, X90).box((s * .44, -1.44, 1.0), (.2, .05, .14), "TailLamp", 0)
        b.box((s * .46, -.62, 1.5), (.08, .08, .8), "Metal", .02).box((s * .24, -.6, 2.0), (.2, .12, .16), "Lamp", .03)
        b.box((s * .59, .82, 1.02), (.03, .7, .14), "Trim", 0)
    b.box((0, -.62, 1.9), (1.0, .08, .08), "Metal", .02).box((0, 1.4, .78), (1.16, .14, .16), "Rim", .04)
    b.box((0, .4, 1.3), (.94, .05, .26), "Glass", 0, (.9, 1), rot=(("X", 14),))
    return [cockpit(b, 1.15)] + wheels(.86, .95, .56, .5, .86, -.9, .56, .5) + [seat((0, -.14, 1.13))]


def car_stealth():
    """All flat angles. Drones can't see it."""
    b = Part("Body")
    b.soft = 8
    b.loft([(1.75, .06, .26, .32), (.9, .5, .2, .54), (.1, .74, .18, .7), (-.9, .9, .2, .72), (-1.3, .7, .3, .5)], "Night", .48)
    for s in (-1, 1):
        b.box((s * .3, .95, .52), (.06, 1.1, .03), "Paint", 0, rot=(("Z", s * 20), ("X", -12)))
        b.box((s * .6, -1.0, 1.0), (.06, .5, .62), "Night", 0, (1, .5), rot=(("Y", s * 22),))
        b.box((s * .72, -1.0, 1.3), (.07, .26, .06), "Paint", 0, rot=(("Y", s * 22),))
        b.box((s * .4, -1.31, .42), (.4, .06, .1), "Glow", 0)
        b.box((s * .74, -.1, .5), (.03, .9, .05), "Glow", 0, rot=(("Z", s * 8),))
    b.loft([(.52, .1, .6, .64), (.3, .32, .66, .9), (.22, .32, .68, .9)], "Glass", .4)
    b.loft([(-.5, .3, .68, .98), (-1.1, .1, .68, .74)], "Night", .45)
    return [cockpit(b, .72, -.12, .35)] + wheels(.76, .92, .35, .36, .84, -.86, .4, .46) + [seat((0, -.14, .7))]


def car_ducky():
    """A giant rubber duck. Obviously the best one."""
    b = Part("Body")
    b.ball((0, -.1, .56), (.82, 1.36, .42), "Paint", 14, 9).box((0, 0, .3), (1.0, 2.0, .2), "Trim", .08)
    b.ball((0, 1.12, 1.06), (.46, .44, .42), "Paint", 12, 8).box((0, 1.6, .98), (.4, .34, .1), "Orange", .05, (.9, .8)).box((0, 1.57, .9), (.32, .26, .06), "Red", .02)
    for s in (-1, 1):
        b.ball((s * .24, 1.44, 1.2), (.1, .07, .12), "White", 8, 5).box((s * .25, 1.5, 1.2), (.07, .05, .1), "Eye", 0)
        b.ball((s * .74, -.25, .7), (.16, .56, .26), "Paint", 9, 6, (("X", 12),))
    b.box((0, -1.42, .86), (.44, .5, .16), "Paint", .06, (.6, .6), rot=(("X", -38),))
    b.box((0, 1.08, 1.5), (.08, .2, .16), "Paint", .03, rot=(("X", 20),))
    return [cockpit(b, .92, -.12, .4)] + wheels(.78, .86, .35, .34, .8, -.84, .38, .4) + [seat((0, -.14, .9))]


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
        p.box((math.cos(a) * .52, -.02, .38 + math.sin(a) * .56), (.07, .14, .3), "Dark", .02, rot=(("Y", -i * 30),))
    for s in (-1, 1):
        p.cyl((s * .53, -.02, .36), .19, .17, .14, "Pink", 10, Y90).cyl((s * .61, -.02, .36), .1, .1, .05, "Glow", 8, Y90)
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
# A driver has: Torso and Head. The origin is the seat, so any driver fits any car.

def driver_body(suit="Suit", trim="SuitTrim", hands="Skin"):
    t = Part("Torso")
    t.box((0, 0, .16), (.52, .4, .5), suit, .08, (.78, .8))
    t.box((0, .17, .2), (.12, .06, .34), trim, 0)
    for s in (-1, 1):
        t.box((s * .3, .16, .16), (.17, .5, .17), suit, .05, rot=(("Z", s * 20), ("X", -4)))
        t.box((s * .2, .41, .15), (.15, .14, .16), hands, .04)
    return t


def head(skin="Skin", ears=True, nose=True, eyes=True):
    """Big blocky head: wide jaw, tiny eyes. Height .72, chin at 0."""
    h = Part("Head", (0, 0, .42))
    h.box((0, 0, .36), (.78, .64, .72), skin, .13, (.86, .88))
    if ears:
        for s in (-1, 1):
            h.box((s * .4, -.02, .33), (.12, .16, .2), skin, .04)
    if nose:
        h.box((0, .345, .27), (.13, .1, .16), "Nose", 0, (.25, .5))
    if eyes:
        for s in (-1, 1):
            h.box((s * .15, .305, .42), (.07, .05, .14), "Eye", 0)
    return h


def driver_rookie():
    h = head("Skin", ears=False)
    h.box((0, -.06, .5), (.92, .74, .66), "Suit", .16, (.8, .8))                  # Open helmet.
    for s in (-1, 1):
        h.box((s * .42, .04, .3), (.12, .5, .5), "Suit", .05)
    h.box((0, -.06, .835), (.16, .26, .04), "SuitTrim", 0)
    h.box((0, .3, .66), (.72, .1, .17), "Dark", .04).box((0, .345, .66), (.6, .05, .1), "Mint", 0)
    return [driver_body(), h]


def driver_chef():
    h = head("SkinTan")
    h.cyl((0, -.02, .78), .37, .37, .2, "White", 10).cyl((0, -.02, 1.0), .38, .5, .26, "White", 10).cyl((0, -.02, 1.2), .5, .34, .16, "White", 10)
    for s in (-1, 1):
        h.box((s * .11, .35, .16), (.22, .08, .09), "Hair", .02, rot=(("Y", s * 16),))
        h.box((s * .15, .315, .53), (.13, .05, .035), "Hair", 0)
    t = driver_body("White", "White", "SkinTan")
    t.box((0, .1, .4), (.4, .22, .12), "Red", .04)
    return [t, h]


def driver_viking():
    h = head("Skin")
    h.cyl((0, -.02, .72), .45, .36, .24, "Metal", 10).cyl((0, -.02, .9), .36, .1, .16, "Metal", 10)
    h.cyl((0, -.02, .62), .47, .47, .1, "Gold", 10)
    h.box((0, .16, .06), (.74, .5, .34), "Beard", .1, (1, .8)).box((0, .34, .2), (.44, .1, .1), "Beard", .03)
    for s in (-1, 1):
        h.cyl((s * .5, -.02, .76), .12, .09, .22, "White", 7, (("Y", s * 70),)).cyl((s * .64, -.02, .93), .09, .0, .32, "White", 7, (("Y", s * 14),))
    return [driver_body("WoodDark", "Gold"), h]


def driver_froggy():
    h = head("SkinDeep", ears=False)
    h.box((0, -.08, .42), (.96, .74, .9), "Frog", .2, (.84, .84))
    h.box((0, .24, .36), (.68, .16, .6), "FrogLight", .06, (.9, 1)).box((0, .29, .36), (.58, .1, .5), "SkinDeep", .04, (.9, 1))
    h.box((0, .36, .27), (.12, .1, .14), "SkinTan", 0, (.25, .5))
    for s in (-1, 1):
        h.box((s * .14, .33, .43), (.07, .05, .13), "Eye", 0)
        h.ball((s * .26, .02, .92), .17, "Frog", 9, 6).ball((s * .26, .11, .94), .12, "White", 8, 5).box((s * .26, .21, .94), (.07, .05, .11), "Eye", 0)
    return [driver_body("Frog", "FrogLight", "SkinDeep"), h]


def driver_robo():
    h = head("Mint", ears=False, nose=False, eyes=False)
    h.box((0, .3, .4), (.62, .08, .38), "Dark", .04)
    for s in (-1, 1):
        h.box((s * .14, .35, .43), (.1, .03, .16), "Glow", 0)
        h.cyl((s * .43, 0, .4), .13, .13, .12, "Metal", 8, Y90)
    h.box((0, .35, .28), (.2, .03, .04), "Glow", 0)
    h.cyl((0, 0, .84), .03, .03, .3, "Metal", 6).ball((0, 0, 1.03), .09, "Red", 8, 5)
    return [driver_body("Metal", "Glow", "Mint"), h]


def driver_astro():
    h = head("SkinTan", ears=False)
    h.box((0, -.09, .42), (1.0, .74, .92), "White", .22, (.86, .86))
    h.box((0, .23, .4), (.74, .14, .56), "Orange", .07, (.92, 1)).box((0, .28, .4), (.62, .08, .46), "SkinTan", .04, (.92, 1))
    h.box((0, .345, .31), (.12, .1, .14), "Nose", 0, (.25, .5))
    for s in (-1, 1):
        h.box((s * .14, .315, .45), (.07, .05, .13), "Eye", 0)
        h.cyl((s * .49, -.08, .42), .16, .14, .1, "Orange", 8, Y90)
    t = driver_body("White", "Orange", "White")
    t.box((0, -.24, .2), (.44, .2, .5), "Metal", .06)
    return [t, h]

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
    return [Part("Turbo").cyl((0, 0, 0), .34, .34, .8, "Red", 12, bevel=.05).cyl((0, 0, .05), .355, .355, .22, "White", 12)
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

def cone_shape(p, x, y, k=1.0):
    p.box((x, y, .05 * k), (.72 * k, .72 * k, .1 * k), "Dark", .03)
    p.lathe((x, y, .1 * k), [(0, 0, "Orange"), (.27 * k, 0, "Orange"), (.215 * k, .24 * k, "White"), (.165 * k, .44 * k, "Orange"), (.12 * k, .62 * k, "White"), (.08 * k, .78 * k, "Orange"), (.045 * k, .9 * k, "Orange"), (0, .9 * k, "Orange")], 10)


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
    p = Part("Dumpster").box((0, 0, .85), (2.3, 1.3, 1.3), "Red", .06, (1.04, 1.1))
    p.box((0, .06, 1.62), (2.42, 1.4, .16), "Dark", .05, rot=(("X", 6),)).box((0, 0, 1.38), (2.42, 1.48, .12), "White", .03)
    for s in (-1, 1):
        p.box((s * .6, -.68, .82), (.12, .1, .9), "Red", .02).box((s * 1.24, 0, .95), (.16, .6, .2), "Dark", .03)
        for y in (-.45, .45):
            p.cyl((s * .85, y, .13), .13, .13, .14, "Tyre", 8, Y90)
    return [p.cyl((0, -.7, .85), .3, .3, .06, "White", 8, X90).box((0, -.74, .85), (.34, .04, .1), "Red", 0, rot=(("Y", 45),)).box((0, -.745, .85), (.33, .05, .1), "Red", 0, rot=(("Y", -45),))]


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

def road_wheels(p, w, ys, r=.34):
    for y in ys:
        for s in (-1, 1):
            half = [(0, .13, "Rim"), (r * .55, .13, "Rim"), (r * .62, .15, "Tyre"), (r, .13, "Tyre"), (r, -.13, "Tyre"), (0, -.13, "Tyre")]
            p.lathe((s * w, y, r), half, 12, (("Y", 90 * s),))


def town_car(name, kind):
    p = Part("Car")
    p.box((0, 0, .56), (1.92, 4.3, .5), "Paint", .09, (.96, .98))
    p.box((0, 0, .34), (1.98, 4.4, .16), "Dark", .03)
    if kind == "pickup":
        p.box((0, .45, 1.1), (1.7, 1.5, .7), "Paint", .09, (.84, .74))
        cy, cl, ct = .45, 1.5, .74
        for s in (-1, 1):
            p.box((s * .86, -1.22, .94), (.14, 1.8, .3), "Paint", .03)
        p.box((0, -2.08, .94), (1.8, .12, .3), "Paint", .03).box((0, -1.22, .82), (1.6, 1.7, .04), "Dark", 0)
        for i, (x, y) in enumerate(((-.35, -.8), (.35, -1.0), (0, -1.6))):   # Load, so the bed is a fair landing.
            p.box((x, y, 1.12), (.66, .62, .6), "Wood", .02).box((x, y, 1.12), (.12, .64, .62), "WoodDark", 0)
    else:
        L = 3.0 if kind == "van" else 2.5
        cy, cl, ct = (-.45 if kind == "van" else -.15), L, (.86 if kind == "van" else .8)
        p.box((0, cy, 1.1), (1.76, cl, .7), "Paint", .09, (.84, ct))
    # Windows: dark panels that hug the leaning cabin.
    p.box((0, cy + cl * (.5 - (1 - ct) * .25) + .0, 1.1), (1.42, .1, .46), "Glass", 0, (.86, 1), rot=(("X", math.degrees(math.atan(cl * (1 - ct) / 2 / .7))),))
    p.box((0, cy - cl * (.5 - (1 - ct) * .25) - .0, 1.1), (1.42, .1, .46), "Glass", 0, (.86, 1), rot=(("X", -math.degrees(math.atan(cl * (1 - ct) / 2 / .7))),))
    for s in (-1, 1):
        for k in ((-.24, .24) if kind != "pickup" else (0,)):
            p.box((s * .815, cy + k * cl, 1.1), (.08, cl * (.34 if kind != "pickup" else .5), .42), "Glass", 0, (1, .86), rot=(("Y", -s * 11),))
        p.box((s * .68, -2.13, .66), (.34, .08, .16), "TailLamp", .02).box((s * .68, 2.13, .64), (.34, .08, .18), "Lamp", .02)
    p.box((0, -2.16, .5), (.5, .05, .16), "White", 0).box((0, 2.15, .6), (.8, .06, .14), "Dark", 0)
    road_wheels(p, .86, (-1.3, 1.3))
    if kind == "taxi":
        p.box((0, cy, 1.52), (.6, .3, .18), "White", .03).box((0, cy, 1.52), (.4, .32, .08), "Dark", 0)
        for s in (-1, 1):
            for i in range(9):
                p.box((s * .975, -1.7 + i * .42, .66), (.03, .2, .1), "Dark" if i % 2 == 0 else "White", 0)
    if kind == "van":
        for s in (-1, 1):
            p.box((s * .5, cy, 1.48), (.06, 2.2, .06), "Metal", 0)
    return [p]


def car_sedan(): return town_car("sedan", "sedan")
def car_taxi(): return town_car("taxi", "taxi")
def car_pickup(): return town_car("pickup", "pickup")
def car_van(): return town_car("van", "van")


def bus():
    p = Part("Bus")
    p.box((0, 0, 1.62), (2.42, 12.0, 2.44), "Paint", .12, (.97, .995))
    p.box((0, 0, .42), (2.46, 12.06, .2), "Dark", .03)
    p.box((0, 0, 1.08), (2.47, 12.04, .16), "Trim", 0)
    for s in (-1, 1):
        for i in range(6):
            y = -4.9 + i * 1.75
            p.box((s * 1.2, y, 1.95), (.08, 1.42, .86), "Glass", 0, rot=(("Y", -s * 1.5),))
        p.box((s * 1.2, 5.2, 1.5), (.08, .9, 1.8), "Glass", 0)
        p.box((s * .9, -6.02, .82), (.3, .08, .22), "TailLamp", .02).box((s * .9, 6.02, .8), (.34, .08, .22), "Lamp", .02)
    p.box((0, -5.99, 2.0), (1.9, .08, .8), "Glass", 0).box((0, 5.99, 1.85), (2.1, .08, 1.2), "Glass", 0)
    p.box((0, -6.02, 1.3), (1.0, .05, .34), "White", .02).box((0, 6.02, 2.62), (1.3, .05, .22), "Dark", 0)
    # Roof you can drive on: safe-looking strip with arrows.
    p.box((0, 0, 2.86), (2.1, 11.6, .06), "White", 0)
    for i in range(5):
        y = -4.6 + i * 2.3
        for s in (-1, 1):
            p.box((s * .3, y, 2.895), (.24, .9, .03), "Paint", 0, rot=(("Z", s * 45),))
    road_wheels(p, 1.1, (-3.7, 3.8), .46)
    return [p]

# ------------------------------------------------------------------ Ramp ---

def ramp():
    """8 m long, 1.6 m high. The bright chevrons mark where to swipe up."""
    p = Part("Ramp")
    L, H, W = 8.0, 1.6, 1.3
    def at(t, up=0):  # t: 0 at the bottom, 1 at the top
        return -L / 2 + t * L, t * H + up
    def face(points, color, outward):
        a, b, c = (Vector(v) for v in points[:3])
        if (b - a).cross(c - a).dot(Vector(outward)) < 0:
            points = points[::-1]
        bm = bmesh.new()
        bm.faces.new([bm.verts.new(v) for v in points])
        p._add(bm, color, Matrix())
    def slab(t0, t1, x0, x1, up, color):
        (y0, z0), (y1, z1) = at(t0, up), at(t1, up)
        face([(x0, y0, z0), (x1, y0, z0), (x1, y1, z1), (x0, y1, z1)], color, (0, 0, 1))
    slab(0, 1, -W, W, 0, "Metal")
    for s in (-1, 1):
        for i in range(8):   # Yellow and black edges.
            slab(i / 8, (i + 1) / 8, s * W - (.2 if s > 0 else 0), s * W + (.2 if s < 0 else 0), .02, "Yellow" if i % 2 == 0 else "Dark")
        face([(s * W, -L / 2, 0), (s * W, L / 2, 0), (s * W, L / 2, H)], "Orange", (s, 0, 0))
    face([(W, L / 2, 0), (-W, L / 2, 0), (-W, L / 2, H), (W, L / 2, H)], "Dark", (0, 1, 0))
    slab(.5, 1, -W + .2, W - .2, .02, "Blue")
    for i in range(3):       # Glowing chevrons on the swipe zone.
        t = .54 + i * .15
        for s in (-1, 1):
            face([(x, *at(t + dt, .05)) for x, dt in ((0, .09), (s * .85, 0), (s * .85, .055), (0, .145))], "Glow", (0, 0, 1))
    p.soft = 1
    return [p]

# ------------------------------------------------ Standing drivers, podium ---
# For the start page and the podium. Separate arms and legs, so the game can pose
# them, plus a Happy and a Sad face (it shows one of the two).
# [suit, trim, hands, shoes, mouth (y, z), eyebrows (y, z), face colour]
STANDING = {
    "rookie": ("Suit", "SuitTrim", "Skin", "Dark", (.325, .14), (.305, .545), "Eye"),
    "chef": ("White", "Red", "SkinTan", "Dark", (.345, .05), (.33, .56), "Eye"),
    "viking": ("WoodDark", "Gold", "Skin", "Dark", (.415, .1), (.32, .54), "Eye"),
    "froggy": ("Frog", "FrogLight", "SkinDeep", "Green", (.345, .19), (.345, .54), "Eye"),
    "robo": ("Metal", "Glow", "Mint", "Dark", (.365, .285), (.355, .555), "Glow"),
    "astro": ("White", "Orange", "White", "Metal", (.33, .2), (.33, .56), "Eye"),
}


def standing(who):
    suit, trim, hands, shoes, mouth, brows, ink = STANDING[who]
    up = .94                                                    # Where the head sits.
    h = DRIVERS["driver_" + who]()[-1]
    h.origin = Vector((0, 0, up))
    b = Part("Torso", (0, 0, .4))
    b.box((0, 0, .27), (.56, .42, .56), suit, .09, (.8, .82)).box((0, .19, .28), (.12, .06, .46), trim, 0)
    b.box((0, 0, .06), (.58, .44, .1), "Dark" if trim != "Glow" else "Glow", .02)
    if who == "chef":
        b.box((0, .06, .52), (.46, .34, .12), "Red", .04)
    if who == "astro":
        b.box((0, -.26, .28), (.44, .2, .5), "Metal", .06)
    parts = [b, h]
    for s, side in ((-1, "L"), (1, "R")):
        parts.append(Part("Leg" + side, (s * .15, 0, .42)).box((0, 0, -.17), (.22, .25, .4), suit, .05).box((0, .05, -.355), (.24, .38, .13), shoes, .04))
        parts.append(Part("Arm" + side, (s * .27, 0, .86)).box((0, 0, -.16), (.18, .21, .42), suit, .05).box((0, 0, -.42), (.18, .2, .18), hands, .05))
    y, z = mouth
    grin = [(-.13, .035), (.13, .035), (.11, -.025), (.06, -.075), (0, -.09), (-.06, -.075), (-.11, -.025)]
    happy = poly(Part("Happy", (0, 0, up)), (0, y, z), grin, .05, ink)
    if ink == "Eye":
        poly(happy, (0, y + .012, z), [(-.06, -.045), (.06, -.045), (.045, -.068), (0, -.08), (-.045, -.068)], .05, "Red")
    sad = Part("Sad", (0, 0, up))
    for i in range(5):
        a = math.radians(30 + i * 30)
        sad.box((math.cos(a) * .115, y, z - .09 + math.sin(a) * .085), (.075, .05, .035), ink, 0, rot=(("Y", 90 - math.degrees(a)),))
    for s in (-1, 1):
        sad.box((s * .17, brows[0], brows[1]), (.19, .05, .045), ink, 0, rot=(("Y", s * 24),))
    return parts + [happy, sad]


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

def windows(p, w, rows, z0, dz, n, y=-.02, size=(.95, 1.15), lit=()):
    for r in range(rows):
        for i in range(n):
            x = (i - (n - 1) / 2) * (w - 1.2) / n
            z = z0 + r * dz
            p.box((x, y, z), (size[0] + .2, .12, size[1] + .2), "WallTrim", 0)
            p.box((x, y - .04, z), (size[0], .1, size[1]), "WindowLit" if (r * 7 + i * 3) % 5 in lit else "Window", 0)


def shopfront(p, w, awning=True, h=3.1):
    p.box((0, -.06, h / 2), (w - .5, .16, h - .3), "WallTrim", 0)
    for s in (-1, 1):
        p.box((s * w * .26, -.12, 1.45), (w * .32, .12, 1.9), "WindowLit", 0)
    p.box((0, -.12, 1.25), (1.1, .12, 2.4), "Roof", 0).box((0, -.17, 1.7), (.7, .06, 1.0), "Window", 0)
    if awning:
        n = 8
        for i in range(n):
            x = -w * .45 + (i + .5) * w * .9 / n
            p.box((x, -.7, h + .02), (w * .9 / n, 1.35, .12), "Awning" if i % 2 == 0 else "White", 0, rot=(("X", 18),))
            p.box((x, -1.34, h - .32), (w * .9 / n, .06, .3), "Awning" if i % 2 == 0 else "White", 0)


# Buildings: the front faces -Y, ground at 0, and they reach 5 m underground for hills.

def bld_shop():
    p = Part("Building").box((0, 4, 1.5), (10, 8, 13), "Wall", 0)
    shopfront(p, 10)
    windows(p, 10, 1, 5.4, 3, 4, lit=(1,))
    return [p.box((0, 3.95, 8.1), (10.5, 8.5, .5), "WallTrim", .08).box((3, 5, 8.8), (1.6, 1.6, 1.2), "Metal", .06)]


def bld_brownstone():
    p = Part("Building").box((0, 4, 4.5), (9, 8, 19), "Wall", 0)
    windows(p, 9, 4, 4.9, 2.7, 3, lit=(2,))
    p.box((0, -.05, 1.6), (8.6, .16, 3.2), "WallTrim", 0).box((-2.4, -.12, 1.3), (1.3, .14, 2.5), "Awning", 0)
    for x in (.6, 2.8):
        p.box((x, -.12, 1.7), (1.5, .14, 1.5), "Window", 0)
    p.box((-2.4, -.6, .12), (1.9, 1.2, .25), "Concrete", .03)
    return [p.box((0, 3.9, 14.1), (9.6, 8.6, .55), "WallTrim", .08).box((0, 3.9, 13.4), (9.2, 8.3, .3), "WallTrim", 0)
            .cyl((2.4, 5, 15.6), .9, .9, 1.6, "Wood", 10).cyl((2.4, 5, 16.8), 1.05, 0, .8, "Roof", 10)]


def bld_office():
    p = Part("Building").box((0, 4.5, 8), (11, 9, 26), "Wall", 0)
    for r in range(6):
        z = 5 + r * 2.7
        p.box((0, -.04, z), (10, .14, 1.5), "Window", 0)
        for x in (-2.5, 0, 2.5):
            p.box((x, -.1, z), (.22, .12, 1.6), "WallTrim", 0)
        p.box((((r * 5) % 4 - 1.5) * 2.5, -.09, z), (2.2, .08, 1.3), "WindowLit", 0)
    shopfront(p, 11, False)
    return [p.box((0, 4.4, 21.2), (11.4, 9.4, .5), "WallTrim", .08).box((-2, 5, 22), (4, 3, 1.4), "Roof", .06)]


def bld_garage():
    p = Part("Building").box((0, 4, .5), (12, 8, 11), "Wall", 0)
    for x in (-3, 3):
        p.box((x, -.06, 1.7), (4.4, .16, 3.4), "WallTrim", 0)
        for k in range(5):
            p.box((x, -.12, .5 + k * .64), (4, .12, .56), "Metal", 0)
    board(p, (0, -.1, 4.5), 11, .8, "Yellow", "Dark", 14, .2)
    return [p.box((0, 3.95, 6.1), (12.4, 8.4, .4), "Roof", .06)]


def tree():
    p = Part("Tree").box((0, 0, .2), (1.3, 1.3, .6), "Concrete", .06).box((0, 0, .46), (1.05, 1.05, .1), "WoodDark", 0)
    p.cyl((0, 0, 1.4), .15, .11, 2.0, "WoodDark", 7).ball((0, 0, 3.0), (1.15, 1.15, 1.05), "Leaf", 8, 6)
    return [p.ball((.45, -.2, 3.7), (.75, .75, .7), "LeafLight", 7, 5)]


def street_lamp():
    """Leans over the road: +X is the road side."""
    p = Part("StreetLamp").cyl((0, 0, .2), .26, .18, .5, "Dark", 8).cyl((0, 0, 3.0), .1, .07, 5.6, "Metal", 8)
    p.box((.45, 0, 5.95), (1.1, .1, .1), "Metal", .02, rot=(("Y", -14),))
    return [p.box((1.1, 0, 6.05), (.8, .3, .14), "Dark", .04).box((1.1, 0, 5.96), (.6, .22, .06), "Lamp", 0)]


def traffic_light():
    p = Part("TrafficLight").cyl((0, 0, .2), .24, .18, .5, "Dark", 8).cyl((0, 0, 3.2), .11, .09, 6.2, "Metal", 8)
    p.box((2.0, 0, 6.1), (4.0, .12, .12), "Metal", .02)
    for x in (2.2, 3.8):
        p.box((x, 0, 5.75), (.5, .34, 1.35), "Yellow", .06).box((x, -.16, 5.75), (.36, .08, 1.2), "Dark", 0)
        for z, c in ((6.12, "Red"), (5.75, "Yellow"), (5.38, "Frog")):
            p.cyl((x, -.22, z), .13, .13, .06, c, 10, X90)
    return [p]


def hydrant():
    p = Part("Hydrant").lathe((0, 0, 0), [(0, 0, "Red"), (.24, 0, "Red"), (.24, .1, "Red"), (.16, .14, "Red"), (.16, .55, "Red"), (.23, .58, "Red"), (.23, .66, "Red"), (.14, .8, "White"), (0, .86, "White")], 10)
    return [p.cyl((0, 0, .42), .08, .08, .56, "White", 8, Y90)]


def bench():
    p = Part("Bench").box((0, 0, .46), (1.8, .5, .1), "Wood", .02).box((0, .24, .8), (1.8, .1, .4), "Wood", .02)
    for s in (-1, 1):
        p.box((s * .7, .02, .23), (.1, .46, .46), "Dark", 0)
    return [p]


CARS = dict(car_formula=car_formula, car_hotrod=car_hotrod, car_muscle=car_muscle, car_exotic=car_exotic, car_icecream=car_icecream, car_monster=car_monster, car_stealth=car_stealth, car_ducky=car_ducky)
WHEELS = dict(wheel_slick=wheel_slick, wheel_offroad=wheel_offroad, wheel_bouncy=wheel_bouncy, wheel_flame=wheel_flame, wheel_neon=wheel_neon, wheel_donut=wheel_donut)
EXTRAS = dict(extra_crown=extra_crown, extra_headphones=extra_headphones, extra_cape=extra_cape, toolbox=toolbox)
DRIVERS = dict(driver_rookie=driver_rookie, driver_chef=driver_chef, driver_viking=driver_viking, driver_froggy=driver_froggy, driver_robo=driver_robo, driver_astro=driver_astro)
STAND = {"stand_" + who: (lambda who=who: standing(who)) for who in STANDING}
STAND["podium"] = podium
GOODIES = dict(coin=coin, item_box=item_box, turbo=turbo, rocket=rocket, shield=shield, glove=glove, spill=spill, puddle=puddle, horn=horn, spring=spring, magnet=magnet, paint=paint, drone=drone, hook=hook)
ROAD = dict(cones=cones, barricade=barricade, barrel=barrel, boom=boom, boxes=boxes, oil=oil, pipe=pipe, sign=sign, closed=closed, dumpster=dumpster, bollards=bollards, ramp=ramp)
TRAFFIC = dict(car_sedan=car_sedan, car_taxi=car_taxi, car_pickup=car_pickup, car_van=car_van, bus=bus)
CITY = dict(bld_shop=bld_shop, bld_brownstone=bld_brownstone, bld_office=bld_office, bld_garage=bld_garage, tree=tree, street_lamp=street_lamp, traffic_light=traffic_light, hydrant=hydrant, bench=bench)
ASSETS = {**CARS, **WHEELS, **EXTRAS, **DRIVERS, **STAND, **GOODIES, **ROAD, **TRAFFIC, **CITY}
ICON_NAMES = ("turbo", "rocket", "shield", "glove", "spill", "horn", "spring", "magnet", "paint", "drone", "hook", "coin")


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
    for group, gap in ((CARS, 4), (WHEELS, 3), (EXTRAS, 3), (DRIVERS, 3), (STAND, 3), (GOODIES, 3), (ROAD, 5), (TRAFFIC, 5), (CITY, 14)):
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
