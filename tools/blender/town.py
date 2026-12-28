"""Power-ups, road obstacles, traffic, houses and street props. Front = -Y."""
from voxels import Vox

K = dict(W="White", R="Red", B="Blue", Y="Yellow", D="Dark", O="Orange", G="Gold", g="GoldDark", P="Purple", C="Glow", M="Metal", L="Leaf", N="Night",
         w="Wood", b="WoodDark", o="Oil", s="OilShine", m="Mint", F="Frog", p="Pink", T="Teal", E="Green", c="Concrete", l="LeafLight", H="Dough", S="Skin")

# --------------------------------------------------------------- Power-ups ---

def coin():
    p = Vox("Coin").box(-2, 2, 0, 1, -2, 2, "Gold")
    for x in (-2, 1):
        for z in (-2, 1):
            p.box(x, x + 1, 0, 1, z, z + 1, None)
    return [p.box(-1, 1, 0, 1, -1, 1, "GoldDark")]


QUESTION = [".PPP.", "...P.", "..PP.", ".....", "..P.."]


def item_box():
    p = Vox("ItemBox").box(-3, 2, -3, 2, -3, 2, "Glow")
    p.picture(QUESTION, K, -3, -3, 2).picture(QUESTION, K, -3, 1, 2, True)
    for j, row in enumerate(QUESTION):
        for i, c in enumerate(row):
            if c != ".":
                p.cells[1, i - 3, 1 - j] = p.cells[-3, 1 - i, 1 - j] = "Purple"
    p.pivot = p.at = (-.5, -.5, -.5)
    p.at = (0, 0, 0)
    return [p]


def turbo():
    p = Vox("Turbo").box(-2, 2, -2, 2, -3, 2, "Red").box(-2, 2, -2, 2, -1, 1, "White").box(-1, 1, -1, 1, 2, 3, "Metal").box(-1, 1, -1, 1, 3, 4, "Dark").box(1, 3, -1, 1, 3, 4, "Dark")
    return [p.box(-1, 1, -2, -1, -1, 1, "Yellow")]


def rocket():
    p = Vox("Rocket").box(-2, 2, -5, 4, -2, 2, "White").box(-2, 2, 2, 4, -2, 2, "Red").box(-1, 1, 4, 6, -1, 1, "Red").box(-2, 2, -6, -5, -2, 2, "Metal").box(-1, 1, -7, -6, -1, 1, "Dark")
    p.pair(2, 4, -6, -3, 0, 1, "Red").pair(2, 3, -3, -2, 0, 1, "Red").box(0, 1, -6, -3, 2, 4, "Red").box(0, 1, -6, -3, -4, -2, "Red")
    return [p]


def shield():
    p = Vox("Shield").picture([".BB..BB.", "BBBBBBBB", "BWWWWWWB", "BWWBBWWB", "BWBBBBWB", "BWWBBWWB", ".BWWWWB.", "..BWWB..", "...BB..."], K, -4, 0, 4)
    return [p.picture([".BB..BB.", "BBBBBBBB", "BWWWWWWB", "BWWBBWWB", "BWBBBBWB", "BWWBBWWB", ".BWWWWB.", "..BWWB..", "...BB..."], K, -4, 1, 4)]


def glove():
    return [Vox("Glove").box(-3, 3, -1, 4, -2, 2, "Red").box(-2, 2, 4, 5, -2, 2, "Red").box(-2, 2, 0, 4, 2, 3, "Red").box(-4, -3, 0, 3, 0, 2, "Red").box(-2, 2, -3, -1, -2, 2, "White").box(-2, 2, -2, -1, -2, 2, "Red")]


def spill():
    p = Vox("Spill").box(-3, 2, -1, 1, -3, 2, "Red").box(-3, 2, -1, 1, -1, 0, "White").box(-2, 0, -1, 1, 2, 3, "Dark").box(1, 2, -1, 1, 2, 4, "Dark").box(2, 4, -1, 1, 3, 4, "Dark")
    return [p.box(3, 4, -1, 1, 0, 2, "Oil").box(1, 5, -2, 2, -4, -3, "Oil")]


PUDDLE = ["...oooo.....", "..oooooo.oo.", ".ooossoooooo", "ooossmsooooo", "ooosmYmsooo.", "oooossmsooo.", ".oooossooooo", ".ooooooooooo", "..ooo.ooooo.", "......ooo..."]


