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
    # The back is what you see all race: a stripe, a strap, hair and a number.
    h.box(-4, 4, -4, -3, 7, 9, "Hair").box(-1, 1, -5, -4, 14, 17, "SuitTrim").box(-4, 4, -5, -4, 13, 14, "Dark").pair(4, 5, -5, 4, 13, 14, "Dark")
    h.picture(["####", "..##", ".##.", ".##."], {"#": "White"}, -2, -5, 13)
    return nose(eyes(h))


def head_chef():
    h = new_head("SkinTan").box(-4, 4, -4, 4, 15, 16, "White").box(-5, 5, -5, 5, 16, 18, "White")
    h.pair(4, 5, -1, 1, 9, 12, "SkinTan")
    h.pair(1, 3, 4, 5, 13, 14, "Hair").box(-3, 3, 4, 5, 8, 9, "Hair").box(-4, 4, -4, -3, 8, 12, "Hair").box(-3, 3, -5, -4, 9, 12, "Hair").box(-5, 5, -6, -5, 16, 17, "Red").box(-1, 1, -6, -5, 14, 17, "Red")
    return nose(eyes(h))


def head_viking():
    h = new_head("Skin").box(-4, 4, -4, 4, 13, 16, "Metal").box(-3, 3, -3, 3, 16, 17, "Metal")
    h.box(-5, 5, -5, 5, 13, 14, "Gold").box(-1, 1, -4, 5, 14, 16, "Gold")
    h.pair(4, 6, -1, 1, 14, 16, "White").pair(6, 7, -1, 1, 15, 18, "White")
    h.box(-4, 4, -4, -3, 7, 13, "Beard").box(-4, 4, -5, -4, 8, 13, "Beard").pair(2, 4, -5, -3, 5, 8, "Beard").pair(2, 4, -5, -3, 4, 5, "Gold").box(-1, 1, -5, -4, 14, 16, "Gold")   # Braids.
    h.box(-4, 4, 0, 5, 6, 8, "Beard").pair(3, 4, 0, 5, 8, 10, "Beard").box(-2, 2, 4, 5, 8, 9, "Beard").box(-3, 3, 1, 5, 5, 6, "Beard")
    return nose(eyes(h))


def head_froggy():
    h = new_head("Frog").box(-3, 3, 3, 4, 8, 13, "SkinDeep")                                        # Frog hood.
    h.box(-1, 1, -5, -4, 12, 14, "FrogLight").box(-3, -2, -5, -4, 10, 12, "FrogLight").box(1, 3, -5, -4, 9, 10, "FrogLight").box(2, 3, -5, -4, 13, 14, "FrogLight")   # Spots.
    h.box(-4, 4, 3, 4, 7, 8, "FrogLight").pair(1, 4, -1, 3, 15, 17, "Frog").pair(1, 4, 3, 4, 15, 17, "White").pair(1, 2, 3, 4, 15, 17, "Eye")
    return nose(eyes(h))


def head_robo():
    h = new_head("Mint").box(-3, 3, 3, 4, 8, 14, "Dark")
    h.pair(4, 5, -1, 1, 10, 12, "Metal").box(-1, 1, -1, 1, 15, 16, "Metal").box(-1, 1, -1, 1, 16, 18, "Red")
    return h.pair(1, 3, 4, 5, 10, 13, "Glow").box(-3, 3, -5, -4, 9, 14, "Metal").box(-2, 2, -6, -5, 12, 13, "Glow").box(-2, 0, -6, -5, 10, 11, "Red").box(1, 2, -6, -5, 10, 11, "Glow")


def head_astro():
    h = new_head("White").box(-3, 3, 3, 4, 8, 13, "SkinTan")                                        # Space helmet.
    h.box(-4, 4, 4, 5, 13, 14, "Orange").box(-4, 4, 4, 5, 7, 8, "Orange").pair(3, 4, 4, 5, 8, 13, "Orange")
    h.pair(4, 5, -2, 1, 9, 12, "Orange").box(-2, 2, -3, 1, 15, 16, "White")
    h.box(-4, 4, -5, -4, 13, 14, "Orange").box(-2, 2, -6, -4, 8, 12, "Metal").pair(0, 1, -7, -6, 9, 11, "Orange")   # Air pack.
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


