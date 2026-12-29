"""Writes the game's little sound effects into ../audio (standard library only).
Run:  python tools/make_sounds.py"""
import math, os, random, struct, wave

RATE = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")
random.seed(7)


def save(name, seconds, fn, volume=0.8):
    n = int(RATE * seconds)
    s = [fn(i / RATE, i / n) for i in range(n)]
    peak = max(abs(x) for x in s) or 1
    fade = int(RATE * 0.006)
    s = [x / peak * volume * min(1, (n - i) / fade, i / 40) for i, x in enumerate(s)]
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(x * 32767)) for x in s))


def tone(freq_at):
    """Oscillator with changing pitch: call with (t, k); returns the phase."""
    st = {"p": 0.0}
    def step(t, k):
        st["p"] += freq_at(t, k) / RATE
        return st["p"]
    return step


def tri(p): return 4 * abs((p % 1) - 0.5) - 1
def sine(p): return math.sin(math.tau * p)
def soft_square(p): return math.tanh(3 * sine(p))


def noise_band():
    """Noise through a sweepable band-pass filter."""
    st = [0.0, 0.0]
    def step(freq, damp=0.35):
        f = 2 * math.sin(math.pi * freq / RATE)
        high = random.uniform(-1, 1) - st[0] - damp * st[1]
        st[1] += f * high
        st[0] += f * st[1]
        return st[1]
    return step


nb = noise_band()
save("whoosh", 0.20, lambda t, k: nb(700 + 2600 * math.sin(math.pi * k)) * math.sin(math.pi * k) ** 1.5, 0.45)

ph = tone(lambda t, k: 190 + 420 * k + 60 * math.sin(math.tau * 17 * t) * (1 - k))
save("boing", 0.38, lambda t, k: (tri(ph(t, k)) + 0.3 * sine(ph(t, k) * 2)) * (1 - k) ** 1.4, 0.6)

ph2 = tone(lambda t, k: 120 + 330 * math.exp(-t * 16) + 25 * math.sin(math.tau * 24 * t))
nb2 = noise_band()
save("bonk", 0.30, lambda t, k: sine(ph2(t, k)) * math.exp(-t * 11) + 0.6 * nb2(1500) * math.exp(-t * 70), 0.85)

ph3 = tone(lambda t, k: 260 * 2 ** (2.0 * k))
nb3 = noise_band()
save("boost", 0.55, lambda t, k: (0.6 * soft_square(ph3(t, k)) + 0.5 * tri(ph3(t, k) * 1.5) + 0.5 * nb3(1200 + 3500 * k)) * (1 - k) ** 0.8, 0.5)

nb4 = noise_band()
ph4 = tone(lambda t, k: 210 - 130 * k)
save("splat", 0.32, lambda t, k: nb4(300 + 900 * (1 - k), 0.5) * math.exp(-t * 11) + 0.5 * sine(ph4(t, k)) * math.exp(-t * 14), 0.7)

nb5 = noise_band()
ph5 = tone(lambda t, k: 48 + 110 * math.exp(-t * 14))
save("slam", 0.42, lambda t, k: sine(ph5(t, k)) * math.exp(-t * 7) + 0.4 * nb5(500) * math.exp(-t * 18), 0.9)

save("beep", 0.16, lambda t, k: (soft_square(523 * t) + 0.4 * sine(1046 * t)) * (1 - k) ** 0.6, 0.45)

def honk(t, k):
    on = 1.0 if t < 0.13 or t > 0.19 else 0.0
    wob = 1 + 0.012 * math.sin(math.tau * 7 * t)
    return on * (soft_square(349 * wob * t) + 0.9 * soft_square(440 * wob * t)) * (1 - k ** 4)
save("honk", 0.62, honk, 0.6)

NOTES = [(0.00, 523), (0.13, 659), (0.26, 784), (0.39, 1047), (0.62, 784), (0.75, 1047)]
def fanfare(t, k):
    out = 0
    for i, (start, f) in enumerate(NOTES):
        length = 0.9 if i == len(NOTES) - 1 else 0.2
        u = t - start
        if 0 <= u < length:
            env = min(1, u * 80) * (1 - u / length) ** 0.7
            for m, a in ((1, 1), (1.26 if i in (3, 5) else 0.5, .5), (0.75, .35)):
                out += a * env * (soft_square(f * m * u) * .5 + tri(f * m * u))
    return out
save("fanfare", 1.65, fanfare, 0.6)

def pickup(t, k):
    f = [784, 988, 1319][min(2, int(t / 0.07))]
    return (tri(f * t) + 0.4 * sine(f * 2 * t)) * (1 - k) ** 0.8
