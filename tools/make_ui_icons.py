"""Draws the cartoon icons for the buttons: art/ui/<name>.png
   pip install cairosvg, then  python tools/make_ui_icons.py

Every icon is made the same way, so they match: a thick dark outline around the
whole thing, thinner dark lines inside, colours that get darker at the bottom,
and a few white shines. The canvas is 128 x 128.
"""
import cairosvg, math, os

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "ui")
INK = "#33284f"
RED, ORANGE, YELLOW, GREEN, TEAL, BLUE, PURPLE, PINK = "#ff4b4b", "#ff8a2b", "#ffd23f", "#5fd13f", "#22cdbd", "#3f8cff", "#a45bff", "#ff6fae"
WHITE, CREAM, GRAY, DARK, BROWN, SKIN = "#ffffff", "#fff3d9", "#b9c3d6", "#5a5674", "#b8703a", "#ffd0a0"


def mix(c, k):
    v = [int(c[i:i + 2], 16) for i in (1, 3, 5)]
    v = [x + (255 - x) * k if k > 0 else x * (1 + k) for x in v]
    return "#%02x%02x%02x" % tuple(int(x) for x in v)


class Icon:
    def __init__(self):
        self.shapes, self.over = [], []

    def path(self, d, color, line=4.5, turn=None):
        self.shapes.append((d, color, line, turn))
        return self

    def rect(self, x, y, w, h, r, color, line=4.5, turn=None):
        r = min(r, w / 2, h / 2)
        return self.path(f"M{x + r} {y}h{w - 2 * r}a{r} {r} 0 0 1 {r} {r}v{h - 2 * r}a{r} {r} 0 0 1 {-r} {r}h{-(w - 2 * r)}a{r} {r} 0 0 1 {-r} {-r}v{-(h - 2 * r)}a{r} {r} 0 0 1 {r} {-r}z", color, line, turn)

    def oval(self, x, y, rx, ry, color, line=4.5, turn=None):
        return self.path(f"M{x - rx} {y}a{rx} {ry} 0 1 0 {2 * rx} 0a{rx} {ry} 0 1 0 {-2 * rx} 0z", color, line, turn)

    def poly(self, points, color, line=4.5, turn=None):
        return self.path("M" + "L".join(f"{x:.1f} {y:.1f}" for x, y in points) + "z", color, line, turn)

    def stroke(self, d, color, width):
        """A fat line with an outline."""
        self.shapes.append((d, color, -width, None))
        return self

    def shine(self, d, k=.6, width=0):
        self.over.append((d, k, width))
        return self

    def save(self, name):
        defs, back, front = "", "", ""
        for i, (d, c, line, turn) in enumerate(self.shapes):
            t = f' transform="rotate({turn[0]} {turn[1]} {turn[2]})"' if turn else ""
            if line < 0:
                back += f'<path d="{d}" fill="none" stroke="{INK}" stroke-width="{-line + 15}"{t}/>'
                front += f'<path d="{d}" fill="none" stroke="{INK}" stroke-width="{-line + 8}"{t}/><path d="{d}" fill="none" stroke="{c}" stroke-width="{-line}"{t}/>'
                continue
            defs += f'<linearGradient id="g{i}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{mix(c, .22)}"/><stop offset=".5" stop-color="{c}"/><stop offset="1" stop-color="{mix(c, -.2)}"/></linearGradient>'
            back += f'<path d="{d}" fill="{INK}" stroke="{INK}" stroke-width="14"{t}/>'
            front += f'<path d="{d}" fill="url(#g{i})" stroke="{INK}" stroke-width="{line}"{t}/>'
        for d, k, w in self.over:
            front += f'<path d="{d}" fill="none" stroke="#fff" stroke-opacity="{k}" stroke-width="{w}"/>' if w else f'<path d="{d}" fill="#fff" fill-opacity="{k}"/>'
        svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128" stroke-linejoin="round" stroke-linecap="round"><defs>{defs}</defs>{back}{front}</svg>'
        os.makedirs(OUT, exist_ok=True)
        cairosvg.svg2png(svg.encode(), write_to=os.path.join(OUT, name + ".png"), output_width=256, output_height=256)


def star(x, y, r, inner=.52, n=5, spin=-90):
    return [(x + math.cos(math.radians(spin + 180 * i / n)) * r * (1 if i % 2 == 0 else inner), y + math.sin(math.radians(spin + 180 * i / n)) * r * (1 if i % 2 == 0 else inner)) for i in range(2 * n)]