def puddle():
    return [Vox("Puddle").flat(PUDDLE, K, -6, 5, 0)]


def spring():
    p = Vox("Spring").box(-2, 2, -2, 2, -4, -3, "Red").box(-2, 2, -2, 2, 3, 4, "Red")
    for i, z in enumerate((-3, -1, 1)):
        p.box(-2, 2, -2, 2, z, z + 1, "Yellow").box(-1, 1, -1, 1, z, z + 1, None).box(-1, 1, -1, 1, z + 1, z + 2, "Metal")
    return [p]


def spring_small():
    """Under each wheel of the car."""
    return [Vox("Spring").box(-1, 1, -1, 1, 0, 1, "Yellow").box(-1, 0, -1, 0, 1, 2, "Metal").box(0, 1, 0, 1, 1, 2, "Metal")]


def magnet():
    p = Vox("Magnet").box(-3, 3, -1, 1, 1, 3, "Red").box(-2, 2, -1, 1, 3, 4, "Red").pair(1, 3, -1, 1, -2, 1, "Red")
    return [p.pair(1, 3, -1, 1, -4, -2, "White")]


def magnet_small():
    """Floats over a car."""
    return [Vox("Magnet").box(-2, 2, 0, 1, 1, 2, "Red").pair(1, 2, 0, 1, -1, 1, "Red").pair(1, 2, 0, 1, -2, -1, "White")]


def paint():
    p = Vox("Paint").box(-2, 2, -2, 2, -3, 3, "Purple").box(-3, 3, -2, 2, -2, 2, "Purple").box(-2, 2, -3, 3, -2, 2, "Purple").box(-1, 1, -1, 1, -4, -3, "Purple")
    return [p.box(-2, 0, -3, -2, 0, 2, "Frog").box(0, 2, -3, -2, -2, -1, "Frog").box(2, 3, -1, 1, 0, 1, "Frog").box(-3, -2, 0, 2, -1, 1, "Frog").box(-1, 1, 2, 3, 0, 2, "Frog").box(-1, 1, -1, 1, 2, 3, "Frog")]


def drone():
    p = Vox("Drone").box(-2, 2, -2, 2, 1, 3, "Dark").box(-1, 1, -3, -2, 1, 2, "Glow")
    for x in (-5, 2):
        for y in (-5, 2):
            p.box(x, x + 3, y, y + 3, 3, 4, "White").box(x + 1, x + 2, y + 1, y + 2, 4, 5, "Red")
    p.pair(2, 4, 2, 4, 2, 3, "Metal").pair(2, 4, -4, -2, 2, 3, "Metal").box(-1, 1, -1, 1, 0, 1, "Metal")
    return [p.box(-2, 2, -2, 2, -4, 0, "Dark").box(-1, 1, -3, -2, -3, -1, "Yellow")]


def hook():
    p = Vox("Hook").box(-1, 1, -4, 2, -1, 1, "WoodDark").box(-1, 1, 1, 4, -1, 1, "Metal")
    p.pair(1, 3, 3, 4, -1, 1, "Metal").box(-1, 1, 3, 4, 1, 3, "Metal").box(-1, 1, 3, 4, -3, -1, "Metal")
    return [p.pair(3, 4, 0, 4, -1, 1, "Red").box(-1, 1, 0, 4, 3, 4, "Red").box(-1, 1, 0, 4, -4, -3, "Red")]


def horn():
    p = Vox("Horn").box(-4, -2, -1, 1, -1, 1, "Dark").box(-6, -4, -2, 2, -2, 2, "Red").box(-2, 0, -1, 1, -1, 1, "Gold").box(0, 2, -2, 2, -2, 2, "Gold")
    return [p.box(2, 4, -3, 3, -3, 3, "Gold").box(3, 4, -2, 2, -2, 2, "Dark")]


# --------------------------------------------------------- Road obstacles ---
# One lane is 14 voxels wide. Colours are a code for the player:
#   ORANGE + white = jump      BLUE = duck
#   YELLOW + black = jump or duck      RED + white = go around

