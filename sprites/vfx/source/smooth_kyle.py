"""Kyle's smooth HD-2D azure aura VFX (Prompt D): claw smears, aura projections, Aura Implosion (F), Sovereign Overdrive (E).

Writes vfx/attacks/kyle/kyle_*.png. Palette lock: electric azure, bright cyan, white-hot core, deep indigo ink; no
orange or gold anywhere. Every effect points along +x and sits on the cell centre. Run through build_smooth.sh.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from render_smooth_vfx import *

D = "attacks/kyle"
AZ = ("#38b6ff", "#1546b8", "#5ce8ff", "#eefbff")           # mid, deep, pale, core
CY = ("#5ce8ff", "#2a8fe0", "#c8f8ff", "#eefbff")
SLAM = ("#78c8ff", "#2a6fd0", "#cfeeff", "#eefbff")
RAIL = ("#4f8cff", "#1f3fb8", "#a9c8ff", "#eefbff")
INK = "#0d1b4a"
INK_SMOKE = ("#0d1b4a", "#1d3170")


def flame_tongues(c, t, n, r, a0, a1, ln, w, fade, rng, z=0.6):
    """Azure flame licks standing off an arc's outer edge."""
    for i in range(n):
        a = a0 + (a1 - a0) * (i + 0.5) / n; h = ln * (0.7 + 0.3 * sin(tau * (t + rng.random())))
        line(soft(c, fade, noise=0.35, t=t + i / n, core=c[2]), [polar(r - 4, a), polar(r + h, a - 0.12)], w, SPIKE, z)


def wave(c, t, r_in, r_out, span, cx, prongs=1, fade=1.0):
    """Forward-travelling crescent wave (loop): body, inner echo(es), bloom, ink on the trailing inner edge, streaks."""
    for k in range(prongs):
        o = 14 * k
        arc(blade(c, fade * (0.95 - 0.12 * k), 0.3, t + k / 3), r_in - o, r_out - o, -span / 2 + 0.08 * k, span / 2 - 0.08 * k,
            0.0 - 0.3 * k, 64, True, (cx - 6 * k, 0))
        arc(ink(INK, 0.8 * fade), r_in - o - 4, r_in - o + 1, -span / 2 + 0.2, span / 2 - 0.2, -1.0, 48, True, (cx - 6 * k, 0))
    arc(haze(c, 0.3 * fade, 0.4, t), r_in - 14 * prongs - 6, r_out + 6, -span / 2 - 0.05, span / 2 + 0.05, -2.0, 48, True, (cx, 0))
    for k in range(6):                                   # streaks shed behind the wave
        ph = (t + k / 6) % 1; y = (-0.42 + 0.17 * k) * r_out * 1.6 * sin(span / 2)
        x = cx + r_out * 0.8 - 120 * ph; ln = 34 + 8 * (k % 3)
        line(soft(c, sin(math.pi * ph) * 0.6 * fade), [(max(x - ln, -114), y), (x, y)], 2.2, COMET, 0.5)


def telegraph(c, k, r0=104, r1=32):
    r = r0 - (r0 - r1) * k
    disc(haze(c, 0.12 + 0.2 * k, 0.4, k), r, z=-1.0)
    ring(soft(c, 0.6 + 0.4 * k, core=c[2]), r, 5, z=0.0)
    ring(ink(INK, 0.7, 0), r + 4, 2, z=-0.5)
    for i in range(4):
        a = deg(45) + tau * i / 4
        line(soft(c, 0.8, core=c[2]), [polar(r + 6, a), polar(r - 10, a)], 4, SPIKE, 0.5)


# ---------- 1. LMB claw smears and aura forms ----------
@fx(D, "kyle_claw_slash_light", 256, 6)
def claw_light(t):
    for k, (r_in, r_out) in enumerate(((52, 66), (72, 87), (93, 108))):   # three parallel prongs
        lag = 0.05 * (2 - k)
        a0, a1, head, tail, wid, fade = sweep(clamp01(t - lag), deg(140))
        if head - tail < 0.05: continue
        r1 = r_out - (r_out - r_in) * wid
        arc(blade(AZ, fade), r1, r_out, tail, head, 0.1 * k, 56, True)
        arc(ink(INK, 0.9 * fade), r1 - 4, r1 + 1, tail + (head - tail) * 0.1, head, -1.0 + 0.1 * k, 48, True, skew=0.6)
        arc(haze(AZ, 0.3 * fade, 0.3, t), r1 - 6, r_out + 4, tail, head, -2.0, 40, True)


