"""Drivers, cars, wheels, and what's on the start page and the podium."""
from voxels import Vox, spot

# ------------------------------------------------------------- Drivers ---
# 15 voxels of body + a hat = 16 to 18 tall. The head is 8 x 8 x 8: half of it.
#   shoes z 0-1, legs 1-3, torso 3-7 (6 x 4), head 7-15.
# Arms, legs and head are separate parts, so the game can pose them.

def eyes(h, pupil="Eye", white="White", y=4):
    """White 2 x 3 blocks that stick out, with a black pupil."""
    return h.pair(1, 3, y, y + 1, 10, 13, white).pair(1, 2, y, y + 1, 10, 12, pupil)


def nose(h, y=4):
    return h.box(-1, 1, y, y + 1, 9, 10, "Nose")


def new_head(skin):
    return Vox("Head", (0, 0, 7)).box(-4, 4, -4, 4, 7, 15, skin)


def head_rookie():
    h = new_head("Skin").box(-4, 4, -4, 4, 13, 16, "Suit").box(-4, 4, -4, 1, 8, 13, "Suit")      # Open racing helmet.
    h.pair(3, 4, -4, 3, 9, 13, "Suit").box(-1, 1, -4, 4, 16, 17, "SuitTrim")
    h.box(-4, 4, 4, 5, 14, 15, "Dark").box(-3, 3, 4, 5, 14, 15, "Mint")
    return nose(eyes(h))


def head_chef():
    h = new_head("SkinTan").box(-4, 4, -4, 4, 15, 16, "White").box(-5, 5, -5, 5, 16, 18, "White")
    h.pair(4, 5, -1, 1, 9, 12, "SkinTan")
    h.pair(1, 3, 4, 5, 13, 14, "Hair").box(-3, 3, 4, 5, 8, 9, "Hair").box(-4, 4, -4, -3, 8, 12, "Hair")
    return nose(eyes(h))


def head_viking():
    h = new_head("Skin").box(-4, 4, -4, 4, 13, 16, "Metal").box(-3, 3, -3, 3, 16, 17, "Metal")
    h.box(-5, 5, -5, 5, 13, 14, "Gold").box(-1, 1, -4, 5, 14, 16, "Gold")
    h.pair(4, 6, -1, 1, 14, 16, "White").pair(6, 7, -1, 1, 15, 18, "White")
    h.box(-4, 4, 0, 5, 6, 8, "Beard").pair(3, 4, 0, 5, 8, 10, "Beard").box(-2, 2, 4, 5, 8, 9, "Beard").box(-3, 3, 1, 5, 5, 6, "Beard")
    return nose(eyes(h))


def head_froggy():
    h = new_head("Frog").box(-3, 3, 3, 4, 8, 13, "SkinDeep")                                        # Frog hood.
    h.box(-4, 4, 3, 4, 7, 8, "FrogLight").pair(1, 4, -1, 3, 15, 17, "Frog").pair(1, 4, 3, 4, 15, 17, "White").pair(1, 2, 3, 4, 15, 17, "Eye")
    return nose(eyes(h))


def head_robo():
    h = new_head("Mint").box(-3, 3, 3, 4, 8, 14, "Dark")
    h.pair(4, 5, -1, 1, 10, 12, "Metal").box(-1, 1, -1, 1, 15, 16, "Metal").box(-1, 1, -1, 1, 16, 18, "Red")
    return h.pair(1, 3, 4, 5, 10, 13, "Glow").box(-3, 3, -4, -3, 9, 10, "Metal")


def head_astro():
    h = new_head("White").box(-3, 3, 3, 4, 8, 13, "SkinTan")                                        # Space helmet.
    h.box(-4, 4, 4, 5, 13, 14, "Orange").box(-4, 4, 4, 5, 7, 8, "Orange").pair(3, 4, 4, 5, 8, 13, "Orange")
    h.pair(4, 5, -2, 1, 9, 12, "Orange").box(-2, 2, -3, 1, 15, 16, "White")
    return nose(eyes(h))


