"""Make the chat legion short: a vertical short that sells the Twitch chat legion to streamers and their viewers.
The commander stands alone in Germania, a hundred made-up chat names join the legion one by one, the great horde
closes round them, and the end card asks chat to type !join.

Usage:
  python tools/trailer/make_chat_legion.py           records the shots if they are not recorded yet, then renders the short
  python tools/trailer/make_chat_legion.py shot      records the shots again
  python tools/trailer/make_chat_legion.py render    renders from the shots already recorded
  python tools/trailer/make_chat_legion.py render 9  renders a preview from 9 seconds in, into recordings/content/

The shots are one staging by game/tools/trailer/chat_legion_shot.gd on top of shots.gd, recorded twice, close and wide,
in the shorts' 360 by 640 view into marketing/recordings/content/short_shots/chat_legion/ and chat_legion_wide/, beside
the shorts' own end card shot, which this short shares.
The edit is game/tools/trailer/chat_legion.gd, the shorts' edit with this short's cut. The short goes to
marketing/recordings/videos/ads/short_chat_legion/ as an .mp4 at the shorts' loudness, beside its thumbnail.
"""
import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_trailer import (FFMPEG, FPS, GODOT, LOOK, ROOT, SHORT_DIR, SHORT_LUFS, SHORT_RATE, TALL, TALL_VIEW, VIDEOS, WORK,
                          loudness, record_short)

NAME = "chat_legion"
SECONDS = 18
# The same staging twice: close in, the field drawn twice as large, while the names join, and wide for the horde.
FLAGS = [*LOOK, f"--trailer-shot={NAME}", "--livery=2,2", "--fixed", "--text-size=2"]
SHOTS = {NAME: ["--zoom=2", "--aim=0,-30"], f"{NAME}_wide": ["--aim=0,-45"]}
OUT_DIR = VIDEOS / "ads" / f"short_{NAME}"
THUMB_AT = 9.0
# A window as tall as the short is shrunk to fit the screen, which widens the view and crops what is recorded, so Godot
# runs in a window half the short's size and draws at the full size inside it.
WINDOW = (TALL[0] // 2, TALL[1] // 2)


def godot(args, view):
    """Runs Godot in a window of WINDOW's size, drawing the view given and recording it at that size."""
    override = ROOT / "game" / "override.cfg"
    if override.exists():
        sys.exit(f"{override} already exists; move it aside first")
    override.write_text(f"[display]\n\nwindow/size/window_width_override={WINDOW[0]}\nwindow/size/window_height_override={WINDOW[1]}\n"
                        f"window/size/viewport_width={view[0]}\nwindow/size/viewport_height={view[1]}\n\n"
                        "[editor]\n\nmovie_writer/mjpeg_quality=0.95\n")
    try:
        subprocess.run([str(GODOT), "--path", str(ROOT / "game"), *args], check=True)
    finally:
        override.unlink()


def record():
    for shot, flags in SHOTS.items():
        folder = SHORT_DIR / shot
        if folder.exists():
            shutil.rmtree(folder)
        folder.mkdir(parents=True)
        godot(["--write-movie", str(folder / "f.png"), "--fixed-fps", str(FPS), "--quit-after", str(SECONDS * FPS),
               "res://tools/trailer/chat_legion_shot.tscn", "--", *FLAGS, *flags], TALL_VIEW)


def render(start=0.0):
    avi = WORK / "preview.avi" if start else OUT_DIR / f"short_{NAME}.avi"
    avi.parent.mkdir(parents=True, exist_ok=True)
    godot(["--write-movie", str(avi), "--fixed-fps", str(FPS), "--quit-after", str(200 * FPS),
           "res://tools/trailer/chat_legion.tscn", "--", "--no-save", f"--shots={SHORT_DIR}", f"--from={start}"],
          TALL)
    if start:
        print(f"ready: {avi}")
        return
    mp4 = avi.with_suffix(".mp4")
    # One steady change of volume brings the short to the other shorts' loudness without touching its dynamics, and the
    # last frame is dropped, since the movie writer keeps a copy of it as Godot quits.
    frames = frame_count(avi) - 1
    gain = SHORT_LUFS - loudness(avi)[0]
    subprocess.run([str(FFMPEG), "-y", "-loglevel", "error", "-i", str(avi), "-c:v", "libx264", "-preset", "slow",
                    "-crf", "16", "-maxrate", SHORT_RATE, "-bufsize", SHORT_RATE, "-frames:v", str(frames),
                    "-t", f"{frames / FPS:.4f}", "-pix_fmt", "yuv420p", "-af", f"volume={gain:.2f}dB", "-ar", "48000",
                    "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", str(mp4)], check=True)
    subprocess.run([str(FFMPEG), "-y", "-loglevel", "error", "-ss", str(THUMB_AT), "-i", str(avi), "-frames:v", "1",
                    str(OUT_DIR / "thumbnail.png")], check=True)
    avi.unlink()
    print(f"ready: {mp4}")


def frame_count(media):
    """How many frames a video holds, as ffprobe counts them."""
    probe = FFMPEG.with_name(FFMPEG.name.replace("ffmpeg", "ffprobe"))
    run = subprocess.run([str(probe), "-v", "error", "-select_streams", "v:0", "-count_packets", "-show_entries",
                          "stream=nb_read_packets", "-of", "csv=p=0", str(media)], capture_output=True, text=True, check=True)
    return int(run.stdout.strip())


def main():
    args = sys.argv[1:]
    if args[:1] == ["shot"]:
        record()
        return
    if args[:1] != ["render"]:
        if not all((SHORT_DIR / shot / "f.wav").exists() for shot in SHOTS):
            record()
        if not (SHORT_DIR / "endcard" / "f.wav").exists():
            record_short("endcard")
    render(float(args[1]) if args[:1] == ["render"] and len(args) > 1 else 0.0)


if __name__ == "__main__":
    main()