@fx(D, "kyle_claw_slash_heavy", 256, 6)
def claw_heavy(t):
    a0, a1, head, tail, wid, fade = sweep(t, deg(200))
    if head - tail < 0.05: return
    r1 = 112 - 76 * wid
    arc(blade(AZ, fade), r1, 112, tail, head, 0.0, 72, True, skew=0.55)
    for k, (lo, hi, op) in enumerate(((28, 74, 0.55), (22, 54, 0.4))):   # dense layered flame wake
        arc(blade(CY, fade * op, 0.5, t + k / 2), lo, hi, tail, tail + (head - tail) * (0.85 - 0.15 * k), -0.5 - 0.3 * k, 56, True, skew=0.5)
    arc(ink(INK, 0.9 * fade), 111, 116, tail + (head - tail) * 0.08, head, -2.0, 56, True, skew=0.6)
    rng = rng_for("claw_heavy")
    flame_tongues(CY, t, 8, 106, tail, head, 16, 9, fade * 0.8, rng)
    for i in range(14):
        age = passed(i % 10, 10, t) - rng.uniform(0, 0.08); a = a0 + (a1 - a0) * rng.random()
        if age > 0: spark(CY, *polar(min(108 + 40 * age, 120), a), a + 1.0, 9, 2.6, clamp01(1 - age / 0.6), 1.5)


@fx(D, "kyle_rend_wave", 256, 6, loop=True)
def rend_wave(t):
    wave(AZ, t, 58, 84, deg(136), -40, prongs=2)


@fx(D, "kyle_bulwark_slam_ring", 256, 7)
def bulwark_slam(t):
    g = ease(t / 0.8); fade = 1 - clamp01((t - 0.5) / 0.5); R = 22 + 86 * g
    if t < 0.3: disc(soft(SLAM, 1 - t / 0.3, "inner"), 40 * (1 - t), z=1.5)
    disc(haze(SLAM, 0.3 * fade, 0.7, t), R * 0.95, z=-2.0)
    ring(soft(SLAM, fade), R, 12 * (1 - t) + 4, z=0.0)
    ring(ink(INK, 0.75 * fade, 0), R + 6 * (1 - t) + 3, 3, z=-1.0)
    for k in (1, 2):                                     # ground pressure ripples lagging behind
        rr = 22 + 86 * ease((t - 0.12 * k) / 0.8)
        if rr > 24: ring(soft(SLAM, fade * (0.6 - 0.2 * k), core=SLAM[2]), rr, 3, z=-0.5)
    rng = rng_for("slam")
    for i in range(12):
        a = tau * i / 12 + rng.uniform(-0.15, 0.15)
        spark(SLAM, *polar(min(R * rng.uniform(0.85, 1.05), 112), a), a, 10 * (1 - t) + 4, 3, fade, 1.0)


@fx(D, "kyle_overdrive_vortex_bolt", 256, 5, loop=True)
def vortex_bolt(t):
    line(haze(CY, 0.35, 0.4, t), [(-100, 0), (30, 0)], 34, COMET, -1.5)
    line(soft(CY, 0.7), [(-96, 0), (30, 0)], 8, COMET, -1.0)
    spin = math.pi * t                                   # the shard is two-fold, so half a turn loops
    for k in range(3):                                   # swirl blades round the shard
        a = spin * 2 + tau * k / 3
        arc(blade(CY, 0.85, 0.2, t), 18, 30, a, a + deg(100), 0.0, 32, True, (30, 0))
    line(soft(CY), [polar(26, spin + math.pi, (30, 0)), polar(26, spin, (30, 0))], 13, DIAMOND, 1.0)
    line(soft(CY, 0.8), [polar(14, spin + math.pi / 2 + math.pi, (30, 0)), polar(14, spin + math.pi / 2, (30, 0))], 8, DIAMOND, 1.1)
    disc(haze(CY, 0.5, 0.2, t), 40, (30, 0), -0.5)


