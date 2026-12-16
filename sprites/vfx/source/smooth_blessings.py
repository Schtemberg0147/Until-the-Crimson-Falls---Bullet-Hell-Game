"""Universal blessing and cross-tree synergy VFX (Prompt F3, phase 3): prism, halo blades, seraphim, smite, guillotine,
volatile mark, supernova, eclipse, aegis dome, pinwheel, siphon, ascendance, ricochet.

Writes vfx/blessings/universal/*.png and their entries in vfx/vfx_manifest.json. The smite pillar and the aegis dome stand
on the 42 deg floor; the rest is top-down. Run through build_smooth.sh blessings.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from render_smooth_vfx import *

D = "blessings/universal"
W = ("#eeeef4", "#8e8e9c", "#ffffff", "#ffffff")         # tintable
GOLD = ("#ffd95a", "#c98a1c", "#fff6dc", "#ffffff")
VIOLET = ("#ae59ff", "#5a24b8", "#e6ccff", "#ffffff")
CRIMSON = ("#e0203c", "#7a0a1e", "#ff9aa8", "#fff0e0")
TEAL = ("#3fe0d0", "#127a72", "#c8fff8", "#ffffff")
INK = "#0f1018"
SPECTRUM = ["#ff5a5a", "#ffb84a", "#ffee5a", "#5aff8a", "#5ad8ff", "#7a7aff", "#c46aff"]


# ---------- veil prism and refraction ----------
@sheet(D, "veil_prism_lens", 192, 8, 16, "mix", False, "orbital", loop=True)
def prism_lens(t):
    bob = 5 * sin(tau * t); spin = math.pi * t       # an octahedron seen side-on: half a turn shows the same facets
    top, bot = (0, 58 + bob), (0, -58 + bob)
    w = 34 * abs(cos(spin)) + 12; wb = 34 * abs(sin(spin)) + 12
    disc(haze(VIOLET, 0.5, 0.3, t), 66, (0, bob), -2.0)
    for k, (x, col, op) in enumerate(((-w, VIOLET[1], 0.85), (wb * (1 if cos(spin) > 0 else -1) * 0.6, VIOLET[0], 0.8), (w, VIOLET[2], 0.85))):
        mid = (x, bob)
        for end in (top, bot):                       # two facets per side, lit differently
            ribbon([end, end], [mid, (0, bob)], glow([(0, "#ffffff"), (1, col)], alpha=[(0, 0.95), (1, op)], across="edge",
                                                    boost=0.8, hot=0.9))
    for end in (top, bot):                           # bright facet ridges
        for x in (-w, w):
            line(soft(VIOLET, 0.9, core="#ffffff"), [end, (x, bob)], 2.2, EVEN, 1.0, 1)
    line(soft(VIOLET, 0.9, core="#ffffff"), [(-w, bob), (w, bob)], 2.2, EVEN, 1.0, 1)
    twinkle(("#ffffff", VIOLET[0], "#ffffff", "#ffffff"), -w * 0.4, 24 + bob, 7 + 3 * sin(tau * t), 0.9, 0, 1.5)


@sheet(D, "veil_prism_refract_flare", (256, 128), 6, 24, "add", False, "flare")
def refract_flare(t):
    k = ease(t / 0.5); fade = 1 - clamp01((t - 0.4) / 0.6)
    line(soft(("#ffffff", "#d0c0ff", "#ffffff", "#ffffff"), fade), [(-120, 0), (-10, 0)], 8 * (1 - 0.5 * t), COMET, 0.0)
    for i, col in enumerate(SPECTRUM):                # the beam splits into a spectrum fan
        a = deg(-24 + 8 * i); L = 110 * k
        c = (col, mixhex(col, "#000000", 0.3), mixhex(col, "#ffffff", 0.5), "#ffffff")
        line(soft(c, fade, core=c[2]), [(-6, 0), polar(L, a, (-6, 0))], 7, lambda u: 0.4 + 0.6 * u, 0.1 * i)
        line(haze(c, 0.4 * fade, 0.2), [(-6, 0), polar(L, a, (-6, 0))], 18, lambda u: 0.4 + 0.6 * u, -1.0)
    if t < 0.5: disc(soft(VIOLET, 1 - t / 0.5, "inner"), 22, (-6, 0), 2.0)
    star(("#ffffff", VIOLET[0], "#ffffff", "#ffffff"), 34 * (1 - 0.5 * t) + 6, 5, fade, deg(15), 2.0, 4, 0.5, (-6, 0))


# ---------- orbitals and seraphim ----------
def blade_shape(c, a, r, fade, z=0.0):
    """Curved spectral blade lying along angle a: a crescent sliver with a bright edge."""
    arc(blade(c, fade), r * 0.55, r, a - deg(70), a + deg(10), z, 32, True, skew=0.5)
    arc(ink(INK, 0.8 * fade), r * 0.5, r * 0.6, a - deg(55), a + deg(5), z - 0.5, 24, True)


@sheet(D, "halo_blade_spin", 128, 8, 24, "mix", True, "orbital", loop=True)
def halo_blade(t):
    a = tau * t
    arc(haze(W, 0.35, 0.3, t), 24, 56, a - deg(200), a, -1.5, 48, True, skew=0.4)      # crescent trail
    arc(blade(W, 0.55, 0.2, t), 40, 52, a - deg(170), a - deg(10), -1.0, 48, True, skew=0.4)
    for k in range(2):                                # twin-edged blade spinning
        blade_shape(W, a + math.pi * k, 54, 1.0, 0.1 * k)
    disc(soft(W, 0.9, "inner"), 7, z=1.0)


@sheet(D, "halo_blade_chorus_flash", 256, 8, 24, "add", False, "burst")
def chorus_flash(t):
    k = ease(t); fade = 1 - clamp01((t - 0.35) / 0.65)
    if t < 0.35: disc(soft(GOLD, 1 - t / 0.35, "inner"), 40 * (1 - t), z=2.0)
    band(GOLD, 20 + 86 * k, 8 * (1 - t) + 2, fade, 0.0)
    for i in range(8):                                # eight blades flung out in a chorus
        a = tau * i / 8 + 0.4 * k
        blade_shape(GOLD, a, 30 + 60 * k, fade, 0.5)
    star(GOLD, 100 * (1 - 0.4 * t) + 8, 7 * (1 - 0.5 * t), fade, deg(22.5), 1.5, 8, 0.6)


@sheet(D, "seraphim_wisp_loop", 128, 8, 18, "add", False, "orbital", loop=True)
def seraphim(t):
    c = ("#fff3c0", "#d8a83a", "#ffffff", "#ffffff")
    line(haze(c, 0.45, 0.4, t), [(-60, -4), (8, 0)], 22, COMET, -1.5)
    pts = [(x, 4 * sin(tau * (x / 50 - t))) for x in range(-56, 9, 4)]
    line(soft(c, 0.7, core=c[2]), pts, 4, COMET, -0.5, 1)
    flap = sin(tau * t)                               # wings beat once a loop
    for s in (-1, 1):
        for j in range(3):                            # three feathered layers per wing
            a = deg(90 + s * (50 + 14 * j)) + s * deg(18) * flap * (1 - 0.2 * j)
            if s < 0: a = deg(270 - (50 + 14 * j)) - deg(18) * flap * (1 - 0.2 * j)
            r = 40 - 7 * j
            line(soft(c, 0.85 - 0.15 * j, core=c[2]), [(4, 2), polar(r, a, (4, 2))], 12 - 2 * j, lambda u: sin(math.pi * u ** 0.7), 0.3 + 0.1 * j)
    disc(haze(c, 0.6, 0.2, t), 18, (4, 2), 0.8)
    disc(soft(c, 1.0, "inner"), 8 + 0.8 * flap, (4, 2), 1.2)


@sheet(D, "smite_pillar_drop", (256, 512), 10, 24, "add", False, "pillar")
def smite(t):
    gy = -150                                         # the floor the spear lands on
    c = ("#fff3c0", "#d8a83a", "#ffffff", "#ffffff")
    if t < 0.3:                                       # the sky-spear drops
        k = t / 0.3; tip = 240 - (240 - gy) * k ** 1.6
        stroke(c, [(0, min(tip + 260, 236)), (0, tip)], 16, 1.0, 0.0, COMET)
        ground_ring(soft(GOLD, 0.4 + 0.6 * k, core=GOLD[2]), 70 - 30 * k, 3, (0, gy), -0.5)
        return
    k = (t - 0.3) / 0.7; fade = 1 - clamp01((k - 0.45) / 0.55)
    w = 70 * (1 - 0.6 * k) + 10
    col = lambda u: min(1.0, (1 - u) * 6) * (0.65 + 0.35 * u)   # drawn sky -> floor: flared at the floor, narrowing skywards
    sky = [(0, 236), (0, gy)]                         # fades out towards the top so the cell edge never shows
    line(glow([(0, GOLD[1]), (1, GOLD[0])], alpha=[(0, 0), (1, 1)], fade=0.6 * fade, noise=0.3, t=t, boost=0.6, taper=0.35), sky, w * 1.8, col, -1.0, 8)
    line(soft(c, fade, noise=0.2, t=t, taper=0.35), sky, w, col, 0.0, 8)
    line(soft(c, fade, taper=0.35), sky, w * 0.25, col, 0.5, 8)
    if k < 0.3: disc(soft(GOLD, 1 - k / 0.3, "inner"), 70, (0, gy + 10), 2.0, sy=0.6)
    for j in range(2):                                # ground shock-rings
        rr = 30 + 74 * ease(k - 0.12 * j)
        if rr > 32: ground_ring(soft(GOLD, fade * (1 - 0.3 * j), core=GOLD[2]), rr, 8 * (1 - k) + 2, (0, gy), 0.3)
    rng = rng_for("smite")
    for i in range(14):                               # motes rising up the column
        y = gy + 20 + (rng.uniform(0, 300) + 200 * k) % 420; x = rng.uniform(-0.4, 0.4) * w
        disc(soft(c, fade * 0.9, "inner"), 2.5, (x, min(y, 240)), 1.0, 12)


# ---------- crit, execution and volatile chains ----------
@sheet(D, "guillotine_cross_slash", 256, 8, 24, "mix", False, "slash")
def guillotine(t):
    c = (CRIMSON[0], CRIMSON[1], GOLD[0], "#fff0e0")
    for k, a in enumerate((deg(45), deg(-45))):       # two cuts, the second a beat later
        p = clamp01((t - 0.18 * k) / 0.45)
        if p <= 0: continue
        fade = 1 - clamp01((t - 0.55) / 0.45); L = 112 * ease(p)
        p0, p1 = polar(-112, a), polar(-112 + 2 * L, a)
        line(ink(INK, 0.9 * fade, 0), [polar(-112, a, (2, -3)), polar(-112 + 2 * L, a, (2, -3))], 15, DIAMOND, -1.0 + k)
        line(haze(c, 0.45 * fade, 0.3, t), [p0, p1], 34, DIAMOND, -0.5 + k)
        line(glow([(0, c[1]), (0.45, c[0]), (0.8, c[2]), (1, c[3])], alpha=[(0, 0), (0.3, 0.8), (1, 1)], across="centre",
                  fade=fade), [p0, p1], 12, DIAMOND, 0.0 + k)
    if t > 0.35:                                      # flash where the cuts cross
        k = clamp01((t - 0.35) / 0.65)
        star(GOLD, 70 * (1 - 0.5 * k) + 8, 8, 1 - k, 0, 3.0, 4, 0.4)
        disc(soft(CRIMSON, 1 - k, "inner"), 30 * (1 - k) + 4, z=2.5)


@sheet(D, "unstable_mark_rune", 128, 8, 16, "add", False, "mark", loop=True)
def unstable_mark(t):
    p = 0.5 + 0.5 * sin(tau * t); R = 44 + 4 * p
    disc(haze(CRIMSON, 0.3 + 0.2 * p, 0.4, t), R, z=-2.0)
    band(CRIMSON, R, 3, 0.8 + 0.2 * p)
    triangle(CRIMSON, R * 0.72, tau * t / 3, 0.9, 0.3, 3)
    triangle(GOLD, R * 0.5, math.pi - tau * t / 3, 0.7, 0.4, 2)
    for i in range(6):
        a = tau * (i / 6 - t / 6); glyph(CRIMSON, *polar(R - 8, a), 0.55, i % 4, 0.85, a, 0.5)
    disc(soft(CRIMSON, 0.7 + 0.3 * p, "inner"), 6 + 3 * p, z=1.0)
    rng = rng_for("unstable", round(t * 8))           # volatile crackle
    for _ in range(2):
        a = rng.uniform(0, tau); x, y = polar(R, a)
        line(soft(CRIMSON, 0.9), jag(rng, (x, y), polar(R + 12, a + 0.3), 3, 3), 1.6, SPIKE, 1.0, 1)


@sheet(D, "chain_supernova_blast", 384, 10, 22, "add", False, "burst")
def supernova(t):
    c = (CRIMSON[0], CRIMSON[1], GOLD[0], "#fff0e0"); rng = rng_for("supernova")
    burst(c, t, 120, rng, 12, 1.2)
    for j in range(3):                                # cascading shockwaves
        p = clamp01((t - 0.12 * j) / (1 - 0.12 * j))
        if p > 0: band((GOLD, CRIMSON, GOLD)[j], 40 + 130 * ease(p), 10 * (1 - p) + 2, (1 - p) * (1 - 0.2 * j), 0.6 + 0.1 * j)
    for i in range(16):
        a = rng.uniform(0, tau); r = min(40 + 140 * ease(t) * rng.uniform(0.6, 1.0), 176)
        spark(GOLD, *polar(r, a), a, 16 * (1 - t) + 6, 3, clamp01(1.15 - t), 1.5)


# ---------- swiftness, bulwark, soul harvest, ricochet ----------
@sheet(D, "eclipse_vortex_spiral", 384, 8, 20, "add", False, "vortex", loop=True)
def eclipse(t):
    spin = math.pi * t                                # arms alternate violet / gold: half a turn lines them up again
    disc(haze(VIOLET, 0.3, 0.5, t), 170, z=-3.0)
    for k in range(4):
        c = VIOLET if k % 2 == 0 else GOLD; a0 = tau * k / 4 + spin
        pts = [polar(170 * (1 - 0.8 * j / 20), a0 + 2.6 * j / 20) for j in range(21)]
        line(haze(c, 0.45, 0.3, t), pts, 40, lambda u: 0.3 + 0.7 * u, -1.0 + 0.1 * k, 1)
        line(soft(c, 0.9, core=c[2], noise=0.2, t=t), pts, 16, lambda u: 0.25 + 0.75 * u, 0.1 * k, 1)
    disc(glow([(0, "#05030a"), (1, "#05030a")], alpha=[(0, 0), (0.4, 0.95), (1, 0.95)], boost=0), 40, z=1.0)   # the eclipse
    band(GOLD, 42, 4, 1.0, 1.2)                       # its corona
    for i in range(8):
        a = tau * (i / 8 + t / 8); line(soft(GOLD, 0.8), [polar(44, a), polar(62, a)], 4, SPIKE, 1.1)


@sheet(D, "aegis_barrier_dome", 256, 8, 16, "add", False, "shield", loop=True)
def aegis_dome(t):
    R, cy = 96, -24
    dome_shell(GOLD, R, cy, 1.0, t)
    for i in range(7):                                # light ribs over the dome, shimmering in turn
        x = R * (-0.75 + 0.25 * i); h = (R * R - x * x) ** 0.5
        p = 0.4 + 0.6 * max(0.0, cos(tau * (t - i / 7))) ** 3
        line(soft(GOLD, 0.6 * p, core=GOLD[2]), [(x * (1 - j / 12) ** 0.5, cy + h * sin(PITCH) * (j / 12) ** 0.5 * 1.3) for j in range(13)], 2, EVEN, 0.4, 1)
    ground_ring(soft(GOLD, 1.0, core=GOLD[2]), R, 5, (0, cy), 0.6)
    for i in range(14):
        a = tau * (i / 14 + t / 14); x, y = gp(*polar(R + 10, a)); glyph(GOLD, x, y + cy, 0.7, i % 4, 0.85, a, 0.9)


@sheet(D, "pinwheel_dash_nova", 256, 8, 24, "add", False, "burst")
def pinwheel(t):
    k = ease(t); fade = 1 - clamp01((t - 0.4) / 0.6)
    if t < 0.3: disc(soft(TEAL, 1 - t / 0.3, "inner"), 34 * (1 - t), z=2.0)
    for i in range(10):                               # ten curved blades swirling out
        a = tau * i / 10 + 1.4 * k; r0 = 14 + 40 * k; r1 = 40 + 70 * k
        pts = [polar(r0 + (r1 - r0) * j / 10, a + 0.7 * j / 10) for j in range(11)]
        line(haze(TEAL, 0.4 * fade, 0.3, t), pts, 20, lambda u: sin(math.pi * u ** 0.6), -1.0, 1)
        line(soft(TEAL, fade, core=TEAL[2]), pts, 9, lambda u: sin(math.pi * u ** 0.6), 0.0, 1)
    band(TEAL, 20 + 90 * k, 4 * (1 - t) + 2, fade * 0.7, 0.5)


@sheet(D, "veil_siphon_vacuum", 384, 10, 22, "add", False, "vortex")
def siphon(t):
    R = 170 - 120 * ease(t ** 1.3); fade = 1 - clamp01((t - 0.8) / 0.2)
    disc(haze(VIOLET, (0.2 + 0.3 * t) * fade, 0.5, t), R, z=-2.0)
    band(VIOLET, R, 6, fade)
    for k in range(5):                                # ribbons pulled inwards
        a0 = tau * k / 5 + 3.0 * t
        pts = [polar(R * 1.08 * (1 - 0.85 * j / 16), a0 + 2.0 * j / 16) for j in range(17)]
        line(soft(VIOLET, 0.8 * fade, core=VIOLET[2], noise=0.25, t=t), pts, 12, lambda u: 0.2 + 0.8 * (1 - u) ** 0.5, 0.4, 1)
    rng = rng_for("siphon")
    for i in range(22):                               # XP motes streaking to the centre
        a = rng.uniform(0, tau); r = 20 + 160 * (1 - ease(clamp01(t * 1.2 + rng.uniform(-0.1, 0.3)))) * rng.uniform(0.6, 1.0)
        spark(("#e6ccff", VIOLET[0], "#ffffff", "#ffffff"), *polar(min(r, 176), a), a + math.pi, 14, 3, fade, 1.0)
    disc(soft(VIOLET, (0.4 + 0.6 * t) * fade, "inner"), 14 + 20 * t, z=1.5)


@sheet(D, "ascendance_level_nova", 384, 10, 22, "add", False, "burst")
def ascendance(t):
    c = ("#fff3c0", "#d8a83a", "#ffffff", "#ffffff"); rng = rng_for("ascend")
    k = ease(t); fade = 1 - clamp01((t - 0.45) / 0.55)
    if t < 0.35: disc(soft(c, 1 - t / 0.35, "inner"), 90 * (1 - t), z=2.0)
    disc(haze(GOLD, 0.35 * fade, 0.4, t), 40 + 120 * k, z=-2.0)
    band(c, 30 + 146 * k, 14 * (1 - t) + 3, fade, 0.3)
    band(GOLD, 20 + 110 * ease(t - 0.1), 4, fade * 0.7, 0.2)
    rays(GOLD, 16, 30, 40 + 120 * k, 6 * (1 - 0.5 * t), fade * 0.8, deg(11), 0.8)
    for i in range(18):                               # ascending sparkles
        x = rng.uniform(-140, 140); y = min(rng.uniform(-120, 40) + 140 * t, 172)
        if math.hypot(x, y) < 175: twinkle(c, x, y, 5 + 3 * rng.random(), clamp01(1.2 - t) * clamp01(t * 4), 0, 1.5)


@sheet(D, "ricochet_spark_ring", 128, 6, 24, "add", True, "hit")
def ricochet(t):
    k = ease(t); fade = 1 - clamp01((t - 0.25) / 0.75)
    ring(haze(W, 0.5 * fade, 0.0), 8 + 34 * k, 10, z=-1.0, n=40)
    ring(soft(W, fade, core=W[2]), 8 + 34 * k, 3 * (1 - t) + 1.2, z=0.0, n=40)
    disc(soft(W, fade, "inner"), 10 * (1 - t) + 2, z=1.5)
    for i in range(6):                                # deflection sparks thrown to one side
        a = deg(-60 + 24 * i); spark(W, *polar(10 + 42 * k, a), a, 10 * (1 - t) + 4, 2.2, fade, 1.2)


assert len(FX) == 15, len(FX)
main()
write_manifest(META)