def a_coin(p, x, y, r, sign=True):
    p.oval(x, y, r, r, ORANGE).oval(x, y, r * .76, r * .76, YELLOW, 3)
    if sign:
        p.poly(star(x, y + r * .02, r * .48), ORANGE, 0)
    return p.shine(f"M{x - r * .6} {y - r * .1}A{r * .62} {r * .62} 0 0 1 {x - r * .05} {y - r * .62}", .85, r * .13)


BOLT = [(74, 10), (30, 70), (58, 72), (48, 118), (100, 50), (70, 49), (88, 10)]

# ---------------------------------------------------------------- Tabs, sides
def home():
    p = Icon().rect(26, 54, 76, 56, 8, CREAM).rect(84, 16, 16, 34, 4, RED).path("M64 14L12 62Q8 68 16 70L112 70Q120 68 116 62Z", PURPLE)
    p.path("M52 110V88a12 12 0 0 1 24 0V110z", ORANGE).oval(64, 53, 9, 9, "#8fdcff", 4)
    p.shine("M30 52L58 27", .55, 6).shine("M34 78V100", .7, 5); return p.shine("M72 97a2.5 2.5 0 1 0 .1 0z", .9)

def toolbox(RED=RED, YELLOW=YELLOW):
    p = Icon().stroke("M44 40V26Q44 18 52 18H76Q84 18 84 26V40", GRAY, 9).rect(12, 40, 104, 70, 12, RED).rect(12, 60, 104, 14, 2, mix(RED, -.25), 4)
    p.rect(26, 54, 16, 26, 4, YELLOW).rect(86, 54, 16, 26, 4, YELLOW)
    p.path("M53 72a11 11 0 1 1 16 10q-3 2-3 6h-9q0-8 6-12q2-2 0-4q-2 0-2 3z", WHITE, 3.5).oval(61.5, 97, 5.5, 5.5, WHITE, 3.5)
    return p.shine("M22 48H52", .6, 6)

def toolbox_rare(): return toolbox(BLUE, WHITE)
def toolbox_epic(): return toolbox(PURPLE, YELLOW)
def toolbox_gold(): return toolbox("#ffc021", WHITE)

def garage():
    p = Icon().path("M12 80Q10 66 24 62L36 58L46 38Q49 32 58 32H80Q88 32 92 39L102 58Q118 60 118 74V88Q118 94 112 94H18Q12 94 12 88z", RED)
    p.path("M46 58L54 43Q56 40 60 40H66V58z", "#8fdcff", 4).path("M73 40H79Q83 40 85 43L92 58H73z", "#8fdcff", 4)
    for x in (38, 92): p.oval(x, 92, 17, 17, DARK).oval(x, 92, 7, 7, WHITE, 3)
    p.rect(108, 66, 9, 12, 4, YELLOW, 3.5).rect(12, 72, 8, 10, 3, ORANGE, 3.5)
    return p.shine("M24 69L42 65", .7, 5).shine("M54 52L58 45", .8, 4).shine("M31 86a9 9 0 0 1 6-4", .6, 4)

def powerups():
    p = Icon().poly(star(64, 64, 56, .78, 10, -90), PURPLE).poly([(x * .82 + 11.5, y * .82 + 11.5) for x, y in BOLT], YELLOW)
    return p.shine("M66 28L48 54", .75, 5).shine("M22 44Q28 32 38 26", .5, 5)

def coins():
    p = Icon()
    for i in range(4): p.path(f"M64 {98 - i * 15}v10a26 10 0 0 0 52 0v-10z", ORANGE, 4).oval(90, 98 - i * 15, 26, 10, YELLOW, 4)
    return a_coin(p, 42, 76, 32)

def coin(): return a_coin(Icon(), 64, 64, 52)

def wrench():
    p = Icon()
    turn = (45, 64, 64)
    p.rect(52, 34, 24, 60, 6, BLUE, 4.5, turn)
    for y, k in ((28, -1), (100, 1)):
        p.path(f"M{64 - 30} {y - k * 10}Q{64 - 32} {y + k * 14} {64 - 18} {y + k * 22}L{64 - 12} {y + k * 6}H{64 + 12}L{64 + 18} {y + k * 22}Q{64 + 32} {y + k * 14} {64 + 30} {y - k * 10}Q64 {y - k * 24} {64 - 30} {y - k * 10}z", GRAY, 4.5, turn)
    return p.shine("M78 58L58 78", .6, 6).shine("M92 22Q100 24 104 30", .9, 5)

