"""Draws the dev logs' own pixel icons (sock, underpants, seashell and the seashell coins) into the folder given: python make_icons.py OUT_DIR"""
import sys, math
import numpy as np
from PIL import Image, ImageDraw
OUT = sys.argv[1]
OUTLINE = (34, 21, 21, 255)
SS = 8

def mask_from(draw_fn, size):
    big = Image.new('L', (size * SS, size * SS), 0)
    d = ImageDraw.Draw(big)
    draw_fn(d, SS)
    m = np.array(big.resize((size, size), Image.BOX)) > 110
    return m

def inner_dist(m):
    # How many steps each pixel lies in from the shape's edge, counting only a few deep.
    h, w = m.shape
    d = np.zeros((h, w), float)
    cur = m.copy()
    for k in range(1, 8):
        pad = np.pad(cur, 1)
        er = cur & pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:]
        d += cur
        cur = er
    return d

def shade(m, ramp, light=(-0.7, -0.7), bias=0.0):
    h, w = m.shape
    ys, xs = np.nonzero(m)
    cy, cx = ys.mean(), xs.mean()
    dist = inner_dist(m)
    img = np.zeros((h, w, 4), np.uint8)
    span = max(h, w) / 2
    for y, x in zip(ys, xs):
        # Directional light across the shape plus a rounded falloff at its edges.
        v = -((x - cx) * light[0] + (y - cy) * light[1]) / span
        edge = min(dist[y, x], 3) / 3
        val = 0.52 + 0.62 * v + 0.3 * (edge - 0.6) + bias
        i = int(np.clip(round(val * (len(ramp) - 1)), 0, len(ramp) - 1))
        img[y, x] = ramp[i] + (255,)
    return img

def outline(img):
    a = img[:, :, 3] > 0
    pad = np.pad(a, 1)
    near = pad[:-2, 1:-1] | pad[2:, 1:-1] | pad[1:-1, :-2] | pad[1:-1, 2:]
    ring = near & ~a
    img[ring] = OUTLINE
    return img

def paint(img, m, color):
    img[m & (img[:, :, 3] > 0)] = color + (255,)

def sock():
    S = 32
    def shape(d, s):
        d.rounded_rectangle([9 * s, 3 * s, 20 * s, 22 * s], radius=3 * s, fill=255)
        d.rounded_rectangle([9 * s, 15 * s, 28 * s, 27 * s], radius=6 * s, fill=255)
    m = mask_from(shape, S)
    ramp = [(122, 92, 70), (168, 132, 98), (205, 175, 135), (232, 210, 170), (246, 233, 200)]
    img = shade(m, ramp)
    yy, xx = np.mgrid[0:S, 0:S]
    # A red cuff in two stripes, and darned heel and toe in a darker wool.
    for y0, col in [(5, (176, 54, 42)), (8, (176, 54, 42))]:
        band = m & (yy >= y0) & (yy <= y0 + 1)
        paint(img, band & (xx < 15), (206, 78, 56))
        paint(img, band & (xx >= 15), col)
    heel = m & ((xx - 10) ** 2 + (yy - 25) ** 2 <= 9)
    toe = m & ((xx - 27) ** 2 + (yy - 22) ** 2 <= 14)
    paint(img, heel, (140, 98, 66))
    paint(img, toe, (140, 98, 66))
    rib = m & (yy >= 11) & (yy <= 19) & ((xx == 12) | (xx == 16)) 
    paint(img, rib, (186, 152, 112))
    return outline(img)