# In the car: the same big head, with shoulders and hands on the wheel. The seat
# is where the shoulders start.

def seated(who):
    make_head, suit, trim, hands, shoes, ink, my, by = PEOPLE[who]
    t = Vox("Torso").box(-3, 3, -2, 2, -1, 2, suit).box(-1, 1, 1, 2, 0, 2, trim)
    t.pair(3, 4, -1, 2, 0, 2, suit).pair(2, 3, 2, 4, 0, 1, suit).pair(1, 2, 3, 4, 0, 1, hands)
    if who == "astro":
        t.box(-2, 2, -3, -2, 0, 2, "Metal")
    h = make_head()
    for part in standing(who):
        if part.name == "Happy":
            h.cells.update(part.cells)
    h.at = (0, 0, 2)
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


def cape_mini():
    """In the car it flies behind the driver."""
    p = Vox("Extra").box(-4, 4, -3, -2, 0, 2, "Purple").box(-3, 3, 2, 3, 1, 2, "Gold")
    return [p.pair(2, 5, -5, -3, 1, 2, "Purple").pair(3, 5, -8, -5, 0, 1, "Purple")]


# ------------------------------------------------------------------ Wheels ---
# 3 wide, and 5, 6 or 8 across. Corners cut off so they look round, and a rim
# that's sunk in one voxel.

WHEELS = ("classic", "slick", "offroad", "bouncy", "flame", "neon", "donut")
SIZES = (5, 6, 8)