def ad():
    p = Icon().rect(10, 22, 108, 76, 16, DARK).rect(20, 32, 88, 56, 8, BLUE, 4).poly([(52, 42), (84, 60), (52, 78)], WHITE, 4).rect(40, 104, 48, 12, 6, GRAY)
    return p.shine("M28 46Q28 40 36 40", .7, 5)

def gift():
    p = Icon().rect(20, 54, 88, 58, 8, PINK).rect(12, 40, 104, 24, 7, PURPLE).rect(54, 40, 20, 72, 2, YELLOW)
    p.path("M62 40Q28 40 30 22Q34 8 50 18Q60 26 64 40z", YELLOW).path("M66 40Q100 40 98 22Q94 8 78 18Q68 26 64 40z", YELLOW).rect(54, 30, 20, 15, 6, ORANGE)
    return p.shine("M28 72V98", .6, 6).shine("M20 48H40", .5, 5).shine("M40 24Q44 21 48 24", .8, 4)

def friends():
    p = Icon()
    p.path("M66 112Q66 84 92 84Q118 84 118 112z", GREEN).path("M70 58a22 23 0 1 0 44 0a22 23 0 1 0 -44 0z", "#c98556").path("M68 56Q66 30 92 30Q118 30 116 56Q104 44 92 48Q78 52 68 56z", BROWN)
    p.path("M8 116Q8 86 42 86Q76 86 76 116z", BLUE).oval(42, 58, 28, 29, SKIN).path("M12 58Q8 22 42 22Q76 22 72 58Q58 44 42 46Q24 48 12 58z", RED).rect(8, 50, 34, 10, 5, WHITE, 4, (-8, 25, 55))
    for x, y in ((33, 66), (52, 66)): p.oval(x, y, 3.5, 6, INK, 0)
    for x, y in ((86, 64), (101, 64)): p.oval(x, y, 3, 5, INK, 0)
    return p.shine("M24 38Q30 30 40 30", .6, 6).shine("M34 77Q42 82 51 77", 0, 1)

def trophy():
    p = Icon().stroke("M34 28H18Q16 54 42 58", YELLOW, 8).stroke("M94 28H110Q112 54 86 58", YELLOW, 8)
    p.rect(54, 70, 20, 24, 2, ORANGE).rect(36, 92, 56, 20, 6, PURPLE).path("M32 14H96V40Q94 76 64 78Q34 76 32 40z", YELLOW).poly(star(64, 41, 19), WHITE, 3.5)
    return p.shine("M41 24V42Q42 54 48 61", .75, 6)

def gear():
    pts = []
    for i in range(8):
        a = 45 * i
        for da, r in ((-14, 40), (-10, 56), (10, 56), (14, 40)): pts.append((64 + math.cos(math.radians(a + da)) * r, 64 + math.sin(math.radians(a + da)) * r))
    return Icon().poly(pts, WHITE).oval(64, 64, 18, 18, DARK).shine("M34 52Q40 38 54 33", .9, 5)

def bag():
    p = Icon().path("M42 40Q8 70 14 98Q18 114 64 114Q110 114 114 98Q120 70 86 40z", BROWN).path("M42 40L32 18Q48 24 64 16Q80 24 96 18L86 40z", mix(BROWN, .15)).rect(38, 35, 52, 11, 5, RED)
    return a_coin(p, 64, 80, 23).shine("M27 82Q30 66 42 56", .5, 6)

def chest():
    p = Icon().path("M14 56Q14 18 40 18H88Q114 18 114 56z", BROWN)
    for x, y in ((36, 54), (92, 54), (64, 46), (50, 58), (78, 58)): p.oval(x, y, 14, 12, YELLOW, 4)
    p.rect(12, 62, 104, 48, 8, BROWN).rect(24, 62, 13, 48, 1, YELLOW, 4).rect(91, 62, 13, 48, 1, YELLOW, 4).rect(52, 56, 24, 28, 6, YELLOW).oval(64, 68, 4.5, 5, INK, 0)
    return p.shine("M34 28H64", .5, 6).shine("M44 74V94", .35, 5)

def noads():
    p = Icon().rect(20, 30, 88, 60, 10, BLUE).rect(48, 90, 32, 14, 3, GRAY).path("M54 44L80 60L54 76z", WHITE)
    return p.stroke("M24 104L104 20", RED, 13).shine("M30 42V60", .6, 5)