# who: [head, suit, trim, hands, shoes, mouth colour, mouth sticks out to y, eyebrows y]
PEOPLE = {
    "rookie": (head_rookie, "Suit", "SuitTrim", "Skin", "Dark", "Eye", 4, 5),
    "chef": (head_chef, "White", "Red", "SkinTan", "Dark", "Red", 4, 5),
    "viking": (head_viking, "WoodDark", "Gold", "Skin", "Dark", "Eye", 5, 5),
    "froggy": (head_froggy, "Frog", "FrogLight", "SkinDeep", "Green", "Eye", 4, 4),
    "robo": (head_robo, "Metal", "Glow", "Mint", "Dark", "Glow", 4, 4),
    "astro": (head_astro, "White", "Orange", "White", "Metal", "Eye", 4, 5),
}


def standing(who):
    make_head, suit, trim, hands, shoes, ink, my, by = PEOPLE[who]
    t = Vox("Torso", (0, 0, 3)).box(-3, 3, -2, 2, 3, 7, suit).box(-1, 1, 1, 2, 4, 7, trim).box(-3, 3, -2, 2, 3, 4, "Dark" if trim != "Glow" else "Glow")
    if who == "chef":
        t.box(-3, 3, -2, 2, 6, 7, "Red")
    if who == "astro":
        t.box(-2, 2, -4, -2, 3, 7, "Metal").pair(1, 2, -4, -3, 4, 5, "Orange")
    parts = [t, make_head()]
    for s, side in ((-1, "L"), (1, "R")):
        x = 1 if s > 0 else -3
        parts.append(Vox("Leg" + side, (s * 2, 0, 3)).box(x, x + 2, -1, 1, 1, 3, suit).box(x, x + 2, -1, 2, 0, 1, shoes))
        x = 3 if s > 0 else -4
        parts.append(Vox("Arm" + side, (s * 3, 0, 6)).box(x, x + 1, -1, 1, 4, 7, suit).box(x, x + 1, -1, 1, 3, 4, hands))
    # The game shows one of these two faces.
    happy, sad = Vox("Happy", (0, 0, 7)), Vox("Sad", (0, 0, 7))
    if who == "chef":          # His mouth is under the moustache.
        happy.box(-1, 1, my, my + 1, 7, 8, ink)
        sad.box(-1, 1, my, my + 1, 7, 8, "Eye")
    else:
        if who == "robo":
            happy.box(-2, 2, my, my + 1, 7, 8, ink).pair(2, 3, my, my + 1, 8, 9, ink)
        else:                  # A big smile with teeth.
            happy.box(-2, 2, my, my + 1, 7, 8, "Red").box(-2, 2, my, my + 1, 8, 9, "White")
        sad.box(-1, 1, my, my + 1, 8, 9, ink).pair(1, 2, my, my + 1, 7, 8, ink)
    dark = "Glow" if who == "robo" else "Eye"
    sad.pair(2, 4, by, by + 1, 13, 14, dark).pair(1, 2, by, by + 1, 14, 15, dark)
    return parts + [happy, sad]


# In the car you only see a 2-voxel helmet, with the one thing that tells you who it is.

def seated(who):
    suit = PEOPLE[who][1]
    t = Vox("Torso").box(-1, 1, -1, 1, -1, 0, suit)
    h = Vox("Head")
    if who == "rookie":
        h.box(-1, 1, -1, 1, 0, 2, "Suit").box(-1, 1, 1, 2, 1, 2, "Mint")
    elif who == "chef":
        h.box(-1, 1, -1, 1, 0, 1, "SkinTan").box(-1, 1, -1, 1, 1, 2, "White").box(-2, 2, -2, 2, 2, 3, "White")
    elif who == "viking":
        h.box(-1, 1, -1, 1, 0, 1, "Beard").box(-1, 1, -1, 1, 1, 2, "Metal").pair(1, 2, -1, 0, 1, 3, "White")
    elif who == "froggy":
        h.box(-1, 1, -1, 1, 0, 2, "Frog").pair(0, 1, 0, 1, 2, 3, "White").pair(0, 1, -1, 0, 2, 3, "Frog")
    elif who == "robo":
        h.box(-1, 1, -1, 1, 0, 2, "Mint").box(-1, 1, 1, 2, 1, 2, "Glow").box(0, 1, -1, 0, 2, 4, "Red")
    elif who == "astro":
        h.box(-1, 1, -1, 1, 0, 2, "White").box(-1, 1, 1, 2, 0, 2, "Orange").pair(1, 2, -1, 0, 0, 1, "Orange")
    return [t, h]


# --- Extras for fancy styles. "_mini" is for in the car. ---

