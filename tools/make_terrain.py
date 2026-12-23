#!/usr/bin/env python3
"""Paint WildEar's storybook world from world.json: terraced ground, sprites and where they stand.

Original art drawn by code. Writes ground.jpg (equirectangular), sprites.png (one row of cells)
and decor.json ([x, y, sprite, rank], x/y in ground pixels). Needs numpy and Pillow.
"""
import json, pathlib, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parents[1]
W, H = 4096, 2048
CELL = 64
SPRITES = ["pine", "pine2", "round", "amber", "gold", "blossom", "palm", "cactus", "rock", "peak", "snowpeak",
           "snowpine", "bush"]

# [lon, lat, radius_lon, radius_lat]
DESERT = [(8, 23, 30, 10), (-5, 22, 14, 8), (47, 23, 13, 10), (62, 33, 14, 7), (104, 42, 16, 6),
          (132, -25, 15, 9), (21, -23, 8, 6), (-70, -23, 3, 9), (-112, 32, 9, 7), (62, 44, 12, 5)]
JUNGLE = [(-63, -5, 17, 11), (22, 0, 13, 8), (105, 8, 18, 12), (138, -5, 14, 6), (-85, 13, 9, 7), (48, -18, 4, 7)]
RANGES = [[(73, 36), (80, 31), (88, 28), (96, 29)], [(-78, 6), (-77, -10), (-69, -20), (-70, -35), (-73, -50)],
          [(-135, 60), (-122, 50), (-112, 43), (-106, 36)], [(6, 45), (11, 47), (16, 47)], [(40, 43), (49, 41)],
          [(60, 52), (59, 66)], [(36, 9), (39, 13)], [(-6, 32), (6, 35)], [(146, -37), (150, -30), (146, -20)],
          [(10, 61), (18, 68)], [(137, 35), (141, 40)], [(46, 35), (55, 28)]]
RIVERS = [[(-73, -4), (-65, -3), (-58, -2), (-50, 0)], [(31, 30), (32, 24), (33, 18), (32, 13), (33, 2)],
          [(-95, 47), (-90, 40), (-90, 33), (-89, 29)], [(92, 34), (99, 28), (106, 30), (112, 31), (121, 32)],
          [(77, 31), (80, 27), (88, 24), (90, 22)], [(13, -6), (17, -3), (20, 2), (25, 1), (26, -5)],
          [(9, 48), (17, 48), (19, 45), (28, 45)], [(34, 57), (44, 56), (49, 54), (48, 46)]]


DREAM_AT = (-130, -40)


def dreamland():
    """A wobbly island of our own for the made-up creatures, as one [lon, lat] ring."""
    a = np.linspace(0, 2 * np.pi, 40, endpoint=False)
    r = 1 + 0.18 * np.sin(3 * a) + 0.10 * np.sin(7 * a + 1)
    return [[round(float(DREAM_AT[0] + 11 * r_ * np.cos(a_)), 2), round(float(DREAM_AT[1] + 7 * r_ * np.sin(a_)), 2)]
            for a_, r_ in zip(a, r)]


def px(lon, lat):
    return (lon + 180) / 360 * W, (90 - lat) / 180 * H