def double_coins():
    p = a_coin(a_coin(Icon(), 80, 46, 34), 46, 78, 36, False)
    return p.stroke("M35 70Q38 61 46 63Q54 68 47 76L36 88H57", WHITE, 7)

def private():
    p = Icon().stroke("M36 116V16", BROWN, 9)
    for i in range(3):
        for j in range(4): p.path(f"M{38 + j * 19} {18 + i * 18 + j * 1.5}h19v18h-19z", WHITE if (i + j) % 2 else DARK, 1)
    return p.shine("M34 24V60", .5, 3)

def challenges():
    p = Icon().oval(58, 70, 48, 48, RED).oval(58, 70, 35, 35, WHITE, 4).oval(58, 70, 22, 22, RED, 4).oval(58, 70, 8, 8, WHITE, 3)
    p.path("M84 44L86 24L104 8L106 22L120 24L104 42z", GREEN).stroke("M58 70L94 34", YELLOW, 6)
    return p.shine("M20 60Q26 40 42 32", .6, 6)

def xp(): return Icon().poly(star(64, 68, 58, .55), ORANGE).poly(star(64, 68, 34, .55), YELLOW, 0).shine("M58 28L50 48", .7, 6)
def check(): return Icon().stroke("M24 68L52 96L104 34", GREEN, 20).shine("M30 66L52 88", .5, 5)
def info(): return Icon().oval(64, 64, 54, 54, BLUE).rect(54, 54, 20, 46, 8, WHITE, 4).oval(64, 34, 11, 11, WHITE, 4).shine("M24 54Q28 34 44 26", .6, 7)

def cones():
    p = Icon().rect(12, 98, 104, 16, 6, ORANGE).path("M52 16Q64 8 76 16L98 98H30z", ORANGE).path("M44.500 44H83.500L89 65H39z", WHITE, 4)
    return p.shine("M54 24L50 36", .7, 6)

# ------------------------------------------------------------------ Power-ups
def turbo():
    p = Icon().stroke("M64 34V20H86", GRAY, 9).rect(36, 32, 56, 84, 20, RED).rect(36, 58, 56, 34, 1, WHITE, 4).poly([(x * .34 + 42, y * .34 + 53) for x, y in BOLT], ORANGE, 3)
    return p.shine("M47 42V52", .7, 7).shine("M47 98V104", .5, 7)

def rocket():
    p = Icon().path("M20 108Q22 84 44 78L52 88Q46 108 20 108z", YELLOW).path("M30 98Q32 88 44 84L48 88Q44 98 30 98z", ORANGE, 0).path("M44 52L20 60Q18 78 36 80z", RED).path("M76 84L68 108Q50 110 48 92z", RED)
    p.path("M108 20Q72 16 48 48Q36 64 34 80L48 94Q64 92 80 80Q112 56 108 20z", WHITE).path("M108 20Q94 18 80 24Q86 42 104 48Q110 34 108 20z", RED).oval(74, 54, 12, 12, "#6fd0ff")
    return p.shine("M52 58Q60 44 70 36", .9, 5).shine("M69 51Q70 47 74 47", .9, 3.5)

def shield():
    p = Icon().path("M64 10Q84 24 110 24Q114 88 64 118Q14 88 18 24Q44 24 64 10z", GRAY).path("M64 26Q80 36 97 37Q98 80 64 102Q30 80 31 37Q48 36 64 26z", BLUE).poly(star(64, 63, 24), YELLOW, 4)
    return p.shine("M39 45Q39 62 46 74", .65, 6)

def glove():
    p = Icon().rect(18, 82, 40, 32, 7, WHITE, 4.5, (32, 38, 98)).path("M36 84Q14 54 36 30Q62 6 94 20Q120 34 114 62Q110 90 82 96Q58 104 36 84z", RED).path("M34 60Q24 40 42 36Q58 36 64 52Q70 68 58 74Q42 76 34 60z", mix(RED, .12))
    return p.shine("M56 26Q74 18 90 28", .65, 8).shine("M40 48Q42 43 48 44", .6, 4)

def spill():
    p = Icon().path("M10 104Q8 90 30 92Q36 80 58 86Q84 78 92 92Q120 90 118 106Q112 118 64 118Q12 118 10 104z", "#4b4468").path("M92 58Q104 74 98 82Q90 88 84 80Q82 72 92 58z", "#4b4468")
    p.rect(26, 22, 44, 56, 6, RED, 4.5, (24, 48, 50)).path("M72 24L98 40L92 50L66 38z", GRAY)
    return p.shine("M42 34L34 56", .6, 6).shine("M28 102H52", .5, 5).shine("M34 14a1 1 0 1 0 .1 0z", 0)

