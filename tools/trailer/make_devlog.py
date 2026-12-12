"""Make a narrated dev log short for YouTube Shorts, Reels and TikTok: the narration is spoken by ElevenLabs, the field
shots are recorded in movie mode in the shorts' tall view, staged on the narrator's words by
game/tools/trailer/devlog_acts.gd, and game/tools/trailer/devlog.gd cuts them together with captions that follow the words.

Usage:
  python tools/trailer/make_devlog.py day_1          voices and records whatever is missing, then renders
  python tools/trailer/make_devlog.py day_1 voice    speaks the narration again
  python tools/trailer/make_devlog.py day_1 shots    records the shots again
  python tools/trailer/make_devlog.py day_1 render   renders from the voice and shots already made

The narration needs ELEVENLABS_API_KEY in the environment. Each episode renders twice into its own folder in
marketing/recordings/videos/dev_logs/: with the game's music, and with no music for posting under a trending sound,
beside its cover, title and description.
"""
import base64
import json
import os
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_trailer as trailer  # noqa: E402

VOICE_ID = "iP95p4xoKVk53GoZ742B"
MODEL = "eleven_v4"
VOICE_LUFS = -22.0
DEV_LOGS = trailer.VIDEOS / "dev_logs"
LINK = "https://slowsundaygames.com/legionus-maximus/"
LOOK = ["--autoplay", "--no-save", "--seed=7", "--livery=0,0"]
# Each shot is staged on the narrator's words, so it is recorded again whenever the narration is.
SHOTS = {
    "dev_day1": (30, [*LOOK, "--trailer-shot=dev_day1", "--province=germania"]),
    "dev_testudo": (26, [*LOOK, "--trailer-shot=dev_testudo", "--province=gaul", "--give=legionary:19"]),
    "dev_socks": (30, [*LOOK, "--trailer-shot=dev_socks", "--province=britannia", "--give=legionary:11"]),
    "dev_pig": (26, [*LOOK, "--trailer-shot=dev_pig", "--province=parthia", "--give=legionary:15"]),
    "dev_seashells": (28, [*LOOK, "--trailer-shot=dev_seashells", "--province=parthia", "--give=legionary:15"]),
}
EPISODES = {
    "day_1": {
        "folder": "dev_day_1",
        # Each take is spoken in one go, so its sentences keep their natural rhythm; the edit cuts between takes.
        "takes": [
            "Day 1 of making a Roman legion game. Here's everything I have so far... Today I added grass. Some trees. "
            "One Roman. And one barbarian. Then I read that Roman soldiers built a whole fort every night. Every single "
            "night.",
            "So now he builds a fort. The barbarian waits outside. Politely.",
            "Follow for day 2.",
        ],
        "shot": "dev_day1",
        "cover_at": 21.0,
        "title": "Day 1 of making a Roman legion game",
        "description": "Roman soldiers on the march really did dig and wall a whole fortified camp every single night. "
                       "Legionus Maximus is a Roman legion game, out now and free to try at slowsundaygames.com. "
                       "Follow for day 2.",
    },
    "testudo": {
        "folder": "dev_day_2",
        "takes": [
            "Day 2 of making a Roman legion game. Today I added the testudo. Your men lock their shields together, "
            "like a tortoise. Then I read a Roman historian who wrote it was so strong, you could drive horses and "
            "carts across the top. So I checked.",
            "He was right.",
            "Follow for day 3.",
        ],
        "shot": "dev_testudo",
        "cover_at": 17.5,
        "title": "Day 2 of making a Roman legion game",
        "description": "The historian Cassius Dio wrote that the testudo was so strong that horses and carts could be "
                       "driven across it. Legionus Maximus is a Roman legion game, out now and free to try at "
                       "slowsundaygames.com. Follow for day 3.",
    },
    "socks": {
        "folder": "dev_day_3",
        "takes": [
            "Day 3 of making a Roman legion game. Today I added Britannia. It's cold. Then I read a real letter, sent "
            "to a Roman soldier in Britain. It says: I've sent you socks. Two pairs of sandals. And two pairs of "
            "underpants.",
            "So now the supply cart brings socks. Morale has never been higher.",
            "Follow for day 4.",
        ],
        "shot": "dev_socks",
        "cover_at": 19.35,
        "title": "Day 3 of making a Roman legion game",
        "description": "A letter found at Vindolanda, the fort by Hadrian's Wall, tells a Roman soldier he has been sent "
                       "socks, two pairs of sandals and two pairs of underpants. Legionus Maximus is a Roman legion "
                       "game, out now and free to try at slowsundaygames.com. Follow for day 4.",
    },
    "pig": {
        "folder": "dev_day_4",
        "takes": [
            "Day 4 of making a Roman legion game. Today I added war elephants. Then I read how the Romans dealt with "
            "elephants. Pigs. A Roman writer says elephants are terrified of a squealing pig. So I added a pig.",
            "It's a boar. Close enough.",
            "Follow for day 5.",
        ],
        "shot": "dev_pig",
        "cover_at": 15.9,
        "title": "Day 4 of making a Roman legion game",
        "description": "Pliny the Elder wrote that the smallest squeal of a pig terrifies an elephant, and the Romans "
                       "are said to have used pigs against Pyrrhus's elephants. Legionus Maximus is a Roman legion game, "
                       "out now and free to try at slowsundaygames.com. Follow for day 5.",
    },
    "seashells": {
        "folder": "dev_day_5",
        "takes": [
            "Day 5 of making a Roman legion game. Today I added Neptune, god of the sea. Then I read that the emperor "
            "Caligula lined up his whole army on a beach, ready for battle. And made them pick up seashells. As loot.",
            "So now the coins are seashells. Nobody can afford anything.",
            "Follow for day 6.",
        ],
        "shot": "dev_seashells",
        "cover_at": 17.25,
        "title": "Day 5 of making a Roman legion game",
        "description": "Suetonius writes that the emperor Caligula lined his army up on the shore of the Ocean and had "
                       "the soldiers fill their helmets with seashells, the spoils of the Ocean. Legionus Maximus is a "
                       "Roman legion game, out now and free to try at slowsundaygames.com. Follow for day 6.",
    },
}


