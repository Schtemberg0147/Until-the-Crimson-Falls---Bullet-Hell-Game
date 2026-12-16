#!/usr/bin/env python3
"""
Canonical Hyper Light Drifter-style lineless pixel-art hero & weapon builder
matching the official character illustrations for Frey, Kyle, and Shirou.

Features true 3/4 heroic contrapposto stances (distinct camera vs castle poses),
angular lineless HLD flat-plane shading (zero bulbous circles or black outlines),
4-frame wind/breathing animation, and Kyle's amputated white-bandaged right arm
projecting 3 distinct flame-wreathed spectral Aura Arm forms.

Pure Python stdlib (no Pillow).
"""

from __future__ import annotations

import math
import os
import struct
import zlib
from typing import List, Tuple

RGBA = Tuple[int, int, int, int]

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
CHAR_DIR = os.path.join(BASE_DIR, "characters")
WEAP_DIR = os.path.join(BASE_DIR, "weapons_hld")

CW, CH = 96, 140


def hx(s: str, a: int = 255) -> RGBA:
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


def blend(dst: RGBA, src: RGBA) -> RGBA:
    sa = src[3]
    if sa == 0:
        return dst
    if sa == 255 or dst[3] == 0:
        return src
    inv = 255 - sa
    da = dst[3]
    oa = sa + (da * inv + 127) // 255
    if oa == 0:
        return (0, 0, 0, 0)
    return (
        min(255, (src[0] * sa + dst[0] * da * inv // 255) // oa),
        min(255, (src[1] * sa + dst[1] * da * inv // 255) // oa),
        min(255, (src[2] * sa + dst[2] * da * inv // 255) // oa),
        min(255, oa),
    )


class Canvas:
    def __init__(self, w: int = CW, h: int = CH) -> None:
        self.w = w
        self.h = h
        self.px: List[RGBA] = [(0, 0, 0, 0)] * (w * h)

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
            self.px[idx] = blend(self.px[idx], c)

    def rect(self, x0: int, y0: int, w: int, h: int, c: RGBA) -> None:
        for y in range(max(0, y0), min(self.h, y0 + h)):
            for x in range(max(0, x0), min(self.w, x0 + w)):
                self.plot(x, y, c)

    def ellipse(self, cx: float, cy: float, rx: float, ry: float, c: RGBA) -> None:
        for y in range(max(0, int(math.floor(cy - ry - 1))), min(self.h, int(math.ceil(cy + ry + 2)))):
            for x in range(max(0, int(math.floor(cx - rx - 1))), min(self.w, int(math.ceil(cx + rx + 2)))):
                dx = ((x + 0.5) - cx) / max(0.5, rx)
                dy = ((y + 0.5) - cy) / max(0.5, ry)
                if dx * dx + dy * dy <= 1.0:
                    self.plot(x, y, c)

    def poly(self, pts: List[Tuple[float, float]], c: RGBA) -> None:
        if len(pts) < 3:
            return
        y0 = max(0, int(math.floor(min(p[1] for p in pts))))
        y1 = min(self.h - 1, int(math.ceil(max(p[1] for p in pts))))
        n = len(pts)
        for y in range(y0, y1 + 1):
            py = y + 0.5
            xs: List[float] = []
            for i in range(n):
                x1, y_a = pts[i]
                x2, y_b = pts[(i + 1) % n]
                if (y_a <= py < y_b) or (y_b <= py < y_a):
                    xs.append(x1 + (py - y_a) / (y_b - y_a) * (x2 - x1))
            xs.sort()
            for i in range(0, len(xs) - 1, 2):
                for x in range(max(0, int(math.floor(xs[i]))), min(self.w, int(math.floor(xs[i + 1])) + 1)):
                    self.plot(x, y, c)

    def line(self, x0: float, y0: float, x1: float, y1: float, c: RGBA, thickness: float = 1.0) -> None:
        ix0, iy0 = int(round(x0)), int(round(y0))
        ix1, iy1 = int(round(x1)), int(round(y1))
        steps = max(1, int(math.hypot(ix1 - ix0, iy1 - iy0) * 2))
        r = thickness * 0.5
        for i in range(steps + 1):
            t = i / float(steps)
            px = x0 + (x1 - x0) * t
            py = y0 + (y1 - y0) * t
            if thickness <= 1.15:
                self.plot(int(round(px)), int(round(py)), c)
            else:
                self.ellipse(px, py, r, r, c)

    def quad_limb(
        self,
        p0: Tuple[float, float],
        p1: Tuple[float, float],
        r0: float,
        r1: float,
        col_lit: RGBA,
        col_mid: RGBA,
        col_shd: RGBA,
    ) -> None:
        """Crisp angular HLD flat-shaded tapered limb segment (NO bulbous round caps!)."""
        dx = p1[0] - p0[0]
        dy = p1[1] - p0[1]
        L = max(0.001, math.hypot(dx, dy))
        nx, ny = -dy / L, dx / L
        if nx < 0:
            nx, ny = -nx, -ny
        full = [
            (p0[0] - nx * r0, p0[1] - ny * r0),
            (p0[0] + nx * r0, p0[1] + ny * r0),
            (p1[0] + nx * r1, p1[1] + ny * r1),
            (p1[0] - nx * r1, p1[1] - ny * r1),
        ]
        mid = [
            (p0[0] - nx * r0, p0[1] - ny * r0),
            (p0[0] + nx * (r0 * 0.30), p0[1] + ny * (r0 * 0.30)),
            (p1[0] + nx * (r1 * 0.30), p1[1] + ny * (r1 * 0.30)),
            (p1[0] - nx * r1, p1[1] - ny * r1),
        ]
        lit = [
            (p0[0] - nx * r0, p0[1] - ny * r0),
            (p0[0] - nx * (r0 * 0.32), p0[1] - ny * (r0 * 0.32)),
            (p1[0] - nx * (r1 * 0.32), p1[1] - ny * (r1 * 0.32)),
            (p1[0] - nx * r1, p1[1] - ny * r1),
        ]
        self.poly(full, col_shd)
        self.poly(mid, col_mid)
        self.poly(lit, col_lit)

    def ribbon(
        self,
        pts: List[Tuple[float, float]],
        widths: List[float],
        col_top: RGBA,
        col_mid: RGBA,
        col_bot: RGBA,
    ) -> None:
        for i in range(len(pts) - 1):
            x0, y0 = pts[i]
            x1, y1 = pts[i + 1]
            w0, w1 = widths[i], widths[i + 1]
            self.poly([(x0, y0 - w0 * 0.5), (x1, y1 - w1 * 0.5), (x1, y1 + w1 * 0.5), (x0, y0 + w0 * 0.5)], col_bot)
            self.poly([(x0, y0 - w0 * 0.5), (x1, y1 - w1 * 0.5), (x1, y1 + w1 * 0.16), (x0, y0 + w0 * 0.16)], col_mid)
            self.poly([(x0, y0 - w0 * 0.5), (x1, y1 - w1 * 0.5), (x1, y1 - w1 * 0.14), (x0, y0 - w0 * 0.14)], col_top)

    def blit(self, other: "Canvas", dx: int, dy: int) -> None:
        for y in range(other.h):
            for x in range(other.w):
                c = other.get(x, y)
                if c[3] > 0:
                    self.plot(dx + x, dy + y, c)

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
        with open(path, "wb") as f:
            f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b""))


def save_sheet(name: str, frames: List[Canvas], glows: List[Canvas]) -> None:
    sheet = Canvas(CW * 4, CH)
    gsheet = Canvas(CW * 4, CH)
    for i in range(4):
        sheet.blit(frames[i], i * CW, 0)
        gsheet.blit(glows[i], i * CW, 0)
    sheet.save_png(os.path.join(CHAR_DIR, f"{name}_sheet.png"))
    gsheet.save_png(os.path.join(CHAR_DIR, f"{name}_glow_sheet.png"))


# =============================================================================
# 1. FREY — Lush Cascading High Silver Ponytail, Violet Eyes, Double-Breasted
#           Slate-Navy Coat with Crisp Silver Trim, Single Silver Right Pauldron,
#           Crossed Leather Chest Strap & Double Belts, Dynamic 3/4 Stance!
# =============================================================================
def draw_frey_frame(pose: str, f: int) -> Tuple[Canvas, Canvas]:
    c = Canvas()
    g = Canvas()
    b = 1 if f in (1, 2) else 0
    w1 = [0.0, 2.0, 3.4, 1.2][f]
    w2 = [0.0, -1.6, 1.4, 2.2][f]

    HAIR_HI, HAIR_MID, HAIR_SHD = hx("#f4f7ff"), hx("#cbd5ea"), hx("#8e99b5")
    SKIN_HI, SKIN_MID, SKIN_SHD = hx("#fce8de"), hx("#eac6ba"), hx("#c49a92")
    EYE_VIOLET, EYE_GLOW = hx("#8352ff"), hx("#d4b8ff")
    SCARF_HI, SCARF_MID, SCARF_SHD = hx("#545e70"), hx("#383f4e"), hx("#242834")
    COAT_HI, COAT_MID, COAT_SHD = hx("#526884"), hx("#364860"), hx("#202b3c")
    TRIM_HI, TRIM_SHD = hx("#e2e8f4"), hx("#9ea9bc")
    PLATE_HI, PLATE_MID, PLATE_SHD = hx("#e4eaf5"), hx("#adb6c7"), hx("#70798c")
    LEATH_HI, LEATH_MID, LEATH_SHD = hx("#94644b"), hx("#6b4534"), hx("#432a20")
    GLOVE_HI, GLOVE_SHD = hx("#4e3932"), hx("#2c1f1c")
    PANTS_HI, PANTS_MID, PANTS_SHD = hx("#423f50"), hx("#2c2a38"), hx("#1b1925")
    BOOT_HI, BOOT_MID, BOOT_SHD = hx("#443f4e"), hx("#2c2936"), hx("#181620")

    is_cam = (pose == "camera")

    # --- 1. SLEEK, FLOWING HIGH SILVER PONYTAIL (graceful tapered S-curve matching illustration!) ---
    tx = 48 if is_cam else 46
    ty = 23 + b
    # Graceful tapered cascading wave (sleek, feminine flow rather than a wide jagged fan)
    c.poly([
        (tx, ty - 2), (tx + 10, ty + 1 + w2 * 0.25), (tx + 20 + w1 * 0.4, ty + 12 + w2 * 0.5),
        (tx + 28 + w1 * 0.8, ty + 28 - w2 * 0.4), (tx + 34 + w1, ty + 42 + w2 * 0.5),
        (tx + 27 + w1 * 0.7, ty + 44 + w2 * 0.3), (tx + 28 + w1 * 0.8, ty + 56 - w2 * 0.3),
        (tx + 20 + w1 * 0.5, ty + 52), (tx + 18 + w1 * 0.4, ty + 62 + w2 * 0.4),
        (tx + 12 + w1 * 0.2, ty + 50), (tx + 7, ty + 32), (tx - 1, ty + 10),
    ], HAIR_SHD)
    c.poly([
        (tx, ty - 2), (tx + 10, ty + 1 + w2 * 0.25), (tx + 20 + w1 * 0.4, ty + 12 + w2 * 0.5),
        (tx + 27 + w1 * 0.8, ty + 28 - w2 * 0.4), (tx + 32 + w1 * 0.9, ty + 40 + w2 * 0.4),
        (tx + 23 + w1 * 0.6, ty + 39), (tx + 23 + w1 * 0.6, ty + 52 - w2 * 0.2),
        (tx + 15 + w1 * 0.3, ty + 44), (tx + 8, ty + 24), (tx, ty + 8),
    ], HAIR_MID)
    c.ribbon(
        [(tx, ty), (tx + 11, ty + 4 + w2 * 0.25), (tx + 21 + w1 * 0.5, ty + 16 + w2 * 0.4), (tx + 31 + w1 * 0.9, ty + 34 - w2 * 0.3)],
        [5.5, 6.0, 4.5, 1.5], HAIR_HI, HAIR_HI, HAIR_MID,
    )
    c.ribbon(
        [(tx + 7, ty + 12), (tx + 15 + w1 * 0.35, ty + 28 + w2 * 0.3), (tx + 22 + w1 * 0.65, ty + 46 + w2 * 0.3)],
        [4.0, 3.6, 1.4], HAIR_HI, HAIR_MID, HAIR_SHD,
    )

    # --- 2. DYNAMIC 3/4 CONTRAPPOSTO LEGS & ANGULAR CUFFED BOOTS (y=134 locked!) ---
    if is_cam:
        # Front 3/4: viewer-left leg steps confidently forward-left; viewer-right leg anchored back
        c.quad_limb((39, 84), (35, 108), 5.0, 4.0, PANTS_HI, PANTS_MID, PANTS_SHD)
        c.quad_limb((35, 108), (33, 129), 3.9, 3.1, BOOT_HI, BOOT_MID, BOOT_SHD)
        c.poly([(30, 107), (40, 108), (39, 111), (31, 110)], BOOT_HI)  # Crisp angled boot cuff
        c.poly([(29, 128), (37, 128), (37, 134), (26, 134), (26, 131)], BOOT_SHD)
        c.poly([(29, 128), (34, 128), (33, 133), (26, 133), (26, 131)], BOOT_HI)

        c.quad_limb((51, 84), (54, 108), 4.9, 3.8, PANTS_MID, PANTS_SHD, PANTS_SHD)
        c.quad_limb((54, 108), (57, 129), 3.7, 3.0, BOOT_MID, BOOT_SHD, BOOT_SHD)
        c.poly([(50, 108), (58, 107), (58, 110), (50, 111)], BOOT_MID)
        c.poly([(53, 128), (61, 128), (64, 134), (53, 134)], BOOT_SHD)
        c.poly([(53, 128), (57, 128), (59, 133), (53, 133)], BOOT_MID)
    else:
        # Rear 3/4 facing left toward citadel: front foot left (34), back foot trailing right (55)
        c.quad_limb((40, 84), (36, 108), 4.9, 3.9, PANTS_HI, PANTS_MID, PANTS_SHD)
        c.quad_limb((36, 108), (35, 129), 3.8, 3.0, BOOT_HI, BOOT_MID, BOOT_SHD)
        c.poly([(30, 128), (39, 128), (39, 134), (27, 134), (27, 131)], BOOT_SHD)
        c.poly([(30, 128), (35, 128), (34, 133), (27, 133), (27, 131)], BOOT_HI)

        c.quad_limb((50, 84), (53, 108), 4.8, 3.7, PANTS_MID, PANTS_SHD, PANTS_SHD)
        c.quad_limb((53, 108), (57, 129), 3.6, 2.9, BOOT_MID, BOOT_SHD, BOOT_SHD)
        c.poly([(53, 128), (61, 128), (62, 134), (51, 134), (51, 131)], BOOT_SHD)
        c.poly([(53, 128), (56, 128), (56, 133), (51, 133), (51, 131)], BOOT_MID)

    # --- 3. WIND-SWEPT SPLIT MILITARY COAT TAILS WITH SILVER TRIM ---
    if is_cam:
        # Back inner coat flare blowing right behind legs
        c.poly([(36, 78 + b), (55, 78 + b), (70 + w1, 115 + w2 * 0.5), (56 + w1 * 0.6, 118), (44, 102)], COAT_SHD)
        # Left coat skirt panel
        c.poly([(35, 78 + b), (43, 78 + b), (39, 114), (26 + w1 * 0.25, 116)], COAT_MID)
        c.poly([(35, 78 + b), (39, 78 + b), (32 + w1 * 0.2, 115), (26 + w1 * 0.25, 116)], COAT_HI)
        c.line(43, 78 + b, 39, 114, TRIM_HI, 1.1)
        c.line(39, 114, 26 + w1 * 0.25, 116, TRIM_HI, 1.1)
        # Right coat skirt panel whipping dynamically right!
        c.poly([(47, 78 + b), (55, 78 + b), (69 + w1, 114 + w2 * 0.5), (55 + w1 * 0.5, 116)], COAT_MID)
        c.line(47, 78 + b, 55 + w1 * 0.5, 116, TRIM_HI, 1.1)
        c.line(55 + w1 * 0.5, 116, 69 + w1, 114 + w2 * 0.5, TRIM_SHD, 1.1)
        # Center double-breasted tabard flap
        c.poly([(40, 78 + b), (50, 78 + b), (51, 95 + b), (40, 95 + b)], COAT_SHD)
        c.line(40, 95 + b, 51, 95 + b, TRIM_HI, 1.0)
    else:
        # Rear 3/4: full sculpted back coat tail sweeping heroically to the right!
        c.poly([
            (35, 76 + b), (55, 76 + b),
            (74 + w1, 115 + w2 * 0.7), (58 + w1 * 0.7, 118), (37, 114),
        ], COAT_MID)
        c.poly([(35, 76 + b), (45, 76 + b), (44, 115), (37, 114)], COAT_HI)
        c.poly([(51, 76 + b), (55, 76 + b), (74 + w1, 115 + w2 * 0.7), (64 + w1 * 0.7, 117)], COAT_SHD)
        c.line(37, 114, 58 + w1 * 0.7, 118, TRIM_HI, 1.2)
        c.line(58 + w1 * 0.7, 118, 74 + w1, 115 + w2 * 0.7, TRIM_SHD, 1.2)
        c.line(46, 78 + b, 54 + w1 * 0.4, 116, COAT_SHD, 1.1)  # Back tailored seam

    # --- 4. 3/4 TORSO: FITTED DOUBLE-BREASTED SLATE COAT + DARK NECK SCARF ---
    if is_cam:
        # Turned ~25° left: viewer-left side broader, viewer-right tucked
        c.poly([(33, 47 + b), (55, 48 + b), (53, 79 + b), (36, 79 + b)], COAT_SHD)
        c.poly([(33, 47 + b), (48, 48 + b), (46, 79 + b), (36, 79 + b)], COAT_MID)
        c.poly([(33, 47 + b), (41, 47 + b), (40, 79 + b), (36, 79 + b)], COAT_HI)
        # Double-breasted lapels & crisp silver buttons
        c.line(37, 48 + b, 43, 59 + b, TRIM_HI, 1.1)
        c.line(51, 49 + b, 43, 59 + b, TRIM_HI, 1.1)
        c.line(43, 59 + b, 43, 79 + b, TRIM_SHD, 1.0)
        for by in (60, 66, 72):
            c.set(40, by + b, TRIM_HI)
            c.set(47, by + b, TRIM_SHD)
    else:
        # Rear 3/4 facing left: back turned so viewer-right shoulder is broader/closer
        c.poly([(35, 48 + b), (57, 47 + b), (54, 79 + b), (37, 79 + b)], COAT_SHD)
        c.poly([(35, 48 + b), (50, 47 + b), (48, 79 + b), (37, 79 + b)], COAT_MID)
        c.poly([(35, 48 + b), (42, 48 + b), (42, 79 + b), (37, 79 + b)], COAT_HI)
        c.line(46, 48 + b, 46, 79 + b, COAT_SHD, 1.1)

    # High-neck dark charcoal scarf / cowl (tucked cleanly under chin!)
    c.poly([(38, 39 + b), (51, 39 + b), (53, 49 + b), (36, 49 + b)], SCARF_MID)
    c.poly([(38, 39 + b), (44, 39 + b), (43, 49 + b), (36, 49 + b)], SCARF_HI)
    c.line(38, 44 + b, 51, 43 + b, SCARF_SHD, 1.0)

    # Crossed brown leather chest strap + double brown waist belts
    c.line(52, 48 + b, 37, 74 + b, LEATH_MID, 2.5)
    c.line(52, 48 + b, 37, 74 + b, LEATH_HI, 1.0)
    c.rect(35, 73 + b, 19, 3, LEATH_MID)
    c.rect(35, 73 + b, 19, 1, LEATH_HI)
    c.line(35, 78 + b, 54, 81 + b, LEATH_SHD, 2.5)
    c.line(35, 78 + b, 54, 80 + b, LEATH_MID, 1.1)
    if is_cam:
        c.rect(43, 73 + b, 3, 3, PLATE_HI)
        c.rect(47, 79 + b, 3, 3, PLATE_MID)

    # --- 5. ARMS: RIGHT ARM HOLDING SWORD (27, 86), SINGLE SILVER RIGHT PAULDRON ---
    r_sh = (34, 51 + b) if is_cam else (36, 51 + b)
    r_el = (30, 68 + b) if is_cam else (32, 68 + b)
    r_ha = (27, 86 + b) if is_cam else (29, 86 + b)
    c.quad_limb(r_sh, r_el, 4.0, 3.4, COAT_HI, COAT_MID, COAT_SHD)
    c.quad_limb(r_el, (r_ha[0] + 1, r_ha[1] - 3), 3.4, 2.9, LEATH_HI, LEATH_MID, LEATH_SHD)
    c.quad_limb((r_el[0] - 1, r_el[1] + 2), (r_ha[0] - 1, r_ha[1] - 4), 1.9, 1.6, PLATE_HI, PLATE_MID, PLATE_SHD)
    c.poly([(r_ha[0] - 3, r_ha[1] - 3), (r_ha[0] + 3, r_ha[1] - 3), (r_ha[0] + 2, r_ha[1] + 4), (r_ha[0] - 3, r_ha[1] + 3)], GLOVE_HI)
    c.poly([(r_ha[0], r_ha[1] - 3), (r_ha[0] + 3, r_ha[1] - 3), (r_ha[0] + 2, r_ha[1] + 4), (r_ha[0], r_ha[1] + 3)], GLOVE_SHD)

    # Left arm (viewer-right, relaxed poised stance)
    l_sh = (54, 51 + b) if is_cam else (55, 51 + b)
    l_el = (58, 68 + b) if is_cam else (58, 68 + b)
    l_ha = (60, 85 + b) if is_cam else (56, 84 + b)
    c.quad_limb(l_sh, l_el, 3.8, 3.2, COAT_MID, COAT_SHD, COAT_SHD)
    c.quad_limb(l_el, (l_ha[0] - 1, l_ha[1] - 3), 3.2, 2.8, LEATH_MID, LEATH_SHD, LEATH_SHD)
    c.quad_limb((l_el[0] + 1, l_el[1] + 2), (l_ha[0] + 1, l_ha[1] - 4), 1.6, 1.4, PLATE_MID, PLATE_SHD, PLATE_SHD)
    c.poly([(l_ha[0] - 2, l_ha[1] - 3), (l_ha[0] + 3, l_ha[1] - 3), (l_ha[0] + 2, l_ha[1] + 3), (l_ha[0] - 2, l_ha[1] + 3)], GLOVE_SHD)

    # SIGNATURE SINGLE LAYERED SILVER PAULDRON ON RIGHT SHOULDER (viewer-left!)
    px = 33 if is_cam else 35
    c.poly([(px - 6, 48 + b), (px + 2, 45 + b), (px + 7, 48 + b), (px + 5, 56 + b), (px - 6, 54 + b)], PLATE_SHD)
    c.poly([(px - 6, 48 + b), (px + 2, 45 + b), (px + 5, 48 + b), (px + 2, 54 + b), (px - 6, 53 + b)], PLATE_MID)
    c.poly([(px - 5, 48 + b), (px + 1, 45 + b), (px + 3, 48 + b), (px - 3, 50 + b)], PLATE_HI)
    c.line(px - 6, 52 + b, px + 5, 53 + b, PLATE_SHD, 1.0)
    c.line(px - 5, 54 + b, px + 4, 55 + b, PLATE_HI, 1.0)

    # --- 6. HEAD: FULL PROPORTIONED 3/4 HEAD, PORCELAIN SKIN, VIOLET EYES, SILVER BANGS ---
    hx0, hy0 = (44, 33 + b) if is_cam else (44, 33 + b)
    c.rect(42, 38 + b, 5, 3, SKIN_SHD)
    if is_cam:
        # Clean 3/4 face oval (slightly turned left)
        c.poly([(hx0 - 6, hy0 - 3), (hx0 + 6, hy0 - 3), (hx0 + 5, hy0 + 4), (hx0 - 1, hy0 + 8), (hx0 - 5, hy0 + 4)], SKIN_MID)
        c.poly([(hx0 - 6, hy0 - 3), (hx0 + 2, hy0 - 3), (hx0 + 1, hy0 + 5), (hx0 - 1, hy0 + 8), (hx0 - 5, hy0 + 4)], SKIN_HI)
        # Sharp cool violet eyes with crisp dark lashes
        c.rect(hx0 - 5, hy0 - 1, 3, 1, hx("#282038"))
        c.rect(hx0 + 0, hy0 - 1, 3, 1, hx("#282038"))
        c.rect(hx0 - 5, hy0, 2, 2, EYE_VIOLET)
        c.set(hx0 - 5, hy0, EYE_GLOW)
        c.rect(hx0 + 0, hy0, 2, 2, EYE_VIOLET)
        c.set(hx0 + 0, hy0, EYE_GLOW)
        g.set(hx0 - 5, hy0, EYE_GLOW)
        g.set(hx0 + 0, hy0, EYE_GLOW)
        # Full silver hair crown + soft curved anime bangs framing violet eyes!
        c.poly([(hx0 - 8, hy0 - 3), (hx0 - 6, hy0 - 9), (hx0 - 1, hy0 - 11), (hx0 + 4, hy0 - 10), (hx0 + 7, hy0 - 4), (hx0 + 6, hy0 - 1), (hx0 - 6, hy0 - 1)], HAIR_MID)
        c.poly([(hx0 - 7, hy0 - 5), (hx0 - 5, hy0 - 9), (hx0 - 1, hy0 - 11), (hx0 + 3, hy0 - 9), (hx0 + 2, hy0 - 4)], HAIR_HI)
        # Tapered curved forehead bangs framing brow cleanly
        c.poly([(hx0 - 6, hy0 - 5), (hx0 + 5, hy0 - 5), (hx0 + 3, hy0 - 2), (hx0, hy0 - 1), (hx0 - 3, hy0 - 2)], HAIR_HI)
        c.line(hx0 - 7, hy0 - 6, hx0 - 4, hy0 - 2, TRIM_HI, 1.2)
        c.rect(tx - 2, ty - 2, 5, 3, hx("#232735"))
        # Graceful long face-framing front locks down shoulders
        c.ribbon([(hx0 - 7, hy0 - 3), (hx0 - 8, hy0 + 9), (hx0 - 6, hy0 + 20)], [3.0, 2.5, 1.3], HAIR_HI, HAIR_MID, HAIR_SHD)
        c.ribbon([(hx0 + 5, hy0 - 2), (hx0 + 7, hy0 + 10), (hx0 + 8 + w1 * 0.2, hy0 + 21)], [2.8, 2.4, 1.2], HAIR_HI, HAIR_MID, HAIR_SHD)
    else:
        # Rear 3/4 view facing citadel on the left: crisp cheek profile + lush silver back hair!
        c.poly([(hx0 - 7, hy0 - 2), (hx0 - 2, hy0 - 2), (hx0 - 2, hy0 + 6), (hx0 - 5, hy0 + 7), (hx0 - 7, hy0 + 3)], SKIN_HI)
        c.poly([(hx0 - 4, hy0 - 2), (hx0 - 1, hy0 - 2), (hx0 - 1, hy0 + 6), (hx0 - 4, hy0 + 6)], SKIN_MID)
        # Full sculpted silver back-of-head hair
        c.poly([(hx0 - 5, hy0 - 7), (hx0 + 3, hy0 - 10), (hx0 + 8, hy0 - 4), (hx0 + 7, hy0 + 5), (hx0 - 1, hy0 + 7), (hx0 - 5, hy0 + 1)], HAIR_MID)
        c.poly([(hx0 - 5, hy0 - 7), (hx0 + 2, hy0 - 10), (hx0 + 6, hy0 - 5), (hx0 - 1, hy0 - 1)], HAIR_HI)
        c.poly([(hx0 + 2, hy0 - 1), (hx0 + 8, hy0 - 3), (hx0 + 7, hy0 + 5), (hx0, hy0 + 7)], HAIR_SHD)
        c.rect(tx - 2, ty - 2, 5, 3, hx("#232735"))
        c.ribbon([(hx0 - 5, hy0 - 3), (hx0 - 4, hy0 + 9), (hx0 - 1 + w1 * 0.25, hy0 + 18)], [2.6, 2.2, 1.2], HAIR_HI, HAIR_MID, HAIR_SHD)

    # Subtle silver-violet wind motes
    mx = [69, 73, 76, 71][f]
    g.set(mx, 54 + b, hx("#dde8ff", 210))
    g.set(mx + 6, 86 - f, hx("#b88cff", 200))
    return c, g


# =============================================================================
# 2. KYLE — Broad Muscular Veteran, Spiky Ash-Grey Hair, Scarred Closed Left Eye,
#           Sleeveless Battered Steel Breastplate + Layered Pauldrons, Bare
#           Muscular Arms, MISSING RIGHT ARM Wrapped in Whipping White Bandages!
# =============================================================================
def draw_kyle_frame(pose: str, f: int) -> Tuple[Canvas, Canvas]:
    c = Canvas()
    g = Canvas()
    b = 1 if f in (1, 2) else 0
    w1 = [0.0, 2.2, 3.8, 1.4][f]
    w2 = [0.0, -1.8, 1.5, 2.4][f]

    HAIR_HI, HAIR_MID, HAIR_SHD = hx("#b4b8c2"), hx("#828690"), hx("#4f525c")
    SKIN_HI, SKIN_MID, SKIN_SHD = hx("#dda177"), hx("#bd8058"), hx("#8a583b")
    STEEL_HI, STEEL_MID, STEEL_SHD = hx("#bcc2cf"), hx("#767b88"), hx("#414550")
    LEATH_HI, LEATH_MID, LEATH_SHD = hx("#926646"), hx("#66442f"), hx("#3d271b")
    BAND_HI, BAND_MID, BAND_SHD = hx("#f4efe6"), hx("#cfc7b9"), hx("#968e82")
    PANTS_HI, PANTS_MID, PANTS_SHD = hx("#454854"), hx("#2d303a"), hx("#1b1c24")
    BOOT_HI, BOOT_MID, BOOT_SHD = hx("#4a3d34"), hx("#302722"), hx("#1a1513")
    AURA_BRIGHT, AURA_CORE = hx("#5ce8ff"), hx("#ebfcff")

    is_cam = (pose == "camera")

    # --- 1. POWERFUL 3/4 CONTRAPPOSTO LEGS & ANGULAR LEATHER BOOTS (y=134 locked!) ---
    c.quad_limb((37, 84), (32, 108), 6.4, 5.0, PANTS_HI, PANTS_MID, PANTS_SHD)
    c.quad_limb((32, 108), (30, 129), 4.9, 3.9, BOOT_HI, BOOT_MID, BOOT_SHD)
    c.poly([(26, 107), (38, 108), (37, 111), (27, 110)], BOOT_HI)  # Sharp boot cuff
    c.poly([(25, 127), (35, 127), (36, 134), (22, 134), (22, 130)], BOOT_SHD)
    c.poly([(25, 127), (31, 127), (30, 133), (22, 133), (22, 130)], BOOT_HI)

    c.quad_limb((54, 84), (58, 108), 6.2, 4.9, PANTS_MID, PANTS_SHD, PANTS_SHD)
    c.quad_limb((58, 108), (61, 129), 4.7, 3.8, BOOT_MID, BOOT_SHD, BOOT_SHD)
    c.poly([(53, 108), (63, 107), (63, 110), (53, 111)], BOOT_MID)
    c.poly([(56, 127), (66, 127), (69, 134), (56, 134)], BOOT_SHD)
    c.poly([(56, 127), (61, 127), (63, 133), (56, 133)], BOOT_MID)

    # --- 2. BROAD SLEEVELESS BATTERED STEEL BREASTPLATE + CROSSED LEATHER HARNESS ---
    if is_cam:
        c.poly([(29, 44 + b), (61, 45 + b), (57, 82 + b), (34, 82 + b)], STEEL_SHD)
        c.poly([(29, 44 + b), (52, 45 + b), (49, 82 + b), (34, 82 + b)], STEEL_MID)
        c.poly([(29, 44 + b), (43, 44 + b), (41, 82 + b), (34, 82 + b)], STEEL_HI)
    else:
        # Rear 3/4 armored backplate
        c.poly([(31, 45 + b), (62, 44 + b), (58, 82 + b), (35, 82 + b)], STEEL_SHD)
        c.poly([(31, 45 + b), (54, 44 + b), (51, 82 + b), (35, 82 + b)], STEEL_MID)
        c.poly([(31, 45 + b), (42, 45 + b), (41, 82 + b), (35, 82 + b)], STEEL_HI)
        # Back spine plate ridge
        c.line(47, 46 + b, 47, 81 + b, STEEL_SHD, 1.8)

    # Gorget steel neck collar
    c.poly([(37, 41 + b), (54, 41 + b), (56, 47 + b), (35, 47 + b)], STEEL_MID)
    c.line(37, 42 + b, 53, 42 + b, STEEL_HI, 1.4)
    # Battle nicks & diagonal crossed brown leather straps!
    c.line(37, 61 + b, 42, 65 + b, STEEL_SHD, 1.0)
    c.line(35, 46 + b, 56, 75 + b, LEATH_MID, 3.0)
    c.line(35, 46 + b, 56, 75 + b, LEATH_HI, 1.0)
    c.line(56, 46 + b, 35, 75 + b, LEATH_SHD, 3.0)
    c.line(56, 46 + b, 35, 75 + b, LEATH_MID, 1.2)
    if is_cam:
        c.rect(44, 58 + b, 4, 4, STEEL_HI)
        c.rect(45, 59 + b, 2, 2, LEATH_SHD)

    # Heavy brown leather utility pouch belt (exact double-buckle + hip pouches, NO red sash!)
    c.rect(33, 79 + b, 26, 6, LEATH_MID)
    c.rect(33, 79 + b, 26, 1, LEATH_HI)
    c.rect(33, 84 + b, 26, 1, LEATH_SHD)
    # Hip leather pouches
    c.rect(29, 79 + b, 9, 9, LEATH_MID)
    c.rect(29, 79 + b, 9, 2, LEATH_HI)
    c.rect(33, 82 + b, 2, 4, LEATH_SHD)
    c.rect(54, 79 + b, 8, 9, LEATH_SHD)
    c.rect(54, 79 + b, 8, 2, LEATH_MID)
    if is_cam:
        c.rect(44, 80 + b, 4, 4, STEEL_HI)

    # --- 3. BARE MUSCULAR LEFT ARM (viewer-right, intact, brown leather bracer + fingerless glove) ---
    l_sh = (60, 51 + b)
    l_el = (65, 69 + b)
    l_ha = (66, 89 + b) if is_cam else (62, 87 + b)
    c.quad_limb(l_sh, l_el, 5.4, 4.7, SKIN_HI, SKIN_MID, SKIN_SHD)
    # Muscular bicep highlight & elbow crease
    c.line(l_el[0] - 4, l_el[1] - 1, l_el[0] + 3, l_el[1], SKIN_SHD, 1.0)
    # Brown strapped leather bracer (angular!)
    c.quad_limb(l_el, (l_ha[0], l_ha[1] - 4), 4.6, 3.6, LEATH_HI, LEATH_MID, LEATH_SHD)
    c.line(l_el[0] - 4, l_el[1] + 5, l_el[0] + 4, l_el[1] + 5, LEATH_SHD, 1.1)
    c.line(l_el[0] - 4, l_el[1] + 10, l_el[0] + 4, l_el[1] + 10, LEATH_SHD, 1.1)
    # Fingerless dark glove + tanned hand
    c.poly([(l_ha[0] - 3, l_ha[1] - 4), (l_ha[0] + 4, l_ha[1] - 4), (l_ha[0] + 3, l_ha[1] + 1), (l_ha[0] - 3, l_ha[1] + 1)], hx("#342a25"))
    c.poly([(l_ha[0] - 3, l_ha[1] + 1), (l_ha[0] + 3, l_ha[1] + 1), (l_ha[0] + 2, l_ha[1] + 5), (l_ha[0] - 2, l_ha[1] + 5)], SKIN_MID)

    # --- 4. MISSING RIGHT ARM (viewer-left): BARE BICEP -> CLEAN AMPUTATED WHITE-BANDAGED STUMP! ---
    # Ends cleanly at (25, 69 + b) — ZERO lower arm on body sprite!
    # Kyle's Aura Mastery Primary Weapon projects directly out of (25, 68 + b)!
    r_sh = (30, 51 + b)
    r_stump = (25, 69 + b)
    c.quad_limb(r_sh, (27, 60 + b), 5.6, 5.2, SKIN_HI, SKIN_MID, SKIN_SHD)
    # Tightly wrapped white cloth bandages around amputated stump (y = 59..70)
    c.quad_limb((27, 59 + b), r_stump, 5.3, 4.9, BAND_HI, BAND_MID, BAND_SHD)
    c.poly([(20, 69 + b), (30, 69 + b), (29, 71 + b), (21, 71 + b)], BAND_SHD)
    for wy in (61, 64, 67):
        c.line(21, wy + b, 30, wy + 1 + b, BAND_SHD, 1.0)
    # Two dramatic tattered white bandage tails whipping fiercely right in the storm wind!
    c.ribbon(
        [(28, 67 + b), (37 + w1 * 0.4, 70 + b + w2 * 0.5), (47 + w1 * 0.9, 68 + b - w2 * 0.5), (56 + w1 * 1.1, 72 + b + w2 * 0.6)],
        [3.2, 2.6, 2.0, 1.0], BAND_HI, BAND_MID, BAND_SHD,
    )
    c.ribbon(
        [(23, 69 + b), (20 - w1 * 0.2, 76 + b), (26 + w1 * 0.6, 82 + b + w2 * 0.5)],
        [2.6, 2.2, 1.1], BAND_HI, BAND_MID, BAND_SHD,
    )
    # Glowing blue aura sparks surging out of the bandaged stump seam
    for dx, dy in ((-4, 1), (-1, 2), (2, 2), (4, 1)):
        g.set(int(r_stump[0] + dx), int(r_stump[1] + dy + (f % 2)), AURA_BRIGHT)
    g.rect(int(r_stump[0] - 2), int(r_stump[1] + 1), 4, 2, AURA_CORE)

    # --- 5. MASSIVE LAYERED ANGULAR STEEL SHOULDER PAULDRONS ---
    for sx, side in ((29, -1), (62, 1)):
        c.poly([(sx - 8, 48 + b), (sx - 3, 43 + b), (sx + 6, 44 + b), (sx + 8, 50 + b), (sx + 6, 55 + b), (sx - 8, 54 + b)], STEEL_SHD)
        c.poly([(sx - 8, 48 + b), (sx - 3, 43 + b), (sx + 4, 44 + b), (sx + 6, 49 + b), (sx + 2, 53 + b), (sx - 8, 52 + b)], STEEL_MID)
        c.poly([(sx - 7, 47 + b), (sx - 2, 43 + b), (sx + 3, 44 + b), (sx + 1, 48 + b), (sx - 6, 49 + b)], STEEL_HI)
        c.line(sx - 8, 50 + b, sx + 7, 51 + b, STEEL_SHD, 1.2)
        c.line(sx - 7, 53 + b, sx + 6, 53 + b, STEEL_HI if side < 0 else STEEL_MID, 1.0)

    # --- 6. HEAD: BROAD SQUARE VETERAN JAW, SCARRED CLOSED LEFT EYE, SPIKY ASH-GREY CROP ---
    hx0, hy0 = (45, 34 + b)
    c.rect(40, 38 + b, 11, 5, SKIN_MID)
    c.rect(40, 38 + b, 5, 5, SKIN_HI)
    if is_cam:
        c.poly([(hx0 - 7, hy0 - 5), (hx0 + 7, hy0 - 5), (hx0 + 6, hy0 + 5), (hx0, hy0 + 8), (hx0 - 6, hy0 + 5)], SKIN_MID)
        c.poly([(hx0 - 7, hy0 - 5), (hx0 + 3, hy0 - 5), (hx0 + 2, hy0 + 6), (hx0 - 1, hy0 + 8), (hx0 - 6, hy0 + 5)], SKIN_HI)
        c.poly([(hx0 + 4, hy0 - 5), (hx0 + 7, hy0 - 5), (hx0 + 6, hy0 + 5), (hx0 + 3, hy0 + 7)], SKIN_SHD)
        # Fierce dark brows
        c.rect(hx0 - 6, hy0 - 2, 4, 1, hx("#211a17"))
        c.rect(hx0 + 1, hy0 - 2, 4, 1, hx("#211a17"))
        # Right eye OPEN (fierce white/silver iris glint); Left eye CLOSED WITH VERTICAL SCAR!
        c.rect(hx0 - 5, hy0 - 1, 3, 2, hx("#1e1816"))
        c.set(hx0 - 4, hy0 - 1, hx("#f7f4ec"))
        c.line(hx0 + 3, hy0 - 5, hx0 + 2, hy0 + 3, hx("#7c4834"), 1.0)
        c.rect(hx0 + 1, hy0, 4, 1, hx("#382018"))
        # Natural tapered spiky ash-grey crop hair!
        c.poly([(hx0 - 7, hy0 - 3), (hx0 - 6, hy0 - 9), (hx0 - 2, hy0 - 11), (hx0 + 3, hy0 - 11), (hx0 + 7, hy0 - 8), (hx0 + 7, hy0 - 3), (hx0 + 5, hy0 - 5), (hx0 - 5, hy0 - 5)], HAIR_MID)
        c.poly([(hx0 - 6, hy0 - 5), (hx0 - 5, hy0 - 9), (hx0 - 1, hy0 - 11), (hx0 + 2, hy0 - 10), (hx0 + 1, hy0 - 5)], HAIR_HI)
        for sx, sy in ((-5, -11), (-2, -13), (1, -13), (4, -12), (6, -10)):
            c.poly([(hx0 + sx - 1, hy0 - 9), (hx0 + sx, hy0 + sy), (hx0 + sx + 2, hy0 - 9)], HAIR_HI if sx <= 0 else HAIR_MID)
    else:
        # Rear 3/4 facing citadel on the left: tanned left jaw/ear + dense spiky ash-grey back hair
        c.poly([(hx0 - 7, hy0 - 3), (hx0 - 2, hy0 - 3), (hx0 - 2, hy0 + 6), (hx0 - 6, hy0 + 6)], SKIN_HI)
        c.poly([(hx0 - 5, hy0 - 8), (hx0 + 4, hy0 - 9), (hx0 + 8, hy0 - 3), (hx0 + 7, hy0 + 5), (hx0 - 2, hy0 + 6), (hx0 - 5, hy0 + 1)], HAIR_MID)
        c.poly([(hx0 - 5, hy0 - 8), (hx0 + 2, hy0 - 9), (hx0 + 4, hy0 - 4), (hx0 - 3, hy0 - 2)], HAIR_HI)
        c.poly([(hx0 + 2, hy0 - 2), (hx0 + 8, hy0 - 3), (hx0 + 7, hy0 + 5), (hx0, hy0 + 6)], HAIR_SHD)
        for sx, sy in ((-5, -10), (-2, -12), (1, -12), (4, -11), (7, -9)):
            c.poly([(hx0 + sx - 2, hy0 - 7), (hx0 + sx, hy0 + sy), (hx0 + sx + 2, hy0 - 7)], HAIR_HI if sx <= 0 else HAIR_MID)

    return c, g


# =============================================================================
# 3. SHIROU — Neat Parted Dark-Brown Hair, Round Glasses Glint, Sleeveless
#             Quilted Olive-Green Tunic over Cream-Beige Long Sleeves,
#             Brown Belt with Amber/Emerald Vials & Scrolls, Khaki Pants,
#             Brown Laced Boots, Crisp 3/4 Stance!
# =============================================================================
def draw_shirou_frame(pose: str, f: int) -> Tuple[Canvas, Canvas]:
    c = Canvas()
    g = Canvas()
    b = 1 if f in (1, 2) else 0
    w1 = [0.0, 1.4, 2.2, 0.8][f]

    HAIR_HI, HAIR_MID, HAIR_SHD = hx("#6e4e3a"), hx("#452f23"), hx("#261812")
    SKIN_HI, SKIN_MID, SKIN_SHD = hx("#fbdac2"), hx("#e4b798"), hx("#bd8e72")
    TUNIC_HI, TUNIC_MID, TUNIC_SHD = hx("#afb665"), hx("#868f44"), hx("#59602c")
    COLLAR_COL = hx("#4e5256")
    SLEEVE_HI, SLEEVE_MID, SLEEVE_SHD = hx("#f2dfc4"), hx("#d6bc98"), hx("#a68c6a")
    LEATH_HI, LEATH_MID, LEATH_SHD = hx("#926040"), hx("#68412a"), hx("#412718")
    KHAKI_HI, KHAKI_MID, KHAKI_SHD = hx("#baa992"), hx("#968672"), hx("#6c5e4e")
    BOOT_HI, BOOT_MID, BOOT_SHD = hx("#965e3c"), hx("#6e4228"), hx("#432617")
    PARCH_HI, PARCH_SHD = hx("#f2e7cc"), hx("#c2b494")
    VIAL_AMBER, VIAL_GREEN = hx("#ffb84d"), hx("#68f278")

    is_cam = (pose == "camera")

    # --- 1. SLIM 3/4 KHAKI TROUSERS & ANGULAR LACED BROWN BOOTS (y=134 locked!) ---
    c.quad_limb((39, 85), (35, 108), 5.0, 4.0, KHAKI_HI, KHAKI_MID, KHAKI_SHD)
    c.quad_limb((35, 108), (33, 129), 3.9, 3.2, BOOT_HI, BOOT_MID, BOOT_SHD)
    c.poly([(30, 107), (40, 108), (39, 111), (31, 110)], BOOT_HI)
    c.poly([(29, 128), (37, 128), (38, 134), (26, 134), (26, 131)], BOOT_SHD)
    c.poly([(29, 128), (34, 128), (33, 133), (26, 133), (26, 131)], BOOT_HI)

    c.quad_limb((51, 85), (54, 108), 4.8, 3.9, KHAKI_MID, KHAKI_SHD, KHAKI_SHD)
    c.quad_limb((54, 108), (57, 129), 3.7, 3.1, BOOT_MID, BOOT_SHD, BOOT_SHD)
    c.poly([(50, 108), (59, 107), (58, 110), (50, 111)], BOOT_MID)
    c.poly([(53, 128), (61, 128), (64, 134), (53, 134)], BOOT_SHD)
    c.poly([(53, 128), (57, 128), (59, 133), (53, 133)], BOOT_MID)

    # --- 2. CREAM-BEIGE PLEATED LONG SLEEVES & HANDS ---
    r_sh = (34, 49 + b) if is_cam else (36, 49 + b)
    r_el = (30, 66 + b) if is_cam else (31, 66 + b)
    r_ha = (27, 80 + b) if is_cam else (28, 78 + b)
    c.quad_limb(r_sh, r_el, 4.2, 3.6, SLEEVE_HI, SLEEVE_MID, SLEEVE_SHD)
    c.quad_limb(r_el, (r_ha[0] + 1, r_ha[1] - 3), 3.5, 2.9, SLEEVE_HI, SLEEVE_MID, SLEEVE_SHD)
    c.line(29, 60 + b, 34, 61 + b, SLEEVE_SHD, 1.0)
    c.line(28, 70 + b, 32, 71 + b, SLEEVE_SHD, 1.0)
    c.poly([(r_ha[0] - 3, r_ha[1] - 3), (r_ha[0] + 3, r_ha[1] - 3), (r_ha[0] + 2, r_ha[1] + 4), (r_ha[0] - 2, r_ha[1] + 4)], SKIN_HI)

    l_sh = (55, 49 + b)
    l_el = (59, 66 + b)
    l_ha = (61, 82 + b) if is_cam else (58, 80 + b)
    c.quad_limb(l_sh, l_el, 4.0, 3.4, SLEEVE_MID, SLEEVE_SHD, SLEEVE_SHD)
    c.quad_limb(l_el, (l_ha[0] - 1, l_ha[1] - 3), 3.3, 2.8, SLEEVE_MID, SLEEVE_SHD, SLEEVE_SHD)
    c.poly([(l_ha[0] - 2, l_ha[1] - 3), (l_ha[0] + 3, l_ha[1] - 3), (l_ha[0] + 2, l_ha[1] + 3), (l_ha[0] - 2, l_ha[1] + 3)], SKIN_MID)

    # --- 3. SLEEVELESS QUILTED OLIVE-GREEN TUNIC / GAMBESON (3/4 turned!) ---
    if is_cam:
        c.poly([(33, 45 + b), (56, 46 + b), (57, 92 + b), (32, 92 + b)], TUNIC_SHD)
        c.poly([(33, 45 + b), (50, 46 + b), (50, 92 + b), (32, 92 + b)], TUNIC_MID)
        c.poly([(33, 45 + b), (42, 45 + b), (41, 92 + b), (32, 92 + b)], TUNIC_HI)
    else:
        c.poly([(34, 46 + b), (57, 45 + b), (58, 92 + b), (33, 92 + b)], TUNIC_SHD)
        c.poly([(34, 46 + b), (51, 45 + b), (51, 92 + b), (33, 92 + b)], TUNIC_MID)
        c.poly([(34, 46 + b), (42, 46 + b), (41, 92 + b), (33, 92 + b)], TUNIC_HI)

    # Dark grey neckline trim + vertical gambeson quilting lines
    c.poly([(38, 43 + b), (51, 43 + b), (50, 48 + b), (39, 48 + b)], COLLAR_COL)
    for qx in (38, 44, 50):
        c.line(qx, 48 + b, qx, 91 + b, TUNIC_SHD, 1.0)
    # Diagonal brown leather sling strap
    c.line(37, 45 + b, 56, 78 + b, LEATH_MID, 2.3)
    c.line(37, 45 + b, 56, 78 + b, LEATH_HI, 1.0)

    # --- 4. ALCHEMIST BELT: ROLLED PARCHMENT SCROLLS + GLOWING AMBER/EMERALD GLASS VIALS ---
    c.rect(32, 76 + b, 26, 4, LEATH_MID)
    c.rect(32, 76 + b, 26, 1, LEATH_HI)
    # Right hip pouch with 2 rolled parchment scrolls sticking out!
    c.rect(31, 77 + b, 8, 9, LEATH_SHD)
    c.rect(32, 78 + b, 6, 7, LEATH_MID)
    c.rect(32, 69 + b, 3, 9, PARCH_HI)
    c.rect(35, 70 + b, 3, 8, PARCH_SHD)
    c.rect(52, 77 + b, 7, 8, LEATH_SHD)
    # Glowing potion vials arrayed across belt
    vials = [(41, VIAL_AMBER), (44, VIAL_AMBER), (48, VIAL_GREEN), (51, VIAL_GREEN)]
    for vx, vcol in vials:
        c.rect(vx, 74 + b, 2, 6, vcol)
        c.set(vx, 73 + b, PARCH_SHD)
        if is_cam or vx in (41, 51):
            g.rect(vx, 75 + b, 2, 4, vcol)
            if (f + vx) % 2 == 0:
                g.set(vx, 75 + b, hx("#ffffff"))

    # --- 5. HEAD: NEAT PARTED DARK-BROWN HAIR + CRISP ROUND GLASSES GLINT ---
    hx0, hy0 = (44, 33 + b)
    c.rect(42, 38 + b, 5, 5, SKIN_MID)
    c.rect(42, 38 + b, 2, 5, SKIN_HI)
    if is_cam:
        c.poly([(hx0 - 6, hy0 - 4), (hx0 + 6, hy0 - 4), (hx0 + 5, hy0 + 4), (hx0 - 1, hy0 + 8), (hx0 - 5, hy0 + 4)], SKIN_MID)
        c.poly([(hx0 - 6, hy0 - 4), (hx0 + 2, hy0 - 4), (hx0 + 1, hy0 + 5), (hx0 - 1, hy0 + 8), (hx0 - 5, hy0 + 4)], SKIN_HI)
        # Neat brows
        c.rect(hx0 - 5, hy0 - 2, 4, 1, HAIR_SHD)
        c.rect(hx0 + 0, hy0 - 2, 4, 1, HAIR_SHD)
        # Round wire-frame glasses with crisp white lens glint & subtle olive eyes
        c.rect(hx0 - 5, hy0 - 1, 4, 4, hx("#544c42"))
        c.rect(hx0 + 0, hy0 - 1, 4, 4, hx("#544c42"))
        c.rect(hx0 - 4, hy0, 2, 2, hx("#e2f0da"))
        c.rect(hx0 + 1, hy0, 2, 2, hx("#e2f0da"))
        c.set(hx0 - 3, hy0 + 1, hx("#6d8c38"))
        c.set(hx0 + 2, hy0 + 1, hx("#6d8c38"))
        c.set(hx0 - 4, hy0, hx("#ffffff"))
        c.set(hx0 + 1, hy0, hx("#ffffff"))
        g.set(hx0 - 4, hy0, hx("#ffffff"))
        g.set(hx0 + 1, hy0, hx("#ffffff"))
        c.set(hx0 - 1, hy0, hx("#544c42"))
        # Rounded neat parted dark-brown anime hair framing temples!
        c.poly([(hx0 - 8, hy0 - 2), (hx0 - 7, hy0 - 8), (hx0 - 3, hy0 - 11), (hx0 + 3, hy0 - 11), (hx0 + 7, hy0 - 8), (hx0 + 8, hy0 - 2), (hx0 + 6, hy0 + 2), (hx0 + 5, hy0 - 4), (hx0 - 5, hy0 - 4), (hx0 - 6, hy0 + 2)], HAIR_MID)
        c.poly([(hx0 - 6, hy0 - 5), (hx0 - 5, hy0 - 9), (hx0 - 2, hy0 - 11), (hx0 + 2, hy0 - 10), (hx0 + 1, hy0 - 5)], HAIR_HI)
        # Center-right parted bangs sweeping across brow
        c.poly([(hx0 - 6, hy0 - 5), (hx0, hy0 - 6), (hx0 - 3, hy0 - 1), (hx0 - 6, hy0 - 1)], HAIR_MID)
        c.poly([(hx0 + 1, hy0 - 6), (hx0 + 7, hy0 - 5), (hx0 + 6, hy0 - 1), (hx0 + 3, hy0 - 1)], HAIR_SHD)
        c.line(hx0 + 3, hy0 - 9, hx0 + 7 + w1 * 0.4, hy0 - 10, HAIR_HI, 1.2)
    else:
        # Rear 3/4 facing citadel on the left: cheek + bright glasses side glint + neat dark-brown back hair
        c.poly([(hx0 - 7, hy0 - 2), (hx0 - 2, hy0 - 2), (hx0 - 2, hy0 + 6), (hx0 - 5, hy0 + 6), (hx0 - 7, hy0 + 2)], SKIN_HI)
        c.set(hx0 - 7, hy0, hx("#ffffff"))
        g.set(hx0 - 7, hy0, hx("#ffffff"))
        c.poly([(hx0 - 5, hy0 - 8), (hx0 + 4, hy0 - 10), (hx0 + 8, hy0 - 3), (hx0 + 7, hy0 + 5), (hx0 - 1, hy0 + 7), (hx0 - 5, hy0 + 1)], HAIR_MID)
        c.poly([(hx0 - 5, hy0 - 8), (hx0 + 2, hy0 - 10), (hx0 + 5, hy0 - 4), (hx0 - 2, hy0 - 2)], HAIR_HI)
        c.poly([(hx0 + 2, hy0 - 1), (hx0 + 8, hy0 - 3), (hx0 + 7, hy0 + 5), (hx0, hy0 + 7)], HAIR_SHD)

    return c, g


# =============================================================================
# 4. ALL 18 CANONICAL WEAPONS — Including Kyle's Flame-Wreathed Spectral Aura Arms
# =============================================================================
def build_all_weapons() -> None:
    def save_wp(wid: str, pose: str, base: Canvas, glow: Canvas) -> None:
        base.save_png(os.path.join(WEAP_DIR, f"{wid}_{pose}.png"))
        glow.save_png(os.path.join(WEAP_DIR, f"{wid}_{pose}_glow.png"))

    GOLD_HI, GOLD_MID, GOLD_SHD = hx("#f8e096"), hx("#cfa352"), hx("#7d5c28")
    STL_HI, STL_MID, STL_SHD = hx("#e8eef8"), hx("#9ea8bc"), hx("#586175")
    WOOD_HI, WOOD_MID, WOOD_SHD = hx("#9e6e48"), hx("#6e4930"), hx("#452b1c")
    CYAN_DEEP, CYAN_MID, CYAN_HI, CYAN_HOT = hx("#124ea8"), hx("#289aff"), hx("#7af4ff"), hx("#f2feff")
    FIRE_MID, FIRE_HI, FIRE_HOT = hx("#e04a2b"), hx("#ffa640"), hx("#fff4b8")
    VIO_MID, VIO_HI, VIO_HOT = hx("#7a44d8"), hx("#c48cff"), hx("#f4e8ff")
    EMR_MID, EMR_HI, EMR_HOT = hx("#24b888"), hx("#6ef5b8"), hx("#e8fff4")

    for pose in ("camera", "castle"):
        is_cam = (pose == "camera")

        # =====================================================================
        # FREY PRIMARY (LMB) — Held cleanly in right gloved hand (27, 86) / (29, 86)
        # =====================================================================
        hx0, hy0 = (27, 86) if is_cam else (29, 86)

        # 1. Dawnblade
        w, g = Canvas(), Canvas()
        w.line(hx0 + 3, hy0 - 8, hx0 - 1, hy0 + 4, WOOD_MID, 2.2)
        w.ellipse(hx0 + 4, hy0 - 9, 2.0, 2.0, GOLD_HI)
        w.line(hx0 - 9, hy0 + 1, hx0 + 7, hy0 + 6, GOLD_SHD, 3.0)
        w.line(hx0 - 9, hy0 + 1, hx0 + 7, hy0 + 6, GOLD_HI, 1.4)
        w.poly([(hx0 - 4, hy0 + 4), (hx0 + 2, hy0 + 6), (hx0 - 13, hy0 + 44), (hx0 - 16, hy0 + 48), (hx0 - 16, hy0 + 42)], STL_SHD)
        w.poly([(hx0 - 4, hy0 + 4), (hx0 - 1, hy0 + 5), (hx0 - 15, hy0 + 46), (hx0 - 16, hy0 + 42)], STL_HI)
        g.line(hx0 - 3, hy0 + 5, hx0 - 16, hy0 + 47, CYAN_HI, 1.5)
        g.line(hx0 - 4, hy0 + 8, hx0 - 15, hy0 + 45, CYAN_HOT, 1.0)
        g.set(hx0 - 19, hy0 + 34, CYAN_HI)
        g.set(hx0 - 9, hy0 + 42, GOLD_HI)
        save_wp("sword_dawnblade", pose, w, g)

        # 2. Cinderfang
        w, g = Canvas(), Canvas()
        w.line(hx0 + 4, hy0 - 10, hx0 - 1, hy0 + 4, WOOD_SHD, 2.6)
        w.ellipse(hx0 + 5, hy0 - 11, 2.4, 2.4, FIRE_MID)
        w.line(hx0 - 11, hy0, hx0 + 8, hy0 + 7, hx("#36262a"), 3.6)
        w.poly([(hx0 - 5, hy0 + 4), (hx0 + 4, hy0 + 7), (hx0 - 12, hy0 + 47), (hx0 - 18, hy0 + 50), (hx0 - 18, hy0 + 43)], hx("#30242c"))
        w.poly([(hx0 - 5, hy0 + 4), (hx0, hy0 + 6), (hx0 - 16, hy0 + 48), (hx0 - 18, hy0 + 43)], hx("#68484c"))
        g.line(hx0 - 2, hy0 + 7, hx0 - 16, hy0 + 46, FIRE_MID, 2.2)
        g.line(hx0 - 3, hy0 + 9, hx0 - 15, hy0 + 44, FIRE_HI, 1.2)
        g.set(hx0 - 17, hy0 + 48, FIRE_HOT)
        save_wp("sword_cinderfang", pose, w, g)

        # 3. Veil Rapier
        w, g = Canvas(), Canvas()
        w.line(hx0 + 2, hy0 - 6, hx0 - 1, hy0 + 3, STL_MID, 1.8)
        w.ellipse(hx0 - 2, hy0 + 3, 5.0, 3.4, STL_HI)
        w.ellipse(hx0 - 2, hy0 + 3, 2.8, 1.8, VIO_MID)
        w.line(hx0 - 2, hy0 + 5, hx0 - 17, hy0 + 48, STL_HI, 2.0)
        g.line(hx0 - 3, hy0 + 6, hx0 - 17, hy0 + 48, VIO_HI, 1.2)
        g.set(hx0 - 17, hy0 + 48, VIO_HOT)
        save_wp("sword_veilrapier", pose, w, g)

        # =====================================================================
        # FREY SECONDARY (RMB) — Bows strapped cleanly across back
        # =====================================================================
        bx = 45 if is_cam else 46
        by = 62

        w, g = Canvas(), Canvas()
        pts = [(bx + 18, by - 26), (bx + 21, by - 14), (bx + 9, by - 2), (bx - 7, by + 12), (bx - 16, by + 24), (bx - 20, by + 32)]
        for i in range(len(pts) - 1):
            w.line(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], WOOD_MID, 3.0)
            w.line(pts[i][0] - 1, pts[i][1], pts[i + 1][0] - 1, pts[i + 1][1], GOLD_HI, 1.0)
        w.line(pts[0][0], pts[0][1], pts[-1][0], pts[-1][1], hx("#dfe6f0", 165), 1.0)
        g.set(pts[0][0], pts[0][1], CYAN_HI)
        g.set(pts[-1][0], pts[-1][1], CYAN_HI)
        save_wp("bow_galerecurve", pose, w, g)

        w, g = Canvas(), Canvas()
        pts = [(bx + 20, by - 28), (bx + 23, by - 14), (bx + 9, by), (bx - 8, by + 14), (bx - 19, by + 28), (bx - 21, by + 36)]
        for i in range(len(pts) - 1):
            w.line(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], hx("#2a2634"), 4.0)
            w.line(pts[i][0] - 1, pts[i][1], pts[i + 1][0] - 1, pts[i + 1][1], hx("#584c64"), 1.2)
        w.line(pts[0][0], pts[0][1], pts[-1][0], pts[-1][1], hx("#c8a888", 160), 1.0)
        g.line(bx + 18, by - 22, bx + 21, by - 15, FIRE_HI, 1.4)
        g.line(bx - 16, by + 22, bx - 19, by + 30, FIRE_HI, 1.4)
        save_wp("bow_obsidianwarbow", pose, w, g)

        w, g = Canvas(), Canvas()
        pts = [(bx + 17, by - 24), (bx + 19, by - 10), (bx + 8, by + 2), (bx - 8, by + 16), (bx - 16, by + 28)]
        for i in range(len(pts) - 1):
            w.line(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], STL_MID, 2.8)
            w.line(pts[i][0] + 2, pts[i][1] + 2, pts[i + 1][0] + 2, pts[i + 1][1] + 2, CYAN_MID, 1.3)
        g.line(pts[0][0], pts[0][1], pts[-1][0], pts[-1][1], CYAN_HI, 1.0)
        save_wp("bow_splitbow", pose, w, g)

        # =====================================================================
        # KYLE PRIMARY (LMB) — FLAME-WREATHED SHAPED SPECTRAL AURA ARMS
        #                      Emerging directly from white bandages at (25, 69)!
        # =====================================================================
        sx, sy = 25, 69

        # Helper to draw jagged wind-swept blue fire licks streaming off the spectral arm!
        def draw_aura_flames(base: Canvas, glw: Canvas, ox: int, oy: int) -> None:
            licks = [
                [(ox - 5, oy + 4), (ox - 12, oy - 3), (ox - 8, oy + 10)],
                [(ox + 4, oy + 3), (ox + 12, oy - 5), (ox + 6, oy + 12)],
                [(ox - 8, oy + 14), (ox - 16, oy + 7), (ox - 10, oy + 22)],
                [(ox + 2, oy + 16), (ox + 10, oy + 11), (ox + 2, oy + 24)],
            ]
            for lk in licks:
                base.poly(lk, CYAN_DEEP)
                glw.poly(lk, CYAN_MID)

        # 1. Nocturne Claw — Roaring flame-wreathed aura forearm + 3 thick curved crescent energy claws!
        w, g = Canvas(), Canvas()
        draw_aura_flames(w, g, sx, sy)
        # Angular jagged spectral forearm flaring from the white-bandaged stump!
        arm_outer = [(sx - 5, sy), (sx + 5, sy), (sx + 1, sy + 18), (sx - 12, sy + 20)]
        arm_core = [(sx - 2, sy + 1), (sx + 2, sy + 1), (sx - 2, sy + 17), (sx - 8, sy + 18)]
        w.poly(arm_outer, CYAN_DEEP)
        w.poly(arm_core, CYAN_HI)
        g.poly(arm_outer, CYAN_MID)
        g.poly(arm_core, CYAN_HOT)
        # 3 thick sweeping curved razor claws slashing downward-left!
        claw_polys = [
            [(sx - 11, sy + 16), (sx - 19, sy + 26), (sx - 22, sy + 44), (sx - 15, sy + 30), (sx - 8, sy + 20)],
            [(sx - 7, sy + 19), (sx - 14, sy + 33), (sx - 14, sy + 52), (sx - 8, sy + 36), (sx - 3, sy + 22)],
            [(sx - 2, sy + 18), (sx - 6, sy + 32), (sx - 3, sy + 48), (sx - 1, sy + 34), (sx + 1, sy + 20)],
        ]
        for cp in claw_polys:
            w.poly(cp, CYAN_MID)
            g.poly(cp, CYAN_HI)
            w.line(cp[0][0], cp[0][1], cp[1][0], cp[1][1], CYAN_HI, 1.3)
            g.line(cp[0][0], cp[0][1], cp[1][0], cp[1][1], CYAN_HOT, 1.3)
            g.line(cp[1][0], cp[1][1], cp[2][0], cp[2][1], CYAN_HOT, 1.1)
        # Crackling floating sparks
        for mx, my in ((sx - 15, sy + 6), (sx + 8, sy + 4), (sx - 21, sy + 22), (sx - 18, sy + 46), (sx - 7, sy + 54)):
            g.rect(mx, my, 2, 2, CYAN_HOT)
            w.rect(mx, my, 2, 2, CYAN_MID)
        save_wp("aura_nocturneclaw", pose, w, g)

        # 2. Aura Greatsword — Spectral aura arm fused into a MASSIVE jagged runic blue-fire claymore!
        w, g = Canvas(), Canvas()
        draw_aura_flames(w, g, sx, sy)
        # Spectral forearm surging into energy hilt
        w.poly([(sx - 5, sy), (sx + 5, sy), (sx + 1, sy + 14), (sx - 10, sy + 15)], CYAN_DEEP)
        g.poly([(sx - 2, sy + 1), (sx + 2, sy + 1), (sx - 2, sy + 14), (sx - 7, sy + 14)], CYAN_HOT)
        # Jagged winged aura crossguard
        guard = [(sx - 19, sy + 8), (sx - 7, sy + 12), (sx + 11, sy + 19), (sx + 5, sy + 23), (sx - 15, sy + 15)]
        w.poly(guard, CYAN_DEEP)
        g.poly(guard, CYAN_MID)
        g.line(sx - 18, sy + 9, sx + 9, sy + 19, CYAN_HOT, 1.5)
        # Massive serrated blazing cyan greatsword blade (reaching down to y = 134!)
        blade_out = [
            (sx - 11, sy + 15), (sx + 2, sy + 20), (sx - 4, sy + 36), (sx - 2, sy + 42),
            (sx - 13, sy + 61), (sx - 22, sy + 65), (sx - 23, sy + 55), (sx - 15, sy + 36), (sx - 17, sy + 30),
        ]
        blade_core = [
            (sx - 7, sy + 17), (sx - 1, sy + 19), (sx - 14, sy + 59), (sx - 20, sy + 63), (sx - 20, sy + 56),
        ]
        w.poly(blade_out, CYAN_DEEP)
        w.poly(blade_core, CYAN_HI)
        g.poly(blade_out, CYAN_MID)
        g.poly(blade_core, CYAN_HOT)
        for mx, my in ((sx - 21, sy + 24), (sx - 2, sy + 48), (sx - 24, sy + 46), (sx - 11, sy + 62)):
            g.rect(mx, my, 2, 2, CYAN_HOT)
        save_wp("aura_greatsword", pose, w, g)

        # 3. Phantom Palm — Surging flame-wreathed spectral forearm -> giant sculpted radiant open hand + rune halo!
        w, g = Canvas(), Canvas()
        draw_aura_flames(w, g, sx, sy)
        w.poly([(sx - 5, sy), (sx + 5, sy), (sx + 1, sy + 18), (sx - 11, sy + 19)], CYAN_DEEP)
        g.poly([(sx - 2, sy + 1), (sx + 2, sy + 1), (sx - 2, sy + 17), (sx - 8, sy + 18)], CYAN_HOT)
        # Sculpted angular palm block (NO cartoon circle!)
        px0, py0 = sx - 7, sy + 25
        palm = [(px0 - 7, py0 - 7), (px0 + 7, py0 - 6), (px0 + 6, py0 + 5), (px0 - 1, py0 + 8), (px0 - 8, py0 + 4)]
        w.poly(palm, CYAN_MID)
        w.poly([(px0 - 4, py0 - 4), (px0 + 4, py0 - 4), (px0 + 3, py0 + 3), (px0 - 4, py0 + 3)], CYAN_HI)
        g.poly(palm, CYAN_MID)
        g.poly([(px0 - 4, py0 - 4), (px0 + 4, py0 - 4), (px0 + 3, py0 + 3), (px0 - 4, py0 + 3)], CYAN_HOT)
        # 5 sharp splayed anatomical energy fingers (thumb + 4 tapered fingers)
        fingers = [
            [(px0 - 7, py0 - 4), (px0 - 17, py0 - 7), (px0 - 15, py0 - 1), (px0 - 7, py0 + 1)],
            [(px0 - 8, py0 + 1), (px0 - 19, py0 + 9), (px0 - 14, py0 + 11), (px0 - 5, py0 + 5)],
            [(px0 - 4, py0 + 4), (px0 - 12, py0 + 18), (px0 - 7, py0 + 18), (px0 - 1, py0 + 6)],
            [(px0 + 1, py0 + 5), (px0 - 2, py0 + 19), (px0 + 3, py0 + 18), (px0 + 4, py0 + 5)],
            [(px0 + 5, py0 + 2), (px0 + 9, py0 + 13), (px0 + 12, py0 + 10), (px0 + 7, py0 - 1)],
        ]
        for fg in fingers:
            w.poly(fg, CYAN_MID)
            g.poly(fg, CYAN_HI)
            g.line(fg[0][0], fg[0][1], fg[1][0], fg[1][1], CYAN_HOT, 1.1)
        # Crackling concentric shockwave rune arc around giant palm
        for a_deg in range(95, 270, 14):
            rad = math.radians(a_deg)
            rx, ry = int(round(px0 + math.cos(rad) * 18)), int(round(py0 + math.sin(rad) * 18))
            g.rect(rx, ry, 2, 2, CYAN_HI)
        save_wp("aura_phantompalm", pose, w, g)

        # =====================================================================
        # KYLE SECONDARY (RMB) — Sleek Spectral Aura Projections behind shoulder
        # =====================================================================
        # 1. Rift Grasp — Curved spectral crescent rift slash hovering menacingly behind shoulder!
        w, g = Canvas(), Canvas()
        arc_out = [(60, 26), (72, 22), (80, 32), (76, 46), (66, 52), (72, 42), (73, 33), (66, 28)]
        arc_in = [(64, 26), (73, 25), (78, 33), (74, 44), (69, 48), (73, 40), (74, 34), (68, 28)]
        w.poly(arc_out, CYAN_DEEP)
        g.poly(arc_out, CYAN_MID)
        g.poly(arc_in, CYAN_HOT)
        g.rect(79, 25, 2, 2, CYAN_HI)
        g.rect(81, 41, 2, 2, CYAN_HI)
        save_wp("proj_riftgrasp", pose, w, g)

        w, g = Canvas(), Canvas()
        lash = [(62, 42), (73, 32), (79, 44), (71, 56), (79, 68), (85, 78)]
        w.ribbon(lash, [2.8, 2.6, 2.2, 2.0, 1.6, 1.0], CYAN_HI, CYAN_MID, CYAN_DEEP)
        g.ribbon(lash, [2.2, 2.0, 1.8, 1.5, 1.2, 0.8], CYAN_HOT, CYAN_HI, CYAN_MID)
        save_wp("proj_veillash", pose, w, g)

        w, g = Canvas(), Canvas()
        w.line(79, 23, 52, 66, CYAN_DEEP, 3.2)
        g.line(79, 23, 52, 66, CYAN_HI, 1.6)
        w.poly([(83, 16), (74, 24), (80, 28)], CYAN_MID)
        g.poly([(83, 16), (75, 23), (79, 27)], CYAN_HOT)
        save_wp("proj_soullance", pose, w, g)

        # =====================================================================
        # SHIROU PRIMARY (LMB) — Held cleanly in right hand (27, 80) / (28, 78)
        # =====================================================================
        shx, shy = (27, 80) if is_cam else (28, 78)

        # 1. Vanguard Pike
        w, g = Canvas(), Canvas()
        w.line(shx + 4, 132, shx - 7, 30, WOOD_SHD, 3.0)
        w.line(shx + 3, 132, shx - 8, 30, WOOD_HI, 1.2)
        w.rect(shx - 9, 29, 5, 3, GOLD_HI)
        tip = (shx - 9, 10)
        w.poly([tip, (shx - 13, 24), (shx - 7, 30), (shx - 3, 24)], STL_SHD)
        w.poly([tip, (shx - 13, 24), (shx - 8, 29), (shx - 8, 18)], STL_HI)
        g.line(tip[0], tip[1], shx - 8, 28, EMR_HI, 1.2)
        g.set(tip[0], tip[1], EMR_HOT)
        w.ribbon([(shx - 6, 32), (shx + 1, 37), (shx + 7, 35)], [2.2, 1.8, 1.0], GOLD_HI, GOLD_MID, WOOD_MID)
        save_wp("spear_vanguardpike", pose, w, g)

        # 2. Sanctum Halberd
        w, g = Canvas(), Canvas()
        w.line(shx + 4, 132, shx - 7, 26, WOOD_SHD, 3.0)
        w.line(shx + 3, 132, shx - 8, 26, WOOD_HI, 1.2)
        w.poly([(shx - 8, 10), (shx - 11, 26), (shx - 5, 26)], STL_HI)
        w.poly([(shx - 8, 24), (shx - 21, 20), (shx - 23, 34), (shx - 18, 42), (shx - 7, 36)], STL_MID)
        w.line(shx - 21, 20, shx - 23, 34, STL_HI, 2.0)
        w.line(shx - 23, 34, shx - 18, 42, STL_HI, 2.0)
        w.poly([(shx - 6, 28), (shx + 3, 26), (shx - 5, 34)], GOLD_MID)
        g.line(shx - 22, 22, shx - 22, 36, EMR_HI, 1.2)
        g.set(shx - 8, 10, EMR_HOT)
        save_wp("spear_halberd", pose, w, g)

        # 3. Luminous Javelin
        w, g = Canvas(), Canvas()
        w.line(shx + 3, 128, shx - 7, 26, GOLD_SHD, 2.6)
        w.line(shx + 2, 128, shx - 8, 26, GOLD_HI, 1.0)
        w.poly([(shx - 9, 10), (shx - 13, 28), (shx - 7, 26), (shx - 4, 28)], EMR_MID)
        g.poly([(shx - 9, 10), (shx - 12, 25), (shx - 6, 25)], EMR_HI)
        g.line(shx - 9, 10, shx - 8, 26, EMR_HOT, 1.2)
        save_wp("spear_javelin", pose, w, g)

        # =====================================================================
        # SHIROU SECONDARY (RMB) — Tactical Kit (strapped on left arm/hand!)
        # =====================================================================
        w, g = Canvas(), Canvas()
        bx0, by0 = (63, 70) if is_cam else (59, 70)
        w.ellipse(bx0, by0, 7.0, 13.5, STL_SHD)
        w.ellipse(bx0 - 1, by0, 6.0, 12.6, STL_HI)
        w.ellipse(bx0, by0, 4.6, 10.6, WOOD_MID)
        w.ellipse(bx0 - 1, by0 - 1, 3.4, 8.8, WOOD_HI)
        w.ellipse(bx0 + 1, by0, 2.3, 3.6, STL_HI)
        g.set(bx0 + 1, by0, EMR_HI)
        save_wp("kit_aegisbuckler", pose, w, g)

        w, g = Canvas(), Canvas()
        fx0, fy0 = (63, 82) if is_cam else (59, 80)
        w.ellipse(fx0, fy0 + 2, 5.0, 5.4, hx("#5c3a24"))
        w.ellipse(fx0, fy0 + 2, 4.0, 4.2, FIRE_MID)
        w.rect(fx0 - 2, fy0 - 5, 4, 3, STL_MID)
        g.ellipse(fx0 - 1, fy0 + 1, 3.2, 3.4, FIRE_HI)
        g.set(fx0 - 1, fy0, FIRE_HOT)
        g.set(fx0 + 4, fy0 - 5, FIRE_HI)
        save_wp("kit_volatileflask", pose, w, g)

        w, g = Canvas(), Canvas()
        sx0, sy0 = (64, 74) if is_cam else (60, 72)
        w.rect(sx0 - 4, sy0 - 9, 9, 17, hx("#e8dab8"))
        w.rect(sx0 - 5, sy0 - 10, 11, 2, WOOD_MID)
        w.rect(sx0 - 5, sy0 + 7, 11, 2, WOOD_MID)
        g.ellipse(sx0, sy0 - 1, 3.2, 3.2, EMR_MID)
        g.set(sx0, sy0 - 1, EMR_HOT)
        g.line(sx0 - 2, sy0 + 4, sx0 + 3, sy0 + 4, EMR_HI, 1.0)
        save_wp("kit_wardscroll", pose, w, g)


def main() -> None:
    os.makedirs(CHAR_DIR, exist_ok=True)
    os.makedirs(WEAP_DIR, exist_ok=True)
    for hero_id, draw_fn in (
        ("frey", draw_frey_frame),
        ("kyle", draw_kyle_frame),
        ("shirou", draw_shirou_frame),
    ):
        for pose in ("castle", "camera"):
            frames: List[Canvas] = []
            glows: List[Canvas] = []
            for f in range(4):
                cf, gf = draw_fn(pose, f)
                frames.append(cf)
                glows.append(gf)
            save_sheet(f"{hero_id}_{pose}", frames, glows)
    build_all_weapons()
    print("BUILD_CANONICAL_HLD_HEROES: rebuilt 12 hero sheets and 72 weapons cleanly")


if __name__ == "__main__":
    main()
