"""Make the phone app stores' pictures: the Google Play icon, feature graphic and phone and tablet screenshots, and the
App Store icon and iPhone and iPad screenshots, all from the game's own renders.

Each screenshot is the game run in a window of the store's size with the phone's interface and touch controls
(--phone, through tools/phone/phone_scene.gd), so it lays out its buttons, text and insets as that screen gets them.
The game draws 640x360 game pixels widened or deepened to the window's shape, and the picture is that view enlarged a
whole number of times with no smoothing. A 16:9 store size is exactly 3 or 4 times the view. Apple's iPhone and iPad
sizes are not a whole number of times theirs, so the view is enlarged by the next whole number, 4 on the iPhone and 5
on the iPad, and trimmed evenly to the size, with the interface held in from the trimmed edges (--phone-insets) as far
as the game keeps it from a phone's rounded corners. The feature graphic is a battle rendered with no interface
(tools/steam/store_scene.gd) enlarged twice, with the logo at the same pixel size. The icons are the game's own icon,
game/icon.png, with its rounded corners filled, enlarged twice and four times, since both stores round the corners
themselves.

Google Play's screenshots each carry a caption that says what the picture shows, in the game's own pixel font (Silkscreen
at three times its size, as large as a phone's large text is twice it) on a band of the game's parchment across the top,
drawn on the game pixels before they are enlarged, so it stays as crisp as the scene. The game is told the top of the
screen is cut away (--phone-insets), so its interface keeps clear of the band as it keeps clear of a camera, and the
band covers only the field. contact_sheet.png beside them shows the eight phone pictures at a quarter size, about as the
store lists them, to check every caption still reads there.

The game lays out a fresh field for every run unless it is given a seed, and barbarians walk about, so look at every
picture afterwards. With --renders=DIR the game's renders are kept in DIR, and any already there are used again instead
of being made afresh, so a scene that came out well can be kept while the others are redone.

Usage: python tools/phone/make_store_art.py [icons] [feature] [screenshots | play | apple] [SCENE ...] [--renders=DIR]
"play" and "apple" take only Google Play's or only the App Store's screenshots. Naming scenes (such as
raise_the_testudo) takes only those again, in every folder that lists them.
Everything rendered goes into a temporary folder that is removed afterwards (or DIR); only the finished pictures are
written, to store/google_play/ and store/app_store/ (see README.txt in each for which file goes where).
"""
import ctypes
import hashlib
import math
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
PLAY = ROOT / "store" / "google_play"
APPLE = ROOT / "store" / "app_store"
GODOT = (Path.home() / "AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe"
         / "Godot_v4.7.2-stable_win64_console.exe")
PHONE_SCENE = Path(__file__).with_name("phone_scene.gd")
STORE_SCENE = ROOT / "tools" / "steam" / "store_scene.gd"
ICON = ROOT / "game" / "icon.png"
LOGO = ROOT / "game" / "assets" / "logo.png"
FONT = ROOT / "game" / "assets" / "fonts" / "Silkscreen-Regular.ttf"
sys.path.insert(0, str(ROOT / "tools" / "art"))
import make_icon  # noqa: E402

