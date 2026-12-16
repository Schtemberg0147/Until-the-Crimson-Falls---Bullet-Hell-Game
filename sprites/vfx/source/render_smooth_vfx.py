"""Smooth HD-2D attack VFX: anti-aliased Blender EEVEE flipbooks, never pixelized (no combat_pixelize.py).

Open a character's .blend so the camera (pitch and world scale) is the one their combat strips use: an effect built
around the origin at floor height lines up 1:1 with the character's swing. Every effect is a horizontal 1 x N RGBA
strip saved to <out_dir>/<folder>/<name>.png.

In Godot: texture_filter = TEXTURE_FILTER_LINEAR, CanvasItemMaterial light_mode = LIGHT_MODE_UNSHADED,
blend_mode = BLEND_MODE_ADD for glows, orbs and halos, BLEND_MODE_MIX for ink-rimmed slash smears.

usage: bash vfx/source/build_smooth.sh <character> [name1,name2]  (runs smooth_<character>.py in Blender)

Add an effect with the @fx decorator: build(t) gets the frame's time (loops: f/n, so the last frame leads back into
the first; one-shots: (f + 0.5)/n) and makes its meshes with ribbon() / arc() / ring() / disc() / line() and the
glow() / ink() materials. Shapes are given in sprite pixels in the camera plane (x right, y up, z towards the camera,
0,0 = the cell centre, as vfx_parts.py does), so rings stay round on screen. Everything built for a frame is removed
before the next one. A character's effects live in their own file (smooth_frey.py, ...), which imports this and
calls main().
"""
import math, os, random, sys, zlib
import bpy
import numpy as np
from mathutils import Vector as V

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT, RAW = ARGS[0], ARGS[1]
ONLY = ARGS[ARGS.index("--only") + 1].split(",") if "--only" in ARGS else None

sc = bpy.context.scene
ORTHO = sc.camera.data.ortho_scale                       # the base 128 px character cell
PX = ORTHO / 128                                         # one sprite pixel in Blender units
_cam = sc.camera.matrix_world.to_3x3()
RIGHT, UP, TO_CAM = (_cam @ V(a) for a in ((1, 0, 0), (0, 1, 0), (0, 0, 1)))
MID = sc.camera.location - TO_CAM * 10.0                 # the cell centre, 10 units in front of the camera
tau, sin, cos, deg = math.tau, math.sin, math.cos, math.radians
FX = {}                                                  # name -> (folder, cell, frames, loop, build)
_made = []                                               # datablocks of the current frame


def fx(folder, name, cell=256, frames=6, loop=False, tile=False):
    """cell: size, or (width, height) for a strip cell; tile: art runs off the left / right edges on purpose."""
    def reg(build):
        build.tile = tile
        FX[name] = (folder, cell, frames, loop, build); return build
    return reg


META = {}                                                # name -> manifest fields, for write_manifest()


def sheet(folder, name, cell, frames, fps, blend, tintable, kind, loop=False, tile=False):
    """fx() for a sheet that also goes into vfx_manifest.json."""
    META[name] = dict(fps=fps, blend=blend, tintable=tintable, kind=kind)
    return fx(folder, name, cell, frames, loop, tile)


def P(x, y, z=0.0):
    return MID + (RIGHT * x + UP * y + TO_CAM * z) * PX