def crown():
    p = Vox("Extra").box(-3, 3, -3, 3, 0, 1, "Gold").box(-2, 2, -2, 2, 0, 1, None)
    for x in (-3, 2):
        for y in (-3, 2):
            p.box(x, x + 1, y, y + 1, 1, 3, "Gold")
    p.box(-1, 1, 2, 3, 1, 3, "Gold").box(-1, 1, -3, -2, 1, 3, "Gold").pair(2, 3, -1, 1, 1, 3, "Gold")
    return [p.box(-1, 1, 2, 3, 1, 2, "Red").box(-1, 1, -3, -2, 1, 2, "Red")]


def headphones():
    p = Vox("Extra").box(-5, 5, -1, 1, 8, 9, "Dark").pair(4, 5, -1, 1, 5, 8, "Dark")
    return [p.pair(4, 6, -2, 2, 2, 5, "Pink").pair(5, 6, -1, 1, 3, 4, "Glow")]


def cape():
    p = Vox("Extra").box(-3, 3, -3, -2, 0, 4, "Purple").box(-4, 4, -4, -3, -2, 2, "Purple")
    return [p.box(-3, 3, -3, -2, 3, 4, "Gold").box(-3, 3, 2, 3, 3, 4, "Gold")]


def crown_mini():
    return [Vox("Extra").box(-1, 1, -1, 1, 0, 1, "Gold").pair(0, 1, -1, 0, 1, 2, "Gold")]


def headphones_mini():
    return [Vox("Extra").pair(1, 2, -1, 1, 0, 1, "Pink").pair(1, 2, -1, 0, 1, 2, "Dark").box(-2, 2, -1, 0, 2, 3, "Dark")]


def cape_mini():
    return [Vox("Extra").box(-1, 1, -2, -1, 1, 2, "Gold").box(-1, 1, -4, -2, 2, 3, "Purple").box(-2, 2, -6, -4, 2, 3, "Purple")]


# ------------------------------------------------------------------ Wheels ---
# A 3 x 3 x 2 block (the monster truck has 5 x 5 x 2). T = tread.

INK = dict(T="Tyre", R="Rim", M="Metal", D="Dark", E="Red", W="White", B="WoodDark", O="Orange", P="Pink", Y="Yellow", N="Night", G="Glow", A="Teal", H="Dough")
TYRES = {
    "classic": (["TTT", "TRR", "TTT"], ["TTTTT", "TRRRT", "TRMMT", "TRRRT", "TTTTT"]),
    "slick": (["TTT", "WEW", "TTT"], ["TTTTT", "TEEET", "WWWWW", "TEEET", "TTTTT"]),
    "offroad": (["BTB", "TOT", "BTB"], ["BTBTB", "TOOOT", "BODOB", "TOOOT", "BTBTB"]),
    "bouncy": (["PWP", "WYW", "PWP"], ["PWPWP", "WPPPW", "PPYPP", "WPPPW", "PWPWP"]),
    "flame": (["OYO", "YDY", "OYO"], ["OTOTO", "TYOYT", "OODOO", "TYOYT", "OTOTO"]),
    "neon": (["GNG", "NGN", "GNG"], ["GGGGG", "GNGNG", "GGNGG", "GNGNG", "GGGGG"]),
    "donut": (["PWP", "Y.P", "PPA"], ["PPYPP", "WHHHP", "PH.HA", "PHHHP", "PAPWP"]),
}


def wheel(style, name="Wheel", at=(0, 0, 0), big=False):
    rows = TYRES[style][1 if big else 0]
    n = len(rows)
    p = Vox(name, (1, n / 2, n / 2))
    for x in range(2):
        for j, row in enumerate(rows):
            for i, c in enumerate(row):
                if c != ".":
                    p.cells[x, i, n - 1 - j] = INK[c]
    p.at = at
    return p


def mounts(front, rear, big=False):
    """Default wheels. They also mark where other wheels go. Outside x 2-4."""
    z = 2.5 if big else 1.5
    return [wheel("classic", n, at, big) for n, at in (
        ("WheelFL", (-3, front, z)), ("WheelFR", (3, front, z)), ("WheelRL", (-3, rear, z)), ("WheelRR", (3, rear, z)))]


# -------------------------------------------------------------------- Cars ---
# 8 wide, 16 long, 5 to 6 tall. A narrow body between four wheels, a stepped
# nose, thin wings, and a small cockpit that's sunk into the body.