@fx(D, "kyle_form_morph_burst", 256, 6)
def form_morph(t):
    k = clamp01(t / 0.6); R = 96 - 72 * ease(k)          # vortex ring condensing onto the forearm
    if t < 0.75:
        ring(soft(AZ, 1 - 0.3 * k), R, 6 + 6 * k, z=0.0)
        ring(ink(INK, 0.7 * (1 - k), 0), R + 6, 2.5, z=-1.0)
        for i in range(4):
            a0 = tau * i / 4 + 2.4 * ease(k)
            pts = [polar(R + 24 * (1 - j / 10) * (1 - k), a0 + 1.1 * j / 10) for j in range(11)]
            line(soft(AZ, 0.8, noise=0.3, t=t, core=AZ[2]), pts, 7, lambda u: 0.3 + 0.7 * u, 0.5, 1)
        disc(haze(AZ, 0.35 * (0.5 + k), 0.4, t), R, z=-2.0)
    if t > 0.45:                                         # cyan core star flare
        s = clamp01((t - 0.45) / 0.55); f = 1 - clamp01((s - 0.5) / 0.5)
        disc(soft(CY, f, "inner"), 20 + 12 * s, z=1.5)
        for i in range(4):
            a = deg(45) * (i % 2) + tau * i / 4
            line(soft(CY, f), [(0, 0), polar((64 if i % 2 == 0 else 40) * (0.5 + 0.5 * s), a)], 10, SPIKE, 2.0)


# ---------- 2. RMB aura projections ----------
@fx(D, "kyle_rift_grasp_wave", 256, 5, loop=True)
def rift_grasp(t):
    wave(AZ, t, 72, 98, deg(160), -58, prongs=1)


@fx(D, "kyle_breaker_rail_lance", 256, 6, loop=True)
def rail_lance(t):
    line(haze(RAIL, 0.45, 0.3, t), [(-118, 0), (96, 0)], 30, COMET, -1.5)
    line(soft(RAIL), [(-118, 0), (100, 0)], 10, COMET, 0.0)
    line(soft(RAIL), [(80, 0), (112, 0)], 9, DIAMOND, 1.0)
    for k in range(4):                                   # white shock cones peeling back along the shaft
        ph = (t + k / 4) % 1; x = 86 - 190 * ph; r = 8 + 22 * ph
        arc(soft(("#eefbff", RAIL[0], "#ffffff", "#ffffff"), sin(math.pi * ph) ** 0.7, alpha=((0, 0), (0.5, 1), (1, 1))),
            r - 2, r + 1.5, math.pi - deg(48), math.pi + deg(48), 0.5, 32, True, (x + r, 0))


@fx(D, "kyle_overdrive_ember_bolt", 256, 4, loop=True)
def ember_bolt(t):
    line(haze(AZ, 0.45, 0.4, t), [(-96, 0), (40, 0)], 32, COMET, -1.0)
    line(soft(AZ, 0.9), [(-90, 0), (40, 0)], 12, COMET, 0.0)
    for s in (-1, 1):
        pts = [(x, s * (5 + 3 * sin(tau * (x / 50 + t)))) for x in range(-80, 41, 10)]
        line(soft(CY, 0.5), pts, 2.5, COMET, 0.3, 2)
    disc(haze(CY, 0.55, 0.2, t), 26, (40, 0), 0.5)
    disc(soft(CY, 1.0, "inner"), 12 + 1.2 * sin(tau * t), (40, 0), 1.0)


# ---------- 3. F: Aura Implosion ----------
@fx(D, "kyle_implosion_vortex", 512, 8)
def implosion_vortex(t):
    R = 220 - 150 * ease(t); spin = 3.2 * t
    disc(haze(AZ, 0.25 + 0.35 * t, 0.5, t), R, z=-2.0)
    ring(soft(AZ, 0.9), R, 8, z=0.0)
    ring(ink(INK, 0.6, 0), R + 7, 3, z=-1.0)
    for k in range(5):                                   # curved ribbons pulled inwards
        a0 = tau * k / 5 + spin
        pts = [polar(R * 1.05 * (1 - 0.85 * j / 18), a0 + 2.4 * j / 18) for j in range(19)]
        line(soft(AZ, 0.85, noise=0.3, t=t + k / 5, core=AZ[2]), pts, 16 * (1 - 0.3 * t), lambda u: 0.2 + 0.8 * (1 - u) ** 0.5, 0.5, 1)
    rng = rng_for("implosion")
    for i in range(18):                                  # motes streaking in
        a = rng.uniform(0, tau); r = (rng.uniform(0.4, 1.0) * 230 * (1 - ease(t * 1.1 + rng.uniform(0, 0.2)))) + 20
        spark(CY, *polar(min(r, 232), a), a + math.pi, 14, 3, 0.9, 1.0)
    disc(soft(CY, 0.4 + 0.6 * t, "inner"), 18 + 26 * t, z=1.5)


