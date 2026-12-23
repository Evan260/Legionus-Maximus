# Legionus Maximus trailer

The Steam trailer is one minute long (58.7 seconds) and cut the way survivors-like trailers are: it opens on the busiest moment of a run with the interface showing, lands the logo over it, then tells the run from its start, a handful of men growing into a legion of a hundred, its armour turning from iron to gold, and climbs through all eight provinces to the gods, a chieftain's fall and the victory. Every word is a short caption in large letters over the play; there are no black cards. The legion is on the march in nearly every shot, as a player always is. Every shot is the game playing itself in movie mode, and an edit scene cuts the shots together on the beat of the game's own war theme.

## Music

The music is `battle_war_theme.ogg`, 103.36 beats a minute, one beat every 0.5805 seconds with the first at 0.0697 seconds. Every cut lands on a beat. The trailer plays four stretches of the track, each from a beat of the track to a beat of the trailer, so the beat never breaks:

| Trailer beats | Track | What it is |
|---|---|---|
| 0 to 63 | from the start | the track's opening, at full strength from the first second |
| 63 to 67 | beats 275 to 279 (2:40) | the last quiet bar before the track's big return |
| 67 to 87 | beat 279 on (2:42) | the return, which lands as Jupiter's lightning strikes |
| 87 to the end | beat 471 on (4:33) | the track's own last bars and final note |

A boom lands with the logo and with the drop into the quiet bar, and a horn with the end card.

## Cut list

The top bar shows a run at that point of the story (level, clock, legion and kills, counting on from there); the objective markers and the key hints are left out. The legion's armour and cloth follow the story too: iron and red at the start, bronze and white in the middle, gold and purple from the provinces on.

| # | Shot | Province | Caption | Beats |
|---|---|---|---|---|
| 1 | `hook`: a gold legion of a hundred marching through the great horde, some 370 barbarians spread a pace apart over the whole field and closing in from every side | Germania | | 7 |
| 2 | `hook` carries on, darkened, and the logo lands with a flash and a jolt | Germania | | 4 |
| 3 | `skirmish`, twice as large: the commander and six men marching into a small band | Germania | START WITH A FEW MEN | 4 |
| 4 | `levelup`, twice as large: the level-up offers a medicus, cavalry and a ballista crew, and the ballista is taken | Germania | | 4 |
| 5 | `march`: a legion of a hundred marching between a wheat field and a village | Gaul | GROW A LEGION OF 100 | 4 |
| 6 | `archers`, twice as large: archers and ballistas loosing at a band charging in | Germania | YOU MARCH. THEY FIGHT. | 4 |
| 7 | `dodge`, twice as large: the berserker's whirlwind marks its ring on the ground and the legion marches out of it | Germania | DODGE BOSS ATTACKS | 4 |
| 8 | `livery0`, `livery1`, `livery2`, twice as large: one moment of a fight cut three times, the legion in iron, bronze and gold | Germania | IRON, BRONZE, GOLD | 2, 2, 4 |
| 9 | `fell`, twice as large: the legion marches into a forest and fells it | Germania | FELL FORESTS | 4 |
| 10 | `ravine`: the legion shoves the berserker into a ravine, then wheels and marches along the lip | Germania | SHOVE THEM OFF CLIFFS | 4 |
| 11 | `p_germania` to `p_sarmatia`: one quick cut in each province, the gold legion marching through a ring of the province's own barbarians: Germania's forest, Gaul's wheat, Britannia's stone circle, Hispania's olives, Aegyptus' palms, Parthia's war elephant, Dacia's falx charge in the snow and Sarmatia's kurgans, with the province named above the caption | all eight | CONQUER 8 PROVINCES | 2 each |
| 12 | `gods`: the choice of gods over the great horde, Jupiter picked out, in the music's quiet bar | Germania | | 4 |
| 13 | `reveal`: Jupiter's lightning on the great horde, on the music's return, opening on a flash | Germania | | 6 |
| 14 | `chief`: the legion holds its line facing the war chief, who charges in with a crowd, fights its front rank and falls there | Germania | TOPPLE THEIR WARLORDS | 6 |
| 15 | `fort`: the fort on the moor ringed by a horde, the VICTORY landing on the cut, and the victory screen's rays from the shot's fifth beat | Britannia | | 8 |
| 16 | `endcard`: the gold legion beside Gaul's wheat under the logo, the scroll and the store badges | Gaul | | 14 |

## How it is made