def noise(seed, scale, octaves=4):
    rng = np.random.default_rng(seed)
    out, amp, total = np.zeros((H, W), np.float32), 1.0, 0.0
    for o in range(octaves):
        cell = max(2, int(scale / 2 ** o))
        small = Image.fromarray((rng.random((H // cell + 2, W // cell + 2)) * 255).astype(np.uint8))
        out += amp * np.asarray(small.resize((W + cell, H + cell), Image.BICUBIC), np.float32)[:H, :W] / 255
        total += amp
        amp *= 0.5
    return out / total


def regions(ellipses, wobble):
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    best = np.full((H, W), 9.0, np.float32)
    for lon, lat, rx, ry in ellipses:
        cx, cy = px(lon, lat)
        best = np.minimum(best, np.hypot((xx - cx) / (rx / 360 * W), (yy - cy) / (ry / 180 * H)))
    return best + (wobble - 0.5) * 1.6 < 1


def mask_of(draw_fn):
    im = Image.new("L", (W, H), 0)
    draw_fn(ImageDraw.Draw(im))
    return np.asarray(im) > 127


def shift(mask, dy):
    out = np.zeros_like(mask)
    out[dy:] = mask[:-dy]
    return out


def rgb(hexcode):
    return np.array([int(hexcode[i:i + 2], 16) for i in (0, 2, 4)], np.float32)


def paint(world):
    rings = [r for c in world["countries"] for r in c["rings"]] + [dreamland()]
    land = mask_of(lambda d: [d.polygon([px(*p) for p in r], fill=255) for r in rings])
    wob, fine, detail = noise(1, 160), noise(2, 24), noise(3, 6, 2)
    lat = 90 - (np.arange(H, dtype=np.float32)[:, None] + 0.5) / H * 180
    lat = np.broadcast_to(lat, (H, W))
    desert = regions(DESERT, noise(4, 90))
    jungle = regions(JUNGLE, noise(5, 90))
    snow = np.abs(lat) + (wob - 0.5) * 22 > 64
    cold = np.abs(lat) + (wob - 0.5) * 18 > 50

    img = np.zeros((H, W, 3), np.float32)
    # sea: deep indigo, lighter shallows, little glints
    blurred = np.asarray(Image.fromarray((land * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(14)),
                         np.float32) / 255
    img[:] = rgb("2b3159")
    img += (np.clip(blurred * 2.2, 0, 1))[..., None] * (rgb("4c7391") - rgb("2b3159"))
    img += ((detail > 0.70)[..., None] * 16) - ((fine < 0.36)[..., None] * 9)

    ground = np.zeros_like(img)
    def put(where, a, b, mix=fine):
        t = np.clip((mix - 0.35) * 3.0, 0, 1)[..., None]
        ground[where] = (rgb(a) * (1 - t) + rgb(b) * t)[where]
    everywhere = np.ones((H, W), bool)
    put(everywhere, "6f7f33", "b08a2c", wob)
    put(cold, "4f6b45", "8a8440")
    put(jungle, "2f6049", "62853a")
    put(desert, "dc9f5e", "efc27d")
    put(snow, "cfd3e6", "f4eef2")
    put(regions([(*DREAM_AT, 17, 12)], np.full((H, W), 0.5, np.float32)), "7a5aa8", "b978b4", wob)
    ground += ((detail - 0.5) * 34)[..., None]

    # terraces: three steps of height, each with a warm lit cliff and a purple base
    height = noise(6, 110)
    levels = [land, land & (height > 0.52), land & (height > 0.62)]
    # cliff under the coast, then its shadow on the water
    shadow = shift(land, 22) & ~land
    img[shadow] *= np.array([0.62, 0.55, 0.78], np.float32)
    foam = (shift(land, 13) | shift(land, 11)) & ~land & (detail > 0.45)
    img[foam] = rgb("9fb6cf")
    for dy in range(10, 0, -1):
        face = shift(land, dy) & ~land
        img[face] = rgb("7d4d63") if dy > 6 else rgb("c9784a") if dy > 2 else rgb("eea56a")
    img[land] = ground[land]
    for n, level in enumerate(levels[1:], 1):
        img[level] = np.clip(img[level] * (1.0 + 0.07 * n) + 3 * n, 0, 255)
        for dy in range(8, 0, -1):
            face = shift(level, dy) & ~level & land
            colour = rgb("6c4569") if dy > 5 else rgb("bd7048") if dy > 1 else rgb("f0ae70")
            img[face] = np.where(desert[face][:, None], rgb("c9854f") if dy > 3 else rgb("f6cf90"), colour)
    lip = land & ~shift(land, 2)
    img[lip] = np.clip(img[lip] + 46, 0, 255)

    river = mask_of(lambda d: [d.line([px(*p) for p in r], fill=255, width=7, joint="curve") for r in RIVERS])
    bank = mask_of(lambda d: [d.line([px(*p) for p in r], fill=255, width=13, joint="curve") for r in RIVERS])
    img[bank & land] = rgb("c9784a")
    img[river & land] = rgb("3d5a86")
    img[river & land & (detail > 0.68)] = rgb("8fb2d0")
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)), land, desert, jungle, snow, cold


def sprites():
    """Each sprite stands on the bottom middle of a CELL-sized square, lit from the left."""
    sheet = Image.new("RGBA", (CELL * len(SPRITES), CELL), (0, 0, 0, 0))
    for i, name in enumerate(SPRITES):
        big = Image.new("RGBA", (CELL * 4, CELL * 4), (0, 0, 0, 0))
        d = ImageDraw.Draw(big)
        def P(pts, c):
            d.polygon([(x * 4, y * 4) for x, y in pts], fill=c)
        def E(x, y, rx, ry, c):
            d.ellipse([(x - rx) * 4, (y - ry) * 4, (x + rx) * 4, (y + ry) * 4], fill=c)
        E(42, 57, 20, 6, (45, 28, 72, 110))
        if name in ("pine", "pine2", "snowpine"):
            dark, light = {"pine": ("#1d4a52", "#2f7368"), "pine2": ("#27466a", "#3d6f86"),
                           "snowpine": ("#6f7fa8", "#dfe3f2")}[name]
            P([(30, 58), (34, 58), (34, 50), (30, 50)], "#5b3a3a")
            for top, half, base in ((4, 12, 28), (14, 17, 42), (26, 21, 54)):
                P([(32, top), (32 + half, base), (32, base - 4), (32 - half, base)], dark)
                P([(32, top), (32, base - 4), (32 - half, base)], light)
        elif name in ("round", "amber", "gold", "blossom", "bush"):
            dark, mid, light = {"round": ("#2c5a3c", "#4c7f3a", "#8aa844"), "amber": ("#9a4a22", "#d9701f", "#f7a23b"),
                                "gold": ("#9c6f1c", "#d6a128", "#f6d152"), "blossom": ("#8a2f7a", "#cf4ca6", "#f58cc8"),
                                "bush": ("#2c5a3c", "#557f3c", "#93ab46")}[name]
            k = 0.62 if name == "bush" else 1.0
            if name != "bush":
                P([(29, 58), (35, 58), (34, 40), (30, 40)], "#5b3a3a")
            cy = 46 if name == "bush" else 30
            for x, y, r, c in ((40, cy + 6, 15, dark), (24, cy + 5, 15, dark), (32, cy, 18, mid),
                               (26, cy - 8, 12, mid), (25, cy - 8, 8, light), (38, cy - 6, 6, light), (21, cy + 2, 6, light)):
                E(32 + (x - 32) * k, y, r * k, r * k, c)
        elif name == "palm":
            P([(30, 58), (36, 58), (33, 22), (29, 22)], "#8b5a3c")
            for tip in ((6, 26), (12, 8), (34, 4), (54, 12), (58, 30)):
                P([(31, 22), ((31 + tip[0]) / 2, tip[1] - 3), tip, ((31 + tip[0]) / 2 + 3, (22 + tip[1]) / 2 + 6)], "#3f7a45")
                P([(31, 22), ((31 + tip[0]) / 2, tip[1] - 3), tip], "#7faa4a")
        elif name == "cactus":
            for x0, y0, x1, y1 in ((28, 20, 37, 58), (16, 32, 24, 46), (20, 40, 30, 46), (40, 26, 48, 40), (34, 34, 44, 40)):
                d.rounded_rectangle([x0 * 4, y0 * 4, x1 * 4, y1 * 4], 16, fill="#4d7a4a")
            d.rounded_rectangle([28 * 4, 20 * 4, 32 * 4, 58 * 4], 8, fill="#7ba05a")
        elif name == "rock":
            P([(14, 58), (20, 42), (34, 36), (48, 46), (52, 58)], "#6c4569")
            P([(14, 58), (20, 42), (34, 36), (32, 58)], "#c9906e")
        else:
            P([(2, 60), (26, 10), (34, 18), (40, 12), (62, 60)], "#5a4270")
            P([(2, 60), (26, 10), (34, 18), (30, 60)], "#d08a5c" if name == "peak" else "#8f86b8")
            if name == "snowpeak":
                P([(17, 29), (26, 10), (34, 18), (40, 12), (49, 30), (40, 26), (34, 34), (27, 26)], "#f6f0f6")
        sheet.paste(big.resize((CELL, CELL), Image.LANCZOS), (i * CELL, 0))
    return sheet


def scatter(land, desert, jungle, snow, cold):
    rng = np.random.default_rng(7)
    grove = noise(8, 70)
    idx = {n: i for i, n in enumerate(SPRITES)}
    out, step = [], 11
    for gy in range(0, H - step, step):
        for gx in range(0, W - step, step):
            x, y = int(gx + rng.integers(step)), int(gy + rng.integers(step))
            if not land[y, x] or not land[min(H - 1, y + 5), x]:
                continue
            g, r = grove[y, x], rng.random()
            if snow[y, x]:
                kind = "snowpine" if g > 0.52 else None
            elif desert[y, x]:
                kind = ("cactus" if r < 0.05 else "palm" if r < 0.07 else "rock" if r < 0.13 else None)
            elif jungle[y, x]:
                kind = str(rng.choice(["round", "palm", "round", "bush", "pine", "blossom"],
                                      p=[.36, .2, .2, .15, .06, .03])) if g > 0.36 else None
            elif g > 0.50:
                kind = str(rng.choice(["pine", "pine2"])) if cold[y, x] or r < 0.45 else \
                    str(rng.choice(["round", "amber", "gold", "blossom"], p=[.45, .28, .2, .07]))
            else:
                kind = "bush" if r < 0.07 else "gold" if r < 0.09 else None
            if kind:
                out.append([x, y, idx[kind], int(rng.integers(8))])
    # Dreamland grows nothing but blossom
    for s in out:
        lon, lat = s[0] / W * 360 - 180, 90 - s[1] / H * 180
        if abs(lon - DREAM_AT[0]) < 18 and abs(lat - DREAM_AT[1]) < 13:
            s[2] = idx["blossom"] if s[3] < 6 else idx["pine2"]
    for line in RANGES:
        for a, b in zip(line, line[1:]):
            (ax, ay), (bx, by) = px(*a), px(*b)
            for t in np.linspace(0, 1, max(2, int(np.hypot(bx - ax, by - ay) / 14))):
                x, y = int(ax + (bx - ax) * t + rng.integers(-9, 10)), int(ay + (by - ay) * t + rng.integers(-9, 10))
                if land[y % H, x % W]:
                    out.append([x, y, idx["snowpeak" if rng.random() < 0.55 else "peak"], 0])
    out.sort(key=lambda s: s[1])
    return out


def main(out):
    out = pathlib.Path(out)
    out.mkdir(parents=True, exist_ok=True)
    ground, *masks = paint(json.loads((ROOT / "App/Resources/world.json").read_text()))
    ground.save(out / "ground.jpg", quality=88)
    sprites().save(out / "sprites.png")
    decor = scatter(*masks)
    (out / "decor.json").write_text(json.dumps(decor, separators=(",", ":")))
    print(f"{len(decor)} sprites placed")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else ROOT / "docs/brand/world/out")
