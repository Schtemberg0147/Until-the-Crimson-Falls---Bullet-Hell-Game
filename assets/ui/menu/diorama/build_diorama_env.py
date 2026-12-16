#!/usr/bin/env python3
"""
Hyper Light Drifter-inspired multi-plane pixel-art environment generator for
the Obsidian Sanctum main menu diorama (480x270 viewport, 512x286 parallax overscan).

Pure Python stdlib (no Pillow). Writes ONLY to assets/ui/menu/diorama/env/.
Every PNG can be replaced 1:1 by hand-drawn pixel art without code changes.
"""

from __future__ import annotations

import math
import os
import struct
import zlib
from typing import List, Tuple

RGBA = Tuple[int, int, int, int]

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
ENV_DIR = os.path.join(BASE_DIR, "env")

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
        p = max(1, int(round(period_x * freq)))
        xi = math.floor(x * freq)
        yi = math.floor(y * freq)
        fx = (x * freq) - xi
        fy = (y * freq) - yi
        sx = fx * fx * (3.0 - 2.0 * fx)
        sy = fy * fy * (3.0 - 2.0 * fy)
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
        for y in range(max(0, int(math.floor(cy - r - 1))), min(self.h, int(math.ceil(cy + r + 2)))):
            for x in range(max(0, int(math.floor(cx - r - 1))), min(self.w, int(math.ceil(cx + r + 2)))):
                dx = (x + 0.5) - cx
                dy = (y + 0.5) - cy
                if dx * dx + dy * dy <= r2:
                    self.plot(x, y, c)

    def ellipse(self, cx: float, cy: float, rx: float, ry: float, c: RGBA) -> None:
        for y in range(max(0, int(math.floor(cy - ry - 1))), min(self.h, int(math.ceil(cy + ry + 2)))):
            for x in range(max(0, int(math.floor(cx - rx - 1))), min(self.w, int(math.ceil(cx + rx + 2)))):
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
# Palette: Atmospheric Perspective (Warm Pale Horizon -> Deep Obsidian FG)
# ---------------------------------------------------------------------------
SKY_RAMP = [
    hex_rgba("#160e1d"),
    hex_rgba("#231326"),
    hex_rgba("#381a30"),
    hex_rgba("#5a2439"),
    hex_rgba("#863648"),
    hex_rgba("#b55457"),
    hex_rgba("#d98374"),
    hex_rgba("#efc3a4"),
    hex_rgba("#f7dfbe"),
]

C_MOON_CORE = hex_rgba("#241222")
C_MOON_RING = hex_rgba("#fff6da")
C_MOON_GLOW = hex_rgba("#f1c29d")

C_CRYS_DEEP = hex_rgba("#134b4a")
C_CRYS_MID = hex_rgba("#249c8e")
C_CRYS_BRIGHT = hex_rgba("#52efd2")
C_CRYS_SPEC = hex_rgba("#d8fff7")

C_AMBER = hex_rgba("#ffb347")
C_AMBER_HOT = hex_rgba("#fff0b5")


# ---------------------------------------------------------------------------
# 1. Sky Backdrop + Vertical Celestial Eclipse Light Pillars (512x286)
# ---------------------------------------------------------------------------
def build_sky_backdrop() -> PixelCanvas:
    w, h = 512, 286
    c = PixelCanvas(w, h)
    eclipse_cx, eclipse_cy = 256.0, 84.0

    # Clean HLD stepped flat sky bands (narrow subtle seam transitions only)
    for y in range(h):
        ny = y / float(h - 1)
        if ny <= 0.62:
            t = (ny / 0.62) ** 1.08
        else:
            t = max(0.50, 1.0 - (ny - 0.62) * 1.15)
        scaled = t * (len(SKY_RAMP) - 1)
        idx = int(math.floor(scaled))
        frac = scaled - idx
        for x in range(w):
            # Subtle 2-step seam break only near transitions (avoids muddy Bayer noise)
            if frac > 0.80:
                ci = min(len(SKY_RAMP) - 1, idx + (1 if ((x + y) & 1) == 0 else 0))
            else:
                ci = idx
            c.set(x, y, SKY_RAMP[ci])

    # Iconic HLD vertical celestial eclipse light pillars rising behind the citadel
    pillars = [
        (232, 3, 22),
        (240, 5, 34),
        (248, 12, 48),
        (262, 6, 36),
        (271, 3, 26),
        (279, 2, 18),
    ]
    for px0, pw, alpha_max in pillars:
        for y in range(0, 198):
            fade = max(0.0, min(1.0, 1.0 - abs(y - 84.0) / 118.0))
            a = int(alpha_max * (0.45 + 0.55 * fade))
            col = (252, 214, 182, a)
            for x in range(px0, px0 + pw):
                c.plot(x, y, col)

    # Crisp flat-stepped atmospheric halo rings around the eclipse
    halo_rings = [
        (58.0, (244, 174, 146, 22)),
        (44.0, (248, 194, 160, 34)),
        (33.0, (254, 216, 178, 52)),
        (27.8, (255, 232, 196, 86)),
    ]
    for rad, col in halo_rings:
        c.circle(eclipse_cx, eclipse_cy, rad, col)

    # Crisp twinkling pixel stars in upper zenith sky (skip inside pillars/eclipse)
    for y in range(8, 86):
        for x in range(10, w - 10):
            dx = x - eclipse_cx
            dy = y - eclipse_cy
            if dx * dx + dy * dy < 34 * 34:
                continue
            r = hash2(x, y, 777)
            if r > 0.9968:
                col = hex_rgba("#fff0d6", 210 if r > 0.9988 else 125)
                c.plot(x, y, col)
                if r > 0.9992:
                    c.plot(x + 1, y, hex_rgba("#f4cfa8", 110))
                    c.plot(x, y + 1, hex_rgba("#f4cfa8", 110))

    # Eclipse core & crisp glowing ivory-gold corona
    c.circle(eclipse_cx, eclipse_cy, 24.8, C_MOON_RING)
    c.circle(eclipse_cx, eclipse_cy, 22.4, C_MOON_CORE)
    # Asymmetric crescent highlight on upper-left rim
    for y in range(int(eclipse_cy - 27), int(eclipse_cy + 27)):
        for x in range(int(eclipse_cx - 27), int(eclipse_cx + 27)):
            dx = (x + 0.5) - eclipse_cx
            dy = (y + 0.5) - eclipse_cy
            d = math.sqrt(dx * dx + dy * dy)
            if 22.3 <= d <= 25.4 and (dx - dy) < 10.0:
                c.set(x, y, C_MOON_RING)

    return c