- `python tools/trailer/make_trailer.py` records every shot that is not recorded yet, then renders the trailer. `shots NAME...` records shots again, `render` renders from the recorded shots, or from a given second into a preview, and `stills DIR` saves a contact sheet of one frame from every segment of the edit and the end card at full size, to check the look before rendering.
- Each shot in `SHOTS` in `make_trailer.py` is the game's own look flags (`--autoplay`, `--go-to`, `--boss`, `--boss-act`, `--god`, `--province`, `--give`, `--livery`) on a fixed seed, `--seed=7`, so it comes out the same every time. `--trailer-shot=NAME` has `main.gd` add `game/tools/trailer/shots.gd`, which mutes the game's music, keeps the legion alive, takes level-ups out of sight, turns off the pursuit that hunts a marching legion, adds men with `--men=N`, keeps the legion marching with `--march=X,Y`, draws the field larger round the commander with `--zoom=Z` while the interface keeps its size, and sets the top bar's level, clock and kills with `--hud=LEVEL,SECONDS,KILLS`. It also stages what no flag does: the great horde of the opening, the gods' choice and the lightning, its barbarians laid out a pace apart over the whole field with fresh ones walking in from beyond the edges as others fall, small bands and medium crowds with the run's own stream stopped, the level-up's choice, Jupiter picked out from the gods, the legion marching out of the berserker's ring, the berserker at a ravine's lip and the legion wheeling along it once he is over, the falx band's charge, the march into a forest, the march between the wheat and a village, the war chief charging the legion's front rank and falling there, the horde round the fort and the end card's legion beside the wheat. `trailer_hud.gd` draws the interface as the trailer shows it.
- The shots are recorded at the game's own 640 by 360 and 30 frames a second into `marketing/recordings/content/trailer_shots/`, which git ignores, and the edit shows them three times larger in whole pixels.
- Each shot is recorded with the game's own sound at the default volumes: a trailer shot never reads the player's settings, and `audio.gd` keeps the sound of a `--trailer-shot` on though it never saves.
- `game/tools/trailer/edit.gd` is the edit: the cut list, the music's four stretches and the sounds laid over them, the captions in the game's own pixel font at three times its size in the logo's gold, landing larger and settling with a small bounce over a dark band, the logo landing over the hook and the end card. Each shot's own sounds play under the music. The edit is recorded at 1920 by 1080.
- The end card is the game's logo, `game/assets/logo.png`, over the legion beside the wheat, the parchment scroll reading "Wishlist now on Steam", drawn by `tools/trailer/make_scroll.py` with the logo script's scroll, and below it the "Download on the App Store" and "Get it on Google Play" badges side by side, 96 pixels tall, from `tools/trailer/badge_app_store.png` and `badge_google_play.png`.
- The finished trailer, `steam_trailer.avi` and an `.mp4` copy with its sound brought to -16 LUFS, goes to `marketing/recordings/videos/steam_trailer/`, beside its `title.txt`, `description.txt` and `thumbnail.png`: a frame of `thumb`, the opening battle recorded again without the top bar, at full brightness with the logo four times its size over a soft dark glow, and no badges or text, so it reads at a thumbnail's size. Git ignores it for its size.
- The `.mp4` uploaded to Steam is encoded again from the `.avi` at a steady bit rate: `ffmpeg -i steam_trailer.avi -c:v libx264 -b:v 12M -maxrate 16M -bufsize 24M -preset slow -pix_fmt yuv420p -c:a aac -b:a 192k -movflags +faststart steam_trailer.mp4`, run in `marketing/recordings/videos/steam_trailer/`.

## The Google Play video

The video for the Google Play listing's Video field, 40 seconds at 1920 by 1080, is made the same way with `python tools/trailer/make_trailer.py --cut=play_store`, and shows the game as a phone gives it. Its shots, `PHONE_SHOTS` in `make_trailer.py`, are the trailer's own recorded again with `--phone` into `marketing/recordings/content/phone_shots/`, and it goes to `marketing/recordings/videos/play_store_trailer/` beside its `title.txt`, `description.txt` and `thumbnail.png`, a frame of the end card.