def horn():
    p = Icon().stroke("M100 32Q116 26 118 16", YELLOW, 6).stroke("M108 58H122", YELLOW, 6).stroke("M102 86Q114 92 116 100", YELLOW, 6)
    p.oval(24, 76, 18, 20, RED).path("M36 66L84 22Q98 40 94 60Q94 82 88 102L42 88z", YELLOW).oval(88, 62, 13, 41, ORANGE, 4.5, (-6, 88, 62)).oval(90, 62, 6, 26, DARK, 3, (-6, 90, 62))
    return p.shine("M50 64L74 42", .7, 6).shine("M14 70Q16 62 22 62", .6, 5)

def spring():
    p = Icon()
    for i in range(4): p.path(f"M28 {86 - i * 17}Q64 {100 - i * 17} 100 {82 - i * 17}Q104 {92 - i * 17} 98 {96 - i * 17}Q64 {112 - i * 17} 30 {98 - i * 17}Q24 {92 - i * 17} 28 {86 - i * 17}z", YELLOW if i % 2 else ORANGE, 4)
    p.rect(18, 98, 92, 18, 7, RED).rect(18, 12, 92, 18, 7, GREEN)
    return p.shine("M28 18H60", .6, 5).shine("M28 104H50", .5, 5)

def magnet():
    p = Icon().path("M16 26H46V64Q46 82 64 82Q82 82 82 64V26H112V66Q110 112 64 112Q18 112 16 66z", RED).path("M16 18H46V44H16z", WHITE).path("M82 18H112V44H82z", WHITE)
    return p.shine("M26 54V68Q28 84 38 92", .6, 7).shine("M23 25V36", .9, 5)

def paint():
    p = Icon().path("M56 104L46 118H72L64 104z", mix(PURPLE, -.15)).path("M60 8Q100 8 104 50Q104 90 60 106Q16 90 16 50Q20 8 60 8z", PURPLE)
    p.path("M70 44Q82 34 92 46Q102 60 88 64Q90 80 78 78Q72 66 62 66Q54 52 70 44z", GREEN, 4).oval(48, 82, 9, 8, YELLOW, 4)
    return p.shine("M30 50Q32 28 50 22", .7, 8)

def drone():
    p = Icon().stroke("M26 32L50 46", GRAY, 8).stroke("M102 32L78 46", GRAY, 8).oval(26, 24, 22, 7, WHITE).oval(102, 24, 22, 7, WHITE).rect(32, 36, 64, 34, 14, DARK).oval(64, 53, 13, 13, RED).stroke("M64 72V84", GRAY, 6)
    p.path("M46 84H82L92 114H36z", ORANGE).rect(54, 78, 20, 10, 4, GRAY)
    return p.shine("M40 46Q42 42 48 42", .6, 5).shine("M59 49Q60 46 64 46", .9, 3.5).shine("M50 92L46 106", .6, 5)

def hook():
    p = Icon().stroke("M14 116Q30 96 44 84", BROWN, 9).path("M40 74L56 90L92 54L76 38z", GRAY).stroke("M82 40Q80 16 102 16", RED, 12).stroke("M90 48Q114 50 114 28", RED, 12).stroke("M76 52Q52 40 44 56", RED, 12).stroke("M78 54Q90 78 74 86", RED, 12).oval(82, 48, 13, 13, YELLOW)
    return p.shine("M50 76L64 62", .8, 5).shine("M76 44Q78 41 82 41", .9, 4)


if __name__ == "__main__":
    ALL = dict(home=home, toolbox=toolbox, garage=garage, powerups=powerups, coins=coins, coin=coin, wrench=wrench, ad=ad, gift=gift, friends=friends, trophy=trophy, gear=gear, bag=bag, chest=chest, noads=noads, double_coins=double_coins, private=private,
               toolbox_rare=toolbox_rare, toolbox_epic=toolbox_epic, toolbox_gold=toolbox_gold, challenges=challenges, xp=xp, check=check, info=info, cones=cones,
               turbo=turbo, rocket=rocket, shield=shield, glove=glove, spill=spill, horn=horn, spring=spring, magnet=magnet, paint=paint, drone=drone, hook=hook)
    for name, draw in ALL.items():
        draw().save(name)
