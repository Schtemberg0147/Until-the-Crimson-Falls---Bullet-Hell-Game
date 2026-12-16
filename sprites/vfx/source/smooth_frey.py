"""Frey's smooth HD-2D attack VFX (Prompt C): sword smears, bow shots, Starfall (F) and Convergence (E).

Writes vfx/attacks/frey/frey_*.png. Every effect points along +x (the sprite's rotation aims it) and sits on the cell
centre; Starfall spears fall straight down the screen. Run through build_smooth.sh.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from render_smooth_vfx import *

D = "attacks/frey"
EL = {  # mid band, deep (inner / cooling) tone, pale highlight next to the white core
    "fire": ("#ff6b2b", "#b3200c", "#ffd95a"),
    "ice": ("#5ce1ff", "#1d6fd1", "#dff9ff"),
    "wind": ("#6effb8", "#17996a", "#e6fff3"),
    "lightning": ("#ffe853", "#d98a14", "#fffbe0"),
}
NEUTRAL = ("#ffe299", "#c79a3e", "#fff6dc")
PLUM, GOLD, VIOLET = "#2a1030", "#ffd95a", "#b996ff"
ELEMENTS = list(EL)


# ---------- 1. LMB sword smears ----------
def smear_body(c, t, span=deg(150), r_in=44, r_out=100, skew=0.8, ink_op=0.85):
    a0, a1, head, tail, wid, fade = sweep(t, span)
    if head - tail < 0.05: return a0, a1, head, tail, fade
    r1 = r_out - (r_out - r_in) * wid
    arc(blade(c, fade), r1, r_out, tail, head, 0.0, 64, True, skew=skew)
    arc(haze(c, fade * 0.35, 0.3, t), r1 - 12, r_out + 3, tail, head, -1.0, 48, True, skew=skew)
    arc(ink(PLUM, ink_op * fade), r_out - 1, r_out + 4.5, tail + (head - tail) * 0.08, head, -2.0, 48, True, skew=0.6)
    return a0, a1, head, tail, fade


@fx(D, "frey_sword_smear_neutral", 256, 6)
def sword_neutral(t):
    smear_body(NEUTRAL, t, ink_op=0.6)


@fx(D, "frey_sword_smear_fire", 256, 6)
def sword_fire(t):
    c = EL["fire"]; a0, a1, head, tail, fade = smear_body(c, t)
    rng = rng_for("sword_fire")
    for i in range(7):                                   # fire wisps peeling off the edge
        age = passed(i, 7, t); a = a0 + (a1 - a0) * (i + 0.5) / 7
        if age <= 0 or age > 0.6: continue
        k = age / 0.6; r = 90 + 14 * k; ln = 40 * (1 - 0.5 * k)
        pts = [polar(r + 4 * j * k, a - j * ln / r / 3) for j in range(4)][::-1]
        line(soft(c, (1 - k) * 0.9, noise=0.3, t=t, core=c[2]), pts, 14 * (1 - 0.6 * k), COMET, 0.5)
    for i in range(14):                                  # embers
        age = passed(i % 7, 7, t) - rng.uniform(0, 0.1)
        a = a0 + (a1 - a0) * rng.random(); sp = rng.uniform(30, 55)
        if age <= 0: continue
        r = min(100 + sp * age * 1.6, 120)
        spark(c, *polar(r, a + 0.15 * age), a + 0.6, 7, 2.5, clamp01(1 - age / 0.7))


@fx(D, "frey_sword_smear_ice", 256, 6)
def sword_ice(t):
    c = EL["ice"]; a0, a1, head, tail, fade = smear_body(c, t)
    rng = rng_for("sword_ice")
    for i in range(6):                                   # crystalline mist trailing the cut
        age = passed(i, 6, t); a = a0 + (a1 - a0) * (i + 0.5) / 6
        if age <= 0: continue
        disc(haze(c, 0.4 * clamp01(1 - age / 0.8), 0.7, t), 10 + 16 * ease(age * 2), polar(80, a), -0.5)
    for i in range(9):                                   # shards flicked off the outer edge
        age = passed(i, 9, t) - 0.03; a = a0 + (a1 - a0) * (i + 0.5) / 9 + rng.uniform(-0.05, 0.05)
        if age <= 0: continue
        r = min(100 + 24 * ease(age * 2), 108); ln = rng.uniform(10, 16) * (1 - 0.4 * age)
        x, y = polar(r, a); d = a + deg(70)
        line(soft(c, clamp01(1 - age / 0.65)), [(x - cos(d) * ln / 2, y - sin(d) * ln / 2), (x + cos(d) * ln / 2, y + sin(d) * ln / 2)],
             5, DIAMOND, 1.0)


@fx(D, "frey_sword_smear_wind", 256, 6)
def sword_wind(t):
    c = EL["wind"]; span = deg(150)
    a0, a1, head, tail, wid, fade = sweep(t, span)
    if head - tail < 0.05: return
    r1 = 100 - 34 * wid
    arc(blade(c, fade * 0.8, 0.25, t), r1, 100, tail, head, 0.0, 64, True)                 # outer ribbon
    lag = (head - tail) * 0.18
    arc(blade(c, fade * 0.65, 0.25, t), r1 - 22 * wid, r1 - 8, tail, head - lag, -0.5, 64, True)   # inner ribbon
    for k, (r, w, op) in enumerate(((106, 2.0, 0.7), (112, 1.5, 0.45), (52, 2.0, 0.5), (44, 1.5, 0.35))):
        l0 = tail + (head - tail) * (0.15 + 0.1 * k); l1 = head - (head - tail) * (0.05 + 0.08 * k)
        if l1 > l0:                                      # aerodynamic streak lines
            arc(soft(c, fade * op, alpha=((0, 0), (0.4, 1), (1, 1))), r - w, r + w, l0, l1, 0.5, 40, True)


@fx(D, "frey_sword_smear_lightning", 256, 6)
def sword_lightning(t):
    c = EL["lightning"]; a0, a1, head, tail, fade = smear_body(c, t)
    if head - tail < 0.05: return
    rng = rng_for("sword_lightning", round(t * 100))    # new crackle every frame
    for k in range(3):                                   # plasma filaments riding the arc
        n = 12; r0 = rng.uniform(68, 96)
        pts = [polar(r0 + rng.uniform(-9, 9), tail + (head - tail) * i / n) for i in range(n + 1)]
        line(soft(c, fade), pts, 2.6, lambda u: 0.4 + 0.6 * u, 1.0, 2)
    for _ in range(3):                                   # forks off the edge
        a = rng.uniform(tail, head); x, y = polar(98, a)
        bolt(rng, c, (x, y), polar(rng.uniform(14, 20), a + rng.uniform(-0.6, 0.6), (x, y)), 2.0, fade, 4, 4, 0)
    spark(c, *polar(104, head), head + deg(90), 12, 3, fade)


@fx(D, "frey_sword_heavy_cleave", 256, 6)
def sword_heavy(t):
    c = ("#ffd95a", "#c98a1c", "#fffbe8")
    a0, a1, head, tail, fade = smear_body(c, t, deg(200), 34, 112, skew=0.55, ink_op=0.9)
    if head - tail > 0.05:                               # second, wider afterimage band
        arc(blade(c, fade * 0.45, 0.3, t), 30, 70, tail, tail + (head - tail) * 0.8, -0.8, 56, True, skew=0.5)
        rng = rng_for("heavy")
        for i in range(10):
            age = passed(i, 10, t); a = a0 + (a1 - a0) * (i + 0.5) / 10
            if age > 0: spark(c, *polar(min(114, 106 + 30 * age), a), a + 1.2, 8, 2.5, clamp01(1 - age / 0.6))


@fx(D, "frey_wind_crescent_wave", 256, 6, loop=True)
def wind_wave(t):
    c = EL["wind"]; cx = -40
    arc(blade(c, 0.85, 0.35, t), 58, 84, deg(-68), deg(68), 0.0, 64, True, (cx, 0))
    arc(blade(c, 0.6, 0.35, t + 0.5), 46, 60, deg(-52), deg(52), -0.5, 64, True, (cx - 4, 0))
    arc(haze(c, 0.3, 0.4, t), 40, 90, deg(-72), deg(72), -1.0, 48, True, (cx, 0))
    for k in range(6):                                   # streaks blowing back off the wave
        ph = (t + k / 6) % 1; y = (-48 + 19 * k) * (0.9 if k % 2 else 1)
        x = 30 - 130 * ph; ln = 40 + 10 * (k % 3)
        line(soft(c, math.sin(math.pi * ph) * 0.6), [(max(x - ln, -114), y), (x, y)], 2.2, COMET, 0.5)


# ---------- 2. RMB bow shots and detonations ----------
@fx(D, "frey_arrow_streak", 256, 4, loop=True)
def arrow_streak(t):
    c = NEUTRAL
    line(haze(c, 0.35, 0.3, t), [(-110, 0), (64, 0)], 26, COMET, -1.0)
    line(soft(c), [(-116, 0), (66, 0)], 9, COMET, 0.0)
    line(soft(c), [(52, 0), (88, 0)], 11, DIAMOND, 1.0)                           # bright arrowhead
    for k in range(5):
        ph = (t + k / 5) % 1; x = 40 - 150 * ph; y = (-1) ** k * (5 + 4 * (k % 3))
        twinkle(c, x, y, 5 * (1 - ph) + 2, math.sin(math.pi * ph), ph * tau / 4, 0.5)


@fx(D, "frey_arrow_charged_beam", 256, 6, loop=True)
def arrow_beam(t):
    c = ("#ffd95a", "#c98a1c", "#fff6dc")
    line(haze(c, 0.4, 0.4, t), [(-118, 0), (84, 0)], 50, COMET, -1.5)
    line(soft(c), [(-118, 0), (84, 0)], 16, COMET, 0.0)
    for s in (0, 0.5):                                   # spiralling light wraps
        pts = [(x, 15 * sin(tau * (x / 55 - t + s)) * (0.4 + 0.6 * (x + 110) / 190)) for x in range(-110, 80, 6)]
        line(soft(c, 0.75), pts, 3.0, lambda u: 0.3 + 0.7 * u, 0.5 if s else -0.5, 1)
    line(soft(c), [(70, 0), (104, 0)], 14, DIAMOND, 1.0)
    for k in range(4):                                   # rotating lance flare
        a = tau * (k / 4 + t / 4) + deg(45)
        line(soft(c, 0.9), [(84, 0), polar(26 if k % 2 else 18, a, (84, 0))], 5, SPIKE, 1.2)
    disc(soft(c, 0.9, "inner"), 12, (84, 0), 1.5)


def fireball(t, R, c, rng, embers=16, reach=118, smoke_on=True):
    """Volumetric plasma burst: white core -> gold -> orange plasma, then a smoke ring and flying embers."""
    g = ease(t / 0.55); cool = clamp01((t - 0.25) / 0.75)
    outer = R * (0.45 + 0.55 * g)
    disc(haze((c[0], c[1], c[2]), (1 - cool ** 2) * 0.9, 0.55, t), outer * 1.08, z=-1.0)
    for i in range(7):                                   # lumpy plasma lobes rolling outwards
        a = tau * i / 7 + rng.uniform(-0.3, 0.3); d = outer * rng.uniform(0.3, 0.5) * (0.6 + 0.4 * g)
        disc(haze((mixhex(c[2], c[0], cool), mixhex(c[0], c[1], cool)), (1 - cool) * 0.9, 0.5, t + i / 7),
             outer * rng.uniform(0.45, 0.6), polar(d, a), 0.1 * i - 0.5)
    disc(soft((mixhex(c[0], c[1], cool), c[1], c[2]), (1 - cool) * 0.95, "inner", 0.35, t + 0.3), outer * 0.7, z=0.3)
    disc(soft((mixhex(c[2], c[0], cool), c[0], "#ffffff"), (1 - cool) ** 1.5, "inner", 0.3, t + 0.6), outer * 0.55 * (1 - 0.5 * cool), z=0.5)
    if t < 0.3: disc(soft((c[2], c[2], "#ffffff"), 1 - t / 0.3, "inner"), R * 0.35 * (1 - t), z=1.0)
    if smoke_on:
        ring(smoke(clamp01(t * 4) * (1 - cool ** 2) * 0.9, t), outer + 4 + 16 * t, 20 + 12 * t, z=-2.0)
    for i in range(embers):
        a = tau * i / embers + rng.uniform(-0.2, 0.2); sp = rng.uniform(0.6, 1.0)
        r = min(18 + (reach - 18) * ease(t * 1.1) * sp, reach)
        spark(c, *polar(r, a), a, 6 + 10 * (1 - t), 2.8, clamp01(1.2 - t), 1.5)


@fx(D, "frey_fire_explosion", 256, 8)
def fire_explosion(t):
    fireball(t, 68, EL["fire"], rng_for("fire_explosion"), reach=112)


@fx(D, "frey_ice_shatter_ring", 256, 7)
def ice_shatter(t):
    c = EL["ice"]; g = ease(t / 0.8); fade = 1 - clamp01((t - 0.55) / 0.45)
    if t < 0.35: disc(soft(c, 1 - t / 0.35, "inner"), 34 * (1 - t), z=1.0)
    disc(haze(c, 0.35 * fade, 0.7, t), 22 + 70 * g, z=-1.0)
    ring(soft(c, fade), 20 + 86 * g, 12 * (1 - t) + 3, z=0.0)
    rng = rng_for("ice_shatter")
    for i in range(10):                                  # crystal flares flung out
        a = tau * i / 10 + rng.uniform(-0.12, 0.12); r = min(16 + 90 * ease(t / 0.7) * rng.uniform(0.85, 1.0), 104)
        ln = rng.uniform(20, 28) * (1 - 0.5 * t)
        line(soft(c, fade), [polar(r - ln / 2, a), polar(r + ln / 2, a)], 8, DIAMOND, 1.0)


@fx(D, "frey_ice_frost_patch", 256, 6, loop=True)
def ice_patch(t):
    c = EL["ice"]
    disc(haze(c, 0.45, 0.65, t), 96, z=-1.0)
    ring(soft(c, 0.5, noise=0.5, t=t), 94, 7, z=0.0)
    rng = rng_for("ice_patch")
    for i in range(9):                                   # frozen glints that twinkle in turn
        a = rng.uniform(0, tau); r = rng.uniform(10, 82); ph = (t + i / 9) % 1
        twinkle(c, *polar(r, a), 4 + 5 * math.sin(math.pi * ph), math.sin(math.pi * ph), deg(15) * i, 1.0)


@fx(D, "frey_wind_gale_lance", 256, 5, loop=True)
def gale_lance(t):
    c = EL["wind"]
    line(haze(c, 0.3, 0.4, t), [(-112, 0), (72, 0)], 34, COMET, -1.0)
    line(soft(c), [(-112, 0), (76, 0)], 8, COMET, 0.0)
    for s in (0, 1 / 3, 2 / 3):                          # spiral wrap tightening to the tip
        pts = [(x, (4 + 16 * (76 - x) / 188) * sin(tau * (x / 48 + t + s))) for x in range(-110, 77, 5)]
        line(soft(c, 0.7), pts, 2.6, lambda u: 0.3 + 0.7 * u, 0.5, 1)
    for k in range(4):
        ph = (t + k / 4) % 1; x = 30 - 130 * ph; y = (-1) ** k * (16 + 6 * k)
        line(soft(c, math.sin(math.pi * ph) * 0.55), [(max(x - 36, -114), y), (x, y)], 2.0, COMET, 0.3)


@fx(D, "frey_lightning_arc_burst", 256, 7)
def lightning_burst(t):
    c = EL["lightning"]; fade = 1 - clamp01((t - 0.5) / 0.5)
    rng = rng_for("lightning_burst", round(t * 100))
    disc(soft(c, 1 - t, "inner"), 10 + 34 * (1 - t) ** 2, z=1.5)
    ring(soft(c, fade * 0.8), 24 + 86 * ease(t), 7 * (1 - t) + 2, z=0.0)
    reach = 30 + 76 * ease(min(1.0, t * 2.2))
    for i in range(8):                                   # branching star
        a = tau * i / 8 + rng.uniform(-0.15, 0.15)
        bolt(rng, c, (0, 0), polar(reach * rng.uniform(0.8, 1.0), a), 4.0 * (1 - 0.5 * t), fade, 7, 9, 1, 1.0)
    for i in range(12):
        a = rng.uniform(0, tau); r = min(20 + 90 * ease(t) * rng.uniform(0.7, 1.0), 112)
        spark(c, *polar(r, a), a, 9, 2.2, fade, 2.0)


# ---------- 3. F: Starfall ----------
def starfall_zone(e, t):
    c = EL[e]; rng = rng_for("zone", e)
    disc(haze(c, 0.38, 0.5, t), 212, z=-2.0)
    ring(soft(c, 0.95), 212, 7, z=0.0)
    ring(soft(c, 0.7, core=c[2]), 172, 3, z=0.0)
    for i in range(12):                                  # rune ring, one rune-step per loop
        a = tau * (i / 12 + t / 12); x, y = polar(192, a)
        line(soft(c, 0.9, core=c[2]), [polar(10, a + math.pi, (x, y)), polar(10, a, (x, y))], 6, DIAMOND, 0.5)
        line(soft(c, 0.75, core=c[2]), [polar(6, a + deg(90), (x, y)), polar(6, a - deg(90), (x, y))], 3, EVEN, 0.5)
    rot = -tau * t / 5                                   # starlight pentagram, the other way round
    pts = [polar(150, rot + deg(90) + tau * 2 * k / 5) for k in range(6)]
    line(soft(c, 0.65, core=c[2]), pts, 3.5, EVEN, 0.2, 2)
    for i in range(8):
        ph = (t + i / 8) % 1; a = rng.uniform(0, tau); r = rng.uniform(30, 140)
        twinkle(c, *polar(r, a), 4 + 6 * math.sin(math.pi * ph), math.sin(math.pi * ph), 0, 1.0)
    if e == "fire":                                      # flame tongues licking off the rim
        for i in range(10):
            a = tau * i / 10 + 0.2; ln = 16 + 10 * math.sin(tau * (t + i * 0.37))
            line(soft(c, 0.8, noise=0.3, t=t), [polar(208, a), polar(208 + ln, a + 0.04)], 10, SPIKE, 0.8)
    elif e == "ice":                                     # frost crystals around the rim
        for i in range(8):
            a = tau * i / 8 + 0.2; ln = 20 + 4 * math.sin(tau * (t + i / 8))
            line(soft(c, 0.85), [polar(200, a), polar(200 + ln, a)], 9, DIAMOND, 0.8)
    elif e == "wind":                                    # inward swirl arms
        for k in range(3):
            a0 = tau * (k / 3 - t / 3)
            pts = [polar(205 - 165 * j / 16, a0 + 2.2 * j / 16) for j in range(17)]
            line(soft(c, 0.7, noise=0.3, t=t, core=c[2]), pts, 11, lambda u: 1 - 0.7 * u, 0.6, 1)
    else:                                                # crackles chasing round the rim
        r2 = rng_for("zone_bolt", round(t * 100))
        for k in range(4):
            a = tau * (k / 4 + t / 4); pts = [polar(212 + r2.uniform(-10, 10), a + 0.5 * j / 6) for j in range(7)]
            line(soft(c, 0.9), pts, 3.0, DIAMOND, 1.0, 2)


def starfall_spear(e, t):
    c = EL[e]; fall = ease(t / 0.75) if t < 0.75 else 1.0
    head = 96 - 152 * (t / 0.75) ** 1.6 if t < 0.75 else -56
    if t < 0.8:
        top = min(head + 150, 112)
        line(haze(c, 0.4, 0.3, t), [(0, top), (0, head)], 34, COMET, -1.0)
        line(soft(c), [(0, top), (0, head)], 12, COMET, 0.0)
        line(soft(c), [(0, head + 18), (0, head - 14)], 15, DIAMOND, 1.0)
    if t > 0.6:                                          # touch-down flash
        k = clamp01((t - 0.6) / 0.4)
        ring(soft(c, 1 - k), 12 + 34 * k, 6 * (1 - k) + 2, (0, -56), 0.5)
        twinkle(c, 0, -56, 22 * (1 - k) + 6, 1 - k ** 2, 0, 1.5)


def starfall_finale(e, t):
    c = EL[e]; rng = rng_for("finale", e)
    fade = 1 - clamp01((t - 0.55) / 0.45)
    if e == "fire":                                      # cinder blast
        fireball(t, 170, c, rng, 30, 236)
        for i in range(18):
            a = rng.uniform(0, tau); r = min(30 + 190 * ease(t) * rng.uniform(0.5, 1.0), 232)
            disc(soft(c, clamp01(1.1 - t), "inner"), 3.5, polar(r, a), 2.0)
    elif e == "ice":                                     # three frost patches erupting
        if t < 0.3: disc(soft(c, 1 - t / 0.3, "inner"), 60 * (1 - t), z=1.0)
        for p in range(3):
            cx, cy = polar(118, deg(90) + tau * p / 3); g = ease((t - 0.08 * p) / 0.5)
            if g <= 0: continue
            disc(haze(c, 0.45 * fade, 0.65, t + p / 3), 72 * g, (cx, cy), -1.0)
            ring(soft(c, fade * 0.8), 72 * g, 6, (cx, cy), 0.0)
            for k in range(6):
                a = deg(90) + tau * k / 6 + p; ln = 46 * g * (0.7 + 0.3 * (k % 2))
                line(soft(c, fade), [(cx, cy), polar(ln, a, (cx, cy))], 15 * g, DIAMOND, 1.0)
    elif e == "wind":                                    # six-way gale
        for k in range(6):
            d = deg(90) + tau * k / 6; dist = 50 + 150 * ease(t / 0.85)
            cx, cy = polar(dist - 70, d)
            arc(blade(c, fade, 0.3, t), 46, 76, d - deg(55), d + deg(55), 0.0, 40, True, (cx, cy))
        for k in range(3):
            a0 = tau * k / 3 + t * 2
            pts = [polar(20 + 120 * j / 12 * ease(t * 2), a0 + 1.8 * j / 12) for j in range(13)]
            line(soft(c, (1 - t) * 0.7, noise=0.3, t=t), pts, 12, SPIKE, -0.5, 1)
    else:                                                # arc-stun shockwave
        r2 = rng_for("finale_bolt", round(t * 100)); R = 30 + 186 * ease(t)
        disc(soft(c, 1 - t, "inner"), 20 + 60 * (1 - t) ** 2, z=1.5)
        ring(soft(c, fade), R, 12 * (1 - t) + 4, z=0.0)
        disc(haze(c, 0.25 * fade, 0.6, t), R, z=-1.0)
        for k in range(12):                              # crackle riding the ring
            a = tau * k / 12 + r2.uniform(0, 0.3)
            pts = [polar(R + r2.uniform(-12, 12), a + 0.35 * j / 4) for j in range(5)]
            line(soft(c, fade), pts, 3.0, DIAMOND, 1.0, 2)
        if t < 0.5:
            for k in range(6):
                bolt(r2, c, (0, 0), polar(R * 0.9, tau * k / 6 + r2.uniform(-0.2, 0.2)), 4.5, 1 - t * 2, 8, 14, 1, 0.5)


for _e in ELEMENTS:
    fx(D, f"frey_starfall_zone_{_e}", 512, 8, loop=True)(lambda t, e=_e: starfall_zone(e, t))
    fx(D, f"frey_starfall_spear_{_e}", 256, 6)(lambda t, e=_e: starfall_spear(e, t))
    fx(D, f"frey_starfall_finale_{_e}", 512, 8)(lambda t, e=_e: starfall_finale(e, t))


# ---------- 4. E: Elemental Convergence ----------
GOLD_C, VIOLET_C = ("#ffd95a", "#c98a1c", "#fff6dc"), ("#b996ff", "#6a4bd1", "#efe6ff")


def sigil(e, x, y, s, fade):
    c = EL[e]
    disc(haze(c, 0.5 * fade, 0.3), 26 * s, (x, y), -0.5)
    disc(soft(c, fade, "inner"), 12 * s, (x, y), 0.0)
    m = soft((c[2], c[0], "#ffffff"), fade)
    if e == "fire":
        line(m, [(x, y - 9 * s), (x, y + 13 * s)], 9 * s, SPIKE, 1.0)
    elif e == "ice":
        for k in range(3):
            a = deg(90) + k * tau / 6
            line(m, [polar(11 * s, a + math.pi, (x, y)), polar(11 * s, a, (x, y))], 2.5 * s, EVEN, 1.0)
    elif e == "wind":
        line(m, [polar(10 * s * (1 - j / 10), deg(40) * j, (x, y)) for j in range(11)], 3 * s, SPIKE, 1.0, 1)
    else:
        line(m, [(x - 4 * s, y + 11 * s), (x + 3 * s, y + 2 * s), (x - 3 * s, y - 2 * s), (x + 4 * s, y - 11 * s)], 3 * s, EVEN, 1.0, 1)


@fx(D, "frey_convergence_aura_loop", 512, 8, loop=True)
def convergence_aura(t):
    disc(haze(VIOLET_C, 0.14, 0.5, t), 200, z=-2.0)
    ring(haze(GOLD_C, 0.35, 0.3, t), 150, 26, z=-1.0)
    ring(soft(GOLD_C, 1.0), 150, 8, z=0.0)
    ring(soft(VIOLET_C, 0.95), 186, 6, z=0.0)
    for i in range(16):                                  # gold dashes turning one way...
        a = tau * (i / 16 + t / 16); ring(soft(GOLD_C, 0.8), 162, 4, z=0.3, a0=a, a1=a + deg(12), n=8)
    for i in range(12):                                  # ...violet dashes the other
        a = tau * (i / 12 - t / 12); ring(soft(VIOLET_C, 0.75), 198, 4, z=0.3, a0=a, a1=a + deg(16), n=8)
    for i, e in enumerate(("fire", "lightning", "ice", "wind")):
        bob = math.sin(tau * (t + i / 4)); x, y = polar(210, deg(45) + tau * i / 4)
        sigil(e, x, y + 4 * bob, 1.45 + 0.1 * bob, 0.85 + 0.15 * bob)


@fx(D, "frey_convergence_nova", 512, 8)
def convergence_nova(t):
    R = 40 + 190 * ease(t); fade = 1 - clamp01((t - 0.5) / 0.5); w = 20 * (1 - t) + 4
    if t < 0.4: disc(soft(GOLD_C, 1 - t / 0.4, "inner"), 90 * (1 - t), z=1.5)
    for i, e in enumerate(("fire", "lightning", "ice", "wind")):   # prismatic band
        a = tau * i / 4 - deg(55); ring(soft(EL[e], fade), R, w, z=0.1 * i, a0=a, a1=a + deg(110), n=36)
    ring(soft(("#ffffff", "#ffffff", "#ffffff"), fade * 0.8), R - w * 0.6, 2.5, z=1.0)
    ring(soft(VIOLET_C, fade * 0.7), R * 0.72, 6 * (1 - t) + 2, z=0.5)
    disc(haze(VIOLET_C, 0.25 * fade, 0.6, t), R * 0.95, z=-1.0)
    rng = rng_for("nova")
    for i in range(20):
        a = rng.uniform(0, tau); r = min(R * rng.uniform(0.6, 1.05), 236)
        twinkle(EL[ELEMENTS[i % 4]], *polar(r, a), 5 * fade + 1, fade, a, 1.5)


@fx(D, "frey_convergence_prismatic_wave", 256, 6, loop=True)
def prismatic_wave(t):
    c = ("#f4f0ff", "#cfc4ff", "#ffffff")                # pale on purpose: modulate tints it per element
    arc(blade(c, 0.9, 0.3, t), 58, 86, deg(-70), deg(70), 0.0, 64, True, (-40, 0))
    arc(blade(c, 0.55, 0.3, t + 0.5), 44, 58, deg(-55), deg(55), -0.5, 64, True, (-44, 0))
    arc(haze(c, 0.3, 0.4, t), 40, 92, deg(-74), deg(74), -1.0, 48, True, (-40, 0))
    for k in range(5):
        ph = (t + k / 5) % 1; a = deg(-50 + 25 * k)
        twinkle(c, *polar(84 - 70 * ph, a, (-40, 0)), 4 + 3 * (1 - ph), math.sin(math.pi * ph), ph, 1.0)


def convergence_orb(e, t):
    c = EL[e]
    line(haze(c, 0.45, 0.4, t), [(-110, 0), (40, 0)], 40, COMET, -1.0)
    line(soft(c, 0.9), [(-104, 0), (40, 0)], 16, COMET, 0.0)
    for s in (-1, 1):                                    # wavering side tails
        pts = [(x, s * (6 + 4 * sin(tau * (x / 60 + t)))) for x in range(-90, 41, 10)]
        line(soft(c, 0.55), pts, 3, COMET, 0.3, 2)
    disc(haze(c, 0.55, 0.2, t), 34, (40, 0), 0.5)
    disc(soft(c, 1.0, "inner"), 16 + 1.5 * sin(tau * t), (40, 0), 1.0)
    for k in range(3):
        ph = (t + k / 3) % 1
        twinkle(c, 20 - 110 * ph, (-1) ** k * 12, 4 * (1 - ph) + 2, math.sin(math.pi * ph), 0, 1.2)


def ult_strike(e, t):
    c = EL[e]; rng = rng_for("strike", e)
    if t < 0.5:                                          # telegraph ring closing in
        k = t / 0.5; r = 104 - 72 * k
        disc(haze(c, 0.12 + 0.2 * k, 0.4, t), r, z=-1.0)
        ring(soft(c, 0.6 + 0.4 * k, core=c[2]), r, 5, z=0.0)
        for i in range(4):
            a = deg(45) + tau * i / 4
            line(soft(c, 0.8), [polar(r + 6, a), polar(r - 10, a)], 4, SPIKE, 0.5)
        return
    k = (t - 0.5) / 0.5; fade = 1 - clamp01((k - 0.4) / 0.6)
    if k < 0.35: disc(soft(c, 1 - k / 0.35, "inner"), 46, z=2.0)
    ring(soft(c, fade), 30 + 74 * ease(k), 10 * (1 - k) + 3, z=0.0)
    top = 40 + 72 * ease(k * 2); w = 34 * (1 - 0.5 * k)
    pillar = lambda u: (1 - 0.6 * u) * min(1.0, (1 - u) * 5)   # tapers to a point at the top
    line(haze(c, 0.5 * fade, 0.4, t), [(0, -24), (0, top)], w * 2.0, pillar, -0.5)
    line(soft(c, fade), [(0, -24), (0, top)], w, pillar, 0.5)
    if e == "fire":
        for i in range(6):
            x = rng.uniform(-24, 24); h = rng.uniform(26, 50) * ease(k * 2)
            line(soft(c, fade, noise=0.3, t=t), [(x, -20), (x * 1.2, -20 + h)], 10, SPIKE, 1.0)
    elif e == "ice":
        for i in range(6):
            a = deg(20 + 28 * i); ln = 40 * ease(k * 2.5)
            line(soft(c, fade), [(0, -24), polar(ln, a, (0, -24))], 12, DIAMOND, 1.0)
    elif e == "wind":
        pts = [(18 * sin(tau * (j / 8 + t)), -24 + (top + 24) * j / 16) for j in range(17)]
        line(soft(c, fade * 0.8), pts, 4, EVEN, 1.0, 1)
    else:
        r2 = rng_for("strike_bolt", round(t * 100))
        bolt(r2, c, (0, top), (0, -24), 5, fade, 8, 10, 2, 1.2)


for _e in ELEMENTS:
    fx(D, f"frey_convergence_orbs_{_e}", 256, 4, loop=True)(lambda t, e=_e: convergence_orb(e, t))
    fx(D, f"frey_convergence_ult_strike_{_e}", 256, 8)(lambda t, e=_e: ult_strike(e, t))


assert len(FX) == 37, len(FX)
main()