def underpants():
    S = 32
    def shape(d, s):
        d.polygon([(5 * s, 8 * s), (27 * s, 8 * s), (26 * s, 17 * s), (19 * s, 26 * s), (13 * s, 26 * s), (6 * s, 17 * s)], fill=255)
        # Leg openings bite into each lower side.
        d.ellipse([-2 * s, 16 * s, 12 * s, 32 * s], fill=0)
        d.ellipse([20 * s, 16 * s, 34 * s, 32 * s], fill=0)
    m = mask_from(shape, S)
    ramp = [(132, 118, 102), (176, 164, 146), (214, 205, 188), (236, 230, 216), (250, 247, 238)]
    img = shade(m, ramp)
    yy, xx = np.mgrid[0:S, 0:S]
    band = m & (yy >= 8) & (yy <= 11)
    img[band] = (150, 52, 44, 255)
    paint(img, band & (yy == 8), (196, 82, 62))
    knot = m & (yy >= 11) & (yy <= 13) & (xx >= 15) & (xx <= 17)
    paint(img, knot, (150, 52, 44))
    fold = m & (yy >= 14) & (yy <= 22) & (xx == 16)
    paint(img, fold, (176, 164, 146))
    return outline(img)

def shell(S=32, ribs=True):
    hx, hy = S / 2 - 0.5, S - 3.5 if S >= 24 else S - 1.5
    rx, ry = S * 0.47, S * (0.8 if S >= 24 else 0.82)
    a0, a1 = math.radians(36), math.radians(144)
    n = 8 if S >= 24 else 5
    def shape(d, s):
        # A scallop: a fan of ribs opening upwards from the hinge, its rim bumped at each rib, with a small ear each side.
        pts = [(hx * s, hy * s)]
        for k in range(41):
            a = a0 + (a1 - a0) * k / 40
            pts.append(((hx + rx * math.cos(a)) * s, (hy - ry * math.sin(a)) * s))
        d.polygon(pts, fill=255)
        b = S * 0.055
        for k in range(n + 1):
            a = a0 + (a1 - a0) * k / n
            x, y = hx + rx * math.cos(a), hy - ry * math.sin(a)
            d.ellipse([(x - b) * s, (y - b) * s, (x + b) * s, (y + b) * s], fill=255)
        e = S * 0.13
        d.polygon([((hx - e * 1.5) * s, (hy - e * 0.9) * s), ((hx + e * 1.5) * s, (hy - e * 0.9) * s), ((hx + e * 0.6) * s, (hy + e * 0.3) * s), ((hx - e * 0.6) * s, (hy + e * 0.3) * s)], fill=255)
    m = mask_from(shape, S)
    ramp = [(150, 74, 66), (204, 118, 98), (234, 162, 132), (248, 198, 168), (255, 228, 206)]
    img = shade(m, ramp)
    if ribs:
        yy, xx = np.mgrid[0:S, 0:S]
        ang = np.arctan2((hy - yy) / ry, (xx - hx) / rx + 1e-6)
        for k in range(1, n):
            a = a0 + (a1 - a0) * (k - 0.5) / (n - 1) if False else a0 + (a1 - a0) * k / n
            w = 0.045 if S >= 24 else 0.09
            groove = m & (np.abs(ang - a) < w) & (hy - yy > S * 0.22)
            paint(img, groove, (176, 88, 76))
    return outline(img)


def save(arr, name):
    Image.fromarray(arr, 'RGBA').save(f"{OUT}/{name}.png")

save(sock(), 'sock')

def sock_small():
    S = 12
    def shape(d, s):
        d.rounded_rectangle([3 * s, 1 * s, 7.5 * s, 8.5 * s], radius=1 * s, fill=255)
        d.rounded_rectangle([3 * s, 6 * s, 11 * s, 10.5 * s], radius=2.2 * s, fill=255)
    m = mask_from(shape, S)
    img = shade(m, [(150, 118, 88), (205, 175, 135), (232, 210, 170), (246, 233, 200)])
    yy, xx = np.mgrid[0:S, 0:S]
    paint(img, m & (yy == 2), (190, 62, 46))
    paint(img, m & (xx >= 9) & (yy >= 7), (150, 104, 70))
    return outline(img)

save(sock_small(), 'sock_small')
save(underpants(), 'underpants')
save(shell(), 'shell')
# The coin's two pictures, a rimmed one of 14 and a plain one of 12, as small shells.
small = shell(12)
save(small, 'shell_coin')
rim = np.zeros((14, 14, 4), np.uint8)
rim[1:13, 1:13] = small
save(outline(rim), 'shell_coin_rimmed')
