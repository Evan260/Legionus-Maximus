"""The cards a dev log short pops over its shots, saved cropped beside cards.json, which places each in the frame."""
import json
import math
import random
import re
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
FONTS = Path("C:/Windows/Fonts")
W, H = 1080, 1920
WHITE = (255, 250, 242)
RED = (232, 36, 40)
# The widest a line of a card may be, narrower from BUTTONS_Y down, where YouTube lays its buttons along the right edge.
WIDEST = 920
BUTTONS_WIDEST = 820
BUTTONS_Y = 950
SANS = "ariblk.ttf"
SERIF = "timesbd.ttf"
SERIF_ITALIC = "timesbi.ttf"

# The script editor's colours in Godot's default dark theme.
CODE_BG = (29, 34, 41)
CODE_BAR = (37, 43, 52)
CODE_LINE = (205, 207, 210)
CODE_GUTTER = (110, 115, 122)
CODE_COLOURS = {
    "comment": (128, 132, 138), "string": (255, 237, 161), "keyword": (255, 112, 133), "flow": (255, 140, 204),
    "type": (66, 255, 194), "engine": (143, 255, 219), "function": (87, 179, 255), "define": (102, 230, 255),
    "member": (188, 224, 255), "number": (161, 255, 224), "symbol": (171, 201, 255), "text": (205, 207, 210),
}
KEYWORDS = {"func", "var", "const", "static", "and", "or", "not", "in", "extends", "class_name", "is", "as", "true",
            "false", "null", "self"}
FLOW = {"if", "elif", "else", "for", "while", "match", "return", "continue", "break", "pass"}
BUILT_IN = {"float", "int", "bool", "void"}
ENGINE = {"Vector2", "Dictionary", "Array", "String", "Rect2", "Color", "Node"}


def font(name, size):
    return ImageFont.truetype(str(FONTS / name), size)


def glowing(text, face, size, colour):
    """One word or line, with a soft glow of its own colour and a faint shadow under it so it reads over a shot."""
    f = font(face, size)
    left, top, right, bottom = f.getbbox(text)
    pad = int(size * 0.55)
    w, h = right - left + pad * 2, bottom - top + pad * 2
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).text((pad - left, pad - top), text, font=f, fill=255)
    return _glow(mask, colour, size)


def _glow(mask, colour, size):
    w, h = mask.size
    near = mask.filter(ImageFilter.GaussianBlur(size * 0.07))
    far = mask.filter(ImageFilter.GaussianBlur(size * 0.22))
    shadow = mask.filter(ImageFilter.GaussianBlur(size * 0.05))
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dark = Image.new("RGBA", (w, h), (8, 4, 2, 0))
    dark.putalpha(shadow.point(lambda v: int(v * 0.55)))
    out.alpha_composite(dark, (0, int(size * 0.04)))
    halo = Image.new("RGBA", (w, h), colour + (0,))
    halo.putalpha(far.point(lambda v: int(v * 0.55)))
    out.alpha_composite(halo)
    soft = Image.new("RGBA", (w, h), colour + (0,))
    soft.putalpha(near.point(lambda v: int(v * 0.7)))
    out.alpha_composite(soft)
    solid = Image.new("RGBA", (w, h), colour + (0,))
    solid.putalpha(mask)
    out.alpha_composite(solid)
    return out


def fitted(words, size, widest=WIDEST):
    """The largest size up to `size` at which a line of [text, face] words, a space apart, fits `widest`."""
    while size > 20:
        width = sum(font(face, size).getlength(text) for text, face, _ in words)
        width += font(SANS, size).getlength(" ") * (len(words) - 1)
        if width <= widest:
            return size
        size -= 4
    return size


def line(layers, names, words, size, middle_y):
    """Lays a line of words centred across the frame, each its own picture so each can pop in on its own word."""
    size = fitted(words, size, WIDEST if middle_y < BUTTONS_Y else BUTTONS_WIDEST)
    gap = font(SANS, size).getlength(" ")
    widths = [font(face, size).getlength(text) for text, face, _ in words]
    x = (W - (sum(widths) + gap * (len(words) - 1))) / 2.0
    for name, (text, face, colour), width in zip(names, words, widths):
        img = glowing(text, face, size, colour)
        f = font(face, size)
        left, top, _, bottom = f.getbbox(text)
        pad = int(size * 0.55)
        # Every word's capitals are centred on middle_y, so words in different faces share one baseline.
        baseline = middle_y + size * 0.36
        layers[name] = (img, (round(x + left - pad), round(baseline - f.getmetrics()[0] + top - pad)))
        x += width + gap