# ---------------------------------------------------------------------------
# 2. Sculpted HLD Volumetric Cumulus Clouds + Cirrus Wisps (480x270 tiling)
# ---------------------------------------------------------------------------
def build_clouds(far: bool) -> PixelCanvas:
    w, h = 480, 270
    c = PixelCanvas(w, h)

    if far:
        col_rim = hex_rgba("#fae6cc", 252)
        col_lit = hex_rgba("#e59d8a", 248)
        col_mid = hex_rgba("#a84c58", 244)
        col_shd = hex_rgba("#642a3d", 240)
        # Overlapping rounded HLD cumulus puff towers framing left and right flanks
        puffs = [
            # (cx, cy, rx, ry)
            (18, 128, 38, 28), (54, 110, 44, 34), (96, 122, 40, 28),
            (132, 136, 36, 24), (168, 146, 32, 20), (206, 152, 28, 18),
            (256, 158, 36, 16),  # Dips open behind eclipse & central citadel
            (304, 146, 32, 22), (344, 126, 42, 32), (388, 112, 46, 36),
            (432, 124, 42, 30), (464, 134, 34, 24),
            # Upper stepped crown puffs
            (42, 92, 22, 18), (74, 96, 26, 20), (366, 94, 26, 20), (404, 96, 24, 18),
            (116, 114, 20, 16), (326, 114, 22, 16), (446, 112, 20, 16),
        ]
        bottom_clip = 186
    else:
        col_rim = hex_rgba("#f0bfa4", 236)
        col_lit = hex_rgba("#c86764", 232)
        col_mid = hex_rgba("#823446", 228)
        col_shd = hex_rgba("#461e30", 222)
        puffs = [
            (26, 152, 46, 22), (82, 144, 48, 24), (140, 156, 44, 20),
            (192, 166, 38, 16), (256, 174, 42, 14), (318, 162, 42, 18),
            (374, 146, 50, 24), (432, 152, 46, 22),
            (62, 134, 24, 14), (356, 136, 26, 14), (408, 138, 24, 14),
        ]
        bottom_clip = 200

    # Paint overlapping rounded puffs with internal sunlit volume (true HLD chunky clouds!)
    # Draw darker back-shadow puffs first, then mid-tone body puffs, then sunlit crown puffs!
    shd_puffs = [(cx, cy + 5, rx + 2, ry) for (cx, cy, rx, ry) in puffs]
    mid_puffs = [(cx, cy + 1, rx, ry - 1) for (cx, cy, rx, ry) in puffs]
    lit_puffs = [(cx - (2 if cx < 240 else -2), cy - int(ry * 0.28), int(rx * 0.78), int(ry * 0.56)) for (cx, cy, rx, ry) in puffs]
    rim_puffs = [(cx - (3 if cx < 240 else -3), cy - int(ry * 0.44), int(rx * 0.58), int(ry * 0.32)) for (cx, cy, rx, ry) in puffs]

    def paint_puff_set(plist: List[Tuple[int, int, int, int]], col: RGBA) -> None:
        for cx, cy, rx, ry in plist:
            if rx < 3 or ry < 3:
                continue
            y0 = max(0, int(cy - ry - 1))
            y1 = min(bottom_clip, int(cy + ry + 2))
            for y in range(y0, y1):
                dy = (y - cy) / float(ry)
                if abs(dy) > 1.0:
                    continue
                span = rx * math.sqrt(max(0.0, 1.0 - dy * dy))
                span = math.floor(span / 2.0) * 2.0 + 1.0
                for xi in range(int(cx - span), int(cx + span) + 1):
                    c.set(xi % w, y, col)

    # Continuous cloud base band down to stepped bottom_clip
    for cx, cy, rx, ry in puffs:
        for xi in range(int(cx - rx), int(cx + rx) + 1):
            x = xi % w
            wave = int(5.0 * math.sin(x * math.tau / w * 4.0 + (0.0 if far else 1.7)))
            for y in range(max(0, cy), min(h, bottom_clip - 6 + wave)):
                c.set(x, y, col_shd)

    paint_puff_set(shd_puffs, col_shd)
    paint_puff_set(mid_puffs, col_mid)
    paint_puff_set(lit_puffs, col_lit)
    paint_puff_set(rim_puffs, col_rim)
    # Crisp 2-px brightest sunlit rim ONLY on pixels whose top neighbor is sky
    for x in range(w):
        for y in range(1, bottom_clip):
            if c.get(x, y)[3] > 0 and c.get(x, y - 1)[3] == 0:
                c.set(x, y, col_rim)
                if y + 1 < bottom_clip and c.get(x, y + 1)[3] > 0:
                    c.set(x, y + 1, col_rim)

    # Swept painterly HLD cirrus cloud wisps in upper sky (clean chunky horizontal ribbons)
    if far:
        cirrus = [
            (46, 54, 42, 4), (62, 50, 26, 3),
            (346, 56, 48, 4), (366, 52, 28, 3),
            (384, 68, 36, 3), (124, 72, 30, 3),
        ]
        for cx, cy, rx, ry in cirrus:
            for y in range(cy - ry, cy + ry + 1):
                dy = (y - cy) / float(max(1, ry))
                if abs(dy) > 1.0:
                    continue
                span = int(rx * math.sqrt(max(0.0, 1.0 - dy * dy)))
                for xi in range(cx - span, cx + span + 1):
                    c.plot(xi % w, y, hex_rgba("#f5d9bd", 155 if y <= cy else 95))

    return c


# ---------------------------------------------------------------------------
# 3. Distant Atmospheric Mountain Range (512x286) [NEW]
# ---------------------------------------------------------------------------
def build_mountains_far() -> PixelCanvas:
    w, h = 512, 286
    c = PixelCanvas(w, h)

    # Hazy horizon-tinted values so mountains sit MILES behind the citadel
    c_far_base = hex_rgba("#6c3448")
    c_far_lit = hex_rgba("#904858")
    c_far_rim = hex_rgba("#cf8378")

    c_near_base = hex_rgba("#52283d")
    c_near_lit = hex_rgba("#74384c")
    c_near_rim = hex_rgba("#b86b68")

    # Back mountain range
    for x in range(w):
        # Dips into a broad saddle behind the central citadel (x ~ 256)
        saddle = 26.0 * math.exp(-((x - 256.0) / 112.0) ** 2)
        n1 = value_noise(x * 0.018, 1.4, 301) * 32.0
        n2 = value_noise(x * 0.055, 4.2, 307) * 10.0
        ry = int(144.0 + saddle - n1 - n2 * 0.5)
        # Slope direction determines sunlit vs shaded ridge facet
        n1_r = value_noise((x + 3) * 0.018, 1.4, 301) * 32.0
        slope_faces_eclipse = (x < 256 and n1_r < n1) or (x >= 256 and n1_r > n1)
        for y in range(max(0, ry), 240):
            if y <= ry + 1:
                col = c_far_rim
            elif slope_faces_eclipse and y < ry + 20:
                col = c_far_lit
            else:
                col = c_far_base
            # Soft horizon mist fade near valley floor
            if y > 192:
                fade = min(1.0, (y - 192) / 36.0)
                col = lerp_rgba(col, hex_rgba("#b05a5c"), fade * 0.45)
            c.set(x, y, col)

    # Secondary lower foothill ridge flanking the valley
    for x in range(w):
        saddle = 34.0 * math.exp(-((x - 256.0) / 96.0) ** 2)
        n1 = value_noise(x * 0.026, 8.1, 411) * 24.0
        n2 = value_noise(x * 0.075, 2.7, 419) * 8.0
        ry = int(164.0 + saddle - n1 - n2 * 0.4)
        slope = value_noise((x + 2) * 0.026, 8.1, 411) - value_noise((x - 2) * 0.026, 8.1, 411)
        lit = (x < 256 and slope < 0) or (x >= 256 and slope > 0)
        for y in range(max(0, ry), 245):
            if y == ry:
                col = c_near_rim
            elif lit and y < ry + 16:
                col = c_near_lit
            else:
                col = c_near_base
            c.set(x, y, col)

    return c