def stripes(p, x0, x1, y, z0, z1, a, b, wide=2, thick=1):
    for x in range(x0, x1):
        p.box(x, x + 1, y, y + thick, z0, z1, a if (x - x0) // wide % 2 == 0 else b)
    return p


def cones():
    p = Vox("Cones")
    for x, y in ((-7, -1), (-2, -2), (3, -1)):
        p.box(x, x + 4, y - 1, y + 3, 0, 1, "Dark").box(x + 1, x + 3, y, y + 2, 1, 2, "Orange").box(x + 1, x + 3, y, y + 2, 2, 3, "White").box(x + 1, x + 3, y, y + 2, 3, 4, "Orange")
    return [p]


def barricade():
    p = stripes(stripes(Vox("Barricade"), -6, 6, -1, 2, 4, "Orange", "White"), -6, 6, -1, 0, 1, "White", "Orange")
    return [p.pair(4, 5, 0, 1, 0, 4, "Metal").pair(4, 5, 1, 2, 0, 1, "Metal").pair(4, 5, -1, 0, 4, 5, "Lamp")]


def barrel():
    p = Vox("Barrel")
    for i, c in enumerate(("Orange", "Orange", "White", "White", "Orange", "Orange", "White", "Orange")):
        x = i - 4
        p.box(x, x + 1, -2, 2, -3, 3, c).box(x, x + 1, -3, 3, -2, 2, c)
    return [p.box(-4, -3, -1, 1, -1, 1, "Dark").box(3, 4, -1, 1, -1, 1, "Dark")]


def boom():
    b = Vox("Base").box(5, 7, -1, 1, 0, 4, "Orange").box(5, 7, -1, 1, 4, 5, "Dark").box(5, 7, -1, 1, 0, 1, "Dark")
    a = Vox("Arm", (6, 0, 3))
    for i in range(12):
        a.box(4 - i, 5 - i, -1, 0, 3, 4, "Orange" if i // 2 % 2 == 0 else "White")
    return [b, a.box(5, 7, -2, -1, 2, 5, "Dark").box(-8, -7, -1, 0, 2, 5, "Red")]


def crate(p, x, y, z, n, fruit=None):
    p.box(x, x + n, y, y + n, z, z + n, "Wood")
    for i in (0, n - 1):       # Dark frame.
        p.box(x + i, x + i + 1, y, y + 1, z, z + n, "WoodDark").box(x, x + n, y, y + 1, z + i, z + i + 1, "WoodDark")
        p.box(x + i, x + i + 1, y + n - 1, y + n, z, z + n, "WoodDark").box(x, x + n, y + n - 1, y + n, z + i, z + i + 1, "WoodDark")
        p.box(x + i, x + i + 1, y, y + n, z + n - 1, z + n, "WoodDark").box(x + i, x + i + 1, y, y + n, z, z + 1, "WoodDark")
    if fruit:
        p.box(x + 1, x + n - 1, y + 1, y + n - 1, z + n - 1, z + n, fruit)
    return p


def boxes():
    p = crate(crate(Vox("Boxes"), -6, -2, 0, 5), 0, -3, 0, 5)
    return [p.box(-4, -3, -2, -1, 1, 4, "Orange").box(2, 3, -3, -2, 1, 4, "Orange")]


def oil():
    p = Vox("Oil").flat(PUDDLE, K, -6, 5, 0)
    return [p.box(3, 6, -4, -1, 1, 5, "Red").box(3, 6, -4, -1, 2, 4, "White").box(4, 5, -3, -2, 5, 6, "Dark")]


def pipe():
    p = stripes(Vox("Pipe"), -7, 7, -1, 5, 7, "Yellow", "Dark", 2, 2)
    for z, c in ((0, "Dark"), (1, "Yellow"), (2, "Yellow"), (3, "Dark"), (4, "Dark")):
        p.pair(5, 7, -1, 1, z, z + 1, c)
    return [p.pair(4, 7, -2, 2, 0, 1, "Dark")]


ARROW_DOWN = ["....WWWW....", "....WWWW....", "....WWWW....", "WWWWWWWWWWWW", ".WWWWWWWWWW.", "..WWWWWWWW..", "...WWWWWW...", "....WWWW....", ".....WW....."]


def sign():
    p = Vox("Sign").box(-7, 7, -1, 1, 5, 17, "White").box(-6, 6, -1, 1, 6, 16, "Blue")
    p.picture(ARROW_DOWN, K, -6, -1, 16)
    stripes(p, -7, 7, -1, 5, 6, "Yellow", "Dark", 2, 2)
    return [p.pair(6, 7, 0, 1, 0, 5, "Metal").pair(5, 7, -1, 2, 0, 1, "Dark")]


NO_ENTRY = [".RRRRRR.", "RRRRRRRR", "RRRRRRRR", "RWWWWWWR", "RWWWWWWR", "RRRRRRRR", "RRRRRRRR", ".RRRRRR."]


def closed():
    p = Vox("Closed")
    for z in (1, 4, 8):
        stripes(p, -6, 6, 0, z, z + 2, "White", "Red", 3)
    p.pair(4, 5, 1, 2, 0, 11, "Metal").pair(4, 5, -1, 4, 0, 1, "Dark").pair(4, 5, 0, 1, 11, 12, "TailLamp")
    return [p.box(-4, 4, -1, 0, 2, 10, None).picture(NO_ENTRY, K, -4, -1, 10)]


def dumpster():
    p = Vox("Dumpster").box(-6, 6, -3, 4, 1, 8, "Red").box(-6, 6, -4, 4, 7, 8, "White").box(-6, 6, -3, 4, 8, 9, "Dark").box(-6, 6, 1, 4, 9, 10, "Dark")
    p.pair(5, 6, -3, -2, 0, 1, "Tyre").pair(5, 6, 3, 4, 0, 1, "Tyre").pair(6, 7, -1, 2, 5, 6, "Dark")
    return [p.picture(["W..W", ".WW.", ".WW.", "W..W"], K, -2, -4, 6)]


def bollards():
    b = Vox("Base").box(-6, 6, -2, 2, 0, 1, "Metal")
    j = Vox("Jack")
    for x in (-5, -1, 3):
        b.box(x, x + 2, -1, 1, 0, 1, "Dark")
        for z in range(10):
            j.box(x, x + 2, -1, 1, z, z + 1, "Red" if z // 2 % 2 == 0 else "White")
    return [b, j]


def ramp():
    """40 long, 8 high: 1 voxel up every 5. The bright arrows mark where to swipe."""
    p = Vox("Ramp")
    for i in range(8):
        y, z = -20 + i * 5, i + 1
        p.box(-7, 7, y, y + 5, 0, z, "Orange").box(-6, 6, y, y + 5, z - 1, z, "Blue" if i >= 4 else "Metal")
        p.pair(6, 7, y, y + 5, z - 1, z, "Yellow" if i % 2 == 0 else "Dark")
        if i >= 4:   # Stepped arrow, one per step.
            for k in range(4):
                p.pair(k, k + 1, y + 3 - k, y + 5 - k, z - 1, z, "Glow")
    return [p.box(-7, 7, 19, 20, 0, 8, "Dark")]


# ---------------------------------------------------------------- Traffic ---
# You can drive on every roof. Roof heights are in track_feature.gd.

def road_wheels(p, w, ys, n=5):
    """Round wheels, sunk into the body. ys = middle of each pair."""
    for y in ys:
        for i in range(n):
            for k in range(n):
                d = ((i + .5 - n / 2) ** 2 + (k + .5 - n / 2) ** 2) ** .5
                y0 = y - n // 2 + i
                p.pair(w - 2, w, y0, y0 + 1, k, k + 1, None)
                if d < n / 2 + .12:
                    p.pair(w - 2, w, y0, y0 + 1, k, k + 1, "Tyre" if d > n / 2 - 1.05 else "Metal" if d < 1 else "Rim")
    return p


def town_car(kind):
    p = Vox("Car").box(-7, 7, -13, 13, 2, 5, "Paint").box(-7, 7, -13, 13, 1, 2, "Dark").box(-7, 7, -13, 13, 2, 3, "PaintDark")
    back, front = {"van": (-12, 5), "pickup": (-3, 6)}.get(kind, (-8, 5))
    # Bumpers, lamps, grille and plates.
    p.box(-7, 7, 13, 14, 1, 3, "Rim").box(-7, 7, -14, -13, 1, 3, "Rim").pair(4, 7, 13, 14, 3, 5, "Lamp").pair(4, 7, -14, -13, 3, 5, "TailLamp")
    p.box(-3, 3, 13, 14, 3, 5, "Dark").box(-3, 3, 13, 14, 4, 5, "Rim").box(-2, 2, -14, -13, 3, 4, "White")
    # Cabin: glass with posts, then the roof.
    p.box(-6, 6, back, front, 5, 8, "Paint").box(-6, 6, back, front, 5, 7, "Glass").box(-5, 5, back + 1, front - 1, 5, 7, "Paint")
    mid = (back + front) // 2
    for y in (back, front - 1) + ((mid,) if kind != "pickup" else ()):
        p.pair(5, 6, y, y + 1, 5, 7, "Paint")
    p.pair(7, 8, front - 2, front - 1, 5, 6, "Paint")                                                             # Mirrors.
    p.pair(6, 7, mid, mid + 1, 3, 5, "PaintDark").pair(6, 7, front - 1, front, 3, 5, "PaintDark").pair(6, 7, mid + 1, mid + 3, 4, 5, "Rim")
    if kind == "pickup":
        p.box(-7, 7, -13, -3, 5, 6, "Paint").box(-5, 5, -12, -3, 3, 6, None).box(-5, 5, -12, -3, 2, 3, "Dark")
        crate(crate(p, -5, -8, 3, 5), 1, -11, 3, 4)
    if kind == "taxi":
        p.box(-3, 3, -2, 0, 8, 9, "White").box(-2, 2, -3, -2, 8, 9, "Dark")
        for x in (-7, 6):
            for y in range(-13, 13):
                if (x, y, 4) in p.cells:
                    p.cells[x, y, 4] = "Dark" if y % 2 else "White"
    if kind == "van":
        p.pair(3, 4, -11, 3, 8, 9, "Metal").box(-3, 3, -9, -8, 8, 9, "Metal").box(-3, 3, 0, 1, 8, 9, "Metal")
    if kind == "sedan":
        p.pair(1, 3, 5, 13, 4, 5, "White").pair(1, 3, -13, -8, 4, 5, "White").pair(1, 3, -8, 5, 7, 8, "White")
    return [road_wheels(p, 7, (-8, 8))]


def bus():
    p = Vox("Bus").shell(-7, 7, -30, 30, 1, 14, "Paint").box(-7, 7, -30, 30, 1, 2, "Dark").box(-7, 7, -30, 30, 2, 3, "PaintDark").box(-7, 7, -30, 30, 5, 6, "Trim")
    for y in range(-27, 22, 8):
        p.pair(6, 7, y, y + 6, 7, 12, "Glass")
    p.pair(6, 7, 23, 28, 3, 12, "Glass").pair(6, 7, 25, 26, 3, 12, "Dark").box(-6, 6, 29, 30, 6, 12, "Glass").box(-6, 6, -30, -29, 7, 12, "Glass")
    p.pair(3, 6, 30, 31, 3, 5, "Lamp").pair(4, 6, -31, -30, 3, 6, "TailLamp").box(-7, 7, 30, 31, 1, 3, "Rim").box(-7, 7, -31, -30, 1, 3, "Rim").box(-2, 2, -31, -30, 4, 5, "White")
    p.box(-6, 6, -29, 29, 13, 14, "White")   # Roof you can drive on, with arrows.
    for y in range(-26, 24, 12):
        for k in range(5):
            p.pair(k, k + 1, y + 5 - k, y + 8 - k, 13, 14, "Paint")
    return [road_wheels(p, 7, (-19, 19), 6)]


# ----------------------------------------------------------------- Houses ---
# The front is at y = 0, they go back from there, and 25 deep for the hills.

def window(p, x, z, w=5, h=6, lit=False):
    p.box(x - 1, x + w + 1, -1, 1, z - 1, z, "WallTrim")
    p.box(x, x + w, 0, 1, z, z + h, None).box(x, x + w, 1, 2, z, z + h, "WindowLit" if lit else "Window")
    return p.box(x + w // 2, x + w // 2 + 1, 1, 2, z, z + h, "WallTrim") if w > 4 else p


def awning(p, x0, x1, z):
    for x in range(x0, x1):
        c = "Awning" if (x - x0) // 3 % 2 == 0 else "White"
        p.box(x, x + 1, -2, 0, z, z + 1, c).box(x, x + 1, -4, -2, z - 1, z, c).box(x, x + 1, -6, -4, z - 2, z - 1, c).box(x, x + 1, -6, -5, z - 3, z - 2, c)
    return p


def shopfront(p, w, h=21):
    p.box(-w // 2 + 1, w // 2 - 1, 0, 1, 0, h, "WallTrim")
    p.pair(5, w // 2 - 3, 0, 1, 3, h - 3, None).pair(5, w // 2 - 3, 1, 2, 3, h - 3, "WindowLit")
    p.box(-3, 3, 0, 1, 0, h - 3, None).box(-3, 3, 1, 2, 0, h - 3, "Roof").box(-2, 2, 1, 2, 7, h - 5, "Window")
    return p.pair(6, w // 2 - 5, 0, 2, 3, 5, "Awning")


def bld_shop():
    p = Vox("Building").shell(-25, 25, 0, 30, -25, 48, "Wall")
    awning(shopfront(p, 50), -23, 23, 23)
    for i, x in enumerate((-20, -9, 4, 15)):
        window(p, x, 31, 5, 9, i == 1)
    p.box(-26, 26, -1, 31, 46, 48, "WallTrim").box(8, 16, 12, 20, 48, 53, "Metal").box(9, 15, 11, 12, 49, 52, "Dark")
    return [p]


def bld_market():
    """Low shop with a big picture sign."""
    p = Vox("Building").shell(-22, 22, 0, 30, -25, 32, "Wall")
    awning(shopfront(p, 44), -20, 20, 23)
    p.box(-23, 23, -1, 31, 30, 32, "WallTrim").box(-13, 13, -2, 0, 27, 44, "Night")
    fish = ["......pppp......", "p...pppppppp....", "pp.pppppppppp...", "ppppppppppDppp..", "ppppppppppppppp.", "pp.ppppppppppp..", "p...pppppppp....", "......pppp......"]
    p.picture(fish, K, -8, -3, 40)
    return [p.pair(10, 11, 0, 3, 32, 40, "Metal")]


def bld_brownstone():
    p = Vox("Building").shell(-22, 22, 0, 30, -25, 79, "Wall")
    p.box(-21, 21, 0, 1, 0, 22, "WallTrim").box(-17, -8, 0, 1, 0, 19, None).box(-17, -8, 1, 2, 0, 19, "Awning").box(-10, -9, 0, 1, 8, 9, "Gold")
    p.box(-18, -7, -5, 0, 0, 1, "Concrete").box(-18, -7, -3, 0, 1, 2, "Concrete")
    window(p, 0, 7, 7, 11, True), window(p, 11, 7, 7, 11)
    for r in range(4):
        for i, x in enumerate((-17, -3, 12)):
            window(p, x, 28 + r * 12, 6, 8, (r * 2 + i) % 5 == 1)
    p.box(-23, 23, -1, 31, 77, 80, "WallTrim").box(8, 16, 10, 18, 80, 89, "Wood").box(7, 17, 9, 19, 88, 90, "Roof").box(9, 15, 11, 17, 90, 92, "Roof")
    return [p]


def bld_office():
    p = Vox("Building").shell(-27, 27, 0, 32, -25, 110, "Wall")
    shopfront(p, 54)
    for r in range(8):
        z = 27 + r * 10
        p.box(-24, 24, 0, 1, z, z + 6, None).box(-24, 24, 1, 2, z, z + 6, "Window")
        for x in range(-25, 25, 7):
            p.box(x, x + 1, -1, 2, z, z + 6, "WallTrim")
        x = -24 + (r * 3 % 7) * 7
        p.box(x, x + 6, 1, 2, z, z + 6, "WindowLit")
    p.box(-28, 28, -1, 33, 108, 111, "WallTrim").box(-18, -2, 8, 20, 111, 118, "Roof").box(8, 10, 12, 14, 111, 124, "Metal").box(8, 10, 12, 14, 124, 126, "Red")
    return [p]


def bld_garage():
    p = Vox("Building").shell(-30, 30, 0, 30, -25, 36, "Wall")
    for x in (-26, 4):
        p.box(x - 1, x + 23, -1, 1, 0, 21, "WallTrim").box(x, x + 22, -1, 1, 0, 20, None).box(x, x + 22, 1, 2, 0, 20, "Metal")
        for z in range(3, 20, 4):
            p.box(x, x + 22, 1, 2, z, z + 1, "ConcreteDark")
    for x in range(-28, 28):
        for z in range(4):   # Stepped warning stripes.
            p.cells[x, -1, 25 + z] = "Yellow" if (x + z) // 3 % 2 == 0 else "Dark"
    return [p.box(-31, 31, -1, 31, 34, 36, "Roof").box(-20, -10, 8, 18, 36, 40, "Metal")]


# ------------------------------------------------------------ Street props ---

def tree():
    p = Vox("Tree").box(-3, 3, -3, 3, -2, 2, "Concrete").box(-2, 2, -2, 2, 1, 2, "WoodDark").box(-1, 1, -1, 1, 2, 11, "WoodDark")
    p.box(-6, 6, -6, 6, 10, 17, "Leaf").box(-5, 5, -5, 5, 17, 20, "Leaf").box(-7, 7, -4, 4, 11, 16, "Leaf").box(-4, 4, -7, 7, 11, 16, "Leaf").box(-3, 3, -3, 3, 20, 22, "LeafLight")
    return [p.box(-6, -3, -6, -4, 14, 17, "LeafLight").box(2, 5, -7, -5, 12, 14, "LeafLight").box(3, 6, 2, 6, 15, 17, "LeafLight").box(-5, -1, -5, -2, 19, 20, "LeafLight")]


def street_lamp():
    """Leans over the road: +X is the road side."""
    p = Vox("StreetLamp").box(-1, 1, -1, 1, -1, 2, "Dark").box(0, 1, 0, 1, 2, 30, "Metal").box(0, 7, 0, 1, 29, 30, "Metal")
    return [p.box(5, 9, -1, 2, 30, 31, "Dark").box(5, 9, -1, 2, 29, 30, "Lamp")]


def traffic_light():
    p = Vox("TrafficLight").box(-1, 1, -1, 1, -1, 2, "Dark").box(0, 1, 0, 1, 2, 32, "Metal").box(0, 21, 0, 1, 31, 32, "Metal")
    for x in (9, 17):
        p.box(x, x + 3, -1, 2, 25, 32, "Yellow").box(x, x + 3, -1, 0, 25, 32, "Dark")
        for z, c in ((30, "Red"), (28, "Yellow"), (26, "Frog")):
            p.box(x + 1, x + 2, -2, -1, z, z + 1, c)
    return [p]


def hydrant():
    p = Vox("Hydrant").box(-2, 2, -2, 2, -1, 1, "Red").box(-1, 1, -1, 1, 1, 4, "Red").pair(1, 2, -1, 1, 2, 3, "White")
    return [p.box(-1, 1, -1, 1, 4, 5, "White")]


def bench():
    p = Vox("Bench").box(-6, 6, -2, 1, 2, 3, "Wood").box(-6, 6, 1, 2, 3, 6, "Wood")
    return [p.pair(4, 5, -2, 2, -1, 2, "Dark").pair(4, 5, 1, 2, 2, 5, "Dark")]


def planter():
    p = Vox("Planter").box(-7, 7, -2, 2, -1, 3, "Wood").box(-7, 7, -2, 2, 1, 2, "WoodDark").box(-6, 6, -1, 1, 2, 3, "WoodDark")
    for i, x in enumerate(range(-6, 6, 2)):
        p.box(x, x + 1, -1, 1, 3, 5 + i * 2 % 3, "Leaf").box(x, x + 1, 0, 1, 4 + i * 2 % 3, 5 + i * 2 % 3, ("Red", "Yellow", "Pink")[i % 3])
    return [p]


def stall():
    p = Vox("Stall").box(-8, 8, -3, 2, -1, 5, "Wood").box(-8, 8, -3, -2, 0, 1, "WoodDark").box(-8, 8, -3, -2, 3, 4, "WoodDark")
    for x in (-8, 7):
        for y in (-3, 4):
            p.box(x, x + 1, y, y + 1, -1, 13, "WoodDark")
    for i, (x, c) in enumerate(((-7, "Red"), (-2, "Yellow"), (3, "Frog"))):
        p.box(x, x + 4, -2, 1, 5, 6, c).box(x + 1, x + 3, -1, 1, 6, 7, c)
    for x in range(-9, 9):
        c = "Red" if (x + 9) // 3 % 2 == 0 else "White"
        p.box(x, x + 1, -5, -3, 12, 13, c).box(x, x + 1, -3, 0, 13, 14, c).box(x, x + 1, 0, 3, 14, 15, c).box(x, x + 1, 3, 6, 13, 14, c).box(x, x + 1, -5, -4, 11, 12, c)
    return [p]


def cafe():
    p = Vox("Cafe").box(-2, 2, -2, 2, 4, 5, "White").box(0, 1, 0, 1, -1, 4, "Dark").box(-1, 2, -1, 2, -1, 0, "Dark")
    for x, back in ((-7, -7), (4, 6)):
        p.box(x, x + 3, -1, 2, 2, 3, "Teal").box(back, back + 1, -1, 2, 3, 6, "Teal")
        for dx in (0, 2):
            for y in (-1, 1):
                p.box(x + dx, x + dx + 1, y, y + 1, -1, 2, "Dark")
    p.box(0, 1, 0, 1, 5, 12, "Dark").box(-5, 6, -5, 6, 12, 13, "Red").box(-3, 4, -3, 4, 13, 14, "White").box(-1, 2, -1, 2, 14, 15, "Red")
    return [p]


def fruit():
    """Crates outside a shop."""
    p = crate(crate(crate(Vox("Fruit"), -7, -3, -1, 6, "Red"), 0, -3, -1, 6, "Orange"), -3, -2, 5, 5, "Frog")
    return [p]


def post(p, top):
    return p.box(-1, 1, -1, 1, -1, 1, "Dark").box(0, 1, 0, 1, 1, top, "Metal")


def sign_walk():
    p = post(Vox("SignWalk"), 14)
    p.box(-4, 5, -1, 0, 13, 22, "White")
    return [p.picture(["BBBBBBB", "BBBWBBB", "BBWWWBB", "BWBWBWB", "BBWBWBB", "BWBBBWB", "BBBBBBB"], K, -3, -1, 21)]


def sign_warn():
    p = post(Vox("SignWarn"), 14)
    return [p.picture(["....D....", "...DYD...", "..DYYYD..", ".DYYDYYD.", "DYYYDYYYD", ".DYYYYYD.", "..DYDYD..", "...DYD...", "....D...."], K, -4, -1, 22).picture(["....D....", "...DYD...", "..DYYYD..", ".DYYDYYD.", "DYYYDYYYD", ".DYYYYYD.", "..DYYYD..", "...DYD...", "....D...."], K, -4, -1, 22)]


def sign_way():
    p = post(Vox("SignWay"), 18)
    p.box(-8, 2, -1, 0, 14, 17, "Green").box(-9, -8, -1, 0, 15, 16, "Green").box(-6, 0, -1, 0, 15, 16, "White")
    return [p.box(-1, 8, -1, 0, 18, 21, "White").box(8, 9, -1, 0, 19, 20, "White").box(1, 7, -1, 0, 19, 20, "Blue")]


GOODIES = dict(coin=coin, item_box=item_box, turbo=turbo, rocket=rocket, shield=shield, glove=glove, spill=spill, puddle=puddle, spring=spring, spring_small=spring_small, magnet=magnet, magnet_small=magnet_small, paint=paint, drone=drone, hook=hook, horn=horn)
ROAD = dict(cones=cones, barricade=barricade, barrel=barrel, boom=boom, boxes=boxes, oil=oil, pipe=pipe, sign=sign, closed=closed, dumpster=dumpster, bollards=bollards, ramp=ramp)
TRAFFIC = {"car_" + kind: (lambda kind=kind: town_car(kind)) for kind in ("sedan", "taxi", "pickup", "van")}
TRAFFIC["bus"] = bus
CITY = dict(bld_shop=bld_shop, bld_market=bld_market, bld_brownstone=bld_brownstone, bld_office=bld_office, bld_garage=bld_garage)
PROPS = dict(tree=tree, street_lamp=street_lamp, traffic_light=traffic_light, hydrant=hydrant, bench=bench, planter=planter, stall=stall, cafe=cafe, fruit=fruit, sign_walk=sign_walk, sign_warn=sign_warn, sign_way=sign_way)
MODELS = {**GOODIES, **ROAD, **TRAFFIC, **CITY, **PROPS}