# ---------- render setup ----------
def setup():
    for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try: sc.render.engine = engine; break
        except TypeError: pass
    sc.render.film_transparent = True
    sc.eevee.taa_render_samples = 16
    sc.render.filter_size = 1.5                          # smooth edges, never 0.0
    try: sc.view_settings.view_transform = "Standard"    # exact hex colours; save() applies the same sRGB curve
    except TypeError: pass
    sc.view_settings.look = "None"
    s = sc.render.image_settings
    if hasattr(s, "media_type"): s.media_type = "IMAGE"
    s.file_format, s.color_mode, s.color_depth = "OPEN_EXR", "RGBA", "16"   # EXR keeps the glow where alpha is 0
    for ob in sc.objects:
        if ob.type != "CAMERA": ob.hide_render = True    # the character itself is not in the VFX

    ng = bpy.data.node_groups.new("SmoothVFXGlow", "CompositorNodeTree")
    ng.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
    rl, glare, out = (ng.nodes.new(t) for t in ("CompositorNodeRLayers", "CompositorNodeGlare", "NodeGroupOutput"))
    glare_set(glare)
    ng.links.new(rl.outputs["Image"], glare.inputs["Image"]); ng.links.new(glare.outputs[0], out.inputs[0])
    sc.compositing_node_group = ng
    sc.render.use_compositing = True


def glare_set(g):
    """Fog glow, threshold 0.85, full strength (old mix 0.0), size 7 or its 0-1 equivalent."""
    def put(names, *values):
        for sock in g.inputs:
            if sock.name in names:
                for v in values:
                    try: sock.default_value = v; return
                    except (TypeError, ValueError): pass
    put(("Type",), "FOG_GLOW", "Fog Glow")
    put(("Threshold", "Highlights Threshold"), 0.85)
    put(("Strength",), 1.0)
    size = next((s for s in g.inputs if s.name == "Size"), None)
    if size is not None:
        size.default_value = 0.72 if size.bl_rna.properties["default_value"].hard_max <= 1 else 7