def scribble(points, colour, width, seed, head=True):
    """A hand-drawn stroke through the points, wobbling a little, with an arrowhead at its end when `head` is set."""
    rng = random.Random(seed)
    xs = [p[0] for p in points]
    ys = [p[1] for p in points]
    pad = 90
    x0, y0 = min(xs) - pad, min(ys) - pad
    w, h = int(max(xs) - x0 + pad), int(max(ys) - y0 + pad)
    mask = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(mask)
    path = []
    steps = 60
    phase = rng.uniform(0, math.tau)
    for i in range(steps + 1):
        u = i / steps
        p = _bezier(points, u)
        wob = math.sin(u * 9.0 + phase) * 3.0
        path.append((p[0] - x0 + wob, p[1] - y0 + wob * 0.6))
    d.line(path, fill=255, width=width, joint="curve")
    for p in (path[0], path[-1]):
        d.ellipse((p[0] - width / 2, p[1] - width / 2, p[0] + width / 2, p[1] + width / 2), fill=255)
    if head:
        end = path[-1]
        back = path[-6]
        ang = math.atan2(end[1] - back[1], end[0] - back[0])
        for side in (-1, 1):
            a = ang + math.pi + side * 0.55 + rng.uniform(-0.08, 0.08)
            tip = (end[0] + math.cos(a) * width * 4.2, end[1] + math.sin(a) * width * 4.2)
            d.line([end, tip], fill=255, width=width, joint="curve")
            d.ellipse((tip[0] - width / 2, tip[1] - width / 2, tip[0] + width / 2, tip[1] + width / 2), fill=255)
    return _glow(mask, colour, 120), (round(x0), round(y0))


def ring(centre, rx, ry, colour, width, seed):
    """A loop drawn round something by hand: a little more than once round, never quite closing on itself."""
    rng = random.Random(seed)
    pad = 90
    w, h = int(rx * 2 + pad * 2), int(ry * 2 + pad * 2)
    mask = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(mask)
    start = rng.uniform(0, math.tau)
    path = []
    for i in range(121):
        a = start + i / 120 * math.tau * 1.15
        grow = 1.0 + 0.08 * i / 120
        path.append((w / 2 + math.cos(a) * rx * grow, h / 2 + math.sin(a) * ry * grow + math.sin(a * 3) * 4))
    d.line(path, fill=255, width=width, joint="curve")
    return _glow(mask, colour, 120), (round(centre[0] - w / 2), round(centre[1] - h / 2))


def _bezier(points, u):
    pts = list(points)
    while len(pts) > 1:
        pts = [(a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u) for a, b in zip(pts, pts[1:])]
    return pts[0]


def code_panel(path, first, last, size=30):
    """Lines of a game script as Godot's script editor shows them: its tab bar, and the code under it to scroll."""
    lines = (ROOT / path).read_text(encoding="utf-8").splitlines()[first - 1:last]
    mono = font("consola.ttf", size)
    step = int(size * 1.45)
    width = 1000
    gutter = int(mono.getlength("0000")) + 34
    body = Image.new("RGB", (width, step * len(lines) + step), CODE_BG)
    d = ImageDraw.Draw(body)
    d.rectangle((0, 0, gutter - 14, body.height), fill=(33, 38, 46))
    for n, text in enumerate(lines):
        y = step // 2 + n * step
        number = str(first + n)
        d.text((gutter - 26 - mono.getlength(number), y), number, font=mono, fill=CODE_GUTTER)
        x = gutter
        indent = len(text) - len(text.lstrip("\t"))
        for k in range(indent):
            gx = x + k * mono.getlength("    ") + 4
            d.line((gx, y - 6, gx, y + step - 6), fill=(48, 54, 63), width=2)
        x += indent * mono.getlength("    ")
        for kind, token in _tokens(text.lstrip("\t")):
            d.text((x, y), token, font=mono, fill=CODE_COLOURS[kind])
            x += mono.getlength(token)
    bar = Image.new("RGB", (width, 64), CODE_BAR)
    b = ImageDraw.Draw(bar)
    ui = font("segoeui.ttf", 28)
    name = Path(path).name
    tab = int(ui.getlength(name)) + 64
    b.rectangle((0, 0, tab, 64), fill=CODE_BG)
    b.rectangle((0, 0, tab, 3), fill=(87, 179, 255))
    b.text((32, 14), name, font=ui, fill=(225, 228, 232))
    return bar, body