@fx(D, "kyle_implosion_detonate", 512, 8)
def implosion_detonate(t):
    R = 30 + 196 * ease(t); fade = 1 - clamp01((t - 0.5) / 0.5); w = 22 * (1 - t) + 5
    if t < 0.4: disc(soft(CY, 1 - t / 0.4, "inner"), 120 * (1 - t) ** 1.5, z=2.0)
    disc(haze(AZ, 0.35 * fade, 0.6, t), R * 0.95, z=-2.0)
    ring(soft(AZ, fade), R, w, z=0.0)
    ring(ink(INK, 0.9 * fade, 0), R + w / 2 + 3, 5, z=-1.0)      # sharp indigo ink rim
    for k in (1, 2):                                     # trailing plasma shockwaves
        rr = R * (1 - 0.18 * k)
        ring(soft(CY, fade * (0.75 - 0.2 * k), noise=0.4, t=t, core=CY[2]), rr, w * 0.45, z=-0.5)
    rng = rng_for("detonate")
    for i in range(24):
        a = rng.uniform(0, tau); r = min(30 + 210 * ease(t * 1.1) * rng.uniform(0.6, 1.0), 236)
        spark(CY, *polar(r, a), a, 18 * (1 - t) + 6, 3.5, clamp01(1.15 - t), 1.5)


# ---------- 4. E: Sovereign Overdrive ----------
@fx(D, "kyle_overdrive_aura_loop", 512, 8, loop=True)
def overdrive_aura(t):
    disc(haze(AZ, 0.16, 0.5, t), 196, z=-2.0)
    ring(haze(AZ, 0.35, 0.3, t), 150, 26, z=-1.0)
    ring(soft(AZ, 1.0), 150, 8, z=0.0)
    ring(soft(CY, 0.95), 184, 6, z=0.0)
    for i in range(16):                                  # azure dashes one way...
        a = tau * (i / 16 + t / 16); ring(soft(AZ, 0.85), 162, 4, z=0.3, a0=a, a1=a + deg(12), n=8)
    for i in range(12):                                  # ...cyan dashes the other
        a = tau * (i / 12 - t / 12); ring(soft(CY, 0.8), 196, 4, z=0.3, a0=a, a1=a + deg(16), n=8)
    for i in range(4):                                   # claw-flame wisps: alike, so a quarter turn loops
        a = deg(45) + tau * (i / 4 + t / 4); x, y = polar(206, a)
        disc(haze(CY, 0.6, 0.3, t), 34, (x, y), -0.5)
        disc(soft(CY, 0.95, "inner"), 11, (x, y), 1.0)
        for k in range(3):                               # three curled flame claws trailing the orbit
            b = a - 0.42 - 0.06 * k
            pts = [polar(206 + (k - 1) * 12 * (1 - j / 8), b + 0.42 * j / 8) for j in range(9)]
            line(soft(CY, 0.95, noise=0.25, t=t, core=CY[3]), pts, 16 - 4 * abs(k - 1), COMET, 0.5 + 0.1 * k, 2)


@fx(D, "kyle_overdrive_claw_wave", 256, 6, loop=True)
def overdrive_claw_wave(t):
    wave(CY, t, 70, 100, deg(156), -54, prongs=3)


@fx(D, "kyle_overdrive_rupture", 256, 8)
def overdrive_rupture(t):
    if t < 0.5: return telegraph(AZ, t / 0.5)
    k = (t - 0.5) / 0.5; fade = 1 - clamp01((k - 0.4) / 0.6)
    if k < 0.35: disc(soft(CY, 1 - k / 0.35, "inner"), 46, z=2.0)
    ring(soft(AZ, fade), 30 + 74 * ease(k), 10 * (1 - k) + 3, z=0.0)
    ring(ink(INK, 0.8 * fade, 0), 36 + 74 * ease(k), 3, z=-1.0)
    top = 40 + 72 * ease(k * 2); w = 36 * (1 - 0.45 * k)
    pillar = lambda u: (1 - 0.55 * u) * min(1.0, (1 - u) * 5)
    line(haze(AZ, 0.5 * fade, 0.4, t), [(0, -24), (0, top)], w * 2.0, pillar, -0.5)
    line(soft(AZ, fade, noise=0.25, t=t), [(0, -24), (0, top)], w, pillar, 0.5)
    rng = rng_for("rupture")
    for i in range(7):                                   # azure flame licks up the pillar
        x = rng.uniform(-22, 22); h = rng.uniform(30, 64) * ease(k * 2)
        line(soft(CY, fade, noise=0.35, t=t + i / 7, core=CY[2]), [(x, -20), (x * 1.3, -20 + h)], 11, SPIKE, 1.0)


assert len(FX) == 14, len(FX)
main()