# ---------- materials ----------
def rgb(hexcode):
    """'#ffe299' -> linear RGB."""
    c = [int(hexcode.lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c]


def _material(name):
    m = bpy.data.materials.new(name); m.use_nodes = True; _made.append(m)
    if hasattr(m, "surface_render_method"): m.surface_render_method = "BLENDED"
    else: m.blend_method = "BLEND"
    m.node_tree.nodes.clear()
    return m, m.node_tree.nodes, m.node_tree.links


def _ramp(nodes, stops):
    """stops: (position, hex colour or 0-1 value)."""
    r = nodes.new("ShaderNodeValToRGB"); el = r.color_ramp.elements
    col = lambda c: (*(rgb(c) if isinstance(c, str) else (c, c, c)), 1.0)
    el[0].position, el[0].color = stops[0][0], col(stops[0][1])
    el[1].position, el[1].color = stops[-1][0], col(stops[-1][1])
    for pos, c in stops[1:-1]: el.new(pos).color = col(c)
    return r


def _math(nodes, links, op, a, b=0.0, c=None):
    m = nodes.new("ShaderNodeMath"); m.operation = op
    for sock, v in zip(m.inputs, (a, b) if c is None else (a, b, c)):
        if isinstance(v, (int, float)): sock.default_value = v
        else: links.new(v, sock)
    return m.outputs[0]


def glow(cols, alpha=((0, 0), (0.6, 1), (1, 1)), across="centre", head=0.0, taper=0.0, fade=1.0, noise=0.0, t=0.0,
         grain=5.0, hot=0.8, boost=3.0):
    """Emissive surface. cols / alpha: ramps over the across coordinate a (and colour also over the head heat).

    across: 'edge' a = v (outer edge of an arc hottest), 'centre' / 'inner' a peaks mid-band (rings, lines; disc() puts
    its centre mid-band, so on a disc that is its middle). head > 0 cools the tail end (heat = a * (1 - head + head * u)); taper fades the first part of u (tails).
    noise breaks the alpha into wisps (1 = fully broken), t moves it round a circle so loops stay seamless.
    Only heat past hot is pushed over 1 (boost), so the white core blooms and the mid band keeps its hue."""
    m, n, l = _material("glow")
    uv = n.new("ShaderNodeSeparateXYZ"); l.new(n.new("ShaderNodeTexCoord").outputs["UV"], uv.inputs[0])
    u, v = uv.outputs[0], uv.outputs[1]
    a = v if across == "edge" else _math(n, l, "SUBTRACT", 1.0, _math(n, l, "ABSOLUTE", _math(n, l, "MULTIPLY_ADD", v, 2.0, -1.0)))
    heat = _math(n, l, "MULTIPLY", a, _math(n, l, "MULTIPLY_ADD", u, head, 1 - head)) if head else a
    colour = _ramp(n, cols); l.new(heat, colour.inputs[0])
    am = _ramp(n, alpha); l.new(a, am.inputs[0]); al = am.outputs[0]
    if taper:
        tr = _ramp(n, [(0.0, 0), (taper, 1)]); l.new(u, tr.inputs[0]); al = _math(n, l, "MULTIPLY", al, tr.outputs[0])
    if noise:
        off = n.new("ShaderNodeVectorMath"); off.inputs[1].default_value = (0.5 * cos(tau * t), 0.5 * sin(tau * t), 0.0)
        l.new(n.new("ShaderNodeTexCoord").outputs["Object"], off.inputs[0])
        tex = n.new("ShaderNodeTexNoise"); tex.inputs["Scale"].default_value = grain; tex.inputs["Detail"].default_value = 3
        l.new(off.outputs[0], tex.inputs["Vector"])
        g = _ramp(n, [(0.38, 0), (0.62, 1)]); l.new(tex.outputs["Fac"], g.inputs[0])
        al = _math(n, l, "MULTIPLY", al, _math(n, l, "MULTIPLY_ADD", g.outputs[0], noise, 1 - noise))
    al = _math(n, l, "MINIMUM", _math(n, l, "MULTIPLY", al, fade), 1.0)
    em = n.new("ShaderNodeEmission"); l.new(colour.outputs[0], em.inputs["Color"])
    if boost:
        hr = _ramp(n, [(hot, 0), (1.0, 1)]); l.new(heat, hr.inputs[0])
        l.new(_math(n, l, "MULTIPLY_ADD", hr.outputs[0], boost, 1.0), em.inputs["Strength"])
    mix = n.new("ShaderNodeMixShader"); l.new(al, mix.inputs[0])
    l.new(n.new("ShaderNodeBsdfTransparent").outputs[0], mix.inputs[1]); l.new(em.outputs[0], mix.inputs[2])
    l.new(mix.outputs[0], n.new("ShaderNodeOutputMaterial").inputs[0])
    return m


def ink(hexcode="#0f1018", opacity=1.0, taper=0.3):
    """Flat dark back-rim for anime smear slashes; stays under the glare threshold so it never glows."""
    return glow([(0, hexcode), (1, hexcode)], alpha=[(0, opacity), (1, opacity)], taper=taper, boost=0)


# ---------- geometry (sprite pixels, camera plane) ----------
def ribbon(inner, outer, mat, name="fx", v_inner=0.0):
    """Strip between two rows of (x, y[, z]) points. UV: u runs tail (0) -> head (1), v runs inner (0) -> outer (1).
    The object sits at the strip's centre so EEVEE sorts overlapping translucent strips by their z."""
    k = len(inner); pts = [P(*p) for p in inner] + [P(*p) for p in outer]
    c = sum(pts, V()) / len(pts)
    me = bpy.data.meshes.new(name); _made.append(me)
    me.from_pydata([tuple(p - c) for p in pts], [], [(i, i + 1, k + i + 1, k + i) for i in range(k - 1)])
    uvl = me.uv_layers.new()
    for poly in me.polygons:
        for li in poly.loop_indices:
            vi = me.loops[li].vertex_index
            uvl.data[li].uv = ((vi % k) / (k - 1), 1.0 if vi >= k else v_inner)
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me); ob.location = c; sc.collection.objects.link(ob); _made.append(ob)
    return ob