def cockpit(b, z, y=0, rim="Paint"):
    """Walls around the driver. The seat is at the bottom, on height z."""
    b.box(-2, 2, y - 2, y + 2, z, z + 1, rim).box(-1, 1, y - 1, y + 1, z, z + 1, None).box(-1, 1, y + 1, y + 2, z, z + 1, "Glass")
    return b


def car_formula():
    b = Vox("Body").box(-1, 1, 5, 7, 1, 2, "Paint").box(-1, 1, 3, 5, 1, 3, "Paint").box(-2, 2, -6, 3, 1, 3, "Paint")
    b.pair(2, 3, -2, 2, 1, 3, "Paint").pair(2, 3, 1, 2, 2, 3, "Dark")                                 # Side pods.
    cockpit(b, 3).box(-1, 1, -5, -2, 3, 5, "Paint").box(-1, 1, -6, -5, 3, 4, "Paint").box(-1, 1, -2, -1, 4, 5, "Dark")
    b.box(-4, 4, 7, 8, 1, 2, "Trim").box(-1, 1, 7, 8, 1, 2, "Paint").pair(3, 4, 7, 8, 2, 3, "Paint")  # Front wing.
    b.box(-4, 4, -8, -7, 4, 5, "Trim").pair(3, 4, -8, -6, 4, 6, "Paint").pair(1, 2, -8, -6, 2, 4, "Dark")
    b.box(-2, 2, -7, -6, 1, 2, "Dark").box(-1, 1, 3, 5, 2, 3, "Trim").pair(1, 3, 4, 5, 1, 2, "Dark")
    return [b] + mounts(4.5, -4.5) + [spot("Seat", (0, 0, 3))]


def car_hotrod():
    b = Vox("Body").box(-2, 2, -7, 6, 1, 3, "Paint").box(-1, 1, 6, 7, 1, 4, "Rim").box(-1, 1, 7, 8, 1, 2, "Rim")
    b.box(-1, 1, 2, 5, 3, 5, "Metal").box(-1, 1, 3, 4, 5, 6, "Dark").pair(1, 2, 3, 5, 3, 4, "Rim")     # Big open engine.
    b.pair(2, 3, -2, 3, 1, 2, "Rim").pair(1, 2, 6, 7, 2, 3, "Lamp")
    cockpit(b, 3, -1).box(-2, 2, -5, -3, 3, 5, "Trim").box(-2, 2, -7, -5, 3, 4, "Paint").pair(1, 2, -8, -7, 2, 3, "TailLamp")
    b.pair(2, 4, -7, -2, 3, 4, "Paint").box(-1, 1, -7, -5, 3, 4, "Trim")
    return [b] + mounts(4.5, -4.5) + [spot("Seat", (0, -1, 3))]


def car_muscle():
    b = Vox("Body").box(-2, 2, -7, 7, 1, 3, "Paint").pair(2, 3, -3, 3, 1, 3, "Paint").box(-3, 3, 7, 8, 1, 3, "Paint")
    b.pair(2, 4, 3, 7, 3, 4, "Paint").pair(2, 4, -7, -2, 3, 4, "Paint").box(-2, 2, 2, 7, 3, 4, "Paint")  # Fat arches.
    b.pair(0, 1, 2, 8, 3, 4, "Trim").box(-1, 1, 3, 5, 4, 5, "Dark")                                    # Stripes and scoop.
    b.box(-2, 2, 8, 9, 1, 2, "Dark").pair(2, 3, 7, 8, 2, 3, "Lamp")
    cockpit(b, 3).box(-2, 2, -7, -2, 3, 4, "Paint").box(-2, 2, -4, -2, 4, 5, "Paint").pair(0, 1, -7, -2, 3, 4, "Trim").pair(0, 1, -4, -2, 4, 5, "Trim")
    b.box(-4, 4, -8, -7, 4, 5, "Trim").pair(2, 3, -8, -7, 3, 4, "Dark").box(-3, 3, -8, -7, 1, 3, "Paint").pair(1, 3, -8, -7, 2, 3, "TailLamp")
    return [b] + mounts(4.5, -4.5) + [spot("Seat", (0, 0, 3))]


