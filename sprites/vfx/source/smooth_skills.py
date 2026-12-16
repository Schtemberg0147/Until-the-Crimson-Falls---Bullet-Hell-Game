"""Shared defence, mobility and skill VFX (Prompt F2, phase 2): parry / block domes, perfect parry, guard break, dash,
veil rune, charge glint, aegis pulse, ult telegraph.

Writes vfx/skills/*.png and their entries in vfx/vfx_manifest.json. Domes stand on the 42 deg floor (gp()); the rest is
top-down. Tintable sheets are near-white so Godot's modulate colours them. Run through build_smooth.sh skills.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from render_smooth_vfx import *

D = "skills"
W = ("#eeeef4", "#8e8e9c", "#ffffff", "#ffffff")         # tintable
GOLD = ("#ffd95a", "#c98a1c", "#fff6dc", "#ffffff")
HEX = ("#8b05f2", "#3d0278", "#d7a8ff", "#f6ecff")
VIOLET = ("#ae59ff", "#5a24b8", "#e6ccff", "#ffffff")


# ---------- parry and block ----------
@sheet(D, "parry_runic_dome", 256, 8, 18, "add", False, "shield", loop=True)
def parry_dome(t):
    R, cy = 92, -24
    dome_shell(GOLD, R, cy, 1.0, t)
    for k in range(2):                                   # shimmer bands climbing the dome
        ph = (t + k / 2) % 1; h = R * ph
        rr = (R * R - h * h) ** 0.5
        pts = [(cos(a) * rr, cy + h * sin(PITCH) + sin(a) * rr * cos(PITCH)) for a in [math.pi * j / 32 for j in range(33)]]
        line(soft(GOLD, sin(math.pi * ph) * 0.7, core=GOLD[2]), pts, 2.5, EVEN, 0.6, 1)
    ground_ring(soft(GOLD, 1.0, core=GOLD[2]), R, 5, (0, cy), 0.4)
    for i in range(12):                                  # runic rim turning along the base
        a = tau * (i / 12 + t / 12); x, y = gp(*polar(R + 12, a)); glyph(GOLD, x, y + cy, 0.8, i % 4, 0.9, a, 0.9)


@sheet(D, "block_hex_dome", 256, 8, 18, "mix", False, "shield", loop=True)
def block_dome(t):
    R, cy = 92, -24
    dome_shell(HEX, R, cy, 0.9, t)
    inside = lambda x, y: (x / R) ** 2 + ((y - cy) / (R if y > cy else R * cos(PITCH))) ** 2 < 0.8
    s = 15                                               # hex cell size
    for q in range(-7, 8):
        for rr in range(-7, 8):
            x = s * 1.5 * q; y = cy + s * 3 ** 0.5 * (rr + q / 2) * 0.85
            if not inside(x, y): continue
            d = math.hypot(x, y - cy) / R
            pulse = 0.25 + 0.75 * max(0.0, cos(tau * (d - t))) ** 4     # energy ripples out through the cells
            pts = [polar(s * 0.92, deg(60) * j, (x, y)) for j in range(7)]
            line(soft(HEX, 0.85 * pulse, core=HEX[2]), [(px, cy + (py - cy) * 0.85) for px, py in pts], 2.0, EVEN, 0.3, 1)
    ground_ring(soft(HEX, 0.9, core=HEX[2]), R, 4, (0, cy), 0.4)


@sheet(D, "perfect_parry_starburst", 384, 10, 24, "add", False, "burst")
def perfect_parry(t):
    k = ease(t); fade = 1 - clamp01((t - 0.3) / 0.7)
    if t < 0.4: disc(soft(GOLD, 1 - t / 0.4, "inner"), 90 * (1 - t), z=2.0)
    disc(haze(GOLD, 0.55 * fade, 0.3, t), 40 + 70 * k, z=-1.5)
    star(GOLD, 160 * (1 - 0.35 * t) + 10, 16 * (1 - 0.5 * t), fade, deg(5), 1.0, 8, 0.45)
    star(("#ffffff", "#ffe9a8", "#ffffff", "#ffffff"), 90 * (1 - 0.5 * t) + 6, 8 * (1 - 0.5 * t), fade, deg(27.5), 1.2, 4, 0.5)
    for j in range(3):                                   # radial shockwave ripples
        rr = 24 + 156 * ease(t - 0.1 * j)
        if rr > 26: band(GOLD, rr, (10 - 3 * j) * (1 - t) + 2, fade * (1 - 0.25 * j), 0.3 - 0.1 * j)
    rng = rng_for("perfect_parry")
    for i in range(18):
        a = rng.uniform(0, tau); r = min(30 + 150 * k * rng.uniform(0.6, 1.0), 176)
        spark(GOLD, *polar(r, a), a, 14 * (1 - t) + 5, 3, fade, 1.5)


@sheet(D, "guard_break_shatter", 256, 8, 24, "mix", False, "burst")
def guard_break(t):
    R, cy = 92, -24; rng = rng_for("guard_break")
    if t < 0.25:                                         # cracks race over the dome
        k = t / 0.25
        dome_shell(HEX, R, cy, 1.0, t)
        for i in range(6):
            a = deg(20) + deg(140) * i / 5; end = (cos(a) * R * k, cy + sin(a) * R * k)
            line(soft(("#f6ecff", HEX[0], "#ffffff", "#ffffff"), 1.0), jag(rng, (0, cy + 20), end, 5, 7), 2.5, SPIKE, 1.0, 1)
        return
    k = (t - 0.25) / 0.75; fade = 1 - clamp01((k - 0.35) / 0.65)
    if k < 0.3: disc(soft(VIOLET, 1 - k / 0.3, "inner"), 60 * (1 - k), (0, cy + 30), 2.0)
    for i in range(18):                                  # dome shards flung out, tumbling, falling
        a = deg(10) + deg(160) * rng.random() if i < 12 else rng.uniform(0, tau)
        x0, y0 = cos(a) * R * 0.8, cy + sin(a) * R * (0.8 if sin(a) > 0 else 0.6)
        d = 90 * ease(k) * rng.uniform(0.6, 1.0); x = x0 + cos(a) * d; y = y0 + sin(a) * d * 0.7 - 60 * k * k
        x = min(max(x, -108), 108); y = min(max(y, -108), 100); spin = rng.uniform(0, tau) + 4 * k * (1 if i % 2 else -1); s = rng.uniform(8, 15)
        p0, p1, p2 = polar(s, spin, (x, y)), polar(s * 0.8, spin + 2.3, (x, y)), polar(s * 0.9, spin + 4.1, (x, y))
        ribbon([p0, p0], [p1, p2], glow([(0, "#f6ecff"), (0.6, HEX[2]), (1, HEX[0])], alpha=[(0, 0.95), (1, 0.6)],
                                        across="edge", fade=fade, boost=0.6))
    ground_ring(soft(HEX, fade * (1 - k), core=HEX[2]), R + 20 * k, 4, (0, cy), 0.0)


# ---------- mobility and shared runes ----------
@sheet(D, "dash_spirit_ribbon", (192, 128), 6, 24, "add", True, "dash")
def dash_ribbon(t):
    head = -70 + 150 * ease(t / 0.45); tail = -88 + 150 * clamp01((t - 0.15) / 0.85) ** 1.2
    fade = 1 - clamp01((t - 0.55) / 0.45) ** 1.3
    if t < 0.35: disc(haze(W, 0.6 * (1 - t / 0.35), 0.5, t), 22, (-64, 0), -1.0)     # push-off puff
    if head - tail > 4:
        for s, amp, w in ((0.0, 12, 16), (0.5, 8, 9)):   # two spirit ribbons weaving
            pts = [(x, amp * sin(tau * (x / 90 + s + t)) * (1 - abs(x) / 120)) for x in
                   [tail + (head - tail) * j / 24 for j in range(25)]]
            line(soft(W, fade * (0.9 if s == 0 else 0.7), core=W[2]), pts, w, COMET, 0.3 - s, 1)
        line(haze(W, 0.4 * fade, 0.3, t), [(tail, 0), (head, 0)], 44, COMET, -1.5)
    for k in range(6):                                   # speed streaks
        y = -40 + 16 * k; x1 = head - 20 - 14 * (k % 3); x0 = max(x1 - 60, -84)
        if x1 > x0: line(soft(W, fade * 0.55), [(x0, y), (x1, y)], 1.8, COMET, 0.5)


def rune_sigil(R, t, fade=1.0):
    disc(haze(VIOLET, 0.25 * fade, 0.4, t), R, z=-2.0)
    band(VIOLET, R, 4, fade)
    band(GOLD, R * 0.74, 2.5, fade * 0.85, 0.1)
    for i in range(10):
        a = tau * (i / 10 + t / 10); glyph(GOLD, *polar(R * 0.87, a), R / 110, i % 4, 0.85 * fade, a, 0.5)
    triangle(VIOLET, R * 0.6, tau * t / 3, 0.85 * fade, 0.3, 3)
    triangle(GOLD, R * 0.6, math.pi - tau * t / 3, 0.85 * fade, 0.2, 3)
    disc(soft(VIOLET, 0.8 * fade, "inner"), R * 0.12, z=1.0)


@sheet(D, "veil_rune_loop", 192, 8, 16, "add", False, "rune", loop=True)
def veil_rune(t):
    rune_sigil(80, t)


@sheet(D, "veil_rune_detonate", 320, 10, 22, "add", False, "burst")
def veil_detonate(t):
    rng = rng_for("veil_detonate")
    if t < 0.4: rune_sigil(80 * (1 + 0.4 * t / 0.4), t, 1 - t / 0.4)          # the sigil flares out as it blows
    burst(VIOLET, t, 120, rng, 10, 1.2)
    for i in range(14):
        a = rng.uniform(0, tau); r = min(40 + 110 * ease(t) * rng.uniform(0.6, 1.0), 148)
        twinkle(("#ffffff", VIOLET[0], "#ffffff", "#ffffff"), *polar(r, a), 6 * (1 - t) + 2, clamp01(1.1 - t), a, 1.5)


# ---------- charge and shared AoE ----------
@sheet(D, "weapon_charge_glint", 192, 8, 20, "add", True, "charge")
def charge_glint(t):
    rng = rng_for("charge_glint")
    if t < 0.7:                                          # energy ring condensing
        k = t / 0.7; R = 62 - 50 * ease(k)
        band(W, R, 3 + 3 * k, 0.6 + 0.4 * k)
        for i in range(10):
            a = tau * i / 10 + rng.uniform(-0.2, 0.2); r = R + 20 * (1 - k) * rng.uniform(0.5, 1.0)
            spark(W, *polar(r, a), a + math.pi, 10 * (1 - k) + 4, 2.2, 0.9, 1.0)
        disc(soft(W, 0.3 + 0.6 * k, "inner"), 6 + 6 * k, z=1.5)
        return
    k = (t - 0.7) / 0.3                                  # full charge: a 4-point star glint
    star(W, 62 * (0.6 + 0.4 * ease(k)), 8, 1 - 0.5 * k, deg(45) * k * 0.3, 1.0, 4, 0.35)
    disc(soft(W, 1 - 0.4 * k, "inner"), 14, z=1.5)
    disc(haze(W, 0.5, 0.2, t), 34, z=-1.0)


@sheet(D, "aegis_pulse_wave", 384, 10, 24, "add", False, "shockwave")
def aegis_pulse(t):
    R = 30 + 150 * ease(t); fade = 1 - clamp01((t - 0.45) / 0.55)
    if t < 0.3: disc(soft(GOLD, 1 - t / 0.3, "inner"), 70 * (1 - t), z=2.0)
    disc(haze(GOLD, 0.25 * fade, 0.4, t), R * 0.95, z=-2.0)
    band(GOLD, R, 16 * (1 - t) + 4, fade, 0.5, t=t, noise=0.2)
    band(GOLD, R * 0.82, 4, fade * 0.6, 0.3)
    for i in range(16):                                  # glints riding the wavefront
        a = tau * i / 16 + 0.1; twinkle(GOLD, *polar(R, a), 6 * fade + 2, fade, a, 1.0)


@sheet(D, "ult_telegraph_ring", 256, 8, 18, "add", True, "telegraph", loop=True)
def ult_telegraph(t):
    disc(haze(W, 0.16, 0.4, t), 108, z=-2.0)
    band(W, 108, 4, 0.95)
    for i in range(12):                                  # runic ring, one rune-step per loop
        a = tau * (i / 12 + t / 12); glyph(W, *polar(96, a), 0.8, i % 4, 0.8, a, 0.5)
    for j in range(3):                                   # rings compressing inwards, endlessly
        ph = (t + j / 3) % 1; r = 88 * (1 - ph) + 8
        ring(soft(W, 0.85 * sin(math.pi * ph) ** 0.6, core=W[2]), r, 3, z=0.2)
    for i in range(4):
        a = deg(45) + tau * i / 4
        line(soft(W, 0.8), [polar(80, a), polar(60, a)], 4, SPIKE, 0.5)
    disc(soft(W, 0.6, "inner"), 8, z=1.0)


assert len(FX) == 10, len(FX)
main()
write_manifest(META)