def arc(mat, r_in, r_out, a0, a1, z=0.0, n=48, taper=True, c=(0.0, 0.0), skew=0.8):
    """Crescent (taper: zero width at both ends, widest past the middle; skew < 0.8 moves the widest part to the tail)
    or a band. Angles in radians, 0 = +x, counter-clockwise; a full ring is a1 = a0 + tau."""
    inner, outer = [], []
    for i in range(n):
        u = i / (n - 1); a = a0 + (a1 - a0) * u
        w = math.sin(math.pi * u ** skew) if taper else 1.0
        r1 = r_out - (r_out - r_in) * w
        inner.append((c[0] + cos(a) * r1, c[1] + sin(a) * r1, z)); outer.append((c[0] + cos(a) * r_out, c[1] + sin(a) * r_out, z))
    return ribbon(inner, outer, mat)


def ring(mat, r, w, c=(0.0, 0.0), z=0.0, a0=0.0, a1=tau, n=72):
    return arc(mat, max(r - w / 2, 0), r + w / 2, a0, a1, z, n, False, c)


def disc(mat, r, c=(0.0, 0.0), z=0.0, n=48, sy=1.0):
    """Filled circle (ellipse with sy): v = 0.5 at the centre, 1 at the rim, so 'centre' / 'inner' glow peaks mid-disc."""
    outer = [(c[0] + cos(tau * i / (n - 1)) * r, c[1] + sin(tau * i / (n - 1)) * r * sy, z) for i in range(n)]
    return ribbon([(c[0], c[1], z)] * n, outer, mat, v_inner=0.5)


DIAMOND = lambda u: math.sin(math.pi * u)               # line() width profiles over u (tail 0 -> head 1)
SPIKE = lambda u: 1 - u
COMET = lambda u: u ** 0.6 * min(1.0, (1 - u) * 8)
EVEN = lambda u: 1.0


