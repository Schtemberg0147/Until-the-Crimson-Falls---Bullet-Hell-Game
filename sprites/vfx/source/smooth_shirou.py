"""Shirou's smooth HD-2D alchemist VFX (Prompt E): spear smears, formula deployables (RMB), Catalyst Concoction (F),
Grand Transmutation Circle (E).

Writes vfx/attacks/shirou/shirou_*.png. Palette lock: acid emerald, solar flare gold, shrapnel amber-brass, ward teal,
warm white core, dark slate ink. Every effect points along +x and sits on the cell centre; the tether tiles left/right.
Run through build_smooth.sh.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from render_smooth_vfx import *

D = "attacks/shirou"
CORE, INK = "#fffbe8", "#18241e"
ACID = ("#6be85a", "#1f8a3a", "#c8ffb0", CORE)           # mid, deep, pale, core
FLARE = ("#ffd24c", "#d0861a", "#fff1b0", CORE)
SHRAP = ("#e0a85c", "#8a5524", "#ffe0b0", CORE)
WARD = ("#4ce8b4", "#178a6e", "#c4fff0", CORE)
GILD = ("#6be85a", "#1f7a3a", "#ffd24c", CORE)           # emerald body, gilded edge
GLASS = ("#e8f4ee", "#7fa898", "#ffffff", CORE)
WAKE = ("#fff1c8", "#c8b07a", CORE, CORE)                # near white: modulate tints it per formula
ACID_FUME, BRASS_SMOKE = ("#1d3a22", "#3f6a3c"), ("#3a2c20", "#6a5440")


# ---------- layered pieces ----------
def needles(c, n, r0, r1, t, rng, z=1.5):
    """Metallic needle flashes flying out radially, each a gleaming streak."""
    for i in range(n):
        a = tau * i / n + rng.uniform(-0.12, 0.12); sp = rng.uniform(0.7, 1.0)
        r = min(r0 + (r1 - r0) * ease(t * 1.15) * sp, r1)
        x, y = polar(r, a); ln = (22 + 16 * sp) * (1 - 0.5 * t)
        line(soft(SHRAP, clamp01(1.2 - t)), [polar(ln, a + math.pi, (x, y)), (x, y)], 3.2, COMET, z)
        twinkle(SHRAP, x, y, 5 * (1 - t) + 2, clamp01(1.1 - t), a, z + 0.2)


def telegraph(c, k, r0=104, r1=34):
    r = r0 - (r0 - r1) * k
    disc(haze(c, 0.12 + 0.2 * k, 0.4, k), r, z=-1.0)
    band(c, r, 4, 0.6 + 0.4 * k)
    ring(ink(INK, 0.7, 0), r + 5, 2, z=-0.8)
    for i in range(6):
        a = deg(30) + tau * i / 6; glyph(c, *polar(r + 12, a), 0.8, i % 4, 0.5 + 0.5 * k, a, 0.8)


def flask(cx, cy, ang, s, liquid, fade=1.0, z=0.0):
    """Round alchemical flask: glass body, neck and cork, glowing liquid inside, a glass highlight."""
    up = (cos(ang), sin(ang)); nx, ny = cx + up[0] * 20 * s, cy + up[1] * 20 * s
    disc(haze(liquid, 0.55 * fade, 0.3), 34 * s, (cx, cy), z - 1.0)
    disc(glow([(0, GLASS[1]), (1, GLASS[0])], alpha=[(0, 0.5), (1, 0.15)], fade=fade, boost=0), 21 * s, (cx, cy), z - 0.3)
    disc(soft(liquid, fade, "inner", 0.35, ang), 18 * s, (cx - up[0] * 3 * s, cy - up[1] * 3 * s), z)
    ring(soft(GLASS, 0.85 * fade, core=GLASS[0], boost=0.4), 21 * s, 2.2 * s, (cx, cy), z + 0.3, n=40)
    line(soft(GLASS, 0.7 * fade, core=GLASS[0], boost=0.4), [(nx - up[0] * 2 * s, ny - up[1] * 2 * s), (nx + up[0] * 12 * s, ny + up[1] * 12 * s)],
         11 * s, EVEN, z + 0.2, 2)
    line(glow([(0, SHRAP[1]), (1, "#8a5a30")], alpha=[(0, 1), (1, 1)], fade=fade, boost=0), [(nx + up[0] * 11 * s, ny + up[1] * 11 * s),
         (nx + up[0] * 18 * s, ny + up[1] * 18 * s)], 9 * s, EVEN, z + 0.4, 1)                     # cork
    arc(soft(GLASS, 0.9 * fade), 13 * s, 17 * s, ang + deg(30), ang + deg(110), z + 0.5, 20, True, (cx, cy))


# ---------- 1. LMB spear smears ----------
@fx(D, "shirou_spear_thrust", 256, 5)
def spear_thrust(t):
    tip = -10 + 122 * ease(t / 0.5); fade = 1 - clamp01((t - 0.5) / 0.5) ** 1.3
    tail = max(tip - 170 * (1 - 0.4 * t), -118)
    line(ink(INK, 0.7 * fade, 0.4), [(tail, -3), (tip - 8, -3)], 6, COMET, -1.5)
    stroke(GILD, [(tail, 0), (tip, 0)], 12 * (1 - 0.4 * t), fade, 0.0, COMET)
    line(soft(GILD, fade), [(tip - 20, 0), (min(tip + 10, 118), 0)], 11, DIAMOND, 1.0)
    for k in range(3):                                   # wind cones peeling off the tip
        x = tip - 26 - 30 * k - 30 * t; r = 14 + 9 * k + 18 * t
        if x - r > -118:
            arc(soft(SHRAP, fade * (0.85 - 0.2 * k), alpha=((0, 0), (0.5, 1), (1, 1))), r - 2.5, r + 1.5,
                math.pi - deg(50), math.pi + deg(50), 0.5, 32, True, (x + r, 0))
    for k in range(4):
        y = (-1) ** k * (10 + 7 * k); x0 = tip - 40 - 20 * k
        line(soft(ACID, fade * 0.5), [(max(x0 - 50, -116), y), (x0, y)], 2, COMET, 0.3)


@fx(D, "shirou_spear_heavy_sweep", 256, 6)
def spear_sweep(t):
    a0, a1, head, tail, wid, fade = sweep(t, deg(190))
    if head - tail < 0.05: return
    r1 = 110 - 64 * wid
    arc(haze(GILD, 0.35 * fade, 0.3, t), r1 - 14, 113, tail, head, -1.5, 56, True, skew=0.6)
    arc(blade(GILD, fade, 0.15, t), r1, 108, tail, head, 0.0, 72, True, skew=0.6)
    arc(soft(FLARE, fade, alpha=((0, 0), (0.5, 1), (1, 1))), 106, 110, tail + (head - tail) * 0.05, head, 0.5, 64, True, skew=0.5)
    arc(ink(INK, 0.9 * fade), r1 - 5, r1 + 1, tail + (head - tail) * 0.08, head, -1.0, 56, True, skew=0.6)
    rng = rng_for("spear_sweep")
    for i in range(10):
        age = passed(i, 10, t); a = a0 + (a1 - a0) * (i + 0.5) / 10
        if age > 0: spark(FLARE, *polar(min(112 + 26 * age, 118), a), a + 1.1, 8, 2.4, clamp01(1 - age / 0.6), 1.5)


# ---------- 2. RMB formula deployables ----------
@fx(D, "shirou_flask_arc_trail", 256, 5, loop=True)
def flask_trail(t):
    line(haze(WAKE, 0.35, 0.4, t), [(-112, 0), (40, 0)], 30, COMET, -1.0)
    for s in (0, 0.5):                                   # twisting translucent ribbon
        pts = [(x, 9 * sin(tau * (x / 70 - t + s)) * (0.3 + 0.7 * (x + 110) / 150)) for x in range(-110, 41, 6)]
        line(soft(WAKE, 0.75, core=WAKE[0]), pts, 7, COMET, 0.3 if s else -0.3, 1)
    line(soft(WAKE, 0.9), [(-100, 0), (40, 0)], 3, COMET, 0.6)
    for k in range(5):
        ph = (t + k / 5) % 1
        twinkle(WAKE, 30 - 130 * ph, (-1) ** k * (6 + 3 * (k % 3)), 4 * (1 - ph) + 2, sin(math.pi * ph), ph, 1.0)


@fx(D, "shirou_acid_pool_loop", 256, 8, loop=True)
def acid_pool(t):
    cy = -12
    disc(haze(ACID, 0.5, 0.6, t), 96, (0, cy), -2.0)
    band(ACID, 94, 6, 0.95, 0.0, (0, cy), t=t)
    band(ACID, 70, 2.5, 0.6, 0.0, (0, cy))
    for i in range(10):                                  # etched glyphs crawling round the rim
        a = tau * (i / 10 + t / 10); glyph(ACID, *polar(82, a, (0, cy)), 0.75, i % 4, 0.75, a, 0.5)
    rng = rng_for("acid_pool")
    for i in range(7):                                   # bubbles swelling and popping in turn
        ph = (t + i / 7) % 1; x, y = polar(rng.uniform(0, 58), rng.uniform(0, tau), (0, cy))
        if ph < 0.75:
            r = 3 + 8 * ph / 0.75; ring(soft(ACID, 0.9, core=ACID[2]), r, 1.8, (x, y), 1.0, n=24)
            disc(soft(ACID, 0.6, "inner"), r * 0.35, (x - r * 0.35, y + r * 0.35), 1.2, 12)
        else:
            k = (ph - 0.75) / 0.25
            for j in range(5):
                spark(ACID, *polar(10 + 8 * k, tau * j / 5, (x, y)), tau * j / 5, 5, 2, 1 - k, 1.2)
    for i in range(5):                                   # toxic vapour wisps rising
        ph = (t + i / 5) % 1; x0 = -60 + 30 * i; y0 = cy + 10 + 60 * ph
        pts = [(x0 + 8 * sin(tau * (j / 6 + ph + i * 0.3)), y0 + j * 7) for j in range(7)]
        line(haze(ACID, 0.55 * sin(math.pi * ph), 0.4, t), pts, 14 * (0.6 + 0.4 * ph), lambda u: 1 - 0.7 * u, 1.5, 1)


@fx(D, "shirou_flare_detonate", 256, 8)
def flare_detonate(t):
    burst(FLARE, t, 72, rng_for("flare_det"), 10)


@fx(D, "shirou_flare_lantern_loop", 256, 8, loop=True)
def flare_lantern(t):
    pulse = 0.5 + 0.5 * cos(tau * t)
    disc(haze(FLARE, 0.25 + 0.1 * pulse, 0.4, t), 100, z=-2.5)
    band(FLARE, 88 + 4 * pulse, 2.5, 0.45 + 0.2 * pulse, -1.0)
    disc(haze(FLARE, 0.6, 0.2, t), 54 + 6 * pulse, z=-1.0)
    for i in range(8):                                   # slow-turning sun rays: one ray-step per loop
        a = tau * (i / 8 + t / 8); L = 70 if i % 2 == 0 else 50
        line(soft(FLARE, 0.55 + 0.25 * pulse, core=FLARE[2]), [polar(18, a), polar(L, a)], 8, SPIKE, 0.0)
    disc(soft(FLARE, 1.0, "inner"), 22 + 3 * pulse, z=1.0)
    twinkle(FLARE, 0, 0, 34 + 6 * pulse, 0.7, tau * t / 4, 1.5)


@fx(D, "shirou_shrapnel_burst", 256, 7)
def shrapnel_burst(t):
    rng = rng_for("shrap_burst"); fade = 1 - clamp01((t - 0.5) / 0.5)
    puffs(BRASS_SMOKE, t, 7, 62, rng, 0.75 * fade)
    if t < 0.3: disc(soft(SHRAP, 1 - t / 0.3, "inner"), 44 * (1 - t), z=2.0)
    disc(haze(SHRAP, 0.5 * fade, 0.5, t), 30 + 50 * ease(t), z=-0.5)
    band(SHRAP, 24 + 80 * ease(t), 9 * (1 - t) + 2, fade, 0.5)
    needles(SHRAP, 12, 14, 110, t, rng)


@fx(D, "shirou_shrapnel_needle", 256, 4, loop=True)
def shrapnel_needle(t):
    line(haze(SHRAP, 0.35, 0.3, t), [(-108, 0), (60, 0)], 18, COMET, -1.0)
    line(soft(SHRAP, 0.8, core=SHRAP[2]), [(-110, 0), (60, 0)], 4, COMET, 0.0)
    line(soft(("#cfd6dc", "#6a6f78", "#ffffff", CORE), 1.0, core="#ffffff"), [(20, 0), (90, 0)], 6, lambda u: (1 - u) ** 0.4 * min(1, u * 8), 0.5)
    gx = 26 + 60 * t                                     # gleam sliding down the needle
    twinkle(SHRAP, gx, 0, 9, 0.9, tau * t / 4, 1.0)
    for k in range(4):
        ph = (t + k / 4) % 1; x = 40 - 130 * ph; y = (-1) ** k * (8 + 5 * k)
        line(soft(SHRAP, sin(math.pi * ph) * 0.5), [(max(x - 30, -116), y), (x, y)], 1.6, COMET, 0.3)


def ward_seal(t, R, fade=1.0, spin=1.0):
    disc(haze(WARD, 0.3 * fade, 0.5, t), R, z=-2.0)
    band(WARD, R, 6, fade, 0.0, t=t)
    band(FLARE, R * 0.78, 3, fade * 0.85, 0.1)
    for i in range(12):                                  # rune ring
        a = tau * (i / 12 + spin * t / 12); glyph(WARD, *polar(R * 0.89, a), R / 100, i % 4, 0.85 * fade, a, 0.5)
    triangle(FLARE, R * 0.66, spin * tau * t / 3, 0.8 * fade, 0.3, 3.5)     # hexagram, its halves turning apart
    triangle(WARD, R * 0.66, math.pi - spin * tau * t / 3, 0.8 * fade, 0.2, 3.5)
    disc(soft(WARD, 0.7 * fade, "inner"), R * 0.12, z=1.0)


@fx(D, "shirou_ward_seal_loop", 256, 8, loop=True)
def ward_seal_loop(t):
    ward_seal(t, 100)


@fx(D, "shirou_ward_bolt", 256, 4, loop=True)
def ward_bolt(t):
    line(haze(WARD, 0.45, 0.4, t), [(-104, 0), (40, 0)], 32, COMET, -1.0)
    line(soft(WARD, 0.9), [(-98, 0), (40, 0)], 10, COMET, 0.0)
    pts = [(x, 8 * sin(tau * (x / 44 - t)) * (x + 100) / 140) for x in range(-96, 41, 6)]
    line(soft(FLARE, 0.8, core=FLARE[2]), pts, 2.6, COMET, 0.4, 1)
    disc(haze(WARD, 0.55, 0.2, t), 28, (40, 0), 0.5)
    disc(soft(WARD, 1.0, "inner"), 12, (40, 0), 1.0)
    ring(soft(FLARE, 0.85, core=FLARE[2]), 19, 2, (40, 0), 1.2, n=36)
    for k in range(2):
        a = tau * (k / 2 + t / 2); glyph(FLARE, *polar(19, a, (40, 0)), 0.6, 1, 0.9, a, 1.4)


# ---------- 3. F: Catalyst Concoction ----------
@fx(D, "shirou_catalyst_flask_throw", 256, 6, loop=True)
def catalyst_flask(t):
    for s, c in ((0.0, ACID), (1 / 3, FLARE), (2 / 3, WARD)):       # luminous trailing ribbons, one per formula tint
        pts = [(x, 10 * sin(tau * (x / 80 - t + s)) * (x + 112) / 112) for x in range(-110, 6, 6)]
        line(soft(c, 0.75, core=c[2]), pts, 6, COMET, -0.6 + s, 1)
    line(haze(FLARE, 0.4, 0.4, t), [(-112, 0), (10, 0)], 36, COMET, -1.5)
    flask(14, 0, deg(90) - tau * t, 2.0, FLARE)          # one full spin per loop
    rng = rng_for("cat_flask")
    for k in range(5):
        ph = (t + k / 5) % 1
        twinkle((ACID, FLARE, WARD)[k % 3], 10 - 120 * ph, rng.uniform(-24, 24), 4 * (1 - ph) + 2, sin(math.pi * ph), ph, 1.5)


@fx(D, "shirou_catalyst_acid_deluge", 512, 8)
def acid_deluge(t):
    rng = rng_for("deluge"); fade = 1 - clamp01((t - 0.55) / 0.45)
    disc(haze(ACID, 0.45 * fade, 0.6, t), 60 + 150 * ease(t), z=-3.0)                    # spreading corrosion
    puffs(ACID_FUME, t, 10, 170, rng, 0.8 * fade, -2.0)                                   # vapour ring
    band(ACID, 70 + 140 * ease(t), 10 * (1 - t) + 3, fade * 0.8, -1.0, t=t, noise=0.3)
    if t < 0.5:                                          # the dome swells...
        k = t / 0.5; R = 50 + 100 * ease(k)
        disc(haze(ACID, 0.6, 0.5, t), R, (0, 10), -0.5, sy=0.85)
        disc(soft(ACID, 0.85, "inner", 0.4, t, core=ACID[2]), R * 0.75, (0, 10), 0.0, sy=0.85)
        arc(soft(ACID, 0.9), R - 4, R + 2, deg(20), deg(160), 0.5, 48, True, (0, 10))     # wet highlight
    else:                                                # ...and bursts into a splash crown
        k = (t - 0.5) / 0.5
        for i in range(14):
            a = tau * i / 14 + rng.uniform(-0.1, 0.1); d = 60 + 150 * ease(k) * rng.uniform(0.7, 1.0)
            x, y = polar(min(d, 228), a); y += 30 * sin(math.pi * k)
            disc(soft(ACID, 1 - k, "inner", core=ACID[2]), 9 * (1 - 0.5 * k), (x, y), 1.0, 20)
            spark(ACID, x, y, a, 26 * (1 - k) + 6, 6, 1 - k, 0.8)
        for i in range(9):
            a = tau * i / 9 + 0.2; h = 70 * sin(math.pi * clamp01(k * 1.4))
            line(soft(ACID, 1 - k, noise=0.3, t=t, core=ACID[2]), [polar(90, a), polar(90 + h, a + 0.05)], 16, SPIKE, 0.5)


@fx(D, "shirou_catalyst_flare_nova", 512, 8)
def flare_nova(t):
    rng = rng_for("flare_nova")
    burst(FLARE, t, 160, rng, 16, 1.2)
    R = 40 + 190 * ease(t); fade = 1 - clamp01((t - 0.5) / 0.5)
    band(("#fff1b0", FLARE[0], CORE, CORE), R, 12 * (1 - t) + 3, fade, 1.5)                # bullet-clearing shock ring
    for i in range(16):
        a = rng.uniform(0, tau); twinkle(FLARE, *polar(min(R * rng.uniform(0.5, 1.0), 232), a), 7 * fade + 2, fade, a, 2.0)


@fx(D, "shirou_catalyst_shrapnel_nova", 512, 7)
def shrapnel_nova(t):
    rng = rng_for("shrap_nova"); fade = 1 - clamp01((t - 0.45) / 0.55)
    puffs(BRASS_SMOKE, t, 12, 150, rng, 0.85 * fade, -2.0)
    if t < 0.3: disc(soft(SHRAP, 1 - t / 0.3, "inner"), 110 * (1 - t), z=2.0)
    disc(haze(SHRAP, 0.55 * fade, 0.5, t), 70 + 110 * ease(t), z=-1.0)
    band(SHRAP, 40 + 186 * ease(t), 16 * (1 - t) + 3, fade, 0.5)
    for i in range(24):                                  # needle-flash rays
        a = tau * i / 24 + rng.uniform(-0.05, 0.05); L = (120 + 100 * rng.random()) * ease(t / 0.4)
        line(soft(SHRAP, fade * (1 - t) * 1.2), [polar(30, a), polar(min(30 + L, 236), a)], 4, SPIKE, 1.0)
    needles(SHRAP, 20, 30, 228, t, rng, 1.6)


@fx(D, "shirou_catalyst_ward_sanctuary", 512, 8)
def ward_sanctuary(t):
    g = ease(t / 0.7); fade = 1 - clamp01((t - 0.6) / 0.4)
    if t < 0.3: disc(soft(WARD, 1 - t / 0.3, "inner"), 90 * (1 - t), z=2.0)
    ward_seal(t * 0.5, 60 + 120 * g, fade, 2.0)
    R = 60 + 172 * ease(t)                               # barrier wave rolling out past the seal
    band(WARD, R, 14 * (1 - t) + 4, fade, 0.6, t=t, noise=0.25)
    band(FLARE, R - 12, 3, fade * 0.8, 0.7)
    for i in range(12):                                  # runes erupting off the barrier
        a = tau * i / 12 + 0.13; h = 34 * sin(math.pi * clamp01(t * 1.6 - 0.1))
        x, y = polar(min(R, 176), a)
        line(soft(WARD, fade * 0.9, core=WARD[2]), [(x, y), (x, y + h)], 9, SPIKE, 1.0)
        glyph(FLARE, x, y + h + 6, 1.1, i % 4, fade, 0, 1.2)


# ---------- 4. E: Grand Transmutation Circle ----------
@fx(D, "shirou_transmutation_circle_loop", 512, 12, loop=True)
def transmutation_circle(t):
    disc(haze(WARD, 0.18, 0.5, t), 222, z=-3.0)
    band(FLARE, 222, 6, 0.95, 0.0)
    band(WARD, 198, 4, 0.9, 0.0)
    band(FLARE, 124, 3, 0.85, 0.0)
    band(WARD, 106, 2, 0.6, 0.0)
    for i in range(24):                                  # gold glyph band one way...
        a = tau * (i / 24 + t / 24); glyph(FLARE, *polar(210, a), 0.8, i % 4, 0.8, a, 0.4)
    for i in range(16):                                  # ...emerald ticks the other
        a = tau * (i / 16 - t / 16); ring(soft(WARD, 0.8, core=WARD[2]), 160, 3, z=0.3, a0=a, a1=a + deg(10), n=8)
    triangle(FLARE, 196, tau * t / 3, 0.85, 0.5, 4.5)     # inscribed hexagram, its triangles counter-rotating
    triangle(WARD, 196, math.pi - tau * t / 3, 0.85, 0.4, 4.5)
    for i in range(6):                                   # pulsing perimeter glyph nodes
        a = deg(90) + tau * i / 6; x, y = polar(222, a); p = 0.5 + 0.5 * sin(tau * (t + i / 6))
        disc(haze(FLARE, 0.4 + 0.3 * p, 0.2), 22 + 4 * p, (x, y), 0.8)
        disc(soft(FLARE, 0.9, "inner"), 9 + 2 * p, (x, y), 1.2)
        band(WARD, 13 + p, 2, 0.9, 1.3, (x, y), n=32)
        glyph(FLARE, x, y, 0.75, i % 4, 0.9, a, 1.5)
    disc(soft(FLARE, 0.5, "inner"), 18, z=1.0)


@fx(D, "shirou_transmutation_tether", (256, 64), 6, loop=True, tile=True)
def tether(t):
    xs = list(range(-140, 141, 4))                       # runs past both edges: every pattern repeats each 128 px
    line(haze(WARD, 0.4, 0.0), [(-140, 0), (140, 0)], 30, EVEN, -1.0, 8)
    line(soft(FLARE, 0.95, core=FLARE[2]), [(-140, 0), (140, 0)], 8, EVEN, 0.0, 8)
    line(soft(FLARE, 1.0), [(-140, 0), (140, 0)], 2.4, EVEN, 0.3, 8)
    for c, s in ((FLARE, 0.0), (WARD, 0.5)):             # searing strands braided round the core
        line(soft(c, 0.8, core=c[2]), [(x, 8 * sin(tau * (x / 128 - t + s))) for x in xs], 2.6, EVEN, 0.5, 1)
    for k in range(5):                                   # sparks riding the beam (both edge ones, so it tiles)
        x = -128 + 64 * k + 64 * t
        twinkle(FLARE, x, 0, 6, 0.9, tau * t / 4, 1.0)


@fx(D, "shirou_transmutation_vapor_spark", 128, 5)
def vapor_spark(t):
    k = ease(t); fade = 1 - clamp01((t - 0.3) / 0.7)
    disc(soft(FLARE, fade, "inner"), 14 * (1 - t) + 3, z=1.0)
    ring(soft(("#fff1b0", FLARE[0], CORE, CORE), fade), 8 + 34 * k, 3 * (1 - t) + 1, z=0.5, n=40)
    twinkle(FLARE, 0, 0, 22 * (1 - 0.6 * t) + 6, fade, deg(45) * t, 1.5)
    for i in range(6):
        a = tau * i / 6 + 0.3; spark(FLARE, *polar(10 + 38 * k, a), a, 6, 2, fade, 1.2)


def rain(c, t, kind):
    if t < 0.375: return telegraph(c, t / 0.375)
    k = (t - 0.375) / 0.625; rng = rng_for("rain", kind)
    if k < 0.25:                                         # the strike drops in
        y = 110 - 110 * (k / 0.25)
        stroke(c, [(0, min(y + 70, 112)), (0, y)], 8, 1.0, 0.0, COMET)
        disc(soft(c, 1.0, "inner"), 9, (0, y), 1.0)
        band(c, 34, 3, 0.8, -0.5)
        return
    k = (k - 0.25) / 0.75
    if kind == "acid":
        disc(haze(ACID, 0.5 * (1 - k ** 2), 0.6, k), 30 + 60 * ease(k), z=-1.0)
        band(ACID, 24 + 70 * ease(k), 6 * (1 - k) + 2, 1 - k, 0.0)
        for i in range(10):
            a = tau * i / 10 + rng.uniform(-0.2, 0.2); d = 10 + 80 * ease(k) * rng.uniform(0.6, 1)
            x, y = polar(d, a); y += 30 * sin(math.pi * k)
            disc(soft(ACID, 1 - k, "inner", core=ACID[2]), 6 * (1 - 0.5 * k), (x, y), 1.0, 16)
        puffs(ACID_FUME, k, 5, 50, rng, 0.6 * (1 - k))
    elif kind == "flare":
        burst(FLARE, k, 62, rng, 8)
    else:
        puffs(BRASS_SMOKE, k, 6, 56, rng, 0.7 * (1 - k))
        if k < 0.3: disc(soft(SHRAP, 1 - k / 0.3, "inner"), 36 * (1 - k), z=2.0)
        band(SHRAP, 20 + 80 * ease(k), 8 * (1 - k) + 2, 1 - k, 0.5)
        needles(SHRAP, 10, 12, 108, k, rng)


for _kind, _c in (("acid", ACID), ("flare", FLARE), ("shrapnel", SHRAP)):
    fx(D, f"shirou_rain_{_kind}", 256, 8)(lambda t, c=_c, kind=_kind: rain(c, t, kind))


assert len(FX) == 21, len(FX)
main()