# ---------------------------------------------------------------------------
# 4. 3-Tier Atmospheric Obsidian Sanctum Citadel + Windows + Crystals (512x286)
# ---------------------------------------------------------------------------
def build_citadel() -> Tuple[PixelCanvas, PixelCanvas, PixelCanvas]:
    w, h = 512, 286
    body = PixelCanvas(w, h)
    win = PixelCanvas(w, h)
    crys = PixelCanvas(w, h)

    # 3 distinct atmospheric depth tiers (far hazy rose-plum -> mid twilight -> front bastion)
    t1_shd, t1_lit, t1_rim = hex_rgba("#4e2c42"), hex_rgba("#6b3c53"), hex_rgba("#d98b7c")
    t2_shd, t2_lit, t2_rim = hex_rgba("#352038"), hex_rgba("#4f304d"), hex_rgba("#e89d86")
    t3_shd, t3_lit, t3_rim = hex_rgba("#24192e"), hex_rgba("#392742"), hex_rgba("#c97d72")

    c_gold = hex_rgba("#ffe7a6")
    c_gold_dim = hex_rgba("#e0994c")

    base_y = 204

    def draw_spire(
        cx: int,
        width: int,
        top_y: int,
        bot_y: int,
        shd: RGBA,
        lit: RGBA,
        rim: RGBA,
        has_crystal: bool = False,
        tier: int = 2,
    ) -> None:
        hw = width // 2
        roof_h = int(width * 1.15) + 5
        body.rect(cx - hw, top_y + roof_h, width, bot_y - (top_y + roof_h), shd)
        # Lit facet facing eclipse center (x=256)
        lit_w = max(2, width // 3)
        if cx >= 256:
            body.rect(cx - hw + 1, top_y + roof_h + 2, lit_w, bot_y - (top_y + roof_h + 4), lit)
        else:
            body.rect(cx + hw - lit_w - 1, top_y + roof_h + 2, lit_w, bot_y - (top_y + roof_h + 4), lit)
        # Gothic stepped pitched roof
        body.poly([(cx, top_y), (cx - hw - 2, top_y + roof_h), (cx + hw + 2, top_y + roof_h)], shd)
        body.poly([(cx, top_y + 2), (cx - hw - 1, top_y + roof_h), (cx, top_y + roof_h)], lit)
        # Crisp backlit eclipse edge
        body.line(cx, top_y, cx - hw - 2, top_y + roof_h, rim)
        body.line(cx - hw, top_y + roof_h, cx - hw, bot_y, lit)
        # Finial needle
        body.line(cx, top_y - 5, cx, top_y, rim if tier >= 2 else lit)
        if has_crystal:
            crys.set(cx, top_y - 7, C_CRYS_SPEC)
            crys.set(cx, top_y - 6, C_CRYS_BRIGHT)
            crys.set(cx - 1, top_y - 5, C_CRYS_MID)
            crys.set(cx + 1, top_y - 5, C_CRYS_MID)

    # --- TIER 1 (Back hazy outer cathedral skyline & vaulted dome) ---
    body.poly([(176, 212), (192, 178), (318, 178), (336, 212)], t1_shd)
    draw_spire(192, 9, 134, base_y, t1_shd, t1_lit, t1_rim, has_crystal=False, tier=1)
    draw_spire(208, 11, 114, base_y, t1_shd, t1_lit, t1_rim, has_crystal=True, tier=1)
    draw_spire(230, 12, 100, base_y, t1_shd, t1_lit, t1_rim, has_crystal=False, tier=1)
    draw_spire(282, 12, 102, base_y, t1_shd, t1_lit, t1_rim, has_crystal=False, tier=1)
    draw_spire(304, 11, 118, base_y, t1_shd, t1_lit, t1_rim, has_crystal=True, tier=1)
    draw_spire(320, 8, 138, base_y, t1_shd, t1_lit, t1_rim, has_crystal=False, tier=1)
    # Distant vaulted cathedral dome behind keep
    body.ellipse(256, 126, 26, 20, t1_shd)
    body.ellipse(252, 125, 16, 14, t1_lit)

    # --- TIER 2 (Main Obsidian Sanctum Keep, Nave & Flying Buttresses) ---
    draw_spire(218, 14, 104, base_y, t2_shd, t2_lit, t2_rim, has_crystal=False, tier=2)
    draw_spire(236, 12, 114, base_y, t2_shd, t2_lit, t2_rim, has_crystal=True, tier=2)
    # Grand Central Cathedral Keep piercing into the eclipse
    draw_spire(256, 26, 56, base_y, t2_shd, t2_lit, t2_rim, has_crystal=True, tier=2)
    draw_spire(276, 13, 100, base_y, t2_shd, t2_lit, t2_rim, has_crystal=False, tier=2)
    draw_spire(292, 12, 120, base_y, t2_shd, t2_lit, t2_rim, has_crystal=True, tier=2)

    # Stepped gothic nave & upper curtain walls
    body.rect(206, 152, 100, 52, t2_shd)
    body.rect(224, 136, 64, 66, t2_lit)
    body.rect(236, 120, 40, 82, t2_shd)
    body.rect(238, 122, 10, 78, t2_lit)
    # Flying buttress arches (left & right)
    for bx in (204, 216, 226):
        body.line(bx, 154, bx + 12, 138, t2_rim, 1)
        body.line(bx, 155, bx + 12, 139, t2_shd, 2)
    for bx in (306, 294, 284):
        body.line(bx, 154, bx - 12, 138, t2_lit, 1)
        body.line(bx, 155, bx - 12, 139, t2_shd, 2)

    # --- TIER 3 (Lower Front Bastion, Stepped Fortress Plateau & Battlements) ---
    body.poly(
        [(182, 214), (196, 186), (218, 178), (294, 178), (316, 188), (332, 214)],
        t3_shd,
    )
    body.rect(208, 166, 96, 36, t3_shd)
    body.rect(210, 168, 22, 32, t3_lit)
    body.rect(244, 162, 24, 40, t3_shd)
    body.line(208, 166, 304, 166, t3_rim)
    for mx in range(208, 304, 4):
        body.rect(mx, 162, 2, 4, t3_lit if mx < 260 else t3_shd)

    # Grand gothic pointed archway gate at front bastion
    body.poly([(256, 176), (249, 184), (249, 200), (263, 200), (263, 184)], hex_rgba("#161020"))
    body.line(256, 176, 249, 184, t3_rim)

    # Soft misty fade along the citadel base so it floats out of the valley haze
    mist_col = hex_rgba("#9c4f59")
    for y in range(190, 216):
        t = (y - 190) / 26.0
        for x in range(172, 342):
            cur = body.get(x, y)
            if cur[3] > 0:
                blended = lerp_rgba(cur, mist_col, t * 0.58)
                a = int(cur[3] * max(0.0, 1.0 - max(0.0, (y - 202) / 14.0)))
                body.set(x, y, (blended[0], blended[1], blended[2], a))

    # --- Warm Unshaded Lancet Windows & Rose Window ---
    # Rose window in central keep
    win.circle(256, 134, 3.2, c_gold_dim)
    win.circle(256, 134, 1.8, c_gold)
    # High tower lancet windows
    for wx in (218, 236, 251, 256, 261, 276, 292):
        wy = 144 if abs(wx - 256) < 8 else 150
        win.rect(wx, wy, 2, 6, c_gold)
        win.set(wx, wy + 7, c_gold_dim)
    # Bastion wall gallery windows
    for wx in range(214, 300, 7):
        if 248 <= wx <= 264:
            continue
        win.rect(wx, 174, 2, 5, c_gold_dim)
        if wx % 14 == 0:
            win.set(wx, 176, c_gold)
    # Glowing bastion portal brazier
    win.rect(255, 188, 2, 5, c_gold)
    win.set(255, 186, C_AMBER_HOT)

    # --- Distant Sanctum Base Crystal Spires (shift red on Endless hover!) ---
    for cx, cy, ch in ((224, 194, 7), (242, 196, 5), (270, 196, 5), (288, 194, 7)):
        crys.line(cx, cy, cx, cy - ch, C_CRYS_MID, 2)
        crys.line(cx, cy - 1, cx, cy - ch, C_CRYS_BRIGHT, 1)
        crys.set(cx, cy - ch, C_CRYS_SPEC)

    return body, win, crys


# ---------------------------------------------------------------------------
# 5. Faceted Atmospheric Floating Monoliths (3 staggered depth sprites)
# ---------------------------------------------------------------------------
def build_monoliths() -> List[PixelCanvas]:
    # (w, h, seed, left_lit, mid, right_shd, rune_is_teal)
    specs = [
        (28, 56, 101, "#7c475a", "#44283e", "#28182b", False),  # Farther left (hazier)
        (36, 50, 202, "#6c3e52", "#352136", "#1d1526", False),  # High mid-center
        (28, 52, 303, "#5a364c", "#2a1d32", "#151220", True),   # Closer right (crisper)
    ]
    out: List[PixelCanvas] = []
    for w, h, seed, lit_hex, mid_hex, shd_hex, is_teal in specs:
        c = PixelCanvas(w, h)
        cx = w * 0.5
        c_lit = hex_rgba(lit_hex)
        c_mid = hex_rgba(mid_hex)
        c_shd = hex_rgba(shd_hex)
        c_rim = hex_rgba("#d88e7e") if not is_teal else hex_rgba("#82c8be")

        # Angular faceted crystal-obelisk silhouette (lineless HLD planes!)
        top_y = 4
        mid_y = int(h * 0.42)
        bot_y = h - 10
        hw = w * 0.36
        # Full body shadow facet
        c.poly([(cx, top_y), (cx - hw, mid_y), (cx, bot_y), (cx + hw, mid_y)], c_shd)
        # Center plane
        c.poly([(cx, top_y), (cx - hw * 0.55, mid_y), (cx, bot_y), (cx + hw * 0.32, mid_y)], c_mid)
        # Left sunlit facet
        c.poly([(cx, top_y), (cx - hw, mid_y), (cx - hw * 0.25, bot_y - 4), (cx - hw * 0.15, mid_y)], c_lit)
        # Crisp left rim line
        c.line(int(cx), top_y, int(cx - hw), mid_y, c_rim)

        # Glowing vertical rune slit
        ry0 = mid_y - 6
        ry1 = mid_y + 7
        for ry in range(ry0, ry1):
            c.set(int(cx), ry, C_CRYS_BRIGHT if is_teal else hex_rgba("#ff6a62"))
        c.set(int(cx), mid_y, C_CRYS_SPEC if is_teal else hex_rgba("#ffe4b8"))

        # Trailing floating stone splinters underneath
        c.rect(int(cx - 3), h - 8, 3, 3, c_mid)
        c.rect(int(cx + 2), h - 6, 2, 2, c_lit)
        c.set(int(cx - 1), h - 3, c_shd)
        out.append(c)
    return out


# ---------------------------------------------------------------------------
# 6. Drifting Valley Mist Veil (480x270 seamless horizontal tiling) [NEW]
# ---------------------------------------------------------------------------
def build_valley_mist() -> PixelCanvas:
    w, h = 480, 270
    c = PixelCanvas(w, h)
    # Soft stepped rose-mauve fog ribbon veiling the citadel base (y = 166..226)
    col_top = hex_rgba("#e59d8d", 86)
    col_mid = hex_rgba("#b86369", 112)
    col_bot = hex_rgba("#7a374b", 76)

    for x in range(w):
        nx = (x / float(w)) * 6.0
        n1 = fbm_periodic_x(nx, 1.9, 6, octaves=3, seed=612)
        n2 = fbm_periodic_x(nx * 2.0, 4.7, 12, octaves=2, seed=619)
        top_y = int(178 + (n1 - 0.5) * 24.0 + (n2 - 0.5) * 8.0)
        bot_y = int(218 + (n1 - 0.5) * 14.0)
        for y in range(top_y, min(h, bot_y)):
            d = y - top_y
            # Chunky horizontal fog wisps
            if d < 5:
                c.set(x, y, col_top)
            elif d < 18:
                c.set(x, y, col_mid)
            else:
                c.set(x, y, col_bot)
    return c


# ---------------------------------------------------------------------------
# 7. Chasm Reflective River & Cascading Waterfall (512x286) [NEW]
# ---------------------------------------------------------------------------
def build_chasm_water() -> PixelCanvas:
    w, h = 512, 286
    c = PixelCanvas(w, h)

    # Twilight chasm water palette (HLD Ref #1 indigo-teal basin + warm peach sky reflections)
    c_deep = hex_rgba("#182840")
    c_mid = hex_rgba("#243e59")
    c_shallow = hex_rgba("#38617a")
    c_refl_rose = hex_rgba("#cc837c")
    c_refl_peach = hex_rgba("#f1c6a8")
    c_foam = hex_rgba("#f6e5d2")
    c_rock_drop = hex_rgba("#331d34")
    c_rock_lit = hex_rgba("#4c2a44")

    # 1. Upper plateau river terrace (y = 200..217) feeding the waterfall
    for y in range(200, 218):
        t = (y - 200) / 18.0
        cx = 254.0 - math.sin(t * 2.2) * 14.0
        hw = 28.0 + 14.0 * t
        for x in range(int(cx - hw), int(cx + hw) + 1):
            col = c_mid if abs(x - cx) > hw * 0.55 else c_shallow
            if y in (203, 204, 208, 209, 213) and abs(x - cx) < hw * 0.62:
                col = c_refl_peach if y in (203, 208) else c_refl_rose
            c.set(x, y, col)

    # 2. Dark stepped waterfall cliff face separating upper river from lower chasm lake (y = 216..244)
    for x in range(214, 300):
        top_j = 216 + int((value_noise(x * 0.14, 3.3, 51) - 0.5) * 4.0)
        for y in range(top_j, 246):
            facet = value_noise(x * 0.08, y * 0.04, 83)
            c.set(x, y, c_rock_lit if facet > 0.52 else c_rock_drop)

    # 3. Wide lower twilight lake basin (y = 242..286) opening toward the viewer
    for y in range(242, h):
        t = (y - 242) / float(h - 242)
        cx = 256.0 + math.sin(t * 2.8) * 12.0
        hw = 48.0 + 52.0 * t
        for x in range(max(130, int(cx - hw)), min(390, int(cx + hw) + 1)):
            dn = abs(x - cx) / max(1.0, hw)
            col = c_deep if dn > 0.78 else (c_mid if dn > 0.42 else c_shallow)
            c.set(x, y, col)

    # Chunky HLD zig-zag peach-ivory sky reflections snaking down the lower lake (HLD Ref #1!)
    zig_bands = [
        (246, 250, 248, 266),
        (251, 254, 256, 276),
        (256, 259, 246, 268),
        (261, 265, 254, 282),
        (267, 271, 244, 274),
        (273, 277, 252, 288),
        (279, 284, 238, 278),
    ]
    for y0, y1, x0, x1 in zig_bands:
        for y in range(y0, min(h, y1)):
            shift = (y - y0) * 2
            for x in range(x0 + shift, x1 + shift):
                edge = (x < x0 + shift + 4) or (x > x1 + shift - 4)
                c.set(x, y, c_refl_rose if edge else c_refl_peach)

    # 4. Crisp vertical cascading waterfall ribbon pouring over the rock cliff (x = 249..255, y = 213..246)
    for y in range(213, 246):
        c.rect(249, y, 7, 1, c_shallow)
        c.rect(250, y, 4, 1, c_foam)
        if y % 3 != 0:
            c.set(251 + (y % 2), y, hex_rgba("#ffffff"))
        # Second thinner side trickle
        if y > 218 and y % 2 == 0:
            c.set(258, y, c_refl_peach)
    # Misty splash foam crest & base pool
    c.ellipse(252, 246, 11, 3, c_foam)
    c.ellipse(252, 245, 6, 2, hex_rgba("#ffffff"))

    return c


# ---------------------------------------------------------------------------
# 8. Mid-Far Stepped Canyon Gorge Walls (512x286) [NEW]
# ---------------------------------------------------------------------------
def build_chasm_mid_far() -> PixelCanvas:
    w, h = 512, 286
    c = PixelCanvas(w, h)

    # Chunky HLD faceted purple-mauve canyon bluffs (no barcode stripes, organic stepped terraces!)
    c_top = hex_rgba("#9c5460")
    c_top_hi = hex_rgba("#cc7b78")
    c_face_lit = hex_rgba("#64374e")
    c_face_mid = hex_rgba("#45253c")
    c_face_shd = hex_rgba("#2c1930")
    c_vine = hex_rgba("#381f34")
    c_carve = hex_rgba("#7a445a")

    def draw_stepped_bluff(pts: List[Tuple[float, float]], seed: int, lit_side: str) -> None:
        # Fill faceted polygon with organic geological rock planes (2D Voronoi-like value blocks)
        min_x = max(0, int(min(p[0] for p in pts)))
        max_x = min(w - 1, int(max(p[0] for p in pts)))
        min_y = max(0, int(min(p[1] for p in pts)))
        max_y = min(h - 1, int(max(p[1] for p in pts)))
        mask = PixelCanvas(w, h)
        mask.poly(pts, (255, 255, 255, 255))
        for x in range(min_x, max_x + 1):
            top_y = -1
            for y in range(min_y, max_y + 1):
                if mask.get(x, y)[3] == 0:
                    continue
                if top_y < 0:
                    top_y = y
                d = y - top_y
                # Organic geological rock chunks (irregular widths & diagonal strata)
                nv = value_noise(x * 0.055 + y * 0.012, y * 0.045, seed)
                if d <= 1:
                    col = c_top_hi
                elif d <= 5:
                    col = c_top
                elif (lit_side == "right" and max_x - x < 18 and d < 46) or (lit_side == "left" and x - min_x < 18 and d < 46):
                    col = c_face_lit if nv > 0.32 else c_face_mid
                elif nv > 0.58:
                    col = c_face_lit
                elif nv > 0.30:
                    col = c_face_mid
                else:
                    col = c_face_shd
                c.set(x, y, col)
            if top_y >= 0 and hash2(x, seed, 909) > 0.74:
                vlen = 4 + int(hash2(x, seed, 911) * 12)
                for vy in range(top_y + 4, min(h, top_y + 4 + vlen)):
                    if mask.get(x, vy)[3] > 0:
                        c.set(x, vy, c_vine)

    # Left Canyon Terrace 1 (Upper-far plateau stepping down toward waterfall)
    draw_stepped_bluff([(96, 186), (196, 188), (226, 200), (228, 286), (96, 286)], seed=11, lit_side="right")
    # Left Canyon Terrace 2 (Lower stepped inner bluff flanking the lower lake)
    draw_stepped_bluff([(148, 210), (222, 212), (242, 224), (214, 266), (196, 286), (148, 286)], seed=19, lit_side="right")

    # Right Canyon Terrace 1 (Upper-far plateau flanking right of waterfall)
    draw_stepped_bluff([(284, 200), (314, 190), (436, 194), (436, 286), (298, 286)], seed=29, lit_side="left")
    # Right Canyon Terrace 2 (Lower stepped rock ledge facing the lake)
    draw_stepped_bluff([(268, 224), (288, 214), (366, 216), (366, 286), (306, 286), (292, 256)], seed=37, lit_side="left")

    # Small ruined HLD monolith pillars on the mid-far canyon shelves
    for px, py, pw, ph in ((174, 170, 10, 20), (190, 176, 7, 14), (316, 178, 9, 15), (332, 172, 11, 22)):
        c.rect(px, py, pw, ph, c_face_mid)
        c.rect(px, py, 2, ph, c_top_hi)
        c.rect(px, py, pw, 2, c_top_hi)
        c.rect(px + 3, py + 4, 2, 6, c_carve)

    return c


# ---------------------------------------------------------------------------
# 9. Mid-Near Stepped Gothic Cliffs & Left Ruined Viaduct (512x286)
# ---------------------------------------------------------------------------
def build_ruins_mid() -> PixelCanvas:
    w, h = 512, 286
    c = PixelCanvas(w, h)

    c_shd = hex_rgba("#1b1424")
    c_mid = hex_rgba("#2b1e34")
    c_lit = hex_rgba("#462c46")
    c_rim = hex_rgba("#a45864")
    c_carve = hex_rgba("#3b2642")

    # Left ruined gothic viaduct / arches (x = 0..186)
    arch_top = 132
    # Solid masonry entablature + arch spandrel wall FIRST so arches carve cleanly out of real stone!
    c.rect(0, arch_top, 166, 14, c_mid)
    c.rect(16, arch_top + 12, 150, 34, c_mid)
    c.rect(0, arch_top, 166, 2, c_rim)
    c.rect(0, arch_top + 11, 166, 2, c_shd)
    # Broken jagged viaduct cantilever end
    c.poly([(154, 130), (184, 138), (172, 150), (150, 148)], c_mid)
    c.line(154, 130, 184, 138, c_rim)

    # Tall carved gothic pillars extending down into the cliff
    pillar_xs = [16, 62, 108, 150]
    for px in pillar_xs:
        c.rect(px, arch_top + 12, 18, h - (arch_top + 12), c_mid)
        c.rect(px, arch_top + 14, 4, h - (arch_top + 14), c_shd)
        c.rect(px + 15, arch_top + 14, 3, h - (arch_top + 14), c_lit)
        c.line(px + 17, arch_top + 14, px + 17, h - 1, c_rim)
        if px in (108, 150):
            gy = arch_top + 46
            c.rect(px + 5, gy, 7, 1, c_carve)
            c.rect(px + 5, gy + 4, 7, 1, c_carve)
            c.rect(px + 8, gy, 1, 14, c_carve)
            c.rect(px + 5, gy + 12, 7, 1, c_carve)

    # Broken gothic tower silhouette on far left (behind banner)
    c.poly([(14, 66), (36, 52), (52, 76), (52, 134), (14, 134)], c_mid)
    c.line(36, 52, 52, 76, c_rim)

    # Carve TRUE pointed gothic arch windows cleanly through the spandrel wall & between pillars
    for ax in (48, 94, 138):
        for y in range(arch_top + 18, h):
            if y < arch_top + 42:
                dy = (arch_top + 42) - y
                span = max(0, 13 - int(math.sqrt(max(0.0, dy * 7.2))))
            else:
                span = 13
            for x in range(ax - span, ax + span + 1):
                c.set(x, y, (0, 0, 0, 0))
            if span > 0 and y < arch_top + 46:
                c.set(ax + span + 1, y, c_rim if y < arch_top + 38 else c_lit)
                c.set(ax - span - 1, y, c_shd)

    # Hanging chains & vines dangling from broken viaduct span
    for vx, vlen in ((164, 18), (172, 26), (178, 12)):
        for vy in range(arch_top + 14, arch_top + 14 + vlen):
            if (vy % 2 == 0) or vx != 172:
                c.set(vx, vy, c_shd if vy % 3 else c_lit)

    # Organic faceted mid-near left rocky cliff ledge below viaduct (stops cleanly left of lake!)
    for x in range(0, 206):
        drop = max(0.0, (x - 154.0) * 1.15)
        ry = int(206 + drop + (value_noise(x * 0.08, 3.1, 91) - 0.5) * 10.0)
        for y in range(max(0, ry), h):
            d = y - ry
            nv = value_noise(x * 0.055 + y * 0.015, y * 0.04, 123)
            if d <= 1:
                col = c_rim
            elif d <= 5:
                col = c_lit
            elif nv > 0.56:
                col = c_lit if d < 24 else c_mid
            elif nv > 0.30:
                col = c_mid
            else:
                col = c_shd
            c.set(x, y, col)

    # Organic faceted mid-near right cliff ridge behind the foreground promontory (slopes cleanly down into chasm!)
    for x in range(282, w):
        if x < 318:
            t = (x - 282) / 36.0
            ry = int(286 - t * 60.0 + (value_noise(x * 0.09, 7.2, 42) - 0.5) * 8.0)
        else:
            climb = (x - 318) * 0.09
            ry = int(226 - climb + (value_noise(x * 0.06, 7.2, 42) - 0.5) * 10.0)
        for y in range(max(0, ry), h):
            d = y - ry
            nv = value_noise(x * 0.05 - y * 0.015, y * 0.045, 227)
            if d <= 1:
                col = c_rim
            elif d <= 4:
                col = c_lit
            elif nv > 0.54:
                col = c_mid
            else:
                col = c_shd
            c.set(x, y, col)

    return c


# ---------------------------------------------------------------------------
# 10. Faceted Foreground Obsidian Cliff (512x286, hero plateau locked y=242)
# ---------------------------------------------------------------------------
def build_cliff_fg() -> PixelCanvas:
    w, h = 512, 286
    c = PixelCanvas(w, h)

    c_blk = hex_rgba("#10111a")
    c_shd = hex_rgba("#191927")
    c_mid = hex_rgba("#292336")
    c_lit = hex_rgba("#4e3346")
    c_rim = hex_rgba("#cf7b6d")
    c_warm = hex_rgba("#7a4a42")  # Subtle lantern warmth on right cliff stones

    # Right foreground obsidian cliff promontory:
    # Hero boots sit firmly on flat plateau x=342..424, y=242!
    cliff_tops = [h] * w
    for x in range(290, w):
        if x < 338:
            # Steep angular basalt cliff drop into the chasm
            t = (x - 290) / 48.0
            # Stepped rocky crag profile
            step = math.floor(t * 7.0) / 7.0
            top_y = int(285 - (t * 0.72 + step * 0.28) * 43.0 + (value_noise(x * 0.22, 1.0, 5) - 0.5) * 4.0)
        elif x <= 426:
            top_y = 242 + int((value_noise(x * 0.16, 2.0, 11) - 0.5) * 1.5)
        else:
            # Rising rocky ledge on right where foreground crystals sprout
            top_y = 242 - int((x - 426) * 0.28 + (value_noise(x * 0.18, 3.0, 17) - 0.5) * 3.0)
        cliff_tops[x] = max(0, top_y)

        # Chunky HLD vertical faceted basalt column shading
        col_id = x // 10
        col_v = hash2(col_id, 77, 13)
        for y in range(cliff_tops[x], h):
            d = y - cliff_tops[x]
            if d == 0:
                col = c_rim if x < 448 else c_warm
            elif d <= 3:
                col = c_lit if x < 442 else c_warm
            elif d <= 9:
                col = c_mid if col_v > 0.35 else c_shd
            else:
                # Faceted angular basalt blocks dropping down
                if col_v > 0.68 and d < 28:
                    col = c_mid
                elif col_v > 0.30:
                    col = c_shd
                else:
                    col = c_blk
            # Stepped diagonal fracture cracks across cliff face
            if d > 8 and ((x + d * 2) % 31 == 0) and d < 36:
                col = c_blk
            c.set(x, y, col)

    # Highlighted upper stone slab tiles under the hero's boots (subtle architectural temple floor feel)
    for sx in range(342, 424, 14):
        sy = cliff_tops[sx]
        c.line(sx, sy + 1, sx + 11, sy + 1, c_rim)
        c.line(sx + 12, sy, sx + 10, sy + 7, c_blk)

    # Hanging roots & obsidian stalactite fringes along left cliff overhang
    for rx in range(298, 344, 5):
        ry = cliff_tops[rx] + 5
        rlen = 5 + int(hash2(rx, 4, 21) * 11)
        for y in range(ry, min(h, ry + rlen)):
            c.set(rx, y, c_blk if y > ry + 3 else c_shd)

    # Far bottom-left dark crag anchoring UI bottom-left
    for x in range(0, 106):
        top_y = int(252 + (x / 106.0) * 34.0 + (value_noise(x * 0.14, 9.0, 88) - 0.5) * 7.0)
        for y in range(max(0, top_y), h):
            c.set(x, y, c_lit if y <= top_y + 1 else (c_shd if y < top_y + 7 else c_blk))

    return c


# ---------------------------------------------------------------------------
# 11. Extreme-FG Far-Right Gnarled Tree Branch Frame (512x286, 1.14x parallax)
# ---------------------------------------------------------------------------
def build_fg_branch_frame() -> PixelCanvas:
    w, h = 512, 286
    c = PixelCanvas(w, h)
    c_blk = hex_rgba("#0d0e16")
    c_shd = hex_rgba("#181624")
    c_edge = hex_rgba("#4c3344")
    c_warm = hex_rgba("#7e5146")

    # Right gnarled obsidian tree trunk framing far right edge
    c.poly([(486, 0), (512, 0), (512, 260), (484, 250), (492, 130)], c_blk)
    c.line(486, 36, 492, 130, c_edge)
    c.line(487, 36, 493, 130, c_shd)

    # Twisted overhanging branch leading to EXACT lantern hook at (446, 74)
    pts_branch = [
        (512, 14),
        (488, 30),
        (468, 54),
        (450, 72),
        (444, 74),
        (434, 71),
        (422, 77),
        (414, 74),
    ]
    for i in range(len(pts_branch) - 1):
        x0, y0 = pts_branch[i]
        x1, y1 = pts_branch[i + 1]
        thick = max(2, 11 - i)
        c.line(x0, y0, x1, y1, c_blk, thick)
        c.line(x0, y0 - thick // 2, x1, y1 - max(1, thick // 2), c_edge, 1)
        # Warm lantern under-glow reflection on branch belly near hook
        if i in (2, 3, 4):
            c.line(x0, y0 + thick // 2, x1, y1 + max(1, thick // 2), c_warm, 1)

    # Secondary upper gnarled twigs & shredded hanging pixel moss/vines
    c.line(476, 44, 444, 24, c_blk, 4)
    c.line(444, 24, 424, 18, c_blk, 2)
    c.line(462, 58, 434, 48, c_blk, 2)
    for vx, vy, vlen in ((430, 74, 14), (422, 77, 19), (464, 58, 12), (478, 44, 16)):
        for y in range(vy, vy + vlen):
            c.set(vx + (1 if (y % 5 == 0) else 0), y, c_blk if y < vy + vlen - 3 else c_shd)

    # Iron hook ring at exact (446, 74)
    c.rect(445, 72, 3, 4, hex_rgba("#8a745d"))
    return c


# ---------------------------------------------------------------------------
# 12. Ground Crystal Clusters + Thorny Roots + Radial Glow (512x286) [NEW]
# ---------------------------------------------------------------------------
def _draw_crystal_spire(
    c: PixelCanvas,
    bx: float,
    by: float,
    angle_deg: float,
    length: float,
    half_w: float,
) -> None:
    """Draw a crisp faceted HLD hexagonal crystal prism (emerald-cyan base)."""
    rad = math.radians(angle_deg)
    dx, dy = math.sin(rad), -math.cos(rad)
    px, py = math.cos(rad), math.sin(rad)

    tip = (bx + dx * length, by + dy * length)
    sh_l = (bx + dx * (length * 0.72) - px * half_w, by + dy * (length * 0.72) - py * half_w)
    sh_r = (bx + dx * (length * 0.70) + px * half_w, by + dy * (length * 0.70) + py * half_w)
    bs_l = (bx - px * (half_w * 0.88), by - py * (half_w * 0.88))
    bs_r = (bx + px * (half_w * 0.88), by + py * (half_w * 0.88))
    mid_ridge = (bx + dx * (length * 0.74) - px * (half_w * 0.14), by + dy * (length * 0.74) - py * (half_w * 0.14))
    mid_base = (bx - px * (half_w * 0.14), by - py * (half_w * 0.14))

    # Right shaded facet (deep jade -> mid emerald)
    c.poly([tip, mid_ridge, mid_base, bs_r, sh_r], C_CRYS_DEEP)
    # Center-right mid facet
    c.poly([tip, mid_ridge, mid_base, (bx + px * (half_w * 0.35), by + py * (half_w * 0.35)), (bx + dx * (length * 0.70) + px * (half_w * 0.40), by + dy * (length * 0.70) + py * (half_w * 0.40))], C_CRYS_MID)
    # Left lit facet (bright turquoise facing eclipse)
    c.poly([tip, sh_l, bs_l, mid_base, mid_ridge], C_CRYS_BRIGHT)
    # Specular razor ridge & bright crystal tip
    c.line(int(round(tip[0])), int(round(tip[1])), int(round(mid_ridge[0])), int(round(mid_ridge[1])), C_CRYS_SPEC, 1)
    c.line(int(round(mid_ridge[0])), int(round(mid_ridge[1])), int(round(mid_base[0])), int(round(mid_base[1])), C_CRYS_SPEC, 1)
    c.line(int(round(tip[0])), int(round(tip[1])), int(round(sh_l[0])), int(round(sh_l[1])), C_CRYS_SPEC, 1)
    c.set(int(round(tip[0])), int(round(tip[1])), hex_rgba("#ffffff"))


def _draw_thorny_roots(c: PixelCanvas, cx: int, cy: int, spread: int) -> None:
    """Dark gnarled thorny roots wrapping the base of a ground crystal cluster."""
    r_blk = hex_rgba("#12131c")
    r_hi = hex_rgba("#2c2a3a")
    # Tangled curved tendrils spreading across obsidian rock
    for side in (-1, 1):
        pts = [
            (cx, cy),
            (cx + side * int(spread * 0.35), cy + 3),
            (cx + side * int(spread * 0.72), cy + 1),
            (cx + side * spread, cy + 5),
        ]
        for i in range(len(pts) - 1):
            c.line(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], r_blk, 2 if i < 2 else 1)
            c.line(pts[i][0], pts[i][1] - 1, pts[i + 1][0], pts[i + 1][1] - 1, r_hi, 1)
        # Small dark thorns
        tx = cx + side * int(spread * 0.55)
        c.line(tx, cy + 1, tx + side * 3, cy - 3, r_blk, 1)
        c.line(cx + side * int(spread * 0.25), cy + 2, cx + side * int(spread * 0.32), cy - 4, r_blk, 1)


def build_ground_crystals() -> Tuple[PixelCanvas, PixelCanvas, PixelCanvas]:
    w, h = 512, 286
    front = PixelCanvas(w, h)
    back = PixelCanvas(w, h)
    glow = PixelCanvas(w, h)

    # --- PRIMARY FOREGROUND CLUSTER (Right of hero feet on rising obsidian ledge) ---
    # Reference placement: bottom-right beside Frey/Kyle/Shirou's right boot!
    fcx, fcy = 446, 240
    # Back smaller flanking shards
    _draw_crystal_spire(front, fcx - 11, fcy + 4, -36.0, 15.0, 3.0)
    _draw_crystal_spire(front, fcx + 12, fcy + 2, 34.0, 16.0, 3.2)
    _draw_crystal_spire(front, fcx - 6, fcy + 3, -18.0, 21.0, 3.8)
    _draw_crystal_spire(front, fcx + 7, fcy + 2, 17.0, 22.0, 4.0)
    # Hero centerpiece tall crystal spire
    _draw_crystal_spire(front, fcx, fcy + 3, 4.0, 30.0, 5.0)
    # Front miniature base shards
    _draw_crystal_spire(front, fcx - 3, fcy + 6, -28.0, 10.0, 2.4)
    _draw_crystal_spire(front, fcx + 4, fcy + 6, 26.0, 11.0, 2.5)
    # Gnarled thorny obsidian roots gripping crystal base
    _draw_thorny_roots(front, fcx, fcy + 4, 22)

    # Subtle smaller crystal outcrop farther right-bottom edge (476, 232)
    _draw_crystal_spire(front, 476, 232, -16.0, 12.0, 2.6)
    _draw_crystal_spire(front, 480, 233, 10.0, 16.0, 3.0)
    _draw_thorny_roots(front, 478, 233, 10)

    # --- SECONDARY MID-CLIFF CLUSTER (Behind hero's heels / left cliff drop-off) ---
    bcx, bcy = 338, 244
    _draw_crystal_spire(back, bcx - 5, bcy + 2, -26.0, 11.0, 2.4)
    _draw_crystal_spire(back, bcx + 4, bcy + 2, 20.0, 12.0, 2.5)
    _draw_crystal_spire(back, bcx, bcy + 2, -4.0, 17.0, 3.2)
    _draw_thorny_roots(back, bcx, bcy + 2, 12)

    # --- ADDITIVE RADIAL CRYSTAL GLOW (white-neutral mask, tinted by shader/modulate!) ---
    glow_pools = [
        (fcx, fcy - 8, 42.0, 28.0, 155),
        (478, 226, 22.0, 16.0, 95),
        (bcx, bcy - 4, 24.0, 16.0, 110),
    ]
    for gx, gy, rx, ry, max_a in glow_pools:
        x0 = max(0, int(gx - rx - 1))
        x1 = min(w - 1, int(gx + rx + 1))
        y0 = max(0, int(gy - ry - 1))
        y1 = min(h - 1, int(gy + ry + 1))
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                dx = (x - gx) / rx
                dy = (y - gy) / ry
                d = math.sqrt(dx * dx + dy * dy)
                if d < 1.0:
                    a = int(max_a * ((1.0 - d) ** 2.1))
                    if a > 2:
                        glow.plot(x, y, (255, 255, 255, a))

    return front, back, glow


# ---------------------------------------------------------------------------
# 13. Hanging Lantern, Lantern Glow, & Ember Particle (kept crisp)
# ---------------------------------------------------------------------------
def build_hanging_lantern() -> Tuple[PixelCanvas, PixelCanvas, PixelCanvas]:
    lan = PixelCanvas(24, 40)
    iron = hex_rgba("#24222c")
    iron_hi = hex_rgba("#7a6858")
    for y in range(2, 13):
        lan.set(12 if y % 2 == 0 else 11, y, iron_hi if y % 3 == 0 else iron)
        lan.set(12, y, iron)
    lan.poly([(12, 12), (6, 17), (18, 17)], iron)
    lan.line(12, 12, 6, 17, iron_hi)
    lan.rect(7, 17, 10, 14, hex_rgba("#381f1a"))
    lan.rect(9, 19, 6, 10, C_AMBER)
    lan.rect(10, 21, 4, 6, C_AMBER_HOT)
    lan.line(7, 17, 7, 31, iron)
    lan.line(16, 17, 16, 31, iron)
    lan.line(12, 17, 12, 31, iron)
    lan.rect(6, 31, 12, 2, iron)
    lan.rect(10, 33, 4, 3, iron)
    lan.set(11, 36, iron_hi)

    glow = PixelCanvas(64, 64)
    for y in range(64):
        for x in range(64):
            dx = (x - 32.0) / 30.0
            dy = (y - 32.0) / 30.0
            d = math.sqrt(dx * dx + dy * dy)
            if d < 1.0:
                a = int(205 * ((1.0 - d) ** 2.2))
                glow.set(x, y, (255, 196, 118, a))

    ember = PixelCanvas(4, 4)
    ember.rect(1, 1, 2, 2, (255, 255, 255, 255))
    return lan, glow, ember


def main() -> None:
    os.makedirs(ENV_DIR, exist_ok=True)

    build_sky_backdrop().save_png(os.path.join(ENV_DIR, "sky_backdrop.png"))
    build_clouds(far=True).save_png(os.path.join(ENV_DIR, "clouds_far.png"))
    build_clouds(far=False).save_png(os.path.join(ENV_DIR, "clouds_near.png"))
    build_mountains_far().save_png(os.path.join(ENV_DIR, "mountains_far.png"))

    citadel, windows, cit_crystals = build_citadel()
    citadel.save_png(os.path.join(ENV_DIR, "citadel_mid.png"))
    windows.save_png(os.path.join(ENV_DIR, "citadel_windows.png"))
    cit_crystals.save_png(os.path.join(ENV_DIR, "citadel_crystals.png"))

    for i, mono in enumerate(build_monoliths(), start=1):
        mono.save_png(os.path.join(ENV_DIR, f"monolith_{i}.png"))

    build_valley_mist().save_png(os.path.join(ENV_DIR, "valley_mist.png"))
    build_chasm_water().save_png(os.path.join(ENV_DIR, "chasm_water.png"))
    build_chasm_mid_far().save_png(os.path.join(ENV_DIR, "chasm_mid_far.png"))
    build_ruins_mid().save_png(os.path.join(ENV_DIR, "ruins_mid.png"))
    build_cliff_fg().save_png(os.path.join(ENV_DIR, "cliff_fg.png"))
    build_fg_branch_frame().save_png(os.path.join(ENV_DIR, "fg_branch_frame.png"))

    c_front, c_back, c_glow = build_ground_crystals()
    c_front.save_png(os.path.join(ENV_DIR, "ground_crystals_front.png"))
    c_back.save_png(os.path.join(ENV_DIR, "ground_crystals_back.png"))
    c_glow.save_png(os.path.join(ENV_DIR, "crystal_glow.png"))

    lan, lglow, ember = build_hanging_lantern()
    lan.save_png(os.path.join(ENV_DIR, "hanging_lantern.png"))
    lglow.save_png(os.path.join(ENV_DIR, "lantern_glow.png"))
    ember.save_png(os.path.join(ENV_DIR, "ember_px.png"))

    print(f"BUILD_DIORAMA_ENV: generated 20 crisp HLD env PNGs in {ENV_DIR}")


if __name__ == "__main__":
    main()