def car_exotic():
    b = Vox("Body").box(-2, 2, 6, 8, 1, 2, "Paint").box(-2, 2, 2, 6, 1, 2, "Paint").box(-1, 1, 2, 5, 2, 3, "Paint").box(-2, 2, -7, 2, 1, 3, "Paint")
    b.pair(2, 3, -3, 3, 1, 3, "Paint").pair(3, 4, -2, 1, 1, 3, "Paint").pair(3, 4, 0, 1, 1, 3, "Dark").pair(2, 4, -6, -3, 3, 4, "Paint")
    b.box(-4, 4, 8, 9, 1, 2, "Dark").pair(1, 2, 7, 8, 1, 2, "Lamp").box(-1, 1, 5, 7, 1, 2, "Dark")
    cockpit(b, 3).box(-1, 1, -6, -2, 3, 5, "Paint").box(-1, 1, -4, -2, 5, 6, "Dark").box(-1, 1, -7, -6, 3, 4, "Trim")
    b.box(-4, 4, -8, -6, 6, 7, "Paint").pair(3, 4, -8, -5, 5, 8, "Trim").pair(1, 2, -8, -7, 3, 6, "Dark")   # Giant wing.
    b.box(-2, 2, -8, -7, 1, 3, "Dark").pair(1, 2, -8, -7, 2, 3, "TailLamp").box(-1, 1, -8, -7, 1, 2, "Metal")
    return [b] + mounts(4.5, -4.5) + [spot("Seat", (0, 0, 3))]


def car_icecream():
    b = Vox("Body").box(-2, 2, -7, 7, 1, 3, "Paint").box(-2, 2, 2, 6, 3, 4, "Paint").box(-3, 3, 7, 8, 1, 2, "Rim").pair(1, 2, 7, 8, 2, 3, "Lamp")
    b.pair(2, 3, -2, 3, 1, 3, "Trim")
    cockpit(b, 3, 1).box(-3, 3, -7, -1, 3, 8, "White").box(-3, 3, -7, -1, 3, 4, "Paint")                # The shop.
    b.pair(2, 3, -5, -2, 5, 7, "Glass").box(-2, 2, -8, -7, 4, 7, "Glass")
    for x in range(-3, 3):
        b.box(x, x + 1, -1, 1, 7, 8, "Pink" if x % 2 else "White")
    b.box(-1, 1, -5, -3, 8, 9, "Dough").box(-2, 2, -6, -2, 9, 11, "Pink").box(-1, 1, -5, -3, 11, 12, "White").box(-1, 0, -4, -3, 12, 13, "Red")
    return [b] + mounts(4.5, -4.5) + [spot("Seat", (0, 1, 3))]


def car_monster():
    b = Vox("Body").box(-1, 1, -7, 7, 2, 4, "Dark").pair(1, 2, 4, 5, 2, 3, "Yellow").pair(1, 2, -5, -4, 2, 3, "Yellow")
    b.box(-2, 2, -7, 7, 4, 6, "Paint").box(-3, 3, -7, 7, 5, 7, "Paint").box(-3, 3, 7, 8, 4, 5, "Rim").pair(1, 3, 7, 8, 5, 6, "Lamp")
    b.pair(3, 4, -6, 6, 5, 6, "Trim").box(-1, 1, 7, 8, 5, 6, "Dark")
    cockpit(b, 7).box(-2, 2, -7, -3, 6, 7, "Dark").box(-3, 3, -8, -7, 5, 6, "TailLamp").box(-1, 1, -8, -7, 5, 6, "Paint")
    b.pair(2, 3, -3, -2, 7, 11, "Metal").box(-3, 3, -3, -2, 11, 12, "Metal").pair(0, 2, -2, -1, 11, 12, "Lamp")
    return [b] + mounts(4.5, -4.5, True) + [spot("Seat", (0, 0, 7))]


def car_stealth():
    b = Vox("Body").box(-1, 1, 6, 9, 1, 2, "Night").box(-2, 2, 3, 6, 1, 2, "Night").box(-1, 1, 2, 5, 2, 3, "Night").box(-2, 2, -7, 3, 1, 3, "Night")
    b.pair(2, 3, -3, 3, 1, 3, "Night").pair(3, 4, -3, 1, 1, 2, "Night").pair(1, 2, 3, 6, 1, 2, "Paint").pair(3, 4, -2, 0, 1, 2, "Glow")
    cockpit(b, 3, 0, "Night").box(-1, 1, -5, -2, 3, 4, "Night").box(-1, 1, -7, -5, 3, 4, "Paint")
    b.pair(2, 3, -8, -5, 3, 5, "Night").pair(3, 4, -8, -6, 5, 7, "Night").pair(3, 4, -8, -6, 7, 8, "Paint")   # Two fins.
    b.box(-2, 2, -8, -7, 2, 3, "Glow").box(-2, 2, -8, -7, 1, 2, "Dark")
    return [b] + mounts(4.5, -4.5) + [spot("Seat", (0, 0, 3))]