def line(mat, pts, w, prof=EVEN, z=0.0, sub=4):
    """Polyline ribbon of width w * prof(u) through (x, y) points, subdivided sub times per segment."""
    path = []
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        path += [(x0 + (x1 - x0) * k / sub, y0 + (y1 - y0) * k / sub) for k in range(sub)]
    path.append(tuple(pts[-1]))
    inner, outer, m = [], [], len(path)
    for i, (x, y) in enumerate(path):
        a, b = path[max(i - 1, 0)], path[min(i + 1, m - 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]; d = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / d, dx / d; h = w * prof(i / (m - 1)) / 2
        inner.append((x - nx * h, y - ny * h, z)); outer.append((x + nx * h, y + ny * h, z))
    return ribbon(inner, outer, mat)


def polar(r, a, c=(0.0, 0.0)):
    return (c[0] + cos(a) * r, c[1] + sin(a) * r)


def ease(x):
    x = min(max(x, 0.0), 1.0); return 1 - (1 - x) ** 3


def clamp01(x):
    return min(max(x, 0.0), 1.0)


def mixhex(a, b, k):
    ca, cb = (tuple(int(h.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4)) for h in (a, b))
    return "#" + "".join(f"{round(x + (y - x) * clamp01(k)):02x}" for x, y in zip(ca, cb))


# ---------- shared effect pieces ----------
# Colour tuples: (mid band, deep inner / cooling tone, pale highlight[, white-hot core]).
def blade(c, fade=1.0, noise=0.0, t=0.0):
    """Smear body: deep inner fade -> mid band -> pale -> white razor outer edge, hottest at the leading head."""
    return glow([(0, c[1]), (0.42, c[0]), (0.78, c[0]), (0.9, c[2]), (1, c[3] if len(c) > 3 else "#ffffff")],
                alpha=[(0, 0), (0.3, 0.5), (0.75, 0.95), (1, 1)], across="edge", head=0.12, taper=0.2,
                fade=fade, noise=noise, t=t)


def soft(c, fade=1.0, across="centre", noise=0.0, t=0.0, core=None, alpha=((0, 0), (1, 1)), boost=3.0, taper=0.0):
    """Glow band / disc: mid at its rim, white at its centre line."""
    core = core or (c[3] if len(c) > 3 else "#ffffff")
    return glow([(0, c[0]), (0.6, c[0]), (0.86, c[2]), (1, core)], alpha=alpha, across=across, fade=fade,
                noise=noise, t=t, boost=boost, taper=taper)


def haze(c, fade=1.0, noise=0.6, t=0.0):
    """Translucent mist / bloom with no hot core."""
    return glow([(0, c[1]), (1, c[0])], alpha=[(0, 0), (1, 1)], across="inner", fade=fade, noise=noise, t=t,
                boost=0.6, hot=0.9)


def smoke(fade=1.0, t=0.0, cols=("#3a2e30", "#5a4644")):
    return glow([(0, cols[0]), (1, cols[1])], alpha=[(0, 0), (0.5, 0.8), (1, 0.6)], across="centre",
                fade=fade, noise=0.8, t=t, boost=0)


def spark(c, x, y, ang, length, w, fade=1.0, z=1.0):
    """Short hot streak flying along ang (its head at x, y)."""
    line(soft(c, fade), [(x - cos(ang) * length, y - sin(ang) * length), (x, y)], w, COMET, z)


def twinkle(c, x, y, r, fade=1.0, rot=0.0, z=1.0):
    """Four-point star glint."""
    m = soft(c, fade)
    for k in range(2):
        a = rot + k * tau / 4
        line(m, [polar(r, a + math.pi, (x, y)), polar(r, a, (x, y))], r * 0.35, DIAMOND, z)


def jag(rng, a, b, n, amp):
    """Jagged lightning path from a to b."""
    (x0, y0), (x1, y1) = a, b; dx, dy = x1 - x0, y1 - y0; d = math.hypot(dx, dy) or 1.0
    nx, ny = -dy / d, dx / d; pts = [a]
    for i in range(1, n):
        k = i / n; o = rng.uniform(-amp, amp) * math.sin(math.pi * k) ** 0.5
        pts.append((x0 + dx * k + nx * o, y0 + dy * k + ny * o))
    return pts + [b]


def bolt(rng, c, a, b, w, fade=1.0, n=8, amp=10.0, forks=1, z=1.0):
    pts = jag(rng, a, b, n, amp)
    line(soft(c, fade), pts, w, lambda u: 1 - 0.6 * u, z, 2)
    line(haze(c, fade * 0.5, 0.0), pts, w * 4, EVEN, z - 0.5, 2)
    for _ in range(forks):
        i = rng.randrange(1, len(pts) - 1); x, y = pts[i]
        ang = math.atan2(b[1] - a[1], b[0] - a[0]) + rng.choice((-1, 1)) * rng.uniform(0.5, 1.0)
        ln = math.hypot(b[0] - a[0], b[1] - a[1]) * rng.uniform(0.2, 0.35)
        line(soft(c, fade), jag(rng, (x, y), polar(ln, ang, (x, y)), 4, amp * 0.5), w * 0.6, SPIKE, z, 2)


def rng_for(*key):
    return random.Random(zlib.crc32(repr(key).encode()))


def sweep(t, span):
    """Head and tail angles of a swing that whips through span (radians, centred on +x) and drains away."""
    a0, a1 = -span / 2, span / 2
    head = a0 + (a1 - a0) * ease(t / 0.45)
    tail = a0 + (a1 - a0) * clamp01((t - 0.2) / 0.8) ** 1.2
    return a0, a1, head, tail, 1 - 0.55 * clamp01((t - 0.4) / 0.6), 1 - 0.85 * clamp01((t - 0.6) / 0.4) ** 1.5


def passed(i, n, t):
    """Age of a particle seeded at the i-th of n points along the swing, from the moment the head passed it."""
    return t - 0.45 * (1 - (1 - (i + 0.5) / n) ** (1 / 3))



# ---------- layered pieces (rings and lines in layers, bursts, glyphs, the 42 deg floor) ----------
def band(c, r, w, fade=1.0, z=0.0, c0=(0.0, 0.0), a0=0.0, a1=tau, n=72, t=0.0, noise=0.0):
    """Ring drawn as three layers: wide soft bloom, the coloured band (pale centre keeps its hue), a thin hot core."""
    ring(haze(c, 0.35 * fade, 0.3, t), r, w * 3.2, c0, z - 0.6, a0, a1, n)
    ring(soft(c, fade, core=c[2], noise=noise, t=t), r, w, c0, z, a0, a1, n)
    ring(soft(c, fade * 0.9), r, max(w * 0.28, 1.4), c0, z + 0.2, a0, a1, n)


def stroke(c, pts, w, fade=1.0, z=0.0, prof=EVEN, sub=2):
    """Line drawn as bloom + coloured body + hot core."""
    line(haze(c, 0.4 * fade, 0.2), pts, w * 3, prof, z - 0.5, sub)
    line(soft(c, fade, core=c[2]), pts, w, prof, z, sub)
    line(soft(c, fade), pts, max(w * 0.3, 1.2), prof, z + 0.2, sub)


def rays(c, n, r0, r1, w, fade, rot=0.0, z=1.0, rng=None):
    for i in range(n):
        a = rot + tau * i / n + (rng.uniform(-0.08, 0.08) if rng else 0)
        k = rng.uniform(0.7, 1.0) if rng else (1.0 if i % 2 == 0 else 0.65)
        line(soft(c, fade), [polar(r0, a), polar(r0 + (r1 - r0) * k, a)], w, SPIKE, z)


def burst(c, t, R, rng, n_rays=8, flash=1.0):
    """Volumetric solar-style burst: flash, rolling lobes, a hot core, a shock band."""
    g = ease(t / 0.55); cool = clamp01((t - 0.3) / 0.7); outer = R * (0.45 + 0.55 * g)
    if t < 0.35: disc(soft(c, (1 - t / 0.35) * flash, "inner"), R * 0.6 * (1 - t), z=2.0)
    disc(haze(c, 0.8 * (1 - cool ** 2), 0.5, t), outer * 1.1, z=-1.5)
    for i in range(6):
        a = tau * i / 6 + rng.uniform(-0.3, 0.3); d = outer * rng.uniform(0.25, 0.45)
        disc(haze((mixhex(c[2], c[0], cool), mixhex(c[0], c[1], cool)), 0.85 * (1 - cool), 0.5, t + i / 6),
             outer * rng.uniform(0.4, 0.55), polar(d, a), -0.5 + 0.1 * i)
    disc(soft(c, (1 - cool) ** 1.3, "inner", 0.3, t), outer * 0.5 * (1 - 0.5 * cool), z=0.8)
    band(c, outer + 8 + 14 * t, 8 * (1 - t) + 2, 1 - cool, 0.4)
    if n_rays: rays(c, n_rays, outer * 0.3, outer * 1.15, 9 * (1 - 0.5 * t), (1 - cool) * 0.9, 0.2, 1.2, rng)


def puffs(cols, t, n, R, rng, fade, z=-1.0):
    for i in range(n):
        a = tau * i / n + rng.uniform(-0.3, 0.3); r = R * (0.6 + 0.5 * ease(t)) * rng.uniform(0.8, 1.05)
        disc(smoke(fade, t + i / n, cols), (14 + 18 * t) * R / 100, polar(r, a), z)


def glyph(c, x, y, s, kind, fade, rot=0.0, z=1.0):
    """Small alchemical mark: 0 circle-dot, 1 triangle, 2 cross, 3 crescent."""
    m = soft(c, fade, core=c[2])
    if kind == 0:
        ring(m, 6 * s, 2 * s, (x, y), z, n=24); disc(soft(c, fade, "inner"), 2.2 * s, (x, y), z + 0.1, 16)
    elif kind == 1:
        line(m, [polar(7 * s, rot + deg(90) + tau * k / 3, (x, y)) for k in range(4)], 2 * s, EVEN, z, 1)
    elif kind == 2:
        for k in range(2):
            a = rot + k * math.pi / 2
            line(m, [polar(7 * s, a, (x, y)), polar(7 * s, a + math.pi, (x, y))], 2 * s, EVEN, z, 1)
    else:
        arc(m, 4 * s, 7 * s, rot + deg(40), rot + deg(320), z, 24, True, (x, y))


def triangle(c, r, rot, fade, z=0.0, w=4.0):
    stroke(c, [polar(r, rot + deg(90) + tau * k / 3) for k in range(4)], w, fade, z)


PITCH = deg(42)


def gp(x, y, h=0.0):
    """Ground point (x, y on the floor, h up) seen at the 42 deg pitch."""
    return (x, y * cos(PITCH) + h * sin(PITCH))


def ground_ring(mat, r, w, c=(0.0, 0.0), z=0.0):
    """Floor circle seen at the 42 deg pitch (an ellipse)."""
    line(mat, [(c[0] + cos(tau * j / 64) * r, c[1] + sin(tau * j / 64) * r * cos(PITCH)) for j in range(65)], w, EVEN, z, 1)


def star(c, r, w, fade, rot=0.0, z=1.0, n=4, inner=0.45, at=(0.0, 0.0)):
    """Sharp n-point starburst: long spikes on the main axes, shorter ones between."""
    m = soft(c, fade)
    for i in range(n * 2):
        a = rot + math.pi * i / n; L = r if i % 2 == 0 else r * inner
        line(m, [at, polar(L, a, at)], w if i % 2 == 0 else w * 0.6, SPIKE, z)


def dome_points(R, c=(0.0, 0.0), n=64):
    """Outline of a hemisphere of radius R standing on the 42 deg floor at c: round top, flattened base."""
    pts = []
    for j in range(n):
        a = tau * j / (n - 1); s = sin(a)
        pts.append((c[0] + cos(a) * R, c[1] + R * s * (1.0 if s > 0 else cos(PITCH))))
    return pts


def dome(mat, R, c=(0.0, 0.0), z=0.0):
    """Filled dome: v 0.5 at the base centre, 1 on the outline (so across='edge' gives a fresnel rim)."""
    return ribbon([(c[0], c[1], z)] * 64, [(x, y, z) for x, y in dome_points(R, c)], mat, v_inner=0.5)


def fresnel(c, fade=1.0, noise=0.0, t=0.0, core=0.04):
    """Clear in the middle, bright towards the dome's rim."""
    return glow([(0.5, c[1]), (0.85, c[0]), (0.97, c[2]), (1, c[3])], alpha=[(0.5, core), (0.8, 0.2), (0.94, 0.6), (1, 1)],
                across="edge", fade=fade, noise=noise, t=t, hot=0.92)


def dome_shell(c, R, cy, fade, t):
    dome(fresnel(c, fade, 0.2, t), R, (0, cy), 0.0)
    line(soft(c, fade, core=c[2]), dome_points(R, (0, cy)), 3, EVEN, 0.5, 1)             # crisp outline
    arc(soft(c, 0.7 * fade), R * 0.72, R * 0.84, deg(110), deg(160), 0.8, 24, True, (0, cy))   # specular glint


# ---------- rendering ----------
def clear():
    for d in reversed(_made):
        coll = {bpy.types.Object: bpy.data.objects, bpy.types.Mesh: bpy.data.meshes,
                bpy.types.Material: bpy.data.materials}[type(d)]
        coll.remove(d)
    _made.clear()


def srgb(x):
    return np.where(x <= 0.0031308, x * 12.92, 1.055 * np.power(np.maximum(x, 0), 1 / 2.4) - 0.055)


def frame_pixels(path, w, h):
    img = bpy.data.images.load(path); a = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(a); bpy.data.images.remove(img)
    a = a.reshape(h, w, 4)
    # Glow spills past the shapes with alpha 0 (premultiplied colour only): give it the alpha its brightness needs.
    alpha = np.clip(np.maximum(a[..., 3], a[..., :3].max(-1)), 0, 1)
    straight = np.clip(a[..., :3] / np.maximum(alpha, 1e-6)[..., None], 0, 1)
    return np.concatenate([srgb(straight), alpha[..., None]], -1)


def render(name):
    folder, cell, frames, loop, build = FX[name]
    w, h = cell if isinstance(cell, tuple) else (cell, cell)
    sc.render.resolution_x, sc.render.resolution_y = w, h; sc.render.resolution_percentage = 100
    sc.camera.data.ortho_scale = ORTHO * max(w, h) / 128 # same world scale as the 256 px combat cells (spans the long side)
    cells = []
    for f in range(frames):
        build(f / frames if loop else (f + 0.5) / frames)
        sc.render.filepath = path = os.path.join(RAW, f"{name}_{f}.exr")
        bpy.ops.render.render(write_still=True)
        cells.append(frame_pixels(path, w, h)); clear()
    edge = max(max(c[:3, :, 3].max(), c[-3:, :, 3].max(), 0 if build.tile else max(c[:, :3, 3].max(), c[:, -3:, 3].max())) for c in cells)
    if edge > 0.03: print(f"WARNING {name}: art reaches the cell edge (alpha {edge:.2f})")
    strip = np.concatenate(cells, 1)                     # Blender rows run bottom-up; side by side is unaffected
    os.makedirs(os.path.join(OUT, folder), exist_ok=True)
    img = bpy.data.images.new(name, w * frames, h, alpha=True); img.alpha_mode = "STRAIGHT"
    img.pixels.foreach_set(strip.astype(np.float32).ravel())
    img.filepath_raw = os.path.join(OUT, folder, name + ".png"); img.file_format = "PNG"; img.save()
    bpy.data.images.remove(img)
    print(f"{folder}/{name}.png  {w}x{h} x {frames}")


def write_manifest(meta):
    """Merge sheets into vfx/vfx_manifest.json ({path, cell_w, cell_h, frames, fps, loop, blend, tintable, kind}), so the
    game side can wire them without guessing. meta: name -> {fps, blend, tintable, kind}. Each PNG is checked to be
    exactly cell_w * frames by cell_h."""
    import json
    path = os.path.join(OUT, "vfx_manifest.json")
    data = json.load(open(path, encoding="utf-8")) if os.path.exists(path) else {"version": 1, "sheets": []}
    by = {e["path"]: e for e in data["sheets"]}
    for name, m in meta.items():
        folder, cell, frames, loop, _ = FX[name]
        w, h = cell if isinstance(cell, tuple) else (cell, cell)
        png = os.path.join(OUT, folder, name + ".png")
        if os.path.exists(png):
            img = bpy.data.images.load(png); size = tuple(img.size); bpy.data.images.remove(img)
            assert size == (w * frames, h), f"{name}: {size} is not {(w * frames, h)}"
        p = f"res://sprites/vfx/{folder}/{name}.png"
        by[p] = dict(path=p, cell_w=w, cell_h=h, frames=frames, fps=m["fps"], loop=loop, blend=m["blend"],
                     tintable=m["tintable"], kind=m["kind"])
    data["sheets"] = sorted(by.values(), key=lambda e: e["path"])
    with open(path, "w", encoding="utf-8", newline="\n") as f: json.dump(data, f, indent=1); f.write("\n")
    print(f"vfx_manifest.json: {len(data['sheets'])} sheets")


def main():
    os.makedirs(RAW, exist_ok=True)
    setup()
    for name in (ONLY or FX):
        render(name)
    sc.camera.data.ortho_scale = ORTHO