def _tokens(text):
    """Splits a line of GDScript into [colour, text] pieces, as Godot's highlighter would colour them."""
    out = []
    i = 0
    after_func = False
    while i < len(text):
        c = text[i]
        if c == "#":
            out.append(("comment", text[i:]))
            break
        if c == '"':
            j = text.index('"', i + 1) + 1 if '"' in text[i + 1:] else len(text)
            out.append(("string", text[i:j]))
            i = j
            continue
        m = re.match(r"[A-Za-z_][A-Za-z_0-9]*", text[i:])
        if m:
            word = m.group(0)
            rest = text[i + len(word):]
            if after_func:
                kind = "define"
                after_func = False
            elif word in FLOW:
                kind = "flow"
            elif word in KEYWORDS:
                kind = "keyword"
                after_func = word == "func"
            elif word in BUILT_IN:
                kind = "type"
            elif word in ENGINE or word[0].isupper():
                kind = "engine"
            elif rest.startswith("("):
                kind = "function"
            elif i > 0 and text[i - 1] == ".":
                kind = "member"
            else:
                kind = "text"
            out.append((kind, word))
            i += len(word)
            continue
        m = re.match(r"\d+(\.\d+)?", text[i:])
        if m:
            out.append(("number", m.group(0)))
            i += len(m.group(0))
            continue
        out.append(("symbol" if c in "=+-*/<>!:.,()[]{}%&|" else "text", c))
        i += 1
    return out


def aaa(out):
    """The AAA short's cards: the opening's words, the counter, the code, the arrows and the end card."""
    out.mkdir(parents=True, exist_ok=True)
    layers = {}
    line(layers, ["this"], [("THIS", SANS, WHITE)], 250, 700)
    line(layers, ["day1"], [("DAY 1", SERIF, RED)], 330, 1000)
    line(layers, ["roman"], [("ROMAN", SANS, WHITE)], 230, 640)
    line(layers, ["army"], [("ARMY", SERIF_ITALIC, RED)], 320, 905)
    line(layers, ["game"], [("GAME.", SANS, WHITE)], 230, 1170)
    line(layers, ["either"], [("EITHER", SANS, WHITE)], 220, 820)
    line(layers, ["way"], [("WAY", SANS, WHITE)], 280, 1070)
    line(layers, ["just", "like", "a"], [("JUST", SANS, WHITE), ("LIKE", SANS, WHITE), ("A", SANS, WHITE)], 150, 760)
    line(layers, ["pro"], [("PRO", SERIF_ITALIC, RED)], 400, 1040)
    line(layers, ["to", "make"], [("TO", SANS, WHITE), ("MAKE", SANS, WHITE)], 210, 600)
    line(layers, ["interesting"], [("INTERESTING", SANS, WHITE)], 200, 790)
    line(layers, ["ideas"], [("IDEAS", SANS, RED)], 300, 1010)
    line(layers, ["handle", "handle_red"], [("@SLOWSUNDAY", SANS, WHITE), ("GAMES", SANS, RED)], 120, 640)
    # The two halves of the handle are one word, so the second is set flush against the first.
    first, at = layers["handle"]
    second, at2 = layers["handle_red"]
    gap = font(SANS, fitted([("@SLOWSUNDAY", SANS, WHITE), ("GAMES", SANS, RED)], 120)).getlength(" ")
    layers["handle"] = (first, (round(at[0] + gap / 2), at[1]))
    layers["handle_red"] = (second, (round(at2[0] - gap / 2), at2[1]))
    line(layers, ["follow"], [("FOLLOW FOR", SANS, WHITE)], 150, 900)
    line(layers, ["more"], [("MORE!", SANS, RED)], 280, 1130)
    line(layers, ["counter_label"], [("BARBARIANS", SANS, WHITE)], 96, 330)
    layers["ideas_arrow_1"] = scribble([(120, 420), (90, 560), (210, 680)], WHITE, 14, 1)
    layers["ideas_arrow_2"] = scribble([(960, 1440), (1000, 1270), (900, 1140)], RED, 14, 2)
    layers["ideas_arrow_3"] = scribble([(190, 1450), (140, 1290), (240, 1140)], WHITE, 14, 3)
    # The end card's arrow ends where YouTube puts the channel's Subscribe button, at the bottom left of a short.
    layers["follow_arrow"] = scribble([(820, 1260), (760, 1440), (520, 1500)], WHITE, 16, 5)
    # Germania's place in the middle of the frame once the map has zoomed to it.
    layers["germania_ring"] = ring((W / 2, 900), 190, 150, RED, 14, 6)
    counts = sorted({0, 1100} | {min(1100, round(1100 * (k / 54) ** 1.1 + (k * 37) % 23)) for k in range(55)})
    for value in counts:
        line(layers, [f"count_{value}"], [(f"{value:,}", SANS, WHITE)], 230, 540)
    for name, (img, at) in layers.items():
        img.save(out / f"{name}.png")
    bar, body = code_panel("game/scripts/legion.gd", 200, 246)
    bar.save(out / "code_march_bar.png")
    body.save(out / "code_march.png")
    bar, body = code_panel("game/scripts/legion.gd", 483, 523)
    bar.save(out / "code_fight_bar.png")
    body.save(out / "code_fight.png")
    manifest = {"layers": {name: list(at) for name, (_, at) in layers.items()}, "counts": counts}
    (out / "cards.json").write_text(json.dumps(manifest, indent=1))


if __name__ == "__main__":
    import sys
    aaa(Path(sys.argv[1]))