def wheel_color(style, i, j, n, d, x):
    """Colour of one block. i, j = place in the circle, d = distance to the middle."""
    tread, hub, edge = d > n / 2 - 1.05, d < 1, x != 1
    turn = (i + j) % 2
    if style == "slick":
        return ("White" if edge and turn == 0 and n > 5 else "Tyre") if tread else ("White" if hub or j == n // 2 else "Red")
    if style == "offroad":
        return ("WoodDark" if turn == (x % 2) else "Tyre") if tread else ("Dark" if hub else "Orange")
    if style == "bouncy":
        return ("White" if (i < n / 2) == (j < n / 2) else "Pink") if tread else ("Yellow" if hub else "Teal")
    if style == "flame":
        return "Tyre" if tread and turn else "Orange" if tread else ("Red" if hub else "Yellow")
    if style == "neon":
        return ("Glow" if x == 1 else "Night") if tread else ("Glow" if hub or i == n // 2 else "Night")
    if style == "donut":
        if hub:
            return None
        return ("White", "Yellow", "Teal", "Pink", "Pink", "Pink")[(i * 7 + j * 5 + x * 3) % 6] if tread else "Dough"
    return "Tyre" if tread else ("Metal" if hub else "Dark" if j == n // 2 and i > n / 2 else "Rim")


def wheel(style, n, name="Wheel", at=(0, 0, 0)):
    p = Vox(name, (1.5, n / 2, n / 2))
    for i in range(n):
        for j in range(n):
            d = ((i + .5 - n / 2) ** 2 + (j + .5 - n / 2) ** 2) ** .5
            if d > n / 2 + .12:
                continue
            tread = d > n / 2 - 1.05
            for x in range(3):
                color = wheel_color(style, i, j, n, d, x)
                if color and (tread or x == 1 or d < 1):     # The rim is sunk in, the hub isn't.
                    p.cells[x, i, j] = color
    p.at = at
    return p


def wheels_on(front, rear, front_size=5, rear_size=6):
    """Normal wheels. They also mark where other wheels go. x = 4 to 7."""
    out = []
    for name, x, y, n in (("WheelFL", -5.5, front, front_size), ("WheelFR", 5.5, front, front_size), ("WheelRL", -5.5, rear, rear_size), ("WheelRR", 5.5, rear, rear_size)):
        out.append(wheel("classic", n, name, (x, y, n / 2)))
    return out


# -------------------------------------------------------------------- Cars ---
# 14 wide (almost a whole lane), 24 to 26 long, body 6 to 8 tall. The driver's
# head and shoulders stick out on top, so you always see who is driving.

def cockpit(b, z, y=0, rim="Dark"):
    """A hole for the driver with a rim, a steering wheel and a seat back."""
    b.box(-5, 5, y - 3, y + 4, z, z + 1, rim).box(-4, 4, y - 2, y + 4, z - 1, z + 1, None)
    b.box(-4, 4, y - 2, y + 4, z - 2, z - 1, "Dark").box(-1, 1, y + 4, y + 5, z, z + 1, "Dark")
    return b


def wheel_wells(b, front, rear, front_size=5, rear_size=6):
    """Cuts round-ish holes over the wheels, with a dark inside."""
    for y, n in ((front, front_size), (rear, rear_size)):
        y0, y1 = int(y - n / 2) - 1, int(y + n / 2) + 1
        b.pair(4, 8, y0, y1, 0, n, None).pair(4, 8, y0 + 1, y1 - 1, n, n + 1, None).pair(3, 4, y0, y1, 1, n, "Dark")
    return b


NUMBER = [".##.", "...#", ".##.", "...#", ".##."]


def car_formula():
    b = Vox("Body")
    # Long stepped nose.
    b.box(-1, 1, 9, 12, 2, 3, "Paint").box(-2, 2, 5, 9, 2, 4, "Paint").box(-3, 3, 2, 6, 2, 5, "Paint").box(-1, 1, 4, 9, 4, 5, "Trim").box(-1, 1, 9, 11, 3, 4, "Trim")
    b.box(-7, 7, -9, 10, 1, 2, "Dark").pair(4, 7, 4, 10, 1, 2, None).pair(5, 7, -10, -4, 1, 2, None)            # Floor.
    # Front wing in two layers with end plates.
    b.box(-7, 7, 11, 13, 1, 2, "Trim").box(-7, 7, 10, 11, 2, 3, "Paint").box(-1, 1, 10, 13, 1, 3, "Paint").pair(6, 7, 10, 13, 1, 4, "Paint")
    # Suspension arms.
    b.pair(2, 5, 6, 7, 3, 4, "Metal").pair(2, 5, 8, 9, 2, 3, "Metal").pair(2, 5, -8, -7, 3, 4, "Metal")
    # Side pods with air intakes.
    b.box(-4, 4, -5, 4, 2, 6, "Paint").pair(4, 7, -3, 3, 2, 5, "Paint").pair(4, 7, 2, 3, 2, 4, "Dark").pair(4, 6, -5, -3, 2, 4, "Paint").pair(4, 7, -3, 3, 4, 5, "PaintDark").pair(6, 7, -2, 2, 3, 4, "Trim")
    cockpit(b, 6).box(-3, 3, 3, 4, 6, 7, "Glass").pair(5, 6, 3, 4, 6, 7, "Paint")                                  # Little screen and mirrors.
    # Engine cover that steps down to the back.
    b.box(-3, 3, -5, -3, 2, 8, "Paint").box(-1, 1, -4, -3, 6, 8, "Dark").box(-2, 2, -9, -5, 2, 7, "Paint").box(-1, 1, -9, -5, 7, 8, "Trim").box(-2, 2, -11, -9, 2, 5, "PaintDark")
    b.pair(1, 2, -12, -11, 3, 4, "Metal").box(-1, 1, -12, -11, 2, 3, "TailLamp").pair(1, 4, -12, -11, 1, 2, "Dark")
    # Rear wing.
    b.pair(1, 2, -12, -10, 5, 8, "Dark").box(-6, 6, -13, -10, 8, 9, "Trim").box(-6, 6, -13, -12, 9, 10, "Paint").pair(6, 7, -13, -9, 6, 11, "Paint").pair(6, 7, -13, -9, 10, 11, "PaintDark")
    return [b] + wheels_on(7.5, -7) + [spot("Seat", (0, 0, 5))]


def car_hotrod():
    b = Vox("Body").box(-4, 4, -12, 10, 2, 3, "Dark").box(-3, 3, 3, 10, 2, 5, "Paint").box(-4, 4, -5, 4, 2, 6, "Paint").box(-4, 4, -5, 4, 2, 3, "PaintDark")
    b.box(-3, 3, 10, 11, 2, 8, "Rim").box(-2, 2, 11, 12, 3, 7, "Dark")                                             # Tall grille.
    for x in (-2, 0):
        b.box(x, x + 1, 11, 12, 3, 7, "Rim")
    b.pair(4, 6, 9, 11, 4, 6, "Rim").pair(4, 6, 11, 12, 4, 6, "Lamp").pair(3, 4, 9, 10, 4, 5, "Metal").box(-7, 7, 12, 13, 2, 3, "Rim").pair(2, 3, 11, 12, 2, 3, "Rim")
    b.box(-2, 2, 4, 9, 5, 7, "Metal").pair(2, 3, 4, 9, 6, 7, "Dark").box(-2, 2, 5, 8, 7, 8, "Rim").box(-1, 1, 5, 8, 8, 9, "Dark")   # Open V8.
    for y in (4, 6, 8):
        b.pair(3, 4, y, y + 1, 5, 6, "Rim")
    b.pair(4, 5, -4, 9, 3, 4, "Rim").pair(5, 6, -5, 0, 2, 3, "Rim")                                                # Side pipes.
    cockpit(b, 6, -1).box(-4, 4, 3, 4, 6, 7, "Glass").pair(4, 5, 3, 4, 6, 8, "Rim").box(-4, 4, 3, 4, 7, 8, "Rim")
    b.box(-4, 4, -12, -4, 3, 7, "Paint").box(-3, 3, -13, -12, 3, 6, "Paint").box(-3, 3, -11, -5, 7, 8, "Paint").pair(0, 1, -12, -4, 7, 8, "Trim").box(-1, 1, -12, -11, 7, 8, "Trim")
    b.pair(4, 7, -11, -4, 6, 7, "Paint").pair(4, 7, -12, -11, 4, 6, "Paint").pair(4, 7, -4, -3, 3, 6, "Paint").pair(6, 7, -11, -4, 6, 7, "Trim")
    b.pair(2, 4, -14, -13, 4, 5, "TailLamp").box(-6, 6, -14, -13, 2, 3, "Rim").box(-2, 2, -14, -13, 3, 5, "White")
    return [b] + wheels_on(6.5, -7.5) + [spot("Seat", (0, -1, 5))]


def car_muscle():
    b = Vox("Body").box(-7, 7, -12, 12, 2, 6, "Paint").box(-7, 7, -12, 12, 2, 3, "PaintDark").box(-6, 6, 4, 12, 6, 7, "Paint").box(-6, 6, -12, -5, 6, 7, "Paint")
    wheel_wells(b, 7.5, -7)
    b.pair(1, 2, 4, 12, 6, 7, "Trim").pair(1, 2, -12, -5, 6, 7, "Trim").box(-2, 2, 5, 8, 7, 8, "Dark").box(-1, 1, 5, 9, 7, 8, "PaintDark")   # Stripes and scoop.
    b.box(-6, 6, 12, 13, 3, 6, "Dark").pair(4, 6, 12, 13, 4, 6, "Lamp").box(-7, 7, 12, 14, 2, 3, "Rim").box(-1, 1, 13, 14, 4, 5, "Rim").pair(1, 2, 12, 13, 5, 6, "Rim")
    cockpit(b, 7).box(-5, 5, 4, 5, 7, 8, "Glass").pair(5, 6, 4, 5, 7, 9, "Rim").box(-5, 5, 4, 5, 8, 9, "Rim").pair(6, 7, 3, 4, 7, 8, "Paint")
    b.box(-5, 5, -5, -3, 7, 8, "Dark").pair(7, 8, 1, 2, 5, 6, "Rim").pair(6, 7, -3, -2, 3, 6, "PaintDark").pair(6, 7, 3, 4, 3, 6, "PaintDark")                                         # Door handles and lines.
    b.pair(6, 7, -3, 4, 1, 2, "Rim").box(-7, 7, -13, -12, 3, 6, "Dark").box(-7, 7, -14, -12, 2, 3, "Rim").box(-2, 2, -14, -13, 4, 5, "White")
    for x in (3, 5):
        b.pair(x, x + 1, -14, -13, 4, 6, "TailLamp")
    b.box(-7, 7, -13, -11, 8, 9, "Paint").pair(5, 6, -13, -11, 7, 8, "Dark").pair(1, 2, -13, -11, 8, 9, "Trim").pair(4, 5, -14, -13, 1, 2, "Metal")
    return [b] + wheels_on(7.5, -7) + [spot("Seat", (0, 0, 6))]


def car_exotic():
    b = Vox("Body").box(-7, 7, -12, 11, 2, 5, "Paint").box(-7, 7, -12, 12, 1, 2, "Dark").box(-7, 7, 9, 13, 2, 3, "Paint").box(-6, 6, 9, 11, 3, 4, "Paint").box(-7, 7, 9, 12, 4, 5, None).box(-7, 7, 11, 12, 3, 5, None)
    b.pair(4, 7, 4, 9, 5, 6, "Paint").box(-4, 4, 6, 9, 4, 5, None).box(-5, 5, 3, 6, 5, 6, "Paint").box(-7, 7, -12, -3, 5, 7, "Paint")
    wheel_wells(b, 6.5, -7)
    b.pair(4, 7, 4, 9, 5, 6, "Paint")
    b.pair(3, 7, 11, 13, 1, 2, "Dark").pair(3, 6, 10, 11, 3, 4, "Lamp").box(-2, 2, 12, 13, 2, 3, "Dark").box(-8, 8, 13, 14, 1, 2, "Dark").pair(1, 2, 6, 11, 4, 5, None)
    b.pair(2, 4, 6, 8, 4, 5, "Dark").box(-1, 1, 3, 9, 4, 6, "Trim").box(-1, 1, 9, 12, 3, 4, "Trim")
    cockpit(b, 6).box(-4, 4, 4, 5, 6, 7, "Glass").pair(5, 6, 3, 4, 6, 7, "Dark").pair(6, 8, 3, 4, 7, 8, "Paint")
    b.pair(6, 7, -4, -1, 3, 6, "Dark").pair(5, 7, -1, 3, 5, 6, "PaintDark").pair(6, 7, -1, 3, 2, 3, "Trim")                                  # Side intakes.
    b.box(-3, 3, -10, -4, 7, 8, "Dark")
    for y in (-9, -7, -5):
        b.box(-3, 3, y, y + 1, 7, 8, "PaintDark")                                                                 # Engine slats.
    b.box(-4, 4, -5, -3, 7, 8, "Paint")
    b.box(-6, 6, -13, -12, 4, 6, "Dark").pair(2, 6, -13, -12, 5, 6, "TailLamp").box(-2, 2, -13, -12, 3, 4, "Metal").pair(1, 6, -14, -12, 1, 3, "Dark")
    b.pair(4, 5, -13, -11, 7, 10, "Dark").box(-7, 7, -14, -10, 10, 11, "Paint").box(-7, 7, -14, -13, 11, 12, "Trim").pair(7, 8, -14, -10, 9, 13, "Dark")                  # Giant wing.
    return [b] + wheels_on(6.5, -7) + [spot("Seat", (0, 0, 5))]


def car_icecream():
    b = Vox("Body").box(-7, 7, -12, 11, 2, 7, "White").box(-7, 7, -12, 11, 2, 4, "Paint").box(-7, 7, -12, 12, 4, 5, "Trim").box(-6, 6, 11, 12, 2, 6, "White")
    wheel_wells(b, 7, -7)
    b.pair(4, 6, 12, 13, 4, 6, "Lamp").box(-3, 3, 12, 13, 3, 5, "Dark").box(-2, 2, 12, 13, 4, 5, "Rim").box(-7, 7, 12, 13, 2, 3, "Rim")
    cockpit(b, 7).box(-5, 5, 4, 5, 7, 8, "Glass").pair(5, 6, 4, 5, 7, 9, "White").box(-5, 5, 4, 5, 8, 9, "White")
    # Icing drips down the sides, with sprinkles.
    for i, y in enumerate(range(-12, 11)):
        drop = (2, 1, 1, 2, 3, 2, 1)[i % 7]
        b.pair(7, 8, y, y + 1, 7 - drop, 7, "Pink")
        if i % 3 == 1:
            b.pair(7, 8, y, y + 1, 6, 7, ("Yellow", "Teal", "White")[i % 9 // 3])
    b.box(-7, 7, -12, -3, 7, 8, "Pink").box(-7, 7, 5, 11, 7, 8, "Pink")
    for x, y, c in ((-5, 7, "Yellow"), (2, 9, "Teal"), (-1, 6, "White"), (4, 6, "Yellow"), (-3, 9, "White")):
        b.box(x, x + 1, y, y + 1, 7, 8, c)
    # Two big cones at the back corners. The driver looks out between them.
    for x, c in ((-7, "Pink"), (3, "Mint")):
        b.box(x + 1, x + 3, -11, -9, 8, 9, "Dough").box(x, x + 4, -12, -8, 9, 11, "Dough").box(x, x + 4, -12, -8, 11, 14, c).box(x + 1, x + 3, -11, -9, 14, 15, "White").box(x + 1, x + 2, -11, -10, 15, 16, "Red")
    b.box(-5, 5, -13, -12, 4, 7, "Glass").pair(5, 7, -13, -12, 3, 4, "TailLamp").box(-7, 7, -13, -12, 2, 3, "Rim")
    return [b] + wheels_on(7, -7, 5, 5) + [spot("Seat", (0, 0, 6))]


def car_monster():
    b = Vox("Body").box(-2, 2, -11, 11, 3, 5, "Dark").box(-4, 4, 6, 8, 3, 4, "Metal").box(-4, 4, -8, -6, 3, 4, "Metal")
    for y in (5, 9, -6, -10):
        b.pair(3, 4, y - 1, y, 4, 7, "Yellow")                                                                    # Springs.
    b.box(-4, 4, -12, 12, 5, 9, "Paint").box(-4, 4, -12, 12, 5, 6, "PaintDark").pair(4, 7, -2, 2, 5, 9, "Paint").pair(4, 7, -2, 2, 5, 6, "Rim").pair(6, 7, -1, 1, 7, 8, "Trim")
    b.pair(4, 7, 2, 12, 8, 9, "Paint").pair(4, 7, -12, -2, 8, 9, "Paint").pair(6, 7, 2, 12, 8, 9, "Trim").pair(6, 7, -12, -2, 8, 9, "Trim")          # Fenders.
    b.box(-3, 3, 5, 11, 9, 10, "Paint").box(-1, 1, 5, 11, 9, 10, "Trim").box(-1, 1, 6, 9, 10, 11, "Dark")
    b.box(-4, 4, 12, 13, 6, 9, "Dark").pair(2, 4, 12, 13, 7, 9, "Lamp").box(-1, 1, 12, 13, 7, 8, "Rim").box(-5, 5, 13, 14, 5, 6, "Rim").pair(3, 4, 12, 13, 5, 6, "Rim")
    cockpit(b, 9).pair(4, 5, 4, 5, 9, 11, "Rim").box(-4, 4, 4, 5, 9, 10, "Glass").box(-4, 4, 4, 5, 10, 11, "Rim")
    b.pair(5, 6, -4, -3, 9, 16, "Metal").pair(4, 7, -4, -2, 16, 17, "Lamp").pair(4, 7, -5, -4, 16, 17, "Dark").pair(5, 6, -7, -6, 9, 12, "Metal").pair(5, 6, -6, -4, 11, 12, "Metal")  # Roll bars and lamps.
    b.box(-3, 3, -11, -4, 8, 9, "Dark").box(-4, 4, -13, -12, 6, 9, "Paint").pair(2, 4, -14, -13, 7, 8, "TailLamp").box(-5, 5, -14, -13, 5, 6, "Rim").box(-1, 1, -14, -13, 6, 8, "White")
    return [b] + wheels_on(7, -7, 8, 8) + [spot("Seat", (0, 0, 8))]


def car_stealth():
    b = Vox("Body").box(-1, 1, 11, 14, 2, 3, "Night").box(-3, 3, 8, 12, 2, 4, "Night").box(-4, 4, 3, 10, 2, 5, "Night").box(-1, 1, 6, 12, 4, 5, "Paint")
    b.box(-7, 7, -11, 4, 2, 5, "Night").box(-6, 6, -11, 3, 5, 6, "Night").pair(4, 7, 4, 10, 5, 6, "Night").pair(4, 7, 9, 11, 4, 5, "Night")
    wheel_wells(b, 7, -7)
    b.pair(5, 7, 11, 12, 4, 5, "Glow").pair(3, 5, 9, 10, 4, 5, "Night").pair(7, 8, -2, 3, 3, 4, "Glow").pair(4, 7, -4, 3, 1, 2, "Dark").pair(6, 7, -3, 2, 4, 5, "Paint")
    cockpit(b, 6, 0, "Night").box(-4, 4, 4, 6, 6, 7, "Glass").box(-3, 3, 5, 7, 5, 6, "Night")
    b.box(-3, 3, -11, -3, 6, 8, "Night").box(-1, 1, -10, -4, 8, 9, "Paint").pair(3, 6, -11, -4, 6, 7, "Night").pair(3, 5, -4, -3, 6, 7, "Dark")
    for i in range(5):                                                                                             # Two swept fins.
        b.pair(6, 7, -10 - i, -6 - i, 6 + i, 7 + i, "Night" if i < 4 else "Paint")
    b.box(-4, 4, -13, -11, 3, 7, "Dark").pair(1, 4, -14, -13, 4, 6, "Glow").box(-6, 6, -12, -11, 2, 3, "Dark").pair(5, 7, -12, -11, 4, 5, "TailLamp")   # Jet engines.
    return [b] + wheels_on(7, -7) + [spot("Seat", (0, 0, 5))]


def car_ducky():
    b = Vox("Body").box(-4, 4, -11, 11, 2, 4, "Trim").box(-6, 6, -10, 9, 4, 8, "Paint").box(-5, 5, -11, 10, 4, 7, "Paint").box(-7, 7, -3, 3, 3, 7, "Paint")
    wheel_wells(b, 7, -7)
    b.pair(4, 7, 4, 10, 6, 7, "Paint").pair(4, 7, -11, -3, 6, 7, "Paint")
    b.pair(7, 8, -4, 2, 5, 8, "PaintDark").pair(7, 8, -6, -4, 6, 8, "PaintDark").pair(7, 8, -7, -6, 7, 8, "PaintDark")                               # Folded wings.
    # Duck head on the hood, low enough to look over.
    b.box(-4, 4, 5, 12, 7, 12, "Paint").box(-3, 3, 6, 11, 12, 13, "Paint").box(-3, 3, 12, 15, 8, 9, "Orange").box(-3, 3, 12, 14, 9, 10, "Orange").box(-2, 2, 12, 14, 7, 8, "Red")
    b.pair(2, 4, 12, 13, 10, 12, "White").pair(2, 3, 12, 13, 10, 12, "Eye").box(-1, 1, 7, 9, 13, 14, "Paint")
    cockpit(b, 8, -1, "Paint").box(-4, 4, -3, 4, 6, 7, "Dark")
    b.box(-3, 3, -13, -10, 7, 9, "Paint").box(-2, 2, -14, -12, 9, 10, "Paint").box(-1, 1, -15, -13, 10, 11, "Paint").pair(3, 5, -12, -11, 5, 6, "TailLamp").box(-5, 5, -12, -11, 3, 4, "Rim")
    return [b] + wheels_on(7, -7, 5, 5) + [spot("Seat", (0, -1, 7))]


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
for style in WHEELS:
    for size in SIZES:
        MODELS["wheel_%s_%d" % (style, size)] = lambda style=style, size=size: [wheel(style, size)]
MODELS.update(extra_crown=crown, extra_headphones=headphones, extra_cape=cape, extra_cape_mini=cape_mini)
MODELS.update(car_formula=car_formula, car_hotrod=car_hotrod, car_muscle=car_muscle, car_exotic=car_exotic, car_icecream=car_icecream, car_monster=car_monster, car_stealth=car_stealth, car_ducky=car_ducky)
MODELS.update(podium=podium, toolbox=toolbox)