# Drills that keep the autoplay legion alive long enough to show a late run; every one is in the game.
HARDY = "lorica:9,rations:9,veterans:9,reserves:9,shield_wall:9"
# The newer recruits beside the legionaries and archers, so every screenshot shows a mixed legion.
MEN = "archer:3,cavalry:2,ballista:2,centurion:1,standard_bearer:1,medicus:1"
# Thirteen minutes into a run, a legion of a hundred in gold behind its stakes, with the horde all round it.
LATE = ["--autoplay", "--skip=780", f"--give={HARDY},{MEN},pilum:3,fire_arrows:3"]
# Eighty seconds into a province, a legion of about twenty with an elite or the chieftain brought beside it.
EARLY = ["--autoplay", "--skip=80", f"--give={HARDY},{MEN}"]
# The objectives taken already, as a player who has been about the field has them, so their badges keep off the battle.
TAKEN = "--objectives-done"
# name: the game's flags. --thumb holds a thumb on the stick, as a player steering the legion would; it is shown in a
# few pictures only, so the others keep the whole field clear. Each run is laid out from its --seed, so a picture that came out crowded or empty is
# taken again with another seed or second.
SCENES = {
    "a_hundred_men": [*LATE, "--province=gaul", "--seed=7", TAKEN, "--thumb", "--at=30"],
    # The autoplay raises the testudo five seconds into every twenty, so the berserker is brought just before second 85
    # and the picture taken with the shields up while his red ring is still down.
    "raise_the_testudo": ["--autoplay", "--skip=84.4", f"--give={HARDY},{MEN}", "--men=30", "--seed=7", TAKEN,
                          "--boss=berserker", "--boss-act=whirl", "--at=0.8"],
    "boudicas_chariot": [*EARLY, "--province=britannia", "--seed=7", TAKEN, "--boss=warrior_queen", "--boss-act=drive",
                         "--at=1.0"],
    # The elephant is brought on the left, clear of the buttons, and low enough that his name stays below the top bar.
    "the_war_elephant": [*EARLY, "--province=parthia", "--seed=7", TAKEN, "--boss=war_elephant", "--boss-act=trample",
                         "--boss-shift=-400,70", "--at=0.4"],
    "the_falx_band_charges": [*EARLY, "--province=dacia", "--seed=3", "--men=20", TAKEN, "--boss=falx_band",
                              "--boss-act=onrush", "--at=0.5"],
    "a_bridge_over_the_ravine": [*EARLY, "--province=hispania", "--seed=7", TAKEN, "--go-to=bridge", "--thumb", "--at=3"],
    # The fire is taken once it has spread and the king's warning has gone, so the burning steppe fills the picture.
    "the_steppe_on_fire": ["--autoplay", "--skip=80", f"--give={HARDY},archer:3,cavalry:10,ballista:1,centurion:1,"
                           "standard_bearer:1", "--province=sarmatia", "--seed=9", "--commander=cavalry_prefect", TAKEN,
                           "--boss=rasparaganus", "--boss-act=fire", "--at=4.5"],
    "a_level_up": ["--autoplay", "--skip=360", f"--give={HARDY},{MEN}", "--province=aegyptus", "--seed=7", TAKEN,
                   "--hold-choice", "--at=3"],
    "the_campaign_map": ["--screen=map", "--at=2"],
}
# The App Store's screenshots lead with the legion of a hundred, the war elephant and Boudica's chariot.
PHONE = ["a_hundred_men", "the_war_elephant", "boudicas_chariot", "the_steppe_on_fire", "raise_the_testudo",
         "a_bridge_over_the_ravine", "the_falx_band_charges"]
# Google Play's eight screenshots in upload order, each with its caption. A stranger scrolling the store sees the first
# three first, so they say what the game is: a legion steered through the horde, the level-ups that grow it and the
# elites it meets; then the testudo, the gods, the bridges, a king's attack and the eight provinces. Together they
# visit all eight provinces.
PLAY_SHOTS = [
    ("lead_the_legion", "Lead a legion against the horde"),
    ("every_level", "Every level adds men or weapons"),
    ("war_elephants", "Face war elephants and warlords"),
    ("the_testudo", "Lock shields in the testudo"),
    ("the_gods", "Call down the gods of Rome"),
    ("bridge_the_ravines", "Fell trees to bridge ravines"),
    ("the_steppe_fire", "Survive the king's steppe fire"),
    ("eight_provinces", "Eight provinces, each with a ruler"),
]
CAPTIONS = dict(PLAY_SHOTS)
PLAY_ORDER = [name for name, _ in PLAY_SHOTS]
# The scenes of Google Play's screenshots, staged for the band their caption takes across the top.
PLAY_SCENES = {
    "lead_the_legion": SCENES["a_hundred_men"],
    # This seed offers three arms whose names fit their cards at the store's size.
    "every_level": ["--autoplay", "--skip=240", f"--give={HARDY},{MEN}", "--province=aegyptus", "--seed=3", TAKEN,
                    "--hold-choice", "--at=3"],
    "war_elephants": [*EARLY, "--province=parthia", "--seed=7", TAKEN, "--boss=war_elephant", "--boss-act=trample",
                      "--boss-shift=-90,40", "--at=0.4"],
    "the_testudo": SCENES["raise_the_testudo"],
    # Jupiter's storm outlasts his name across the screen, so the picture is taken once the name has gone. Marching
    # west keeps the legion's ranks below the caption.
    "the_gods": ["--autoplay", "--skip=300", f"--give={HARDY},{MEN}", "--province=dacia", "--seed=7", TAKEN,
                 "--god=jupiter", "--god-at=1", "--march=-1,0", "--at=3.55"],
    "bridge_the_ravines": SCENES["a_bridge_over_the_ravine"],
    # The legion stands still and the fire is turned so its burning band crosses the view below the caption.
    "the_steppe_fire": [*SCENES["the_steppe_on_fire"][:-1], "--march=0,0", "--fire-dir=0.8,-0.6", "--at=5.3"],
    # The queen is brought below the legion's right, where her chariot keeps clear of the corner's numbers and buttons.
    "eight_provinces": [*EARLY, "--province=britannia", "--seed=7", TAKEN, "--boss=warrior_queen", "--boss-act=drive",
                        "--boss-shift=-40,70", "--at=1.0"],
}
# How many game pixels the caption's band takes at the top of a Google Play screenshot, the size its words are drawn at
# (Silkscreen's 8 px three times over), and the game's own colours for it (Ui.INK, Ui.PARCH and Ui.PARCH_DARK).
BAND = 36
CAPTION_PX = 24
INK = (41, 26, 20)
PARCH = (245, 230, 194)
PARCH_DARK = (209, 179, 133)
# folder: (the store's size, the scenes in upload order, flags per scene laid over its own, whether it is captioned).
# Google Play takes eight pictures for each tablet size, so both take the phone's eight in its order. Apple's sizes trim
# the view's edges, which would cut the map's names at the top on the iPhone, and both the map's panel and the
# level-up's list of arms at the sides on the iPad, so neither is taken there; the iPhone takes the level-up, whose
# cards keep inside the trimmed edges at its large text.
SETS = {
    PLAY / "phone_screenshots": ((1920, 1080), PLAY_ORDER, {}, True),
    PLAY / "tablet_7_inch_screenshots": ((1920, 1080), PLAY_ORDER, {}, True),
    PLAY / "tablet_10_inch_screenshots": ((2560, 1440), PLAY_ORDER, {}, True),
    APPLE / "iphone_6.9_inch_screenshots": ((2868, 1320), [*PHONE, "a_level_up"], {}, False),
    # The iPad's trimmed sides would cut the elephant in half, so he is brought a little nearer the legion.
    APPLE / "ipad_13_inch_screenshots": ((2752, 2064), PHONE, {"the_war_elephant": ["--boss-shift=-340,80"]}, False),
}
# The feature graphic: a window whose view is 640x360, the flags of the trailer's opening shot (a legion in gold and
# purple ringed by the horde), the second it is taken at, and the crop's centre in game pixels, which sets the legion
# below the logo.
FEATURE = ((1280, 720), ["--autoplay", "--seed=7", "--trailer-shot=hook", f"--give={HARDY},{MEN}", "--men=80",
                         "--livery=2,2", "--march=0.5,0.15"], 5.5, (320, 150))