def voice(episode, out):
    """Speaks each take and saves it as a .wav with a list of its words and when each is said."""
    key = os.environ.get("ELEVENLABS_API_KEY")
    if not key:
        sys.exit("set ELEVENLABS_API_KEY to speak the narration")
    out.mkdir(parents=True, exist_ok=True)
    for i, text in enumerate(episode["takes"]):
        req = urllib.request.Request(
            f"https://api.elevenlabs.io/v1/text-to-speech/{VOICE_ID}/with-timestamps",
            data=json.dumps({"text": text, "model_id": MODEL}).encode(),
            headers={"xi-api-key": key, "Content-Type": "application/json"})
        for attempt in range(5):
            try:
                with urllib.request.urlopen(req) as r:
                    result = json.load(r)
                break
            except urllib.error.HTTPError as e:
                # Too many requests at once is answered with 429; it clears within a minute.
                if e.code != 429 or attempt == 4:
                    raise
                time.sleep(30)
        print(f"take {i}: {len(text)} characters")
        mp3 = out / f"take_{i}.mp3"
        mp3.write_bytes(base64.b64decode(result["audio_base64"]))
        to_wav(mp3, out / f"take_{i}.wav")
        (out / f"take_{i}.json").write_text(json.dumps(words(result["alignment"]), indent=1))


def to_wav(mp3, wav):
    """Saves a take at the same loudness as the others, since each is spoken separately and comes back a little louder
    or quieter."""
    probe = subprocess.run([str(trailer.FFMPEG), "-hide_banner", "-nostats", "-i", str(mp3), "-af", "ebur128", "-f", "null",
                            "-"], capture_output=True, text=True, check=True).stderr
    loudness = float(probe[probe.rindex("I:"):].split()[1])
    subprocess.run([str(trailer.FFMPEG), "-y", "-loglevel", "error", "-i", str(mp3), "-af", f"volume={VOICE_LUFS - loudness}dB",
                    "-ar", "44100", "-ac", "1", str(wav)], check=True)


def words(alignment):
    """Groups the characters ElevenLabs timed into words, each with its text, start and end in seconds."""
    found = []
    current = None
    for ch, start, end in zip(alignment["characters"], alignment["character_start_times_seconds"],
                              alignment["character_end_times_seconds"]):
        if ch.isspace():
            current = None
            continue
        if current is None:
            current = {"text": "", "start": start, "end": end}
            found.append(current)
        current["text"] += ch
        current["end"] = end
    return found