save("pickup", 0.32, pickup, 0.5)

ph6 = tone(lambda t, k: 300 + 500 * math.sin(math.pi * k) + 90 * math.sin(math.tau * 28 * t))
save("launch", 0.36, lambda t, k: tri(ph6(t, k)) * (1 - k), 0.55)

nb6 = noise_band()
ph7 = tone(lambda t, k: 90 + 260 * k)
save("rocket", 1.1, lambda t, k: (nb6(400 + 2600 * k) + 0.5 * soft_square(ph7(t, k))) * min(1, t * 8) * (1 - k) ** 0.6, 0.6)

def mega(t, k):
    wob = 1 + 0.02 * math.sin(math.tau * 9 * t)
    return sum(soft_square(f * wob * t) for f in (175, 220, 277, 349)) * (1 - k ** 3) * min(1, t * 30)
save("megahonk", 0.95, mega, 0.7)

save("ting", 0.45, lambda t, k: sum(sine(f * t) * math.exp(-t * d) for f, d in ((1480, 8), (2217, 11), (3700, 16))), 0.5)

nb7 = noise_band()
save("smash", 0.34, lambda t, k: nb7(900 + 600 * math.sin(t * 90), 0.6) * math.exp(-t * 10) + 0.6 * sine(150 * t) * math.exp(-t * 22), 0.75)

save("coin", 0.22, lambda t, k: (tri((1319 if t < 0.05 else 1760) * t) + 0.3 * sine(3520 * t)) * (1 - k) ** 1.6, 0.4)

def perfect(t, k):
    f = [1047, 1568, 2093][min(2, int(t / 0.045))]
    return (tri(f * t) + 0.5 * sine(f * 1.5 * t)) * (1 - k)
save("perfect", 0.3, perfect, 0.5)

save("warn", 0.13, lambda t, k: (soft_square(880 * t) + 0.5 * soft_square(1175 * t)) * (1 - k) ** 0.5, 0.4)

ph8 = tone(lambda t, k: 300 - 90 * k)
save("horn_pass", 0.7, lambda t, k: (soft_square(ph8(t, k)) + 0.8 * soft_square(ph8(t, k) * 1.26)) * math.sin(math.pi * min(1, k * 1.1)) ** 0.7, 0.45)

save("tick", 0.09, lambda t, k: (sine(1047 * t) + 0.5 * sine(2094 * t)) * (1 - k) ** 1.5, 0.35)
save("lock", 0.16, lambda t, k: tri((988 if t < 0.05 else 1480) * t) * (1 - k), 0.35)

nb8 = noise_band()
save("wind", 0.6, lambda t, k: nb8(500 + 2400 * math.sin(math.pi * k)) * math.sin(math.pi * k), 0.5)
def womp(t, k):  # Wah, wah, wah, waaaah.
    n = min(3, int(t / 0.3))
    f, local = (311, 294, 277, 247)[n], t - n * 0.3
    long = 0.9 if n == 3 else 0.3
    f *= 1 + (0.02 * math.sin(math.tau * 6 * local) if n == 3 else 0)
    mouth = 0.35 + 0.65 * math.sin(math.pi * min(1, local / long * 1.15 + 0.1))
    return (soft_square(f * t) * mouth + 0.5 * tri(f * t)) * max(0, 1 - local / long) ** 0.45
save("womp", 1.8, womp, 0.5)

# Police: weeee-oooo, weeee-oooo. Plays again and again while they're close.
ph9 = tone(lambda t, k: 760 + 330 * math.sin(math.tau * 2 * k - math.pi / 2))
save("siren", 1.1, lambda t, k: (soft_square(ph9(t, k)) + 0.4 * sine(ph9(t, k) * 2)) * min(1, k * 12, (1 - k) * 12), 0.4)
nb9 = noise_band()
save("screech", 0.5, lambda t, k: (nb9(2300 + 500 * math.sin(40 * t), 0.08) + 0.3 * soft_square((1500 - 500 * k) * t)) * (1 - k) ** 0.7 * min(1, k * 15), 0.5)

# The jail door: a heavy clank that rings on.
nb10 = noise_band()
save("clang", 1.3, lambda t, k: sum(a * sine(f * t) * math.exp(-t * d) for f, a, d in ((196, .9, 7), (523, .8, 4.5), (817, .6, 4), (1391, .45, 5), (2210, .3, 8))) + 1.2 * nb10(900) * math.exp(-t * 45), 0.75)
print("ok")