# How far the logo's top sits below the feature graphic's top edge, in game pixels.
LOGO_TOP = 8


def view_of(window):
    """The view the game draws in a window: 640x360 widened or deepened to its shape (Display.base_size())."""
    aspect = window[0] / window[1]
    if abs(aspect - 640 / 360) < 1e-6:
        return 640, 360
    if aspect > 640 / 360:
        return math.floor(360 * aspect), 360
    return 640, math.floor(640 / aspect)


def layout(size):
    """The view for a store size, the whole number it is enlarged by, and the game pixels trimmed from each side."""
    view = view_of(size)
    scale = max(-(-size[0] // view[0]), -(-size[1] // view[1]))
    return view, scale, ((view[0] * scale - size[0]) / 2 / scale, (view[1] * scale - size[1]) / 2 / scale)


def insets_flag(size):
    """--phone-insets that keep the interface inside the trimmed picture, as far in from its edges as the game keeps it
    from a phone's rounded corners (Touch.insets_for)."""
    view, scale, trim = layout(size)
    if trim == (0, 0):
        return []
    window_scale = size[1] / view[1]
    corner = math.ceil(math.ceil(min(size) * 0.035) / window_scale)
    x, y = (math.floor((math.ceil(t) + corner) * window_scale) for t in trim)
    return [f"--phone-insets={x},{y},{x},{y}"]


def window_for(size, captioned):
    """The window a scene is rendered in. A captioned picture is rendered at three screen pixels to the game pixel
    whatever its size, so the phone and both tablets share one render of the same view and show the same moment."""
    if not captioned:
        return size
    view, _, _ = layout(size)
    return view[0] * 3, view[1] * 3


def band_flag(window):
    """--phone-insets that hold the interface below the caption's band, as far below it as the game keeps it from a
    phone's rounded corner (Touch.insets_for)."""
    view, scale, _ = layout(window)
    corner = math.ceil(math.ceil(min(window) * 0.035) / scale)
    return [f"--phone-insets=0,{(corner + BAND) * scale},0,0"]


def godot(window, flags, script):
    return subprocess.run([str(GODOT), "--path", str(ROOT / "game"), "--fixed-fps", "60", "--audio-driver", "Dummy",
                           "--resolution", f"{window[0]}x{window[1]}", "--script", str(script), "--", *flags],
                          capture_output=True, timeout=600)


def flags_for(name, size, extra, captioned):
    """The game's flags for a scene at a store size: the phone, the insets, the scene's own and the set's laid over them."""
    keys = {f.split("=")[0] for f in extra}
    own = PLAY_SCENES[name] if captioned else SCENES[name]
    insets = band_flag(window_for(size, captioned)) if captioned else insets_flag(size)
    return ["--no-save", "--phone", *insets, *[f for f in own if f.split("=")[0] not in keys], *extra]


def render(tmp, name, size, flags):
    """The game's own view of a scene, as a phone of the store's size shows it. A kept render is used again only when it
    was taken with the same flags."""
    view, _, _ = layout(size)
    stamp = hashlib.sha1(" ".join(flags).encode()).hexdigest()[:8]
    path = tmp / f"{name}_{view[0]}x{view[1]}_{stamp}.png"
    if path.exists():
        print("kept", path.name)
        return path
    godot(size, [*flags, f"--shot={path}"], PHONE_SCENE)
    if not path.exists():
        sys.exit(f"the game did not render {name}")
    print("rendered", path.name)
    return path


def enlarge(img, scale):
    return img.resize((img.width * scale, img.height * scale), Image.NEAREST)


def caption(shot, words):
    """The caption on a band of parchment across the top of the view, in game pixels: the game's panel (Ui.panel) run
    edge to edge, its ink rule along the foot, and the words in ink in the middle."""
    draw = ImageDraw.Draw(shot)
    draw.fontmode = "1"
    draw.rectangle((0, 0, shot.width - 1, BAND - 2), fill=PARCH)
    draw.rectangle((0, BAND - 1, shot.width - 1, BAND - 1), fill=INK)
    draw.rectangle((2, 2, shot.width - 3, BAND - 4), outline=PARCH_DARK)
    font = ImageFont.truetype(str(FONT), CAPTION_PX)
    left, top, right, bottom = draw.textbbox((0, 0), words, font=font)
    # The capitals' height sets the middle, so a comma's tail does not lift a caption that has one.
    cap = draw.textbbox((0, 0), "H", font=font)
    if right - left > shot.width - 24:
        sys.exit(f"the caption {words!r} is wider than the picture")
    x = (shot.width - (right - left)) // 2 - left
    y = (BAND - 1 - (cap[3] - cap[1])) // 2 - cap[1]
    draw.text((x, y), words, font=font, fill=INK)
    return shot


def picture(render_path, size, words=""):
    """The view enlarged a whole number of times and trimmed evenly to the store's size, with no alpha, and its caption
    drawn first when it has one. The trim starts on a game pixel's edge, so where the size is not a whole number of game
    pixels only the right and bottom edges cut one."""
    view, scale, trim = layout(size)
    shot = Image.open(render_path).convert("RGB")
    if shot.size != view:
        sys.exit(f"{render_path.name} is {shot.size}, not the {view} a {size} screen draws")
    if words:
        shot = caption(shot, words)
    left, top = (math.floor(t) * scale for t in trim)
    return enlarge(shot, scale).crop((left, top, left + size[0], top + size[1]))


def contact_sheet(folder):
    """The eight phone pictures at a quarter size in two rows of four, about as small as the store lists them."""
    shots = [Image.open(f).convert("RGB") for f in sorted(folder.glob("*.png"))]
    if not shots:
        return
    w, h = shots[0].width // 4, shots[0].height // 4
    gap = 12
    sheet = Image.new("RGB", (4 * w + 5 * gap, 2 * h + 3 * gap), (255, 255, 255))
    for i, shot in enumerate(shots[:8]):
        sheet.paste(shot.resize((w, h), Image.LANCZOS), (gap + (i % 4) * (w + gap), gap + (i // 4) * (h + gap)))
    sheet.save(PLAY / "contact_sheet.png")
    print("made contact_sheet.png")


def screenshots(tmp, only, stores):
    sets = {folder: entry for folder, entry in SETS.items() if folder.parent in stores}
    jobs = {}
    for folder, (size, names, extra, captioned) in sets.items():
        for name in names:
            if not only or name in only:
                view, _, _ = layout(size)
                flags = flags_for(name, size, extra.get(name, []), captioned)
                # Sizes that draw the same view with the same flags share one render.
                jobs.setdefault((name, view, tuple(flags)), (name, window_for(size, captioned), flags))
    with ThreadPoolExecutor(3) as pool:
        paths = dict(zip(jobs, pool.map(lambda job: render(tmp, *job), jobs.values())))
    for folder, (size, names, extra, captioned) in sets.items():
        folder.mkdir(parents=True, exist_ok=True)
        if not only:
            for old in folder.glob("*.png"):
                old.unlink()
        for k, name in enumerate(names, 1):
            if only and name not in only:
                continue
            view, _, _ = layout(size)
            path = paths[(name, view, tuple(flags_for(name, size, extra.get(name, []), captioned)))]
            picture(path, size, CAPTIONS[name] if captioned else "").save(folder / f"{k:02d}_{name}.png")
        print("laid out", folder.relative_to(ROOT))
    if PLAY in stores:
        contact_sheet(PLAY / "phone_screenshots")


def logo():
    pic = Image.open(LOGO).convert("RGBA")
    return pic.crop(pic.getbbox())


def shadow_under(base, mark, at):
    """Darkens the scene in a soft patch under the logo, so the gold letters stand clear of the crowd."""
    mask = Image.new("L", base.size, 0)
    pad = 6
    ImageDraw.Draw(mask).rounded_rectangle((at[0] - pad, at[1] - pad, at[0] + mark.width + pad, at[1] + mark.height + pad),
                                           radius=18, fill=150)
    mask = mask.filter(ImageFilter.GaussianBlur(9))
    dark = Image.new("RGBA", base.size, (16, 10, 6, 255))
    return Image.composite(dark, base, mask)


def feature_graphic(tmp):
    """A legion in gold ringed by a horde, 1024x500 at two screen pixels to the game pixel, with the logo over it."""
    window, flags, at, centre = FEATURE
    path = tmp / f"feature_scene_{hashlib.sha1(' '.join(flags).encode()).hexdigest()[:8]}.png"
    if not path.exists():
        godot(window, [*flags, f"--store-shot={path}", f"--store-at={at}"], STORE_SCENE)
        if not path.exists():
            sys.exit("the game did not render the feature graphic's scene")
        print("rendered", path.name)
    scene = Image.open(path).convert("RGBA")
    w, h = 512, 250
    left = min(max(0, centre[0] - w // 2), scene.width - w)
    top = min(max(0, centre[1] - h // 2), scene.height - h)
    base = scene.crop((left, top, left + w, top + h))
    mark = logo()
    at = ((w - mark.width) // 2, LOGO_TOP)
    base = shadow_under(base, mark, at)
    base.alpha_composite(mark, at)
    enlarge(base, 2).convert("RGB").save(PLAY / "feature_graphic_1024x500.png")
    print("made feature_graphic_1024x500.png")


def icons():
    # The stores take a square and round its corners themselves, so the icon's own rounded corners are filled.
    icon = Image.new("RGBA", (256, 256), make_icon.DARK)
    icon.alpha_composite(Image.open(ICON).convert("RGBA"))
    # Google asks for a 32-bit PNG and Apple refuses any alpha channel, even a fully opaque one.
    enlarge(icon, 2).save(PLAY / "icon_512.png")
    enlarge(icon.convert("RGB"), 4).save(APPLE / "icon_1024.png")
    print("made icon_512.png and icon_1024.png")


PARTS = ("icons", "feature", "screenshots", "play", "apple")


def main():
    which = [a for a in sys.argv[1:] if not a.startswith("--")]
    kept = [a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith("--renders=")]
    only = [a for a in which if a in SCENES or a in PLAY_SCENES]
    unknown = [a for a in which if a not in SCENES and a not in PLAY_SCENES and a not in PARTS]
    if unknown:
        sys.exit(f"no such part or scene: {', '.join(unknown)}")
    parts = [a for a in which if a in PARTS] or (["screenshots"] if only else ["icons", "feature", "screenshots"])
    stores = {"play": [PLAY], "apple": [APPLE]}
    stores = [s for part in parts for s in stores.get(part, [PLAY, APPLE] if part == "screenshots" else [])]
    if sys.platform == "win32":
        # A pointer resting over a game window would light up a button, so it waits in the desktop's top corner.
        user32 = ctypes.windll.user32
        user32.SetCursorPos(user32.GetSystemMetrics(76), user32.GetSystemMetrics(77))
    PLAY.mkdir(parents=True, exist_ok=True)
    APPLE.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as folder:
        tmp = Path(kept[0]) if kept else Path(folder)
        tmp.mkdir(parents=True, exist_ok=True)
        if "icons" in parts:
            icons()
        if "feature" in parts:
            feature_graphic(tmp)
        if stores:
            screenshots(tmp, only, stores)
    print("laid out", PLAY.relative_to(ROOT), "and", APPLE.relative_to(ROOT))


if __name__ == "__main__":
    main()