- The phone's touch controls are on screen: the stick under the left thumb and the round buttons under the right, with the phone's own top bar and its bottom row (the testudo, the legion's health and the favour), showing each shot's staged level, clock and kills (`trailer_hud.gd`).
- `shots.gd` holds a thumb on the stick, leaning the way the legion marches, as the store pictures do. A tap is drawn as a fingertip with a ring spreading from it: the testudo's button as the shields go up, and in the gods' shot the laurel, then Jupiter's card, then Call. At the ravine the bridge's cost, which a phone writes at the lip, is left out, since the cliff's caption sits there.
- It names no other store: the end card is the logo and the scroll reading "Lead a Roman legion", with no badges, over the legion beside the wheat with the controls put away.
- The music plays the track's opening, then its quiet bar under the gods' choice, its return as Jupiter's lightning strikes, and its own last bars under the end card, with the same three stings. The `.mp4` is brought to -16 LUFS like the trailer's.

| # | Shot | Caption | Beats |
|---|---|---|---|
| 1 | `hook`, the logo landing over its last four beats; the testudo is tapped as the horde closes in | | 7 + 4 |
| 2 | `skirmish` | START WITH A FEW MEN | 4 |
| 3 | `march` | GROW A LEGION OF 100 | 4 |
| 4 | `archers` | YOU MARCH. THEY FIGHT. | 4 |
| 5 | `dodge`: the thumb leans the stick away from the berserker's ring | DODGE BOSS ATTACKS | 4 |
| 6 | `ravine` | SHOVE THEM OFF CLIFFS | 4 |
| 7 | `p_gaul`, `p_aegyptus`, `p_parthia`, `p_dacia` | CONQUER 8 PROVINCES | 2 each |
| 8 | `gods`: the laurel, Jupiter and Call tapped, in the music's quiet bar | | 4 |
| 9 | `reveal`: Jupiter's lightning, on the music's return | | 6 |
| 10 | `chief` | TOPPLE THEIR WARLORDS | 6 |
| 11 | `endcard` | | 14 |

## The shorts

Seven vertical shorts for YouTube Shorts, Instagram Reels and TikTok, made the same way and laid out like the other Slow Sunday games' shorts: 1080 by 1920 at 30 frames a second, 18 to 22 seconds, the question or caption on screen from the very first frame in the game's pixel font at three times its size, and the trailer's end card in a tall frame. Four are quizzes, since quizzes with a startling answer do best: the question and its choices over the war theme's opening, a wait in the quiet bar before the track's big return, and the answer on the return with a boom. Each is `python tools/trailer/make_trailer.py --cut=NAME`.

| Cut | Folder | What happens | Shots |
|---|---|---|---|
| `how_many` | `short_guess_how_many` | GUESS HOW MANY BARBARIANS: a gold legion of 22 in a sea of Gauls closing in from every side; the answer is the count on screen | `how_many` |
| `jupiter` | `short_pray_to_jupiter` | SURROUNDED, WHAT DO YOU DO? Run, raise shields or pray: Jupiter's lightning, the count on screen falling as it strikes | `storm` |
| `cliff` | `short_off_a_cliff` | HOW DO YOU BEAT A BERSERKER? Arrows, swords or a cliff: the legion marches into him at a ravine's lip and shoves him over | `whirl`, `cliff` |
| `archers` | `short_archers` | 60 barbarians charge 40 archers across open ground. How many reach them? None | `volley` |
| `testudo` | `short_testudo` | War elephant against the legion: it tramples through the ranks, then breaks on the raised testudo | `trample`, `trample_testudo` |
| `first_vs_last` | `short_first_vs_last` | MY FIRST PROVINCE: six men in iron in Germania; MY LAST: a hundred in gold in Sarmatia | `first`, `last` |
| `close_call` | `short_close_call` | Ten men on Hard, ringed by Sarmatian riders, fall to three; Apollo is called and the fallen rise | `close` |

- The shots, in `SHORT_SHOTS` in `make_trailer.py`, are recorded in a 360 by 640 view, three screen pixels to the game pixel, into `marketing/recordings/content/short_shots/`. `shots.gd` reaches the great horde past the edges of the tall view and has the gods strike all of it, sends staged bands down from the top, and adds what the trailer had no need of: `--fixed` keeps a legion to the men it started with, `--mortal` lets it lose them, `--testudo` raises the shields as the war elephant's warning runs out, `--aim` moves the view off the commander, and the close call calls Apollo a second after the legion is down to its last three men.
- Every number on screen is read from the recording. Each shot writes `stats.jsonl` beside its frames, a line per frame: the men, the commander's health, the kills, the barbarians in view, the barbarians that have come within reach of a soldier, the gods called and the testudo. A caption's `{stat}` in `edit.gd` reads it.
- Each short is rendered twice. `short_NAME.avi` and `short_NAME_steam_only.mp4` end on the scroll reading "Wishlist now on Steam", and `short_NAME.mp4` has the App Store and Google Play badges under it. All three are brought to -16.2 LUFS, the Google Play video's loudness, by one steady change of volume, and the .mp4s are held under 20 Mbit a second. Each goes to `marketing/recordings/videos/ads/short_NAME/` beside its `title.txt`, `description.txt` and `thumbnail.png`, a frame of the short with its question.

## The chat legion short

A vertical short that sells the Twitch chat legion to streamers and their viewers, laid out like the other shorts (1080 by 1920, 30 frames a second, the game's pixel font at three times its size, the shorts' end card), 21.5 seconds long with no voice. `python tools/trailer/make_chat_legion.py` records its shots if they are not recorded yet and renders it to `marketing/recordings/videos/ads/short_chat_legion/short_chat_legion.mp4` beside its `thumbnail.png`; `shot` records the shots again and `render` renders from them, or from a given second into a preview.

| Beats | Shot | What happens | Text |
|---|---|---|---|
| 0 to 5 | `chat_legion`, twice as large | the commander alone on a Germanian meadow | YOUR TWITCH CHAT, then JOINS YOUR LEGION |
| 5 to 19 | `chat_legion` | a hundred chat names join one by one, slowly at first and then piling in, each soldier running in under his name in gold | EVERY !JOIN IS A SOLDIER, and the count joined |
| 19 to 28 | `chat_legion_wide`, at the field's own size | the great horde closes round the named legion, landing with a boom on the track's return | NOW PROTECT YOUR CHAT |
| 28 to 37 | `endcard` | the logo, the scroll reading "slowsundaygames.com" and TYPE !JOIN under it | |

- Both shots are one staging, recorded twice: `game/tools/trailer/chat_legion_shot.tscn` starts the game as a look does with `--trailer-shot=chat_legion`, so `shots.gd` keeps the legion alive and the music out, then sends the run's first soldiers away and, from 4 seconds in, enlists each name through `Sim.enlist` and adds a soldier to carry it. At 11.85 seconds it lays the great horde round the legion as the trailer's hook does. The close shot is recorded with `--zoom=2`, the wide one at the field's own size, and the edit cuts from one to the other on the beat the horde lands.
- Every name is made up for the short (`NAMES` in `chat_legion_shot.gd`), none of them a real streamer's.
- The names are drawn at the large text size (`--text-size=2`) by `chat_legion_hud.gd`, which places them where a zoomed field is drawn, newest first, and keeps them out of the strip at the top the text covers, the bottom and the right edge a phone's video app lays its caption and buttons over, and the edges of a view widened past the recorded frame.
- Godot runs in a window half the short's size and draws at the full size inside it, since a window as tall as the short is shrunk to fit a laptop's screen, which widens the view and crops the recording.
- The edit, `game/tools/trailer/chat_legion.gd`, is the shorts' own edit with this short's cut. The music is the war theme's opening, its return at beat 279 as the horde lands, and its last bars under the end card. The `.mp4` is brought to the shorts' -16.2 LUFS.

## Dev logs

Narrated "Day N of making a Roman legion game" shorts, faked: each episode starts with a feature missing, the narrator adds it, reads one true Roman fact, and the game takes the fact literally.

| Episode | Folder | Day | What happens | The fact |
|---|---|---|---|---|
| `day_1` | `dev_day_1` | 1 | An empty grey screen gets grass, trees, one Roman and one barbarian; the Roman then builds a whole fort round himself and the barbarian waits outside | Legions on the march dug and walled a camp every night (Polybius 6.27 to 42, Josephus, Jewish War 3.76 to 84) |
| `testudo` | `dev_day_2` | 2 | The legion raises the testudo and a chariot drives across the top of it | The testudo was strong enough for horses and carts to be driven over it (Cassius Dio 49.30) |
| `socks` | `dev_day_3` | 3 | Britannia is cold and rainy; the supply cart brings socks and the legion cheers | A Vindolanda letter sends a soldier socks, two pairs of sandals and two pairs of underpants (Tab. Vindol. 346) |
| `pig` | `dev_day_4` | 4 | A war elephant arrives; a boar is dropped in front of it and the elephant runs | Elephants are terrified by the squeal of a pig (Pliny, Natural History 8.27; Aelian, On Animals 1.38) |
| `seashells` | `dev_day_5` | 5 | Neptune is called on the sand; every coin turns into a seashell | Caligula lined his army up on the shore and had them gather seashells as spoils of the Ocean (Suetonius, Caligula 46) |

- `python tools/trailer/make_devlog.py NAME` voices the episode with ElevenLabs (Chris, `eleven_v4`, each take saved at -22 LUFS beside its word timings in `marketing/recordings/content/devlog/NAME/`), records its shot and renders it. `voice`, `shots` or `render` after the name does one step. The narration needs `ELEVENLABS_API_KEY` in the environment, and every take spends the account's characters, so a change to a take's words costs its length again.
- The shot is recorded in the shorts' 360 by 640 view into `short_shots/`. `shots.gd` adds `game/tools/trailer/devlog_acts.gd` to the field for any `dev_` shot; it reads the episode's word timings through `devlog_plan.gd` and stages each beat on the word that names it, drawing the pieces it adds from the game's own atlas. The sock, underpants and seashell pictures are in `tools/trailer/devlog_icons/`, drawn by `make_icons.py` there.
- `devlog.tscn` cuts the edit: the shot, captions lit word by word, the pictures that pop up as things are named (`pops` in `devlog_plan.gd`) and the end card with the logo and "Follow for day N+1" on the scroll, under `battle_laments_of_the_war.ogg`. Each episode renders into `marketing/recordings/videos/dev_logs/FOLDER/` with the music, at -14 LUFS, beside `cover.png`, `title.txt` and `description.txt`.
