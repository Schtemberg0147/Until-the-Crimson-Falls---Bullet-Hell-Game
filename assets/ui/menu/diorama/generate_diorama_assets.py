#!/usr/bin/env python3
"""
Zero-dependency offline pixel-art asset generator for the Hyper Light Drifter-style
Obsidian Sanctum main menu diorama (480x270 pixel grid, 128x160 hero & weapon canvases).
Artists can replace any generated PNG 1:1 without touching code.
"""

from __future__ import annotations

import math
import os
import struct
import zlib
from typing import Dict, Iterable, List, Optional, Tuple

RGBA = Tuple[int, int, int, int]

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
ENV_DIR = os.path.join(BASE_DIR, "env")
HERO_DIR = os.path.join(BASE_DIR, "heroes")
WEAPON_DIR = os.path.join(BASE_DIR, "weapons")

BAYER_4X4 = (
    (0, 8, 2, 10),
    (12, 4, 14, 6),
    (3, 11, 1, 9),
    (15, 7, 13, 5),
)


def hex_rgba(h: str, a: int = 255) -> RGBA:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def blend_px(dst: RGBA, src: RGBA) -> RGBA:
    sa = src[3]
    if sa == 0:
        return dst
    if sa == 255 or dst[3] == 0:
        return src
    inv = 255 - sa
    da = dst[3]
    out_a = sa + (da * inv + 127) // 255
    if out_a == 0:
        return (0, 0, 0, 0)
    r = (src[0] * sa + dst[0] * da * inv // 255) // out_a
    g = (src[1] * sa + dst[1] * da * inv // 255) // out_a
    b = (src[2] * sa + dst[2] * da * inv // 255) // out_a
    return (min(255, r), min(255, g), min(255, b), min(255, out_a))


def lerp_rgba(c1: RGBA, c2: RGBA, t: float) -> RGBA:
    t = max(0.0, min(1.0, t))
    return (
        int(round(c1[0] + (c2[0] - c1[0]) * t)),
        int(round(c1[1] + (c2[1] - c1[1]) * t)),
        int(round(c1[2] + (c2[2] - c1[2]) * t)),
        int(round(c1[3] + (c2[3] - c1[3]) * t)),
    )


def hash2(x: int, y: int, seed: int = 1337) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def value_noise(x: float, y: float, seed: int = 101) -> float:
    x0 = math.floor(x)
    y0 = math.floor(y)
    fx = x - x0
    fy = y - y0
    sx = fx * fx * (3.0 - 2.0 * fx)
    sy = fy * fy * (3.0 - 2.0 * fy)
    v00 = hash2(x0, y0, seed)
    v10 = hash2(x0 + 1, y0, seed)
    v01 = hash2(x0, y0 + 1, seed)
    v11 = hash2(x0 + 1, y0 + 1, seed)
    vx0 = v00 + (v10 - v00) * sx
    vx1 = v01 + (v11 - v01) * sx
    return vx0 + (vx1 - vx0) * sy


def fbm_periodic_x(x: float, y: float, period_x: int, octaves: int = 4, seed: int = 101) -> float:
    total = 0.0
    amp = 0.5
    freq = 1.0
    norm = 0.0
    for o in range(octaves):
        px = period_x * freq
        xi = math.floor(x * freq)
        yi = math.floor(y * freq)
        fx = (x * freq) - xi
        fy = (y * freq) - yi
        sx = fx * fx * (3.0 - 2.0 * fx)
        sy = fy * fy * (3.0 - 2.0 * fy)
        p = max(1, int(round(px)))
        x0 = xi % p
        x1 = (xi + 1) % p
        v00 = hash2(x0, yi, seed + o * 31)
        v10 = hash2(x1, yi, seed + o * 31)
        v01 = hash2(x0, yi + 1, seed + o * 31)
        v11 = hash2(x1, yi + 1, seed + o * 31)
        vx0 = v00 + (v10 - v00) * sx
        vx1 = v01 + (v11 - v01) * sx
        total += (vx0 + (vx1 - vx0) * sy) * amp
        norm += amp
        amp *= 0.5
        freq *= 2.0
    return total / max(1e-6, norm)


class PixelCanvas:
    def __init__(self, width: int, height: int, fill: RGBA = (0, 0, 0, 0)) -> None:
        self.w = width
        self.h = height
        self.px: List[RGBA] = [fill] * (width * height)

    def get(self, x: int, y: int) -> RGBA:
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.px[y * self.w + x]
        return (0, 0, 0, 0)

    def set(self, x: int, y: int, c: RGBA) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[y * self.w + x] = c

    def plot(self, x: int, y: int, c: RGBA) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            idx = y * self.w + x
            self.px[idx] = blend_px(self.px[idx], c)

    def rect(self, x0: int, y0: int, w: int, h: int, c: RGBA) -> None:
        for y in range(max(0, y0), min(self.h, y0 + h)):
            row = y * self.w
            for x in range(max(0, x0), min(self.w, x0 + w)):
                self.px[row + x] = blend_px(self.px[row + x], c)

    def circle(self, cx: float, cy: float, r: float, c: RGBA) -> None:
        r2 = r * r
        x_min = max(0, int(math.floor(cx - r - 1)))
        x_max = min(self.w - 1, int(math.ceil(cx + r + 1)))
        y_min = max(0, int(math.floor(cy - r - 1)))
        y_max = min(self.h - 1, int(math.ceil(cy + r + 1)))
        for y in range(y_min, y_max + 1):
            for x in range(x_min, x_max + 1):
                dx = (x + 0.5) - cx
                dy = (y + 0.5) - cy
                if dx * dx + dy * dy <= r2:
                    self.plot(x, y, c)

    def ellipse(self, cx: float, cy: float, rx: float, ry: float, c: RGBA) -> None:
        x_min = max(0, int(math.floor(cx - rx - 1)))
        x_max = min(self.w - 1, int(math.ceil(cx + rx + 1)))
        y_min = max(0, int(math.floor(cy - ry - 1)))
        y_max = min(self.h - 1, int(math.ceil(cy + ry + 1)))
        for y in range(y_min, y_max + 1):
            for x in range(x_min, x_max + 1):
                dx = ((x + 0.5) - cx) / max(0.5, rx)
                dy = ((y + 0.5) - cy) / max(0.5, ry)
                if dx * dx + dy * dy <= 1.0:
                    self.plot(x, y, c)

    def line(self, x0: int, y0: int, x1: int, y1: int, c: RGBA, thickness: int = 1) -> None:
        dx = abs(x1 - x0)
        dy = -abs(y1 - y0)
        sx = 1 if x0 < x1 else -1
        sy = 1 if y0 < y1 else -1
        err = dx + dy
        x, y = x0, y0
        r = max(0, (thickness - 1) // 2)
        while True:
            if thickness <= 1:
                self.plot(x, y, c)
            elif thickness == 2:
                self.plot(x, y, c)
                self.plot(x + 1, y, c)
                self.plot(x, y + 1, c)
            else:
                self.circle(x + 0.5, y + 0.5, thickness * 0.5, c)
            if x == x1 and y == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x += sx
            if e2 <= dx:
                err += dx
                y += sy

    def poly(self, pts: List[Tuple[float, float]], c: RGBA) -> None:
        if len(pts) < 3:
            return
        min_y = max(0, int(math.floor(min(p[1] for p in pts))))
        max_y = min(self.h - 1, int(math.ceil(max(p[1] for p in pts))))
        n = len(pts)
        for y in range(min_y, max_y + 1):
            py = y + 0.5
            xs: List[float] = []
            for i in range(n):
                x1, y1 = pts[i]
                x2, y2 = pts[(i + 1) % n]
                if (y1 <= py < y2) or (y2 <= py < y1):
                    t = (py - y1) / (y2 - y1)
                    xs.append(x1 + t * (x2 - x1))
            xs.sort()
            for i in range(0, len(xs) - 1, 2):
                xa = max(0, int(math.floor(xs[i])))
                xb = min(self.w - 1, int(math.floor(xs[i + 1])))
                for x in range(xa, xb + 1):
                    self.plot(x, y, c)

    def outline(self, outline_col: RGBA, skip_colors: Optional[Iterable[RGBA]] = None) -> None:
        skip = set(skip_colors) if skip_colors else set()
        copy = list(self.px)
        for y in range(self.h):
            for x in range(self.w):
                if copy[y * self.w + x][3] > 0:
                    continue
                touches = False
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= nx < self.w and 0 <= ny < self.h:
                        nc = copy[ny * self.w + nx]
                        if nc[3] > 180 and nc not in skip:
                            touches = True
                            break
                if touches:
                    self.px[y * self.w + x] = outline_col

    def save_png(self, path: str) -> None:
        os.makedirs(os.path.dirname(path), exist_ok=True)
        raw = bytearray()
        for y in range(self.h):
            raw.append(0)
            row = y * self.w
            for x in range(self.w):
                r, g, b, a = self.px[row + x]
                raw.extend((r, g, b, a))

        def chunk(tag: bytes, data: bytes) -> bytes:
            return (
                struct.pack("!I", len(data))
                + tag
                + data
                + struct.pack("!I", zlib.crc32(tag + data) & 0xFFFFFFFF)
            )

        ihdr = struct.pack("!IIBBBBB", self.w, self.h, 8, 6, 0, 0, 0)
        idat = zlib.compress(bytes(raw), level=6)
        png_bytes = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")
        with open(path, "wb") as f:
            f.write(png_bytes)


# ---------------------------------------------------------------------------
# Shared Palette
# ---------------------------------------------------------------------------
C_OUTLINE = hex_rgba("#12131c")
C_SHADOW = hex_rgba("#191824")
C_SLATE_MID = hex_rgba("#292a3b")
C_SLATE_HI = hex_rgba("#46455e")

SKY_RAMP = [
    hex_rgba("#20131f"),
    hex_rgba("#2d1826"),
    hex_rgba("#481f31"),
    hex_rgba("#6e2838"),
    hex_rgba("#9a3d49"),
    hex_rgba("#c45b58"),
    hex_rgba("#df8872"),
    hex_rgba("#f1cba8"),
]

C_MOON_RING = hex_rgba("#fff4d6")
C_MOON_GLOW = hex_rgba("#e8b68c")
C_MOON_CORE = hex_rgba("#2b1725")

C_TEAL_DIM = hex_rgba("#257a6d")
C_TEAL = hex_rgba("#48d6b8")
C_TEAL_BRIGHT = hex_rgba("#9cfce8")

C_AMBER = hex_rgba("#ffb347")
C_AMBER_HOT = hex_rgba("#fff0b5")


# ---------------------------------------------------------------------------
# Environment Layers
# ---------------------------------------------------------------------------
def build_sky_backdrop() -> PixelCanvas:
    # 512x286 overscan centered on 480x270 at (240, 135) -> offset (+16, +8)
    w, h = 512, 286
    c = PixelCanvas(w, h)
    eclipse_cx, eclipse_cy = 248.0, 84.0

    for y in range(h):
        ny = y / float(h - 1)
        # Sky curves upward toward horizon glow at y ~ 0.66
        sky_t = min(1.0, max(0.0, (ny / 0.68) ** 1.15))
        if ny > 0.68:
            sky_t = max(0.45, 1.0 - (ny - 0.68) * 1.4)
        scaled = sky_t * (len(SKY_RAMP) - 1)
        idx = int(math.floor(scaled))
        frac = scaled - idx
        for x in range(w):
            bayer = BAYER_4X4[y & 3][x & 3] / 16.0
            ci = min(len(SKY_RAMP) - 1, idx + (1 if frac > bayer else 0))
            col = SKY_RAMP[ci]

            # Subtle atmospheric crescent eclipse halo behind citadel
            dx = (x + 0.5) - eclipse_cx
            dy = (y + 0.5) - eclipse_cy
            dist = math.sqrt(dx * dx + dy * dy)
            if 26.0 <= dist <= 74.0:
                halo_t = max(0.0, 1.0 - abs(dist - 31.0) / 42.0) ** 2.2
                if halo_t > bayer * 0.65:
                    col = lerp_rgba(col, C_MOON_GLOW, min(0.55, halo_t * 0.65))
            c.set(x, y, col)

    # Subtle pinpoint stars in upper dusk sky
    for y in range(6, 95):
        for x in range(8, w - 8):
            if hash2(x, y, 777) > 0.9965:
                c.plot(x, y, hex_rgba("#f4dfc8", 160 if hash2(x, y, 9) > 0.5 else 95))

    # Crisp eclipse disc & ivory-gold corona ring
    for y in range(int(eclipse_cy - 36), int(eclipse_cy + 36)):
        for x in range(int(eclipse_cx - 36), int(eclipse_cx + 36)):
            dx = (x + 0.5) - eclipse_cx
            dy = (y + 0.5) - eclipse_cy
            dist = math.sqrt(dx * dx + dy * dy)
            if dist <= 23.0:
                c.set(x, y, C_MOON_CORE)
            elif 23.0 < dist <= 25.4:
                c.set(x, y, C_MOON_RING)
            elif 25.4 < dist <= 28.2:
                b = BAYER_4X4[y & 3][x & 3] / 16.0
                if (28.2 - dist) / 2.8 > b:
                    c.set(x, y, C_MOON_GLOW)
    return c


def build_clouds(far: bool) -> PixelCanvas:
    # 480x270 horizontally seamless cloud banks
    w, h = 480, 270
    c = PixelCanvas(w, h)
    if far:
        base_y = 148.0
        col_dark = hex_rgba("#4c2335", 235)
        col_mid = hex_rgba("#8a3949", 240)
        col_lit = hex_rgba("#c86764", 245)
        col_rim = hex_rgba("#f2d5b8", 250)
        seed = 404
        scale_x = 8.0
    else:
        base_y = 178.0
        col_dark = hex_rgba("#381b2a", 215)
        col_mid = hex_rgba("#6e2b3c", 225)
        col_lit = hex_rgba("#ae4f54", 230)
        col_rim = hex_rgba("#e5a58d", 235)
        seed = 808
        scale_x = 6.0

    # Towering cumulus lobes along periodic x
    heights = [0.0] * w
    for x in range(w):
        nx = (x / float(w)) * scale_x
        n1 = fbm_periodic_x(nx, 2.3, int(scale_x), octaves=4, seed=seed)
        n2 = fbm_periodic_x(nx * 2.0, 5.7, int(scale_x * 2), octaves=3, seed=seed + 19)
        lobe = math.sin((x / float(w)) * math.tau * 3.0 + 0.5) * 10.0
        h_val = 36.0 + n1 * 64.0 + n2 * 24.0 + lobe
        if not far:
            h_val *= 0.62
        heights[x] = h_val

    for x in range(w):
        top_y = int(round(base_y - heights[x]))
        bot_y = int(round(base_y + (18.0 if far else 26.0) + (heights[(x + 40) % w] * 0.18)))
        for y in range(max(0, top_y), min(h, bot_y)):
            depth = y - top_y
            bayer = BAYER_4X4[y & 3][x & 3] / 16.0
            nx = (x / float(w)) * scale_x
            billow = fbm_periodic_x(nx, y * 0.05, int(scale_x), octaves=3, seed=seed + 55)
            if depth <= 2:
                col = col_rim
            elif depth <= 8 + billow * 8.0:
                col = col_rim if (depth < 5 and bayer < 0.45) else col_lit
            elif depth <= 26 + billow * 16.0:
                col = col_lit if (billow > 0.62 and bayer < 0.5) else col_mid
            else:
                col = col_mid if (y < bot_y - 10 and bayer < 0.35) else col_dark
            # Soft wispy bottom fade
            if y > bot_y - 8:
                fade = (bot_y - y) / 8.0
                if fade < bayer:
                    continue
            c.set(x, y, col)
    return c


def build_citadel() -> Tuple[PixelCanvas, PixelCanvas]:
    # 512x286 overscan; citadel centered at x=210..308 (center-left/center horizon)
    w, h = 512, 286
    body = PixelCanvas(w, h)
    win = PixelCanvas(w, h)

    c_base = hex_rgba("#161622")
    c_mid = hex_rgba("#232234")
    c_hi = hex_rgba("#38344c")
    c_rim = hex_rgba("#cf8372")
    c_gold = hex_rgba("#ffe49e")
    c_gold_dim = hex_rgba("#e09b4c")

    base_y = 204

    # Rocky obsidian plateau supporting the sanctum
    body.poly(
        [
            (178, 224),
            (194, 198),
            (218, 192),
            (290, 192),
            (318, 200),
            (336, 224),
        ],
        c_base,
    )

    def draw_spire(cx: int, width: int, top_y: int, bot_y: int, has_crystal: bool = False) -> None:
        hw = width // 2
        body.rect(cx - hw, top_y + width + 4, width, bot_y - (top_y + width + 4), c_base)
        # Gothic stepped roof / spire
        body.poly([(cx, top_y), (cx - hw - 1, top_y + width + 4), (cx + hw + 1, top_y + width + 4)], c_base)
        # Interior stone highlight
        if width >= 10:
            body.rect(cx - hw + 2, top_y + width + 6, max(2, width // 3), bot_y - (top_y + width + 8), c_mid)
        # Crisp left backlit rim from eclipse
        body.line(cx, top_y, cx - hw - 1, top_y + width + 4, c_rim)
        body.line(cx - hw, top_y + width + 4, cx - hw, bot_y, c_hi)
        # Emerald-teal crystal finial or spire glint
        if has_crystal:
            win.set(cx, top_y - 2, C_TEAL_BRIGHT)
            win.set(cx, top_y - 1, C_TEAL)
            win.set(cx - 1, top_y, C_TEAL_DIM)
            win.set(cx + 1, top_y, C_TEAL_DIM)

    # Outer flanking towers & gothic flying buttresses
    draw_spire(202, 10, 134, base_y, has_crystal=True)
    draw_spire(218, 14, 106, base_y, has_crystal=False)
    draw_spire(234, 12, 118, base_y, has_crystal=True)
    # Central Cathedral Keep
    draw_spire(252, 24, 62, base_y, has_crystal=True)
    # Right side towers
    draw_spire(272, 14, 102, base_y, has_crystal=False)
    draw_spire(288, 12, 122, base_y, has_crystal=True)
    draw_spire(303, 9, 142, base_y, has_crystal=False)

    # Connecting gothic nave & battlements
    body.rect(206, 158, 92, 42, c_base)
    body.rect(226, 142, 54, 56, c_mid)
    body.rect(236, 126, 32, 72, c_base)
    # Flying buttress arches
    for bx in (208, 220, 282, 294):
        body.line(bx, 152, bx + (8 if bx < 250 else -8), 166, c_hi)
        body.line(bx, 153, bx + (8 if bx < 250 else -8), 167, c_base)
    # Battlements along nave roof
    for mx in range(206, 298, 4):
        body.rect(mx, 155, 2, 3, c_hi if mx < 255 else c_mid)

    # Grand rose/lancet sanctum portal & warm unshaded windows
    for wx in (218, 234, 248, 252, 256, 272, 288):
        wy = 136 if abs(wx - 252) < 8 else 152
        win.rect(wx, wy, 2, 7, c_gold)
        win.set(wx, wy + 8, c_gold_dim)
    for wx in range(214, 292, 7):
        win.rect(wx, 174, 2, 5, c_gold_dim)
        if wx % 14 == 0:
            win.set(wx, 176, c_gold)

    # Emerald-teal sanctum crystal clusters at citadel base
    for cx, cy in ((225, 188), (252, 186), (279, 189)):
        win.line(cx, cy, cx, cy - 5, C_TEAL)
        win.set(cx, cy - 5, C_TEAL_BRIGHT)
        win.set(cx - 1, cy - 2, C_TEAL_DIM)
        win.set(cx + 1, cy - 1, C_TEAL_DIM)

    return body, win


def build_monoliths() -> List[PixelCanvas]:
    specs = [
        (28, 54, 101),
        (36, 46, 202),
        (26, 50, 303),
    ]
    out: List[PixelCanvas] = []
    for w, h, seed in specs:
        c = PixelCanvas(w, h)
        cx = w * 0.5
        cy = h * 0.48
        for y in range(4, h - 4):
            t = (y - 4) / float(h - 9)
            # Diamond/shard profile
            half_w = (w * 0.34) * (math.sin(t * math.pi) ** 0.72)
            if seed == 202:
                half_w *= 1.15
            x0 = int(round(cx - half_w))
            x1 = int(round(cx + half_w))
            for x in range(x0, x1 + 1):
                if x <= x0 + 1:
                    col = hex_rgba("#523042")
                elif x >= x1 - 1:
                    col = C_OUTLINE
                else:
                    col = hex_rgba("#1e1b2a")
                c.set(x, y, col)
        # Floating fragmented shard pebbles underneath
        c.rect(int(cx - 2), h - 6, 3, 3, hex_rgba("#272336"))
        c.rect(int(cx + 3), h - 9, 2, 2, hex_rgba("#382b3e"))
        # Crimson-gold or emerald-teal rune fissure in center
        ry0 = int(cy - 6)
        ry1 = int(cy + 6)
        for ry in range(ry0, ry1):
            col = hex_rgba("#ff6a62") if seed != 303 else C_TEAL
            c.set(int(cx), ry, col)
        c.set(int(cx), int(cy), hex_rgba("#ffe4b8") if seed != 303 else C_TEAL_BRIGHT)
        c.outline(C_OUTLINE)
        out.append(c)
    return out


def build_ruins_mid() -> PixelCanvas:
    # 512x286 midground valley ridges + left ruined gothic cliff arches
    w, h = 512, 286
    c = PixelCanvas(w, h)
    c_far = hex_rgba("#281a28")
    c_mid = hex_rgba("#1b1623")
    c_rim = hex_rgba("#763847")

    # Valley gorge walls dipping toward the center citadel
    for x in range(w):
        ridge_y = int(
            188
            + 26 * math.exp(-((x - 256.0) / 92.0) ** 2)
            - (18 if x < 165 else 0)
            + (value_noise(x * 0.06, 3.1, 91) - 0.5) * 18.0
        )
        for y in range(ridge_y, h):
            col = c_rim if y <= ridge_y + 1 and x > 140 else c_far
            c.set(x, y, col)

    # Left ruined gothic viaduct / arches (x = 18..178)
    arch_top = 128
    c.rect(0, arch_top, 152, 16, c_mid)
    c.rect(0, arch_top, 152, 2, c_rim)
    # Broken jagged end at x = 148..172
    c.poly([(148, 126), (170, 134), (160, 146), (144, 146)], c_mid)
    # Pillars & carved arches
    pillar_xs = [18, 56, 98, 136]
    for px in pillar_xs:
        c.rect(px, arch_top + 12, 16, h - (arch_top + 12), c_mid)
        c.rect(px + 14, arch_top + 14, 2, 95, c_rim)
    # Broken gothic tower silhouette on far left (x = 12..54)
    c.poly([(14, 62), (34, 48), (48, 72), (48, 132), (14, 132)], c_mid)
    c.line(34, 48, 48, 72, c_rim)
    # Cut arched openings between pillars
    for ax in (36, 77, 117):
        for y in range(arch_top + 16, arch_top + 54):
            dy = max(0, (arch_top + 28) - y)
            span = 11 - int(math.sqrt(max(0.0, dy * 10.0)))
            for x in range(ax - span, ax + span + 1):
                if c.get(x, y) == c_mid:
                    c.set(x, y, c_far)

    # Lower midground obsidian ridges on right leading toward foreground cliff
    for x in range(280, w):
        ry = int(210 - (x - 280) * 0.08 + (value_noise(x * 0.08, 7.2, 42) - 0.5) * 14.0)
        for y in range(ry, h):
            c.set(x, y, c_rim if y == ry else c_mid)

    return c


def build_cliff_fg() -> PixelCanvas:
    # 512x286 foreground obsidian cliff ledge + far left crag + upper-right gnarled branch
    w, h = 512, 286
    c = PixelCanvas(w, h)
    c_blk = C_OUTLINE
    c_dark = hex_rgba("#181926")
    c_edge = hex_rgba("#4c3242")
    c_rim = hex_rgba("#c97368")

    # Right foreground cliff promontory: flat hero plateau y = 242 across x = 336..412
    # (Remember +16/+8 offset from 480x270 -> hero at (362, 234) sits at (378, 242)!)
    for x in range(292, w):
        if x < 336:
            t = (x - 292) / 44.0
            top_y = int(286 - t * 44.0 + (value_noise(x * 0.25, 1.0, 5) - 0.5) * 5.0)
        elif x <= 426:
            top_y = 242 + int((value_noise(x * 0.18, 2.0, 11) - 0.5) * 2.0)
        else:
            top_y = 242 - int((x - 426) * 0.36 + (value_noise(x * 0.2, 3.0, 17) - 0.5) * 4.0)
        for y in range(max(0, top_y), h):
            if y == top_y:
                col = c_rim if x < 438 else c_edge
            elif y <= top_y + 3:
                col = c_edge
            elif y <= top_y + 12 and hash2(x, y, 71) > 0.65:
                col = c_dark
            else:
                col = c_blk
            c.set(x, y, col)

    # Subtle diagonal obsidian rock strata lines on cliff face
    for sy in (256, 268):
        c.line(326, sy, 480, sy + 16, c_dark, 2)

    # Bottom-left framing dark rock outcrop
    for x in range(0, 118):
        top_y = int(246 + (x / 118.0) * 38.0 + (value_noise(x * 0.14, 9.0, 88) - 0.5) * 8.0)
        for y in range(max(0, top_y), h):
            c.set(x, y, c_edge if y == top_y else c_blk)

    # Far-right gnarled obsidian tree trunk & overhanging branch with lantern hook at (448, 74)
    # Trunk edge on far right
    c.poly([(486, 0), (512, 0), (512, 250), (484, 242), (492, 130)], c_blk)
    c.line(486, 40, 492, 130, c_edge)
    # Main twisted branch from (506, 26) to (446, 74)
    pts_branch = [
        (512, 18),
        (488, 32),
        (468, 56),
        (450, 72),
        (444, 74),
        (434, 72),
        (424, 77),
    ]
    for i in range(len(pts_branch) - 1):
        x0, y0 = pts_branch[i]
        x1, y1 = pts_branch[i + 1]
        thick = max(2, 10 - i * 1)
        c.line(x0, y0, x1, y1, c_blk, thick)
        c.line(x0, y0 - thick // 2, x1, y1 - max(1, thick // 2), c_edge, 1)
    # Secondary upper twig
    c.line(476, 46, 444, 28, c_blk, 3)
    c.line(444, 28, 428, 22, c_blk, 2)
    # Iron hook ring at (446, 74)
    c.rect(445, 72, 3, 4, hex_rgba("#7a6855"))

    return c


def build_hanging_lantern() -> Tuple[PixelCanvas, PixelCanvas, PixelCanvas]:
    # hanging_lantern.png (24x40), top hook at (12, 2)
    lan = PixelCanvas(24, 40)
    iron = hex_rgba("#24222c")
    iron_hi = hex_rgba("#6d5c50")
    # Chain links from y=2..12
    for y in range(2, 13):
        lan.set(12 if y % 2 == 0 else 11, y, iron_hi if y % 3 == 0 else iron)
        lan.set(12, y, iron)
    # Lantern cap & cage
    lan.poly([(12, 12), (6, 17), (18, 17)], iron)
    lan.line(12, 12, 6, 17, iron_hi)
    lan.rect(7, 17, 10, 14, hex_rgba("#381f1a"))
    # Warm glowing glass core
    lan.rect(9, 19, 6, 10, C_AMBER)
    lan.rect(10, 21, 4, 6, C_AMBER_HOT)
    # Iron bars & base finial
    lan.line(7, 17, 7, 31, iron)
    lan.line(12, 17, 12, 31, iron)
    lan.line(17, 17, 17, 31, iron)
    lan.poly([(6, 31), (18, 31), (12, 36)], iron)
    lan.outline(C_OUTLINE)

    # lantern_glow.png (64x64) stepped warm radial glow
    glow = PixelCanvas(64, 64)
    for y in range(64):
        for x in range(64):
            dx = (x + 0.5) - 32.0
            dy = (y + 0.5) - 32.0
            d = math.sqrt(dx * dx + dy * dy) / 31.0
            if d < 1.0:
                falloff = (1.0 - d) ** 2.1
                bayer = BAYER_4X4[y & 3][x & 3] / 16.0
                if falloff > 0.04 and falloff + 0.08 > bayer * 0.25:
                    a = int(min(255, falloff * 190))
                    col = lerp_rgba(hex_rgba("#ff6a2e", a), C_AMBER_HOT[:3] + (a,), falloff)
                    glow.set(x, y, col)

    ember = PixelCanvas(2, 2, (255, 255, 255, 255))
    return lan, glow, ember


def apply_left_rim(canvas: PixelCanvas, rim_col: RGBA, y_min: int = 0, y_max: int = 9999) -> None:
    """Tint the leftmost opaque silhouette pixel in each row so rim light stays strictly inside the sprite."""
    copy = list(canvas.px)
    for y in range(max(0, y_min), min(canvas.h, y_max)):
        for x in range(1, canvas.w):
            cur = copy[y * canvas.w + x]
            left = copy[y * canvas.w + (x - 1)]
            if cur[3] > 200 and left[3] == 0:
                canvas.set(x, y, blend_px(cur, rim_col[:3] + (155,)))


# ---------------------------------------------------------------------------
# Modular Hero Rigs (128x160, foot anchor at (64, 152), facing LEFT)
# ---------------------------------------------------------------------------
def draw_frey() -> Tuple[PixelCanvas, PixelCanvas]:
    body = PixelCanvas(128, 160)
    cloth = PixelCanvas(128, 160)

    c_coat = hex_rgba("#252d3e")
    c_coat_dark = hex_rgba("#161b26")
    c_coat_hi = hex_rgba("#3e4c66")
    c_trim = hex_rgba("#d8dce8")
    c_scarf = hex_rgba("#303846")
    c_leather = hex_rgba("#63412f")
    c_steel = hex_rgba("#adb3c4")
    c_steel_hi = hex_rgba("#eaedf7")
    c_skin = hex_rgba("#f5dfd8")
    c_hair = hex_rgba("#e5e8f5")
    c_hair_sh = hex_rgba("#9da4bd")
    c_eye = hex_rgba("#9c6eff")
    c_rim = hex_rgba("#f0a68d")

    # Boots & legs (planted on y=152)
    body.poly([(54, 118), (62, 118), (58, 152), (50, 152)], c_coat_dark)
    body.poly([(64, 118), (73, 118), (77, 152), (69, 152)], c_coat_dark)
    body.rect(49, 147, 9, 5, C_OUTLINE)
    body.rect(69, 147, 9, 5, C_OUTLINE)

    # Long coat front flap (stationary torso anchor)
    body.poly([(52, 92), (72, 92), (76, 134), (48, 132)], c_coat)
    body.line(48, 132, 52, 92, c_trim)
    body.line(53, 94, 53, 130, c_trim)

    # Torso & double-breasted jacket + neck
    body.rect(57, 56, 8, 10, c_skin)
    body.poly([(51, 66), (73, 66), (72, 94), (52, 94)], c_coat)
    body.rect(52, 68, 7, 24, c_coat_hi)
    # Cross-belt & waist belt
    body.line(71, 68, 52, 88, c_leather, 2)
    body.rect(51, 88, 22, 4, c_leather)
    body.rect(57, 88, 4, 4, c_steel)

    # Dark neck scarf & silver right pauldron
    body.poly([(52, 60), (72, 60), (70, 72), (50, 70)], c_scarf)
    body.ellipse(66, 69, 8, 6, c_steel)
    body.ellipse(65, 67, 6, 4, c_steel_hi)

    # Left-facing heroic 3/4 head
    body.ellipse(59, 51, 7, 8, c_skin)
    body.rect(54, 51, 3, 3, c_eye)
    body.set(55, 52, hex_rgba("#ffffff"))
    # Front hair bangs & ponytail knot
    body.poly([(52, 43), (67, 42), (69, 55), (59, 51), (53, 53)], c_hair)
    body.line(52, 46, 52, 55, c_hair_sh)
    body.circle(69, 43, 4, c_hair_sh)

    # Right arm reaching forward-low to hold primary sword at (44, 102)
    body.poly([(52, 70), (58, 72), (48, 100), (42, 98)], c_coat)
    body.poly([(49, 84), (53, 86), (47, 100), (43, 98)], c_steel)
    body.circle(44, 101, 3, hex_rgba("#382b29"))

    # Back arm tucked slightly behind
    body.poly([(67, 72), (74, 74), (77, 96), (71, 96)], c_coat_dark)

    apply_left_rim(body, c_rim, 40, 148)
    body.outline(C_OUTLINE)

    # --- WindClothSprite: graceful S-curved billowing silver ponytail + tattered gothic coat tails ---
    cloth.poly(
        [
            (67, 42),
            (84, 39),
            (102, 43),
            (118, 49),
            (124, 52),
            (113, 52),
            (98, 50),
            (80, 52),
            (68, 47),
        ],
        c_hair,
    )
    cloth.poly([(72, 47), (92, 47), (112, 53), (121, 58), (105, 57), (84, 54), (69, 50)], c_hair_sh)
    cloth.line(70, 41, 102, 43, hex_rgba("#ffffff"))
    cloth.line(108, 47, 123, 50, c_hair)

    cloth.poly(
        [
            (64, 88),
            (88, 95),
            (112, 105),
            (123, 111),
            (110, 117),
            (94, 115),
            (82, 126),
            (66, 122),
        ],
        c_coat,
    )
    cloth.poly([(68, 98), (94, 105), (116, 113), (103, 118), (80, 115)], c_coat_dark)
    cloth.line(66, 121, 110, 116, c_trim)
    cloth.line(66, 89, 112, 105, c_coat_hi)
    cloth.outline(C_OUTLINE)
    return body, cloth


def draw_kyle() -> Tuple[PixelCanvas, PixelCanvas]:
    body = PixelCanvas(128, 160)
    cloth = PixelCanvas(128, 160)

    c_skin = hex_rgba("#9c684a")
    c_skin_sh = hex_rgba("#6e442e")
    c_armor = hex_rgba("#384757")
    c_armor_hi = hex_rgba("#5d768c")
    c_armor_dk = hex_rgba("#202934")
    c_pants = hex_rgba("#242a35")
    c_boots = hex_rgba("#1b191d")
    c_leather = hex_rgba("#4e3427")
    c_pouch = hex_rgba("#7f9797")
    c_hair = hex_rgba("#727780")
    c_bandage = hex_rgba("#dcdad0")
    c_bandage_sh = hex_rgba("#a4a096")
    c_rim = hex_rgba("#e89b82")

    # Heavy stance legs + solid pelvis/hips connecting torso at y=96..118
    body.poly([(50, 94), (76, 94), (75, 118), (51, 118)], c_pants)
    body.poly([(51, 114), (61, 114), (56, 152), (46, 152)], c_pants)
    body.poly([(64, 114), (75, 114), (80, 152), (70, 152)], c_pants)
    body.rect(45, 144, 11, 8, c_boots)
    body.rect(70, 144, 11, 8, c_boots)

    # Neck & traps connecting head (y=49) to armor (y=62)
    body.poly([(56, 54), (67, 54), (70, 65), (53, 65)], c_skin_sh)

    # Broad armored torso
    body.poly([(48, 62), (78, 62), (76, 98), (50, 98)], c_armor)
    body.poly([(51, 65), (63, 65), (62, 92), (52, 92)], c_armor_hi)
    # Crossed leather straps & utility belt pouches
    body.line(50, 66, 74, 92, c_leather, 3)
    body.line(76, 66, 52, 92, c_leather, 3)
    body.rect(50, 93, 27, 6, c_leather)
    body.rect(49, 95, 9, 8, c_pouch)
    body.rect(68, 95, 8, 7, c_pouch)

    # Large gunmetal pauldrons
    body.ellipse(50, 67, 9, 7, c_armor_hi)
    body.ellipse(75, 67, 9, 7, c_armor)

    # Head with spiky iron-grey hair & scar
    body.ellipse(61, 49, 7, 8, c_skin)
    body.rect(55, 48, 3, 2, hex_rgba("#f0f0f5"))
    body.line(57, 44, 59, 53, c_skin_sh)
    body.poly([(53, 45), (56, 39), (60, 41), (63, 38), (68, 41), (70, 48), (55, 46)], c_hair)

    # Missing right forearm stump (facing forward-left at (42, 92)) wrapped in pale bandages
    body.poly([(45, 70), (54, 72), (48, 90), (40, 88)], c_skin)
    body.poly([(41, 83), (49, 85), (46, 94), (39, 92)], c_bandage)
    body.line(41, 87, 48, 88, c_bandage_sh)

    # Intact left arm behind
    body.poly([(72, 71), (80, 73), (82, 96), (75, 96)], c_skin_sh)
    body.rect(75, 86, 7, 10, c_leather)

    apply_left_rim(body, c_rim, 38, 148)
    body.outline(C_OUTLINE)

    # --- WindClothSprite: whipping pale bandages & ragged battle sash ---
    cloth.poly(
        [
            (46, 86),
            (66, 84),
            (92, 88),
            (116, 82),
            (122, 86),
            (102, 94),
            (76, 95),
            (48, 92),
        ],
        c_bandage,
    )
    cloth.poly([(58, 91), (86, 94), (112, 98), (118, 103), (92, 102), (66, 96)], c_bandage_sh)
    cloth.poly([(68, 95), (90, 102), (115, 114), (105, 119), (82, 110), (66, 101)], c_armor_dk)
    cloth.line(68, 95, 115, 114, c_pouch)
    cloth.outline(C_OUTLINE)
    return body, cloth


def draw_shirou() -> Tuple[PixelCanvas, PixelCanvas]:
    body = PixelCanvas(128, 160)
    cloth = PixelCanvas(128, 160)

    c_tunic = hex_rgba("#6e7540")
    c_tunic_hi = hex_rgba("#8e9756")
    c_tunic_dk = hex_rgba("#454b27")
    c_sleeve = hex_rgba("#d9c5a2")
    c_sleeve_sh = hex_rgba("#a89373")
    c_pants = hex_rgba("#9c8f77")
    c_boots = hex_rgba("#6d482f")
    c_leather = hex_rgba("#523624")
    c_skin = hex_rgba("#f2cdb2")
    c_hair = hex_rgba("#3c2a21")
    c_glasses = hex_rgba("#eef4fa")
    c_rim = hex_rgba("#efc293")

    # Slim boots & trousers (connected solidly under tunic)
    body.rect(53, 108, 19, 10, c_pants)
    body.poly([(55, 114), (62, 114), (58, 152), (51, 152)], c_pants)
    body.poly([(64, 114), (72, 114), (75, 152), (68, 152)], c_pants)
    body.rect(50, 142, 9, 10, c_boots)
    body.rect(68, 142, 8, 10, c_boots)

    # Neck & iron-trimmed tunic collar connecting head (y=54..61) to chest (y=68)
    body.rect(57, 58, 7, 10, c_skin)
    body.poly([(54, 65), (70, 65), (72, 70), (52, 70)], hex_rgba("#5c6158"))

    # Quilted olive-green tunic
    body.poly([(52, 68), (72, 68), (73, 114), (50, 112)], c_tunic)
    body.poly([(53, 70), (62, 70), (62, 110), (52, 110)], c_tunic_hi)
    for sx in (57, 63, 68):
        body.line(sx, 70, sx, 110, c_tunic_dk)
    body.line(53, 70, 71, 94, c_leather, 2)
    body.rect(51, 92, 22, 5, c_leather)
    # Glowing amber & emerald belt vials
    body.rect(52, 92, 3, 6, hex_rgba("#ffae3b"))
    body.set(53, 93, hex_rgba("#fff0b5"))
    body.rect(57, 92, 3, 6, C_TEAL)
    body.set(58, 93, C_TEAL_BRIGHT)
    body.rect(63, 92, 3, 6, hex_rgba("#ffae3b"))

    # Head with dark brown hair & round glasses highlight
    body.ellipse(60, 54, 7, 7, c_skin)
    body.poly([(52, 47), (60, 44), (69, 47), (70, 55), (65, 51), (54, 51)], c_hair)
    body.rect(53, 53, 5, 4, hex_rgba("#8fa368"))
    body.line(53, 53, 58, 53, c_glasses)
    body.set(54, 54, hex_rgba("#ffffff"))
    body.rect(59, 53, 4, 4, hex_rgba("#8fa368"))
    body.line(59, 53, 63, 53, c_glasses)

    # Right arm holding spear forward-low at (45, 98)
    body.poly([(52, 72), (58, 74), (49, 98), (43, 96)], c_sleeve)
    body.line(49, 98, 54, 75, c_sleeve_sh)
    body.circle(45, 98, 3, c_skin)

    # Left arm behind
    body.poly([(68, 72), (74, 74), (76, 96), (70, 96)], c_sleeve_sh)

    apply_left_rim(body, c_rim, 44, 148)
    body.outline(C_OUTLINE)

    # --- WindClothSprite: billowing olive sash & alchemist coat tails ---
    cloth.poly(
        [
            (66, 94),
            (88, 96),
            (112, 103),
            (120, 108),
            (106, 113),
            (86, 111),
            (68, 107),
        ],
        c_tunic,
    )
    cloth.poly([(68, 105), (90, 112), (108, 121), (95, 124), (78, 118), (66, 112)], c_tunic_dk)
    cloth.line(68, 94, 112, 103, c_tunic_hi)
    # Alchemical parchment scarf ribbon
    cloth.poly([(64, 67), (86, 65), (108, 70), (115, 74), (101, 76), (82, 73), (66, 72)], c_sleeve)
    cloth.outline(C_OUTLINE)
    return body, cloth


# ---------------------------------------------------------------------------
# Modular Weapon Sprites (128x160 pre-aligned to hero sockets + glow masks)
# ---------------------------------------------------------------------------
def build_weapons() -> Dict[str, PixelCanvas]:
    res: Dict[str, PixelCanvas] = {}

    def new_pair(name: str) -> Tuple[PixelCanvas, PixelCanvas]:
        w_can = PixelCanvas(128, 160)
        g_can = PixelCanvas(128, 160)
        res[name] = w_can
        res[f"{name}_glow"] = g_can
        return w_can, g_can

    # --- FREY PRIMARY (gripped at (44, 101), angled low forward-left toward (12, 134)) ---
    # 1. Dawnblade
    w, g = new_pair("sword_dawnblade")
    w.line(48, 97, 42, 103, hex_rgba("#6b4628"), 3)  # grip
    w.line(38, 95, 48, 105, hex_rgba("#d8b66c"), 3)  # bronze crossguard
    w.poly([(40, 101), (43, 104), (16, 132), (11, 135), (14, 129)], hex_rgba("#cbd8e6"))
    w.line(40, 102, 12, 134, hex_rgba("#7ef5ff"), 1)
    w.outline(C_OUTLINE)
    g.line(40, 102, 11, 135, hex_rgba("#ffe89c"), 2)
    g.line(39, 102, 12, 134, hex_rgba("#8cf7ff"), 1)

    # 2. Cinderfang (heavy ember greatsword)
    w, g = new_pair("sword_cinderfang")
    w.line(49, 96, 42, 103, hex_rgba("#4e3123"), 3)
    w.line(37, 94, 49, 106, hex_rgba("#52464b"), 4)
    w.poly([(39, 100), (45, 106), (14, 138), (7, 141), (10, 132)], hex_rgba("#38313a"))
    # Serrated teeth + molten edge
    for sx, sy in ((30, 112), (24, 118), (18, 124)):
        w.set(sx - 2, sy - 2, hex_rgba("#ff6b2b"))
    w.line(40, 104, 8, 140, hex_rgba("#ff6b2b"), 2)
    w.outline(C_OUTLINE)
    g.line(40, 104, 8, 140, hex_rgba("#ff7a38"), 2)
    g.line(38, 105, 9, 139, hex_rgba("#ffdf85"), 1)

    # 3. Veil Rapier
    w, g = new_pair("sword_veilrapier")
    w.line(48, 98, 43, 103, hex_rgba("#5a4468"), 2)
    w.circle(43, 101, 4, hex_rgba("#b8bed0"))
    w.line(41, 103, 7, 137, hex_rgba("#dcd6f2"), 2)
    w.outline(C_OUTLINE)
    g.line(40, 104, 7, 137, hex_rgba("#c89eff"), 2)
    g.set(7, 137, hex_rgba("#ffffff"))

    # --- FREY SECONDARY (slung diagonally behind back around (72, 82)) ---
    # 1. Gale Recurve
    w, g = new_pair("bow_galerecurve")
    pts = [(66, 54), (74, 62), (76, 76), (72, 86), (66, 98), (58, 104)]
    for i in range(len(pts) - 1):
        w.line(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], hex_rgba("#c8a86a"), 3)
    w.line(66, 54, 58, 104, hex_rgba("#d8dce6"), 1)
    w.outline(C_OUTLINE)
    g.circle(66, 54, 2, hex_rgba("#6effb8"))
    g.circle(58, 104, 2, hex_rgba("#6effb8"))

    # 2. Obsidian Warbow
    w, g = new_pair("bow_obsidianwarbow")
    pts = [(65, 50), (76, 62), (79, 78), (74, 94), (60, 108)]
    for i in range(len(pts) - 1):
        w.line(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], hex_rgba("#383148"), 4)
    w.line(65, 50, 60, 108, hex_rgba("#cfcae0"), 1)
    w.outline(C_OUTLINE)
    g.line(75, 65, 78, 78, hex_rgba("#c066ff"), 2)
    g.circle(65, 50, 2, hex_rgba("#c066ff"))

    # 3. Splitbow + quiver
    w, g = new_pair("bow_splitbow")
    w.poly([(66, 66), (73, 66), (69, 96), (63, 96)], hex_rgba("#5c4030"))  # quiver
    for qx in (68, 71):
        w.line(qx, 62, qx, 66, hex_rgba("#5ce1ff"), 1)
    w.line(67, 52, 78, 78, hex_rgba("#c8a86a"), 3)
    w.line(78, 78, 60, 104, hex_rgba("#c8a86a"), 3)
    w.line(67, 52, 60, 104, hex_rgba("#d8dce6"), 1)
    w.outline(C_OUTLINE)
    g.circle(78, 78, 2, hex_rgba("#5ce1ff"))
    g.set(68, 62, hex_rgba("#5ce1ff"))

    # --- KYLE PRIMARY (live blue-fire spectral arm erupting from stump (42, 90)) ---
    c_blue_deep = hex_rgba("#1e7be0")
    c_blue_mid = hex_rgba("#38b6ff")
    c_blue_hi = hex_rgba("#5ce8ff")
    c_blue_hot = hex_rgba("#e8fbff")

    # 1. Nocturne Claw (spectral flame forearm + huge rending claws)
    w, g = new_pair("aura_nocturneclaw")
    w.poly([(44, 86), (30, 92), (26, 104), (38, 100), (46, 93)], c_blue_deep)
    w.poly([(42, 88), (31, 93), (29, 101), (39, 97)], c_blue_mid)
    # 3 blazing claws reaching forward-low
    for cx0, cy0, cx1, cy1 in ((28, 97, 14, 108), (27, 101, 15, 116), (32, 103, 24, 120)):
        w.line(cx0, cy0, cx1, cy1, c_blue_hi, 2)
        g.line(cx0, cy0, cx1, cy1, c_blue_hot, 1)
    g.poly([(42, 88), (32, 93), (29, 100), (38, 97)], c_blue_hi)
    g.circle(34, 95, 3, c_blue_hot)

    # 2. Aura Greatsword (colossal spectral claymore formed from blue-fire arm)
    w, g = new_pair("aura_greatsword")
    w.poly([(44, 86), (34, 93), (38, 100), (46, 93)], c_blue_deep)
    w.line(32, 92, 42, 102, hex_rgba("#ff6b8a"), 3)
    w.poly([(36, 96), (40, 101), (10, 134), (4, 138), (8, 128)], c_blue_mid)
    w.outline(hex_rgba("#1b4378"))
    g.poly([(36, 97), (39, 100), (8, 135), (6, 136)], c_blue_hi)
    g.line(35, 98, 6, 136, c_blue_hot, 1)

    # 3. Phantom Palm (bulwark spectral gauntlet + shockwave ring)
    w, g = new_pair("aura_phantompalm")
    w.poly([(44, 85), (28, 90), (24, 104), (36, 106), (46, 94)], c_blue_deep)
    w.poly([(40, 88), (30, 92), (27, 101), (36, 103)], c_blue_mid)
    w.outline(hex_rgba("#1b4378"))
    g.rect(28, 92, 9, 9, c_blue_hi)
    g.circle(24, 98, 9, hex_rgba("#5ce8ff", 110))
    g.circle(32, 96, 3, c_blue_hot)

    # --- KYLE SECONDARY (spectral aura projections behind Kyle's shoulders) ---
    # 1. Rift Grasp (azure vortex wisps behind shoulders)
    w, g = new_pair("proj_riftgrasp")
    for ox, oy in ((74, 62), (82, 74), (78, 86)):
        w.circle(ox, oy, 4, hex_rgba("#6a3dff", 180))
        g.circle(ox, oy, 3, c_blue_hi)
        g.line(ox, oy, ox + 8, oy - 6, c_blue_hot, 1)

    # 2. Veil Lash (twin azure-violet spectral whip ribbons)
    w, g = new_pair("proj_veillash")
    w.line(74, 70, 94, 58, hex_rgba("#b45eff"), 2)
    w.line(94, 58, 110, 64, hex_rgba("#e05bff"), 2)
    w.line(74, 80, 98, 76, c_blue_mid, 2)
    w.line(98, 76, 114, 84, c_blue_hi, 2)
    g.line(76, 70, 108, 63, hex_rgba("#f0a6ff"), 1)
    g.line(76, 80, 112, 83, c_blue_hot, 1)

    # 3. Soul Lance (hovering condensed spectral rail-lance behind torso)
    w, g = new_pair("proj_soullance")
    w.line(88, 52, 54, 112, c_blue_mid, 3)
    w.poly([(88, 52), (94, 42), (84, 48)], c_blue_hi)
    g.line(93, 43, 54, 112, c_blue_hot, 1)

    # --- SHIROU PRIMARY (gripped at (45, 98), long polearms held across body) ---
    # 1. Vanguard Pike
    w, g = new_pair("spear_vanguardpike")
    w.line(82, 62, 22, 122, hex_rgba("#755033"), 2)
    w.poly([(22, 122), (10, 134), (16, 122), (24, 116)], hex_rgba("#cfd8e4"))
    w.outline(C_OUTLINE)
    g.line(22, 122, 10, 134, C_TEAL, 2)
    g.set(10, 134, C_TEAL_BRIGHT)

    # 2. Sanctum Halberd
    w, g = new_pair("spear_halberd")
    w.line(82, 62, 20, 124, hex_rgba("#6a462c"), 2)
    w.poly([(22, 122), (9, 135), (14, 120)], hex_rgba("#d8dce6"))
    w.poly([(23, 121), (32, 130), (20, 138), (15, 128)], hex_rgba("#d8b66c"))
    w.outline(C_OUTLINE)
    g.circle(23, 128, 3, C_TEAL)
    g.line(18, 126, 9, 135, C_TEAL_BRIGHT, 1)

    # 3. Luminous Javelin
    w, g = new_pair("spear_javelin")
    w.line(80, 64, 18, 126, hex_rgba("#5c7048"), 2)
    w.poly([(18, 126), (8, 136), (14, 123)], hex_rgba("#9cfce8"))
    w.outline(C_OUTLINE)
    g.line(26, 118, 8, 136, C_TEAL, 2)
    g.set(8, 136, C_TEAL_BRIGHT)

    # --- SHIROU SECONDARY (alchemical harness / buckler / scrolls at back/side) ---
    # 1. Volatile Flask (glowing amber phosphor lantern flask + harness)
    w, g = new_pair("kit_volatileflask")
    w.rect(68, 78, 10, 12, hex_rgba("#4e3424"))
    w.circle(74, 92, 5, hex_rgba("#ff8f2b"))
    w.outline(C_OUTLINE)
    g.circle(74, 92, 3, hex_rgba("#ffe49e"))

    # 2. Aegis Buckler (round iron-rimmed oak shield behind shoulder)
    w, g = new_pair("kit_aegisbuckler")
    w.circle(74, 82, 11, hex_rgba("#6e4c30"))
    w.circle(74, 82, 7, hex_rgba("#8c6540"))
    w.circle(74, 82, 3, hex_rgba("#d8b66c"))
    w.outline(C_OUTLINE)
    g.circle(74, 82, 2, hex_rgba("#ffe89e"))

    # 3. Scroll of Warding (inscribed scrolls + glowing emerald seal ribbons)
    w, g = new_pair("kit_wardscroll")
    w.line(68, 66, 78, 92, hex_rgba("#dfd4b8"), 4)
    w.line(74, 68, 84, 90, hex_rgba("#cfc2a0"), 3)
    w.outline(C_OUTLINE)
    g.line(72, 76, 86, 84, C_TEAL, 2)
    g.set(86, 84, C_TEAL_BRIGHT)

    return res


def main() -> None:
    os.makedirs(ENV_DIR, exist_ok=True)
    os.makedirs(HERO_DIR, exist_ok=True)
    os.makedirs(WEAPON_DIR, exist_ok=True)

    build_sky_backdrop().save_png(os.path.join(ENV_DIR, "sky_backdrop.png"))
    build_clouds(far=True).save_png(os.path.join(ENV_DIR, "clouds_far.png"))
    build_clouds(far=False).save_png(os.path.join(ENV_DIR, "clouds_near.png"))

    citadel, windows = build_citadel()
    citadel.save_png(os.path.join(ENV_DIR, "citadel_mid.png"))
    windows.save_png(os.path.join(ENV_DIR, "citadel_windows.png"))

    for i, mono in enumerate(build_monoliths(), start=1):
        mono.save_png(os.path.join(ENV_DIR, f"monolith_{i}.png"))

    build_ruins_mid().save_png(os.path.join(ENV_DIR, "ruins_mid.png"))
    build_cliff_fg().save_png(os.path.join(ENV_DIR, "cliff_fg.png"))

    lan, glow, ember = build_hanging_lantern()
    lan.save_png(os.path.join(ENV_DIR, "hanging_lantern.png"))
    glow.save_png(os.path.join(ENV_DIR, "lantern_glow.png"))
    ember.save_png(os.path.join(ENV_DIR, "ember_px.png"))

    for name, fn in (("frey", draw_frey), ("kyle", draw_kyle), ("shirou", draw_shirou)):
        body, cloth = fn()
        body.save_png(os.path.join(HERO_DIR, f"{name}_body.png"))
        cloth.save_png(os.path.join(HERO_DIR, f"{name}_cloth.png"))

    weapons = build_weapons()
    for name, can in weapons.items():
        can.save_png(os.path.join(WEAPON_DIR, f"{name}.png"))

    print(
        f"Generated env(11), heroes(6), weapons({len(weapons)}) PNGs in {BASE_DIR}"
    )


if __name__ == "__main__":
    main()
