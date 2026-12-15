"""Shared Blender helpers for the effect builds (build_elements.py, build_formulas.py).

Import it after claim(), with the Rift Hound file open: shapes are built in sprite pixels in the camera plane and rendered at 4x.
"""
import math, os
import bpy
from mathutils import Vector as V

from mob_parts import Geo, add

sc = bpy.context.scene
tau, sin, cos = math.tau, math.sin, math.cos
CAM = sc.camera.matrix_world.to_3x3(); RIGHT, UP, TO_CAM = (CAM @ V(a) for a in ((1, 0, 0), (0, 1, 0), (0, 0, 1)))
MID = V((0, 0, 0.80))
ORTHO = sc.camera.data.ortho_scale                       # 128 px cell at 512 px
U = ORTHO / 128                                          # one sprite pixel in Blender units
shots, cells = {}, {}


def P(x, y, z=0.0):
    """Point in sprite pixels: x right, y up, z towards the camera."""
    return MID + (RIGHT * x + UP * y + TO_CAM * z) * U


def v3(p): return V((p[0], p[1], p[2] if len(p) > 2 else 0.0))


def fit(p, lim):
    """Pulls a point back inside the cell so nothing touches its edge."""
    p = v3(p); flat = V((p.x, p.y, 0))
    return tuple(p if flat.length <= lim else V((p.x * lim / flat.length, p.y * lim / flat.length, p.z)))


def part(shot, geo, mat, group):
    if geo.v: shots.setdefault(shot, []).append(add(f"{shot}_{len(shots.get(shot, []))}", geo, mat, group, None, False))


def tube(g, pts, radii, seg=6):
    pts = [v3(p) for p in pts]
    keep = [0] + [i for i in range(1, len(pts)) if (pts[i] - pts[i - 1]).length > 0.05]
    if len(keep) < 2: return
    g.tube([P(*pts[i]) for i in keep], [max(radii[i], 0.05) * U for i in keep], seg)


def blob(g, c, r, wob=0.0, ph=0.0, seg=10, zs=1.0):
    """Lumpy ball; wob shakes the radius so flames never hold one shape, zs flattens it towards the camera."""
    if r <= 0.2: return
    c = v3(c)
    g.rings([[P(*(c + V((sin(a) * cos(tau * k / seg), sin(a) * sin(tau * k / seg), cos(a) * zs)) * r * (1 + wob * sin(3 * tau * k / seg + ph + 2 * a))))
              for k in range(seg)] for a in (0.15, 0.6, 1.2, math.pi / 2, 1.95, 2.55, math.pi - 0.15)])


def splat(g, c, r, seed=0.0, zs=0.18, seg=28):
    """Flat irregular puddle lying on the floor."""
    if r <= 0.5: return
    c = v3(c); rr = lambda th: r * (1 + 0.09 * sin(5 * th + seed) + 0.05 * sin(11 * th + 2 * seed))
    g.rings([[P(*(c + V((sin(a) * cos(tau * k / seg) * rr(tau * k / seg), sin(a) * sin(tau * k / seg) * rr(tau * k / seg), cos(a) * r * zs))))
              for k in range(seg)] for a in (0.2, 0.7, 1.2, math.pi / 2, 1.95, 2.45, math.pi - 0.2)])


def arc(g, c, R, r, a0=0.0, a1=tau, n=48, z=0.0):
    """Thin tube along a circle from angle a0 to a1."""
    m = max(3, int(n * abs(a1 - a0) / tau) + 1); c = v3(c)
    tube(g, [(c.x + R * cos(a0 + (a1 - a0) * i / (m - 1)), c.y + R * sin(a0 + (a1 - a0) * i / (m - 1)), z) for i in range(m)], [r] * m, 5)


def crystal(g, a, b, r, seg=6, turn=0.0, mid=0.3):
    """Faceted bipyramid from a to b, widest at mid; turn spins its facets."""
    a, b = v3(a), v3(b); d = b - a
    if d.length < 0.3 or r <= 0.1: return
    u = d.cross(V((0, 0, 1)))
    u = u.normalized() if u.length > 1e-6 else V((1, 0, 0)); w = d.cross(u).normalized()
    ring = lambda c, rr: [P(*(c + (u * cos(tau * k / seg + turn) + w * sin(tau * k / seg + turn)) * rr)) for k in range(seg)]
    g.rings([ring(a, 0.05), ring(a + d * mid, r), ring(b, 0.05)])


def snowflake(g, c, arm, rot=0.0, r=0.7):
    c = v3(c)
    for k in range(3):
        d = V((cos(rot + k * tau / 6), sin(rot + k * tau / 6), 0)) * arm
        tube(g, [c - d, c, c + d], [r, r, r], 4)


def leaf(g, c, ang, size=1.8):
    d = V((cos(ang), sin(ang), 0.4)) * size; c = v3(c)
    crystal(g, c - d, c + d, size * 0.7, 4, ang, 0.5)


def zap(g, rng, start, ang, n, step, jit, r, lim, branch=0.0):
    """Jagged electric arc; random turns at every step and side branches."""
    p = v3(start); pts = [tuple(p)]; heads = []
    for _ in range(n):
        ang += rng.uniform(-jit, jit)
        p = v3(fit(p + V((cos(ang), sin(ang), 0)) * step * rng.uniform(0.7, 1.25), lim)); pts.append(tuple(p)); heads.append(ang)
    tube(g, pts, [r] * len(pts), 4)
    for pt, a in zip(pts[1:-1], heads):
        if rng.random() < branch: zap(g, rng, pt, a + rng.choice((-1, 1)) * rng.uniform(0.5, 1.1), max(1, n // 2), step * 0.8, jit, r * 0.8, lim)


def render_all(raw, out, id_mat, open_shot):
    """Renders every shot (colour + object-ID) into raw, then saves the .blend opened on open_shot."""
    os.makedirs(raw, exist_ok=True)
    for shot, size in cells.items():
        sc.render.resolution_x = sc.render.resolution_y = size * 4; sc.camera.data.ortho_scale = ORTHO * size / 128
        for s, obs in shots.items():
            for ob in obs: ob.hide_render = s != shot
        for ids in (False, True):
            sc.view_layers[0].material_override = bpy.data.materials[id_mat] if ids else None
            sc.eevee.taa_render_samples = 1 if ids else 8; sc.render.filter_size = 0.0 if ids else 1.0
            sc.render.filepath = os.path.join(raw, shot + ("_id.png" if ids else ".png")); bpy.ops.render.render(write_still=True)
    sc.view_layers[0].material_override = None; sc.camera.data.ortho_scale = ORTHO * cells[open_shot] / 128
    for s, obs in shots.items():
        for ob in obs: ob.hide_viewport = ob.hide_render = s != open_shot
    bpy.ops.wm.save_as_mainfile(filepath=out, compress=True)