def car_ducky():
    b = Vox("Body").box(-2, 2, -7, 6, 1, 3, "Trim").box(-3, 3, -6, 4, 3, 5, "Paint").box(-2, 2, -7, 5, 3, 4, "Paint").pair(3, 4, -4, 1, 3, 5, "Paint")
    b.box(-2, 2, 2, 6, 5, 9, "Paint").box(-1, 1, 3, 5, 9, 10, "Paint")                                 # Duck head.
    b.box(-2, 2, 6, 8, 6, 7, "Orange").box(-1, 1, 6, 7, 5, 6, "Red").pair(1, 2, 6, 7, 7, 8, "Eye").pair(2, 3, 4, 6, 7, 8, "White").pair(2, 3, 5, 6, 7, 8, "Eye")
    cockpit(b, 5, -2).box(-1, 1, -8, -6, 5, 6, "Paint").box(-1, 1, -9, -7, 6, 7, "Paint")
    return [b] + mounts(4.5, -4.5) + [spot("Seat", (0, -2, 5))]


# ------------------------------------------------------- Podium and toolbox ---

DIGITS = {1: [".#.", "##.", ".#.", ".#.", "###"], 2: ["###", "..#", "###", "#..", "###"], 3: ["###", "..#", ".##", "..#", "###"]}


def podium():
    """1st in the middle, 2nd on the viewer's left, 3rd on the right. Front = +Y."""
    p = Vox("Podium")
    for n, x, h, metal in ((1, -5, 12, "Gold"), (2, 5, 9, "Rim"), (3, -15, 7, "GoldDark")):
        p.box(x, x + 10, -4, 4, 0, h, "White").box(x, x + 10, -4, 4, h - 1, h, metal).box(x + 2, x + 8, 3, 4, h - 7, h - 1, metal)
        p.picture(DIGITS[n], {"#": "Dark"}, x + 3 if n != 1 else x + 3, 4, h - 1, True)
    return [p]


def toolbox():
    """The mystery toolbox. The Lid opens around its back edge. Front = +Y."""
    b = Vox("Box").box(-8, 8, -4, 5, 0, 7, "Red").box(-8, 8, -4, 5, 0, 1, "Dark").box(-8, 8, -4, 5, 6, 7, "Metal").box(-7, 7, -3, 4, 3, 7, None).box(-7, 7, -3, 4, 2, 3, "Dark")
    b.pair(4, 6, 5, 6, 5, 7, "Metal")
    b.picture(["###", "..#", ".##", "...", ".#."], {"#": "Yellow"}, -1, 5, 6, True)
    l = Vox("Lid", (0, -4, 7)).box(-8, 8, -4, 5, 7, 9, "Red").box(-7, 7, -3, 4, 9, 10, "Red").box(-8, 8, -4, 5, 7, 8, "Metal")
    l.pair(4, 6, 5, 6, 7, 8, "Metal").pair(3, 4, 0, 1, 10, 12, "Metal").box(-4, 4, 0, 1, 12, 13, "Dark")
    return [b, l]


MODELS = {}
for who in PEOPLE:
    MODELS["driver_" + who] = lambda who=who: seated(who)
    MODELS["stand_" + who] = lambda who=who: standing(who)
for style in TYRES:
    MODELS["wheel_" + style] = lambda style=style: [wheel(style)]
    MODELS["wheel_" + style + "_big"] = lambda style=style: [wheel(style, big=True)]
MODELS.update(extra_crown=crown, extra_headphones=headphones, extra_cape=cape, extra_crown_mini=crown_mini, extra_headphones_mini=headphones_mini, extra_cape_mini=cape_mini)
MODELS.update(car_formula=car_formula, car_hotrod=car_hotrod, car_muscle=car_muscle, car_exotic=car_exotic, car_icecream=car_icecream, car_monster=car_monster, car_stealth=car_stealth, car_ducky=car_ducky)
MODELS.update(podium=podium, toolbox=toolbox)
