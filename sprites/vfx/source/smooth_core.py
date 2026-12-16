"""Shared core combat VFX (Prompt F1, phase 1): hits, slash smears, pooled projectiles, the lightning beam, the frost trap.

Writes vfx/core/*.png and their entries in vfx/vfx_manifest.json. Tintable sheets are near-white with a #0f1018 ink rim
where they have one, so Godot's modulate colours them. Rotatable shapes are drawn top-down; the frost trap uses the
42 deg pitch (gp()). Every effect points along +x and sits on the cell centre. Run through build_smooth.sh core.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from render_smooth_vfx import *

D = "core"
W = ("#eeeef4", "#8e8e9c", "#ffffff", "#ffffff")         # tintable: mid, deep, pale, core
GOLD = ("#ffd95a", "#c98a1c", "#fff6dc", "#ffffff")
ICE = ("#6ee7ff", "#1d7fd1", "#dffaff", "#ffffff")
INK = "#0f1018"
# ---------- hits and bursts ----------
@sheet(D, "hit_starburst_flash", 128, 6, 24, "add", True, "hit")
def hit_flash(t):
    k = ease(t); fade = 1 - clamp01((t - 0.25) / 0.75)
    disc(haze(W, 0.6 * fade, 0.2), 30 * (1 - 0.5 * t), z=-1.0)
    star(W, 50 * (1 - 0.55 * t) + 6, 9 * (1 - 0.5 * t), fade, deg(8), 0.5)
    disc(soft(W, fade, "inner"), 9 * (1 - t) + 2, z=1.5)
    rng = rng_for("hit_flash")
    for i in range(7):                                   # micro speed sparks
        a = tau * i / 7 + rng.uniform(-0.2, 0.2); r = min(14 + 40 * k * rng.uniform(0.7, 1.0), 56)
        spark(W, *polar(r, a), a, 8 * (1 - t) + 3, 2, fade, 2.0)


@sheet(D, "crit_starburst_ring", 256, 8, 24, "add", False, "hit")
def crit_ring(t):
    k = ease(t); fade = 1 - clamp01((t - 0.35) / 0.65)
    if t < 0.4: disc(soft(GOLD, 1 - t / 0.4, "inner"), 46 * (1 - t), z=2.0)
    disc(haze(GOLD, 0.5 * fade, 0.3, t), 30 + 50 * k, z=-1.5)
    star(GOLD, 96 * (1 - 0.4 * t) + 10, 12 * (1 - 0.5 * t), fade, deg(45) * t * 0.3, 1.0, 4, 0.5)
    R = 24 + 86 * k                                      # smooth expanding halo
    ring(haze(GOLD, 0.5 * fade, 0.2), R, 26 * (1 - 0.5 * t), z=-0.5)
    ring(soft(GOLD, fade, core=GOLD[2]), R, 8 * (1 - t) + 2, z=0.0)
    ring(soft(GOLD, fade * 0.9), R, 2, z=0.2)
    rng = rng_for("crit")
    for i in range(10):
        a = rng.uniform(0, tau); twinkle(GOLD, *polar(min(R * rng.uniform(0.7, 1.05), 112), a), 6 * fade + 2, fade, a, 1.5)


@sheet(D, "death_plasma_burst", 256, 10, 20, "add", True, "burst")
def death_plasma(t):
    g = ease(t / 0.5); cool = clamp01((t - 0.2) / 0.8); R = 30 + 50 * g
    rng = rng_for("death")
    disc(haze(W, 0.8 * (1 - cool ** 1.5), 0.6, t), R * 1.15, z=-1.5)
    for i in range(6):                                   # plasma lobes dissolving
        a = tau * i / 6 + rng.uniform(-0.3, 0.3); d = R * rng.uniform(0.25, 0.45) * (1 + 0.6 * cool)
        disc(haze(W, 0.85 * (1 - cool) ** 1.2, 0.75, t + i / 6), R * rng.uniform(0.4, 0.55) * (1 - 0.4 * cool),
             polar(d, a), -0.5 + 0.1 * i)
    disc(soft(W, (1 - cool) ** 1.5, "inner", 0.4, t), R * 0.45 * (1 - 0.6 * cool), z=0.8)
    for i in range(14):                                  # ember motes rising
        x0 = rng.uniform(-50, 50); h = (rng.uniform(20, 50) + 60 * t) * clamp01(t * 3)
        y = min(rng.uniform(-30, 20) + h, 110)
        f = clamp01(1.2 - t) * clamp01(t * 4)
        disc(soft(W, f, "inner"), rng.uniform(2, 3.5), (x0 + 6 * sin(tau * (t + i * 0.3)), y), 1.5, 12)
        line(haze(W, 0.5 * f, 0.0), [(x0, y - 12), (x0, y)], 4, COMET, 1.2)


@sheet(D, "shockwave_ring_generic", 256, 8, 24, "add", True, "shockwave")
def shockwave(t):
    R = 16 + 94 * ease(t); fade = 1 - clamp01((t - 0.4) / 0.6); w = 14 * (1 - t) + 3
    ring(haze(W, 0.55 * fade, 0.0), R, w * 3.2, z=-1.0, n=96)   # gaussian-soft falloff either side
    ring(soft(W, fade, core=W[2]), R, w, z=0.0, n=96)
    ring(soft(W, fade), R + w * 0.2, max(w * 0.25, 1.5), z=0.2, n=96)
    disc(haze(W, 0.18 * fade, 0.3, t), R * 0.95, z=-2.0)


# ---------- melee slash smears ----------
def smear(t, span, r_in, r_out, ink_w, fade_mul=1.0, skew=0.7):
    a0, a1, head, tail, wid, fade = sweep(t, span)
    if head - tail < 0.05: return a0, a1, head, tail, wid, 0.0
    fade *= fade_mul; r1 = r_out - (r_out - r_in) * wid
    arc(haze(W, 0.35 * fade, 0.3, t), r1 - 10, r_out + 4, tail, head, -1.5, 64, True, skew=skew)
    arc(blade(W, fade, 0.15, t), r1, r_out, tail, head, 0.0, 72, True, skew=skew)
    arc(ink(INK, 0.95 * fade), r1 - ink_w, r1 + 1, tail + (head - tail) * 0.06, head, -1.0, 64, True, skew=0.6)
    return a0, a1, head, tail, wid, fade


@sheet(D, "slash_smear_light", 256, 6, 24, "mix", True, "slash")
def slash_light(t):
    smear(t, deg(150), 50, 102, 5)


@sheet(D, "slash_smear_heavy", 384, 8, 24, "mix", True, "slash")
def slash_heavy(t):
    a0, a1, head, tail, wid, fade = smear(t, deg(200), 52, 168, 9, skew=0.55)
    if not fade: return
    for k, (r, w) in enumerate(((176, 2.4), (184, 1.8), (44, 2.2), (34, 1.6))):   # tapered speed streaks
        l0 = tail + (head - tail) * (0.2 + 0.1 * k); l1 = head - (head - tail) * (0.04 + 0.06 * k)
        if l1 > l0: arc(soft(W, fade * (0.75 - 0.12 * k), alpha=((0, 0), (0.4, 1), (1, 1))), r - w, r + w, l0, l1, 0.5, 48, True)


@sheet(D, "slash_smear_360_spin", 384, 8, 24, "mix", True, "slash")
def slash_spin(t):
    span = tau * 1.15; a0, a1 = -span / 2, span / 2
    head = a0 + span * ease(t / 0.55); tail = a0 + span * clamp01((t - 0.15) / 0.85) ** 1.1
    fade = 1 - 0.85 * clamp01((t - 0.55) / 0.45) ** 1.5; wid = 1 - 0.5 * clamp01((t - 0.35) / 0.65)
    if head - tail < 0.05: return
    r1 = 170 - 96 * wid
    arc(haze(W, 0.35 * fade, 0.3, t), r1 - 12, 174, tail, head, -1.5, 120, True, skew=0.6)
    arc(blade(W, fade, 0.15, t), r1, 170, tail, head, 0.0, 120, True, skew=0.6)
    arc(ink(INK, 0.95 * fade), r1 - 8, r1 + 1, tail + (head - tail) * 0.05, head, -1.0, 120, True, skew=0.6)
    for k in range(3):                                   # vortex ribbons curling into the centre
        b = head - 0.6 - 0.9 * k
        pts = [polar(r1 * (1 - 0.7 * j / 14), b - 1.6 * j / 14) for j in range(15)]
        line(soft(W, fade * (0.7 - 0.15 * k), noise=0.3, t=t), pts, 10 - 2 * k, lambda u: (1 - u) ** 0.7, 0.4, 1)


# ---------- pooled projectiles and the beam ----------
@sheet(D, "proj_bolt_loop", (128, 64), 6, 18, "add", True, "projectile", loop=True)
def proj_bolt(t):
    line(haze(W, 0.45, 0.3, t), [(-60, 0), (34, 0)], 22, COMET, -1.0)
    line(soft(W), [(-60, 0), (38, 0)], 7, COMET, 0.0)
    line(soft(W), [(28, 0), (52, 0)], 9, DIAMOND, 1.0)
    for k in range(3):
        ph = (t + k / 3) % 1; x = 24 - 80 * ph; y = (-1) ** k * (4 + 3 * k)
        line(soft(W, sin(math.pi * ph) * 0.6), [(max(x - 18, -60), y), (x, y)], 1.5, COMET, 0.3)


@sheet(D, "proj_wave_crescent", 128, 6, 18, "mix", True, "projectile", loop=True)
def proj_wave(t):
    cx = -22
    arc(haze(W, 0.3, 0.4, t), 22, 48, deg(-72), deg(72), -1.5, 48, True, (cx, 0))
    arc(blade(W, 0.95, 0.3, t), 30, 44, deg(-68), deg(68), 0.0, 56, True, (cx, 0))
    arc(ink(INK, 0.9), 26, 31, deg(-58), deg(58), -1.0, 48, True, (cx, 0))      # dark-ink trailing edge
    for k in range(4):
        ph = (t + k / 4) % 1; y = (-27 + 18 * k); x = 18 - 60 * ph
        line(soft(W, sin(math.pi * ph) * 0.5), [(max(x - 20, -58), y), (x, y)], 1.6, COMET, 0.3)


@sheet(D, "proj_shard_loop", (128, 64), 6, 18, "add", True, "projectile", loop=True)
def proj_shard(t):
    line(haze(W, 0.4, 0.3, t), [(-58, 0), (20, 0)], 20, COMET, -1.0)
    line(soft(W, 0.7), [(-56, 0), (16, 0)], 4, COMET, -0.5)
    tilt = 6 * sin(tau * t)                              # the facets catch the light as it tumbles
    body = [(-4, -tilt * 0.3), (46, tilt * 0.3)]
    line(soft(W, 0.85, core=W[2]), body, 16, DIAMOND, 0.0)
    line(glow([(0, W[1]), (1, W[0])], alpha=[(0, 0), (0.5, 0.6), (1, 0.6)], across="edge", boost=0), body, 16, DIAMOND, 0.3)
    line(soft(W, 1.0), [(2, tilt * 0.5), (44, tilt * 0.2)], 2.2, DIAMOND, 0.6)  # bright facet edge
    twinkle(W, 30 + 10 * sin(tau * t), 2, 6, 0.6 + 0.4 * cos(tau * t), tau * t / 4, 1.0)


@sheet(D, "proj_wisp_comet", (128, 64), 8, 20, "add", True, "projectile", loop=True)
def proj_wisp(t):
    line(haze(W, 0.45, 0.4, t), [(-60, 0), (30, 0)], 26, COMET, -1.0)
    for s in (0.0, 0.5):                                 # undulating comet ribbon
        pts = [(x, 9 * sin(tau * (x / 48 - t + s)) * (x + 60) / 90) for x in range(-58, 31, 4)]
        line(soft(W, 0.75, core=W[2]), pts, 4, COMET, 0.3 if s else -0.3, 1)
    disc(haze(W, 0.6, 0.2, t), 18, (30, 0), 0.5)
    disc(soft(W, 1.0, "inner"), 9 + sin(tau * t), (30, 0), 1.0)


@sheet(D, "proj_vortex_orb", 128, 8, 18, "add", True, "projectile", loop=True)
def proj_vortex(t):
    disc(haze(W, 0.5, 0.3, t), 40, z=-1.5)
    disc(soft(W, 0.95, "inner", 0.35, t, core=W[2]), 20, z=0.0)
    for k, (r, sy, base) in enumerate(((34, 0.32, 0.4), (30, 0.42, -0.9))):    # two tilted rings turning
        phi = base + math.pi * t * (1 if k == 0 else -1)                        # ellipse is two-fold: half a turn loops
        pts = [(r * cos(u) * cos(phi) - r * sy * sin(u) * sin(phi), r * cos(u) * sin(phi) + r * sy * sin(u) * cos(phi))
               for u in [tau * j / 48 for j in range(49)]]
        line(soft(W, 0.85, core=W[2]), pts, 3, EVEN, 0.5 + 0.2 * k, 1)
    for k in range(3):                                   # swirl arcs
        a = tau * (k / 3 + t / 3); arc(blade(W, 0.6, 0.2, t), 42, 50, a, a + deg(70), 0.3, 24, True)


@sheet(D, "lightning_beam_strip", (256, 64), 6, 20, "add", False, "beam", loop=True, tile=True)
def lightning_beam(t):
    c = ("#ffe853", "#d98a14", "#fffbe0", "#ffffff")
    line(haze(c, 0.45, 0.0), [(-140, 0), (140, 0)], 26, EVEN, -1.0, 8)
    f = round(t * 6)                                     # fresh crackle each frame; both ends pinned to y 0 so it tiles
    for k, (amp, w) in enumerate(((11, 3.2), (7, 2.0))):
        rng = rng_for("beam", f, k)
        pts = [(-128 + 16 * i, 0 if i in (0, 16) else rng.uniform(-amp, amp)) for i in range(17)]
        pts = [(-144, 0)] + pts + [(144, 0)]
        line(soft(c, 1.0 - 0.3 * k), pts, w, EVEN, 0.5 - 0.2 * k, 2)
        for _ in range(2):                               # side forks
            i = rng.randrange(2, 15); x, y = pts[i + 1]
            line(soft(c, 0.7), jag(rng, (x, y), (x + rng.uniform(-14, 14), y + rng.choice((-1, 1)) * rng.uniform(12, 20)), 3, 4), 1.6, SPIKE, 0.4, 2)
    line(soft(c, 0.9), [(-140, 0), (140, 0)], 1.6, EVEN, 0.8, 8)


# ---------- ground trap (42 deg pitch) ----------
@sheet(D, "frost_crystal_trap_shatter", 256, 10, 20, "mix", False, "trap")
def frost_trap(t):
    rng = rng_for("frost_trap"); trig = 0.35            # crystals stand, then shatter at trig
    cy = -30                                             # the trap's floor centre sits low so the crystals fit above it
    crystals = [(rng.uniform(-44, 44), rng.uniform(-30, 30), rng.uniform(70, 110), rng.uniform(-0.3, 0.3)) for _ in range(7)]
    crystals.sort(key=lambda c: -c[1])                   # back to front
    if t < trig:
        k = t / trig
        disc(haze(ICE, 0.45, 0.6, t), 70, (0, cy), -2.0, sy=cos(PITCH))
        ground_ring(soft(ICE, 0.7, core=ICE[2]), 70, 3, (0, cy), -1.5)
        for i, (x, y, h, lean) in enumerate(crystals):
            bx, by = gp(x, y); bx, by = bx, by + cy; hh = h * (0.9 + 0.1 * sin(tau * k))
            tx, ty = bx + lean * hh, by + hh * sin(PITCH)
            body = [(bx, by), (tx, ty)]; z = 0.1 * i
            line(glow([(0, ICE[1]), (0.6, ICE[0]), (1, ICE[2])], alpha=[(0, 0.4), (1, 0.9)], across="edge", boost=0.5), body, 24, DIAMOND, z)
            line(soft(ICE, 0.9), [(bx + 2, by + 4), (tx, ty)], 2.2, DIAMOND, z + 0.05)     # bright facet ridge
        twinkle(ICE, crystals[3][0], cy + 60, 8 + 5 * sin(tau * k), 0.8, 0, 2.0)
        return
    k = (t - trig) / (1 - trig); fade = 1 - clamp01((k - 0.4) / 0.6)
    if k < 0.35: disc(soft(ICE, 1 - k / 0.35, "inner"), 50 * (1 - k), (0, cy + 20), 2.0)     # burst flare
    star(ICE, 70 * (1 - k) + 10, 8 * (1 - k) + 2, fade * (1 - k), deg(10), 1.8, at=(0, cy + 20))
    ground_ring(soft(ICE, fade, core=ICE[2]), 30 + 80 * ease(k), 6 * (1 - k) + 2, (0, cy), -1.0)
    disc(haze(ICE, 0.4 * fade, 0.6, t), 40 + 70 * ease(k), (0, cy), -2.0, sy=cos(PITCH))
    for i in range(16):                                  # faceted shards flung out and falling
        a = tau * i / 16 + rng.uniform(-0.2, 0.2); d = 20 + 90 * ease(k) * rng.uniform(0.6, 1.0)
        h = 70 * sin(math.pi * clamp01(k * 1.1)) * rng.uniform(0.5, 1.0) + 10
        x, y = gp(*polar(d, a), h); y += cy; spin = a + 3 * k * (1 if i % 2 else -1); ln = rng.uniform(10, 18) * (1 - 0.3 * k)
        line(glow([(0, ICE[1]), (1, ICE[2])], alpha=[(0, 0.5), (1, 0.9)], across="edge", fade=fade, boost=0.5),
             [polar(ln / 2, spin + math.pi, (x, y)), polar(ln / 2, spin, (x, y))], 7, DIAMOND, 1.0)


assert len(FX) == 14, len(FX)
main()
write_manifest(META)