def record(name, episode, voice_dir):
    """Records a shot in the shorts' tall view, staged on the words of the episode's narration."""
    folder = trailer.SHORT_DIR / name
    if folder.exists():
        shutil.rmtree(folder)
    folder.mkdir(parents=True)
    seconds, flags = SHOTS[name]
    trailer.godot(["--write-movie", str(folder / "f.png"), "--fixed-fps", str(trailer.FPS), "--quit-after",
                   str(seconds * trailer.FPS), "--", *flags, f"--episode={episode}", f"--voice={voice_dir}"],
                  trailer.TALL, view=trailer.TALL_VIEW)
    frames = len(list(folder.glob("f*.png")))
    # The movie writer can stall under load and leave a recording short, which would freeze the edit on its last frame.
    if frames < seconds * trailer.FPS:
        sys.exit(f"{name} recorded {frames} of {seconds * trailer.FPS} frames; record it again")


def render(name, episode, voice_dir, music):
    folder = DEV_LOGS / episode["folder"]
    folder.mkdir(parents=True, exist_ok=True)
    stem = episode["folder"] + ("" if music else "_no_music")
    avi = trailer.WORK / f"{stem}.avi"
    trailer.godot(["--write-movie", str(avi), "--fixed-fps", str(trailer.FPS), "--quit-after", str(90 * trailer.FPS),
                   "res://tools/trailer/devlog.tscn", "--", "--no-save", f"--shots={trailer.SHORT_DIR}",
                   f"--voice={voice_dir}", f"--episode={name}", *([] if music else ["--no-music"])], trailer.TALL, full=True)
    mp4 = folder / f"{stem}.mp4"
    encode(avi, mp4)
    avi.unlink()
    if music:
        subprocess.run([str(trailer.FFMPEG), "-y", "-loglevel", "error", "-ss", str(episode["cover_at"]), "-i", str(mp4),
                        "-frames:v", "1", str(folder / "cover.png")], check=True)
    print(f"ready: {mp4}")


def encode(avi, mp4):
    """H.264 in the standard HD colours for the phone apps, the sound brought to -14 LUFS, where Shorts, Reels and TikTok
    play it, in two passes so the level is set once for the whole video rather than pumped from moment to moment."""
    target = "I=-14:TP=-1.5:LRA=11"
    # The first frame goes, picture and sound together, since the captions' layer is only drawn from the second.
    source = ["-ss", f"{1 / trailer.FPS:.6f}", "-i", str(avi)]
    probe = subprocess.run([str(trailer.FFMPEG), "-hide_banner", *source, "-af", f"loudnorm={target}:print_format=json",
                            "-f", "null", "-"], capture_output=True, text=True, check=True).stderr
    m = json.loads(probe[probe.rindex("{"):probe.rindex("}") + 1])
    second = (f"loudnorm={target}:measured_I={m['input_i']}:measured_TP={m['input_tp']}:measured_LRA={m['input_lra']}:"
              f"measured_thresh={m['input_thresh']}:offset={m['target_offset']}:linear=true")
    subprocess.run([str(trailer.FFMPEG), "-y", "-loglevel", "error", *source, "-af", second, "-ar", "48000",
                    # The encoder takes its colour tags from the frames, so they are set on the frames here.
                    "-vf", "zscale=rangein=full:range=limited:matrixin=470bg:matrix=709,"
                    "setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=tv,format=yuv420p",
                    "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-color_range", "tv",
                    "-c:v", "libx264", "-preset", "slow", "-crf", "16", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k",
                    "-movflags", "+faststart", str(mp4)], check=True)


def main():
    if len(sys.argv) < 2 or sys.argv[1] not in EPISODES:
        sys.exit(f"name an episode: {', '.join(EPISODES)}")
    name = sys.argv[1]
    step = sys.argv[2] if len(sys.argv) > 2 else ""
    episode = EPISODES[name]
    voice_dir = trailer.WORK / "devlog" / name
    voiced = step == "voice" or (step == "" and not (voice_dir / "take_0.json").exists())
    if voiced:
        voice(episode, voice_dir)
    if step == "shots" or voiced or (step == "" and not (trailer.SHORT_DIR / episode["shot"] / "f.wav").exists()):
        record(episode["shot"], name, voice_dir)
    if step in ("", "render"):
        folder = DEV_LOGS / episode["folder"]
        folder.mkdir(parents=True, exist_ok=True)
        (folder / "title.txt").write_text(episode["title"] + "\n", encoding="utf-8")
        (folder / "description.txt").write_text(episode["description"] + "\n\n" + LINK + "\n", encoding="utf-8")
        for music in (True, False):
            render(name, episode, voice_dir, music)


if __name__ == "__main__":
    main()
